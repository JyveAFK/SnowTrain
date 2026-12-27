class_name ArrivalScene
extends Node
## The little scene at each station call: when the train stops beside a platform the view
## cuts to the platform (camPlatform). Passengers for here step off and walk away, some met
## by someone who hurries over for a hug; the porter carries each parcel from the guard's van
## to the person it's for, who waves; the people waiting walk to the doors and climb aboard,
## and the porter loads the parcels waiting. Then the guard blows the whistle.
##
## In a career the view then stays on the platform until Continue this journey is pressed on the
## card (StationPanel; Space or Enter do too), which can be done at any time. Once the train has gone
## far enough the card also has Complete journey: journey_completed is sent, and the main scene shows
## the upgrades over the platform. While the driver's mate has the train it carries on by itself
## after fltMateWait. On a free ride the view cuts back to your camera after the whistle, and
## Space, Enter, C or a click skips the scene.
##
## Each step is taken (Journey.take_step()) as it happens, so the counts follow along; carrying on
## early takes the rest at once (Journey.finish_call()). The train is held while it
## plays (Train.bolHeld). Off in the options (GameSettings.bolArrivalScene): the Journey takes
## the steps on its own timer, and only when the journey can be completed does the card come up
## after them, over the view you have.
##
## Doors: each carriage's Door1, Door2, ... markers (TrainCar.get_doors(); the last
## carriage's VanDoor marker for the guard's van), each taken to the platform edge level with
## it. A carriage without door markers uses its middle (and the van the last carriage's last door).
##
## People and props are ModelOverride ids, so your own models are used where you have them:
## station/passenger and station/passenger_1 to _8 (passengers, greeters and the people parcels
## are for; PassengerLook picks the model, height and coat), station/parcel (and the season's cargo/*, SeasonProps), people/porter and people/guard. A model's AnimationPlayer with
## "walk", "idle", "hug" or "wave" is played (Walker).
##
## Drop it in: a Node in the main scene with this script; point it at the Journey, Train,
## Railway and a Camera3D of its own (camPlatform, not current). The Journey's nodArrival
## points back at it.

## The scene is over and the train is the player's (or the mate's) again.
signal closed
## The player chose to complete the journey here. The scene stays as it is, without its card.
signal journey_completed

const FLT_KEYS_AFTER := 0.6 # s before Space or Enter carry on (Space is the brake too).
const STR_PORTER := "people/porter"
const STR_GUARD := "people/guard"

@export var nodJourney: Journey
@export var nodTrain: Train
@export var nodRailway: Railway
@export var camPlatform: Camera3D
## Hidden while the scene plays (the HUD); the scene shows its own captions instead.
@export var nodHud: CanvasLayer
## Optional: the loading screen; a call at the start of the ride waits until it has gone.
@export var nodLoading: Node
## Optional: while the driver's mate has the train, it carries on by itself (fltMateWait).
@export var nodMate: DriversMate

@export_group("Pacing")
## Speeds the whole scene up (2 = twice as fast).
@export var fltPace: float = 1.3
## Seconds between one passenger and the next stepping off (or on).
@export var fltStagger: float = 0.9
## Seconds from the whistle to cutting back.
@export var fltWhistleTime: float = 1.8
## Longest the scene may run (s); then it finishes on its own.
@export var fltLongest: float = 40.0
## Seconds the driver's mate waits, once everyone is aboard, before carrying on without a click.
@export var fltMateWait: float = 10.0

## Off: no scene (the Journey times the steps itself), whatever the option says (the
## headless checks turn it off).
var bolEnabled := true

