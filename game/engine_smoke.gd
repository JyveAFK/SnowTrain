class_name EngineSmoke
extends GPUParticles3D
## Soft puffs of smoke and steam from the loco's chimney. They are left behind in the world
## as the train moves, so they trail back over the carriages and drift off on the breeze.
## Reacts to the driving: a lazy white wisp when standing or coasting, grey puffs in time
## with the wheels (four chuffs a turn of the driving wheels) when working, more and
## faster the harder the lever is pushed, blending into a steady plume at speed.
## The Smoke option (GameSettings.intSmoke) thins it or turns it off.
## When the camera is behind the train (the chase view, the rear view, or flying back
## there) the puffs fade out early, so the trail doesn't hide the line ahead.
##
## Drop it in: a GPUParticles3D under the loco at the top of the chimney with this script
## (game/loco.tscn has one, "Smoke"). It finds the Train above it by itself; with no Train
## (the title screen) it puffs as if working at `fltWorkWithoutTrain`. Everything it needs
## (process and draw materials) is made in code unless you set your own.
##
## In a web build a CPUParticles3D child ("Puffs") makes the same puffs instead: the graphics card's way needs
## two shaders that took 12 s each to prepare in Firefox on Windows, with the page standing still. It has no
## turbulence, which also holds the puffs back, so they are slowed another way there (FLT_HOLD).

## Let the processor move the puffs (web builds). Set it before the smoke is ready.
static var bolOnProcessor: bool = OS.has_feature("web")
## How hard its puffs are slowed as they set out, for each m/s they left with (1/s), easing off to nothing
## over FLT_HOLD_LIFE of their life: about as high and as far as the others get.
const FLT_HOLD := 0.85
const FLT_HOLD_LIFE := 0.3

@export_group("Look")
## Most puffs alive at once.
@export var intMaxPuffs: int = 260
## Seconds a puff lasts.
@export var fltPuffLife: float = 8.0
## Puff size as it leaves the chimney, and how many times bigger it grows (m).
@export var fltPuffSize: float = 1.8
@export var fltPuffGrowth: float = 4.0
## Colour when idling (mostly steam) and when working hard (smoke).
@export var colIdle: Color = Color(0.96, 0.96, 0.98, 0.75)
@export var colWorking: Color = Color(0.55, 0.55, 0.58, 0.9)
## Steady breeze the puffs drift on (m/s², world).
@export var vc3Breeze: Vector3 = Vector3(0.5, 0.0, 0.25)

@export_group("Driving")
## Share of the puffs sent up when idling (0 to 1).
@export_range(0.0, 1.0) var fltIdleAmount: float = 0.18
## Speed puffs leave the chimney idling and at full power (m/s).
@export var fltIdleSpeed: float = 1.3
@export var fltWorkingSpeed: float = 6.5
## Radius of the driving wheels (m), for the chuff beat.
@export var fltDriverRadius: float = 0.75
## Chuffs per second above which the beat blurs into a steady plume.
@export var fltBlurChuffs: float = 7.0
## How hard the engine works when there is no Train (title screen), 0 to 1, and how fast
## it pretends to go (m/s) for the beat.
@export_range(0.0, 1.0) var fltWorkWithoutTrain: float = 0.0
@export var fltSpeedWithoutTrain: float = 0.0

@export_group("Camera behind the train")
## Share of a puff's life it lasts while the camera is right behind the train (0 to 1).
@export_range(0.05, 1.0) var fltBehindLife: float = 0.22
## Beyond this distance (m) from the loco the camera never counts as behind.
@export var fltBehindRange: float = 400.0
## How quickly the fade follows the camera moving behind or away (per second).
@export var fltBehindRate: float = 3.0

var _nodTrain: Train
var _matProcess: ParticleProcessMaterial
var _nodPuffs: CPUParticles3D # The puffs when bolOnProcessor; this node then draws nothing.
var _fltOwed := 0.0 # For it: the share of a puff due (it has no amount_ratio).
var _fltPhase := 0.0 # Chuff beat, in chuffs.
var _grdFade: Gradient # The puffs' fade over their life (made here), squeezed when the camera is behind.
var _fltBehind := 0.0 # 0: camera not behind the train, 1: right behind it (eased).
var _fltLifeShown := 1.0 # The share of life the fade gradient is set for now.


func _ready() -> void:
	GameSettings.setup()
	local_coords = false # Puffs stay where they were let go, so they trail behind.
	amount = intMaxPuffs
	lifetime = fltPuffLife
	preprocess = 2.0
	fixed_fps = 0
	draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Room for puffs left well behind a moving train (local box, the node is on the loco).
	visibility_aabb = AABB(Vector3(-250.0, -30.0, -250.0), Vector3(500.0, 150.0, 500.0))
	if process_material == null:
		process_material = _make_process_material()
	_matProcess = process_material as ParticleProcessMaterial
	if draw_pass_1 == null:
		draw_pass_1 = _make_puff_mesh()
	if bolOnProcessor:
		_make_puffs()
	var nodUp := get_parent()
	while nodUp != null and not (nodUp is Train):
		nodUp = nodUp.get_parent()
	_nodTrain = nodUp as Train


