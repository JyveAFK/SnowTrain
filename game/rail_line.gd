class_name RailLine
extends RefCounted
## The whole line: the route the train is on (objRoute) and its valley forks (RailFork). Plans
## it ahead, finds places for forks, changes the route the train is on, cuts off the side it
## didn't take, and packs the lot up for the save.
##
## Kinds of line (Shape), picked with the seed (GameSettings.line_shape()):
## - ENDLESS: goes on for ever, now and then with a valley fork.
## - SHUTTLE: a short valley line of 4 or 5 stations with a buffer stop at each end, driven back
##   and forth.
## - LAKE_LOOP: closed round a frozen lake, with 4 stations (the lake is made by
##   SnowMountainSettings.bolLake, which has to be set too).
##
## Forks are rare, and there may be none on a seed: from fltScanAt on, every FLT_SCAN_STEP metres,
## a loose look (RailRoute.fork_side_here()) says whether open, mostly level ground lies on the
## side the line isn't heading for. If so the line itself is planned on past its next station,
## then a copy of it is steered off to that side past a station of its own (tried out of sight,
## 9 km ahead of the train). Only when both sides turn out well does it become a fork. After
## one, none for FLT_FORK_APART metres and more, so the last one is always decided by then.
##
## Drop it in: the Railway makes one (make()) and calls search() on a worker thread and commit() on
## the main thread, never both at once; plan_step() does one of each. get_line() and lay() save it
## and lay it again.

enum Shape { ENDLESS, SHUTTLE, LAKE_LOOP }

const ARR_SHAPE_NAMES: Array[String] = ["Endless line", "Valley line, there and back", "Round the lake"]
## Forks: the first place looked at (m, plus up to the spread), metres from one to where the next
## is looked for (plus up to the spread), and between looks.
const FLT_FIRST_FORK := 5000.0
const FLT_FORK_APART := 25000.0
const FLT_FORK_SPREAD := 10000.0
const FLT_SCAN_STEP := 100.0
## Metres to go on before looking again after a try that didn't work out.
const FLT_SCAN_SKIP := 1500.0
## Most the look-ahead cost of turning off may be (RailRoute.choose_curve()'s cost).
const FLT_FORK_COST := 130.0
## A side is given up when its first station is further past the points than this (m).
const FLT_SIDE_MOST := 7000.0
## The two sides must be this far apart (m) from FLT_PARTED metres past the points on.
const FLT_SIDES_APART := 75.0
const FLT_PARTED := 550.0
## A side may have this share of its length in earthworks over FLT_DEEP metres.
const FLT_DEEP := 20.0
const FLT_DEEP_SHARE := 0.25
const INT_ALL_OLD := 0x7FFFFFFF # RailRoute.keep_old_way() for a whole line.

## Sent when a fork has been added, decided, or the train has changed sides (the routes and what
## is drawn of them have to be looked at again).
signal forks_changed

var objRoute: RailRoute
var objGround: LineGround
var arrForks: Array[RailFork] = []
## Metres along the line from which a place for the next fork is looked for (INF: no more forks).
var fltScanAt := INF
## For planning a saved line afresh: the side taken at each fork (true: objB), in order.
var arrSidesTaken: Array[bool] = []

var _objTry: RailFork # A fork being tried out.
var _objTurned: RailRoute # Its other side, waiting for the first one to be planned.
var _objStep: RailRoute # The route the running search is for, and its answers.
var _fltStepK := 0.0
var _intStepSide := 0


## Makes and starts a line on these world settings and hands it to them (their ground is levelled
## under it from then on). objNew has the planner's own settings already set. With bolForks off
## the line never forks.
static func make(resSettings: SnowMountainSettings, enmShape: Shape, vc2Near: Vector2, objNew: RailRoute, bolForks: bool = true) -> RailLine:
	var objLine := RailLine.new()
	objLine.objRoute = objNew
	var rngLine := RandomNumberGenerator.new()
	rngLine.seed = hash(Vector2i(objNew.intSeed, 3391))
	match enmShape:
		Shape.LAKE_LOOP:
			objNew.start_loop(resSettings.vc2Lake, func(fltAngle: float) -> float: return resSettings.shore_radius(fltAngle) + SnowMountainSettings.FLT_SHORE_LINE)
		Shape.SHUTTLE:
			objNew.intEndStation = rngLine.randi_range(3, 4)
			objNew.start(vc2Near)
		_:
			objNew.start(vc2Near)
			if bolForks:
				objLine.fltScanAt = snappedf(FLT_FIRST_FORK + rngLine.randf() * FLT_FORK_SPREAD, FLT_SCAN_STEP)
	objLine.objGround = LineGround.new(objNew)
	resSettings.objRoute = objNew
	resSettings.objGround = objLine.objGround
	return objLine


