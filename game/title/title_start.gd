class_name TitleStart
extends Node
## Where the game starts, and how the title screen is reached from anywhere: go(). With a journey
## saved the title is over the real ride (game/main.tscn, SnowTrainMain.bolTitle): the train stands
## at the last station and the world is built behind the menu, so Continue only waits for what is
## left of it. Without one, or to pick a new journey, it is the title scene (game/title.tscn), whose
## quick view shows the place picked.
##
## Drop it in: this script on the root of the start scene (game/start.tscn, the project's main
## scene). Everything else calls the static functions.

const STR_TITLE := "res://game/title.tscn"
const STR_RIDE := "res://game/main.tscn"


func _ready() -> void:
	WebShaders.start()
	go.call_deferred(get_tree()) # (Not now: the tree is still adding this scene.)


## The title screen, over the journey played last (or the other one, if that is the only one left).
static func go(objTree: SceneTree) -> void:
	GameSettings.setup()
	Career.setup()
	GameSettings.intSeasonPick = -1
	SaveGame.part_free_ride()
	if not is_choosing() and not has_save() and has_save(not GameSettings.bolFreeRide):
		GameSettings.bolFreeRide = not GameSettings.bolFreeRide
	SnowTrainMain.bolTitle = has_save()
	objTree.change_scene_to_file(STR_RIDE if SnowTrainMain.bolTitle else STR_TITLE)


## The New journey card, from the title over a saved ride: a fresh place each time.
static func new_journey(objTree: SceneTree) -> void:
	TitleScene.bolPickNew = true
	TitleScene.bolCameFree = GameSettings.bolFreeRide
	GameSettings.intWorldSeed = randi() % 100000
	objTree.change_scene_to_file(STR_TITLE)


static func has_save(bolFree: bool = GameSettings.bolFreeRide) -> bool:
	return SaveGame.bolEnabled and not SaveGame.read(bolFree).is_empty()


## The career waits at the upgrades of a completed journey (and is the one in hand).
static func is_choosing() -> bool:
	return Career.bolEnabled and Career.bolChoosing and not GameSettings.bolFreeRide
