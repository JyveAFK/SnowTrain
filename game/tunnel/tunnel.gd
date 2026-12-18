class_name Tunnel
extends Node3D
## One railway tunnel, drawn: the lining of the bore (a horseshoe of dark stone swept along
## the line between the portals, facing in, with a floor under the ballast) and a portal at
## each end (TunnelPortal: the ModelOverride id "tunnel/portal", and the cut in the ground
## over the mouth). The mountain over it is the terrain's own ground (the route leaves it
## whole, see RailRoute).
##
## The lining goes up FLT_PIECE metres a frame (a long tunnel in one go stalled a frame).
##
## Drop it in: you don't; the Railway makes one for each tunnel near the train. Like the
## track chunks, its children are placed relative to `vc2At` (world x, z of its middle) and
## the node itself is put there in scene space, so it follows the floating origin.

## The bore: half width of the walls, height of the wall tops above the bed (the arch springs
## from there), the arch radius (its crown is at FLT_WALL_TOP + FLT_HALF_WIDTH) and the floor
## under the ballast (m above the bed).
const FLT_HALF_WIDTH := 3.0
const FLT_WALL_TOP := 3.2
const FLT_FLOOR := -0.25
const FLT_SAMPLE := 2.5 # m between cross-sections.
const FLT_PIECE := 100.0 # m of lining built a frame.
const INT_ARCH_STEPS := 12
## How far the lining reaches past each portal into the cutting (under the portal model).
const FLT_LINING_PAST := 0.6
const COL_WALL := Color(0.33, 0.31, 0.3)
const COL_ARCH := Color(0.27, 0.26, 0.26)
const COL_FLOOR := Color(0.22, 0.21, 0.2)

var objTunnel: RailTunnel
## World x, z of the tunnel's middle; the node is placed here (in scene space).
var vc2At := Vector2.ZERO

static var _matLining: StandardMaterial3D

var _objRoute: RailRoute
var _fltBuiltTo := INF # Lining built up to here (m along the line); INF once done.


## Lays the tunnel out for objNewTunnel on objRoute.
func build(objRoute: RailRoute, objNewTunnel: RailTunnel) -> void:
	objTunnel = objNewTunnel
	name = "Tunnel%d" % objTunnel.intIndex
	var vc3Mid := objRoute.sample_point((objTunnel.fltFrom + objTunnel.fltTo) * 0.5)
	vc2At = Vector2(vc3Mid.x, vc3Mid.z)
	_objRoute = objRoute
	_fltBuiltTo = objTunnel.fltFrom - FLT_LINING_PAST
	build_lining_piece()
	set_process(true)
	for intEnd: int in 2:
		var fltS := objTunnel.fltFrom if intEnd == 0 else objTunnel.fltTo
		var vc3Fwd := objRoute.sample_forward(fltS)
		var vc3Flat := Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized()
		# -Z into the hill: forwards at the near portal, backwards at the far one.
		var vc3In := vc3Flat if intEnd == 0 else -vc3Flat
		var nodPortal := TunnelPortal.new()
		nodPortal.name = "PortalNear" if intEnd == 0 else "PortalFar"
		nodPortal.transform = Transform3D(Basis.looking_at(vc3In, Vector3.UP), objRoute.sample_point(fltS) - Vector3(vc2At.x, 0.0, vc2At.y))
		add_child(nodPortal)
		nodPortal.add_model()


func _process(_fltDelta: float) -> void:
	if not build_lining_piece():
		set_process(false)


## Adds the next FLT_PIECE metres of lining. False once it's all built.
func build_lining_piece() -> bool:
	var fltEnd := objTunnel.fltTo + FLT_LINING_PAST
	if _fltBuiltTo >= fltEnd:
		return false
	var fltTo := minf(_fltBuiltTo + FLT_PIECE, fltEnd)
	if fltEnd - fltTo < FLT_PIECE * 0.3:
		fltTo = fltEnd # No sliver at the end.
	var mshLining := MeshInstance3D.new()
	mshLining.name = "Lining"
	mshLining.mesh = _lining_mesh(_objRoute, _fltBuiltTo, fltTo)
	# Shadows from both faces, so the sun never lights the inside through the hill.
	mshLining.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mshLining)
	_fltBuiltTo = fltTo
	return fltTo < fltEnd


