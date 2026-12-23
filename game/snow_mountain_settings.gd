class_name SnowMountainSettings
extends NoiseTerrainSettings
## The SnowTrain world shape: NoiseTerrain scaled up into long winding valleys between big
## snowy mountains. The valley floors (where a railway can run) sit mostly above the snow
## line and now and then dip below it, into rocky, patchy grass with clumps of trees.
## Flat hollows on the valley floors hold frozen ponds (ice).
##
## Drop it in: make a new SnowMountainSettings resource (or use game/mountains.tres), put it
## in a NoiseTerrain node's `settings`, and give the NoiseTerrain a ShaderMaterial with
## shaders/snow_terrain.gdshader as its `terrain_material`. Turn the NoiseTerrain's water off.
##
## Height = valley floor + mountain on top, where the mountain part is zero along the valley
## lines and grows up the valley sides. The NoiseTerrainSettings groups "Biome noise",
## "Detail noise" and "Lakes" are not used by this shape; "Climate" still sets `snow_line`
## (pushed to the terrain shader) and `tree_line` (where trees stop growing).
##
## Thaws: here and there (fltThawShare of the land, in patches about fltThawScale across)
## the snow line lifts by up to fltThawHeight, so the valley floor and the line through it
## run out of the snow into rocky, patchy grass for a while, with the mountains still white
## above. snow_line_at() gives the snow line anywhere; apply_thaw() hands the same pattern
## to the terrain shader (snow_terrain.gdshader's thaw_* uniforms, the same hash noise).
##
## Per-vertex values for the terrain shader: COLOR.r = moisture (packed to fresh powder, 0.45
## to 1; below 0.43 the trodden band beside the railway, see moisture()), COLOR.g = forest
## cover, COLOR.b = ice above 0.5, farmland below it (see ground_extra()).
##
## A lake valley (bolLake, for a line that goes round it: RailLine.Shape.LAKE_LOOP): one big frozen
## lake round vc2Lake with a flat shore (shore_radius()), the valley round it open out to
## FLT_SHORE_FLAT metres, then the mountains as anywhere.
##
## Scenery: prepare() also makes the farmland (Farmland, objFarmland) and picks where the
## buildings stand (BuildingSites, objSites); trees keep off both. apply_farmland() gives the
## terrain shader the fields.

## COLOR.r on the trodden band right beside the line (the shader's trodden_moisture).
const FLT_TRODDEN_MOISTURE := 0.1

## A lake valley: metres from the shore to the railway, to where the ground starts to rise, and
## to where the mountains are at full height.
const FLT_SHORE_LINE := 170.0
const FLT_SHORE_FLAT := 420.0
const FLT_SHORE_RISE := 1900.0

@export_group("Valley floors")
## Average height of the valley floors (m). Keep it a little above snow_line so the line is
## mostly in the snow.
@export var fltFloorHeight: float = 1150.0
## How far the valley floors rise and fall from that average (m).
@export var fltFloorVariation: float = 380.0
## Metres across one rise or dip of the valley floor.
@export var fltFloorScale: float = 9000.0
## Small bumps on the valley floor (m).
@export var fltFloorBumps: float = 12.0

@export_group("Valleys")
## Metres between neighbouring valleys (roughly).
@export var fltValleyScale: float = 9000.0
## How flat-bottomed the valleys are: the width of the floor, as a share of the noise (0 to 0.2).
@export_range(0.0, 0.2) var fltValleyFloorWidth: float = 0.03
## How quickly the sides rise from the floor to full mountain (share of the noise).
@export_range(0.02, 0.6) var fltValleySideWidth: float = 0.5
## How much the valleys wind (m of sideways warp).
@export var fltValleyWind: float = 1800.0

@export_group("Mountains")
## Height of the mountains above the valley floor (m), at full height.
@export var fltMountainHeight: float = 1400.0
## Metres across one peak.
@export var fltPeakScale: float = 4500.0
## 0 = rounded hills, 1 = sharp ridges.
@export_range(0.0, 1.0) var fltRidgeAmount: float = 0.75
@export_range(1, 8) var intMountainOctaves: int = 6

@export_group("Frozen ponds")
## Metres across one pond area.
@export var fltPondScale: float = 1400.0
## Share of the valley floor covered by ponds (0 none, 0.3 lots).
@export_range(0.0, 0.5) var fltPondCover: float = 0.12
## How far the pond ice sits below the floor around it (m).
@export var fltPondDepth: float = 1.5

