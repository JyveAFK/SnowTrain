class_name RailRoute
extends RefCounted
## One endless railway line through the mountains, planned a little at a time ahead of the
## train from the ground height alone, so the same seed always gives the same line.
##
## Drop it in: you normally don't; the Railway node makes one, points the world settings at
## it (so the ground is levelled under the track and trees keep off it) and keeps planning
## ahead of the train. To use it on its own: set the exports-style vars below, set
## `cbGround` to the natural ground height (x, z) -> float, call start(), then plan_step()
## until get_length() is as long as you need.
##
## The line is a chain of nodes FLT_STEP metres apart. Each planning step looks ahead along
## 125 chains of three gentle curves, 300 m each (left, half left, straight, half right or
## right), scores each by how much cutting and embankment it needs within the grade limit,
## how steep the hillside is, how far below the snow line it goes, whether it heads back over
## old track and how far it strays from a slowly wandering heading; then lays the first few
## nodes of the best one. Curvature changes gradually (eased curves), never tighter than
## fltMinRadius. The bed height (top of the levelled ground the ballast sits on) is laid a
## little behind the nodes, following the average ground ahead within fltMaxGrade, with
## gentle changes of grade.
##
## All distances are along the line, in metres from the start (the buffer stop) at 0.
## Positions are world positions (NoiseTerrain world, not scene, coordinates).
## bed_query(), shape_ground() and keeps_trees_off() are safe on any thread.

const FLT_STEP := 10.0 # m between route nodes.
const FLT_BUCKET := 64.0 # m, grid square for looking up the track near a point.
const FLT_REACH := 120.0 # m, furthest from the centre line that the track changes the ground.
const INT_COMMIT := 5 # Nodes laid per look-ahead choice.
const FLT_LOOK_STEP := 25.0 # m between look-ahead samples.
const INT_LOOK_SAMPLES := 12 # Samples per look-ahead curve (three curves, 900 m in all).
const INT_BED_LOOK := 30 # Nodes of ground ahead used for the bed height (300 m).
const INT_BED_BACK := 20 # And behind (200 m).
const FLT_FACE_FOOT := 6.0 # m over which a cutting or embankment face steepens from flat.
const FLT_FACE_ROUND := 8.0 # m, how much the line where a face meets the hillside is rounded.
const INT_STRIDE := 7 # Floats per segment in a bucket: ax, az, bx, bz, bed a, bed b, index.

# Planner settings (the Railway copies its exports in before start()).
var intSeed := 1
var fltMaxGrade := 0.035 # Rise over run.
var fltMinRadius := 280.0 # m
var fltGradeEase := 0.002 # Most the grade changes per node (vertical curves).
var fltFormationHalfWidth := 4.2 # m each side of the centre line under the ballast and its shoulder.
## Extra flat ground beyond the formation (m each side). At least one terrain vertex spacing
## (2.7 m in the finest cells), so a ground triangle can't reach from the bed up onto the
## cutting slope and lift its surface over the sleeper ends.
var fltShoulderWidth := 3.0
## How far the levelled ground sits below the bed (m), so the ballast stands proud of it.
var fltFormationDrop := 0.3
## Slope of a cutting or embankment face (rise over run). Like FloatingIslands'
## edge_steepness: the face reaches out as far as it needs to keep to it, so the terrain
## grid never draws a knife edge (jagged teeth along the top). Only the deepest earthworks,
## whose faces would reach past FLT_REACH, get steeper than this.
var fltSlopeSteepness := 0.65
## Width of the trodden band either side of the line in the ground colour (m from the centre
## line where it fades out, see SnowMountainSettings.moisture()).
var fltTrodHalfWidth := 9.0
var fltTreeClearance := 10.0 # m each side kept free of trees.
var fltSnowLine := 1000.0 # m, the planner prefers to stay above this.
var fltWander := 1.1 # Radians the preferred heading drifts either way.
var cbGround: Callable # Natural ground height (world x, z) -> float, without the track.
## Optional: 0 on a valley floor to 1 up the mountainside (world x, z) -> float. The planner
## keeps to the valley floors with it.
var cbValleySide: Callable
var fltValleyCost := 4.0

