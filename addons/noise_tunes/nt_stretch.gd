class_name NtStretch
extends RefCounted
## Stretches a short sound many times over into a loop with no seam. The method is JyveStretch's (PaulStretch): it looks at which
## tones are in the sound, then plays them back with their timing shuffled, moving through the sound very slowly. The loop closes
## because the last piece runs on into the first. step() does a millisecond or so of work, so it can also run between frames.

enum Stage { WINDOW, LOOK, KEEP, FILL, TURN, ADD, LEVEL, PACK }
## Tones told apart at a time: half a second of sound at 16000 frames a second. A power of two.
const INT_SIZE: int = 8192
const INT_HALF: int = 4096
const INT_PIECE: int = 1024
## Frames between two looks at the sound.
const INT_LOOK: int = 1024
## How loud every loop comes out, on average, and the most a quiet moment is brought up for that.
const FLT_LOUD: float = 0.1
const FLT_MOST: float = 8.0

var pckClip: PackedFloat32Array
var fltRate: float
var fltLowpassHz: float
var intBlur: int
var sndLoop: AudioStreamWAV

var intStage: Stage = Stage.WINDOW
var intAt: int = 0
## A full circle, and the places of a sound's frames once shuffled for the transform.
var pckCircle: PackedVector2Array = PackedVector2Array()
var pckPlace: PackedInt32Array = PackedInt32Array()
var pckWindow: PackedFloat32Array = PackedFloat32Array()
var pckWork: PackedVector2Array = PackedVector2Array()
var intSpan: int = 2
## What tones there are at each look, and how strong they are together.
var arrLooks: Array[PackedFloat32Array] = []
var pckStrong: PackedFloat32Array = PackedFloat32Array()
var intLooks: int = 1
var intLook: int = 0
var pckOut: PackedVector2Array = PackedVector2Array()
var intPieces: int = 0
var intPieceNow: int = 0
## Where in the sound the loop is, in looks: from the middle, this far out and back, this many times.
var fltMiddle: float = 0.0
var fltReach: float = 0.0
var intTimes: int = 1
var fltPower: float = 0.0
var pckBytes: PackedByteArray = PackedByteArray()
var objDice: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(pckNewClip: PackedFloat32Array, fltNewRate: float, resLayer: NtAmbienceLayer, intSeed: int) -> void:
	pckClip = pckNewClip
	fltRate = fltNewRate
	fltLowpassHz = resLayer.fltLowpassHz
	intBlur = resLayer.intBlur
	objDice.seed = intSeed
	if pckClip.size() < INT_SIZE:
		pckClip.resize(INT_SIZE)
	intLooks = floori(float(pckClip.size() - INT_SIZE) / float(INT_LOOK)) + 1
	intPieces = maxi(roundi(resLayer.fltSeconds * fltRate / float(INT_HALF)), 2)
	var fltWhole: float = float(intLooks - 1)
	var fltTravel: float = float(intPieces * INT_HALF) / resLayer.fltStretch / float(INT_LOOK)
	intTimes = maxi(roundi(fltTravel / maxf(fltWhole * 2.0, 0.001)), 1) if fltWhole > 0.0 else 1
	fltReach = minf(fltTravel / float(intTimes) * 0.25, fltWhole * 0.5)
	fltMiddle = objDice.randf_range(fltReach, fltWhole - fltReach)
	pckCircle.resize(INT_SIZE)
	pckPlace.resize(INT_SIZE)
	pckWindow.resize(INT_SIZE)
	pckWork.resize(INT_SIZE)
	pckOut.resize(intPieces * INT_HALF)


## How many frames of sound it can use, for what a layer asks for.
static func clip_frames(resLayer: NtAmbienceLayer, fltAtRate: float) -> int:
	return INT_SIZE + ceili(resLayer.fltSeconds * fltAtRate / resLayer.fltStretch * 0.5)


## Does the next piece. True once sndLoop is ready.
func step() -> bool:
	match intStage:
		Stage.WINDOW:
			if _make_window():
				_go_to(Stage.LOOK)
		Stage.LOOK:
			if _look():
				_go_to(Stage.TURN)
		Stage.TURN:
			if _turn():
				_go_to(Stage.KEEP if intLook < intLooks else Stage.ADD)
		Stage.KEEP:
			if _keep():
				intLook += 1
				_go_to(Stage.LOOK if intLook < intLooks else Stage.FILL)
		Stage.FILL:
			if _fill():
				_go_to(Stage.TURN)
		Stage.ADD:
			if _add():
				intPieceNow += 1
				_go_to(Stage.FILL if intPieceNow < intPieces else Stage.LEVEL)
		Stage.LEVEL:
			if _measure():
				pckBytes.resize(pckOut.size() * 4)
				_go_to(Stage.PACK)
		Stage.PACK:
			if _pack():
				_finish()
				return true
	return false


