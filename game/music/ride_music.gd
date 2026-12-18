class_name RideMusic
extends Node
## Slow, seeded, calm music on the Music bus: mostly soft sustained chords, with now and
## then a short phrase that walks along the scale and comes to rest on a note of the chord,
## and a single soft bell now and then. Every sound is synthesised in code (no audio files).
##
## Ported from SolarPunk Glider's RideMusic (which came over from Downhill Surf): the same
## synthesis, numbers and seed logic, in SnowTrain's style. In SnowTrain:
## - `fltSpeed` (0 to 1) follows the train's speed: phrases come more often while rolling,
##   rarely while standing.
## - `fltOpenness` (0 to 1) is how high and open the view is; it livens the phrases a little.
## - `fltHush` (0 to 1) muffles it: deep in a tunnel (the Music bus's low-pass glides down)
##   and while the game is paused.
## - ring_bell() rings the bell once (the main scene rings it as the train comes out of a
##   tunnel), at most once every `fltBellGap` seconds.
## - resolve() brings it home on the key's own chord with a slow arpeggio and the bell (at
##   every station stop); carry_on() picks the progression up again as the train pulls away.
##
## The seed picks the key, the mode (calm ones only), the tempo, the chord progression and
## the style: the lead instrument (felt piano, electric piano, soft marimba, breathy flute or
## music box), how often the chords change, how often phrases come and how high they sit.
## Options > Instrument can fix one instrument for every seed (GameSettings.intMusicInstrument;
## -1 is "By seed").
##
## One tune from the title screen into the ride: it is a scene node in both scenes, and
## before a scene change the scene calls carry() on it, which moves it to the tree's root so
## it keeps playing through the load; the next scene calls RideMusic.take_carried() with its
## own Music node, which swaps the carried one into its place (same seed: the tune simply
## carries on; another seed: it starts that seed's tune).
##
## Drop it in: a Node with this script in the scene (`Music`); call start(seed), feed the
## values above each frame, and call carry() just before changing scene. GameSettings makes
## the Music bus (with its low-pass and reverb) in setup().

const INT_RATE := 22050
const DIC_MODES := {
	"major pentatonic": [0, 2, 4, 7, 9],
	"minor pentatonic": [0, 3, 5, 7, 10],
	"dorian": [0, 2, 3, 5, 7, 9, 10],
	"major": [0, 2, 4, 5, 7, 9, 11],
	"aeolian": [0, 2, 3, 5, 7, 8, 10],
}
const ARR_PROGRESSIONS: Array[Array] = [[0, 3, 4, 0], [0, 5, 3, 4], [0, 4, 5, 3], [0, 3, 0, 4], [5, 3, 0, 4], [3, 4, 0, 0], [0, 5, 3, 0]]
const ARR_NOTE_NAMES: Array[String] = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"]
## Rhythms for a phrase, in eighths between its notes (the last note rings on).
const ARR_RHYTHMS: Array[Array] = [[2, 2, 4], [2, 2, 2, 4], [4, 2, 2, 4], [3, 1, 4], [2, 2, 2, 2, 4], [4, 4, 4]]
const STR_BUS := "Music"

@export_range(-40.0, 6.0) var fltLeadDb: float = -15.0
@export_range(-40.0, 6.0) var fltBassDb: float = -20.0
@export_range(-40.0, 6.0) var fltBellDb: float = -22.0
@export_range(-40.0, 6.0) var fltPadDb: float = -20.0
## How often a phrase starts (0..1 chance at each chord change, before speed and view).
@export_range(0.0, 1.0) var fltPhraseChance: float = 0.3
## Fewest seconds between two bells.
@export var fltBellGap: float = 45.0
## Low-pass cutoff (Hz) at full hush.
@export var fltHushCutoff: float = 650.0

## 0..1: how fast the train is going (of its top speed).
var fltSpeed := 0.0
## 0..1: how open the view is.
var fltOpenness := 0.0
## 0..1: how muffled (tunnels, pause).
var fltHush := 0.0
## A readable summary of the tune, e.g. "D dorian, 56 bpm, felt piano, steady chords, some phrases".
var strDescription := ""
## Lead instrument; -1 follows GameSettings.intMusicInstrument (and that, if -1, the seed).
var intInstrument := -1
## The seed playing now (-1 before start()).
var intSeed := -1

