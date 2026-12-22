extends SceneTree
## Builds the placeholder people of the arrival scene in game/arrival/placeholders/ from
## simple shapes: the porter (who carries the parcels) and the guard (who blows the whistle).
## Passengers, the people who meet them and the people parcels are for use the station's
## waiting passenger (station/passenger, tools/build_station.gd). The game makes them by id
## through ModelOverride (ids in res://model_placeholders.cfg: "people/porter",
## "people/guard"), so your own models in user_models/ replace them without touching these.
##
## The contract (and for a model of yours that replaces one): metres, origin at the feet,
## -Z is the way they face and walk, about 1.7 m tall. A MeshInstance3D "Coat" is tinted for
## passengers (not these two). An AnimationPlayer with "walk", "idle", "hug" or "wave" is
## played by the scene (game/arrival/walker.gd), and a parcel they carry is held 0.75 m up,
## 0.38 m in front.
## Re-running this overwrites the scenes.
## godot --headless --path . -s tools/build_people.gd

const STR_FOLDER := "res://game/arrival/placeholders/"
const COL_SKIN := Color(0.93, 0.76, 0.62)
const COL_NAVY := Color(0.12, 0.15, 0.27)
const COL_PORTER := Color(0.3, 0.22, 0.16)
const COL_APRON := Color(0.55, 0.44, 0.3)
const COL_GOLD := Color(0.85, 0.68, 0.25)
const COL_RED := Color(0.78, 0.12, 0.1)
const COL_GREEN := Color(0.15, 0.55, 0.25)
const COL_WHITE := Color(0.92, 0.92, 0.9)
const COL_BLACK := Color(0.06, 0.06, 0.07)

var _dicMaterials := {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	var intErrors := 0
	intErrors += _save(_build_porter(), "porter.tscn")
	intErrors += _save(_build_guard(), "guard.tscn")
	intErrors += _save(_build_driver(), "driver.tscn")
	quit(1 if intErrors > 0 else 0)


func _save(nodRoot: Node3D, strFile: String) -> int:
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, STR_FOLDER + strFile)
	print("[build_people] %s: %s" % [STR_FOLDER + strFile, "saved" if intErr == OK else error_string(intErr)])
	nodRoot.free()
	return 0 if intErr == OK else 1


func _root(strName: String) -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = strName
	return nodRoot


## A body: coat (capsule), head, and legs showing under the coat.
func _body(nodRoot: Node3D, colCoat: Color) -> void:
	for fltX: float in [-0.1, 0.1]:
		_cylinder(nodRoot, "Leg", 0.07, 0.4, Vector3(fltX, 0.2, 0), COL_BLACK)
	var mshCoat := CapsuleMesh.new()
	mshCoat.radius = 0.25
	mshCoat.height = 1.2
	_add(nodRoot, "Body", mshCoat, Vector3(0, 0.95, 0), colCoat)
	_sphere(nodRoot, "Head", 0.16, Vector3(0, 1.6, 0), COL_SKIN)


## The porter: brown coat, leather apron and a flat cap.
func _build_porter() -> Node3D:
	var nodRoot := _root("Porter")
	_body(nodRoot, COL_PORTER)
	_box(nodRoot, "Apron", Vector3(0.36, 0.6, 0.05), Vector3(0, 0.85, -0.24), COL_APRON)
	_cylinder(nodRoot, "Cap", 0.17, 0.08, Vector3(0, 1.74, 0), COL_PORTER.darkened(0.3))
	_box(nodRoot, "Peak", Vector3(0.24, 0.03, 0.12), Vector3(0, 1.71, -0.17), COL_PORTER.darkened(0.4))
	return nodRoot


## The guard: navy coat with gold buttons, a peaked cap with a gold band, a whistle on a
## chain and a green flag in one hand.
func _build_guard() -> Node3D:
	var nodRoot := _root("Guard")
	_body(nodRoot, COL_NAVY)
	for intI: int in 3:
		_sphere(nodRoot, "Button", 0.025, Vector3(0, 1.25 - float(intI) * 0.18, -0.25), COL_GOLD)
	_cylinder(nodRoot, "Cap", 0.18, 0.12, Vector3(0, 1.77, 0), COL_NAVY)
	_cylinder(nodRoot, "Band", 0.185, 0.04, Vector3(0, 1.73, 0), COL_GOLD)
	_box(nodRoot, "Peak", Vector3(0.26, 0.03, 0.14), Vector3(0, 1.72, -0.19), COL_BLACK)
	_box(nodRoot, "Whistle", Vector3(0.05, 0.03, 0.08), Vector3(0.08, 1.38, -0.25), COL_GOLD)
	_cylinder(nodRoot, "FlagStick", 0.012, 0.7, Vector3(0.34, 1.1, -0.1), COL_WHITE)
	_box(nodRoot, "Flag", Vector3(0.02, 0.22, 0.3), Vector3(0.34, 1.33, -0.26), COL_GREEN)
	return nodRoot


## The driver: blue overalls, a red neckerchief, a soft cap and a mug of coffee.
func _build_driver() -> Node3D:
	var nodRoot := _root("Driver")
	_body(nodRoot, Color(0.2, 0.3, 0.5))
	_cylinder(nodRoot, "Neckerchief", 0.17, 0.08, Vector3(0, 1.43, 0), Color(0.72, 0.16, 0.14))
	_cylinder(nodRoot, "Cap", 0.18, 0.1, Vector3(0, 1.75, 0), COL_BLACK)
	_box(nodRoot, "Peak", Vector3(0.24, 0.03, 0.14), Vector3(0, 1.71, -0.19), COL_BLACK)
	var nodArm := _cylinder(nodRoot, "Arm", 0.06, 0.42, Vector3(-0.24, 1.18, -0.16), Color(0.2, 0.3, 0.5))
	nodArm.rotation.x = -1.1
	_cylinder(nodRoot, "Mug", 0.05, 0.11, Vector3(-0.24, 1.32, -0.36), COL_WHITE)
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
