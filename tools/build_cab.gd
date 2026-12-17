extends SceneTree
## Builds the placeholder cab lever scenes in game/cab/placeholders/ from simple shapes: the
## throttle (a brass lever on a black housing), the reverser (a brass lever on a red
## quadrant) and the points lever (a red lever on a red disc). The HUD makes them by id
## through ModelOverride ("cab/throttle", "cab/reverser", "cab/points_lever" in
## res://model_placeholders.cfg), so your own models in user_models/ replace them.
##
## The contract (for your own model too): metres, origin at the base, about half a metre
## tall, seen from the +X side (-Z is to the right on screen). A Node3D "Lever" is the
## pivot: the game turns it about its own X axis from the pose it has in the scene (upright
## here), leaning its top towards -Z for power / forwards / the right-hand track and +Z for
## brake / reverse / the left-hand track (CabModelView.set_lever()).
## Re-running this overwrites the scenes.
## godot --headless --path . -s tools/build_cab.gd

const STR_FOLDER := "res://game/cab/placeholders/"
const COL_BLACK := Color(0.06, 0.06, 0.07)
const COL_IRON := Color(0.16, 0.17, 0.19)
const COL_BRASS := Color(0.8, 0.6, 0.26)
const COL_RED := Color(0.6, 0.09, 0.08)
const COL_RED_DARK := Color(0.42, 0.07, 0.07)
const COL_STEEL := Color(0.55, 0.56, 0.58)
const COL_WHITE := Color(0.92, 0.9, 0.84)

var _dicMaterials := {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	var intErrors := 0
	intErrors += _save(_build_throttle(), "throttle.tscn")
	intErrors += _save(_build_reverser(), "reverser.tscn")
	intErrors += _save(_build_points_lever(), "points_lever.tscn")
	quit(1 if intErrors > 0 else 0)


func _save(nodRoot: Node3D, strFile: String) -> int:
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, STR_FOLDER + strFile)
	print("[build_cab] %s: %s" % [STR_FOLDER + strFile, "saved" if intErr == OK else error_string(intErr)])
	nodRoot.free()
	return 0 if intErr == OK else 1


func _root(strName: String) -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = strName
	return nodRoot


func _lever(nodParent: Node3D, vc3At: Vector3) -> Node3D:
	var nodLever := Node3D.new()
	nodLever.name = "Lever"
	nodLever.position = vc3At
	nodParent.add_child(nodLever, true)
	return nodLever


# ---------------------------------------------------------------- the levers

## A round black housing on a plate, with a brass lever on top and a notched brass quadrant
## behind it (marks at brake, coast and power).
func _build_throttle() -> Node3D:
	var nodRoot := _root("Throttle")
	_box(nodRoot, "Plate", Vector3(0.34, 0.03, 0.42), Vector3(0, 0.015, 0), COL_IRON)
	_cylinder(nodRoot, "Housing", 0.13, 0.2, Vector3(0, 0.13, 0), COL_BLACK, Vector3.ZERO, 0.3)
	_cylinder(nodRoot, "Cap", 0.095, 0.05, Vector3(0, 0.255, 0), COL_BLACK, Vector3.ZERO, 0.3)
	for intI: int in 6:
		var fltA := TAU * float(intI) / 6.0
		_cylinder(nodRoot, "Bolt", 0.012, 0.025, Vector3(cos(fltA) * 0.115, 0.24, sin(fltA) * 0.115), COL_BRASS, Vector3.ZERO, 0.6)
	# The quadrant: an arc of brass behind the lever (from the camera), with three marks.
	for intI: int in 11:
		var fltA := deg_to_rad(lerpf(-46.0, 46.0, float(intI) / 10.0))
		var vc3P := Vector3(-0.035, 0.27 + cos(fltA) * 0.3, -sin(fltA) * 0.3)
		var nodSeg := _box(nodRoot, "Quadrant", Vector3(0.012, 0.022, 0.056), vc3P, COL_BRASS, 0.6)
		nodSeg.rotation.x = -fltA
	for fltDeg: float in [-40.0, 0.0, 40.0]:
		var fltA := deg_to_rad(fltDeg)
		var nodMark := _box(nodRoot, "Mark", Vector3(0.014, 0.05, 0.012), Vector3(-0.033, 0.27 + cos(fltA) * 0.33, -sin(fltA) * 0.33), COL_WHITE if fltDeg == 0.0 else COL_BRASS, 0.3)
		nodMark.rotation.x = -fltA
	var nodLever := _lever(nodRoot, Vector3(0, 0.27, 0))
	_sphere(nodLever, "Boss", 0.045, Vector3.ZERO, COL_BRASS)
	_box(nodLever, "Arm", Vector3(0.036, 0.27, 0.032), Vector3(0, 0.15, 0), COL_BRASS, 0.7)
	_cylinder(nodLever, "Grip", 0.026, 0.09, Vector3(0, 0.3, 0), COL_BRASS, Vector3.ZERO, 0.7)
	_sphere(nodLever, "Knob", 0.036, Vector3(0, 0.35, 0), COL_BRASS)
	return nodRoot


