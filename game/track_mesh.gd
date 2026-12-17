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

	var arrBallast := _new_surface()
	_sweep(arrBallast, arrFrames, ARR_BALLAST, 0.0, -objTrack.fltBallastDrop, false, 1.5)
	_commit(mshTrack, arrBallast, matBallast)

	var arrSleeper := _new_surface()
	var fltSleeper := ceilf(fltS0 / FLT_SLEEPER_SPACING) * FLT_SLEEPER_SPACING
	var fltSpan := (fltS1 - fltS0) / float(intCount)
	while fltSleeper < fltS1:
		if objTrack.has_sleeper(fltSleeper):
			# Between the two nearest cross-sections (a few mm off the true curve at most).
			var fltF := (fltSleeper - fltS0) / fltSpan
			var intF := clampi(floori(fltF), 0, intCount - 1)
			var arrF0: Array = arrFrames[intF]
			var arrF1: Array = arrFrames[intF + 1]
			var fltT := fltF - float(intF)
			var vc3Pos := (arrF0[0] as Vector3).lerp(arrF1[0], fltT)
			var vc3Right := (arrF0[1] as Vector3).lerp(arrF1[1], fltT).normalized()
			var vc3Fwd := (arrF0[2] as Vector3).lerp(arrF1[2], fltT).normalized()
			_box(arrSleeper, vc3Pos + Vector3.UP * (FLT_SLEEPER_TOP - 0.07), vc3Right, vc3Fwd, Vector3(1.3, 0.07, 0.12))
		fltSleeper += FLT_SLEEPER_SPACING
	if bolBuffer and fltS0 <= 0.0:
		var arrF := _frame(objTrack, 0.0, vc3Shift)
		_buffer(arrSleeper, arrF[0], arrF[1], arrF[2])
	if bolBufferEnd:
		var arrF := _frame(objTrack, fltS1, vc3Shift)
		_buffer(arrSleeper, arrF[0], -(arrF[1] as Vector3), -(arrF[2] as Vector3))
	_commit(mshTrack, arrSleeper, matSleeper)

	var arrRail := _new_surface()
	for fltSide: float in [-1.0, 1.0]:
		_sweep(arrRail, arrFrames, ARR_RAIL, FLT_RAIL_OFFSET * fltSide, FLT_SLEEPER_TOP, true, 0.2)
	_commit(mshTrack, arrRail, matRail)
	return mshTrack


## Empty surface arrays: [vertices, normals, uvs] (packed arrays, appended to in place).
static func _new_surface() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]


## Adds a surface to the mesh from _new_surface() arrays (none if they are empty).
static func _commit(mshTrack: ArrayMesh, arrSurface: Array, matSurface: Material) -> void:
	var vc3Verts: PackedVector3Array = arrSurface[0]
	if vc3Verts.is_empty():
		return
	var arrMesh := []
	arrMesh.resize(Mesh.ARRAY_MAX)
	arrMesh[Mesh.ARRAY_VERTEX] = vc3Verts
	arrMesh[Mesh.ARRAY_NORMAL] = arrSurface[1]
	arrMesh[Mesh.ARRAY_TEX_UV] = arrSurface[2]
	mshTrack.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrMesh)
	mshTrack.surface_set_material(mshTrack.get_surface_count() - 1, matSurface)


## A buffer stop at the end of a track: vc3Fwd points along the track away from the end.
static func _buffer(arrSurface: Array, vc3At: Vector3, vc3Right: Vector3, vc3Fwd: Vector3) -> void:
	var vc3Base := vc3At + vc3Fwd * 0.6
	_box(arrSurface, vc3Base + Vector3.UP * 1.05, vc3Right, vc3Fwd, Vector3(1.6, 0.25, 0.3)) # Beam.
	for fltSide: float in [-1.0, 1.0]:
		_box(arrSurface, vc3Base + vc3Right * (FLT_RAIL_OFFSET * fltSide) + Vector3.UP * 0.75, vc3Right, vc3Fwd, Vector3(0.12, 0.45, 0.12))
		_box(arrSurface, vc3Base + vc3Right * (FLT_RAIL_OFFSET * fltSide) + Vector3.UP * 0.75 - vc3Fwd * 1.2, vc3Right, vc3Fwd + Vector3.UP * 0.8, Vector3(0.1, 0.1, 0.9)) # Strut.


static func _frame(objTrack: RailTrack, fltS: float, vc3Shift: Vector3) -> Array:
	var vc3Fwd := objTrack.sample_forward(fltS)
	var vc3Right := vc3Fwd.cross(Vector3.UP).normalized()
	return [objTrack.sample_point(fltS) - vc3Shift, vc3Right, vc3Fwd, fltS]


