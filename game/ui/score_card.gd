class_name ScoreCard
extends RefCounted
## The scoreboard on the pause screen, on the right (clear of the pause menu): where the
## train is (km along the line, its height and the snow line), then the journey so far:
## passengers carried, parcels (cargo) delivered, distance driven, stations called at and
## stations missed, and what's aboard now; in a career, the points and the tickets they'd earn. Read from the Journey (saved with the journey,
## so Continue carries the score on).
##
## Drop it in: nothing to add; the main scene's pause menu calls ScoreCard.make().

## A card for the scoreboard, anchored to the right middle of its parent.
static func make(nodJourney: Journey, nodTrain: Train) -> PanelContainer:
	var pnlCard := Ui.card(null, 0.82)
	pnlCard.custom_minimum_size = Vector2(380.0, 0.0)
	pnlCard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vbxCard := pnlCard.get_child(0) as VBoxContainer
	vbxCard.add_theme_constant_override("separation", 8)
	vbxCard.add_child(Ui.title("Scoreboard", 34))
	if nodTrain != null and nodTrain.visible and nodTrain.objPath != null:
		var lblHere := Ui.text("%.2f km along the line" % (nodTrain.get_main_distance() / 1000.0), 22)
		lblHere.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbxCard.add_child(lblHere)
		var fltAbove := nodTrain.get_height_above_snow_line()
		var lblHeight := Ui.text("Track %.0f m up, %.0f m %s the snow line" % [nodTrain.get_world_point(nodTrain.get_train_length() * 0.5).y,
				absf(fltAbove), "above" if fltAbove >= 0.0 else "below"], 17)
		lblHeight.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lblHeight.modulate = Color(0.8, 0.84, 0.92)
		vbxCard.add_child(lblHeight)
	if nodJourney != null:
		vbxCard.add_child(HSeparator.new())
		if not nodJourney.dicCareer.is_empty():
			vbxCard.add_child(line("Points", str(floori(nodJourney.fltPoints)), 26))
			vbxCard.add_child(line("Completing would earn", CareerPages.tickets(Career.tickets_for(nodJourney.fltPoints)), 18))
		vbxCard.add_child(line("Passengers carried", str(nodJourney.intDeliveredPassengers)))
		vbxCard.add_child(line("Parcels delivered", str(nodJourney.intDeliveredParcels)))
		vbxCard.add_child(line("Distance driven", "%.1f km" % (nodJourney.fltDistanceDriven / 1000.0)))
		vbxCard.add_child(line("Stations called at", str(nodJourney.get_calls())))
		vbxCard.add_child(line("Stations missed", str(nodJourney.intMissedStations)))
		vbxCard.add_child(HSeparator.new())
		vbxCard.add_child(line("Aboard now", "%d passengers, %d parcels" % [nodJourney.arrPassengers.size(), nodJourney.arrParcels.size()], 17))
	pnlCard.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 48)
	pnlCard.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pnlCard.grow_vertical = Control.GROW_DIRECTION_BOTH
	return pnlCard


## A row: the name on the left, the number on the right.
static func line(strName: String, strValue: String, intSize: int = 21) -> HBoxContainer:
	var hbxLine := HBoxContainer.new()
	var lblName := Ui.text(strName, intSize)
	lblName.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbxLine.add_child(lblName)
	var lblValue := Ui.text(strValue, intSize)
	lblValue.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lblValue.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	hbxLine.add_child(lblValue)
	return hbxLine
