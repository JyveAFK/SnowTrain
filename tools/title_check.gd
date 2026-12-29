extends SceneTree
## Checks the title screen and the choices headless: the title view builds for each type of
## mountains (line, ground, trees, train placed), the time of day reaches the sun, and the
## main scene hands the seed and type of mountains to the world and the route planner. The About
## card opens and closes, with the credits and Godot's notices on it.
## Leaves the saved settings file as it found it. Exits 1 on a failure.
## godot --headless --path . -s tools/title_check.gd

var _intFailed := 0


func _init() -> void:
	SaveGame.bolEnabled = false # Never touch your saved journey.
	Career.bolEnabled = false # The whole train.
	_run()


func _run() -> void:
	GameSettings.setup()
	var dicSaved := {"seed": GameSettings.intWorldSeed, "type": GameSettings.intMountainType, "time": GameSettings.intTimeOfDay}

	var nodTitle: TitleScene = load("res://game/title.tscn").instantiate()
	root.add_child(nodTitle)
	for intType: int in GameSettings.ARR_MOUNTAINS.size():
		GameSettings.intMountainType = intType
		GameSettings.intWorldSeed = 11 + intType
		var intTitleFrames := 0
		while intTitleFrames < 2000 and not (nodTitle._intBuiltType == intType and nodTitle._intTask < 0 and nodTitle._objRoute != null and nodTitle._resWorld.seed == 11 + intType):
			await process_frame
			intTitleFrames += 1
		_expect(nodTitle._resWorld != null and nodTitle._resWorld.seed == 11 + intType, "title view built for %s" % GameSettings.ARR_MOUNTAIN_NAMES[intType])
		_expect(nodTitle.nodCars.visible, "train placed")
		_expect(nodTitle._arrTreeNodes.all(func(mmiKind: MultiMeshInstance3D) -> bool: return mmiKind.multimesh != null and mmiKind.multimesh.instance_count > 0), "trees scattered, tall and small")
		var fltRail := nodTitle._objRoute.sample_point(nodTitle._fltFront).y
		var fltLoco := nodTitle._arrCars[0].global_position.y
		_expect(absf(fltLoco - (fltRail + TrackMesh.FLT_RAIL_TOP)) < 0.5, "loco on the rails (%.1f m, rails %.1f m)" % [fltLoco, fltRail])
		print("[title_check] %s: mountains up to %.0f m above the floor, line starts %.0f m up" % [
			GameSettings.ARR_MOUNTAIN_NAMES[intType].get_slice(":", 0), nodTitle._resWorld.fltMountainHeight, fltRail])
	GameSettings.intTimeOfDay = 2
	await create_timer(2.0).timeout
	_expect(nodTitle.nodSun.light_color.is_equal_approx(GameSettings.ARR_TIMES[2].colour), "golden hour sun after the ease")
	await _check_about(nodTitle.find_child("TitleMenu", true, false) as TitleMenu)
	nodTitle.queue_free()
	await process_frame

	# The main scene takes the choices.
	GameSettings.intWorldSeed = 42
	GameSettings.intMountainType = 3
	GameSettings.intTimeOfDay = 0
	var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
	root.add_child(nodMain)
	var resWorld := nodMain.nodTerrain.settings as SnowMountainSettings
	_expect(resWorld.seed == 42, "world seed from the title screen")
	_expect(is_equal_approx(resWorld.fltValleySideWidth, float(GameSettings.ARR_MOUNTAINS[3].fltValleySideWidth)), "deep gorges shape")
	_expect(resWorld != load("res://game/mountains.tres"), "mountains.tres itself left alone")
	_expect(nodMain.nodRailway.intSeed == 42, "route planner seed")
	_expect(is_equal_approx(nodMain.nodRailway.fltValleyCost, GameSettings.planner_valley_cost(3)), "route planner valley preference")
	_expect(nodMain.nodSun.light_color.is_equal_approx(GameSettings.ARR_TIMES[0].colour), "morning sun")
	var intFrames := 0
	while not nodMain.nodRailway.bolReady and intFrames < 3000:
		await physics_frame
		intFrames += 1
	_expect(nodMain.nodRailway.bolReady and nodMain.nodRailway.objRoute.intSeed == 42, "line planned with the chosen seed")
	nodMain.queue_free()
	await process_frame

	GameSettings.intWorldSeed = dicSaved.seed
	GameSettings.intMountainType = dicSaved.type
	GameSettings.intTimeOfDay = dicSaved.time
	print("[title_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


## The About card: the credits file without its notes, then everything the engine lists.
func _check_about(nodMenu: TitleMenu) -> void:
	nodMenu._show_about()
	await process_frame
	var strShown := nodMenu._objAbout.get_shown_text()
	_expect(nodMenu._objAbout.visible and not nodMenu._pnlMenu.visible, "About card in place of the menu")
	var arrLines := FileAccess.get_file_as_string(AboutMenu.STR_CREDITS_PATH).split("\n", false)
	_expect(not arrLines.is_empty(), "credits.txt read")
	for strLine: String in arrLines:
		if strLine.begins_with("#"):
			_expect(not strShown.contains(strLine), "note not shown: %s" % strLine)
		else:
			_expect(strShown.contains(strLine.trim_prefix("[").trim_suffix("]").strip_edges()), "credit shown: %s" % strLine)
	_expect(strShown.contains(Engine.get_license_text().strip_edges()), "Godot's licence shown")
	_expect(Engine.get_copyright_info().all(func(dicPart: Dictionary) -> bool: return strShown.contains(str(dicPart.name))), "every library in Godot shown")
	var dicLicences := Engine.get_license_info()
	_expect(dicLicences.keys().all(func(strName: String) -> bool: return strShown.contains(str(dicLicences[strName]).strip_edges())), "every licence written out")
	var evtEsc := InputEventKey.new()
	evtEsc.keycode = KEY_ESCAPE
	evtEsc.pressed = true
	root.push_input(evtEsc)
	await process_frame
	_expect(nodMenu._pnlMenu.visible and not nodMenu._objAbout.visible, "Esc goes back to the menu")


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[title_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
