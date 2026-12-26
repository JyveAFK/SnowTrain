extends SceneTree
## Checks valley forks and the other kinds of line headless. Five parts, one or more at a time
## with --part= (they don't depend on each other, so run them side by side):
## - plan: on the line alone: a fork turns up, its sides share everything up to the points, stay
##   apart and end in one parcels station each; the ground is levelled under both; saved and laid
##   again the line is the same undecided, on either side, and decided; a short valley line has 4
##   or 5 stations and an end; a lake line closes on itself in 20 km or less with 4 stations.
## - fork: in the main scene: takes the other side of a fork (the line swaps), backs out again,
##   takes it once more, passes the first station there (the other side is cut), runs into the
##   spur up to the buffer stop, calls at its station (parcels only) and backs out; the
##   journey saved there carries on there.
## - lost: a journey saved at a spur's station whose saved line no longer fits: planned afresh with
##   the same planner it carries on at that station; on a line that has no such fork any more it
##   starts at the ordinary station nearest to it, and saves that.
## - shuttle: to the end of a short valley line, where it calls and drives back.
## - lake: across the place where a closed line's distances start again, both ways, and calls.
## A journey file of its own is used for each part (your saved journey is never touched).
## godot --headless --path . -s tools/fork_check.gd [-- --part=plan --seed=7 --mountains=0]

var _intFailed := 0
var _intSeed := 7
var _intMountains := 0


func _init() -> void:
	_run()


