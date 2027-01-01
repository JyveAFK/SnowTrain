class_name RideMusic
extends Node
## The music of the ride, made while the game runs by NoiseTunes (addons/noise_tunes), without any audio files: the
## Snow Ride style on the move and at the title, and at each station a tune of its own in the Station style.
##
## - play_seed() plays the seed's own ride tune, the one on the title screen. Every leg of the journey after that has one
##   too, from the seed and the station it sets off from (set_off()).
## - arrive() changes to the station's tune. Its name decides the tune, so it is the same at every visit, on any
##   seed; it goes round until set_off() or play_seed().
## - Both blow the guard's whistle over the change. blow_whistle() is the whistle by itself. It is heard whatever the
##   Music volume.
## - expect() says which station is next, so that its tune can be ready by then (TuneMaker). Without it the change takes a second
##   or so longer, and in a web build without threads several, more than the whistle covers.
## - `fltSpeed` (0 to 1) follows the train's speed: standing there is only the pad, the music box and a little bass, then
##   the shaker and the tune join in.
## - `fltOpenness` (0 to 1) is how high and open the view is; it helps the speed a little.
## - `fltHush` (0 to 1) muffles it: deep in a tunnel, and while the game is paused.
## - ring_bell() rings a small bell once (the main scene rings it as the train comes out of a tunnel), at most once every
##   `fltBellGap` seconds.
##
## Options > Instrument picks what plays the ride's tunes (GameSettings.intMusicInstrument; -1, "By seed", leaves it to each
## tune). The tunes stay the same, and the one that is playing changes over by itself. Stations keep their own.
##
## One tune from the title screen into the ride: the player (`_nodTunes`) is at the tree's root and stays there through every
## change of scene. This node only tells it what to play, so each scene has its own, and one more asking for the same seed
## changes nothing.
##
## Drop it in: a Node with this script in the scene (`Music`); call play_seed(seed) and feed the values above each frame.
## GameSettings makes the Music bus in setup(). Changes to NoiseTunes itself belong in JyveAFK/NoiseTunes.

const STR_BUS := "Music"
const RES_RIDE: NtStyle = preload("res://addons/noise_tunes/styles/train/snow_ride.tres")
const RES_STATION: NtStyle = preload("res://addons/noise_tunes/styles/train/station.tres")
## What plays the ride's tunes, in the order of GameSettings.ARR_INSTRUMENT_NAMES.
const ARR_LEADS: Array[NtPatch] = [
	preload("res://addons/noise_tunes/styles/instruments/lead_felt_piano.tres"),
	preload("res://addons/noise_tunes/styles/instruments/keys_lobby.tres"),
	preload("res://game/music/lead_marimba.tres"),
	preload("res://addons/noise_tunes/styles/instruments/lead_wood_flute.tres"),
	preload("res://addons/noise_tunes/styles/instruments/arp_music_box.tres"),
	preload("res://addons/noise_tunes/styles/instruments/lead_celeste.tres"),
]
const INT_RATE := 22050
const FLT_FADE := 0.7 # s the old tune takes to go when another begins.
const FLT_BUFFER := 2.0 # s of sound handed over ahead, so a scene that takes a while to load doesn't break it up.

## How loud the music is (before the Music volume), the whistle and the bell.
@export_range(-40.0, 6.0) var fltMusicDb: float = -6.0
@export_range(-40.0, 6.0) var fltWhistleDb: float = -15.0
@export_range(-40.0, 6.0) var fltBellDb: float = -18.0
## How much of the ride's music there is standing still (0..1; NoiseTunes.fltIntensity).
@export_range(0.0, 1.0) var fltStanding: float = 0.3
## Fewest seconds between two bells.
@export var fltBellGap: float = 45.0

## 0..1: how fast the train is going (of its top speed).
var fltSpeed := 0.0
## 0..1: how open the view is.
var fltOpenness := 0.0
## 0..1: how muffled (tunnels, pause).
var fltHush := 0.0

## The player, shared by every scene, and what it was last told to play.
static var _nodTunes: NoiseTunes
static var _nodMaker: TuneMaker
static var _intSeed := -1
static var _strStation := "" # Empty on the move.
static var _resRide: NtStyle # Snow Ride with the instrument picked.
static var _intInstrument := -1
static var _wavWhistle: AudioStreamWAV
static var _wavChime: AudioStreamWAV

