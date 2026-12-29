class_name LineView
extends Node3D
## Draws one route of the line (RailRoute) near the train, from fltFrom to fltTo metres along it:
## chunks of track (also where it crosses itself near the train, however far along the line that is), stations, crossings, sidings and loops with their signals, and tunnels. The
## Railway makes one for the route the train is on and one for the other side of each valley
## fork, and asks them in turn; between them they build at most one heavy piece a frame
## (Railway.bolBuilt).
##
## Drop it in: you don't; the Railway makes them. Everything is placed in scene space
## (place_all() after the floating origin moves).

const STR_SIGNAL := "junction/signal"
## Metres from the main line's centre line to a junction signal.
const FLT_SIGNAL_OUT := 3.6
## Metres of track drawn each side of a bridge or level crossing that is drawn, on both lines through it.
const FLT_CROSSING_TRACK := 300.0

var nodRailway: Railway
var objRoute: RailRoute
## The stretch this view draws (m along the route): from a fork's points for a spur.
var fltFrom := 0.0
var fltTo := INF
## Where the train is along the line.
var fltFocus := 0.0

var _dicStations := {} # int, its place among the route's own stations -> Station
var _dicCrossings := {} # int crossing index -> Crossing
var _dicBranches := {} # int branch index -> Node3D (its track and signals; a spur's: only the signal)
var _dicTunnels := {} # int tunnel index -> Tunnel
var _dicBranchAt := {} # int branch index -> Vector2 world x, z of its node's origin
var _dicBranchBuilt := {} # int branch index -> metres of its track built so far (one chunk a frame)
var _dicChunks := {} # int chunk index -> MeshInstance3D
var _dicChunkAt := {} # int chunk index -> Vector2 world x, z of the chunk's own origin


## Draws what is due round fltNewFocus.
func stream(fltNewFocus: float) -> void:
	fltFocus = fltNewFocus
	_stream_chunks()
	_stream_stations()
	_stream_crossings()
	_stream_branches()
	_show_points()
	_stream_tunnels()


## Moves everything after the floating origin has moved.
func place_all() -> void:
	for intKey: int in _dicChunks:
		_place(intKey)
	for intKey: int in _dicStations:
		_place_station(_dicStations[intKey])
	for intKey: int in _dicCrossings:
		_place_crossing(_dicCrossings[intKey])
	for intKey: int in _dicBranches:
		_place_branch(intKey)
	for intKey: int in _dicTunnels:
		_place_tunnel(_dicTunnels[intKey])


## Changes the stretch this view draws, and looks again at what depends on the forks: spurs'
## signals, station names, and the track where the line now ends.
func set_range(fltNewFrom: float, fltNewTo: float) -> void:
	fltFrom = fltNewFrom
	fltTo = fltNewTo
	for intKey: int in _dicBranches.keys():
		if intKey >= RailBranch.INT_SPUR_BASE:
			_drop_branch(intKey)
	for intKey: int in _dicStations:
		(_dicStations[intKey] as Station).show_name()
	if objRoute.is_finished() and not objRoute.bolLoop:
		for intKey: int in _dicChunks.keys():
			if float(intKey + 1) * nodRailway.fltChunkLength > objRoute.get_length() - 0.5 and not (_dicChunks[intKey] as Node).has_meta("end"):
				_drop_chunk(intKey)


## Takes over what nodOther has drawn before fltAt, where both routes are the same.
func take_before(nodOther: LineView, fltAt: float) -> void:
	for intKey: int in nodOther._dicChunks.keys():
		if (float(intKey) + 0.5) * nodRailway.fltChunkLength < fltAt:
			_take(nodOther, "_dicChunks", intKey)
			_dicChunkAt[intKey] = nodOther._dicChunkAt[intKey]
			nodOther._dicChunkAt.erase(intKey)
	for intKey: int in nodOther._dicStations.keys():
		if (nodOther._dicStations[intKey] as Station).objStation.fltStart < fltAt:
			_take(nodOther, "_dicStations", intKey)
	for intKey: int in nodOther._dicCrossings.keys():
		if nodOther.objRoute.get_crossing(intKey).fltNewAt < fltAt:
			_take(nodOther, "_dicCrossings", intKey)
	for intKey: int in nodOther._dicTunnels.keys():
		if nodOther.objRoute.get_tunnel(intKey).fltFrom < fltAt:
			_take(nodOther, "_dicTunnels", intKey)
	for intKey: int in nodOther._dicBranches.keys():
		if intKey < RailBranch.INT_SPUR_BASE and nodOther.objRoute.get_branch(intKey).fltJoinAt < fltAt:
			_take(nodOther, "_dicBranches", intKey)
			_dicBranchAt[intKey] = nodOther._dicBranchAt[intKey]
			nodOther._dicBranchAt.erase(intKey)
			if nodOther._dicBranchBuilt.has(intKey):
				_dicBranchBuilt[intKey] = nodOther._dicBranchBuilt[intKey]
				nodOther._dicBranchBuilt.erase(intKey)


