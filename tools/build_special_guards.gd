extends "res://tools/build_regulars.gd"
## Builds the placeholders of the special days' conductors (game/arrival/special_guards.gd) in
## game/arrival/placeholders/guards/: Santa, the ghost, the giant rabbit and so on, each with a shape of its own.
## Your own models replace them through ModelOverride (res://model_placeholders.cfg: "people/guard_santa", ...).
##
## The contract is build_regulars.gd's: metres, origin at the feet, -Z forward, animations by name ("idle" and
## "whistle" are the ones seen most). Heights: SpecialGuards.DIC_GUARDS. They stand still on the platform with about
## 0.35 m of room round them, so arms, wings and tails may stick out a little further, but not much.
## Re-running this overwrites the scenes.
## godot --headless --path . -s tools/build_special_guards.gd

const COL_NAVY := Color(0.12, 0.15, 0.27)
const COL_SNOW := Color(0.96, 0.97, 1.0)
const COL_GREEN := Color(0.12, 0.45, 0.2)
const COL_FLAG := Color(0.15, 0.55, 0.25)
const COL_PINK := Color(0.96, 0.62, 0.7)
const COL_GINGER := Color(0.8, 0.36, 0.08)
const COL_FEATHER := Color(0.36, 0.2, 0.11)
const COL_BONE := Color(0.95, 0.68, 0.15)


func _build_all() -> int:
	DirAccess.make_dir_recursive_absolute(STR_FOLDER + "guards/")
	var intErrors := 0
	intErrors += _save(_build_santa(), "guards/santa.tscn")
	intErrors += _save(_build_new_year(), "guards/new_year.tscn")
	intErrors += _save(_build_cupid(), "guards/cupid.tscn")
	intErrors += _save(_build_leprechaun(), "guards/leprechaun.tscn")
	intErrors += _save(_build_april_fool(), "guards/april_fool.tscn")
	intErrors += _save(_build_rabbit(), "guards/rabbit.tscn")
	intErrors += _save(_build_pirate(), "guards/pirate.tscn")
	intErrors += _save(_build_ghost(), "guards/ghost.tscn")
	intErrors += _save(_build_turkey(), "guards/turkey.tscn")
	return intErrors


## Red with white fur, a round belly, a big beard, a drooping bobble hat and his sack.
func _build_santa() -> Node3D:
	var nodRoot := _root("Santa")
	var nodBody := _person(nodRoot, COL_RED, COL_RED, COL_SKIN, 0.3)
	_sphere(nodBody, "Belly", 0.33, Vector3(0, 0.82, -0.06), COL_RED)
	_cylinder(nodBody, "Hem", 0.33, 0.36, 0.1, Vector3(0, 0.46, 0), COL_SNOW)
	_box(nodBody, "Fur", Vector3(0.09, 0.5, 0.05), Vector3(0, 0.88, -0.375), COL_SNOW)
	_cylinder(nodBody, "Belt", 0.345, 0.345, 0.08, Vector3(0, 0.76, -0.05), COL_BLACK)
	_box(nodBody, "Buckle", Vector3(0.14, 0.11, 0.04), Vector3(0, 0.76, -0.4), COL_GOLD)
	_sphere(nodBody, "Beard", 0.18, Vector3(0, 1.31, -0.11), COL_SNOW)
	_cylinder(nodBody, "Beard tip", 0.15, 0.02, 0.24, Vector3(0, 1.17, -0.17), COL_SNOW)
	for fltX: float in [-0.06, 0.06]:
		_sphere(nodBody, "Moustache", 0.06, Vector3(fltX, 1.4, -0.18), COL_SNOW)
	_sphere(nodBody, "Nose", 0.035, Vector3(0, 1.44, -0.18), COL_PINK)
	_cylinder(nodBody, "Hat fur", 0.195, 0.195, 0.09, Vector3(0, 1.58, 0), COL_SNOW)
	_cylinder(nodBody, "Hat", 0.09, 0.175, 0.24, Vector3(0, 1.72, 0), COL_RED)
	var nodTip := _cylinder(nodBody, "Hat tip", 0.03, 0.09, 0.22, Vector3(0.08, 1.86, 0.02), COL_RED)
	nodTip.rotation.z = -1.0
	_sphere(nodBody, "Bobble", 0.065, Vector3(0.19, 1.87, 0.02), COL_SNOW)
	for strArm: String in ["ArmL", "ArmR"]:
		_cylinder(nodBody.get_node(strArm) as Node3D, "Cuff", 0.085, 0.085, 0.08, Vector3(0, -0.42, 0), COL_SNOW)
	_boots(nodBody, COL_BLACK)
	_sphere(nodBody, "Sack", 0.27, Vector3(0.08, 1.0, 0.36), Color(0.5, 0.36, 0.2))
	_cylinder(nodBody, "Sack neck", 0.1, 0.06, 0.12, Vector3(0.12, 1.3, 0.32), Color(0.5, 0.36, 0.2))
	_face_free(nodRoot)
	return nodRoot


