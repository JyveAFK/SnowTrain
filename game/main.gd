class_name SnowTrainMain
extends Node3D
## The main scene's root. As it enters the tree, before the terrain or the railway start,
## it hands them the choices from the title screen (GameSettings): the seed and type of
## mountains to the world settings, the same seed and the planner's valley preference to the
## Railway, the time of day to the Sun, WorldEnvironment and sky, and the options (detail,
## chase camera distance, read-out).
##
## Esc (or the pause button, top left) pauses with the title menu's card (TitleMenu,
## bolInRide), with the scoreboard (ScoreCard) beside it: the time of day and the options
## change at once and Keep driving carries on where you are; only a new seed or type of
## mountains starts the ride again (a new journey there). The title screen and Back to the
## last station are buttons on it.
## Tab (or the HUD button, top right) cycles the HUD: both parts, the lower part only (journey
## card, dials and cab levers), the top part only (read-out and route map), none, then both
## again. The keys still work whatever shows. The buttons themselves (HudButtons) always show.
##
## Music (RideMusic, the Music node): the seed's tune, carried on from the title screen.
## The train's speed drives how often phrases come, tunnels and the pause menu muffle it, the
## bell rings coming out of a tunnel, and it settles home at every station stop.
## Time of day: GameSettings' preset or the device's clock; with real time ticked it moves on
## during the ride, an hour in an hour.
##
## Seasons: a new journey moves the season on by one (GameSettings.start_season()), a saved one
## keeps its own. Weather falls round the camera, and its grey skies go on top of the time of day.
##
## Journeys: when the title screen's Continue was picked (GameSettings.bolContinue), the
## saved journey (SaveGame) decides the seed and type of mountains, the station the train
## starts at (the line is planned out to it first) and what's aboard (Journey). Otherwise a
## new journey starts at the first station. Back to the last station (a pause-menu button)
## asks, then goes back to the last station the train called at, as saved there.
##
## Career: a new journey takes the career's train and upgrades (Career.snapshot()) unless a free
## ride was picked; a saved one keeps those it set off with. Score and tickets on the pause menu
## opens the score (CareerPages). A journey is completed at a station (ArrivalScene): the upgrades
## then open over the platform, and New journey there starts the next one.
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
## Station brakes and the driver's mate, and the driver's coffee (upgrades, Career).
@export var nodMate: DriversMate
@export var nodCafe: CafeBreak
## The read-out (HUD label); the Read-out option adds the frame rate and camera to it.
@export var nodReadout: ViewHud
## The lower HUD (journey card, dials, cab levers) and the top HUD (read-out, route map):
## Tab cycles them.
@export var nodLowerHud: CanvasItem
@export var nodTopHud: CanvasItem
## The corner buttons (pause, HUD, cameras, route map).
@export var nodButtons: HudButtons
## The music. A tune carried on from the title screen takes its place.
@export var nodMusic: RideMusic
## Use the title screen's choices. Off: everything as set in the editor.
@export var bolUseChoices: bool = true
## Also set the sun and sky for the chosen time of day. Off: the Sun and WorldEnvironment
## stay as set in the editor.
@export var bolUseTimeOfDay: bool = true


## Seconds between time-of-day updates while time passes.
const FLT_TIME_STEP := 1.0
## The HUD's states, in Tab's order: [lower shown, top shown].
const ARR_HUD_MODES: Array[Array] = [[true, true], [true, false], [false, true], [false, false]]
## How muffled the music is behind the pause menu (0 to 1).
const FLT_PAUSE_HUSH := 0.6
## Metres above the snow line for the music's most open view.
const FLT_OPEN_HEIGHT := 350.0

var _nodConfirm: CanvasLayer
var _nodMenu: CanvasLayer
var _intRideSeed := 0
var _intRideMountains := 0
var _fltHour := 12.0 # Hour of the day shown now (with real time or the clock).
var _fltTimeWait := 0.0
var _dicLight := {} # The time of day's look shown now, before the weather.
var _fltOvercastShown := 0.0
var _intHudMode := 0
var _fltTunnelWas := 0.0 # The camera's depth in a tunnel last frame (for the bell coming out).


