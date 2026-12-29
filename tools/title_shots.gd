extends SceneTree
## Renders the title screen to user://shots (or --out=DIR). Needs a display:
## godot --path . -s tools/title_shots.gd [-- --shot=name:mountains:time:work:seconds ...]
## mountains and time are GameSettings indexes; work (0 to 1) is how hard the loco works
## (the smoke), seconds how long to let the smoke build up. --seed=N sets the seed;
## --season=N the season (0 winter to 3 autumn);
## --options shoots the options card, --about the About card, --new the New journey card. For the title
## over a saved ride see title_ride_check.gd --shots. Does not save the settings.

var arrShots: Array = [
	["title", 1, 1, 0.08, 6.0],
	["title_golden_fells", 0, 2, 0.08, 6.0],
	["title_dusk_gorges", 3, 3, 0.08, 6.0],
	["title_morning_giants", 2, 0, 0.08, 6.0],
	["smoke_working", 1, 1, 0.9, 8.0],
]


func _init() -> void:
	SaveGame.bolEnabled = false # Never touch your saved journey.
	Career.bolEnabled = false # The whole train.
	_run()


func _run() -> void:
	GameSettings.setup()
	var strOut := "user://shots"
	var arrCustom: Array = []
	var bolOptions := false
	var bolAbout := false
	var bolNew := false
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--out="):
			strOut = strArg.trim_prefix("--out=")
		if strArg.begins_with("--seed="):
			GameSettings.intWorldSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--season="):
			GameSettings.enmSeason = Seasons.to_season(int(strArg.trim_prefix("--season=")))
		if strArg == "--options":
			bolOptions = true
		if strArg == "--new":
			bolNew = true
		if strArg == "--about":
			bolAbout = true
		if strArg.begins_with("--shot="):
			var arrV := strArg.trim_prefix("--shot=").split(":")
			arrCustom.append([arrV[0], int(arrV[1]), int(arrV[2]), float(arrV[3]), float(arrV[4])])
	if not arrCustom.is_empty():
		arrShots = arrCustom
	DirAccess.make_dir_recursive_absolute(strOut)
	var nodTitle: TitleScene = load("res://game/title.tscn").instantiate()
	root.add_child(nodTitle)
	await process_frame # (The title scene makes its train as it gets ready.)
	var nodSmoke := nodTitle.nodCars.find_child("Smoke", true, false) as EngineSmoke
	var nodMenu := nodTitle.find_child("TitleMenu", true, false) as TitleMenu
	for arrShot: Array in arrShots:
		GameSettings.intMountainType = arrShot[1]
		GameSettings.intTimeOfDay = arrShot[2]
		nodSmoke.fltWorkWithoutTrain = arrShot[3]
		nodSmoke.fltSpeedWithoutTrain = 3.0 if float(arrShot[3]) > 0.5 else 0.0
		nodMenu.refresh()
		while not (nodTitle._intBuiltType == GameSettings.intMountainType and nodTitle._intTask < 0 and nodTitle._objRoute != null):
			await process_frame
		nodSmoke.restart()
		var intEnd := Time.get_ticks_msec() + int(float(arrShot[4]) * 1000.0) + 1600
		while Time.get_ticks_msec() < intEnd:
			await process_frame
		var imgShot := root.get_texture().get_image()
		var strPath := "%s/%s.png" % [strOut, arrShot[0]]
		imgShot.save_png(strPath)
		print("[title_shots] %s -> %s" % [arrShot[0], ProjectSettings.globalize_path(strPath)])
	if bolOptions:
		nodMenu._show_options()
		for intI: int in 4:
			await process_frame
		var imgShot := root.get_texture().get_image()
		imgShot.save_png("%s/options.png" % strOut)
		print("[title_shots] options -> %s" % ProjectSettings.globalize_path("%s/options.png" % strOut))
	if bolAbout:
		if bolOptions:
			nodMenu._objOptions.closed.emit()
		nodMenu._show_about()
		for intI: int in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/about.png" % strOut)
		print("[title_shots] about -> %s" % ProjectSettings.globalize_path("%s/about.png" % strOut))
	if bolNew:
		nodTitle._show_new(true)
		for intI: int in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/new_journey.png" % strOut)
		print("[title_shots] New journey -> %s" % ProjectSettings.globalize_path("%s/new_journey.png" % strOut))
	quit()
