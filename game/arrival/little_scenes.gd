class_name LittleScenes
extends RefCounted
## The little wordless stories on the platform during an arrival scene, told with movement, the
## PersonMoves animations and small icons. pick() chooses a few for each stop, by who gets off and on,
## what comes out of the van and the season, and not the ones of the last stops:
##
## - "child": a child runs to whoever they're meeting; "gift": the one who meets them has something
##   of the season behind their back;
## - "late": someone comes running out of the station house when everybody else is aboard;
## - "goodbye": a friend sees someone off with a hug;
## - "lost bag": someone leaves their case behind, and someone else runs after them with it;
## - "share": a child comes to see what was in the parcel;
## - "play": two children with snowballs (winter), bubbles (spring), a ball (summer) or leaves (autumn);
## - "chat": two people talking; "bench": someone dozing on a bench until the whistle.
##
## Besides those, some of the people who get off (and the friends of those who left) stay and wave while
## the train pulls out: see_off().
##
## The ones with passengers and parcels take the place of what ArrivalScene has them do otherwise: it asks
## role_of() for each. The others are bystanders, put where there is room by add_bystanders().
##
## To add one: a name in DIC_WEIGHTS, when it can happen in pick(), and a function that queues things on
## Walkers (Walker.show_icon() for the pictures in game/arrival/icons/) and calls the stage's film().
##
## Drop it in: you don't; ArrivalScene makes one for each stop.

## How often each is picked, next to the others.
const DIC_WEIGHTS: Dictionary = {"child": 1.2, "gift": 1.0, "late": 0.8, "goodbye": 1.0, "lost bag": 0.9, "share": 1.0, "play": 1.2, "chat": 0.8, "bench": 0.6}
const ARR_BYSTANDERS: Array[String] = ["play", "chat", "bench"]
const INT_MOST := 3 # At one stop.
const INT_MOST_BUSY := 2 # The same with a crowd of more than INT_CROWD.
const INT_CROWD := 14
const INT_REMEMBERED := 4 # The last ones shown, that don't come round again yet.
const FLT_STAY_SHARE := 0.4 # Of the people who get off: these stay and wave.
const INT_STAY_MOST := 4
const FLT_PAST := 0.85 # m of room round whoever stands about, so the others can get past.
const FLT_HOUSE := 6.5 # m from the platform's middle that is kept free of them.
const FLT_GONE := 60.0 # m away the train is when they stop waving.
const FLT_AGAIN := 26.0 # s between looks at the same bystanders.
const STR_SUITCASE := "people/suitcase"
## What a season's present is, what two children play with and what people talk about (icons).
const DIC_GIFTS: Dictionary = {Seasons.Season.WINTER: "cargo/mince_pies", Seasons.Season.SPRING: "cargo/daffodils",
	Seasons.Season.SUMMER: "cargo/strawberries", Seasons.Season.AUTUMN: "cargo/chestnuts"}
const DIC_TALK: Dictionary = {Seasons.Season.WINTER: "snowflake", Seasons.Season.SPRING: "flower", Seasons.Season.SUMMER: "sun", Seasons.Season.AUTUMN: "leaf"}
## The icon for what's in a parcel (a heart for the rest).
const DIC_PARCEL_ICONS: Dictionary = {"cargo/fir_tree": "star", "cargo/cider": "cup", "cargo/daffodils": "flower", "cargo/seedlings": "flower"}

## The last ones shown, over all stops.
static var arrLately: Array[String] = []
## Only these, whenever they can happen (for the checks); empty: picked as usual.
static var arrOnly: Array[String] = []

## The ones picked for this stop, and those that got to their end (or are going round and round).
var arrPicked: Array[String] = []
var arrDone: Array[String] = []

var _nodStage: ArrivalScene
var _nodStation: Station
var _nodTrain: Train
var _nodCast: Node3D
var _objCrowd: PlatformCrowd
var _rngPick := RandomNumberGenerator.new()
var _dicRoles := {} # Passenger or parcel (Dictionary) -> the one it's in.
var _arrStaying: Array[Walker] = []
var _fltPace := 1.0


