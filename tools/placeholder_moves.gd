extends RefCounted
## Arms, legs and simple versions of all the PersonMoves animations for the placeholder people
## (tools/build_station.gd and tools/build_people.gd use it), so the little scenes can be read without
## models of your own. Also an example of what each animation is.
##
## A person here is a root with a "Body" that holds everything else: limbs() adds ArmL, ArmR, LegL and
## LegR to it (pivots at the shoulders and hips), moves() the AnimationPlayer.

const FLT_HIP := 0.5
const FLT_ARM := 0.5


## Arms from the shoulders at fltShoulder and legs from the hips.
static func limbs(nodBody: Node3D, fltShoulder: float, matSleeve: Material, matHand: Material, matLeg: Material) -> void:
	for fltSide: float in [-1.0, 1.0]:
		var strSide := "L" if fltSide < 0.0 else "R"
		var nodArm := _pivot(nodBody, "Arm" + strSide, Vector3(0.27 * fltSide, fltShoulder, 0.0))
		_stick(nodArm, "Sleeve", 0.06, FLT_ARM, matSleeve)
		var nodHand := MeshInstance3D.new()
		nodHand.name = "Hand"
		var mshHand := SphereMesh.new()
		mshHand.radius = 0.065
		mshHand.height = 0.13
		mshHand.radial_segments = 8
		mshHand.rings = 4
		mshHand.material = matHand
		nodHand.mesh = mshHand
		nodHand.position.y = -FLT_ARM
		nodArm.add_child(nodHand)
		_stick(_pivot(nodBody, "Leg" + strSide, Vector3(0.1 * fltSide, FLT_HIP, 0.0)), "Trouser", 0.075, FLT_HIP, matLeg)


static func _pivot(nodBody: Node3D, strName: String, vc3At: Vector3) -> Node3D:
	var nodPivot := Node3D.new()
	nodPivot.name = strName
	nodPivot.position = vc3At
	nodBody.add_child(nodPivot)
	return nodPivot


## Hanging down from the pivot.
static func _stick(nodPivot: Node3D, strName: String, fltRadius: float, fltLength: float, matStick: Material) -> void:
	var nodStick := MeshInstance3D.new()
	nodStick.name = strName
	var mshStick := CylinderMesh.new()
	mshStick.top_radius = fltRadius
	mshStick.bottom_radius = fltRadius
	mshStick.height = fltLength
	mshStick.radial_segments = 8
	mshStick.rings = 1
	mshStick.material = matStick
	nodStick.mesh = mshStick
	nodStick.position.y = -fltLength * 0.5
	nodPivot.add_child(nodStick)


