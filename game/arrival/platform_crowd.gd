class_name PlatformCrowd
extends RefCounted
## Everyone and everything standing on a platform during an arrival scene, so people walk round
## each other, the lamps, benches and parcels instead of through them.
##
## It works in platform places: Vector2(metres along the line, metres out from the track's centre
## line), see Station.platform_point(). A few times a second each Walker asks steer() which way to go:
## it tries a fan of directions and speeds and takes the one nearest to where the walker wants to go
## that doesn't run into anyone in the next couple of seconds (both sides give way by half, and a
## little more often to the right). keep_apart() then makes sure nobody ends up inside anyone.
##
## Drop it in: you don't; ArrivalScene makes one for each scene and hands it to its walkers.

const FLT_BODY := 0.27 # m, how much room a person takes (radius).
const FLT_AHEAD := 2.2 # s people look ahead.
const FLT_NEAR := 5.0 # m beyond which nobody minds anybody.
const FLT_EDGE_ROOM := 0.45 # m people keep from the platform edge.
const FLT_BACK_ROOM := 0.35 # m and from its back.
const FLT_ASK := 1.2 # m within which someone held up asks the others to make way.
const FLT_STEP_ASIDE := 0.65 # m they step.
const FLT_LANE_OUT := 4.7 # m from the track's centre: in front of the benches and lamps at the back.
## Metres from the track's centre by which people walk along the platform.
const ARR_LANES: Array[float] = [2.4, 2.7, 3.0, 3.3, 3.6, 4.0, 4.35, 4.7]
const FLT_LOOKED_AT := 0.8
const FLT_LANE_END := 3.0 # m along from where they're going they turn off to it, if the way there is clear.
const ARR_TURNS: Array[float] = [0.0, -0.25, 0.25, -0.55, 0.55, -0.9, 0.9, -1.35, 1.35, -1.9, 1.9]
const ARR_SPEEDS: Array[float] = [1.0, 0.55]

## People who got nowhere for a while and were let through the others (Walker). For the checks.
var intGaveUp := 0
## Where the camera stands (INF: not on the platform). People go round it too.
var vc2Camera := Vector2.INF

var _nodStation: Station
var _vc3Middle := Vector3.ZERO
var _vc3Along := Vector3.ZERO
var _fltMiddle := 0.0
var _arrWalkers: Array[Walker] = []
var _arrThings: Array[Vector3] = [] # x: along, y: out, z: radius.
var _arrKept: Array[Vector3] = [] # Spots someone is going to need (clear_spot() leaves them free).


func setup(nodStation: Station) -> void:
	_nodStation = nodStation
	_fltMiddle = nodStation.objStation.get_middle()
	_vc3Middle = nodStation.platform_point(_fltMiddle, 0.0)
	_vc3Along = nodStation.platform_along(_fltMiddle)
	_arrThings = nodStation.get_things()


## The place on the platform nearest to a point local to the station.
func to_place(vc3Local: Vector3) -> Vector2:
	var fltS := _fltMiddle + (vc3Local - _vc3Middle).dot(_vc3Along)
	# Once more from there, for a platform on a curve.
	fltS += (vc3Local - _nodStation.platform_point(fltS, 0.0)).dot(_nodStation.platform_along(fltS))
	return Vector2(fltS, (vc3Local - _nodStation.platform_point(fltS, 0.0)).dot(_nodStation.platform_out(fltS)))


## The point (local to the station) at a place, fltUp above the platform.
func to_point(vc2Place: Vector2, fltUp: float = 0.0) -> Vector3:
	return _nodStation.platform_point(vc2Place.x, vc2Place.y) + Vector3.UP * fltUp


## A direction on the platform (along, out) as one local to the station.
func to_direction(vc2At: Vector2, vc2Way: Vector2) -> Vector3:
	return _nodStation.platform_along(vc2At.x) * vc2Way.x + _nodStation.platform_out(vc2At.x) * vc2Way.y


func add_walker(objWalker: Walker) -> void:
	_arrWalkers.append(objWalker)
	objWalker.tree_exiting.connect(func() -> void: _arrWalkers.erase(objWalker))


func get_walkers() -> Array[Walker]:
	return _arrWalkers


## Something that stands still (a parcel, someone not in the scene).
func add_thing(vc2Place: Vector2, fltRadius: float) -> void:
	_arrThings.append(Vector3(vc2Place.x, vc2Place.y, fltRadius))