var _vc2Pos := PackedVector2Array()
var _fltHeading := PackedFloat32Array() # Radians; direction = (cos, sin) in (x, z).
var _fltCurve := PackedFloat32Array() # 1 / radius, + turns towards +heading.
var _fltGround := PackedFloat32Array() # Natural ground at each node.
var _fltBed := PackedFloat32Array() # Bed height, laid INT_BED_LOOK nodes behind the others.
var _fltBedGrade := 0.0
var _fltPlanBed := 0.0 # Rough bed at the last node, for the look-ahead.
var _fltStartHeading := 0.0
var _dicBuckets := {} # Vector2i -> PackedFloat32Array of segments (never changed once stored).
var _mtxLock := Mutex.new()
var _nseWander := FastNoiseLite.new()


## Picks a flat spot near vc2Near (world x, z) and a heading along the valley, and lays the
## first node there.
func start(vc2Near: Vector2) -> void:
	_nseWander.seed = intSeed * 7919 + 17
	_nseWander.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_nseWander.frequency = 1.0 / 7000.0
	_nseWander.fractal_octaves = 2
	# The flattest spot within 1.5 km (slope over 40 m), a little favouring the middle.
	var vc2Best := vc2Near
	var fltBestCost := INF
	for intJ: int in range(-15, 16):
		for intI: int in range(-15, 16):
			var vc2P := vc2Near + Vector2(intI, intJ) * 100.0
			var fltCost := _slope(vc2P, 20.0) * 10.0 + vc2P.distance_to(vc2Near) / 1500.0
			fltCost += maxf(fltSnowLine - _ground(vc2P), 0.0) / 50.0
			if fltCost < fltBestCost:
				fltBestCost = fltCost
				vc2Best = vc2P
	# The heading that stays most level for 450 m both ways; the seed picks which way.
	var fltBestHeading := 0.0
	fltBestCost = INF
	var fltG0 := _ground(vc2Best)
	for intK: int in 72:
		var fltA := TAU * float(intK) / 72.0
		var vc2Dir := Vector2(cos(fltA), sin(fltA))
		var fltCost := 0.0
		for fltM: float in [150.0, 300.0, 450.0]:
			fltCost += absf(_ground(vc2Best + vc2Dir * fltM) - fltG0) + absf(_ground(vc2Best - vc2Dir * fltM) - fltG0)
		if fltCost < fltBestCost:
			fltBestCost = fltCost
			fltBestHeading = fltA
	var rngPick := RandomNumberGenerator.new()
	rngPick.seed = intSeed
	if rngPick.randf() < 0.5:
		fltBestHeading += PI
	_fltStartHeading = wrapf(fltBestHeading, -PI, PI)
	_fltPlanBed = fltG0
	_add_node(vc2Best, _fltStartHeading, 0.0)
	print("[RailRoute] line starts at (%.0f, %.0f), %.0f m up, heading %.0f deg" % [vc2Best.x, vc2Best.y, fltG0, rad_to_deg(_fltStartHeading)])