## The AnimationPlayer with every move. Angles in degrees: x swings a limb forward, z out to its side.
static func moves(nodRoot: Node3D) -> void:
	var aplMoves := AnimationPlayer.new()
	aplMoves.name = "AnimationPlayer"
	nodRoot.add_child(aplMoves)
	var libMoves := AnimationLibrary.new()
	# Each: seconds, then {"what it moves": [time, value, time, value, ...]}; what isn't named is at rest.
	_add(libMoves, "RESET", 0.1, {})
	_add(libMoves, "idle", 3.0, {"ArmL": [0.0, Vector3(3, 0, -5), 1.5, Vector3(-3, 0, -7), 3.0, Vector3(3, 0, -5)], "ArmR": [0.0, Vector3(-3, 0, 5), 1.5, Vector3(3, 0, 7), 3.0, Vector3(-3, 0, 5)]})
	_add(libMoves, "walk", 0.95, _steps(0.95, 28.0, 24.0, 0.0))
	_add(libMoves, "run", 0.55, _steps(0.55, 48.0, 60.0, -9.0))
	_add(libMoves, "wave", 0.8, {"ArmR": [0.0, Vector3(0, 0, 135), 0.4, Vector3(0, 0, 170), 0.8, Vector3(0, 0, 135)], "ArmL": [0.0, Vector3(0, 0, -6)]})
	_add(libMoves, "hug", 1.6, {"ArmL": [0.0, Vector3(82, 0, 14), 0.8, Vector3(74, 0, 18), 1.6, Vector3(82, 0, 14)], "ArmR": [0.0, Vector3(82, 0, -14), 0.8, Vector3(74, 0, -18), 1.6, Vector3(82, 0, -14)], "Body": [0.0, Vector3(-9, 0, 2), 0.8, Vector3(-9, 0, -2), 1.6, Vector3(-9, 0, 2)]})
	_add(libMoves, "sit", 4.0, {"LegL": [0.0, Vector3(84, 0, 0)], "LegR": [0.0, Vector3(84, 0, 0)], "ArmL": [0.0, Vector3(38, 0, 8)], "ArmR": [0.0, Vector3(38, 0, -8)], "Body": [0.0, Vector3(0, 0, 0), 2.0, Vector3(-3, 0, 0), 4.0, Vector3(0, 0, 0)], "Body:position": [0.0, Vector3(0, 0.06, 0)]})
	_add(libMoves, "talk", 2.4, {"ArmR": [0.0, Vector3(20, 0, 8), 0.5, Vector3(70, 0, 22), 1.0, Vector3(45, 0, 5), 1.5, Vector3(72, 0, 28), 2.4, Vector3(20, 0, 8)], "ArmL": [0.0, Vector3(12, 0, -6), 1.2, Vector3(40, 0, -16), 2.4, Vector3(12, 0, -6)], "Body": [0.0, Vector3(0, 0, 1), 1.2, Vector3(-3, 0, -1), 2.4, Vector3(0, 0, 1)]})
	_add(libMoves, "cheer", 0.6, {"ArmL": [0.0, Vector3(0, 0, -150), 0.3, Vector3(0, 0, -170), 0.6, Vector3(0, 0, -150)], "ArmR": [0.0, Vector3(0, 0, 150), 0.3, Vector3(0, 0, 170), 0.6, Vector3(0, 0, 150)], "Body:position": [0.0, Vector3.ZERO, 0.3, Vector3(0, 0.16, 0), 0.6, Vector3.ZERO]})
	var dicArms := {"ArmL": [0.0, Vector3(62, 0, 0)], "ArmR": [0.0, Vector3(62, 0, 0)]}
	_add(libMoves, "carry", 2.0, dicArms)
	var dicCarryWalk := _steps(0.95, 26.0, 0.0, 0.0)
	dicCarryWalk.merge(dicArms, true)
	_add(libMoves, "carry_walk", 0.95, dicCarryWalk)
	_add(libMoves, "give", 1.0, {"ArmL": [0.0, Vector3(50, 0, 0), 0.5, Vector3(88, 0, 0), 1.0, Vector3(80, 0, 0)], "ArmR": [0.0, Vector3(50, 0, 0), 0.5, Vector3(88, 0, 0), 1.0, Vector3(80, 0, 0)], "Body": [0.0, Vector3.ZERO, 0.5, Vector3(-9, 0, 0), 1.0, Vector3(-5, 0, 0)]})
	_add(libMoves, "pick_up", 1.0, {"ArmL": [0.0, Vector3.ZERO, 0.5, Vector3(75, 0, 0), 1.0, Vector3(62, 0, 0)], "ArmR": [0.0, Vector3.ZERO, 0.5, Vector3(75, 0, 0), 1.0, Vector3(62, 0, 0)], "Body": [0.0, Vector3.ZERO, 0.5, Vector3(-48, 0, 0), 1.0, Vector3.ZERO], "LegL": [0.0, Vector3.ZERO, 0.5, Vector3(48, 0, 0), 1.0, Vector3.ZERO], "LegR": [0.0, Vector3.ZERO, 0.5, Vector3(48, 0, 0), 1.0, Vector3.ZERO]})
	_add(libMoves, "throw", 1.0, {"ArmR": [0.0, Vector3.ZERO, 0.3, Vector3(-150, 0, 0), 0.45, Vector3(-260, 0, 0), 1.0, Vector3(-360, 0, 0)], "ArmL": [0.0, Vector3.ZERO, 0.3, Vector3(50, 0, 0), 1.0, Vector3.ZERO], "Body": [0.0, Vector3.ZERO, 0.3, Vector3(9, 0, 0), 0.5, Vector3(-12, 0, 0), 1.0, Vector3.ZERO]})
	_add(libMoves, "whistle", 1.0, {"ArmL": [0.0, Vector3(135, 0, 22)], "ArmR": [0.0, Vector3(0, 0, 160), 0.5, Vector3(0, 0, 172), 1.0, Vector3(0, 0, 160)], "Body": [0.0, Vector3(4, 0, 0)]})
	_add(libMoves, "shake_hands", 0.5, {"ArmR": [0.0, Vector3(62, 0, -6), 0.25, Vector3(84, 0, -6), 0.5, Vector3(62, 0, -6)], "Body": [0.0, Vector3(-4, 0, 0)]})
	_add(libMoves, "play", 1.0, {"ArmL": [0.0, Vector3(58, 0, 4), 0.25, Vector3(74, 0, -14), 0.5, Vector3(58, 0, 4), 0.75, Vector3(74, 0, -14), 1.0, Vector3(58, 0, 4)], "ArmR": [0.0, Vector3(74, 0, 14), 0.25, Vector3(58, 0, -4), 0.5, Vector3(74, 0, 14), 0.75, Vector3(58, 0, -4), 1.0, Vector3(74, 0, 14)], "Body": [0.0, Vector3(0, 0, 4), 0.5, Vector3(0, 0, -4), 1.0, Vector3(0, 0, 4)], "Body:position": [0.0, Vector3.ZERO, 0.25, Vector3(0, 0.03, 0), 0.5, Vector3.ZERO, 0.75, Vector3(0, 0.03, 0), 1.0, Vector3.ZERO]})
	_add(libMoves, "sad", 3.0, {"ArmL": [0.0, Vector3(14, 0, 2)], "ArmR": [0.0, Vector3(14, 0, -2)], "Body": [0.0, Vector3(-13, 0, 2), 1.5, Vector3(-15, 0, -2), 3.0, Vector3(-13, 0, 2)]})
	_add(libMoves, "hold_hands", 1.6, {"ArmL": [0.0, Vector3(46, 0, -4), 0.8, Vector3(56, 0, -12), 1.6, Vector3(46, 0, -4)], "ArmR": [0.0, Vector3(46, 0, 4), 0.8, Vector3(56, 0, 12), 1.6, Vector3(46, 0, 4)], "Body": [0.0, Vector3(0, 0, 2), 0.8, Vector3(0, 0, -2), 1.6, Vector3(0, 0, 2)]})
	_add(libMoves, "dance", 1.2, {"ArmL": [0.0, Vector3(60, 0, -60), 0.3, Vector3(20, 0, -110), 0.6, Vector3(60, 0, -60), 0.9, Vector3(20, 0, -20), 1.2, Vector3(60, 0, -60)], "ArmR": [0.0, Vector3(60, 0, 60), 0.3, Vector3(20, 0, 20), 0.6, Vector3(60, 0, 60), 0.9, Vector3(20, 0, 110), 1.2, Vector3(60, 0, 60)],
		"LegL": [0.0, Vector3.ZERO, 0.3, Vector3(24, 0, -8), 0.6, Vector3.ZERO, 1.2, Vector3.ZERO], "LegR": [0.0, Vector3.ZERO, 0.6, Vector3.ZERO, 0.9, Vector3(24, 0, 8), 1.2, Vector3.ZERO],
		"Body": [0.0, Vector3.ZERO, 0.3, Vector3(0, 22, 7), 0.6, Vector3.ZERO, 0.9, Vector3(0, -22, -7), 1.2, Vector3.ZERO], "Body:position": [0.0, Vector3.ZERO, 0.3, Vector3(0, 0.09, 0), 0.6, Vector3.ZERO, 0.9, Vector3(0, 0.09, 0), 1.2, Vector3.ZERO]})
	_add(libMoves, "look_up", 3.0, {"ArmL": [0.0, Vector3(-6, 0, -6)], "ArmR": [0.0, Vector3(-6, 0, 6)], "Body": [0.0, Vector3(13, 0, 2), 1.5, Vector3(16, 0, -2), 3.0, Vector3(13, 0, 2)]})
	aplMoves.add_animation_library("", libMoves)