func setup(nodStage: ArrivalScene, nodStation: Station, nodCast: Node3D, objCrowd: PlatformCrowd, intSeed: int) -> void:
	_nodStage = nodStage
	_nodStation = nodStation
	_nodTrain = nodStage.nodTrain
	_nodCast = nodCast
	_objCrowd = objCrowd
	_fltPace = nodStage.fltPace
	_rngPick.seed = hash(Vector2i(intSeed, GameSettings.intWorldSeed)) # (Not the same first stop on every line.)


## Chooses what happens at this stop, from the steps the Journey has for it.
func pick(arrSteps: Array[Dictionary]) -> void:
	var dicWho := {} # Which one -> the passengers or parcels it could be about.
	var intPeople := 0
	var bolStory := not _nodStage.nodJourney.objRegulars.dicHere.is_empty()
	for dicStep: Dictionary in arrSteps:
		if (dicStep.item as Dictionary).has("story"):
			bolStory = true # (Those have their own, see Regulars.)
			intPeople += 1
			continue
		match str(dicStep.what):
			"off":
				intPeople += 1
				for strOne: String in (["child", "gift"] if bool((dicStep.item as Dictionary).get("met", false)) else ["lost bag"]):
					_could(dicWho, strOne, dicStep.item)
			"on":
				intPeople += 1
				_could(dicWho, "late", dicStep.item)
				_could(dicWho, "goodbye", dicStep.item)
			"unload":
				_could(dicWho, "share", dicStep.item)
	if arrSteps.size() < 2:
		dicWho.erase("late") # Nobody else to be later than.
	if not _nodStation.objStation.is_cargo_only():
		for strOne: String in ARR_BYSTANDERS:
			dicWho[strOne] = []
	if (_nodStage.nodJourney.objRegulars.dicHere.get("chapter", {}) as Dictionary).has("beats"):
		for strOne: String in ARR_BYSTANDERS + (["late"] as Array[String]):
			dicWho.erase(strOne) # (A slow story has the platform, and the camera, to itself.)
	for strOne: String in dicWho.keys():
		if not arrOnly.is_empty() and strOne not in arrOnly or arrOnly.is_empty() and strOne in arrLately:
			dicWho.erase(strOne)
	var intMost := INT_MOST if intPeople <= INT_CROWD and not bolStory else INT_MOST_BUSY
	while not dicWho.is_empty() and arrPicked.size() < intMost:
		var strPick := _pick_one(dicWho.keys())
		var arrItems: Array = (dicWho[strPick] as Array).filter(func(dicItem: Dictionary) -> bool: return not _dicRoles.has(dicItem))
		dicWho.erase(strPick)
		if strPick not in ARR_BYSTANDERS:
			if arrItems.is_empty():
				continue
			_dicRoles[arrItems[_rngPick.randi() % arrItems.size()]] = strPick
		arrPicked.append(strPick)
	arrLately.append_array(arrPicked)
	while arrLately.size() > INT_REMEMBERED:
		arrLately.pop_front()


static func _could(dicWho: Dictionary, strOne: String, dicItem: Dictionary) -> void:
	if not dicWho.has(strOne):
		dicWho[strOne] = []
	(dicWho[strOne] as Array).append(dicItem)


func _pick_one(arrFrom: Array) -> String:
	var fltAll := 0.0
	for strOne: String in arrFrom:
		fltAll += float(DIC_WEIGHTS[strOne])
	var fltRoll := _rngPick.randf() * fltAll
	for strOne: String in arrFrom:
		fltRoll -= float(DIC_WEIGHTS[strOne])
		if fltRoll < 0.0:
			return strOne
	return arrFrom[-1]


## Which little scene a passenger or parcel is in ("" for none).
func role_of(dicItem: Dictionary) -> String:
	return str(_dicRoles.get(dicItem, ""))


func _finished(strOne: String) -> void:
	if not arrDone.has(strOne):
		arrDone.append(strOne)


# ------------------------------------------------------------------ waving the train off

## True for some of the people who get off: they stay to wave.
func wants_to_stay() -> bool:
	return _arrStaying.is_empty() or _arrStaying.size() < INT_STAY_MOST and _rngPick.randf() < FLT_STAY_SHARE


