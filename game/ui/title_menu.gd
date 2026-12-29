class_name TitleMenu
extends Control
## The title screen's card, and the pause menu's.
##
## Title: the saved journey at the top with one big Continue, and under it a line saying what is
## still being built (`cbStage`); the other saved journey, if there is one (a career and a free ride
## are kept side by side); New journey, which has a card of its own (NewJourneyMenu); the time of
## day; Options, About and Quit. With nothing saved the big button is All aboard, for the choices as
## they are, and New journey is where to change them. After a completed journey it is Choose upgrades.
## The keys and the version (Project Settings > Application > Config > Version) are in the corner.
## The time of day has a "Real time" tick box beside it: time then passes during the ride, an hour
## of the day in an hour.
##
## In the ride (Esc, `bolInRide`): Keep driving (or Esc) carries on, Back to the last station
## (`strBackTo`) sends `back_pressed`, Score and tickets in a career; the time of day and the options
## are used at once. New journeys are picked on the title screen only.
##
## Drop it in: the main scene makes one under a CanvasLayer, over the title and as the pause menu,
## the title scene another; both listen for the signals they need.

## All aboard: a new journey with the choices in GameSettings.
signal drive_pressed
## Continue the saved journey.
signal continue_pressed
## Continue the other saved journey (or, of a career between journeys, its upgrades).
signal other_pressed
## The New journey card.
signal new_pressed
## The upgrades of the journey completed last.
signal upgrades_pressed
## In the ride: carry on driving.
signal resume_pressed
## In the ride: back to the title screen.
signal title_pressed
## In the ride: back to the last station the train called at.
signal back_pressed
## The options card was opened (true) or closed (false).
signal options_shown(bolShown: bool)
## The time of day or the real-time tick box changed.
signal time_changed
## In a career ride: the score page.
signal score_pressed
## Something on the options card changed (already saved).
signal options_changed

const FLT_WIDE := 600.0
const FLT_LABEL := 130.0
const STR_KEYS := "W / S power up / down (past coast = brake) · Space brake · X coast\nF change direction when stopped · A / D points · M route map\nC cameras (chase, front, rear, fly) · Tab show / hide the HUD · Esc pause"

## Shown as the pause menu in the ride (set before adding it).
var bolInRide := false
## In the ride: what the journey is on, for the line at the top.
var enmRideShape := RailLine.Shape.ENDLESS
## In the ride: the name of the last station called at (the Back to button).
var strBackTo := "the last station"
## In the ride: it is part of a career (the score button shows).
var bolCareerRide := false
## Over the loading ride: returns what is still being built ("" once it can set off), asked now
## and then.
var cbStage := Callable()

var _pnlMenu: PanelContainer
var _objOptions: OptionsMenu
var _objAbout: AboutMenu ## Null in the ride.
var _btnMain: Button ## Continue, All aboard or Choose upgrades; Keep driving in the ride.
var _btnOther: Button
var _btnNew: Button
var _btnAbout: Button
var _btnOptions: Button
var _optTime: OptionButton
var _chkRealTime: CheckBox
var _lblPlace: Label
var _lblAbout: Label
var _lblStage: Label
var _lblCorner: Label
var _dicSave := {}
var _fltAsk := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_pnlMenu = Ui.card(self, 0.8)
	var vbxMenu := _pnlMenu.get_child(0) as VBoxContainer
	vbxMenu.add_child(Ui.title("Paused" if bolInRide else "SnowTrain", 54))
	if bolInRide:
		_add_ride_buttons(vbxMenu)
	else:
		_add_journey(vbxMenu)
	vbxMenu.add_child(_time_row())
	vbxMenu.add_child(_bottom_row())
	if bolInRide:
		vbxMenu.add_child(Ui.text(STR_KEYS, 15))
	else:
		_add_corner()
	_pnlMenu.custom_minimum_size = Vector2(FLT_WIDE, 0.0)

	_objOptions = OptionsMenu.new()
	_objOptions.visible = false
	add_child(_objOptions)
	_objOptions.changed.connect(func() -> void: options_changed.emit())
	_objOptions.closed.connect(func() -> void:
		_objOptions.visible = false
		_show_own(true)
		options_shown.emit(false)
		_btnOptions.grab_focus())
	if not bolInRide:
		_objAbout = AboutMenu.new()
		_objAbout.visible = false
		add_child(_objAbout)
		_objAbout.closed.connect(func() -> void:
			_objAbout.visible = false
			_show_own(true)
			_btnAbout.grab_focus())
	refresh()
	# On the left, leaving the right for the view of the train.
	Ui.fit_left.call_deferred(_pnlMenu)
	_btnMain.grab_focus.call_deferred()


func _process(fltDelta: float) -> void:
	if bolInRide or not visible or not cbStage.is_valid():
		return
	_fltAsk -= fltDelta
	if _fltAsk <= 0.0:
		_fltAsk = 0.2
		_show_stage()


# ------------------------------------------------------------------ the parts

