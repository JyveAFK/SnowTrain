class_name NoiseTunes
extends Node
## Plays endless made-up synthwave: add one to a scene, give it styles, and call play(). When a song ends
## the next begins. Songs are written by NtComposer and turned into sound a few seconds ahead of time,
## on a thread, or a little each frame where there are none (a web build). Playing them back costs
## next to nothing.
##
## A game with music for each area calls enter_area() as the player crosses over, and keeps fltGloom and fltCalm up to date:
## those are heard at once in the mix, and in what is played from the next song on.
##
## A style can have an ambience, a stretched sound kept well under the tunes. While the player is at a screen, or whenever the game
## calls rest(), the tune takes a break and leaves it alone.
##
## Sound goes through its own "Tunes" bus into "Music" if the game has one, else "Master".

signal song_started(objNewSong: NtSong)

const STR_STYLES: String = "res://addons/noise_tunes/styles/"
const STR_FACTIONS: String = "res://addons/noise_tunes/styles/factions/"
const STR_TRAIN: String = "res://addons/noise_tunes/styles/train/"
const STR_AMBIENCES: String = "res://addons/noise_tunes/ambiences/"
const STR_SONGS: String = "res://addons/noise_tunes/songs/"
const STR_BUS: String = "Tunes"
const STR_ROOM_BUS: String = "TunesRoom"
const STR_WIDE_BUS: String = "TunesWide"
const FLT_SILENT_DB: float = -60.0
## Turned down by this much on the way into the limiter, so it only catches the loudest beats.
const FLT_LEVEL_DB: float = -2.0
## The intensity at which each part (NtSong.Part) comes in, and is fully there.
const VC2_PART_IN: Array[Vector2] = [Vector2(0.4, 0.55), Vector2(0.2, 0.35), Vector2(-1.0, 0.0), Vector2(0.05, 0.2), Vector2(0.6, 0.8)]
const INT_BLOCK: int = 2048
## Made-up songs are numbered from 1 to this.
const INT_NUMBERS: int = 999999
## The shortest fade from a song to a changed version of it, frames.
const INT_SWAP: int = 256
## How fast the mix follows the gloom and the calm, a second: a gust of rain is not heard, a shower is.
const FLT_MOOD_SPEED: float = 0.08
## By NtSong.Part: how much louder each is at full gloom and at full calm, dB. The drums are the style's own.
const FLT_GLOOM_DB: Array[float] = [0.0, 0.0, 3.0, -3.0, -1.0]
const FLT_CALM_DB: Array[float] = [0.0, -5.0, 2.0, 0.0, -1.0]
## Taken off everything at full gloom, dB, for what the pad and the reverb add.
const FLT_GLOOM_TRIM_DB: float = -2.5
## What full gloom leaves of the high end, Hz.
const FLT_GLOOM_HZ: float = 3800.0
const FLT_OPEN_HZ: float = 16000.0
## Songs are written this many entries before the last one ends.
const INT_AHEAD: int = 4
## Sound is made for this many entries ahead, no more, as it takes some 2.5 MB for each part.
const INT_MAKE_AHEAD: int = 6

## The styles to pick from. Empty: all that come with it.
@export var arrStyles: Array[NtStyle] = []
@export var bolAutoplay: bool = false
## Frames a second. An Amiga managed 28,867; half as many as this halves the work and the memory.
@export var intRate: int = 32000
## Seconds of sound handed over ahead of time: how long the game may stall before the music breaks up.
@export_range(0.2, 2.0) var fltBuffer: float = 0.75
## How long a frame may be held up where there are no threads, milliseconds.
@export var fltFrameMs: float = 2.0
## Reverb and chorus on the pads, arps and lead.
@export var bolRoom: bool = true
## How much is going on, 0 to 1: 0 is only the pad, then arp, bass, drums and lead join in.
@export_range(0.0, 1.0) var fltIntensity: float = 1.0
## Something is wrong, 0 to 1: everything drops out but the bass, and the hum under it in a style that has one.
@export_range(0.0, 1.0) var fltTension: float = 0.0
## Shuts out the high end, 0 to 1: indoors, under water, or behind a menu.
@export_range(0.0, 1.0) var fltMuffled: float = 0.0
## Gloom, 0 to 1: fewer drums, more pad and reverb, a darker, slower sound. For rain, a cave or bad news.
@export_range(0.0, 1.0) var fltGloom: float = 0.0
## Calm, 0 to 1: the drums and bass thin out and the chords brighten. For a sunrise or a safe place.
@export_range(0.0, 1.0) var fltCalm: float = 0.0
## The key of every song, whatever its style. Auto: the style's, or one picked for each song. This and fltBpm count from the next
## song on; rewrite() has the one that is playing follow too.
@export_enum("Auto:-1", "C:0", "C#:1", "D:2", "D#:3", "E:4", "F:5", "F#:6", "G:7", "G#:8", "A:9", "A#:10", "B:11") var intKey: int = -1
## The tempo of every song, beats a minute, exactly: gloom does not slow it. 0: picked from the style's.
@export_range(0.0, 240.0) var fltBpm: float = 0.0
## How soon the music follows the player into another area, in bars, four at a time. 0 lets the song finish first.
@export_range(0, 64, 4) var intAreaBars: int = 0
@export_range(-60.0, 6.0) var fltVolumeDb: float = 0.0

## The tune and the ambience, each on or off by itself. A tune that is switched off waits where it was, and goes on from there.
@export var bolTune: bool = true
@export var bolAmbience: bool = true
## How long either takes to come and go when it is switched, seconds.
@export_range(0.0, 10.0) var fltSwitchFade: float = 1.0

## Holds everything where it is, the ambience and the breaks too, until it is false again. play() and stop() end it.
@export var bolPaused: bool = false

