extends SceneTree
## Checks the special days' conductors (SpecialGuards): who comes on which date over many years, that everyone has
## a model with nothing missing, and in the main scene (with a journey file of its own) that each stands at the
## station in place of the guard, whistles with their own words, and takes the fireworks or hearts with them.
## With --shots=DIR it saves a picture of each at the station (needs a display: xvfb-run), at --hour=N;
## --only=NAME for just one of them.
## godot --headless --path . --fixed-fps 30 -s tools/special_guards_check.gd [-- --shots=DIR --hour=14 --only=santa]

const STR_TEST_PATH := "user://special_guards_check.cfg"
## Easter Sundays (month, day) from published tables.
const DIC_EASTERS: Dictionary = {1961: [4, 2], 2000: [4, 23], 2008: [3, 23], 2024: [3, 31], 2025: [4, 20], 2026: [4, 5], 2027: [3, 28],
		2028: [4, 16], 2029: [4, 1], 2030: [4, 21], 2038: [4, 25], 2049: [4, 18], 2076: [4, 19]}
const DIC_THANKSGIVINGS: Dictionary = {2024: 28, 2025: 27, 2026: 26, 2027: 25, 2028: 23, 2029: 22, 2030: 28}

var _intFailed := 0


func _init() -> void:
	_run()


