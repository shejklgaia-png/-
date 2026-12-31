extends RefCounted
## 肩アーマーが上腕の形と一体の機体。読み込む時に、つながった部品ごとに分け、肩の軸の側にある部品だけを ShoulderArmor_ へ移す。
## 元のモデルは変えず、頂点もそのまま、描く順番の表だけを分ける。塗り分けの記録は、元の上腕の部品と共通(region)。
## 機体の PROFILES には "shoulder_armor": {"share": [1.0]} が要る(新しい決まりを切った時と映像では、上腕と一緒に回り、分ける前と同じ見た目になる)。
const REACH := {"PAK": 0.145} # 上腕の先へこの長さ(m)より伸びていない部品が、肩アーマー

static func divide(set_id: String, parts: Array) -> Array:
    if not REACH.has(set_id):
        return parts
    var result: Array = []
    for part: Dictionary in parts:
        if not String(part["joint"]).begins_with("UpperArm_"):
            result.append(part)
            continue
        var side := String(part["joint"]).right(1)
        var pair := _divide(part["geometry"], float(REACH[set_id]), 1.0 if side == "R" else -1.0)
        for which in 2:
            if pair[which] == null:
                continue
            var piece := part.duplicate()
            piece["geometry"] = pair[which]
            if which == 1:
                piece["region"] = part["label"]
                piece["joint"] = "ShoulderArmor_" + side
                piece["label"] = String(part["label"]).replace("UpperArm_", "ShoulderArmor_")
            result.append(piece)
    return result

static func _divide(mesh: Mesh, reach: float, s: float) -> Array:
    var arm := ArrayMesh.new()
    var pad := ArrayMesh.new()
    for k in mesh.get_surface_count():
        var data := mesh.surface_get_arrays(k)
        var at: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
        var index: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
        if index.is_empty():
            index = PackedInt32Array(range(at.size()))
        var ids := {}
        var home := PackedInt32Array()
        home.resize(at.size())
        for i in at.size():
            var key := Vector3i((at[i] * 10000.0).round())
            if not ids.has(key):
                ids[key] = ids.size()
            home[i] = ids[key]
        var parent := PackedInt32Array(range(ids.size()))
        var find := func(i: int) -> int:
            while parent[i] != i:
                parent[i] = parent[parent[i]]
                i = parent[i]
            return i
        for t in range(0, index.size(), 3):
            var a: int = find.call(home[index[t]])
            parent[find.call(home[index[t + 1]])] = a
            parent[find.call(home[index[t + 2]])] = a
        var far := {}
        for i in at.size():
            var r: int = find.call(home[i])
            far[r] = maxf(float(far.get(r, -9.0)), at[i].x * s)
        var lists := [PackedInt32Array(), PackedInt32Array()]
        for t in range(0, index.size(), 3):
            var which := 1 if float(far[find.call(home[index[t]])]) <= reach else 0
            lists[which].append_array([index[t], index[t + 1], index[t + 2]])
        for which in 2:
            if lists[which].is_empty():
                continue
            var part := data.duplicate()
            part[Mesh.ARRAY_INDEX] = lists[which]
            var into: ArrayMesh = [arm, pad][which]
            into.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
            into.surface_set_material(into.get_surface_count() - 1, mesh.surface_get_material(k))
    return [arm if arm.get_surface_count() > 0 else null, pad if pad.get_surface_count() > 0 else null]