## Keeps the four bars that are playing going round and round, until it is false again or the game jumps elsewhere.
@export var bolLoopEntry: bool = false

@export_group("Ambience")
## How much quieter than the tune it is, and how much of that it gets back while the tune rests or is off, dB.
@export_range(-60.0, 0.0) var fltAmbienceDb: float = -16.0
@export_range(0.0, 30.0) var fltAmbienceLiftDb: float = 6.0
## For where neither the area nor the song's style has one. Null: only the tune.
@export var resAmbience: NtAmbience
## How long one takes to fade into the next, seconds.
@export_range(0.1, 30.0) var fltAmbienceFade: float = 6.0
## How many are kept ready, at 2 to 3 MB for each layer.
@export_range(1, 32) var intAmbienceKeep: int = 4

@export_group("Breaks")
## Whether the tune takes a break now and then while the player is at a screen. rest() works either way.
@export var bolBreaks: bool = true
## The game sets this while the player is at a menu, a map or a shop.
@export var bolAtScreen: bool = false
## Plays on while the game is paused, and takes a pause as being at a screen.
@export var bolPlayPaused: bool = true
## Seconds at the screen before a break, and how long it lasts: from the least to the most.
@export var vc2BreakAfter: Vector2 = Vector2(60.0, 150.0)
@export var vc2BreakLength: Vector2 = Vector2(20.0, 45.0)
## How long the tune takes to fade out, and the next one to fade in, seconds.
@export_range(0.1, 30.0) var fltBreakFadeOut: float = 6.0
@export_range(0.0, 30.0) var fltBreakFadeIn: float = 5.0
## Also takes breaks where there is no ambience to hear, which leaves silence.
@export var bolSilentBreaks: bool = false

var objSong: NtSong
var objNextSong: NtSong
var intEntry: int = 0
## Where the game has asked to jump to, or -1, and the same song written anew. Both wait for the end of the four bars.
var intJump: int = -1
var objRewrite: NtSong
var intSongSeed: int = 1
## Frames into the current four bars, and whether anything is playing or still waiting for its first sound.
var intAt: int = 0
var bolPlaying: bool = false
var bolStarting: bool = false
## The entry before this one, which is still heard for a moment, and how many frames the players hold.
var intEntryBefore: int = 0
var intHolds: int = 0
var arrPlayers: Array[AudioStreamPlayer] = []
var arrBacks: Array[AudioStreamGeneratorPlayback] = []
## What rings on from the four bars before, per part.
var arrTails: Array[PackedVector2Array] = []
var pckNothing: PackedVector2Array = PackedVector2Array()
var dicSamples: Dictionary[Resource, Dictionary] = {}
var objJob: NtRenderJob
var objThread: Thread
var bolQuit: bool = false
## Whether the players are held now, as bolPaused asks.
var bolHeld: bool = false
## A song has ended, and its instruments may no longer be needed.
var bolTidy: bool = false
var fltFade: float = 1.0
var fltFadeTo: float = 1.0
var fltFadeSeconds: float = 1.0
var resWaitingStyle: NtStyle
var intWaitingSeed: int = 0
var bolWaiting: bool = false
## The saved song that is waited for, in place of a style and a number.
var objWaitingSong: NtSong
var intWaitingEntry: int = 0
## The music of the area the player is in (null: any of arrStyles), and how many bars ago they crossed into it.
var resArea: NtStyle
var intBarsSince: int = 0
## The gloom and the calm as the mix has them now.
var fltGloomNow: float = 0.0
var fltCalmNow: float = 0.0
var nodAmbience: NtAmbiencePlayer
## One the game has asked for, whatever the area.
var resOwnAmbience: NtAmbience
## How far the tune's switch has faded it in, and whether it is to go on from where it was.
var fltTuneShare: float = 1.0
var bolResume: bool = false
## The ambience was switched off, and is not fully back yet.
var bolSwitched: bool = false
## Not stopped: there is to be something to hear.
var bolOn: bool = false
## The tune is having a break: seconds of it left, and whether it is one of those at a screen.
var bolResting: bool = false
var bolScreenBreak: bool = false
var fltRestLeft: float = 0.0
## Seconds at the screen until the next break, or below 0 to pick anew.
var fltBreakIn: float = -1.0
## How long the next song takes to fade in.
var fltStartFade: float = 0.0
var fxLow: AudioEffectLowPassFilter
var fxReverb: AudioEffectReverb
var objDice: RandomNumberGenerator = RandomNumberGenerator.new()


## Here already, so that ambiences can be asked for before this is in the scene.
func _init() -> void:
	nodAmbience = NtAmbiencePlayer.new()
	nodAmbience.name = "Ambience"
	add_child(nodAmbience)


func _ready() -> void:
	if arrStyles.is_empty():
		arrStyles = all_styles()
	pckNothing.resize(INT_BLOCK)
	_make_buses()
	var arrBuses: Array[String] = [STR_BUS, STR_BUS, STR_WIDE_BUS if bolRoom else STR_BUS, STR_ROOM_BUS if bolRoom else STR_BUS,
		STR_ROOM_BUS if bolRoom else STR_BUS]
	for intPart: int in NtSong.INT_PARTS:
		var sndPart: AudioStreamGenerator = AudioStreamGenerator.new()
		sndPart.mix_rate_mode = AudioStreamGenerator.MIX_RATE_CUSTOM
		sndPart.mix_rate = float(intRate)
		sndPart.buffer_length = fltBuffer
		var nodPlayer: AudioStreamPlayer = AudioStreamPlayer.new()
		nodPlayer.name = NtSong.STR_PARTS[intPart]
		nodPlayer.stream = sndPart
		nodPlayer.bus = arrBuses[intPart]
		nodPlayer.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		nodPlayer.volume_db = _part_db(intPart)
		add_child(nodPlayer)
		arrPlayers.append(nodPlayer)
		arrTails.append(PackedVector2Array())
	if bolPlayPaused and process_mode == Node.PROCESS_MODE_INHERIT:
		process_mode = Node.PROCESS_MODE_ALWAYS
	if bolAutoplay:
		play()


