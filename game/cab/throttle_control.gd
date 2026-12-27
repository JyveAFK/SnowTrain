class_name ThrottleControl
extends CabControl
## The throttle and brake: a brass lever on a black housing in the bottom-left corner
## (ModelOverride id "cab/throttle"). Lean it right (forward) for power, upright to coast,
## left (back) to brake. It shows the train's lever (TrainDrive.fltLever, also moved by
## W / S, X and Space), easing smoothly to it.
##
## Mouse: press on it and drag right or up for more power, left or down for less and then
## the brakes; let go near the middle and it clicks into coast. The wheel moves it a notch.
## Double-click: coast. The train's lever follows a drag smoothly (fltFollowRate).
##
## The word for what the lever is doing is lit, with how much under it ("40%"). The keys are
## written small under the words until each has been used (KeyHints): S under BRAKE, X under
## COAST, W under POWER. The speed dial is drawn over the lower part of the card (TrainDials).
##
## Drop it in: a Control under the lower HUD with this script; point `nodTrain` at the Train.

@export var nodTrain: Train
@export var strModelId: String = "cab/throttle"
## How far the lever leans at full power or full brake (degrees).
@export var fltMaxAngle: float = 40.0
## Pixels of drag (on a 900-pixel-high screen) from full brake to full power.
@export var fltDragRange: float = 260.0
## How fast the drawn lever eases to the train's lever (higher = snappier).
@export var fltShowRate: float = 10.0
## How fast the train's lever follows a drag (lever units per second; full range is 2).
@export var fltFollowRate: float = 3.0
## Within this of the middle, letting go clicks into coast.
@export var fltCoastNotch: float = 0.08
## Lever change per mouse-wheel click.
@export var fltWheelStep: float = 0.1

var _fltShown := 0.0
var _fltTarget := 0.0
var _bolFollowing := false # The train's lever is easing to _fltTarget (from the mouse).
var _bolDragging := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	objView = make_view(self, strModelId, 0.11, 0.8)
	objView.fltMaxAngle = deg_to_rad(fltMaxAngle)
	# Aimed so the upright knob is whole and clear of COAST and its key; the view ends behind
	# the speed dial, so the model's base doesn't stick out under it.
	objView.fltFov = 27.1
	objView.vc3CameraAt = Vector3(1.3, 0.71, 0.05)
	objView.vc3LookAt = Vector3(0.0, 0.4, 0.0)
	objView.aim()
	tooltip_text = "Throttle: drag right for power, left to brake (W / S, X coast, Space brake)"


func _process(fltDelta: float) -> void:
	var fltScale := get_ui_scale()
	size = vc2BaseSize * fltScale
	var ctlParent := get_parent() as Control
	var fltParentH := ctlParent.size.y if ctlParent != null else get_viewport_rect().size.y
	position = Vector2(fltEdge * fltScale, fltParentH - size.y - fltEdge * fltScale)
	visible = nodTrain != null and nodTrain.visible
	if not visible:
		return
	var objDrive := nodTrain.objDrive
	if _bolFollowing and not nodTrain.bolHeld:
		objDrive.fltLever = move_toward(objDrive.fltLever, _fltTarget, fltFollowRate * fltDelta)
		if is_equal_approx(objDrive.fltLever, _fltTarget) and not _bolDragging:
			_bolFollowing = false
	_fltShown = lerpf(_fltShown, objDrive.fltLever, 1.0 - exp(-fltShowRate * fltDelta))
	objView.set_lever(_fltShown)
	queue_redraw()


func _gui_input(evtInput: InputEvent) -> void:
	if nodTrain == null or nodTrain.bolHeld or get_viewport().get_camera_3d() is FlyCamera:
		return
	if evtInput is InputEventMouseButton:
		var evtButton := evtInput as InputEventMouseButton
		if evtButton.button_index == MOUSE_BUTTON_LEFT:
			if evtButton.double_click:
				_set_target(0.0)
				KeyHints.used("X")
			elif evtButton.pressed:
				_bolDragging = true
				_set_target(nodTrain.objDrive.fltLever if not _bolFollowing else _fltTarget)
			else:
				_bolDragging = false
				if absf(_fltTarget) < fltCoastNotch:
					_set_target(0.0)
			accept_event()
		elif evtButton.pressed and (evtButton.button_index == MOUSE_BUTTON_WHEEL_UP or evtButton.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var fltFrom := _fltTarget if _bolFollowing else nodTrain.objDrive.fltLever
			_set_target(fltFrom + fltWheelStep * (1.0 if evtButton.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0))
			accept_event()
	elif evtInput is InputEventMouseMotion and _bolDragging:
		var vc2Move := (evtInput as InputEventMouseMotion).relative
		_set_target(_fltTarget + (vc2Move.x - vc2Move.y) * 2.0 / (fltDragRange * get_ui_scale()))
		accept_event()


func _set_target(fltValue: float) -> void:
	if fltValue > _fltTarget + 0.01 and fltValue > 0.0:
		KeyHints.used("W")
	elif fltValue < _fltTarget - 0.01 and fltValue < 0.0:
		KeyHints.used("S")
	_fltTarget = clampf(fltValue, -1.0, 1.0)
	_bolFollowing = true


## Seen by the keys: a key moving the lever takes over from the mouse, and its hint has done its job.
func _unhandled_input(evtInput: InputEvent) -> void:
	if evtInput is InputEventKey and (evtInput as InputEventKey).pressed:
		var intKey := (evtInput as InputEventKey).keycode
		if intKey in [KEY_W, KEY_S, KEY_UP, KEY_DOWN, KEY_X, KEY_SPACE]:
			_bolFollowing = false
			if nodTrain != null and not nodTrain.bolHeld and not (get_viewport().get_camera_3d() is FlyCamera):
				KeyHints.used("X" if intKey == KEY_X else ("W" if intKey == KEY_W or intKey == KEY_UP else "S"))


func _draw() -> void:
	draw_card(self)
	if nodTrain == null:
		return
	var fltLever := nodTrain.objDrive.fltLever
	var strPercent := "%d%%" % roundi(absf(fltLever) * 100.0)
	_word(Vector2(0.2, 0.08), "BRAKE", "S", fltLever < -0.01, strPercent)
	_word(Vector2(0.5, 0.06), "COAST", "X", absf(fltLever) <= 0.01, "")
	_word(Vector2(0.8, 0.08), "POWER", "W", fltLever > 0.01, strPercent)


## A word on the card, lit while it is what the lever is doing, with how much (or its key,
## until that has been used) small under it.
func _word(vc2Share: Vector2, strWord: String, strKey: String, bolOn: bool, strAmount: String) -> void:
	var fltScale := get_ui_scale()
	var intSize := roundi(15.0 * fltScale)
	var colDim := Color(0.75, 0.78, 0.85)
	var colOn := Color(1.0, 0.82, 0.3)
	var vc2At := vc2Share * size
	draw_label(self, vc2At, strWord, intSize, colOn if bolOn else colDim)
	var vc2Under := vc2At + Vector2(0.0, intSize * 1.1)
	if bolOn and strAmount != "":
		draw_label(self, vc2Under, strAmount, roundi(13.0 * fltScale), colOn)
	elif KeyHints.is_wanted(strKey):
		draw_label(self, vc2Under, strKey, roundi(12.0 * fltScale), Color(colDim, 0.75))