var _plyWhistle := AudioStreamPlayer.new()
var _plyBell := AudioStreamPlayer.new()
var _fltBellWait := 0.0
var _fltLevelWait := 0.0 # Seconds until the ride's level counts: the station's tune fades out as it was.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # Plays on (hushed) behind the pause menu.
	make_sounds()
	_plyWhistle.stream = _wavWhistle
	add_child(_plyWhistle)
	_plyBell.stream = _wavChime
	_plyBell.bus = STR_BUS
	add_child(_plyBell)
	if is_instance_valid(_nodTunes):
		return
	_intSeed = -1
	_strStation = ""
	_nodTunes = NoiseTunes.new()
	_nodTunes.name = "Tunes"
	_nodTunes.fltBuffer = FLT_BUFFER
	_nodTunes.arrStyles = [_ride_style()]
	_nodTunes.fltIntensity = fltStanding
	_nodMaker = TuneMaker.new()
	_nodMaker.name = "Maker"
	_nodMaker.nodTunes = _nodTunes
	_nodTunes.add_child(_nodMaker)
	get_tree().root.add_child.call_deferred(_nodTunes) # (The root is busy while a scene starts.)


## Makes the whistle and the bell the first time; later calls do nothing.
static func make_sounds() -> void:
	if _wavWhistle == null:
		_wavWhistle = _make_whistle()
		_wavChime = _make_chime()


## The player, for the checks.
static func get_tunes() -> NoiseTunes:
	return _nodTunes


# ------------------------------------------------------------------ what plays

## Plays the seed's ride tune, unless a ride on that seed is what is playing.
func play_seed(intNewSeed: int) -> void:
	if _intSeed == intNewSeed and _strStation == "":
		return
	_intSeed = intNewSeed
	_play_ride("")


## This station is the next one, as far as anyone knows: has the start of its tune made. Call it as often as you like.
func expect(strStation: String) -> void:
	if _strStation == "":
		_nodMaker.want("at " + strStation, _write_station.bind(strStation))


## The train has stopped at this station: the whistle, and its tune.
func arrive(strStation: String) -> void:
	if _strStation == strStation:
		return
	_strStation = strStation
	blow_whistle()
	_fltLevelWait = 0.0
	_nodTunes.fltIntensity = 1.0
	var objSong := _nodMaker.take("at " + strStation)
	if objSong == null:
		objSong = _write_station(strStation)
	_play(objSong)
	_nodMaker.want(_leg_name(strStation), _write_ride.bind(strStation))
	print("[RideMusic] %s: %s, %d bpm" % [strStation, objSong.strKey, int(objSong.fltBpm)])


## Off again: the whistle, and the ride tune of the leg from this station. Does nothing on the move.
func set_off() -> void:
	if _strStation == "":
		return
	blow_whistle()
	_play_ride(_strStation)


## True from arrive() to set_off().
func is_at_station() -> bool:
	return _strStation != ""


## The guard's whistle: a short blow and a long one. Once at a time.
func blow_whistle() -> void:
	if _plyWhistle.playing:
		return
	_plyWhistle.volume_db = fltWhistleDb
	_plyWhistle.play()


## Rings the bell once, in the tune's key, unless it rang in the last fltBellGap seconds.
func ring_bell() -> void:
	if _fltBellWait > 0.0 or _nodTunes.objSong == null:
		return
	_fltBellWait = fltBellGap
	_plyBell.pitch_scale = pow(2.0, float(posmod(_nodTunes.objSong.intRoot, 12)) / 12.0)
	_plyBell.volume_db = fltBellDb
	_plyBell.play()


func _play_ride(strFrom: String) -> void:
	_strStation = ""
	_fltLevelWait = FLT_FADE
	var objSong := _nodMaker.take(_leg_name(strFrom))
	if objSong == null:
		objSong = _write_ride(strFrom)
	_play(objSong)
	print("[RideMusic] riding%s: %s, %d bpm" % ["" if strFrom == "" else " from " + strFrom, objSong.strKey, int(objSong.fltBpm)])


## Has a song begin once the one before has faded out. (Handed over as it is, with the sound that was made for it.)
func _play(objSong: NtSong) -> void:
	_nodTunes.play(objSong.resStyle, objSong.intSeed, FLT_FADE)
	_nodTunes.objWaitingSong = objSong
	_nodTunes.intWaitingEntry = 0


func _leg_name(strFrom: String) -> String:
	return "%d from %s" % [_intSeed, strFrom]


## The ride tune of the leg from a station ("": the seed's own).
func _write_ride(strFrom: String) -> NtSong:
	return NtComposer.compose(_ride_style(), NoiseTunes.number_of("%d %s" % [_intSeed, strFrom]))


