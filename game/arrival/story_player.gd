class_name StoryPlayer
extends RefCounted
## Acts out one chapter of the slow stories (SlowStories says what's in one): finds room for it on the platform,
## puts up its people and props, and goes through its beats one after another. A bubble only comes up once the
## camera is on whoever has it, and never two at the same moment; when that takes a cut to another view, it waits
## until the one that is up has been there long enough (ArrivalCameras.may_look()).
##
## Everyone stays where they end up and waves as the train leaves.
##
## Drop it in: you don't; RegularScenes makes one when the chapter at a stop has "beats".

const FLT_START := 4.0 # s before it begins (the first view of the platform).
const FLT_SAY := 2.6 # s a bubble is up, if the beat doesn't say.
const FLT_CUT := 0.6 # s from the cut to the bubble.
const FLT_AFTER := 0.5 # s after it.
const FLT_HUG := 2.4
const FLT_TAIL := 3.6
const FLT_NEAR := 0.66 # m between two people who stand together.
const FLT_ROOM := 0.42 # m of room round everyone's places.
const FLT_IN_VIEW := 2.3 # m from whoever has the bubble: these are in the picture too.
const FLT_LOOKED_AT := 4.6 # m, and this far for who they are looking at.
const INT_TRIES := 160
const FLT_FURTHEST := 40.0 # m along the platform from the middle of the train.
const FLT_PUSH := 0.8 # m in front that a pram or trolley is.

## The bubbles so far, in order (for the checks).
var arrSaid: Array[String] = []

var _nodStage: ArrivalScene
var _nodStation: Station
var _nodCast: Node3D
var _objCrowd: PlatformCrowd
var _rngPick: RandomNumberGenerator
var _strScene := ""
var _arrBeats: Array = []
var _cbOver := Callable()
var _intBeat := -1
var _intPending := 0
var _vc2Middle := Vector2.ZERO
var _fltWay := 1.0
var _dicWho := {} # Key -> Walker.
var _dicLook := {} # Key -> another key, or a Vector2 place.
var _dicPose := {} # Key -> what they do between their beats.
var _dicFree := {} # Key -> true when they have something to do.
var _dicProps := {} # Key -> {"node", "at"}


func setup(nodStage: ArrivalScene, nodStation: Station, nodCast: Node3D, objCrowd: PlatformCrowd, rngPick: RandomNumberGenerator) -> void:
	_nodStage = nodStage
	_nodStation = nodStation
	_nodCast = nodCast
	_objCrowd = objCrowd
	_rngPick = rngPick


## Puts a chapter up, near fltMiddle along the line; cbOver is called at its end. False: there is no room.
func play(dicChapter: Dictionary, fltMiddle: float, cbOver: Callable) -> bool:
	_strScene = str(dicChapter.scene)
	_cbOver = cbOver
	_arrBeats = (dicChapter.get(Seasons.ARR_NAMES[GameSettings.enmSeason].to_lower(), []) as Array) + (dicChapter.beats as Array)
	var bolBench := str(dicChapter.get("at", "")) == "bench"
	if not (_find_bench(fltMiddle) if bolBench else _find_room(dicChapter, _start_near(fltMiddle))):
		return false
	for strKey: String in dicChapter.get("props", {}):
		var arrProp: Array = dicChapter.props[strKey]
		_put_prop(strKey, str(arrProp[0]), _place(arrProp[1], arrProp[2]), float(arrProp[3]), float(arrProp[4]) if arrProp.size() > 4 else 0.0)
	for strKey: String in dicChapter.cast:
		_put_person(strKey, dicChapter.cast[strKey])
	for strKey: String in _dicWho:
		_rest(strKey)
	var twnStart := _nodCast.create_tween()
	twnStart.tween_interval(FLT_START / _nodStage.fltPace)
	twnStart.tween_callback(_next)
	return true


# ------------------------------------------------------------------ where

## A place in the scene as one on the platform.
func _place(varAlong: Variant, varOut: Variant) -> Vector2:
	return _vc2Middle + Vector2(float(varAlong) * _fltWay, float(varOut))


## Near the door someone gets off by (or the engine), else near the middle of the train.
func _start_near(fltMiddle: float) -> float:
	for arrBeat: Array in _arrBeats:
		if arrBeat.size() > 1 and str(arrBeat[1]) == "alight":
			return _nodStage.door_for(fltMiddle, arrBeat.size() > 2)
	return fltMiddle


