extends SceneTree
## Builds the placeholder decorations and seasonal parcels (SeasonProps) in
## game/season/placeholders/ from simple shapes, each merged into one mesh (and one more for
## what glows). The game makes them by id through ModelOverride (res://model_placeholders.cfg),
## so your own models in user_models/ replace them.
##
## The contract for each: metres, origin at the base in the middle, -Z the front.
## - decor/fir_tree (about 3 m tall), snowman, flower_tub, lamb, sunflowers, hay_bale, pumpkins,
##   sheaf: about 1.2 m across at most, to stand on a platform or in a front yard. The fir and the
##   sheaf also stand by the clock tower, larger; decor/maypole (7 m) only there.
## - decor/lights, bunting, lanterns: strung along X between two platform lamps, 17 m apart
##   (SeasonProps.FLT_GARLAND), the origin at platform level under the middle.
## - cargo/*: a parcel a porter can carry, about 0.7 m across.
## Re-running this overwrites the scenes.
## godot --headless --path . -s tools/build_decor.gd

const STR_FOLDER := "res://game/season/placeholders/"
const COL_WOOD := Color(0.5, 0.35, 0.22)
const COL_PALE_WOOD := Color(0.72, 0.56, 0.36)
const COL_NEEDLES := Color(0.13, 0.32, 0.2)
const COL_LEAF := Color(0.36, 0.56, 0.22)
const COL_SNOW := Color(0.95, 0.97, 1.0)
const COL_BLACK := Color(0.08, 0.08, 0.09)
const COL_ORANGE := Color(0.95, 0.52, 0.12)
const COL_GOLD := Color(1.0, 0.82, 0.3)
const COL_STRAW := Color(0.88, 0.74, 0.4)
const COL_CREAM := Color(0.97, 0.93, 0.82)
const COL_BLUE := Color(0.25, 0.45, 0.8)
const COL_PINK := Color(0.96, 0.7, 0.8)
const COL_SACK := Color(0.7, 0.58, 0.4)
const COL_WARM := Color(1.0, 0.85, 0.5)

var _dicParts := {} # glows (bool) -> [vertices, normals, colours, indices]
var _intErrors := 0
var _rngShape := RandomNumberGenerator.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	_rngShape.seed = 9
	_fir(3.0, true)
	_save("fir_tree")
	_snowman()
	_save("snowman")
	_flower_tub()
	_save("flower_tub")
	_lamb()
	_save("lamb")
	_sunflowers()
	_save("sunflowers")
	_cylinder(0.6, 0.6, 1.2, Vector3(0, 0.6, 0), COL_STRAW, Vector3(0, 0, 90))
	for fltX: float in [-0.35, 0.35]:
		_cylinder(0.61, 0.61, 0.04, Vector3(fltX, 0.6, 0), COL_WOOD, Vector3(0, 0, 90))
	_save("hay_bale")
	_pumpkin(Vector3(-0.25, 0, 0), 0.34)
	_pumpkin(Vector3(0.36, 0, 0.1), 0.25)
	_pumpkin(Vector3(0.1, 0, -0.36), 0.18)
	_save("pumpkins")
	_sheaf()
	_save("sheaf")
	_maypole()
	_save("maypole")
	_garland("lights")
	_save("lights")
	_garland("bunting")
	_save("bunting")
	_garland("lanterns")
	_save("lanterns")
	_cargo()
	quit(1 if _intErrors > 0 else 0)


# ---------------------------------------------------------------- decorations

func _fir(fltTall: float, bolLit: bool) -> void:
	_cylinder(fltTall * 0.03, fltTall * 0.03, fltTall * 0.2, Vector3(0, fltTall * 0.1, 0), COL_WOOD)
	for intI: int in 3:
		var fltF := float(intI) / 3.0
		_cylinder(0.0, fltTall * lerpf(0.2, 0.09, fltF), fltTall * 0.4, Vector3(0, fltTall * (0.35 + 0.22 * float(intI)), 0), COL_NEEDLES.lightened(fltF * 0.15))
	if not bolLit:
		return
	var arrBulbs: Array[Color] = [COL_WARM, COL_BLUE.lightened(0.3), COL_CREAM, COL_ORANGE]
	for intI: int in 18:
		var fltF := (float(intI) + 0.5) / 18.0
		# Round the tiers from the bottom up, on the edge of the cone they are on.
		var fltY := fltTall * lerpf(0.2, 0.92, fltF)
		var intTier := clampi(floori((fltY / fltTall - 0.15) / 0.22), 0, 2)
		var fltWide := lerpf(0.2, 0.09, float(intTier) / 3.0) * (1.0 - (fltY / fltTall - 0.15 - 0.22 * float(intTier)) / 0.4)
		_ball(0.05, Vector3(cos(float(intI) * 2.4) * fltTall * fltWide, fltY, sin(float(intI) * 2.4) * fltTall * fltWide), arrBulbs[intI % 4], true)
	_ball(0.11, Vector3(0, fltTall, 0), COL_GOLD, true)


