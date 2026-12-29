class_name LoadingScreen
extends CanvasLayer
## The loading screen: LuvDGodot.png on black, with a line under it saying what is being
## built (laying the line, building the mountains) while the main scene starts up. It stays
## until the train is on the line, the ground right round it is drawn at full detail and the
## ground ahead nearly so, then fades out and frees itself. Shown again whenever the main scene starts (New journey,
## Continue, R back to the last station). The same picture is the boot splash
## (Project Settings > Application > Boot Splash), so the two follow on from each other.
##
## Drop it in: a CanvasLayer in the main scene with this script; point `nodTerrain`,
## `nodRailway` and `nodTrain` at the scene's own nodes. Untick `bolShow` to skip it.

## The world is there and this is on its way out.
signal finished

## The room the title menu takes on the left.
const FLT_MENU := 648.0

## Show the loading screen at all.
@export var bolShow: bool = true
@export var texImage: Texture2D = preload("res://LuvDGodot.png")
@export var colBackground: Color = Color.BLACK
@export var nodTerrain: NoiseTerrain
@export var nodRailway: Railway
@export var nodTrain: Train

@export_group("When to hide")
## Ground within this distance of the camera must be drawn at full detail (m).
## The terrain's first_distance in main.tscn is the same, so that this ground is built first.
@export var fltReadyRadius: float = 300.0
## In front of the camera, the ground within this distance (m) may be up to intReadyCoarser
## levels coarser than it will be. The rest fills in during the ride.
@export var fltReadyAhead: float = 4000.0
@export_range(0, 3) var intReadyCoarser: int = 1
## Shown at least this long, so it doesn't flash by (s).
@export var fltMinShow: float = 1.0
## Hidden after this long whatever happens, so it can never get stuck (s).
@export var fltMaxShow: float = 120.0
## Fade-out time (s).
@export var fltFade: float = 0.6

## Only the picture, to the right, and no line of words (the title menu is on the left and says it).
var bolQuiet := false:
	set(bolNew):
		bolQuiet = bolNew
		if _lblStage != null:
			_lblStage.visible = not bolNew
			_trcImage.offset_left = FLT_MENU if bolNew else 0.0

var _ctlRoot: Control
var _lblStage: Label
var _trcImage: TextureRect
var _intStartMsec := 0
var _fltShown := 0.0
var _fltNextCheck := 0.0
var _intMostWaiting := 0 # The most cells it has waited for, and the share of them done.
var _fltGroundDone := 0.0
var _bolHiding := false
var _nodGradual: GradualView # In a browser: lets the scene in bit by bit behind this screen.


func _ready() -> void:
	if not bolShow:
		queue_free()
		return
	layer = 30
	_intStartMsec = Time.get_ticks_msec()
	_ctlRoot = Control.new()
	_ctlRoot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctlRoot.mouse_filter = Control.MOUSE_FILTER_STOP
	_ctlRoot.theme = Ui.theme()
	add_child(_ctlRoot)
	var rctBack := ColorRect.new()
	rctBack.color = colBackground
	rctBack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rctBack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctlRoot.add_child(rctBack)
	var trcImage := TextureRect.new()
	trcImage.texture = texImage
	trcImage.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	trcImage.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	trcImage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	trcImage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trcImage.offset_left = FLT_MENU if bolQuiet else 0.0
	_trcImage = trcImage
	_ctlRoot.add_child(trcImage)
	_lblStage = Ui.text("", 22)
	_lblStage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lblStage.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82))
	_lblStage.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_lblStage.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_lblStage.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lblStage.offset_bottom = -60.0
	_ctlRoot.add_child(_lblStage)
	if nodTerrain != null:
		nodTerrain.hurry = true # Nothing to see behind this screen, so nothing to keep smooth.
	_lblStage.visible = not bolQuiet
	_lblStage.text = get_stage()
	if OS.has_feature("web"):
		_nodGradual = GradualView.new()
		add_child(_nodGradual)
		_nodGradual.start(get_parent())


func _process(_fltDelta: float) -> void:
	if _bolHiding:
		return
	# Wall-clock time: frames can be long while the world builds.
	_fltShown = float(Time.get_ticks_msec() - _intStartMsec) / 1000.0
	if _fltShown < _fltNextCheck:
		return
	_fltNextCheck = _fltShown + 0.25 # This walks every cell, so not every frame.
	_count_ground()
	_lblStage.text = get_stage()
	if (_fltShown >= fltMinShow and is_world_ready()) or _fltShown >= fltMaxShow:
		hide_now()


## True once the train is on the line and the ground round the camera is drawn.
func is_world_ready() -> bool:
	if nodRailway != null and (not nodRailway.bolReady or nodRailway.is_planning_start()):
		return false
	if nodTrain != null and not nodTrain.visible:
		return false
	if nodTerrain != null and not nodTerrain.is_ready_around(fltReadyRadius, fltReadyAhead, intReadyCoarser):
		return false
	return _nodGradual == null or _nodGradual.is_done()


## Fade out and free the loading screen.
func hide_now() -> void:
	if _bolHiding:
		return
	_bolHiding = true
	if nodTerrain != null:
		nodTerrain.hurry = false
	if _nodGradual != null:
		_nodGradual.queue_free()
		_nodGradual = null
	finished.emit()
	print("[SnowTrain] loaded in %.1f s" % _fltShown)
	WebShaders.report()
	var twnFade := create_tween()
	twnFade.tween_property(_ctlRoot, "modulate:a", 0.0, fltFade)
	twnFade.tween_callback(queue_free)


## How much of the ground this screen waits for is there; it never goes back down.
func _count_ground() -> void:
	if nodTerrain == null or not nodTerrain.is_loading():
		return
	var intWaiting := nodTerrain.count_unready_around(fltReadyRadius, fltReadyAhead, intReadyCoarser)
	_intMostWaiting = maxi(_intMostWaiting, intWaiting)
	if _intMostWaiting > 0:
		_fltGroundDone = maxf(_fltGroundDone, 1.0 - float(intWaiting) / float(_intMostWaiting))


## The line under the picture: what is being built and how far along it is.
func get_stage() -> String:
	if nodRailway != null and nodRailway.is_planning_start():
		return "Laying the line…   %.0f of %.0f km" % [nodRailway.fltStartPlanned / 1000.0,
			maxf(nodRailway.fltStartTarget, nodRailway.fltStartPlanned) / 1000.0]
	if nodTerrain != null and nodTerrain.is_loading():
		if _intMostWaiting > 0:
			return "Building the mountains…   %d%%" % floori(_fltGroundDone * 100.0)
		return "Building the mountains…"
	return "Nearly there…"
