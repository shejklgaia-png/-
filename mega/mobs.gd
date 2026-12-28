extends Node3D
## ロックできない小型の敵。飛ぶ組(3機ずつ)と、縁で構える組。どれもまとめ描きで、本体・回転翼・脚・弾の5命令だけ。
## 決まった持ち場へ来て、そこから動かずに撃つ。セラを追いかけない。区間が変わると引き上げる。倒さなくても先へ進める。
## 撃つ場所は、構え始めた時に決める(道の上を掃くように撃つ)。弾は銃口から、銃の向きに出て、機体に当たれば止まる。
var c: Node; var b: Node3D; var fx: Node3D; var rng := RandomNumberGenerator.new()
const SQUADS := 3; const PER := 3; const RUNNERS := 4; const BUL := 150
const TINT := Color("ff3d6e")
var level := 2                                  # 0なし 1少ない 2多い
var fly: Array = []; var run: Array = []; var bul: Array = []; var stage := ""
var mm := {}; var kills := 0; var hold := false; var fired: Array = []
## 区間ごとの持ち場。fly=[[3機の場所],来る方向], run=[場所…]。座標は機体の座標。lane=道の向き(掃く向き)
const ST := {
    "ground": {"fly": [[Vector3(27, 8.0, 37), Vector3(30, 9.2, 39.5), Vector3(33, 8.2, 42)], [Vector3(4.6, 13.0, 50), Vector3(7.6, 14.2, 52.5), Vector3(10.6, 13.2, 55)]], "run": [Vector3(30.8, 0, 41.5), Vector3(27.4, 0, 37.5)]},
    "C": {"fly": [[Vector3(26, 13, 31), Vector3(29, 14.2, 33.5), Vector3(32, 13.2, 36)], [Vector3(3.6, 16.5, 47.5), Vector3(6.4, 17.7, 50), Vector3(9.2, 16.7, 52)]], "run": [Vector3(30.8, 0, 41.5), Vector3(27.4, 0, 37.5)]},
    "deck1_f": {"fly": [[Vector3(26.5, 13.4, 12), Vector3(29, 14.6, 14.5), Vector3(31.5, 13.6, 17)], [Vector3(27, 18.0, 3), Vector3(29.6, 19.2, 5.5), Vector3(32, 18.2, 8)]], "run": [Vector3(20.6, 9.5, 5.4), Vector3(15.7, 9.5, 11.8)]},
    "deck1_m": {"fly": [[Vector3(27, 14.2, -9), Vector3(29.6, 15.4, -6.5), Vector3(32, 14.4, -4)]], "run": [Vector3(15.6, 9.5, -12.6)]},
    "deck2": {"fly": [[Vector3(28.4, 19.2, -5), Vector3(30.6, 20.4, -8), Vector3(32.8, 19.4, -11)]], "run": [Vector3(13.0, 15, -28.9)]},
    "hoist": {"fly": [[Vector3(32, 21.0, -21), Vector3(34.5, 22.2, -24), Vector3(33, 24.4, -28)], [Vector3(29, 27.5, -8), Vector3(31.5, 28.7, -5.5), Vector3(34, 27.7, -3)]], "run": []},
    "deck3": {"fly": [[Vector3(24.5, 26.4, -5), Vector3(27, 27.6, -2.5), Vector3(29.5, 26.6, 0)]], "run": [Vector3(9.7, 22.5, -12.4)], "hop": 3.0},
    "bed": {"fly": [[Vector3(-7, 38.6, -51.5), Vector3(0, 40.0, -52.5), Vector3(7, 38.6, -51.5)], [Vector3(24.5, 40.5, -33), Vector3(26, 41.7, -29.5), Vector3(24.5, 40.5, -26)], [Vector3(-24.5, 40.5, -33), Vector3(-26, 41.7, -29.5), Vector3(-24.5, 40.5, -26)]], "run": []}}
const BSH := "shader_type spatial;\nrender_mode unshaded;\nuniform vec3 tint : source_color;\nvoid fragment(){ float k = dot(normalize(NORMAL), normalize(VIEW)); ALBEDO = k > 0.70 ? vec3(1.0,0.93,0.88) : (k > 0.34 ? tint : tint*0.42); }"

func _mk(k: String, mesh: Mesh, n: int, mat: Material) -> void:
    var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = mesh; m.instance_count = n; m.visible_instance_count = 0; mm[k] = m
    var i := MultiMeshInstance3D.new(); i.multimesh = m; i.material_override = mat; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.custom_aabb = AABB(Vector3(-200, -40, -200), Vector3(400, 160, 400)); i.set_meta("sera_no_view_edges", true); add_child(i)