## A dog's: ArmL and ArmR are its front legs, "Tail" wags.
static func dog_moves(nodRoot: Node3D) -> void:
	var aplMoves := AnimationPlayer.new()
	aplMoves.name = "AnimationPlayer"
	nodRoot.add_child(aplMoves)
	var libMoves := AnimationLibrary.new()
	var arrWag: Array = [0.0, Vector3(0, 0, -28), 0.2, Vector3(0, 0, 28), 0.4, Vector3(0, 0, -28)]
	_add(libMoves, "RESET", 0.1, {"Tail": [0.0, Vector3.ZERO]})
	_add(libMoves, "idle", 0.4, {"Tail": arrWag})
	_add(libMoves, "sad", 0.4, {"Tail": [0.0, Vector3(70, 0, 0)], "Body": [0.0, Vector3(-6, 0, 0)]})
	var dicWalk := _steps(0.6, 26.0, 26.0, 0.0)
	dicWalk["Tail"] = [0.0, Vector3(0, 0, -20), 0.3, Vector3(0, 0, 20), 0.6, Vector3(0, 0, -20)]
	_add(libMoves, "walk", 0.6, dicWalk)
	var dicRun := {"Tail": [0.0, Vector3(30, 0, 0)], "Body": [0.0, Vector3(9, 0, 0), 0.18, Vector3(-9, 0, 0), 0.36, Vector3(9, 0, 0)],
		"Body:position": [0.0, Vector3.ZERO, 0.18, Vector3(0, 0.09, 0), 0.36, Vector3.ZERO]}
	for strLeg: String in ["ArmL", "ArmR"]:
		dicRun[strLeg] = [0.0, Vector3(50, 0, 0), 0.18, Vector3(-40, 0, 0), 0.36, Vector3(50, 0, 0)]
	for strLeg: String in ["LegL", "LegR"]:
		dicRun[strLeg] = [0.0, Vector3(-45, 0, 0), 0.18, Vector3(45, 0, 0), 0.36, Vector3(-45, 0, 0)]
	_add(libMoves, "run", 0.36, dicRun)
	_add(libMoves, "cheer", 0.4, {"Tail": arrWag, "Body": [0.0, Vector3.ZERO, 0.2, Vector3(20, 0, 0), 0.4, Vector3.ZERO],
		"Body:position": [0.0, Vector3.ZERO, 0.2, Vector3(0, 0.2, 0), 0.4, Vector3.ZERO], "ArmL": [0.0, Vector3.ZERO, 0.2, Vector3(50, 0, 0), 0.4, Vector3.ZERO], "ArmR": [0.0, Vector3.ZERO, 0.2, Vector3(50, 0, 0), 0.4, Vector3.ZERO]})
	aplMoves.add_animation_library("", libMoves)


