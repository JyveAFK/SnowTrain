class_name TitleMenu
extends Control
## The title screen's card: pick the seed (same seed, same mountains and same line), the
## type of mountains and the time of day, then All aboard. Options opens the options card.
## Every choice is saved (GameSettings) when you set off. Follows SolarPunk Glider's
## title menu.
##
## Drop it in: the title scene makes one under a CanvasLayer and listens for `drive_pressed`.

signal drive_pressed
## Continue the saved journey (GameSettings.bolContinue is set before this is sent).
signal continue_pressed

var _pnlMenu: PanelContainer
var _objOptions: OptionsMenu
var _spnSeed: SpinBox
var _optMountains: OptionButton
var _optTime: OptionButton
var _btnDrive: Button
var _btnContinue: Button
var _dicSave := {}
var _bolSureNew := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_pnlMenu = Ui.card(self, 0.78)
	var vbxMenu := _pnlMenu.get_child(0) as VBoxContainer
	vbxMenu.add_child(Ui.title("SnowTrain", 54))
	var lblSub := Ui.text("A little train, an endless line, snowy mountains all round.", 20)
	lblSub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbxMenu.add_child(lblSub)

	_dicSave = SaveGame.read()
	if not _dicSave.is_empty():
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
	_spnSeed.value_changed.connect(func(fltValue: float) -> void: GameSettings.intWorldSeed = int(fltValue))
	hbxSeed.add_child(_spnSeed)
	hbxSeed.add_child(Ui.button("Random", func() -> void: _spnSeed.value = randi() % 100000))
	vbxMenu.add_child(Ui.row("Seed", hbxSeed, 160.0))
	_optMountains = Ui.options(GameSettings.ARR_MOUNTAIN_NAMES, GameSettings.intMountainType,
			func(intI: int) -> void: GameSettings.intMountainType = intI)
	vbxMenu.add_child(Ui.row("Mountains", _optMountains, 160.0))
	_optTime = Ui.options(GameSettings.ARR_TIME_NAMES, GameSettings.intTimeOfDay,
			func(intI: int) -> void: GameSettings.intTimeOfDay = intI)
	vbxMenu.add_child(Ui.row("Time of day", _optTime, 160.0))

	_btnDrive = Ui.button("All aboard" if _dicSave.is_empty() else "New journey", _on_new_journey, 60.0 if _dicSave.is_empty() else 50.0)
	vbxMenu.add_child(_btnDrive)
	var hbxButtons := HBoxContainer.new()
	hbxButtons.add_theme_constant_override("separation", 12)
	var btnOptions := Ui.button("Options", _show_options, 46.0)
	btnOptions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbxButtons.add_child(btnOptions)
	if not OS.has_feature("web"):
		var btnQuit := Ui.button("Quit", func() -> void: get_tree().quit(), 46.0)
		btnQuit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbxButtons.add_child(btnQuit)
	vbxMenu.add_child(hbxButtons)
	vbxMenu.add_child(Ui.text("W / S power up / down (past coast = brake) · Space brake · X coast\nF change direction when stopped · R back to the last station · Right mouse look · C cameras (chase, front, rear, fly) · Esc back here", 15))
	_pnlMenu.custom_minimum_size = Vector2(640.0, 0.0)
	# On the left, leaving the right for the view of the train.
	_pnlMenu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 48)
	_pnlMenu.grow_horizontal = Control.GROW_DIRECTION_END

	_objOptions = OptionsMenu.new()
	_objOptions.visible = false
	add_child(_objOptions)
	_objOptions.closed.connect(func() -> void:
		_objOptions.visible = false
		_pnlMenu.visible = true
		_focus_first())
	_focus_first.call_deferred()


func _focus_first() -> void:
	if _btnContinue != null:
		_btnContinue.grab_focus()
	else:
		_btnDrive.grab_focus()


## New journey: with a journey saved, asks once (press again) before replacing it.
func _on_new_journey() -> void:
	if not _dicSave.is_empty() and not _bolSureNew:
		_bolSureNew = true
		_btnDrive.text = "Replace the journey at %s? Press again" % RailStation.make_name(int(_dicSave.seed), int(_dicSave.station))
		return
	GameSettings.bolContinue = false
	GameSettings.save_settings()
	drive_pressed.emit()


func _describe_save() -> String:
	var intAboard := (_dicSave.get("passengers", []) as Array).size()
	var intParcels := (_dicSave.get("parcels", []) as Array).size()
	return "Seed %d, %s · %d passengers and %d parcels aboard · delivered %d" % [int(_dicSave.seed),
		GameSettings.ARR_MOUNTAIN_NAMES[clampi(int(_dicSave.get("mountains", 1)), 0, GameSettings.ARR_MOUNTAIN_NAMES.size() - 1)].get_slice(":", 0),
		intAboard, intParcels, int(_dicSave.get("delivered_passengers", 0)) + int(_dicSave.get("delivered_parcels", 0))]


## Shows the current GameSettings choices (after they were changed from code).
func refresh() -> void:
	_spnSeed.set_value_no_signal(GameSettings.intWorldSeed)
	_optMountains.selected = GameSettings.intMountainType
	_optTime.selected = GameSettings.intTimeOfDay


func _show_options() -> void:
	_pnlMenu.visible = false
	_objOptions.visible = true


func _unhandled_input(evtInput: InputEvent) -> void:
	if visible and _objOptions.visible and evtInput is InputEventKey and (evtInput as InputEventKey).pressed \
			and (evtInput as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_objOptions.closed.emit()
