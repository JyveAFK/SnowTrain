class_name Career
extends RefCounted
## The long game: a career of journeys, one after another. The first is on a little engine that
## only carries parcels; each new journey (a fresh seed) brings a bigger, faster train
## (ARR_STAGES): bigger engines, then the first carriage and passengers, more carriages, and
## at last a cargo van.
##
## On a journey, deliveries and first calls at new stations earn points. Once the train has
## driven reset_distance() the player may complete the journey (never must): the points turn into
## tickets, which buy upgrades (DIC_UPGRADES) for every journey after. The upgrades page tells
## the player only what kind of thing an upgrade does, never how much: most are tiny. Completing
## and spending are only offered at a station (ArrivalScene); bolChoosing keeps that the player was
## still at the upgrades when the game was closed, and the title screen goes back to them.
##
## A journey keeps the career it set off with (snapshot(), saved with it), so an upgrade counts
## from the next journey and Continue always finds the same train. A free ride has an empty
## snapshot: the whole train, no points and no upgrades, as before there were careers.
##
## Kept in user://career.cfg, apart from the journey (SaveGame), so a new journey or another
## seed never loses it.
##
## Drop it in: nothing to add. Static, no autoload; the main scene, the title screen and
## CareerPages call it. Change the trains, upgrades and prices in the tables below.

const INT_VERSION := 1

const STR_SMALL_ENGINE := "res://game/loco_small.tscn"
const STR_MEDIUM_ENGINE := "res://game/loco_medium.tscn"
const STR_ENGINE := "res://game/loco.tscn"

## The train on each journey (the last entry goes for every journey after): its name on the
## pages, the engine's scene, top speed (m/s), mass of the whole train (kg), pull (N) and power
## (W), carriages, whether it has a cargo van, and room for parcels.
const ARR_STAGES: Array[Dictionary] = [
	{"name": "A little engine, for parcels only", "engine": STR_SMALL_ENGINE,
		"speed": 11.0, "mass": 22000.0, "force": 15000.0, "power": 150000.0, "carriages": 0, "van": false, "parcels": 4},
	{"name": "A bigger, faster engine", "engine": STR_MEDIUM_ENGINE,
		"speed": 14.0, "mass": 35000.0, "force": 25000.0, "power": 290000.0, "carriages": 0, "van": false, "parcels": 6},
	{"name": "The big green engine", "engine": STR_ENGINE,
		"speed": 17.0, "mass": 60000.0, "force": 45000.0, "power": 550000.0, "carriages": 0, "van": false, "parcels": 8},
	{"name": "Your first carriage: passengers!", "engine": STR_ENGINE,
		"speed": 18.5, "mass": 90000.0, "force": 60000.0, "power": 680000.0, "carriages": 1, "van": false, "parcels": 8},
	{"name": "A second carriage", "engine": STR_ENGINE,
		"speed": 20.0, "mass": 120000.0, "force": 75000.0, "power": 800000.0, "carriages": 2, "van": false, "parcels": 10},
	{"name": "A third carriage", "engine": STR_ENGINE,
		"speed": 22.0, "mass": 150000.0, "force": 90000.0, "power": 900000.0, "carriages": 3, "van": false, "parcels": 12},
	{"name": "A cargo van at the back", "engine": STR_ENGINE,
		"speed": 22.0, "mass": 180000.0, "force": 108000.0, "power": 1080000.0, "carriages": 3, "van": true, "parcels": 24},
]
const INT_SEATS_PER_CARRIAGE := 24
## The journey whose train a free ride has (as it stands in the main scene).
const INT_FREE_STAGE := 6

