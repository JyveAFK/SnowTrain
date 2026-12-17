class_name Railway
extends Node3D
## The railway line: plans an endless route ahead of the train (RailRoute), has the ground
## levelled under it and trees kept off it, and lays ballast, sleepers and rails along it in
## chunks that come and go around the train.
##
## Drop it in: a Node3D in the main scene with this script. Point `nodTerrain` at the
## NoiseTerrain (its settings must be a SnowMountainSettings) and give it the three track
## materials. The Train node points at this. The first stretch of line is planned while the
## terrain starts up (before any ground is built), the rest a little each frame.
##
## Chunks are built from world positions and placed in scene space, so they follow the
## terrain's floating origin.

## Sent once the first stretch of line is planned and the train can be placed.
signal route_ready

@export var nodTerrain: NoiseTerrain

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
## Milliseconds per frame spent planning more line.
@export var fltPlanBudgetMs: float = 2.0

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
## Metres of track per chunk.
@export var fltChunkLength: float = 200.0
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

var _dicChunks := {} # int chunk index -> MeshInstance3D
var _dicChunkAt := {} # int chunk index -> Vector2 world x, z of the chunk's own origin
var _vc2LastOrigin := Vector2(INF, INF)


## Makes and starts a RailRoute on these settings (shared with the headless tools).
static func make_route(resSettings: SnowMountainSettings, intRouteSeed: int, vc2Near: Vector2, fltGrade: float = 0.035, fltRadius: float = 280.0, fltValley: float = 4.0) -> RailRoute:
	var objNew := RailRoute.new()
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


func _on_stage(intStep: int, _intTotal: int, _strTitle: String) -> void:
	# Stage 2 starts once the settings are prepared and before any ground is built.
	if intStep == 2 and objRoute == null:
		_begin()


func _begin() -> void:
	var resSettings := nodTerrain.settings as SnowMountainSettings
	if resSettings == null:
		push_error("Railway: the NoiseTerrain's settings must be a SnowMountainSettings.")
		return
	if nodTerrain.start_stage >= 3:
		push_warning("Railway: the ground is already being built; the first cells will not be levelled.")
	var intStart := Time.get_ticks_msec()
	objRoute = make_route(resSettings, intSeed, vc2Start, fltMaxGrade, fltMinRadius, fltValleyCost)
	objRoute.fltShoulderWidth = fltShoulderWidth
	objRoute.fltFormationDrop = fltFormationDrop
	objRoute.fltSlopeSteepness = fltSlopeSteepness
	objRoute.fltTrodHalfWidth = fltTrodHalfWidth
	var intNextKm := 1
	while objRoute.get_length() < fltPlanAhead:
		objRoute.plan_step()
		if objRoute.get_length() >= float(intNextKm) * 1000.0:
			print("[Railway] planning the line: %d / %.0f km" % [intNextKm, fltPlanAhead / 1000.0])
			intNextKm += 1
	print("[Railway] first %.1f km of line planned in %.1f s" % [objRoute.get_length() / 1000.0, (Time.get_ticks_msec() - intStart) / 1000.0])
	bolReady = true
	route_ready.emit()


func _process(_fltDelta: float) -> void:
	if not bolReady:
		return
	var intStart := Time.get_ticks_usec()
	while objRoute.get_length() < fltFocus + fltPlanAhead and float(Time.get_ticks_usec() - intStart) < fltPlanBudgetMs * 1000.0:
		objRoute.plan_step()
	_stream_chunks()
	var vc2Origin := nodTerrain.get_origin()
	if vc2Origin != _vc2LastOrigin:
		_vc2LastOrigin = vc2Origin
		for intKey: int in _dicChunks:
			_place(intKey)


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