## Takes away what stands at that place (a parcel that has been picked up).
func remove_thing(vc2Place: Vector2) -> void:
	for intI: int in _arrThings.size():
		if Vector2(_arrThings[intI].x, _arrThings[intI].y).distance_to(vc2Place) < 0.05:
			_arrThings.remove_at(intI)
			return


## Keeps a spot free of the people placed with clear_spot() from now on.
func keep_spot(vc2Place: Vector2, fltRadius: float) -> void:
	_arrKept.append(Vector3(vc2Place.x, vc2Place.y, fltRadius))


## Back onto the platform, clear of its edges.
func clamp_place(vc2Place: Vector2) -> Vector2:
	var objStation := _nodStation.objStation
	return Vector2(clampf(vc2Place.x, objStation.fltStart + 0.5, objStation.fltEnd - 0.5),
			clampf(vc2Place.y, Station.FLT_EDGE + FLT_EDGE_ROOM, Station.FLT_BACK - FLT_BACK_ROOM))


## The same, and in front of the benches too.
func _clamp_open(vc2Place: Vector2) -> Vector2:
	var vc2Open := clamp_place(vc2Place)
	return Vector2(vc2Open.x, minf(vc2Open.y, FLT_LANE_OUT + 0.2))


## True when nobody and nothing is within fltRadius of a place (measured to their edges).
func is_clear(vc2Place: Vector2, fltRadius: float, bolKeptToo: bool = true) -> bool:
	for vc3Thing: Vector3 in _arrThings:
		if vc2Place.distance_to(Vector2(vc3Thing.x, vc3Thing.y)) < fltRadius + vc3Thing.z:
			return false
	for objOther: Walker in _arrWalkers:
		if vc2Place.distance_to(objOther.vc2Place) < fltRadius + FLT_BODY:
			return false
	if bolKeptToo:
		for vc3Kept: Vector3 in _arrKept:
			if vc2Place.distance_to(Vector2(vc3Kept.x, vc3Kept.y)) < fltRadius + vc3Kept.z:
				return false
	return true


## True when there is nobody within fltRadius of a place.
func has_nobody(vc2Place: Vector2, fltRadius: float) -> bool:
	return _arrWalkers.all(func(objOther: Walker) -> bool: return not objOther.visible or vc2Place.distance_to(objOther.vc2Place) > fltRadius)


## The free place with fltRadius of room nearest to vc2Near (vc2Near itself if there is none).
func clear_spot(vc2Near: Vector2, fltRadius: float) -> Vector2:
	var vc2Start := _clamp_open(vc2Near)
	if is_clear(vc2Start, fltRadius):
		return vc2Start
	for intRing: int in range(1, 25):
		var fltAway := float(intRing) * 0.35
		for intI: int in 12:
			var vc2Try := _clamp_open(vc2Start + Vector2.from_angle(TAU * float(intI) / 12.0) * fltAway)
			if is_clear(vc2Try, fltRadius):
				return vc2Try
	return vc2Start


## A place fltAway from vc2At to stand and face it, best on the side of vc2From.
func spot_beside(vc2At: Vector2, vc2From: Vector2, fltAway: float) -> Vector2:
	var vc2Way := (vc2From - vc2At).normalized()
	for fltTurn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var vc2Try := vc2At + vc2Way.rotated(fltTurn) * fltAway
		if vc2Try.distance_to(clamp_place(vc2Try)) < 0.01 and is_clear(vc2Try, FLT_BODY + 0.02):
			return vc2Try
	return vc2At + vc2Way * fltAway


## How many people and things stand in the way between two places (a camera and who it looks at). What stands right
## where it looks (FLT_LOOKED_AT m: the chess table between two players) is part of the picture.
func count_between(vc2A: Vector2, vc2B: Vector2, arrExcept: Array[Walker]) -> int:
	var intCount := 0
	for vc3Thing: Vector3 in _arrThings:
		var vc2Thing := Vector2(vc3Thing.x, vc3Thing.y)
		if vc2Thing.distance_to(vc2B) > FLT_LOOKED_AT and Geometry2D.get_closest_point_to_segment(vc2Thing, vc2A, vc2B).distance_to(vc2Thing) < vc3Thing.z + 0.15:
			intCount += 1
	for objOther: Walker in _arrWalkers:
		if objOther.visible and not arrExcept.has(objOther) \
				and Geometry2D.get_closest_point_to_segment(objOther.vc2Place, vc2A, vc2B).distance_to(objOther.vc2Place) < FLT_BODY + 0.2:
			intCount += 1
	return intCount