## The usual uniform with a tall striped party hat, and a blower that rolls out.
func _build_new_year() -> Node3D:
	var nodRoot := _root("NewYear")
	var nodBody := _uniform(nodRoot, COL_SKIN)
	for intI: int in 4: # A cone in bands.
		var fltWide := 0.17 - 0.0425 * float(intI)
		_cylinder(nodBody, "Party hat", fltWide - 0.0425, fltWide, 0.11, Vector3(0, 1.62 + 0.11 * float(intI), 0), COL_BONE if intI % 2 == 0 else Color(0.2, 0.4, 0.85))
	_sphere(nodBody, "Pompom", 0.06, Vector3(0, 2.05, 0), COL_WHITE)
	_flag(nodBody)
	var nodBlower := _root("Blower")
	nodBlower.position = Vector3(0, 1.4, -0.15)
	nodBody.add_child(nodBlower)
	for intI: int in 5:
		var nodPart := _cylinder(nodBlower, "Paper", 0.028, 0.028, 0.1, Vector3(0, 0, -0.05 - 0.1 * float(intI)), COL_BONE if intI % 2 == 0 else Color(0.2, 0.4, 0.85))
		nodPart.rotation.x = PI * 0.5
	nodBlower.scale = Vector3(1, 1, 0.2)
	_key_scale(nodRoot, "whistle", "Body/Blower", [0.0, 0.2, 0.15, 1.0, 0.4, 1.0, 0.5, 0.25, 0.6, 1.0, 1.0, 1.0])
	_face_free(nodRoot)
	return nodRoot


## White robe, feathered wings, curls and a little bow with a heart on the arrow.
func _build_cupid() -> Node3D:
	var nodRoot := _root("Cupid")
	var nodBody := _person(nodRoot, COL_WHITE, COL_SKIN, COL_SKIN)
	_cylinder(nodBody, "Robe", 0.22, 0.34, 0.45, Vector3(0, 0.55, 0), COL_WHITE)
	var nodSash := _box(nodBody, "Sash", Vector3(0.62, 0.09, 0.51), Vector3(0, 0.92, 0), COL_PINK)
	nodSash.rotation.z = 0.5
	nodSash.scale = Vector3(0.82, 1, 1)
	for fltSide: float in [-1.0, 1.0]:
		for intI: int in 4: # Feathers, the longest on top.
			var nodFeather := _sphere(nodBody, "Wing", 0.1, Vector3((0.32 - 0.03 * float(intI)) * fltSide, 1.24 - 0.13 * float(intI), 0.24), COL_SNOW)
			nodFeather.scale = Vector3(2.9 - 0.5 * float(intI), 0.75, 0.4)
			nodFeather.rotation.z = (0.75 - 0.3 * float(intI)) * fltSide
	for intI: int in 9:
		var fltTurn := TAU * float(intI) / 9.0
		_sphere(nodBody, "Curl", 0.075, Vector3(sin(fltTurn) * 0.14, 1.56, cos(fltTurn) * 0.14 + 0.02), Color(0.93, 0.76, 0.35))
	_sphere(nodBody, "Curls", 0.15, Vector3(0, 1.58, 0.02), Color(0.93, 0.76, 0.35))
	var nodBow := _root("Bow")
	nodBow.position = Vector3(0, -0.5, -0.06)
	nodBow.rotation.y = PI * 0.5 # (Seen from the front when the arm goes up.)
	(nodBody.get_node("ArmR") as Node3D).add_child(nodBow)
	for intI: int in 8: # Half a ring, and the string.
		var fltTurn := lerpf(-1.3, 1.3, (float(intI) + 0.5) / 8.0)
		var nodPart := _cylinder(nodBow, "Wood", 0.018, 0.018, 0.13, Vector3(0, sin(fltTurn) * 0.36, -cos(fltTurn) * 0.36 + 0.25), COL_WOOD)
		nodPart.rotation.x = fltTurn
	_cylinder(nodBow, "String", 0.006, 0.006, 0.7, Vector3(0, 0, 0.155), COL_WHITE)
	var nodArrow := _cylinder(nodBow, "Arrow", 0.01, 0.01, 0.5, Vector3(0, 0, -0.05), COL_GOLD)
	nodArrow.rotation.x = PI * 0.5
	_heart(nodBow, Vector3(0, 0, -0.34), 0.055)
	_whistle(nodBody)
	_face_free(nodRoot)
	return nodRoot


