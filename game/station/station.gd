class_name Station
extends Node3D
## One station by the line, drawn: the platform (swept along the line, so it follows a
## gentle curve, with ramps at both ends), the station house with its canopy, name boards,
## lamps, benches, a stop board at each end, and the passengers and parcels waiting.
##
## A siding station's platform is beside its siding (RailStation.intBranch), on the far side
## from the main line.
##
## Drop it in: you don't; the Railway node makes one for each station near the train (and
## the title scene one for the first station). build() lays it out from a RailStation.
## Everything but the platform comes from ModelOverride ids (see model_placeholders.cfg and
## tools/build_station.gd), so your own models in user_models/ are used where you have them.
##
## The pieces are put up a few at a time (PIECE_BUDGET_MS a frame), so a station appearing
## ahead never stalls a frame; the platform itself is there at once.
##
## Like the track chunks, its children are placed relative to `vc2At` (world x, z of the
## platform's middle) and the node itself is put there in scene space, so it follows the
## terrain's floating origin.

const FLT_EDGE := 1.65 # m from the centre line to the platform edge.
const FLT_COPING := 0.45 # m of pale edging along the top of the edge.
const FLT_BACK := 6.8 # m from the centre line to the back of the platform.
const FLT_TOP := 1.55 # m above the bed (about the carriage floors).
const FLT_FOOT := -0.8 # m above the bed where the platform walls stop (under the ground).
const FLT_RAMP := 8.0 # m of ramp down to the ground at each end.
const FLT_SAMPLE := 2.5 # m between platform cross-sections.
## m above the bed where the ramps end: under the levelled ground (fltFormationDrop, 0.3 m
## below the bed), so the ramp's end never lies in the ground's plane and flickers.
const FLT_RAMP_FOOT := -0.55

## Metres from the platform's middle where the season's decorations stand.
const ARR_DECOR_ALONG: Array[float] = [-37.0, -22.0, -7.6, 7.6, 22.0, 37.0]

## Metres from the platform's middle where the benches stand, and how far out from the track.
const ARR_BENCHES: Array[float] = [-42.0, -14.0, 14.0, 42.0]
const FLT_BENCH_OUT := FLT_BACK - 1.0

const STR_BUILDING := "station/building"
const STR_NAME_BOARD := "station/name_board"
const STR_STOP_BOARD := "station/stop_board"
const STR_LAMP := "station/lamp"
const STR_BENCH := "station/bench"
const STR_PARCEL := "station/parcel"

## Milliseconds a frame spent putting up pieces (models), after the first.
const FLT_PIECE_BUDGET_MS := 2.0

const ARR_COATS: Array[Color] = [Color(0.72, 0.16, 0.14), Color(0.16, 0.3, 0.55), Color(0.2, 0.45, 0.3),
		Color(0.85, 0.62, 0.2), Color(0.45, 0.25, 0.5), Color(0.3, 0.3, 0.33), Color(0.9, 0.85, 0.75)]

var objStation: RailStation
## World x, z of the platform's middle; the node is placed here (in scene space).
var vc2At := Vector2.ZERO

var _objTrack: RailTrack # The main line, or the siding a siding station's platform is beside.
var _fltTrackOffset := 0.0 # Where that track's own distances start.
var _arrBoards: Array[Node3D] = []
var _arrThings: Array[Vector3] = [] # What stands on the platform (get_things()).
var _nodWaiting: Node3D
var _arrShownWho: Array[Dictionary] = []
var _arrShownWhat: Array[Dictionary] = []
var _bolShownAny := false
## While true (the arrival scene is playing here) show_waiting() only remembers what to show,
## and shows it once this is turned off again.
var bolWaitingHeld := false:
	set(bolNew):
		bolWaitingHeld = bolNew
		if not bolNew and _bolWaitPending:
			_bolWaitPending = false
			_bolShownAny = false
			show_waiting(_arrPendingWho, _arrPendingWhat)
