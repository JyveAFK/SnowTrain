extends SceneTree
## Measures the work the railway does on the main thread while the ride goes on.
## On the route alone: plans --km of line the way the Railway does during a ride and times
## each piece of main-thread work (the curve search runs on a worker thread in the game, so
## it is timed separately), and builds a track chunk every --chunk-every metres and times it.
## In the main scene: drives the train at full power, sped up --speed-up times, for
## --seconds (real) and records how long the Railway's _process() takes each frame.
## Fails when any main-thread piece takes longer than --budget-ms.
## godot --headless --path . -s tools/frame_time_check.gd [-- --seed=3 --mountains=1 --km=60 --budget-ms=8 --seconds=90 --speed-up=8 --route-only]

var _intFailed := 0


func _init() -> void:
	SaveGame.bolEnabled = false # Never touch your saved journey.
	Career.bolEnabled = false # The whole train.
	_run()


func _run() -> void:
	var intSeed := 3
	var intType := 1
	var fltKm := 60.0
	var fltBudgetMs := 8.0
	var fltSeconds := 90.0
	var fltSpeedUp := 8.0
	var bolRouteOnly := false
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--mountains="):
			intType = int(strArg.trim_prefix("--mountains="))
		if strArg.begins_with("--km="):
			fltKm = float(strArg.trim_prefix("--km="))
		if strArg.begins_with("--budget-ms="):
			fltBudgetMs = float(strArg.trim_prefix("--budget-ms="))
		if strArg.begins_with("--seconds="):
			fltSeconds = float(strArg.trim_prefix("--seconds="))
		if strArg.begins_with("--speed-up="):
			fltSpeedUp = float(strArg.trim_prefix("--speed-up="))
		if strArg == "--route-only":
			bolRouteOnly = true
	await _check_route(intSeed, intType, fltKm, fltBudgetMs)
	if not bolRouteOnly:
		await _check_scene(intSeed, intType, fltSeconds, fltSpeedUp, fltBudgetMs)
	print("[frame_time_check] %s" % ["all checks passed" if _intFailed == 0 else "%d checks FAILED" % _intFailed])
	quit(1 if _intFailed > 0 else 0)


func _check_route(intSeed: int, intType: int, fltKm: float, fltBudgetMs: float) -> void:
	var resWorld := (load("res://game/mountains.tres") as SnowMountainSettings).duplicate(true) as SnowMountainSettings
	GameSettings.setup()
	GameSettings.intWorldSeed = intSeed
	GameSettings.configure_world(resWorld, intSeed, intType)
	await resWorld.prepare()
	var objRoute := Railway.make_route(resWorld, intSeed, Vector2.ZERO, 0.035, 280.0, GameSettings.planner_valley_cost(intType))
	var fltWorstSearch := 0.0
	var fltWorstCommit := 0.0
	var fltWorstCommitAt := 0.0
	var fltSumSearch := 0.0
	var intSteps := 0
	var fltWorstChunk := 0.0
	var fltNextChunk := 0.0
	var fltChunkLength := 100.0 # Railway.fltChunkLength
	while objRoute.get_length() < fltKm * 1000.0:
		var intT0 := Time.get_ticks_usec()
		var fltK := objRoute.choose_curve()
		var intT1 := Time.get_ticks_usec()
		objRoute.commit_step(fltK)
		var intT2 := Time.get_ticks_usec()
		var fltSearch := float(intT1 - intT0) / 1000.0
		var fltCommit := float(intT2 - intT1) / 1000.0
		fltSumSearch += fltSearch
		intSteps += 1
		fltWorstSearch = maxf(fltWorstSearch, fltSearch)
		if fltCommit > fltWorstCommit:
			fltWorstCommit = fltCommit
			fltWorstCommitAt = objRoute.get_planned_length()
		while objRoute.get_length() >= fltNextChunk + fltChunkLength:
			var vc3At := objRoute.sample_point(fltNextChunk)
			var intC0 := Time.get_ticks_usec()
			TrackMesh.build(objRoute, fltNextChunk, fltNextChunk + fltChunkLength, Vector2(vc3At.x, vc3At.z), null, null, null, fltNextChunk == 0.0)
			fltWorstChunk = maxf(fltWorstChunk, float(Time.get_ticks_usec() - intC0) / 1000.0)
			fltNextChunk += fltChunkLength
	print("[frame_time_check] %.0f km, seed %d, mountains %d: %d steps" % [fltKm, intSeed, intType, intSteps])
	print("[frame_time_check] curve search (worker thread): average %.1f ms, worst %.1f ms" % [fltSumSearch / float(maxi(intSteps, 1)), fltWorstSearch])
	print("[frame_time_check] laying nodes and beds (main thread): worst %.1f ms (at %.1f km)" % [fltWorstCommit, fltWorstCommitAt / 1000.0])
	print("[frame_time_check] track chunk build (main thread): worst %.1f ms" % fltWorstChunk)
	_expect(fltWorstCommit < fltBudgetMs, "laying nodes under %.0f ms" % fltBudgetMs)
	_expect(fltWorstChunk < fltBudgetMs, "a track chunk under %.0f ms" % fltBudgetMs)


