extends RefCounted
## 肩アーマーの裏側の骨組み。腕を上げた時に見える暗い内張りが、ただの黒い穴に見えないよう、装甲と同じ材質の桟を足す。
## 装甲の形の頂点の後ろに足すだけなので、描く回数は増えず、塗り分けも装甲に従う。元のモデルは変えない。
## 値は左の肩アーマーの座標(m)。bars=[始点, 終点, 幅の半分], face=桟が立つ向き, high=高さ, flat/edge=面と縁の色を取る絵の点
const FITS := {
    "RBG": {"part": "Armor", "face": Vector3(-0.41, -0.91, 0.0), "high": 0.016, "flat": Vector2(0.60, 0.16666), "edge": Vector2(0.82, 0.16666), "bars": [
        [Vector3(-0.015, -0.009, -0.030), Vector3(-0.270, 0.107, -0.030), 0.013],
        [Vector3(-0.015, -0.010, 0.085), Vector3(-0.270, 0.104, 0.085), 0.017],
        [Vector3(-0.015, -0.009, 0.200), Vector3(-0.270, 0.107, 0.200), 0.013],
        [Vector3(-0.085, 0.022, -0.045), Vector3(-0.085, 0.022, 0.215), 0.010],
        [Vector3(-0.205, 0.076, -0.045), Vector3(-0.205, 0.076, 0.215), 0.010]]},
    "LNX": {"part": "Armor", "face": Vector3(-0.27, 0.0, 0.96), "high": 0.010, "flat": Vector2(0.4492, 0.0352), "edge": Vector2(0.1445, 0.0273), "bars": [
        [Vector3(-0.055, 0.048, 0.152), Vector3(-0.400, -0.070, 0.070), 0.009],
        [Vector3(-0.098, 0.077, 0.144), Vector3(-0.255, 0.050, 0.104), 0.006],
        [Vector3(-0.060, 0.008, 0.151), Vector3(-0.225, -0.060, 0.108), 0.006]]},
}

static func fill(set_id: String, parts: Array) -> Array:
    if not FITS.has(set_id):
        return parts
    var fit: Dictionary = FITS[set_id]
    for part: Dictionary in parts:
        if String(part["joint"]).begins_with("ShoulderArmor_") and String(part["label"]).ends_with(fit["part"]):
            part["geometry"] = _add(part["geometry"], fit, -1.0 if String(part["joint"]).ends_with("_R") else 1.0)
    return parts

static func _add(mesh: Mesh, fit: Dictionary, s: float) -> ArrayMesh:
    var at := PackedVector3Array(); var up := PackedVector3Array(); var uv := PackedVector2Array()
    var mirror := Vector3(s, 1.0, 1.0)
    for bar: Array in fit["bars"]:
        _bar(at, up, uv, bar, fit, mirror)
    var out := ArrayMesh.new()
    for k in mesh.get_surface_count():
        var data := mesh.surface_get_arrays(k)
        if k == 0:
            var had: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
            var size := had.size()
            var index: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(size))
            index.append_array(PackedInt32Array(range(size, size + at.size())))
            for slot in Mesh.ARRAY_INDEX:
                if data[slot] == null:
                    continue
                var row: Variant = data[slot]
                if slot == Mesh.ARRAY_VERTEX: row.append_array(at)
                elif slot == Mesh.ARRAY_NORMAL: row.append_array(up)
                elif slot == Mesh.ARRAY_TEX_UV: row.append_array(uv)
                else: # 使わない列は、最初の頂点の値で埋める
                    var each: int = row.size() / size
                    var one: Variant = row.slice(0, each)
                    for i in at.size():
                        row.append_array(one)
                data[slot] = row
            data[Mesh.ARRAY_INDEX] = index
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
        out.surface_set_material(k, mesh.surface_get_material(k))
    return out

## 縁を落とした桟。根元は内張りへ少し埋める
static func _bar(at: PackedVector3Array, up: PackedVector3Array, uv: PackedVector2Array, bar: Array, fit: Dictionary, mirror: Vector3) -> void:
    var a: Vector3 = bar[0]; var b: Vector3 = bar[1]; var w: float = bar[2]
    var high: float = fit["high"]
    var ahead := (b - a).normalized()
    var out := ((fit["face"] as Vector3) - ahead * ahead.dot(fit["face"])).normalized()
    var side := ahead.cross(out)
    var c := minf(w * 0.45, high * 0.45)
    var section := [Vector2(-w, -0.006), Vector2(-w, high - c), Vector2(-w + c, high), Vector2(w - c, high), Vector2(w, high - c), Vector2(w, -0.006)]
    var ends := []
    for end in 2:
        var ring := []
        for i in 6:
            var p: Vector2 = section[i]
            var back := c if p.y >= high - 0.0001 else 0.0
            ring.append((b - ahead * back if end == 1 else a + ahead * back) + side * p.x + out * p.y)
        ends.append(ring)
    var mid := (a + b) * 0.5
    for i in 5:
        _face(at, up, uv, [ends[0][i], ends[1][i], ends[1][i + 1], ends[0][i + 1]], mid, fit["edge"] if i == 1 or i == 3 else fit["flat"], mirror)
    for ring: Array in ends:
        _face(at, up, uv, ring, mid, fit["edge"], mirror)

static func _face(at: PackedVector3Array, up: PackedVector3Array, uv: PackedVector2Array, points: Array, mid: Vector3, tone: Vector2, mirror: Vector3) -> void:
    var n: Vector3 = ((points[1] as Vector3) - points[0]).cross((points[2] as Vector3) - points[0]).normalized()
    var middle := Vector3.ZERO
    for p: Vector3 in points: middle += p / points.size()
    var outward := n.dot(middle - mid) > 0.0
    if not outward: n = -n
    # Godotの表は時計回り。左右を裏返すと、もう一度入れ替わる
    var flip := outward == (mirror.x > 0.0)
    for i in range(1, points.size() - 1):
        for p: Vector3 in ([points[0], points[i + 1], points[i]] if flip else [points[0], points[i], points[i + 1]]):
            at.append(p * mirror); up.append((n * mirror).normalized()); uv.append(tone)
