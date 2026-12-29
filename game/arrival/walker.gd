class_name Walker
extends Node3D
## One person (or a carried parcel's bearer) in the arrival scene, doing a list of simple
## things one after another: walk or run to a point, wait, face a point, hug someone, wave, sit, hold
## something, act() out one of the PersonMoves animations, watch the train go, vanish. The model is any
## Node3D (a ModelOverride model) and plays its own animations (PersonMoves); one without any bobs while
## walking, leans in for a hug and hops for a wave. show_icon() puts a small picture over its head.
##
## With a PlatformCrowd (join()) it walks round everyone and everything on the platform, getting
## going and slowing down gently; without one it walks straight.
##
## Drop it in: you don't; ArrivalScene makes them. Positions are in the parent's space (the
## Station node, so they follow the floating origin with it).

## Sent when an action that was queued with a tag finishes (to trigger the next beat).
signal reached(strTag: String)

const FLT_WALK_SPEED := 1.4 # m/s
const FLT_TURN_RATE := 8.0 # How quickly it turns to face where it's going.
const FLT_STACK := 0.34 # m between the things it carries, one on top of the other.
const FLT_RUN := 2.1 # Running is this much faster than walking.
const FLT_HAND := 0.75 # m above the ground and in front of it that it holds things.
const FLT_HAND_AHEAD := 0.38
const STR_ICONS := "res://game/arrival/icons/%s.svg"
const FLT_ICON := 0.42 # m across.
const FLT_BOB := 0.05 # m up and down a step.
const FLT_STEP_RATE := 9.0 # Radians a second of the bob (about 1.4 steps a second).
const FLT_GETTING_GOING := 5.0 # m/s² when starting and turning.
const FLT_SLOWING := 1.8 # m/s² before standing still.
const FLT_THINK := 0.1 # s between looks at where to go.
const FLT_STEP := 0.05 # s, longest step at once (a slow frame takes several).
const FLT_SQUEEZE_AFTER := 0.9 # s of that before it makes itself small to get past.
const FLT_SQUEEZE := 0.84
const FLT_ASIDE_TIME := 1.2 # s at most to step out of someone's way.
const FLT_PATIENCE := 4.0 # s without getting nearer before it goes straight through.

var nodModel: Node3D
## Multiplies every speed and wait (the arrival scene's pace).
var fltPace := 1.0
## How fast this one walks (m/s).
var fltSpeed := FLT_WALK_SPEED
## Where it stands on the platform and how fast it goes (PlatformCrowd places; only with a crowd).
var vc2Place := Vector2.ZERO
var vc2Speed := Vector2.ZERO
## Going straight, round nobody (through a door).
var bolStraight := false
## Stays on the platform when the scene is over and the train leaves (ArrivalScene).
var bolStays := false
## How tall it is (m), for the icons over its head.
var fltTall := 1.7

var _objCrowd: PlatformCrowd
var _vc2Want := Vector2.ZERO
var _fltThink := 0.0
var _fltNearest := INF # Nearest it has been to where it's going, and for how long.
var _fltStuck := 0.0
var _bolGaveUp := false
var _arrTodo: Array[Dictionary] = []
var _fltTimer := 0.0
var _fltPhase := 0.0
var _fltLean := 0.0
var _fltLeanWant := 0.0
var _vc3Facing := Vector3.ZERO
var _arrHeld: Array[Node3D] = []
var _fltBob := 0.0 # m the model is lifted now.
var _trnBase := Transform3D.IDENTITY # The model's own transform (your model map's turn and scale).
var _objMoves: PersonMoves
var _sprIcon: Sprite3D
var _bolRuns := false
var _vc2Aside := Vector2.INF # Where it steps to, out of someone's way (INF: nowhere).
var _fltAside := 0.0


## Makes a walker standing at vc3At round nodNewModel (which it takes as its child).
func setup(nodNewModel: Node3D, vc3At: Vector3) -> void:
	nodModel = nodNewModel
	if nodModel.get_parent() != null:
		nodModel.get_parent().remove_child(nodModel)
	add_child(nodModel)
	# Keep the model's own turn and scale (your model map's), but stand it here.
	_trnBase = Transform3D(nodModel.transform.basis, Vector3(0.0, nodModel.transform.origin.y, 0.0))
	nodModel.transform = _trnBase
	position = vc3At
	_objMoves = PersonMoves.new(nodModel)
	_play("idle")


## Joins the people on a platform: from now on it walks round them.
func join(objCrowd: PlatformCrowd) -> void:
	_objCrowd = objCrowd
	vc2Place = objCrowd.to_place(position)
	objCrowd.add_walker(self)


