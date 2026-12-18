class_name Folk
extends RefCounted
## Names and small stories for the people the train carries: passengers (who they are, and
## why they're going), the people waiting for them (greeters, who hug them on the platform)
## and the people parcels are for. Everything comes from a RandomNumberGenerator the caller
## seeds, so the same journey always has the same folk.
##
## Drop it in: you don't; the Journey asks it when it makes up who waits at a station.

const ARR_FIRST: Array[String] = ["Ada", "Alfie", "Agnes", "Bert", "Bess", "Cora", "Dot", "Edie", "Elsie", "Ernest",
		"Flo", "Fred", "Greta", "Hal", "Hattie", "Ivy", "Jack", "Josie", "Kit", "Lottie", "Mabel", "Ned", "Nell",
		"Olive", "Percy", "Pip", "Rosa", "Sid", "Tilly", "Tom", "Una", "Vera", "Walt", "Wren"]
const ARR_SURNAMES: Array[String] = ["Ash", "Birch", "Brook", "Crane", "Dale", "Fell", "Frost", "Garth", "Holly",
		"Lark", "Marsh", "Moss", "Pike", "Rowan", "Snow", "Thorn", "Vale", "Wren", "Yew"]
const ARR_TITLES: Array[String] = ["Mrs", "Mr", "Miss", "Old", "Auntie", "Uncle", "Doctor"]
## Why a passenger is going (shown on the route map's jobs list).
const ARR_WHY: Array[String] = ["visiting Gran", "going home", "off to market", "seeing a friend", "starting a new job",
		"home for the holidays", "to the skating pond", "to the bakery", "to the doctor", "to see the new lambs",
		"delivering a pie", "to the library"]
## Coat colours (index into Station.ARR_COATS).
const INT_COATS := 7


## A passenger's first name.
static func first_name(rngWho: RandomNumberGenerator) -> String:
	return ARR_FIRST[rngWho.randi() % ARR_FIRST.size()]


## Someone a parcel is for: "Mrs Pike", "Old Tom Frost".
static func addressee(rngWho: RandomNumberGenerator) -> String:
	var strTitle := ARR_TITLES[rngWho.randi() % ARR_TITLES.size()]
	if strTitle == "Old" or strTitle == "Auntie" or strTitle == "Uncle":
		return "%s %s" % [strTitle, first_name(rngWho)]
	return "%s %s" % [strTitle, ARR_SURNAMES[rngWho.randi() % ARR_SURNAMES.size()]]


static func reason(rngWho: RandomNumberGenerator) -> String:
	return ARR_WHY[rngWho.randi() % ARR_WHY.size()]


## Fills in the name, coat and reason of a passenger saved before passengers had them
## (from its stations, so it's the same every time).
static func fill_passenger(dicPassenger: Dictionary, intSeed: int, intOrdinal: int) -> void:
	if dicPassenger.has("name"):
		return
	var rngWho := RandomNumberGenerator.new()
	rngWho.seed = hash(Vector4i(intSeed, int(dicPassenger.get("from", 0)), int(dicPassenger.get("to", 0)), intOrdinal))
	dicPassenger["name"] = first_name(rngWho)
	dicPassenger["coat"] = rngWho.randi() % INT_COATS
	dicPassenger["why"] = reason(rngWho)
	dicPassenger["met"] = rngWho.randf() < 0.6


## Likewise for a parcel saved before parcels had someone they're for.
static func fill_parcel(dicParcel: Dictionary, intSeed: int, intOrdinal: int) -> void:
	if dicParcel.has("for"):
		return
	var rngWho := RandomNumberGenerator.new()
	rngWho.seed = hash(Vector4i(intSeed, int(dicParcel.get("to", 0)), 77, intOrdinal))
	dicParcel["for"] = addressee(rngWho)