var _bolWaitPending := false
var _arrPendingWho: Array[Dictionary] = []
var _arrPendingWhat: Array[Dictionary] = []
var _dicWaitingNodes := {} # Waiting passenger or parcel (Dictionary) -> its Node3D, once put up.
var _arrTodo: Array[Callable] = [] # Pieces still to put up.
var _arrWaitTodo: Array[Callable] = [] # Waiting passengers and parcels still to put up.

static var _matPlatform: StandardMaterial3D
static var _dicCoats := {}


## Lays the station out for objNewStation on objRoute.
func build(objRoute: RailRoute, objNewStation: RailStation) -> void:
	objStation = objNewStation
	_objTrack = objRoute.get_track(objStation.intBranch)
	_fltTrackOffset = objStation.fltTrackOffset # (A fork's station can be renumbered later.)
	name = "Station%d" % objStation.intIndex
	var vc3Mid := _point(objStation.get_middle())
	vc2At = Vector2(vc3Mid.x, vc3Mid.z)
	var mshPlatform := MeshInstance3D.new()
	mshPlatform.name = "Platform"
	mshPlatform.mesh = _platform_mesh()
	add_child(mshPlatform)

	var fltMid := objStation.get_middle()
	_arrTodo.append(_place.bind(STR_BUILDING, fltMid, FLT_BACK, 0.0))
	if not ModelOverride.has_override(STR_BUILDING):
		for fltAlong: float in [-4.5, 0.0, 4.5]: # (The placeholder's canopy posts.)
			_arrThings.append(Vector3(fltMid + fltAlong, FLT_BACK - 3.3, 0.12))
	for fltAlong: float in [-30.0, 30.0]:
		_add_long_thing(fltMid + fltAlong, FLT_BACK - 1.1, 1.6, 0.15)
		_arrTodo.append(func() -> void:
			var nodBoard := _place(STR_NAME_BOARD, fltMid + fltAlong, FLT_BACK - 1.1, 0.0)
			if nodBoard != null:
				_arrBoards.append(nodBoard)
				_set_name_text(nodBoard))
	var fltLamps := PackedFloat32Array()
	var fltS := objStation.fltStart + 9.0
	while fltS <= objStation.fltEnd - 9.0:
		if absf(fltS - fltMid) > 8.0:
			_arrTodo.append(_place.bind(STR_LAMP, fltS, FLT_BACK - 0.6, 0.0))
			_arrThings.append(Vector3(fltS, FLT_BACK - 0.6, 0.15))
			fltLamps.append(fltS)
		fltS += 17.0
	for fltAlong: float in ARR_BENCHES:
		_arrTodo.append(_place.bind(STR_BENCH, fltMid + fltAlong, FLT_BENCH_OUT, 0.0))
		_add_long_thing(fltMid + fltAlong, FLT_BENCH_OUT, 0.7, 0.3)
	_decorate(fltMid, fltLamps)
	# Stop boards: the front of a train going forwards stops at the far end's, going
	# backwards at the near end's. Each faces the train coming towards it.
	_arrTodo.append(_place.bind(STR_STOP_BOARD, objStation.stop_at(1), FLT_EDGE + 0.35, 1.0))
	_arrTodo.append(_place.bind(STR_STOP_BOARD, objStation.stop_at(-1), FLT_EDGE + 0.35, -1.0))
	for intWay: int in [1, -1]:
		_arrThings.append(Vector3(objStation.stop_at(intWay), FLT_EDGE + 0.35, 0.15))
	_nodWaiting = Node3D.new()
	_nodWaiting.name = "Waiting"
	add_child(_nodWaiting)
	set_process(true)


