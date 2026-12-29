class_name Railway
extends Node3D
## The railway line: plans an endless route ahead of the train (RailRoute), has the ground
## levelled under it and trees kept off it, and lays ballast, sleepers and rails along it in
## chunks that come and go around the train.
##
## Drop it in: a Node3D in the main scene with this script. Point `nodTerrain` at the
## NoiseTerrain (its settings must be a SnowMountainSettings) and give it the three track
## materials. The Train node points at this. The first stretch of line is planned on a worker
## thread while the terrain starts up (the terrain waits for it before it builds any ground,
## so all of it is levelled), the rest a little each frame. When a journey is continued from
## a station far along the line, the line is laid out to there first: from the steering
## choices saved with the journey (dicLine, RailRoute.replay()) in about a second, or, when
## those are missing or no longer give the same line, planned afresh (the same seed always
## gives the same line), which takes a few seconds per 10 km. When a game update has moved the
## line and the valley spur it was saved on isn't there any more, it starts at the ordinary station
## nearest to where the spur was (get_start_station()).
##
## Stations: the route picks them as it plans (RailRoute, RailStation); this node draws the
## ones near the train (Station nodes, children of this one) and says when one appears.
## Where the line crosses itself (RailCrossing) it draws the bridge or level crossing near
## the train (Crossing nodes) in the same way.
##
## Junctions: the sidings and passing loops the route plans (RailBranch) are drawn near the
## train too, each with a signal (ModelOverride id junction/signal) before its points showing
## which way they are set. The picks are kept here in dicPoints (the Train's path reads them).
##
## Tunnels (RailTunnel) are drawn near the train as Tunnel nodes (lining and two portals);
## the portals cut the ground away over their mouths (TunnelPortal.push_cutouts() on the
## terrain's material). While the camera is inside a tunnel the WorldEnvironment's ambient
## light is turned down (fltTunnelDark), so it's dark in there.
##
## Valley forks: the line (RailLine) keeps a route for either side of a fork; objRoute is the one
## the train is on (it changes when the train takes the other side: change_side()). Each route
## is drawn by a LineView child, which does all the drawing named above.
##
## Chunks are built from world positions and placed in scene space, so they follow the
## terrain's floating origin.

## Metres past where a saved valley fork was that a line planned afresh is searched for it (more than
## RailLine.FLT_SIDE_MOST, so one in the same place is always found).
const FLT_SPUR_SEARCH := 9000.0

## Sent once the first stretch of line is planned and the train can be placed.
signal route_ready
## Sent when a station near the train has been laid out (and will be drawn).
signal station_shown(nodStation: Station)
## Sent when the train took the other side of a valley fork: the first stations past its points
## have swapped numbers.
signal sides_changed(objFork: RailFork)

@export var nodTerrain: NoiseTerrain
## Optional: dimmed while the camera is inside a tunnel.
@export var nodEnvironment: WorldEnvironment

@export_group("Route")
## Same seed, same line.
@export var intSeed: int = 1
## World x, z near which the line starts (it starts at the flattest spot within 1.5 km).
@export var vc2Start: Vector2 = Vector2.ZERO
## Steepest grade, rise over run (0.035 = 3.5%).
@export_range(0.005, 0.08) var fltMaxGrade: float = 0.035
## Tightest curve radius (m).
@export var fltMinRadius: float = 280.0
## How much the line prefers valley floors to mountainsides.
@export var fltValleyCost: float = 4.0
## Metres of line kept planned ahead of the train. Keep it beyond the distance where the
## ground is drawn in fine detail (about 7 km), so the ground there is built already levelled.
@export var fltPlanAhead: float = 9000.0
## Milliseconds a frame that may also be spent planning on the main thread (0: none, the
## look-ahead runs on a worker thread). The screenshot tool raises it to plan far ahead fast.
@export var fltPlanBudgetMs: float = 0.0

## What kind of line to lay (the main scene sets it from the seed). Round the lake needs world
## settings with bolLake on.
@export var enmShape: RailLine.Shape = RailLine.Shape.ENDLESS
## Valley forks now and then on an endless line.
@export var bolForks: bool = true

