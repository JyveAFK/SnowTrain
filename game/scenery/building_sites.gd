class_name BuildingSites
extends RefCounted
## Where the buildings stand: lone cottages, farmsteads and the odd hamlet scattered over the
## valley floors, mostly well away from the line and now and then close to it, and the extra
## buildings and clock tower round the rare big station (RailStation.is_big()).
##
## The scattered ones don't depend on the line: the world is cut into squares of FLT_CELL and
## each holds at most one site, picked from the seed and the square, on the natural ground. So
## the same seed always has the same buildings, in whatever order they are asked for, and the
## trees keep clear of them from the start. Buildings (the drawing node) leaves out those the
## railway has taken the ground of, and some of those near it.
##
## A big station's buildings are picked beside its platform once the line there is laid
## (add_village(), called by Buildings).
##
## A site is a Dictionary: "at" (world x, z), "radius" (m), "items": an Array of
## {"id" (ModelOverride id), "at" (world x, z), "turn" (radians about Y, the front is -Z),
## "scale", "pick" (a number to choose colours with)}. "near" (0 to 1) is a roll for leaving
## out some of those near the line.
##
## Drop it in: you don't; SnowMountainSettings.prepare() makes one. get_site(), trees_off()
## and trodden() are safe on any thread.

const STR_COTTAGE := "building/cottage"
const STR_HOUSE := "building/house"
const STR_FARMHOUSE := "building/farmhouse"
const STR_BARN := "building/barn"
const STR_SHED := "building/shed"
const STR_SILO := "building/silo"
const STR_CHAPEL := "building/chapel"
const STR_CLOCK_TOWER := "building/clock_tower"

const FLT_CELL := 640.0 # m, side of a square holding at most one site.
## Share of the squares on good ground that hold a site: on farmland, and elsewhere.
const FLT_FARM_CHANCE := 0.75
const FLT_WILD_CHANCE := 0.45
const FLT_HAMLET_SHARE := 0.07 # Sites that are a hamlet.
## Added to those three at SnowMountainSettings.fltBusier 1 (busier villages, Career).
const FLT_BUSIER_FARM := 0.2
const FLT_BUSIER_WILD := 0.3
const FLT_BUSIER_HAMLET := 0.25
const FLT_FARM_SHARE := 0.6 # Sites on farmland that are a farmstead.
const INT_TRIES := 4 # Spots tried in a square.
const FLT_MAX_SIDE := 0.3 # Furthest up the valley side (SnowMountainSettings.valley_side()).
const FLT_MAX_SLOPE := 0.16 # Steepest ground under a site (rise over run).
## The clock tower: metres along the platform from its middle, and out from the track's centre.
const FLT_TOWER_ALONG := 24.0
const FLT_TOWER_OUT := 18.5
const FLT_TRACK_ROOM := 14.0 # m from a building's edge to the centre of any track, at least.
const INT_CIRCLE := 3 # Floats per circle kept clear of trees: x, z, radius.

var _resWorld: WeakRef # The SnowMountainSettings (it holds this, so not a strong reference).
var _dicSites := {} # Vector2i square -> site Dictionary (empty: none there)
## Vector2i square -> PackedFloat32Array of the circles touching it (never changed once stored).
var _dicCircles := {}
var _dicVillages := {} # int station index -> site Dictionary
var _mtxLock := Mutex.new()
## Only in a thread_view(): the square asked about last and its circles.
var _bolView := false
var _vc2iLast := Vector2i(0x7FFFFFFF, 0)
var _fltLast := PackedFloat32Array()


func _init(resWorld: SnowMountainSettings) -> void:
	_resWorld = weakref(resWorld)


## The same sites for one thread to use alone and for a short while (one terrain cell), with
## that thread's copy of the world: it looks a square up once, not at every point in it.
func thread_view(resWorld: SnowMountainSettings) -> BuildingSites:
	var objView := BuildingSites.new(resWorld)
	objView._dicSites = _dicSites
	objView._dicCircles = _dicCircles
	objView._dicVillages = _dicVillages
	objView._mtxLock = _mtxLock
	objView._bolView = true
	return objView


