class_name KeyHints
extends RefCounted
## Which of the HUD's small key hints (Esc, M, C, Tab, W, S, X, F, A / D) have done their job.
## Each is drawn until its key or its control has been used once, then stays away in later
## rides too (user://key_hints.cfg, a file of its own so using a key never saves the settings).
## "Show the key hints again" on the options card brings them all back.
##
## Drop it in: nothing to add, all static. Draw a hint only while `is_wanted("W")`, and call
## `used("W")` when its key or control is used.

const STR_PATH := "user://key_hints.cfg"

static var _dicUsed: Dictionary = {}
static var _bolLoaded := false


## True until that key (or its control) has been used.
static func is_wanted(strKey: String) -> bool:
	_load()
	return not _dicUsed.has(strKey)


## Notes that a key or its control was used: its hint goes.
static func used(strKey: String) -> void:
	if not is_wanted(strKey):
		return
	_dicUsed[strKey] = true
	_save()


## True once any hint has gone (there is something to bring back).
static func has_used() -> bool:
	_load()
	return not _dicUsed.is_empty()


## Shows every hint again.
static func reset() -> void:
	_load()
	_dicUsed.clear()
	_save()


static func _load() -> void:
	if _bolLoaded:
		return
	_bolLoaded = true
	var cfgFile := ConfigFile.new()
	if not SaveGame.bolEnabled or cfgFile.load(STR_PATH) != OK:
		return
	for strKey: String in cfgFile.get_value("hints", "used", PackedStringArray()) as PackedStringArray:
		_dicUsed[strKey] = true


## (Tools that switch SaveGame off leave this file alone too.)
static func _save() -> void:
	if not SaveGame.bolEnabled:
		return
	var cfgFile := ConfigFile.new()
	cfgFile.set_value("hints", "used", PackedStringArray(_dicUsed.keys()))
	var intErr := cfgFile.save(STR_PATH)
	if intErr != OK:
		push_warning("KeyHints: could not save %s (%s)" % [STR_PATH, error_string(intErr)])
