extends SceneTree
## Checks how people look (PassengerLook), with models and a journey file of its own (yours are
## never touched). First by itself: the placeholder alone, several models dealt round, heights
## within the settings, a model that has gone, the same looks for the same seed. Then in the main
## scene: each passenger waiting keeps their model, height and spot as they get on, is the same
## after Continue, and the same person gets off where they were going.
## With --shot=FILE.png it saves a picture of a row of people there (needs a display: xvfb-run).
## godot --headless --path . -s tools/passenger_check.gd [-- --seed=7 --shot=FILE.png]

const ARR_FILLED: Array[String] = ["station/passenger_2", "station/passenger_3", "station/passenger_5"]
const VC3_MAP_OFFSET := Vector3(0.0, 0.5, 0.0) # Given to the first of them, with a half turn.

var _intFailed := 0
var _strTestPath := "" # Of this run's own, so several can go at once.
var _strModels := ""


func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	var intSeed := 7
	var strShot := ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--shot="):
			strShot = strArg.trim_prefix("--shot=")

	_strTestPath = "user://passenger_check_%d.cfg" % OS.get_process_id()
	_strModels = "user://passenger_check_models_%d" % OS.get_process_id()

	# ---- No models of your own: the placeholder for everyone, at different heights.
	_use_models([])
	_expect(PassengerLook.get_models() == ([PassengerLook.STR_PASSENGER] as Array[String]), "no models: only the placeholder")
	var arrPlain := _people(5, 1)
	var nodPlain := PassengerLook.make(arrPlain[0])
	_expect(nodPlain != null and is_equal_approx(nodPlain.scale.y, PassengerLook.height_of(arrPlain[0])), "the placeholder is made at its height (%.2f)" % PassengerLook.height_of(arrPlain[0]))
	nodPlain.free()
	for intI: int in range(1, PassengerLook.INT_SLOTS + 1):
		var strId := "%s_%d" % [PassengerLook.STR_PASSENGER, intI]
		_expect(ModelOverride.get_registered_placeholders().has(strId), "%s is in model_placeholders.cfg" % strId)

	# ---- Several models.
	_use_models(ARR_FILLED)
	_expect(PassengerLook.get_models() == ARR_FILLED, "only the filled slots are used: %s" % ", ".join(PassengerLook.get_models()))
	_expect(PassengerLook.model_of(arrPlain[0]) in ARR_FILLED, "someone saved as the placeholder gets one of the models")
	var arrWho := _people(300, 2)
	_expect(arrWho == _people(300, 2) and arrWho != _people(300, 3), "the same seed gives the same looks, another seed others")
	var bolDealt := true
	var fltLow := INF
	var fltHigh := 0.0
	for intI: int in arrWho.size():
		if intI % 3 == 0:
			bolDealt = bolDealt and arrWho[intI].model != arrWho[intI + 1].model and arrWho[intI].model != arrWho[intI + 2].model and arrWho[intI + 1].model != arrWho[intI + 2].model
		fltLow = minf(fltLow, PassengerLook.height_of(arrWho[intI]))
		fltHigh = maxf(fltHigh, PassengerLook.height_of(arrWho[intI]))
	_expect(bolDealt, "nobody looks alike until every model has been used")
	_expect(fltLow >= 0.9 and fltLow < 0.92 and fltHigh <= 1.1 and fltHigh > 1.08, "heights from %.2f to %.2f" % [fltLow, fltHigh])
	var rngWho := RandomNumberGenerator.new()
	var bolUnlike := true
	for intI: int in 50:
		bolUnlike = bolUnlike and PassengerLook.model_of(PassengerLook.someone(rngWho, arrWho[intI])) != arrWho[intI].model
	_expect(bolUnlike, "whoever meets a passenger is a different model")
	var dicMapped := {"model": ARR_FILLED[0], "pick": 0, "tall": 100, "coat": 0}
	var nodMapped := PassengerLook.make(dicMapped)
	_expect(nodMapped.position.is_equal_approx(VC3_MAP_OFFSET * 1.1), "a model map's offset scales with the height (%s)" % nodMapped.position)
	nodMapped.free()

	await _check_ride(intSeed)
	if strShot != "":
		await _take_shot(strShot)
	_use_models([])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_strModels))
	print("[passenger_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


## The main scene: on at the first station, Continue, and off again further on.
func _check_ride(intSeed: int) -> void:
	GameSettings.setup()
	var dicSettings := {"seed": GameSettings.intWorldSeed, "type": GameSettings.intMountainType, "arrival": GameSettings.bolArrivalScene}
	SaveGame.strPath = _strTestPath
	Career.bolEnabled = false # The whole train.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_strTestPath))
	GameSettings.intWorldSeed = intSeed
	GameSettings.intMountainType = 1
	GameSettings.bolContinue = false
	GameSettings.bolArrivalScene = true
	var nodMain := await _start_main()
	await _wait_for_scene(nodMain)
	var nodArrival: ArrivalScene = nodMain.get_node("Arrival")
	var nodJourney := nodMain.nodJourney
	_expect(nodArrival.is_playing(), "the scene plays at the first station")
	if nodArrival.is_playing():
		var arrOn: Array[Dictionary] = []
		for dicStep: Dictionary in nodJourney.get_steps():
			if str(dicStep.what) == "on":
				arrOn.append(dicStep.item)
		var nodCast := nodArrival._nodCast
		_expect(_all_in_cast(arrOn, nodCast), "the %d getting on have their own models and heights" % arrOn.size())
		var fltFeet := 0.0
		for nodChild: Node in nodCast.get_children():
			var objWalker := nodChild as Walker
			if objWalker != null and objWalker.nodModel.has_meta(PassengerLook.STR_META_OWN):
				var fltAlong := nodArrival._objStation.get_middle()
				fltFeet = maxf(fltFeet, absf(objWalker.position.y - nodArrival._nodStation.platform_point(fltAlong, 3.0).y))
		_expect(fltFeet < 2.0, "and stand on the platform (within %.2f m over its slope)" % fltFeet)
		nodArrival.skip()
		var arrAboard := nodJourney.arrPassengers.duplicate(true)
		_expect(arrAboard.size() == arrOn.size() and arrAboard == arrOn, "aboard with the same looks")
		nodMain.queue_free()
		await process_frame

		# ---- Continue, then the next station someone aboard is going to.
		GameSettings.bolContinue = true
		nodMain = await _start_main()
		nodArrival = nodMain.get_node("Arrival")
		nodJourney = nodMain.nodJourney
		for intI: int in 30:
			await physics_frame
		_expect(nodJourney.arrPassengers == arrAboard, "the same looks after Continue")
		var intTo := int(arrAboard[0].to)
		for dicWho: Dictionary in arrAboard:
			intTo = mini(intTo, int(dicWho.to))
		var arrOff: Array[Dictionary] = []
		for dicWho: Dictionary in arrAboard:
			if int(dicWho.to) == intTo:
				arrOff.append(dicWho)
		var objRoute := nodMain.nodRailway.objRoute
		while objRoute.get_station(intTo) == null or objRoute.get_length() < objRoute.get_station(intTo).fltEnd + 500.0:
			nodMain.nodRailway.plan_step_now()
		if objRoute.get_station(intTo).intBranch < 0:
			nodMain.nodTrain.objDrive.fltDistance = objRoute.get_station(intTo).stop_at(1)
			nodMain.nodTrain.objDrive.fltSpeed = 0.0
			for intI: int in 5:
				await physics_frame # Away from the first station before looking for a new scene.
			await _wait_for_scene(nodMain)
			_expect(nodArrival.is_playing() and _all_in_cast(arrOff, nodArrival._nodCast), "the %d getting off at %s are the same people" % [arrOff.size(), objRoute.get_station(intTo).strName])
		else:
			print("[passenger_check] station %d is in a siding: getting off not checked (try another --seed)" % intTo)
	nodMain.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_strTestPath))
	GameSettings.intWorldSeed = dicSettings.seed
	GameSettings.intMountainType = dicSettings.type
	GameSettings.bolArrivalScene = dicSettings.arrival


