extends SceneTree
## Checks the train's ModelOverride hookup without the editor: the loco and carriage with
## their placeholders, then with a stand-in "own model" (made here, in a temporary folder)
## for train/engine. Checks wheels, smoke on the SmokeMarker, length from the coupling
## markers, the roll animation, the lit windows, the lamps and the train length. Your own models settings are put back
## afterwards. Exits with code 1 if anything is wrong.
## godot --headless --path . -s tools/train_model_check.gd

const STR_TEST_FOLDER := "user://train_model_check"

var _intFailed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bolWasEnabled := ModelOverride.is_enabled()
	var bolWasOther := ModelOverride.is_using_other_folder()
	var strWasFolder := ModelOverride.get_other_folder()

	print("[train_model_check] placeholders")
	ModelOverride.set_other_folder(true, ProjectSettings.globalize_path(STR_TEST_FOLDER + "/empty"))
	var nodLoco := await _add_car("res://game/loco.tscn")
	_check(not nodLoco.nodSlot.bolIsOverride, "loco uses its placeholder")
	_check(nodLoco.get("_arrWheels").size() == 10, "loco has 10 placeholder wheels (got %d)" % nodLoco.get("_arrWheels").size())
	_check(is_equal_approx(nodLoco.fltLength, 12.0), "loco length stays 12 m")
	var nodSmoke := nodLoco.get_node("Smoke") as Node3D
	_check(nodSmoke.position.is_equal_approx(Vector3(0, 4.15, -4.6)), "smoke on the placeholder chimney")
	var nodCarriage := await _add_car("res://game/carriage.tscn")
	_check(nodCarriage.get("_arrWheels").size() == 8, "carriage has 8 placeholder wheels")
	nodLoco.roll(1.0)
	var nodWheel: Node3D = nodLoco.get("_arrWheels")[0]
	_check(not nodWheel.basis.is_equal_approx(Basis.IDENTITY), "placeholder wheels turn")
	_check(nodLoco.nodWindows == null and nodCarriage.nodWindows != null, "the carriage has windows to light")
	var nodGlass := nodCarriage.find_child("Windows", true, false) as MeshInstance3D
	var fltWasLights := GameSettings.fltNightLights
	GameSettings.fltNightLights = 1.0
	nodCarriage.show_people(30)
	await process_frame
	await process_frame
	_check(nodGlass.material_overlay != null and nodCarriage.nodWindows._lgtInside.visible, "lit at night")
	_check(nodCarriage.nodWindows.get_people() == CarriageWindows.INT_MOST, "%d people of 30 shown" % nodCarriage.nodWindows.get_people())
	nodCarriage.show_people(3)
	for intI: int in 600: # They move about and stay inside.
		nodCarriage.nodWindows._move_people(0.1)
	var bolInside := true
	for objWho: CarriageWindows.Rider in nodCarriage.nodWindows._arrRiders:
		bolInside = bolInside and absf(objWho.vc3At.x) < 1.2 and absf(objWho.vc3At.z) < 5.8
	_check(nodCarriage.nodWindows.get_people() == 3 and bolInside, "3 left, all inside after a minute of moving about")
	GameSettings.fltNightLights = 0.0
	await process_frame
	await process_frame
	_check(nodGlass.material_overlay == null and not nodCarriage.nodWindows._lgtInside.visible, "dark by day")
	# The lamps: on the placeholder's own at the front, on the back of the carriage, swapped going backwards.
	var arrCars: Array[TrainCar] = [nodLoco, nodCarriage]
	var nodDriven := Train.new() # (Only for its direction: it has no cars of its own.)
	var nodLights := TrainLights.make(nodCarriage, arrCars, nodDriven)
	var objHead := nodLights._arrLamps[0]
	var objTail := nodLights._arrLamps[1]
	_check(objHead.nodPlace.position.is_equal_approx(Vector3(0, 3.25, -5.29)) and objHead.nodPlace.find_child("Case", true, false) == null, "the beam comes from the engine's lamp")
	_check(absf(objTail.nodPlace.position.z - 6.76) < 0.02 and objTail.nodPlace.position.y > 1.3 and objTail.nodPlace.position.y < 2.5, "a lamp on the back of the carriage (at %s)" % objTail.nodPlace.position)
	_check(not objHead.lgtBeam.visible and not objTail.lgtRed.visible and not nodLights._nodEmbers.visible, "the lamps are out by day")
	GameSettings.fltNightLights = 1.0
	nodLights._show_lights()
	_check(objHead.lgtBeam.visible and objTail.lgtRed.visible and not objHead.lgtRed.visible and not objTail.lgtBeam.visible and nodLights._nodEmbers.visible, "at night: beam in front, red behind, embers")
	nodDriven.objDrive.intDirection = -1
	nodLights._show_lights()
	_check(not objHead.lgtBeam.visible and not objTail.lgtRed.visible and objHead.lgtRed.visible and objTail.lgtBeam.visible, "backwards: the other way round")
	nodLights.free()
	nodDriven.free()
	GameSettings.fltNightLights = fltWasLights
	nodLoco.queue_free()
	nodCarriage.queue_free()

	print("[train_model_check] own engine model")
	_make_test_engine()
	ModelOverride.set_other_folder(true, ProjectSettings.globalize_path(STR_TEST_FOLDER))
	ModelOverride.set_enabled(true)
	_check(ModelOverride.has_override("train/engine"), "test engine found by name")
	var nodTrain := Train.new()
	nodTrain.name = "Train"
	nodLoco = (load("res://game/loco.tscn") as PackedScene).instantiate() as TrainCar
	nodCarriage = (load("res://game/carriage.tscn") as PackedScene).instantiate() as TrainCar
	nodTrain.add_child(nodLoco)
	nodTrain.add_child(nodCarriage)
	root.add_child(nodTrain)
	await process_frame
	_check(nodLoco.nodSlot.bolIsOverride, "loco uses the own model")
	_check(not nodCarriage.nodSlot.bolIsOverride, "carriage (no own model) keeps its placeholder")
	_check(nodLoco.find_child("Boiler", true, false) == null, "placeholder meshes removed")
	_check(is_equal_approx(nodLoco.fltLength, 16.0), "loco length 16 m from CouplingFront/Back (got %.2f)" % nodLoco.fltLength)
	_check(is_equal_approx(nodLoco.fltBogieSpacing, 10.0), "bogie spacing 10 m from BogieFront/Back (got %.2f)" % nodLoco.fltBogieSpacing)
	_check(is_equal_approx(nodTrain.get_train_length(), 16.0 + 14.0 + 2.0 * nodTrain.fltCouplingGap), "train length uses the new loco length")
	nodSmoke = nodLoco.get_node("Smoke") as Node3D
	_check(nodSmoke.position.is_equal_approx(Vector3(0, 5.0, -7.0)), "smoke moved to SmokeMarker (at %s)" % nodSmoke.position)
	_check(nodSmoke is EngineSmoke, "smoke still the engine's smoke")
	var arrWheels: Array[Node3D] = nodLoco.get("_arrWheels")
	_check(arrWheels.size() == 2, "2 wheels found by name, tyre child not counted (got %d)" % arrWheels.size())
	var arrRadius: Array[float] = nodLoco.get("_arrWheelRadius")
	_check(arrRadius.size() == 2 and is_equal_approx(arrRadius[0], 0.9), "wheel radius from its mesh (got %s)" % str(arrRadius))
	_check(nodLoco.nodWindows != null and nodLoco.nodWindows._aabbGlass.get_center().is_equal_approx(Vector3(0, 3.0, 2.0)), "its own \"Windows...\" mesh is lit")
	var vc3Head := nodTrain.nodLights._arrLamps[0].nodPlace.position
	_check(absf(vc3Head.z + 7.66) < 0.02 and vc3Head.y > 0.5 and vc3Head.y < 3.5, "without a HeadLamp marker the lamp is on the front of its body (at %s)" % vc3Head)
	_check(nodLoco.get_marker("CabView") != null, "placeholder CabView kept when the model has none")
	var aplRoll := nodLoco.get("_aplRoll") as AnimationPlayer
	_check(aplRoll != null, "roll animation found")
	nodLoco.roll(TAU * 0.9 * 0.25)
	_check(arrWheels[0].basis.get_euler().x != 0.0, "own wheels turn")
	if aplRoll != null:
		_check(is_equal_approx(aplRoll.current_animation_position, 0.25), "roll animation a quarter on (at %.3f)" % aplRoll.current_animation_position)
		nodLoco.roll(-TAU * 0.9 * 0.5)
		_check(is_equal_approx(aplRoll.current_animation_position, 0.75), "roll animation runs backwards too (at %.3f)" % aplRoll.current_animation_position)

	# Put this machine's settings back.
	ModelOverride.set_other_folder(bolWasOther, strWasFolder)
	ModelOverride.set_enabled(bolWasEnabled)
	print("[train_model_check] %s" % ("all ok" if _intFailed == 0 else "%d failed" % _intFailed))
	quit(1 if _intFailed > 0 else 0)


