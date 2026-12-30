extends Node3D
## 重機の外に付いている大クレーンと大鉤が、核の部屋の壁を破って、外から襲ってくる。ガーディアンの体力が4割を切ってから。
## 床に輪は描かない。先に警報が鳴り、壁の向こうから2度ぶつかる音がして、鉄板が内側へ膨らみ、裂け目から外の光が漏れる。その光の筋が、狙われた床を照らす。
## 腕は、壁の穴を軸に、重さで動く。破って入る→頭の上で止まり、重みで沈んで揺れる→わずかに持ち上がる(ここで狙いが止まる)→落ちる→跳ねて止まる→ゆっくり起きて、外へ引かれる。
## 鉤は、綱につながった重りとして計算する。放り込まれて爪が刺さり、滑車が倒れ、綱が張り、爪で床を削りながら引かれ、壁ぎわで浮いて揺れながら巻き上がる。破れた穴と外の光は、そのまま残る。
const FLOOR := 5.0; const TELL := 1.25; 
## 穴の場所 [中心, 部屋の内側を向く向き, 腕の大きさ]。奥の左右、横のあばら骨の間、手前の左右。画面に入っている所を先に使う
const SPOT := [[Vector3(6.1, 13.1, 13.0), Vector3(-0.50, -0.10, -0.87), 1.72], [Vector3(9.05, 10.8, -0.45), Vector3(-1, 0, 0), 1.0], [Vector3(9.05, 10.0, 4.45), Vector3(-1, 0, 0), 1.0], [Vector3(5.4, 13.0, -9.5), Vector3(-0.2, -0.05, 1), 1.6]]
const JIB := 12.0; const LATTICE := 9.5      # 部品の原点から先端まで
var c: Node; var b: Node3D; var fx: Node3D; var show: Node; var job := 0; var holes: Array = []; var rams: Array = []; var hook_ := {}; var was := ""; var spot := -1; var n_ := 0

## まとめて作ると1コマが長く止まる。入場の映像の間に、1コマに1つずつ作っておく(battle_guard.gd の enter_core)。間に合わなかった分は ready_ が作る
var made := 0
func setup(c_: Node) -> void:
    c = c_; b = c.boss; fx = c.fx; show = c.show; (b.parts.in_core.get_parent() as Node3D).add_child(self)
func ready_() -> void: while made < 9: step()
func step() -> void:
    made += 1; var n0 := get_child_count()
    if made <= 8: var i := made - 1; var h := hole(1.0 if i % 2 == 0 else -1.0, SPOT[i / 2], i); holes.append(h); h["all"] = still(h)
    elif made == 9: arms_()
    for i in range(n0, get_child_count()): c.sun_map.cast(get_child(i))
    # 初めて壁を破る瞬間に止まらないよう、作った物をその場で1度描いておく(見えない大きさ)
    var l := []; for i in range(n0, get_child_count()): l.append(get_child(i)); l.append_array(get_child(i).find_children("*", "GeometryInstance3D", true, false))
    preload("res://mega/mega_kit.gd").peek(c.cam, l, c.sun_map.cam)
func arms_() -> void:
    for q in [["hc_jib", JIB], ["crane_jib", LATTICE]]: rams.append({"n": mk(q[0]), "l": q[1], "busy": false, "x": Vector3.ZERO, "v": Vector3.ZERO})
    hook_ = {"n": mk("hc_hook"), "busy": false, "rope": ropes()}
    var core := mk("hc_in"); core.reparent(rams[0].n, false); var bx: AABB = core.mesh.get_aabb(); core.position.z = JIB + 0.55 - bx.end.z      # 中の腕が少し突き出て、先端をふさぐ
    for q in rams: q.n.visible = false
    rig(false)
## 外の部品を、部屋の中の明かりで見える材質で持つ
func mk(k: String) -> MeshInstance3D:
    var n := MeshInstance3D.new(); n.mesh = b.parts[k].mesh; n.material_override = preload("res://mega/mega_kit.gd").copy(b.mats.in_arm0); (n.material_override as ShaderMaterial).set_shader_parameter("dim", 0.82); add_child(n); return n
## 綱2本を、短い節に分けてたわませる。まとめて1回で描く
const SEG := 9
func ropes() -> MultiMeshInstance3D:
    var n := MultiMeshInstance3D.new(); var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = b.parts.u_cable.mesh; m.instance_count = SEG * 2; n.multimesh = m; n.custom_aabb = AABB(Vector3(-20, 0, -20), Vector3(40, 30, 40))
    n.material_override = preload("res://mega/mega_kit.gd").copy(b.mats.in_arm0); (n.material_override as ShaderMaterial).set_shader_parameter("dim", 0.82); add_child(n); return n