func _add_ride_buttons(vbxMenu: VBoxContainer) -> void:
	var lblWhere := Ui.faint("%s · %s" % [place_line(GameSettings.intWorldSeed, GameSettings.intMountainType, GameSettings.enmSeason), RailLine.ARR_SHAPE_NAMES[enmRideShape]], FLT_WIDE - 56.0)
	lblWhere.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbxMenu.add_child(lblWhere)
	_btnMain = Ui.main_button("Keep driving", func() -> void: resume_pressed.emit())
	vbxMenu.add_child(_btnMain)
	var btnBack := Ui.button("Back to %s" % strBackTo, func() -> void: back_pressed.emit(), 46.0)
	btnBack.tooltip_text = "The train goes back to the last station it called at, with what it had aboard there."
	vbxMenu.add_child(btnBack)
	if bolCareerRide:
		vbxMenu.add_child(Ui.button("Score and tickets", func() -> void: score_pressed.emit(), 46.0))


## The journey and its big button, the other one, and New journey.
func _add_journey(vbxMenu: VBoxContainer) -> void:
	var vbxJourney := VBoxContainer.new()
	vbxJourney.add_theme_constant_override("separation", 10)
	_lblPlace = Ui.text("", 28)
	_lblPlace.clip_text = true
	vbxJourney.add_child(_lblPlace)
	_lblAbout = Ui.faint("", FLT_WIDE - 92.0)
	vbxJourney.add_child(_lblAbout)
	_btnMain = Ui.main_button("Continue", _on_main)
	vbxJourney.add_child(_btnMain)
	_lblStage = Ui.faint("", FLT_WIDE - 92.0)
	_lblStage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbxJourney.add_child(_lblStage)
	vbxMenu.add_child(Ui.block(vbxJourney))
	_btnOther = Ui.button("", func() -> void: other_pressed.emit(), 46.0)
	_btnOther.clip_text = true
	vbxMenu.add_child(_btnOther)
	_btnNew = Ui.button("New journey…", func() -> void: new_pressed.emit(), 52.0)
	vbxMenu.add_child(_btnNew)


func _time_row() -> Control:
	var hbxTime := HBoxContainer.new()
	hbxTime.add_theme_constant_override("separation", 10)
	var arrTimes: Array[String] = []
	for strTime: String in GameSettings.ARR_TIME_NAMES:
		arrTimes.append(strTime.get_slice(":", 0))
	arrTimes[GameSettings.INT_TIME_CLOCK] = "Now, by the clock"
	_optTime = Ui.options(arrTimes, GameSettings.intTimeOfDay, func(intI: int) -> void:
		GameSettings.intTimeOfDay = intI
		GameSettings.save_settings()
		time_changed.emit())
	_optTime.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_optTime.fit_to_longest_item = false
	_optTime.clip_text = true
	hbxTime.add_child(_optTime)
	_chkRealTime = CheckBox.new()
	_chkRealTime.text = "Real time"
	_chkRealTime.tooltip_text = "Time passes during the ride: an hour of the day takes an hour."
	_chkRealTime.button_pressed = GameSettings.bolRealTime
	_chkRealTime.toggled.connect(func(bolOn: bool) -> void:
		GameSettings.bolRealTime = bolOn
		GameSettings.save_settings()
		time_changed.emit())
	hbxTime.add_child(_chkRealTime)
	return Ui.row("Time of day", hbxTime, FLT_LABEL)


func _bottom_row() -> Control:
	var hbxButtons := HBoxContainer.new()
	hbxButtons.add_theme_constant_override("separation", 12)
	_btnOptions = Ui.button("Options", _show_options, 46.0)
	hbxButtons.add_child(_btnOptions)
	if bolInRide:
		hbxButtons.add_child(Ui.button("Title screen", func() -> void: title_pressed.emit(), 46.0))
	else:
		_btnAbout = Ui.button("About", _show_about, 46.0)
		hbxButtons.add_child(_btnAbout)
	if not OS.has_feature("web"):
		hbxButtons.add_child(Ui.button("Quit", func() -> void: get_tree().quit(), 46.0))
	for nodButton: Node in hbxButtons.get_children():
		(nodButton as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return hbxButtons


## Bottom right, over the view: the keys and the version.
func _add_corner() -> void:
	var strVersion := str(ProjectSettings.get_setting("application/config/version", ""))
	_lblCorner = Ui.text(STR_KEYS + ("\nVersion %s" % strVersion if strVersion != "" else ""), 15)
	_lblCorner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lblCorner.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.1, 0.85))
	_lblCorner.add_theme_constant_override("outline_size", 6)
	_lblCorner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lblCorner)
	_lblCorner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_lblCorner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_lblCorner.grow_vertical = Control.GROW_DIRECTION_BEGIN


# ------------------------------------------------------------------ what it says

