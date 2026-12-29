extends SceneTree
## Checks the career headless, with career and journey files of its own (yours are never
## touched). Run it with --fixed-fps so the driving goes faster than real time:
## godot --headless --fixed-fps 30 --path . -s tools/career_check.gd [-- --part=rules|early|station|mate|matestops|brakes|cafe --seed=3 --mountains=1 --minutes=40]
## - rules: tickets, prices, what an upgrade needs, saving, every stage's train.
## - early: journey 1 has the little engine and only parcels, going one station on; deliveries
##   earn points; Continue brings the same train; finishing pays tickets and starts journey 2.
## - station: the arrival scene's card: how far is left, staying until Continue this journey, then
##   Complete journey, the upgrades over the platform, New journey, and the title screen going back
##   to the upgrades; the card without the scene (the option off).
## - matestops: with the arrival scenes on, the mate carries on by itself after a while, at several
##   stations, sidings too.
## - mate: the driver's mate drives a full train by itself for --minutes of the game's time: how
##   well it stops, that nothing is missed, and that it gets into and out of sidings.
## - brakes: the station brakes finish a stop (level 1) or do all of it (level 2), and power runs
##   past.
## - cafe: the driver's coffee plays after the fifth call and gives the train back.
## Without --part, all of them. Exits 1 on a failure.

const STR_JOURNEY := "user://career_check_journey_%s.cfg"
const STR_CAREER := "user://career_check_%s.cfg"

var _intFailed := 0
var _strPart := ""
var _intSeed := 3
var _intMountains := 1
var _fltMinutes := 40.0


func _init() -> void:
	_run()


func _run() -> void:
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--part="):
			_strPart = strArg.trim_prefix("--part=")
		if strArg.begins_with("--seed="):
			_intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--mountains="):
			_intMountains = int(strArg.trim_prefix("--mountains="))
		if strArg.begins_with("--minutes="):
			_fltMinutes = float(strArg.trim_prefix("--minutes="))
	GameSettings.setup()
	# (Never saved: only the static values are changed.)
	GameSettings.bolFreeRide = false
	GameSettings.bolArrivalScene = false
	GameSettings.intWorldSeed = _intSeed
	GameSettings.intMountainType = _intMountains
	var strTag := "%s_%d_%d" % [_strPart, _intSeed, _intMountains]
	SaveGame.strPath = STR_JOURNEY % strTag
	Career.strPath = STR_CAREER % strTag
	_forget()
	await process_frame
	if _strPart == "" or _strPart == "rules":
		_check_rules()
	if _strPart == "" or _strPart == "early":
		await _check_early()
	if _strPart == "" or _strPart == "station":
		await _check_station()
	if _strPart == "" or _strPart == "matestops":
		await _check_mate_stops()
	if _strPart == "" or _strPart == "mate":
		await _check_mate()
	if _strPart == "" or _strPart == "brakes":
		await _check_brakes()
	if _strPart == "" or _strPart == "cafe":
		await _check_cafe()
	_forget()
	print("[career_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _forget() -> void:
	for strPath: String in [SaveGame.path(false), SaveGame.path(true), Career.strPath]:
		if FileAccess.file_exists(strPath):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(strPath))
	Career._strLoaded = ""
	Career.setup()


# ------------------------------------------------------------------ rules

