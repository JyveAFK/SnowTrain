class_name TrainLights
extends Node3D
## The train's lamps at night: a headlamp whose beam lights the track, a red lamp on the back of the last
## vehicle with a faint red light on the snow behind it, and embers glowing in the funnel, a little brighter the
## harder the engine works, which tint the lowest puffs of smoke. They come on with the windows (at dusk,
## GameSettings.fltNightLights).
##
## Going backwards the two lamps change places: the last vehicle has the headlamp and the engine the red one.
## The beam turns a little with the track ahead, so it stays on the rails in a curve.
##
## Where the lamps are: at a marker "HeadLamp" on the engine and "TailLamp" on a carriage (or van), in the
## placeholders or in your own model. On a model of yours without them, on the outside of its body in the middle:
## high up at the front of an engine, lower at the back of anything; and a small lamp is put there. A HeadLamp
## or TailLamp marker says there is a lamp in the model, so only its light is added. The embers are where the smoke comes from.
##
## Drop it in: nothing to add. The Train makes one for its cars, and so does the title screen (without a Train it
## faces forwards and glows as if standing).

const STR_HEAD := "HeadLamp"
const STR_TAIL := "TailLamp"
const COL_HEAD := Color(1.0, 0.85, 0.6)
const COL_TAIL := Color(1.0, 0.06, 0.03)
const COL_EMBER := Color(1.0, 0.24, 0.06)
const COL_DARK_GLASS := Color(0.16, 0.13, 0.12)
const FLT_BEAM := 24.0 # How bright the beam is.
const FLT_BEAM_RANGE := 110.0 # m
const FLT_BEAM_ANGLE := 22.0 # Degrees from its middle to its edge.
const FLT_AIM := 32.0 # m ahead of the lamp where the middle of the beam meets the rails.
const FLT_TURN_MOST := 0.45 # Radians the beam turns at most.
const FLT_RED := 1.6
const FLT_RED_RANGE := 8.0 # m
const FLT_RED_ANGLE := 58.0 # Degrees; it falls on the snow and rails behind, not on the vehicle itself.
const FLT_RED_DOWN := 0.75 # Radians
const FLT_EMBER_IDLE := 0.3
const FLT_EMBER_WORKING := 0.8
const FLT_EMBER_RANGE := 2.6
const FLT_LENS := 0.13 # m, radius.
const ARR_HEAD_UP: Array[float] = [0.72, 0.6, 0.5, 0.4, 0.3] # Share of the way up a body of yours that is tried for a lamp.
const ARR_TAIL_UP: Array[float] = [0.45, 0.4, 0.35, 0.3, 0.52]


## The lamp at one end of the train.
class Lamp:
	var bolFront := true # At the front of the engine.
	var nodPlace: Node3D # On the vehicle, looking outwards (-Z).
	var matLens: StandardMaterial3D
	var matHalo: StandardMaterial3D
	var lgtBeam: SpotLight3D
	var lgtRed: SpotLight3D


var _nodTrain: Train
var _arrLamps: Array[Lamp] = []
var _nodEmbers: Node3D
var _matEmbers: StandardMaterial3D
var _matEmberHalo: StandardMaterial3D
var _lgtEmbers: OmniLight3D
var _fltTime := 0.0
var _bolLit := true # (Until the first look at the time of day.)


## The lamps of a train's cars, the engine first; nodTrain tells which way it goes (or null).
static func make(nodParent: Node3D, arrCars: Array[TrainCar], nodTrain: Train) -> TrainLights:
	if arrCars.is_empty():
		return null
	var nodNew := TrainLights.new()
	nodNew.name = "Lights"
	nodNew._nodTrain = nodTrain
	nodParent.add_child(nodNew)
	nodNew._arrLamps = [_make_lamp(arrCars[0], true), _make_lamp(arrCars[-1], false)]
	nodNew._make_embers(arrCars[0])
	nodNew._show_lights()
	return nodNew


# ------------------------------------------------------------------ where they go