static var _dicLeads := {}
static var _wavChime: AudioStreamWAV
static var _wavPad: AudioStreamWAV
## The node carried between scenes (carry()), until the next scene takes it.
static var _nodCarried: RideMusic

var _rngTune := RandomNumberGenerator.new()
var _intRoot := 60 # MIDI note of the key's tonic (around middle C).
var _arrScale: Array = []
var _arrProg: Array = []
var _arrProgSeed: Array = [] # The seed's own progression (resolve() swaps in the home chord).
var _fltBpm := 56.0
var _fltEighth := 0.5
var _fltClock := 0.0
var _intTick := -1
var _bolResolve := false
var _bolResolved := false
var _arrVoices: Array[AudioStreamPlayer] = []
var _arrPads: Array[AudioStreamPlayer] = []
var _intNextPad := 0
var _fltPadCentre := 52.0
var _arrLater: Array[Array] = [] # [time, midi, kind, db]
var _fltHushNow := 0.0
var _bolStarted := false
var _fxLowpass: AudioEffectLowPassFilter
var _intRest := 0 # Chord changes to wait before the next phrase.
var _arrQuestion: Array = [] # [steps, rhythm] of the last phrase, for its answer.
var _fltBellWait := 0.0
# The seed's style.
var _intSeedKind := 0 # Its instrument.
var _intChordLen := 16 # Eighths per chord.
var _fltPhraseMul := 1.0 # How often phrases come.
var _intLeadOct := -1 # Octave the phrases sit in.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # Plays on (hushed) behind the pause menu.
	make_sounds()
	for intI: int in 10:
		var plyVoice := AudioStreamPlayer.new()
		plyVoice.bus = STR_BUS
		add_child(plyVoice)
		_arrVoices.append(plyVoice)
	for intI: int in 6:
		var plyPad := AudioStreamPlayer.new()
		plyPad.bus = STR_BUS
		plyPad.stream = _wavPad
		plyPad.volume_db = -80.0
		add_child(plyPad)
		_arrPads.append(plyPad)
	var intBus := AudioServer.get_bus_index(STR_BUS)
	if intBus >= 0 and AudioServer.get_bus_effect_count(intBus) > 0 and AudioServer.get_bus_effect(intBus, 0) is AudioEffectLowPassFilter:
		_fxLowpass = AudioServer.get_bus_effect(intBus, 0) as AudioEffectLowPassFilter


## Makes the shared sounds (pad and bell) the first time; later calls do nothing.
static func make_sounds() -> void:
	if _wavChime == null:
		_wavChime = _make_chime()
		_wavPad = _make_pad()


## The lead instrument's sample (at middle C), made the first time it is wanted.
static func lead_sample(intKind: int) -> AudioStreamWAV:
	if not _dicLeads.has(intKind):
		match intKind:
			1: _dicLeads[intKind] = _make_epiano()
			2: _dicLeads[intKind] = _make_marimba()
			3: _dicLeads[intKind] = _make_flute()
			4: _dicLeads[intKind] = _make_music_box()
			_: _dicLeads[intKind] = _make_piano()
	return _dicLeads[intKind]


# ------------------------------------------------------------------ between scenes

## Before a scene change: keeps this node (and the tune) going at the tree's root.
func carry() -> void:
	if not is_inside_tree():
		return
	_nodCarried = self
	reparent(get_tree().root)


## In the new scene: returns the music to use, the carried one put in nodOwn's place (nodOwn
## is freed), or nodOwn when nothing was carried.
static func take_carried(nodOwn: RideMusic) -> RideMusic:
	var nodCarried := _nodCarried
	_nodCarried = null
	if nodCarried == null or not is_instance_valid(nodCarried) or nodCarried == nodOwn:
		return nodOwn
	if nodOwn != null and nodOwn.get_parent() != null:
		var nodParent := nodOwn.get_parent()
		var intAt := nodOwn.get_index()
		var strName := nodOwn.name
		nodParent.remove_child(nodOwn)
		nodOwn.queue_free()
		nodCarried.reparent(nodParent)
		nodParent.move_child(nodCarried, intAt)
		nodCarried.name = strName
	return nodCarried


