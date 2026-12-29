class_name Ui
extends RefCounted
## Shared look for the menus: rounded wintry-blue cards with a warm red top edge, big titles,
## plain labels, label-and-control rows. Follows SolarPunk Glider's Ui, in SnowTrain's colours.
##
## Drop it in: nothing to add; the menus call these static helpers.

const COL_CARD := Color(0.09, 0.15, 0.24)
const COL_EDGE := Color(0.82, 0.28, 0.2)
## The main button (white letters read well on it), and quieter words.
const COL_MAIN := Color(0.7, 0.21, 0.16)
const COL_FAINT := Color(0.79, 0.84, 0.91)


static func theme() -> Theme:
	var thmNew := Theme.new()
	thmNew.default_font_size = 22
	return thmNew


## A card (PanelContainer with a VBoxContainer inside, get_child(0)), centred on its parent.
static func card(nodParent: Control, fltAlpha: float = 0.78) -> PanelContainer:
	var pnlCard := PanelContainer.new()
	pnlCard.add_theme_stylebox_override("panel", card_style(fltAlpha))
	pnlCard.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pnlCard.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pnlCard.grow_vertical = Control.GROW_DIRECTION_BOTH
	var vbxInside := VBoxContainer.new()
	vbxInside.add_theme_constant_override("separation", 14)
	pnlCard.add_child(vbxInside)
	if nodParent != null:
		nodParent.add_child(pnlCard)
	return pnlCard


static func card_style(fltAlpha: float) -> StyleBoxFlat:
	var sbxCard := StyleBoxFlat.new()
	sbxCard.bg_color = Color(COL_CARD, fltAlpha)
	sbxCard.border_color = Color(COL_EDGE, maxf(fltAlpha, 0.9))
	sbxCard.border_width_top = 4
	sbxCard.set_corner_radius_all(18)
	sbxCard.set_content_margin_all(28)
	return sbxCard


static func title(strText: String, intSize: int = 44) -> Label:
	var lblTitle := Label.new()
	lblTitle.text = strText
	lblTitle.add_theme_font_size_override("font_size", intSize)
	lblTitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lblTitle.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.35))
	return lblTitle


static func text(strText: String, intSize: int = 22) -> Label:
	var lblText := Label.new()
	lblText.text = strText
	lblText.add_theme_font_size_override("font_size", intSize)
	return lblText


static func button(strText: String, cbPressed: Callable, fltHeight: float = 0.0) -> Button:
	var btnNew := Button.new()
	btnNew.text = strText
	if fltHeight > 0.0:
		btnNew.custom_minimum_size = Vector2(0.0, fltHeight)
	btnNew.pressed.connect(cbPressed)
	return btnNew


## The one button a card is for: red, big, with a white ring when it has the focus.
static func main_button(strText: String, cbPressed: Callable, fltHeight: float = 62.0) -> Button:
	var btnNew := button(strText, cbPressed, fltHeight)
	btnNew.add_theme_font_size_override("font_size", 28)
	for strState: String in ["normal", "hover", "pressed", "hover_pressed"]:
		btnNew.add_theme_stylebox_override(strState, _box(COL_MAIN if strState == "normal" else COL_MAIN.lightened(0.12)))
	btnNew.add_theme_stylebox_override("focus", _ring())
	return btnNew


## One of a few to pick from, all in sight: the picked one is light with dark letters. Buttons
## with the same group let go of each other.
static func pick_button(strText: String, grpAll: ButtonGroup, cbPressed: Callable, fltHeight: float = 44.0) -> Button:
	var btnNew := button(strText, cbPressed, fltHeight)
	btnNew.toggle_mode = true
	btnNew.button_group = grpAll
	btnNew.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btnNew.custom_minimum_size.x = 60.0
	btnNew.clip_text = true
	for strState: String in ["pressed", "hover_pressed"]:
		btnNew.add_theme_stylebox_override(strState, _box(Color(0.9, 0.93, 0.97)))
	for strState: String in ["font_pressed_color", "font_hover_pressed_color"]:
		btnNew.add_theme_color_override(strState, COL_CARD)
	return btnNew


## A darker block inside a card, with this in it.
static func block(ctlInside: Control, fltMargin: float = 18.0) -> PanelContainer:
	var pnlBlock := PanelContainer.new()
	var sbxBlock := _box(Color(0.03, 0.06, 0.1, 0.45))
	sbxBlock.set_corner_radius_all(12)
	sbxBlock.set_content_margin_all(fltMargin)
	pnlBlock.add_theme_stylebox_override("panel", sbxBlock)
	pnlBlock.add_child(ctlInside)
	return pnlBlock


## Small, quieter words, over several lines if fltWidth (which they then always take) is not enough.
static func faint(strText: String, fltWidth: float, intSize: int = 17) -> Label:
	var lblText := text(strText, intSize)
	lblText.add_theme_color_override("font_color", COL_FAINT)
	lblText.custom_minimum_size.x = fltWidth # (Without it a wrapping label first asks for a line a letter.)
	lblText.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lblText


## Fits a card on the left to what is on it now (it only grows by itself).
static func fit_left(pnlCard: PanelContainer) -> void:
	pnlCard.reset_size()
	pnlCard.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_KEEP_SIZE, 48)


static func _box(colFill: Color) -> StyleBoxFlat:
	var sbxNew := StyleBoxFlat.new()
	sbxNew.bg_color = colFill
	sbxNew.set_corner_radius_all(5)
	sbxNew.set_content_margin_all(8)
	return sbxNew


static func _ring() -> StyleBoxFlat:
	var sbxRing := StyleBoxFlat.new()
	sbxRing.draw_center = false
	sbxRing.border_color = Color.WHITE
	sbxRing.set_border_width_all(3)
	sbxRing.set_corner_radius_all(5)
	return sbxRing


## A row: a fixed-width label, then the control filling the rest.
static func row(strLabel: String, ctlControl: Control, fltLabelWidth: float = 190.0) -> HBoxContainer:
	var hbxRow := HBoxContainer.new()
	hbxRow.add_theme_constant_override("separation", 12)
	var lblName := text(strLabel)
	lblName.custom_minimum_size = Vector2(fltLabelWidth, 0.0)
	hbxRow.add_child(lblName)
	ctlControl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbxRow.add_child(ctlControl)
	return hbxRow


## A drop-down list of names; cbSelected(int) is called with the picked index.
static func options(arrNames: Array[String], intSelected: int, cbSelected: Callable) -> OptionButton:
	var optNew := OptionButton.new()
	for strName: String in arrNames:
		optNew.add_item(strName)
	optNew.selected = intSelected
	optNew.item_selected.connect(cbSelected)
	return optNew
