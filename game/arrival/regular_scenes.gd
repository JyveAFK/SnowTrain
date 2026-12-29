class_name RegularScenes
extends RefCounted
## Acts out the regulars' stories (Regulars has the chapters and who is who) during an arrival scene, without
## words: movement, the PersonMoves animations and the bubbles of game/arrival/icons/.
##
## - What happens on the platform (Regulars.dicHere): begin() calls the function for its scene, or has a StoryPlayer
##   act it out when it's one of the SlowStories.
## - Their parcels: bring() puts whoever sends it by the van, hand_in() gives it to the porter,
##   receive() is what the one it's for does with it (dog_home() for the dog).
## - Themselves as passengers: set_off() before they queue, after_reunion() after the hug.
##
## A platform scene holds up the whistle until it calls _over(), which moves the story on.
##
## Drop it in: you don't; ArrivalScene makes one for each stop.

const STR_META_STAYS := "stays" # On things that stay on the platform when the train leaves.
const STR_TROLLEY := "people/tea_trolley"
const STR_LETTER := "people/letter"
const STR_FLOWERS := "cargo/daffodils"
const FLT_MATTERS := ArrivalCameras.FLT_STORY
const FLT_TROLLEY_OUT := 5.3 # m from the track's centre.
const FLT_LETTER := 0.6
const FLT_BESIDE := 0.8 # m between two people who hand each other something.

## The regulars' scenes at this stop, for the log and the checks; and those that got to their end.
var arrOn: Array[String] = []
var arrDone: Array[String] = []
## What acts out the slow story at this stop, if there is one.
var objPlayer: StoryPlayer

var _nodStage: ArrivalScene
var _nodStation: Station
var _nodCast: Node3D
var _objCrowd: PlatformCrowd
var _objLittle: LittleScenes
var _objRegulars: Regulars
var _rngPick := RandomNumberGenerator.new()


func setup(nodStage: ArrivalScene, nodStation: Station, nodCast: Node3D, objCrowd: PlatformCrowd, objLittle: LittleScenes, intSeed: int) -> void:
	_nodStage = nodStage
	_nodStation = nodStation
	_nodCast = nodCast
	_objCrowd = objCrowd
	_objLittle = objLittle
	_objRegulars = nodStage.nodJourney.objRegulars
	_rngPick.seed = intSeed


## How big something is in someone's arms, next to its own size (a parcel's is Walker.hold()'s).
static func carried_size(dicItem: Dictionary) -> float:
	return 1.0 if str(dicItem.get("kind", "")) == "lost dog" else FLT_LETTER


# ------------------------------------------------------------------ on the platform

## Puts up what happens on the platform here, if anything. It holds back fltHold seconds, so that the view it comes
## up in has been there for long enough when it begins.
func begin(fltMiddle: float, fltHold: float) -> void:
	var strScene := str(_objRegulars.dicHere.get("scene", ""))
	var bolRoom := false
	if (_objRegulars.dicHere.get("chapter", {}) as Dictionary).has("beats"):
		objPlayer = StoryPlayer.new()
		objPlayer.setup(_nodStage, _nodStation, _nodCast, _objCrowd, _rngPick)
		bolRoom = objPlayer.play(_objRegulars.dicHere.chapter, fltMiddle, _over.bind(strScene))
		strScene = strScene if bolRoom else "%s: %s" % [_objRegulars.dicHere.story, strScene]
	else:
		var arrBefore := _objCrowd.get_walkers().duplicate()
		bolRoom = _begin_first(strScene, fltMiddle)
		for objWho: Walker in _objCrowd.get_walkers():
			if not arrBefore.has(objWho):
				objWho.hold_back(fltHold)
	if strScene == "":
		return
	if bolRoom:
		arrOn.append(strScene)
		_nodStage.add_busy(1)
	else:
		print("[RegularScenes] no room for \"%s\" here" % strScene)
		_objRegulars.dicHere = {} # The next stop, then.


