extends CharacterBody3D
class_name Re4PlayerController

signal health_changed(current: int, maximum: int)
signal ammo_changed(magazine: int, reserve: int)
signal kills_changed(total: int)
signal player_died

@export var walk_speed: float = 3.8
@export var run_speed: float = 5.6
@export var aim_move_speed: float = 2.4
@export var gravity: float = 22.0
@export var camera_rig_path: NodePath = ^"../CameraRig"
@export var touch_controls_path: NodePath = ^"../HUD/TouchControls"

@export var magazine_capacity: int = 12
@export var starting_reserve_ammo: int = 72
@export var bullet_damage: int = 34
@export var knife_damage: int = 55
@export var fire_interval: float = 0.24
@export var reload_duration: float = 1.15

@export var mouse_sensitivity: float = 0.0022
@export var touch_sensitivity: float = 0.0032
@export var shoulder_offset: float = 0.48
@export var camera_height: float = 1.52
@export var normal_camera_distance: float = 3.7
@export var aim_camera_distance: float = 2.65
@export var normal_fov: float = 70.0
@export var aim_fov: float = 53.0

@onready var camera_rig: Node3D = get_node(camera_rig_path)
@onready var spring_arm: SpringArm3D = camera_rig.get_node("SpringArm3D")
@onready var camera: Camera3D = spring_arm.get_node("Camera3D")
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var left_arm: Node3D = $VisualRoot/LeftArm
@onready var right_arm: Node3D = $VisualRoot/RightArm
@onready var torso: Node3D = $VisualRoot/Torso
@onready var weapon_pivot: Node3D = $VisualRoot/RightArm/WeaponPivot
@onready var muzzle_flash: OmniLight3D = $VisualRoot/RightArm/WeaponPivot/MuzzleFlash

var health: int = 100
var magazine_ammo: int = 12
var reserve_ammo: int = 72
var total_kills: int = 0

var _mobile_move := Vector2.ZERO
var _camera_yaw: float = 0.0
var _camera_pitch: float = -0.08
var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _muzzle_timer: float = 0.0
var _camera_recoil: float = 0.0
var _is_reloading: bool = false
var _action_animation_active: bool = false
var _is_dead: bool = false
var _aiming: bool = false


func _ready() -> void:
	add_to_group("player")
	magazine_ammo = magazine_capacity
	reserve_ammo = starting_reserve_ammo
	_setup_input_map()
	_build_animation_library()
	_camera_yaw = rotation.y
	camera_rig.global_position = global_position + Vector3(0.0, camera_height, 0.0)
	health_changed.emit(health, 100)
	ammo_changed.emit(magazine_ammo, reserve_ammo)
	kills_changed.emit(total_kills)

	var controls := get_node_or_null(touch_controls_path)
	if controls != null:
		controls.connect("move_vector_changed", _on_mobile_move_changed)
		controls.connect("look_delta", _on_mobile_look_delta)
		controls.connect("action_changed", _on_mobile_action_changed)

	animation_player.play(&"idle")


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	_muzzle_timer = maxf(0.0, _muzzle_timer - delta)
	_camera_recoil = move_toward(_camera_recoil, 0.0, delta * 0.7)
	muzzle_flash.visible = _muzzle_timer > 0.0

	_update_reload(delta)
	_aiming = Input.is_action_pressed(&"aim")
	_process_combat_input()
	_update_movement(delta)
	_update_camera(delta)
	_update_animation()


func _process_combat_input() -> void:
	if Input.is_action_just_pressed(&"reload"):
		_start_reload()
	if Input.is_action_just_pressed(&"fire"):
		_fire_weapon()
	if Input.is_action_just_pressed(&"knife"):
		_use_knife()
	if Input.is_action_just_pressed(&"interact"):
		_interact()


func _update_movement(delta: float) -> void:
	var keyboard_vector := Input.get_vector(
		&"move_left",
		&"move_right",
		&"move_forward",
		&"move_back"
	)
	var move_input := _mobile_move if _mobile_move.length() > 0.04 else keyboard_vector
	var camera_forward := -camera_rig.global_basis.z
	var camera_right := camera_rig.global_basis.x
	camera_forward.y = 0.0
	camera_right.y = 0.0
	camera_forward = camera_forward.normalized()
	camera_right = camera_right.normalized()

	var direction := camera_right * move_input.x + camera_forward * -move_input.y
	direction.y = 0.0
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	var moving := direction.length_squared() > 0.001
	var running := Input.is_action_pressed(&"run") and not _aiming and moving
	var speed := aim_move_speed if _aiming else (run_speed if running else walk_speed)

	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if _aiming:
		var look_direction := -camera_rig.global_basis.z
		look_direction.y = 0.0
		if look_direction.length_squared() > 0.001:
			var target_yaw := atan2(-look_direction.x, -look_direction.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, delta * 12.0)
	elif moving:
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, delta * 10.0)

	move_and_slide()


