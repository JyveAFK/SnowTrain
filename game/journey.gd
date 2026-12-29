class_name Journey
extends Node
## Calling at stations: notices when the train has stopped with all its cars beside a
## platform, lets the passengers and parcels for that station off, and the ones waiting
## there on (one at a time, a moment each), then saves the journey (SaveGame) and says
## where the next stop is. Cozy and forgiving: no timetable, no fail states. Stop anywhere
## along the platform; if you move off before everyone is done, the rest simply wait for next
## time. Passengers going to a station you skip stay aboard until you get there.
##
## Who waits where is made up from the seed, the station and how many times you have called
## there, so the same journey gives the same passengers. New ones gather at a station while
## you are away from it. Each passenger is a little job: a name, a coat, why they're going
## and where to (mostly one or two stations on, now and then one back), and whether someone
## will be there to meet them; each parcel has a kind and someone it's for (Folk). The route
## map lists them, the arrival scene (ArrivalScene) shows them getting off and on.
##
## While an ArrivalScene is playing (nodArrival), it takes the steps itself as people reach
## the doors (take_step()) and ends the call; without one, a step is taken every
## FLT_STEP_TIME seconds.
##
## In a career (dicCareer, see Career) the train's room is what the journey's train has, deliveries
## and first calls earn points, and on the early journeys loads go only as far as one station past
## the furthest called at, often back again. With no seats only parcels wait, a few more of them.
##
## With arrival scenes on, the regulars' stories (Regulars) go on here too: now and then a parcel or a
## passenger of theirs is taken aboard besides the ones waiting.
##
## Drop it in: a Node in the main scene with this script; point it at the Train and the
## Railway. The main scene (game/main.gd) hands it a saved journey to carry on from
## (`dicStart`) before the ride starts; with none it starts a new journey at the first
## station (and saves that straight away).

## Sent whenever what the journey panel shows may have changed.
signal changed
## Sent when the train has run right past a station without calling there.
signal station_missed(objStation: RailStation)
## Sent when a call starts (after the steps are worked out), for the arrival scene.
signal call_started(objStation: RailStation)
## Sent when a call is over and the journey saved, for the driver's coffee (CafeBreak).
signal call_ended(objStation: RailStation)
## Sent as each step is taken: what ("off", "unload", "on", "load") and the passenger or parcel.
signal step_taken(strWhat: String, dicItem: Dictionary)

enum Phase { TRAVELLING, CALLING, READY }

const INT_LOOKS := 5471 # Sets the looks' random numbers apart from who waits and where they go.
const INT_SEATS := 72 # Three carriages of 24.
const INT_PARCEL_ROOM := 12
## Fewest and most parcels waiting for a train that carries only parcels.
const INT_PARCELS_ONLY := Vector2i(2, 4)
## Fewest and most parcels waiting at a valley spur's station.
const INT_SPUR_PARCELS := Vector2i(3, 6)
## Seconds per passenger or parcel getting on or off.
const FLT_STEP_TIME := 0.5
const FLT_STILL := 0.05 # m/s: slower than this counts as stopped.
## A station counts as missed once the whole train is this far (m) past its platform
## without having called there (so overrunning and backing up to it isn't a miss).
const FLT_MISS_GAP := 150.0
const ARR_PARCEL_KINDS: Array[String] = ["parcel", "sack of mail", "milk churn", "bundle of firewood",
		"crate of apples", "box of books", "basket of eggs"]

@export var nodTrain: Train
@export var nodRailway: Railway
## Optional: plays the arrival scene when the train calls (it takes the steps then).
@export var nodArrival: ArrivalScene
## Share of passengers going back a station rather than on.
@export_range(0.0, 0.5) var fltBackShare: float = 0.12

@export_group("Passengers")
## Height of the shortest person, as a share of the model's own height (1 = as you made it).
@export_range(0.5, 1.5, 0.01) var fltShortest: float = 0.9
## Height of the tallest. Set both to 1 and everyone is as tall as their model.
@export_range(0.5, 1.5, 0.01) var fltTallest: float = 1.1