## The speed and way (m/s along, out) for objWho to take now towards vc2End, at most fltFastest.
func steer(objWho: Walker, vc2End: Vector2, fltFastest: float) -> Vector2:
	var vc2At := objWho.vc2Place
	var vc2To := vc2End
	if absf(vc2End.x - vc2At.x) > 0.8:
		vc2To = _next_in_lane(vc2At, vc2End)
	var vc2Gap := vc2To - vc2At
	var fltGap := vc2Gap.length()
	if fltGap < 0.001:
		return Vector2.ZERO
	var fltSpeed := minf(fltFastest, sqrt(2.0 * Walker.FLT_SLOWING * fltGap) + 0.08) # Slows down before it's there.
	var vc2Want := vc2Gap / fltGap * fltSpeed
	# Who and what is near: place, way it goes, room for both.
	var arrPlace := PackedVector2Array()
	var arrWay := PackedVector2Array()
	var arrRoom := PackedFloat32Array()
	for objOther: Walker in _arrWalkers:
		if objOther == objWho or not objOther.visible or vc2At.distance_to(objOther.vc2Place) > FLT_NEAR:
			continue
		arrPlace.append(objOther.vc2Place - vc2At)
		# Someone else walking gives way by half; someone standing or at a door doesn't.
		arrWay.append((objOther.vc2Speed + objWho.vc2Speed) * 0.5 if objOther.is_walking() and not objOther.bolStraight else objOther.vc2Speed)
		arrRoom.append(objWho.squeeze(FLT_BODY * 2.0) + 0.06)
	for vc3Thing: Vector3 in _arrThings:
		var vc2Thing := Vector2(vc3Thing.x, vc3Thing.y) - vc2At
		if vc2Thing.length() < FLT_NEAR * 0.6:
			arrPlace.append(vc2Thing)
			arrWay.append(Vector2.ZERO)
			arrRoom.append(objWho.squeeze(FLT_BODY) + vc3Thing.z + 0.04)
	if vc2Camera != Vector2.INF and vc2Camera.distance_to(vc2At) < FLT_NEAR * 0.6:
		arrPlace.append(vc2Camera - vc2At)
		arrWay.append(Vector2.ZERO)
		arrRoom.append(FLT_BODY + 0.4)
	if arrPlace.is_empty():
		return vc2Want
	var fltAhead := minf(FLT_AHEAD, fltGap / maxf(fltSpeed, 0.1)) # Nothing beyond where it's going matters.
	if _is_free(vc2Want, arrPlace, arrWay, arrRoom, fltAhead):
		return vc2Want
	var vc2Best := Vector2.ZERO
	var fltBest := _cost(Vector2.ZERO, vc2Want, objWho.vc2Speed, vc2At, arrPlace, arrWay, arrRoom, fltAhead)
	if objWho.is_held_up():
		fltBest += fltSpeed * 0.7 # Rather a long way round (a post right in front) than standing there.
	for fltShare: float in ARR_SPEEDS:
		for fltTurn: float in ARR_TURNS:
			var vc2Try := vc2Want.rotated(fltTurn) * fltShare
			var fltCost := _cost(vc2Try, vc2Want, objWho.vc2Speed, vc2At, arrPlace, arrWay, arrRoom, fltAhead)
			fltCost += absf(fltTurn) * (0.0 if fltTurn < 0.0 else 0.03) # When in doubt, all to the same side.
			if fltCost < fltBest:
				fltBest = fltCost
				vc2Best = vc2Try
	return vc2Best


