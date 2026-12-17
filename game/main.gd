class_name SnowTrainMain
extends Node3D
## The main scene's root. As it enters the tree, before the terrain or the railway start,
## it hands them the choices from the title screen (GameSettings): the seed and type of
## mountains to the world settings, the same seed and the planner's valley preference to the
## Railway, the time of day to the Sun, WorldEnvironment and sky, and the options (detail,
## chase camera distance, read-out).
##
## Esc pauses with the title menu's card (TitleMenu, bolInRide): the time of day and the
## options change at once and Keep driving carries on where you are; only a new seed or type
## of mountains starts the ride again (a new journey there). The title screen is a button on it.
## Tab hides the lower HUD (journey card, dials and cab levers; the keys still work).
## Time of day: GameSettings' preset or the device's clock; with real time ticked it moves on
## during the ride, an hour in an hour.
##
## Journeys: when the title screen's Continue was picked (GameSettings.bolContinue), the
## saved journey (SaveGame) decides the seed and type of mountains, the station the train
## starts at (the line is planned out to it first) and what's aboard (Journey). Otherwise a
## new journey starts at the first station. R asks, then goes back to the last station the
## train called at, as saved there.
##
## Drop it in: this script on the main scene's root; point the exports at the scene's own
## nodes. Untick `bolUseChoices` to run the scene exactly as set in the editor (the tools in
## tools/ do the same by leaving the choices at their defaults).

const STR_TITLE_SCENE := "res://game/title.tscn"

@export var nodTerrain: NoiseTerrain
@export var nodRailway: Railway
@export var nodSun: DirectionalLight3D
@export var nodEnvironment: WorldEnvironment
@export var nodChaseCamera: ChaseCamera
@export var nodTrain: Train
@export var nodJourney: Journey
## The read-out (HUD label); the Read-out option shows or hides it.
@export var nodReadout: CanvasItem
## The lower HUD (journey card, dials, cab levers): Tab shows or hides it.
@export var nodLowerHud: CanvasItem
## Use the title screen's choices. Off: everything as set in the editor.
@export var bolUseChoices: bool = true
## Also set the sun and sky for the chosen time of day. Off: the Sun and WorldEnvironment
## stay as set in the editor.
@export var bolUseTimeOfDay: bool = true


## Seconds between time-of-day updates while time passes.
const FLT_TIME_STEP := 1.0

var _nodConfirm: CanvasLayer
var _nodMenu: CanvasLayer
var _intRideSeed := 0
var _intRideMountains := 0
var _fltHour := 12.0 # Hour of the day shown now (with real time or the clock).
var _fltTimeWait := 0.0


func _enter_tree() -> void:
	GameSettings.setup()
	if not bolUseChoices:
		return
	var dicSave := {}
	if GameSettings.bolContinue:
		GameSettings.bolContinue = false
		dicSave = SaveGame.read()
	if not dicSave.is_empty():
		GameSettings.intWorldSeed = int(dicSave.seed)
		GameSettings.intMountainType = clampi(int(dicSave.get("mountains", GameSettings.intMountainType)), 0, GameSettings.ARR_MOUNTAINS.size() - 1)
		var intStation := maxi(int(dicSave.station), 0)
		if nodRailway != null:
			nodRailway.intPlanToStation = intStation
		if nodTrain != null:
			nodTrain.intStartStation = intStation
			nodTrain.intStartDirection = -1 if int(dicSave.get("direction", 1)) < 0 else 1
		print("[SnowTrain] carrying on from station %d" % intStation)
	if nodJourney != null:
		nodJourney.dicStart = dicSave
	if nodTerrain != null and nodTerrain.settings is SnowMountainSettings:
		var resWorld := (nodTerrain.settings as SnowMountainSettings).duplicate(true) as SnowMountainSettings
		GameSettings.configure_world(resWorld)
		nodTerrain.settings = resWorld
		nodTerrain.view_cells = GameSettings.ARR_DETAIL_VIEW_CELLS[GameSettings.intDetail]
	if nodRailway != null:
		GameSettings.configure_railway(nodRailway)
	_intRideSeed = GameSettings.intWorldSeed
	_intRideMountains = GameSettings.intMountainType
	_start_time_of_day()
	_apply_options()
	print("[SnowTrain] seed %d, %s, %s%s" % [GameSettings.intWorldSeed,
		GameSettings.ARR_MOUNTAIN_NAMES[GameSettings.intMountainType].get_slice(":", 0),
		GameSettings.ARR_TIME_NAMES[GameSettings.intTimeOfDay].get_slice(":", 0), ", real time" if GameSettings.bolRealTime else ""])


## The options that can change during the ride: chase camera distance and the read-out.
func _apply_options() -> void:
	if nodChaseCamera != null:
		nodChaseCamera.fltDistance = GameSettings.ARR_CAMERA_DISTANCE[GameSettings.intCameraDistance]
	if nodReadout != null:
		nodReadout.visible = GameSettings.bolShowReadout


