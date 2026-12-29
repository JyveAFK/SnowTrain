class_name ArrivalCameras
extends RefCounted
## Films an arrival scene from many angles. It cuts between views of the whole platform and close
## shots of whoever has something going on, and each view drifts a little while it's up.
##
## Views of the place: "platform" (over people's heads along the carriages), "far end" (low, from the
## other end of the train), "house" (from in front of the station house), "roof" (from high across the
## line), "window" (from a seat in a carriage) and "engine" (low, in front of the loco). One that
## doesn't work somewhere (no carriage, a hillside in the way) is left out.
##
## It begins with the guard and his whistle, the empty platform behind him ("the guard"), then the platform.
##
## Nothing cuts away from a view before it has been up for fltLeast, except C and the Replay button: who has
## something nobody should miss asks may_cut() or may_look() first, and waits.
##
## Shots of people: the scene calls film() when something is about to happen, with who it happens to
## and how much it matters, and the next cut goes there: the spot round them is picked so that nobody
## and nothing stands in between. With FLT_AT_ONCE it cuts there as soon as it may. Later scenes between
## people only need to call film() too. Without anyone given it looks at the spot itself (a busy door).
##
## At night a soft light goes with the camera for the shots of people (FLT_NIGHT_LIGHT), whose faces would be
## black against the lamps otherwise.
##
## Drop it in: you don't; ArrivalScene makes one for each stop, sets the numbers from its Cameras
## group, calls start(), then step() every frame, and stop() at the end. next() is the C key.

## A film() that matters this much cuts there at once; from FLT_SOON it goes before the views of the
## place; below that the two take turns.
const FLT_AT_ONCE := 10.0
const FLT_SOON := 3.0
const FLT_STORY := 8.0 # From here on it also goes before other people's shots, and is tried again if there's no clear view.
const ARR_PLACES: Array[String] = ["platform", "far end", "house", "roof", "window", "engine"]
const STR_WINDOW_SEAT := "train/window_seat"
const STR_SEAT_MARKER := "SeatView" # In your own carriage: used instead of the window seat model.
const FLT_WINDOW_UP := 2.2 # m above the platform to the middle of the carriage windows.
const FLT_CAR_SIDE := 1.36 # m from the track's centre to the side of a carriage.
const FLT_FROM_TRAIN := 3.4 # m from the track's centre, close shots: not right against the carriages.
const FLT_EYES := 1.5 # m above the platform, close shots.
const FLT_LEFT := 3.7 # m people are from where it happened when their view is over.
const FLT_NIGHT_LIGHT := 1.3 # How bright that light is in the dead of night.
const FLT_ONE_VIEW := 28.0 # s stay_with() keeps the same view.
const FLT_PEOPLE_FOV := 0.86 # Close shots: this much of the camera's own angle.
const INT_ROUND := 24 # Directions tried round them.
const FLT_WHOLE_FROM := 4.2 # m, and from any nearer a wider one.
const FLT_FACE := 1.05 # m above it, where they look (people sit a little above the card). Lower for the small, see face_of().
const FLT_GROWN := 1.7 # m, how tall people are for whom these are meant.
const FLT_EYES_LOW := 0.85 # m, instead of FLT_EYES for the very smallest.
const FLT_TOO_LOW := 0.2 # rad below the middle of the picture: any lower, and the card hides them.

## Shortest and longest a view stays up (s), and how long once everyone is aboard.
var fltLeast := 6.0
var fltMost := 13.0
var fltAfter := 20.0
## How long the views of the beginning stay (s): the guard, then the platform as people start to come.
var fltFirst := 6.0
var fltSecond := 8.0
## True: stays on the view it has.
var bolHold := false
## True once everyone is aboard: slower, the views of the place in turn with whoever is still doing something.
var bolQuiet := false
## The view that's up ("platform", "window", ..., or what film() was told).
var strShot := ""
## Every view so far, in order (for the checks).
var arrShown: Array[String] = []

