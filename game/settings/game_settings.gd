class_name GameSettings
extends RefCounted
## The player's choices, kept between runs in user://settings.cfg: the world (seed, type of
## mountains, time of day, picked on the title screen) and the options card (volumes, the
## music's instrument, smoke, chase camera distance, detail, read-out, fullscreen). Follows SolarPunk Glider's GameSettings:
## static values, no autoload needed.
##
## Drop it in: nothing to add. Call GameSettings.setup() once (the title screen and the
## main scene both do; later calls do nothing). setup() also makes the Music audio bus
## (with the low-pass that tunnels and the pause menu muffle it with, and a soft reverb). The main scene (game/main.gd) hands the world
## choices to the terrain and the railway with configure_world() and configure_railway(),
## and the sun and sky with apply_time(). Change the presets in the tables below.
##
## The day follows the computer's clock unless one of the four presets is picked, and its
## length follows the season (enmSeason, Seasons): short in winter, long in summer.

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
		"fltThawShare": 0.1, # Low valleys: fewer thaws, or the line is in the grass half the time.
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

## Share of seeds whose line goes round a lake, and that are a short valley line; the rest are
## endless.
const FLT_LAKE_SHARE := 0.1
const FLT_SHUTTLE_SHARE := 0.15

# ------------------------------------------------------------------ time of day

const ARR_TIME_NAMES: Array[String] = [
	"Morning: low warm sun, pink snow",
	"Midday: high sun, bright snow",
	"Golden hour: long shadows, orange light",
	"Blue dusk: the last light, lamps lit",
	"Now: the time on this computer's clock",
]
## The entry of ARR_TIME_NAMES that follows the device's clock.
const INT_TIME_CLOCK := 4
## Hour of the day (0 to 24) each preset in ARR_TIMES stands for, used when time passes
## (bolRealTime) and to place the presets on the day for the clock.
const ARR_TIME_HOURS: Array[float] = [8.5, 12.5, 17.0, 19.0]
## Sun angle (pitch, yaw in degrees), colour and energy; fog colour; ambient energy and
## exposure; sky colours (the sky_clouds shader's zenith, horizon, ground, lit and shaded
## cloud colours); how lit the windows of buildings are ("lights", 0 by day to 1 at night).
const ARR_TIMES: Array[Dictionary] = [
	{"sun": Vector3(-26.0, 105.0, 0.0), "colour": Color(1.0, 0.88, 0.72), "energy": 1.25,
		"fog": Color(0.88, 0.88, 0.92), "ambient": 1.0, "exposure": 1.05,
		"zenith": Color(0.34, 0.5, 0.74), "horizon": Color(0.95, 0.88, 0.84), "ground": Color(0.58, 0.6, 0.66),
		"cloud_lit": Color(1.0, 0.9, 0.84), "cloud_shade": Color(0.56, 0.56, 0.68), "lights": 0.0},
	{"sun": Vector3(-52.0, 40.0, 0.0), "colour": Color(1.0, 0.97, 0.92), "energy": 1.3,
		"fog": Color(0.76, 0.84, 0.93), "ambient": 1.0, "exposure": 1.0,
		"zenith": Color(0.25, 0.44, 0.74), "horizon": Color(0.74, 0.82, 0.9), "ground": Color(0.55, 0.6, 0.66),
		"cloud_lit": Color(1.0, 0.99, 0.97), "cloud_shade": Color(0.55, 0.6, 0.7), "lights": 0.0},
	{"sun": Vector3(-9.0, -110.0, 0.0), "colour": Color(1.0, 0.66, 0.38), "energy": 1.15,
		"fog": Color(0.95, 0.78, 0.64), "ambient": 0.85, "exposure": 1.0,
		"zenith": Color(0.3, 0.4, 0.66), "horizon": Color(1.0, 0.76, 0.55), "ground": Color(0.5, 0.46, 0.46),
		"cloud_lit": Color(1.0, 0.78, 0.55), "cloud_shade": Color(0.5, 0.45, 0.55), "lights": 0.35},
	{"sun": Vector3(-5.0, -140.0, 0.0), "colour": Color(0.85, 0.62, 0.78), "energy": 0.45,
		"fog": Color(0.36, 0.4, 0.55), "ambient": 0.6, "exposure": 1.15,
		"zenith": Color(0.08, 0.12, 0.3), "horizon": Color(0.55, 0.46, 0.62), "ground": Color(0.18, 0.2, 0.28),
		"cloud_lit": Color(0.8, 0.62, 0.72), "cloud_shade": Color(0.2, 0.22, 0.34), "lights": 1.0},
]
## Night (for the clock and time passing): a cool moonlit light from high up, dark blue sky.
const DIC_NIGHT: Dictionary = {"sun": Vector3(-35.0, 160.0, 0.0), "colour": Color(0.62, 0.7, 0.95), "energy": 0.22,
		"fog": Color(0.12, 0.15, 0.24), "ambient": 0.4, "exposure": 1.3,
		"zenith": Color(0.02, 0.035, 0.09), "horizon": Color(0.1, 0.13, 0.24), "ground": Color(0.05, 0.06, 0.1),
		"cloud_lit": Color(0.28, 0.31, 0.43), "cloud_shade": Color(0.08, 0.09, 0.15), "lights": 1.0}
