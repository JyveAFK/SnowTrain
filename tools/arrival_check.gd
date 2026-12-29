extends SceneTree
## Checks the arrival scene in the main scene, with a journey file of its own (your saved
## journey is never touched): a new journey calls at the first station and the scene plays
## (the platform camera takes over, the HUD hides, the train is held, people come and go,
## the steps are taken as they happen), the guard whistles and, with Return to engine ticked, it ends by
## itself (the camera you had comes back, all aboard, saved; not ticked, it stays until the player continues); at the next main-line station skipping it takes
## every step at once, and at the one after a crowd gets off and on (--off=, --on=, --parcels=).
## It begins with the guard's whistle, the people waiting on the platform already and nobody off the train, and no view goes before its time.
## All the while nobody may walk through anyone or anything, or give up on getting somewhere, and
## the view has to change (C too). With --shots=DIR it saves a shot of every view there (needs a
## display: xvfb-run; --quick builds less ground detail).
## godot --headless --path . --fixed-fps 30 -s tools/arrival_check.gd [-- --seed=7 --shots=DIR --quick]

const STR_TEST_PATH := "user://arrival_check.cfg"

const FLT_TOUCH := 0.44 # m between two people's middles: any nearer is walking through each other.

var _intFailed := 0
var _intOff := 9
var _intOn := 14
var _intParcels := 3
var _strShots := ""
var _intShots := 0
var _intShotOf := 0 # Views seen when the last shot was taken.
var _fltNearest := INF # The nearest two people came, and anyone to something standing there.
var _fltNearestThing := INF
var _strNearest := ""
var _intViews := 0
var _fltView := 0.0 # Seconds the view has been up, and the shortest one was.
var _fltShortestView := INF


func _init() -> void:
	_run()


