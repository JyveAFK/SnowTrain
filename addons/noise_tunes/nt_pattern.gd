class_name NtPattern
extends Resource
## Four bars (64 rows, as in a MOD) of one part of a song.

const INT_ROWS: int = 64
const INT_TICKS: int = 6

## Its name on the tracker's screen.
@export var strName: String = ""
@export var arrChannels: Array[NtChannel] = []
## Rows where the kick makes this part duck, and how far (0 is not at all).
@export var pckKicks: PackedInt32Array = PackedInt32Array()
@export var fltPump: float = 0.0
## Finished sound, once NtRenderJob has been over it: the pattern, and what rings on after it.
var pckSound: PackedVector2Array = PackedVector2Array()
var pckTail: PackedVector2Array = PackedVector2Array()
var bolReady: bool = false


## One of its own, without the finished sound.
func copy() -> NtPattern:
	var objOut: NtPattern = NtPattern.new()
	objOut.strName = strName
	objOut.pckKicks = pckKicks.duplicate()
	objOut.fltPump = fltPump
	for objChannel: NtChannel in arrChannels:
		objOut.arrChannels.append(objChannel.copy())
	return objOut


## Alike for two patterns that sound the same.
func mark() -> int:
	var arrAll: Array = [fltPump, pckKicks]
	for objChannel: NtChannel in arrChannels:
		arrAll.append_array([objChannel.resPatch.get_instance_id(), objChannel.fltPan, objChannel.fltGain, objChannel.fltDetune, objChannel.pckNotes,
			objChannel.pckVolumes, objChannel.pckFx, objChannel.pckValues])
	return hash(arrAll)


## Has the echoes follow a change of the channels they are of.
func refresh_echoes() -> void:
	for objChannel: NtChannel in arrChannels:
		if objChannel.intEchoOf >= 0:
			objChannel.echo(arrChannels[objChannel.intEchoOf], objChannel.intEchoRows)


## Takes out all its notes and kicks. The channels stay.
func clear() -> void:
	pckKicks.clear()
	for objChannel: NtChannel in arrChannels:
		objChannel.clear()


func is_empty() -> bool:
	for objChannel: NtChannel in arrChannels:
		if not objChannel.is_empty():
			return false
	return true
