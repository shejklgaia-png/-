extends RefCounted
## 核の結晶。最初に斬られた所を中心に、ひびとかけらを決める。
## 1) hull(): 割れる前の形。すぐできる。 2) build(): 最初に斬られた後、かけらに割った形へ作り替える(見た目は同じ)。
## 飛び方は、かけらごとに先に計算して頂点に持たせ、heart.gdshader が時刻だけで動かす。描画はいつも1回
## 種とひびの地図(heart_map.bin)は、同じ道具 tools/mega_heart/bake_heart_map.py が一緒に作る。片方だけ替えない
const SEEDS: Array[float] = [0.194,0.134,1.417,0.024,0.203,1.427,-0.214,0.143,1.498,-0.184,-0.124,1.461,0.103,-0.214,1.444,0.563,0.717,1.001,0.112,0.642,1.274,-0.426,0.854,0.930,-0.631,0.439,1.197,-0.930,0.159,1.053,-0.577,-0.373,1.159,-0.354,-0.773,1.020,-0.040,-0.753,1.170,0.490,-0.753,1.000,0.715,-0.175,1.199,0.916,0.251,1.008,0.701,0.963,-0.144,-0.097,1.201,0.219,-0.659,1.080,-0.130,-1.042,0.511,0.400,-1.238,-0.010,-0.050,-1.117,-0.499,0.338,-0.762,-0.942,-0.128,0.078,-1.242,0.268,0.694,-1.036,-0.004,0.900,-0.684,0.393,1.208,0.010,0.030,1.153,0.435,0.282,0.209,0.699,-0.865,-0.691,0.712,-0.482,-0.714,0.222,-0.807,-0.550,-0.799,-0.584,0.203,-0.704,-0.872,0.736,-0.580,-0.582,0.788,0.073,-0.758,0.101,0.211,-1.100,-0.259,-0.259,-1.042,0.247,-0.062,-1.052,0.293,0.124,0.874,-0.313,0.188,0.821,-0.049,-0.431,0.752]
const OUTER := 38; const FIRST := 5      # 表面に出る種の数。はじめの5つは、斬られた所の小さなかけら(途中で抜け落ちる)
const A := Vector3(1.5, 1.72, 1.5); const G := 9.2; const FLOOR := -2.4; const DRAG := 4.2
var mat := ShaderMaterial.new(); var ready := false; var whole := false; var c: Node; var b: Node3D
var dirs := []; var face := Basis.IDENTITY; var seeds: Array[Vector3] = []; var rnd := RandomNumberGenerator.new()
var ve := PackedVector3Array(); var no := PackedVector3Array(); var uv := PackedVector2Array(); var c0 := PackedFloat32Array(); var c1 := PackedFloat32Array(); var c2 := PackedFloat32Array(); var c3 := PackedFloat32Array(); var u2 := PackedVector2Array(); var ix := PackedInt32Array(); var lut := []; var turn := Basis.IDENTITY
func _init(c_: Node) -> void:
    c = c_; b = c.boss; mat.shader = load("res://mega/heart.gdshader"); mat.set_shader_parameter("map", map()); mat.set_shader_parameter("relief", pic("heart_relief")); mat.set_shader_parameter("grain", pic("heart_grain"))
    for i in 34: var y := 1.0 - 2.0 * (i + 0.5) / 34.0; var a := i * 2.39996; dirs.append(Vector3(sqrt(1.0 - y * y) * cos(a), y, sqrt(1.0 - y * y) * sin(a)))
static var chart: Texture2D
## 凹凸の絵。relief=表のくぼみと欠け(地図と同じ向き) grain=割れ口の肌(繰り返し)。作り方は tools/mega_heart/bake_heart_relief.py
static var pics := {}
static func pic(k: String) -> Texture2D:
    if not pics.has(k): var im := Image.new(); im.load_webp_from_buffer(preload("res://boss_motion/glb_file.gd").bytes("res://mega/%s.bin" % k)); im.generate_mipmaps(); pics[k] = ImageTexture.create_from_image(im)
    return pics[k]
