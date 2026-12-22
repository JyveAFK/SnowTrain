class_name RouteMapCard
extends Control
## The route map: a strip along the top of the screen showing the line ahead of the train
## (to the right) and a little behind, drawn straight like a signal box diagram. Stations
## with their platform, how many passengers and parcels aboard are for each (and, only
## while the train stands still, the people going there, under the strip), sidings, station loops and passing loops, tunnels, and
## every set of points with the way it is set (green). The other side of a valley fork is drawn
## further out: open ended until the fork is decided, then a spur with the parcels waiting at its
## station. A line round a lake simply carries on past its start. Click a set of points to change it,
## or a station's name to set the points for it; points the train is on or right at are
## locked (grey). M shows or hides it.
##
## Drop it in: a Control under the HUD CanvasLayer with this script; point it at the Train
## and the Journey.

@export var nodTrain: Train
@export var nodJourney: Journey
## Metres of line shown ahead of the train and behind it.
@export var fltAhead: float = 7000.0
@export var fltBehind: float = 1800.0
## Size on a 900-pixel-high screen (without the line of names), and the gap from the top.
@export var vc2BaseSize: Vector2 = Vector2(980.0, 108.0)
@export var fltTop: float = 4.0
@export var bolShown: bool = true

const COL_LINE := Color(0.86, 0.88, 0.93)
const COL_DIM := Color(0.6, 0.64, 0.72)
const COL_SET := Color(0.45, 1.0, 0.55)
const COL_LOCKED := Color(0.55, 0.57, 0.62)
const COL_PLATFORM := Color(0.93, 0.83, 0.55)
const COL_TUNNEL := Color(0.25, 0.23, 0.22)
const COL_TRAIN := Color(0.95, 0.35, 0.25)
const FLT_BRANCH_GAP := 15.0 # Base pixels between the main line and a branch.
const FLT_SPUR_GAP := 30.0 # And the other side of a valley fork.
const FLT_SPUR_ROOM := 30.0 # The card is this much taller while one shows.
const FLT_LINE_AT := 58.0 # The main line, from the card's top (two lines of text above it).
const FLT_NAMES_ROOM := 20.0 # And this much taller with the names, while standing.

var _arrHits: Array[Dictionary] = [] # Click targets this frame: {"rect": Rect2, "points": Vector2i, "station": int}
var _fltScale := 1.0
var _fltNames := 1.0 # 1 while the names show (standing), 0 on the move, eased between.


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Route map: click points to change them, or a station to set the points for it (M hides)"


func _unhandled_input(evtInput: InputEvent) -> void:
	if evtInput is InputEventKey and (evtInput as InputEventKey).pressed and not (evtInput as InputEventKey).echo \
			and (evtInput as InputEventKey).keycode == KEY_M:
		bolShown = not bolShown


func _process(fltDelta: float) -> void:
	var ctlParent := get_parent() as Control
	var vc2Screen := ctlParent.size if ctlParent != null else get_viewport_rect().size
	_fltScale = maxf(vc2Screen.y / 900.0, 0.3)
	var bolStanding := nodTrain != null and nodTrain.get_speed() < Journey.FLT_STILL
	_fltNames = move_toward(_fltNames, 1.0 if bolStanding else 0.0, fltDelta * 2.5)
	size = Vector2(minf(vc2BaseSize.x * _fltScale, vc2Screen.x * 0.62), (vc2BaseSize.y + (FLT_SPUR_ROOM if _spur_side() != 0.0 else 0.0) + FLT_NAMES_ROOM * _fltNames) * _fltScale)
	position = Vector2((vc2Screen.x - size.x) * 0.5, fltTop * _fltScale)
	visible = bolShown and nodTrain != null and nodTrain.visible and nodTrain.objPath != null and nodJourney != null \
			and nodTrain.nodRailway.objRoute != null
	if visible:
		queue_redraw()


