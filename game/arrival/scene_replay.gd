class_name SceneReplay
extends RefCounted
## Plays a stop's story (or its happiest moment) again, as often as you like: the Replay button on the
## StationPanel.
##
## It records and plays back. Whenever the scene calls film() for something that matters enough, what
## everyone on the platform does is written down a few times a second for as long as that lasts: where
## they are, which animation they play, what they carry and the pictures over their heads. play() then shows
## stand-ins (copies of them) doing the same, while the real ones wait, hidden. So nothing happens twice:
## nobody gets on again, no story moves on, no parcel is counted.
##
## What it keeps: every story moment of the stop (ArrivalCameras.FLT_STORY), one after the other; at a stop
## without any, the one moment that mattered most (a hug, a present, children playing).
##
## Drop it in: you don't; ArrivalScene makes one for each stop, hands film() on to it, and calls record()
## or step() every frame and clear() at the end. A new scene only needs to call ArrivalScene.film() with the
## seconds it lasts. It records the cast node's children, and what Walkers carry.

const FLT_HAPPY := ArrivalCameras.FLT_SOON # What matters less than this isn't worth playing again.
const FLT_EVERY := 0.05 # s between two pictures of the scene.
const FLT_SHORTEST := 1.5 # s; anything shorter isn't kept.
const FLT_LEAST := 6.0 # s a moment is recorded at least, and at most.
const FLT_LONGEST := 100.0
const FLT_END_SOON := 0.8 # s from end_soon() to the end.
const FLT_GONE := 10.0 # m from the camera at which people have gone.
const FLT_LOOK_AGAIN := 0.4 # s between tries to find a clear view of it.
const FLT_NEAR_CAMERA := 0.9 # m round the camera in which nobody is shown.
const INT_COPIES := 3 # Stand-ins made a frame at most, so that recording doesn't stutter.

var _nodCast: Node3D
var _objCameras: ArrivalCameras
var _fltPace := 1.0
var _arrKept: Array[Dictionary] = [] # The moments: {"matters", "frames", "cuts"}.
var _dicNow := {} # The one being recorded: the same and "left" (s), "time" (s).
var _dicCopies := {} # Instance id of a model (or thing) -> its stand-in.
var _fltNext := 0.0 # s until the next picture of the scene.
var _fltLookAgain := 0.0

var _bolPlaying := false
var _intMoment := 0
var _fltTime := 0.0
var _intCut := -1
var _nodStage: Node3D # The stand-ins' parent, while it plays.
var _dicMoves := {} # Instance id -> the stand-in's PersonMoves.
var _dicWasShown := {}


func setup(nodCast: Node3D, objCameras: ArrivalCameras, fltPace: float) -> void:
	_nodCast = nodCast
	_objCameras = objCameras
	_fltPace = fltPace


## Something is about to happen to arrWho round vc2At (see ArrivalCameras.film()): records it, if it
## matters more than what there is.
func film(strWhat: String, arrWho: Array[Walker], vc2At: Vector2, fltMatters: float, fltSeconds: float) -> void:
	if fltMatters < FLT_HAPPY or fltMatters >= ArrivalCameras.FLT_AT_ONCE:
		return
	var bolStory := fltMatters >= ArrivalCameras.FLT_STORY
	var fltLasts := clampf(fltSeconds / _fltPace, FLT_LEAST, FLT_LONGEST)
	var dicCut := {"what": strWhat, "who": arrWho.duplicate(), "at": vc2At, "since": 0.0, "view": [] as Array[Vector3]}
	if not _dicNow.is_empty():
		if bolStory and float(_dicNow.matters) >= ArrivalCameras.FLT_STORY:
			# The story goes on (or another one with it): the same recording, seen from a new place.
			# But not before the last view has been up long enough, and not at all while that has them on it.
			var arrCuts: Array = _dicNow.cuts
			var dicLast: Dictionary = arrCuts[-1]
			if str(dicLast.what) != strWhat or float(_dicNow.time) - float(dicLast.since) > ArrivalCameras.FLT_ONE_VIEW \
					or not arrWho.all(func(objWho: Walker) -> bool: return (dicLast.who as Array).has(objWho)):
				if float(dicLast.since) > float(_dicNow.time): # (That one hasn't come up yet: this one instead.)
					arrCuts.pop_back()
					dicCut.since = dicLast.since
				else:
					dicCut.since = maxf(float(_dicNow.time), float(dicLast.since) + _objCameras.fltLeast)
				arrCuts.append(dicCut)
			_dicNow.left = clampf(maxf(float(_dicNow.left), fltLasts), 0.0, maxf(FLT_LONGEST - float(_dicNow.time), 0.0))
			_fltLookAgain = 0.0
			return
		if fltMatters <= float(_dicNow.matters):
			return
	elif not bolStory and not _arrKept.is_empty() and fltMatters <= float(_arrKept[0].matters):
		return
	_dicNow = {"matters": fltMatters, "left": fltLasts, "time": 0.0, "frames": [] as Array[Dictionary], "cuts": [dicCut]}
	_fltNext = 0.0
	_fltLookAgain = 0.0


