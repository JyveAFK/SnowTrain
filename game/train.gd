class_name Train
extends Node3D
## The player's train: a loco and its carriages (TrainCar children, loco first) following
## the railway line by distance. One lever from full brake to full power, with momentum,
## the pull of the grade and a soft speed limit (TrainDrive does the sums). Cozy and
## forgiving: no derailing, it simply holds still when stopped.
##
## Controls: W / Up raise the lever (more power), S / Down lower it (less power, then brake),
## X sets it to coast, Space holds the brakes on gently while held, F changes direction
## when stopped. Keys are ignored while the fly camera is in use.
##
## Drop it in: a Node3D in the main scene with this script; point `nodRailway` at the
## Railway; put TrainCar scenes under it (the loco first). The node itself sits at the
## front of the loco, so cameras and the terrain can follow it.

## Sent when the direction changes (1 forwards, -1 backwards).
signal direction_changed(intDirection: int)

@export var nodRailway: Railway

@export_group("Start")
## Station to start at, standing at its stop board (0 is the first, by the buffer stop).
## -1: start at fltStartDistance instead. A continued journey sets this from the save.
@export var intStartStation: int = 0
## 1: facing forwards along the line (the loco leads), -1: backwards (the last car leads).
@export var intStartDirection: int = 1
## Metres along the line where the front of the loco starts when intStartStation is -1.
@export var fltStartDistance: float = 150.0

@export_group("Driving")
## Top speed (m/s). 22 m/s is about 80 km/h.
@export var fltSpeedLimit: float = 22.0
## Mass of the whole train (kg).
@export var fltMass: float = 150000.0
## Pull at low speed (N).
@export var fltMaxForce: float = 90000.0
## Power (W): the pull falls off as power / speed.
@export var fltPower: float = 900000.0
## Deceleration at full brake (m/s²).
@export var fltMaxBrake: float = 0.9
## How fast the lever moves while a key is held (per second, full range is 2).
@export var fltLeverRate: float = 0.7
## Gap between cars (m).
@export var fltCouplingGap: float = 0.4

## The driving sums (lever, speed, distance, direction).
var objDrive := TrainDrive.new()
var arrCars: Array[TrainCar] = []

var _bolPlaced := false
var _bolStarted := false


func _ready() -> void:
	for nodChild: Node in get_children():
		if nodChild is TrainCar:
			arrCars.append(nodChild as TrainCar)
	objDrive.fltMass = fltMass
	objDrive.fltMaxForce = fltMaxForce
	objDrive.fltPower = fltPower
	objDrive.fltMaxBrake = fltMaxBrake
	objDrive.fltSpeedLimit = fltSpeedLimit
	objDrive.fltDistance = fltStartDistance
	objDrive.fltMinDistance = get_train_length() + 2.0 # The last car stops at the buffer.
	visible = false


## Metres from the front of the loco to the back of the last car.
func get_train_length() -> float:
	var fltTotal := 0.0
	for objCar: TrainCar in arrCars:
		fltTotal += objCar.fltLength + fltCouplingGap
	return fltTotal


## Distance along the line of the end of the train that leads in the direction of travel.
func get_lead_distance() -> float:
	return objDrive.fltDistance if objDrive.intDirection > 0 else objDrive.fltDistance - get_train_length()


## Distance along the line of the back of the last car.
func get_back_distance() -> float:
	return objDrive.fltDistance - get_train_length()


## Speed in m/s (never negative; see get_direction()).
func get_speed() -> float:
	return objDrive.fltSpeed


func get_direction() -> int:
	return objDrive.intDirection


## Distance of the front of the loco along the line (m).
func get_distance() -> float:
	return objDrive.fltDistance


## Unit direction the loco points (towards larger distances), in scene space.
func get_forward() -> Vector3:
	if nodRailway == null or not nodRailway.bolReady:
		return Vector3.FORWARD
	return nodRailway.objRoute.sample_forward(objDrive.fltDistance)


## Scene position of the bed (centre line) fltBehind metres behind the front of the loco,
## along the track the train is on (negative: ahead of it).
func get_scene_point(fltBehind: float) -> Vector3:
	return nodRailway.to_scene(nodRailway.objRoute.sample_point(objDrive.fltDistance - fltBehind))