func _run() -> void:
	var intSeed := 7
	var strShots := ""
	var bolQuick := false
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--shots="):
			strShots = strArg.trim_prefix("--shots=")
		if strArg.begins_with("--off="):
			_intOff = int(strArg.trim_prefix("--off="))
		if strArg.begins_with("--on="):
			_intOn = int(strArg.trim_prefix("--on="))
		if strArg.begins_with("--parcels="):
			_intParcels = int(strArg.trim_prefix("--parcels="))
		if strArg == "--quick":
			bolQuick = true
	GameSettings.setup()
	var dicSettings := {"seed": GameSettings.intWorldSeed, "type": GameSettings.intMountainType, "arrival": GameSettings.bolArrivalScene, "return": GameSettings.bolReturnToDriving}
	SaveGame.strPath = STR_TEST_PATH
	Career.bolEnabled = false # The whole train.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = intSeed
	GameSettings.intMountainType = 1
	GameSettings.bolContinue = false
	GameSettings.bolArrivalScene = true
	GameSettings.bolReturnToDriving = true # The scenes end by themselves.
	_strShots = strShots
	if strShots != "":
		DirAccess.make_dir_recursive_absolute(strShots)

	var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
	if bolQuick:
		var nodTerrain: NoiseTerrain = nodMain.get_node("NoiseTerrain")
		nodTerrain.view_cells = 3
		nodTerrain.max_lod = 4
		nodTerrain.tree_grid = 16
	if strShots == "":
		# Nothing to look at: hardly any ground, and no waiting for it.
		var nodGround: NoiseTerrain = nodMain.get_node("NoiseTerrain")
		nodGround.view_cells = 1
		nodGround.max_lod = 2
		nodGround.tree_grid = 8
	(nodMain.get_node("Loading") as LoadingScreen).bolShow = false
	root.add_child(nodMain)
	var nodArrival: ArrivalScene = nodMain.get_node("Arrival")
	var camPlatform: Camera3D = nodMain.get_node("PlatformCamera")
	var nodHud: CanvasLayer = nodMain.get_node("HUD")
	var nodTrain := nodMain.nodTrain
	var nodJourney := nodMain.nodJourney
	var intFrames := 0
	await _wait_for_view(camPlatform)

	# ---- The first call plays the scene through.
	_expect(nodArrival.is_playing(), "the scene plays at the first call")
	if not nodArrival.is_playing():
		_end(dicSettings)
		return
	var objFirst := nodJourney.objHere
	var arrSteps := nodJourney.get_steps()
	var intOn := 0
	for dicStep: Dictionary in arrSteps:
		if str(dicStep.what) == "on":
			intOn += 1
	_expect(camPlatform.current, "the platform camera took over")
	_expect(not nodHud.visible, "the HUD is hidden")
	_expect(nodTrain.bolHeld, "the train is held")
	var nodStation := nodMain.nodRailway.get_station_node(objFirst.intIndex)
	var nodCast := nodStation.get_node_or_null("ArrivalCast")
	_expect(nodCast != null and nodArrival._objCameras.strShot == "the guard", "it begins with the guard")
	_check_waiting(nodArrival, intOn)

	# ---- Doors: without markers one at the middle of each carriage; with Door1 / Door2
	# markers 8 m apart, two per carriage that far apart on the platform edge.
	var intCarriages := nodTrain.arrCars.size() - 1
	_expect(nodArrival._arrDoors.size() == intCarriages, "a door at the middle of each carriage without markers (%d)" % nodArrival._arrDoors.size())
	var arrAdded: Array[Node3D] = []
	for intI: int in range(1, nodTrain.arrCars.size()):
		var objCar := nodTrain.arrCars[intI]
		for intD: int in 2:
			var mrkDoor := Marker3D.new()
			mrkDoor.name = "Door%d" % (intD + 1)
			mrkDoor.position = Vector3(1.4, 0.5, -4.0 + 8.0 * float(intD))
			var nodHolder: Node3D = objCar
			if objCar.nodSlot != null:
				nodHolder = objCar.nodSlot
			nodHolder.add_child(mrkDoor)
			arrAdded.append(mrkDoor)
	nodArrival._find_doors()
	var bolPairs := nodArrival._arrDoors.size() == intCarriages * 2
	if bolPairs:
		for intI: int in intCarriages:
			var fltApart := nodArrival._arrDoors[intI * 2].distance_to(nodArrival._arrDoors[intI * 2 + 1])
			bolPairs = bolPairs and absf(fltApart - 8.0) < 0.6
	_expect(bolPairs, "Door1 / Door2 markers give two doors per carriage, 8 m apart (%d doors)" % nodArrival._arrDoors.size())
	for mrkDoor: Node3D in arrAdded:
		mrkDoor.get_parent().remove_child(mrkDoor)
		mrkDoor.free()
	nodArrival._find_doors()
	print("[arrival_check] %s: %d steps, %d getting on" % [objFirst.strName, arrSteps.size(), intOn])
	nodTrain.objDrive.fltLever = 1.0 # Held: this must not move it.
	var fltStart := Time.get_ticks_msec() / 1000.0
	var arrStepsSeen: Array[String] = []
	nodJourney.step_taken.connect(func(strWhat: String, _dicItem: Dictionary) -> void: arrStepsSeen.append(strWhat))
	var objCameras := nodArrival._objCameras
	var objCrowd := nodArrival._objCrowd
	var fltScene := 0.0
	intFrames = 0
	var fltMaxSpeed := 0.0
	while nodArrival.is_playing() and intFrames < 6000:
		await process_frame
		intFrames += 1
		fltScene += nodArrival.get_process_delta_time()
		fltMaxSpeed = maxf(fltMaxSpeed, nodTrain.get_speed())
		await _watch(nodArrival)
	print("[arrival_check] the scene took %.1f s of game time (%.1f s here)" % [fltScene, Time.get_ticks_msec() / 1000.0 - fltStart])
	_expect(not nodArrival.is_playing(), "the scene ended by itself")
	_expect(fltMaxSpeed < 0.01, "the train stayed still")
	_check_people(objCrowd)
	_expect(objCameras.arrShown.size() >= 4 and objCameras.arrShown.slice(0, 2) == (["the guard", "platform"] as Array[String]), "several views: %s" % ", ".join(objCameras.arrShown))
	_check_views(nodArrival)
	_expect(_all_cars_shown(nodTrain) and is_equal_approx(camPlatform.fov, 50.0), "the carriages are all there and the camera is as it was")
	_expect(arrStepsSeen.size() == arrSteps.size(), "every step was taken as it happened (%d of %d)" % [arrStepsSeen.size(), arrSteps.size()])
	_expect(nodJourney.enmPhase == Journey.Phase.READY and nodJourney.objHere == objFirst, "all aboard at %s" % objFirst.strName)
	_expect(nodJourney.arrPassengers.size() == intOn, "%d passengers aboard" % nodJourney.arrPassengers.size())
	_expect(nodMain.nodChaseCamera.current and nodHud.visible and not nodTrain.bolHeld, "back to the chase camera, HUD shown, train free")
	_expect(not SaveGame.read().is_empty(), "journey saved")
	if strShots != "":
		for intI: int in 40:
			await process_frame
		root.get_texture().get_image().save_png("%s/route_map.png" % strShots)
		print("[arrival_check] shot %s/route_map.png" % strShots)
	for dicWho: Dictionary in nodJourney.arrPassengers:
		_expect(dicWho.has("name") and dicWho.has("why") and int(dicWho.to) != int(dicWho.from), "%s aboard for %s, %s" % [dicWho.get("name", "?"), nodJourney.station_name(int(dicWho.to)), dicWho.get("why", "?")])
		break

	# ---- The next main-line station: skip it.
	nodTrain.objDrive.fltLever = 0.0
	var objRoute := nodMain.nodRailway.objRoute
	var objNext: RailStation = null
	var intTry := 1
	while objNext == null and intTry < 12:
		while objRoute.get_station_count() <= intTry and not objRoute.is_finished():
			nodMain.nodRailway.plan_step_now()
		if objRoute.get_station_count() > intTry and objRoute.get_station(intTry).intBranch < 0:
			objNext = objRoute.get_station(intTry)
		intTry += 1
	_expect(objNext != null, "a main-line station further on")
	if objNext != null:
		while objRoute.get_length() < objNext.fltEnd + 500.0:
			nodMain.nodRailway.plan_step_now()
		nodTrain.objDrive.fltDistance = objNext.stop_at(1)
		nodTrain.objDrive.fltSpeed = 0.0
		await _wait_for_view(camPlatform)
		_expect(nodArrival.is_playing(), "the scene plays at %s" % objNext.strName)
		await physics_frame
		objCameras = nodArrival._objCameras
		for strPlace: String in ArrivalCameras.ARR_PLACES:
			await process_frame
			if objCameras.show_place(strPlace):
				await _shoot("place_%s" % strPlace.replace(" ", "_"))
				_expect(strPlace == "window" or _all_cars_shown(nodTrain), "the view \"%s\" works here" % strPlace)
			else:
				print("[arrival_check] the view \"%s\" doesn't suit this station" % strPlace)
		var intViews := objCameras.arrShown.size()
		var evtKey := InputEventKey.new()
		evtKey.keycode = KEY_C
		evtKey.pressed = true
		nodArrival._unhandled_input(evtKey)
		_expect(nodArrival.is_playing() and objCameras.arrShown.size() == intViews + 1, "C goes to the next view")
		objCameras.show_place("window")
		await _check_staying(nodArrival, nodJourney)
		_expect(not nodArrival.is_playing() and nodJourney.enmPhase == Journey.Phase.READY and nodJourney.get_steps().is_empty(), "skipping takes every step at once")
		_expect(nodMain.nodChaseCamera.current and not nodTrain.bolHeld, "skipping gives the camera and train back")
		_expect(_all_cars_shown(nodTrain), "skipping while looking out of the window shows the carriage again")
		await _check_busy(nodMain, objNext.intIndex)
	_end(dicSettings)