## Before sunrise: the dusk colours with the sun low in the east.
const DIC_DAWN_SUN := Vector3(-5.0, 120.0, 0.0)

# ------------------------------------------------------------------ options card

const ARR_SMOKE_NAMES: Array[String] = ["Off", "Light", "Full"]
const ARR_SMOKE_AMOUNT: Array[float] = [0.0, 0.5, 1.0]
## What falls from the sky (Weather).
const ARR_WEATHER_NAMES: Array[String] = ["Off", "Light", "Full"]
const ARR_WEATHER_AMOUNT: Array[float] = [0.0, 0.5, 1.0]
const ARR_CAMERA_NAMES: Array[String] = ["Close", "Normal", "Far"]
const ARR_CAMERA_DISTANCE: Array[float] = [18.0, 28.0, 50.0] # m behind the last car.
const ARR_DETAIL_NAMES: Array[String] = ["Low: shorter view, faster", "Normal", "High: further view"]
## NoiseTerrain.view_cells for each (4 km apiece). The valley sides hide nearly everything past 4
## from the train; at 2 the skyline visibly shrinks, so Low stays at 3 (the web build's limit too).
const ARR_DETAIL_VIEW_CELLS: Array[int] = [3, 4, 6]
## The music's lead instruments (RideMusic), in its order.
const ARR_INSTRUMENT_NAMES: Array[String] = ["Felt piano", "Electric piano", "Soft marimba", "Breathy flute", "Music box"]
## Audio buses made in code (besides Master), each sending to Master.
const ARR_BUSES: Array[String] = ["Music"]

# ------------------------------------------------------------------ values

static var intWorldSeed: int = 3
static var intMountainType: int = 1
static var intTimeOfDay: int = INT_TIME_CLOCK
## Time passes during the ride at the real rate (an hour of the day takes an hour), from
## the time of day picked (or the clock).
static var bolRealTime: bool = true
static var intSmoke: int = 2
static var intWeather: int = 2
static var intCameraDistance: int = 1
static var intDetail: int = 1
static var bolShowReadout: bool = false
static var bolFullscreen: bool = false
## Volume of each bus, 0 to 1 (0 mutes it).
static var dicVolume: Dictionary = {"Master": 0.9, "Music": 0.6}
## The music's lead instrument (ARR_INSTRUMENT_NAMES), or -1: each seed picks its own.
static var intMusicInstrument: int = -1
## Plays the arrival scene at each station call (passengers off and on, the guard's whistle).
static var bolArrivalScene: bool = true
## The station scene's "Return to engine": once everyone is aboard the view goes back to the train by
## itself. Off: it stays on the station until the player continues (ArrivalScene).
static var bolReturnToDriving: bool = false
## The ride in hand (or being picked) is a free ride, not the career: the whole train from the start,
## no points or upgrades (Career). Each has its own save (SaveGame).
static var bolFreeRide: bool = false
## Set by the title screen's Continue (and R in the ride): the main scene carries on from
## the saved journey (SaveGame) instead of starting a new one. Not saved; cleared when used.
static var bolContinue: bool = false

