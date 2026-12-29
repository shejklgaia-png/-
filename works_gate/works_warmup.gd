extends Node3D
## 効果の塗りを、戦いが始まった直後に見えない大きさで描いておく。初めて出た瞬間に、塗りの準備で止まるのを防ぐ。
## カメラの前に 0.2mm の写しを置き、6コマ描いたら自分ごと消える。元の部品には触らない。
var _left := 6


static func run(camera: Camera3D, owners: Array) -> void:
    var warm: Node3D = load("res://works_gate/works_warmup.gd").new()
    warm.name = "WorksWarmup"
    warm.position.z = -1.0
    warm.scale = Vector3.ONE * 0.0002
    warm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    camera.add_child(warm)
    var seen := {}
    for owner: Node in owners:
        if owner == null:
            continue
        var parts := owner.find_children("*", "GeometryInstance3D", true, false)
        if owner is GeometryInstance3D:
            parts.append(owner)
        for part: GeometryInstance3D in parts:
            warm.call("_copy", part, seen)


func _copy(part: GeometryInstance3D, seen: Dictionary) -> void:
    var many := part is MultiMeshInstance3D or part is CPUParticles3D
    var shape: Mesh = null
    if part is MultiMeshInstance3D:
        shape = part.multimesh.mesh if part.multimesh != null else null
    elif part is MeshInstance3D or part is CPUParticles3D:
        shape = part.mesh
    if shape == null and part.has_meta(&"works_warm"):
        shape = part.get_meta(&"works_warm")
    if shape == null or shape.get_surface_count() == 0:
        return
    var paint: Material = part.material_override if part.material_override != null else shape.surface_get_material(0)
    if paint == null:
        return
    var key: Array = [paint.shader if paint is ShaderMaterial else paint, many]
    if seen.has(key):
        return
    seen[key] = true
    var copy: GeometryInstance3D
    if many:
        var pool := MultiMesh.new()
        pool.transform_format = MultiMesh.TRANSFORM_3D
        pool.use_colors = true
        pool.use_custom_data = true
        pool.mesh = shape
        pool.instance_count = 1
        pool.set_instance_transform(0, Transform3D.IDENTITY)
        copy = MultiMeshInstance3D.new()
        copy.multimesh = pool
    else:
        copy = MeshInstance3D.new()
        copy.mesh = shape
    copy.material_override = paint
    copy.custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
    copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    copy.set_meta(&"sera_no_view_edges", true)
    add_child(copy)


func _process(_delta: float) -> void:
    _left -= 1
    if _left <= 0:
        queue_free()