static func cell_at(fltX: float, fltZ: float) -> Vector2i:
	return Vector2i(floori(fltX / FLT_CELL), floori(fltZ / FLT_CELL))


## The site in a square, worked out the first time it is asked for. Empty: none.
func get_site(vc2iCell: Vector2i) -> Dictionary:
	_mtxLock.lock()
	var varKnown: Variant = _dicSites.get(vc2iCell)
	_mtxLock.unlock()
	if varKnown != null:
		return varKnown
	var dicSite := _pick_site(vc2iCell)
	_mtxLock.lock()
	if _dicSites.has(vc2iCell): # Another thread got there first, with the same answer.
		dicSite = _dicSites[vc2iCell]
	else:
		_dicSites[vc2iCell] = dicSite
		if not dicSite.is_empty():
			_add_circle(dicSite.at, dicSite.radius)
	_mtxLock.unlock()
	return dicSite


## True once a square's site has been worked out (get_site() is then instant; the first time
## it takes about a third of a millisecond).
func is_known(vc2iCell: Vector2i) -> bool:
	_mtxLock.lock()
	var bolKnown := _dicSites.has(vc2iCell)
	_mtxLock.unlock()
	return bolKnown


## The buildings round a big station, or empty until add_village().
func get_village(intStation: int) -> Dictionary:
	return _dicVillages.get(intStation, {})


## True where a building or its yard keeps trees off.
func trees_off(fltX: float, fltZ: float) -> bool:
	return _depth(fltX, fltZ) > 0.0


## How trodden the ground is round buildings, 0 to 1.
func trodden(fltX: float, fltZ: float) -> float:
	return smoothstep(0.35, 0.75, _depth(fltX, fltZ))


## How far inside the nearest circle a point is: 0 at its edge or outside, 1 in the middle.
func _depth(fltX: float, fltZ: float) -> float:
	var vc2iCell := cell_at(fltX, fltZ)
	var fltCircles := _fltLast if _bolView and vc2iCell == _vc2iLast else _circles(vc2iCell)
	if fltCircles.is_empty():
		return 0.0
	var fltDeepest := 0.0
	for intC: int in range(0, fltCircles.size(), INT_CIRCLE):
		var fltD := Vector2(fltX - fltCircles[intC], fltZ - fltCircles[intC + 1]).length()
		fltDeepest = maxf(fltDeepest, 1.0 - fltD / fltCircles[intC + 2])
	return fltDeepest


func _circles(vc2iCell: Vector2i) -> PackedFloat32Array:
	get_site(vc2iCell) # A site keeps inside its own square, so this is the only one to ask.
	_mtxLock.lock()
	var fltCircles: PackedFloat32Array = _dicCircles.get(vc2iCell, PackedFloat32Array())
	_mtxLock.unlock()
	if _bolView:
		_vc2iLast = vc2iCell
		_fltLast = fltCircles
	return fltCircles


## Registers a circle with every square it touches. Call with the lock held.
func _add_circle(vc2At: Vector2, fltRadius: float) -> void:
	var vc2iFrom := cell_at(vc2At.x - fltRadius, vc2At.y - fltRadius)
	var vc2iTo := cell_at(vc2At.x + fltRadius, vc2At.y + fltRadius)
	for intZ: int in range(vc2iFrom.y, vc2iTo.y + 1):
		for intX: int in range(vc2iFrom.x, vc2iTo.x + 1):
			var fltOld: PackedFloat32Array = _dicCircles.get(Vector2i(intX, intZ), PackedFloat32Array())
			var fltNew := fltOld.duplicate() # Readers may hold the old one: never change it.
			fltNew.append_array([vc2At.x, vc2At.y, fltRadius])
			_dicCircles[Vector2i(intX, intZ)] = fltNew