## A saved journey to carry on from (SaveGame.read()); empty: a new journey.
var dicStart := {}
## The career this journey is part of (Career.snapshot(), or the save's); empty: a free ride.
var dicCareer := {}
var intSeats := INT_SEATS
var intParcelRoom := INT_PARCEL_ROOM
## Earned on this journey (in a career).
var fltPoints := 0.0

## Aboard: passengers {"from", "to" (station indexes), "name", "coat" (0..6), "why", "met"
## (someone waits for them), "model", "pick", "tall" (PassengerLook)}, parcels {"from", "to", "kind", "for" (who it's for)}.
var arrPassengers: Array[Dictionary] = []
var arrParcels: Array[Dictionary] = []
var intDeliveredPassengers := 0
var intDeliveredParcels := 0
## Metres driven on this journey (either way), for the score card.
var fltDistanceDriven := 0.0
## Times the train ran past a station without calling (for the score card).
var intMissedStations := 0
## The station missed last (null if none yet), for the panel.
var objLastMissed: RailStation
## Station index -> times called at.
var dicVisits := {}
var intLastStation := 0
var enmPhase := Phase.TRAVELLING
## The people whose stories go on from stop to stop.
var objRegulars := Regulars.new()
## The station being called at (or just called at), else null.
var objHere: RailStation

var _bolStarted := false
var _bolFree := false # The free ride's save, not the career's (as it was when the ride began).
var _nodTail: StowawayTail
var _intSeed := 0
var _dicWaiting := {} # Station index -> {"passengers": Array[Dictionary], "parcels": Array[Dictionary]}
var _arrSteps: Array[Dictionary] = [] # What's still to happen at this stop: {"what": "off"/"unload"/"on"/"load", "item": Dictionary}
var _fltTimer := 0.0
var _dicPassing := {} # Station index -> true while the train is passing it without having called.


func _ready() -> void:
	_bolFree = GameSettings.bolFreeRide
	objRegulars.bolFree = _bolFree
	PassengerLook.fltShortest = fltShortest
	PassengerLook.fltTallest = fltTallest
	PassengerLook.load_models()
	if nodTrain != null:
		changed.connect(func() -> void: nodTrain.show_people(arrPassengers.size()))
	if nodRailway != null:
		nodRailway.station_shown.connect(_on_station_shown)
		nodRailway.sides_changed.connect(_on_sides_changed)


func _physics_process(fltDelta: float) -> void:
	if nodTrain == null or nodRailway == null or not nodRailway.bolReady or not nodTrain.visible:
		return
	if not _bolStarted:
		_start()
	var objHolding := nodTrain.station_holding()
	var bolStill := nodTrain.get_speed() < FLT_STILL
	_watch_passing()
	fltDistanceDriven += nodTrain.get_speed() * fltDelta
	match enmPhase:
		Phase.TRAVELLING:
			if bolStill and objHolding != null:
				_begin_call(objHolding)
		Phase.CALLING:
			if objHolding != objHere:
				_end_call() # Moved off the platform before everyone was done.
			elif bolStill and not is_scene_playing():
				_fltTimer -= fltDelta
				if _fltTimer <= 0.0:
					_fltTimer = FLT_STEP_TIME
					_take_step()
		Phase.READY:
			if objHolding != objHere:
				# Left the station: new passengers will gather there while we're away.
				if objHere != null:
					_dicWaiting.erase(objHere.intIndex)
					_show_waiting(objHere.intIndex)
				objHere = null
				enmPhase = Phase.TRAVELLING
				changed.emit()


