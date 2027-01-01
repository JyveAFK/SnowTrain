class_name ArrivalScene
extends Node
## The little scene at each station call: when the train stops beside a platform the view
## cuts to the platform (camPlatform), always to the guard blowing his whistle, with only those there who are
## waiting to get on. Then the doors open: passengers for here step off and walk away, some met by someone who
## hurries out of the station house for a hug, and the people waiting queue at the doors, let the others off and
## climb aboard. With the next view the rest are there (_others_come()): the porter, who carries each parcel from
## the guard's van to the person it's for and loads the parcels waiting, and whoever has a story. At the end the
## guard blows the whistle again.
##
## The view cuts between several angles (ArrivalCameras): the platform, from inside a carriage, over
## the roof, and close to whoever has something going on; C goes to the next one. Everyone walks round
## each other and what stands on the platform (PlatformCrowd), one at a time through a door (PlatformDoor).
##
## The view then stays on the platform until Continue this journey is pressed on the card (StationPanel;
## Space or Enter do too), which can be done at any time, also while the driver's mate has the train. With
## Return to engine ticked on the card (GameSettings.bolReturnToDriving) it goes back to the train by
## itself, fltReturnWait after everyone is aboard. In a career, once the train has gone far enough, the card
## also has Complete journey: journey_completed is sent, and the main scene shows the upgrades over the platform.
##
## Replay on the card plays the stop's story, or its happiest moment, again (SceneReplay).
##
## A few little stories go on meanwhile (LittleScenes), the regulars' own go on from stop to stop
## (Regulars, acted out by RegularScenes), and some of the people who got off stay on the
## platform and wave as the train pulls out; the rest of the cast goes with the scene.
##
## Each step is taken (Journey.take_step()) as it happens, so the counts follow along; carrying on
## early takes the rest at once (Journey.finish_call()). The train is held while it
## plays (Train.bolHeld). Off in the options (GameSettings.bolArrivalScene): the Journey takes
## the steps on its own timer, and only when the journey can be completed does the card come up
## after them, over the view you have.
##
## Doors: each carriage's Door1, Door2, ... markers (TrainCar.get_doors(); the last
## carriage's VanDoor marker for the guard's van), each taken to the platform edge level with
## it. A carriage without door markers uses its middle (and the van a spot beside the last carriage's last door);
## on the placeholder carriage an open door is put there (train/open_door).
##
## People and props are ModelOverride ids, so your own models are used where you have them:
## station/passenger and station/passenger_1 to _8 (passengers, greeters and the people parcels
## are for; PassengerLook picks the model, height and coat), station/parcel (and the season's cargo/*, SeasonProps), people/porter and people/guard (on
## special days someone else instead, people/guard_*: SpecialGuards, with GuardExtras round them). Their
## own animations are played (PersonMoves has the names).
##
## Drop it in: a Node in the main scene with this script; point it at the Journey, Train,
## Railway and a Camera3D of its own (camPlatform, not current). The Journey's nodArrival
## points back at it.

## The scene is over and the train is the player's (or the mate's) again.
signal closed
## The player chose to complete the journey here. The scene stays as it is, without its card.
signal journey_completed
## The guard blows the whistle: the first time as the scene opens, the second when everyone is done. For the sound and the music.
signal whistle_blown(bolFirst: bool)

const FLT_KEYS_AFTER := 0.6 # s before Space or Enter carry on (Space is the brake too).
const STR_PORTER := "people/porter"
const INT_ARMFUL := 3 # Parcels the porter carries at once.
const STR_OPEN_DOOR := "train/open_door"
const FLT_VAN_BESIDE := 2.8 # m from the last door to where the parcels go in, without a VanDoor marker.
const FLT_LATE := 85.0 # s into the scene at which someone late comes at the latest.
const FLT_FIRST_WHISTLE := 1.2 # s into the scene.
const FLT_DOORS_LATEST := 15.0 # s into the scene by which the doors open and the rest come, whatever the cameras do.
const FLT_REST_LATEST := 32.0
const FLT_KEEP_RIGHT := 0.4 # m beside the middle of the station house's door: one side out, the other in.
const FLT_DOORWAY := 0.75 # m from someone at the door in which nobody else comes out, for at most FLT_DOORWAY_WAIT s.
const FLT_DOORWAY_WAIT := 5.0
const FLT_CHILD_RUNS := 9.0 # m from whom they meet a child starts to run.
const FLT_STORY_START := 4.0 # s the regulars' scenes take to begin.
const FLT_FAR := 250.0 # m the train is away when those who stayed on the platform are taken off it.
const FLT_DOOR_FACE := 1.42 # m from the track's centre to the open door (just off the carriage's side).

@export var nodJourney: Journey
@export var nodTrain: Train
@export var nodRailway: Railway
@export var camPlatform: Camera3D
## Hidden while the scene plays (the HUD); the scene shows its own captions instead.
@export var nodHud: CanvasLayer
## Optional: the loading screen; a call at the start of the ride waits until it has gone.
@export var nodLoading: Node
## Optional: the driver's mate, whom the card mentions while they have the train.
@export var nodMate: DriversMate

@export_group("Pacing")
## Speeds the whole scene up (2 = twice as fast).
@export var fltPace: float = 1.3
## Seconds between one passenger and the next stepping off (or on).
@export var fltStagger: float = 0.9
## Seconds from the whistle to "All aboard!".
@export var fltWhistleTime: float = 3.6
## Longest the scene may run (s); then it finishes on its own.
@export var fltLongest: float = 160.0
## With Return to engine ticked: seconds from "All aboard!" to going back to the train, and the same where the
## journey can be completed (time to choose that).
@export var fltReturnWait: float = 4.0
@export var fltReturnWaitComplete: float = 10.0

@export_group("Cameras")
## Shortest a view stays up (seconds), before it may cut to something happening.
@export var fltShotLeast: float = 6.0
## Longest a view stays up while people get off and on.
@export var fltShotMost: float = 13.0
## How long each view stays once everyone is aboard and the card waits.
@export var fltShotAfter: float = 20.0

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
var _bolVanInside := false # The porter goes right in there (not on an engine by itself).
var _vc3Exit := Vector3.ZERO # Where people leave the platform (the station house's door), and just inside.
var _vc3Indoors := Vector3.ZERO
var _fltTrainMid := 0.0 # Main-line distance of the middle of the train.
var _intBusy := 0 # Things still going on (walks that end in a step, hugs, the porter's round).
var _fltClock := 0.0
var _fltWhistleAt := -1.0
var _bolFirstWhistle := false # It has gone, the doors are open, the rest are here.
var _bolDoorsOpen := false
var _bolAllHere := false
var _arrSteps: Array[Dictionary] = []
var _arrGettingOn: Array[Dictionary] = [] # {"step", "who"}: those waiting who haven't set off for the doors yet.
var _objGuard: Walker
var _strGuard := "" # Who that is today (SpecialGuards; "": the usual one).
var _nodExtras: GuardExtras # What goes on round them, on some days.
var _objPorter: Walker
var _dicMeeting := {} # Pair key -> people arrived at the meeting point.
var _objCrowd: PlatformCrowd
var _objCameras: ArrivalCameras
var _objLittle: LittleScenes
var _objRegular: RegularScenes
var _objReplay: SceneReplay # What the Replay button plays again.
var _nodStayed: Node3D # The cast of the last stop, those who stayed to wave.
var _arrPlatformDoors: Array[PlatformDoor] = [] # One for each of _arrDoors.
var _arrOpenDoors: Array[Node3D] = [] # The open doors put on carriages without their own.
var _rngScene := RandomNumberGenerator.new()
var _bolHudWas := true
var _pnlStation: StationPanel
var _bolAllAboard := false # Every step is taken and the call is over; the card waits for a button.
var _bolCompleted := false # The journey was completed here: nothing left to do.
var _bolClosing := false
var _fltShown := 0.0 # Seconds the card has been up.
var _fltReturnLeft := 0.0 # Seconds until it goes back to the train by itself.