## A red pedestal with a red quadrant (two curved plates) and a long brass lever between them
## with a latch handle at the top.
func _build_reverser() -> Node3D:
	var nodRoot := _root("Reverser")
	_box(nodRoot, "Pedestal", Vector3(0.2, 0.14, 0.3), Vector3(0, 0.07, 0), COL_RED_DARK, 0.2)
	_cylinder(nodRoot, "Hub", 0.05, 0.16, Vector3(0, 0.12, 0), COL_RED, Vector3(0, 0, 90), 0.3)
	for fltX: float in [-0.04, 0.04]:
		for intI: int in 13:
			var fltA := deg_to_rad(lerpf(-36.0, 36.0, float(intI) / 12.0))
			var vc3P := Vector3(fltX, 0.12 + cos(fltA) * 0.36, -sin(fltA) * 0.36)
			var nodSeg := _box(nodRoot, "Quadrant", Vector3(0.022, 0.05, 0.07), vc3P, COL_RED, 0.3)
			nodSeg.rotation.x = -fltA
		# Two struts from the hub up to the quadrant.
		for fltDeg: float in [-26.0, 26.0]:
			var fltA := deg_to_rad(fltDeg)
			var nodStrut := _box(nodRoot, "Strut", Vector3(0.02, 0.34, 0.03), Vector3(fltX, 0.12 + cos(fltA) * 0.18, -sin(fltA) * 0.18), COL_RED, 0.3)
			nodStrut.rotation.x = -fltA
	var nodLever := _lever(nodRoot, Vector3(0, 0.12, 0))
	_box(nodLever, "Bar", Vector3(0.03, 0.5, 0.042), Vector3(0, 0.25, 0), COL_BRASS, 0.7)
	_box(nodLever, "Latch", Vector3(0.018, 0.22, 0.02), Vector3(0, 0.36, 0.035), COL_BRASS, 0.7)
	_cylinder(nodLever, "Handle", 0.02, 0.16, Vector3(0.05, 0.47, 0), COL_BRASS, Vector3(0, 0, 90), 0.7)
	_cylinder(nodLever, "Pin", 0.03, 0.12, Vector3.ZERO, COL_STEEL, Vector3(0, 0, 90), 0.7)
	return nodRoot


