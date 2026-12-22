class_name TrainMaker
extends RefCounted
## Puts together the train a career has earned (Career.ARR_STAGES): the engine, its carriages
## and the cargo van, and how it drives.
##
## Drop it in: nothing to add. The main scene calls outfit() before the ride starts, the title
## screen make_cars() for the train in its view. A free ride (empty career) keeps the cars as
## they are in the scene.

const STR_CARRIAGE := "res://game/carriage.tscn"
const STR_VAN := "res://game/van.tscn"


## Gives a Train its cars and its driving figures. Call it before the Train enters the tree.
static func outfit(nodTrain: Train, dicCareer: Dictionary) -> void:
	if dicCareer.is_empty():
		return
	var dicStage := Career.stage(Career.journey_of(dicCareer))
	make_cars(nodTrain, dicStage)
	nodTrain.fltSpeedLimit = float(dicStage.speed) * Career.speed_share(dicCareer)
	nodTrain.fltMass = float(dicStage.mass)
	nodTrain.fltMaxForce = float(dicStage.force) * Career.power_share(dicCareer)
	nodTrain.fltPower = float(dicStage.power) * Career.power_share(dicCareer)
	nodTrain.fltMaxBrake *= Career.brake_share(dicCareer)


## Replaces the TrainCars under nodParent with a stage's.
static func make_cars(nodParent: Node3D, dicStage: Dictionary) -> void:
	for nodChild: Node in nodParent.get_children():
		if nodChild is TrainCar:
			nodParent.remove_child(nodChild)
			nodChild.free()
	_add(nodParent, str(dicStage.engine), "Loco")
	for intI: int in int(dicStage.carriages):
		_add(nodParent, STR_CARRIAGE, "Carriage%d" % (intI + 1))
	if bool(dicStage.van):
		_add(nodParent, STR_VAN, "Van")


static func _add(nodParent: Node3D, strScene: String, strName: String) -> void:
	var nodCar := (load(strScene) as PackedScene).instantiate() as TrainCar
	nodCar.name = strName
	nodParent.add_child(nodCar)
