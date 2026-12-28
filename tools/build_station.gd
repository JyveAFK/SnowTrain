extends SceneTree
## Builds the placeholder station scenes in game/station/placeholders/ from simple shapes:
## the station house, name board, stop board, platform lamp, bench, a waiting passenger and
## a parcel, and the driver's café table (-Z faces the view). The game makes them by id through ModelOverride (ids in
## res://model_placeholders.cfg, e.g. "station/building"), so your own models in
## user_models/ replace them without touching these.
##
## The contract for each (and for a model of yours that replaces one): metres, origin at the
## base, at platform-top height (the bench, lamp, boards, passenger and parcel stand on the
## platform; the house's floor is level with it and its plinth reaches down to the ground),
## and -Z faces the track (the stop board's -Z faces the train coming towards it).
## Markers: the name board has a Label3D "NameText" (or a Marker3D "Name" where the name
## goes); the passenger's coat is a MeshInstance3D "Coat" (tinted per passenger). Your own
## passengers can go in station/passenger and station/passenger_1 to _8, about 1.7 m tall with
## the feet at the origin: the game mixes them and varies their heights (PassengerLook).
## Re-running this overwrites the scenes.
## godot --headless --path . -s tools/build_station.gd

const PLACEHOLDER_MOVES := preload("res://tools/placeholder_moves.gd")
const STR_FOLDER := "res://game/station/placeholders/"
const COL_STONE := Color(0.5, 0.47, 0.44)
const COL_WALL := Color(0.62, 0.3, 0.22)
const COL_TRIM := Color(0.92, 0.88, 0.76)
const COL_ROOF := Color(0.24, 0.26, 0.3)
const COL_SNOW := Color(0.93, 0.95, 1.0)
const COL_WOOD := Color(0.42, 0.28, 0.17)
const COL_GREEN := Color(0.13, 0.36, 0.25)
const COL_BLACK := Color(0.06, 0.06, 0.07)
const COL_GLASS := Color(1.0, 0.82, 0.5)
const COL_LAMP := Color(1.0, 0.86, 0.55)
const COL_RED := Color(0.72, 0.12, 0.1)
const COL_SKIN := Color(0.93, 0.76, 0.62)

var _dicMaterials := {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	var intErrors := 0
	intErrors += _save(_build_house(), "building.tscn")
	intErrors += _save(_build_name_board(), "name_board.tscn")
	intErrors += _save(_build_stop_board(), "stop_board.tscn")
	intErrors += _save(_build_lamp(), "lamp.tscn")
	intErrors += _save(_build_bench(), "bench.tscn")
	intErrors += _save(_build_passenger(), "passenger.tscn")
	intErrors += _save(_build_parcel(), "parcel.tscn")
	intErrors += _save(_build_cafe_table(), "cafe_table.tscn")
	quit(1 if intErrors > 0 else 0)


func _save(nodRoot: Node3D, strFile: String) -> int:
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, STR_FOLDER + strFile)
	print("[build_station] %s: %s" % [STR_FOLDER + strFile, "saved" if intErr == OK else error_string(intErr)])
	nodRoot.free()
	return 0 if intErr == OK else 1


func _root(strName: String) -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = strName
	return nodRoot


# ---------------------------------------------------------------- the pieces (-Z faces the track)