func _snowman() -> void:
	_ball(0.42, Vector3(0, 0.36, 0), COL_SNOW)
	_ball(0.31, Vector3(0, 0.93, 0), COL_SNOW)
	_ball(0.21, Vector3(0, 1.36, 0), COL_SNOW)
	_cylinder(0.0, 0.04, 0.22, Vector3(0, 1.36, -0.29), COL_ORANGE, Vector3(-90, 0, 0))
	for fltX: float in [-0.08, 0.08]:
		_ball(0.028, Vector3(fltX, 1.43, -0.185), COL_BLACK)
	for fltY: float in [0.82, 0.96, 1.08]:
		_ball(0.03, Vector3(0, fltY, -0.3), COL_BLACK)
	_cylinder(0.24, 0.24, 0.03, Vector3(0, 1.54, 0), COL_BLACK)
	_cylinder(0.15, 0.15, 0.24, Vector3(0, 1.66, 0), COL_BLACK)
	_cylinder(0.24, 0.24, 0.09, Vector3(0, 1.18, 0), COL_BLUE)
	for fltSide: float in [-1.0, 1.0]:
		_cylinder(0.015, 0.02, 0.55, Vector3(fltSide * 0.48, 1.08, 0), COL_WOOD, Vector3(0, 0, -fltSide * 60.0))


func _flower_tub() -> void:
	_cylinder(0.36, 0.28, 0.42, Vector3(0, 0.21, 0), COL_WOOD)
	_cylinder(0.33, 0.33, 0.04, Vector3(0, 0.42, 0), Color(0.24, 0.17, 0.12))
	_flowers(16, 0.28, 0.42, [COL_GOLD, COL_CREAM, COL_PINK])


func _flowers(intCount: int, fltWide: float, fltBase: float, arrColours: Array[Color]) -> void:
	for intI: int in intCount:
		var fltR := fltWide * sqrt((float(intI) + 0.5) / float(intCount))
		var vc3At := Vector3(cos(float(intI) * 2.4) * fltR, fltBase, sin(float(intI) * 2.4) * fltR)
		var fltTall := _rngShape.randf_range(0.16, 0.3)
		_cylinder(0.012, 0.012, fltTall, vc3At + Vector3.UP * fltTall * 0.5, COL_LEAF)
		_ball(0.06, vc3At + Vector3.UP * fltTall, arrColours[intI % arrColours.size()])


func _lamb() -> void:
	_ball(0.3, Vector3(0, 0.5, 0.05), COL_CREAM, false, Vector3(0.85, 0.8, 1.2))
	_ball(0.14, Vector3(0, 0.74, -0.36), COL_BLACK.lightened(0.1), false, Vector3(0.8, 0.95, 1.2))
	_ball(0.11, Vector3(0, 0.86, -0.29), COL_CREAM)
	for fltX: float in [-0.12, 0.12]:
		_box(Vector3(0.12, 0.04, 0.06), Vector3(fltX * 1.2, 0.79, -0.3), COL_BLACK.lightened(0.1))
		for fltZ: float in [-0.18, 0.28]:
			_cylinder(0.035, 0.035, 0.34, Vector3(fltX, 0.17, fltZ), COL_BLACK.lightened(0.1))


func _sunflowers() -> void:
	_box(Vector3(1.0, 0.32, 0.36), Vector3(0, 0.16, 0), COL_WOOD)
	for intI: int in 4:
		var fltX := -0.36 + 0.24 * float(intI)
		var fltTall := _rngShape.randf_range(1.0, 1.55)
		_cylinder(0.02, 0.025, fltTall, Vector3(fltX, 0.3 + fltTall * 0.5, 0), COL_LEAF)
		_ball(0.1, Vector3(fltX + 0.08, 0.3 + fltTall * 0.5, 0), COL_LEAF, false, Vector3(1.2, 0.3, 0.7))
		var vc3Head := Vector3(fltX, 0.3 + fltTall, -0.03)
		_cylinder(0.17, 0.17, 0.03, vc3Head, COL_GOLD, Vector3(75, 0, 0))
		_cylinder(0.08, 0.08, 0.05, vc3Head + Vector3(0, 0.003, -0.012), Color(0.3, 0.19, 0.1), Vector3(75, 0, 0))


