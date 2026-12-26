extends SceneTree
## Checks the seasons headless: the date gives the first and each new journey the next, round
## and round; a saved journey keeps its own; the day is as long as the season's and every time of
## day still turns up in it; the land is the same all year; bad weather comes about as often as
## the season says; the broadleaf trees keep off the line, the ice and the conifers, and
## the conifers off the ice; every seasonal parcel and decoration has a model; and in the
## main scene the season reaches the ground, the trees and the snow on the models. Uses files of
## its own. Exits 1 on a failure.
## godot --headless --path . -s tools/season_check.gd [-- --seed=3]

const STR_TEST_PATH := "user://season_check_journey.cfg"

var _intFailed := 0


func _init() -> void:
	SaveGame.strPath = STR_TEST_PATH
	Career.bolEnabled = false
	_run()


func _run() -> void:
	var intSeed := 3
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
	GameSettings.setup()
	await process_frame # (Nothing enters the tree before the first frame.)
	_check_cycle()
	_check_days()
	_check_weather()
	_check_props()
	await _check_land(intSeed)
	await _check_scene(intSeed)
	SaveGame.clear()
	print("[season_check] %s" % ["all checks passed" if _intFailed == 0 else "%d checks FAILED" % _intFailed])
	quit(1 if _intFailed > 0 else 0)


func _check_cycle() -> void:
	var arrWant: Array[int] = [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 0]
	for intMonth: int in range(1, 13):
		_expect_quiet(Seasons.from_month(intMonth) == arrWant[intMonth - 1], "month %d gives the right season" % intMonth)
	GameSettings.intLastSeason = -1
	_expect(GameSettings.next_season() == Seasons.from_date(), "the first journey is in the season outside (%s)" % Seasons.ARR_NAMES[Seasons.from_date()])
	GameSettings.intLastSeason = Seasons.Season.SUMMER
	var strOrder := ""
	for intI: int in 5:
		GameSettings.intLastSeason = GameSettings.next_season()
		strOrder += Seasons.ARR_NAMES[GameSettings.intLastSeason] + " "
	_expect(strOrder == "Autumn Winter Spring Summer Autumn ", "each new journey brings the next: %s" % strOrder)
	GameSettings.continue_season({"season": Seasons.Season.SPRING})
	_expect(GameSettings.enmSeason == Seasons.Season.SPRING and GameSettings.next_season() == Seasons.Season.SUMMER, "a saved journey keeps its season")
	_expect(GameSettings.season_of({}) == Seasons.from_date(), "an older saved journey takes the season outside")


func _check_days() -> void:
	for intSeason: int in Seasons.ARR_NAMES.size():
		GameSettings.enmSeason = Seasons.to_season(intSeason)
		var strName := Seasons.ARR_NAMES[intSeason]
		var fltLight := 0.0
		var fltJump := 0.0
		var dicWas := GameSettings.time_at_hour(23.99)
		for intI: int in 24 * 60:
			var dicNow := GameSettings.time_at_hour(float(intI) / 60.0)
			var vc3Sun: Vector3 = dicNow.sun
			var vc3Was: Vector3 = dicWas.sun
			fltJump = maxf(fltJump, maxf(absf(vc3Sun.x - vc3Was.x), absf(wrapf(vc3Sun.y - vc3Was.y, -180.0, 180.0))))
			fltJump = maxf(fltJump, absf(float(dicNow.energy) - float(dicWas.energy)) * 10.0)
			if float(dicNow.lights) < 0.5:
				fltLight += 1.0 / 60.0
			dicWas = dicNow
		_expect(fltJump < 3.0, "%s: the light changes smoothly round the clock (most in a minute: %.2f)" % [strName, fltJump])
		for intTime: int in GameSettings.ARR_TIMES.size():
			var fltHour := GameSettings.start_hour(intTime)
			var dicAt := GameSettings.time_at_hour(fltHour)
			_expect_quiet(absf(float(dicAt.energy) - float(GameSettings.ARR_TIMES[intTime].energy)) < 0.001, "%s: preset %d comes at %.1f h" % [strName, intTime, fltHour])
			_expect_quiet(absf(GameSettings.clock_of_look(GameSettings.look_of_clock(fltHour)) - fltHour) < 0.001, "%s: hours map there and back" % strName)
		print("[season_check] %s: about %.1f hours of daylight, golden hour at %.1f" % [strName, fltLight, GameSettings.start_hour(2)])
	GameSettings.enmSeason = Seasons.Season.WINTER


