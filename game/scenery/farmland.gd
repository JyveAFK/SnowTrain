class_name Farmland
extends RefCounted
## Farmland on the valley floors: a patchwork of fields with hedges and lines of trees between
## them, ported from SolarPunk Glider for a world that never ends. More seeds have it than
## don't (FLT_SEED_SHARE), and it only comes where the land suits: the flat valley floor, off
## the ponds, in patches a few km across.
##
## Fields lie on one gently warped grid. It is cut into columns (about FLT_COLUMN wide) and
## each column into rows of its own height, so field edges meet in T-junctions like old
## enclosure fields; some fields are split in two. What a field is comes from a hash of its
## grid indices, so any point can be worked out on its own, on any thread, in any order.
## Whether a field is farmed at all is worked out once, from the ground at its middle and
## corners, and kept, so farmland ends at whole fields.
##
## The ground shader (snow_terrain.gdshader) draws the same fields from the same numbers: keep
## sample() and the shader's farm_field() in step. It learns which fields are farmed from
## SnowMountainSettings.ground_extra() (COLOR.b), and the rest from apply().
##
## Seasons: DIC_PALETTES holds the field colours for each of Seasons.Season. In winter: ploughed
## earth, stubble and pale pasture, which show as furrows and rows through the snow above the
## snow line.
##
## Drop it in: you don't; SnowMountainSettings.prepare() makes one.

## Field kinds (the shader picks its colours from these numbers).
enum Kind { PASTURE, ROOTS, STUBBLE, PLOUGHED, YOUNG_CROP, MOWN, WOOD }
## What stands along an edge between fields.
enum Edge { OPEN, HEDGE, TREES }

## Share of seeds with any farmland.
const FLT_SEED_SHARE := 0.75
const FLT_COLUMN := 170.0 # m, about the width of a field.
const FLT_ROW_MIN := 95.0 # m, the range of field lengths.
const FLT_ROW_MAX := 200.0
const FLT_SPLIT_SHARE := 0.35 # Fields split in two.
const FLT_TREE_EDGES := 0.3 # Edges lined with trees.
const FLT_HEDGE_EDGES := 0.5 # Edges with a hedge.
const FLT_WOOD_SHARE := 0.07 # Fields left as a little wood.
const FLT_TREE_STRIP := 4.0 # m either side of a tree-lined edge where trees grow.
## inside_by() goes no further than this (m); the shader's farm_edge_reach.
const FLT_EDGE_REACH := 8.0
const FLT_WARP := 28.0 # m the grid is bent by.
const VC4_WARP_FREQ := Vector4(0.0011, 0.0023, 0.0013, 0.0019)
## Metres across one patch of farmland, and the noise level it starts at (lower: more).
const FLT_PATCH_SCALE := 5000.0
const FLT_PATCH_START := -0.12
## Furthest up the valley side (SnowMountainSettings.valley_side()) and steepest (rise over
## run, middle to corners) a farmed field may be.
const FLT_MAX_SIDE := 0.14
const FLT_MAX_SLOPE := 0.17
const INT_MASK := 0xFFFFFFFF

## Shader uniform -> colour, for each season.
const DIC_PALETTES: Dictionary = {
	Seasons.Season.WINTER: {
		"farm_pasture_a": Color(0.43, 0.45, 0.28), "farm_pasture_b": Color(0.53, 0.52, 0.34),
		"farm_roots": Color(0.27, 0.36, 0.2), "farm_stubble": Color(0.66, 0.57, 0.36),
		"farm_ploughed": Color(0.35, 0.26, 0.19), "farm_young_crop": Color(0.38, 0.48, 0.24),
		"farm_hedge": Color(0.2, 0.17, 0.13),
	},
	Seasons.Season.SPRING: { # New crops bright, pasture pale and fresh, earth still dark.
		"farm_pasture_a": Color(0.44, 0.56, 0.25), "farm_pasture_b": Color(0.56, 0.65, 0.32),
		"farm_roots": Color(0.93, 0.84, 0.24), "farm_stubble": Color(0.55, 0.45, 0.3),
		"farm_ploughed": Color(0.33, 0.24, 0.17), "farm_young_crop": Color(0.44, 0.6, 0.27),
		"farm_hedge": Color(0.27, 0.36, 0.15),
	},
	Seasons.Season.AUTUMN: { # Straw and fresh plough, hedges turning.
		"farm_pasture_a": Color(0.5, 0.48, 0.24), "farm_pasture_b": Color(0.63, 0.57, 0.31),
		"farm_roots": Color(0.36, 0.38, 0.17), "farm_stubble": Color(0.87, 0.73, 0.4),
		"farm_ploughed": Color(0.36, 0.24, 0.16), "farm_young_crop": Color(0.8, 0.64, 0.29),
		"farm_hedge": Color(0.45, 0.24, 0.1),
	},
	Seasons.Season.SUMMER: {
		"farm_pasture_a": Color(0.33, 0.52, 0.17), "farm_pasture_b": Color(0.45, 0.62, 0.21),
		"farm_roots": Color(0.86, 0.79, 0.2), "farm_stubble": Color(0.74, 0.66, 0.36),
		"farm_ploughed": Color(0.44, 0.33, 0.23), "farm_young_crop": Color(0.5, 0.66, 0.26),
		"farm_hedge": Color(0.15, 0.3, 0.1),
	},
}

