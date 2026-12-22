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
## gives the same line), which takes a few seconds per 10 km.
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
## Chunks are built from world positions and placed in scene space, so they follow the
## terrain's floating origin.

const STR_SIGNAL := "junction/signal"
## Metres from the main line's centre line to a junction signal.
const FLT_SIGNAL_OUT := 3.6

## Sent once the first stretch of line is planned and the train can be placed.
signal route_ready
## Sent when a station near the train has been laid out (and will be drawn).
signal station_shown(nodStation: Station)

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

## The line (null until the terrain settings are ready).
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
## Metres planned so far while starting up, and how far it is going (for a loading read-out).
var fltStartPlanned := 0.0
var fltStartTarget := 0.0
## The player's picks at the points: Vector2i(branch, end) -> true to take the branch
## (end 0: where it leaves the main line, 1: where a loop comes back in). Shared with the
## Train's path.
var dicPoints := {}
## Milliseconds the last _process() took (the frame-time check reads it).
var fltProcessMs := 0.0

var _dicStations := {} # int station index -> Station
var _dicCrossings := {} # int crossing index -> Crossing
var _dicBranches := {} # int branch index -> Node3D (its track and signals)
var _dicTunnels := {} # int tunnel index -> Tunnel
var _fltAmbientBase := -1.0 # The environment's own ambient light energy.
var _fltAmbientSet := -1.0 # What this node last set it to (anything else changed the base: the time of day).
var _fltDark := 0.0 # 0 outside, 1 deep in a tunnel (eased).
var _dicBranchAt := {} # int branch index -> Vector2 world x, z of its node's origin
var _dicBranchBuilt := {} # int branch index -> metres of its track built so far (one chunk a frame)
var _intPlanTask := -1 # WorkerThreadPool task planning the first stretch.
var _bolBuilt := false # Something heavy (a chunk, station, crossing, branch or tunnel) was built this frame.
var _intSearchTask := -1 # WorkerThreadPool task running the next look-ahead during the ride.
var _fltSearchK := 0.0 # Its answer (RailRoute.choose_curve()).

var _dicChunks := {} # int chunk index -> MeshInstance3D
var _dicChunkAt := {} # int chunk index -> Vector2 world x, z of the chunk's own origin
var _vc2LastOrigin := Vector2(INF, INF)


## Makes and starts a RailRoute on these settings (shared with the headless tools).
## Pass objNew to set more of its values first (they are kept).
static func make_route(resSettings: SnowMountainSettings, intRouteSeed: int, vc2Near: Vector2, fltGrade: float = 0.035, fltRadius: float = 280.0, fltValley: float = 4.0, objNew: RailRoute = null) -> RailRoute:
	if objNew == null:
		objNew = RailRoute.new()
	objNew.intSeed = intRouteSeed
	objNew.fltMaxGrade = fltGrade
	objNew.fltMinRadius = fltRadius
	objNew.fltValleyCost = fltValley
	objNew.fltSnowLine = resSettings.snow_line
	objNew.cbGround = resSettings.natural_height
	objNew.cbValleySide = resSettings.valley_side
	resSettings.objRoute = objNew
	objNew.start(vc2Near)
	return objNew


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
	_new_route(resSettings)
	fltStartTarget = fltPlanAhead
	if intPlanToStation > 0:
		# Roughly where that station is, for the read-out (2.5 km a station on average).
		fltStartTarget = float(intPlanToStation) * 3800.0 + fltPlanAhead
	_intPlanTask = WorkerThreadPool.add_task(_plan_first_stretch, false, "SnowTrain first stretch of line")


## Makes and starts objRoute on this node's settings.
func _new_route(resSettings: SnowMountainSettings) -> void:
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
	objRoute = make_route(resSettings, intSeed, vc2Start, fltMaxGrade, fltMinRadius, fltValleyCost, objRoute)


## The line as laid so far, small enough to save with the journey: the planner's choices and
## a number to check them by (dicLine takes it back).
func get_line() -> Dictionary:
	return {"choices": objRoute.get_choices(), "check": objRoute.get_line_check()}


