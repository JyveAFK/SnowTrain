class_name NtComposer
extends RefCounted
## Writes a song from an NtStyle and a seed, and the mood it starts in: the same ones always give the same song.
## Gloom and calm change its tempo, drums and chords, and never its tunes. Only the notes are made
## here, which takes a few milliseconds; NtRenderJob turns them into sound.

const INT_ROWS: int = NtPattern.INT_ROWS
const INT_BAR: int = 16
const INT_BARS: int = 4
## Gloom and calm change what is written from this much of them.
const FLT_MOOD: float = 0.4
## The lowest note a key is put on, in the bass's octave, and the slowest and fastest tempo that can be asked for.
const INT_LOWEST: int = 33
const VC2_BPM: Vector2 = Vector2(40.0, 240.0)
## Where each of arrDrums sits, left to right.
const FLT_DRUM_PANS: Array[float] = [0.0, 0.0, 0.25, 0.3, -0.15, -0.3, -0.25]
const STR_BELOW: String = "abcdefg"
const STR_KEYS: Array[String] = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
const STR_FIRST: Array[String] = ["Neon", "Chrome", "Midnight", "Rain", "Static", "Ghost", "Black", "Electric", "Hollow", "Velvet", "Cobalt",
	"Violet", "Paper", "Mirror", "Acid", "Broken", "Silent", "Laser", "Obsidian", "Arcane", "Mercury", "Sodium"]
const STR_SECOND: Array[String] = ["Courier", "Harbour", "District", "Overpass", "Protocol", "Skyline", "Runner", "Shrine", "Signal", "Dragon",
	"Alley", "Engine", "Cathedral", "Circuit", "Arcology", "Monsoon", "Shift", "Contract", "Spire", "Tunnel", "Totem", "Exit"]
## The last bar before something new: snare | tom, where a digit is how high the tom is.
const STR_FILLS: Array[String] = ["........x.x.xxxx|................", "................|........5533110.", "........x...x.xx|....53..31..0...",
	"............xxxx|....5.3.1.0.....", "........xx.xx.x.|................", "................|55.33.11.00.0.0."]

var objDice: RandomNumberGenerator = RandomNumberGenerator.new()
var resStyle: NtStyle
var objSong: NtSong
var pckScale: PackedInt32Array
## The key, as a note in the bass's octave.
var intRoot: int = 40
var dicChords: Dictionary[String, PackedInt32Array] = {}
var dicDrums: Dictionary[String, String] = {}
var dicBass: Dictionary[String, String] = {}
var dicArps: Dictionary[String, String] = {}
var dicMotifs: Dictionary[String, Motif] = {}
var dicPatterns: Dictionary[String, NtPattern] = {}
var strPadRhythm: String = ""
var resBass: NtPatch
var resPad: NtPatch
var resArp: NtPatch
var resLead: NtPatch
var resBell: NtPatch
## Kick, snare, hat, open hat, clap, tom and crash; null for one the style has not got.
var arrDrums: Array[NtDrumPatch] = []


## A tune's building blocks: the rhythm of each bar, and how its notes rise and fall, in steps of the scale.
class Motif:
	var arrRhythms: Array[String] = []
	var arrShapes: Array[PackedInt32Array] = []
	var intStart: int = 0


## fltGloom and fltCalm: 0 is none, 1 all the way. intKey (0 is C, 11 is B) and fltBpm move the same song to another key and tempo;
## -1 and 0 leave them to the style.
static func compose(resNewStyle: NtStyle, intSeed: int, fltGloom: float = 0.0, fltCalm: float = 0.0, intKey: int = -1, fltBpm: float = 0.0) -> NtSong:
	var objComposer: NtComposer = NtComposer.new()
	return objComposer._compose(resNewStyle, intSeed, fltGloom, fltCalm, intKey, fltBpm)


## Four empty bars with every channel a song of this style and number can have: its instruments, and their place in the mix. For writing songs by hand.
static func blank_entry(resOf: NtStyle, intSeed: int) -> Array[NtPattern]:
	var objComposer: NtComposer = NtComposer.new()
	objComposer._compose(resOf, intSeed, 0.0, 0.0, -1, 0.0)
	return objComposer._blank()


