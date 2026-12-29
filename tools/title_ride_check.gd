extends SceneTree
## Checks the title screen over a saved ride, and the two saves: a career and a free ride are kept
## apart (and an old free ride is moved to its own file), the ride stands still behind the menu
## while it loads, Continue lets go of it without loading again, and the way to the other journey,
## the New journey card and back. Uses saves of its own and puts the settings file back.
## Exits 1 on a failure.
## godot --headless --path . -s tools/title_ride_check.gd [-- --part=saves|ride|ways]
## Pictures instead (needs a display): -- --shots=DIR [--seed=3 --mountains=1 --station=1 --hour=12 --free]

const STR_JOURNEY := "user://title_ride_check%s.cfg"
const STR_CAREER := "user://title_ride_check%s_career.cfg"

var _intFailed := 0
var _strPart := ""
var _strShots := ""


func _init() -> void:
	_run()


func _run() -> void:
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--part="):
			_strPart = strArg.trim_prefix("--part=")
		if strArg.begins_with("--shots="):
			_strShots = strArg.trim_prefix("--shots=")
			_strPart = "shots"
	GameSettings.setup()
	var strSettings := FileAccess.get_file_as_string(GameSettings.STR_PATH) if FileAccess.file_exists(GameSettings.STR_PATH) else ""
	SaveGame.strPath = STR_JOURNEY % _strPart
	Career.strPath = STR_CAREER % _strPart
	Career._strLoaded = ""
	_forget()
	Career.setup()
	await process_frame
	if _strPart == "" or _strPart == "saves":
		_check_saves()
	if _strPart == "" or _strPart == "ride":
		await _check_ride()
	if _strPart == "" or _strPart == "ways":
		await _check_ways()
	if _strPart == "shots":
		await _take_shots()
	_forget()
	if strSettings != "":
		var filSettings := FileAccess.open(GameSettings.STR_PATH, FileAccess.WRITE)
		filSettings.store_string(strSettings)
	print("[title_ride_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _forget() -> void:
	SaveGame.clear(false)
	SaveGame.clear(true)
	if FileAccess.file_exists(Career.strPath):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Career.strPath))


## A journey at the second station (seed 3, Alpine).
func _journey(bolFree: bool) -> Dictionary:
	return {"seed": 3, "mountains": 1, "season": 0, "station": 1, "direction": 1, "shape": 0, "distance": 4000.0,
		"passengers": [], "parcels": [{"from": 0, "to": 2, "kind": "parcel"}], "delivered_passengers": 0, "delivered_parcels": 2,
		"points": 0.0 if bolFree else 20.0, "career": {} if bolFree else {"journey": 1, "levels": {}}}


func _check_saves() -> void:
	SaveGame.write(_journey(false), false)
	SaveGame.write(_journey(true).merged({"station": 5}, true), true)
	_expect(int(SaveGame.read(false).station) == 1 and int(SaveGame.read(true).station) == 5, "the career and the free ride are kept apart")
	SaveGame.clear(false)
	_expect(SaveGame.read(false).is_empty() and int(SaveGame.read(true).station) == 5, "the career's journey over: the free ride stays")
	SaveGame.clear(true)
	GameSettings.bolFreeRide = false
	SaveGame.write(_journey(false), false)
	SaveGame.part_free_ride()
	_expect(SaveGame.exists(false) and not SaveGame.exists(true) and not GameSettings.bolFreeRide, "a career's journey stays where it is")
	SaveGame.write(_journey(true).merged({"station": 7}, true), false)
	SaveGame.part_free_ride()
	_expect(not SaveGame.exists(false) and int(SaveGame.read(true).get("station", -1)) == 7 and GameSettings.bolFreeRide, "an old free ride gets its own file, and is the one in hand")
	SaveGame.clear(true)


