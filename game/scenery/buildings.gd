class_name Buildings
extends Node3D
## Draws the buildings near the camera: the scattered cottages, farmsteads and hamlets and the
## big stations' villages that BuildingSites picks. Each stands level on its own stone plinth
## (the ground is never changed for it), with snow on its roof above the snow line and its
## windows lit at night.
##
## Drop it in: a Node3D in the main scene with this script, after the Railway; point
## `nodTerrain` and `nodRailway` at the scene's own nodes. They go up a building at a time
## (FLT_BUDGET_MS a frame) and not in a frame the Railway spent on something heavy. Without a
## terrain (the title screen) call show_around() instead.
##
## The models come from ModelOverride ids ("building/cottage" and so on, BuildingSites.STR_*),
## so your own in user_models/ take their place. What a model of yours can have:
## - its origin at floor level in the middle of the footprint, its front facing -Z, metres.
##   The plinth is made to fit its footprint;
## - meshes whose names start with "Windows": they glow warm at night;
## - nodes whose names start with "Glow" (lamps, smoke...): shown only at night;
## - nodes whose names start with "HourHand" and "MinuteHand" (the clock tower): turned to the
##   time of day about their own Z, clockwise as you look at the face from their +Z side;
##   build them pointing up (+Y), at twelve.
## The placeholders' meshes named "Walls" and "Roof" are painted from DIC_PAINT, so no two
## neighbours look the same; yours keep their own materials.

const ARR_WALLS: Array[Color] = [Color(0.93, 0.9, 0.82), Color(0.9, 0.8, 0.66), Color(0.84, 0.86, 0.9),
		Color(0.78, 0.55, 0.44), Color(0.6, 0.4, 0.28), Color(0.72, 0.76, 0.68)]
const ARR_ROOFS: Array[Color] = [Color(0.5, 0.24, 0.19), Color(0.27, 0.32, 0.38), Color(0.44, 0.33, 0.25), Color(0.25, 0.36, 0.32)]
const ARR_BARN_WALLS: Array[Color] = [Color(0.56, 0.2, 0.16), Color(0.38, 0.27, 0.2), Color(0.28, 0.38, 0.3), Color(0.66, 0.6, 0.5)]
const ARR_BARN_ROOFS: Array[Color] = [Color(0.34, 0.34, 0.37), Color(0.42, 0.26, 0.21)]
## ModelOverride id -> [wall colours, roof colours] for the placeholders.
const DIC_PAINT: Dictionary = {
	BuildingSites.STR_COTTAGE: [ARR_WALLS, ARR_ROOFS],
	BuildingSites.STR_HOUSE: [ARR_WALLS, ARR_ROOFS],
	BuildingSites.STR_FARMHOUSE: [ARR_WALLS, ARR_ROOFS],
	BuildingSites.STR_BARN: [ARR_BARN_WALLS, ARR_BARN_ROOFS],
	BuildingSites.STR_SHED: [ARR_BARN_WALLS, ARR_BARN_ROOFS],
}
const COL_PLINTH := Color(0.46, 0.44, 0.42)
const FLT_PLINTH_OUT := 0.5 # m the plinth stands out past the walls.
const FLT_PLINTH_TOP := 0.2 # m the plinth shows above the highest ground under it.
const FLT_MAX_DROP := 4.0 # m of ground height across a footprint; steeper and it isn't built.
const FLT_BUDGET_MS := 2.0
## Not built in a frame that the Railway spent longer than this on (ms).
const FLT_RAILWAY_BUSY_MS := 2.0
const FLT_LOOK_EVERY := 0.5 # s between looks round for buildings to put up or take down.
## Sites this close to the line (m) are only kept when their roll is under FLT_NEAR_KEEP.
const FLT_NEAR_LINE := 110.0
const FLT_NEAR_KEEP := 0.6
## Metres either side of the local snow line over which roofs go from bare to white.
const FLT_SNOW_BLEND := 60.0

@export var nodTerrain: NoiseTerrain
@export var nodRailway: Railway
## Buildings are drawn within this distance of the camera (m).
@export var fltDrawDistance: float = 3500.0

