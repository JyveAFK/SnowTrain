class_name SnowTrainMain
extends Node3D
## The main scene's root. As it enters the tree, before the terrain or the railway start,
## it hands them the choices from the title screen (GameSettings): the seed and type of
## mountains to the world settings, the same seed and the planner's valley preference to the
## Railway, the time of day to the Sun, WorldEnvironment and sky, and the options (detail,
## chase camera distance, read-out). Esc goes back to the title screen.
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
## The read-out (HUD label); the Read-out option shows or hides it.
@export var nodReadout: CanvasItem
## Use the title screen's choices. Off: everything as set in the editor.
@export var bolUseChoices: bool = true
## Also set the sun and sky for the chosen time of day. Off: the Sun and WorldEnvironment
## stay as set in the editor.
@export var bolUseTimeOfDay: bool = true


func _enter_tree() -> void:
	GameSettings.setup()
	if not bolUseChoices:
		return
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
	if evtInput is InputEventKey and (evtInput as InputEventKey).pressed and (evtInput as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file(STR_TITLE_SCENE)
