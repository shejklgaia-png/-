extends "res://works_gate/works_ground_fx.gd"
## 100万版の土煙、破片、床板、衝撃波、ひび。粒の数、出る時、散り方、色は20万版と同じ。1粒の形だけを細かくする。


## こぶ1つ。輪郭も陰の境目も、折れずに丸く見える
func _lump(kit: SurfaceTool, hub: Vector3, size: float, sides: int, last: float) -> void:
    kit.set_uv(Vector2(hub.x, hub.y))
    kit.set_uv2(Vector2(hub.z, last))
    var big := sides > 9
    var around := 22 if big else 14
    var rings := PackedFloat32Array([0.0, 0.42, 0.80, 1.0] if big else [0.0, 0.72, 1.0])
    for r in rings.size() - 1:
        for i in around:
            var a := _around(i, around, rings[r])
            var b := _around(i + 1, around, rings[r])
            var c := _around(i + 1, around, rings[r + 1])
            var d := _around(i, around, rings[r + 1])
            for v: Vector3 in ([a, d, c] if r == 0 else [a, d, c, a, c, b]):
                kit.set_normal(v)
                kit.add_vertex(hub + v * size)


## 割れた板。元と同じ輪郭のまま、縁を2つに割り、上の角を落とし、割れ口に段を付ける
func _solid(rim: Array, top: float, tall: float, shift: Vector2) -> ArrayMesh:
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    var dice := RandomNumberGenerator.new()
    dice.seed = 31 + rim.size()
    var mid := Vector2.ZERO
    for p: Vector2 in rim:
        mid += p / rim.size()
    var edge := PackedVector2Array()
    for i in rim.size():
        edge.append(rim[i])
        edge.append((rim[i] as Vector2).lerp(rim[(i + 1) % rim.size()], dice.randf_range(0.35, 0.65)).lerp(mid, dice.randf_range(0.01, 0.07)))
    # 下から: 高さの割合、内側への寄せ
    var steps := _steps()
    var rows: Array[PackedVector3Array] = []
    for step: Array in steps:
        var row := PackedVector3Array()
        for i in edge.size():
            var share: float = step[0]
            var base := edge[i]
            var full := mid + (base - mid) * top + shift
            var q := base.lerp(full, share)
            var hub := mid.lerp(mid + shift, share)
            var bite := float(step[1]) * (1.0 if share == 0.0 or share == 1.0 else dice.randf_range(0.4, 1.4))
            q = q.lerp(hub, bite)
            row.append(Vector3(q.x, tall * (share - 0.5), q.y))
        rows.append(row)
    var n := edge.size()
    for r in rows.size() - 1:
        var broken := 0.0 if r == rows.size() - 2 else 1.0
        for i in n:
            var j := (i + 1) % n
            _face(kit, rows[r][i], rows[r][j], rows[r + 1][j], broken)
            _face(kit, rows[r][i], rows[r + 1][j], rows[r + 1][i], broken)
    for end: Array in [[rows[-1], 1.0, 0.0], [rows[0], -1.0, 1.0]]:
        var ring: PackedVector3Array = end[0]
        var flat := PackedVector2Array()
        for p in ring:
            flat.append(Vector2(p.x, p.z))
        var order := Geometry2D.triangulate_polygon(flat)
        for t in range(0, order.size(), 3):
            var a := ring[order[t]]
            var b := ring[order[t + 1]]
            var c := ring[order[t + 2]]
            if (c - a).cross(b - a).y * float(end[1]) < 0.0:
                _face(kit, a, c, b, end[2])
            else:
                _face(kit, a, b, c, end[2])
    var shape := kit.commit()
    shape.surface_set_material(0, _debris_paint)
    return shape


## 割れ口の段。下から: 高さの割合、内側への寄せ
func _steps() -> Array:
    return [[0.0, 0.05], [0.12, 0.0], [0.42, 0.0], [0.50, 0.045], [0.90, 0.02], [1.0, 0.07]]


## 衝撃波。歯の数、高さ、傾きは同じ。先までなめらかな曲線で細くなる
func _wave_band() -> ArrayMesh:
    const TEETH := 34
    const STEPS := 16
    var dice := RandomNumberGenerator.new()
    dice.seed = 5
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    var skirt := TEETH * 10
    for i in skirt:
        var a := float(i) / skirt
        var b := float(i + 1) / skirt
        for p: Vector2 in [Vector2(a, 0.0), Vector2(b, 0.0), Vector2(b, 0.22), Vector2(a, 0.0), Vector2(b, 0.22), Vector2(a, 0.22)]:
            _wave_point(kit, p.x, p.y, 0.0, 1.0, 0.8)
    for i in TEETH:
        var tall := 0.28 + pow(dice.randf(), 2.2) * 0.72
        var wide := (0.95 + tall * 2.1) / TEETH
        var middle := (i + dice.randf_range(-0.35, 0.35)) / TEETH
        var lean := wide * dice.randf_range(-0.35, 0.35)
        var last := dice.randf()
        for side: float in [-1.0, 1.0]:
            var shade := 0.45 if side < 0.0 else 0.88
            for k in STEPS:
                var a := _tooth(float(k) / STEPS)
                var b := _tooth(float(k + 1) / STEPS)
                var ua := middle + wide * side * a.x + lean * a.y
                var ub := middle + wide * side * b.x + lean * b.y
                var core_a := middle + lean * a.y
                var core_b := middle + lean * b.y
                var quad: Array = [Vector2(ua, a.y), Vector2(core_a, a.y), Vector2(core_b, b.y), Vector2(ua, a.y), Vector2(core_b, b.y), Vector2(ub, b.y)]
                for p: Vector2 in quad.slice(0, 6 if k < STEPS - 1 else 3):
                    _wave_point(kit, p.x, p.y * tall, 0.10 * (1.0 - p.y), shade, last)
    return kit.commit()


## 歯の縁。20万版の5点を通る、なめらかな曲線。x=幅、y=高さ
static func _tooth(t: float) -> Vector2:
    const CURVE: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.56, 0.10), Vector2(0.27, 0.34), Vector2(0.11, 0.66), Vector2(0.0, 1.0)]
    var k := mini(int(t * 4.0), 3)
    var f := t * 4.0 - k
    var before := CURVE[k - 1] if k > 0 else CURVE[0] * 2.0 - CURVE[1]
    var after := CURVE[k + 2] if k < 3 else CURVE[4] * 2.0 - CURVE[3]
    var p := CURVE[k].cubic_interpolate(CURVE[k + 1], before, after, f)
    return Vector2(maxf(p.x, 0.0), clampf(p.y, 0.0, 1.0))


## ひび。通る道は同じ。間を4つに割り、細かく折れた割れ口にする
func _fissure(kit: SurfaceTool, path: PackedVector2Array, wide: float, end: float) -> void:
    var dice := RandomNumberGenerator.new()
    dice.seed = hash(path)
    var fine := PackedVector2Array()
    var parts := 4
    for i in path.size() - 1:
        var side := (path[i + 1] - path[i]).normalized().orthogonal()
        for k in parts:
            var p := path[i].lerp(path[i + 1], float(k) / parts)
            fine.append(p + side * wide * dice.randf_range(-0.22, 0.22) * (0.0 if k == 0 else 1.0))
    fine.append(path[-1])
    super(kit, fine, wide, end)
