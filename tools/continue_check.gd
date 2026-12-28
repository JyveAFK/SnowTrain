extends SceneTree
## Checks that Continue can lay a saved line again: plans a line, puts its choices through a
## save file, lays them on a new route and compares every node, station, crossing, siding and
## tunnel, then plans on from both. Also checks that other settings or damaged choices are
## noticed (so the game plans the line afresh), and that a line saved before crossings were
## planned together (no "old_way" in it) stays where it was. Prints how long planning and laying took.
## Exits 1 if a check fails.
## godot --headless --path . -s tools/continue_check.gd [-- --km=40 --seed=1 --mountains=1]

const STR_TEST_PATH := "user://continue_check.cfg" # Never your saved journey.

var _intFailed := 0


func _init() -> void:
	_run()


func _run() -> void:
	SaveGame.strPath = STR_TEST_PATH
	var fltKm := 40.0
	var intSeed := 1
	var intMountains := 1
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--km="):
			fltKm = float(strArg.trim_prefix("--km="))
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--mountains="):
			intMountains = int(strArg.trim_prefix("--mountains="))
	var resSettings := (load("res://game/mountains.tres") as SnowMountainSettings).duplicate(true) as SnowMountainSettings
	GameSettings.configure_world(resSettings, intSeed, intMountains)
	await resSettings.prepare()
	var fltValley := GameSettings.planner_valley_cost(intMountains)

	var objPlanned := Railway.make_route(resSettings, intSeed, Vector2.ZERO, 0.035, 280.0, fltValley)
	var intStart := Time.get_ticks_msec()
	while objPlanned.get_length() < fltKm * 1000.0:
		objPlanned.plan_step()
	var intPlanMs := Time.get_ticks_msec() - intStart
	SaveGame.write({"seed": intSeed, "station": 0, "line": {"choices": objPlanned.get_choices(), "check": objPlanned.get_line_check()}})
	var dicLine: Dictionary = SaveGame.read().get("line", {})
	DirAccess.remove_absolute(STR_TEST_PATH)
	_expect(dicLine.get("choices") is PackedByteArray, "the choices come back from the save file")
	var bytChoices: PackedByteArray = dicLine.get("choices", PackedByteArray())

	var objLaid := Railway.make_route(resSettings, intSeed, Vector2.ZERO, 0.035, 280.0, fltValley)
	intStart = Time.get_ticks_msec()
	objLaid.replay(bytChoices)
	var intLayMs := Time.get_ticks_msec() - intStart
	print("[continue_check] %.1f km: planned in %.1f s, laid again in %.2f s (%d choices)" % [
		objPlanned.get_length() / 1000.0, intPlanMs / 1000.0, intLayMs / 1000.0, bytChoices.size()])
	_expect(objLaid.get_line_check() == int(dicLine.get("check", 0)), "the laid line passes its check")
	_expect(_describe(objLaid) == _describe(objPlanned), "same nodes, stations, crossings, sidings and tunnels")
	_expect(intLayMs * 4 < intPlanMs, "laying is much quicker than planning")

	for intI: int in 20:
		objPlanned.plan_step()
		objLaid.plan_step()
	_expect(_describe(objLaid) == _describe(objPlanned), "both carry on the same way")

	var objOther := RailRoute.new()
	objOther.fltStationSpacingMax += 500.0
	objOther = Railway.make_route(resSettings, intSeed, Vector2.ZERO, 0.035, 280.0, fltValley, objOther)
	objOther.replay(bytChoices)
	_expect(objOther.get_line_check() != int(dicLine.get("check", 0)), "other settings are noticed")
	var bytDamaged := bytChoices.duplicate()
	bytDamaged[floori(bytDamaged.size() / 2.0)] = (bytDamaged[floori(bytDamaged.size() / 2.0)] + 1) % 5
	objOther = Railway.make_route(resSettings, intSeed, Vector2.ZERO, 0.035, 280.0, fltValley)
	objOther.replay(bytDamaged)
	_expect(objOther.get_line_check() != int(dicLine.get("check", 0)), "damaged choices are noticed")

	# As a game from before RailRoute.keep_old_way() laid and saved it: the same line, then and
	# after it has been carried on and saved again. (Jagged mountains, seed 5: bunched crossings.)
	GameSettings.configure_world(resSettings, 5, 2)
	await resSettings.prepare()
	var objOldLine := _make_line(resSettings)
	objOldLine.objRoute.keep_old_way(RailLine.INT_ALL_OLD)
	while objOldLine.objRoute.get_length() < 26000.0:
		objOldLine.plan_step()
	dicLine = objOldLine.get_line()
	dicLine.erase("old_way")
	var objNewLine := _make_line(resSettings)
	_expect(objNewLine.lay(dicLine) and _describe(objNewLine.objRoute) == _describe(objOldLine.objRoute), "a line saved before crossings were planned together is the same (%d crossings)" % objOldLine.objRoute.get_crossing_count())
	for intI: int in 60:
		objNewLine.plan_step()
	objOldLine = _make_line(resSettings)
	_expect(objOldLine.lay(objNewLine.get_line()) and _describe(objOldLine.objRoute) == _describe(objNewLine.objRoute), "carried on and saved again it is still the same")

	print("[continue_check] %s" % ("all good" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _make_line(resSettings: SnowMountainSettings) -> RailLine:
	return Railway.make_line(resSettings, RailLine.Shape.ENDLESS, 5, Vector2.ZERO, 0.035, 280.0, GameSettings.planner_valley_cost(2), null, false)


## Everything about a line that the game shows, as one text.
func _describe(objRoute: RailRoute) -> String:
	objRoute.measure_spans()
	var arrOut: Array[String] = [str(objRoute.get_line_check())]
	for intI: int in objRoute.get_station_count():
		var objStation := objRoute.get_station(intI)
		arrOut.append("station %s %s %s" % [objStation.fltStart, objStation.fltEnd, objStation.intBranch])
	for intI: int in objRoute.get_crossing_count():
		var objCross := objRoute.get_crossing(intI)
		arrOut.append("crossing %s %s %s %s %s" % [objCross.enmKind, objCross.fltNewAt, objCross.fltNewBed, objCross.fltSpanFrom, objCross.fltSpanTo])
	for intI: int in objRoute.get_branch_count():
		var objBranch := objRoute.get_branch(intI)
		arrOut.append("branch %s %s %s" % [objBranch.enmKind, objBranch.fltJoinAt, objBranch.fltLength])
	for intI: int in objRoute.get_tunnel_count():
		arrOut.append("tunnel %s %s" % [objRoute.get_tunnel(intI).fltFrom, objRoute.get_tunnel(intI).fltTo])
	return "\n".join(arrOut)


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[continue_check] %s: %s" % ["ok" if bolOk else "FAILED", strWhat])
	if not bolOk:
		_intFailed += 1