var enmSeason := Seasons.Season.WINTER
## False on seeds with no farmland.
var bolEnabled := true

var _resWorld: WeakRef # The SnowMountainSettings (it holds this, so not a strong reference).
var _intSeedMix := 0
var _fltAngle := 0.0
var _fltCos := 1.0
var _fltSin := 0.0
var _vc4Phase := Vector4.ZERO
var _nsePatches := FastNoiseLite.new()
var _dicFarmed := {} # Vector3i(column, row, half) -> bool
var _mtxLock := Mutex.new()
## Only in a thread_view(): the last two fields looked up (at an edge the points swap between two).
var _bolView := false
var _objLast: Field
var _objBefore: Field


## One field of the grid.
class Field:
	var vc3iKey: Vector3i # Column, row, half (1 for the right half of a split field).
	var rctField: Rect2 # On the grid.
	var rctInner: Rect2 # A little smaller: points in it are surely in this field.
	var bolSplit := false # One half of a split field.
	var bolFarmed := false
	## For sample(), worked out when it first needs them.
	var bolDetailed := false
	var enmKind := Kind.WOOD
	var fltShade := 0.0
	var fltEdgeHashes := Vector4.ZERO # Left, right, bottom, top edge.


func _init(resWorld: SnowMountainSettings) -> void:
	_resWorld = weakref(resWorld)
	var rngGrid := RandomNumberGenerator.new()
	rngGrid.seed = resWorld.seed * 4231 + 77
	bolEnabled = rngGrid.randf() < FLT_SEED_SHARE
	_fltAngle = rngGrid.randf() * PI
	_fltCos = cos(_fltAngle)
	_fltSin = sin(_fltAngle)
	_vc4Phase = Vector4(rngGrid.randf(), rngGrid.randf(), rngGrid.randf(), rngGrid.randf()) * TAU
	_intSeedMix = (resWorld.seed * 0x27d4eb2d + 0x165667b1) & 0x7FFFFFFF
	_nsePatches.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_nsePatches.seed = resWorld.seed * 31 + 9001
	_nsePatches.frequency = 1.0 / FLT_PATCH_SCALE
	_nsePatches.fractal_octaves = 2


## The same fields for one thread to use alone and for a short while (one terrain cell), with
## that thread's copy of the world: it remembers the last fields, so points in the same one are
## quick. Which fields are farmed is shared.
func thread_view(resWorld: SnowMountainSettings) -> Farmland:
	var objView := Farmland.new(resWorld)
	objView.enmSeason = enmSeason
	objView.bolEnabled = bolEnabled
	objView._dicFarmed = _dicFarmed
	objView._mtxLock = _mtxLock
	objView._bolView = true
	return objView