## Queues walking to vc3To (strTag is sent with `reached` on arrival, if given); within fltNear is
## near enough.
func walk_to(vc3To: Vector3, strTag: String = "", fltNear: float = 0.06) -> Walker:
	_arrTodo.append({"do": "walk", "to": vc3To, "tag": strTag, "near": fltNear})
	return self


## The same, running.
func run_to(vc3To: Vector3, strTag: String = "", fltNear: float = 0.06) -> Walker:
	_arrTodo.append({"do": "walk", "to": vc3To, "tag": strTag, "near": fltNear, "run": true})
	return self


## The same as walk_to(), straight there and round nobody (through a door).
func walk_straight_to(vc3To: Vector3, strTag: String = "", fltNear: float = 0.06) -> Walker:
	_arrTodo.append({"do": "walk", "to": vc3To, "tag": strTag, "near": fltNear, "straight": true})
	return self


## Walks to wherever cbWhere says now (a Vector2 PlatformCrowd place, like a spot in a queue), waits
## there looking at vc3Look, and carries on once cbUntil says true.
func queue_at(cbWhere: Callable, vc3Look: Vector3, cbUntil: Callable, bolRun: bool = false) -> Walker:
	_arrTodo.append({"do": "queue", "where": cbWhere, "look": vc3Look, "until": cbUntil, "tag": "", "run": bolRun})
	return self


## Stands still until cbUntil says true.
func wait_until(cbUntil: Callable) -> Walker:
	_arrTodo.append({"do": "until", "until": cbUntil, "tag": ""})
	return self


func wait(fltSeconds: float, strTag: String = "") -> Walker:
	_arrTodo.append({"do": "wait", "time": fltSeconds, "tag": strTag})
	return self


func face(vc3Point: Vector3) -> Walker:
	_arrTodo.append({"do": "face", "to": vc3Point, "tag": ""})
	return self


## Leans in towards whoever it faces for fltSeconds (do the same on the other one).
func hug(fltSeconds: float, strTag: String = "") -> Walker:
	_arrTodo.append({"do": "hug", "time": fltSeconds, "tag": strTag})
	return self


func wave(fltSeconds: float, strTag: String = "") -> Walker:
	_arrTodo.append({"do": "wave", "time": fltSeconds, "tag": strTag})
	return self


## Acts out one of the PersonMoves animations ("talk", "cheer", "give", ...) for fltSeconds.
func act(strMove: String, fltSeconds: float, strTag: String = "") -> Walker:
	_arrTodo.append({"do": "act", "move": strMove, "time": fltSeconds, "tag": strTag})
	return self


## Stands (or sits: whatever cbMove says to play) looking at wherever cbWhere says now, until cbUntil
## says true.
func watch(cbWhere: Callable, cbMove: Callable, cbUntil: Callable) -> Walker:
	_arrTodo.append({"do": "watch", "where": cbWhere, "move": cbMove, "until": cbUntil, "tag": ""})
	return self


## Sits down where it is (on a bench: no walking round anything) until cbUntil says true.
func sit(cbUntil: Callable) -> Walker:
	_arrTodo.append({"do": "sit", "until": cbUntil, "tag": ""})
	return self


## Everything it has to do comes fltSeconds later (it turns to where it looks first).
func hold_back(fltSeconds: float) -> void:
	var intAt := 0
	while intAt < _arrTodo.size() and str(_arrTodo[intAt].do) == "face":
		intAt += 1
	_arrTodo.insert(intAt, {"do": "wait", "time": fltSeconds, "tag": ""})


## Runs cbDo when it gets here in the list (to hand something over, take a step, ...).
func then(cbDo: Callable) -> Walker:
	_arrTodo.append({"do": "call", "call": cbDo, "tag": ""})
	return self


## Shrinks away and frees itself.
func vanish() -> Walker:
	_arrTodo.append({"do": "vanish", "time": 0.35, "tag": ""})
	return self


## Carries nodItem in front (null: puts down everything it carries, freeing it), on top of what it has
## already, at fltSize of its own size.
func hold(nodItem: Node3D, fltSize: float = 0.6) -> void:
	if nodItem == null:
		for nodOld: Node3D in _arrHeld:
			if is_instance_valid(nodOld):
				nodOld.queue_free()
		_arrHeld.clear()
		return
	if nodItem.get_parent() != null:
		nodItem.get_parent().remove_child(nodItem)
	add_child(nodItem)
	nodItem.position = Vector3(0.0, (FLT_HAND + FLT_STACK * float(_arrHeld.size())) * minf(fltTall / 1.7, 1.0), -FLT_HAND_AHEAD)
	nodItem.rotation = Vector3.ZERO
	nodItem.scale = Vector3.ONE * fltSize
	_arrHeld.append(nodItem)


