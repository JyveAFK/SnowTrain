class_name SaveGame
extends RefCounted
## The journey so far, kept in user://journey.cfg: the seed and type of mountains (they make
## the line and its stations), the last station the train stopped at and which way it was
## facing, the passengers and parcels aboard, what has been delivered, and how often each
## station has been called at. Written each time the train finishes calling at a station
## (and when a new journey starts), so the game carries on from the last station.
##
## Drop it in: nothing to add; the Journey node writes it, the title screen and the main
## scene read it. Static, no autoload.

const INT_VERSION := 1
const STR_PLAYERS := "user://journey.cfg"
## Added to a file's name while a new one is written beside it (save_file()).
const STR_NEW := ".new"

## Where the journey is kept (the checks in tools/ point it at a file of their own).
static var strPath: String = STR_PLAYERS

## Off: nothing is written (the headless tools turn it off so they never touch your journey).
static var bolEnabled: bool = true


## False while a check keeps a journey in a file of its own.
static func is_players_own() -> bool:
	return strPath == STR_PLAYERS


static func exists() -> bool:
	return FileAccess.file_exists(strPath) or FileAccess.file_exists(strPath + STR_NEW)


## The saved journey, or an empty dictionary when there is none (or it can't be read).
## Keys: seed, mountains, season (Seasons.Season; missing in older ones), station, direction, passengers (Array of {from, to}), parcels
## (Array of {to, kind}), delivered_passengers, delivered_parcels, visits ({index: count}),
## missed, regulars (Regulars.get_save()), points and career (Career.snapshot(); {} or missing: a free ride), line (Railway.get_line(): the planner's choices, so Continue lays the line fast),
## saved_at (text).
static func read() -> Dictionary:
	var cfgFile := ConfigFile.new()
	if not load_file(cfgFile, strPath):
		return {}
	if int(cfgFile.get_value("journey", "version", 0)) != INT_VERSION:
		return {}
	var dicOut := {}
	for strKey: String in cfgFile.get_section_keys("journey"):
		dicOut[strKey] = cfgFile.get_value("journey", strKey)
	if not dicOut.has("seed") or not dicOut.has("station"):
		return {}
	return dicOut


## Forgets the saved journey (its career finished it).
static func clear() -> void:
	if not bolEnabled:
		return
	for strOld: String in [strPath, strPath + STR_NEW]:
		if FileAccess.file_exists(strOld):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(strOld))


static func write(dicJourney: Dictionary) -> void:
	if not bolEnabled:
		return
	var cfgFile := ConfigFile.new()
	cfgFile.set_value("journey", "version", INT_VERSION)
	for strKey: String in dicJourney:
		cfgFile.set_value("journey", strKey, dicJourney[strKey])
	cfgFile.set_value("journey", "saved_at", Time.get_datetime_string_from_system(false, true))
	var intErr := save_file(cfgFile, strPath)
	if intErr != OK:
		push_warning("SaveGame: could not save %s (%s)" % [strPath, error_string(intErr)])


## Saves a file so that a crash part way never loses the last one: written beside it first,
## read back, and only then put in its place.
static func save_file(cfgFile: ConfigFile, strFile: String) -> Error:
	var strNew := strFile + STR_NEW
	var intErr := cfgFile.save(strNew)
	if intErr != OK:
		return intErr
	if FileAccess.get_file_as_string(strNew) != cfgFile.encode_to_text():
		return ERR_FILE_CORRUPT # (A full disk, say.) The last one stays.
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(strNew), ProjectSettings.globalize_path(strFile))


## Reads a file save_file() wrote, or the new one beside it when the game stopped just before
## that took its place. False when neither can be read.
static func load_file(cfgFile: ConfigFile, strFile: String) -> bool:
	for strTry: String in [strFile, strFile + STR_NEW]:
		cfgFile.clear()
		if FileAccess.file_exists(strTry) and cfgFile.load(strTry) == OK and not cfgFile.get_sections().is_empty():
			return true
	return false


## A line for the title screen: "Snowbrook (seed 3, Alpine)".
static func describe(dicJourney: Dictionary) -> String:
	if dicJourney.is_empty():
		return ""
	var intType := clampi(int(dicJourney.get("mountains", 1)), 0, GameSettings.ARR_MOUNTAIN_NAMES.size() - 1)
	return "%s (seed %d, %s)" % [RailStation.make_name(int(dicJourney.seed), int(dicJourney.station)), int(dicJourney.seed),
		GameSettings.ARR_MOUNTAIN_NAMES[intType].get_slice(":", 0)]
