extends Node3D
## 重機の外に付いている大クレーンと大鉤が、核の部屋の壁を破って、外から襲ってくる。ガーディアンの体力が4割を切ってから。
## 床に輪は描かない。先に警報が鳴り、壁の向こうから2度ぶつかる音がして、鉄板が内側へ膨らみ、裂け目から外の光が漏れる。その光の筋が、狙われた床を照らす。
## 0.4秒前に狙いが止まり、壁を破って突っ込む。破れた穴と外の光は、そのまま残る。
const FLOOR := 5.0; const TELL := 1.25; 
## 穴の場所 [中心, 部屋の内側を向く向き, 腕の大きさ]。奥の左右、横のあばら骨の間、手前の左右。画面に入っている所を先に使う
const SPOT := [[Vector3(6.1, 13.1, 13.0), Vector3(-0.50, -0.10, -0.87), 1.72], [Vector3(9.05, 10.8, -0.45), Vector3(-1, 0, 0), 1.0], [Vector3(9.05, 10.0, 4.45), Vector3(-1, 0, 0), 1.0], [Vector3(5.4, 13.0, -9.5), Vector3(-0.2, -0.05, 1), 1.6]]
const JIB := 12.0; const LATTICE := 9.5      # 部品の原点から先端まで
var c: Node; var b: Node3D; var fx: Node3D; var show: Node; var job := 0; var holes: Array = []; var rams: Array = []; var hook_ := {}; var was := ""; var spot := -1; var n_ := 0

func setup(c_: Node) -> void:
    c = c_; b = c.boss; fx = c.fx; show = c.show; (b.parts.in_core.get_parent() as Node3D).add_child(self)
    for i in 8: holes.append(hole(1.0 if i % 2 == 0 else -1.0, SPOT[i / 2], i))
    for q in [["hc_jib", JIB], ["crane_jib", LATTICE]]: rams.append({"n": mk(q[0]), "l": q[1], "busy": false})
    hook_ = {"n": mk("hc_hook"), "busy": false, "rope": [mk("u_cable"), mk("u_cable")]}
    var core := mk("hc_in"); core.reparent(rams[0].n, false); var bx: AABB = core.mesh.get_aabb(); core.position.z = JIB + 0.55 - bx.end.z      # 中の腕が少し突き出て、先端をふさぐ
    for q in rams: q.n.visible = false
    rig(false); c.sun_map.cast(self)
## 外の部品を、部屋の中の明かりで見える材質で持つ
func mk(k: String) -> MeshInstance3D:
    var n := MeshInstance3D.new(); n.mesh = b.parts[k].mesh; n.material_override = b.mats.in_arm0.duplicate(); (n.material_override as ShaderMaterial).set_shader_parameter("dim", 0.82); add_child(n); return n
func rig(v: bool) -> void: hook_.n.visible = v; for r in hook_.rope: r.visible = v

# ---- 穴
func hole(sx: float, q_: Array, i: int) -> Dictionary:
    var o: Vector3 = q_[0] * Vector3(sx, 1, 1); var z: Vector3 = (q_[1] * Vector3(sx, 1, 1)).normalized(); var x := Vector3.UP.cross(z).normalized(); var h := {"o": o, "k": q_[2], "open": false, "busy": false, "bend": 0.0, "bs": Basis(x, z.cross(x), z), "pet": []}      # bs.z = 部屋の内側
    var n := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE * 6.0; n.mesh = q; var m := ShaderMaterial.new(); m.shader = load("res://mega/breach.gdshader"); m.set_shader_parameter("seed", float(i) + 1.0); n.material_override = m; n.set_meta("sera_no_view_edges", true); n.transform = Transform3D(h.bs, o); n.visible = false; add_child(n); h["disc"] = n; h["m"] = m
    for k in 6: var p := mk("flap_%d" % ((k + i) % 6)); p.visible = false; (p.material_override as ShaderMaterial).set_shader_parameter("dim", 1.7); h.pet.append(p)
    h.merge(beam(i)); return h