func setup() -> void:
    rng.seed = 5; set_meta("sera_no_view_edges", true)
    for k in ["mob_fly", "mob_rotor", "mob_run", "mob_leg"]: _mk(k, b.parts[k].mesh, {"mob_fly": 1, "mob_rotor": 2}.get(k, 0) * SQUADS * PER + {"mob_run": 1, "mob_leg": 2}.get(k, 0) * RUNNERS, b.shared); b.parts[k].visible = false
    var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 8; s.rings = 4; var sh := Shader.new(); sh.code = BSH; var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("tint", TINT); _mk("bul", s, BUL, m)
    clear()
func _unit(i: int, k: int) -> Dictionary: return {"on": false, "st": "", "p": Vector3.ZERO, "h": Vector3.ZERO, "out": Vector3.RIGHT, "t": 0.0, "wait": 0.0, "yaw": 0.0, "pit": 0.0, "roll": 0.0, "i": i, "k": k, "cd": 0.0, "n": 0, "a": Vector3.ZERO, "z": Vector3.ZERO, "air": 0.0, "again": 0.0}
func clear() -> void:
    fly.clear(); run.clear(); bul.clear(); kills = 0; stage = ""
    for i in SQUADS * PER: fly.append(_unit(i / PER, i % PER))
    for i in RUNNERS: run.append(_unit(i, 0))
## 区間が変わった: いる物は引き上げ、次の持ち場へ新しい組が来る
func set_stage(k: String) -> void:
    k = {"E": "C", "A": "C", "barrel": "deck1_m", "roof": "deck2"}.get(k, k)
    if k == stage: return
    stage = k
    for u in fly + run:
        if u.on and u.st != "out": _leave(u)
        u.wait = 0.0; u.again = 0.0
    if not ST.has(k): return
    for i in SQUADS:
        for j in PER: fly[i * PER + j].again = 0.5 + 1.5 * i + 0.16 * j if i < ST[k].fly.size() else 0.0
    for i in RUNNERS: run[i].again = 0.9 + 0.7 * i if i < ST[k].run.size() else 0.0
func _leave(u: Dictionary) -> void: u.st = "out"; u.t = 0.0; u.a = u.p
func _count() -> Array: return [{0: 0, 1: 1, 2: SQUADS}[level], {0: 0, 1: 1, 2: RUNNERS}[level]]

func advance(dt: float) -> void:
    var me: Vector3 = b.transform.affine_inverse() * c.W(); var live := level > 0 and not hold; var n: Array = _count()
    if ST.has(stage) and live:
        for u in fly: if not u.on and u.again > 0.0 and u.i < n[0]: u.again -= dt; if u.again <= 0.0: _come(u, ST[stage].fly[u.i][u.k], Vector3(0, 0, -1) if ST[stage].fly[u.i][u.k].z < -48.0 else Vector3(1.0 if ST[stage].fly[u.i][u.k].x > 11.0 else -1.0 if ST[stage].fly[u.i][u.k].x < 0.0 else 0.0, 0, 0.55).normalized())
        for u in run: if not u.on and u.again > 0.0 and u.i < n[1]: u.again -= dt; if u.again <= 0.0: _come(u, ST[stage].run[u.i], Vector3(1, 0, 0))
    for u in fly: if u.on: _fly(u, dt, me, live)
    for u in run: if u.on: _run(u, dt, me, live)
    # ---- 弾。飛ぶ距離は撃った時に決まっている(機体に当たる所まで)
    var keep: Array = []; var chest: Vector3 = c.W() + Vector3.UP * 1.1
    for q in bul:
        q[2] += dt; q[0] += q[1] * dt; q[5] += 1
        if q[5] % 3 == 0 and q[2] < q[3]:      # 動いてきた物に当たるなら、そこで止める
            var iv: Transform3D = b.transform.affine_inverse(); var p0: Vector3 = iv * q[0]; var h: Dictionary = b.arms.ray(p0, iv * (q[0] + q[1] * dt * 5.0)); if not h.is_empty(): q[3] = minf(q[3], q[2] + p0.distance_to(h.p) / q[1].length()); q[4] = true
        if q[2] > q[3]:
            if q[4]: fx.add_puff(q[0], Vector3.UP * 0.6, 0.24, 0.16, Color("ffb3c2"), true)
            continue
        if live and q[0].distance_squared_to(chest) < 0.42 and c.has_method("graze") and c.graze(q[0]): fx.add_puff(q[0], Vector3.ZERO, 0.45, 0.14, Color.WHITE, true); continue
        keep.append(q)
    bul = keep
    draw_all()
