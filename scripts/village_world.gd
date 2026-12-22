extends Node3D
class_name VillageWorld

@export_file("*.glb", "*.tscn") var map_scene_path: String = "res://models/re4_village_map.glb"
# The imported RE4 village root is authored around (51.9, -6.3, -88.3).
# Move it back to the gameplay origin so the player and enemies spawn inside it.
@export var map_scale: Vector3 = Vector3.ONE
@export var map_offset: Vector3 = Vector3(-51.9, 6.3, 88.3)
@export var generate_mesh_collisions: bool = true

@onready var map_root: Node3D = $MapRoot


func _ready() -> void:
    if not _load_village_map():
        _build_fallback_village()


func _load_village_map() -> bool:
    if not ResourceLoader.exists(map_scene_path):
        push_warning("Village map asset not found: " + map_scene_path)
        return false

    var resource = load(map_scene_path)
    if not resource is PackedScene:
        push_warning("Village map could not be loaded as a PackedScene.")
        return false

    var map_instance: Node3D = (resource as PackedScene).instantiate() as Node3D
    if map_instance == null:
        push_warning("Village map root must be a Node3D.")
        return false

    map_instance.name = "ImportedVillageMap"
    map_instance.position = map_offset
    map_instance.scale = map_scale
    map_root.add_child(map_instance)

    if generate_mesh_collisions:
        _add_static_mesh_collisions(map_instance)
    return true


func _add_static_mesh_collisions(root: Node) -> void:
    var pending: Array[Node] = [root]
    while not pending.is_empty():
        var current: Node = pending.pop_back()
        for child in current.get_children():
            pending.push_back(child)

        if current is MeshInstance3D:
            var mesh_instance := current as MeshInstance3D
            if mesh_instance.mesh == null or mesh_instance.mesh.get_surface_count() == 0:
                continue
            if _has_collision_ancestor(mesh_instance, root):
                continue

            var shape := mesh_instance.mesh.create_trimesh_shape()
            if shape == null:
                continue

            var body := StaticBody3D.new()
            body.name = "GeneratedStaticCollision"
            body.collision_layer = 1
            body.collision_mask = 0
            mesh_instance.add_child(body)

            var collision := CollisionShape3D.new()
            collision.name = "GeneratedCollisionShape"
            collision.shape = shape
            body.add_child(collision)


func _has_collision_ancestor(node: Node, root: Node) -> bool:
    var parent := node.get_parent()
    while parent != null and parent != root.get_parent():
        if parent is CollisionObject3D:
            return true
        if parent == root:
            break
        parent = parent.get_parent()
    return false


func _build_fallback_village() -> void:
    _add_box("VillageRoad", Vector3(0.0, -0.13, -9.0), Vector3(5.0, 0.18, 42.0), Color(0.24, 0.22, 0.18, 1))
    _add_house(Vector3(-6.5, 0.0, -9.0), Color(0.36, 0.29, 0.22, 1))
    _add_house(Vector3(6.3, 0.0, -16.0), Color(0.31, 0.28, 0.23, 1))
    _add_house(Vector3(-7.0, 0.0, -27.0), Color(0.39, 0.31, 0.22, 1))
    _add_tree(Vector3(4.8, 0.0, -7.0))
    _add_tree(Vector3(-4.5, 0.0, -19.0))
    _add_tree(Vector3(8.5, 0.0, -30.0))
    _add_tree(Vector3(-9.0, 0.0, -36.0))


func _add_house(position: Vector3, color: Color) -> void:
    _add_box("VillageHouse", position + Vector3(0, 1.2, 0), Vector3(4.2, 2.4, 3.8), color)
    _add_box("VillageRoof", position + Vector3(0, 2.65, 0), Vector3(4.7, 0.35, 4.3), Color(0.16, 0.15, 0.13, 1))


func _add_tree(position: Vector3) -> void:
    _add_box("TreeTrunk", position + Vector3(0, 1.0, 0), Vector3(0.38, 2.0, 0.38), Color(0.25, 0.16, 0.09, 1))
    var crown := MeshInstance3D.new()
    var crown_mesh := SphereMesh.new()
    crown_mesh.radius = 1.15
    crown_mesh.height = 2.2
    crown.mesh = crown_mesh
    crown.position = position + Vector3(0, 2.5, 0)
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.12, 0.2, 0.13, 1)
    crown.material_override = material
    map_root.add_child(crown)


func _add_box(label: String, position: Vector3, dimensions: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.name = label
    body.position = position
    body.collision_layer = 1
    map_root.add_child(body)

    var mesh_instance := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = dimensions
    mesh_instance.mesh = box
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.95
    mesh_instance.material_override = material
    body.add_child(mesh_instance)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = dimensions
    collision.shape = shape
    body.add_child(collision)
