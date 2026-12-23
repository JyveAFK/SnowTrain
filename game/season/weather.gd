class_name Weather
extends Node3D
## What falls from the sky: snow in winter, blossom and showers in spring, a rare shower in
## summer, leaves and rain in autumn (Seasons.ARR_SEASONS). In good weather the season's own
## drifts down lightly; now and then bad weather comes over for a few minutes, the sky greys and
## the sun dims (GameSettings.fltOvercast), and it rains or snows. Above the drawn snow line
## rain falls as snow. Nothing falls in tunnels. The Weather option thins it or turns it off.
##
## Drop it in: a Node3D in the main scene with this script; point `nodTerrain`, `nodRailway` and
## `nodSky` at the scene's own nodes. On the title screen leave them empty: only the
## season's own falls there. It needs no Environment of its own.
##
## The falling itself is done by shaders/falling.gdshader; this only sets how much.

const VC3_BOX := Vector3(64.0, 40.0, 64.0) # m round the camera; x and z must divide 4096.
## Each kind: most at once, and falling.gdshader's uniforms.
const DIC_KINDS: Dictionary = {
	Seasons.Falling.SNOW: {"count": 6500, "drift": Vector3(0.7, -1.3, 0.35), "sway": 0.6, "size": Vector2(0.1, 0.1),
		"colour_a": Color(1.0, 1.0, 1.0), "colour_b": Color(0.92, 0.95, 1.0), "opacity": 0.9, "shape": 0},
	Seasons.Falling.RAIN: {"count": 5500, "drift": Vector3(0.9, -10.0, 0.4), "sway": 0.0, "size": Vector2(0.028, 0.8),
		"colour_a": Color(0.82, 0.87, 0.93), "colour_b": Color(0.7, 0.76, 0.84), "opacity": 0.5, "shape": 1},
	Seasons.Falling.LEAVES: {"count": 420, "drift": Vector3(1.3, -0.9, 0.6), "sway": 1.4, "size": Vector2(0.17, 0.27),
		"colour_a": Color(0.98, 0.78, 0.25), "colour_b": Color(0.6, 0.27, 0.1), "opacity": 1.0, "shape": 2},
	Seasons.Falling.PETALS: {"count": 1500, "drift": Vector3(1.0, -0.6, 0.45), "sway": 1.0, "size": Vector2(0.13, 0.17),
		"colour_a": Color(1.0, 0.85, 0.9), "colour_b": Color(1.0, 0.98, 0.96), "opacity": 1.0, "shape": 2},
}
## Seconds across one spell of weather (roughly), and over which it comes and goes.
const FLT_SPELL := 210.0
const FLT_EASE := 12.0
## How grey the sky goes in the worst of it (0 to 1), and how cloudy.
const FLT_MOST_OVERCAST := 0.75
const FLT_WET_CLOUDS := 0.68

@export var nodTerrain: NoiseTerrain
@export var nodRailway: Railway
@export var nodSky: NoiseTerrainSky
## -1: the weather comes and goes; 0 to 1 holds it there (0 fair, 1 the worst), for pictures.
@export_range(-1.0, 1.0) var fltHold: float = -1.0

## How bad the weather is now, 0 (fair) to 1.
var fltWet := 0.0

var _dicLayers := {} # Seasons.Falling -> MultiMeshInstance3D, made when first needed.
var _dicAmounts := {} # Seasons.Falling -> how much falls now, 0 to 1.
var _nseSpells := FastNoiseLite.new()
var _fltTime := 0.0
var _fltFairClouds := 0.0
var _fltCloudsShown := -1.0
var _vc3Eye := Vector3.INF
var _vc3Moving := Vector3.ZERO


func _ready() -> void:
	_nseSpells.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_nseSpells.frequency = 1.0 / FLT_SPELL
	_nseSpells.fractal_type = FastNoiseLite.FRACTAL_NONE
	_nseSpells.seed = randi() % 100000
	GameSettings.fltOvercast = 0.0
	if nodSky != null:
		_fltFairClouds = nodSky.cloud_coverage


func _exit_tree() -> void:
	GameSettings.fltOvercast = 0.0