## Somewhere everyone's places, and wherever they go, are free.
func _find_room(dicChapter: Dictionary, fltNear: float) -> bool:
	var arrPlaces: Array[Vector3] = [] # Along, out, room.
	for strKey: String in dicChapter.cast:
		var arrOne: Array = dicChapter.cast[strKey]
		if not _has_option(arrOne, "train"):
			arrPlaces.append(Vector3(arrOne[1], arrOne[2], FLT_ROOM))
	for strKey: String in dicChapter.get("props", {}):
		var arrProp: Array = dicChapter.props[strKey]
		arrPlaces.append(Vector3(arrProp[1], arrProp[2], maxf(float(arrProp[3]), 0.35) + 0.1))
	for arrBeat: Array in _all_beats():
		if str(arrBeat[1]) in ["go", "run"]:
			arrPlaces.append(Vector3(arrBeat[2], arrBeat[3], FLT_ROOM))
		elif str(arrBeat[1]) == "prop":
			arrPlaces.append(Vector3(arrBeat[4], arrBeat[5], maxf(float(arrBeat[6]), 0.35)))
	# Side by side, looking at the train: at the back, with room for the camera in front of them.
	var intRow := 0
	for strKey: String in dicChapter.cast:
		var arrOne: Array = dicChapter.cast[strKey]
		if str(arrOne[3]) == "track" and not _has_option(arrOne, "train"):
			intRow += 1
	for arrBeat: Array in _all_beats():
		if str(arrBeat[1]) == "look" and arrBeat.size() > 3 and float(arrBeat[3]) < -3.0:
			intRow += 1
	var bolRow := intRow > 1
	var fltHouse := _nodStation.objStation.get_middle()
	for intTry: int in INT_TRIES:
		var fltFar := lerpf(3.0, FLT_FURTHEST, float(intTry) / float(INT_TRIES))
		_vc2Middle = Vector2(fltNear + _rngPick.randf_range(-fltFar, fltFar), _rngPick.randf_range(5.0, 5.8) if bolRow and intTry * 2 < INT_TRIES else _rngPick.randf_range(3.5, 4.2)) # (Room for a camera at their side.)
		_fltWay = 1.0 if _rngPick.randf() < 0.5 else -1.0
		var bolFree := true
		for vc3Place: Vector3 in arrPlaces:
			var vc2At := _place(vc3Place.x, vc3Place.y)
			if absf(vc2At.x - fltHouse) < LittleScenes.FLT_HOUSE or vc2At.distance_to(_objCrowd.clamp_place(vc2At)) > 0.01 or not _objCrowd.is_clear(vc2At, vc3Place.z):
				bolFree = false
				break
		if bolFree:
			for vc3Place: Vector3 in arrPlaces:
				_objCrowd.keep_spot(_place(vc3Place.x, vc3Place.y), vc3Place.z)
			return true
	return false


## The nearest bench with nobody by it.
func _find_bench(fltMiddle: float) -> bool:
	var arrBenches: Array[float] = []
	for fltAlong: float in Station.ARR_BENCHES:
		arrBenches.append(_nodStation.objStation.get_middle() + fltAlong)
	arrBenches.sort_custom(func(fltA: float, fltB: float) -> bool: return absf(fltA - fltMiddle) < absf(fltB - fltMiddle))
	for fltAt: float in arrBenches:
		_vc2Middle = Vector2(fltAt, Station.FLT_BENCH_OUT)
		if _vc2Middle.distance_to(_objCrowd.clamp_place(_vc2Middle)) > 0.01:
			continue
		if _objCrowd.get_walkers().all(func(objWho: Walker) -> bool: return objWho.vc2Place.distance_to(_vc2Middle) > 1.8):
			_objCrowd.keep_spot(_vc2Middle - Vector2(0.0, 1.1), 1.0)
			return true
	return false


# ------------------------------------------------------------------ who and what

static func _has_option(arrOne: Array, strOption: String) -> bool:
	return arrOne.size() > 4 and strOption in (arrOne[4] as Array)