@export_group("Lake valley")
## One big frozen lake with a flat shore round vc2Lake (for a line round it).
@export var bolLake: bool = false
@export var vc2Lake: Vector2 = Vector2.ZERO
## Smallest and largest lake, metres from the middle to the shore on average (the seed picks).
@export var vc2LakeSize: Vector2 = Vector2(1300.0, 2150.0)

@export_group("Snow and trees")
## Metres across one region of fresh powder or wind-packed snow.
@export var fltSnowMoistureScale: float = 5000.0
## Metres across one clump of trees.
@export var fltTreeClumpScale: float = 260.0
## Share of the ground (below the tree line) that grows trees, 0 to 1.
@export_range(0.0, 1.0) var fltTreeCover: float = 0.3

@export_group("Thaws")
## Most the snow line lifts in a thaw (m).
@export var fltThawHeight: float = 380.0
## Metres across one thaw (roughly).
@export var fltThawScale: float = 3000.0
## Share of the land in a thaw (0 none, 0.5 half).
@export_range(0.0, 0.6) var fltThawShare: float = 0.15

@export_group("Farmland and buildings")
## Fields on the flat valley floors (on most seeds, where the land suits).
@export var bolFarmland: bool = true
## Buildings scattered over the valleys, and round the big stations.
@export var bolBuildings: bool = true
## How much busier than usual the valleys are with buildings, 0 to 1 (an upgrade, Career).
@export_range(0.0, 1.0) var fltBusier: float = 0.0
## The season (Seasons): how far the drawn snow line lifts, the colours of the grass and fields,
## ponds frozen or open. The line is planned the same whatever it is.
@export var enmSeason: Seasons.Season = Seasons.Season.WINTER

## The fields and the building sites, made by prepare().
var objFarmland: Farmland
var objSites: BuildingSites

## The railway line, set by the Railway node before the ground is built: the ground is
## levelled under it and trees keep off it. Null = no railway (plain mountains).
var objRoute: RailRoute
## The same for every route of the line (RailLine makes it); asked instead of objRoute when set.
var objGround: LineGround

var _fltLakeSize := 0.0
var _fltLakeFloor := 0.0
var _vc3LakeTurn := Vector3.ZERO
var _nseFloor := FastNoiseLite.new()
var _nseValley := FastNoiseLite.new()
var _nseWarpX := FastNoiseLite.new()
var _nseWarpZ := FastNoiseLite.new()
var _nsePeaks := FastNoiseLite.new()
var _nseHills := FastNoiseLite.new()
var _nsePond := FastNoiseLite.new()
var _nseSnow := FastNoiseLite.new()
var _nseClump := FastNoiseLite.new()


func prepare() -> void:
	_setup(_nseFloor, 20, 1.0 / fltFloorScale, 3, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseValley, 21, 1.0 / fltValleyScale, 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseWarpX, 22, 1.0 / (fltValleyScale * 0.7), 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseWarpZ, 23, 1.0 / (fltValleyScale * 0.7), 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_nsePeaks, 24, 1.0 / fltPeakScale, intMountainOctaves, FastNoiseLite.FRACTAL_RIDGED)
	_setup(_nseHills, 25, 1.0 / (fltPeakScale * 0.6), intMountainOctaves, FastNoiseLite.FRACTAL_FBM)
	_setup(_nsePond, 26, 1.0 / fltPondScale, 2, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseSnow, 27, 1.0 / fltSnowMoistureScale, 3, FastNoiseLite.FRACTAL_FBM)
	_setup(_nseClump, 28, 1.0 / fltTreeClumpScale, 3, FastNoiseLite.FRACTAL_FBM)
	if bolLake:
		var rngLake := RandomNumberGenerator.new()
		rngLake.seed = hash(Vector2i(seed, 6607))
		_fltLakeSize = rngLake.randf_range(vc2LakeSize.x, vc2LakeSize.y)
		_vc3LakeTurn = Vector3(rngLake.randf(), rngLake.randf(), rngLake.randf()) * TAU
		_fltLakeFloor = maxf(fltFloorHeight + _nseFloor.get_noise_2d(vc2Lake.x, vc2Lake.y) * 2.0 * fltFloorVariation, snow_line + 40.0)
	objFarmland = Farmland.new(self)
	objFarmland.enmSeason = enmSeason
	objFarmland.bolEnabled = objFarmland.bolEnabled and bolFarmland
	objSites = BuildingSites.new(self) if bolBuildings else null
	await super.prepare()


