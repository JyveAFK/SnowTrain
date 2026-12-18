extends SceneTree
## Plans the railway line headless and checks it: grade and curve limits, cuttings and
## embankments, height against the snow line, that the levelled ground meets the bed and no
## trees grow on it, that the ground as the finest terrain cells draw it (a vertex every
## 2.67 m, triangles split as NoiseTerrain splits them) stays clear of the sleepers, how
## steep the cutting and embankment sides get, and drives a train along it (full power, then a brake to a stop).
## Exits 1 if a check fails.
## godot --headless --path . -s tools/route_check.gd [-- --km=30 --seed=1 --valley=4 --verbose --every=500]
## --mountains=N uses that type of mountains (GameSettings.ARR_MOUNTAINS, 0 to 3) and its
## planner valley preference (unless --valley is given); --world-seed=N sets the terrain seed
## (game/mountains.tres has 3). The title screen uses the same number for both seeds.

const FLT_MAX_GRADE := 0.035
const FLT_MIN_RADIUS := 280.0
## m between vertices in the finest terrain cells and the next two levels out (the next one
## also draws the edge of a finest cell that borders it).
const ARR_GRID: Array[float] = [4096.0 / 32.0 / 48.0, 4096.0 / 16.0 / 48.0, 4096.0 / 8.0 / 48.0]
const FLT_SLEEPER_END := 1.3 # m from the centre line.
const FLT_SLEEPER_BOTTOM := 0.3 # m above the bed.

var _intFailed := 0
var _bolVerbose := false
var _intEvery := 500


func _init() -> void:
	_run()


