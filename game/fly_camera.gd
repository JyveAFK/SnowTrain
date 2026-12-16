class_name FlyCamera
extends Camera3D
## Free-flight camera for looking round the mountains (from the NoiseTerrain demo camera).
## Right mouse button held (or Tab to toggle) to look, WASD to fly, Q / E down / up,
## Shift to go fast, mouse wheel to change speed. Keeps above the ground. Does nothing while
## another camera is current (C swaps with the chase camera).
##
## Drop it in: make it a Camera3D in the main scene with this script and point `nodTerrain`
## at the NoiseTerrain. Tick `current` to start in it instead of the chase camera.

@export_group("Flying")
@export var fltSpeed: float = 60.0 # m/s
@export var fltBoost: float = 8.0 # Speed multiplier with Shift.
@export var fltLookSensitivity: float = 0.0025 # Radians per pixel.

@export_group("Ground")
@export var nodTerrain: NoiseTerrain
@export var fltMinClearance: float = 2.0 # m above the ground.

var _bolLooking := false


func _ready() -> void:
	# The Compatibility renderer has a less precise depth buffer: pull the near plane out
	# and the far plane in, or distant ground flickers. Forward+ keeps the full range.
	if NoiseTerrain.is_compatibility_renderer():
		near = maxf(near, 3.0)
		far = minf(far, 40000.0)


func _unhandled_input(evtInput: InputEvent) -> void:
	if not current:
		return
	if evtInput is InputEventMouseButton:
		var evtButton := evtInput as InputEventMouseButton
		if evtButton.button_index == MOUSE_BUTTON_RIGHT:
			_set_looking(evtButton.pressed)
		elif evtButton.pressed and evtButton.button_index == MOUSE_BUTTON_WHEEL_UP:
			fltSpeed *= 1.25
		elif evtButton.pressed and evtButton.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			fltSpeed /= 1.25
	elif evtInput is InputEventKey and (evtInput as InputEventKey).pressed and (evtInput as InputEventKey).keycode == KEY_TAB:
		_set_looking(not _bolLooking)
	elif evtInput is InputEventMouseMotion and _bolLooking:
		var vc2Move := (evtInput as InputEventMouseMotion).relative
		rotation.y -= vc2Move.x * fltLookSensitivity
		rotation.x = clampf(rotation.x - vc2Move.y * fltLookSensitivity, -1.5, 1.5)


func _set_looking(bolOn: bool) -> void:
	_bolLooking = bolOn
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if bolOn else Input.MOUSE_MODE_VISIBLE


func _process(fltDelta: float) -> void:
	if not current:
		return
	var vc3Move := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): vc3Move.z -= 1.0
	if Input.is_key_pressed(KEY_S): vc3Move.z += 1.0
	if Input.is_key_pressed(KEY_A): vc3Move.x -= 1.0
	if Input.is_key_pressed(KEY_D): vc3Move.x += 1.0
	if Input.is_key_pressed(KEY_E): vc3Move.y += 1.0
	if Input.is_key_pressed(KEY_Q): vc3Move.y -= 1.0
	var fltRate := fltSpeed * (fltBoost if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	global_position += global_transform.basis * vc3Move.normalized() * fltRate * fltDelta
	if nodTerrain != null and nodTerrain.get_cell_count() > 0:
		var fltGround := nodTerrain.get_height(global_position.x, global_position.z)
		global_position.y = maxf(global_position.y, fltGround + fltMinClearance)
