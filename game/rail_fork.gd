class_name RailFork
extends RefCounted
## One valley fork (plain data): where the line parts, and the two routes that part there. Both
## are whole lines from the first station on, the same up to the points: objA goes on as the line
## would have without a fork, objB turns off into another valley. The train is always on one of
## them (bolOnB); the other hangs on that one as a spur (RailBranch.Kind.SPUR).
##
## Until the fork is decided both go on and are planned ahead. Once the train has passed the
## first station on its side, the other side is cut just past its own first station and stays a
## long siding with a parcels station.
##
## Drop it in: you don't; RailLine makes them.

## 0 for the first fork along the line. The spur and its station are number
## RailBranch.INT_SPUR_BASE + this.
var intIndex := 0
## Metres along the line of the points, and the look-ahead choices laid up to there.
var fltAt := 0.0
var intChoice := 0
## Which way objB turns off: 1 right, -1 left.
var intSide := 1
var objA: RailRoute
var objB: RailRoute
## The number of the first station past the points (on either side).
var intStation := 0
## Where each side ends if it becomes the spur (m along it): just past its first station.
var fltEndA := 0.0
var fltEndB := 0.0
## The train's side is objB.
var bolOnB := false
var bolDecided := false
## The first station past the points on each side.
var objStationA: RailStation
var objStationB: RailStation


func get_number() -> int:
	return RailBranch.INT_SPUR_BASE + intIndex


## The side the train is on, and the other one.
func get_main() -> RailRoute:
	return objB if bolOnB else objA


func get_other() -> RailRoute:
	return objA if bolOnB else objB


func get_main_station() -> RailStation:
	return objStationB if bolOnB else objStationA


func get_other_station() -> RailStation:
	return objStationA if bolOnB else objStationB


func get_other_end() -> float:
	return fltEndA if bolOnB else fltEndB
