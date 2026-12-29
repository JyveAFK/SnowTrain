extends SceneTree
## Builds the placeholder bridge and level crossing scenes in game/crossing/placeholders/
## from simple shapes. The game makes them by id through ModelOverride (ids in
## res://model_placeholders.cfg, e.g. "bridge/deck"), so your own models in user_models/
## replace them without touching these. The Crossing node (game/crossing/crossing.gd) lays
## them out where the line crosses itself.
##
## The contract for each (and for a model of yours that replaces one): metres, -Z points
## along the track the piece belongs to, and
## - bridge/deck: one length of deck, FLT_DECK_LENGTH (10 m) long, origin on the centre
##   line at the middle of its length, at bed height (the ballast sits on its top, 0.3 m
##   below that; keep the top 10 m wide for the ballast's shoulders). Laid end to end along
##   the span, tilted with the grade.
## - bridge/pier: a column under the deck, origin at its top centre (1.5 m under the bed),
##   reaching 1 m down; the game stretches it in y down to the ground below.
## - bridge/abutment: the stone end where the deck meets the ground, origin on the centre
##   line at bed height at the end of the deck, -Z pointing out over the gap. Reach well down
##   (the ground drops away steeply under it).
## - crossing/diamond: boards between and beside the rails where the line crosses itself
##   level, origin where the centre lines meet at bed height; placed once along each track.
## Re-running this overwrites the scenes.
## godot --headless --path . -s tools/build_crossing.gd

const STR_FOLDER := "res://game/crossing/placeholders/"
const FLT_DECK_LENGTH := 10.0
const COL_STONE := Color(0.52, 0.5, 0.48)
const COL_STONE_DARK := Color(0.38, 0.36, 0.35)
const COL_COPING := Color(0.8, 0.78, 0.74)
const COL_IRON := Color(0.2, 0.24, 0.3)
const COL_SNOW := Color(0.93, 0.95, 1.0)
const COL_WOOD := Color(0.4, 0.3, 0.2)

var _dicMaterials := {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER)
	var intErrors := 0
	intErrors += _save(_build_deck(), "bridge_deck.tscn")
	intErrors += _save(_build_pier(), "bridge_pier.tscn")
	intErrors += _save(_build_abutment(), "bridge_abutment.tscn")
	intErrors += _save(_build_diamond(), "crossing_diamond.tscn")
	quit(1 if intErrors > 0 else 0)


func _save(nodRoot: Node3D, strFile: String) -> int:
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, STR_FOLDER + strFile)
	print("[build_crossing] %s: %s" % [STR_FOLDER + strFile, "saved" if intErr == OK else error_string(intErr)])
	nodRoot.free()
	return 0 if intErr == OK else 1


func _root(strName: String) -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = strName
	return nodRoot


# ---------------------------------------------------------------- the pieces (-Z along the track)

## A stone-faced deck with an iron girder each side and low parapets with snowy copings.
## A little longer than FLT_DECK_LENGTH so lengths overlap on curves.
func _build_deck() -> Node3D:
	var nodRoot := _root("BridgeDeck")
	var fltLong := FLT_DECK_LENGTH + 0.4
	_box(nodRoot, "Slab", Vector3(9.62, 1.2, fltLong), Vector3(0, -0.9, 0), COL_STONE)
	for fltX: float in [-1.0, 1.0]:
		_box(nodRoot, "Girder", Vector3(0.3, 1.5, fltLong), Vector3(fltX * 4.95, -1.05, 0), COL_IRON)
		_box(nodRoot, "Parapet", Vector3(0.5, 1.2, fltLong), Vector3(fltX * 4.85, 0.3, 0), COL_STONE_DARK)
		_box(nodRoot, "Coping", Vector3(0.6, 0.12, fltLong), Vector3(fltX * 4.85, 0.96, 0), COL_COPING)
		_box(nodRoot, "Coping snow", Vector3(0.56, 0.1, fltLong), Vector3(fltX * 4.85, 1.07, 0), COL_SNOW)
	return nodRoot


## A tapering stone pier (the game stretches it in y).
func _build_pier() -> Node3D:
	var nodRoot := _root("BridgePier")
	_box(nodRoot, "Column", Vector3(7.0, 1.0, 2.4), Vector3(0, -0.5, 0), COL_STONE)
	_box(nodRoot, "Cap", Vector3(8.2, 0.1, 2.9), Vector3(0, -0.05, 0), COL_COPING)
	return nodRoot


## A stone abutment: wing walls either side, the face dropping deep into the ground.
func _build_abutment() -> Node3D:
	var nodRoot := _root("BridgeAbutment")
	# The seat is a ledge 5 cm over the end of the deck and the levelled ground (both 0.3 m under the bed) and
	# 5 cm out from the walls, and the face ends inside it: level with any of them it would flicker.
	_box(nodRoot, "Face", Vector3(10.9, 30.0, 3.0), Vector3(0, -15.4, 1.6), COL_STONE_DARK)
	_box(nodRoot, "Seat", Vector3(11.0, 0.25, 3.25), Vector3(0, -0.375, 1.575), COL_COPING)
	for fltX: float in [-1.0, 1.0]:
		_box(nodRoot, "Wing", Vector3(0.8, 30.0, 8.0), Vector3(fltX * 5.6, -14.0, 4.0), COL_STONE_DARK)
		_box(nodRoot, "Pillar", Vector3(1.0, 1.8, 1.0), Vector3(fltX * 5.4, 0.6, 0.4), COL_STONE)
		_box(nodRoot, "Pillar snow", Vector3(0.96, 0.12, 0.96), Vector3(fltX * 5.4, 1.56, 0.4), COL_SNOW)
	return nodRoot


## Timber boards over a diamond crossing: between the rails and either side, just under the
## rail tops (0.6 m above the bed).
func _build_diamond() -> Node3D:
	var nodRoot := _root("CrossingDiamond")
	_box(nodRoot, "Boards middle", Vector3(1.3, 0.12, 6.0), Vector3(0, 0.5, 0), COL_WOOD)
	for fltX: float in [-1.0, 1.0]:
		_box(nodRoot, "Boards side", Vector3(0.8, 0.12, 6.0), Vector3(fltX * 1.3, 0.5, 0), COL_WOOD)
	return nodRoot


# ---------------------------------------------------------------- helpers

func _material(colAlbedo: Color) -> StandardMaterial3D:
	var strKey := colAlbedo.to_html()
	if _dicMaterials.has(strKey):
		return _dicMaterials[strKey]
	var matNew := StandardMaterial3D.new()
	matNew.albedo_color = colAlbedo
	matNew.roughness = 0.85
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
