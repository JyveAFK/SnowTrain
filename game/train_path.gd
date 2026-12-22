class_name TrainPath
extends RefCounted
## The way through the tracks that the train is on: a chain of pieces of track (main line,
## sidings, passing loops), each running one way along its track, joined end to end. The
## train's position is one number, p (TrainDrive.fltDistance: metres along the path, growing
## towards the front of the loco); the loco's front is at p and the last car's back at
## p - train length. Starting on the main line facing forwards, p is the main-line distance,
## until the train first takes a branch.
##
## The path is laid a little ahead of whichever end of the train leads (FLT_AHEAD metres), so
## a set of points is decided (locked) once the leading end is that close: from then on the
## train goes the way they were set. Behind the train FLT_KEEP metres are kept, so backing up
## retraces where the train came from.
##
## Drop it in: you don't; the Train makes one. tools/junction_check.gd runs one on its own.

## Metres of path laid ahead of the leading end (the points lock at this distance).
const FLT_AHEAD := 40.0
## Metres of path kept behind the trailing end.
const FLT_KEEP := 80.0

var objRoute: RailRoute
## The player's picks at the points: Vector2i(branch, end) -> true to take the branch.
var dicPoints := {}

## Pieces in order of p: {"track": int, "s0": float (distance along the track at p0),
## "dir": int (1: the track's distance grows with p), "p0": float, "p1": float,
## "points": Vector2i (the points this piece was entered by at p0, or (-1, -1))}.
var arrPieces: Array[Dictionary] = []
## True when the path ends at a buffer stop at its low / high end (or, at the high end, at the
## end of the line planned so far).
var bolDeadLow := false
var bolDeadHigh := false


func _init(objNewRoute: RailRoute = null) -> void:
	objRoute = objNewRoute


## Starts the path on track intTrack, with distance fltS along it at p = fltP, the track's
## distance growing with p when intDir is 1.
func reset(intTrack: int, fltS: float, intDir: int, fltP: float) -> void:
	arrPieces.clear()
	var fltHigh := objRoute.piece_extent(intTrack, fltS, intDir)
	var fltLow := objRoute.piece_extent(intTrack, fltS, -intDir)
	arrPieces.append(_piece(intTrack, fltS - float(intDir) * fltLow, intDir, fltP - fltLow, fltP + fltHigh, Vector2i(-1, -1)))
	bolDeadLow = false
	bolDeadHigh = false


## Lays the path to cover fltLow to fltHigh (as far as the track goes) and drops pieces
## wholly outside fltLow - FLT_KEEP to fltHigh + FLT_KEEP.
func cover(fltLow: float, fltHigh: float) -> void:
	_refresh_open_end()
	var intGuard := 0
	while arrPieces[-1].p1 < fltHigh and not bolDeadHigh and intGuard < 64:
		_extend_high()
		intGuard += 1
	intGuard = 0
	while arrPieces[0].p0 > fltLow and not bolDeadLow and intGuard < 64:
		_extend_low()
		intGuard += 1
	while arrPieces.size() > 1 and arrPieces[0].p1 < fltLow - FLT_KEEP:
		arrPieces.pop_front()
		bolDeadLow = false
	while arrPieces.size() > 1 and arrPieces[-1].p0 > fltHigh + FLT_KEEP:
		arrPieces.pop_back()
		bolDeadHigh = false
	_end_at_points(fltLow, fltHigh)


## A piece laid in one go past points it only meets from the far side (backing over a siding's,
## say) has no end there: gives it one once the train is wholly before them again, so they can be
## picked.
func _end_at_points(fltLow: float, fltHigh: float) -> void:
	var dicTop := arrPieces[-1]
	if fltHigh > float(dicTop.p0) and fltHigh < float(dicTop.p1):
		var fltEnd := fltHigh + objRoute.piece_extent(dicTop.track, _s_at(dicTop, fltHigh), dicTop.dir)
		if fltEnd < float(dicTop.p1) - 0.01:
			dicTop.p1 = fltEnd
			bolDeadHigh = false
	var dicBottom := arrPieces[0]
	if fltLow > float(dicBottom.p0) and fltLow < float(dicBottom.p1):
		var fltStart := fltLow - objRoute.piece_extent(dicBottom.track, _s_at(dicBottom, fltLow), -int(dicBottom.dir))
		if fltStart > float(dicBottom.p0) + 0.01:
			dicBottom.s0 = _s_at(dicBottom, fltStart)
			dicBottom.p0 = fltStart
			bolDeadLow = false