## One of the first stories' scenes; true when there was room for it.
func _begin_first(strScene: String, fltMiddle: float) -> bool:
	var bolRoom := false
	match strScene:
		"lost dog":
			bolRoom = _lost_dog(fltMiddle)
		"fetch":
			bolRoom = _fetch(fltMiddle)
		"a plan":
			bolRoom = _a_plan(fltMiddle)
		"opening":
			bolRoom = _tea_trolley(fltMiddle, true)
		"tea trolley":
			bolRoom = _tea_trolley(fltMiddle, false)
		"alone":
			bolRoom = _alone(fltMiddle)
		"duet":
			bolRoom = _duet(fltMiddle)
		"together":
			bolRoom = _together(fltMiddle)
		"reunion":
			bolRoom = _reunion_here(fltMiddle)
	return bolRoom


## The scene on the platform got to its end.
func _over(strScene: String) -> void:
	if arrDone.has(strScene):
		return
	arrDone.append(strScene)
	_objRegulars.finished()
	_nodStage.add_busy(-1)


func _add(strWho: String, vc2At: Vector2) -> Walker:
	return _nodStage.add_person(Regulars.look(strWho), _objCrowd.to_point(vc2At))


## A free place near vc2Near, kept free of the others from now on.
func _spot(vc2Near: Vector2, fltRoom: float) -> Vector2:
	var vc2At := _objCrowd.clear_spot(vc2Near, fltRoom)
	_objCrowd.keep_spot(vc2At, fltRoom)
	return vc2At


## Two of them facing each other where there's room (none: empty).
func _add_two(dicA: Dictionary, dicB: Dictionary, fltMiddle: float, vc2Apart: Vector2) -> Array[Walker]:
	var arrAt := _objLittle.find_two(fltMiddle, vc2Apart)
	if arrAt.is_empty():
		return []
	var arrTwo: Array[Walker] = [_nodStage.add_person(dicA, _objCrowd.to_point(arrAt[0])), _nodStage.add_person(dicB, _objCrowd.to_point(arrAt[1]))]
	arrTwo[0].face(arrTwo[1].position)
	arrTwo[1].face(arrTwo[0].position)
	return arrTwo


func _film(strWhat: String, arrWho: Array[Walker], fltSeconds: float) -> void:
	var vc2At := Vector2.ZERO
	for objWho: Walker in arrWho:
		vc2At += objWho.vc2Place / float(arrWho.size())
	_nodStage.film(strWhat, arrWho, vc2At, FLT_MATTERS, fltSeconds)


## objWho says something with a picture (strMove meanwhile).
func _say(objWho: Walker, strIcon: String, fltSeconds: float, strMove: String = "talk") -> Walker:
	return objWho.then(func() -> void: objWho.show_icon(strIcon, fltSeconds)).act(strMove, fltSeconds)


## Poppy asks someone about her dog; they haven't seen him.
func _lost_dog(fltMiddle: float) -> bool:
	var arrTwo := _add_two(Regulars.look("poppy"), PassengerLook.someone(_rngPick), fltMiddle, Vector2(0.2, 0.95))
	if arrTwo.is_empty():
		return false
	var objPoppy := arrTwo[0]
	var objOther := arrTwo[1]
	objPoppy.act("sad", 5.0).then(func() -> void: _film("a lost dog", arrTwo, 11.0))
	_say(objPoppy, "paw", 2.4)
	_say(objPoppy, "question", 2.2)
	objPoppy.wait(2.6)
	_say(objPoppy, "cloud", 3.4, "sad").then(func() -> void: _over("lost dog"))
	objOther.wait(9.8)
	_say(objOther, "question", 2.2)
	_objLittle.see_off(objPoppy)
	_objLittle.see_off(objOther)
	return true


