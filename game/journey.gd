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
## you are away from it.
##
## Drop it in: a Node in the main scene with this script; point it at the Train and the
## Railway. The main scene (game/main.gd) hands it a saved journey to carry on from
## (`dicStart`) before the ride starts; with none it starts a new journey at the first
## station (and saves that straight away).

## Sent whenever what the journey panel shows may have changed.
signal changed

enum Phase { TRAVELLING, CALLING, READY }

const INT_SEATS := 72 # Three carriages of 24.
const INT_PARCEL_ROOM := 12
## Seconds per passenger or parcel getting on or off.
const FLT_STEP_TIME := 0.5
const FLT_STILL := 0.05 # m/s: slower than this counts as stopped.
const ARR_PARCEL_KINDS: Array[String] = ["parcel", "sack of mail", "milk churn", "bundle of firewood",
		"crate of apples", "box of books", "basket of eggs"]

@export var nodTrain: Train
@export var nodRailway: Railway

## A saved journey to carry on from (SaveGame.read()); empty: a new journey.
var dicStart := {}

## Aboard: passengers {"from": station index, "to": station index}, parcels {"to", "kind"}.
var arrPassengers: Array[Dictionary] = []
var arrParcels: Array[Dictionary] = []
var intDeliveredPassengers := 0
var intDeliveredParcels := 0
## Station index -> times called at.
var dicVisits := {}
var intLastStation := 0
var enmPhase := Phase.TRAVELLING
## The station being called at (or just called at), else null.
var objHere: RailStation

var _bolStarted := false
var _intSeed := 0
var _dicWaiting := {} # Station index -> {"passengers": Array[Dictionary], "parcels": Array[Dictionary]}
var _arrSteps: Array[Dictionary] = [] # What's still to happen at this stop: {"what": "off"/"unload"/"on"/"load", "item": Dictionary}
var _fltTimer := 0.0


func _ready() -> void:
	if nodRailway != null:
		nodRailway.station_shown.connect(_on_station_shown)


func _physics_process(fltDelta: float) -> void:
	if nodTrain == null or nodRailway == null or not nodRailway.bolReady or not nodTrain.visible:
		return
	if not _bolStarted:
		_start()
	var objRoute := nodRailway.objRoute
	var objHolding := objRoute.station_holding(nodTrain.get_back_distance(), nodTrain.get_distance())
	var bolStill := nodTrain.get_speed() < FLT_STILL
	match enmPhase:
		Phase.TRAVELLING:
			if bolStill and objHolding != null:
				_begin_call(objHolding)
		Phase.CALLING:
			if objHolding != objHere:
				_end_call() # Moved off the platform before everyone was done.
			elif bolStill:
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
		_save()
		print("[Journey] a new journey from %s" % RailStation.make_name(_intSeed, 0))
	else:
		intLastStation = int(dicStart.get("station", 0))
		arrPassengers = _dictionaries(dicStart.get("passengers", []))
		arrParcels = _dictionaries(dicStart.get("parcels", []))
		intDeliveredPassengers = int(dicStart.get("delivered_passengers", 0))
		intDeliveredParcels = int(dicStart.get("delivered_parcels", 0))
		var dicSavedVisits: Dictionary = dicStart.get("visits", {})
		for varKey: Variant in dicSavedVisits:
			dicVisits[int(varKey)] = int(dicSavedVisits[varKey])
		# Standing at the last station, all done there.
		objHere = nodRailway.objRoute.get_station(intLastStation)
		if objHere != null:
			enmPhase = Phase.READY
			_dicWaiting[intLastStation] = {"passengers": [] as Array[Dictionary], "parcels": [] as Array[Dictionary]}
		print("[Journey] carrying on from %s with %d passengers and %d parcels aboard" % [
			RailStation.make_name(_intSeed, intLastStation), arrPassengers.size(), arrParcels.size()])
	for intKey: int in _dicWaiting.keys():
		_show_waiting(intKey)
	changed.emit()