## Plays the tune for intNewSeed: carries on if it is already playing it, else starts it.
func play_seed(intNewSeed: int) -> void:
	if _bolStarted and intSeed == intNewSeed:
		return
	start(intNewSeed)


# ------------------------------------------------------------------ the tune

## Composes this seed's tune and starts from the top.
func start(intNewSeed: int) -> void:
	intSeed = intNewSeed
	_rngTune.seed = hash(intNewSeed * 6151 + 29)
	var arrModes: Array = DIC_MODES.keys()
	var strMode: String = arrModes[_rngTune.randi() % arrModes.size()]
	_arrScale = DIC_MODES[strMode]
	_intRoot = 55 + _rngTune.randi_range(0, 9)
	_fltBpm = _rngTune.randf_range(50.0, 62.0)
	_fltEighth = 60.0 / _fltBpm / 2.0
	_arrProgSeed = ARR_PROGRESSIONS[_rngTune.randi() % ARR_PROGRESSIONS.size()].duplicate()
	_arrProg = _arrProgSeed.duplicate()
	# The style from its own generator, so adding it left each seed's key and chords as they were.
	var rngStyle := RandomNumberGenerator.new()
	rngStyle.seed = hash(intNewSeed * 313 + 7)
	_intSeedKind = rngStyle.randi() % GameSettings.ARR_INSTRUMENT_NAMES.size()
	_intChordLen = 24 if rngStyle.randf() < 0.35 else 16
	_fltPhraseMul = rngStyle.randf_range(0.6, 1.45)
	_intLeadOct = 0 if rngStyle.randf() < 0.3 else -1
	_fltClock = 0.0
	_intTick = -1
	_bolResolve = false
	_bolResolved = false
	_intRest = 1
	_arrQuestion = []
	_fltBellWait = 0.0
	_arrLater.clear()
	for plyPad: AudioStreamPlayer in _arrPads:
		plyPad.stop()
	lead_sample(_lead_kind()) # Made now, not on the first note.
	strDescription = "%s %s, %d bpm, %s, %s chords, %s phrases%s" % [ARR_NOTE_NAMES[_intRoot % 12], strMode, int(_fltBpm),
			GameSettings.ARR_INSTRUMENT_NAMES[_lead_kind()].to_lower(), "slow" if _intChordLen > 16 else "steady",
			"sparse" if _fltPhraseMul < 0.9 else ("chatty" if _fltPhraseMul > 1.2 else "some"), ", high" if _intLeadOct == 0 else ""]
	_bolStarted = true
	print("[RideMusic] seed %d: %s" % [intNewSeed, strDescription])


func stop() -> void:
	_bolStarted = false
	for plyPad: AudioStreamPlayer in _arrPads:
		_fade(plyPad, -80.0, 2.0)


## Head for home: the next chord is the key's own, with a last slow arpeggio and the bell.
func resolve() -> void:
	if not _bolResolved:
		_bolResolve = true


## After resolve(): the progression picks up again from the next chord change.
func carry_on() -> void:
	_bolResolve = false
	if not _bolResolved:
		return
	_bolResolved = false
	_arrProg = _arrProgSeed.duplicate()
	_intRest = 1
	_arrQuestion = []


## True once resolve() has brought the tune home (until carry_on()).
func is_resolved() -> bool:
	return _bolResolved or _bolResolve


## Rings the bell once, unless it rang in the last fltBellGap seconds.
func ring_bell() -> void:
	if not _bolStarted or _fltBellWait > 0.0:
		return
	_fltBellWait = fltBellGap
	_play(_note(0, 1), "bell", fltBellDb)


func _lead_kind() -> int:
	if intInstrument >= 0:
		return intInstrument
	return GameSettings.intMusicInstrument if GameSettings.intMusicInstrument >= 0 else _intSeedKind


