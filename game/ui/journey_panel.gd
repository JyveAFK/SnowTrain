class_name JourneyPanel
extends Control
## A small card at the bottom of the screen for the journey: the next stop and how far,
## help stopping by the platform, who is getting on and off while calling at a station,
## "All aboard!" when done, and what is aboard, the next platform's length (short, normal or
## long) and a note for a while after running past a station without calling. Tab hides it
## with the rest of the lower HUD (game/main.gd). Uses the menus' look (Ui).
##
## Drop it in: a Control under a CanvasLayer in the main scene with this script; point
## `nodJourney` at the Journey node.

@export var nodJourney: Journey
## Optional: says when the station brakes or the driver's mate are at work.
@export var nodMate: DriversMate
## Room kept clear at each side of the card for the dial beside it and the cab lever in the
## corner (pixels on a 900-pixel-high screen); longer lines wrap instead.
@export var fltSideRoom: float = 470.0

var _lblHead: Label
var _lblBody: Label
var _pnlCard: PanelContainer
var _fltMissedShown := 0.0 # Seconds left showing the "missed" note.
## Seconds the "missed a station" note stays on the card.
const FLT_MISSED_TIME := 8.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()
	_pnlCard = PanelContainer.new()
	var sbxCard := Ui.card_style(0.72)
	sbxCard.set_content_margin_all(14)
	sbxCard.content_margin_left = 26
	sbxCard.content_margin_right = 26
	_pnlCard.add_theme_stylebox_override("panel", sbxCard)
	_pnlCard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pnlCard)
	var vbxInside := VBoxContainer.new()
	vbxInside.add_theme_constant_override("separation", 4)
	_pnlCard.add_child(vbxInside)
	_lblHead = Ui.text("", 26)
	_lblHead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbxInside.add_child(_lblHead)
	_lblBody = Ui.text("", 18)
	_lblBody.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbxInside.add_child(_lblBody)
	_pnlCard.visible = false
	if nodJourney != null:
		nodJourney.station_missed.connect(func(_objStation: RailStation) -> void: _fltMissedShown = FLT_MISSED_TIME)


func _process(fltDelta: float) -> void:
	_fltMissedShown = maxf(_fltMissedShown - fltDelta, 0.0)
	if nodJourney == null or nodJourney.nodTrain == null:
		_pnlCard.visible = false
		return
	var arrLines: Array[String] = []
	if not nodJourney.nodTrain.visible:
		var nodRailway := nodJourney.nodRailway
		if nodRailway == null or not nodRailway.is_planning_start():
			_pnlCard.visible = false
			return
		arrLines.append("Laying the line…")
		arrLines.append("%.0f km of %.0f" % [nodRailway.fltStartPlanned / 1000.0, maxf(nodRailway.fltStartTarget, nodRailway.fltStartPlanned) / 1000.0])
	else:
		arrLines = describe()
	_lblHead.text = arrLines[0]
	_lblBody.text = "\n".join(arrLines.slice(1))
	_pnlCard.visible = true
	# Bottom centre, clear of the read-out.
	_fit_width()
	_pnlCard.position = Vector2((size.x - _pnlCard.size.x) * 0.5, size.y - _pnlCard.size.y - 18.0)


## Sizes the card to its text, wrapping the lines if it would reach into the side room.
func _fit_width() -> void:
	var fltMax := maxf(size.x - 2.0 * fltSideRoom * size.y / 900.0, 320.0)
	var sbxCard := _pnlCard.get_theme_stylebox("panel")
	var fltInside := fltMax - (sbxCard.get_margin(SIDE_LEFT) + sbxCard.get_margin(SIDE_RIGHT) if sbxCard != null else 0.0)
	var fltWidest := 0.0
	for lblLine: Label in [_lblHead, _lblBody]:
		var fntLine := lblLine.get_theme_font("font")
		var intSize := lblLine.get_theme_font_size("font_size")
		for strLine: String in lblLine.text.split("\n"):
			fltWidest = maxf(fltWidest, fntLine.get_string_size(strLine, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize).x + 2.0)
	for lblLine: Label in [_lblHead, _lblBody]:
		lblLine.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lblLine.custom_minimum_size.x = minf(fltWidest, fltInside)
	_pnlCard.reset_size()


## The card's rectangle on screen (empty while it is hidden), for the dials beside it.
func get_card_rect() -> Rect2:
	if _pnlCard == null or not _pnlCard.visible:
		return Rect2()
	return Rect2(_pnlCard.position, _pnlCard.size)