## Small, with a tall buckled hat, a great ginger beard and a clover on the hat.
func _build_leprechaun() -> Node3D:
	var nodRoot := _root("Leprechaun")
	var nodBody := _person(nodRoot, COL_GREEN, COL_GREEN, COL_SKIN, 0.29)
	_cylinder(nodBody, "Coat tails", 0.29, 0.36, 0.25, Vector3(0, 0.52, 0.02), COL_GREEN)
	_cylinder(nodBody, "Belt", 0.3, 0.3, 0.08, Vector3(0, 0.76, 0), COL_BLACK)
	_box(nodBody, "Buckle", Vector3(0.15, 0.12, 0.04), Vector3(0, 0.76, -0.3), COL_GOLD)
	_sphere(nodBody, "Beard", 0.21, Vector3(0, 1.3, -0.1), COL_GINGER)
	_cylinder(nodBody, "Beard tip", 0.17, 0.02, 0.34, Vector3(0, 1.1, -0.2), COL_GINGER)
	for fltX: float in [-0.16, 0.16]:
		_sphere(nodBody, "Whiskers", 0.08, Vector3(fltX, 1.45, -0.02), COL_GINGER)
	_sphere(nodBody, "Nose", 0.045, Vector3(0, 1.45, -0.18), COL_PINK)
	_cylinder(nodBody, "Brim", 0.31, 0.31, 0.03, Vector3(0, 1.58, 0), COL_GREEN)
	_cylinder(nodBody, "Hat", 0.2, 0.18, 0.44, Vector3(0, 1.81, 0), COL_GREEN)
	_cylinder(nodBody, "Band", 0.187, 0.187, 0.09, Vector3(0, 1.65, 0), COL_BLACK)
	_box(nodBody, "Hat buckle", Vector3(0.13, 0.12, 0.03), Vector3(0, 1.65, -0.19), COL_GOLD)
	for intI: int in 3:
		var fltTurn := TAU * float(intI) / 3.0
		_sphere(nodBody, "Clover", 0.045, Vector3(sin(fltTurn) * 0.05, 1.86 + cos(fltTurn) * 0.05, -0.2), Color(0.55, 0.85, 0.45))
	_boots(nodBody, COL_BLACK, true)
	_flag(nodBody)
	_face_free(nodRoot)
	return _shrink(nodRoot, 0.76)