## Drops the pieces wholly outside fltLow to fltHigh (the train itself), so the path is laid
## again from there as the points are set now (after the points behind the train were reset).
func trim_to(fltLow: float, fltHigh: float) -> void:
	while arrPieces.size() > 1 and arrPieces[0].p1 < fltLow:
		arrPieces.pop_front()
		bolDeadLow = false
	while arrPieces.size() > 1 and arrPieces[-1].p0 > fltHigh:
		arrPieces.pop_back()
		bolDeadHigh = false


## Lowest and highest p the path reaches (-INF / INF where it goes on).
func get_low_limit() -> float:
	return arrPieces[0].p0 if bolDeadLow else -INF


func get_high_limit() -> float:
	return arrPieces[-1].p1 if bolDeadHigh else INF


## [track, distance along it] at p.
func locate(fltP: float) -> Array:
	var dicPiece := _piece_at(fltP)
	return [int(dicPiece.track), _s_at(dicPiece, fltP)]


## World position of the bed's centre line at p.
func point_at(fltP: float) -> Vector3:
	var dicPiece := _piece_at(fltP)
	return objRoute.get_track(dicPiece.track).sample_point(_s_at(dicPiece, fltP))


## Unit direction of growing p at p (the way the loco points), with the grade.
func forward_at(fltP: float) -> Vector3:
	var dicPiece := _piece_at(fltP)
	return objRoute.get_track(dicPiece.track).sample_forward(_s_at(dicPiece, fltP)) * float(dicPiece.dir)


## Rise over run going the way p grows.
func grade_at(fltP: float) -> float:
	var dicPiece := _piece_at(fltP)
	return objRoute.get_track(dicPiece.track).grade_at(_s_at(dicPiece, fltP)) * float(dicPiece.dir)


## The main-line distance beside p.
func main_distance(fltP: float) -> float:
	var dicPiece := _piece_at(fltP)
	return objRoute.main_distance(dicPiece.track, _s_at(dicPiece, fltP))


## The way the track at p runs: 1 when its distance grows with p.
func track_dir(fltP: float) -> int:
	return int(_piece_at(fltP).dir)


## When fltLow to fltHigh is all on one track: [track, lower, higher] in main-line distances
## (beside the main line on a branch). Else [].
func span(fltLow: float, fltHigh: float) -> Array:
	var dicA := _piece_at(fltLow)
	var dicB := _piece_at(fltHigh)
	if int(dicA.track) != int(dicB.track):
		return []
	# Same track: it must also not have left it in between (a loop and back).
	var fltEnds := INF
	for dicPiece: Dictionary in arrPieces:
		if dicPiece.p1 <= fltLow or dicPiece.p0 >= fltHigh:
			continue
		if int(dicPiece.track) != int(dicA.track):
			return []
		# Nor be across the place where a closed line's distances start again.
		if fltEnds != INF and absf(float(dicPiece.s0) - fltEnds) > 1.0:
			return []
		fltEnds = _s_at(dicPiece, dicPiece.p1)
	var fltA := objRoute.main_distance(dicA.track, _s_at(dicA, fltLow))
	var fltB := objRoute.main_distance(dicB.track, _s_at(dicB, fltHigh))
	return [int(dicA.track), minf(fltA, fltB), maxf(fltA, fltB)]


## True when a set of points is under the train or just ahead of it (in the laid path), so
## it can't be changed now.
func is_locked(vc2iKey: Vector2i) -> bool:
	for dicPiece: Dictionary in arrPieces:
		if (dicPiece.points as Vector2i) == vc2iKey or (dicPiece.get("points_low", Vector2i(-1, -1)) as Vector2i) == vc2iKey:
			return true
	return false