func _blank() -> Array[NtPattern]:
	var arrOut: Array[NtPattern] = [NtPattern.new(), NtPattern.new(), NtPattern.new(), NtPattern.new(), NtPattern.new()]
	for intDrum: int in arrDrums.size():
		if arrDrums[intDrum] != null:
			arrOut[NtSong.Part.DRUMS].arrChannels.append(_drum_channel(intDrum))
	if resBass != null:
		arrOut[NtSong.Part.BASS] = _bass("V", "V")
	if resPad != null:
		arrOut[NtSong.Part.PAD] = _pad("V", "V")
	if resArp != null:
		arrOut[NtSong.Part.ARP] = _arp("V", "V")
	if resLead != null:
		arrOut[NtSong.Part.LEAD] = _lead("V", true, true)
	for objPattern: NtPattern in arrOut:
		objPattern.clear()
	return arrOut


func _compose(resNewStyle: NtStyle, intSeed: int, fltGloom: float, fltCalm: float, intKey: int, fltBpm: float) -> NtSong:
	resStyle = resNewStyle
	objDice.seed = hash([intSeed, resStyle.tunes_name()])
	objSong = NtSong.new()
	objSong.resStyle = resStyle
	objSong.intSeed = intSeed
	objSong.fltBpm = roundf(objDice.randf_range(resStyle.vc2Bpm.x, resStyle.vc2Bpm.y))
	objSong.strTitle = "%s %s" % [STR_FIRST[objDice.randi() % STR_FIRST.size()], STR_SECOND[objDice.randi() % STR_SECOND.size()]]
	pckScale = _numbers(_pick(resStyle.strScales))
	# Rolled even if the key is given, so that the rest of the song stays the same.
	intRoot = objDice.randi_range(INT_LOWEST, 43)
	var intGiven: int = intKey if intKey >= 0 else resStyle.intKey
	if intGiven >= 0:
		intRoot = INT_LOWEST + posmod(intGiven - INT_LOWEST, 12)
	objSong.intRoot = intRoot
	objSong.strKey = "%s %s" % [STR_KEYS[intRoot % 12], "minor" if pckScale[2] == 3 else "major"]
	dicChords = {"V": _chords(resStyle.strVerseChords), "C": _chords(resStyle.strChorusChords), "B": _chords(resStyle.strBridgeChords)}
	dicDrums = {"V": _pick(resStyle.strVerseDrums), "C": _pick(resStyle.strChorusDrums)}
	dicDrums["B"] = dicDrums["V"]
	dicBass = {"V": _pick(resStyle.strVerseBass), "C": _pick(resStyle.strChorusBass)}
	dicBass["B"] = dicBass["V"]
	dicArps = {"V": _pick(resStyle.strVerseArps), "C": _pick(resStyle.strChorusArps)}
	dicArps["B"] = dicArps["V"]
	strPadRhythm = _pick(resStyle.strPadRhythms)
	resBass = _pick_patch(resStyle.arrBass)
	resPad = _pick_patch(resStyle.arrPad)
	resArp = _pick_patch(resStyle.arrArp)
	resLead = _pick_patch(resStyle.arrLead)
	resBell = _pick_patch(resStyle.arrBell)
	resBass = _with_wav(resBass, NtStyle.Slot.BASS) as NtPatch
	resPad = _with_wav(resPad, NtStyle.Slot.PAD) as NtPatch
	resArp = _with_wav(resArp, NtStyle.Slot.ARP) as NtPatch
	resLead = _with_wav(resLead, NtStyle.Slot.LEAD) as NtPatch
	resBell = _with_wav(resBell, NtStyle.Slot.BELL) as NtPatch
	arrDrums.assign([_with_wav(resStyle.resKick, NtStyle.Slot.KICK), _with_wav(resStyle.resSnare, NtStyle.Slot.SNARE),
		_with_wav(resStyle.resHat, NtStyle.Slot.HAT), _with_wav(resStyle.resOpenHat, NtStyle.Slot.OPEN_HAT),
		_with_wav(resStyle.resClap, NtStyle.Slot.CLAP), _with_wav(resStyle.resTom, NtStyle.Slot.TOM),
		_with_wav(resStyle.resCrash, NtStyle.Slot.CRASH)])
	dicMotifs = {"V": _make_motif(false), "C": _make_motif(true), "B": _make_motif(false)}
	_set_mood(fltGloom, fltCalm)
	if fltBpm > 0.0:
		objSong.fltBpm = clampf(fltBpm, VC2_BPM.x, VC2_BPM.y)
	_arrange()
	return objSong