func _begin_call(objStation: RailStation) -> void:
	objHere = objStation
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
	var intSeatsFree := INT_SEATS - arrPassengers.size() + _count(_arrSteps, "off")
	for dicPassenger: Dictionary in dicWaiting.passengers:
		if intSeatsFree <= 0:
			break
		_arrSteps.append({"what": "on", "item": dicPassenger})
		intSeatsFree -= 1
	var intRoomFree := INT_PARCEL_ROOM - arrParcels.size() + _count(_arrSteps, "unload")
	for dicParcel: Dictionary in dicWaiting.parcels:
		if intRoomFree <= 0:
			break
		_arrSteps.append({"what": "load", "item": dicParcel})
		intRoomFree -= 1
	print("[Journey] calling at %s: %d off, %d on, %d parcels off, %d on" % [objStation.strName,
		_count(_arrSteps, "off"), _count(_arrSteps, "on"), _count(_arrSteps, "unload"), _count(_arrSteps, "load")])
	changed.emit()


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
		"unload":
			arrParcels.erase(dicItem)
			intDeliveredParcels += 1
		"on":
			(dicWaiting.passengers as Array).erase(dicItem)
			arrPassengers.append(dicItem)
		"load":
			(dicWaiting.parcels as Array).erase(dicItem)
			arrParcels.append(dicItem)
	_show_waiting(objHere.intIndex)
	changed.emit()


## Done calling at objHere (or moved off early): counts the call and saves the journey.
func _end_call() -> void:
	_arrSteps.clear()
	if objHere != null:
		dicVisits[objHere.intIndex] = int(dicVisits.get(objHere.intIndex, 0)) + 1
		intLastStation = objHere.intIndex
		_save()
		print("[Journey] all aboard at %s (journey saved)" % objHere.strName)
	enmPhase = Phase.READY
	changed.emit()


func _save() -> void:
	SaveGame.write({
		"seed": _intSeed,
		"mountains": GameSettings.intMountainType,
		"station": intLastStation,
		"direction": nodTrain.get_direction(),
		"passengers": arrPassengers.duplicate(true),
		"parcels": arrParcels.duplicate(true),
		"delivered_passengers": intDeliveredPassengers,
		"delivered_parcels": intDeliveredParcels,
		"visits": dicVisits.duplicate(),
	})


# ------------------------------------------------------------------ who is waiting

## The passengers and parcels waiting at a station now: {"passengers": [...], "parcels": [...]}.
func waiting_at(intIndex: int) -> Dictionary:
	if not _dicWaiting.has(intIndex):
		var rngWho := RandomNumberGenerator.new()
		rngWho.seed = hash(Vector3i(_intSeed, intIndex, int(dicVisits.get(intIndex, 0))))
		var arrWho: Array[Dictionary] = []
		for intI: int in rngWho.randi_range(2, 7):
			var fltPick := rngWho.randf()
			var intTo := intIndex + 1
			if fltPick < 0.12 and intIndex > 0:
				intTo = intIndex - 1 # Now and then someone going back a stop.
			elif fltPick > 0.85:
				intTo = intIndex + 3
			elif fltPick > 0.55:
				intTo = intIndex + 2
			arrWho.append({"from": intIndex, "to": intTo})
		var arrWhat: Array[Dictionary] = []
		for intI: int in rngWho.randi_range(0, 2):
			arrWhat.append({"to": intIndex + rngWho.randi_range(1, 3), "kind": ARR_PARCEL_KINDS[rngWho.randi() % ARR_PARCEL_KINDS.size()]})
		_dicWaiting[intIndex] = {"passengers": arrWho, "parcels": arrWhat}
	return _dicWaiting[intIndex]


func _on_station_shown(nodStation: Station) -> void:
	if _bolStarted:
		_show_waiting(nodStation.objStation.intIndex)


func _show_waiting(intIndex: int) -> void:
	var nodStation := nodRailway.get_station_node(intIndex)
	if nodStation == null:
		return
	var dicWaiting := waiting_at(intIndex)
	nodStation.show_waiting((dicWaiting.passengers as Array).size(), (dicWaiting.parcels as Array).size())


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
