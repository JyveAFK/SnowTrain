extends SceneTree
## Builds the placeholder train scenes, game/loco.tscn (a tank engine) and
## game/carriage.tscn (a coach with a snowy roof), and a career's smaller engines and cargo van
## (game/loco_small.tscn, loco_medium.tscn and van.tscn, ids "train/engine_small",
## "train/engine_medium" and "train/van"), from simple shapes. Each is a TrainCar
## root holding a ModelSlot "Model" (ids "train/engine" and "train/carriage"), with the
## placeholder meshes and the markers under the slot. Your own models replace the meshes
## through the Models dock (ModelOverride); the TrainCar root, its settings and the loco's
## Smoke stay. Re-running this overwrites all five scenes.
## godot --headless --path . -s tools/build_train.gd
##
## Your own model (scenes/train/engine.glb or train/carriage.glb in your models folder):
## - Origin: the middle of the car, at rail-top height (wheels sit on y = 0). Front is -Z.
## - Wheels: nodes whose name starts with "Wheel" (any case), each with its origin on the
##   axle; they spin about their own X. Radius comes from the node's mesh (half its height).
##   Or give the model an AnimationPlayer with a "roll" animation (one turn of the driving
##   wheels, rods and all): it is played forwards and back as the train moves.
## - Markers (empties or any Node3D, by name), all optional; the placeholder's are used for
##   any you leave out:
##   SmokeMarker (engine): top of the chimney, where the smoke comes from.
##   HeadLamp (engine): the front of its lamp, where the beam comes from at night. TailLamp (whatever is last: a
##   carriage, van or an engine by itself): the glass of its rear lamp. Without them a small lamp is put in the middle
##   of the front and the back (game/train_lights.gd).
##   CouplingFront / CouplingBack: the buffer faces. Their Z distance becomes the car length.
##   BogieFront / BogieBack: the pivots over the rails. Their Z distance is the bogie spacing.
##   CabView (engine): a spot for a future cab camera, looking along -Z.
##   Door1, Door2, ... (carriage): the doors passengers use at stations (arrival scene),
##   numbered from 1 with no gaps; only where they are along the carriage counts. The
##   placeholder has none, so without yours the middle of the carriage is used.
##   SeatView (carriage): where the arrival scene looks out from inside the train. Without it a
##   window seat of its own is shown (tools/build_arrival_props.gd).
##   VanDoor (carriage, van, small engines): the guard's van door, used on the last vehicle
##   (porter and guard).
## - Windows (carriage): meshes whose names start with "Windows" (the glass, without the frames) glow at
##   night, with the people aboard seen through them (game/carriage_windows.gd).

const COL_GREEN := Color(0.13, 0.36, 0.25)
const COL_RED := Color(0.62, 0.12, 0.1)
const COL_BLACK := Color(0.06, 0.06, 0.07)
const COL_BRASS := Color(0.8, 0.62, 0.28)
const COL_SNOW := Color(0.93, 0.95, 1.0)
const COL_CREAM := Color(0.93, 0.87, 0.72)
const COL_TEAL := Color(0.16, 0.38, 0.45)
const COL_GLASS := Color(0.12, 0.16, 0.2)
const COL_LAMP := Color(1.0, 0.86, 0.55)
const COL_WOOD := Color(0.42, 0.28, 0.17)

var _dicMaterials := {}


func _init() -> void:
	var intErrors := 0
	intErrors += _save(_build_loco(), "res://game/loco.tscn")
	intErrors += _save(_build_carriage(), "res://game/carriage.tscn")
	intErrors += _save(_build_small_loco(), "res://game/loco_small.tscn")
	intErrors += _save(_build_medium_loco(), "res://game/loco_medium.tscn")
	intErrors += _save(_build_van(), "res://game/van.tscn")
	quit(1 if intErrors > 0 else 0)


func _save(nodRoot: Node3D, strPath: String) -> int:
	for nodChild: Node in nodRoot.find_children("*", "", true, false):
		nodChild.owner = nodRoot
	var scnPacked := PackedScene.new()
	var intErr := scnPacked.pack(nodRoot)
	if intErr == OK:
		intErr = ResourceSaver.save(scnPacked, strPath)
	print("[build_train] %s: %s" % [strPath, "saved" if intErr == OK else error_string(intErr)])
	nodRoot.free()
	return 0 if intErr == OK else 1


