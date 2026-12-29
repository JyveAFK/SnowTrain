extends SceneTree
## Builds the placeholders of the regulars (game/arrival/regulars.gd) in game/arrival/placeholders/, each easy
## to tell from the other passengers, and of what goes with them: the letter and the tea trolley. The game
## makes them by id through ModelOverride (res://model_placeholders.cfg: "people/barnaby", ...), so your own
## models replace them without touching these.
##
## The contract is the porter's (tools/build_people.gd): metres, origin at the feet, -Z is forward, animations by
## name (PersonMoves). Heights: Regulars.DIC_PEOPLE, for the bubbles over their heads. Felix and Clementine have
## their accordion and drum on them ("play"). Biscuit is a dog: "idle", "walk", "run", "sit" and "cheer" do.
## The letter is about 0.3 m wide; the trolley 1.1 m long (X), served from its +Z side.
## Re-running this overwrites the scenes.
## godot --headless --path . -s tools/build_regulars.gd

const PLACEHOLDER_MOVES := preload("res://tools/placeholder_moves.gd")
const STR_FOLDER := "res://game/arrival/placeholders/"
const COL_SKIN := Color(0.93, 0.76, 0.62)
const COL_BROWN_SKIN := Color(0.62, 0.42, 0.29)
const COL_BLACK := Color(0.06, 0.06, 0.07)
const COL_WHITE := Color(0.94, 0.93, 0.9)
const COL_GOLD := Color(0.85, 0.68, 0.25)
const COL_WOOD := Color(0.5, 0.31, 0.17)
const COL_RED := Color(0.75, 0.13, 0.12)

var _dicMaterials := {}


func _init() -> void:
	quit(1 if _build_all() > 0 else 0)


## Everything this builds; returns how many went wrong. (tools/build_stories.gd has its own.)
func _build_all() -> int:
	var intErrors := 0
	intErrors += _save(_build_barnaby(), "barnaby.tscn")
	intErrors += _save(_build_marigold(), "marigold.tscn")
	intErrors += _save(_build_poppy(), "poppy.tscn")
	intErrors += _save(_build_biscuit(), "biscuit.tscn")
	intErrors += _save(_build_juniper(), "juniper.tscn")
	intErrors += _save(_build_pemberton(), "pemberton.tscn")
	intErrors += _save(_build_felix(), "felix.tscn")
	intErrors += _save(_build_clementine(), "clementine.tscn")
	intErrors += _save(_build_letter(), "letter.tscn")
	intErrors += _save(_build_trolley(), "tea_trolley.tscn")
	return intErrors


func _save(nodRoot: Node3D, strFile: String) -> int:
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, STR_FOLDER + strFile)
	print("[build_regulars] %s: %s" % [STR_FOLDER + strFile, "saved" if intErr == OK else error_string(intErr)])
	nodRoot.free()
	return 0 if intErr == OK else 1


func _root(strName: String) -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = strName
	return nodRoot


## A person of 1.6 m to the top of the head, in a coat fltWide round. Returns the "Body" to dress.
func _person(nodRoot: Node3D, colCoat: Color, colSleeve: Color, colSkin: Color, fltWide: float = 0.24) -> Node3D:
	var nodBody := _root("Body")
	nodRoot.add_child(nodBody)
	var mshCoat := CapsuleMesh.new()
	mshCoat.radius = fltWide
	mshCoat.height = 1.0
	_add(nodBody, "Outfit", mshCoat, Vector3(0, 0.82, 0), colCoat)
	_sphere(nodBody, "Head", 0.17, Vector3(0, 1.45, 0), colSkin)
	for fltX: float in [-0.06, 0.06]:
		_sphere(nodBody, "Eye", 0.022, Vector3(fltX, 1.48, -0.155), COL_BLACK)
	PLACEHOLDER_MOVES.limbs(nodBody, 1.18, _material(colSleeve), _material(colSkin), _material(COL_BLACK))
	PLACEHOLDER_MOVES.moves(nodRoot)
	return nodBody


