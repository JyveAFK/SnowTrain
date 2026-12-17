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
## Stations (RailStation) are picked along the line as it is planned, without changing
## where it goes: the first stands at the buffer stop, then one every fltStationSpacingMin
## to fltStationSpacingMax metres (seeded), at the first stretch past that which is straight
## (or a very gentle curve) over even ground; the longer none is found, the less fussy it
## gets. The bed eases to level before the platform and stays level along it, and
## shape_ground() levels a yard fltYardWidth out on the platform side (tapering off past
## the platform ends) for the station buildings.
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
const FLT_STATION_TAPER := 40.0 # m past each platform end over which the yard narrows back.
const INT_STATION_TAIL := 2 # Nodes past a platform that must be planned before it is picked.
const INT_LEVEL_LEAD := 10 # Nodes before a platform over which the bed eases to level.
const FLT_LEVEL_EASE := 0.0036 # Most the grade changes per node there (a little quicker than usual).
const FLT_FIRST_PLATFORM := 15.0 # m from the buffer stop to the first platform.
const FLT_SITE_SEARCH := 1500.0 # m past the wanted spot that a good site is looked for, then a fair one.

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
## Stations: metres between one platform and the next (picked at random in this range, the
## same for the same seed), platform length (m) and how far from the centre line the ground
## is levelled on the platform side (m).
var fltStationSpacingMin := 1500.0
var fltStationSpacingMax := 3500.0
var fltPlatformLength := 120.0
var fltYardWidth := 24.0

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
var _arrStations: Array[RailStation] = []
## start, end, side for each station, for the ground queries on other threads (never
## changed once stored; a new array replaces it).
var _fltStationRanges := PackedFloat32Array()
var _fltNextStationAt := 0.0
var _intNextSite := 0 # First node not yet looked at as a platform start.
var _rngStations := RandomNumberGenerator.new()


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
	_rngStations.seed = hash(Vector2i(intSeed, 4241))
	var vc2StartDir := Vector2(cos(_fltStartHeading), sin(_fltStartHeading))
	_add_station(FLT_FIRST_PLATFORM, vc2Best + vc2StartDir * (FLT_FIRST_PLATFORM + fltPlatformLength * 0.5), _fltStartHeading)
	_intNextSite = 0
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
	_look_for_station()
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
		var intLevel := _station_level(intI)
		if intI > 0 and intLevel == 2:
			# Level along the platform.
			_fltBedGrade = 0.0
			fltBed = _fltBed[intI - 1]
		elif intI > 0:
			# Smoothed ground over the window, nearer nodes counting more.
			var fltTarget := 0.0
			var fltWeights := 0.0
			for intJ: int in range(maxi(intI - INT_BED_BACK, 0), intI + INT_BED_LOOK):
				var fltW := 1.0 / (1.0 + absf(float(intJ - intI)) * 0.1)
				fltTarget += _fltGround[intJ] * fltW
				fltWeights += fltW
			fltTarget /= fltWeights
			var fltWant := clampf((fltTarget - _fltBed[intI - 1]) / 60.0, -fltMaxGrade, fltMaxGrade)
			var fltEase := fltGradeEase
			if intLevel == 1:
				fltWant = 0.0 # Easing to level before a platform.
				fltEase = maxf(fltGradeEase, FLT_LEVEL_EASE)
			_fltBedGrade = move_toward(_fltBedGrade, fltWant, fltEase)
			fltBed = _fltBed[intI - 1] + _fltBedGrade * FLT_STEP
		_mtxLock.lock()
		_fltBed.append(fltBed)
		if intI > 0:
			_register_segment(intI - 1)
		_mtxLock.unlock()