var _camPlatform: Camera3D
var _nodStation: Station
var _nodTrain: Train
var _nodTerrain: NoiseTerrain
var _objCrowd: PlatformCrowd
var _arrDoors: Array[PlatformDoor] = []
var _rngPick := RandomNumberGenerator.new()
var _rngAgain := RandomNumberGenerator.new() # For find_view().
var _fltFront := 0.0 # Main-line distance of the front of the loco, the middle and the back of the train.
var _fltMiddle := 0.0
var _fltBack := 0.0
var _fltWay := 1.0 # Which way along the line the front is.
var _fltFov := 50.0 # The camera's own.
var _fltUp := 0.0 # Seconds the view has been up, and how long it's to be.
var _fltStay := 4.0
var _vc3From := Vector3.ZERO # Station-local.
var _vc3To := Vector3.ZERO
var _vc3Look := Vector3.ZERO
var _arrWho: Array[Walker] = [] # Who the view follows (empty: a view of the place).
var _arrToFilm: Array[Dictionary] = [] # {"what", "who", "matters", "at" (Vector2), "left" (s)}
var _arrPlacesLeft: Array[String] = []
var _bolPlaceNext := false
var _bolPlatformNext := true # The view after the guard's.
var _fltReserved := 0.0 # Seconds in which only a story gets the next view.
var _fltMatters := 0.0 # How much what's on the view matters (0: a view of the place).
var _vc2Film := Vector2.ZERO # Where the people on the view are (or will be).
var _bolWereThere := false
var _lgtFill: OmniLight3D
var _nodSeat: Node3D # The window seat model.
var _objSeatCar: TrainCar # The carriage it is in (hidden while it's up), if any.


func start(camPlatform: Camera3D, nodStation: Station, nodTrain: Train, nodTerrain: NoiseTerrain, objCrowd: PlatformCrowd, arrDoors: Array[PlatformDoor], objGuard: Walker, intSeed: int) -> void:
	_camPlatform = camPlatform
	_nodStation = nodStation
	_nodTrain = nodTrain
	_nodTerrain = nodTerrain
	_objCrowd = objCrowd
	_arrDoors = arrDoors
	_rngPick.seed = intSeed
	_fltFov = camPlatform.fov
	_fltFront = nodTrain.get_main_distance()
	_fltBack = nodTrain.objPath.main_distance(nodTrain.objDrive.fltDistance - nodTrain.get_train_length())
	_fltMiddle = (_fltFront + _fltBack) * 0.5
	_fltWay = 1.0 if _fltFront >= _fltBack else -1.0
	_lgtFill = OmniLight3D.new()
	_lgtFill.light_color = Color(1.0, 0.9, 0.78)
	_lgtFill.omni_range = 11.0
	_lgtFill.light_specular = 0.0
	_lgtFill.position = Vector3(-0.8, 0.9, 0.0)
	_lgtFill.visible = false
	camPlatform.add_child(_lgtFill)
	_show_guard(objGuard)
	_fltStay = fltFirst


## Gives the camera back as it was, and takes the window seat away.
func stop() -> void:
	_leave_seat()
	if is_instance_valid(_nodSeat):
		_nodSeat.queue_free()
	_nodSeat = null
	_objCrowd.vc2Camera = Vector2.INF
	if is_instance_valid(_camPlatform):
		_camPlatform.fov = _fltFov
	if is_instance_valid(_lgtFill):
		_lgtFill.queue_free()


## Something worth a look is about to happen to arrWho, round vc2At (a PlatformCrowd place), for the next
## fltSeconds. The more it matters the sooner it's shown (see FLT_AT_ONCE and FLT_SOON).
func film(strWhat: String, arrWho: Array[Walker], vc2At: Vector2, fltMatters: float, fltSeconds: float) -> void:
	var dicNew := {"what": strWhat, "who": arrWho, "at": vc2At, "matters": fltMatters, "left": fltSeconds}
	if fltMatters >= FLT_AT_ONCE and not bolHold:
		if _fltUp >= fltLeast and _show_people(dicNew):
			return
		dicNew["now"] = true
	_arrToFilm.append(dicNew)