## Barnaby, who writes letters: green tweed, a white beard and a flat cap.
func _build_barnaby() -> Node3D:
	var nodRoot := _root("Barnaby")
	var nodBody := _person(nodRoot, Color(0.32, 0.4, 0.22), Color(0.27, 0.34, 0.18), COL_SKIN, 0.27)
	_sphere(nodBody, "Beard", 0.14, Vector3(0, 1.36, -0.09), COL_WHITE)
	_cylinder(nodBody, "Cap", 0.2, 0.2, 0.08, Vector3(0, 1.6, -0.02), Color(0.42, 0.3, 0.18))
	_box(nodBody, "Peak", Vector3(0.26, 0.03, 0.12), Vector3(0, 1.57, -0.21), Color(0.36, 0.25, 0.15))
	_box(nodBody, "Bow tie", Vector3(0.16, 0.07, 0.04), Vector3(0, 1.2, -0.24), COL_RED)
	return nodRoot


## Marigold, who they are for: a yellow dress and a wide straw hat with a flower.
func _build_marigold() -> Node3D:
	var nodRoot := _root("Marigold")
	var nodBody := _person(nodRoot, Color(0.95, 0.72, 0.14), Color(0.95, 0.72, 0.14), COL_BROWN_SKIN)
	_cylinder(nodBody, "Skirt", 0.2, 0.36, 0.5, Vector3(0, 0.6, 0), Color(0.95, 0.72, 0.14))
	_sphere(nodBody, "Hair", 0.19, Vector3(0, 1.46, 0.05), Color(0.2, 0.12, 0.08))
	_cylinder(nodBody, "Brim", 0.34, 0.34, 0.025, Vector3(0, 1.58, 0), Color(0.9, 0.8, 0.52))
	_cylinder(nodBody, "Crown", 0.15, 0.18, 0.13, Vector3(0, 1.65, 0), Color(0.9, 0.8, 0.52))
	_sphere(nodBody, "Flower", 0.075, Vector3(0.14, 1.65, -0.13), Color(0.88, 0.3, 0.12))
	return nodRoot


## Poppy, a child in a red raincoat with a pointed hood and yellow boots.
func _build_poppy() -> Node3D:
	var nodRoot := _root("Poppy")
	var nodBody := _person(nodRoot, COL_RED, COL_RED, COL_SKIN, 0.25)
	_cylinder(nodBody, "Hem", 0.24, 0.33, 0.35, Vector3(0, 0.55, 0), COL_RED)
	_sphere(nodBody, "Hood", 0.215, Vector3(0, 1.47, 0.06), COL_RED)
	_cylinder(nodBody, "Point", 0.01, 0.16, 0.26, Vector3(0, 1.7, 0.08), COL_RED)
	for strLeg: String in ["LegL", "LegR"]:
		_box(nodBody.get_node(strLeg) as Node3D, "Boot", Vector3(0.17, 0.22, 0.26), Vector3(0, -0.39, -0.03), Color(0.96, 0.78, 0.15))
	return _shrink(nodRoot, 0.66)


## The whole of it smaller, with its feet still on the ground (its animations stay as they are).
func _shrink(nodRoot: Node3D, fltSize: float) -> Node3D:
	var nodOuter := _root(nodRoot.name)
	nodRoot.name = "Figure"
	nodRoot.scale = Vector3.ONE * fltSize
	nodOuter.add_child(nodRoot)
	return nodOuter


## Biscuit the dog: ginger and white, with floppy ears and a blue collar.
func _build_biscuit() -> Node3D:
	return _dog("Biscuit", Color(0.78, 0.47, 0.2), Color(0.5, 0.27, 0.1), Color(0.15, 0.35, 0.75))