func _take(nodOther: LineView, strList: String, intKey: int) -> void:
	var dicFrom: Dictionary = nodOther.get(strList)
	var dicTo: Dictionary = get(strList)
	var nodPiece: Node = dicFrom[intKey]
	dicFrom.erase(intKey)
	if dicTo.has(intKey):
		(dicTo[intKey] as Node).queue_free()
	nodPiece.reparent(self)
	dicTo[intKey] = nodPiece


## Metres from the train to a distance along the line.
func _away(fltS: float) -> float:
	return objRoute.gap_between(fltS, fltFocus)


## The Station node for a station number, or null when it isn't drawn now.
func get_station_node(intIndex: int) -> Station:
	for intKey: int in _dicStations:
		if (_dicStations[intKey] as Station).objStation.intIndex == intIndex:
			return _dicStations[intKey]
	return null


## Lays out stations near the train and drops ones far behind or ahead (one a frame, and
## only when nothing else heavy was built this frame).
func _stream_stations() -> void:
	for intKey: int in _dicStations.keys():
		var objStation := objRoute.get_station(intKey)
		if objStation == null or objStation.fltStart > fltTo or _away(objStation.get_middle()) > nodRailway.fltStationDrawAhead + 500.0:
			_dicStations[intKey].queue_free()
			_dicStations.erase(intKey)
	for intI: int in objRoute.get_station_count():
		var objStation := objRoute.get_station(intI)
		if objStation.fltStart > fltTo:
			break
		if _dicStations.has(intI) or objStation.fltStart < fltFrom or _away(objStation.get_middle()) > nodRailway.fltStationDrawAhead \
				or objStation.fltEnd + Station.FLT_RAMP > objRoute.get_length():
			continue
		if nodRailway.bolBuilt:
			return
		nodRailway.bolBuilt = true
		var nodStation := Station.new()
		nodStation.build(nodRailway.objRoute if objStation.is_cargo_only() else objRoute, objStation)
		add_child(nodStation)
		_dicStations[intI] = nodStation
		_place_station(nodStation)
		nodRailway.tell_station_shown(nodStation)
		return


func _place_station(nodStation: Station) -> void:
	var vc2Origin := nodRailway.nodTerrain.get_origin()
	nodStation.global_position = Vector3(nodStation.vc2At.x - vc2Origin.x, 0.0, nodStation.vc2At.y - vc2Origin.y)


## Lays out bridges and level crossings near the train (on either track through them) and
## drops ones far away (one a frame).
func _stream_crossings() -> void:
	for intKey: int in _dicCrossings.keys():
		if objRoute.get_crossing(intKey) == null or objRoute.get_crossing(intKey).distance_from(fltFocus) > nodRailway.fltStationDrawAhead + 500.0:
			_dicCrossings[intKey].queue_free()
			_dicCrossings.erase(intKey)
	for intI: int in objRoute.get_crossing_count():
		var objCross := objRoute.get_crossing(intI)
		if _dicCrossings.has(intI) or objCross.fltNewAt < fltFrom or objCross.fltNewAt > fltTo or objCross.distance_from(fltFocus) > nodRailway.fltStationDrawAhead:
			continue
		if not objCross.bolMeasured:
			continue
		if nodRailway.bolBuilt:
			return
		nodRailway.bolBuilt = true
		var nodCrossing := Crossing.new()
		nodCrossing.build(objRoute, objCross, nodRailway.nodTerrain.settings.height)
		add_child(nodCrossing)
		_dicCrossings[intI] = nodCrossing
		_place_crossing(nodCrossing)
		return


func _place_crossing(nodCrossing: Crossing) -> void:
	var vc2Origin := nodRailway.nodTerrain.get_origin()
	nodCrossing.global_position = Vector3(nodCrossing.vc2At.x - vc2Origin.x, 0.0, nodCrossing.vc2At.y - vc2Origin.y)


