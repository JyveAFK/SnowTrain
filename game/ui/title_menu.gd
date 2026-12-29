class_name TitleMenu
extends Control
## The title screen's card: pick the seed (same seed, same mountains and same line), the
## type of mountains and the time of day, then All aboard. Options opens the options card, About
## (title screen only) the credits and licences.
## Every choice is saved (GameSettings) when you set off. Follows SolarPunk Glider's
## title menu. The time of day has a "real time" tick box beside it: time then passes
## during the ride, an hour of the day in an hour.
##
## In the ride (Esc, `bolInRide`): the same card as a pause menu. Keep driving (or Esc) carries
## on where you are; a change of time of day or options is used at once. Only a change of
## seed or mountains needs the world built again: Keep driving then turns into "New journey
## in these mountains" (press twice, it replaces the saved journey). Back to the last station
## (`strBackTo`) sends `back_pressed`.
##
## The Ride row picks the career (Career) or a free ride for new journeys. In a career
## ride there is Score and tickets; upgrades are only bought at a station.
##
## The bottom right corner shows the version (Project Settings > Application > Config > Version):
## the number of the pull request the game was built from.
##
## Drop it in: the title scene makes one under a CanvasLayer and listens for `drive_pressed`;
## the main scene makes one (bolInRide) and listens for `resume_pressed`, `drive_pressed`,
## `title_pressed`, `back_pressed` and `time_changed`.

signal drive_pressed
## Continue the saved journey (GameSettings.bolContinue is set before this is sent).
signal continue_pressed
## In the ride: carry on driving (nothing that needs a new world changed).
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
## Career or free ride was picked (GameSettings.bolFreeRide).
signal ride_changed
## Something on the options card changed (already saved).
signal options_changed

## Shown as the pause menu in the ride (set before adding it).
var bolInRide := false
## The ride's seed and type of mountains (bolInRide), to tell whether they were changed.
var intRideSeed := 0
var intRideMountains := 0
var enmRideShape := RailLine.Shape.ENDLESS
## In the ride: the name of the last station called at (the Back to button).
var strBackTo := "the last station"
## In the ride: it is part of a career (the score button shows).
var bolCareerRide := false

