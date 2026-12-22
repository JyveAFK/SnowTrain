extends SceneTree
## Checks junctions headless.
## On the route alone (fast): plans --km of line and counts dead-end sidings, station loops
## and passing loops; every siding or station loop has its station on its platform side and every branch is on flat, levelled
## ground; a TrainPath through each kind (taking the branch, and going straight on) is
## continuous, ends at the siding's buffer stop, comes back out of a loop onto the main
## line, and backs out of a siding onto the main line.
## In the main scene: drives into the first siding with its points set for it (A / D), calls
## at the siding station (the points lever slides in, names the tracks, flicks them both
## ways and slides away past them), backs out onto the main line (the points go back to straight),
## and drives on along the main line; then drives through the first passing loop; then into
## the first station loop, calls there and drives on out at its far end.
## godot --headless --path . -s tools/junction_check.gd [-- --seed=3 --km=40 --route-only]

var _intFailed := 0


func _init() -> void:
	SaveGame.bolEnabled = false # Never touch your saved journey.
	Career.bolEnabled = false # The whole train.
	_run()


func _run() -> void:
	var intSeed := 3
	var fltKm := 40.0
	var bolRouteOnly := false
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--km="):
			fltKm = float(strArg.trim_prefix("--km="))
		if strArg == "--route-only":
			bolRouteOnly = true
	await _check_route(intSeed, fltKm)
	if not bolRouteOnly:
		await _check_scene(intSeed)
	print("[junction_check] %s" % ["all checks passed" if _intFailed == 0 else "%d checks FAILED" % _intFailed])
	quit(1 if _intFailed > 0 else 0)


# ---------------------------------------------------------------- the route alone

func _check_route(intSeed: int, fltKm: float) -> void:
	var resWorld := (load("res://game/mountains.tres") as SnowMountainSettings).duplicate(true) as SnowMountainSettings
	GameSettings.setup()
	GameSettings.intWorldSeed = intSeed
	GameSettings.configure_world(resWorld, intSeed, 1)
	await resWorld.prepare()
	var objRoute := Railway.make_route(resWorld, intSeed, Vector2.ZERO, 0.035, 280.0, GameSettings.planner_valley_cost(1))
	while objRoute.get_length() < fltKm * 1000.0:
		objRoute.plan_step()
	var intSidings := 0
	var intLoops := 0
	var intStationLoops := 0
	var intBadGround := 0
	var intSamples := 0
	for intB: int in objRoute.get_branch_count():
		var objBranch := objRoute.get_branch(intB)
		if not objBranch.is_ready():
			continue
		if objBranch.enmKind == RailBranch.Kind.SIDING or objBranch.is_station_loop():
			if objBranch.enmKind == RailBranch.Kind.SIDING:
				intSidings += 1
			else:
				intStationLoops += 1
			var objStation := objRoute.get_station(objBranch.intStation)
			_expect(objStation != null and objStation.intBranch == intB and objStation.intSide == objBranch.intSide,
				"siding %d holds its station (%s) on the platform side" % [intB, objStation.strName if objStation != null else "-"])
		else:
			intLoops += 1
		# The ground under the branch's ballast is the levelled formation.
		var fltS := 0.0
		while fltS <= objBranch.fltLength:
			for fltAcross: float in [-2.5, 0.0, 2.5]:
				var vc3P := objBranch.sample_point(fltS)
				var vc3F := objBranch.sample_forward(fltS)
				var vc3Q := vc3P + Vector3(-vc3F.z, 0.0, vc3F.x).normalized() * fltAcross
				var fltGround := resWorld.height(vc3Q.x, vc3Q.z)
				intSamples += 1
				if absf(fltGround - (vc3P.y - objRoute.fltFormationDrop)) > 0.35:
					intBadGround += 1
			fltS += 10.0
	print("[junction_check] %.0f km of line: %d stations, %d dead-end sidings, %d station loops, %d passing loops" % [fltKm, objRoute.get_station_count(), intSidings, intStationLoops, intLoops])
	_expect(intSidings >= 1, "at least one dead-end siding station")
	_expect(intStationLoops >= 1, "at least one station loop")
	_expect(intLoops >= 1, "at least one passing loop")
	_expect(intBadGround == 0, "ground levelled under every branch (%d of %d samples off)" % [intBadGround, intSamples])
	for intB: int in objRoute.get_branch_count():
		var objBranch := objRoute.get_branch(intB)
		if objBranch.is_ready():
			_check_paths(objRoute, objBranch)