func _add_car(strPath: String) -> TrainCar:
	var nodCar := (load(strPath) as PackedScene).instantiate() as TrainCar
	root.add_child(nodCar)
	await process_frame
	return nodCar


## A stand-in own engine: a box body, two "Wheel" nodes (one with a "WheelTyre" mesh under
## it), the markers and a one-second "roll" animation.
func _make_test_engine() -> void:
	var strDir := STR_TEST_FOLDER + "/scenes/train"
	DirAccess.make_dir_recursive_absolute(strDir)
	var nodRoot := Node3D.new()
	nodRoot.name = "TestEngine"
	var nodBody := MeshInstance3D.new()
	nodBody.name = "Body"
	var mshBox := BoxMesh.new()
	mshBox.size = Vector3(2.5, 3.0, 15.0)
	nodBody.mesh = mshBox
	nodBody.position = Vector3(0, 2.0, 0)
	nodRoot.add_child(nodBody)
	var nodGlass := MeshInstance3D.new()
	nodGlass.name = "Windows_cab"
	nodGlass.mesh = mshBox.duplicate() as BoxMesh
	(nodGlass.mesh as BoxMesh).size = Vector3(2.6, 0.6, 3.0)
	nodGlass.position = Vector3(0, 3.0, 2.0)
	nodRoot.add_child(nodGlass)
	for fltZ: float in [-4.0, 4.0]:
		var nodWheel := Node3D.new()
		nodWheel.name = "Wheel_%d" % int(fltZ)
		nodWheel.position = Vector3(0, 0.9, fltZ)
		nodRoot.add_child(nodWheel)
		var nodTyre := MeshInstance3D.new()
		nodTyre.name = "WheelTyre"
		var mshCyl := CylinderMesh.new()
		mshCyl.top_radius = 0.9
		mshCyl.bottom_radius = 0.9
		mshCyl.height = 0.2
		nodTyre.mesh = mshCyl
		nodTyre.rotation = Vector3(0, 0, PI * 0.5)
		nodWheel.add_child(nodTyre)
	var dicMarkers: Dictionary = {
		"SmokeMarker": Vector3(0, 5.0, -7.0),
		"CouplingFront": Vector3(0, 1.1, -8.0),
		"CouplingBack": Vector3(0, 1.1, 8.0),
		"BogieFront": Vector3(0, 0, -5.0),
		"BogieBack": Vector3(0, 0, 5.0),
	}
	for strName: String in dicMarkers:
		var nodMarker := Node3D.new()
		nodMarker.name = strName
		nodMarker.position = dicMarkers[strName]
		nodRoot.add_child(nodMarker)
	var aplPlayer := AnimationPlayer.new()
	aplPlayer.name = "AnimationPlayer"
	var anmRoll := Animation.new()
	anmRoll.length = 1.0
	anmRoll.loop_mode = Animation.LOOP_LINEAR
	var intTrack := anmRoll.add_track(Animation.TYPE_VALUE)
	anmRoll.track_set_path(intTrack, NodePath("Body:position:y"))
	anmRoll.track_insert_key(intTrack, 0.0, 2.0)
	anmRoll.track_insert_key(intTrack, 0.5, 2.1)
	var libAnims := AnimationLibrary.new()
	libAnims.add_animation("roll", anmRoll)
	aplPlayer.add_animation_library("", libAnims)
	nodRoot.add_child(aplPlayer)
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	scnPacked.pack(nodRoot)
	ResourceSaver.save(scnPacked, strDir + "/engine.tscn")
	nodRoot.free()


func _check(bolOk: bool, strWhat: String) -> void:
	print("[train_model_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1