## Lays out sidings and loops near the train (track, buffer stop, signals) and drops ones far
## away (one a frame).
func _stream_branches() -> void:
	for intKey: int in _dicBranches.keys():
		var objOld := objRoute.get_branch(intKey)
		if objOld == null or objOld.fltJoinAt > fltTo or not _in_view(objOld, 500.0):
			_drop_branch(intKey)
	if nodRailway.bolBuilt:
		return
	# Finish the track of a branch already started, one chunk a frame.
	for intKey: int in _dicBranchBuilt:
		nodRailway.bolBuilt = true
		_build_branch_chunk(intKey)
		return
	for objBranch: RailBranch in objRoute.get_junctions():
		if objBranch.fltJoinAt > fltTo:
			break
		if _dicBranches.has(objBranch.intIndex) or objBranch.fltJoinAt < fltFrom or not _in_view(objBranch, 0.0) or not objBranch.is_ready():
			continue
		nodRailway.bolBuilt = true
		_build_branch(objBranch)
		return


func _drop_branch(intKey: int) -> void:
	_dicBranches[intKey].queue_free()
	_dicBranches.erase(intKey)
	_dicBranchAt.erase(intKey)
	_dicBranchBuilt.erase(intKey)


## Near enough to the train to draw (fltMore metres further out before it is dropped again).
func _in_view(objBranch: RailBranch, fltMore: float) -> bool:
	# (A spur is only its signal here: the other side's own view draws its track.)
	var fltEnd := objBranch.fltJoinAt if objBranch.enmKind == RailBranch.Kind.SPUR else objBranch.get_main_end()
	if objRoute.bolLoop:
		return minf(_away(objBranch.fltJoinAt), _away(fltEnd)) <= nodRailway.fltDrawAhead + fltMore
	return fltEnd >= fltFocus - nodRailway.fltDrawBehind - fltMore and objBranch.fltJoinAt <= fltFocus + nodRailway.fltDrawAhead + fltMore


func _build_branch(objBranch: RailBranch) -> void:
	var bolSpur := objBranch.enmKind == RailBranch.Kind.SPUR
	var vc3At := objBranch.sample_point(0.0 if bolSpur else objBranch.fltLength * 0.5)
	var vc2At := Vector2(vc3At.x, vc3At.z)
	var nodBranch := Node3D.new()
	nodBranch.name = "Branch%d" % objBranch.intIndex
	# Signals: before the points where the branch leaves (facing trains going forwards), and
	# for a loop past where it comes back in (facing trains going backwards). On the side away
	# from the branch.
	_add_signal(nodBranch, vc2At, objBranch.fltJoinAt - 25.0, -objBranch.intSide, 1, Vector2i(objBranch.intIndex, 0))
	if objBranch.enmKind == RailBranch.Kind.LOOP:
		_add_signal(nodBranch, vc2At, objBranch.get_rejoin_at() + 25.0, -objBranch.intSide, -1, Vector2i(objBranch.intIndex, 1))
	add_child(nodBranch)
	_dicBranches[objBranch.intIndex] = nodBranch
	_dicBranchAt[objBranch.intIndex] = vc2At
	if not bolSpur:
		_dicBranchBuilt[objBranch.intIndex] = 0.0
	_place_branch(objBranch.intIndex)


## Adds the next chunk of a branch's track (its signals are already up).
func _build_branch_chunk(intKey: int) -> void:
	var objBranch := objRoute.get_branch(intKey)
	var fltS: float = _dicBranchBuilt[intKey]
	var fltEnd := minf(fltS + nodRailway.fltChunkLength, objBranch.fltLength)
	var bolLast := fltEnd >= objBranch.fltLength - 0.01
	var mshChunk := MeshInstance3D.new()
	mshChunk.mesh = TrackMesh.build(objBranch, fltS, fltEnd, _dicBranchAt[intKey], nodRailway.matBallast, nodRailway.matSleeper, nodRailway.matRail, false,
			bolLast and objBranch.enmKind == RailBranch.Kind.SIDING)
	(_dicBranches[intKey] as Node3D).add_child(mshChunk)
	if bolLast:
		_dicBranchBuilt.erase(intKey)
	else:
		_dicBranchBuilt[intKey] = fltEnd