func _dog(strName: String, colFur: Color, colEar: Color, colCollar: Color) -> Node3D:
	var nodRoot := _root(strName)
	var nodBody := _root("Body")
	nodRoot.add_child(nodBody)
	var mshBack := CapsuleMesh.new()
	mshBack.radius = 0.13
	mshBack.height = 0.56
	var nodBack := _add(nodBody, "Back", mshBack, Vector3(0, 0.36, 0), colFur)
	nodBack.rotation.x = PI * 0.5
	_sphere(nodBody, "Chest", 0.12, Vector3(0, 0.34, -0.19), COL_WHITE)
	_sphere(nodBody, "Head", 0.13, Vector3(0, 0.55, -0.3), colFur)
	_box(nodBody, "Snout", Vector3(0.1, 0.08, 0.13), Vector3(0, 0.51, -0.42), COL_WHITE)
	_sphere(nodBody, "Nose", 0.028, Vector3(0, 0.55, -0.485), COL_BLACK)
	for fltX: float in [-1.0, 1.0]:
		_box(nodBody, "Ear", Vector3(0.04, 0.16, 0.09), Vector3(0.13 * fltX, 0.54, -0.28), colEar)
		_sphere(nodBody, "Eye", 0.02, Vector3(0.05 * fltX, 0.59, -0.415), COL_BLACK)
	_cylinder(nodBody, "Collar", 0.115, 0.115, 0.04, Vector3(0, 0.45, -0.24), colCollar)
	for arrLeg: Array in [["ArmL", -0.08, -0.17], ["ArmR", 0.08, -0.17], ["LegL", -0.08, 0.17], ["LegR", 0.08, 0.17]]:
		var nodLeg := _root(str(arrLeg[0]))
		nodLeg.position = Vector3(arrLeg[1], 0.28, arrLeg[2])
		nodBody.add_child(nodLeg)
		_cylinder(nodLeg, "Leg", 0.035, 0.035, 0.28, Vector3(0, -0.14, 0), COL_WHITE)
	var nodTail := _root("Tail")
	nodTail.position = Vector3(0, 0.44, 0.26)
	nodBody.add_child(nodTail)
	var nodWag := _cylinder(nodTail, "Wag", 0.025, 0.035, 0.24, Vector3(0, 0.09, 0.06), colFur)
	nodWag.rotation.x = 0.6
	PLACEHOLDER_MOVES.dog_moves(nodRoot)
	return nodRoot


## Juniper, who dreams of a tea trolley: teal, with a white apron and a bun.
func _build_juniper() -> Node3D:
	var nodRoot := _root("Juniper")
	var nodBody := _person(nodRoot, Color(0.1, 0.48, 0.48), Color(0.1, 0.48, 0.48), COL_SKIN)
	_box(nodBody, "Apron", Vector3(0.36, 0.7, 0.05), Vector3(0, 0.78, -0.23), COL_WHITE)
	_box(nodBody, "Bib", Vector3(0.24, 0.24, 0.05), Vector3(0, 1.16, -0.21), COL_WHITE)
	_sphere(nodBody, "Hair", 0.19, Vector3(0, 1.48, 0.04), Color(0.5, 0.2, 0.09))
	_sphere(nodBody, "Bun", 0.1, Vector3(0, 1.67, 0.07), Color(0.5, 0.2, 0.09))
	return nodRoot


## Mr Pemberton, who has the money: tall, black coat, top hat, moustache and a gold watch chain.
func _build_pemberton() -> Node3D:
	var nodRoot := _root("Pemberton")
	var nodBody := _person(nodRoot, Color(0.13, 0.13, 0.17), Color(0.13, 0.13, 0.17), COL_BROWN_SKIN, 0.25)
	_box(nodBody, "Waistcoat", Vector3(0.22, 0.5, 0.05), Vector3(0, 0.98, -0.225), Color(0.5, 0.1, 0.18))
	_box(nodBody, "Chain", Vector3(0.2, 0.025, 0.06), Vector3(0, 0.92, -0.235), COL_GOLD)
	_box(nodBody, "Moustache", Vector3(0.2, 0.045, 0.04), Vector3(0, 1.4, -0.165), COL_WHITE)
	_cylinder(nodBody, "Brim", 0.25, 0.25, 0.025, Vector3(0, 1.58, 0), COL_BLACK)
	_cylinder(nodBody, "Hat", 0.17, 0.16, 0.3, Vector3(0, 1.74, 0), COL_BLACK)
	_cylinder(nodBody, "Band", 0.166, 0.166, 0.05, Vector3(0, 1.62, 0), Color(0.5, 0.1, 0.18))
	return nodRoot


