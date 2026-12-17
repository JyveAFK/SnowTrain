extends SceneTree
## Plans the railway line headless and checks it: grade and curve limits, cuttings and
## embankments, height against the snow line, that the levelled ground meets the bed and no
## trees grow on it, and drives a train along it (full power, then a brake to a stop).
## Exits 1 if a check fails.
## godot --headless --path . -s tools/route_check.gd [-- --km=30 --seed=1 --valley=4 --verbose --every=500]
## --mountains=N uses that type of mountains (GameSettings.ARR_MOUNTAINS, 0 to 3) and its
## planner valley preference (unless --valley is given); --world-seed=N sets the terrain seed
## (game/mountains.tres has 3). The title screen uses the same number for both seeds.

const FLT_MAX_GRADE := 0.035
const FLT_MIN_RADIUS := 280.0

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
	while objRoute.get_length() < fltKm * 1000.0:
		objRoute.plan_step()
		if objRoute.get_length() >= float(intNextKm) * 1000.0:
			print("[route_check] planned %d km (%.1f s)" % [intNextKm, (Time.get_ticks_msec() - intStart) / 1000.0])
			intNextKm += 5
	var fltTime := (Time.get_ticks_msec() - intStart) / 1000.0
	print("[route_check] %.0f km in %.1f s (%.1f ms per km)" % [fltKm, fltTime, fltTime * 1000.0 / fltKm])

	var fltLength := objRoute.get_length()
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
	var intTrees := 0
	var fltS := 0.0
	var vc3Start := objRoute.sample_point(0.0)
	var fltFurthest := 0.0
	while fltS < fltLength:
		fltMaxGrade = maxf(fltMaxGrade, absf(objRoute.grade_at(fltS)))
		fltMaxCurve = maxf(fltMaxCurve, absf(objRoute.curve_at(fltS)))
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
		# The levelled ground right under the centre line and 2 m to the side.
		var vc3Fwd := objRoute.sample_forward(fltS)
		var vc3Side := Vector3(-vc3Fwd.z, 0.0, vc3Fwd.x).normalized()
		for fltOff: float in [0.0, 2.0, -2.0]:
			var vc3Q := vc3P + vc3Side * fltOff
			fltWorstGround = maxf(fltWorstGround, absf(resSettings.height(vc3Q.x, vc3Q.z) - (vc3P.y - 0.05)))
			if resSettings.tree_moisture(vc3Q.x, vc3Q.z) > 0.0:
				intTrees += 1
		fltS += 10.0
	print("[route_check] length %.1f km, %.1f km from the start in a straight line" % [fltLength / 1000.0, fltFurthest / 1000.0])
	print("[route_check] bed %.0f m to %.0f m, %.0f%% below the snow line (%.0f m)" % [fltLow, fltHigh, fltBelowSnow * 100.0 / fltLength, resSettings.snow_line])
	print("[route_check] steepest grade %.2f%% (limit %.1f%%), tightest curve %.0f m radius (limit %.0f m)" % [fltMaxGrade * 100.0, FLT_MAX_GRADE * 100.0, 1.0 / maxf(fltMaxCurve, 0.00001), FLT_MIN_RADIUS])
	print("[route_check] deepest cutting %.1f m, highest embankment %.1f m; %.1f%% of the line over 12 m, %.1f%% over 25 m" % [fltMaxCut, fltMaxFill, fltBigEarthworks * 100.0 / fltLength, fltHugeEarthworks * 100.0 / fltLength])
	print("[route_check] levelled ground off the bed by up to %.2f m; %d tree spots on the line" % [fltWorstGround, intTrees])
	_expect(fltMaxGrade <= FLT_MAX_GRADE + 0.0005, "grade within the limit")
	_expect(fltMaxCurve <= 1.0 / FLT_MIN_RADIUS + 0.00001, "curves within the limit")
	_expect(fltWorstGround < 0.05, "ground levelled under the track")
	_expect(intTrees == 0, "no trees on the track")
	_expect(fltFurthest > fltLength * 0.3, "line goes somewhere (does not curl up)")
	_drive(objRoute)
	print("[route_check] %s" % ["all checks passed" if _intFailed == 0 else "%d checks FAILED" % _intFailed])
	quit(1 if _intFailed > 0 else 0)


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
