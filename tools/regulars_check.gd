extends SceneTree
## Plays the regulars' stories (Regulars, RegularScenes) through from the first chapter to the last and what
## comes after, going between two stations by turns with a journey file of its own (your saved journey is never
## touched): every chapter has to come, get to its end in time, move its story on and be in the save, with nobody
## walking through anyone. Before that, the order of things by themselves: with and without seats, parcels
## lost with an old journey, and starting all over.
## That is the first four stories; --story=romance plays one of the SlowStories (or --story=dog only that one, --from=3
## from its fourth chapter on), whatever the season and the hour: once each to check them all. They must never have
## two bubbles up at once, and the camera has to be on whoever has one.
## With --seats=0 it does the train without seats; with --shots=DIR (needs a
## display: xvfb-run) it saves pictures of the close views.
## godot --headless --path . --fixed-fps 30 -s tools/regulars_check.gd [-- --seed=7 --season=0 --hour=12 --seats=0 --story=dog --shots=DIR]

const STR_TEST_PATH := "user://regulars_check.cfg"
const FLT_TOUCH := 0.44
const INT_MOST_STOPS := 60

var _intFailed := 0
var _strShots := ""
var _intShots := 0
var _dicShot := {}
var _dicReplayed := {} # The scenes Replay has played again.
var _nodMain: SnowTrainMain
var _nodArrival: ArrivalScene


func _init() -> void:
	_run()