func _process(fltDelta: float) -> void:
	var fltHushWant := clampf(fltHush, 0.0, 1.0)
	if _fxLowpass != null:
		var fltWant := exp(lerpf(log(20000.0), log(fltHushCutoff), fltHushWant))
		_fxLowpass.cutoff_hz = exp(lerpf(log(_fxLowpass.cutoff_hz), log(fltWant), 1.0 - exp(-fltDelta * 2.5)))
	_fltHushNow = lerpf(_fltHushNow, fltHushWant, 1.0 - exp(-fltDelta * 1.5))
	if not _bolStarted:
		return
	_fltClock += fltDelta
	_fltBellWait -= fltDelta
	for intI: int in range(_arrLater.size() - 1, -1, -1):
		var arrEvent: Array = _arrLater[intI]
		if _fltClock >= float(arrEvent[0]):
			_play(int(arrEvent[1]), str(arrEvent[2]), float(arrEvent[3]))
			_arrLater.remove_at(intI)
	var intTickNow := int(_fltClock / _fltEighth)
	while _intTick < intTickNow:
		_intTick += 1
		_on_eighth(_intTick)


func _on_eighth(intT: int) -> void:
	if intT % _intChordLen != 0: # Two (or three) bars of 4/4 in eighths.
		return
	var intCi := floori(float(intT) / float(_intChordLen)) % _arrProg.size()
	if _bolResolve and not _bolResolved:
		_bolResolve = false
		_bolResolved = true
		_arrProg = [0]
		intCi = 0
		_arpeggio()
	var intDeg: int = _arrProg[intCi]
	_chord_pad(intDeg)
	# The chord's root, low and soft, once at the start of each chord.
	_play(_note(intDeg, -1), "lead", fltBassDb - 6.0 * _fltHushNow)
	if _bolResolved:
		return
	# Now and then a phrase: question, then (usually) its answer at the next chance.
	if _intRest > 0:
		_intRest -= 1
		return
	# The train's speed drives how often phrases come: rare standing still, often at speed.
	var fltEnergy := clampf(0.15 + 0.6 * fltSpeed + 0.25 * fltOpenness, 0.0, 1.0) * (1.0 - 0.8 * _fltHushNow)
	if _rngTune.randf() > fltPhraseChance * _fltPhraseMul * (0.4 + 1.2 * fltEnergy) and _arrQuestion.is_empty():
		return
	_phrase(intDeg)


## A short phrase over chord intDeg: a few notes stepping along the scale, landing on one of
## the chord's own notes. An answer repeats the question's shape and comes to rest lower.
func _phrase(intDeg: int) -> void:
	var arrSteps: Array = []
	var arrRhythm: Array = []
	var bolAnswer := not _arrQuestion.is_empty()
	if bolAnswer:
		arrSteps = _arrQuestion[0]
		arrRhythm = _arrQuestion[1]
		_arrQuestion = []
		_intRest = _rngTune.randi_range(1, 3) # Then a breath of a few bars.
	else:
		arrRhythm = ARR_RHYTHMS[_rngTune.randi() % ARR_RHYTHMS.size()]
		var intDir := 1 if _rngTune.randf() < 0.5 else -1
		for intI: int in arrRhythm.size() - 1:
			arrSteps.append(intDir * (2 if _rngTune.randf() < 0.15 else 1))
			if _rngTune.randf() < 0.2:
				intDir = -intDir
		_arrQuestion = [arrSteps, arrRhythm] if _rngTune.randf() < 0.75 else []
		if _arrQuestion.is_empty():
			_intRest = _rngTune.randi_range(1, 3)
	# Work back from where it should land, so the last note is a chord tone.
	var intN := _arrScale.size()
	var arrTones: Array[int] = [intDeg, intDeg + 2]
	if not bolAnswer:
		arrTones.append(intDeg + 4)
	var intLand := _nearest(arrTones, intN + (1 if bolAnswer else 2))
	var arrNotes: Array[int] = [intLand]
	for intI: int in range(arrSteps.size() - 1, -1, -1):
		arrNotes.push_front(arrNotes[0] - int(arrSteps[intI]))
	var fltAt := _fltClock + _fltEighth * 2.0 # Start on the next beat.
	for intI: int in arrNotes.size():
		var fltSoft := -2.5 * float(intI == arrNotes.size() - 1) + _rngTune.randf_range(-2.5, 0.0)
		_arrLater.append([fltAt, _note(arrNotes[intI], _intLeadOct), "lead", fltLeadDb + fltSoft - 2.0 * float(_intLeadOct + 1)])
		if intI < arrRhythm.size():
			fltAt += _fltEighth * float(arrRhythm[intI])