func _gui_input(evtInput: InputEvent) -> void:
	if not (evtInput is InputEventMouseButton):
		return
	var evtButton := evtInput as InputEventMouseButton
	if not evtButton.pressed or evtButton.button_index != MOUSE_BUTTON_LEFT:
		return
	for dicHit: Dictionary in _arrHits:
		if not (dicHit.rect as Rect2).has_point(evtButton.position):
			continue
		accept_event()
		if dicHit.has("points"):
			toggle_points(dicHit.points)
		elif dicHit.has("station"):
			route_to(int(dicHit.station))
		return


## Changes a set of points (unless locked). True if it changed.
func toggle_points(vc2iKey: Vector2i) -> bool:
	if nodTrain.objPath.is_locked(vc2iKey):
		return false
	var dicPoints := nodTrain.nodRailway.dicPoints
	var bolBranch := not bool(dicPoints.get(vc2iKey, false))
	dicPoints[vc2iKey] = bolBranch
	nodTrain.points_set.emit(vc2iKey, bolBranch)
	return true


## Sets the points for station intIndex: into its siding or loop (from the end the train
## comes to it by), or straight on past them for a main-line station. True if any changed.
func route_to(intIndex: int) -> bool:
	var objRoute := nodTrain.nodRailway.objRoute
	var objStation := objRoute.get_station(intIndex)
	if objStation == null:
		return false
	var bolChanged := false
	var dicPoints := nodTrain.nodRailway.dicPoints
	var fltHere := nodTrain.get_main_distance()
	var intDir := nodTrain.get_direction()
	# Every branch between here and the station: into it if it's the station's, else straight on.
	var fltTo := _lap(objStation.get_middle(), fltHere, intDir)
	for objBranch: RailBranch in objRoute.get_junctions():
		var fltJoin := _lap(objBranch.fltJoinAt, fltHere, intDir)
		var bolBetween := (fltJoin - fltHere) * float(intDir) > -50.0 and (fltJoin - fltTo) * float(intDir) < 0.0
		if not bolBetween and objBranch.intIndex != objStation.intBranch:
			continue
		var bolWant := objBranch.intIndex == objStation.intBranch
		var vc2iKey := Vector2i(objBranch.intIndex, 0 if intDir > 0 else 1)
		if intDir < 0 and objBranch.enmKind != RailBranch.Kind.LOOP:
			continue # A siding can only be entered going forwards.
		if nodTrain.objPath.is_locked(vc2iKey) or bool(dicPoints.get(vc2iKey, false)) == bolWant:
			continue
		dicPoints[vc2iKey] = bolWant
		nodTrain.points_set.emit(vc2iKey, bolWant)
		bolChanged = true
	return bolChanged


# ------------------------------------------------------------------ drawing

func _x(fltS: float, fltHere: float, intDir: int) -> float:
	var fltMargin := 26.0 * _fltScale
	var fltSpan := fltAhead + fltBehind
	var fltT := ((fltS - fltHere) * float(intDir) + fltBehind) / fltSpan
	return fltMargin + fltT * (size.x - 2.0 * fltMargin)


## On a closed line, the lap of distance fltS that shows on the strip now (else just fltS).
func _lap(fltS: float, fltHere: float, intDir: int) -> float:
	var objRoute := nodTrain.nodRailway.objRoute
	if not objRoute.bolLoop:
		return fltS
	var fltFrom := fltHere - (fltBehind if intDir > 0 else fltAhead)
	return fltFrom + fposmod(fltS - fltFrom, objRoute.get_length())


## How far out from the main line a branch is drawn (pixels).
func _gap_of(objBranch: RailBranch) -> float:
	return (FLT_SPUR_GAP if objBranch.enmKind == RailBranch.Kind.SPUR else FLT_BRANCH_GAP) * _fltScale