func _run() -> void:
	var strParts := "plan,fork,lost,shuttle,lake"
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--part="):
			strParts = strArg.trim_prefix("--part=")
		if strArg.begins_with("--seed="):
			_intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--mountains="):
			_intMountains = int(strArg.trim_prefix("--mountains="))
	GameSettings.setup()
	GameSettings.bolArrivalScene = false
	Career.bolEnabled = false # The whole train.
	SaveGame.strPath = "user://fork_check_%s.cfg" % strParts.replace(",", "_")
	_forget_save()
	for strPart: String in strParts.split(","):
		match strPart:
			"plan":
				await _check_plan()
			"fork":
				await _check_fork()
			"lost":
				await _check_lost()
			"shuttle":
				await _check_shuttle()
			"lake":
				await _check_lake()
			_:
				_expect(false, "there is no part called %s" % strPart)
	_forget_save()
	print("[fork_check] %s" % ("all checks passed" if _intFailed == 0 else "%d checks FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _forget_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveGame.strPath))


# ---------------------------------------------------------------- the line alone

func _make(enmShape: RailLine.Shape, intSeed: int) -> Array:
	var resWorld := (load("res://game/mountains.tres") as SnowMountainSettings).duplicate(true) as SnowMountainSettings
	GameSettings.configure_world(resWorld, intSeed, _intMountains)
	resWorld.bolLake = enmShape == RailLine.Shape.LAKE_LOOP
	await resWorld.prepare()
	return [_line(resWorld, enmShape, intSeed), resWorld]


func _line(resWorld: SnowMountainSettings, enmShape: RailLine.Shape, intSeed: int) -> RailLine:
	return Railway.make_line(resWorld, enmShape, intSeed, Vector2.ZERO, 0.035, 280.0, GameSettings.planner_valley_cost(_intMountains))


func _check_plan() -> void:
	var arrMade := await _make(RailLine.Shape.ENDLESS, _intSeed)
	var objLine: RailLine = arrMade[0]
	var resWorld: SnowMountainSettings = arrMade[1]
	while objLine.arrForks.is_empty() and objLine.objRoute.get_length() < 60000.0:
		objLine.plan_step()
	_expect(not objLine.arrForks.is_empty(), "a valley fork within 60 km on seed %d" % _intSeed)
	if objLine.arrForks.is_empty():
		return
	var objFork := objLine.arrForks[0]
	while objLine.needs_step(objFork.fltAt + 9000.0):
		objLine.plan_step(objFork.fltAt + 9000.0)
	var fltApart := INF
	var fltS := 0.0
	while fltS < objFork.fltAt:
		if objFork.objA.sample_point(fltS) != objFork.objB.sample_point(fltS):
			fltApart = -1.0
		fltS += 50.0
	_expect(fltApart > 0.0, "both sides are the same line up to the points at %.0f m" % objFork.fltAt)
	_expect(objFork.objStationA.is_cargo_only() != objFork.objStationB.is_cargo_only(), "the other side's first station takes parcels only")
	_expect(_ground_off(resWorld, objFork.objA, objFork.fltAt - 300.0, objFork.fltEndA) == 0 and _ground_off(resWorld, objFork.objB, objFork.fltAt - 300.0, objFork.fltEndB) == 0,
		"ground levelled under both sides")
	_check_saved(resWorld, objLine, "undecided")
	objLine.change_side()
	_expect(objLine.objRoute == objFork.objB and objFork.objStationA.is_cargo_only() and not objFork.objStationB.is_cargo_only(), "taking the other side swaps the line and its stations")
	_check_saved(resWorld, objLine, "on the other side")
	objLine.decide()
	_expect(objFork.objA.is_finished() and absf(objFork.objA.get_length() - objFork.fltEndA) < RailRoute.FLT_STEP, "the side not taken ends just past its station")
	_check_saved(resWorld, objLine, "decided")
	while objLine.arrForks.size() < 2 and objLine.objRoute.get_length() < objFork.fltAt + 50000.0:
		objLine.plan_step()
	print("[fork_check] planned on to %.1f km: %d forks" % [objLine.objRoute.get_length() / 1000.0, objLine.arrForks.size()])
	_check_saved(resWorld, objLine, "with all that follows")

	arrMade = await _make(RailLine.Shape.SHUTTLE, 2)
	objLine = arrMade[0]
	while objLine.needs_step(INF):
		objLine.plan_step()
	_expect(objLine.objRoute.get_station_count() in [4, 5] and objLine.objRoute.is_finished(), "a valley line of %d stations and %.1f km" % [objLine.objRoute.get_station_count(), objLine.objRoute.get_length() / 1000.0])
	_check_saved(arrMade[1], objLine, "valley line", RailLine.Shape.SHUTTLE)

	arrMade = await _make(RailLine.Shape.LAKE_LOOP, 8)
	objLine = arrMade[0]
	var objRoute := objLine.objRoute
	while objLine.needs_step(INF):
		objLine.plan_step()
	_expect(objRoute.get_station_count() == 4 and objRoute.get_length() <= 20000.0, "a lake line of %d stations and %.1f km" % [objRoute.get_station_count(), objRoute.get_length() / 1000.0])
	_expect(objRoute.sample_point(0.0).distance_to(objRoute.sample_point(objRoute.get_length())) < 0.01
			and objRoute.sample_forward(0.0).dot(objRoute.sample_forward(objRoute.get_length() - 0.01)) > 0.9999, "it closes on itself without a step or a kink")
	_expect(_ground_off(arrMade[1], objRoute, 0.0, objRoute.get_length()) == 0, "ground levelled all the way round")
	_check_saved(arrMade[1], objLine, "lake line", RailLine.Shape.LAKE_LOOP)


## Points along a stretch (outside tunnels and bridges) where the ground isn't the formation.
func _ground_off(resWorld: SnowMountainSettings, objRoute: RailRoute, fltFrom: float, fltTo: float) -> int:
	var intOff := 0
	var fltS := fltFrom
	while fltS < fltTo:
		var vc3P := objRoute.sample_point(fltS)
		if objRoute.tunnel_inside(fltS) < 0.0 and objRoute.bridge_at(fltS) == null and absf(resWorld.height(vc3P.x, vc3P.z) - (vc3P.y - objRoute.fltFormationDrop)) > 0.35:
			intOff += 1
		fltS += 10.0
	return intOff


## Lays the line again from what would be saved, and compares.
func _check_saved(resWorld: SnowMountainSettings, objLine: RailLine, strWhat: String, enmShape: RailLine.Shape = RailLine.Shape.ENDLESS) -> void:
	SaveGame.write({"seed": 1, "station": 0, "line": objLine.get_line()})
	var objGroundBefore := resWorld.objGround
	var objAgain := _line(resWorld, enmShape, objLine.objRoute.intSeed)
	var bolLaid := objAgain.lay(SaveGame.read().get("line", {}) as Dictionary)
	var bolSame := bolLaid and objAgain.get_check() == objLine.get_check() and objAgain.arrForks.size() == objLine.arrForks.size() \
			and objAgain.objRoute.get_length() == objLine.objRoute.get_length() and objAgain.fltScanAt == objLine.fltScanAt
	for intI: int in objLine.objRoute.get_station_count() if bolSame else 0:
		bolSame = bolSame and objAgain.objRoute.get_station(intI).strName == objLine.objRoute.get_station(intI).strName
	_expect(bolSame, "saved and laid again, the line is the same (%s)" % strWhat)
	resWorld.objRoute = objLine.objRoute
	resWorld.objGround = objGroundBefore


# ---------------------------------------------------------------- in the main scene

func _start_main(intSeed: int, bolContinue: bool, enmShape: RailLine.Shape, bolForks: bool = true) -> SnowTrainMain:
	GameSettings.intWorldSeed = intSeed
	GameSettings.intMountainType = _intMountains
	GameSettings.bolContinue = bolContinue
	var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
	nodMain.nodRailway.bolForks = bolForks
	root.add_child(nodMain)
	# (By the clock: the line is planned on a worker thread meanwhile.)
	var intStart := Time.get_ticks_msec()
	while not (nodMain.nodRailway.bolReady and nodMain.nodTrain.visible) and Time.get_ticks_msec() - intStart < 120000:
		await physics_frame
	_expect(nodMain.nodRailway.enmShape == enmShape, "seed %d gives: %s" % [intSeed, RailLine.ARR_SHAPE_NAMES[nodMain.nodRailway.enmShape]])
	return nodMain


func _check_fork() -> void:
	var nodMain := await _start_main(_intSeed, false, RailLine.Shape.ENDLESS)
	var nodTrain := nodMain.nodTrain
	var nodRailway := nodMain.nodRailway
	var nodJourney := nodMain.nodJourney
	var nodPoints := nodMain.get_node("HUD/Popups/Points") as PointsControl
	var objLine := nodRailway.objLine
	while objLine.arrForks.is_empty() and objLine.objRoute.get_length() < 60000.0:
		nodRailway.plan_step_now()
	_expect(not objLine.arrForks.is_empty(), "a valley fork to drive")
	if objLine.arrForks.is_empty():
		return
	var objFork := objLine.arrForks[0]
	var intNumber := objFork.get_number()
	var vc2iPoints := Vector2i(intNumber, 0)

	# ---- Onto the other side.
	nodTrain.place_at(-1, objFork.fltAt - 260.0)
	await _frames(60)
	var dicAhead := nodTrain.get_points_ahead()
	_expect(not dicAhead.is_empty() and (dicAhead.points as Vector2i) == vc2iPoints and not dicAhead.to_branch, "the fork's points are ahead, set straight on")
	if dicAhead.is_empty():
		return
	var intSide := int(dicAhead.branch_side)
	_expect(intSide == objFork.intSide, "they turn off to the side the other valley is on")
	print("[fork_check] lever: %s / %s" % [nodPoints.side_name(-1), nodPoints.side_name(1)])
	nodTrain.pick_side(intSide)
	await _drive(nodTrain, 1.0, func() -> bool: return objFork.bolOnB, 9000)
	_expect(objFork.bolOnB and nodTrain.get_lead_track() == -1 and nodRailway.objRoute == objFork.objB, "drove onto the other side: it is the line now")
	_expect(_on_rails(nodTrain, objFork.objB), "every car is on its rails")
	_expect(nodJourney.nodRailway.objRoute.get_station(objFork.intStation) == objFork.objStationB, "the next station is the one on that side")

	# ---- Back out, and on along the first side: still free to choose.
	await _drive(nodTrain, -1.0, func() -> bool: return nodTrain.get_speed() < 0.01, 4000)
	_expect(nodTrain.objDrive.reverse(), "changed direction")
	await _drive(nodTrain, 0.6, func() -> bool: return nodTrain.get_main_distance() < objFork.fltAt - 60.0, 9000)
	await _drive(nodTrain, -1.0, func() -> bool: return nodTrain.get_speed() < 0.01, 4000)
	_expect(not objFork.bolDecided and objFork.bolOnB, "backed out again; nothing is decided")
	_expect(nodTrain.objDrive.reverse(), "changed direction again")
	await _frames(5)
	dicAhead = nodTrain.get_points_ahead()
	_expect(not dicAhead.is_empty() and int(dicAhead.branch_side) == -intSide, "now the first side is the one that turns off")
	nodTrain.pick_side(-intSide)
	await _drive(nodTrain, 1.0, func() -> bool: return not objFork.bolOnB, 9000)
	_expect(not objFork.bolOnB and _on_rails(nodTrain, objFork.objA), "drove onto the first side again")

	# ---- Past its first station: the other side is cut.
	nodTrain.place_at(-1, objFork.objStationA.fltEnd - 60.0)
	await _frames(20)
	_expect(not objFork.bolDecided, "beside the first station the fork is still open")
	nodTrain.place_at(-1, objFork.objStationA.fltEnd + nodTrain.get_train_length() + 30.0)
	await _frames(20)
	_expect(objFork.bolDecided and objFork.objB.is_finished(), "past the first station the other side is cut")

	# ---- Into the spur: parcels only.
	nodTrain.place_at(-1, objFork.fltAt - 260.0)
	await _frames(30)
	print("[fork_check] lever: %s / %s" % [nodPoints.side_name(-1), nodPoints.side_name(1)])
	nodTrain.pick_side(intSide)
	await _drive(nodTrain, 1.0, func() -> bool: return nodTrain.get_lead_track() == intNumber and nodTrain.get_main_distance() > objFork.fltAt + 150.0, 9000)
	_expect(nodRailway.objRoute == objFork.objA and nodTrain.get_lead_track() == intNumber, "the spur is a siding now: the line stays")
	var objSpurStation := objFork.objStationB
	nodTrain.place_at(intNumber, objFork.get_other_end() - objFork.fltAt - 100.0)
	await _drive(nodTrain, 0.6, func() -> bool: return nodTrain.get_speed() < 0.01 and nodTrain.get_main_distance() > objFork.fltEndB - 20.0, 4000)
	_expect(absf(nodTrain.get_main_distance() - (objFork.fltEndB - RailBranch.FLT_BUFFER)) < 1.0, "it ends at a buffer stop")
	var intPassengers := nodJourney.arrPassengers.size()
	var intParcels := nodJourney.arrParcels.size()
	nodTrain.place_at(intNumber, objSpurStation.stop_at(1) - objFork.fltAt)
	var bolCalled := await _until(func() -> bool: return nodJourney.enmPhase == Journey.Phase.READY and nodJourney.objHere == objSpurStation, 4000)
	_expect(bolCalled, "called at the spur's station %s" % objSpurStation.strName)
	_expect(nodJourney.arrPassengers.size() <= intPassengers and nodJourney.arrParcels.size() > intParcels, "parcels came aboard (%d) and no passengers" % (nodJourney.arrParcels.size() - intParcels))
	for dicParcel: Dictionary in nodJourney.arrParcels:
		if int(dicParcel.from) == intNumber:
			_expect(int(dicParcel.to) < RailBranch.INT_SPUR_BASE and nodRailway.objRoute.get_station(int(dicParcel.to)) != null, "a parcel for %s" % nodJourney.station_name(int(dicParcel.to)))
	_expect(int(SaveGame.read().get("station", -1)) == intNumber, "the journey is saved there")
	for nodCard: Node in nodMain.find_children("*", "Control", true, false):
		if nodCard is RouteMapCard:
			(nodCard as RouteMapCard).queue_redraw()
	nodTrain.objDrive.reverse()
	await _drive(nodTrain, 0.0, func() -> bool: return true, 5)
	nodMain.queue_free()
	await process_frame

	# ---- Carry on from there.
	nodMain = await _start_main(_intSeed, true, RailLine.Shape.ENDLESS)
	nodTrain = nodMain.nodTrain
	await _frames(30)
	_expect(nodMain.nodRailway.bolLineReplayed and nodMain.nodRailway.objLine.arrForks.size() >= 1, "the saved line was laid with its fork")
	_expect(nodTrain.get_lead_track() == intNumber and nodMain.nodJourney.objHere != null and nodMain.nodJourney.objHere.intIndex == intNumber, "carries on standing at the spur's station")
	nodTrain.objDrive.reverse()
	nodTrain.objDrive.fltDistance -= maxf(nodTrain.get_main_distance() - objFork.fltAt - 200.0, 0.0)
	await _drive(nodTrain, 0.6, func() -> bool: return nodTrain.get_lead_track() == -1 and nodTrain.get_main_distance() < objFork.fltAt - 40.0, 9000)
	_expect(nodTrain.get_lead_track() == -1 and _on_rails(nodTrain, nodMain.nodRailway.objRoute), "backed out onto the main line")
	nodMain.queue_free()
	await process_frame


func _check_lost() -> void:
	var arrMade := await _make(RailLine.Shape.ENDLESS, _intSeed)
	var objLine: RailLine = arrMade[0]
	while objLine.arrForks.is_empty() and objLine.objRoute.get_length() < 60000.0:
		objLine.plan_step()
	_expect(not objLine.arrForks.is_empty(), "a valley fork to lose")
	if objLine.arrForks.is_empty():
		return
	var objFork := objLine.arrForks[0]
	var intNumber := objFork.get_number()
	objLine.decide()
	var dicLine := objLine.get_line()
	dicLine.check = int(dicLine.check) + 1 # As if from another version of the planner.
	for bolStillThere: bool in [true, false]:
		SaveGame.write({"seed": _intSeed, "mountains": _intMountains, "station": intNumber, "direction": 1, "shape": 0, "season": 0,
			"passengers": [], "parcels": [], "line": dicLine})
		var nodMain := await _start_main(_intSeed, true, RailLine.Shape.ENDLESS, bolStillThere)
		var nodRailway := nodMain.nodRailway
		_expect(nodRailway.bolReady and not nodRailway.bolLineReplayed, "the line was planned afresh, and that came to an end")
		if not nodRailway.bolReady:
			return # (Leaving would wait for the planning.)
		await _frames(30)
		var objHere := nodMain.nodJourney.objHere
		_expect(objHere != null, "the train stands at a station")
		if objHere != null and bolStillThere:
			_expect(objHere.intIndex == intNumber and nodMain.nodTrain.get_lead_track() == intNumber, "the same fork again: at the spur's station")
		elif objHere != null:
			print("[fork_check] the spur left at %.0f m; now at %s, %.0f m" % [objFork.fltAt, objHere.strName, objHere.fltStart])
			var bolNearest := objHere.intIndex < RailBranch.INT_SPUR_BASE
			for intI: int in nodRailway.objRoute.get_station_count():
				bolNearest = bolNearest and absf(objHere.fltStart - objFork.fltAt) <= absf(nodRailway.objRoute.get_station(intI).fltStart - objFork.fltAt)
			_expect(bolNearest, "no such fork: at the ordinary station nearest to it")
			_expect(int(SaveGame.read().get("station", -1)) == objHere.intIndex, "and the journey is saved there")
			_expect(_on_rails(nodMain.nodTrain, nodRailway.objRoute), "every car is on its rails")
		nodMain.queue_free()
		await process_frame


func _check_shuttle() -> void:
	var nodMain := await _start_main(2, false, RailLine.Shape.SHUTTLE)
	var nodTrain := nodMain.nodTrain
	var nodJourney := nodMain.nodJourney
	await _until(func() -> bool: return nodJourney.enmPhase == Journey.Phase.READY, 4000)
	while nodMain.nodRailway.objLine.needs_step(INF):
		nodMain.nodRailway.plan_step_now()
	var objRoute := nodMain.nodRailway.objRoute
	var intLast := objRoute.get_station_count() - 1
	var objLast := objRoute.get_station(intLast)
	nodTrain.place_at(-1, objRoute.get_length() - 120.0)
	await _drive(nodTrain, 0.6, func() -> bool: return nodTrain.get_speed() < 0.01 and nodTrain.get_main_distance() > objRoute.get_length() - 20.0, 4000)
	_expect(absf(objRoute.get_length() - RailBranch.FLT_BUFFER - nodTrain.get_main_distance()) < 1.0, "the line ends at a buffer stop past %s" % objLast.strName)
	nodTrain.place_at(-1, objLast.stop_at(1))
	var bolCalled := await _until(func() -> bool: return nodJourney.enmPhase == Journey.Phase.READY and nodJourney.objHere == objLast, 4000)
	_expect(bolCalled, "called at the last station")
	var bolOnLine := not nodJourney.arrPassengers.is_empty()
	for dicWho: Dictionary in nodJourney.arrPassengers:
		bolOnLine = bolOnLine and int(dicWho.to) >= 0 and int(dicWho.to) < intLast
	_expect(bolOnLine, "the %d passengers aboard want to go back along the line" % nodJourney.arrPassengers.size())
	_expect(nodTrain.objDrive.reverse(), "changed direction")
	await _frames(5)
	var dicStop := nodTrain.get_next_stop(15000.0, objLast)
	_expect(not dicStop.is_empty() and (dicStop.station as RailStation).intIndex == intLast - 1, "the next stop is the station before")
	await _drive(nodTrain, 1.0, func() -> bool: return nodTrain.get_main_distance() < objLast.fltStart - 100.0, 6000)
	_expect(nodTrain.get_main_distance() < objLast.fltStart - 100.0 and _on_rails(nodTrain, objRoute), "drove back up the line")
	nodMain.queue_free()
	await process_frame


func _check_lake() -> void:
	var nodMain := await _start_main(8, false, RailLine.Shape.LAKE_LOOP)
	var nodTrain := nodMain.nodTrain
	var nodJourney := nodMain.nodJourney
	await _until(func() -> bool: return nodJourney.enmPhase == Journey.Phase.READY, 4000)
	while nodMain.nodRailway.objLine.needs_step(INF):
		nodMain.nodRailway.plan_step_now()
	var objRoute := nodMain.nodRailway.objRoute
	var fltRound := objRoute.get_length()
	nodTrain.place_at(-1, fltRound - 150.0)
	await _frames(60)
	var dicStop := nodTrain.get_next_stop()
	_expect(not dicStop.is_empty() and (dicStop.station as RailStation).intIndex == 0, "near the end of the round the next stop is the first station")
	var arrWorst: Array[float] = [0.0]
	await _drive(nodTrain, 1.0, func() -> bool:
		arrWorst[0] = maxf(arrWorst[0], _off_rails(nodTrain, objRoute))
		return nodTrain.get_main_distance() > 90.0 and nodTrain.get_main_distance() < 1000.0, 6000)
	_expect(nodTrain.get_main_distance() < 1000.0 and nodTrain.get_main_distance() > 90.0, "drove on past where the distances start again (%.0f m)" % nodTrain.get_main_distance())
	_expect(arrWorst[0] < 0.5, "every car stayed on its rails (worst %.2f m off)" % arrWorst[0])
	var objFirst := objRoute.get_station(0)
	nodTrain.place_at(-1, objFirst.stop_at(1))
	var bolCalled := await _until(func() -> bool: return nodJourney.enmPhase == Journey.Phase.READY and nodJourney.objHere == objFirst, 4000)
	_expect(bolCalled, "called at the first station")
	nodTrain.objDrive.reverse()
	await _drive(nodTrain, 1.0, func() -> bool: return nodTrain.get_main_distance() > 1000.0 and nodTrain.get_main_distance() < fltRound - 60.0, 9000)
	_expect(nodTrain.get_main_distance() > 1000.0 and _off_rails(nodTrain, objRoute) < 0.5, "and backwards across it (%.0f of %.0f m)" % [nodTrain.get_main_distance(), fltRound])
	var bolOnLine := true
	for dicWho: Dictionary in nodJourney.arrPassengers:
		bolOnLine = bolOnLine and int(dicWho.to) >= 0 and int(dicWho.to) < 4
	_expect(bolOnLine, "everyone aboard wants to go to one of the four stations")
	nodMain.queue_free()
	await process_frame


## The furthest a car's middle is from the nearest rails of a route (m, seen from above).
func _off_rails(nodTrain: Train, objRoute: RailRoute) -> float:
	var fltWorst := 0.0
	for objCar: TrainCar in nodTrain.arrCars:
		var vc3World := nodTrain.nodRailway.nodTerrain.to_world(objCar.global_position)
		fltWorst = maxf(fltWorst, objRoute.track_query(vc3World.x, vc3World.z).x)
	return fltWorst


func _on_rails(nodTrain: Train, objRoute: RailRoute) -> bool:
	return _off_rails(nodTrain, objRoute) < 0.5


func _frames(intCount: int) -> void:
	for intI: int in intCount:
		await physics_frame


func _until(cbDone: Callable, intMax: int) -> bool:
	for intI: int in intMax:
		await physics_frame
		if cbDone.call():
			return true
	return false


func _drive(nodTrain: Train, fltLever: float, cbDone: Callable, intMax: int) -> bool:
	nodTrain.objDrive.fltLever = fltLever
	return await _until(cbDone, intMax)


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[fork_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