## Return to engine not ticked: everyone gets aboard and the view stays; ticking it takes it back to the train.
## Ticked again at the end; the player continues before that.
func _check_staying(nodArrival: ArrivalScene, nodJourney: Journey) -> void:
	var nodCard := nodArrival._pnlStation
	var chkReturn := nodCard._chkReturn
	_expect(chkReturn.is_visible_in_tree() and chkReturn.button_pressed, "the card has the tick box, as it was left")
	chkReturn.set_pressed_no_signal(false) # (With its signal it would be saved.)
	GameSettings.bolReturnToDriving = false
	nodArrival._all_aboard()
	for intI: int in 30 * 20:
		await process_frame
	_expect(nodArrival.is_playing() and nodArrival.camPlatform.current and nodJourney.enmPhase == Journey.Phase.READY, "not ticked: still at the station 20 s after everyone is aboard")
	var evtClick := InputEventMouseButton.new()
	evtClick.button_index = MOUSE_BUTTON_LEFT
	evtClick.pressed = true
	nodArrival._unhandled_input(evtClick)
	_expect(nodArrival.is_playing(), "a click beside the buttons does nothing")
	GameSettings.bolReturnToDriving = true
	for intI: int in 30:
		await process_frame
	_expect(nodArrival.is_playing() and nodCard._lblNext.text.begins_with("Back to the train in"), "ticked: %s" % nodCard._lblNext.text)
	# Replay: the way back to the train waits for it, C ends it, and so does carrying on.
	var objReplay := nodArrival._objReplay
	_expect(nodCard._btnReplay.disabled != objReplay.has_moment(), "Replay is there for: %s" % ", ".join(objReplay.get_moments()))
	if not objReplay.has_moment():
		objReplay.film("the guard", [nodArrival._objGuard], nodArrival._objGuard.vc2Place, 5.0, 8.0)
		for intI: int in 30 * 3: # (Not so long that it goes back to the train.)
			objReplay.record(0.1)
	nodArrival.replay()
	var fltLeft := nodArrival._fltReturnLeft
	for intI: int in 30 * 2:
		await process_frame
	_expect(nodArrival.is_replaying() and nodArrival._fltReturnLeft == fltLeft, "going back waits while it plays again")
	nodArrival.next_view()
	_expect(nodArrival.is_playing() and not nodArrival.is_replaying() and nodArrival._nodCast.visible, "C: back to the scene")
	nodArrival.replay()
	await process_frame
	nodCard._ask()
	_expect(not nodArrival.is_replaying() and nodCard.is_asking(), "Complete journey ends it too")
	nodCard.stop_asking()
	nodArrival.replay()
	await process_frame
	_expect(nodArrival.is_replaying(), "and it plays again")
	var evtSpace := InputEventKey.new()
	evtSpace.keycode = KEY_SPACE
	evtSpace.pressed = true
	nodArrival._unhandled_input(evtSpace)