## objWho finds a spot on the platform, watches the train, waves while it pulls out, then goes home.
func see_off(objWho: Walker) -> void:
	_arrStaying.append(objWho)
	var vc2At := _objCrowd.clear_spot(Vector2(off_the_house(objWho.vc2Place.x + _rngPick.randf_range(-2.0, 2.0)), _rngPick.randf_range(3.9, 4.6)), FLT_PAST)
	_objCrowd.keep_spot(vc2At, 0.35)
	objWho.then(func() -> void: objWho.bolStays = true).walk_to(_objCrowd.to_point(vc2At), "", 0.12) \
		.watch(_nearest_carriage.bind(objWho), func() -> String: return "wave" if _is_leaving() else "idle",
			func() -> bool: return _nearest_carriage(objWho).distance_to(objWho.position) > FLT_GONE)
	_nodStage.go_indoors(objWho, _rngPick.randf_range(-0.4, 0.4))


## Not in front of the station house, where everybody goes in and out between the canopy's posts.
func off_the_house(fltAlong: float) -> float:
	var fltFrom := fltAlong - _nodStation.objStation.get_middle()
	return fltAlong if absf(fltFrom) > FLT_HOUSE else fltAlong - fltFrom + (FLT_HOUSE if fltFrom > 0.0 else -FLT_HOUSE) + fltFrom * 0.3


## The people waving now (or about to), for the cameras.
func get_staying() -> Array[Walker]:
	var arrHere: Array[Walker] = []
	for varWho: Variant in _arrStaying:
		if is_instance_valid(varWho):
			arrHere.append(varWho as Walker)
	_arrStaying = arrHere
	return arrHere


func _is_leaving() -> bool:
	return _nodTrain.get_speed() > 0.1 or _nodStage.is_whistling()


## The carriage nearest to someone (station-local).
func _nearest_carriage(objWho: Walker) -> Vector3:
	var vc3Best := Vector3.INF
	for objCar: TrainCar in _nodTrain.arrCars:
		var vc3Car := _nodStation.to_local(objCar.global_position)
		if vc3Best == Vector3.INF or vc3Car.distance_squared_to(objWho.position) < vc3Best.distance_squared_to(objWho.position):
			vc3Best = vc3Car
	return vc3Best


# ------------------------------------------------------------------ meeting someone

## Who comes to meet a passenger in "child": a child.
func child_like(dicLook: Dictionary) -> Dictionary:
	var dicChild := dicLook.duplicate()
	dicChild["child"] = true
	return dicChild


## After the hug in "gift": objFrom has something behind their back for objTo (strItem: a ModelOverride id; empty:
## something of the season).
func give_present(objFrom: Walker, objTo: Walker, strTag: String, strItem: String = "") -> void:
	var dicNow := {"given": false}
	objTo.wait_until(func() -> bool: return dicNow.given).then(func() -> void: objTo.show_icon("heart", 2.5)).act("carry", 1.8)
	objFrom.then(func() -> void: objFrom.hold(ModelOverride.instantiate(strItem if strItem != "" else str(DIC_GIFTS[GameSettings.enmSeason])), 0.45)) \
		.act("give", 1.1).then(func() -> void:
			objFrom.hand_to(objTo)
			dicNow.given = true
			_finished("gift")) \
		.act("cheer", 1.6, strTag)


# ------------------------------------------------------------------ getting on

## A friend beside someone who is waiting; they hug before that one gets on (after fltDelay), and the
## friend stays to wave. Queue it before anything else they do.
func say_goodbye(objWho: Walker, fltDelay: float) -> void:
	var vc2Friend := Vector2.INF
	for vc2Beside: Vector2 in [Vector2(0.0, 0.66), Vector2(0.0, -0.66), Vector2(0.47, 0.47), Vector2(-0.47, 0.47), Vector2(0.47, -0.47), Vector2(-0.47, -0.47), Vector2(0.66, 0.0), Vector2(-0.66, 0.0)]:
		var vc2Try := objWho.vc2Place + vc2Beside
		if vc2Try.y > 2.6 and vc2Try.distance_to(_objCrowd.clamp_place(vc2Try)) < 0.01 and _objCrowd.is_clear(vc2Try, PlatformCrowd.FLT_BODY + 0.05):
			vc2Friend = vc2Try
			break
	if vc2Friend == Vector2.INF:
		arrPicked.erase("goodbye")
		return
	var objFriend := _nodStage.add_person(PassengerLook.someone(_rngPick), _objCrowd.to_point(vc2Friend))
	objWho.face(objFriend.position).wait(fltDelay)
	objFriend.face(objWho.position).act("talk", fltDelay)
	var arrTwo: Array[Walker] = [objWho, objFriend]
	var cbSeen := _nodStage.when_on(arrTwo, 8.0)
	objWho.then(func() -> void: _nodStage.film("a goodbye", arrTwo, objWho.vc2Place.lerp(objFriend.vc2Place, 0.5), 4.0, 12.0)) \
		.wait_until(cbSeen).then(func() -> void:
			objWho.show_icon("heart", 2.6)
			objFriend.show_icon("heart", 2.6)).hug(3.0)
	objFriend.wait_until(cbSeen).hug(3.0).wave(1.5).then(_finished.bind("goodbye"))
	see_off(objFriend)