func _exit_tree() -> void:
	bolQuit = true
	if objThread != null:
		objThread.wait_to_finish()
		objThread = null


## The styles in styles/, by name.
static func all_styles() -> Array[NtStyle]:
	return _styles_in(STR_STYLES)


## The styles in styles/factions/, which are not picked unless you ask for them.
static func faction_styles() -> Array[NtStyle]:
	return _styles_in(STR_FACTIONS)


## The styles in styles/train/, for a train journey through the snow. Not picked unless you ask for them either.
static func train_styles() -> Array[NtStyle]:
	return _styles_in(STR_TRAIN)


## The song number that belongs to a name, always the same one: a tune for each station, shop or person without keeping a list. Play
## it with play(resStyle, NoiseTunes.number_of("Snowbrook Halt")). It is one that also fits the demo's song number box.
static func number_of(strText: String) -> int:
	return 1 + hash(strText) % INT_NUMBERS


## The ambiences in ambiences/, by name.
static func all_ambiences() -> Array[NtAmbience]:
	var arrOut: Array[NtAmbience] = []
	for strFile: String in ResourceLoader.list_directory(STR_AMBIENCES):
		if strFile.ends_with(".tres"):
			arrOut.append(load(STR_AMBIENCES + strFile) as NtAmbience)
	return arrOut


static func _styles_in(strFolder: String) -> Array[NtStyle]:
	var arrOut: Array[NtStyle] = []
	for strFile: String in ResourceLoader.list_directory(strFolder):
		if strFile.ends_with(".tres"):
			arrOut.append(load(strFolder + strFile) as NtStyle)
	return arrOut


## The songs that were saved in songs/, by name.
static func all_songs() -> Array[NtSong]:
	var arrOut: Array[NtSong] = []
	for strFile: String in ResourceLoader.list_directory(STR_SONGS):
		if strFile.ends_with(".tres"):
			arrOut.append(load(STR_SONGS + strFile) as NtSong)
	return arrOut


## Starts a song, fading out what is playing. The same style and seed always give the same song. With no
## style it picks one (the area's, in an area), and with no seed (0) too.
func play(resStyle: NtStyle = null, intSeed: int = 0, fltFadeOut: float = 1.5) -> void:
	_end_pause()
	intWaitingSeed = intSeed if intSeed != 0 else objDice.randi_range(1, INT_NUMBERS)
	resWaitingStyle = resStyle if resStyle != null else _any_style(intWaitingSeed)
	objWaitingSong = null
	_wait_for_it(fltFadeOut)


## Plays a saved song just as it was saved, in its own key and tempo, fading out what is playing: a tune for one person or place. It goes round, whatever area
## the player is in, until the next play() or stop(). Without bolRepeat, made-up songs follow it as usual.
## It can start from another entry of its order.
func play_song(objSaved: NtSong, bolRepeat: bool = true, fltFadeOut: float = 1.5, intFrom: int = 0) -> void:
	if objSaved == null or objSaved.arrOrder.is_empty() or objSaved.resStyle == null:
		push_warning("NoiseTunes: there is no song to play")
		return
	_end_pause()
	# A copy, so that the sound made for it is let go of with it, and the game's own stays as it was.
	objWaitingSong = objSaved.to_play(bolRepeat)
	intWaitingEntry = clampi(intFrom, 0, objSaved.arrOrder.size() - 1)
	intWaitingSeed = objSaved.intSeed
	resWaitingStyle = objSaved.resStyle
	_wait_for_it(fltFadeOut)


## Has the saved song that is playing go on as this changed version of it, where it is. What did not change is not made again. The rest is heard as
## soon as it is made, in the middle of a bar too; another tempo waits for the end of the four bars.
func update_song(objChanged: NtSong) -> void:
	if objChanged.arrOrder.is_empty():
		return
	if bolWaiting and objWaitingSong != null:
		objWaitingSong = objChanged.to_play(objWaitingSong.bolRepeat)
		intWaitingEntry = mini(intWaitingEntry, objWaitingSong.arrOrder.size() - 1)
		return
	if not _is_song_on() or not objSong.bolWritten:
		return
	var objNew: NtSong = objChanged.to_play(objSong.bolRepeat)
	objNew.reuse(objRewrite)
	objNew.reuse(objSong)
	if intJump >= 0:
		intJump = maxi(_find_entry(_coming_song(), intJump, objNew), 0)
	objNextSong = null
	objRewrite = objNew
	if not bolPlaying:
		if intJump < 0:
			intJump = maxi(_find_entry(objSong, intEntry, objNew), 0)
		_take_cue()
	else:
		_check_rewrite()


## Where an entry of a song is in another version of it. If it is gone, the one before.
func _find_entry(objOf: NtSong, intOf: int, objIn: NtSong) -> int:
	if objIn == objOf or intOf >= objOf.pckBlocks.size() or objIn.pckBlocks.is_empty():
		return mini(intOf, objIn.arrOrder.size() - 1)
	var intFound: int = objIn.pckBlocks.find(objOf.pckBlocks[intOf])
	return intFound if intFound >= 0 else mini(intOf, objIn.arrOrder.size()) - 1


## Has what is waiting begin once this has faded out.
func _wait_for_it(fltFadeOut: float) -> void:
	bolWaiting = true
	bolOn = true
	fltStartFade = fltBreakFadeIn if bolResting else 0.0
	bolResting = false
	_fade_to(0.0, fltFadeOut)


