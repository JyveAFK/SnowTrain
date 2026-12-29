extends SceneTree
## Builds the placeholder props of the arrival scene in game/arrival/placeholders/ from simple
## shapes: the window seat its camera looks out from inside the train, and the open door it puts on
## carriages that have no door markers of their own. The game makes them by id through ModelOverride
## (res://model_placeholders.cfg: "train/window_seat", "train/open_door", "people/suitcase"), so your own models
## replace them without touching these.
##
## The contract (and for a model of yours that replaces one), in metres:
## - window_seat: the inside of a carriage wall. Origin in the middle of the window, -Z is outside.
##   The camera sits about 1.15 m behind it (+Z) and looks out and a little down. Make the wall at
##   least 5 m wide and 2.4 m high, so its edges never show. The carriage is hidden meanwhile.
## - open_door: an open doorway. Origin at the bottom in the middle, level with the platform and on
##   the carriage's side; -Z faces the platform. People walk into it and are hidden behind it.
## - suitcase (people/suitcase): what someone forgets on the platform. Origin at the bottom in the middle,
##   about 0.5 m wide (along X).
## Re-running this overwrites the scenes.
## godot --headless --path . -s tools/build_arrival_props.gd

const STR_FOLDER := "res://game/arrival/placeholders/"
const COL_PANEL := Color(0.45, 0.28, 0.16)
const COL_FRAME := Color(0.3, 0.17, 0.09)
const COL_CREAM := Color(0.93, 0.87, 0.72)
const COL_CURTAIN := Color(0.55, 0.12, 0.13)
const COL_BRASS := Color(0.8, 0.62, 0.28)
const COL_TEAL := Color(0.16, 0.38, 0.45)
const COL_GLASS := Color(0.12, 0.16, 0.2)
const COL_INSIDE := Color(0.2, 0.11, 0.06)
const COL_LAMP := Color(1.0, 0.86, 0.55)
const COL_WHITE := Color(0.92, 0.92, 0.9)

var _dicMaterials := {}


func _init() -> void:
	var intErrors := 0
	intErrors += _save(_build_window_seat(), "window_seat.tscn")
	intErrors += _save(_build_open_door(), "open_door.tscn")
	intErrors += _save(_build_suitcase(), "suitcase.tscn")
	quit(1 if intErrors > 0 else 0)


func _save(nodRoot: Node3D, strFile: String) -> int:
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, STR_FOLDER + strFile)
	print("[build_arrival_props] %s: %s" % [STR_FOLDER + strFile, "saved" if intErr == OK else error_string(intErr)])
	nodRoot.free()
	return 0 if intErr == OK else 1


## A leather case with a handle, straps and corners.
func _build_suitcase() -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = "Suitcase"
	_box(nodRoot, "Case", Vector3(0.52, 0.36, 0.17), Vector3(0.0, 0.18, 0.0), Color(0.55, 0.27, 0.12))
	for fltX: float in [-0.15, 0.15]:
		_box(nodRoot, "Strap", Vector3(0.04, 0.37, 0.18), Vector3(fltX, 0.18, 0.0), COL_CREAM)
	_box(nodRoot, "Handle", Vector3(0.16, 0.03, 0.03), Vector3(0.0, 0.41, 0.0), COL_FRAME)
	return nodRoot


## A panelled wall with a wide window, curtains, and a little table with a lamp and a mug under it.
func _build_window_seat() -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = "WindowSeat"
	# The opening is 1.7 m by 0.95 m. The panels end inside the frame, and no two faces that show lie
	# within a centimetre of each other: this close to the camera they would flicker.
	for fltX: float in [-1.0, 1.0]:
		_box(nodRoot, "Wall", Vector3(2.4, 3.0, 0.08), Vector3(fltX * 2.05, 0.0, 0.0), COL_PANEL)
		_box(nodRoot, "Side", Vector3(0.08, 1.05, 0.14), Vector3(fltX * 0.87, 0.0, 0.02), COL_FRAME)
		_box(nodRoot, "Curtain", Vector3(0.2, 1.12, 0.05), Vector3(fltX * 0.84, 0.0, 0.1), COL_CURTAIN)
		_box(nodRoot, "Curtain fold", Vector3(0.05, 1.12, 0.07), Vector3(fltX * 0.79, 0.0, 0.115), COL_CURTAIN.darkened(0.2))
		_box(nodRoot, "Tie", Vector3(0.22, 0.04, 0.08), Vector3(fltX * 0.84, -0.25, 0.1), COL_BRASS)
	_box(nodRoot, "Below", Vector3(1.7, 1.015, 0.08), Vector3(0, -0.9975, 0), COL_PANEL)
	_box(nodRoot, "Above", Vector3(1.7, 1.015, 0.08), Vector3(0, 0.9975, 0), COL_CREAM)
	_box(nodRoot, "Sill", Vector3(1.9, 0.05, 0.21), Vector3(0, -0.5, 0.055), COL_FRAME)
	_box(nodRoot, "Top", Vector3(1.9, 0.06, 0.14), Vector3(0, 0.5, 0.02), COL_FRAME)
	_box(nodRoot, "Rail", Vector3(2.1, 0.03, 0.03), Vector3(0, 0.55, 0.12), COL_BRASS)
	_box(nodRoot, "Ceiling", Vector3(6.4, 0.08, 2.6), Vector3(0, 1.45, 1.2), COL_CREAM)
	_box(nodRoot, "Back", Vector3(6.4, 3.0, 0.08), Vector3(0, 0, 2.5), COL_PANEL)
	_box(nodRoot, "Table", Vector3(0.61, 0.04, 0.42), Vector3(0.495, -0.46, 0.3), COL_FRAME)
	_cylinder(nodRoot, "Mug", 0.04, 0.09, Vector3(0.36, -0.395, 0.3), COL_WHITE)
	_cylinder(nodRoot, "Lamp foot", 0.05, 0.02, Vector3(0.66, -0.43, 0.26), COL_BRASS)
	_cylinder(nodRoot, "Lamp stem", 0.01, 0.14, Vector3(0.66, -0.35, 0.26), COL_BRASS)
	_cylinder(nodRoot, "Lamp shade", 0.06, 0.09, Vector3(0.66, -0.24, 0.26), COL_LAMP, true)
	var nodLight := OmniLight3D.new()
	nodLight.name = "Light"
	nodLight.position = Vector3(0.5, 0.25, 0.8)
	nodLight.light_color = COL_LAMP
	nodLight.light_energy = 0.5
	nodLight.omni_range = 2.6
	nodRoot.add_child(nodLight, true)
	return nodRoot