## Carries on from dicStart, or starts a new journey (saved at once, so Continue and R find it).
func _start() -> void:
	_bolStarted = true
	_intSeed = nodRailway.objRoute.intSeed
	if dicStart.is_empty():
		intLastStation = 0
		objRegulars.restore_last()
		_dicPassing[0] = false # Starting there counts as calling.
		_save()
		print("[Journey] a new journey from %s" % RailStation.make_name(_intSeed, 0))
	else:
		intLastStation = nodRailway.get_start_station(int(dicStart.get("station", 0)))
		objRegulars.restore(dicStart.get("regulars", {}))
		arrPassengers = _dictionaries(dicStart.get("passengers", []))
		arrParcels = _dictionaries(dicStart.get("parcels", []))
		intDeliveredPassengers = int(dicStart.get("delivered_passengers", 0))
		intDeliveredParcels = int(dicStart.get("delivered_parcels", 0))
		fltDistanceDriven = float(dicStart.get("distance", 0.0))
		fltPoints = float(dicStart.get("points", 0.0))
		# Saves from before passengers had names: give them theirs.
		for intI: int in arrPassengers.size():
			Folk.fill_passenger(arrPassengers[intI], _intSeed, intI)
		# And from before 27 Dec 2026, when they all looked the same: a look each.
		PassengerLook.give_looks(arrPassengers, hash(Vector3i(_intSeed, intLastStation, INT_LOOKS)))
		for intI: int in arrParcels.size():
			Folk.fill_parcel(arrParcels[intI], _intSeed, intI)
		_mend_destinations()
		var dicSavedVisits: Dictionary = dicStart.get("visits", {})
		for varKey: Variant in dicSavedVisits:
			dicVisits[int(varKey)] = int(dicSavedVisits[varKey])
		# Standing at the last station, all done there.
		intMissedStations = int(dicStart.get("missed", 0))
		objHere = nodRailway.objRoute.get_station(intLastStation)
		if objHere != null:
			_dicPassing[objHere.intIndex] = false
			enmPhase = Phase.READY
			_dicWaiting[intLastStation] = {"passengers": [] as Array[Dictionary], "parcels": [] as Array[Dictionary]}
		print("[Journey] carrying on from %s with %d passengers and %d parcels aboard" % [
			RailStation.make_name(_intSeed, intLastStation), arrPassengers.size(), arrParcels.size()])
		if not nodRailway.bolLineReplayed:
			_save() # With the line just planned, so the next Continue needn't plan it again.
	for intKey: int in _dicWaiting.keys():
		_show_waiting(intKey)
	show_stowaway(objRegulars.is_stowaway_aboard())
	changed.emit()


## The missing puppy's tail out of the engine's cab, on the side of the last platform.
func show_stowaway(bolAboard: bool) -> void:
	if not bolAboard and _nodTail == null:
		return
	if _nodTail == null:
		_nodTail = StowawayTail.new()
		_nodTail.name = "StowawayTail"
	var vc3Side := Vector3.RIGHT
	var nodStation := nodRailway.get_station_node(objHere.intIndex) if objHere != null else null
	if nodStation != null:
		vc3Side = nodStation.global_basis * nodStation.platform_out(objHere.get_middle())
	_nodTail.show_for(bolAboard, nodTrain.arrCars[0], vc3Side)


func _begin_call(objStation: RailStation) -> void:
	objHere = objStation
	_dicPassing[objStation.intIndex] = false # Called: not a miss.
	enmPhase = Phase.CALLING
	_fltTimer = FLT_STEP_TIME * 2.0
	_arrSteps.clear()
	var intHere := objStation.intIndex
	for dicPassenger: Dictionary in arrPassengers:
		if int(dicPassenger.to) == intHere:
			_arrSteps.append({"what": "off", "item": dicPassenger})
	for dicParcel: Dictionary in arrParcels:
		if int(dicParcel.to) == intHere:
			_arrSteps.append({"what": "unload", "item": dicParcel})
	var dicWaiting := waiting_at(intHere)
	var intSeatsFree := intSeats - arrPassengers.size() + _count(_arrSteps, "off")
	for dicPassenger: Dictionary in dicWaiting.passengers:
		if intSeatsFree <= 0:
			break
		_arrSteps.append({"what": "on", "item": dicPassenger})
		intSeatsFree -= 1
	var intRoomFree := intParcelRoom - arrParcels.size() + _count(_arrSteps, "unload")
	for dicParcel: Dictionary in dicWaiting.parcels:
		if intRoomFree <= 0:
			break
		_arrSteps.append({"what": "load", "item": dicParcel})
		intRoomFree -= 1
	_add_regulars(objStation, dicWaiting, intSeatsFree, intRoomFree)
	show_stowaway(objRegulars.is_stowaway_aboard()) # (To this platform's side.)
	print("[Journey] calling at %s: %d off, %d on, %d parcels off, %d on" % [objStation.strName,
		_count(_arrSteps, "off"), _count(_arrSteps, "on"), _count(_arrSteps, "unload"), _count(_arrSteps, "load")])
	changed.emit()
	call_started.emit(objStation)


