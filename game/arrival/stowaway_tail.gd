class_name StowawayTail
extends Node3D
## A small dog's tail wagging out of the engine's cab, for as long as the boy's puppy is missing (the "puppy" story
## in SlowStories): at stations, and all the way in between.
##
## Drop it in: you don't; the Journey puts one on the engine and calls show_for() after every stop. It goes to
## the engine's CabView marker; the model is the ModelOverride id story/puppy_tail (origin where it comes out of the
## cab, sticking out along -Z).

const STR_TAIL := "story/puppy_tail"
const STR_MARKER := "CabView"
const FLT_OUT := 0.95 # m from the middle of the engine: just inside its cab, over the side.
const FLT_DOWN := 0.35 # m below the marker (a driver's eyes).
const FLT_WAG := 13.0 # Radians a second.
const FLT_WAG_WIDE := 0.55 # Radians to either side.
const FLT_SPELL := 5.0 # s: it wags for a while, then rests a moment.

var _nodTail: Node3D
var _fltTime := 0.0


## Shows it on the side of the engine towards vc3Side (world direction), or hides it.
func show_for(bolAboard: bool, objEngine: TrainCar, vc3Side: Vector3) -> void:
	visible = bolAboard
	set_process(bolAboard)
	if not bolAboard or objEngine == null:
		return
	if _nodTail == null:
		_nodTail = ModelOverride.instantiate(STR_TAIL)
		if _nodTail == null:
			return
		add_child(_nodTail)
	if get_parent() != objEngine:
		if get_parent() != null:
			get_parent().remove_child(self)
		objEngine.add_child(self)
	var nodCab := objEngine.get_marker(STR_MARKER)
	var vc3Cab := objEngine.to_local(nodCab.global_position) if nodCab != null else Vector3(0.0, 2.6, 0.0)
	var fltSide := 1.0 if objEngine.global_basis.x.dot(vc3Side) >= 0.0 else -1.0
	position = Vector3(FLT_OUT * fltSide, vc3Cab.y - FLT_DOWN, vc3Cab.z)
	basis = Basis.looking_at(Vector3(fltSide, 0.0, 0.0), Vector3.UP)


func _process(fltDelta: float) -> void:
	_fltTime += fltDelta
	var fltHow := smoothstep(-0.5, 0.1, sin(_fltTime * TAU / FLT_SPELL))
	if _nodTail != null:
		_nodTail.rotation.y = sin(_fltTime * FLT_WAG) * FLT_WAG_WIDE * fltHow
