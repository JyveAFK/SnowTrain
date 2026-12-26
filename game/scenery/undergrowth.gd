class_name Undergrowth
extends RefCounted
## The small things in the conifer woods: young firs and low bushes, with a cap of snow in winter
## and the season's own colours the rest of the year. Like SnowyTree they are about 1 unit tall,
## base at the origin, vertex colours.
##
## They grow on the same spots as the tall conifers, so each one stands in a tall tree's place: the
## shares below say how many. NoiseTerrain draws them, near and far, as it does the tall ones.
##
## Drop it in: NoiseTerrain.tree_mix = Undergrowth.mix(season), before the terrain starts
## (game/main.gd does). The title screen scatters the same ones itself, with pick() and height_of().
## To change how many there are or how tall, edit the constants.

enum Kind { TALL, YOUNG, BUSH }

## Part of all trees that are young firs, and bushes. The rest are tall conifers.
const FLT_YOUNG_SHARE := 0.24
const FLT_BUSH_SHARE := 0.16
## Metres. Each is up to 30% shorter or taller.
const FLT_YOUNG_HEIGHT := 6.0
const FLT_BUSH_HEIGHT := 2.6

const COL_TRUNK := Color(0.2, 0.13, 0.08)
## For each season, from the bottom up: a young fir's needles and tips, a bush's leaves and top.
const DIC_COLOURS: Dictionary = {
	Seasons.Season.WINTER: [Color(0.08, 0.19, 0.11), Color(0.92, 0.95, 0.98), Color(0.12, 0.22, 0.12), Color(0.9, 0.93, 0.97)],
	Seasons.Season.SPRING: [Color(0.09, 0.21, 0.08), Color(0.22, 0.41, 0.13), Color(0.24, 0.38, 0.12), Color(0.42, 0.56, 0.2)],
	Seasons.Season.SUMMER: [Color(0.06, 0.17, 0.06), Color(0.1, 0.25, 0.08), Color(0.13, 0.25, 0.08), Color(0.24, 0.38, 0.13)],
	Seasons.Season.AUTUMN: [Color(0.07, 0.16, 0.06), Color(0.16, 0.23, 0.07), Color(0.5, 0.15, 0.06), Color(0.8, 0.36, 0.1)],
}

static var _dicMeshes := {} # Vector2i(season, kind) -> ArrayMesh


## What NoiseTerrain.tree_mix wants, for a season.
static func mix(enmSeason: Seasons.Season) -> Array[NoiseTerrainTree]:
	var arrOut: Array[NoiseTerrainTree] = []
	for enmKind: Kind in [Kind.YOUNG, Kind.BUSH]:
		var resTree := NoiseTerrainTree.new()
		resTree.mesh = mesh_of(enmKind, enmSeason)
		resTree.share = FLT_YOUNG_SHARE if enmKind == Kind.YOUNG else FLT_BUSH_SHARE
		resTree.height = height_of(enmKind)
		resTree.shadows = enmKind == Kind.YOUNG # (A bush's shadow is hardly bigger than its shade.)
		arrOut.append(resTree)
	return arrOut


## Which kind stands on a spot, from a roll of 0 to 1.
static func pick(fltRoll: float) -> Kind:
	if fltRoll < FLT_YOUNG_SHARE:
		return Kind.YOUNG
	return Kind.BUSH if fltRoll < FLT_YOUNG_SHARE + FLT_BUSH_SHARE else Kind.TALL


## Metres, for the two small kinds.
static func height_of(enmKind: Kind) -> float:
	return FLT_YOUNG_HEIGHT if enmKind == Kind.YOUNG else FLT_BUSH_HEIGHT


static func mesh_of(enmKind: Kind, enmSeason: Seasons.Season) -> Mesh:
	if enmKind == Kind.TALL:
		return SnowyTree.for_season(enmSeason)
	var vc2iKey := Vector2i(enmSeason, enmKind)
	if not _dicMeshes.has(vc2iKey):
		var arrColours: Array = DIC_COLOURS[enmSeason]
		_dicMeshes[vc2iKey] = _young_fir(arrColours[0], arrColours[1]) if enmKind == Kind.YOUNG else _bush(arrColours[2], arrColours[3])
	return _dicMeshes[vc2iKey]


