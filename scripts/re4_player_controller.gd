extends CharacterBody3D
class_name Re4PlayerController

signal health_changed(current: int, maximum: int)
signal ammo_changed(magazine: int, reserve: int)
signal kills_changed(total: int)
signal player_died
signal aiming_changed(active: bool)
signal score_changed(total: int)

@export var walk_speed: float = 3.8
@export var run_speed: float = 5.6
@export var aim_move_speed: float = 2.35
@export var gravity: float = 22.0

@export var camera_rig_path: NodePath = ^"../CameraRig"
@export var touch_controls_path: NodePath = ^"../HUD/TouchControls"

@export var magazine_capacity: int = 12
@export var starting_reserve_ammo: int = 72
@export var bullet_damage: int = 34
@export var knife_damage: int = 55
@export var fire_interval: float = 0.24
@export var reload_duration: float = 1.12

@export var mouse_sensitivity: float = 0.0022
@export var touch_sensitivity: float = 0.0032
@export var shoulder_offset: float = 0.5
@export var camera_height: float = 1.52
@export var normal_camera_distance: float = 3.7
@export var aim_camera_distance: float = 2.55
@export var normal_fov: float = 70.0
@export var aim_fov: float = 52.0

@onready var camera_rig: Node3D = get_node(camera_rig_path)
@onready var spring_arm: SpringArm3D = camera_rig.get_node("SpringArm3D")
@onready var camera: Camera3D = spring_arm.get_node("Camera3D")
@onready var rig: Re4SkeletalRig = $Rig
@onready var crosshair: AimCrosshair = get_node_or_null("../HUD/Crosshair")

var health: int = 100
var magazine_ammo: int = 12
var reserve_ammo: int = 72
var total_kills: int = 0
var score: int = 0

var _laser_beam: MeshInstance3D
var _laser_dot: MeshInstance3D

var _mobile_move := Vector2.ZERO
var _camera_yaw: float = 0.0
var _camera_pitch: float = -0.08
var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _muzzle_timer: float = 0.0
var _camera_recoil: float = 0.0
var _is_reloading: bool = false
var _is_dead: bool = false
var _aiming: bool = false


func _ready() -> void:
    add_to_group("player")
    magazine_ammo = magazine_capacity
    reserve_ammo = starting_reserve_ammo
    _setup_input_map()
    _create_laser_sight()
    _camera_yaw = rotation.y
    camera_rig.global_position = global_position + Vector3(0.0, camera_height, 0.0)
    health_changed.emit(health, 100)
    ammo_changed.emit(magazine_ammo, reserve_ammo)
    kills_changed.emit(total_kills)
    score_changed.emit(score)
    if crosshair != null:
        crosshair.set_aiming(false)

    var controls := get_node_or_null(touch_controls_path)
    if controls != null:
        controls.connect("move_vector_changed", _on_mobile_move_changed)
        controls.connect("look_delta", _on_mobile_look_delta)
        controls.connect("action_changed", _on_mobile_action_changed)


func _physics_process(delta: float) -> void:
    if _is_dead:
        return

    _fire_cooldown = maxf(0.0, _fire_cooldown - delta)
    _muzzle_timer = maxf(0.0, _muzzle_timer - delta)
    _camera_recoil = move_toward(_camera_recoil, 0.0, delta * 0.7)
    rig.set_muzzle_flash_active(_muzzle_timer > 0.0)

    _update_reload(delta)
    var next_aiming := Input.is_action_pressed(&"aim")
    if next_aiming != _aiming:
        _aiming = next_aiming
        aiming_changed.emit(_aiming)
        if crosshair != null:
            crosshair.set_aiming(_aiming)

    _process_combat_input()
    _update_movement(delta)
    _update_camera(delta)
    _update_animation(delta)
    _update_laser_sight()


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

    camera.fov = lerpf(camera.fov, aim_fov if _aiming else normal_fov, 1.0 - exp(-delta * 10.0))
    spring_arm.spring_length = lerpf(
        spring_arm.spring_length,
        aim_camera_distance if _aiming else normal_camera_distance,
        1.0 - exp(-delta * 10.0)
    )


func _update_animation(delta: float) -> void:
    var movement_amount := Vector2(velocity.x, velocity.z).length()
    var state: StringName = &"idle"
    if _aiming and movement_amount > 0.25:
        state = &"aim_walk"
    elif _aiming:
        state = &"aim"
    elif Input.is_action_pressed(&"run") and movement_amount > walk_speed + 0.5:
        state = &"run"
    elif movement_amount > 0.25:
        state = &"walk"
    rig.set_motion_state(state, delta)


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
    rig.trigger_action(&"fire")

    var screen_center := get_viewport().get_visible_rect().size * 0.5
    var ray_origin := camera.project_ray_origin(screen_center)
    var ray_direction := camera.project_ray_normal(screen_center)
    var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_direction * 90.0)
    query.exclude = [get_rid()]
    query.collision_mask = 5
    query.collide_with_areas = true
    query.collide_with_bodies = true
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return

    var collider := hit.get("collider") as Node
    var enemy := _resolve_enemy(collider)
    if enemy == null:
        return

    var is_headshot := collider != null and collider.is_in_group("enemy_head_hitbox")
    var region: StringName = &"head" if is_headshot else &"body"
    var knockback := ray_direction.normalized() * (3.4 if is_headshot else 2.2)
    knockback.y += 1.1 if is_headshot else 0.65
    var defeated := bool(enemy.call("take_damage", bullet_damage, region, knockback))
    if defeated:
        total_kills += 1
        kills_changed.emit(total_kills)
        _award_kill_score(150 if is_headshot else 100, enemy.global_position + Vector3(0.0, 1.8, 0.0))