## Over the ride: held and out of reach until Continue.
func _check_ride() -> void:
	SaveGame.write(_journey(false), false)
	GameSettings.bolFreeRide = false
	TitleStart.go(self)
	var nodMain := await _until_ride()
	var nodMenu := nodMain.find_child("TitleMenu", true, false) as TitleMenu
	_expect(nodMenu != null and nodMenu._btnMain.text == "Continue" and nodMenu._btnMain.has_focus(), "the title menu is up, on Continue")
	_expect(not nodMenu._btnOther.visible, "no other journey to go on with")
	_expect(not nodMain._hud_layer().visible, "no HUD behind it")
	_expect(not nodMenu._lblStage.text.begins_with("Ready"), "it says what is being built: %s" % nodMenu._lblStage.text)
	await _until(func() -> bool: return nodMain._bolLoaded, 90.0)
	_expect(nodMain._bolLoaded and nodMain.nodTitleCamera.current, "built, and the view is on the train")
	var fltAt := nodMain.nodTrain.get_distance()
	_key(KEY_W, true)
	for intI: int in 90:
		await physics_frame
	_expect(is_equal_approx(nodMain.nodTrain.get_distance(), fltAt), "W does nothing behind the menu")
	_key(KEY_W, false)
	_tap(KEY_C)
	_tap(KEY_ESCAPE)
	await process_frame
	_expect(nodMain.nodTitleCamera.current and not paused, "nor do C and Esc")
	_expect(nodMenu._lblStage.text.begins_with("Ready"), "it says it is ready")
	var intBefore := Time.get_ticks_msec()
	nodMenu._btnMain.pressed.emit()
	await process_frame
	await process_frame
	_expect(current_scene == nodMain and nodMain.nodChaseCamera.current and nodMain._hud_layer().visible and not nodMain.nodTrain.bolHeld,
		"Continue: driving at once, in the same scene (%d ms)" % (Time.get_ticks_msec() - intBefore))
	_key(KEY_W, true)
	for intI: int in 240:
		await physics_frame
	_key(KEY_W, false)
	_expect(nodMain.nodTrain.get_distance() > fltAt + 0.5, "and W sets off")
	_tap(KEY_ESCAPE)
	await process_frame
	var nodPause := nodMain.find_children("*", "TitleMenu", true, false).filter(func(nodOne: Node) -> bool: return (nodOne as TitleMenu).bolInRide)
	_expect(paused and nodPause.size() == 1 and (nodPause[0] as TitleMenu).find_children("*", "SpinBox", true, false).is_empty(), "the pause menu has no seed on it")
	_tap(KEY_ESCAPE)
	await process_frame
	await process_frame
	_expect(not paused, "Esc carries on")
	# Continue before it is built: the loading screen says the rest.
	TitleStart.go(self)
	nodMain = await _until_ride()
	nodMenu = nodMain.find_child("TitleMenu", true, false) as TitleMenu
	nodMenu._btnMain.pressed.emit()
	await process_frame
	_expect(not nodMain._bolLoaded and is_instance_valid(nodMain.nodLoading) and nodMain.nodLoading._lblStage.visible, "Continue at once: the loading screen stays for the rest")
	await _until(func() -> bool: return nodMain._bolLoaded, 90.0)
	_expect(nodMain._bolLoaded and nodMain.nodChaseCamera.current, "then the ride")


