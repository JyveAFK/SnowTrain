extends SceneTree
## Checks the arrival scene in the main scene, with a journey file of its own (your saved
## journey is never touched): a new journey calls at the first station and the scene plays
## (the platform camera takes over, the HUD hides, the train is held, people come and go,
## the steps are taken as they happen), the guard whistles and it ends by itself (the camera
## you had comes back, all aboard, saved); at the next main-line station skipping it takes
## every step at once. With --shots=DIR it saves shots of the scene there (needs a display:
## xvfb-run; --quick builds less ground detail).
## godot --headless --path . -s tools/arrival_check.gd [-- --seed=7 --shots=DIR --quick]

const STR_TEST_PATH := "user://arrival_check.cfg"

var _intFailed := 0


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
		if strArg == "--quick":
			bolQuick = true
	GameSettings.setup()
	var dicSettings := {"seed": GameSettings.intWorldSeed, "type": GameSettings.intMountainType, "arrival": GameSettings.bolArrivalScene}
	SaveGame.strPath = STR_TEST_PATH
	Career.bolEnabled = false # The whole train.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = intSeed
	GameSettings.intMountainType = 1
	GameSettings.bolContinue = false
	GameSettings.bolArrivalScene = true
	if strShots != "":
		DirAccess.make_dir_recursive_absolute(strShots)

	var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
	if bolQuick:
		var nodTerrain: NoiseTerrain = nodMain.get_node("NoiseTerrain")
		nodTerrain.view_cells = 3
		nodTerrain.max_lod = 4
		nodTerrain.tree_grid = 16
	root.add_child(nodMain)
	var nodArrival: ArrivalScene = nodMain.get_node("Arrival")
	var camPlatform: Camera3D = nodMain.get_node("PlatformCamera")
	var nodHud: CanvasLayer = nodMain.get_node("HUD")
	var nodTrain := nodMain.nodTrain
	var nodJourney := nodMain.nodJourney
	var intFrames := 0
	while not camPlatform.current and intFrames < 8000:
		await physics_frame
		intFrames += 1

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
	_expect(nodCast != null and nodCast.get_child_count() >= 2, "the cast is on the platform (%d)" % (nodCast.get_child_count() if nodCast != null else 0))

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
	var arrShotAt: Array[float] = []
	if strShots != "":
		arrShotAt = [3.0, 7.5, 12.0]
	var fltScene := 0.0
	intFrames = 0
	var fltMaxSpeed := 0.0
	while nodArrival.is_playing() and intFrames < 6000:
		await process_frame
		intFrames += 1
		fltScene += nodArrival.get_process_delta_time()
		fltMaxSpeed = maxf(fltMaxSpeed, nodTrain.get_speed())
		if not arrShotAt.is_empty() and fltScene >= arrShotAt[0]:
			arrShotAt.pop_front()
			var imgShot := root.get_texture().get_image()
			var strPath := "%s/arrival_%d.png" % [strShots, 3 - arrShotAt.size()]
			imgShot.save_png(strPath)
			print("[arrival_check] shot %s" % strPath)
	print("[arrival_check] the scene took %.1f s of game time (%.1f s here)" % [fltScene, Time.get_ticks_msec() / 1000.0 - fltStart])
	_expect(not nodArrival.is_playing(), "the scene ended by itself")
	_expect(fltMaxSpeed < 0.01, "the train stayed still")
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
	for intI: int in range(1, objRoute.get_station_count()):
		if objRoute.get_station(intI).intBranch < 0:
			objNext = objRoute.get_station(intI)
			break
	_expect(objNext != null, "a main-line station further on")
	if objNext != null:
		while objRoute.get_length() < objNext.fltEnd + 500.0:
			nodMain.nodRailway.plan_step_now()
		nodTrain.objDrive.fltDistance = objNext.stop_at(1)
		nodTrain.objDrive.fltSpeed = 0.0
		intFrames = 0
		while not camPlatform.current and intFrames < 4000:
			await physics_frame
			intFrames += 1
		_expect(nodArrival.is_playing(), "the scene plays at %s" % objNext.strName)
		await physics_frame
		nodArrival.skip()
		_expect(not nodArrival.is_playing() and nodJourney.enmPhase == Journey.Phase.READY and nodJourney.get_steps().is_empty(), "skipping takes every step at once")
		_expect(nodMain.nodChaseCamera.current and not nodTrain.bolHeld, "skipping gives the camera and train back")
	_end(dicSettings)


func _end(dicSettings: Dictionary) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = dicSettings.seed
	GameSettings.intMountainType = dicSettings.type
	GameSettings.bolArrivalScene = dicSettings.arrival
	print("[arrival_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[arrival_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
