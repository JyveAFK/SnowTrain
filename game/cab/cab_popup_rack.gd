class_name CabPopupRack
extends Control
## Lines up the CabPopup controls that are needed down the right edge of the screen, each
## sliding in from off-screen and the ones below moving up or down to make room.
##
## Drop it in: a full-screen Control under the HUD's CanvasLayer with this script; put the
## CabPopup controls under it. It ignores the mouse itself; the popups take their clicks.

## Where the first popup's top goes, as a share of the screen height.
@export_range(0.0, 1.0) var fltTop: float = 0.16
## Gap from the screen edge and between popups (pixels on a 900-pixel-high screen).
@export var fltMargin: float = 18.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(fltDelta: float) -> void:
	var fltScale := size.y / 900.0
	var fltY := size.y * fltTop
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
		objPopup.position = Vector2(size.x - (vc2Size.x + fltMargin * fltScale) * fltEase, fltY)
		fltY += (vc2Size.y + fltMargin * fltScale) * fltEase
