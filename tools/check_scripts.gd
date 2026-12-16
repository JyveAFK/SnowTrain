extends SceneTree
## Loads every script and shader in the project (skipping .godot/) to catch parse and
## compile errors without opening the editor. Prints each one and a summary; exits with
## code 1 if any failed.
## godot --headless --path . -s tools/check_scripts.gd

const ARR_EXTENSIONS: Array[String] = ["gd", "gdshader"]


func _init() -> void:
	var arrFiles: Array[String] = []
	_collect("res://", arrFiles)
	var intFailed := 0
	for strPath: String in arrFiles:
		var resLoaded: Resource = load(strPath)
		var bolOk := resLoaded != null
		if bolOk and resLoaded is GDScript:
			bolOk = (resLoaded as GDScript).can_instantiate() or (resLoaded as GDScript).is_abstract()
		print("[check_scripts] %s %s" % ["ok  " if bolOk else "FAIL", strPath])
		if not bolOk:
			intFailed += 1
	print("[check_scripts] %d checked, %d failed" % [arrFiles.size(), intFailed])
	quit(1 if intFailed > 0 else 0)


func _collect(strDir: String, arrFiles: Array[String]) -> void:
	for strName: String in DirAccess.get_directories_at(strDir):
		if not strName.begins_with("."):
			_collect(strDir.path_join(strName), arrFiles)
	for strName: String in DirAccess.get_files_at(strDir):
		if strName.get_extension() in ARR_EXTENSIONS:
			arrFiles.append(strDir.path_join(strName))