## Felix, with his accordion: purple waistcoat and a beret.
func _build_felix() -> Node3D:
	var nodRoot := _root("Felix")
	var nodBody := _person(nodRoot, Color(0.42, 0.2, 0.52), COL_WHITE, COL_SKIN)
	_cylinder(nodBody, "Beret", 0.21, 0.17, 0.07, Vector3(0.03, 1.6, 0), COL_BLACK)
	_box(nodBody, "Moustache", Vector3(0.13, 0.03, 0.04), Vector3(0, 1.4, -0.165), COL_BLACK)
	for intI: int in 5:
		_box(nodBody, "Bellows", Vector3(0.05, 0.3 if intI % 2 == 0 else 0.25, 0.17), Vector3(-0.1 + 0.05 * float(intI), 1.0, -0.33), COL_WHITE if intI % 2 == 0 else COL_BLACK)
	for fltX: float in [-0.19, 0.19]:
		_box(nodBody, "Accordion", Vector3(0.13, 0.34, 0.2), Vector3(fltX, 1.0, -0.33), COL_RED)
	return nodRoot


## Clementine, with her drum: an orange coat and two long plaits.
func _build_clementine() -> Node3D:
	var nodRoot := _root("Clementine")
	var nodBody := _person(nodRoot, Color(0.93, 0.45, 0.1), Color(0.93, 0.45, 0.1), COL_BROWN_SKIN)
	_sphere(nodBody, "Hair", 0.19, Vector3(0, 1.49, 0.04), COL_BLACK)
	for fltX: float in [-0.19, 0.19]:
		_cylinder(nodBody, "Plait", 0.045, 0.03, 0.42, Vector3(fltX, 1.27, -0.02), COL_BLACK)
		_sphere(nodBody, "Ribbon", 0.05, Vector3(fltX, 1.07, -0.02), Color(0.2, 0.5, 0.85))
	_cylinder(nodBody, "Drum", 0.2, 0.2, 0.22, Vector3(0, 0.82, -0.42), Color(0.2, 0.4, 0.75))
	for fltY: float in [0.71, 0.93]:
		_cylinder(nodBody, "Rim", 0.21, 0.21, 0.03, Vector3(0, fltY, -0.42), COL_GOLD)
	_cylinder(nodBody, "Skin", 0.19, 0.19, 0.01, Vector3(0, 0.95, -0.42), COL_WHITE)
	return nodRoot


## An envelope with a red seal, held upright.
func _build_letter() -> Node3D:
	var nodRoot := _root("Letter")
	_box(nodRoot, "Envelope", Vector3(0.52, 0.36, 0.02), Vector3(0, 0.36, 0), COL_WHITE)
	for fltX: float in [-1.0, 1.0]:
		var nodFlap := _box(nodRoot, "Flap", Vector3(0.3, 0.015, 0.03), Vector3(0.125 * fltX, 0.44, 0), Color(0.6, 0.55, 0.5))
		nodFlap.rotation.z = 0.55 * fltX
	var nodSeal := _cylinder(nodRoot, "Seal", 0.05, 0.05, 0.04, Vector3(0, 0.35, 0), COL_RED)
	nodSeal.rotation.x = PI * 0.5
	return nodRoot


