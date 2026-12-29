class_name Regulars
extends RefCounted
## The regulars: a few people (and a dog) the player comes to recognise, whose stories go on from stop
## to stop. This keeps how far each story is; RegularScenes acts them out, without words.
##
## A story (DIC_STORIES) is a list of chapters. At each stop the Journey calls begin_call(), and at most one
## story that isn't waiting for something moves on by a chapter. "what" says how:
## - "platform": something happens on the platform; done once it has been seen to its end (finished()),
##   so a stop that's skipped early just leaves it for the next one;
## - "load": a parcel of theirs goes aboard; "unload": it gets to who it's for, wherever that is;
## - "on" and "off": the same for one of them as a passenger. A train without seats does without: "on"
##   is left out and "off" happens on the platform.
## After the last chapter they turn up now and then ("after"), and once every story is over and they have
## been seen INT_AFTERS times, all of it starts again.
##
## Kept in the saved journey, so Continue goes on from there, and beside it (user://journey_regulars.cfg) for
## the next journey: a parcel or passenger lost with the old one simply sets off again.
##
## To add a story: its people in DIC_PEOPLE (a ModelOverride id each, see tools/build_regulars.gd), its
## chapters in DIC_STORIES, and a function in RegularScenes for each new "scene".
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
## Stories going on at the same time.
const INT_AT_ONCE := 2
## How often the people of a finished story turn up when no other story does.
const FLT_AFTER_SHARE := 0.6
const INT_AFTERS := 8

## Off: no stories (for checks that count who gets on and off).
static var bolEnabled := true
## After a story, always and only this one's people (for the checks); empty: picked as usual.
static var strAfterOnly := ""

## Story -> the chapter it is at (its number of chapters: over).
var dicAt := {}
## The stories that moved on last, the latest at the end.
var arrTurns: Array[String] = []
var intAfters := 0
## What happens on the platform at this stop: {"story", "scene", "after" (bool)}, or {}.
var dicHere := {}

var _bolSeats := true


func _init() -> void:
	for strStory: String in DIC_STORIES:
		dicAt[strStory] = 0


# ------------------------------------------------------------------ keeping it

func get_save() -> Dictionary:
	return {"at": dicAt.duplicate(), "turns": arrTurns.duplicate(), "afters": intAfters}


func restore(dicSave: Dictionary) -> void:
	var dicRead: Dictionary = dicSave.get("at", {})
	for strStory: String in DIC_STORIES:
		dicAt[strStory] = clampi(int(dicRead.get(strStory, 0)), 0, _count(strStory))
	arrTurns.clear()
	for varStory: Variant in dicSave.get("turns", []):
		if DIC_STORIES.has(str(varStory)):
			arrTurns.append(str(varStory))
	intAfters = int(dicSave.get("afters", 0))


static func _file() -> String:
	return SaveGame.strPath.get_basename() + "_regulars.cfg"


## What the last journey left, for a new one (a check's journeys always start afresh).
func restore_last() -> void:
	var cfgFile := ConfigFile.new()
	if SaveGame.is_players_own() and SaveGame.load_file(cfgFile, _file()):
		restore(cfgFile.get_value("regulars", "stories", {}))


func keep() -> void:
	if not SaveGame.bolEnabled or not SaveGame.is_players_own():
		return
	var cfgFile := ConfigFile.new()
	cfgFile.set_value("regulars", "stories", get_save())
	var intErr := SaveGame.save_file(cfgFile, _file())
	if intErr != OK:
		push_warning("Regulars: could not save %s (%s)" % [_file(), error_string(intErr)])


# ------------------------------------------------------------------ at a stop

static func _count(strStory: String) -> int:
	return (DIC_STORIES[strStory].chapters as Array).size()


static func chapter(strStory: String, intAt: int) -> Dictionary:
	return DIC_STORIES[strStory].chapters[intAt]