static func _make_lamp(objCar: TrainCar, bolFront: bool) -> Lamp:
	var objLamp := Lamp.new()
	objLamp.bolFront = bolFront
	objLamp.nodPlace = Node3D.new()
	objLamp.nodPlace.name = STR_HEAD if bolFront else STR_TAIL
	var nodMarker := _own_marker(objCar, objLamp.nodPlace.name)
	var vc3At := _in_car(objCar, nodMarker).origin if nodMarker != null else find_place(objCar, bolFront)
	objCar.add_child(objLamp.nodPlace)
	objLamp.nodPlace.transform = Transform3D(Basis.IDENTITY if bolFront else Basis(Vector3.UP, PI), vc3At)
	if nodMarker == null:
		objLamp.nodPlace.add_child(_make_case())
	objLamp.matLens = StandardMaterial3D.new()
	objLamp.matLens.roughness = 0.2
	var nodLens := MeshInstance3D.new()
	var mshLens := CylinderMesh.new()
	mshLens.top_radius = FLT_LENS
	mshLens.bottom_radius = FLT_LENS
	mshLens.height = 0.03
	mshLens.radial_segments = 20
	mshLens.material = objLamp.matLens
	nodLens.mesh = mshLens
	nodLens.rotation.x = PI * 0.5
	nodLens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	objLamp.nodPlace.add_child(nodLens)
	objLamp.matHalo = _add_halo(objLamp.nodPlace, Vector3(0.0, 0.0, -0.12), 1.1)
	objLamp.lgtBeam = SpotLight3D.new()
	objLamp.lgtBeam.light_color = COL_HEAD
	objLamp.lgtBeam.spot_range = FLT_BEAM_RANGE
	objLamp.lgtBeam.spot_angle = FLT_BEAM_ANGLE
	objLamp.lgtBeam.spot_angle_attenuation = 1.5 # (Soft at its edge.)
	objLamp.lgtBeam.spot_attenuation = 0.8
	objLamp.lgtBeam.light_specular = 0.3
	objLamp.lgtBeam.position = Vector3(0.0, 0.0, -0.1)
	objLamp.nodPlace.add_child(objLamp.lgtBeam)
	objLamp.lgtRed = SpotLight3D.new()
	objLamp.lgtRed.light_color = COL_TAIL
	objLamp.lgtRed.light_specular = 0.2
	objLamp.lgtRed.spot_range = FLT_RED_RANGE
	objLamp.lgtRed.spot_angle = FLT_RED_ANGLE
	objLamp.lgtRed.position = Vector3(0.0, 0.0, -0.1)
	objLamp.lgtRed.rotation.x = -FLT_RED_DOWN
	objLamp.nodPlace.add_child(objLamp.lgtRed)
	return objLamp


## A marker of the model that is shown: not the placeholder's when the model is yours.
static func _own_marker(objCar: TrainCar, strName: String) -> Node3D:
	if objCar.nodSlot != null and objCar.nodSlot.bolIsOverride:
		return objCar.nodSlot.nodModel.find_child(strName, true, false) as Node3D
	return objCar.get_marker(strName)


## Where a node is in its car.
static func _in_car(objCar: TrainCar, nodOf: Node3D) -> Transform3D:
	var trnCar := Transform3D.IDENTITY
	var nodUp: Node = nodOf
	while nodUp != objCar and nodUp is Node3D:
		trnCar = (nodUp as Node3D).transform * trnCar
		nodUp = nodUp.get_parent()
	return trnCar


