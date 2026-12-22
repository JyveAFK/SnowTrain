class_name PointsControl
extends CabPopup
## The points lever: a red lever on a quadrant that slides in above the reverser as the
## train comes up to a set of points (within `fltShowDistance`) and away once past them.
## It leans towards the track the points are set for, the names either side say which is
## which (the set one lit), and a click flicks it across to the other (A / D set left /
## right too). The flick eases smoothly. Within TrainPath.FLT_AHEAD (40 m) of the points
## they are locked: the lever greys and the heading says so. The "Click the lever, or A / D"
## line goes (and the box is that much shorter) once the points have been set by hand (KeyHints).
##
## Drop it in: a Control under a CabPopupRack with this script; point `nodTrain` at the
## Train. Its model is the ModelOverride id "cab/points_lever" (see CabModelView for the
## contract).

@export var nodTrain: Train
@export var strModelId: String = "cab/points_lever"
## Shows from this far before the points (m along the line).
@export var fltShowDistance: float = 400.0
## How far the lever leans either way (degrees).
@export var fltMaxAngle: float = 32.0
## How fast the lever flicks across (higher = snappier).
@export var fltFlickRate: float = 9.0

## Heights on the box, in its own base pixels: the lever's top and bottom, and the hint line.
const FLT_LEVER_TOP := 26.0
const FLT_LEVER_BOTTOM := 118.0
const FLT_HINT_ROOM := 24.0

var objView: CabModelView
var _dicPoints := {} # The points ahead (kept while sliding out).
var _bolHint := true # The box has room for the hint line.
var _fltShownLever := 0.0
var _intSetSide := 0 # -1 left, 1 right: the side the lever leans (the track set).


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	objView = CabModelView.new()
	objView.setup(strModelId)
	add_child(objView)
	objView.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	objView.anchor_left = 0.32
	objView.anchor_right = 0.68
	objView.offset_top = 0.0
	objView.offset_bottom = 0.0
	objView.offset_left = 0.0
	objView.offset_right = 0.0
	objView.fltMaxAngle = deg_to_rad(fltMaxAngle)
	objView.vc3CameraAt = Vector3(1.15, 0.4, 0.0)
	objView.vc3LookAt = Vector3(0.0, 0.24, 0.0)
	objView.aim()
	_fit_height()
	tooltip_text = "Points: click to change them (A / D: left / right)"


## The box's height, with or without the hint line: settled before it slides in, so it
## doesn't jump under the mouse.
func _fit_height() -> void:
	_bolHint = KeyHints.is_wanted("A / D")
	vc2BaseSize.y = FLT_LEVER_BOTTOM + 6.0 + (FLT_HINT_ROOM if _bolHint else 0.0)
	objView.anchor_top = FLT_LEVER_TOP / vc2BaseSize.y
	objView.anchor_bottom = FLT_LEVER_BOTTOM / vc2BaseSize.y


func step_shown(fltDelta: float) -> void:
	if fltShown <= 0.0:
		_fit_height()
	super(fltDelta)


func is_needed() -> bool:
	if nodTrain == null or not nodTrain.visible or nodTrain.objPath == null:
		return false
	var dicNow := nodTrain.get_points_ahead(fltShowDistance)
	if dicNow.is_empty():
		return false
	_dicPoints = dicNow
	return true


func _process(fltDelta: float) -> void:
	if _dicPoints.is_empty():
		return
	var intBranchSide := int(_dicPoints.branch_side)
	_intSetSide = intBranchSide if bool(_dicPoints.to_branch) else -intBranchSide
	_fltShownLever = lerpf(_fltShownLever, float(_intSetSide), 1.0 - exp(-fltFlickRate * fltDelta))
	objView.set_lever(_fltShownLever)
	objView.modulate = Color(0.6, 0.6, 0.65) if bool(_dicPoints.locked) else Color.WHITE
	queue_redraw()


## Flicks the lever across: the points go to the other track (unless locked).
func flick() -> void:
	if nodTrain == null or _dicPoints.is_empty() or bool(_dicPoints.locked):
		return
	KeyHints.used("A / D")
	nodTrain.pick_side(-_intSetSide)