var _pnlMenu: PanelContainer
var _objOptions: OptionsMenu
var _objAbout: AboutMenu ## Null in the ride.
var _spnSeed: SpinBox
var _optMountains: OptionButton
var _optTime: OptionButton
var _btnDrive: Button
var _btnContinue: Button
var _chkRealTime: CheckBox
var _lblLine: Label
var _bolSureRestart := false
var _dicSave := {}
var _bolSureNew := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_pnlMenu = Ui.card(self, 0.78)
	var vbxMenu := _pnlMenu.get_child(0) as VBoxContainer
	vbxMenu.add_child(Ui.title("Paused" if bolInRide else "SnowTrain", 54))
	var lblSub := Ui.text("A little train, a long line, snowy mountains all round.", 20)
	lblSub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbxMenu.add_child(lblSub)

	_dicSave = SaveGame.read() if SaveGame.bolEnabled else {}
	if bolInRide:
		_btnContinue = Ui.button("Keep driving", _on_keep_driving, 60.0)
		vbxMenu.add_child(_btnContinue)
		var btnBack := Ui.button("Back to %s" % strBackTo, func() -> void: back_pressed.emit(), 46.0)
		btnBack.tooltip_text = "The train goes back to the last station it called at, with what it had aboard there."
		vbxMenu.add_child(btnBack)
		if bolCareerRide:
			vbxMenu.add_child(Ui.button("Score and tickets", func() -> void: score_pressed.emit(), 46.0))
	elif not _dicSave.is_empty():
		_btnContinue = Ui.button("Continue from %s" % RailStation.make_name(int(_dicSave.seed), int(_dicSave.station)), func() -> void:
			GameSettings.save_settings()
			GameSettings.bolContinue = true
			continue_pressed.emit(), 60.0)
		vbxMenu.add_child(_btnContinue)
		var lblSaved := Ui.text(_describe_save(), 16)
		lblSaved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbxMenu.add_child(lblSaved)
		vbxMenu.add_child(Ui.text("Or a new journey:", 18))

	var hbxSeed := HBoxContainer.new()
	hbxSeed.add_theme_constant_override("separation", 10)
	_spnSeed = SpinBox.new()
	_spnSeed.min_value = 0
	_spnSeed.max_value = 99999999
	_spnSeed.value = GameSettings.intWorldSeed
	_spnSeed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spnSeed.value_changed.connect(func(fltValue: float) -> void:
		GameSettings.intWorldSeed = int(fltValue)
		_world_changed())
	hbxSeed.add_child(_spnSeed)
	hbxSeed.add_child(Ui.button("Random", func() -> void: _spnSeed.value = randi() % 100000))
	vbxMenu.add_child(Ui.row("Seed", hbxSeed, 160.0))
	_lblLine = Ui.text("", 17)
	vbxMenu.add_child(Ui.row("Line", _lblLine, 160.0))
	_show_line()
	_optMountains = Ui.options(GameSettings.ARR_MOUNTAIN_NAMES, GameSettings.intMountainType,
			func(intI: int) -> void:
				GameSettings.intMountainType = intI
				_world_changed())
	vbxMenu.add_child(Ui.row("Mountains", _optMountains, 160.0))
	var lblSeason := Ui.text(_describe_season(), 17)
	lblSeason.tooltip_text = "Every new journey moves the season on by one."
	lblSeason.mouse_filter = Control.MOUSE_FILTER_PASS
	vbxMenu.add_child(Ui.row("Season", lblSeason, 160.0))
	_optTime = Ui.options(GameSettings.ARR_TIME_NAMES, GameSettings.intTimeOfDay,
			func(intI: int) -> void:
				GameSettings.intTimeOfDay = intI
				GameSettings.save_settings()
				time_changed.emit())
	var hbxTime := HBoxContainer.new()
	hbxTime.add_theme_constant_override("separation", 10)
	_optTime.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	vbxMenu.add_child(Ui.row("Time of day", hbxTime, 160.0))

	if not bolInRide and Career.bolEnabled:
		Career.setup()
		var arrRides: Array[String] = ["Career, journey %d: %s" % [Career.intJourney, _lower_first(str(Career.stage(Career.intJourney).name))],
			"Free ride: the whole train, no points"]
		var optRide := Ui.options(arrRides, 1 if GameSettings.bolFreeRide else 0, func(intI: int) -> void:
			GameSettings.bolFreeRide = intI == 1
			GameSettings.save_settings()
			ride_changed.emit())
		var hbxRide := HBoxContainer.new()
		hbxRide.add_theme_constant_override("separation", 10)
		optRide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		optRide.clip_text = true
		hbxRide.add_child(optRide)
		vbxMenu.add_child(Ui.row("Ride", hbxRide, 160.0))

	_btnDrive = Ui.button("All aboard" if _dicSave.is_empty() else "New journey", _on_new_journey, 60.0 if _dicSave.is_empty() else 50.0)
	vbxMenu.add_child(_btnDrive)
	_btnDrive.visible = not bolInRide
	var hbxButtons := HBoxContainer.new()
	hbxButtons.add_theme_constant_override("separation", 12)
	var btnOptions := Ui.button("Options", _show_options, 46.0)
	btnOptions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbxButtons.add_child(btnOptions)
	if not bolInRide:
		var btnAbout := Ui.button("About", _show_about, 46.0)
		btnAbout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbxButtons.add_child(btnAbout)
	else:
		var btnTitle := Ui.button("Title screen", func() -> void: title_pressed.emit(), 46.0)
		btnTitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbxButtons.add_child(btnTitle)
	if not OS.has_feature("web"):
		var btnQuit := Ui.button("Quit", func() -> void: get_tree().quit(), 46.0)
		btnQuit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbxButtons.add_child(btnQuit)
	vbxMenu.add_child(hbxButtons)
	var lblKeys := Ui.text("W / S power up / down (past coast = brake) · Space brake · X coast\nF change direction when stopped · A / D points · M route map\nC cameras (chase, front, rear, fly) · Tab show / hide the HUD · Esc pause and choices", 15)
	lblKeys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hbxFoot := HBoxContainer.new()
	hbxFoot.add_child(lblKeys)
	var strVersion := str(ProjectSettings.get_setting("application/config/version", ""))
	if strVersion != "":
		var lblVersion := Ui.text("Version %s" % strVersion, 15)
		lblVersion.size_flags_vertical = Control.SIZE_SHRINK_END
		hbxFoot.add_child(lblVersion)
	vbxMenu.add_child(hbxFoot)
	_pnlMenu.custom_minimum_size = Vector2(640.0, 0.0)
	# On the left, leaving the right for the view of the train.
	_pnlMenu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 48)
	_pnlMenu.grow_horizontal = Control.GROW_DIRECTION_END

	_objOptions = OptionsMenu.new()
	_objOptions.visible = false
	add_child(_objOptions)
	_objOptions.changed.connect(func() -> void: options_changed.emit())
	_objOptions.closed.connect(func() -> void:
		_objOptions.visible = false
		_pnlMenu.visible = true
		options_shown.emit(false)
		_focus_first())
	if not bolInRide:
		_objAbout = AboutMenu.new()
		_objAbout.visible = false
		add_child(_objAbout)
		_objAbout.closed.connect(func() -> void:
			_objAbout.visible = false
			_pnlMenu.visible = true
			_focus_first())
	_focus_first.call_deferred()


