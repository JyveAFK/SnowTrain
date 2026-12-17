class_name ChaseCamera
extends Camera3D
## The train's camera, with three views that C cycles through, then the fly camera, then
## back to the first:
## - Chase: behind and above the train, swinging round its middle. Hold the right mouse
##   button and move the mouse to swing round (it drifts back behind when you let go, unless
##   you pressed V to keep the view), mouse wheel closer / further.
## - Front: on the front of the loco, looking along the line ahead of it.
## - Rear: on the back of the last carriage, looking back along the line.
## In the front and rear views the right mouse turns your head (it eases back when you let go).
##
## The chase view orbits the MIDDLE of the train at fltDistance plus half the train's length
## and always looks at that middle (a little ahead of it when behind the train), so a full
## swing round keeps the whole train in view. It smooths the angle round the train, not the
## position, so on curves it swings round instead of cutting across.
## In a tunnel, the chase view follows along the line inside the bore (never up through the
## mountain).
##
## Drop it in: a Camera3D in the main scene with this script, `current` ticked; point
## `nodTrain` at the Train, `nodTerrain` at the NoiseTerrain and `camOther` at the fly camera.

enum View { CHASE, FRONT, REAR }

@export var nodTrain: Train
@export var nodTerrain: NoiseTerrain
## The camera C swaps to after the rear view (the fly camera). Optional.
@export var camOther: Camera3D

@export_group("Chase")
## Metres from the end of the train (behind it, or round it while you swing round).
@export var fltDistance: float = 28.0
@export var fltMinDistance: float = 10.0
@export var fltMaxDistance: float = 160.0
## Metres above the track (at the default distance; it grows as you zoom out).
@export var fltHeight: float = 10.0
## Metres ahead of the middle of the train to look at when behind it (fades out as you swing round).
@export var fltLookAhead: float = 12.0
## How quickly the camera swings round after the train on curves (higher = tighter).
@export var fltFollowRate: float = 2.5
## Least height above the ground (m).
@export var fltMinClearance: float = 2.5
@export var fltMouseSensitivity: float = 0.005 # Radians per pixel.

@export_group("Front and rear")
## Height above the rails (m) and how far out from the end of the train.
@export var fltCabHeight: float = 3.7
@export var fltCabOut: float = 0.6
## Metres along the line ahead (or behind) to look at, so the view follows curves.
@export var fltCabLook: float = 60.0
@export var fltCabFov: float = 70.0

@export_group("In a tunnel")
## Height above the rails for the chase view inside a tunnel (keep under the bore's crown).
@export var fltTunnelHeight: float = 3.9

## The view in use while this camera is current.
var enmView := View.CHASE

var _fltYaw := 0.0 # Swing round the train (radians, 0 = behind).
var _fltPitch := 0.0 # Extra tilt (radians).
var _fltHeading := 0.0 # Smoothed direction the camera sits behind (radians round Y).
var _fltTunnelBlend := 0.0 # 0 outside, 1 following inside a tunnel.
var _fltChaseFov := 60.0
var _bolOrbiting := false
var _bolKeepView := false
var _bolSnap := true


func _ready() -> void:
	_fltChaseFov = fov
	if NoiseTerrain.is_compatibility_renderer():
		near = maxf(near, 1.0)
		far = minf(far, 40000.0)


func _unhandled_input(evtInput: InputEvent) -> void:
	if evtInput is InputEventKey and (evtInput as InputEventKey).pressed and not (evtInput as InputEventKey).echo:
		var intKey := (evtInput as InputEventKey).keycode
		if intKey == KEY_C:
			_cycle()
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
		elif evtButton.pressed and evtButton.button_index == MOUSE_BUTTON_WHEEL_UP and enmView == View.CHASE:
			fltDistance = maxf(fltDistance / 1.15, fltMinDistance)
		elif evtButton.pressed and evtButton.button_index == MOUSE_BUTTON_WHEEL_DOWN and enmView == View.CHASE:
			fltDistance = minf(fltDistance * 1.15, fltMaxDistance)
	elif evtInput is InputEventMouseMotion and _bolOrbiting:
		var vc2Move := (evtInput as InputEventMouseMotion).relative
		_fltYaw = wrapf(_fltYaw - vc2Move.x * fltMouseSensitivity, -PI, PI)
		_fltPitch = clampf(_fltPitch + vc2Move.y * fltMouseSensitivity, -0.3 if enmView == View.CHASE else -0.6, 1.2 if enmView == View.CHASE else 0.6)


## C: chase -> front -> rear -> fly camera -> chase.
func _cycle() -> void:
	if not current:
		make_current()
		set_view(View.CHASE)
		return
	if enmView == View.REAR:
		if camOther != null:
			camOther.global_transform = global_transform
			camOther.make_current()
			_release_mouse()
			return
		set_view(View.CHASE)
		return
	set_view(View.FRONT if enmView == View.CHASE else View.REAR)


