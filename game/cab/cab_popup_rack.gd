class_name CabPopupRack
extends Control
## Stacks the CabPopup controls that are needed up the right edge of the screen, from just
## above the reverser, each sliding in from off-screen and the ones above moving up or down
## to make room.
##
## Drop it in: a full-screen Control under the HUD's CanvasLayer with this script; put the
## CabPopup controls under it and point `ctlBelow` at the control they sit on top of (the
## reverser). It ignores the mouse itself; the popups take their clicks.

## The first popup sits just above this (it keeps that place while the lower HUD is hidden).
## None: at the bottom of the screen.
@export var ctlBelow: Control
## Gap from the screen edge (pixels on a 900-pixel-high screen).
@export var fltMargin: float = 18.0
## Gap between popups, and to the control below (pixels on a 900-pixel-high screen).
@export var fltGap: float = 6.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(fltDelta: float) -> void:
	var fltScale := size.y / 900.0
	var fltY := ctlBelow.position.y - fltGap * fltScale if ctlBelow != null else size.y - fltMargin * fltScale
	for nodChild: Node in get_children():
		var objPopup := nodChild as CabPopup
		if objPopup == null:
			continue
		objPopup.step_shown(fltDelta)
		if not objPopup.visible:
			continue
		var fltEase := ease(objPopup.fltShown, -2.0) # In and out smoothly.
		var vc2Size := objPopup.vc2BaseSize * fltScale
		objPopup.size = vc2Size
		objPopup.position = Vector2(size.x - (vc2Size.x + fltMargin * fltScale) * fltEase, fltY - vc2Size.y)
		fltY -= (vc2Size.y + fltGap * fltScale) * fltEase