func _run() -> void:
	var fltKm := 30.0
	var intSeed := 1
	var fltValley := -1.0
	var intMountains := -1
	var intWorldSeed := -1
	for strArg: String in OS.get_cmdline_user_args():
		if strArg.begins_with("--km="):
			fltKm = float(strArg.trim_prefix("--km="))
		if strArg.begins_with("--every="):
			_intEvery = int(strArg.trim_prefix("--every="))
		if strArg == "--verbose":
			_bolVerbose = true
		if strArg.begins_with("--valley="):
			fltValley = float(strArg.trim_prefix("--valley="))
		if strArg.begins_with("--seed="):
			intSeed = int(strArg.trim_prefix("--seed="))
		if strArg.begins_with("--mountains="):
			intMountains = int(strArg.trim_prefix("--mountains="))
		if strArg.begins_with("--world-seed="):
			intWorldSeed = int(strArg.trim_prefix("--world-seed="))
	var resSettings: SnowMountainSettings = load("res://game/mountains.tres")
	if intMountains >= 0 or intWorldSeed >= 0:
		resSettings = resSettings.duplicate(true) as SnowMountainSettings
		GameSettings.configure_world(resSettings, intWorldSeed if intWorldSeed >= 0 else resSettings.seed, intMountains if intMountains >= 0 else 1)
	if fltValley < 0.0:
		fltValley = GameSettings.planner_valley_cost(intMountains if intMountains >= 0 else 1)
	print("[route_check] terrain seed %d, route seed %d, %s, valley preference %.1f" % [resSettings.seed, intSeed,
		GameSettings.ARR_MOUNTAIN_NAMES[intMountains if intMountains >= 0 else 1].get_slice(":", 0), fltValley])
	await resSettings.prepare()
	var objRoute := Railway.make_route(resSettings, intSeed, Vector2.ZERO, FLT_MAX_GRADE, FLT_MIN_RADIUS, fltValley)
	var intStart := Time.get_ticks_msec()
	var intNextKm := 5
	# A little past the end, so crossings near the end are finished (their bridges measured).
	while objRoute.get_length() < fltKm * 1000.0 + 500.0:
		objRoute.plan_step()
		if objRoute.get_length() >= float(intNextKm) * 1000.0:
			print("[route_check] planned %d km (%.1f s)" % [intNextKm, (Time.get_ticks_msec() - intStart) / 1000.0])
			intNextKm += 5
	objRoute.measure_spans()
	var fltTime := (Time.get_ticks_msec() - intStart) / 1000.0
	print("[route_check] %.0f km in %.1f s (%.1f ms per km)" % [fltKm, fltTime, fltTime * 1000.0 / fltKm])

	var fltLength := fltKm * 1000.0
	var fltMaxGrade := 0.0
	var fltMaxCurve := 0.0
	var fltMaxCut := 0.0
	var fltMaxFill := 0.0
	var fltBigEarthworks := 0.0
	var fltHugeEarthworks := 0.0
	var fltBelowSnow := 0.0
	var fltLow := INF
	var fltHigh := -INF
	var fltWorstGround := 0.0
	var arrWorstDrawn: Array[float] = [-INF, -INF, -INF]
	var arrBuried: Array[float] = [0.0, 0.0, 0.0]
	var fltSteepestSide := 0.0
	var intSideSamples := 0
	var intSteepSides := 0
	var fltSharpest := 0.0
	var intCreases := 0
	var intTrees := 0
	var fltS := 0.0
	var vc3Start := objRoute.sample_point(0.0)
	var fltFurthest := 0.0
	var fltTunnelled := 0.0
	while fltS < fltLength:
		fltMaxGrade = maxf(fltMaxGrade, absf(objRoute.grade_at(fltS)))
		fltMaxCurve = maxf(fltMaxCurve, absf(objRoute.curve_at(fltS)))
		if objRoute.tunnel_inside(fltS) >= 0.0:
			# In a tunnel the ground is left whole over the line (checked in _check_tunnels()).
			fltTunnelled += 10.0
			fltS += 10.0
			continue
		var fltCut := objRoute.cut_at(fltS)
		fltMaxCut = maxf(fltMaxCut, fltCut)
		fltMaxFill = maxf(fltMaxFill, -fltCut)
		if absf(fltCut) > 12.0:
			fltBigEarthworks += 10.0
		if absf(fltCut) > 25.0:
			fltHugeEarthworks += 10.0
		if _bolVerbose and int(fltS) % _intEvery == 0:
			print("  %5.1f km  bed %4.0f  cut %6.1f  grade %5.2f%%  curve %4.0f" % [fltS / 1000.0, objRoute.sample_point(fltS).y, fltCut, objRoute.grade_at(fltS) * 100.0, objRoute.curve_at(fltS) * 10000.0])
		var vc3P := objRoute.sample_point(fltS)
		fltLow = minf(fltLow, vc3P.y)
		fltHigh = maxf(fltHigh, vc3P.y)
		if vc3P.y < resSettings.snow_line:
			fltBelowSnow += 10.0
		fltFurthest = maxf(fltFurthest, Vector2(vc3P.x - vc3Start.x, vc3P.z - vc3Start.z).length())
		# The levelled ground right under the centre line, 2 m to the side and across the shoulder.
		var vc3Fwd := objRoute.sample_forward(fltS)
		var vc3Side := Vector3(-vc3Fwd.z, 0.0, vc3Fwd.x).normalized()
		var fltFlat := objRoute.fltFormationHalfWidth + objRoute.fltShoulderWidth - 0.5
		if objRoute.bridge_at(fltS) != null or _level_crossing_near(objRoute, fltS) != null:
			# On a bridge deck the ground falls away under it; over a level crossing the two
			# beds meet (both checked in _check_crossings()).
			fltS += 10.0
			continue
		for fltOff: float in [0.0, 2.0, -2.0, fltFlat, -fltFlat]:
			var vc3Q := vc3P + vc3Side * fltOff
			fltWorstGround = maxf(fltWorstGround, absf(resSettings.height(vc3Q.x, vc3Q.z) - (vc3P.y - objRoute.fltFormationDrop)))
			if resSettings.tree_moisture(vc3Q.x, vc3Q.z) > 0.0:
				intTrees += 1
		# The ground as the terrain cells draw it, at the sleeper ends.
		for intG: int in ARR_GRID.size():
			for fltOff: float in [FLT_SLEEPER_END, -FLT_SLEEPER_END]:
				var vc3Q := vc3P + vc3Side * fltOff
				var fltOver := _drawn_height(resSettings, vc3Q.x, vc3Q.z, ARR_GRID[intG]) - vc3P.y
				arrWorstDrawn[intG] = maxf(arrWorstDrawn[intG], fltOver)
				if fltOver > FLT_SLEEPER_BOTTOM:
					arrBuried[intG] += 5.0
		# The sides of the earthworks every 50 m, out to where the ground is natural again:
		# how steep (where steeper than the hillside was) and how sharp the bends in them are
		# (a sharp crease along a diagonal is what the grid draws as jagged teeth).
		if int(fltS) % 50 == 0:
			for fltDir: float in [1.0, -1.0]:
				var arrH: Array[float] = []
				var arrN: Array[float] = []
				var fltD := fltFlat - 2.0
				while fltD <= RailRoute.FLT_REACH + 2.0:
					var vc3A := vc3P + vc3Side * (fltD * fltDir)
					arrH.append(resSettings.height(vc3A.x, vc3A.z))
					arrN.append(resSettings.natural_height(vc3A.x, vc3A.z))
					fltD += 2.0
				for intK: int in range(1, arrH.size() - 1):
					if absf(arrH[intK] - arrN[intK]) < 0.5:
						continue
					intSideSamples += 1
					var fltRise := absf(arrH[intK + 1] - arrH[intK]) / 2.0
					if fltRise > absf(arrN[intK + 1] - arrN[intK]) / 2.0 + 0.02:
						fltSteepestSide = maxf(fltSteepestSide, fltRise)
						if fltRise > 1.0:
							intSteepSides += 1
					var fltCrease := absf(arrH[intK + 1] - 2.0 * arrH[intK] + arrH[intK - 1]) - absf(arrN[intK + 1] - 2.0 * arrN[intK] + arrN[intK - 1])
					fltSharpest = maxf(fltSharpest, fltCrease)
					if fltCrease > 0.5:
						intCreases += 1
		fltS += 10.0
	print("[route_check] length %.1f km, %.1f km from the start in a straight line" % [fltLength / 1000.0, fltFurthest / 1000.0])
	print("[route_check] bed %.0f m to %.0f m, %.0f%% below the snow line (%.0f m)" % [fltLow, fltHigh, fltBelowSnow * 100.0 / fltLength, resSettings.snow_line])
	print("[route_check] steepest grade %.2f%% (limit %.1f%%), tightest curve %.0f m radius (limit %.0f m)" % [fltMaxGrade * 100.0, FLT_MAX_GRADE * 100.0, 1.0 / maxf(fltMaxCurve, 0.00001), FLT_MIN_RADIUS])
	print("[route_check] %d tunnels, %.1f%% of the line in them" % [objRoute.get_tunnel_count(), fltTunnelled * 100.0 / fltLength])
	print("[route_check] outside tunnels: deepest cutting %.1f m, highest embankment %.1f m; %.1f%% of the line over 12 m, %.1f%% over 25 m" % [fltMaxCut, fltMaxFill, fltBigEarthworks * 100.0 / fltLength, fltHugeEarthworks * 100.0 / fltLength])
	print("[route_check] levelled ground off the bed by up to %.2f m; %d tree spots on the line" % [fltWorstGround, intTrees])
	for intG: int in ARR_GRID.size():
		print("[route_check] ground drawn with a vertex every %.1f m: up to %.2f m above the bed at the sleeper ends; over the sleeper bottoms (%.2f m) on %.2f%% of the line" % [
			ARR_GRID[intG], arrWorstDrawn[intG], FLT_SLEEPER_BOTTOM, arrBuried[intG] * 100.0 / fltLength])
	print("[route_check] earthwork sides: steepest %.2f rise per m across where steeper than the hillside was (limit %.2f, plus the hillside's own slope); %.1f%% of side samples over 1.0" % [
		fltSteepestSide, objRoute.fltSlopeSteepness, float(intSteepSides) * 100.0 / maxf(float(intSideSamples), 1.0)])
	print("[route_check] earthwork creases: sharpest bend %.2f m over 4 m beyond the hillside's own; %.2f%% of side samples over 0.5 m" % [
		fltSharpest, float(intCreases) * 100.0 / maxf(float(intSideSamples), 1.0)])
	_expect(fltMaxGrade <= FLT_MAX_GRADE + 0.0005, "grade within the limit")
	_expect(fltMaxCurve <= 1.0 / FLT_MIN_RADIUS + 0.00001, "curves within the limit")
	_expect(fltWorstGround < 0.05, "ground levelled under the track")
	_expect(arrBuried[0] == 0.0 and arrBuried[1] == 0.0, "drawn ground clear of the sleepers (finest two levels)")
	_expect(intTrees == 0, "no trees on the track")
	_expect(fltFurthest > fltLength * 0.3, "line goes somewhere (does not curl up)")
	_check_stations(objRoute, resSettings)
	_check_crossings(objRoute, resSettings, fltLength)
	_check_tunnels(objRoute, resSettings, fltLength)
	_drive(objRoute)
	print("[route_check] %s" % ["all checks passed" if _intFailed == 0 else "%d checks FAILED" % _intFailed])
	quit(1 if _intFailed > 0 else 0)


