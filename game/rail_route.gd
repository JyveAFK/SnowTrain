class_name RailRoute
extends RailTrack
## One endless railway line through the mountains, planned a little at a time ahead of the
## train from the ground height alone, so the same seed always gives the same line.
##
## Drop it in: you normally don't; the Railway node makes one, points the world settings at
## it (so the ground is levelled under the track and trees keep off it) and keeps planning
## ahead of the train. To use it on its own: set the exports-style vars below, set
## `cbGround` to the natural ground height (x, z) -> float, call start(), then plan_step()
## until get_length() is as long as you need.
##
## The line is a chain of nodes FLT_STEP metres apart. Each planning step looks ahead along
## 125 chains of three gentle curves, 300 m each (left, half left, straight, half right or
## right), scores each by how much cutting and embankment it needs within the grade limit,
## how steep the hillside is, how far below the snow line it goes, whether it heads back over
## old track and how far it strays from a slowly wandering heading; then lays the first few
## nodes of the best one. Curvature changes gradually (eased curves), never tighter than
## fltMinRadius. The bed height (top of the levelled ground the ballast sits on) is laid a
## little behind the nodes, following the average ground ahead within fltMaxGrade, with
## gentle changes of grade.
##
## Stations (RailStation) are picked along the line as it is planned, without changing
## where it goes: the first stands at the buffer stop, then one every fltStationSpacingMin
## to fltStationSpacingMax metres (seeded), at the first stretch past that which is straight
## (or a very gentle curve) over even ground; the longer none is found, the less fussy it
## gets. The bed eases to level before the platform and stays level along it, and
## shape_ground() levels a yard fltYardWidth out on the platform side (tapering off past
## the platform ends) for the station buildings.
##
## Where the line comes back across an earlier stretch of itself (it may, on its endless
## wander) it crosses at a proper angle: the planner counts running along or close beside
## old track, or through an old station yard, as very costly, and a crossing at more than
## 40 degrees as only a little. Each crossing found (RailCrossing) has the newer track's bed
## steered to meet the old one level (a diamond crossing) or to clear it by
## RailCrossing.FLT_CLEARANCE (a bridge), whichever is nearer. Where old stretches bunch
## together at awkward heights the look-ahead steers round any crossing the bed couldn't be
## level with or clear of so soon after the last one (_hold_crossings()). Where two stretches share
## ground, shape_ground() levels for both: the lower one keeps its cutting clear, the upper
## one keeps its bed supported by a steep wall, except where the lower one passes under it,
## which is where the bridge goes.
##
## Junctions (RailBranch): now and then a station is a siding station: its platform is
## beside a side track that leaves the main line at a set of points a little before it (the
## player picks left or right there going forwards). Most (fltStationLoopShare) of these
## rejoin the main line past the platform's far end, so you call and drive on; the rest are
## dead ends with a buffer stop, which you back out of.
## Between stations there is sometimes a passing loop: a second track beside the main line
## for a few hundred metres, with points at both ends. Both are planned beside the main line
## on its bed, so the planner places them without changing where the line goes; the ground is
## levelled wider on their side (flat_half_width()). piece_extent() and cross() say how the
## tracks join, for the Train's path.
##
## Tunnels (RailTunnel): where the natural ground stays FLT_TUNNEL_COVER metres or more over
## the bed for FLT_TUNNEL_MIN metres, the line goes through a tunnel instead of a deep
## cutting: shape_ground() leaves the mountain whole over it, with a steep face at each
## portal (FLT_PORTAL_FACE) rising from the approach cutting. Tunnels keep FLT_TUNNEL_CLEAR
## metres from stations, sidings, loops and crossings; later stretches of line may pass over
## them without a bridge (old track in a tunnel doesn't count as track near the surface).
##
## Laying a line again (Continue): the slow part of planning is choosing where to steer, so
## the choices are kept (get_choices(), one byte per look-ahead) and saved with the journey.
## Give them to replay() on a fresh route with the same settings and the same line comes back
## in a fraction of the time. get_line_check() before and after says whether it really is the
## same line. What the look-ahead picks can change freely, but change what is laid from the same
## choices and you must raise INT_PLANNER_VERSION (which plans every saved journey's line afresh)
## or keep the old way for old lines, as keep_old_way() does for crossings.
##
## Lines that end: a line stops at finish_at() (a buffer stop); with intEndStation set it does so
## by itself just past that station (a short valley line). start_loop() lays a closed line round a
## lake instead, all at once: distance get_length() is distance 0 again (bolLoop).
##
## Valley forks: RailLine keeps two of these routes for a fork, one copied (copy()) from the
## other where they part (branch_off()). Each is a whole line of its own from the first station
## on, so everything here still works along one line; the other side hangs on the one the train
## is on as a RailBranch of kind SPUR (set_spurs()), numbered from RailBranch.INT_SPUR_BASE.
## avoid() keeps a route off a stretch of another one.
##
## All distances are along the line, in metres from the start (the buffer stop) at 0.
## Positions are world positions (NoiseTerrain world, not scene, coordinates).
## bed_query(), shape_ground() and keeps_trees_off() are safe on any thread.

## Raise this whenever a change to the code lays a different line from the same choices: saved
## choices from another version are then dropped and the line is planned afresh.
const INT_PLANNER_VERSION := 1
const FLT_STEP := 10.0 # m between route nodes.
const FLT_BUCKET := 64.0 # m, grid square for looking up the track near a point.
## m, grid square for telling whether any track is near at all (a whole number of buckets).
const FLT_NEAR_SQUARE := 256.0
const FLT_REACH := 120.0 # m, furthest from the centre line that the track changes the ground.
## The curves a look-ahead can choose, as shares of the tightest one. Saved choices are
## indexes into this.
const ARR_CURVES: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]
const INT_COMMIT := 5 # Nodes laid per look-ahead choice.
const FLT_LOOK_STEP := 25.0 # m between look-ahead samples.
const INT_LOOK_SAMPLES := 12 # Samples per look-ahead curve (three curves, 900 m in all).
const INT_BED_LOOK := 30 # Nodes of ground ahead used for the bed height (300 m).
const INT_BED_BACK := 20 # And behind (200 m).
const FLT_FACE_FOOT := 6.0 # m over which a cutting or embankment face steepens from flat.
const FLT_FACE_ROUND := 8.0 # m, how much the line where a face meets the hillside is rounded.
const INT_STRIDE := 7 # Floats per segment in a bucket: ax, az, bx, bz, bed a, bed b, index.
const FLT_STATION_TAPER := 40.0 # m past each platform end over which the yard narrows back.
const INT_STATION_TAIL := 2 # Nodes past a platform that must be planned before it is picked.
const INT_LEVEL_LEAD := 10 # Nodes before a platform over which the bed eases to level.
const FLT_LEVEL_EASE := 0.0036 # Most the grade changes per node there (a little quicker than usual).
const FLT_FIRST_PLATFORM := 15.0 # m from the buffer stop to the first platform.
## Siding stations: metres of siding before the platform (after the points have eased it out)
## and past it to the buffer stop.
const FLT_SIDING_LEAD := 20.0
const FLT_SIDING_TAIL := 25.0
## Passing loops: length (m), and where to look for one (m past the last station's end).
const FLT_LOOP_LENGTH := 420.0
const FLT_LOOP_AFTER := 500.0
## Least room (m) left between a loop's end and the next station's points.
const FLT_LOOP_ROOM := 250.0
const INT_BRANCH_STRIDE := 5 # Floats per branch range: join at, end, side, spacing, loop (1 or 0).
const INT_STATION_STRIDE := 4 # Floats per station range: start, end, side, extra yard width.
## Tunnels: least natural ground over the bed (m) on the centre line (and 80% of it
## FLT_TUNNEL_SIDE metres either side), shortest tunnel (m), how steeply the ground rises
## from the cutting floor at a portal (rise over run), and room kept from stations, branches
## and crossings (m).
const FLT_TUNNEL_COVER := 12.0
const FLT_TUNNEL_SIDE := 7.0
const FLT_TUNNEL_MIN := 100.0
const FLT_PORTAL_FACE := 2.5
const FLT_TUNNEL_CLEAR := 150.0
## Old track more than this far (m) inside a tunnel is not track near the surface for the
## planner (a later stretch may cross over it with no bridge).
const FLT_TUNNEL_BURIED := 20.0
const FLT_SITE_SEARCH := 1500.0 # m past the wanted spot that a good site is looked for, then a fair one.
## Segments further apart than this (nodes along the line) are separate stretches of track
## (the line passing near itself); nearer ones are the same stretch. The line can't bend back
## within FLT_REACH of itself in 400 m.
const INT_STRETCH_GAP := 40
## Rise over run of the walls where two stretches of track share ground (retaining walls and
## bridge abutments): steeper than the earthwork faces, so they fit between the tracks.
const FLT_WALL_STEEP := 2.0
## Cos of the shallowest angle the line may cross old track at without a big cost (40 deg).
const FLT_CROSS_COS := 0.766
const FLT_CROSS_COST := 20.0 # Per look-ahead sample, crossing old track at a good angle.
## Per sample, running along or beside old track, or through an old yard: from where there is just
## not room for a wall between the two, up to where the two beds would overlap (which has to be
## worse than any hillside, or a line in a tight valley runs on along its old track).
const FLT_CLASH_COST := 300.0
const FLT_ON_TOP_COST := 900.0
## For each crossing the bed couldn't get level with, or clear of, in time: too soon after the
## last one, where the old stretches bunch together at awkward heights.
const FLT_TIGHT_COST := 1200.0
## A level crossing is picked over a bridge unless it is this much (m) further from where the
## line would go on its own.
const FLT_LEVEL_SNAP := 3.5
## Most the grade may change per node (rise over run) on the way into a crossing.
const FLT_CROSS_BEND := 0.012
## More metres of clearance that a bridge may aim for (the bed lags a little behind where it is
## heading, and the next crossing may be easier to reach from there).
const ARR_LIFT_MORE: Array[float] = [0.0, 0.5, 1.5, 3.0, 5.0]
const INT_PLANS_KEPT := 20 # Ways through bunched crossings kept from one to the next (_plan_crossings()).
const FLT_CANT_REACH := 1000.0 # Cost of a level crossing or bridge the bed can't get to.
const FLT_REACH_EASE := 20.0 # m of climb lost to easing the grade in and out, in the look-ahead.
const INT_SPAN_WAIT := 30 # Nodes of bed laid past a crossing before its bridge is measured.
const FLT_SPAN_SEARCH := 300.0 # m along the upper track looked at either way for the bridge ends.
const FLT_SPAN_STEP := 1.0 # m between looks for the bridge ends.
const FLT_SPAN_COARSE := 4.0 # m between the first, rough looks.
const FLT_SPAN_GAP := 0.04 # m below the upper track's levelled ground that needs a bridge.
const FLT_SPAN_CONFIRM := 20.0 # m of ground back up at the bed past a bridge's end.
const FLT_SPAN_PAD := 2.0 # m added to each end of a bridge, resting on the abutment.

## Valley forks: nodes past the points over which the new side keeps to the old one's bed
## (until the two are clear of each other), look-ahead choices it is steered hard away for, how
## far its heading then turns from the old one's (radians), and the metres past the points kept
## clear of stations and tunnels.
const INT_FORK_SHARE := 18
const INT_FORK_STEER := 7
const FLT_FORK_TURN := 1.1
const FLT_FORK_CLEAR := 500.0
## Per look-ahead sample: near a stretch the route is told to avoid(), and right beside it.
const FLT_AVOID_COST := 60.0
const FLT_AVOID_CLASH := 400.0
const FLT_AVOID_CLOSE := 80.0 # m
## Stations round a lake loop.
const INT_LOOP_STATIONS := 4

## Settings added after lines were first saved, with their plain values: get_line_check() only
## counts them when they differ, so older saved lines still pass it.
const DIC_LATER_SETTINGS := {"intEndStation": -1}

# Planner settings (the Railway copies its exports in before start()).
var intSeed := 1
var fltMaxGrade := 0.035 # Rise over run.
var fltMinRadius := 280.0 # m
var fltGradeEase := 0.002 # Most the grade changes per node (vertical curves).
var fltFormationHalfWidth := 4.2 # m each side of the centre line under the ballast and its shoulder.
## Extra flat ground beyond the formation (m each side). At least one terrain vertex spacing
## (2.7 m in the finest cells), so a ground triangle can't reach from the bed up onto the
## cutting slope and lift its surface over the sleeper ends.
var fltShoulderWidth := 3.0
## How far the levelled ground sits below the bed (m), so the ballast stands proud of it.
var fltFormationDrop := 0.3
## Slope of a cutting or embankment face (rise over run). Like FloatingIslands'
## edge_steepness: the face reaches out as far as it needs to keep to it, so the terrain
## grid never draws a knife edge (jagged teeth along the top). Only the deepest earthworks,
## whose faces would reach past FLT_REACH, get steeper than this.
var fltSlopeSteepness := 0.65
## Width of the trodden band either side of the line in the ground colour (m from the centre
## line where it fades out, see SnowMountainSettings.moisture()).
var fltTrodHalfWidth := 9.0
var fltTreeClearance := 10.0 # m each side kept free of trees.
var fltSnowLine := 1000.0 # m, the planner prefers to stay above this.
var fltWander := 1.1 # Radians the preferred heading drifts either way.
var cbGround: Callable # Natural ground height (world x, z) -> float, without the track.
## Optional: 0 on a valley floor to 1 up the mountainside (world x, z) -> float. The planner
## keeps to the valley floors with it.
var cbValleySide: Callable
var fltValleyCost := 4.0
## Stations: metres between one platform and the next (picked at random in this range, the
## same for the same seed), platform length (m) and how far from the centre line the ground
## is levelled on the platform side (m).
var fltStationSpacingMin := 1500.0
var fltStationSpacingMax := 3500.0
var fltPlatformLength := 120.0
## Short and long platforms (m) and the share of stations (after the first) with each.
var fltShortPlatform := 90.0
var fltLongPlatform := 150.0
var fltShortShare := 0.25
var fltLongShare := 0.25
var fltYardWidth := 24.0
## Share of stations (after the first) that are siding stations, and of the gaps between
## stations that get a passing loop.
var fltSidingShare := 0.35
var fltLoopShare := 0.5
## Share of siding stations whose side track rejoins the main line past the platform (the
## rest are dead ends you back out of).
var fltStationLoopShare := 0.7
## The line ends just past this station (-1: it never ends).
var intEndStation := -1
## True for a closed line (start_loop()): its end is its start.
var bolLoop := false

