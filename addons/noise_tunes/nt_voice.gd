class_name NtVoice
extends RefCounted
## Makes one sample of an NtPatch. step() does a small piece at a time, so it can also run between frames
## where there are no threads (a web build).

const INT_PIECE: int = 1024
## The filter and envelopes are worked out once per this many samples.
const INT_BLOCK: int = 16
const FLT_CROSSFADE: float = 0.25

var resPatch: NtPatch
var fltRate: float
var fltHz: float
var objSample: NtSample = NtSample.new()
var intDone: int = 0
var intTotal: int = 0
var fltPeak: float = 0.0
var pckPhase: PackedFloat32Array = PackedFloat32Array()
var pckStep: PackedFloat32Array = PackedFloat32Array()
var fltSubPhase: float = 0.0
var fltSinePhase: float = 0.0
var fltFmPhase: float = 0.0
var fltS1: float = 0.0
var fltS2: float = 0.0
var fltS3: float = 0.0
var fltS4: float = 0.0
var fltAmpNow: float = 0.0
var objDice: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(resNewPatch: NtPatch, intNote: int, fltOutRate: float) -> void:
	resPatch = resNewPatch
	fltRate = fltOutRate * resPatch.fltRate
	fltHz = 440.0 * pow(2.0, (float(intNote) - 69.0) / 12.0)
	objDice.seed = intNote * 7919 + 17
	intTotal = ceili(resPatch.fltSeconds * fltRate / float(INT_BLOCK)) * INT_BLOCK
	objSample.pckData.resize(intTotal + 2)
	objSample.fltRootNote = float(intNote)
	objSample.fltStep = resPatch.fltRate
	var intVoices: int = maxi(resPatch.intUnison, 1)
	for intVoice: int in intVoices:
		var fltSpread: float = 0.0
		if intVoices > 1:
			fltSpread = (float(intVoice) / float(intVoices - 1) - 0.5) * resPatch.fltDetune
		pckPhase.append(objDice.randf() if intVoices > 1 else 0.0)
		pckStep.append(fltHz * pow(2.0, fltSpread / 1200.0) / fltRate)


## Makes the next piece. True once the sample is finished.
func step() -> bool:
	var intStop: int = mini(intDone + INT_PIECE, intTotal)
	while intDone < intStop:
		_block()
	if intDone < intTotal:
		return false
	_finish()
	return true


func _envelope(fltTime: float, fltAttack: float, fltDecay: float, fltSustain: float) -> float:
	if fltTime < fltAttack:
		return fltTime / fltAttack
	return fltSustain + (1.0 - fltSustain) * exp(-(fltTime - fltAttack) * 3.5 / maxf(fltDecay, 0.001))