## Sweeps a cross-section (left to right over the top, clockwise) along the frames, with flat
## faces. fltAcross / fltUp shift it sideways and up; bolClosed joins the last point to the
## first; fltUvScale is metres per texture repeat.
static func _sweep(arrSurface: Array, arrFrames: Array, arrShape: Array[Vector2], fltAcross: float, fltUp: float, bolClosed: bool, fltUvScale: float) -> void:
	var vc3Verts: PackedVector3Array = arrSurface[0]
	var vc3Normals: PackedVector3Array = arrSurface[1]
	var vc2Uvs: PackedVector2Array = arrSurface[2]
	var intEdges := arrShape.size() if bolClosed else arrShape.size() - 1
	var intFrames := arrFrames.size()
	# Per frame: position, right and v, unpacked once.
	var vc3Pos := PackedVector3Array()
	var vc3Right := PackedVector3Array()
	var fltV := PackedFloat32Array()
	vc3Pos.resize(intFrames)
	vc3Right.resize(intFrames)
	fltV.resize(intFrames)
	for intI: int in intFrames:
		var arrF: Array = arrFrames[intI]
		vc3Pos[intI] = arrF[0]
		vc3Right[intI] = arrF[1]
		fltV[intI] = float(arrF[3]) / fltUvScale
	var intStart := vc3Verts.size()
	var intAdd := intEdges * (intFrames - 1) * 6
	vc3Verts.resize(intStart + intAdd)
	vc3Normals.resize(intStart + intAdd)
	vc2Uvs.resize(intStart + intAdd)
	var intW := intStart
	for intE: int in intEdges:
		var vc2A := arrShape[intE] + Vector2(fltAcross, fltUp)
		var vc2B := arrShape[(intE + 1) % arrShape.size()] + Vector2(fltAcross, fltUp)
		var vc2Edge := vc2B - vc2A
		var vc2Out := Vector2(-vc2Edge.y, vc2Edge.x).normalized() # Outward, for a clockwise shape.
		var fltUA := vc2A.x / fltUvScale
		var fltUB := vc2B.x / fltUvScale
		for intI: int in intFrames - 1:
			var vc3R0 := vc3Right[intI]
			var vc3R1 := vc3Right[intI + 1]
			var vc3A0 := vc3Pos[intI] + vc3R0 * vc2A.x + Vector3.UP * vc2A.y
			var vc3B0 := vc3Pos[intI] + vc3R0 * vc2B.x + Vector3.UP * vc2B.y
			var vc3A1 := vc3Pos[intI + 1] + vc3R1 * vc2A.x + Vector3.UP * vc2A.y
			var vc3B1 := vc3Pos[intI + 1] + vc3R1 * vc2B.x + Vector3.UP * vc2B.y
			var vc3N0 := vc3R0 * vc2Out.x + Vector3.UP * vc2Out.y
			var vc3N1 := vc3R1 * vc2Out.x + Vector3.UP * vc2Out.y
			var vc2UvA0 := Vector2(fltUA, fltV[intI])
			var vc2UvB0 := Vector2(fltUB, fltV[intI])
			var vc2UvA1 := Vector2(fltUA, fltV[intI + 1])
			var vc2UvB1 := Vector2(fltUB, fltV[intI + 1])
			intW = _tri_at(vc3Verts, vc3Normals, vc2Uvs, intW, vc3A0, vc3B0, vc3A1, vc3N0, vc3N0, vc3N1, vc2UvA0, vc2UvB0, vc2UvA1)
			intW = _tri_at(vc3Verts, vc3Normals, vc2Uvs, intW, vc3B0, vc3B1, vc3A1, vc3N0, vc3N1, vc3N1, vc2UvB0, vc2UvB1, vc2UvA1)


## A box (no bottom) with half sizes vc3Half along right, up and forward.
static func _box(arrSurface: Array, vc3Centre: Vector3, vc3Right: Vector3, vc3Fwd: Vector3, vc3Half: Vector3) -> void:
	var vc3Verts: PackedVector3Array = arrSurface[0]
	var vc3Normals: PackedVector3Array = arrSurface[1]
	var vc2Uvs: PackedVector2Array = arrSurface[2]
	var intW := vc3Verts.size()
	vc3Verts.resize(intW + 30)
	vc3Normals.resize(intW + 30)
	vc2Uvs.resize(intW + 30)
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
		intW = _tri_at(vc3Verts, vc3Normals, vc2Uvs, intW, vc3C - vc3A - vc3B, vc3C + vc3A - vc3B, vc3C - vc3A + vc3B,
				vc3Normal, vc3Normal, vc3Normal, Vector2(0, 0), Vector2(1, 0), Vector2(0, 1))
		intW = _tri_at(vc3Verts, vc3Normals, vc2Uvs, intW, vc3C + vc3A - vc3B, vc3C + vc3A + vc3B, vc3C - vc3A + vc3B,
				vc3Normal, vc3Normal, vc3Normal, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))


## Writes one triangle at intW (the arrays are already sized), turned so its front
## (clockwise, as Godot draws) faces along the normals. Returns the next write index.
static func _tri_at(vc3Verts: PackedVector3Array, vc3Normals: PackedVector3Array, vc2Uvs: PackedVector2Array, intW: int,
		vc3P0: Vector3, vc3P1: Vector3, vc3P2: Vector3, vc3N0: Vector3, vc3N1: Vector3, vc3N2: Vector3,
		vc2Uv0: Vector2, vc2Uv1: Vector2, vc2Uv2: Vector2) -> int:
	vc3Verts[intW] = vc3P0
	vc3Normals[intW] = vc3N0
	vc2Uvs[intW] = vc2Uv0
	if (vc3P1 - vc3P0).cross(vc3P2 - vc3P0).dot(vc3N0 + vc3N1 + vc3N2) > 0.0:
		vc3Verts[intW + 1] = vc3P2
		vc3Normals[intW + 1] = vc3N2
		vc2Uvs[intW + 1] = vc2Uv2
		vc3Verts[intW + 2] = vc3P1
		vc3Normals[intW + 2] = vc3N1
		vc2Uvs[intW + 2] = vc2Uv1
	else:
		vc3Verts[intW + 1] = vc3P1
		vc3Normals[intW + 1] = vc3N1
		vc2Uvs[intW + 1] = vc2Uv1
		vc3Verts[intW + 2] = vc3P2
		vc3Normals[intW + 2] = vc3N2
		vc2Uvs[intW + 2] = vc2Uv2
	return intW + 3