# ---------------------------------------------------------------- scattered sites

func _pick_site(vc2iCell: Vector2i) -> Dictionary:
	var resWorld := _resWorld.get_ref() as SnowMountainSettings
	var rngSite := RandomNumberGenerator.new()
	rngSite.seed = hash(Vector3i(vc2iCell.x, vc2iCell.y, resWorld.seed * 13 + 5077))
	var fltChance := rngSite.randf()
	var fltFarmChance := FLT_FARM_CHANCE + FLT_BUSIER_FARM * resWorld.fltBusier
	var fltWildChance := FLT_WILD_CHANCE + FLT_BUSIER_WILD * resWorld.fltBusier
	if fltChance > maxf(fltFarmChance, fltWildChance):
		return {}
	var bolHamlet := rngSite.randf() < FLT_HAMLET_SHARE + FLT_BUSIER_HAMLET * resWorld.fltBusier
	var bolFarm := rngSite.randf() < FLT_FARM_SHARE
	for intTry: int in INT_TRIES:
		var fltMargin := 60.0
		var vc2At := (Vector2(vc2iCell) * FLT_CELL) + Vector2(rngSite.randf_range(fltMargin, FLT_CELL - fltMargin), rngSite.randf_range(fltMargin, FLT_CELL - fltMargin))
		var vc4Field := resWorld.objFarmland.sample(vc2At.x, vc2At.y)
		var bolOnFarm := vc4Field.x >= 0.0
		if fltChance > (fltFarmChance if bolOnFarm else fltWildChance):
			continue
		var fltRadius := 52.0 if bolHamlet else (34.0 if bolFarm and bolOnFarm else 17.0)
		if not _ground_ok(resWorld, vc2At, fltRadius):
			continue
		var dicSite := {"at": vc2At, "radius": fltRadius, "near": rngSite.randf(), "items": []}
		# Farms line up with their fields.
		var fltTurn := rngSite.randf() * TAU
		if bolOnFarm:
			fltTurn = -resWorld.objFarmland.get_angle() + float(rngSite.randi() % 4) * PI * 0.5
		if bolHamlet:
			_hamlet(dicSite, fltTurn, rngSite)
		elif bolFarm and bolOnFarm:
			_farmstead(dicSite, fltTurn, rngSite)
		else:
			_cottage(dicSite, fltTurn, rngSite)
		return dicSite
	return {}


## Dry, gentle ground low on the valley side, below where trees stop.
func _ground_ok(resWorld: SnowMountainSettings, vc2At: Vector2, fltRadius: float) -> bool:
	var fltSide := resWorld.valley_side(vc2At.x, vc2At.y)
	if fltSide > FLT_MAX_SIDE:
		return false
	var fltLow := resWorld.natural_height(vc2At.x, vc2At.y)
	var fltHigh := fltLow
	if fltLow > resWorld.tree_line:
		return false
	for intK: int in 6:
		var vc2P := vc2At + Vector2.from_angle(TAU * float(intK) / 6.0) * fltRadius
		var fltH := resWorld.natural_height(vc2P.x, vc2P.y)
		fltLow = minf(fltLow, fltH)
		fltHigh = maxf(fltHigh, fltH)
		if resWorld.pond_amount(vc2P.x, vc2P.y, fltSide) > 0.0:
			return false
	return fltHigh - fltLow < fltRadius * 2.0 * FLT_MAX_SLOPE


## Adds a building at vc3Local (x right, z towards the back) from the site's middle.
static func _item(dicSite: Dictionary, strId: String, vc2Local: Vector2, fltSiteTurn: float, fltTurn: float, rngSite: RandomNumberGenerator) -> void:
	var vc3Off := Basis(Vector3.UP, fltSiteTurn) * Vector3(vc2Local.x, 0.0, vc2Local.y)
	(dicSite.items as Array).append({"id": strId, "at": (dicSite.at as Vector2) + Vector2(vc3Off.x, vc3Off.z),
		"turn": fltSiteTurn + fltTurn, "scale": rngSite.randf_range(0.92, 1.1), "pick": rngSite.randi() & 0xFFFF})


