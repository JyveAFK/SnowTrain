class_name NtStyle
extends Resource
## A kind of music: its tempo, scales, chords, instruments and rhythms. NtComposer makes songs from it.
## The ones that come with it are in styles/; open one in the inspector to change it, or copy it for a new one.
##
## Rhythms are written as in a tracker, one character for each of a bar's 16 steps.

## The instruments that a WAV can stand in for. BELL is the tune in the bridge.
enum Slot { BASS, PAD, ARP, LEAD, BELL, KICK, SNARE, HAT, OPEN_HAT, CLAP, TOM, CRASH }

@export var strName: String = ""
## Plays the tunes of the style of this name: a song number gives the same tune in both. For a copy of a style under a new name.
## Empty: tunes of its own.
@export var strTunesOf: String = ""
## Slowest and fastest tempo, beats a minute.
@export var vc2Bpm: Vector2 = Vector2(95.0, 110.0)
## How late the off-beat steps come, as a share of a step.
@export_range(0.0, 0.4) var fltSwing: float = 0.0
## What is played when, four bars a line: a name, a kind of passage (V verse, C chorus, B bridge), and the parts:
## d drums, b bass, p pad, a arp, l lead, h lead with a second voice.
@export var strForm: PackedStringArray = PackedStringArray()
## Ways to open, in place of the form's first section; one is picked for each song. Each is its four-bar lines with commas between,
## without the name: "V p, V pa". Empty text is no intro at all. List one twice and it comes up twice as often. With none
## here, every song opens as in the form.
@export var strIntros: PackedStringArray = PackedStringArray()
## The chance that a song has its middle 8, the form's B lines.
@export_range(0.0, 1.0) var fltBridge: float = 1.0

@export_group("Harmony")
## The key of every song. Auto: one is picked for each.
@export_enum("Auto:-1", "C:0", "C#:1", "D:2", "D#:3", "E:4", "F:5", "F#:6", "G:7", "G#:8", "A:9", "A#:10", "B:11") var intKey: int = -1
## Semitones above the key, seven to a scale; one is picked for each song.
@export var strScales: PackedStringArray = PackedStringArray(["0 2 3 5 7 8 10"])
## Chords as steps of the scale, 0 is the home chord; one each bar, or as many bars as fit in four.
@export var strVerseChords: PackedStringArray = PackedStringArray(["0 5 2 6"])
@export var strChorusChords: PackedStringArray = PackedStringArray(["5 6 0 0"])
@export var strBridgeChords: PackedStringArray = PackedStringArray(["3 0 5 4"])
## Four notes to a chord, not three.
@export var bolSevenths: bool = false
## The chord on the fifth step gets a major third, which pulls harder towards home.
@export var bolLeadingNote: bool = false

@export_group("Instruments")
## One of each is picked for each song.
@export var arrBass: Array[NtPatch] = []
@export var arrPad: Array[NtPatch] = []
@export var arrArp: Array[NtPatch] = []
@export var arrLead: Array[NtPatch] = []
## Plays the lead in the bridge.
@export var arrBell: Array[NtPatch] = []
@export var resKick: NtDrumPatch
@export var resSnare: NtDrumPatch
@export var resHat: NtDrumPatch
@export var resOpenHat: NtDrumPatch
@export var resClap: NtDrumPatch
@export var resTom: NtDrumPatch
@export var resCrash: NtDrumPatch

## WAVs of your own for any of these, one or all; the rest stay made up.
@export var dicWavs: Dictionary[Slot, NtWav] = {}

@export_group("Rhythms")
## Kick | snare | hat | open hat | clap | tom. X is loud, x normal, o soft, a dot nothing. For the tom, a digit is how high.
@export var strVerseDrums: PackedStringArray = PackedStringArray()
@export var strChorusDrums: PackedStringArray = PackedStringArray()
## r root, R root an octave up, 5 fifth, 3 third, 7 seventh, n a step towards the next chord, - held, a dot nothing.
@export var strVerseBass: PackedStringArray = PackedStringArray()
@export var strChorusBass: PackedStringArray = PackedStringArray()
## 0 is the lowest note of the chord, 1 the next up, and so on to 7.
@export var strVerseArps: PackedStringArray = PackedStringArray()
@export var strChorusArps: PackedStringArray = PackedStringArray()
## x strikes the chord, - holds it.
@export var strPadRhythms: PackedStringArray = PackedStringArray(["x---------------"])
## The pad is one channel running through the chord's notes too fast to tell apart, as chiptunes do.
@export var bolChipChords: bool = false
## x a note, - held, a dot nothing. The last bar of each phrase uses an ending.
@export var strLeadRhythms: PackedStringArray = PackedStringArray()
@export var strLeadEndings: PackedStringArray = PackedStringArray()

@export_group("Motif")
## A tune that every song of this style comes back to, so you know it when you hear it: eight bars (or four, played
## twice) for the chorus, in place of a made-up one. 0 is the home note, 1 the next step of the scale, up to 9; a is one step
## below home, b two, up to g; - held, a dot nothing.
@export var strMotif: PackedStringArray = PackedStringArray()
## Moves the lead by this many octaves.
@export_range(-2, 1) var intLeadOctave: int = 0

@export_group("Oddities")
## Share of the arp's notes that stutter or are cut short.
@export_range(0.0, 1.0) var fltGlitch: float = 0.0
## The lead slides between joined notes over this many ticks (six to a step), like a siren. 0 is only now and then, quickly.
@export_range(0, 60) var intGlide: int = 0
## The lead's second voice plays the tune itself, this many cents out of tune, and not a third below.
@export var fltSourCents: float = 0.0
## Held on the key's low note all through the bass part.
@export var resHum: NtPatch

@export_group("Mood")
## Gloom: how much slower a song goes, how much quieter its drums are, and other drums that take over (empty: the
## usual ones).
@export_range(0.7, 1.0) var fltGloomTempo: float = 0.93
@export var fltGloomDrumsDb: float = -7.0
@export var strGloomDrums: PackedStringArray = PackedStringArray()
## Calm: how much quieter the drums are, and brighter chords for under the same tunes (empty: the usual ones).
@export var fltCalmDrumsDb: float = -14.0
@export var strCalmVerseChords: PackedStringArray = PackedStringArray()
@export var strCalmChorusChords: PackedStringArray = PackedStringArray()

@export_group("Ambience")
## What is heard very quietly under the tunes, and alone when they rest. Null: only the tunes.
@export var resAmbience: NtAmbience

@export_group("Mix")
@export var fltDrumsDb: float = 0.0
@export var fltBassDb: float = 0.0
@export var fltPadDb: float = 0.0
@export var fltArpDb: float = 0.0
@export var fltLeadDb: float = 0.0
## How far the kick pushes the other parts down.
@export_range(0.0, 1.0) var fltPump: float = 0.3
@export_range(0.0, 1.0) var fltReverb: float = 0.3


## The name that goes into the dice with a song's number.
func tunes_name() -> String:
	return strName if strTunesOf.is_empty() else strTunesOf