func _run() -> void:
	var strShots := ""
	var fltHour := 14.0
	var strOnly := ""
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--shots="):
			strShots = strArg.trim_prefix("--shots=")
		if strArg.begins_with("--hour="):
			fltHour = float(strArg.trim_prefix("--hour="))
		if strArg.begins_with("--only="):
			strOnly = strArg.trim_prefix("--only=")
	_check_dates()
	_check_options()
	await _check_station(strShots, fltHour, strOnly)
	print("[special_guards_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _check_dates() -> void:
	var arrDays: Array[Array] = [[2026, 11, 30, ""], [2026, 12, 1, "santa"], [2026, 12, 30, "santa"], [2026, 12, 31, "new_year"], [2027, 1, 1, "new_year"], [2027, 1, 2, "santa"],
		[2027, 1, 6, "santa"], [2027, 1, 7, ""], [2027, 2, 13, ""], [2027, 2, 14, "cupid"], [2027, 2, 15, ""], [2027, 3, 17, "leprechaun"], [2027, 3, 18, ""],
		[2027, 3, 25, ""], [2027, 3, 26, "rabbit"], [2027, 3, 29, "rabbit"], [2027, 3, 30, ""], [2027, 4, 1, "april_fool"], [2029, 3, 31, "rabbit"], [2029, 4, 1, "april_fool"], [2029, 4, 2, "rabbit"],
		[2027, 9, 18, ""], [2027, 9, 19, "pirate"], [2027, 10, 23, ""], [2027, 10, 24, "ghost"], [2027, 10, 31, "ghost"], [2027, 11, 1, ""], [2027, 11, 24, ""], [2027, 11, 25, "turkey"], [2027, 11, 26, ""]]
	for arrDay: Array in arrDays:
		var strWho := SpecialGuards.for_date(arrDay[0], arrDay[1], arrDay[2])
		_expect(strWho == str(arrDay[3]), "%d-%02d-%02d: %s" % [arrDay[0], arrDay[1], arrDay[2], strWho if strWho != "" else "the usual guard"])
	for intYear: int in DIC_EASTERS:
		var dicDay := Time.get_date_dict_from_unix_time(SpecialGuards.easter(intYear) * 86400)
		_expect(int(dicDay.month) == int(DIC_EASTERS[intYear][0]) and int(dicDay.day) == int(DIC_EASTERS[intYear][1]), "Easter %d is on %d-%02d" % [intYear, dicDay.month, dicDay.day])
	for intYear: int in DIC_THANKSGIVINGS:
		_expect(SpecialGuards.thanksgiving(intYear) == int(DIC_THANKSGIVINGS[intYear]), "Thanksgiving %d is on %d November" % [intYear, SpecialGuards.thanksgiving(intYear)])


func _check_options() -> void:
	var arrNames := SpecialGuards.option_names()
	_expect(arrNames.size() == SpecialGuards.DIC_GUARDS.size() + 2, "everyone is in the options: %s" % ", ".join(arrNames))
	var bolSame := true
	for intI: int in range(arrNames.size() - 1, -1, -1):
		SpecialGuards.pick_option(intI)
		bolSame = bolSame and SpecialGuards.get_option() == intI
		if intI >= 2:
			bolSame = bolSame and str(SpecialGuards.about(SpecialGuards.today()).name) == arrNames[intI]
		elif intI == 1:
			bolSame = bolSame and SpecialGuards.today() == ""
	_expect(bolSame and SpecialGuards.strTry == "", "each option brings the one it names, the first goes by the date")


func _check_station(strShots: String, fltHour: float, strOnly: String) -> void:
	GameSettings.setup()
	var dicWas := {"seed": GameSettings.intWorldSeed, "type": GameSettings.intMountainType, "arrival": GameSettings.bolArrivalScene, "return": GameSettings.bolReturnToDriving}
	SaveGame.strPath = STR_TEST_PATH
	Career.bolEnabled = false # The whole train.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = 7
	GameSettings.intMountainType = 1
	GameSettings.bolContinue = false
	GameSettings.bolArrivalScene = true
	GameSettings.bolReturnToDriving = false
	var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
	var nodTerrain: NoiseTerrain = nodMain.get_node("NoiseTerrain")
	nodTerrain.view_cells = 1 if strShots == "" else 3
	nodTerrain.max_lod = 2 if strShots == "" else 4
	nodTerrain.tree_grid = 8 if strShots == "" else 16
	(nodMain.get_node("Loading") as LoadingScreen).bolShow = false
	root.add_child(nodMain)
	var nodArrival: ArrivalScene = nodMain.get_node("Arrival")
	var intStart := Time.get_ticks_msec()
	while not nodArrival.camPlatform.current and Time.get_ticks_msec() - intStart < 120000:
		await physics_frame
	_expect(nodArrival._bolPlaying, "the scene plays at the first station")
	if not nodArrival._bolPlaying:
		return
	if strShots != "":
		RenderingServer.render_loop_enabled = false # Drawn in software here: only what's looked at. (Needs --fixed-fps, and no GPU particles.)
		DirAccess.make_dir_recursive_absolute(strShots)
		nodMain.set_process(false) # (It would move the time of day.)
		GameSettings.apply_time(GameSettings.time_at_hour(fltHour), nodMain.get_node("Sun") as DirectionalLight3D, (nodMain.get_node("WorldEnvironment") as WorldEnvironment).environment)
		var intFrom := Time.get_ticks_msec()
		while Time.get_ticks_msec() - intFrom < 20000: # The ground round the station.
			await process_frame
		RenderingServer.render_loop_enabled = true
		for intI: int in 12: # (The sky's light comes in over a few drawn frames.)
			await process_frame
		RenderingServer.render_loop_enabled = false
	var objStation := nodArrival._objStation
	var nodStation := nodArrival._nodStation
	for strWho: String in SpecialGuards.DIC_GUARDS.keys() + [SpecialGuards.STR_USUAL]:
		if strOnly != "" and strWho != strOnly:
			continue
		SpecialGuards.strTry = strWho
		var dicWho := SpecialGuards.about(SpecialGuards.today())
		nodArrival.skip()
		# The same call again, stopped at its first view.
		nodArrival.set_process(false)
		nodArrival._start(objStation, nodStation)
		var objGuard := nodArrival._objGuard
		_expect(objGuard.nodModel.get_child_count() > 0 and nodArrival._objCameras.strShot == "the guard", "%s: %s stands there, %.2f m tall" % [strWho, objGuard.nodModel.name, _height_of(objGuard)])
		_expect(absf(_height_of(objGuard) - objGuard.fltTall) < 0.15, "%s: as tall as the table says (%.2f m)" % [strWho, objGuard.fltTall])
		for intI: int in 20:
			await process_frame
		if strShots != "":
			nodArrival._pnlStation.visible = false
		nodArrival._blow_whistle()
		for intI: int in 24:
			await process_frame
		var arrLabels := objGuard.find_children("*", "Label3D", true, false)
		_expect(arrLabels.any(func(nodLabel: Node) -> bool: return (nodLabel as Label3D).text == str(dicWho.says)), "%s says \"%s\"" % [strWho, dicWho.says])
		if strShots != "":
			await _shoot("%s/%s.png" % [strShots, strWho])
			if dicWho.has("extra"): # The next view too, where there's more sky and more people.
				nodArrival._objCameras.show_place("platform")
				nodArrival._blow_whistle()
				for intI: int in 45:
					await process_frame
				await _shoot("%s/%s_platform.png" % [strShots, strWho])
		var nodExtras := nodArrival._nodExtras
		_expect((nodExtras != null) == dicWho.has("extra"), "%s: %s" % [strWho, dicWho.get("extra", "nothing else")])
		if nodExtras != null:
			_expect(nodExtras.get_child_count() > 0, "%s: %d of them in the air" % [strWho, nodExtras.get_child_count()])
		nodArrival.set_process(true)
	nodArrival.skip()
	SpecialGuards.strTry = ""
	# Gone with the guard once the train is away.
	nodArrival._nodExtras = GuardExtras.new()
	nodArrival._nodExtras.setup("fireworks", null)
	nodStation.add_child(nodArrival._nodExtras)
	var nodLast := nodArrival._nodExtras
	nodArrival._nodStayed.position += Vector3(ArrivalScene.FLT_FAR * 2.0, 0.0, 0.0)
	for intI: int in 3:
		await process_frame
	_expect(not is_instance_valid(nodLast), "the fireworks stop once the train is well away")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = dicWas.seed
	GameSettings.intMountainType = dicWas.type
	GameSettings.bolArrivalScene = dicWas.arrival
	GameSettings.bolReturnToDriving = bool(dicWas["return"])


## From the ground to the top of the model, at rest.
func _height_of(objWho: Walker) -> float:
	var fltTop := 0.0
	for nodMesh: Node in objWho.nodModel.find_children("*", "MeshInstance3D", true, false):
		var nodOne := nodMesh as MeshInstance3D
		var aabbOne := objWho.global_transform.affine_inverse() * nodOne.global_transform * nodOne.get_aabb()
		fltTop = maxf(fltTop, aabbOne.end.y)
	return fltTop


func _shoot(strPath: String) -> void:
	RenderingServer.render_loop_enabled = true
	for intI: int in 3:
		await process_frame
	root.get_texture().get_image().save_png(strPath)
	print("[special_guards_check] shot %s" % strPath)
	RenderingServer.render_loop_enabled = false


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[special_guards_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
