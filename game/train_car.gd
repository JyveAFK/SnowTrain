class_name TrainCar
extends Node3D
## One vehicle of a train (the loco or a carriage). Its origin is the middle of the car at
## rail-top height and it faces -Z (Godot's forward). The Train places it each frame from its
## two bogie points on the line, so it turns and tilts with the track.
##
## Its looks live in a ModelSlot child (game/loco.tscn and game/carriage.tscn have one,
## "Model", ids "train/engine" and "train/carriage"), so your own model can replace the
## placeholder from the Models dock. With your model in:
## - Wheels are its nodes named "Wheel..." (any case, origin on the axle, spun about their
##   own X; radius from their mesh), and/or an AnimationPlayer "roll" animation, which is
##   played forwards and back with the distance moved (its length is one turn of the
##   driving wheels).
## - CouplingFront / CouplingBack markers set fltLength, BogieFront / BogieBack set
##   fltBogieSpacing (distances along Z), when your model has both of a pair.
## - Door1, Door2, ... markers (carriages) are the doors passengers use in the arrival scene
##   (ArrivalScene): people step out of and climb in at the platform edge level with each.
##   Number them from 1 with no gaps; either side of the carriage will do (only where they
##   are along it counts). A VanDoor marker on the last carriage is where the porter loads
##   parcels and the guard stands. Without door markers the middle of the carriage is used.
## - A SeatView marker (carriages) is where the arrival scene looks out of the window from.
## - Meshes named "Windows..." glow at night, with the people aboard moving behind them (CarriageWindows).
## See tools/build_train.gd for the whole list of markers.
##
## Drop it in: make a scene with a Node3D root carrying this script, a ModelSlot under it
## holding the body meshes (front towards -Z, wheels sitting on y = 0), set the length and
## bogie spacing, and add wheel nodes to the group "wheels" (their x rotation is spun as the
## car rolls; a wheel with a "radius" metadata value uses that instead of fltWheelRadius).
## Put instances of it under the Train node, the loco first.

## Name of the animation that turns the wheels in your own model.
const STR_ROLL_ANIMATION := "roll"

## Metres from coupling to coupling.
@export var fltLength: float = 14.0
## Metres between the two pivot points that sit on the rails.
@export var fltBogieSpacing: float = 9.0
## Wheel radius (m), to spin the wheels at the right rate.
@export var fltWheelRadius: float = 0.45
## A cargo van: no passengers get on or off here (the porter uses its VanDoor marker).
@export var bolCargo: bool = false

## The slot holding this car's model (null in an older scene without one).
var nodSlot: ModelSlot = null

## The lit windows and who is behind them, or null when the model has no "Windows..." meshes.
var nodWindows: CarriageWindows = null

var _arrWheels: Array[Node3D] = []
var _arrWheelRest: Array[Basis] = []
var _arrWheelRadius: Array[float] = []
var _arrWheelAngle: Array[float] = []
var _aplRoll: AnimationPlayer = null
## Metres travelled per play-through of the roll animation (one turn of the driving wheels).
var _fltRollMetres := 1.0


func _ready() -> void:
	for nodChild: Node in get_children():
		if nodChild is ModelSlot:
			nodSlot = nodChild as ModelSlot
			break
	var bolOverride := nodSlot != null and nodSlot.bolIsOverride
	if bolOverride:
		_take_sizes_from_model()
	for nodChild: Node in find_children("*", "Node3D", true, false):
		var bolWheel := nodChild.is_in_group("wheels")
		if bolOverride and not bolWheel:
			bolWheel = nodChild.name.to_lower().begins_with("wheel") \
					and not _has_wheel_above(nodChild)
		if bolWheel:
			var nodWheel := nodChild as Node3D
			_arrWheels.append(nodWheel)
			_arrWheelRest.append(nodWheel.basis)
			_arrWheelRadius.append(_wheel_radius(nodWheel))
			_arrWheelAngle.append(0.0)
	if bolOverride:
		_find_roll_animation()
	nodWindows = CarriageWindows.make(self)


## How many people are aboard this car, seen through its windows at night.
func show_people(intCount: int) -> void:
	if nodWindows != null:
		nodWindows.show_people(intCount)


## A marker of this car's model by name (yours first, then the placeholder's), or null.
func get_marker(strName: String) -> Node3D:
	if nodSlot == null:
		return find_child(strName, true, false) as Node3D
	return nodSlot.get_marker(strName)


