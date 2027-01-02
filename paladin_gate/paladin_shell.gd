extends RefCounted
## PALADIN.glb の外装表示。元モデルとスキンは共有したまま、出撃ごとに表示用の面を選ぶ。
## 肩当てとスカートは独立ノード。ほかはフレームと同じノードに入っている。
const Actor = preload("res://paladin_gate/paladin_actor.gd")
var _groups := {"arms": [], "skirt": [], "back": [], "purge": []}


func prepare(actor: Actor) -> void:
    for node in actor.meshes:
        var key := String(node.name)
        if key.begins_with("Skirt"):
            _groups.skirt.append([node, null])
        elif key.begins_with("Pauldron_"):
            _groups.arms.append([node, null])
        elif key.begins_with("Arm_"):
            _store("arms", node, actor)
        elif key.begins_with("Wing_"):
            _store("back", node, actor)
        elif key.begins_with("Torso_") or key.begins_with("Leg_") or key.begins_with("Hips_"):
            _store("purge", node, actor)


func release(id: String) -> void:
    for entry: Array in _groups[id]:
        var node: MeshInstance3D = entry[0]
        if entry[1] == null:
            node.hide()
        else:
            # 同じインスタンスと骨・材質を使い、枠線側にも交換後のメッシュを渡す。
            var overrides: Array[Material] = []
            for i in node.mesh.get_surface_count():
                overrides.append(node.get_surface_override_material(i))
            node.mesh = entry[1]
            for i in overrides.size():
                node.set_surface_override_material(i, overrides[i])
    _groups[id].clear()


func _store(id: String, node: MeshInstance3D, actor: Actor) -> void:
    var source := node.mesh as ArrayMesh
    if source == null or source.get_surface_count() == 0:
        return
    var key := String(node.name).replace("_R_", "_").replace("_L_", "_")
    if key not in ["Arm_1", "Arm_2", "Arm_3", "Wing_0", "Wing_2", "Torso_0", "Torso_1",
            "Torso_2", "Torso_3", "Hips_0", "Hips_1", "Leg_0", "Leg_1", "Leg_2"]:
        return
    var arrays := source.surface_get_arrays(0)
    if arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_BONES] == null:
        return
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
    if vertices.is_empty() or indices.is_empty() or bones.is_empty():
        return
    if bones.size() != vertices.size() * 4 and bones.size() != vertices.size() * 8:
        return
    var eight := bones.size() == vertices.size() * 8
    var stride := 8 if eight else 4
    var kept := PackedInt32Array()
    var names := {}
    for i in range(0, indices.size(), 3):
        # 現行機の各面は1本の骨に固定されている。インポート前の面番号に依存しない。
        var bind := bones[indices[i] * stride]
        if not names.has(bind):
            names[bind] = _bone_name(node.skin, actor.skeleton, bind)
        if _outer(key, names[bind], vertices[indices[i]], vertices[indices[i + 1]], vertices[indices[i + 2]]):
            continue
        kept.append(indices[i])
        kept.append(indices[i + 1])
        kept.append(indices[i + 2])
    if kept.is_empty() or kept.size() == indices.size():
        return
    arrays[Mesh.ARRAY_INDEX] = kept
    var frame := ArrayMesh.new()
    frame.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
        Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if eight else 0)
    if frame.get_surface_count() == 0:
        return
    frame.surface_set_material(0, source.surface_get_material(0))
    var surfaces: Array = frame.get("_surfaces")
    surfaces[0]["aabb"] = Actor.POSE_BOX
    # Torso_0 は外装と別のサーフェスに発光部を持つ。元の順、骨、描画範囲を保つ。
    if source.get_surface_count() > 1:
        var original: Array = source.get("_surfaces")
        surfaces.append_array(original.slice(1))
    frame.set("_surfaces", surfaces)
    _groups[id].append([node, frame])


func _bone_name(skin: Skin, skeleton: Skeleton3D, bind: int) -> String:
    var bone := bind
    if skin != null and bind < skin.get_bind_count():
        var label := String(skin.get_bind_name(bind))
        if not label.is_empty():
            return label
        bone = skin.get_bind_bone(bind)
    return String(skeleton.get_bone_name(bone)) if bone >= 0 and bone < skeleton.get_bone_count() else ""


## 基準姿勢のメートル単位。左右を鏡映し、混在する板は3頂点が範囲内の時だけ外す。
func _outer(key: String, bone: String, a: Vector3, b: Vector3, c: Vector3) -> bool:
    match key:
        "Arm_1": return bone.begins_with("UpperArm")
        "Arm_2": return bone.begins_with("UpperArm") or bone.begins_with("Forearm")
        "Arm_3": return bone.begins_with("Forearm")
        "Wing_0": return bone.begins_with("WingMain")
        "Wing_2": return bone.begins_with("WingArm") and maxf(a.z, maxf(b.z, c.z)) < -0.304 \
            and minf(a.y, minf(b.y, c.y)) > 2.104 and minf(absf(a.x), minf(absf(b.x), absf(c.x))) > 0.166
        "Leg_0": return bone.begins_with("Shin")
        "Leg_1": return bone.begins_with("Thigh") or bone.begins_with("Shin")
        "Leg_2": return (bone.begins_with("Thigh") and maxf(a.y, maxf(b.y, c.y)) < 1.39) \
            or (bone.begins_with("Shin") and maxf(a.y, maxf(b.y, c.y)) < 0.4)
    if bone != "Chest" and bone != "Hips":
        return false
    return _plate(key, a) and _plate(key, b) and _plate(key, c)


func _plate(key: String, v: Vector3) -> bool:
    var x := absf(v.x)
    match key:
        "Torso_0": return x > 0.111 and v.y > 1.838 and v.y < 1.945 and v.z > 0.042
        "Torso_1": return x > 0.059 and v.y > 1.873 and v.y < 1.986 and v.z > 0.138
        "Torso_2": return (x > 0.037 and v.z > 0.089 and v.y < 2.071) \
            or (x > 0.055 and v.y >= 1.831 and v.y < 1.959)
        "Torso_3": return v.y > 2.050 and v.y < 2.106 and v.z > 0.086
        "Hips_0": return v.y > 1.665 and x > 0.131 and v.z > 0.015
        "Hips_1": return (x < 0.132 and v.z < -0.088 and v.y > 1.423) \
            or (v.y > 1.634 and v.z > 0.139)
    return false
