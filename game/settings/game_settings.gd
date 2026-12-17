class_name GameSettings
extends RefCounted
## The player's choices, kept between runs in user://settings.cfg: the world (seed, type of
## mountains, time of day, picked on the title screen) and the options card (smoke, chase
## camera distance, detail, read-out, fullscreen). Follows SolarPunk Glider's GameSettings:
## static values, no autoload needed.
##
## Drop it in: nothing to add. Call GameSettings.setup() once (the title screen and the
## main scene both do; later calls do nothing). The main scene (game/main.gd) hands the world
## choices to the terrain and the railway with configure_world() and configure_railway(),
## and the sun and sky with apply_time(). Change the presets in the tables below.

const STR_PATH := "user://settings.cfg"

# ------------------------------------------------------------------ mountains

## Names shown on the title screen, one per entry of ARR_MOUNTAINS.
const ARR_MOUNTAIN_NAMES: Array[String] = [
	"Rolling fells: rounded hills, wide valleys",
	"Alpine: tall snowy ridges",
	"Jagged giants: sharp, towering peaks",
	"Deep gorges: narrow valleys, steep walls",
]
## SnowMountainSettings values for each type of mountains. Any property of the settings
## can go in; anything left out keeps the value in game/mountains.tres.
## "planner_valley_cost" is not a terrain value: it is how hard the route planner keeps to
## the valley floors (Railway.fltValleyCost) for that type.
const ARR_MOUNTAINS: Array[Dictionary] = [
	{ # Rolling fells.
		"fltMountainHeight": 750.0, "fltRidgeAmount": 0.2, "fltPeakScale": 6500.0,
		"fltValleyFloorWidth": 0.07, "fltValleySideWidth": 0.6, "fltFloorVariation": 260.0,
		"tree_line": 1550.0, "fltTreeCover": 0.38, "planner_valley_cost": 3.0,
	},
	{ # Alpine: as game/mountains.tres and milestone 1.
		"fltMountainHeight": 1400.0, "fltRidgeAmount": 0.75, "fltPeakScale": 4500.0,
		"fltValleyFloorWidth": 0.03, "fltValleySideWidth": 0.5, "fltFloorVariation": 380.0,
		"tree_line": 1350.0, "fltTreeCover": 0.3, "planner_valley_cost": 4.0,
	},
	{ # Jagged giants.
		"fltMountainHeight": 2200.0, "fltRidgeAmount": 1.0, "fltPeakScale": 3600.0,
		"fltValleyFloorWidth": 0.03, "fltValleySideWidth": 0.4, "fltFloorVariation": 380.0,
		"intMountainOctaves": 7, "tree_line": 1300.0, "fltTreeCover": 0.25, "planner_valley_cost": 5.0,
	},
	{ # Deep gorges.
		"fltMountainHeight": 1700.0, "fltRidgeAmount": 0.85, "fltPeakScale": 4000.0,
		"fltValleyFloorWidth": 0.03, "fltValleySideWidth": 0.25, "fltValleyWind": 1800.0,
		"fltFloorVariation": 160.0, "tree_line": 1350.0, "fltTreeCover": 0.32, "planner_valley_cost": 6.0,
	},
]

# ------------------------------------------------------------------ time of day

