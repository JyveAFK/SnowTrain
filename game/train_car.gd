class_name TrainCar
extends Node3D
## One vehicle of a train (the loco or a carriage). Its origin is the middle of the car at
## rail-top height and it faces -Z (Godot's forward). The Train places it each frame from its
## two bogie points on the line, so it turns and tilts with the track.
##
## Drop it in: make a scene with a Node3D root carrying this script, build the body from
## meshes under it (front towards -Z, wheels sitting on y = 0), set the length and bogie
## spacing, and add wheel nodes to the group "wheels" (their x rotation is spun as the car
## rolls; a wheel with a "radius" metadata value uses that instead of fltWheelRadius). Put instances of it under the Train node, the loco first.

## Metres from coupling to coupling.
@export var fltLength: float = 14.0
## Metres between the two pivot points that sit on the rails.
@export var fltBogieSpacing: float = 9.0
## Wheel radius (m), to spin the wheels at the right rate.
@export var fltWheelRadius: float = 0.45

var _arrWheels: Array[Node3D] = []


func _ready() -> void:
	for nodChild: Node in find_children("*", "Node3D", true, false):
		if nodChild.is_in_group("wheels"):
			_arrWheels.append(nodChild as Node3D)


## Turns the wheels for fltMetres of travel (negative = backwards).
func roll(fltMetres: float) -> void:
	if fltMetres == 0.0:
		return
	for nodWheel: Node3D in _arrWheels:
		var fltRadius := float(nodWheel.get_meta("radius", fltWheelRadius))
		nodWheel.rotation.x = wrapf(nodWheel.rotation.x - fltMetres / fltRadius, -PI, PI)