## A slow rising arpeggio of the home chord, for arriving, and the bell.
func _arpeggio() -> void:
	var arrSteps: Array[int] = [0, 2, 4]
	var intN := _arrScale.size()
	for intK: int in arrSteps.size():
		var arrTone: Array[int] = [arrSteps[intK]]
		_arrLater.append([_fltClock + _fltEighth * 2.0 * float(intK + 1), _note(_nearest(arrTone, intN + arrSteps[intK]), -1), "lead", fltLeadDb - 1.0 - float(intK)])
	_arrLater.append([_fltClock + _fltEighth * 10.0, _note(0, 1), "bell", fltBellDb])


func _nearest(arrTones: Array[int], intAt: int) -> int:
	var intBest := intAt
	var intBestGap := 999
	var intN := _arrScale.size()
	for intTone: int in arrTones:
		for intOff: int in [-2 * intN, -intN, 0, intN, 2 * intN]:
			var intC := intTone + intOff
			if absi(intC - intAt) < intBestGap:
				intBestGap = absi(intC - intAt)
				intBest = intC
	return intBest


## MIDI note of a scale step (any integer, wrapping into octaves) in octave intOct from the root.
func _note(intDeg: int, intOct: int) -> int:
	var intN := _arrScale.size()
	var intO := floori(float(intDeg) / float(intN))
	var intI := intDeg - intO * intN
	return _intRoot + 12 * (intO + intOct) + int(_arrScale[intI])


func _chord_pad(intDeg: int) -> void:
	# Fade the old chord out, the new one in, each note moved to the octave nearest the last
	# chord's (smooth voice leading): root, third and fifth.
	for plyPad: AudioStreamPlayer in _arrPads:
		if plyPad.playing:
			_fade(plyPad, -80.0, 4.0)
	var arrNotes: Array[int] = []
	for intStep: int in [intDeg, intDeg + 2, intDeg + 4]:
		var intM := _note(intStep, -1)
		while float(intM) < _fltPadCentre - 6.0:
			intM += 12
		while float(intM) > _fltPadCentre + 6.0:
			intM -= 12
		arrNotes.append(intM)
	var fltSum := 0.0
	for intM: int in arrNotes:
		fltSum += float(intM)
	_fltPadCentre = lerpf(_fltPadCentre, clampf(fltSum / 3.0, 48.0, 60.0), 0.5)
	for intK: int in arrNotes.size():
		var plyPad := _arrPads[_intNextPad]
		_intNextPad = (_intNextPad + 1) % _arrPads.size()
		plyPad.pitch_scale = pow(2.0, float(arrNotes[intK] - 48) / 12.0)
		plyPad.volume_db = -60.0
		plyPad.play(_rngTune.randf_range(0.0, 3.0))
		_fade(plyPad, fltPadDb - (0.0 if intK == 0 else 2.5) - 8.0 * _fltHushNow, 3.5)


func _fade(plyPlayer: AudioStreamPlayer, fltDb: float, fltSeconds: float) -> void:
	var twnFade := create_tween()
	twnFade.tween_property(plyPlayer, "volume_db", fltDb, fltSeconds)
	if fltDb <= -79.0:
		twnFade.tween_callback(plyPlayer.stop)