func _go_to(intNext: Stage) -> void:
	intStage = intNext
	intAt = 0
	intSpan = 2


func _make_window() -> bool:
	var intStop: int = mini(intAt + INT_PIECE, INT_SIZE)
	for intHere: int in range(intAt, intStop):
		var fltShare: float = float(intHere) / float(INT_SIZE)
		pckCircle[intHere] = Vector2.from_angle(fltShare * TAU)
		# Two of these, half a length apart, always add up to the same loudness.
		pckWindow[intHere] = sin((fltShare + 0.5 / float(INT_SIZE)) * PI)
		var intTurned: int = 0
		var intLeft: int = intHere
		var intBit: int = INT_SIZE >> 1
		while intLeft > 0:
			if intLeft & 1:
				intTurned |= intBit
			intLeft >>= 1
			intBit >>= 1
		pckPlace[intHere] = intTurned
	intAt = intStop
	return intAt >= INT_SIZE


## Takes the frames of one look at the sound.
func _look() -> bool:
	var pckTo: PackedVector2Array = pckWork
	var intFrom: int = intLook * INT_LOOK
	var intStop: int = mini(intAt + INT_PIECE, INT_SIZE)
	for intHere: int in range(intAt, intStop):
		pckTo[pckPlace[intHere]] = Vector2(pckClip[intFrom + intHere] * pckWindow[intHere], 0.0)
	intAt = intStop
	return intAt >= INT_SIZE


## The Fourier transform: from frames to tones and, as only the strength of the tones is used, just as well from tones to frames.
func _turn() -> bool:
	var pckOn: PackedVector2Array = pckWork
	var pckTurns: PackedVector2Array = pckCircle
	var intHalfSpan: int = intSpan >> 1
	var intLow: int = intHalfSpan - 1
	var intHigh: int = ~intLow
	@warning_ignore("integer_division")
	var intStride: int = INT_SIZE / intSpan
	var intQuarter: int = INT_SIZE >> 2
	var intStop: int = mini(intAt + INT_PIECE, INT_HALF)
	for intHere: int in range(intAt, intStop):
		var intTop: int = ((intHere & intHigh) << 1) | (intHere & intLow)
		var intBottom: int = intTop + intHalfSpan
		var intTurn: int = (intHere & intLow) * intStride
		var vc2Bottom: Vector2 = pckOn[intBottom]
		vc2Bottom = pckTurns[intTurn] * vc2Bottom.x + pckTurns[intTurn + intQuarter] * vc2Bottom.y
		var vc2Top: Vector2 = pckOn[intTop]
		pckOn[intTop] = vc2Top + vc2Bottom
		pckOn[intBottom] = vc2Top - vc2Bottom
	intAt = intStop
	if intAt < INT_HALF:
		return false
	intAt = 0
	intSpan <<= 1
	return intSpan > INT_SIZE


## Keeps how strong each tone is, softened as the layer asks.
func _keep() -> bool:
	if intAt == 0:
		var pckNew: PackedFloat32Array = PackedFloat32Array()
		pckNew.resize(INT_HALF)
		arrLooks.append(pckNew)
		pckStrong.append(0.0)
	var pckTones: PackedFloat32Array = arrLooks[intLook]
	var intStop: int = mini(intAt + INT_PIECE, INT_HALF)
	var fltCut: float = float(INT_SIZE) * fltLowpassHz / fltRate
	var fltWide: float = 1.0 / float(intBlur * 2 + 1)
	var fltSum: float = 0.0
	for intNear: int in range(intAt - intBlur - 1, intAt + intBlur):
		fltSum += pckWork[clampi(intNear, 0, INT_HALF)].length()
	var fltAll: float = 0.0
	for intHere: int in range(intAt, intStop):
		fltSum += pckWork[mini(intHere + intBlur, INT_HALF)].length() - pckWork[maxi(intHere - intBlur - 1, 0)].length()
		var fltOver: float = float(intHere) / fltCut
		fltOver *= fltOver
		var fltTone: float = maxf(fltSum, 0.0) * fltWide / (1.0 + fltOver * fltOver)
		# Nothing under 20 Hz: it is not heard, and takes up room.
		if intHere < 10:
			fltTone = 0.0
		pckTones[intHere] = fltTone
		fltAll += fltTone * fltTone
	pckStrong[intLook] += fltAll
	intAt = intStop
	return intAt >= INT_HALF