## The player is in this style's area now. The song that is playing goes on to its end, or for intAreaBars, and the next is
## for the area they are in by then. null is an area with no music of its own: any of arrStyles.
func enter_area(resStyle: NtStyle) -> void:
	if resStyle == resArea:
		return
	resArea = resStyle
	intBarsSince = 0
	if objNextSong != null and resArea != null and objNextSong.resStyle != resArea and not objNextSong.bolRepeat:
		objNextSong = null
	if objSong != null and _is_early():
		_write_next()


## Goes on from another place in the song (an entry of objSong.arrOrder) at the end of the four bars that are playing, or of a later
## four if its sound is not made by then. With bolNow it goes there at once, and is silent until the sound is made.
func jump_to(intTo: int, bolNow: bool = false) -> void:
	if not _is_song_on() or intTo < 0 or intTo >= _coming_song().arrOrder.size():
		return
	intJump = intTo
	if bolPlaying and bolNow:
		_silence()
		_start_again()
	if not bolPlaying:
		_take_cue()


## Goes this many entries on or back (below 0) at once. Before the start is the start, and past the end is the next song, or the start of one that goes
## round.
func skip(intBy: int) -> void:
	if not _is_song_on():
		return
	if intEntry + intBy < _coming_song().arrOrder.size():
		jump_to(maxi(intEntry + intBy, 0), true)
		return
	if objSong.bolRepeat:
		jump_to(0, true)
		return
	if objNextSong == null:
		_write_next()
	_silence()
	_change_song()
	intAt = 0
	_start_again()


## Has the song that is playing follow a change of intKey, fltBpm or its style (such as a new WAV), from the next four bars on. It
## is the same song and stays where it was. A saved song stays as it is.
func rewrite() -> void:
	objNextSong = null
	if not _is_song_on() or objSong.bolWritten:
		return
	objRewrite = _compose(objSong.resStyle, intSongSeed)
	if intJump >= objRewrite.arrOrder.size():
		intJump = -1
	if not bolPlaying:
		intJump = mini(intEntry, objRewrite.arrOrder.size() - 1) if intJump < 0 else intJump
		_take_cue()
	else:
		_check_rewrite()
	_plan_next()


## Writes a copy of a style to a new file beside it, with its WAVs, and with intKey and fltBpm if they are set. Its song numbers keep
## their tunes. Null if the name is empty or taken, or the folder cannot be written to, as in an exported game.
func save_style(resFrom: NtStyle, strNewName: String) -> NtStyle:
	var strFile: String = _file_name(strNewName)
	if strFile == ".tres":
		return null
	var strPath: String = STR_STYLES + strFile
	for strFolder: String in [STR_STYLES, STR_FACTIONS, STR_TRAIN]:
		if ResourceLoader.exists(strFolder + strFile):
			return null
		if resFrom.resource_path.get_base_dir() + "/" == strFolder:
			strPath = strFolder + strFile
	var resNew: NtStyle = resFrom.duplicate() as NtStyle
	resNew.dicWavs = resFrom.dicWavs.duplicate()
	resNew.strName = strNewName.strip_edges()
	resNew.strTunesOf = resFrom.tunes_name()
	if intKey >= 0:
		resNew.intKey = intKey
	if fltBpm > 0.0:
		resNew.vc2Bpm = Vector2.ONE * clampf(fltBpm, NtComposer.VC2_BPM.x, NtComposer.VC2_BPM.y)
	if ResourceSaver.save(resNew, strPath) != OK:
		return null
	return load(strPath) as NtStyle


## Writes a song to a new file in songs/ under this name: the notes, order, key, tempo and instruments, with the sound of any WAVs. The swing, reverb and
## ambience stay those of its style's file. Null if the name is empty, or taken without bolReplace, or the folder cannot be written to, as in an
## exported game.
func save_song(objFrom: NtSong, strNewName: String, bolReplace: bool = false) -> NtSong:
	var strFile: String = _file_name(strNewName)
	if strFile == ".tres" or (ResourceLoader.exists(STR_SONGS + strFile) and not bolReplace):
		return null
	var objNew: NtSong = objFrom.copy()
	objNew.strTitle = strNewName.strip_edges()
	DirAccess.make_dir_recursive_absolute(STR_SONGS)
	if ResourceSaver.save(objNew, STR_SONGS + strFile) != OK:
		return null
	return ResourceLoader.load(STR_SONGS + strFile, "", ResourceLoader.CACHE_MODE_REPLACE) as NtSong


## Where save_song() puts a song of this name.
static func song_path(strOf: String) -> String:
	return STR_SONGS + _file_name(strOf)


static func _file_name(strOf: String) -> String:
	return strOf.strip_edges().to_snake_case().validate_filename().replace(".", "_") + ".tres"


## The tune fades out and leaves the ambience alone for this many seconds, then a new one fades in, or the same one if it is a saved
## song that goes round. 0 waits for play().
func rest(fltSeconds: float = 0.0) -> void:
	bolOn = true
	bolResting = true
	bolScreenBreak = false
	bolStarting = false
	# A song that was asked for and has not started yet is kept for afterwards.
	var bolPick: bool = not bolWaiting
	bolWaiting = fltSeconds > 0.0
	fltRestLeft = fltSeconds if bolWaiting else INF
	if bolWaiting and bolPick:
		# Written now, so that it is ready by the end.
		intWaitingSeed = hash([intSongSeed, "next"]) % 999999 + 1
		resWaitingStyle = _any_style(intWaitingSeed)
		objWaitingSong = objSong if objSong != null and objSong.bolRepeat else null
		intWaitingEntry = 0
	_fade_to(0.0, fltBreakFadeOut)


## Plays this ambience whatever area the player is in, such as down in the sewers. null gives it back to the area.
func play_ambience(resNew: NtAmbience) -> void:
	resOwnAmbience = resNew


