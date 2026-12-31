class_name OptionsMenu
extends PanelContainer
## The options card: sound (master and music volume, the music's instrument), engine smoke, weather (falling snow, rain, leaves and
## blossom), chase camera distance, detail, the on-screen read-out, the key hints,
## arrival scenes, the conductor (to try the ones of special days, SpecialGuards; not saved) and fullscreen. Every change is applied and saved at once (GameSettings, user://settings.cfg);
## in the ride (Esc) sound, smoke, weather, camera, read-out and fullscreen change at once, detail from the
## next ride. Follows SolarPunk Glider's options card.
##
## Drop it in: the title menu makes one and listens for `closed` (and `changed`).

signal closed
## Any option changed (already saved).
signal changed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_stylebox_override("panel", Ui.card_style(0.92))
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(620.0, 0.0)
	var vbxOuter := VBoxContainer.new()
	vbxOuter.add_theme_constant_override("separation", 12)
	add_child(vbxOuter)
	vbxOuter.add_child(Ui.title("Options", 36))

	for strBus: String in ["Master", "Music"]:
		var sldVolume := HSlider.new()
		sldVolume.min_value = 0.0
		sldVolume.max_value = 1.0
		sldVolume.step = 0.01
		sldVolume.value = float(GameSettings.dicVolume.get(strBus, 1.0))
		sldVolume.custom_minimum_size = Vector2(200.0, 28.0)
		sldVolume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sldVolume.value_changed.connect(func(fltValue: float) -> void:
			GameSettings.dicVolume[strBus] = fltValue
			_changed())
		vbxOuter.add_child(Ui.row("Master volume" if strBus == "Master" else "Music", sldVolume))
	var arrInstruments: Array[String] = ["By seed"]
	arrInstruments.append_array(GameSettings.ARR_INSTRUMENT_NAMES)
	vbxOuter.add_child(Ui.row("Instrument", Ui.options(arrInstruments, GameSettings.intMusicInstrument + 1, func(intI: int) -> void:
		GameSettings.intMusicInstrument = intI - 1
		_changed())))

	vbxOuter.add_child(Ui.row("Engine smoke", Ui.options(GameSettings.ARR_SMOKE_NAMES, GameSettings.intSmoke, func(intI: int) -> void:
		GameSettings.intSmoke = intI
		_changed())))
	vbxOuter.add_child(Ui.row("Weather", Ui.options(GameSettings.ARR_WEATHER_NAMES, GameSettings.intWeather, func(intI: int) -> void:
		GameSettings.intWeather = intI
		_changed())))
	vbxOuter.add_child(Ui.row("Chase camera", Ui.options(GameSettings.ARR_CAMERA_NAMES, GameSettings.intCameraDistance, func(intI: int) -> void:
		GameSettings.intCameraDistance = intI
		_changed())))
	vbxOuter.add_child(Ui.row("Detail", Ui.options(GameSettings.ARR_DETAIL_NAMES, GameSettings.intDetail, func(intI: int) -> void:
		GameSettings.intDetail = intI
		_changed())))
	var chkReadout := CheckBox.new()
	chkReadout.text = "Show the read-out (frame rate, camera)"
	chkReadout.button_pressed = GameSettings.bolShowReadout
	chkReadout.toggled.connect(func(bolOn: bool) -> void:
		GameSettings.bolShowReadout = bolOn
		_changed())
	vbxOuter.add_child(chkReadout)
	var btnHints := Ui.button("Show the key hints again", KeyHints.reset)
	btnHints.disabled = not KeyHints.has_used()
	btnHints.tooltip_text = "The small key names on the HUD go once each key has been used."
	btnHints.pressed.connect(func() -> void: btnHints.disabled = true)
	vbxOuter.add_child(btnHints)
	var chkArrival := CheckBox.new()
	chkArrival.text = "Arrival scenes at stations (passengers off and on, the whistle)"
	chkArrival.button_pressed = GameSettings.bolArrivalScene
	chkArrival.toggled.connect(func(bolOn: bool) -> void:
		GameSettings.bolArrivalScene = bolOn
		_changed())
	vbxOuter.add_child(chkArrival)
	var optGuard := Ui.options(SpecialGuards.option_names(), SpecialGuards.get_option(), SpecialGuards.pick_option)
	optGuard.tooltip_text = "Who blows the whistle, from the next station on. Special days bring someone else;\npick one to see them today. It goes by the date again when the game is started again."
	vbxOuter.add_child(Ui.row("Conductor", optGuard))
	if not OS.has_feature("web"):
		var chkFullscreen := CheckBox.new()
		chkFullscreen.text = "Fullscreen"
		chkFullscreen.button_pressed = GameSettings.bolFullscreen
		chkFullscreen.toggled.connect(func(bolOn: bool) -> void:
			GameSettings.bolFullscreen = bolOn
			_changed())
		vbxOuter.add_child(chkFullscreen)
	vbxOuter.add_child(Ui.text("Detail sets how far the mountains are drawn in fine detail,\nfrom the next ride, Conductor who is at the next station.\nEverything else changes at once.", 15))

	var btnBack := Ui.button("Back", func() -> void: closed.emit(), 50.0)
	vbxOuter.add_child(btnBack)
	visibility_changed.connect(func() -> void:
		if visible:
			btnBack.grab_focus.call_deferred())


func _changed() -> void:
	GameSettings.apply()
	GameSettings.save_settings()
	changed.emit()