## 穴から差し込む外の光: 床の丸い光と、光の筋
func beam(_i: int) -> Dictionary:
    var o := {}
    for k in ["pool", "ray"]:
        var n := MeshInstance3D.new(); var m := ShaderMaterial.new(); m.shader = load("res://mega/beam.gdshader"); m.set_shader_parameter("cone", 1.0 if k == "ray" else 0.0); m.set_shader_parameter("tint", Color(1.0, 0.84, 0.62)); m.render_priority = 3; n.material_override = m; n.set_meta("sera_no_view_edges", true); n.visible = false; add_child(n); o[k] = n
        if k == "pool": var p := PlaneMesh.new(); p.size = Vector2.ONE * 2.0; n.mesh = p
        else: var q := CylinderMesh.new(); q.top_radius = 0.16; q.bottom_radius = 1.0; q.height = 1.0; q.cap_top = false; q.cap_bottom = false; q.radial_segments = 20; q.rings = 0; n.mesh = q
    return o
## 光を、from から床の at へ当てる。r=床の光の半径, k=明るさ
func shine(q: Dictionary, from: Vector3, at: Vector3, r: float, k: float) -> void:
    for n in ["pool", "ray"]: q[n].visible = k > 0.01; (q[n].material_override as ShaderMaterial).set_shader_parameter("power", k)
    if k <= 0.01: return
    var y: float = FLOOR + (0.13 if Vector2(at.x, at.z - 2.0).length() < 4.35 else 0.03); var d := at - from; var u := Vector2(d.x, d.z); var sl := clampf(u.length() / maxf(absf(d.y), 0.5), 0.0, 1.4); q.pool.transform = Transform3D(Basis(Vector3.UP, atan2(u.x, u.y)).scaled_local(Vector3(r, 1, r * (1.0 + 0.45 * sl))), Vector3(at.x, y, at.z))
    var z := d.normalized(); var x := z.cross(Vector3.UP if absf(z.y) < 0.98 else Vector3.RIGHT).normalized(); q.ray.transform = Transform3D(Basis(x * r, -d, x.cross(-z).normalized() * r), from + d * 0.5)
## 破れた鉄板。v: 0=壁の面に閉じている 〜 1=内側へめくれ返った
func petals(h: Dictionary, v: float, jit := 0.0) -> void:
    h.bend = v
    for k in 6:
        var n: MeshInstance3D = h.pet[k]; var a := TAU * (k + 0.5) / 6.0 + 0.2 * sin(k * 5.1 + h.o.z); var s: float = [0.92, 1.05, 0.84, 1.0, 0.88, 0.96][k]; var rad: Vector3 = h.bs * Vector3(cos(a), sin(a), 0); var inn: Vector3 = h.bs.z; var th := lerpf(0.0, 1.62 + 0.30 * sin(k * 2.7), v) + jit * sin(k * 9.0 + c.T * 80.0)
        var z := (-rad * cos(th) + inn * sin(th)).normalized(); var y := (inn * cos(th) + rad * sin(th)).normalized(); var bx: AABB = n.mesh.get_aabb(); var sc := s * 2.7 / bx.size.z; var B_ := Basis(y.cross(z), y, z)
        n.transform = Transform3D(B_ * sc, h.o + rad * 2.35 + inn * 0.12) * Transform3D(Basis.IDENTITY, -Vector3(bx.get_center().x, bx.position.y, bx.position.z)); n.visible = v > 0.0
func thud(h: Dictionary, k: float) -> void:
    c.snd("slam", 0.55 + 0.35 * k); c.snd("creak", 0.7 * k); b.s.shake = maxf(b.s.shake, 0.22 + 0.25 * k); var o: Vector3 = h.o + h.bs.z * 0.3
    fx.spark(b.W(o), b.transform.basis * (h.bs.z * 5.0), int(10 + 14 * k), 7.0); fx.shards(b.W(o), int(2 + 4 * k), 0.16, 4.0); for i in 2: fx.steam(b.W(o + Vector3(0, 1.2 - 2.4 * i, 0)), b.transform.basis * (h.bs.z * 2.4), 0.34)