## Walks TrainPaths through one branch: taking it, and going straight on.
func _check_paths(objRoute: RailRoute, objBranch: RailBranch) -> void:
	var strWhat := "%s %d" % ["siding" if objBranch.enmKind == RailBranch.Kind.SIDING else "loop", objBranch.intIndex]
	for bolTake: bool in [true, false]:
		var objPath := TrainPath.new(objRoute)
		objPath.dicPoints[Vector2i(objBranch.intIndex, 0)] = bolTake
		var fltStart := objBranch.fltJoinAt - 200.0
		objPath.reset(-1, fltStart, 1, fltStart)
		objPath.cover(fltStart - 60.0, fltStart + objBranch.fltLength + 600.0)
		var arrTracks: Array[int] = []
		var fltWorstStep := 0.0
		var vc3Last := objPath.point_at(fltStart)
		var fltP := fltStart + 1.0
		var fltHigh := minf(objPath.get_high_limit(), fltStart + objBranch.fltLength + 500.0)
		while fltP <= fltHigh:
			var intTrack := int(objPath.locate(fltP)[0])
			if arrTracks.is_empty() or arrTracks[-1] != intTrack:
				arrTracks.append(intTrack)
			var vc3P := objPath.point_at(fltP)
			fltWorstStep = maxf(fltWorstStep, absf(vc3P.distance_to(vc3Last) - 1.0))
			vc3Last = vc3P
			fltP += 1.0
		var strTracks := " -> ".join(arrTracks.map(func(intT: int) -> String: return "main" if intT < 0 else "branch"))
		if bolTake and objBranch.enmKind == RailBranch.Kind.SIDING:
			_expect(arrTracks == [-1, objBranch.intIndex] and is_finite(objPath.get_high_limit()) \
					and absf(objPath.get_high_limit() - (fltStart + 200.0 + objBranch.fltLength - RailBranch.FLT_BUFFER)) < 0.5,
				"%s taken: main -> siding, ends at the buffer stop (%s)" % [strWhat, strTracks])
		elif bolTake:
			_expect(arrTracks == [-1, objBranch.intIndex, -1], "%s taken: main -> loop -> main (%s)" % [strWhat, strTracks])
		else:
			_expect(arrTracks == [-1], "%s straight on: main only (%s)" % [strWhat, strTracks])
		_expect(fltWorstStep < 0.08, "%s %s: path continuous (worst step %.3f m off 1 m)" % [strWhat, "taken" if bolTake else "straight on", fltWorstStep])
	# Backing out of a siding (or a loop from its far end) onto the main line.
	var objBack := TrainPath.new(objRoute)
	objBack.reset(objBranch.intIndex, objBranch.fltLength * 0.6, 1, 1000.0)
	objBack.cover(1000.0 - objBranch.fltLength - 300.0, 1000.0)
	var intLowTrack := int(objBack.locate(1000.0 - objBranch.fltLength * 0.6 - 100.0)[0])
	var fltLowMain := objBack.main_distance(1000.0 - objBranch.fltLength * 0.6 - 100.0)
	_expect(intLowTrack == -1 and absf(fltLowMain - (objBranch.fltJoinAt - 100.0)) < 0.5, "%s: backing out reaches the main line before the points" % strWhat)


# ---------------------------------------------------------------- in the main scene

