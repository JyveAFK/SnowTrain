extends SceneTree
## Runs game/main.tscn headless for a while with the lever at full power: checks the line
## gets planned before the ground is built, track chunks appear round the train, the train
## moves off and keeps planning ahead, the train moves on every frame of a fast screen, and
## the cars sit on the rails. Exits 1 on a failure.
## godot --headless --path . -s tools/scene_check.gd [-- --seconds=60]

var _intFailed := 0


func _init() -> void:
	SaveGame.bolEnabled = false # Never touch your saved journey.
	Career.bolEnabled = false # The whole train.
	_run()


func _run() -> void:
	var fltSeconds := 60.0
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seconds="):
			fltSeconds = float(strArg.trim_prefix("--seconds="))
	var nodMain: Node = load("res://game/main.tscn").instantiate()
	root.add_child(nodMain)
	var nodTerrain: NoiseTerrain = nodMain.get_node("NoiseTerrain")
	var nodRailway: Railway = nodMain.get_node("Railway")
	var nodTrain: Train = nodMain.get_node("Train")
	var bolBeforeGround := [false]
	nodRailway.route_ready.connect(func() -> void: bolBeforeGround[0] = nodTerrain.get_build_count() == 0)
	var intFrames := 0
	while not (nodRailway.bolReady and nodTrain.visible) and intFrames < 3000:
		await physics_frame
		intFrames += 1
	_expect(nodRailway.bolReady, "line planned")
	_expect(bolBeforeGround[0], "line planned before any ground was built")
	_expect(nodTrain.visible, "train placed on the line")
	var fltStart := nodTrain.get_distance()
	nodTrain.objDrive.fltLever = 1.0
	var intSteps := int(fltSeconds * float(Engine.physics_ticks_per_second))
	for intI: int in intSteps:
		await physics_frame
	var fltMoved := nodTrain.get_distance() - fltStart
	var intLaid := 0 # Pieces drawn by the line's views (chunks, stations, signals).
	for nodView: Node in nodRailway.get_children():
		intLaid += nodView.get_child_count()
	print("[scene_check] after %.0f s: %.0f m travelled, %.0f km/h, %d track chunks, line planned to %.1f km, %d ground cells built" % [
		fltSeconds, fltMoved, nodTrain.get_speed() * 3.6, intLaid, nodRailway.objRoute.get_length() / 1000.0, nodTerrain.get_build_count()])
	_expect(fltMoved > fltSeconds * 1.5, "train moves under power")
	_expect(intLaid >= 10, "track chunks laid round the train")
	_expect(nodRailway.objRoute.get_length() >= nodTrain.get_distance() + nodRailway.fltPlanAhead - 100.0, "line kept planned ahead")
	await _check_smooth(nodTrain)
	var vc3Loco := nodTerrain.to_world(nodTrain.arrCars[0].global_position)
	var fltLocoMid := nodTrain.get_shown_distance() - nodTrain.arrCars[0].fltLength * 0.5
	var vc3Rail := nodRailway.objRoute.sample_point(fltLocoMid) + Vector3.UP * TrackMesh.FLT_RAIL_TOP
	print("[scene_check] loco middle is %.2f m from the rail top under it" % vc3Loco.distance_to(vc3Rail))
	_expect(vc3Loco.distance_to(vc3Rail) < 0.3, "loco on the rails")
	print("[scene_check] %s" % ["all checks passed" if _intFailed == 0 else "%d checks FAILED" % _intFailed])
	quit(1 if _intFailed > 0 else 0)


## On a screen faster than the physics ticks (60 a second) the train still moves every frame.
func _check_smooth(nodTrain: Train) -> void:
	var intMaxWas := Engine.max_fps
	Engine.max_fps = 144
	var intStill := 0
	var intFrames := 0
	var fltWas := nodTrain.get_shown_distance()
	for intI: int in 200:
		await process_frame
		var fltNow := nodTrain.get_shown_distance()
		if intI >= 50:
			intFrames += 1
			intStill += int(absf(fltNow - fltWas) < 0.001)
		fltWas = fltNow
	Engine.max_fps = intMaxWas
	_expect(nodTrain.get_speed() > 1.0 and intStill <= floori(intFrames * 0.03), "train moves every frame at 144 a second (still in %d of %d)" % [intStill, intFrames])


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[scene_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
