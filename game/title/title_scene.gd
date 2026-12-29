class_name TitleScene
extends Node3D
## The title screen for a new journey (TitleStart: with one saved the title is over the real ride
## instead): the little train standing at the first station, a wisp of steam from its chimney, the
## camera slowly circling it, and the title menu or the New journey card (NewJourneyMenu) on the left.
## The view is the real place for the chosen seed and type of mountains: the same world
## settings and route planner as the ride (GameSettings, RailRoute), so the line, the
## ground round the train and the mountains behind change as you change the choices
## (rebuilt on a worker thread a moment after you stop changing them). The time of day
## eases the sun and sky across; another season builds the scene again. All aboard saves the
## choices and loads the main scene. After a completed journey the upgrades come first (CareerPages).
## The seed's tune plays (RideMusic, a little hushed behind the menu; a new seed, a new
## tune) and carries on into the ride without starting again.
##
## Drop it in: this script on the title scene's root (game/title.tscn). The Sun,
## WorldEnvironment, NoiseTerrainSky and camera are the scene's own nodes, set in the editor;
## this script only sets the sun's angle and colour and the sky colours for the time of day
## (GameSettings.apply_time) and moves the camera. Put the train cars (TrainCar scenes, loco
## first) under the node `nodCars` points at.
##
## The ground here is one mesh in rings round the train, fine near it and coarse far off,
## drawn with the game's snow shader; trees are scattered within `fltTreeRadius`.

const INT_PEOPLE := 5 # In each carriage, seen through the windows at night.
## Buildings are put up within this distance of the train (m).
const FLT_BUILDINGS := 2500.0

## Open on the New journey card (TitleStart.new_journey(); cleared when used).
static var bolPickNew := false
## The title this came from was over the free ride (Back goes there again).
static var bolCameFree := false

@export var nodSun: DirectionalLight3D
@export var nodEnvironment: WorldEnvironment
@export var camTitle: Camera3D
## Holds the TrainCar scenes, loco first.
@export var nodCars: Node3D
## The music (RideMusic). A tune carried back from the ride takes its place.
@export var nodMusic: RideMusic
## How hushed the music is behind the title menu (0 to 1).
@export_range(0.0, 1.0) var fltMenuHush: float = 0.3
## The world settings the ride uses (copied, then set up for the choices).
@export var resMountains: SnowMountainSettings = preload("res://game/mountains.tres")
@export var shdGround: Shader = preload("res://shaders/snow_terrain.gdshader")
@export var mshTree: Mesh
@export var matBallast: Material
@export var matSleeper: Material
@export var matRail: Material

@export_group("View")
## Where the front of the loco stands, metres along the line from the buffer stop; below 0
## (the default): at the first station's stop board.
@export var fltTrainAt: float = -1.0
## Camera distance from the middle of the train, height above the rails (m), and seconds
## for one slow circle.
@export var fltOrbitDistance: float = 28.0
@export var fltOrbitHeight: float = 10.0
@export var fltOrbitTime: float = 150.0
## How hard the loco is working while it stands (0 to 1): just a wisp.
@export_range(0.0, 1.0) var fltSmokeWork: float = 0.08

@export_group("Ground")
## Ground drawn out to this far (m), in this many rings and spokes.
@export var fltViewRadius: float = 24000.0
@export var intRings: int = 112
@export var intSpokes: int = 192
## Spacing of the rings next to the train (m).
@export var fltInnerSpacing: float = 2.0
## Trees are scattered within this distance (m), at most one per this many metres.
@export var fltTreeRadius: float = 1100.0
@export var fltTreeSpacing: float = 13.0
## Tree height range (m).
@export var vc2TreeHeight: Vector2 = Vector2(9.0, 17.0)

var _nodTitle: TitleMenu
var _nodNew: NewJourneyMenu
var _nodLayer: CanvasLayer
var _mshGround: MeshInstance3D
var _mshTrack: MeshInstance3D
var _arrTreeNodes: Array[MultiMeshInstance3D] = [] # One for each Undergrowth.Kind.
var _matGround: ShaderMaterial
var _arrCars: Array[TrainCar] = []
var _nodLights: TrainLights
var _nodStation: Station
var _nodBuildings: Buildings
var _fltFront := 60.0 # Where the front of the loco stands in the built view.

