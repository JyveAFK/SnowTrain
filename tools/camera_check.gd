extends SceneTree
## Checks the train camera headless on game/main.tscn: C cycles chase -> front -> rear ->
## fly camera -> chase; the chase view swung right round the train (every 30 degrees) stays
## at the same distance from the middle of the train, looks at it, and keeps every car in
## view; the front view sits at the front of the loco looking ahead, the rear view at the
## back of the last car looking back. Exits 1 on a failure.
## godot --headless --path . -s tools/camera_check.gd

var _intFailed := 0


func _init() -> void:
	SaveGame.bolEnabled = false # Never touch your saved journey.
	Career.bolEnabled = false # The whole train.
	_run()


func _run() -> void:
	var nodMain: Node = load("res://game/main.tscn").instantiate()
	root.add_child(nodMain)
	var nodRailway: Railway = nodMain.get_node("Railway")
	var nodTrain: Train = nodMain.get_node("Train")
	var camChase: ChaseCamera = nodMain.get_node("ChaseCamera")
	var camFly: Camera3D = nodMain.get_node("FlyCamera")
	var intWait := 0
	while not (nodRailway.bolReady and nodTrain.visible) and intWait < 3000:
		await physics_frame
		intWait += 1
	_expect(nodTrain.visible, "train placed on the line")
	# Get going a little, so it's on the open line.
	nodTrain.objDrive.fltLever = 1.0
	for intI: int in 240:
		await physics_frame
	nodTrain.objDrive.fltLever = -1.0
	for intI: int in 240:
		await process_frame

	# C cycles the views.
	var arrSeen: Array[String] = []
	for intI: int in 4:
		arrSeen.append(camChase.get_view_name() if camChase.current else "fly")
		_press(KEY_C)
		await process_frame
	arrSeen.append(camChase.get_view_name() if camChase.current else "fly")
	print("[camera_check] C goes: %s" % " -> ".join(arrSeen))
	_expect(" ".join(arrSeen) == "chase front rear fly chase", "C cycles chase, front, rear, fly, chase")
	_expect(camChase.current and not camFly.current, "back on the chase view")

	# Swing right round the train.
	var fltHalf := nodTrain.get_train_length() * 0.5
	var fltWorstRadius := 0.0
	var fltWorstAim := 0.0
	var intOutOfView := 0
	camChase._bolOrbiting = true
	for intStep: int in 12:
		camChase._fltYaw = wrapf(deg_to_rad(30.0 * float(intStep)), -PI, PI)
		camChase._fltPitch = 0.0
		for intI: int in 3:
			await process_frame
		var vc3Pivot := nodTrain.get_scene_point(fltHalf) + Vector3.UP * TrackMesh.FLT_RAIL_TOP
		var vc3Off := camChase.global_position - vc3Pivot
		var fltFlat := Vector2(vc3Off.x, vc3Off.z).length()
		var fltWant := camChase.fltDistance + fltHalf
		fltWorstRadius = maxf(fltWorstRadius, absf(fltFlat - fltWant))
		var vc3Look := -camChase.global_basis.z
		var fltAim := rad_to_deg(vc3Look.angle_to((vc3Pivot - camChase.global_position).normalized()))
		fltWorstAim = maxf(fltWorstAim, fltAim)
		for objCar: TrainCar in nodTrain.arrCars:
			if not camChase.is_position_in_frustum(objCar.global_position):
				intOutOfView += 1
		print("[camera_check] swung %3d deg: %.1f m out from the middle (want %.1f), %.1f deg off the middle" % [30 * intStep, fltFlat, fltWant, fltAim])
	camChase._bolOrbiting = false
	_expect(fltWorstRadius < 1.5, "chase view keeps its distance from the middle of the train all the way round (worst %.2f m off)" % fltWorstRadius)
	_expect(fltWorstAim < 12.0, "chase view looks at the middle of the train all the way round (worst %.1f deg)" % fltWorstAim)
	_expect(intOutOfView == 0, "every car in view all the way round (%d out)" % intOutOfView)

	# Front and rear.
	camChase.set_view(ChaseCamera.View.FRONT)
	await process_frame
	await process_frame
	var vc3Front := nodTrain.get_scene_point(0.0)
	var vc3Ahead := nodTrain.get_scene_forward(0.0)
	_expect(camChase.global_position.distance_to(vc3Front) < 6.0, "front view at the front of the loco")
	_expect((-camChase.global_basis.z).dot(vc3Ahead) > 0.9, "front view looks ahead")
	camChase.set_view(ChaseCamera.View.REAR)
	await process_frame
	await process_frame
	var vc3Back := nodTrain.get_scene_point(nodTrain.get_train_length())
	_expect(camChase.global_position.distance_to(vc3Back) < 6.0, "rear view at the back of the last car")
	_expect((-camChase.global_basis.z).dot(nodTrain.get_scene_forward(nodTrain.get_train_length())) < -0.9, "rear view looks back")
	print("[camera_check] %s" % ["all checks passed" if _intFailed == 0 else "%d checks FAILED" % _intFailed])
	quit(1 if _intFailed > 0 else 0)


func _press(intKey: Key) -> void:
	var evtKey := InputEventKey.new()
	evtKey.keycode = intKey
	evtKey.pressed = true
	Input.parse_input_event(evtKey)
	var evtUp := InputEventKey.new()
	evtUp.keycode = intKey
	evtUp.pressed = false
	Input.parse_input_event(evtUp)


func _expect(bolOk: bool, strWhat: String) -> void:
	print("[camera_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