## Last, once the rest is picked, so that a song is the same one in any mood.
func _set_mood(fltGloom: float, fltCalm: float) -> void:
	objSong.fltBpm = roundf(objSong.fltBpm * lerpf(1.0, resStyle.fltGloomTempo, clampf(fltGloom, 0.0, 1.0)))
	if fltGloom >= FLT_MOOD and not resStyle.strGloomDrums.is_empty():
		var strGroove: String = _pick(resStyle.strGloomDrums)
		dicDrums = {"V": strGroove, "C": strGroove, "B": strGroove}
	if fltCalm >= FLT_MOOD:
		if not resStyle.strCalmVerseChords.is_empty():
			dicChords["V"] = _chords(resStyle.strCalmVerseChords)
		if not resStyle.strCalmChorusChords.is_empty():
			dicChords["C"] = _chords(resStyle.strCalmChorusChords)


## The style's whole form is laid out first, whatever this song leaves out: its patterns are then the same ones in any arrangement.
func _arrange() -> void:
	_lay_out(resStyle.strForm)
	var strSongForm: PackedStringArray = _song_form()
	if strSongForm != resStyle.strForm:
		objSong.arrOrder.clear()
		objSong.arrSections.clear()
		_lay_out(strSongForm)


## The style's form with this song's own opening, and with or without its middle 8. It has dice of its own, so the tunes do
## not depend on it.
func _song_form() -> PackedStringArray:
	var objFormDice: RandomNumberGenerator = RandomNumberGenerator.new()
	objFormDice.seed = hash([objSong.intSeed, resStyle.tunes_name(), "form"])
	var intOpening: int = objFormDice.randi()
	var bolBridge: bool = objFormDice.randf() < resStyle.fltBridge or resStyle.fltBridge >= 1.0
	var strOut: PackedStringArray = PackedStringArray()
	var intFrom: int = 0
	if not resStyle.strIntros.is_empty():
		var strOpening: String = resStyle.strForm[0].get_slice(" ", 0)
		while intFrom < resStyle.strForm.size() and resStyle.strForm[intFrom].get_slice(" ", 0) == strOpening:
			intFrom += 1
		# A form that is all one section has no intro to change.
		if intFrom == resStyle.strForm.size():
			return resStyle.strForm
		for strLine: String in resStyle.strIntros[intOpening % resStyle.strIntros.size()].split(",", false):
			if strLine.strip_edges() != "":
				strOut.append("%s %s" % [strOpening, strLine.strip_edges()])
	var strVerse: String = ""
	var strBefore: String = ""
	for intLine: int in range(intFrom, resStyle.strForm.size()):
		var strLine: String = resStyle.strForm[intLine]
		var strKind: String = strLine.get_slice(" ", 1)
		if strKind == "B" and not bolBridge:
			# Between two choruses a verse takes its place, or they would run into one.
			if strBefore == "C" and strVerse != "" and _kind_after_bridge(intLine) == "C":
				strOut.append(strVerse)
			continue
		if strKind == "V":
			strVerse = strLine
		strBefore = strKind
		strOut.append(strLine)
	return resStyle.strForm if strOut.is_empty() else strOut


func _kind_after_bridge(intFrom: int) -> String:
	for intLine: int in range(intFrom, resStyle.strForm.size()):
		var strKind: String = resStyle.strForm[intLine].get_slice(" ", 1)
		if strKind != "B":
			return strKind
	return ""