## A little station house, 12 m along the platform and 6 m deep, with a canopy over the
## platform, warm lit windows and snow on the roofs.
func _build_house() -> Node3D:
	var nodRoot := _root("StationHouse")
	# The plinth's top is 4 cm under the floor, so it never fights the platform top it overlaps.
	_box(nodRoot, "Plinth", Vector3(12.4, 3.0, 6.4), Vector3(0, -1.54, 3.0), COL_STONE)
	_box(nodRoot, "Walls", Vector3(12.0, 3.4, 6.0), Vector3(0, 1.7, 3.0), COL_WALL)
	_box(nodRoot, "Eaves", Vector3(12.3, 0.2, 6.3), Vector3(0, 3.45, 3.0), COL_TRIM)
	var nodRoof := _prism(nodRoot, "Roof", Vector3(7.0, 2.0, 13.0), Vector3(0, 4.55, 3.0), COL_ROOF)
	nodRoof.rotation.y = PI * 0.5
	var nodSnow := _prism(nodRoot, "Roof snow", Vector3(7.1, 2.0, 12.9), Vector3(0, 4.66, 3.0), COL_SNOW)
	nodSnow.rotation.y = PI * 0.5
	_box(nodRoot, "Chimney", Vector3(0.7, 2.2, 0.7), Vector3(3.6, 5.2, 4.2), COL_WALL)
	_box(nodRoot, "Chimney snow", Vector3(0.78, 0.12, 0.78), Vector3(3.6, 6.36, 4.2), COL_SNOW)
	_box(nodRoot, "Door", Vector3(1.3, 2.4, 0.12), Vector3(0, 1.2, -0.02), COL_GREEN)
	for fltX: float in [-4.2, -2.1, 2.1, 4.2]:
		_box(nodRoot, "Window", Vector3(1.2, 1.3, 0.1), Vector3(fltX, 1.8, -0.03), COL_GLASS, true)
		_box(nodRoot, "Sill", Vector3(1.4, 0.12, 0.25), Vector3(fltX, 1.1, -0.08), COL_TRIM)
	# Canopy over the platform, on three posts.
	_box(nodRoot, "Canopy", Vector3(11.0, 0.18, 3.6), Vector3(0, 3.1, -1.8), COL_TRIM)
	_box(nodRoot, "Canopy snow", Vector3(10.9, 0.12, 3.5), Vector3(0, 3.25, -1.8), COL_SNOW)
	_box(nodRoot, "Valance", Vector3(11.0, 0.35, 0.06), Vector3(0, 2.85, -3.58), COL_GREEN)
	for fltX: float in [-4.5, 0.0, 4.5]:
		_cylinder(nodRoot, "Post", 0.08, 3.0, Vector3(fltX, 1.5, -3.3), COL_GREEN)
	return nodRoot


## Two posts and a board with the station's name (Label3D "NameText", set by the game).
func _build_name_board() -> Node3D:
	var nodRoot := _root("NameBoard")
	for fltX: float in [-1.6, 1.6]:
		_cylinder(nodRoot, "Post", 0.07, 2.6, Vector3(fltX, 1.3, 0), COL_GREEN)
	_box(nodRoot, "Board", Vector3(3.8, 0.75, 0.1), Vector3(0, 2.2, 0), COL_TRIM)
	_box(nodRoot, "Board edge", Vector3(3.95, 0.9, 0.06), Vector3(0, 2.2, 0.05), COL_GREEN)
	_box(nodRoot, "Board snow", Vector3(3.9, 0.08, 0.16), Vector3(0, 2.62, 0), COL_SNOW)
	var lblName := Label3D.new()
	lblName.name = "NameText"
	lblName.text = "Station"
	lblName.font_size = 64
	lblName.pixel_size = 0.004
	lblName.outline_size = 0
	lblName.modulate = Color(0.08, 0.12, 0.2)
	lblName.position = Vector3(0, 2.2, -0.07)
	lblName.rotation.y = PI # Label3D reads from +Z; this faces the track (-Z).
	lblName.double_sided = false
	nodRoot.add_child(lblName, true)
	return nodRoot


## A post with a red STOP sign, where the front of the train should stop.
func _build_stop_board() -> Node3D:
	var nodRoot := _root("StopBoard")
	_cylinder(nodRoot, "Post", 0.05, 2.0, Vector3(0, 1.0, 0), COL_BLACK)
	_box(nodRoot, "Sign", Vector3(0.7, 0.55, 0.05), Vector3(0, 2.1, 0), COL_RED)
	_box(nodRoot, "Sign snow", Vector3(0.72, 0.05, 0.1), Vector3(0, 2.4, 0), COL_SNOW)
	var lblStop := Label3D.new()
	lblStop.name = "StopText"
	lblStop.text = "STOP"
	lblStop.font_size = 48
	lblStop.pixel_size = 0.004
	lblStop.outline_size = 0
	lblStop.position = Vector3(0, 2.1, -0.035)
	lblStop.rotation.y = PI
	lblStop.double_sided = false
	nodRoot.add_child(lblStop, true)
	return nodRoot