## NoiseTerrain builds each cell from one of these: the line, farmland and buildings too get a
## view of their own, so threads don't queue for them and lookups are remembered from one point
## to the next.
func thread_copy() -> NoiseTerrainSettings:
	var resCopy := super.thread_copy() as SnowMountainSettings
	if objGround != null:
		resCopy.objGround = objGround.thread_view()
	if objFarmland != null:
		resCopy.objFarmland = objFarmland.thread_view(resCopy)
	if objSites != null:
		resCopy.objSites = objSites.thread_view(resCopy)
	return resCopy


## 0 on a valley line, rising to 1 where the mountains are at full height.
## Safe on any thread after prepare().
func valley_side(fltX: float, fltZ: float) -> float:
	var fltWx := fltX + _nseWarpX.get_noise_2d(fltX, fltZ) * fltValleyWind
	var fltWz := fltZ + _nseWarpZ.get_noise_2d(fltX, fltZ) * fltValleyWind
	var fltV := absf(_nseValley.get_noise_2d(fltWx, fltWz))
	var fltSide := smoothstep(fltValleyFloorWidth, fltValleyFloorWidth + fltValleySideWidth, fltV)
	if bolLake:
		fltSide *= smoothstep(FLT_SHORE_FLAT, FLT_SHORE_RISE, shore_distance(fltX, fltZ))
	return fltSide


## Metres from the middle of the lake to its shore, that way (radians). Safe on any thread.
func shore_radius(fltAngle: float) -> float:
	return _fltLakeSize * (1.0 + 0.1 * cos(2.0 * fltAngle + _vc3LakeTurn.x) + 0.05 * cos(3.0 * fltAngle + _vc3LakeTurn.y) \
			+ 0.02 * cos(5.0 * fltAngle + _vc3LakeTurn.z))


## Metres from the lake's shore (along the line from its middle), negative on the ice.
func shore_distance(fltX: float, fltZ: float) -> float:
	var vc2Off := Vector2(fltX, fltZ) - vc2Lake
	return vc2Off.length() - shore_radius(vc2Off.angle())


## Ground height without the railway's levelling (what the route planner reads).
## Safe on any thread after prepare().
func natural_height(fltX: float, fltZ: float) -> float:
	return super.height(fltX, fltZ)


## Ground height with the railway bed levelled in. Safe on any thread after prepare().
func height(fltX: float, fltZ: float) -> float:
	var fltH := super.height(fltX, fltZ)
	if objGround != null:
		return objGround.shape_ground(fltX, fltZ, fltH)
	if objRoute == null:
		return fltH
	return objRoute.shape_ground(fltX, fltZ, fltH)


## Height of the valley floor under a point (m), as if the mountains were not there.
## Safe on any thread after prepare().
func floor_height(fltX: float, fltZ: float) -> float:
	var fltFloor := fltFloorHeight + _nseFloor.get_noise_2d(fltX, fltZ) * 2.0 * fltFloorVariation
	if bolLake:
		return lerpf(_fltLakeFloor, fltFloor, smoothstep(FLT_SHORE_FLAT, FLT_SHORE_RISE * 2.0, shore_distance(fltX, fltZ)))
	return fltFloor


## How much of a point is frozen pond, 0 to 1. Safe on any thread after prepare().
func pond_amount(fltX: float, fltZ: float, fltSide: float) -> float:
	if bolLake:
		var fltShore := shore_distance(fltX, fltZ)
		if fltShore < FLT_SHORE_FLAT:
			return smoothstep(18.0, -18.0, fltShore)
	if fltPondCover <= 0.0:
		return 0.0
	var fltP := _nsePond.get_noise_2d(fltX, fltZ) * 0.9 + 0.5
	var fltStart := 1.0 - fltPondCover
	return smoothstep(fltStart, fltStart + 0.06, fltP) * smoothstep(0.25, 0.02, fltSide)