## The other journey, the New journey card and back, and the upgrades.
func _check_ways() -> void:
	SaveGame.write(_journey(false), false)
	SaveGame.write(_journey(true).merged({"seed": 8, "station": 1, "shape": RailLine.Shape.LAKE_LOOP}, true), true)
	GameSettings.bolFreeRide = false
	TitleStart.go(self)
	var nodMain := await _until_ride()
	var nodMenu := nodMain.find_child("TitleMenu", true, false) as TitleMenu
	_expect(nodMain.nodTrain.arrCars.size() == 1 and nodMenu._btnOther.visible and nodMenu._btnOther.text.contains("free ride"), "over the career, with the free ride to pick")
	nodMenu._btnNew.pressed.emit()
	var nodTitle := await _until_title()
	_expect(nodTitle._nodNew.visible and not nodTitle._nodTitle.visible, "New journey opens its card")
	_expect(nodTitle._nodNew._lblReplaces.visible and nodTitle._nodNew._lblReplaces.text.contains("career journey"), nodTitle._nodNew._lblReplaces.text)
	nodTitle._nodNew._on_ride(true)
	_expect(nodTitle._arrCars.size() == 4 and nodTitle._nodNew._lblReplaces.text.contains("free ride"), nodTitle._nodNew._lblReplaces.text)
	GameSettings.intSeasonPick = Seasons.Season.AUTUMN
	nodTitle._nodNew.season_changed.emit()
	nodTitle = await _until_title()
	_expect(GameSettings.enmSeason == Seasons.Season.AUTUMN and nodTitle._nodNew.visible and GameSettings.bolFreeRide, "a season picked: the view is in it, the card still there")
	_tap(KEY_ESCAPE)
	nodMain = await _until_ride()
	_expect(not GameSettings.bolFreeRide and GameSettings.enmSeason == Seasons.Season.WINTER and GameSettings.intWorldSeed == 3, "Back: over the career again, nothing picked")
	nodMenu = nodMain.find_child("TitleMenu", true, false) as TitleMenu
	nodMenu._btnOther.pressed.emit()
	nodMain = await _until_ride()
	_expect(GameSettings.bolFreeRide and nodMain.nodTrain.arrCars.size() == 4 and nodMain.nodRailway.intSeed == 8 and nodMain.find_child("TitleMenu", true, false) == null, "the other journey: the free ride, straight in")
	await _until(func() -> bool: return nodMain.nodJourney._bolStarted, 60.0)
	_expect(int(SaveGame.read(false).seed) == 3 and int(SaveGame.read(true).seed) == 8, "both still saved")
	# A new career journey in a picked season leaves the free ride be.
	TitleStart.new_journey(self)
	nodTitle = await _until_title()
	nodTitle._nodNew._on_ride(false)
	GameSettings.intWorldSeed = 11
	GameSettings.intSeasonPick = Seasons.Season.SUMMER
	nodTitle._nodNew.set_off.emit()
	nodMain = await _until_ride()
	await _until(func() -> bool: return nodMain.nodJourney._bolStarted, 60.0)
	_expect(int(SaveGame.read(false).seed) == 11 and int(SaveGame.read(false).season) == int(Seasons.Season.SUMMER) and int(SaveGame.read(true).seed) == 8, "a new career journey: its own save, in the season picked")
	_expect(GameSettings.intSeasonPick == -1, "the next one follows on again")
	# Closed at the upgrades: they come first, but the free ride can be had.
	Career.finish(nodMain.nodJourney)
	TitleStart.go(self)
	nodTitle = await _until_title()
	var arrPages := nodTitle.find_children("*", "CareerPages", true, false)
	if arrPages.is_empty():
		arrPages = nodTitle._nodLayer.get_children().filter(func(nodOne: Node) -> bool: return nodOne is CareerPages)
	_expect(arrPages.size() == 1, "after a completed journey: the upgrades")
	_tap(KEY_ESCAPE)
	await process_frame
	await process_frame
	_expect(nodTitle._nodTitle.visible and nodTitle._nodTitle._btnMain.text == "Choose upgrades" and nodTitle._nodTitle._btnOther.visible, "and the title behind them has the free ride too")
	nodTitle._nodTitle._btnOther.pressed.emit()
	nodMain = await _until_ride()
	_expect(GameSettings.bolFreeRide and nodMain.nodRailway.intSeed == 8 and Career.bolChoosing, "the free ride goes on, the upgrades wait")
	# With nothing saved: All aboard.
	_forget()
	Career.bolChoosing = false
	TitleStart.go(self)
	nodTitle = await _until_title()
	_expect(nodTitle._nodTitle.visible and nodTitle._nodTitle._btnMain.text == "All aboard" and not nodTitle._nodTitle._btnOther.visible, "nothing saved: All aboard")
	await _until(func() -> bool: return nodTitle._objRoute != null and nodTitle._intTask < 0, 30.0)
	nodTitle._nodTitle._btnNew.pressed.emit()
	await process_frame
	_tap(KEY_ESCAPE)
	await process_frame
	_expect(nodTitle._nodTitle.visible and not nodTitle._nodNew.visible, "New journey and back, in place")