func rig(v: bool) -> void: hook_.n.visible = v; hook_.rope.visible = v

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
## 開き切って止まった6枚を、1つの形にまとめておく。穴は開いたまま残るので、別々に描くと、穴が増えるほど描画命令(影も含めて1つの穴で12)が積み重なる
func still(h: Dictionary) -> MeshInstance3D:
    petals(h, 1.0); var o := []; o.resize(Mesh.ARRAY_MAX); var n0 := 0; var src := h.pet[0].mesh as ArrayMesh; var keep: int = src.surface_get_format(0) & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
    for n in h.pet:
        var a: Array = n.mesh.surface_get_arrays(0); var t: Transform3D = n.transform; var v: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array); var m: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
        for i in m.size(): m[i] = (t.basis * m[i]).normalized()
        var ix := PackedInt32Array(); for i in a[Mesh.ARRAY_INDEX]: ix.append(i + n0)
        n0 += v.size(); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = m; a[Mesh.ARRAY_INDEX] = ix; a[Mesh.ARRAY_TANGENT] = null
        for k in Mesh.ARRAY_MAX:
            if a[k] == null: continue
            if o[k] == null: o[k] = a[k]
            else: o[k].append_array(a[k])
    var w := ArrayMesh.new(); w.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o, [], {}, keep); var q := MeshInstance3D.new(); q.mesh = w; q.material_override = h.pet[0].material_override; q.visible = false; add_child(q); petals(h, 0.0); return q
## 破れた鉄板。v: 0=壁の面に閉じている 〜 1=内側へめくれ返った
func petals(h: Dictionary, v: float, jit := 0.0) -> void:
    h.bend = v
    if h.has("all"):
        h.all.visible = v == 1.0 and jit == 0.0
        if h.all.visible:
            for n in h.pet: n.visible = false
            return
    for k in 6:
        var n: MeshInstance3D = h.pet[k]; var a := TAU * (k + 0.5) / 6.0 + 0.2 * sin(k * 5.1 + h.o.z); var s: float = [0.92, 1.05, 0.84, 1.0, 0.88, 0.96][k]; var rad: Vector3 = h.bs * Vector3(cos(a), sin(a), 0); var inn: Vector3 = h.bs.z; var th := lerpf(0.0, 1.62 + 0.30 * sin(k * 2.7), v) + jit * sin(k * 9.0 + c.T * 80.0)
        var z := (-rad * cos(th) + inn * sin(th)).normalized(); var y := (inn * cos(th) + rad * sin(th)).normalized(); var bx: AABB = n.mesh.get_aabb(); var sc := s * 2.7 / bx.size.z; var B_ := Basis(y.cross(z), y, z)
        n.transform = Transform3D(B_ * sc, h.o + rad * 2.35 + inn * 0.12) * Transform3D(Basis.IDENTITY, -Vector3(bx.get_center().x, bx.position.y, bx.position.z)); n.visible = v > 0.0
func thud(h: Dictionary, k: float) -> void:
    c.snd("slam", 0.55 + 0.35 * k); c.snd("creak", 0.7 * k); b.s.shake = maxf(b.s.shake, 0.22 + 0.25 * k); var o: Vector3 = h.o + h.bs.z * 0.3
    fx.spark(b.W(o), b.transform.basis * (h.bs.z * 5.0), int(10 + 14 * k), 7.0); fx.shards(b.W(o), int(2 + 4 * k), 0.16, 4.0); for i in 2: fx.steam(b.W(o + Vector3(0, 1.2 - 2.4 * i, 0)), b.transform.basis * (h.bs.z * 2.4), 0.34)
func burst(h: Dictionary) -> void:
    var o: Vector3 = h.o + h.bs.z * 0.5; var first: bool = not h.open; h.open = true; h.m.set_shader_parameter("open", 1.0); c.snd("break", 0.5); c.snd("slam", 0.67 if first else 1.0); b.s.shake = maxf(b.s.shake, 1.0 if first else 0.55)
    if not first: fx.spark(b.W(o), b.transform.basis * (h.bs.z * 7.0), 18, 8.0); return
    c.snd("wall", 0.95); fx.shards(b.W(o), 16, 0.42, 10.0); fx.spark(b.W(o), b.transform.basis * (h.bs.z * 9.0), 40, 12.0); for i in 5: var a := TAU * i / 5.0; fx.add_puff(b.W(o + h.bs * Vector3(cos(a), sin(a), 0) * 1.7), b.transform.basis * (h.bs.z * 5.5 + h.bs * Vector3(cos(a), sin(a), 0) * 2.0), 0.55, 0.8, fx.dust_col, false, 2.2)
    var j := job; var t := 0.0; while t < 0.55 and is_inside_tree(): t += c.DT; petals(h, lerpf(0.16, 1.0, 1.0 - exp(-t * 11.0) * cos(t * 26.0)), 0.05 * exp(-t * 6.0)); await c.ticked
    if j == job or h.open: petals(h, 1.0)
