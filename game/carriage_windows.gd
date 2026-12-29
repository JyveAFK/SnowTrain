class_name CarriageWindows
extends Node3D
## A carriage's windows at night: they glow warm, throw a little light on the ground (or the platform)
## beside the train, and the people inside show as soft dark shapes, sitting, looking round and now and
## then getting up to walk to another seat.
##
## Lit are the meshes whose names start with "Windows" (the placeholder's, or your own model's: name its glass
## Windows, Windows2 and so on, and leave the frames out of those meshes), with
## shaders/carriage_windows.gdshader over their own material. How lit follows the time of day
## (GameSettings.fltNightLights), like the windows of the buildings.
##
## Drop it in: nothing to add. A TrainCar makes one when its model has such meshes; the Journey tells the train
## how many are aboard (Train.show_people(), TrainCar.show_people()). A cargo van's or engine's windows glow, but nobody
## is in them.

const STR_WINDOWS := "Windows"
const SHD_WINDOWS: Shader = preload("res://shaders/carriage_windows.gdshader")
const INT_MOST := 12 # People shown in one carriage (MOST_PEOPLE in the shader).
const FLT_SEAT_PITCH := 0.97 # m between rows.
const FLT_SEAT_IN := 0.45 # m from the glass to who sits beside it.
const FLT_SEAT_HEAD := 0.42 # Share of the way up the glass to a sitting person's head.
const FLT_STAND_UP := 0.3 # m higher when standing.
const FLT_WALK := 0.75 # m/s in the aisle.
const FLT_NEAR := 220.0 # m from the camera beyond which nobody moves.
const COL_LIGHT := Color(1.0, 0.72, 0.42)
const FLT_LIGHT := 1.6
const FLT_LIGHT_RANGE := 8.0 # m from the middle of the carriage.

## Someone inside: a seat (x, z), where they are now, and what they are up to.
class Rider:
	var vc2Seat := Vector2.ZERO
	var vc3At := Vector3.ZERO # x and z in the carriage, y how far they have stood up (0 to 1).
	var fltSize := 1.0
	var fltLean := 0.0 # m along the carriage, looking round.
	var fltLeanTo := 0.0
	var arrWay: Array[Vector3] = [] # Where they are walking to, corner by corner.

var _arrMaterials: Array[ShaderMaterial] = []
var _arrMeshes: Array[MeshInstance3D] = []
var _aabbGlass := AABB() # All the glass, in the carriage's space.
var _lgtInside: OmniLight3D
var _arrRiders: Array[Rider] = []
var _arrFree: Array[Vector2] = [] # Seats nobody has.
var _fltNext := 4.0 # Seconds until someone does something.
var _fltShown := -1.0 # The night lights last shown.
var _bolPeopleShown := false
var _rngWho := RandomNumberGenerator.new()


## The windows of a car (its placeholder's or your model's), or null when it has none.
static func make(nodCar: Node3D) -> CarriageWindows:
	var arrFound: Array[MeshInstance3D] = []
	for nodChild: Node in nodCar.find_children(STR_WINDOWS + "*", "MeshInstance3D", true, false):
		if (nodChild as MeshInstance3D).mesh != null and not nodChild.is_queued_for_deletion():
			arrFound.append(nodChild as MeshInstance3D)
	if arrFound.is_empty():
		return null
	var nodNew := CarriageWindows.new()
	nodNew.name = "WindowLights"
	nodCar.add_child(nodNew)
	nodNew._setup(nodCar, arrFound)
	return nodNew


func _setup(nodCar: Node3D, arrFound: Array[MeshInstance3D]) -> void:
	_rngWho.randomize() # (Only for looks: nothing is planned or saved from it.)
	_arrMeshes = arrFound
	for nodMesh: MeshInstance3D in _arrMeshes:
		var trnCar := Transform3D.IDENTITY
		var nodUp: Node = nodMesh
		while nodUp != nodCar and nodUp is Node3D:
			trnCar = (nodUp as Node3D).transform * trnCar
			nodUp = nodUp.get_parent()
		var aabbMesh := trnCar * nodMesh.get_aabb()
		_aabbGlass = aabbMesh if _arrMaterials.is_empty() else _aabbGlass.merge(aabbMesh)
		var matNew := ShaderMaterial.new()
		matNew.shader = SHD_WINDOWS
		matNew.set_shader_parameter("to_car", Projection(trnCar))
		_arrMaterials.append(matNew)
	for matGlass: ShaderMaterial in _arrMaterials:
		matGlass.set_shader_parameter("glass_span", Vector2(_aabbGlass.position.y, _aabbGlass.end.y))
	var fltSide := maxf(_aabbGlass.end.x, -_aabbGlass.position.x) - FLT_SEAT_IN
	var intRows := floori((_aabbGlass.size.z - 0.6) / FLT_SEAT_PITCH) + 1
	for intI: int in maxi(intRows, 0):
		var fltZ := _aabbGlass.get_center().z + (float(intI) - float(intRows - 1) * 0.5) * FLT_SEAT_PITCH
		for fltX: float in [-1.0, 1.0]:
			_arrFree.append(Vector2(fltX * fltSide, fltZ))
	_lgtInside = OmniLight3D.new()
	_lgtInside.name = "Inside"
	_lgtInside.position = _aabbGlass.get_center()
	_lgtInside.light_color = COL_LIGHT
	_lgtInside.light_specular = 0.2
	_lgtInside.omni_range = FLT_LIGHT_RANGE
	_lgtInside.distance_fade_enabled = true
	_lgtInside.distance_fade_begin = 250.0
	_lgtInside.distance_fade_length = 50.0
	_lgtInside.visible = false
	add_child(_lgtInside)


