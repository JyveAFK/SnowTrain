class_name NewJourneyMenu
extends PanelContainer
## The New journey card: part of the career or a free ride, the type of mountains, the place (the
## seed: same number, same mountains, line and stations) and the season, then All aboard. The
## choices go straight into GameSettings, so the title scene's view behind shows the place. It
## says which saved journey this one would replace; the other kind's is never touched.
##
## Drop it in: the title scene makes one and listens for its signals.

## All aboard: start it (the choices are in GameSettings).
signal set_off
signal closed
## Career or free ride (another train stands there).
signal ride_changed
## Another season was picked (GameSettings.intSeasonPick).
signal season_changed

const FLT_LABEL := 130.0

var _arrRides: Array[Button] = [] # Career, free ride.
var _arrMountains: Array[Button] = []
var _lblRide: Label
var _lblMountains: Label
var _spnPlace: SpinBox
var _lblPlace: Label
var _btnGo: Button
var _btnBack: Button
var _lblReplaces: Label


func _ready() -> void:
	add_theme_stylebox_override("panel", Ui.card_style(0.86))
	custom_minimum_size = Vector2(780.0, 0.0)
	var vbxCard := VBoxContainer.new()
	vbxCard.add_theme_constant_override("separation", 10)
	add_child(vbxCard)
	var hbxTop := HBoxContainer.new()
	var lblTitle := Ui.title("New journey", 38)
	lblTitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lblTitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbxTop.add_child(lblTitle)
	_btnBack = Ui.button("Back", func() -> void: closed.emit(), 44.0)
	_btnBack.custom_minimum_size.x = 110.0
	hbxTop.add_child(_btnBack)
	vbxCard.add_child(hbxTop)

	if Career.bolEnabled:
		var grpRides := ButtonGroup.new()
		var hbxRides := _buttons()
		for intI: int in 2:
			_arrRides.append(Ui.pick_button("Career" if intI == 0 else "Free ride", grpRides, _on_ride.bind(intI == 1)))
			hbxRides.add_child(_arrRides[intI])
		vbxCard.add_child(Ui.row("Ride", hbxRides, FLT_LABEL))
		_lblRide = _note(vbxCard)
	var grpMountains := ButtonGroup.new()
	var hbxMountains := _buttons()
	for intI: int in GameSettings.ARR_MOUNTAIN_NAMES.size():
		var btnType := Ui.pick_button(GameSettings.ARR_MOUNTAIN_NAMES[intI].get_slice(":", 0), grpMountains, _on_mountains.bind(intI))
		btnType.add_theme_font_size_override("font_size", 19)
		_arrMountains.append(btnType)
		hbxMountains.add_child(btnType)
	vbxCard.add_child(Ui.row("Mountains", hbxMountains, FLT_LABEL))
	_lblMountains = _note(vbxCard)

	var hbxPlace := _buttons()
	_spnPlace = SpinBox.new()
	_spnPlace.max_value = 99999999
	_spnPlace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spnPlace.tooltip_text = "The seed: the same number always makes the same mountains, line and stations."
	_spnPlace.value_changed.connect(func(fltValue: float) -> void:
		GameSettings.intWorldSeed = int(fltValue)
		refresh())
	hbxPlace.add_child(_spnPlace)
	var btnOther := Ui.button("Another place", func() -> void: _spnPlace.value = randi() % 100000, 44.0)
	btnOther.custom_minimum_size.x = 190.0
	hbxPlace.add_child(btnOther)
	vbxCard.add_child(Ui.row("Place", hbxPlace, FLT_LABEL))
	_lblPlace = _note(vbxCard)

	var enmNext := Seasons.from_date() if GameSettings.intLastSeason < 0 else Seasons.to_season(GameSettings.intLastSeason + 1)
	var arrSeasons: Array[String] = ["Next one: %s" % Seasons.ARR_NAMES[enmNext].to_lower()]
	arrSeasons.append_array(Seasons.ARR_NAMES)
	vbxCard.add_child(Ui.row("Season", Ui.options(arrSeasons, GameSettings.intSeasonPick + 1, func(intI: int) -> void:
		GameSettings.intSeasonPick = intI - 1
		season_changed.emit()), FLT_LABEL))

	_btnGo = Ui.main_button("All aboard", func() -> void: set_off.emit())
	vbxCard.add_child(_btnGo)
	_lblReplaces = Ui.faint("", 700.0)
	_lblReplaces.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbxCard.add_child(_lblReplaces)
	visibility_changed.connect(_on_shown)
	_on_shown()
	Ui.fit_left.call_deferred(self)


static func _buttons() -> HBoxContainer:
	var hbxNew := HBoxContainer.new()
	hbxNew.add_theme_constant_override("separation", 10)
	return hbxNew


## The small line under a row, in line with its buttons.
func _note(vbxCard: VBoxContainer) -> Label:
	var lblNote := Ui.faint("", 560.0)
	vbxCard.add_child(Ui.row("", lblNote, FLT_LABEL))
	return lblNote


func _on_shown() -> void:
	if is_visible_in_tree():
		refresh()
		_btnGo.grab_focus.call_deferred()


func _on_ride(bolFree: bool) -> void:
	if GameSettings.bolFreeRide == bolFree:
		return
	GameSettings.bolFreeRide = bolFree
	refresh()
	ride_changed.emit()


func _on_mountains(intType: int) -> void:
	GameSettings.intMountainType = intType
	refresh()


## Shows the choices in GameSettings.
func refresh() -> void:
	if not _arrRides.is_empty():
		_arrRides[1 if GameSettings.bolFreeRide else 0].set_pressed_no_signal(true)
		_lblRide.text = "The whole train, no points" if GameSettings.bolFreeRide else TitleMenu.career_line(Career.intJourney)
	_arrMountains[GameSettings.intMountainType].set_pressed_no_signal(true)
	_lblMountains.text = _first_upper(GameSettings.ARR_MOUNTAIN_NAMES[GameSettings.intMountainType].get_slice(":", 1).strip_edges())
	_spnPlace.set_value_no_signal(GameSettings.intWorldSeed)
	_lblPlace.text = "%s, from %s" % [RailLine.ARR_SHAPE_NAMES[GameSettings.line_shape()], RailStation.make_name(GameSettings.intWorldSeed, 0)]
	var dicOld := SaveGame.read() if SaveGame.bolEnabled else {}
	_btnGo.text = "Upgrades first" if TitleStart.is_choosing() else "All aboard"
	_lblReplaces.visible = not dicOld.is_empty()
	if not dicOld.is_empty():
		_lblReplaces.text = "Replaces your %s at %s%s" % ["free ride" if GameSettings.bolFreeRide else "career journey",
			RailStation.make_name(int(dicOld.seed), int(dicOld.station)),
			"" if GameSettings.bolFreeRide else " and its points. Upgrades and tickets are kept."]
	if is_node_ready():
		Ui.fit_left.call_deferred(self)


static func _first_upper(strText: String) -> String:
	return strText.left(1).to_upper() + strText.substr(1)


func _unhandled_input(evtInput: InputEvent) -> void:
	if is_visible_in_tree() and evtInput is InputEventKey and (evtInput as InputEventKey).pressed \
			and not (evtInput as InputEventKey).echo and (evtInput as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		closed.emit()
