class_name CabPopup
extends Control
## A cab control that is only there when it's needed: it slides in from the right edge of
## the screen when is_needed() turns true and slides away again after. The points lever
## (PointsControl) is the first; refuelling, water and the like can follow the same way.
##
## Make one: extend this, override is_needed() (and draw or add children as you like), set
## vc2BaseSize, and put it under a CabPopupRack, which stacks the ones showing up the right
## edge from above the reverser and sizes them with the screen.

## Size in pixels on a 900-pixel-high screen (scaled with the screen by the rack).
@export var vc2BaseSize: Vector2 = Vector2(280.0, 250.0)
## Seconds to slide in or out.
@export var fltSlideTime: float = 0.4

## 0 out of sight, 1 all the way in (the rack eases the slide).
var fltShown := 0.0


## Override: true while the control should be on screen.
func is_needed() -> bool:
	return false


## Called each frame by the rack before it places the control; slides fltShown along.
func step_shown(fltDelta: float) -> void:
	fltShown = move_toward(fltShown, 1.0 if is_needed() else 0.0, fltDelta / maxf(fltSlideTime, 0.01))
	visible = fltShown > 0.0