## Poppy throws a ball for Biscuit, twice.
func _fetch(fltMiddle: float) -> bool:
	var fltWay := 1.0 if _rngPick.randf() < 0.5 else -1.0
	var arrTwo := _add_two(Regulars.look("poppy"), Regulars.look("biscuit"), fltMiddle, Vector2(fltWay * 0.9, 0.2))
	if arrTwo.is_empty():
		return false
	var objPoppy := arrTwo[0]
	var objDog := arrTwo[1]
	var vc2Far := _spot(objDog.vc2Place + Vector2(fltWay * 4.5, 0.4), 0.6)
	var vc3Near := objDog.position
	var dicNow := {"back": 0}
	objPoppy.wait(4.0).then(func() -> void: _film("playing fetch", arrTwo, 9.0))
	for intI: int in 2:
		objPoppy.face(_objCrowd.to_point(vc2Far)).then(func() -> void: _throw_ball(objPoppy, objDog, vc2Far)).act("throw", 1.0) \
			.wait_until(func() -> bool: return dicNow.back > intI).then(func() -> void:
				objDog.hold(null)
				objPoppy.show_icon("heart", 1.8)).act("cheer", 1.8)
	objPoppy.then(func() -> void: _over("fetch"))
	objDog.wait_until(func() -> bool: return dicNow.has("ball0"))
	for intI: int in 2:
		objDog.wait_until(func() -> bool: return dicNow.has("ball%d" % intI)).run_to(_objCrowd.to_point(vc2Far), "", 0.3) \
			.then(func() -> void:
				var nodBall: Node3D = dicNow["ball%d" % intI]
				if is_instance_valid(nodBall):
					objDog.hold(nodBall, 1.0)) \
			.run_to(vc3Near, "", 0.15).face(objPoppy.position).then(func() -> void:
				dicNow.back += 1
				objDog.show_icon("heart", 1.8)).act("cheer", 1.8)
	objPoppy.set_meta("balls", dicNow)
	_objLittle.see_off(objPoppy)
	_objLittle.see_off(objDog)
	return true


func _throw_ball(objFrom: Walker, objDog: Walker, vc2To: Vector2) -> void:
	var nodBall := MeshInstance3D.new()
	var mshBall := SphereMesh.new()
	mshBall.radius = 0.09
	mshBall.height = 0.18
	mshBall.radial_segments = 12
	mshBall.rings = 6
	mshBall.material = LittleScenes.paint(Color(0.95, 0.85, 0.15))
	nodBall.mesh = mshBall
	_nodCast.add_child(nodBall)
	objDog.show_icon("exclaim", 1.0)
	var vc3A := objFrom.position + Vector3.UP * objFrom.fltTall
	var vc3B := _objCrowd.to_point(vc2To) + Vector3.UP * mshBall.radius
	nodBall.position = vc3A
	var dicNow: Dictionary = objFrom.get_meta("balls")
	var twnFly := nodBall.create_tween()
	twnFly.tween_interval(0.4 / _nodStage.fltPace)
	twnFly.tween_callback(func() -> void: dicNow["ball%d" % int(dicNow.back)] = nodBall)
	twnFly.tween_method(func(fltT: float) -> void:
		nodBall.position = vc3A.lerp(vc3B, fltT) + Vector3.UP * 3.2 * fltT * (1.0 - fltT), 0.0, 1.0, 0.8 / _nodStage.fltPace)


## Juniper has an idea; Mr Pemberton likes it, and they shake hands on it.
func _a_plan(fltMiddle: float) -> bool:
	var arrTwo := _add_two(Regulars.look("juniper"), Regulars.look("pemberton"), fltMiddle, Vector2(0.45, 0.68))
	if arrTwo.is_empty():
		return false
	var objJuniper := arrTwo[0]
	var objPemberton := arrTwo[1]
	objJuniper.wait(4.0).then(func() -> void: _film("a plan", arrTwo, 13.0))
	_say(objJuniper, "cup", 2.4)
	objJuniper.wait(2.4)
	_say(objJuniper, "star", 2.2, "cheer")
	objJuniper.wait(2.0)
	_say(objJuniper, "handshake", 3.0, "shake_hands").then(func() -> void: _over("a plan"))
	_say(objJuniper, "heart", 1.8, "cheer")
	objPemberton.wait(6.4)
	_say(objPemberton, "question", 2.2)
	objPemberton.wait(2.4)
	_say(objPemberton, "exclaim", 1.8)
	objPemberton.wait(0.2)
	_say(objPemberton, "handshake", 3.0, "shake_hands")
	_objLittle.see_off(objJuniper)
	_objLittle.see_off(objPemberton)
	return true