func _focus_first() -> void:
	if _btnContinue != null:
		_btnContinue.grab_focus()
	else:
		_btnDrive.grab_focus()


## In the ride: true when the seed or mountains differ from the ride's (a new world).
func world_changed() -> bool:
	return bolInRide and (GameSettings.intWorldSeed != intRideSeed or GameSettings.intMountainType != intRideMountains)


## Says what kind of line the seed gives.
func _show_line() -> void:
	# (In the ride, the ride's own: an old journey can be on an endless line whatever its seed gives now.)
	var enmShape := GameSettings.line_shape()
	if bolInRide and not world_changed():
		enmShape = enmRideShape
	_lblLine.text = RailLine.ARR_SHAPE_NAMES[enmShape]


func _world_changed() -> void:
	_show_line()
	if not bolInRide:
		return
	_bolSureRestart = false
	_btnContinue.text = "New journey in these mountains" if world_changed() else "Keep driving"


## In the ride: carry on, or (seed or mountains changed) start a new journey there, asking once.
func _on_keep_driving() -> void:
	GameSettings.save_settings()
	if not world_changed():
		resume_pressed.emit()
		return
	if not _bolSureRestart and not _dicSave.is_empty():
		_bolSureRestart = true
		_btnContinue.text = "Replace the journey at %s? Press again" % RailStation.make_name(int(_dicSave.seed), int(_dicSave.station))
		return
	GameSettings.bolContinue = false
	drive_pressed.emit()


## New journey: with a journey saved, asks once (press again) before replacing it.
func _on_new_journey() -> void:
	if not _dicSave.is_empty() and not _bolSureNew:
		_bolSureNew = true
		_btnDrive.text = "Replace the journey at %s? Press again" % RailStation.make_name(int(_dicSave.seed), int(_dicSave.station))
		return
	GameSettings.bolContinue = false
	GameSettings.save_settings()
	drive_pressed.emit()


static func _lower_first(strText: String) -> String:
	return strText.left(1).to_lower() + strText.substr(1)


## The season now, and the one a new journey would bring.
func _describe_season() -> String:
	if not bolInRide and _dicSave.is_empty():
		return Seasons.ARR_NAMES[GameSettings.next_season()]
	return "%s (a new journey brings %s)" % [Seasons.ARR_NAMES[GameSettings.enmSeason],
		Seasons.ARR_NAMES[Seasons.to_season(GameSettings.enmSeason + 1)].to_lower()]


func _describe_save() -> String:
	var intAboard := (_dicSave.get("passengers", []) as Array).size()
	var intParcels := (_dicSave.get("parcels", []) as Array).size()
	return "Seed %d, %s · %d passengers and %d parcels aboard · delivered %d" % [int(_dicSave.seed),
		GameSettings.ARR_MOUNTAIN_NAMES[clampi(int(_dicSave.get("mountains", 1)), 0, GameSettings.ARR_MOUNTAIN_NAMES.size() - 1)].get_slice(":", 0),
		intAboard, intParcels, int(_dicSave.get("delivered_passengers", 0)) + int(_dicSave.get("delivered_parcels", 0))]


## Shows the current GameSettings choices (after they were changed from code).
func refresh() -> void:
	_spnSeed.set_value_no_signal(GameSettings.intWorldSeed)
	_show_line()
	_optMountains.selected = GameSettings.intMountainType
	_optTime.selected = GameSettings.intTimeOfDay
	_chkRealTime.set_pressed_no_signal(GameSettings.bolRealTime)


func _show_options() -> void:
	_pnlMenu.visible = false
	_objOptions.visible = true
	options_shown.emit(true)


func _show_about() -> void:
	_pnlMenu.visible = false
	_objAbout.visible = true


func _unhandled_input(evtInput: InputEvent) -> void:
	if not visible or not (evtInput is InputEventKey) or not (evtInput as InputEventKey).pressed \
			or (evtInput as InputEventKey).echo or (evtInput as InputEventKey).keycode != KEY_ESCAPE:
		return
	if _objOptions.visible:
		get_viewport().set_input_as_handled()
		_objOptions.closed.emit()
	elif _objAbout != null and _objAbout.visible:
		get_viewport().set_input_as_handled()
		_objAbout.closed.emit()
	elif bolInRide:
		get_viewport().set_input_as_handled()
		if world_changed():
			# Esc puts the seed and mountains back and carries on.
			GameSettings.intWorldSeed = intRideSeed
			GameSettings.intMountainType = intRideMountains
			GameSettings.save_settings()
		resume_pressed.emit()