var _resWorld: SnowMountainSettings # The built world's settings (read for camera clearance).
var _objRoute: RailRoute
var _vc2Centre := Vector2.ZERO # World x, z at the scene origin.
var _fltTime := 0.0
var _vc3Focus := Vector3.ZERO # Middle of the train (scene).
var _vc3Along := Vector3.FORWARD

var _nodBroadleaf: Broadleaf

var _intBuiltSeed := -1
var _intBuiltType := -1
var _fltWait := 0.0 # Seconds left before a rebuild (so spinning the seed doesn't rebuild each step).
var _intTask := -1 # WorkerThreadPool task id, -1 = none.
var _dicResult := {} # Filled by the worker.
var _intTimeShown := -1
var _dicTimeShown := {}
var _twnTime: Tween
var _bolLeaving := false


## The season is the one a new journey would set off in.
func _enter_tree() -> void:
	GameSettings.setup()
	if SaveGame.bolEnabled: # (The tools set the season themselves.)
		GameSettings.enmSeason = GameSettings.next_season()
	Seasons.watch_models(get_tree())


func _ready() -> void:
	Career.setup()
	mshTree = SnowyTree.for_season(GameSettings.enmSeason)
	if matBallast is StandardMaterial3D:
		(matBallast as StandardMaterial3D).albedo_color = Seasons.look(GameSettings.enmSeason).ballast
	nodMusic = RideMusic.take_carried(nodMusic)
	if nodMusic != null:
		nodMusic.carry_on()
		nodMusic.fltSpeed = 0.0
		nodMusic.fltOpenness = 0.3
		nodMusic.play_seed(GameSettings.intWorldSeed)
	_make_train()
	nodCars.visible = false
	_matGround = _make_ground_material()
	_mshGround = MeshInstance3D.new()
	_mshGround.name = "Ground"
	_mshGround.material_override = _matGround
	add_child(_mshGround)
	_mshTrack = MeshInstance3D.new()
	_mshTrack.name = "Track"
	add_child(_mshTrack)
	for strKind: String in Undergrowth.Kind.keys():
		var mmiKind := MultiMeshInstance3D.new()
		mmiKind.name = "Trees" + strKind.capitalize()
		add_child(mmiKind)
		_arrTreeNodes.append(mmiKind)
	_nodBroadleaf = Broadleaf.new()
	_nodBroadleaf.name = "Broadleaf"
	add_child(_nodBroadleaf)
	add_child(Weather.new())
	_nodBuildings = Buildings.new()
	_nodBuildings.name = "Buildings"
	add_child(_nodBuildings)
	_make_menus()
	_apply_time_of_day(true)
	_start_build()


func _make_menus() -> void:
	_nodLayer = CanvasLayer.new()
	add_child(_nodLayer)
	_nodTitle = TitleMenu.new()
	_nodTitle.name = "TitleMenu"
	_nodLayer.add_child(_nodTitle)
	_nodTitle.drive_pressed.connect(_on_drive)
	_nodTitle.continue_pressed.connect(func() -> void:
		GameSettings.bolContinue = true
		_on_drive())
	_nodTitle.other_pressed.connect(func() -> void:
		GameSettings.bolFreeRide = not GameSettings.bolFreeRide
		if TitleStart.is_choosing():
			_open_upgrades()
			return
		GameSettings.bolContinue = true
		_on_drive())
	_nodTitle.upgrades_pressed.connect(_open_upgrades)
	_nodTitle.new_pressed.connect(func() -> void: _show_new(true))
	_nodNew = NewJourneyMenu.new()
	_nodNew.name = "NewJourney"
	_nodNew.theme = Ui.theme()
	_nodNew.visible = bolPickNew
	_nodLayer.add_child(_nodNew)
	_nodNew.set_off.connect(func() -> void:
		if TitleStart.is_choosing():
			_open_upgrades()
		else:
			_on_drive())
	_nodNew.closed.connect(_leave_new)
	_nodNew.ride_changed.connect(func() -> void:
		_make_train()
		if _objRoute != null:
			_place_train())
	_nodNew.season_changed.connect(func() -> void:
		bolPickNew = true
		if nodMusic != null:
			nodMusic.carry()
		get_tree().reload_current_scene())
	_nodTitle.visible = not bolPickNew
	if not bolPickNew and TitleStart.is_choosing():
		_open_upgrades()
	bolPickNew = false