func _draw() -> void:
	_arrHits.clear()
	if nodTrain == null or nodTrain.objPath == null or nodTrain.nodRailway.objRoute == null or nodJourney == null:
		return
	CabControl.draw_card(self, 0.6)
	var objRoute := nodTrain.nodRailway.objRoute
	var intDir := nodTrain.get_direction()
	var fltHere := nodTrain.get_main_distance()
	var fltSpurSide := _spur_side()
	var fltY := FLT_LINE_AT * _fltScale + (FLT_SPUR_ROOM * _fltScale if fltSpurSide < 0.0 else 0.0)
	var fltW := maxf(2.0 * _fltScale, 1.5)
	var fltFrom := fltHere - (fltBehind if intDir > 0 else fltAhead)
	var fltTo := fltHere + (fltAhead if intDir > 0 else fltBehind)
	var fltPlanned := objRoute.get_length()
	var bolRound := objRoute.bolLoop
	var fltX0 := _x(fltFrom if bolRound else maxf(fltFrom, 0.0), fltHere, intDir)
	var fltX1 := _x(fltTo if bolRound else minf(fltTo, fltPlanned), fltHere, intDir)
	# Tunnels, under the line.
	for intT: int in objRoute.get_tunnel_count():
		var objTunnel := objRoute.get_tunnel(intT)
		if objTunnel.fltTo < fltFrom or objTunnel.fltFrom > fltTo:
			continue
		var fltA := _x(objTunnel.fltFrom, fltHere, intDir)
		var fltB := _x(objTunnel.fltTo, fltHere, intDir)
		draw_rect(Rect2(Vector2(minf(fltA, fltB), fltY - 5.0 * _fltScale), Vector2(absf(fltB - fltA), 10.0 * _fltScale)), COL_TUNNEL)
	draw_line(Vector2(fltX0, fltY), Vector2(fltX1, fltY), COL_LINE, fltW)
	if fltFrom < 0.0 and not bolRound:
		var fltXB := _x(0.0, fltHere, intDir)
		draw_line(Vector2(fltXB, fltY - 6.0 * _fltScale), Vector2(fltXB, fltY + 6.0 * _fltScale), COL_LINE, fltW * 1.5)
	if fltTo > fltPlanned and objRoute.is_finished() and not bolRound:
		draw_line(Vector2(fltX1, fltY - 6.0 * _fltScale), Vector2(fltX1, fltY + 6.0 * _fltScale), COL_LINE, fltW * 1.5)
	elif fltTo > fltPlanned and not bolRound:
		CabControl.draw_label(self, Vector2(fltX1 + 14.0 * _fltScale, fltY), "…", roundi(16.0 * _fltScale), COL_DIM)
	# Branches and their points.
	var dicPoints := nodTrain.nodRailway.dicPoints
	for objBranch: RailBranch in objRoute.get_junctions():
		var intB := objBranch.intIndex
		var fltJoin := _lap(objBranch.fltJoinAt, fltHere, intDir)
		var fltEnd := _spur_end(objBranch) if objBranch.enmKind == RailBranch.Kind.SPUR else fltJoin + objBranch.fltLength
		if fltEnd < fltFrom or fltJoin > fltTo:
			continue
		var fltBY := fltY + _gap_of(objBranch) * float(objBranch.intSide * intDir)
		if objBranch.enmKind == RailBranch.Kind.SPUR:
			_draw_spur(objBranch, fltJoin, fltEnd, fltFrom, fltTo, fltY, fltBY)
			continue
		var fltJ := _x(fltJoin, fltHere, intDir)
		var fltJ2 := _x(fltJoin + RailBranch.FLT_TURNOUT, fltHere, intDir)
		var fltE := _x(fltEnd, fltHere, intDir)
		var bolLoop := objBranch.enmKind == RailBranch.Kind.LOOP
		var fltE2 := _x(fltEnd - RailBranch.FLT_TURNOUT, fltHere, intDir) if bolLoop else fltE
		var colBranch := COL_LINE if objBranch.is_ready() else COL_DIM
		draw_line(Vector2(fltJ, fltY), Vector2(fltJ2, fltBY), colBranch, fltW)
		draw_line(Vector2(fltJ2, fltBY), Vector2(fltE2, fltBY), colBranch, fltW)
		if bolLoop:
			draw_line(Vector2(fltE2, fltBY), Vector2(fltE, fltY), colBranch, fltW)
		else:
			draw_line(Vector2(fltE, fltBY - 5.0 * _fltScale), Vector2(fltE, fltBY + 5.0 * _fltScale), colBranch, fltW * 1.5)
		_draw_points(Vector2i(intB, 0), Vector2(fltJ, fltY), Vector2(fltJ2, fltBY), dicPoints)
		if bolLoop:
			_draw_points(Vector2i(intB, 1), Vector2(fltE, fltY), Vector2(fltE2, fltBY), dicPoints)
	# Stations.
	var intSize := roundi(13.0 * _fltScale)
	for objStation: RailStation in objRoute.get_all_stations():
		var intI := objStation.intIndex
		var fltStart := _lap(objStation.fltStart, fltHere, intDir)
		var fltEnd := fltStart + objStation.fltEnd - objStation.fltStart
		if fltEnd < fltFrom or fltStart > fltTo:
			continue
		var objOn := objRoute.get_branch(objStation.intBranch)
		# (On a spur, the platform and name go on the outside, clear of the main line.)
		var fltSide := float((objOn.intSide if objStation.is_cargo_only() else objStation.intSide) * intDir)
		var fltOn := fltY + (_gap_of(objOn) * fltSide if objOn != null else 0.0)
		var fltPY := fltOn + 6.0 * _fltScale * fltSide
		var fltA := _x(fltStart, fltHere, intDir)
		var fltB := _x(fltEnd, fltHere, intDir)
		draw_rect(Rect2(Vector2(minf(fltA, fltB), fltPY - 2.5 * _fltScale), Vector2(maxf(absf(fltB - fltA), 3.0 * _fltScale), 5.0 * _fltScale)), COL_PLATFORM)
		var intFor := nodJourney.passengers_for(intI)
		var intParcels := nodJourney.parcels_for(intI)
		var strName := objStation.strName
		var strJobs := ""
		if intFor > 0:
			strJobs += "%d%s" % [intFor, " passenger" if intFor == 1 else " passengers"]
		if intParcels > 0:
			strJobs += ("  ·  " if strJobs != "" else "") + "%d %s" % [intParcels, "parcel" if intParcels == 1 else "parcels"]
		if objStation.is_cargo_only():
			var intWaiting := (nodJourney.waiting_at(intI).parcels as Array).size()
			strJobs = "%d %s waiting" % [intWaiting, "parcel" if intWaiting == 1 else "parcels"]
		var fltLX := (fltA + fltB) * 0.5
		# (Its name on the other side of the line where a spur runs past.)
		if objOn == null and fltSide == fltSpurSide and _beside_spur(fltStart, fltHere, intDir):
			fltSide = -fltSide
		var fltLY := fltOn + (24.0 if fltSide > 0.0 else -30.0) * _fltScale
		var colName := COL_SET if intFor + intParcels > 0 else Color(0.93, 0.94, 0.97)
		CabControl.draw_label(self, Vector2(fltLX, fltLY), strName, intSize, colName)
		if strJobs != "":
			CabControl.draw_label(self, Vector2(fltLX, fltLY + (intSize + 2) * (1.0 if fltSide > 0.0 else -1.0)), strJobs, roundi(intSize * 0.85), COL_DIM)
		var fltNameW := ThemeDB.fallback_font.get_string_size(strName, HORIZONTAL_ALIGNMENT_LEFT, -1, intSize).x
		_arrHits.append({"rect": Rect2(Vector2(fltLX - fltNameW * 0.5 - 4.0, fltLY - intSize), Vector2(fltNameW + 8.0, intSize * 1.6)), "station": intI})
	# The train, pointing right (the way it is going).
	var fltTrainLen := nodTrain.get_train_length()
	var fltTX := _x(fltHere, fltHere, intDir)
	var fltTB := _x(fltHere - fltTrainLen * float(intDir), fltHere, intDir)
	var fltOnY := fltY
	var intLead := nodTrain.get_lead_track()
	if intLead >= 0:
		fltOnY += _gap_of(objRoute.get_branch(intLead)) * float(objRoute.get_branch(intLead).intSide * intDir)
	draw_rect(Rect2(Vector2(minf(fltTB, fltTX) - 3.0 * _fltScale, fltOnY - 4.0 * _fltScale), Vector2(absf(fltTX - fltTB) + 6.0 * _fltScale, 8.0 * _fltScale)), COL_TRAIN)
	var fltTip := maxf(fltTX, fltTB) + 3.0 * _fltScale
	draw_colored_polygon(PackedVector2Array([Vector2(fltTip, fltOnY - 6.0 * _fltScale), Vector2(fltTip + 7.0 * _fltScale, fltOnY), Vector2(fltTip, fltOnY + 6.0 * _fltScale)]), COL_TRAIN)
	# Who is aboard for the next few stations, while there's time to read it.
	if _fltNames >= 1.0:
		CabControl.draw_label(self, Vector2(size.x * 0.5, size.y - 14.0 * _fltScale), jobs_line(), roundi(13.0 * _fltScale), COL_DIM)