# ------------------------------------------------------------------ the forgotten case

## objWho has just got off with their case, at vc3Front before the door: puts it down for a moment, walks
## on without it, and someone standing by runs after them with it.
func forget_case(objWho: Walker, vc3Front: Vector3, vc3Exit: Vector3, cbDone: Callable) -> void:
	var vc2Front := _objCrowd.to_place(vc3Front)
	var fltExit := _objCrowd.to_place(vc3Exit).x
	var fltWay := signf(fltExit - vc2Front.x) if absf(fltExit - vc2Front.x) > 0.5 else 1.0
	var vc2Put := _objCrowd.clear_spot(vc2Front + Vector2(fltWay * 1.2, 1.1), 1.0)
	_objCrowd.keep_spot(vc2Put, 0.7)
	var vc2Stop := _objCrowd.clear_spot(vc2Put + Vector2(fltWay * clampf(absf(fltExit - vc2Put.x) - 1.5, 5.0, 8.0), 0.3), 1.0)
	_objCrowd.keep_spot(vc2Stop, 0.7) # (Room enough that others get past between them and a post.)
	var vc2Case := vc2Put + Vector2(0.0, -0.5) # Beside them, on the train's side.
	var vc3Case := _objCrowd.to_point(vc2Case)
	var vc3Stop := _objCrowd.to_point(vc2Stop)
	var dicNow := {"down": false, "back": false}
	var objFinder := _nodStage.add_person(PassengerLook.someone(_rngPick), _nodStage.room_near(_objCrowd.to_point(vc2Put + Vector2(-fltWay * 4.5, 1.2))))
	objFinder.face(vc3Case)
	objWho.walk_to(_objCrowd.to_point(vc2Put), "", 0.12).face(vc3Case).act("pick_up", 0.9) \
		.then(func() -> void:
			_put_down(objWho.let_go(), vc2Case)
			dicNow.down = true
			objWho.show_icon(DIC_TALK[GameSettings.enmSeason], 1.8)) \
		.face(_objCrowd.to_point(vc2Put + Vector2(fltWay * 3.0, 1.5))).act("talk", 1.6) \
		.walk_to(vc3Stop, "", 0.12).then(func() -> void: objWho.show_icon("question", 2.5)) \
		.face(vc3Case).wait_until(func() -> bool: return dicNow.back) \
		.then(func() -> void: objWho.show_icon("heart", 2.5)).act("cheer", 1.6)
	# Across the platform from the case, and from its owner: the close views look along it.
	var vc3Take := _objCrowd.to_point(vc2Case + Vector2(-fltWay * 0.15, 0.62))
	var vc3Give := _objCrowd.to_point(vc2Stop + Vector2(-fltWay * 0.15, -0.75))
	var dicCase := {"node": null}
	objFinder.wait_until(func() -> bool: return dicNow.down and objWho.vc2Place.distance_to(vc2Put) > 2.0) \
		.then(func() -> void:
			objFinder.show_icon("exclaim", 1.6)
			_nodStage.film("a forgotten case", [], vc2Case, 5.0, 8.0)) \
		.run_to(vc3Take, "", 0.12).face(vc3Case).act("pick_up", 0.9) \
		.then(func() -> void:
			_objCrowd.remove_thing(vc2Case)
			dicCase.node = _nodCast.get_node_or_null("ForgottenCase")
			if dicCase.node != null:
				objFinder.hold(dicCase.node, 1.0)
			_nodStage.film("the case comes back", [objWho, objFinder], vc2Stop, 6.0, 11.0)) \
		.run_to(vc3Give, "", 0.12).face(vc3Stop).act("give", 0.9) \
		.then(func() -> void:
			objFinder.hand_to(objWho)
			dicNow.back = true
			_finished("lost bag")
			cbDone.call()) \
		.wave(1.6)
	see_off(objFinder)