## Juniper behind her tea trolley, and customers one after the other; at the opening Mr Pemberton comes first
## and there's a crowd to cheer.
func _tea_trolley(fltMiddle: float, bolOpening: bool) -> bool:
	var fltFrom := _nodStation.objStation.get_middle()
	var fltWay := 1.0 if fltMiddle > fltFrom else -1.0
	var vc2Trolley := Vector2.INF
	for intI: int in 40: # At the back, out of the way of those who walk along, between the benches and lamps.
		var vc2Try := Vector2(fltFrom + (fltWay if intI % 2 == 0 else -fltWay) * (LittleScenes.FLT_HOUSE + 2.0 + 0.4 * float(intI / 2.0)), FLT_TROLLEY_OUT)
		if vc2Try.distance_to(_objCrowd.clamp_place(vc2Try)) < 0.01 and _objCrowd.is_clear(vc2Try, 0.95) and _objCrowd.is_clear(vc2Try + Vector2(0.0, 0.62), 0.32):
			vc2Trolley = vc2Try
			break
	if vc2Trolley == Vector2.INF:
		return false
	var nodTrolley := ModelOverride.instantiate(STR_TROLLEY)
	if nodTrolley == null:
		return false
	_nodCast.add_child(nodTrolley)
	nodTrolley.set_meta(STR_META_STAYS, true)
	nodTrolley.transform = Transform3D(Basis.looking_at(-_nodStation.platform_out(vc2Trolley.x), Vector3.UP), _objCrowd.to_point(vc2Trolley)) * nodTrolley.transform
	for fltAlong: float in [-0.35, 0.0, 0.35]:
		_objCrowd.add_thing(vc2Trolley + Vector2(fltAlong, 0.0), 0.25)
	var strScene := "opening" if bolOpening else "tea trolley"
	var objJuniper := _add("juniper", vc2Trolley + Vector2(0.0, 0.62))
	objJuniper.bolStays = true
	objJuniper.bolStraight = true # (Pressed up behind it: nobody else goes there.)
	var vc2Buy := vc2Trolley + Vector2(0.0, -0.75)
	_objCrowd.keep_spot(vc2Buy, 0.6)
	objJuniper.face(_objCrowd.to_point(vc2Buy))
	var arrCustomers: Array[Walker] = []
	for intI: int in (3 if bolOpening else 2):
		var vc2Wait := _spot(vc2Trolley + Vector2((1.6 + 0.9 * float(intI)) * -fltWay, -0.75), 0.35)
		var dicWho := Regulars.look("pemberton") if bolOpening and intI == 0 else PassengerLook.someone(_rngPick)
		var objBuys := _nodStage.add_person(dicWho, _objCrowd.to_point(vc2Wait))
		objBuys.face(_objCrowd.to_point(vc2Trolley))
		arrCustomers.append(objBuys)
	var dicNow := {"turn": 0}
	objJuniper.act("wave", 5.0).then(func() -> void: _nodStage.film("the tea trolley", [objJuniper, arrCustomers[0]], vc2Buy, FLT_MATTERS, 14.0))
	if bolOpening:
		_say(objJuniper, "star", 2.0, "cheer")
	for intI: int in arrCustomers.size():
		var objBuys := arrCustomers[intI]
		var bolLast := intI == arrCustomers.size() - 1
		objBuys.wait_until(func() -> bool: return dicNow.turn == intI and not objJuniper.is_idle() or dicNow.turn > intI)
		if intI == 0:
			objBuys.wait(5.0 + (2.0 if bolOpening else 0.0))
		objBuys.walk_to(_objCrowd.to_point(vc2Buy), "", 0.12).face(objJuniper.position).then(func() -> void:
			objJuniper.show_icon("cup", 2.0)
			dicNow["served"] = intI).act("give", 1.6).then(func() -> void:
				objBuys.show_icon("heart", 2.4)
				dicNow.turn = intI + 1)
		if bolLast:
			objBuys.act("cheer", 1.4).then(func() -> void: _over(strScene))
		else:
			objBuys.act("cheer", 0.6)
		_objLittle.see_off(objBuys)
		objJuniper.wait_until(func() -> bool: return int(dicNow.get("served", -1)) >= intI).act("give", 1.6)
	objJuniper.then(func() -> void: objJuniper.show_icon("heart", 2.5)).act("cheer", 2.0) \
		.watch(func() -> Vector3: return _objCrowd.to_point(vc2Buy), func() -> String: return "wave" if _nodStage.is_whistling() else "idle", func() -> bool: return false)
	return true


