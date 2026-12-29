class_name Train
extends Node3D
## The player's train: a loco and its carriages (TrainCar children, loco first) following
## the railway line by distance. One lever from full brake to full power, with momentum,
## the pull of the grade and a soft speed limit (TrainDrive does the sums). Cozy and
## forgiving: no derailing, it simply holds still when stopped.
##
## Controls: W / Up raise the lever (more power), S / Down lower it (less power, then brake),
## X sets it to coast, Space holds the brakes on gently while held, F changes direction
## when stopped, A / Left and D / Right set the next points ahead to the left or right track
## (until the train is within TrainPath.FLT_AHEAD metres of them). Keys are ignored while the
## fly camera is in use.
##
## Junctions: the train runs along a TrainPath (main line, sidings and passing loops joined
## end to end); TrainDrive.fltDistance is the distance along that path, so on the main line,
## facing forwards, it is the main-line distance. The picks at the points are kept in the
## Railway (dicPoints), so its signals show them.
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

## The lever while held (some brake).
const FLT_HOLD_LEVER := -0.5

## Sent when the player sets a set of points (Vector2i(branch, end)).
signal points_set(vc2iPoints: Vector2i, bolBranch: bool)

## The driving sums (lever, speed, distance along the path, direction).
var objDrive := TrainDrive.new()
## The way through the tracks (null until the line is ready).
var objPath: TrainPath
var arrCars: Array[TrainCar] = []
## The headlamp, the red lamp at the back and the embers in the funnel, at night.
var nodLights: TrainLights
## Held still (the arrival scene): the keys and levers don't drive it and the brakes are
## on (FLT_HOLD_LEVER), so it can't creep on a grade; let go, the lever is back at coast.
var bolHeld := false:
	set(bolNew):
		if bolHeld and not bolNew:
			objDrive.fltLever = 0.0
		bolHeld = bolNew
		if bolNew:
			objDrive.fltLever = FLT_HOLD_LEVER

var _bolPlaced := false
var _intLastBranch := -1 # The branch the train was last on (its points go back to straight once it's left).
var _bolStarted := false
var _fltLastMove := 0.0 # Metres the last physics tick moved it along the path.
var _fltPlacedAt := 0.0 # Path distance the cars were last placed at.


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
	nodLights = TrainLights.make(self, arrCars, self)
	visible = false


## Shares intCount people out over the carriages, to be seen through the windows at night.
func show_people(intCount: int) -> void:
	var arrCarriages: Array[TrainCar] = []
	for objCar: TrainCar in arrCars.slice(1):
		if not objCar.bolCargo:
			arrCarriages.append(objCar)
	for intI: int in arrCarriages.size():
		arrCarriages[intI].show_people(ceili(float(intCount - intI) / float(arrCarriages.size())))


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


## Distance along the path to draw the train at: between where the last two physics ticks put
## it, so it moves a little every frame however fast the screen is (the ticks are 60 a second).
func get_shown_distance() -> float:
	return objDrive.fltDistance - _fltLastMove * (1.0 - Engine.get_physics_interpolation_fraction())


## Unit direction the loco points (towards the front of the train), in world space.
func get_forward() -> Vector3:
	if objPath == null:
		return Vector3.FORWARD
	return objPath.forward_at(objDrive.fltDistance)


## Scene position of the bed (centre line) fltBehind metres behind the front of the loco,
## along the track the train is on (negative: ahead of it), as drawn this frame.
func get_scene_point(fltBehind: float) -> Vector3:
	return nodRailway.to_scene(objPath.point_at(get_shown_distance() - fltBehind))


## Unit direction the loco points (towards the front of the train) fltBehind metres behind
## the front of the loco, as drawn this frame.
func get_scene_forward(fltBehind: float) -> Vector3:
	return objPath.forward_at(get_shown_distance() - fltBehind)


## Rise over run fltBehind metres behind the front of the loco, going the way the loco
## points (positive: the loco end is higher).
func get_grade_at(fltBehind: float) -> float:
	return objPath.grade_at(objDrive.fltDistance - fltBehind)


## World position (x, height, z) of the bed fltBehind metres behind the front of the loco.
func get_world_point(fltBehind: float = 0.0) -> Vector3:
	return objPath.point_at(objDrive.fltDistance - fltBehind)