static func map() -> Texture2D:
    pic("heart_relief"); pic("heart_grain")
    if chart == null: var im := Image.new(); im.load_png_from_buffer(preload("res://boss_motion/glb_file.gd").bytes("res://mega/heart_map.bin")); chart = ImageTexture.create_from_image(im)
    return chart
func put(k: String, v: Variant) -> void: mat.set_shader_parameter(k, v)
func hull() -> void:
    clear(); for f in shell(): face_(f, [])      # ひびは地図から描く
    show_(); ready = true
## 外の面だけで囲んだ形: [向き, 角の並び, 切り口か]
func shell() -> Array:
    var F := []; var h := 2.3
    for ax in 3: for sg in [1.0, -1.0]:
        var n := Vector3.ZERO; n[ax] = sg; var u := Vector3.ZERO; u[(ax + 1) % 3] = h; var v := Vector3.ZERO; v[(ax + 2) % 3] = h * sg; F.append([n, [n * h - u - v, n * h + u - v, n * h + u + v, n * h - u + v], 0.0])
    for d in dirs: var g: Vector3 = d; F = cut(F, g, sqrt(pow(g.x * A.x, 2) + pow(g.y * A.y, 2) + pow(g.z * A.z, 2)) * 0.985, 0.0)
    return F
## at: 最初に斬られた所(結晶の座標)
func aim(at: Vector3) -> void:
    var z := at.normalized(); var x := Vector3.UP.cross(z).normalized(); face = Basis(x, z.cross(x), z); put("frame", face); seeds.clear()
    for i in SEEDS.size() / 3: seeds.append(face * Vector3(SEEDS[i * 3], SEEDS[i * 3 + 1], SEEDS[i * 3 + 2]))
## 割る計算は別の場所(スレッド)で進め、戦いのコマを止めない。まだ終わらないうちに核が砕ける時だけ、その場で待つ(slow=false)
var job := -1
func build(slow := true) -> void:
    if job < 0: job = WorkerThreadPool.add_task(split)
    while slow and not WorkerThreadPool.is_task_completed(job): await c.ticked; if whole: return
    if whole: return
    WorkerThreadPool.wait_for_task_completion(job); whole = true; if not c.over and is_instance_valid(b): show_()
func split() -> void:
    rnd.seed = 41; clear(); var F0 := shell(); turn = face.inverse(); chart_()
    for i in seeds.size():
        var q := cell(i, F0.duplicate()); if q[0].is_empty(): continue
        var C: Vector3 = q[1]; var r: float = q[2]; var w := path(i, C, r, i < FIRST, i >= OUTER); var g := (1.0 + i % 2) if i < FIRST else 0.0; var pcs := [q] if i < FIRST else shatter(i, q)
        for k in pcs.size():      # 同じ塊から出た物は、しばらく一緒に飛んでから離れる
            var o: Vector3 = pcs[k][1]; var z: float = pcs[k][2]; var id := fposmod((i * 5 + k) * 0.618034, 1.0); var ct := 0.13 * id if pcs.size() > 1 else 9.0; var at := [o.x, o.y, o.z, id, C.x, C.y, C.z, ct, w.v.x, w.v.y, w.v.z, rest(o, w, z, C, ct, id, g < 0.5), w.s.x, w.s.y, w.s.z, g]
            for f in pcs[k][0]: skin_(f, pcs[k][0], at)
    bits(); made = form()