## Lays the line from dicLine. False, with a fresh route to plan on, when there is none or it
## doesn't give the line it was saved from (another planner version, settings or ground).
func _replay_line() -> bool:
	if not (dicLine.get("choices") is PackedByteArray):
		return false
	var intStart := Time.get_ticks_msec()
	objRoute.replay(dicLine.choices)
	if objRoute.get_line_check() != int(dicLine.get("check", 0)):
		print("[Railway] the saved line is from another version or other settings: planning it again")
		_new_route(nodTerrain.settings as SnowMountainSettings)
		return false
	print("[Railway] %.1f km of saved line laid in %.1f s" % [objRoute.get_length() / 1000.0, (Time.get_ticks_msec() - intStart) / 1000.0])
	return true


## On a worker thread (nothing reads the route meanwhile: the terrain is held): plans as far
## as the start station and fltPlanAhead past it, starting with the saved line if there is one.
func _plan_first_stretch() -> void:
	var intStart := Time.get_ticks_msec()
	bolLineReplayed = _replay_line()
	fltStartPlanned = objRoute.get_length()
	var intNextKm := (floori(fltStartPlanned / 5000.0) + 1) * 5
	while true:
		var objStation := objRoute.get_station(intPlanToStation)
		if objStation != null and objRoute.get_length() >= objStation.fltEnd + fltPlanAhead:
			break
		objRoute.plan_step()
		fltStartPlanned = objRoute.get_length()
		if fltStartPlanned >= float(intNextKm) * 1000.0:
			print("[Railway] planning the line: %d km" % intNextKm)
			intNextKm += 5
	objRoute.measure_spans()
	print("[Railway] first %.1f km of line planned in %.1f s (%d stations)" % [objRoute.get_length() / 1000.0, (Time.get_ticks_msec() - intStart) / 1000.0, objRoute.get_station_count()])


## True while the line is being planned before the ride starts.
func is_planning_start() -> bool:
	return _intPlanTask >= 0


func _process(fltDelta: float) -> void:
	if _intPlanTask >= 0 and WorkerThreadPool.is_task_completed(_intPlanTask):
		WorkerThreadPool.wait_for_task_completion(_intPlanTask)
		_intPlanTask = -1
		bolReady = true
		nodTerrain.set_process(true)
		route_ready.emit()
	if not bolReady:
		return
	var intStart := Time.get_ticks_usec()
	_bolBuilt = false
	_plan_ahead()
	_stream_chunks()
	_stream_stations()
	_stream_crossings()
	_stream_branches()
	_show_points()
	_stream_tunnels()
	_tunnel_light(fltDelta)
	fltProcessMs = float(Time.get_ticks_usec() - intStart) / 1000.0
	var vc2Origin := nodTerrain.get_origin()
	if vc2Origin != _vc2LastOrigin:
		_vc2LastOrigin = vc2Origin
		for intKey: int in _dicChunks:
			_place(intKey)
		for intKey: int in _dicStations:
			_place_station(_dicStations[intKey])
		for intKey: int in _dicCrossings:
			_place_crossing(_dicCrossings[intKey])
		for intKey: int in _dicBranches:
			_place_branch(intKey)
		for intKey: int in _dicTunnels:
			_place_tunnel(_dicTunnels[intKey])


## Keeps the line planned fltPlanAhead past the train. The look-ahead (the slow part, 2 to
## 90 ms a step) runs on a worker thread; only laying the chosen nodes (a few ms) happens
## here, at most once a frame. The route is never changed while a look-ahead is running, and
## the look-ahead only reads it, so the main thread may read the line at the same time.
func _plan_ahead() -> void:
	if _intSearchTask >= 0:
		if not WorkerThreadPool.is_task_completed(_intSearchTask):
			return
		WorkerThreadPool.wait_for_task_completion(_intSearchTask)
		_intSearchTask = -1
		objRoute.commit_step(_fltSearchK)
	var intStart := Time.get_ticks_usec()
	while objRoute.get_length() < fltFocus + fltPlanAhead and float(Time.get_ticks_usec() - intStart) < fltPlanBudgetMs * 1000.0:
		objRoute.plan_step()
	if objRoute.get_length() < fltFocus + fltPlanAhead:
		_intSearchTask = WorkerThreadPool.add_task(_search, false, "SnowTrain line look-ahead")


## Plans one more step right now, on the main thread (tools use it to plan far ahead):
## waits for a look-ahead that's running and lays it first.
func plan_step_now() -> void:
	if _intSearchTask >= 0:
		WorkerThreadPool.wait_for_task_completion(_intSearchTask)
		_intSearchTask = -1
		objRoute.commit_step(_fltSearchK)
	objRoute.plan_step()


