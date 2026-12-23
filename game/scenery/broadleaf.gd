class_name Broadleaf
extends Node3D
## Broadleaf trees along the edges of the woods near the camera, the same trees all year: bare
## in winter, in blossom or new leaf in spring, green in summer, gold and rust in autumn. The
## conifers (NoiseTerrain's trees) stay evergreen behind them.
##
## They stand where SnowMountainSettings.tree_moisture() falls just short of growing conifers,
## so they fringe each clump and keep off the line, the buildings and the fields as the
## conifers do. Which spots have one comes from the seed.
##
## Drop it in: a Node3D in the main scene with this script, after the Railway; point
## `nodTerrain` and `nodRailway` at the scene's own nodes. It works out a square of trees at a
## time on a worker thread. Without a terrain (the title screen) call scatter() on a thread and
## show_square() with what it gives.

const FLT_SQUARE := 128.0 # m
const FLT_SPACING := 11.0 # m between spots a tree could stand on.
const FLT_REACH := 850.0 # m from the camera; the shader shrinks them away before this.
## tree_moisture() over which they stand (conifers start at 0.46), and the share of spots used.
const FLT_FRINGE := 0.37
const FLT_CONIFERS := 0.46
const FLT_SHARE := 0.55
const FLT_MAX_SLOPE := 0.45 # Rise over run.
const VC2_HEIGHT := Vector2(6.0, 11.0) # m
const FLT_LOOK_EVERY := 0.4 # s
const COL_BARE := Color(0.36, 0.29, 0.23)
## Each season's crowns, one picked for each tree. Light and dark ones in every set.
const DIC_COLOURS: Dictionary = {
	Seasons.Season.WINTER: [COL_BARE],
	Seasons.Season.SPRING: [Color(1.0, 0.84, 0.89), Color(1.0, 0.97, 0.94), Color(0.96, 0.7, 0.79), Color(0.62, 0.74, 0.32), Color(0.5, 0.65, 0.27)],
	Seasons.Season.SUMMER: [Color(0.33, 0.48, 0.17), Color(0.43, 0.56, 0.22), Color(0.25, 0.39, 0.14)],
	Seasons.Season.AUTUMN: [Color(0.97, 0.8, 0.3), Color(0.9, 0.56, 0.17), Color(0.56, 0.24, 0.11), Color(0.94, 0.7, 0.2)],
}

@export var nodTerrain: NoiseTerrain
@export var nodRailway: Railway

var vc2Origin := Vector2.ZERO # World x, z at the scene's origin.

var _dicShown := {} # Vector2i square -> MultiMeshInstance3D, or null where nothing grows.
var _intTask := -1
var _vc2iTask := Vector2i.ZERO
var _arrResult: Array[Dictionary] = []
var _fltWait := 0.0
var _bolAllSeen := false
var _matTree: ShaderMaterial

static var _dicMeshes := {} # bare (bool) -> ArrayMesh


func _exit_tree() -> void:
	if _intTask >= 0:
		WorkerThreadPool.wait_for_task_completion(_intTask)
		_intTask = -1


func _process(fltDelta: float) -> void:
	if nodTerrain == null or nodRailway == null or not nodRailway.bolReady:
		return
	if vc2Origin != nodTerrain.get_origin():
		vc2Origin = nodTerrain.get_origin()
		for vc2iSquare: Vector2i in _dicShown:
			_place(vc2iSquare)
	if _intTask >= 0:
		if not WorkerThreadPool.is_task_completed(_intTask):
			return
		WorkerThreadPool.wait_for_task_completion(_intTask)
		_intTask = -1
		show_square(_vc2iTask, _arrResult)
	_fltWait -= fltDelta
	if _fltWait > 0.0:
		return
	var camNow := get_viewport().get_camera_3d()
	if camNow == null:
		return
	_look_round(Vector2(camNow.global_position.x, camNow.global_position.z) + vc2Origin)


## True while squares in reach are still to be worked out.
func is_building() -> bool:
	return not _bolAllSeen


func get_tree_count() -> int:
	var intCount := 0
	for vc2iSquare: Vector2i in _dicShown:
		var mmiSquare := _dicShown[vc2iSquare] as MultiMeshInstance3D
		if mmiSquare != null:
			intCount += mmiSquare.multimesh.instance_count
	return intCount


