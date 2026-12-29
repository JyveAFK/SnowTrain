class_name Regulars
extends RefCounted
## The regulars: a few people (and a dog) the player comes to recognise, whose stories go on from stop
## to stop. This keeps how far each story is; RegularScenes acts them out, without words.
##
## A story is a list of chapters: the first four are in DIC_STORIES here, the slow ones in SlowStories; dicStories
## has them all. At each stop the Journey calls begin_call(), and at most one story moves on by a chapter, so
## nothing is missed: none does where something of a story gets off or out of the van, and now and then
## (FLT_QUIET) it's an ordinary stop. "what" says how it moves on:
## - "platform": something happens on the platform; done once it has been seen to its end (finished()),
##   so a stop that's skipped early just leaves it for the next one;
## - "load": a parcel of theirs goes aboard; "unload": it gets to who it's for, wherever that is;
## - "on" and "off": the same for one of them as a passenger. A train without seats does without: "on"
##   is left out and "off" happens on the platform.
## Up to INT_AT_ONCE stories are under way at the same time, and INT_TIED_AT_ONCE more that are tied to a season or a
## time of day (so those needn't wait until the others are over), taking turns, each with INT_GAP stops or more between
## its chapters. A chapter can also have:
## - "season" (or an Array of them) and "time" ("dawn", "dusk", "night"): when it can happen. A story waiting for
##   that takes nobody's turn;
## - "soon": it comes at the very next stop; "later": that many stops go by first;
## - "needs": a story that has to be over first; "seats": it takes a train with carriages.
##
## After the last chapter they turn up now and then ("after"), and once every story that isn't tied to a season
## or a time of day is over and they have been seen INT_AFTERS times, those that are over start again.
##
## Kept in the saved journey, so Continue goes on from there, and beside it (user://journey_regulars.cfg, and journey_free_regulars.cfg) for
## the next journey: a parcel or passenger lost with the old one simply sets off again.
##
## To add a story: see SlowStories (no code needed).
##
## Drop it in: you don't; the Journey makes one. Only with arrival scenes on.

## Who they are: name (on the card and the route map), model and height (m).
const DIC_PEOPLE: Dictionary = {
	"barnaby": {"name": "Barnaby", "model": "people/barnaby", "size": 1.75},
	"marigold": {"name": "Marigold", "model": "people/marigold", "size": 1.7},
	"poppy": {"name": "Poppy", "model": "people/poppy", "size": 1.15},
	"biscuit": {"name": "Biscuit", "model": "people/biscuit", "size": 0.65},
	"juniper": {"name": "Juniper", "model": "people/juniper", "size": 1.7},
	"pemberton": {"name": "Mr Pemberton", "model": "people/pemberton", "size": 1.95},
	"felix": {"name": "Felix", "model": "people/felix", "size": 1.75},
	"clementine": {"name": "Clementine", "model": "people/clementine", "size": 1.6},
}
const DIC_STORIES: Dictionary = {
	"letters": {"after": "together", "chapters": [
		{"what": "load", "scene": "send letter", "kind": "letter", "model": "people/letter", "for": "marigold"},
		{"what": "unload", "scene": "read letter", "who": "marigold"},
		{"what": "on", "scene": "set off", "who": "marigold", "why": "to see who writes such letters"},
		{"what": "off", "scene": "reunion", "who": "marigold", "met_by": "barnaby"}]},
	"dog": {"after": "fetch", "chapters": [
		{"what": "platform", "scene": "lost dog"},
		{"what": "load", "scene": "found dog", "kind": "lost dog", "model": "people/biscuit", "for": "poppy"},
		{"what": "unload", "scene": "dog home", "who": "poppy"}]},
	"tea": {"after": "tea trolley", "chapters": [
		{"what": "platform", "scene": "a plan"},
		{"what": "load", "scene": "send teacups", "kind": "box of teacups", "model": "station/parcel", "for": "juniper"},
		{"what": "unload", "scene": "teacups", "who": "juniper"},
		{"what": "platform", "scene": "opening"}]},
	"band": {"after": "duet", "chapters": [
		{"what": "platform", "scene": "alone"},
		{"what": "on", "scene": "set off", "who": "felix", "why": "to play somewhere new"},
		{"what": "off", "scene": "reunion", "who": "felix", "met_by": "clementine"},
		{"what": "platform", "scene": "duet"}]},
}
## Stories going on at the same time, and besides those how many tied to a season or a time of day.
const INT_AT_ONCE := 3
const INT_TIED_AT_ONCE := 2
## Stops from one chapter of a story to its next, at least (2: one stop without it in between).
const INT_GAP := 2
## How many stops nothing happens at.
const FLT_QUIET := 0.15
## How often the people of a finished story turn up when no other story does.
const FLT_AFTER_SHARE := 0.5
const INT_AFTERS := 8

