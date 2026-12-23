class_name CareerPages
extends Control
## The career's two pages (Career):
## - The score: this journey's points and what earned them, the tickets that finishing it now
##   would earn, and (once it has gone far enough) the button that finishes it.
## - The upgrades: spend tickets, see what the next train is, pick the mountains and set off.
##   Each upgrade says only what kind of bonus it is, never how much.
##
## Drop it in: the main scene's pause menu makes one with nodJourney set (it opens on the
## score); the title screen one without (just the upgrades). Listen for `closed`, `set_off`
## and `title_pressed`.

## Back to where it was opened from (never after the journey was finished).
signal closed
## Start the next journey (the seed and mountains are in GameSettings).
signal set_off
signal title_pressed

## The ride's journey, or null on the title screen.
var nodJourney: Journey

var _pnlCard: PanelContainer
var _btnFinish: Button
var _bolFinished := false
var _bolSure := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	Career.setup()
	if nodJourney != null:
		_show_score()
	else:
		_show_upgrades()


func _new_card(fltWidth: float) -> VBoxContainer:
	if _pnlCard != null:
		remove_child(_pnlCard)
		_pnlCard.queue_free()
	_pnlCard = Ui.card(self, 0.92)
	_pnlCard.custom_minimum_size = Vector2(fltWidth, 0.0)
	return _pnlCard.get_child(0) as VBoxContainer


func _focus(btnFirst: Button) -> void:
	if is_instance_valid(btnFirst) and btnFirst.is_inside_tree():
		btnFirst.grab_focus()


# ------------------------------------------------------------------ the score

func _show_score() -> void:
	var dicCareer := nodJourney.dicCareer
	var vbxCard := _new_card(620.0)
	vbxCard.add_theme_constant_override("separation", 10)
	vbxCard.add_child(Ui.title("Journey %d" % Career.journey_of(dicCareer), 40))
	vbxCard.add_child(_centred(str(Career.stage(Career.journey_of(dicCareer)).name), 20))
	vbxCard.add_child(HSeparator.new())
	vbxCard.add_child(ScoreCard.line("Parcels delivered", str(nodJourney.intDeliveredParcels)))
	if nodJourney.intSeats > 0:
		vbxCard.add_child(ScoreCard.line("Passengers carried", str(nodJourney.intDeliveredPassengers)))
	vbxCard.add_child(ScoreCard.line("Stations reached", str(nodJourney.dicVisits.size())))
	vbxCard.add_child(ScoreCard.line("Distance driven", "%.1f km" % (nodJourney.fltDistanceDriven / 1000.0)))
	vbxCard.add_child(ScoreCard.line("Points", str(floori(nodJourney.fltPoints)), 30))
	vbxCard.add_child(HSeparator.new())
	var intEarns := Career.tickets_for(nodJourney.fltPoints)
	vbxCard.add_child(ScoreCard.line("Finishing now earns", tickets(intEarns), 26))
	vbxCard.add_child(ScoreCard.line("One more ticket at", "%d points" % ceili(Career.points_for_next(nodJourney.fltPoints)), 18))
	var fltLeft := Career.reset_distance(dicCareer) - nodJourney.fltDistanceDriven
	if fltLeft > 0.0:
		vbxCard.add_child(_centred("Drive %.1f km more and you can finish this journey." % maxf(fltLeft / 1000.0, 0.1), 18))
	else:
		vbxCard.add_child(_centred("Finishing takes you to new mountains with a better train.\nStay as long as you like: the points keep coming.", 18))
	var btnFinish := Ui.button("Finish this journey", _on_finish, 56.0)
	btnFinish.disabled = fltLeft > 0.0
	_btnFinish = btnFinish
	vbxCard.add_child(btnFinish)
	var btnBack := Ui.button("Back", func() -> void: closed.emit(), 46.0)
	vbxCard.add_child(btnBack)
	_focus.call_deferred(btnBack)


## Asks once (press again), then the points become tickets.
func _on_finish() -> void:
	if not _bolSure:
		_bolSure = true
		_btnFinish.text = "Leave this line for good? Press again"
		return
	Career.finish(nodJourney)
	_bolFinished = true
	GameSettings.intWorldSeed = randi() % 100000
	GameSettings.save_settings()
	_show_upgrades()


# ------------------------------------------------------------------ the upgrades