func _noise_height(fltX: float, fltZ: float) -> float:
	var fltSide := valley_side(fltX, fltZ)
	var fltFloor := floor_height(fltX, fltZ)
	var fltRidge := _nsePeaks.get_noise_2d(fltX, fltZ) * 0.5 + 0.5 # Ridged noise, mostly 0.3 to 1.
	var fltHill := _nseHills.get_noise_2d(fltX, fltZ) * 0.5 + 0.5
	var fltShape := lerpf(fltHill, fltRidge * fltRidge, fltRidgeAmount)
	# Sides ease out of the floor and steepen towards the peaks (the power keeps the floor
	# wide); the shape noise makes peaks and saddles, so the tops are never flat.
	var fltRise := pow(fltSide, 1.7) * (0.15 + 1.0 * fltShape)
	var fltBumps := fltFloorBumps
	if bolLake: # A low shore, not a bank all round the ice.
		fltBumps *= lerpf(0.3, 1.0, smoothstep(FLT_SHORE_LINE, FLT_SHORE_FLAT, shore_distance(fltX, fltZ)))
	var fltH := fltFloor + fltRise * fltMountainHeight + _nseHills.get_noise_2d(fltX * 6.0, fltZ * 6.0) * fltBumps
	var fltPond := pond_amount(fltX, fltZ, fltSide)
	if fltPond > 0.0 and bolLake and shore_distance(fltX, fltZ) < FLT_SHORE_FLAT:
		fltH = lerpf(fltH, fltFloor - fltPondDepth, smoothstep(0.0, 0.5, fltPond))
	elif fltPond > 0.0:
		fltH = lerpf(fltH, minf(fltH, fltFloor - fltPondDepth), smoothstep(0.0, 0.5, fltPond))
	return fltH


## Packed (0) to fresh powder (1). Kept at 0.45 or more: NoiseTerrain skips tree squares
## where moisture() is below 0.43, and tree clumps here come from tree_moisture().
## Beside the railway it drops below that, down to FLT_TRODDEN_MOISTURE on the trodden band
## (the terrain shader draws grey, trodden snow there; no trees grow there anyway). The same
## in the yards round buildings.
func moisture(fltX: float, fltZ: float) -> float:
	var fltMoist := clampf(_nseSnow.get_noise_2d(fltX, fltZ) * 0.9 + 0.72, 0.45, 1.0)
	var fltTrod := 0.0
	if objGround != null:
		fltTrod = objGround.trodden(fltX, fltZ)
	elif objRoute != null:
		fltTrod = objRoute.trodden(fltX, fltZ)
	if objSites != null:
		fltTrod = maxf(fltTrod, objSites.trodden(fltX, fltZ))
	return lerpf(fltMoist, FLT_TRODDEN_MOISTURE, fltTrod)


## Clumps of trees: forest grows where this is above about 0.46 (full at 0.6). None close
## to the railway or a building, or in a pond; on farmland only its little woods and tree-lined edges.
func tree_moisture(fltX: float, fltZ: float) -> float:
	if objGround.keeps_trees_off(fltX, fltZ) if objGround != null else (objRoute != null and objRoute.keeps_trees_off(fltX, fltZ)):
		return 0.0
	if objSites != null and objSites.trees_off(fltX, fltZ):
		return 0.0
	if bolLake and shore_distance(fltX, fltZ) < 8.0:
		return 0.0
	var fltTrees := -1.0
	if objFarmland != null:
		var vc4Field := objFarmland.sample(fltX, fltZ)
		if vc4Field.x >= 0.0:
			fltTrees = objFarmland.tree_moisture(fltX, fltZ, vc4Field)
	if fltTrees < 0.0:
		fltTrees = _nseClump.get_noise_2d(fltX, fltZ) * 0.9 + 0.5 + (fltTreeCover - 0.5) * 0.5
	# (The ponds last: only asked where trees would grow.)
	if fltTrees > 0.4 and pond_amount(fltX, fltZ, valley_side(fltX, fltZ)) > 0.0:
		return 0.0
	return fltTrees


## COLOR.b for the terrain shader: 0.5 plain ground, rising to 1 on the ice of frozen ponds,
## and falling to 0 on farmland (0.25 at its outer edge, Farmland.inside_by()). No ice on the track bed or in a station
## yard; the fields run up to the track, where the trodden band covers them.
## ice_from_extra() reads the ice back.
func ground_extra(fltX: float, fltZ: float) -> float:
	var fltIce := pond_amount(fltX, fltZ, valley_side(fltX, fltZ))
	if fltIce <= 0.0:
		if objFarmland == null:
			return 0.5
		return 0.25 - 0.25 * objFarmland.inside_by(fltX, fltZ) / Farmland.FLT_EDGE_REACH
	if objGround.near_flat(fltX, fltZ, 3.0) if objGround != null else (objRoute != null and objRoute.near_flat(fltX, fltZ, 3.0)):
		return 0.5
	return 0.5 + fltIce * 0.5


