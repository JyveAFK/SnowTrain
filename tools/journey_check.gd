extends SceneTree
## Checks stations and saving headless, in the main scene, with a journey file of its own
## (your saved journey is never touched):
## a new journey starts at the first station's stop board and calls there (passengers board,
## the journey is saved); stopping by the next station's platform calls there (passengers
## for it get off, new ones get on, saved again); stopping with the loco past the platform
## gives a hint and no call; Continue starts the main scene again at that station, facing
## the same way, with the same load, standing ready; and a journey saved far along the line
## (--far=N stations, default 6) is carried on from there. Also: the card gives the next
## platform's length; running right past a station counts one missed (overrunning a platform
## and backing up to it doesn't); the time of day for any hour matches the presets at theirs; a crash
## while saving loses no journey; on short lines every load can be delivered.
## godot --headless --path . -s tools/journey_check.gd [-- --seed=7 --far=6]

const STR_TEST_PATH := "user://journey_check.cfg"
## Longest wait for a station call to end (ms).
const INT_CALL_WAIT_MSEC: int = 200000

var _intFailed := 0


func _init() -> void:
	_run()


func _run() -> void:
	var intSeed := 7
	var intFar := 6
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--far="):
			intFar = int(strArg.trim_prefix("--far="))
	GameSettings.setup()
	var dicSettings := {"seed": GameSettings.intWorldSeed, "type": GameSettings.intMountainType}
	SaveGame.strPath = STR_TEST_PATH
	Career.bolEnabled = false # The whole train.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = intSeed
	GameSettings.intMountainType = 1
	GameSettings.bolContinue = false

	# ---- Time of day: each preset at its hour, and a sensible night.
	for intT: int in GameSettings.ARR_TIMES.size():
		var dicAt := GameSettings.time_at_hour(GameSettings.start_hour(intT))
		var dicWant: Dictionary = GameSettings.ARR_TIMES[intT]
		_expect((dicAt.colour as Color).is_equal_approx(dicWant.colour) and absf(float(dicAt.energy) - float(dicWant.energy)) < 0.001,
			"time of day at %.1f h is the %s preset" % [GameSettings.start_hour(intT), GameSettings.ARR_TIME_NAMES[intT].get_slice(":", 0)])
	_expect(float(GameSettings.time_at_hour(2.0).energy) < 0.3 and float(GameSettings.time_at_hour(23.5).energy) < 0.3, "night is dark")
	var fltClock := GameSettings.start_hour(GameSettings.INT_TIME_CLOCK)
	_expect(fltClock >= 0.0 and fltClock < 24.0, "clock time of day reads %.2f h" % fltClock)

	_check_safe_save()
	await _check_short_lines()

	# ---- A new journey.
	var nodMain := await _start_main()
	var objRoute := nodMain.nodRailway.objRoute
	var objFirst := objRoute.get_station(0)
	_expect(absf(nodMain.nodTrain.get_distance() - objFirst.stop_at(1)) < 0.5, "new journey starts at the first stop board (%.1f m, board %.1f m)" % [nodMain.nodTrain.get_distance(), objFirst.stop_at(1)])
	await _wait_ready(nodMain.nodJourney)
	_expect(nodMain.nodJourney.enmPhase == Journey.Phase.READY and nodMain.nodJourney.objHere == objFirst, "called at the first station")
	var intBoarded := nodMain.nodJourney.arrPassengers.size()
	_expect(intBoarded >= 2, "passengers boarded there (%d)" % intBoarded)
	var dicSaved := SaveGame.read()
	_expect(not dicSaved.is_empty() and int(dicSaved.station) == 0 and (dicSaved.passengers as Array).size() == intBoarded, "journey saved at the first station")
	print("[journey_check] %s: %d passengers, %d parcels aboard" % [objFirst.strName, intBoarded, nodMain.nodJourney.arrParcels.size()])

	# ---- Off to the next station: stopped with the loco past the platform first.
	var objNext := objRoute.get_station(1)
	_expect(objNext != null, "a second station planned (%s at %.1f km)" % [objNext.strName if objNext != null else "-", objNext.fltStart / 1000.0 if objNext != null else 0.0])
	var nodPanel := nodMain.get_node("HUD/Lower/JourneyPanel") as JourneyPanel
	var strReady := nodPanel.describe()[-1]
	_expect(strReady == "Journey saved", "the card ends with the journey saved")
	nodPanel.fltOpenTime = 0.1
	await _move_to(nodMain, objNext.fltStart - 2000.0)
	var intFrames := 0
	while intFrames < 600 and not nodPanel.is_slim():
		await physics_frame
		intFrames += 1
	_expect(nodPanel.is_slim(), "the card is one slim line between stations")
	await _move_to(nodMain, objNext.fltStart - 500.0)
	await process_frame
	await process_frame
	_expect(not nodPanel.is_slim(), "it opens again near the next stop")
	_expect(nodMain.nodJourney.enmPhase == Journey.Phase.TRAVELLING, "travelling between stations")
	var strPanel := "\n".join(nodPanel.describe())
	_expect(strPanel.contains(objNext.strName) and strPanel.contains("%s platform" % objNext.length_name()), "panel names the next stop and its platform (%s, %.0f m)" % [objNext.length_name(), objNext.fltEnd - objNext.fltStart])
	await _move_to(nodMain, objNext.fltEnd + 15.0)
	strPanel = "\n".join(nodPanel.describe())
	_expect(nodMain.nodJourney.enmPhase == Journey.Phase.TRAVELLING and strPanel.contains("past the platform"), "loco past the platform: a hint, no call")
	var arrOut := nodMain.nodTrain.get_track_span()
	var fltToSlack: float = objNext.fltEnd + 15.0 - (float(arrOut[2]) - (objNext.fltEnd + RailStation.FLT_SLACK)) # The loco's end right at the slack.
	await _move_to(nodMain, fltToSlack + 1.5)
	strPanel = "\n".join(nodPanel.describe())
	_expect(nodMain.nodJourney.enmPhase == Journey.Phase.TRAVELLING and strPanel.contains("1 m past the platform"), "1.5 m too far: 1 m past, no call")
	var intForNext := nodMain.nodJourney.passengers_for(1)
	var intDelivered := nodMain.nodJourney.intDeliveredPassengers
	await _move_to(nodMain, fltToSlack + 0.8) # Less than a metre too far: a good stop.
	await _wait_ready(nodMain.nodJourney)
	_expect(nodMain.nodJourney.objHere == objNext and nodMain.nodJourney.enmPhase == Journey.Phase.READY, "called at %s" % objNext.strName)
	_expect(nodMain.nodJourney.intDeliveredPassengers == intDelivered + intForNext and nodMain.nodJourney.passengers_for(1) == 0, "%d passengers for there got off" % intForNext)
	dicSaved = SaveGame.read()
	_expect(int(dicSaved.station) == 1, "journey saved at %s" % objNext.strName)
	_expect(nodMain.nodJourney.intMissedStations == 0, "overrunning and backing up to a platform isn't a miss")
	var arrAboard := nodMain.nodJourney.arrPassengers.duplicate(true)
	var nodStation := nodMain.nodRailway.get_station_node(1)
	_expect(nodStation != null and nodStation.find_child("Platform", false, false) != null, "station drawn with its platform")
	if nodStation != null:
		var vc3Board := nodStation.global_position
		print("[journey_check] %s drawn at scene (%.0f, %.0f, %.0f) with %d pieces" % [objNext.strName, vc3Board.x, vc3Board.y, vc3Board.z, nodStation.get_child_count()])
	# ---- Running past the station after (on the main line) without stopping.
	var intMiss := 2
	while objRoute.get_station(intMiss) != null and objRoute.get_station(intMiss).is_siding():
		intMiss += 1
	var objMiss := objRoute.get_station(intMiss)
	var dicLengths := {}
	for intS: int in objRoute.get_station_count():
		var objS := objRoute.get_station(intS)
		dicLengths[objS.length_name()] = int(dicLengths.get(objS.length_name(), 0)) + 1
	print("[journey_check] platforms: %s" % dicLengths)
	if objMiss != null:
		await _move_to(nodMain, objMiss.fltStart + 20.0) # Part of the train beside it.
		await _move_to(nodMain, objMiss.fltEnd + nodMain.nodTrain.get_train_length() + Journey.FLT_MISS_GAP + 20.0)
		_expect(nodMain.nodJourney.intMissedStations == 1 and nodMain.nodJourney.objLastMissed == objMiss, "ran past %s: one station missed" % objMiss.strName)
	nodMain.queue_free()
	await process_frame

	# ---- Continue from there.
	GameSettings.intWorldSeed = intSeed + 100 # The save's seed must win.
	GameSettings.bolContinue = true
	nodMain = await _start_main()
	_expect(nodMain.nodRailway.objRoute.intSeed == intSeed, "continued journey uses the saved seed")
	_expect(absf(nodMain.nodTrain.get_distance() - objNext.stop_at(1)) < 0.5, "continues at %s's stop board" % objNext.strName)
	for intI: int in 30:
		await physics_frame
	_expect(nodMain.nodJourney.enmPhase == Journey.Phase.READY and nodMain.nodJourney.objHere != null and nodMain.nodJourney.objHere.intIndex == 1, "standing ready there (no second call)")
	_expect(nodMain.nodJourney.arrPassengers == arrAboard, "same passengers aboard")
	_expect(nodMain.nodRailway.bolLineReplayed, "the saved line was laid again, not planned")
	nodMain.queue_free()
	await process_frame

	# ---- Carry on from far along the line, facing backwards.
	dicSaved.station = intFar
	dicSaved.direction = -1
	dicSaved.erase("line") # As saved before lines were kept: planned, then saved with its line.
	SaveGame.write(dicSaved)
	GameSettings.bolContinue = true
	var intStart := Time.get_ticks_msec()
	nodMain = await _start_main()
	var objFar := nodMain.nodRailway.objRoute.get_station(intFar)
	print("[journey_check] carried on from station %d (%s, %.1f km along) after %.1f s" % [intFar, objFar.strName, objFar.fltStart / 1000.0, (Time.get_ticks_msec() - intStart) / 1000.0])
	_expect(nodMain.nodTrain.get_direction() == -1 and absf(nodMain.nodTrain.get_lead_distance() - objFar.stop_at(-1)) < 0.5, "far station: facing backwards at its other stop board")
	await process_frame
	_expect(not nodMain.nodRailway.bolLineReplayed and SaveGame.read().has("line"), "an older save without its line is planned, then saved with it")
	_expect(nodMain.nodRailway.objRoute.get_length() >= objFar.fltEnd + nodMain.nodRailway.fltPlanAhead - 60.0, "line planned on past it")
	nodMain.queue_free()
	await process_frame

	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = dicSettings.seed
	GameSettings.intMountainType = dicSettings.type
	print("[journey_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


## A crash while saving: the last journey, or the new one, is still there.
func _check_safe_save() -> void:
	var strNew := STR_TEST_PATH + SaveGame.STR_NEW
	SaveGame.write({"seed": 1, "station": 3})
	SaveGame.write({"seed": 1, "station": 4})
	_expect(int(SaveGame.read().get("station", -1)) == 4 and not FileAccess.file_exists(strNew), "a save takes the last one's place")
	var filHalf := FileAccess.open(strNew, FileAccess.WRITE)
	filHalf.store_string("[journey]\n\nversion=1\nsee")
	filHalf.close()
	_expect(int(SaveGame.read().get("station", -1)) == 4, "stopped while writing: the last journey is still there")
	SaveGame.write({"seed": 1, "station": 5})
	DirAccess.rename_absolute(ProjectSettings.globalize_path(STR_TEST_PATH), ProjectSettings.globalize_path(strNew))
	_expect(SaveGame.exists() and int(SaveGame.read().get("station", -1)) == 5, "stopped before it took its place: the new journey is read")
	SaveGame.clear()
	_expect(not SaveGame.exists() and SaveGame.read().is_empty(), "cleared, both files")


## Short there-and-back lines with stations in dead-end sidings, in a career: every load is for
## another station on the line, also while the line isn't laid to its end yet.
func _check_short_lines() -> void:
	for intSeed: int in [6, 62]:
		var resWorld: SnowMountainSettings = load("res://game/mountains.tres").duplicate(true)
		GameSettings.configure_world(resWorld, intSeed, 1)
		await resWorld.prepare()
		var nodRailway := Railway.new()
		nodRailway.objRoute = Railway.make_line(resWorld, RailLine.Shape.SHUTTLE, intSeed, Vector2.ZERO, 0.035, 280.0, GameSettings.planner_valley_cost(1)).objRoute
		var objRoute := nodRailway.objRoute
		var intLoads := 0
		var intBad := 0
		while true:
			var bolAll := objRoute.is_finished()
			for intStation: int in objRoute.get_station_count():
				for intVisit: int in (5 if bolAll else 1):
					for intNumber: int in [1, 5]:
						var nodJourney := Journey.new()
						nodJourney.nodRailway = nodRailway
						nodJourney.dicCareer = {"journey": intNumber, "levels": {}}
						nodJourney.intSeats = Career.seats(nodJourney.dicCareer)
						for intI: int in objRoute.intEndStation + 1:
							nodJourney.dicVisits[intI] = intVisit
						var dicWaiting := nodJourney.waiting_at(intStation)
						for dicLoad: Dictionary in dicWaiting.passengers + dicWaiting.parcels:
							intLoads += 1
							intBad += int(dicLoad.to < 0 or dicLoad.to > objRoute.intEndStation or dicLoad.to == intStation)
						if bolAll and intStation == objRoute.intEndStation:
							nodJourney.arrParcels = [{"from": intStation, "to": intStation + 1}]
							nodJourney._mend_destinations()
							intBad += int(nodJourney.arrParcels[0].to >= intStation or nodJourney._is_dead_end(nodJourney.arrParcels[0].to))
						nodJourney.free()
			if bolAll:
				break
			var intStations := objRoute.get_station_count()
			while objRoute.get_station_count() == intStations and not objRoute.is_finished():
				objRoute.plan_step()
		_expect(intLoads > 50 and intBad == 0, "short line, seed %d: %d loads, %d that can't be delivered" % [intSeed, intLoads, intBad])
		nodRailway.free()


func _start_main() -> SnowTrainMain:
	var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
	root.add_child(nodMain)
	var intFrames := 0
	while not (nodMain.nodRailway.bolReady and nodMain.nodTrain.visible) and intFrames < 6000:
		await physics_frame
		intFrames += 1
	_expect(nodMain.nodTrain.visible, "train placed")
	return nodMain


## Waits for the call to end. The arrival scene only starts once the loading screen has gone (at
## most LoadingScreen.fltMaxShow, 120 s), so this is real time with room for that on a slow machine.
func _wait_ready(nodJourney: Journey) -> void:
	var intStart: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - intStart < INT_CALL_WAIT_MSEC and nodJourney.enmPhase != Journey.Phase.READY:
		await physics_frame


## Puts the train (standing still, facing forwards) with its front at fltAt and lets the
## journey and the stations catch up.
func _move_to(nodMain: SnowTrainMain, fltAt: float) -> void:
	nodMain.nodTrain.objDrive.fltDistance = fltAt
	nodMain.nodTrain.objDrive.fltSpeed = 0.0
	nodMain.nodTrain.objDrive.fltLever = 0.0
	for intI: int in 40:
		await physics_frame


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[journey_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