## Has a style's ambience made ahead of time, so that it is there as soon as the player crosses over.
func prepare_ambience(resStyle: NtStyle) -> void:
	if bolAmbience and resStyle != null:
		nodAmbience.prepare(resStyle.resAmbience)


## The ambience for where the player is now, or null.
func ambience() -> NtAmbience:
	if resOwnAmbience != null:
		return resOwnAmbience
	var resHere: NtStyle = resArea
	if resHere == null and objSong != null:
		resHere = objSong.resStyle
	return resHere.resAmbience if resHere != null and resHere.resAmbience != null else resAmbience


## Fades out, the ambience too, and stays silent until the next play().
func stop(fltFadeOut: float = 1.5) -> void:
	if bolPaused:
		nodAmbience.silence()
	_end_pause()
	bolOn = false
	bolResting = false
	bolWaiting = false
	bolStarting = false
	_fade_to(0.0, fltFadeOut)


## The row being heard now, 0 to 63, for lights or a tracker's screen.
func row() -> int:
	if objSong == null:
		return 0
	return clampi(int(float(intAt) / float(objSong.row_frame(NtPattern.INT_ROWS, float(intRate))) * float(NtPattern.INT_ROWS)), 0, NtPattern.INT_ROWS - 1)


## The entry (x) and row (y) that come out of the speakers now. row() is where the sound is handed over, up to fltBuffer ahead of it.
func heard() -> Vector2i:
	if objSong == null or arrBacks.is_empty():
		return Vector2i(intEntry, row())
	var intLength: int = objSong.row_frame(NtPattern.INT_ROWS, float(intRate))
	var intFrame: int = intAt - (intHolds - arrBacks[0].get_frames_available())
	var intOf: int = intEntry
	if intFrame < 0:
		intOf = mini(intEntryBefore, objSong.arrOrder.size() - 1)
		intFrame = maxi(intFrame + intLength, 0)
	return Vector2i(intOf, mini(floori(float(intFrame) / float(intLength) * float(NtPattern.INT_ROWS)), NtPattern.INT_ROWS - 1))


## Whether the song is to be cut short, as it belongs to an area the player has left.
func _is_early() -> bool:
	return intAreaBars > 0 and not objSong.bolRepeat and resArea != null and objSong.resStyle != resArea


## Whether there is a song that is playing or about to, and not on its way out.
func _is_song_on() -> bool:
	return objSong != null and bolOn and not bolWaiting and not bolResting


## A song in the mood, key and tempo of now.
func _compose(resStyle: NtStyle, intSeed: int) -> NtSong:
	return NtComposer.compose(resStyle, intSeed, fltGloom, fltCalm, intKey, fltBpm)


func _any_style(intSeed: int) -> NtStyle:
	if resArea != null:
		return resArea
	if arrStyles.is_empty():
		arrStyles = all_styles()
	return arrStyles[hash([intSeed, "style"]) % arrStyles.size()]


func _fade_to(fltTo: float, fltSeconds: float) -> void:
	fltFadeTo = fltTo
	fltFadeSeconds = maxf(fltSeconds, 0.01)


func _process(fltDelta: float) -> void:
	if bolHeld != bolPaused:
		_hold(bolPaused)
	if bolHeld:
		# Whatever comes next is still made.
		_work()
		return
	_take_breaks(fltDelta)
	fltFade = move_toward(fltFade, fltFadeTo, fltDelta / fltFadeSeconds) if bolPlaying else fltFadeTo
	if fltFadeTo <= 0.0 and fltFade <= 0.0:
		_silence()
		if bolWaiting:
			_begin()
	_switch_tune(fltDelta)
	fltGloomNow = move_toward(fltGloomNow, fltGloom, fltDelta * FLT_MOOD_SPEED) if bolPlaying else fltGloom
	fltCalmNow = move_toward(fltCalmNow, fltCalm, fltDelta * FLT_MOOD_SPEED) if bolPlaying else fltCalm
	_work()
	if bolStarting and not bolResting and bolTune and _is_ready(objSong, intEntry):
		_start_players()
	if bolPlaying:
		_feed()
	_mix_parts(fltDelta)
	_run_ambience()


func _switch_tune(fltDelta: float) -> void:
	if bolPlaying:
		fltTuneShare = move_toward(fltTuneShare, 1.0 if bolTune else 0.0, fltDelta / maxf(fltSwitchFade, 0.01))
	elif not bolTune:
		fltTuneShare = 0.0
	if bolTune or not bolPlaying or fltTuneShare > 0.0:
		return
	_silence()
	if _is_cued():
		_take_cue()
	if fltFadeTo > 0.0:
		_start_again()


## All in the same instant, so that the parts stay in step.
func _hold(bolTo: bool) -> void:
	bolHeld = bolTo
	nodAmbience.hold(bolTo)
	AudioServer.lock()
	for nodPlayer: AudioStreamPlayer in arrPlayers:
		nodPlayer.stream_paused = bolTo
	AudioServer.unlock()


## Ends a pause for something else: what was held is not heard again.
func _end_pause() -> void:
	if bolPaused:
		bolPaused = false
		_silence()


## Has the song go on from where it now is, as soon as that is made.
func _start_again() -> void:
	bolStarting = true
	bolResume = true


func _is_at_screen() -> bool:
	return bolAtScreen or (bolPlayPaused and get_tree().paused)


func _take_breaks(fltDelta: float) -> void:
	if bolResting:
		if not bolPlaying:
			fltRestLeft -= fltDelta
		if fltRestLeft <= 0.0 or (bolScreenBreak and not _is_at_screen()):
			_end_rest()
	elif not bolBreaks or not _is_at_screen():
		fltBreakIn = -1.0
	elif bolPlaying and not bolWaiting and fltFadeTo > 0.0:
		if fltBreakIn < 0.0:
			fltBreakIn = objDice.randf_range(vc2BreakAfter.x, vc2BreakAfter.y)
		fltBreakIn = maxf(fltBreakIn - fltDelta, 0.0)
		if fltBreakIn <= 0.0 and (bolSilentBreaks or nodAmbience.is_heard()):
			fltBreakIn = -1.0
			rest(maxf(objDice.randf_range(vc2BreakLength.x, vc2BreakLength.y), 0.1))
			bolScreenBreak = true


