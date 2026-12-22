extends CharacterBody3D
class_name VillageEnemy

@export var maximum_health: int = 75
@export var move_speed: float = 1.55
@export var attack_range: float = 1.35
@export var attack_damage: int = 8
@export var attack_interval: float = 1.35
@export var gravity: float = 22.0
@export var headshot_multiplier: float = 2.0

var health: int = 75
var _player: Node3D
var _attack_timer: float = 0.0
var _clock: float = 0.0
var _dead: bool = false
var _death_timer: float = 2.4
var _knockback_velocity: Vector3 = Vector3.ZERO
var _hit_flash_timer: float = 0.0

@onready var visual: Node3D = $VisualRoot
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var head_hitbox: Area3D = $HeadHitbox
@onready var body_hitbox: Area3D = $BodyHitbox


func _ready() -> void:
    health = maximum_health
    add_to_group("enemies")
    _player = get_tree().get_first_node_in_group("player") as Node3D


func _physics_process(delta: float) -> void:
    if _dead:
        _death_timer -= delta
        if _death_timer <= 0.0:
            queue_free()
        return

    _clock += delta
    _attack_timer = maxf(0.0, _attack_timer - delta)
    _hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
    if _player == null or not is_instance_valid(_player):
        _player = get_tree().get_first_node_in_group("player") as Node3D

    var direction := Vector3.ZERO
    if _player != null:
        direction = _player.global_position - global_position
        direction.y = 0.0

    if direction.length() > attack_range:
        direction = direction.normalized()
        velocity.x = direction.x * move_speed
        velocity.z = direction.z * move_speed
        rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 4.5)
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
        if _player != null and _attack_timer <= 0.0 and _player.has_method("take_damage"):
            _player.call("take_damage", attack_damage)
            _attack_timer = attack_interval

    velocity.x += _knockback_velocity.x
    velocity.z += _knockback_velocity.z
    _knockback_velocity.x = move_toward(_knockback_velocity.x, 0.0, delta * 7.0)
    _knockback_velocity.z = move_toward(_knockback_velocity.z, 0.0, delta * 7.0)

    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0
    if _knockback_velocity.y > 0.0:
        velocity.y = maxf(velocity.y, _knockback_velocity.y)
        _knockback_velocity.y = move_toward(_knockback_velocity.y, 0.0, delta * 9.0)

    move_and_slide()
    visual.position.y = lerpf(visual.position.y, 0.035 + absf(sin(_clock * 4.0)) * 0.035, delta * 8.0)
    var hit_scale := 1.07 if _hit_flash_timer > 0.0 else 1.0
    visual.scale = visual.scale.lerp(Vector3.ONE * hit_scale, delta * 12.0)


func take_damage(amount: int, region: StringName = &"body", impulse: Vector3 = Vector3.ZERO) -> bool:
    if _dead:
        return false

    var applied_damage := amount
    if region == &"head":
        applied_damage = maxi(amount, ceili(float(amount) * headshot_multiplier))
    health = maxi(0, health - applied_damage)
    _knockback_velocity += impulse
    _hit_flash_timer = 0.12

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