## 2 when node intI is along a platform (or just past either end), 1 in the INT_LEVEL_LEAD
## nodes before one, 0 elsewhere.
func _station_level(intI: int) -> int:
	var fltD := float(intI) * FLT_STEP
	for intK: int in range(_arrStations.size() - 1, -1, -1):
		var objStation := _arrStations[intK]
		if fltD > objStation.fltEnd + FLT_STEP:
			return 0
		if fltD >= objStation.fltStart - FLT_STEP:
			return 2
		if fltD >= objStation.fltStart - FLT_STEP - float(INT_LEVEL_LEAD) * FLT_STEP:
			return 1
	return 0


## Looks at the newly planned nodes as places for the next platform to start, once the
## line is fltStationSpacingMin to fltStationSpacingMax past the last one. A good site is
## straight or nearly (radius over 1000 m), the ground along it rising or falling under
## 10 m, gentle across, and near the height the line is heading for; after FLT_SITE_SEARCH a
## fair one will do (radius over 400 m, 20 m, steeper across, within 25 m of the line's
## height); after twice that a poor one (radius 300 m, within 40 m); after three times that,
## the next place there is.
func _look_for_station() -> void:
	var intPlatform := ceili(fltPlatformLength / FLT_STEP)
	var intLastStart := _vc2Pos.size() - 1 - intPlatform - INT_STATION_TAIL
	# The bed must not have reached the levelling lead yet.
	_intNextSite = maxi(_intNextSite, _vc2Pos.size() - INT_BED_LOOK + INT_LEVEL_LEAD + 1)
	while _intNextSite <= intLastStart:
		var intI := _intNextSite
		_intNextSite += 1
		var fltStart := float(intI) * FLT_STEP
		if fltStart < _fltNextStationAt:
			continue
		var fltPast := fltStart - _fltNextStationAt
		var intGrade := mini(floori(fltPast / FLT_SITE_SEARCH), 3)
		if intGrade < 3 and not _site_ok(intI, intPlatform, intGrade):
			continue
		var intMid := intI + floori(intPlatform / 2.0)
		_add_station(fltStart, _vc2Pos[intMid], _fltHeading[intMid])
		_intNextSite = intI + intPlatform + 1
		return


## Is a platform starting at node intI a site of this grade (0 good, 1 fair, 2 poor)?
func _site_ok(intI: int, intPlatform: int, intGrade: int) -> bool:
	var arrRadius: Array[float] = [1000.0, 400.0, 300.0]
	var arrRange: Array[float] = [10.0, 20.0, 40.0]
	var arrCut: Array[float] = [10.0, 25.0, 40.0]
	var fltMaxCurve := 1.0 / arrRadius[intGrade]
	var fltLow := INF
	var fltHigh := -INF
	for intJ: int in range(intI - 2, intI + intPlatform + INT_STATION_TAIL + 1):
		if absf(_fltCurve[intJ]) > fltMaxCurve:
			return false
		fltLow = minf(fltLow, _fltGround[intJ])
		fltHigh = maxf(fltHigh, _fltGround[intJ])
	if fltHigh - fltLow > arrRange[intGrade]:
		return false
	# Near the height the line is heading for (no station deep in a cutting or high up).
	if absf(_fltGround[intI + floori(intPlatform / 2.0)] - _fltPlanBed) > arrCut[intGrade]:
		return false
	# Not where the line passes near itself (the yard would be levelled for both).
	for intJ: int in range(intI - 4, intI + intPlatform + INT_STATION_TAIL + 1, 4):
		if _near_old_track(_vc2Pos[intJ], intI - 40):
			return false
	var intMid := intI + floori(intPlatform / 2.0)
	var vc2Mid := _vc2Pos[intMid]
	var vc2Side := Vector2(-sin(_fltHeading[intMid]), cos(_fltHeading[intMid])) * 20.0
	var fltCross := absf(_ground(vc2Mid + vc2Side) - _ground(vc2Mid - vc2Side)) / 40.0
	return intGrade == 2 or fltCross < (0.2 if intGrade == 0 else 0.3)