func _process(fltDelta: float) -> void:
	var fltAmount: float = GameSettings.ARR_SMOKE_AMOUNT[GameSettings.intSmoke]
	emitting = fltAmount > 0.0 and _nodPuffs == null
	if fltAmount <= 0.0 or _matProcess == null:
		if _nodPuffs != null:
			_nodPuffs.emitting = false
		return
	var fltWork := fltWorkWithoutTrain
	var fltSpeed := fltSpeedWithoutTrain
	if _nodTrain != null:
		fltWork = _nodTrain.objDrive.fltPowerNow
		fltSpeed = _nodTrain.objDrive.fltSpeed
	# Four chuffs per turn of the driving wheels.
	var fltChuffRate := fltSpeed / (TAU * fltDriverRadius) * 4.0
	_fltPhase = fposmod(_fltPhase + fltChuffRate * fltDelta, 1.0)
	var fltPulse := pow(0.5 + 0.5 * cos(TAU * _fltPhase), 6.0) # A short burst each chuff.
	# The beat shows while working, and blurs into a steady plume as the chuffs get quick.
	var fltBeat := fltWork * clampf(1.0 - fltChuffRate / fltBlurChuffs, 0.0, 1.0) * clampf(fltChuffRate * 2.0, 0.0, 1.0)
	var fltRate := lerpf(fltIdleAmount, 1.0, fltWork)
	fltRate *= lerpf(1.0, 0.1 + 1.8 * fltPulse, fltBeat)
	var fltShare := clampf(fltRate * fltAmount, 0.0, 1.0)
	var fltOut := lerpf(fltIdleSpeed, fltWorkingSpeed, fltWork) * (1.0 + fltPulse * fltBeat * 0.8)
	var colNow := colIdle.lerp(colWorking, fltWork)
	if _nodPuffs == null:
		amount_ratio = fltShare
		_matProcess.initial_velocity_min = fltOut * 0.8
		_matProcess.initial_velocity_max = fltOut * 1.2
		_matProcess.color = colNow
	else:
		# Puffs due in this frame come out or not: over a few frames that makes the share.
		_fltOwed += fltShare
		_nodPuffs.emitting = _fltOwed >= 1.0
		if _nodPuffs.emitting:
			_fltOwed -= 1.0
		_nodPuffs.initial_velocity_min = fltOut * 0.8
		_nodPuffs.initial_velocity_max = fltOut * 1.2
		_nodPuffs.damping_min = fltOut * FLT_HOLD * 0.8
		_nodPuffs.damping_max = fltOut * FLT_HOLD * 1.1
		_nodPuffs.color = colNow
	_fade_behind(fltDelta)


## The same puffs, moved by the processor. This node lets go of its own, so their shaders are never made.
func _make_puffs() -> void:
	draw_order = GPUParticles3D.DRAW_ORDER_INDEX # (The other kind numbers these differently.)
	_nodPuffs = CPUParticles3D.new()
	_nodPuffs.name = "Puffs"
	_nodPuffs.convert_from_particles(self)
	# Never sorted by depth: on a moving train Godot 4.8 then gives puffs each other's colours and fades, and they
	# flicker and fade as the view turns.
	_nodPuffs.draw_order = CPUParticles3D.DRAW_ORDER_INDEX
	_nodPuffs.preprocess = 0.0 # (It would let out every puff, whatever the share.)
	_nodPuffs.gravity = Vector3(0.0, 0.12, 0.0) + vc3Breeze * 0.2 # (Nothing holds these back later on.)
	_nodPuffs.spread = 14.0
	var crvHold := Curve.new()
	crvHold.add_point(Vector2(0.0, 1.0), 0.0, -1.0 / FLT_HOLD_LIFE)
	crvHold.add_point(Vector2(FLT_HOLD_LIFE, 0.0), -1.0 / FLT_HOLD_LIFE, 0.0)
	crvHold.add_point(Vector2(1.0, 0.0))
	_nodPuffs.damping_curve = crvHold
	_nodPuffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitting = false
	process_material = null
	draw_pass_1 = null
	add_child(_nodPuffs)