func _check_scene(intSeed: int, intType: int, fltSeconds: float, fltSpeedUp: float, fltBudgetMs: float) -> void:
	GameSettings.intWorldSeed = intSeed
	GameSettings.intMountainType = intType
	GameSettings.bolContinue = false
	var nodMain: Node = load("res://game/main.tscn").instantiate()
	root.add_child(nodMain)
	var nodRailway: Railway = nodMain.get_node("Railway")
	var nodTrain: Train = nodMain.get_node("Train")
	var intFrames := 0
	while not (nodRailway.bolReady and nodTrain.visible) and intFrames < 5000:
		await process_frame
		intFrames += 1
	_expect(nodRailway.bolReady and nodTrain.visible, "ride started")
	# Let the first chunks and stations round the start go up before timing.
	for intI: int in 120:
		await process_frame
	var nodBuildings: Buildings = nodMain.get_node("Buildings")
	nodBuildings.fltWorstMs = 0.0
	nodTrain.objDrive.fltLever = 1.0
	Engine.time_scale = fltSpeedUp
	var fltStart := nodTrain.get_distance()
	var intT0 := Time.get_ticks_msec()
	var fltWorst := 0.0
	var fltWorstAt := 0.0
	var fltSum := 0.0
	var intCount := 0
	var intOver := 0
	var fltWorstAll := 0.0 # The whole frame's process time (terrain and everything), for the read-out.
	while float(Time.get_ticks_msec() - intT0) < fltSeconds * 1000.0:
		await process_frame
		var fltMs := nodRailway.fltProcessMs
		fltWorstAll = maxf(fltWorstAll, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		fltSum += fltMs
		intCount += 1
		if fltMs > fltBudgetMs:
			intOver += 1
		if fltMs > fltWorst:
			fltWorst = fltMs
			fltWorstAt = nodTrain.get_distance()
	Engine.time_scale = 1.0
	var fltMoved := nodTrain.get_distance() - fltStart
	print("[frame_time_check] scene: %.1f km driven in %.0f s (x%.0f), %d frames; Railway._process average %.2f ms, worst %.1f ms at %.1f km, %d frames over %.0f ms" % [
		fltMoved / 1000.0, fltSeconds, fltSpeedUp, intCount, fltSum / float(maxi(intCount, 1)), fltWorst, fltWorstAt / 1000.0, intOver, fltBudgetMs])
	print("[frame_time_check] scene: worst whole-frame process time %.1f ms (everything on the main thread, for comparison)" % fltWorstAll)
	print("[frame_time_check] scene: Buildings._process worst %.1f ms, %d buildings up" % [nodBuildings.fltWorstMs, nodBuildings.get_building_count()])
	_expect(nodBuildings.fltWorstMs < fltBudgetMs, "Buildings._process under %.0f ms every frame" % fltBudgetMs)
	_expect(fltMoved > 2000.0, "train drove over 2 km")
	_expect(nodRailway.objRoute.get_length() >= nodTrain.get_distance() + 3000.0, "line kept planned ahead")
	_expect(fltWorst < fltBudgetMs, "Railway._process under %.0f ms every frame" % fltBudgetMs)
	nodMain.queue_free()
	await process_frame


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[frame_time_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