## The season's decorations (SeasonProps): a few along the back of the platform, clear of the
## lamps, and garlands from lamp to lamp.
func _decorate(fltMid: float, fltLamps: PackedFloat32Array) -> void:
	var dicDecor := SeasonProps.decor()
	var arrPieces: Array = dicDecor.platform
	var intPiece := objStation.intIndex
	for fltAlong: float in ARR_DECOR_ALONG:
		var fltAt := fltMid + fltAlong
		for fltLamp: float in fltLamps:
			if absf(fltAt - fltLamp) < 1.6:
				fltAt = fltLamp + 1.6
		if fltAt < objStation.fltStart + 3.0 or fltAt > objStation.fltEnd - 3.0:
			continue
		_arrTodo.append(_place.bind(str(arrPieces[posmod(intPiece, arrPieces.size())]), fltAt, FLT_BACK - 0.8, 0.0))
		_arrThings.append(Vector3(fltAt, FLT_BACK - 0.8, 0.5))
		intPiece += 1
	for intI: int in fltLamps.size() - 1:
		if fltLamps[intI + 1] - fltLamps[intI] < SeasonProps.FLT_GARLAND + 0.5: # (Not across the house.)
			_arrTodo.append(_place.bind(str(dicDecor.garland), (fltLamps[intI] + fltLamps[intI + 1]) * 0.5, FLT_BACK - 0.6, 0.0))


## Something fltHalf metres long to either side of its middle, along the platform.
func _add_long_thing(fltAlong: float, fltOut: float, fltHalf: float, fltRadius: float) -> void:
	for intI: int in 5:
		_arrThings.append(Vector3(fltAlong + fltHalf * (float(intI) * 0.5 - 1.0), fltOut, fltRadius))


## What stands on the platform for people to walk round (lamps, benches, boards, decorations):
## x metres along the line, y metres out from the track's centre line, z its radius. A new list.
func get_things() -> Array[Vector3]:
	return _arrThings.duplicate()


func _process(_fltDelta: float) -> void:
	build_pieces(FLT_PIECE_BUDGET_MS)


## Puts up pieces still to come for up to fltBudgetMs (at least one). False once all are up.
func build_pieces(fltBudgetMs: float) -> bool:
	var intStart := Time.get_ticks_usec()
	while not (_arrTodo.is_empty() and _arrWaitTodo.is_empty()):
		var cbNext: Callable = _arrTodo.pop_front() if not _arrTodo.is_empty() else _arrWaitTodo.pop_front()
		cbNext.call()
		if float(Time.get_ticks_usec() - intStart) >= fltBudgetMs * 1000.0:
			return true
	set_process(false)
	return false


## True while pieces are still being put up.
func is_building() -> bool:
	return not (_arrTodo.is_empty() and _arrWaitTodo.is_empty())


## Shows these passengers ({"coat": 0..6, ...}, looks by PassengerLook) and parcels waiting on the platform, each
## at its own spot (the same spot every time for the same list).
func show_waiting(arrWho: Array[Dictionary], arrWhat: Array[Dictionary]) -> void:
	if bolWaitingHeld:
		_bolWaitPending = true
		_arrPendingWho = arrWho.duplicate()
		_arrPendingWhat = arrWhat.duplicate()
		return
	if _nodWaiting == null or (_bolShownAny and arrWho == _arrShownWho and arrWhat == _arrShownWhat):
		return
	_bolShownAny = true
	_arrShownWho = arrWho.duplicate()
	_arrShownWhat = arrWhat.duplicate()
	for nodOld: Node in _nodWaiting.get_children():
		nodOld.queue_free()
	_dicWaitingNodes.clear()
	_arrWaitTodo.clear()
	set_process(true)
	var intPassengers := arrWho.size()
	var intParcels := arrWhat.size()
	var rngSpots := RandomNumberGenerator.new()
	rngSpots.seed = hash(Vector2i(objStation.intIndex, 977))
	var fltMid := objStation.get_middle()
	var arrTaken := get_things()
	for intI: int in mini(intParcels, 3):
		arrTaken.append(Vector3(fltMid + 9.0 + float(intI) * 0.8, FLT_BACK - 2.0, 0.9))
	for intI: int in intPassengers:
		# Here and there along the platform, a step back from the edge, in nobody's way.
		var vc2Spot := _free_spot(rngSpots, fltMid, arrTaken)
		var fltAlong := vc2Spot.x
		var fltOut := vc2Spot.y
		arrTaken.append(Vector3(fltAlong, fltOut, 0.35))
		var fltTurn := rngSpots.randf_range(-0.7, 0.7)
		var dicWho: Dictionary = arrWho[intI]
		_arrWaitTodo.append(func() -> void:
			var nodPerson := _stand(PassengerLook.make(dicWho), fltAlong, fltOut, 0.0, _nodWaiting)
			if nodPerson == null:
				return
			nodPerson.rotate_y(fltTurn)
			_dicWaitingNodes[dicWho] = nodPerson)
	for intI: int in intParcels:
		var fltTurn := rngSpots.randf_range(-0.2, 0.2)
		var fltAlong := fltMid + 9.0 + float(intI % 3) * 0.8
		var fltOut := FLT_BACK - 2.0 - floorf(intI / 3.0) * 0.7
		var dicWhat: Dictionary = arrWhat[intI]
		_arrWaitTodo.append(func() -> void:
			var nodParcel := _place(SeasonProps.parcel_id(dicWhat), fltAlong, fltOut, 0.0, _nodWaiting)
			if nodParcel != null:
				nodParcel.rotate_y(fltTurn)
				_dicWaitingNodes[dicWhat] = nodParcel)