func _show_new(bolShow: bool) -> void:
	_nodTitle.visible = not bolShow
	_nodNew.visible = bolShow
	if not bolShow:
		_nodTitle.refresh()
		_nodTitle._btnMain.grab_focus()


## Back from the New journey card: to the title over the saved ride, or with none the menu here,
## which then shows what was picked.
func _leave_new() -> void:
	var bolPicked := GameSettings.bolFreeRide
	GameSettings.bolFreeRide = bolCameFree
	if not TitleStart.has_save() and not TitleStart.has_save(not bolCameFree):
		GameSettings.bolFreeRide = bolPicked
		_show_new(false)
		return
	if nodMusic != null:
		nodMusic.carry()
	TitleStart.go(get_tree())


## The train standing at the start: the career's, or the whole one for a free ride.
func _make_train() -> void:
	TrainMaker.make_cars(nodCars, Career.stage(Career.intJourney if Career.is_on() else Career.INT_FREE_STAGE))
	_arrCars.clear()
	for nodChild: Node in nodCars.get_children():
		if nodChild is TrainCar:
			_arrCars.append(nodChild as TrainCar)
	for objCar: TrainCar in _arrCars.slice(1):
		if not objCar.bolCargo:
			objCar.show_people(INT_PEOPLE)
	if _nodLights != null:
		_nodLights.free()
	_nodLights = TrainLights.make(nodCars, _arrCars, null)
	var nodSmoke := nodCars.find_child("Smoke", true, false) as EngineSmoke
	if nodSmoke != null:
		nodSmoke.fltWorkWithoutTrain = fltSmokeWork


## The upgrades of a completed journey (the game was closed there), in place of the menu.
func _open_upgrades() -> void:
	_nodTitle.visible = false
	_nodNew.visible = false
	var nodPages := CareerPages.new()
	nodPages.bolCanLeave = true
	_nodLayer.add_child(nodPages)
	nodPages.closed.connect(func() -> void:
		nodPages.queue_free()
		_show_new(false))
	nodPages.set_off.connect(func() -> void:
		nodPages.queue_free()
		_on_drive())


func _exit_tree() -> void:
	if _intTask >= 0:
		WorkerThreadPool.wait_for_task_completion(_intTask)
		_intTask = -1


func _process(fltDelta: float) -> void:
	_fltTime += fltDelta
	if nodMusic != null:
		nodMusic.fltHush = 0.0 if _bolLeaving else fltMenuHush
	if _intTimeShown != GameSettings.intTimeOfDay:
		_apply_time_of_day(false)
	if nodSun != null:
		_matGround.set_shader_parameter("sun_direction", nodSun.global_transform.basis.z)
	if GameSettings.intWorldSeed != _intBuiltSeed or GameSettings.intMountainType != _intBuiltType:
		_fltWait -= fltDelta
		if _fltWait <= 0.0 and _intTask < 0:
			_start_build()
	else:
		_fltWait = 0.4
	if _intTask >= 0 and WorkerThreadPool.is_task_completed(_intTask):
		WorkerThreadPool.wait_for_task_completion(_intTask)
		_intTask = -1
		_show_build(_dicResult)
	_place_camera()


# ------------------------------------------------------------------ building the view

func _start_build() -> void:
	if _bolLeaving:
		return
	_intBuiltSeed = GameSettings.intWorldSeed
	_intBuiltType = GameSettings.intMountainType
	_fltWait = 0.4
	if nodMusic != null:
		nodMusic.play_seed(_intBuiltSeed) # A new seed, its own tune.
	var resNew := resMountains.duplicate(true) as SnowMountainSettings
	GameSettings.configure_world(resNew, _intBuiltSeed, _intBuiltType)
	var enmShape := GameSettings.line_shape(_intBuiltSeed)
	resNew.bolLake = enmShape == RailLine.Shape.LAKE_LOOP
	await resNew.prepare()
	var dicJob := {"settings": resNew, "seed": _intBuiltSeed, "shape": enmShape, "valley_cost": GameSettings.planner_valley_cost(_intBuiltType)}
	_dicResult = {}
	_intTask = WorkerThreadPool.add_task(_build_job.bind(dicJob), false, "SnowTrain title view")