## The title over the loading picture, then over the ride at either end of the swing, and the pause menu.
func _take_shots() -> void:
	var dicOver := {}
	var bolFree := false
	for strArg: String in OS.get_cmdline_user_args():
		for strKey: String in ["seed", "mountains", "station", "season"]:
			if strArg.begins_with("--%s=" % strKey):
				dicOver[strKey] = int(strArg.get_slice("=", 1))
		if strArg == "--free":
			bolFree = true
	DirAccess.make_dir_recursive_absolute(_strShots)
	SaveGame.write(_journey(false), false)
	SaveGame.write(_journey(true), true)
	SaveGame.write(_journey(bolFree).merged(dicOver, true), bolFree)
	GameSettings.bolFreeRide = bolFree
	GameSettings.intTimeOfDay = 1
	GameSettings.bolRealTime = false
	TitleStart.go(self)
	var nodMain := await _until_ride()
	await _shoot("loading")
	await _until(func() -> bool: return nodMain.nodTerrain.is_loading() and nodMain.nodTerrain._started, 90.0) # (Its trees' pictures need drawn frames.)
	RenderingServer.render_loop_enabled = false # (Nothing to see: the CPU is better spent on the ground.)
	await _until(func() -> bool: return nodMain._bolLoaded and not nodMain.nodTerrain.is_loading(), 150.0)
	RenderingServer.render_loop_enabled = true
	for intI: int in 3:
		nodMain.nodTitleCamera._fltTime = nodMain.nodTitleCamera.fltSwingTime * [0.0, 0.25, 0.75][intI]
		await _shoot("ride_%d" % intI)
	(nodMain.find_child("TitleMenu", true, false) as TitleMenu)._btnMain.pressed.emit()
	await process_frame
	nodMain._open_menu()
	await _shoot("pause")
	paused = false
	TitleStart.new_journey(self)
	GameSettings.intWorldSeed = 8
	GameSettings.intMountainType = 1
	var nodTitle := await _until_title()
	await _until(func() -> bool: return nodTitle._objRoute != null and nodTitle._intTask < 0, 60.0)
	await _shoot("new_journey")


func _shoot(strName: String) -> void:
	for intI: int in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_strShots, strName])
	print("[title_ride_check] -> %s/%s.png" % [_strShots, strName])


func _until_ride() -> SnowTrainMain:
	var intOld := current_scene.get_instance_id() if current_scene != null else 0
	await _until(func() -> bool: return current_scene is SnowTrainMain and current_scene.get_instance_id() != intOld, 30.0)
	await process_frame
	await process_frame
	return current_scene as SnowTrainMain


func _until_title() -> TitleScene:
	var intOld := current_scene.get_instance_id() if current_scene != null else 0
	await _until(func() -> bool: return current_scene is TitleScene and current_scene.get_instance_id() != intOld, 30.0)
	await process_frame
	await process_frame
	return current_scene as TitleScene


func _until(cbDone: Callable, fltMost: float) -> void:
	var intEnd := Time.get_ticks_msec() + int(fltMost * 1000.0)
	while not cbDone.call() and Time.get_ticks_msec() < intEnd:
		await process_frame


func _key(intKey: Key, bolDown: bool) -> void:
	var evtKey := InputEventKey.new()
	evtKey.keycode = intKey
	evtKey.physical_keycode = intKey
	evtKey.pressed = bolDown
	Input.parse_input_event(evtKey)


func _tap(intKey: Key) -> void:
	_key(intKey, true)
	_key(intKey, false)
	Input.flush_buffered_events()


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[title_ride_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