const ARR_TIME_NAMES: Array[String] = [
	"Morning: low warm sun, pink snow",
	"Midday: high sun, bright snow",
	"Golden hour: long shadows, orange light",
	"Blue dusk: the last light, lamps lit",
]
## Sun angle (pitch, yaw in degrees), colour and energy; fog colour; ambient energy and
## exposure; sky colours (the sky_clouds shader's zenith, horizon, ground, lit and shaded
## cloud colours).
const ARR_TIMES: Array[Dictionary] = [
	{"sun": Vector3(-26.0, 105.0, 0.0), "colour": Color(1.0, 0.88, 0.72), "energy": 1.25,
		"fog": Color(0.88, 0.88, 0.92), "ambient": 1.0, "exposure": 1.05,
		"zenith": Color(0.34, 0.5, 0.74), "horizon": Color(0.95, 0.88, 0.84), "ground": Color(0.58, 0.6, 0.66),
		"cloud_lit": Color(1.0, 0.9, 0.84), "cloud_shade": Color(0.56, 0.56, 0.68)},
	{"sun": Vector3(-52.0, 40.0, 0.0), "colour": Color(1.0, 0.97, 0.92), "energy": 1.3,
		"fog": Color(0.76, 0.84, 0.93), "ambient": 1.0, "exposure": 1.0,
		"zenith": Color(0.25, 0.44, 0.74), "horizon": Color(0.74, 0.82, 0.9), "ground": Color(0.55, 0.6, 0.66),
		"cloud_lit": Color(1.0, 0.99, 0.97), "cloud_shade": Color(0.55, 0.6, 0.7)},
	{"sun": Vector3(-9.0, -110.0, 0.0), "colour": Color(1.0, 0.66, 0.38), "energy": 1.15,
		"fog": Color(0.95, 0.78, 0.64), "ambient": 0.85, "exposure": 1.0,
		"zenith": Color(0.3, 0.4, 0.66), "horizon": Color(1.0, 0.76, 0.55), "ground": Color(0.5, 0.46, 0.46),
		"cloud_lit": Color(1.0, 0.78, 0.55), "cloud_shade": Color(0.5, 0.45, 0.55)},
	{"sun": Vector3(-5.0, -140.0, 0.0), "colour": Color(0.85, 0.62, 0.78), "energy": 0.45,
		"fog": Color(0.36, 0.4, 0.55), "ambient": 0.6, "exposure": 1.15,
		"zenith": Color(0.08, 0.12, 0.3), "horizon": Color(0.55, 0.46, 0.62), "ground": Color(0.18, 0.2, 0.28),
		"cloud_lit": Color(0.8, 0.62, 0.72), "cloud_shade": Color(0.2, 0.22, 0.34)},
]

# ------------------------------------------------------------------ options card

const ARR_SMOKE_NAMES: Array[String] = ["Off", "Light", "Full"]
const ARR_SMOKE_AMOUNT: Array[float] = [0.0, 0.5, 1.0]
const ARR_CAMERA_NAMES: Array[String] = ["Close", "Normal", "Far"]
const ARR_CAMERA_DISTANCE: Array[float] = [18.0, 28.0, 50.0] # m behind the last car.
const ARR_DETAIL_NAMES: Array[String] = ["Low: shorter view, faster", "Normal", "High: further view"]
const ARR_DETAIL_VIEW_CELLS: Array[int] = [3, 5, 7] # NoiseTerrain.view_cells.

# ------------------------------------------------------------------ values

static var intWorldSeed: int = 3
static var intMountainType: int = 1
static var intTimeOfDay: int = 1
static var intSmoke: int = 2
static var intCameraDistance: int = 1
static var intDetail: int = 1
static var bolShowReadout: bool = true
static var bolFullscreen: bool = false
## Set by the title screen's Continue (and R in the ride): the main scene carries on from
## the saved journey (SaveGame) instead of starting a new one. Not saved; cleared when used.
static var bolContinue: bool = false

static var _bolSetUp := false


## Loads the saved choices once and applies the window ones. Safe to call again.
static func setup() -> void:
	if _bolSetUp:
		return
	_bolSetUp = true
	load_settings()
	apply()


## Applies what takes effect at once (fullscreen).
static func apply() -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	var intMode := DisplayServer.window_get_mode()
	var bolFull := intMode == DisplayServer.WINDOW_MODE_FULLSCREEN or intMode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if bolFullscreen != bolFull:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bolFullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


static func save_settings() -> void:
	var cfgFile := ConfigFile.new()
	cfgFile.set_value("world", "seed", intWorldSeed)
	cfgFile.set_value("world", "mountains", intMountainType)
	cfgFile.set_value("world", "time_of_day", intTimeOfDay)
	cfgFile.set_value("options", "smoke", intSmoke)
	cfgFile.set_value("options", "camera_distance", intCameraDistance)
	cfgFile.set_value("options", "detail", intDetail)
	cfgFile.set_value("options", "show_readout", bolShowReadout)
	cfgFile.set_value("options", "fullscreen", bolFullscreen)
	var intErr := cfgFile.save(STR_PATH)
	if intErr != OK:
		push_warning("GameSettings: could not save %s (%s)" % [STR_PATH, error_string(intErr)])