## A signal at main-line distance fltS, on intOnSide of the main line, facing trains coming
## along it going intFacing (1 forwards).
func _add_signal(nodBranch: Node3D, vc2At: Vector2, fltS: float, intOnSide: int, intFacing: int, vc2iPoints: Vector2i) -> void:
	var nodSignal := ModelOverride.instantiate(STR_SIGNAL)
	if nodSignal == null:
		return
	var vc3Fwd := objRoute.sample_forward(fltS)
	var vc3Flat := Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized()
	var vc3Right := Vector3(-vc3Flat.z, 0.0, vc3Flat.x)
	var vc3Pos := objRoute.sample_point(fltS) + vc3Right * (FLT_SIGNAL_OUT * float(intOnSide)) - Vector3(vc2At.x, 0.0, vc2At.y)
	# -Z faces the train coming towards it.
	nodSignal.transform = Transform3D(Basis.looking_at(-vc3Flat * float(intFacing), Vector3.UP), vc3Pos) * nodSignal.transform
	nodSignal.set_meta("points", vc2iPoints)
	# The branch is on the train's left or right as it comes up to the points.
	nodSignal.set_meta("branch_side", -intOnSide * intFacing)
	nodBranch.add_child(nodSignal)


## Shows each drawn signal's lamp for the way its points are set.
func _show_points() -> void:
	for intKey: int in _dicBranches:
		for nodChild: Node in (_dicBranches[intKey] as Node3D).get_children():
			if not nodChild.has_meta("points"):
				continue
			var bolBranch := bool(nodRailway.dicPoints.get(nodChild.get_meta("points"), false))
			var intSide := int(nodChild.get_meta("branch_side"))
			show_lamp(nodChild, "Straight", not bolBranch)
			show_lamp(nodChild, "BranchLeft", bolBranch and intSide < 0)
			show_lamp(nodChild, "BranchRight", bolBranch and intSide > 0)


static func show_lamp(nodSignal: Node, strName: String, bolOn: bool) -> void:
	var nodLamp := nodSignal.find_child(strName, true, false) as Node3D
	if nodLamp != null and nodLamp.visible != bolOn:
		nodLamp.visible = bolOn


func _place_branch(intKey: int) -> void:
	var vc2At: Vector2 = _dicBranchAt[intKey]
	var vc2Origin := nodRailway.nodTerrain.get_origin()
	(_dicBranches[intKey] as Node3D).global_position = Vector3(vc2At.x - vc2Origin.x, 0.0, vc2At.y - vc2Origin.y)


## Lays out tunnels near the train and drops ones far away (one a frame).
func _stream_tunnels() -> void:
	for intKey: int in _dicTunnels.keys():
		var objOld := objRoute.get_tunnel(intKey)
		if objOld == null or objOld.fltFrom > fltTo or objOld.fltTo < fltFocus - nodRailway.fltDrawBehind - 500.0 or objOld.fltFrom > fltFocus + nodRailway.fltDrawAhead + 500.0:
			_dicTunnels[intKey].queue_free()
			_dicTunnels.erase(intKey)
	for intI: int in objRoute.get_tunnel_count():
		var objTunnel := objRoute.get_tunnel(intI)
		if objTunnel.fltFrom > fltFocus + nodRailway.fltDrawAhead:
			break
		if _dicTunnels.has(intI) or objTunnel.fltFrom < fltFrom or objTunnel.fltFrom > fltTo or objTunnel.fltTo < fltFocus - nodRailway.fltDrawBehind or objTunnel.fltTo + 20.0 > objRoute.get_length():
			continue
		if nodRailway.bolBuilt:
			break
		nodRailway.bolBuilt = true
		var nodTunnel := Tunnel.new()
		nodTunnel.build(objRoute, objTunnel)
		add_child(nodTunnel)
		_dicTunnels[intI] = nodTunnel
		_place_tunnel(nodTunnel)
		break


func _place_tunnel(nodTunnel: Tunnel) -> void:
	var vc2Origin := nodRailway.nodTerrain.get_origin()
	nodTunnel.global_position = Vector3(nodTunnel.vc2At.x - vc2Origin.x, 0.0, nodTunnel.vc2At.y - vc2Origin.y)


func _drop_chunk(intKey: int) -> void:
	_dicChunks[intKey].queue_free()
	_dicChunks.erase(intKey)
	_dicChunkAt.erase(intKey)