## Squeezes the puffs' fade into a shorter life while the camera is behind the train, so
## puffs already in the air fade too.
func _fade_behind(fltDelta: float) -> void:
	if _grdFade == null or _nodTrain == null:
		return
	var fltWant := 0.0
	var camNow := get_viewport().get_camera_3d()
	if camNow != null:
		var vc3To := camNow.global_position - global_position
		var fltAway := vc3To.length()
		if fltAway < fltBehindRange and fltAway > 0.01:
			# The way the train is going (smoke trails the other way).
			var vc3Going := _nodTrain.get_forward() * float(_nodTrain.get_direction())
			var vc3Flat := Vector3(vc3To.x, 0.0, vc3To.z).normalized()
			var vc3GoFlat := Vector3(vc3Going.x, 0.0, vc3Going.z).normalized()
			fltWant = smoothstep(0.0, 0.5, -vc3Flat.dot(vc3GoFlat)) * (1.0 - smoothstep(fltBehindRange * 0.6, fltBehindRange, fltAway))
	_fltBehind = move_toward(_fltBehind, fltWant, fltBehindRate * fltDelta)
	var fltLife := lerpf(1.0, fltBehindLife, _fltBehind)
	if absf(fltLife - _fltLifeShown) < 0.02:
		return
	_fltLifeShown = fltLife
	_set_fade(fltLife)


## The fade over a puff's life: in quickly, thinning, gone at fltLife (share of the life).
func _set_fade(fltLife: float) -> void:
	_grdFade.offsets = PackedFloat32Array([0.0, 0.06 * minf(fltLife * 2.0, 1.0), 0.5 * fltLife, fltLife, 1.0])
	_grdFade.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 1.0),
			Color(0.97, 0.97, 0.98, 0.75), Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 0.0)])


func _make_process_material() -> ParticleProcessMaterial:
	var matNew := ParticleProcessMaterial.new()
	matNew.direction = Vector3.UP
	matNew.spread = 10.0
	matNew.initial_velocity_min = fltIdleSpeed * 0.8
	matNew.initial_velocity_max = fltIdleSpeed * 1.2
	matNew.gravity = Vector3(0.0, 1.0, 0.0) + vc3Breeze # Warm smoke rises, then drifts.
	matNew.damping_min = 0.6
	matNew.damping_max = 1.0
	matNew.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	matNew.emission_sphere_radius = 0.2
	matNew.angle_min = -180.0
	matNew.angle_max = 180.0
	matNew.angular_velocity_min = -20.0
	matNew.angular_velocity_max = 20.0
	# The curve runs 0 to 1 (the full grown size), so scale_min / max are the grown size.
	matNew.scale_min = fltPuffSize * fltPuffGrowth * 0.8
	matNew.scale_max = fltPuffSize * fltPuffGrowth * 1.2
	var crvGrow := Curve.new()
	crvGrow.add_point(Vector2(0.0, 0.6 / fltPuffGrowth))
	crvGrow.add_point(Vector2(0.25, 0.45))
	crvGrow.add_point(Vector2(1.0, 1.0))
	var texGrow := CurveTexture.new()
	texGrow.curve = crvGrow
	matNew.scale_curve = texGrow
	# Fades in quickly, thins out slowly.
	_grdFade = Gradient.new()
	_set_fade(1.0)
	var texFade := GradientTexture1D.new()
	texFade.gradient = _grdFade
	matNew.color_ramp = texFade
	matNew.color = colIdle
	matNew.turbulence_enabled = true
	matNew.turbulence_noise_strength = 0.6
	matNew.turbulence_noise_scale = 6.0
	matNew.turbulence_influence_min = 0.02
	matNew.turbulence_influence_max = 0.06
	return matNew


## A camera-facing quad with a soft round puff on it, lit by the sun so it takes the time
## of day's colour.
func _make_puff_mesh() -> QuadMesh:
	var texPuff := GradientTexture2D.new()
	texPuff.fill = GradientTexture2D.FILL_RADIAL
	texPuff.fill_from = Vector2(0.5, 0.5)
	texPuff.fill_to = Vector2(0.5, 0.0)
	texPuff.width = 64
	texPuff.height = 64
	var grdPuff := Gradient.new()
	grdPuff.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	grdPuff.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	grdPuff.add_point(0.45, Color(1.0, 1.0, 1.0, 0.8))
	grdPuff.add_point(0.75, Color(1.0, 1.0, 1.0, 0.3))
	texPuff.gradient = grdPuff
	var matPuff := StandardMaterial3D.new()
	matPuff.albedo_texture = texPuff
	matPuff.vertex_color_use_as_albedo = true
	matPuff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	matPuff.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	matPuff.billboard_keep_scale = true # Or the puffs never grow.
	matPuff.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	matPuff.disable_receive_shadows = true
	matPuff.roughness = 1.0
	matPuff.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	matPuff.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP # Soft, as light passes through.
	matPuff.proximity_fade_enabled = true
	matPuff.proximity_fade_distance = 1.5
	var mshQuad := QuadMesh.new()
	mshQuad.size = Vector2.ONE
	mshQuad.material = matPuff
	return mshQuad