## Follows a form, making each pattern the first time it is needed.
func _lay_out(strForm: PackedStringArray) -> void:
	var intInSection: int = 0
	for intLine: int in strForm.size():
		var pckWords: PackedStringArray = strForm[intLine].split(" ", false)
		var strKind: String = pckWords[1]
		var strParts: String = pckWords[2]
		var bolFirst: bool = intLine == 0 or not strForm[intLine - 1].begins_with(pckWords[0])
		var bolLast: bool = intLine == strForm.size() - 1 or not strForm[intLine + 1].begins_with(pckWords[0])
		intInSection = 0 if bolFirst else intInSection + 1
		var bolDrums: bool = strParts.contains("d")
		var strKick: String = strKind if bolDrums else ""
		var arrEntry: Array[NtPattern] = []
		arrEntry.resize(NtSong.INT_PARTS)
		if bolDrums:
			var strDrumKey: String = "D%s%s%s" % [strKind, "+" if bolFirst else "", "!" if bolLast else ""]
			arrEntry[NtSong.Part.DRUMS] = _once(strDrumKey, _drums.bind(strKind, bolFirst, bolLast))
		if strParts.contains("b"):
			arrEntry[NtSong.Part.BASS] = _once("B%s%s" % [strKind, strKick], _bass.bind(strKind, strKick))
		if strParts.contains("p"):
			arrEntry[NtSong.Part.PAD] = _once("P%s%s" % [strKind, strKick], _pad.bind(strKind, strKick))
		if strParts.contains("a"):
			arrEntry[NtSong.Part.ARP] = _once("A%s%s" % [strKind, strKick], _arp.bind(strKind, strKick))
		if strParts.contains("l") or strParts.contains("h"):
			var bolClosed: bool = intInSection % 2 == 1
			var bolSecond: bool = strParts.contains("h")
			var strLeadKey: String = "L%s%s%s" % [strKind, "b" if bolClosed else "a", "2" if bolSecond else ""]
			arrEntry[NtSong.Part.LEAD] = _once(strLeadKey, _lead.bind(strKind, bolClosed, bolSecond))
		objSong.arrOrder.append(arrEntry)
		objSong.arrSections.append(pckWords[0])


func _once(strKey: String, cbMake: Callable) -> NtPattern:
	if not dicPatterns.has(strKey):
		var objPattern: NtPattern = cbMake.call()
		objPattern.strName = strKey
		dicPatterns[strKey] = objPattern
	return dicPatterns[strKey]


# ---------------------------------------------------------------- harmony

## One chord for each of the four bars.
func _chords(strChoices: PackedStringArray) -> PackedInt32Array:
	var pckGiven: PackedInt32Array = _numbers(_pick(strChoices))
	var pckOut: PackedInt32Array = PackedInt32Array()
	for intBar: int in INT_BARS:
		pckOut.append(pckGiven[floori(float(intBar * pckGiven.size()) / float(INT_BARS))])
	return pckOut


## Semitones above the key of a step of the scale, over any number of octaves.
func _semitones(intStep: int, intChord: int) -> int:
	var intInScale: int = posmod(intStep, 7)
	var intOut: int = floori(float(intStep) / 7.0) * 12 + pckScale[intInScale]
	# The chord on the fifth step borrows a major third, one below home.
	if intInScale == 6 and intChord == 4 and resStyle.bolLeadingNote and pckScale[6] == 10:
		intOut += 1
	return intOut


## The chord's notes, each in the octave above intLowest, from the lowest up.
func _voicing(intChord: int, intLowest: int) -> PackedInt32Array:
	var pckOut: PackedInt32Array = PackedInt32Array()
	for intPart: int in (4 if resStyle.bolSevenths else 3):
		pckOut.append(intLowest + posmod(intRoot + _semitones(intChord + intPart * 2, intChord) - intLowest, 12))
	pckOut.sort()
	return pckOut


# ---------------------------------------------------------------- the parts

func _drum_channel(intDrum: int) -> NtChannel:
	var fltGain: float = arrDrums[intDrum].fltGain * db_to_linear(resStyle.fltDrumsDb)
	var objChannel: NtChannel = NtChannel.new(arrDrums[intDrum], INT_ROWS, FLT_DRUM_PANS[intDrum], fltGain)
	objChannel.intSlot = NtStyle.Slot.KICK + intDrum
	return objChannel


