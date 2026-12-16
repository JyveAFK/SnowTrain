extends SceneTree
## Saves the snow-laden conifer (SnowyTree.build_mesh()) to game/snowy_tree.tres.
## godot --headless --path . -s tools/build_tree.gd

const STR_PATH := "res://game/snowy_tree.tres"


func _init() -> void:
	var mshTree := SnowyTree.build_mesh()
	var intErr := ResourceSaver.save(mshTree, STR_PATH)
	print("[build_tree] %s: %s" % [STR_PATH, "saved" if intErr == OK else error_string(intErr)])
	quit(0 if intErr == OK else 1)
