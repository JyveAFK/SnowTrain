class_name CafeBreak
extends Node
## The driver's coffee: with a station café (an upgrade, Career), every few stations the driver
## steps out to a little table at the end of the platform and looks at the view for a while,
## once everyone is aboard. The camera stands behind them and drifts closer. Space, Enter, C or
## a click carries on.
##
## The view is picked from the ground round the platform end: the way where the land falls away
## most. The driver and the table are ModelOverride ids (people/driver, station/cafe_table).
##
## Drop it in: a Node in the main scene with this script; point it at the Journey, the Train, the
## Railway, a spare Camera3D (the arrival scene's will do) and the HUD. The main scene
## (game/main.gd) sets bolCafe from the career.

@export var nodJourney: Journey
@export var nodTrain: Train
@export var nodRailway: Railway
@export var camPlatform: Camera3D
## Hidden meanwhile.
@export var nodHud: CanvasLayer
## Seconds a coffee takes.
@export var fltSeconds: float = 16.0

## True once the career has a café.
var bolCafe := false

const STR_DRIVER := "people/driver"
const STR_TABLE := "station/cafe_table"
const FLT_FROM_END := 3.0 # m from the platform's end to the table.
const FLT_OUT := 4.6 # m from the track's centre to the table.
const INT_VIEWS := 24 # Directions tried for the view.

var _bolPlaying := false
var _fltClock := 0.0
var _nodSet: Node3D # The table and the driver.
var _camBefore: Camera3D
var _bolHudWas := true
var _vc3Table := Vector3.ZERO # Scene position, local to the station node.
var _vc3View := Vector3.FORWARD
var _nodStation: Station
var _cnvCaption: CanvasLayer
var _lblName: Label


func _ready() -> void:
	if nodJourney != null:
		nodJourney.call_ended.connect(_on_call_ended)


func is_playing() -> bool:
	return _bolPlaying


func _on_call_ended(objStation: RailStation) -> void:
	if not bolCafe or not GameSettings.bolArrivalScene or camPlatform == null or nodJourney.get_calls() % Career.INT_CAFE_EVERY != 0:
		return
	if nodTrain.get_speed() > Journey.FLT_STILL:
		return # Moved off early.
	var nodStation := nodRailway.get_station_node(objStation.intIndex)
	if nodStation != null:
		_start_when_free.call_deferred(nodStation)


## Once the arrival scene has put its camera back and the player has chosen to carry on.
func _start_when_free(nodStation: Station) -> void:
	if nodJourney.nodArrival != null and nodJourney.nodArrival.is_playing():
		await nodJourney.nodArrival.closed
	_start(nodStation)


func _start(nodStation: Station) -> void:
	if _bolPlaying or not is_instance_valid(nodStation):
		return
	_bolPlaying = true
	_fltClock = 0.0
	_nodStation = nodStation
	nodTrain.bolHeld = true
	if nodHud != null:
		_bolHudWas = nodHud.visible
		nodHud.visible = false
	# At the platform end the train isn't standing by (its front stops short of the far one).
	var objStation := nodStation.objStation
	var intEnd := nodTrain.get_direction()
	var fltS := objStation.fltEnd - FLT_FROM_END if intEnd > 0 else objStation.fltStart + FLT_FROM_END
	_vc3Table = nodStation.platform_point(fltS, FLT_OUT)
	var vc3Ahead := _vc3Table - nodStation.platform_point(fltS - float(intEnd) * 5.0, FLT_OUT)
	_vc3View = _best_view(nodStation.to_global(_vc3Table), Vector3(vc3Ahead.x, 0.0, vc3Ahead.z).normalized())
	_nodSet = Node3D.new()
	_nodSet.name = "CafeBreak"
	nodStation.add_child(_nodSet)
	_nodSet.position = _vc3Table
	_nodSet.basis = Basis.looking_at(_vc3View, Vector3.UP)
	_put(STR_TABLE, Vector3.ZERO)
	_put(STR_DRIVER, Vector3(0.75, 0.0, 0.35))
	_camBefore = get_viewport().get_camera_3d()
	_place_camera()
	camPlatform.make_current()
	_show_caption(objStation.strName)
	print("[CafeBreak] a coffee at %s" % objStation.strName)