## Shows the saved journeys and the choices in GameSettings as they are now.
func refresh() -> void:
	_optTime.selected = GameSettings.intTimeOfDay
	_chkRealTime.set_pressed_no_signal(GameSettings.bolRealTime)
	if bolInRide:
		return
	_dicSave = SaveGame.read() if SaveGame.bolEnabled else {}
	if not _dicSave.is_empty():
		_lblPlace.text = RailStation.make_name(int(_dicSave.seed), int(_dicSave.station))
		_lblAbout.text = describe(_dicSave)
		_btnMain.text = "Continue"
	elif TitleStart.is_choosing():
		_lblPlace.text = "Journey %d is next" % Career.intJourney
		_lblAbout.text = "You have %s to spend first" % CareerPages.tickets(Career.intTickets)
		_btnMain.text = "Choose upgrades"
	else:
		_lblPlace.text = RailStation.make_name(GameSettings.intWorldSeed, 0)
		_lblAbout.text = "%s\n%s" % ["Free ride: the whole train, no points" if GameSettings.bolFreeRide or not Career.bolEnabled else "Career, " + _first_lower(career_line(Career.intJourney)),
			place_line(GameSettings.intWorldSeed, GameSettings.intMountainType, GameSettings.next_season())]
		_btnMain.text = "All aboard"
	var bolOtherFree := not GameSettings.bolFreeRide
	var dicOther := SaveGame.read(bolOtherFree) if SaveGame.bolEnabled and Career.bolEnabled else {}
	_btnOther.visible = not dicOther.is_empty() or (not bolOtherFree and Career.bolEnabled and Career.bolChoosing)
	if not dicOther.is_empty():
		_btnOther.text = "Continue the %s at %s" % ["free ride" if bolOtherFree else "career", RailStation.make_name(int(dicOther.seed), int(dicOther.station))]
	elif _btnOther.visible:
		_btnOther.text = "Career: choose upgrades"
	_show_stage()
	Ui.fit_left.call_deferred(_pnlMenu)


func _show_stage() -> void:
	_lblStage.visible = cbStage.is_valid()
	if _lblStage.visible:
		var strStage := str(cbStage.call())
		_lblStage.text = "Ready: sets off straight away" if strStage == "" else strStage


## Two lines about a saved journey: what and where, then who is aboard and how far there is to go.
static func describe(dicJourney: Dictionary) -> String:
	var dicCareer: Dictionary = dicJourney.get("career", {})
	var intPeople := (dicJourney.get("passengers", []) as Array).size()
	var intParcels := (dicJourney.get("parcels", []) as Array).size()
	var arrAboard: Array[String] = []
	if intPeople > 0:
		arrAboard.append("%d passenger%s" % [intPeople, "" if intPeople == 1 else "s"])
	if intParcels > 0:
		arrAboard.append("%d parcel%s" % [intParcels, "" if intParcels == 1 else "s"])
	var strAboard := "Nothing aboard" if arrAboard.is_empty() else " and ".join(arrAboard) + " aboard"
	if not dicCareer.is_empty():
		var fltLeft := Career.reset_distance(dicCareer) - float(dicJourney.get("distance", 0.0))
		strAboard += " · %.0f km to go" % ceilf(fltLeft / 1000.0) if fltLeft > 0.0 else " · can be completed"
	return "%s · %s\n%s" % ["Free ride" if dicCareer.is_empty() else "Career, journey %d" % Career.journey_of(dicCareer),
		place_line(int(dicJourney.seed), int(dicJourney.get("mountains", 1)), GameSettings.season_of(dicJourney)), strAboard]


## "Alpine, place 3 · winter".
static func place_line(intSeed: int, intMountains: int, enmSeason: Seasons.Season) -> String:
	return "%s, place %d · %s" % [GameSettings.ARR_MOUNTAIN_NAMES[clampi(intMountains, 0, GameSettings.ARR_MOUNTAIN_NAMES.size() - 1)].get_slice(":", 0),
		intSeed, Seasons.ARR_NAMES[enmSeason].to_lower()]


## "Journey 3: the big green engine".
static func career_line(intJourney: int) -> String:
	return "Journey %d: %s" % [intJourney, _first_lower(str(Career.stage(intJourney).name))]


static func _first_lower(strText: String) -> String:
	return strText.left(1).to_lower() + strText.substr(1)


# ------------------------------------------------------------------ buttons and cards

func _on_main() -> void:
	if not _dicSave.is_empty():
		continue_pressed.emit()
	elif TitleStart.is_choosing():
		upgrades_pressed.emit()
	else:
		drive_pressed.emit()


func _show_own(bolOn: bool) -> void:
	_pnlMenu.visible = bolOn
	if _lblCorner != null:
		_lblCorner.visible = bolOn


func _show_options() -> void:
	_show_own(false)
	_objOptions.visible = true
	options_shown.emit(true)


func _show_about() -> void:
	_show_own(false)
	_objAbout.visible = true


## Keys never get past the title menu to the ride behind it.
func _unhandled_input(evtInput: InputEvent) -> void:
	if not is_visible_in_tree() or not (evtInput is InputEventKey):
		return
	var evtKey := evtInput as InputEventKey
	if not bolInRide:
		get_viewport().set_input_as_handled()
	if evtKey.pressed and not evtKey.echo and evtKey.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _objOptions.visible:
			_objOptions.closed.emit()
		elif _objAbout != null and _objAbout.visible:
			_objAbout.closed.emit()
		elif bolInRide:
			resume_pressed.emit()
