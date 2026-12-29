extends SceneTree
## Renders test shots of game/main.tscn to user://shots (or --out=DIR). Needs a display:
## godot --path . -s tools/screenshot.gd
## "-- --view=name:x:y:z:pitch:yaw" renders your own views (world position, degrees;
## repeatable; a negative y means "this many metres above the ground").
## "--no-hud" leaves the HUD out (views from the fly camera never have it).
## "--quick" builds less detail, for a fast look.
## "--seed=N", "--mountains=N" and "--time=N" set the world and time of day (GameSettings'
## indexes; not saved).
## "--season=N" (Seasons.Season, 0 winter to 3 autumn), "--hour=N" (on the clock, instead of
## --time) and "--weather=N" (0 fair to 1 the worst) set those.
## "--career=N" gives the train of a career's journey N (Career.ARR_STAGES; not saved).
## "--train" renders the train shots instead: "--shot=name:distance:view" for your own, where
## distance is metres along the line and view is chase, side, front, above, rails, station
## (from across the line, the train at a platform), platform (standing on the platform) or
## town (the whole station from above, across the line) or
## crossing (from beside the nearest bridge or level crossing, looking at where the two
## tracks meet), windows (close beside the first carriages) or bridge (from above the end of the nearest one's deck, looking along it).
## tail (from behind the last vehicle) and funnel (close to the chimney) are for the lamps at night; "--power=1" has the
## engine work (0 to 1) and "--reverse" the train facing the other way.
## "--people=N" puts N people in the carriages, seen through the windows at night.

var arrTrainShots: Array = [
	["train_chase", 2400.0, "chase"],
	["train_side", 2400.0, "side"],
	["train_front", 5200.0, "front"],
	["train_above", 5200.0, "above"],
	["track_close", 3300.0, "rails"],
]
var arrShots: Array = [
	["valley", Vector3(0, -30, 0), Vector3(-6, 30, 0)],
	["valley_back", Vector3(0, -30, 0), Vector3(-6, 210, 0)],
	["overview", Vector3(-2500, 3400, 2500), Vector3(-28, -45, 0)],
	["low_valley", Vector3(0, -20, 0), Vector3(-4, 120, 0)],
]

var _fltHour := -1.0
var _intPeople := 0
var _fltPower := 0.0
var _bolReverse := false


func _init() -> void:
	SaveGame.bolEnabled = false # Never touch your saved journey.
	Career.bolEnabled = false # The whole train.
	_run()


