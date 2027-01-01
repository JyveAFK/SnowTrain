class_name NtAmbienceJob
extends RefCounted
## Makes the loops of an NtAmbience: plays each layer's notes once into a short clip, and stretches that. step() does a little at a
## time.

const FLT_RATE: float = 16000.0
## The key it is made in, the middle of those NtComposer picks from. It is played faster or slower for the others.
const INT_KEY: int = 38
const INT_PIECE: int = 1024
## Left out at the start, where a note is still coming up, seconds.
const FLT_SKIP: float = 0.3

var resAmbience: NtAmbience
var arrLoops: Array[AudioStreamWAV] = []
## The levels to play the loops at, dB, so that together they are as loud as any other ambience.
var pckDb: PackedFloat32Array = PackedFloat32Array()
var arrToDo: Array[NtAmbienceLayer] = []
var arrVoices: Array[RefCounted] = []
var intVoice: int = 0
var pckClip: PackedFloat32Array = PackedFloat32Array()
var intAt: int = 0
var objStretch: NtStretch


func _init(resNewAmbience: NtAmbience) -> void:
	resAmbience = resNewAmbience
	var fltPower: float = 0.0
	for resLayer: NtAmbienceLayer in resAmbience.arrLayers:
		if resLayer == null or resLayer.notes().is_empty() or (resLayer.resPatch == null and (resLayer.resWav == null or resLayer.resWav.sndWav == null)):
			continue
		arrToDo.append(resLayer)
		pckDb.append(resLayer.fltDb)
		fltPower += db_to_linear(resLayer.fltDb * 2.0)
	for intLayer: int in pckDb.size():
		pckDb[intLayer] += resAmbience.fltDb - linear_to_db(sqrt(fltPower))


## True once every loop is made.
func step() -> bool:
	if arrToDo.is_empty():
		return true
	var resLayer: NtAmbienceLayer = arrToDo[0]
	if objStretch != null:
		if objStretch.step():
			arrLoops.append(objStretch.sndLoop)
			objStretch = null
			arrToDo.pop_front()
	elif arrVoices.is_empty():
		_start(resLayer)
	elif intVoice < arrVoices.size():
		if arrVoices[intVoice].call("step"):
			intVoice += 1
	elif _mix(resLayer):
		objStretch = NtStretch.new(pckClip, FLT_RATE, resLayer, hash([resAmbience.strName, arrLoops.size()]))
		arrVoices.clear()
	return false


func _start(resLayer: NtAmbienceLayer) -> void:
	intVoice = 0
	intAt = 0
	pckClip = PackedFloat32Array()
	pckClip.resize(NtStretch.clip_frames(resLayer, FLT_RATE))
	if resLayer.resWav != null and resLayer.resWav.sndWav != null:
		# A copy, as the tune may be working out the same WAV on its own thread.
		arrVoices.append(NtWavVoice.new(resLayer.resWav.duplicate() as NtWav, false, true, FLT_RATE))
		return
	for intNote: int in resLayer.notes():
		arrVoices.append(NtVoice.new(resLayer.resPatch, INT_KEY + intNote, FLT_RATE))


## Adds up the notes, some frames at a time.
func _mix(resLayer: NtAmbienceLayer) -> bool:
	var intStop: int = mini(intAt + INT_PIECE, pckClip.size())
	var pckNotes: PackedInt32Array = resLayer.notes()
	for intNote: int in pckNotes.size():
		var objSample: NtSample = arrVoices[mini(intNote, arrVoices.size() - 1)].get("objSample")
		var fltStep: float = objSample.fltStep * pow(2.0, (float(INT_KEY + pckNotes[intNote]) - objSample.fltRootNote) / 12.0)
		# A sound with more in it than fits here is averaged, or it would whistle.
		var intOver: int = clampi(ceili(fltStep), 1, 8)
		var fltPart: float = fltStep / float(intOver)
		var fltLevel: float = objSample.fltLevel / float(intOver)
		for intHere: int in range(intAt, intStop):
			var fltFrom: float = (float(intHere) + FLT_SKIP * FLT_RATE) * fltStep
			var fltSum: float = 0.0
			for intPart: int in intOver:
				fltSum += _sample_at(objSample, fltFrom + fltPart * float(intPart))
			pckClip[intHere] += fltSum * fltLevel
	intAt = intStop
	return intAt >= pckClip.size()


func _sample_at(objSample: NtSample, fltPosition: float) -> float:
	var fltIn: float = fltPosition
	if fltIn >= float(objSample.intEnd):
		# A sound that plays once is struck again: stretched, that is not heard.
		var fltStart: float = float(maxi(objSample.intLoopStart, 0))
		fltIn = fltStart + fmod(fltIn - fltStart, float(objSample.intEnd) - fltStart)
	var intFrame: int = int(fltIn)
	return lerpf(objSample.pckData[intFrame], objSample.pckData[intFrame + 1], fltIn - float(intFrame))