func _come(u: Dictionary, h: Vector3, out_: Vector3) -> void: u.on = true; u.st = "in"; u.t = 0.0; u.h = h; u.out = out_; u.cd = 0.9 + 0.55 * u.k + 0.35 * u.i; u.n = 0; u.air = 1.0
## 飛ぶ組: 外の空から持ち場へ来て、その場でわずかに揺れながら撃つ
func _fly(u: Dictionary, dt: float, me: Vector3, live: bool) -> void:
    u.t += dt; var far: Vector3 = u.h + u.out * 34.0 + Vector3.UP * 13.0; var was: Vector3 = u.p
    match u.st:
        "in": var f := clampf(u.t / 1.7, 0.0, 1.0); f = 1.0 - pow(1.0 - f, 3.0); u.p = far.lerp(u.h, f) - Vector3.UP * 5.0 * sin(f * PI) * (1.0 - f); if u.t >= 1.7: u.st = "stay"; u.t = 0.0
        "stay": u.p = u.h + Vector3(0.35 * sin(u.t * 0.9 + u.k * 2.0), 0.28 * sin(u.t * 1.5 + u.k), 0.30 * sin(u.t * 0.7 + u.i)) * smoothstep(0.0, 1.0, u.t)
        "out": var f := clampf(u.t / 1.5, 0.0, 1.0); u.p = (u.a as Vector3).lerp(far + Vector3.UP * 8.0, f * f); if f >= 1.0: u.on = false; return
    var v: Vector3 = (u.p - was) / maxf(dt, 0.0001) if u.t > dt * 1.5 else Vector3.ZERO; u.roll = lerpf(u.roll, clampf(v.dot(Vector3(cos(u.yaw), 0, -sin(u.yaw))) * -0.03, -0.6, 0.6) if u.st != "stay" else 0.0, 1.0 - exp(-6.0 * dt))
    _shoot(u, dt, me, live, Vector3(0.2, -0.36, 0.85), 0.0, 4, 3.4)
## 縁で構える組: 外から跳んで来て、降りた所から動かない。引き上げる時も外へ跳ぶ
func _run(u: Dictionary, dt: float, me: Vector3, live: bool) -> void:
    u.t += dt
    match u.st:
        "in": var f := clampf(u.t / 0.85, 0.0, 1.0); u.air = 1.0 - f; u.p = (u.h + u.out * 13.0 - Vector3.UP * 2.0).lerp(u.h, f) + Vector3.UP * ST.get(stage, {}).get("hop", 5.6) * 4.0 * f * (1.0 - f)
        "out": var f := clampf(u.t / 1.0, 0.0, 1.0); u.air = maxf(f, 0.01); u.p = u.a + u.out * 16.0 * f + Vector3.UP * (11.0 * f - 12.0 * f * f); if f >= 1.0: u.on = false; return
    if u.st == "in" and u.t >= 0.85: u.st = "stay"; u.t = 0.0; u.air = 0.0; u.p = u.h; fx.dust(b.W(u.p), 0.7, 5)
    _shoot(u, dt, me, live, Vector3(0.58, 0.44, 1.05), 1.02, 3, 2.9)
## 撃つ前に狙う帯を決めて(セラが今いる所を中心に、道に沿って左右へ)、向き切ってから、帯の端から端へ掃く
func _shoot(u: Dictionary, dt: float, me: Vector3, live: bool, gun: Vector3, hip: float, shots: int, rest: float) -> void:
    var o: Vector3 = u.p + Vector3.UP * hip; u.cd -= dt; var to: Vector3 = me + Vector3.UP * 0.9; var on: bool = u.st == "stay" and live and o.distance_to(me) < 34.0
    if u.n > 0 or u.cd < 0.55:
        if u.n == 0 and u.cd + dt >= 0.55 or u.z == Vector3.ZERO: var lane := Vector3(0, 0, 1).rotated(Vector3.UP, 0.5 * (u.k - 1)) * (2.6 if (u.i + u.k) % 2 == 0 else -2.6); u.z = to - lane; u["e"] = to + lane
        var f: float = float(u.n) / (shots - 1); to = (u.z as Vector3).lerp(u.e, f)
    var w := Basis(Vector3.UP, u.yaw) * Basis(Vector3.RIGHT, u.pit); var side := 1.0 if u.n % 2 == 0 else -1.0; var d := to - (o + w * (gun * Vector3(0, 1, 1)))
    if u.st == "in" or u.st == "out": var h: Vector3 = -u.out if u.st == "in" else u.out; u.yaw = lerp_angle(u.yaw, atan2(h.x, h.z), 1.0 - exp(-8.0 * dt)); u.pit = lerpf(u.pit, 0.1, 1.0 - exp(-5.0 * dt)); return
    u.yaw = lerp_angle(u.yaw, atan2(d.x, d.z), 1.0 - exp(-13.0 * dt)); u.pit = lerpf(u.pit, clampf(-atan2(d.y, Vector2(d.x, d.z).length()), -0.7, 0.9 if hip == 0.0 else 0.5), 1.0 - exp(-13.0 * dt))
    if u.cd <= 0.0:
        if not on: u.cd = 0.8; u.n = 0; return
        w = Basis(Vector3.UP, u.yaw) * Basis(Vector3.RIGHT, u.pit); fire(o + w * (gun * Vector3(side, 1, 1)), w.z * 10.0, ("f%d" % (u.i * PER + u.k)) if hip == 0.0 else "r%d" % u.i)
        if u.n % 2 == 0: c.snd("shot", 0.2)
        u.n += 1; u.cd = 0.16
        if u.n >= shots: u.n = 0; u.cd = rest + rng.randf_range(0.0, 0.5); u.z = Vector3.ZERO