# ---------------------------------------------------------------- planning

## True while there is planning to do for the line to reach fltTo metres (on both sides of a fork
## not decided yet), or a fork is being tried out.
func needs_step(fltTo: float) -> bool:
	return _next_route(fltTo) != null


## True while a place for a fork is being tried out.
func is_trying_fork() -> bool:
	return _objTry != null


func _next_route(fltTo: float) -> RailRoute:
	if _objTry != null:
		return objRoute if _objTry.objB == null else _objTry.objB
	var objNext: RailRoute = null
	if not objRoute.is_finished() and objRoute.get_length() < fltTo:
		objNext = objRoute
	var objFork := get_open_fork()
	if objFork != null:
		var objOther := objFork.get_other()
		if objOther.get_length() < fltTo and (objNext == null or objOther.get_length() < objNext.get_length()):
			objNext = objOther
	return objNext


## The slow half of a step: the next look-ahead for whichever route needs it (fltTo as for
## needs_step()). Only reads the routes; any thread.
func search(fltTo: float) -> void:
	_objStep = _next_route(fltTo)
	_intStepSide = 0
	if _objStep == null:
		return
	var fltTail := _objStep.get_planned_length()
	if _objTry == null and _objStep == objRoute and get_open_fork() == null and fltTail >= fltScanAt and fposmod(fltTail, 100.0) < 0.5:
		_intStepSide = _objStep.fork_side_here(FLT_FORK_COST)
		fltScanAt = fltTail + FLT_SCAN_STEP
	_fltStepK = _objStep.choose_curve()


## The quick half: lays what search() chose. Main thread, with no search running.
func commit() -> void:
	if _objStep == null:
		return
	if _intStepSide != 0:
		_begin_try(_intStepSide)
	_objStep.commit_step(_fltStepK)
	_objStep = null
	if _objTry != null:
		_follow_try()


func plan_step(fltTo: float = INF) -> void:
	search(fltTo)
	commit()


# ---------------------------------------------------------------- forks

## The fork the train hasn't decided yet, or null (only the last one can be).
func get_open_fork() -> RailFork:
	return null if arrForks.is_empty() or arrForks[-1].bolDecided else arrForks[-1]


func _begin_try(intSide: int) -> void:
	_objTry = RailFork.new()
	_objTry.fltAt = objRoute.get_planned_length()
	_objTry.intChoice = objRoute.get_choice_count()
	_objTry.intSide = intSide
	_objTry.intStation = objRoute.get_station_count()
	_objTry.objA = objRoute
	_objTurned = objRoute.copy()


func _follow_try() -> void:
	var bolFirst := _objTry.objB == null
	var objNow := objRoute if bolFirst else _objTry.objB
	if objNow.get_station(_objTry.intStation) == null:
		if objNow.get_length() > _objTry.fltAt + FLT_SIDE_MOST:
			_drop_try("no station on the %s side" % ("first" if bolFirst else "second"))
		return
	var fltEnd := _side_end(objNow)
	# Laid far enough past the station to cut it there.
	if objNow.get_length() < fltEnd + float(RailRoute.INT_SPAN_WAIT + 1) * RailRoute.FLT_STEP:
		return
	if not _side_ok(objNow):
		_drop_try("the %s side doesn't suit" % ("first" if bolFirst else "second"))
	elif bolFirst:
		_objTry.objB = _objTurned
		_objTry.objB.branch_off(objRoute, _objTry.intSide, fltEnd)
	elif not _sides_apart():
		_drop_try("the sides stay too close")
	else:
		var objFork := _objTry
		_objTry = null
		_objTurned = null
		_add_fork(objFork)
		if objFork.intIndex < arrSidesTaken.size():
			# Planning a saved line afresh: this one was decided long ago.
			if arrSidesTaken[objFork.intIndex]:
				change_side()
			decide()


func _drop_try(strWhy: String) -> void:
	print("[RailLine] no fork at %.0f m after all: %s" % [_objTry.fltAt, strWhy])
	fltScanAt = maxf(fltScanAt, snappedf(_objTry.fltAt + FLT_SCAN_SKIP, 100.0))
	_objTry = null
	_objTurned = null


## Where a side would be cut: just past its first station.
func _side_end(objSide: RailRoute) -> float:
	return ceilf((objSide.get_station(_objTry.intStation).fltEnd + RailRoute.FLT_SIDING_TAIL) / RailRoute.FLT_STEP) * RailRoute.FLT_STEP