@export_group("Stations")
## Metres from one platform to where the next one may start; the planner then picks the
## first good spot (straight, even ground), up to a few km further on.
@export var fltStationSpacingMin: float = 1500.0
@export var fltStationSpacingMax: float = 3500.0
## Normal platform length (m). The train is about 58 m long.
@export var fltPlatformLength: float = 120.0
## Short and long platforms (m), and the share of stations (after the first) with each.
## Keep the long one at 150 m or under (see RailRoute.platform_length()).
@export var fltShortPlatform: float = 90.0
@export var fltLongPlatform: float = 150.0
@export_range(0.0, 1.0) var fltShortShare: float = 0.25
@export_range(0.0, 1.0) var fltLongShare: float = 0.25
## How far from the centre line the ground is levelled on the platform side (m).
@export var fltYardWidth: float = 24.0
## Metres along the line within which stations are drawn, ahead of and behind the train.
@export var fltStationDrawAhead: float = 4000.0

@export_group("Tunnels")
## Share of the ambient light taken away deep inside a tunnel.
@export_range(0.0, 1.0) var fltTunnelDark: float = 0.8

@export_group("Ground beside the track")
## Extra flat ground beyond the ballast (m each side); keep it at least one terrain vertex
## spacing (2.7 m) so the ground mesh can't rise over the sleepers.
@export var fltShoulderWidth: float = 3.0
## How far the levelled ground sits below the bed (m).
@export var fltFormationDrop: float = 0.3
## Steepest side of a cutting or embankment (rise over run); lower is smoother and wider.
@export_range(0.2, 1.5) var fltSlopeSteepness: float = 0.65
## Where the trodden band beside the line fades out (m from the centre line).
@export var fltTrodHalfWidth: float = 9.0

@export_group("Track")
## Metres of track per chunk (one chunk is built a frame: about 3 ms for 100 m).
@export var fltChunkLength: float = 100.0
## Metres of track drawn ahead of and behind the train.
@export var fltDrawAhead: float = 3000.0
@export var fltDrawBehind: float = 1500.0
@export var matBallast: Material
@export var matSleeper: Material
@export var matRail: Material

## The line with its forks, and the route of it the train is on (null until the terrain settings
## are ready).
var objLine: RailLine
var objRoute: RailRoute
## True once the first stretch is planned.
var bolReady := false
## Distance along the line that chunks are laid around (the Train sets it).
var fltFocus := 0.0
## Plan at least as far as this station before the ride starts (set before the scene enters
## the tree; a continued journey sets it to the station it continues from).
var intPlanToStation := 0
## The saved line of a continued journey, from get_line() (set before the scene enters the
## tree); empty: plan it.
var dicLine := {}
## True when the line was laid from dicLine; false when it had to be planned.
var bolLineReplayed := false
## The spur station the journey was saved at when the line has no such spur any more, or -1.
var intLostSpur := -1
## Metres planned so far while starting up, and how far it is going (for a loading read-out).
var fltStartPlanned := 0.0
var fltStartTarget := 0.0
## The player's picks at the points: Vector2i(branch, end) -> true to take the branch
## (end 0: where it leaves the main line, 1: where a loop comes back in). Shared with the
## Train's path.
var dicPoints := {}
## Milliseconds the last _process() took (the frame-time check reads it).
var fltProcessMs := 0.0

var _arrViews: Array[LineView] = [] # One for each route of the line.
var _fltAmbientBase := -1.0 # The environment's own ambient light energy.
var _fltAmbientSet := -1.0 # What this node last set it to (anything else changed the base: the time of day).
var _fltDark := 0.0 # 0 outside, 1 deep in a tunnel (eased).
var _intPlanTask := -1 # WorkerThreadPool task planning the first stretch.
## Something heavy (a chunk, station, crossing, branch or tunnel) was built this frame.
var bolBuilt := false
var _intSearchTask := -1 # WorkerThreadPool task running the next look-ahead during the ride.
var _vc2LastOrigin := Vector2(INF, INF)


