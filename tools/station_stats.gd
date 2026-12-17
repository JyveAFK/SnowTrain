extends SceneTree
## Plans the line for several seeds and prints, per seed, how much of it is in deep
## cuttings or on high embankments, and the stations' spacing. For tuning where stations go.
## godot --headless --path . -s tools/station_stats.gd [-- --km=20 --seeds=1-12 --mountains=1]


func _init() -> void:
	_run()


func _run() -> void:
	var fltKm := 20.0
	var intFirst := 1
	var intLast := 12
	var intMountains := 1
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--km="):
			fltKm = float(strArg.trim_prefix("--km="))
		if strArg.begins_with("--seeds="):
			var arrParts := strArg.trim_prefix("--seeds=").split("-")
			intFirst = int(arrParts[0])
			intLast = int(arrParts[arrParts.size() - 1])
		if strArg.begins_with("--mountains="):
			intMountains = int(strArg.trim_prefix("--mountains="))
	var fltTotalHuge := 0.0
	var intSeeds := 0
	for intSeed: int in range(intFirst, intLast + 1):
		var resSettings := (load("res://game/mountains.tres") as SnowMountainSettings).duplicate(true) as SnowMountainSettings
		GameSettings.configure_world(resSettings, intSeed, intMountains)
		await resSettings.prepare()
		var objRoute := Railway.make_route(resSettings, intSeed, Vector2.ZERO, 0.035, 280.0, GameSettings.planner_valley_cost(intMountains))
		if objRoute == null:
			quit(1)
			return
		while objRoute.get_length() < fltKm * 1000.0:
			objRoute.plan_step()
		var fltHuge := 0.0
		var fltDeepest := 0.0
		var fltS := 0.0
		while fltS < objRoute.get_length():
			var fltCut := absf(objRoute.cut_at(fltS))
			fltDeepest = maxf(fltDeepest, fltCut)
			if fltCut > 25.0:
				fltHuge += 10.0
			fltS += 10.0
		var arrGaps: Array[String] = []
		var arrCuts: Array[String] = []
		if objRoute.has_method("get_station_count"):
			for intI: int in objRoute.get_station_count():
				var objStation: RefCounted = objRoute.call("get_station", intI)
				arrCuts.append("%.0f" % objRoute.cut_at(objStation.get("fltStart") + 60.0))
				if intI > 0:
					var objPrev: RefCounted = objRoute.call("get_station", intI - 1)
					arrGaps.append("%.1f" % ((float(objStation.get("fltStart")) - float(objPrev.get("fltEnd"))) / 1000.0))
		print("[station_stats] seed %2d: %4.1f%% over 25 m, deepest %4.0f m; gaps %s km; cut at platforms %s m" % [intSeed, fltHuge * 100.0 / objRoute.get_length(), fltDeepest, ", ".join(arrGaps), ", ".join(arrCuts)])
		fltTotalHuge += fltHuge * 100.0 / objRoute.get_length()
		intSeeds += 1
	print("[station_stats] average %.1f%% of the line over 25 m" % [fltTotalHuge / float(intSeeds)])
	quit()