func _ready() -> void:
	if nodJourney != null:
		nodJourney.call_started.connect(_on_call_started)
		nodJourney.step_taken.connect(_on_step_taken)
		nodJourney.call_ended.connect(_on_call_ended)
	_pnlStation = StationPanel.new()
	add_child(_pnlStation)
	_pnlStation.continue_pressed.connect(skip)
	_pnlStation.replay_pressed.connect(replay)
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
	_fltReturnLeft = fltReturnWaitComplete
	_pnlStation.say("All aboard!")


## Holds the train and puts the card up in place of the HUD.
func _open(objStation: RailStation) -> void:
	_bolPlaying = true
	_objStation = objStation
	_bolAllAboard = false
	_bolCompleted = false
	_fltShown = 0.0
	nodTrain.bolHeld = true
	if nodHud != null:
		_bolHudWas = nodHud.visible
		nodHud.visible = false
	_pnlStation.open(nodJourney, objStation.strName)


func _start(objStation: RailStation, nodStation: Station) -> void:
	_clear_stayed()
	_clear_extras()
	_open(objStation)
	_nodStation = nodStation
	nodStation.build_pieces(INF) # Everything up now, waiting people included.
	nodStation.bolWaitingHeld = true # The cast takes them over; the rest stay as they are.
	_rngScene.seed = hash(Vector3i(objStation.intIndex, int(nodJourney.dicVisits.get(objStation.intIndex, 0)), 4243))
	_fltClock = 0.0
	_fltWhistleAt = -1.0
	_bolFirstWhistle = false
	_bolDoorsOpen = false
	_bolAllHere = false
	_intBusy = 1 # (Until the rest are here.)
	_dicMeeting.clear()
	_nodCast = Node3D.new()
	_nodCast.name = "ArrivalCast"
	nodStation.add_child(_nodCast)
	_find_doors()
	_objCrowd = PlatformCrowd.new()
	_objCrowd.setup(nodStation)
	_make_doors()
	# Whoever is waiting stands there from the start, so the others are put where there's room.
	_arrSteps = nodJourney.get_steps()
	_arrGettingOn.clear()
	for dicStep: Dictionary in _arrSteps:
		if str(dicStep.what) == "on":
			_arrGettingOn.append({"step": dicStep, "who": _take_waiting(dicStep.item)})
	for nodLeft: Node3D in nodStation.get_waiting_nodes(): # The parcels, and people there is no room for on this train.
		_objCrowd.add_thing(_objCrowd.to_place(_nodCast.to_local(nodLeft.global_position)), 0.3)
	var arrSeeds: Array[int] = [_rngScene.randi(), _rngScene.randi(), _rngScene.randi()]
	_cast_guard()
	_place_camera(arrSeeds[0])
	_objReplay = SceneReplay.new()
	_objReplay.setup(_nodCast, _objCameras, fltPace)
	_objLittle = LittleScenes.new()
	_objLittle.setup(self, nodStation, _nodCast, _objCrowd, arrSeeds[1])
	_objLittle.pick(_arrSteps)
	for dicOn: Dictionary in _arrGettingOn:
		if _objLittle.role_of(dicOn.step.item) == "late":
			(dicOn.who as Walker).visible = false # (Not here yet.)
	_objRegular = RegularScenes.new()
	_objRegular.setup(self, nodStation, _nodCast, _objCrowd, _objLittle, arrSeeds[2])
	print("[ArrivalScene] at %s: %d steps" % [objStation.strName, _arrSteps.size()])


## The beginning, view by view: the guard's whistle, then the doors, then everyone else.
func _go_on_opening() -> void:
	var intViews := _objCameras.arrShown.size()
	if not _bolFirstWhistle and _fltClock >= FLT_FIRST_WHISTLE:
		_bolFirstWhistle = true
		_blow_whistle(true)
		_objGuard.face(_vc3Van + _ahead() * 30.0)
	if not _bolDoorsOpen and (intViews >= 2 or _fltClock > FLT_DOORS_LATEST):
		_bolDoorsOpen = true
		_open_doors()
	elif _bolDoorsOpen and not _bolAllHere and (intViews >= 3 or _fltClock > FLT_REST_LATEST):
		_bolAllHere = true
		_others_come()


## People get off, and those waiting set off for the doors.
func _open_doors() -> void:
	var fltOff := 0.4
	for dicStep: Dictionary in _arrSteps:
		if str(dicStep.what) == "off":
			_cast_getting_off(dicStep, fltOff)
			fltOff += fltStagger
	var fltOn := clampf(fltOff, 2.0, 5.0)
	for dicOn: Dictionary in _arrGettingOn:
		if not _has_to_do(dicOn.step):
			_cast_getting_on(dicOn.step, dicOn.who, fltOn)
			fltOn += fltStagger * 0.8
	_arrGettingOn = _arrGettingOn.filter(func(dicOn: Dictionary) -> bool: return _has_to_do(dicOn.step))


## True for someone getting on who has something to do on the platform first, where they stand.
func _has_to_do(dicStep: Dictionary) -> bool:
	return (dicStep.item as Dictionary).has("story") or _objLittle.role_of(dicStep.item) == "goodbye"


