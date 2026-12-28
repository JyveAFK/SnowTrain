class_name Walker
extends Node3D
## One person (or a carried parcel's bearer) in the arrival scene, doing a list of simple
## things one after another: walk to a point, wait, face a point, hug someone, wave, hold
## something, vanish. The model is any Node3D (a ModelOverride model); while walking it bobs
## and while hugging it leans in. If your model has an AnimationPlayer with "walk", "idle",
## "hug" or "wave" animations they are played as well.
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
const FLT_BOB := 0.05 # m up and down a step.
const FLT_STEP_RATE := 9.0 # Radians a second of the bob (about 1.4 steps a second).
const FLT_GETTING_GOING := 5.0 # m/s² when starting and turning.
const FLT_SLOWING := 1.8 # m/s² before standing still.
const FLT_THINK := 0.1 # s between looks at where to go.
const FLT_STEP := 0.05 # s, longest step at once (a slow frame takes several).
const FLT_SQUEEZE_AFTER := 0.9 # s of that before it makes itself small to get past.
const FLT_SQUEEZE := 0.84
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
var _plyAnim: AnimationPlayer
var _strAnimNow := ""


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
	_plyAnim = nodModel.find_child("AnimationPlayer", true, false) as AnimationPlayer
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


## The same, straight there and round nobody (through a door).
func walk_straight_to(vc3To: Vector3, strTag: String = "", fltNear: float = 0.06) -> Walker:
	_arrTodo.append({"do": "walk", "to": vc3To, "tag": strTag, "near": fltNear, "straight": true})
	return self


## Walks to wherever cbWhere says now (a Vector2 PlatformCrowd place, like a spot in a queue), waits
## there looking at vc3Look, and carries on once cbUntil says true.
func queue_at(cbWhere: Callable, vc3Look: Vector3, cbUntil: Callable) -> Walker:
	_arrTodo.append({"do": "queue", "where": cbWhere, "look": vc3Look, "until": cbUntil, "tag": ""})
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


## Runs cbDo when it gets here in the list (to hand something over, take a step, ...).
func then(cbDo: Callable) -> Walker:
	_arrTodo.append({"do": "call", "call": cbDo, "tag": ""})
	return self


## Shrinks away and frees itself.
func vanish() -> Walker:
	_arrTodo.append({"do": "vanish", "time": 0.35, "tag": ""})
	return self


## Carries nodItem in front (null: puts down everything it carries, freeing it), on top of what it has
## already.
func hold(nodItem: Node3D) -> void:
	if nodItem == null:
		for nodOld: Node3D in _arrHeld:
			if is_instance_valid(nodOld):
				nodOld.queue_free()
		_arrHeld.clear()
		return
	if nodItem.get_parent() != null:
		nodItem.get_parent().remove_child(nodItem)
	add_child(nodItem)
	nodItem.position = Vector3(0.0, 0.75 + FLT_STACK * float(_arrHeld.size()), -0.38)
	nodItem.rotation = Vector3.ZERO
	nodItem.scale = Vector3.ONE * 0.6
	_arrHeld.append(nodItem)


## Gives what it carries (the top one) to another walker.
func hand_to(objOther: Walker) -> void:
	var nodItem: Node3D = _arrHeld.pop_back() if not _arrHeld.is_empty() else null
	if nodItem != null and is_instance_valid(nodItem):
		objOther.hold(nodItem)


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
	if _arrTodo.is_empty():
		_settle(fltDelta)
		return
	var dicNow: Dictionary = _arrTodo[0]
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
			_play("walk")
			if vc3Gap.length() <= fltStep:
				position = vc3To
				_done(dicNow)
			else:
				position += vc3Gap.normalized() * fltStep
				_vc3Facing = Vector3(vc3Gap.x, 0.0, vc3Gap.z)
				_fltPhase += FLT_STEP_RATE * fltPace * fltDelta
				_fltBob = absf(sin(_fltPhase)) * FLT_BOB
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
		"face":
			_look_at(dicNow.to)
			_done(dicNow)
		"call":
			(dicNow.call as Callable).call()
			_done(dicNow)
		"wait", "hug", "wave", "vanish":
			_settle(fltDelta)
			if str(dicNow.do) == "hug":
				_fltLeanWant = 1.0
				_play("hug")
			elif str(dicNow.do) == "wave":
				_play("wave")
				_fltBob = absf(sin(_fltTimer * 10.0)) * 0.08 # A little hop.
			elif str(dicNow.do) == "vanish":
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
		_watch_for_stuck(fltGap, fltStep)
		if _fltStuck > 1.2 and fltGap < 0.8 and fltNear >= 0.1:
			_stand()
			return true # Someone stands just there: near enough.
		_fltThink -= fltStep
		if _fltThink <= 0.0 or bolStraight:
			_fltThink = FLT_THINK
			_vc2Want = (vc2To - vc2Place) / fltGap * minf(fltSpeed, sqrt(2.0 * FLT_SLOWING * fltGap) + 0.08) if bolStraight \
					else _objCrowd.steer(self, vc2To, fltSpeed)
			if bolStraight and _fltStuck < FLT_SQUEEZE_AFTER and not _bolGaveUp and _objCrowd.is_blocked(self, vc2To):
				_vc2Want = Vector2.ZERO
		vc2Speed = vc2Speed.move_toward(_vc2Want, FLT_GETTING_GOING * fltStep)
		var vc2Next := vc2Place + vc2Speed * fltStep
		vc2Place = vc2Next if bolStraight else _objCrowd.keep_apart(self, vc2Next)
		_fltPhase += FLT_STEP_RATE * fltStep * vc2Speed.length() / FLT_WALK_SPEED
	_stand()
	if vc2Speed.length() > 0.15:
		_play("walk")
		_vc3Facing = _objCrowd.to_direction(vc2Place, vc2Speed)
		_fltBob = absf(sin(_fltPhase)) * FLT_BOB
	else:
		_play("idle")
		_fltBob = move_toward(_fltBob, 0.0, fltTime * 0.5)
	return false


## Someone who gets no nearer for a while (boxed in) goes straight through, so a scene never hangs.
func _watch_for_stuck(fltGap: float, fltStep: float) -> void:
	if fltGap < _fltNearest - 0.2:
		_fltNearest = fltGap
		_fltStuck = 0.0
		return
	_fltStuck += fltStep
	if _fltStuck > FLT_PATIENCE and not _bolGaveUp:
		_bolGaveUp = true
		bolStraight = true
		_objCrowd.intGaveUp += 1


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
		_play("idle")


func _play(strName: String) -> void:
	if _plyAnim == null or _strAnimNow == strName or not _plyAnim.has_animation(strName):
		return
	_strAnimNow = strName
	_plyAnim.play(strName)