## On the outside of a car's body, in the middle of its front (or back): where a line along the car first meets it.
static func find_place(objCar: TrainCar, bolFront: bool) -> Vector3:
	var fltWay := -1.0 if bolFront else 1.0
	var aabbAll := AABB()
	var arrBody: Array[Array] = [] # [TriangleMesh, where it is in the car]
	for nodChild: Node in objCar.find_children("*", "MeshInstance3D", true, false):
		var nodMesh := nodChild as MeshInstance3D
		if nodMesh.mesh == null or not nodMesh.visible or nodMesh.is_queued_for_deletion():
			continue
		var trnMesh := _in_car(objCar, nodMesh)
		var aabbMesh := trnMesh * nodMesh.get_aabb()
		aabbAll = aabbMesh if arrBody.is_empty() else aabbAll.merge(aabbMesh)
		arrBody.append([nodMesh, trnMesh, aabbMesh])
	if arrBody.is_empty():
		return Vector3(0.0, 2.0, fltWay * objCar.fltLength * 0.45)
	var fltEnd := aabbAll.position.z if bolFront else aabbAll.end.z
	for fltUp: float in (ARR_HEAD_UP if bolFront else ARR_TAIL_UP):
		var vc3From := Vector3(0.0, aabbAll.end.y * fltUp, fltEnd + fltWay)
		var fltFirst := INF
		for arrOne: Array in arrBody:
			var aabbMesh: AABB = arrOne[2]
			if aabbMesh.position.x > 0.0 or aabbMesh.end.x < 0.0 or aabbMesh.position.y > vc3From.y or aabbMesh.end.y < vc3From.y:
				continue
			var trnBack := (arrOne[1] as Transform3D).affine_inverse()
			var mshTriangles := (arrOne[0] as MeshInstance3D).mesh.generate_triangle_mesh()
			if mshTriangles == null:
				continue
			var dicHit := mshTriangles.intersect_ray(trnBack * vc3From, (trnBack.basis * Vector3(0.0, 0.0, -fltWay)).normalized())
			if not dicHit.is_empty():
				fltFirst = minf(fltFirst, absf(((arrOne[1] as Transform3D) * (dicHit.position as Vector3)).z - vc3From.z))
		# (Not where it's only met far in, like the front of a cab behind a low boiler.)
		if fltFirst < aabbAll.size.z * 0.3:
			return vc3From - Vector3(0.0, 0.0, fltWay * (fltFirst - 0.16))
	return Vector3(0.0, aabbAll.end.y * 0.4, fltEnd + fltWay * 0.16)


# ------------------------------------------------------------------ what they are made of

## A small black lamp behind the glass, for a car that has none.
static func _make_case() -> MeshInstance3D:
	var matCase := StandardMaterial3D.new()
	matCase.albedo_color = Color(0.06, 0.06, 0.07)
	matCase.roughness = 0.5
	var mshCase := BoxMesh.new()
	mshCase.size = Vector3(0.32, 0.36, 0.15)
	mshCase.material = matCase
	var nodCase := MeshInstance3D.new()
	nodCase.name = "Case"
	nodCase.mesh = mshCase
	nodCase.position = Vector3(0.0, 0.0, 0.085)
	return nodCase


static func _make_light(colLight: Color, fltRange: float) -> OmniLight3D:
	var lgtNew := OmniLight3D.new()
	lgtNew.light_color = colLight
	lgtNew.light_specular = 0.2
	lgtNew.omni_range = fltRange
	lgtNew.distance_fade_enabled = true
	lgtNew.distance_fade_begin = 250.0
	lgtNew.distance_fade_length = 50.0
	return lgtNew


## A soft glow round a lamp, always facing the camera, so it is seen as a light from far off too.
static func _add_halo(nodParent: Node3D, vc3At: Vector3, fltSize: float) -> StandardMaterial3D:
	var grdHalo := Gradient.new()
	grdHalo.set_color(0, Color.WHITE)
	grdHalo.set_color(1, Color.BLACK)
	grdHalo.add_point(0.15, Color(0.45, 0.45, 0.45))
	grdHalo.add_point(0.45, Color(0.1, 0.1, 0.1))
	var texHalo := GradientTexture2D.new()
	texHalo.gradient = grdHalo
	texHalo.fill = GradientTexture2D.FILL_RADIAL
	texHalo.fill_from = Vector2(0.5, 0.5)
	texHalo.fill_to = Vector2(0.5, 0.0)
	var matHalo := StandardMaterial3D.new()
	matHalo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matHalo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	matHalo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	matHalo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	matHalo.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	matHalo.disable_fog = true
	matHalo.disable_receive_shadows = true
	matHalo.albedo_texture = texHalo
	var mshHalo := QuadMesh.new()
	mshHalo.size = Vector2.ONE * fltSize
	mshHalo.material = matHalo
	var nodHalo := MeshInstance3D.new()
	nodHalo.name = "Halo"
	nodHalo.mesh = mshHalo
	nodHalo.position = vc3At
	nodHalo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nodParent.add_child(nodHalo)
	return matHalo