## Plans one look-ahead and lays INT_COMMIT more nodes (50 m), then any bed heights that
## now have enough ground ahead of them. About 5 ms.
func plan_step() -> void:
	var intN := _vc2Pos.size() - 1
	var vc2P := _vc2Pos[intN]
	var fltA := _fltHeading[intN]
	var fltK := _fltCurve[intN]
	var fltKMax := 1.0 / fltMinRadius
	var fltDist := float(intN) * FLT_STEP
	var intOldBefore := intN - 150 # Track laid more than 1.5 km back counts as old.
	var arrOptions: Array[float] = [-fltKMax, -0.5 * fltKMax, 0.0, 0.5 * fltKMax, fltKMax]
	var fltBestCost := INF
	var fltBestK := 0.0
	for fltK1: float in arrOptions:
		var arrFirst := _look(vc2P, fltA, fltK, fltK1, _fltPlanBed, fltDist, intOldBefore)
		var fltFirst: float = arrFirst[0]
		if fltFirst >= fltBestCost:
			continue
		for fltK2: float in arrOptions:
			var arrSecond := _look(arrFirst[1], arrFirst[2], arrFirst[3], fltK2, arrFirst[4], arrFirst[5], intOldBefore)
			var fltSecond: float = fltFirst + float(arrSecond[0]) * 0.8
			if fltSecond >= fltBestCost:
				continue
			for fltK3: float in arrOptions:
				var arrThird := _look(arrSecond[1], arrSecond[2], arrSecond[3], fltK3, arrSecond[4], arrSecond[5], intOldBefore)
				var fltTotal: float = fltSecond + float(arrThird[0]) * 0.6
				if fltTotal < fltBestCost:
					fltBestCost = fltTotal
					fltBestK = fltK1
	var fltEase := fltKMax / 6.0 # Curvature change per node: full curve after 60 m.
	for intC: int in INT_COMMIT:
		fltK = move_toward(fltK, fltBestK, fltEase)
		var fltNext := fltA + fltK * FLT_STEP
		var fltMid := (fltA + fltNext) * 0.5
		vc2P += Vector2(cos(fltMid), sin(fltMid)) * FLT_STEP
		fltA = wrapf(fltNext, -PI, PI)
		var fltG := _ground(vc2P)
		_fltPlanBed = clampf(fltG, _fltPlanBed - fltMaxGrade * FLT_STEP, _fltPlanBed + fltMaxGrade * FLT_STEP)
		_add_node(vc2P, fltA, fltK)
	_lay_beds()


## Cost of following one eased curve (target curvature fltTarget) for INT_LOOK_SAMPLES
## samples. Returns [cost, end position, heading, curvature, rough bed, distance].
func _look(vc2P: Vector2, fltA: float, fltK: float, fltTarget: float, fltBed: float, fltDist: float, intOldBefore: int) -> Array:
	var fltKMax := 1.0 / fltMinRadius
	var fltEase := fltKMax / 6.0 * (FLT_LOOK_STEP / FLT_STEP)
	var fltClimb := fltMaxGrade * FLT_LOOK_STEP
	var fltCost := 0.0
	for intS: int in INT_LOOK_SAMPLES:
		fltK = move_toward(fltK, fltTarget, fltEase)
		var fltNext := fltA + fltK * FLT_LOOK_STEP
		var fltMid := (fltA + fltNext) * 0.5
		vc2P += Vector2(cos(fltMid), sin(fltMid)) * FLT_LOOK_STEP
		fltA = fltNext
		fltDist += FLT_LOOK_STEP
		var fltG := _ground(vc2P)
		fltBed = clampf(fltG, fltBed - fltClimb, fltBed + fltClimb)
		var fltCut := (fltG - fltBed) / 4.0
		fltCost += minf(fltCut * fltCut, 400.0) # 4 m of cutting or embankment costs 1.
		# Steep hillsides need big cuttings and walls: measure across the line.
		var vc2Side := Vector2(-sin(fltA), cos(fltA)) * 20.0
		var fltCross := absf(_ground(vc2P + vc2Side) - _ground(vc2P - vc2Side)) / 40.0
		fltCost += maxf(fltCross - 0.25, 0.0) * 8.0
		fltCost += maxf(fltSnowLine - 40.0 - fltBed, 0.0) / 60.0
		if cbValleySide.is_valid():
			fltCost += float(cbValleySide.call(vc2P.x, vc2P.y)) * fltValleyCost
		var fltWant := _fltStartHeading + _nseWander.get_noise_1d(fltDist) * fltWander * 2.0
		fltCost += (1.0 - cos(angle_difference(fltA, fltWant))) * 1.5
		fltCost += absf(fltK) * fltMinRadius * 0.15 # A little preference for straights.
		if _near_old_track(vc2P, intOldBefore):
			fltCost += 60.0
	return [fltCost, vc2P, fltA, fltK, fltBed, fltDist]