## Runs on a worker thread: plans the start of the line and works out the ground mesh and
## the trees. Touches nothing in the scene.
func _build_job(dicJob: Dictionary) -> void:
	var intStart := Time.get_ticks_msec()
	var resWorld: SnowMountainSettings = dicJob.settings
	var objRoute := Railway.make_line(resWorld, dicJob.shape, dicJob.seed, Vector2.ZERO, 0.035, 280.0, dicJob.valley_cost).objRoute
	var fltFront := fltTrainAt if fltTrainAt >= 0.0 else objRoute.get_station(0).stop_at(1)
	while objRoute.get_length() < fltFront + 450.0 and not objRoute.is_finished():
		objRoute.plan_step()
	var vc3Mid := objRoute.sample_point(fltFront - 20.0)
	var vc2Centre := Vector2(vc3Mid.x, vc3Mid.z)

	# Ground: rings round the centre, spaced fltInnerSpacing apart near it and growing
	# outwards to fltViewRadius.
	var fltK := _ring_growth()
	var fltA := fltInnerSpacing / fltK
	var intVerts := (intRings + 1) * intSpokes
	var arrPos := PackedVector3Array()
	arrPos.resize(intVerts)
	var arrCol := PackedColorArray()
	arrCol.resize(intVerts)
	for intR: int in intRings + 1:
		var fltRadius := fltA * (exp(fltK * float(intR)) - 1.0)
		for intS: int in intSpokes:
			var fltAng := TAU * float(intS) / float(intSpokes)
			var fltX := cos(fltAng) * fltRadius
			var fltZ := sin(fltAng) * fltRadius
			var fltWx := vc2Centre.x + fltX
			var fltWz := vc2Centre.y + fltZ
			arrPos[intR * intSpokes + intS] = Vector3(fltX, resWorld.height(fltWx, fltWz), fltZ)
	var arrNormal := PackedVector3Array()
	arrNormal.resize(intVerts)
	for intR: int in intRings + 1:
		for intS: int in intSpokes:
			var intI := intR * intSpokes + intS
			var vc3Out := arrPos[mini(intR + 1, intRings) * intSpokes + intS] - arrPos[maxi(intR - 1, 0) * intSpokes + intS]
			var vc3Round := arrPos[intR * intSpokes + (intS + 1) % intSpokes] - arrPos[intR * intSpokes + (intS + intSpokes - 1) % intSpokes]
			var vc3N := vc3Round.cross(vc3Out).normalized() if intR > 0 else Vector3.UP
			if vc3N.y < 0.0:
				vc3N = -vc3N
			arrNormal[intI] = vc3N
			var fltWx := vc2Centre.x + arrPos[intI].x
			var fltWz := vc2Centre.y + arrPos[intI].z
			var fltMoist := resWorld.moisture(fltWx, fltWz)
			arrCol[intI] = Color(fltMoist, NoiseTerrain.forest_cover(resWorld, fltMoist, arrPos[intI].y, vc3N.y), resWorld.ground_extra(fltWx, fltWz), 1.0)
	var arrIndex := PackedInt32Array()
	for intR: int in intRings:
		for intS: int in intSpokes:
			var intS1 := (intS + 1) % intSpokes
			var intA := intR * intSpokes + intS
			var intB := intR * intSpokes + intS1
			var intC := (intR + 1) * intSpokes + intS
			var intD := (intR + 1) * intSpokes + intS1
			arrIndex.append_array([intA, intC, intB, intB, intC, intD])

	# Trees: the same clumps as the ride (tree_moisture, forest_cover), kept off the line.
	var arrTrees: Array[Array] = [] # A list of Transform3D for each Undergrowth.Kind.
	for intKind: int in Undergrowth.Kind.size():
		arrTrees.append([])
	var rngTrees := RandomNumberGenerator.new()
	rngTrees.seed = hash(dicJob.seed)
	var intHalf := int(fltTreeRadius / fltTreeSpacing)
	var fltTreeScale := 1.0
	if mshTree != null:
		fltTreeScale = 1.0 / maxf(mshTree.get_aabb().size.y, 0.1)
	for intJ: int in range(-intHalf, intHalf + 1):
		for intI: int in range(-intHalf, intHalf + 1):
			var vc2Off := Vector2(float(intI) + rngTrees.randf() - 0.5, float(intJ) + rngTrees.randf() - 0.5) * fltTreeSpacing
			var fltRoll := rngTrees.randf()
			var fltSize := rngTrees.randf()
			var fltTurn := rngTrees.randf() * TAU
			if vc2Off.length() > fltTreeRadius or vc2Off.length() < fltOrbitDistance + 16.0: # Clear round the camera's circle.
				continue
			var fltWx := vc2Centre.x + vc2Off.x
			var fltWz := vc2Centre.y + vc2Off.y
			var fltMoist := resWorld.tree_moisture(fltWx, fltWz)
			if fltMoist <= 0.46:
				continue
			var fltH := resWorld.height(fltWx, fltWz)
			var fltSx := resWorld.height(fltWx + 15.0, fltWz) - fltH
			var fltSz := resWorld.height(fltWx, fltWz + 15.0) - fltH
			var fltCover := NoiseTerrain.forest_cover(resWorld, fltMoist, fltH, 15.0 / sqrt(fltSx * fltSx + fltSz * fltSz + 225.0))
			if fltCover <= 0.02 or fltRoll > pow(fltCover, 0.6):
				continue
			var enmKind := Undergrowth.pick(fposmod(fltTurn * 977.0, 1.0)) # (A roll of its own, so the other trees stay put.)
			var fltScale := lerpf(vc2TreeHeight.x, vc2TreeHeight.y, fltSize) * fltTreeScale
			if enmKind != Undergrowth.Kind.TALL:
				fltScale = Undergrowth.height_of(enmKind) * lerpf(0.7, 1.3, fltSize)
			arrTrees[enmKind].append(Transform3D(Basis(Vector3.UP, fltTurn).scaled(Vector3.ONE * fltScale), Vector3(vc2Off.x, fltH - 0.3, vc2Off.y)))

	# The broadleaf trees round the edges of the clumps, square by square.
	var dicSquares := {}
	var vc2iMid := Vector2i((vc2Centre / Broadleaf.FLT_SQUARE).floor())
	var intReach := ceili(Broadleaf.FLT_REACH / Broadleaf.FLT_SQUARE)
	for intJ: int in range(-intReach, intReach + 1):
		for intI: int in range(-intReach, intReach + 1):
			var vc2iSquare := vc2iMid + Vector2i(intI, intJ)
			var arrSquare := Broadleaf.scatter(resWorld, Rect2(Vector2(vc2iSquare) * Broadleaf.FLT_SQUARE, Vector2.ONE * Broadleaf.FLT_SQUARE))
			dicSquares[vc2iSquare] = arrSquare.filter(func(dicTree: Dictionary) -> bool: # Clear round the camera's circle.
				return Vector2(dicTree.at.x, dicTree.at.z).distance_to(vc2Centre) > fltOrbitDistance + 16.0)

	_dicResult = {
		"broadleaf": dicSquares, "settings": resWorld, "route": objRoute, "centre": vc2Centre,
		"positions": arrPos, "normals": arrNormal, "colours": arrCol, "indices": arrIndex, "trees": arrTrees,
		"seconds": float(Time.get_ticks_msec() - intStart) / 1000.0, "front": fltFront,
	}