## The door markers (Door1, Door2, ... in order, yours first, then the placeholder's);
## empty when the model has none (the arrival scene then uses the middle of the car).
func get_doors() -> Array[Node3D]:
	var arrDoors: Array[Node3D] = []
	for intI: int in range(1, 65):
		var nodDoor := get_marker("Door%d" % intI)
		if nodDoor == null:
			break
		arrDoors.append(nodDoor)
	return arrDoors


## Turns the wheels for fltMetres of travel (negative = backwards).
func roll(fltMetres: float) -> void:
	if fltMetres == 0.0:
		return
	for intI: int in _arrWheels.size():
		var fltAngle := wrapf(_arrWheelAngle[intI] - fltMetres / _arrWheelRadius[intI], -PI, PI)
		_arrWheelAngle[intI] = fltAngle
		_arrWheels[intI].basis = _arrWheelRest[intI] * Basis(Vector3.RIGHT, fltAngle)
	if _aplRoll != null:
		var fltLengthAnim := _aplRoll.current_animation_length
		var fltAt := fposmod(_aplRoll.current_animation_position + fltMetres / _fltRollMetres * fltLengthAnim, fltLengthAnim)
		_aplRoll.seek(fltAt, true)


## Car length and bogie spacing from your model's markers, when it has both of a pair.
func _take_sizes_from_model() -> void:
	var fltCoupling := _marker_gap("CouplingFront", "CouplingBack")
	if fltCoupling > 0.5:
		fltLength = fltCoupling
	var fltBogies := _marker_gap("BogieFront", "BogieBack")
	if fltBogies > 0.5:
		fltBogieSpacing = fltBogies


## Z distance between two of your model's own markers (0 if it lacks either).
func _marker_gap(strFront: String, strBack: String) -> float:
	var nodModel := nodSlot.nodModel
	var nodFront := nodModel.find_child(strFront, true, false) as Node3D
	var nodBack := nodModel.find_child(strBack, true, false) as Node3D
	if nodFront == null or nodBack == null:
		return 0.0
	var vc3Front := to_local(nodFront.global_position)
	var vc3Back := to_local(nodBack.global_position)
	return absf(vc3Back.z - vc3Front.z)


## A "Wheel..." node inside another one (a tyre mesh under its wheel) isn't spun twice.
func _has_wheel_above(nodChild: Node) -> bool:
	var nodUp := nodChild.get_parent()
	while nodUp != null and nodUp != self:
		if nodUp.name.to_lower().begins_with("wheel"):
			return true
		nodUp = nodUp.get_parent()
	return false


## The "radius" metadata if set, else half the height of the wheel's mesh, else fltWheelRadius.
func _wheel_radius(nodWheel: Node3D) -> float:
	if nodWheel.has_meta("radius"):
		return float(nodWheel.get_meta("radius"))
	var nodMesh := nodWheel as MeshInstance3D
	if nodMesh == null:
		var arrMeshes: Array[Node] = nodWheel.find_children("*", "MeshInstance3D", true, false)
		if not arrMeshes.is_empty():
			nodMesh = arrMeshes[0] as MeshInstance3D
	if nodMesh == null or nodMesh.mesh == null:
		return fltWheelRadius
	# The mesh's box as it sits in the car (any rotation or scale), across the axle.
	var aabbMesh := (global_transform.affine_inverse() * nodMesh.global_transform) * nodMesh.get_aabb()
	var fltRadius := maxf(aabbMesh.size.y, aabbMesh.size.z) * 0.5
	return fltRadius if fltRadius > 0.05 else fltWheelRadius


func _find_roll_animation() -> void:
	for nodChild: Node in nodSlot.nodModel.find_children("*", "AnimationPlayer", true, false):
		var aplPlayer := nodChild as AnimationPlayer
		if aplPlayer.has_animation(STR_ROLL_ANIMATION):
			_aplRoll = aplPlayer
			break
	if _aplRoll == null:
		return
	# The animation is one turn of the driving wheels: the biggest wheel, or fltWheelRadius.
	var fltDriver := 0.0
	for fltRadius: float in _arrWheelRadius:
		fltDriver = maxf(fltDriver, fltRadius)
	if fltDriver <= 0.0:
		fltDriver = fltWheelRadius
	_fltRollMetres = TAU * fltDriver
	_aplRoll.play(STR_ROLL_ANIMATION)
	_aplRoll.pause()