## Unit direction the loco points (towards the front of the train) fltBehind metres behind
## the front of the loco.
func get_scene_forward(fltBehind: float) -> Vector3:
	return nodRailway.objRoute.sample_forward(objDrive.fltDistance - fltBehind)


## Rise over run fltBehind metres behind the front of the loco, going the way the loco
## points (positive: the loco end is higher).
func get_grade_at(fltBehind: float) -> float:
	return nodRailway.objRoute.grade_at(objDrive.fltDistance - fltBehind)


## True while the end of the train the chase camera sits behind is in a tunnel.
func tail_in_tunnel() -> bool:
	return false


func _unhandled_input(evtInput: InputEvent) -> void:
	if not _driving() or not (evtInput is InputEventKey):
		return
	var evtKey := evtInput as InputEventKey
	if not evtKey.pressed or evtKey.echo:
		return
	if evtKey.keycode == KEY_X:
		objDrive.fltLever = 0.0
	elif evtKey.keycode == KEY_F:
		if objDrive.reverse():
			direction_changed.emit(objDrive.intDirection)


func _physics_process(fltDelta: float) -> void:
	if nodRailway == null or not nodRailway.bolReady:
		return
	var objRoute := nodRailway.objRoute
	if not _bolStarted:
		_bolStarted = true
		_start_on_line(objRoute)
	if _driving():
		var fltMove := 0.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			fltMove += 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			fltMove -= 1.0
		objDrive.fltLever = clampf(objDrive.fltLever + fltMove * fltLeverRate * fltDelta, -1.0, 1.0)
		if Input.is_key_pressed(KEY_SPACE):
			objDrive.fltLever = move_toward(objDrive.fltLever, -0.6, 2.0 * fltDelta)
	objDrive.fltMaxDistance = objRoute.get_length() - 50.0
	var fltBefore := objDrive.fltDistance
	objDrive.step(fltDelta, objRoute.grade_at(objDrive.fltDistance - get_train_length() * 0.5))
	var fltMoved := objDrive.fltDistance - fltBefore
	nodRailway.fltFocus = objDrive.fltDistance
	_place_cars(objRoute, fltMoved)


## Puts the train at its start: a station's stop board (facing intStartDirection), or
## fltStartDistance.
func _start_on_line(objRoute: RailRoute) -> void:
	var objStation := objRoute.get_station(intStartStation) if intStartStation >= 0 else null
	if objStation == null:
		objDrive.fltDistance = maxf(fltStartDistance, objDrive.fltMinDistance)
		return
	if intStartDirection < 0:
		objDrive.intDirection = -1
		objDrive.fltDistance = objStation.stop_at(-1) + get_train_length()
		direction_changed.emit(-1)
	else:
		objDrive.fltDistance = objStation.stop_at(1)
	objDrive.fltDistance = maxf(objDrive.fltDistance, objDrive.fltMinDistance)


func _process(_fltDelta: float) -> void:
	# Keep the cars on the line after a floating-origin shift between physics frames.
	if _bolPlaced and nodRailway != null and nodRailway.bolReady:
		_place_cars(nodRailway.objRoute, 0.0)


func _place_cars(objRoute: RailRoute, fltMoved: float) -> void:
	var vc3Up := Vector3.UP * TrackMesh.FLT_RAIL_TOP
	global_position = nodRailway.to_scene(objRoute.sample_point(objDrive.fltDistance) + vc3Up)
	var fltFront := objDrive.fltDistance
	for objCar: TrainCar in arrCars:
		var fltMid := fltFront - objCar.fltLength * 0.5
		var vc3A := objRoute.sample_point(fltMid + objCar.fltBogieSpacing * 0.5)
		var vc3B := objRoute.sample_point(fltMid - objCar.fltBogieSpacing * 0.5)
		var vc3Mid := nodRailway.to_scene((vc3A + vc3B) * 0.5 + vc3Up)
		objCar.global_transform = Transform3D(Basis.looking_at(vc3A - vc3B, Vector3.UP), vc3Mid)
		objCar.roll(fltMoved)
		fltFront -= objCar.fltLength + fltCouplingGap
	if not _bolPlaced:
		_bolPlaced = true
		visible = true


## Keys drive the train unless the fly camera is the one in use.
func _driving() -> bool:
	var camNow := get_viewport().get_camera_3d()
	return not (camNow is FlyCamera)
