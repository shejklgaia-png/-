extends RefCounted
## 核の結晶を、かけら(空間を種ごとに分けた形)へ割った1つの形を作る。1コマに1つずつ作るので、戦いの間に済む
const N := 28; const A := Vector3(1.5, 1.72, 1.5)
var seeds := PackedVector4Array(); var mat := ShaderMaterial.new(); var mesh: ArrayMesh; var ready := false; var c: Node; var b: Node3D
var ve := PackedVector3Array(); var no := PackedVector3Array(); var co := PackedColorArray(); var cu := PackedFloat32Array()
func _init(c_: Node) -> void:
    c = c_; b = c.boss; mat.shader = load("res://mega/heart.gdshader"); var r := RandomNumberGenerator.new(); r.seed = 41
    while seeds.size() < N:      # 近すぎない種を、表面に近い所へ多めにまく
        var d := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized() * pow(r.randf(), 0.42) * 0.88; var p := d * A; var ok := true
        for q in seeds: if Vector3(q.x, q.y, q.z).distance_to(p) < 0.62: ok = false
        if ok or r.randf() < 0.004: seeds.append(Vector4(p.x, p.y, p.z, 0.0))
func build(slow := true) -> void:
    var dirs := []; for i in 34: var y := 1.0 - 2.0 * (i + 0.5) / 34.0; var a := i * 2.39996; dirs.append(Vector3(sqrt(1.0 - y * y) * cos(a), y, sqrt(1.0 - y * y) * sin(a)))
    for i in N:
        cell(i, dirs)
        if slow: await c.ticked
        if c.over or not c.is_inside_tree(): return
    var r := RandomNumberGenerator.new(); r.seed = 7
    for i in 150:      # 細かいかけら
        var o := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized() * r.randf_range(0.5, 1.0) * A * 0.9; var z := 0.05 + 0.16 * pow(r.randf(), 2.0); var q := []; for k in 4: q.append(o + (Vector3([1, -1, 0.1, -0.2][k], [-0.5, -0.4, 1.3, -0.3][k], [-0.6, -0.5, 0.0, 1.0][k]) + Vector3(r.randf(), r.randf(), r.randf()) * 0.6) * z)
        for t in [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]:
            var n: Vector3 = (q[t[1]] - q[t[0]]).cross(q[t[2]] - q[t[0]]).normalized(); if n.dot((q[t[0]] as Vector3) - o) < 0.0: t = [t[0], t[2], t[1]]; n = -n
            for k in [t[0], t[2], t[1]]: ve.append(q[k]); no.append(n); co.append(Color(1, 1, 0)); cu.append_array([o.x, o.y, o.z, fposmod(i * 0.618034, 1.0)])
    var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = ve; ar[Mesh.ARRAY_NORMAL] = no; ar[Mesh.ARRAY_COLOR] = co; ar[Mesh.ARRAY_CUSTOM0] = cu
    mesh = ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); mesh.custom_aabb = AABB(Vector3(-22, -4, -26), Vector3(44, 26, 52))
    var s := seeds.duplicate(); s.resize(32); mat.set_shader_parameter("seeds", s); mat.set_shader_parameter("count", N)
    b.parts.kcore.mesh = mesh; b.parts.kcore.material_override = mat; b.parts.kcore.set_meta("sera_no_view_edges", true); ready = true
func cell(i: int, dirs: Array) -> void:
    var s := Vector3(seeds[i].x, seeds[i].y, seeds[i].z); var F := []; var h := 2.3
    for ax in 3: for sg in [1.0, -1.0]:
        var n := Vector3.ZERO; n[ax] = sg; var u := Vector3.ZERO; u[(ax + 1) % 3] = h; var v := Vector3.ZERO; v[(ax + 2) % 3] = h * sg; F.append([n, [n * h - u - v, n * h + u - v, n * h + u + v, n * h - u + v], 0.0])
    var o := range(N).filter(func(k): return k != i); o.sort_custom(func(p, q): return seeds[p].distance_squared_to(seeds[i]) < seeds[q].distance_squared_to(seeds[i]))
    for k in o: var q := Vector3(seeds[k].x, seeds[k].y, seeds[k].z); var n := (q - s).normalized(); F = cut(F, n, n.dot((q + s) * 0.5), 1.0)
    for d in dirs: var g: Vector3 = d; F = cut(F, g, sqrt(pow(g.x * A.x, 2) + pow(g.y * A.y, 2) + pow(g.z * A.z, 2)) * 0.985, 0.0)
    var rnd := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
    for f in F:
        for k in range(1, f[1].size() - 1):
            for v in [f[1][0], f[1][k + 1], f[1][k]]: ve.append(v); no.append(f[0]); co.append(Color(f[2], 0, 0)); cu.append_array([s.x, s.y, s.z, rnd])
## 凸の形を平面で切り、切り口をふさぐ
func cut(F: Array, n: Vector3, d: float, tag: float) -> Array:
    var any := false
    for f in F: for v in f[1]: if n.dot(v) > d + 1e-5: any = true; break
    if not any: return F
    var out := []; var rim := []
    for f in F:
        var p: Array = f[1]; var q := []
        for k in p.size():
            var a: Vector3 = p[k]; var z: Vector3 = p[(k + 1) % p.size()]; var da := n.dot(a) - d; var dz := n.dot(z) - d
            if da <= 0.0: q.append(a)
            if da * dz < 0.0: var m := a.lerp(z, da / (da - dz)); q.append(m); rim.append(m)
        if q.size() > 2: out.append([f[0], q, f[2]])
    var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized(); var w := n.cross(u); var m := Vector3.ZERO; var pts := []
    for v in rim: if pts.all(func(e): return (e as Vector3).distance_squared_to(v) > 1e-7): pts.append(v); m += v
    if pts.size() > 2: m /= pts.size(); pts.sort_custom(func(a, z): return atan2((a - m).dot(w), (a - m).dot(u)) < atan2((z - m).dot(w), (z - m).dot(u))); out.append([n, pts, tag])
    return out
func put(k: String, v: Variant) -> void: mat.set_shader_parameter(k, v)