# ---------------------------------------------------------------- loco (front is -Z)

func _build_loco() -> Node3D:
	var nodCar := _car("Loco", 12.0, 7.0, 0.75)
	var nodRoot := _slot(nodCar, "train/engine", 12.0, 7.0)
	_marker(nodRoot, "SmokeMarker", Vector3(0, 4.15, -4.6))
	_marker(nodRoot, "HeadLamp", Vector3(0, 3.25, -5.29))
	_marker(nodRoot, "CabView", Vector3(0, 2.9, 1.9))
	_box(nodRoot, "Frame", Vector3(2.3, 0.35, 11.0), Vector3(0, 1.15, 0), COL_BLACK)
	_box(nodRoot, "FrontBeam", Vector3(2.7, 0.5, 0.25), Vector3(0, 1.1, -5.6), COL_RED)
	_box(nodRoot, "RearBeam", Vector3(2.7, 0.5, 0.25), Vector3(0, 1.1, 5.6), COL_RED)
	for fltX: float in [-0.85, 0.85]:
		for fltZ: float in [-5.85, 5.85]:
			_cylinder(nodRoot, "Buffer", 0.17, 0.4, Vector3(fltX, 1.1, fltZ), "z", COL_BLACK)
	_box(nodRoot, "Running board", Vector3(2.8, 0.08, 7.0), Vector3(0, 1.36, -1.9), COL_BLACK)
	_cylinder(nodRoot, "Boiler", 0.85, 4.6, Vector3(0, 2.2, -1.7), "z", COL_GREEN)
	_cylinder(nodRoot, "Smokebox", 0.88, 1.3, Vector3(0, 2.2, -4.6), "z", COL_BLACK)
	_cylinder(nodRoot, "Smokebox door", 0.72, 0.1, Vector3(0, 2.2, -5.27), "z", Color(0.1, 0.1, 0.11))
	for fltZ: float in [-3.5, -2.2, -0.9]:
		_cylinder(nodRoot, "Band", 0.87, 0.08, Vector3(0, 2.2, fltZ), "z", COL_BRASS)
	_cylinder(nodRoot, "Chimney", 0.27, 1.1, Vector3(0, 3.4, -4.6), "y", COL_BLACK)
	_cylinder(nodRoot, "Chimney cap", 0.36, 0.18, Vector3(0, 3.95, -4.6), "y", COL_BLACK)
	_cylinder(nodRoot, "Snow on the chimney", 0.3, 0.06, Vector3(0, 4.07, -4.6), "y", COL_SNOW)
	_sphere(nodRoot, "Dome", 0.45, Vector3(0, 3.0, -2.4), COL_BRASS)
	_sphere(nodRoot, "Whistle", 0.12, Vector3(0, 3.15, 0.3), COL_BRASS)
	_box(nodRoot, "Lamp", Vector3(0.35, 0.35, 0.25), Vector3(0, 3.25, -5.15), COL_LAMP, true)
	for fltX: float in [-1.0, 1.0]:
		_box(nodRoot, "Side tank", Vector3(0.55, 1.2, 3.6), Vector3(fltX * 1.0, 1.95, -1.6), COL_GREEN)
		_box(nodRoot, "Tank snow", Vector3(0.57, 0.06, 3.62), Vector3(fltX * 1.0, 2.58, -1.6), COL_SNOW)
		_cylinder(nodRoot, "Piston", 0.3, 1.3, Vector3(fltX * 1.12, 1.05, -4.0), "z", COL_BLACK)
	# Cab.
	_box(nodRoot, "Cab front", Vector3(2.6, 2.2, 0.15), Vector3(0, 2.45, 0.75), COL_GREEN)
	_box(nodRoot, "Cab back", Vector3(2.6, 2.2, 0.15), Vector3(0, 2.45, 3.3), COL_GREEN)
	for fltX: float in [-1.25, 1.25]:
		_box(nodRoot, "Cab side", Vector3(0.12, 1.1, 2.6), Vector3(fltX, 1.9, 2.02), COL_GREEN)
		_box(nodRoot, "Cab pillar", Vector3(0.12, 2.2, 0.3), Vector3(fltX, 2.45, 3.15), COL_GREEN)
		_box(nodRoot, "Cab window", Vector3(0.7, 0.6, 0.17), Vector3(fltX * 0.55, 2.95, 0.75), COL_GLASS)
	_box(nodRoot, "Cab roof", Vector3(2.9, 0.15, 3.1), Vector3(0, 3.6, 2.02), COL_BLACK)
	_box(nodRoot, "Cab roof snow", Vector3(2.8, 0.1, 3.0), Vector3(0, 3.71, 2.02), COL_SNOW)
	_box(nodRoot, "Bunker", Vector3(2.5, 1.5, 1.9), Vector3(0, 2.1, 4.5), COL_GREEN)
	_box(nodRoot, "Coal", Vector3(2.2, 0.3, 1.7), Vector3(0, 2.9, 4.5), COL_BLACK)
	# Wheels: three coupled driving wheels and a small pair at each end.
	for fltX: float in [-0.75, 0.75]:
		for fltZ: float in [-2.3, -0.75, 0.8]:
			_wheel(nodRoot, 0.75, Vector3(fltX, 0.75, fltZ), COL_RED)
		_wheel(nodRoot, 0.42, Vector3(fltX, 0.42, -4.3), COL_RED)
		_wheel(nodRoot, 0.42, Vector3(fltX, 0.42, 3.9), COL_RED)
		_box(nodRoot, "Coupling rod", Vector3(0.06, 0.1, 3.3), Vector3(fltX * 1.42, 0.75, -0.75), Color(0.55, 0.55, 0.58))
	# Smoke and steam from the top of the chimney (game/engine_smoke.gd makes its materials).
	var nodSmoke := GPUParticles3D.new()
	nodSmoke.name = "Smoke"
	nodSmoke.set_script(load("res://game/engine_smoke.gd"))
	nodSmoke.position = Vector3(0, 4.15, -4.6)
	nodCar.add_child(nodSmoke)
	# With your own engine, the smoke moves to its SmokeMarker.
	var dicAttach: Dictionary[NodePath, String] = {NodePath("../Smoke"): "SmokeMarker"}
	nodRoot.set("dicAttach", dicAttach)
	return nodCar