func _check_weather() -> void:
	var nodWeather := Weather.new()
	root.add_child(nodWeather)
	for intSeason: int in Seasons.ARR_NAMES.size():
		var fltShare := float(Seasons.look(Seasons.to_season(intSeason)).wet_share)
		var intBad := 0
		var intCount := 0
		for intSeedNow: int in 20:
			nodWeather._nseSpells.seed = intSeedNow
			for intI: int in 1000:
				intCount += 1
				if nodWeather.wetness_at(float(intI) * 10.0, fltShare) > 0.1:
					intBad += 1
		var fltGot := float(intBad) / float(intCount)
		_expect(absf(fltGot - fltShare) < 0.07, "%s: bad weather %.0f%% of the time (asked for %.0f%%)" % [Seasons.ARR_NAMES[intSeason], fltGot * 100.0, fltShare * 100.0])
	nodWeather.queue_free()


## Every seasonal parcel and decoration has a model, and parcels are the season's about as often
## as SeasonProps says.
func _check_props() -> void:
	for intSeason: int in Seasons.ARR_NAMES.size():
		GameSettings.enmSeason = Seasons.to_season(intSeason)
		var dicCargo: Dictionary = SeasonProps.DIC_CARGO[intSeason]
		var dicDecor := SeasonProps.decor()
		var arrIds: Array = dicCargo.values() + dicDecor.platform + dicDecor.yard + [dicDecor.garland, dicDecor.square]
		var intModels := 0
		for strId: String in arrIds:
			var nodModel := SeasonProps.make(strId)
			if nodModel != null:
				intModels += 1
				nodModel.free()
		var rngRoll := RandomNumberGenerator.new()
		var intOurs := 0
		for intI: int in 4000:
			var strKind := SeasonProps.parcel_kind(rngRoll.randi(), Journey.ARR_PARCEL_KINDS)
			if dicCargo.has(strKind):
				intOurs += 1
			_expect_quiet((SeasonProps.parcel_id({"kind": strKind}) != Station.STR_PARCEL) == dicCargo.has(strKind), "%s has the right model" % strKind)
		_expect(intModels == arrIds.size(), "%s: %d of %d seasonal models" % [Seasons.ARR_NAMES[intSeason], intModels, arrIds.size()])
		_expect(absf(float(intOurs) / 4000.0 - SeasonProps.FLT_CARGO_SHARE) < 0.04, "%s: %.0f%% of parcels are the season's" % [Seasons.ARR_NAMES[intSeason], float(intOurs) / 40.0])
	GameSettings.enmSeason = Seasons.Season.WINTER


func _world(intSeed: int, enmSeason: Seasons.Season) -> SnowMountainSettings:
	var resWorld := (load("res://game/mountains.tres") as SnowMountainSettings).duplicate(true) as SnowMountainSettings
	GameSettings.enmSeason = enmSeason
	GameSettings.configure_world(resWorld, intSeed, 1)
	return resWorld


