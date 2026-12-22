extends Node3D
class_name Re4SkeletalRig

const LEON_MODEL_PATH := "res://models/pc_computer_-_resident_evil_4_-_leon_coat.glb"
const CHARACTER_HEIGHT := 1.78

var visual_motion: Node3D
var weapon_socket: Node3D
var pistol_root: Node3D
var knife_root: Node3D
var muzzle_flash: OmniLight3D

var _phase := 0.0
var _action_name: StringName = &""
var _action_duration := 0.0
var _action_remaining := 0.0
var _base_weapon_position := Vector3(0.34, 1.20, -0.22)
var _base_weapon_rotation := Vector3(-0.08, 0.04, 0.0)


func _ready() -> void:
    _load_leon_model()
    _build_weapon_attachments()


func _load_leon_model() -> void:
    var resource := load(LEON_MODEL_PATH)
    if not resource is PackedScene:
        push_error("Leon model could not be loaded: " + LEON_MODEL_PATH)
        return

    var leon_instance := (resource as PackedScene).instantiate()
    leon_instance.name = "LeonCoatModel"

    var source_bounds := _measure_bounds(leon_instance, Transform3D.IDENTITY)
    var source_size := source_bounds.size
    var correction := Basis.IDENTITY

    # Some GLB exporters keep Z-up coordinates inside the scene, while
    # others already convert the model to Godot's Y-up convention.
    var z_axis_starts_at_feet := source_bounds.position.z > -source_size.z * 0.15
    var x_axis_starts_at_feet := source_bounds.position.x > -source_size.x * 0.15
    if source_size.z > source_size.y * 1.6 and z_axis_starts_at_feet:
        correction = Basis(Vector3.RIGHT, deg_to_rad(-90.0))
    elif source_size.x > source_size.y * 1.6 and x_axis_starts_at_feet and source_size.x > source_size.z * 0.8:
        correction = Basis(Vector3.BACK, deg_to_rad(90.0))

    var corrected_bounds := _measure_bounds(leon_instance, Transform3D(correction, Vector3.ZERO))
    var model_height := maxf(corrected_bounds.size.y, 0.01)
    var model_scale := CHARACTER_HEIGHT / model_height
    var model_center_x := (corrected_bounds.position.x + corrected_bounds.end.x) * 0.5
    var model_center_z := (corrected_bounds.position.z + corrected_bounds.end.z) * 0.5

    visual_motion = Node3D.new()
    visual_motion.name = "LeonMotionRoot"
    add_child(visual_motion)

    var model_root := Node3D.new()
    model_root.name = "LeonUprightModel"
    model_root.basis = correction.scaled(Vector3.ONE * model_scale)
    model_root.position = Vector3(
        -model_center_x * model_scale,
        -corrected_bounds.position.y * model_scale,
        -model_center_z * model_scale
    )
    visual_motion.add_child(model_root)
    model_root.add_child(leon_instance)


func _measure_bounds(root: Node, initial_transform: Transform3D) -> AABB:
    var state := {"valid": false, "minimum": Vector3.ZERO, "maximum": Vector3.ZERO}
    _collect_bounds(root, initial_transform, state)
    if not state.valid:
        return AABB(Vector3.ZERO, Vector3(1.0, CHARACTER_HEIGHT, 1.0))
    return AABB(state.minimum, state.maximum - state.minimum)


func _collect_bounds(node: Node, parent_transform: Transform3D, state: Dictionary) -> void:
    var current_transform := parent_transform
    if node is Node3D:
        current_transform = parent_transform * (node as Node3D).transform

    if node is MeshInstance3D:
        var mesh_instance := node as MeshInstance3D
        if mesh_instance.mesh != null:
            var bounds := mesh_instance.get_aabb()
            for corner_index in range(8):
                var corner := bounds.position + Vector3(
                    bounds.size.x if (corner_index & 1) != 0 else 0.0,
                    bounds.size.y if (corner_index & 2) != 0 else 0.0,
                    bounds.size.z if (corner_index & 4) != 0 else 0.0
                )
                var point := current_transform * corner
                if not state.valid:
                    state.minimum = point
                    state.maximum = point
                    state.valid = true
                else:
                    state.minimum = state.minimum.min(point)
                    state.maximum = state.maximum.max(point)

    for child in node.get_children():
        _collect_bounds(child, current_transform, state)


func trigger_action(action_name: StringName) -> void:
    _action_name = action_name
    match action_name:
        &"fire":
            _action_duration = 0.22
        &"reload":
            _action_duration = 1.05
        &"knife":
            _action_duration = 0.5
        _:
            _action_duration = 0.2
    _action_remaining = _action_duration

    if knife_root != null:
        knife_root.visible = action_name == &"knife"
    if pistol_root != null:
        pistol_root.visible = action_name != &"knife"


func set_muzzle_flash_active(active: bool) -> void:
    if muzzle_flash != null:
        muzzle_flash.visible = active


func set_motion_state(state: StringName, delta: float) -> void:
    if visual_motion == null:
        return

    var moving := state == &"walk" or state == &"run" or state == &"aim_walk"
    var running := state == &"run"
    var stride_speed := 11.5 if running else 7.2
    _phase += delta * stride_speed

    var bob := absf(sin(_phase * 2.0)) * (0.035 if running else (0.018 if moving else 0.004))
    var side_sway := sin(_phase) * (0.028 if moving else 0.004)
    visual_motion.position = Vector3(side_sway * 0.25, bob, 0.0)
    visual_motion.rotation = Vector3(
        -0.035 if running else (0.0 if not moving else -0.012),
        0.0,
        side_sway
    )

    if _action_remaining > 0.0:
        _action_remaining = maxf(0.0, _action_remaining - delta)

    var progress := 1.0 - (_action_remaining / maxf(_action_duration, 0.001))
    var action_weight := sin(progress * PI) if _action_remaining > 0.0 else 0.0
    var target_position := _base_weapon_position
    var target_rotation := _base_weapon_rotation

    match _action_name:
        &"fire":
            target_position += Vector3(0.0, 0.018 * action_weight, 0.09 * action_weight)
            target_rotation += Vector3(-0.28 * action_weight, 0.0, 0.0)
        &"reload":
            target_position += Vector3(-0.13 * action_weight, -0.16 * action_weight, 0.08 * action_weight)
            target_rotation += Vector3(0.42 * action_weight, 0.0, 0.3 * action_weight)
        &"knife":
            target_position += Vector3(-0.08 * action_weight, -0.05 * action_weight, -0.05 * action_weight)
            target_rotation += Vector3(-0.5 * action_weight, 0.0, -0.32 * action_weight)

    if weapon_socket != null:
        var blend := 1.0 - exp(-delta * 20.0)
        weapon_socket.position = weapon_socket.position.lerp(target_position, blend)
        weapon_socket.rotation = weapon_socket.rotation.lerp(target_rotation, blend)

    if _action_remaining <= 0.0 and _action_name != &"":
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
    weapon_socket.name = "WeaponSocket"
    weapon_socket.position = _base_weapon_position
    weapon_socket.rotation = _base_weapon_rotation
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
