extends Node3D
class_name ZombieWaveManager

signal wave_changed(wave_number: int, wave_size: int)
signal zombie_count_changed(alive: int, waiting: int)

const ZOMBIE_SCENE: PackedScene = preload("res://scenes/enemy.tscn")
const MAX_ACTIVE_ZOMBIES := 8
const FIRST_WAVE_SIZE := 3
const MAX_WAVE_SIZE := 1000000

@export var spawn_interval := 0.72
@export var break_between_waves := 3.0
@export var spawn_radius_min := 17.0
@export var spawn_radius_max := 25.0

var wave_number := 0
var wave_size := 0
var alive_zombies := 0
var waiting_to_spawn := 0
var total_spawned_this_wave := 0

var _spawn_timer := 0.8
var _wave_break_timer := 0.0
var _player: Node3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
    _rng.randomize()
    _player = get_tree().get_first_node_in_group("player") as Node3D
    zombie_count_changed.emit(alive_zombies, waiting_to_spawn)
    _start_next_wave()


func _physics_process(delta: float) -> void:
    if _player == null or not is_instance_valid(_player):
        _player = get_tree().get_first_node_in_group("player") as Node3D
    if _player == null:
        return

    if _wave_break_timer > 0.0:
        _wave_break_timer -= delta
        if _wave_break_timer <= 0.0:
            _start_next_wave()
        return

    if waiting_to_spawn <= 0:
        return

    _spawn_timer -= delta
    if _spawn_timer > 0.0 or alive_zombies >= MAX_ACTIVE_ZOMBIES:
        return

    _spawn_one_zombie()
    _spawn_timer = spawn_interval


func _start_next_wave() -> void:
    wave_number += 1
    if wave_number == 1:
        wave_size = FIRST_WAVE_SIZE
    else:
        wave_size = mini(wave_size * 2, MAX_WAVE_SIZE)

    waiting_to_spawn = wave_size
    total_spawned_this_wave = 0
    _spawn_timer = 0.25
    wave_changed.emit(wave_number, wave_size)
    zombie_count_changed.emit(alive_zombies, waiting_to_spawn)


func _spawn_one_zombie() -> void:
    var zombie := ZOMBIE_SCENE.instantiate() as VillageEnemy
    if zombie == null:
        push_error("Could not instance the zombie scene.")
        return

    zombie.maximum_health = 85 + mini(wave_number - 1, 40) * 12
    zombie.move_speed = minf(1.65 + float(wave_number - 1) * 0.055, 3.7)
    zombie.attack_damage = 9 + mini(wave_number - 1, 30)
    zombie.attack_interval = maxf(0.68, 1.45 - float(wave_number - 1) * 0.012)
    zombie.global_position = _choose_spawn_position()
    zombie.died.connect(_on_zombie_died)
    get_tree().current_scene.add_child(zombie)

    alive_zombies += 1
    waiting_to_spawn -= 1
    total_spawned_this_wave += 1
    zombie_count_changed.emit(alive_zombies, waiting_to_spawn)


func _choose_spawn_position() -> Vector3:
    var player_position := _player.global_position
    var chosen := player_position + Vector3(0.0, 0.0, -spawn_radius_min)
    for attempt in range(12):
        var angle := _rng.randf_range(0.0, TAU)
        var radius := _rng.randf_range(spawn_radius_min, spawn_radius_max)
        var candidate := player_position + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
        candidate.x = clampf(candidate.x, -73.0, 73.0)
        candidate.z = clampf(candidate.z, -52.0, 43.0)

        var ray_start := candidate + Vector3(0.0, 14.0, 0.0)
        var ray_end := candidate - Vector3(0.0, 24.0, 0.0)
        var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
        query.collision_mask = 1
        var hit := get_world_3d().direct_space_state.intersect_ray(query)
        if not hit.is_empty():
            var floor_point: Vector3 = hit.position
            if floor_point.y >= -0.5 and floor_point.y <= 1.2:
                chosen = floor_point + Vector3(0.0, 0.08, 0.0)
                break
        chosen = candidate + Vector3(0.0, 0.08, 0.0)

    return chosen


func _on_zombie_died(_world_position: Vector3) -> void:
    alive_zombies = maxi(0, alive_zombies - 1)
    zombie_count_changed.emit(alive_zombies, waiting_to_spawn)
    if alive_zombies == 0 and waiting_to_spawn == 0:
        _wave_break_timer = break_between_waves