func _start_main() -> SnowTrainMain:
	var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
	root.add_child(nodMain)
	for intI: int in 20000:
		if nodMain.nodRailway.bolReady:
			break
		await physics_frame
	return nodMain


func _wait_for_scene(nodMain: SnowTrainMain) -> void:
	var camPlatform: Camera3D = nodMain.get_node("PlatformCamera")
	for intI: int in 8000:
		if camPlatform.current:
			return
		await physics_frame


## Is there a walker of the right model, height and coat for everyone in arrWho?
func _all_in_cast(arrWho: Array[Dictionary], nodCast: Node3D) -> bool:
	var arrCast: Array[Node3D] = []
	for nodChild: Node in nodCast.get_children():
		if nodChild is Walker:
			arrCast.append((nodChild as Walker).nodModel)
	for dicWho: Dictionary in arrWho:
		var nodFound: Node3D = null
		for nodModel: Node3D in arrCast:
			var nodCoat := nodModel.find_child("Coat", true, false) as MeshInstance3D
			if str(nodModel.get_meta("model_override_id", "")) == PassengerLook.model_of(dicWho) \
					and absf(nodModel.scale.y - PassengerLook.height_of(dicWho)) < 0.001 \
					and nodCoat != null and (nodCoat.material_override as StandardMaterial3D).albedo_color == Station.ARR_COATS[int(dicWho.coat)]:
				nodFound = nodModel
				break
		if nodFound == null:
			return false
		arrCast.erase(nodFound)
	return true


