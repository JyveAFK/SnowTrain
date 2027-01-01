class_name NtAmbiencePlayer
extends Node
## Plays an NtAmbience, and fades from one to the next. They are made on a thread of their own, or a little each frame where there
## are none, and kept for when the player comes back. Until one is ready there is nothing to hear, and nothing waits for it.
## NoiseTunes has one of these and runs it; it also works alone: add it, set resWanted and fltDb.

const STR_BUS: String = "TunesAmbience"
const FLT_SILENT_DB: float = -60.0
## Brings the loops up to where the tunes are, about -15.7 dB on average.
const FLT_LEVEL_DB: float = 4.3

## What is to be heard now; null is nothing.
var resWanted: NtAmbience
## The low note of the song's key, which the ambience is tuned to.
var intKey: int = NtAmbienceJob.INT_KEY
## How loud: 0 is as loud as a tune.
var fltDb: float = -16.0
var fltFadeSeconds: float = 6.0
## Shuts out the high end, 0 to 1.
var fltMuffled: float = 0.0
## How many are kept, at 2 to 3 MB for each layer.
var intKeep: int = 4
## Where there are no threads: how long a frame may be held up, milliseconds, and whether to leave this one alone.
var fltFrameMs: float = 2.0
var bolHold: bool = false

## The finished ones, the latest used last.
var dicMade: Dictionary[NtAmbience, NtAmbienceJob] = {}
var arrQueue: Array[NtAmbience] = []
var objJob: NtAmbienceJob
var objThread: Thread
var bolQuit: bool = false
var bolHeld: bool = false
var arrHeard: Array[Heard] = []
var fltDbNow: float = -60.0
var fxLow: AudioEffectLowPassFilter


## An ambience in one key, on its way in or out.
class Heard:
	var resAmbience: NtAmbience
	var intKey: int = 0
	var arrPlayers: Array[AudioStreamPlayer] = []
	var pckDb: PackedFloat32Array
	var fltShare: float = 0.0
	## It waited for one in another key to go.
	var bolTurn: bool = false


func _ready() -> void:
	fltDbNow = fltDb
	var intBus: int = NoiseTunes._make_bus(STR_BUS, "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master")
	if AudioServer.get_bus_effect_count(intBus) == 0:
		AudioServer.add_bus_effect(intBus, AudioEffectLowPassFilter.new())
	fxLow = AudioServer.get_bus_effect(intBus, 0) as AudioEffectLowPassFilter


func _exit_tree() -> void:
	bolQuit = true
	if objThread != null:
		objThread.wait_to_finish()
		objThread = null


## Has one made ahead of time, such as for the area next door.
func prepare(resAmbience: NtAmbience) -> void:
	if resAmbience != null and not dicMade.has(resAmbience) and not arrQueue.has(resAmbience):
		arrQueue.append(resAmbience)


func is_made(resAmbience: NtAmbience) -> bool:
	return dicMade.has(resAmbience)


## Whether there is any ambience playing that is here to stay.
func is_heard() -> bool:
	return resWanted != null and not arrHeard.is_empty() and arrHeard.back().resAmbience == resWanted


## Whether it has finished fading in.
func is_full() -> bool:
	return is_heard() and arrHeard.back().fltShare >= 1.0


## Holds what is playing where it is, or lets it go on.
func hold(bolTo: bool) -> void:
	bolHeld = bolTo
	for objOne: Heard in arrHeard:
		for nodPlayer: AudioStreamPlayer in objOne.arrPlayers:
			nodPlayer.stream_paused = bolTo


## Stops at once, without a fade.
func silence() -> void:
	for objOne: Heard in arrHeard:
		for nodPlayer: AudioStreamPlayer in objOne.arrPlayers:
			nodPlayer.queue_free()
	arrHeard.clear()


func _process(fltDelta: float) -> void:
	_work()
	if bolHeld:
		return
	_choose()
	_mix(fltDelta)


# ---------------------------------------------------------------- making it

func _work() -> void:
	if objThread != null:
		if objThread.is_alive():
			return
		objThread.wait_to_finish()
		objThread = null
		_job_done()
	if objJob == null:
		var resNext: NtAmbience = _next()
		if resNext == null:
			return
		objJob = NtAmbienceJob.new(resNext)
	if OS.has_feature("threads"):
		objThread = Thread.new()
		objThread.start(_run_job.bind(objJob), Thread.PRIORITY_LOW)
		return
	if bolHold:
		return
	var intUntil: int = Time.get_ticks_usec() + int(fltFrameMs * 1000.0)
	while Time.get_ticks_usec() < intUntil:
		if objJob.step():
			_job_done()
			return