## 前ぶれ。狙いを追いながら、壁が膨らむ。戻り値は狙った床の点。途中で止められたら INF
func herald(h: Dictionary, tell: float, lim: Vector3) -> Vector3:
    var j := job; var g: int = c.gen; var P: Vector3 = aim_(lim); var t := 0.0; var beat := 0;  c.snd("alarm", 1.0); h.disc.visible = true
    while t < tell:
        var u := t / tell; if fmod(t, 0.31) < c.DT: c.snd("alarm", 0.75)
        P = P.lerp(aim_(lim), 1.0 - exp(-8.0 * c.DT))
        if beat == 0 and u > 0.08 or beat == 1 and u > 0.42 or beat == 2 and u > 0.72: thud(h, [0.35, 0.65, 1.0][beat]); beat += 1
        if not h.open: h.m.set_shader_parameter("crack", [0.0, 0.42, 0.75, 1.0][beat]); petals(h, [0.0, 0.05, 0.10, 0.16][beat] + 0.05 * maxf(0.0, sin(u * 60.0)) * u, 0.02)
        var lit := smoothstep(0.10, 0.30, u); shine(h, h.o, P, lerpf(2.0, 1.4, smoothstep(0.3, 0.9, u)), 1.15 * lit); t += c.DT; await c.ticked
        if not alive(j, g):
            if not h.open: h.disc.visible = false; petals(h, 0.0)
            shine(h, h.o, day(h), 2.2, 0.35 if h.open else 0.0); return Vector3.INF
    return P
func aim_(lim: Vector3) -> Vector3: var p: Vector3 = c.me(); return Vector3(clampf(p.x, -lim.x, lim.x), FLOOR, clampf(p.z, -6.3, lim.z))
func day(h: Dictionary) -> Vector3: var p: Vector3 = h.o + h.bs.z * 5.0; return Vector3(p.x, FLOOR, p.z)      # 穴から差し込んだままの光が落ちる所
func alive(j: int, g: int) -> bool: return j == job and g == c.gen and not c.over
func done_(h: Dictionary) -> void: shine(h, h.o, day(h), 2.2, 0.35); h.busy = false

# ---- 大クレーンの腕
## 腕は、穴を軸に、左右(yaw)、上下(pit)、出た長さ(len)の3つだけで動く。それぞれに速さがあり、急には止まらない
func sph(h: Dictionary, p: Vector3) -> Vector3: var d: Vector3 = p - h.o; return Vector3(atan2(d.x, d.z), atan2(d.y, Vector2(d.x, d.z).length()), d.length())
func tip_(q: Dictionary, h: Dictionary) -> Vector3: var x: Vector3 = q.x; return h.o + Vector3(sin(x.x) * cos(x.y), sin(x.y), cos(x.x) * cos(x.y)) * x.z
## ばねで寄せる。w=速さ(大きいほど軽い), z=揺れの収まり(1で揺れない)
func ease_(q: Dictionary, to: Vector3, w: Vector3, z: Vector3) -> void:
    var x: Vector3 = q.x; var v: Vector3 = q.v; var d := to - x; d.x = wrapf(d.x, -PI, PI); v += (w * w * d - 2.0 * z * w * v) * c.DT; q.v = v; q.x = x + v * c.DT
func put(q: Dictionary, h: Dictionary) -> void:
    var t := tip_(q, h); var u: Vector3 = (t - h.o).normalized() * signf(q.x.z if q.x.z != 0.0 else 1.0); var x := Vector3.UP.cross(u).normalized(); q.n.transform = Transform3D(Basis(x, u.cross(x), u) * float(h.k), t - u * float(q.l) * float(h.k)); q.n.visible = q.x.z > -2.9
## 腕の、床に近い所に触れているか
func touch(h: Dictionary, tip: Vector3, r: float) -> bool:
    var a := Vector2(tip.x, tip.z); var u: Vector3 = tip - h.o; var low := tip - u * clampf(2.3 / maxf(-u.y, 0.1), 0.0, 1.0); var z := Vector2(low.x, low.z); var p := Vector2(c.me().x, c.me().z); return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, z)) < r + 0.35
## 弾き出す向き: 腕の線から見て、セラのいる側へ
func push(h: Dictionary, P: Vector3) -> Vector3:
    var u: Vector3 = ((P - h.o) * Vector3(1, 0, 1)).normalized(); var r := Vector3(-u.z, 0, u.x); var d: float = (c.me() - P).dot(r); return r * (signf(d) if absf(d) > 0.05 else (1.0 if (-P).dot(r) > 0.0 else -1.0)) + u * 0.3
## 壁を破って入り、床の点の上で止まる。勢いが余って行き過ぎ、重みで沈み、揺れる。where=狙う床の点, up=止まる高さ(角度)。戻り値は、狙いを止めた点
func enter(q: Dictionary, h: Dictionary, P: Vector3, where: Callable, lim: Vector3, up: float, j: int, g: int) -> Vector3:
    var W: Vector3 = where.call(P); q.x = sph(h, W) + Vector3(0, up * 0.75, 0); q.x.z = -3.0; q.v = Vector3(0, 0.35, 34.0); var t := 0.0; var sank := false; c.snd("swing", 1.0); c.snd("drag", 0.7)
    while t < 0.62 and alive(j, g):
        t += c.DT; P = P.lerp(aim_(lim), 1.0 - exp(-7.0 * c.DT)); var to := sph(h, where.call(P)) + Vector3(0, up, 0)
        ease_(q, to, Vector3(6.0, 7.5, 9.5), Vector3(0.8, 0.32, 0.74)); put(q, h); shine(h, h.o, P, 1.4, 1.15)
        if not sank and t > 0.30: sank = true; q.v.y -= 0.62; c.snd("creak", 0.9); c.snd("clank", 0.5); b.s.shake = maxf(b.s.shake, 0.35); fx.dust(b.W(h.o + h.bs.z * 0.6), 1.2, 3)      # 伸び切って、重みが乗る
        await c.ticked
    return P