## How lit the windows are now, 0 by day to 1 at night (set by apply_time(), which also sets
## the shaders' global night_lights), and the hour of the day shown (set by the main scene;
## the clock towers show it).
static var fltNightLights: float = 0.0
static var fltHourShown: float = 12.5

## The season of the ride (or of the title screen's view). The headless tools stay in winter.
static var enmSeason := Seasons.Season.WINTER
## The season of the last journey started, or -1 before the first.
static var intLastSeason: int = -1
## The season picked for the next new journey, or -1: one on from the last journey's. Not saved.
static var intSeasonPick: int = -1
## How grey the sky is, 0 to 1 (set by Weather; used the next time apply_time() is called).
static var fltOvercast: float = 0.0

static var _bolSetUp := false


## Loads the saved choices once and applies the window ones. Safe to call again.
static func setup() -> void:
	if _bolSetUp:
		return
	_bolSetUp = true
	load_settings()
	_make_buses()
	apply()


## Applies what takes effect at once (volumes, fullscreen).
static func apply() -> void:
	for strBus: String in dicVolume:
		var intBus := AudioServer.get_bus_index(strBus)
		if intBus >= 0:
			var fltVolume := float(dicVolume[strBus])
			AudioServer.set_bus_volume_db(intBus, linear_to_db(maxf(fltVolume, 0.0001)))
			AudioServer.set_bus_mute(intBus, fltVolume <= 0.001)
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
	cfgFile.set_value("world", "daylight", intTimeOfDay)
	cfgFile.set_value("world", "time_passes", bolRealTime)
	cfgFile.set_value("world", "last_season", intLastSeason)
	cfgFile.set_value("world", "free_ride", bolFreeRide)
	cfgFile.set_value("options", "smoke", intSmoke)
	cfgFile.set_value("options", "weather", intWeather)
	cfgFile.set_value("options", "camera_distance", intCameraDistance)
	cfgFile.set_value("options", "detail", intDetail)
	cfgFile.set_value("options", "show_frame_rate", bolShowReadout)
	cfgFile.set_value("options", "fullscreen", bolFullscreen)
	cfgFile.set_value("options", "arrival_scene", bolArrivalScene)
	cfgFile.set_value("options", "return_to_driving", bolReturnToDriving)
	for strBus: String in dicVolume:
		cfgFile.set_value("volume", strBus, dicVolume[strBus])
	cfgFile.set_value("audio", "instrument", intMusicInstrument)
	var intErr := cfgFile.save(STR_PATH)
	if intErr != OK:
		push_warning("GameSettings: could not save %s (%s)" % [STR_PATH, error_string(intErr)])