## A station further on with a crowd: many getting off and on, and parcels both ways.
func _check_busy(nodMain: SnowTrainMain, intAfter: int) -> void:
	var nodArrival: ArrivalScene = nodMain.get_node("Arrival")
	var nodJourney := nodMain.nodJourney
	var objRoute := nodMain.nodRailway.objRoute
	var objBusy: RailStation = null
	var intI := intAfter + 1
	while objBusy == null:
		while not objRoute.is_finished() and (objRoute.get_station_count() <= intI or objRoute.get_length() < objRoute.get_station(intI).fltEnd + 500.0):
			nodMain.nodRailway.plan_step_now()
		if objRoute.get_station_count() <= intI:
			print("[arrival_check] no station left on this short line for the crowd: try another seed")
			return
		if objRoute.get_station(intI).intBranch < 0:
			objBusy = objRoute.get_station(intI)
		intI += 1
	var rngWho := RandomNumberGenerator.new()
	rngWho.seed = 5
	nodJourney.arrPassengers.clear()
	nodJourney.arrParcels.clear()
	for intP: int in _intOff:
		nodJourney.arrPassengers.append(_someone(rngWho, 0, objBusy.intIndex))
	var dicWaiting := nodJourney.waiting_at(objBusy.intIndex)
	(dicWaiting.passengers as Array).clear()
	(dicWaiting.parcels as Array).clear()
	for intP: int in _intOn:
		(dicWaiting.passengers as Array).append(_someone(rngWho, objBusy.intIndex, objBusy.intIndex + 1))
	for intP: int in _intParcels:
		nodJourney.arrParcels.append(Journey._parcel(rngWho, 0, objBusy.intIndex))
		(dicWaiting.parcels as Array).append(Journey._parcel(rngWho, objBusy.intIndex, objBusy.intIndex + 1))
	PassengerLook.give_looks(nodJourney.arrPassengers, 1)
	PassengerLook.give_looks(dicWaiting.passengers, 2)
	nodMain.nodTrain.objDrive.fltDistance = objBusy.stop_at(1)
	nodMain.nodTrain.objDrive.fltSpeed = 0.0
	await _wait_for_view(nodArrival.camPlatform)
	_expect(nodArrival.is_playing(), "the scene plays at busy %s: %d off, %d on, %d parcels each way" % [objBusy.strName, _intOff, _intOn, _intParcels])
	var objCrowd := nodArrival._objCrowd
	var objCameras := nodArrival._objCameras
	_expect(objCameras.strShot == "the guard", "it begins with the guard here too (%s)" % objCameras.strShot)
	_check_waiting(nodArrival, _intOn)
	_intShotOf = 0
	_intViews = 0
	var arrSeen: Array[String] = []
	nodJourney.step_taken.connect(func(strWhat: String, _dicItem: Dictionary) -> void: arrSeen.append(strWhat))
	var intSteps := nodJourney.get_steps().size()
	var fltScene := 0.0
	var fltWorst := 0.0
	var fltFrames := 0.0
	var intFrames := 0
	var fltAllSeen := -1.0
	while nodArrival.is_playing() and fltScene < 200.0:
		var intFrom := Time.get_ticks_usec()
		await process_frame
		var fltFrame := float(Time.get_ticks_usec() - intFrom) / 1000.0
		fltWorst = maxf(fltWorst, fltFrame)
		fltFrames += fltFrame
		intFrames += 1
		fltScene += nodArrival.get_process_delta_time()
		if fltAllSeen < 0.0 and arrSeen.size() == intSteps:
			fltAllSeen = nodArrival._fltClock
		await _watch(nodArrival)
	_expect(not nodArrival.is_playing(), "the busy scene ended by itself after %.0f s" % fltScene)
	_expect(fltAllSeen >= 0.0 and fltAllSeen < nodArrival.fltLongest, "everyone got on and off in time (%.0f of %.0f s of the scene)" % [fltAllSeen, nodArrival.fltLongest])
	_check_people(objCrowd, 2) # (In a crowd like this someone may have to push through now and then.)
	_check_views(nodArrival)
	_expect(objCameras.arrShown.size() >= 6, "views: %s" % ", ".join(objCameras.arrShown))
	print("[arrival_check] frames: %.1f ms on average, %.1f ms the longest" % [fltFrames / float(intFrames), fltWorst])