## A side will do as a spur: its first station stands on the line itself, nothing else is going on
## by the points or up to the station (it has to work as one long siding), and it isn't all cuttings.
func _side_ok(objSide: RailRoute) -> bool:
	var fltAt := _objTry.fltAt
	var fltEnd := _side_end(objSide)
	var objStation := objSide.get_station(_objTry.intStation)
	if objStation.intBranch >= 0 or objStation.fltStart < fltAt + RailRoute.FLT_FORK_CLEAR:
		return false
	for intI: int in objSide.get_branch_count():
		var objBranch := objSide.get_branch(intI)
		if objBranch.get_main_end() > fltAt - 200.0 and objBranch.fltJoinAt < fltEnd:
			return false
	for intI: int in objSide.get_tunnel_count():
		var objTunnel := objSide.get_tunnel(intI)
		if objTunnel.fltTo > fltAt - 200.0 and objTunnel.fltFrom < fltAt + RailRoute.FLT_FORK_CLEAR:
			return false
		if objTunnel.fltFrom < fltEnd and objTunnel.fltTo > fltEnd - 100.0:
			return false
	if objSide.crosses_between(fltAt - 200.0, fltEnd + 100.0):
		return false
	var intDeep := 0
	var intCount := 0
	var fltS := fltAt
	while fltS < fltEnd:
		intCount += 1
		if absf(objSide.cut_at(fltS)) > FLT_DEEP:
			intDeep += 1
		fltS += 20.0
	return float(intDeep) <= FLT_DEEP_SHARE * float(intCount)


## The second side keeps well away from the first once they have parted.
func _sides_apart() -> bool:
	var intFrom := int(_objTry.fltAt / RailRoute.FLT_STEP)
	var intTo := int(_side_end(_objTry.objA) / RailRoute.FLT_STEP)
	var fltS := _objTry.fltAt + 200.0
	while fltS < _side_end(_objTry.objB) + 100.0:
		var vc3P := _objTry.objB.sample_point(fltS)
		var fltD := _objTry.objA.range_query(vc3P.x, vc3P.z, intFrom, intTo).x
		if fltD < (FLT_SIDES_APART if fltS > _objTry.fltAt + FLT_PARTED else 20.0):
			return false
		fltS += 10.0
	return true


func _add_fork(objFork: RailFork) -> void:
	objFork.intIndex = arrForks.size()
	objFork.objStationA = objFork.objA.get_station(objFork.intStation)
	objFork.objStationB = objFork.objB.get_station(objFork.intStation)
	_objTry = objFork # (For _side_end().)
	objFork.fltEndA = _side_end(objFork.objA)
	objFork.fltEndB = _side_end(objFork.objB)
	_objTry = null
	# From here on the first side keeps off the second one's spur too.
	objFork.objA.avoid(objFork.objB, int(objFork.fltAt / RailRoute.FLT_STEP), int(objFork.fltEndB / RailRoute.FLT_STEP))
	arrForks.append(objFork)
	var rngNext := RandomNumberGenerator.new()
	rngNext.seed = hash(Vector3i(objRoute.intSeed, arrForks.size(), 3391))
	fltScanAt = snappedf(objFork.fltAt + FLT_FORK_APART + rngNext.randf() * FLT_FORK_SPREAD, FLT_SCAN_STEP)
	_set_sides()
	print("[RailLine] valley fork at %.0f m: stations at %.0f m and, to the %s, %.0f m" % [objFork.fltAt, objFork.objStationA.fltStart,
		"right" if objFork.intSide > 0 else "left", objFork.objStationB.fltStart])


## Numbers the sides of the last fork for the one the train is on, and hands the ground every route.
func _set_sides() -> void:
	var objFork := arrForks[-1]
	var intNumber := objFork.get_number()
	objRoute = objFork.get_main()
	var objOther := objFork.get_other()
	objFork.get_main_station().put_on_line(objRoute.intSeed, objFork.intStation)
	objFork.get_other_station().put_on_spur(objRoute.intSeed, intNumber, objFork.fltAt, objFork.intStation - 1)
	var arrSpurs := objRoute.get_spurs().filter(func(objOld: RailBranch) -> bool: return objOld.intIndex != intNumber)
	objOther.set_spurs(arrSpurs.duplicate())
	var objSpur := RailBranch.new(objRoute)
	objSpur.enmKind = RailBranch.Kind.SPUR
	objSpur.intIndex = intNumber
	objSpur.intSide = -objFork.intSide if objFork.bolOnB else objFork.intSide
	objSpur.fltJoinAt = objFork.fltAt
	objSpur.objSide = objOther
	objSpur.objSpurStation = objFork.get_other_station()
	objSpur.intStation = intNumber
	arrSpurs.append(objSpur)
	objRoute.set_spurs(arrSpurs)
	_share_ground()
	forks_changed.emit()


func _share_ground() -> void:
	var arrSides: Array[Array] = []
	for objFork: RailFork in arrForks:
		arrSides.append([objFork.get_other(), int(objFork.fltAt / RailRoute.FLT_STEP)])
	objGround.set_routes(objRoute, arrSides)