## Adds a station whose platform starts at fltStart; vc2Mid is about where its middle is
## and fltA the heading there. The platform goes on the side where the ground is nearer the
## line's height (less earthwork for the yard).
func _add_station(fltStart: float, vc2Mid: Vector2, fltA: float) -> void:
	var objStation := RailStation.new()
	objStation.intIndex = _arrStations.size()
	objStation.fltStart = fltStart
	objStation.fltEnd = fltStart + fltPlatformLength
	var vc2Right := Vector2(-sin(fltA), cos(fltA)) * 15.0
	var fltG := _ground(vc2Mid)
	var fltRight := absf(_ground(vc2Mid + vc2Right) - fltG) + absf(_ground(vc2Mid + vc2Right * 1.6) - fltG)
	var fltLeft := absf(_ground(vc2Mid - vc2Right) - fltG) + absf(_ground(vc2Mid - vc2Right * 1.6) - fltG)
	objStation.intSide = 1 if fltRight <= fltLeft else -1
	objStation.strName = RailStation.make_name(intSeed, objStation.intIndex)
	_arrStations.append(objStation)
	_fltNextStationAt = objStation.fltEnd + _rngStations.randf_range(fltStationSpacingMin, fltStationSpacingMax)
	_mtxLock.lock()
	var fltNew := _fltStationRanges.duplicate()
	fltNew.append_array([objStation.fltStart, objStation.fltEnd, float(objStation.intSide)])
	_fltStationRanges = fltNew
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


## Number of stations planned so far.
func get_station_count() -> int:
	return _arrStations.size()


func get_station(intIndex: int) -> RailStation:
	if intIndex < 0 or intIndex >= _arrStations.size():
		return null
	return _arrStations[intIndex]


## The station whose platform the stretch fltBack to fltFront (m along the line) stands
## beside, or null.
func station_holding(fltBack: float, fltFront: float) -> RailStation:
	for objStation: RailStation in _arrStations:
		if objStation.fltStart > fltFront + 10.0:
			return null
		if objStation.holds(fltBack, fltFront):
			return objStation
	return null


## The next station ahead of fltLead (the leading end of the train) going in intDirection,
## or null (none planned yet, or none behind when going backwards).
func station_ahead(fltLead: float, intDirection: int) -> RailStation:
	if intDirection > 0:
		for objStation: RailStation in _arrStations:
			if objStation.stop_at(1) > fltLead - 1.0:
				return objStation
		return null
	for intK: int in range(_arrStations.size() - 1, -1, -1):
		if _arrStations[intK].stop_at(-1) < fltLead + 1.0:
			return _arrStations[intK]
	return null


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
	var vc4Q := track_query(fltX, fltZ)
	return Vector2(vc4Q.x, vc4Q.y)


## Like bed_query(), plus where along the line the nearest point is (m) and which side the
## point is on (1 right going forwards, -1 left): Vector4(distance, bed, along, side).
func track_query(fltX: float, fltZ: float) -> Vector4:
	var fltSegs := _bucket(fltX, fltZ)
	var vc2Q := Vector2(fltX, fltZ)
	var fltBest := INF
	var fltBestBed := 0.0
	var fltAlong := 0.0
	var fltSide := 1.0
	for intS: int in range(0, fltSegs.size(), INT_STRIDE):
		var vc2A := Vector2(fltSegs[intS], fltSegs[intS + 1])
		var vc2AB := Vector2(fltSegs[intS + 2], fltSegs[intS + 3]) - vc2A
		var fltT := clampf((vc2Q - vc2A).dot(vc2AB) / maxf(vc2AB.length_squared(), 0.0001), 0.0, 1.0)
		var fltD := vc2Q.distance_to(vc2A + vc2AB * fltT)
		if fltD < fltBest:
			fltBest = fltD
			fltBestBed = lerpf(fltSegs[intS + 4], fltSegs[intS + 5], fltT)
			fltAlong = (fltSegs[intS + 6] + fltT) * FLT_STEP
			fltSide = 1.0 if (vc2Q - vc2A).dot(Vector2(-vc2AB.y, vc2AB.x)) >= 0.0 else -1.0
	return Vector4(fltBest, fltBestBed, fltAlong, fltSide)


