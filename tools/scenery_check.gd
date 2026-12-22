extends SceneTree
## Checks the farmland and the buildings over a stretch of line, for several seeds: the same
## seed gives the same sites, trees keep off buildings and fields, no building stands on the
## track, big stations get their clock tower, and every building id has a model. Prints how
## much farmland there is and how many buildings stand near and far. Exits 1 on a failure.
## godot --headless --path . -s tools/scenery_check.gd [-- --km=12 --seeds=1,2,3 --mountains=1]

var _intFailed := 0
var _intBig := 0
var _intFarmSeeds := 0


func _init() -> void:
	SaveGame.bolEnabled = false # Never touch your saved journey.
	Career.bolEnabled = false # The whole train.
	_run()


func _run() -> void:
	var fltKm := 12.0
	var arrSeeds: Array[int] = [1, 2, 3, 4]
	var intMountains := 1
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--km="):
			fltKm = float(strArg.trim_prefix("--km="))
		if strArg.begins_with("--mountains="):
			intMountains = int(strArg.trim_prefix("--mountains="))
		if strArg.begins_with("--seeds="):
			arrSeeds.clear()
			for strSeed: String in strArg.trim_prefix("--seeds=").split(","):
				arrSeeds.append(int(strSeed))
	for strId: String in [BuildingSites.STR_COTTAGE, BuildingSites.STR_HOUSE, BuildingSites.STR_FARMHOUSE, BuildingSites.STR_BARN,
			BuildingSites.STR_SHED, BuildingSites.STR_SILO, BuildingSites.STR_CHAPEL, BuildingSites.STR_CLOCK_TOWER]:
		var nodModel := ModelOverride.instantiate(strId)
		_expect(nodModel != null, "model for %s" % strId)
		if nodModel != null:
			nodModel.free()
	for intSeed: int in arrSeeds:
		await _check_seed(intSeed, intMountains, fltKm)
	print("[scenery_check] %d of %d seeds have farmland by the line, %d big stations" % [_intFarmSeeds, arrSeeds.size(), _intBig])
	print("[scenery_check] %s" % ["all checks passed" if _intFailed == 0 else "%d checks FAILED" % _intFailed])
	quit(1 if _intFailed > 0 else 0)


func _world(intSeed: int, intMountains: int) -> SnowMountainSettings:
	var resWorld := (load("res://game/mountains.tres") as SnowMountainSettings).duplicate(true) as SnowMountainSettings
	GameSettings.configure_world(resWorld, intSeed, intMountains)
	return resWorld