## The upgrades, in the order shown: name, what kind of bonus it is (all the player is told),
## most levels, price of the first level and how much each further one adds (tickets), and what
## one needs first ({id: level}). What a level does is in the functions that read level().
const DIC_UPGRADES: Dictionary = {
	"speed": {"name": "Polished wheels", "text": "A faster train", "max": 10, "cost": 1, "step": 1},
	"power": {"name": "Hotter firebox", "text": "Stronger on the climbs", "max": 10, "cost": 1, "step": 1},
	"brakes": {"name": "Better brakes", "text": "Easier stops", "max": 10, "cost": 1, "step": 1},
	"parcels": {"name": "Parcel racks", "text": "Room for more parcels", "max": 6, "cost": 2, "step": 1},
	"seats": {"name": "Cozier carriages", "text": "Room for more passengers", "max": 6, "cost": 2, "step": 1},
	"villages": {"name": "Busier villages", "text": "More houses, people and parcels along the line", "max": 6, "cost": 2, "step": 2},
	"cafe": {"name": "Station cafés", "text": "Happier passengers, and a coffee for the driver now and then", "max": 5, "cost": 2, "step": 2},
	"auto_stop": {"name": "Station brakes", "text": "Help stopping at stations. First it finishes a stop you begin, then it does it all", "max": 2, "cost": 3, "step": 3},
	"mate": {"name": "Driver's mate", "text": "Drives the train for you: sit back and watch", "max": 1, "cost": 8, "step": 0, "needs": {"auto_stop": 2}},
}

## Metres driven before the first journey can be finished, how much further each later one
## takes, and the most it ever takes.
const FLT_RESET_FIRST := 15000.0
const FLT_RESET_STEP := 5000.0
const FLT_RESET_MOST := 50000.0
## Tickets are the square root of the points over this (rounded down, at least 1).
const FLT_POINTS_PER_TICKET := 6.0

## Points for a delivery: a little for each, and more for each kilometre between the stations.
const FLT_PARCEL_POINTS := 2.0
const FLT_PASSENGER_POINTS := 3.0
const FLT_POINTS_PER_KM := 1.0
## Points for calling at a station for the first time on a journey.
const FLT_NEW_STATION_POINTS := 5.0
## What a kind of parcel is worth next to a plain one (any not here: 1).
const DIC_CARGO_VALUE: Dictionary = {"sack of mail": 1.3, "milk churn": 1.1, "bundle of firewood": 0.9,
		"crate of apples": 1.1, "box of books": 1.2, "basket of eggs": 1.4,
		# The season's (SeasonProps.DIC_CARGO).
		"tin of mince pies": 1.2, "little fir tree": 1.3, "crate of oranges": 1.2,
		"tray of seedlings": 1.2, "bunch of daffodils": 1.2, "box of chicks": 1.4,
		"tray of strawberries": 1.3, "crate of honey": 1.3, "bundle of hay": 1.1,
		"basket of pumpkins": 1.2, "sack of chestnuts": 1.2, "keg of cider": 1.3}

## Journeys (from the first) on which parcels and passengers only go as far as one station
## past the furthest called at, and often back: the player shuttles, and creeps on.
const INT_CREEP_JOURNEYS := 4
const FLT_CREEP_BACK_SHARE := 0.45
## Stations called at between the driver's coffees (with a café).
const INT_CAFE_EVERY := 5

## Where the career is kept (the checks in tools/ point it at a file of their own).
static var strPath: String = "user://career.cfg"
## Off: every new journey is a free ride (the headless tools that want the whole train).
static var bolEnabled: bool = true

## The journey the player is on, or would start next: 1 for the first.
static var intJourney := 1
static var intTickets := 0
static var dicLevels := {}
## A journey was completed and the next one hasn't set off yet: the upgrades page is open.
static var bolChoosing := false
## Over every finished journey.
static var intPassengers := 0
static var intParcels := 0
static var fltDistance := 0.0
static var fltBestPoints := 0.0

static var _strLoaded := ""