func _play(intMidi: int, strKind: String, fltDb: float) -> void:
	var plyVoice: AudioStreamPlayer = null
	for plyFree: AudioStreamPlayer in _arrVoices:
		if not plyFree.playing:
			plyVoice = plyFree
			break
	if plyVoice == null:
		plyVoice = _arrVoices[_rngTune.randi() % _arrVoices.size()]
	match strKind:
		"bell":
			plyVoice.stream = _wavChime
			plyVoice.pitch_scale = pow(2.0, float(intMidi - 84) / 12.0)
		_:
			plyVoice.stream = lead_sample(_lead_kind())
			plyVoice.pitch_scale = pow(2.0, float(intMidi - 60) / 12.0)
	plyVoice.volume_db = fltDb - 8.0 * _fltHushNow
	plyVoice.play()


# ------------------------------------------------------------------ instruments (synthesised once)

## Partials at middle C: each [ratio, level, decay per second]; with an attack time.
static func _additive(arrParts: Array[Array], fltSeconds: float, fltAttack: float, fltLevel: float) -> PackedFloat32Array:
	var fltF := 261.63
	var intN := int(INT_RATE * fltSeconds)
	var arrSamples := PackedFloat32Array()
	arrSamples.resize(intN)
	for intI: int in intN:
		var fltT := float(intI) / INT_RATE
		var fltV := 0.0
		for arrPart: Array in arrParts:
			fltV += sin(TAU * fltF * float(arrPart[0]) * fltT) * float(arrPart[1]) * exp(-fltT * float(arrPart[2]))
		arrSamples[intI] = fltV * minf(fltT / fltAttack, 1.0) * fltLevel
	_fade_tail(arrSamples)
	return arrSamples


## Fades the last 0.3 s so a sample never clicks off.
static func _fade_tail(arrSamples: PackedFloat32Array) -> void:
	var intN := arrSamples.size()
	var intTail := int(INT_RATE * 0.3)
	for intI: int in intTail:
		arrSamples[intN - intTail + intI] *= 1.0 - float(intI) / float(intTail)


static func _make_piano() -> AudioStreamWAV:
	# A soft felt piano: mostly the fundamental, a gentle second and third, all rounded off
	# (the felt dulls the hammer), fading slowly.
	return _to_wav(_additive([[1.0, 1.0, 0.9], [2.001, 0.28, 1.6], [3.003, 0.08, 2.6], [4.006, 0.03, 3.6]], 4.5, 0.012, 0.42))


static func _make_epiano() -> AudioStreamWAV:
	# A warm electric piano: a sine with a soft bell-like tine on the attack (FM), a slow
	# tremolo, a long mellow decay.
	var fltF := 261.63
	var intN := int(INT_RATE * 4.5)
	var arrSamples := PackedFloat32Array()
	arrSamples.resize(intN)
	for intI: int in intN:
		var fltT := float(intI) / INT_RATE
		var fltIndex := 1.2 * exp(-fltT * 5.0) + 0.15
		var fltV := sin(TAU * fltF * fltT + fltIndex * sin(TAU * fltF * fltT)) * exp(-fltT * 0.8)
		fltV += sin(TAU * fltF * 14.0 * fltT) * 0.03 * exp(-fltT * 30.0) # Tine.
		fltV *= 1.0 + 0.08 * sin(TAU * 4.5 * fltT)
		arrSamples[intI] = fltV * minf(fltT / 0.004, 1.0) * 0.36
	_fade_tail(arrSamples)
	return _to_wav(arrSamples)


static func _make_marimba() -> AudioStreamWAV:
	# A soft marimba (soft mallets): a round fundamental and its tuned bar partials (4x and
	# 10x), short and woody.
	return _to_wav(_additive([[1.0, 1.0, 2.2], [3.93, 0.16, 9.0], [9.8, 0.03, 18.0]], 2.4, 0.004, 0.5))