## The world and line to draw for, and the world x, z at the scene's origin. Taken from
## nodTerrain and nodRailway when they are set.
var resWorld: SnowMountainSettings
var objRoute: RailRoute
var vc2Origin := Vector2.ZERO

var _dicShown := {} # Vector2i square, or int station index -> Node3D of the site
var _arrTodo: Array[Array] = [] # [site Node3D, item Dictionary] still to put up, nearest site first.
var _intStations := 0 # Stations already looked at for a village.
var _objVillageRoute: RailRoute # The route they are on.
var _fltWait := 0.0
var _bolAllSeen := false # The last look round got through every square in reach.
## Longest main-thread time spent in one frame (ms), for the frame-time check.
var fltWorstMs := 0.0
var _fltLightsShown := -1.0
var _fltHourShown := -1.0
var _dicTemplates := {} # ModelOverride id -> Node3D, copied for each building.
var _arrGlows: Array[Node3D] = []
var _arrHands: Array[Node3D] = []

static var _dicPaints := {}
static var _matPlinth: StandardMaterial3D
static var _matGlow: ShaderMaterial
static var _arrSnow: Array[ShaderMaterial] = []


func _ready() -> void:
	if nodTerrain == null:
		return
	# Every model loaded now, behind the loading screen, not as the first of each comes up.
	for strId: String in [BuildingSites.STR_COTTAGE, BuildingSites.STR_HOUSE, BuildingSites.STR_FARMHOUSE, BuildingSites.STR_BARN,
			BuildingSites.STR_SHED, BuildingSites.STR_SILO, BuildingSites.STR_CHAPEL, BuildingSites.STR_CLOCK_TOWER]:
		_template(strId)


func _exit_tree() -> void:
	for strId: String in _dicTemplates:
		if _dicTemplates[strId] != null:
			(_dicTemplates[strId] as Node3D).free()
	_dicTemplates.clear()


func _process(fltDelta: float) -> void:
	var intStart := Time.get_ticks_usec()
	_run(fltDelta)
	fltWorstMs = maxf(fltWorstMs, float(Time.get_ticks_usec() - intStart) / 1000.0)


func _run(fltDelta: float) -> void:
	_show_time()
	if nodTerrain == null or nodRailway == null or not nodRailway.bolReady:
		return
	resWorld = nodTerrain.settings as SnowMountainSettings
	objRoute = nodRailway.objRoute
	if resWorld == null or resWorld.objSites == null:
		return
	if vc2Origin != nodTerrain.get_origin():
		vc2Origin = nodTerrain.get_origin()
		for varKey: Variant in _dicShown:
			_place(_dicShown[varKey])
	_find_villages()
	if nodRailway.fltProcessMs > FLT_RAILWAY_BUSY_MS:
		return
	_fltWait -= fltDelta
	if _fltWait <= 0.0:
		_fltWait = FLT_LOOK_EVERY
		var camNow := get_viewport().get_camera_3d()
		if camNow != null:
			_look_round(Vector2(camNow.global_position.x, camNow.global_position.z) + vc2Origin, fltDrawDistance, FLT_BUDGET_MS)
		if not _bolAllSeen:
			_fltWait = 0.0 # Carry on next frame.
		return
	_put_up(FLT_BUDGET_MS)


## Puts up everything within fltDistance of a world point at once, for a world and line without
## a terrain node (the title screen); takes down what was there before.
func show_around(resNewWorld: SnowMountainSettings, objNewRoute: RailRoute, vc2At: Vector2, fltDistance: float) -> void:
	for varKey: Variant in _dicShown.keys():
		_take_down(varKey)
	resWorld = resNewWorld
	objRoute = objNewRoute
	vc2Origin = vc2At
	if resWorld.objSites == null:
		return
	_look_round(vc2At, fltDistance, INF)
	_put_up(INF)


## Buildings standing now.
func get_building_count() -> int:
	var intCount := 0
	for varKey: Variant in _dicShown:
		intCount += (_dicShown[varKey] as Node3D).get_child_count()
	return intCount


## True while buildings in reach are still to be put up.
func is_building() -> bool:
	return not _arrTodo.is_empty() or not _bolAllSeen