## The other side of a valley fork, as much of it as the strip shows: up to its buffer stop, or
## trailing off while the fork isn't decided.
func _draw_spur(objSpur: RailBranch, fltJoin: float, fltEnd: float, fltFrom: float, fltTo: float, fltY: float, fltBY: float) -> void:
	var fltHere := nodTrain.get_main_distance()
	var intDir := nodTrain.get_direction()
	var fltW := maxf(2.0 * _fltScale, 1.5)
	var fltOut := fltJoin + RailBranch.FLT_TURNOUT * 3.0 # Drawn wholly beside the line from here on.
	var vc2Join := Vector2(_x(fltJoin, fltHere, intDir), fltY)
	var vc2Out := Vector2(_x(fltOut, fltHere, intDir), fltBY)
	if fltJoin >= fltFrom and fltOut <= fltTo:
		draw_line(vc2Join, vc2Out, COL_LINE, fltW)
	var fltA := _x(maxf(fltOut, fltFrom), fltHere, intDir)
	var fltB := _x(minf(fltEnd, fltTo), fltHere, intDir)
	if fltOut < fltTo:
		draw_line(Vector2(fltA, fltBY), Vector2(fltB, fltBY), COL_LINE, fltW)
		if objSpur.is_open():
			CabControl.draw_label(self, Vector2(fltB + 12.0 * _fltScale * float(intDir), fltBY), "…", roundi(16.0 * _fltScale), COL_DIM)
		elif fltEnd <= fltTo:
			draw_line(Vector2(fltB, fltBY - 5.0 * _fltScale), Vector2(fltB, fltBY + 5.0 * _fltScale), COL_LINE, fltW * 1.5)
	if fltJoin >= fltFrom:
		_draw_points(Vector2i(objSpur.intIndex, 0), vc2Join, vc2Out, nodTrain.nodRailway.dicPoints)