## A black box with a red disc on its side and a red lever with a steel handle in front of it.
func _build_points_lever() -> Node3D:
	var nodRoot := _root("PointsLever")
	_box(nodRoot, "Box", Vector3(0.16, 0.12, 0.3), Vector3(0, 0.06, 0), COL_IRON)
	_cylinder(nodRoot, "Disc", 0.25, 0.025, Vector3(-0.03, 0.17, 0), COL_RED, Vector3(0, 0, 90), 0.3)
	for fltDeg: float in [-32.0, 32.0]:
		var fltA := deg_to_rad(fltDeg)
		var nodStop := _box(nodRoot, "Stop", Vector3(0.03, 0.05, 0.03), Vector3(-0.01, 0.17 + cos(fltA) * 0.22, -sin(fltA) * 0.22), COL_STEEL, 0.6)
		nodStop.rotation.x = -fltA
	var nodLever := _lever(nodRoot, Vector3(0.0, 0.17, 0))
	_cylinder(nodLever, "Hub", 0.06, 0.06, Vector3(0.02, 0, 0), COL_RED, Vector3(0, 0, 90), 0.3)
	_box(nodLever, "Arm", Vector3(0.03, 0.3, 0.05), Vector3(0.03, 0.16, 0), COL_RED, 0.3)
	_cylinder(nodLever, "Handle", 0.022, 0.13, Vector3(0.09, 0.29, 0), COL_STEEL, Vector3(0, 0, 90), 0.6)
	_cylinder(nodLever, "Nut", 0.028, 0.03, Vector3(0.06, 0, 0), COL_STEEL, Vector3(0, 0, 90), 0.7)
	return nodRoot


# ---------------------------------------------------------------- helpers

func _material(colAlbedo: Color, fltMetal: float) -> StandardMaterial3D:
	var strKey := "%s%.2f" % [colAlbedo.to_html(), fltMetal]
	if _dicMaterials.has(strKey):
		return _dicMaterials[strKey]
	var matNew := StandardMaterial3D.new()
	matNew.albedo_color = colAlbedo
	matNew.metallic = fltMetal
	matNew.roughness = lerpf(0.75, 0.35, fltMetal)
	_dicMaterials[strKey] = matNew
	return matNew


func _add(nodParent: Node3D, strName: String, mshShape: PrimitiveMesh, vc3At: Vector3, colAlbedo: Color, fltMetal: float) -> MeshInstance3D:
	var nodMesh := MeshInstance3D.new()
	nodMesh.name = strName
	mshShape.material = _material(colAlbedo, fltMetal)
	nodMesh.mesh = mshShape
	nodMesh.position = vc3At
	nodParent.add_child(nodMesh, true)
	return nodMesh


func _box(nodParent: Node3D, strName: String, vc3Size: Vector3, vc3At: Vector3, colAlbedo: Color, fltMetal: float = 0.0) -> MeshInstance3D:
	var mshBox := BoxMesh.new()
	mshBox.size = vc3Size
	return _add(nodParent, strName, mshBox, vc3At, colAlbedo, fltMetal)


## A cylinder, upright unless turned by vc3Degrees.
func _cylinder(nodParent: Node3D, strName: String, fltRadius: float, fltLength: float, vc3At: Vector3, colAlbedo: Color, vc3Degrees: Vector3 = Vector3.ZERO, fltMetal: float = 0.0) -> MeshInstance3D:
	var mshCyl := CylinderMesh.new()
	mshCyl.top_radius = fltRadius
	mshCyl.bottom_radius = fltRadius
	mshCyl.height = fltLength
	mshCyl.radial_segments = 20
	mshCyl.rings = 1
	var nodMesh := _add(nodParent, strName, mshCyl, vc3At, colAlbedo, fltMetal)
	nodMesh.rotation_degrees = vc3Degrees
	return nodMesh


func _sphere(nodParent: Node3D, strName: String, fltRadius: float, vc3At: Vector3, colAlbedo: Color) -> MeshInstance3D:
	var mshSphere := SphereMesh.new()
	mshSphere.radius = fltRadius
	mshSphere.height = fltRadius * 2.0
	mshSphere.radial_segments = 16
	mshSphere.rings = 8
	return _add(nodParent, strName, mshSphere, vc3At, colAlbedo, 0.7)
