class_name NtAmbience
extends Resource
## The sound of a place, for well under the tune: a few NtAmbienceLayers. Give one to a style (NtStyle.resAmbience) and it is heard
## in that style's area. The ones that come with it are in ambiences/.

@export var strName: String = ""
@export var arrLayers: Array[NtAmbienceLayer] = []
## Louder or quieter than other ambiences, dB.
@export var fltDb: float = 0.0