# ---------------------------------------------------------------- which ones

## Picks the villages of big stations as the line past them is laid (km ahead of the train, so
## their trees are cleared before that ground is drawn close up).
func _find_villages() -> void:
	if objRoute != _objVillageRoute:
		# The other side of a fork: other stations from its points on.
		var intSame := 0
		while _objVillageRoute != null and intSame < _intStations and intSame < objRoute.get_station_count() \
				and _objVillageRoute.get_station(intSame) == objRoute.get_station(intSame):
			intSame += 1
		for intStation: int in range(intSame, _intStations):
			resWorld.objSites.drop_village(intStation)
			if _dicShown.has(intStation):
				_take_down(intStation)
		_intStations = intSame
		_objVillageRoute = objRoute
	while _intStations < objRoute.get_station_count():
		var objStation := objRoute.get_station(_intStations)
		if objRoute.get_length() < BuildingSites.village_ready_at(objStation):
			return
		if RailStation.is_big(objRoute.intSeed, _intStations):
			resWorld.objSites.add_village(objRoute, objStation)
		_intStations += 1


## Lists the sites in reach that aren't up yet, nearest first, and takes down those far away
## or that the line has since been planned over. Squares nobody has asked about yet take a
## while to work out: after fltBudgetMs the rest are left for the next look.
func _look_round(vc2Eye: Vector2, fltReach: float, fltBudgetMs: float) -> void:
	var intStart := Time.get_ticks_usec()
	_bolAllSeen = true
	for varKey: Variant in _dicShown.keys():
		var dicOld := _site(varKey)
		if vc2Eye.distance_to(dicOld.at) > fltReach + 300.0 or not _clear_of_line(varKey, dicOld):
			_take_down(varKey)
	var arrFound: Array[Array] = [] # [distance, key]
	var vc2iFrom := BuildingSites.cell_at(vc2Eye.x - fltReach, vc2Eye.y - fltReach)
	var vc2iTo := BuildingSites.cell_at(vc2Eye.x + fltReach, vc2Eye.y + fltReach)
	for intZ: int in range(vc2iFrom.y, vc2iTo.y + 1):
		for intX: int in range(vc2iFrom.x, vc2iTo.x + 1):
			var vc2iCell := Vector2i(intX, intZ)
			if float(Time.get_ticks_usec() - intStart) > fltBudgetMs * 1000.0 and not resWorld.objSites.is_known(vc2iCell):
				_bolAllSeen = false
				continue
			_consider(vc2iCell, vc2Eye, fltReach, arrFound)
	for intStation: int in _intStations:
		_consider(intStation, vc2Eye, fltReach, arrFound)
	arrFound.sort_custom(func(arrA: Array, arrB: Array) -> bool: return arrA[0] < arrB[0])
	for arrSite: Array in arrFound:
		var varKey: Variant = arrSite[1]
		var nodSite := Node3D.new()
		nodSite.name = ("Village%s" if varKey is int else "Site%s") % str(varKey).validate_node_name()
		nodSite.set_meta("at", _site(varKey).at)
		add_child(nodSite)
		_dicShown[varKey] = nodSite
		_place(nodSite)
		for dicItem: Dictionary in _site(varKey).items:
			_arrTodo.append([nodSite, dicItem])


func _consider(varKey: Variant, vc2Eye: Vector2, fltReach: float, arrFound: Array[Array]) -> void:
	if _dicShown.has(varKey):
		return
	var dicSite := _site(varKey)
	if dicSite.is_empty():
		return
	var fltD := vc2Eye.distance_to(dicSite.at)
	if fltD <= fltReach and _clear_of_line(varKey, dicSite):
		arrFound.append([fltD, varKey])


func _site(varKey: Variant) -> Dictionary:
	if varKey is int:
		return resWorld.objSites.get_village(varKey)
	return resWorld.objSites.get_site(varKey)