## Where to head for to go a long way along the platform: a little further on, by whichever lane
## (distance from the track) has nobody standing in it, best the one they're in.
func _next_in_lane(vc2At: Vector2, vc2End: Vector2) -> Vector2:
	var fltWay := signf(vc2End.x - vc2At.x)
	# Who and what stands in the next few metres: place, room to pass.
	var arrStanding: Array[Vector3] = []
	for vc3Thing: Vector3 in _arrThings:
		var fltOn := (vc3Thing.x - vc2At.x) * fltWay
		if fltOn > -0.5 and fltOn < FLT_NEAR + 0.5:
			arrStanding.append(Vector3(vc3Thing.x, vc3Thing.y, FLT_BODY + vc3Thing.z + 0.05))
	for objOther: Walker in _arrWalkers:
		var fltOn := (objOther.vc2Place.x - vc2At.x) * fltWay
		if fltOn > -0.5 and fltOn < FLT_NEAR + 0.5 and objOther.visible and not objOther.is_walking() and objOther.vc2Place != vc2At:
			arrStanding.append(Vector3(objOther.vc2Place.x, objOther.vc2Place.y, FLT_BODY * 2.0 + 0.05))
	if vc2Camera != Vector2.INF:
		arrStanding.append(Vector3(vc2Camera.x, vc2Camera.y, FLT_BODY + 0.45))
	var fltAlong := absf(vc2End.x - vc2At.x)
	if fltAlong < FLT_LANE_END and _count_in_way(vc2At, vc2End, vc2End, arrStanding) == 0:
		return vc2End # Nearly there: straight to it.
	var fltBest := INF
	var vc2Best := vc2At
	for fltTurnAt: float in [0.5, 0.0]: # Slanting over to it, or first a step aside.
		for fltLane: float in ARR_LANES:
			var fltCost := absf(fltLane - vc2At.y) + absf(fltLane - vc2End.y) * 0.1 + (0.4 if fltTurnAt == 0.0 else 0.0)
			if fltCost >= fltBest:
				continue
			var vc2Turn := Vector2(vc2At.x + fltWay * minf(FLT_LANE_END, fltAlong) * fltTurnAt, fltLane)
			var vc2On := Vector2(vc2At.x + fltWay * minf(FLT_LANE_END * 1.5, fltAlong), fltLane)
			fltCost += 5.0 * float(_count_in_way(vc2At, vc2Turn, vc2On, arrStanding))
			if fltCost < fltBest:
				fltBest = fltCost
				vc2Best = vc2Turn if vc2Turn.distance_to(vc2At) > 0.3 else vc2On
	return vc2Best


## How many of arrStanding (place, room) are in the way from vc2At by vc2Turn to vc2On.
static func _count_in_way(vc2At: Vector2, vc2Turn: Vector2, vc2On: Vector2, arrStanding: Array[Vector3]) -> int:
	var intCount := 0
	for vc3Stands: Vector3 in arrStanding:
		var vc2Stands := Vector2(vc3Stands.x, vc3Stands.y)
		# (Right beside where they are or are going: just not nearer.)
		var fltRoom := minf(vc3Stands.z, minf(vc2Stands.distance_to(vc2At), vc2Stands.distance_to(vc2On)) - 0.02)
		if Geometry2D.get_closest_point_to_segment(vc2Stands, vc2At, vc2Turn).distance_to(vc2Stands) < fltRoom \
				or Geometry2D.get_closest_point_to_segment(vc2Stands, vc2Turn, vc2On).distance_to(vc2Stands) < fltRoom:
			intCount += 1
	return intCount


func _is_free(vc2Try: Vector2, arrPlace: PackedVector2Array, arrWay: PackedVector2Array, arrRoom: PackedFloat32Array, fltAhead: float) -> bool:
	for intI: int in arrPlace.size():
		if _time_to_hit(arrPlace[intI], vc2Try - arrWay[intI], arrRoom[intI]) < fltAhead:
			return false
	return true


func _cost(vc2Try: Vector2, vc2Want: Vector2, vc2Now: Vector2, vc2At: Vector2, arrPlace: PackedVector2Array, arrWay: PackedVector2Array, arrRoom: PackedFloat32Array, fltAhead: float) -> float:
	var fltCost := vc2Try.distance_to(vc2Want) + vc2Try.distance_to(vc2Now) * 0.25
	var vc2Soon := vc2At + vc2Try * 0.5
	if vc2Soon.distance_to(clamp_place(vc2Soon)) > 0.02 and vc2At.distance_to(clamp_place(vc2At)) < 0.02:
		fltCost += 3.0 # Off the platform.
	for intI: int in arrPlace.size():
		var fltHit := _time_to_hit(arrPlace[intI], vc2Try - arrWay[intI], arrRoom[intI])
		if fltHit < fltAhead:
			fltCost += 3.0 * (1.0 - fltHit / FLT_AHEAD) + 0.6
	return fltCost