func _lay_beds() -> void:
	while _fltBed.size() < _vc2Pos.size() - INT_BED_LOOK:
		var intI := _fltBed.size()
		var fltBed := _fltGround[0]
		if intI > 0:
			# Smoothed ground over the window, nearer nodes counting more.
			var fltTarget := 0.0
			var fltWeights := 0.0
			for intJ: int in range(maxi(intI - INT_BED_BACK, 0), intI + INT_BED_LOOK):
				var fltW := 1.0 / (1.0 + absf(float(intJ - intI)) * 0.1)
				fltTarget += _fltGround[intJ] * fltW
				fltWeights += fltW
			fltTarget /= fltWeights
			var fltWant := clampf((fltTarget - _fltBed[intI - 1]) / 60.0, -fltMaxGrade, fltMaxGrade)
			_fltBedGrade = move_toward(_fltBedGrade, fltWant, fltGradeEase)
			fltBed = _fltBed[intI - 1] + _fltBedGrade * FLT_STEP
		_mtxLock.lock()
		_fltBed.append(fltBed)
		if intI > 0:
			_register_segment(intI - 1)
		_mtxLock.unlock()


## Adds segment intI (node intI to intI + 1) to every bucket within FLT_REACH of it.
## Call with the lock held.
func _register_segment(intI: int) -> void:
	var vc2A := _vc2Pos[intI]
	var vc2B := _vc2Pos[intI + 1]
	var intX0 := floori((minf(vc2A.x, vc2B.x) - FLT_REACH) / FLT_BUCKET)
	var intX1 := floori((maxf(vc2A.x, vc2B.x) + FLT_REACH) / FLT_BUCKET)
	var intZ0 := floori((minf(vc2A.y, vc2B.y) - FLT_REACH) / FLT_BUCKET)
	var intZ1 := floori((maxf(vc2A.y, vc2B.y) + FLT_REACH) / FLT_BUCKET)
	for intZ: int in range(intZ0, intZ1 + 1):
		for intX: int in range(intX0, intX1 + 1):
			var vc2iKey := Vector2i(intX, intZ)
			var fltOld: PackedFloat32Array = _dicBuckets.get(vc2iKey, PackedFloat32Array())
			var fltNew := fltOld.duplicate() # Readers may hold the old one: never change it.
			fltNew.append_array([vc2A.x, vc2A.y, vc2B.x, vc2B.y, _fltBed[intI], _fltBed[intI + 1], float(intI)])
			_dicBuckets[vc2iKey] = fltNew


func _bucket(fltX: float, fltZ: float) -> PackedFloat32Array:
	var vc2iKey := Vector2i(floori(fltX / FLT_BUCKET), floori(fltZ / FLT_BUCKET))
	_mtxLock.lock()
	var fltSegs: PackedFloat32Array = _dicBuckets.get(vc2iKey, PackedFloat32Array())
	_mtxLock.unlock()
	return fltSegs


func _near_old_track(vc2P: Vector2, intBefore: int) -> bool:
	if intBefore <= 0:
		return false
	var fltSegs := _bucket(vc2P.x, vc2P.y)
	for intS: int in range(0, fltSegs.size(), INT_STRIDE):
		if int(fltSegs[intS + 6]) < intBefore:
			return true
	return false


func _add_node(vc2P: Vector2, fltA: float, fltK: float) -> void:
	var fltG := _ground(vc2P)
	_mtxLock.lock()
	_vc2Pos.append(vc2P)
	_fltHeading.append(fltA)
	_fltCurve.append(fltK)
	_fltGround.append(fltG)
	_mtxLock.unlock()


func _ground(vc2P: Vector2) -> float:
	return cbGround.call(vc2P.x, vc2P.y)


func _slope(vc2P: Vector2, fltR: float) -> float:
	var fltDx := _ground(vc2P + Vector2(fltR, 0.0)) - _ground(vc2P - Vector2(fltR, 0.0))
	var fltDz := _ground(vc2P + Vector2(0.0, fltR)) - _ground(vc2P - Vector2(0.0, fltR))
	return Vector2(fltDx, fltDz).length() / (2.0 * fltR)


