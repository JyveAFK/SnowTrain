class_name TrackMesh
extends RefCounted
## Builds one chunk of track (a stretch of the main line or of a branch, any RailTrack) as a mesh with three surfaces:
## ballast, sleepers and two rails, swept along the line every FLT_SAMPLE metres.
## Heights are relative to the route's bed (the levelled ground sits RailRoute.fltFormationDrop
## below it): the ballast's shoulders dip under the ground at their edges, sleepers sit on
## the ballast and the rail tops are FLT_RAIL_TOP above the bed.
##
## Drop it in: you don't; the Railway node calls build() for each chunk. Vertices are made
## relative to vc2At (world x, z of the chunk's own origin) so they stay precise far from
## the world origin; place the chunk there.

const FLT_SAMPLE := 2.5 # m between cross-sections.
const FLT_SLEEPER_SPACING := 0.65 # m
const FLT_SLEEPER_TOP := 0.44 # m above the bed.
const FLT_RAIL_TOP := 0.6 # m above the bed (where the wheels run).
const FLT_RAIL_OFFSET := 0.7535 # m from the centre line to each rail's centre (1435 mm gauge).

## Ballast cross-section (metres across, metres up from the bed), left to right over the top.
## Past the ballast's foot a gravel shoulder runs out to about 4 m each side, a little above
## the levelled ground (RailRoute.fltFormationDrop, 0.3 m below the bed), then dips under it,
## so it covers any raggedness where the ground mesh meets the track.
const ARR_BALLAST: Array[Vector2] = [Vector2(-4.5, -0.6), Vector2(-3.9, -0.22), Vector2(-2.6, -0.15), Vector2(-1.75, 0.3), Vector2(-1.4, 0.33),
		Vector2(1.4, 0.33), Vector2(1.75, 0.3), Vector2(2.6, -0.15), Vector2(3.9, -0.22), Vector2(4.5, -0.6)]
## Rail cross-section (flat-bottom rail), clockwise from the left of the foot, up from the
## sleeper top. Closed.
const ARR_RAIL: Array[Vector2] = [Vector2(-0.07, 0.0), Vector2(-0.07, 0.015), Vector2(-0.012, 0.035), Vector2(-0.012, 0.115),
		Vector2(-0.034, 0.128), Vector2(-0.034, 0.16), Vector2(0.034, 0.16), Vector2(0.034, 0.128), Vector2(0.012, 0.115),
		Vector2(0.012, 0.035), Vector2(0.07, 0.015), Vector2(0.07, 0.0)]