func _drums(strKind: String, bolFirst: bool, bolLast: bool) -> NtPattern:
	var objPattern: NtPattern = NtPattern.new()
	var pckLines: PackedStringArray = dicDrums[strKind].split("|")
	var pckFill: PackedStringArray = STR_FILLS[objDice.randi() % STR_FILLS.size()].split("|")
	for intDrum: int in arrDrums.size():
		if arrDrums[intDrum] == null:
			continue
		var objChannel: NtChannel = _drum_channel(intDrum)
		var strLine: String = pckLines[intDrum] if intDrum < pckLines.size() else ""
		for intRow: int in INT_ROWS:
			var intStep: int = intRow % INT_BAR
			var bolFill: bool = bolLast and intRow >= INT_ROWS - INT_BAR
			var strStep: String = strLine[intStep] if strLine.length() == INT_BAR else "."
			var intNote: int = 60
			if bolFill and intStep >= 4:
				if intDrum == 1 and pckFill[0].contains("x"):
					strStep = pckFill[0][intStep] if intStep >= 8 else strStep
				elif intDrum == 5:
					strStep = "."
					if pckFill[1][intStep] != ".":
						strStep = "x"
						intNote = 58 + int(pckFill[1][intStep]) * 2
			if intDrum == 5 and strStep.is_valid_int():
				intNote = 58 + int(strStep) * 2
				strStep = "x"
			var fltLoud: float = {"X": 1.0, "x": 0.8, "o": 0.45}.get(strStep, 0.0)
			if fltLoud <= 0.0:
				continue
			# Nobody hits a hat twice the same.
			if intDrum == 2:
				fltLoud *= objDice.randf_range(0.8, 1.0)
			objChannel.put(intRow, intNote, fltLoud)
			if intDrum == 2 and intRow == INT_ROWS - 2 and objDice.randf() < 0.5:
				objChannel.put_fx(intRow, NtChannel.Fx.RETRIGGER, 2)
		if intDrum == 6 and bolFirst:
			objChannel.put(0, 60, 0.8)
		if not objChannel.is_empty():
			objPattern.arrChannels.append(objChannel)
	return objPattern


## Ducks a part under the kicks of the drums it plays with.
func _pump(objPattern: NtPattern, strKick: String, fltShare: float) -> void:
	if strKick == "" or resStyle.fltPump <= 0.0:
		return
	objPattern.fltPump = resStyle.fltPump * fltShare
	var strLine: String = dicDrums[strKick].get_slice("|", 0)
	for intRow: int in INT_ROWS:
		if strLine[intRow % INT_BAR] != ".":
			objPattern.pckKicks.append(intRow)


func _bass(strKind: String, strKick: String) -> NtPattern:
	var objPattern: NtPattern = NtPattern.new()
	var objChannel: NtChannel = NtChannel.new(resBass, INT_ROWS, 0.0, resBass.fltGain * db_to_linear(resStyle.fltBassDb))
	objChannel.intSlot = NtStyle.Slot.BASS
	var pckChords: PackedInt32Array = dicChords[strKind]
	for intRow: int in INT_ROWS:
		var intBar: int = floori(float(intRow) / float(INT_BAR))
		var intStep: int = intRow % INT_BAR
		var intChord: int = pckChords[intBar]
		var intNext: int = pckChords[(intBar + 1) % INT_BARS]
		# Chords from the fifth step up sit below the key, so the line stays low.
		var intBase: int = intChord - (7 if intChord >= 4 and intRoot >= 38 else 0)
		var intSteps: int = intBase
		match dicBass[strKind][intStep]:
			".":
				if intStep == 0 or dicBass[strKind][intStep - 1] != ".":
					objChannel.put(intRow, NtChannel.INT_OFF)
				continue
			"-":
				continue
			"R":
				intSteps += 7
			"5":
				intSteps += 4
			"3":
				intSteps += 2
			"7":
				intSteps += 6
			"n":
				if intNext != intChord:
					intSteps = intNext - (7 if intNext >= 4 and intRoot >= 38 else 0)
					intSteps += 1 if intSteps < intBase else -1
		objChannel.put(intRow, intRoot + _semitones(intSteps, intChord), 1.0 if intStep % 4 == 0 else 0.84)
	objPattern.arrChannels.append(objChannel)
	if resStyle.resHum != null:
		var objHum: NtChannel = NtChannel.new(resStyle.resHum, INT_ROWS, 0.0, resStyle.resHum.fltGain)
		objHum.put(0, intRoot)
		objPattern.arrChannels.append(objHum)
	_pump(objPattern, strKick, 0.6)
	return objPattern