func _check_land(intSeed: int) -> void:
	var arrLines: Array[PackedVector3Array] = []
	var arrTrees: Array[Array] = []
	for enmSeason: Seasons.Season in [Seasons.Season.WINTER, Seasons.Season.SUMMER]:
		var resWorld := _world(intSeed, enmSeason)
		await resWorld.prepare()
		var objRoute := Railway.make_line(resWorld, RailLine.Shape.ENDLESS, intSeed, Vector2.ZERO, 0.035, 280.0, 4.0).objRoute
		while objRoute.get_length() < 6000.0:
			objRoute.plan_step()
		var arrPoints := PackedVector3Array()
		for intI: int in 60:
			arrPoints.append(objRoute.sample_point(float(intI) * 100.0))
		arrLines.append(arrPoints)
		var arrFound: Array[Dictionary] = []
		for intI: int in 8:
			var vc3P := objRoute.sample_point(400.0 + 600.0 * float(intI))
			arrFound.append_array(Broadleaf.scatter(resWorld.thread_copy() as SnowMountainSettings, Rect2(vc3P.x - 200.0, vc3P.z - 200.0, 400.0, 400.0)))
		arrTrees.append(arrFound)
		var bolClear := true
		for dicTree: Dictionary in arrFound:
			var vc3At: Vector3 = dicTree.at
			bolClear = bolClear and objRoute.track_query(vc3At.x, vc3At.z).x > 5.0 and resWorld.pond_amount(vc3At.x, vc3At.z, resWorld.valley_side(vc3At.x, vc3At.z)) <= 0.0
		_expect(bolClear and not arrFound.is_empty(), "%s: %d broadleaf trees by the line, none on it or in a pond" % [Seasons.ARR_NAMES[enmSeason], arrFound.size()])
		var intPond := 0
		var intWet := 0
		for intX: int in range(-3000, 3000, 60):
			for intZ: int in range(-3000, 3000, 60):
				if resWorld.pond_amount(intX, intZ, resWorld.valley_side(intX, intZ)) > 0.0:
					intPond += 1
					intWet += 1 if resWorld.tree_moisture(intX, intZ) > 0.42 else 0
		_expect(intPond > 0 and intWet == 0, "%s: no conifers in the lakes (%d places)" % [Seasons.ARR_NAMES[enmSeason], intPond])
	_expect(arrLines[0] == arrLines[1], "the same line in winter and summer")
	_expect(arrTrees[0] == arrTrees[1], "the same broadleaf trees in winter and summer")
	GameSettings.enmSeason = Seasons.Season.WINTER


func _check_scene(intSeed: int) -> void:
	SaveGame.clear()
	GameSettings.intWorldSeed = intSeed
	GameSettings.intMountainType = 1
	for intLast: int in [Seasons.Season.WINTER, Seasons.Season.AUTUMN]: # A spring journey, then a winter one.
		GameSettings.intLastSeason = intLast
		GameSettings.bolContinue = false
		var nodMain: SnowTrainMain = load("res://game/main.tscn").instantiate()
		root.add_child(nodMain)
		var strName := Seasons.ARR_NAMES[GameSettings.enmSeason]
		_expect(int(GameSettings.enmSeason) == (intLast + 1) % 4, "a new journey after %s is in %s" % [Seasons.ARR_NAMES[intLast], strName])
		GameSettings.intLastSeason = GameSettings.enmSeason
		var matGround := nodMain.nodTerrain.terrain_material as ShaderMaterial
		_expect(is_equal_approx(float(matGround.get_shader_parameter("season_lift")), float(Seasons.look(GameSettings.enmSeason).snow_lift)), "%s: the ground's snow line" % strName)
		_expect(nodMain.nodTerrain.tree_mix.size() == 2 and nodMain.nodTerrain.tree_mix[0].mesh == Undergrowth.mesh_of(Undergrowth.Kind.YOUNG, GameSettings.enmSeason), "%s: young firs and bushes in the woods" % strName)
		var intFrames := 0
		while intFrames < 3000 and not (nodMain.nodTrain.visible and SaveGame.exists()):
			await physics_frame
			intFrames += 1
		_expect(int(SaveGame.read().get("season", -1)) == int(GameSettings.enmSeason), "%s: kept in the saved journey" % strName)
		var intSnowy := 0
		var intShown := 0
		for nodMesh: Node in nodMain.find_children("*snow*", "MeshInstance3D", true, false):
			intSnowy += 1
			if (nodMesh as MeshInstance3D).visible:
				intShown += 1
		_expect(intSnowy > 0 and intShown == (intSnowy if GameSettings.enmSeason == Seasons.Season.WINTER else 0), "%s: snow on %d of %d snowy parts of the train and station" % [strName, intShown, intSnowy])
		nodMain.queue_free()
		await process_frame
		await process_frame


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[season_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1


func _expect_quiet(bolOk: bool, strWhat: String) -> void:
	if not bolOk:
		_expect(false, strWhat)