## Gives the ground shader the field grid and the season's colours.
func apply(matGround: ShaderMaterial) -> void:
	if matGround == null:
		return
	matGround.set_shader_parameter("farm_angle", _fltAngle)
	matGround.set_shader_parameter("farm_seed_mix", _intSeedMix)
	matGround.set_shader_parameter("farm_warp", FLT_WARP)
	matGround.set_shader_parameter("farm_warp_phase", _vc4Phase)
	matGround.set_shader_parameter("farm_warp_freq", VC4_WARP_FREQ)
	matGround.set_shader_parameter("farm_grid", Vector4(FLT_COLUMN, FLT_ROW_MIN, FLT_ROW_MAX, FLT_SPLIT_SHARE))
	matGround.set_shader_parameter("farm_shares", Vector4(FLT_TREE_EDGES, FLT_HEDGE_EDGES, FLT_WOOD_SHARE, FLT_TREE_STRIP))
	matGround.set_shader_parameter("farm_edge_reach", FLT_EDGE_REACH)
	var dicPalette: Dictionary = DIC_PALETTES[enmSeason]
	for strUniform: String in dicPalette:
		matGround.set_shader_parameter(strUniform, dicPalette[strUniform])


## What is at world (x, z): Vector4(field kind or -1 off the farmland, metres to the nearest
## field edge, that edge's kind, a 0 to 1 random number for the field's shade). Any thread.
func sample(fltX: float, fltZ: float) -> Vector4:
	const VC4_NONE := Vector4(-1.0, 0.0, 0.0, 0.0)
	if not bolEnabled:
		return VC4_NONE
	var vc2P := _to_grid(fltX, fltZ)
	var objField := _field_at(vc2P)
	if not objField.bolFarmed:
		return VC4_NONE
	if not objField.bolDetailed:
		_add_details(objField)
	var rctField := objField.rctField
	var vc4Hashes := objField.fltEdgeHashes
	# The nearest edge.
	var fltEdge := vc2P.x - rctField.position.x
	var fltEdgeHash := vc4Hashes.x
	if rctField.end.x - vc2P.x < fltEdge:
		fltEdge = rctField.end.x - vc2P.x
		fltEdgeHash = vc4Hashes.y
	if vc2P.y - rctField.position.y < fltEdge:
		fltEdge = vc2P.y - rctField.position.y
		fltEdgeHash = vc4Hashes.z
	if rctField.end.y - vc2P.y < fltEdge:
		fltEdge = rctField.end.y - vc2P.y
		fltEdgeHash = vc4Hashes.w
	return Vector4(float(objField.enmKind), fltEdge, float(_edge_kind(fltEdgeHash)), objField.fltShade)


## What grows in a field, its shade and its edges' hashes.
func _add_details(objField: Field) -> void:
	var intI := objField.vc3iKey.x
	var intJ := objField.vc3iKey.y
	var intHalf := objField.vc3iKey.z
	var fltPick := _h01(intI, intJ * 2 + intHalf, 10)
	var enmKind := Kind.WOOD
	if fltPick >= FLT_WOOD_SHARE:
		var fltT := (fltPick - FLT_WOOD_SHARE) / (1.0 - FLT_WOOD_SHARE)
		if fltT < 0.4:
			enmKind = Kind.PASTURE
		elif fltT < 0.47:
			enmKind = Kind.ROOTS
		elif fltT < 0.64:
			enmKind = Kind.STUBBLE
		elif fltT < 0.82:
			enmKind = Kind.PLOUGHED
		elif fltT < 0.94:
			enmKind = Kind.YOUNG_CROP
		else:
			enmKind = Kind.MOWN
	objField.enmKind = enmKind
	objField.fltShade = _h01(intI, intJ * 2 + intHalf, 11)
	# An edge's hash index: columns 7, the split 9, rows 8.
	objField.fltEdgeHashes = Vector4(
		_h01(intI, intJ, 9) if intHalf == 1 else _h01(intI, 0, 7),
		_h01(intI, intJ, 9) if intHalf == 0 and objField.bolSplit else _h01(intI + 1, 0, 7),
		_h01(intI, intJ, 8),
		_h01(intI, intJ + 1, 8))
	objField.bolDetailed = true


