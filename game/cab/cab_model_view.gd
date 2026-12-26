class_name CabModelView
extends SubViewportContainer
## One cab control's model (a ModelOverride id, e.g. "cab/throttle") shown in its own little
## 3D view on the HUD: its own world, camera, light and a transparent background, so only
## the model shows. The model's "Lever" node is turned by set_lever().
##
## The model contract (placeholders by tools/build_cab.gd; your own model in user_models/
## replaces one by its id): metres, origin at the base, about half a metre tall, seen from
## the +X side (so -Z is to the right on screen). A Node3D named "Lever" is the pivot: the
## game turns it about its own X axis from its rest pose, leaning its top towards -Z
## (right on screen) for positive values: power, forwards, or the right-hand track.
##
## Drop it in: you don't; the cab controls (ThrottleControl, ReverserControl, PointsControl)
## make one each. It ignores the mouse: the control it sits in takes the clicks.

## Frames drawn after something changes (a few, so the lever has settled into the picture).
const INT_DRAW_FRAMES := 3
## A lever moving less than this (of 1) isn't worth drawing again: about 0.03 degrees.
const FLT_LEVER_STEP := 0.0008

## Where the camera sits and looks (m, in the model's space), and its field of view.
var vc3CameraAt := Vector3(1.25, 0.45, 0.0)
var vc3LookAt := Vector3(0.0, 0.25, 0.0)
var fltFov := 32.0
## How far the lever turns at a value of 1 (radians).
var fltMaxAngle := deg_to_rad(40.0)

var nodModel: Node3D
var nodLever: Node3D
var _svpView: SubViewport
var _camView: Camera3D
var _basLeverRest := Basis.IDENTITY
var _fltDrawn := INF # The lever value drawn last.
var _intDraw := INT_DRAW_FRAMES # Frames still to draw; then the picture stays as it is.
var _bolMoving := false # Your own model has an animation or particles: draw every frame.


func _ready() -> void:
	# Also while paused: the window can change size behind the menu, and that clears the picture.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_svpView.process_mode = Node.PROCESS_MODE_PAUSABLE
	resized.connect(_draw_again)
	visibility_changed.connect(_draw_again)


## Draws the model only while something about it changes: a lever standing still costs nothing.
## (The container turns drawing every frame back on when it is shown, hence every frame here.)
func _process(_fltDelta: float) -> void:
	if _bolMoving:
		return
	if _intDraw > 0:
		_intDraw -= 1
		_svpView.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif _svpView.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		_svpView.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _draw_again() -> void:
	_intDraw = INT_DRAW_FRAMES


## Makes the view for a model id (call before adding it to the tree, or right after).
func setup(strModelId: String) -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_svpView = SubViewport.new()
	_svpView.own_world_3d = true
	_svpView.transparent_bg = true
	_svpView.msaa_3d = Viewport.MSAA_4X
	_svpView.size = Vector2i(256, 256)
	add_child(_svpView)
	var envView := Environment.new()
	envView.background_mode = Environment.BG_CLEAR_COLOR
	envView.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	envView.ambient_light_color = Color(0.75, 0.8, 0.9)
	envView.ambient_light_energy = 0.55
	envView.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var nodEnv := WorldEnvironment.new()
	nodEnv.environment = envView
	_svpView.add_child(nodEnv)
	var nodSun := DirectionalLight3D.new()
	nodSun.light_energy = 1.4
	nodSun.light_color = Color(1.0, 0.95, 0.86)
	nodSun.rotation_degrees = Vector3(-45.0, 60.0, 0.0)
	_svpView.add_child(nodSun)
	var nodFill := DirectionalLight3D.new()
	nodFill.light_energy = 0.35
	nodFill.light_color = Color(0.7, 0.8, 1.0)
	nodFill.rotation_degrees = Vector3(-20.0, -120.0, 0.0)
	_svpView.add_child(nodFill)
	_camView = Camera3D.new()
	_camView.fov = fltFov
	_camView.near = 0.05
	_camView.far = 20.0
	_svpView.add_child(_camView)
	nodModel = ModelOverride.instantiate(strModelId)
	if nodModel != null:
		_svpView.add_child(nodModel)
		nodLever = nodModel.find_child("Lever", true, false) as Node3D
		if nodLever != null:
			_basLeverRest = nodLever.transform.basis
		for strMoving: String in ["AnimationPlayer", "GPUParticles3D", "CPUParticles3D"]:
			_bolMoving = _bolMoving or nodModel.is_class(strMoving) or not nodModel.find_children("*", strMoving, true, false).is_empty()
	aim()


## Puts the camera at vc3CameraAt looking at vc3LookAt (after changing them).
func aim() -> void:
	if _camView == null:
		return
	_camView.fov = fltFov
	_camView.position = vc3CameraAt
	_camView.look_at_from_position(vc3CameraAt, vc3LookAt, Vector3.UP)
	_draw_again()


## Leans the lever: -1 to 1 of fltMaxAngle (positive: its top towards -Z, right on screen).
func set_lever(fltValue: float) -> void:
	if nodLever != null and absf(fltValue - _fltDrawn) > FLT_LEVER_STEP:
		_fltDrawn = fltValue
		_draw_again()
		nodLever.transform.basis = _basLeverRest * Basis(Vector3.RIGHT, -fltValue * fltMaxAngle)