func _gui_input(evtInput: InputEvent) -> void:
	if evtInput is InputEventMouseButton and (evtInput as InputEventMouseButton).pressed \
			and (evtInput as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		flick()


## The keys themselves are the Train's; here they only tell the hint it has done its job.
func _unhandled_input(evtInput: InputEvent) -> void:
	if not visible or bool(_dicPoints.get("locked", true)) or nodTrain.bolHeld or get_viewport().get_camera_3d() is FlyCamera:
		return
	if evtInput is InputEventKey and (evtInput as InputEventKey).pressed \
			and (evtInput as InputEventKey).keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		KeyHints.used("A / D")


## The name of the track on one side (-1 left, 1 right) of the way the train is going.
func side_name(intSide: int) -> String:
	if _dicPoints.is_empty():
		return ""
	var objBranch: RailBranch = _dicPoints.branch
	if objBranch.is_open():
		return "Left valley" if intSide < 0 else "Right valley"
	if intSide != int(_dicPoints.branch_side):
		return "Straight on"
	if objBranch.enmKind == RailBranch.Kind.SPUR:
		return "Spur to %s" % objBranch.objSpurStation.strName
	if objBranch.intStation >= 0:
		var strName := RailStation.make_name(nodTrain.nodRailway.objRoute.intSeed, objBranch.intStation)
		return ("Loop through %s" if objBranch.enmKind == RailBranch.Kind.LOOP else "Siding to %s") % strName
	return "Passing loop" if objBranch.enmKind == RailBranch.Kind.LOOP else "Siding"


func _draw() -> void:
	CabControl.draw_card(self, 0.62)
	if _dicPoints.is_empty():
		return
	var fltScale := size.y / vc2BaseSize.y
	var bolLocked := bool(_dicPoints.locked)
	var fltAway: float = _dicPoints.distance
	var strHead := "%s  %d m" % ["LOCKED" if bolLocked else "POINTS", roundi(fltAway)]
	CabControl.draw_label(self, Vector2(size.x * 0.5, 14.0 * fltScale), strHead, roundi(16.0 * fltScale), Color(0.82, 0.28, 0.2).lightened(0.3))
	var colDim := Color(0.7, 0.73, 0.8)
	var colOn := Color(0.55, 1.0, 0.6)
	for intSide: int in [-1, 1]:
		_side_label(intSide, fltScale, colOn if intSide == _intSetSide else colDim)
	if _bolHint and KeyHints.is_wanted("A / D"):
		CabControl.draw_label(self, Vector2(size.x * 0.5, size.y - 16.0 * fltScale), "Click the lever, or A / D", roundi(14.0 * fltScale))


## A track's name beside the lever, a word or two to a line, smaller if a word is too long.
func _side_label(intSide: int, fltScale: float, colText: Color) -> void:
	var fntText := ThemeDB.fallback_font
	var fltRoom := size.x * 0.335
	var arrLines: Array[String] = []
	var intSize := 0
	for intTry: int in range(14, 9, -1):
		intSize = roundi(intTry * fltScale)
		arrLines = []
		var fltWidest := 0.0
		for strWord: String in side_name(intSide).split(" ", false):
			var strJoined := "%s %s" % [arrLines[-1], strWord] if not arrLines.is_empty() else strWord
			if not arrLines.is_empty() and fntText.get_string_size(strJoined, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize).x <= fltRoom:
				arrLines[-1] = strJoined
			else:
				arrLines.append(strWord)
			fltWidest = maxf(fltWidest, fntText.get_string_size(arrLines[-1], HORIZONTAL_ALIGNMENT_LEFT, -1, intSize).x)
		if fltWidest <= fltRoom:
			break
	var fltMiddle := (FLT_LEVER_TOP + FLT_LEVER_BOTTOM) * 0.5 * fltScale
	for intI: int in arrLines.size():
		var fltY := fltMiddle + (float(intI) - float(arrLines.size() - 1) * 0.5) * intSize * 1.25
		CabControl.draw_label(self, Vector2(size.x * (0.5 + 0.325 * float(intSide)), fltY), arrLines[intI], intSize, colText)
