class_name NtWavVoice
extends RefCounted
## Turns an NtWav into a sample the tracker can play in tune: takes out any offset, finds its pitch, finds a loop for held
## notes, and evens out its loudness. A piece at a time, like NtVoice.

## The stages, in order.
enum Stage { READ, MIX, CENTRE, PITCH, TUNE, LOUD, LOOP, MEASURE, FINISH }
## The highest and lowest notes looked for, as frames in one wave.
const INT_SHORTEST: int = 6
const INT_LONGEST: int = 2400
const INT_WINDOW: int = 2048
## Only every so many frames are compared: enough to tell, and that much quicker.
const INT_SKIP: int = 3
const INT_LAGS: int = 16
## Frames gone over in one step, and the most of a file that is used, seconds.
const INT_PIECE: int = 6000
const FLT_LONGEST: float = 12.0
## The sound is split into this many parts to see where it is loud.
const INT_PARTS: int = 24
## Below this likeness of one wave to the next, it has no pitch to speak of.
const FLT_PITCHED: float = 0.5
## A loop no shorter than this, seconds, or it buzzes; up to FLT_LONG, longer ones are liked better.
const FLT_LOOP: float = 0.14
const FLT_LONG: float = 0.5
## How many ends for a loop are tried, back over this share of the sound, and about how many starts for each.
const INT_ENDS: int = 12
const FLT_ENDS: float = 0.4
const INT_STARTS: int = 40
## How loud a sample is made, on average over its loud part, and how far its peaks may go over 1 for that.
const FLT_LOUD: float = 0.68
const FLT_MOST: float = 2.4

var resWav: NtWav
var bolDrum: bool = false
var bolLoop: bool = false
var fltOutRate: float = 32000.0
var fltRate: float = 44100.0
var objSample: NtSample = NtSample.new()
var intStage: Stage = Stage.READ
var pckIn: PackedFloat32Array = PackedFloat32Array()
var intLength: int = 0
## How far the stage has got, and what it has added up.
var intAt: int = 0
## Frames left out at the start.
var intSkipped: int = 0
var pckBoth: PackedVector2Array = PackedVector2Array()
var fltSum: float = 0.0
var fltPeak: float = 0.0001
var fltLoudest: float = 0.0001
var pckLoud: PackedFloat32Array = PackedFloat32Array()
var intMany: int = 1
## Where the pitch is looked for, how likely each length of wave is, and the one it settles on, in frames.
var intFrom: int = 0
var intWindow: int = 0
var intLag: int = INT_SHORTEST
var intLastLag: int = 0
var pckLikely: PackedFloat32Array = PackedFloat32Array()
var fltWave: float = 0.0
var bolSure: bool = true
var intEnd: int = 0
var intLastEnd: int = 0
var intFade: int = 0
var intWaves: int = 0
var fltBest: float = -9.0
var intBestStart: int = -1
var intBestEnd: int = 0
var fltBestScore: float = -9.0
var intTriedEnds: int = 0


func _init(resNewWav: NtWav, bolNewDrum: bool, bolNewLoop: bool, fltNewOutRate: float) -> void:
	resWav = resNewWav
	bolDrum = bolNewDrum
	bolLoop = bolNewLoop
	fltOutRate = fltNewOutRate


func step() -> bool:
	match intStage:
		Stage.READ:
			_read()
			_go_to(Stage.MIX)
		Stage.MIX:
			if _mix_down():
				_go_to(Stage.CENTRE)
		Stage.CENTRE:
			if _centre():
				_go_to(Stage.MEASURE if bolDrum or intLength < INT_SHORTEST * 8 else Stage.PITCH)
		Stage.PITCH:
			if _look_for_pitch():
				_pick_wave()
				_go_to(Stage.TUNE)
		Stage.TUNE:
			if _tune():
				_go_to(Stage.LOUD if bolLoop else Stage.MEASURE)
		Stage.LOUD:
			if _find_loud():
				_start_loop()
				_go_to(Stage.LOOP)
		Stage.LOOP:
			if _look_for_loop():
				_go_to(Stage.MEASURE)
		Stage.MEASURE:
			if _measure():
				_go_to(Stage.FINISH)
		Stage.FINISH:
			_finish()
			return true
	return false