## Sets the sun and sky for the time of day picked (again after a change in the menu).
func _start_time_of_day() -> void:
	if not bolUseChoices or not bolUseTimeOfDay:
		return
	_fltHour = GameSettings.start_hour()
	_fltTimeWait = 0.0
	if GameSettings.bolRealTime:
		_show_hour()
	else:
		GameSettings.apply_time(GameSettings.time_values(), nodSun, nodEnvironment.environment if nodEnvironment != null else null)


func _show_hour() -> void:
	GameSettings.apply_time(GameSettings.time_at_hour(_fltHour), nodSun, nodEnvironment.environment if nodEnvironment != null else null)


## Real time: the hour moves on (the clock's own time when following the clock).
func _process(fltDelta: float) -> void:
	if not bolUseChoices or not bolUseTimeOfDay or not GameSettings.bolRealTime:
		return
	_fltHour = fposmod(_fltHour + fltDelta / 3600.0, 24.0)
	_fltTimeWait -= fltDelta
	if _fltTimeWait > 0.0:
		return
	_fltTimeWait = FLT_TIME_STEP
	if GameSettings.intTimeOfDay == GameSettings.INT_TIME_CLOCK:
		_fltHour = GameSettings.clock_hour()
	_show_hour()


func _unhandled_input(evtInput: InputEvent) -> void:
	if not (evtInput is InputEventKey) or not (evtInput as InputEventKey).pressed or (evtInput as InputEventKey).echo:
		return
	var intKey := (evtInput as InputEventKey).keycode
	if _nodConfirm != null or _nodMenu != null:
		return
	if intKey == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_open_menu()
	elif intKey == KEY_TAB and not (get_viewport().get_camera_3d() is FlyCamera):
		get_viewport().set_input_as_handled()
		if nodLowerHud != null:
			nodLowerHud.visible = not nodLowerHud.visible
	elif intKey == KEY_R and not (get_viewport().get_camera_3d() is FlyCamera):
		get_viewport().set_input_as_handled()
		_ask_restart()


## Esc: the pause menu (the title menu's card), the game waiting meanwhile.
func _open_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var nodLayer := CanvasLayer.new()
	nodLayer.layer = 20
	nodLayer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(nodLayer)
	var nodShade := ColorRect.new()
	nodShade.color = Color(0.02, 0.04, 0.08, 0.35)
	nodShade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nodShade.mouse_filter = Control.MOUSE_FILTER_STOP
	nodLayer.add_child(nodShade)
	var nodMenu := TitleMenu.new()
	nodMenu.bolInRide = true
	nodMenu.intRideSeed = _intRideSeed
	nodMenu.intRideMountains = _intRideMountains
	nodLayer.add_child(nodMenu)
	nodMenu.resume_pressed.connect(_close_menu)
	nodMenu.drive_pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene())
	nodMenu.title_pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file(STR_TITLE_SCENE))
	nodMenu.time_changed.connect(_start_time_of_day)
	nodMenu.options_changed.connect(_apply_options)
	_nodMenu = nodLayer
	get_tree().paused = true


func _close_menu() -> void:
	if _nodMenu != null:
		_nodMenu.queue_free()
		_nodMenu = null
	get_tree().paused = false


## R: a card asking whether to go back to the last station (the game waits meanwhile).
func _ask_restart() -> void:
	var dicSave := SaveGame.read() if SaveGame.bolEnabled else {}
	var strWhere := RailStation.make_name(int(dicSave.seed), int(dicSave.station)) if not dicSave.is_empty() else "the first station"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var nodLayer := CanvasLayer.new()
	nodLayer.layer = 20
	nodLayer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(nodLayer)
	var ctlFull := Control.new()
	ctlFull.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ctlFull.theme = Ui.theme()
	nodLayer.add_child(ctlFull)
	var pnlCard := Ui.card(ctlFull, 0.92)
	var vbxCard := pnlCard.get_child(0) as VBoxContainer
	vbxCard.add_child(Ui.title("Back to %s?" % strWhere, 34))
	vbxCard.add_child(Ui.text("The train goes back to the last station it called at,
with the passengers and parcels it had when it left there.", 20))
	var hbxButtons := HBoxContainer.new()
	hbxButtons.add_theme_constant_override("separation", 12)
	var btnGo := Ui.button("Go back", _restart, 50.0)
	btnGo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbxButtons.add_child(btnGo)
	var btnStay := Ui.button("Keep driving", _close_confirm, 50.0)
	var evtEsc := InputEventKey.new()
	evtEsc.keycode = KEY_ESCAPE
	btnStay.shortcut = Shortcut.new()
	btnStay.shortcut.events = [evtEsc]
	btnStay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbxButtons.add_child(btnStay)
	vbxCard.add_child(hbxButtons)
	_nodConfirm = nodLayer
	get_tree().paused = true
	btnStay.grab_focus.call_deferred()


func _close_confirm() -> void:
	if _nodConfirm != null:
		_nodConfirm.queue_free()
		_nodConfirm = null
	get_tree().paused = false


func _restart() -> void:
	get_tree().paused = false
	GameSettings.bolContinue = SaveGame.bolEnabled and SaveGame.exists()
	get_tree().reload_current_scene()