func burst(h: Dictionary) -> void:
    var o: Vector3 = h.o + h.bs.z * 0.5; var first: bool = not h.open; h.open = true; h.m.set_shader_parameter("open", 1.0); c.snd("break", 1.0 if first else 0.5); c.snd("slam", 1.0); b.s.shake = maxf(b.s.shake, 1.0 if first else 0.55)
    if not first: fx.spark(b.W(o), b.transform.basis * (h.bs.z * 7.0), 18, 8.0); return
    c.snd("boom", 0.8); fx.shards(b.W(o), 16, 0.42, 10.0); fx.spark(b.W(o), b.transform.basis * (h.bs.z * 9.0), 40, 12.0); for i in 5: var a := TAU * i / 5.0; fx.add_puff(b.W(o + h.bs * Vector3(cos(a), sin(a), 0) * 1.7), b.transform.basis * (h.bs.z * 5.5 + h.bs * Vector3(cos(a), sin(a), 0) * 2.0), 0.55, 0.8, fx.dust_col, false, 2.2)
    var j := job; var t := 0.0; while t < 0.55 and is_inside_tree(): t += c.DT; petals(h, lerpf(0.16, 1.0, 1.0 - exp(-t * 11.0) * cos(t * 26.0)), 0.05 * exp(-t * 6.0)); await c.ticked
    if j == job or h.open: petals(h, 1.0)
## 前ぶれ。狙いを追いながら、壁が膨らむ。0.4秒前に狙いが止まる。戻り値は狙った床の点。途中で止められたら INF
func herald(h: Dictionary, tell: float, lim: Vector3, each := Callable()) -> Vector3:
    var j := job; var g: int = c.gen; var P: Vector3 = aim_(lim); var t := 0.0; var beat := 0; c.snd("alarm", 1.0); h.disc.visible = true
    while t < tell:
        var u := t / tell; if fmod(t, 0.31) < c.DT: c.snd("alarm", 0.75)
        if t < tell - 0.40: P = P.lerp(aim_(lim), 1.0 - exp(-8.0 * c.DT))
        if beat == 0 and u > 0.08 or beat == 1 and u > 0.42 or beat == 2 and u > 0.72: thud(h, [0.35, 0.65, 1.0][beat]); beat += 1
        if not h.open: h.m.set_shader_parameter("crack", [0.0, 0.42, 0.75, 1.0][beat]); petals(h, [0.0, 0.05, 0.10, 0.16][beat] + 0.05 * maxf(0.0, sin(u * 60.0)) * u, 0.02)
        if each.is_valid(): each.call(u)
        var lit := smoothstep(0.10, 0.30, u); shine(h, h.o, P, lerpf(2.0, 1.4, smoothstep(0.3, 0.9, u)), (1.15 if t < tell - 0.40 else 1.6) * lit); t += c.DT; await c.ticked
        if not alive(j, g):
            if not h.open: h.disc.visible = false; petals(h, 0.0)
            shine(h, h.o, day(h), 2.2, 0.35 if h.open else 0.0); return Vector3.INF
    return P
func aim_(lim: Vector3) -> Vector3: var p: Vector3 = c.me(); return Vector3(clampf(p.x, -lim.x, lim.x), FLOOR, clampf(p.z, -6.3, lim.z))
func day(h: Dictionary) -> Vector3: var p: Vector3 = h.o + h.bs.z * 5.0; return Vector3(p.x, FLOOR, p.z)      # 穴から差し込んだままの光が落ちる所
func alive(j: int, g: int) -> bool: return j == job and g == c.gen and not c.over
func done_(h: Dictionary) -> void: shine(h, h.o, day(h), 2.2, 0.35); h.busy = false

# ---- 大クレーンの腕
## 先端が tip に来るよう、穴を通して置く
func put(q: Dictionary, h: Dictionary, tip: Vector3) -> void:
    var u: Vector3 = (tip - h.o).normalized(); var x := Vector3.UP.cross(u).normalized(); q.n.transform = Transform3D(Basis(x, u.cross(x), u) * float(h.k), tip - u * float(q.l) * float(h.k)); q.n.visible = true
## 腕の、床に近い所に触れているか
func touch(h: Dictionary, tip: Vector3, r: float) -> bool:
    var a := Vector2(tip.x, tip.z); var u: Vector3 = tip - h.o; var low := tip - u * clampf(2.3 / maxf(-u.y, 0.1), 0.0, 1.0); var z := Vector2(low.x, low.z); var p := Vector2(c.me().x, c.me().z); return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, z)) < r + 0.35