func _check_rules() -> void:
	_expect(Career.intJourney == 1 and Career.intTickets == 0 and Career.dicLevels.is_empty(), "a new career starts at journey 1 with nothing")
	_expect(not Career.buy("speed"), "nothing to buy without tickets")
	Career.intTickets = 100
	_expect(Career.missing_for("mate") != "" and not Career.buy("mate"), "the mate needs the station brakes first")
	_expect(Career.missing_for("seats") != "", "cozier carriages need a carriage")
	_expect(Career.buy("auto_stop") and Career.buy("auto_stop") and not Career.buy("auto_stop"), "station brakes have two levels")
	_expect(Career.buy("mate"), "then the mate")
	_expect(Career.intTickets == 100 - 3 - 6 - 8, "prices taken (%d left)" % Career.intTickets)
	Career._strLoaded = ""
	Career.setup()
	_expect(Career.intTickets == 83 and int(Career.dicLevels.get("auto_stop", 0)) == 2, "the career is read back")
	var intWas := 0
	var bolGrows := true
	for intPoints: int in range(0, 5000, 10):
		var intNow := Career.tickets_for(float(intPoints))
		bolGrows = bolGrows and intNow >= intWas and intNow >= 1
		intWas = intNow
	_expect(bolGrows, "more points never earn fewer tickets (5000 earn %d)" % intWas)
	_expect(Career.tickets_for(Career.points_for_next(100.0)) == Career.tickets_for(100.0) + 1, "the next ticket is where it says")
	var fltSpeed := 0.0
	for intJourney: int in range(1, Career.ARR_STAGES.size() + 2):
		var dicCareer := {"journey": intJourney, "levels": {}}
		var dicStage := Career.stage(intJourney)
		var nodTrain := Train.new()
		TrainMaker.outfit(nodTrain, dicCareer)
		root.add_child(nodTrain)
		var fltLength := nodTrain.get_train_length()
		_expect(nodTrain.arrCars.size() == 1 + int(dicStage.carriages) + int(dicStage.van) and nodTrain.objDrive.fltSpeedLimit >= fltSpeed and fltLength < 78.0,
			"journey %d: %d cars, %.0f m, %.0f km/h, %d seats, %d parcels" % [intJourney, nodTrain.arrCars.size(), fltLength,
			nodTrain.objDrive.fltSpeedLimit * 3.6, Career.seats(dicCareer), Career.parcel_room(dicCareer)])
		fltSpeed = nodTrain.objDrive.fltSpeedLimit
		# Up the steepest line there is, from a stand.
		for intI: int in 60 * 180:
			nodTrain.objDrive.fltLever = 1.0
			nodTrain.objDrive.step(1.0 / 60.0, 0.035)
		_expect(nodTrain.get_speed() > 6.0, "it climbs 3.5%% at %.0f km/h" % (nodTrain.get_speed() * 3.6))
		nodTrain.free()
	_forget()


# ------------------------------------------------------------------ journey 1

func _check_early() -> void:
	var nodMain := await _start_main()
	var nodJourney := nodMain.nodJourney
	var nodTrain := nodMain.nodTrain
	var objRoute := nodMain.nodRailway.objRoute
	_expect(nodTrain.arrCars.size() == 1 and nodTrain.arrCars[0].fltLength < 8.0, "the little engine on its own")
	await _wait_ready(nodJourney)
	_expect(nodJourney.arrPassengers.is_empty() and nodJourney.arrParcels.size() >= 1, "only parcels aboard (%d)" % nodJourney.arrParcels.size())
	var bolNear := true
	var intBack := 0
	var intSeen := 0
	for intStation: int in 6:
		var dicWaiting := nodJourney.waiting_at(intStation)
		bolNear = bolNear and (dicWaiting.passengers as Array).is_empty()
		for dicParcel: Dictionary in dicWaiting.parcels:
			intSeen += 1
			bolNear = bolNear and int(dicParcel.to) <= intStation + 1 and int(dicParcel.to) != intStation and int(dicParcel.to) >= 0
			intBack += 1 if int(dicParcel.to) < intStation else 0
	_expect(bolNear and intSeen >= 12, "loads go one new station on at most, %d of %d back" % [intBack, intSeen])
	var intFor := nodJourney.parcels_for(1)
	await _call_at(nodMain, objRoute.get_station(1))
	_expect(nodJourney.intDeliveredParcels == intFor and nodJourney.fltPoints > Career.FLT_NEW_STATION_POINTS, "%d parcels delivered, %.1f points" % [intFor, nodJourney.fltPoints])
	_expect(nodJourney.arrParcels.size() <= nodJourney.intParcelRoom, "no more parcels than room")
	var fltPoints := nodJourney.fltPoints
	nodMain.queue_free()
	await process_frame

	# An upgrade bought meanwhile must not touch the journey under way.
	Career.intTickets = 5
	Career.buy("speed")
	GameSettings.bolContinue = true
	nodMain = await _start_main()
	nodJourney = nodMain.nodJourney
	for intI: int in 10:
		await physics_frame
	_expect(nodMain.nodTrain.arrCars.size() == 1 and is_equal_approx(nodJourney.fltPoints, fltPoints), "Continue: the same engine and points")
	_expect(is_equal_approx(nodMain.nodTrain.objDrive.fltSpeedLimit, float(Career.stage(1).speed)), "the journey keeps the upgrades it set off with")

	# The score page only shows the score.
	var nodPages := CareerPages.new()
	nodPages.nodJourney = nodJourney
	root.add_child(nodPages)
	await process_frame
	_expect(_button(nodPages, "Back") != null and nodPages.find_children("*", "Button", true, false).size() == 1, "the score page has nothing but Back")
	nodPages.free()
	nodJourney.fltPoints = 250.0
	var intHad := Career.intTickets
	Career.finish(nodJourney)
	_expect(Career.intJourney == 2 and Career.intTickets == intHad + Career.tickets_for(250.0), "finished: journey 2, %d tickets" % Career.intTickets)
	_expect(not SaveGame.exists(), "the finished journey isn't saved any more")
	Career.set_off()
	nodMain.queue_free()
	await process_frame
	GameSettings.intWorldSeed = _intSeed
	nodMain = await _start_main()
	_expect(nodMain.nodTrain.objDrive.fltSpeedLimit > float(Career.stage(2).speed), "journey 2: the bigger engine, a little quicker with its upgrade")
	nodMain.queue_free()
	await process_frame

	# A free ride, and a journey saved before there were careers, have the whole train.
	GameSettings.bolFreeRide = true
	nodMain = await _start_main()
	_expect(nodMain.nodTrain.arrCars.size() == 4 and nodMain.nodJourney.intSeats == Journey.INT_SEATS and nodMain.nodJourney.dicCareer.is_empty(), "a free ride has the whole train")
	await _wait_ready(nodMain.nodJourney)
	nodMain.queue_free()
	await process_frame
	GameSettings.bolFreeRide = false
	var dicOld := SaveGame.read()
	dicOld.erase("career")
	dicOld.erase("points")
	SaveGame.write(dicOld)
	GameSettings.bolContinue = true
	nodMain = await _start_main()
	_expect(nodMain.nodTrain.arrCars.size() == 4 and nodMain.nodJourney.dicCareer.is_empty(), "a journey from before careers keeps its train")
	nodMain.queue_free()
	await process_frame
	_forget()


