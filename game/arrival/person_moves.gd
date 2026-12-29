class_name PersonMoves
extends RefCounted
## Plays a person model's animations by name: whichever of ARR_ALL its AnimationPlayer has. For one it
## hasn't got, the nearest thing it has instead (DIC_INSTEAD), so none of them are needed.
##
## Names: capitals don't matter, nor does what an exporter puts round them ("Armature|Walk",
## "walk-loop" and "Walk" are all "walk"). The ones that go on and on (ARR_LOOPS) are looped here.
## Animate on the spot: the game moves people. "sit" has the hips over the origin, about 0.5 m up.
##
## Drop it in: you don't; Walker makes one for each person, and PassengerLook has those waiting stand idle.

const ARR_ALL: Array[String] = ["idle", "walk", "run", "wave", "hug", "sit", "talk", "cheer", "carry", "carry_walk",
		"give", "pick_up", "throw", "whistle", "shake_hands", "play", "sad", "hold_hands", "dance", "look_up"]
const ARR_LOOPS: Array[String] = ["idle", "walk", "run", "wave", "hug", "sit", "talk", "cheer", "carry", "carry_walk", "shake_hands", "play", "sad", "hold_hands", "dance", "look_up"]
const DIC_INSTEAD: Dictionary = {
	"walk": "idle", "run": "walk", "wave": "idle", "hug": "idle", "sit": "idle", "talk": "idle", "cheer": "wave", "carry": "idle",
	"carry_walk": "walk", "give": "carry", "pick_up": "idle", "throw": "idle", "whistle": "wave",
	"shake_hands": "give", "play": "talk", "sad": "idle", "hold_hands": "idle", "dance": "cheer", "look_up": "idle",
}
const FLT_BLEND := 0.2 # s from one to the next.
const FLT_HURRY := 1.8 # How much faster "walk" goes in place of "run".

var _aplPlayer: AnimationPlayer
var _dicNames := {} # One of ARR_ALL -> what it's called in the model.
var _strNow := ""


func _init(nodModel: Node3D) -> void:
	for nodFound: Node in nodModel.find_children("*", "AnimationPlayer", true, false):
		var aplTry := nodFound as AnimationPlayer
		for strFull: String in aplTry.get_animation_list():
			var strPlain := plain_name(strFull)
			if strPlain in ARR_ALL and not _dicNames.has(strPlain):
				_dicNames[strPlain] = strFull
				if strPlain in ARR_LOOPS:
					aplTry.get_animation(strFull).loop_mode = Animation.LOOP_LINEAR
		if not _dicNames.is_empty():
			_aplPlayer = aplTry
			return


## "Armature|Pick Up" -> "pick_up", "walk-loop" -> "walk".
static func plain_name(strFull: String) -> String:
	var strPlain := strFull.get_slice("/", strFull.get_slice_count("/") - 1)
	strPlain = strPlain.get_slice("|", strPlain.get_slice_count("|") - 1)
	strPlain = strPlain.to_lower().replace(" ", "_").replace("-", "_").replace(".", "_")
	return strPlain.trim_suffix("_loop").trim_suffix("_cycle")


## True when the model has that very animation.
func has(strMove: String) -> bool:
	return _dicNames.has(strMove)


## What it was last told to play ("": nothing yet).
func get_now() -> String:
	return _strNow


## Plays one of ARR_ALL, or what there is instead (nothing at all in a model without animations). It
## starts again only when it wasn't the one playing.
func play(strMove: String) -> void:
	if _aplPlayer == null or strMove == _strNow or not is_instance_valid(_aplPlayer):
		return
	_strNow = strMove
	var strUse := strMove
	while strUse != "" and not _dicNames.has(strUse):
		strUse = DIC_INSTEAD.get(strUse, "")
	if strUse == "":
		_aplPlayer.pause()
		return
	_aplPlayer.play(_dicNames[strUse], FLT_BLEND, FLT_HURRY if strMove == "run" and strUse != "run" else 1.0)


## Starts what's playing somewhere else than at its beginning (0 to 1), so a crowd isn't in step.
func start_at(fltShare: float) -> void:
	if _aplPlayer != null and _aplPlayer.is_playing():
		_aplPlayer.seek(_aplPlayer.current_animation_length * fltShare, true)
