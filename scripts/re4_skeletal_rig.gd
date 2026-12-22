extends Node3D
class_name Re4SkeletalRig

const LEON_MODEL_PATH := "res://models/pc_computer_-_resident_evil_4_-_leon_coat.glb"

var skeleton: Skeleton3D
var muzzle_flash: OmniLight3D
var pistol_root: Node3D
var knife_root: Node3D
var visual_motion: Node3D
var weapon_socket: Node3D

var _phase: float = 0.0
var _action_name: StringName = &""
var _action_remaining: float = 0.0


func _ready() -> void:
    _load_leon_model()
    _build_weapon_attachments()


func _load_leon_model() -> void:
    var resource := load(LEON_MODEL_PATH)
    if not resource is PackedScene:
        push_error("Leon model could not be loaded as a PackedScene: " + LEON_MODEL_PATH)
        return

    visual_motion = Node3D.new()
    visual_motion.name = "LeonMotionRoot"
    add_child(visual_motion)

    var axis_correction := Node3D.new()
    axis_correction.name = "LeonModelAxisCorrection"
    axis_correction.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
    axis_correction.scale = Vector3.ONE * 0.1
    visual_motion.add_child(axis_correction)

    var leon_instance := (resource as PackedScene).instantiate()
    leon_instance.name = "LeonCoatModel"
    axis_correction.add_child(leon_instance)


func set_muzzle_flash_active(active: bool) -> void:
    if muzzle_flash != null:
        muzzle_flash.visible = active


func trigger_action(action_name: StringName) -> void:
    _action_name = action_name
    match action_name:
        &"fire":
            _action_remaining = 0.19
        &"reload":
            _action_remaining = 1.12
        &"knife":
            _action_remaining = 0.48
        _:
            _action_remaining = 0.2

    if knife_root != null:
        knife_root.visible = action_name == &"knife"
    if pistol_root != null:
        pistol_root.visible = action_name != &"knife"


func set_motion_state(state: StringName, delta: float) -> void:
    if visual_motion == null:
        return

    var is_running := state == &"run"
    var is_moving := state == &"walk" or is_running or state == &"aim_walk"
    _phase += delta * (11.0 if is_running else 7.0)

    var bob_amount := 0.018 if is_running else (0.009 if is_moving else 0.003)
    visual_motion.position.y = 0.012 + absf(sin(_phase * 2.0)) * bob_amount
    visual_motion.rotation.z = sin(_phase) * (0.025 if is_moving else 0.006)
    visual_motion.rotation.x = -0.025 if is_running else (0.0 if not is_moving else -0.008)

    if _action_remaining > 0.0:
        _action_remaining = maxf(0.0, _action_remaining - delta)
        if _action_remaining <= 0.0:
            _action_name = &""
            if knife_root != null:
                knife_root.visible = false
            if pistol_root != null:
                pistol_root.visible = true


func _build_weapon_attachments() -> void:
    var weapon_material := StandardMaterial3D.new()
    weapon_material.albedo_color = Color(0.045, 0.055, 0.065, 1.0)
    weapon_material.metallic = 0.62
    weapon_material.roughness = 0.38

    var blade_material := StandardMaterial3D.new()
    blade_material.albedo_color = Color(0.58, 0.64, 0.68, 1.0)
    blade_material.metallic = 0.82
    blade_material.roughness = 0.26

    weapon_socket = Node3D.new()
    weapon_socket.name = "RightHandWeaponSocket"
    weapon_socket.position = Vector3(0.78, 1.18, -0.02)
    add_child(weapon_socket)

    pistol_root = Node3D.new()
    pistol_root.name = "Pistol"
    weapon_socket.add_child(pistol_root)
    _add_box(pistol_root, "PistolSlide", Vector3(0.105, 0.09, 0.25), Vector3(0.0, 0.005, -0.105), weapon_material)
    _add_box(pistol_root, "PistolGrip", Vector3(0.075, 0.15, 0.09), Vector3(0.0, -0.09, -0.035), weapon_material)
    _add_box(pistol_root, "PistolBarrel", Vector3(0.055, 0.055, 0.19), Vector3(0.0, 0.005, -0.31), weapon_material)

    muzzle_flash = OmniLight3D.new()
    muzzle_flash.name = "MuzzleFlash"
    muzzle_flash.visible = false
    muzzle_flash.position = Vector3(0.0, 0.0, -0.415)
    muzzle_flash.light_color = Color(1.0, 0.68, 0.3, 1.0)
    muzzle_flash.light_energy = 2.0
    muzzle_flash.omni_range = 2.2
    muzzle_flash.shadow_enabled = false
    pistol_root.add_child(muzzle_flash)

    knife_root = Node3D.new()
    knife_root.name = "Knife"
    knife_root.visible = false
    weapon_socket.add_child(knife_root)
    _add_box(knife_root, "KnifeBlade", Vector3(0.035, 0.035, 0.31), Vector3(0.0, 0.0, -0.19), blade_material)
    _add_box(knife_root, "KnifeHandle", Vector3(0.065, 0.07, 0.12), Vector3(0.0, -0.005, 0.015), weapon_material)


func _add_box(parent: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> void:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = size
    instance.mesh = mesh
    instance.position = position
    instance.material_override = material
    parent.add_child(instance)