## The same, now: someone is about to have a bubble that nobody should miss (StoryPlayer, once may_look()). Stays on
## them for fltSeconds, or goes there; too soon or with no clear view of them it's tried like any other film().
func stay_with(strWhat: String, arrWho: Array[Walker], vc2At: Vector2, fltSeconds: float) -> void:
	_arrToFilm = _arrToFilm.filter(func(dicFilm: Dictionary) -> bool: return str(dicFilm.what) != strWhat)
	if bolHold:
		return
	if _has_on(strWhat, arrWho, fltSeconds):
		_fltStay = maxf(_fltStay, _fltUp + fltSeconds)
		return
	if _fltUp >= fltLeast and _show_people({"what": strWhat, "who": arrWho, "at": vc2At, "matters": FLT_STORY, "left": fltSeconds}):
		_fltStay = maxf(_fltStay, fltSeconds)
	else:
		film(strWhat, arrWho, vc2At, FLT_STORY, fltSeconds + fltLeast)
		_arrToFilm[-1]["now"] = true


## True when these people are on the view, and can stay there for another fltSeconds.
func _has_on(strWhat: String, arrWho: Array[Walker], fltSeconds: float) -> bool:
	return strShot == strWhat and _fltUp + fltSeconds < FLT_ONE_VIEW and is_on(arrWho)


## True while all of these people are on the view.
func is_on(arrWho: Array[Walker]) -> bool:
	return arrWho.all(func(objWho: Walker) -> bool: return _arrWho.has(objWho))


## True once the view has been up long enough to cut away from it (or it stays anyway).
func may_cut() -> bool:
	return bolHold or _fltUp >= fltLeast


## True when stay_with() would show these people right away.
func may_look(strWhat: String, arrWho: Array[Walker], fltSeconds: float) -> bool:
	return may_cut() or _has_on(strWhat, arrWho, fltSeconds)


## Seconds until may_cut().
func get_wait() -> float:
	return 0.0 if bolHold else maxf(fltLeast - _fltUp, 0.0)


## Keeps the view that's up for a story that is about to begin: for fltSeconds nothing else gets the next one.
func reserve(fltSeconds: float) -> void:
	_fltReserved = fltSeconds


## The next view now (the player asked): it stays up twice as long.
func next() -> void:
	_cut()
	_fltStay *= 2.0


## Any one view of the place, if it works here (for the upgrades page, and pictures).
func show_place(strPlace: String) -> bool:
	return _show_place(strPlace)


## Moves the view on. fltDelta in real seconds, fltPace how much faster the scene plays.
func step(fltDelta: float, fltPace: float) -> void:
	_fltUp += fltDelta
	_fltReserved -= fltDelta
	for intI: int in range(_arrToFilm.size() - 1, -1, -1):
		_arrToFilm[intI].left -= fltDelta * fltPace
		if float(_arrToFilm[intI].left) <= 0.0 or not _still_there(_arrToFilm[intI].who):
			_arrToFilm.remove_at(intI)
	if not bolHold and _is_over():
		_cut()
	_aim(fltDelta)


func _is_over() -> bool:
	if _fltUp >= _fltStay:
		return true
	if _fltUp < fltLeast:
		return false
	for dicFilm: Dictionary in _arrToFilm:
		if dicFilm.has("now") or float(dicFilm.matters) >= FLT_STORY and _fltMatters < FLT_STORY:
			return true
	if _fltReserved > 0.0:
		return false
	# People: until they've gone. A view of the place: until something better comes along.
	if not _arrWho.is_empty():
		return not _still_there(_arrWho) or _have_left()
	if arrShown.size() == 1 or bolQuiet:
		return false
	for dicFilm: Dictionary in _arrToFilm:
		if float(dicFilm.matters) >= FLT_SOON:
			return true
	return false