## In the top of the chimney, where the smoke comes from (none without smoke).
func _make_embers(objCar: TrainCar) -> void:
	var nodSmoke := objCar.find_child("Smoke", true, false) as EngineSmoke
	if nodSmoke == null:
		return
	_nodEmbers = Node3D.new()
	_nodEmbers.name = "Embers"
	objCar.add_child(_nodEmbers)
	_nodEmbers.position = _in_car(objCar, nodSmoke).origin
	_matEmbers = StandardMaterial3D.new()
	_matEmbers.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mshEmbers := CylinderMesh.new()
	mshEmbers.top_radius = 0.17
	mshEmbers.bottom_radius = 0.17
	mshEmbers.height = 0.02
	mshEmbers.radial_segments = 16
	mshEmbers.material = _matEmbers
	var nodMesh := MeshInstance3D.new()
	nodMesh.mesh = mshEmbers
	nodMesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_nodEmbers.add_child(nodMesh)
	_matEmberHalo = _add_halo(_nodEmbers, Vector3(0.0, 0.12, 0.0), 1.3)
	_lgtEmbers = _make_light(COL_EMBER, FLT_EMBER_RANGE)
	_lgtEmbers.position = Vector3(0.0, 0.35, 0.0)
	_nodEmbers.add_child(_lgtEmbers)


# ------------------------------------------------------------------ at night

func _process(fltDelta: float) -> void:
	_fltTime += fltDelta
	_show_lights()


func _show_lights() -> void:
	var fltLit := smoothstep(0.1, 0.9, GameSettings.fltNightLights)
	if fltLit <= 0.0 and not _bolLit:
		return
	_bolLit = fltLit > 0.0
	var bolForwards := _nodTrain == null or _nodTrain.get_direction() > 0
	for objLamp: Lamp in _arrLamps:
		var bolLeads := objLamp.bolFront == bolForwards
		var colLamp := COL_HEAD if bolLeads else COL_TAIL
		objLamp.matLens.albedo_color = COL_DARK_GLASS.lerp(colLamp, 0.35)
		objLamp.matLens.emission_enabled = _bolLit
		objLamp.matLens.emission = colLamp
		objLamp.matLens.emission_energy_multiplier = 2.5 * fltLit
		objLamp.matHalo.albedo_color = colLamp * (0.55 if bolLeads else 0.7) * fltLit
		objLamp.lgtBeam.visible = _bolLit and bolLeads
		objLamp.lgtBeam.light_energy = FLT_BEAM * fltLit
		objLamp.lgtRed.visible = _bolLit and not bolLeads
		objLamp.lgtRed.light_energy = FLT_RED * fltLit
		if objLamp.lgtBeam.visible:
			_aim(objLamp)
	if _nodEmbers == null:
		return
	_nodEmbers.visible = _bolLit
	var fltWork := _nodTrain.objDrive.fltPowerNow if _nodTrain != null else 0.0
	var fltGlow := lerpf(FLT_EMBER_IDLE, FLT_EMBER_WORKING, clampf(fltWork, 0.0, 1.0)) * fltLit
	fltGlow *= 1.0 + 0.1 * sin(_fltTime * 5.3) + 0.07 * sin(_fltTime * 12.7) # (They flicker.)
	_matEmbers.albedo_color = COL_EMBER * (0.6 + 0.8 * fltGlow) * fltLit
	_matEmberHalo.albedo_color = COL_EMBER * fltGlow * 0.8
	_lgtEmbers.light_energy = fltGlow


## Turns the beam to the rails ahead of the lamp.
func _aim(objLamp: Lamp) -> void:
	var vc3To := Vector3(0.0, -objLamp.nodPlace.position.y, -FLT_AIM) # In the lamp's space: straight on.
	if _nodTrain != null and _nodTrain.objPath != null and _nodTrain.nodRailway != null:
		var fltBehind := -FLT_AIM if objLamp.bolFront else _nodTrain.get_train_length() + FLT_AIM
		var vc3Rails := objLamp.nodPlace.to_local(_nodTrain.get_scene_point(fltBehind))
		if vc3Rails.z < -FLT_AIM * 0.5: # (Nearer than that the line ends.)
			vc3To = vc3Rails
	var fltTurn := clampf(atan2(-vc3To.x, -vc3To.z), -FLT_TURN_MOST, FLT_TURN_MOST)
	var fltDown := clampf(atan2(vc3To.y, Vector2(vc3To.x, vc3To.z).length()), -0.3, 0.12)
	objLamp.lgtBeam.basis = Basis(Vector3.UP, fltTurn) * Basis(Vector3.RIGHT, fltDown)