## Takes down squares left behind and starts on the nearest one missing.
func _look_round(vc2Eye: Vector2) -> void:
	for vc2iOld: Vector2i in _dicShown.keys():
		if _middle(vc2iOld).distance_to(vc2Eye) > FLT_REACH + FLT_SQUARE * 1.5:
			if _dicShown[vc2iOld] != null:
				(_dicShown[vc2iOld] as Node).queue_free()
			_dicShown.erase(vc2iOld)
	var vc2iHere := Vector2i((vc2Eye / FLT_SQUARE).floor())
	var intReach := ceili(FLT_REACH / FLT_SQUARE)
	var fltBest := INF
	for intZ: int in range(-intReach, intReach + 1):
		for intX: int in range(-intReach, intReach + 1):
			var vc2iTry := vc2iHere + Vector2i(intX, intZ)
			var fltAway := _middle(vc2iTry).distance_to(vc2Eye)
			if fltAway < fltBest and fltAway < FLT_REACH + FLT_SQUARE * 0.7 and not _dicShown.has(vc2iTry):
				fltBest = fltAway
				_vc2iTask = vc2iTry
	_bolAllSeen = fltBest == INF
	if _bolAllSeen:
		_fltWait = FLT_LOOK_EVERY
		return
	var resShared := nodTerrain.settings as SnowMountainSettings
	var rctSquare := Rect2(Vector2(_vc2iTask) * FLT_SQUARE, Vector2.ONE * FLT_SQUARE)
	_intTask = WorkerThreadPool.add_task(func() -> void: _arrResult = scatter(resShared.thread_copy() as SnowMountainSettings, rctSquare), false, "SnowTrain broadleaf trees")


static func _middle(vc2iSquare: Vector2i) -> Vector2:
	return (Vector2(vc2iSquare) + Vector2(0.5, 0.5)) * FLT_SQUARE


## The trees whose spot is in a piece of the world: {"at": world position, "size": m, "turn":
## radians, "pick": 0 to 1 for the colour}. Any thread, with a world of its own (thread_copy()).
static func scatter(resWorld: SnowMountainSettings, rctWorld: Rect2) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	var rngSpot := RandomNumberGenerator.new()
	var vc2iFrom := Vector2i((rctWorld.position / FLT_SPACING).ceil())
	var vc2iTo := Vector2i((rctWorld.end / FLT_SPACING).ceil())
	for intZ: int in range(vc2iFrom.y, vc2iTo.y):
		for intX: int in range(vc2iFrom.x, vc2iTo.x):
			rngSpot.seed = hash(Vector3i(intX, intZ, resWorld.seed))
			if rngSpot.randf() > FLT_SHARE:
				continue
			var fltX := (float(intX) + rngSpot.randf_range(-0.4, 0.4)) * FLT_SPACING
			var fltZ := (float(intZ) + rngSpot.randf_range(-0.4, 0.4)) * FLT_SPACING
			var fltMoist := resWorld.tree_moisture(fltX, fltZ)
			if fltMoist < FLT_FRINGE or fltMoist >= FLT_CONIFERS:
				continue
			if resWorld.pond_amount(fltX, fltZ, resWorld.valley_side(fltX, fltZ)) > 0.0:
				continue
			var fltH := resWorld.height(fltX, fltZ)
			if fltH > resWorld.tree_line - 60.0:
				continue
			var vc2Rise := Vector2(resWorld.height(fltX + 5.0, fltZ) - fltH, resWorld.height(fltX, fltZ + 5.0) - fltH) / 5.0
			if vc2Rise.length() > FLT_MAX_SLOPE:
				continue
			arrOut.append({"at": Vector3(fltX, fltH - 0.25, fltZ), "size": rngSpot.randf_range(VC2_HEIGHT.x, VC2_HEIGHT.y),
					"turn": rngSpot.randf() * TAU, "pick": rngSpot.randf()})
	return arrOut