## Off: no stories (for checks that count who gets on and off).
static var bolEnabled := true
## After a story, always and only this one's people (for the checks); empty: picked as usual.
static var strAfterOnly := ""
## Only this story, a chapter at every stop, whatever the season and the hour (for the checks); empty: as usual.
static var strOnly := ""

## Everyone, and every story.
static var dicPeople: Dictionary = DIC_PEOPLE.merged(SlowStories.DIC_PEOPLE)
static var dicStories: Dictionary = DIC_STORIES.merged(SlowStories.DIC_STORIES)

## Story -> the chapter it is at (its number of chapters: over).
var dicAt := {}
## The stories that moved on last, the latest at the end.
var arrTurns: Array[String] = []
var intAfters := 0
## Stops so far, and story -> the stop it last moved on at.
var intStops := 0
var dicLast := {}
## What happens on the platform at this stop: {"story", "scene", "after" (bool), "chapter" (Dictionary)}, or {}.
var dicHere := {}

## The stories of the free ride, not of the career (Journey sets it: each has its own save).
var bolFree := false

var _bolSeats := true


func _init() -> void:
	for strStory: String in dicStories:
		dicAt[strStory] = 0


# ------------------------------------------------------------------ keeping it

func get_save() -> Dictionary:
	return {"at": dicAt.duplicate(), "turns": arrTurns.duplicate(), "afters": intAfters,
		"stops": intStops, "last": dicLast.duplicate()}


func restore(dicSave: Dictionary) -> void:
	var dicRead: Dictionary = dicSave.get("at", {})
	for strStory: String in dicStories:
		dicAt[strStory] = clampi(int(dicRead.get(strStory, 0)), 0, _count(strStory))
	arrTurns.clear()
	for varStory: Variant in dicSave.get("turns", []):
		if dicStories.has(str(varStory)):
			arrTurns.append(str(varStory))
	intAfters = int(dicSave.get("afters", 0))
	intStops = int(dicSave.get("stops", 0))
	dicLast.clear()
	var dicReadLast: Dictionary = dicSave.get("last", {})
	for strStory: String in dicStories:
		if dicReadLast.has(strStory):
			dicLast[strStory] = int(dicReadLast[strStory])


static func _file(bolOfFree: bool) -> String:
	return SaveGame.path(bolOfFree).get_basename() + "_regulars.cfg"


## What the last journey left, for a new one (a check's journeys always start afresh).
func restore_last() -> void:
	var cfgFile := ConfigFile.new()
	if not SaveGame.is_players_own():
		return
	# (The first free ride goes on from the career's stories, from when they shared them.)
	if SaveGame.load_file(cfgFile, _file(bolFree)) or (bolFree and SaveGame.load_file(cfgFile, _file(false))):
		restore(cfgFile.get_value("regulars", "stories", {}))


func keep() -> void:
	if not SaveGame.bolEnabled or not SaveGame.is_players_own():
		return
	var cfgFile := ConfigFile.new()
	cfgFile.set_value("regulars", "stories", get_save())
	var intErr := SaveGame.save_file(cfgFile, _file(bolFree))
	if intErr != OK:
		push_warning("Regulars: could not save %s (%s)" % [_file(bolFree), error_string(intErr)])


# ------------------------------------------------------------------ at a stop

static func _count(strStory: String) -> int:
	return (dicStories[strStory].chapters as Array).size()


static func chapter(strStory: String, intAt: int) -> Dictionary:
	return dicStories[strStory].chapters[intAt]