## How far from the centre line the ground is flat (m) at a track_query() result: the
## formation and its shoulder, or wider on a station's platform side (the yard).
func flat_half_width(vc4Q: Vector4) -> float:
	var fltBase := fltFormationHalfWidth + fltShoulderWidth
	_mtxLock.lock()
	var fltRanges := _fltStationRanges
	_mtxLock.unlock()
	var intCount := floori(fltRanges.size() / 3.0)
	if intCount == 0:
		return fltBase
	# Last station starting before the far end of this one's taper (binary search).
	var intLo := 0
	var intHi := intCount - 1
	var fltFind := vc4Q.z + FLT_STATION_TAPER
	if fltRanges[0] > fltFind:
		return fltBase
	while intLo < intHi:
		var intMid := floori((intLo + intHi + 1) / 2.0)
		if fltRanges[intMid * 3] <= fltFind:
			intLo = intMid
		else:
			intHi = intMid - 1
	var fltStart := fltRanges[intLo * 3]
	var fltEnd := fltRanges[intLo * 3 + 1]
	if fltRanges[intLo * 3 + 2] != vc4Q.w:
		return fltBase
	var fltF := smoothstep(fltStart - FLT_STATION_TAPER, fltStart, vc4Q.z) * smoothstep(fltEnd + FLT_STATION_TAPER, fltEnd, vc4Q.z)
	return lerpf(fltBase, maxf(fltYardWidth, fltBase), fltF)


## True within fltExtra metres of the flat ground beside the line (formation or yard).
func near_flat(fltX: float, fltZ: float, fltExtra: float) -> bool:
	var vc4Q := track_query(fltX, fltZ)
	if vc4Q.x >= FLT_REACH:
		return false
	return vc4Q.x < flat_half_width(vc4Q) + fltExtra


## The ground at a world point once the track bed is levelled in: flat across the formation
## and its shoulder (fltFormationDrop below the bed), then a cutting or embankment face at
## fltSlopeSteepness out to where it meets the natural ground fltH. The foot of the face and
## the line where it meets the hillside are rounded off (no knife edges for the terrain grid
## to draw as jagged teeth). A face too deep to reach the hillside within FLT_REACH is made
## steeper so it does.
func shape_ground(fltX: float, fltZ: float, fltH: float) -> float:
	var vc4Q := track_query(fltX, fltZ)
	if vc4Q.x >= FLT_REACH:
		return fltH
	var fltFlat := flat_half_width(vc4Q)
	var fltFormation := vc4Q.y - fltFormationDrop
	var fltOut := vc4Q.x - fltFlat
	if fltOut <= 0.0:
		return fltFormation
	var fltDepth := fltH - fltFormation # + cutting, - embankment.
	var fltRoom := FLT_REACH - fltFlat - FLT_FACE_FOOT - FLT_FACE_ROUND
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
	var vc4Q := track_query(fltX, fltZ)
	if vc4Q.x >= FLT_REACH:
		return 0.0
	var fltFlat := flat_half_width(vc4Q)
	var fltBase := fltFormationHalfWidth + fltShoulderWidth
	# A station yard is trodden all over, out to just past its flat ground.
	var fltOuter := maxf(fltTrodHalfWidth, fltFlat + 2.0)
	var fltInner := fltFormationHalfWidth + 0.5 if fltFlat <= fltBase + 0.01 else maxf(fltFormationHalfWidth + 0.5, fltFlat - 4.0)
	return smoothstep(fltOuter, fltInner, vc4Q.x)


## True within fltTreeClearance of the track, or near a station yard (no trees are grown there).
func keeps_trees_off(fltX: float, fltZ: float) -> bool:
	var vc4Q := track_query(fltX, fltZ)
	if vc4Q.x >= FLT_REACH:
		return false
	return vc4Q.x < maxf(fltTreeClearance, flat_half_width(vc4Q) + 6.0)