# ---------------------------------------------------------------- along the line (main thread)

## Metres of finished line (with bed heights) from the buffer stop.
func get_length() -> float:
	return float(maxi(_fltBed.size() - 1, 0)) * FLT_STEP


## Metres of line planned (positions only; the bed follows INT_BED_LOOK nodes behind).
func get_planned_length() -> float:
	return float(maxi(_vc2Pos.size() - 1, 0)) * FLT_STEP


## World position of the bed (top of the levelled ground) on the centre line at fltS.
func sample_point(fltS: float) -> Vector3:
	var arrAt := _span(fltS)
	var intI: int = arrAt[0]
	var fltT: float = arrAt[1]
	var vc2P := _hermite(intI, fltT)
	return Vector3(vc2P.x, lerpf(_fltBed[intI], _fltBed[intI + 1], fltT), vc2P.y)


## Unit direction of travel (towards larger distances) at fltS, including the grade.
func sample_forward(fltS: float) -> Vector3:
	var arrAt := _span(fltS)
	var intI: int = arrAt[0]
	var fltT: float = arrAt[1]
	var vc2D := _hermite_tangent(intI, fltT).normalized()
	var fltGrade := (_fltBed[intI + 1] - _fltBed[intI]) / FLT_STEP
	return Vector3(vc2D.x, fltGrade, vc2D.y).normalized()


## Rise over run at fltS (positive = uphill going forward).
func grade_at(fltS: float) -> float:
	var arrAt := _span(fltS)
	var intI: int = arrAt[0]
	return (_fltBed[intI + 1] - _fltBed[intI]) / FLT_STEP


## 1 / radius at fltS (0 on a straight).
func curve_at(fltS: float) -> float:
	var arrAt := _span(fltS)
	var intI: int = arrAt[0]
	return lerpf(_fltCurve[intI], _fltCurve[intI + 1], arrAt[1])


## Natural ground height minus bed height at fltS: + is a cutting, - an embankment.
func cut_at(fltS: float) -> float:
	var arrAt := _span(fltS)
	var intI: int = arrAt[0]
	var fltT: float = arrAt[1]
	return lerpf(_fltGround[intI] - _fltBed[intI], _fltGround[intI + 1] - _fltBed[intI + 1], fltT)


func _span(fltS: float) -> Array:
	var intLast := _fltBed.size() - 1
	if intLast < 1:
		return [0, 0.0]
	var fltF := clampf(fltS, 0.0, float(intLast) * FLT_STEP) / FLT_STEP
	var intI := mini(int(fltF), intLast - 1)
	return [intI, fltF - float(intI)]


func _hermite(intI: int, fltT: float) -> Vector2:
	var vc2M0 := Vector2(cos(_fltHeading[intI]), sin(_fltHeading[intI])) * FLT_STEP
	var vc2M1 := Vector2(cos(_fltHeading[intI + 1]), sin(_fltHeading[intI + 1])) * FLT_STEP
	var fltT2 := fltT * fltT
	var fltT3 := fltT2 * fltT
	return _vc2Pos[intI] * (2.0 * fltT3 - 3.0 * fltT2 + 1.0) + vc2M0 * (fltT3 - 2.0 * fltT2 + fltT) \
			+ _vc2Pos[intI + 1] * (-2.0 * fltT3 + 3.0 * fltT2) + vc2M1 * (fltT3 - fltT2)


func _hermite_tangent(intI: int, fltT: float) -> Vector2:
	var vc2M0 := Vector2(cos(_fltHeading[intI]), sin(_fltHeading[intI])) * FLT_STEP
	var vc2M1 := Vector2(cos(_fltHeading[intI + 1]), sin(_fltHeading[intI + 1])) * FLT_STEP
	var fltT2 := fltT * fltT
	return _vc2Pos[intI] * (6.0 * fltT2 - 6.0 * fltT) + vc2M0 * (3.0 * fltT2 - 4.0 * fltT + 1.0) \
			+ _vc2Pos[intI + 1] * (-6.0 * fltT2 + 6.0 * fltT) + vc2M1 * (3.0 * fltT2 - 2.0 * fltT)