## One cottage or house, sometimes with a shed.
static func _cottage(dicSite: Dictionary, fltTurn: float, rngSite: RandomNumberGenerator) -> void:
	_item(dicSite, STR_HOUSE if rngSite.randf() < 0.3 else STR_COTTAGE, Vector2.ZERO, fltTurn, 0.0, rngSite)
	if rngSite.randf() < 0.4:
		_item(dicSite, STR_SHED, Vector2(11.0, 3.0), fltTurn, rngSite.randf_range(-0.2, 0.2), rngSite)


## A farmhouse, a barn and a shed round a yard, some with a silo or a second shed.
static func _farmstead(dicSite: Dictionary, fltTurn: float, rngSite: RandomNumberGenerator) -> void:
	_item(dicSite, STR_FARMHOUSE, Vector2(-9.0, 11.0), fltTurn, 0.0, rngSite)
	_item(dicSite, STR_BARN, Vector2(11.0, 11.0), fltTurn, 0.0, rngSite)
	_item(dicSite, STR_SHED, Vector2(17.0, -9.0), fltTurn, PI * 0.5, rngSite)
	if rngSite.randf() < 0.5:
		_item(dicSite, STR_SILO, Vector2(25.5, 5.0), fltTurn, 0.0, rngSite)
	if rngSite.randf() < 0.4:
		_item(dicSite, STR_SHED, Vector2(-17.0, -7.0), fltTurn, -PI * 0.5, rngSite)


## Five to eight cottages facing a green, a chapel at its head.
static func _hamlet(dicSite: Dictionary, fltTurn: float, rngSite: RandomNumberGenerator) -> void:
	_item(dicSite, STR_CHAPEL, Vector2(0.0, 32.0), fltTurn, 0.0, rngSite)
	var intCount := rngSite.randi_range(5, 8)
	for intI: int in intCount:
		# Angles round the green from the chapel's one side to its other.
		var fltA := PI * 0.5 + 0.7 + (TAU - 1.4) * (float(intI) + 0.5) / float(intCount) + rngSite.randf_range(-0.07, 0.07)
		var vc2P := Vector2.from_angle(fltA) * rngSite.randf_range(28.0, 35.0)
		# The front (-Z) looks at the middle.
		_item(dicSite, STR_HOUSE if rngSite.randf() < 0.35 else STR_COTTAGE, vc2P, fltTurn, atan2(vc2P.x, vc2P.y), rngSite)


# ---------------------------------------------------------------- big stations