func _pad(strKind: String, strKick: String) -> NtPattern:
	var objPattern: NtPattern = NtPattern.new()
	var pckChords: PackedInt32Array = dicChords[strKind]
	var fltGain: float = resPad.fltGain * db_to_linear(resStyle.fltPadDb)
	var intVoices: int = 1 if resStyle.bolChipChords else (4 if resStyle.bolSevenths else 3)
	for intVoice: int in intVoices:
		var fltPan: float = 0.0 if intVoices == 1 else (float(intVoice) / float(intVoices - 1) - 0.5) * 1.3
		objPattern.arrChannels.append(NtChannel.new(resPad, INT_ROWS, fltPan, fltGain))
		objPattern.arrChannels[intVoice].intSlot = NtStyle.Slot.PAD
	var bolHeld: bool = strPadRhythm.count("x") == 1
	for intRow: int in INT_ROWS:
		var intBar: int = floori(float(intRow) / float(INT_BAR))
		var strStep: String = strPadRhythm[intRow % INT_BAR]
		var pckNotes: PackedInt32Array = _voicing(pckChords[intBar], 55)
		for intVoice: int in intVoices:
			var objChannel: NtChannel = objPattern.arrChannels[intVoice]
			if resStyle.bolChipChords:
				objChannel.put_fx(intRow, NtChannel.Fx.ARPEGGIO, (pckNotes[1] - pckNotes[0]) * 16 + pckNotes[2] - pckNotes[0])
			if strStep == ".":
				objChannel.put(intRow, NtChannel.INT_OFF)
			elif strStep == "x":
				# A note both chords share is held through.
				if bolHeld and intRow > 0 and _voicing(pckChords[intBar - 1], 55)[intVoice] == pckNotes[intVoice]:
					continue
				objChannel.put(intRow, pckNotes[intVoice], 1.0)
	_pump(objPattern, strKick, 1.0)
	return objPattern


## With the oldest trick in tracking: a second channel plays the same notes three rows later, quieter, on the
## other side, as an echo.
func _arp(strKind: String, strKick: String) -> NtPattern:
	var objPattern: NtPattern = NtPattern.new()
	var fltGain: float = resArp.fltGain * db_to_linear(resStyle.fltArpDb)
	var objChannel: NtChannel = NtChannel.new(resArp, INT_ROWS, -0.35, fltGain)
	objChannel.intSlot = NtStyle.Slot.ARP
	var strLine: String = dicArps[strKind]
	for intRow: int in INT_ROWS:
		var intBar: int = floori(float(intRow) / float(INT_BAR))
		var strStep: String = strLine[intRow % INT_BAR]
		if strStep == ".":
			continue
		var pckNotes: PackedInt32Array = _voicing(dicChords[strKind][intBar], 60)
		var intAt: int = int(strStep)
		var intOctave: int = floori(float(intAt) / float(pckNotes.size()))
		objChannel.put(intRow, pckNotes[intAt % pckNotes.size()] + intOctave * 12, 0.95 if intRow % 4 == 0 else 0.7)
		if resStyle.fltGlitch > 0.0 and objDice.randf() < resStyle.fltGlitch:
			if objDice.randf() < 0.6:
				objChannel.put_fx(intRow, NtChannel.Fx.RETRIGGER, objDice.randi_range(1, 3))
			else:
				objChannel.put_fx(intRow, NtChannel.Fx.CUT, objDice.randi_range(1, 2))
	objPattern.arrChannels.append(objChannel)
	objPattern.arrChannels.append(_echo(objChannel, 3, 0.4, 0.55))
	_pump(objPattern, strKick, 0.7)
	return objPattern


## Of a pattern's first channel.
func _echo(objFrom: NtChannel, intRows: int, fltShare: float, fltPan: float) -> NtChannel:
	var objOut: NtChannel = NtChannel.new(objFrom.resPatch, INT_ROWS, fltPan, objFrom.fltGain * fltShare)
	objOut.intSlot = objFrom.intSlot
	objOut.intEchoOf = 0
	objOut.intEchoRows = intRows
	objOut.echo(objFrom, intRows)
	return objOut


# ---------------------------------------------------------------- the tune

func _make_motif(bolHigh: bool) -> Motif:
	var objMotif: Motif = Motif.new()
	var strA: String = _pick(resStyle.strLeadRhythms)
	var strB: String = _pick(resStyle.strLeadRhythms)
	objMotif.arrRhythms = [strA, strB, strA, _pick(resStyle.strLeadEndings)]
	var pckShapeA: PackedInt32Array = _shape(strA.count("x"))
	objMotif.arrShapes = [pckShapeA, _shape(strB.count("x")), pckShapeA, _shape(objMotif.arrRhythms[3].count("x"))]
	objMotif.intStart = objDice.randi_range(3, 6) if bolHigh else objDice.randi_range(0, 3)
	return objMotif