## Tunnels: the mountain left whole over the bore (the ground is the natural ground well
## inside, at least the bore's height plus a metre over the bed across its width), the
## approach cutting's floor levelled up to each portal, and no trodden band over them.
func _check_tunnels(objRoute: RailRoute, resSettings: SnowMountainSettings, fltLength: float) -> void:
	var intCount := 0
	var fltWorstNatural := 0.0
	var fltLeastCover := INF
	var fltWorstPortal := 0.0
	var fltWorstTrod := 0.0
	var fltLongest := 0.0
	var fltCrown := Tunnel.FLT_WALL_TOP + Tunnel.FLT_HALF_WIDTH
	for intI: int in objRoute.get_tunnel_count():
		var objTunnel := objRoute.get_tunnel(intI)
		if objTunnel.fltTo > fltLength:
			break
		intCount += 1
		fltLongest = maxf(fltLongest, objTunnel.get_length())
		var fltS := objTunnel.fltFrom
		while fltS <= objTunnel.fltTo:
			var vc3P := objRoute.sample_point(fltS)
			var vc3Fwd := objRoute.sample_forward(fltS)
			var vc3Side := Vector3(-vc3Fwd.z, 0.0, vc3Fwd.x).normalized()
			var fltIn := objTunnel.inside(fltS)
			if fltIn < 2.0:
				fltS += 5.0
				continue
			for fltOff: float in [0.0, Tunnel.FLT_HALF_WIDTH, -Tunnel.FLT_HALF_WIDTH]:
				var vc3Q := vc3P + vc3Side * fltOff
				var fltH := resSettings.height(vc3Q.x, vc3Q.z)
				# (Where a later stretch passes over the tunnel, its own levelling shapes the ground.)
				var vc4Over := objRoute.other_stretch_query(vc3Q.x, vc3Q.z, fltS)
				if fltIn > 10.0:
					# Past the steep face up from the portal, where no later stretch passes over.
					var fltNatural := resSettings.natural_height(vc3Q.x, vc3Q.z)
					var bolFaceDone := vc3P.y - objRoute.fltFormationDrop + fltIn * RailRoute.FLT_PORTAL_FACE >= fltNatural
					if vc4Over.x >= RailRoute.FLT_REACH and bolFaceDone:
						var fltOffNatural := absf(fltH - fltNatural)
						if fltOffNatural > 0.05 and _bolVerbose:
							var vc4Near := objRoute.track_query(vc3Q.x, vc3Q.z)
							print("  tunnel %d at %.0f m (%.0f m in): ground %.2f m off natural; nearest track %.1f m away at %.0f m" % [intI, fltS, fltIn, fltOffNatural, vc4Near.x, vc4Near.z])
						fltWorstNatural = maxf(fltWorstNatural, fltOffNatural)
					var fltCover := fltH - vc3P.y - fltCrown
					if fltCover < 1.0 and _bolVerbose:
						print("  tunnel %d at %.0f m: %.1f m of ground over the crown; other stretch %.0f m away at %.0f m, bed %.1f (tunnel bed %.1f)" % [
							intI, fltS, fltCover, vc4Over.x, vc4Over.z, vc4Over.y, vc3P.y])
					fltLeastCover = minf(fltLeastCover, fltCover)
				var fltTrod := objRoute.trodden(vc3Q.x, vc3Q.z) if vc4Over.x >= RailRoute.FLT_REACH else 0.0
				if fltTrod > 0.01 and _bolVerbose:
					var vc4Near := objRoute.track_query(vc3Q.x, vc3Q.z)
					print("  tunnel %d at %.0f m (%.0f m in): trodden %.2f; nearest track %.1f m away at %.0f m; other %.0f m away at %.0f m" % [intI, fltS, fltIn, fltTrod, vc4Near.x, vc4Near.z, vc4Over.x, vc4Over.z])
				fltWorstTrod = maxf(fltWorstTrod, fltTrod)
			fltS += 5.0
		for fltEnd: float in [objTunnel.fltFrom - 1.0, objTunnel.fltTo + 1.0]:
			var vc3P := objRoute.sample_point(fltEnd)
			fltWorstPortal = maxf(fltWorstPortal, absf(resSettings.height(vc3P.x, vc3P.z) - (vc3P.y - objRoute.fltFormationDrop)))
	print("[route_check] tunnels: %d, longest %.0f m; ground off natural over them %.2f m, least cover over the crown %.1f m, cutting floor at the portals off by %.2f m" % [
		intCount, fltLongest, fltWorstNatural, fltLeastCover if intCount > 0 else 0.0, fltWorstPortal])
	if intCount == 0:
		return
	_expect(fltWorstNatural < 0.05, "mountain left whole over the tunnels")
	_expect(fltLeastCover >= 1.0, "at least 1 m of ground over every tunnel's crown")
	_expect(fltWorstPortal < 0.05, "cutting floor levelled up to the portals")
	_expect(fltWorstTrod < 0.01, "no trodden band over tunnels")