# ---------------------------------------------------------------- carriage (front is -Z)

func _build_carriage() -> Node3D:
	var nodCar := _car("Carriage", 14.0, 9.5, 0.45)
	var nodRoot := _slot(nodCar, "train/carriage", 14.0, 9.5)
	_box(nodRoot, "Underframe", Vector3(2.4, 0.3, 13.4), Vector3(0, 1.15, 0), COL_BLACK)
	for fltZ: float in [-6.85, 6.85]:
		for fltX: float in [-0.85, 0.85]:
			_cylinder(nodRoot, "Buffer", 0.16, 0.35, Vector3(fltX, 1.1, fltZ), "z", COL_BLACK)
	_box(nodRoot, "Lower body", Vector3(2.7, 1.2, 13.2), Vector3(0, 1.9, 0), COL_TEAL)
	_box(nodRoot, "Waist band", Vector3(2.74, 0.1, 13.24), Vector3(0, 2.52, 0), COL_BRASS)
	_box(nodRoot, "Upper body", Vector3(2.7, 1.3, 13.2), Vector3(0, 3.2, 0), COL_CREAM)
	_box(nodRoot, "Windows", Vector3(2.72, 0.75, 11.6), Vector3(0, 3.2, 0), COL_GLASS, true)
	for intI: int in 7:
		_box(nodRoot, "Pillar", Vector3(2.75, 0.77, 0.3), Vector3(0, 3.2, -5.8 + float(intI) * (11.6 / 6.0)), COL_CREAM)
	_box(nodRoot, "Roof", Vector3(2.85, 0.18, 13.6), Vector3(0, 3.93, 0), Color(0.3, 0.3, 0.32))
	_box(nodRoot, "Roof snow", Vector3(2.7, 0.16, 13.4), Vector3(0, 4.08, 0), COL_SNOW)
	for fltZ: float in [-4.75, 4.75]:
		_box(nodRoot, "Bogie", Vector3(2.1, 0.45, 2.6), Vector3(0, 0.62, fltZ), COL_BLACK)
		for fltX: float in [-0.75, 0.75]:
			for fltDz: float in [-0.9, 0.9]:
				_wheel(nodRoot, 0.45, Vector3(fltX, 0.45, fltZ + fltDz), COL_BLACK)
	return nodCar


# ---------------------------------------------------------------- a career's other vehicles