## Switches to a view (and makes this camera current).
func set_view(enmNew: View) -> void:
	enmView = enmNew
	_fltYaw = 0.0
	_fltPitch = 0.0
	_bolSnap = true
	fov = _fltChaseFov if enmNew == View.CHASE else fltCabFov
	if not current:
		make_current()
	_release_mouse()


func _release_mouse() -> void:
	if _bolOrbiting:
		_bolOrbiting = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Name of the view in use, for the read-out.
func get_view_name() -> String:
	return ["chase", "front", "rear"][enmView]


func _process(fltDelta: float) -> void:
	if not current or nodTrain == null or not nodTrain.visible or nodTrain.arrCars.is_empty():
		return
	if not _bolOrbiting and not (_bolKeepView and enmView == View.CHASE):
		_fltYaw = lerp_angle(_fltYaw, 0.0, 1.0 - exp(-0.6 * fltDelta))
		_fltPitch = lerpf(_fltPitch, 0.0, 1.0 - exp(-0.6 * fltDelta))
	if enmView == View.CHASE:
		_chase(fltDelta)
	else:
		_cab(enmView == View.FRONT)
	_bolSnap = false


func _chase(fltDelta: float) -> void:
	var fltHalf := nodTrain.get_train_length() * 0.5
	var vc3Pivot := nodTrain.get_scene_point(fltHalf) + Vector3.UP * TrackMesh.FLT_RAIL_TOP
	# The way the train is going, at its middle.
	var vc3Fwd := nodTrain.get_scene_forward(fltHalf) * float(nodTrain.get_direction())
	var fltWant := atan2(vc3Fwd.x, vc3Fwd.z)
	if _bolSnap:
		_fltHeading = fltWant
	else:
		_fltHeading = lerp_angle(_fltHeading, fltWant, 1.0 - exp(-fltFollowRate * fltDelta))
	var vc3Flat := Vector3(sin(_fltHeading), 0.0, cos(_fltHeading))
	var vc3Back := (-vc3Flat).rotated(Vector3.UP, _fltYaw)
	var fltRadius := fltDistance + fltHalf
	var fltUp := fltHeight * (fltDistance / 28.0) + sin(_fltPitch) * fltRadius
	var vc3Want := vc3Pivot + vc3Back * fltRadius * cos(_fltPitch) + Vector3.UP * fltUp
	if nodTerrain != null and nodTerrain.get_cell_count() > 0:
		var fltGround := nodTerrain.get_height(vc3Want.x, vc3Want.z)
		vc3Want.y = maxf(vc3Want.y, fltGround + fltMinClearance)
	var vc3Look := vc3Pivot + vc3Flat * fltLookAhead * maxf(cos(_fltYaw), 0.0) + Vector3.UP * 2.0
	# In a tunnel: follow along the line behind the train, inside the bore.
	var fltTunnel := 1.0 if nodTrain.tail_in_tunnel(fltDistance + 10.0) else 0.0
	_fltTunnelBlend = fltTunnel if _bolSnap else move_toward(_fltTunnelBlend, fltTunnel, fltDelta * 1.5)
	if _fltTunnelBlend > 0.0:
		var fltBack := nodTrain.get_train_length() + 14.0
		var fltDir := float(nodTrain.get_direction())
		var fltAt := fltBack if fltDir > 0.0 else -14.0
		var vc3Inside := nodTrain.get_scene_point(fltAt) + Vector3.UP * fltTunnelHeight
		var fltS := smoothstep(0.0, 1.0, _fltTunnelBlend)
		vc3Want = vc3Want.lerp(vc3Inside, fltS)
		vc3Look = vc3Look.lerp(nodTrain.get_scene_point(fltHalf - fltDir * fltHalf) + Vector3.UP * 2.5, fltS)
	global_position = vc3Want
	if global_position.distance_to(vc3Look) > 0.5:
		look_at(vc3Look, Vector3.UP)


## On the front of the loco looking ahead, or the back of the last car looking back.
func _cab(bolFront: bool) -> void:
	var fltLength := nodTrain.get_train_length()
	var fltAt := -fltCabOut if bolFront else fltLength + fltCabOut
	var fltSign := -1.0 if bolFront else 1.0 # Further along the path that way.
	var vc3Up := Vector3.UP * (TrackMesh.FLT_RAIL_TOP + fltCabHeight)
	var vc3Eye := nodTrain.get_scene_point(fltAt) + vc3Up
	var vc3Ahead := nodTrain.get_scene_point(fltAt + fltSign * fltCabLook) + vc3Up * 0.8
	global_position = vc3Eye
	var vc3Dir := (vc3Ahead - vc3Eye).normalized()
	if vc3Dir.length_squared() < 0.5:
		return
	var basLook := Basis.looking_at(vc3Dir, Vector3.UP)
	basLook = Basis(Vector3.UP, _fltYaw) * basLook
	basLook = basLook * Basis(Vector3.RIGHT, -_fltPitch)
	global_basis = basLook