func _put_person(strKey: String, arrOne: Array) -> void:
	var strWho := str(arrOne[0])
	var dicWho := {}
	match strWho:
		"someone":
			dicWho = PassengerLook.someone(_rngPick)
		"child":
			dicWho = PassengerLook.someone(_rngPick)
			dicWho["child"] = true
		_:
			dicWho = Regulars.look(strWho)
	var vc2At := _place(arrOne[1], arrOne[2])
	var objWho := _nodStage.add_person(dicWho, _objCrowd.to_point(vc2At))
	objWho.bolStays = true
	if _has_option(arrOne, "slow"):
		objWho.fltSpeed *= 0.55
	if _has_option(arrOne, "train"):
		objWho.visible = false
	_dicWho[strKey] = objWho
	_dicPose[strKey] = ""
	_dicFree[strKey] = false
	var strLook := str(arrOne[3])
	match strLook:
		"track":
			_dicLook[strKey] = vc2At - Vector2(0.0, 5.0)
		"left", "right":
			_dicLook[strKey] = vc2At + Vector2((5.0 if strLook == "right" else -5.0) * _fltWay, 0.0)
		_:
			_dicLook[strKey] = strLook
	if _has_option(arrOne, "sit"):
		if objWho.has_move("sit"):
			objWho.bolStraight = true
			_dicPose[strKey] = "sit"
		else: # (Your own model can't: it stands before the bench.)
			objWho.put_at(_objCrowd.to_point(vc2At - Vector2(0.0, 0.9)))


## What someone does while it's not their turn, until it is.
func _rest(strKey: String) -> void:
	var objWho: Walker = _dicWho[strKey]
	objWho.watch(_looks_at.bind(strKey), _pose_of.bind(strKey), func() -> bool: return bool(_dicFree[strKey])) \
		.then(func() -> void: _dicFree[strKey] = false)


func _looks_at(strKey: String) -> Vector3:
	var varLook: Variant = _dicLook[strKey]
	if varLook is Vector2:
		return _objCrowd.to_point(varLook as Vector2)
	if _is_here(str(varLook)):
		return (_dicWho[str(varLook)] as Walker).position
	return (_dicWho[strKey] as Walker).position


func _pose_of(strKey: String) -> String:
	var strPose := str(_dicPose[strKey])
	if strPose != "":
		return strPose
	if _nodStage.is_whistling() or _nodStage.nodTrain.get_speed() > 0.1:
		return "wave"
	return "carry" if (_dicWho[strKey] as Walker).is_holding() else "idle"


func _is_here(strKey: String) -> bool:
	return _dicWho.has(strKey) and is_instance_valid(_dicWho[strKey]) and (_dicWho[strKey] as Walker).visible


func _put_prop(strKey: String, strId: String, vc2At: Vector2, fltRadius: float, fltTurn: float) -> void:
	_take_prop(strKey)
	var nodProp := ModelOverride.instantiate(strId)
	if nodProp == null:
		return
	_nodCast.add_child(nodProp)
	nodProp.set_meta(RegularScenes.STR_META_STAYS, true)
	# (Their front, -Z, to the train, turned as the scene is mirrored.)
	var trnStands := Transform3D(Basis.looking_at(-_nodStation.platform_out(vc2At.x), Vector3.UP) * Basis(Vector3.UP, deg_to_rad(fltTurn) * _fltWay), _objCrowd.to_point(vc2At))
	nodProp.transform = trnStands * nodProp.transform
	if fltRadius > 0.0:
		_objCrowd.add_thing(vc2At, fltRadius)
	_dicProps[strKey] = {"node": nodProp, "at": vc2At}


func _take_prop(strKey: String) -> void:
	if not _dicProps.has(strKey):
		return
	_objCrowd.remove_thing(_dicProps[strKey].at)
	if is_instance_valid(_dicProps[strKey].node):
		(_dicProps[strKey].node as Node3D).queue_free()
	_dicProps.erase(strKey)


# ------------------------------------------------------------------ the beats

## Every beat by itself, those that happen together too.
func _all_beats() -> Array[Array]:
	var arrAll: Array[Array] = []
	for arrBeat: Array in _arrBeats:
		if arrBeat[0] is Array:
			for arrOne: Array in arrBeat:
				arrAll.append(arrOne)
		else:
			arrAll.append(arrBeat)
	return arrAll


## True while the scene goes on: nobody else has a bubble then.
func is_telling() -> bool:
	return _intBeat >= 0 and _intBeat < _arrBeats.size()