## Felix plays, and nobody listens.
func _alone(fltMiddle: float) -> bool:
	var vc2At := _objCrowd.clear_spot(Vector2(_objLittle.off_the_house(fltMiddle + _rngPick.randf_range(-8.0, 8.0)), 4.3), LittleScenes.FLT_PAST)
	if not _objCrowd.is_clear(vc2At, 0.5):
		return false
	_objCrowd.keep_spot(vc2At, LittleScenes.FLT_PAST)
	var objFelix := _add("felix", vc2At)
	objFelix.face(_objCrowd.to_point(vc2At + Vector2(0.0, -3.0)))
	objFelix.act("play", 4.0).then(func() -> void: _film("playing alone", [objFelix], 11.0))
	_say(objFelix, "note", 3.5, "play")
	_say(objFelix, "question", 2.0, "talk")
	_say(objFelix, "cloud", 3.2, "sad").then(func() -> void: _over("alone"))
	_say(objFelix, "note", 2.0, "play")
	_objLittle.see_off(objFelix)
	return true


## Felix and Clementine play together, with people listening, and go on when the train leaves.
func _duet(fltMiddle: float) -> bool:
	var arrBand := _add_two(Regulars.look("felix"), Regulars.look("clementine"), fltMiddle, Vector2(1.3, 0.0))
	if arrBand.is_empty():
		return false
	var vc2Band := arrBand[0].vc2Place.lerp(arrBand[1].vc2Place, 0.5)
	for intI: int in 2:
		var objPlays := arrBand[intI]
		objPlays.bolStays = true
		objPlays.face(_objCrowd.to_point(objPlays.vc2Place + Vector2(0.25 if intI == 0 else -0.25, -2.0)))
		objPlays.wait(0.5 * float(intI))
		_play_on(objPlays)
	# They listen from in front, to either side, so the band can be seen between them.
	for intI: int in 2:
		var vc2At := _spot(vc2Band + Vector2(-1.7 if intI == 0 else 1.7, -0.9), 0.4)
		var objListens := _nodStage.add_person(PassengerLook.someone(_rngPick), _objCrowd.to_point(vc2At))
		objListens.face(_objCrowd.to_point(vc2Band)).wait(6.0 + float(intI))
		_say(objListens, "heart", 3.0, "cheer")
		if intI == 1:
			objListens.wait(2.0).act("cheer", 2.0).then(func() -> void: _over("duet"))
		_objLittle.see_off(objListens)
	_objLittle.film_again("the band", arrBand, vc2Band, FLT_MATTERS)
	return true


func _play_on(objWho: Walker) -> void:
	_say(objWho, "note", 2.4, "play").act("play", 1.2).then(func() -> void: _play_on(objWho))


## Barnaby and Marigold, some time later.
func _together(fltMiddle: float) -> bool:
	var arrTwo := _add_two(Regulars.look("barnaby"), Regulars.look("marigold"), fltMiddle, Vector2(0.45, 0.48))
	if arrTwo.is_empty():
		return false
	var objBarnaby := arrTwo[0]
	var objMarigold := arrTwo[1]
	if GameSettings.enmSeason == Seasons.Season.SPRING: # (Showers: they share an umbrella.)
		var nodUmbrella := ModelOverride.instantiate("story/umbrella")
		if nodUmbrella != null:
			objBarnaby.add_child(nodUmbrella)
			objBarnaby.fltTall += 0.6
	objBarnaby.wait(4.0).then(func() -> void: _film("together", arrTwo, 9.0))
	_say(objBarnaby, "flower", 2.2)
	objBarnaby.wait(2.2).then(func() -> void: objBarnaby.show_icon("heart", 2.8)).hug(2.8).then(func() -> void: _over("together"))
	objMarigold.wait(6.2)
	_say(objMarigold, "letter", 2.2)
	objMarigold.then(func() -> void: objMarigold.show_icon("heart", 2.8)).hug(2.8)
	_objLittle.see_off(objBarnaby)
	_objLittle.see_off(objMarigold)
	return true


## A train without seats: the one who'd have come by it comes out of the station house.
func _reunion_here(fltMiddle: float) -> bool:
	var strStory := str(_objRegulars.dicHere.story)
	var dicChapter := {}
	for dicTry: Dictionary in Regulars.dicStories[strStory].chapters:
		if str(dicTry.scene) == "reunion":
			dicChapter = dicTry
	var vc2Meet := _objCrowd.clear_spot(Vector2(_objLittle.off_the_house(fltMiddle), 4.0), 0.8)
	if not _objCrowd.is_clear(vc2Meet, 0.6):
		return false
	_objCrowd.keep_spot(vc2Meet, 0.8)
	var objGreeter := _add(str(dicChapter.met_by), _spot(vc2Meet + Vector2(6.0 if vc2Meet.x > _nodStation.objStation.get_middle() else -6.0, 0.3), 0.4))
	var objWho := _add(str(dicChapter.who), _spot(Vector2(_nodStation.objStation.get_middle(), 4.6), 0.4))
	objGreeter.face(_objCrowd.to_point(vc2Meet)).wait(3.0)
	objWho.wait(4.0)
	_nodStage.meet(objWho, objGreeter, _objCrowd.to_point(vc2Meet), "reunion", func() -> void:
		objWho.then(func() -> void: _over("reunion"))
		after_reunion(objWho, objGreeter, strStory))
	return true