func _end_rest() -> void:
	bolResting = false
	fltStartFade = fltBreakFadeIn
	if bolPlaying:
		# Not gone yet: the same tune comes back.
		bolWaiting = false
		_fade_to(1.0, fltBreakFadeIn)


func _run_ambience() -> void:
	nodAmbience.resWanted = ambience() if bolAmbience and bolOn else null
	# During a break it keeps its key until the next song is about to start.
	if objSong != null and (not bolResting or fltRestLeft <= fltAmbienceFade or not nodAmbience.is_heard()):
		nodAmbience.intKey = objSong.intRoot
	nodAmbience.fltDb = fltVolumeDb + fltAmbienceDb + (fltAmbienceLiftDb if bolResting or not bolTune else 0.0)
	bolSwitched = not bolAmbience or (bolSwitched and not nodAmbience.is_full())
	nodAmbience.fltFadeSeconds = fltSwitchFade if bolSwitched else fltAmbienceFade
	nodAmbience.fltMuffled = fltMuffled
	nodAmbience.intKeep = intAmbienceKeep
	nodAmbience.fltFrameMs = fltFrameMs
	# The tune comes first.
	nodAmbience.bolHold = objJob != null


func _begin() -> void:
	bolWaiting = false
	bolStarting = true
	bolResume = false
	intSongSeed = intWaitingSeed
	objSong = objWaitingSong if objWaitingSong != null else _compose(resWaitingStyle, intSongSeed)
	intEntry = intWaitingEntry if objWaitingSong != null else 0
	objWaitingSong = null
	objNextSong = null
	_drop_cue()
	intEntryBefore = intEntry
	intAt = 0
	_fade_to(1.0, 0.05)


func _silence() -> void:
	if not bolPlaying:
		return
	bolPlaying = false
	arrBacks.clear()
	for nodPlayer: AudioStreamPlayer in arrPlayers:
		nodPlayer.stop()
	for intPart: int in NtSong.INT_PARTS:
		arrTails[intPart] = PackedVector2Array()


func _start_players() -> void:
	bolStarting = false
	bolPlaying = true
	if fltStartFade > 0.0:
		fltFade = 0.0
		_fade_to(1.0, fltStartFade)
		fltStartFade = 0.0
		_mix_parts(0.0)
	# All in the same instant, or the parts would be out of step for the whole song.
	AudioServer.lock()
	for nodPlayer: AudioStreamPlayer in arrPlayers:
		nodPlayer.play()
		arrBacks.append(nodPlayer.get_stream_playback() as AudioStreamGeneratorPlayback)
	intHolds = arrBacks[0].get_frames_available()
	_feed()
	AudioServer.unlock()
	if not bolResume:
		_announce()
	bolResume = false


func _announce() -> void:
	bolTidy = true
	song_started.emit(objSong)


# ---------------------------------------------------------------- making the sound

func _is_ready(objOf: NtSong, intOfEntry: int) -> bool:
	for objPattern: NtPattern in objOf.arrOrder[intOfEntry]:
		if objPattern != null and not objPattern.bolReady:
			return false
	return true


## The next pattern that will be needed and is not made yet, in the order they will be heard.
func _next_job() -> NtRenderJob:
	if objSong == null:
		return null
	if _is_cued():
		var objHere: NtRenderJob = _job_in(objRewrite, _find_entry(objSong, intEntry, objRewrite), 1) if _can_swap() else null
		return objHere if objHere != null else _job_in(_coming_song(), _coming_entry(), INT_MAKE_AHEAD)
	if objNextSong != null and _is_early() and not _is_ready(objNextSong, 0):
		return _job_in(objNextSong, 0, 1)
	var objFound: NtRenderJob = _job_in(objSong, intEntry, INT_MAKE_AHEAD)
	if objFound == null and objNextSong != null:
		objFound = _job_in(objNextSong, 0, 2 if _is_early() else INT_MAKE_AHEAD - (objSong.arrOrder.size() - intEntry))
	return objFound


## The first pattern still to be made in some entries of a song.
func _job_in(objOf: NtSong, intFrom: int, intCount: int) -> NtRenderJob:
	for intOf: int in range(intFrom, mini(intFrom + intCount, objOf.arrOrder.size())):
		for objPattern: NtPattern in objOf.arrOrder[intOf]:
			if objPattern != null and not objPattern.bolReady:
				return NtRenderJob.new(objOf, objPattern, float(intRate), dicSamples)
	return null


func _work() -> void:
	if objThread != null:
		if objThread.is_alive():
			return
		objThread.wait_to_finish()
		objThread = null
		_job_done()
	if objJob == null:
		# Nothing to make for a tune that is off.
		if not bolTune and not bolPlaying:
			return
		if bolTidy:
			_drop_samples()
		objJob = _next_job()
		if objJob == null:
			return
	if OS.has_feature("threads"):
		objThread = Thread.new()
		objThread.start(_run_job.bind(objJob), Thread.PRIORITY_LOW)
		return
	# While the first bars are awaited there is no music to break up, so take longer.
	var intUntil: int = Time.get_ticks_usec() + int(fltFrameMs * (3000.0 if bolStarting and not bolResting and bolTune else 1000.0))
	while Time.get_ticks_usec() < intUntil:
		if objJob.step():
			_job_done()
			return