## A platform lamp: a green post with a warm glowing lantern and a little light.
func _build_lamp() -> Node3D:
	var nodRoot := _root("Lamp")
	_cylinder(nodRoot, "Post", 0.06, 3.3, Vector3(0, 1.65, 0), COL_GREEN)
	_box(nodRoot, "Arm", Vector3(0.1, 0.08, 0.55), Vector3(0, 3.25, -0.25), COL_GREEN)
	_box(nodRoot, "Lantern", Vector3(0.32, 0.42, 0.32), Vector3(0, 3.0, -0.5), COL_LAMP, true)
	_box(nodRoot, "Lantern cap", Vector3(0.42, 0.08, 0.42), Vector3(0, 3.25, -0.5), COL_BLACK)
	_box(nodRoot, "Cap snow", Vector3(0.4, 0.05, 0.4), Vector3(0, 3.31, -0.5), COL_SNOW)
	var nodLight := OmniLight3D.new()
	nodLight.name = "Light"
	nodLight.position = Vector3(0, 2.8, -0.5)
	nodLight.light_color = COL_LAMP
	nodLight.light_energy = 1.2
	nodLight.omni_range = 9.0
	nodLight.shadow_enabled = false
	nodRoot.add_child(nodLight, true)
	return nodRoot


func _build_bench() -> Node3D:
	var nodRoot := _root("Bench")
	_box(nodRoot, "Seat", Vector3(1.8, 0.08, 0.45), Vector3(0, 0.45, 0), COL_WOOD)
	_box(nodRoot, "Back", Vector3(1.8, 0.45, 0.06), Vector3(0, 0.8, 0.22), COL_WOOD)
	_box(nodRoot, "Seat snow", Vector3(1.7, 0.04, 0.3), Vector3(0, 0.51, 0.05), COL_SNOW)
	for fltX: float in [-0.75, 0.75]:
		_box(nodRoot, "Leg", Vector3(0.08, 0.45, 0.45), Vector3(fltX, 0.22, 0), COL_BLACK)
	return nodRoot


## A waiting passenger: coat ("Coat", tinted by the game), head, hat and scarf, with arms, legs and
## every PersonMoves animation (tools/placeholder_moves.gd).
func _build_passenger() -> Node3D:
	var nodRoot := _root("Passenger")
	var nodBody := _root("Body")
	nodRoot.add_child(nodBody)
	var mshCoat := CapsuleMesh.new()
	mshCoat.radius = 0.24
	mshCoat.height = 1.0
	_add(nodBody, "Coat", mshCoat, Vector3(0, 0.82, 0), Color(0.3, 0.4, 0.6))
	_sphere(nodBody, "Head", 0.16, Vector3(0, 1.45, 0), COL_SKIN)
	_cylinder(nodBody, "Hat", 0.15, 0.16, Vector3(0, 1.6, 0), COL_RED)
	_box(nodBody, "Scarf", Vector3(0.36, 0.1, 0.36), Vector3(0, 1.27, 0), COL_TRIM)
	PLACEHOLDER_MOVES.limbs(nodBody, 1.18, _material(COL_TRIM.darkened(0.45), false), _material(COL_SKIN, false), _material(COL_BLACK, false))
	PLACEHOLDER_MOVES.moves(nodRoot)
	return nodRoot


func _build_parcel() -> Node3D:
	var nodRoot := _root("Parcel")
	_box(nodRoot, "Box", Vector3(0.7, 0.55, 0.55), Vector3(0, 0.275, 0), Color(0.66, 0.5, 0.3))
	_box(nodRoot, "String", Vector3(0.72, 0.57, 0.06), Vector3(0, 0.275, 0), COL_TRIM)
	_box(nodRoot, "String2", Vector3(0.06, 0.57, 0.57), Vector3(0, 0.275, 0), COL_TRIM)
	return nodRoot


