class_name NtDrumPatch
extends Resource
## One drum: a falling tone, a burst of noise and a clash of metal, each optional. NtDrumVoice makes the
## sample.

@export var strName: String = ""
@export var fltGain: float = 0.8

@export_group("Tone")
@export var fltTone: float = 0.0
@export var fltToneFromHz: float = 180.0
@export var fltToneToHz: float = 50.0
@export var fltToneFall: float = 0.03
@export var fltToneDecay: float = 0.2

@export_group("Noise")
@export var fltNoise: float = 0.0
@export var fltNoiseDecay: float = 0.1
@export var fltNoiseLowHz: float = 800.0
@export var fltNoiseHighHz: float = 9000.0
## A hand clap is a few bursts, this many, 11 ms apart.
@export var intBursts: int = 1
## The 80s gated reverb: a wash of noise this loud, cut off dead after fltGateSeconds.
@export var fltGate: float = 0.0
@export var fltGateSeconds: float = 0.2

@export_group("Metal")
@export var fltMetal: float = 0.0
@export var fltMetalHz: float = 420.0
@export var fltMetalDecay: float = 0.05

@export_group("Finish")
@export var fltClick: float = 0.0
@export var fltDrive: float = 1.0
@export var fltSeconds: float = 0.5
@export var intBits: int = 0

## A WAV that is played in its place. Set by NtComposer from the style, and kept in a saved song.
@export_storage var resWav: NtWav