## A new case, for whoever is going to forget it.
func make_case() -> Node3D:
	var nodCase := ModelOverride.instantiate(STR_SUITCASE)
	return nodCase if nodCase != null else Node3D.new()


func _put_down(nodItem: Node3D, vc2At: Vector2) -> void:
	if nodItem == null:
		return
	nodItem.reparent(_nodCast, false)
	nodItem.name = "ForgottenCase"
	nodItem.position = _objCrowd.to_point(vc2At)
	_objCrowd.add_thing(vc2At, 0.22)


# ------------------------------------------------------------------ what was in the parcel

## A child near objFor (who a parcel is for) comes running once they have it (dicNow.got), and they look
## at it together. Queue it on objFor in place of going home.
func share_parcel(objFor: Walker, dicParcel: Dictionary, dicNow: Dictionary) -> void:
	var vc2For := objFor.vc2Place
	var vc3From := _nodStage.room_near(_objCrowd.to_point(vc2For + Vector2(_rngPick.randf_range(3.0, 5.0) * (1.0 if _rngPick.randf() < 0.5 else -1.0), 0.6)))
	var objChild := _nodStage.add_person(child_like(PassengerLook.someone(_rngPick)), vc3From)
	var vc3Beside := _objCrowd.to_point(_objCrowd.spot_beside(vc2For, objChild.vc2Place, 0.8))
	var strIcon := str(DIC_PARCEL_ICONS.get(SeasonProps.parcel_id(dicParcel), "heart"))
	dicNow["near"] = false
	objFor.wait_until(func() -> bool: return dicNow.near).face(vc3Beside).act("give", 2.6)
	_nodStage.go_indoors(objFor, 0.4)
	objChild.face(objFor.position).wait_until(func() -> bool: return dicNow.got) \
		.then(func() -> void:
			objChild.show_icon("exclaim", 1.4)
			_nodStage.film("what's in the parcel", [objChild, objFor], vc2For, 5.0, 9.0)) \
		.run_to(vc3Beside, "", 0.15).face(objFor.position) \
		.then(func() -> void:
			dicNow.near = true
			objChild.show_icon(strIcon, 2.6)) \
		.act("cheer", 2.6).then(_finished.bind("share"))
	_nodStage.go_indoors(objChild, -0.4)


# ------------------------------------------------------------------ bystanders

## Puts up the picked scenes that have nobody of the train's in them, where there is room.
func add_bystanders(fltMiddle: float) -> void:
	for strOne: String in arrPicked.duplicate():
		var bolRoom := true
		match strOne:
			"play":
				bolRoom = _add_play(fltMiddle)
			"chat":
				bolRoom = _add_chat(fltMiddle)
			"bench":
				bolRoom = _add_bench(fltMiddle)
		if not bolRoom:
			arrPicked.erase(strOne)


## Two free places vc2Apart from each other, away from the edge (none: empty). Seen along the platform,
## as the close views mostly are, they shouldn't stand one behind the other.
func find_two(fltMiddle: float, vc2Apart: Vector2) -> Array[Vector2]:
	for intTry: int in 60:
		var vc2A := Vector2(off_the_house(fltMiddle + _rngPick.randf_range(-18.0, 18.0)), _rngPick.randf_range(3.6, 5.0 - vc2Apart.y))
		var vc2B := vc2A + vc2Apart
		if vc2A.distance_to(_objCrowd.clamp_place(vc2A)) < 0.01 and vc2B.distance_to(_objCrowd.clamp_place(vc2B)) < 0.01 \
				and _objCrowd.is_clear(vc2A, FLT_PAST) and _objCrowd.is_clear(vc2B, FLT_PAST):
			return [vc2A, vc2B]
	return []