## かけらをさらに割る。大きい物から、長い向きに沿って裂く。大小がまざり、細長くとがる
func shatter(i: int, whole_: Array) -> Array:
    rnd.seed = 300 + i * 11; var out := [whole_]; var u := (whole_[1] as Vector3).normalized()
    var near := u.dot(face.z); var big: float = whole_[2]      # 斬られた所の近くは細かく、離れるほど大きいまま残る
    for n in (16 if near > 0.72 else 9 if near > 0.45 else 3 if near > 0.0 else 1) + (1 if big > 0.60 else 0):
        out.sort_custom(func(a, z): return a[2] > z[2]); var q: Array = out.pop_at(0 if n % 3 == 0 or near > 0.72 and n % 3 == 1 else rnd.randi_range(out.size() / 2, out.size() - 1))      # 3回に2回は、もう小さい方をさらに割る。大、中、小がまざる
        if float(q[2]) < 0.10: out.append(q); continue
        var d := Vector3(rnd.randfn(), rnd.randfn(), rnd.randfn()); if n > 0 or i % 3 > 0: d -= u * d.dot(u) * 0.70
        d = d.normalized(); var h := d.dot(q[1] as Vector3) + (1.0 if rnd.randf() < 0.5 else -1.0) * rnd.randf_range(0.12, 0.42) * float(q[2]); for s in [1.0, -1.0]: var F := cut(q[0], d * s, h * s, 1.5); if F.size() > 3: out.append(size_(F))
    return out
## 1つのかけらの飛び方。小さいほど速く、よく回る。大きい物は重く、短く押し出されて落ちる
func path(i: int, o: Vector3, r: float, chip_: bool, deep: bool) -> Dictionary:
    rnd.seed = 900 + i * 7; var u := (o + Vector3(0, 0.10, 0)).normalized(); var front := u.dot(face.z); var sp := clampf(5.6 / r, 9.0, 21.0) * rnd.randf_range(0.7, 1.35)      # はじめの勢い。すぐ空気に止められ、あとは落ちる
    if chip_: sp = rnd.randf_range(6.0, 9.5)
    elif deep: sp *= 0.75
    var v := u * sp + Vector3(rnd.randf_range(-2.0, 2.0), rnd.randf_range(0.5, 4.0) + (0.0 if chip_ else 4.0 * maxf(0.0, front)), rnd.randf_range(-2.0, 2.0)); var ax := Vector3(rnd.randf_range(-1, 1), rnd.randf_range(-0.6, 0.6), rnd.randf_range(-1, 1)).normalized()
    return {"v": v, "s": ax * rnd.randf_range(0.7, 1.3) * clampf(1.7 / r, 1.5, 9.0)}
## 床か、真ん中の台に着く時刻。動きの式は heart.gdshader と同じ(見ている側は、最初に斬られた側とみなす)
func rest(o: Vector3, w: Dictionary, r: float, C := Vector3.INF, cut_ := 9.0, id := 0.0, big := false) -> float:
    var t := 0.0; var q := Vector3.ZERO if C == Vector3.INF else o - C; var c1_ := o - q; var u := q / maxf(q.length(), 0.001); var ax: Vector3 = (w.s as Vector3).normalized() if q != Vector3.ZERO else Vector3.UP
    var v: Vector3 = w.v; var S := (face.z * Vector3(1, 0, 1)).normalized(); var X := Vector3.UP.cross(S); var near_ := maxf(0.0, v.dot(S)); v += S * near_ * (-1.12 if big else -0.55) + X * near_ * (-0.45 if o.dot(X) < 0.0 else 0.45)
    while t < 3.0:
        t += 0.02; var p := c1_ + (q if q == Vector3.ZERO else q.rotated(ax, (w.s as Vector3).length() * minf(t, cut_))) + v * (1.0 - exp(-DRAG * t)) / DRAG + u * (1.4 + 2.2 * id) * maxf(0.0, t - cut_)
        var h := Vector2(p.x, p.z).length(); if p.y - G * 0.5 * t * t < (-1.50 - 0.12 * h if h < 1.4 else -2.1 if h < 1.75 else FLOOR) + r * 0.5: break
    return t