## Builds the track from fltS0 to fltS1 (m along it). bolBuffer adds a buffer stop at the
## start of the track (distance 0), bolBufferEnd one at fltS1 (the end of a siding). The
## track's fltBallastDrop lowers its ballast and its has_sleeper() leaves sleepers out (a
## branch, where it overlaps the main line at the points).
static func build(objTrack: RailTrack, fltS0: float, fltS1: float, vc2At: Vector2, matBallast: Material, matSleeper: Material, matRail: Material, bolBuffer: bool, bolBufferEnd: bool = false) -> ArrayMesh:
	var vc3Shift := Vector3(vc2At.x, 0.0, vc2At.y)
	# Cross-section frames: [position on the bed, right, forward, distance].
	var arrFrames: Array = []
	var intCount := maxi(ceili((fltS1 - fltS0) / FLT_SAMPLE), 1)
	for intI: int in intCount + 1:
		var fltSample := lerpf(fltS0, fltS1, float(intI) / float(intCount))
		arrFrames.append(_frame(objTrack, fltSample, vc3Shift))
	var mshTrack := ArrayMesh.new()

	var stBallast := SurfaceTool.new()
	stBallast.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sweep(stBallast, arrFrames, ARR_BALLAST, 0.0, -objTrack.fltBallastDrop, false, 1.5)
	stBallast.set_material(matBallast)
	stBallast.commit(mshTrack)

	var stSleeper := SurfaceTool.new()
	stSleeper.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fltSleeper := ceilf(fltS0 / FLT_SLEEPER_SPACING) * FLT_SLEEPER_SPACING
	while fltSleeper < fltS1:
		if objTrack.has_sleeper(fltSleeper):
			var arrF := _frame(objTrack, fltSleeper, vc3Shift)
			var vc3Centre: Vector3 = arrF[0] + Vector3.UP * (FLT_SLEEPER_TOP - 0.07)
			_box(stSleeper, vc3Centre, arrF[1], arrF[2], Vector3(1.3, 0.07, 0.12))
		fltSleeper += FLT_SLEEPER_SPACING
	if bolBuffer and fltS0 <= 0.0:
		var arrF := _frame(objTrack, 0.0, vc3Shift)
		_buffer(stSleeper, arrF[0], arrF[1], arrF[2])
	if bolBufferEnd:
		var arrF := _frame(objTrack, fltS1, vc3Shift)
		_buffer(stSleeper, arrF[0], -(arrF[1] as Vector3), -(arrF[2] as Vector3))
	stSleeper.set_material(matSleeper)
	stSleeper.commit(mshTrack)

	var stRail := SurfaceTool.new()
	stRail.begin(Mesh.PRIMITIVE_TRIANGLES)
	for fltSide: float in [-1.0, 1.0]:
		_sweep(stRail, arrFrames, ARR_RAIL, FLT_RAIL_OFFSET * fltSide, FLT_SLEEPER_TOP, true, 0.2)
	stRail.set_material(matRail)
	stRail.commit(mshTrack)
	return mshTrack


## A buffer stop at the end of a track: vc3Fwd points along the track away from the end.
static func _buffer(stTool: SurfaceTool, vc3At: Vector3, vc3Right: Vector3, vc3Fwd: Vector3) -> void:
	var vc3Base := vc3At + vc3Fwd * 0.6
	_box(stTool, vc3Base + Vector3.UP * 1.05, vc3Right, vc3Fwd, Vector3(1.6, 0.25, 0.3)) # Beam.
	for fltSide: float in [-1.0, 1.0]:
		_box(stTool, vc3Base + vc3Right * (FLT_RAIL_OFFSET * fltSide) + Vector3.UP * 0.75, vc3Right, vc3Fwd, Vector3(0.12, 0.45, 0.12))
		_box(stTool, vc3Base + vc3Right * (FLT_RAIL_OFFSET * fltSide) + Vector3.UP * 0.75 - vc3Fwd * 1.2, vc3Right, vc3Fwd + Vector3.UP * 0.8, Vector3(0.1, 0.1, 0.9)) # Strut.


static func _frame(objTrack: RailTrack, fltS: float, vc3Shift: Vector3) -> Array:
	var vc3Fwd := objTrack.sample_forward(fltS)
	var vc3Right := vc3Fwd.cross(Vector3.UP).normalized()
	return [objTrack.sample_point(fltS) - vc3Shift, vc3Right, vc3Fwd, fltS]