## Metres the middle of the train is above the snow line there (negative: below it, in a
## thaw or a dip), using the world settings' snow_line_at().
func get_height_above_snow_line() -> float:
	var vc3At := get_world_point(get_train_length() * 0.5)
	var resWorld := nodRailway.nodTerrain.settings as SnowMountainSettings if nodRailway != null and nodRailway.nodTerrain != null else null
	if resWorld == null:
		return vc3At.y - 1000.0
	return vc3At.y - resWorld.snow_line_at(vc3At.x, vc3At.z)


## The main-line distance beside the front of the loco (on a branch: of the main line beside it).
func get_main_distance() -> float:
	return objPath.main_distance(objDrive.fltDistance) if objPath != null else objDrive.fltDistance


## [track, lower, higher]: the track the whole train is on (-1 the main line, else a branch)
## and the main-line distances beside its two ends; [] while it straddles a set of points.
func get_track_span() -> Array:
	return objPath.span(get_back_distance(), objDrive.fltDistance) if objPath != null else []


## The station whose platform the whole train stands beside, or null.
func station_holding() -> RailStation:
	var arrSpan := get_track_span()
	if arrSpan.is_empty():
		return null
	return nodRailway.objRoute.station_holding_on(arrSpan[0], arrSpan[1], arrSpan[2])


## The next points ahead of the leading end within fltReach metres: {} if none, else
## {"points": Vector2i, "branch": RailBranch, "distance": m, "locked": bool, "branch_side":
## -1 left / 1 right of the way the train is going, "to_branch": bool (set for the branch)}.
func get_points_ahead(fltReach: float = 1500.0) -> Dictionary:
	if objPath == null:
		return {}
	var dicNext := objPath.next_points(get_lead_distance(), objDrive.intDirection, fltReach)
	if dicNext.is_empty():
		return {}
	var vc2iKey: Vector2i = dicNext.points
	var objBranch := nodRailway.objRoute.get_branch(vc2iKey.x)
	dicNext["branch"] = objBranch
	dicNext["branch_side"] = objBranch.intSide * (1 if vc2iKey.y == 0 else -1)
	dicNext["to_branch"] = bool(nodRailway.dicPoints.get(vc2iKey, false))
	return dicNext


## The next station ahead of the leading end, within fltReach metres along the way the
## points are set (objSkip left out): {"station": RailStation, "distance": m, "branch":
## RailBranch or null}, where branch is a siding the station is in that the points ahead are
## not set for yet (the distance then goes in by the siding). {} when there is none.
func get_next_stop(fltReach: float = 15000.0, objSkip: RailStation = null) -> Dictionary:
	if objPath == null:
		return {}
	var objRoute := nodRailway.objRoute
	var arrBest: Array[Dictionary] = [{}]
	objPath.walk(get_lead_distance(), objDrive.intDirection, fltReach, func(intTrack: int, fltFrom: float, fltTo: float, intDir: int, fltWalked: float, vc2iKey: Vector2i) -> bool:
		var dicBest: Dictionary = arrBest[0]
		# Passed points for a siding station without taking them: it's still the next stop
		# if nothing nearer comes first.
		# (Going backwards, a station loop's points are where it comes back in.)
		if vc2iKey.x >= 0 and vc2iKey.x < RailBranch.INT_SPUR_BASE and intTrack < 0:
			var objSide := objRoute.get_branch(vc2iKey.x)
			var objThere := objRoute.get_station(objSide.intStation)
			if objThere != null and objThere != objSkip:
				var fltVia := fltWalked + (objThere.stop_at(1) - objSide.fltJoinAt if vc2iKey.y == 0 else objSide.get_rejoin_at() - objThere.stop_at(-1))
				if dicBest.is_empty() or fltVia < float(dicBest.distance):
					dicBest = {"station": objThere, "distance": fltVia, "branch": objSide}
		for objStation: RailStation in _stations_on(intTrack):
			if objStation == objSkip:
				continue
			var fltStop := objStation.stop_at(intDir) - objStation.fltTrackOffset
			if (fltStop - fltFrom) * float(intDir) < -1.0 or (fltStop - fltTo) * float(intDir) > 0.0:
				continue
			var fltAway := fltWalked + absf(fltStop - fltFrom)
			if dicBest.is_empty() or fltAway < float(dicBest.distance):
				dicBest = {"station": objStation, "distance": fltAway, "branch": null}
		arrBest[0] = dicBest
		return not dicBest.is_empty() and float(dicBest.distance) <= fltWalked + absf(fltTo - fltFrom))
	return arrBest[0]