# ------------------------------------------------------------------ completing at a station

func _check_station() -> void:
	GameSettings.bolArrivalScene = true
	var nodMain := await _start_main()
	var nodJourney := nodMain.nodJourney
	var nodArrival := nodJourney.nodArrival
	var nodCard: StationPanel = nodArrival._pnlStation
	var objRoute := nodMain.nodRailway.objRoute
	await _until(func() -> bool: return nodCard.visible)
	_expect(_shown(nodCard, "Continue this journey") != null and _shown(nodCard, "Complete journey") == null, "too early: only Continue this journey")
	_expect(nodCard._lblJourney.text == "Only 15.0 km until end of journey", nodCard._lblJourney.text)
	await _until(func() -> bool: return nodJourney.enmPhase == Journey.Phase.READY)
	_expect(SaveGame.exists(), "everyone aboard and saved")
	for intI: int in 30 * 30:
		await process_frame
	_expect(nodArrival.is_playing() and nodArrival.camPlatform.current and nodMain.nodTrain.bolHeld, "it stays at the station")
	var evtClick := InputEventMouseButton.new()
	evtClick.button_index = MOUSE_BUTTON_LEFT
	evtClick.pressed = true
	nodArrival._unhandled_input(evtClick)
	_expect(nodArrival.is_playing(), "a click beside the buttons does nothing")
	_shown(nodCard, "Continue this journey").pressed.emit()
	_expect(not nodArrival.is_playing() and nodMain.nodChaseCamera.current and not nodMain.nodTrain.bolHeld and not nodCard.visible, "Continue this journey: back to the train")

	# Past the distance.
	nodJourney.fltDistanceDriven = Career.reset_distance(nodJourney.dicCareer) + 1.0
	nodMain.nodTrain.place_at(-1, objRoute.get_station(0).fltEnd + 400.0)
	nodMain.nodTrain.objDrive.fltSpeed = 5.0
	await _until(func() -> bool: return nodJourney.enmPhase == Journey.Phase.TRAVELLING)
	var nodPanel := nodMain.find_child("JourneyPanel", true, false) as JourneyPanel
	_expect(nodPanel.describe().has("Complete journey at next station") and nodPanel._strSlim.ends_with("Complete journey at next station"), "the bottom card says so: %s" % nodPanel._strSlim)
	nodJourney.fltPoints = 250.0
	_place(nodMain, objRoute.get_station(1))
	await _until(func() -> bool: return nodCard.visible)
	_expect(_shown(nodCard, "Continue this journey") != null and _shown(nodCard, "Complete journey") != null, "far enough: both buttons")
	_shown(nodCard, "Complete journey").pressed.emit()
	_expect(nodJourney.enmPhase == Journey.Phase.READY and nodCard.is_asking() and Career.intJourney == 1, "it asks, with everything delivered (%.0f points)" % nodJourney.fltPoints)
	_shown(nodCard, "Not yet").pressed.emit()
	_expect(_shown(nodCard, "Complete journey") != null and nodArrival.is_playing(), "Not yet: still at the station")
	_shown(nodCard, "Continue this journey").pressed.emit()
	_expect(not nodArrival.is_playing(), "the player can keep going")

	# The option off: the card comes up after the call, over the train's view.
	GameSettings.bolArrivalScene = false
	_place(nodMain, objRoute.get_station(0))
	await _until(func() -> bool: return nodCard.visible)
	_expect(_shown(nodCard, "Complete journey") != null and nodMain.nodChaseCamera.current and nodMain.nodTrain.bolHeld, "offered again, without the scene too")
	_shown(nodCard, "Continue this journey").pressed.emit()
	_expect(not nodCard.visible and not nodMain.nodTrain.bolHeld, "and carries on from there")
	GameSettings.bolArrivalScene = true
	_place(nodMain, objRoute.get_station(1))
	await _until(func() -> bool: return nodCard.visible)
	_shown(nodCard, "Complete journey").pressed.emit()
	var intTickets := Career.tickets_for(nodJourney.fltPoints)
	_shown(nodCard, "Yes, complete it").pressed.emit()
	await process_frame
	_expect(Career.intJourney == 2 and Career.intTickets == intTickets and Career.bolChoosing and not SaveGame.exists(), "completed: %d tickets" % intTickets)
	_expect(nodArrival.camPlatform.current and nodMain.nodTrain.bolHeld and not nodCard.visible, "the upgrades open over the platform")
	var evtEsc := InputEventKey.new()
	evtEsc.keycode = KEY_ESCAPE
	evtEsc.pressed = true
	root.push_input(evtEsc)
	await process_frame
	_expect(not paused and _shown(nodMain._nodMenu, "New journey") != null, "Esc leaves the upgrades open")
	nodMain.queue_free()
	await process_frame

	# Closed there: the title screen goes back to them.
	Career._strLoaded = ""
	Career.setup()
	var nodTitle: Node = load("res://game/title.tscn").instantiate()
	root.add_child(nodTitle)
	await process_frame
	await process_frame
	_expect(_shown(nodTitle, "New journey") != null and _shown(nodTitle, "Options") == null and _shown(nodTitle, "Back") == null, "the title screen goes back to the upgrades")
	nodTitle.queue_free()
	await process_frame
	Career.set_off()
	Career._strLoaded = ""
	Career.setup()
	_expect(not Career.bolChoosing and Career.intTickets == intTickets, "after New journey they are done, tickets kept")
	GameSettings.bolArrivalScene = false
	GameSettings.intWorldSeed = _intSeed
	_forget()