## True when the people on the view have been where it was to happen, and gone off.
func _have_left() -> bool:
	var vc2Mid := Vector2.ZERO
	for objWho: Walker in _arrWho:
		vc2Mid += objWho.vc2Place / float(_arrWho.size())
	var fltAway := vc2Mid.distance_to(_vc2Film)
	_bolWereThere = _bolWereThere or fltAway < FLT_LEFT * 0.5
	return _bolWereThere and fltAway > FLT_LEFT


static func _still_there(arrWho: Array) -> bool:
	for varWho: Variant in arrWho:
		if not is_instance_valid(varWho) or (varWho as Walker).is_queued_for_deletion() or not (varWho as Walker).visible:
			return false
	return true


func _cut() -> void:
	if _bolPlatformNext:
		_bolPlatformNext = false
		_show_place("platform")
		_fltStay = fltSecond
		return
	var arrBest := _arrToFilm.duplicate()
	arrBest.sort_custom(func(dicA: Dictionary, dicB: Dictionary) -> bool: return float(dicA.matters) > float(dicB.matters))
	for dicFilm: Dictionary in arrBest:
		if _bolPlaceNext and float(dicFilm.matters) < FLT_SOON:
			break
		_arrToFilm.erase(dicFilm)
		if _show_people(dicFilm):
			return
		if float(dicFilm.matters) >= FLT_STORY:
			_arrToFilm.append(dicFilm)
	for intTry: int in ARR_PLACES.size() * 2:
		if _arrPlacesLeft.is_empty():
			_arrPlacesLeft = ARR_PLACES.duplicate()
			for intI: int in range(_arrPlacesLeft.size() - 1, 0, -1): # (Array.shuffle() isn't seeded.)
				var intJ := _rngPick.randi_range(0, intI)
				var strKeep := _arrPlacesLeft[intI]
				_arrPlacesLeft[intI] = _arrPlacesLeft[intJ]
				_arrPlacesLeft[intJ] = strKeep
		var strPlace: String = _arrPlacesLeft.pop_back()
		if strPlace != strShot and _show_place(strPlace):
			return
	_fltUp = 0.0 # Nothing else to see: stay.


func _begin(strNew: String, vc3From: Vector3, vc3To: Vector3, vc3Look: Vector3, fltFovShare: float) -> void:
	if strNew != "window":
		_leave_seat()
	strShot = strNew
	arrShown.append(strNew)
	_arrWho = []
	_fltMatters = 0.0
	_lgtFill.visible = false
	_fltUp = 0.0
	_fltStay = fltAfter if bolQuiet else fltMost
	_vc3From = vc3From
	_vc3To = vc3To
	_vc3Look = vc3Look
	_camPlatform.fov = _fltFov * fltFovShare
	_bolPlaceNext = false
	_aim(0.0)


func _aim(fltDelta: float) -> void:
	if not is_instance_valid(_nodStation):
		return
	if not _arrWho.is_empty() and _still_there(_arrWho):
		var vc3Mid := Vector3.ZERO
		for objWho: Walker in _arrWho:
			vc3Mid += objWho.position / float(_arrWho.size())
		_vc3Look = _vc3Look.lerp(vc3Mid + Vector3.UP * face_of(_arrWho), 1.0 - exp(-3.0 * fltDelta))
	var fltT := smoothstep(0.0, maxf(_fltStay, 0.1) * 1.2, _fltUp)
	var vc3At := _vc3From.lerp(_vc3To, fltT)
	_camPlatform.global_position = _nodStation.to_global(vc3At)
	_camPlatform.look_at(_nodStation.to_global(_vc3Look), Vector3.UP)
	# People walk round a camera that stands among them.
	var vc2At := _objCrowd.to_place(vc3At)
	_objCrowd.vc2Camera = vc2At if vc2At.y > Station.FLT_EDGE and vc3At.y - _objCrowd.to_point(vc2At).y < 2.3 else Vector2.INF


# ------------------------------------------------------------------ people