## Growth per ring so that intRings rings starting fltInnerSpacing apart reach fltViewRadius.
func _ring_growth() -> float:
	var fltLo := 0.0001
	var fltHi := 1.0
	for intI: int in 60:
		var fltK := (fltLo + fltHi) * 0.5
		var fltReach := fltInnerSpacing / fltK * (exp(fltK * float(intRings)) - 1.0)
		if fltReach > fltViewRadius:
			fltHi = fltK
		else:
			fltLo = fltK
	return (fltLo + fltHi) * 0.5


## On the main thread: puts the worker's ground, track, trees and train in the scene.
func _show_build(dicBuilt: Dictionary) -> void:
	if dicBuilt.is_empty():
		return
	_resWorld = dicBuilt.settings
	_objRoute = dicBuilt.route
	_vc2Centre = dicBuilt.centre
	_fltFront = dicBuilt.front
	var arrSurface := []
	arrSurface.resize(Mesh.ARRAY_MAX)
	arrSurface[Mesh.ARRAY_VERTEX] = dicBuilt.positions
	arrSurface[Mesh.ARRAY_NORMAL] = dicBuilt.normals
	arrSurface[Mesh.ARRAY_COLOR] = dicBuilt.colours
	arrSurface[Mesh.ARRAY_INDEX] = dicBuilt.indices
	var mshNew := ArrayMesh.new()
	mshNew.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrSurface)
	_mshGround.mesh = mshNew
	_matGround.set_shader_parameter("world_origin", _vc2Centre)
	_matGround.set_shader_parameter("snow_line", _resWorld.snow_line)
	_resWorld.apply_thaw(_matGround)
	_resWorld.apply_season(_matGround)
	_resWorld.apply_farmland(_matGround)
	_nodBuildings.show_around(_resWorld, _objRoute, _vc2Centre, FLT_BUILDINGS)
	_mshTrack.mesh = TrackMesh.build(_objRoute, -500.0 if _objRoute.bolLoop else 0.0, minf(_objRoute.get_length() - 20.0, _fltFront + 700.0), _vc2Centre,
			matBallast, matSleeper, matRail, not _objRoute.bolLoop)
	if _nodStation != null:
		_nodStation.queue_free()
	_nodStation = Station.new()
	_nodStation.build(_objRoute, _objRoute.get_station(0))
	add_child(_nodStation)
	_nodStation.position = Vector3(_nodStation.vc2At.x - _vc2Centre.x, 0.0, _nodStation.vc2At.y - _vc2Centre.y)
	var arrWho: Array[Dictionary] = [{"coat": 0}, {"coat": 1}, {"coat": 3}, {"coat": 4}]
	var arrWhat: Array[Dictionary] = [{}, {"kind": "parcel"}]
	_nodStation.show_waiting(arrWho, arrWhat)
	_nodStation.build_pieces(INF) # All at once here (it's behind the menu).
	_nodBroadleaf.clear()
	_nodBroadleaf.vc2Origin = _vc2Centre
	var dicSquares: Dictionary = dicBuilt.broadleaf
	for vc2iSquare: Vector2i in dicSquares:
		_nodBroadleaf.show_square(vc2iSquare, dicSquares[vc2iSquare])
	var arrTrees: Array[Array] = dicBuilt.trees
	var intTrees := 0
	for intKind: int in arrTrees.size():
		var mmNew := MultiMesh.new()
		mmNew.transform_format = MultiMesh.TRANSFORM_3D
		mmNew.mesh = mshTree if intKind == Undergrowth.Kind.TALL else Undergrowth.mesh_of(intKind as Undergrowth.Kind, GameSettings.enmSeason)
		mmNew.instance_count = arrTrees[intKind].size()
		for intI: int in arrTrees[intKind].size():
			mmNew.set_instance_transform(intI, arrTrees[intKind][intI] as Transform3D)
		_arrTreeNodes[intKind].multimesh = mmNew
		intTrees += arrTrees[intKind].size()
	_place_train()
	print("[Title] seed %d, %s: view built in %.2f s (%d trees)" % [_intBuiltSeed,
		GameSettings.ARR_MOUNTAIN_NAMES[_intBuiltType].get_slice(":", 0), dicBuilt.seconds, intTrees])


