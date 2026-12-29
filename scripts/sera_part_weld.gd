extends RefCounted
## 同じ関節に付いていて互いに動かない部品を、1枚にまとめて描く。元の部品は、当たりや狙いの箱を数えるために残し、描かない。
## 色、粗さ、傷の場所は面ごとの材質で持っていたので、頂点へ移す。絵は変わらず、描く回数だけが減る。
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
        | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)
const NAME := "ViewWeld"      # View で始まる名前は、カメラの枠を測る時に数えない


## parts は同じ親の子で、全部の面が同じ塗り。skins[i][面] = [色, 粗さ]、seeds[i] = 傷の場所。先頭の部品の子に置く。
static func weld(parts: Array[MeshInstance3D], skins: Array, seeds: PackedFloat32Array, material: Material) -> MeshInstance3D:
    var host := parts[0]
    var drawn := MeshInstance3D.new()
    drawn.name = NAME
    if not host.mesh.has_meta(&"sera_weld"):      # 2戦目からは、作った物を使い回す
        host.mesh.set_meta(&"sera_weld", _build(parts, skins, seeds))
    drawn.mesh = host.mesh.get_meta(&"sera_weld")
    drawn.transform = host.transform.affine_inverse()
    drawn.material_override = material
    drawn.layers = host.layers
    drawn.cast_shadow = host.cast_shadow
    drawn.set_meta(&"sera_id_parts", parts.size())     # 輪郭線は、これまでどおり部品ごとに引く
    host.add_child(drawn)
    for part in parts:
        part.layers = 0
        part.set_meta(&"sera_welded", true)
    return drawn


static func _build(parts: Array[MeshInstance3D], skins: Array, seeds: PackedFloat32Array) -> ArrayMesh:
    var points := PackedVector3Array()
    var normals := PackedVector3Array()
    var order := PackedInt32Array()
    var paint := PackedFloat32Array()     # 色と粗さ
    var spot := PackedFloat32Array()      # 部品の座標と、傷の場所
    var low := PackedFloat32Array()       # 部品の箱
    var high := PackedFloat32Array()
    var number := PackedVector2Array()
    for i in parts.size():
        var part := parts[i]
        var box := part.mesh.get_aabb()
        for surface in part.mesh.get_surface_count():
            var arrays := part.mesh.surface_get_arrays(surface)
            var own: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var first := points.size()
            var color: Color = skins[i][surface][0]
            var rough: float = skins[i][surface][1]
            points.append_array(part.transform * own)
            normals.append_array(arrays[Mesh.ARRAY_NORMAL] if part.transform.basis.is_equal_approx(Basis.IDENTITY)
                else Transform3D(part.transform.basis.orthonormalized(), Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
            for v in own:
                paint.append_array([color.r, color.g, color.b, rough])
                spot.append_array([v.x, v.y, v.z, seeds[i]])
                low.append_array([box.position.x, box.position.y, box.position.z])
                high.append_array([box.end.x, box.end.y, box.end.z])
                number.append(Vector2(i, 0.0))
            if arrays[Mesh.ARRAY_INDEX] == null:
                order.append_array(PackedInt32Array(range(first, first + own.size())))
            else:
                for at: int in arrays[Mesh.ARRAY_INDEX]:
                    order.append(first + at)
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = points
    data[Mesh.ARRAY_INDEX] = order
    var ids := ArrayMesh.new()          # 番号の絵に使う形。位置と、何番目の部品かだけ
    data[Mesh.ARRAY_TEX_UV] = number
    ids.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
    data[Mesh.ARRAY_TEX_UV] = null
    data[Mesh.ARRAY_NORMAL] = normals
    data[Mesh.ARRAY_CUSTOM0] = paint
    data[Mesh.ARRAY_CUSTOM1] = spot
    data[Mesh.ARRAY_CUSTOM2] = low
    data[Mesh.ARRAY_CUSTOM3] = high
    var whole := ArrayMesh.new()
    whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, FORMAT)
    whole.set_meta(&"sera_id_mesh", ids)
    return whole


## 部品が、まとめて描く側に入っているか。入っていれば、その1枚。
static func drawn_for(part: Node) -> MeshInstance3D:
    return part.get_node_or_null(NAME) as MeshInstance3D