## False for a scattered site where the railway runs, or near it and left out by its roll, or
## in a big station's village.
func _clear_of_line(varKey: Variant, dicSite: Dictionary) -> bool:
	if varKey is int:
		return true
	var vc2At: Vector2 = dicSite.at
	var fltLine := _track_distance(vc2At)
	if fltLine < float(dicSite.radius) + BuildingSites.FLT_TRACK_ROOM:
		return false
	if fltLine < FLT_NEAR_LINE and float(dicSite.near) > FLT_NEAR_KEEP:
		return false
	for intStation: int in _intStations:
		var dicVillage := resWorld.objSites.get_village(intStation)
		if not dicVillage.is_empty() and vc2At.distance_to(dicVillage.at) < float(dicVillage.radius) + float(dicSite.radius):
			return false
	return true


## Metres to the nearest track, on either side of a fork.
func _track_distance(vc2At: Vector2) -> float:
	if resWorld.objGround != null:
		return resWorld.objGround.track_distance(vc2At.x, vc2At.y)
	return objRoute.track_query(vc2At.x, vc2At.y).x


func _take_down(varKey: Variant) -> void:
	var nodSite: Node3D = _dicShown[varKey]
	_dicShown.erase(varKey)
	_arrTodo = _arrTodo.filter(func(arrNext: Array) -> bool: return arrNext[0] != nodSite)
	_arrGlows = _arrGlows.filter(func(nodGlow: Node3D) -> bool: return not nodSite.is_ancestor_of(nodGlow))
	_arrHands = _arrHands.filter(func(nodHand: Node3D) -> bool: return not nodSite.is_ancestor_of(nodHand))
	nodSite.queue_free()


func _place(nodSite: Node3D) -> void:
	var vc2At: Vector2 = nodSite.get_meta("at")
	nodSite.position = Vector3(vc2At.x - vc2Origin.x, 0.0, vc2At.y - vc2Origin.y)


# ---------------------------------------------------------------- putting them up

func _put_up(fltBudgetMs: float) -> void:
	var intStart := Time.get_ticks_usec()
	while not _arrTodo.is_empty():
		var arrNext: Array = _arrTodo.pop_front()
		_build(arrNext[0] as Node3D, arrNext[1])
		if float(Time.get_ticks_usec() - intStart) >= fltBudgetMs * 1000.0:
			return


## One building on its plinth, level with the highest ground under it.
func _build(nodSite: Node3D, dicItem: Dictionary) -> void:
	var nodTemplate := _template(dicItem.id)
	if nodTemplate == null:
		return
	var aabbFoot: AABB = nodTemplate.get_meta("foot")
	var fltScale: float = dicItem.scale
	var vc2At: Vector2 = dicItem.at
	var basTurn := Basis(Vector3.UP, float(dicItem.turn))
	var fltLow := INF
	var fltHigh := -INF
	for intZ: int in 3:
		for intX: int in 3:
			var vc3Local := aabbFoot.position + aabbFoot.size * Vector3(float(intX) * 0.5, 0.0, float(intZ) * 0.5)
			var vc3P := basTurn * (vc3Local * fltScale)
			var vc2P := vc2At + Vector2(vc3P.x, vc3P.z)
			if _track_distance(vc2P) < BuildingSites.FLT_TRACK_ROOM * 0.8:
				return
			var fltH := resWorld.height(vc2P.x, vc2P.y)
			fltLow = minf(fltLow, fltH)
			fltHigh = maxf(fltHigh, fltH)
	if fltHigh - fltLow > FLT_MAX_DROP:
		return
	var fltFloor := fltHigh + FLT_PLINTH_TOP
	var nodBuilding := Node3D.new()
	nodBuilding.name = String(dicItem.id).get_file().to_pascal_case()
	var vc2Off := vc2At - (nodSite.get_meta("at") as Vector2)
	nodBuilding.transform = Transform3D(basTurn, Vector3(vc2Off.x, fltFloor, vc2Off.y))
	var nodModel := nodTemplate.duplicate() as Node3D
	nodModel.transform = Transform3D(Basis.from_scale(Vector3.ONE * fltScale), Vector3.ZERO) * nodModel.transform
	nodBuilding.add_child(nodModel)
	var fltDeep := fltHigh - fltLow + FLT_PLINTH_TOP + 1.0
	var mshBox := BoxMesh.new()
	mshBox.size = Vector3(aabbFoot.size.x * fltScale + FLT_PLINTH_OUT * 2.0, fltDeep, aabbFoot.size.z * fltScale + FLT_PLINTH_OUT * 2.0)
	mshBox.material = _plinth_material()
	var nodPlinth := MeshInstance3D.new()
	nodPlinth.name = "Plinth"
	nodPlinth.mesh = mshBox
	var vc3Mid := aabbFoot.get_center() * fltScale
	# A finger under the floor, so the two never lie in the same plane.
	nodPlinth.position = Vector3(vc3Mid.x, -fltDeep * 0.5 - 0.02, vc3Mid.z)
	nodBuilding.add_child(nodPlinth)
	nodSite.add_child(nodBuilding, true)
	_dress(nodBuilding, dicItem, _snow_material(fltFloor - resWorld.snow_line_at(vc2At.x, vc2At.y)))
	_decorate(nodBuilding, dicItem, aabbFoot, fltFloor)