var _vc2Pos := PackedVector2Array()
var _fltHeading := PackedFloat32Array() # Radians; direction = (cos, sin) in (x, z).
var _fltCurve := PackedFloat32Array() # 1 / radius, + turns towards +heading.
var _fltGround := PackedFloat32Array() # Natural ground at each node.
var _fltBed := PackedFloat32Array() # Bed height, laid INT_BED_LOOK nodes behind the others.
var _fltBedGrade := 0.0
var _fltPlanBed := 0.0 # Rough bed at the last node, for the look-ahead.
var _fltStartHeading := 0.0
var _dicBuckets := {} # Vector2i -> PackedFloat32Array of segments (never changed once stored).
## Vector2i square of FLT_NEAR_SQUARE -> true where a bucket holds, or once held, any track
## (never changed once stored; a new one replaces it).
var _dicNearSquares := {}
var _mtxLock := Mutex.new()
var _nseWander := FastNoiseLite.new()
var _arrStations: Array[RailStation] = []
## start, end, side for each station, for the ground queries on other threads (never
## changed once stored; a new array replaces it).
var _fltStationRanges := PackedFloat32Array()
var _fltNextStationAt := 0.0
var _intNextSite := 0 # First node not yet looked at as a platform start.
var _rngStations := RandomNumberGenerator.new()
var _arrPending: Array[RailCrossing] = [] # Found, newer bed not yet laid far enough past.
var _arrCrossings: Array[RailCrossing] = [] # Finished, in the order found.
var _arrSpanWait: Array[RailCrossing] = [] # Finished bridges whose ends are not measured yet.
var _arrBranches: Array[RailBranch] = []
## Join at, end, side, spacing, loop for each branch, for the ground queries on other threads
## (never changed once stored; a new array replaces it).
var _fltBranchRanges := PackedFloat32Array()
var _fltNextLoopAt := INF # Main-line distance from which a passing loop is looked for.
var _fltLoopBefore := 0.0 # And by when it must end.
var _arrTunnels: Array[RailTunnel] = []
## From, to for each tunnel, for the ground queries on other threads (never changed once
## stored; a new array replaces it).
var _fltTunnelRanges := PackedFloat32Array()
var _bytChoices := PackedByteArray() # Every choice laid so far (indexes into ARR_CURVES).
var _intOldWayTo := 0 # Crossings found in this many first choices are planned the old way.
var _fltBedStep := 0.0 # Most the bed height has changed from one node to the next, so far.
var _intRunStart := -1 # First node of the deep stretch being followed, or -1.
var _bolFinished := false # The line has an end (or is closed): nothing more to plan.
var _arrSpurs: Array[RailBranch] = [] # The other sides of valley forks, in order along the line.
var _arrJunctions: Array[RailBranch] = [] # Every branch and spur, in order along the line.
var _arrAvoid: Array[Array] = [] # [WeakRef to a RailRoute, from node, to node].
var _wrfTwin: WeakRef # The side of the fork this one was copied from.
var _intTwinFrom := -1 # The node where it left it.
var _fltBedGiven := PackedFloat32Array() # The twin's bed, followed up to node _intGivenTo.
var _intGivenTo := 0
var _intSteerLeft := 0 # Choices still steered hard away from the twin, _intSteerSide's way.
var _intSteerSide := 0
var _fltClearTo := -1.0 # No tunnels before this distance (the fork's points).
var _intPlainStation := -1 # A station that must stand on the line itself, not on a siding.


## Picks a flat spot near vc2Near (world x, z) and a heading along the valley, and lays the
## first node there.
func start(vc2Near: Vector2) -> void:
	_nseWander.seed = intSeed * 7919 + 17
	_nseWander.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_nseWander.frequency = 1.0 / 7000.0
	_nseWander.fractal_octaves = 2
	# The flattest spot within 1.5 km (slope over 40 m), a little favouring the middle.
	var vc2Best := vc2Near
	var fltBestCost := INF
	for intJ: int in range(-15, 16):
		for intI: int in range(-15, 16):
			var vc2P := vc2Near + Vector2(intI, intJ) * 100.0
			var fltCost := _slope(vc2P, 20.0) * 10.0 + vc2P.distance_to(vc2Near) / 1500.0
			fltCost += maxf(fltSnowLine - _ground(vc2P), 0.0) / 50.0
			if fltCost < fltBestCost:
				fltBestCost = fltCost
				vc2Best = vc2P
	# The heading that stays most level for 450 m both ways; the seed picks which way.
	var fltBestHeading := 0.0
	fltBestCost = INF
	var fltG0 := _ground(vc2Best)
	for intK: int in 72:
		var fltA := TAU * float(intK) / 72.0
		var vc2Dir := Vector2(cos(fltA), sin(fltA))
		var fltCost := 0.0
		for fltM: float in [150.0, 300.0, 450.0]:
			fltCost += absf(_ground(vc2Best + vc2Dir * fltM) - fltG0) + absf(_ground(vc2Best - vc2Dir * fltM) - fltG0)
		if fltCost < fltBestCost:
			fltBestCost = fltCost
			fltBestHeading = fltA
	var rngPick := RandomNumberGenerator.new()
	rngPick.seed = intSeed
	if rngPick.randf() < 0.5:
		fltBestHeading += PI
	_fltStartHeading = wrapf(fltBestHeading, -PI, PI)
	_fltPlanBed = fltG0
	_add_node(vc2Best, _fltStartHeading, 0.0)
	_rngStations.seed = hash(Vector2i(intSeed, 4241))
	var vc2StartDir := Vector2(cos(_fltStartHeading), sin(_fltStartHeading))
	_add_station(FLT_FIRST_PLATFORM, vc2Best + vc2StartDir * (FLT_FIRST_PLATFORM + fltPlatformLength * 0.5), _fltStartHeading)
	_intNextSite = 0
	print("[RailRoute] line starts at (%.0f, %.0f), %.0f m up, heading %.0f deg" % [vc2Best.x, vc2Best.y, fltG0, rad_to_deg(_fltStartHeading)])


## Lays a closed line round vc2Centre instead of start(): cbRadius(angle) gives how far out it
## runs that way (m). The whole line is laid at once, with INT_LOOP_STATIONS stations.
func start_loop(vc2Centre: Vector2, cbRadius: Callable) -> void:
	bolLoop = true
	var rngLoop := RandomNumberGenerator.new()
	rngLoop.seed = hash(Vector2i(intSeed, 8861))
	var fltDir := 1.0 if rngLoop.randf() < 0.5 else -1.0
	var fltFrom := rngLoop.randf() * TAU
	# Closely spaced points round it and the way along to each, then nodes evenly along that.
	var intFine := 7200
	var vc2Fine := PackedVector2Array()
	var fltAt := PackedFloat32Array([0.0])
	for intI: int in intFine + 1:
		var fltA := fltFrom + fltDir * TAU * float(intI % intFine) / float(intFine)
		vc2Fine.append(Vector2.from_angle(fltA) * float(cbRadius.call(fltA)))
		if intI > 0:
			fltAt.append(fltAt[intI - 1] + vc2Fine[intI].distance_to(vc2Fine[intI - 1]))
	var fltRound := fltAt[intFine]
	var intNodes := roundi(fltRound / FLT_STEP / 10.0) * 10 # A whole number of track chunks.
	var fltScale := float(intNodes) * FLT_STEP / fltRound
	var vc2Nodes := PackedVector2Array()
	var intJ := 0
	for intI: int in intNodes:
		var fltWant := fltRound * float(intI) / float(intNodes)
		while fltAt[intJ + 1] < fltWant:
			intJ += 1
		vc2Nodes.append(vc2Centre + vc2Fine[intJ].lerp(vc2Fine[intJ + 1], inverse_lerp(fltAt[intJ], fltAt[intJ + 1], fltWant)) * fltScale)
	for intI: int in intNodes + 1:
		var vc2Before := vc2Nodes[posmod(intI - 1, intNodes)]
		var vc2Here := vc2Nodes[intI % intNodes]
		var vc2After := vc2Nodes[(intI + 1) % intNodes]
		_add_node(vc2Here, (vc2After - vc2Before).angle(), angle_difference((vc2Here - vc2Before).angle(), (vc2After - vc2Here).angle()) / FLT_STEP)
	_fltStartHeading = _fltHeading[0]
	_rngStations.seed = hash(Vector2i(intSeed, 4241))
	# Stations spread round it, the first just past distance 0.
	var fltGap := float(intNodes) * FLT_STEP / float(INT_LOOP_STATIONS)
	var fltStarts: Array[float] = []
	for intI: int in INT_LOOP_STATIONS:
		fltStarts.append(200.0 if intI == 0 else snappedf(fltGap * float(intI) + rngLoop.randf_range(-0.12, 0.12) * fltGap, FLT_STEP))
	for intI: int in INT_LOOP_STATIONS:
		var intMid := roundi((fltStarts[intI] + fltPlatformLength * 0.5) / FLT_STEP)
		_add_station(fltStarts[intI], _vc2Pos[intMid], _fltHeading[intMid])
		_fltLoopBefore = (fltStarts[intI + 1] if intI + 1 < INT_LOOP_STATIONS else float(intNodes) * FLT_STEP) - 400.0
		_look_for_loop()
	_fltNextLoopAt = INF
	_lay_loop_bed(intNodes)
	_bolFinished = true
	print("[RailRoute] closed line %.1f km round, %d stations" % [get_length() / 1000.0, _arrStations.size()])


## The bed of a closed line: the ground smoothed along it, level along each platform.
func _lay_loop_bed(intNodes: int) -> void:
	var fltSmooth := _fltGround.slice(0, intNodes)
	for intPass: int in 4:
		var fltSum := 0.0
		for intK: int in range(-15, 16):
			fltSum += fltSmooth[posmod(intK, intNodes)]
		var fltNew := PackedFloat32Array()
		for intI: int in intNodes:
			fltNew.append(fltSum / 31.0)
			fltSum += fltSmooth[(intI + 16) % intNodes] - fltSmooth[posmod(intI - 15, intNodes)]
		fltSmooth = fltNew
	var fltBed := fltSmooth.duplicate()
	for objStation: RailStation in _arrStations:
		var fltLevel := fltSmooth[roundi(objStation.get_middle() / FLT_STEP)]
		var intFrom := floori(objStation.fltStart / FLT_STEP) - 1
		var intTo := ceili(objStation.fltEnd / FLT_STEP) + 1
		for intI: int in range(intFrom - 30, intTo + 31):
			var fltOut := float(maxi(maxi(intFrom - intI, intI - intTo), 0)) / 30.0
			fltBed[posmod(intI, intNodes)] = lerpf(fltLevel, fltBed[posmod(intI, intNodes)], smoothstep(0.0, 1.0, fltOut))
	fltBed.append(fltBed[0])
	_mtxLock.lock()
	_fltBed = fltBed
	for intI: int in intNodes:
		_register_segment(intI)
	_mtxLock.unlock()


## Plans one look-ahead and lays INT_COMMIT more nodes (50 m), then any bed heights that
## now have enough ground ahead of them. choose_curve() then commit_step(). Does nothing once
## the line has its end (is_finished()).
func plan_step() -> void:
	if not _bolFinished:
		commit_step(choose_curve())


## True once the line has its end, or is closed: there is nothing more to plan.
func is_finished() -> bool:
	return _bolFinished


## Ends the line at fltEnd (whole nodes): everything laid or planned past it is dropped and a
## buffer stop belongs there. Main thread (or whoever owns the route), at least INT_SPAN_WAIT
## nodes of bed laid past it.
func finish_at(fltEnd: float) -> void:
	measure_spans()
	var intEnd := ceili(fltEnd / FLT_STEP)
	fltEnd = float(intEnd) * FLT_STEP
	_mtxLock.lock()
	for intI: int in range(intEnd, _fltBed.size() - 1):
		for vc2iKey: Vector2i in _segment_buckets(intI):
			var fltOld: PackedFloat32Array = _dicBuckets.get(vc2iKey, PackedFloat32Array())
			# Segments are in the order they were laid: cut off the ones past the end.
			var intKeep := fltOld.size()
			while intKeep > 0 and int(fltOld[intKeep - 1]) >= intEnd:
				intKeep -= INT_STRIDE
			if intKeep < fltOld.size():
				_dicBuckets[vc2iKey] = fltOld.slice(0, intKeep)
	_vc2Pos.resize(intEnd + 1)
	_fltHeading.resize(intEnd + 1)
	_fltCurve.resize(intEnd + 1)
	_fltGround.resize(intEnd + 1)
	_fltBed.resize(intEnd + 1)
	while not _arrStations.is_empty() and _arrStations[-1].fltStart >= fltEnd:
		_arrStations.pop_back()
		_fltStationRanges = _fltStationRanges.slice(0, _fltStationRanges.size() - INT_STATION_STRIDE)
	while not _arrBranches.is_empty() and _arrBranches[-1].fltJoinAt >= fltEnd:
		_arrBranches.pop_back()
		_fltBranchRanges = _fltBranchRanges.slice(0, _fltBranchRanges.size() - INT_BRANCH_STRIDE)
	while not _arrTunnels.is_empty() and _arrTunnels[-1].fltFrom >= fltEnd:
		_arrTunnels.pop_back()
		_fltTunnelRanges = _fltTunnelRanges.slice(0, _fltTunnelRanges.size() - 2)
	_mtxLock.unlock()
	while not _arrCrossings.is_empty() and _arrCrossings[-1].fltNewAt >= fltEnd:
		_arrCrossings.pop_back()
	_arrPending.clear()
	# As many choices as it takes to lay it this far again.
	_bytChoices = _bytChoices.slice(0, ceili(float(intEnd + INT_BED_LOOK + INT_SPAN_WAIT) / float(INT_COMMIT)) + 1)
	_bolFinished = true
	_sort_junctions()
	print("[RailRoute] the line ends at %.0f m" % fltEnd)