## わずかに持ち上がってから、床の点へ落ちる。落ちる速さは増していく
func fall(q: Dictionary, h: Dictionary, W: Vector3, P: Vector3, up: float, lift: float, a: float, j: int, g: int) -> bool:
    var to := sph(h, W); var t := 0.0; c.snd("creak", 0.6)
    while t < 0.20 and alive(j, g): t += c.DT; ease_(q, to + Vector3(0, up + lift, 0), Vector3(12.0, 12.0, 12.0), Vector3.ONE * 0.9); put(q, h); shine(h, h.o, P, 1.4, 1.6); await c.ticked
    if not alive(j, g): return false
    c.snd("swing", 1.0); t = 0.0
    while q.x.y > to.y and t < 1.0:
        t += c.DT; var y: float = q.x.y; var vy: float = q.v.y; ease_(q, to, Vector3(14, 0, 14), Vector3.ONE); q.v.y = vy - a * c.DT; q.x.y = maxf(to.y, y + q.v.y * c.DT); put(q, h); await c.ticked
    q.x = Vector3(to.x, to.y, to.z); q.v = Vector3.ZERO; put(q, h); return alive(j, g)
## 床に当たった後。小さく2度跳ねて、軋んで止まる
func settle(q: Dictionary, h: Dictionary, y0: float, hop: float, T_: float, j: int, g: int) -> void:
    var t := 0.0; var n := 0; q.v.y = hop; var side: float = q.x.x; q.v.x = 0.10 * (1.0 if n_ % 2 == 0 else -1.0)
    while t < T_ and alive(j, g):
        t += c.DT; var y: float = q.x.y + q.v.y * c.DT; var vy: float = q.v.y - 5.5 * c.DT; ease_(q, Vector3(side, 0, q.x.z), Vector3(15, 0, 0), Vector3(0.22, 0, 0))
        if y <= y0:
            y = y0
            if vy < -0.12: n += 1; c.snd("clank", 0.7 / n); c.snd("slam", 0.45 / n); b.s.shake = maxf(b.s.shake, 0.4 / n); var p := tip_(q, h); fx.dust(b.W(Vector3(p.x, FLOOR, p.z)), 1.3, 4)
            vy = maxf(0.0, -vy * 0.32) if vy < -0.12 else 0.0
        q.x.y = y; q.v.y = vy; put(q, h); await c.ticked
## 帰り。油圧で重そうに起き、軽くなって揺れ、だんだん速く外へ引かれる
func leave(q: Dictionary, h: Dictionary) -> void:
    var t := 0.0; var y0: float = q.x.y; var yaw: float = q.x.x; c.snd("winch", 1.0); c.snd("creak", 0.7); var pulled := false
    while q.x.z > -3.0 and t < 5.0:
        t += c.DT; var v: float = q.v.z; var z: float = q.x.z; var k := smoothstep(0.0, 0.9, t); ease_(q, Vector3(yaw, y0 + 0.20 * k + 0.004 * sin(t * 23.0) * (1.0 - k), 0), Vector3(5, 6.5, 0), Vector3(0.4, 0.45, 0))
        if t > 0.62: v = maxf(v - 17.0 * c.DT, -17.0)
        else: v *= exp(-6.0 * c.DT)
        if t > 0.62 and not pulled: pulled = true; c.snd("drag", 0.7); c.snd("clank", 0.5); q.v.y -= 0.10
        q.v.z = v; q.x.z = z + v * c.DT; put(q, h); await c.ticked
        if not is_inside_tree(): return
    q.n.visible = false
## 突き: 頭の上で止まった腕が、照らされた床へ、重さで落ちる
func ram(h: Dictionary, tell := TELL) -> void:
    var q: Dictionary = rams[0]; q.busy = true; h.busy = true; var j := job; var g: int = c.gen; var lim := Vector3(6.2, 0, 6.6); var P := await herald(h, tell, lim); if P == Vector3.INF: q.busy = false; h.busy = false; return
    var up := Vector3(0, 0.55, 0); burst(h); P = await enter(q, h, P, func(p: Vector3) -> Vector3: return p + up, lim, 0.23, j, g)
    if await fall(q, h, P + up, P, 0.23, 0.07, 4.6, j, g):
        fx.slam(b.W(P), 1.9); fx.shards(b.W(P + Vector3(0, 0.3, 0)), 12, 0.32, 9.0); c.snd("slam", 1.0); c.snd("clank", 1.0); b.s.shake = maxf(b.s.shake, 0.9)
        if c.flat(c.me(), P) < 1.9 + 0.35 or touch(h, P + up, 1.1): c.struck_by(push(h, P), 32.0)
        await settle(q, h, q.x.y, 0.42, 0.85, j, g)
    fx.shards(b.W(P), 5, 0.2, 4.5); await leave(q, h); q.busy = false; done_(h)
