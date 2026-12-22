extends CharacterBody3D
class_name VillageEnemy

signal died(world_position: Vector3)

@export var maximum_health: int = 85
@export var move_speed: float = 1.65
@export var attack_range: float = 1.55
@export var attack_damage: int = 9
@export var attack_interval: float = 1.45
@export var gravity: float = 22.0
@export var headshot_multiplier: float = 2.0

var health: int = 85
var _player: Node3D
var _attack_cooldown := 0.0
var _attack_windup := 0.0
var _attack_pending := false
var _clock := 0.0
var _dead := false
var _death_timer := 2.4
var _knockback_velocity := Vector3.ZERO
var _hit_flash_timer := 0.0
var _memory_timer := 0.0
var _last_known_position := Vector3.ZERO
var _left_arm: MeshInstance3D
var _right_arm: MeshInstance3D
var _rng := RandomNumberGenerator.new()

@onready var visual: Node3D = $VisualRoot
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var head_hitbox: Area3D = $HeadHitbox
@onready var body_hitbox: Area3D = $BodyHitbox


func _ready() -> void:
    health = maximum_health
    add_to_group("enemies")
    _rng.randomize()
    _player = get_tree().get_first_node_in_group("player") as Node3D
    _build_zombie_details()


func _physics_process(delta: float) -> void:
    if _dead:
        _death_timer -= delta
        if _death_timer <= 0.0:
            queue_free()
        return

    _clock += delta
    _attack_cooldown = maxf(0.0, _attack_cooldown - delta)
    _hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)

    if _player == null or not is_instance_valid(_player):
        _player = get_tree().get_first_node_in_group("player") as Node3D

    _update_ai(delta)
    _apply_movement(delta)
    _animate_zombie(delta)


func _update_ai(delta: float) -> void:
    if _player == null:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 3.0)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 3.0)
        return

    var player_position := _player.global_position
    var to_player := player_position - global_position
    to_player.y = 0.0
    var distance := to_player.length()
    var can_see := _has_line_of_sight()

    if can_see:
        _last_known_position = player_position
        _memory_timer = 3.0
    else:
        _memory_timer = maxf(0.0, _memory_timer - delta)

    if can_see and distance <= attack_range:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 6.0)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 6.0)
        _face_direction(to_player, delta)

        if _attack_pending:
            _attack_windup -= delta
            if _attack_windup <= 0.0:
                _attack_pending = false
                if is_instance_valid(_player):
                    var current_distance := global_position.distance_to(_player.global_position)
                    if current_distance <= attack_range + 0.35 and _has_line_of_sight() and _player.has_method("take_damage"):
                        _player.call("take_damage", attack_damage)
                _attack_cooldown = attack_interval
        elif _attack_cooldown <= 0.0:
            _attack_pending = true
            _attack_windup = 0.48
        return

    if _attack_pending:
        _attack_pending = false
        _attack_windup = 0.0

    var target_position := _last_known_position if _memory_timer > 0.0 else player_position
    var desired := target_position - global_position
    desired.y = 0.0
    if desired.length_squared() < 0.25:
        desired = Vector3.ZERO
    else:
        desired = desired.normalized()
        desired = _avoid_obstacles(desired)

    # A close zombie alternates between approaching and circling the player.
    if can_see and distance < 5.0 and distance > attack_range + 0.25:
        var side := Vector3(-desired.z, 0.0, desired.x)
        desired = (desired + side * sin(_clock * 0.85 + float(get_instance_id() % 17)) * 0.24).normalized()

    velocity.x = desired.x * move_speed
    velocity.z = desired.z * move_speed
    if desired.length_squared() > 0.01:
        _face_direction(desired, delta)


func _has_line_of_sight() -> bool:
    if _player == null or not is_instance_valid(_player):
        return false
    var origin := global_position + Vector3(0.0, 1.15, 0.0)
    var target := _player.global_position + Vector3(0.0, 1.05, 0.0)
    var query := PhysicsRayQueryParameters3D.create(origin, target)
    query.collision_mask = 1
    query.exclude = [get_rid()]
    query.collide_with_areas = false
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    return hit.is_empty()


func _ray_is_clear(direction: Vector3, distance: float) -> bool:
    var origin := global_position + Vector3(0.0, 0.9, 0.0)
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction.normalized() * distance)
    query.collision_mask = 1
    query.exclude = [get_rid()]
    return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _avoid_obstacles(direction: Vector3) -> Vector3:
    if _ray_is_clear(direction, 2.2):
        return direction

    var left := direction.rotated(Vector3.UP, 0.88)
    var right := direction.rotated(Vector3.UP, -0.88)
    var left_clear := _ray_is_clear(left, 2.8)
    var right_clear := _ray_is_clear(right, 2.8)

    if left_clear and right_clear:
        return left if _rng.randf() > 0.5 else right
    if left_clear:
        return left
    if right_clear:
        return right

    var wide_left := direction.rotated(Vector3.UP, 1.45)
    var wide_right := direction.rotated(Vector3.UP, -1.45)
    if _ray_is_clear(wide_left, 2.4):
        return wide_left
    if _ray_is_clear(wide_right, 2.4):
        return wide_right
    return -direction


