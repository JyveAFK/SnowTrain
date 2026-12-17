extends SceneTree
## Builds the placeholder tunnel portal scene in game/tunnel/placeholders/ from simple
## shapes. The game makes it by id through ModelOverride (id "tunnel/portal" in
## res://model_placeholders.cfg), so your own model in user_models/ replaces it without
## touching this. Each tunnel has two (TunnelPortal, game/tunnel/tunnel_portal.gd).
##
## The contract (for your own model too): metres, origin on the track's centre line at bed
## height in the mouth, -Z pointing into the hill (+Z out along the approach cutting), +Y up.
## Leave the bore open: Tunnel's lining is 6 m wide (walls at x = +-3 up to 3.2 m, then a
## round arch to its crown at 6.2 m), and the ground is cut away round the mouth out to
## 3.4 m from a point 3 m above the bed; the face should cover that edge (reach at least
## 4.5 m out from the middle and up to 7 m). The ground rises behind the face (-Z) steeply.
## Re-running this overwrites the scene.
## godot --headless --path . -s tools/build_tunnel.gd

const STR_FOLDER := "res://game/tunnel/placeholders/"
const COL_STONE := Color(0.5, 0.48, 0.46)
const COL_STONE_DARK := Color(0.4, 0.38, 0.37)
const COL_COPING := Color(0.8, 0.78, 0.74)
const COL_SNOW := Color(0.93, 0.95, 1.0)
const FLT_HALF := 3.0 # Bore half width.
const FLT_SPRING := 3.2 # Where the arch springs from.
const FLT_RING := 0.7 # Width of the arch ring stones.
const FLT_FACE_HALF := 8.0 # Half width of the face.
const FLT_FACE_TOP := 9.0
const FLT_THICK := 1.0

var _dicMaterials := {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	var intErrors := _save(_build_portal(), "portal.tscn")
	quit(1 if intErrors > 0 else 0)


func _save(nodRoot: Node3D, strFile: String) -> int:
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, STR_FOLDER + strFile)
	print("[build_tunnel] %s: %s" % [STR_FOLDER + strFile, "saved" if intErr == OK else error_string(intErr)])
	nodRoot.free()
	return 0 if intErr == OK else 1


## A stone face with a round-arched opening: piers either side, the spandrels over the arch
## built up in slices, a ring of paler arch stones, a coping with snow on top, and short
## buttresses at the outer edges. Its back is at z = -FLT_THICK * 0.5 (against the hill).
func _build_portal() -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = "TunnelPortal"
	var fltZ := FLT_THICK * 0.5 - 0.3 # Face a little out from the mouth.
	var fltBottom := -1.5 # Down into the ground.
	for fltSide: float in [-1.0, 1.0]:
		var fltMid := fltSide * (FLT_HALF + FLT_FACE_HALF) * 0.5
		_box(nodRoot, "Pier", Vector3(FLT_FACE_HALF - FLT_HALF, FLT_FACE_TOP - fltBottom, FLT_THICK), Vector3(fltMid, (FLT_FACE_TOP + fltBottom) * 0.5, fltZ), COL_STONE)
		_box(nodRoot, "Buttress", Vector3(1.2, FLT_FACE_TOP - fltBottom + 0.4, FLT_THICK + 1.2), Vector3(fltSide * (FLT_FACE_HALF - 0.4), (FLT_FACE_TOP + fltBottom) * 0.5 + 0.2, fltZ + 0.4), COL_STONE_DARK)
	# Spandrels: vertical slices from the arch's outside up to the top.
	var intSlices := 12
	var fltW := FLT_HALF * 2.0 / float(intSlices)
	for intI: int in intSlices:
		var fltX := -FLT_HALF + fltW * (float(intI) + 0.5)
		var fltEdge := maxf(absf(fltX) - fltW * 0.5, 0.0)
		var fltArch := FLT_SPRING + sqrt(maxf(FLT_HALF * FLT_HALF - fltEdge * fltEdge, 0.0))
		_box(nodRoot, "Spandrel", Vector3(fltW + 0.02, FLT_FACE_TOP - fltArch, FLT_THICK), Vector3(fltX, (FLT_FACE_TOP + fltArch) * 0.5, fltZ), COL_STONE)
	# Arch ring: voussoirs round the opening, standing a little proud of the face.
	var intStones := 13
	for intI: int in intStones:
		var fltA := PI * (float(intI) + 0.5) / float(intStones)
		var fltR := FLT_HALF + FLT_RING * 0.5
		var nodStone := _box(nodRoot, "ArchStone", Vector3(FLT_RING, 0.72, FLT_THICK + 0.2), Vector3(cos(fltA) * fltR, FLT_SPRING + sin(fltA) * fltR, fltZ + 0.1), COL_COPING if intI == floori(float(intStones) * 0.5) else COL_STONE_DARK)
		nodStone.rotation.z = fltA
	for fltSide: float in [-1.0, 1.0]:
		_box(nodRoot, "Jamb", Vector3(FLT_RING, FLT_SPRING - fltBottom, FLT_THICK + 0.2), Vector3(fltSide * (FLT_HALF + FLT_RING * 0.5), (FLT_SPRING + fltBottom) * 0.5, fltZ + 0.1), COL_STONE_DARK)
	_box(nodRoot, "Coping", Vector3(FLT_FACE_HALF * 2.0 + 0.6, 0.35, FLT_THICK + 0.5), Vector3(0.0, FLT_FACE_TOP + 0.17, fltZ + 0.1), COL_COPING)
	_box(nodRoot, "Coping snow", Vector3(FLT_FACE_HALF * 2.0 + 0.5, 0.18, FLT_THICK + 0.4), Vector3(0.0, FLT_FACE_TOP + 0.43, fltZ + 0.1), COL_SNOW)
	return nodRoot


func _material(colAlbedo: Color) -> StandardMaterial3D:
	var strKey := colAlbedo.to_html()
	if _dicMaterials.has(strKey):
		return _dicMaterials[strKey]
	var matNew := StandardMaterial3D.new()
	matNew.albedo_color = colAlbedo
	matNew.roughness = 0.9
	_dicMaterials[strKey] = matNew
	return matNew


func _box(nodParent: Node3D, strName: String, vc3Size: Vector3, vc3At: Vector3, colAlbedo: Color) -> MeshInstance3D:
	var mshBox := BoxMesh.new()
	mshBox.size = vc3Size
	mshBox.material = _material(colAlbedo)
	var nodMesh := MeshInstance3D.new()
	nodMesh.name = strName
	nodMesh.mesh = mshBox
	nodMesh.position = vc3At
	nodParent.add_child(nodMesh, true)
	return nodMesh