## Makes and starts a RailRoute on these settings (shared with the headless tools).
## Pass objNew to set more of its values first (they are kept).
## A plain endless route with no forks; make_line() for the whole thing.
static func make_route(resSettings: SnowMountainSettings, intRouteSeed: int, vc2Near: Vector2, fltGrade: float = 0.035, fltRadius: float = 280.0, fltValley: float = 4.0, objNew: RailRoute = null) -> RailRoute:
	return make_line(resSettings, RailLine.Shape.ENDLESS, intRouteSeed, vc2Near, fltGrade, fltRadius, fltValley, objNew, false).objRoute


## Makes and starts a whole line of any kind on these settings (RailLine.make()).
static func make_line(resSettings: SnowMountainSettings, enmKind: RailLine.Shape, intRouteSeed: int, vc2Near: Vector2, fltGrade: float = 0.035, fltRadius: float = 280.0,
		fltValley: float = 4.0, objNew: RailRoute = null, bolWithForks: bool = true) -> RailLine:
	if objNew == null:
		objNew = RailRoute.new()
	objNew.intSeed = intRouteSeed
	objNew.fltMaxGrade = fltGrade
	objNew.fltMinRadius = fltRadius
	objNew.fltValleyCost = fltValley
	objNew.fltSnowLine = resSettings.snow_line
	objNew.cbGround = resSettings.natural_height
	objNew.cbValleySide = resSettings.valley_side
	return RailLine.make(resSettings, enmKind, vc2Near, objNew, bolWithForks)


func _ready() -> void:
	if nodTerrain == null:
		push_error("Railway: nodTerrain is not set.")
		return
	if nodTerrain.start_stage >= 2:
		_begin()
	else:
		nodTerrain.stage_started.connect(_on_stage)


func _exit_tree() -> void:
	if _intPlanTask >= 0:
		WorkerThreadPool.wait_for_task_completion(_intPlanTask)
		_intPlanTask = -1
	if _intSearchTask >= 0:
		WorkerThreadPool.wait_for_task_completion(_intSearchTask)
		_intSearchTask = -1


func _on_stage(intStep: int, _intTotal: int, _strTitle: String) -> void:
	# Stage 2 starts once the settings are prepared and before any ground is built.
	if intStep == 2 and objRoute == null:
		_begin()
	# Stage 3 starts the ground: hold it until the first stretch is planned.
	if intStep == 3 and not bolReady:
		nodTerrain.set_process(false)


func _begin() -> void:
	var resSettings := nodTerrain.settings as SnowMountainSettings
	if resSettings == null:
		push_error("Railway: the NoiseTerrain's settings must be a SnowMountainSettings.")
		return
	if nodTerrain.start_stage >= 3:
		push_warning("Railway: the ground is already being built; the first cells will not be levelled.")
	# The settings are prepared by now: the ground shader can have their fields.
	resSettings.apply_farmland(nodTerrain.terrain_material as ShaderMaterial)
	_new_line(resSettings, bolForks)
	fltStartTarget = fltPlanAhead
	if intPlanToStation > 0 and intPlanToStation < RailBranch.INT_SPUR_BASE:
		# Roughly where that station is, for the read-out (2.5 km a station on average).
		fltStartTarget = float(intPlanToStation) * 3800.0 + fltPlanAhead
	elif intPlanToStation >= RailBranch.INT_SPUR_BASE:
		fltStartTarget = _saved_spur_at() + fltPlanAhead
	_intPlanTask = WorkerThreadPool.add_task(_plan_first_stretch, false, "SnowTrain first stretch of line")


