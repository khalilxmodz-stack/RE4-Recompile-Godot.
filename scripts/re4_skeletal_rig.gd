extends Node3D
class_name Re4SkeletalRig

var skeleton: Skeleton3D
var muzzle_flash: OmniLight3D
var pistol_root: Node3D
var knife_root: Node3D

var _bone_indices: Dictionary = {}
var _phase: float = 0.0
var _action_name: StringName = &""
var _action_duration: float = 0.0
var _action_remaining: float = 0.0


func _ready() -> void:
    _build_skeleton()
    _build_character_meshes()
    _build_weapon_attachments()


func set_muzzle_flash_active(active: bool) -> void:
    if muzzle_flash != null:
        muzzle_flash.visible = active


func trigger_action(action_name: StringName) -> void:
    _action_name = action_name
    match action_name:
        &"fire":
            _action_duration = 0.19
        &"reload":
            _action_duration = 1.12
        &"knife":
            _action_duration = 0.48
        _:
            _action_duration = 0.2
    _action_remaining = _action_duration
    if knife_root != null:
        knife_root.visible = action_name == &"knife"
    if pistol_root != null:
        pistol_root.visible = action_name != &"knife"


func set_motion_state(state: StringName, delta: float) -> void:
    _phase += delta * (11.0 if state == &"run" else 7.0)
    var targets := _pose_for_state(state)
    if _action_remaining > 0.0:
        _action_remaining = maxf(0.0, _action_remaining - delta)
        var progress := 1.0 - (_action_remaining / maxf(_action_duration, 0.001))
        var action_pose := _pose_for_action(state, progress)
        var weight := sin(progress * PI) * 0.98
        for bone_name in action_pose.keys():
            var base: Vector3 = targets.get(bone_name, Vector3.ZERO)
            targets[bone_name] = base.lerp(action_pose[bone_name], weight)
        if _action_remaining <= 0.0:
            _action_name = &""
            if knife_root != null:
                knife_root.visible = false
            if pistol_root != null:
                pistol_root.visible = true
    _apply_pose(targets, delta)


func _build_skeleton() -> void:
    skeleton = Skeleton3D.new()
    skeleton.name = "Skeleton3D"
    add_child(skeleton)

    var definitions: Array[Dictionary] = [
        {"name": &"Root", "parent": -1, "position": Vector3.ZERO},
        {"name": &"Hips", "parent": &"Root", "position": Vector3(0.0, 0.93, 0.0)},
        {"name": &"Spine", "parent": &"Hips", "position": Vector3(0.0, 0.15, 0.0)},
        {"name": &"Chest", "parent": &"Spine", "position": Vector3(0.0, 0.25, 0.0)},
        {"name": &"Neck", "parent": &"Chest", "position": Vector3(0.0, 0.28, 0.0)},
        {"name": &"Head", "parent": &"Neck", "position": Vector3(0.0, 0.12, 0.0)},
        {"name": &"Shoulder_L", "parent": &"Chest", "position": Vector3(-0.25, 0.16, 0.0)},
        {"name": &"UpperArm_L", "parent": &"Shoulder_L", "position": Vector3(-0.04, 0.0, 0.0)},
        {"name": &"LowerArm_L", "parent": &"UpperArm_L", "position": Vector3(0.0, -0.29, 0.0)},
        {"name": &"Hand_L", "parent": &"LowerArm_L", "position": Vector3(0.0, -0.26, 0.0)},
        {"name": &"Shoulder_R", "parent": &"Chest", "position": Vector3(0.25, 0.16, 0.0)},
        {"name": &"UpperArm_R", "parent": &"Shoulder_R", "position": Vector3(0.04, 0.0, 0.0)},
        {"name": &"LowerArm_R", "parent": &"UpperArm_R", "position": Vector3(0.0, -0.29, 0.0)},
        {"name": &"Hand_R", "parent": &"LowerArm_R", "position": Vector3(0.0, -0.26, 0.0)},
        {"name": &"Thigh_L", "parent": &"Hips", "position": Vector3(-0.16, -0.04, 0.0)},
        {"name": &"Calf_L", "parent": &"Thigh_L", "position": Vector3(0.0, -0.37, 0.0)},
        {"name": &"Foot_L", "parent": &"Calf_L", "position": Vector3(0.0, -0.35, -0.035)},
        {"name": &"Thigh_R", "parent": &"Hips", "position": Vector3(0.16, -0.04, 0.0)},
        {"name": &"Calf_R", "parent": &"Thigh_R", "position": Vector3(0.0, -0.37, 0.0)},
        {"name": &"Foot_R", "parent": &"Calf_R", "position": Vector3(0.0, -0.35, -0.035)}
    ]

    for definition in definitions:
        var bone_name: StringName = definition["name"]
        var index := skeleton.add_bone(String(bone_name))
        _bone_indices[bone_name] = index
        var parent_name = definition["parent"]
        if parent_name is StringName:
            skeleton.set_bone_parent(index, int(_bone_indices[parent_name]))
        skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, definition["position"]))