func _search() -> void:
	_fltSearchK = objRoute.choose_curve()


## The Station node for a station index, or null when it isn't drawn now.
func get_station_node(intIndex: int) -> Station:
	return _dicStations.get(intIndex, null)


## Lays out stations near the train and drops ones far behind or ahead (one a frame, and
## only when nothing else heavy was built this frame).
func _stream_stations() -> void:
	for intKey: int in _dicStations.keys():
		var objStation := objRoute.get_station(intKey)
		if absf(objStation.get_middle() - fltFocus) > fltStationDrawAhead + 500.0:
			_dicStations[intKey].queue_free()
			_dicStations.erase(intKey)
	for intI: int in objRoute.get_station_count():
		var objStation := objRoute.get_station(intI)
		if objStation.fltStart > fltFocus + fltStationDrawAhead:
			break
		if _dicStations.has(intI) or absf(objStation.get_middle() - fltFocus) > fltStationDrawAhead \
				or objStation.fltEnd + Station.FLT_RAMP > objRoute.get_length():
			continue
		if _bolBuilt:
			return
		_bolBuilt = true
		var nodStation := Station.new()
		nodStation.build(objRoute, objStation)
		add_child(nodStation)
		_dicStations[intI] = nodStation
		_place_station(nodStation)
		station_shown.emit(nodStation)
		return


func _place_station(nodStation: Station) -> void:
	var vc2Origin := nodTerrain.get_origin()
	nodStation.global_position = Vector3(nodStation.vc2At.x - vc2Origin.x, 0.0, nodStation.vc2At.y - vc2Origin.y)


## Lays out bridges and level crossings near the train (on either track through them) and
## drops ones far away (one a frame).
func _stream_crossings() -> void:
	for intKey: int in _dicCrossings.keys():
		if objRoute.get_crossing(intKey).distance_from(fltFocus) > fltStationDrawAhead + 500.0:
			_dicCrossings[intKey].queue_free()
			_dicCrossings.erase(intKey)
	for intI: int in objRoute.get_crossing_count():
		var objCross := objRoute.get_crossing(intI)
		if _dicCrossings.has(intI) or objCross.distance_from(fltFocus) > fltStationDrawAhead:
			continue
		if not objCross.bolMeasured:
			continue
		if _bolBuilt:
			return
		_bolBuilt = true
		var nodCrossing := Crossing.new()
		nodCrossing.build(objRoute, objCross, nodTerrain.settings.height)
		add_child(nodCrossing)
		_dicCrossings[intI] = nodCrossing
		_place_crossing(nodCrossing)
		return


func _place_crossing(nodCrossing: Crossing) -> void:
	var vc2Origin := nodTerrain.get_origin()
	nodCrossing.global_position = Vector3(nodCrossing.vc2At.x - vc2Origin.x, 0.0, nodCrossing.vc2At.y - vc2Origin.y)


## Lays out sidings and loops near the train (track, buffer stop, signals) and drops ones far
## away (one a frame).
func _stream_branches() -> void:
	for intKey: int in _dicBranches.keys():
		var objOld := objRoute.get_branch(intKey)
		if objOld.get_main_end() < fltFocus - fltDrawBehind - 500.0 or objOld.fltJoinAt > fltFocus + fltDrawAhead + 500.0:
			_dicBranches[intKey].queue_free()
			_dicBranches.erase(intKey)
			_dicBranchAt.erase(intKey)
			_dicBranchBuilt.erase(intKey)
	if _bolBuilt:
		return
	# Finish the track of a branch already started, one chunk a frame.
	for intKey: int in _dicBranchBuilt:
		_bolBuilt = true
		_build_branch_chunk(intKey)
		return
	for intI: int in objRoute.get_branch_count():
		var objBranch := objRoute.get_branch(intI)
		if objBranch.fltJoinAt > fltFocus + fltDrawAhead:
			break
		if _dicBranches.has(intI) or objBranch.get_main_end() < fltFocus - fltDrawBehind or not objBranch.is_ready():
			continue
		_bolBuilt = true
		_build_branch(objBranch)
		return