## Which chapter (or "after") comes at this stop, if any. arrAboard: every passenger and parcel aboard, intHere:
## this station; bolRoom: there's room for a parcel, bolSeat: for a passenger, bolSeats: the train has any at all.
## Returns {"story", "at", "what", "scene", ...} (a chapter, "what" as it goes on this train), or {}.
func begin_call(arrAboard: Array[Dictionary], intHere: int, bolRoom: bool, bolSeat: bool, bolSeats: bool, rngPick: RandomNumberGenerator) -> Dictionary:
	dicHere = {}
	_bolSeats = bolSeats
	if not bolEnabled:
		return {}
	intStops += 1
	var dicCarried := {}
	for dicItem: Dictionary in arrAboard:
		if dicItem.has("story"):
			dicCarried[str(dicItem.story)] = true
			if int(dicItem.get("to", intHere)) == intHere:
				return {} # That one moves on here: enough for one stop.
	var arrOver: Array[String] = []
	for strStory: String in dicStories:
		if int(dicAt[strStory]) >= _count(strStory) and _can_happen(dicStories[strStory].after):
			arrOver.append(strStory)
	var arrReady: Array[Dictionary] = []
	var bolSoon := false
	for strStory: String in _open_stories(dicCarried):
		if dicCarried.has(strStory):
			continue # On its way: it comes when it comes.
		var dicNext := _next_chapter(strStory)
		# (Only one story at a time has something aboard, or two could get there at the same stop.)
		var strWhat := str(dicNext.what)
		if strWhat == "load" and not (bolRoom and dicCarried.is_empty()) or strWhat == "on" and not (bolSeat and dicCarried.is_empty()):
			continue
		if strOnly == "" and intStops - int(dicLast.get(strStory, -1000)) < _gap(dicNext):
			continue
		if bool(dicNext.get("soon", false)) and not bolSoon:
			bolSoon = true
			arrReady.clear()
		if bool(dicNext.get("soon", false)) or not bolSoon:
			arrReady.append(dicNext)
	if strAfterOnly == "" and strOnly == "" and not bolSoon and rngPick.randf() < FLT_QUIET:
		return {}
	# The one that has waited longest.
	arrReady.sort_custom(func(dicA: Dictionary, dicB: Dictionary) -> bool: return arrTurns.rfind(str(dicA.story)) < arrTurns.rfind(str(dicB.story)))
	var dicPick := {}
	if not arrReady.is_empty() and strAfterOnly == "":
		dicPick = arrReady[0]
	elif strAfterOnly != "" or not arrOver.is_empty() and dicCarried.is_empty() and rngPick.randf() < FLT_AFTER_SHARE:
		var strStory := strAfterOnly if strAfterOnly != "" else arrOver[rngPick.randi() % arrOver.size()]
		dicPick = _as_chapter(dicStories[strStory].after)
		dicPick.merge({"story": strStory, "at": _count(strStory), "what": "platform"}, true)
	if str(dicPick.get("what", "")) == "platform":
		dicHere = {"story": dicPick.story, "scene": dicPick.scene, "after": int(dicPick.at) >= _count(str(dicPick.story)), "chapter": dicPick}
	return dicPick


static func _as_chapter(varAfter: Variant) -> Dictionary:
	return (varAfter as Dictionary).duplicate() if varAfter is Dictionary else {"scene": str(varAfter)}


## The stories under way: those begun first, then new ones, of those that can go on now.
func _open_stories(dicCarried: Dictionary) -> Array[String]:
	var arrOpen: Array[String] = []
	if strOnly != "":
		if int(dicAt[strOnly]) < _count(strOnly):
			arrOpen.append(strOnly)
		return arrOpen
	var intTied := 0
	var intOthers := 0
	for bolBegun: bool in [true, false]:
		for strStory: String in dicStories:
			var intAt := int(dicAt[strStory])
			if intAt >= _count(strStory) or (intAt > 0 or dicCarried.has(strStory)) != bolBegun:
				continue
			if not dicCarried.has(strStory) and not _can_happen(_next_chapter(strStory)):
				continue
			if is_tied(strStory):
				intTied += 1
				if intTied > INT_TIED_AT_ONCE:
					continue
			else:
				intOthers += 1
				if intOthers > INT_AT_ONCE:
					continue
			arrOpen.append(strStory)
	return arrOpen


## True when a chapter's season and time of day are now, and what it needs is there.
func _can_happen(varChapter: Variant) -> bool:
	if strOnly != "" or strAfterOnly != "" or not varChapter is Dictionary:
		return true
	var dicChapter: Dictionary = varChapter
	if dicChapter.has("season"):
		var arrSeasons: Array = dicChapter.season if dicChapter.season is Array else [dicChapter.season]
		if int(GameSettings.enmSeason) not in arrSeasons:
			return false
	if dicChapter.has("time") and time_of_day() != str(dicChapter.time):
		return false
	if dicChapter.has("needs") and int(dicAt[str(dicChapter.needs)]) < _count(str(dicChapter.needs)):
		return false
	return _bolSeats or not bool(dicChapter.get("seats", false))


## Tied to a season or a time of day, by any of its chapters.
static func is_tied(strStory: String) -> bool:
	return (dicStories[strStory].chapters as Array).any(func(dicChapter: Dictionary) -> bool: return dicChapter.has("season") or dicChapter.has("time"))