static func load_settings() -> void:
	var cfgFile := ConfigFile.new()
	if cfgFile.load(STR_PATH) != OK:
		return
	intWorldSeed = int(cfgFile.get_value("world", "seed", intWorldSeed))
	intMountainType = clampi(int(cfgFile.get_value("world", "mountains", intMountainType)), 0, ARR_MOUNTAINS.size() - 1)
	# (Were "time_of_day" and "real_time", midday to begin with: new names, so older settings start
	# by following the clock too.)
	intTimeOfDay = clampi(int(cfgFile.get_value("world", "daylight", intTimeOfDay)), 0, ARR_TIME_NAMES.size() - 1)
	bolRealTime = bool(cfgFile.get_value("world", "time_passes", bolRealTime))
	intLastSeason = clampi(int(cfgFile.get_value("world", "last_season", -1)), -1, Seasons.ARR_NAMES.size() - 1)
	bolFreeRide = bool(cfgFile.get_value("world", "free_ride", bolFreeRide))
	intSmoke = clampi(int(cfgFile.get_value("options", "smoke", intSmoke)), 0, ARR_SMOKE_NAMES.size() - 1)
	intWeather = clampi(int(cfgFile.get_value("options", "weather", intWeather)), 0, ARR_WEATHER_NAMES.size() - 1)
	intCameraDistance = clampi(int(cfgFile.get_value("options", "camera_distance", intCameraDistance)), 0, ARR_CAMERA_NAMES.size() - 1)
	intDetail = clampi(int(cfgFile.get_value("options", "detail", intDetail)), 0, ARR_DETAIL_NAMES.size() - 1)
	# (Was "show_readout", on to begin with: a new name, so older settings start with it off too.)
	bolShowReadout = bool(cfgFile.get_value("options", "show_frame_rate", bolShowReadout))
	bolFullscreen = bool(cfgFile.get_value("options", "fullscreen", bolFullscreen))
	bolArrivalScene = bool(cfgFile.get_value("options", "arrival_scene", bolArrivalScene))
	bolReturnToDriving = bool(cfgFile.get_value("options", "return_to_driving", bolReturnToDriving))
	for strBus: String in dicVolume:
		dicVolume[strBus] = clampf(float(cfgFile.get_value("volume", strBus, dicVolume[strBus])), 0.0, 1.0)
	intMusicInstrument = clampi(int(cfgFile.get_value("audio", "instrument", intMusicInstrument)), -1, ARR_INSTRUMENT_NAMES.size() - 1)


## Makes the buses in ARR_BUSES once (no bus layout file needed). Music gets a low-pass
## (effect 0, wide open; RideMusic closes it for tunnels and the pause menu) and a big, soft
## reverb.
static func _make_buses() -> void:
	for strBus: String in ARR_BUSES:
		if AudioServer.get_bus_index(strBus) >= 0:
			continue
		AudioServer.add_bus()
		var intBus := AudioServer.bus_count - 1
		AudioServer.set_bus_name(intBus, strBus)
		AudioServer.set_bus_send(intBus, "Master")
		if strBus == "Music":
			var fxLowpass := AudioEffectLowPassFilter.new()
			fxLowpass.cutoff_hz = 20000.0
			AudioServer.add_bus_effect(intBus, fxLowpass)
			var fxReverb := AudioEffectReverb.new()
			fxReverb.room_size = 0.9
			fxReverb.damping = 0.35
			fxReverb.wet = 0.5
			fxReverb.dry = 0.75
			fxReverb.spread = 1.0
			AudioServer.add_bus_effect(intBus, fxReverb)


## Sets world settings up for the chosen seed and type of mountains, before they are
## prepared. Pass a copy (duplicate()) so game/mountains.tres itself is never changed.
static func configure_world(resSettings: SnowMountainSettings, intSeed: int = intWorldSeed, intType: int = intMountainType) -> void:
	resSettings.seed = intSeed
	resSettings.enmSeason = enmSeason
	var dicPreset: Dictionary = ARR_MOUNTAINS[clampi(intType, 0, ARR_MOUNTAINS.size() - 1)]
	for strKey: String in dicPreset:
		if strKey in resSettings:
			resSettings.set(strKey, dicPreset[strKey])


## The season a new journey would be in: the one outside for the very first, then one on from the
## last journey's, unless one was picked.
static func next_season() -> Seasons.Season:
	if intSeasonPick >= 0:
		return Seasons.to_season(intSeasonPick)
	return Seasons.from_date() if intLastSeason < 0 else Seasons.to_season(intLastSeason + 1)


## A new journey sets off: the season moves on, and is kept when bolKeep.
static func start_season(bolKeep: bool) -> void:
	enmSeason = next_season()
	intSeasonPick = -1
	if bolKeep:
		intLastSeason = enmSeason
		save_settings()


## A saved journey carries on in its own season (one from before there were seasons takes the
## one outside).
static func continue_season(dicSave: Dictionary) -> void:
	enmSeason = season_of(dicSave)
	intLastSeason = enmSeason


static func season_of(dicSave: Dictionary) -> Seasons.Season:
	return Seasons.to_season(int(dicSave.season)) if dicSave.has("season") else Seasons.from_date()