func _check_mate_stops() -> void:
	Career.intJourney = 7
	Career.dicLevels = {"auto_stop": 2, "mate": 1}
	GameSettings.bolArrivalScene = true
	GameSettings.bolReturnToDriving = false
	var nodMain := await _start_main()
	var nodJourney := nodMain.nodJourney
	var nodArrival := nodJourney.nodArrival
	await _until(func() -> bool: return nodArrival.is_playing() and nodJourney.enmPhase == Journey.Phase.READY)
	for intI: int in 20 * 30:
		await process_frame
	_expect(nodArrival.is_playing() and nodMain.nodTrain.bolHeld and nodMain.nodMate.bolDriving, "Return to engine not ticked: the mate waits too")
	nodJourney.fltDistanceDriven = Career.reset_distance(nodJourney.dicCareer) + 1.0
	await process_frame
	GameSettings.bolReturnToDriving = true
	var dicSeen := {"calls": 0, "sidings": 0, "stuck": 0}
	nodJourney.call_started.connect(func(objStation: RailStation) -> void:
		dicSeen.calls += 1
		if objStation.is_siding() and not nodMain.nodRailway.objRoute.get_branch(objStation.intBranch).is_station_loop():
			dicSeen.sidings += 1)
	var fltReady := 0.0
	var fltLongest := 0.0
	var fltShortest := INF
	var fltAfter := 0.0
	var fltLongestAfter := 0.0
	for intI: int in int(_fltMinutes * 60.0 * Engine.physics_ticks_per_second):
		await physics_frame
		var fltStep := 1.0 / Engine.physics_ticks_per_second
		if nodArrival.is_playing() and nodJourney.enmPhase == Journey.Phase.READY:
			fltReady += fltStep
		elif fltReady > 0.0:
			fltLongest = maxf(fltLongest, fltReady)
			fltShortest = minf(fltShortest, fltReady)
			fltReady = 0.0
		fltAfter = fltAfter + fltStep if not nodArrival.is_playing() and nodMain.nodTrain.get_speed() < 0.05 else 0.0
		fltLongestAfter = maxf(fltLongestAfter, fltAfter)
	print("[career_check] %d calls, %d in sidings, %.1f km" % [dicSeen.calls, dicSeen.sidings, nodJourney.fltDistanceDriven / 1000.0])
	_expect(int(dicSeen.calls) >= 3 and nodMain.nodMate.bolDriving, "the mate keeps going, %d calls" % dicSeen.calls)
	_expect(fltShortest > 9.0 and fltLongest < 11.0, "ticked: it waits %.1f to %.1f s at the card where the journey can be completed" % [fltShortest, fltLongest])
	GameSettings.bolReturnToDriving = false
	_expect(fltLongestAfter < 6.0, "then sets off within %.1f s" % fltLongestAfter)
	nodMain.queue_free()
	await process_frame
	GameSettings.bolArrivalScene = false
	_forget()