## A copy of the line as planned so far that goes its own way from here on (the other side of
## a valley fork). Only while no crossing is waiting to be laid (is_settled()).
func copy() -> RailRoute:
	var objCopy := RailRoute.new()
	for dicProp: Dictionary in get_property_list():
		var strName := str(dicProp.name)
		if not (int(dicProp.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) or strName in ["_mtxLock", "_rngStations"]:
			continue
		var varValue: Variant = get(strName)
		# Lists of either sort are held by reference: each route needs its own.
		if varValue is Array or varValue is Dictionary or typeof(varValue) >= TYPE_PACKED_BYTE_ARRAY:
			varValue = varValue.duplicate()
		objCopy.set(strName, varValue)
	objCopy._rngStations.seed = _rngStations.seed
	objCopy._rngStations.state = _rngStations.state
	for intI: int in _arrBranches.size():
		objCopy._arrBranches[intI] = _arrBranches[intI].copy(objCopy)
	objCopy._sort_junctions()
	return objCopy


## True when nothing found along the line is still waiting for more of it to be laid.
func is_settled() -> bool:
	return _arrPending.is_empty() and _arrSpanWait.is_empty()


## Makes this route, a copy() taken at the end planned then, leave objTwin there: steered hard
## to intSide (1 right, -1 left) and wandering that way after, on objTwin's bed until the two are
## clear of each other, and keeping off objTwin up to fltTwinEnd. Its next station stands on the
## line itself. objTwin's bed must be laid well past the fork by now.
func branch_off(objTwin: RailRoute, intSide: int, fltTwinEnd: float) -> void:
	_intTwinFrom = _vc2Pos.size() - 1
	_wrfTwin = weakref(objTwin)
	_fltBedGiven = objTwin._fltBed
	_intGivenTo = _intTwinFrom + INT_FORK_SHARE
	_intSteerLeft = INT_FORK_STEER
	_intSteerSide = intSide
	_fltStartHeading += FLT_FORK_TURN * float(intSide)
	_fltClearTo = float(_intTwinFrom) * FLT_STEP + FLT_FORK_CLEAR
	_fltNextStationAt = maxf(_fltNextStationAt, _fltClearTo + 400.0)
	_fltNextLoopAt = INF
	_intPlainStation = _arrStations.size()
	fltBallastDrop = 0.03
	avoid(objTwin, _intTwinFrom, ceili(fltTwinEnd / FLT_STEP))


## Keeps the planner off nodes intFrom to intTo of another route from here on.
func avoid(objOther: RailRoute, intFrom: int, intTo: int) -> void:
	_arrAvoid.append([weakref(objOther), intFrom, intTo])


## Which way (1 right, -1 left) another line could leave this one at the end planned so far, or
## 0 when this is no place for it: a loose look for open, mostly level ground on the side this
## line isn't heading for, with nothing else going on here. Reads only, like choose_curve()
## (tens of ms).
func fork_side_here(fltMostCost: float) -> int:
	var intN := _vc2Pos.size() - 1
	var fltHere := float(intN) * FLT_STEP
	if not is_settled() or _intRunStart >= 0 or _arrStations.is_empty() or absf(_fltCurve[intN]) > 1.0 / 600.0:
		return 0
	if absf(_fltGround[intN] - _fltPlanBed) > 8.0 or _near_old_track(_vc2Pos[intN], intN - INT_STRETCH_GAP):
		return 0
	if fltHere < _arrStations[-1].fltEnd + 500.0 or fltHere + FLT_FORK_CLEAR > _fltNextStationAt:
		return 0
	if not _arrBranches.is_empty() and fltHere < _arrBranches[-1].get_main_end() + 200.0:
		return 0
	if not _arrTunnels.is_empty() and fltHere < _arrTunnels[-1].fltTo + 400.0:
		return 0
	var fltOwn := choose_curve()
	var fltHeadingWas := _fltStartHeading
	var intBest := 0
	var fltBest := fltMostCost
	for intSide: int in [1, -1]:
		if fltOwn * float(intSide) > 0.0:
			continue
		_fltStartHeading = fltHeadingWas + FLT_FORK_TURN * float(intSide)
		var fltCost := _cost_turning(float(intSide) / fltMinRadius, fltBest)
		if fltCost < fltBest:
			fltBest = fltCost
			intBest = intSide
	_fltStartHeading = fltHeadingWas
	return intBest


## Cost of the cheapest way on that starts with curvature fltFirst (or fltMost, if none is cheaper).
func _cost_turning(fltFirst: float, fltMost: float) -> float:
	var intN := _vc2Pos.size() - 1
	var intOld := intN - 150
	var arrFirst := _look(_vc2Pos[intN], _fltHeading[intN], _fltCurve[intN], fltFirst, _fltPlanBed, float(intN) * FLT_STEP, _held_bed(), intOld, 0.0, 1.0, fltMost)
	var fltBest := fltMost
	if float(arrFirst[0]) >= fltBest:
		return fltBest
	for fltK2: float in ARR_CURVES:
		var arrSecond := _look(arrFirst[1], arrFirst[2], arrFirst[3], fltK2 / fltMinRadius, arrFirst[4], arrFirst[5], arrFirst[6], intOld, arrFirst[0], 0.8, fltBest)
		var fltSecond := float(arrFirst[0]) + float(arrSecond[0]) * 0.8
		if fltSecond >= fltBest:
			continue
		for fltK3: float in ARR_CURVES:
			var arrThird := _look(arrSecond[1], arrSecond[2], arrSecond[3], fltK3 / fltMinRadius, arrSecond[4], arrSecond[5], arrSecond[6], intOld, fltSecond, 0.6, fltBest)
			fltBest = minf(fltBest, fltSecond + float(arrThird[0]) * 0.6)
	return fltBest


## The look-ahead: the curvature to steer for next (the first curve of the cheapest of 125
## chains). Only reads the line, so it may run on a worker thread while the main thread reads
## too (the Railway does that), as long as nothing calls commit_step() meanwhile. 2 to 60 ms.
func choose_curve() -> float:
	measure_spans()
	if _intSteerLeft > 0:
		return float(_intSteerSide) / fltMinRadius
	var intN := _vc2Pos.size() - 1
	var vc2P := _vc2Pos[intN]
	var fltA := _fltHeading[intN]
	var fltK := _fltCurve[intN]
	var fltKMax := 1.0 / fltMinRadius
	var fltDist := float(intN) * FLT_STEP
	var intOldBefore := intN - 150 # Track laid more than 1.5 km back counts as old.
	var vc2Held := _held_bed()
	var arrOptions: Array[float] = []
	for fltShare: float in ARR_CURVES:
		arrOptions.append(fltShare * fltKMax)
	var fltBestCost := INF
	var fltBestK := 0.0
	for fltK1: float in arrOptions:
		var arrFirst := _look(vc2P, fltA, fltK, fltK1, _fltPlanBed, fltDist, vc2Held, intOldBefore, 0.0, 1.0, fltBestCost)
		var fltFirst: float = arrFirst[0]
		if fltFirst >= fltBestCost:
			continue
		for fltK2: float in arrOptions:
			var arrSecond := _look(arrFirst[1], arrFirst[2], arrFirst[3], fltK2, arrFirst[4], arrFirst[5], arrFirst[6], intOldBefore, fltFirst, 0.8, fltBestCost)
			var fltSecond: float = fltFirst + float(arrSecond[0]) * 0.8
			if fltSecond >= fltBestCost:
				continue
			for fltK3: float in arrOptions:
				var arrThird := _look(arrSecond[1], arrSecond[2], arrSecond[3], fltK3, arrSecond[4], arrSecond[5], arrSecond[6], intOldBefore, fltSecond, 0.6, fltBestCost)
				var fltTotal: float = fltSecond + float(arrThird[0]) * 0.6
				if fltTotal < fltBestCost:
					fltBestCost = fltTotal
					fltBestK = fltK1
	return fltBestK


## Lays INT_COMMIT nodes steering for fltBestK (from choose_curve()), then looks for
## crossings, stations and loops and lays the beds that now have enough ground ahead.
## Main thread (or whoever owns the route); a few ms.
func commit_step(fltBestK: float) -> void:
	var intN := _vc2Pos.size() - 1
	var vc2P := _vc2Pos[intN]
	var fltA := _fltHeading[intN]
	var fltK := _fltCurve[intN]
	var fltKMax := 1.0 / fltMinRadius
	var fltEase := fltKMax / 6.0 # Curvature change per node: full curve after 60 m.
	_bytChoices.append(clampi(roundi((fltBestK / fltKMax + 1.0) * 2.0), 0, ARR_CURVES.size() - 1))
	for intC: int in INT_COMMIT:
		fltK = move_toward(fltK, fltBestK, fltEase)
		var fltNext := fltA + fltK * FLT_STEP
		var fltMid := (fltA + fltNext) * 0.5
		vc2P += Vector2(cos(fltMid), sin(fltMid)) * FLT_STEP
		fltA = wrapf(fltNext, -PI, PI)
		var fltG := _ground(vc2P)
		_fltPlanBed = clampf(fltG, _fltPlanBed - fltMaxGrade * FLT_STEP, _fltPlanBed + fltMaxGrade * FLT_STEP)
		_add_node(vc2P, fltA, fltK)
		_find_crossings(_vc2Pos.size() - 1)
	_intSteerLeft = maxi(_intSteerLeft - 1, 0)
	_look_for_station()
	_look_for_loop()
	_lay_beds()
	if intEndStation >= 0 and _arrStations.size() > intEndStation:
		var fltEnd := _arrStations[intEndStation].fltEnd + FLT_SIDING_TAIL
		if get_length() >= fltEnd + float(INT_SPAN_WAIT + 1) * FLT_STEP:
			finish_at(fltEnd)


## Every choice laid so far, one byte each (about 2 kB for 100 km), for replay().
func get_choices() -> PackedByteArray:
	return _bytChoices.duplicate()


func get_choice_count() -> int:
	return _bytChoices.size()


## True when the line crosses an earlier stretch of itself, on either track, between these distances.
func crosses_between(fltFrom: float, fltTo: float) -> bool:
	for arrList: Array[RailCrossing] in [_arrCrossings, _arrPending]:
		for objCross: RailCrossing in arrList:
			for fltAt: float in [objCross.fltNewAt, objCross.fltOldAt]:
				if fltAt > fltFrom and fltAt < fltTo:
					return true
	return false


## Crossings found while laying the first intChoices choices have their beds planned one at a
## time (_plan_crossing()), as before bunched ones were planned together, so that a line saved
## then comes back the same. RailLine.lay() sets it; saved with the line.
func keep_old_way(intChoices: int) -> void:
	_intOldWayTo = intChoices


func get_old_way() -> int:
	return _intOldWayTo


## Lays the line again from get_choices() of an earlier route, on a route just started with
## the same settings: exactly the same line, without the look-aheads. Any thread, as for
## plan_step(). The planner carries on from its end as usual.
func replay(bytChoices: PackedByteArray) -> void:
	var fltKMax := 1.0 / fltMinRadius
	for intChoice: int in bytChoices:
		if _bolFinished:
			return
		measure_spans() # As choose_curve() does before each step.
		commit_step(ARR_CURVES[clampi(intChoice, 0, ARR_CURVES.size() - 1)] * fltKMax)


## A number for the line laid so far: the planner's version and settings, and the position,
## ground and bed height at every node. Two routes with the same number are the same line.
func get_line_check() -> int:
	var arrParts: Array = [INT_PLANNER_VERSION, _vc2Pos, _fltGround, _fltBed]
	for dicProp: Dictionary in get_property_list():
		# The planner settings: this script's own plain numbers (not the workings, "_...").
		if int(dicProp.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not str(dicProp.name).begins_with("_") \
				and int(dicProp.type) in [TYPE_INT, TYPE_FLOAT] and get(str(dicProp.name)) != DIC_LATER_SETTINGS.get(str(dicProp.name)):
			arrParts.append(get(str(dicProp.name)))
	return hash(arrParts)


## Cost of following one eased curve (target curvature fltTarget) for INT_LOOK_SAMPLES
## samples. Returns [cost, end position, heading, curvature, rough bed, distance, held bed].
## vc2Held is the last bed height that is settled and its distance (_held_bed()).
## Stops early, with the cost so far, once fltBase + cost * fltWeight reaches fltBest: every
## sample only adds to the cost, so that chain can't win any more.
func _look(vc2P: Vector2, fltA: float, fltK: float, fltTarget: float, fltBed: float, fltDist: float, vc2Held: Vector2, intOldBefore: int, fltBase: float, fltWeight: float, fltBest: float) -> Array:
	var fltKMax := 1.0 / fltMinRadius
	var fltEase := fltKMax / 6.0 * (FLT_LOOK_STEP / FLT_STEP)
	var fltClimb := fltMaxGrade * FLT_LOOK_STEP
	var fltCost := 0.0
	for intS: int in INT_LOOK_SAMPLES:
		fltK = move_toward(fltK, fltTarget, fltEase)
		var fltNext := fltA + fltK * FLT_LOOK_STEP
		var fltMid := (fltA + fltNext) * 0.5
		var vc2From := vc2P
		vc2P += Vector2(cos(fltMid), sin(fltMid)) * FLT_LOOK_STEP
		fltA = fltNext
		fltDist += FLT_LOOK_STEP
		var fltG := _ground(vc2P)
		fltBed = clampf(fltG, fltBed - fltClimb, fltBed + fltClimb)
		var fltCut := (fltG - fltBed) / 4.0
		fltCost += minf(fltCut * fltCut, 400.0) # 4 m of cutting or embankment costs 1.
		# Steep hillsides need big cuttings and walls: measure across the line.
		var vc2Side := Vector2(-sin(fltA), cos(fltA)) * 20.0
		var fltCross := absf(_ground(vc2P + vc2Side) - _ground(vc2P - vc2Side)) / 40.0
		fltCost += maxf(fltCross - 0.25, 0.0) * 8.0
		fltCost += maxf(fltSnowLine - 40.0 - fltBed, 0.0) / 60.0
		if cbValleySide.is_valid():
			fltCost += float(cbValleySide.call(vc2P.x, vc2P.y)) * fltValleyCost
		var fltWant := _fltStartHeading + _nseWander.get_noise_1d(fltDist) * fltWander * 2.0
		fltCost += (1.0 - cos(angle_difference(fltA, fltWant))) * 1.5
		fltCost += absf(fltK) * fltMinRadius * 0.15 # A little preference for straights.
		if fltBase + fltCost * fltWeight >= fltBest:
			break
		var fltOldCost := _old_track_cost(vc2P, fltA, fltBed, intOldBefore)
		if fltOldCost > 0.0:
			fltCost += fltOldCost
			vc2Held = _hold_crossings(vc2From, vc2P, fltBed, fltDist, vc2Held, intOldBefore)
			if vc2Held.y < 0.0: # One it can't be steered to.
				fltCost += FLT_TIGHT_COST
				vc2Held.y = -vc2Held.y
		if not _arrAvoid.is_empty():
			fltCost += _avoid_cost(vc2P)
	return [fltCost, vc2P, fltA, fltK, fltBed, fltDist, vc2Held]


## Look-ahead cost of being at vc2P near a stretch of another route to keep off.
func _avoid_cost(vc2P: Vector2) -> float:
	var fltCost := 0.0
	for arrOther: Array in _arrAvoid:
		var objOther := (arrOther[0] as WeakRef).get_ref() as RailRoute
		if objOther == null:
			continue
		var fltD := objOther.range_query(vc2P.x, vc2P.y, arrOther[1], arrOther[2]).x
		if fltD < FLT_AVOID_CLOSE:
			fltCost += FLT_AVOID_CLASH
		elif fltD < FLT_REACH:
			fltCost += FLT_AVOID_COST
	return fltCost


func _lay_beds() -> void:
	while _fltBed.size() < _vc2Pos.size() - INT_BED_LOOK:
		var intI := _fltBed.size()
		var fltBed := _fltGround[0]
		var intLevel := _station_level(intI)
		if intI < _intGivenTo and intI < _fltBedGiven.size():
			# On the other side's bed until the two have parted.
			fltBed = _fltBedGiven[intI]
			_fltBedGrade = (fltBed - _fltBed[intI - 1]) / FLT_STEP if intI > 0 else 0.0
		elif intI > 0 and intLevel == 2:
			# Level along the platform.
			_fltBedGrade = 0.0
			fltBed = _fltBed[intI - 1]
		elif intI > 0:
			# Smoothed ground over the window, nearer nodes counting more.
			var fltTarget := 0.0
			var fltWeights := 0.0
			for intJ: int in range(maxi(intI - INT_BED_BACK, 0), intI + INT_BED_LOOK):
				var fltW := 1.0 / (1.0 + absf(float(intJ - intI)) * 0.1)
				fltTarget += _fltGround[intJ] * fltW
				fltWeights += fltW
			fltTarget /= fltWeights
			var fltWant := clampf((fltTarget - _fltBed[intI - 1]) / 60.0, -fltMaxGrade, fltMaxGrade)
			var fltEase := fltGradeEase
			if intLevel == 1:
				fltWant = 0.0 # Easing to level before a platform.
				fltEase = maxf(fltGradeEase, FLT_LEVEL_EASE)
			_fltBedGrade = clampf(move_toward(_fltBedGrade, fltWant, fltEase), -fltMaxGrade, fltMaxGrade)
			fltBed = _fltBed[intI - 1] + _fltBedGrade * FLT_STEP
			# Into and across a crossing, as planned for it (_plan_crossings()).
			for objCross: RailCrossing in _arrPending:
				var intK := intI - objCross.intProfileStart
				if intK == 0 and absf(_fltBed[intI - 1] - objCross.fltProfileBase) > 0.001:
					# The bed came in elsewhere than planned (a bridge before this one kept
					# it higher or lower): plan again from here.
					if objCross.bolOldWay:
						_plan_crossing(objCross)
					else:
						_plan_crossings()
					intK = intI - objCross.intProfileStart
				if intK < 0 or intK >= objCross.fltProfile.size():
					continue
				var fltP := objCross.fltProfile[intK]
				if intI >= 2 and _has_next_plan(objCross):
					# The next crossing's plan carries on from the end of this one: keep to it,
					# not just above or below it.
					var fltWas := (_fltBed[intI - 1] - _fltBed[intI - 2]) / FLT_STEP
					var fltTo := clampf((fltP - _fltBed[intI - 1]) / FLT_STEP, fltWas - FLT_CROSS_BEND, fltWas + FLT_CROSS_BEND)
					fltBed = _fltBed[intI - 1] + clampf(fltTo, -fltMaxGrade, fltMaxGrade) * FLT_STEP
				if objCross.intProfileMode == 0:
					fltBed = fltP
				elif objCross.intProfileMode > 0:
					fltBed = maxf(fltBed, fltP)
				else:
					fltBed = minf(fltBed, fltP)
				_fltBedGrade = (fltBed - _fltBed[intI - 1]) / FLT_STEP
				break
		if intI > 0:
			_fltBedStep = maxf(_fltBedStep, absf(fltBed - _fltBed[intI - 1]))
		_mtxLock.lock()
		_fltBed.append(fltBed)
		if intI > 0:
			_register_segment(intI - 1)
		_mtxLock.unlock()
		_follow_tunnel(intI)
	while not _arrPending.is_empty() and _fltBed.size() - 1 >= ceili(_arrPending[0].fltNewAt / FLT_STEP) + INT_SPAN_WAIT:
		_finish_crossing(_arrPending.pop_front())


## True when another crossing's plan starts where this one's ends (never for one planned the old way).
func _has_next_plan(objCross: RailCrossing) -> bool:
	var intEnd := objCross.intProfileStart + objCross.fltProfile.size()
	for objNext: RailCrossing in _arrPending:
		if objNext != objCross and not objNext.bolOldWay and objNext.intProfileStart == intEnd:
			return true
	return false


## Follows deep stretches as the bed is laid: a stretch deep enough all along, long enough
## and clear of everything else becomes a tunnel.
func _follow_tunnel(intI: int) -> void:
	if intI > 0 and _deep_enough(intI):
		if _intRunStart < 0:
			_intRunStart = intI
		return
	if _intRunStart < 0:
		return
	var fltFrom := float(_intRunStart) * FLT_STEP
	var fltTo := float(intI - 1) * FLT_STEP
	_intRunStart = -1
	if fltTo - fltFrom < FLT_TUNNEL_MIN or not _tunnel_clear(fltFrom, fltTo):
		return
	var objTunnel := RailTunnel.new()
	objTunnel.intIndex = _arrTunnels.size()
	objTunnel.fltFrom = fltFrom
	objTunnel.fltTo = fltTo
	_arrTunnels.append(objTunnel)
	_mtxLock.lock()
	var fltNew := _fltTunnelRanges.duplicate()
	fltNew.append_array([fltFrom, fltTo])
	_fltTunnelRanges = fltNew
	_mtxLock.unlock()
	print("[RailRoute] tunnel %.0f m long at %.0f m" % [fltTo - fltFrom, fltFrom])


## Natural ground at least FLT_TUNNEL_COVER over the bed at node intI (80% of it either side).
func _deep_enough(intI: int) -> bool:
	var fltBed := _fltBed[intI]
	if _fltGround[intI] - fltBed < FLT_TUNNEL_COVER:
		return false
	var vc2Side := Vector2(-sin(_fltHeading[intI]), cos(_fltHeading[intI])) * FLT_TUNNEL_SIDE
	return _ground(_vc2Pos[intI] + vc2Side) - fltBed >= FLT_TUNNEL_COVER * 0.8 \
			and _ground(_vc2Pos[intI] - vc2Side) - fltBed >= FLT_TUNNEL_COVER * 0.8


## No station, siding, loop or crossing within FLT_TUNNEL_CLEAR of fltFrom to fltTo, and no
## older track near it.
func _tunnel_clear(fltFrom: float, fltTo: float) -> bool:
	if _intTwinFrom >= 0 and fltFrom < _fltClearTo and fltTo > float(_intTwinFrom) * FLT_STEP - FLT_TUNNEL_CLEAR:
		return false
	var fltLo := fltFrom - FLT_TUNNEL_CLEAR
	var fltHi := fltTo + FLT_TUNNEL_CLEAR
	for objStation: RailStation in _arrStations:
		if objStation.fltEnd + FLT_STATION_TAPER > fltLo and objStation.fltStart - FLT_STATION_TAPER < fltHi:
			return false
	for objBranch: RailBranch in _arrBranches:
		if objBranch.get_main_end() > fltLo and objBranch.fltJoinAt < fltHi:
			return false
	for arrList: Array[RailCrossing] in [_arrCrossings, _arrPending]:
		for objCross: RailCrossing in arrList:
			for fltAt: float in [objCross.fltNewAt, objCross.fltOldAt]:
				if fltAt > fltLo and fltAt < fltHi:
					return false
	var intFrom := floori(fltFrom / FLT_STEP)
	for intJ: int in range(intFrom, ceili(fltTo / FLT_STEP) + 1, 3):
		if _near_old_track(_vc2Pos[intJ], intFrom - INT_STRETCH_GAP):
			return false
	return true


## Metres inside a tunnel from its nearer portal at main-line distance fltAlong, or a
## negative number outside every tunnel. Safe on any thread.
func tunnel_inside(fltAlong: float) -> float:
	_mtxLock.lock()
	var fltRanges := _fltTunnelRanges
	_mtxLock.unlock()
	var intCount := floori(float(fltRanges.size()) * 0.5)
	if intCount == 0:
		return -1.0
	var intLo := _last_at_or_before(fltRanges, 2, intCount, fltAlong)
	if intLo < 0:
		return -1.0
	return minf(fltAlong - fltRanges[intLo * 2], fltRanges[intLo * 2 + 1] - fltAlong)


## True when track at fltAlong with its bed at fltBed is deep in a tunnel, at least
## FLT_TUNNEL_COVER under a bed at fltOtherBed: then it doesn't count as track near the other
## (a later stretch may pass over it with no bridge, and neither shapes the other's ground).
func _buried(fltAlong: float, fltBed: float, fltOtherBed: float) -> bool:
	return fltOtherBed - fltBed >= FLT_TUNNEL_COVER and tunnel_inside(fltAlong) > FLT_TUNNEL_BURIED


## Number of tunnels planned so far, in order along the line.
func get_tunnel_count() -> int:
	return _arrTunnels.size()


func get_tunnel(intIndex: int) -> RailTunnel:
	if intIndex < 0 or intIndex >= _arrTunnels.size():
		return null
	return _arrTunnels[intIndex]


## 2 when node intI is along a platform (or just past either end), 1 in the INT_LEVEL_LEAD
## nodes before one, 0 elsewhere.
func _station_level(intI: int) -> int:
	var fltD := float(intI) * FLT_STEP
	for intK: int in range(_arrStations.size() - 1, -1, -1):
		var objStation := _arrStations[intK]
		if fltD > objStation.fltEnd + FLT_STEP:
			return 0
		if fltD >= objStation.fltStart - FLT_STEP:
			return 2
		if fltD >= objStation.fltStart - FLT_STEP - float(INT_LEVEL_LEAD) * FLT_STEP:
			return 1
	return 0


## Looks at the newly planned nodes as places for the next platform to start, once the
## line is fltStationSpacingMin to fltStationSpacingMax past the last one. A good site is
## straight or nearly (radius over 1000 m), the ground along it rising or falling under
## 10 m, gentle across, and near the height the line is heading for; after FLT_SITE_SEARCH a
## fair one will do (radius over 400 m, 20 m, steeper across, within 25 m of the line's
## height); after twice that a poor one (radius 300 m, within 40 m); after three times that,
## the next place there is.
func _look_for_station() -> void:
	var intPlatform := ceili(platform_length(_arrStations.size()) / FLT_STEP)
	var intLastStart := _vc2Pos.size() - 1 - intPlatform - INT_STATION_TAIL
	# The bed must not have reached the levelling lead yet.
	_intNextSite = maxi(_intNextSite, _vc2Pos.size() - INT_BED_LOOK + INT_LEVEL_LEAD + 1)
	while _intNextSite <= intLastStart:
		var intI := _intNextSite
		_intNextSite += 1
		var fltStart := float(intI) * FLT_STEP
		if fltStart < _fltNextStationAt:
			continue
		var fltPast := fltStart - _fltNextStationAt
		var intGrade := mini(floori(fltPast / FLT_SITE_SEARCH), 3)
		if intGrade < 3 and not _site_ok(intI, intPlatform, intGrade):
			continue
		var intMid := intI + floori(intPlatform / 2.0)
		_add_station(fltStart, _vc2Pos[intMid], _fltHeading[intMid])
		_intNextSite = intI + intPlatform + 1
		return


## -1 short, 0 normal or 1 long: the platform length of station intIndex, seeded (the
## first station's is normal).
func platform_kind(intIndex: int) -> int:
	if intIndex <= 0:
		return 0
	var rngLength := RandomNumberGenerator.new()
	rngLength.seed = hash(Vector3i(intSeed, intIndex, 5113))
	var fltPick := rngLength.randf()
	if fltPick < fltShortShare:
		return -1
	if fltPick < fltShortShare + fltLongShare:
		return 1
	return 0


## Platform length (m) of station intIndex. The site search looks at a platform once its
## nodes and INT_STATION_TAIL more are planned, while the bed is still INT_LEVEL_LEAD nodes
## short of it: that window is INT_BED_LOOK - INT_LEVEL_LEAD - 1 - INT_STATION_TAIL - platform
## nodes wide (5 nodes at 120 m, 2 at 150 m, so fewer spots are tried), and shut past 160 m.
func platform_length(intIndex: int) -> float:
	match platform_kind(intIndex):
		-1:
			return fltShortPlatform
		1:
			return minf(fltLongPlatform, float(INT_BED_LOOK - INT_LEVEL_LEAD - 2 - INT_STATION_TAIL) * FLT_STEP)
	return fltPlatformLength


## Is a platform starting at node intI a site of this grade (0 good, 1 fair, 2 poor)?
func _site_ok(intI: int, intPlatform: int, intGrade: int) -> bool:
	var arrRadius: Array[float] = [1000.0, 400.0, 300.0]
	var arrRange: Array[float] = [10.0, 20.0, 40.0]
	var arrCut: Array[float] = [10.0, 25.0, 40.0]
	var fltMaxCurve := 1.0 / arrRadius[intGrade]
	var fltLow := INF
	var fltHigh := -INF
	for intJ: int in range(intI - 2, intI + intPlatform + INT_STATION_TAIL + 1):
		if absf(_fltCurve[intJ]) > fltMaxCurve:
			return false
		fltLow = minf(fltLow, _fltGround[intJ])
		fltHigh = maxf(fltHigh, _fltGround[intJ])
	if fltHigh - fltLow > arrRange[intGrade]:
		return false
	# Near the height the line is heading for (no station deep in a cutting or high up).
	if absf(_fltGround[intI + floori(intPlatform / 2.0)] - _fltPlanBed) > arrCut[intGrade]:
		return false
	# Not where the line passes near itself (the yard would be levelled for both).
	for intJ: int in range(intI - 4, intI + intPlatform + INT_STATION_TAIL + 1, 4):
		if _near_old_track(_vc2Pos[intJ], intI - 40):
			return false
	var intMid := intI + floori(intPlatform / 2.0)
	var vc2Mid := _vc2Pos[intMid]
	var vc2Side := Vector2(-sin(_fltHeading[intMid]), cos(_fltHeading[intMid])) * 20.0
	var fltCross := absf(_ground(vc2Mid + vc2Side) - _ground(vc2Mid - vc2Side)) / 40.0
	return intGrade == 2 or fltCross < (0.2 if intGrade == 0 else 0.3)


## Adds a station whose platform starts at fltStart; vc2Mid is about where its middle is
## and fltA the heading there. The platform goes on the side where the ground is nearer the
## line's height (less earthwork for the yard).
func _add_station(fltStart: float, vc2Mid: Vector2, fltA: float) -> void:
	var objStation := RailStation.new()
	objStation.intIndex = _arrStations.size()
	objStation.fltStart = fltStart
	objStation.fltEnd = fltStart + platform_length(objStation.intIndex)
	objStation.intLengthKind = platform_kind(objStation.intIndex)
	var vc2Right := Vector2(-sin(fltA), cos(fltA)) * 15.0
	var fltG := _ground(vc2Mid)
	var fltRight := absf(_ground(vc2Mid + vc2Right) - fltG) + absf(_ground(vc2Mid + vc2Right * 1.6) - fltG)
	var fltLeft := absf(_ground(vc2Mid - vc2Right) - fltG) + absf(_ground(vc2Mid - vc2Right * 1.6) - fltG)
	objStation.intSide = 1 if fltRight <= fltLeft else -1
	objStation.strName = RailStation.make_name(intSeed, objStation.intIndex)
	var fltExtra := 0.0
	var rngKind := RandomNumberGenerator.new()
	rngKind.seed = hash(Vector3i(intSeed, objStation.intIndex, 911))
	var bolPlain := objStation.intIndex in [0, _intPlainStation, intEndStation] # Kept on the line itself.
	if not bolPlain and rngKind.randf() < fltSidingShare:
		# A siding station: the platform is beside a side track on the platform side, which
		# either rejoins the main line past the platform's far end or is a dead end.
		var rngLoop := RandomNumberGenerator.new()
		rngLoop.seed = hash(Vector3i(intSeed, objStation.intIndex, 913))
		var bolThrough := rngLoop.randf() < fltStationLoopShare
		var fltTo := objStation.fltEnd + FLT_SIDING_TAIL + (RailBranch.FLT_TURNOUT if bolThrough else 0.0)
		var objBranch := _add_branch(RailBranch.Kind.LOOP if bolThrough else RailBranch.Kind.SIDING, objStation.intSide,
				fltStart - RailBranch.FLT_TURNOUT - FLT_SIDING_LEAD, fltTo)
		objBranch.intStation = objStation.intIndex
		objStation.intBranch = objBranch.intIndex
		objStation.fltTrackOffset = objBranch.fltJoinAt
		fltExtra = RailBranch.FLT_SPACING
	_arrStations.append(objStation)
	_fltNextStationAt = objStation.fltEnd + _rngStations.randf_range(fltStationSpacingMin, fltStationSpacingMax)
	# Maybe a passing loop before the next station.
	_fltNextLoopAt = INF
	if objStation.intIndex > 0 and rngKind.randf() < fltLoopShare:
		_fltNextLoopAt = objStation.fltEnd + FLT_LOOP_AFTER
		_fltLoopBefore = _fltNextStationAt - RailBranch.FLT_TURNOUT - FLT_SIDING_LEAD - FLT_LOOP_ROOM
	_mtxLock.lock()
	var fltNew := _fltStationRanges.duplicate()
	fltNew.append_array([objStation.fltStart, objStation.fltEnd, float(objStation.intSide), fltExtra])
	_fltStationRanges = fltNew
	_mtxLock.unlock()


## Adds a branch beside the main line from main-line distance fltFrom (the points) to fltTo.
func _add_branch(enmKind: RailBranch.Kind, intOnSide: int, fltFrom: float, fltTo: float) -> RailBranch:
	var objBranch := RailBranch.new(self)
	objBranch.intIndex = _arrBranches.size()
	objBranch.enmKind = enmKind
	objBranch.intSide = intOnSide
	objBranch.fltJoinAt = fltFrom
	objBranch.fltLength = fltTo - fltFrom
	_arrBranches.append(objBranch)
	_sort_junctions()
	_mtxLock.lock()
	var fltNew := _fltBranchRanges.duplicate()
	fltNew.append_array([fltFrom, fltTo, float(intOnSide), RailBranch.FLT_SPACING, 1.0 if enmKind == RailBranch.Kind.LOOP else 0.0])
	_fltBranchRanges = fltNew
	_mtxLock.unlock()
	print("[RailRoute] %s on the %s from %.0f m to %.0f m" % ["siding" if enmKind == RailBranch.Kind.SIDING else "loop",
		"right" if intOnSide > 0 else "left", fltFrom, fltTo])
	return objBranch


## Looks at newly planned nodes for a passing loop, once the line is past _fltNextLoopAt: a
## stretch FLT_LOOP_LENGTH long that is straight or gently curved (radius over 500 m), not
## steep across, and clear of old track, ending before _fltLoopBefore. The loop goes on the
## side where the ground is nearer the line's height.
func _look_for_loop() -> void:
	if _fltNextLoopAt == INF:
		return
	var intNodes := ceili(FLT_LOOP_LENGTH / FLT_STEP)
	var intFirst := ceili(_fltNextLoopAt / FLT_STEP)
	while intFirst + intNodes + 2 < _vc2Pos.size():
		if float(intFirst + intNodes) * FLT_STEP > _fltLoopBefore:
			_fltNextLoopAt = INF # No room before the next station: no loop this time.
			return
		if _loop_site_ok(intFirst, intNodes):
			var intMid := intFirst + floori(float(intNodes) * 0.5)
			var vc2Right := Vector2(-sin(_fltHeading[intMid]), cos(_fltHeading[intMid])) * 12.0
			var fltG := _fltGround[intMid]
			var vc2Mid := _vc2Pos[intMid]
			var intOnSide := 1 if absf(_ground(vc2Mid + vc2Right) - fltG) <= absf(_ground(vc2Mid - vc2Right) - fltG) else -1
			_add_branch(RailBranch.Kind.LOOP, intOnSide, float(intFirst) * FLT_STEP, float(intFirst + intNodes) * FLT_STEP)
			_fltNextLoopAt = INF
			return
		intFirst += 2
		_fltNextLoopAt = float(intFirst) * FLT_STEP


func _loop_site_ok(intI: int, intNodes: int) -> bool:
	for intJ: int in range(intI, intI + intNodes + 1):
		if absf(_fltCurve[intJ]) > 1.0 / 500.0:
			return false
	for intJ: int in range(intI, intI + intNodes + 1, 4):
		if _near_old_track(_vc2Pos[intJ], intI - 40):
			return false
		var vc2Side := Vector2(-sin(_fltHeading[intJ]), cos(_fltHeading[intJ])) * 15.0
		if absf(_ground(_vc2Pos[intJ] + vc2Side) - _ground(_vc2Pos[intJ] - vc2Side)) / 30.0 > 0.35:
			return false
	return true


## Adds segment intI (node intI to intI + 1) to every bucket within FLT_REACH of it.
## Call with the lock held.
func _register_segment(intI: int) -> void:
	var vc2A := _vc2Pos[intI]
	var vc2B := _vc2Pos[intI + 1]
	for vc2iKey: Vector2i in _segment_buckets(intI):
		var fltOld: PackedFloat32Array = _dicBuckets.get(vc2iKey, PackedFloat32Array())
		var fltNew := fltOld.duplicate() # Readers may hold the old one: never change it.
		fltNew.append_array([vc2A.x, vc2A.y, vc2B.x, vc2B.y, _fltBed[intI], _fltBed[intI + 1], float(intI)])
		_dicBuckets[vc2iKey] = fltNew
		var vc2iSquare := near_square((float(vc2iKey.x) + 0.5) * FLT_BUCKET, (float(vc2iKey.y) + 0.5) * FLT_BUCKET)
		if not _dicNearSquares.has(vc2iSquare):
			var dicNew := _dicNearSquares.duplicate() # Readers may hold the old one: never change it.
			dicNew[vc2iSquare] = true
			_dicNearSquares = dicNew


static func near_square(fltX: float, fltZ: float) -> Vector2i:
	return Vector2i(floori(fltX / FLT_NEAR_SQUARE), floori(fltZ / FLT_NEAR_SQUARE))


## The near_square()s with any track within FLT_REACH, as laid so far. Read it on any thread,
## never change it. In every other square the track queries find nothing.
func get_near_squares() -> Dictionary:
	_mtxLock.lock()
	var dicSquares := _dicNearSquares
	_mtxLock.unlock()
	return dicSquares


## The buckets within FLT_REACH of segment intI.
func _segment_buckets(intI: int) -> Array[Vector2i]:
	var vc2A := _vc2Pos[intI]
	var vc2B := _vc2Pos[intI + 1]
	var intX0 := floori((minf(vc2A.x, vc2B.x) - FLT_REACH) / FLT_BUCKET)
	var intX1 := floori((maxf(vc2A.x, vc2B.x) + FLT_REACH) / FLT_BUCKET)
	var intZ0 := floori((minf(vc2A.y, vc2B.y) - FLT_REACH) / FLT_BUCKET)
	var intZ1 := floori((maxf(vc2A.y, vc2B.y) + FLT_REACH) / FLT_BUCKET)
	var arrKeys: Array[Vector2i] = []
	for intZ: int in range(intZ0, intZ1 + 1):
		for intX: int in range(intX0, intX1 + 1):
			arrKeys.append(Vector2i(intX, intZ))
	return arrKeys


func _bucket(fltX: float, fltZ: float) -> PackedFloat32Array:
	var vc2iKey := Vector2i(floori(fltX / FLT_BUCKET), floori(fltZ / FLT_BUCKET))
	_mtxLock.lock()
	var fltSegs: PackedFloat32Array = _dicBuckets.get(vc2iKey, PackedFloat32Array())
	_mtxLock.unlock()
	return fltSegs


func _near_old_track(vc2P: Vector2, intBefore: int) -> bool:
	if intBefore <= 0:
		return false
	var fltSegs := _bucket(vc2P.x, vc2P.y)
	for intS: int in range(0, fltSegs.size(), INT_STRIDE):
		if int(fltSegs[intS + 6]) < intBefore:
			return true
	return false


## Look-ahead cost of being at vc2P heading fltA with a rough bed of fltBed, near track
## laid before node intBefore: a little anywhere near it (as before crossings were handled),
## a little more where it is too close to leave room for a wall between the two beds but
## crosses at a good angle, and a lot where it runs along or beside it at a shallow angle or
## through an old station yard.
## Consecutive segments are FLT_STEP long and their beds at most _fltBedStep apart, so from one
## that is well clear it skips the next ones that can't be close enough to matter either.
func _old_track_cost(vc2P: Vector2, fltA: float, fltBed: float, intBefore: int) -> float:
	if intBefore <= 0:
		return 0.0
	var fltSegs := _bucket(vc2P.x, vc2P.y)
	var bolNear := false
	var fltClash := 0.0
	var vc2Dir := Vector2(cos(fltA), sin(fltA))
	var fltOwnFlat := fltFormationHalfWidth + fltShoulderWidth
	# The widest flat_half_width() can be anywhere (a station yard beside a siding).
	var fltWidest := maxf(fltYardWidth, fltOwnFlat) + RailBranch.FLT_SPACING
	var intSize := fltSegs.size()
	var intS := -INT_STRIDE
	while true:
		intS += INT_STRIDE
		# Segments are in the order they were laid, so the rest are too new as well.
		if intS >= intSize or int(fltSegs[intS + 6]) >= intBefore:
			break
		if not bolNear:
			if _buried(fltSegs[intS + 6] * FLT_STEP, fltSegs[intS + 4], fltBed):
				continue
			bolNear = true
		var vc2C := Vector2(fltSegs[intS], fltSegs[intS + 1])
		var vc2S := Vector2(fltSegs[intS + 2], fltSegs[intS + 3]) - vc2C
		var fltT := clampf((vc2P - vc2C).dot(vc2S) / maxf(vc2S.length_squared(), 0.0001), 0.0, 1.0)
		var fltD := vc2P.distance_to(vc2C + vc2S * fltT)
		var fltOldBed := lerpf(fltSegs[intS + 4], fltSegs[intS + 5], fltT)
		var fltWall := absf(fltBed - fltOldBed) / FLT_WALL_STEEP + 2.0
		var fltSpare := fltD - fltOwnFlat - fltWidest - fltWall
		if fltSpare >= 0.0:
			# Room enough even beside the widest yard: skip the flat lookup, and the next
			# segments of the same stretch that must have room too (1 m kept for rounding).
			var fltBedDrift := _fltBedStep / FLT_WALL_STEEP
			var intSkip := floori((fltSpare - fltBedDrift - 1.0) / (FLT_STEP + fltBedDrift))
			var intTo := intS + intSkip * INT_STRIDE
			if intSkip > 0 and intTo < intSize and int(fltSegs[intTo + 6]) == int(fltSegs[intS + 6]) + intSkip:
				intS = intTo
			continue
		if _buried(fltSegs[intS + 6] * FLT_STEP, fltSegs[intS + 4], fltBed):
			continue
		var fltSide := 1.0 if (vc2P - vc2C).dot(Vector2(-vc2S.y, vc2S.x)) >= 0.0 else -1.0
		var fltOldFlat := flat_half_width(Vector4(fltD, fltOldBed, (fltSegs[intS + 6] + fltT) * FLT_STEP, fltSide))
		var fltRoom := fltD - fltOwnFlat - fltOldFlat
		if fltRoom >= fltWall:
			continue
		var bolYard := fltOldFlat > fltOwnFlat + 0.01
		if not bolYard and absf(vc2S.normalized().dot(vc2Dir)) < FLT_CROSS_COS:
			fltClash = maxf(fltClash, FLT_CROSS_COST)
		elif fltRoom < 0.0:
			fltClash = FLT_ON_TOP_COST
			break # It can't cost more than this.
		else:
			fltClash = maxf(fltClash, lerpf(FLT_ON_TOP_COST, FLT_CLASH_COST, fltRoom / fltWall))
	return (60.0 if bolNear else 0.0) + fltClash


## Where the bed is settled up to: Vector2(bed height, metres along the line), the end of the
## last crossing's plan, or else the last bed laid. It climbs or falls from there.
func _held_bed() -> Vector2:
	if _fltBed.is_empty():
		return Vector2(_fltPlanBed, 0.0)
	var intLast := _fltBed.size() - 1
	var vc2Held := Vector2(_fltBed[intLast], float(intLast) * FLT_STEP)
	for objCross: RailCrossing in _arrPending:
		var intEnd := objCross.intProfileStart + objCross.fltProfile.size() - 1
		if not objCross.fltProfile.is_empty() and float(intEnd) * FLT_STEP > vc2Held.y:
			vc2Held = Vector2(objCross.fltProfile[objCross.fltProfile.size() - 1], float(intEnd) * FLT_STEP)
	return vc2Held


## The look-ahead's version of _plan_crossings(), for each old stretch crossed on the way from
## vc2From to vc2To (fltDist metres along): can the bed get from vc2Held (_held_bed()) to level
## with it, or to a bridge's clearance over or under it, within the grade limit? Returns the held
## bed after them, with its distance negative when one of them can't be done.
func _hold_crossings(vc2From: Vector2, vc2To: Vector2, fltBed: float, fltDist: float, vc2Held: Vector2, intBefore: int) -> Vector2:
	var fltSegs := _bucket(vc2To.x, vc2To.y)
	var vc2R := vc2To - vc2From
	var bolTight := false
	for intS: int in range(0, fltSegs.size(), INT_STRIDE):
		if int(fltSegs[intS + 6]) >= intBefore:
			break
		var vc2C := Vector2(fltSegs[intS], fltSegs[intS + 1])
		var vc2S := Vector2(fltSegs[intS + 2], fltSegs[intS + 3]) - vc2C
		var fltDen := vc2R.cross(vc2S)
		if absf(fltDen) < 0.000001:
			continue
		var fltT := (vc2C - vc2From).cross(vc2S) / fltDen
		var fltU := (vc2C - vc2From).cross(vc2R) / fltDen
		if fltT < 0.0 or fltT >= 1.0 or fltU < 0.0 or fltU >= 1.0 or _buried(fltSegs[intS + 6] * FLT_STEP, fltSegs[intS + 4], fltBed):
			continue
		var fltAt := fltDist - (1.0 - fltT) * FLT_LOOK_STEP
		var fltOldBed := lerpf(fltSegs[intS + 4], fltSegs[intS + 5], fltU)
		var fltSin := absf(fltDen) / maxf(vc2R.length() * vc2S.length(), 0.0001)
		var fltHold := clampf(ceilf(4.0 / maxf(fltSin, 0.1) / FLT_STEP), 1.0, 4.0) * FLT_STEP
		# How far the bed can rise or fall by then, with a little lost to easing the grade.
		var fltReach := maxf(absf(fltAt - vc2Held.y) - fltHold - FLT_REACH_EASE, 0.0) * fltMaxGrade
		var fltLow := vc2Held.x - fltReach
		var fltHigh := vc2Held.x + fltReach
		var fltOwn := clampf(fltBed, fltLow, fltHigh) # Where it would go on its own.
		# The old bed's own slope along this way: it has to be met or cleared from where the hold starts.
		var fltSlope := (fltSegs[intS + 5] - fltSegs[intS + 4]) / maxf(vc2S.length(), 0.001) * vc2R.normalized().dot(vc2S.normalized()) * fltHold
		fltOldBed -= fltSlope
		var fltLift := RailCrossing.FLT_CLEARANCE + 0.4
		var fltNew := fltOwn
		if absf(fltOwn - fltOldBed) < fltLift:
			# Too close: level, over or under, whichever is nearest and can be reached.
			var fltMove := INF
			for fltOff: float in [0.0, fltLift, -fltLift]:
				var fltAim := fltOldBed + fltOff
				# (Level it has to come in on the old bed's slope as well, which takes more room.)
				var fltSlack := -1.0 if fltOff == 0.0 else 0.2
				if fltAim < fltLow - fltSlack or fltAim > fltHigh + fltSlack or (fltOff == 0.0 and fltSin * fltSin < 1.0 - FLT_CROSS_COS * FLT_CROSS_COS):
					continue
				var fltThis := absf(fltAim - fltOwn) - (FLT_LEVEL_SNAP if fltOff == 0.0 else 0.0)
				if fltThis < fltMove:
					fltMove = fltThis
					fltNew = fltAim + fltSlope * 2.0
			bolTight = bolTight or fltMove == INF
		vc2Held = Vector2(fltNew, maxf(fltAt + fltHold, vc2Held.y))
	return Vector2(vc2Held.x, -vc2Held.y if bolTight else vc2Held.y)


## Looks for old track that the segment ending at node intN crosses, and adds a crossing
## for each (to be steered for as the bed is laid).
func _find_crossings(intN: int) -> void:
	if intN < 1:
		return
	var vc2A := _vc2Pos[intN - 1]
	var vc2R := _vc2Pos[intN] - vc2A
	var vc2Mid := vc2A + vc2R * 0.5
	var fltSegs := _bucket(vc2Mid.x, vc2Mid.y)
	for intS: int in range(0, fltSegs.size(), INT_STRIDE):
		var intOld := int(fltSegs[intS + 6])
		if intOld >= intN - INT_STRETCH_GAP or _buried(float(intOld) * FLT_STEP, fltSegs[intS + 4], _fltPlanBed):
			continue
		var vc2C := Vector2(fltSegs[intS], fltSegs[intS + 1])
		var vc2S := Vector2(fltSegs[intS + 2], fltSegs[intS + 3]) - vc2C
		var fltDen := vc2R.cross(vc2S)
		if absf(fltDen) < 0.000001:
			continue
		var vc2CA := vc2C - vc2A
		var fltT := vc2CA.cross(vc2S) / fltDen
		var fltU := vc2CA.cross(vc2R) / fltDen
		if fltT < 0.0 or fltT >= 1.0 or fltU < 0.0 or fltU >= 1.0:
			continue
		var objCross := RailCrossing.new()
		objCross.fltNewAt = (float(intN - 1) + fltT) * FLT_STEP
		objCross.fltOldAt = (float(intOld) + fltU) * FLT_STEP
		objCross.vc2At = vc2A + vc2R * fltT
		objCross.fltOldBed = lerpf(fltSegs[intS + 4], fltSegs[intS + 5], fltU)
		var fltCos := vc2R.normalized().dot(vc2S.normalized())
		objCross.bolOldWay = _bytChoices.size() <= _intOldWayTo
		objCross.fltAngle = acos(clampf(absf(fltCos), 0.0, 1.0))
		objCross.fltPlaneGrade = (fltSegs[intS + 5] - fltSegs[intS + 4]) / maxf(vc2S.length(), 0.001) * fltCos
		if objCross.bolOldWay:
			_plan_crossing(objCross)
			_arrPending.append(objCross)
		else:
			_arrPending.append(objCross)
			_plan_crossings()


## Plans the beds into and across every crossing waiting to be laid, together, from the bed laid
## so far, so that where they bunch each leaves the next one within reach. At each the line can be
## level (when within FLT_LEVEL_SNAP of where it would go on its own that wins), over or under by
## the clearance or a little more (ARR_LIFT_MORE), or further away still where it would go on its
## own or where another of them needs it. Of all the ways through it keeps the INT_PLANS_KEPT cheapest from one crossing to the next.
func _plan_crossings() -> void:
	var intLaid := _fltBed.size()
	var intStart := intLaid
	var fltBed := _fltBed[intLaid - 1]
	var fltGrade := (fltBed - _fltBed[intLaid - 2]) / FLT_STEP if intLaid >= 2 else 0.0
	var arrTodo: Array[RailCrossing] = []
	for objCross: RailCrossing in _arrPending:
		if not objCross.bolOldWay:
			# (Not one the bed is already all the way across.)
			if intLaid <= ceili(objCross.fltNewAt / FLT_STEP) + _crossing_hold(objCross):
				arrTodo.append(objCross)
		elif objCross.fltProfile.size() >= 2 and objCross.intProfileStart + objCross.fltProfile.size() > intStart:
			# Planned the old way: carry on from its end.
			intStart = objCross.intProfileStart + objCross.fltProfile.size()
			fltBed = objCross.fltProfile[objCross.fltProfile.size() - 1]
			fltGrade = (fltBed - objCross.fltProfile[objCross.fltProfile.size() - 2]) / FLT_STEP
	# Each way so far: [cost, bed heights from intStart on, how many of them at each crossing's end, mode at each].
	var arrWays: Array[Array] = [[0.0, PackedFloat32Array(), PackedInt32Array(), PackedInt32Array()]]
	var fltLift := RailCrossing.FLT_CLEARANCE + 0.4
	for objCross: RailCrossing in arrTodo:
		var intHold := _crossing_hold(objCross)
		var intFrom := maxi(floori(objCross.fltNewAt / FLT_STEP) - intHold, intStart)
		var intTo := ceili(objCross.fltNewAt / FLT_STEP) + intHold
		var fltNatural := _natural_at(intFrom, intTo) - objCross.fltOldBed
		var arrAims: Array[float] = [0.0]
		for fltMore: float in ARR_LIFT_MORE:
			arrAims.append(fltLift + fltMore)
			arrAims.append(-fltLift - fltMore)
		if absf(fltNatural) > fltLift + ARR_LIFT_MORE[-1]:
			arrAims.append(fltNatural)
		# Or where one of the others is level or cleared: right beside this one it has to be both.
		for objOther: RailCrossing in arrTodo:
			for fltOff: float in [0.0, fltLift + 0.5, -fltLift - 0.5]:
				var fltAim := objOther.fltOldBed + fltOff - objCross.fltOldBed
				if objOther != objCross and absf(fltAim) > fltLift:
					arrAims.append(fltAim)
		var arrNext: Array[Array] = []
		for arrWay: Array in arrWays:
			var fltWay: PackedFloat32Array = arrWay[1]
			var intHave := fltWay.size()
			var fltB := fltWay[intHave - 1] if intHave > 0 else fltBed
			var fltG := fltGrade
			if intHave > 0:
				fltG = (fltB - (fltWay[intHave - 2] if intHave > 1 else fltBed)) / FLT_STEP
			for fltAim: float in arrAims:
				var intMode := int(signf(fltAim))
				var fltNew := fltWay.duplicate()
				fltNew.append_array(_crossing_profile(objCross, intStart + intHave, maxi(intFrom, intStart + intHave), intTo, fltB, fltG, fltAim, intMode != 0))
				var fltMiss := 0.0
				for intJ: int in range(intFrom, intTo + 1):
					var fltOut := fltNew[intJ - intStart] - _plane_at(objCross, intJ) - fltLift * float(intMode)
					fltMiss = maxf(fltMiss, absf(fltOut) if intMode == 0 else -fltOut * float(intMode))
				var fltCost := absf(fltAim - fltNatural)
				if intMode == 0:
					fltCost -= FLT_LEVEL_SNAP
					if absf(cos(objCross.fltAngle)) > FLT_CROSS_COS:
						fltCost += FLT_CANT_REACH # Too shallow for a diamond crossing.
				if fltMiss > (RailCrossing.FLT_LEVEL_TOLERANCE * 0.5 if intMode == 0 else 0.3):
					fltCost += FLT_CANT_REACH + fltMiss * 10.0
				var intEnds: PackedInt32Array = (arrWay[2] as PackedInt32Array).duplicate()
				intEnds.append(fltNew.size())
				var intModes: PackedInt32Array = (arrWay[3] as PackedInt32Array).duplicate()
				intModes.append(intMode)
				arrNext.append([float(arrWay[0]) + fltCost, fltNew, intEnds, intModes])
		arrNext.sort_custom(func(arrA: Array, arrB: Array) -> bool: return float(arrA[0]) < float(arrB[0]))
		arrWays = arrNext.slice(0, INT_PLANS_KEPT)
	var fltBest: PackedFloat32Array = arrWays[0][1]
	var intAt := 0
	for intC: int in arrTodo.size():
		var objCross := arrTodo[intC]
		var intEnd: int = arrWays[0][2][intC]
		objCross.intProfileStart = intStart + intAt
		objCross.fltProfile = fltBest.slice(intAt, intEnd)
		objCross.fltProfileBase = fltBest[intAt - 1] if intAt > 0 else fltBed
		objCross.intProfileMode = arrWays[0][3][intC]
		objCross.enmKind = RailCrossing.Kind.LEVEL if objCross.intProfileMode == 0 else RailCrossing.Kind.BRIDGE
		objCross.fltNewBed = objCross.fltOldBed + fltLift * float(objCross.intProfileMode)
		intAt = intEnd


## Nodes either side of a crossing that its bed is held for.
func _crossing_hold(objCross: RailCrossing) -> int:
	return clampi(ceili(4.0 / maxf(sin(objCross.fltAngle), 0.1) / FLT_STEP), 1, 4)


## About where the line would go on its own at nodes intFrom to intTo: the ground there.
func _natural_at(intFrom: int, intTo: int) -> float:
	var fltNatural := 0.0
	var intCount := 0
	for intJ: int in range(maxi(intFrom - 6, 0), mini(intTo + 1, _fltGround.size())):
		fltNatural += _fltGround[intJ]
		intCount += 1
	return fltNatural / float(maxi(intCount, 1))


## The way crossings were planned before _plan_crossings(), each on its own, kept for lines saved
## then (keep_old_way()): level, over or under for a crossing just found, whichever is nearest to
## where the line would go, and a smooth way there from the last bed height and grade. Don't
## change what it does.
func _plan_crossing(objCross: RailCrossing) -> void:
	var intStart := _fltBed.size()
	var fltB0 := _fltBed[intStart - 1]
	var fltG0 := (fltB0 - _fltBed[intStart - 2]) / FLT_STEP if intStart >= 2 else 0.0
	# Another crossing just before this one: carry on from the end of its plan.
	for objOther: RailCrossing in _arrPending:
		var intEnd := objOther.intProfileStart + objOther.fltProfile.size()
		if objOther != objCross and objOther.fltProfile.size() >= 2 and intEnd > intStart:
			intStart = intEnd
			fltB0 = objOther.fltProfile[objOther.fltProfile.size() - 1]
			fltG0 = (fltB0 - objOther.fltProfile[objOther.fltProfile.size() - 2]) / FLT_STEP
	var fltC := objCross.fltNewAt / FLT_STEP
	var intHold := _crossing_hold(objCross)
	var intFrom := maxi(floori(fltC) - intHold, intStart + 2)
	var intTo := ceili(fltC) + intHold
	var fltNatural := _natural_at(intFrom, intTo)
	var fltLift := RailCrossing.FLT_CLEARANCE + 0.4
	var fltBestCost := INF
	for fltOff: float in [0.0, fltLift, -fltLift]:
		var arrProfile := _crossing_profile(objCross, intStart, intFrom, intTo, fltB0, fltG0, fltOff, false)
		var fltMiss := 0.0
		for intJ: int in range(intFrom, intTo + 1):
			var fltOut := arrProfile[intJ - intStart] - (_plane_at(objCross, intJ) + fltOff)
			if fltOff != 0.0:
				fltOut = minf(fltOut * signf(fltOff), 0.0) # Further away is fine for a bridge.
			fltMiss = maxf(fltMiss, absf(fltOut))
		var fltCost := absf(objCross.fltOldBed + fltOff - fltNatural)
		var intMode := 0
		if fltOff == 0.0:
			fltCost -= FLT_LEVEL_SNAP
			if absf(cos(objCross.fltAngle)) > FLT_CROSS_COS:
				fltCost += FLT_CANT_REACH # Too shallow for a diamond crossing.
		else:
			intMode = 1 if fltOff > 0.0 else -1
			if (fltNatural - objCross.fltOldBed - fltOff) * float(intMode) >= 0.0:
				fltCost = 0.0 # Clears on its own.
		# Can't get there from here in time.
		if fltMiss > (RailCrossing.FLT_LEVEL_TOLERANCE * 0.5 if intMode == 0 else 0.3):
			fltCost += FLT_CANT_REACH + fltMiss
		if fltCost < fltBestCost:
			fltBestCost = fltCost
			objCross.fltProfile = arrProfile
			objCross.intProfileStart = intStart
			objCross.fltProfileBase = fltB0
			objCross.intProfileMode = intMode
			objCross.enmKind = RailCrossing.Kind.LEVEL if intMode == 0 else RailCrossing.Kind.BRIDGE
			objCross.fltNewBed = objCross.fltOldBed + fltOff


## The newer bed from node intStart (after a bed of fltB0 at a grade of fltG0) to intTo, one
## height per node: heading for the old track's plane plus fltOff at intFrom and then along it,
## within the grade limit and FLT_CROSS_BEND. With bolSettle it runs on beside the plane once it
## is clear of it, instead of going back to fltOff exactly (and past it).
func _crossing_profile(objCross: RailCrossing, intStart: int, intFrom: int, intTo: int, fltB0: float, fltG0: float, fltOff: float, bolSettle: bool) -> PackedFloat32Array:
	var arrProfile := PackedFloat32Array()
	var fltBed := fltB0
	var fltGrade := fltG0
	for intJ: int in range(intStart, intTo + 1):
		var intAim := maxi(intJ, intFrom)
		var fltAim := _plane_at(objCross, intAim) + fltOff
		var fltWant := (fltAim - fltBed) / (float(intAim - intJ + 1) * FLT_STEP)
		if intAim > intJ:
			# Leave room to bend onto the plane's own grade by the time it gets there.
			var fltRoomToBend := FLT_CROSS_BEND * float(intAim - intJ)
			fltWant = clampf(fltWant, objCross.fltPlaneGrade - fltRoomToBend, objCross.fltPlaneGrade + fltRoomToBend)
		elif bolSettle and (fltBed - fltAim) * signf(fltOff) > 0.0:
			fltWant = objCross.fltPlaneGrade
		fltGrade = clampf(clampf(fltWant, fltGrade - FLT_CROSS_BEND, fltGrade + FLT_CROSS_BEND), -fltMaxGrade, fltMaxGrade)
		fltBed += fltGrade * FLT_STEP
		arrProfile.append(fltBed)
	return arrProfile


## The older track's bed (on its plane, see RailCrossing.fltPlaneGrade) at node intNode of
## the newer track.
func _plane_at(objCross: RailCrossing, intNode: int) -> float:
	return objCross.fltOldBed + objCross.fltPlaneGrade * (float(intNode) * FLT_STEP - objCross.fltNewAt)


## Once the newer bed is laid past it: what the crossing turned out as, and for a bridge,
## where the deck starts and ends on the upper track.
func _finish_crossing(objCross: RailCrossing) -> void:
	var fltF := objCross.fltNewAt / FLT_STEP
	var intI := floori(fltF)
	objCross.fltNewBed = lerpf(_fltBed[intI], _fltBed[intI + 1], fltF - float(intI))
	var fltGap := objCross.get_clearance()
	if fltGap <= RailCrossing.FLT_LEVEL_TOLERANCE:
		objCross.enmKind = RailCrossing.Kind.LEVEL
	else:
		objCross.enmKind = RailCrossing.Kind.BRIDGE
		objCross.bolTight = fltGap < RailCrossing.FLT_CLEARANCE - 0.05
	objCross.intIndex = _arrCrossings.size()
	_arrCrossings.append(objCross)
	if objCross.enmKind == RailCrossing.Kind.BRIDGE:
		# Its ends are measured by the next look-ahead (measure_spans()), off the main thread.
		_arrSpanWait.append(objCross)
	else:
		objCross.bolMeasured = true
		_print_crossing(objCross)


## Measures the ends of bridges finished since the last call (a few ms each). choose_curve()
## calls it first, so it runs on the planner's worker thread during a ride; call it yourself
## after your last plan_step() if you need every bridge measured.
func measure_spans() -> void:
	while not _arrSpanWait.is_empty():
		var objCross: RailCrossing = _arrSpanWait.pop_front()
		objCross.fltSpanFrom = _span_end(objCross.upper_at(), -1.0) - FLT_SPAN_PAD
		objCross.fltSpanTo = _span_end(objCross.upper_at(), 1.0) + FLT_SPAN_PAD
		objCross.bolMeasured = true
		_print_crossing(objCross)


func _print_crossing(objCross: RailCrossing) -> void:
	print("[RailRoute] %s at %.0f m over %.0f m, %.0f deg, %.2f m bed to bed%s" % [
		"level crossing" if objCross.enmKind == RailCrossing.Kind.LEVEL else "bridge %.0f m long" % (objCross.fltSpanTo - objCross.fltSpanFrom),
		objCross.fltNewAt, objCross.fltOldAt, rad_to_deg(objCross.fltAngle), objCross.get_clearance(), " (TIGHT)" if objCross.bolTight else ""])


## Walks along the line from fltAt (going fltDir) to where the levelled ground comes back up
## to the bed across the whole formation (centre and both edges), and stays up for
## FLT_SPAN_CONFIRM metres: the end of the bridge.
## Walks in FLT_SPAN_COARSE steps first, then again in FLT_SPAN_STEP steps from the last gap
## it found (about a quarter of the work of walking it all finely: this runs on the main
## thread while the line is planned during a ride).
func _span_end(fltAt: float, fltDir: float) -> float:
	var fltCoarse := _span_walk(fltAt, fltAt, fltDir, FLT_SPAN_COARSE)
	return _span_walk(fltAt, fltCoarse, fltDir, FLT_SPAN_STEP)


## One walk for _span_end(): from fltFrom in steps of fltStep, the last gap found (or
## fltFrom) once FLT_SPAN_CONFIRM metres show none, at most FLT_SPAN_SEARCH from fltAt.
func _span_walk(fltAt: float, fltFrom: float, fltDir: float, fltStep: float) -> float:
	var fltEnd := fltFrom
	var fltNext := fltFrom
	while absf(fltNext - fltAt) < FLT_SPAN_SEARCH and absf(fltNext - fltEnd) < FLT_SPAN_CONFIRM:
		fltNext += fltDir * fltStep
		if fltNext <= 0.0 or fltNext >= get_length():
			break
		if _span_gap(fltNext):
			fltEnd = fltNext
	return fltEnd


## True where the levelled ground at fltS (centre, +-2 m or the flat's edges) is below the bed.
func _span_gap(fltS: float) -> bool:
	var fltEdge := fltFormationHalfWidth + fltShoulderWidth - 0.5
	var vc3P := sample_point(fltS)
	var vc3Fwd := sample_forward(fltS)
	var vc3Side := Vector3(-vc3Fwd.z, 0.0, vc3Fwd.x).normalized()
	for fltOff: float in [0.0, 2.0, -2.0, fltEdge, -fltEdge]:
		var vc3Q := vc3P + vc3Side * fltOff
		if shape_ground(vc3Q.x, vc3Q.z, _ground(Vector2(vc3Q.x, vc3Q.z))) < vc3P.y - fltFormationDrop - FLT_SPAN_GAP:
			return true
	return false


func _add_node(vc2P: Vector2, fltA: float, fltK: float) -> void:
	var fltG := _ground(vc2P)
	_mtxLock.lock()
	_vc2Pos.append(vc2P)
	_fltHeading.append(fltA)
	_fltCurve.append(fltK)
	_fltGround.append(fltG)
	_mtxLock.unlock()


func _ground(vc2P: Vector2) -> float:
	return cbGround.call(vc2P.x, vc2P.y)


func _slope(vc2P: Vector2, fltR: float) -> float:
	var fltDx := _ground(vc2P + Vector2(fltR, 0.0)) - _ground(vc2P - Vector2(fltR, 0.0))
	var fltDz := _ground(vc2P + Vector2(0.0, fltR)) - _ground(vc2P - Vector2(0.0, fltR))
	return Vector2(fltDx, fltDz).length() / (2.0 * fltR)


# ---------------------------------------------------------------- along the line (main thread)

## Metres of finished line (with bed heights) from the buffer stop.
func get_length() -> float:
	return float(maxi(_fltBed.size() - 1, 0)) * FLT_STEP


## Metres of line planned (positions only; the bed follows INT_BED_LOOK nodes behind).
func get_planned_length() -> float:
	return float(maxi(_vc2Pos.size() - 1, 0)) * FLT_STEP


## World position of the bed (top of the levelled ground) on the centre line at fltS.
func sample_point(fltS: float) -> Vector3:
	var arrAt := _span(fltS)
	var intI: int = arrAt[0]
	var fltT: float = arrAt[1]
	var vc2P := _hermite(intI, fltT)
	return Vector3(vc2P.x, lerpf(_fltBed[intI], _fltBed[intI + 1], fltT), vc2P.y)


## Unit direction of travel (towards larger distances) at fltS, including the grade.
func sample_forward(fltS: float) -> Vector3:
	var arrAt := _span(fltS)
	var intI: int = arrAt[0]
	var fltT: float = arrAt[1]
	var vc2D := _hermite_tangent(intI, fltT).normalized()
	var fltGrade := (_fltBed[intI + 1] - _fltBed[intI]) / FLT_STEP
	return Vector3(vc2D.x, fltGrade, vc2D.y).normalized()


## Rise over run at fltS (positive = uphill going forward).
func grade_at(fltS: float) -> float:
	var arrAt := _span(fltS)
	var intI: int = arrAt[0]
	return (_fltBed[intI + 1] - _fltBed[intI]) / FLT_STEP


## 1 / radius at fltS (0 on a straight).
func curve_at(fltS: float) -> float:
	var arrAt := _span(fltS)
	var intI: int = arrAt[0]
	return lerpf(_fltCurve[intI], _fltCurve[intI + 1], arrAt[1])


## Natural ground height minus bed height at fltS: + is a cutting, - an embankment.
func cut_at(fltS: float) -> float:
	var arrAt := _span(fltS)
	var intI: int = arrAt[0]
	var fltT: float = arrAt[1]
	return lerpf(_fltGround[intI] - _fltBed[intI], _fltGround[intI + 1] - _fltBed[intI + 1], fltT)


## Just past a fork this side's sleepers would lie across the other side's.
func has_sleeper(fltS: float) -> bool:
	var fltPast := fltS - float(_intTwinFrom) * FLT_STEP
	if _intTwinFrom < 0 or fltPast <= 0.0 or fltPast > 200.0:
		return true
	var objTwin := _wrfTwin.get_ref() as RailRoute
	return objTwin == null or sample_point(fltS).distance_to(objTwin.sample_point(fltS)) >= 1.45


## Number of stations planned so far.
func get_station_count() -> int:
	return _arrStations.size()


func get_station(intIndex: int) -> RailStation:
	if intIndex >= RailBranch.INT_SPUR_BASE:
		var objSpur := get_branch(intIndex)
		return objSpur.objSpurStation if objSpur != null else null
	if intIndex < 0 or intIndex >= _arrStations.size():
		return null
	return _arrStations[intIndex]


## The station whose platform the stretch fltBack to fltFront (m along the line) stands
## beside, or null.
func station_holding(fltBack: float, fltFront: float) -> RailStation:
	for objStation: RailStation in _arrStations:
		if objStation.fltStart > fltFront + 10.0:
			return null
		if objStation.holds(fltBack, fltFront):
			return objStation
	return null


## The next station ahead of fltLead (the leading end of the train) going in intDirection,
## or null (none planned yet, or none behind when going backwards).
func station_ahead(fltLead: float, intDirection: int) -> RailStation:
	if intDirection > 0:
		for objStation: RailStation in _arrStations:
			if objStation.stop_at(1) > fltLead - 1.0:
				return objStation
		return null
	for intK: int in range(_arrStations.size() - 1, -1, -1):
		if _arrStations[intK].stop_at(-1) < fltLead + 1.0:
			return _arrStations[intK]
	return null


## Stations on one track (-1 the main line, else a branch) holding the stretch fltBack to
## fltFront (main-line distances, or beside-the-main-line distances on a branch), or null.
func station_holding_on(intTrack: int, fltBack: float, fltFront: float) -> RailStation:
	if intTrack >= 0:
		var objBranch := get_branch(intTrack)
		var objOn := get_station(objBranch.intStation) if objBranch != null else null
		return objOn if objOn != null and objOn.holds(fltBack, fltFront) else null
	for objStation: RailStation in _arrStations:
		if objStation.fltStart > fltFront + 10.0:
			return null
		if objStation.intBranch < 0 and objStation.holds(fltBack, fltFront):
			return objStation
	return null


# ---------------------------------------------------------------- junctions (main thread)

## The other sides of valley forks along this line (RailBranch of kind SPUR), in order.
func get_spurs() -> Array[RailBranch]:
	return _arrSpurs


func set_spurs(arrNew: Array[RailBranch]) -> void:
	_arrSpurs = arrNew
	_sort_junctions()


## Every branch and spur in order along the line.
func get_junctions() -> Array[RailBranch]:
	return _arrJunctions


func _sort_junctions() -> void:
	_arrJunctions = _arrBranches + _arrSpurs
	_arrJunctions.sort_custom(func(objA: RailBranch, objB: RailBranch) -> bool: return objA.fltJoinAt < objB.fltJoinAt)


## The stations on the line and on its spurs.
func get_all_stations() -> Array[RailStation]:
	var arrOut := _arrStations.duplicate()
	for objSpur: RailBranch in _arrSpurs:
		arrOut.append(objSpur.objSpurStation)
	return arrOut


## Metres between two distances along the line (the short way round on a closed one).
func gap_between(fltA: float, fltB: float) -> float:
	var fltGap := absf(fltA - fltB)
	return minf(fltGap, get_length() - fltGap) if bolLoop else fltGap


## The furthest the train may go for now: the buffer stop, or a little short of the bed's end.
func get_open_limit() -> float:
	if bolLoop:
		return get_length()
	return get_length() - (RailBranch.FLT_BUFFER if _bolFinished else 50.0)


## Number of branches (sidings and loops) planned so far, in order along the line.
func get_branch_count() -> int:
	return _arrBranches.size()


func get_branch(intIndex: int) -> RailBranch:
	if intIndex >= RailBranch.INT_SPUR_BASE:
		for objSpur: RailBranch in _arrSpurs:
			if objSpur.intIndex == intIndex:
				return objSpur
		return null
	if intIndex < 0 or intIndex >= _arrBranches.size():
		return null
	return _arrBranches[intIndex]


## The track for a track number: -1 the main line, else that branch.
func get_track(intTrack: int) -> RailTrack:
	if intTrack < 0:
		return self
	return get_branch(intTrack)


## The main-line distance beside distance fltS along a track.
func main_distance(intTrack: int, fltS: float) -> float:
	return fltS if intTrack < 0 else get_branch(intTrack).main_at(fltS)


## Metres from fltS along track intTrack going intDir (1 or -1) to where something changes:
## a set of points the player picks at (going forwards on the main line: where a branch
## leaves; going backwards: where a loop comes back in), the end of a branch, a buffer stop
## or the end of the line planned so far.
func piece_extent(intTrack: int, fltS: float, intDir: int) -> float:
	if intTrack >= 0:
		var objBranch := get_branch(intTrack)
		if intDir < 0:
			return maxf(fltS, 0.0)
		return maxf(objBranch.get_far_limit() - fltS, 0.0)
	if intDir > 0:
		for objBranch: RailBranch in _arrJunctions:
			if objBranch.fltJoinAt > fltS + 0.001:
				return objBranch.fltJoinAt - fltS
		return maxf(get_open_limit() - fltS, 0.0)
	var fltLow := 0.0 if bolLoop else RailBranch.FLT_BUFFER
	for objBranch: RailBranch in _arrJunctions:
		if objBranch.fltJoinAt >= fltS:
			break
		if objBranch.enmKind == RailBranch.Kind.LOOP and objBranch.get_rejoin_at() < fltS - 0.001:
			fltLow = maxf(fltLow, objBranch.get_rejoin_at())
	return maxf(fltS - fltLow, 0.0)


## True when piece_extent() going this way stops only because the line isn't planned further yet.
func is_open_end(intTrack: int, fltS: float, intDir: int) -> bool:
	if intDir < 0:
		return false
	if intTrack >= 0:
		var objBranch := get_branch(intTrack)
		return objBranch.is_open() and fltS >= objBranch.get_far_limit() - 0.01
	return not _bolFinished and fltS >= get_open_limit() - 0.01


## Where a train going intDir along track intTrack carries on at fltS (the end of a
## piece_extent()): [track, distance, direction, points] with points the Vector2i(branch, end)
## it was picked at (end 0: where the branch leaves, 1: where a loop comes back in;
## Vector2i(-1, -1) where there was nothing to pick), or [] at a buffer stop. dicPoints holds
## the player's picks (Vector2i(branch, end) -> true to take the branch).
func cross(intTrack: int, fltS: float, intDir: int, dicPoints: Dictionary) -> Array:
	var vc2iNone := Vector2i(-1, -1)
	if intTrack >= 0:
		var objBranch := get_branch(intTrack)
		if intDir < 0:
			return [-1, objBranch.fltJoinAt, -1, vc2iNone]
		if objBranch.enmKind == RailBranch.Kind.LOOP:
			return [-1, objBranch.get_rejoin_at(), 1, vc2iNone]
		return []
	for objBranch: RailBranch in _arrJunctions:
		if intDir > 0 and absf(objBranch.fltJoinAt - fltS) < 0.01:
			var vc2iKey := Vector2i(objBranch.intIndex, 0)
			if bool(dicPoints.get(vc2iKey, false)):
				return [objBranch.intIndex, 0.0, 1, vc2iKey]
			return [-1, fltS, 1, vc2iKey]
		if intDir < 0 and objBranch.enmKind == RailBranch.Kind.LOOP and absf(objBranch.get_rejoin_at() - fltS) < 0.01:
			var vc2iKey := Vector2i(objBranch.intIndex, 1)
			if bool(dicPoints.get(vc2iKey, false)):
				return [objBranch.intIndex, objBranch.fltLength, -1, vc2iKey]
			return [-1, fltS, -1, vc2iKey]
	if bolLoop:
		if intDir > 0 and fltS >= get_length() - 0.01:
			return [-1, 0.0, 1, vc2iNone]
		if intDir < 0 and fltS <= 0.01:
			return [-1, get_length(), -1, vc2iNone]
	elif (intDir < 0 and fltS <= RailBranch.FLT_BUFFER + 0.01) or (intDir > 0 and _bolFinished and fltS >= get_open_limit() - 0.01):
		return []
	return [-1, fltS, intDir, vc2iNone]


## Number of crossings finished so far (bridges measured), in the order found.
func get_crossing_count() -> int:
	return _arrCrossings.size()


func get_crossing(intIndex: int) -> RailCrossing:
	if intIndex < 0 or intIndex >= _arrCrossings.size():
		return null
	return _arrCrossings[intIndex]


## The bridge whose deck carries the line at fltS (m along it), or null.
func bridge_at(fltS: float) -> RailCrossing:
	for objCross: RailCrossing in _arrCrossings:
		if objCross.enmKind == RailCrossing.Kind.BRIDGE and objCross.bolMeasured and fltS >= objCross.fltSpanFrom and fltS <= objCross.fltSpanTo:
			return objCross
	return null


func _span(fltS: float) -> Array:
	var intLast := _fltBed.size() - 1
	if intLast < 1:
		return [0, 0.0]
	if bolLoop and (fltS < 0.0 or fltS > get_length()):
		fltS = fposmod(fltS, get_length())
	var fltF := clampf(fltS, 0.0, float(intLast) * FLT_STEP) / FLT_STEP
	var intI := mini(int(fltF), intLast - 1)
	return [intI, fltF - float(intI)]


func _hermite(intI: int, fltT: float) -> Vector2:
	var vc2M0 := Vector2(cos(_fltHeading[intI]), sin(_fltHeading[intI])) * FLT_STEP
	var vc2M1 := Vector2(cos(_fltHeading[intI + 1]), sin(_fltHeading[intI + 1])) * FLT_STEP
	var fltT2 := fltT * fltT
	var fltT3 := fltT2 * fltT
	return _vc2Pos[intI] * (2.0 * fltT3 - 3.0 * fltT2 + 1.0) + vc2M0 * (fltT3 - 2.0 * fltT2 + fltT) \
			+ _vc2Pos[intI + 1] * (-2.0 * fltT3 + 3.0 * fltT2) + vc2M1 * (fltT3 - fltT2)


func _hermite_tangent(intI: int, fltT: float) -> Vector2:
	var vc2M0 := Vector2(cos(_fltHeading[intI]), sin(_fltHeading[intI])) * FLT_STEP
	var vc2M1 := Vector2(cos(_fltHeading[intI + 1]), sin(_fltHeading[intI + 1])) * FLT_STEP
	var fltT2 := fltT * fltT
	return _vc2Pos[intI] * (6.0 * fltT2 - 6.0 * fltT) + vc2M0 * (3.0 * fltT2 - 4.0 * fltT + 1.0) \
			+ _vc2Pos[intI + 1] * (-6.0 * fltT2 + 6.0 * fltT) + vc2M1 * (3.0 * fltT2 - 2.0 * fltT)


# ---------------------------------------------------------------- near the line (any thread)

## Distance (m) from a world point to the nearest finished track centre line, and the bed
## height there, as Vector2(distance, bed). Distance is INF when no track is within FLT_REACH.
func bed_query(fltX: float, fltZ: float) -> Vector2:
	var vc4Q := track_query(fltX, fltZ)
	return Vector2(vc4Q.x, vc4Q.y)


## Like bed_query(), plus where along the line the nearest point is (m) and which side the
## point is on (1 right going forwards, -1 left): Vector4(distance, bed, along, side).
func track_query(fltX: float, fltZ: float) -> Vector4:
	return _query(fltX, fltZ, 1, 0)


## Like track_query(), for the nearest stretch of track other than the one at fltAlong (m
## along the line): segments more than INT_STRETCH_GAP nodes from there. Distance INF when
## the line doesn't pass near here a second time.
func other_stretch_query(fltX: float, fltZ: float, fltAlong: float) -> Vector4:
	var intNode := int(fltAlong / FLT_STEP)
	if bolLoop:
		return _other_round(fltX, fltZ, intNode)
	return _query(fltX, fltZ, intNode - INT_STRETCH_GAP, intNode + INT_STRETCH_GAP)


## track_query() for nodes intFrom to intTo only.
func range_query(fltX: float, fltZ: float, intFrom: int, intTo: int) -> Vector4:
	return _query(fltX, fltZ, 1, 0, intFrom, intTo)


## other_stretch_query() on a closed line, where the end's neighbours are the start's too.
func _other_round(fltX: float, fltZ: float, intNode: int) -> Vector4:
	var intCount := _fltBed.size() - 1
	var intFrom := intNode + INT_STRETCH_GAP + 1
	var intTo := intNode - INT_STRETCH_GAP - 1
	if intTo < 0:
		return _query(fltX, fltZ, 1, 0, intFrom, intTo + intCount)
	if intFrom >= intCount:
		return _query(fltX, fltZ, 1, 0, intFrom - intCount, intTo)
	return _query(fltX, fltZ, intTo + 1, intFrom - 1)


## Nearest segment to a point from intFrom to intTo, skipping segments intSkipFrom to intSkipTo.
func _query(fltX: float, fltZ: float, intSkipFrom: int, intSkipTo: int, intFrom: int = 0, intTo: int = 0x7FFFFFFF) -> Vector4:
	var fltSegs := _bucket(fltX, fltZ)
	var vc2Q := Vector2(fltX, fltZ)
	var fltBest := INF
	var fltBestBed := 0.0
	var fltAlong := 0.0
	var fltSide := 1.0
	for intS: int in range(0, fltSegs.size(), INT_STRIDE):
		var intSeg := int(fltSegs[intS + 6])
		if (intSeg >= intSkipFrom and intSeg <= intSkipTo) or intSeg < intFrom or intSeg > intTo:
			continue
		var vc2A := Vector2(fltSegs[intS], fltSegs[intS + 1])
		var vc2AB := Vector2(fltSegs[intS + 2], fltSegs[intS + 3]) - vc2A
		var fltT := clampf((vc2Q - vc2A).dot(vc2AB) / maxf(vc2AB.length_squared(), 0.0001), 0.0, 1.0)
		var fltD := vc2Q.distance_to(vc2A + vc2AB * fltT)
		if fltD < fltBest:
			fltBest = fltD
			fltBestBed = lerpf(fltSegs[intS + 4], fltSegs[intS + 5], fltT)
			fltAlong = (fltSegs[intS + 6] + fltT) * FLT_STEP
			fltSide = 1.0 if (vc2Q - vc2A).dot(Vector2(-vc2AB.y, vc2AB.x)) >= 0.0 else -1.0
	return Vector4(fltBest, fltBestBed, fltAlong, fltSide)


## How far from the centre line the ground is flat (m) at a track_query() result: the
## formation and its shoulder, or wider on a station's platform side (the yard).
func flat_half_width(vc4Q: Vector4) -> float:
	var fltBase := fltFormationHalfWidth + fltShoulderWidth
	_mtxLock.lock()
	var fltRanges := _fltStationRanges
	var fltBranches := _fltBranchRanges
	_mtxLock.unlock()
	return maxf(_station_flat(fltRanges, vc4Q, fltBase), _branch_flat(fltBranches, vc4Q, fltBase))


## The flat half width for a station's yard (or the formation's, away from stations).
func _station_flat(fltRanges: PackedFloat32Array, vc4Q: Vector4, fltBase: float) -> float:
	var intCount := floori(float(fltRanges.size()) / float(INT_STATION_STRIDE))
	if intCount == 0:
		return fltBase
	# Last station starting before the far end of this one's taper (binary search).
	var intLo := _last_at_or_before(fltRanges, INT_STATION_STRIDE, intCount, vc4Q.z + FLT_STATION_TAPER)
	if intLo < 0:
		return fltBase
	var intAt := intLo * INT_STATION_STRIDE
	var fltStart := fltRanges[intAt]
	var fltEnd := fltRanges[intAt + 1]
	if fltRanges[intAt + 2] != vc4Q.w:
		return fltBase
	var fltF := smoothstep(fltStart - FLT_STATION_TAPER, fltStart, vc4Q.z) * smoothstep(fltEnd + FLT_STATION_TAPER, fltEnd, vc4Q.z)
	return lerpf(fltBase, maxf(fltYardWidth + fltRanges[intAt + 3], fltBase), fltF)


## The flat half width beside a branch: the formation, pushed out by the branch's spacing
## on its side (and for a little past a siding's buffer stop).
func _branch_flat(fltRanges: PackedFloat32Array, vc4Q: Vector4, fltBase: float) -> float:
	var intCount := floori(float(fltRanges.size()) / float(INT_BRANCH_STRIDE))
	if intCount == 0:
		return fltBase
	var intLo := _last_at_or_before(fltRanges, INT_BRANCH_STRIDE, intCount, vc4Q.z)
	if intLo < 0:
		return fltBase
	var intAt := intLo * INT_BRANCH_STRIDE
	if fltRanges[intAt + 2] != vc4Q.w:
		return fltBase
	var fltFrom := fltRanges[intAt]
	var fltTo := fltRanges[intAt + 1]
	var bolRejoins := fltRanges[intAt + 4] > 0.5
	var fltSpacing := fltRanges[intAt + 3]
	var fltOff := 0.0
	if vc4Q.z <= fltTo:
		fltOff = RailBranch.offset_profile(vc4Q.z - fltFrom, fltTo - fltFrom, fltSpacing, bolRejoins)
	elif not bolRejoins:
		fltOff = fltSpacing * smoothstep(fltTo + 15.0, fltTo, vc4Q.z)
	return fltBase + fltOff


## Index of the last range (of intStride floats each, sorted by their first float) whose
## first float is at or before fltFind; -1 if none.
static func _last_at_or_before(fltRanges: PackedFloat32Array, intStride: int, intCount: int, fltFind: float) -> int:
	if fltRanges[0] > fltFind:
		return -1
	var intLo := 0
	var intHi := intCount - 1
	while intLo < intHi:
		var intMid := floori(float(intLo + intHi + 1) * 0.5)
		if fltRanges[intMid * intStride] <= fltFind:
			intLo = intMid
		else:
			intHi = intMid - 1
	return intLo


## True within fltExtra metres of the flat ground beside the line (formation or yard).
func near_flat(fltX: float, fltZ: float, fltExtra: float) -> bool:
	return near_flat_at(_surface_query(fltX, fltZ), fltExtra)


## near_flat() at a track_query() result.
func near_flat_at(vc4Q: Vector4, fltExtra: float) -> bool:
	if vc4Q.x >= FLT_REACH or tunnel_inside(vc4Q.z) > 0.0:
		return false
	return vc4Q.x < flat_half_width(vc4Q) + fltExtra


## track_query(), but past track deep in a tunnel to another stretch near the surface here
## (if there is one).
func _surface_query(fltX: float, fltZ: float) -> Vector4:
	var vc4Q := track_query(fltX, fltZ)
	if vc4Q.x < FLT_REACH and tunnel_inside(vc4Q.z) > FLT_TUNNEL_BURIED:
		var vc4B := other_stretch_query(fltX, fltZ, vc4Q.z)
		if vc4B.x < FLT_REACH:
			return vc4B
	return vc4Q


## The ground at a world point once the track bed is levelled in: flat across the formation
## and its shoulder (fltFormationDrop below the bed), then a cutting or embankment face at
## fltSlopeSteepness out to where it meets the natural ground fltH. The foot of the face and
## the line where it meets the hillside are rounded off (no knife edges for the terrain grid
## to draw as jagged teeth). A face too deep to reach the hillside within FLT_REACH is made
## steeper so it does.
## Where the line passes near an earlier stretch of itself, both shape the ground, the upper
## first; then the upper one's bed is held up by a wall of FLT_WALL_STEEP and the lower
## one's cutting is kept clear by one, the lower winning where they meet (under a bridge).
func shape_ground(fltX: float, fltZ: float, fltH: float) -> float:
	var vc4A := track_query(fltX, fltZ)
	if vc4A.x >= FLT_REACH:
		return fltH
	var vc4B := other_stretch_query(fltX, fltZ, vc4A.z)
	if vc4B.x >= FLT_REACH or _buried(vc4B.z, vc4B.y, vc4A.y):
		return _shape_one(vc4A, fltH)
	if _buried(vc4A.z, vc4A.y, vc4B.y):
		return _shape_one(vc4B, fltH)
	return _shape_two(self, vc4A, self, vc4B, fltH)


## The ground shaped by one stretch of this route alone (a track_query() result).
func shape_stretch(vc4Q: Vector4, fltH: float) -> float:
	return _shape_one(vc4Q, fltH)


## The ground where two stretches of track are near, each a route and its track_query() result.
static func _shape_two(objA: RailRoute, vc4A: Vector4, objB: RailRoute, vc4B: Vector4, fltH: float) -> float:
	var bolAUp := vc4A.y >= vc4B.y
	var vc4Up := vc4A if bolAUp else vc4B
	var vc4Low := vc4B if bolAUp else vc4A
	var objUp := objA if bolAUp else objB
	var objLow := objB if bolAUp else objA
	var fltG := objLow._shape_one(vc4Low, objUp._shape_one(vc4Up, fltH))
	var fltUpFlat := objUp.flat_half_width(vc4Up)
	var fltLowFlat := objLow.flat_half_width(vc4Low)
	var fltUpOut := maxf(vc4Up.x - fltUpFlat, 0.0)
	var fltLowOut := maxf(vc4Low.x - fltLowFlat, 0.0)
	# Side by side with little room between the two flats: steeper, up to a sheer wall.
	var fltSteep := FLT_WALL_STEEP
	var fltRoom := vc4A.x + vc4B.x - fltUpFlat - fltLowFlat
	if fltRoom > 0.0:
		fltSteep = maxf(FLT_WALL_STEEP, (vc4Up.y - vc4Low.y) / maxf(fltRoom, 0.25))
	# (Track in a tunnel has no cutting to keep clear, nor a bed on the surface to hold up.)
	if objUp.tunnel_inside(vc4Up.z) <= 0.0:
		fltG = maxf(fltG, vc4Up.y - objUp.fltFormationDrop - fltSteep * fltUpOut)
	if objLow.tunnel_inside(vc4Low.z) > 0.0:
		return fltG
	return minf(fltG, vc4Low.y - objLow.fltFormationDrop + fltSteep * fltLowOut)


## shape_ground() for one stretch of track (a track_query() result). In a tunnel the ground
## rises back to the natural ground in a steep face from each portal.
func _shape_one(vc4Q: Vector4, fltH: float) -> float:
	if vc4Q.x >= FLT_REACH:
		return fltH
	var fltCut := _shape_cutting(vc4Q, fltH)
	var fltIn := tunnel_inside(vc4Q.z)
	if fltIn <= 0.0:
		return fltCut
	return maxf(fltCut, minf(fltH, vc4Q.y - fltFormationDrop + fltIn * FLT_PORTAL_FACE))


## The cutting or embankment for one stretch of track.
func _shape_cutting(vc4Q: Vector4, fltH: float) -> float:
	var fltFlat := flat_half_width(vc4Q)
	var fltFormation := vc4Q.y - fltFormationDrop
	var fltOut := vc4Q.x - fltFlat
	if fltOut <= 0.0:
		return fltFormation
	var fltDepth := fltH - fltFormation # + cutting, - embankment.
	var fltRoom := FLT_REACH - fltFlat - FLT_FACE_FOOT - FLT_FACE_ROUND
	var fltSteep := maxf(fltSlopeSteepness, absf(fltDepth) / fltRoom)
	# The face, eased in over its first FLT_FACE_FOOT metres so the foot is not a crease.
	var fltRun := fltOut * fltOut / (2.0 * FLT_FACE_FOOT) if fltOut < FLT_FACE_FOOT else fltOut - FLT_FACE_FOOT * 0.5
	var fltFace := fltRun * fltSteep
	# Rounded where the face meets the hillside (smooth min / max).
	var fltK := clampf(absf(fltDepth), 0.01, FLT_FACE_ROUND)
	if fltDepth >= 0.0:
		return _smooth_min(fltH, fltFormation + fltFace, fltK)
	return -_smooth_min(-fltH, -(fltFormation - fltFace), fltK)


static func _smooth_min(fltA: float, fltB: float, fltK: float) -> float:
	var fltT := maxf(fltK - absf(fltA - fltB), 0.0) / fltK
	return minf(fltA, fltB) - fltT * fltT * fltK * 0.25


## 1 on the trodden band beside the line, fading to 0 at fltTrodHalfWidth.
func trodden(fltX: float, fltZ: float) -> float:
	return trodden_at(_surface_query(fltX, fltZ))


## trodden() at a track_query() result.
func trodden_at(vc4Q: Vector4) -> float:
	if vc4Q.x >= FLT_REACH or tunnel_inside(vc4Q.z) > 0.0:
		return 0.0 # Nothing near, or the hillside over a tunnel and its portal face.
	var fltFlat := flat_half_width(vc4Q)
	var fltBase := fltFormationHalfWidth + fltShoulderWidth
	# A station yard is trodden all over, out to just past its flat ground.
	var fltOuter := maxf(fltTrodHalfWidth, fltFlat + 2.0)
	var fltInner := fltFormationHalfWidth + 0.5 if fltFlat <= fltBase + 0.01 else maxf(fltFormationHalfWidth + 0.5, fltFlat - 4.0)
	return smoothstep(fltOuter, fltInner, vc4Q.x)


## True within fltTreeClearance of the track, or near a station yard (no trees are grown there).
func keeps_trees_off(fltX: float, fltZ: float) -> bool:
	return trees_off_at(_surface_query(fltX, fltZ))


## keeps_trees_off() at a track_query() result.
func trees_off_at(vc4Q: Vector4) -> bool:
	if vc4Q.x >= FLT_REACH:
		return false
	if tunnel_inside(vc4Q.z) > 12.0:
		return false # Trees may grow over a tunnel, away from its portals.
	return vc4Q.x < maxf(fltTreeClearance, flat_half_width(vc4Q) + 6.0)