func _go_to(intNext: Stage) -> void:
	intStage = intNext
	intAt = 0


## The file's own frames, whatever way Godot has packed them.
func _read() -> void:
	var fltFileRate: float = AudioServer.get_mix_rate()
	if resWav.sndWav is AudioStreamWAV:
		fltFileRate = float((resWav.sndWav as AudioStreamWAV).mix_rate)
	fltRate = float(resWav.intRate) if resWav.intRate > 0 else fltFileRate
	var objPlayback: AudioStreamPlayback = resWav.sndWav.instantiate_playback()
	objPlayback.start()
	var intFrames: int = int(minf(resWav.sndWav.get_length(), FLT_LONGEST) * fltFileRate)
	pckBoth = objPlayback.mix_audio(AudioServer.get_mix_rate() / fltFileRate, intFrames)
	objPlayback.stop()
	pckIn.resize(pckBoth.size())


func _mix_down() -> bool:
	var intStop: int = mini(intAt + INT_PIECE, pckBoth.size())
	for intHere: int in range(intAt, intStop):
		var fltHere: float = (pckBoth[intHere].x + pckBoth[intHere].y) * 0.5
		pckIn[intHere] = fltHere
		fltSum += fltHere
	intAt = intStop
	return intAt >= pckBoth.size()


## Takes out the offset some old samples have, then anything before the sound starts.
func _centre() -> bool:
	var fltOffset: float = fltSum / maxf(float(pckBoth.size()), 1.0)
	var intStop: int = mini(intAt + INT_PIECE, pckIn.size())
	for intHere: int in range(intAt, intStop):
		pckIn[intHere] -= fltOffset
		fltPeak = maxf(fltPeak, absf(pckIn[intHere]))
	intAt = intStop
	if intAt < pckIn.size():
		return false
	pckBoth = PackedVector2Array()
	var intStart: int = 0
	while intStart < pckIn.size() and absf(pckIn[intStart]) < fltPeak * 0.02:
		intStart += 1
	pckIn = pckIn.slice(intStart)
	intSkipped = intStart
	intLength = pckIn.size()
	# Past the attack, where the note is steady.
	intFrom = floori(float(intLength) * 0.15)
	intWindow = mini(INT_WINDOW, floori(float(intLength - intFrom) * 0.5))
	intLastLag = mini(INT_LONGEST, intLength - intFrom - intWindow - 1)
	return true


## How alike the sound is to itself intBy frames later: 1 is the same.
func _likeness(intStart: int, intBy: int, intOver: int, intSkip: int) -> float:
	var fltSame: float = 0.0
	var fltAll: float = 0.000001
	for intHere: int in range(intStart, intStart + intOver, intSkip):
		var fltA: float = pckIn[intHere]
		var fltB: float = pckIn[intHere + intBy]
		fltSame += fltA * fltB
		fltAll += fltA * fltA + fltB * fltB
	return 2.0 * fltSame / fltAll


func _look_for_pitch() -> bool:
	if resWav.fltNote > 0.0:
		return true
	for intTimes: int in INT_LAGS:
		if intLag > intLastLag:
			return true
		pckLikely.append(_likeness(intFrom, intLag, intWindow, INT_SKIP))
		intLag += 1
	return false