func _run() -> void:
	GameSettings.setup()
	GameSettings.intTimeOfDay = 1
	GameSettings.bolRealTime = false
	var fltWeather := 0.0
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			GameSettings.intWorldSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--mountains="):
			GameSettings.intMountainType = int(strArg.trim_prefix("--mountains="))
		if strArg.begins_with("--time="):
			GameSettings.intTimeOfDay = int(strArg.trim_prefix("--time="))
		if strArg.begins_with("--season="):
			GameSettings.enmSeason = Seasons.to_season(int(strArg.trim_prefix("--season=")))
		if strArg.begins_with("--hour="):
			GameSettings.bolRealTime = true
			_fltHour = float(strArg.trim_prefix("--hour="))
		if strArg.begins_with("--people="):
			_intPeople = int(strArg.trim_prefix("--people="))
		if strArg.begins_with("--power="):
			_fltPower = float(strArg.trim_prefix("--power="))
		if strArg == "--reverse":
			_bolReverse = true
		if strArg.begins_with("--weather="):
			fltWeather = float(strArg.trim_prefix("--weather="))
		if strArg.begins_with("--career="):
			Career.setup()
			Career.bolEnabled = true
			GameSettings.bolFreeRide = false
			Career.intJourney = maxi(int(strArg.trim_prefix("--career=")), 1)
	var nodScene: Node = load("res://game/main.tscn").instantiate()
	var nodLoading := nodScene.get_node_or_null("Loading") as LoadingScreen
	if nodLoading != null:
		nodLoading.bolShow = false # Shots of the world, not the loading screen.
	(nodScene.get_node("Weather") as Weather).fltHold = fltWeather
	root.add_child(nodScene)
	var nodTerrain: NoiseTerrain = nodScene.get_node("NoiseTerrain")
	var nodBuildings: Buildings = nodScene.get_node("Buildings")
	var nodCamera: Camera3D = nodScene.get_node("FlyCamera")
	nodCamera.set_process(false)
	nodCamera.set_process_unhandled_input(false)
	var nodHud: CanvasLayer = nodScene.get_node("HUD")
	var bolTrain := false
	var arrCustomTrain: Array = []
	var strOut := "user://shots"
	var arrCustom: Array = []
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--view="):
			var arrV := strArg.trim_prefix("--view=").split(":")
			arrCustom.append([arrV[0], Vector3(float(arrV[1]), float(arrV[2]), float(arrV[3])), Vector3(float(arrV[4]), float(arrV[5]), 0.0)])
		if strArg.begins_with("--out="):
			strOut = strArg.trim_prefix("--out=")
		if strArg == "--train":
			bolTrain = true
		if strArg.begins_with("--shot="):
			var arrT := strArg.trim_prefix("--shot=").split(":")
			arrCustomTrain.append([arrT[0], float(arrT[1]), arrT[2]])
			bolTrain = true
		if strArg == "--no-hud":
			nodHud.visible = false
		if strArg == "--quick":
			nodTerrain.view_cells = 3
			nodTerrain.max_lod = 4
			nodTerrain.tree_grid = 16
	if not arrCustom.is_empty():
		arrShots = arrCustom
	DirAccess.make_dir_recursive_absolute(strOut)
	root.disable_3d = true
	for intI: int in 5:
		await process_frame
	if _fltHour >= 0.0:
		(nodScene as SnowTrainMain)._fltHour = _fltHour
	if bolTrain:
		await _train_shots(nodScene, arrCustomTrain if not arrCustomTrain.is_empty() else arrTrainShots, strOut)
		quit()
		return
	# The ride starts in the chase view once the train is placed: then take the fly camera.
	while not (nodScene.get_node("Train") as Train).visible:
		await process_frame
	nodCamera.make_current()
	nodHud.visible = false
	for arrShot: Array in arrShots:
		var vc3P: Vector3 = arrShot[1]
		var vc2O := nodTerrain.get_origin()
		nodCamera.global_position = Vector3(vc3P.x - vc2O.x, absf(vc3P.y), vc3P.z - vc2O.y)
		nodCamera.rotation_degrees = arrShot[2]
		await process_frame
		while nodTerrain.get_cell_count() == 0:
			await process_frame
		if vc3P.y < 0.0:
			nodCamera.global_position.y = nodTerrain.get_height(nodCamera.global_position.x, nodCamera.global_position.z) - vc3P.y
		var intStart := Time.get_ticks_msec()
		for intI: int in 4:
			await process_frame
		# Nothing is drawn while the ground is built: much faster on a slow machine.
		root.disable_3d = true
		while nodTerrain.is_loading() or nodBuildings.is_building() or (nodScene.get_node("Broadleaf") as Broadleaf).is_building():
			await process_frame
		root.disable_3d = false
		for intI: int in 8:
			await process_frame
		var imgShot := root.get_texture().get_image()
		var strPath := "%s/%s.png" % [strOut, arrShot[0]]
		imgShot.save_png(strPath)
		print("[screenshot] %s: %d cells, loaded in %.1f s -> %s" % [arrShot[0], nodTerrain.get_cell_count(), (Time.get_ticks_msec() - intStart) / 1000.0, ProjectSettings.globalize_path(strPath)])
	quit()


