class_name NtSample
extends RefCounted
## A finished instrument sample, as the tracker plays it.

var pckData: PackedFloat32Array = PackedFloat32Array()
## The note it was made at, and how many samples of it go by per output frame at that note.
var fltRootNote: float = 60.0
var fltStep: float = 1.0
## Where the loop starts, or -1 for a sample that plays once.
var intLoopStart: int = -1
## The last sample before the loop goes back, or before the end.
var intEnd: int = 0
## Loudness that brings its peak to 1.
var fltLevel: float = 1.0