static func _make_flute() -> AudioStreamWAV:
	# A breathy flute: a gentle swell, a pure tone with a little second and third, a touch of
	# breath noise and a slow, late vibrato, then a soft fade.
	var fltF := 261.63
	var intN := int(INT_RATE * 2.6)
	var arrSamples := PackedFloat32Array()
	arrSamples.resize(intN)
	var rngBreath := RandomNumberGenerator.new()
	rngBreath.seed = 3
	var fltBreath := 0.0
	var fltPhase := 0.0
	for intI: int in intN:
		var fltT := float(intI) / INT_RATE
		var fltVib := 1.0 + 0.006 * sin(TAU * 5.0 * fltT) * smoothstep(0.3, 0.9, fltT)
		fltPhase += TAU * fltF * fltVib / INT_RATE
		var fltV := sin(fltPhase) + 0.18 * sin(2.0 * fltPhase) + 0.06 * sin(3.0 * fltPhase)
		fltBreath += (rngBreath.randf_range(-1.0, 1.0) - fltBreath) * 0.3
		var fltEnv := smoothstep(0.0, 0.12, fltT) * (1.0 - smoothstep(1.2, 2.6, fltT))
		arrSamples[intI] = (fltV + fltBreath * 0.12) * fltEnv * 0.36
	return _to_wav(arrSamples)


static func _make_music_box() -> AudioStreamWAV:
	# A soft music box: a pure comb tone an octave up with a faint high overtone, ringing.
	return _to_wav(_additive([[2.0, 1.0, 1.1], [5.98, 0.12, 3.5], [1.0, 0.18, 1.6]], 3.5, 0.002, 0.3))


static func _make_chime() -> AudioStreamWAV:
	# A small bell (C6): inharmonic partials, long shimmering decay.
	var fltF := 1046.5
	var intN := int(INT_RATE * 5.0)
	var arrSamples := PackedFloat32Array()
	arrSamples.resize(intN)
	var arrParts: Array[Array] = [[1.0, 1.0, 0.7], [2.76, 0.4, 1.6], [5.4, 0.18, 2.8], [8.93, 0.08, 4.0], [0.5, 0.15, 0.9]]
	for intI: int in intN:
		var fltT := float(intI) / INT_RATE
		var fltV := 0.0
		for arrPart: Array in arrParts:
			fltV += sin(TAU * fltF * float(arrPart[0]) * fltT) * float(arrPart[1]) * exp(-fltT * float(arrPart[2]))
		arrSamples[intI] = fltV * minf(fltT / 0.003, 1.0) * 0.32
	return _to_wav(arrSamples)


static func _make_pad() -> AudioStreamWAV:
	# A warm, slowly breathing tone at C3, looping seamlessly (every partial fits a whole
	# number of cycles into the loop).
	var fltSeconds := 4.0
	var intN := int(INT_RATE * fltSeconds)
	var fltBase := roundf(130.81 * fltSeconds) / fltSeconds
	var arrSamples := PackedFloat32Array()
	arrSamples.resize(intN)
	var arrParts: Array[Array] = [[1.0, 1.0], [2.0, 0.35], [3.0, 0.12], [4.0, 0.05]]
	for intI: int in intN:
		var fltT := float(intI) / INT_RATE
		var fltV := 0.0
		for arrPart: Array in arrParts:
			var fltFreq := fltBase * float(arrPart[0])
			fltV += sin(TAU * fltFreq * fltT) * float(arrPart[1])
			fltV += sin(TAU * (fltFreq + 1.0 / fltSeconds) * fltT + 1.3) * float(arrPart[1]) * 0.7 # A slow chorus.
		fltV *= 0.85 + 0.15 * sin(TAU * fltT / fltSeconds)
		arrSamples[intI] = fltV * 0.22
	var wavPad := _to_wav(arrSamples)
	wavPad.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wavPad.loop_begin = 0
	wavPad.loop_end = intN
	return wavPad


static func _to_wav(arrSamples: PackedFloat32Array) -> AudioStreamWAV:
	var arrData := PackedByteArray()
	arrData.resize(arrSamples.size() * 2)
	for intI: int in arrSamples.size():
		arrData.encode_s16(intI * 2, int(clampf(arrSamples[intI], -1.0, 1.0) * 32767.0))
	var wavNew := AudioStreamWAV.new()
	wavNew.format = AudioStreamWAV.FORMAT_16_BITS
	wavNew.mix_rate = INT_RATE
	wavNew.stereo = false
	wavNew.data = arrData
	return wavNew