func clear() -> void: u2.clear(); ix.clear(); ve.clear(); no.clear(); uv.clear(); c0.clear(); c1.clear(); c2.clear(); c3.clear()
const STILL := [0.0, 0.0, 0.0, 0.5, 0.0, 0.0, 0.0, 9.0, 0.0, 0.0, 0.0, 9.0, 0.0, 0.0, 0.0, 0.0]
# ---------------------------------------------------------------- 割れ目のうねり
## 割れ目は平らな面ではなく、うねって角が立つ。となりどうしのかけらは同じ場所の同じずれを使うので、割れる前はぴったり合う。
## tools/mega_heart/bake_heart_map.py の warp() と同じ式(片方だけ替えない)。q は地図の向きの座標
static func tri(x: float) -> float: return absf(x - floorf(x) - 0.5) * 4.0 - 1.0
static func warp(q: Vector3) -> Vector3:
    return Vector3(0.034 * tri(0.93 * q.y + 0.31 * q.z + 0.05) + 0.015 * tri(2.31 * q.z - 1.10 * q.y + 0.4), 0.034 * tri(0.87 * q.z + 0.35 * q.x + 0.30) + 0.015 * tri(2.13 * q.x - 1.27 * q.z + 0.7), 0.034 * tri(1.01 * q.x + 0.27 * q.y + 0.65) + 0.015 * tri(2.47 * q.y - 0.93 * q.x + 0.2))
## 向きごとに、近い外の面を先に挙げておく(点ごとに34面を調べると遅い)
var skinp: Array[Plane] = []
func chart_() -> void:
    skinp.clear(); lut.clear(); for d in dirs: var g: Vector3 = d; skinp.append(Plane(g, sqrt(pow(g.x * A.x, 2) + pow(g.y * A.y, 2) + pow(g.z * A.z, 2)) * 0.985))
    for k in 1000:
        var u := Vector3((k % 10) - 4.5, (k / 10 % 10) - 4.5, (k / 100) - 4.5).normalized(); var o := range(skinp.size()); o.sort_custom(func(p, q): return skinp[p].d / maxf(0.01, skinp[p].normal.dot(u)) < skinp[q].d / maxf(0.01, skinp[q].normal.dot(u)))
        lut.append([skinp[o[0]], skinp[o[1]], skinp[o[2]], skinp[o[3]], skinp[o[4]]])
## p をどれだけずらすか。外の面の上では面に沿ってだけ動かし、面の角では動かさない(割れる前の形が変わらない)
func shift(p: Vector3) -> Vector3:
    var D := face * warp(turn * p); var u := p / maxf(0.001, maxf(absf(p.x), maxf(absf(p.y), absf(p.z)))); var s1 := 9.0; var s2 := 9.0; var n1 := Vector3.UP
    for q: Plane in lut[clampi(int(u.x * 4.999 + 5.0), 0, 9) + 10 * clampi(int(u.y * 4.999 + 5.0), 0, 9) + 100 * clampi(int(u.z * 4.999 + 5.0), 0, 9)]:
        var s := maxf(0.0, -q.distance_to(p))
        if s < s1: s2 = s1; s1 = s; n1 = q.normal
        elif s < s2: s2 = s
    if s1 < 0.2: var k := s1 / 0.2; D -= n1 * D.dot(n1) * (1.0 - k); D *= lerpf(minf(1.0, (s2 - s1) / 0.10), 1.0, k)
    return D
