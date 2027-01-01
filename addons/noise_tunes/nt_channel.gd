class_name NtChannel
extends Resource
## One tracker channel of a pattern: for each row a note, its volume and an effect with its value.

const INT_EMPTY: int = -1
const INT_OFF: int = -2

## The effects, as in ProTracker where it has them.
enum Fx {
	NONE,
	## 0xy: the note, then x and y semitones up, one per tick: a whole chord on one channel.
	ARPEGGIO,
	## 3xx: slides to the row's note in so many ticks, without striking it again.
	SLIDE_TO,
	## 4xy: x is the speed, y the depth.
	VIBRATO,
	## E9x: strikes it again every x ticks.
	RETRIGGER,
	## ECx: cut after x ticks.
	CUT,
}

## An NtPatch or an NtDrumPatch.
@export var resPatch: Resource
## Which of a style's instruments it is (NtStyle.Slot), or -1 for the hum.
@export var intSlot: int = -1
@export var fltPan: float = 0.0
@export var fltGain: float = 1.0
## Out of tune by this many semitones.
@export var fltDetune: float = 0.0
## An echo of another channel of the pattern: the one at this place, or -1 for a channel with notes of its own, so many rows later.
@export var intEchoOf: int = -1
@export var intEchoRows: int = 0
@export var pckNotes: PackedInt32Array = PackedInt32Array()
@export var pckVolumes: PackedFloat32Array = PackedFloat32Array()
@export var pckFx: PackedByteArray = PackedByteArray()
@export var pckValues: PackedByteArray = PackedByteArray()


func _init(resNewPatch: Resource = null, intRows: int = NtPattern.INT_ROWS, fltNewPan: float = 0.0, fltNewGain: float = 1.0) -> void:
	resPatch = resNewPatch
	fltPan = fltNewPan
	fltGain = fltNewGain
	pckNotes.resize(intRows)
	pckNotes.fill(INT_EMPTY)
	pckVolumes.resize(intRows)
	pckFx.resize(intRows)
	pckValues.resize(intRows)


func put(intRow: int, intNote: int, fltVolume: float = 1.0) -> void:
	pckNotes[intRow] = intNote
	pckVolumes[intRow] = fltVolume


func put_fx(intRow: int, intFx: Fx, intValue: int) -> void:
	pckFx[intRow] = intFx
	pckValues[intRow] = intValue


## One of its own, with the same instrument. That is shared, as nothing here changes it.
func copy() -> NtChannel:
	var objOut: NtChannel = NtChannel.new(resPatch, 0, fltPan, fltGain)
	objOut.intSlot = intSlot
	objOut.fltDetune = fltDetune
	objOut.intEchoOf = intEchoOf
	objOut.intEchoRows = intEchoRows
	objOut.pckNotes = pckNotes.duplicate()
	objOut.pckVolumes = pckVolumes.duplicate()
	objOut.pckFx = pckFx.duplicate()
	objOut.pckValues = pckValues.duplicate()
	return objOut


## Fills it with another channel's notes, so many rows later.
func echo(objFrom: NtChannel, intRows: int) -> void:
	clear()
	for intRow: int in range(intRows, pckNotes.size()):
		pckNotes[intRow] = objFrom.pckNotes[intRow - intRows]
		pckVolumes[intRow] = objFrom.pckVolumes[intRow - intRows]
		pckFx[intRow] = objFrom.pckFx[intRow - intRows]
		pckValues[intRow] = objFrom.pckValues[intRow - intRows]


func clear() -> void:
	pckNotes.fill(INT_EMPTY)
	pckVolumes.fill(0.0)
	pckFx.fill(Fx.NONE)
	pckValues.fill(0)


func is_empty() -> bool:
	for intNote: int in pckNotes:
		if intNote >= 0:
			return false
	return true