## 突き: 壁を破った腕が、照らされた床へまっすぐ突き刺さる
func ram(h: Dictionary, tell := TELL) -> void:
    var q: Dictionary = rams[0]; q.busy = true; h.busy = true; var j := job; var g: int = c.gen; var P := await herald(h, tell, Vector3(6.2, 0, 6.6)); if P == Vector3.INF: q.busy = false; h.busy = false; return
    burst(h); var Z := P + Vector3(0, 0.55, 0); var u: Vector3 = (Z - h.o).normalized(); var a: Vector3 = h.o - u * 3.0; var t := 0.0; c.snd("swing", 1.0); var hit := false
    while t < 0.20: t += c.DT; put2(q, h, a.lerp(Z, pow(clampf(t / 0.20, 0, 1), 1.5)), u); await c.ticked
    fx.slam(b.W(P), 1.9); fx.shards(b.W(P + Vector3(0, 0.3, 0)), 12, 0.32, 9.0); c.snd("slam", 1.0); c.snd("clank", 1.0); b.s.shake = maxf(b.s.shake, 0.9)
    if alive(j, g) and (c.flat(c.me(), P) < 1.9 + 0.35 or touch(h, Z, 1.1)): hit = true; c.struck_by(push(h, P), 32.0)
    t = 0.0
    while t < 0.75 and alive(j, g): t += c.DT; put2(q, h, Z + Vector3(0, 0.10 * sin(t * 48.0) * exp(-t * 6.0), 0), u); await c.ticked
    fx.shards(b.W(P), 5, 0.2, 4.5); await pull(q, h, Z, u); q.busy = false; done_(h)
func put2(q: Dictionary, h: Dictionary, tip: Vector3, u: Vector3) -> void: var x := Vector3.UP.cross(u).normalized(); q.n.transform = Transform3D(Basis(x, u.cross(x), u) * float(h.k), tip - u * float(q.l) * float(h.k)); q.n.visible = (tip - (h.o as Vector3)).dot(u) > -2.9
func pull(q: Dictionary, h: Dictionary, tip: Vector3, u: Vector3) -> void:
    var L: float = (tip - (h.o as Vector3)).length() + 3.2; var t := 0.0; c.snd("winch", 1.0); c.snd("drag", 0.6)
    while t < 0.95: t += c.DT; put2(q, h, tip - u * L * pow(clampf(t / 0.95, 0, 1), 1.7) + Vector3(0, 0.25 * minf(1.0, t * 6.0), 0), u); await c.ticked; if not is_inside_tree(): return
    q.n.visible = false
## 弾き出す向き: 腕の線から見て、セラのいる側へ
func push(h: Dictionary, P: Vector3) -> Vector3:
    var u: Vector3 = ((P - h.o) * Vector3(1, 0, 1)).normalized(); var r := Vector3(-u.z, 0, u.x); var d: float = (c.me() - P).dot(r); return r * (signf(d) if absf(d) > 0.05 else (1.0 if (-P).dot(r) > 0.0 else -1.0)) + u * 0.3
