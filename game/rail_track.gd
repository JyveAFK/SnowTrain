class_name RailTrack
extends RefCounted
## A length of track the train can run along, sampled by distance along it: the main line
## (RailRoute) or a branch off it (RailBranch: a siding or a passing loop). TrackMesh, Station
## and the Train's path all sample tracks through these.
##
## Drop it in: you don't; RailRoute and RailBranch extend it.

## How far below the bed this track's ballast is drawn (m): a branch's ballast sits a hair
## under the main line's where the two overlap at the points, so they don't flicker.
var fltBallastDrop := 0.0


## World position of the bed (top of the levelled ground) on the centre line at fltS.
func sample_point(_fltS: float) -> Vector3:
	return Vector3.ZERO


## Unit direction of travel (towards larger distances) at fltS, including the grade.
func sample_forward(_fltS: float) -> Vector3:
	return Vector3.FORWARD


## Rise over run at fltS (positive = uphill going forward).
func grade_at(_fltS: float) -> float:
	return 0.0


## False where this track's sleepers would cross another track's rails (branches at the points).
func has_sleeper(_fltS: float) -> bool:
	return true
