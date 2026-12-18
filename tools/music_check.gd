extends SceneTree
## Headless check of the music (RideMusic): every instrument builds, a few seeds give a tune
## and a description, a minute of the tune runs (resolve() and carry_on() included), and
## carry() / take_carried() hand one node from a scene to the next. Exits with code 1 on a
## failure.
## godot --headless --path . -s tools/music_check.gd


func _init() -> void:
	GameSettings.setup()
	var intFailed := 0
	var intStart := Time.get_ticks_msec()
	RideMusic.make_sounds()
	for intKind: int in GameSettings.ARR_INSTRUMENT_NAMES.size():
		var wavLead := RideMusic.lead_sample(intKind)
		var bolOk := wavLead != null and wavLead.data.size() > 1000
		print("[music_check] %s %s (%d bytes)" % ["ok  " if bolOk else "FAIL", GameSettings.ARR_INSTRUMENT_NAMES[intKind], wavLead.data.size() if wavLead != null else 0])
		if not bolOk:
			intFailed += 1
	print("[music_check] instruments built in %d ms" % (Time.get_ticks_msec() - intStart))
	if AudioServer.get_bus_index("Music") < 0:
		print("[music_check] FAIL no Music bus")
		intFailed += 1
	var nodScene := Node.new()
	root.add_child.call_deferred(nodScene)
	await process_frame
	await process_frame
	var nodMusic := RideMusic.new()
	nodScene.add_child(nodMusic)
	for intSeed: int in [1, 3, 42, 31337]:
		nodMusic.start(intSeed)
		if nodMusic.strDescription == "":
			print("[music_check] FAIL seed %d gave no description" % intSeed)
			intFailed += 1
	# A minute of the tune, rolling, then a stop (resolve) and off again.
	nodMusic.fltSpeed = 0.8
	for intStep: int in 1200:
		if intStep == 600:
			nodMusic.resolve()
		if intStep == 900:
			nodMusic.carry_on()
		nodMusic._process(0.05)
	if nodMusic.is_resolved():
		print("[music_check] FAIL still resolved after carry_on()")
		intFailed += 1
	# Carried to the next scene: the same node, playing on, in the new scene's place.
	nodMusic.carry()
	nodScene.queue_free()
	await process_frame
	var nodNext := Node.new()
	root.add_child(nodNext)
	var nodOwn := RideMusic.new()
	nodOwn.name = "Music"
	nodNext.add_child(nodOwn)
	var nodTaken := RideMusic.take_carried(nodOwn)
	var bolCarried := nodTaken == nodMusic and nodTaken.get_parent() == nodNext and nodTaken.intSeed == 31337
	print("[music_check] %s carried into the next scene" % ("ok  " if bolCarried else "FAIL"))
	if not bolCarried:
		intFailed += 1
	nodNext.queue_free()
	await process_frame
	print("[music_check] %d failed" % intFailed)
	quit(1 if intFailed > 0 else 0)