## A close shot of some people, from wherever round them the view is clear. False if nowhere is.
func _show_people(dicFilm: Dictionary) -> bool:
	var arrWho: Array[Walker] = []
	arrWho.assign(dicFilm.who)
	if not _still_there(arrWho):
		return false
	var vc2At: Vector2 = dicFilm.at
	var arrView := _find_view(arrWho, vc2At, false, _rngPick)
	if arrView.is_empty():
		return false
	_begin(str(dicFilm.what), arrView[0], arrView[1], arrView[2], _fov_for(arrView))
	_arrWho = arrWho
	_vc2Film = vc2At
	_bolWereThere = false
	_fltMatters = float(dicFilm.matters)
	_light_faces()
	if arrWho.is_empty():
		_fltStay = clampf(float(dicFilm.left), fltLeast, fltMost)
	_bolPlaceNext = true
	return true


func _light_faces() -> void:
	_lgtFill.light_energy = FLT_NIGHT_LIGHT * GameSettings.fltNightLights
	_lgtFill.visible = GameSettings.fltNightLights > 0.01


## How high above the platform a close shot of these people looks: lower for children and dogs.
static func face_of(arrWho: Array[Walker]) -> float:
	if arrWho.is_empty():
		return FLT_FACE
	var fltMean := 0.0
	var fltSmallest := 1.0
	for objWho: Walker in arrWho:
		var fltShare := minf(objWho.fltTall / FLT_GROWN, 1.0)
		fltMean += fltShare / float(arrWho.size())
		fltSmallest = minf(fltSmallest, fltShare)
	return FLT_FACE * (fltMean + fltSmallest) * 0.5


## The angle for a view of _find_view(): wider from nearby, or the picture over someone's head is cut off.
static func _fov_for(arrView: Array[Vector3]) -> float:
	return FLT_PEOPLE_FOV * clampf(FLT_WHOLE_FROM / maxf(arrView[0].distance_to(arrView[2]), 0.1), 1.0, 1.35)


## Where to see arrWho round vc2At from: camera, where it drifts to, what it looks at (station-local). Empty:
## nowhere is clear, unless bolAny (then the best there is).
func _find_view(arrWho: Array[Walker], vc2At: Vector2, bolAny: bool, rngPick: RandomNumberGenerator) -> Array[Vector3]:
	var vc2Spot := Vector2.INF
	var fltBest := INF
	# Two or more: not from where one hides the other (the two furthest apart), and from their side.
	var vc2Two := Vector2.ZERO
	for objA: Walker in arrWho:
		for objB: Walker in arrWho:
			if maxf(objA.vc2Place.distance_to(vc2At), objB.vc2Place.distance_to(vc2At)) < 2.8 and objA.vc2Place.distance_to(objB.vc2Place) > vc2Two.length():
				vc2Two = objB.vc2Place - objA.vc2Place
	var fltFace := face_of(arrWho)
	var fltEyes := lerpf(FLT_EYES_LOW, FLT_EYES, fltFace / FLT_FACE)
	for fltAway: float in ([3.9, 4.6, 3.3, 2.8] if vc2Two == Vector2.ZERO else [3.3, 3.9, 2.8, 4.6] if vc2Two.length() < 2.0 else [3.9, 4.6, 3.3, 2.8, 5.4]):
		for intI: int in INT_ROUND:
			var vc2Try := vc2At + Vector2.from_angle(TAU * float(intI) / float(INT_ROUND)) * fltAway
			if vc2Try.y < FLT_FROM_TRAIN or vc2Try.distance_to(_objCrowd.clamp_place(vc2Try)) > 0.01 or not _objCrowd.is_clear(vc2Try, 0.35):
				continue
			var fltCost := float(_objCrowd.count_between(vc2Try, vc2At, arrWho)) * 6.0 + rngPick.randf() * 0.8 + absf(fltAway - 3.9) * 0.4
			# Along the platform there is more to see behind them than straight at a wall.
			fltCost += absf(sin(TAU * float(intI) / float(INT_ROUND))) * 0.6
			if vc2Two != Vector2.ZERO:
				var vc2Way := (vc2At - vc2Try).normalized()
				fltCost += 3.4 * maxf(absf(vc2Way.dot(vc2Two.normalized())) - 0.6, 0.0) / 0.4
			# Rather their faces than their backs, once they stand there.
			for objWho: Walker in arrWho:
				if not objWho.is_walking() and objWho.vc2Place.distance_to(vc2At) < 2.5:
					var vc3Way := _objCrowd.to_direction(vc2Try, (vc2At - vc2Try).normalized())
					fltCost += 2.8 * maxf(-objWho.basis.z.dot(vc3Way) - 0.1, 0.0) / float(arrWho.size())
			# Nobody in it should come right past the camera on their way there.
			for objWho: Walker in arrWho:
				var vc2Near := Geometry2D.get_closest_point_to_segment(vc2Try, objWho.vc2Place, vc2At)
				fltCost += 3.0 * maxf(2.2 - vc2Near.distance_to(vc2Try), 0.0)
				# Nor should a dog in front of the others be down behind the card.
				var fltBelow := atan2(fltEyes - objWho.fltTall * 0.5, maxf(objWho.vc2Place.distance_to(vc2Try), 0.1)) - atan2(fltEyes - fltFace, fltAway)
				fltCost += 12.0 * maxf(fltBelow - FLT_TOO_LOW, 0.0)
			if fltCost < fltBest:
				fltBest = fltCost
				vc2Spot = vc2Try
	if vc2Spot == Vector2.INF and bolAny:
		vc2Spot = _objCrowd.clamp_place(vc2At + Vector2(3.0, 2.5))
	elif fltBest > 6.0 and not bolAny:
		return []
	var vc3From := _objCrowd.to_point(vc2Spot, fltEyes)
	var vc3Look := _objCrowd.to_point(vc2At, fltFace)
	return [vc3From, vc3From.lerp(vc3Look, 0.12) + Vector3.UP * 0.05, vc3Look]


