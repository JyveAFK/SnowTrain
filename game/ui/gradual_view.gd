class_name GradualView
extends Node
## Web build only: while the loading screen covers the view, brings the 3D scene in a few things at a time.
##
## A browser prepares a shader the first time something is drawn with it, and the page stands still
## meanwhile (WebShaders). Everything at once would be seconds in which no button works, so this holds
## back whatever has a material not drawn before, and lets one such new look in each frame; the
## buttons get their turn in between. Things that look like something already in view come in straight away.
## At night a lamp too faint to see also shines on the ground ahead, beyond the headlamp's beam: ground and trees
## lit by a lamp alone have shaders of their own, first needed when the carriage windows light them on the ride.
## The nodes themselves stay as they are but for `layers`, which is put back, so scripts don't notice.
##
## Drop it in: nothing to add; the LoadingScreen makes one, waits until is_done(), and frees it, which lets in
## all that is left.

const FLT_LAMP_AHEAD := 250.0 # m from the camera, further than the headlamp shines.
const FLT_LAMP_RANGE := 150.0 # m

var _lgtLamp: OmniLight3D # The faint lamp, at night.
var _dicHeld: Dictionary[int, int] = {} # What is held back (instance ids: it may be freed meanwhile) -> its own layers.
var _dicSeen: Dictionary[String, bool] = {} # The looks let in so far.


func _init() -> void:
	name = "GradualView"
	process_mode = Node.PROCESS_MODE_ALWAYS


## Holds back all that is drawn under nodScene, and what is added later.
func start(nodScene: Node) -> void:
	for nodOne: Node in nodScene.find_children("*", "GeometryInstance3D", true, false):
		_hold(nodOne)
	get_tree().node_added.connect(_hold)


## Nothing that should be in view is held back.
func is_done() -> bool:
	for intOne: int in _dicHeld:
		var nodOne := instance_from_id(intOne) as GeometryInstance3D
		if nodOne != null and nodOne.is_visible_in_tree():
			return false
	return true


func _process(_fltDelta: float) -> void:
	_shine_ahead()
	var bolNew := false
	for intOne: int in _dicHeld.keys():
		var nodOne := instance_from_id(intOne) as GeometryInstance3D
		if nodOne == null:
			_dicHeld.erase(intOne)
			continue
		if not nodOne.is_visible_in_tree(): # (Not drawn, so its turn comes when it is shown.)
			continue
		var strLook := _look(nodOne)
		if not _dicSeen.has(strLook):
			if bolNew:
				continue
			bolNew = true
			_dicSeen[strLook] = true
		_let_in(nodOne)


## Keeps the faint lamp in front of the camera while the lamps are on.
func _shine_ahead() -> void:
	var camNow := get_viewport().get_camera_3d()
	if camNow == null or GameSettings.fltNightLights <= 0.0:
		return
	if _lgtLamp == null:
		_lgtLamp = OmniLight3D.new()
		_lgtLamp.light_energy = 0.0001
		_lgtLamp.light_specular = 0.0
		_lgtLamp.omni_range = FLT_LAMP_RANGE
		add_child(_lgtLamp) # (Goes when this does.)
	var vc3Ahead := -camNow.global_basis.z
	vc3Ahead.y = 0.0
	_lgtLamp.global_position = camNow.global_position + vc3Ahead.normalized() * FLT_LAMP_AHEAD


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_hold)
	for intOne: int in _dicHeld.keys():
		var nodOne := instance_from_id(intOne) as GeometryInstance3D
		if nodOne != null:
			_let_in(nodOne)
	_dicHeld.clear()


func _hold(nodNew: Node) -> void:
	# (Not the little views of their own: the cab's levers, the tree pictures being made.)
	if not (nodNew is GeometryInstance3D) or nodNew.get_viewport() != get_viewport():
		return
	var nodOne := nodNew as GeometryInstance3D
	if _dicHeld.has(nodOne.get_instance_id()):
		return
	_dicHeld[nodOne.get_instance_id()] = nodOne.layers
	nodOne.layers = 0


func _let_in(nodOne: GeometryInstance3D) -> void:
	nodOne.layers = _dicHeld[nodOne.get_instance_id()]
	_dicHeld.erase(nodOne.get_instance_id())


## The kind of thing and its materials: two with the same are drawn with the same shaders.
func _look(nodOne: GeometryInstance3D) -> String:
	var strLook := nodOne.get_class()
	var mshShape: Mesh = null
	if nodOne is MeshInstance3D:
		mshShape = (nodOne as MeshInstance3D).mesh
	elif nodOne is MultiMeshInstance3D and (nodOne as MultiMeshInstance3D).multimesh != null:
		mshShape = (nodOne as MultiMeshInstance3D).multimesh.mesh
	elif nodOne is CPUParticles3D:
		mshShape = (nodOne as CPUParticles3D).mesh
	elif nodOne is GPUParticles3D:
		mshShape = (nodOne as GPUParticles3D).draw_pass_1
	for resOne: Material in [nodOne.material_override, nodOne.material_overlay]:
		strLook += _name_of(resOne)
	if mshShape != null and nodOne.material_override == null:
		for intI: int in mshShape.get_surface_count():
			var resOwn: Material = (nodOne as MeshInstance3D).get_surface_override_material(intI) if nodOne is MeshInstance3D else null
			strLook += _name_of(resOwn if resOwn != null else mshShape.surface_get_material(intI))
	return strLook


## A shader of ours has one name whatever its settings; other materials go by themselves.
func _name_of(resMaterial: Material) -> String:
	if resMaterial == null:
		return " -"
	if resMaterial is ShaderMaterial and (resMaterial as ShaderMaterial).shader != null:
		return " %d" % (resMaterial as ShaderMaterial).shader.get_instance_id()
	return " %d" % resMaterial.get_instance_id()