## Stations: level and straight along the platform, the yard on the platform side levelled,
## no trees in it, and spaced as asked.
func _check_stations(objRoute: RailRoute, resSettings: SnowMountainSettings) -> void:
	var intCount := 0
	var fltWorstGrade := 0.0
	var fltWorstCurve := 0.0
	var fltWorstYard := 0.0
	var intYardTrees := 0
	var fltMinGap := INF
	var fltMaxGap := 0.0
	var fltLastEnd := -1.0
	for intI: int in objRoute.get_station_count():
		var objStation := objRoute.get_station(intI)
		if objStation.fltEnd + RailRoute.FLT_STATION_TAPER > objRoute.get_length():
			break
		intCount += 1
		if fltLastEnd >= 0.0:
			fltMinGap = minf(fltMinGap, objStation.fltStart - fltLastEnd)
			fltMaxGap = maxf(fltMaxGap, objStation.fltStart - fltLastEnd)
		fltLastEnd = objStation.fltEnd
		var fltS := objStation.fltStart
		var fltStationGrade := 0.0
		var fltStationYard := 0.0
		while fltS <= objStation.fltEnd:
			fltStationGrade = maxf(fltStationGrade, absf(objRoute.grade_at(fltS)))
			fltWorstCurve = maxf(fltWorstCurve, absf(objRoute.curve_at(fltS)))
			var vc3P := objRoute.sample_point(fltS)
			var vc3Fwd := objRoute.sample_forward(fltS)
			var vc3Right := Vector3(-vc3Fwd.z, 0.0, vc3Fwd.x).normalized() * float(objStation.intSide)
			var fltOff := 2.0
			while fltOff <= objRoute.fltYardWidth - 0.5:
				var vc3Q := vc3P + vc3Right * fltOff
				fltStationYard = maxf(fltStationYard, absf(resSettings.height(vc3Q.x, vc3Q.z) - (vc3P.y - objRoute.fltFormationDrop)))
				if resSettings.tree_moisture(vc3Q.x, vc3Q.z) > 0.0:
					intYardTrees += 1
				fltOff += 2.5
			fltS += 5.0
		fltWorstGrade = maxf(fltWorstGrade, fltStationGrade)
		fltWorstYard = maxf(fltWorstYard, fltStationYard)
		if _bolVerbose or intI < 12:
			print("  station %2d %-22s platform %7.0f to %7.0f m, %s side, bed %4.0f m, cut %5.1f m, yard off level %.2f m" % [intI, objStation.strName,
				objStation.fltStart, objStation.fltEnd, "right" if objStation.intSide > 0 else "left",
				objRoute.sample_point(objStation.get_middle()).y, objRoute.cut_at(objStation.get_middle()), fltStationYard])
	print("[route_check] %d stations; gaps between platforms %.1f to %.1f km; steepest grade along a platform %.3f%%, tightest curve %.0f m radius; yard off level by up to %.2f m; %d tree spots in yards" % [
		intCount, fltMinGap / 1000.0, fltMaxGap / 1000.0, fltWorstGrade * 100.0, 1.0 / maxf(fltWorstCurve, 0.00001), fltWorstYard, intYardTrees])
	_expect(intCount >= 2, "stations along the line")
	_expect(fltWorstGrade < 0.0005, "platforms level")
	_expect(fltWorstCurve <= 1.0 / 300.0 + 0.00001, "platforms straight or gently curved (300 m radius or more)")
	_expect(fltWorstYard < 0.05, "station yards levelled")
	_expect(intYardTrees == 0, "no trees in station yards")
	_expect(intCount < 2 or fltMinGap >= objRoute.fltStationSpacingMin - 1.0, "stations spaced out")


