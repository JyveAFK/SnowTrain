class_name RailCrossing
extends RefCounted
## One place where the line crosses an earlier stretch of itself: a level crossing (a
## diamond, both tracks at the same height) or a bridge (one track carried over the other).
## The route planner (RailRoute) finds these as it plans and steers the newer track's bed to
## meet the older one level, or to clear it by FLT_CLEARANCE; then it measures how long the
## bridge has to be (where the levelled ground falls away under the upper track).
##
## Drop it in: you don't; RailRoute makes them (get_crossing_count(), get_crossing()). The
## Crossing node draws one (bridge deck, piers and abutments, or the crossing boards).

enum Kind { LEVEL, BRIDGE }

## m from bed to bed that a bridge leaves: the loco's chimney top is about 4.6 m above its
## bed, the deck about 1.5 m deep, and a little to spare.
const FLT_CLEARANCE := 7.0
## A level crossing is no more than this out of level (m) where the centre lines meet.
const FLT_LEVEL_TOLERANCE := 0.35

## 0 for the first crossing along the line.
var intIndex := 0
var enmKind := Kind.LEVEL
## Metres along the line of the newer and the older track where their centre lines meet.
var fltNewAt := 0.0
var fltOldAt := 0.0
## World x, z where they meet.
var vc2At := Vector2.ZERO
## Bed heights there (m).
var fltNewBed := 0.0
var fltOldBed := 0.0
## Angle between the two tracks (radians, 0 to PI / 2).
var fltAngle := 0.0
## How the older track's bed rises per metre going along the newer track (its own grade
## times the cos of the angle between them): a level crossing's newer bed follows it, so the
## two tracks lie in one plane there.
var fltPlaneGrade := 0.0
## Bridges: metres along the upper track where the deck starts and ends.
var fltSpanFrom := 0.0
var fltSpanTo := 0.0
## False while a bridge's ends are still being measured (RailRoute.measure_spans()); a
## bridge is drawn only once this is true. Always true for a level crossing.
var bolMeasured := false
## The planner's own: the newer bed through the crossing, one height per node from
## intProfileStart, which the bed follows exactly (intProfileMode 0, a level crossing), or
## stays above (1) or below (-1) for a bridge.
var fltProfile := PackedFloat32Array()
var intProfileStart := 0
var fltProfileBase := 0.0 # Bed height before intProfileStart that the plan started from.
var intProfileMode := 0
## True when the newer track couldn't be steered to level or full clearance (it still
## gets a bridge, but low: the route check fails on it).
var bolTight := false
## True when a game from before bunched crossings were planned together laid it: it is planned as
## it was then, so a saved line stays where it is (RailRoute.keep_old_way()).
var bolOldWay := false


## True when the newer track is the one on top.
func new_is_upper() -> bool:
	return fltNewBed > fltOldBed


## Metres along the line of the upper and lower track at the crossing point.
func upper_at() -> float:
	return fltNewAt if new_is_upper() else fltOldAt


func lower_at() -> float:
	return fltOldAt if new_is_upper() else fltNewAt


## Bed to bed (m), upper minus lower.
func get_clearance() -> float:
	return absf(fltNewBed - fltOldBed)


## Nearest distance along the line (m) from fltS to this crossing on either track.
func distance_from(fltS: float) -> float:
	return minf(absf(fltS - fltNewAt), absf(fltS - fltOldAt))