## かけらの面を、細かく割ってうねらせる。uv=(縁までの距離, 種類)  uv2: 表は(大きなひびまでの距離, 細かいひびまでの距離)、切り口は面の中の座標(貝殻のような波の中心から)
const FINE := 0.135
func skin_(f: Array, F: Array, at: Array) -> void:
    var p: Array = f[1]; var N_: Vector3 = f[0]; var out := float(f[2]) < 0.5; var m := Vector3.ZERO; for q in p: m += q
    m /= p.size(); var E := []; var R: Array[Vector3] = []; var big := 0.0
    for k in p.size():
        var a: Vector3 = p[k]; var z: Vector3 = p[(k + 1) % p.size()]; var l := a.distance_to(z); if l < 1e-4: continue
        var tag := 0.0
        if out:
            for g in F: if g[2] > 0.5 and absf((g[0] as Vector3).dot(a - g[1][0])) < 2e-4 and absf((g[0] as Vector3).dot(z - g[1][0])) < 2e-4: tag = g[2]; break
        var e := (z - a) / l; E.append([a, e, l, tag, (m - a - e * (m - a).dot(e)).length()]); var c_ := maxi(1, ceili(l / FINE)); for j in c_: R.append(a.lerp(z, float(j) / c_)); big = maxf(big, l)
    var M := R.size(); if M < 3: return
    var rings := [0.0] if big < 0.30 else [0.52, 0.0] if big < 0.75 or out else [0.70, 0.36, 0.0]; var P: Array[Vector3] = R.duplicate(); for t in rings: if t > 0.0: for q in R: P.append(m.lerp(q, t))
    P.append(m); var base := ve.size(); var pos := PackedVector3Array(); var nn := PackedVector3Array(); nn.resize(P.size()); var u := N_.cross(Vector3.UP if absf(N_.y) < 0.9 else Vector3.RIGHT).normalized(); var w := N_.cross(u); var seat := m + u * ((at[3] as float) - 0.5) * big * 1.5 + w * (fposmod((at[3] as float) * 7.7, 1.0) - 0.5) * big * 1.5
    for i in P.size():
        var q: Vector3 = P[i]; pos.append(q + shift(q)); var edge := 9.0; var c1_ := 9.0; var c2_ := 9.0
        for e in E:
            var h: Vector3 = q - e[0]; var x: float = h.dot(e[1]); var d := absf(((e[1] as Vector3).cross(N_)).dot(h)); edge = minf(edge, d)
            if out and e[3] > 0.5:
                d = (h - (e[1] as Vector3) * clampf(x, 0.0, e[2])).length()
                if e[3] < 1.2: c1_ = minf(c1_, d)
                else: c2_ = minf(c2_, d)
        uv.append(Vector2(edge, 0.0 if out else 1.0)); u2.append(Vector2(c1_, c2_) if out else Vector2((q - seat).dot(u), (q - seat).dot(w)))
    var tris := PackedInt32Array(); var last := P.size() - 1; var levels := (P.size() - 1) / M
    for g in levels:
        for k in M:
            var a := g * M + k; var b_ := g * M + (k + 1) % M
            if g == levels - 1: tris.append_array([last, b_, a])
            else: tris.append_array([a, a + M, b_]); tris.append_array([b_, a + M, b_ + M])
    if out: for i in P.size(): nn[i] = N_
    else:
        for k in range(0, tris.size(), 3):
            var g := (pos[tris[k + 2]] - pos[tris[k]]).cross(pos[tris[k + 1]] - pos[tris[k]]); for j in 3: nn[tris[k + j]] += g
        for i in P.size(): nn[i] = (nn[i].normalized() + N_ * 0.15).normalized() if nn[i].dot(N_) > 0.0 else N_
    ve.append_array(pos); no.append_array(nn); for i in P.size(): c0.append_array(at.slice(0, 4)); c1.append_array(at.slice(4, 8)); c2.append_array(at.slice(8, 12)); c3.append_array(at.slice(12, 16))
    for t in tris: ix.append(base + t)
## 面を、真ん中から扇に張る。uv.x=縁までの距離(縁の光に使う)  uv.y=種類(0 表 1 切り口 2 細かいかけら 3 芯 4 きらめき)
func face_(f: Array, at: Array) -> void:
    var p: Array = f[1]; var m := Vector3.ZERO; for q in p: m += q
    m /= p.size()
    for k in p.size():
        var a: Vector3 = p[k]; var z: Vector3 = p[(k + 1) % p.size()]; if a.distance_squared_to(z) < 1e-8: continue
        var e := (z - a).normalized(); var d := (m - a - e * (m - a).dot(e)).length(); point(m, f[0], d, f[2], at); point(z, f[0], 0.0, f[2], at); point(a, f[0], 0.0, f[2], at)
func point(p: Vector3, n: Vector3, edge: float, kind: float, at: Array) -> void:
    var q := at if at.size() == 16 else STILL; ix.append(ve.size()); u2.append(Vector2(9, 9)); ve.append(p); no.append(n); uv.append(Vector2(edge, kind)); c0.append_array(q.slice(0, 4)); c1.append_array(q.slice(4, 8)); c2.append_array(q.slice(8, 12)); c3.append_array(q.slice(12, 16))