# ------------------------------------------------------------------ the driver's mate

func _check_mate() -> void:
	Career.intJourney = 7
	Career.dicLevels = {"auto_stop": 2, "mate": 1}
	var nodMain := await _start_main()
	var nodJourney := nodMain.nodJourney
	var nodTrain := nodMain.nodTrain
	var objRoute := nodMain.nodRailway.objRoute
	_expect(nodMain.nodMate.bolDriving, "the mate has the train from the start")
	# {worst: m from the board, sidings, turns} (a Dictionary, so the lambdas share it).
	var dicSeen := {"calls": 0, "worst": 0.0, "sidings": 0, "loops": 0, "turns": 0, "most": 0}
	var fltClock: Array[float] = [0.0]
	nodJourney.call_started.connect(func(objStation: RailStation) -> void:
		dicSeen.calls += 1
		var intDir := nodTrain.objPath.track_dir(nodTrain.get_lead_distance()) * nodTrain.get_direction()
		var fltOff := absf(nodTrain.objPath.main_distance(nodTrain.get_lead_distance()) - objStation.stop_at(intDir))
		if int(dicSeen.calls) > 1:
			dicSeen.worst = maxf(dicSeen.worst, fltOff)
		print("[career_check] at station %d after %.1f min, %d aboard, heading %d" % [objStation.intIndex, fltClock[0] / 60.0, nodJourney.arrPassengers.size() + nodJourney.arrParcels.size(), intDir])
		if objStation.is_siding():
			dicSeen["loops" if objRoute.get_branch(objStation.intBranch).is_station_loop() else "sidings"] += 1)
	nodTrain.direction_changed.connect(func(_intDirection: int) -> void: dicSeen.turns += 1)
	var fltTime := 0.0
	var fltStill := 0.0
	var fltLongestStill := 0.0
	while fltTime < _fltMinutes * 60.0:
		await physics_frame
		var fltStep := 1.0 / Engine.physics_ticks_per_second
		fltTime += fltStep
		fltClock[0] = fltTime
		fltStill = fltStill + fltStep if nodTrain.get_speed() < 0.05 else 0.0
		fltLongestStill = maxf(fltLongestStill, fltStill)
		dicSeen.most = maxi(dicSeen.most, nodJourney.arrPassengers.size())
	var intHere := nodJourney.intLastStation
	print("[career_check] %.0f minutes on %s: %d calls, now at station %d, %.1f km, %.0f points (%d tickets), %d passengers and %d parcels delivered, %d aboard (most %d), %d turns" % [
		_fltMinutes, RailLine.ARR_SHAPE_NAMES[nodMain.nodRailway.enmShape], dicSeen.calls, intHere, nodJourney.fltDistanceDriven / 1000.0, nodJourney.fltPoints, Career.tickets_for(nodJourney.fltPoints),
		nodJourney.intDeliveredPassengers, nodJourney.intDeliveredParcels, nodJourney.arrPassengers.size() + nodJourney.arrParcels.size(), dicSeen.most, dicSeen.turns])
	_expect(nodMain.nodMate.bolDriving, "nobody else touched the lever")
	_expect(int(dicSeen.calls) >= int(_fltMinutes / 8.0), "it keeps calling at stations (%d)" % dicSeen.calls)
	_expect(float(dicSeen.worst) < 3.0, "stops within %.1f m of the board" % dicSeen.worst)
	_expect(nodJourney.intMissedStations == 0, "no station missed (%d)" % nodJourney.intMissedStations)
	_expect(fltLongestStill < 60.0, "never stands about (%.0f s at most)" % fltLongestStill)
	print("[career_check] called in %d sidings and %d station loops" % [dicSeen.sidings, dicSeen.loops])

	# The player's hand on the lever takes over, and a stop with power put on is run past.
	nodTrain.objDrive.fltLever = 0.31
	await physics_frame
	await physics_frame
	_expect(not nodMain.nodMate.bolDriving, "a hand on the lever takes over")
	nodMain.queue_free()
	await process_frame
	_forget()