## 薙ぎ: 腕の先がセラの脇へ落ち、一拍おいて、床を削りながら横へ薙ぐ
func rake(h: Dictionary, tell := TELL) -> void:
    var q: Dictionary = rams[1]; q.busy = true; h.busy = true; var j := job; var g: int = c.gen; var P := await herald(h, tell, Vector3(5.4, 0, 5.0)); if P == Vector3.INF: q.busy = false; h.busy = false; return
    burst(h); var to: Vector3 = ((P - h.o) * Vector3(1, 0, 1)).normalized(); var r := Vector3(-to.z, 0, to.x); if (P + r * 3.6).length() > (P - r * 3.6).length(): r = -r      # 広い側から薙ぐ
    var A := lim_(P + r * 3.6) + Vector3(0, 0.5, 0); var Z := lim_(P - r * 4.4) + Vector3(0, 0.5, 0); var u: Vector3 = (A - h.o).normalized(); var a: Vector3 = h.o - u * 3.0; var t := 0.0; c.snd("swing", 0.9)
    while t < 0.22: t += c.DT; put2(q, h, a.lerp(A, pow(clampf(t / 0.22, 0, 1), 1.5)), u); await c.ticked
    fx.slam(b.W(Vector3(A.x, FLOOR, A.z)), 1.3); fx.shards(b.W(A), 8, 0.28, 7.0); c.snd("slam", 0.9); c.snd("clank", 0.8); b.s.shake = maxf(b.s.shake, 0.6); if alive(j, g) and touch(h, A, 1.0): c.struck_by(-r, 28.0)
    t = 0.0
    while t < 0.42 and alive(j, g):
        t += c.DT; put(q, h, A + Vector3(0, 0.05, 0) + r * 0.55 * smoothstep(0.05, 0.40, t))
        if c.tick_n % 5 == 0: fx.spark(b.W(A), Vector3.UP * 2.0, 4, 5.0)      # 一度、逆へ引いて溜める
        await c.ticked
    t = 0.0; var hit := false; var T_ := clampf(A.distance_to(Z) / 15.0, 0.40, 0.62); var w := A + r * 0.55; c.snd("swing", 1.0); c.snd("drag", 1.0)
    while t < T_ and alive(j, g):
        t += c.DT; var f := clampf(t / T_, 0, 1); f = lerpf(f, smoothstep(0.0, 1.0, f), 0.6); w = (A + r * 0.55).lerp(Z, f); put(q, h, w)
        if c.tick_n % 2 == 0: fx.spark(b.W(w), b.transform.basis * (Vector3(0, 1.5, 0) - r * 7.0), 6, 8.0); fx.dust(b.W(Vector3(w.x, FLOOR, w.z)), 0.8, 2)
        if not hit and touch(h, w, 1.0): hit = true; c.struck_by(-r, 28.0)
        await c.ticked
    await wait_(0.18); await pull(q, h, w, (w - h.o).normalized()); q.busy = false; done_(h)
func lim_(p: Vector3) -> Vector3: return Vector3(clampf(p.x, -7.0, 7.0), FLOOR, clampf(p.z, -7.4, 8.4))
func wait_(s: float) -> void: var t := 0.0; while t < s: t += c.DT; await c.ticked

# ---- 大鉤
func hang(o: Vector3, n: Vector3, h: Dictionary) -> void:
    var bs := Basis(Quaternion(Vector3.UP, n)); bs = bs * Basis(Vector3.UP, atan2(h.bs.z.x, h.bs.z.z) + PI * 0.5); hook_.n.transform = Transform3D(bs * 0.86, o); hook_.n.visible = true
    for i in 2:
        var a: Vector3 = hook_.n.transform * Vector3(-0.6, 1.6, 0.35 - 0.7 * i); var z: Vector3 = h.o - h.bs.z * 1.5 + h.bs * Vector3(0.35 - 0.7 * i, 0.4, 0); var d := z - a; if d.length() < 0.1: d = Vector3.UP * 0.1
        var u := d.normalized(); var x := u.cross(Vector3.UP if absf(u.y) < 0.95 else Vector3.RIGHT).normalized(); hook_.rope[i].transform = Transform3D(Basis(x * 0.12, u.cross(x) * 0.12, d), a); hook_.rope[i].visible = true
