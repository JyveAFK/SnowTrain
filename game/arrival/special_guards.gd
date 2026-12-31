class_name SpecialGuards
extends RefCounted
## Who blows the whistle on special days: Santa before Christmas, a ghost for Halloween, a giant rabbit at Easter
## and six more. They stand in for the usual guard (people/guard) in the arrival scene.
##
## The days go by the date on the player's computer, not by the season of the journey. A day of its own (April
## Fools' Day) goes before a longer time it falls in (Easter), and New Year before Santa. The date is looked at
## afresh at every stop.
##
## Each is a ModelOverride id like people/guard (placeholders: tools/build_special_guards.gd), so your own models
## replace them. They need no animations; "idle" and "whistle" are the ones seen most.
##
## To try one on any day: Options > Conductor (strTry). It isn't saved: the next start goes by the date again.
##
## Drop it in: you don't; ArrivalScene asks today() at each stop. Another one: a line in DIC_GUARDS, its day in
## for_date(), its model in model_placeholders.cfg.

## "model": the ModelOverride id. "name": in the options. "says": what is over them in place of "Peeep!".
## "tall": m, for the camera and what's over their head. "extra": what goes on round them (GuardExtras).
const DIC_GUARDS: Dictionary = {
	"santa": {"model": "people/guard_santa", "name": "Santa", "says": "Ho ho ho!", "tall": 1.9},
	"new_year": {"model": "people/guard_new_year", "name": "New Year", "says": "Toooot!", "tall": 2.1, "extra": "fireworks"},
	"cupid": {"model": "people/guard_cupid", "name": "Cupid", "says": "Peeep!", "tall": 1.75, "extra": "hearts"},
	"leprechaun": {"model": "people/guard_leprechaun", "name": "Leprechaun", "says": "Peeep!", "tall": 1.55},
	"april_fool": {"model": "people/guard_april_fool", "name": "April Fools' dog", "says": "Woof!", "tall": 1.05},
	"rabbit": {"model": "people/guard_rabbit", "name": "Giant rabbit", "says": "Peeep!", "tall": 2.35},
	"pirate": {"model": "people/guard_pirate", "name": "Pirate", "says": "Arrr!", "tall": 1.9},
	"ghost": {"model": "people/guard_ghost", "name": "Ghost", "says": "Wooooo!", "tall": 1.85},
	"turkey": {"model": "people/guard_turkey", "name": "Giant turkey", "says": "Gobble gobble!", "tall": 2.07},
}
const DIC_USUAL: Dictionary = {"model": "people/guard", "says": "Peeep!", "tall": 1.75}
const STR_USUAL := "usual"

## Who comes whatever the date is: one of DIC_GUARDS, STR_USUAL, or "" to go by the date.
static var strTry := ""


## Who is on duty now: one of DIC_GUARDS, or "" for the usual guard.
static func today() -> String:
	if strTry == STR_USUAL:
		return ""
	if DIC_GUARDS.has(strTry):
		return strTry
	var dicNow := Time.get_date_dict_from_system()
	return for_date(int(dicNow.year), int(dicNow.month), int(dicNow.day))


## The table's line for one of them ("": the usual guard's).
static func about(strWho: String) -> Dictionary:
	return DIC_GUARDS.get(strWho, DIC_USUAL)


static func for_date(intYear: int, intMonth: int, intDay: int) -> String:
	match [intMonth, intDay]:
		[12, 31], [1, 1]:
			return "new_year"
		[2, 14]:
			return "cupid"
		[3, 17]:
			return "leprechaun"
		[4, 1]:
			return "april_fool"
		[9, 19]:
			return "pirate" # (Talk Like a Pirate Day.)
	if intMonth == 12 or (intMonth == 1 and intDay <= 6):
		return "santa"
	if intMonth == 10 and intDay >= 24:
		return "ghost"
	if intMonth == 11 and intDay == thanksgiving(intYear):
		return "turkey"
	var intFromEaster := _day_number(intYear, intMonth, intDay) - easter(intYear)
	if intFromEaster >= -2 and intFromEaster <= 1: # Good Friday to Easter Monday.
		return "rabbit"
	return ""


## The day in November of the American Thanksgiving: the fourth Thursday.
static func thanksgiving(intYear: int) -> int:
	var intFirst := posmod(_day_number(intYear, 11, 1) + 4, 7) # Weekday of the 1st, Sunday is 0 (1 January 1970 was a Thursday).
	return 22 + posmod(4 - intFirst, 7)


## Easter Sunday (the Western one), as days since 1970: the Gregorian computus.
static func easter(intYear: int) -> int:
	var intGolden := intYear % 19
	var intCentury := floori(intYear / 100.0)
	var intOfCentury := intYear % 100
	var intLeapFix := intCentury - floori(intCentury / 4.0) - floori((intCentury - floori((intCentury + 8) / 25.0) + 1) / 3.0)
	var intMoon := (19 * intGolden + intLeapFix + 15) % 30
	var intToSunday := (32 + 2 * (intCentury % 4) + 2 * floori(intOfCentury / 4.0) - intMoon - intOfCentury % 4) % 7
	var intLate := floori((intGolden + 11 * intMoon + 22 * intToSunday) / 451.0)
	var intSum := intMoon + intToSunday - 7 * intLate + 114
	return _day_number(intYear, floori(intSum / 31.0), intSum % 31 + 1)


static func _day_number(intYear: int, intMonth: int, intDay: int) -> int:
	return floori(Time.get_unix_time_from_datetime_dict({"year": intYear, "month": intMonth, "day": intDay, "hour": 0, "minute": 0, "second": 0}) / 86400.0)


# ------------------------------------------------------------------ the options card

static func option_names() -> Array[String]:
	var arrNames: Array[String] = ["By the date", "The usual one"]
	for strWho: String in DIC_GUARDS:
		arrNames.append(str(DIC_GUARDS[strWho].name))
	return arrNames


static func get_option() -> int:
	return 1 if strTry == STR_USUAL else DIC_GUARDS.keys().find(strTry) + 2 if DIC_GUARDS.has(strTry) else 0


static func pick_option(intI: int) -> void:
	strTry = "" if intI <= 0 else STR_USUAL if intI == 1 else str(DIC_GUARDS.keys()[intI - 2])
