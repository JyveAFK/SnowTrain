class_name NtSong
extends Resource
## A song: patterns for each part, and the order they play in. NtComposer writes them. NoiseTunes.save_song() puts one in a file of its own,
## which keeps every note, and NoiseTunes.play_song() plays it.

enum Part { DRUMS, BASS, PAD, ARP, LEAD }
const INT_PARTS: int = 5
const STR_PARTS: Array[String] = ["Drums", "Bass", "Pad", "Arp", "Lead"]

@export var strTitle: String = ""
@export var strKey: String = ""
## The key, as a note in the bass's octave.
@export var intRoot: int = 38
@export var intSeed: int = 0
@export var resStyle: NtStyle
@export var fltBpm: float = 100.0
## One entry per four bars: a pattern for each Part, or null where it rests.
@export var arrOrder: Array[Array] = []
## What each entry is: "Intro", "Verse", ...
@export var arrSections: Array[String] = []
## Set while it plays: its notes are kept as they are, never written anew from its number, and whether it goes round until something else is asked for.
var bolWritten: bool = false
var bolRepeat: bool = false
## The file that this is a copy of, or empty.
var strFile: String = ""
## While it is edited: a number for each entry, which it keeps when it is moved, so that the player can follow it. Empty otherwise.
var pckBlocks: PackedInt32Array = PackedInt32Array()


## One of its own, to play or to change. A pattern that comes up twice in this song does so in the copy.
func copy() -> NtSong:
	var objOut: NtSong = NtSong.new()
	objOut.strFile = strFile if resource_path.is_empty() else resource_path
	objOut.strTitle = strTitle
	objOut.strKey = strKey
	objOut.intRoot = intRoot
	objOut.intSeed = intSeed
	objOut.resStyle = resStyle
	objOut.fltBpm = fltBpm
	objOut.arrSections = arrSections.duplicate()
	objOut.pckBlocks = pckBlocks.duplicate()
	var dicCopies: Dictionary[NtPattern, NtPattern] = {}
	for arrEntry: Array in arrOrder:
		var arrNew: Array[NtPattern] = []
		for objPattern: NtPattern in arrEntry:
			if objPattern != null and not dicCopies.has(objPattern):
				dicCopies[objPattern] = objPattern.copy()
			arrNew.append(null if objPattern == null else dicCopies[objPattern])
		objOut.arrOrder.append(arrNew)
	return objOut


## A copy for NoiseTunes to play. A pattern without any notes is left out of it.
func to_play(bolRound: bool) -> NtSong:
	var objOut: NtSong = copy()
	objOut.bolWritten = true
	objOut.bolRepeat = bolRound
	for arrEntry: Array in objOut.arrOrder:
		for intPart: int in arrEntry.size():
			var objPattern: NtPattern = arrEntry[intPart]
			if objPattern != null and objPattern.is_empty():
				arrEntry[intPart] = null
	return objOut


## Takes the finished sound of patterns that are just the same in another version of this song.
func reuse(objOther: NtSong) -> void:
	if objOther == null or not is_equal_approx(objOther.fltBpm, fltBpm) or objOther.resStyle != resStyle:
		return
	var dicSame: Dictionary[int, NtPattern] = {}
	for arrEntry: Array in objOther.arrOrder:
		for objPattern: NtPattern in arrEntry:
			if objPattern != null and not dicSame.has(objPattern.mark()):
				dicSame[objPattern.mark()] = objPattern
	for arrEntry: Array in arrOrder:
		for intPart: int in arrEntry.size():
			var objPattern: NtPattern = arrEntry[intPart]
			if objPattern != null and dicSame.has(objPattern.mark()):
				arrEntry[intPart] = dicSame[objPattern.mark()]


func seconds() -> float:
	return float(arrOrder.size()) * float(NtPattern.INT_ROWS) * 15.0 / fltBpm


## Where a row starts, in frames. The off-beat rows come late by the style's swing.
func row_frame(intRow: int, fltRate: float) -> int:
	var fltLong: float = fltRate * 15.0 / fltBpm
	return roundi((float(intRow) + (resStyle.fltSwing if intRow % 2 == 1 else 0.0)) * fltLong)