func _place_train() -> void:
	var vc3Shift := Vector3(_vc2Centre.x, -TrackMesh.FLT_RAIL_TOP, _vc2Centre.y)
	var fltFront := _fltFront
	var fltBack := _fltFront
	for objCar: TrainCar in _arrCars:
		var fltMid := fltFront - objCar.fltLength * 0.5
		var vc3A := _objRoute.sample_point(fltMid + objCar.fltBogieSpacing * 0.5)
		var vc3B := _objRoute.sample_point(fltMid - objCar.fltBogieSpacing * 0.5)
		objCar.global_transform = Transform3D(Basis.looking_at(vc3A - vc3B, Vector3.UP), (vc3A + vc3B) * 0.5 - vc3Shift)
		fltFront -= objCar.fltLength + 0.4
		fltBack = fltFront
	_vc3Focus = _objRoute.sample_point((_fltFront + fltBack) * 0.5) - vc3Shift
	_vc3Along = _objRoute.sample_forward((_fltFront + fltBack) * 0.5)
	nodCars.visible = true


# ------------------------------------------------------------------ camera, time of day

## The camera on its slow circle round the train, kept above the ground, looking a little
## to the train's left so it stands in the right half of the screen, clear of the menu.
func _place_camera() -> void:
	if camTitle == null:
		return
	var fltA := TAU * _fltTime / fltOrbitTime + atan2(_vc3Along.x, _vc3Along.z) + 2.2
	TitleCamera.place(camTitle, _vc3Focus, fltA, fltOrbitDistance, fltOrbitHeight + sin(_fltTime * 0.15) * 1.5, func(vc3At: Vector3) -> float:
		return _resWorld.height(vc3At.x + _vc2Centre.x, vc3At.z + _vc2Centre.y) if _resWorld != null else -INF)