func _next() -> void:
	if not is_instance_valid(_nodCast) or not _cbOver.is_valid(): # (The scene is over: the player went on.)
		return
	_intBeat += 1
	if _intBeat >= _arrBeats.size():
		_nodStage.story_over()
		_cbOver.call()
		return
	var arrBeat: Array = _arrBeats[_intBeat]
	var arrNow: Array = arrBeat if arrBeat[0] is Array else [arrBeat]
	_intPending = arrNow.size()
	for arrOne: Array in arrNow:
		_do(arrOne)


func _done() -> void:
	_intPending -= 1
	if _intPending == 0:
		_next.call_deferred()


## Gives someone something to do: cbQueue queues it on them, and the beat is over when they've done it.
func _order(strKey: String, cbQueue: Callable) -> void:
	if not _dicWho.has(strKey) or not is_instance_valid(_dicWho[strKey]):
		_done()
		return
	var objWho: Walker = _dicWho[strKey]
	_dicFree[strKey] = true
	cbQueue.call(objWho)
	objWho.then(_done)
	_rest(strKey)


func _do(arrBeat: Array) -> void:
	var strKey := str(arrBeat[0])
	var objWho: Walker = _dicWho[strKey] if _dicWho.has(strKey) and is_instance_valid(_dicWho[strKey]) else null
	if strKey != "" and objWho == null:
		_done()
		return
	match str(arrBeat[1]):
		"say":
			_say(strKey, str(arrBeat[2]), str(arrBeat[3]) if arrBeat.size() > 3 else "talk", float(arrBeat[4]) if arrBeat.size() > 4 else FLT_SAY)
		"act":
			_order(strKey, func(objOne: Walker) -> void: objOne.act(str(arrBeat[2]), float(arrBeat[3])))
		"pose":
			_dicPose[strKey] = str(arrBeat[2])
			_done()
		"look":
			if arrBeat.size() == 3:
				_dicLook[strKey] = str(arrBeat[2])
			else:
				_dicLook[strKey] = _place(arrBeat[2], arrBeat[3])
			_order(strKey, func(objOne: Walker) -> void: objOne.face(_looks_at(strKey)).wait(0.3))
		"go":
			_order(strKey, func(objOne: Walker) -> void: objOne.walk_to(_objCrowd.to_point(_place(arrBeat[2], arrBeat[3])), "", 0.1))
		"run":
			_order(strKey, func(objOne: Walker) -> void: objOne.run_to(_objCrowd.to_point(_place(arrBeat[2], arrBeat[3])), "", 0.15))
		"to":
			var strTo := str(arrBeat[2])
			if _is_here(strTo):
				_dicLook[strKey] = strTo
				var vc2To := _objCrowd.spot_beside((_dicWho[strTo] as Walker).vc2Place, objWho.vc2Place, FLT_NEAR)
				_order(strKey, func(objOne: Walker) -> void: objOne.walk_to(_objCrowd.to_point(vc2To), "", 0.1))
			else:
				_done()
		"hug":
			var strOther := str(arrBeat[2])
			_dicLook[strKey] = strOther
			_dicLook[strOther] = strKey
			_intPending += 1
			_order(strKey, func(objOne: Walker) -> void: objOne.face(_looks_at(strKey)).hug(FLT_HUG))
			_order(strOther, func(objOne: Walker) -> void: objOne.face(_looks_at(strOther)).hug(FLT_HUG))
		"hold", "push":
			var nodItem := ModelOverride.instantiate(str(arrBeat[2]))
			if nodItem != null:
				objWho.hold(nodItem, float(arrBeat[3]) if arrBeat.size() > 3 else 1.0)
				if str(arrBeat[1]) == "push":
					nodItem.position = Vector3(0.0, 0.0, -FLT_PUSH)
			_done()
		"wear":
			var nodItem := ModelOverride.instantiate(str(arrBeat[2]))
			if nodItem != null:
				objWho.add_child(nodItem)
				objWho.fltTall += float(arrBeat[3]) if arrBeat.size() > 3 else 0.0
			_done()
		"drop":
			objWho.hold(null)
			_done()
		"give":
			var strTo := str(arrBeat[2])
			_order(strKey, func(objOne: Walker) -> void:
				objOne.act("give", 0.9).then(func() -> void:
					if _is_here(strTo):
						objOne.hand_to(_dicWho[strTo])).wait(0.3))
		"board":
			_follow([objWho], 5.0)
			_dicFree[strKey] = true
			_nodStage.board(objWho, _done) # (Gone, then: no _rest().)
		"alight":
			_dicFree[strKey] = true
			_nodStage.alight(objWho, _vc2Middle.x, arrBeat.size() > 2, func() -> void:
				_follow([objWho], 4.0)
				_done())
			_rest(strKey)
		"puff":
			_puff(objWho.position + Vector3.UP * 0.3, str(arrBeat[2]) == "leaves")
			_done()
		"film":
			_follow(_group(objWho), 4.0)
			_wait(0.8)
		"leave":
			_nodStage.go_indoors(objWho)
			_dicFree[strKey] = true
			_done()
		"prop":
			_put_prop(str(arrBeat[2]), str(arrBeat[3]), _place(arrBeat[4], arrBeat[5]), float(arrBeat[6]), float(arrBeat[7]) if arrBeat.size() > 7 else 0.0)
			if arrBeat.size() > 8:
				_take_prop(str(arrBeat[8]))
			_done()
		"gone":
			_take_prop(str(arrBeat[2]))
			_done()
		"puff_at":
			if _dicProps.has(str(arrBeat[2])):
				_puff(_objCrowd.to_point(_dicProps[str(arrBeat[2])].at, 1.9), true)
			_done()
		"roll":
			_roll(str(arrBeat[2]), _place(arrBeat[3], arrBeat[4]), float(arrBeat[5]))
			_done()
		"star":
			_shooting_star()
			_wait(1.8)
		"tail":
			_wait(_nodStage.get_view_wait(), func() -> void:
				_nodStage.film_cab(_strScene, FLT_TAIL)
				_wait(FLT_TAIL))
		"wait":
			_wait(float(arrBeat[2]))
		_:
			push_warning("StoryPlayer: \"%s\" has a beat I don't know: %s" % [_strScene, arrBeat])
			_done()


