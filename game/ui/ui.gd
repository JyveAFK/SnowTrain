class_name Ui
extends RefCounted
## Shared look for the menus: rounded wintry-blue cards with a warm red top edge, big titles,
## plain labels, label-and-control rows. Follows SolarPunk Glider's Ui, in SnowTrain's colours.
##
## Drop it in: nothing to add; the menus call these static helpers.

const COL_CARD := Color(0.09, 0.15, 0.24)
const COL_EDGE := Color(0.82, 0.28, 0.2)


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