func _pumpkin(vc3At: Vector3, fltR: float) -> void:
	for intI: int in 6: # Ribs.
		var fltA := TAU * float(intI) / 6.0
		_ball(fltR * 0.62, vc3At + Vector3(cos(fltA) * fltR * 0.42, fltR * 0.62, sin(fltA) * fltR * 0.42), COL_ORANGE.darkened(0.12 * float(intI % 2)))
	_cylinder(fltR * 0.08, fltR * 0.12, fltR * 0.4, vc3At + Vector3.UP * fltR * 1.35, Color(0.4, 0.42, 0.2))


func _sheaf() -> void:
	_cylinder(0.12, 0.34, 0.75, Vector3(0, 0.375, 0), COL_STRAW)
	_cylinder(0.15, 0.15, 0.09, Vector3(0, 0.74, 0), COL_WOOD)
	_cylinder(0.36, 0.12, 0.55, Vector3(0, 1.03, 0), COL_STRAW.lightened(0.15))
	_pumpkin(Vector3(0.42, 0, -0.22), 0.17)


func _maypole() -> void:
	_cylinder(0.07, 0.1, 7.0, Vector3(0, 3.5, 0), COL_CREAM)
	_ball(0.18, Vector3(0, 7.05, 0), COL_GOLD)
	_cylinder(0.55, 0.55, 0.14, Vector3(0, 6.3, 0), COL_LEAF)
	var arrRibbons: Array[Color] = [COL_BLUE, COL_CREAM, COL_GOLD, COL_PINK]
	for intI: int in 8:
		var fltA := TAU * float(intI) / 8.0
		var vc3Top := Vector3(cos(fltA) * 0.55, 6.3, sin(fltA) * 0.55)
		var vc3Foot := Vector3(cos(fltA) * 2.3, 0.7, sin(fltA) * 2.3)
		_rod(vc3Top, vc3Foot, 0.045, arrRibbons[intI % 4])


## Strung between two lamps, sagging a little.
func _garland(strWhat: String) -> void:
	const INT_PIECES := 20
	var fltHalf := SeasonProps.FLT_GARLAND * 0.5
	var arrFlags: Array[Color] = [COL_BLUE, COL_CREAM, COL_GOLD, COL_PINK]
	var arrBulbs: Array[Color] = [COL_WARM, COL_CREAM, COL_BLUE.lightened(0.3)]
	var arrPoints := PackedVector3Array()
	for intI: int in INT_PIECES + 1:
		var fltF := float(intI) / float(INT_PIECES) * 2.0 - 1.0
		arrPoints.append(Vector3(fltF * fltHalf, 2.65 + 0.4 * fltF * fltF, 0))
	for intI: int in INT_PIECES:
		_rod(arrPoints[intI], arrPoints[intI + 1], 0.012, COL_BLACK)
		var vc3Mid := (arrPoints[intI] + arrPoints[intI + 1]) * 0.5
		match strWhat:
			"lights":
				_ball(0.055, vc3Mid + Vector3.DOWN * 0.07, arrBulbs[intI % 3], true)
			"bunting":
				_flag(vc3Mid, arrFlags[intI % 4])
			"lanterns":
				if intI % 3 == 1:
					_ball(0.15, vc3Mid + Vector3.DOWN * 0.2, COL_ORANGE.lightened(0.15), true)
					_cylinder(0.07, 0.07, 0.04, vc3Mid + Vector3.DOWN * 0.05, COL_BLACK)


# ---------------------------------------------------------------- parcels