## The bore's lining from fltS0 to fltS1: walls, arch and floor swept along the line, facing in.
func _lining_mesh(objRoute: RailRoute, fltS0: float, fltS1: float) -> ArrayMesh:
	var arrShape: Array[Vector2] = [Vector2(FLT_HALF_WIDTH, FLT_FLOOR), Vector2(FLT_HALF_WIDTH, FLT_WALL_TOP)]
	for intI: int in range(1, INT_ARCH_STEPS):
		var fltA := PI * float(intI) / float(INT_ARCH_STEPS)
		arrShape.append(Vector2(cos(fltA) * FLT_HALF_WIDTH, FLT_WALL_TOP + sin(fltA) * FLT_HALF_WIDTH))
	arrShape.append(Vector2(-FLT_HALF_WIDTH, FLT_WALL_TOP))
	arrShape.append(Vector2(-FLT_HALF_WIDTH, FLT_FLOOR))
	# Closed round through the floor.
	var vc3Verts := PackedVector3Array()
	var vc3Normals := PackedVector3Array()
	var colColours := PackedColorArray()
	var vc3Shift := Vector3(vc2At.x, 0.0, vc2At.y)
	var intCount := maxi(ceili((fltS1 - fltS0) / FLT_SAMPLE), 1)
	var arrRings: Array[PackedVector3Array] = []
	var arrRights: Array[Vector3] = []
	for intI: int in intCount + 1:
		var fltS := lerpf(fltS0, fltS1, float(intI) / float(intCount))
		var vc3Fwd := objRoute.sample_forward(fltS)
		var vc3Right := vc3Fwd.cross(Vector3.UP).normalized()
		var vc3P := objRoute.sample_point(fltS) - vc3Shift
		var arrRing := PackedVector3Array()
		for vc2Q: Vector2 in arrShape:
			arrRing.append(vc3P + vc3Right * vc2Q.x + Vector3.UP * vc2Q.y)
		arrRings.append(arrRing)
		arrRights.append(vc3Right)
	var intEdges := arrShape.size()
	for intI: int in intCount:
		for intE: int in intEdges:
			var intNext := (intE + 1) % intEdges
			var vc2Edge := arrShape[intNext] - arrShape[intE]
			# The shape runs clockwise seen from behind (right wall up, over, left wall down,
			# floor back): inwards is the edge turned a quarter one way.
			var vc2In := Vector2(-vc2Edge.y, vc2Edge.x).normalized()
			var vc3Normal := (arrRights[intI] * vc2In.x + Vector3.UP * vc2In.y).normalized()
			var colFace := COL_FLOOR if intE == intEdges - 1 else (COL_WALL if absf(vc2Edge.x) < 0.01 else COL_ARCH)
			var vc3A := arrRings[intI][intE]
			var vc3B := arrRings[intI][intNext]
			var vc3C := arrRings[intI + 1][intNext]
			var vc3D := arrRings[intI + 1][intE]
			# Two triangles, wound so they face vc3Normal (Godot: clockwise seen from the front).
			if (vc3B - vc3A).cross(vc3C - vc3A).dot(vc3Normal) > 0.0:
				vc3Verts.append_array([vc3A, vc3C, vc3B, vc3A, vc3D, vc3C])
			else:
				vc3Verts.append_array([vc3A, vc3B, vc3C, vc3A, vc3C, vc3D])
			for intK: int in 6:
				vc3Normals.append(vc3Normal)
				colColours.append(colFace)
	var arrMesh := []
	arrMesh.resize(Mesh.ARRAY_MAX)
	arrMesh[Mesh.ARRAY_VERTEX] = vc3Verts
	arrMesh[Mesh.ARRAY_NORMAL] = vc3Normals
	arrMesh[Mesh.ARRAY_COLOR] = colColours
	var mshNew := ArrayMesh.new()
	mshNew.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
	mshNew.surface_set_material(0, _material())
	return mshNew


static func _material() -> StandardMaterial3D:
	if _matLining == null:
		_matLining = StandardMaterial3D.new()
		_matLining.vertex_color_use_as_albedo = true
		_matLining.roughness = 0.95
	return _matLining