## Legs and arms swinging against each other, leaning forward by -fltLean degrees.
static func _steps(fltTime: float, fltLegs: float, fltArms: float, fltLean: float) -> Dictionary:
	var fltHalf := fltTime * 0.5
	var vc3Leg := Vector3(fltLegs, 0, 0)
	var vc3Arm := Vector3(fltArms, 0, 0)
	return {
		"LegL": [0.0, vc3Leg, fltHalf, -vc3Leg, fltTime, vc3Leg], "LegR": [0.0, -vc3Leg, fltHalf, vc3Leg, fltTime, -vc3Leg],
		"ArmL": [0.0, -vc3Arm, fltHalf, vc3Arm, fltTime, -vc3Arm], "ArmR": [0.0, vc3Arm, fltHalf, -vc3Arm, fltTime, vc3Arm],
		"Body": [0.0, Vector3(fltLean, 0, 0)],
		"Body:position": [0.0, Vector3.ZERO, fltHalf * 0.5, Vector3(0, 0.04, 0), fltHalf, Vector3.ZERO, fltHalf * 1.5, Vector3(0, 0.04, 0), fltTime, Vector3.ZERO],
	}


static func _add(libMoves: AnimationLibrary, strName: String, fltTime: float, dicMoves: Dictionary) -> void:
	var animNew := Animation.new()
	animNew.length = fltTime
	if strName != "RESET" and strName not in ["give", "pick_up", "throw", "whistle"]:
		animNew.loop_mode = Animation.LOOP_LINEAR
	var arrParts: Array[String] = ["Body", "Body:position", "ArmL", "ArmR", "LegL", "LegR"]
	if dicMoves.has("Tail"):
		arrParts.append("Tail")
	for strWhat: String in arrParts:
		var arrKeys: Array = dicMoves.get(strWhat, [0.0, Vector3.ZERO])
		var strNode := strWhat.get_slice(":", 0)
		var strProperty := ":position" if strWhat.ends_with(":position") else ":rotation_degrees"
		var intTrack := animNew.add_track(Animation.TYPE_VALUE)
		animNew.track_set_path(intTrack, ("Body" if strNode == "Body" else "Body/" + strNode) + strProperty)
		for intI: int in range(0, arrKeys.size(), 2):
			animNew.track_insert_key(intTrack, arrKeys[intI], arrKeys[intI + 1])
	libMoves.add_animation(strName, animNew)