func _show_upgrades() -> void:
	var vbxCard := _new_card(1120.0)
	vbxCard.add_theme_constant_override("separation", 10)
	vbxCard.add_child(Ui.title("Upgrades", 40))
	var lblTickets := _centred("You have %s" % tickets(Career.intTickets), 24)
	lblTickets.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	vbxCard.add_child(lblTickets)
	var grdAll := GridContainer.new()
	grdAll.columns = 3
	grdAll.add_theme_constant_override("h_separation", 14)
	grdAll.add_theme_constant_override("v_separation", 14)
	vbxCard.add_child(grdAll)
	for strId: String in Career.DIC_UPGRADES:
		grdAll.add_child(_upgrade(strId))
	vbxCard.add_child(HSeparator.new())
	if _bolFinished:
		vbxCard.add_child(_centred("Journey %d: %s" % [Career.intJourney, Career.stage(Career.intJourney).name], 24))
		vbxCard.add_child(_centred("The season turns to %s" % Seasons.ARR_NAMES[GameSettings.next_season()].to_lower(), 18))
		var optMountains := Ui.options(GameSettings.ARR_MOUNTAIN_NAMES, GameSettings.intMountainType, func(intI: int) -> void:
			GameSettings.intMountainType = intI
			GameSettings.save_settings())
		vbxCard.add_child(Ui.row("New mountains", optMountains))
	else:
		vbxCard.add_child(_centred("Upgrades count from your next new journey.", 18))
	var hbxButtons := HBoxContainer.new()
	hbxButtons.add_theme_constant_override("separation", 12)
	var btnFirst: Button
	if _bolFinished:
		btnFirst = Ui.button("All aboard", func() -> void: set_off.emit(), 56.0)
		hbxButtons.add_child(btnFirst)
		hbxButtons.add_child(Ui.button("Title screen", func() -> void: title_pressed.emit(), 56.0))
	else:
		btnFirst = Ui.button("Back", func() -> void: closed.emit(), 50.0)
		hbxButtons.add_child(btnFirst)
	for nodButton: Node in hbxButtons.get_children():
		(nodButton as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbxCard.add_child(hbxButtons)
	_focus.call_deferred(btnFirst)


## One upgrade: its name, what kind of bonus, a pip for each level, and the button.
func _upgrade(strId: String) -> PanelContainer:
	var dicUpgrade: Dictionary = Career.DIC_UPGRADES[strId]
	var pnlBox := PanelContainer.new()
	var sbxBox := StyleBoxFlat.new()
	sbxBox.bg_color = Color(1.0, 1.0, 1.0, 0.06)
	sbxBox.set_corner_radius_all(10)
	sbxBox.set_content_margin_all(12)
	pnlBox.add_theme_stylebox_override("panel", sbxBox)
	pnlBox.custom_minimum_size = Vector2(345.0, 0.0)
	var vbxBox := VBoxContainer.new()
	vbxBox.add_theme_constant_override("separation", 4)
	pnlBox.add_child(vbxBox)
	var intLevel := int(Career.dicLevels.get(strId, 0))
	vbxBox.add_child(Ui.text(str(dicUpgrade.name), 21))
	var lblWhat := Ui.text(str(dicUpgrade.text), 15)
	lblWhat.modulate = Color(0.8, 0.84, 0.92)
	lblWhat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lblWhat.custom_minimum_size = Vector2(0.0, 44.0)
	lblWhat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbxBox.add_child(lblWhat)
	var hbxPips := HBoxContainer.new()
	hbxPips.add_theme_constant_override("separation", 5)
	for intI: int in int(dicUpgrade.max):
		var pnlPip := Panel.new()
		var sbxPip := StyleBoxFlat.new()
		sbxPip.bg_color = Color(1.0, 0.86, 0.5) if intI < intLevel else Color(1.0, 1.0, 1.0, 0.16)
		sbxPip.set_corner_radius_all(5)
		pnlPip.add_theme_stylebox_override("panel", sbxPip)
		pnlPip.custom_minimum_size = Vector2(10.0, 10.0)
		hbxPips.add_child(pnlPip)
	vbxBox.add_child(hbxPips)
	var strMissing := Career.missing_for(strId)
	var strButton := tickets(Career.price(strId))
	if Career.is_full(strId):
		strButton = "All done"
	elif strMissing != "":
		strButton = strMissing
	var btnBuy := Ui.button(strButton, func() -> void:
		if Career.buy(strId):
			_show_upgrades(), 36.0)
	btnBuy.add_theme_font_size_override("font_size", 17)
	btnBuy.disabled = not Career.can_buy(strId)
	vbxBox.add_child(btnBuy)
	return pnlBox


func _unhandled_input(evtInput: InputEvent) -> void:
	if not (evtInput is InputEventKey) or not (evtInput as InputEventKey).pressed or (evtInput as InputEventKey).echo \
			or (evtInput as InputEventKey).keycode != KEY_ESCAPE:
		return
	get_viewport().set_input_as_handled()
	if not _bolFinished:
		closed.emit()


static func tickets(intCount: int) -> String:
	return "%d ticket%s" % [intCount, "" if intCount == 1 else "s"]


static func _centred(strText: String, intSize: int) -> Label:
	var lblText := Ui.text(strText, intSize)
	lblText.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return lblText