static func load_settings() -> void:
	var cfgFile := ConfigFile.new()
	if cfgFile.load(STR_PATH) != OK:
		return
	intWorldSeed = int(cfgFile.get_value("world", "seed", intWorldSeed))
	intMountainType = clampi(int(cfgFile.get_value("world", "mountains", intMountainType)), 0, ARR_MOUNTAINS.size() - 1)
	intTimeOfDay = clampi(int(cfgFile.get_value("world", "time_of_day", intTimeOfDay)), 0, ARR_TIMES.size() - 1)
	intSmoke = clampi(int(cfgFile.get_value("options", "smoke", intSmoke)), 0, ARR_SMOKE_NAMES.size() - 1)
	intCameraDistance = clampi(int(cfgFile.get_value("options", "camera_distance", intCameraDistance)), 0, ARR_CAMERA_NAMES.size() - 1)
	intDetail = clampi(int(cfgFile.get_value("options", "detail", intDetail)), 0, ARR_DETAIL_NAMES.size() - 1)
	bolShowReadout = bool(cfgFile.get_value("options", "show_readout", bolShowReadout))
	bolFullscreen = bool(cfgFile.get_value("options", "fullscreen", bolFullscreen))


## Sets world settings up for the chosen seed and type of mountains, before they are
## prepared. Pass a copy (duplicate()) so game/mountains.tres itself is never changed.
static func configure_world(resSettings: SnowMountainSettings, intSeed: int = intWorldSeed, intType: int = intMountainType) -> void:
	resSettings.seed = intSeed
	var dicPreset: Dictionary = ARR_MOUNTAINS[clampi(intType, 0, ARR_MOUNTAINS.size() - 1)]
	for strKey: String in dicPreset:
		if strKey in resSettings:
			resSettings.set(strKey, dicPreset[strKey])


## How hard the route planner keeps to the valley floors for a type of mountains.
static func planner_valley_cost(intType: int = intMountainType) -> float:
	return float(ARR_MOUNTAINS[clampi(intType, 0, ARR_MOUNTAINS.size() - 1)].get("planner_valley_cost", 4.0))


## Hands the seed and the planner's valley preference to the Railway (before it starts).
static func configure_railway(nodRailway: Railway) -> void:
	nodRailway.intSeed = intWorldSeed
	nodRailway.fltValleyCost = planner_valley_cost()


## Everything for one time of day (ARR_TIMES entry).
static func time_values(intWhich: int = intTimeOfDay) -> Dictionary:
	return ARR_TIMES[clampi(intWhich, 0, ARR_TIMES.size() - 1)].duplicate()


## A mix of two time_values(), fltF from 0 (dicA) to 1 (dicB).
static func blend_times(dicA: Dictionary, dicB: Dictionary, fltF: float) -> Dictionary:
	var dicOut := {}
	for strKey: String in dicB:
		dicOut[strKey] = lerp(dicA[strKey], dicB[strKey], fltF)
	return dicOut


## Sets the sun's angle, colour and energy, and the Environment's fog colour, ambient
## energy, exposure and sky colours for time_values(). Everything else on them stays as set
## in the editor. Either may be null.
static func apply_time(dicTime: Dictionary, nodSun: DirectionalLight3D, envWorld: Environment) -> void:
	if nodSun != null:
		nodSun.rotation_degrees = dicTime.sun
		nodSun.light_color = dicTime.colour
		nodSun.light_energy = dicTime.energy
	if envWorld == null:
		return
	envWorld.fog_light_color = dicTime.fog
	envWorld.ambient_light_energy = dicTime.ambient
	envWorld.tonemap_exposure = dicTime.exposure
	if envWorld.sky == null or not (envWorld.sky.sky_material is ShaderMaterial):
		return
	var matSky := envWorld.sky.sky_material as ShaderMaterial
	matSky.set_shader_parameter("zenith_color", dicTime.zenith)
	matSky.set_shader_parameter("horizon_color", dicTime.horizon)
	matSky.set_shader_parameter("ground_color", dicTime.ground)
	matSky.set_shader_parameter("cloud_lit_color", dicTime.cloud_lit)
	matSky.set_shader_parameter("cloud_shade_color", dicTime.cloud_shade)