## Lets go of the instruments that neither this song nor the next one plays. Only between jobs, which use them too.
func _drop_samples() -> void:
	bolTidy = false
	var dicUsed: Dictionary[Resource, bool] = {}
	for objOf: NtSong in [objSong, objNextSong, objRewrite]:
		if objOf == null:
			continue
		for arrEntry: Array in objOf.arrOrder:
			for objPattern: NtPattern in arrEntry:
				if objPattern != null:
					for objChannel: NtChannel in objPattern.arrChannels:
						dicUsed[objChannel.resPatch] = true
	for resPatch: Resource in dicSamples.keys():
		if not dicUsed.has(resPatch):
			dicSamples.erase(resPatch)


func _run_job(objRun: NtRenderJob) -> void:
	while not bolQuit and not objRun.step():
		pass


func _job_done() -> void:
	objJob.objPattern.bolReady = true
	objJob = null


# ---------------------------------------------------------------- playing it

func _feed() -> void:
	var intRoom: int = arrBacks[0].get_frames_available()
	for objBack: AudioStreamGeneratorPlayback in arrBacks:
		intRoom = mini(intRoom, objBack.get_frames_available())
	if _can_swap() and _is_ready(objRewrite, _find_entry(objSong, intEntry, objRewrite)):
		intRoom -= _swap(intRoom)
	while intRoom > 0:
		var intLength: int = objSong.row_frame(NtPattern.INT_ROWS, float(intRate))
		if intAt >= intLength:
			_next_entry()
			continue
		var intCount: int = mini(mini(intRoom, INT_BLOCK), intLength - intAt)
		for intPart: int in NtSong.INT_PARTS:
			arrBacks[intPart].push_buffer(_block(intPart, intCount))
		intAt += intCount
		intRoom -= intCount


## Whether a changed song can take over in the middle of these four bars: they are still in it, at the same speed.
func _can_swap() -> bool:
	if objRewrite == null or not objRewrite.bolWritten or not bolPlaying or intJump >= 0 or intEntry >= objSong.pckBlocks.size():
		return false
	return objRewrite.pckBlocks.has(objSong.pckBlocks[intEntry]) and is_equal_approx(objRewrite.fltBpm, objSong.fltBpm)


## Goes over to the changed song on the spot, with a short fade between the two so that it does not click. Returns the frames that took.
func _swap(intRoom: int) -> int:
	var intCount: int = mini(mini(intRoom, INT_BLOCK), objSong.row_frame(NtPattern.INT_ROWS, float(intRate)) - intAt)
	if intCount < INT_SWAP:
		return 0
	var arrOld: Array[PackedVector2Array] = []
	for intPart: int in NtSong.INT_PARTS:
		arrOld.append(_block(intPart, intCount))
	var intHere: int = intAt
	intJump = _find_entry(objSong, intEntry, objRewrite)
	_take_cue()
	intAt = intHere
	for intPart: int in NtSong.INT_PARTS:
		var pckNew: PackedVector2Array = _block(intPart, intCount)
		var pckOld: PackedVector2Array = arrOld[intPart]
		if pckNew != pckOld:
			for intFrame: int in intCount:
				pckNew[intFrame] = pckOld[intFrame].lerp(pckNew[intFrame], float(intFrame) / float(intCount))
		arrBacks[intPart].push_buffer(pckNew)
	intAt += intCount
	return intCount


## The next frames of a part, with what still rings from before.
func _block(intPart: int, intCount: int) -> PackedVector2Array:
	var objPattern: NtPattern = objSong.arrOrder[intEntry][intPart]
	var pckOut: PackedVector2Array = pckNothing.slice(0, intCount) if objPattern == null else objPattern.pckSound.slice(intAt, intAt + intCount)
	var pckTail: PackedVector2Array = arrTails[intPart]
	for intFrame: int in mini(intCount, pckTail.size() - intAt):
		pckOut[intFrame] += pckTail[intAt + intFrame]
	return pckOut


func _next_entry() -> void:
	for intPart: int in NtSong.INT_PARTS:
		var objPattern: NtPattern = objSong.arrOrder[intEntry][intPart]
		arrTails[intPart] = PackedVector2Array() if objPattern == null else objPattern.pckTail
	intAt = 0
	intEntryBefore = intEntry
	intBarsSince += 4
	_plan_next()
	if _is_cued():
		if _is_ready(_coming_song(), _coming_entry()):
			_take_cue()
			return
		# At the very end, go round once more rather than on to another song.
		if intEntry + 1 >= objSong.arrOrder.size():
			return
	if bolLoopEntry:
		return
	if _is_early() and intBarsSince >= intAreaBars and _is_ready(objNextSong, 0):
		_change_song()
	elif intEntry + 1 < objSong.arrOrder.size():
		# Not made in time: these four bars go round once more.
		if _is_ready(objSong, intEntry + 1):
			intEntry += 1
			_forget()
			_check_rewrite()
	elif _is_ready(objNextSong, 0):
		_change_song()


## Writes the next song once this one is nearly over, or is to be cut short.
func _plan_next() -> void:
	if objNextSong == null and (_is_early() or intEntry >= objSong.arrOrder.size() - INT_AHEAD):
		_write_next()


func _write_next() -> void:
	if objSong.bolRepeat:
		objNextSong = objSong
		return
	var intSeed: int = hash([intSongSeed, "next"]) % 999999 + 1
	objNextSong = _compose(_any_style(intSeed), intSeed)


func _change_song() -> void:
	var bolRound: bool = objNextSong == objSong
	objSong = objNextSong
	objNextSong = null
	intSongSeed = objSong.intSeed
	intEntry = 0
	_drop_cue()
	if not bolRound:
		_announce()


func _is_cued() -> bool:
	return intJump >= 0 or objRewrite != null