## Makes and starts the line on this node's settings.
func _new_line(resSettings: SnowMountainSettings, bolWithForks: bool) -> void:
	objRoute = RailRoute.new()
	objRoute.fltShoulderWidth = fltShoulderWidth
	objRoute.fltFormationDrop = fltFormationDrop
	objRoute.fltSlopeSteepness = fltSlopeSteepness
	objRoute.fltTrodHalfWidth = fltTrodHalfWidth
	objRoute.fltStationSpacingMin = fltStationSpacingMin
	objRoute.fltStationSpacingMax = fltStationSpacingMax
	objRoute.fltPlatformLength = fltPlatformLength
	objRoute.fltShortPlatform = fltShortPlatform
	objRoute.fltLongPlatform = fltLongPlatform
	objRoute.fltShortShare = fltShortShare
	objRoute.fltLongShare = fltLongShare
	objRoute.fltYardWidth = fltYardWidth
	objLine = make_line(resSettings, enmShape, intSeed, vc2Start, fltMaxGrade, fltMinRadius, fltValleyCost, objRoute, bolWithForks)


## The line as laid so far, small enough to save with the journey (RailLine.get_line();
## dicLine takes it back).
func get_line() -> Dictionary:
	return objLine.get_line()


## Lays the line from dicLine. False, with a fresh route to plan on, when there is none or it
## doesn't give the line it was saved from (another planner version, settings or ground).
func _replay_line() -> bool:
	if not (dicLine.get("choices") is PackedByteArray):
		return false
	var intStart := Time.get_ticks_msec()
	var bolLaid := objLine.lay(dicLine)
	objRoute = objLine.objRoute
	if not bolLaid:
		print("[Railway] the saved line is from another version or other settings: planning it again")
		_new_line(nodTerrain.settings as SnowMountainSettings, bolForks and dicLine.has("scan"))
		# The same sides of its forks again.
		for dicFork: Dictionary in dicLine.get("forks", []):
			objLine.arrSidesTaken.append(bool(dicFork.on_b))
		return false
	print("[Railway] %.1f km of saved line laid in %.1f s" % [objRoute.get_length() / 1000.0, (Time.get_ticks_msec() - intStart) / 1000.0])
	return true


## About where the points of the spur the journey was saved on were (m), from the saved line; the
## end of that line when it doesn't say.
func _saved_spur_at() -> float:
	var arrRecords: Array = dicLine.get("forks", [])
	var intFork := intPlanToStation - RailBranch.INT_SPUR_BASE
	var bytChoices: PackedByteArray = dicLine.get("choices", PackedByteArray())
	var intChoices := int((arrRecords[intFork] as Dictionary).get("at", 0)) if intFork < arrRecords.size() else bytChoices.size()
	return float(intChoices * RailRoute.INT_COMMIT) * RailRoute.FLT_STEP


## The spur the journey was saved on isn't on this line: start at the ordinary station nearest to
## where it was.
func _give_up_spur() -> void:
	var fltAt := _saved_spur_at()
	var intNearest := 0
	for intI: int in objRoute.get_station_count():
		if absf(objRoute.get_station(intI).fltStart - fltAt) < absf(objRoute.get_station(intNearest).fltStart - fltAt):
			intNearest = intI
	print("[Railway] no valley spur %d on this line any more: starting at station %d" % [intPlanToStation, intNearest])
	intLostSpur = intPlanToStation
	intPlanToStation = intNearest


## Where a journey saved at station intSaved carries on: there, or at the station picked instead
## when that was a valley spur this line no longer has.
func get_start_station(intSaved: int) -> int:
	return intPlanToStation if intLostSpur >= 0 and intSaved == intLostSpur else intSaved