## The next set of points ahead of p going intDir (1: growing p), within fltReach metres:
## {"points": Vector2i(branch, end), "distance": metres, "locked": already laid in the path},
## or {} when there are none that near. Walks the laid path first, then the tracks beyond it
## as the points are set now.
func next_points(fltP: float, intDir: int, fltReach: float) -> Dictionary:
	# Within the laid path.
	if intDir > 0:
		for dicPiece: Dictionary in arrPieces:
			if dicPiece.p0 > fltP + 0.01 and (dicPiece.points as Vector2i).x >= 0:
				var fltAway := float(dicPiece.p0) - fltP
				return {"points": dicPiece.points, "distance": fltAway, "locked": true} if fltAway <= fltReach else {}
	else:
		for intI: int in range(arrPieces.size() - 1, -1, -1):
			var dicPiece := arrPieces[intI]
			if dicPiece.p1 < fltP - 0.01 and (dicPiece.get("points_low", Vector2i(-1, -1)) as Vector2i).x >= 0:
				var fltAway := fltP - float(dicPiece.p1)
				return {"points": dicPiece.points_low, "distance": fltAway, "locked": true} if fltAway <= fltReach else {}
	# Beyond the laid path, as the points are set now.
	var dicEnd := arrPieces[-1] if intDir > 0 else arrPieces[0]
	if (intDir > 0 and bolDeadHigh) or (intDir < 0 and bolDeadLow):
		return {}
	var fltEndP: float = dicEnd.p1 if intDir > 0 else dicEnd.p0
	var fltWalked := absf(fltEndP - fltP)
	var intTrack := int(dicEnd.track)
	var intTrackDir := int(dicEnd.dir) * intDir
	var fltS := _s_at(dicEnd, fltEndP)
	var intGuard := 0
	while fltWalked <= fltReach and intGuard < 32:
		intGuard += 1
		var arrNext := objRoute.cross(intTrack, fltS, intTrackDir, dicPoints)
		if arrNext.is_empty():
			return {}
		var vc2iKey: Vector2i = arrNext[3]
		if vc2iKey.x >= 0:
			return {"points": vc2iKey, "distance": fltWalked, "locked": false}
		intTrack = arrNext[0]
		fltS = arrNext[1]
		intTrackDir = arrNext[2]
		if objRoute.is_open_end(intTrack, fltS, intTrackDir):
			return {}
		var fltGo := objRoute.piece_extent(intTrack, fltS, intTrackDir)
		fltWalked += fltGo
		fltS += float(intTrackDir) * fltGo
	return {}


## Walks from p going intDir (1: growing p) for up to fltReach metres, first along the laid
## path, then on along the tracks as the points are set now, calling
## cbVisit(track, from, to, track direction, metres walked at from, points) for each stretch
## of one track, where points is the Vector2i(branch, end) it was entered by ((-1, -1) for
## none). Stops when cbVisit returns true, at a buffer stop or at the end of the planned line.
func walk(fltP: float, intDir: int, fltReach: float, cbVisit: Callable) -> void:
	var vc2iNone := Vector2i(-1, -1)
	var fltWalked := 0.0
	var arrOrder: Array[Dictionary] = []
	for dicPiece: Dictionary in arrPieces:
		if (intDir > 0 and dicPiece.p1 >= fltP) or (intDir < 0 and dicPiece.p0 <= fltP):
			arrOrder.append(dicPiece)
	if intDir < 0:
		arrOrder.reverse()
	var bolFirst := true
	for dicPiece: Dictionary in arrOrder:
		var fltFrom: float = clampf(fltP, dicPiece.p0, dicPiece.p1) if bolFirst else (dicPiece.p0 if intDir > 0 else dicPiece.p1)
		var fltTo: float = dicPiece.p1 if intDir > 0 else dicPiece.p0
		var vc2iKey := vc2iNone
		if not bolFirst:
			vc2iKey = dicPiece.points if intDir > 0 else dicPiece.get("points_low", vc2iNone)
		bolFirst = false
		if cbVisit.call(int(dicPiece.track), _s_at(dicPiece, fltFrom), _s_at(dicPiece, fltTo), int(dicPiece.dir) * intDir, fltWalked, vc2iKey):
			return
		fltWalked += absf(fltTo - fltFrom)
		if fltWalked > fltReach:
			return
	if (intDir > 0 and bolDeadHigh) or (intDir < 0 and bolDeadLow) or arrOrder.is_empty():
		return
	var dicEnd := arrOrder[-1]
	var intTrack := int(dicEnd.track)
	var intTrackDir := int(dicEnd.dir) * intDir
	var fltS := _s_at(dicEnd, dicEnd.p1 if intDir > 0 else dicEnd.p0)
	var intGuard := 0
	while fltWalked <= fltReach and intGuard < 64:
		intGuard += 1
		if objRoute.is_open_end(intTrack, fltS, intTrackDir):
			return
		var arrNext := objRoute.cross(intTrack, fltS, intTrackDir, dicPoints)
		if arrNext.is_empty():
			return
		intTrack = arrNext[0]
		fltS = arrNext[1]
		intTrackDir = arrNext[2]
		var fltGo := objRoute.piece_extent(intTrack, fltS, intTrackDir)
		var fltEnd := fltS + float(intTrackDir) * fltGo
		if cbVisit.call(intTrack, fltS, fltEnd, intTrackDir, fltWalked, arrNext[3]):
			return
		fltWalked += fltGo
		fltS = fltEnd


