class_name PlatformDoor
extends RefCounted
## One carriage door during an arrival scene: one person goes through at a time, whoever gets off
## goes first, and those getting on queue beside it.
##
## Drop it in: you don't; ArrivalScene makes one for each door it finds on the train. Places are the
## PlatformCrowd's: metres along the line, metres out from the track.

const FLT_INSIDE := 0.85 # m from the track's centre: well inside the carriage.
const FLT_FRONT := 3.1 # m from the track's centre: the clear spot in front of the door.
const FLT_WAY_OUT := 2.15 # m from the track's centre: the middle of the way in and out, which others
const FLT_WAY_ROOM := 0.45 # keep this far clear of (m).
const FLT_QUEUE_OUT := 3.05 # m from the track's centre to the queue.
const FLT_QUEUE_FROM := 1.0 # m beside the door to the first in the queue.
const FLT_QUEUE_GAP := 0.78 # m between people in it.
const FLT_JOIN := 2.5 # m from the end of the queue where someone joins it.

## Metres along the line.
var fltAlong := 0.0
## Which way along the platform the queue goes (1 or -1).
var fltQueueWay := 1.0
## How many still have to get off here.
var intToGetOff := 0
## How many are to get on here (to share people out over the doors).
var intToGetOn := 0

var _objInDoor: Walker
var _arrQueue: Array[Walker] = []


func get_inside() -> Vector2:
	return Vector2(fltAlong, FLT_INSIDE)


func get_front() -> Vector2:
	return Vector2(fltAlong, FLT_FRONT)


## The way in and out, for the PlatformCrowd's things: people going elsewhere walk round it.
func get_way() -> Vector2:
	return Vector2(fltAlong, FLT_WAY_OUT)


func get_queue_spot(intAt: int) -> Vector2:
	return Vector2(fltAlong + fltQueueWay * (FLT_QUEUE_FROM + FLT_QUEUE_GAP * float(intAt)), FLT_QUEUE_OUT)


## Where objWho should wait: their place in the queue, or its end until they've joined it.
func get_spot(objWho: Walker) -> Vector2:
	var intAt := _arrQueue.find(objWho)
	if intAt < 0:
		if objWho.vc2Place.distance_to(get_queue_spot(_arrQueue.size())) < FLT_JOIN:
			_arrQueue.append(objWho)
		return get_queue_spot(maxi(_arrQueue.size() - 1, 0) if _arrQueue.has(objWho) else _arrQueue.size())
	return get_queue_spot(intAt)


## How many are queueing, the one in the doorway included.
func get_waiting() -> int:
	return _arrQueue.size() + (1 if _objInDoor != null else 0)


## Takes the doorway for someone getting off, if it's free.
func start_getting_off(objWho: Walker) -> bool:
	if _objInDoor != null:
		return false
	_objInDoor = objWho
	return true


## Takes the doorway for someone getting on: first in the queue, standing at it, nobody still to get off.
func start_getting_on(objWho: Walker) -> bool:
	if _objInDoor != null or intToGetOff > 0 or _arrQueue.is_empty() or _arrQueue[0] != objWho \
			or objWho.vc2Place.distance_to(get_queue_spot(0)) > 0.5:
		return false
	_objInDoor = objWho
	_arrQueue.pop_front()
	return true


## objWho is through and clear of it.
func leave(objWho: Walker) -> void:
	if _objInDoor == objWho:
		_objInDoor = null