func _build_branch(objBranch: RailBranch) -> void:
	var vc3At := objBranch.sample_point(objBranch.fltLength * 0.5)
	var vc2At := Vector2(vc3At.x, vc3At.z)
	var nodBranch := Node3D.new()
	nodBranch.name = "Branch%d" % objBranch.intIndex
	var bolSiding := objBranch.enmKind == RailBranch.Kind.SIDING
	# Signals: before the points where the branch leaves (facing trains going forwards), and
	# for a loop past where it comes back in (facing trains going backwards). On the side away
	# from the branch.
	_add_signal(nodBranch, vc2At, objBranch.fltJoinAt - 25.0, -objBranch.intSide, 1, Vector2i(objBranch.intIndex, 0))
	if not bolSiding:
		_add_signal(nodBranch, vc2At, objBranch.get_rejoin_at() + 25.0, -objBranch.intSide, -1, Vector2i(objBranch.intIndex, 1))
	add_child(nodBranch)
	_dicBranches[objBranch.intIndex] = nodBranch
	_dicBranchAt[objBranch.intIndex] = vc2At
	_dicBranchBuilt[objBranch.intIndex] = 0.0
	_place_branch(objBranch.intIndex)


## Adds the next chunk of a branch's track (its signals are already up).
func _build_branch_chunk(intKey: int) -> void:
	var objBranch := objRoute.get_branch(intKey)
	var fltS: float = _dicBranchBuilt[intKey]
	var fltTo := minf(fltS + fltChunkLength, objBranch.fltLength)
	var bolLast := fltTo >= objBranch.fltLength - 0.01
	var mshChunk := MeshInstance3D.new()
	mshChunk.mesh = TrackMesh.build(objBranch, fltS, fltTo, _dicBranchAt[intKey], matBallast, matSleeper, matRail, false,
			bolLast and objBranch.enmKind == RailBranch.Kind.SIDING)
	(_dicBranches[intKey] as Node3D).add_child(mshChunk)
	if bolLast:
		_dicBranchBuilt.erase(intKey)
	else:
		_dicBranchBuilt[intKey] = fltTo


## A signal at main-line distance fltS, on intOnSide of the main line, facing trains coming
## along it going intFacing (1 forwards).
func _add_signal(nodBranch: Node3D, vc2At: Vector2, fltS: float, intOnSide: int, intFacing: int, vc2iPoints: Vector2i) -> void:
	var nodSignal := ModelOverride.instantiate(STR_SIGNAL)
	if nodSignal == null:
		return
	var vc3Fwd := objRoute.sample_forward(fltS)
	var vc3Flat := Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized()
	var vc3Right := Vector3(-vc3Flat.z, 0.0, vc3Flat.x)
	var vc3Pos := objRoute.sample_point(fltS) + vc3Right * (FLT_SIGNAL_OUT * float(intOnSide)) - Vector3(vc2At.x, 0.0, vc2At.y)
	# -Z faces the train coming towards it.
	nodSignal.transform = Transform3D(Basis.looking_at(-vc3Flat * float(intFacing), Vector3.UP), vc3Pos) * nodSignal.transform
	nodSignal.set_meta("points", vc2iPoints)
	# The branch is on the train's left or right as it comes up to the points.
	nodSignal.set_meta("branch_side", -intOnSide * intFacing)
	nodBranch.add_child(nodSignal)


## Shows each drawn signal's lamp for the way its points are set.
func _show_points() -> void:
	for intKey: int in _dicBranches:
		for nodChild: Node in (_dicBranches[intKey] as Node3D).get_children():
			if not nodChild.has_meta("points"):
				continue
			var bolBranch := bool(dicPoints.get(nodChild.get_meta("points"), false))
			var intSide := int(nodChild.get_meta("branch_side"))
			_show_lamp(nodChild, "Straight", not bolBranch)
			_show_lamp(nodChild, "BranchLeft", bolBranch and intSide < 0)
			_show_lamp(nodChild, "BranchRight", bolBranch and intSide > 0)


static func _show_lamp(nodSignal: Node, strName: String, bolOn: bool) -> void:
	var nodLamp := nodSignal.find_child(strName, true, false) as Node3D
	if nodLamp != null and nodLamp.visible != bolOn:
		nodLamp.visible = bolOn


func _place_branch(intKey: int) -> void:
	var vc2At: Vector2 = _dicBranchAt[intKey]
	var vc2Origin := nodTerrain.get_origin()
	(_dicBranches[intKey] as Node3D).global_position = Vector3(vc2At.x - vc2Origin.x, 0.0, vc2At.y - vc2Origin.y)