## Gives what it carries (the top one) to another walker.
func hand_to(objOther: Walker) -> void:
	var nodItem := let_go()
	if nodItem != null:
		objOther.hold(nodItem, nodItem.scale.x)


## Lets go of the top thing it carries, for the caller to put somewhere. Null: it had nothing.
func let_go() -> Node3D:
	var nodItem: Node3D = _arrHeld.pop_back() if not _arrHeld.is_empty() else null
	return nodItem if nodItem != null and is_instance_valid(nodItem) else null


## Shows a small picture (a file in game/arrival/icons/) over its head for fltSeconds.
func show_icon(strIcon: String, fltSeconds: float) -> void:
	if _sprIcon != null and is_instance_valid(_sprIcon):
		_sprIcon.queue_free()
	var texIcon := load(STR_ICONS % strIcon) as Texture2D
	if texIcon == null:
		return
	_sprIcon = Sprite3D.new()
	_sprIcon.texture = texIcon
	_sprIcon.pixel_size = FLT_ICON / float(texIcon.get_width())
	_sprIcon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprIcon.render_priority = 1 # After the glow of lit carriage windows, or it shines through.
	_sprIcon.position = Vector3.UP * (fltTall + 0.38)
	_sprIcon.scale = Vector3.ONE * 0.05
	add_child(_sprIcon)
	var twnPop := _sprIcon.create_tween()
	twnPop.tween_property(_sprIcon, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	twnPop.tween_interval(maxf(fltSeconds / fltPace - 0.4, 0.1))
	twnPop.tween_property(_sprIcon, "scale", Vector3.ONE * 0.05, 0.15)
	twnPop.tween_callback(_sprIcon.queue_free)


## True while it carries (or pushes) something.
func is_holding() -> bool:
	return not _arrHeld.is_empty()


## True when the model has that animation itself.
func has_move(strMove: String) -> bool:
	return _objMoves != null and _objMoves.has(strMove)


## The PersonMoves animation it's doing (for SceneReplay).
func get_move() -> String:
	return _objMoves.get_now() if _objMoves != null else ""


## Puts it somewhere at once.
func put_at(vc3At: Vector3) -> void:
	position = vc3At
	if _objCrowd != null:
		vc2Place = _objCrowd.to_place(vc3At)


## True while it's on its way somewhere (not while it stands in a queue).
func is_walking() -> bool:
	return vc2Speed.length_squared() > 0.01


## True when it has nothing left to do.
func is_idle() -> bool:
	return _arrTodo.is_empty()


func _process(fltDelta: float) -> void:
	_fltLean = move_toward(_fltLean, _fltLeanWant, fltDelta * 2.5 * fltPace)
	if nodModel != null and is_instance_valid(nodModel):
		# Lean forward (towards -Z, where it faces) about its feet, and the bob.
		nodModel.transform = Transform3D(Basis(Vector3.RIGHT, -_fltLean * 0.35), Vector3.UP * _fltBob) * _trnBase
	if _vc3Facing.length_squared() > 0.0001:
		var fltWant := atan2(-_vc3Facing.x, -_vc3Facing.z)
		rotation.y = lerp_angle(rotation.y, fltWant, minf(1.0, FLT_TURN_RATE * fltDelta * fltPace))
	if _vc2Aside != Vector2.INF:
		_step_aside(fltDelta * fltPace)
		return
	if _arrTodo.is_empty():
		_settle(fltDelta)
		return
	var dicNow: Dictionary = _arrTodo[0]
	_bolRuns = bool(dicNow.get("run", false))
	match str(dicNow.do):
		"walk":
			if _objCrowd != null:
				bolStraight = bool(dicNow.get("straight", false)) or _bolGaveUp
				if _walk_round(_objCrowd.to_place(dicNow.to), float(dicNow.near), fltDelta * fltPace):
					_stop_walking(_walks_on())
					_done(dicNow)
				return
			var vc3To: Vector3 = dicNow.to
			var vc3Gap := vc3To - position
			var fltStep := FLT_WALK_SPEED * fltPace * fltDelta
			_play(_going())
			if vc3Gap.length() <= fltStep:
				position = vc3To
				_done(dicNow)
			else:
				position += vc3Gap.normalized() * fltStep
				_vc3Facing = Vector3(vc3Gap.x, 0.0, vc3Gap.z)
				_fltPhase += FLT_STEP_RATE * fltPace * fltDelta
				_fltBob = _bob()
		"queue":
			if bool((dicNow.until as Callable).call()):
				_stop_walking(true)
				_done(dicNow)
				return
			bolStraight = _bolGaveUp
			if _walk_round((dicNow.where as Callable).call(), 0.06, fltDelta * fltPace):
				_stop_walking(false)
				_look_at(dicNow.look)
				_settle(fltDelta)
		"until":
			_settle(fltDelta)
			if bool((dicNow.until as Callable).call()):
				_done(dicNow)
		"watch":
			_settle(fltDelta)
			_look_at((dicNow.where as Callable).call())
			_play(str((dicNow.move as Callable).call()))
			if bool((dicNow.until as Callable).call()):
				_done(dicNow)
		"sit":
			bolStraight = true # (On the bench: that's no walking into it.)
			_play("sit")
			if bool((dicNow.until as Callable).call()):
				bolStraight = false
				_done(dicNow)
		"face":
			_look_at(dicNow.to)
			_done(dicNow)
		"call":
			(dicNow.call as Callable).call()
			_done(dicNow)
		"wait", "hug", "wave", "act", "vanish":
			_settle(fltDelta)
			match str(dicNow.do):
				"hug":
					_play("hug")
					_fltLeanWant = 0.0 if has_move("hug") else 1.0
				"wave":
					_play("wave")
					_hop(0.0 if has_move("wave") else 0.08)
				"act":
					var strMove := str(dicNow.move)
					_play(strMove)
					if not has_move(strMove): # Something like it, for a model without.
						match strMove:
							"cheer":
								_hop(0.16)
							"whistle":
								_hop(0.08)
							"give", "throw", "shake_hands", "sad":
								_fltLeanWant = 0.6
							"play":
								_hop(0.05)
							"pick_up":
								_fltLeanWant = 1.8 if _fltTimer < float(dicNow.time) * 0.5 else 0.0
				"vanish":
					scale = Vector3.ONE * maxf(1.0 - _fltTimer / float(dicNow.time), 0.01)
			_fltTimer += fltDelta * fltPace
			if _fltTimer >= float(dicNow.time):
				_fltTimer = 0.0
				_fltLeanWant = 0.0
				if str(dicNow.do) == "vanish":
					_arrTodo.clear()
					queue_free()
					return
				_done(dicNow)


## Goes on towards a place, round the others. True once it's there.
func _walk_round(vc2To: Vector2, fltNear: float, fltTime: float) -> bool:
	var fltLeft := fltTime
	var fltFast := fltSpeed * (FLT_RUN if _bolRuns else 1.0)
	while fltLeft > 0.0:
		var fltStep := minf(fltLeft, FLT_STEP)
		fltLeft -= fltStep
		var fltGap := vc2Place.distance_to(vc2To)
		if fltGap <= maxf(fltNear, vc2Speed.length() * fltStep):
			if fltNear < 0.1 and not bolStraight:
				vc2Place = _objCrowd.keep_apart(self, vc2To)
			elif fltNear < 0.1:
				vc2Place = vc2To
			_stand()
			return true
		_watch_for_stuck(vc2To, fltGap, fltStep)
		if _fltStuck > 1.2 and fltGap < 0.8 and fltNear >= 0.1:
			_stand()
			return true # Someone stands just there: near enough.
		_fltThink -= fltStep
		if _fltThink <= 0.0 or bolStraight:
			_fltThink = FLT_THINK
			_vc2Want = (vc2To - vc2Place) / fltGap * minf(fltFast, sqrt(2.0 * FLT_SLOWING * fltGap) + 0.08) if bolStraight \
					else _objCrowd.steer(self, vc2To, fltFast)
			if bolStraight and _fltStuck < FLT_SQUEEZE_AFTER and not _bolGaveUp and _objCrowd.is_blocked(self, vc2To):
				_vc2Want = Vector2.ZERO
		vc2Speed = vc2Speed.move_toward(_vc2Want, FLT_GETTING_GOING * fltStep)
		var vc2Next := vc2Place + vc2Speed * fltStep
		vc2Place = vc2Next if bolStraight else _objCrowd.keep_apart(self, vc2Next)
		_fltPhase += FLT_STEP_RATE * fltStep * vc2Speed.length() / FLT_WALK_SPEED
	_stand()
	if vc2Speed.length() > 0.15:
		_play(_going())
		_vc3Facing = _objCrowd.to_direction(vc2Place, vc2Speed)
		_fltBob = _bob()
	else:
		_play(_resting())
		_fltBob = move_toward(_fltBob, 0.0, fltTime * 0.5)
	return false


## Someone who gets no nearer for a while (boxed in) goes straight through, so a scene never hangs.
func _watch_for_stuck(vc2To: Vector2, fltGap: float, fltStep: float) -> void:
	if fltGap < _fltNearest - 0.2:
		_fltNearest = fltGap
		_fltStuck = 0.0
		return
	_fltStuck += fltStep
	if _fltStuck > FLT_SQUEEZE_AFTER and not _bolGaveUp:
		_objCrowd.ask_to_make_way(self, vc2To)
	if _fltStuck > FLT_PATIENCE and not _bolGaveUp:
		_bolGaveUp = true
		bolStraight = true
		_objCrowd.intGaveUp += 1


## True when it could step out of objFor's way: standing about (not hugging someone, sitting or in a
## doorway), or itself held up on its way.
func can_make_way(objFor: Walker) -> bool:
	if bolStraight or _vc2Aside != Vector2.INF or not visible:
		return false
	if _arrTodo.is_empty():
		return true
	match str(_arrTodo[0].do):
		"wait", "until", "watch", "wave":
			return true
		"walk", "queue":
			return vc2Speed.length() < 0.25 and get_instance_id() > objFor.get_instance_id()
	return false


## Steps over to vc2To, then goes on with what it was doing.
func make_way(vc2To: Vector2) -> void:
	_vc2Aside = vc2To
	_fltAside = 0.0


func _step_aside(fltTime: float) -> void:
	_fltAside += fltTime
	vc2Speed = (_vc2Aside - vc2Place).limit_length(1.0)
	vc2Place = _objCrowd.keep_apart(self, vc2Place.move_toward(_vc2Aside, fltTime))
	_fltPhase += FLT_STEP_RATE * fltTime
	_fltBob = _bob()
	_stand()
	_play("carry_walk" if not _arrHeld.is_empty() else "walk")
	if _fltAside > FLT_ASIDE_TIME or vc2Place.distance_to(_vc2Aside) < 0.06:
		_vc2Aside = Vector2.INF
		vc2Speed = Vector2.ZERO


## True when it has got no nearer for a moment.
func is_held_up() -> bool:
	return _fltStuck > 0.4


## The room it takes (m): less when squeezing past the others.
func squeeze(fltRoom: float) -> float:
	return fltRoom * FLT_SQUEEZE if _fltStuck > FLT_SQUEEZE_AFTER else fltRoom


func _stop_walking(bolKeepGoing: bool) -> void:
	_fltNearest = INF
	_fltStuck = 0.0
	_bolGaveUp = false
	bolStraight = bolKeepGoing and _goes_straight_on()
	_fltThink = 0.0
	if not bolKeepGoing:
		vc2Speed = Vector2.ZERO


## True when the thing after this one is walking too, so it needn't stop in between.
func _walks_on() -> bool:
	for intI: int in range(1, _arrTodo.size()):
		if str(_arrTodo[intI].do) != "call":
			return str(_arrTodo[intI].do) == "walk"
	return false


## True when that walk is straight, through a door.
func _goes_straight_on() -> bool:
	for intI: int in range(1, _arrTodo.size()):
		if str(_arrTodo[intI].do) != "call":
			return bool(_arrTodo[intI].get("straight", false))
	return false


func _stand() -> void:
	position = _objCrowd.to_point(vc2Place)


func _look_at(vc3Point: Vector3) -> void:
	var vc3Look := vc3Point - position
	_vc3Facing = Vector3(vc3Look.x, 0.0, vc3Look.z)


func _done(dicNow: Dictionary) -> void:
	_arrTodo.pop_front()
	if str(dicNow.tag) != "":
		reached.emit(str(dicNow.tag))


## Standing still: the bob settles, the idle animation plays.
func _settle(fltDelta: float) -> void:
	_fltBob = move_toward(_fltBob, 0.0, fltDelta * 0.5)
	if _arrTodo.is_empty() or str(_arrTodo[0].do) in ["wait", "until", "queue"]:
		_play(_resting())


func _going() -> String:
	return "run" if _bolRuns else "carry_walk" if not _arrHeld.is_empty() else "walk"


func _resting() -> String:
	return "carry" if not _arrHeld.is_empty() else "idle"


## Up and down with each step, for a model that doesn't walk by itself.
func _bob() -> float:
	return 0.0 if has_move("walk") else absf(sin(_fltPhase)) * FLT_BOB


func _hop(fltHigh: float) -> void:
	if fltHigh > 0.0:
		_fltBob = absf(sin(_fltTimer * 10.0)) * fltHigh


func _play(strMove: String) -> void:
	if _objMoves != null:
		_objMoves.play(strMove)
