class_name RailBranch
extends RailTrack
## A branch off the main line at a set of points (a junction), running beside it at
## FLT_SPACING metres between track centres, on the same level bed:
## - SIDING: a dead end with a buffer stop. Siding stations have their platform beside it, on
##   the far side from the main line: drive in, call there, and back out.
## - LOOP: a loop that comes back into the main line further on, so you can pick either side
##   through it: a passing loop between stations, or a station loop (intStation set) with the
##   platform beside it: drive in, call, and drive on out at the far end.
## The branch leaves the main line at fltJoinAt (the points, where the player picks left or
## right going forwards) and eases out to the side over FLT_TURNOUT metres; a loop eases
## back in over its last FLT_TURNOUT metres to the second set of points at get_rejoin_at()
## (picked there going backwards).
##
## Distances along a branch are measured like the main line's beside it: distance s on the
## branch is beside main-line distance fltJoinAt + s, so a branch is as long as the stretch
## of main line it runs beside (a hair longer or shorter on curves, which you won't see).
##
## Drop it in: you don't; RailRoute makes them as it plans (get_branch()). The Railway draws
## them and the Train's path (TrainPath) runs onto them.

enum Kind { SIDING, LOOP }

## Metres over which the branch eases out from the main line to its full spacing.
const FLT_TURNOUT := 80.0
## Metres between the main line's and the branch's centre lines.
const FLT_SPACING := 5.0
## Metres short of a siding's end where the front of the train stops (the buffer stop).
const FLT_BUFFER := 2.0

## 0 for the first branch, counting up along the line.
var intIndex := 0
var enmKind := Kind.SIDING
## 1: on the right of the main line going forwards, -1: on the left.
var intSide := 1
## Main-line distance of the points where the branch leaves.
var fltJoinAt := 0.0
## Metres along the branch (from the points to the buffer stop, or to the second points).
var fltLength := 0.0
## Index of the station beside a siding or station loop, or -1.
var intStation := -1

var _wrfRoute: WeakRef


func _init(objRoute: RailRoute = null) -> void:
	fltBallastDrop = 0.03
	if objRoute != null:
		_wrfRoute = weakref(objRoute)


## Main-line distance of a loop's second set of points (where it comes back in).
func get_rejoin_at() -> float:
	return fltJoinAt + fltLength


## Main-line distance of the end of the branch (the buffer stop or the second points).
func get_main_end() -> float:
	return fltJoinAt + fltLength


## The main-line distance beside distance fltS along the branch.
func main_at(fltS: float) -> float:
	return fltJoinAt + fltS


## Metres out from the main line's centre line at fltS along the branch.
func offset_at(fltS: float) -> float:
	return offset_profile(fltS, fltLength, FLT_SPACING, enmKind == Kind.LOOP)


## The spacing from the main line along a branch: eased out over FLT_TURNOUT from the
## points, held, and for a loop eased back in over its last FLT_TURNOUT. Static so the
## ground queries on the terrain's threads can use it without the branch.
static func offset_profile(fltS: float, fltLen: float, fltSpacing: float, bolLoop: bool) -> float:
	var fltUp := smoothstep(0.0, FLT_TURNOUT, fltS)
	if bolLoop:
		fltUp *= smoothstep(fltLen, fltLen - FLT_TURNOUT, fltS)
	return fltSpacing * fltUp


func sample_point(fltS: float) -> Vector3:
	var objRoute := _route()
	var fltM := fltJoinAt + clampf(fltS, 0.0, fltLength)
	var vc3Fwd := objRoute.sample_forward(fltM)
	var vc3Right := Vector3(-vc3Fwd.z, 0.0, vc3Fwd.x).normalized()
	return objRoute.sample_point(fltM) + vc3Right * (float(intSide) * offset_at(clampf(fltS, 0.0, fltLength)))


func sample_forward(fltS: float) -> Vector3:
	var fltA := clampf(fltS - 0.5, 0.0, fltLength - 1.0)
	return (sample_point(fltA + 1.0) - sample_point(fltA)).normalized()


func grade_at(fltS: float) -> float:
	return _route().grade_at(fltJoinAt + clampf(fltS, 0.0, fltLength))


func has_sleeper(fltS: float) -> bool:
	return offset_at(fltS) >= 1.45


## True once the main line's bed is laid all along this branch (it can be drawn and run on).
func is_ready() -> bool:
	return _route().get_length() >= get_main_end() + 20.0


## "the siding" / "the loop", for the journey card.
func describe() -> String:
	return "the siding" if enmKind == Kind.SIDING else "the loop"


## True for a station loop (a loop with a platform beside it).
func is_station_loop() -> bool:
	return enmKind == Kind.LOOP and intStation >= 0


func _route() -> RailRoute:
	return _wrfRoute.get_ref() as RailRoute