## Metres into the farmland from its outer edge at world (x, z), negative outside it, no more
## than FLT_EDGE_REACH either way. The terrain passes it to the shader at each vertex: a
## distance stays a clean line between vertices, where a plain yes or no would be cut along
## the triangles. Any thread.
func inside_by(fltX: float, fltZ: float) -> float:
	if not bolEnabled:
		return -FLT_EDGE_REACH
	var vc2P := _to_grid(fltX, fltZ)
	var objField := _field_at(vc2P)
	var rctField := objField.rctField
	var bolFarmed := objField.bolFarmed
	var fltNear := FLT_EDGE_REACH
	# Only the edges with the other sort of ground beyond them count.
	var fltLeft := vc2P.x - rctField.position.x
	if fltLeft < fltNear and _farmed_at(Vector2(rctField.position.x - 0.5, vc2P.y)) != bolFarmed:
		fltNear = fltLeft
	var fltRight := rctField.end.x - vc2P.x
	if fltRight < fltNear and _farmed_at(Vector2(rctField.end.x + 0.5, vc2P.y)) != bolFarmed:
		fltNear = fltRight
	var fltBottom := vc2P.y - rctField.position.y
	if fltBottom < fltNear and _farmed_at(Vector2(vc2P.x, rctField.position.y - 0.5)) != bolFarmed:
		fltNear = fltBottom
	var fltTop := rctField.end.y - vc2P.y
	if fltTop < fltNear and _farmed_at(Vector2(vc2P.x, rctField.end.y + 0.5)) != bolFarmed:
		fltNear = fltTop
	return fltNear if bolFarmed else -fltNear


## How likely trees are at a sample() result, for SnowMountainSettings.tree_moisture(): full
## in the little woods and along the tree-lined edges (with a gap here and there), none in
## the fields. Only for points on the farmland (vc4Field.x >= 0).
func tree_moisture(fltX: float, fltZ: float, vc4Field: Vector4) -> float:
	if int(vc4Field.x) == Kind.WOOD:
		return 0.7
	if int(vc4Field.z) == Edge.TREES and vc4Field.y < FLT_TREE_STRIP and _h01(floori(fltX / 23.0), floori(fltZ / 23.0), 12) > 0.22:
		return 0.6
	return 0.0


## The way the fields run (radians): farm buildings line up with them.
func get_angle() -> float:
	return _fltAngle


func _farmed_at(vc2P: Vector2) -> bool:
	return _field_at(vc2P).bolFarmed


## The field at a grid point.
func _field_at(vc2P: Vector2) -> Field:
	if _bolView:
		if _objLast != null and _objLast.rctInner.has_point(vc2P):
			return _objLast
		if _objBefore != null and _objBefore.rctInner.has_point(vc2P):
			var objSwap := _objBefore
			_objBefore = _objLast
			_objLast = objSwap
			return objSwap
	var intI := floori(vc2P.x / FLT_COLUMN)
	if vc2P.x < _column_edge(intI):
		intI -= 1
	elif vc2P.x >= _column_edge(intI + 1):
		intI += 1
	var fltFrom := _column_edge(intI)
	var fltTo := _column_edge(intI + 1)
	var fltRow := lerpf(FLT_ROW_MIN, FLT_ROW_MAX, _h01(intI, 0, 2))
	var fltOff := _h01(intI, 0, 3)
	var intJ := floori(vc2P.y / fltRow - fltOff)
	if vc2P.y < _row_edge(intI, intJ, fltRow, fltOff):
		intJ -= 1
	elif vc2P.y >= _row_edge(intI, intJ + 1, fltRow, fltOff):
		intJ += 1
	var fltBottom := _row_edge(intI, intJ, fltRow, fltOff)
	var fltTop := _row_edge(intI, intJ + 1, fltRow, fltOff)
	var intHalf := 0
	var bolSplit := _h01(intI, intJ, 5) < FLT_SPLIT_SHARE
	if bolSplit:
		var fltMid := lerpf(fltFrom, fltTo, 0.4 + 0.2 * _h01(intI, intJ, 6))
		if vc2P.x >= fltMid:
			intHalf = 1
			fltFrom = fltMid
		else:
			fltTo = fltMid
	var objField := Field.new()
	objField.vc3iKey = Vector3i(intI, intJ, intHalf)
	objField.rctField = Rect2(fltFrom, fltBottom, fltTo - fltFrom, fltTop - fltBottom)
	objField.rctInner = objField.rctField.grow(-0.1)
	objField.bolSplit = bolSplit
	objField.bolFarmed = _is_farmed(objField.vc3iKey, objField.rctField)
	if _bolView:
		_objBefore = _objLast
		_objLast = objField
	return objField


