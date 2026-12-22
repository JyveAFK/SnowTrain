extends SceneTree
## Builds the placeholder buildings in game/scenery/placeholders/ from simple shapes: cottage,
## house, farmhouse, barn, shed, silo, chapel and the clock tower (Downhill Surf's). The game
## makes them by id through ModelOverride ("building/cottage" and so on, listed in
## res://model_placeholders.cfg), so your own models in user_models/ replace them without
## touching these, e.g. user_models/scenes/building/cottage.glb.
##
## The contract for each (and for a model of yours that replaces one): metres, origin at floor
## level in the middle of the footprint, front (the door) facing -Z. The game stands it on a
## stone plinth that fits the footprint, so nothing needs to reach below the floor. Rough
## sizes, along the front x deep x to the ridge: cottage 7.5 x 5.5 x 5.5, house 8.5 x 6.5 x 8,
## farmhouse 10.5 x 7 x 8.5, barn 20 x 11 x 9.5, shed 8 x 5 x 4, silo 5 across x 12, chapel
## 8 x 19 x 21 (spire), clock tower 7.5 x 7.5 x 29. Much bigger ones may overlap neighbours.
## Meshes named "Windows..." glow at night, "Glow..." nodes show only at night, and the clock
## tower's "HourHand..." and "MinuteHand..." nodes tell the time (see game/scenery/buildings.gd).
## Snow on the roofs is added by the game. Re-running this overwrites the scenes.
## godot --headless --path . -s tools/build_buildings.gd

const STR_FOLDER := "res://game/scenery/placeholders/"
const COL_PLAIN := Color(0.9, 0.87, 0.8) # Walls and roofs, until the game paints them.
const COL_ROOF := Color(0.3, 0.32, 0.36)
const COL_STONE := Color(0.72, 0.69, 0.62)
const COL_TRIM := Color(0.6, 0.56, 0.5)
const COL_WOOD := Color(0.36, 0.24, 0.17)
const COL_FRAME := Color(0.88, 0.87, 0.83)
const COL_CHIMNEY := Color(0.5, 0.35, 0.29)
const COL_INK := Color(0.12, 0.12, 0.14)

var _dicTools := {} # Mesh name -> SurfaceTool of the building being made.
var _intWindow := 0
var _matPaint: StandardMaterial3D
var _matWindows: ShaderMaterial


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	_matPaint = StandardMaterial3D.new()
	_matPaint.vertex_color_use_as_albedo = true
	_matPaint.vertex_color_is_srgb = true
	_matPaint.roughness = 0.9
	_matWindows = ShaderMaterial.new()
	_matWindows.shader = load("res://shaders/night_windows.gdshader")
	var intErrors := 0
	_house(Vector3(7.5, 3.1, 5.5), 2.4, true)
	intErrors += _save("cottage")
	_house(Vector3(8.5, 5.5, 6.5), 2.6, true)
	intErrors += _save("house")
	_house(Vector3(10.5, 5.6, 7.0), 3.0, true)
	# A porch over the door.
	_box("Roof", Vector3(1.6, 2.65, -4.2), Vector3(2.6, 0.18, 1.6), COL_ROOF)
	for fltX: float in [0.5, 2.7]:
		_box("Details", Vector3(fltX, 1.28, -4.85), Vector3(0.14, 2.56, 0.14), COL_FRAME)
	intErrors += _save("farmhouse")
	_barn()
	intErrors += _save("barn")
	_shed()
	intErrors += _save("shed")
	_cylinder("Details", Vector3.ZERO, 2.4, 2.4, 10.5, Color(0.66, 0.68, 0.7))
	_cylinder("Details", Vector3(0.0, 10.5, 0.0), 2.5, 0.3, 1.5, Color(0.55, 0.57, 0.6))
	intErrors += _save("silo")
	_chapel()
	intErrors += _save("chapel")
	intErrors += _clock_tower()
	quit(1 if intErrors > 0 else 0)


# ---------------------------------------------------------------- the buildings