# ------------------------------------------------------------------ playing a moment again (SceneReplay)

## The same for a moment that is being recorded, without changing which views the scene itself gets.
func find_view(arrWho: Array[Walker], vc2At: Vector2, bolAny: bool) -> Array[Vector3]:
	return _find_view(arrWho, vc2At, bolAny, _rngAgain)


## Cuts to a view found with find_view(), for fltSeconds. follow() moves it on (not step()).
func show_again(strWhat: String, arrView: Array[Vector3], fltSeconds: float) -> void:
	_begin(strWhat, arrView[0], arrView[1], arrView[2], _fov_for(arrView))
	_fltStay = fltSeconds
	_light_faces()


## Turns to where the people are now, at the height of face_of() (INF: nobody there to look at).
func follow(vc3Middle: Vector3, fltDelta: float) -> void:
	_fltUp += fltDelta
	if vc3Middle != Vector3.INF:
		_vc3Look = _vc3Look.lerp(vc3Middle, 1.0 - exp(-3.0 * fltDelta))
	_aim(fltDelta)


## Where the camera is (station-local).
func get_place() -> Vector3:
	return _nodStation.to_local(_camPlatform.global_position)


## Back to the scene, with a view of what goes on there now.
func back() -> void:
	if is_instance_valid(_camPlatform) and is_instance_valid(_nodStation):
		_cut()


# ------------------------------------------------------------------ the place