## How much ice (0 to 1) a ground_extra() value stands for.
static func ice_from_extra(fltExtra: float) -> float:
	return maxf(fltExtra - 0.5, 0.0) * 2.0


## Gives the terrain shader the fields' grid and colours. After prepare().
func apply_farmland(matGround: ShaderMaterial) -> void:
	if objFarmland != null:
		objFarmland.apply(matGround)


## Gives the terrain shader the season's colours and how far its snow line lifts.
func apply_season(matGround: ShaderMaterial) -> void:
	if matGround == null:
		return
	matGround.set_shader_parameter("season_lift", season_lift())
	var dicGround: Dictionary = Seasons.look(enmSeason).ground
	for strUniform: String in dicGround:
		matGround.set_shader_parameter(strUniform, dicGround[strUniform])


## Metres the drawn snow line lifts with the season.
func season_lift() -> float:
	return float(Seasons.look(enmSeason).snow_lift)


## The drawn snow line at a point (m): snow_line (or fltBase), lifted by the season and in a
## thaw. Safe on any thread.
func snow_line_at(fltX: float, fltZ: float, fltBase: float = NAN) -> float:
	return (snow_line if is_nan(fltBase) else fltBase) + season_lift() + thaw(fltX, fltZ) * fltThawHeight


## How much of a thaw a point is in, 0 to 1. Mirrors thaw_amount() in snow_terrain.gdshader.
## Safe on any thread.
func thaw(fltX: float, fltZ: float) -> float:
	if fltThawShare <= 0.0 or fltThawHeight <= 0.0:
		return 0.0
	var vc2P := Vector2(fltX, fltZ) / fltThawScale
	var fltN := _value_noise(vc2P) * 0.65 + _value_noise(vc2P * 2.3 + Vector2(17.3, -9.1)) * 0.35
	var fltStart := thaw_start()
	return smoothstep(fltStart, fltStart + 0.08, fltN)


## The noise level where a thaw begins, for fltThawShare (measured: 0.62 puts about a
## fifth of the land in a thaw).
func thaw_start() -> float:
	return 0.75 - 0.65 * fltThawShare


## Gives the terrain shader the thaw pattern (it draws the lifted snow line).
func apply_thaw(matGround: ShaderMaterial) -> void:
	if matGround == null:
		return
	matGround.set_shader_parameter("thaw_height", fltThawHeight if fltThawShare > 0.0 else 0.0)
	matGround.set_shader_parameter("thaw_scale", fltThawScale)
	matGround.set_shader_parameter("thaw_start", thaw_start())
	matGround.set_shader_parameter("thaw_seed", seed & 0x7FFFFFFF)


## Smooth value noise, 0 to 1, from an integer hash of the cell corners (the same hash as
## the shader's, in 32-bit unsigned arithmetic).
func _value_noise(vc2P: Vector2) -> float:
	var fltIx := floorf(vc2P.x)
	var fltIz := floorf(vc2P.y)
	var fltFx := vc2P.x - fltIx
	var fltFz := vc2P.y - fltIz
	var intX := int(fltIx)
	var intZ := int(fltIz)
	var fltUx := fltFx * fltFx * (3.0 - 2.0 * fltFx)
	var fltUz := fltFz * fltFz * (3.0 - 2.0 * fltFz)
	var fltA := lerpf(_cell_hash(intX, intZ), _cell_hash(intX + 1, intZ), fltUx)
	var fltB := lerpf(_cell_hash(intX, intZ + 1), _cell_hash(intX + 1, intZ + 1), fltUx)
	return lerpf(fltA, fltB, fltUz)


## 0 to 1 for a cell; the shader's thaw_hash() does the same with uint.
func _cell_hash(intX: int, intZ: int) -> float:
	var intMask := 0xFFFFFFFF
	var intH := ((intX & intMask) * 0x5bd1e995) & intMask
	intH = intH ^ (((intZ & intMask) * 0x27d4eb2d) & intMask)
	intH = intH ^ ((((seed & 0x7FFFFFFF) + 1013) * 0x165667b1) & intMask)
	intH = ((intH ^ (intH >> 15)) * 0x2c1b3c6d) & intMask
	intH = ((intH ^ (intH >> 12)) * 0x297a2d39) & intMask
	intH = intH ^ (intH >> 15)
	return float(intH & 0xFFFFFF) / 16777215.0