var _bolPlaying := false
var _objWaitFor: RailStation # A call started before its station was drawn: start once it is.
var _fltWaited := 0.0
var _nodStation: Station
var _objStation: RailStation
var _camBefore: Camera3D
var _nodCast: Node3D # Every walker of this scene (child of the station node).
var _arrDoors: Array[Vector3] = [] # Carriage doors on the platform (station-local).
var _vc3Van := Vector3.ZERO # The guard's van door (last carriage).
var _vc3Exit := Vector3.ZERO # Where people leave the platform (the station house).
var _fltTrainMid := 0.0 # Main-line distance of the middle of the train.
var _intBusy := 0 # Things still going on (walks that end in a step, hugs, the porter's round).
var _fltClock := 0.0
var _fltWhistleAt := -1.0
var _objGuard: Walker
var _objPorter: Walker
var _dicMeeting := {} # Pair key -> people arrived at the meeting point.
var _vc3CamFrom := Vector3.ZERO
var _vc3CamTo := Vector3.ZERO
var _vc3CamLook := Vector3.ZERO
var _rngScene := RandomNumberGenerator.new()
var _bolHudWas := true
var _pnlStation: StationPanel
var _bolAllAboard := false # Every step is taken and the call is over; the card waits for a button.
var _bolCompleted := false # The journey was completed here: nothing left to do.
var _bolClosing := false
var _fltShown := 0.0 # Seconds the card has been up.
var _fltMateLeft := 0.0


func _ready() -> void:
	if nodJourney != null:
		nodJourney.call_started.connect(_on_call_started)
		nodJourney.step_taken.connect(_on_step_taken)
		nodJourney.call_ended.connect(_on_call_ended)
	_pnlStation = StationPanel.new()
	add_child(_pnlStation)
	_pnlStation.continue_pressed.connect(skip)
	_pnlStation.asking.connect(_all_aboard)
	_pnlStation.complete_pressed.connect(_complete)


## True while the scene is playing (or about to, waiting for its station to be drawn).
func is_playing() -> bool:
	return _bolPlaying or _objWaitFor != null


func _on_call_started(objStation: RailStation) -> void:
	if not bolEnabled or not GameSettings.bolArrivalScene or camPlatform == null or nodRailway == null:
		return
	var nodStation := nodRailway.get_station_node(objStation.intIndex)
	if nodStation == null or (nodLoading != null and is_instance_valid(nodLoading)):
		# Just started the ride at it: it's drawn in a frame or two (and the loading screen goes).
		_objWaitFor = objStation
		_fltWaited = 0.0
		return
	_start(objStation, nodStation)


## A call without the scene (the option is off): the card still comes up once the journey can be
## completed, over the view there is.
func _on_call_ended(objStation: RailStation) -> void:
	if not bolEnabled or _bolPlaying or _bolClosing or not nodJourney.can_complete() or nodTrain.get_speed() > Journey.FLT_STILL:
		return
	_nodStation = null
	_open(objStation)
	_bolAllAboard = true
	_pnlStation.say("All aboard!")


## Holds the train and puts the card up in place of the HUD.
func _open(objStation: RailStation) -> void:
	_bolPlaying = true
	_objStation = objStation
	_bolAllAboard = false
	_bolCompleted = false
	_fltShown = 0.0
	_fltMateLeft = fltMateWait
	nodTrain.bolHeld = true
	if nodHud != null:
		_bolHudWas = nodHud.visible
		nodHud.visible = false
	_pnlStation.open(nodJourney, objStation.strName)