## Puts up a square's trees (from scatter()), in place of what it had.
func show_square(vc2iSquare: Vector2i, arrTrees: Array[Dictionary]) -> void:
	if _dicShown.get(vc2iSquare) != null:
		(_dicShown[vc2iSquare] as Node).queue_free()
	_dicShown[vc2iSquare] = null
	if arrTrees.is_empty():
		return
	var arrColours: Array = DIC_COLOURS[GameSettings.enmSeason]
	var vc2Corner := Vector2(vc2iSquare) * FLT_SQUARE
	var mmNew := MultiMesh.new()
	mmNew.transform_format = MultiMesh.TRANSFORM_3D
	mmNew.use_colors = true
	mmNew.mesh = tree_mesh(GameSettings.enmSeason == Seasons.Season.WINTER)
	mmNew.instance_count = arrTrees.size()
	for intI: int in arrTrees.size():
		var dicTree := arrTrees[intI]
		var vc3At: Vector3 = dicTree.at
		var fltPick: float = dicTree.pick
		mmNew.set_instance_transform(intI, Transform3D(Basis(Vector3.UP, float(dicTree.turn)).scaled(Vector3.ONE * float(dicTree.size)),
				vc3At - Vector3(vc2Corner.x, 0.0, vc2Corner.y)))
		var colCrown: Color = arrColours[mini(floori(fltPick * arrColours.size()), arrColours.size() - 1)]
		mmNew.set_instance_color(intI, colCrown.srgb_to_linear())
	var mmiNew := MultiMeshInstance3D.new()
	mmiNew.name = "Trees%d_%d" % [vc2iSquare.x, vc2iSquare.y]
	mmiNew.multimesh = mmNew
	if _matTree == null:
		_matTree = ShaderMaterial.new()
		_matTree.shader = preload("res://shaders/broadleaf.gdshader")
		_matTree.set_shader_parameter("fade_start", FLT_REACH * 0.8)
		_matTree.set_shader_parameter("fade_end", FLT_REACH)
	mmiNew.material_override = _matTree
	add_child(mmiNew)
	_dicShown[vc2iSquare] = mmiNew
	_place(vc2iSquare)


## Takes every tree down (the title screen, before another view).
func clear() -> void:
	for vc2iSquare: Vector2i in _dicShown:
		if _dicShown[vc2iSquare] != null:
			(_dicShown[vc2iSquare] as Node).queue_free()
	_dicShown.clear()


func _place(vc2iSquare: Vector2i) -> void:
	var mmiSquare := _dicShown[vc2iSquare] as MultiMeshInstance3D
	if mmiSquare != null:
		var vc2Corner := Vector2(vc2iSquare) * FLT_SQUARE - vc2Origin
		mmiSquare.position = Vector3(vc2Corner.x, 0.0, vc2Corner.y)


# ---------------------------------------------------------------- the model

## A tree 1 unit tall, base at the origin: a trunk with bare branches, or with a crown of three
## faceted clumps. Vertex colour: brightness in r, 1 in alpha on the crown (0 on the trunk).
static func tree_mesh(bolBare: bool) -> ArrayMesh:
	if _dicMeshes.has(bolBare):
		return _dicMeshes[bolBare]
	var stTool := SurfaceTool.new()
	stTool.begin(Mesh.PRIMITIVE_TRIANGLES)
	stTool.set_smooth_group(-1) # Flat facets, like the conifers.
	var rngShape := RandomNumberGenerator.new()
	rngShape.seed = 5
	_limb(stTool, Vector3.ZERO, Vector3(0.0, 0.62 if bolBare else 0.45, 0.0), 0.035, 0.018)
	if bolBare:
		for intI: int in 9:
			var fltTurn := float(intI) * 2.4
			var vc3From := Vector3(0.0, lerpf(0.28, 0.6, float(intI) / 8.0), 0.0)
			var vc3Out := Vector3(cos(fltTurn), rngShape.randf_range(0.9, 1.5), sin(fltTurn)).normalized()
			var vc3End := vc3From + vc3Out * rngShape.randf_range(0.3, 0.4)
			_limb(stTool, vc3From, vc3End, 0.014, 0.004)
			for fltSide: float in [-1.0, 1.0]:
				var vc3Twig := (vc3Out + Vector3(-sin(fltTurn), 0.3, cos(fltTurn)) * 0.7 * fltSide).normalized()
				_limb(stTool, vc3From.lerp(vc3End, 0.5), vc3From.lerp(vc3End, 0.5) + vc3Twig * 0.17, 0.007, 0.002)
	else:
		_clump(stTool, rngShape, Vector3(0.02, 0.68, 0.0), Vector3(0.27, 0.32, 0.27))
		_clump(stTool, rngShape, Vector3(-0.15, 0.52, 0.1), Vector3(0.2, 0.18, 0.2))
		_clump(stTool, rngShape, Vector3(0.14, 0.5, -0.12), Vector3(0.21, 0.19, 0.2))
	stTool.generate_normals()
	_dicMeshes[bolBare] = stTool.commit()
	return _dicMeshes[bolBare]