## Somewhere for someone to wait, clear of what's there (the last one tried, if nowhere is).
func _free_spot(rngSpots: RandomNumberGenerator, fltMid: float, arrTaken: Array[Vector3]) -> Vector2:
	var vc2Spot := Vector2.ZERO
	for intTry: int in 20:
		vc2Spot = Vector2(fltMid + rngSpots.randf_range(-36.0, 36.0), rngSpots.randf_range(FLT_EDGE + 1.2, FLT_BACK - 1.8))
		var bolFree := true
		for vc3Taken: Vector3 in arrTaken:
			if vc2Spot.distance_to(Vector2(vc3Taken.x, vc3Taken.y)) < vc3Taken.z + 0.4:
				bolFree = false
				break
		if bolFree:
			break
	return vc2Spot


## The people and parcels waiting that nobody has taken over (take_waiting_node()).
func get_waiting_nodes() -> Array[Node3D]:
	var arrNodes: Array[Node3D] = []
	for nodItem: Node3D in _dicWaitingNodes.values():
		if is_instance_valid(nodItem):
			arrNodes.append(nodItem)
	return arrNodes


## Those of them who are people, and the parcels that someone in a story has with them.
func get_waiting_people() -> Array[Node3D]:
	var arrPeople: Array[Node3D] = []
	for dicItem: Dictionary in _dicWaitingNodes:
		if is_instance_valid(_dicWaitingNodes[dicItem]) and (not dicItem.has("kind") or dicItem.has("story")):
			arrPeople.append(_dicWaitingNodes[dicItem])
	return arrPeople


## The figure (or parcel) put up for a waiting passenger (or parcel) dictionary, or null
## (not up yet, or not waiting here). The arrival scene takes it over (reparents it).
func take_waiting_node(dicItem: Dictionary) -> Node3D:
	var nodItem: Node3D = _dicWaitingNodes.get(dicItem, null)
	_dicWaitingNodes.erase(dicItem)
	if nodItem != null and not is_instance_valid(nodItem):
		return null
	return nodItem


## Tints a person model's "Coat" mesh (any MeshInstance3D named Coat in it).
static func dress(nodPerson: Node3D, colCoat: Color) -> void:
	var nodCoat := nodPerson.find_child("Coat", true, false) as MeshInstance3D
	if nodCoat != null:
		nodCoat.material_override = _coat(colCoat)


## A point on the platform (local to this node): beside main-line distance fltS, fltOff
## metres out from the track's centre line on the platform side, on the platform's top.
func platform_point(fltS: float, fltOff: float) -> Vector3:
	var vc3Fwd := _forward(fltS)
	var vc3Out := _out(Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized())
	return _point(fltS) + vc3Out * fltOff + Vector3.UP * FLT_TOP - Vector3(vc2At.x, 0.0, vc2At.y)