## The regulars' chapter at this stop: what goes aboard for it joins the ones waiting here.
func _add_regulars(objStation: RailStation, dicWaiting: Dictionary, intSeatsFree: int, intRoomFree: int) -> void:
	if nodArrival == null or not nodArrival.bolEnabled or not GameSettings.bolArrivalScene or objStation.is_cargo_only():
		objRegulars.dicHere = {}
		return
	var intHere := objStation.intIndex
	var rngPick := RandomNumberGenerator.new()
	rngPick.seed = hash(Vector4i(_intSeed, intHere, int(dicVisits.get(intHere, 0)), 8117))
	var dicChapter := objRegulars.begin_call(arrPassengers + arrParcels, intHere, intRoomFree > 0, intSeatsFree > 0, intSeats > 0, rngPick)
	var strWhat := str(dicChapter.get("what", ""))
	if strWhat != "load" and strWhat != "on":
		return
	var objRoute := nodRailway.objRoute
	var intStations := objRoute.get_station_count() if objRoute.is_finished() else objRoute.intEndStation + 1
	var dicLoad := Regulars.make_load(dicChapter)
	dicLoad["from"] = intHere
	dicLoad["to"] = _keep_near(intHere, pick_destination(rngPick, intHere, 0.0, intStations, objRoute.bolLoop))
	(dicWaiting["passengers" if strWhat == "on" else "parcels"] as Array).append(dicLoad)
	_arrSteps.append({"what": strWhat, "item": dicLoad})


## True while the arrival scene is playing this call (it takes the steps then).
func is_scene_playing() -> bool:
	return nodArrival != null and nodArrival.is_playing()


## The steps still to take at this stop: {"what": "off" / "unload" / "on" / "load", "item"}.
func get_steps() -> Array[Dictionary]:
	return _arrSteps.duplicate()


## Takes one step now: the given one (from get_steps()) or the next. For the arrival scene.
func take_step(dicStep: Dictionary = {}) -> void:
	if enmPhase != Phase.CALLING:
		return
	if not dicStep.is_empty():
		var intAt := _arrSteps.find(dicStep)
		if intAt < 0:
			return
		_arrSteps.remove_at(intAt)
		_arrSteps.push_front(dicStep)
	_take_step()


## Takes every step left and ends the call (the arrival scene, when it's done or skipped).
func finish_call() -> void:
	while enmPhase == Phase.CALLING and not _arrSteps.is_empty():
		_take_step()
	if enmPhase == Phase.CALLING:
		_end_call()


func _take_step() -> void:
	if _arrSteps.is_empty():
		_end_call()
		return
	var dicStep: Dictionary = _arrSteps.pop_front()
	var dicItem: Dictionary = dicStep.item
	var dicWaiting := waiting_at(objHere.intIndex)
	match str(dicStep.what):
		"off":
			arrPassengers.erase(dicItem)
			intDeliveredPassengers += 1
			_earn(dicItem, "")
		"unload":
			arrParcels.erase(dicItem)
			intDeliveredParcels += 1
			_earn(dicItem, str(dicItem.get("kind", "parcel")))
		"on":
			(dicWaiting.passengers as Array).erase(dicItem)
			arrPassengers.append(dicItem)
		"load":
			(dicWaiting.parcels as Array).erase(dicItem)
			arrParcels.append(dicItem)
	objRegulars.step_taken(str(dicStep.what), dicItem)
	_show_waiting(objHere.intIndex)
	step_taken.emit(str(dicStep.what), dicItem)
	changed.emit()


## Done calling at objHere (or moved off early): counts the call and saves the journey.
func _end_call() -> void:
	_arrSteps.clear()
	var objCalled := objHere
	if objHere != null:
		if not dicCareer.is_empty() and get_calls() > 0 and not dicVisits.has(objHere.intIndex):
			fltPoints += Career.FLT_NEW_STATION_POINTS
		dicVisits[objHere.intIndex] = int(dicVisits.get(objHere.intIndex, 0)) + 1
		intLastStation = objHere.intIndex
		_save()
		print("[Journey] all aboard at %s (journey saved)" % objHere.strName)
	enmPhase = Phase.READY
	show_stowaway(objRegulars.is_stowaway_aboard())
	changed.emit()
	if objCalled != null:
		call_ended.emit(objCalled)


