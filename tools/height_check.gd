extends SceneTree
## Samples the SnowTrain world (game/mountains.tres) on a grid and prints how the valley
## floors sit against the snow line, the height spread, tree and ice cover, and the nearest
## valley-floor spot to the origin (a good place to start the camera).
## godot --headless --path . -s tools/height_check.gd [-- --size=40000 --step=100]


func _init() -> void:
	_run()


func _run() -> void:
	var resSettings: SnowMountainSettings = load("res://game/mountains.tres")
	await resSettings.prepare()
	var fltSize := 40000.0
	var fltStep := 100.0
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--size="):
			fltSize = float(strArg.trim_prefix("--size="))
		if strArg.begins_with("--step="):
			fltStep = float(strArg.trim_prefix("--step="))
	var fltSnow := resSettings.snow_line
	var intAll := 0
	var intAllAbove := 0
	var intFloor := 0
	var intFloorAbove := 0
	var intFloorFarBelow := 0
	var intTrees := 0
	var intIce := 0
	var intSteep := 0
	var fltLow := INF
	var fltHigh := -INF
	var fltFloorLow := INF
	var fltFloorHigh := -INF
	var vc2Best := Vector2.ZERO
	var fltBestDist := INF
	var vc2BestLow := Vector2.ZERO
	var fltBestLowDist := INF
	var intN := int(fltSize / fltStep)
	for intJ: int in intN:
		for intI: int in intN:
			var fltX := (float(intI) - intN * 0.5) * fltStep
			var fltZ := (float(intJ) - intN * 0.5) * fltStep
			var fltH := resSettings.height(fltX, fltZ)
			intAll += 1
			fltLow = minf(fltLow, fltH)
			fltHigh = maxf(fltHigh, fltH)
			if fltH >= fltSnow:
				intAllAbove += 1
			var fltSlopeX := resSettings.height(fltX + 15.0, fltZ) - fltH
			var fltSlopeZ := resSettings.height(fltX, fltZ + 15.0) - fltH
			var fltNormalY := 15.0 / sqrt(fltSlopeX * fltSlopeX + fltSlopeZ * fltSlopeZ + 225.0)
			if fltNormalY < 0.7071:
				intSteep += 1
			if NoiseTerrain.forest_cover(resSettings, resSettings.tree_moisture(fltX, fltZ), fltH, fltNormalY) > 0.5:
				intTrees += 1
			if SnowMountainSettings.ice_from_extra(resSettings.ground_extra(fltX, fltZ)) > 0.5:
				intIce += 1
			if resSettings.valley_side(fltX, fltZ) < 0.05:
				intFloor += 1
				fltFloorLow = minf(fltFloorLow, fltH)
				fltFloorHigh = maxf(fltFloorHigh, fltH)
				if fltH >= fltSnow:
					intFloorAbove += 1
				elif fltH < fltSnow - 150.0:
					intFloorFarBelow += 1
				if fltH < fltSnow - 100.0 and Vector2(fltX, fltZ).length() < fltBestLowDist:
					fltBestLowDist = Vector2(fltX, fltZ).length()
					vc2BestLow = Vector2(fltX, fltZ)
				var fltD := Vector2(fltX, fltZ).length()
				if fltD < fltBestDist:
					fltBestDist = fltD
					vc2Best = Vector2(fltX, fltZ)
	print("[height_check] %d points over %.0f km square, snow line %.0f m" % [intAll, fltSize / 1000.0, fltSnow])
	print("[height_check] all ground: %.0f to %.0f m, %.0f%% above the snow line, steeper than 45 degrees %.0f%%, trees on %.1f%%, ice on %.1f%%" % [
		fltLow, fltHigh, 100.0 * intAllAbove / intAll, 100.0 * intSteep / intAll, 100.0 * intTrees / intAll, 100.0 * intIce / intAll])
	print("[height_check] valley floors (%.0f%% of ground): %.0f to %.0f m, %.0f%% above the snow line, %.0f%% more than 150 m below" % [
		100.0 * intFloor / intAll, fltFloorLow, fltFloorHigh, 100.0 * intFloorAbove / maxi(intFloor, 1), 100.0 * intFloorFarBelow / maxi(intFloor, 1)])
	print("[height_check] nearest valley floor to the origin: %.0f, %.0f at %.0f m" % [vc2Best.x, vc2Best.y, resSettings.height(vc2Best.x, vc2Best.y)])
	print("[height_check] nearest valley floor 100 m+ below the snow line: %.0f, %.0f at %.0f m" % [vc2BestLow.x, vc2BestLow.y, resSettings.height(vc2BestLow.x, vc2BestLow.y)])
	quit()