## Sweeps a cross-section (left to right over the top, clockwise) along the frames, with flat
## faces. fltAcross / fltUp shift it sideways and up; bolClosed joins the last point to the
## first; fltUvScale is metres per texture repeat.
static func _sweep(stTool: SurfaceTool, arrFrames: Array, arrShape: Array[Vector2], fltAcross: float, fltUp: float, bolClosed: bool, fltUvScale: float) -> void:
	var intEdges := arrShape.size() if bolClosed else arrShape.size() - 1
	for intE: int in intEdges:
		var vc2A := arrShape[intE] + Vector2(fltAcross, fltUp)
		var vc2B := arrShape[(intE + 1) % arrShape.size()] + Vector2(fltAcross, fltUp)
		var vc2Edge := vc2B - vc2A
		var vc2Out := Vector2(-vc2Edge.y, vc2Edge.x).normalized() # Outward, for a clockwise shape.
		for intI: int in arrFrames.size() - 1:
			var arrF0: Array = arrFrames[intI]
			var arrF1: Array = arrFrames[intI + 1]
			var vc3A0 := _at(arrF0, vc2A)
			var vc3B0 := _at(arrF0, vc2B)
			var vc3A1 := _at(arrF1, vc2A)
			var vc3B1 := _at(arrF1, vc2B)
			var vc3N0: Vector3 = (arrF0[1] as Vector3) * vc2Out.x + Vector3.UP * vc2Out.y
			var vc3N1: Vector3 = (arrF1[1] as Vector3) * vc2Out.x + Vector3.UP * vc2Out.y
			var fltV0: float = float(arrF0[3]) / fltUvScale
			var fltV1: float = float(arrF1[3]) / fltUvScale
			var vc2UvA0 := Vector2(vc2A.x / fltUvScale, fltV0)
			var vc2UvB0 := Vector2(vc2B.x / fltUvScale, fltV0)
			var vc2UvA1 := Vector2(vc2A.x / fltUvScale, fltV1)
			var vc2UvB1 := Vector2(vc2B.x / fltUvScale, fltV1)
			_tri(stTool, [vc3A0, vc3B0, vc3A1], [vc3N0, vc3N0, vc3N1], [vc2UvA0, vc2UvB0, vc2UvA1])
			_tri(stTool, [vc3B0, vc3B1, vc3A1], [vc3N0, vc3N1, vc3N1], [vc2UvB0, vc2UvB1, vc2UvA1])


static func _at(arrFrame: Array, vc2P: Vector2) -> Vector3:
	return (arrFrame[0] as Vector3) + (arrFrame[1] as Vector3) * vc2P.x + Vector3.UP * vc2P.y


## A box (no bottom) with half sizes vc3Half along right, up and forward.
static func _box(stTool: SurfaceTool, vc3Centre: Vector3, vc3Right: Vector3, vc3Fwd: Vector3, vc3Half: Vector3) -> void:
	var vc3R := vc3Right.normalized() * vc3Half.x
	var vc3F := vc3Fwd.normalized() * vc3Half.z
	var vc3U := vc3F.cross(vc3R).normalized() * vc3Half.y
	if vc3U.y < 0.0:
		vc3U = -vc3U
	for arrFace: Array in [[vc3U, vc3R, vc3F], [vc3R, vc3U, vc3F], [-vc3R, vc3U, vc3F], [vc3F, vc3R, vc3U], [-vc3F, vc3R, vc3U]]:
		var vc3N: Vector3 = arrFace[0]
		var vc3A: Vector3 = arrFace[1]
		var vc3B: Vector3 = arrFace[2]
		var vc3C := vc3Centre + vc3N
		var vc3Normal := vc3N.normalized()
		var arrNormals: Array[Vector3] = [vc3Normal, vc3Normal, vc3Normal]
		var arrUv: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]
		_tri(stTool, [vc3C - vc3A - vc3B, vc3C + vc3A - vc3B, vc3C - vc3A + vc3B], arrNormals, arrUv)
		_tri(stTool, [vc3C + vc3A - vc3B, vc3C + vc3A + vc3B, vc3C - vc3A + vc3B], arrNormals, [Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])


## Adds one triangle, turned so its front (clockwise, as Godot draws) faces along the normals.
static func _tri(stTool: SurfaceTool, arrP: Array, arrN: Array, arrUv: Array) -> void:
	var vc3P0: Vector3 = arrP[0]
	var vc3P1: Vector3 = arrP[1]
	var vc3P2: Vector3 = arrP[2]
	var vc3Avg: Vector3 = (arrN[0] as Vector3) + (arrN[1] as Vector3) + (arrN[2] as Vector3)
	var arrOrder: Array[int] = [0, 1, 2]
	if (vc3P1 - vc3P0).cross(vc3P2 - vc3P0).dot(vc3Avg) > 0.0:
		arrOrder = [0, 2, 1]
	for intK: int in arrOrder:
		stTool.set_normal(arrN[intK])
		stTool.set_uv(arrUv[intK])
		stTool.add_vertex(arrP[intK])