func _start(objStation: RailStation, nodStation: Station) -> void:
	_open(objStation)
	_nodStation = nodStation
	nodStation.build_pieces(INF) # Everything up now, waiting people included.
	nodStation.bolWaitingHeld = true # The cast takes them over; the rest stay as they are.
	_rngScene.seed = hash(Vector3i(objStation.intIndex, int(nodJourney.dicVisits.get(objStation.intIndex, 0)), 4243))
	_fltClock = 0.0
	_fltWhistleAt = -1.0
	_intBusy = 0
	_dicMeeting.clear()
	_nodCast = Node3D.new()
	_nodCast.name = "ArrivalCast"
	nodStation.add_child(_nodCast)
	_find_doors()
	_place_camera()
	_cast_guard()
	var arrSteps := nodJourney.get_steps()
	var fltOff := 0.4
	var fltOn := 0.4
	var arrPorterJobs: Array[Dictionary] = []
	for dicStep: Dictionary in arrSteps:
		match str(dicStep.what):
			"off":
				_cast_getting_off(dicStep, fltOff)
				fltOff += fltStagger
			"unload", "load":
				arrPorterJobs.append(dicStep)
	# People get on once the first few are off.
	fltOn = minf(fltOff, 2.5)
	for dicStep: Dictionary in arrSteps:
		if str(dicStep.what) == "on":
			_cast_getting_on(dicStep, fltOn)
			fltOn += fltStagger * 0.8
	if not arrPorterJobs.is_empty():
		_cast_porter(arrPorterJobs)
	print("[ArrivalScene] at %s: %d steps" % [objStation.strName, arrSteps.size()])


func _process(fltDelta: float) -> void:
	if _objWaitFor != null:
		_fltWaited += fltDelta
		var nodWait := nodRailway.get_station_node(_objWaitFor.intIndex)
		var bolLoading := nodLoading != null and is_instance_valid(nodLoading)
		if nodJourney.enmPhase != Journey.Phase.CALLING or nodJourney.objHere != _objWaitFor or _fltWaited > 150.0:
			_objWaitFor = null # Gave up: the Journey takes the steps itself.
		elif nodWait != null and not bolLoading:
			var objStation := _objWaitFor
			_objWaitFor = null
			_start(objStation, nodWait)
		return
	if not _bolPlaying:
		return
	_fltClock += fltDelta * fltPace
	if is_instance_valid(_nodStation):
		var fltT := smoothstep(0.0, 14.0, _fltClock)
		camPlatform.global_position = _nodStation.to_global(_vc3CamFrom.lerp(_vc3CamTo, fltT))
		camPlatform.look_at(_nodStation.to_global(_vc3CamLook), Vector3.UP)
	if _bolCompleted:
		return
	if _fltShown < FLT_KEYS_AFTER and _fltShown + fltDelta >= FLT_KEYS_AFTER:
		_pnlStation.take_focus()
	_fltShown += fltDelta
	if _bolAllAboard:
		_wait_for_mate(fltDelta)
		return
	if nodTrain.get_speed() > Journey.FLT_STILL or nodJourney.enmPhase != Journey.Phase.CALLING:
		_finish() # Something moved the train or ended the call: wrap up.
		return
	if _fltWhistleAt < 0.0 and (_intBusy <= 0 or _fltClock > fltLongest):
		_fltWhistleAt = _fltClock
		_blow_whistle()
	elif _fltWhistleAt >= 0.0 and _fltClock - _fltWhistleAt >= fltWhistleTime:
		if _pnlStation.has_buttons():
			_all_aboard()
		else:
			_finish()


## Everyone's aboard and the card waits: the driver's mate, when driving, carries on after a while.
func _wait_for_mate(fltDelta: float) -> void:
	if nodMate == null or not nodMate.bolDriving or _pnlStation.is_asking():
		_fltMateLeft = fltMateWait
		_pnlStation.say_mate("")
		return
	_fltMateLeft -= fltDelta
	if _fltMateLeft <= 0.0:
		_finish()
	else:
		_pnlStation.say_mate("Your mate carries on in %d s" % ceili(_fltMateLeft))


## Ends the call (the steps left at once, journey saved) but stays on the platform.
func _all_aboard() -> void:
	if _bolAllAboard:
		return
	_bolAllAboard = true
	nodJourney.finish_call()
	_pnlStation.say("All aboard!")


## The points are about to become tickets: the main scene takes over from here.
func _complete() -> void:
	_bolCompleted = true
	_pnlStation.visible = false
	print("[ArrivalScene] the journey is completed at %s" % _objStation.strName)
	journey_completed.emit()


