class_name SnowyTree
extends RefCounted
## The snow-laden conifer (from DownhillTerrain's snowy tree): dark needles with a thick
## white cap over each tier and a small tier on top. About 1 unit tall, base at the origin,
## vertex colours, as NoiseTerrain.tree_mesh wants.
##
## Drop it in: game/snowy_tree.tres is this mesh, saved. It is already the NoiseTerrain's
## `tree_mesh` in game/main.tscn. Outside winter the caps are the season's lighter new growth
## instead of snow: for_season() gives the mesh for a season. To change the shape, edit
## build_mesh() and re-run
## `godot --headless --path . -s tools/build_tree.gd`.

const COL_TRUNK := Color(0.2, 0.13, 0.08)
const COL_NEEDLES_LOW := Color(0.06, 0.15, 0.08)
const COL_NEEDLES_MID := Color(0.07, 0.17, 0.09)
const COL_NEEDLES_TOP := Color(0.08, 0.18, 0.1)
## The caps (low, middle, top) of the seasons without snow on the trees.
const DIC_CAPS: Dictionary = {
	Seasons.Season.SPRING: [Color(0.12, 0.26, 0.09), Color(0.15, 0.31, 0.1), Color(0.19, 0.37, 0.12)],
	Seasons.Season.SUMMER: [Color(0.05, 0.15, 0.05), Color(0.06, 0.18, 0.06), Color(0.08, 0.21, 0.07)],
	Seasons.Season.AUTUMN: [Color(0.09, 0.15, 0.05), Color(0.11, 0.17, 0.05), Color(0.14, 0.2, 0.06)],
}

static var _dicMeshes := {}


## The tree for a season: the saved snowy one in winter.
static func for_season(enmSeason: Seasons.Season) -> Mesh:
	if enmSeason == Seasons.Season.WINTER:
		return load("res://game/snowy_tree.tres") as Mesh
	if not _dicMeshes.has(enmSeason):
		_dicMeshes[enmSeason] = build_mesh(DIC_CAPS[enmSeason])
	return _dicMeshes[enmSeason]


## arrCaps: the colours of the three caps (low, middle, top).
static func build_mesh(arrCaps: Array = [Color(0.9, 0.93, 0.97), Color(0.92, 0.95, 0.98), Color(0.95, 0.97, 1.0)]) -> ArrayMesh:
	var sftTool := SurfaceTool.new()
	sftTool.begin(Mesh.PRIMITIVE_TRIANGLES)
	add_cone(sftTool, 0.0, 0.3, 0.035, 0.03, 5, COL_TRUNK)
	# The caps sit just above the green, so the green shows as a dark fringe under each tier.
	add_cone(sftTool, 0.14, 0.62, 0.29, 0.0, 8, COL_NEEDLES_LOW)
	add_cone(sftTool, 0.26, 0.64, 0.25, 0.0, 8, arrCaps[0])
	add_cone(sftTool, 0.4, 0.86, 0.21, 0.0, 8, COL_NEEDLES_MID)
	add_cone(sftTool, 0.5, 0.88, 0.18, 0.0, 8, arrCaps[1])
	add_cone(sftTool, 0.66, 1.0, 0.12, 0.0, 7, COL_NEEDLES_TOP)
	add_cone(sftTool, 0.74, 1.01, 0.1, 0.0, 7, arrCaps[2])
	sftTool.generate_normals()
	var matTree := StandardMaterial3D.new()
	matTree.vertex_color_use_as_albedo = true
	matTree.roughness = 0.9
	sftTool.set_material(matTree)
	return sftTool.commit()


## One tier: a cone, or a tapering trunk, about the middle.
static func add_cone(sftTool: SurfaceTool, fltY0: float, fltY1: float, fltR0: float, fltR1: float, intSides: int, colTier: Color) -> void:
	sftTool.set_color(colTier)
	for intI: int in intSides:
		var fltA0 := TAU * float(intI) / float(intSides)
		var fltA1 := TAU * float(intI + 1) / float(intSides)
		var vc3P0 := Vector3(cos(fltA0) * fltR0, fltY0, sin(fltA0) * fltR0)
		var vc3P1 := Vector3(cos(fltA1) * fltR0, fltY0, sin(fltA1) * fltR0)
		var vc3Q0 := Vector3(cos(fltA0) * fltR1, fltY1, sin(fltA0) * fltR1)
		var vc3Q1 := Vector3(cos(fltA1) * fltR1, fltY1, sin(fltA1) * fltR1)
		sftTool.add_vertex(vc3P0)
		sftTool.add_vertex(vc3Q0)
		sftTool.add_vertex(vc3P1)
		if fltR1 > 0.0:
			sftTool.add_vertex(vc3P1)
			sftTool.add_vertex(vc3Q0)
			sftTool.add_vertex(vc3Q1)