## Times the train has called at a station on this journey.
func get_calls() -> int:
	var intCalls := 0
	for intStation: int in dicVisits:
		intCalls += int(dicVisits[intStation])
	return intCalls


## Metres still to drive before the journey can be completed (0 on a free ride, which never is).
func get_distance_left() -> float:
	return maxf(Career.reset_distance(dicCareer) - fltDistanceDriven, 0.0) if not dicCareer.is_empty() else 0.0


## True once the journey can be completed, at any station (ArrivalScene, StationPanel).
func can_complete() -> bool:
	return not dicCareer.is_empty() and get_distance_left() <= 0.0


## For the cards at a station: how far there is to go until then.
func describe_distance_left() -> String:
	return "Only %.1f km until end of journey" % maxf(get_distance_left() / 1000.0, 0.1)


## Points for something delivered here (strKind empty: a passenger), in a career.
func _earn(dicItem: Dictionary, strKind: String) -> void:
	if dicCareer.is_empty():
		return
	var objRoute := nodRailway.objRoute
	var objFrom := objRoute.get_station(int(dicItem.get("from", 0)))
	var fltAway := 3000.0 # (A spur's station that is gone again.)
	if objFrom != null:
		fltAway = absf(objHere.get_middle() - objFrom.get_middle())
		if objRoute.bolLoop:
			fltAway = minf(fltAway, objRoute.get_length() - fltAway)
	fltPoints += Career.delivery_points(dicCareer, strKind, fltAway / 1000.0)


func _save() -> void:
	SaveGame.write({
		"seed": _intSeed,
		"mountains": GameSettings.intMountainType,
		"season": GameSettings.enmSeason,
		"station": intLastStation,
		"direction": nodTrain.get_direction(),
		"passengers": arrPassengers.duplicate(true),
		"parcels": arrParcels.duplicate(true),
		"delivered_passengers": intDeliveredPassengers,
		"delivered_parcels": intDeliveredParcels,
		"distance": fltDistanceDriven,
		"points": fltPoints,
		"career": dicCareer.duplicate(true),
		"visits": dicVisits.duplicate(),
		"missed": intMissedStations,
		"shape": nodRailway.enmShape,
		"line": nodRailway.get_line(),
		"regulars": objRegulars.get_save(),
	}, _bolFree)
	objRegulars.keep()


## Notes stations the train runs alongside, and counts one as missed once the whole train
## is FLT_MISS_GAP past its platform without having called there.
func _watch_passing() -> void:
	var arrSpan := nodTrain.get_track_span()
	if arrSpan.is_empty():
		return
	var intTrack: int = arrSpan[0]
	var fltLow: float = arrSpan[1]
	var fltHigh: float = arrSpan[2]
	var objRoute := nodRailway.objRoute
	for intI: int in objRoute.get_station_count():
		var objStation := objRoute.get_station(intI)
		if objStation.intBranch != intTrack:
			continue
		var bolBeside := objStation.fltEnd >= fltLow and objStation.fltStart <= fltHigh
		if bolBeside and not _dicPassing.has(intI):
			_dicPassing[intI] = true
		elif not bolBeside and _dicPassing.has(intI) and (fltLow > objStation.fltEnd + FLT_MISS_GAP or fltHigh < objStation.fltStart - FLT_MISS_GAP):
			if bool(_dicPassing[intI]):
				intMissedStations += 1
				objLastMissed = objStation
				print("[Journey] ran past %s without calling (%d missed)" % [objStation.strName, intMissedStations])
				station_missed.emit(objStation)
				changed.emit()
			_dicPassing.erase(intI)


# ------------------------------------------------------------------ who is waiting

