extends SceneTree
## Plays each of the little scenes (LittleScenes) once, at two stations by turns with a journey file of its
## own (your saved journey is never touched): each has to be picked, get to its end and get everybody
## on and off in time, with nobody walking through anyone. Then the train leaves: whoever stayed waves and
## is taken away once it's far off. Last, the PersonMoves names and what stands in for a missing one.
## With --shots=DIR (needs a display: xvfb-run) it saves pictures of the close views.
## godot --headless --path . --fixed-fps 30 -s tools/little_scenes_check.gd [-- --seed=7 --season=0 --scene=late --shots=DIR]

const STR_TEST_PATH := "user://little_scenes_check.cfg"
const FLT_TOUCH := 0.44

var _intFailed := 0
var _strShots := ""
var _intShots := 0
var _nodMain: SnowTrainMain
var _nodArrival: ArrivalScene


func _init() -> void:
	_run()


func _run() -> void:
	var intSeed := 7
	var intSeason := 0
	var strOnly := ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--season="):
			intSeason = int(strArg.trim_prefix("--season="))
		if strArg.begins_with("--scene="):
			strOnly = strArg.trim_prefix("--scene=")
		if strArg.begins_with("--shots="):
			_strShots = strArg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_strShots)
	_check_names()
	GameSettings.setup()
	var dicSettings := {"seed": GameSettings.intWorldSeed, "type": GameSettings.intMountainType, "arrival": GameSettings.bolArrivalScene, "return": GameSettings.bolReturnToDriving, "season": GameSettings.intLastSeason}
	SaveGame.strPath = STR_TEST_PATH
	Career.bolEnabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = intSeed
	GameSettings.intMountainType = 1
	GameSettings.bolContinue = false
	GameSettings.bolArrivalScene = true
	GameSettings.bolReturnToDriving = true # The scenes end by themselves.
	GameSettings.intLastSeason = posmod(intSeason - 1, Seasons.ARR_NAMES.size()) # (A new journey moves it on by one.)
	_nodMain = load("res://game/main.tscn").instantiate()
	var nodGround: NoiseTerrain = _nodMain.get_node("NoiseTerrain")
	nodGround.view_cells = 1 if _strShots == "" else 3
	nodGround.max_lod = 2 if _strShots == "" else 4
	nodGround.tree_grid = 8 if _strShots == "" else 16
	(_nodMain.get_node("Loading") as LoadingScreen).bolShow = false
	root.add_child(_nodMain)
	_nodArrival = _nodMain.get_node("Arrival")
	await _wait_for_scene()
	_nodArrival.skip()
	root.disable_3d = _strShots != ""
	# Two main-line stations to go between.
	var objRoute := _nodMain.nodRailway.objRoute
	var arrStations: Array[RailStation] = []
	var intI := 1
	while arrStations.size() < 2 and intI < 20:
		while not objRoute.is_finished() and (objRoute.get_station_count() <= intI or objRoute.get_length() < objRoute.get_station(intI).fltEnd + 500.0):
			_nodMain.nodRailway.plan_step_now()
		if objRoute.get_station_count() <= intI:
			break
		if objRoute.get_station(intI).intBranch < 0:
			arrStations.append(objRoute.get_station(intI))
		intI += 1
	_expect(arrStations.size() == 2, "two main-line stations further on")
	if arrStations.size() == 2:
		var intAt := 0
		for strOne: String in LittleScenes.DIC_WEIGHTS:
			if strOnly == "" or strOne == strOnly:
				await _play(strOne, arrStations[intAt])
				intAt = 1 - intAt
		if strOnly == "":
			await _check_variety(arrStations, intAt)
	LittleScenes.arrOnly.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = dicSettings.seed
	GameSettings.intMountainType = dicSettings.type
	GameSettings.bolArrivalScene = dicSettings.arrival
	GameSettings.bolReturnToDriving = bool(dicSettings["return"])
	GameSettings.intLastSeason = dicSettings.season
	print("[little_scenes_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


## Names out of an exporter, and a model with only a walk.
func _check_names() -> void:
	_expect(PersonMoves.plain_name("Armature|Walk") == "walk" and PersonMoves.plain_name("lib/Pick Up") == "pick_up" and PersonMoves.plain_name("carry-walk-loop") == "carry_walk", "animation names are found however they're written")
	var nodModel := Node3D.new()
	var aplOwn := AnimationPlayer.new()
	var libOwn := AnimationLibrary.new()
	libOwn.add_animation("Rig|Walk", Animation.new())
	aplOwn.add_animation_library("", libOwn)
	nodModel.add_child(aplOwn)
	root.add_child(nodModel)
	var objMoves := PersonMoves.new(nodModel)
	objMoves.play("run")
	_expect(aplOwn.current_animation == "Rig|Walk" and aplOwn.get_playing_speed() > 1.5, "a model with only a walk uses it to run, faster")
	_expect(aplOwn.get_animation("Rig|Walk").loop_mode == Animation.LOOP_LINEAR, "and it is looped")
	objMoves.play("sit")
	_expect(not aplOwn.is_playing(), "and it stands still for the rest")
	nodModel.free()


func _stop_at(objStation: RailStation, intOff: int, intOn: int, intParcels: int) -> void:
	var nodJourney := _nodMain.nodJourney
	var rngWho := RandomNumberGenerator.new()
	rngWho.seed = objStation.intIndex
	nodJourney.arrPassengers.clear()
	nodJourney.arrParcels.clear()
	for intP: int in intOff:
		nodJourney.arrPassengers.append(_someone(rngWho, 0, objStation.intIndex, intP % 2 == 0))
	for intP: int in intParcels:
		nodJourney.arrParcels.append(Journey._parcel(rngWho, 0, objStation.intIndex))
	var dicWaiting := nodJourney.waiting_at(objStation.intIndex)
	(dicWaiting.passengers as Array).clear()
	(dicWaiting.parcels as Array).clear()
	for intP: int in intOn:
		(dicWaiting.passengers as Array).append(_someone(rngWho, objStation.intIndex, objStation.intIndex + 1, false))
	PassengerLook.give_looks(nodJourney.arrPassengers, 1)
	PassengerLook.give_looks(dicWaiting.passengers, 2)
	_nodMain.nodTrain.objDrive.fltDistance = objStation.stop_at(1)
	_nodMain.nodTrain.objDrive.fltSpeed = 0.0
	await _wait_for_scene()


static func _someone(rngWho: RandomNumberGenerator, intFrom: int, intTo: int, bolMet: bool) -> Dictionary:
	return {"from": intFrom, "to": intTo, "name": Folk.first_name(rngWho), "coat": rngWho.randi() % Folk.INT_COATS, "why": Folk.reason(rngWho), "met": bolMet}


func _play(strOne: String, objStation: RailStation) -> void:
	LittleScenes.arrOnly = [strOne]
	LittleScenes.arrLately.clear()
	await _stop_at(objStation, 4, 4, 2)
	var objLittle := _nodArrival._objLittle
	if objLittle != null and objLittle.arrPicked.is_empty():
		print("[little_scenes_check] no room for \"%s\" at %s" % [strOne, objStation.strName])
		_nodArrival.skip()
		return
	_expect(objLittle != null and objLittle.arrPicked == ([strOne] as Array[String]), "\"%s\" is on at %s" % [strOne, objStation.strName])
	if objLittle == null:
		return
	var objCrowd := _nodArrival._objCrowd
	var objCameras := _nodArrival._objCameras
	var nodStation := _nodArrival._nodStation
	var fltScene := 0.0
	var fltNearest := INF
	var strNearest := ""
	var arrShot: Array[String] = []
	while _nodArrival.is_playing() and fltScene < 200.0:
		await process_frame
		fltScene += _nodArrival.get_process_delta_time()
		var arrAll := objCrowd.get_walkers()
		for intA: int in arrAll.size():
			for intB: int in intA:
				var objA := arrAll[intA]
				var objB := arrAll[intB]
				if not objA.visible or not objB.visible or objA.bolStraight or objB.bolStraight or objA.scale.x < 0.99 or objB.scale.x < 0.99:
					continue
				var fltApart := objA.vc2Place.distance_to(objB.vc2Place)
				if fltApart < fltNearest:
					fltNearest = fltApart
					strNearest = "%s %s and %s %s at %.1f s" % [objA.nodModel.name, objA.vc2Place, objB.nodModel.name, objB.vc2Place, _nodArrival._fltClock]
		if _strShots != "" and objCameras.strShot not in ArrivalCameras.ARR_PLACES and not arrShot.has(objCameras.strShot) and objCameras._fltUp > 1.3:
			arrShot.append(objCameras.strShot)
			await _shoot("%s_%s" % [strOne.replace(" ", "_"), objCameras.strShot.replace(" ", "_").replace("'", "")])
	_expect(not _nodArrival.is_playing() and fltScene * _nodArrival.fltPace < _nodArrival.fltLongest, "it all ended in time (%.0f s)" % fltScene)
	_expect(objLittle.arrDone.has(strOne), "\"%s\" got to its end; views: %s" % [strOne, ", ".join(objCameras.arrShown)])
	_expect(fltNearest > FLT_TOUCH, "nobody walked through anyone (%.2f m: %s)" % [fltNearest, strNearest])
	_expect(objCrowd.intGaveUp == 0, "nobody got stuck (%d)" % objCrowd.intGaveUp)
	# The train pulls out.
	var arrStaying := objLittle.get_staying()
	_expect(not arrStaying.is_empty(), "%d stayed to see the train off" % arrStaying.size())
	_nodMain.nodTrain.objDrive.fltSpeed = 6.0
	var intWaved := 0
	for intI: int in 60:
		await process_frame
		_nodMain.nodTrain.objDrive.fltSpeed = 6.0
	for objWho: Walker in objLittle.get_staying():
		if objWho._objMoves._strNow == "wave":
			intWaved += 1
	_expect(intWaved > 0 and _nodMain.nodTrain.get_speed() > 1.0, "%d of them wave as it pulls out" % intWaved)
	if _strShots != "":
		var camFrom := Camera3D.new()
		nodStation.add_child(camFrom)
		var vc2Who := arrStaying[0].vc2Place
		camFrom.global_position = nodStation.to_global(objCrowd.to_point(vc2Who + Vector2(-4.5, 1.2), 1.8))
		camFrom.look_at(nodStation.to_global(objCrowd.to_point(vc2Who + Vector2(6.0, -1.5), 1.0)), Vector3.UP)
		camFrom.make_current()
		await _shoot("%s_leaving" % strOne.replace(" ", "_"))
		camFrom.free()
		_nodMain.nodChaseCamera.make_current()


## Left to itself: several at a stop, never the same as at the one before.
func _check_variety(arrStations: Array[RailStation], intFrom: int) -> void:
	LittleScenes.arrOnly.clear()
	LittleScenes.arrLately.clear()
	var arrBefore: Array[String] = []
	var dicSeen := {}
	Regulars.bolEnabled = false # (Skipped this early they never get anywhere, and leave less to pick from.)
	for intStop: int in 6:
		await _stop_at(arrStations[(intFrom + intStop) % 2], 4, 4, 1)
		var arrNow: Array[String] = _nodArrival._objLittle.arrPicked.duplicate()
		var bolNew := not arrNow.is_empty()
		for strOne: String in arrNow:
			dicSeen[strOne] = true
			bolNew = bolNew and strOne not in arrBefore
		_expect(bolNew, "stop %d: %s" % [intStop + 1, ", ".join(arrNow)])
		arrBefore = arrNow
		# Going on early, in the middle of it all.
		for intI: int in 90 * intStop:
			if _nodArrival.is_playing():
				await process_frame
		_nodArrival.skip()
		for intI: int in 30:
			await process_frame
	_expect(dicSeen.size() >= 6, "%d different ones in 6 stops" % dicSeen.size())
	Regulars.bolEnabled = true
	_nodMain.nodTrain.objDrive.fltDistance += 600.0
	for intI: int in 5:
		await process_frame
	_expect(_nodArrival._nodStayed == null, "whoever stayed is gone once the train is far away")


func _wait_for_scene() -> void:
	var intStart := Time.get_ticks_msec()
	while not (_nodArrival.is_playing() and _nodArrival.camPlatform.current) and Time.get_ticks_msec() - intStart < 120000:
		await physics_frame


func _shoot(strName: String) -> void:
	root.disable_3d = false # (Drawn in software here: only what's looked at.)
	for intI: int in 2:
		await process_frame
	_intShots += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [_strShots, _intShots, strName])
	root.disable_3d = true


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[little_scenes_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