## 薙ぎ: 腕がセラの脇へ落ち、逆へ引いて溜め、穴を軸に回って床を薙ぐ。長さは変わらない
func rake(h: Dictionary, tell := TELL) -> void:
    var q: Dictionary = rams[1]; q.busy = true; h.busy = true; var j := job; var g: int = c.gen; var lim := Vector3(5.4, 0, 5.0); var P := await herald(h, tell, lim); if P == Vector3.INF: q.busy = false; h.busy = false; return
    var up := Vector3(0, 0.5, 0); var ro := [room(h, P, 1.0, 3.6), room(h, P, -1.0, 3.6)]; var s := 1.0 if ro[0] > ro[1] else -1.0
    if absf(ro[0] - ro[1]) < 0.07: s = 1.0 if (turn(h, P, 0.2).x - turn(h, P, -0.2).x) * h.o.x < 0.0 else -1.0      # 広い側から薙ぐ。同じなら、腕が画面を横切って見える、穴から遠い側へ
    var side := func(p: Vector3) -> Vector3: return turn(h, p, s * room(h, p, s, 3.6)) + up
    burst(h); P = await enter(q, h, P, side, lim, 0.17, j, g); var A: Vector3 = side.call(P); var R := Vector2(A.x - h.o.x, A.z - h.o.z).length(); var r := (turn(h, P, s * 0.05) - P).normalized()
    if await fall(q, h, A, P, 0.17, 0.04, 4.6, j, g):
        fx.slam(b.W(Vector3(A.x, FLOOR, A.z)), 1.3); fx.shards(b.W(A), 8, 0.28, 7.0); c.snd("slam", 0.9); c.snd("clank", 0.8); b.s.shake = maxf(b.s.shake, 0.6); var hit := false; if touch(h, A, 1.0): hit = true; c.struck_by(-r, 28.0)
        var y0: float = q.x.y; var x0: float = q.x.x; await settle(q, h, y0, 0.20, 0.24, j, g); var t := 0.0; c.snd("creak", 1.0)
        while t < 0.36 and alive(j, g):      # 一度、逆へ引いて溜める。床が抵抗して、がくがく動く
            t += c.DT; ease_(q, Vector3(x0 + s * 0.85 / R, y0, q.x.z), Vector3(8.5, 20, 0), Vector3.ONE); put(q, h)
            if c.tick_n % 5 == 0: fx.spark(b.W(tip_(q, h)), Vector3.UP * 2.0, 4, 5.0)
            await c.ticked
        var from: float = q.x.x; var end := sph(h, turn(h, P, -s * room(h, P, -s, 4.4))).x; var arc := absf(wrapf(end - from, -PI, PI)); var T_ := clampf(sqrt(arc * R) * 0.215, 0.46, 0.66); var acc := 2.0 * arc / (T_ * T_ * 0.70); q.v.x = 0.0; c.snd("swing", 1.0); c.snd("drag", 1.0); var gone := 0.0; var w := 0.0
        while gone < arc and alive(j, g):      # だんだん速く回り、終わりの3割で踏ん張る
            w = w + acc * c.DT if gone < arc * 0.70 else maxf(w - acc * 2.1 * c.DT, 0.35); gone += w * c.DT; q.x.x = from - s * gone; q.v = Vector3(-s * w, 0, 0); q.x.y = y0 + 0.006 * absf(sin(gone * R * 2.6)) * minf(1.0, w); put(q, h); var p := tip_(q, h); petals(h, 1.0, 0.03)
            if c.tick_n % 2 == 0: fx.spark(b.W(p), b.transform.basis * (Vector3(0, 1.5, 0) - r * w * R * 0.4), 6, 8.0); fx.dust(b.W(Vector3(p.x, FLOOR, p.z)), 0.8, 2)
            if c.tick_n % 6 == 0: fx.spark(b.W(h.o + h.bs.z * 0.4), b.transform.basis * (h.bs.z * 3.0), 3, 5.0)      # 穴の縁とこすれる
            if not hit and touch(h, p, 1.0): hit = true; c.struck_by(-r, 28.0)
            await c.ticked
        var stop_: float = q.x.x; t = 0.0; c.snd("clank", 0.8); c.snd("creak", 0.9); b.s.shake = maxf(b.s.shake, 0.4); q.v.x = -s * 0.30; petals(h, 1.0)
        while t < 0.50 and alive(j, g): t += c.DT; ease_(q, Vector3(stop_, y0, q.x.z), Vector3(8, 20, 0), Vector3(0.25, 1, 0)); put(q, h); await c.ticked      # 止まり切れず、行って戻る
    await leave(q, h); q.busy = false; done_(h)
