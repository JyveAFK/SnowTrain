class_name TitleCamera
extends Camera3D
## The view behind the title menu when it is over the real ride: the train at its station from
## across the track, swinging slowly from side to side, the train in the right half of the
## screen, clear of the menu. place() is also what the title scene's own camera goes by.
##
## Drop it in: a Camera3D in the main scene with this script; point the exports at the scene's own
## nodes and set the field of view in the editor. SnowTrainMain makes it current once there is
## something to see.

@export var nodTrain: Train
@export var nodTerrain: NoiseTerrain
@export var nodRailway: Railway
@export var nodJourney: Journey
## Distance from what it looks at and height above the rails (m).
@export var fltDistance: float = 27.0
@export var fltHeight: float = 8.0
## How far it swings either way (degrees), and seconds for there and back.
@export var fltSwing: float = 25.0
@export var fltSwingTime: float = 120.0
## How far it stands round towards the front of the train: 0 straight across the track, 1 dead ahead.
@export_range(0.0, 1.0) var fltTowardsFront: float = 0.5
## It looks at the train this far behind the front (m), or at its middle if it is shorter.
@export var fltLookBehind: float = 7.0

var _fltTime := 0.0


func _ready() -> void:
	if NoiseTerrain.is_compatibility_renderer():
		near = maxf(near, 1.0)
		far = minf(far, 40000.0)


func _process(fltDelta: float) -> void:
	if not current or nodTrain == null or not nodTrain.visible or nodTrain.arrCars.is_empty():
		return
	_fltTime += fltDelta
	var fltBehind := minf(fltLookBehind, nodTrain.get_train_length() * 0.5)
	var vc3Front := nodTrain.get_scene_forward(fltBehind) * float(nodTrain.get_direction())
	var vc3Across := -_platform_side(vc3Front)
	var fltAngle := lerp_angle(atan2(vc3Across.x, vc3Across.z), atan2(vc3Front.x, vc3Front.z), fltTowardsFront) \
			+ deg_to_rad(fltSwing) * sin(TAU * _fltTime / fltSwingTime)
	place(self, nodTrain.get_scene_point(fltBehind) + Vector3.UP * TrackMesh.FLT_RAIL_TOP, fltAngle, fltDistance, fltHeight,
			func(vc3At: Vector3) -> float: return nodTerrain.get_height(vc3At.x, vc3At.z) if nodTerrain != null and nodTerrain.get_cell_count() > 0 else -INF)


## Flat direction from the track to the platform (scene).
func _platform_side(vc3Front: Vector3) -> Vector3:
	var objHere := nodJourney.objHere if nodJourney != null else null
	var nodStation := nodRailway.get_station_node(objHere.intIndex) if objHere != null and nodRailway != null else null
	if nodStation != null:
		return nodStation.global_basis * nodStation.platform_out(objHere.get_middle())
	return vc3Front.cross(Vector3.UP).normalized()


## Puts a camera fltAngle round vc3Focus (0 is +Z), above the ground (cbGround(Vector3) -> height),
## looking past it so that it stands in the right half of the screen.
static func place(camTitle: Camera3D, vc3Focus: Vector3, fltAngle: float, fltAway: float, fltUp: float, cbGround: Callable) -> void:
	var vc3Eye := vc3Focus + Vector3(sin(fltAngle), 0.0, cos(fltAngle)) * fltAway
	vc3Eye.y = maxf(vc3Focus.y + fltUp, float(cbGround.call(vc3Eye)) + 2.0)
	camTitle.global_position = vc3Eye
	var vc3Right := (vc3Focus - vc3Eye).cross(Vector3.UP).normalized()
	camTitle.look_at(vc3Focus + Vector3.UP * 5.0 - vc3Right * fltAway * 0.38, Vector3.UP)