## A tea trolley: two shelves on wheels under a striped awning, an urn, cups and a cake.
func _build_trolley() -> Node3D:
	var nodRoot := _root("TeaTrolley")
	_box(nodRoot, "Top", Vector3(1.1, 0.05, 0.55), Vector3(0, 0.88, 0), COL_WOOD)
	_box(nodRoot, "Front", Vector3(1.06, 0.55, 0.04), Vector3(0, 0.58, -0.24), Color(0.12, 0.45, 0.42))
	_box(nodRoot, "Shelf", Vector3(1.06, 0.04, 0.5), Vector3(0, 0.34, 0), COL_WOOD)
	for fltX: float in [-0.5, 0.5]:
		for fltZ: float in [-0.22, 0.22]:
			_cylinder(nodRoot, "Post", 0.02, 0.02, 1.95, Vector3(fltX, 1.05, fltZ), COL_WHITE)
			var nodWheel := _cylinder(nodRoot, "Wheel", 0.12, 0.12, 0.05, Vector3(fltX, 0.12, fltZ), COL_BLACK)
			nodWheel.rotation.z = PI * 0.5
	for intI: int in 6:
		var nodStripe := _box(nodRoot, "Awning", Vector3(0.205, 0.04, 0.8), Vector3(-0.5125 + 0.205 * float(intI), 2.04, -0.05), COL_RED if intI % 2 == 0 else COL_WHITE)
		nodStripe.rotation.x = -0.18
	_cylinder(nodRoot, "Urn", 0.13, 0.15, 0.36, Vector3(-0.32, 1.09, 0.05), Color(0.8, 0.55, 0.3))
	_sphere(nodRoot, "Lid", 0.12, Vector3(-0.32, 1.28, 0.05), COL_GOLD)
	for intI: int in 3:
		_cylinder(nodRoot, "Cup", 0.05, 0.035, 0.08, Vector3(-0.05 + 0.13 * float(intI), 0.95, -0.14), COL_WHITE)
	_cylinder(nodRoot, "Cake", 0.13, 0.13, 0.1, Vector3(0.36, 0.96, 0.08), Color(0.9, 0.62, 0.66))
	return nodRoot


# ---------------------------------------------------------------- helpers

func _material(colAlbedo: Color) -> StandardMaterial3D:
	var strKey := colAlbedo.to_html()
	if not _dicMaterials.has(strKey):
		var matNew := StandardMaterial3D.new()
		matNew.albedo_color = colAlbedo
		matNew.roughness = 0.8
		_dicMaterials[strKey] = matNew
	return _dicMaterials[strKey]


func _add(nodParent: Node3D, strName: String, mshShape: PrimitiveMesh, vc3At: Vector3, colAlbedo: Color) -> MeshInstance3D:
	var nodMesh := MeshInstance3D.new()
	nodMesh.name = strName
	mshShape.material = _material(colAlbedo)
	nodMesh.mesh = mshShape
	nodMesh.position = vc3At
	nodParent.add_child(nodMesh, true)
	return nodMesh


func _box(nodParent: Node3D, strName: String, vc3Size: Vector3, vc3At: Vector3, colAlbedo: Color) -> MeshInstance3D:
	var mshBox := BoxMesh.new()
	mshBox.size = vc3Size
	return _add(nodParent, strName, mshBox, vc3At, colAlbedo)


func _cylinder(nodParent: Node3D, strName: String, fltTop: float, fltBottom: float, fltLength: float, vc3At: Vector3, colAlbedo: Color) -> MeshInstance3D:
	var mshCyl := CylinderMesh.new()
	mshCyl.top_radius = fltTop
	mshCyl.bottom_radius = fltBottom
	mshCyl.height = fltLength
	mshCyl.radial_segments = 14
	mshCyl.rings = 1
	return _add(nodParent, strName, mshCyl, vc3At, colAlbedo)


func _sphere(nodParent: Node3D, strName: String, fltRadius: float, vc3At: Vector3, colAlbedo: Color) -> MeshInstance3D:
	var mshSphere := SphereMesh.new()
	mshSphere.radius = fltRadius
	mshSphere.height = fltRadius * 2.0
	mshSphere.radial_segments = 14
	mshSphere.rings = 7
	return _add(nodParent, strName, mshSphere, vc3At, colAlbedo)