## The passengers and parcels waiting at a station now: {"passengers": [...], "parcels": [...]}.
func waiting_at(intIndex: int) -> Dictionary:
	if not _dicWaiting.has(intIndex):
		var rngWho := RandomNumberGenerator.new()
		rngWho.seed = hash(Vector3i(_intSeed, intIndex, int(dicVisits.get(intIndex, 0))))
		var arrWho: Array[Dictionary] = []
		var objRoute := nodRailway.objRoute
		var objStation := objRoute.get_station(intIndex)
		if objStation != null and objStation.is_cargo_only():
			# A spur's station: parcels for the stations round the fork, never passengers.
			var arrCargo: Array[Dictionary] = []
			for intI: int in rngWho.randi_range(INT_SPUR_PARCELS.x, INT_SPUR_PARCELS.y):
				arrCargo.append(_parcel(rngWho, intIndex, objStation.arrCargoTo[rngWho.randi() % objStation.arrCargoTo.size()]))
			_dicWaiting[intIndex] = {"passengers": arrWho, "parcels": arrCargo}
			return _dicWaiting[intIndex]
		# A short line only has so many stations (known before it is laid to its end).
		var intStations := objRoute.get_station_count() if objRoute.is_finished() else objRoute.intEndStation + 1
		var intWho := rngWho.randi_range(2, 7)
		var intWhat := -1 # Not picked yet.
		var bolCreeping := Career.is_creeping(dicCareer)
		var fltBack := Career.FLT_CREEP_BACK_SHARE if bolCreeping else fltBackShare
		if not dicCareer.is_empty():
			var intBusier := Career.level(dicCareer, "villages")
			intWho = intWho + rngWho.randi_range(0, intBusier) if intSeats > 0 else 0
			if intSeats <= 0:
				intWhat = rngWho.randi_range(INT_PARCELS_ONLY.x, INT_PARCELS_ONLY.y)
			else:
				intWhat = rngWho.randi_range(0, 3 if Career.stage(Career.journey_of(dicCareer)).van else 2)
			intWhat += rngWho.randi_range(0, ceili(intBusier / 2.0))
		for intI: int in intWho:
			arrWho.append({"from": intIndex, "to": _keep_near(intIndex, pick_destination(rngWho, intIndex, fltBack, intStations, objRoute.bolLoop)), "name": Folk.first_name(rngWho),
				"coat": rngWho.randi() % Folk.INT_COATS, "why": Folk.reason(rngWho), "met": rngWho.randf() < 0.6})
		PassengerLook.give_looks(arrWho, hash(Vector4i(_intSeed, intIndex, int(dicVisits.get(intIndex, 0)), INT_LOOKS)))
		var arrWhat: Array[Dictionary] = []
		if intWhat < 0:
			intWhat = rngWho.randi_range(0, 2)
		for intI: int in intWhat:
			arrWhat.append(_parcel(rngWho, intIndex, _keep_near(intIndex, pick_destination(rngWho, intIndex, fltBack if bolCreeping else 0.0, intStations, objRoute.bolLoop))))
		_dicWaiting[intIndex] = {"passengers": arrWho, "parcels": arrWhat}
	return _dicWaiting[intIndex]


## In a career: a destination from station intFrom kept, on the early journeys, to at most one
## station past the furthest called at; and never back to a station in a siding, which can only
## be reached going forwards.
func _keep_near(intFrom: int, intTo: int) -> int:
	if dicCareer.is_empty():
		return intTo
	var objRoute := nodRailway.objRoute
	var intOut := intTo
	if Career.is_creeping(dicCareer) and not objRoute.bolLoop:
		var intFurthest := intFrom
		for intKey: int in dicVisits:
			if intKey < RailBranch.INT_SPUR_BASE:
				intFurthest = maxi(intFurthest, intKey)
		intOut = mini(intOut, intFurthest + 1)
	if intOut < intFrom and _is_dead_end(intOut):
		intOut = intFrom + 1
		if objRoute.intEndStation >= 0 and intOut > objRoute.intEndStation:
			intOut = _open_station_before(intFrom) # The end of the line: there is no next one.
	return intOut


## True for a station in a siding that only rejoins the line at one end.
func _is_dead_end(intIndex: int) -> bool:
	var objRoute := nodRailway.objRoute
	var objStation := objRoute.get_station(intIndex)
	return objStation != null and objStation.is_siding() and not objRoute.get_branch(objStation.intBranch).is_station_loop()


## The nearest station before intFrom that isn't in a dead-end siding (the first one never is).
func _open_station_before(intFrom: int) -> int:
	var intOut := intFrom - 1
	while intOut > 0 and _is_dead_end(intOut):
		intOut -= 1
	return maxi(intOut, 0)