## "dawn", "day", "dusk" or "night" now, by the season's sunrise and sunset.
static func time_of_day() -> String:
	var dicSeason := Seasons.look(GameSettings.enmSeason)
	var fltHour := GameSettings.fltHourShown
	if fltHour < float(dicSeason.sunrise) - 1.0 or fltHour > float(dicSeason.sunset) + 1.0:
		return "night"
	if fltHour < float(dicSeason.sunrise) + 2.5:
		return "dawn"
	return "day" if fltHour < float(dicSeason.sunset) - 2.0 else "dusk"


static func _gap(dicChapter: Dictionary) -> int:
	return 1 if bool(dicChapter.get("soon", false)) else maxi(INT_GAP, int(dicChapter.get("later", 0)))


## True while the puppy is riding in the engine (StowawayTail).
func is_stowaway_aboard() -> bool:
	var intAt := int(dicAt["puppy"])
	return intAt > 0 and intAt < _count("puppy") and bool(chapter("puppy", intAt).get("stowaway", false))


## The next chapter of a story that has nothing aboard. What went with an old journey sets off again.
func _next_chapter(strStory: String) -> Dictionary:
	var intAt := int(dicAt[strStory])
	var strWhat := _what(strStory, intAt)
	if strWhat == "unload" or strWhat == "off" and _bolSeats:
		intAt -= 1
	elif strWhat == "on" and not _bolSeats:
		intAt += 1
	var dicNext := chapter(strStory, intAt).duplicate()
	dicNext["what"] = _what(strStory, intAt)
	if str(dicNext.what) == "off":
		dicNext["what"] = "platform"
	dicNext["story"] = strStory
	dicNext["at"] = intAt
	return dicNext


## How a chapter moves on ("platform" when it doesn't say).
static func _what(strStory: String, intAt: int) -> String:
	return str(chapter(strStory, intAt).get("what", "platform"))


## The parcel or passenger a chapter sends off (without "from" and "to").
static func make_load(dicChapter: Dictionary) -> Dictionary:
	var dicLoad := {"story": dicChapter.story, "at": dicChapter.at}
	if str(dicChapter.what) == "load":
		dicLoad.merge({"kind": dicChapter.kind, "model": dicChapter.model, "for": dicPeople[dicChapter["for"]].name})
	else:
		dicLoad.merge({"name": dicPeople[dicChapter.who].name, "why": dicChapter.why, "met": true, "coat": 0})
		dicLoad.merge(look(str(dicChapter.who)))
	return dicLoad


## Someone's look, for PassengerLook.make().
static func look(strWho: String) -> Dictionary:
	return {"regular": strWho, "model": dicPeople[strWho].model, "size": dicPeople[strWho].size}


## The scene for a load with a story as it goes aboard or gets where it's going ("" for any other).
static func scene_of(dicItem: Dictionary, bolArrives: bool) -> String:
	var dicChapter := chapter_of(dicItem, bolArrives)
	return str(dicChapter.get("scene", ""))


static func chapter_of(dicItem: Dictionary, bolArrives: bool) -> Dictionary:
	var strStory := str(dicItem.get("story", ""))
	var intAt := int(dicItem.get("at", 0)) + (1 if bolArrives else 0)
	return chapter(strStory, intAt) if dicStories.has(strStory) and intAt < _count(strStory) else {}


## A load with a story went aboard or got off.
func step_taken(strWhat: String, dicItem: Dictionary) -> void:
	var strStory := str(dicItem.get("story", ""))
	if dicStories.has(strStory):
		_move_on(strStory, int(dicItem.get("at", 0)) + (2 if strWhat == "off" or strWhat == "unload" else 1))


## What happened on the platform here got to its end.
func finished() -> void:
	if dicHere.is_empty():
		return
	if bool(dicHere.after):
		intAfters += 1
		if intAfters >= INT_AFTERS and _all_over():
			intAfters = 0
			arrTurns.clear()
			for strStory: String in dicStories:
				if int(dicAt[strStory]) >= _count(strStory):
					dicAt[strStory] = 0
	else:
		var strStory := str(dicHere.story)
		var intAt := int(dicAt[strStory])
		if _what(strStory, intAt) == "on":
			intAt += 1 # (Left out, on a train without seats.)
		_move_on(strStory, intAt + 1)
	dicHere = {}
	keep()


func _move_on(strStory: String, intTo: int) -> void:
	dicAt[strStory] = clampi(intTo, 0, _count(strStory))
	arrTurns.erase(strStory)
	arrTurns.append(strStory)
	dicLast[strStory] = intStops
	print("[Regulars] %s: chapter %d of %d" % [strStory, int(dicAt[strStory]), _count(strStory)])


func _all_over() -> bool:
	for strStory: String in dicStories:
		if int(dicAt[strStory]) < _count(strStory) and not is_tied(strStory):
			return false
	return true