func _stream_chunks() -> void:
	var fltChunk := nodRailway.fltChunkLength
	var intFirst := floori((maxf(fltFocus - nodRailway.fltDrawBehind, fltFrom)) / fltChunk)
	var intLast := floori((minf(fltFocus + nodRailway.fltDrawAhead, fltTo - 1.0)) / fltChunk)
	var fltEnd := objRoute.get_length()
	# On a closed line the chunks past its end are the first ones again.
	var intRound := roundi(fltEnd / fltChunk) if objRoute.bolLoop else 0
	if intRound > 0:
		intFirst = floori((fltFocus - nodRailway.fltDrawBehind) / fltChunk)
		intLast = mini(intLast, intFirst + intRound - 1)
	var dicCrossing := _get_crossing_chunks()
	for intKey: int in _dicChunks.keys():
		var bolFar: bool = (posmod(intKey - intFirst, intRound) > intLast - intFirst) if intRound > 0 else (intKey < intFirst or intKey > intLast)
		if bolFar and not dicCrossing.has(intKey):
			_drop_chunk(intKey)
	if nodRailway.bolBuilt:
		return
	# Build one chunk per frame, nearest the train first.
	var intBest := -1
	var fltBest := INF
	var arrWanted: Array = range(intFirst, intLast + 1)
	arrWanted.append_array(dicCrossing.keys())
	for intAt: int in arrWanted:
		var intKey := posmod(intAt, intRound) if intRound > 0 else intAt
		if _dicChunks.has(intKey):
			continue
		# The last chunk before a buffer stop is a short one.
		if float(intKey + 1) * fltChunk > fltEnd + 0.5 and not (objRoute.is_finished() and float(intKey) * fltChunk < fltEnd - 0.5):
			continue
		var fltD := absf((float(intAt) + 0.5) * fltChunk - fltFocus)
		if fltD < fltBest:
			fltBest = fltD
			intBest = intKey
	if intBest >= 0:
		nodRailway.bolBuilt = true
		_build_chunk(intBest)


## The chunks over and under every bridge and level crossing that is drawn (chunk index -> true), as the line may
## come back to one kilometres later. A crossing on the other side of a fork is often with the line from before the
## fork, which is the train's own view's to draw.
func _get_crossing_chunks() -> Dictionary:
	var dicOut := {}
	for nodView: LineView in nodRailway.get_views():
		if nodView != self and objRoute != nodRailway.objRoute:
			continue
		for intKey: int in nodView._dicCrossings:
			var objCross := nodView.objRoute.get_crossing(intKey)
			if objCross == null:
				continue
			var fltHalf := maxf(objCross.fltSpanTo - objCross.fltSpanFrom, 0.0) + FLT_CROSSING_TRACK
			for fltAt: float in [objCross.fltNewAt, objCross.fltOldAt]:
				var fltStart := maxf(fltAt - fltHalf, fltFrom)
				var fltEnd := minf(fltAt + fltHalf, minf(fltTo, objRoute.get_length()) - 1.0)
				if nodView != self:
					fltEnd = minf(fltEnd, nodView.fltFrom - 1.0)
				for intChunk: int in range(floori(fltStart / nodRailway.fltChunkLength), floori(fltEnd / nodRailway.fltChunkLength) + 1):
					dicOut[intChunk] = true
	return dicOut


func _build_chunk(intKey: int) -> void:
	var fltS0 := float(intKey) * nodRailway.fltChunkLength
	var vc3At := objRoute.sample_point(fltS0)
	var vc2At := Vector2(vc3At.x, vc3At.z)
	var nodChunk := MeshInstance3D.new()
	nodChunk.name = "Track%d" % intKey
	var fltS1 := minf(fltS0 + nodRailway.fltChunkLength, objRoute.get_length())
	var bolEnds := not objRoute.bolLoop
	var bolEnd := bolEnds and objRoute.is_finished() and fltS1 > objRoute.get_length() - 0.5
	nodChunk.mesh = TrackMesh.build(objRoute, fltS0, fltS1, vc2At, nodRailway.matBallast, nodRailway.matSleeper, nodRailway.matRail, bolEnds and intKey == 0, bolEnd)
	if bolEnd:
		nodChunk.set_meta("end", true)
	add_child(nodChunk)
	_dicChunks[intKey] = nodChunk
	_dicChunkAt[intKey] = vc2At
	_place(intKey)


func _place(intKey: int) -> void:
	var vc2At: Vector2 = _dicChunkAt[intKey]
	var vc2Origin := nodRailway.nodTerrain.get_origin()
	(_dicChunks[intKey] as Node3D).global_position = Vector3(vc2At.x - vc2Origin.x, 0.0, vc2At.y - vc2Origin.y)