## Reads the career (once for each strPath).
static func setup() -> void:
	if _strLoaded == strPath:
		return
	_strLoaded = strPath
	var cfgFile := ConfigFile.new()
	var bolRead := SaveGame.load_file(cfgFile, strPath) and int(cfgFile.get_value("career", "version", 0)) == INT_VERSION
	if not bolRead:
		cfgFile.clear()
	intJourney = maxi(int(cfgFile.get_value("career", "journey", 1)), 1)
	intTickets = maxi(int(cfgFile.get_value("career", "tickets", 0)), 0)
	bolChoosing = bool(cfgFile.get_value("career", "choosing", false))
	intPassengers = int(cfgFile.get_value("career", "passengers", 0))
	intParcels = int(cfgFile.get_value("career", "parcels", 0))
	fltDistance = float(cfgFile.get_value("career", "distance", 0.0))
	fltBestPoints = float(cfgFile.get_value("career", "best_points", 0.0))
	dicLevels = {}
	var dicRead: Dictionary = cfgFile.get_value("career", "levels", {})
	for strId: String in DIC_UPGRADES:
		var intLevel := clampi(int(dicRead.get(strId, 0)), 0, int(DIC_UPGRADES[strId].max))
		if intLevel > 0:
			dicLevels[strId] = intLevel


static func save() -> void:
	var cfgFile := ConfigFile.new()
	cfgFile.set_value("career", "version", INT_VERSION)
	cfgFile.set_value("career", "journey", intJourney)
	cfgFile.set_value("career", "tickets", intTickets)
	cfgFile.set_value("career", "levels", dicLevels)
	cfgFile.set_value("career", "choosing", bolChoosing)
	cfgFile.set_value("career", "passengers", intPassengers)
	cfgFile.set_value("career", "parcels", intParcels)
	cfgFile.set_value("career", "distance", fltDistance)
	cfgFile.set_value("career", "best_points", fltBestPoints)
	var intErr := SaveGame.save_file(cfgFile, strPath)
	if intErr != OK:
		push_warning("Career: could not save %s (%s)" % [strPath, error_string(intErr)])


## True when a new journey would be part of the career (not a free ride).
static func is_on() -> bool:
	return bolEnabled and not GameSettings.bolFreeRide


## The career a new journey sets off with: {"journey", "levels"}, or {} for a free ride.
static func snapshot() -> Dictionary:
	if not is_on():
		return {}
	setup()
	return {"journey": intJourney, "levels": dicLevels.duplicate()}


# ------------------------------------------------------------------ what a snapshot gives

static func journey_of(dicCareer: Dictionary) -> int:
	return maxi(int(dicCareer.get("journey", 1)), 1)


static func level(dicCareer: Dictionary, strId: String) -> int:
	return int((dicCareer.get("levels", {}) as Dictionary).get(strId, 0))


## The ARR_STAGES entry for journey intNumber.
static func stage(intNumber: int) -> Dictionary:
	return ARR_STAGES[clampi(intNumber - 1, 0, ARR_STAGES.size() - 1)]


static func seats(dicCareer: Dictionary) -> int:
	return int(stage(journey_of(dicCareer)).carriages) * (INT_SEATS_PER_CARRIAGE + 2 * level(dicCareer, "seats"))


static func parcel_room(dicCareer: Dictionary) -> int:
	return int(stage(journey_of(dicCareer)).parcels) + level(dicCareer, "parcels")


static func speed_share(dicCareer: Dictionary) -> float:
	return 1.0 + 0.015 * level(dicCareer, "speed")


static func power_share(dicCareer: Dictionary) -> float:
	return 1.0 + 0.02 * level(dicCareer, "power")


static func brake_share(dicCareer: Dictionary) -> float:
	return 1.0 + 0.02 * level(dicCareer, "brakes")


## How much a delivery is worth next to one without a café.
static func tips(dicCareer: Dictionary) -> float:
	return 1.0 + 0.04 * level(dicCareer, "cafe")


## How much busier the villages are, 0 to 1 (SnowMountainSettings.fltBusier).
static func busier(dicCareer: Dictionary) -> float:
	return float(level(dicCareer, "villages")) / float(DIC_UPGRADES["villages"].max)


