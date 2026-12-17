class_name Walker
extends Node3D
## One person (or a carried parcel's bearer) in the arrival scene, doing a list of simple
## things one after another: walk to a point, wait, face a point, hug someone, wave, hold
## something, vanish. The model is any Node3D (a ModelOverride model); while walking it bobs
## and while hugging it leans in. If your model has an AnimationPlayer with "walk", "idle",
## "hug" or "wave" animations they are played as well.
##
## Drop it in: you don't; ArrivalScene makes them. Positions are in the parent's space (the
## Station node, so they follow the floating origin with it).

## Sent when an action that was queued with a tag finishes (to trigger the next beat).
signal reached(strTag: String)

const FLT_WALK_SPEED := 1.4 # m/s
const FLT_TURN_RATE := 8.0 # How quickly it turns to face where it's going.
const FLT_BOB := 0.05 # m up and down a step.
const FLT_STEP_RATE := 9.0 # Radians a second of the bob (about 1.4 steps a second).

var nodModel: Node3D
## Multiplies every speed and wait (the arrival scene's pace).
var fltPace := 1.0

var _arrTodo: Array[Dictionary] = []
var _fltTimer := 0.0
var _fltPhase := 0.0
var _fltLean := 0.0
var _fltLeanWant := 0.0
var _vc3Facing := Vector3.ZERO
var _nodHeld: Node3D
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


## Queues walking to vc3To (strTag is sent with `reached` on arrival, if given).
func walk_to(vc3To: Vector3, strTag: String = "") -> Walker:
	_arrTodo.append({"do": "walk", "to": vc3To, "tag": strTag})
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


## Carries nodItem in front (null: puts down whatever it carries, freeing it).
func hold(nodItem: Node3D) -> void:
	if _nodHeld != null and is_instance_valid(_nodHeld):
		_nodHeld.queue_free()
	_nodHeld = nodItem
	if nodItem == null:
		return
	if nodItem.get_parent() != null:
		nodItem.get_parent().remove_child(nodItem)
	add_child(nodItem)
	nodItem.position = Vector3(0.0, 0.75, -0.38)
	nodItem.rotation = Vector3.ZERO
	nodItem.scale = Vector3.ONE * 0.6


## Gives what it carries to another walker.
func hand_to(objOther: Walker) -> void:
	var nodItem := _nodHeld
	_nodHeld = null
	if nodItem != null and is_instance_valid(nodItem):
		objOther.hold(nodItem)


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
		"face":
			var vc3Look: Vector3 = dicNow.to - position
			_vc3Facing = Vector3(vc3Look.x, 0.0, vc3Look.z)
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


func _done(dicNow: Dictionary) -> void:
	_arrTodo.pop_front()
	if str(dicNow.tag) != "":
		reached.emit(str(dicNow.tag))


## Standing still: the bob settles, the idle animation plays.
func _settle(fltDelta: float) -> void:
	_fltBob = move_toward(_fltBob, 0.0, fltDelta * 0.5)
	if _arrTodo.is_empty() or str(_arrTodo[0].do) == "wait":
		_play("idle")


func _play(strName: String) -> void:
	if _plyAnim == null or _strAnimNow == strName or not _plyAnim.has_animation(strName):
		return
	_strAnimNow = strName
	_plyAnim.play(strName)
