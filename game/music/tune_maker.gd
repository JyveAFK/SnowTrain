class_name TuneMaker
extends Node
## Makes the start of the tune that comes next (its first four bars) while the one before is still playing, so that a change
## is over in a moment. Without it NoiseTunes only begins once it is asked, which takes a few seconds in a web build without
## threads. Works on a thread of its own, or where there are none a little each frame. There
## the player waits meanwhile, as long as it has what it plays in the next eight bars, so no frame does the work of both.
##
## RideMusic puts one under the NoiseTunes it plays with: want() says which tune, take() gives it if it is finished.

const INT_IN_HAND := 2 # Times four bars that the player keeps ready before it has to wait.

var nodTunes: NoiseTunes

var _strWanted := ""
var _objSong: NtSong
var _objJob: NtRenderJob
var _thrJob: Thread
var _bolStop := false
var _fltFrameMs := 0.0 # The player's own share of a frame, while it waits (0: it doesn't).
var _dicSamples: Dictionary[Resource, Dictionary] = {}


## The tune to make next, by a name of the caller's choosing. cbWrite gives the song. Asking for the same one again does nothing.
func want(strTune: String, cbWrite: Callable) -> void:
	if strTune == _strWanted:
		return
	drop()
	_strWanted = strTune
	_objSong = cbWrite.call()


## The song under that name with its start made, or null if it isn't there yet. It is given only once.
func take(strTune: String) -> NtSong:
	var objOut: NtSong = _objSong if strTune == _strWanted and _is_made() else null
	drop()
	return objOut


## Forgets what it was making.
func drop() -> void:
	_let_player_work()
	if _thrJob != null:
		_bolStop = true
		_thrJob.wait_to_finish()
		_thrJob = null
		_bolStop = false
	_objJob = null
	_objSong = null
	_strWanted = ""
	_dicSamples = {}


func _exit_tree() -> void:
	drop()


func _process(_fltDelta: float) -> void:
	if _thrJob != null:
		if _thrJob.is_alive():
			return
		_thrJob.wait_to_finish()
		_thrJob = null
		_finish_job()
	if _objSong == null or nodTunes.bolWaiting or not _has_in_hand():
		_let_player_work()
		return
	if _objJob == null:
		_objJob = _next_job()
		if _objJob == null:
			_let_player_work()
			return
	if OS.has_feature("threads"):
		_thrJob = Thread.new()
		_thrJob.start(_run.bind(_objJob), Thread.PRIORITY_LOW)
		return
	if _fltFrameMs <= 0.0:
		_fltFrameMs = nodTunes.fltFrameMs
		nodTunes.fltFrameMs = 0.0
		return # (It has had its share of this frame.)
	var intUntil := Time.get_ticks_usec() + int(_fltFrameMs * 1000.0)
	while Time.get_ticks_usec() < intUntil:
		if _objJob.step():
			_finish_job()
			return


func _let_player_work() -> void:
	if _fltFrameMs > 0.0:
		nodTunes.fltFrameMs = _fltFrameMs
		_fltFrameMs = 0.0


## Whether the player has made all it needs for a while.
func _has_in_hand() -> bool:
	if not nodTunes.bolPlaying or nodTunes.objSong == null:
		return false
	for intEntry: int in range(nodTunes.intEntry, mini(nodTunes.intEntry + INT_IN_HAND + 1, nodTunes.objSong.arrOrder.size())):
		for objPattern: NtPattern in nodTunes.objSong.arrOrder[intEntry]:
			if objPattern != null and not objPattern.bolReady:
				return false
	return true


func _run(objJob: NtRenderJob) -> void:
	while not _bolStop and not objJob.step():
		pass


func _finish_job() -> void:
	_objJob.objPattern.bolReady = true
	_objJob = null


func _next_job() -> NtRenderJob:
	for objPattern: NtPattern in _objSong.arrOrder[0]:
		if objPattern != null and not objPattern.bolReady:
			return NtRenderJob.new(_objSong, objPattern, float(nodTunes.intRate), _dicSamples)
	return null


func _is_made() -> bool:
	return _objSong != null and _thrJob == null and _objJob == null and _next_job() == null
