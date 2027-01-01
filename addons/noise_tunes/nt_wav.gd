class_name NtWav
extends Resource
## A WAV of your own in place of a made-up instrument (NtStyle.dicWavs). One clean note for a synth, or one hit for a
## drum. NtWavVoice finds out how high it is and where it can loop, so all it needs is the file.

@export var sndWav: AudioStream
## Louder or quieter than it comes out by itself, dB.
@export var fltDb: float = 0.0
## The note that is played in it (60 is middle C), if it is found wrong. 0: found by itself. Not for drums.
@export_range(0.0, 127.0, 0.01) var fltNote: float = 0.0
## Samples a second, where the file has it wrong, as many from old trackers do: 8287 or 16574. 0: as the file says. A synth
## is tuned by ear whatever this is, so it matters most for drums: higher is higher and shorter.
@export var intRate: int = 0

## Made once, with and without a loop, and kept.
var objLooped: NtSample
var objOnce: NtSample


## From a file anywhere on the disk, such as one the player picked. Null if it cannot be read.
static func from_file(strPath: String, intNewRate: int = 0) -> NtWav:
	var sndNew: AudioStreamWAV = AudioStreamWAV.load_from_file(strPath)
	if sndNew == null or sndNew.get_length() <= 0.0:
		return null
	var resNew: NtWav = NtWav.new()
	resNew.sndWav = sndNew
	resNew.intRate = intNewRate
	return resNew