## The spur the strip shows, or null.
func _spur_shown() -> RailBranch:
	if nodTrain == null or nodTrain.objPath == null or nodTrain.nodRailway.objRoute == null:
		return null
	var fltHere := nodTrain.get_main_distance()
	var bolOn := nodTrain.get_direction() > 0
	for objSpur: RailBranch in nodTrain.nodRailway.objRoute.get_spurs():
		if _spur_end(objSpur) > fltHere - (fltBehind if bolOn else fltAhead) and objSpur.fltJoinAt < fltHere + (fltAhead if bolOn else fltBehind):
			return objSpur
	return null


## Which side of the line on the card that spur is drawn: -1 above, 1 below, 0 none.
func _spur_side() -> float:
	var objSpur := _spur_shown()
	return float(objSpur.intSide * nodTrain.get_direction()) if objSpur != null else 0.0


## Where a spur is drawn to (m along the main line).
static func _spur_end(objSpur: RailBranch) -> float:
	var fltEnd := objSpur.fltJoinAt + objSpur.fltLength
	return minf(fltEnd, objSpur.objSpurStation.fltEnd + 500.0) if objSpur.is_open() else fltEnd


## True when the spur on the strip (or its station's name) is drawn beside a station there.
func _beside_spur(fltStation: float, fltHere: float, intDir: int) -> bool:
	var objSpur := _spur_shown()
	var fltRoom := absf(_x(fltHere + 1000.0, fltHere, intDir) - _x(fltHere, fltHere, intDir)) / 1000.0
	fltRoom = 70.0 * _fltScale / maxf(fltRoom, 0.001) # Half a name, in metres.
	return fltStation > objSpur.fltJoinAt - fltRoom and fltStation < _spur_end(objSpur) + fltRoom