## The rest, at a cut to another view: whoever has something going on on the platform, and the porter.
func _others_come() -> void:
	if _objCrowd.vc2Camera != Vector2.INF:
		_objCrowd.keep_spot(_objCrowd.vc2Camera, 1.4)
	var arrPorterJobs: Array[Dictionary] = []
	var arrLoads: Array[Dictionary] = []
	for dicStep: Dictionary in _arrSteps:
		match str(dicStep.what):
			"unload":
				arrPorterJobs.append(dicStep)
			"load":
				arrLoads.append(_take_parcel(dicStep))
	_objRegular.begin(_fltTrainMid, maxf(fltShotLeast * fltPace - FLT_STORY_START, 0.0))
	if not _objRegular.arrOn.is_empty():
		_objCameras.reserve(fltShotLeast + 2.0)
	var fltOn := 1.0
	for dicOn: Dictionary in _arrGettingOn:
		_cast_getting_on(dicOn.step, dicOn.who, fltOn)
		fltOn += fltStagger
	_arrGettingOn.clear()
	if not arrPorterJobs.is_empty() or not arrLoads.is_empty():
		_cast_porter(arrPorterJobs, arrLoads)
	_objLittle.add_bystanders(_fltTrainMid)
	_intBusy -= 1
	print("[ArrivalScene] everyone is here: %s" % ", ".join(_objLittle.arrPicked + _objRegular.arrOn))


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
		_watch_stayed()
		return
	if is_replaying() and not _bolCompleted:
		_go_on_replaying(fltDelta)
		return
	_fltClock += fltDelta * fltPace
	if _objReplay != null and is_instance_valid(_nodStation):
		_objReplay.record(fltDelta)
		_pnlStation.allow_replay(_objReplay.has_moment())
	if _objCameras != null and is_instance_valid(_nodStation):
		_objCameras.bolHold = _bolCompleted or _pnlStation.is_asking()
		_objCameras.step(fltDelta, fltPace)
	if _bolCompleted:
		return
	if not _bolAllHere and _objCameras != null and is_instance_valid(_nodStation):
		_go_on_opening()
	if _fltShown < FLT_KEYS_AFTER and _fltShown + fltDelta >= FLT_KEYS_AFTER:
		_pnlStation.take_focus()
	_fltShown += fltDelta
	if _bolAllAboard:
		_wait_to_return(fltDelta)
		return
	if nodTrain.get_speed() > Journey.FLT_STILL or nodJourney.enmPhase != Journey.Phase.CALLING:
		_finish() # Something moved the train or ended the call: wrap up.
		return
	if _fltWhistleAt < 0.0 and (_intBusy <= 0 and _objCameras.may_cut() or _fltClock > fltLongest):
		_fltWhistleAt = _fltClock
		_blow_whistle(false)
		film("the whistle", [_objGuard], _objGuard.vc2Place, ArrivalCameras.FLT_AT_ONCE, fltWhistleTime)
	elif _fltWhistleAt >= 0.0 and _fltClock - _fltWhistleAt >= fltWhistleTime:
		_all_aboard()


## The Replay button: the stop's story (or its happiest moment) again, from the beginning. The scene waits
## meanwhile, and so does going back to the train.
func replay() -> void:
	if _bolPlaying and not _bolCompleted and _objReplay != null and _objReplay.play():
		_pnlStation.say_next("Playing it again   C: stop")
		print("[ArrivalScene] playing again: %s" % ", ".join(_objReplay.get_moments()))


func is_replaying() -> bool:
	return _objReplay != null and _objReplay.is_playing()


func _go_on_replaying(fltDelta: float) -> void:
	if not _bolAllAboard and (nodTrain.get_speed() > Journey.FLT_STILL or nodJourney.enmPhase != Journey.Phase.CALLING):
		_finish()
	elif not _objReplay.step(fltDelta):
		_replay_over()


func _replay_over() -> void:
	_objReplay.stop()
	_pnlStation.say_next("")
	_fltReturnLeft = fltReturnWaitComplete if nodJourney.can_complete() else fltReturnWait


## Everyone's aboard and the card waits: for the player, or with Return to engine ticked only a moment.
func _wait_to_return(fltDelta: float) -> void:
	var bolMate := nodMate != null and nodMate.bolDriving
	if not GameSettings.bolReturnToDriving or _pnlStation.is_asking():
		_fltReturnLeft = fltReturnWaitComplete if nodJourney.can_complete() else fltReturnWait
		_pnlStation.say_next("Your mate is waiting for you" if bolMate else "")
		return
	_fltReturnLeft -= fltDelta
	if _fltReturnLeft <= 0.0:
		_finish()
	else:
		_pnlStation.say_next(("Your mate carries on in %d s" if bolMate else "Back to the train in %d s") % ceili(_fltReturnLeft))


## Ends the call (the steps left at once, journey saved) but stays on the platform.
func _all_aboard() -> void:
	if is_replaying():
		_replay_over()
	if _bolAllAboard:
		return
	_bolAllAboard = true
	if _objCameras != null:
		_objCameras.bolQuiet = true
	nodJourney.finish_call()
	_fltReturnLeft = fltReturnWaitComplete if nodJourney.can_complete() else fltReturnWait
	_pnlStation.say("All aboard!")
	if _objLittle != null and not _objLittle.get_staying().is_empty():
		var objWaves := _objLittle.get_staying()[0]
		film("waving goodbye", [objWaves], objWaves.vc2Place, 4.0, 12.0)


## The points are about to become tickets: the main scene takes over from here.
func _complete() -> void:
	_bolCompleted = true
	_pnlStation.visible = false
	if _objCameras != null:
		_objCameras.show_place("platform")
	print("[ArrivalScene] the journey is completed at %s" % _objStation.strName)
	journey_completed.emit()