## The kind of line a seed gives: mostly endless, some short valley lines, a few round a lake.
static func line_shape(intSeed: int = intWorldSeed) -> RailLine.Shape:
	var rngShape := RandomNumberGenerator.new()
	rngShape.seed = hash(Vector2i(intSeed, 9901))
	var fltPick := rngShape.randf()
	if fltPick < FLT_LAKE_SHARE:
		return RailLine.Shape.LAKE_LOOP
	if fltPick < FLT_LAKE_SHARE + FLT_SHUTTLE_SHARE:
		return RailLine.Shape.SHUTTLE
	return RailLine.Shape.ENDLESS


## How hard the route planner keeps to the valley floors for a type of mountains.
static func planner_valley_cost(intType: int = intMountainType) -> float:
	return float(ARR_MOUNTAINS[clampi(intType, 0, ARR_MOUNTAINS.size() - 1)].get("planner_valley_cost", 4.0))


## Hands the seed and the planner's valley preference to the Railway (before it starts).
static func configure_railway(nodRailway: Railway) -> void:
	nodRailway.intSeed = intWorldSeed
	nodRailway.fltValleyCost = planner_valley_cost()


## Everything for one time of day: an ARR_TIMES preset, or for INT_TIME_CLOCK the look for
## the clock's time now.
static func time_values(intWhich: int = intTimeOfDay) -> Dictionary:
	if intWhich == INT_TIME_CLOCK:
		return time_at_hour(clock_hour())
	return ARR_TIMES[clampi(intWhich, 0, ARR_TIMES.size() - 1)].duplicate()


## The hour on the clock (0 to 24) a time of day starts at: when the preset's light comes in this
## season, or the clock's now.
static func start_hour(intWhich: int = intTimeOfDay) -> float:
	if intWhich == INT_TIME_CLOCK:
		return clock_hour()
	return clock_of_look(ARR_TIME_HOURS[clampi(intWhich, 0, ARR_TIME_HOURS.size() - 1)])


## The device's local time of day in hours (0 to 24).
static func clock_hour() -> float:
	var dicNow := Time.get_time_dict_from_system()
	return float(dicNow.hour) + float(dicNow.minute) / 60.0 + float(dicNow.second) / 3600.0


## The hours the season's day is pinned at: [on the clock, in ARR_TIME_HOURS' own day (sunrise at
## 7, sunset at 19)].
static func _day_pins() -> Array[PackedFloat64Array]:
	var dicSeason := Seasons.look(enmSeason)
	var fltRise := float(dicSeason.sunrise)
	var fltSet := float(dicSeason.sunset)
	return [PackedFloat64Array([1.0, fltRise - 1.5, fltRise, (fltRise + fltSet) * 0.5, fltSet - 1.6, fltSet, fltSet + 2.0, 25.0]),
		PackedFloat64Array([1.0, 5.5, 7.0, 12.5, 17.0, 19.0, 21.5, 25.0])]


static func _between_pins(fltHour: float, arrFrom: PackedFloat64Array, arrTo: PackedFloat64Array) -> float:
	var fltH := fposmod(fltHour, 24.0)
	if fltH < 1.0:
		fltH += 24.0
	for intI: int in arrFrom.size() - 1:
		if fltH <= arrFrom[intI + 1]:
			return fposmod(remap(fltH, arrFrom[intI], arrFrom[intI + 1], arrTo[intI], arrTo[intI + 1]), 24.0)
	return fposmod(fltH, 24.0)


## An hour on the clock -> the hour of ARR_TIME_HOURS' day that looks like it in this season.
static func look_of_clock(fltHour: float) -> float:
	var arrPins := _day_pins()
	return _between_pins(fltHour, arrPins[0], arrPins[1])


## And back.
static func clock_of_look(fltLook: float) -> float:
	var arrPins := _day_pins()
	return _between_pins(fltLook, arrPins[1], arrPins[0])