## A big shaggy dog in the conductor's cap, with his jacket and whistle.
func _build_april_fool() -> Node3D:
	var nodRoot := _dog("AprilFool", COL_WHITE, Color(0.25, 0.22, 0.22), COL_GOLD)
	var nodBody := nodRoot.get_node("Body") as Node3D
	var nodJacket := _cylinder(nodBody, "Jacket", 0.15, 0.15, 0.3, Vector3(0, 0.36, -0.06), COL_NAVY)
	nodJacket.rotation.x = PI * 0.5
	for fltZ: float in [-0.14, -0.04, 0.06]:
		for fltX: float in [-0.13, 0.13]:
			_sphere(nodBody, "Button", 0.016, Vector3(fltX, 0.44, fltZ), COL_GOLD)
	for strLeg: String in ["ArmL", "ArmR"]:
		_cylinder(nodBody.get_node(strLeg) as Node3D, "Sleeve", 0.05, 0.05, 0.14, Vector3(0, -0.07, 0), COL_NAVY)
	_sphere(nodBody, "Patch", 0.06, Vector3(0.055, 0.6, -0.37), Color(0.25, 0.22, 0.22))
	_cylinder(nodBody, "Cap", 0.135, 0.12, 0.08, Vector3(0, 0.7, -0.29), COL_NAVY)
	_cylinder(nodBody, "Band", 0.125, 0.125, 0.03, Vector3(0, 0.665, -0.29), COL_GOLD)
	_box(nodBody, "Peak", Vector3(0.18, 0.02, 0.1), Vector3(0, 0.655, -0.43), COL_BLACK)
	_box(nodBody, "Whistle", Vector3(0.03, 0.03, 0.06), Vector3(0, 0.38, -0.33), COL_GOLD)
	# He barks and hops where the others whistle.
	var libMoves := (nodRoot.get_node("AnimationPlayer") as AnimationPlayer).get_animation_library("")
	libMoves.add_animation("whistle", libMoves.get_animation("cheer").duplicate(true))
	return _shrink(nodRoot, 1.4)


## A giant white rabbit: long ears (one flopped), buck teeth, a waistcoat, big feet and a basket of eggs.
func _build_rabbit() -> Node3D:
	var nodRoot := _root("Rabbit")
	var nodBody := _person(nodRoot, COL_SNOW, COL_SNOW, COL_SNOW, 0.29)
	_sphere(nodBody, "Tummy", 0.31, Vector3(0, 0.76, -0.03), COL_SNOW)
	_cylinder(nodBody, "Waistcoat", 0.3, 0.335, 0.36, Vector3(0, 1.0, 0), Color(0.45, 0.35, 0.75))
	_box(nodBody, "Shirt", Vector3(0.14, 0.36, 0.04), Vector3(0, 1.0, -0.315), COL_SNOW)
	for fltX: float in [-0.1, 0.1]:
		_box(nodBody, "Bow tie", Vector3(0.14, 0.1, 0.05), Vector3(fltX * 0.8, 1.22, -0.31), COL_BONE)
	_sphere(nodBody, "Face", 0.23, Vector3(0, 1.48, -0.02), COL_SNOW)
	for fltX: float in [-1.0, 1.0]:
		_sphere(nodBody, "Cheek", 0.085, Vector3(0.065 * fltX, 1.41, -0.2), COL_SNOW)
		_sphere(nodBody, "Eye", 0.035, Vector3(0.09 * fltX, 1.54, -0.215), COL_BLACK)
		_box(nodBody, "Tooth", Vector3(0.035, 0.08, 0.02), Vector3(0.02 * fltX, 1.33, -0.25), COL_WHITE)
		var nodEar := _root("Ear")
		nodEar.position = Vector3(0.1 * fltX, 1.66, 0)
		nodEar.rotation.z = -0.12 * fltX
		nodBody.add_child(nodEar, true)
		var nodOuter := _sphere(nodEar, "Outer", 0.085, Vector3(0, 0.3, 0), COL_SNOW)
		nodOuter.scale = Vector3(1, 4.0, 0.6)
		var nodInner := _sphere(nodEar, "Inner", 0.055, Vector3(0, 0.3, -0.03), COL_PINK)
		nodInner.scale = Vector3(1, 4.6, 0.6)
	_sphere(nodBody, "Nose", 0.04, Vector3(0, 1.47, -0.265), COL_PINK)
	_sphere(nodBody, "Tail", 0.13, Vector3(0, 0.62, 0.32), COL_SNOW)
	for strLeg: String in ["LegL", "LegR"]:
		((nodBody.get_node(strLeg + "/Trouser") as MeshInstance3D).mesh as CylinderMesh).material = _material(COL_SNOW)
		var nodFoot := _sphere(nodBody.get_node(strLeg) as Node3D, "Foot", 0.12, Vector3(0, -0.42, -0.1), COL_SNOW)
		nodFoot.scale = Vector3(0.95, 0.65, 1.9)
	var nodHand := nodBody.get_node("ArmL") as Node3D
	_cylinder(nodHand, "Basket", 0.16, 0.11, 0.15, Vector3(0, -0.72, 0), COL_WOOD)
	for fltX: float in [-0.12, 0.12]:
		_cylinder(nodHand, "Handle", 0.012, 0.012, 0.2, Vector3(fltX * 0.8, -0.58, 0), COL_WOOD)
	for intI: int in 4:
		var fltTurn := TAU * float(intI) / 4.0
		var nodEgg := _sphere(nodHand, "Egg", 0.055, Vector3(sin(fltTurn) * 0.075, -0.63, cos(fltTurn) * 0.075), [COL_BONE, Color(0.4, 0.65, 0.95), COL_PINK, COL_WHITE][intI])
		nodEgg.scale.y = 1.3
	_face_free(nodRoot)
	return nodRoot