func _unhandled_input(evtInput: InputEvent) -> void:
	if not _bolPlaying:
		return
	var bolSkip := false
	if evtInput is InputEventKey and (evtInput as InputEventKey).pressed and not (evtInput as InputEventKey).echo:
		var intKey := (evtInput as InputEventKey).keycode
		bolSkip = intKey == KEY_SPACE or intKey == KEY_ENTER or intKey == KEY_KP_ENTER or intKey == KEY_C
	elif evtInput is InputEventMouseButton and (evtInput as InputEventMouseButton).pressed:
		bolSkip = (evtInput as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if not bolSkip:
		return
	get_viewport().set_input_as_handled()
	if _pnlStation.has_buttons():
		# The keys are the Continue button's, when it hasn't the focus; a click elsewhere and C do nothing.
		if not (evtInput is InputEventKey) or (evtInput as InputEventKey).keycode == KEY_C \
				or _fltShown < FLT_KEYS_AFTER or _pnlStation.is_asking():
			return
	skip()


## Ends the scene now: every step left is taken at once and the view cuts back.
func skip() -> void:
	if _bolPlaying and not _bolCompleted:
		_finish()


func _finish() -> void:
	_bolPlaying = false
	_bolClosing = true
	if _nodStation != null and is_instance_valid(_nodStation):
		_nodStation.bolWaitingHeld = false
	if _nodCast != null and is_instance_valid(_nodCast):
		_nodCast.queue_free()
	_nodCast = null
	nodTrain.bolHeld = false
	if nodHud != null:
		nodHud.visible = _bolHudWas
	_pnlStation.visible = false
	if _camBefore != null and is_instance_valid(_camBefore):
		_camBefore.make_current()
	_camBefore = null
	nodJourney.finish_call()
	_bolClosing = false
	print("[ArrivalScene] all aboard at %s" % _objStation.strName)
	closed.emit()


# ------------------------------------------------------------------ the cast

## Doors: each carriage's (not the loco's) door markers, or its middle without any, on the
## platform edge; the van door is the last carriage's VanDoor marker, or its last door.
func _find_doors() -> void:
	_arrDoors.clear()
	var fltFront := nodTrain.objDrive.fltDistance
	var fltMidSum := 0.0
	var vc3VanDoor := Vector3.INF
	for intI: int in nodTrain.arrCars.size():
		var objCar := nodTrain.arrCars[intI]
		var fltMid := fltFront - objCar.fltLength * 0.5
		var fltMain := nodTrain.objPath.main_distance(fltMid)
		fltMidSum += fltMain
		if intI > 0 and not objCar.bolCargo:
			var arrMarkers := objCar.get_doors()
			for nodDoor: Node3D in arrMarkers:
				_arrDoors.append(_door_on_platform(nodDoor, fltMain))
			if arrMarkers.is_empty():
				_arrDoors.append(_nodStation.platform_point(fltMain, Station.FLT_EDGE + 0.35))
		if intI == nodTrain.arrCars.size() - 1:
			# (An engine on its own carries its parcels behind the cab.)
			var nodVan := objCar.get_marker("VanDoor")
			if nodVan != null:
				vc3VanDoor = _door_on_platform(nodVan, fltMain)
			elif objCar.bolCargo or intI == 0:
				vc3VanDoor = _nodStation.platform_point(fltMain, Station.FLT_EDGE + 0.35)
		fltFront -= objCar.fltLength + nodTrain.fltCouplingGap
	if _arrDoors.is_empty():
		_arrDoors.append(_nodStation.platform_point(_objStation.get_middle(), Station.FLT_EDGE + 0.35))
	_vc3Van = _arrDoors[-1] if vc3VanDoor == Vector3.INF else vc3VanDoor
	_fltTrainMid = fltMidSum / float(maxi(nodTrain.arrCars.size(), 1))
	_vc3Exit = _nodStation.platform_point(_objStation.get_middle(), Station.FLT_BACK - 0.4)


## Where a door marker meets the platform edge (station-local): the main-line distance level
## with it (from the car's middle at fltCarMain, along the platform), at the edge.
func _door_on_platform(nodDoor: Node3D, fltCarMain: float) -> Vector3:
	var vc3Local := _nodStation.to_local(nodDoor.global_position)
	var vc3Ref := _nodStation.platform_point(fltCarMain, Station.FLT_EDGE)
	var vc3A := _nodStation.platform_point(fltCarMain - 5.0, Station.FLT_EDGE)
	var vc3B := _nodStation.platform_point(fltCarMain + 5.0, Station.FLT_EDGE)
	var vc3Along := Vector3(vc3B.x - vc3A.x, 0.0, vc3B.z - vc3A.z).normalized()
	var fltS := fltCarMain + (vc3Local - vc3Ref).dot(vc3Along)
	return _nodStation.platform_point(fltS, Station.FLT_EDGE + 0.35)


## The camera stands on the platform over people's heads, between the loco and the middle
## of the train, looking back along the carriages, and eases a few metres closer while the
## scene plays.
func _place_camera() -> void:
	_camBefore = get_viewport().get_camera_3d()
	var fltFront := nodTrain.get_main_distance()
	var fltSide := 1.0 if fltFront >= _fltTrainMid else -1.0 # Towards the loco end.
	var fltS := _fltTrainMid + fltSide * 20.0
	_vc3CamFrom = _nodStation.platform_point(fltS, Station.FLT_EDGE + 3.4) + Vector3.UP * 3.0
	_vc3CamTo = _nodStation.platform_point(fltS - fltSide * 5.0, Station.FLT_EDGE + 3.6) + Vector3.UP * 2.7
	_vc3CamLook = _nodStation.platform_point(_fltTrainMid - fltSide * 10.0, Station.FLT_EDGE + 1.8) + Vector3.UP * 1.0
	camPlatform.global_position = _nodStation.to_global(_vc3CamFrom)
	camPlatform.look_at(_nodStation.to_global(_vc3CamLook), Vector3.UP)
	camPlatform.make_current()


## A walker for one of the staff (a ModelOverride id).
func _walker(strId: String, vc3At: Vector3) -> Walker:
	return _walk_model(ModelOverride.instantiate(strId), vc3At)


## A walker for a passenger, or someone from PassengerLook.someone().
func _person(dicWho: Dictionary, vc3At: Vector3) -> Walker:
	return _walk_model(PassengerLook.make(dicWho), vc3At)


func _walk_model(nodModel: Node3D, vc3At: Vector3) -> Walker:
	if nodModel == null:
		nodModel = Node3D.new()
	var objWalker := Walker.new()
	objWalker.fltPace = fltPace
	_nodCast.add_child(objWalker)
	objWalker.setup(nodModel, vc3At)
	return objWalker


## The guard, by the van, ready with the whistle.
func _cast_guard() -> void:
	var vc3Out := _out_at(_vc3Van)
	_objGuard = _walker(STR_GUARD, _vc3Van + vc3Out * 1.6 + _along() * 3.0)
	_objGuard.face(_vc3Van + _along() * 30.0)


## Someone getting off: steps out of a door, then walks off to the station house, or (if
## someone's meeting them) meets them halfway for a hug and they go off together.
func _cast_getting_off(dicStep: Dictionary, fltDelay: float) -> void:
	var dicWho: Dictionary = dicStep.item
	var vc3Door := _arrDoors[_rngScene.randi() % _arrDoors.size()]
	var vc3Out := _out_at(vc3Door)
	var objWho := _person(dicWho, vc3Door - vc3Out * 0.3)
	objWho.visible = false
	_intBusy += 1
	var vc3Step := vc3Door + vc3Out * 1.2
	objWho.wait(fltDelay).then(func() -> void: objWho.visible = true).walk_to(vc3Step) \
		.then(func() -> void:
			nodJourney.take_step(dicStep)
			_intBusy -= 1)
	if bool(dicWho.get("met", false)):
		var vc3Meet := vc3Step + vc3Out * 1.6 + _along() * _rngScene.randf_range(-1.5, 1.5)
		var vc3From := _nodStation.platform_point(_objStation.get_middle() + _rngScene.randf_range(-20.0, 20.0), Station.FLT_BACK - 1.0)
		var objGreeter := _person(PassengerLook.someone(_rngScene, dicWho), vc3From)
		objGreeter.face(vc3Meet)
		var strKey := str(objWho.get_instance_id())
		_intBusy += 1
		var vc3Side := _along() * 0.32
		objWho.walk_to(vc3Meet - vc3Side, strKey)
		objGreeter.wait(fltDelay + 0.6).walk_to(vc3Meet + vc3Side, strKey)
		var cbArrived := func(strTag: String) -> void:
			if strTag != strKey:
				return
			_dicMeeting[strKey] = int(_dicMeeting.get(strKey, 0)) + 1
			if int(_dicMeeting[strKey]) < 2:
				return
			# Both here: a hug, then off together.
			objWho.face(objGreeter.position).hug(1.6).walk_to(_vc3Exit + _along() * 0.4).vanish()
			objGreeter.face(objWho.position).hug(1.6, "hugged").walk_to(_vc3Exit - _along() * 0.4).vanish()
		objWho.reached.connect(cbArrived)
		objGreeter.reached.connect(cbArrived)
		objGreeter.reached.connect(func(strTag: String) -> void:
			if strTag == "hugged":
				_intBusy -= 1)
	else:
		objWho.walk_to(_vc3Exit).vanish()


## Someone waiting gets on: walks from where they stand to the nearest door and climbs in.
func _cast_getting_on(dicStep: Dictionary, fltDelay: float) -> void:
	var dicWho: Dictionary = dicStep.item
	var nodModel := _nodStation.take_waiting_node(dicWho)
	var objWho: Walker
	if nodModel != null:
		# The station stood it facing the track; the walker turns it from here, so back to its own
		# transform (its height, and your model map's turn and offset), standing on the same spot.
		var trnOwn: Transform3D = nodModel.get_meta(PassengerLook.STR_META_OWN, Transform3D.IDENTITY)
		var vc3At := _nodCast.to_local((nodModel.global_transform * trnOwn.affine_inverse()).origin)
		nodModel.transform = trnOwn
		objWho = _walk_model(nodModel, vc3At)
	else:
		objWho = _person(dicWho, _vc3Exit)
	var vc3Door := _nearest_door(objWho.position)
	_intBusy += 1
	objWho.wait(fltDelay).walk_to(vc3Door + _out_at(vc3Door) * 0.8).walk_to(vc3Door) \
		.then(func() -> void:
			nodJourney.take_step(dicStep)
			_intBusy -= 1).vanish()


## The porter's round: each parcel for here from the van to whoever it's for (they wave and
## go), then each parcel waiting from the platform into the van.
func _cast_porter(arrJobs: Array[Dictionary]) -> void:
	var vc3Out := _out_at(_vc3Van)
	_objPorter = _walker(STR_PORTER, _vc3Van + vc3Out * 0.2)
	_objPorter.visible = false
	_intBusy += 1
	var objPorter := _objPorter
	objPorter.wait(0.6).then(func() -> void: objPorter.visible = true)
	for dicJob: Dictionary in arrJobs:
		var dicStep := dicJob
		if str(dicJob.what) == "unload":
			var vc3For := _nodStation.platform_point(_objStation.get_middle() + _rngScene.randf_range(-25.0, 25.0), Station.FLT_BACK - 1.6)
			var objFor := _person(PassengerLook.someone(_rngScene), vc3For)
			objFor.face(_vc3Van)
			var vc3Hand := vc3For + (_vc3Van - vc3For).normalized() * 0.9
			objPorter.then(func() -> void: objPorter.hold(ModelOverride.instantiate(SeasonProps.parcel_id(dicJob.item)))) \
				.walk_to(_vc3Van + vc3Out * 1.2).walk_to(vc3Hand).face(vc3For) \
				.then(func() -> void:
					objPorter.hand_to(objFor)
					nodJourney.take_step(dicStep)
					objFor.wave(1.2).walk_to(_vc3Exit).vanish()) \
				.wait(0.4)
		else:
			var nodParcel := _nodStation.take_waiting_node(dicJob.item)
			var vc3Pick := _vc3Exit
			if nodParcel != null:
				# Into the cast, so nothing else frees it before the porter gets there.
				var trnAt := nodParcel.global_transform
				nodParcel.get_parent().remove_child(nodParcel)
				_nodCast.add_child(nodParcel)
				nodParcel.global_transform = trnAt
				vc3Pick = nodParcel.position
			var vc3To := vc3Pick + (_vc3Van - vc3Pick).normalized() * 0.6
			objPorter.walk_to(vc3To).face(vc3Pick) \
				.then(func() -> void: objPorter.hold(nodParcel if nodParcel != null else ModelOverride.instantiate(SeasonProps.parcel_id(dicJob.item)))) \
				.wait(0.3).walk_to(_vc3Van + vc3Out * 1.2).walk_to(_vc3Van) \
				.then(func() -> void:
					objPorter.hold(null)
					nodJourney.take_step(dicStep))
	objPorter.walk_to(_vc3Van + vc3Out * 1.0).face(_vc3Van + _along() * 30.0).then(func() -> void: _intBusy -= 1)


func _blow_whistle() -> void:
	if _objGuard == null or not is_instance_valid(_objGuard):
		return
	_objGuard.wave(fltWhistleTime)
	var lblWhistle := Label3D.new()
	lblWhistle.text = "♪ Peeep!"
	lblWhistle.font_size = 48
	lblWhistle.pixel_size = 0.005
	lblWhistle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lblWhistle.outline_size = 10
	lblWhistle.modulate = Color(1.0, 0.95, 0.7)
	lblWhistle.position = Vector3(0.0, 2.3, 0.0)
	_objGuard.add_child(lblWhistle)


# ------------------------------------------------------------------ captions

## A line about what just happened, on the card.
func _on_step_taken(strWhat: String, dicItem: Dictionary) -> void:
	if not _bolPlaying:
		return
	var strWho := str(dicItem.get("name", "Someone"))
	var strLine := ""
	match strWhat:
		"off":
			strLine = "%s is here, %s" % [strWho, str(dicItem.get("why", "home at last"))]
		"unload":
			strLine = "A %s for %s" % [str(dicItem.get("kind", "parcel")), str(dicItem.get("for", "someone here"))]
		"on":
			strLine = "%s gets on for %s" % [strWho, nodJourney.station_name(int(dicItem.get("to", 0)))]
		"load":
			strLine = "A %s for %s goes in the van" % [str(dicItem.get("kind", "parcel")), nodJourney.station_name(int(dicItem.get("to", 0)))]
	_pnlStation.say(strLine)


# ------------------------------------------------------------------ helpers

## Unit direction (station-local, flat) from the track out across the platform near vc3At.
func _out_at(_vc3At: Vector3) -> Vector3:
	return _nodStation.platform_out(_fltTrainMid)


## Unit direction along the platform (towards larger main-line distances).
func _along() -> Vector3:
	var vc3A := _nodStation.platform_point(_fltTrainMid - 5.0, Station.FLT_EDGE)
	var vc3B := _nodStation.platform_point(_fltTrainMid + 5.0, Station.FLT_EDGE)
	return Vector3(vc3B.x - vc3A.x, 0.0, vc3B.z - vc3A.z).normalized()


func _nearest_door(vc3From: Vector3) -> Vector3:
	var vc3Best := _arrDoors[0]
	for vc3Door: Vector3 in _arrDoors:
		if vc3Door.distance_squared_to(vc3From) < vc3Best.distance_squared_to(vc3From):
			vc3Best = vc3Door
	return vc3Best