## How a bar's notes move: mostly neighbours, now and then a leap, and after a leap a step back.
func _shape(intNotes: int) -> PackedInt32Array:
	var pckOut: PackedInt32Array = PackedInt32Array()
	var intAt: int = 0
	var intLeap: int = 0
	var intWay: int = 1 if objDice.randf() < 0.5 else -1
	for intNote: int in intNotes:
		pckOut.append(intAt)
		if intLeap != 0:
			intAt -= signi(intLeap)
			intLeap = 0
		elif objDice.randf() < 0.22:
			intLeap = objDice.randi_range(2, 4) * intWay
			intAt += intLeap
		else:
			if objDice.randf() < 0.3:
				intWay = -intWay
			intAt += intWay
	return pckOut


## The nearest note of the chord to a step of the scale.
func _to_chord(intStep: int, intChord: int) -> int:
	for intAway: int in 4:
		for intTry: int in [intStep - intAway, intStep + intAway]:
			if posmod(intTry - intChord, 7) in [0, 2, 4]:
				return intTry
	return intStep


func _lead(strKind: String, bolClosed: bool, bolSecond: bool) -> NtPattern:
	var objPattern: NtPattern = NtPattern.new()
	var resPatch: NtPatch = resBell if strKind == "B" and resBell != null else resLead
	var fltGain: float = resPatch.fltGain * db_to_linear(resStyle.fltLeadDb)
	var objChannel: NtChannel = NtChannel.new(resPatch, INT_ROWS, 0.1, fltGain)
	var objUnder: NtChannel = NtChannel.new(resPatch, INT_ROWS, -0.4, fltGain * 0.5)
	objChannel.intSlot = NtStyle.Slot.BELL if strKind == "B" and resBell != null else NtStyle.Slot.LEAD
	objUnder.intSlot = objChannel.intSlot
	var objMotif: Motif = dicMotifs[strKind]
	# The key two octaves up from the bass, or three where that is too low to sing out.
	var intBase: int = intRoot + (24 if intRoot >= 36 else 36)
	intBase += resStyle.intLeadOctave * 12
	if strKind == "C" and not resStyle.strMotif.is_empty():
		_write_motif(objChannel, objUnder, intBase, bolClosed)
		return _lead_pattern(objPattern, objChannel, objUnder, bolSecond)
	var intLast: int = objMotif.intStart
	for intBar: int in INT_BARS:
		var strLine: String = objMotif.arrRhythms[intBar]
		var intChord: int = dicChords[strKind][intBar]
		var intStart: int = _to_chord(roundi(lerpf(float(intLast), float(objMotif.intStart), 0.5)), intChord)
		var intNote: int = 0
		var intHeld: int = 0
		for intStep: int in INT_BAR:
			var intRow: int = intBar * INT_BAR + intStep
			if strLine[intStep] == ".":
				if intStep == 0 or strLine[intStep - 1] != ".":
					objChannel.put(intRow, NtChannel.INT_OFF)
					objUnder.put(intRow, NtChannel.INT_OFF)
				continue
			if strLine[intStep] == "-":
				intHeld += 1
				if intHeld >= 3 and resPatch.bolLoop:
					objChannel.put_fx(intRow, NtChannel.Fx.VIBRATO, 0x74)
				continue
			intHeld = 0
			var intLength: int = 1
			while intStep + intLength < INT_BAR and strLine[intStep + intLength] == "-":
				intLength += 1
			var intAt: int = intStart + objMotif.arrShapes[intBar][intNote]
			intNote += 1
			# Long notes and strong beats belong to the chord; the quick ones between may pass by.
			if intStep % 8 == 0 or intLength >= 3:
				intAt = _to_chord(intAt, intChord)
			if intAt > 11:
				intAt -= 7
			elif intAt < -3:
				intAt += 7
			if intBar == INT_BARS - 1 and intNote == objMotif.arrShapes[intBar].size():
				# The end of a phrase: up in the air the first time, home the second.
				intAt = _to_chord(intAt, intChord)
				if bolClosed:
					while posmod(intAt - intChord, 7) != 0:
						intAt -= 1
			objChannel.put(intRow, intBase + _semitones(intAt, intChord), 1.0 if intStep % 4 == 0 else 0.85)
			objUnder.put(intRow, intBase + _semitones(_to_chord(intAt - 2, intChord), intChord), 0.9)
			if resStyle.intGlide > 0 and intStep > 0 and strLine[intStep - 1] != ".":
				objChannel.put_fx(intRow, NtChannel.Fx.SLIDE_TO, resStyle.intGlide)
			elif intStep > 0 and strLine[intStep - 1] != "." and absi(intAt - intLast) == 1 and resPatch.bolLoop and objDice.randf() < 0.35:
				objChannel.put_fx(intRow, NtChannel.Fx.SLIDE_TO, 4)
			intLast = intAt
	return _lead_pattern(objPattern, objChannel, objUnder, bolSecond)