## A long coat, a wide three-cornered hat with a skull, an eyepatch, a peg leg and a parrot on the shoulder.
func _build_pirate() -> Node3D:
	var nodRoot := _root("Pirate")
	var nodBody := _person(nodRoot, COL_WHITE, Color(0.16, 0.14, 0.2), COL_SKIN, 0.24)
	_cylinder(nodBody, "Coat", 0.26, 0.38, 0.75, Vector3(0, 0.72, 0.03), Color(0.16, 0.14, 0.2))
	for intI: int in 4:
		_box(nodBody, "Shirt", Vector3(0.22, 0.1, 0.07), Vector3(0, 1.17 - 0.1 * float(intI), -0.24 - 0.012 * float(intI)), COL_WHITE if intI % 2 == 0 else Color(0.2, 0.35, 0.65))
	_cylinder(nodBody, "Belt", 0.335, 0.345, 0.08, Vector3(0, 0.74, 0.02), COL_WOOD)
	_box(nodBody, "Buckle", Vector3(0.13, 0.11, 0.04), Vector3(0, 0.74, -0.325), COL_GOLD)
	_sphere(nodBody, "Beard", 0.15, Vector3(0, 1.31, -0.07), Color(0.36, 0.2, 0.1))
	_sphere(nodBody, "Nose", 0.035, Vector3(0, 1.45, -0.175), COL_SKIN)
	_sphere(nodBody, "Eyepatch", 0.05, Vector3(0.065, 1.49, -0.14), COL_BLACK)
	var nodBand := _box(nodBody, "Strap", Vector3(0.36, 0.02, 0.3), Vector3(0, 1.52, -0.02), COL_BLACK)
	nodBand.rotation.z = 0.2
	_cylinder(nodBody, "Hat", 0.17, 0.19, 0.16, Vector3(0, 1.65, 0), COL_BLACK)
	for arrSide: Array in [[0.0, 0.33], [2.2, 0.3], [-2.2, 0.3]]: # The brim, turned up on three sides.
		var nodSide := _root("Brim")
		nodSide.rotation.y = arrSide[0]
		nodBody.add_child(nodSide, true)
		var nodUp := _box(nodSide, "Side", Vector3(0.56, 0.2, 0.03), Vector3(0, 1.67, -0.2), COL_BLACK)
		nodUp.rotation.x = -0.25
		var nodEdge := _box(nodSide, "Edge", Vector3(0.58, 0.025, 0.035), Vector3(0, 1.77, -0.228), COL_GOLD)
		nodEdge.rotation.x = -0.25
	_sphere(nodBody, "Skull", 0.05, Vector3(0, 1.69, -0.24), COL_WHITE)
	_box(nodBody, "Jaw", Vector3(0.05, 0.05, 0.05), Vector3(0, 1.64, -0.235), COL_WHITE)
	var nodLeg := nodBody.get_node("LegR") as Node3D
	(nodLeg.get_node("Trouser") as Node3D).free()
	_cylinder(nodLeg, "Peg", 0.045, 0.03, 0.5, Vector3(0, -0.25, 0), COL_WOOD)
	var nodParrot := _root("Parrot")
	nodParrot.position = Vector3(-0.27, 1.3, 0.02)
	nodBody.add_child(nodParrot)
	var nodBird := _sphere(nodParrot, "Bird", 0.075, Vector3(0, 0.1, 0), Color(0.2, 0.45, 0.9))
	nodBird.scale = Vector3(1, 1.5, 1)
	_sphere(nodParrot, "Head", 0.065, Vector3(0, 0.25, -0.02), COL_BONE)
	_sphere(nodParrot, "Eye", 0.014, Vector3(-0.04, 0.27, -0.065), COL_BLACK)
	_sphere(nodParrot, "Eye", 0.014, Vector3(0.04, 0.27, -0.065), COL_BLACK)
	var nodBeak := _cylinder(nodParrot, "Beak", 0.005, 0.03, 0.07, Vector3(0, 0.235, -0.1), COL_BLACK)
	nodBeak.rotation.x = -2.0
	var nodTail := _box(nodParrot, "Tail", Vector3(0.05, 0.22, 0.02), Vector3(0, -0.06, 0.08), Color(0.2, 0.45, 0.9))
	nodTail.rotation.x = -0.4
	_whistle(nodBody)
	_face_free(nodRoot)
	return nodRoot