func _unhandled_input(evtInput: InputEvent) -> void:
	if not _bolPlaying:
		return
	# (A click beside the buttons does nothing.)
	if evtInput is InputEventMouseButton and (evtInput as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		return
	if not (evtInput is InputEventKey) or not (evtInput as InputEventKey).pressed or (evtInput as InputEventKey).echo:
		return
	match (evtInput as InputEventKey).keycode:
		KEY_C:
			get_viewport().set_input_as_handled()
			next_view()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			# The Continue button's keys, when it hasn't the focus.
			get_viewport().set_input_as_handled()
			if _fltShown >= FLT_KEYS_AFTER and not _pnlStation.is_asking():
				skip()


## Cuts to the next view (C), unless the card is asking something. Out of a replay it goes back to the scene.
func next_view() -> void:
	if is_replaying():
		_replay_over()
	elif _bolPlaying and _objCameras != null and not _bolCompleted and not _pnlStation.is_asking():
		_objCameras.next()


## Ends the scene now: every step left is taken at once and the view cuts back.
func skip() -> void:
	if _bolPlaying and not _bolCompleted:
		_finish()


func _finish() -> void:
	_bolPlaying = false
	_bolClosing = true
	if _objReplay != null:
		_objReplay.clear() # (First: it has the cast hidden while it plays.)
	_objReplay = null
	_arrSteps = []
	_arrGettingOn.clear()
	if _nodStation != null and is_instance_valid(_nodStation):
		_nodStation.bolWaitingHeld = false
	_clear_stayed()
	if _nodCast != null and is_instance_valid(_nodCast):
		_nodStayed = _nodCast
		_nodStayed.name = "Stayed"
		for nodOne: Node in _nodStayed.get_children():
			if not (nodOne is Walker and (nodOne as Walker).bolStays and (nodOne as Walker).visible) and not nodOne.has_meta(RegularScenes.STR_META_STAYS):
				nodOne.queue_free()
	_nodCast = null
	_objLittle = null
	_objRegular = null
	if _objCameras != null:
		_objCameras.stop()
	_objCameras = null
	_objCrowd = null
	_arrPlatformDoors.clear()
	for nodOpen: Node3D in _arrOpenDoors:
		nodOpen.queue_free()
	_arrOpenDoors.clear()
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


## Those who stayed on the platform go once the train is well away (the station may be gone already).
func _watch_stayed() -> void:
	if _nodStayed == null:
		return
	if not is_instance_valid(_nodStayed):
		_clear_stayed()
		_clear_extras()
		return
	var vc3Away := nodTrain.arrCars[0].global_position - _nodStayed.global_position
	if Vector2(vc3Away.x, vc3Away.z).length() > FLT_FAR: # (The station node itself is at height 0.)
		_clear_stayed()
		_clear_extras()


func _clear_stayed() -> void:
	if _nodStayed != null and is_instance_valid(_nodStayed):
		_nodStayed.queue_free()
	_nodStayed = null


func _clear_extras() -> void:
	if _nodExtras != null and is_instance_valid(_nodExtras):
		_nodExtras.queue_free()
	_nodExtras = null


## True while the guard blows the whistle, until the train is gone or the card comes up.
func is_whistling() -> bool:
	return _bolPlaying and not _bolAllAboard and _fltWhistleAt >= 0.0


# ------------------------------------------------------------------ the cast

## Doors: each carriage's (not the loco's) door markers, or its middle without any, on the
## platform edge; the van door is the last carriage's VanDoor marker, or beside its last door.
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
	if vc3VanDoor == Vector3.INF:
		# Beside the last door, towards the end of the train, out of the passengers' way.
		var fltBack := nodTrain.objPath.main_distance(nodTrain.objDrive.fltDistance - nodTrain.get_train_length())
		var vc3End := _nodStation.platform_point(fltBack, Station.FLT_EDGE + 0.35)
		vc3VanDoor = _arrDoors[-1].move_toward(vc3End, FLT_VAN_BESIDE)
	_vc3Van = vc3VanDoor
	_fltTrainMid = fltMidSum / float(maxi(nodTrain.arrCars.size(), 1))
	_vc3Exit = _nodStation.platform_point(_objStation.get_middle(), Station.FLT_BACK - 0.4)
	_vc3Indoors = _nodStation.platform_point(_objStation.get_middle(), Station.FLT_BACK + 0.7)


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


## The platform camera takes over, with its views (ArrivalCameras).
func _place_camera(intSeed: int) -> void:
	_camBefore = get_viewport().get_camera_3d()
	_objCameras = ArrivalCameras.new()
	_objCameras.fltLeast = fltShotLeast
	_objCameras.fltMost = fltShotMost
	_objCameras.fltAfter = fltShotAfter
	_objCameras.start(camPlatform, _nodStation, nodTrain, nodRailway.nodTerrain, _objCrowd, _arrPlatformDoors, _objGuard, intSeed)
	camPlatform.make_current()


## Who goes through which door: a PlatformDoor for each, its queue on the side with more room, and an
## open door on carriages that have none of their own.
func _make_doors() -> void:
	_arrPlatformDoors.clear()
	var fltVan := _objCrowd.to_place(_vc3Van).x
	for vc3Door: Vector3 in _arrDoors:
		var objDoor := PlatformDoor.new()
		objDoor.fltAlong = _objCrowd.to_place(vc3Door).x
		# Away from the van's door (the porter and guard) when that is near, else from the station house.
		var fltFrom := fltVan if absf(fltVan - objDoor.fltAlong) < 8.0 else _objStation.get_middle()
		objDoor.fltQueueWay = 1.0 if objDoor.fltAlong > fltFrom else -1.0
		if objDoor.get_queue_spot(4).x < _objStation.fltStart + 1.0 or objDoor.get_queue_spot(4).x > _objStation.fltEnd - 1.0:
			objDoor.fltQueueWay *= -1.0
		_arrPlatformDoors.append(objDoor)
		_objCrowd.keep_spot(objDoor.get_front(), 0.8)
		for intI: int in 5:
			_objCrowd.keep_spot(objDoor.get_queue_spot(intI), 0.35)
		_objCrowd.add_thing(objDoor.get_way(), PlatformDoor.FLT_WAY_ROOM)
	_objCrowd.keep_spot(Vector2(fltVan, PlatformDoor.FLT_FRONT), 0.6)
	for objCar: TrainCar in nodTrain.arrCars.slice(1):
		if not objCar.bolCargo and objCar.get_doors().is_empty():
			_open_door(objCar, _objCrowd.to_place(_nodStation.to_local(objCar.global_position)).x)
	var objLast := nodTrain.arrCars[-1]
	_bolVanInside = nodTrain.arrCars.size() > 1 # (The engine's parcel shelf is just loaded from the platform.)
	if _bolVanInside and objLast.get_marker("VanDoor") == null or objLast.bolCargo:
		_open_door(objLast, fltVan)


## Puts an open door on the placeholder carriage (or van) objCar at fltAt along the line; your own
## models have theirs.
func _open_door(objCar: TrainCar, fltAt: float) -> void:
	if objCar.nodSlot != null and objCar.nodSlot.bolIsOverride:
		return
	var nodOpen := ModelOverride.instantiate(STR_OPEN_DOOR)
	if nodOpen == null:
		return
	var trnSide := Transform3D(Basis.looking_at(_nodStation.platform_out(fltAt), Vector3.UP), _nodStation.platform_point(fltAt, FLT_DOOR_FACE)) * nodOpen.transform
	objCar.add_child(nodOpen) # (Hidden along with the carriage.)
	nodOpen.global_transform = _nodStation.global_transform * trnSide
	_arrOpenDoors.append(nodOpen)


## A walker for one of the staff (a ModelOverride id).
func _walker(strId: String, vc3At: Vector3) -> Walker:
	return _walk_model(ModelOverride.instantiate(strId), vc3At)


## A walker for a passenger, or someone from PassengerLook.someone().
func add_person(dicWho: Dictionary, vc3At: Vector3) -> Walker:
	return _walk_model(PassengerLook.make(dicWho), vc3At, float(dicWho.get("size", 1.7)) * PassengerLook.height_of(dicWho))


func _walk_model(nodModel: Node3D, vc3At: Vector3, fltTall: float = 1.75) -> Walker:
	if nodModel == null:
		nodModel = Node3D.new()
	var objWalker := Walker.new()
	objWalker.fltPace = fltPace
	_nodCast.add_child(objWalker)
	objWalker.setup(nodModel, vc3At)
	objWalker.fltTall = fltTall
	objWalker.join(_objCrowd)
	objWalker.fltSpeed = Walker.FLT_WALK_SPEED * _rngScene.randf_range(0.9, 1.12)
	return objWalker


## objWho walks to the station house and is gone (fltAside metres beside the middle of the door).
func go_indoors(objWho: Walker, fltAside: float = 0.0) -> void:
	objWho.then(func() -> void: objWho.bolStays = true) \
		.walk_to(_vc3Exit + _along() * (fltAside - FLT_KEEP_RIGHT), "", 0.5 + absf(fltAside) * 0.25).walk_straight_to(_vc3Indoors - _along() * FLT_KEEP_RIGHT).vanish()


## The nearest point to vc3Near on the platform with room for someone (and fltRadius round them).
func room_near(vc3Near: Vector3, fltRadius: float = 0.35) -> Vector3:
	return _objCrowd.to_point(_objCrowd.clear_spot(_objCrowd.to_place(vc3Near), fltRadius))


## The guard (or who stands in today), near the edge just past the van, out of everyone's way, ready with the whistle.
func _cast_guard() -> void:
	_strGuard = SpecialGuards.today()
	var dicGuard := SpecialGuards.about(_strGuard)
	_objGuard = _walker(str(dicGuard.model), room_near(_vc3Van + _out_at(_vc3Van) * 0.5 - _ahead() * 2.0))
	_objGuard.fltTall = float(dicGuard.tall)
	_objGuard.bolStays = true
	if dicGuard.has("extra"):
		_nodExtras = GuardExtras.new()
		_nodExtras.setup(str(dicGuard.extra), _objCrowd)
		_nodStation.add_child(_nodExtras)


## Someone getting off: steps out of a door once it's free, then walks off to the station house, or (if
## someone's meeting them) meets them halfway for a hug and they go off together.
func _cast_getting_off(dicStep: Dictionary, fltDelay: float) -> void:
	var dicWho: Dictionary = dicStep.item
	var objDoor := _arrPlatformDoors[_rngScene.randi() % _arrPlatformDoors.size()]
	for objOther: PlatformDoor in _arrPlatformDoors: # Not all by the same one.
		if objOther.intToGetOff < objDoor.intToGetOff - 1:
			objDoor = objOther
	objDoor.intToGetOff += 1
	var vc3Front := _objCrowd.to_point(objDoor.get_front())
	var objWho := add_person(dicWho, _objCrowd.to_point(objDoor.get_inside()))
	var strLittle := _objLittle.role_of(dicWho)
	if strLittle == "lost bag":
		objWho.hold(_objLittle.make_case(), 1.0)
	objWho.visible = false
	objWho.face(vc3Front)
	_intBusy += 1
	objWho.wait(fltDelay).wait_until(func() -> bool: return objDoor.start_getting_off(objWho)) \
		.then(func() -> void:
			objWho.visible = true
			_film_door("getting off", objDoor, objDoor.intToGetOff)) \
		.walk_straight_to(vc3Front, "", 0.25) \
		.then(func() -> void:
			objDoor.leave(objWho)
			objDoor.intToGetOff -= 1
			nodJourney.take_step(dicStep)
			_intBusy -= 1)
	if bool(dicWho.get("met", false)):
		var vc3Meet := room_near(vc3Front + _out_at(vc3Front) * 1.6 + _along() * _rngScene.randf_range(-2.5, 2.5), 0.75)
		_objCrowd.keep_spot(_objCrowd.to_place(vc3Meet), 0.75)
		var strMetBy := str(Regulars.chapter_of(dicWho, true).get("met_by", ""))
		var dicGreeter := PassengerLook.someone(_rngScene, dicWho) if strMetBy == "" else Regulars.look(strMetBy)
		if strLittle == "child":
			dicGreeter = _objLittle.child_like(dicGreeter)
		var objGreeter := add_person(dicGreeter, _vc3Indoors)
		objGreeter.fltSpeed *= 1.25 # In a hurry.
		_come_out(objGreeter, fltDelay * 0.7)
		var cbAfter := Callable()
		var strHow := strLittle
		if strMetBy != "":
			strHow = "reunion"
			cbAfter = _objRegular.after_reunion.bind(objWho, objGreeter, str(dicWho.story))
		elif strHow == "":
			strHow = "handshake" if Folk.is_business(str(dicWho.get("why", ""))) else "hug"
		meet(objWho, objGreeter, vc3Meet, strHow, cbAfter)
	elif strLittle == "lost bag":
		_intBusy += 1
		_objLittle.forget_case(objWho, vc3Front, _vc3Exit, func() -> void: _intBusy -= 1)
		go_indoors(objWho)
	elif _objLittle.wants_to_stay():
		_objLittle.see_off(objWho)
	else:
		go_indoors(objWho)


## A picture over someone's head who only meets someone, unless a slow story is being told: that has the only one.
func _greet_icon(objWho: Walker, strIcon: String, fltSeconds: float) -> void:
	if _objRegular == null or _objRegular.objPlayer == null or not _objRegular.objPlayer.is_telling():
		objWho.show_icon(strIcon, fltSeconds)


## Two people walk up to each other at vc3Meet, objWho once they've got there, objGreeter as soon as the other
## is to be seen. strHow: "hug" and "reunion" (an exclamation mark for both at first sight, then hearts),
## "child" (who runs), "gift" or "handshake". Then cbAfter queues what they do next, or they go home
## together or stay to wave.
func meet(objWho: Walker, objGreeter: Walker, vc3Meet: Vector3, strHow: String, cbAfter: Callable = Callable()) -> void:
	var strKey := str(objWho.get_instance_id())
	_intBusy += 1
	# The one from the train on that side: seen along the platform they stand face to face.
	var vc3Side := _out_at(vc3Meet) * 0.33
	objWho.walk_to(vc3Meet - vc3Side, strKey)
	var vc2Meet := _objCrowd.to_place(vc3Meet)
	var cbSee := func() -> void:
		if strHow != "handshake":
			_greet_icon(objGreeter, "exclaim", 2.2)
			_greet_icon(objWho, "exclaim", 2.2)
		film(str({"child": "a child runs to them", "gift": "a present", "handshake": "a handshake", "reunion": "a reunion"}.get(strHow, "a hug")),
				[objWho, objGreeter], vc2Meet, ArrivalCameras.FLT_STORY if strHow == "reunion" else 6.0 if strHow == "child" else 5.0, 11.0)
	objGreeter.wait_until(func() -> bool: return objWho.visible)
	if strHow == "child":
		objGreeter.queue_at(func() -> Vector2: return vc2Meet, vc3Meet, func() -> bool: return objGreeter.vc2Place.distance_to(vc2Meet) < FLT_CHILD_RUNS, true) \
			.then(cbSee).act("cheer", 0.8).run_to(vc3Meet + vc3Side, strKey)
	else:
		objGreeter.queue_at(func() -> Vector2: return vc2Meet, vc3Meet, func() -> bool: return objGreeter.vc2Place.distance_to(vc2Meet) < 4.0) \
			.then(cbSee).walk_to(vc3Meet + vc3Side, strKey)
	var cbArrived := func(strTag: String) -> void:
		if strTag != strKey:
			return
		_dicMeeting[strKey] = int(_dicMeeting.get(strKey, 0)) + 1
		if int(_dicMeeting[strKey]) < 2:
			return
		# Both here (and the camera too, if it's on its way).
		var arrBoth: Array[Walker] = [objWho, objGreeter]
		var cbSeen := when_on(arrBoth, 3.5)
		var strIcon := "handshake" if strHow == "handshake" else "heart"
		var strMove := "shake_hands" if strHow == "handshake" else "hug"
		for objOne: Walker in [objWho, objGreeter]:
			objOne.face((objGreeter if objOne == objWho else objWho).position).wait_until(cbSeen) \
				.then(func() -> void: _greet_icon(objOne, strIcon, 2.8))
		if strMove == "hug":
			objWho.hug(2.8)
			objGreeter.hug(2.8, "" if strHow == "gift" else "hugged")
		else:
			objWho.act(strMove, 2.8)
			objGreeter.act(strMove, 2.8, "hugged")
		if strHow == "gift":
			_objLittle.give_present(objGreeter, objWho, "hugged")
		elif strHow == "child":
			_objLittle.arrDone.append("child")
		if cbAfter.is_valid():
			cbAfter.call()
		elif _objLittle.wants_to_stay():
			_objLittle.see_off(objWho)
			_objLittle.see_off(objGreeter)
		else:
			go_indoors(objWho, 0.4)
			go_indoors(objGreeter, -0.4)
	objWho.reached.connect(cbArrived)
	objGreeter.reached.connect(cbArrived)
	objGreeter.reached.connect(func(strTag: String) -> void:
		if strTag == "hugged":
			_intBusy -= 1)


## objWho comes out of the station house fltDelay from now.
func _come_out(objWho: Walker, fltDelay: float) -> void:
	objWho.visible = false
	var vc3Aside := _along() * FLT_KEEP_RIGHT
	var arrWay: Array[Vector2] = [_objCrowd.to_place(_vc3Indoors + vc3Aside), _objCrowd.to_place(_vc3Exit + vc3Aside)]
	var dicSince := {"at": INF}
	objWho.put_at(_vc3Indoors + vc3Aside)
	objWho.wait(fltDelay).then(func() -> void: dicSince.at = _fltClock) \
		.wait_until(func() -> bool:
			if _fltClock - float(dicSince.at) < FLT_DOORWAY_WAIT and _objCrowd != null and not arrWay.all(func(vc2At: Vector2) -> bool: return _objCrowd.has_nobody(vc2At, FLT_DOORWAY)):
				return false
			objWho.visible = true # (At once, so the next one sees them.)
			return true) \
		.walk_straight_to(_vc3Exit + vc3Aside, "", 0.3)


## For Walker.wait_until(): true once the camera is on arrWho, or after fltPatience seconds of the scene.
func when_on(arrWho: Array[Walker], fltPatience: float) -> Callable:
	var dicSince := {"at": -1.0}
	return func() -> bool:
		if float(dicSince.at) < 0.0:
			dicSince.at = _fltClock
		return _fltClock - float(dicSince.at) > fltPatience or _objCameras == null or _objCameras.is_on(arrWho)


## For a slow story (StoryPlayer): true when the cameras would go to these people now, or are there.
func may_look(strWhat: String, arrWho: Array[Walker], fltSeconds: float) -> bool:
	return _objCameras == null or _objCameras.may_look(strWhat, arrWho, fltSeconds / fltPace)


## Seconds of the scene until the cameras may cut to something else.
func get_view_wait() -> float:
	return _objCameras.get_wait() * fltPace if _objCameras != null else 0.0


## Something more (1) that has to be over before the whistle, or one thing less (-1).
func add_busy(intBy: int) -> void:
	_intBusy += intBy


## Takes over someone waiting on the platform, where they stand.
func _take_waiting(dicWho: Dictionary) -> Walker:
	var nodModel := _nodStation.take_waiting_node(dicWho)
	if nodModel == null:
		return add_person(dicWho, room_near(_vc3Exit))
	# The station stood it facing the track; the walker turns it from here, so back to its own
	# transform (its height, and your model map's turn and offset), standing on the same spot.
	var trnOwn: Transform3D = nodModel.get_meta(PassengerLook.STR_META_OWN, Transform3D.IDENTITY)
	var trnStood := nodModel.global_transform * trnOwn.affine_inverse()
	nodModel.transform = trnOwn
	var vc2Stood := _objCrowd.to_place(_nodCast.to_local(trnStood.origin))
	if not _objCrowd.is_clear(vc2Stood, PlatformCrowd.FLT_BODY + 0.1, false): # (Someone is just walking past there.)
		vc2Stood = _objCrowd.clear_spot(vc2Stood, PlatformCrowd.FLT_BODY + 0.1)
	var objWho := _walk_model(nodModel, _objCrowd.to_point(vc2Stood), float(dicWho.get("size", 1.7)) * PassengerLook.height_of(dicWho))
	objWho.global_basis = trnStood.basis.orthonormalized() # Still looking the same way.
	return objWho


## Someone waiting gets on: to the end of the queue at a door near them, and in when it's their turn.
func _cast_getting_on(dicStep: Dictionary, objWho: Walker, fltDelay: float) -> void:
	var objDoor := _arrPlatformDoors[0]
	for objTry: PlatformDoor in _arrPlatformDoors: # A longer queue is worth a few steps.
		if absf(objTry.fltAlong - objWho.vc2Place.x) + float(objTry.intToGetOn) * 2.5 < absf(objDoor.fltAlong - objWho.vc2Place.x) + float(objDoor.intToGetOn) * 2.5:
			objDoor = objTry
	objDoor.intToGetOn += 1
	_intBusy += 1
	var vc3Inside := _objCrowd.to_point(objDoor.get_inside())
	var strLittle := _objLittle.role_of(dicStep.item)
	if strLittle == "late":
		_come_late(objWho)
	elif strLittle == "goodbye":
		_objLittle.say_goodbye(objWho, fltDelay)
	elif (dicStep.item as Dictionary).has("story"):
		_objRegular.set_off(objWho, dicStep.item, fltDelay)
	else:
		objWho.wait(fltDelay)
	objWho.queue_at(objDoor.get_spot.bind(objWho), vc3Inside, objDoor.start_getting_on.bind(objWho), strLittle == "late") \
		.then(func() -> void: _film_door("getting on", objDoor, objDoor.get_waiting())) \
		.walk_straight_to(_objCrowd.to_point(objDoor.get_front() + Vector2(0.0, -0.4)), "", 0.3).walk_straight_to(vc3Inside, "", 0.1) \
		.then(func() -> void:
			objDoor.leave(objWho)
			nodJourney.take_step(dicStep)
			_intBusy -= 1).vanish()


## Someone who is only just in time: out of the station house at a run once the others are aboard.
func _come_late(objWho: Walker) -> void:
	objWho.put_at(_vc3Indoors)
	objWho.visible = false
	objWho.wait_until(func() -> bool: return (_intBusy <= 1 or _fltClock > FLT_LATE) and (_objCameras == null or _objCameras.may_cut())) \
		.then(func() -> void:
			objWho.visible = true
			objWho.show_icon("exclaim", 2.5)
			_objGuard.face(objWho.position).wave(2.5)
			film("someone late", [objWho], _objCrowd.to_place(_vc3Exit), ArrivalCameras.FLT_AT_ONCE, 6.0)) \
		.walk_straight_to(_vc3Exit, "", 0.4).then(func() -> void: _objLittle.arrDone.append("late"))


## A parcel waiting to be loaded, taken over where it stands: {"step", "node" (or null), "at"}.
func _take_parcel(dicStep: Dictionary) -> Dictionary:
	var nodParcel := _nodStation.take_waiting_node(dicStep.item)
	var vc3At := _vc3Exit
	if (dicStep.item as Dictionary).has("story"):
		if nodParcel != null:
			_objCrowd.remove_thing(_objCrowd.to_place(_nodCast.to_local(nodParcel.global_position)))
			nodParcel.queue_free() # (Its sender has it.)
		return {"step": dicStep, "node": null, "at": vc3At, "from": _objRegular.bring(dicStep.item, _vc3Van)}
	if nodParcel != null:
		# Into the cast, so nothing else frees it before the porter gets there.
		nodParcel.reparent(_nodCast)
		vc3At = nodParcel.position
	return {"step": dicStep, "node": nodParcel, "at": vc3At}


## The porter's rounds, up to INT_ARMFUL parcels at a time: the parcels for here from the van to whoever
## they're for (they wave and go), then the parcels waiting from the platform into the van.
func _cast_porter(arrUnload: Array[Dictionary], arrLoads: Array[Dictionary]) -> void:
	var vc3Out := _out_at(_vc3Van)
	var vc3In := _vc3Van
	if _bolVanInside:
		vc3In = _objCrowd.to_point(Vector2(_objCrowd.to_place(_vc3Van).x, PlatformDoor.FLT_INSIDE))
	var objPorter := _walker(STR_PORTER, vc3In)
	_objPorter = objPorter
	objPorter.fltSpeed *= 1.15 + 0.07 * float(mini(arrUnload.size() + arrLoads.size(), 8)) # The more to do, the more of a hurry.
	objPorter.visible = false
	_intBusy += 1
	var vc3ByVan := _vc3Van + vc3Out * 1.3
	objPorter.wait(0.6).then(func() -> void: objPorter.visible = true)
	for intFrom: int in range(0, arrUnload.size(), INT_ARMFUL):
		var arrRound := arrUnload.slice(intFrom, intFrom + INT_ARMFUL)
		if intFrom > 0:
			objPorter.walk_to(vc3ByVan, "", 0.3).walk_straight_to(vc3In, "", 0.2)
		objPorter.then(func() -> void:
			for intI: int in range(arrRound.size() - 1, -1, -1): # (The first to go on top.)
				objPorter.hold(ModelOverride.instantiate(SeasonProps.parcel_id(arrRound[intI].item)), RegularScenes.carried_size(arrRound[intI].item))) \
			.walk_straight_to(vc3ByVan, "", 0.3)
		for dicStep: Dictionary in arrRound:
			_hand_over(objPorter, dicStep, vc3Out)
	# The front row first (the others stand behind it), each from the track side.
	arrLoads.sort_custom(func(dicA: Dictionary, dicB: Dictionary) -> bool:
		return _objCrowd.to_place(dicA.at).y < _objCrowd.to_place(dicB.at).y - 0.1)
	for intFrom: int in range(0, arrLoads.size(), INT_ARMFUL):
		var arrRound := arrLoads.slice(intFrom, intFrom + INT_ARMFUL)
		for dicLoad: Dictionary in arrRound:
			if dicLoad.has("from"):
				_objRegular.hand_in(objPorter, dicLoad.from, _vc3Van)
			else:
				_pick_up(objPorter, dicLoad)
		objPorter.then(func() -> void: film("loading", [objPorter], objPorter.vc2Place.lerp(_objCrowd.to_place(vc3ByVan), 0.3), 1.0, 5.0)) \
			.walk_to(vc3ByVan, "", 0.3).walk_straight_to(vc3In, "", 0.1) \
			.then(func() -> void:
				objPorter.hold(null)
				for dicLoad: Dictionary in arrRound:
					nodJourney.take_step(dicLoad.step))
		if intFrom + INT_ARMFUL < arrLoads.size():
			objPorter.walk_straight_to(vc3ByVan, "", 0.3)
	var vc3Done := room_near(_vc3Van + vc3Out * 1.0 - _along() * 1.0)
	if not arrLoads.is_empty():
		objPorter.walk_straight_to(vc3ByVan, "", 0.3)
	objPorter.walk_to(vc3Done, "", 0.15).face(_vc3Van + _along() * 30.0).then(func() -> void: _intBusy -= 1)


## The porter brings a parcel to whoever it's for, who is waiting not far from the van.
func _hand_over(objPorter: Walker, dicStep: Dictionary, vc3Out: Vector3) -> void:
	if (dicStep.item as Dictionary).get("kind", "") == "lost dog":
		_objRegular.dog_home(objPorter, _vc3Van, nodJourney.take_step.bind(dicStep))
		return
	var strRegular := str(Regulars.chapter_of(dicStep.item, true).get("who", ""))
	var vc3For := room_near(_vc3Van + vc3Out * _rngScene.randf_range(1.8, 3.0) + _along() * _rngScene.randf_range(-13.0, 13.0))
	var objFor := add_person(PassengerLook.someone(_rngScene) if strRegular == "" else Regulars.look(strRegular), vc3For)
	objFor.face(_vc3Van)
	var vc2For := _objCrowd.to_place(vc3For)
	var vc3Hand := _objCrowd.to_point(_objCrowd.spot_beside(vc2For, _objCrowd.to_place(_vc3Van), 0.9))
	var dicNow := {"got": false}
	objFor.wait_until(func() -> bool: return dicNow.got).face(vc3Hand)
	if strRegular == "":
		objFor.wave(1.2)
	if strRegular != "":
		_objRegular.receive(objFor, dicStep.item)
	elif _objLittle.role_of(dicStep.item) == "share":
		_objLittle.share_parcel(objFor, dicStep.item, dicNow)
	else:
		go_indoors(objFor)
	objPorter.then(func() -> void: film("a parcel", [objFor, objPorter], vc2For, 2.0 if strRegular == "" else ArrivalCameras.FLT_STORY, 14.0)) \
		.walk_to(vc3Hand, "", 0.2).face(vc3For) \
		.then(func() -> void:
			objPorter.hand_to(objFor)
			nodJourney.take_step(dicStep)
			dicNow.got = true) \
		.wait(0.6)


## The porter takes a waiting parcel (from _take_parcel()) along.
func _pick_up(objPorter: Walker, dicLoad: Dictionary) -> void:
	var nodParcel: Node3D = dicLoad.node
	var dicItem: Dictionary = dicLoad.step.item
	var vc3Pick: Vector3 = dicLoad.at
	var vc2Pick := _objCrowd.to_place(vc3Pick)
	objPorter.walk_to(_objCrowd.to_point(_objCrowd.spot_beside(vc2Pick, vc2Pick - Vector2(0.0, 1.0), 0.68)), "", 0.12).face(vc3Pick) \
		.then(func() -> void:
			_objCrowd.remove_thing(vc2Pick)
			objPorter.hold(nodParcel if nodParcel != null else ModelOverride.instantiate(SeasonProps.parcel_id(dicItem)))) \
		.wait(0.3)


## A door with several people still to go through is worth a look; the busier the better.
func _film_door(strWhat: String, objDoor: PlatformDoor, intPeople: int) -> void:
	if intPeople >= 2:
		film(strWhat, [], objDoor.get_front() + Vector2(0.0, -0.4), 1.0 + 0.2 * float(intPeople), 1.9 * float(intPeople))


## Tells the cameras about something worth seeing (see ArrivalCameras.film()), and Replay, which can play it again.
func film(strWhat: String, arrWho: Array[Walker], vc2At: Vector2, fltMatters: float, fltSeconds: float) -> void:
	if _objCameras != null:
		_objCameras.film(strWhat, arrWho, vc2At, fltMatters, fltSeconds)
	if _objReplay != null:
		_objReplay.film(strWhat, arrWho, vc2At, fltMatters, fltSeconds)


## The same for a slow story (StoryPlayer): the camera goes there now and stays for fltSeconds; fltAll is how
## long the rest of the scene takes.
func follow(strWhat: String, arrWho: Array[Walker], vc2At: Vector2, fltSeconds: float, fltAll: float) -> void:
	film(strWhat, arrWho, vc2At, ArrivalCameras.FLT_STORY, fltAll)
	if _objCameras != null:
		_objCameras.stay_with(strWhat, arrWho, vc2At, fltSeconds / fltPace)


## The slow story is over (for Replay).
func story_over() -> void:
	if _objReplay != null:
		_objReplay.end_soon()


## A look at the engine's cab.
func film_cab(strWhat: String, fltSeconds: float) -> void:
	film(strWhat, [], Vector2(_cab_along(), Station.FLT_EDGE + 0.2), ArrivalCameras.FLT_AT_ONCE, fltSeconds / fltPace)


func _cab_along() -> float:
	var nodCab := nodTrain.arrCars[0].get_marker(StowawayTail.STR_MARKER)
	return _objCrowd.to_place(_nodStation.to_local((nodCab if nodCab != null else nodTrain.arrCars[0] as Node3D).global_position)).x


## Metres along the line of the door someone in a slow story uses near fltNear: a carriage's, the van's on a
## train without seats, or the engine's cab.
func door_for(fltNear: float, bolEngine: bool) -> float:
	if bolEngine:
		return _cab_along()
	var objDoor := _nearest_door(fltNear)
	return objDoor.fltAlong if objDoor != null else _objCrowd.to_place(_vc3Van).x


func _nearest_door(fltNear: float) -> PlatformDoor:
	var objBest: PlatformDoor = null
	if nodJourney.intSeats > 0:
		for objTry: PlatformDoor in _arrPlatformDoors:
			if objBest == null or absf(objTry.fltAlong - fltNear) < absf(objBest.fltAlong - fltNear):
				objBest = objTry
	return objBest


## Someone in a slow story gets on, like a passenger but without a ticket, and is gone.
func board(objWho: Walker, cbDone: Callable) -> void:
	var objDoor := _nearest_door(objWho.vc2Place.x)
	if objDoor == null:
		var fltVan := _objCrowd.to_place(_vc3Van).x
		objWho.walk_to(_objCrowd.to_point(Vector2(fltVan, PlatformDoor.FLT_FRONT)), "", 0.3).walk_straight_to(_objCrowd.to_point(Vector2(fltVan, PlatformDoor.FLT_INSIDE)), "", 0.1) \
			.then(cbDone).vanish()
		return
	objDoor.intToGetOn += 1
	var vc3Inside := _objCrowd.to_point(objDoor.get_inside())
	objWho.queue_at(objDoor.get_spot.bind(objWho), vc3Inside, objDoor.start_getting_on.bind(objWho)) \
		.walk_straight_to(_objCrowd.to_point(objDoor.get_front() + Vector2(0.0, -0.4)), "", 0.3).walk_straight_to(vc3Inside, "", 0.1) \
		.then(func() -> void:
			objDoor.leave(objWho)
			cbDone.call()).vanish()


## Someone in a slow story gets off (out of the engine's cab: bolEngine), and stands before the door.
func alight(objWho: Walker, fltNear: float, bolEngine: bool, cbDone: Callable) -> void:
	var objDoor := null if bolEngine else _nearest_door(fltNear)
	var fltAlong := door_for(fltNear, bolEngine)
	objWho.put_at(_objCrowd.to_point(Vector2(fltAlong, PlatformDoor.FLT_INSIDE)))
	if objDoor != null:
		objDoor.intToGetOff += 1
		objWho.wait_until(func() -> bool: return objDoor.start_getting_off(objWho))
	elif bolEngine:
		objWho.then(nodJourney.show_stowaway.bind(false))
	objWho.then(func() -> void: objWho.visible = true).walk_straight_to(_objCrowd.to_point(Vector2(fltAlong, PlatformDoor.FLT_FRONT)), "", 0.25) \
		.then(func() -> void:
			if objDoor != null:
				objDoor.leave(objWho)
				objDoor.intToGetOff -= 1
			cbDone.call())


func _blow_whistle(bolFirst: bool) -> void:
	whistle_blown.emit(bolFirst)
	if _objGuard == null or not is_instance_valid(_objGuard):
		return
	_objGuard.act("whistle", fltWhistleTime)
	if _nodExtras != null and is_instance_valid(_nodExtras):
		_nodExtras.be_lively(fltWhistleTime / fltPace)
	var lblWhistle := Label3D.new()
	lblWhistle.text = str(SpecialGuards.about(_strGuard).says) # (No ♪: a browser has no font for it.)
	lblWhistle.font_size = 48
	lblWhistle.pixel_size = 0.005
	lblWhistle.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lblWhistle.outline_size = 10
	lblWhistle.outline_render_priority = 1 # Both after the glow of lit carriage windows, or it shines through them.
	lblWhistle.render_priority = 2
	lblWhistle.modulate = Color(1.0, 0.95, 0.7)
	lblWhistle.position = Vector3(0.0, _objGuard.fltTall + 0.55, 0.0)
	_objGuard.add_child(lblWhistle)
	var twnGone := lblWhistle.create_tween() # (The guard stays on the platform when the train goes.)
	twnGone.tween_interval(fltWhistleTime / fltPace)
	twnGone.tween_callback(lblWhistle.queue_free)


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


## The same, towards the front of the train.
func _ahead() -> Vector3:
	return _along() * (1.0 if nodTrain.get_main_distance() >= _fltTrainMid else -1.0)


## Unit direction along the platform (towards larger main-line distances).
func _along() -> Vector3:
	var vc3A := _nodStation.platform_point(_fltTrainMid - 5.0, Station.FLT_EDGE)
	var vc3B := _nodStation.platform_point(_fltTrainMid + 5.0, Station.FLT_EDGE)
	return Vector3(vc3B.x - vc3A.x, 0.0, vc3B.z - vc3A.z).normalized()