## Where the line crosses itself: each crossing level or a bridge with full clearance, the
## ground under each bridge deck below it, and nowhere the line runs along or close beside
## an earlier stretch without room for a wall between them.
func _check_crossings(objRoute: RailRoute, resSettings: SnowMountainSettings, fltLength: float) -> void:
	var intLevel := 0
	var intBridges := 0
	var intTight := 0
	var fltWorstLevel := 0.0
	var fltLowestBridge := INF
	var fltLongest := 0.0
	var fltDeckWorst := -INF
	for intI: int in objRoute.get_crossing_count():
		var objCross := objRoute.get_crossing(intI)
		var bolLevel := objCross.enmKind == RailCrossing.Kind.LEVEL
		if bolLevel:
			intLevel += 1
			fltWorstLevel = maxf(fltWorstLevel, objCross.get_clearance())
		else:
			intBridges += 1
			fltLowestBridge = minf(fltLowestBridge, objCross.get_clearance())
			fltLongest = maxf(fltLongest, objCross.fltSpanTo - objCross.fltSpanFrom)
			# Inside the deck ends (the ground rises to the bed at them).
			var fltDeckS := objCross.fltSpanFrom + 1.0
			while fltDeckS <= objCross.fltSpanTo - 1.0:
				var vc3Deck := objRoute.sample_point(fltDeckS)
				fltDeckWorst = maxf(fltDeckWorst, resSettings.height(vc3Deck.x, vc3Deck.z) - (vc3Deck.y - objRoute.fltFormationDrop))
				fltDeckS += 2.0
		if objCross.bolTight:
			intTight += 1
		print("  crossing %d: %s at %.0f m over the line at %.0f m, %.0f deg, %.2f m bed to bed%s" % [intI,
			"level" if bolLevel else "bridge %.0f to %.0f m (%.0f m)" % [objCross.fltSpanFrom, objCross.fltSpanTo, objCross.fltSpanTo - objCross.fltSpanFrom],
			objCross.fltNewAt, objCross.fltOldAt, rad_to_deg(objCross.fltAngle), objCross.get_clearance(), " TIGHT" if objCross.bolTight else ""])
	# Running along or beside old track: within reach of another stretch with no room for a
	# wall between the beds, away from any crossing.
	var fltClash := 0.0
	var fltFlat := objRoute.fltFormationHalfWidth + objRoute.fltShoulderWidth
	var fltS := 0.0
	var fltWorstMeet := 0.0
	while fltS < fltLength:
		var vc3P := objRoute.sample_point(fltS)
		if _level_crossing_near(objRoute, fltS) != null:
			var vc3Fwd := objRoute.sample_forward(fltS)
			var vc3Side := Vector3(-vc3Fwd.z, 0.0, vc3Fwd.x).normalized()
			for fltOff: float in [0.0, 2.0, -2.0]:
				var vc3Q := vc3P + vc3Side * fltOff
				fltWorstMeet = maxf(fltWorstMeet, absf(resSettings.height(vc3Q.x, vc3Q.z) - (vc3P.y - objRoute.fltFormationDrop)))
		var vc4B := objRoute.other_stretch_query(vc3P.x, vc3P.z, fltS)
		# Over or under a tunnel with plenty of ground between: not beside it.
		var bolBuried := absf(vc3P.y - vc4B.y) >= RailRoute.FLT_TUNNEL_COVER \
				and maxf(objRoute.tunnel_inside(fltS), objRoute.tunnel_inside(vc4B.z)) > RailRoute.FLT_TUNNEL_BURIED
		if vc4B.x < RailRoute.FLT_REACH and not bolBuried:
			var fltRoom := vc4B.x - fltFlat - objRoute.flat_half_width(vc4B)
			# Near a crossing the two beds are too close for a wall: that's the bridge or the
			# diamond (out to where the walls fit at that angle).
			var bolByCrossing := false
			for intI: int in objRoute.get_crossing_count():
				var objCross := objRoute.get_crossing(intI)
				var fltZone := (fltFlat * 2.0 + objCross.get_clearance() / RailRoute.FLT_WALL_STEEP + 2.0) / maxf(sin(objCross.fltAngle), 0.2) + 10.0
				if objCross.distance_from(fltS) < fltZone:
					bolByCrossing = true
			if not bolByCrossing and fltRoom < absf(vc3P.y - vc4B.y) / RailRoute.FLT_WALL_STEEP:
				fltClash += 10.0
				if _bolVerbose:
					print("  clash at %.0f m: %.1f m from the line at %.0f m, %.1f m bed to bed" % [fltS, vc4B.x, vc4B.z, vc3P.y - vc4B.y])
		fltS += 10.0
	print("[route_check] %d level crossings (out of level by up to %.2f m), %d bridges (lowest %.2f m bed to bed, longest %.0f m, ground up to %.2f m from the deck's levelled ground under them); %d tight; %.0f m of line beside earlier line with no room for a wall" % [
		intLevel, fltWorstLevel, intBridges, fltLowestBridge if intBridges > 0 else 0.0, fltLongest, fltDeckWorst if intBridges > 0 else 0.0, intTight, fltClash])
	print("[route_check] ground over level crossings off the bed by up to %.2f m" % fltWorstMeet)
	_expect(intTight == 0 and fltWorstLevel <= RailCrossing.FLT_LEVEL_TOLERANCE, "crossings level or bridged with full clearance")
	_expect(fltWorstMeet <= RailCrossing.FLT_LEVEL_TOLERANCE, "ground over level crossings nearly level")
	_expect(intBridges == 0 or fltDeckWorst < 0.05, "ground clear under the bridge decks")
	_expect(fltClash == 0.0, "line never runs along or close beside earlier line")