## The guard from the front and a little to the side, with the platform and the train behind him: from the end of
## the train, or from the other side of him where there is no platform left there.
func _show_guard(objGuard: Walker) -> void:
	for intInTheWay: int in [0, 1, 3]: # (In a crowd, better someone half in front of him than not to begin with him.)
		for fltWay: float in [-_fltWay, _fltWay]:
			for fltOut: float in [4.6, 4.0, 5.2, 3.4]:
				var vc2From := Vector2(objGuard.vc2Place.x + fltWay * 3.9, fltOut)
				if vc2From.distance_to(_objCrowd.clamp_place(vc2From)) > 0.01 or not _objCrowd.is_clear(vc2From, 0.35) or _objCrowd.count_between(vc2From, objGuard.vc2Place, [objGuard]) > intInTheWay:
					continue
				var vc3Look := _objCrowd.to_point(objGuard.vc2Place + Vector2(-fltWay * 2.0, 0.75), 1.15)
				_begin("the guard", _objCrowd.to_point(vc2From, 1.6), _objCrowd.to_point(vc2From + Vector2(fltWay * 0.5, 0.1), 1.75), vc3Look, 1.0)
				_light_faces()
				objGuard.face(_objCrowd.to_point(vc2From + Vector2(0.0, -0.6)))
				return
	_show_place("platform")


func _show_place(strPlace: String) -> bool:
	match strPlace:
		"platform":
			# Over people's heads, between the loco and the middle of the train, back along the carriages.
			var fltS := _fltMiddle + _fltWay * 20.0
			_begin(strPlace, _at(fltS, Station.FLT_EDGE + 3.4, 3.0), _at(fltS - _fltWay * 5.0, Station.FLT_EDGE + 3.6, 2.7),
					_at(_fltMiddle - _fltWay * 10.0, Station.FLT_EDGE + 1.8, 1.0), 1.0)
		"far end":
			var fltS := _on_platform(_fltBack - _fltWay * 5.0)
			var fltOut := 4.4
			var intBest := 100
			for fltTry: float in [4.4, 3.8, 5.0, 3.2, 2.7]: # Wherever least is in the way.
				var intBetween := _objCrowd.count_between(Vector2(fltS, fltTry), Vector2(fltS + _fltWay * 14.0, 3.2), []) \
						+ 3 * _objCrowd.count_between(Vector2(fltS, fltTry), Vector2(fltS + _fltWay * 5.0, fltTry - 0.3), [])
				if intBetween < intBest:
					intBest = intBetween
					fltOut = fltTry
			_begin(strPlace, _at(fltS, fltOut, 1.5), _at(fltS + _fltWay * 1.5, fltOut, 1.6), _at(_fltFront, 2.6, 0.9), 0.8)
		"house":
			# From the front of the station house across to the carriages, under its canopy.
			var fltMid := _nodStation.objStation.get_middle()
			if minf(_fltFront, _fltBack) > fltMid - 5.0 or maxf(_fltFront, _fltBack) < fltMid + 5.0:
				return false # (The train stands further along.)
			_begin(strPlace, _at(fltMid + _fltWay * 5.2, 6.35, 1.65), _at(fltMid + _fltWay * 4.4, 6.35, 1.6), _at(fltMid - _fltWay * 1.5, 1.8, 0.95), 1.1)
		"roof":
			var vc3From := _at(_fltMiddle + _fltWay * 12.0, -7.0, 15.0)
			var vc3To := _at(_fltMiddle + _fltWay * 4.0, -7.0, 14.0)
			if not _is_open(vc3From) or not _is_open(vc3To):
				return false
			_begin(strPlace, vc3From, vc3To, _at(_fltMiddle, 3.6, 0.0), 0.9)
		"window":
			return _show_window()
		"engine":
			var fltS := _on_platform(_fltFront + _fltWay * 6.5)
			if absf(fltS - _fltFront) < 4.0:
				return false # (Not enough platform in front of it.)
			_begin(strPlace, _at(fltS, 3.7, 0.7), _at(fltS - _fltWay * 0.8, 3.5, 0.8), _at(_fltFront - _fltWay * 5.0, 0.6, 1.2), 1.1)
		_:
			return false
	return true


func _at(fltS: float, fltOut: float, fltUp: float) -> Vector3:
	return _nodStation.platform_point(fltS, fltOut) + Vector3.UP * fltUp


func _on_platform(fltS: float) -> float:
	return clampf(fltS, _nodStation.objStation.fltStart + 1.0, _nodStation.objStation.fltEnd - 1.0)