func _enter_tree() -> void:
	GameSettings.setup()
	Seasons.watch_models(get_tree())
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
			nodRailway.dicLine = dicSave.get("line", {}) as Dictionary
			# (Journeys from before there were other kinds of line are on endless ones.)
			nodRailway.enmShape = clampi(int(dicSave.get("shape", 0)), 0, RailLine.Shape.size() - 1) as RailLine.Shape
		if nodTrain != null:
			nodTrain.intStartStation = intStation
			nodTrain.intStartDirection = -1 if int(dicSave.get("direction", 1)) < 0 else 1
		GameSettings.continue_season(dicSave)
		print("[SnowTrain] carrying on from station %d" % intStation)
	else:
		if SaveGame.bolEnabled: # (The headless tools set the season themselves.)
			GameSettings.start_season(SaveGame.is_players_own())
		if nodRailway != null:
			nodRailway.enmShape = GameSettings.line_shape()
	var dicCareer: Dictionary = dicSave.get("career", {}) if not dicSave.is_empty() else Career.snapshot()
	_apply_career(dicCareer)
	if nodJourney != null:
		nodJourney.dicStart = dicSave
	if nodTerrain != null and nodTerrain.settings is SnowMountainSettings:
		var resWorld := (nodTerrain.settings as SnowMountainSettings).duplicate(true) as SnowMountainSettings
		GameSettings.configure_world(resWorld)
		resWorld.fltBusier = Career.busier(dicCareer)
		resWorld.bolLake = nodRailway != null and nodRailway.enmShape == RailLine.Shape.LAKE_LOOP
		nodTerrain.settings = resWorld
		resWorld.apply_thaw(nodTerrain.terrain_material as ShaderMaterial)
		resWorld.apply_season(nodTerrain.terrain_material as ShaderMaterial)
		nodTerrain.tree_mesh = SnowyTree.for_season(resWorld.enmSeason)
		nodTerrain.tree_mix = Undergrowth.mix(resWorld.enmSeason)
		nodTerrain.forest_floor_color = Seasons.forest_floor(resWorld.enmSeason)
		nodTerrain.view_cells = GameSettings.ARR_DETAIL_VIEW_CELLS[GameSettings.intDetail]
	if nodRailway != null:
		GameSettings.configure_railway(nodRailway)
		if nodRailway.matBallast is StandardMaterial3D:
			(nodRailway.matBallast as StandardMaterial3D).albedo_color = Seasons.look(GameSettings.enmSeason).ballast
	_intRideSeed = GameSettings.intWorldSeed
	_intRideMountains = GameSettings.intMountainType
	_start_time_of_day()
	_apply_options()
	print("[SnowTrain] %s, %s, seed %d, %s, %s%s" % [Seasons.ARR_NAMES[GameSettings.enmSeason],
		RailLine.ARR_SHAPE_NAMES[nodRailway.enmShape] if nodRailway != null else "no line", GameSettings.intWorldSeed,
		GameSettings.ARR_MOUNTAIN_NAMES[GameSettings.intMountainType].get_slice(":", 0),
		GameSettings.ARR_TIME_NAMES[GameSettings.intTimeOfDay].get_slice(":", 0), ", real time" if GameSettings.bolRealTime else ""])


## The career's train, its room, and its helpers (all as in the scene for a free ride).
func _apply_career(dicCareer: Dictionary) -> void:
	if dicCareer.is_empty():
		return
	if nodTrain != null:
		TrainMaker.outfit(nodTrain, dicCareer)
	if nodJourney != null:
		nodJourney.dicCareer = dicCareer
		nodJourney.intSeats = Career.seats(dicCareer)
		nodJourney.intParcelRoom = Career.parcel_room(dicCareer)
	if nodMate != null:
		nodMate.intStationBrakes = Career.level(dicCareer, "auto_stop")
		nodMate.bolHasMate = Career.level(dicCareer, "mate") > 0
		nodMate.bolDriving = nodMate.bolHasMate
	if nodCafe != null:
		nodCafe.bolCafe = Career.level(dicCareer, "cafe") > 0
	print("[SnowTrain] career journey %d: %s" % [Career.journey_of(dicCareer), Career.stage(Career.journey_of(dicCareer)).name])