## The first engine: two axles, a tall chimney, an open cab and a shelf of parcels behind it.
func _build_small_loco() -> Node3D:
	var nodCar := _car("Loco", 7.0, 3.0, 0.5)
	var nodRoot := _slot(nodCar, "train/engine_small", 7.0, 3.0)
	_marker(nodRoot, "SmokeMarker", Vector3(0, 3.5, -2.3))
	_marker(nodRoot, "HeadLamp", Vector3(0, 2.5, -2.865))
	_marker(nodRoot, "CabView", Vector3(0, 2.6, 0.9))
	_marker(nodRoot, "VanDoor", Vector3(0, 1.3, 2.4))
	_box(nodRoot, "Frame", Vector3(2.0, 0.3, 6.2), Vector3(0, 0.95, 0), COL_BLACK)
	for fltZ: float in [-3.1, 3.1]:
		_box(nodRoot, "Beam", Vector3(2.3, 0.4, 0.2), Vector3(0, 1.0, fltZ), COL_RED)
		for fltX: float in [-0.7, 0.7]:
			_cylinder(nodRoot, "Buffer", 0.14, 0.32, Vector3(fltX, 1.05, fltZ * 1.08), "z", COL_BLACK)
	_cylinder(nodRoot, "Boiler", 0.6, 2.4, Vector3(0, 1.75, -1.1), "z", COL_TEAL)
	_cylinder(nodRoot, "Smokebox", 0.62, 0.7, Vector3(0, 1.75, -2.5), "z", COL_BLACK)
	for fltZ: float in [-1.9, -0.5]:
		_cylinder(nodRoot, "Band", 0.62, 0.07, Vector3(0, 1.75, fltZ), "z", COL_BRASS)
	_cylinder(nodRoot, "Chimney", 0.16, 1.2, Vector3(0, 2.85, -2.3), "y", COL_BLACK)
	_cylinder(nodRoot, "Chimney cap", 0.25, 0.14, Vector3(0, 3.42, -2.3), "y", COL_BRASS)
	_sphere(nodRoot, "Dome", 0.3, Vector3(0, 2.35, -1.2), COL_BRASS)
	_box(nodRoot, "Lamp", Vector3(0.26, 0.26, 0.2), Vector3(0, 2.5, -2.75), COL_LAMP, true)
	_box(nodRoot, "Cab front", Vector3(2.1, 1.2, 0.1), Vector3(0, 1.7, 0.2), COL_TEAL)
	for fltX: float in [-1.0, 1.0]:
		_box(nodRoot, "Cab side", Vector3(0.1, 0.8, 1.4), Vector3(fltX, 1.5, 0.9), COL_TEAL)
		for fltZ: float in [0.2, 1.6]:
			_box(nodRoot, "Cab post", Vector3(0.08, 1.9, 0.08), Vector3(fltX, 2.05, fltZ), COL_BLACK)
		_box(nodRoot, "Shelf rail", Vector3(0.06, 0.35, 1.3), Vector3(fltX, 1.35, 2.35), COL_BRASS)
		_box(nodRoot, "Coupling rod", Vector3(0.05, 0.09, 1.6), Vector3(fltX * 0.98, 0.5, 0), Color(0.55, 0.55, 0.58))
	_box(nodRoot, "Cab roof", Vector3(2.3, 0.1, 1.8), Vector3(0, 3.05, 0.9), COL_BLACK)
	_box(nodRoot, "Cab roof snow", Vector3(2.2, 0.09, 1.7), Vector3(0, 3.14, 0.9), COL_SNOW)
	_box(nodRoot, "Shelf", Vector3(2.0, 0.08, 1.3), Vector3(0, 1.14, 2.35), COL_WOOD)
	_box(nodRoot, "Crate", Vector3(0.7, 0.6, 0.6), Vector3(-0.5, 1.48, 2.2), COL_CREAM)
	_box(nodRoot, "Crate", Vector3(0.55, 0.45, 0.55), Vector3(0.45, 1.4, 2.5), COL_WOOD)
	for fltX: float in [-0.75, 0.75]:
		for fltZ: float in [-1.5, 1.5]:
			_wheel(nodRoot, 0.5, Vector3(fltX, 0.5, fltZ), COL_RED)
	_smoke(nodCar, nodRoot, Vector3(0, 3.5, -2.3))
	return nodCar