# ------------------------------------------------------------------ as passengers

## One of them waiting to get on, before they join the queue.
func set_off(objWho: Walker, dicItem: Dictionary, fltDelay: float) -> void:
	arrOn.append("set off")
	if str(dicItem.story) == "letters":
		objWho.hold(_objLittle.make_case(), 1.0)
	objWho.wait(fltDelay).then(func() -> void: _film("setting off", [objWho], 5.0))
	_say(objWho, "note" if str(dicItem.story) == "band" else "heart", 1.8, "play" if str(dicItem.story) == "band" else "carry")
	_say(objWho, "train", 1.6, "play" if str(dicItem.story) == "band" else "carry").then(func() -> void: arrDone.append("set off"))


## Both have hugged: flowers for Marigold; Felix and Clementine try something together.
func after_reunion(objWho: Walker, objGreeter: Walker, strStory: String) -> void:
	_nodStage.add_busy(1)
	if strStory == "band":
		objWho.act("play", 0.8)
		_say(objWho, "note", 3.0, "play")
		_say(objGreeter, "note", 3.8, "play")
	else:
		objWho.hold(null) # (Her case, if she still has it.)
		_objLittle.give_present(objGreeter, objWho, "", STR_FLOWERS)
	objGreeter.then(func() -> void:
		arrDone.append("met")
		_nodStage.add_busy(-1))
	_objLittle.see_off(objWho)
	_objLittle.see_off(objGreeter)


# ------------------------------------------------------------------ their parcels

## Whoever sends a parcel of theirs stands ready with it, not far from the van.
func bring(dicItem: Dictionary, vc3Van: Vector3) -> Dictionary:
	var strScene := Regulars.scene_of(dicItem, false)
	arrOn.append(strScene)
	var vc2At := _spot(_objCrowd.to_place(vc3Van) + Vector2(_rngPick.randf_range(3.0, 7.0) * (1.0 if _rngPick.randf() < 0.5 else -1.0), _rngPick.randf_range(1.8, 2.6)), 0.8)
	var dicFrom := {"item": dicItem, "scene": strScene, "who": null, "dog": null, "here": false, "given": false}
	var objSender: Walker
	if strScene == "found dog":
		objSender = _nodStage.add_person(PassengerLook.someone(_rngPick), _objCrowd.to_point(vc2At))
		var objDog := _add("biscuit", _objCrowd.clear_spot(vc2At + Vector2(0.65, -0.2), 0.3))
		objDog.face(objSender.position).wait(1.5).then(func() -> void: objDog.show_icon("question", 2.5)).act("sad", 3.0)
		objSender.face(objDog.position).wait(1.0)
		_say(objSender, "paw", 2.4)
		dicFrom.dog = objDog
	else:
		var strIcon := "letter" if strScene == "send letter" else "cup"
		objSender = _add("barnaby" if strScene == "send letter" else "pemberton", vc2At)
		objSender.hold(ModelOverride.instantiate(SeasonProps.parcel_id(dicItem)), carried_size(dicItem))
		objSender.face(vc3Van).wait(1.5)
		_say(objSender, strIcon, 2.4, "carry")
	dicFrom.who = objSender
	objSender.wait_until(func() -> bool: return dicFrom.here)
	return dicFrom