## On a worker thread (nothing reads the route meanwhile: the terrain is held): plans as far
## as the start station and fltPlanAhead past it, starting with the saved line if there is one.
func _plan_first_stretch() -> void:
	var intStart := Time.get_ticks_msec()
	bolLineReplayed = _replay_line()
	fltStartPlanned = objRoute.get_length()
	var intNextKm := (floori(fltStartPlanned / 5000.0) + 1) * 5
	while true:
		objRoute = objLine.objRoute
		if intPlanToStation >= RailBranch.INT_SPUR_BASE and objRoute.get_station(intPlanToStation) == null \
				and not objLine.is_trying_fork() and objRoute.get_length() > _saved_spur_at() + FLT_SPUR_SEARCH:
			_give_up_spur()
		var objStation := objRoute.get_station(intPlanToStation)
		var fltTo := objStation.fltEnd + fltPlanAhead if objStation != null else INF
		if not objLine.needs_step(fltTo) or (objRoute.is_finished() and objStation == null):
			break
		objLine.plan_step(fltTo)
		fltStartPlanned = objRoute.get_length()
		if fltStartPlanned >= float(intNextKm) * 1000.0:
			print("[Railway] planning the line: %d km" % intNextKm)
			intNextKm += 5
	objRoute.measure_spans()
	if bolForks and enmShape == RailLine.Shape.ENDLESS and objLine.fltScanAt == INF:
		# A journey from before there were forks: only past what it had.
		objLine.fltScanAt = objRoute.get_planned_length()
	print("[Railway] first %.1f km of line planned in %.1f s (%d stations)" % [objRoute.get_length() / 1000.0, (Time.get_ticks_msec() - intStart) / 1000.0, objRoute.get_station_count()])


## True while the line is being planned before the ride starts.
func is_planning_start() -> bool:
	return _intPlanTask >= 0


func _process(fltDelta: float) -> void:
	if _intPlanTask >= 0 and WorkerThreadPool.is_task_completed(_intPlanTask):
		WorkerThreadPool.wait_for_task_completion(_intPlanTask)
		_intPlanTask = -1
		objLine.forks_changed.connect(_on_forks_changed)
		_on_forks_changed()
		bolReady = true
		nodTerrain.set_process(true)
		route_ready.emit()
	if not bolReady:
		return
	var intStart := Time.get_ticks_usec()
	_plan_ahead()
	_stream()
	_tunnel_light(fltDelta)
	fltProcessMs = float(Time.get_ticks_usec() - intStart) / 1000.0
	var vc2Origin := nodTerrain.get_origin()
	if vc2Origin != _vc2LastOrigin:
		_vc2LastOrigin = vc2Origin
		for nodView: LineView in _arrViews:
			nodView.place_all()


## Keeps the line planned fltPlanAhead past the train. The look-ahead (the slow part, 2 to
## 90 ms a step) runs on a worker thread; only laying the chosen nodes (a few ms) happens
## here, at most once a frame. The route is never changed while a look-ahead is running, and
## the look-ahead only reads it, so the main thread may read the line at the same time.
func _plan_ahead() -> void:
	if _intSearchTask >= 0:
		if not WorkerThreadPool.is_task_completed(_intSearchTask):
			return
		_finish_search()
	var fltTo := fltFocus + fltPlanAhead
	var intStart := Time.get_ticks_usec()
	while objLine.needs_step(fltTo) and float(Time.get_ticks_usec() - intStart) < fltPlanBudgetMs * 1000.0:
		objLine.plan_step(fltTo)
	if objLine.needs_step(fltTo):
		_intSearchTask = WorkerThreadPool.add_task(objLine.search.bind(fltTo), false, "SnowTrain line look-ahead")


## Waits for a look-ahead that's running, if there is one, and lays what it chose.
func _finish_search() -> void:
	if _intSearchTask >= 0:
		WorkerThreadPool.wait_for_task_completion(_intSearchTask)
		_intSearchTask = -1
		objLine.commit()


## Plans one more step right now, on the main thread (tools use it to plan far ahead):
## waits for a look-ahead that's running and lays it first.
func plan_step_now() -> void:
	_finish_search()
	objLine.plan_step()


## The Station node for a station index, or null when it isn't drawn now.
func get_station_node(intIndex: int) -> Station:
	for nodView: LineView in _arrViews:
		var nodStation := nodView.get_station_node(intIndex)
		if nodStation != null:
			return nodStation
	return null


## The view of each route of the line.
func get_views() -> Array[LineView]:
	return _arrViews


## A LineView has laid out a station.
func tell_station_shown(nodStation: Station) -> void:
	station_shown.emit(nodStation)


