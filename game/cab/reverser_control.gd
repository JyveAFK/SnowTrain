class_name ReverserControl
extends CabControl
## Forwards and reverse: a brass lever on a red quadrant in the bottom-right corner
## (ModelOverride id "cab/reverser"). Leaning right is forwards, left is reverse; it swings
## across smoothly when the direction changes. Click it (or press F) to change direction,
## only when the train is stopped: while moving it gives a little shake and says so.
##
## Its key (F) is written small between the two words on the card until it has been used
## (KeyHints). The slope dial is drawn over the lower part of the card (TrainDials).
##
## Drop it in: a Control under the lower HUD with this script; point `nodTrain` at the Train.

@export var nodTrain: Train
@export var strModelId: String = "cab/reverser"
## How far the lever leans at forwards or reverse (degrees).
@export var fltMaxAngle: float = 28.0
## How fast the drawn lever swings across (higher = snappier).
@export var fltShowRate: float = 6.0
## Seconds the "stop first" note shows.
@export var fltNoteTime: float = 2.0

var _fltShown := 1.0
var _fltShake := 0.0 # Seconds of shake left.
var _fltNote := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	objView = make_view(self, strModelId, -0.04, 0.78)
	objView.fltMaxAngle = deg_to_rad(fltMaxAngle)
	objView.vc3CameraAt = Vector3(1.6, 0.5, 0.0)
	objView.vc3LookAt = Vector3(0.0, 0.32, 0.0)
	objView.aim()
	tooltip_text = "Reverser: click (or F) to change direction when stopped"
	if nodTrain != null:
		_fltShown = float(nodTrain.get_direction())


func _process(fltDelta: float) -> void:
	var fltScale := get_ui_scale()
	size = vc2BaseSize * fltScale
	var ctlParent := get_parent() as Control
	var vc2Parent := ctlParent.size if ctlParent != null else get_viewport_rect().size
	position = Vector2(vc2Parent.x - size.x - fltEdge * fltScale, vc2Parent.y - size.y - fltEdge * fltScale)
	visible = nodTrain != null and nodTrain.visible
	if not visible:
		return
	_fltShake = maxf(_fltShake - fltDelta, 0.0)
	_fltNote = maxf(_fltNote - fltDelta, 0.0)
	_fltShown = lerpf(_fltShown, float(nodTrain.get_direction()), 1.0 - exp(-fltShowRate * fltDelta))
	var fltWobble := sin(_fltShake * 60.0) * 0.08 * _fltShake / 0.4
	objView.set_lever(_fltShown + fltWobble)
	queue_redraw()


func _gui_input(evtInput: InputEvent) -> void:
	if nodTrain == null or nodTrain.bolHeld or get_viewport().get_camera_3d() is FlyCamera:
		return
	if evtInput is InputEventMouseButton and (evtInput as InputEventMouseButton).pressed \
			and (evtInput as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not nodTrain.change_direction():
			_fltShake = 0.4
			_fltNote = fltNoteTime
		else:
			KeyHints.used("F")


func _unhandled_input(evtInput: InputEvent) -> void:
	if nodTrain == null or nodTrain.bolHeld or get_viewport().get_camera_3d() is FlyCamera or not (evtInput is InputEventKey):
		return
	var evtKey := evtInput as InputEventKey
	if not evtKey.pressed or evtKey.echo or evtKey.keycode != KEY_F:
		return
	# F while moving: the same shake as a click.
	if nodTrain.get_speed() > 0.05:
		_fltShake = 0.4
		_fltNote = fltNoteTime
	else:
		KeyHints.used("F")


func _draw() -> void:
	draw_card(self)
	if nodTrain == null:
		return
	var fltScale := get_ui_scale()
	var intSmall := roundi(15.0 * fltScale)
	var colDim := Color(0.75, 0.78, 0.85)
	var colOn := Color(1.0, 0.82, 0.3)
	var bolForwards := nodTrain.get_direction() > 0
	if _fltNote > 0.0:
		draw_label(self, Vector2(size.x * 0.5, size.y * 0.08), "Stop first to change", intSmall, colOn)
		return
	draw_label(self, Vector2(size.x * 0.24, size.y * 0.08), "REVERSE", intSmall, colDim if bolForwards else colOn)
	draw_label(self, Vector2(size.x * 0.76, size.y * 0.08), "FORWARD", intSmall, colOn if bolForwards else colDim)
	if KeyHints.is_wanted("F"):
		draw_label(self, Vector2(size.x * 0.5, size.y * 0.08 + intSmall * 1.05), "F", roundi(12.0 * fltScale), Color(0.75, 0.78, 0.85, 0.75))