## Two wide tiers on a short trunk: bushier than the tall conifers.
static func _young_fir(colNeedles: Color, colTips: Color) -> ArrayMesh:
	var stTool := _begin()
	SnowyTree.add_cone(stTool, 0.0, 0.2, 0.04, 0.035, 5, COL_TRUNK)
	SnowyTree.add_cone(stTool, 0.08, 0.66, 0.34, 0.0, 7, colNeedles)
	SnowyTree.add_cone(stTool, 0.24, 0.68, 0.27, 0.0, 7, colTips)
	SnowyTree.add_cone(stTool, 0.46, 0.99, 0.2, 0.0, 6, colNeedles.lightened(0.04))
	SnowyTree.add_cone(stTool, 0.62, 1.0, 0.145, 0.0, 6, colTips)
	return _finish(stTool)


## Three low mounds run together, lighter (or snowy) on top.
static func _bush(colLeaves: Color, colTop: Color) -> ArrayMesh:
	var stTool := _begin()
	_mound(stTool, Vector3(0.0, 0.0, 0.0), 0.5, 1.0, 0.0, colLeaves, colTop)
	_mound(stTool, Vector3(0.4, 0.0, 0.2), 0.36, 0.72, 0.5, colLeaves.darkened(0.12), colTop)
	_mound(stTool, Vector3(-0.32, 0.0, 0.3), 0.38, 0.64, 1.1, colLeaves.lightened(0.05), colTop)
	return _finish(stTool)


## A faceted dome, fltTall high: sides leaning out, then in, and a low top.
static func _mound(stTool: SurfaceTool, vc3Foot: Vector3, fltWide: float, fltTall: float, fltTurn: float, colSides: Color, colTop: Color) -> void:
	const INT_SIDES := 6
	for intI: int in INT_SIDES:
		var fltA0 := fltTurn + TAU * float(intI) / float(INT_SIDES)
		var fltA1 := fltTurn + TAU * float(intI + 1) / float(INT_SIDES)
		var vc3D0 := Vector3(cos(fltA0), 0.0, sin(fltA0)) * fltWide
		var vc3D1 := Vector3(cos(fltA1), 0.0, sin(fltA1)) * fltWide
		var vc3Low := Vector3.UP * fltTall * 0.35
		var vc3High := Vector3.UP * fltTall * 0.72
		stTool.set_color(colSides.darkened(0.25))
		_quad(stTool, vc3Foot + vc3D0 * 0.7, vc3Foot + vc3D1 * 0.7, vc3Foot + vc3Low + vc3D0, vc3Foot + vc3Low + vc3D1)
		stTool.set_color(colSides)
		_quad(stTool, vc3Foot + vc3Low + vc3D0, vc3Foot + vc3Low + vc3D1, vc3Foot + vc3High + vc3D0 * 0.72, vc3Foot + vc3High + vc3D1 * 0.72)
		stTool.set_color(colTop)
		for vc3P: Vector3 in [vc3Foot + vc3High + vc3D0 * 0.72, vc3Foot + Vector3.UP * fltTall, vc3Foot + vc3High + vc3D1 * 0.72]:
			stTool.add_vertex(vc3P)


## Two triangles facing out, wound as SnowyTree.add_cone()'s.
static func _quad(stTool: SurfaceTool, vc3P0: Vector3, vc3P1: Vector3, vc3Q0: Vector3, vc3Q1: Vector3) -> void:
	for vc3P: Vector3 in [vc3P0, vc3Q0, vc3P1, vc3P1, vc3Q0, vc3Q1]:
		stTool.add_vertex(vc3P)


static func _begin() -> SurfaceTool:
	var stTool := SurfaceTool.new()
	stTool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return stTool


static func _finish(stTool: SurfaceTool) -> ArrayMesh:
	stTool.generate_normals()
	var matTree := StandardMaterial3D.new()
	matTree.vertex_color_use_as_albedo = true
	matTree.roughness = 0.9
	stTool.set_material(matTree)
	return stTool.commit()