## Sets out the tones for the next piece, each at a random point of its wave. The left ear is the first half of each pair of
## numbers and the right ear the second, so one transform makes both.
func _fill() -> bool:
	var fltWhere: float = fltMiddle + fltReach * sin(TAU * float(intPieceNow * intTimes) / float(intPieces))
	var intFirst: int = clampi(int(fltWhere), 0, intLooks - 1)
	var intSecond: int = mini(intFirst + 1, intLooks - 1)
	var fltBlend: float = clampf(fltWhere - float(intFirst), 0.0, 1.0)
	var fltFirst: float = _even(intFirst) * (1.0 - fltBlend)
	var fltSecond: float = _even(intSecond) * fltBlend
	var pckFirst: PackedFloat32Array = arrLooks[intFirst]
	var pckSecond: PackedFloat32Array = arrLooks[intSecond]
	var pckTo: PackedVector2Array = pckWork
	var pckTurns: PackedVector2Array = pckCircle
	var vc2Mirror: Vector2 = Vector2(1.0, -1.0)
	var intMask: int = INT_SIZE - 1
	var intStop: int = mini(intAt + INT_PIECE, INT_HALF)
	for intHere: int in range(maxi(intAt, 1), intStop):
		var fltTone: float = pckFirst[intHere] * fltFirst + pckSecond[intHere] * fltSecond
		var intDice: int = objDice.randi()
		var vc2Left: Vector2 = pckTurns[intDice & intMask] * fltTone
		var vc2Right: Vector2 = pckTurns[(intDice >> 13) & intMask] * fltTone
		pckTo[pckPlace[intHere]] = vc2Left + vc2Right
		pckTo[pckPlace[INT_SIZE - intHere]] = (vc2Left - vc2Right) * vc2Mirror
	if intAt == 0:
		pckTo[pckPlace[0]] = Vector2.ZERO
		pckTo[pckPlace[INT_HALF]] = Vector2.ZERO
	intAt = intStop
	return intAt >= INT_HALF


## Evens out how loud the looks are, so a sound that dies away still makes a steady bed.
func _even(intOf: int) -> float:
	var fltTop: float = 0.000001
	for fltOne: float in pckStrong:
		fltTop = maxf(fltTop, fltOne)
	return minf(sqrt(fltTop / maxf(pckStrong[intOf], 0.000001)), FLT_MOST) / sqrt(fltTop)


func _add() -> bool:
	var pckTo: PackedVector2Array = pckOut
	var intFrom: int = intPieceNow * INT_HALF
	var intFrames: int = pckTo.size()
	var intStop: int = mini(intAt + INT_PIECE, INT_SIZE)
	for intHere: int in range(intAt, intStop):
		pckTo[(intFrom + intHere) % intFrames] += pckWork[intHere] * pckWindow[intHere]
	intAt = intStop
	return intAt >= INT_SIZE


func _measure() -> bool:
	var intStop: int = mini(intAt + INT_PIECE * 2, pckOut.size())
	for intHere: int in range(intAt, intStop):
		fltPower += pckOut[intHere].length_squared()
	intAt = intStop
	return intAt >= pckOut.size()


func _pack() -> bool:
	var fltScale: float = 32767.0 * FLT_LOUD / maxf(sqrt(fltPower / float(pckOut.size() * 2)), 0.000001)
	var intStop: int = mini(intAt + INT_PIECE, pckOut.size())
	for intHere: int in range(intAt, intStop):
		var vc2Here: Vector2 = pckOut[intHere] * fltScale
		pckBytes.encode_s16(intHere * 4, clampi(int(vc2Here.x), -32767, 32767))
		pckBytes.encode_s16(intHere * 4 + 2, clampi(int(vc2Here.y), -32767, 32767))
	intAt = intStop
	return intAt >= pckOut.size()


func _finish() -> void:
	sndLoop = AudioStreamWAV.new()
	sndLoop.format = AudioStreamWAV.FORMAT_16_BITS
	sndLoop.stereo = true
	sndLoop.mix_rate = int(fltRate)
	sndLoop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sndLoop.loop_begin = 0
	sndLoop.loop_end = pckOut.size()
	sndLoop.data = pckBytes
	pckOut = PackedVector2Array()
	pckBytes = PackedByteArray()