## The season's decorations (SeasonProps): something in front of some houses, and a big one
## beside a clock tower, on the ground there.
func _decorate(nodBuilding: Node3D, dicItem: Dictionary, aabbFoot: AABB, fltFloor: float) -> void:
	var intPick: int = dicItem.pick
	var strId := ""
	var fltSize := 1.0
	var vc3At := Vector3.ZERO
	match str(dicItem.id):
		BuildingSites.STR_COTTAGE, BuildingSites.STR_HOUSE, BuildingSites.STR_FARMHOUSE:
			strId = SeasonProps.yard_id(intPick)
			vc3At = Vector3(2.6 if intPick % 2 == 0 else -2.6, 0.0, aabbFoot.position.z * float(dicItem.scale) - 2.4)
		BuildingSites.STR_CLOCK_TOWER:
			strId = SeasonProps.decor().square
			fltSize = SeasonProps.decor().square_size
			vc3At = Vector3(aabbFoot.end.x + 4.5, 0.0, 0.0)
	if strId == "":
		return
	var vc3Out := nodBuilding.basis * vc3At
	vc3At.y = resWorld.height(dicItem.at.x + vc3Out.x, dicItem.at.y + vc3Out.z) - fltFloor - 0.05
	if absf(vc3At.y) > FLT_MAX_DROP:
		return
	var nodPiece := SeasonProps.make(strId)
	if nodPiece == null:
		return
	nodPiece.transform = Transform3D(Basis.from_scale(Vector3.ONE * fltSize), vc3At) * nodPiece.transform
	nodBuilding.add_child(nodPiece)


## The model for an id, made once and copied from then on, with its footprint (from its
## meshes near the ground) as meta "foot". Null when it couldn't be made.
func _template(strId: String) -> Node3D:
	if _dicTemplates.has(strId):
		return _dicTemplates[strId]
	var nodNew := ModelOverride.instantiate(strId)
	if nodNew != null:
		var aabbFoot := AABB()
		var bolAny := false
		for nodMesh: MeshInstance3D in _meshes(nodNew):
			var trnMesh := Transform3D.IDENTITY
			var nodUp: Node = nodMesh
			while nodUp is Node3D:
				trnMesh = (nodUp as Node3D).transform * trnMesh
				if nodUp == nodNew:
					break
				nodUp = nodUp.get_parent()
			var aabbMesh := trnMesh * nodMesh.get_aabb()
			# Roofs and signs up in the air don't need ground under them.
			if aabbMesh.position.y < 1.0:
				aabbFoot = aabbFoot.merge(aabbMesh) if bolAny else aabbMesh
				bolAny = true
		if not bolAny:
			aabbFoot = AABB(Vector3(-3.0, 0.0, -3.0), Vector3(6.0, 1.0, 6.0))
		nodNew.set_meta("foot", aabbFoot)
	_dicTemplates[strId] = nodNew
	return nodNew


static func _meshes(nodRoot: Node) -> Array[MeshInstance3D]:
	var arrOut: Array[MeshInstance3D] = []
	if nodRoot is MeshInstance3D:
		arrOut.append(nodRoot as MeshInstance3D)
	for nodChild: Node in nodRoot.find_children("*", "MeshInstance3D", true, false):
		arrOut.append(nodChild as MeshInstance3D)
	return arrOut