## The stations on a track: the main line's (not in sidings), or a siding's own.
func _stations_on(intTrack: int) -> Array[RailStation]:
	var objRoute := nodRailway.objRoute
	var arrOut: Array[RailStation] = []
	if intTrack >= 0:
		var objStation := objRoute.get_station(objRoute.get_branch(intTrack).intStation)
		if objStation != null:
			arrOut.append(objStation)
		return arrOut
	for intI: int in objRoute.get_station_count():
		var objStation := objRoute.get_station(intI)
		if objStation.intBranch < 0:
			arrOut.append(objStation)
	return arrOut


## The track the leading end is on (-1 the main line, else a branch).
func get_lead_track() -> int:
	return int(objPath.locate(get_lead_distance())[0]) if objPath != null else -1


## F or the reverser: changes direction, only when stopped. Returns true if it changed.
func change_direction() -> bool:
	if not objDrive.reverse():
		return false
	direction_changed.emit(objDrive.intDirection)
	return true


## A / D: sets the next points ahead for the left (-1) or right (1) track, unless locked.
func pick_side(intSide: int) -> void:
	var dicNext := get_points_ahead()
	if dicNext.is_empty() or dicNext.locked:
		return
	var bolBranch: bool = intSide == int(dicNext.branch_side)
	nodRailway.dicPoints[dicNext.points] = bolBranch
	points_set.emit(dicNext.points, bolBranch)


## Puts the train (stopped, facing forwards along the track) with the front of the loco at
## fltFront along track intTrack (-1 the main line). For tools and tests.
func place_at(intTrack: int, fltFront: float) -> void:
	objDrive.fltSpeed = 0.0
	objDrive.fltLever = 0.0
	objDrive.intDirection = 1
	objDrive.fltDistance = fltFront
	_fltLastMove = 0.0
	_fltPlacedAt = fltFront
	objPath.reset(intTrack, fltFront, 1, fltFront)
	_lay_path()
	_intLastBranch = intTrack


func _unhandled_input(evtInput: InputEvent) -> void:
	if not _driving() or not (evtInput is InputEventKey):
		return
	var evtKey := evtInput as InputEventKey
	if not evtKey.pressed or evtKey.echo:
		return
	if evtKey.keycode == KEY_X:
		objDrive.fltLever = 0.0
	elif evtKey.keycode == KEY_F:
		change_direction()
	elif evtKey.keycode == KEY_A or evtKey.keycode == KEY_LEFT:
		pick_side(-1)
	elif evtKey.keycode == KEY_D or evtKey.keycode == KEY_RIGHT:
		pick_side(1)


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
	if bolHeld:
		objDrive.fltLever = FLT_HOLD_LEVER
	_lay_path()
	var fltBefore := objDrive.fltDistance
	objDrive.step(fltDelta, objPath.grade_at(objDrive.fltDistance - get_train_length() * 0.5))
	_fltLastMove = objDrive.fltDistance - fltBefore
	_lay_path()
	_reset_points_behind()
	_follow_fork()
	nodRailway.fltFocus = get_main_distance()
	if not _bolPlaced:
		_fltPlacedAt = get_shown_distance()
		_place_cars()


## Once the whole train has come off a branch back onto the main line, that branch's points
## go back to straight on (so driving on doesn't take you back in).
func _reset_points_behind() -> void:
	var arrSpan := get_track_span()
	if arrSpan.is_empty():
		var intFront := int(objPath.locate(objDrive.fltDistance)[0])
		_intLastBranch = intFront if intFront >= 0 else int(objPath.locate(get_back_distance())[0])
		return
	var intTrack: int = arrSpan[0]
	if intTrack >= 0:
		_intLastBranch = intTrack
	elif _intLastBranch >= 0:
		for intEnd: int in 2:
			if bool(nodRailway.dicPoints.get(Vector2i(_intLastBranch, intEnd), false)):
				nodRailway.dicPoints[Vector2i(_intLastBranch, intEnd)] = false
				points_set.emit(Vector2i(_intLastBranch, intEnd), false)
		_intLastBranch = -1
		# Forget the way back in behind the train: from here on it goes as the points are set.
		objPath.trim_to(get_back_distance(), objDrive.fltDistance)
		_lay_path()