func _face_direction(direction: Vector3, delta: float) -> void:
    var flat := direction
    flat.y = 0.0
    if flat.length_squared() < 0.001:
        return
    var target_yaw := atan2(-flat.x, -flat.z)
    rotation.y = lerp_angle(rotation.y, target_yaw, delta * 5.5)


func _apply_movement(delta: float) -> void:
    velocity.x += _knockback_velocity.x
    velocity.z += _knockback_velocity.z
    _knockback_velocity.x = move_toward(_knockback_velocity.x, 0.0, delta * 8.0)
    _knockback_velocity.z = move_toward(_knockback_velocity.z, 0.0, delta * 8.0)

    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0
    if _knockback_velocity.y > 0.0:
        velocity.y = maxf(velocity.y, _knockback_velocity.y)
        _knockback_velocity.y = move_toward(_knockback_velocity.y, 0.0, delta * 9.0)

    move_and_slide()


func _animate_zombie(delta: float) -> void:
    var moving := Vector2(velocity.x, velocity.z).length() > 0.2
    var stride := sin(_clock * (6.5 if moving else 2.2))
    visual.position.y = lerpf(visual.position.y, 0.025 + absf(stride) * (0.045 if moving else 0.012), delta * 9.0)
    visual.rotation.z = lerpf(visual.rotation.z, stride * (0.055 if moving else 0.025), delta * 7.0)
    if _left_arm != null:
        _left_arm.rotation.x = -0.35 + stride * (0.32 if moving else 0.07) + (0.35 if _attack_pending else 0.0)
    if _right_arm != null:
        _right_arm.rotation.x = -0.35 - stride * (0.32 if moving else 0.07) + (0.35 if _attack_pending else 0.0)
    visual.modulate = Color(1.0, 0.48, 0.42, 1.0) if _hit_flash_timer > 0.0 else Color.WHITE
    visual.scale = visual.scale.lerp(Vector3.ONE * (1.04 if _hit_flash_timer > 0.0 else 1.0), delta * 12.0)


func _build_zombie_details() -> void:
    var skin := StandardMaterial3D.new()
    skin.albedo_color = Color(0.31, 0.39, 0.31, 1.0)
    skin.roughness = 1.0
    var cloth := StandardMaterial3D.new()
    cloth.albedo_color = Color(0.16, 0.19, 0.17, 1.0)
    cloth.roughness = 1.0
    var eye_material := StandardMaterial3D.new()
    eye_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    eye_material.albedo_color = Color(0.8, 0.025, 0.012, 1.0)
    eye_material.emission_enabled = true
    eye_material.emission = Color(0.55, 0.008, 0.003, 1.0)

    var head := visual.get_node_or_null("Head") as MeshInstance3D
    if head != null:
        head.material_override = skin

    _left_arm = _add_capsule("LeftArm", Vector3(0.13, 0.57, 0.15), Vector3(-0.34, 1.05, -0.03), cloth)
    _right_arm = _add_capsule("RightArm", Vector3(0.13, 0.57, 0.15), Vector3(0.34, 1.05, -0.03), cloth)
    _left_arm.rotation.z = -0.42
    _right_arm.rotation.z = 0.42

    _add_sphere("LeftEye", 0.035, Vector3(-0.075, 1.51, -0.17), eye_material)
    _add_sphere("RightEye", 0.035, Vector3(0.075, 1.51, -0.17), eye_material)


func _add_capsule(node_name: String, dimensions: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := CapsuleMesh.new()
    mesh.radius = dimensions.x
    mesh.height = dimensions.y
    instance.mesh = mesh
    instance.position = position
    instance.material_override = material
    visual.add_child(instance)
    return instance


func _add_sphere(node_name: String, radius: float, position: Vector3, material: Material) -> void:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    instance.mesh = mesh
    instance.position = position
    instance.material_override = material
    visual.add_child(instance)


func take_damage(amount: int, region: StringName = &"body", impulse: Vector3 = Vector3.ZERO) -> bool:
    if _dead:
        return false

    var applied_damage := amount
    if region == &"head":
        applied_damage = maxi(amount, ceili(float(amount) * headshot_multiplier))
    health = maxi(0, health - applied_damage)
    _knockback_velocity += impulse
    _hit_flash_timer = 0.16

    if health <= 0:
        _begin_death()
        return true
    return false


func _begin_death() -> void:
    if _dead:
        return
    _dead = true
    velocity = Vector3.ZERO
    _knockback_velocity = Vector3.ZERO
    died.emit(global_position + Vector3(0.0, 1.7, 0.0))
    body_collision.set_deferred("disabled", true)
    head_hitbox.set_deferred("monitorable", false)
    body_hitbox.set_deferred("monitorable", false)
    collision_layer = 0
    collision_mask = 0

    var fall := create_tween()
    fall.set_parallel(true)
    fall.set_trans(Tween.TRANS_QUAD)
    fall.set_ease(Tween.EASE_IN)
    fall.tween_property(visual, "rotation:x", -1.38, 0.5)
    fall.tween_property(visual, "position:y", 0.18, 0.5)
    fall.tween_property(visual, "scale", Vector3(1.0, 0.88, 1.0), 0.5)