## Worked out once per field: rctField is the field on the grid.
func _is_farmed(vc3iKey: Vector3i, rctField: Rect2) -> bool:
	_mtxLock.lock()
	var varKnown: Variant = _dicFarmed.get(vc3iKey)
	_mtxLock.unlock()
	if varKnown != null:
		return varKnown
	var bolFarmed := _suits(rctField)
	_mtxLock.lock()
	_dicFarmed[vc3iKey] = bolFarmed
	_mtxLock.unlock()
	return bolFarmed


func _suits(rctField: Rect2) -> bool:
	var resWorld := _resWorld.get_ref() as SnowMountainSettings
	var vc2Mid := _from_grid(rctField.get_center())
	if _nsePatches.get_noise_2d(vc2Mid.x, vc2Mid.y) < FLT_PATCH_START:
		return false
	var fltSide := resWorld.valley_side(vc2Mid.x, vc2Mid.y)
	if fltSide > FLT_MAX_SIDE or resWorld.pond_amount(vc2Mid.x, vc2Mid.y, fltSide) > 0.0:
		return false
	var fltMidH := resWorld.natural_height(vc2Mid.x, vc2Mid.y)
	if fltMidH > resWorld.tree_line:
		return false
	for vc2Corner: Vector2 in [Vector2(0.1, 0.1), Vector2(0.9, 0.1), Vector2(0.1, 0.9), Vector2(0.9, 0.9)]:
		var vc2At := _from_grid(rctField.position + rctField.size * vc2Corner)
		if resWorld.pond_amount(vc2At.x, vc2At.y, resWorld.valley_side(vc2At.x, vc2At.y)) > 0.0:
			return false
		if absf(resWorld.natural_height(vc2At.x, vc2At.y) - fltMidH) > FLT_MAX_SLOPE * vc2At.distance_to(vc2Mid):
			return false
	return true


# ---------------------------------------------------------------- the grid (mirrored in the shader)

func _to_grid(fltX: float, fltZ: float) -> Vector2:
	return Vector2(
		fltX * _fltCos + fltZ * _fltSin + FLT_WARP * (sin(fltZ * VC4_WARP_FREQ.x + _vc4Phase.x) + 0.4 * sin(fltX * VC4_WARP_FREQ.y + _vc4Phase.y)),
		-fltX * _fltSin + fltZ * _fltCos + FLT_WARP * (sin(fltX * VC4_WARP_FREQ.z + _vc4Phase.z) + 0.4 * sin(fltZ * VC4_WARP_FREQ.w + _vc4Phase.w)))


## A grid point back to world x, z, undoing the warp to within a few metres.
func _from_grid(vc2Grid: Vector2) -> Vector2:
	var vc2World := Vector2(vc2Grid.x * _fltCos - vc2Grid.y * _fltSin, vc2Grid.x * _fltSin + vc2Grid.y * _fltCos)
	for intI: int in 2:
		var vc2Miss := vc2Grid - _to_grid(vc2World.x, vc2World.y)
		vc2World += Vector2(vc2Miss.x * _fltCos - vc2Miss.y * _fltSin, vc2Miss.x * _fltSin + vc2Miss.y * _fltCos)
	return vc2World


## 0 to 1 from three integers and the seed; the shader's farm_h01() matches it bit for bit.
func _h01(intA: int, intB: int, intC: int) -> float:
	var intH := (intA * 374761393 + intB * 668265263 + intC * 1274126177 + _intSeedMix) & INT_MASK
	intH = ((intH ^ (intH >> 13)) * 1103515245) & INT_MASK
	intH = ((intH ^ (intH >> 16)) * 1540483477) & INT_MASK
	intH = intH ^ (intH >> 15)
	return float(intH >> 8) / 16777216.0


func _column_edge(intI: int) -> float:
	return (float(intI) + (_h01(intI, 0, 1) - 0.5) * 0.5) * FLT_COLUMN


func _row_edge(intI: int, intJ: int, fltRow: float, fltOff: float) -> float:
	return (float(intJ) + fltOff + (_h01(intI, intJ, 4) - 0.5) * 0.5) * fltRow


func _edge_kind(fltHash: float) -> Edge:
	if fltHash < FLT_TREE_EDGES:
		return Edge.TREES
	return Edge.HEDGE if fltHash < FLT_TREE_EDGES + FLT_HEDGE_EDGES else Edge.OPEN
