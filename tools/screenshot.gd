extends SceneTree
## Renders test shots of game/main.tscn to user://shots (or --out=DIR). Needs a display:
## godot --path . -s tools/screenshot.gd
## "-- --view=name:x:y:z:pitch:yaw" renders your own views (world position, degrees;
## repeatable; a negative y means "this many metres above the ground").
## "--quick" builds less detail, for a fast look.

var arrShots: Array = [
	["valley", Vector3(0, -30, 0), Vector3(-6, 30, 0)],
	["valley_back", Vector3(0, -30, 0), Vector3(-6, 210, 0)],
	["overview", Vector3(-2500, 3400, 2500), Vector3(-28, -45, 0)],
	["low_valley", Vector3(0, -20, 0), Vector3(-4, 120, 0)],
]


func _init() -> void:
	_run()


func _run() -> void:
	var nodScene: Node = load("res://game/main.tscn").instantiate()
	root.add_child(nodScene)
	var nodTerrain: NoiseTerrain = nodScene.get_node("NoiseTerrain")
	var nodCamera: Camera3D = nodScene.get_node("FlyCamera")
	nodCamera.set_process(false)
	nodCamera.set_process_unhandled_input(false)
	var strOut := "user://shots"
	var arrCustom: Array = []
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--view="):
			var arrV := strArg.trim_prefix("--view=").split(":")
			arrCustom.append([arrV[0], Vector3(float(arrV[1]), float(arrV[2]), float(arrV[3])), Vector3(float(arrV[4]), float(arrV[5]), 0.0)])
		if strArg.begins_with("--out="):
			strOut = strArg.trim_prefix("--out=")
		if strArg == "--quick":
			nodTerrain.view_cells = 3
			nodTerrain.max_lod = 4
			nodTerrain.tree_grid = 16
	if not arrCustom.is_empty():
		arrShots = arrCustom
	DirAccess.make_dir_recursive_absolute(strOut)
	for intI: int in 5:
		await process_frame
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
		while nodTerrain.is_loading():
			await process_frame
		for intI: int in 30:
			await process_frame
		var imgShot := root.get_texture().get_image()
		var strPath := "%s/%s.png" % [strOut, arrShot[0]]
		imgShot.save_png(strPath)
		print("[screenshot] %s: %d cells, loaded in %.1f s -> %s" % [arrShot[0], nodTerrain.get_cell_count(), (Time.get_ticks_msec() - intStart) / 1000.0, ProjectSettings.globalize_path(strPath)])
	quit()