## The look for any hour on the clock (0 to 24) in this season: a day as long as the season's,
## with the sun climbing as high.
static func time_at_hour(fltHour: float) -> Dictionary:
	var fltLook := look_of_clock(fltHour)
	var dicOut := time_of_look(fltLook)
	if fltLook > 7.0 and fltLook < 19.0:
		var vc3Sun: Vector3 = dicOut.sun
		# (Not the low sun by dawn and dusk, so it still meets the horizon.)
		vc3Sun.x *= lerpf(1.0, float(Seasons.look(enmSeason).sun_height), smoothstep(8.0, 26.0, -vc3Sun.x))
		dicOut["sun"] = vc3Sun
	return dicOut


## The look for an hour of ARR_TIME_HOURS' day, blended between night, dawn and the four presets
## (exactly a preset at its hour). The sun swings east, south, west.
static func time_of_look(fltHour: float) -> Dictionary:
	var dicDawn: Dictionary = ARR_TIMES[3].duplicate()
	dicDawn["sun"] = DIC_DAWN_SUN
	var dicNightLate: Dictionary = DIC_NIGHT.duplicate()
	dicNightLate["sun"] = DIC_NIGHT.sun - Vector3(0.0, 360.0, 0.0) # Unwrapped, so the sun keeps going round.
	var dicLateDusk: Dictionary = DIC_NIGHT.duplicate()
	dicLateDusk["sun"] = Vector3(-35.0, -160.0, 0.0)
	# Hours from 1 (deep night) round to 25 (the same night a day later).
	var arrHours: Array[float] = [1.0, 5.5, 7.0, ARR_TIME_HOURS[0], ARR_TIME_HOURS[1], ARR_TIME_HOURS[2], ARR_TIME_HOURS[3], 21.5, 25.0]
	var arrLooks: Array[Dictionary] = [DIC_NIGHT, DIC_NIGHT, dicDawn, ARR_TIMES[0], ARR_TIMES[1], ARR_TIMES[2], ARR_TIMES[3], dicLateDusk, dicNightLate]
	var fltH := fposmod(fltHour, 24.0)
	if fltH < 1.0:
		fltH += 24.0
	for intI: int in arrHours.size() - 1:
		if fltH <= arrHours[intI + 1]:
			var fltF := inverse_lerp(arrHours[intI], arrHours[intI + 1], fltH)
			return blend_times(arrLooks[intI], arrLooks[intI + 1], smoothstep(0.0, 1.0, fltF))
	return DIC_NIGHT.duplicate()


## A mix of two time_values(), fltF from 0 (dicA) to 1 (dicB).
static func blend_times(dicA: Dictionary, dicB: Dictionary, fltF: float) -> Dictionary:
	var dicOut := {}
	for strKey: String in dicB:
		dicOut[strKey] = lerp(dicA[strKey], dicB[strKey], fltF)
	return dicOut


## Sets the windows' night lights, the sun's angle, colour and energy, and the Environment's fog colour, ambient
## energy, exposure and sky colours for time_values(). Everything else on them stays as set
## in the editor. Either may be null. Under an overcast sky (fltOvercast) the sun is dimmer and
## the sky and haze grey.
static func apply_time(dicTime: Dictionary, nodSun: DirectionalLight3D, envWorld: Environment) -> void:
	fltNightLights = float(dicTime.get("lights", 0.0))
	RenderingServer.global_shader_parameter_set("night_lights", fltNightLights)
	if fltOvercast > 0.0:
		dicTime = _under_cloud(dicTime, fltOvercast)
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


## time_values() with the sky greyed over, fltGrey 0 to 1.
static func _under_cloud(dicTime: Dictionary, fltGrey: float) -> Dictionary:
	var dicOut := dicTime.duplicate()
	dicOut["energy"] = float(dicTime.energy) * (1.0 - 0.65 * fltGrey)
	for strKey: String in ["zenith", "horizon", "fog", "cloud_lit", "cloud_shade"]:
		var colWas: Color = dicTime[strKey]
		var fltLight := colWas.get_luminance() * 0.85
		dicOut[strKey] = colWas.lerp(Color(fltLight * 0.96, fltLight, fltLight * 1.06), fltGrey * 0.8)
	return dicOut