## Puts the train at each distance and shoots it with the chase camera, or with the fly
## camera placed round the train.
func _train_shots(nodScene: Node, arrList: Array, strOut: String) -> void:
	var nodTerrain: NoiseTerrain = nodScene.get_node("NoiseTerrain")
	var nodBuildings: Buildings = nodScene.get_node("Buildings")
	var nodRailway: Railway = nodScene.get_node("Railway")
	var nodTrain: Train = nodScene.get_node("Train")
	var camChase: ChaseCamera = nodScene.get_node("ChaseCamera")
	var camFly: Camera3D = nodScene.get_node("FlyCamera")
	while not nodRailway.bolReady:
		await process_frame
	nodRailway.fltPlanBudgetMs = 250.0 # Shots far along the line: plan out to them quickly.
	for arrShot: Array in arrList:
		var fltAt: float = arrShot[1]
		nodTrain.set_physics_process(false) # Hold it still while the ground loads.
		nodRailway.fltFocus = fltAt # The Railway plans ahead of this.
		while nodRailway.objRoute.get_length() < fltAt + 3000.0 and not nodRailway.objRoute.is_finished():
			await process_frame
		while not nodTrain.visible:
			await process_frame
		nodTrain.place_at(-1, fltAt)
		nodTrain.objDrive.fltSpeed = 0.0
		nodTrain.objDrive.fltLever = 0.0
		nodTrain.objDrive.fltPowerNow = _fltPower
		if _bolReverse and nodTrain.get_direction() > 0:
			nodTrain.change_direction()
		nodRailway.fltFocus = fltAt
		var strView: String = arrShot[2]
		camChase.make_current()
		for intI: int in 10:
			await process_frame
		if strView != "chase":
			camFly.make_current()
			camFly.set_process(false)
			var vc3Train := nodTrain.global_position
			var vc3Fwd := nodTrain.get_forward()
			var vc3Flat := Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized()
			var vc3Side := vc3Flat.cross(Vector3.UP)
			var vc3Mid := vc3Train - vc3Flat * nodTrain.get_train_length() * 0.45
			match strView:
				"side":
					# Inside the strip kept clear of trees, so the forest doesn't hide the train.
					camFly.global_position = vc3Train + vc3Flat * 7.0 + vc3Side * 7.5 + Vector3.UP * 3.0
					camFly.look_at(vc3Mid + Vector3.UP * 1.5)
				"front":
					camFly.global_position = vc3Train + vc3Flat * 32.0 - vc3Side * 14.0 + Vector3.UP * 6.0
					camFly.look_at(vc3Train - vc3Flat * 15.0 + Vector3.UP * 2.0)
				"tail":
					camFly.global_position = vc3Train - vc3Flat * (nodTrain.get_train_length() + 13.0) + vc3Side * 4.5 + Vector3.UP * 3.4
					camFly.look_at(vc3Train - vc3Flat * nodTrain.get_train_length() + Vector3.UP * 1.6)
				"funnel":
					camFly.global_position = vc3Train + vc3Flat * 3.0 + vc3Side * 4.0 + Vector3.UP * 5.6
					camFly.look_at(vc3Train - vc3Flat * 1.8 + Vector3.UP * 4.2)
				"above":
					camFly.global_position = vc3Train - vc3Flat * 500.0 + vc3Side * 250.0 + Vector3.UP * 420.0
					camFly.look_at(vc3Train + vc3Flat * 600.0)
				"station", "platform":
					var objStation := nodRailway.objRoute.station_holding(nodTrain.get_back_distance(), nodTrain.get_distance())
					var vc3Out := vc3Side * (float(objStation.intSide) if objStation != null else 1.0)
					if strView == "station":
						camFly.global_position = vc3Mid - vc3Out * 26.0 - vc3Flat * 6.0 + Vector3.UP * 9.0
						camFly.look_at(vc3Mid + vc3Out * 6.0 + Vector3.UP * 2.0)
					else:
						camFly.global_position = vc3Train + vc3Flat * 14.0 + vc3Out * 4.6 + Vector3.UP * 2.6
						camFly.look_at(vc3Mid + vc3Out * 1.5 + Vector3.UP * 1.8)
				"town":
					var objStation := nodRailway.objRoute.station_holding(nodTrain.get_back_distance(), nodTrain.get_distance())
					var vc3Out := vc3Side * (float(objStation.intSide) if objStation != null else 1.0)
					camFly.global_position = vc3Mid - vc3Out * 95.0 - vc3Flat * 90.0 + Vector3.UP * 48.0
					camFly.look_at(vc3Mid + vc3Out * 25.0 + vc3Flat * 15.0)
				"crossing":
					var objCross: RailCrossing = null
					for intC: int in nodRailway.objRoute.get_crossing_count():
						var objC := nodRailway.objRoute.get_crossing(intC)
						if objCross == null or objC.distance_from(fltAt) < objCross.distance_from(fltAt):
							objCross = objC
					if objCross != null:
						var vc3Meet := nodRailway.to_scene(Vector3(objCross.vc2At.x, minf(objCross.fltNewBed, objCross.fltOldBed), objCross.vc2At.y))
						var vc3UpFwd := nodRailway.objRoute.sample_forward(objCross.upper_at())
						var vc3UpSide := Vector3(vc3UpFwd.x, 0.0, vc3UpFwd.z).normalized().cross(Vector3.UP)
						var fltRise := objCross.get_clearance()
						camFly.global_position = vc3Meet + vc3UpSide * (40.0 + fltRise) - Vector3(vc3UpFwd.x, 0.0, vc3UpFwd.z).normalized() * 20.0 + Vector3.UP * (fltRise * 0.5 + 6.0)
						camFly.look_at(vc3Meet + Vector3.UP * fltRise * 0.4)
				"windows":
					camFly.global_position = vc3Train - vc3Flat * 13.0 + vc3Side * 6.5 + Vector3.UP * 3.6
					camFly.look_at(vc3Train - vc3Flat * 23.0 + Vector3.UP * 2.4)
				"bridge":
					var objBridge: RailCrossing = null
					for intC: int in nodRailway.objRoute.get_crossing_count():
						var objC := nodRailway.objRoute.get_crossing(intC)
						if objC.enmKind == RailCrossing.Kind.BRIDGE and (objBridge == null or objC.distance_from(fltAt) < objBridge.distance_from(fltAt)):
							objBridge = objC
					if objBridge != null:
						var vc3End := nodRailway.to_scene(nodRailway.objRoute.sample_point(objBridge.fltSpanFrom))
						var vc3Along := nodRailway.objRoute.sample_forward(objBridge.fltSpanFrom)
						camFly.global_position = vc3End - vc3Along * 16.0 + vc3Along.cross(Vector3.UP) * 9.0 + Vector3.UP * 9.0
						camFly.look_at(vc3End + vc3Along * 6.0)
				"rails":
					var vc3Ahead := vc3Train + vc3Flat * 40.0
					camFly.global_position = vc3Ahead + vc3Side * 3.5 + Vector3.UP * 1.6
					camFly.look_at(vc3Train + Vector3.UP * 1.5)
			var fltGround := nodTerrain.get_height(camFly.global_position.x, camFly.global_position.z)
			camFly.global_position.y = maxf(camFly.global_position.y, fltGround + 1.0)
		var intStart := Time.get_ticks_msec()
		for intI: int in 4:
			await process_frame
		# Nothing is drawn while the ground is built: much faster on a slow machine.
		root.disable_3d = true
		while nodTerrain.is_loading() or nodBuildings.is_building() or (nodScene.get_node("Broadleaf") as Broadleaf).is_building():
			await process_frame
		if _intPeople > 0:
			nodTrain.show_people(_intPeople)
		root.disable_3d = false
		for intI: int in 8:
			await process_frame
		var imgShot := root.get_texture().get_image()
		var strPath := "%s/%s.png" % [strOut, arrShot[0]]
		imgShot.save_png(strPath)
		print("[screenshot] %s at %.0f m: loaded in %.1f s -> %s" % [arrShot[0], fltAt, (Time.get_ticks_msec() - intStart) / 1000.0, ProjectSettings.globalize_path(strPath)])