## The second engine: a saddle tank on three axles with a closed cab and a parcel box behind.
func _build_medium_loco() -> Node3D:
	var nodCar := _car("Loco", 9.5, 5.0, 0.62)
	var nodRoot := _slot(nodCar, "train/engine_medium", 9.5, 5.0)
	_marker(nodRoot, "SmokeMarker", Vector3(0, 3.85, -3.5))
	_marker(nodRoot, "HeadLamp", Vector3(0, 2.95, -4.125))
	_marker(nodRoot, "CabView", Vector3(0, 2.7, 1.3))
	_marker(nodRoot, "VanDoor", Vector3(0, 1.5, 3.5))
	_box(nodRoot, "Frame", Vector3(2.2, 0.32, 8.6), Vector3(0, 1.05, 0), COL_BLACK)
	for fltZ: float in [-4.35, 4.35]:
		_box(nodRoot, "Beam", Vector3(2.5, 0.45, 0.22), Vector3(0, 1.05, fltZ), COL_RED)
		for fltX: float in [-0.8, 0.8]:
			_cylinder(nodRoot, "Buffer", 0.16, 0.36, Vector3(fltX, 1.1, fltZ * 1.055), "z", COL_BLACK)
	_cylinder(nodRoot, "Boiler", 0.72, 3.6, Vector3(0, 1.95, -1.4), "z", COL_BLACK)
	_cylinder(nodRoot, "Smokebox", 0.76, 1.0, Vector3(0, 1.95, -3.6), "z", COL_BLACK)
	_cylinder(nodRoot, "Saddle tank", 0.98, 2.7, Vector3(0, 2.12, -1.5), "z", COL_RED)
	for fltZ: float in [-2.75, -0.25]:
		_cylinder(nodRoot, "Band", 1.0, 0.07, Vector3(0, 2.12, fltZ), "z", COL_BRASS)
	_cylinder(nodRoot, "Chimney", 0.22, 1.1, Vector3(0, 3.2, -3.5), "y", COL_BLACK)
	_cylinder(nodRoot, "Chimney cap", 0.3, 0.15, Vector3(0, 3.75, -3.5), "y", COL_BLACK)
	_sphere(nodRoot, "Dome", 0.3, Vector3(0, 3.1, -1.5), COL_BRASS)
	_box(nodRoot, "Lamp", Vector3(0.3, 0.3, 0.22), Vector3(0, 2.95, -4.0), COL_LAMP, true)
	for fltZ: float in [0.5, 2.5]:
		_box(nodRoot, "Cab end", Vector3(2.4, 2.0, 0.12), Vector3(0, 2.2, fltZ), COL_RED)
	for fltX: float in [-1.15, 1.15]:
		_box(nodRoot, "Cab side", Vector3(0.1, 1.0, 2.0), Vector3(fltX, 1.7, 1.5), COL_RED)
		_box(nodRoot, "Cab window", Vector3(0.6, 0.5, 0.14), Vector3(fltX * 0.55, 2.75, 0.5), COL_GLASS)
		_box(nodRoot, "Coupling rod", Vector3(0.06, 0.1, 3.0), Vector3(fltX * 0.92, 0.62, -0.6), Color(0.55, 0.55, 0.58))
	_box(nodRoot, "Cab roof", Vector3(2.6, 0.12, 2.5), Vector3(0, 3.26, 1.5), COL_BLACK)
	_box(nodRoot, "Cab roof snow", Vector3(2.5, 0.1, 2.4), Vector3(0, 3.36, 1.5), COL_SNOW)
	_box(nodRoot, "Parcel box", Vector3(2.3, 1.1, 1.6), Vector3(0, 1.75, 3.45), COL_WOOD)
	_box(nodRoot, "Parcel box lid", Vector3(2.4, 0.1, 1.7), Vector3(0, 2.34, 3.45), COL_BRASS)
	_box(nodRoot, "Lid snow", Vector3(2.3, 0.08, 1.6), Vector3(0, 2.42, 3.45), COL_SNOW)
	for fltX: float in [-0.75, 0.75]:
		for fltZ: float in [-2.1, -0.6, 0.9]:
			_wheel(nodRoot, 0.62, Vector3(fltX, 0.62, fltZ), COL_BLACK)
		_wheel(nodRoot, 0.4, Vector3(fltX, 0.4, 3.2), COL_BLACK)
	_smoke(nodCar, nodRoot, Vector3(0, 3.85, -3.5))
	return nodCar