## A floating sheet with big dark eyes, in the conductor's cap.
func _build_ghost() -> Node3D:
	var nodRoot := _root("Ghost")
	var nodBody := _person(nodRoot, COL_SNOW, COL_SNOW, COL_SNOW, 0.26)
	for strLeg: String in ["LegL", "LegR"]:
		(nodBody.get_node(strLeg + "/Trouser") as Node3D).free() # (Nothing under the sheet.)
	_sphere(nodBody, "Sheet head", 0.25, Vector3(0, 1.46, 0), COL_SNOW)
	_cylinder(nodBody, "Sheet", 0.24, 0.4, 1.0, Vector3(0, 0.95, 0), COL_SNOW)
	for intI: int in 8: # The hem, in tatters.
		var fltTurn := TAU * float(intI) / 8.0
		_cylinder(nodBody, "Tatter", 0.15, 0.01, 0.3 if intI % 2 == 0 else 0.2, Vector3(sin(fltTurn) * 0.27, 0.36, cos(fltTurn) * 0.27), COL_SNOW)
	for fltX: float in [-0.09, 0.09]:
		var nodEye := _sphere(nodBody, "Hole", 0.055, Vector3(fltX, 1.48, -0.215), COL_BLACK)
		nodEye.scale = Vector3(1, 1.5, 0.6)
	var nodMouth := _sphere(nodBody, "Mouth", 0.05, Vector3(0, 1.32, -0.22), COL_BLACK)
	nodMouth.scale = Vector3(1, 1.4, 0.6)
	for strArm: String in ["ArmL", "ArmR"]: # Wide sleeves of sheet.
		_cylinder(nodBody.get_node(strArm) as Node3D, "Drape", 0.07, 0.14, 0.42, Vector3(0, -0.27, 0), COL_SNOW)
	_cap(nodBody, 1.72)
	for strMove: String in ["idle", "whistle"]: # It hovers.
		var animMove := (nodRoot.get_node("AnimationPlayer") as AnimationPlayer).get_animation(strMove)
		var intTrack := animMove.find_track(^"Body:position", Animation.TYPE_VALUE)
		_float(animMove, intTrack)
	_face_free(nodRoot)
	return nodRoot