## 細かいかけら(砕けた時の破片と、斬るたびにこぼれる欠片)と、真ん中で光る芯
func bits() -> void:
    rnd.seed = 7
    for i in 560:
        var spark := i >= 330; var u := (face * Vector3(rnd.randfn(), rnd.randfn(), rnd.randfn() + 0.25)).normalized(); var o := u * rnd.randf_range(0.45, 1.0) * 1.45; var z := 0.045 + 0.11 * pow(rnd.randf(), 2.5); if spark: z = rnd.randf_range(0.022, 0.05)
        var v := u * (3.5 + 24.0 * pow(rnd.randf(), 1.7)) * (0.75 if z > 0.14 else 1.0) + Vector3(rnd.randf_range(-3, 3), rnd.randf_range(0.5, 8.0), rnd.randf_range(-3, 3)); var w := {"v": v}; var ax := Vector3(rnd.randfn(), rnd.randfn(), rnd.randfn()).normalized() * rnd.randf_range(6.0, 15.0)
        (flake if i % 5 < 2 else sliver).call(o, z, [o.x, o.y, o.z, rnd.randf(), o.x, o.y, o.z, 9.0, v.x, v.y, v.z, rest(o, w, z), ax.x, ax.y, ax.z, 0.0], 2.0)
    for i in 110:      # 最後まで舞う、細かいきらめき
        var u := Vector3(rnd.randfn(), rnd.randfn() + 0.3, rnd.randfn()).normalized(); var o := u * rnd.randf_range(0.3, 1.4); var v := u * rnd.randf_range(1.5, 11.0) + Vector3(0, rnd.randf_range(0.0, 3.0), 0); var ax := Vector3(rnd.randfn(), rnd.randfn(), rnd.randfn()).normalized() * rnd.randf_range(3.0, 8.0)
        sliver(o, rnd.randf_range(0.011, 0.028), [o.x, o.y, o.z, rnd.randf(), o.x, o.y, o.z, 9.0, v.x, v.y, v.z, 9.0, ax.x, ax.y, ax.z, 0.0], 4.0)
    for i in 84:      # 斬るたびに: 2組を交互に使う(c3.w = 3 か 4)。v は、斬られた面から見た飛び方
        var z := 0.035 + 0.075 * pow(rnd.randf(), 2.0); var ax := Vector3(rnd.randfn(), rnd.randfn(), rnd.randfn()).normalized() * rnd.randf_range(6.0, 16.0); var o := Vector3(rnd.randf_range(-0.28, 0.28), rnd.randf_range(-0.10, 0.10), 0)
        (flake if i % 4 < 2 else sliver).call(Vector3.ZERO, z, [o.x, o.y, o.z, rnd.randf(), 0, 0, 0, 9.0, rnd.randf_range(-2.8, 2.8), rnd.randf_range(-0.6, 3.4), rnd.randf_range(1.2, 4.6), 9.0, ax.x, ax.y, ax.z, 3.0 + i % 2], 2.0)
    for d in dirs:      # 芯: ひびの奥から見える光の玉
        var x := (d as Vector3).cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * 0.32; var y := x.cross(d); face_([d, [d * 0.78 + x + y, d * 0.78 + x - y, d * 0.78 - x - y, d * 0.78 - x + y], 3.0], STILL)