func fire(p: Vector3, v: Vector3, id := "") -> void:      # 機体の座標で渡す
    if bul.size() >= BUL: return
    var h: Dictionary = b.arms.ray(p, p + v * 3.6); var life: float = 3.6 if h.is_empty() else p.distance_to(h.p) / v.length()
    bul.append([b.W(p), b.transform.basis * v, 0.0, life, not h.is_empty(), bul.size()]); fired.append([id, p, v])
## 首が来る時などに、いったん全部引き上げる
func flee(_to := Vector3.ZERO) -> void:
    for u in fly + run: if u.on and u.st != "out": _leave(u); u.again = 0.0
func back(sec := 0.5) -> void: var k := stage; stage = ""; set_stage(k); for u in fly + run: if u.again > 0.0: u.again += sec
## 半径 r の中にいるものを壊す(壊さなくても進める)。戻り値は数
func sweep(p: Vector3, r: float) -> int:
    var n := 0
    for u in fly: if u.on and b.W(u.p).distance_to(p) < r + 0.7: u.on = false; _pop(b.W(u.p)); n += 1
    for u in run: if u.on and u.air <= 0.0 and (b.W(u.p) + Vector3.UP * 0.9).distance_to(p) < r + 0.5: u.on = false; _pop(b.W(u.p) + Vector3.UP * 0.9); n += 1
    kills += n; return n
func _pop(p: Vector3) -> void: fx.explode(p, 0.75); c.snd("pop", 0.7)

## 本体の姿勢(機体の座標)
func pose(u: Dictionary, hip: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, u.yaw) * Basis(Vector3.RIGHT, u.pit) * Basis(Vector3.BACK, u.roll if hip == 0.0 else 0.0), u.p + Vector3.UP * hip)
func draw_all() -> void:
    var a := 0; var o := 0; var T: float = c.T; var g: Transform3D = b.transform
    for u in fly:
        if not u.on: continue
        var x := g * pose(u, 0.0); mm.mob_fly.set_instance_transform(a, x); a += 1
        for sx in [-1.12, 1.12]: mm.mob_rotor.set_instance_transform(o, x * Transform3D(Basis(Vector3.UP, T * 31.0 * signf(sx)), Vector3(sx, 0.2, -0.1))); o += 1
    mm.mob_fly.visible_instance_count = a; mm.mob_rotor.visible_instance_count = o; a = 0; o = 0
    for u in run:
        if not u.on: continue
        var y := Basis(Vector3.UP, u.yaw); var hip: Vector3 = u.p + Vector3.UP * 1.02; mm.mob_run.set_instance_transform(a, g * pose(u, 1.02)); a += 1
        for sx in [-1.0, 1.0]: mm.mob_leg.set_instance_transform(o, g * Transform3D(y * Basis(Vector3.RIGHT, -0.7 * smoothstep(0.0, 0.25, u.air) * (1.0 if sx > 0 else 0.55)), hip + y * Vector3(sx * 0.42, 0, 0))); o += 1
    mm.mob_run.visible_instance_count = a; mm.mob_leg.visible_instance_count = o
    var eye: Vector3 = c.cpos
    for i in bul.size(): mm.bul.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.20 * minf(1.0, 0.35 + bul[i][2] * 5.0) * clampf(eye.distance_to(bul[i][0]) / 7.5, 0.12, 1.0))), bul[i][0]))
    mm.bul.visible_instance_count = bul.size()