func _lead_pattern(objPattern: NtPattern, objChannel: NtChannel, objUnder: NtChannel, bolSecond: bool) -> NtPattern:
	objPattern.arrChannels.append(objChannel)
	if bolSecond and resStyle.fltSourCents != 0.0:
		objUnder.pckNotes = objChannel.pckNotes.duplicate()
		objUnder.pckVolumes = objChannel.pckVolumes.duplicate()
		objUnder.fltGain = objChannel.fltGain * 0.8
		objUnder.fltDetune = resStyle.fltSourCents * 0.01
	if bolSecond:
		objPattern.arrChannels.append(objUnder)
	objPattern.arrChannels.append(_echo(objChannel, 3, 0.32, -0.6))
	objPattern.arrChannels.append(_echo(objChannel, 6, 0.16, 0.6))
	return objPattern


## The style's own tune, note for note; only the voice under it goes with the chords.
func _write_motif(objChannel: NtChannel, objUnder: NtChannel, intBase: int, bolClosed: bool) -> void:
	var intFirst: int = INT_BARS if bolClosed and resStyle.strMotif.size() >= INT_BARS * 2 else 0
	for intBar: int in INT_BARS:
		var strLine: String = resStyle.strMotif[(intFirst + intBar) % resStyle.strMotif.size()]
		var intChord: int = dicChords["C"][intBar]
		var intHeld: int = 0
		for intStep: int in INT_BAR:
			var intRow: int = intBar * INT_BAR + intStep
			var strStep: String = strLine[intStep]
			if strStep == ".":
				objChannel.put(intRow, NtChannel.INT_OFF)
				objUnder.put(intRow, NtChannel.INT_OFF)
				continue
			if strStep == "-":
				intHeld += 1
				if intHeld >= 3 and (objChannel.resPatch as NtPatch).bolLoop:
					objChannel.put_fx(intRow, NtChannel.Fx.VIBRATO, 0x74)
				continue
			intHeld = 0
			var intAt: int = int(strStep) if strStep.is_valid_int() else -1 - STR_BELOW.find(strStep)
			objChannel.put(intRow, intBase + _semitones(intAt, intChord), 1.0 if intStep % 4 == 0 else 0.85)
			objUnder.put(intRow, intBase + _semitones(_to_chord(intAt - 2, intChord), intChord), 0.9)


# ---------------------------------------------------------------- small helpers

func _pick(strChoices: PackedStringArray) -> String:
	return strChoices[objDice.randi() % strChoices.size()]


func _pick_patch(arrChoices: Array[NtPatch]) -> NtPatch:
	return null if arrChoices.is_empty() else arrChoices[objDice.randi() % arrChoices.size()]


## An instrument, or a copy of it that plays the style's WAV for that slot. The copy keeps its loudness and how it fades.
func _with_wav(resPatch: Resource, intSlot: NtStyle.Slot) -> Resource:
	var resWav: NtWav = resStyle.dicWavs.get(intSlot)
	if resWav == null or resWav.sndWav == null:
		return resPatch
	var resCopy: Resource = null
	if resPatch != null:
		resCopy = resPatch.duplicate()
	elif intSlot >= NtStyle.Slot.KICK:
		resCopy = NtDrumPatch.new()
	else:
		resCopy = NtPatch.new()
	resCopy.set("resWav", resWav)
	return resCopy


func _numbers(strText: String) -> PackedInt32Array:
	var pckOut: PackedInt32Array = PackedInt32Array()
	for strOne: String in strText.split(" ", false):
		pckOut.append(int(strOne))
	return pckOut