## The level crossing whose boards cover fltS (m along the line), or null.
func _level_crossing_near(objRoute: RailRoute, fltS: float) -> RailCrossing:
	var fltFlat := objRoute.fltFormationHalfWidth + objRoute.fltShoulderWidth
	for intI: int in objRoute.get_crossing_count():
		var objCross := objRoute.get_crossing(intI)
		if objCross.enmKind == RailCrossing.Kind.LEVEL and objCross.distance_from(fltS) < fltFlat / maxf(sin(objCross.fltAngle), 0.2) + 5.0:
			return objCross
	return null


## Ground height as NoiseTerrain cells draw it: vertices every fltGrid metres on
## the world grid, each square split from its (+x, z) corner to its (x, +z) corner.
func _drawn_height(resSettings: SnowMountainSettings, fltX: float, fltZ: float, fltGrid: float) -> float:
	var fltGx := fltX / fltGrid
	var fltGz := fltZ / fltGrid
	var fltX0 := floorf(fltGx)
	var fltZ0 := floorf(fltGz)
	var fltFx := fltGx - fltX0
	var fltFz := fltGz - fltZ0
	var fltH10 := resSettings.height((fltX0 + 1.0) * fltGrid, fltZ0 * fltGrid)
	var fltH01 := resSettings.height(fltX0 * fltGrid, (fltZ0 + 1.0) * fltGrid)
	if fltFx + fltFz <= 1.0:
		var fltH00 := resSettings.height(fltX0 * fltGrid, fltZ0 * fltGrid)
		return fltH00 + fltFx * (fltH10 - fltH00) + fltFz * (fltH01 - fltH00)
	var fltH11 := resSettings.height((fltX0 + 1.0) * fltGrid, (fltZ0 + 1.0) * fltGrid)
	return fltH11 + (1.0 - fltFx) * (fltH01 - fltH11) + (1.0 - fltFz) * (fltH10 - fltH11)


