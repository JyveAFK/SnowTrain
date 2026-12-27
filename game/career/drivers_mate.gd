class_name DriversMate
extends Node
## Help with the driving, from the upgrades (Career):
## - Station brakes, level 1 (intStationBrakes): once you ease off or brake on the way into a
##   station, it finishes the stop at the STOP board. Level 2: it begins the stop as well. Put
##   the power on (W) during a stop to run past that station instead.
## - The mate (bolHasMate): drives the whole journey. Sets off when everyone is aboard, sets
##   the points for stations, backs out of sidings, turns back now and then for people and
##   parcels going the other way, and turns round at the end of a line. Touch the lever and the
##   train is yours; G gives it back to the mate (or takes it).
##
## It works through the Train's one lever, like a player, so nothing about the driving changes.
##
## Drop it in: a Node in the main scene after the Train and the Journey, with this script; point
## it at both. The main scene (game/main.gd) sets the two levels from the career.

@export var nodTrain: Train
@export var nodJourney: Journey

## 0: none, 1: finishes a stop, 2: does the whole stop.
var intStationBrakes := 0
var bolHasMate := false
## True while the mate drives.
var bolDriving := false
## The station it is stopping for now, or null.
var objStopFor: RailStation

const KEY_MATE := KEY_G
const FLT_LOOK := 1600.0 # m ahead it looks for a station.
const FLT_LOOK_POINTS := 1400.0 # m ahead it sets points (Train.pick_side() reaches 1500 m).
const FLT_EASE := 0.42 # Share of the full brake a planned stop uses.
const FLT_CREEP := 1.2 # m/s it keeps to up to the board.
const FLT_REACHED := 0.6 # m from the board that will do.
const FLT_WAIT := 3.0 # s between "All aboard" and setting off.
const FLT_BACK_SPEED := 7.0 # m/s backing out of a siding.
const FLT_STUCK := 6.0 # s without moving before it tries the other way.
## Share of the room taken by loads for stations behind that makes the mate turn back.
const FLT_TURN_BACK := 0.35

var _objPassing: RailStation # Told to run past this one.
var _bolBackingOut := false
var _vc2iSeen := Vector2i(-1, -1) # The points last set (once each, so the player can change them).
var _fltWaited := 0.0
var _fltStill := 0.0
var _fltSet := NAN # The lever as this left it (NAN: not driving), to notice the player's hand.
var _bolCalled := false


func _unhandled_input(evtInput: InputEvent) -> void:
	if not bolHasMate or not (evtInput is InputEventKey):
		return
	var evtKey := evtInput as InputEventKey
	if evtKey.pressed and not evtKey.echo and evtKey.keycode == KEY_MATE:
		get_viewport().set_input_as_handled()
		set_driving(not bolDriving)


## The mate takes the train (true) or hands it over, coasting (false).
func set_driving(bolOn: bool) -> void:
	bolDriving = bolOn and bolHasMate
	_fltWaited = 0.0
	_fltStill = 0.0
	_vc2iSeen = Vector2i(-1, -1)
	_let_go()


## A line for the journey card ("" when there is nothing to say).
func describe() -> String:
	if objStopFor != null and not bolDriving:
		return "Station brakes on for %s   ·   W runs past" % objStopFor.strName
	if bolHasMate:
		return "Your mate is driving   ·   G takes over" if bolDriving else "G lets your mate drive"
	return ""


func _physics_process(fltDelta: float) -> void:
	if (intStationBrakes <= 0 and not bolHasMate) or nodTrain == null or nodTrain.objPath == null or nodJourney == null:
		return
	if nodTrain.bolHeld:
		_fltSet = NAN
		if nodJourney.enmPhase != Journey.Phase.TRAVELLING:
			_bolCalled = true # (The arrival scene holds the train for the whole call.)
		return
	var objDrive := nodTrain.objDrive
	if not is_nan(_fltSet) and absf(objDrive.fltLever - _fltSet) > 0.002:
		_hand_felt(objDrive.fltLever > _fltSet)
	if nodJourney.enmPhase == Journey.Phase.CALLING:
		_bolCalled = true
		if objStopFor != null or bolDriving:
			_set_lever(Train.FLT_HOLD_LEVER) # Hold still while they get off and on.
		return
	if _bolCalled:
		# The call is over: whoever drives starts from coast.
		_bolCalled = false
		if not is_nan(_fltSet):
			_let_go()
		objStopFor = null
		_objPassing = null
		_fltWaited = 0.0
	if objStopFor == null:
		_look_for_station()
	if objStopFor != null:
		_ease_in(fltDelta)
	elif bolDriving:
		_drive(fltDelta)