func _make_attachment(node_name: String, bone_name: StringName) -> BoneAttachment3D:
    var attachment := BoneAttachment3D.new()
    attachment.name = node_name
    attachment.bone_name = String(bone_name)
    skeleton.add_child(attachment)
    return attachment


func _add_capsule(attachment: BoneAttachment3D, node_name: String, radius: float, height: float, material: Material, center_y: float = -0.15) -> void:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    instance.mesh = mesh
    instance.position = Vector3(0.0, center_y, 0.0)
    instance.material_override = material
    attachment.add_child(instance)


func _add_box(attachment: BoneAttachment3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = size
    instance.mesh = mesh
    instance.position = position
    instance.material_override = material
    attachment.add_child(instance)
    return instance


func _build_character_meshes() -> void:
    var coat := StandardMaterial3D.new()
    coat.albedo_color = Color(0.16, 0.22, 0.25, 1.0)
    coat.roughness = 0.92

    var skin := StandardMaterial3D.new()
    skin.albedo_color = Color(0.66, 0.46, 0.33, 1.0)
    skin.roughness = 0.95

    var trousers := StandardMaterial3D.new()
    trousers.albedo_color = Color(0.10, 0.14, 0.17, 1.0)
    trousers.roughness = 1.0

    var boots := StandardMaterial3D.new()
    boots.albedo_color = Color(0.055, 0.06, 0.065, 1.0)
    boots.roughness = 0.88

    var hips := _make_attachment("HipsAttachment", &"Hips")
    _add_box(hips, "Pelvis", Vector3(0.42, 0.27, 0.28), Vector3(0.0, -0.005, 0.0), trousers)

    var chest := _make_attachment("ChestAttachment", &"Chest")
    _add_box(chest, "CoatTorso", Vector3(0.52, 0.67, 0.31), Vector3(0.0, -0.16, 0.0), coat)

    var head := _make_attachment("HeadAttachment", &"Head")
    var head_mesh := MeshInstance3D.new()
    head_mesh.name = "HeadMesh"
    var sphere := SphereMesh.new()
    sphere.radius = 0.175
    sphere.height = 0.35
    head_mesh.mesh = sphere
    head_mesh.position = Vector3(0.0, 0.08, 0.0)
    head_mesh.material_override = skin
    head.add_child(head_mesh)

    var neck := _make_attachment("NeckAttachment", &"Neck")
    _add_capsule(neck, "NeckMesh", 0.085, 0.19, skin, -0.015)

    var limbs: Array[Dictionary] = [
        {"bone": &"UpperArm_L", "node": "UpperArmL", "material": coat, "radius": 0.105, "height": 0.39},
        {"bone": &"LowerArm_L", "node": "ForearmL", "material": coat, "radius": 0.09, "height": 0.36},
        {"bone": &"UpperArm_R", "node": "UpperArmR", "material": coat, "radius": 0.105, "height": 0.39},
        {"bone": &"LowerArm_R", "node": "ForearmR", "material": coat, "radius": 0.09, "height": 0.36},
        {"bone": &"Thigh_L", "node": "ThighL", "material": trousers, "radius": 0.13, "height": 0.46},
        {"bone": &"Calf_L", "node": "CalfL", "material": trousers, "radius": 0.105, "height": 0.43},
        {"bone": &"Thigh_R", "node": "ThighR", "material": trousers, "radius": 0.13, "height": 0.46},
        {"bone": &"Calf_R", "node": "CalfR", "material": trousers, "radius": 0.105, "height": 0.43}
    ]
    for limb in limbs:
        var attachment := _make_attachment(limb["node"] + "Attachment", limb["bone"])
        _add_capsule(attachment, limb["node"], limb["radius"], limb["height"], limb["material"], -limb["height"] * 0.47)

    for hand_bone in [&"Hand_L", &"Hand_R"]:
        var hand := _make_attachment(String(hand_bone) + "Attachment", hand_bone)
        _add_box(hand, "HandMesh", Vector3(0.12, 0.15, 0.13), Vector3(0.0, -0.035, -0.015), skin)

    for foot_bone in [&"Foot_L", &"Foot_R"]:
        var foot := _make_attachment(String(foot_bone) + "Attachment", foot_bone)
        _add_box(foot, "BootMesh", Vector3(0.17, 0.12, 0.29), Vector3(0.0, -0.015, -0.08), boots)


func _build_weapon_attachments() -> void:
    var weapon_material := StandardMaterial3D.new()
    weapon_material.albedo_color = Color(0.045, 0.055, 0.065, 1.0)
    weapon_material.metallic = 0.62
    weapon_material.roughness = 0.38

    var blade_material := StandardMaterial3D.new()
    blade_material.albedo_color = Color(0.58, 0.64, 0.68, 1.0)
    blade_material.metallic = 0.82
    blade_material.roughness = 0.26

    var hand_attachment := _make_attachment("RightHandWeaponAttachment", &"Hand_R")
    var socket := Node3D.new()
    socket.name = "WeaponSocket"
    socket.position = Vector3(0.0, -0.045, -0.105)
    hand_attachment.add_child(socket)

    pistol_root = Node3D.new()
    pistol_root.name = "Pistol"
    socket.add_child(pistol_root)
    _add_box_to_node(pistol_root, "PistolSlide", Vector3(0.105, 0.09, 0.25), Vector3(0.0, 0.005, -0.105), weapon_material)
    _add_box_to_node(pistol_root, "PistolGrip", Vector3(0.075, 0.15, 0.09), Vector3(0.0, -0.09, -0.035), weapon_material)
    _add_box_to_node(pistol_root, "PistolBarrel", Vector3(0.055, 0.055, 0.19), Vector3(0.0, 0.005, -0.31), weapon_material)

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
    socket.add_child(knife_root)
    _add_box_to_node(knife_root, "KnifeBlade", Vector3(0.035, 0.035, 0.31), Vector3(0.0, 0.0, -0.19), blade_material)
    _add_box_to_node(knife_root, "KnifeHandle", Vector3(0.065, 0.07, 0.12), Vector3(0.0, -0.005, 0.015), weapon_material)


func _add_box_to_node(parent: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> void:
    var instance := MeshInstance3D.new()
    instance.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = size
    instance.mesh = mesh
    instance.position = position
    instance.material_override = material
    parent.add_child(instance)


func _pose_for_state(state: StringName) -> Dictionary:
    var pose: Dictionary = {}
    var swing := sin(_phase)
    match state:
        &"walk":
            pose[&"UpperArm_L"] = Vector3(-swing * 0.32, 0.0, -0.04)
            pose[&"UpperArm_R"] = Vector3(swing * 0.32, 0.0, 0.04)
            pose[&"Thigh_L"] = Vector3(swing * 0.42, 0.0, 0.0)
            pose[&"Thigh_R"] = Vector3(-swing * 0.42, 0.0, 0.0)
            pose[&"Calf_L"] = Vector3(maxf(0.0, -swing) * 0.25, 0.0, 0.0)
            pose[&"Calf_R"] = Vector3(maxf(0.0, swing) * 0.25, 0.0, 0.0)
            pose[&"Chest"] = Vector3(0.0, 0.0, sin(_phase * 0.5) * 0.025)
        &"run":
            pose[&"UpperArm_L"] = Vector3(-swing * 0.58, 0.0, -0.07)
            pose[&"UpperArm_R"] = Vector3(swing * 0.58, 0.0, 0.07)
            pose[&"Thigh_L"] = Vector3(swing * 0.68, 0.0, 0.0)
            pose[&"Thigh_R"] = Vector3(-swing * 0.68, 0.0, 0.0)
            pose[&"Calf_L"] = Vector3(maxf(0.0, -swing) * 0.48, 0.0, 0.0)
            pose[&"Calf_R"] = Vector3(maxf(0.0, swing) * 0.48, 0.0, 0.0)
            pose[&"Chest"] = Vector3(0.06, 0.0, sin(_phase * 0.5) * 0.035)
        &"aim", &"aim_walk":
            pose[&"UpperArm_L"] = Vector3(1.22, 0.0, -0.1)
            pose[&"LowerArm_L"] = Vector3(-0.18, 0.0, 0.0)
            pose[&"UpperArm_R"] = Vector3(1.17, 0.0, 0.08)
            pose[&"LowerArm_R"] = Vector3(-0.12, 0.0, 0.0)
            pose[&"Shoulder_L"] = Vector3(0.0, 0.0, -0.12)
            if state == &"aim_walk":
                pose[&"Thigh_L"] = Vector3(swing * 0.18, 0.0, 0.0)
                pose[&"Thigh_R"] = Vector3(-swing * 0.18, 0.0, 0.0)
                pose[&"Chest"] = Vector3(0.025, 0.0, 0.0)
        _:
            pose[&"UpperArm_L"] = Vector3(-0.12, 0.0, -0.06)
            pose[&"UpperArm_R"] = Vector3(0.12, 0.0, 0.06)
    return pose


func _pose_for_action(state: StringName, progress: float) -> Dictionary:
    var pose := _pose_for_state(state)
    match _action_name:
        &"fire":
            pose[&"UpperArm_R"] = Vector3(0.76, 0.0, 0.08)
            pose[&"LowerArm_R"] = Vector3(-0.28, 0.0, 0.0)
            pose[&"Chest"] = Vector3(-0.035, 0.0, 0.0)
        &"reload":
            var lift := sin(progress * PI)
            pose[&"UpperArm_R"] = Vector3(0.55 + lift * 0.24, 0.0, 0.12)
            pose[&"LowerArm_R"] = Vector3(-0.42, 0.0, 0.0)
            pose[&"UpperArm_L"] = Vector3(0.72 + lift * 0.2, 0.0, -0.16)
            pose[&"LowerArm_L"] = Vector3(-0.55, 0.0, 0.0)
        &"knife":
            var swing := -0.72 if progress < 0.42 else 1.25
            pose[&"UpperArm_R"] = Vector3(swing, 0.0, 0.13)
            pose[&"LowerArm_R"] = Vector3(-0.18, 0.0, 0.0)
            pose[&"Chest"] = Vector3(0.0, 0.0, -0.08)
    return pose


func _apply_pose(targets: Dictionary, delta: float) -> void:
    if skeleton == null:
        return
    var blend := 1.0 - exp(-delta * 13.0)
    for bone_name in _bone_indices.keys():
        var index: int = _bone_indices[bone_name]
        var euler: Vector3 = targets.get(bone_name, Vector3.ZERO)
        var target_rotation := Basis.from_euler(euler).get_rotation_quaternion()
        var current_rotation := skeleton.get_bone_pose_rotation(index)
        skeleton.set_bone_pose_rotation(index, current_rotation.slerp(target_rotation, blend))