## Unit direction (local, flat) from the track out across the platform at fltS.
func platform_out(fltS: float) -> Vector3:
	var vc3Fwd := _forward(fltS)
	return _out(Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized())


## Unit direction (local, flat) along the platform at fltS, towards larger distances.
func platform_along(fltS: float) -> Vector3:
	var vc3Fwd := _forward(fltS)
	return Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized()


## A piece from ModelOverride at fltS along the line, fltOff out from the centre line on the
## platform side, standing on the platform. fltFacing 0: -Z faces the track; 1 or -1: -Z
## faces a train coming along the line going forwards or backwards.
func _place(strId: String, fltS: float, fltOff: float, fltFacing: float, nodParent: Node3D = self) -> Node3D:
	return _stand(ModelOverride.instantiate(strId), fltS, fltOff, fltFacing, nodParent)


## The same for a piece already made (null: nothing to place).
func _stand(nodPiece: Node3D, fltS: float, fltOff: float, fltFacing: float, nodParent: Node3D) -> Node3D:
	if nodPiece == null:
		return null
	var vc3Fwd := _forward(fltS)
	var vc3Flat := Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized()
	var vc3Out := _out(vc3Flat)
	var vc3Look := -vc3Out if fltFacing == 0.0 else -vc3Flat * fltFacing
	var vc3At := _point(fltS) + vc3Out * fltOff + Vector3.UP * FLT_TOP
	# Keep any offset, turn or scale your model map gave the piece, in its own frame.
	var basFace := Basis.looking_at(vc3Look, Vector3.UP)
	nodPiece.transform = Transform3D(basFace, vc3At - Vector3(vc2At.x, 0.0, vc2At.y)) * nodPiece.transform
	nodParent.add_child(nodPiece)
	return nodPiece


## The bed's centre line beside main-line distance fltS (on the siding, for a siding station).
func _point(fltS: float) -> Vector3:
	return _objTrack.sample_point(fltS - _fltTrackOffset)


func _forward(fltS: float) -> Vector3:
	return _objTrack.sample_forward(fltS - _fltTrackOffset)


## Away from the track on the platform side.
func _out(vc3Flat: Vector3) -> Vector3:
	return Vector3(-vc3Flat.z, 0.0, vc3Flat.x) * float(objStation.intSide)


## Puts the station's name on its boards again (a fork's stations swap names with the sides).
func show_name() -> void:
	for nodBoard: Node3D in _arrBoards:
		_set_name_text(nodBoard)


func _set_name_text(nodBoard: Node3D) -> void:
	var lblName := nodBoard.find_child("NameText", true, false) as Label3D
	if lblName == null:
		lblName = Label3D.new()
		lblName.name = "NameText"
		lblName.font_size = 64
		lblName.pixel_size = 0.004
		lblName.modulate = Color(0.08, 0.12, 0.2)
		lblName.rotation.y = PI
		lblName.double_sided = false
		var nodMarker := nodBoard.find_child("Name", true, false) as Node3D
		if nodMarker != null:
			nodMarker.add_child(lblName)
		else:
			lblName.position = Vector3(0.0, 2.2, -0.07)
			nodBoard.add_child(lblName)
	lblName.text = objStation.strName