func _update_camera(delta: float) -> void:
	var right := Vector3(cos(_camera_yaw), 0.0, -sin(_camera_yaw))
	var target_position := global_position + Vector3(0.0, camera_height, 0.0) + right * shoulder_offset
	var weight := 1.0 - exp(-delta * 15.0)
	camera_rig.global_position = camera_rig.global_position.lerp(target_position, weight)
	camera_rig.global_rotation = Vector3(_camera_pitch + _camera_recoil, _camera_yaw, 0.0)

	camera.fov = lerpf(camera.fov, aim_fov if _aiming else normal_fov, delta * 9.0)
	spring_arm.spring_length = lerpf(
		spring_arm.spring_length,
		aim_camera_distance if _aiming else normal_camera_distance,
		delta * 9.0
	)


func _update_reload(delta: float) -> void:
	if not _is_reloading:
		return
	_reload_timer -= delta
	if _reload_timer > 0.0:
		return

	var needed := magazine_capacity - magazine_ammo
	var loaded := mini(needed, reserve_ammo)
	magazine_ammo += loaded
	reserve_ammo -= loaded
	_is_reloading = false
	ammo_changed.emit(magazine_ammo, reserve_ammo)


func _fire_weapon() -> void:
	if _is_reloading or _fire_cooldown > 0.0:
		return
	if magazine_ammo <= 0:
		_start_reload()
		return

	magazine_ammo -= 1
	ammo_changed.emit(magazine_ammo, reserve_ammo)
	_fire_cooldown = fire_interval
	_muzzle_timer = 0.065
	_camera_recoil = minf(_camera_recoil + 0.018, 0.045)
	_play_action_animation(&"fire")

	var screen_center := get_viewport().get_visible_rect().size * 0.5
	var ray_origin := camera.project_ray_origin(screen_center)
	var ray_direction := camera.project_ray_normal(screen_center)
	var query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_origin + ray_direction * 90.0
	)
	query.exclude = [get_rid()]
	query.collision_mask = 3
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return

	var target: Variant = hit.get("collider")
	if target != null and target.has_method("take_damage"):
		var defeated: bool = bool(target.call("take_damage", bullet_damage))
		if defeated:
			total_kills += 1
			kills_changed.emit(total_kills)


func _use_knife() -> void:
	if _is_reloading:
		return
	_play_action_animation(&"knife")

	var origin := camera.global_position
	var direction := -camera.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 1.8)
	query.exclude = [get_rid()]
	query.collision_mask = 2
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return

	var target: Variant = hit.get("collider")
	if target != null and target.has_method("take_damage"):
		var defeated: bool = bool(target.call("take_damage", knife_damage))
		if defeated:
			total_kills += 1
			kills_changed.emit(total_kills)


func _start_reload() -> void:
	if _is_reloading or magazine_ammo >= magazine_capacity or reserve_ammo <= 0:
		return
	_is_reloading = true
	_reload_timer = reload_duration
	_play_action_animation(&"reload")


func _interact() -> void:
	var origin := camera.global_position
	var direction := -camera.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 2.4)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var target: Variant = hit.get("collider")
	if target != null and target.has_method("interact"):
		target.interact(self)


func take_damage(amount: int) -> void:
	if _is_dead:
		return
	health = maxi(0, health - amount)
	health_changed.emit(health, 100)
	if health <= 0:
		_is_dead = true
		player_died.emit()


func heal(amount: int) -> void:
	if _is_dead:
		return
	health = mini(100, health + amount)
	health_changed.emit(health, 100)


func _play_action_animation(animation_name: StringName) -> void:
	_action_animation_active = true
	animation_player.play(animation_name, 0.07)


func _update_animation() -> void:
	if _action_animation_active:
		if animation_player.is_playing():
			return
		_action_animation_active = false

	var movement_amount := Vector2(velocity.x, velocity.z).length()
	var next_animation: StringName = &"idle"
	if _aiming and movement_amount > 0.25:
		next_animation = &"aim_walk"
	elif _aiming:
		next_animation = &"aim"
	elif movement_amount > run_speed * 0.78:
		next_animation = &"run"
	elif movement_amount > 0.25:
		next_animation = &"walk"

	if animation_player.current_animation != next_animation:
		animation_player.play(next_animation, 0.16)


