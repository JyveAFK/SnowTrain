class_name SeasonProps
extends RefCounted
## The season's own things: parcels that only travel at that time of year, and what stations and
## villages put out: decorated firs, snowmen and strings of lights in winter; flower tubs, lambs
## and bunting in spring; sunflowers, hay bales and bunting in summer; pumpkins, sheaves and
## lanterns in autumn.
##
## Every one is a ModelOverride id ("decor/..." and "cargo/..."), so your own models in
## user_models/ take their place; tools/build_decor.gd makes the placeholders and its header
## gives the size, origin and facing to keep.
##
## Drop it in: nothing to add. Static. Station, Buildings, Journey and ArrivalScene ask it.
## Change the tables below; each new id needs a line in model_placeholders.cfg.

## Share of parcels that are the season's.
const FLT_CARGO_SHARE := 0.45
## The season's parcels: what the player reads -> the model.
const DIC_CARGO: Dictionary = {
	Seasons.Season.WINTER: {"tin of mince pies": "cargo/mince_pies", "little fir tree": "cargo/fir_tree", "crate of oranges": "cargo/oranges"},
	Seasons.Season.SPRING: {"tray of seedlings": "cargo/seedlings", "bunch of daffodils": "cargo/daffodils", "box of chicks": "cargo/chicks"},
	Seasons.Season.SUMMER: {"tray of strawberries": "cargo/strawberries", "crate of honey": "cargo/honey", "bundle of hay": "cargo/hay"},
	Seasons.Season.AUTUMN: {"basket of pumpkins": "cargo/pumpkins", "sack of chestnuts": "cargo/chestnuts", "keg of cider": "cargo/cider"},
}
## For each season: "platform": along the back of every platform, in turn; "garland": strung from
## lamp to lamp; "yard": one in front of some houses; "square": beside a big station's clock tower,
## and how many times its size it is there.
const DIC_DECOR: Dictionary = {
	Seasons.Season.WINTER: {"platform": ["decor/fir_tree", "decor/snowman"], "garland": "decor/lights",
		"yard": ["decor/snowman", "decor/fir_tree"], "square": "decor/fir_tree", "square_size": 2.6},
	Seasons.Season.SPRING: {"platform": ["decor/flower_tub"], "garland": "decor/bunting",
		"yard": ["decor/flower_tub", "decor/lamb"], "square": "decor/maypole", "square_size": 1.0},
	Seasons.Season.SUMMER: {"platform": ["decor/sunflowers", "decor/flower_tub"], "garland": "decor/bunting",
		"yard": ["decor/sunflowers", "decor/hay_bale"], "square": "decor/maypole", "square_size": 1.0},
	Seasons.Season.AUTUMN: {"platform": ["decor/pumpkins", "decor/sheaf"], "garland": "decor/lanterns",
		"yard": ["decor/pumpkins", "decor/sheaf"], "square": "decor/sheaf", "square_size": 1.9},
}
## Metres a garland model spans (the lamps stand this far apart).
const FLT_GARLAND := 17.0
## Share of houses with something in front.
const FLT_YARD_SHARE := 0.55
## Decorations are not drawn beyond this (m).
const FLT_DRAW_DISTANCE := 700.0


## A parcel's kind from one random number (randi()): one of arrPlain, or the season's.
static func parcel_kind(intRoll: int, arrPlain: Array[String]) -> String:
	var arrSeason: Array = (DIC_CARGO[GameSettings.enmSeason] as Dictionary).keys()
	var intPick := floori(float(intRoll) / 100.0)
	if intRoll % 100 < roundi(FLT_CARGO_SHARE * 100.0):
		return arrSeason[intPick % arrSeason.size()]
	return arrPlain[intPick % arrPlain.size()]


## The ModelOverride id for a parcel: the season's kinds have their own, the rest share one.
static func parcel_id(dicParcel: Dictionary) -> String:
	if dicParcel.has("model"):
		return str(dicParcel.model) # (One of the regulars'.)
	var strKind := str(dicParcel.get("kind", ""))
	for enmSeason: Seasons.Season in DIC_CARGO:
		if (DIC_CARGO[enmSeason] as Dictionary).has(strKind):
			return DIC_CARGO[enmSeason][strKind]
	return Station.STR_PARCEL


static func decor() -> Dictionary:
	return DIC_DECOR[GameSettings.enmSeason]


## What a house has in front of it ("" for nothing), from its site's pick.
static func yard_id(intPick: int) -> String:
	var fltRoll := float(hash(intPick) % 1000) / 1000.0
	if fltRoll >= FLT_YARD_SHARE:
		return ""
	var arrYard: Array = decor().yard
	return arrYard[floori(fltRoll / FLT_YARD_SHARE * arrYard.size())]


## A decoration, not drawn from far off. Null when it has no model.
static func make(strId: String) -> Node3D:
	var nodNew := ModelOverride.instantiate(strId)
	if nodNew == null:
		return null
	var arrMeshes := nodNew.find_children("*", "GeometryInstance3D", true, false)
	if nodNew is GeometryInstance3D:
		arrMeshes.append(nodNew)
	for nodMesh: Node in arrMeshes:
		(nodMesh as GeometryInstance3D).visibility_range_end = FLT_DRAW_DISTANCE
	return nodNew