func _check_scene(intSeed: int) -> void:
	GameSettings.intWorldSeed = intSeed
	GameSettings.bolContinue = false
	var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
	root.add_child(nodMain)
	var nodTrain := nodMain.nodTrain
	var nodRailway := nodMain.nodRailway
	var nodJourney := nodMain.nodJourney
	var nodPanel := nodMain.get_node("HUD/Lower/JourneyPanel") as JourneyPanel
	var nodPoints := nodMain.get_node("HUD/Popups/Points") as PointsControl
	var intWait := 0
	while not (nodRailway.bolReady and nodTrain.visible) and intWait < 3000:
		await physics_frame
		intWait += 1
	var objRoute := nodRailway.objRoute
	# Plan on until there's a siding, a passing loop and a station loop.
	var objSiding: RailBranch = null
	var objLoop: RailBranch = null
	var objStationLoop: RailBranch = null
	while objRoute.get_length() < 80000.0 and (objSiding == null or objLoop == null or objStationLoop == null):
		nodRailway.plan_step_now()
		for intB: int in objRoute.get_branch_count():
			var objB := objRoute.get_branch(intB)
			if not objB.is_ready():
				continue
			if objB.enmKind == RailBranch.Kind.SIDING and objSiding == null:
				objSiding = objB
			elif objB.is_station_loop() and objStationLoop == null:
				objStationLoop = objB
			elif objB.enmKind == RailBranch.Kind.LOOP and not objB.is_station_loop() and objLoop == null:
				objLoop = objB
	_expect(objSiding != null and objLoop != null and objStationLoop != null, "found a siding, a passing loop and a station loop to drive")
	if objSiding == null or objLoop == null or objStationLoop == null:
		return
	var objStation := objRoute.get_station(objSiding.intStation)
	print("[junction_check] siding %d to %s at %.2f km, loop %d at %.2f km" % [objSiding.intIndex, objStation.strName, objSiding.fltJoinAt / 1000.0, objLoop.intIndex, objLoop.fltJoinAt / 1000.0])

	# ---- Into the siding.
	nodTrain.place_at(-1, objSiding.fltJoinAt - 260.0)
	await _frames(30)
	var dicAhead := nodTrain.get_points_ahead()
	_expect(not dicAhead.is_empty() and (dicAhead.points as Vector2i) == Vector2i(objSiding.intIndex, 0) and not dicAhead.locked and not dicAhead.to_branch,
		"points ahead found, unlocked, set straight on")
	var strCard := "\n".join(nodPanel.describe())
	_expect(nodPoints.fltShown > 0.99 and nodPoints.visible, "points lever has slid in (%.2f)" % nodPoints.fltShown)
	var intBranchSide := int(dicAhead.branch_side)
	_expect(nodPoints.side_name(intBranchSide).contains(objStation.strName) and nodPoints.side_name(-intBranchSide) == "Straight on",
		"points lever names the siding station and straight on")
	nodTrain.pick_side(-intBranchSide)
	_expect(not bool(nodRailway.dicPoints.get(Vector2i(objSiding.intIndex, 0), false)), "picking the other side leaves them straight on")
	_expect(KeyHints.is_wanted("A / D"), "the points hint shows until they are used")
	nodPoints.flick()
	_expect(not KeyHints.is_wanted("A / D"), "and goes once they are")
	_expect(bool(nodRailway.dicPoints.get(Vector2i(objSiding.intIndex, 0), false)), "flicking the points lever sets them for the siding")
	await _frames(30)
	nodPoints.flick()
	_expect(not bool(nodRailway.dicPoints.get(Vector2i(objSiding.intIndex, 0), false)), "flicking it again sets them straight on")
	await _frames(30)
	nodTrain.pick_side(intBranchSide)
	_expect(bool(nodRailway.dicPoints.get(Vector2i(objSiding.intIndex, 0), false)), "picking the siding's side sets them for the siding")
	_expect(not strCard.is_empty(), "card shows")
	nodTrain.objDrive.fltLever = 0.6
	var bolStopped := await _run_until(func() -> bool: return nodTrain.get_lead_track() == objSiding.intIndex and nodTrain.get_speed() < 0.01, 6000)
	var arrSpan := nodTrain.get_track_span()
	_expect(bolStopped and not arrSpan.is_empty() and int(arrSpan[0]) == objSiding.intIndex, "drove into the siding and up to the buffer stop")
	await _frames(90)
	_expect(not nodPoints.visible, "points lever slid away once past the points")
	_expect(_cars_coupled(nodTrain), "cars stay coupled through the points")
	# Ease back to the stop board.
	nodTrain.objDrive.fltLever = 0.0
	var fltStopP := nodTrain.get_distance() - (nodTrain.get_main_distance() - objStation.stop_at(1))
	nodTrain.objDrive.fltDistance = fltStopP
	await _frames(5)
	var bolCalled := await _run_until(func() -> bool: return nodJourney.enmPhase == Journey.Phase.READY and nodJourney.objHere == objStation, 3000)
	_expect(bolCalled, "called at the siding station %s" % objStation.strName)
	strCard = "\n".join(nodPanel.describe())
	_expect(strCard.contains("back out"), "card says to back out")

	# ---- Back out onto the main line.
	_expect(nodTrain.objDrive.reverse(), "changed direction")
	nodTrain.objDrive.fltLever = 0.6
	var bolOut := await _run_until(func() -> bool:
		var arrNow := nodTrain.get_track_span()
		return not arrNow.is_empty() and int(arrNow[0]) == -1 and float(arrNow[1]) < objSiding.fltJoinAt - 40.0, 6000)
	_expect(bolOut, "backed out onto the main line past the points")
	_expect(not bool(nodRailway.dicPoints.get(Vector2i(objSiding.intIndex, 0), false)), "points back to straight on once off the siding")
	nodTrain.objDrive.fltLever = -1.0
	await _run_until(func() -> bool: return nodTrain.get_speed() < 0.01, 3000)
	_expect(nodTrain.objDrive.reverse(), "changed direction again")
	nodTrain.objDrive.fltLever = 1.0
	var bolPast := await _run_until(func() -> bool: return nodTrain.get_main_distance() > objSiding.get_main_end() + 80.0, 8000)
	_expect(bolPast and nodTrain.get_lead_track() == -1, "drove on along the main line past the siding")

	# ---- Through the loop.
	nodTrain.place_at(-1, objLoop.fltJoinAt - 200.0)
	await _frames(10)
	dicAhead = nodTrain.get_points_ahead()
	nodTrain.pick_side(int(dicAhead.branch_side))
	nodTrain.objDrive.fltLever = 1.0
	var arrSeen: Array[int] = [-1]
	var bolThrough := await _run_until(func() -> bool:
		var intNow := nodTrain.get_lead_track()
		if intNow != arrSeen[-1]:
			arrSeen.append(intNow)
		var arrNow := nodTrain.get_track_span()
		return not arrNow.is_empty() and int(arrNow[0]) == -1 and float(arrNow[1]) > objLoop.get_rejoin_at() + 20.0, 8000)
	_expect(bolThrough and arrSeen == [-1, objLoop.intIndex, -1], "drove through the loop and back onto the main line (%s)" % str(arrSeen))
	_expect(_cars_coupled(nodTrain), "cars stay coupled through the loop")

	# ---- Into a station loop, call there and drive on out at the far end.
	var objLoopStation := objRoute.get_station(objStationLoop.intStation)
	nodTrain.place_at(-1, objStationLoop.fltJoinAt - 260.0)
	await _frames(30)
	dicAhead = nodTrain.get_points_ahead()
	_expect(nodPoints.side_name(int(dicAhead.branch_side)) == "Loop through %s" % objLoopStation.strName, "points lever names the station loop (%s)" % nodPoints.side_name(int(dicAhead.branch_side)))
	nodTrain.pick_side(int(dicAhead.branch_side))
	nodTrain.objDrive.fltLever = 1.0 # (It can be uphill all the way in.)
	var bolBeside := await _run_until(func() -> bool: return nodTrain.get_lead_track() == objStationLoop.intIndex and nodTrain.get_main_distance() > objLoopStation.fltStart, 12000)
	_expect(bolBeside, "drove into the station loop beside %s (on track %d at %.0f m, platform %.0f to %.0f m, %.1f m/s)" % [
		objLoopStation.strName, nodTrain.get_lead_track(), nodTrain.get_main_distance(), objLoopStation.fltStart, objLoopStation.fltEnd, nodTrain.get_speed()])
	nodTrain.objDrive.fltLever = 0.0
	nodTrain.objDrive.fltSpeed = 0.0
	nodTrain.objDrive.fltDistance = nodTrain.get_distance() - (nodTrain.get_main_distance() - objLoopStation.stop_at(1))
	await _frames(5)
	var bolLoopCalled := await _run_until(func() -> bool: return nodJourney.enmPhase == Journey.Phase.READY and nodJourney.objHere == objLoopStation, 3000)
	_expect(bolLoopCalled, "called at the station loop's station %s" % objLoopStation.strName)
	nodTrain.objDrive.fltLever = 1.0
	arrSeen = [nodTrain.get_lead_track()]
	var bolOn := await _run_until(func() -> bool:
		var intNow := nodTrain.get_lead_track()
		if intNow != arrSeen[-1]:
			arrSeen.append(intNow)
		var arrNow := nodTrain.get_track_span()
		return not arrNow.is_empty() and int(arrNow[0]) == -1 and float(arrNow[1]) > objStationLoop.get_rejoin_at() + 20.0, 8000)
	_expect(bolOn and arrSeen == [objStationLoop.intIndex, -1], "drove on out of the station loop onto the main line (%s)" % str(arrSeen))
	_expect(_cars_coupled(nodTrain), "cars stay coupled out of the station loop")
	nodMain.queue_free()
	await process_frame


## True when every pair of neighbouring cars is about a coupling apart.
func _cars_coupled(nodTrain: Train) -> bool:
	for intI: int in nodTrain.arrCars.size() - 1:
		var objA := nodTrain.arrCars[intI]
		var objB := nodTrain.arrCars[intI + 1]
		var fltWant := (objA.fltLength + objB.fltLength) * 0.5 + nodTrain.fltCouplingGap
		if absf(objA.global_position.distance_to(objB.global_position) - fltWant) > 0.6:
			print("[junction_check] cars %d and %d are %.2f m apart (want %.2f)" % [intI, intI + 1, objA.global_position.distance_to(objB.global_position), fltWant])
			return false
	return true


func _frames(intCount: int) -> void:
	for intI: int in intCount:
		await physics_frame


func _run_until(cbDone: Callable, intMax: int) -> bool:
	for intI: int in intMax:
		await physics_frame
		if cbDone.call():
			return true
	return false


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[junction_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