## The song and the entry that a jump or a rewrite leads to.
func _coming_song() -> NtSong:
	return objSong if objRewrite == null else objRewrite


func _coming_entry() -> int:
	if intJump >= 0:
		return intJump
	var objTo: NtSong = _coming_song()
	var intHere: int = _find_entry(objSong, intEntry, objTo) if objTo.bolWritten else intEntry
	if bolLoopEntry:
		return clampi(intHere, 0, objTo.arrOrder.size() - 1)
	return (intHere + 1) % objTo.arrOrder.size() if objTo.bolRepeat else intHere + 1


func _drop_cue() -> void:
	intJump = -1
	objRewrite = null


## In a song's last four bars there is nothing left to go over to: the change is for the next song.
func _check_rewrite() -> void:
	if objRewrite != null and _coming_entry() >= objRewrite.arrOrder.size():
		_drop_cue()


func _take_cue() -> void:
	intEntry = _coming_entry()
	intAt = 0
	if objRewrite != null:
		if objNextSong == objSong:
			objNextSong = null
		objSong = objRewrite
		bolTidy = true
	_drop_cue()
	_plan_next()
	_forget()


## Lets go of the sound of patterns that will not be heard again, unless the game jumps back to them: then they are made again.
func _forget() -> void:
	var dicNeeded: Dictionary[NtPattern, bool] = {}
	for intOf: int in range(intEntry, objSong.arrOrder.size()):
		for objPattern: NtPattern in objSong.arrOrder[intOf]:
			if objPattern != null:
				dicNeeded[objPattern] = true
	# A song that goes round needs its start again.
	for intOf: int in (mini(INT_MAKE_AHEAD, objSong.arrOrder.size()) if objNextSong == objSong else 0):
		for objPattern: NtPattern in objSong.arrOrder[intOf]:
			if objPattern != null:
				dicNeeded[objPattern] = true
	for intOf: int in intEntry:
		for objPattern: NtPattern in objSong.arrOrder[intOf]:
			# One that is not ready may be in the making, on the thread.
			if objPattern != null and objPattern.bolReady and not dicNeeded.has(objPattern):
				objPattern.bolReady = false
				objPattern.pckSound = PackedVector2Array()
				objPattern.pckTail = PackedVector2Array()


# ---------------------------------------------------------------- the mix

func _part_db(intPart: int) -> float:
	var vc2In: Vector2 = VC2_PART_IN[intPart]
	var fltMoodDb: float = FLT_GLOOM_DB[intPart] * fltGloomNow + FLT_CALM_DB[intPart] * fltCalmNow
	if intPart == NtSong.Part.DRUMS and objSong != null:
		fltMoodDb += objSong.resStyle.fltGloomDrumsDb * fltGloomNow + objSong.resStyle.fltCalmDrumsDb * fltCalmNow
	var fltShare: float = smoothstep(vc2In.x, vc2In.y, fltIntensity)
	fltShare = maxf(fltShare, fltTension) if intPart == NtSong.Part.BASS else fltShare * (1.0 - fltTension)
	return maxf(linear_to_db(fltShare) + fltMoodDb, FLT_SILENT_DB)


func _mix_parts(fltDelta: float) -> void:
	for intPart: int in NtSong.INT_PARTS:
		arrPlayers[intPart].volume_db = move_toward(arrPlayers[intPart].volume_db, _part_db(intPart), fltDelta * 40.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(STR_BUS), fltVolumeDb + FLT_GLOOM_TRIM_DB * fltGloomNow + maxf(linear_to_db(fltFade * fltTuneShare), FLT_SILENT_DB))
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(STR_BUS), 0, fltMuffled > 0.001 or fltGloomNow > 0.001)
	fxLow.cutoff_hz = FLT_OPEN_HZ * pow(400.0 / FLT_OPEN_HZ, fltMuffled) * pow(FLT_GLOOM_HZ / FLT_OPEN_HZ, fltGloomNow * (1.0 - fltMuffled))
	if fxReverb != null and objSong != null:
		fxReverb.wet = objSong.resStyle.fltReverb * 0.6 + 0.18 * fltGloomNow + 0.1 * fltCalmNow


func _make_buses() -> void:
	var intBus: int = _make_bus(STR_BUS, "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master")
	if AudioServer.get_bus_effect_count(intBus) == 0:
		AudioServer.add_bus_effect(intBus, AudioEffectLowPassFilter.new())
		var fxLimiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		fxLimiter.ceiling_db = -1.0
		fxLimiter.pre_gain_db = FLT_LEVEL_DB
		AudioServer.add_bus_effect(intBus, fxLimiter)
	fxLow = AudioServer.get_bus_effect(intBus, 0) as AudioEffectLowPassFilter
	if not bolRoom:
		return
	intBus = _make_bus(STR_ROOM_BUS, STR_BUS)
	if AudioServer.get_bus_effect_count(intBus) == 0:
		var fxNewReverb: AudioEffectReverb = AudioEffectReverb.new()
		fxNewReverb.room_size = 0.75
		fxNewReverb.damping = 0.5
		fxNewReverb.hipass = 0.2
		fxNewReverb.dry = 1.0
		AudioServer.add_bus_effect(intBus, fxNewReverb)
	fxReverb = AudioServer.get_bus_effect(intBus, 0) as AudioEffectReverb
	intBus = _make_bus(STR_WIDE_BUS, STR_ROOM_BUS)
	if AudioServer.get_bus_effect_count(intBus) == 0:
		var fxChorus: AudioEffectChorus = AudioEffectChorus.new()
		fxChorus.wet = 0.4
		AudioServer.add_bus_effect(intBus, fxChorus)


static func _make_bus(strNewBus: String, strInto: String) -> int:
	if AudioServer.get_bus_index(strNewBus) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, strNewBus)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, strInto)
	return AudioServer.get_bus_index(strNewBus)
