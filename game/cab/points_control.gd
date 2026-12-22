class_name PointsControl
extends CabPopup
## The points lever: a red lever on a quadrant that slides in from the right edge as the
## train comes up to a set of points (within `fltShowDistance`) and away once past them.
## It leans towards the track the points are set for, the names either side say which is
## which (the set one lit), and a click flicks it across to the other (A / D set left /
## right too). The flick eases smoothly. Within TrainPath.FLT_AHEAD (40 m) of the points
## they are locked: the lever greys and says so.
##
## Drop it in: a Control under a CabPopupRack with this script; point `nodTrain` at the
## Train. Its model is the ModelOverride id "cab/points_lever" (see CabModelView for the
## contract).

@export var nodTrain: Train
@export var strModelId: String = "cab/points_lever"
## Shows from this far before the points (m along the line).
@export var fltShowDistance: float = 600.0
## How far the lever leans either way (degrees).
@export var fltMaxAngle: float = 32.0
## How fast the lever flicks across (higher = snappier).
@export var fltFlickRate: float = 9.0

var objView: CabModelView
var _dicPoints := {} # The points ahead (kept while sliding out).
var _fltShownLever := 0.0
var _intSetSide := 0 # -1 left, 1 right: the side the lever leans (the track set).


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	objView = CabModelView.new()
	objView.setup(strModelId)
	add_child(objView)
	objView.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	objView.anchor_top = 0.16
	objView.anchor_bottom = 0.8
	objView.anchor_left = 0.3
	objView.anchor_right = 0.7
	objView.offset_top = 0.0
	objView.offset_bottom = 0.0
	objView.offset_left = 0.0
	objView.offset_right = 0.0
	objView.fltMaxAngle = deg_to_rad(fltMaxAngle)
	objView.vc3CameraAt = Vector3(1.5, 0.45, 0.0)
	objView.vc3LookAt = Vector3(0.0, 0.27, 0.0)
	objView.aim()
	tooltip_text = "Points: click to change them (A / D: left / right)"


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
	nodTrain.pick_side(-_intSetSide)


func _gui_input(evtInput: InputEvent) -> void:
	if evtInput is InputEventMouseButton and (evtInput as InputEventMouseButton).pressed \
			and (evtInput as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		flick()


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
	var strHead := "POINTS  %d m" % roundi(fltAway)
	CabControl.draw_label(self, Vector2(size.x * 0.5, size.y * 0.08), strHead, roundi(18.0 * fltScale), Color(0.82, 0.28, 0.2).lightened(0.3))
	var colDim := Color(0.7, 0.73, 0.8)
	var colOn := Color(0.55, 1.0, 0.6)
	for intSide: int in [-1, 1]:
		var fltX := size.x * (0.5 + 0.335 * float(intSide))
		var bolSet := intSide == _intSetSide
		var arrWords := side_name(intSide).split(" ", false, 2)
		# Two short lines either side of the lever.
		var strTop := " ".join(arrWords.slice(0, 2)) if arrWords.size() > 2 else arrWords[0]
		var strBottom := " ".join(arrWords.slice(2)) if arrWords.size() > 2 else (arrWords[1] if arrWords.size() > 1 else "")
		var colText := colOn if bolSet else colDim
		var intSize := roundi(15.0 * fltScale)
		CabControl.draw_label(self, Vector2(fltX, size.y * 0.42), strTop, intSize, colText)
		CabControl.draw_label(self, Vector2(fltX, size.y * 0.42 + intSize * 1.3), strBottom, intSize, colText)
	var strFoot := "Locked: %s" % side_name(_intSetSide) if bolLocked else "Click the lever, or A / D"
	CabControl.draw_label(self, Vector2(size.x * 0.5, size.y * 0.9), strFoot, roundi(15.0 * fltScale))
