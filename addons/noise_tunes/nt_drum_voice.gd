class_name NtDrumVoice
extends RefCounted
## Makes the sample of an NtDrumPatch, a piece at a time like NtVoice.

const INT_PIECE: int = 1024
## The six squares of an 808's cymbals, against the lowest.
const FLT_METAL: Array[float] = [1.0, 1.342, 1.2312, 1.6532, 1.9523, 2.1523]

var resPatch: NtDrumPatch
var fltRate: float
var objSample: NtSample = NtSample.new()
var intDone: int = 0
var intTotal: int = 0
var fltPeak: float = 0.0
var fltPhase: float = 0.0
var pckMetal: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var fltLow1: float = 0.0
var fltLow2: float = 0.0
var fltHigh1: float = 0.0
var fltHigh2: float = 0.0
var fltMetalLow: float = 0.0
var fltMetalLow2: float = 0.0
var objDice: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(resNewPatch: NtDrumPatch, fltOutRate: float) -> void:
	resPatch = resNewPatch
	fltRate = fltOutRate
	objDice.seed = hash(resPatch.strName)
	intTotal = int(resPatch.fltSeconds * fltRate)
	objSample.pckData.resize(intTotal + 2)


func step() -> bool:
	var pckOut: PackedFloat32Array = objSample.pckData
	var fltBits: float = pow(2.0, float(resPatch.intBits - 1)) if resPatch.intBits > 0 else 0.0
	var fltHighCut: float = 1.0 - exp(-TAU * minf(resPatch.fltNoiseHighHz, fltRate * 0.49) / fltRate)
	var fltLowCut: float = 1.0 - exp(-TAU * resPatch.fltNoiseLowHz / fltRate)
	var fltMetalCut: float = 1.0 - exp(-TAU * 5500.0 / fltRate)
	var fltHold: float = float(resPatch.intBursts - 1) * 0.011
	var fltLast: float = float(intTotal) / fltRate
	for intAt: int in range(intDone, mini(intDone + INT_PIECE, intTotal)):
		var fltTime: float = float(intAt) / fltRate
		var fltY: float = 0.0
		if resPatch.fltTone > 0.0:
			var fltHz: float = resPatch.fltToneToHz + (resPatch.fltToneFromHz - resPatch.fltToneToHz) * exp(-fltTime / resPatch.fltToneFall)
			fltPhase = fposmod(fltPhase + fltHz / fltRate, 1.0)
			fltY += sin(TAU * fltPhase) * resPatch.fltTone * exp(-fltTime * 3.5 / resPatch.fltToneDecay)
		if resPatch.fltNoise > 0.0 or resPatch.fltGate > 0.0:
			var fltHiss: float = objDice.randf() * 2.0 - 1.0
			fltHigh1 += (fltHiss - fltHigh1) * fltHighCut
			fltHigh2 += (fltHigh1 - fltHigh2) * fltHighCut
			fltLow1 += (fltHigh2 - fltLow1) * fltLowCut
			fltLow2 += (fltHigh2 - fltLow1 - fltLow2) * fltLowCut
			var fltBand: float = fltHigh2 - fltLow1 - fltLow2
			var fltLoud: float = 0.0
			if fltTime < fltHold:
				fltLoud = exp(-fmod(fltTime, 0.011) * 260.0)
			else:
				fltLoud = exp(-(fltTime - fltHold) * 3.5 / resPatch.fltNoiseDecay)
			fltLoud *= resPatch.fltNoise
			if resPatch.fltGate > 0.0:
				var fltShut: float = clampf((resPatch.fltGateSeconds - fltTime) / 0.012, 0.0, 1.0)
				fltLoud += resPatch.fltGate * fltShut * minf(fltTime / 0.012, 1.0) * exp(-fltTime * 1.6 / resPatch.fltGateSeconds)
			fltY += fltBand * fltLoud
		if resPatch.fltMetal > 0.0:
			var fltSum: float = 0.0
			for intPart: int in 6:
				var fltP: float = fposmod(pckMetal[intPart] + resPatch.fltMetalHz * FLT_METAL[intPart] / fltRate, 1.0)
				pckMetal[intPart] = fltP
				fltSum += 0.16 if fltP < 0.5 else -0.16
			fltMetalLow += (fltSum - fltMetalLow) * fltMetalCut
			fltMetalLow2 += (fltSum - fltMetalLow - fltMetalLow2) * fltMetalCut
			fltY += (fltSum - fltMetalLow - fltMetalLow2) * resPatch.fltMetal * exp(-fltTime * 3.5 / resPatch.fltMetalDecay)
		if resPatch.fltClick > 0.0 and fltTime < 0.004:
			fltY += (objDice.randf() * 2.0 - 1.0) * resPatch.fltClick * (1.0 - fltTime / 0.004)
		fltY = tanh(fltY * resPatch.fltDrive) * clampf((fltLast - fltTime) / 0.01, 0.0, 1.0)
		if fltBits > 0.0:
			fltY = roundf(fltY * fltBits) / fltBits
		pckOut[intAt] = fltY
		fltPeak = maxf(fltPeak, absf(fltY))
	intDone = mini(intDone + INT_PIECE, intTotal)
	if intDone < intTotal:
		return false
	objSample.intEnd = intTotal
	objSample.fltLevel = 1.0 / maxf(fltPeak, 0.01)
	return true
