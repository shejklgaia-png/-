extends RefCounted
## Two light-weight effects of the facility worksites: the ring lamp's light
## cone and the refinery smoke. Shader-timed; no particles node, light or
## per-frame script. Node names keep them out of the ink pass.
const ConeShader = preload("res://shaders/sera_worksite_light_cone.gdshader")
const SmokeShader = preload("res://shaders/sera_worksite_smoke.gdshader")
const PUFFS := 11


static func lamp_cone(parent: Node3D, top: Vector3, top_radius: float, foot: Vector3, foot_radius: float) -> void:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var sides: int = 24
    var slope: float = (foot_radius - top_radius) / maxf(0.1, top.y - foot.y)
    for i in range(sides):
        var ring: Array = []
        for k in [i, i + 1]:
            var a: float = TAU * float(k) / float(sides)
            ring.append(Vector3(sin(a), 0, cos(a)))
        for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
            var u: Vector3 = ring[q[0]]
            st.set_normal((u + Vector3.UP * slope).normalized())
            st.set_uv(Vector2(float(i + int(q[0])) / float(sides), float(q[1])))
            st.add_vertex(top + u * top_radius if int(q[1]) == 0 else foot + u * foot_radius)
    var cone := MeshInstance3D.new()
    cone.name = "TaskLampRadiance"
    cone.mesh = st.commit()
    var mat := ShaderMaterial.new()
    mat.shader = ConeShader
    cone.material_override = mat
    _plain(cone)
    parent.add_child(cone)


static func smoke(parent: Node3D, sources: Array) -> void:
    var ball := SphereMesh.new()
    ball.radius = 1.0
    ball.height = 1.7
    ball.radial_segments = 8
    ball.rings = 4
    var multi := MultiMesh.new()
    multi.transform_format = MultiMesh.TRANSFORM_3D
    multi.use_custom_data = true
    multi.mesh = ball
    multi.instance_count = sources.size() * PUFFS
    var n: int = 0
    for at in sources:
        for i in range(PUFFS):
            multi.set_instance_transform(n, Transform3D(Basis.IDENTITY, at))
            multi.set_instance_custom_data(n, Color(float(i) / float(PUFFS) + 0.137 * float(n / PUFFS), 1.7 * float(i), 0.85 + 0.30 * float((i * 3) % 4) / 3.0, 0.9))
            n += 1
    # Puffs travel in the vertex shader, so culling needs the whole plume.
    multi.custom_aabb = AABB(Vector3(-20, 0, -45), Vector3(75, 55, 60))
    var draw := MultiMeshInstance3D.new()
    draw.name = "ExhaustSmoke"
    draw.multimesh = multi
    var mat := ShaderMaterial.new()
    mat.shader = SmokeShader
    draw.material_override = mat
    _plain(draw)
    parent.add_child(draw)


static func _plain(node: GeometryInstance3D) -> void:
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.set_meta("FX_NO_OUTLINE", true)
    node.set_meta("sera_no_view_edges", true)
    node.set_meta("sera_preserve_authored_material", true)
