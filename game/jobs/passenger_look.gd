class_name PassengerLook
extends RefCounted
## What each person looks like: which of your passenger models, how tall and what colour coat.
## Everyone on a platform uses it: passengers, whoever meets them, and the people parcels are for.
##
## Your models go in the ModelOverride ids station/passenger and station/passenger_1 to
## station/passenger_8; the game mixes whichever of them you've filled. With none of them
## filled everyone is the placeholder.
##
## A look is kept in the passenger's own dictionary (so in the save too), and stays the same
## from the platform to the train and off again: "model" (the id), "pick" (chooses another
## model if that one has gone) and "tall" (0 the shortest .. 100 the tallest; whole numbers come back from the save exactly).
##
## Drop it in: you don't; the Journey gives each passenger a look, and Station and ArrivalScene
## make the figures with make(). The heights are set on the Journey node (Passengers group).

const STR_PASSENGER := "station/passenger"
## Numbered slots besides that one: station/passenger_1, _2, ...
const INT_SLOTS := 8
const FLT_CHILD := 0.62 # A child ("child" in its dictionary) is this much of a grown-up's height.
const INT_PICKS := 1000000 # "pick" is 0 to one less than this.

## Meta on each figure: its own transform before it was placed (your model map's turn and
## offset, and its height), for whoever stands it somewhere else.
const STR_META_OWN := "own_transform"

## Height of the shortest and the tallest, as a share of the model's own (1 = as made).
static var fltShortest := 0.9
static var fltTallest := 1.1

static var _arrModels: Array[String] = []
static var _bolModelsKnown := false


## The passenger ids you have a model for; just the plain one (the placeholder) if none.
static func get_models() -> Array[String]:
	if not _bolModelsKnown:
		_bolModelsKnown = true
		_arrModels.clear()
		for intI: int in INT_SLOTS + 1:
			var strId := STR_PASSENGER if intI == 0 else "%s_%d" % [STR_PASSENGER, intI]
			if ModelOverride.has_override(strId):
				_arrModels.append(strId)
		if _arrModels.is_empty():
			_arrModels.append(STR_PASSENGER)
	return _arrModels


## Looks again for your passenger models and loads them now (the Journey does at the start of
## each ride), so the first of each doesn't stall it.
static func load_models() -> void:
	_bolModelsKnown = false
	for strId: String in get_models():
		var nodModel := ModelOverride.instantiate(strId)
		if nodModel != null:
			nodModel.free()


## Gives everyone in arrWho without a look one, always the same for the same intSeed. The
## models are dealt round, so nobody looks alike until every model has been used.
static func give_looks(arrWho: Array[Dictionary], intSeed: int) -> void:
	var rngLook := RandomNumberGenerator.new()
	rngLook.seed = intSeed
	var arrDeal: Array[String] = []
	for dicWho: Dictionary in arrWho:
		if dicWho.has("tall") or dicWho.has("regular"):
			continue
		if arrDeal.is_empty():
			arrDeal = get_models().duplicate()
		dicWho["model"] = arrDeal.pop_at(rngLook.randi() % arrDeal.size())
		dicWho["pick"] = rngLook.randi() % INT_PICKS
		dicWho["tall"] = rngLook.randi_range(0, 100)


## Someone who isn't a passenger (a greeter, or who a parcel is for), looking unlike
## dicOther if there are models enough.
static func someone(rngWho: RandomNumberGenerator, dicOther: Dictionary = {}) -> Dictionary:
	var arrFrom := get_models().duplicate()
	if arrFrom.size() > 1 and not dicOther.is_empty():
		arrFrom.erase(model_of(dicOther))
	return {"coat": rngWho.randi() % Folk.INT_COATS, "model": arrFrom[rngWho.randi() % arrFrom.size()],
		"pick": rngWho.randi() % INT_PICKS, "tall": rngWho.randi_range(0, 100)}


## The model id for someone: their own, or another of yours if you've taken that one away.
static func model_of(dicWho: Dictionary) -> String:
	if dicWho.has("regular"):
		return str(dicWho.model) # (Always themselves, see Regulars.)
	var arrModels := get_models()
	var strId := str(dicWho.get("model", ""))
	return strId if strId in arrModels else arrModels[int(dicWho.get("pick", 0)) % arrModels.size()]


## How tall someone is, as a share of their model's own height.
static func height_of(dicWho: Dictionary) -> float:
	if dicWho.has("regular"):
		return 1.0
	return lerpf(fltShortest, fltTallest, float(dicWho.get("tall", 50)) / 100.0) * (FLT_CHILD if bool(dicWho.get("child", false)) else 1.0)


## Their figure: the model, at their height, in their coat. Null if there is no model at all.
static func make(dicWho: Dictionary) -> Node3D:
	var nodPerson := ModelOverride.instantiate(model_of(dicWho))
	if nodPerson == null:
		return null
	# Scaled about the ground it stands on, so an offset in your model map scales as well.
	nodPerson.transform = Transform3D(Basis.from_scale(Vector3.ONE * height_of(dicWho)), Vector3.ZERO) * nodPerson.transform
	nodPerson.set_meta(STR_META_OWN, nodPerson.transform)
	if not dicWho.has("regular"):
		Station.dress(nodPerson, Station.ARR_COATS[int(dicWho.get("coat", 0)) % Station.ARR_COATS.size()])
	# Standing about, each in their own time (ArrivalScene's Walkers take it from there).
	var objMoves := PersonMoves.new(nodPerson)
	objMoves.play("idle")
	objMoves.start_at(float(int(dicWho.get("pick", 0)) % 100) / 100.0)
	return nodPerson