## Walls and a gable roof with its ridge along x, and with bolDetails a door, a chimney and
## windows (two rows when the walls are high enough).
func _house(vc3Size: Vector3, fltRoof: float, bolDetails: bool, trnAt: Transform3D = Transform3D.IDENTITY) -> void:
	var fltHx := vc3Size.x * 0.5
	var fltHz := vc3Size.z * 0.5
	var fltTop := vc3Size.y
	_box("Walls", Vector3(0.0, fltTop * 0.5, 0.0), vc3Size, COL_PLAIN, trnAt)
	for fltSide: float in [-1.0, 1.0]:
		_triangle("Walls", Vector3(fltHx * fltSide, fltTop, -fltHz), Vector3(fltHx * fltSide, fltTop + fltRoof - 0.1, 0.0),
				Vector3(fltHx * fltSide, fltTop, fltHz), Vector3(fltSide, 0.0, 0.0), COL_PLAIN, trnAt)
		# A roof slab each side, 0.2 m thick, reaching 0.45 m past the walls.
		var fltAngle := atan2(fltRoof, fltHz)
		var fltLength := Vector2(fltRoof, fltHz).length() + 0.5
		var basSlope := Basis(Vector3.RIGHT, fltAngle * fltSide)
		var vc3Mid := Vector3(0.0, fltTop + fltRoof, 0.0) + basSlope * Vector3(0.0, 0.0, fltSide * fltLength * 0.5)
		_box("Roof", Vector3.ZERO, Vector3(vc3Size.x + 0.9, 0.2, fltLength), COL_ROOF, trnAt * Transform3D(basSlope, vc3Mid))
	if not bolDetails:
		return
	_box("Details", Vector3(vc3Size.x * 0.15, 1.0, -fltHz - 0.03), Vector3(1.0, 2.0, 0.08), COL_WOOD, trnAt)
	_box("Details", Vector3(vc3Size.x * 0.3, fltTop + fltRoof - 0.1, fltHz * 0.35), Vector3(0.7, 2.0, 0.7), COL_CHIMNEY, trnAt)
	for intFloor: int in 2 if fltTop > 4.5 else 1:
		var fltY := 1.6 + 2.6 * float(intFloor)
		for fltX: float in [-0.25, 0.37]:
			for fltSide: float in [-1.0, 1.0]:
				_window(Vector3(vc3Size.x * fltX, fltY, (fltHz + 0.02) * fltSide), Vector3(0.0, 0.0, fltSide), Vector2(0.95, 1.05), trnAt)
		if intFloor == 1:
			_window(Vector3(vc3Size.x * 0.12, fltY, -fltHz - 0.02), Vector3(0.0, 0.0, -1.0), Vector2(0.95, 1.05), trnAt)
		for fltSide: float in [-1.0, 1.0]:
			_window(Vector3((fltHx + 0.02) * fltSide, fltY, 0.0), Vector3(fltSide, 0.0, 0.0), Vector2(0.95, 1.05), trnAt)


## A big barn with double doors on its long front.
func _barn() -> void:
	_house(Vector3(20.0, 5.4, 11.0), 4.0, false)
	_box("Details", Vector3(0.0, 2.2, -5.54), Vector3(4.6, 4.4, 0.1), COL_WOOD)
	for fltX: float in [-2.3, 0.0, 2.3]:
		_box("Details", Vector3(fltX, 2.2, -5.6), Vector3(0.16, 4.4, 0.08), COL_FRAME)
	_box("Details", Vector3(0.0, 4.45, -5.6), Vector3(4.8, 0.18, 0.08), COL_FRAME)
	for fltSide: float in [-1.0, 1.0]:
		_window(Vector3(10.02 * fltSide, 6.6, 0.0), Vector3(fltSide, 0.0, 0.0), Vector2(1.2, 1.2))


## A lean-to shed, its open side to the front.
func _shed() -> void:
	_box("Walls", Vector3(0.0, 1.4, 2.4), Vector3(8.0, 2.8, 0.2), COL_PLAIN)
	for fltSide: float in [-1.0, 1.0]:
		_box("Walls", Vector3(3.9 * fltSide, 1.4, 0.0), Vector3(0.2, 2.8, 5.0), COL_PLAIN)
		_box("Details", Vector3(1.4 * fltSide, 1.7, -2.35), Vector3(0.2, 3.4, 0.2), COL_WOOD)
	_box("Roof", Vector3.ZERO, Vector3(8.6, 0.18, 5.9), Color(0.4, 0.4, 0.42), Transform3D(Basis(Vector3.RIGHT, 0.17), Vector3(0.0, 3.25, 0.0)))
	# Stacked logs along the back.
	for intI: int in 6:
		_box("Details", Vector3(-2.9 + float(intI) * 1.1, 0.6, 1.7), Vector3(1.0, 1.2, 1.0), COL_WOOD.lightened(0.12 + 0.05 * float(intI % 3)))


