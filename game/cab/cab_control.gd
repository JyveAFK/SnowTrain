class_name CabControl
extends Control
## Shared bits for the cab levers on the HUD: a rounded card behind, a CabModelView with the
## lever model, and outlined text drawn round it. ThrottleControl and ReverserControl sit in
## the bottom corners; PointsControl (a CabPopup) does the same itself.
##
## The round dials are drawn over the lower part of the two cards (TrainDials), the lever
## standing out above them.
##
## Drop it in: you don't use this directly; see ThrottleControl and ReverserControl.

## Size in pixels on a 900-pixel-high screen (scaled with the screen).
@export var vc2BaseSize: Vector2 = Vector2(250.0, 225.0)
## Gap from the screen edges (pixels on a 900-pixel-high screen).
@export var fltEdge: float = 18.0

var objView: CabModelView


## Makes the model view for strModelId, from fltTop to fltBottom (shares of the card's height).
func make_view(nodParent: Control, strModelId: String, fltTop: float, fltBottom: float) -> CabModelView:
	var objNew := CabModelView.new()
	objNew.setup(strModelId)
	nodParent.add_child(objNew)
	objNew.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	objNew.anchor_top = fltTop
	objNew.anchor_bottom = fltBottom
	objNew.offset_top = 0.0
	objNew.offset_bottom = 0.0
	return objNew


## The card behind the lever.
static func draw_card(ctlOn: Control, fltAlpha: float = 0.55) -> void:
	var sbxCard := Ui.card_style(fltAlpha)
	sbxCard.border_width_top = 3
	sbxCard.set_corner_radius_all(14)
	ctlOn.draw_style_box(sbxCard, Rect2(Vector2.ZERO, ctlOn.size))


## Outlined text centred on vc2At.
static func draw_label(ctlOn: Control, vc2At: Vector2, strText: String, intSize: int, colText: Color = Color(0.93, 0.94, 0.97)) -> void:
	var fntText := ThemeDB.fallback_font
	var fltW := fntText.get_string_size(strText, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize).x
	var vc2Pos := vc2At + Vector2(-fltW * 0.5, intSize * 0.35)
	ctlOn.draw_string_outline(fntText, vc2Pos, strText, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize, maxi(floori(intSize / 5.0), 2), Color(0.0, 0.0, 0.0, 0.7))
	ctlOn.draw_string(fntText, vc2Pos, strText, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize, colText)


## Pixels per base pixel for this screen.
func get_ui_scale() -> float:
	var ctlParent := get_parent() as Control
	var fltHeight := ctlParent.size.y if ctlParent != null else get_viewport_rect().size.y
	return maxf(fltHeight / 900.0, 0.3)
