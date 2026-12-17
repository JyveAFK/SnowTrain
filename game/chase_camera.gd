class_name ChaseCamera
extends Camera3D
## Follows the train from behind its last car and a little above, easing round curves, never dipping into
## the ground. Hold the right mouse button and move the mouse to swing round the train (it
## drifts back behind when you let go, unless you pressed V to keep the view), mouse wheel
## to come closer or go further. C swaps between this and the fly camera.
##
## Drop it in: a Camera3D in the main scene with this script, `current` ticked; point
## `nodTrain` at the Train, `nodTerrain` at the NoiseTerrain and `camOther` at the fly camera.

@export var nodTrain: Train
@export var nodTerrain: NoiseTerrain
## The camera C swaps to (the fly camera). Optional.
@export var camOther: Camera3D

@export_group("Framing")
## Metres behind the last car.
@export var fltDistance: float = 28.0
@export var fltMinDistance: float = 10.0
@export var fltMaxDistance: float = 160.0
## Metres above the track (at the default distance; it grows as you zoom out).
@export var fltHeight: float = 10.0
## Metres ahead of the middle of the train to look at.
@export var fltLookAhead: float = 12.0
## How quickly the camera catches up (higher = tighter).
@export var fltFollowRate: float = 2.5
## Least height above the ground (m).
@export var fltMinClearance: float = 2.5
@export var fltMouseSensitivity: float = 0.005 # Radians per pixel.

var _fltYaw := 0.0 # Swing round the train (radians, 0 = behind).
var _fltPitch := 0.0 # Extra tilt (radians).
var _bolOrbiting := false
var _bolKeepView := false
var _bolSnap := true


func _ready() -> void:
	if NoiseTerrain.is_compatibility_renderer():
		near = maxf(near, 1.0)
		far = minf(far, 40000.0)


func _unhandled_input(evtInput: InputEvent) -> void:
	if evtInput is InputEventKey and (evtInput as InputEventKey).pressed and not (evtInput as InputEventKey).echo:
		var intKey := (evtInput as InputEventKey).keycode
		if intKey == KEY_C:
			_swap()
		elif intKey == KEY_V and current:
			_bolKeepView = not _bolKeepView
		return
	if not current:
		return
	if evtInput is InputEventMouseButton:
		var evtButton := evtInput as InputEventMouseButton
		if evtButton.button_index == MOUSE_BUTTON_RIGHT:
			_bolOrbiting = evtButton.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _bolOrbiting else Input.MOUSE_MODE_VISIBLE
		elif evtButton.pressed and evtButton.button_index == MOUSE_BUTTON_WHEEL_UP:
			fltDistance = maxf(fltDistance / 1.15, fltMinDistance)
		elif evtButton.pressed and evtButton.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			fltDistance = minf(fltDistance * 1.15, fltMaxDistance)
	elif evtInput is InputEventMouseMotion and _bolOrbiting:
		var vc2Move := (evtInput as InputEventMouseMotion).relative
		_fltYaw = wrapf(_fltYaw - vc2Move.x * fltMouseSensitivity, -PI, PI)
		_fltPitch = clampf(_fltPitch + vc2Move.y * fltMouseSensitivity, -0.3, 1.2)


func _swap() -> void:
	if camOther == null:
		return
	if current:
		camOther.global_transform = global_transform
		camOther.make_current()
	else:
		make_current()
		_bolSnap = true


func _process(fltDelta: float) -> void:
	if not current or nodTrain == null or not nodTrain.visible or nodTrain.arrCars.is_empty():
		return
	if not _bolOrbiting and not _bolKeepView:
		_fltYaw = lerp_angle(_fltYaw, 0.0, 1.0 - exp(-0.6 * fltDelta))
		_fltPitch = lerpf(_fltPitch, 0.0, 1.0 - exp(-0.6 * fltDelta))
	# Follow the car at the back (the way the train is going): the loco when reversing.
	var objTail: TrainCar = nodTrain.arrCars[-1] if nodTrain.get_direction() > 0 else nodTrain.arrCars[0]
	var vc3Fwd := -objTail.global_transform.basis.z * float(nodTrain.get_direction())
	var vc3Flat := Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized()
	var vc3Tail := objTail.global_position - vc3Flat * objTail.fltLength * 0.5
	var vc3Back := (-vc3Flat).rotated(Vector3.UP, _fltYaw)
	var fltUp := fltHeight * (fltDistance / 28.0) + sin(_fltPitch) * fltDistance
	var vc3Want := vc3Tail + vc3Back * fltDistance * cos(_fltPitch) + Vector3.UP * fltUp
	if _bolSnap or global_position.distance_to(vc3Want) > 600.0:
		global_position = vc3Want
		_bolSnap = false
	else:
		global_position = global_position.lerp(vc3Want, 1.0 - exp(-fltFollowRate * fltDelta))
	if nodTerrain != null and nodTerrain.get_cell_count() > 0:
		var fltGround := nodTerrain.get_height(global_position.x, global_position.z)
		global_position.y = maxf(global_position.y, fltGround + fltMinClearance)
	var vc3Middle := (nodTrain.arrCars[0].global_position + nodTrain.arrCars[-1].global_position) * 0.5
	var vc3Look := vc3Middle + vc3Flat * fltLookAhead + Vector3.UP * 2.5
	if global_position.distance_to(vc3Look) > 0.5:
		look_at(vc3Look, Vector3.UP)