## 床の点を、穴を軸に a だけ回す / 部屋の中に収まる角度
func turn(h: Dictionary, p: Vector3, a: float) -> Vector3: var d: Vector3 = (p - h.o) * Vector3(1, 0, 1); d = d.rotated(Vector3.UP, a); return Vector3(h.o.x + d.x, FLOOR, h.o.z + d.z)
func room(h: Dictionary, p: Vector3, s: float, w: float) -> float:
    var a := w / maxf(Vector2(p.x - h.o.x, p.z - h.o.z).length(), 3.0)
    for i in 12:
        var e := turn(h, p, s * a); if absf(e.x) < 7.2 and e.z > -7.6 and e.z < 8.4: break
        a *= 0.90
    return a

# ---- 大鉤
## 鉤は、上の滑車(a)と下の爪(b)の2つの重りを棒でつないだ物。a が綱で穴とつながる
const HG := 30.0; const ROD := 4.9; const SUB := 4
var H := {}
## 床からの高さの下限。立つと曲がりの底、寝ると爪の先と滑車の角で支える
func low_(k: String) -> float: var e: float = smoothstep(0.35, 0.95, 1.0 - absf((H.a - H.b).normalized().y)); return lerpf(0.80, 1.30, e) if k == "a" else lerpf(H.low, 1.28, e)
func claw() -> Vector3: var p: Vector3 = hook_.n.transform * Vector3(-1.70, -2.2, 0); return Vector3(p.x, FLOOR, p.z)      # 爪の先が床を削る所
func anchor(h: Dictionary) -> Vector3: return h.o - h.bs.z * 1.2 + Vector3(0, -0.6, 0)
func swing(h: Dictionary) -> void:
    var dt: float = c.DT / SUB; var an := anchor(h); var wall: Vector3 = (h.bs.z * Vector3(1, 0, 1)).normalized(); H.knock = 0.0; H.bang = 0.0; H.taut = false
    for n in SUB:
        for k in ["a", "b"]:
            var p: Vector3 = H[k]; var v: Vector3 = H["v" + k]; v.y -= HG * dt; v *= 1.0 - 0.10 * dt; H["o" + k] = p; H["v" + k] = v; H[k] = p + v * dt
        var most := maxf(maxf(H.va.length(), H.vb.length()), H.reel * 1.15) + 0.4      # 留め直しで、勢いが勝手に増えないようにする
        if H.pin > 0.0: H.pin -= dt; H.b = H.spike + Vector3.UP * maxf(0.0, FLOOR + low_("b") - 0.12 - H.spike.y)      # 倒れるにつれ、曲がりの上を転がって持ち上がる
        else: H.low = move_toward(H.low, 0.42, 0.5 * dt)
        for i in 6:
            var d: Vector3 = H.b - H.a; var e := d * (0.5 - 0.5 * ROD / maxf(d.length(), 0.01))
            if H.pin > 0.0: H.a += e * 2.0
            else: H.a += e; H.b -= e
            var l: Vector3 = H.a - an; if l.length() > H.len: H.a = an + l.normalized() * float(H.len); H.taut = true
            for k in ["a", "b"]:
                var p: Vector3 = H[k]; var low: float = FLOOR + low_(k); if p.y < low and not (k == "b" and H.pin > 0.0): p.y = low
                var w: float = (p - (h.o as Vector3)).dot(wall); if w < 1.0 and p.y < h.o.y - 2.6: p += wall * (1.0 - w); H.bang = maxf(H.bang, -(H["v" + k] as Vector3).dot(wall))
                H[k] = p
        for k in ["a", "b"]:
            var v0: Vector3 = H["v" + k]; var v: Vector3 = (H[k] - H["o" + k]) / dt; var low: float = FLOOR + low_(k)
            if H[k].y <= low + 0.005:
                v.y = minf(v.y, 1.2); if v0.y < -3.0 and not (k == "b" and H.pin > 0.0): H.knock = maxf(H.knock, -v0.y); v.y = -v0.y * 0.16
                var f := Vector3(v.x, 0, v.z); var s := f.length(); f = f * maxf(0.0, 1.0 - (HG * (0.45 if k == "a" else 0.80) * dt + maxf(-v0.y - 3.0, 0.0) * 0.25) / maxf(s, 0.001)); v = Vector3(f.x, v.y, f.z)      # 床とのこすれ
            H["v" + k] = v.limit_length(most)
    # 爪の先は、いつも穴の側を向く。引かれるほど食い込む。左右へは、わずかに揺れるだけ
    H.vr += (-60.0 * H.roll - 3.0 * H.vr) * c.DT; H.roll += H.vr * c.DT; draw_(h)