## The card's lines: a heading, then the rest.
func describe() -> Array[String]:
	var objTrain := nodJourney.nodTrain
	var intDirection := objTrain.get_direction()
	var arrLines: Array[String] = []
	match nodJourney.enmPhase:
		Journey.Phase.CALLING:
			var arrLeft := nodJourney.steps_left()
			arrLines.append(nodJourney.objHere.strName)
			var arrBits: Array[String] = []
			if arrLeft[0] > 0:
				arrBits.append("%d getting off" % arrLeft[0])
			if arrLeft[2] > 0:
				arrBits.append("%d getting on" % arrLeft[2])
			if arrLeft[1] + arrLeft[3] > 0:
				arrBits.append("%s to unload and load" % _plural(arrLeft[1] + arrLeft[3], "parcel"))
			arrLines.append(", ".join(arrBits) + "…" if not arrBits.is_empty() else "Just a moment…")
		Journey.Phase.READY:
			arrLines.append("All aboard at %s!" % nodJourney.objHere.strName if nodJourney.objHere != null else "All aboard!")
			arrLines.append(_next_stop(objTrain, intDirection))
		_:
			var arrFit := _fit_hint(objTrain)
			if not arrFit.is_empty():
				arrLines.append_array(arrFit)
			else:
				var dicNext := objTrain.get_next_stop()
				if dicNext.is_empty():
					arrLines.append("No more stations this way")
					arrLines.append(_no_station_hint(objTrain))
				else:
					var objNext: RailStation = dicNext.station
					var fltTo: float = dicNext.distance
					arrLines.append("Next stop: %s, %s%s   ·   %s platform" % [objNext.strName, _distance(fltTo), " (in a siding)" if objNext.is_siding() else "", objNext.length_name()])
					var intOff := nodJourney.passengers_for(objNext.intIndex)
					var intParcels := nodJourney.parcels_for(objNext.intIndex)
					if fltTo < 700.0:
						arrLines.append("Ease to a stop by the STOP board (%s), all the train beside the platform" % _distance(fltTo))
					elif intOff + intParcels > 0:
						arrLines.append("%s for there" % _aboard(intOff, intParcels))
	if _fltMissedShown > 0.0 and nodJourney.objLastMissed != null:
		arrLines.append("Missed %s (noted for the score card: %d missed)" % [nodJourney.objLastMissed.strName, nodJourney.intMissedStations])
	var strAboard := "Aboard: %s" % _aboard(nodJourney.arrPassengers.size(), nodJourney.arrParcels.size())
	if nodJourney.intDeliveredPassengers + nodJourney.intDeliveredParcels > 0:
		strAboard += "   ·   delivered: %s" % _aboard(nodJourney.intDeliveredPassengers, nodJourney.intDeliveredParcels)
	if not nodJourney.dicCareer.is_empty():
		strAboard += "   ·   %d points" % floori(nodJourney.fltPoints)
	arrLines.append(strAboard)
	var strMate := nodMate.describe() if nodMate != null else ""
	if strMate != "":
		arrLines.append(strMate)
	return arrLines


## What to do when no station is ahead this way.
func _no_station_hint(objTrain: Train) -> String:
	if objTrain.get_lead_track() >= 0 and objTrain.get_direction() > 0:
		return "Buffer stop ahead: stop, press F and back out to the main line"
	if nodJourney.nodRailway.objRoute.is_finished():
		return "The line ends here: stop and press F to go back the other way"
	return "Stop and press F to change direction"


## When stopped with only part of the train beside a platform: how far to move to fit.
func _fit_hint(objTrain: Train) -> Array[String]:
	if objTrain.get_speed() >= Journey.FLT_STILL:
		return []
	var arrSpan := objTrain.get_track_span()
	if arrSpan.is_empty():
		return []
	var intTrack: int = arrSpan[0]
	var fltBack: float = arrSpan[1]
	var fltFront: float = arrSpan[2]
	var objRoute := nodJourney.nodRailway.objRoute
	for objStation: RailStation in objRoute.get_all_stations():
		if objStation.fltStart > fltFront:
			continue
		if objStation.fltEnd < fltBack or objStation.intBranch != intTrack:
			continue
		var intDirection := objTrain.get_direction()
		# Is the loco at the end towards larger distances?
		var bolLocoHigh := objTrain.get_main_distance() > (fltBack + fltFront) * 0.5
		var fltOverHigh := fltFront - (objStation.fltEnd + 3.0)
		var fltShortLow := (objStation.fltStart - 3.0) - fltBack
		var arrOut: Array[String] = [objStation.strName]
		var bolMoveLow := fltOverHigh > 0.0
		if not bolMoveLow and fltShortLow <= 0.0:
			return []
		var fltBy := fltOverHigh if bolMoveLow else fltShortLow
		# Moving towards lower distances is backwards for the loco when it faces higher ones.
		var bolForwards := (not bolMoveLow) == bolLocoHigh
		var strEnd := "The %s is %s %s the platform" % ["loco end" if bolLocoHigh == bolMoveLow else "back of the train",
			_distance(fltBy), "past" if bolLocoHigh == bolMoveLow else "off"]
		var bolGoing := (intDirection > 0) == bolForwards
		arrOut.append("%s: %s" % [strEnd, ("pull forward a little" if bolForwards else "ease back a little") if bolGoing else "press F and %s a little" % ("pull forward" if bolForwards else "back up")])
		return arrOut
	return []


func _next_stop(objTrain: Train, intDirection: int) -> String:
	var dicNext := objTrain.get_next_stop(15000.0, nodJourney.objHere)
	if dicNext.is_empty():
		if objTrain.get_lead_track() >= 0 and intDirection > 0:
			return "Journey saved   ·   press F and back out to the main line"
		if nodJourney.nodRailway.objRoute.is_finished():
			return "The line ends here: press F to go back the other way   ·   journey saved"
		return "No more stations this way: press F to change direction" if intDirection < 0 else "Journey saved"
	var objNext: RailStation = dicNext.station
	return "Next stop: %s, %s %s (%s platform)   ·   journey saved" % [objNext.strName, _distance(dicNext.distance),
		"ahead" if intDirection > 0 else "back down the line", objNext.length_name()]


static func _distance(fltMetres: float) -> String:
	if fltMetres >= 1000.0:
		return "%.1f km" % (fltMetres / 1000.0)
	return "%d m" % roundi(fltMetres)


static func _aboard(intPassengers: int, intParcels: int) -> String:
	if intPassengers == 0 and intParcels == 0:
		return "nobody yet"
	var arrBits: Array[String] = []
	if intPassengers > 0:
		arrBits.append(_plural(intPassengers, "passenger"))
	if intParcels > 0:
		arrBits.append(_plural(intParcels, "parcel"))
	return ", ".join(arrBits)


static func _plural(intCount: int, strWord: String) -> String:
	return "%d %s%s" % [intCount, strWord, "" if intCount == 1 else "s"]