## The train has gone onto the other side of the fork not decided yet: that side is the line now.
func change_side() -> void:
	var objFork := get_open_fork()
	if objFork != null:
		objFork.bolOnB = not objFork.bolOnB
		_set_sides()


## True once a train whose back is at fltBack on the line has passed the first station of the
## fork not decided yet.
func is_past_choice(fltBack: float) -> bool:
	var objFork := get_open_fork()
	return objFork != null and fltBack > objFork.get_main_station().fltEnd


## Settles the last fork: the other side is cut just past its station and stays a spur.
func decide() -> void:
	var objFork := get_open_fork()
	if objFork == null:
		return
	objFork.bolDecided = true
	objFork.get_other().finish_at(objFork.get_other_end())
	_share_ground()
	forks_changed.emit()
	print("[RailLine] fork at %.0f m decided: the %s side is a spur to %s now" % [objFork.fltAt,
		"first" if objFork.bolOnB else "second", objFork.get_other_station().strName])


# ---------------------------------------------------------------- saving

## The line as laid so far, small enough to save: the route's look-ahead choices, a record and the
## other side's choices for each fork, and a number to check them by.
func get_line() -> Dictionary:
	var arrRecords: Array[Dictionary] = []
	for objFork: RailFork in arrForks:
		arrRecords.append({"at": objFork.intChoice, "side": objFork.intSide, "on_b": objFork.bolOnB, "decided": objFork.bolDecided,
			"other": objFork.get_other().get_choices().slice(objFork.intChoice)})
	return {"choices": objRoute.get_choices(), "check": get_check(), "forks": arrRecords, "scan": fltScanAt, "old_way": objRoute.get_old_way()}


## RailRoute.get_line_check() for the line and its spurs.
func get_check() -> int:
	if arrForks.is_empty():
		return objRoute.get_line_check()
	var arrParts: Array[int] = [objRoute.get_line_check()]
	for objFork: RailFork in arrForks:
		arrParts.append(objFork.get_other().get_line_check())
	return hash(arrParts)


## Lays the line again from get_line(), on a line just made with the same settings. False when it
## doesn't come out the same (another planner version, settings or ground): make a new one then.
func lay(dicLine: Dictionary) -> bool:
	if not (dicLine.get("choices") is PackedByteArray):
		return false
	var bytChoices: PackedByteArray = dicLine.choices
	var arrRecords: Array = dicLine.get("forks", [])
	var intLaid := 0
	# A line from before "old_way" was saved: all of it (and its spurs) was laid the old way.
	objRoute.keep_old_way(int(dicLine.get("old_way", INT_ALL_OLD)))
	for intF: int in arrRecords.size():
		var dicFork: Dictionary = arrRecords[intF]
		var intAt := int(dicFork.at)
		var intNext := int((arrRecords[intF + 1] as Dictionary).at) if intF + 1 < arrRecords.size() else bytChoices.size()
		if intAt < intLaid or intNext < intAt or intNext > bytChoices.size():
			return false
		objRoute.replay(bytChoices.slice(intLaid, intAt))
		var bolOnB := bool(dicFork.on_b)
		_begin_try(int(dicFork.side))
		var bytOwn := bytChoices.slice(intAt, intNext)
		var bytOther: PackedByteArray = dicFork.other
		objRoute.replay(bytOther if bolOnB else bytOwn)
		if objRoute.get_station(_objTry.intStation) == null:
			_objTry = null
			return false
		_objTry.objB = _objTurned
		_objTry.objB.branch_off(objRoute, _objTry.intSide, _side_end(objRoute))
		_objTry.objB.replay(bytOwn if bolOnB else bytOther)
		if _objTry.objB.get_station(_objTry.intStation) == null:
			_objTry = null
			return false
		var objFork := _objTry
		_objTry = null
		_objTurned = null
		_add_fork(objFork)
		if bolOnB:
			change_side()
		if bool(dicFork.decided):
			decide()
		intLaid = intNext
	objRoute.replay(bytChoices.slice(intLaid))
	if get_check() != int(dicLine.get("check", 0)):
		return false
	if not dicLine.has("old_way"):
		_end_old_way()
	# A line from before there were forks: only look for them past what is laid.
	fltScanAt = float(dicLine.get("scan", objRoute.get_planned_length()))
	return true


## Everything laid so far stays laid the old way (RailRoute.keep_old_way()), what comes next doesn't.
func _end_old_way() -> void:
	var intLaid := objRoute.get_choice_count()
	for objFork: RailFork in arrForks:
		intLaid = maxi(intLaid, objFork.get_other().get_choice_count())
	objRoute.keep_old_way(intLaid)
	for objFork: RailFork in arrForks:
		objFork.get_other().keep_old_way(intLaid)