func _build_animation_library() -> void:
	var library := AnimationLibrary.new()

	_add_animation(library, &"idle", 1.2, true, [
		{"path": "VisualRoot/Torso:position", "keys": [
			[0.0, Vector3(0.0, 1.03, 0.0)],
			[0.6, Vector3(0.0, 1.055, 0.0)],
			[1.2, Vector3(0.0, 1.03, 0.0)]
		]}
	])
	_add_animation(library, &"walk", 0.72, true, [
		{"path": "VisualRoot/LeftLeg:rotation", "keys": [
			[0.0, Vector3(-0.42, 0.0, 0.0)],
			[0.36, Vector3(0.42, 0.0, 0.0)],
			[0.72, Vector3(-0.42, 0.0, 0.0)]
		]},
		{"path": "VisualRoot/RightLeg:rotation", "keys": [
			[0.0, Vector3(0.42, 0.0, 0.0)],
			[0.36, Vector3(-0.42, 0.0, 0.0)],
			[0.72, Vector3(0.42, 0.0, 0.0)]
		]},
		{"path": "VisualRoot/LeftArm:rotation", "keys": [
			[0.0, Vector3(0.28, 0.0, -0.04)],
			[0.36, Vector3(-0.28, 0.0, -0.04)],
			[0.72, Vector3(0.28, 0.0, -0.04)]
		]},
		{"path": "VisualRoot/RightArm:rotation", "keys": [
			[0.0, Vector3(-0.22, 0.0, 0.04)],
			[0.36, Vector3(0.22, 0.0, 0.04)],
			[0.72, Vector3(-0.22, 0.0, 0.04)]
		]},
		{"path": "VisualRoot/Torso:position", "keys": [
			[0.0, Vector3(0.0, 1.03, 0.0)],
			[0.18, Vector3(0.0, 1.07, 0.0)],
			[0.36, Vector3(0.0, 1.03, 0.0)],
			[0.54, Vector3(0.0, 1.07, 0.0)],
			[0.72, Vector3(0.0, 1.03, 0.0)]
		]}
	])
	_add_animation(library, &"run", 0.48, true, [
		{"path": "VisualRoot/LeftLeg:rotation", "keys": [
			[0.0, Vector3(-0.68, 0.0, 0.0)],
			[0.24, Vector3(0.68, 0.0, 0.0)],
			[0.48, Vector3(-0.68, 0.0, 0.0)]
		]},
		{"path": "VisualRoot/RightLeg:rotation", "keys": [
			[0.0, Vector3(0.68, 0.0, 0.0)],
			[0.24, Vector3(-0.68, 0.0, 0.0)],
			[0.48, Vector3(0.68, 0.0, 0.0)]
		]},
		{"path": "VisualRoot/LeftArm:rotation", "keys": [
			[0.0, Vector3(0.5, 0.0, -0.06)],
			[0.24, Vector3(-0.5, 0.0, -0.06)],
			[0.48, Vector3(0.5, 0.0, -0.06)]
		]},
		{"path": "VisualRoot/RightArm:rotation", "keys": [
			[0.0, Vector3(-0.42, 0.0, 0.06)],
			[0.24, Vector3(0.42, 0.0, 0.06)],
			[0.48, Vector3(-0.42, 0.0, 0.06)]
		]},
		{"path": "VisualRoot/Torso:position", "keys": [
			[0.0, Vector3(0.0, 1.04, 0.0)],
			[0.12, Vector3(0.0, 1.1, 0.0)],
			[0.24, Vector3(0.0, 1.04, 0.0)],
			[0.36, Vector3(0.0, 1.1, 0.0)],
			[0.48, Vector3(0.0, 1.04, 0.0)]
		]}
	])
	_add_animation(library, &"aim", 0.8, true, [
		{"path": "VisualRoot/LeftArm:rotation", "keys": [
			[0.0, Vector3(1.03, 0.0, -0.12)],
			[0.8, Vector3(1.03, 0.0, -0.12)]
		]},
		{"path": "VisualRoot/RightArm:rotation", "keys": [
			[0.0, Vector3(1.03, 0.0, 0.12)],
			[0.8, Vector3(1.03, 0.0, 0.12)]
		]}
	])
	_add_animation(library, &"aim_walk", 0.72, true, [
		{"path": "VisualRoot/LeftArm:rotation", "keys": [
			[0.0, Vector3(1.03, 0.0, -0.12)],
			[0.72, Vector3(1.03, 0.0, -0.12)]
		]},
		{"path": "VisualRoot/RightArm:rotation", "keys": [
			[0.0, Vector3(1.03, 0.0, 0.12)],
			[0.72, Vector3(1.03, 0.0, 0.12)]
		]},
		{"path": "VisualRoot/LeftLeg:rotation", "keys": [
			[0.0, Vector3(-0.24, 0.0, 0.0)],
			[0.36, Vector3(0.24, 0.0, 0.0)],
			[0.72, Vector3(-0.24, 0.0, 0.0)]
		]},
		{"path": "VisualRoot/RightLeg:rotation", "keys": [
			[0.0, Vector3(0.24, 0.0, 0.0)],
			[0.36, Vector3(-0.24, 0.0, 0.0)],
			[0.72, Vector3(0.24, 0.0, 0.0)]
		]},
		{"path": "VisualRoot/Torso:position", "keys": [
			[0.0, Vector3(0.0, 1.03, 0.0)],
			[0.36, Vector3(0.0, 1.045, 0.0)],
			[0.72, Vector3(0.0, 1.03, 0.0)]
		]}
	])
	_add_animation(library, &"fire", 0.2, false, [
		{"path": "VisualRoot/RightArm/WeaponPivot:position", "keys": [
			[0.0, Vector3(0.0, -0.42, -0.12)],
			[0.06, Vector3(0.0, -0.39, 0.015)],
			[0.2, Vector3(0.0, -0.42, -0.12)]
		]},
		{"path": "VisualRoot/RightArm:rotation", "keys": [
			[0.0, Vector3(1.03, 0.0, 0.12)],
			[0.06, Vector3(0.88, 0.0, 0.12)],
			[0.2, Vector3(1.03, 0.0, 0.12)]
		]}
	])
	_add_animation(library, &"reload", 1.15, false, [
		{"path": "VisualRoot/RightArm:rotation", "keys": [
			[0.0, Vector3(1.03, 0.0, 0.12)],
			[0.34, Vector3(0.25, 0.0, 0.25)],
			[0.8, Vector3(0.55, 0.0, 0.18)],
			[1.15, Vector3(1.03, 0.0, 0.12)]
		]},
		{"path": "VisualRoot/RightArm/WeaponPivot:rotation", "keys": [
			[0.0, Vector3.ZERO],
			[0.35, Vector3(-0.7, 0.0, 0.0)],
			[0.8, Vector3(-0.45, 0.0, 0.0)],
			[1.15, Vector3.ZERO]
		]},
		{"path": "VisualRoot/LeftArm:rotation", "keys": [
			[0.0, Vector3(1.03, 0.0, -0.12)],
			[0.35, Vector3(0.45, 0.0, -0.2)],
			[0.8, Vector3(0.6, 0.0, -0.2)],
			[1.15, Vector3(1.03, 0.0, -0.12)]
		]}
	])
	_add_animation(library, &"knife", 0.46, false, [
		{"path": "VisualRoot/RightArm:rotation", "keys": [
			[0.0, Vector3(0.0, 0.0, 0.12)],
			[0.14, Vector3(-0.8, 0.0, 0.12)],
			[0.27, Vector3(1.15, 0.0, 0.12)],
			[0.46, Vector3.ZERO]
		]}
	])

	animation_player.add_animation_library(&"", library)