## The story is over: the recording ends a moment later, however long it was to go on.
func end_soon() -> void:
	if not _dicNow.is_empty():
		_dicNow.left = minf(float(_dicNow.left), FLT_END_SOON)


## True when there is something to play again.
func has_moment() -> bool:
	return not _arrKept.is_empty()


func is_playing() -> bool:
	return _bolPlaying


## What there is to play again, for the checks: what film() was told, in order.
func get_moments() -> Array[String]:
	var arrNames: Array[String] = []
	for dicMoment: Dictionary in _arrKept:
		for dicCut: Dictionary in dicMoment.cuts:
			arrNames.append(str(dicCut.what))
	return arrNames


## How long it all is (s).
func get_length() -> float:
	var fltAll := 0.0
	for dicMoment: Dictionary in _arrKept:
		fltAll += float(dicMoment.time)
	return fltAll


# ------------------------------------------------------------------ recording

## Every frame while the scene itself goes on.
func record(fltDelta: float) -> void:
	if _dicNow.is_empty() or _bolPlaying or not is_instance_valid(_nodCast):
		return
	_dicNow.left = float(_dicNow.left) - fltDelta
	_dicNow.time = float(_dicNow.time) + fltDelta
	_fltLookAgain -= fltDelta
	if _fltLookAgain <= 0.0:
		_fltLookAgain = FLT_LOOK_AGAIN
		_find_view((_dicNow.cuts as Array)[-1], false)
	_fltNext -= fltDelta
	if _fltNext <= 0.0:
		_fltNext = maxf(_fltNext + FLT_EVERY, 0.0)
		_take_picture()
	if float(_dicNow.left) <= 0.0:
		_keep()


## A clear view of a cut's people; with bolAny the best there is.
func _find_view(dicCut: Dictionary, bolAny: bool) -> void:
	if (dicCut.view as Array).is_empty():
		var arrWho: Array[Walker] = []
		for varWho: Variant in dicCut.who:
			if is_instance_valid(varWho):
				arrWho.append(varWho as Walker)
		dicCut.view = _objCameras.find_view(arrWho, dicCut.at, bolAny)


