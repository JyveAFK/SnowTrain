@tool
extends EditorPlugin
## Puts res://credits.txt into every exported game. Godot leaves .txt files out of exports, and
## without it the About screen (AboutMenu) of an exported game has no credits of ours.
##
## Drop it in: enable CreditsExport in Project Settings > Plugins (it is); nothing else to set.

var _expCredits: EditorExportPlugin = null


func _enter_tree() -> void:
	_expCredits = CreditsExportFiles.new()
	add_export_plugin(_expCredits)


func _exit_tree() -> void:
	if _expCredits != null:
		remove_export_plugin(_expCredits)
		_expCredits = null


class CreditsExportFiles:
	extends EditorExportPlugin

	func _get_name() -> String:
		return "CreditsExport"

	func _export_begin(_strFeatures: PackedStringArray, _bolDebug: bool, _strPath: String, _intFlags: int) -> void:
		if FileAccess.file_exists(AboutMenu.STR_CREDITS_PATH):
			add_file(AboutMenu.STR_CREDITS_PATH, FileAccess.get_file_as_bytes(AboutMenu.STR_CREDITS_PATH), false)
		else:
			push_warning("CreditsExport: %s is missing, so the game goes out without its credits." % AboutMenu.STR_CREDITS_PATH)