func _people(intCount: int, intSeed: int) -> Array[Dictionary]:
	var arrWho: Array[Dictionary] = []
	for intI: int in intCount:
		arrWho.append({"coat": intI % Folk.INT_COATS})
	PassengerLook.give_looks(arrWho, intSeed)
	return arrWho


## Points ModelOverride at a folder of this check's own with models for these ids (nothing is
## written to this machine's ModelOverride settings).
func _use_models(arrIds: Array[String]) -> void:
	var strScenes := _strModels + "/scenes/station"
	DirAccess.make_dir_recursive_absolute(strScenes)
	for strFile: String in DirAccess.get_files_at(strScenes):
		DirAccess.remove_absolute(strScenes.path_join(strFile))
	for intI: int in arrIds.size():
		ResourceSaver.save(_model(intI), "%s/%s.tscn" % [strScenes, arrIds[intI].get_file()])
	ModelOverride.get_folder() # Reads the settings and map first, so they don't come in over these.
	ModelOverride._bolEnabled = true
	ModelOverride._bolUseOtherFolder = true
	ModelOverride._strOtherFolder = _strModels
	var cfgMap := ConfigFile.new()
	if not arrIds.is_empty():
		cfgMap.set_value(arrIds[0], "offset", VC3_MAP_OFFSET)
		cfgMap.set_value(arrIds[0], "rotation", Vector3(0.0, 180.0, 0.0))
	else:
		DirAccess.remove_absolute(strScenes)
		DirAccess.remove_absolute(_strModels + "/scenes")
	ModelOverride._cfgMap = cfgMap
	ModelOverride._forget_models()
	PassengerLook.load_models()


## A made-up person: a coat of a different shape for each, and a head.
func _model(intKind: int) -> PackedScene:
	var nodRoot := Node3D.new()
	nodRoot.name = "Person%d" % intKind
	var mshCoat: PrimitiveMesh = CylinderMesh.new()
	if intKind == 0:
		# Its origin is half a metre up, which the map's offset puts right.
		mshCoat = BoxMesh.new()
		(mshCoat as BoxMesh).size = Vector3(0.45, 1.4, 0.35)
	else:
		(mshCoat as CylinderMesh).height = 1.4
		(mshCoat as CylinderMesh).bottom_radius = 0.32
		(mshCoat as CylinderMesh).top_radius = 0.1 if intKind == 1 else 0.28
	var mshHead := SphereMesh.new()
	mshHead.radius = 0.16
	mshHead.height = 0.32
	for strPart: String in ["Coat", "Head"]:
		var nodPart := MeshInstance3D.new()
		nodPart.name = strPart
		nodPart.mesh = mshCoat if strPart == "Coat" else mshHead
		nodPart.position.y = (0.7 if strPart == "Coat" else 1.54) - (VC3_MAP_OFFSET.y if intKind == 0 else 0.0)
		nodRoot.add_child(nodPart)
		nodPart.owner = nodRoot
	var scnModel := PackedScene.new()
	scnModel.pack(nodRoot)
	nodRoot.free()
	return scnModel


## A row of people: placeholders in front, this check's models behind.
func _take_shot(strFile: String) -> void:
	var nodScene := Node3D.new()
	root.add_child(nodScene)
	var nodSun := DirectionalLight3D.new()
	nodSun.rotation_degrees = Vector3(-40.0, 150.0, 0.0)
	nodScene.add_child(nodSun)
	var camShot := Camera3D.new()
	camShot.position = Vector3(0.0, 2.6, -5.2)
	nodScene.add_child(camShot)
	camShot.look_at(Vector3(0.0, 0.8, 0.0), Vector3.UP)
	camShot.make_current()
	for intRow: int in 2:
		_use_models(ARR_FILLED if intRow == 1 else ([] as Array[String]))
		var arrWho := _people(7, 11 + intRow)
		for intI: int in arrWho.size():
			var nodSpot := Node3D.new()
			nodSpot.position = Vector3(float(intI) * 1.1 - 3.3, 0.0, float(intRow) * 2.2)
			nodSpot.add_child(PassengerLook.make(arrWho[intI]))
			nodScene.add_child(nodSpot)
	for intI: int in 10:
		await process_frame
	root.get_texture().get_image().save_png(strFile)
	print("[passenger_check] shot %s" % strFile)
	nodScene.queue_free()


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[passenger_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