## A nave with a tower and spire at the front.
func _chapel() -> void:
	_house(Vector3(14.0, 5.6, 7.6), 3.8, false, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0, 0.0, 2.4)))
	_box("Walls", Vector3(0.0, 7.0, -6.4), Vector3(4.2, 14.0, 4.2), COL_PLAIN)
	_box("Details", Vector3(0.0, 14.1, -6.4), Vector3(4.7, 0.3, 4.7), COL_TRIM)
	_pyramid("Roof", Vector3(0.0, 14.2, -6.4), 2.3, 7.0, COL_ROOF)
	_box("Details", Vector3(0.0, 1.4, -8.54), Vector3(1.6, 2.8, 0.1), COL_WOOD)
	for intK: int in 4:
		var vc3N := Basis(Vector3.UP, float(intK) * PI * 0.5) * Vector3(0.0, 0.0, -1.0)
		_window(Vector3(0.0, 11.4, -6.4) + vc3N * 2.12, vc3N, Vector2(0.9, 1.8))
	for fltZ: float in [-1.4, 2.4, 6.2]:
		for fltSide: float in [-1.0, 1.0]:
			_window(Vector3(3.82 * fltSide, 2.9, fltZ), Vector3(fltSide, 0.0, 0.0), Vector2(1.0, 2.4))


## Downhill Surf's clock tower: four lit faces, and hands that the game turns.
func _clock_tower() -> int:
	_box("Details", Vector3(0.0, 0.8, 0.0), Vector3(7.5, 1.6, 7.5), COL_TRIM)
	_box("Details", Vector3(0.0, 10.0, 0.0), Vector3(5.2, 17.0, 5.2), COL_STONE)
	_box("Details", Vector3(0.0, 0.3, -3.95), Vector3(2.6, 0.6, 0.9), COL_TRIM)
	_box("Details", Vector3(0.0, 3.1, -2.62), Vector3(1.6, 3.0, 0.1), COL_WOOD)
	for intK: int in 4:
		var vc3N := Basis(Vector3.UP, float(intK) * PI * 0.5) * Vector3(0.0, 0.0, -1.0)
		for fltY: float in [7.0, 11.5]:
			_window(Vector3(0.0, fltY, 0.0) + vc3N * 2.62, vc3N, Vector2(0.6, 1.6))
	_box("Details", Vector3(0.0, 18.7, 0.0), Vector3(5.9, 0.4, 5.9), COL_TRIM)
	_box("Details", Vector3(0.0, 21.0, 0.0), Vector3(5.6, 4.2, 5.6), COL_STONE)
	_box("Details", Vector3(0.0, 23.2, 0.0), Vector3(6.1, 0.4, 6.1), COL_TRIM)
	_pyramid("Details", Vector3(0.0, 23.4, 0.0), 3.2, 4.6, Color(0.24, 0.36, 0.4))
	_box("Details", Vector3(0.0, 28.4, 0.0), Vector3(0.15, 1.4, 0.15), Color(0.85, 0.7, 0.3))
	var nodRoot := Node3D.new()
	for intK: int in 4:
		# Each face looks out along its own +Z; the hands turn about it.
		var basFace := Basis(Vector3.UP, float(intK) * PI * 0.5)
		var trnFace := Transform3D(basFace, basFace * Vector3(0.0, 21.0, 2.83))
		_box("Details", Vector3.ZERO, Vector3(3.0, 3.0, 0.08), COL_TRIM.darkened(0.3), trnFace)
		_box("Dial", Vector3(0.0, 0.0, 0.05), Vector3(2.6, 2.6, 0.06), Color(0.97, 0.95, 0.88), trnFace)
		for intM: int in 12:
			var basMark := Basis(Vector3.BACK, -float(intM) * TAU / 12.0)
			var vc3Mark := Vector3(0.14, 0.3, 0.03) if intM % 3 == 0 else Vector3(0.09, 0.22, 0.03)
			_box("Details", Vector3.ZERO, vc3Mark, COL_INK, trnFace * Transform3D(basMark, basMark * Vector3(0.0, 1.08, 0.09)))
		for strHand: String in ["HourHand", "MinuteHand"]:
			var bolHour := strHand == "HourHand"
			var mshHand := BoxMesh.new()
			mshHand.size = Vector3(0.14, 0.85, 0.04) if bolHour else Vector3(0.09, 1.2, 0.04)
			var matInk := StandardMaterial3D.new()
			matInk.albedo_color = COL_INK
			mshHand.material = matInk
			var nodHand := Node3D.new()
			nodHand.name = "%s%d" % [strHand, intK + 1]
			nodHand.transform = trnFace * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.12 if bolHour else 0.16))
			var nodBar := MeshInstance3D.new()
			nodBar.name = "HandBar"
			nodBar.mesh = mshHand
			nodBar.position.y = mshHand.size.y * 0.5 - 0.15
			nodHand.add_child(nodBar)
			nodRoot.add_child(nodHand)
	return _save("clock_tower", nodRoot)