# ---------------------------------------------------------------- near the line (any thread)

## Distance (m) from a world point to the nearest finished track centre line, and the bed
## height there, as Vector2(distance, bed). Distance is INF when no track is within FLT_REACH.
func bed_query(fltX: float, fltZ: float) -> Vector2:
	var fltSegs := _bucket(fltX, fltZ)
	var vc2Q := Vector2(fltX, fltZ)
	var fltBest := INF
	var fltBestBed := 0.0
	for intS: int in range(0, fltSegs.size(), INT_STRIDE):
		var vc2A := Vector2(fltSegs[intS], fltSegs[intS + 1])
		var vc2AB := Vector2(fltSegs[intS + 2], fltSegs[intS + 3]) - vc2A
		var fltT := clampf((vc2Q - vc2A).dot(vc2AB) / maxf(vc2AB.length_squared(), 0.0001), 0.0, 1.0)
		var fltD := vc2Q.distance_to(vc2A + vc2AB * fltT)
		if fltD < fltBest:
			fltBest = fltD
			fltBestBed = lerpf(fltSegs[intS + 4], fltSegs[intS + 5], fltT)
	return Vector2(fltBest, fltBestBed)


## The ground at a world point once the track bed is levelled in: flat across the formation
## and its shoulder (fltFormationDrop below the bed), then a cutting or embankment face at
## fltSlopeSteepness out to where it meets the natural ground fltH. The foot of the face and
## the line where it meets the hillside are rounded off (no knife edges for the terrain grid
## to draw as jagged teeth). A face too deep to reach the hillside within FLT_REACH is made
## steeper so it does.
func shape_ground(fltX: float, fltZ: float, fltH: float) -> float:
	var vc2Q := bed_query(fltX, fltZ)
	if vc2Q.x >= FLT_REACH:
		return fltH
	var fltFormation := vc2Q.y - fltFormationDrop
	var fltOut := vc2Q.x - (fltFormationHalfWidth + fltShoulderWidth)
	if fltOut <= 0.0:
		return fltFormation
	var fltDepth := fltH - fltFormation # + cutting, - embankment.
	var fltRoom := FLT_REACH - (fltFormationHalfWidth + fltShoulderWidth) - FLT_FACE_FOOT - FLT_FACE_ROUND
	var fltSteep := maxf(fltSlopeSteepness, absf(fltDepth) / fltRoom)
	# The face, eased in over its first FLT_FACE_FOOT metres so the foot is not a crease.
	var fltRun := fltOut * fltOut / (2.0 * FLT_FACE_FOOT) if fltOut < FLT_FACE_FOOT else fltOut - FLT_FACE_FOOT * 0.5
	var fltFace := fltRun * fltSteep
	# Rounded where the face meets the hillside (smooth min / max).
	var fltK := clampf(absf(fltDepth), 0.01, FLT_FACE_ROUND)
	if fltDepth >= 0.0:
		return _smooth_min(fltH, fltFormation + fltFace, fltK)
	return -_smooth_min(-fltH, -(fltFormation - fltFace), fltK)


static func _smooth_min(fltA: float, fltB: float, fltK: float) -> float:
	var fltT := maxf(fltK - absf(fltA - fltB), 0.0) / fltK
	return minf(fltA, fltB) - fltT * fltT * fltK * 0.25


## 1 on the trodden band beside the line, fading to 0 at fltTrodHalfWidth.
func trodden(fltX: float, fltZ: float) -> float:
	var fltD := bed_query(fltX, fltZ).x
	return smoothstep(fltTrodHalfWidth, fltFormationHalfWidth + 0.5, fltD)


## True within fltTreeClearance of the track (no trees are grown there).
func keeps_trees_off(fltX: float, fltZ: float) -> bool:
	return bed_query(fltX, fltZ).x < fltTreeClearance