## Lays out tunnels near the train and drops ones far away (one a frame), and keeps the
## ground cut away over the nearest portals.
func _stream_tunnels() -> void:
	for intKey: int in _dicTunnels.keys():
		var objOld := objRoute.get_tunnel(intKey)
		if objOld.fltTo < fltFocus - fltDrawBehind - 500.0 or objOld.fltFrom > fltFocus + fltDrawAhead + 500.0:
			_dicTunnels[intKey].queue_free()
			_dicTunnels.erase(intKey)
	for intI: int in objRoute.get_tunnel_count():
		var objTunnel := objRoute.get_tunnel(intI)
		if objTunnel.fltFrom > fltFocus + fltDrawAhead:
			break
		if _dicTunnels.has(intI) or objTunnel.fltTo < fltFocus - fltDrawBehind or objTunnel.fltTo + 20.0 > objRoute.get_length():
			continue
		if _bolBuilt:
			break
		_bolBuilt = true
		var nodTunnel := Tunnel.new()
		nodTunnel.build(objRoute, objTunnel)
		add_child(nodTunnel)
		_dicTunnels[intI] = nodTunnel
		_place_tunnel(nodTunnel)
		break
	var matGround := nodTerrain.terrain_material as ShaderMaterial
	var camNow := get_viewport().get_camera_3d()
	if matGround != null:
		TunnelPortal.push_cutouts([matGround] as Array[ShaderMaterial], camNow.global_position if camNow != null else Vector3.ZERO)


func _place_tunnel(nodTunnel: Tunnel) -> void:
	var vc2Origin := nodTerrain.get_origin()
	nodTunnel.global_position = Vector3(nodTunnel.vc2At.x - vc2Origin.x, 0.0, nodTunnel.vc2At.y - vc2Origin.y)


## How deep inside a tunnel the camera is: 0 outside or near a portal, up to 1 well inside.
func camera_in_tunnel() -> float:
	var camNow := get_viewport().get_camera_3d()
	if camNow == null or objRoute == null:
		return 0.0
	var vc3World := nodTerrain.to_world(camNow.global_position)
	var vc4Q := objRoute.track_query(vc3World.x, vc3World.z)
	if vc4Q.x > Tunnel.FLT_HALF_WIDTH + 1.0 or vc3World.y > vc4Q.y + Tunnel.FLT_WALL_TOP + Tunnel.FLT_HALF_WIDTH + 1.0:
		return 0.0
	return smoothstep(2.0, 40.0, objRoute.tunnel_inside(vc4Q.z))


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


func _stream_chunks() -> void:
	var intFirst := maxi(floori((fltFocus - fltDrawBehind) / fltChunkLength), 0)
	var intLast := floori((fltFocus + fltDrawAhead) / fltChunkLength)
	for intKey: int in _dicChunks.keys():
		if intKey < intFirst or intKey > intLast:
			_dicChunks[intKey].queue_free()
			_dicChunks.erase(intKey)
			_dicChunkAt.erase(intKey)
	# Build one chunk per frame, nearest the train first.
	var intBest := -1
	var fltBest := INF
	for intKey: int in range(intFirst, intLast + 1):
		if _dicChunks.has(intKey) or float(intKey + 1) * fltChunkLength > objRoute.get_length():
			continue
		var fltD := absf((float(intKey) + 0.5) * fltChunkLength - fltFocus)
		if fltD < fltBest:
			fltBest = fltD
			intBest = intKey
	if intBest >= 0:
		_bolBuilt = true
		_build_chunk(intBest)


func _build_chunk(intKey: int) -> void:
	var fltS0 := float(intKey) * fltChunkLength
	var vc3At := objRoute.sample_point(fltS0)
	var vc2At := Vector2(vc3At.x, vc3At.z)
	var nodChunk := MeshInstance3D.new()
	nodChunk.name = "Track%d" % intKey
	nodChunk.mesh = TrackMesh.build(objRoute, fltS0, fltS0 + fltChunkLength, vc2At, matBallast, matSleeper, matRail, intKey == 0)
	add_child(nodChunk)
	_dicChunks[intKey] = nodChunk
	_dicChunkAt[intKey] = vc2At
	_place(intKey)


func _place(intKey: int) -> void:
	var vc2At: Vector2 = _dicChunkAt[intKey]
	var vc2Origin := nodTerrain.get_origin()
	(_dicChunks[intKey] as Node3D).global_position = Vector3(vc2At.x - vc2Origin.x, 0.0, vc2At.y - vc2Origin.y)
