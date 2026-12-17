class_name TrainDrive
extends RefCounted
## The sums for driving a train along a line: one lever from full brake (-1) through coast
## (0) to full power (1), with the power and brakes easing in and out, momentum, the pull of
## the grade, rolling and air resistance, and a soft speed limit (power fades out near it
## and the brakes come on gently above it). Forgiving: the train never rolls backwards
## on its own and simply holds still when stopped.
##
## Drop it in: the Train node makes one and calls step() every physics frame with the grade
## under the train. tools/route_check.gd uses one on its own.

const FLT_G := 9.81 # m/s²

var fltMass := 150000.0 # kg, the whole train.
var fltMaxForce := 90000.0 # N of pull at low speed.
var fltPower := 900000.0 # W; pull falls off as power / speed.
var fltMaxBrake := 0.9 # m/s² at full brake.
var fltRolling := 0.002 # Rolling resistance as a share of the weight.
var fltAirDrag := 8.0 # N per (m/s)².
var fltSpeedLimit := 22.0 # m/s
var fltPowerRate := 0.6 # Per second that the power follows the lever.
var fltBrakeRate := 1.2 # Per second that the brakes follow the lever.

var fltLever := 0.0 # -1 full brake, 0 coast, 1 full power.
var fltPowerNow := 0.0 # 0 to 1, eased.
var fltBrakeNow := 0.0 # 0 to 1, eased.
var fltSpeed := 0.0 # m/s, never negative.
var intDirection := 1 # 1 = towards larger distances, -1 = backwards.
var fltDistance := 0.0 # m along the line (the front of the train).
var fltMinDistance := 0.0 # Soft stop (buffer stop) here.
var fltMaxDistance := INF # And here.


## Advances the train by fltDelta seconds on a line with this grade (rise over run, going
## towards larger distances).
func step(fltDelta: float, fltGrade: float) -> void:
	fltPowerNow = move_toward(fltPowerNow, maxf(fltLever, 0.0), fltPowerRate * fltDelta)
	fltBrakeNow = move_toward(fltBrakeNow, maxf(-fltLever, 0.0), fltBrakeRate * fltDelta)
	var fltPull := fltPowerNow * minf(fltMaxForce, fltPower / maxf(fltSpeed, 0.5))
	fltPull *= clampf((fltSpeedLimit - fltSpeed) / 1.5, 0.0, 1.0)
	var fltResist := 0.0
	if fltSpeed > 0.0:
		fltResist = fltMass * FLT_G * fltRolling + fltAirDrag * fltSpeed * fltSpeed
	var fltUphill := fltMass * FLT_G * fltGrade * float(intDirection)
	var fltAccel := (fltPull - fltResist - fltUphill) / fltMass
	var fltBrake := fltBrakeNow * fltMaxBrake
	if fltSpeed > fltSpeedLimit:
		fltBrake += clampf((fltSpeed - fltSpeedLimit) * 0.5, 0.0, 0.6)
	fltSpeed += fltAccel * fltDelta
	fltSpeed = maxf(fltSpeed - fltBrake * fltDelta, 0.0)
	fltDistance += fltSpeed * float(intDirection) * fltDelta
	if fltDistance < fltMinDistance or fltDistance > fltMaxDistance:
		fltDistance = clampf(fltDistance, fltMinDistance, fltMaxDistance)
		fltSpeed = 0.0


## Changes direction; only when stopped. Returns true if it changed.
func reverse() -> bool:
	if fltSpeed > 0.05:
		return false
	fltSpeed = 0.0
	intDirection = -intDirection
	return true
