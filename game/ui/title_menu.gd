class_name TitleMenu
extends Control
## The title screen's card: pick the seed (same seed, same mountains and same line), the
## type of mountains and the time of day, then All aboard. Options opens the options card.
## Every choice is saved (GameSettings) when you set off. Follows SolarPunk Glider's
## title menu.
##
## Drop it in: the title scene makes one under a CanvasLayer and listens for `drive_pressed`.

signal drive_pressed

var _pnlMenu: PanelContainer
var _objOptions: OptionsMenu
var _spnSeed: SpinBox
var _optMountains: OptionButton
var _optTime: OptionButton
var _btnDrive: Button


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

	_btnDrive = Ui.button("All aboard", func() -> void:
		GameSettings.save_settings()
		drive_pressed.emit(), 60.0)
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
	vbxMenu.add_child(Ui.text("W / S power up / down (past coast = brake) · Space brake · X coast\nR change direction when stopped · Right mouse look · C fly camera · Esc back here", 15))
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
		_btnDrive.grab_focus())
	_btnDrive.grab_focus.call_deferred()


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