# ---------------------------------------------------------------- shapes

## Packs the meshes made since the last building into a scene.
func _save(strName: String, nodRoot: Node3D = Node3D.new()) -> int:
	nodRoot.name = strName.to_pascal_case()
	for strMesh: String in _dicTools:
		var stMesh: SurfaceTool = _dicTools[strMesh]
		stMesh.index()
		var matMesh: Material = _matPaint
		if strMesh == "Windows":
			matMesh = _matWindows
		elif strMesh == "Dial":
			# The clock faces glow softly day and night.
			var matDial := _matPaint.duplicate() as StandardMaterial3D
			matDial.emission_enabled = true
			matDial.emission = Color(1.0, 0.9, 0.7)
			matDial.emission_energy_multiplier = 0.45
			matMesh = matDial
		stMesh.set_material(matMesh)
		var nodMesh := MeshInstance3D.new()
		nodMesh.name = strMesh
		nodMesh.mesh = stMesh.commit()
		nodRoot.add_child(nodMesh)
	_dicTools.clear()
	_intWindow = 0
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	var strPath := STR_FOLDER + strName + ".tscn"
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, strPath)
	print("[build_buildings] %s: %s" % [strPath, "saved" if intErr == OK else error_string(intErr)])
	nodRoot.free()
	return 0 if intErr == OK else 1


func _tool(strMesh: String) -> SurfaceTool:
	if not _dicTools.has(strMesh):
		var stNew := SurfaceTool.new()
		stNew.begin(Mesh.PRIMITIVE_TRIANGLES)
		_dicTools[strMesh] = stNew
	return _dicTools[strMesh]


## A flat triangle facing vc3Normal (Godot: clockwise seen from the front).
func _triangle(strMesh: String, vc3A: Vector3, vc3B: Vector3, vc3C: Vector3, vc3Normal: Vector3, colFace: Color, trnAt: Transform3D = Transform3D.IDENTITY) -> void:
	var stMesh := _tool(strMesh)
	var bolFlip := (vc3B - vc3A).cross(vc3C - vc3A).dot(vc3Normal) > 0.0
	for vc3P: Vector3 in ([vc3A, vc3C, vc3B] if bolFlip else [vc3A, vc3B, vc3C]):
		stMesh.set_color(colFace)
		stMesh.set_normal((trnAt.basis * vc3Normal).normalized())
		stMesh.add_vertex(trnAt * vc3P)


func _quad(strMesh: String, vc3Mid: Vector3, vc3U: Vector3, vc3V: Vector3, vc3Normal: Vector3, colFace: Color, trnAt: Transform3D) -> void:
	_triangle(strMesh, vc3Mid - vc3U - vc3V, vc3Mid + vc3U - vc3V, vc3Mid + vc3U + vc3V, vc3Normal, colFace, trnAt)
	_triangle(strMesh, vc3Mid - vc3U - vc3V, vc3Mid + vc3U + vc3V, vc3Mid - vc3U + vc3V, vc3Normal, colFace, trnAt)