## Seconds until two people touch, one of them vc2Place away, closing at vc2Closing (INF: never).
static func _time_to_hit(vc2Place: Vector2, vc2Closing: Vector2, fltRoom: float) -> float:
	var fltC := vc2Place.length_squared() - fltRoom * fltRoom
	var fltB := vc2Place.dot(vc2Closing)
	if fltC < 0.0:
		# Too close already: any way out is fine, and so is going past (keep_apart() sees to the rest).
		return 0.0 if fltB > 0.3 * vc2Place.length() * vc2Closing.length() else INF
	var fltA := vc2Closing.length_squared()
	if fltB <= 0.0 or fltA < 0.0001:
		return INF
	var fltRoot := fltB * fltB - fltA * fltC
	if fltRoot < 0.0:
		return INF
	return (fltB - sqrt(fltRoot)) / fltA


## True when someone is right in front of objWho on the way to vc2To (who waits a moment for them, at a door).
func is_blocked(objWho: Walker, vc2To: Vector2) -> bool:
	var vc2Way := (vc2To - objWho.vc2Place).normalized()
	for objOther: Walker in _arrWalkers:
		if objOther == objWho or not objOther.visible:
			continue
		var vc2Gap := objOther.vc2Place - objWho.vc2Place
		if vc2Gap.length() < FLT_BODY * 2.0 + 0.2 and vc2Gap.normalized().dot(vc2Way) > 0.5:
			return true
	return false


## objWho is held up on the way to vc2To: whoever stands about in front steps to the side.
func ask_to_make_way(objWho: Walker, vc2To: Vector2) -> void:
	var vc2Way := (vc2To - objWho.vc2Place).normalized()
	for objOther: Walker in _arrWalkers:
		var vc2Gap := objOther.vc2Place - objWho.vc2Place
		if objOther == objWho or vc2Gap.length() > FLT_ASK or vc2Gap.dot(vc2Way) < 0.0 or not objOther.can_make_way(objWho):
			continue
		var vc2Side := vc2Way.orthogonal() * (1.0 if vc2Gap.dot(vc2Way.orthogonal()) >= 0.0 else -1.0)
		for vc2Step: Vector2 in [vc2Side, vc2Side + vc2Way, vc2Way, -vc2Side + vc2Way, -vc2Side]:
			var vc2Try := objOther.vc2Place + vc2Step.normalized() * FLT_STEP_ASIDE
			if vc2Try.distance_to(clamp_place(vc2Try)) < 0.01 and _has_room(vc2Try, objOther):
				objOther.make_way(vc2Try)
				break


## True when objWho could stand at a place.
func _has_room(vc2Place: Vector2, objWho: Walker) -> bool:
	for vc3Thing: Vector3 in _arrThings:
		if vc2Place.distance_to(Vector2(vc3Thing.x, vc3Thing.y)) < FLT_BODY + vc3Thing.z:
			return false
	for objOther: Walker in _arrWalkers:
		if objOther != objWho and objOther.visible and vc2Place.distance_to(objOther.vc2Place) < FLT_BODY * 2.0:
			return false
	return true


## Where objWho really gets to when stepping to vc2To: not into anyone or anything.
func keep_apart(objWho: Walker, vc2To: Vector2) -> Vector2:
	var vc2At := vc2To
	for objOther: Walker in _arrWalkers:
		if objOther == objWho or not objOther.visible:
			continue
		vc2At = _push(vc2At, objOther.vc2Place, objWho.squeeze(FLT_BODY * 2.0))
	for vc3Thing: Vector3 in _arrThings:
		vc2At = _push(vc2At, Vector2(vc3Thing.x, vc3Thing.y), objWho.squeeze(FLT_BODY) + vc3Thing.z)
	return clamp_place(vc2At)


static func _push(vc2At: Vector2, vc2From: Vector2, fltRoom: float) -> Vector2:
	var vc2Gap := vc2At - vc2From
	var fltGap := vc2Gap.length()
	if fltGap >= fltRoom:
		return vc2At
	# (Exactly on top of it: out sideways.) A few centimetres a step, so nobody jumps.
	var vc2Way := vc2Gap / fltGap if fltGap > 0.001 else Vector2.RIGHT
	return vc2At + vc2Way * minf(fltRoom - fltGap, 0.06)