func _put(strId: String, vc3At: Vector3) -> void:
	var nodModel := ModelOverride.instantiate(strId)
	if nodModel == null:
		return
	_nodSet.add_child(nodModel)
	nodModel.position += vc3At


## The most open way to look from vc3Eye (scene): the one whose land rises least above it nearby,
## within about a right angle of vc3Ahead (away from the station and the train).
func _best_view(vc3Eye: Vector3, vc3Ahead: Vector3) -> Vector3:
	var nodTerrain := nodRailway.nodTerrain
	var vc3World := nodTerrain.to_world(vc3Eye)
	var vc3Best := vc3Ahead
	var fltBest := INF
	for intI: int in INT_VIEWS:
		var fltTurn := lerpf(-1.4, 1.4, float(intI) / float(INT_VIEWS - 1))
		var vc3Way := vc3Ahead.rotated(Vector3.UP, fltTurn)
		var fltRise := -INF
		for fltAway: float in [25.0, 60.0, 120.0, 250.0, 500.0]:
			var fltGround := nodTerrain.settings.height(vc3World.x + vc3Way.x * fltAway, vc3World.z + vc3Way.z * fltAway)
			fltRise = maxf(fltRise, (fltGround - vc3World.y) / fltAway)
		fltRise += absf(fltTurn) * 0.02
		if fltRise < fltBest:
			fltBest = fltRise
			vc3Best = vc3Way
	return vc3Best


func _place_camera() -> void:
	var fltT := smoothstep(0.0, fltSeconds, _fltClock)
	var vc3Side := _vc3View.cross(Vector3.UP).normalized()
	var vc3At := _vc3Table - _vc3View * lerpf(4.6, 3.7, fltT) - vc3Side * lerpf(1.5, 0.9, fltT) + Vector3.UP * 2.1
	camPlatform.global_position = _nodStation.to_global(vc3At)
	camPlatform.look_at(_nodStation.to_global(_vc3Table + _vc3View * 30.0 + Vector3.UP * 1.2), Vector3.UP)


func _process(fltDelta: float) -> void:
	if not _bolPlaying:
		return
	_fltClock += fltDelta
	if _fltClock >= fltSeconds or not is_instance_valid(_nodStation):
		finish()
		return
	_place_camera()


func _unhandled_input(evtInput: InputEvent) -> void:
	if not _bolPlaying or _fltClock < 0.3:
		return
	var bolSkip := false
	if evtInput is InputEventKey and (evtInput as InputEventKey).pressed and not (evtInput as InputEventKey).echo:
		bolSkip = (evtInput as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_C]
	elif evtInput is InputEventMouseButton and (evtInput as InputEventMouseButton).pressed:
		bolSkip = (evtInput as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if bolSkip:
		get_viewport().set_input_as_handled()
		finish()


## Back to the train.
func finish() -> void:
	if not _bolPlaying:
		return
	_bolPlaying = false
	if is_instance_valid(_nodSet):
		_nodSet.queue_free()
	_nodSet = null
	nodTrain.bolHeld = false
	if nodHud != null:
		nodHud.visible = _bolHudWas
	_cnvCaption.visible = false
	if _camBefore != null and is_instance_valid(_camBefore):
		_camBefore.make_current()
	_camBefore = null


func _show_caption(strStation: String) -> void:
	if _cnvCaption == null:
		_cnvCaption = CanvasLayer.new()
		_cnvCaption.layer = 5
		add_child(_cnvCaption)
		var ctlRoot := Control.new()
		ctlRoot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ctlRoot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctlRoot.theme = Ui.theme()
		_cnvCaption.add_child(ctlRoot)
		var pnlCard := Ui.card(ctlRoot, 0.66)
		pnlCard.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vbxCard := pnlCard.get_child(0) as VBoxContainer
		vbxCard.add_theme_constant_override("separation", 4)
		_lblName = Ui.title("", 26)
		vbxCard.add_child(_lblName)
		var lblSkip := Ui.text("Space, Enter or a click: back to the train", 18)
		lblSkip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbxCard.add_child(lblSkip)
		pnlCard.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
		pnlCard.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lblName.text = "A coffee at %s" % strStation
	_cnvCaption.visible = true