func _add_animation(
	library: AnimationLibrary,
	animation_name: StringName,
	length: float,
	looped: bool,
	tracks: Array
) -> void:
	var animation := Animation.new()
	animation.length = length
	animation.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	for track_data in tracks:
		var track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(track, NodePath(track_data["path"]))
		animation.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
		for key_data in track_data["keys"]:
			animation.track_insert_key(track, key_data[0], key_data[1])
	library.add_animation(animation_name, animation)


func _on_mobile_move_changed(value: Vector2) -> void:
	_mobile_move = value


func _on_mobile_look_delta(value: Vector2) -> void:
	_camera_yaw -= value.x * touch_sensitivity
	_camera_pitch = clampf(
		_camera_pitch - value.y * touch_sensitivity,
		deg_to_rad(-62.0),
		deg_to_rad(35.0)
	)


func _on_mobile_action_changed(action: StringName, pressed: bool) -> void:
	if not InputMap.has_action(action):
		return
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_camera_yaw -= event.relative.x * mouse_sensitivity
		_camera_pitch = clampf(
			_camera_pitch - event.relative.y * mouse_sensitivity,
			deg_to_rad(-62.0),
			deg_to_rad(35.0)
		)


func _setup_input_map() -> void:
	_bind_key(&"move_forward", KEY_W)
	_bind_key(&"move_forward", KEY_UP)
	_bind_key(&"move_back", KEY_S)
	_bind_key(&"move_back", KEY_DOWN)
	_bind_key(&"move_left", KEY_A)
	_bind_key(&"move_left", KEY_LEFT)
	_bind_key(&"move_right", KEY_D)
	_bind_key(&"move_right", KEY_RIGHT)
	_bind_key(&"run", KEY_SHIFT)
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