func _cargo() -> void:
	_cylinder(0.3, 0.3, 0.26, Vector3(0, 0.13, 0), COL_BLUE)
	_cylinder(0.31, 0.31, 0.07, Vector3(0, 0.28, 0), COL_CREAM)
	_save("cargo_mince_pies")
	_fir(1.25, false)
	_box(Vector3(0.34, 0.2, 0.34), Vector3(0, 0.1, 0), COL_PALE_WOOD)
	_save("cargo_fir_tree")
	_crate(0.3)
	_heap(COL_ORANGE, 0.085, 0.3)
	_save("cargo_oranges")
	_crate(0.16)
	for intI: int in 12:
		_ball(0.07, Vector3(-0.24 + 0.16 * float(intI % 4), 0.22, -0.15 + 0.15 * floorf(intI / 4.0)), COL_LEAF, false, Vector3(0.8, 1.4, 0.8))
	_save("cargo_seedlings")
	_cylinder(0.2, 0.14, 0.34, Vector3(0, 0.17, 0), COL_CREAM)
	_flowers(14, 0.17, 0.32, [COL_GOLD, COL_GOLD.lightened(0.4)])
	_save("cargo_daffodils")
	_crate(0.2)
	for intI: int in 5:
		var vc3At := Vector3(-0.2 + 0.2 * float(intI % 3), 0.24, -0.1 + 0.2 * floorf(intI / 3.0))
		_ball(0.085, vc3At, COL_GOLD)
		_ball(0.055, vc3At + Vector3(0, 0.11, -0.04), COL_GOLD.lightened(0.2))
		_ball(0.018, vc3At + Vector3(0, 0.11, -0.1), COL_ORANGE)
	_save("cargo_chicks")
	_crate(0.14)
	_heap(Color(0.82, 0.12, 0.16), 0.055, 0.14)
	_save("cargo_strawberries")
	_crate(0.2)
	for intI: int in 6:
		var vc3At := Vector3(-0.2 + 0.2 * float(intI % 3), 0.24, -0.1 + 0.2 * floorf(intI / 3.0))
		_cylinder(0.08, 0.08, 0.24, vc3At, Color(0.93, 0.62, 0.14))
		_cylinder(0.085, 0.085, 0.04, vc3At + Vector3.UP * 0.14, COL_CREAM)
	_save("cargo_honey")
	_box(Vector3(0.75, 0.42, 0.45), Vector3(0, 0.21, 0), COL_STRAW)
	for fltX: float in [-0.2, 0.2]:
		_box(Vector3(0.03, 0.43, 0.46), Vector3(fltX, 0.21, 0), COL_WOOD)
	_save("cargo_hay")
	_cylinder(0.34, 0.26, 0.3, Vector3(0, 0.15, 0), COL_PALE_WOOD)
	_pumpkin(Vector3(-0.12, 0.2, 0), 0.18)
	_pumpkin(Vector3(0.15, 0.22, 0.06), 0.14)
	_save("cargo_pumpkins")
	_ball(0.3, Vector3(0, 0.28, 0), COL_SACK, false, Vector3(1.0, 1.0, 0.85))
	_cylinder(0.14, 0.09, 0.12, Vector3(0, 0.6, 0), COL_SACK.darkened(0.15))
	for intI: int in 5:
		_ball(0.045, Vector3(-0.12 + 0.07 * float(intI), 0.03, -0.32), Color(0.4, 0.2, 0.1))
	_save("cargo_chestnuts")
	_cylinder(0.24, 0.24, 0.66, Vector3(0, 0.25, 0), COL_WOOD, Vector3(0, 0, 90))
	for fltX: float in [-0.24, 0.0, 0.24]:
		_cylinder(0.25, 0.25, 0.05, Vector3(fltX, 0.25, 0), COL_BLACK.lightened(0.15), Vector3(0, 0, 90))
	_save("cargo_cider")


## An open wooden crate.
func _crate(fltTall: float) -> void:
	_box(Vector3(0.7, 0.03, 0.5), Vector3(0, 0.015, 0), COL_PALE_WOOD)
	for fltSide: float in [-1.0, 1.0]:
		_box(Vector3(0.7, fltTall, 0.03), Vector3(0, fltTall * 0.5, fltSide * 0.235), COL_PALE_WOOD)
		_box(Vector3(0.03, fltTall, 0.5), Vector3(fltSide * 0.335, fltTall * 0.5, 0), COL_PALE_WOOD.darkened(0.1))


## Round fruit piled in a crate fltTop high.
func _heap(colFruit: Color, fltR: float, fltTop: float) -> void:
	var intAcross := floori(0.6 / (fltR * 2.0))
	var intDeep := floori(0.42 / (fltR * 2.0))
	for intZ: int in intDeep:
		for intX: int in intAcross:
			var vc3At := Vector3((float(intX) + 0.5 - float(intAcross) * 0.5) * fltR * 2.0, fltTop - fltR * 0.3, (float(intZ) + 0.5 - float(intDeep) * 0.5) * fltR * 2.0)
			_ball(fltR, vc3At + Vector3.UP * _rngShape.randf_range(0.0, fltR), colFruit.darkened(_rngShape.randf_range(0.0, 0.15)))


# ---------------------------------------------------------------- shapes

func _ball(fltR: float, vc3At: Vector3, colShape: Color, bolGlow: bool = false, vc3Squash: Vector3 = Vector3.ONE) -> void:
	var mshBall := SphereMesh.new()
	mshBall.radius = fltR
	mshBall.height = fltR * 2.0
	mshBall.radial_segments = 12 if fltR > 0.12 else 6
	mshBall.rings = 6 if fltR > 0.12 else 3
	_add(mshBall, Transform3D(Basis.from_scale(vc3Squash), vc3At), colShape, bolGlow)