## Two people standing at those places, facing each other, who stay when the train goes.
func _add_two(arrAt: Array[Vector2], bolChildren: bool) -> Array[Walker]:
	var arrTwo: Array[Walker] = []
	var dicLast := {}
	for vc2At: Vector2 in arrAt:
		dicLast = PassengerLook.someone(_rngPick, dicLast)
		var objOne := _nodStage.add_person(child_like(dicLast) if bolChildren else dicLast, _objCrowd.to_point(vc2At))
		objOne.bolStays = true
		arrTwo.append(objOne)
	arrTwo[0].face(arrTwo[1].position)
	arrTwo[1].face(arrTwo[0].position)
	return arrTwo


## Has the cameras look at some bystanders now and then.
func film_again(strWhat: String, arrWho: Array[Walker], vc2At: Vector2, fltMatters: float) -> void:
	_nodStage.film(strWhat, arrWho, vc2At, fltMatters, 12.0)
	var twnAgain := arrWho[0].create_tween()
	twnAgain.tween_interval(FLT_AGAIN / _fltPace)
	twnAgain.tween_callback(func() -> void: film_again(strWhat, arrWho, vc2At, fltMatters))


func _add_play(fltMiddle: float) -> bool:
	var arrAt := find_two(fltMiddle, Vector2(2.6 if _rngPick.randf() < 0.5 else -2.6, 1.6))
	if arrAt.is_empty():
		return false
	var arrTwo := _add_two(arrAt, true)
	arrTwo[0].wait(1.0)
	_play_round(arrTwo[0], arrTwo[1])
	film_again("children playing", arrTwo, arrAt[0].lerp(arrAt[1], 0.5), 3.5)
	return true


## One child's turn, then the other's, and so on for as long as they are there.
func _play_round(objA: Walker, objB: Walker) -> void:
	objA.then(func() -> void: _toss(objA, objB)).act("throw", 1.0).wait(1.1).then(func() -> void:
		_finished("play")
		_play_round(objB, objA))


func _toss(objA: Walker, objB: Walker) -> void:
	match GameSettings.enmSeason:
		Seasons.Season.SPRING:
			_puff(objA, true)
			objB.act("cheer", 1.4)
		Seasons.Season.AUTUMN:
			_puff(objA, false)
			objB.act("cheer", 1.4)
		_:
			var bolSnow := GameSettings.enmSeason == Seasons.Season.WINTER
			var nodBall := MeshInstance3D.new()
			var mshBall := SphereMesh.new()
			mshBall.radius = 0.07 if bolSnow else 0.13
			mshBall.height = mshBall.radius * 2.0
			mshBall.radial_segments = 12
			mshBall.rings = 6
			mshBall.material = paint(Color(0.96, 0.98, 1.0) if bolSnow else Color(0.85, 0.2, 0.15))
			nodBall.mesh = mshBall
			nodBall.visible = false
			_nodCast.add_child(nodBall)
			var vc3A := objA.position + Vector3.UP * objA.fltTall
			var vc3B := objB.position + Vector3.UP * objB.fltTall * 0.65
			var twnFly := nodBall.create_tween()
			twnFly.tween_interval(0.4 / _fltPace)
			twnFly.tween_callback(func() -> void: nodBall.visible = true)
			twnFly.tween_method(func(fltT: float) -> void:
				nodBall.position = vc3A.lerp(vc3B, fltT) + Vector3.UP * 2.8 * fltT * (1.0 - fltT), 0.0, 1.0, 0.75 / _fltPace)
			twnFly.tween_callback(func() -> void:
				if is_instance_valid(objB):
					objB.act("cheer", 0.7)
				if bolSnow and is_instance_valid(objA):
					objA.show_icon("star", 0.9))
			twnFly.tween_callback(nodBall.queue_free)