func _ready() -> void:
	nodMusic = RideMusic.take_carried(nodMusic)
	if nodMusic != null:
		nodMusic.play_seed(GameSettings.intWorldSeed)
		nodMusic.carry_on()
		if nodJourney != null:
			nodJourney.call_started.connect(func(_objStation: RailStation) -> void: nodMusic.resolve())
	if nodJourney != null and nodJourney.nodArrival != null:
		nodJourney.nodArrival.journey_completed.connect(_complete_journey)
	if nodButtons != null:
		nodButtons.pause_pressed.connect(func() -> void:
			if _nodConfirm == null and _nodMenu == null:
				_open_menu())
		nodButtons.hud_pressed.connect(cycle_hud)
		nodButtons.camera_pressed.connect(func() -> void:
			if nodChaseCamera != null:
				nodChaseCamera.cycle_view())
		nodButtons.map_pressed.connect(func() -> void:
			var nodMap := nodTopHud.find_child("RouteMap", false, false) as RouteMapCard if nodTopHud != null else null
			if nodMap != null:
				nodMap.bolShown = not nodMap.bolShown)
	_show_hud()


## Tab: both parts of the HUD, the lower part only, the top part only, none, both again.
func cycle_hud() -> void:
	_intHudMode = (_intHudMode + 1) % ARR_HUD_MODES.size()
	_show_hud()


func _show_hud() -> void:
	var arrMode: Array = ARR_HUD_MODES[_intHudMode]
	if nodLowerHud != null:
		nodLowerHud.visible = bool(arrMode[0])
	if nodTopHud != null:
		nodTopHud.visible = bool(arrMode[1])


## The options that can change during the ride: chase camera distance and the read-out.
func _apply_options() -> void:
	if nodChaseCamera != null:
		nodChaseCamera.fltDistance = GameSettings.ARR_CAMERA_DISTANCE[GameSettings.intCameraDistance]
	if nodReadout != null:
		nodReadout.bolShowStats = GameSettings.bolShowReadout


## Sets the sun and sky for the time of day picked (again after a change in the menu).
func _start_time_of_day() -> void:
	if not bolUseChoices or not bolUseTimeOfDay:
		return
	_fltHour = GameSettings.start_hour()
	GameSettings.fltHourShown = _fltHour
	_fltTimeWait = 0.0
	if GameSettings.bolRealTime:
		_show_hour()
	else:
		_show_light(GameSettings.time_values())


func _show_hour() -> void:
	GameSettings.fltHourShown = _fltHour
	_show_light(GameSettings.time_at_hour(_fltHour))


func _show_light(dicTime: Dictionary) -> void:
	_dicLight = dicTime
	_fltOvercastShown = GameSettings.fltOvercast
	GameSettings.apply_time(dicTime, nodSun, nodEnvironment.environment if nodEnvironment != null else null)


func _process(fltDelta: float) -> void:
	_feed_music()
	_pass_time(fltDelta)
	# The weather coming or going.
	if not _dicLight.is_empty() and absf(GameSettings.fltOvercast - _fltOvercastShown) > 0.02:
		_show_light(_dicLight)


## The music follows the ride: speed, how high and open the view is, tunnels (muffled, and
## the bell coming out), and carrying on once the train has left a station.
func _feed_music() -> void:
	if nodMusic == null or nodTrain == null or nodRailway == null:
		return
	var fltTunnel := nodRailway.camera_in_tunnel() if nodRailway.bolReady else 0.0
	nodMusic.fltHush = fltTunnel
	if _fltTunnelWas > 0.5 and fltTunnel < 0.05:
		nodMusic.ring_bell()
	if fltTunnel > 0.5 or fltTunnel < 0.05:
		_fltTunnelWas = fltTunnel
	if not nodTrain.visible or nodTrain.objPath == null:
		return
	nodMusic.fltSpeed = clampf(nodTrain.get_speed() / maxf(nodTrain.fltSpeedLimit, 1.0), 0.0, 1.0)
	# (By the winter snow line, so the music opens up on the heights in summer too.)
	var fltAbove := nodTrain.get_height_above_snow_line() + float(Seasons.look(GameSettings.enmSeason).snow_lift)
	nodMusic.fltOpenness = clampf(fltAbove / FLT_OPEN_HEIGHT, 0.0, 1.0) * (1.0 - fltTunnel)
	if nodMusic.is_resolved() and nodJourney != null and nodJourney.enmPhase == Journey.Phase.TRAVELLING:
		nodMusic.carry_on()


