class_name CareerPages
extends Control
## The career's two pages (Career):
## - The score: this journey's points and what earned them, and the tickets they would make.
## - The upgrades, once a journey was completed at a station: spend tickets, see what the next
##   train is, pick the mountains and set off. New journey is the only way on.
##   Each upgrade says only what kind of bonus it is, never how much.
##
## Drop it in: with nodJourney set it is the score (the main scene's pause menu; listen for
## `closed`), without it the upgrades (the main scene after ArrivalScene.journey_completed, and
## the title screen when the game was closed there, Career.bolChoosing; listen for `set_off`).

## Back to where it was opened from (the score, and the upgrades with bolCanLeave).
signal closed
## Start the next journey (the seed and mountains are in GameSettings).
signal set_off

## The upgrades: there is a way back to the title screen (`closed`), to choose later.
var bolCanLeave := false
## The ride's journey for the score, or null for the upgrades.
var nodJourney: Journey

var _pnlCard: PanelContainer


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
	vbxCard.add_child(ScoreCard.line("Completing now earns", tickets(intEarns), 26))
	vbxCard.add_child(ScoreCard.line("One more ticket at", "%d points" % ceili(Career.points_for_next(nodJourney.fltPoints)), 18))
	vbxCard.add_child(_centred("Journeys are completed at a station, once they have gone far enough.\nThe points become tickets for upgrades there.", 18))
	var btnBack := Ui.button("Back", func() -> void: closed.emit(), 46.0)
	vbxCard.add_child(btnBack)
	_focus.call_deferred(btnBack)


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
	vbxCard.add_child(_centred("Journey %d: %s" % [Career.intJourney, Career.stage(Career.intJourney).name], 24))
	vbxCard.add_child(_centred("The season turns to %s. Tickets you don't spend are kept." % Seasons.ARR_NAMES[GameSettings.next_season()].to_lower(), 18))
	var optMountains := Ui.options(GameSettings.ARR_MOUNTAIN_NAMES, GameSettings.intMountainType, func(intI: int) -> void:
		GameSettings.intMountainType = intI
		GameSettings.save_settings())
	vbxCard.add_child(Ui.row("New mountains", optMountains))
	var btnGo := Ui.button("New journey", func() -> void:
		Career.set_off()
		set_off.emit(), 56.0)
	vbxCard.add_child(btnGo)
	if bolCanLeave:
		vbxCard.add_child(Ui.button("Title screen", func() -> void: closed.emit(), 42.0))
	_focus.call_deferred(btnGo)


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
	if nodJourney != null or bolCanLeave:
		closed.emit()


static func tickets(intCount: int) -> String:
	return "%d ticket%s" % [intCount, "" if intCount == 1 else "s"]


static func _centred(strText: String, intSize: int) -> Label:
	var lblText := Ui.text(strText, intSize)
	lblText.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return lblText
