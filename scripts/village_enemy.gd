extends CharacterBody3D
class_name VillageEnemy

@export var maximum_health: int = 75
@export var move_speed: float = 1.55
@export var attack_range: float = 1.35
@export var attack_damage: int = 8
@export var attack_interval: float = 1.35
@export var gravity: float = 22.0

var health: int = 75
var _player: Node3D
var _attack_timer: float = 0.0
var _clock: float = 0.0
var _dead: bool = false

@onready var visual: Node3D = $VisualRoot


func _ready() -> void:
	health = maximum_health
	add_to_group("enemies")
	_player = get_tree().get_first_node_in_group("player") as Node3D


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_clock += delta
	_attack_timer = maxf(0.0, _attack_timer - delta)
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
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), delta * 4.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
		if _player != null and _attack_timer <= 0.0 and _player.has_method("take_damage"):
			_player.call("take_damage", attack_damage)
			_attack_timer = attack_interval

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()
	visual.position.y = 0.035 + absf(sin(_clock * 4.0)) * 0.035


func take_damage(amount: int) -> bool:
	if _dead:
		return false
	health = maxi(0, health - amount)
	if health <= 0:
		_dead = true
		queue_free()
		return true
	return false