## Picks the buildings round a big station: the clock tower in its yard, and houses on
## whatever gentle ground there is either side of the line. Main thread, once the line is laid
## well past the station (get_length() reaches village_ready_at()).
func add_village(objRoute: RailRoute, objStation: RailStation) -> void:
	if _dicVillages.has(objStation.intIndex):
		return
	var resWorld := _resWorld.get_ref() as SnowMountainSettings
	var rngSite := RandomNumberGenerator.new()
	rngSite.seed = hash(Vector3i(resWorld.seed, objStation.intIndex, 6143))
	var fltMid := objStation.get_middle()
	var vc3Mid := objRoute.sample_point(fltMid)
	var dicSite := {"at": Vector2(vc3Mid.x, vc3Mid.z), "radius": 190.0, "near": 0.0, "items": []}
	var arrItems: Array = dicSite.items
	var fltSiding := RailBranch.FLT_SPACING if objStation.is_siding() else 0.0
	arrItems.append(_beside(objRoute, STR_CLOCK_TOWER, fltMid + FLT_TOWER_ALONG, FLT_TOWER_OUT + fltSiding, objStation.intSide, rngSite))
	arrItems[0].scale = 1.0
	var intWant := rngSite.randi_range(8, 13)
	var bolChapel := rngSite.randf() < 0.5
	for intTry: int in 160:
		if arrItems.size() > intWant:
			break
		var strId := STR_HOUSE if rngSite.randf() < 0.45 else STR_COTTAGE
		if bolChapel and arrItems.size() == 3:
			strId = STR_CHAPEL
		var intOnSide := objStation.intSide if rngSite.randf() < 0.65 else -objStation.intSide
		# Close in first, then further out.
		var fltOut := rngSite.randf_range(32.0, 60.0 + float(intTry) * 0.7)
		var dicItem := _beside(objRoute, strId, fltMid + rngSite.randf_range(-1.0, 1.0) * (110.0 + float(intTry) * 0.5), fltOut, intOnSide, rngSite)
		dicItem.turn += rngSite.randf_range(-0.25, 0.25)
		var fltHalf := 11.0 if strId == STR_CHAPEL else 6.5
		if _village_spot_ok(resWorld, objRoute, dicItem.at, fltHalf, arrItems):
			arrItems.append(dicItem)
	_dicVillages[objStation.intIndex] = dicSite
	_mtxLock.lock()
	for dicItem: Dictionary in arrItems:
		_add_circle(dicItem.at, 17.0 if dicItem.id == STR_CHAPEL else 13.0)
	_mtxLock.unlock()
	print("[BuildingSites] %s is a big station: clock tower and %d buildings" % [objStation.strName, arrItems.size() - 1])


## Forgets a village not to be there after all (the train took the other side of a fork): its
## station is somewhere else now. Trees stay off where it was.
func drop_village(intStation: int) -> void:
	_dicVillages.erase(intStation)


## How far the line must be laid before add_village() (the ground beside the station is
## shaped by the line up to RailRoute.FLT_REACH past it).
static func village_ready_at(objStation: RailStation) -> float:
	return objStation.fltEnd + 400.0


## A building fltOut metres from the main line beside distance fltS, its front to the line.
static func _beside(objRoute: RailRoute, strId: String, fltS: float, fltOut: float, intOnSide: int, rngSite: RandomNumberGenerator) -> Dictionary:
	var vc3P := objRoute.sample_point(maxf(fltS, 0.0))
	var vc3F := objRoute.sample_forward(maxf(fltS, 0.0))
	var vc2Out := Vector2(-vc3F.z, vc3F.x).normalized() * float(intOnSide)
	return {"id": strId, "at": Vector2(vc3P.x, vc3P.z) + vc2Out * fltOut, "turn": atan2(vc2Out.x, vc2Out.y),
		"scale": rngSite.randf_range(0.92, 1.1), "pick": rngSite.randi() & 0xFFFF}


func _village_spot_ok(resWorld: SnowMountainSettings, objRoute: RailRoute, vc2At: Vector2, fltHalf: float, arrItems: Array) -> bool:
	for dicOther: Dictionary in arrItems:
		if vc2At.distance_to(dicOther.at) < fltHalf + (15.0 if dicOther.id == STR_CHAPEL else 10.5):
			return false
	if (resWorld.objGround.track_distance(vc2At.x, vc2At.y) if resWorld.objGround != null else objRoute.track_query(vc2At.x, vc2At.y).x) < fltHalf + FLT_TRACK_ROOM:
		return false
	if resWorld.pond_amount(vc2At.x, vc2At.y, resWorld.valley_side(vc2At.x, vc2At.y)) > 0.0:
		return false
	var fltLow := INF
	var fltHigh := -INF
	for intK: int in 6:
		var vc2P := vc2At + Vector2.from_angle(TAU * float(intK) / 6.0) * fltHalf
		var fltH := resWorld.height(vc2P.x, vc2P.y)
		fltLow = minf(fltLow, fltH)
		fltHigh = maxf(fltHigh, fltH)
	return fltHigh - fltLow < 3.2