## Journeys saved before 26 Dec 2026 can have loads for a station past the end of a short line:
## gives them one they can get off at.
func _mend_destinations() -> void:
	var intEnd := nodRailway.objRoute.intEndStation
	if intEnd < 0:
		return
	for dicLoad: Dictionary in arrPassengers + arrParcels:
		if int(dicLoad.get("to", 0)) > intEnd:
			dicLoad["to"] = _open_station_before(int(dicLoad.get("from", intEnd)))


## Where someone (or something) from station intFrom is going: one station on (60%) or two
## (40%), or now and then (fltBack of the time) one back, if there is one.
## On a line of intStations stations (0: endless) they stay on it: round and round on a closed
## one, else either way as long as there are stations that way.
static func pick_destination(rngWho: RandomNumberGenerator, intFrom: int, fltBack: float, intStations: int = 0, bolClosed: bool = false) -> int:
	var fltPick := rngWho.randf()
	if intStations > 1 and not bolClosed:
		var intHops := 1 if rngWho.randf() < 0.6 else 2
		var bolOn := fltPick < 0.5 if intFrom > 0 and intFrom < intStations - 1 else intFrom <= 0
		return mini(intFrom + intHops, intStations - 1) if bolOn else maxi(intFrom - intHops, 0)
	if fltPick < fltBack and (intFrom > 0 or intStations > 1):
		return posmod(intFrom - 1, intStations) if intStations > 1 else intFrom - 1
	var intTo := intFrom + (1 if rngWho.randf() < 0.6 else 2)
	return intTo % intStations if intStations > 1 else intTo


static func _parcel(rngWho: RandomNumberGenerator, intFrom: int, intTo: int) -> Dictionary:
	return {"from": intFrom, "to": intTo, "kind": SeasonProps.parcel_kind(rngWho.randi(), ARR_PARCEL_KINDS), "for": Folk.addressee(rngWho)}


## The train took the other side of a fork: the first stations past
## its points swapped numbers, so other people wait there now.
func _on_sides_changed(objFork: RailFork) -> void:
	for intKey: int in [objFork.get_number(), objFork.intStation]:
		_dicPassing.erase(intKey)
		if objHere != null and objHere.intIndex == intKey:
			continue
		_dicWaiting.erase(intKey)
		if _bolStarted:
			_show_waiting(intKey)


func _on_station_shown(nodStation: Station) -> void:
	if _bolStarted:
		_show_waiting(nodStation.objStation.intIndex)


func _show_waiting(intIndex: int) -> void:
	var nodStation := nodRailway.get_station_node(intIndex)
	if nodStation == null:
		return
	var dicWaiting := waiting_at(intIndex)
	nodStation.show_waiting(_dictionaries(dicWaiting.passengers), _dictionaries(dicWaiting.parcels))


# ------------------------------------------------------------------ for the panel

## Name of station intIndex (planned or not).
func station_name(intIndex: int) -> String:
	return RailStation.make_name(_intSeed, intIndex)


## Passengers aboard going to station intIndex.
func passengers_for(intIndex: int) -> int:
	var intCount := 0
	for dicPassenger: Dictionary in arrPassengers:
		if int(dicPassenger.to) == intIndex:
			intCount += 1
	return intCount


func parcels_for(intIndex: int) -> int:
	var intCount := 0
	for dicParcel: Dictionary in arrParcels:
		if int(dicParcel.to) == intIndex:
			intCount += 1
	return intCount


## What's left to happen at this stop: [off, unload, on, load].
func steps_left() -> Array[int]:
	return [_count(_arrSteps, "off"), _count(_arrSteps, "unload"), _count(_arrSteps, "on"), _count(_arrSteps, "load")]


static func _count(arrSteps: Array[Dictionary], strWhat: String) -> int:
	var intCount := 0
	for dicStep: Dictionary in arrSteps:
		if dicStep.what == strWhat:
			intCount += 1
	return intCount


static func _dictionaries(varList: Variant) -> Array[Dictionary]:
	var arrOut: Array[Dictionary] = []
	if varList is Array:
		for varItem: Variant in varList:
			if varItem is Dictionary:
				arrOut.append((varItem as Dictionary).duplicate())
	return arrOut
