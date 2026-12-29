class_name RailStation
extends RefCounted
## One station on the line: where its platform starts and ends (metres along the line),
## which side of the track the platform is on, and its name. The route planner (RailRoute)
## makes these as it plans: the line is laid straight and level along the platform, and the
## ground beside it is levelled into a yard for the station buildings.
##
## A siding station's platform is beside a dead-end siding instead of the main line (see
## intBranch): drive in at the points before it, call, and back out.
##
## Now and then a station is a big one (is_big()): it has a clock tower in its yard and houses
## round it (BuildingSites.add_village()).
##
## A valley spur's station (is_cargo_only()) only has parcels waiting. Which side of a fork is the
## spur can change until the fork is decided: put_on_line() and put_on_spur() renumber it.
##
## Drop it in: you don't; RailRoute makes them (get_station(), station_ahead()). The Station
## node draws one, the Journey node stops at them.

## Metres from the platform end to the stop board (where the front of the train stops).
const FLT_STOP_MARGIN := 8.0
## How far (m) an end of the train may be out past the platform and still be beside it.
const FLT_SLACK := 3.0
## Share of stations (after the first) that are big ones.
const FLT_BIG_SHARE := 0.15

const ARR_NAME_STARTS: Array[String] = ["Snow", "Pine", "Frost", "Birch", "Elk", "Lark", "Fern", "Holly",
		"Rowan", "White", "Bramble", "Wolf", "Ash", "Cold", "Hazel", "Otter", "Robin", "Sloe", "Thorn",
		"Willow", "Glen", "Moss", "Starling", "Hare", "Juniper", "Linden", "Tarn", "Cloud"]
const ARR_NAME_ENDS: Array[String] = ["brook", "fell", "ford", "haven", "mere", "dale", "gill", "stead",
		"wick", "holm", "thwaite", "ridge", "combe", "hope", "by", "field", "water", "side", "wood", "cote"]
const ARR_NAME_KINDS: Array[String] = ["", "", "", "", " Halt", " Road", " Junction", " Bridge", " End"]

## 0 for the first station (at the buffer stop), counting up along the line.
var intIndex := 0
## Metres along the line where the platform starts and ends.
var fltStart := 0.0
var fltEnd := 0.0
## 1: platform on the right going forwards (towards larger distances), -1: on the left.
var intSide := 1
var strName := ""
## -1: beside the main line. Else the siding (RailBranch index) the platform is beside: the
## platform's distances are still main-line distances (the siding runs beside the main line,
## see RailBranch), and fltTrackOffset is where the siding's own distances start.
var intBranch := -1
var fltTrackOffset := 0.0
## -1 a short platform, 0 a normal one, 1 a long one (see RailRoute.platform_length()).
var intLengthKind := 0


## The numbers of the stations parcels waiting here go to, when it isn't simply the next ones
## along the line (a spur's station: the ones around the fork).
var arrCargoTo: Array[int] = []


## Where the front of the train should stop (the stop board), travelling in intDirection
## (1 forwards, -1 backwards). Backwards, the front is the end of the train furthest back.
func stop_at(intDirection: int) -> float:
	return fltEnd - FLT_STOP_MARGIN if intDirection > 0 else fltStart + FLT_STOP_MARGIN


## Middle of the platform (m along the line).
func get_middle() -> float:
	return (fltStart + fltEnd) * 0.5


## True when the whole train (from fltBack to fltFront along the line) is beside the platform,
## with a little slack at either end.
func holds(fltBack: float, fltFront: float) -> bool:
	return overhang(fltBack, fltFront) == 0


## Whole metres that end of the train is out past the platform and its slack: above 0 past the far end
## (fltEnd), below 0 before the near one. Less than a metre is 0, and a good stop.
func overhang(fltBack: float, fltFront: float) -> int:
	var intFar := floori(fltFront - (fltEnd + FLT_SLACK))
	var intNear := floori((fltStart - FLT_SLACK) - fltBack)
	return intFar if intFar > 0 else -maxi(intNear, 0)


## "short", "normal" or "long" (the platform).
func length_name() -> String:
	return ["short", "normal", "long"][clampi(intLengthKind + 1, 0, 2)]


## True for a station at the end of a siding.
func is_siding() -> bool:
	return intBranch >= 0


## True for the one station on a valley spur: parcels only, never passengers.
func is_cargo_only() -> bool:
	return intIndex >= RailBranch.INT_SPUR_BASE


## Makes it station intNumber on the main line of its route.
func put_on_line(intSeed: int, intNumber: int) -> void:
	intIndex = intNumber
	strName = make_name(intSeed, intNumber)
	intBranch = -1
	fltTrackOffset = 0.0
	arrCargoTo = []


## Makes it the cargo station of the spur intSpur, which leaves the main line at fltJoinAt
## after station intAfter.
func put_on_spur(intSeed: int, intSpur: int, fltJoinAt: float, intAfter: int) -> void:
	intIndex = intSpur
	strName = make_name(intSeed, intSpur)
	intBranch = intSpur
	fltTrackOffset = fltJoinAt
	arrCargoTo = [intAfter, intAfter + 1, intAfter + 1, intAfter + 2]


## True for the rare station with a clock tower and houses round it; seeded, so always the
## same ones on a seed. (It doesn't change the line, so it is not one of the planner's settings.)
static func is_big(intSeed: int, intStationIndex: int) -> bool:
	if intStationIndex <= 0 or intStationIndex >= RailBranch.INT_SPUR_BASE:
		return false
	var rngBig := RandomNumberGenerator.new()
	rngBig.seed = hash(Vector3i(intSeed, intStationIndex, 7717))
	return rngBig.randf() < FLT_BIG_SHARE


## A cozy made-up name for a station; the same seed and index always give the same name.
static func make_name(intSeed: int, intStationIndex: int) -> String:
	var rngName := RandomNumberGenerator.new()
	rngName.seed = hash(Vector2i(intSeed, intStationIndex * 7 + 3))
	var strFirst := ARR_NAME_STARTS[rngName.randi() % ARR_NAME_STARTS.size()]
	var strSecond := ARR_NAME_ENDS[rngName.randi() % ARR_NAME_ENDS.size()]
	var strKind := ARR_NAME_KINDS[rngName.randi() % ARR_NAME_KINDS.size()]
	return strFirst + strSecond + strKind