func _use_knife() -> void:
    if _is_reloading:
        return
    rig.trigger_action(&"knife")

    var origin := camera.global_position
    var direction := -camera.global_basis.z
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 2.1)
    query.exclude = [get_rid()]
    query.collision_mask = 4
    query.collide_with_areas = true
    query.collide_with_bodies = false
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return

    var collider := hit.get("collider") as Node
    var enemy := _resolve_enemy(collider)
    if enemy == null:
        return
    var is_headshot := collider != null and collider.is_in_group("enemy_head_hitbox")
    var region: StringName = &"head" if is_headshot else &"body"
    var knockback := direction.normalized() * 2.8 + Vector3(0.0, 0.45, 0.0)
    var defeated := bool(enemy.call("take_damage", knife_damage, region, knockback))
    if defeated:
        total_kills += 1
        kills_changed.emit(total_kills)
        _award_kill_score(120 if is_headshot else 100, enemy.global_position + Vector3(0.0, 1.8, 0.0))


func _resolve_enemy(collider: Node) -> Node:
    if collider == null:
        return null
    if collider.is_in_group("enemies"):
        return collider
    var parent := collider.get_parent()
    if parent != null and parent.is_in_group("enemies"):
        return parent
    return null


func _award_kill_score(points: int, world_position: Vector3) -> void:
    score += points
    score_changed.emit(score)
    _show_score_popup(points, world_position)


func _show_score_popup(points: int, world_position: Vector3) -> void:
    var popup := Label3D.new()
    popup.name = "KillScorePopup"
    popup.text = "+%d" % points
    popup.font_size = 42
    popup.pixel_size = 0.004
    popup.outline_size = 8
    popup.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    popup.no_depth_test = true
    popup.modulate = Color(1.0, 0.84, 0.18, 1.0)
    get_tree().current_scene.add_child(popup)
    popup.global_position = world_position

    var tween := create_tween().set_parallel(true)
    tween.tween_property(popup, "global_position", world_position + Vector3(0.0, 1.25, 0.0), 0.95)
    tween.tween_property(popup, "modulate:a", 0.0, 0.95)
    tween.chain().tween_callback(popup.queue_free)


func _create_laser_sight() -> void:
    var laser_material := StandardMaterial3D.new()
    laser_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    laser_material.albedo_color = Color(1.0, 0.015, 0.008, 1.0)
    laser_material.emission_enabled = true
    laser_material.emission = Color(1.0, 0.005, 0.002, 1.0)
    laser_material.emission_energy_multiplier = 2.2

    var beam_mesh := CylinderMesh.new()
    beam_mesh.top_radius = 0.008
    beam_mesh.bottom_radius = 0.008
    beam_mesh.height = 1.0
    beam_mesh.radial_segments = 6
    _laser_beam = MeshInstance3D.new()
    _laser_beam.name = "RedAimLaser"
    _laser_beam.mesh = beam_mesh
    _laser_beam.material_override = laser_material
    _laser_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _laser_beam.top_level = true
    _laser_beam.visible = false
    add_child(_laser_beam)

    var dot_mesh := SphereMesh.new()
    dot_mesh.radius = 0.045
    dot_mesh.height = 0.09
    _laser_dot = MeshInstance3D.new()
    _laser_dot.name = "LaserImpactDot"
    _laser_dot.mesh = dot_mesh
    _laser_dot.material_override = laser_material
    _laser_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _laser_dot.top_level = true
    _laser_dot.visible = false
    add_child(_laser_dot)


func _update_laser_sight() -> void:
    if _laser_beam == null or _laser_dot == null:
        return
    if not _aiming:
        _laser_beam.visible = false
        _laser_dot.visible = false
        return

    var origin := camera.global_position
    var direction := -camera.global_basis.z.normalized()
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 65.0)
    query.exclude = [get_rid()]
    query.collision_mask = 7
    query.collide_with_areas = true
    query.collide_with_bodies = true

    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    var endpoint: Vector3 = hit.position if not hit.is_empty() else origin + direction * 65.0
    var beam_direction := endpoint - origin
    var beam_length := maxf(beam_direction.length(), 0.05)

    _laser_beam.visible = true
    _laser_beam.global_position = (origin + endpoint) * 0.5
    _laser_beam.quaternion = Quaternion(Vector3.UP, beam_direction.normalized())
    _laser_beam.scale = Vector3(1.0, beam_length, 1.0)

    _laser_dot.visible = not hit.is_empty()
    _laser_dot.global_position = endpoint


func _start_reload() -> void:
    if _is_reloading or magazine_ammo >= magazine_capacity or reserve_ammo <= 0:
        return
    _is_reloading = true
    _reload_timer = reload_duration
    rig.trigger_action(&"reload")


func _interact() -> void:
    var origin := camera.global_position
    var direction := -camera.global_basis.z
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 2.4)
    query.exclude = [get_rid()]
    query.collision_mask = 1
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return
    var target := hit.get("collider") as Node
    if target != null and target.has_method("interact"):
        target.call("interact", self)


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


func _on_mobile_move_changed(value: Vector2) -> void:
    _mobile_move = value


func _on_mobile_look_delta(value: Vector2) -> void:
    _camera_yaw -= value.x * touch_sensitivity
    _camera_pitch = clampf(
        _camera_pitch - value.y * touch_sensitivity,
        deg_to_rad(-65.0),
        deg_to_rad(32.0)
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
            deg_to_rad(-65.0),
            deg_to_rad(32.0)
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


func _bind_key(action: StringName, physical_keycode: Key) -> void:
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