## Real time: the hour moves on (the clock's own time when following the clock).
func _pass_time(fltDelta: float) -> void:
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
		cycle_hud()


## Pauses or carries on, the music hushed behind the menu meanwhile.
func _set_paused(bolPaused: bool) -> void:
	get_tree().paused = bolPaused
	if nodMusic != null:
		nodMusic.fltHush = FLT_PAUSE_HUSH if bolPaused else 0.0


## Before reloading or leaving the scene: the tune carries on.
func _leave() -> void:
	_set_paused(false)
	if nodMusic != null:
		nodMusic.fltHush = 0.0
		nodMusic.carry()


## Esc: the pause menu (the title menu's card) with the scoreboard, the game waiting meanwhile.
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
	if nodRailway != null:
		nodMenu.enmRideShape = nodRailway.enmShape
	nodMenu.strBackTo = _last_station_name()
	nodMenu.bolCareerRide = nodJourney != null and not nodJourney.dicCareer.is_empty()
	nodLayer.add_child(nodMenu)
	var pnlScore := ScoreCard.make(nodJourney, nodTrain)
	nodMenu.add_child(pnlScore)
	nodMenu.resume_pressed.connect(_close_menu)
	nodMenu.drive_pressed.connect(func() -> void:
		_leave()
		get_tree().reload_current_scene())
	nodMenu.title_pressed.connect(func() -> void:
		_leave()
		get_tree().change_scene_to_file(STR_TITLE_SCENE))
	nodMenu.score_pressed.connect(_open_score.bind(nodLayer, nodMenu))
	nodMenu.back_pressed.connect(func() -> void:
		_close_menu()
		_ask_restart())
	nodMenu.options_shown.connect(func(bolShown: bool) -> void: pnlScore.visible = not bolShown)
	nodMenu.time_changed.connect(_start_time_of_day)
	nodMenu.options_changed.connect(_apply_options)
	_nodMenu = nodLayer
	_set_paused(true)


## The journey was completed at a station: its points become tickets, and the upgrades open over the
## platform. (As _nodMenu, so Esc doesn't pause; the train is held meanwhile.)
func _complete_journey() -> void:
	Career.finish(nodJourney)
	GameSettings.bolFreeRide = false # (It may have been picked for new journeys since this one set off.)
	GameSettings.intWorldSeed = randi() % 100000
	GameSettings.save_settings()
	_nodMenu = CanvasLayer.new()
	_nodMenu.layer = 20
	add_child(_nodMenu)
	var nodShade := ColorRect.new()
	nodShade.color = Color(0.02, 0.04, 0.08, 0.35)
	nodShade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nodShade.mouse_filter = Control.MOUSE_FILTER_STOP
	_nodMenu.add_child(nodShade)
	var nodPages := CareerPages.new()
	_nodMenu.add_child(nodPages)
	nodPages.set_off.connect(func() -> void:
		GameSettings.bolContinue = false
		_leave()
		get_tree().reload_current_scene())


## The score page, in place of the pause menu.
func _open_score(nodLayer: CanvasLayer, nodMenu: TitleMenu) -> void:
	nodMenu.visible = false
	var nodPages := CareerPages.new()
	nodPages.nodJourney = nodJourney
	nodLayer.add_child(nodPages)
	nodPages.closed.connect(func() -> void:
		nodPages.queue_free()
		nodMenu.visible = true)


func _close_menu() -> void:
	if _nodMenu != null:
		_nodMenu.queue_free()
		_nodMenu = null
	_set_paused(false)


## The last station the train called at (the saved one), for the pause menu's button.
func _last_station_name() -> String:
	var dicSave := SaveGame.read() if SaveGame.bolEnabled else {}
	return RailStation.make_name(int(dicSave.seed), int(dicSave.station)) if not dicSave.is_empty() else "the first station"


## Back to the last station (pause menu): a card asking first (the game waits meanwhile).
func _ask_restart() -> void:
	var strWhere := _last_station_name()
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
	_set_paused(true)
	btnStay.grab_focus.call_deferred()


func _close_confirm() -> void:
	if _nodConfirm != null:
		_nodConfirm.queue_free()
		_nodConfirm = null
	_set_paused(false)


func _restart() -> void:
	_leave()
	GameSettings.bolContinue = SaveGame.bolEnabled and SaveGame.exists()
	get_tree().reload_current_scene()