## What is wanted now goes before what was asked for ahead of time.
func _next() -> NtAmbience:
	if resWanted != null and not dicMade.has(resWanted):
		return resWanted
	while not arrQueue.is_empty():
		var resNext: NtAmbience = arrQueue.pop_front()
		if not dicMade.has(resNext):
			return resNext
	return null


func _run_job(objRun: NtAmbienceJob) -> void:
	while not bolQuit and not objRun.step():
		pass


func _job_done() -> void:
	dicMade[objJob.resAmbience] = objJob
	objJob = null
	for resOld: NtAmbience in dicMade.keys():
		if dicMade.size() <= maxi(intKeep, 1):
			break
		if resOld != resWanted:
			dicMade.erase(resOld)


# ---------------------------------------------------------------- playing it

## Brings in what is wanted, if it is made and not the last one brought in already.
func _choose() -> void:
	if resWanted == null or not dicMade.has(resWanted):
		return
	if not arrHeard.is_empty() and arrHeard.back().resAmbience == resWanted and arrHeard.back().intKey == intKey:
		return
	var objMade: NtAmbienceJob = dicMade[resWanted]
	dicMade.erase(resWanted)
	dicMade[resWanted] = objMade
	for objOld: Heard in arrHeard:
		if objOld.resAmbience == resWanted and objOld.intKey == intKey:
			# Still on its way out: it turns round.
			arrHeard.erase(objOld)
			arrHeard.append(objOld)
			return
	var objNew: Heard = Heard.new()
	objNew.resAmbience = resWanted
	objNew.intKey = intKey
	objNew.pckDb = objMade.pckDb
	for sndLoop: AudioStreamWAV in objMade.arrLoops:
		var nodPlayer: AudioStreamPlayer = AudioStreamPlayer.new()
		nodPlayer.stream = sndLoop
		nodPlayer.bus = STR_BUS
		# Streamed: the web would copy the whole loop at once for a sample, and leave out the effects.
		nodPlayer.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		nodPlayer.volume_db = FLT_SILENT_DB
		nodPlayer.pitch_scale = pow(2.0, float(intKey - NtAmbienceJob.INT_KEY) / 12.0)
		add_child(nodPlayer)
		nodPlayer.play(randf() * sndLoop.get_length())
		objNew.arrPlayers.append(nodPlayer)
	arrHeard.append(objNew)


func _mix(fltDelta: float) -> void:
	fltDbNow = move_toward(fltDbNow, fltDb, fltDelta * 12.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(STR_BUS), FLT_LEVEL_DB + fltDbNow)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(STR_BUS), 0, fltMuffled > 0.001)
	fxLow.cutoff_hz = NoiseTunes.FLT_OPEN_HZ * pow(400.0 / NoiseTunes.FLT_OPEN_HZ, fltMuffled)
	var objLast: Heard = null
	if resWanted != null and not arrHeard.is_empty():
		objLast = arrHeard.back() if arrHeard.back().resAmbience == resWanted else null
	# Two keys at once would clash: the old one is gone before the new one comes in, each in half the time.
	var bolClash: bool = false
	for objOne: Heard in arrHeard:
		bolClash = bolClash or (objLast != null and objOne.intKey != objLast.intKey)
	for objOne: Heard in arrHeard.duplicate():
		var fltStep: float = fltDelta / maxf(fltFadeSeconds, 0.01) * (2.0 if objOne.bolTurn or bolClash else 1.0)
		if bolClash and objOne == objLast:
			objOne.bolTurn = true
			objOne.fltShare = move_toward(objOne.fltShare, 0.0, fltStep)
		else:
			objOne.fltShare = move_toward(objOne.fltShare, 1.0 if objOne == objLast else 0.0, fltStep)
		if objOne.fltShare <= 0.0 and objOne != objLast:
			for nodPlayer: AudioStreamPlayer in objOne.arrPlayers:
				nodPlayer.queue_free()
			arrHeard.erase(objOne)
			continue
		for intLayer: int in objOne.arrPlayers.size():
			objOne.arrPlayers[intLayer].volume_db = maxf(objOne.pckDb[intLayer] + linear_to_db(sin(objOne.fltShare * PI * 0.5)), FLT_SILENT_DB)
