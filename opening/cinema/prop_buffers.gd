extends RefCounted
## Pack fixed solids of the cinematics palette on their own pivot. Animated
## roof strips still bend independently. No reduction of the source geometry.
## In the sealed splice the same connector shapes are copied once at rest.
static func pack(art, pivot: Node3D, rest: Node3D = null) -> void:
    var groups := {}
    for child in pivot.get_children():
        var part := child as MeshInstance3D
        if part == null or part in art.live_diode or part.mesh == null or part.get_child_count() > 0 or not part.visible:
            continue
        var mat := part.material_override as StandardMaterial3D
        if mat == null or not mat in art.mats or part.mesh.get_surface_count() != 1:
            continue
        var fmt := int(part.mesh.surface_get_format(0)) if part.mesh is ArrayMesh else 0
        if mat.vertex_color_use_as_albedo:
            continue
        var key := [fmt & 0x1fff, mat.shading_mode, mat.roughness, mat.metallic, part.cast_shadow,
            part.get_meta(&"sera_outline_occluder_only", false)]
        if not groups.has(key):
            groups[key] = []
        groups[key].append(part)
    for parts: Array in groups.values():
        if rest == null and parts.size() < 2:
            continue
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        var colors := PackedColorArray()
        for part: MeshInstance3D in parts:
            var tint: Color = part.material_override.albedo_color
            st.append_from(part.mesh, 0, part.transform)
            var count: int = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
            var batch := PackedColorArray()
            batch.resize(count)
            batch.fill(tint)
            colors.append_array(batch)
        var buffers := st.commit_to_arrays()
        if colors.size() != buffers[Mesh.ARRAY_VERTEX].size():
            continue
        buffers[Mesh.ARRAY_COLOR] = colors
        var mesh := ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, buffers)
        var first: MeshInstance3D = parts.front()
        var paint := first.material_override.duplicate() as StandardMaterial3D
        paint.albedo_color = Color.WHITE
        paint.vertex_color_use_as_albedo = true
        var target := first
        if rest != null:
            target = art._mesh(rest, mesh, Vector3.ZERO, Vector3.ONE, paint)
            target.set_meta(&"sera_outline_occluder_only", true)
            target.set_meta(&"sera_cinema_rigid_id", true)
        else:
            target.transform = Transform3D.IDENTITY
            target.mesh = mesh
            target.material_override = paint
            for i in range(1, parts.size()):
                parts[i].free()