## A giant turkey: a round feathered body, a great fan of a tail, a wattle and the conductor's cap.
func _build_turkey() -> Node3D:
	var nodRoot := _root("Turkey")
	var nodBody := _person(nodRoot, COL_FEATHER, COL_FEATHER, COL_SKIN, 0.2)
	for strPart: String in ["Head", "Eye", "Eye2"]:
		if nodBody.has_node(strPart):
			(nodBody.get_node(strPart) as Node3D).free()
	var nodRound := _sphere(nodBody, "Round", 0.38, Vector3(0, 0.86, 0.02), COL_FEATHER)
	nodRound.scale = Vector3(1, 1.05, 1)
	for intRow: int in 3: # Rows of breast feathers.
		for intI: int in 4 - intRow % 2:
			var fltX := (float(intI) - float(3 - intRow % 2) * 0.5) * 0.14
			_sphere(nodBody, "Feather", 0.07, Vector3(fltX, 1.02 - 0.14 * float(intRow), -0.33 + absf(fltX) * 0.35 - 0.02 * float(intRow % 2)), Color(0.55, 0.33, 0.17))
	_cylinder(nodBody, "Neck", 0.08, 0.14, 0.4, Vector3(0, 1.32, -0.12), Color(0.42, 0.5, 0.68))
	_sphere(nodBody, "Face", 0.14, Vector3(0, 1.56, -0.14), Color(0.42, 0.5, 0.68))
	var nodBeak := _cylinder(nodBody, "Beak", 0.005, 0.05, 0.15, Vector3(0, 1.54, -0.33), COL_BONE)
	nodBeak.rotation.x = -PI * 0.5
	var nodWattle := _sphere(nodBody, "Wattle", 0.05, Vector3(0.03, 1.42, -0.27), COL_RED)
	nodWattle.scale = Vector3(0.8, 2.0, 0.8)
	for fltX: float in [-0.075, 0.075]:
		_sphere(nodBody, "Eye white", 0.035, Vector3(fltX, 1.6, -0.24), COL_WHITE)
		_sphere(nodBody, "Pupil", 0.018, Vector3(fltX, 1.6, -0.27), COL_BLACK)
	var nodCap := _root("CapHolder")
	nodCap.position = Vector3(0, 0, -0.13)
	nodBody.add_child(nodCap)
	_cap(nodCap, 1.71)
	var nodFan := _root("Fan")
	nodFan.position = Vector3(0, 0.85, 0.3)
	nodBody.add_child(nodFan)
	for intI: int in 11:
		var fltTurn := lerpf(-1.65, 1.65, float(intI) / 10.0)
		var nodQuill := _root("Quill")
		nodQuill.rotation.z = fltTurn
		nodFan.add_child(nodQuill, true)
		for arrBand: Array in [[0.4, 0.13, 3.2, COL_FEATHER, 0.0], [0.62, 0.115, 1.6, COL_BONE, 0.012], [0.74, 0.1, 1.1, COL_WHITE, 0.024]]:
			var nodPart := _sphere(nodQuill, "Plume", arrBand[1], Vector3(0, arrBand[0], arrBand[4]), arrBand[3])
			nodPart.scale = Vector3(1, arrBand[2], 0.22)
	_key_scale(nodRoot, "whistle", "Body/Fan", [0.0, 0.75, 0.25, 1.1, 0.5, 0.95, 0.75, 1.1, 1.0, 1.0], true)
	for strLeg: String in ["LegL", "LegR"]:
		var nodLeg := nodBody.get_node(strLeg) as Node3D
		(nodLeg.get_node("Trouser") as Node3D).free()
		_cylinder(nodLeg, "Shank", 0.035, 0.035, 0.5, Vector3(0, -0.25, 0), COL_BONE)
		for fltTurn: float in [-0.5, 0.0, 0.5]:
			var nodToe := _box(nodLeg, "Toe", Vector3(0.04, 0.03, 0.2), Vector3(-sin(fltTurn) * 0.09, -0.485, -cos(fltTurn) * 0.09), COL_BONE)
			nodToe.rotation.y = fltTurn
	for strArm: String in ["ArmL", "ArmR"]: # Wings.
		var nodArm := nodBody.get_node(strArm) as Node3D
		(nodArm.get_node("Hand") as Node3D).free()
		var nodWing := _sphere(nodArm, "Wing", 0.13, Vector3(0, -0.25, 0), Color(0.45, 0.26, 0.14))
		nodWing.scale = Vector3(0.5, 2.3, 1.2)
	_keep_level(nodRoot, "whistle", "Body/ArmR", Vector3(0, 0, 100))
	_keep_level(nodRoot, "whistle", "Body/ArmL", Vector3(0, 0, -100))
	return _shrink(nodRoot, 1.15)


# ---------------------------------------------------------------- parts

## The guard's navy coat with buttons, without his cap.
func _uniform(nodRoot: Node3D, colSkin: Color) -> Node3D:
	var nodBody := _person(nodRoot, COL_NAVY, COL_NAVY.lightened(0.12), colSkin)
	for intI: int in 3:
		_sphere(nodBody, "Button", 0.025, Vector3(0, 1.12 - 0.17 * float(intI), -0.24), COL_GOLD)
	return nodBody


func _cap(nodOn: Node3D, fltUp: float) -> void:
	_cylinder(nodOn, "Cap", 0.2, 0.17, 0.12, Vector3(0, fltUp + 0.03, 0), COL_NAVY)
	_cylinder(nodOn, "Cap band", 0.178, 0.178, 0.045, Vector3(0, fltUp - 0.02, 0), COL_GOLD)
	_box(nodOn, "Peak", Vector3(0.26, 0.03, 0.15), Vector3(0, fltUp - 0.03, -0.2), COL_BLACK)


