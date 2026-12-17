class_name SnowTrainMain
extends Node3D
## The main scene's root. As it enters the tree, before the terrain or the railway start,
## it hands them the choices from the title screen (GameSettings): the seed and type of
## mountains to the world settings, the same seed and the planner's valley preference to the
## Railway, the time of day to the Sun, WorldEnvironment and sky, and the options (detail,
## chase camera distance, read-out). Esc goes back to the title screen.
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
## Use the title screen's choices. Off: everything as set in the editor.
@export var bolUseChoices: bool = true
## Also set the sun and sky for the chosen time of day. Off: the Sun and WorldEnvironment
## stay as set in the editor.
@export var bolUseTimeOfDay: bool = true


var _nodConfirm: CanvasLayer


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
	if bolUseTimeOfDay:
		GameSettings.apply_time(GameSettings.time_values(), nodSun, nodEnvironment.environment if nodEnvironment != null else null)
	if nodChaseCamera != null:
		nodChaseCamera.fltDistance = GameSettings.ARR_CAMERA_DISTANCE[GameSettings.intCameraDistance]
	if nodReadout != null:
		nodReadout.visible = GameSettings.bolShowReadout
	print("[SnowTrain] seed %d, %s, %s" % [GameSettings.intWorldSeed,
		GameSettings.ARR_MOUNTAIN_NAMES[GameSettings.intMountainType].get_slice(":", 0),
		GameSettings.ARR_TIME_NAMES[GameSettings.intTimeOfDay].get_slice(":", 0)])


func _unhandled_input(evtInput: InputEvent) -> void:
	if not (evtInput is InputEventKey) or not (evtInput as InputEventKey).pressed or (evtInput as InputEventKey).echo:
		return
	var intKey := (evtInput as InputEventKey).keycode
	if _nodConfirm != null:
		return
	if intKey == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file(STR_TITLE_SCENE)
	elif intKey == KEY_R and not (get_viewport().get_camera_3d() is FlyCamera):
		get_viewport().set_input_as_handled()
		_ask_restart()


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
