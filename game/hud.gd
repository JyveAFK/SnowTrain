class_name ViewHud
extends Label
## On-screen read-out for looking round the mountains: frame rate, build progress, where you
## are, the ground height under you against the snow line, and the controls.
## [ and ] move the drawn snow line down / up by `fltSnowLineStep` while you look (only the
## ground colour moves; trees keep to the settings' tree_line). The value is printed so you
## can copy it into game/mountains.tres (snow_line).
##
## Drop it in: a Label under a CanvasLayer in the main scene, with `nodTerrain` and
## `nodCamera` pointed at the NoiseTerrain and the camera.

@export var nodTerrain: NoiseTerrain
@export var nodCamera: Camera3D
@export var fltSnowLineStep: float = 25.0 # m per key press.

var _intDone := 0
var _intTotal := 0
var _fltSnowLine := 0.0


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
	if nodTerrain == null or nodCamera == null:
		return
	var vc3World := nodTerrain.to_world(nodCamera.global_position)
	var strState := "ready"
	if nodTerrain.is_loading():
		strState = "building the mountains %d / %d (%d%%)" % [_intDone, _intTotal, _intDone * 100 / maxi(_intTotal, 1)]
	var strGround := ""
	if nodTerrain.get_cell_count() > 0:
		var fltGround := nodTerrain.get_height(nodCamera.global_position.x, nodCamera.global_position.z)
		var fltAbove := fltGround - _fltSnowLine
		strGround = "ground %.0f m, %.0f m %s the snow line" % [fltGround, absf(fltAbove), "above" if fltAbove >= 0.0 else "below"]
	var fltSpeed := (nodCamera as FlyCamera).fltSpeed if nodCamera is FlyCamera else 0.0
	text = "%d fps   %s\nposition %.0f, %.0f   height %.0f m   %s\nsnow line %.0f m ([ / ] to move)   fly speed %.0f m/s\nRight mouse or Tab: look   WASD QE: fly   Shift: fast   Wheel: speed" % [
		Engine.get_frames_per_second(), strState, vc3World.x, vc3World.z, vc3World.y, strGround,
		_fltSnowLine, fltSpeed]