## Picks the shortest wave that is nearly as likely as the likeliest.
func _pick_wave() -> void:
	if resWav.fltNote > 0.0:
		fltWave = fltRate / (440.0 * pow(2.0, (resWav.fltNote - 69.0) / 12.0))
		return
	# A sound is like itself a frame later too: start after it has first stopped being.
	var intFirst: int = 0
	while intFirst < pckLikely.size() and pckLikely[intFirst] > 0.0:
		intFirst += 1
	var fltTop: float = 0.0
	for intTry: int in range(intFirst, pckLikely.size()):
		fltTop = maxf(fltTop, pckLikely[intTry])
	if fltTop < FLT_PITCHED:
		push_warning("NoiseTunes: no clear note in a WAV (%s). Set its fltNote." % resWav.sndWav.resource_path)
		fltWave = fltRate / 261.63
		bolSure = false
		return
	for intTry: int in range(maxi(intFirst, 1), pckLikely.size() - 1):
		if pckLikely[intTry] >= fltTop * 0.92 and pckLikely[intTry] >= pckLikely[intTry - 1] and pckLikely[intTry] >= pckLikely[intTry + 1]:
			fltWave = float(intTry + INT_SHORTEST)
			break
	if fltWave <= 0.0:
		fltWave = fltRate / 261.63
		bolSure = false
		return


## Measures the wave over twice as many of them each time, for its exact length.
func _tune() -> bool:
	if resWav.fltNote > 0.0 or not bolSure:
		return true
	var intNear: int = roundi(fltWave * float(intMany))
	if intMany > 1 and (intFrom + intWindow + intNear + 2 >= intLength or intNear > intWindow):
		return true
	var fltBefore: float = _likeness(intFrom, intNear - 1, intWindow, 1)
	var fltHere: float = _likeness(intFrom, intNear, intWindow, 1)
	var fltAfter: float = _likeness(intFrom, intNear + 1, intWindow, 1)
	var fltBend: float = fltBefore - 2.0 * fltHere + fltAfter
	if fltHere < FLT_PITCHED or fltBend >= 0.0:
		return true
	fltWave = (float(intNear) + clampf(0.5 * (fltBefore - fltAfter) / fltBend, -1.0, 1.0)) / float(intMany)
	intMany *= 2
	return false


## How loud each part of the sound is, one part at a time.
func _find_loud() -> bool:
	var intPart: int = maxi(floori(float(intLength) / float(INT_PARTS)), 1)
	var intStop: int = mini(intAt + intPart, intLength)
	var fltPart: float = 0.0
	for intHere: int in range(intAt, intStop):
		fltPart += pckIn[intHere] * pckIn[intHere]
	pckLoud.append(fltPart)
	intAt = intStop
	return pckLoud.size() >= INT_PARTS


## A loop ends before the sound has died away.
func _start_loop() -> void:
	var sndFile: AudioStreamWAV = resWav.sndWav as AudioStreamWAV
	if sndFile != null and sndFile.loop_mode != AudioStreamWAV.LOOP_DISABLED and sndFile.loop_end > sndFile.loop_begin:
		intBestStart = clampi(sndFile.loop_begin - intSkipped, 0, intLength - 3)
		intBestEnd = clampi(sndFile.loop_end - intSkipped, intBestStart + 2, intLength)
		intWaves = -1
		return
	var fltMost: float = 0.0
	for fltPart: float in pckLoud:
		fltMost = maxf(fltMost, fltPart)
	var intLast: int = INT_PARTS - 1
	while intLast > 8 and pckLoud[intLast] < fltMost * 0.12:
		intLast -= 1
	var intPart: int = maxi(floori(float(intLength) / float(INT_PARTS)), 1)
	intLastEnd = mini((intLast + 1) * intPart, intLength - 2)
	intEnd = intLastEnd
	intFade = clampi(roundi(fltWave * 4.0), int(fltRate * 0.03), maxi(floori(float(intEnd) * 0.25), 2))
	intWaves = maxi(ceili(fltRate * FLT_LOOP / fltWave), 1)


