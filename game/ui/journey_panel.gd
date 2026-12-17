class_name JourneyPanel
extends Control
## A small card at the bottom of the screen for the journey: the next stop and how far,
## help stopping by the platform, who is getting on and off while calling at a station,
## "All aboard!" when done, and what is aboard. Always shown (the Read-out option only hides
## the technical read-out). Uses the menus' look (Ui).
##
## Drop it in: a Control under a CanvasLayer in the main scene with this script; point
## `nodJourney` at the Journey node.

@export var nodJourney: Journey

var _lblHead: Label
var _lblBody: Label
var _pnlCard: PanelContainer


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


func _process(_fltDelta: float) -> void:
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
	_pnlCard.reset_size()
	_pnlCard.position = Vector2((size.x - _pnlCard.size.x) * 0.5, size.y - _pnlCard.size.y - 18.0)


## The card's rectangle on screen (empty while it is hidden), for the dials beside it.
func get_card_rect() -> Rect2:
	if _pnlCard == null or not _pnlCard.visible:
		return Rect2()
	return Rect2(_pnlCard.position, _pnlCard.size)


## The card's lines: a heading, then the rest.
func describe() -> Array[String]:
	var objTrain := nodJourney.nodTrain
	var objRoute := nodJourney.nodRailway.objRoute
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
			arrLines.append(_next_stop(objRoute, objTrain.get_lead_distance(), intDirection))
		_:
			var arrFit := _fit_hint(objRoute, objTrain)
			if not arrFit.is_empty():
				arrLines.append_array(arrFit)
			else:
				var objNext := objRoute.station_ahead(objTrain.get_lead_distance(), intDirection)
				if objNext == null:
					arrLines.append("No more stations this way")
					arrLines.append("Stop and press F to change direction")
				else:
					var fltTo := absf(objNext.stop_at(intDirection) - objTrain.get_lead_distance())
					arrLines.append("Next stop: %s, %s" % [objNext.strName, _distance(fltTo)])
					var intOff := nodJourney.passengers_for(objNext.intIndex)
					var intParcels := nodJourney.parcels_for(objNext.intIndex)
					if fltTo < 700.0:
						arrLines.append("Ease to a stop by the STOP board (%s), all the train beside the platform" % _distance(fltTo))
					elif intOff + intParcels > 0:
						arrLines.append("%s for there" % _aboard(intOff, intParcels))
	var strAboard := "Aboard: %s" % _aboard(nodJourney.arrPassengers.size(), nodJourney.arrParcels.size())
	if nodJourney.intDeliveredPassengers + nodJourney.intDeliveredParcels > 0:
		strAboard += "   ·   delivered: %s" % _aboard(nodJourney.intDeliveredPassengers, nodJourney.intDeliveredParcels)
	arrLines.append(strAboard)
	return arrLines


## When stopped with only part of the train beside a platform: how far to move to fit.
func _fit_hint(objRoute: RailRoute, objTrain: Train) -> Array[String]:
	if objTrain.get_speed() >= Journey.FLT_STILL:
		return []
	var fltBack := objTrain.get_back_distance()
	var fltFront := objTrain.get_distance()
	for intI: int in objRoute.get_station_count():
		var objStation := objRoute.get_station(intI)
		if objStation.fltStart > fltFront:
			break
		if objStation.fltEnd < fltBack:
			continue
		var intDirection := objTrain.get_direction()
		var fltOverFront := fltFront - (objStation.fltEnd + 3.0)
		var fltShortBack := (objStation.fltStart - 3.0) - fltBack
		var arrOut: Array[String] = [objStation.strName]
		if fltOverFront > 0.0:
			# The loco end hangs off the far end: move towards smaller distances.
			arrOut.append("The loco end is %s past the platform: %s" % [_distance(fltOverFront),
				"press F and back up a little" if intDirection > 0 else "ease back a little"])
		elif fltShortBack > 0.0:
			arrOut.append("The last carriage is %s off the platform: %s" % [_distance(fltShortBack),
				"pull forward a little" if intDirection > 0 else "press F and pull forward a little"])
		else:
			return []
		return arrOut
	return []


func _next_stop(objRoute: RailRoute, fltLead: float, intDirection: int) -> String:
	var objNext := objRoute.station_ahead(fltLead + 2.0 * float(intDirection), intDirection)
	if objNext != null and objNext == nodJourney.objHere:
		objNext = objRoute.get_station(objNext.intIndex + intDirection)
	if objNext == null:
		return "No more stations this way: press F to change direction" if intDirection < 0 else "Journey saved"
	return "Next stop: %s, %s %s   ·   journey saved" % [objNext.strName, _distance(absf(objNext.stop_at(intDirection) - fltLead)),
		"ahead" if intDirection > 0 else "back down the line"]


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
