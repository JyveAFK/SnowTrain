class_name Seasons
extends RefCounted
## The four seasons: what each looks like, what falls from its sky and how long its days are.
##
## A journey stays in one season. The first is the one outside (the computer's date, northern
## half of the world), and every new journey after that moves on by one, round and round
## (GameSettings.next_season(); kept in user://settings.cfg, and in the saved journey).
##
## The season never touches the shape of the land or the line: SnowMountainSettings.snow_line
## stays put for the route planner, and only the drawn snow line lifts ("snow_lift").
##
## Winter is the look the game had before there were seasons, so its colours are the ground
## shader's own. The colours differ in brightness as well as hue (spring light, summer deep,
## autumn pale gold against dark), so they can be told apart without telling red from green.
##
## Drop it in: nothing to add. Static. Change the tables below; the field colours are in
## Farmland.DIC_PALETTES and the trees' in SnowyTree and Broadleaf.

enum Season { WINTER, SPRING, SUMMER, AUTUMN }
## What can fall (Weather).
enum Falling { NOTHING, SNOW, RAIN, LEAVES, PETALS }

const ARR_NAMES: Array[String] = ["Winter", "Spring", "Summer", "Autumn"]

## For each season:
## - "snow_lift": metres the drawn snow line lifts over SnowMountainSettings.snow_line;
## - "sunrise", "sunset": hours on the clock, and "sun_height": how high the sun climbs next to
##   the times of day in GameSettings;
## - "fair", "fair_amount": what drifts down in good weather and how thickly (0 to 1), "wet":
##   what falls in bad weather, "wet_share": about how much of the time that is;
## - "ballast": tint over the (snow-flecked) track ballast;
## - "ground": snow_terrain.gdshader uniforms.
const ARR_SEASONS: Array[Dictionary] = [
	{ # Winter: white over, short days, low sun.
		"snow_lift": 0.0, "sunrise": 8.25, "sunset": 16.25, "sun_height": 0.75,
		"fair": Falling.SNOW, "fair_amount": 0.22, "wet": Falling.SNOW, "wet_share": 0.4,
		"ballast": Color(1.0, 1.0, 1.0),
		"ground": {
			"grass_dry_color": Color(0.47, 0.45, 0.3), "grass_lush_color": Color(0.27, 0.36, 0.18),
			"grass_forest_floor_color": Color(0.24, 0.25, 0.17), "grass_canopy_color": Color(0.09, 0.17, 0.1),
			"open_water": 0.0, "ice_snow": 0.75, "ice_floes": 0.0, "flower_amount": 0.0,
			"flower_color_a": Color(1.0, 1.0, 1.0), "flower_color_b": Color(1.0, 1.0, 1.0),
		},
	},
	{ # Spring: the snow going back up the hills, bright new grass, blossom and showers.
		"snow_lift": 330.0, "sunrise": 6.5, "sunset": 19.5, "sun_height": 1.0,
		"fair": Falling.PETALS, "fair_amount": 0.7, "wet": Falling.RAIN, "wet_share": 0.3,
		"ballast": Color(0.78, 0.75, 0.71),
		"ground": {
			"grass_dry_color": Color(0.58, 0.61, 0.33), "grass_lush_color": Color(0.4, 0.56, 0.21),
			"grass_forest_floor_color": Color(0.29, 0.34, 0.18), "grass_canopy_color": Color(0.13, 0.24, 0.11),
			"open_water": 1.0, "ice_snow": 0.0, "ice_floes": 0.5, "flower_amount": 0.8,
			"flower_color_a": Color(1.0, 0.98, 0.92), "flower_color_b": Color(1.0, 0.88, 0.35),
		},
	},
	{ # Summer: snow only on the high tops, deep green, long days.
		"snow_lift": 800.0, "sunrise": 5.0, "sunset": 21.5, "sun_height": 1.15,
		"fair": Falling.NOTHING, "fair_amount": 0.0, "wet": Falling.RAIN, "wet_share": 0.12,
		"ballast": Color(0.8, 0.76, 0.7),
		"ground": {
			"grass_dry_color": Color(0.5, 0.5, 0.25), "grass_lush_color": Color(0.24, 0.39, 0.13),
			"grass_forest_floor_color": Color(0.2, 0.24, 0.13), "grass_canopy_color": Color(0.07, 0.16, 0.07),
			"open_water": 1.0, "ice_snow": 0.0, "ice_floes": 0.0, "flower_amount": 0.4,
			"flower_color_a": Color(1.0, 0.9, 0.4), "flower_color_b": Color(0.75, 0.7, 1.0),
		},
	},
	{ # Autumn: straw and bronze, gold trees, the first snow on the heights.
		"snow_lift": 480.0, "sunrise": 7.0, "sunset": 18.0, "sun_height": 0.88,
		"fair": Falling.LEAVES, "fair_amount": 0.7, "wet": Falling.RAIN, "wet_share": 0.35,
		"ballast": Color(0.76, 0.71, 0.65),
		"ground": {
			"grass_dry_color": Color(0.7, 0.57, 0.31), "grass_lush_color": Color(0.5, 0.43, 0.2),
			"grass_forest_floor_color": Color(0.42, 0.29, 0.14), "grass_canopy_color": Color(0.17, 0.17, 0.08),
			"open_water": 1.0, "ice_snow": 0.0, "ice_floes": 0.0, "flower_amount": 0.0,
			"flower_color_a": Color(1.0, 1.0, 1.0), "flower_color_b": Color(1.0, 1.0, 1.0),
		},
	},
]
## Colour of the ground under trees far off (NoiseTerrain.forest_floor_color) under snow.
const COL_SNOWY_FLOOR := Color(0.66, 0.72, 0.8)


## The ARR_SEASONS entry for a season.
static func look(enmSeason: Season) -> Dictionary:
	return ARR_SEASONS[enmSeason]


## Any number to a season (a saved one, or one past autumn).
static func to_season(intSeason: int) -> Season:
	return posmod(intSeason, ARR_NAMES.size()) as Season


## The season outside for a month (1 to 12), in the northern half of the world: winter from
## December, spring from March, summer from June, autumn from September.
static func from_month(intMonth: int) -> Season:
	return to_season(floori(float(intMonth % 12) / 3.0))


## The season outside now, by the computer's date.
static func from_date() -> Season:
	return from_month(int(Time.get_date_dict_from_system().month))


static func forest_floor(enmSeason: Season) -> Color:
	return COL_SNOWY_FLOOR if enmSeason == Season.WINTER else look(enmSeason).ground.grass_forest_floor_color as Color


## Outside winter, hides the lying snow on models as they are put up: the meshes with "snow" in
## their name (roofs, benches, the train; your own models can name theirs so too). The title and
## main scenes call it as they enter the tree, before their nodes do.
static func watch_models(objTree: SceneTree) -> void:
	if not objTree.node_added.is_connected(_dress_node):
		objTree.node_added.connect(_dress_node)


static func _dress_node(nodNew: Node) -> void:
	if GameSettings.enmSeason != Season.WINTER and nodNew is MeshInstance3D and String(nodNew.name).containsn("snow"):
		(nodNew as MeshInstance3D).visible = false