func _process(fltDelta: float) -> void:
	var dicSeason := Seasons.look(GameSettings.enmSeason)
	var fltOption: float = GameSettings.ARR_WEATHER_AMOUNT[GameSettings.intWeather]
	_fltTime += fltDelta
	var fltWant := wetness_at(_fltTime, float(dicSeason.wet_share)) if nodRailway != null else 0.0
	if fltHold >= 0.0:
		fltWant = fltHold
	if fltOption <= 0.0:
		fltWant = 0.0
	fltWet = fltWant if fltHold >= 0.0 else move_toward(fltWet, fltWant, fltDelta / FLT_EASE)
	GameSettings.fltOvercast = fltWet * FLT_MOST_OVERCAST
	if nodSky != null:
		var fltClouds := lerpf(_fltFairClouds, maxf(_fltFairClouds, FLT_WET_CLOUDS), fltWet)
		if absf(fltClouds - _fltCloudsShown) > 0.01:
			_fltCloudsShown = fltClouds
			nodSky.cloud_coverage = fltClouds
	var camNow := get_viewport().get_camera_3d()
	if camNow == null:
		return
	_follow(camNow.global_position, fltDelta)
	var dicWant := falling_at(camNow.global_position, dicSeason)
	var fltOpen := fltOption
	if nodRailway != null and nodRailway.bolReady:
		fltOpen *= 1.0 - smoothstep(0.0, 0.3, nodRailway.camera_in_tunnel())
	for intKind: int in DIC_KINDS:
		var fltNow := float(dicWant.get(intKind, 0.0))
		if fltHold < 0.0 and _dicAmounts.has(intKind):
			fltNow = move_toward(float(_dicAmounts[intKind]), fltNow, fltDelta / FLT_EASE * 2.0)
		_dicAmounts[intKind] = fltNow
		_show_kind(intKind, fltNow * fltOpen)


## How bad the weather is at a time (s), 0 to 1, being over 0 for about fltShare of the time.
func wetness_at(fltSeconds: float, fltShare: float) -> float:
	# (Measured: this noise is over 0.67 - 1.335 * share for about that share of the time.)
	var fltStart := 0.67 - 1.335 * fltShare
	return smoothstep(fltStart - 0.05, fltStart + 0.35, _nseSpells.get_noise_1d(fltSeconds))


## What falls at a place in the scene in this weather: Seasons.Falling -> amount, 0 to 1.
func falling_at(vc3Scene: Vector3, dicSeason: Dictionary) -> Dictionary:
	var dicOut := {}
	if int(dicSeason.fair) != Seasons.Falling.NOTHING:
		# Leaves and petals thin out in the rain.
		dicOut[int(dicSeason.fair)] = float(dicSeason.fair_amount) * (1.0 - 0.6 * fltWet)
	var intWet := int(dicSeason.wet)
	if intWet == Seasons.Falling.RAIN and nodTerrain != null and nodTerrain.settings is SnowMountainSettings:
		var vc3World := nodTerrain.to_world(vc3Scene)
		if vc3World.y > (nodTerrain.settings as SnowMountainSettings).snow_line_at(vc3World.x, vc3World.z):
			intWet = Seasons.Falling.SNOW
	dicOut[intWet] = maxf(float(dicOut.get(intWet, 0.0)), fltWet)
	return dicOut


## The camera's speed slants the rain. Cuts and the floating origin's jumps don't count.
func _follow(vc3Eye: Vector3, fltDelta: float) -> void:
	if _vc3Eye.is_finite() and fltDelta > 0.0:
		var vc3Speed := (vc3Eye - _vc3Eye) / fltDelta
		if vc3Speed.length() < 60.0:
			_vc3Moving = _vc3Moving.lerp(vc3Speed, 1.0 - exp(-4.0 * fltDelta))
	_vc3Eye = vc3Eye
	if _dicLayers.has(Seasons.Falling.RAIN):
		var mmiRain := _dicLayers[Seasons.Falling.RAIN] as MultiMeshInstance3D
		(mmiRain.material_override as ShaderMaterial).set_shader_parameter("camera_velocity", _vc3Moving * 0.6)


func _show_kind(intKind: int, fltAmount: float) -> void:
	if not _dicLayers.has(intKind):
		if fltAmount <= 0.0:
			return
		_dicLayers[intKind] = _make_layer(DIC_KINDS[intKind])
	var mmiLayer := _dicLayers[intKind] as MultiMeshInstance3D
	mmiLayer.visible = fltAmount > 0.002
	mmiLayer.multimesh.visible_instance_count = ceili(float(mmiLayer.multimesh.instance_count) * clampf(fltAmount, 0.0, 1.0))


func _make_layer(dicKind: Dictionary) -> MultiMeshInstance3D:
	var matNew := ShaderMaterial.new()
	matNew.shader = preload("res://shaders/falling.gdshader")
	matNew.set_shader_parameter("box", VC3_BOX)
	for strKey: String in dicKind:
		if strKey != "count":
			matNew.set_shader_parameter(strKey, dicKind[strKey])
	var mmNew := MultiMesh.new()
	mmNew.transform_format = MultiMesh.TRANSFORM_3D
	mmNew.mesh = QuadMesh.new()
	mmNew.instance_count = int(dicKind.count)
	var rngPlace := RandomNumberGenerator.new()
	rngPlace.seed = 11
	for intI: int in mmNew.instance_count:
		mmNew.set_instance_transform(intI, Transform3D(Basis.IDENTITY, Vector3(rngPlace.randf(), rngPlace.randf(), rngPlace.randf()) * VC3_BOX))
	var mmiNew := MultiMeshInstance3D.new()
	mmiNew.multimesh = mmNew
	mmiNew.material_override = matNew
	mmiNew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmiNew.custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0) # Always round the camera.
	add_child(mmiNew)
	return mmiNew
