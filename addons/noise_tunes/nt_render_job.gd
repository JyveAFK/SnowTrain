class_name NtRenderJob
extends RefCounted
## Plays one pattern into memory, tick by tick, as a tracker does: six ticks a row, and on each tick the
## effects set the pitch and volume of every channel. step() does a little at a time.

const FLT_TAIL: float = 1.6
## A sample is made for every so many keys, and pitched for those between.
const INT_ZONE: int = 5

var objSong: NtSong
var objPattern: NtPattern
var fltRate: float
## Samples made so far, shared by every job: patch -> {zone: NtSample}.
var dicSamples: Dictionary[Resource, Dictionary]
var arrToMake: Array[Array] = []
var objVoice: RefCounted
var arrPlaying: Array[Playing] = []
var pckOut: PackedVector2Array = PackedVector2Array()
var intTick: int = 0
var intFrames: int = 0
var intFrame: int = 0


## What a channel is doing.
class Playing:
	var objSample: NtSample
	var fltPosition: float = 0.0
	var fltNote: float = 0.0
	var fltTarget: float = 0.0
	var fltGlide: float = 0.0
	var fltVolume: float = 0.0
	var fltHeard: float = 0.0
	var bolReleased: bool = false
	var fltRelease: float = 0.0
	var intAge: int = 0


func _init(objNewSong: NtSong, objNewPattern: NtPattern, fltNewRate: float, dicNewSamples: Dictionary[Resource, Dictionary]) -> void:
	objSong = objNewSong
	objPattern = objNewPattern
	fltRate = fltNewRate
	dicSamples = dicNewSamples
	intFrames = objSong.row_frame(NtPattern.INT_ROWS, fltRate)
	pckOut.resize(intFrames + int(FLT_TAIL * fltRate))
	for objChannel: NtChannel in objPattern.arrChannels:
		arrPlaying.append(Playing.new())
		if not dicSamples.has(objChannel.resPatch):
			dicSamples[objChannel.resPatch] = {}
		var dicSeen: Dictionary[int, bool] = {}
		for intNote: int in objChannel.pckNotes:
			if intNote < 0:
				continue
			var intZone: int = _zone(objChannel.resPatch, intNote)
			if not dicSeen.has(intZone):
				dicSeen[intZone] = true
				arrToMake.append([objChannel.resPatch, intZone])


## Does a few milliseconds of work or less. True when the pattern is finished.
func step() -> bool:
	if objVoice != null:
		if objVoice.call("step"):
			var arrMade: Array = arrToMake.pop_front()
			dicSamples[arrMade[0]][arrMade[1]] = objVoice.get("objSample")
			objVoice = null
		return false
	if not arrToMake.is_empty():
		var resPatch: Resource = arrToMake[0][0]
		var intZone: int = arrToMake[0][1]
		if dicSamples[resPatch].has(intZone):
			arrToMake.pop_front()
		elif resPatch.get("resWav") != null:
			_wav_voice(resPatch)
		elif resPatch is NtDrumPatch:
			objVoice = NtDrumVoice.new(resPatch as NtDrumPatch, fltRate)
		else:
			objVoice = NtVoice.new(resPatch as NtPatch, intZone * INT_ZONE, fltRate)
		return false
	if _tick():
		return false
	objPattern.pckSound = pckOut.slice(0, intFrames)
	objPattern.pckTail = pckOut.slice(intFrames, maxi(intFrame, intFrames))
	return true


## A WAV is worked out once, and kept for the songs that follow.
func _wav_voice(resPatch: Resource) -> void:
	var resWav: NtWav = resPatch.get("resWav")
	var bolLoop: bool = resPatch is NtPatch and (resPatch as NtPatch).bolLoop
	var objMade: NtSample = resWav.objLooped if bolLoop else resWav.objOnce
	if objMade != null:
		dicSamples[resPatch][0] = objMade
	else:
		objVoice = NtWavVoice.new(resWav, resPatch is NtDrumPatch, bolLoop, fltRate)