## The cargo van: planked sides, a sliding door in the middle and a snowy roof.
func _build_van() -> Node3D:
	var nodCar := _car("Van", 11.0, 7.0, 0.45)
	nodCar.set("bolCargo", true)
	var nodRoot := _slot(nodCar, "train/van", 11.0, 7.0)
	_marker(nodRoot, "VanDoor", Vector3(0, 1.5, 0))
	_box(nodRoot, "Underframe", Vector3(2.4, 0.3, 10.4), Vector3(0, 1.15, 0), COL_BLACK)
	for fltZ: float in [-5.35, 5.35]:
		for fltX: float in [-0.85, 0.85]:
			_cylinder(nodRoot, "Buffer", 0.16, 0.35, Vector3(fltX, 1.1, fltZ), "z", COL_BLACK)
	_box(nodRoot, "Body", Vector3(2.7, 2.4, 10.2), Vector3(0, 2.5, 0), COL_WOOD)
	for intI: int in 5:
		_box(nodRoot, "Plank gap", Vector3(2.72, 0.04, 10.22), Vector3(0, 1.7 + float(intI) * 0.4, 0), COL_BLACK)
	for fltZ: float in [-5.0, -2.9, 2.9, 5.0]:
		_box(nodRoot, "Post", Vector3(2.78, 2.4, 0.14), Vector3(0, 2.5, fltZ), COL_RED)
	_box(nodRoot, "Door", Vector3(2.8, 2.1, 2.2), Vector3(0, 2.4, 0), COL_RED)
	_box(nodRoot, "Door rail", Vector3(2.84, 0.1, 4.6), Vector3(0, 3.52, 0), COL_BLACK)
	_box(nodRoot, "Roof", Vector3(2.85, 0.18, 10.6), Vector3(0, 3.78, 0), Color(0.3, 0.3, 0.32))
	_box(nodRoot, "Roof snow", Vector3(2.7, 0.16, 10.4), Vector3(0, 3.93, 0), COL_SNOW)
	for fltZ: float in [-3.5, 3.5]:
		_box(nodRoot, "Bogie", Vector3(2.1, 0.45, 2.3), Vector3(0, 0.62, fltZ), COL_BLACK)
		for fltX: float in [-0.75, 0.75]:
			for fltDz: float in [-0.8, 0.8]:
				_wheel(nodRoot, 0.45, Vector3(fltX, 0.45, fltZ + fltDz), COL_BLACK)
	return nodCar


# ---------------------------------------------------------------- helpers

## Smoke and steam from the top of a chimney; it follows your own engine's SmokeMarker.
func _smoke(nodCar: Node3D, nodRoot: Node3D, vc3At: Vector3) -> void:
	var nodSmoke := GPUParticles3D.new()
	nodSmoke.name = "Smoke"
	nodSmoke.set_script(load("res://game/engine_smoke.gd"))
	nodSmoke.position = vc3At
	nodCar.add_child(nodSmoke)
	var dicAttach: Dictionary[NodePath, String] = {NodePath("../Smoke"): "SmokeMarker"}
	nodRoot.set("dicAttach", dicAttach)


func _car(strName: String, fltLength: float, fltBogies: float, fltWheel: float) -> Node3D:
	var nodRoot := Node3D.new()
	nodRoot.name = strName
	nodRoot.set_script(load("res://game/train_car.gd"))
	nodRoot.set("fltLength", fltLength)
	nodRoot.set("fltBogieSpacing", fltBogies)
	nodRoot.set("fltWheelRadius", fltWheel)
	return nodRoot


## The ModelSlot under a car that holds its placeholder meshes, with the coupling and bogie
## markers (your model's own markers of the same names win).
func _slot(nodCar: Node3D, strId: String, fltLength: float, fltBogies: float) -> Node3D:
	var nodSlot := Node3D.new()
	nodSlot.name = "Model"
	nodSlot.set_script(load("res://addons/model_override/model_slot.gd"))
	nodSlot.set("strModelId", strId)
	nodCar.add_child(nodSlot)
	_marker(nodSlot, "CouplingFront", Vector3(0, 1.1, -fltLength * 0.5))
	_marker(nodSlot, "CouplingBack", Vector3(0, 1.1, fltLength * 0.5))
	_marker(nodSlot, "BogieFront", Vector3(0, 0, -fltBogies * 0.5))
	_marker(nodSlot, "BogieBack", Vector3(0, 0, fltBogies * 0.5))
	return nodSlot