## 形を置く: 鉤と、たわんだ2本の綱
func draw_(h: Dictionary) -> void:
    var up: Vector3 = (H.a - H.b).normalized(); var x: Vector3 = up.cross(H.side); x = (x if x.length() > 0.05 else Vector3.UP.cross(H.side)).normalized(); x = x.rotated(up, H.roll); var bs := Basis(x, up, x.cross(up)); hook_.n.transform = Transform3D(bs * 0.86, H.a - up * 1.38); hook_.n.visible = true; hook_.rope.visible = true
    var an := anchor(h); var L: float = (H.a - an).length(); var sag := minf(sqrt(maxf(0.0, H.len - L) * maxf(L, 0.1) * 0.375), 5.0); var mm: MultiMesh = hook_.rope.multimesh; var sd: Vector3 = h.bs.x
    for i in 2:
        var a: Vector3 = H.a + bs.z * (0.30 - 0.60 * i); var z: Vector3 = an + sd * (0.30 - 0.60 * i) * (signf(sd.dot(bs.z)) if absf(sd.dot(bs.z)) > 0.01 else 1.0); var p := a
        for k in SEG:
            var f := float(k + 1) / SEG; var q := a.lerp(z, f) + Vector3.DOWN * 4.0 * sag * f * (1.0 - f) * (0.92 + 0.16 * i) + Vector3.UP * sin(PI * f * 2.0) * float(H.hum) * sin(c.T * 60.0 + i); q.y = maxf(q.y, FLOOR + 0.12); var d := q - p; if d.length() < 0.02: d = Vector3.UP * 0.02
            var u := d.normalized(); var e := u.cross(Vector3.UP if absf(u.y) < 0.95 else Vector3.RIGHT).normalized(); mm.set_instance_transform(i * SEG + k, Transform3D(Basis(e * 0.12, u.cross(e) * 0.12, d * 1.02), p)); p = q
