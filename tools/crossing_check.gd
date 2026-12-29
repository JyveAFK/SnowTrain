extends SceneTree
## Checks in the main scene that a bridge or level crossing is never drawn without its track: puts the train
## where the line comes back to an earlier stretch from kilometres further on, and looks for track on both lines
## through every crossing that is drawn; then drives off, and what isn't near any more has to go again.
## godot --headless --path . --fixed-fps 60 -s tools/crossing_check.gd [-- --seed=3 --mountains=3 --km=26]

const FLT_FAR := 5000.0 # m along the line between the two tracks: more than is drawn either way.

var _intFailed := 0


func _init() -> void:
	SaveGame.bolEnabled = false # Never touch your saved journey.
	Career.bolEnabled = false # The whole train.
	_run()


func _run() -> void:
	var intSeed := 3
	var intMountains := 3
	var fltKm := 26.0
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--mountains="):
			intMountains = int(strArg.trim_prefix("--mountains="))
		if strArg.begins_with("--km="):
			fltKm = float(strArg.trim_prefix("--km="))
	GameSettings.setup()
	# (Never saved: only the static values are changed.)
	GameSettings.intWorldSeed = intSeed
	GameSettings.intMountainType = intMountains
	GameSettings.bolArrivalScene = false
	var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
	var nodGround: NoiseTerrain = nodMain.get_node("NoiseTerrain")
	nodGround.view_cells = 1 # Nothing to look at: hardly any ground.
	nodGround.max_lod = 2
	nodGround.tree_grid = 8
	(nodMain.get_node("Loading") as LoadingScreen).bolShow = false
	root.add_child(nodMain)
	var nodRailway := nodMain.nodRailway
	var nodTrain := nodMain.nodTrain
	while not (nodRailway.bolReady and nodTrain.visible):
		await physics_frame
	while nodRailway.objRoute.get_length() < fltKm * 1000.0 and not nodRailway.objRoute.is_finished():
		nodRailway.plan_step_now()
	var objFar: RailCrossing = null
	for intI: int in nodRailway.objRoute.get_crossing_count():
		var objCross := nodRailway.objRoute.get_crossing(intI)
		if objFar == null and objCross.bolMeasured and objCross.fltNewAt - objCross.fltOldAt > FLT_FAR:
			objFar = objCross
	_expect(objFar != null, "a crossing with an earlier stretch far along the line (try another seed if not)")
	if objFar != null:
		for fltAt: float in [objFar.fltNewAt, objFar.fltOldAt]:
			nodTrain.place_at(-1, fltAt)
			await _settle()
			var intMissing := 0
			var intDrawn := 0
			for nodView: LineView in nodRailway.get_views():
				for intKey: int in nodView._dicCrossings:
					var objCross := nodView.objRoute.get_crossing(intKey)
					intDrawn += 1
					for fltTrack: float in [objCross.fltNewAt, objCross.fltOldAt, objCross.fltSpanFrom, objCross.fltSpanTo]:
						if fltTrack > 0.0 and not _has_track(nodRailway, fltTrack):
							intMissing += 1
							print("[crossing_check] no track at %.0f m, for the crossing of %.0f m and %.0f m" % [fltTrack, objCross.fltNewAt, objCross.fltOldAt])
			_expect(intDrawn > 0 and intMissing == 0, "train at %.0f m: %d crossings drawn, all with their track" % [fltAt, intDrawn])
		nodTrain.place_at(-1, (objFar.fltNewAt + objFar.fltOldAt) * 0.5)
		await _settle()
		if objFar.distance_from(nodRailway.fltFocus) > nodRailway.fltStationDrawAhead + 500.0:
			_expect(not _has_track(nodRailway, objFar.fltOldAt) and not _has_track(nodRailway, objFar.fltNewAt), "far from it the track there is gone again")
	print("[crossing_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


## One piece is built a frame: enough frames for all of them.
func _settle() -> void:
	for intI: int in 400:
		await process_frame


func _has_track(nodRailway: Railway, fltAt: float) -> bool:
	for nodView: LineView in nodRailway.get_views():
		if nodView.objRoute == nodRailway.objRoute and nodView._dicChunks.has(floori(fltAt / nodRailway.fltChunkLength)):
			return true
	return false


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[crossing_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