func _cylinder(fltTop: float, fltBottom: float, fltTall: float, vc3At: Vector3, colShape: Color, vc3Turn: Vector3 = Vector3.ZERO) -> void:
	var mshCyl := CylinderMesh.new()
	mshCyl.top_radius = fltTop
	mshCyl.bottom_radius = fltBottom
	mshCyl.height = fltTall
	mshCyl.radial_segments = 12 if maxf(fltTop, fltBottom) > 0.1 else 5
	mshCyl.rings = 0
	_add(mshCyl, Transform3D(Basis.from_euler(vc3Turn * PI / 180.0), vc3At), colShape, false)


func _box(vc3Size: Vector3, vc3At: Vector3, colShape: Color) -> void:
	var mshBox := BoxMesh.new()
	mshBox.size = vc3Size
	_add(mshBox, Transform3D(Basis.IDENTITY, vc3At), colShape, false)


func _rod(vc3A: Vector3, vc3B: Vector3, fltR: float, colShape: Color) -> void:
	var mshRod := CylinderMesh.new()
	mshRod.top_radius = fltR
	mshRod.bottom_radius = fltR
	mshRod.height = vc3A.distance_to(vc3B)
	mshRod.radial_segments = 4
	mshRod.rings = 0
	_add(mshRod, Transform3D(Basis(Quaternion(Vector3.UP, (vc3B - vc3A).normalized())), (vc3A + vc3B) * 0.5), colShape, false)


## A little hanging triangle, seen from both sides.
func _flag(vc3Top: Vector3, colShape: Color) -> void:
	var mshFlag := PrismMesh.new()
	mshFlag.size = Vector3(0.36, 0.42, 0.015)
	_add(mshFlag, Transform3D(Basis(Vector3.BACK, PI), vc3Top + Vector3.DOWN * 0.21), colShape, false)


func _add(mshShape: PrimitiveMesh, trnAt: Transform3D, colShape: Color, bolGlow: bool) -> void:
	if not _dicParts.has(bolGlow):
		_dicParts[bolGlow] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	var arrInto: Array = _dicParts[bolGlow]
	var arrFrom := mshShape.get_mesh_arrays()
	var intBase := (arrInto[0] as PackedVector3Array).size()
	var basNormal := trnAt.basis.inverse().transposed()
	for vc3P: Vector3 in arrFrom[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		arrInto[0].append(trnAt * vc3P)
		arrInto[2].append(colShape)
	for vc3N: Vector3 in arrFrom[Mesh.ARRAY_NORMAL] as PackedVector3Array:
		arrInto[1].append((basNormal * vc3N).normalized())
	for intI: int in arrFrom[Mesh.ARRAY_INDEX] as PackedInt32Array:
		arrInto[3].append(intBase + intI)


## Everything added since the last one, as a scene.
func _save(strFile: String) -> void:
	var nodRoot := Node3D.new()
	nodRoot.name = strFile.to_pascal_case()
	for bolGlow: bool in _dicParts:
		var arrSurface := []
		arrSurface.resize(Mesh.ARRAY_MAX)
		arrSurface[Mesh.ARRAY_VERTEX] = _dicParts[bolGlow][0]
		arrSurface[Mesh.ARRAY_NORMAL] = _dicParts[bolGlow][1]
		arrSurface[Mesh.ARRAY_COLOR] = _dicParts[bolGlow][2]
		arrSurface[Mesh.ARRAY_INDEX] = _dicParts[bolGlow][3]
		var mshAll := ArrayMesh.new()
		mshAll.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrSurface)
		var matAll := StandardMaterial3D.new()
		matAll.vertex_color_use_as_albedo = true
		matAll.vertex_color_is_srgb = true
		matAll.roughness = 0.85
		if bolGlow:
			matAll.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED # As bright by night as by day.
		mshAll.surface_set_material(0, matAll)
		var nodMesh := MeshInstance3D.new()
		nodMesh.name = "Lit" if bolGlow else "Shape"
		nodMesh.mesh = mshAll
		if bolGlow:
			nodMesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodRoot.add_child(nodMesh)
		nodMesh.owner = nodRoot
	_dicParts.clear()
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, STR_FOLDER + strFile + ".tscn")
	print("[build_decor] %s: %s" % [strFile, "saved" if intErr == OK else error_string(intErr)])
	if intErr != OK:
		_intErrors += 1
	nodRoot.free()