func _box(strMesh: String, vc3Mid: Vector3, vc3Size: Vector3, colFace: Color, trnAt: Transform3D = Transform3D.IDENTITY) -> void:
	var vc3H := vc3Size * 0.5
	for fltSide: float in [-1.0, 1.0]:
		_quad(strMesh, vc3Mid + Vector3(vc3H.x * fltSide, 0, 0), Vector3(0, vc3H.y, 0), Vector3(0, 0, vc3H.z), Vector3(fltSide, 0, 0), colFace, trnAt)
		_quad(strMesh, vc3Mid + Vector3(0, vc3H.y * fltSide, 0), Vector3(vc3H.x, 0, 0), Vector3(0, 0, vc3H.z), Vector3(0, fltSide, 0), colFace, trnAt)
		_quad(strMesh, vc3Mid + Vector3(0, 0, vc3H.z * fltSide), Vector3(vc3H.x, 0, 0), Vector3(0, vc3H.y, 0), Vector3(0, 0, fltSide), colFace, trnAt)


## A pane in the "Windows" mesh, with its own number in the vertex colour's red (see
## night_windows.gdshader), and a frame round it.
func _window(vc3Mid: Vector3, vc3Normal: Vector3, vc2Size: Vector2, trnAt: Transform3D = Transform3D.IDENTITY) -> void:
	_intWindow += 1
	var vc3Across := Vector3.UP.cross(vc3Normal)
	_quad("Details", vc3Mid, vc3Across * (vc2Size.x * 0.5 + 0.1), Vector3.UP * (vc2Size.y * 0.5 + 0.1), vc3Normal, COL_FRAME, trnAt)
	_quad("Windows", vc3Mid + vc3Normal * 0.03, vc3Across * vc2Size.x * 0.5, Vector3.UP * vc2Size.y * 0.5, vc3Normal,
			Color(fposmod(float(_intWindow) * 0.618, 1.0), 0.0, 0.0), trnAt)


## A cylinder or cone standing on vc3Base.
func _cylinder(strMesh: String, vc3Base: Vector3, fltR0: float, fltR1: float, fltHeight: float, colFace: Color) -> void:
	const INT_SIDES := 16
	for intI: int in INT_SIDES:
		var vc3D0 := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(intI) / float(INT_SIDES))
		var vc3D1 := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(intI + 1) / float(INT_SIDES))
		var vc3N := ((vc3D0 + vc3D1) * 0.5 + Vector3.UP * (fltR0 - fltR1) / fltHeight).normalized()
		var vc3Up := Vector3.UP * fltHeight
		_triangle(strMesh, vc3Base + vc3D0 * fltR0, vc3Base + vc3D1 * fltR0, vc3Base + vc3D1 * fltR1 + vc3Up, vc3N, colFace)
		_triangle(strMesh, vc3Base + vc3D0 * fltR0, vc3Base + vc3D1 * fltR1 + vc3Up, vc3Base + vc3D0 * fltR1 + vc3Up, vc3N, colFace)
		_triangle(strMesh, vc3Base + vc3Up, vc3Base + vc3D0 * fltR1 + vc3Up, vc3Base + vc3D1 * fltR1 + vc3Up, Vector3.UP, colFace)


## A four-sided pointed roof.
func _pyramid(strMesh: String, vc3Base: Vector3, fltHalf: float, fltHeight: float, colFace: Color) -> void:
	for intK: int in 4:
		var basSide := Basis(Vector3.UP, float(intK) * PI * 0.5)
		_triangle(strMesh, vc3Base + basSide * Vector3(-fltHalf, 0.0, fltHalf), vc3Base + basSide * Vector3(fltHalf, 0.0, fltHalf),
				vc3Base + Vector3.UP * fltHeight, basSide * Vector3(0.0, fltHalf, fltHeight).normalized(), colFace)
		_triangle(strMesh, vc3Base, vc3Base + basSide * Vector3(-fltHalf, 0.0, fltHalf), vc3Base + basSide * Vector3(fltHalf, 0.0, fltHalf), Vector3.DOWN, colFace)