## Paint, snow and window glow on one building's meshes, and its lamps and clock hands.
func _dress(nodBuilding: Node3D, dicItem: Dictionary, matSnow: ShaderMaterial) -> void:
	var bolOwn := ModelOverride.has_override(dicItem.id)
	for nodMesh: MeshInstance3D in _meshes(nodBuilding):
		var strName := String(nodMesh.name)
		if strName.begins_with("Windows"):
			if bolOwn:
				nodMesh.material_overlay = _glow_material()
			continue
		if strName.contains("Hand"):
			continue
		if not bolOwn and DIC_PAINT.has(dicItem.id):
			var arrPaint: Array = DIC_PAINT[dicItem.id]
			var intPick: int = dicItem.pick
			if strName == "Walls":
				nodMesh.material_override = _paint((arrPaint[0] as Array[Color])[intPick % (arrPaint[0] as Array).size()])
			elif strName == "Roof":
				nodMesh.material_override = _paint((arrPaint[1] as Array[Color])[(intPick >> 5) % (arrPaint[1] as Array).size()])
		if matSnow != null:
			nodMesh.material_overlay = matSnow
	for nodChild: Node in nodBuilding.find_children("Glow*", "Node3D", true, false):
		_arrGlows.append(nodChild as Node3D)
		_fltLightsShown = -1.0
	for strHand: String in ["HourHand*", "MinuteHand*"]:
		for nodChild: Node in nodBuilding.find_children(strHand, "Node3D", true, false):
			nodChild.set_meta("rest", (nodChild as Node3D).basis)
			_arrHands.append(nodChild as Node3D)
			_fltHourShown = -1.0


## Night lamps on or off, and the clock towers' hands.
func _show_time() -> void:
	if GameSettings.fltNightLights != _fltLightsShown:
		_fltLightsShown = GameSettings.fltNightLights
		for nodGlow: Node3D in _arrGlows:
			nodGlow.visible = _fltLightsShown > 0.3
	if GameSettings.fltHourShown != _fltHourShown:
		_fltHourShown = GameSettings.fltHourShown
		for nodHand: Node3D in _arrHands:
			var fltTurns := fposmod(_fltHourShown, 12.0) / 12.0 if String(nodHand.name).begins_with("HourHand") else fposmod(_fltHourShown, 1.0)
			nodHand.basis = (nodHand.get_meta("rest") as Basis) * Basis(Vector3.BACK, -fltTurns * TAU)


# ---------------------------------------------------------------- materials

static func _paint(colPaint: Color) -> StandardMaterial3D:
	if not _dicPaints.has(colPaint):
		var matNew := StandardMaterial3D.new()
		matNew.albedo_color = colPaint
		matNew.roughness = 0.9
		_dicPaints[colPaint] = matNew
	return _dicPaints[colPaint]


static func _plinth_material() -> StandardMaterial3D:
	if _matPlinth == null:
		_matPlinth = StandardMaterial3D.new()
		_matPlinth.albedo_color = COL_PLINTH
		_matPlinth.roughness = 0.95
	return _matPlinth


static func _glow_material() -> ShaderMaterial:
	if _matGlow == null:
		_matGlow = ShaderMaterial.new()
		_matGlow.shader = preload("res://shaders/window_glow.gdshader")
	return _matGlow


## Snow for a building fltAbove metres over the local snow line: null (none), patches or full.
static func _snow_material(fltAbove: float) -> ShaderMaterial:
	if _arrSnow.is_empty():
		for fltAmount: float in [0.35, 0.65, 1.0]:
			var matNew := ShaderMaterial.new()
			matNew.shader = preload("res://shaders/roof_snow.gdshader")
			matNew.set_shader_parameter("snow_amount", fltAmount)
			_arrSnow.append(matNew)
	var intStep := roundi(clampf(fltAbove / FLT_SNOW_BLEND * 0.5 + 0.5, 0.0, 1.0) * 3.0)
	return _arrSnow[intStep - 1] if intStep > 0 else null