func _zone(resPatch: Resource, intNote: int) -> int:
	return 0 if resPatch is NtDrumPatch or (resPatch as NtPatch).resWav != null else roundi(float(intNote) / float(INT_ZONE))


## One tick of every channel. False when there is nothing left to hear.
func _tick() -> bool:
	var intRow: int = floori(float(intTick) / float(NtPattern.INT_TICKS))
	var intPart: int = intTick % NtPattern.INT_TICKS
	var bolTail: bool = intRow >= NtPattern.INT_ROWS
	var intRowStart: int = objSong.row_frame(intRow, fltRate)
	var intRowEnd: int = objSong.row_frame(intRow + 1, fltRate)
	var intFrom: int = intRowStart + floori(float((intRowEnd - intRowStart) * intPart) / float(NtPattern.INT_TICKS))
	var intTo: int = intRowStart + floori(float((intRowEnd - intRowStart) * (intPart + 1)) / float(NtPattern.INT_TICKS))
	intTo = mini(intTo, pckOut.size())
	if intFrom >= intTo:
		return false
	var fltDuck: float = _duck(intTick)
	var bolHeard: bool = false
	for intChannel: int in arrPlaying.size():
		var objChannel: NtChannel = objPattern.arrChannels[intChannel]
		var objPlaying: Playing = arrPlaying[intChannel]
		if not bolTail:
			_read_row(objChannel, objPlaying, intRow, intPart)
		elif intPart == 0 and intRow == NtPattern.INT_ROWS:
			_release(objChannel, objPlaying)
		if objPlaying.objSample == null:
			continue
		bolHeard = true
		_mix(objChannel, objPlaying, intRow, intPart, intFrom, intTo, fltDuck, bolTail)
	intTick += 1
	intFrame = intTo
	return bolHeard or not bolTail


func _read_row(objChannel: NtChannel, objPlaying: Playing, intRow: int, intPart: int) -> void:
	var intNote: int = objChannel.pckNotes[intRow]
	var intFx: NtChannel.Fx = objChannel.pckFx[intRow] as NtChannel.Fx
	var intValue: int = objChannel.pckValues[intRow]
	if intPart == 0:
		if intNote == NtChannel.INT_OFF:
			_release(objChannel, objPlaying)
		elif intNote >= 0:
			objPlaying.fltVolume = objChannel.pckVolumes[intRow]
			objPlaying.fltTarget = float(intNote)
			if intFx == NtChannel.Fx.SLIDE_TO and objPlaying.objSample != null and not objPlaying.bolReleased:
				objPlaying.fltGlide = absf(objPlaying.fltTarget - objPlaying.fltNote) / maxf(float(intValue), 1.0)
			else:
				_strike(objChannel, objPlaying)
	if intFx == NtChannel.Fx.RETRIGGER and intPart > 0 and intPart % maxi(intValue, 1) == 0 and objPlaying.objSample != null:
		_strike(objChannel, objPlaying)
	if intFx == NtChannel.Fx.CUT and intPart == intValue:
		_release(objChannel, objPlaying)


func _strike(objChannel: NtChannel, objPlaying: Playing) -> void:
	var intNote: int = roundi(objPlaying.fltTarget)
	objPlaying.objSample = dicSamples[objChannel.resPatch][_zone(objChannel.resPatch, intNote)]
	objPlaying.fltNote = objPlaying.fltTarget
	objPlaying.fltGlide = 0.0
	objPlaying.fltPosition = 0.0
	objPlaying.bolReleased = false
	objPlaying.fltRelease = 1.0
	objPlaying.fltHeard = -1.0
	objPlaying.intAge = 0


func _release(objChannel: NtChannel, objPlaying: Playing) -> void:
	# Drums ring out by themselves.
	if objChannel.resPatch is NtPatch:
		objPlaying.bolReleased = true