## Tries loops of more and more whole waves, from one end after another, for the one whose start looks most like its end.
func _look_for_loop() -> bool:
	if intWaves < 0:
		intEnd = intBestEnd
		return true
	var intStart: int = intEnd - roundi(fltWave * float(intWaves))
	if intStart - 2 < intFade:
		intTriedEnds += 1
		if intTriedEnds < INT_ENDS:
			intEnd = intLastEnd - floori(float(intLastEnd * intTriedEnds) * FLT_ENDS / float(INT_ENDS))
			intWaves = maxi(ceili(fltRate * FLT_LOOP / fltWave), 1)
			return false
		if intBestStart < 0:
			# Too short for that: all of it but the start.
			intBestEnd = intLastEnd
			intBestStart = clampi(intBestEnd - maxi(roundi(fltWave * floorf(float(intBestEnd - intFade) / fltWave)), 2), intFade, intBestEnd - 2)
			fltBest = 0.0
		intEnd = intBestEnd
		_join()
		return true
	for intOff: int in range(-2, 3):
		var intTry: int = intStart + intOff
		var fltLike: float = _likeness(intTry - intFade, intEnd - intTry, intFade, maxi(floori(float(intFade) / 256.0), 1))
		var fltScore: float = fltLike + 0.15 * minf(float(intEnd - intTry) / fltRate / FLT_LONG, 1.0)
		if fltScore > fltBestScore:
			fltBestScore = fltScore
			fltBest = fltLike
			intBestStart = intTry
			intBestEnd = intEnd
	intWaves += maxi(floori(float(intLastEnd) / fltWave / float(INT_STARTS)), 1)
	return false


## The end of the loop fades into what comes before its start.
func _join() -> void:
	for intIn: int in intFade:
		var fltShare: float = float(intIn) / float(intFade)
		var intTo: int = intEnd - intFade + intIn
		# Two sounds that are not alike add up to less: keep it as loud all the way.
		var fltBoth: float = (1.0 - fltShare) * (1.0 - fltShare) + fltShare * fltShare + 2.0 * fltShare * (1.0 - fltShare) * maxf(fltBest, 0.0)
		pckIn[intTo] = (pckIn[intTo] * (1.0 - fltShare) + pckIn[intBestStart - intFade + intIn] * fltShare) / sqrt(fltBoth)


func _measure() -> bool:
	if intAt == 0:
		fltPeak = 0.0001
		fltSum = 0.0
		if intBestStart < 0:
			intEnd = intLength
			var intOut: int = mini(int(0.004 * fltRate), intLength)
			for intBack: int in intOut:
				pckIn[intLength - 1 - intBack] *= float(intBack) / float(intOut)
	var intPart: int = maxi(int(fltRate * 0.12), 1)
	var intStop: int = mini(intAt + INT_PIECE, intEnd)
	for intHere: int in range(intAt, intStop):
		var fltHere: float = pckIn[intHere]
		fltPeak = maxf(fltPeak, absf(fltHere))
		fltSum += fltHere * fltHere
		if intHere >= intPart:
			fltSum -= pckIn[intHere - intPart] * pckIn[intHere - intPart]
		fltLoudest = maxf(fltLoudest, fltSum)
	intAt = intStop
	return intAt >= intEnd


func _finish() -> void:
	var fltLevel: float = 1.0 / fltPeak
	if not bolDrum:
		var intPart: int = clampi(intEnd, 1, maxi(int(fltRate * 0.12), 1))
		fltLevel = minf(FLT_LOUD / sqrt(fltLoudest / float(intPart)), FLT_MOST / fltPeak)
	objSample.pckData = pckIn.slice(0, intEnd)
	objSample.pckData.append(pckIn[intBestStart] if intBestStart >= 0 else 0.0)
	objSample.pckData.append(pckIn[intBestStart + 1] if intBestStart >= 0 else 0.0)
	objSample.intEnd = intEnd
	objSample.intLoopStart = intBestStart
	objSample.fltStep = fltRate / fltOutRate
	objSample.fltRootNote = 60.0 if fltWave <= 0.0 else 69.0 + 12.0 * log(fltRate / fltWave / 440.0) / log(2.0)
	objSample.fltLevel = fltLevel * db_to_linear(resWav.fltDb)
	if bolLoop:
		resWav.objLooped = objSample
	else:
		resWav.objOnce = objSample