## The green flag in the right hand (it goes up with the arm).
func _flag(nodBody: Node3D) -> void:
	var nodHand := nodBody.get_node("ArmR") as Node3D
	_cylinder(nodHand, "FlagStick", 0.012, 0.012, 0.7, Vector3(0.0, -0.62, 0.0), COL_WHITE)
	_box(nodHand, "Flag", Vector3(0.02, 0.24, 0.3), Vector3(0.0, -0.84, -0.16), COL_FLAG)


func _whistle(nodBody: Node3D) -> void:
	_box(nodBody, "Whistle", Vector3(0.05, 0.04, 0.09), Vector3(0.08, 1.22, -0.27), COL_GOLD)


func _boots(nodBody: Node3D, colBoot: Color, bolBuckles: bool = false) -> void:
	for strLeg: String in ["LegL", "LegR"]:
		var nodLeg := nodBody.get_node(strLeg) as Node3D
		_box(nodLeg, "Boot", Vector3(0.16, 0.2, 0.27), Vector3(0, -0.4, -0.04), colBoot)
		if bolBuckles:
			_box(nodLeg, "Boot buckle", Vector3(0.09, 0.07, 0.03), Vector3(0, -0.38, -0.18), COL_GOLD)


## A heart of two balls and a point, facing sideways.
func _heart(nodOn: Node3D, vc3At: Vector3, fltSize: float) -> void:
	for fltZ: float in [-0.7, 0.7]:
		_sphere(nodOn, "Heart", fltSize, vc3At + Vector3(0, fltSize * 0.5, fltZ * fltSize), COL_RED)
	_cylinder(nodOn, "Heart point", fltSize * 1.5, 0.005, fltSize * 2.0, vc3At - Vector3(0, fltSize * 0.8, 0), COL_RED)


## Adds a track to one of the moves that stretches strPath: [time, share, ...] of its length (-Z), or of all
## of it with bolAll.
func _key_scale(nodRoot: Node3D, strMove: String, strPath: String, arrKeys: Array, bolAll: bool = false) -> void:
	var aplMoves := nodRoot.get_node("AnimationPlayer") as AnimationPlayer
	for strName: String in ["RESET", "idle", strMove]:
		var animMove := aplMoves.get_animation(strName)
		var intTrack := animMove.add_track(Animation.TYPE_SCALE_3D)
		animMove.track_set_path(intTrack, NodePath(strPath))
		var arrUse := arrKeys if strName == strMove else [0.0, 1.0 if bolAll else arrKeys[1]]
		for intI: int in range(0, arrUse.size(), 2):
			var fltShare := float(arrUse[intI + 1])
			animMove.scale_track_insert_key(intTrack, arrUse[intI], Vector3.ONE * fltShare if bolAll else Vector3(1, 1, fltShare))


## Keeps the left arm down while the right one goes up, so the face (and the basket of eggs) can be seen.
func _face_free(nodRoot: Node3D) -> void:
	_keep_level(nodRoot, "whistle", "Body/ArmL", Vector3(20, 0, -14))


## Holds an arm at vc3Turn (degrees) all through one of the moves.
func _keep_level(nodRoot: Node3D, strMove: String, strPath: String, vc3Turn: Vector3) -> void:
	var animMove := (nodRoot.get_node("AnimationPlayer") as AnimationPlayer).get_animation(strMove)
	for intTrack: int in animMove.get_track_count():
		if str(animMove.track_get_path(intTrack)).begins_with(strPath):
			for intKey: int in animMove.track_get_key_count(intTrack):
				animMove.track_set_key_value(intTrack, intKey, vc3Turn)
			return
	push_error("no %s in %s" % [strPath, strMove])


## Up and down, off the ground.
func _float(animMove: Animation, intTrack: int) -> void:
	if intTrack < 0:
		push_error("no Body position to float")
		return
	while animMove.track_get_key_count(intTrack) > 0:
		animMove.track_remove_key(intTrack, 0)
	for intI: int in 5:
		animMove.track_insert_key(intTrack, animMove.length * float(intI) / 4.0, Vector3(0, [0.08, 0.13, 0.16, 0.11, 0.08][intI], 0))