func _marker(nodParent: Node3D, strName: String, vc3At: Vector3) -> void:
	var nodMarker := Marker3D.new()
	nodMarker.name = strName
	nodMarker.position = vc3At
	nodParent.add_child(nodMarker)


func _material(colAlbedo: Color, bolGlow: bool) -> StandardMaterial3D:
	var strKey := "%s%s" % [colAlbedo.to_html(), bolGlow]
	if _dicMaterials.has(strKey):
		return _dicMaterials[strKey]
	var matNew := StandardMaterial3D.new()
	matNew.albedo_color = colAlbedo
	matNew.roughness = 0.55
	if colAlbedo == COL_BRASS:
		matNew.metallic = 0.8
		matNew.roughness = 0.35
	if colAlbedo == COL_GLASS:
		matNew.roughness = 0.1
		matNew.metallic_specular = 0.9
	if bolGlow and colAlbedo == COL_LAMP:
		matNew.emission_enabled = true
		matNew.emission = COL_LAMP
		matNew.emission_energy_multiplier = 2.0
	_dicMaterials[strKey] = matNew
	return matNew


func _add(nodParent: Node3D, strName: String, mshShape: PrimitiveMesh, vc3At: Vector3, colAlbedo: Color, bolGlow: bool = false) -> MeshInstance3D:
	var nodMesh := MeshInstance3D.new()
	nodMesh.name = strName
	mshShape.material = _material(colAlbedo, bolGlow)
	nodMesh.mesh = mshShape
	nodMesh.position = vc3At
	nodParent.add_child(nodMesh, true)
	return nodMesh


func _box(nodParent: Node3D, strName: String, vc3Size: Vector3, vc3At: Vector3, colAlbedo: Color, bolGlow: bool = false) -> MeshInstance3D:
	var mshBox := BoxMesh.new()
	mshBox.size = vc3Size
	return _add(nodParent, strName, mshBox, vc3At, colAlbedo, bolGlow)


## strAxis: which way the cylinder's length runs ("x", "y" or "z").
func _cylinder(nodParent: Node3D, strName: String, fltRadius: float, fltLength: float, vc3At: Vector3, strAxis: String, colAlbedo: Color) -> MeshInstance3D:
	var mshCyl := CylinderMesh.new()
	mshCyl.top_radius = fltRadius
	mshCyl.bottom_radius = fltRadius
	mshCyl.height = fltLength
	mshCyl.radial_segments = 20
	mshCyl.rings = 1
	var nodMesh := _add(nodParent, strName, mshCyl, vc3At, colAlbedo)
	if strAxis == "z":
		nodMesh.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	elif strAxis == "x":
		nodMesh.rotation = Vector3(0.0, 0.0, PI * 0.5)
	return nodMesh


func _sphere(nodParent: Node3D, strName: String, fltRadius: float, vc3At: Vector3, colAlbedo: Color) -> MeshInstance3D:
	var mshSphere := SphereMesh.new()
	mshSphere.radius = fltRadius
	mshSphere.height = fltRadius * 2.0
	mshSphere.radial_segments = 16
	mshSphere.rings = 8
	return _add(nodParent, strName, mshSphere, vc3At, colAlbedo)


## A wheel turning about x (spun by TrainCar.roll()), with a crank pin so it can be seen to turn.
func _wheel(nodParent: Node3D, fltRadius: float, vc3At: Vector3, colAlbedo: Color) -> void:
	var nodWheel := Node3D.new()
	nodWheel.name = "Wheel"
	nodWheel.position = vc3At
	nodWheel.set_meta("radius", fltRadius)
	nodWheel.add_to_group("wheels", true)
	nodParent.add_child(nodWheel, true)
	var fltOut := signf(vc3At.x)
	_cylinder(nodWheel, "Tyre", fltRadius, 0.14, Vector3(fltOut * 0.02, 0, 0), "x", colAlbedo)
	_cylinder(nodWheel, "Hub", fltRadius * 0.3, 0.2, Vector3(fltOut * 0.05, 0, 0), "x", COL_BLACK)
	_box(nodWheel, "Crank", Vector3(0.1, fltRadius * 0.9, 0.14), Vector3(fltOut * 0.12, fltRadius * 0.45, 0), Color(0.55, 0.55, 0.58))