## A set of points: a ring at the junction, filled green on the way it's set (a short tick
## along the main line or along the branch).
func _draw_points(vc2iKey: Vector2i, vc2At: Vector2, vc2Branch: Vector2, dicPoints: Dictionary) -> void:
	var bolBranch := bool(dicPoints.get(vc2iKey, false))
	var bolLocked := nodTrain.objPath.is_locked(vc2iKey)
	var colSet := COL_LOCKED if bolLocked else COL_SET
	var vc2Toward := (vc2Branch - vc2At).normalized() if bolBranch else Vector2(signf(vc2Branch.x - vc2At.x), 0.0)
	draw_line(vc2At, vc2At + vc2Toward * 16.0 * _fltScale, colSet, maxf(3.0 * _fltScale, 2.0))
	draw_arc(vc2At, 6.0 * _fltScale, 0.0, TAU, 16, colSet, maxf(1.5 * _fltScale, 1.0))
	var fltR := 11.0 * _fltScale
	_arrHits.push_front({"rect": Rect2(vc2At - Vector2(fltR, fltR), Vector2(fltR, fltR) * 2.0), "points": vc2iKey})


## "For Fernthwaite: Ada (going home), Tom  ·  milk churn for Mrs Pike" for the nearest
## stations people aboard are going to.
func jobs_line() -> String:
	var dicBy := {}
	for dicWho: Dictionary in nodJourney.arrPassengers:
		var intTo := int(dicWho.get("to", 0))
		if not dicBy.has(intTo):
			dicBy[intTo] = []
		(dicBy[intTo] as Array).append(str(dicWho.get("name", "someone")))
	for dicWhat: Dictionary in nodJourney.arrParcels:
		var intTo := int(dicWhat.get("to", 0))
		if not dicBy.has(intTo):
			dicBy[intTo] = []
		(dicBy[intTo] as Array).append("%s for %s" % [str(dicWhat.get("kind", "parcel")), str(dicWhat.get("for", "someone"))])
	if dicBy.is_empty():
		return "Nobody aboard yet: stop at a platform to pick people up"
	var arrKeys: Array = dicBy.keys()
	arrKeys.sort()
	var arrParts: Array[String] = []
	for varKey: Variant in arrKeys.slice(0, 3):
		var arrWho: Array = dicBy[varKey]
		var strWho := ", ".join(PackedStringArray(arrWho.slice(0, 3)))
		if arrWho.size() > 3:
			strWho += " +%d" % (arrWho.size() - 3)
		arrParts.append("%s: %s" % [nodJourney.station_name(int(varKey)), strWho])
	return "   ·   ".join(PackedStringArray(arrParts))