## The player moved the lever while this was driving.
func _hand_felt(bolMore: bool) -> void:
	if bolDriving:
		bolDriving = false
		print("[DriversMate] the player takes over")
	elif bolMore:
		_objPassing = objStopFor
	else:
		return # More brake during a stop: fine, the stop goes on.
	objStopFor = null
	_fltSet = NAN


func _set_lever(fltTo: float) -> void:
	nodTrain.objDrive.fltLever = clampf(fltTo, -1.0, 1.0)
	_fltSet = nodTrain.objDrive.fltLever


## Leaves the lever at coast and stops minding it.
func _let_go() -> void:
	if not is_nan(_fltSet):
		nodTrain.objDrive.fltLever = 0.0
	_fltSet = NAN
	objStopFor = null


# ------------------------------------------------------------------ stopping

## Deceleration of a planned stop (m/s²).
func _ease_rate() -> float:
	return nodTrain.objDrive.fltMaxBrake * FLT_EASE


## Starts a stop when the next station's braking distance is reached.
func _look_for_station() -> void:
	if _bolBackingOut or (intStationBrakes <= 0 and not bolDriving) or nodTrain.get_speed() < 0.5:
		return
	if intStationBrakes < 2 and not bolDriving and nodTrain.objDrive.fltLever > 0.0:
		return # Level 1 waits for the player to ease off.
	var dicNext := nodTrain.get_next_stop(FLT_LOOK, nodJourney.objHere)
	if dicNext.is_empty() or dicNext.branch != null or dicNext.station == _objPassing:
		return
	if nodTrain.get_speed() >= _speed_for(float(dicNext.distance)) * 0.97:
		objStopFor = dicNext.station


## The speed to be doing fltAway metres before the board.
func _speed_for(fltAway: float) -> float:
	return maxf(sqrt(2.0 * _ease_rate() * maxf(fltAway - FLT_REACHED, 0.0)), FLT_CREEP)


func _ease_in(fltDelta: float) -> void:
	var fltSpeed := nodTrain.get_speed()
	var dicNext := nodTrain.get_next_stop(FLT_LOOK, nodJourney.objHere)
	var bolThere: bool = dicNext.is_empty() or dicNext.station != objStopFor or float(dicNext.distance) <= FLT_REACHED
	if bolThere:
		_set_lever(-0.7)
		if fltSpeed < Journey.FLT_STILL:
			_fltStill += fltDelta
			if _fltStill > 1.0:
				# Stopped, but the call didn't start (part of the train off the platform).
				_objPassing = objStopFor
				_fltStill = 0.0
				_let_go()
		return
	_fltStill = 0.0
	var fltWant := _speed_for(float(dicNext.distance))
	if fltSpeed >= fltWant:
		_set_lever(-(_ease_rate() + (fltSpeed - fltWant) * 1.5) / nodTrain.objDrive.fltMaxBrake)
	elif fltSpeed < fltWant - 0.4:
		_set_lever(clampf((fltWant - fltSpeed) * 0.4, 0.15, 0.6))
	else:
		_set_lever(0.0)


# ------------------------------------------------------------------ the mate