## Bubbles drifting up, or an armful of leaves coming down, from in front of someone.
func _puff(objWho: Walker, bolBubbles: bool) -> void:
	var prtPuff := CPUParticles3D.new()
	var mshBit: PrimitiveMesh
	if bolBubbles:
		var mshBubble := SphereMesh.new()
		mshBubble.radius = 0.06
		mshBubble.height = 0.12
		mshBubble.radial_segments = 10
		mshBubble.rings = 5
		mshBit = mshBubble
		mshBit.material = paint(Color(0.8, 0.93, 1.0, 0.45))
	else:
		var mshLeaf := BoxMesh.new()
		mshLeaf.size = Vector3(0.12, 0.01, 0.09)
		mshBit = mshLeaf
		mshBit.material = paint(Color(0.85, 0.47, 0.12))
	prtPuff.mesh = mshBit
	prtPuff.amount = 9 if bolBubbles else 22
	prtPuff.one_shot = true
	prtPuff.explosiveness = 0.5 if bolBubbles else 0.85
	prtPuff.lifetime = 2.4
	prtPuff.speed_scale = _fltPace
	prtPuff.direction = Vector3(0.0, 1.0, -0.9)
	prtPuff.spread = 30.0
	prtPuff.initial_velocity_min = 0.4 if bolBubbles else 2.2
	prtPuff.initial_velocity_max = 0.9 if bolBubbles else 3.4
	prtPuff.gravity = Vector3(0.0, 0.25, 0.0) if bolBubbles else Vector3(0.0, -3.2, 0.0)
	prtPuff.angle_max = 360.0
	prtPuff.scale_amount_min = 0.6
	prtPuff.scale_amount_max = 1.3
	prtPuff.position = Vector3(0.0, objWho.fltTall * 0.8, -0.3)
	objWho.add_child(prtPuff)
	prtPuff.emitting = true
	var twnGone := prtPuff.create_tween()
	twnGone.tween_interval(prtPuff.lifetime * 2.0 / _fltPace)
	twnGone.tween_callback(prtPuff.queue_free)


static func paint(colPaint: Color) -> StandardMaterial3D:
	var matPaint := StandardMaterial3D.new()
	matPaint.albedo_color = colPaint
	matPaint.roughness = 0.6
	if colPaint.a < 1.0:
		matPaint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return matPaint


func _add_chat(fltMiddle: float) -> bool:
	var arrAt := find_two(fltMiddle, Vector2(0.2, 0.95))
	if arrAt.is_empty():
		return false
	var arrTwo := _add_two(arrAt, false)
	var arrTopics: Array[String] = [DIC_TALK[GameSettings.enmSeason], "train", "cup", "note", "heart"]
	arrTwo[0].wait(0.8)
	_chat_round(arrTwo[0], arrTwo[1], arrTopics, _rngPick.randi() % arrTopics.size())
	film_again("a chat", arrTwo, arrAt[0].lerp(arrAt[1], 0.5), 3.0)
	return true


## One says something, then the other answers.
func _chat_round(objA: Walker, objB: Walker, arrTopics: Array[String], intTopic: int) -> void:
	objA.then(func() -> void: objA.show_icon(arrTopics[intTopic % arrTopics.size()], 2.4)).act("talk", 2.6).wait(0.5).then(func() -> void:
		_finished("chat")
		_chat_round(objB, objA, arrTopics, intTopic + 1 + (_rngPick.randi() % 2)))


## Someone asleep on the nearest free bench, until the whistle. Only with a model that can sit.
func _add_bench(fltMiddle: float) -> bool:
	var fltBench := INF
	for fltAlong: float in Station.ARR_BENCHES:
		var fltAt := _nodStation.objStation.get_middle() + fltAlong
		if absf(fltAt - fltMiddle) < absf(fltBench - fltMiddle):
			fltBench = fltAt
	if fltBench == INF:
		return false
	var vc2Bench := Vector2(fltBench + _rngPick.randf_range(-0.4, 0.4), Station.FLT_BENCH_OUT)
	var objOne := _nodStage.add_person(PassengerLook.someone(_rngPick), _objCrowd.to_point(vc2Bench))
	if not objOne.has_move("sit"):
		objOne.queue_free()
		return false
	objOne.bolStays = true
	objOne.bolStraight = true
	var dicNow := {"awake": false}
	objOne.face(_objCrowd.to_point(vc2Bench - Vector2(0.0, 3.0))).sit(func() -> bool:
		if _is_leaving() and not dicNow.awake:
			dicNow.awake = true
			objOne.show_icon("exclaim", 1.8)
			_finished("bench")
		return false)
	var twnDoze := objOne.create_tween().set_loops()
	twnDoze.tween_callback(func() -> void:
		if not dicNow.awake:
			objOne.show_icon("sleep", 3.0))
	twnDoze.tween_interval(4.5 / _fltPace)
	film_again("asleep on the bench", [objOne], vc2Bench - Vector2(0.0, 0.8), 3.0) # (From in front of it.)
	return true