## 大鉤: 壁を破って放り込まれ、床へ落ちる。続けて綱が巻かれ、穴へ向かって床を引きずられる
func hook(h: Dictionary, tell := TELL) -> void:
    hook_.busy = true; h.busy = true; var j := job; var g: int = c.gen; var P := await herald(h, tell, Vector3(5.2, 0, 6.2)); if P == Vector3.INF: hook_.busy = false; h.busy = false; return
    burst(h); var t := 0.0; var back: Vector3 = ((h.o - P) * Vector3(1, 0, 1)).normalized(); var rest := (back * 0.75 + Vector3.UP).normalized(); var E := P + rest * 3.55 + Vector3(0, 0.25, 0); var S: Vector3 = h.o - h.bs.z * 2.5; c.snd("swing", 1.0); c.snd("chain", 1.0)
    while t < 0.26: t += c.DT; var f := clampf(t / 0.26, 0, 1); hang(S.lerp(E, f) + Vector3(0, 1.6 * sin(PI * f), 0), (h.bs.z * -1.0).lerp(rest, f).normalized(), h); await c.ticked
    fx.slam(b.W(P), 1.8); fx.shards(b.W(P + Vector3(0, 0.3, 0)), 12, 0.32, 9.0); c.snd("slam", 1.0); c.snd("clank", 1.0); b.s.shake = maxf(b.s.shake, 0.85); var hit := false
    if alive(j, g) and c.flat(c.me(), P) < 1.8 + 0.35: hit = true; c.struck_by(push(h, P), 30.0)
    t = 0.0; c.snd("winch", 0.9)
    while t < 0.62 and alive(j, g): t += c.DT; var k := smoothstep(0.30, 0.60, t); hang(E + Vector3(0, 0.12 * sin(t * 44.0) * exp(-t * 6.0), 0) - back * 0.25 * k + back * 0.10 * sin(t * 70.0) * k, rest.lerp((back + Vector3.UP * 0.55).normalized(), k).normalized(), h); await c.ticked      # 綱が張る
    var lean := (back + Vector3.UP * 0.55).normalized(); var F := P + lean * 3.3 + Vector3(0, 0.2, 0); var far := clampf(Vector2(h.o.x - P.x, h.o.z - P.z).length() - 2.8, 0.5, 7.0); t = 0.0; var T_ := clampf(far / 13.0, 0.25, 0.75); c.snd("drag", 1.0)
    while t < T_ and alive(j, g):
        t += c.DT; var f := pow(clampf(t / T_, 0, 1), 1.35); var p := P + back * far * f; hang(p + (F - P), lean, h); if c.tick_n % 2 == 0: fx.spark(b.W(p + Vector3(0, 0.2, 0)), b.transform.basis * (back * 7.0 + Vector3.UP * 1.6), 6, 8.0); fx.dust(b.W(p), 0.8, 2)
        if not hit and c.flat(c.me(), p) < 1.45 + 0.35: hit = true; c.struck_by(back * 0.4 + push(h, P), 28.0)
        await c.ticked
    var A: Vector3 = hook_.n.position; var n0 := lean; t = 0.0
    while t < 0.55: t += c.DT; var f := smoothstep(0.0, 1.0, t / 0.55); hang(A.lerp(h.o - h.bs.z * 5.5, f) + Vector3(0, 1.2 * sin(PI * f), 0), n0.lerp(-h.bs.z, minf(1.0, f * 1.6)).normalized(), h); await c.ticked; if not is_inside_tree(): return
    rig(false); hook_.busy = false; done_(h)

# ---- どれを出すか
func busy() -> int: return rams.filter(func(a): return a.busy).size() + int(hook_.busy)
## セラの場所に合う穴と、動かす物を選ぶ。同じ物、同じ穴は続けない
func strike(tell := TELL) -> void:
    var P: Vector3 = c.me(); var l := []
    if not rams[0].busy: l.append("ram"); 
    if not rams[1].busy: l.append("rake")
    if not hook_.busy: l.append("hook")
    var m := l.filter(func(q): return q != was); if not m.is_empty(): l = m
    if l.is_empty(): return
    var k: String = l[randi() % l.size()]; var best := -1; var score := INF
    for i in holes.size():
        var h: Dictionary = holes[i]; if h.busy: continue
        var d := Vector2(P.x - h.o.x, P.z - h.o.z).length(); if d < 4.0 or h.k < 1.5 and d > 10.0: continue
        var s := randf() * 3.0 + (2.5 if i == spot else 0.0) + (0.8 if h.open else 0.0) + (0.0 if seen(h) else 9.0); if s < score: score = s; best = i
    if best < 0: return
    was = k; spot = best; n_ += 1; c.note("crane", k); call(k, holes[best], tell)
## 穴が画面に入っているか
func seen(h: Dictionary) -> bool:
    var p: Vector3 = b.W(h.o) + Vector3.UP * c.world.position.y; if c.cam.is_position_behind(p): return false
    var v: Vector2 = c.cam.unproject_position(p) / c.cam.get_viewport().get_visible_rect().size; return v.x > 0.0 and v.x < 1.0 and v.y > 0.05 and v.y < 0.9
## 全部止めて、引き上げる
func stop() -> void: job += 1
## 戦いをやり直す時は、壁を元へ戻す
func mend() -> void:
    job += 1
    for h in holes: h.open = false; h.busy = false; h.m.set_shader_parameter("open", 0.0); h.disc.visible = false; petals(h, 0.0); shine(h, h.o, h.o + Vector3.DOWN, 1.0, 0.0)
    for q in rams: q.n.visible = false; q.busy = false
    rig(false); hook_.busy = false; was = ""; spot = -1
