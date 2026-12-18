extends RefCounted
## Common combat target hierarchy. The anchor's hidden box and registered
## outline root are retained in boss battles to keep shared RGB-ID allocation
## identical. Only training creates the temporary target parts and solids.

static func create_anchor(world: Node3D, location: Vector3, core_size: Vector3,
        collision_layer: int) -> Dictionary:
    var cube := BoxMesh.new()
    cube.size = core_size
    var material := StandardMaterial3D.new()
    material.albedo_color = Color("e53935")
    material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
    material.metallic = 0.05
    material.roughness = 0.74
    material.emission_enabled = true
    material.emission = Color("a92724")
    material.emission_energy_multiplier = 0.08
    return _create(world, location, core_size, collision_layer, cube, material)

static func _create(world: Node3D, location: Vector3, core_size: Vector3,
        collision_layer: int, mesh: BoxMesh, material: Material) -> Dictionary:
    var target := Node3D.new()
    target.name = "VirtualTarget"
    target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    target.position = location
    world.add_child(target)

    var marker := MeshInstance3D.new()
    marker.name = "FloatingBox"
    marker.mesh = mesh
    marker.material_override = material
    marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    target.add_child(marker)

    var collider := AnimatableBody3D.new()
    collider.name = "TargetSolidBody"
    collider.sync_to_physics = false
    collider.collision_layer = collision_layer
    collider.collision_mask = 0
    target.add_child(collider)
    # Keep the original core as a fallback until the boss adapter installs.
    var core := BoxShape3D.new()
    core.size = core_size
    var shape := CollisionShape3D.new()
    shape.name = "TargetBoxCollision"
    shape.shape = core
    collider.add_child(shape)

    return {"target": target, "marker": marker, "collider": collider}

static func add_floor_mark(world: Node3D, target: Node3D) -> Node3D:
    world.call("_add_round_ground_shadow",
        "TargetFloorMark", world, Vector3(target.position.x, -0.026, target.position.z))
    var mark := world.get_node_or_null("TargetFloorMark") as Node3D
    if mark != null:
        mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    return mark