## True on the early journeys, when loads only go one station past the furthest reached.
static func is_creeping(dicCareer: Dictionary) -> bool:
	return not dicCareer.is_empty() and journey_of(dicCareer) <= INT_CREEP_JOURNEYS


# ------------------------------------------------------------------ points and tickets

## Points for delivering a passenger (strKind empty) or a kind of parcel fltKm along the line.
static func delivery_points(dicCareer: Dictionary, strKind: String, fltKm: float) -> float:
	var fltEach := FLT_PASSENGER_POINTS
	var fltValue := 1.0
	if strKind != "":
		fltEach = FLT_PARCEL_POINTS
		fltValue = float(DIC_CARGO_VALUE.get(strKind, 1.0))
	return (fltEach + FLT_POINTS_PER_KM * fltKm) * fltValue * tips(dicCareer)


## Metres to drive before the journey can be finished.
static func reset_distance(dicCareer: Dictionary) -> float:
	return minf(FLT_RESET_FIRST + FLT_RESET_STEP * float(journey_of(dicCareer) - 1), FLT_RESET_MOST)


## Tickets that finishing with these points earns.
static func tickets_for(fltPoints: float) -> int:
	return maxi(floori(sqrt(maxf(fltPoints, 0.0) / FLT_POINTS_PER_TICKET)), 1)


## The points at which one more ticket than now is earned.
static func points_for_next(fltPoints: float) -> float:
	return pow(float(tickets_for(fltPoints) + 1), 2.0) * FLT_POINTS_PER_TICKET


## Finishes the journey: its points become tickets, the saved journey is cleared and the next
## one is up. Returns the tickets earned.
static func finish(nodJourney: Journey) -> int:
	setup()
	var intEarned := tickets_for(nodJourney.fltPoints)
	intTickets += intEarned
	intJourney = maxi(intJourney, journey_of(nodJourney.dicCareer) + 1)
	intPassengers += nodJourney.intDeliveredPassengers
	intParcels += nodJourney.intDeliveredParcels
	fltDistance += nodJourney.fltDistanceDriven
	fltBestPoints = maxf(fltBestPoints, nodJourney.fltPoints)
	bolChoosing = true
	save()
	SaveGame.clear(false)
	print("[Career] finished with %.0f points: %d tickets, on to journey %d" % [nodJourney.fltPoints, intEarned, intJourney])
	return intEarned


## New journey was pressed on the upgrades page.
static func set_off() -> void:
	bolChoosing = false
	save()


# ------------------------------------------------------------------ the shop

## Price of the next level of an upgrade (tickets).
static func price(strId: String) -> int:
	return int(DIC_UPGRADES[strId].cost) + int(DIC_UPGRADES[strId].step) * int(dicLevels.get(strId, 0))


static func is_full(strId: String) -> bool:
	return int(dicLevels.get(strId, 0)) >= int(DIC_UPGRADES[strId].max)


## What an upgrade still needs before it can be bought ("" when nothing).
static func missing_for(strId: String) -> String:
	if strId == "seats" and int(stage(intJourney).carriages) == 0:
		return "Once you have a carriage"
	var dicNeeds: Dictionary = DIC_UPGRADES[strId].get("needs", {})
	for strNeed: String in dicNeeds:
		if int(dicLevels.get(strNeed, 0)) < int(dicNeeds[strNeed]):
			return "After all of %s" % DIC_UPGRADES[strNeed].name
	return ""


static func can_buy(strId: String) -> bool:
	return not is_full(strId) and missing_for(strId) == "" and intTickets >= price(strId)


## Buys one level (saved at once). False when it can't be.
static func buy(strId: String) -> bool:
	if not can_buy(strId):
		return false
	intTickets -= price(strId)
	dicLevels[strId] = int(dicLevels.get(strId, 0)) + 1
	save()
	return true