## A four-sided tapering stick.
static func _limb(stTool: SurfaceTool, vc3A: Vector3, vc3B: Vector3, fltR0: float, fltR1: float) -> void:
	var vc3Along := (vc3B - vc3A).normalized()
	var vc3U := vc3Along.cross(Vector3.RIGHT if absf(vc3Along.x) < 0.8 else Vector3.BACK).normalized()
	var vc3V := vc3Along.cross(vc3U)
	stTool.set_color(Color(1.0, 1.0, 1.0, 0.0))
	for intI: int in 4:
		var fltA0 := TAU * float(intI) / 4.0
		var fltA1 := TAU * float(intI + 1) / 4.0
		var vc3D0 := vc3U * cos(fltA0) + vc3V * sin(fltA0)
		var vc3D1 := vc3U * cos(fltA1) + vc3V * sin(fltA1)
		_face(stTool, vc3A + vc3D0 * fltR0, vc3A + vc3D1 * fltR0, vc3B + vc3D1 * fltR1, vc3D0 + vc3D1)
		_face(stTool, vc3A + vc3D0 * fltR0, vc3B + vc3D1 * fltR1, vc3B + vc3D0 * fltR1, vc3D0 + vc3D1)


## A lumpy faceted ball, darker underneath.
static func _clump(stTool: SurfaceTool, rngShape: RandomNumberGenerator, vc3Mid: Vector3, vc3Size: Vector3) -> void:
	const INT_ROUND := 7
	const INT_UP := 5
	var arrPoints: Array[PackedVector3Array] = []
	for intJ: int in INT_UP + 1:
		var fltUp := PI * float(intJ) / float(INT_UP)
		var arrRing := PackedVector3Array()
		var bolPole := intJ == 0 or intJ == INT_UP
		for intI: int in INT_ROUND:
			var fltRound := TAU * (float(intI) + 0.5 * float(intJ % 2)) / float(INT_ROUND)
			var fltLump := 1.0 if bolPole else rngShape.randf_range(0.86, 1.12)
			arrRing.append(vc3Mid + Vector3(sin(fltUp) * cos(fltRound), -cos(fltUp), sin(fltUp) * sin(fltRound)) * vc3Size * fltLump)
		arrPoints.append(arrRing)
	for intJ: int in INT_UP:
		for intI: int in INT_ROUND:
			var vc3A := arrPoints[intJ][intI]
			var vc3B := arrPoints[intJ][(intI + 1) % INT_ROUND]
			var vc3C := arrPoints[intJ + 1][(intI + 1) % INT_ROUND]
			var vc3D := arrPoints[intJ + 1][intI]
			var fltShade := lerpf(0.68, 1.0, float(intJ) / float(INT_UP - 1)) * rngShape.randf_range(0.94, 1.0)
			stTool.set_color(Color(fltShade, fltShade, fltShade, 1.0))
			var vc3Out := (vc3A + vc3C) * 0.5 - vc3Mid
			if intJ > 0:
				_face(stTool, vc3A, vc3B, vc3C, vc3Out)
			if intJ < INT_UP - 1:
				_face(stTool, vc3A, vc3C, vc3D, vc3Out)


## One triangle, wound to face vc3Out (Godot: clockwise seen from the front).
static func _face(stTool: SurfaceTool, vc3A: Vector3, vc3B: Vector3, vc3C: Vector3, vc3Out: Vector3) -> void:
	var bolFlip := (vc3B - vc3A).cross(vc3C - vc3A).dot(vc3Out) > 0.0
	for vc3P: Vector3 in ([vc3A, vc3C, vc3B] if bolFlip else [vc3A, vc3B, vc3C]):
		stTool.add_vertex(vc3P)