func _drive(fltDelta: float) -> void:
	if nodJourney.enmPhase == Journey.Phase.READY and nodJourney.objHere != null and nodTrain.get_speed() < Journey.FLT_STILL and _fltWaited < FLT_WAIT:
		_set_lever(Train.FLT_HOLD_LEVER)
		_fltWaited += fltDelta
		_fltStill = 0.0
		if _fltWaited >= FLT_WAIT:
			_plan_departure()
		return
	if _bolBackingOut:
		_back_out()
	else:
		_set_points()
		_set_lever(move_toward(nodTrain.objDrive.fltLever, 1.0, 0.6 * fltDelta))
	# Up against a buffer stop: the other way, then.
	_fltStill = _fltStill + fltDelta if nodTrain.get_speed() < Journey.FLT_STILL else 0.0
	if _fltStill > FLT_STUCK:
		_fltStill = 0.0
		_bolBackingOut = false
		nodTrain.change_direction()


## Which way to go from the station just called at.
func _plan_departure() -> void:
	_vc2iSeen = Vector2i(-1, -1)
	var objHere := nodJourney.objHere
	var objRoute := nodTrain.nodRailway.objRoute
	var objBranch := objRoute.get_branch(objHere.intBranch) if objHere.is_siding() else null
	if objBranch != null and not objBranch.is_station_loop():
		if nodTrain.get_direction() > 0:
			nodTrain.change_direction()
		_bolBackingOut = true
		return
	_face(_way_for_loads(nodTrain.get_direction() < 0))


## Faces the way given (1 on, -1 back), or the other way when no station lies there.
func _face(intWay: int) -> void:
	if nodTrain.get_direction() != intWay:
		nodTrain.change_direction()
	if nodTrain.get_next_stop(15000.0, nodJourney.objHere).is_empty() and (intWay < 0 or nodTrain.nodRailway.objRoute.is_finished()):
		nodTrain.change_direction()


## On an endless line: on, but back when enough of what's aboard is for stations behind (and
## then until all of it is delivered: bolGoingBack). On a short line: the way it's going, end to end.
func _way_for_loads(bolGoingBack: bool) -> int:
	if nodTrain.nodRailway.objRoute.is_finished():
		return -1 if bolGoingBack else 1
	var intHere := nodJourney.intLastStation
	var intBack := 0
	var intOn := 0
	for arrLoads: Array[Dictionary] in [nodJourney.arrPassengers, nodJourney.arrParcels]:
		for dicLoad: Dictionary in arrLoads:
			if int(dicLoad.to) >= RailBranch.INT_SPUR_BASE:
				continue
			if int(dicLoad.to) < intHere:
				intBack += 1
			else:
				intOn += 1
	if intBack == 0:
		return 1
	if bolGoingBack or intOn == 0:
		return -1
	return -1 if float(intBack) >= FLT_TURN_BACK * float(nodJourney.intSeats + nodJourney.intParcelRoom) else 1


## Backwards out of a siding until the whole train is on the main line, then on.
func _back_out() -> void:
	var arrSpan := nodTrain.get_track_span()
	if not arrSpan.is_empty() and int(arrSpan[0]) < 0:
		_set_lever(-0.7)
		if nodTrain.get_speed() < Journey.FLT_STILL:
			_bolBackingOut = false
			_face(_way_for_loads(false)) # (It came in going on.)
		return
	_set_lever(clampf((FLT_BACK_SPEED - nodTrain.get_speed()) * 0.4, -0.5, 0.6))


## Sets the next points for a station loop or siding it hasn't just called at, else straight on.
func _set_points() -> void:
	var dicPoints := nodTrain.get_points_ahead(FLT_LOOK_POINTS)
	if dicPoints.is_empty() or bool(dicPoints.locked) or (dicPoints.points as Vector2i) == _vc2iSeen:
		return
	_vc2iSeen = dicPoints.points
	var objBranch: RailBranch = dicPoints.branch
	var bolTake := objBranch.is_station_loop() or (objBranch.enmKind == RailBranch.Kind.SIDING and nodTrain.get_direction() > 0)
	if objBranch.intStation < 0 or objBranch.intStation == nodJourney.intLastStation:
		bolTake = false
	if bolTake != bool(dicPoints.to_branch):
		nodTrain.pick_side(int(dicPoints.branch_side) * (1 if bolTake else -1))