## The platform: a slab from the edge to the back, swept along the line, ramping down to
## the ground at each end. Stone sides, pale edging, a snowy-grey top (plain paving
## outside winter).
func _platform_mesh() -> ArrayMesh:
	var stTool := SurfaceTool.new()
	stTool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vc3Shift := Vector3(vc2At.x, 0.0, vc2At.y)
	var fltS0 := objStation.fltStart - FLT_RAMP
	var fltS1 := objStation.fltEnd + FLT_RAMP
	var intCount := maxi(ceili((fltS1 - fltS0) / FLT_SAMPLE), 1)
	var arrSections: Array[PackedVector3Array] = []
	var arrOut: Array[Vector3] = []
	for intI: int in intCount + 1:
		var fltS := lerpf(fltS0, fltS1, float(intI) / float(intCount))
		var fltTop := FLT_TOP
		if fltS < objStation.fltStart:
			fltTop = lerpf(FLT_RAMP_FOOT, FLT_TOP, (fltS - fltS0) / FLT_RAMP)
		elif fltS > objStation.fltEnd:
			fltTop = lerpf(FLT_TOP, FLT_RAMP_FOOT, (fltS - objStation.fltEnd) / FLT_RAMP)
		var vc3Fwd := _forward(fltS)
		var vc3Out := _out(Vector3(vc3Fwd.x, 0.0, vc3Fwd.z).normalized())
		var vc3P := _point(fltS) - vc3Shift
		# Cross-section from the foot of the edge, up, across the top, down the back.
		var arrSection := PackedVector3Array([
			vc3P + vc3Out * FLT_EDGE + Vector3.UP * FLT_FOOT,
			vc3P + vc3Out * FLT_EDGE + Vector3.UP * fltTop,
			vc3P + vc3Out * (FLT_EDGE + FLT_COPING) + Vector3.UP * fltTop,
			vc3P + vc3Out * FLT_BACK + Vector3.UP * fltTop,
			vc3P + vc3Out * FLT_BACK + Vector3.UP * FLT_FOOT])
		arrSections.append(arrSection)
		arrOut.append(vc3Out)
	var arrColours: Array[Color] = [Color(0.5, 0.47, 0.44), Color(0.9, 0.87, 0.76),
			Color(0.74, 0.76, 0.8) if GameSettings.enmSeason == Seasons.Season.WINTER else Color(0.4, 0.37, 0.33), Color(0.5, 0.47, 0.44)]
	for intI: int in intCount:
		var arrA := arrSections[intI]
		var arrB := arrSections[intI + 1]
		for intE: int in 4:
			var vc3A0 := arrA[intE]
			var vc3A1 := arrA[intE + 1]
			var vc3B0 := arrB[intE]
			var vc3B1 := arrB[intE + 1]
			# Outward normal: the section edge turned a quarter (up -> towards the track,
			# across -> up, down -> away).
			var vc3Edge := vc3A1 - vc3A0
			var fltAcross := vc3Edge.dot(arrOut[intI])
			var vc3Normal := (arrOut[intI] * vc3Edge.y * -1.0 + Vector3.UP * fltAcross).normalized()
			_quad(stTool, vc3A0, vc3A1, vc3B1, vc3B0, vc3Normal, arrColours[intE])
	stTool.set_material(_platform_material())
	return stTool.commit()


## Two triangles, wound so they face vc3Normal (Godot: clockwise seen from the front).
static func _quad(stTool: SurfaceTool, vc3A: Vector3, vc3B: Vector3, vc3C: Vector3, vc3D: Vector3, vc3Normal: Vector3, colFace: Color) -> void:
	var bolFlip := (vc3B - vc3A).cross(vc3C - vc3A).dot(vc3Normal) > 0.0
	var arrOrder := PackedVector3Array([vc3A, vc3C, vc3B, vc3A, vc3D, vc3C]) if bolFlip else PackedVector3Array([vc3A, vc3B, vc3C, vc3A, vc3C, vc3D])
	for vc3V: Vector3 in arrOrder:
		stTool.set_color(colFace)
		stTool.set_normal(vc3Normal)
		stTool.add_vertex(vc3V)


static func _platform_material() -> StandardMaterial3D:
	if _matPlatform == null:
		_matPlatform = StandardMaterial3D.new()
		_matPlatform.vertex_color_use_as_albedo = true
		_matPlatform.roughness = 0.9
	return _matPlatform


static func _coat(colCoat: Color) -> StandardMaterial3D:
	var strKey := colCoat.to_html()
	if not _dicCoats.has(strKey):
		var matCoat := StandardMaterial3D.new()
		matCoat.albedo_color = colCoat
		matCoat.roughness = 0.85
		_dicCoats[strKey] = matCoat
	return _dicCoats[strKey]