## Draws each route of the line near the train: the one the train is on in full, the other side
## of each fork from its points to where it ends (or would). One heavy piece a frame in all.
func _stream() -> void:
	bolBuilt = false
	for nodView: LineView in _arrViews:
		nodView.stream(fltFocus)
	var matGround := nodTerrain.terrain_material as ShaderMaterial
	var camNow := get_viewport().get_camera_3d()
	if matGround != null:
		TunnelPortal.push_cutouts([matGround] as Array[ShaderMaterial], camNow.global_position if camNow != null else Vector3.ZERO)


## Matches the views to the line's routes after a fork was added or decided or the train changed
## sides. What was drawn stays; the stretch before the points goes to the train's side.
func _on_forks_changed() -> void:
	objRoute = objLine.objRoute
	var nodMain := _view_of(objRoute)
	for objFork: RailFork in objLine.arrForks:
		var nodOther := _view_of(objFork.get_other())
		if objFork == objLine.arrForks[-1] and nodOther.fltFrom < objFork.fltAt:
			nodMain.take_before(nodOther, objFork.fltAt)
		nodOther.set_range(objFork.fltAt, objFork.get_other_end())
	nodMain.set_range(0.0, INF)


func _view_of(objWanted: RailRoute) -> LineView:
	for nodView: LineView in _arrViews:
		if nodView.objRoute == objWanted:
			return nodView
	var nodNew := LineView.new()
	nodNew.nodRailway = self
	nodNew.objRoute = objWanted
	nodNew.name = "Line%d" % _arrViews.size()
	add_child(nodNew)
	_arrViews.append(nodNew)
	return nodNew


## The train is wholly on the other side of a fork not decided yet: that side is the line now.
## The Train calls it, and starts its path again on the new route.
func change_side() -> void:
	_finish_search()
	var intNumber := objLine.get_open_fork().get_number()
	dicPoints[Vector2i(intNumber, 0)] = false
	objLine.change_side()
	sides_changed.emit(objLine.get_open_fork())


## Settles the fork once the train (its back at fltBack along the line) has passed the first station
## on its side.
func settle_fork(fltBack: float) -> void:
	if objLine.is_past_choice(fltBack):
		_finish_search()
		dicPoints[Vector2i(objLine.get_open_fork().get_number(), 0)] = false
		objLine.decide()


## How deep inside a tunnel the camera is: 0 outside or near a portal, up to 1 well inside.
func camera_in_tunnel() -> float:
	var camNow := get_viewport().get_camera_3d()
	if camNow == null or objRoute == null:
		return 0.0
	var vc3World := nodTerrain.to_world(camNow.global_position)
	var fltDeepest := 0.0
	for nodView: LineView in _arrViews:
		var vc4Q := nodView.objRoute.track_query(vc3World.x, vc3World.z)
		if vc4Q.x <= Tunnel.FLT_HALF_WIDTH + 1.0 and vc3World.y <= vc4Q.y + Tunnel.FLT_WALL_TOP + Tunnel.FLT_HALF_WIDTH + 1.0:
			fltDeepest = maxf(fltDeepest, smoothstep(2.0, 40.0, nodView.objRoute.tunnel_inside(vc4Q.z)))
	return fltDeepest


## Dims the ambient light while the camera is in a tunnel.
func _tunnel_light(fltDelta: float) -> void:
	if nodEnvironment == null or nodEnvironment.environment == null:
		return
	var envWorld := nodEnvironment.environment
	if _fltAmbientBase < 0.0 or not is_equal_approx(envWorld.ambient_light_energy, _fltAmbientSet):
		_fltAmbientBase = envWorld.ambient_light_energy
	_fltDark = move_toward(_fltDark, camera_in_tunnel(), fltDelta * 1.5)
	_fltAmbientSet = _fltAmbientBase * (1.0 - fltTunnelDark * _fltDark)
	envWorld.ambient_light_energy = _fltAmbientSet


## World position -> scene position (they differ after the terrain's origin shifts).
func to_scene(vc3World: Vector3) -> Vector3:
	var vc2Origin := nodTerrain.get_origin()
	return vc3World - Vector3(vc2Origin.x, 0.0, vc2Origin.y)