func _run() -> void:
	var intSeed := 7
	var intSeason := 0
	var intSeats := -1
	var fltHour := 12.0
	var strOnly := ""
	var intFrom := 0
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--season="):
			intSeason = int(strArg.trim_prefix("--season="))
		if strArg.begins_with("--seats="):
			intSeats = int(strArg.trim_prefix("--seats="))
		if strArg.begins_with("--hour="):
			fltHour = float(strArg.trim_prefix("--hour="))
		if strArg.begins_with("--story="):
			strOnly = strArg.trim_prefix("--story=")
		if strArg.begins_with("--from="):
			intFrom = int(strArg.trim_prefix("--from="))
		if strArg.begins_with("--shots="):
			_strShots = strArg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_strShots)
	if strOnly == "": # (Those are the same whichever story.)
		_check_order(true)
		_check_order(false)
		_check_lost()
	for strWho: String in Regulars.dicPeople:
		var nodModel := PassengerLook.make(Regulars.look(strWho))
		_expect(nodModel != null and nodModel.find_children("*", "MeshInstance3D", true, false).size() > 3, "%s has a model" % strWho)
		if nodModel != null:
			nodModel.free()
	GameSettings.setup()
	var dicSettings := {"seed": GameSettings.intWorldSeed, "type": GameSettings.intMountainType, "arrival": GameSettings.bolArrivalScene, "return": GameSettings.bolReturnToDriving, "season": GameSettings.intLastSeason, "time": GameSettings.intTimeOfDay}
	SaveGame.strPath = STR_TEST_PATH
	Career.bolEnabled = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = intSeed
	GameSettings.intMountainType = 1
	GameSettings.intTimeOfDay = 1
	GameSettings.bolContinue = false
	GameSettings.bolArrivalScene = true
	GameSettings.bolReturnToDriving = true # The scenes end by themselves.
	GameSettings.intLastSeason = posmod(intSeason - 1, Seasons.ARR_NAMES.size()) # (A new journey moves it on by one.)
	_nodMain = load("res://game/main.tscn").instantiate()
	var nodGround: NoiseTerrain = _nodMain.get_node("NoiseTerrain")
	nodGround.view_cells = 1 if _strShots == "" else 3
	nodGround.max_lod = 2 if _strShots == "" else 4
	nodGround.tree_grid = 8 if _strShots == "" else 16
	(_nodMain.get_node("Loading") as LoadingScreen).bolShow = false
	root.add_child(_nodMain)
	_nodArrival = _nodMain.get_node("Arrival")
	await _wait_for_scene()
	_nodArrival.skip()
	_nodMain._fltHour = fltHour
	_nodMain._show_hour()
	root.disable_3d = _strShots != ""
	var nodJourney := _nodMain.nodJourney
	if intSeats >= 0:
		nodJourney.intSeats = intSeats
	var objRoute := _nodMain.nodRailway.objRoute
	var arrStations: Array[RailStation] = []
	var intI := 1
	while arrStations.size() < 2 and intI < 20:
		while not objRoute.is_finished() and (objRoute.get_station_count() <= intI or objRoute.get_length() < objRoute.get_station(intI).fltEnd + 500.0):
			_nodMain.nodRailway.plan_step_now()
		if objRoute.get_station_count() <= intI:
			break
		if objRoute.get_station(intI).intBranch < 0:
			arrStations.append(objRoute.get_station(intI))
		intI += 1
	_expect(arrStations.size() == 2, "two main-line stations further on")
	var dicSeen := {}
	var intStop := 0
	if arrStations.size() == 2:
		nodJourney.arrPassengers.clear()
		nodJourney.arrParcels.clear()
		var objRegulars := Regulars.new()
		nodJourney.objRegulars = objRegulars
		if strOnly != "":
			Regulars.strOnly = strOnly
		for strStory: String in Regulars.dicStories:
			if strStory != strOnly and (strOnly != "" or SlowStories.DIC_STORIES.has(strStory)):
				objRegulars.dicAt[strStory] = Regulars._count(strStory)
		if intFrom > 0:
			objRegulars.dicAt[strOnly] = intFrom
		while intStop < INT_MOST_STOPS and Regulars.dicStories.keys().any(func(strStory: String) -> bool: return int(objRegulars.dicAt[strStory]) < Regulars._count(strStory)):
			await _stop(arrStations[intStop % 2], arrStations[(intStop + 1) % 2], dicSeen)
			intStop += 1
		_expect(objRegulars._all_over() and (strOnly == "" or int(objRegulars.dicAt[strOnly]) == Regulars._count(strOnly)), "every story is over after %d stops: %s" % [intStop, objRegulars.dicAt])
		# What comes after each: every one of them has to be possible.
		for strStory: String in Regulars.dicStories:
			if strStory == strOnly or strOnly == "" and not SlowStories.DIC_STORIES.has(strStory):
				await _after(strStory, arrStations[intStop % 2], arrStations[(intStop + 1) % 2], dicSeen)
				intStop += 1
	print("[regulars_check] scenes seen: %s" % ", ".join(dicSeen.keys()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(STR_TEST_PATH))
	GameSettings.intWorldSeed = dicSettings.seed
	GameSettings.intMountainType = dicSettings.type
	GameSettings.bolArrivalScene = dicSettings.arrival
	GameSettings.bolReturnToDriving = bool(dicSettings["return"])
	GameSettings.intLastSeason = dicSettings.season
	GameSettings.intTimeOfDay = dicSettings.time
	print("[regulars_check] %s" % ("all passed" if _intFailed == 0 else "%d FAILED" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


# ------------------------------------------------------------------ without a train

## Plays a stop: what's aboard gets off, the chapter happens. Returns the chapter.
static func _pretend_stop(objRegulars: Regulars, arrAboard: Array[Dictionary], bolSeats: bool, rngPick: RandomNumberGenerator) -> Dictionary:
	var dicChapter := objRegulars.begin_call(arrAboard, 0, true, bolSeats, bolSeats, rngPick)
	for dicItem: Dictionary in arrAboard:
		objRegulars.step_taken("off" if dicItem.has("name") else "unload", dicItem)
	arrAboard.clear()
	match str(dicChapter.get("what", "")):
		"load", "on":
			var dicLoad := Regulars.make_load(dicChapter)
			objRegulars.step_taken(str(dicChapter.what), dicLoad)
			arrAboard.append(dicLoad)
		"platform":
			objRegulars.finished()
	return dicChapter


## Every story from start to end, as a player with a long career would see them: a new season every 25 stops, any time
## of the day. Never more than one moves on at a stop, never too soon, and only in its season and at its hour.
func _check_order(bolSeats: bool) -> void:
	var objRegulars := Regulars.new()
	var rngPick := RandomNumberGenerator.new()
	rngPick.seed = 5
	var enmWas := GameSettings.enmSeason
	var fltWas := GameSettings.fltHourShown
	var arrAboard: Array[Dictionary] = []
	var intStops := 0
	var arrScenes: Array[String] = []
	var dicFrom := {} # Story -> the stop it began at; dicTo: ended.
	var dicTo := {}
	var intNone := 0
	var intWrong := 0
	while dicTo.size() < Regulars.dicStories.size() - (0 if bolSeats else 1) and intStops < 1500:
		# Saved and read back each time, as Continue does.
		var cfgFile := ConfigFile.new()
		cfgFile.set_value("a", "b", objRegulars.get_save())
		var cfgRead := ConfigFile.new()
		cfgRead.parse(cfgFile.encode_to_text())
		objRegulars = Regulars.new()
		objRegulars.restore(cfgRead.get_value("a", "b"))
		GameSettings.enmSeason = Seasons.to_season(floori(intStops / 25.0))
		GameSettings.fltHourShown = fposmod(float(intStops) * 0.37 + 8.0, 24.0)
		var dicBefore := objRegulars.dicAt.duplicate()
		var dicLastBefore := objRegulars.dicLast.duplicate()
		var bolArrives := not arrAboard.is_empty()
		var dicChapter := _pretend_stop(objRegulars, arrAboard, bolSeats, rngPick)
		var arrMoved: Array[String] = []
		for strStory: String in Regulars.dicStories:
			if int(objRegulars.dicAt[strStory]) > int(dicBefore[strStory]): # (Not those that start again.)
				arrMoved.append(strStory)
				if int(dicBefore[strStory]) == 0 and not dicFrom.has(strStory):
					dicFrom[strStory] = intStops
				if int(objRegulars.dicAt[strStory]) == Regulars._count(strStory) and not dicTo.has(strStory):
					dicTo[strStory] = intStops
		if arrMoved.size() > 1:
			intWrong += 1
		elif arrMoved.is_empty():
			intNone += 1
		elif not bolArrives:
			var intGap := objRegulars.intStops - int(dicLastBefore.get(arrMoved[0], -1000))
			var arrSeasons: Array = []
			if dicChapter.has("season"):
				arrSeasons = dicChapter.season if dicChapter.season is Array else [dicChapter.season]
			if intGap < Regulars._gap(dicChapter) or not arrSeasons.is_empty() and int(GameSettings.enmSeason) not in arrSeasons \
					or dicChapter.has("time") and str(dicChapter.time) != Regulars.time_of_day():
				intWrong += 1
				print("[regulars_check]      wrong at %d: %s, %d after its last, %s, %s" % [intStops, dicChapter, intGap, Seasons.ARR_NAMES[GameSettings.enmSeason], Regulars.time_of_day()])
		if not dicChapter.is_empty():
			arrScenes.append(str(dicChapter.scene))
		intStops += 1
	GameSettings.enmSeason = enmWas
	GameSettings.fltHourShown = fltWas
	var arrLong: Array[String] = []
	for strStory: String in dicTo:
		arrLong.append("%s %d to %d" % [strStory, dicFrom[strStory], dicTo[strStory]])
	var strSeats := "with seats" if bolSeats else "without"
	_expect(dicTo.size() >= Regulars.dicStories.size() - (0 if bolSeats else 1), "%s: every story ends, in %d stops (%d of them quiet): %s" % [strSeats, intStops, intNone, ", ".join(arrLong)])
	_expect(intWrong == 0, "%s: one story a stop, not too soon, in its season and at its hour (%d wrong)" % [strSeats, intWrong])
	_expect(arrScenes.has("set off") == bolSeats and arrScenes.has("away together") == bolSeats, "travelling themselves only with seats")
	# When all of them are over it starts again.
	for strStory: String in Regulars.dicStories:
		objRegulars.dicAt[strStory] = Regulars._count(strStory)
	arrAboard.clear()
	while objRegulars._all_over() and intStops < 1700:
		_pretend_stop(objRegulars, arrAboard, bolSeats, rngPick)
		intStops += 1
	_expect(not objRegulars._all_over(), "and it all starts again")


## A letter that went with an old journey is posted again; a save without stories starts at the beginning.
func _check_lost() -> void:
	var objRegulars := Regulars.new()
	objRegulars.dicAt["letters"] = 1
	var arrNone: Array[Dictionary] = []
	var dicNext := objRegulars._next_chapter("letters")
	_expect(dicNext.scene == "send letter" and int(dicNext.at) == 0, "a lost letter is sent again")
	objRegulars.dicAt["letters"] = 2
	objRegulars.dicAt["dog"] = 2
	_expect(str(objRegulars._next_chapter("dog").scene) == "found dog", "and the dog is found again")
	var dicPick := objRegulars.begin_call(arrNone, 0, false, false, true, RandomNumberGenerator.new())
	_expect(str(dicPick.get("what", "platform")) == "platform", "nothing goes aboard a full train")
	objRegulars.restore({})
	_expect(int(objRegulars.dicAt["letters"]) == 0, "an old save starts at the first chapter")


# ------------------------------------------------------------------ on the platform

func _after(strStory: String, objStation: RailStation, objNext: RailStation, dicSeen: Dictionary) -> void:
	var objRegulars := _nodMain.nodJourney.objRegulars
	for strOther: String in Regulars.dicStories:
		objRegulars.dicAt[strOther] = Regulars._count(strOther)
	Regulars.strAfterOnly = strStory
	await _stop(objStation, objNext, dicSeen)
	Regulars.strAfterOnly = ""
	var strAfter := str(Regulars._as_chapter(Regulars.dicStories[strStory].after).scene)
	_expect(dicSeen.has(strAfter), "\"%s\" came" % strAfter)


func _stop(objStation: RailStation, objNext: RailStation, dicSeen: Dictionary) -> void:
	var nodJourney := _nodMain.nodJourney
	var objRegulars := nodJourney.objRegulars
	var rngWho := RandomNumberGenerator.new()
	rngWho.seed = objStation.intIndex + dicSeen.size()
	nodJourney.arrPassengers.assign(nodJourney.arrPassengers.filter(func(dicItem: Dictionary) -> bool: return dicItem.has("story")))
	nodJourney.arrParcels.assign(nodJourney.arrParcels.filter(func(dicItem: Dictionary) -> bool: return dicItem.has("story")))
	for dicItem: Dictionary in nodJourney.arrPassengers + nodJourney.arrParcels:
		dicItem["to"] = objStation.intIndex
	var dicWaiting := nodJourney.waiting_at(objStation.intIndex)
	(dicWaiting.passengers as Array).clear()
	(dicWaiting.parcels as Array).clear()
	var bolSeats := nodJourney.intSeats > 0
	if bolSeats:
		for intP: int in 3:
			nodJourney.arrPassengers.append(_someone(rngWho, 0, objStation.intIndex, true))
			(dicWaiting.passengers as Array).append(_someone(rngWho, objStation.intIndex, objNext.intIndex, false))
	for intP: int in 1 if bolSeats else 4:
		nodJourney.arrParcels.append(Journey._parcel(rngWho, 0, objStation.intIndex))
		(dicWaiting.parcels as Array).append(Journey._parcel(rngWho, objStation.intIndex, objNext.intIndex))
	PassengerLook.give_looks(nodJourney.arrPassengers, 1)
	PassengerLook.give_looks(dicWaiting.passengers, 2)
	var dicBefore := objRegulars.dicAt.duplicate()
	_nodMain.nodTrain.objDrive.fltDistance = objStation.stop_at(1)
	_nodMain.nodTrain.objDrive.fltSpeed = 0.0
	await _wait_for_scene()
	var objScenes := _nodArrival._objRegular
	var objCrowd := _nodArrival._objCrowd
	var objCameras := _nodArrival._objCameras
	if objScenes == null:
		_expect(false, "a scene at %s" % objStation.strName)
		return
	var fltScene := 0.0
	var fltNearest := INF
	var strNearest := ""
	var intMostBubbles := 0
	var fltBubble := 0.0
	var fltUnseen := 0.0
	while _nodArrival.is_playing() and fltScene < 200.0:
		if (_strShots == "" or objScenes.objPlayer == null) and not objScenes.arrOn.is_empty() and not _dicReplayed.has(objScenes.arrOn[0]) and (_nodArrival._bolAllAboard or _dicReplayed.is_empty() and _nodArrival._objReplay.has_moment()):
			_dicReplayed[objScenes.arrOn[0]] = true
			await _replay(objScenes)
		await process_frame
		if objScenes.objPlayer != null and _nodArrival.is_playing():
			var intBubbles := 0
			for varWho: Variant in objScenes.objPlayer._dicWho.values():
				if is_instance_valid(varWho) and is_instance_valid((varWho as Walker)._sprIcon) and not (varWho as Walker)._sprIcon.is_queued_for_deletion():
					intBubbles += 1
					fltBubble += _nodArrival.get_process_delta_time()
					if not objCameras._arrWho.has(varWho):
						fltUnseen += _nodArrival.get_process_delta_time()
			intMostBubbles = maxi(intMostBubbles, intBubbles)
		fltScene += _nodArrival.get_process_delta_time()
		var arrAll := objCrowd.get_walkers()
		for intA: int in arrAll.size():
			for intB: int in intA:
				var objA := arrAll[intA]
				var objB := arrAll[intB]
				if not objA.visible or not objB.visible or objA.bolStraight or objB.bolStraight or objA.scale.x < 0.99 or objB.scale.x < 0.99:
					continue
				var fltApart := objA.vc2Place.distance_to(objB.vc2Place)
				if fltApart < fltNearest:
					fltNearest = fltApart
					strNearest = "%s %s and %s %s at %.1f s" % [objA.nodModel.name, objA.vc2Place, objB.nodModel.name, objB.vc2Place, _nodArrival._fltClock]
		if _strShots != "" and _is_ours(objCameras) and objCameras._fltUp > 1.0:
			var strKey := "%s_%d" % [objCameras.strShot, int(objCameras._fltUp / 1.7)]
			if not _dicShot.has(strKey + str(objScenes.arrOn)):
				_dicShot[strKey + str(objScenes.arrOn)] = true
				await _shoot(objCameras.strShot.replace(" ", "_"))
	if objScenes.objPlayer != null:
		_expect(intMostBubbles <= 1 and fltUnseen <= fltBubble * 0.25, "one bubble at a time (%d), filmed: %.1f of %.1f s missed (%s)" % [intMostBubbles, fltUnseen, fltBubble, ", ".join(objScenes.objPlayer.arrSaid)])
	var strAt := "%s at %s" % [", ".join(objScenes.arrOn), objStation.strName]
	_expect(not _nodArrival.is_playing() and fltScene * _nodArrival.fltPace < _nodArrival.fltLongest, "%s: ended in time (%.0f s)" % [strAt, fltScene * _nodArrival.fltPace])
	for strScene: String in objScenes.arrOn:
		dicSeen[strScene] = true
		_expect(objScenes.arrDone.has(strScene), "\"%s\" got to its end; views: %s" % [strScene, ", ".join(objCameras.arrShown)])
	_expect(fltNearest > FLT_TOUCH, "nobody walked through anyone (%.2f m: %s)" % [fltNearest, strNearest])
	_expect(objCrowd.intGaveUp == 0, "nobody got stuck (%d)" % objCrowd.intGaveUp)
	if not objScenes.arrOn.is_empty() and Regulars.strAfterOnly == "":
		_expect(objRegulars.dicAt != dicBefore, "the stories went on: %s" % objRegulars.dicAt)
	var dicSaved: Dictionary = SaveGame.read().get("regulars", {})
	_expect(dicSaved.get("at", {}) == objRegulars.dicAt, "and that is in the save")
	_nodMain.nodTrain.objDrive.fltSpeed = 6.0
	for intI: int in 40:
		await process_frame
		_nodMain.nodTrain.objDrive.fltSpeed = 6.0


## Plays the stop's story again, twice: it's what was filmed, the scene waits, and nothing is counted again.
func _replay(objScenes: RegularScenes) -> void:
	var objReplay := _nodArrival._objReplay
	var btnReplay := _nodArrival._pnlStation._btnReplay
	var strNames := ", ".join(objReplay.get_moments())
	_expect(objReplay.has_moment() and btnReplay.is_visible_in_tree() and not btnReplay.disabled, "Replay has \"%s\" of %s (%.1f s)" % [strNames, ", ".join(objScenes.arrOn), objReplay.get_length()])
	if not objReplay.has_moment():
		return
	var varBefore: Variant = _counts(objScenes)
	var strStates := ""
	for intTime: int in 2:
		btnReplay.pressed.emit()
		var fltPlayed := 0.0
		var intMost := 0
		var intShot := 0
		var bolWaits := true
		while _nodArrival.is_replaying() and fltPlayed < 100.0:
			await process_frame
			fltPlayed += _nodArrival.get_process_delta_time()
			bolWaits = bolWaits and (not _nodArrival.is_replaying() or not _nodArrival._nodCast.can_process() and not _nodArrival._nodCast.visible)
			var intShown := 0
			if objReplay._nodStage != null:
				for nodCopy: Node3D in objReplay._nodStage.get_children():
					intShown += int(nodCopy.visible)
			intMost = maxi(intMost, intShown)
			if _strShots != "" and intTime == 0 and fltPlayed > 1.5 + 2.0 * intShot:
				intShot += 1
				await _shoot("replay_" + _nodArrival._objCameras.strShot.replace(" ", "_"))
		strStates += "%.1f s with %d; " % [fltPlayed, intMost]
		_expect(absf(fltPlayed - objReplay.get_length()) < 0.5 and intMost > 1 and bolWaits, "played again: %.1f s, %d people and things" % [fltPlayed, intMost])
	_expect(varBefore == _counts(objScenes), "nothing counted twice (%s)" % strStates)
	_expect(_nodArrival._nodCast.visible and _nodArrival._nodCast.can_process() and _nodArrival.camPlatform.current, "and the scene goes on")


## Everything that a story or a step changes.
func _counts(objScenes: RegularScenes) -> Array:
	var nodJourney := _nodMain.nodJourney
	return [objScenes.arrDone.duplicate(), nodJourney.objRegulars.dicAt.duplicate(), nodJourney.arrPassengers.size(), nodJourney.arrParcels.size(),
			nodJourney.fltPoints, nodJourney.get_steps().size(), _nodArrival._intBusy, _nodArrival._fltClock, _nodArrival._objCrowd.get_walkers().size()]


## True when the view is of one of the stories' scenes.
func _is_ours(objCameras: ArrivalCameras) -> bool:
	for objWho: Walker in objCameras._arrWho:
		if is_instance_valid(objWho) and objWho.nodModel != null and objWho.nodModel.scene_file_path.get_file().get_basename() in Regulars.dicPeople:
			return true
	return false


static func _someone(rngWho: RandomNumberGenerator, intFrom: int, intTo: int, bolMet: bool) -> Dictionary:
	return {"from": intFrom, "to": intTo, "name": Folk.first_name(rngWho), "coat": rngWho.randi() % Folk.INT_COATS, "why": Folk.reason(rngWho), "met": bolMet}


func _wait_for_scene() -> void:
	var intStart := Time.get_ticks_msec()
	while not (_nodArrival.is_playing() and _nodArrival.camPlatform.current) and Time.get_ticks_msec() - intStart < 120000:
		await physics_frame


func _shoot(strName: String) -> void:
	root.disable_3d = false # (Drawn in software here: only what's looked at.)
	for intI: int in 2:
		await process_frame
	_intShots += 1
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [_strShots, _intShots, strName])
	root.disable_3d = true


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[regulars_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