## The porter comes for it.
func hand_in(objPorter: Walker, dicFrom: Dictionary, vc3Van: Vector3) -> void:
	var objSender: Walker = dicFrom.who
	var objDog: Walker = dicFrom.dog
	var bolDog := objDog != null
	var vc3To := _objCrowd.to_point(_objCrowd.spot_beside(objSender.vc2Place, _objCrowd.to_place(vc3Van), FLT_BESIDE))
	objPorter.then(func() -> void: _film("a dog without anyone" if bolDog else "sending something", [objSender, objPorter], 9.0)) \
		.walk_to(vc3To, "", 0.15).face(objSender.position).then(func() -> void: dicFrom.here = true) \
		.wait_until(func() -> bool: return dicFrom.given)
	objSender.face(vc3To)
	if bolDog:
		_say(objSender, "paw", 1.6)
		objSender.then(func() -> void: dicFrom.given = true)
		objPorter.face(objDog.position).act("pick_up", 0.9).then(func() -> void:
			objDog.queue_free()
			objPorter.hold(ModelOverride.instantiate(str(dicFrom.item.model)), carried_size(dicFrom.item))
			objPorter.show_icon("heart", 2.0)
			arrDone.append(str(dicFrom.scene))).wait(0.4)
	else:
		objSender.act("give", 0.9).then(func() -> void:
			objSender.hand_to(objPorter)
			dicFrom.given = true
			arrDone.append(str(dicFrom.scene)))
		_say(objSender, "heart", 2.2, "cheer")
	_objLittle.see_off(objSender)


## What the one a parcel of theirs is for does once they have it.
func receive(objFor: Walker, dicItem: Dictionary) -> void:
	var strScene := Regulars.scene_of(dicItem, true)
	arrOn.append(strScene)
	_nodStage.add_busy(1)
	_say(objFor, "exclaim", 1.4, "carry")
	if strScene == "read letter":
		_say(objFor, "letter", 2.4, "carry")
		_say(objFor, "heart", 2.2, "cheer")
		_say(objFor, "train", 2.0)
	else:
		_say(objFor, "cup", 2.2, "carry")
		_say(objFor, "heart", 2.2, "cheer")
	objFor.then(func() -> void:
		arrDone.append(strScene)
		_nodStage.add_busy(-1))
	_objLittle.see_off(objFor)


## Biscuit comes out of the van in the porter's arms, and there is Poppy. cbTaken takes the step.
func dog_home(objPorter: Walker, vc3Van: Vector3, cbTaken: Callable) -> void:
	arrOn.append("dog home")
	_nodStage.add_busy(1)
	var vc2Van := _objCrowd.to_place(vc3Van)
	var fltWay := -1.0 if vc2Van.x > _nodStation.objStation.get_middle() else 1.0 # Along the platform, not off its end.
	var vc2Poppy := _spot(vc2Van + Vector2(fltWay * 6.5, 2.2), 0.8)
	var vc2Down := _spot(vc2Van + Vector2(fltWay * 1.0, 1.6), 0.4)
	var objPoppy := _add("poppy", vc2Poppy)
	var dicNow := {"down": false, "home": false}
	objPoppy.face(vc3Van).then(func() -> void: objPoppy.show_icon("paw", 2.5)).act("sad", 2.5).wait_until(func() -> bool: return dicNow.down) \
		.then(func() -> void: objPoppy.show_icon("exclaim", 1.5)).act("cheer", 1.5).wait_until(func() -> bool: return dicNow.home) \
		.then(func() -> void: objPoppy.show_icon("heart", 3.0)).hug(3.0).then(func() -> void:
			arrDone.append("dog home")
			_nodStage.add_busy(-1))
	_objLittle.see_off(objPoppy)
	objPorter.face(_objCrowd.to_point(vc2Down)).act("pick_up", 0.7).then(func() -> void:
		var nodDog := objPorter.let_go()
		if nodDog != null:
			nodDog.queue_free()
		cbTaken.call()
		dicNow.down = true
		var objDog := _add("biscuit", vc2Down)
		objDog.fltSpeed *= 1.15
		objDog.show_icon("exclaim", 1.4)
		_nodStage.film("the dog comes home", [objPoppy, objDog], vc2Poppy, FLT_MATTERS, 9.0)
		var vc3Beside := _objCrowd.to_point(vc2Poppy + Vector2(-fltWay * 0.7, 0.0))
		objDog.face(objPoppy.position).wait(0.7).run_to(vc3Beside, "", 0.15).face(objPoppy.position).then(func() -> void:
			dicNow.home = true
			objDog.show_icon("heart", 3.0)).act("cheer", 3.0)
		_objLittle.see_off(objDog)) \
		.wait(1.0)