## Full power from a stand for 6 minutes, then brake to a stop; the same sums as Train.
func _drive(objRoute: RailRoute) -> void:
	var objDrive := TrainDrive.new()
	objDrive.fltDistance = 200.0
	objDrive.fltLever = 1.0
	var fltTop := 0.0
	var fltSlowestClimb := INF
	for intStep: int in 6 * 60 * 30:
		objDrive.step(1.0 / 30.0, objRoute.grade_at(objDrive.fltDistance))
		fltTop = maxf(fltTop, objDrive.fltSpeed)
		if intStep > 60 * 30 and objRoute.grade_at(objDrive.fltDistance) > 0.03:
			fltSlowestClimb = minf(fltSlowestClimb, objDrive.fltSpeed)
	var fltAt := objDrive.fltDistance
	objDrive.fltLever = -1.0
	var fltTime := 0.0
	while objDrive.fltSpeed > 0.0 and fltTime < 300.0:
		objDrive.step(1.0 / 30.0, objRoute.grade_at(objDrive.fltDistance))
		fltTime += 1.0 / 30.0
	print("[route_check] drive: %.1f km in 6 min, top %.0f km/h (limit %.0f), slowest on a steep climb %.0f km/h, stopped in %.0f s over %.0f m" % [
		fltAt / 1000.0, fltTop * 3.6, objDrive.fltSpeedLimit * 3.6, fltSlowestClimb * 3.6 if fltSlowestClimb < INF else 0.0, fltTime, objDrive.fltDistance - fltAt])
	_expect(fltTop <= objDrive.fltSpeedLimit + 0.6, "keeps to the speed limit")
	_expect(fltSlowestClimb == INF or fltSlowestClimb > 5.0, "climbs the steepest grades")
	_expect(fltTime < 120.0 and objDrive.fltSpeed == 0.0, "brakes to a stop")


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[route_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