func _apply_time_of_day(bolAtOnce: bool) -> void:
	_intTimeShown = GameSettings.intTimeOfDay
	var dicTo := GameSettings.time_values(_intTimeShown)
	var envWorld := nodEnvironment.environment if nodEnvironment != null else null
	if bolAtOnce or _dicTimeShown.is_empty():
		_show_time(dicTo, envWorld)
		return
	var dicFrom := _dicTimeShown.duplicate()
	if _twnTime != null:
		_twnTime.kill()
	_twnTime = create_tween()
	_twnTime.set_trans(Tween.TRANS_SINE).tween_method(func(fltF: float) -> void:
		_show_time(GameSettings.blend_times(dicFrom, dicTo, fltF), envWorld), 0.0, 1.0, 1.5)


func _show_time(dicTime: Dictionary, envWorld: Environment) -> void:
	_dicTimeShown = dicTime
	GameSettings.apply_time(dicTime, nodSun, envWorld)


func _make_ground_material() -> ShaderMaterial:
	var texGrey := NoiseTexture2D.new()
	texGrey.width = 256
	texGrey.height = 256
	texGrey.seamless = true
	texGrey.generate_mipmaps = true
	var nseGrey := FastNoiseLite.new()
	nseGrey.frequency = 0.03
	nseGrey.fractal_octaves = 4
	texGrey.noise = nseGrey
	var texBumps := texGrey.duplicate() as NoiseTexture2D
	texBumps.as_normal_map = true
	texBumps.bump_strength = 6.0
	var matNew := ShaderMaterial.new()
	matNew.shader = shdGround
	matNew.set_shader_parameter("detail_noise", texGrey)
	matNew.set_shader_parameter("detail_normal", texBumps)
	matNew.set_shader_parameter("clouds_enabled", false)
	return matNew


# ------------------------------------------------------------------ setting off

## All aboard: a loading card at once, then the main scene (whose read-out shows the
## mountains being built).
func _on_drive() -> void:
	_bolLeaving = true
	GameSettings.save_settings()
	_nodTitle.hide()
	_nodNew.hide()
	var nodLayer := CanvasLayer.new()
	nodLayer.layer = 10
	add_child(nodLayer)
	var pnlCard := Ui.card(null, 0.9)
	var vbxCard := pnlCard.get_child(0) as VBoxContainer
	vbxCard.add_child(Ui.title("All aboard!", 40))
	vbxCard.add_child(Ui.text("Laying the line and raising the mountains…", 20))
	var ctlFull := Control.new()
	ctlFull.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ctlFull.theme = Ui.theme()
	nodLayer.add_child(ctlFull)
	ctlFull.add_child(pnlCard)
	pnlCard.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	print("[Title] All aboard: loading the main scene")
	# Two frames so the card is drawn before the (blocking) scene load.
	await get_tree().process_frame
	await get_tree().process_frame
	if _intTask >= 0:
		WorkerThreadPool.wait_for_task_completion(_intTask)
		_intTask = -1
	if nodMusic != null:
		nodMusic.carry() # The tune plays on into the ride.
	get_tree().change_scene_to_file(TitleStart.STR_RIDE)