static func _someone(rngWho: RandomNumberGenerator, intFrom: int, intTo: int) -> Dictionary:
	return {"from": intFrom, "to": intTo, "name": Folk.first_name(rngWho), "coat": rngWho.randi() % Folk.INT_COATS, "why": Folk.reason(rngWho), "met": rngWho.randf() < 0.6}


## Measures how near people come to each other and to what stands on the platform (not in a doorway).
func _watch(nodArrival: ArrivalScene) -> void:
	var objCrowd := nodArrival._objCrowd
	if objCrowd == null:
		return
	var arrAll := objCrowd.get_walkers()
	for intA: int in arrAll.size():
		var objA := arrAll[intA]
		if not objA.visible or objA.bolStraight or objA.scale.x < 0.99:
			continue
		for vc3Thing: Vector3 in objCrowd._arrThings:
			_fltNearestThing = minf(_fltNearestThing, objA.vc2Place.distance_to(Vector2(vc3Thing.x, vc3Thing.y)) - vc3Thing.z)
		for intB: int in intA:
			var objB := arrAll[intB]
			if not objB.visible or objB.bolStraight or objB.scale.x < 0.99:
				continue
			var fltApart := objA.vc2Place.distance_to(objB.vc2Place)
			if fltApart < _fltNearest:
				_fltNearest = fltApart
				_strNearest = "%s (%s) and %s (%s) at %.1f s" % [objA.nodModel.name, objA.vc2Place, objB.nodModel.name, objB.vc2Place, nodArrival._fltClock]
	# How long each view is up.
	if nodArrival._objCameras != null and nodArrival.is_playing():
		if nodArrival._objCameras.arrShown.size() != _intViews:
			if _intViews > 0:
				_fltShortestView = minf(_fltShortestView, _fltView)
			_intViews = nodArrival._objCameras.arrShown.size()
		_fltView = nodArrival._objCameras._fltUp
	# A shot of each view once it has settled.
	var objCameras := nodArrival._objCameras
	if _strShots != "" and objCameras != null and objCameras.arrShown.size() != _intShotOf and objCameras._fltUp > 1.6:
		_intShotOf = objCameras.arrShown.size()
		await _shoot(objCameras.strShot.replace(" ", "_"))