## Valley forks: once the whole train is on the other side of one not decided yet, that side is
## the line; and once it has passed the first station there, the side it left is cut.
func _follow_fork() -> void:
	var objFork := nodRailway.objLine.get_open_fork()
	if objFork == null:
		return
	var arrSpan := get_track_span()
	if arrSpan.is_empty():
		return
	if int(arrSpan[0]) == objFork.get_number():
		var fltFront := objPath.main_distance(objDrive.fltDistance)
		var intDir := objPath.track_dir(objDrive.fltDistance)
		nodRailway.change_side()
		objPath.objRoute = nodRailway.objRoute
		objPath.reset(-1, fltFront, intDir, objDrive.fltDistance)
		_intLastBranch = -1
		_lay_path()
		points_set.emit(Vector2i(objFork.get_number(), 0), false)
	elif int(arrSpan[0]) < 0:
		nodRailway.settle_fork(arrSpan[1])


## Lays the path round the train (further ahead of whichever end leads) and sets the drive's
## limits where it meets a buffer stop (or the end of the line planned so far).
func _lay_path() -> void:
	var fltLength := get_train_length()
	var fltP := objDrive.fltDistance
	if objDrive.intDirection > 0:
		objPath.cover(fltP - fltLength - 2.0, fltP + TrainPath.FLT_AHEAD)
	else:
		objPath.cover(fltP - fltLength - TrainPath.FLT_AHEAD, fltP + 2.0)
	objDrive.fltMinDistance = objPath.get_low_limit() + fltLength
	objDrive.fltMaxDistance = objPath.get_high_limit()


## Puts the train at its start: a station's stop board (facing intStartDirection), or
## fltStartDistance.
func _start_on_line(objRoute: RailRoute) -> void:
	objPath = TrainPath.new(objRoute)
	objPath.dicPoints = nodRailway.dicPoints
	var objStation := objRoute.get_station(nodRailway.get_start_station(intStartStation)) if intStartStation >= 0 else null
	var fltFront := maxf(fltStartDistance, get_train_length() + RailBranch.FLT_BUFFER)
	var intTrack := -1
	if objStation != null:
		if intStartDirection < 0:
			objDrive.intDirection = -1
			fltFront = objStation.stop_at(-1) + get_train_length()
			direction_changed.emit(-1)
		else:
			fltFront = objStation.stop_at(1)
		intTrack = objStation.intBranch
		fltFront = maxf(fltFront, get_train_length() + RailBranch.FLT_BUFFER) - objStation.fltTrackOffset
	# Facing forwards along the track; on the main line, the path distance is the main-line distance.
	objDrive.fltDistance = fltFront
	objPath.reset(intTrack, fltFront, 1, fltFront)
	_lay_path()


func _process(_fltDelta: float) -> void:
	# Every frame, for smooth motion between physics ticks (and after a floating-origin shift).
	if _bolPlaced and nodRailway != null and nodRailway.bolReady:
		_place_cars()


## Puts the cars on the line at get_shown_distance(), their wheels turned to match.
func _place_cars() -> void:
	var fltFront := get_shown_distance()
	var fltMoved := fltFront - _fltPlacedAt
	_fltPlacedAt = fltFront
	var vc3Up := Vector3.UP * TrackMesh.FLT_RAIL_TOP
	global_position = nodRailway.to_scene(objPath.point_at(fltFront) + vc3Up)
	for objCar: TrainCar in arrCars:
		var fltMid := fltFront - objCar.fltLength * 0.5
		var vc3A := objPath.point_at(fltMid + objCar.fltBogieSpacing * 0.5)
		var vc3B := objPath.point_at(fltMid - objCar.fltBogieSpacing * 0.5)
		var vc3Mid := nodRailway.to_scene((vc3A + vc3B) * 0.5 + vc3Up)
		objCar.global_transform = Transform3D(Basis.looking_at(vc3A - vc3B, Vector3.UP), vc3Mid)
		objCar.roll(fltMoved)
		fltFront -= objCar.fltLength + fltCouplingGap
	if not _bolPlaced:
		_bolPlaced = true
		visible = true


## Keys drive the train unless the fly camera is the one in use, or it's held.
func _driving() -> bool:
	if bolHeld:
		return false
	var camNow := get_viewport().get_camera_3d()
	return not (camNow is FlyCamera)