## How many people are in this carriage (at most INT_MOST are shown).
func show_people(intCount: int) -> void:
	var intWant := mini(intCount, INT_MOST)
	while _arrRiders.size() > intWant:
		var objGone: Rider = _arrRiders.pop_back()
		_arrFree.append(objGone.vc2Seat)
		_bolPeopleShown = false
	while _arrRiders.size() < intWant and not _arrFree.is_empty():
		var objNew := Rider.new()
		objNew.vc2Seat = _arrFree.pop_at(_rngWho.randi_range(0, _arrFree.size() - 1))
		objNew.vc3At = Vector3(objNew.vc2Seat.x, 0.0, objNew.vc2Seat.y)
		objNew.fltSize = _rngWho.randf_range(0.88, 1.1)
		_arrRiders.append(objNew)
		_bolPeopleShown = false


## How many are shown.
func get_people() -> int:
	return _arrRiders.size()


func _process(fltDelta: float) -> void:
	var fltLights := GameSettings.fltNightLights
	if fltLights != _fltShown:
		_fltShown = fltLights
		var bolLit := fltLights > 0.1
		for intI: int in _arrMeshes.size():
			_arrMeshes[intI].material_overlay = _arrMaterials[intI] if bolLit else null
		_lgtInside.visible = bolLit
		_lgtInside.light_energy = FLT_LIGHT * smoothstep(0.1, 0.9, fltLights)
	if fltLights <= 0.1 or not is_visible_in_tree():
		return
	var camNow := get_viewport().get_camera_3d()
	if not _arrRiders.is_empty() and camNow != null and camNow.global_position.distance_to(global_position) < FLT_NEAR:
		_move_people(fltDelta)
		_bolPeopleShown = false
	if not _bolPeopleShown:
		_bolPeopleShown = true
		_show_riders()


## Now and then someone looks round, or gets up and walks to another seat.
func _move_people(fltDelta: float) -> void:
	_fltNext -= fltDelta
	if _fltNext <= 0.0:
		_fltNext = _rngWho.randf_range(2.0, 6.0)
		var objWho := _arrRiders[_rngWho.randi_range(0, _arrRiders.size() - 1)]
		if objWho.arrWay.is_empty():
			if _rngWho.randf() < 0.4 and not _arrFree.is_empty():
				_change_seat(objWho)
			else:
				objWho.fltLeanTo = _rngWho.randf_range(-0.16, 0.16)
	for objWho: Rider in _arrRiders:
		objWho.fltLean = lerpf(objWho.fltLean, objWho.fltLeanTo, 1.0 - exp(-2.5 * fltDelta))
		if not objWho.arrWay.is_empty():
			objWho.vc3At = objWho.vc3At.move_toward(objWho.arrWay[0], FLT_WALK * fltDelta)
			if objWho.vc3At.is_equal_approx(objWho.arrWay[0]):
				objWho.arrWay.pop_front()


## Up, into the aisle, along it, in and down again.
func _change_seat(objWho: Rider) -> void:
	var vc2To: Vector2 = _arrFree.pop_at(_rngWho.randi_range(0, _arrFree.size() - 1))
	_arrFree.append(objWho.vc2Seat)
	objWho.vc2Seat = vc2To
	objWho.fltLeanTo = 0.0
	objWho.arrWay = [Vector3(objWho.vc3At.x, 1.0, objWho.vc3At.z), Vector3(0.0, 1.0, objWho.vc3At.z),
		Vector3(0.0, 1.0, vc2To.y), Vector3(vc2To.x, 1.0, vc2To.y), Vector3(vc2To.x, 0.0, vc2To.y)]


func _show_riders() -> void:
	var arrPeople := PackedVector4Array()
	arrPeople.resize(INT_MOST) # (The shader's array has this many, whoever is aboard.)
	var fltSeated := _aabbGlass.position.y + _aabbGlass.size.y * FLT_SEAT_HEAD
	for intI: int in _arrRiders.size():
		var objWho := _arrRiders[intI]
		var fltHead := fltSeated + (objWho.fltSize - 1.0) * 0.5 + objWho.vc3At.y * FLT_STAND_UP
		if not objWho.arrWay.is_empty():
			fltHead += absf(sin(objWho.vc3At.z * 4.5)) * 0.03 # Steps.
		arrPeople[intI] = Vector4(objWho.vc3At.x, fltHead, objWho.vc3At.z + objWho.fltLean, objWho.fltSize)
	for matGlass: ShaderMaterial in _arrMaterials:
		matGlass.set_shader_parameter("people", arrPeople)
		matGlass.set_shader_parameter("people_count", _arrRiders.size())