func _shoot(strName: String) -> void:
	if _strShots == "":
		return
	root.disable_3d = false
	for intI: int in 2:
		await process_frame
	_intShots += 1
	var strPath := "%s/%02d_%s.png" % [_strShots, _intShots, strName]
	root.get_texture().get_image().save_png(strPath)
	print("[arrival_check] shot %s" % strPath)
	root.disable_3d = true # (Drawn in software here: only what's looked at.)


func _check_people(objCrowd: PlatformCrowd, intMayGiveUp: int = 0) -> void:
	_expect(_fltNearest > FLT_TOUCH, "nobody walked through anyone (%.2f m apart at the nearest: %s)" % [_fltNearest, _strNearest])
	_expect(_fltNearestThing > 0.1, "or through anything standing there (%.2f m from it)" % _fltNearestThing)
	_expect(objCrowd.intGaveUp <= intMayGiveUp, "nobody got stuck for long (%d)" % objCrowd.intGaveUp)


## At the beginning only the guard and those waiting to get on are there, all to be seen (but for someone late).
func _check_waiting(nodArrival: ArrivalScene, intOn: int) -> void:
	var intPeople := 0
	var intSeen := 0
	for nodOne: Node in nodArrival._nodCast.get_children():
		if nodOne is Walker and nodOne != nodArrival._objGuard:
			intPeople += 1
			if (nodOne as Walker).visible:
				intSeen += 1
	_expect(intPeople == intOn and intSeen >= intOn - 1, "the %d waiting stand on the platform from the start (%d seen), nobody else" % [intOn, intSeen])


func _check_views(nodArrival: ArrivalScene) -> void:
	_expect(_fltShortestView > nodArrival.fltShotLeast - 0.1, "every view was up for %.1f s or more" % _fltShortestView)
	_intViews = 0
	_fltShortestView = INF


func _all_cars_shown(nodTrain: Train) -> bool:
	for objCar: TrainCar in nodTrain.arrCars:
		if not objCar.visible:
			return false
	return true


## Waits (up to two minutes) for the platform camera to take over.
func _wait_for_view(camPlatform: Camera3D) -> void:
	var intStart := Time.get_ticks_msec()
	while not camPlatform.current and Time.get_ticks_msec() - intStart < 120000:
		await physics_frame


func _end(dicSettings: Dictionary) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = dicSettings.seed
	GameSettings.intMountainType = dicSettings.type
	GameSettings.bolArrivalScene = dicSettings.arrival
	GameSettings.bolReturnToDriving = bool(dicSettings["return"])
	print("[arrival_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[arrival_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
