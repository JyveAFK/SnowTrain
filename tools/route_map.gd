extends SceneTree
## Draws the planned railway line over a shaded height map of the mountains, to see where it
## goes: snow white above the snow line, green-brown below, valley floors tinted blue, the
## line red where it is in a cutting or on an embankment deeper than 12 m, black elsewhere.
## godot --headless --path . -s tools/route_map.gd [-- --km=30 --seed=1 --px=1600 --out=PATH]

func _init() -> void:
	_run()


func _run() -> void:
	var fltKm := 30.0
	var intSeed := 1
	var intPx := 1600
	var strOut := "user://route_map.png"
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--km="):
			fltKm = float(strArg.trim_prefix("--km="))
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--px="):
			intPx = int(strArg.trim_prefix("--px="))
		if strArg.begins_with("--out="):
			strOut = strArg.trim_prefix("--out=")
	var resSettings: SnowMountainSettings = load("res://game/mountains.tres")
	await resSettings.prepare()
	var objRoute := Railway.make_route(resSettings, intSeed, Vector2.ZERO)
	while objRoute.get_length() < fltKm * 1000.0:
		objRoute.plan_step()
	# Bounds of the line plus a margin.
	var vc2Min := Vector2(INF, INF)
	var vc2Max := Vector2(-INF, -INF)
	var fltS := 0.0
	while fltS < objRoute.get_length():
		var vc3P := objRoute.sample_point(fltS)
		vc2Min = vc2Min.min(Vector2(vc3P.x, vc3P.z))
		vc2Max = vc2Max.max(Vector2(vc3P.x, vc3P.z))
		fltS += 50.0
	vc2Min -= Vector2(1500.0, 1500.0)
	vc2Max += Vector2(1500.0, 1500.0)
	var fltSpan := maxf(vc2Max.x - vc2Min.x, vc2Max.y - vc2Min.y)
	var fltPx := fltSpan / float(intPx)
	print("[route_map] %.1f km square, %.1f m per pixel" % [fltSpan / 1000.0, fltPx])
	var imgMap := Image.create(intPx, intPx, false, Image.FORMAT_RGB8)
	var vc3Light := Vector3(-1.0, 1.5, -0.6).normalized()
	for intY: int in intPx:
		if intY % 200 == 0:
			print("[route_map] shading %d%%" % floori(intY * 100.0 / intPx))
		for intX: int in intPx:
			var fltX := vc2Min.x + float(intX) * fltPx
			var fltZ := vc2Min.y + float(intY) * fltPx
			var fltH := resSettings.natural_height(fltX, fltZ)
			var fltHx := resSettings.natural_height(fltX + fltPx, fltZ)
			var fltHz := resSettings.natural_height(fltX, fltZ + fltPx)
			var vc3N := Vector3(fltH - fltHx, fltPx, fltH - fltHz).normalized()
			var fltShade := clampf(vc3N.dot(vc3Light), 0.15, 1.0)
			var colBase := Color(0.95, 0.96, 1.0) if fltH > resSettings.snow_line else Color(0.55, 0.6, 0.4)
			colBase = colBase.lerp(Color(0.55, 0.7, 1.0), 0.5 * (1.0 - resSettings.valley_side(fltX, fltZ)))
			imgMap.set_pixel(intX, intY, colBase * fltShade)
	fltS = 0.0
	while fltS < objRoute.get_length():
		var vc3P := objRoute.sample_point(fltS)
		var colLine := Color(0.85, 0.05, 0.05) if absf(objRoute.cut_at(fltS)) > 12.0 else Color(0.05, 0.05, 0.05)
		var intX := int((vc3P.x - vc2Min.x) / fltPx)
		var intY := int((vc3P.z - vc2Min.y) / fltPx)
		for intDy: int in range(-1, 2):
			for intDx: int in range(-1, 2):
				if intX + intDx >= 0 and intX + intDx < intPx and intY + intDy >= 0 and intY + intDy < intPx:
					imgMap.set_pixel(intX + intDx, intY + intDy, colLine)
		fltS += fltPx * 0.5
	imgMap.save_png(strOut)
	print("[route_map] saved %s" % ProjectSettings.globalize_path(strOut))
	quit()
