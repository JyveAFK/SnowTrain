extends SceneTree
## Builds the placeholder junction signal scene in game/junction/placeholders/ from simple
## shapes. The game makes it by id through ModelOverride (id "junction/signal" in
## res://model_placeholders.cfg), so your own model in user_models/ replaces it without
## touching this. The Railway puts one before each set of points (game/railway.gd).
##
## The contract (for your own model too): metres, origin at the foot of the post on the
## ground (bed height), -Z facing the trains coming up to the points. Three children the game
## shows one at a time for the way the points are set (any of them can be left out):
## - Straight: lit when the points are set straight on (the main line).
## - BranchLeft / BranchRight: lit when set for the branch, which is on the train's left /
##   right as it comes up to the points.
## Re-running this overwrites the scene.
## godot --headless --path . -s tools/build_junction.gd

const STR_FOLDER := "res://game/junction/placeholders/"
const COL_POST := Color(0.18, 0.19, 0.22)
const COL_BOARD := Color(0.08, 0.08, 0.1)
const COL_WHITE := Color(1.0, 0.95, 0.8)
const COL_GREEN := Color(0.4, 1.0, 0.55)
const COL_SNOW := Color(0.93, 0.95, 1.0)

var _dicMaterials := {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	var intErrors := _save(_build_signal(), "signal.tscn")
	quit(1 if intErrors > 0 else 0)


func _save(nodRoot: Node3D, strFile: String) -> int:
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, STR_FOLDER + strFile)
	print("[build_junction] %s: %s" % [STR_FOLDER + strFile, "saved" if intErr == OK else error_string(intErr)])
	nodRoot.free()
	return 0 if intErr == OK else 1


## A dark post with a black board; a green lamp at the top for straight on, and a row of
## white lamps slanting up to the left or right (a "feather") for the branch.
func _build_signal() -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = "JunctionSignal"
	_box(nodRoot, "Post", Vector3(0.22, 4.6, 0.22), Vector3(0, 2.3, 0), COL_POST, false)
	_box(nodRoot, "Board", Vector3(1.5, 1.5, 0.1), Vector3(0, 4.25, -0.16), COL_BOARD, false)
	_box(nodRoot, "Cap snow", Vector3(1.5, 0.1, 0.3), Vector3(0, 5.05, -0.1), COL_SNOW, false)
	_lamp(nodRoot, "Straight", Vector3(0, 4.55, -0.24), COL_GREEN, 0.16)
	for intSide: int in [-1, 1]:
		var nodFeather := Node3D.new()
		nodFeather.name = "BranchLeft" if intSide < 0 else "BranchRight"
		nodRoot.add_child(nodFeather)
		_lamp(nodFeather, "Lamp", Vector3(0, 4.55, -0.24), COL_GREEN, 0.16)
		for intI: int in 5:
			# Seen from the train (looking along +Z at the board), its right is -X.
			# Five big lamps slanting up towards the branch's side, easy to read from afar.
			var fltX := -float(intSide) * (0.2 + 0.13 * float(intI))
			_lamp(nodFeather, "Feather%d" % intI, Vector3(fltX, 3.62 + 0.15 * float(intI), -0.24), COL_WHITE, 0.1)
	return nodRoot


func _lamp(nodParent: Node3D, strName: String, vc3At: Vector3, colLight: Color, fltRadius: float) -> void:
	var mshLamp := SphereMesh.new()
	mshLamp.radius = fltRadius
	mshLamp.height = fltRadius * 2.0
	mshLamp.radial_segments = 12
	mshLamp.rings = 6
	mshLamp.material = _material(colLight, true)
	var nodLamp := MeshInstance3D.new()
	nodLamp.name = strName
	nodLamp.mesh = mshLamp
	nodLamp.position = vc3At
	nodParent.add_child(nodLamp, true)


func _material(colAlbedo: Color, bolGlow: bool) -> StandardMaterial3D:
	var strKey := colAlbedo.to_html() + str(bolGlow)
	if _dicMaterials.has(strKey):
		return _dicMaterials[strKey]
	var matNew := StandardMaterial3D.new()
	matNew.albedo_color = colAlbedo
	matNew.roughness = 0.85
	if bolGlow:
		matNew.emission_enabled = true
		matNew.emission = colAlbedo
		matNew.emission_energy_multiplier = 4.5
	_dicMaterials[strKey] = matNew
	return matNew


func _box(nodParent: Node3D, strName: String, vc3Size: Vector3, vc3At: Vector3, colAlbedo: Color, bolGlow: bool) -> void:
	var mshBox := BoxMesh.new()
	mshBox.size = vc3Size
	mshBox.material = _material(colAlbedo, bolGlow)
	var nodMesh := MeshInstance3D.new()
	nodMesh.name = strName
	nodMesh.mesh = mshBox
	nodMesh.position = vc3At
	nodParent.add_child(nodMesh, true)
