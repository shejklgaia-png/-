extends RefCounted
## The R01 import has a different draw for each paint on a single rigid link.
## Join only compatible, unskinned leaf geometry under the very same joint.
## Retain the original metal bounds, wear pattern and tint on each vertex.
const START := "void vertex() {"
const JOIN := """
varying flat vec4 panel_tint;
varying flat vec4 panel_lower;
varying flat vec4 panel_upper;

void vertex() {
    panel_tint = CUSTOM0;
    panel_lower = CUSTOM1;
    panel_upper = CUSTOM2;
    if (!OUTPUT_IS_SRGB) {
        vec3 c = panel_tint.rgb;
        panel_tint.rgb = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
    }
"""
const FORMAT := Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_INDEX
const EXTRA := ((Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
    | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
    | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT))
const LOCAL := [&"source_tint", &"sera_wear_min", &"sera_wear_max", &"sera_wear_state"]


static func _program(source: Shader) -> Shader:
    var code := source.code
    if not code.contains(START) or not code.contains("pixel_color * source_tint.rgb"):
        return null
    var out := Shader.new()
    code = code.replace(START, JOIN).replace("pixel_color * source_tint.rgb", "pixel_color * panel_tint.rgb")
    code = code.replace("sera_wear_state.z", "panel_lower.w").replace("sera_wear_state.w", "panel_upper.w")
    var split := code.find(JOIN)
    out.code = code.left(split) + code.substr(split).replace("sera_wear_min", "panel_lower.xyz").replace("sera_wear_max", "panel_upper.xyz")
    return out


static func _eligible(part: MeshInstance3D) -> bool:
    if not part.visible or part.layers == 0 or part.skin or part.get_child_count() != 0:
        return false
    if not part.transform.is_equal_approx(Transform3D.IDENTITY) or part.material_overlay:
        return false
    if not part.has_meta(&"opening_material_wear") or not part.mesh is ArrayMesh:
        return false
    var surface := part.mesh as ArrayMesh
    if surface.get_surface_count() != 1 or surface.get_blend_shape_count() != 0:
        return false
    if (surface.surface_get_format(0) & 0x1fff) != FORMAT or surface.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
        return false
    var paint := part.material_override as ShaderMaterial
    return paint != null and paint.shader != null and paint.next_pass == null and (
        paint.get_shader_parameter(&"source_tint") is Color and
        paint.get_shader_parameter(&"sera_wear_state") is Vector4)


static func install(actor: Node3D) -> void:
    if actor.has_meta(&"reclaimer_links_packed") or actor.get_meta(&"opening_full_draws", false):
        return
    var groups := {}
    var parameters := {}
    var programs := {}
    for part: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
        if not _eligible(part):
            continue
        var pivot := part.get_parent()
        if str(pivot.name).begins_with("Shoe") or str(pivot.name).begins_with("Belt_"):
            continue
        var mat := part.material_override as ShaderMaterial
        if not parameters.has(mat.shader):
            var shared: Array[StringName] = []
            for prop: Dictionary in mat.get_property_list():
                var label := str(prop.name)
                if label.begins_with("shader_parameter/"):
                    var key := StringName(label.trim_prefix("shader_parameter/"))
                    if key not in LOCAL:
                        shared.append(key)
            parameters[mat.shader] = shared
            programs[mat.shader] = _program(mat.shader)
        if not programs[mat.shader]:
            continue
        var state: Vector4 = mat.get_shader_parameter(&"sera_wear_state")
        var signature := [pivot, mat.shader, part.layers, part.cast_shadow, part.gi_mode,
            part.extra_cull_margin, state.x, state.y]
        for key: StringName in parameters[mat.shader]:
            signature.append(mat.get_shader_parameter(key))
        if not groups.has(signature):
            groups[signature] = []
        groups[signature].append(part)
    for signature: Array in groups:
        if groups[signature].size() > 1:
            _join(groups[signature], programs[signature[1]], parameters[signature[1]])
    actor.set_meta(&"reclaimer_links_packed", true)


static func _join(parts: Array, shader: Shader, shared: Array[StringName]) -> void:
    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var tangents := PackedFloat32Array()
    var indices := PackedInt32Array()
    var paint := PackedFloat32Array()
    var lower := PackedFloat32Array()
    var upper := PackedFloat32Array()
    for part: MeshInstance3D in parts:
        var data := part.mesh.surface_get_arrays(0)
        var mat := part.material_override as ShaderMaterial
        var tint: Color = mat.get_shader_parameter(&"source_tint")
        var state: Vector4 = mat.get_shader_parameter(&"sera_wear_state")
        var bounds := part.mesh.get_aabb()
        var bare := "_black_" in str(part.name) or "_rubber_" in str(part.name)
        var c := PackedFloat32Array([tint.r, tint.g, tint.b, 0.32 if bare else 1.0])
        var a := PackedFloat32Array([bounds.position.x, bounds.position.y, bounds.position.z, state.z])
        var b := PackedFloat32Array([bounds.end.x, bounds.end.y, bounds.end.z, state.w])
        for i: int in data[Mesh.ARRAY_INDEX]:
            indices.append(vertices.size() + i)
        for i in data[Mesh.ARRAY_VERTEX].size():
            paint.append_array(c)
            lower.append_array(a)
            upper.append_array(b)
        vertices.append_array(data[Mesh.ARRAY_VERTEX])
        normals.append_array(data[Mesh.ARRAY_NORMAL])
        tangents.append_array(data[Mesh.ARRAY_TANGENT])
    var result := ArrayMesh.new()
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_TANGENT] = tangents
    arrays[Mesh.ARRAY_INDEX] = indices
    arrays[Mesh.ARRAY_CUSTOM0] = paint
    arrays[Mesh.ARRAY_CUSTOM1] = lower
    arrays[Mesh.ARRAY_CUSTOM2] = upper
    result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, EXTRA)
    if result.get_surface_count() != 1:
        return
    var first: MeshInstance3D = parts.front()
    var original := first.material_override as ShaderMaterial
    var material := ShaderMaterial.new()
    material.shader = shader
    for key in shared + LOCAL:
        var value: Variant = original.get_shader_parameter(key)
        if value != null:
            material.set_shader_parameter(key, value)
    first.mesh = result
    first.material_override = material
    first.name = "ReclaimerLink"
    for i in range(1, parts.size()):
        parts[i].free()