## A dark doorway in a brass frame, its door folded back against the side of the carriage.
func _build_open_door() -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = "OpenDoor"
	_box(nodRoot, "Inside", Vector3(0.9, 2.1, 0.02), Vector3(0, 1.05, -0.02), COL_INSIDE, true)
	for fltX: float in [-0.48, 0.48]:
		_box(nodRoot, "Post", Vector3(0.06, 2.16, 0.06), Vector3(fltX, 1.08, -0.03), COL_BRASS)
	_box(nodRoot, "Lintel", Vector3(1.02, 0.06, 0.06), Vector3(0, 2.13, -0.03), COL_BRASS)
	_box(nodRoot, "Step", Vector3(1.0, 0.05, 0.26), Vector3(0, 0.0, -0.14), COL_FRAME)
	_box(nodRoot, "Leaf", Vector3(0.88, 1.2, 0.05), Vector3(0.97, 0.63, -0.06), COL_TEAL)
	_box(nodRoot, "Leaf top", Vector3(0.88, 0.88, 0.05), Vector3(0.97, 1.67, -0.06), COL_CREAM)
	_box(nodRoot, "Leaf window", Vector3(0.56, 0.6, 0.06), Vector3(0.97, 1.68, -0.06), COL_GLASS)
	_box(nodRoot, "Handle", Vector3(0.14, 0.04, 0.06), Vector3(1.28, 1.12, -0.1), COL_BRASS)
	return nodRoot


# ---------------------------------------------------------------- helpers

func _material(colAlbedo: Color, bolGlow: bool) -> StandardMaterial3D:
	var strKey := "%s%s" % [colAlbedo.to_html(), bolGlow]
	if _dicMaterials.has(strKey):
		return _dicMaterials[strKey]
	var matNew := StandardMaterial3D.new()
	matNew.albedo_color = colAlbedo
	matNew.roughness = 0.75
	if bolGlow:
		matNew.emission_enabled = true
		matNew.emission = colAlbedo
		matNew.emission_energy_multiplier = 1.2
	_dicMaterials[strKey] = matNew
	return matNew


func _add(nodParent: Node3D, strName: String, mshShape: PrimitiveMesh, vc3At: Vector3, colAlbedo: Color, bolGlow: bool) -> void:
	var nodMesh := MeshInstance3D.new()
	nodMesh.name = strName
	mshShape.material = _material(colAlbedo, bolGlow)
	nodMesh.mesh = mshShape
	nodMesh.position = vc3At
	nodParent.add_child(nodMesh, true)


func _box(nodParent: Node3D, strName: String, vc3Size: Vector3, vc3At: Vector3, colAlbedo: Color, bolGlow: bool = false) -> void:
	var mshBox := BoxMesh.new()
	mshBox.size = vc3Size
	_add(nodParent, strName, mshBox, vc3At, colAlbedo, bolGlow)


func _cylinder(nodParent: Node3D, strName: String, fltRadius: float, fltLength: float, vc3At: Vector3, colAlbedo: Color, bolGlow: bool = false) -> void:
	var mshCyl := CylinderMesh.new()
	mshCyl.top_radius = fltRadius
	mshCyl.bottom_radius = fltRadius
	mshCyl.height = fltLength
	mshCyl.radial_segments = 14
	mshCyl.rings = 1
	_add(nodParent, strName, mshCyl, vc3At, colAlbedo, bolGlow)