## Which chapter (or "after") comes at this stop, if any. arrAboard: every passenger and parcel aboard;
## bolRoom: there's room for a parcel, bolSeat: for a passenger, bolSeats: the train has any at all.
## Returns {"story", "at", "what", "scene", ...} (a chapter, "what" as it goes on this train), or {}.
func begin_call(arrAboard: Array[Dictionary], bolRoom: bool, bolSeat: bool, bolSeats: bool, rngPick: RandomNumberGenerator) -> Dictionary:
	dicHere = {}
	_bolSeats = bolSeats
	if not bolEnabled:
		return {}
	var dicCarried := {}
	for dicItem: Dictionary in arrAboard:
		if dicItem.has("story"):
			dicCarried[str(dicItem.story)] = true
	var arrOpen: Array[String] = [] # The ones going on now.
	var arrOver: Array[String] = []
	for strStory: String in DIC_STORIES:
		if int(dicAt[strStory]) >= _count(strStory):
			arrOver.append(strStory)
		elif arrOpen.size() < INT_AT_ONCE:
			arrOpen.append(strStory)
	var arrReady: Array[Dictionary] = []
	for strStory: String in arrOpen:
		if dicCarried.has(strStory):
			continue # On its way: it comes when it comes.
		var dicNext := _next_chapter(strStory)
		if str(dicNext.what) == "load" and not bolRoom or str(dicNext.what) == "on" and not bolSeat:
			continue
		arrReady.append(dicNext)
	# The one that has waited longest.
	arrReady.sort_custom(func(dicA: Dictionary, dicB: Dictionary) -> bool: return arrTurns.rfind(str(dicA.story)) < arrTurns.rfind(str(dicB.story)))
	var dicPick := {}
	if not arrReady.is_empty():
		dicPick = arrReady[0]
	elif not arrOver.is_empty() and dicCarried.is_empty() and (strAfterOnly != "" or rngPick.randf() < FLT_AFTER_SHARE):
		var strStory := strAfterOnly if strAfterOnly != "" else arrOver[rngPick.randi() % arrOver.size()]
		dicPick = {"story": strStory, "at": _count(strStory), "what": "platform", "scene": str(DIC_STORIES[strStory].after)}
	if str(dicPick.get("what", "")) == "platform":
		dicHere = {"story": dicPick.story, "scene": dicPick.scene, "after": int(dicPick.at) >= _count(str(dicPick.story))}
	return dicPick


## The next chapter of a story that has nothing aboard. What went with an old journey sets off again.
func _next_chapter(strStory: String) -> Dictionary:
	var intAt := int(dicAt[strStory])
	var strWhat := str(chapter(strStory, intAt).what)
	if strWhat == "unload" or strWhat == "off" and _bolSeats:
		intAt -= 1
	elif strWhat == "on" and not _bolSeats:
		intAt += 1
	var dicNext := chapter(strStory, intAt).duplicate()
	if str(dicNext.what) == "off":
		dicNext["what"] = "platform"
	dicNext["story"] = strStory
	dicNext["at"] = intAt
	return dicNext


## The parcel or passenger a chapter sends off (without "from" and "to").
static func make_load(dicChapter: Dictionary) -> Dictionary:
	var dicLoad := {"story": dicChapter.story, "at": dicChapter.at}
	if str(dicChapter.what) == "load":
		dicLoad.merge({"kind": dicChapter.kind, "model": dicChapter.model, "for": DIC_PEOPLE[dicChapter["for"]].name})
	else:
		dicLoad.merge({"name": DIC_PEOPLE[dicChapter.who].name, "why": dicChapter.why, "met": true, "coat": 0})
		dicLoad.merge(look(str(dicChapter.who)))
	return dicLoad


## Someone's look, for PassengerLook.make().
static func look(strWho: String) -> Dictionary:
	return {"regular": strWho, "model": DIC_PEOPLE[strWho].model, "size": DIC_PEOPLE[strWho].size}


## The scene for a load with a story as it goes aboard or gets where it's going ("" for any other).
static func scene_of(dicItem: Dictionary, bolArrives: bool) -> String:
	var dicChapter := chapter_of(dicItem, bolArrives)
	return str(dicChapter.get("scene", ""))


static func chapter_of(dicItem: Dictionary, bolArrives: bool) -> Dictionary:
	var strStory := str(dicItem.get("story", ""))
	var intAt := int(dicItem.get("at", 0)) + (1 if bolArrives else 0)
	return chapter(strStory, intAt) if DIC_STORIES.has(strStory) and intAt < _count(strStory) else {}


## A load with a story went aboard or got off.
func step_taken(strWhat: String, dicItem: Dictionary) -> void:
	var strStory := str(dicItem.get("story", ""))
	if DIC_STORIES.has(strStory):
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
			for strStory: String in DIC_STORIES:
				dicAt[strStory] = 0
	else:
		var strStory := str(dicHere.story)
		var intAt := int(dicAt[strStory])
		if str(chapter(strStory, intAt).what) == "on":
			intAt += 1 # (Left out, on a train without seats.)
		_move_on(strStory, intAt + 1)
	dicHere = {}
	keep()


func _move_on(strStory: String, intTo: int) -> void:
	dicAt[strStory] = clampi(intTo, 0, _count(strStory))
	arrTurns.erase(strStory)
	arrTurns.append(strStory)
	print("[Regulars] %s: chapter %d of %d" % [strStory, int(dicAt[strStory]), _count(strStory)])


func _all_over() -> bool:
	for strStory: String in DIC_STORIES:
		if int(dicAt[strStory]) < _count(strStory):
			return false
	return true