## How loud a part is on this tick while the kick pushes it down (the sidechain "pump").
func _duck(intAtTick: int) -> float:
	if objPattern.fltPump <= 0.0:
		return 1.0
	var intSince: int = 999
	for intKick: int in objPattern.pckKicks:
		var intGap: int = intAtTick - intKick * NtPattern.INT_TICKS
		if intGap >= 0:
			intSince = mini(intSince, intGap)
	return 1.0 - objPattern.fltPump * pow(maxf(1.0 - float(intSince) / 20.0, 0.0), 1.5)


func _mix(objChannel: NtChannel, objPlaying: Playing, intRow: int, intPart: int, intFrom: int, intTo: int, fltDuck: float,
		bolTail: bool) -> void:
	var objSample: NtSample = objPlaying.objSample
	var fltNote: float = objPlaying.fltNote
	if objPlaying.fltGlide > 0.0:
		fltNote = move_toward(fltNote, objPlaying.fltTarget, objPlaying.fltGlide)
		objPlaying.fltNote = fltNote
	if not bolTail:
		var intValue: int = objChannel.pckValues[intRow]
		match objChannel.pckFx[intRow]:
			NtChannel.Fx.ARPEGGIO:
				match intPart % 3:
					1:
						fltNote += float(intValue >> 4)
					2:
						fltNote += float(intValue & 15)
			NtChannel.Fx.VIBRATO:
				fltNote += sin(float(objPlaying.intAge) * float(intValue >> 4) * 0.12) * float(intValue & 15) * 0.05
	objPlaying.intAge += 1
	var fltStep: float = objSample.fltStep
	if objChannel.resPatch is NtPatch:
		fltStep *= pow(2.0, (fltNote + objChannel.fltDetune - objSample.fltRootNote) / 12.0)
	elif not is_equal_approx(fltNote, 60.0):
		fltStep *= pow(2.0, (fltNote - 60.0) / 12.0)
	if objPlaying.bolReleased:
		var fltSeconds: float = (objChannel.resPatch as NtPatch).fltRelease
		objPlaying.fltRelease = maxf(objPlaying.fltRelease - float(intTo - intFrom) / fltRate / maxf(fltSeconds, 0.004), 0.0)
	var fltGoal: float = objPlaying.fltVolume * objChannel.fltGain * objSample.fltLevel * fltDuck * objPlaying.fltRelease * objPlaying.fltRelease
	# Volumes move smoothly through a tick; a new note starts at once.
	var fltLoud: float = fltGoal if objPlaying.fltHeard < 0.0 else objPlaying.fltHeard
	objPlaying.fltHeard = fltGoal
	var vc2Pan: Vector2 = Vector2(cos((objChannel.fltPan + 1.0) * PI * 0.25), sin((objChannel.fltPan + 1.0) * PI * 0.25))
	var vc2Loud: Vector2 = vc2Pan * fltLoud
	var vc2LoudStep: Vector2 = vc2Pan * ((fltGoal - fltLoud) / float(intTo - intFrom))
	var pckData: PackedFloat32Array = objSample.pckData
	var pckTo: PackedVector2Array = pckOut
	var fltAt: float = objPlaying.fltPosition
	var intAt: int = intFrom
	while intAt < intTo:
		# As many frames as fit before the sample ends or goes round.
		var intRun: int = mini(intTo - intAt, ceili((float(objSample.intEnd) - fltAt) / fltStep))
		for intOut: int in range(intAt, intAt + intRun):
			var intIndex: int = int(fltAt)
			var fltHere: float = pckData[intIndex]
			vc2Loud += vc2LoudStep
			pckTo[intOut] += vc2Loud * (fltHere + (pckData[intIndex + 1] - fltHere) * (fltAt - intIndex))
			fltAt += fltStep
		intAt += maxi(intRun, 0)
		if fltAt >= float(objSample.intEnd):
			if objSample.intLoopStart < 0:
				objPlaying.objSample = null
				return
			fltAt -= float(objSample.intEnd - objSample.intLoopStart)
	objPlaying.fltPosition = fltAt
	if objPlaying.fltRelease <= 0.0:
		objPlaying.objSample = null