## True where the ground is well below a point (station-local).
func _is_open(vc3At: Vector3) -> bool:
	var vc3Scene := _nodStation.to_global(vc3At)
	return _nodTerrain == null or _nodTerrain.get_height(vc3Scene.x, vc3Scene.z) < vc3Scene.y - 3.0


## Out of a carriage window, from the seat beside it. The carriage itself is hidden meanwhile, as
## most models are solid inside; what's seen round the window is the train/window_seat model. A
## carriage of yours with a SeatView marker is shown as it is, from there.
func _show_window() -> bool:
	# The carriage nearest to most people.
	var fltPeople := 0.0
	var intPeople := 0
	for objWho: Walker in _objCrowd.get_walkers():
		if objWho.visible:
			fltPeople += objWho.vc2Place.x
			intPeople += 1
	fltPeople = fltPeople / float(intPeople) if intPeople > 0 else _nodStation.objStation.get_middle()
	var objCar: TrainCar = null
	var fltCar := 0.0
	for intI: int in range(1, _nodTrain.arrCars.size()):
		var objTry := _nodTrain.arrCars[intI]
		if objTry.bolCargo:
			continue
		var fltS := _objCrowd.to_place(_nodStation.to_local(objTry.global_position)).x
		if objCar == null or absf(fltS - fltPeople) < absf(fltCar - fltPeople):
			objCar = objTry
			fltCar = fltS
	if objCar == null:
		return false
	_leave_seat()
	var fltSeat := _seat_along(fltCar, fltPeople)
	var fltAside := clampf(fltPeople - fltSeat, -0.7, 0.7)
	var vc3Look := _at(fltSeat + fltAside, 4.6, 1.2)
	var nodMarker := objCar.get_marker(STR_SEAT_MARKER)
	if nodMarker != null:
		var vc3Seat := _nodStation.to_local(nodMarker.global_position)
		_begin("window", vc3Seat, vc3Seat, vc3Look, 1.0)
		return true
	if _nodSeat == null:
		_nodSeat = ModelOverride.instantiate(STR_WINDOW_SEAT)
		if _nodSeat == null:
			return false
		_nodSeat.set_meta(PassengerLook.STR_META_OWN, _nodSeat.transform)
		_nodStation.add_child(_nodSeat)
	var vc3Out := _nodStation.platform_out(fltSeat)
	_nodSeat.transform = Transform3D(Basis.looking_at(vc3Out, Vector3.UP), _at(fltSeat, FLT_CAR_SIDE - 0.1, FLT_WINDOW_UP)) * (_nodSeat.get_meta(PassengerLook.STR_META_OWN) as Transform3D)
	_nodSeat.visible = true
	_objSeatCar = objCar
	objCar.visible = false
	_begin("window", _at(fltSeat - fltAside * 0.2, FLT_CAR_SIDE - 1.3, FLT_WINDOW_UP + 0.12), _at(fltSeat, FLT_CAR_SIDE - 1.2, FLT_WINDOW_UP + 0.1), vc3Look, 1.1)
	return true


## Which seat of the carriage round fltCar: the nearest to fltWant that isn't right by a door.
func _seat_along(fltCar: float, fltWant: float) -> float:
	var fltBest := fltCar
	var fltBestCost := INF
	for intI: int in 19:
		var fltTry := fltCar + float(intI) * 0.5 - 4.5
		var fltCost := absf(fltTry - fltWant)
		for objDoor: PlatformDoor in _arrDoors:
			if absf(objDoor.fltAlong - fltTry) < 2.4:
				fltCost += 100.0 * (2.4 - absf(objDoor.fltAlong - fltTry))
		if fltCost < fltBestCost:
			fltBestCost = fltCost
			fltBest = fltTry
	return fltBest


func _leave_seat() -> void:
	if is_instance_valid(_nodSeat):
		_nodSeat.visible = false
	if is_instance_valid(_objSeatCar):
		_objSeatCar.visible = true
	_objSeatCar = null