## Where everyone and everything is right now.
func _take_picture() -> void:
	var arrIds: Array[int] = []
	var arrWhere: Array[Transform3D] = []
	var arrMoves: Array[String] = []
	var arrNodes: Array[Node3D] = []
	for nodChild: Node in _nodCast.get_children():
		var nodThing := nodChild as Node3D
		if nodThing == null or not nodThing.visible or nodThing.is_queued_for_deletion():
			continue
		var objWalker := nodThing as Walker
		if objWalker == null:
			arrNodes.append(nodThing)
			arrWhere.append(nodThing.transform)
			arrMoves.append("")
			continue
		for nodPart: Node in objWalker.get_children(): # Their model, what they carry, their pictures.
			var nodOf := nodPart as Node3D
			if nodOf != null and nodOf.visible and not nodOf.is_queued_for_deletion():
				arrNodes.append(nodOf)
				arrWhere.append(objWalker.transform * nodOf.transform)
				arrMoves.append(objWalker.get_move() if nodOf == objWalker.nodModel else "")
	var intCopied := 0
	for nodOne: Node3D in arrNodes:
		var intId := nodOne.get_instance_id()
		arrIds.append(intId)
		if intCopied < INT_COPIES and not _dicCopies.has(intId):
			intCopied += 1
			_dicCopies[intId] = nodOne.duplicate(0) # (Without scripts and signals: it only has to look like them.)
	var dicCut: Dictionary = (_dicNow.cuts as Array)[_cut_at(_dicNow.cuts, float(_dicNow.time))]
	var vc3Mid := Vector3.ZERO
	var arrView: Array[Vector3] = dicCut.view
	var fltAway := INF # From the camera to the nearest of them (there may be no view yet).
	var arrThere: Array[Walker] = []
	for varWho: Variant in dicCut.who:
		if is_instance_valid(varWho) and (varWho as Walker).visible:
			vc3Mid += (varWho as Walker).position
			fltAway = minf(fltAway, (varWho as Walker).position.distance_to(arrView[0]) if not arrView.is_empty() else 0.0)
			arrThere.append(varWho as Walker)
	var vc3Look := vc3Mid / float(arrThere.size()) + Vector3.UP * ArrivalCameras.face_of(arrThere) if not arrThere.is_empty() else Vector3.INF
	# Over early once they've all gone off: indoors, or too far from the camera to see much of.
	if not (dicCut.who as Array).is_empty() and float(_dicNow.time) - float(dicCut.since) > FLT_LEAST and fltAway > FLT_GONE:
		_dicNow.left = 0.0
	(_dicNow.frames as Array).append({"time": _dicNow.time, "ids": arrIds, "where": arrWhere, "moves": arrMoves, "look": vc3Look})


## Which of a moment's cuts is on fltTime seconds into it.
static func _cut_at(arrCuts: Array, fltTime: float) -> int:
	var intCut := 0
	for intI: int in arrCuts.size():
		if float(arrCuts[intI].since) <= fltTime:
			intCut = intI
	return intCut


## The recording is over: keeps it, if it's worth it.
func _keep() -> void:
	var dicDone := _dicNow
	_dicNow = {}
	if float(dicDone.time) < FLT_SHORTEST or (dicDone.frames as Array).size() < 2:
		return
	for dicCut: Dictionary in dicDone.cuts:
		_find_view(dicCut, true)
	if float(dicDone.matters) < ArrivalCameras.FLT_STORY or (not _arrKept.is_empty() and float(_arrKept[0].matters) < ArrivalCameras.FLT_STORY):
		_arrKept.clear()
	_arrKept.append(dicDone)


# ------------------------------------------------------------------ playing it again

## Plays it from the beginning (also when it's playing already). False: there is nothing.
func play() -> bool:
	if not has_moment() or not is_instance_valid(_nodCast):
		return false
	_take_stage_down()
	_bolPlaying = true
	_nodCast.visible = false
	_nodCast.process_mode = Node.PROCESS_MODE_DISABLED # They wait where they are.
	_nodStage = Node3D.new()
	_nodStage.name = "Replay"
	_nodCast.get_parent().add_child(_nodStage)
	_nodStage.transform = _nodCast.transform
	for intId: int in _dicCopies:
		var nodCopy: Node3D = _dicCopies[intId]
		nodCopy.visible = false
		_nodStage.add_child(nodCopy)
	_intMoment = 0
	_start_moment()
	return true


## Every frame while it plays. False once it's over (and the scene is back).
func step(fltDelta: float) -> bool:
	if not _bolPlaying:
		return false
	if not is_instance_valid(_nodStage) or not is_instance_valid(_nodCast):
		_bolPlaying = false
		return false
	_fltTime += fltDelta
	if _fltTime >= float(_arrKept[_intMoment].time):
		_intMoment += 1
		if _intMoment >= _arrKept.size():
			stop()
			return false
		_start_moment()
	_show(fltDelta)
	return true


## Back to the scene as it was.
func stop() -> void:
	if not _bolPlaying:
		return
	_bolPlaying = false
	_take_stage_down()
	if is_instance_valid(_nodCast):
		_nodCast.visible = true
		_nodCast.process_mode = Node.PROCESS_MODE_INHERIT
	_objCameras.back()