# ------------------------------------------------------------------ the station brakes

func _check_brakes() -> void:
	Career.intJourney = 6
	Career.dicLevels = {"auto_stop": 1}
	var nodMain := await _start_main(false)
	await _wait_ready(nodMain.nodJourney)
	var objStation := nodMain.nodRailway.objRoute.get_station(1)
	var nodMate := nodMain.nodMate
	_expect(not nodMate.bolDriving, "no mate without the upgrade")
	_expect(await _run_at(nodMain, objStation, 0.4, false) > 50.0, "level 1 leaves a train under power alone")
	_expect(absf(await _run_at(nodMain, objStation, -0.05, false)) < 3.0, "level 1 finishes a stop the player begins")
	nodMain.nodJourney.dicVisits.clear()
	nodMate.intStationBrakes = 2
	_expect(absf(await _run_at(nodMain, objStation, 0.4, false)) < 3.0, "level 2 stops by itself")
	_expect(await _run_at(nodMain, objStation, 0.4, true) > 50.0, "power during the stop runs past")
	nodMain.queue_free()
	await process_frame
	_forget()


## Lets the train run at a station from 900 m off at 18 m/s with the lever at fltLever (and
## then full power once the brakes have come on, if bolPowerOn). Returns how far past the board
## (m) it stopped, or had got to when it was 60 m past.
func _run_at(nodMain: SnowTrainMain, objStation: RailStation, fltLever: float, bolPowerOn: bool) -> float:
	var nodTrain := nodMain.nodTrain
	var fltBoard := objStation.stop_at(1)
	nodTrain.place_at(-1, fltBoard - 900.0)
	for intI: int in 10:
		await physics_frame
	nodTrain.objDrive.fltSpeed = 18.0
	nodTrain.objDrive.fltLever = fltLever
	var intFrames := 0
	while intFrames < 60 * 240 and nodTrain.get_speed() > 0.05 and nodTrain.get_main_distance() < fltBoard + 60.0:
		await physics_frame
		intFrames += 1
		if bolPowerOn and nodMain.nodMate.objStopFor != null:
			nodTrain.objDrive.fltLever = 1.0
	var fltPast := nodTrain.get_main_distance() - fltBoard
	print("[career_check] %.1f m from the board at %.1f m/s" % [fltPast, nodTrain.get_speed()])
	return fltPast


# ------------------------------------------------------------------ the coffee