func _wait(fltSeconds: float, cbThen: Callable = _done) -> void:
	var twnWait := _nodCast.create_tween()
	twnWait.tween_interval(fltSeconds / _nodStage.fltPace)
	twnWait.tween_callback(cbThen)


## A bubble over someone's head, once the camera is there.
func _say(strKey: String, strIcon: String, strMove: String, fltSeconds: float) -> void:
	_order(strKey, func(objOne: Walker) -> void:
		objOne.wait_until(func() -> bool: return _nodStage.may_look(_strScene, _group(objOne), FLT_CUT + fltSeconds + FLT_AFTER)) \
			.then(func() -> void: _follow(_group(objOne), FLT_CUT + fltSeconds + FLT_AFTER)) \
			.act(strMove, FLT_CUT).then(func() -> void:
				arrSaid.append(strIcon)
				objOne.show_icon(strIcon, fltSeconds)) \
			.act(strMove, fltSeconds + FLT_AFTER))


## Someone, whoever of the scene is near them and who they are looking at, if that one isn't far.
func _group(objWho: Walker) -> Array[Walker]:
	var arrGroup: Array[Walker] = [objWho]
	for strKey: String in _dicWho:
		if not _is_here(strKey) or _dicWho[strKey] == objWho:
			continue
		var bolLooks := str(_dicLook[str(_dicWho.find_key(objWho))]) == strKey
		if (_dicWho[strKey] as Walker).vc2Place.distance_to(objWho.vc2Place) < (FLT_LOOKED_AT if bolLooks else FLT_IN_VIEW):
			arrGroup.append(_dicWho[strKey])
	return arrGroup


func _follow(arrWho: Array[Walker], fltSeconds: float) -> void:
	var vc2At := Vector2.ZERO
	for objWho: Walker in arrWho:
		vc2At += objWho.vc2Place / float(arrWho.size())
	vc2At.y = minf(vc2At.y, Station.FLT_BENCH_OUT - 0.8) # (Those on a bench, from in front.)
	_nodStage.follow(_strScene, arrWho, vc2At, fltSeconds, _time_left())


