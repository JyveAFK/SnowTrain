extends SceneTree
## Headless check of the music (RideMusic): every instrument gives the same ride tune, a station's name always gives the
## same tune, the changes between ride and station are over before the whistle is, the station's tune goes round, and the
## tune plays on when the scene changes. Takes about half a minute, as it plays in real time. Exits with code 1 on a failure.
## godot --headless --path . -s tools/music_check.gd

var _intFailed := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	GameSettings.setup()
	_say(AudioServer.get_bus_index("Music") >= 0, "there is a Music bus")
	var intBefore := GameSettings.intMusicInstrument
	var strNotes := ""
	_say(RideMusic.ARR_LEADS.size() == GameSettings.ARR_INSTRUMENT_NAMES.size(), "a sound for every instrument in the options")
	for intKind: int in GameSettings.ARR_INSTRUMENT_NAMES.size():
		GameSettings.intMusicInstrument = intKind
		var objRide := NtComposer.compose(RideMusic._ride_style(), 42)
		if strNotes == "":
			strNotes = _notes_of(objRide)
		_say(_notes_of(objRide) == strNotes and _lead_of(objRide) == RideMusic.ARR_LEADS[intKind], "the same tune on %s" % GameSettings.ARR_INSTRUMENT_NAMES[intKind])
	GameSettings.intMusicInstrument = -1

	var nodScene := Node.new()
	root.add_child(nodScene)
	var nodMusic := RideMusic.new()
	nodScene.add_child(nodMusic)
	nodMusic.play_seed(31337)
	await process_frame
	var nodTunes := RideMusic.get_tunes()
	await _heard(nodTunes, "the ride tune from nothing", 10.0)
	var objRideSong := nodTunes.objSong
	nodMusic.play_seed(31337)
	_say(not nodTunes.bolWaiting, "the same seed again changes nothing")

	# The options, while it plays: over to the marimba by itself.
	GameSettings.intMusicInstrument = 2
	await create_timer(1.5).timeout
	_say(nodTunes.arrStyles[0].arrLead[0] == RideMusic.ARR_LEADS[2] and (nodTunes.objRewrite != null or _lead_of(nodTunes.objSong) == RideMusic.ARR_LEADS[2]), "another instrument while it plays")
	GameSettings.intMusicInstrument = -1

	# Into a station and out again, under the whistle.
	var fltWhistle := RideMusic._wavWhistle.get_length()
	nodMusic.expect("Snowbrook")
	await _made()
	nodMusic.arrive("Snowbrook")
	_say(nodMusic.is_at_station() and nodMusic._plyWhistle.playing, "the whistle blows at a station")
	await _heard(nodTunes, "the station's tune, expected", RideMusic.FLT_FADE + 0.3)
	var strStation := _notes_of(nodTunes.objSong)
	_say(nodTunes.objSong.resStyle == RideMusic.RES_STATION and nodTunes.objSong.bolRepeat, "it is a Station tune, and goes round")
	await _made()
	nodMusic.set_off()
	await _heard(nodTunes, "the ride tune after it, ready", RideMusic.FLT_FADE + 0.3)
	_say(nodTunes.objSong.resStyle.strName == "Snow Ride" and not nodMusic.is_at_station(), "back on the move")
	_say(_notes_of(nodTunes.objSong) != _notes_of(objRideSong), "the next leg has a tune of its own")
	nodMusic.arrive("Snowbrook")
	await _heard(nodTunes, "the station's tune again, not expected", fltWhistle)
	_say(_notes_of(nodTunes.objSong) == strStation, "the same tune for the same name")
	_say(_notes_of(NtComposer.compose(RideMusic.RES_STATION, NoiseTunes.number_of("Pinefell Halt"))) != strStation, "another name, another tune")

	# A new scene with a Music node of its own: the same player goes on.
	nodScene.queue_free()
	await process_frame
	var nodNext := RideMusic.new()
	root.add_child(nodNext)
	_say(RideMusic.get_tunes() == nodTunes and nodTunes.bolPlaying, "it plays on into the next scene")
	nodNext.play_seed(31337)
	_say(not nodNext.is_at_station(), "from a station, the next scene starts the ride tune")
	GameSettings.intMusicInstrument = intBefore
	nodNext.queue_free()
	nodTunes.queue_free()
	await process_frame
	print("[music_check] %d failed" % _intFailed)
	quit(1 if _intFailed > 0 else 0)


func _say(bolOk: bool, strWhat: String) -> void:
	print("[music_check] %s %s" % ["ok  " if bolOk else "FAIL", strWhat])
	if not bolOk:
		_intFailed += 1


## Waits for the song asked for to be heard.
func _heard(nodTunes: NoiseTunes, strWhat: String, fltLongest: float) -> void:
	var intFrom := Time.get_ticks_msec()
	while (nodTunes.bolWaiting or nodTunes.bolStarting or not nodTunes.bolPlaying) and Time.get_ticks_msec() - intFrom < 15000:
		await process_frame
	var fltTook := float(Time.get_ticks_msec() - intFrom) / 1000.0
	_say(fltTook <= fltLongest, "%s, after %.2f s" % [strWhat, fltTook])


## Waits for the start of the next tune to be made ahead.
func _made() -> void:
	var intFrom := Time.get_ticks_msec()
	while not RideMusic._nodMaker._is_made() and Time.get_ticks_msec() - intFrom < 20000:
		await process_frame
	_say(RideMusic._nodMaker._is_made(), "the next tune is made ahead")


func _lead_of(objSong: NtSong) -> Resource:
	for arrEntry: Array in objSong.arrOrder:
		var objLead := arrEntry[NtSong.Part.LEAD] as NtPattern
		if objLead != null and objLead.strName.begins_with("LV"):
			return objLead.arrChannels[0].resPatch
	return null


func _notes_of(objSong: NtSong) -> String:
	var strOut := "%s %d " % [objSong.strKey, int(objSong.fltBpm)]
	for arrEntry: Array in objSong.arrOrder:
		for objPattern: NtPattern in arrEntry:
			if objPattern != null:
				strOut += str(objPattern.arrChannels.map(func(objChannel: NtChannel) -> String: return str(objChannel.pckNotes))).md5_text().left(6)
	return strOut
