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
## Per-vertex values for the terrain shader: COLOR.r = moisture (packed to fresh powder, 0.45
## to 1; below 0.43 the trodden band beside the railway, see moisture()), COLOR.g = forest
## cover, COLOR.b = ice (frozen ponds, see ground_extra()).

## COLOR.r on the trodden band right beside the line (the shader's trodden_moisture).
const FLT_TRODDEN_MOISTURE := 0.1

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

@export_group("Snow and trees")
## Metres across one region of fresh powder or wind-packed snow.
@export var fltSnowMoistureScale: float = 5000.0
## Metres across one clump of trees.
@export var fltTreeClumpScale: float = 260.0
## Share of the ground (below the tree line) that grows trees, 0 to 1.
@export_range(0.0, 1.0) var fltTreeCover: float = 0.3

## The railway line, set by the Railway node before the ground is built: the ground is
## levelled under it and trees keep off it. Null = no railway (plain mountains).
var objRoute: RailRoute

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
	await super.prepare()


## 0 on a valley line, rising to 1 where the mountains are at full height.
## Safe on any thread after prepare().
func valley_side(fltX: float, fltZ: float) -> float:
	var fltWx := fltX + _nseWarpX.get_noise_2d(fltX, fltZ) * fltValleyWind
	var fltWz := fltZ + _nseWarpZ.get_noise_2d(fltX, fltZ) * fltValleyWind
	var fltV := absf(_nseValley.get_noise_2d(fltWx, fltWz))
	return smoothstep(fltValleyFloorWidth, fltValleyFloorWidth + fltValleySideWidth, fltV)


## Ground height without the railway's levelling (what the route planner reads).
## Safe on any thread after prepare().
func natural_height(fltX: float, fltZ: float) -> float:
	return super.height(fltX, fltZ)


## Ground height with the railway bed levelled in. Safe on any thread after prepare().
func height(fltX: float, fltZ: float) -> float:
	var fltH := super.height(fltX, fltZ)
	if objRoute == null:
		return fltH
	return objRoute.shape_ground(fltX, fltZ, fltH)


## Height of the valley floor under a point (m), as if the mountains were not there.
## Safe on any thread after prepare().
func floor_height(fltX: float, fltZ: float) -> float:
	return fltFloorHeight + _nseFloor.get_noise_2d(fltX, fltZ) * 2.0 * fltFloorVariation


## How much of a point is frozen pond, 0 to 1. Safe on any thread after prepare().
func pond_amount(fltX: float, fltZ: float, fltSide: float) -> float:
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
	var fltH := fltFloor + fltRise * fltMountainHeight + _nseHills.get_noise_2d(fltX * 6.0, fltZ * 6.0) * fltFloorBumps
	var fltPond := pond_amount(fltX, fltZ, fltSide)
	if fltPond > 0.0:
		fltH = lerpf(fltH, minf(fltH, fltFloor - fltPondDepth), smoothstep(0.0, 0.5, fltPond))
	return fltH


## Packed (0) to fresh powder (1). Kept at 0.45 or more: NoiseTerrain skips tree squares
## where moisture() is below 0.43, and tree clumps here come from tree_moisture().
## Beside the railway it drops below that, down to FLT_TRODDEN_MOISTURE on the trodden band
## (the terrain shader draws grey, trodden snow there; no trees grow there anyway).
func moisture(fltX: float, fltZ: float) -> float:
	var fltMoist := clampf(_nseSnow.get_noise_2d(fltX, fltZ) * 0.9 + 0.72, 0.45, 1.0)
	if objRoute == null:
		return fltMoist
	return lerpf(fltMoist, FLT_TRODDEN_MOISTURE, objRoute.trodden(fltX, fltZ))


## Clumps of trees: forest grows where this is above about 0.46 (full at 0.6). None close
## to the railway.
func tree_moisture(fltX: float, fltZ: float) -> float:
	if objRoute != null and objRoute.keeps_trees_off(fltX, fltZ):
		return 0.0
	var fltC := _nseClump.get_noise_2d(fltX, fltZ) * 0.9 + 0.5
	return fltC + (fltTreeCover - 0.5) * 0.5


## Ice on frozen ponds (COLOR.b for the terrain shader); none on the track bed.
func ground_extra(fltX: float, fltZ: float) -> float:
	if objRoute != null and objRoute.bed_query(fltX, fltZ).x < objRoute.fltFormationHalfWidth + 6.0:
		return 0.0
	return pond_amount(fltX, fltZ, valley_side(fltX, fltZ))