## About how long the beats from this one on take (s).
func _time_left() -> float:
	var fltLeft := 0.0
	for arrBeat: Array in _arrBeats.slice(maxi(_intBeat, 0)):
		var arrOne: Array = arrBeat[0] if arrBeat[0] is Array else arrBeat
		match str(arrOne[1]):
			"say":
				fltLeft += FLT_CUT + FLT_AFTER + (float(arrOne[4]) if arrOne.size() > 4 else FLT_SAY)
			"act":
				fltLeft += float(arrOne[3])
			"wait":
				fltLeft += float(arrOne[2])
			"go", "run", "to", "give", "star", "film", "look":
				fltLeft += 1.8
			"hug", "tail":
				fltLeft += 3.0
			"board", "alight":
				fltLeft += 8.0
	return fltLeft + 2.0 + _nodStage.fltShotLeast * _nodStage.fltPace # (It may have to wait for a view.)


# ------------------------------------------------------------------ effects

## The trolley goes off by itself.
func _roll(strKey: String, vc2To: Vector2, fltSeconds: float) -> void:
	if not _dicProps.has(strKey):
		return
	var nodProp: Node3D = _dicProps[strKey].node
	var vc2From: Vector2 = _dicProps[strKey].at
	_dicProps[strKey].at = vc2To
	var twnRoll := nodProp.create_tween()
	twnRoll.tween_method(func(fltT: float) -> void: nodProp.position = _objCrowd.to_point(vc2From.lerp(vc2To, fltT)), 0.0, 1.0, fltSeconds / _nodStage.fltPace) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _puff(vc3At: Vector3, bolLeaves: bool) -> void:
	var prtPuff := CPUParticles3D.new()
	var mshBit := BoxMesh.new()
	mshBit.size = Vector3(0.13, 0.01, 0.1) if bolLeaves else Vector3(0.06, 0.06, 0.06)
	mshBit.material = LittleScenes.paint(Color(0.85, 0.47, 0.12) if bolLeaves else Color(0.96, 0.98, 1.0))
	prtPuff.mesh = mshBit
	prtPuff.amount = 46
	prtPuff.one_shot = true
	prtPuff.explosiveness = 0.9
	prtPuff.lifetime = 2.2
	prtPuff.speed_scale = _nodStage.fltPace
	prtPuff.direction = Vector3.UP
	prtPuff.spread = 55.0
	prtPuff.initial_velocity_min = 2.0
	prtPuff.initial_velocity_max = 4.2
	prtPuff.gravity = Vector3(0.0, -4.0, 0.0)
	prtPuff.angle_max = 360.0
	prtPuff.position = vc3At
	_nodCast.add_child(prtPuff)
	prtPuff.emitting = true
	var twnGone := prtPuff.create_tween()
	twnGone.tween_interval(5.0 / _nodStage.fltPace)
	twnGone.tween_callback(prtPuff.queue_free)


## Across the sky behind whoever the camera is looking at, over everything in the way.
func _shooting_star() -> void:
	var camNow := _nodCast.get_viewport().get_camera_3d()
	if camNow == null:
		return
	var nodStar := MeshInstance3D.new()
	var mshTrail := CylinderMesh.new()
	mshTrail.top_radius = 0.16
	mshTrail.bottom_radius = 0.0
	mshTrail.height = 6.0
	mshTrail.radial_segments = 8
	var matGlow := StandardMaterial3D.new()
	matGlow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matGlow.albedo_color = Color(1.0, 0.97, 0.82)
	matGlow.disable_fog = true
	mshTrail.material = matGlow
	nodStar.mesh = mshTrail
	_nodCast.add_child(nodStar)
	var vc3Ahead := -camNow.global_basis.z
	vc3Ahead = Vector3(vc3Ahead.x, 0.0, vc3Ahead.z).normalized()
	var vc3Side := vc3Ahead.cross(Vector3.UP)
	var vc3A := camNow.global_position + vc3Ahead * 40.0 - vc3Side * 17.0 + Vector3.UP * 11.0
	var vc3B := camNow.global_position + vc3Ahead * 40.0 + vc3Side * 15.0 + Vector3.UP * 6.0
	nodStar.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (vc3B - vc3A).normalized())), vc3A)
	var twnFly := nodStar.create_tween()
	twnFly.tween_property(nodStar, "global_position", vc3B, 1.5 / _nodStage.fltPace)
	twnFly.tween_callback(nodStar.queue_free)