## A little round table with a mug and a pot, a chair, and a café sign.
func _build_cafe_table() -> Node3D:
	var nodRoot := _root("CafeTable")
	_cylinder(nodRoot, "Foot", 0.24, 0.04, Vector3(0, 0.02, 0), COL_BLACK)
	_cylinder(nodRoot, "Stem", 0.04, 0.72, Vector3(0, 0.36, 0), COL_BLACK)
	_cylinder(nodRoot, "Top", 0.42, 0.04, Vector3(0, 0.74, 0), COL_TRIM)
	_cylinder(nodRoot, "Mug", 0.05, 0.11, Vector3(0.2, 0.815, 0.1), COL_RED)
	_cylinder(nodRoot, "Coffee", 0.042, 0.004, Vector3(0.2, 0.872, 0.1), COL_WOOD)
	_cylinder(nodRoot, "Pot", 0.08, 0.2, Vector3(-0.12, 0.86, -0.08), COL_GREEN)
	_sphere(nodRoot, "Pot lid", 0.06, Vector3(-0.12, 0.97, -0.08), COL_GREEN)
	_box(nodRoot, "Seat", Vector3(0.42, 0.05, 0.42), Vector3(-0.75, 0.46, 0.2), COL_WOOD)
	_box(nodRoot, "Seat back", Vector3(0.42, 0.45, 0.05), Vector3(-0.75, 0.75, 0.4), COL_WOOD)
	for fltX: float in [-0.92, -0.58]:
		for fltZ: float in [0.03, 0.37]:
			_box(nodRoot, "Seat leg", Vector3(0.04, 0.46, 0.04), Vector3(fltX, 0.23, fltZ), COL_BLACK)
	return nodRoot


# ---------------------------------------------------------------- helpers

func _material(colAlbedo: Color, bolGlow: bool) -> StandardMaterial3D:
	var strKey := "%s%s" % [colAlbedo.to_html(), bolGlow]
	if _dicMaterials.has(strKey):
		return _dicMaterials[strKey]
	var matNew := StandardMaterial3D.new()
	matNew.albedo_color = colAlbedo
	matNew.roughness = 0.8
	if bolGlow:
		matNew.emission_enabled = true
		matNew.emission = colAlbedo
		matNew.emission_energy_multiplier = 1.6
	_dicMaterials[strKey] = matNew
	return matNew


func _add(nodParent: Node3D, strName: String, mshShape: PrimitiveMesh, vc3At: Vector3, colAlbedo: Color, bolGlow: bool = false) -> MeshInstance3D:
	var nodMesh := MeshInstance3D.new()
	nodMesh.name = strName
	mshShape.material = _material(colAlbedo, bolGlow)
	nodMesh.mesh = mshShape
	nodMesh.position = vc3At
	nodParent.add_child(nodMesh, true)
	return nodMesh


func _box(nodParent: Node3D, strName: String, vc3Size: Vector3, vc3At: Vector3, colAlbedo: Color, bolGlow: bool = false) -> MeshInstance3D:
	var mshBox := BoxMesh.new()
	mshBox.size = vc3Size
	return _add(nodParent, strName, mshBox, vc3At, colAlbedo, bolGlow)


func _prism(nodParent: Node3D, strName: String, vc3Size: Vector3, vc3At: Vector3, colAlbedo: Color) -> MeshInstance3D:
	var mshPrism := PrismMesh.new()
	mshPrism.size = vc3Size
	return _add(nodParent, strName, mshPrism, vc3At, colAlbedo)


## Upright cylinder.
func _cylinder(nodParent: Node3D, strName: String, fltRadius: float, fltLength: float, vc3At: Vector3, colAlbedo: Color) -> MeshInstance3D:
	var mshCyl := CylinderMesh.new()
	mshCyl.top_radius = fltRadius
	mshCyl.bottom_radius = fltRadius
	mshCyl.height = fltLength
	mshCyl.radial_segments = 12
	mshCyl.rings = 1
	return _add(nodParent, strName, mshCyl, vc3At, colAlbedo)


func _sphere(nodParent: Node3D, strName: String, fltRadius: float, vc3At: Vector3, colAlbedo: Color) -> MeshInstance3D:
	var mshSphere := SphereMesh.new()
	mshSphere.radius = fltRadius
	mshSphere.height = fltRadius * 2.0
	mshSphere.radial_segments = 12
	mshSphere.rings = 6
	return _add(nodParent, strName, mshSphere, vc3At, colAlbedo)