# ---------------------------------------------------------------- inside

func _piece(intTrack: int, fltS0: float, intDir: int, fltP0: float, fltP1: float, vc2iPoints: Vector2i) -> Dictionary:
	return {"track": intTrack, "s0": fltS0, "dir": intDir, "p0": fltP0, "p1": fltP1, "points": vc2iPoints}


func _piece_at(fltP: float) -> Dictionary:
	for dicPiece: Dictionary in arrPieces:
		if fltP <= dicPiece.p1:
			return dicPiece
	return arrPieces[-1]


func _s_at(dicPiece: Dictionary, fltP: float) -> float:
	return float(dicPiece.s0) + float(dicPiece.dir) * (clampf(fltP, dicPiece.p0, dicPiece.p1) - float(dicPiece.p0))


## The top piece may run to the end of the line planned so far: stretch it as the line grows
## (up to the next points).
func _refresh_open_end() -> void:
	var dicTop := arrPieces[-1]
	if int(dicTop.track) >= 0 or int(dicTop.dir) < 0:
		return
	var fltReach := float(dicTop.p0) + objRoute.piece_extent(-1, float(dicTop.s0), 1)
	if fltReach > float(dicTop.p1) + 0.001:
		dicTop.p1 = fltReach
		bolDeadHigh = false


func _extend_high() -> void:
	var dicTop := arrPieces[-1]
	var fltS := _s_at(dicTop, dicTop.p1)
	if objRoute.is_open_end(dicTop.track, fltS, dicTop.dir):
		bolDeadHigh = true # Waits for the planner (the line ends here for now).
		return
	var arrNext := objRoute.cross(dicTop.track, fltS, dicTop.dir, dicPoints)
	if arrNext.is_empty():
		bolDeadHigh = true
		return
	var intTrack: int = arrNext[0]
	var fltS2: float = arrNext[1]
	var intDir: int = arrNext[2]
	var fltGo := objRoute.piece_extent(intTrack, fltS2, intDir)
	arrPieces.append(_piece(intTrack, fltS2, intDir, dicTop.p1, float(dicTop.p1) + fltGo, arrNext[3]))


func _extend_low() -> void:
	var dicBottom := arrPieces[0]
	var fltS := float(dicBottom.s0)
	var arrNext := objRoute.cross(dicBottom.track, fltS, -int(dicBottom.dir), dicPoints)
	if arrNext.is_empty():
		bolDeadLow = true
		return
	var intTrack: int = arrNext[0]
	var fltS2: float = arrNext[1]
	var intDir: int = arrNext[2] # Along the new track going down p.
	var fltGo := objRoute.piece_extent(intTrack, fltS2, intDir)
	var dicNew := _piece(intTrack, fltS2 + float(intDir) * fltGo, -intDir, float(dicBottom.p0) - fltGo, dicBottom.p0, Vector2i(-1, -1))
	# Points picked going down p: kept on the piece below them (entered at its p1).
	dicNew["points_low"] = arrNext[3]
	arrPieces.push_front(dicNew)