func _block() -> void:
	var pckOut: PackedFloat32Array = objSample.pckData
	var pckPhases: PackedFloat32Array = pckPhase
	var pckSteps: PackedFloat32Array = pckStep
	var intVoices: int = pckSteps.size()
	var fltTime: float = float(intDone) / fltRate
	var fltSaw: float = resPatch.fltSaw / sqrt(float(intVoices))
	var fltPulse: float = resPatch.fltPulse / sqrt(float(intVoices))
	var fltTriangle: float = resPatch.fltTriangle
	var fltSine: float = resPatch.fltSine
	var fltSub: float = resPatch.fltSub
	var fltNoise: float = resPatch.fltNoise
	var fltWidth: float = clampf(resPatch.fltPulseWidth + resPatch.fltPulseMove * sin(TAU * resPatch.fltPulseMoveHz * fltTime), 0.04, 0.96)
	var fltBase: float = fltHz / fltRate
	var fltFmStep: float = fltBase * resPatch.fltFmRatio
	var fltFm: float = resPatch.fltFmDepth * exp(-fltTime * 3.0 / maxf(resPatch.fltFmDecay, 0.001)) / TAU
	var bolTone: bool = fltTriangle > 0.0 or fltSine > 0.0
	var bolUnison: bool = fltSaw > 0.0 or fltPulse > 0.0
	# The filter, opened by its envelope and the key.
	var fltOpen: float = _envelope(fltTime, resPatch.fltFilterAttack, resPatch.fltFilterDecay, resPatch.fltFilterSustain)
	var fltCutoff: float = resPatch.fltCutoffHz * pow(fltHz / 261.6, resPatch.fltKeyFollow) * pow(2.0, resPatch.fltFilterEnv * fltOpen)
	var fltG: float = tan(PI * clampf(fltCutoff, 30.0, fltRate * 0.45) / fltRate)
	var fltK: float = 2.0 - 2.0 * resPatch.fltResonance
	var fltA1: float = 1.0 / (1.0 + fltG * (fltG + fltK))
	var fltA2: float = fltG * fltA1
	var fltA3: float = fltG * fltA2
	# A second, gentler pair of poles makes it as steep as the old synths' filters.
	var fltB1: float = 1.0 / (1.0 + fltG * (fltG + 1.4))
	var fltB2: float = fltG * fltB1
	var fltB3: float = fltG * fltB2
	var fltDrive: float = resPatch.fltDrive
	var fltAmpNext: float = _envelope(fltTime + float(INT_BLOCK) / fltRate, resPatch.fltAttack, resPatch.fltDecay, resPatch.fltSustain)
	var fltAmp: float = fltAmpNow
	var fltAmpStep: float = (fltAmpNext - fltAmp) / float(INT_BLOCK)
	var fltBits: float = pow(2.0, float(resPatch.intBits - 1)) if resPatch.intBits > 0 else 0.0
	for intAt: int in range(intDone, intDone + INT_BLOCK):
		var fltX: float = 0.0
		if bolUnison:
			for intVoice: int in intVoices:
				var fltInc: float = pckSteps[intVoice]
				var fltP: float = pckPhases[intVoice] + fltInc
				if fltP >= 1.0:
					fltP -= 1.0
				pckPhases[intVoice] = fltP
				# Corners rounded over a sample either side (polyBLEP), or high notes whistle.
				var fltRamp: float = fltP + fltP - 1.0
				if fltP < fltInc:
					var fltT: float = fltP / fltInc
					fltRamp -= fltT + fltT - fltT * fltT - 1.0
				elif fltP > 1.0 - fltInc:
					var fltT: float = (fltP - 1.0) / fltInc
					fltRamp -= fltT * fltT + fltT + fltT + 1.0
				fltX += fltRamp * fltSaw
				if fltPulse > 0.0:
					var fltQ: float = fltP + fltWidth
					if fltQ >= 1.0:
						fltQ -= 1.0
					var fltOther: float = fltQ + fltQ - 1.0
					if fltQ < fltInc:
						var fltT: float = fltQ / fltInc
						fltOther -= fltT + fltT - fltT * fltT - 1.0
					elif fltQ > 1.0 - fltInc:
						var fltT: float = (fltQ - 1.0) / fltInc
						fltOther -= fltT * fltT + fltT + fltT + 1.0
					fltX += (fltRamp - fltOther) * fltPulse
		if bolTone:
			fltSinePhase = fposmod(fltSinePhase + fltBase, 1.0)
			if fltSine > 0.0:
				var fltBend: float = 0.0
				if fltFmStep > 0.0:
					fltFmPhase = fposmod(fltFmPhase + fltFmStep, 1.0)
					fltBend = sin(TAU * fltFmPhase) * fltFm
				fltX += sin(TAU * (fltSinePhase + fltBend)) * fltSine
			if fltTriangle > 0.0:
				fltX += (4.0 * absf(fltSinePhase - 0.5) - 1.0) * fltTriangle
		if fltSub > 0.0:
			fltSubPhase = fposmod(fltSubPhase + fltBase * 0.5, 1.0)
			# A square with soft sides, so it needs no rounding.
			fltX += clampf(sin(TAU * fltSubPhase) * 4.0, -1.0, 1.0) * fltSub
		if fltNoise > 0.0:
			fltX += (objDice.randf() * 2.0 - 1.0) * fltNoise
		var fltV3: float = fltX - fltS2
		var fltV1: float = fltA1 * fltS1 + fltA2 * fltV3
		var fltV2: float = fltS2 + fltA2 * fltS1 + fltA3 * fltV3
		fltS1 = 2.0 * fltV1 - fltS1
		fltS2 = 2.0 * fltV2 - fltS2
		fltV3 = fltV2 - fltS4
		fltV1 = fltB1 * fltS3 + fltB2 * fltV3
		fltV2 = fltS4 + fltB2 * fltS3 + fltB3 * fltV3
		fltS3 = 2.0 * fltV1 - fltS3
		fltS4 = 2.0 * fltV2 - fltS4
		fltAmp += fltAmpStep
		var fltY: float = tanh(fltV2 * fltDrive) * fltAmp
		if fltBits > 0.0:
			fltY = roundf(fltY * fltBits) / fltBits
		pckOut[intAt] = fltY
		if fltY > fltPeak:
			fltPeak = fltY
		elif -fltY > fltPeak:
			fltPeak = -fltY
	fltAmpNow = fltAmpNext
	intDone += INT_BLOCK


func _finish() -> void:
	var pckOut: PackedFloat32Array = objSample.pckData
	objSample.fltLevel = 1.0 / maxf(fltPeak, 0.01)
	objSample.intEnd = intTotal
	if resPatch.bolLoop:
		# The end fades into what comes just before the loop's start, so it goes round without a click.
		var intFade: int = int(FLT_CROSSFADE * fltRate)
		var intStart: int = maxi(intFade, int(float(intTotal) * 0.35))
		for intAt: int in intFade:
			var fltShare: float = float(intAt) / float(intFade)
			var intTo: int = intTotal - intFade + intAt
			pckOut[intTo] = pckOut[intTo] * cos(fltShare * PI * 0.5) + pckOut[intStart - intFade + intAt] * sin(fltShare * PI * 0.5)
		objSample.intLoopStart = intStart
		pckOut[intTotal] = pckOut[intStart]
		pckOut[intTotal + 1] = pckOut[intStart + 1]
		return
	# Played once: the last 5 ms fade away.
	var intOut: int = mini(int(0.005 * fltRate), intTotal)
	for intAt: int in intOut:
		pckOut[intTotal - 1 - intAt] *= float(intAt) / float(intOut)
