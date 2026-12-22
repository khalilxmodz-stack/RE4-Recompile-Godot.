extends CharacterBody3D
class_name Re4PlayerController

@export var move_speed: float = 4.2
@export var gravity: float = 20.0
@export var mouse_sensitivity: float = 0.0022
@export var touch_sensitivity: float = 0.0032

@onready var camera: Camera3D = $Camera3D

var _mobile_move: Vector2 = Vector2.ZERO
var _yaw: float = 0.0
var _pitch: float = 0.0


func _ready() -> void:
	_setup_input_map()
	_yaw = rotation.y
	_pitch = camera.rotation.x

	var controls := get_node_or_null("../HUD/TouchControls")
	if controls != null:
		controls.move_vector_changed.connect(_on_mobile_move_changed)
		controls.look_delta.connect(_on_mobile_look_delta)
		controls.action_changed.connect(_on_mobile_action_changed)


func _physics_process(delta: float) -> void:
	var keyboard_move := Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_back"
	)
	var input_vector := _mobile_move if _mobile_move.length() > 0.04 else keyboard_move

	var local_direction := Vector3(input_vector.x, 0.0, input_vector.y)
	var world_direction := global_transform.basis * local_direction
	world_direction.y = 0.0
	if world_direction.length_squared() > 1.0:
		world_direction = world_direction.normalized()

	velocity.x = world_direction.x * move_speed
	velocity.z = world_direction.z * move_speed

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look(event.relative, mouse_sensitivity)


func _apply_look(delta_pixels: Vector2, sensitivity: float) -> void:
	_yaw = wrapf(_yaw - delta_pixels.x * sensitivity, -PI, PI)
	_pitch = clampf(
		_pitch - delta_pixels.y * sensitivity,
		deg_to_rad(-70.0),
		deg_to_rad(70.0)
	)
	rotation.y = _yaw
	camera.rotation.x = _pitch


func _on_mobile_move_changed(value: Vector2) -> void:
	_mobile_move = value


func _on_mobile_look_delta(value: Vector2) -> void:
	_apply_look(value, touch_sensitivity)


func _on_mobile_action_changed(action: StringName, pressed: bool) -> void:
	if not InputMap.has_action(action):
		return
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _setup_input_map() -> void:
	_bind_key(&"move_forward", KEY_W)
	_bind_key(&"move_forward", KEY_UP)
	_bind_key(&"move_back", KEY_S)
	_bind_key(&"move_back", KEY_DOWN)
	_bind_key(&"move_left", KEY_A)
	_bind_key(&"move_left", KEY_LEFT)
	_bind_key(&"move_right", KEY_D)
	_bind_key(&"move_right", KEY_RIGHT)
	_bind_key(&"reload", KEY_R)
	_bind_key(&"knife", KEY_F)
	_bind_key(&"interact", KEY_E)
	_bind_mouse(&"fire", MOUSE_BUTTON_LEFT)
	_bind_mouse(&"aim", MOUSE_BUTTON_RIGHT)


func _ensure_action(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


func _bind_key(action: StringName, physical_keycode: int) -> void:
	_ensure_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey and existing.physical_keycode == physical_keycode:
			return

	var key_event := InputEventKey.new()
	key_event.physical_keycode = physical_keycode
	InputMap.action_add_event(action, key_event)


func _bind_mouse(action: StringName, button_index: MouseButton) -> void:
	_ensure_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventMouseButton and existing.button_index == button_index:
			return

	var mouse_event := InputEventMouseButton.new()
	mouse_event.button_index = button_index
	InputMap.action_add_event(action, mouse_event)
