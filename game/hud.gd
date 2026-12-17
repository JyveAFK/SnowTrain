class_name ViewHud
extends Label
## On-screen read-out: frame rate, build progress, the train (speed, lever, grade, distance,
## height against the snow line), the camera, and the controls.
## [ and ] move the drawn snow line down / up by `fltSnowLineStep` while you look (only the
## ground colour moves; trees keep to the settings' tree_line). The value is printed so you
## can copy it into game/mountains.tres (snow_line).
##
## Drop it in: a Label under a CanvasLayer in the main scene, with `nodTerrain` pointed at
## the NoiseTerrain and `nodTrain` at the Train (optional). It reads whichever camera is in use.

@export var nodTerrain: NoiseTerrain
@export var nodTrain: Train
@export var fltSnowLineStep: float = 25.0 # m per key press.

var _intDone := 0
var _intTotal := 0
var _fltSnowLine := 0.0


func _ready() -> void:
	if nodTerrain == null:
		return
	nodTerrain.progress.connect(func(intDone: int, intTotal: int) -> void:
		_intDone = intDone
		_intTotal = intTotal)
	_fltSnowLine = nodTerrain.settings.snow_line


func _unhandled_input(evtInput: InputEvent) -> void:
	if nodTerrain == null or not (evtInput is InputEventKey) or not (evtInput as InputEventKey).pressed:
		return
	var intKey := (evtInput as InputEventKey).keycode
	if intKey == KEY_BRACKETLEFT or intKey == KEY_BRACKETRIGHT:
		_fltSnowLine += fltSnowLineStep * (1.0 if intKey == KEY_BRACKETRIGHT else -1.0)
		nodTerrain.terrain_material.set_shader_parameter("snow_line", _fltSnowLine)
		print("[SnowTrain] snow line drawn at %.0f m (settings: %.0f m)" % [_fltSnowLine, nodTerrain.settings.snow_line])


func _process(_fltDelta: float) -> void:
	if nodTerrain == null:
		return
	var camNow := get_viewport().get_camera_3d()
	if camNow == null:
		return
	var strState := "ready"
	var nodRailway := nodTrain.nodRailway if nodTrain != null else null
	if nodRailway != null and nodRailway.is_planning_start():
		strState = "laying the line %.0f / %.0f km" % [nodRailway.fltStartPlanned / 1000.0, maxf(nodRailway.fltStartTarget, nodRailway.fltStartPlanned) / 1000.0]
	elif nodTerrain.is_loading():
		strState = "building the mountains %d / %d (%d%%)" % [_intDone, _intTotal, _intDone * 100 / maxi(_intTotal, 1)]
	var arrLines: Array[String] = ["%d fps   %s" % [Engine.get_frames_per_second(), strState]]
	if nodTrain != null and nodTrain.visible:
		var objDrive := nodTrain.objDrive
		var strLever := "coast"
		if objDrive.fltLever > 0.01:
			strLever = "power %d%%" % roundi(objDrive.fltLever * 100.0)
		elif objDrive.fltLever < -0.01:
			strLever = "brake %d%%" % roundi(-objDrive.fltLever * 100.0)
		var objRoute := nodTrain.nodRailway.objRoute
		var fltGrade := objRoute.grade_at(objDrive.fltDistance) * float(objDrive.intDirection) * 100.0
		var fltRail := objRoute.sample_point(objDrive.fltDistance).y
		var fltAbove := fltRail - _fltSnowLine
		arrLines.append("%3.0f km/h %s   %s   %s %.1f%%   %.2f km along the line" % [
			objDrive.fltSpeed * 3.6, "forwards" if objDrive.intDirection > 0 else "BACKWARDS", strLever,
			"uphill" if fltGrade > 0.05 else ("downhill" if fltGrade < -0.05 else "level"), absf(fltGrade), objDrive.fltDistance / 1000.0])
		arrLines.append("track %.0f m up, %.0f m %s the snow line ([ / ] to move it to %.0f m)" % [fltRail, absf(fltAbove), "above" if fltAbove >= 0.0 else "below", _fltSnowLine])
	if camNow is FlyCamera:
		var vc3World := nodTerrain.to_world(camNow.global_position)
		arrLines.append("flying at %.0f, %.0f, %.0f m up, %.0f m/s" % [vc3World.x, vc3World.z, vc3World.y, (camNow as FlyCamera).fltSpeed])
		arrLines.append("Right mouse or Tab: look   WASD QE: fly   Shift: fast   Wheel: fly speed   C: back to the chase view")
	else:
		arrLines.append("W / S: power up / down (down past coast = brake)   Space: brake   X: coast   F: change direction when stopped   R: back to the last station")
		var strView := (camNow as ChaseCamera).get_view_name() if camNow is ChaseCamera else "train"
		arrLines.append("%s view   C: next view (chase, front, rear, fly)   Right mouse: look round   Wheel: closer / further   V: keep the view" % strView.capitalize())
	text = "\n".join(arrLines)