## ひびの縁からはがれる、貝殻のような薄いかけら
func flake(o: Vector3, z: float, at: Array, kind: float) -> void:
    z = minf(z * 0.8, 0.055)
    var g := Basis(Vector3(rnd.randfn(), rnd.randfn(), rnd.randfn()).normalized(), rnd.randf_range(0, TAU)); var k := rnd.randi_range(5, 7); var R: Array[Vector3] = []; var ph := rnd.randf() * TAU; for i in k: var a := ph + TAU * (i + rnd.randf_range(-0.3, 0.3)) / k; R.append(g * Vector3(cos(a) * rnd.randf_range(1.1, 1.9), 0.0, sin(a) * rnd.randf_range(0.8, 1.3)) * z)
    var T_ := g * Vector3(0.2, 0.42, 0.1) * z; var B_ := g * Vector3(-0.1, -0.12, 0.0) * z
    for i in k:
        var a: Vector3 = R[i]; var b_: Vector3 = R[(i + 1) % k]
        for t in [[T_, a, b_], [B_, b_, a]]:
            var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized(); if n.dot(t[0] - (T_ + B_) * 0.5) < 0.0: n = -n; t = [t[0], t[2], t[1]]
            for j in [0, 2, 1]: point(o + t[j], n, 0.0, kind, at)
## 細長い、とがったかけら
func sliver(o: Vector3, z: float, at: Array, kind: float) -> void:
    var g := Basis(Vector3(rnd.randfn(), rnd.randfn(), rnd.randfn()).normalized(), rnd.randf_range(0, TAU)); var L := rnd.randf_range(1.3, 3.8); var q := [g * Vector3(-0.55, 0, -0.35) * z, g * Vector3(0.6, 0.1, -0.3) * z, g * Vector3(0.05, 0.0, 0.6) * z, g * Vector3(rnd.randf_range(-0.4, 0.4), L, 0.1) * z]
    for t in [[0, 1, 2], [0, 3, 1], [1, 3, 2], [2, 3, 0]]:
        var n: Vector3 = (q[t[1]] - q[t[0]]).cross(q[t[2]] - q[t[0]]).normalized(); if n.dot((q[t[0]] + q[t[1]] + q[t[2]]) / 3.0 - (q[0] + q[1] + q[2] + q[3]) / 4.0) < 0.0: t = [t[0], t[2], t[1]]; n = -n
        for k in [t[0], t[2], t[1]]: point(o + q[k], n, 0.0, kind, at)
## 頂点をまとめて形にする。かけらに割った形は点が多いので、別の場所(スレッド)で作り終えてから渡す
var made: ArrayMesh = null
func form() -> ArrayMesh:
    var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = ve; ar[Mesh.ARRAY_NORMAL] = no; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_TEX_UV2] = u2; ar[Mesh.ARRAY_INDEX] = ix; ar[Mesh.ARRAY_CUSTOM0] = c0; ar[Mesh.ARRAY_CUSTOM1] = c1; ar[Mesh.ARRAY_CUSTOM2] = c2; ar[Mesh.ARRAY_CUSTOM3] = c3; var fl := 0
    for s in [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT]: fl |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << s
    var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar, [], {}, fl); mesh.custom_aabb = AABB(Vector3(-22, -4, -26), Vector3(44, 26, 52)); return mesh
func show_() -> void:
    b.parts.kcore.mesh = made if made != null else form(); made = null; clear()
    b.parts.kcore.material_override = mat; b.parts.kcore.set_meta("sera_no_view_edges", true)
## i番目の種のかけら: [面, 真ん中, 大きさ]
func cell(i: int, F: Array) -> Array:
    var s := seeds[i]; var o := range(seeds.size()).filter(func(k): return k != i); o.sort_custom(func(p, q): return seeds[p].distance_squared_to(s) < seeds[q].distance_squared_to(s))
    for k in o:
        var q: Vector3 = seeds[k]; var far := 0.0; for f in F: for v in f[1]: far = maxf(far, (v as Vector3).distance_squared_to(s))
        if q.distance_squared_to(s) > 4.0 * far: break      # これより遠い種は、もう届かない
        var n := (q - s).normalized(); F = cut(F, n, n.dot((q + s) * 0.5), 1.0)
    return size_(F)
func size_(F: Array) -> Array:
    var m := Vector3.ZERO; var w := 0.0; var r := 0.0
    for f in F: for v in f[1]: m += v; w += 1.0
    m /= maxf(w, 1.0); for f in F: for v in f[1]: r += (v as Vector3).distance_to(m)
    return [F, m, r / maxf(w, 1.0)]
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