func _check_seed(intSeed: int, intMountains: int, fltKm: float) -> void:
	var resWorld := _world(intSeed, intMountains)
	await resWorld.prepare()
	var objRoute := Railway.make_route(resWorld, intSeed, Vector2.ZERO, 0.035, 280.0, GameSettings.planner_valley_cost(intMountains))
	while objRoute.get_length() < fltKm * 1000.0:
		objRoute.plan_step()
	# Farmland within 600 m of the line.
	var intPoints := 0
	var intFarm := 0
	var intSnowy := 0
	var intFieldTrees := 0
	var fltS := 0.0
	while fltS < objRoute.get_length():
		var vc3P := objRoute.sample_point(fltS)
		var vc3F := objRoute.sample_forward(fltS)
		for fltOut: float in [-600.0, -350.0, -200.0, -100.0, -45.0, 45.0, 100.0, 200.0, 350.0, 600.0]:
			var fltX := vc3P.x - vc3F.z * fltOut
			var fltZ := vc3P.z + vc3F.x * fltOut
			intPoints += 1
			var vc4Field := resWorld.objFarmland.sample(fltX, fltZ)
			if vc4Field.x < 0.0:
				continue
			intFarm += 1
			if resWorld.natural_height(fltX, fltZ) > resWorld.snow_line_at(fltX, fltZ):
				intSnowy += 1
			if int(vc4Field.x) != Farmland.Kind.WOOD and vc4Field.y > Farmland.FLT_TREE_STRIP and resWorld.tree_moisture(fltX, fltZ) > 0.46:
				intFieldTrees += 1
		fltS += 50.0
	var fltFarm := float(intFarm) / float(intPoints)
	if fltFarm > 0.02:
		_intFarmSeeds += 1
	_expect(intFieldTrees == 0, "no trees out in the fields")
	# Big stations.
	for intI: int in objRoute.get_station_count():
		var objStation := objRoute.get_station(intI)
		if RailStation.is_big(intSeed, intI) and objRoute.get_length() >= BuildingSites.village_ready_at(objStation):
			resWorld.objSites.add_village(objRoute, objStation)
			_intBig += 1
			var arrItems: Array = resWorld.objSites.get_village(intI).items
			_expect(arrItems[0].id == BuildingSites.STR_CLOCK_TOWER, "clock tower at %s" % objStation.strName)
			for dicItem: Dictionary in arrItems:
				_expect_quiet(objRoute.track_query(dicItem.at.x, dicItem.at.y).x > BuildingSites.FLT_TRACK_ROOM, "village building clear of the track")
	# The scattered sites near the line, drawn the way the game draws them.
	var nodBuildings := Buildings.new()
	root.add_child(nodBuildings)
	var dicSites := {}
	var arrBands: Array[int] = [0, 0, 0]
	fltS = 0.0
	while fltS < objRoute.get_length():
		var vc3P := objRoute.sample_point(fltS)
		var vc2iMid := BuildingSites.cell_at(vc3P.x, vc3P.z)
		for intZ: int in range(-3, 4):
			for intX: int in range(-3, 4):
				dicSites[vc2iMid + Vector2i(intX, intZ)] = true
		fltS += 200.0
	nodBuildings.resWorld = resWorld
	nodBuildings.objRoute = objRoute
	nodBuildings._intStations = 0
	var intSites := 0
	for vc2iCell: Vector2i in dicSites:
		var dicSite := resWorld.objSites.get_site(vc2iCell)
		if dicSite.is_empty() or not nodBuildings._clear_of_line(vc2iCell, dicSite):
			continue
		intSites += 1
		var fltD := INF
		fltS = 0.0
		while fltS < objRoute.get_length():
			var vc3P := objRoute.sample_point(fltS)
			fltD = minf(fltD, dicSite.at.distance_to(Vector2(vc3P.x, vc3P.z)))
			fltS += 50.0
		arrBands[0 if fltD < 150.0 else (1 if fltD < 500.0 else 2)] += 1
		for dicItem: Dictionary in dicSite.items:
			_expect_quiet(resWorld.tree_moisture(dicItem.at.x, dicItem.at.y) <= 0.46, "no trees in a building")
			_expect_quiet(BuildingSites.cell_at(dicItem.at.x, dicItem.at.y) == vc2iCell, "a site keeps to its own square")
	# The whole start of the line put up at once, on the main thread.
	var vc3Start := objRoute.sample_point(600.0)
	var intStart := Time.get_ticks_usec()
	nodBuildings.show_around(resWorld, objRoute, Vector2(vc3Start.x, vc3Start.z), 3500.0)
	var intBuildings := nodBuildings.get_building_count()
	var fltMs := float(Time.get_ticks_usec() - intStart) / 1000.0
	nodBuildings.queue_free()
	# Asked again in another order, with no line planned: the same sites.
	var resAgain := _world(intSeed, intMountains)
	await resAgain.prepare()
	var arrCells: Array = dicSites.keys()
	arrCells.reverse()
	var bolSame := true
	for vc2iCell: Vector2i in arrCells:
		bolSame = bolSame and resAgain.objSites.get_site(vc2iCell) == resWorld.objSites.get_site(vc2iCell)
	_expect(bolSame, "same seed, same buildings")
	print("[scenery_check] seed %d: farmland on %.0f%% of the ground within 600 m (%.0f%% of it snowy); %d sites: %d within 150 m of the line, %d to 500 m, %d further; %d buildings drawn at the start in %.0f ms" % [
		intSeed, fltFarm * 100.0, float(intSnowy) * 100.0 / maxf(float(intFarm), 1.0), intSites, arrBands[0], arrBands[1], arrBands[2], intBuildings, fltMs])


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[scenery_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1


## For checks made many times: only says so when one fails.
func _expect_quiet(bolOk: bool, strWhat: String) -> void:
	if not bolOk:
		_expect(false, strWhat)
