class_name StationPanel
extends CanvasLayer
## The card at the bottom of the station view (ArrivalScene): the station's name and a line about
## who is getting off and on.
##
## In a career it also says how far there is to go until the journey can be completed ("Only 3.2 km
## until end of journey"), and has the buttons: Continue this journey, and once the train has gone
## far enough Complete journey, which asks first, because the points become tickets there and then.
## A free ride has neither: the card just says how to skip the scene.
##
## Drop it in: nothing to add; the ArrivalScene makes one. Call open(), then listen for the signals.

## Carry on driving.
signal continue_pressed
## Complete journey was pressed, and the card is about to ask (the scene gets everyone aboard first,
## so the points are all counted).
signal asking
## Yes, complete the journey.
signal complete_pressed

const STR_SKIP := "Space, Enter or a click: skip   C: another view"
const STR_VIEW := "C: another view"

var _nodJourney: Journey
var _bolAsking := false
var _lblName: Label
var _lblCaption: Label
var _lblJourney: Label
var _lblMate: Label
var _hbxButtons: HBoxContainer
var _btnContinue: Button
var _btnComplete: Button
var _btnYes: Button
var _btnNo: Button


func _init() -> void:
	name = "StationPanel"
	layer = 5
	visible = false
	var ctlRoot := Control.new()
	ctlRoot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ctlRoot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctlRoot.theme = Ui.theme()
	add_child(ctlRoot)
	var pnlCard := PanelContainer.new()
	var sbxCard := Ui.card_style(0.66)
	sbxCard.set_content_margin_all(12)
	sbxCard.content_margin_left = 28
	sbxCard.content_margin_right = 28
	pnlCard.add_theme_stylebox_override("panel", sbxCard)
	pnlCard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pnlCard.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pnlCard.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pnlCard.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pnlCard.offset_bottom = -24.0
	ctlRoot.add_child(pnlCard)
	var vbxIn := VBoxContainer.new()
	pnlCard.add_child(vbxIn)
	_lblName = _line(vbxIn, 26)
	_lblCaption = _line(vbxIn, 18)
	_lblJourney = _line(vbxIn, 18)
	_lblJourney.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	_hbxButtons = HBoxContainer.new()
	_hbxButtons.add_theme_constant_override("separation", 12)
	_hbxButtons.alignment = BoxContainer.ALIGNMENT_CENTER
	vbxIn.add_child(_hbxButtons)
	_btnContinue = _button("Continue this journey", func() -> void: continue_pressed.emit())
	_btnComplete = _button("Complete journey", _ask)
	_btnYes = _button("Yes, complete it", func() -> void: complete_pressed.emit())
	_btnNo = _button("Not yet", stop_asking)
	_lblMate = _line(vbxIn, 15)


## Shows the card for a station. nodJourney tells the distance and points; a free ride gets no buttons.
func open(nodJourney: Journey, strStation: String) -> void:
	_nodJourney = nodJourney
	_bolAsking = false
	_lblName.text = strStation
	_lblCaption.text = "" if has_buttons() else STR_SKIP
	say_mate("")
	_show_state()
	visible = true


## True when the card waits for Continue this journey (a career's journey).
func has_buttons() -> bool:
	return _nodJourney != null and not _nodJourney.dicCareer.is_empty()


## True while it asks whether to complete the journey.
func is_asking() -> bool:
	return _bolAsking


## The line about what is happening on the platform.
func say(strLine: String) -> void:
	_lblCaption.text = strLine if has_buttons() else strLine + "\n" + STR_SKIP
	_show_state() # (The points may have grown.)


## The small line under the buttons: what the driver's mate is up to ("" for nothing), and the key
## for the views.
func say_mate(strLine: String) -> void:
	_lblMate.text = STR_VIEW if strLine == "" else "%s   %s" % [strLine, STR_VIEW]
	_lblMate.visible = has_buttons()


## Lets the keyboard press Continue this journey (Space or Enter).
func take_focus() -> void:
	if visible and has_buttons() and not _bolAsking:
		_btnContinue.grab_focus()


func _ask() -> void:
	asking.emit()
	_bolAsking = true
	_show_state()
	_btnNo.grab_focus()


func stop_asking() -> void:
	_bolAsking = false
	_show_state()
	take_focus()


func _show_state() -> void:
	_hbxButtons.visible = has_buttons()
	_lblJourney.visible = has_buttons()
	if not has_buttons():
		return
	var bolCan := _nodJourney.can_complete()
	_btnContinue.visible = not _bolAsking
	_btnComplete.visible = bolCan and not _bolAsking
	_btnYes.visible = _bolAsking
	_btnNo.visible = _bolAsking
	_lblCaption.visible = not _bolAsking and _lblCaption.text != ""
	if not bolCan:
		_lblJourney.text = _nodJourney.describe_distance_left()
		return
	var intPoints := floori(_nodJourney.fltPoints)
	var strTickets := CareerPages.tickets(Career.tickets_for(_nodJourney.fltPoints))
	if _bolAsking:
		_lblJourney.text = "Complete this journey? Your %d points become %s for upgrades.\nThen it's on to new mountains: there is no coming back to this line." % [intPoints, strTickets]
	else:
		_lblJourney.text = "Complete the journey here and your %d points become %s to spend on upgrades" % [intPoints, strTickets]


func _line(nodParent: Control, intSize: int) -> Label:
	var lblLine := Ui.text("", intSize)
	lblLine.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nodParent.add_child(lblLine)
	return lblLine


func _button(strText: String, cbPressed: Callable) -> Button:
	var btnNew := Ui.button(strText, cbPressed, 46.0)
	btnNew.custom_minimum_size.x = 270.0
	_hbxButtons.add_child(btnNew)
	return btnNew