## 大鉤: 壁を破って放り込まれ、落ちて爪が刺さり、滑車が穴の側へ倒れる。綱が張ると、滑車から先に引かれ、爪が床を削ってついてくる、壁ぎわで浮いて巻き上がる
func hook(h: Dictionary, tell := TELL) -> void:
    hook_.busy = true; h.busy = true; var j := job; var g: int = c.gen; var P := await herald(h, tell, Vector3(5.2, 0, 6.2)); if P == Vector3.INF: hook_.busy = false; h.busy = false; return
    burst(h); c.snd("swing", 1.0); c.snd("chain", 1.0); var back: Vector3 = ((h.o - P) * Vector3(1, 0, 1)).normalized(); var T_ := 0.62; var B0: Vector3 = h.o + h.bs.z * 0.6; var A0: Vector3 = B0 - h.bs.z * ROD; var B1 := P + Vector3(0, 0.30, 0); var A1 := B1 + (back * 0.75 + Vector3.UP).normalized() * ROD; var gv := Vector3(0, HG, 0) * T_ * 0.5
    H = {"a": A0, "b": B0, "oa": A0, "ob": B0, "va": (A1 - A0) / T_ + gv, "vb": (B1 - B0) / T_ + gv, "len": 60.0, "pin": 0.0, "spike": B1, "side": Vector3.UP.cross(back).normalized(), "roll": 0.0, "vr": 0.0, "hum": 0.0, "knock": 0.0, "bang": 0.0, "taut": false, "low": 0.30, "reel": 0.0}
    var t := 0.0
    while t < T_:      # 放物線で飛ぶ
        t += c.DT; for k in [["a", A0, A1], ["b", B0, B1]]: var f := minf(t, T_); H[k[0]] = k[1] + ((k[2] - k[1]) / T_ + gv) * f - Vector3(0, HG * 0.5 * f * f, 0)
        H.len = (H.a - anchor(h)).length() + 0.5 + 0.8 * t; draw_(h); shine(h, h.o, P, 1.4, 1.6); await c.ticked
    fx.slam(b.W(P), 1.8); fx.shards(b.W(P + Vector3(0, 0.3, 0)), 12, 0.32, 9.0); c.snd("slam", 1.0); c.snd("clank", 1.0); b.s.shake = maxf(b.s.shake, 0.85); var hit := false
    if alive(j, g) and c.flat(c.me(), P) < 1.8 + 0.35: hit = true; c.struck_by(push(h, P), 30.0)
    H.va = -back * 5.0; H.vb = Vector3.ZERO; H.pin = 0.88; H.vr = 1.2 * (1.0 if n_ % 2 == 0 else -1.0); H.len = (H.a - anchor(h)).length() + 5.0; t = 0.0
    while t < 0.88:      # 爪が刺さったまま、勢いで一度起き上がり、重い滑車が穴の側へ倒れ込む
        t += c.DT; swing(h); hits_(1.0)
        if H.knock > 6.0 and not hit and alive(j, g) and c.flat(c.me(), H.a) < 1.0 + 0.35: hit = true; c.struck_by(push(h, H.a), 24.0)
        await c.ticked
    c.snd("winch", 0.9); var reel := 0.0; t = 0.0
    while t < 1.6: t += c.DT; reel = minf(reel + 26.0 * c.DT, minf(12.0, 0.7 + 5.0 * maxf(0.0, H.len - (H.a - anchor(h)).length()))); H.reel = reel; H.len -= reel * c.DT; swing(h); await c.ticked; if H.taut: break      # たるみを巻き取る
    c.snd("chain", 1.0); c.snd("clank", 0.9); b.s.shake = maxf(b.s.shake, 0.4); H.hum = 0.16; t = 0.0
    while t < 0.42: t += c.DT; H.hum *= exp(-5.0 * c.DT); H.reel = 0.5; H.len -= 0.5 * c.DT; swing(h); await c.ticked      # 綱が張って唸り、鉤がきしむ
    fx.shards(b.W(claw()), 8, 0.26, 6.0); c.snd("break", 0.5); b.s.shake = maxf(b.s.shake, 0.45)      # 食い込んだ爪が、床を割って外れる
    reel = 1.5; t = 0.0; c.snd("drag", 1.0); var caught := 0.55; var air := false; var inward: Vector3 = h.bs.z
    while t < 5.0:
        t += c.DT; var low: bool = minf(H.a.y - low_("a"), H.b.y - low_("b")) < FLOOR + 0.25; var v: Vector3 = (H.va + H.vb) * 0.5; reel = move_toward(reel, 10.0 if low and not air else 7.5, (13.0 if low else 12.0) * c.DT)
        if low and not air and t > caught: caught = t + 0.60; reel *= 0.40; H.vr += 1.6 * (1.0 if randf() < 0.5 else -1.0); fx.shards(b.W(claw()), 6, 0.24, 6.0); c.snd("clank", 0.7); b.s.shake = maxf(b.s.shake, 0.35); H.hum = 0.10      # 爪が床の継ぎ目に引っ掛かっては、外れる
        H.reel = reel; H.len = maxf(H.len - reel * c.DT, 0.4); H.hum = maxf(0.02, H.hum * exp(-6.0 * c.DT)); swing(h); hits_(0.7)
        if low and v.length() > 2.0:
            var p := claw()
            if c.tick_n % 2 == 0: fx.spark(b.W(p + Vector3(0, 0.2, 0)), b.transform.basis * (back * 7.0 + Vector3.UP * 1.6), 6, 8.0); fx.dust(b.W(p), 0.8, 2)
            if not hit and alive(j, g) and v.length() > 3.0 and near_(1.15): hit = true; c.struck_by(back * 0.4 + push(h, P), 28.0)
        if not low and not air: air = true; c.snd("winch", 0.8); c.snd("creak", 0.6)
        if H.len < 4.2: break
        await c.ticked
        if not is_inside_tree(): return
    var a0: Vector3 = H.a; var b0: Vector3 = H.b; var L: float = (a0 - h.o).length(); t = 0.0; var gone := 0.0; reel = maxf(reel, 7.0)      # 穴をくぐって、外へ
    while gone < L + ROD + 1.5:
        t += c.DT; reel = minf(reel + 14.0 * c.DT, 16.0); gone += reel * c.DT; H.a = thread(a0, h.o - inward * 0.5, -inward, gone); H.b = H.a + (H.b - H.a).normalized() * ROD; H.b = H.b.lerp(thread(b0, h.o, -inward, maxf(0.0, gone - ROD * 0.6)), 1.0 - exp(-9.0 * c.DT)); H.b = H.a + (H.b - H.a).normalized() * ROD; H.len = (H.a - anchor(h)).length(); H.hum = 0.0; draw_(h); hook_.rope.visible = gone < L; await c.ticked
        if not is_inside_tree(): return
    rig(false); hook_.busy = false; done_(h)
func thread(a: Vector3, o: Vector3, out: Vector3, d: float) -> Vector3: var l := a.distance_to(o); return a.lerp(o, d / maxf(l, 0.01)) if d < l else o + out * (d - l)
func hits_(k: float) -> void:
    if H.knock > 4.0: c.snd("clank", 0.9 * k); c.snd("slam", 0.8 * k); b.s.shake = maxf(b.s.shake, minf(H.knock * 0.045, 0.6) * k); fx.dust(b.W(Vector3(H.a.x, FLOOR, H.a.z)), 1.5, 5)
    if H.bang > 2.5: c.snd("clank", 0.7); b.s.shake = maxf(b.s.shake, 0.25); fx.spark(b.W(H.a), Vector3.UP * 2.0, 6, 5.0)
func near_(r: float) -> bool: var p := Vector2(c.me().x, c.me().z); return p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(H.a.x, H.a.z), Vector2(H.b.x, H.b.z))) < r + 0.35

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
    job += 1; visible = true      # 入場の映像で外から中へ戻る時、部屋の外の物と一緒に隠されている(boss_show.gd の inside)
    for h in holes: h.open = false; h.busy = false; h.m.set_shader_parameter("open", 0.0); h.disc.visible = false; petals(h, 0.0); shine(h, h.o, h.o + Vector3.DOWN, 1.0, 0.0)
    for q in rams: q.n.visible = false; q.busy = false
    rig(false); hook_.busy = false; was = ""; spot = -1
