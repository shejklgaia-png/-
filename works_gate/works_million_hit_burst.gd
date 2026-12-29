extends "res://works_gate/works_hit_burst.gd"
## 100万版の剣の当たり。破片の数、向き、速さ、時間は20万版と同じ。1つ1つの形だけを細かくする。


## 斬れ目の光。両端へなめらかに細くなる
func _lens(kit: SurfaceTool, size: Vector2, kind: float, grow: float, tone: Color, front: float) -> void:
    const STEPS := 14
    kit.set_custom(1, Color(size.x * grow + (0.012 if grow > 1.0 else 0.0), size.y * (1.0 + (grow - 1.0) * 0.12), 0.0, kind))
    var row := func(k: int) -> Vector2:      # x=半分の幅、y=長さの位置。一番太い所は 0.05
        var y := float(k) / STEPS - 0.5
        var f := (y + 0.5) / 0.55 if y < 0.05 else (0.5 - y) / 0.45
        return Vector2(0.5 * f * (1.25 - 0.25 * f), y)
    for k in STEPS:
        var a: Vector2 = row.call(k)
        var b: Vector2 = row.call(k + 1)
        for p: Vector2 in [Vector2(-a.x, a.y), Vector2(-b.x, b.y), Vector2(b.x, b.y), Vector2(-a.x, a.y), Vector2(b.x, b.y), Vector2(a.x, a.y)]:
            _point(kit, Vector3(p.x, p.y, 0.0), tone, front)


## 破片。4つの面それぞれに、内側の平らな面と、縁の細い面取りを付ける
func _shard(kit: SurfaceTool, tones: Array, turn: int, ink_x: float, ink_y: float) -> void:
    var head := Vector3(0.0, 0.5, 0.0)
    var tail := Vector3(0.0, -0.5, 0.0)
    var left := Vector3(-0.5, 0.12, 0.0)
    var right := Vector3(0.5, 0.12, 0.0)
    var ridge := Vector3(0.08, 0.10, 0.5)
    for v: Vector3 in [tail, left, right, left, head, right]:
        _point(kit, Vector3(v.x * (1.0 + ink_x * 2.0), v.y * (1.0 + ink_y * 2.0), -0.2), INK, 0.0)
    var faces := [[tail, left, ridge, 1], [left, head, ridge, 0], [head, right, ridge, (1 + turn) % 3], [right, tail, ridge, 2]]
    for f: Array in faces:
        var hub: Vector3 = (f[0] + f[1] + f[2]) / 3.0
        var lift := (f[1] - f[0] as Vector3).cross(f[2] - f[0] as Vector3).normalized()
        lift = lift if lift.z > 0.0 else -lift
        var inner: Array[Vector3] = []
        for k in 3:
            inner.append((f[k] as Vector3).lerp(hub, 0.20) + lift * 0.02)
        for k in 3:
            _point(kit, inner[k], tones[f[3]], 0.0)
        for k in 3:
            var j := (k + 1) % 3
            var bright: Color = (tones[f[3]] as Color).lerp(tones[0], 0.45 if k == 0 else 0.15)
            for p: Vector3 in [f[k], f[j], inner[j], f[k], inner[j], inner[k]]:
                _point(kit, p, bright, 0.0)
