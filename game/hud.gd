class_name ViewHud
extends Label
## On-screen read-out, out of the way: nothing while driving, the keys while in the fly camera.
## With `bolShowStats` (the Read-out option, off to begin with) also the frame rate and the
## camera in use, with the fly camera's position. The rest has moved: speed, lever and grade to
## the dials and the throttle, the height, the snow line and the distance along the line to the
## pause screen, and the keys onto the controls and the corner buttons. The line
## being laid and the mountains being built are printed to the output (debug), not shown.
## [ and ] still move the drawn snow line down / up by `fltSnowLineStep` while you look
## (only the ground colour moves; trees keep to the settings' tree_line). The value is
## printed so you can copy it into game/mountains.tres (snow_line).
##
## Drop it in: a Label under a CanvasLayer in the main scene, with `nodTerrain` pointed at
## the NoiseTerrain and `nodTrain` at the Train (optional). It reads whichever camera is in use.

@export var nodTerrain: NoiseTerrain
@export var nodTrain: Train
## Show the frame rate and the camera (game/main.gd sets it from the options).
@export var bolShowStats: bool = false
@export var fltSnowLineStep: float = 25.0 # m per key press.

var _intDone := 0
var _intTotal := 0
var _fltSnowLine := 0.0
var _strStateWas := ""


func _ready() -> void:
	if nodTerrain == null:
		return
	nodTerrain.progress.connect(func(intDone: int, intTotal: int) -> void:
		_intDone = intDone
		_intTotal = intTotal)
	_fltSnowLine = nodTerrain.settings.snow_line


func _unhandled_input(evtInput: InputEvent) -> void:
	if nodTerrain == null or not (evtInput is InputEventKey) or not (evtInput as InputEventKey).pressed:
		return
	var intKey := (evtInput as InputEventKey).keycode
	if intKey == KEY_BRACKETLEFT or intKey == KEY_BRACKETRIGHT:
		_fltSnowLine += fltSnowLineStep * (1.0 if intKey == KEY_BRACKETRIGHT else -1.0)
		nodTerrain.terrain_material.set_shader_parameter("snow_line", _fltSnowLine)
		print("[SnowTrain] snow line drawn at %.0f m (settings: %.0f m)" % [_fltSnowLine, nodTerrain.settings.snow_line])


func _process(_fltDelta: float) -> void:
	if nodTerrain == null:
		return
	var camNow := get_viewport().get_camera_3d()
	if camNow == null:
		return
	_print_state()
	var arrLines: Array[String] = []
	if camNow is FlyCamera:
		if bolShowStats:
			var vc3World := nodTerrain.to_world(camNow.global_position)
			arrLines.append("%d fps   flying at %.0f, %.0f, %.0f m up, %.0f m/s" % [Engine.get_frames_per_second(), vc3World.x, vc3World.z, vc3World.y, (camNow as FlyCamera).fltSpeed])
		arrLines.append("WASD QE: fly   Shift: fast   C: back to the chase view")
	elif bolShowStats:
		var strView := (camNow as ChaseCamera).get_view_name() if camNow is ChaseCamera else "train"
		arrLines.append("%d fps   %s view" % [Engine.get_frames_per_second(), strView.capitalize()])
	text = "\n".join(arrLines)


## The line being laid and the mountains being built, to the output only (each stage once,
## and every quarter of the mountains).
func _print_state() -> void:
	var strState := ""
	var nodRailway := nodTrain.nodRailway if nodTrain != null else null
	if nodRailway != null and nodRailway.is_planning_start():
		strState = "laying the line"
	elif nodTerrain.is_loading():
		strState = "building the mountains %d%%" % (floori(_intDone * 4.0 / maxi(_intTotal, 1)) * 25)
	if strState != _strStateWas:
		_strStateWas = strState
		if strState != "":
			print("[SnowTrain] %s (%d / %d)" % [strState, _intDone, _intTotal] if strState.begins_with("building") else "[SnowTrain] %s" % strState)