## Stops it and forgets everything (the scene is over).
func clear() -> void:
	stop()
	for intId: int in _dicCopies:
		if is_instance_valid(_dicCopies[intId]):
			(_dicCopies[intId] as Node3D).free()
	_dicCopies.clear()
	_arrKept.clear()
	_dicNow = {}


func _start_moment() -> void:
	_fltTime = 0.0
	_intCut = -1
	_dicWasShown.clear()


## The stand-ins are kept for the next time.
func _take_stage_down() -> void:
	_dicMoves.clear()
	_dicWasShown.clear()
	if not is_instance_valid(_nodStage):
		_nodStage = null
		return
	for nodCopy: Node in _nodStage.get_children():
		_nodStage.remove_child(nodCopy)
	_nodStage.queue_free()
	_nodStage = null


## Everyone where they were at _fltTime, in between two pictures.
func _show(fltDelta: float) -> void:
	var dicMoment := _arrKept[_intMoment]
	var arrFrames: Array[Dictionary] = dicMoment.frames
	var intAt := 0
	while intAt < arrFrames.size() - 1 and float(arrFrames[intAt + 1].time) <= _fltTime:
		intAt += 1
	var dicA := arrFrames[intAt]
	var intB := mini(intAt + 1, arrFrames.size() - 1)
	var dicB := arrFrames[intB]
	var fltShare := clampf(inverse_lerp(float(dicA.time), float(dicB.time), _fltTime), 0.0, 1.0) if intB != intAt else 0.0
	_look(dicMoment, (dicA.look as Vector3), fltDelta)
	var vc3Camera := _objCameras.get_place()
	var dicShown := {}
	var arrIds: Array[int] = dicA.ids
	var arrIdsB: Array[int] = dicB.ids
	for intI: int in arrIds.size():
		var intId := arrIds[intI]
		var nodCopy: Node3D = _dicCopies.get(intId)
		if nodCopy == null:
			continue
		var trnAt: Transform3D = dicA.where[intI]
		var intThen := intI if intI < arrIdsB.size() and arrIdsB[intI] == intId else arrIdsB.find(intId)
		if intThen >= 0:
			trnAt = _between(trnAt, dicB.where[intThen], fltShare)
		if Vector2(trnAt.origin.x - vc3Camera.x, trnAt.origin.z - vc3Camera.z).length() < FLT_NEAR_CAMERA:
			continue
		nodCopy.transform = trnAt
		nodCopy.visible = true
		dicShown[intId] = true
		if not _dicWasShown.has(intId):
			_begin_again(nodCopy)
		if str(dicA.moves[intI]) != "":
			if not _dicMoves.has(intId):
				_dicMoves[intId] = PersonMoves.new(nodCopy)
			(_dicMoves[intId] as PersonMoves).play(str(dicA.moves[intI]))
	for intId: int in _dicCopies:
		if not dicShown.has(intId):
			(_dicCopies[intId] as Node3D).visible = false
	_dicWasShown = dicShown


## Between two places, turns and sizes, without Transform3D.interpolate_with()'s trouble with tiny ones.
static func _between(trnA: Transform3D, trnB: Transform3D, fltShare: float) -> Transform3D:
	return Transform3D(trnA.basis.x.lerp(trnB.basis.x, fltShare), trnA.basis.y.lerp(trnB.basis.y, fltShare),
			trnA.basis.z.lerp(trnB.basis.z, fltShare), trnA.origin.lerp(trnB.origin, fltShare))


## The view: the cut that was on then, following the same people.
func _look(dicMoment: Dictionary, vc3Look: Vector3, fltDelta: float) -> void:
	var arrCuts: Array = dicMoment.cuts
	var intCut := _cut_at(arrCuts, _fltTime)
	if intCut != _intCut:
		_intCut = intCut
		_objCameras.show_again(str(arrCuts[intCut].what), arrCuts[intCut].view, float(dicMoment.time) - _fltTime)
	_objCameras.follow(vc3Look, fltDelta)


## Bubbles and such start over.
func _begin_again(nodCopy: Node3D) -> void:
	if nodCopy is CPUParticles3D:
		(nodCopy as CPUParticles3D).restart()
	elif nodCopy is GPUParticles3D:
		(nodCopy as GPUParticles3D).restart()
