class_name NtAmbienceLayer
extends Resource
## One sound of an NtAmbience: an instrument, or a WAV of your own, stretched until only its colour is left.

## What is stretched. A WAV is used if there is one, the instrument if not.
@export var resPatch: NtPatch
@export var resWav: NtWav
## The notes it holds, semitones above the key's low note. The key's own (0, 12, 24) and its fifth (7, 19, 31) fit under every song.
@export var strNotes: String = "12 19 24"
## Against the ambience's other layers, dB.
@export var fltDb: float = 0.0
## How many times slower than it was made.
@export_range(1.0, 200.0) var fltStretch: float = 20.0
## Length of its loop. Give each layer another, and the whole takes very long to repeat.
@export_range(4.0, 120.0) var fltSeconds: float = 37.0
## Shuts out what is higher than this. It is made at 16000 frames a second, so there is nothing above 8000.
@export_range(100.0, 8000.0) var fltLowpassHz: float = 3000.0
## Smears each note over those next to it: 0 is clear, 10 a haze.
@export_range(0, 40) var intBlur: int = 1


func notes() -> PackedInt32Array:
	var pckOut: PackedInt32Array = PackedInt32Array()
	for strNote: String in strNotes.split(" ", false):
		pckOut.append(strNote.to_int())
	return pckOut