## A station's tune, to go round and round.
static func _write_station(strStation: String) -> NtSong:
	return NtComposer.compose(RES_STATION, NoiseTunes.number_of(strStation)).to_play(true)


## Snow Ride with the instrument from the options. Whatever plays them, a tune's number gives the same notes.
static func _ride_style() -> NtStyle:
	if _resRide == null:
		_resRide = RES_RIDE.duplicate() as NtStyle
	_intInstrument = GameSettings.intMusicInstrument
	_resRide.arrLead = RES_RIDE.arrLead if _intInstrument < 0 else ([ARR_LEADS[_intInstrument]] as Array[NtPatch])
	return _resRide


func _process(fltDelta: float) -> void:
	_fltBellWait -= fltDelta
	_fltLevelWait -= fltDelta
	if _intInstrument != GameSettings.intMusicInstrument:
		_ride_style()
		_nodTunes.rewrite()
		if _strStation != "": # The next leg's was made with the old one.
			_nodMaker.drop()
			_nodMaker.want(_leg_name(_strStation), _write_ride.bind(_strStation))
	_nodTunes.fltVolumeDb = fltMusicDb
	_nodTunes.fltMuffled = lerpf(_nodTunes.fltMuffled, clampf(fltHush, 0.0, 1.0), 1.0 - exp(-fltDelta * 2.5))
	if _strStation == "" and _fltLevelWait <= 0.0:
		var fltWant := clampf(fltStanding + 0.6 * fltSpeed + 0.15 * fltOpenness, 0.0, 1.0)
		_nodTunes.fltIntensity = lerpf(_nodTunes.fltIntensity, fltWant, 1.0 - exp(-fltDelta * 0.8))


# ------------------------------------------------------------------ sounds (synthesised once)

static func _make_whistle() -> AudioStreamWAV:
	# A pea whistle: two tones close together, and the pea that makes them tremble, with a little breath.
	var intN := int(INT_RATE * 1.75)
	var arrSamples := PackedFloat32Array()
	arrSamples.resize(intN)
	var rngBreath := RandomNumberGenerator.new()
	rngBreath.seed = 5
	var fltLow := 0.0
	var fltHigh := 0.0
	for intI: int in intN:
		var fltT := float(intI) / INT_RATE
		var fltBlow := smoothstep(0.0, 0.03, fltT) * (1.0 - smoothstep(0.28, 0.34, fltT))
		fltBlow += smoothstep(0.5, 0.54, fltT) * (1.0 - smoothstep(1.55, 1.73, fltT))
		var fltPea := sin(TAU * 32.0 * fltT)
		fltLow += (2350.0 + 60.0 * fltPea) / INT_RATE
		fltHigh += (2790.0 + 70.0 * fltPea) / INT_RATE
		var fltV := sin(TAU * fltLow) * 0.5 + sin(TAU * fltHigh) * 0.4 + rngBreath.randf_range(-0.08, 0.08)
		arrSamples[intI] = fltV * (0.72 + 0.28 * fltPea) * fltBlow * 0.6
	return _to_wav(arrSamples)


static func _make_chime() -> AudioStreamWAV:
	# A small bell (C6): inharmonic partials, long shimmering decay.
	var fltF := 1046.5
	var intN := int(INT_RATE * 5.0)
	var arrSamples := PackedFloat32Array()
	arrSamples.resize(intN)
	var arrParts: Array[Array] = [[1.0, 1.0, 0.7], [2.76, 0.4, 1.6], [5.4, 0.18, 2.8], [8.93, 0.08, 4.0], [0.5, 0.15, 0.9]]
	for intI: int in intN:
		var fltT := float(intI) / INT_RATE
		var fltV := 0.0
		for arrPart: Array in arrParts:
			fltV += sin(TAU * fltF * float(arrPart[0]) * fltT) * float(arrPart[1]) * exp(-fltT * float(arrPart[2]))
		arrSamples[intI] = fltV * minf(fltT / 0.003, 1.0) * 0.32
	return _to_wav(arrSamples)


static func _to_wav(arrSamples: PackedFloat32Array) -> AudioStreamWAV:
	var arrData := PackedByteArray()
	arrData.resize(arrSamples.size() * 2)
	for intI: int in arrSamples.size():
		arrData.encode_s16(intI * 2, int(clampf(arrSamples[intI], -1.0, 1.0) * 32767.0))
	var wavNew := AudioStreamWAV.new()
	wavNew.format = AudioStreamWAV.FORMAT_16_BITS
	wavNew.mix_rate = INT_RATE
	wavNew.stereo = false
	wavNew.data = arrData
	return wavNew