func _check_cafe() -> void:
	Career.intJourney = 4
	Career.dicLevels = {"cafe": 1}
	GameSettings.bolArrivalScene = true
	var nodMain := await _start_main(false) # Only the coffee.
	var nodJourney := nodMain.nodJourney
	await _wait_ready(nodJourney)
	_expect(not nodMain.nodCafe.is_playing(), "no coffee after the first call")
	nodJourney.dicVisits[0] = Career.INT_CAFE_EVERY - 1
	await _call_at(nodMain, nodMain.nodRailway.objRoute.get_station(1))
	await process_frame
	await process_frame
	_expect(nodMain.nodCafe.is_playing() and nodMain.nodCafe.camPlatform.current, "a coffee after call %d" % nodJourney.get_calls())
	_expect(nodMain.nodTrain.bolHeld, "the train waits")
	var intFrames := 0
	while nodMain.nodCafe.is_playing() and intFrames < 3000:
		await process_frame
		intFrames += 1
	_expect(not nodMain.nodCafe.is_playing() and not nodMain.nodTrain.bolHeld and nodMain.nodChaseCamera.current, "then the train is the player's again")
	# With the arrival scene too: the coffee waits for Continue this journey.
	var nodArrival := nodJourney.nodArrival
	nodArrival.bolEnabled = true
	nodJourney.dicVisits[0] = int(nodJourney.dicVisits[0]) + Career.INT_CAFE_EVERY - 1
	_place(nodMain, nodMain.nodRailway.objRoute.get_station(2))
	await _until(func() -> bool: return nodArrival.is_playing() and nodJourney.enmPhase == Journey.Phase.READY)
	await process_frame
	await process_frame
	_expect(not nodMain.nodCafe.is_playing(), "no coffee while the station's card is up")
	nodArrival.skip()
	await process_frame
	await process_frame
	_expect(nodMain.nodCafe.is_playing() and nodMain.nodTrain.bolHeld and nodMain.nodCafe.camPlatform.current, "the coffee comes after Continue this journey")
	nodMain.nodCafe.finish()
	_expect(nodMain.nodChaseCamera.current and not nodMain.nodTrain.bolHeld, "and then the train again")
	nodMain.queue_free()
	await process_frame
	GameSettings.bolArrivalScene = false
	_forget()


# ------------------------------------------------------------------ helpers

func _start_main(bolArrivals: bool = true) -> SnowTrainMain:
	var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
	(nodMain.get_node("Arrival") as ArrivalScene).bolEnabled = bolArrivals
	var nodTerrain: NoiseTerrain = nodMain.get_node("NoiseTerrain")
	nodTerrain.view_cells = 1
	nodTerrain.max_lod = 2
	nodTerrain.tree_grid = 8
	root.add_child(nodMain)
	nodTerrain.view_cells = 1 # (The detail option set it.)
	var intEnd := Time.get_ticks_msec() + 90000
	while not (nodMain.nodRailway.bolReady and nodMain.nodTrain.visible) and Time.get_ticks_msec() < intEnd:
		await physics_frame
	_expect(nodMain.nodTrain.visible, "train placed")
	return nodMain


func _wait_ready(nodJourney: Journey) -> void:
	var intFrames := 0
	while intFrames < 6000 and nodJourney.enmPhase != Journey.Phase.READY:
		await physics_frame
		intFrames += 1
	_expect(nodJourney.enmPhase == Journey.Phase.READY, "the call is over")


## Puts the train at a station's stop board and waits until the call is over.
func _call_at(nodMain: SnowTrainMain, objStation: RailStation) -> void:
	nodMain.nodTrain.place_at(objStation.intBranch, objStation.stop_at(1) - objStation.fltTrackOffset)
	for intI: int in 10:
		await physics_frame
	await _wait_ready(nodMain.nodJourney)
	_expect(nodMain.nodJourney.objHere == objStation, "called at %s" % objStation.strName)


## Puts the train at a station's stop board.
func _place(nodMain: SnowTrainMain, objStation: RailStation) -> void:
	nodMain.nodTrain.objDrive.fltSpeed = 0.0
	nodMain.nodTrain.place_at(objStation.intBranch, objStation.stop_at(1) - objStation.fltTrackOffset)


func _until(cbDone: Callable) -> void:
	var intEnd := Time.get_ticks_msec() + 120000
	while not cbDone.call() and Time.get_ticks_msec() < intEnd:
		await process_frame
	_expect(cbDone.call(), "in time")


## A button that can be seen, or null.
func _shown(nodIn: Node, strText: String) -> Button:
	var btnFound := _button(nodIn, strText)
	return btnFound if btnFound != null and btnFound.is_visible_in_tree() else null


func _button(nodIn: Node, strText: String) -> Button:
	for nodChild: Node in nodIn.find_children("*", "Button", true, false):
		if (nodChild as Button).text == strText and not nodChild.is_queued_for_deletion():
			return nodChild as Button
	return null


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[career_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
