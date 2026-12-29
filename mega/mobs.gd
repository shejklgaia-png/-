extends Node3D
## ロックできない小型の敵。5種類。どれもまとめ描き(いる種類の分だけ描く)。
##  fly   回転翼。3機ひと組で浮いて、とがった速い弾で道を掃く
##  run   二本脚。縁に構えて、丸い弾をゆっくり撃つ
##  air   爆撃。上を通り過ぎながら、まっすぐ一列に爆弾を落とす。通る線は、飛んで来る前に決まる
##  cling 張り付き。壁や天井の裏に取り付き、曲がって落ちるロケットを2発ずつ撃つ
##  eye   照射。遠くに浮き、細い線で狙いを付けてから、同じ所へ太い光線を撃つ
## 決まった持ち場へ来て、そこから動かずに撃つ。セラを追いかけない。区間が変わると引き上げる。倒さなくても先へ進める。
## 撃つ場所は、構え始めた時に決める(道の上を掃くように撃つ)。弾は銃口から、銃の向きに出て、機体に当たれば止まる。
var c: Node; var b: Node3D; var fx: Node3D; var rng := RandomNumberGenerator.new()
const SQUADS := 3; const PER := 3; const RUNNERS := 4; const BUL := 150
var air: Array = []; var cling: Array = []; var eye: Array = []; var drop: Array = []; var beams: Array = []
const AIRS := 2; const CLINGS := 2; const EYES := 2; const DROPS := 28; const CS := 0.85      # CS=張り付き型の大きさ
var level := 2                                  # 0なし 1少ない 2多い
var fly: Array = []; var run: Array = []; var bul: Array = []; var stage := ""
var mm := {}; var kills := 0; var hold := false; var fired: Array = []
## 区間ごとの持ち場。fly=[[3機の場所],来る方向], run=[場所…]。座標は機体の座標。cling=[[壁の場所, 壁の外向き]…], eye=[場所…], air=一度に来る数
const ST := {
    "ground": {"fly": [[Vector3(27, 8.0, 37), Vector3(30, 9.2, 39.5), Vector3(33, 8.2, 42)]], "run": [Vector3(30.8, 0, 41.5), Vector3(27.4, 0, 37.5)], "air": 2},
    "C": {"fly": [[Vector3(26, 13, 31), Vector3(29, 14.2, 33.5), Vector3(32, 13.2, 36)]], "run": [Vector3(30.8, 0, 41.5), Vector3(27.4, 0, 37.5)], "cling": [[Vector3(11.6, 9.6, 48.4), Vector3(1, 0, 0)]], "eye": [Vector3(25.0, 13.0, 55.0)]},
    "deck1_f": {"fly": [[Vector3(26.5, 13.4, 12), Vector3(29, 14.6, 14.5), Vector3(31.5, 13.6, 17)]], "run": [Vector3(20.6, 9.5, 5.4), Vector3(15.7, 9.5, 11.8)], "cling": [[Vector3(16.4, 13.78, 22.55), Vector3(0, -1, 0)], [Vector3(15.35, 13.54, 3.75), Vector3(0, -0.68, 0.73)]], "air": 1},
    "deck1_m": {"fly": [[Vector3(27, 14.2, -9), Vector3(29.6, 15.4, -6.5), Vector3(32, 14.4, -4)]], "run": [Vector3(15.6, 9.5, -12.6)], "cling": [[Vector3(15.9, 14.3, -12.8), Vector3(0, -1, 0)], [Vector3(12.39, 10.95, -13.45), Vector3(1, 0, 0)]]},
    "deck2": {"fly": [[Vector3(28.4, 19.2, -5), Vector3(30.6, 20.4, -8), Vector3(32.8, 19.4, -11)]], "run": [Vector3(13.0, 15, -28.9)], "cling": [[Vector3(13.0, 21.8, -15.9), Vector3(0, -1, 0)], [Vector3(13.6, 21.8, -22.0), Vector3(0, -1, 0)]], "eye": [Vector3(25.5, 19.6, -25.0)]},
    "hoist": {"fly": [[Vector3(32, 21.0, -21), Vector3(34.5, 22.2, -24), Vector3(33, 24.4, -28)]], "run": [], "eye": [Vector3(30.5, 28.0, -7.0), Vector3(35.0, 25.0, -13.0)]},
    "deck3": {"fly": [[Vector3(24.5, 26.4, -5), Vector3(27, 27.6, -2.5), Vector3(29.5, 26.6, 0)]], "run": [Vector3(9.7, 22.5, -12.4)], "hop": 3.0, "cling": [[Vector3(10.7, 28.8, -19.8), Vector3(0, -1, 0)]]},
    "bed": {"fly": [[Vector3(-7, 38.6, -51.5), Vector3(0, 40.0, -52.5), Vector3(7, 38.6, -51.5)]], "run": [], "air": 2, "eye": [Vector3(25.0, 43.5, -30.0), Vector3(-25.0, 43.5, -27.0)]}}

func _mk(k: String, mesh: Mesh, n: int, mat: Material) -> void:
    var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.mesh = mesh; m.instance_count = n; m.visible_instance_count = 0; mm[k] = m
    var i := MultiMeshInstance3D.new(); i.multimesh = m; i.material_override = mat; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.custom_aabb = AABB(Vector3(-200, -40, -200), Vector3(400, 160, 400)); i.set_meta("sera_no_view_edges", true); add_child(i)
func setup() -> void:
    rng.seed = 5; set_meta("sera_no_view_edges", true)
    for k in ["mob_fly", "mob_rotor", "mob_run", "mob_leg"]: if b.parts.has(k): b.parts[k].visible = false      # 前の簡素な形は使わない
    var m := ShaderMaterial.new(); m.shader = preload("res://mega/mega_kit.gd").paint(fx.SH); _mk("bul", fx.Trace.body(0, 7), BUL, m)      # 遅い弾は、二本脚が撃つ擲弾。速い弾と光線は、光の筋(trace.gd)で描く
    var M: Dictionary = preload("res://mega/mega_kit.gd").load_model("res://mega/mob.glb")
    for q in [["mob_fly", SQUADS * PER], ["mob_rotor", SQUADS * PER * 2], ["mob_run", RUNNERS], ["mob_leg", RUNNERS * 2], ["mob_air", AIRS], ["mob_cling", CLINGS], ["mob_eye", EYES], ["mob_ring", EYES], ["mob_rkt", DROPS]]: _mk(q[0], M.parts[q[0]].mesh, q[1], b.shared)
    M.root.free()
    clear()
func _unit(i: int, k: int) -> Dictionary: return {"on": false, "st": "", "p": Vector3.ZERO, "h": Vector3.ZERO, "out": Vector3.RIGHT, "t": 0.0, "wait": 0.0, "yaw": 0.0, "pit": 0.0, "roll": 0.0, "i": i, "k": k, "cd": 0.0, "n": 0, "a": Vector3.ZERO, "z": Vector3.ZERO, "air": 0.0, "again": 0.0}
func clear() -> void:
    fly.clear(); run.clear(); bul.clear(); air.clear(); cling.clear(); eye.clear(); drop.clear(); beams.clear(); kills = 0; stage = ""
    for i in SQUADS * PER: fly.append(_unit(i / PER, i % PER))
    for i in RUNNERS: run.append(_unit(i, 0))
    for q in [[air, AIRS], [cling, CLINGS], [eye, EYES]]: for i in q[1]: var u := _unit(i, 0); u["b"] = Basis.IDENTITY; u["w"] = Basis.IDENTITY; u["e"] = Vector3.ZERO; u["ch"] = 0.0; u["spin"] = 0.0; q[0].append(u)
## 区間が変わった: いる物は引き上げ、次の持ち場へ新しい組が来る
func set_stage(k: String) -> void:
    k = {"E": "C", "A": "C", "barrel": "deck1_m", "roof": "deck2"}.get(k, k)
    if k == stage: return
    stage = k
    for u in fly + run + air + cling + eye:
        if u.on and u.st != "out": _leave(u)
        u.wait = 0.0; u.again = 0.0
    if not ST.has(k): return
    for i in SQUADS:
        for j in PER: fly[i * PER + j].again = 0.5 + 1.5 * i + 0.16 * j if i < ST[k].fly.size() else 0.0
    for i in RUNNERS: run[i].again = 0.9 + 0.7 * i if i < ST[k].run.size() else 0.0
    for i in AIRS: air[i].again = 3.2 + 0.45 * i if i < ST[k].get("air", 0) else 0.0
    for i in CLINGS: cling[i].again = 1.4 + 0.9 * i if i < ST[k].get("cling", []).size() else 0.0
    for i in EYES: eye[i].again = 2.0 + 1.6 * i if i < ST[k].get("eye", []).size() else 0.0
func _leave(u: Dictionary) -> void:
    c.snd("mob_depart", 0.24)
    u.st = "out"; u.t = 0.0; u.a = u.p
func _count() -> Array: return [{0: 0, 1: 1, 2: SQUADS}[level], {0: 0, 1: 1, 2: RUNNERS}[level]]

func advance(dt: float) -> void:
    var me: Vector3 = b.transform.affine_inverse() * c.W(); var live := level > 0 and not hold; var n: Array = _count()
    if ST.has(stage) and live:
        for u in fly: if not u.on and u.again > 0.0 and u.i < n[0]: u.again -= dt; if u.again <= 0.0: _come(u, ST[stage].fly[u.i][u.k], Vector3(0, 0, -1) if ST[stage].fly[u.i][u.k].z < -48.0 else Vector3(1.0 if ST[stage].fly[u.i][u.k].x > 11.0 else -1.0 if ST[stage].fly[u.i][u.k].x < 0.0 else 0.0, 0, 0.55).normalized(), "mob_rotor")
        for u in run: if not u.on and u.again > 0.0 and u.i < n[1]: u.again -= dt; if u.again <= 0.0: _come(u, ST[stage].run[u.i], Vector3(1, 0, 0), "mob_jump")
    for u in fly: if u.on: _fly(u, dt, me, live)
    for u in run: if u.on: _run(u, dt, me, live)
    if ST.has(stage) and live:
        var few := 2 if level > 1 else 1
        for u in air: if not u.on and u.again > 0.0 and u.i < few: u.again -= dt; if u.again <= 0.0: _call(u, me)
        for u in cling: if not u.on and u.again > 0.0 and u.i < few: u.again -= dt; if u.again <= 0.0: _come(u, ST[stage].cling[u.i][0], Vector3(1, -0.30, 0), "mob_jump"); _face(u, me)
        for u in eye: if not u.on and u.again > 0.0 and u.i < few: u.again -= dt; if u.again <= 0.0: _come(u, ST[stage].eye[u.i], Vector3(1.0 if ST[stage].eye[u.i].x > 0.0 else -1.0, 0.3, 0.4).normalized(), "mob_rotor")
    for u in air: if u.on: _air(u, dt, live)
    for u in cling: if u.on: _cling(u, dt, me, live)
    beams.clear()
    for u in eye: if u.on: _eye(u, dt, me, live)
    _drops(dt, live)
    # ---- 弾。飛ぶ距離は撃った時に決まっている(機体に当たる所まで)
    var keep: Array = []; var chest: Vector3 = c.W() + Vector3.UP * 1.1
    for q in bul:
        q[2] += dt; q[0] += q[1] * dt; q[5] += 1
        if q[5] % 3 == 0 and q[2] < q[3]:      # 動いてきた物に当たるなら、そこで止める
            var iv: Transform3D = b.transform.affine_inverse(); var p0: Vector3 = iv * q[0]; var h: Dictionary = b.arms.ray(p0, iv * (q[0] + q[1] * dt * 5.0)); if not h.is_empty(): q[3] = minf(q[3], q[2] + p0.distance_to(h.p) / q[1].length()); q[4] = true
        if q[2] > q[3]:
            if q[4]:
                fx.strike(q[0], -(q[1] as Vector3).normalized())
                c.snd("mob_ricochet", 0.24 if (q[1] as Vector3).length_squared() > 225.0 else 0.34)
            continue
        if live and q[0].distance_squared_to(chest) < 0.42 and c.has_method("graze") and c.graze(q[0]): fx.strike(q[0], -(q[1] as Vector3).normalized()); continue
        keep.append(q)
    bul = keep
    draw_all()
func _come(u: Dictionary, h: Vector3, out_: Vector3, arrival: String) -> void:
    c.snd(arrival, 0.28)
    u.on = true; u.st = "in"; u.t = 0.0; u.h = h; u.out = out_; u.cd = 0.9 + 0.55 * u.k + 0.35 * u.i; u.n = 0; u.air = 1.0
## 飛ぶ組: 外の空から持ち場へ来て、その場でわずかに揺れながら撃つ
func _fly(u: Dictionary, dt: float, me: Vector3, live: bool) -> void:
    u.t += dt; var far: Vector3 = u.h + u.out * 34.0 + Vector3.UP * 13.0; var was: Vector3 = u.p
    match u.st:
        "in": var f := clampf(u.t / 1.7, 0.0, 1.0); f = 1.0 - pow(1.0 - f, 3.0); u.p = far.lerp(u.h, f) - Vector3.UP * 5.0 * sin(f * PI) * (1.0 - f); if u.t >= 1.7: u.st = "stay"; u.t = 0.0
        "stay": u.p = u.h + Vector3(0.35 * sin(u.t * 0.9 + u.k * 2.0), 0.28 * sin(u.t * 1.5 + u.k), 0.30 * sin(u.t * 0.7 + u.i)) * smoothstep(0.0, 1.0, u.t)
        "out": var f := clampf(u.t / 1.5, 0.0, 1.0); u.p = (u.a as Vector3).lerp(far + Vector3.UP * 8.0, f * f); if f >= 1.0: u.on = false; return
    var v: Vector3 = (u.p - was) / maxf(dt, 0.0001) if u.t > dt * 1.5 else Vector3.ZERO; u.roll = lerpf(u.roll, clampf(v.dot(Vector3(cos(u.yaw), 0, -sin(u.yaw))) * -0.03, -0.6, 0.6) if u.st != "stay" else 0.0, 1.0 - exp(-6.0 * dt))
    _shoot(u, dt, me, live, Vector3(0.2, -0.36, 0.85), 0.0, 5, 3.4)
## 縁で構える組: 外から跳んで来て、降りた所から動かない。引き上げる時も外へ跳ぶ
func _run(u: Dictionary, dt: float, me: Vector3, live: bool) -> void:
    u.t += dt
    match u.st:
        "in": var f := clampf(u.t / 0.85, 0.0, 1.0); u.air = 1.0 - f; u.p = (u.h + u.out * 13.0 - Vector3.UP * 2.0).lerp(u.h, f) + Vector3.UP * ST.get(stage, {}).get("hop", 5.6) * 4.0 * f * (1.0 - f)
        "out": var f := clampf(u.t / 1.0, 0.0, 1.0); u.air = maxf(f, 0.01); u.p = u.a + u.out * 16.0 * f + Vector3.UP * (11.0 * f - 12.0 * f * f); if f >= 1.0: u.on = false; return
    if u.st == "in" and u.t >= 0.85: u.st = "stay"; u.t = 0.0; u.air = 0.0; u.p = u.h; fx.dust(b.W(u.p), 0.7, 5); c.snd("mob_land", 0.48)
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
        w = Basis(Vector3.UP, u.yaw) * Basis(Vector3.RIGHT, u.pit); fire(o + w * (gun * Vector3(side, 1, 1)), w.z * (23.0 if hip == 0.0 else 9.0), ("f%d" % (u.i * PER + u.k)) if hip == 0.0 else "r%d" % u.i)
        u.n += 1; u.cd = 0.09 if hip == 0.0 else 0.20
        if u.n >= shots: u.n = 0; u.cd = rest + rng.randf_range(0.0, 0.5); u.z = Vector3.ZERO
func fire(p: Vector3, v: Vector3, id := "") -> void:      # 機体の座標で渡す
    if bul.size() >= BUL: return
    var h: Dictionary = b.arms.ray(p, p + v * 3.6); var life: float = 3.6 if h.is_empty() else p.distance_to(h.p) / v.length()
    # 上限で弾が出なかった時は鳴らさない。描画と同じ速度の境目で弾種を選ぶ。
    var fast := v.length_squared() > 225.0
    c.snd("mob_fly_shot" if fast else "mob_run_shot", 0.38 if fast else 0.49)
    bul.append([b.W(p), b.transform.basis * v, 0.0, life, not h.is_empty(), bul.size()]); fired.append([id, p, v]); var w: Vector3 = b.W(p); var d: Vector3 = b.transform.basis * v.normalized(); fx.trace.flash(w + d * 0.18, 0.42 if fast else 0.34); if bul.size() % 2 == 0: fx.trace.smoke(w + d * 0.2, d * 1.6 + Vector3.UP * 0.4, 0.08, 0.40, 0.55, 0.45)
## 首が来る時などに、いったん全部引き上げる
func flee(_to := Vector3.ZERO) -> void:
    for u in fly + run + air + cling + eye: if u.on and u.st != "out": _leave(u); u.again = 0.0
func back(sec := 0.5) -> void: var k := stage; stage = ""; set_stage(k); for u in fly + run + air + cling + eye: if u.again > 0.0: u.again += sec
## 半径 r の中にいるものを壊す(壊さなくても進める)。戻り値は数
func sweep(p: Vector3, r: float) -> int:
    var n := 0
    for u in fly: if u.on and b.W(u.p).distance_to(p) < r + 0.7: u.on = false; _pop(b.W(u.p)); n += 1
    for u in run: if u.on and u.air <= 0.0 and (b.W(u.p) + Vector3.UP * 0.9).distance_to(p) < r + 0.5: u.on = false; _pop(b.W(u.p) + Vector3.UP * 0.9); n += 1
    for u in cling + eye + air: if u.on and b.W(u.p + (u.w.y * 0.5 if u in cling else Vector3.ZERO)).distance_to(p) < r + 0.8: u.on = false; _pop(b.W(u.p)); n += 1
    kills += n; return n
func _pop(p: Vector3) -> void: fx.explode(p, 0.75); c.snd("mob_wreck", 0.67)

# ---- 爆撃: 飛ぶ線を、来る前に決める(その時セラがいる所を通る)。機体の部品にぶつからない高さと向きを選び、無ければ来ない
func _call(u: Dictionary, me: Vector3) -> void:
    u.again = 1.5; var side := 0.0 if u.i == 0 else (6.4 if rng.randf() < 0.5 else -6.4)
    for h in [9.0, 12.0, 16.0, 21.0]:
        for d in [Vector3(0, 0, 1), Vector3(-0.5, 0, 0.87), Vector3(0.5, 0, 0.87), Vector3(0, 0, -1), Vector3(-1, 0, 0)]:
            var t := Vector3(d.z, 0, -d.x); var o: Vector3 = me + Vector3.UP * h + t * side; var free := true
            for q in [0.0, 2.9, -2.9]:      # 入って来る坂、真ん中、出て行く坂
                for e in [[-58.0, 7.0, -21.0, 0.0], [-21.0, 0.0, 17.0, 0.0], [17.0, 0.0, 58.0, 9.0]]:
                    var a0: Vector3 = o + t * q + d * e[0] + Vector3.UP * e[1]; var a1: Vector3 = o + t * q + d * e[2] + Vector3.UP * e[3]
                    if not b.arms.ray(a0, a1).is_empty() or not b.arms.ray(a1, a0).is_empty(): free = false; break
                if not free: break
            if not free: continue
            u.on = true; u.st = "pass"; u.t = 0.0; u.n = 0; u.a = o; u.out = d; u.z = me; u.p = o - d * 58.0; u["h1"] = h; c.snd("mob_rotor", 0.23); return
const AIRV := 17.0; const FALL := 15.0
func _air(u: Dictionary, dt: float, live: bool) -> void:
    u.t += dt; var s: float = -58.0 + AIRV * u.t; var d: Vector3 = u.out; var t := Vector3(d.z, 0, -d.x)
    if u.st == "out":
        u.p += (d * AIRV + Vector3.UP * 9.0 * u.t) * dt; u.w = Basis(t, Vector3.UP, d) * Basis(Vector3.RIGHT, -0.35 * smoothstep(0.0, 0.8, u.t)) * Basis(Vector3.BACK, 0.5 * smoothstep(0.0, 0.8, u.t))
        if u.t > 2.2: u.on = false
    else:
        u.p = u.a + d * s + Vector3.UP * (7.0 * smoothstep(-20.0, -58.0, s) + 9.0 * smoothstep(16.0, 58.0, s)); u.w = Basis(t, Vector3.UP, d) * Basis(Vector3.RIGHT, 0.22 * smoothstep(-50.0, -34.0, s) * (1.0 - smoothstep(-24.0, -12.0, s)) - 0.30 * smoothstep(14.0, 30.0, s)) * Basis(Vector3.BACK, 0.05 * sin(u.t * 3.0 + u.i))
        # 進入から約3.4秒で上空を通過。飛行音が最も大きくなる約0.7秒前に鳴らす。
        if s >= -12.0 and s - AIRV * dt < -12.0: c.snd("mob_flyby", 0.40)
        if s >= 17.0 and s - AIRV * dt < 17.0: c.snd("mob_depart", 0.32)
        # 落ちるまでの時間を引いて放す。落ちる所は、決めた線の上に 2.5m おき
        var tf := sqrt(2.0 * float(u.h1) / FALL); var hit: float = s + AIRV * 0.55 * tf; var k := int(floorf((hit + 7.5) / 2.5))
        if live and k >= u.n and k < 7 and hit > -7.6: u.n = k + 1; drop.append({"p": u.p - Vector3.UP * 0.4, "v": d * AIRV * 0.55, "g": FALL, "t": 0.0, "x": u.w, "path": [], "id": rng.randi()}); c.snd("mob_release", 0.34)
        if s > 58.0: u.on = false; u.again = rng.randf_range(5.5, 7.5) if ST.has(stage) and u.i < ST[stage].get("air", 0) else 0.0
# ---- 張り付き: 外から跳んで来て、体をひねって足から付く。頭はセラの来る方へ向ける
func _face(u: Dictionary, me: Vector3) -> void:
    var n: Vector3 = (ST[stage].cling[u.i][1] as Vector3).normalized(); var z: Vector3 = me - u.h; z = z - n * z.dot(n); z = z.normalized() if z.length() > 0.5 else Vector3.DOWN; u.b = Basis(n.cross(z), n, z); u.cd = 1.5 + 0.8 * u.i
func _cling(u: Dictionary, dt: float, me: Vector3, live: bool) -> void:
    u.t += dt; var n: Vector3 = u.b.y; var fl := Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0))
    match u.st:
        "in":
            var f := clampf(u.t / 1.15, 0.0, 1.0); var a: Vector3 = u.h + u.out * 24.0; var m: Vector3 = u.h + n * 3.2 + Vector3(5.0, 0, 0); u.p = a.lerp(m, f).lerp(m.lerp(u.h, f), f); u.w = Basis(Quaternion(fl).slerp(Quaternion(u.b), smoothstep(0.45, 0.95, f)))
            if f >= 1.0: u.st = "stay"; u.t = 0.0; u.p = u.h; u.w = u.b; fx.dust(b.W(u.p), 0.6, 4); fx.spark(b.W(u.p), b.transform.basis * n, 5, 5.0); c.snd("mob_attach", 0.48)
        "out": var f := clampf(u.t / 1.1, 0.0, 1.0); u.p = u.a + n * 6.0 * f * (1.0 - f) + u.out * 26.0 * f * f; u.w = Basis(Quaternion(u.b).slerp(Quaternion(fl.rotated(Vector3.UP, PI)), smoothstep(0.0, 0.5, f))); if f >= 1.0: u.on = false
        "stay":
            u.ch = maxf(0.0, u.ch - dt * 3.2); var sq := 1.0 - 0.10 * smoothstep(0.0, 0.25, u.t) * (1.0 - smoothstep(0.25, 0.6, u.t)); u.p = u.h; u.w = u.b * Basis(Vector3.UP, 0.05 * sin(u.t * 0.8 + u.i)) * Basis(Vector3.RIGHT, -0.07 * u.ch); u.w.y *= sq
            u.cd -= dt; if u.cd > 0.0: return
            if not live or (u.h as Vector3).distance_to(me) > 32.0: u.cd = 0.8; return
            var sx := -1.0 if u.n % 2 == 0 else 1.0; var o: Vector3 = u.h + u.b * (Vector3(0.46 * sx, 1.28, 0.42) * CS); var dir: Vector3 = (u.b * Vector3(0.12 * sx, 0.72, 0.70)).normalized()
            var lane := Vector3(rng.randf_range(-0.6, 0.6), 0, 1.5 * sx + rng.randf_range(-0.5, 0.5)); if u.n == 0: u.z = me
            var to: Vector3 = u.z + lane; var m: Vector3 = o + dir * clampf(o.distance_to(to) * 0.45, 2.0, 5.5); var path := [o]; var ok := true
            for i in range(1, 15): var f := i / 14.0; path.append(o.lerp(m, f).lerp(m.lerp(to, f), f))
            for i in range(1, 13): if not b.arms.ray(path[i], path[i + 1] + (Vector3.UP * 0.35 if i > 10 else Vector3.ZERO)).is_empty(): ok = false; break
            if not ok or drop.size() >= DROPS: u.cd = 0.7; u.n = 0; return      # 通れる道が無い時は撃たない
            var sec := clampf(o.distance_to(to) / 9.0, 0.95, 1.9); drop.append({"p": o, "v": dir * 6.0, "g": 0.0, "t": 0.0, "x": Basis.IDENTITY, "path": path, "sec": sec, "id": rng.randi()}); u.ch = 1.0; c.snd("mob_rocket", 0.58); fx.trace.flash(b.W(o), 0.5); for i in 3: fx.trace.smoke(b.W(o), b.transform.basis * dir * -2.2 + fx.r3(0.5), 0.16, 0.62, 0.7, 0.55)
            u.n += 1; u.cd = 0.22 if u.n < 2 else rng.randf_range(3.4, 4.4); if u.n >= 2: u.n = 0
# ---- 照射: 細い線でセラを追い(0.55秒)、そこで止めて(0.6秒)、止めた所へ太い光線。止まった後に線から離れれば当たらない
func _eye(u: Dictionary, dt: float, me: Vector3, live: bool) -> void:
    u.t += dt; u.spin += dt * (1.2 + 15.0 * u.ch); var far: Vector3 = u.h + u.out * 34.0
    match u.st:
        "in": var f := 1.0 - pow(1.0 - clampf(u.t / 1.8, 0.0, 1.0), 3.0); u.p = far.lerp(u.h, f); if u.t >= 1.8: u.st = "stay"; u.t = 0.0; u.cd = 0.6 + 0.9 * u.i
        "out": var f := clampf(u.t / 1.5, 0.0, 1.0); u.p = (u.a as Vector3).lerp(far, f * f); u.ch = 0.0; if f >= 1.0: u.on = false; return
        "stay": u.p = u.h + Vector3(0.3 * sin(u.t * 0.7), 0.35 * sin(u.t * 1.1 + u.i), 0.3 * sin(u.t * 0.9)) * smoothstep(0.0, 1.0, u.t)
    var chest := me + Vector3.UP * 0.9; var aim: Vector3 = chest if u.n < 2 else u.e; var g: Vector3 = u.p + u.w.z * 0.98; var d: Vector3 = (aim - u.p).normalized() if u.st == "stay" else (-u.out if u.st == "in" else u.out); var x := Vector3.UP.cross(d).normalized()
    if u.n < 2: u.w = Basis(Quaternion(u.w.orthonormalized()).slerp(Quaternion(Basis(x, d.cross(x), d)), 1.0 - exp(-9.0 * dt)))
    if u.st != "stay": return
    u.cd -= dt; if not live: u.n = 0; u.ch = lerpf(u.ch, 0.0, 0.1); u.cd = maxf(u.cd, 0.8); return
    match u.n:
        0:
            u.ch = lerpf(u.ch, 0.0, 1.0 - exp(-5.0 * dt)); if u.cd > 0.0: return
            var r: Dictionary = b.arms.ray(g, chest); if g.distance_to(chest) > 44.0 or (not r.is_empty() and (r.p as Vector3).distance_to(chest) > 1.0): u.cd = 0.7; return      # 見通せない時は狙わない
            u.n = 1; u.cd = 0.55; c.snd("mob_scan", 0.45)
        1: beams.append([g, _end(g, u.w.z), 0.022]); u.ch = lerpf(u.ch, 0.5, 1.0 - exp(-6.0 * dt)); if u.cd <= 0.0: u.n = 2; u.cd = 0.6; u.e = g + u.w.z * 60.0; c.snd("mob_lock", 0.62)
        2: u.ch = lerpf(u.ch, 1.0, 1.0 - exp(-8.0 * dt)); if fmod(u.cd, 0.12) < 0.08: beams.append([g, _end(g, u.w.z), 0.03 + 0.03 * u.ch]); if u.cd <= 0.0: u.n = 3; u.cd = 0.42; u["hit"] = false; c.snd("mob_beam", 0.66)
        3:
            var e := _end(g, u.w.z); var k: float = smoothstep(0.0, 0.05, 0.42 - u.cd) * smoothstep(0.0, 0.16, u.cd); beams.append([g, e, 0.02 + 0.19 * k]); if int(u.t * 60.0) % 3 == 0: fx.spark(b.W(e), b.transform.basis * (Vector3.UP - u.w.z * 0.5), 3, 6.0); fx.trace.flash(b.W(e), 0.55); fx.trace.smoke(b.W(e), Vector3.UP * 1.0, 0.16, 0.7, 0.7, 0.5, Color(0.20, 0.19, 0.18))
            if not u.hit and k > 0.5 and Geometry3D.get_closest_point_to_segment(chest, g, e).distance_to(chest) < 0.62 and c.has_method("graze"): u.hit = true; c.graze(b.W(Geometry3D.get_closest_point_to_segment(chest, g, e)))
            if u.cd <= 0.0: u.n = 0; u.cd = rng.randf_range(2.8, 3.8)
func _end(o: Vector3, d: Vector3) -> Vector3: var r: Dictionary = b.arms.ray(o, o + d * 60.0); var e: Vector3 = o + d * 60.0 if r.is_empty() else r.p; return o + d * (o.y / maxf(-d.y, 0.001)) if e.y < 0.0 and d.y < 0.0 else e
# ---- 落ちる爆弾と、曲がって飛ぶロケット。何かに当たった所で破裂し、近くにいる時だけ軽く当たる
func _drops(dt: float, live: bool) -> void:
    var keep: Array = []; var w: Vector3 = c.W()
    for i in drop.size():
        var q: Dictionary = drop[i]; q.t += dt; var was: Vector3 = q.p; var end := false
        if q.path.is_empty(): q.v += Vector3.DOWN * q.g * dt; q.p += q.v * dt
        else: var f: float = q.t / q.sec; f = f * (0.55 + 0.45 * f) * 14.0; var k := mini(int(f), 13); q.p = (q.path[k] as Vector3).lerp(q.path[k + 1], minf(f - k, 1.0)); end = f >= 14.0
        var d: Vector3 = q.p - was; if d.length() > 0.001: d = d.normalized(); var x := (Vector3.UP if absf(d.y) < 0.97 else Vector3.RIGHT).cross(d).normalized(); q.x = Basis(x, d.cross(x), d) * Basis(Vector3.BACK, q.t * 5.0)
        if (i + int(q.t * 60.0)) % 2 == 0 and not end and (q.path.is_empty() or q.t > q.sec * 0.6): var h: Dictionary = b.arms.ray(was, q.p + d * 0.6); if not h.is_empty(): q.p = h.p; end = true
        if q.p.y <= 0.05: q.p.y = 0.05; end = true
        if not q.path.is_empty(): var e: Vector3 = b.W(q.p - d * 0.42); var d1: Vector3 = b.transform.basis * d; fx.trace.line(e - d1 * rng.randf_range(0.42, 0.70), e + d1 * 0.08, 0.11, 1.0, fx.Trace.AMBER); fx.trace.glow(e, 0.34, 0.8, fx.Trace.AMBER); if int(q.t * 60.0) % 2 == 0: fx.trace.smoke(e - d1 * 0.5, d1 * 0.8 + fx.r3(0.2), 0.09, 0.46, 0.85, 0.55)
        if end or q.t > 6.0:
            var at: Vector3 = b.W(q.p); fx.explode(at + Vector3.UP * 0.25, 0.5); fx.dust(at, 0.75, 5); c.snd("mob_bomb" if q.path.is_empty() else "mob_burst", 0.47 if q.path.is_empty() else 0.59)
            if live and Vector2(at.x - w.x, at.z - w.z).length() < 1.25 and absf(at.y - w.y) < 2.2 and c.has_method("graze"): c.graze(at + Vector3.UP * 0.5)
            continue
        keep.append(q)
    drop = keep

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
    var at: Vector3 = c.cpos
    var oi := 0; var tr: Node3D = fx.trace
    for q in bul:
        var u: Vector3 = (q[1] as Vector3).normalized(); var p: Vector3 = q[0]
        if (q[1] as Vector3).length_squared() > 225.0: tr.line(p - u * 1.75 * minf(1.0, 0.15 + q[2] * 11.0), p + u * 0.14, 0.085); continue      # 機関砲の曳光弾
        # 擲弾: 黒い弾体。底の曳光剤が赤く燃え、細い煙を引く。わずかに首を振りながら回る
        var x := u.cross(Vector3.UP if absf(u.y) < 0.95 else Vector3.RIGHT).normalized(); var s: float = 0.135 * clampf(at.distance_to(p) / 5.0, 0.3, 1.0); var d := (u + x * 0.06 * sin(q[2] * 19.0) + x.cross(u) * 0.06 * cos(q[2] * 19.0)).normalized(); x = d.cross(x.cross(d)).normalized(); var e := p - d * s * 2.1
        mm.bul.set_instance_transform(oi, Transform3D(Basis(x * s, x.cross(d) * -s, d * s * 2.1), p)); oi += 1; tr.line(e - u * 0.55 * minf(1.0, q[2] * 6.0), e + d * s * 0.5, s * 0.80); tr.glow(e, s * (2.7 + 0.35 * sin(q[2] * 57.0)), 0.95)
        if q[5] % 5 == 0: tr.smoke(e, fx.r3(0.10), 0.06, 0.24, 0.65, 0.34)
    mm.bul.visible_instance_count = oi; var z := {"mob_air": 0, "mob_cling": 0, "mob_eye": 0, "mob_ring": 0, "mob_rkt": 0}
    for u in air: if u.on: mm.mob_air.set_instance_transform(z.mob_air, g * Transform3D(u.w, u.p)); z.mob_air += 1
    for u in cling: if u.on: mm.mob_cling.set_instance_transform(z.mob_cling, g * Transform3D(u.w * Basis.IDENTITY.scaled(Vector3.ONE * CS), u.p)); z.mob_cling += 1
    for u in eye:
        if not u.on: continue
        var x := g * Transform3D(u.w * Basis.IDENTITY.scaled(Vector3.ONE * 1.25), u.p); mm.mob_eye.set_instance_transform(z.mob_eye, x); mm.mob_ring.set_instance_transform(z.mob_eye, x * Transform3D(Basis(Vector3.BACK, u.spin), Vector3(0, 0, -0.38 + 0.5 * u.ch))); z.mob_eye += 1; z.mob_ring += 1
    var eye_at: Vector3 = c.cam.global_position
    for q in drop: if z.mob_rkt < DROPS and eye_at.distance_squared_to(q.p) > 12.0: mm.mob_rkt.set_instance_transform(z.mob_rkt, g * Transform3D(q.x, q.p)); z.mob_rkt += 1
    for q in beams:
        var a0: Vector3 = b.W(q[0]); var a1: Vector3 = b.W(q[1]); if a0.distance_to(a1) < 0.2: continue
        # 狙う間は、ちりに当たってまたたく細い線。撃つ時は、焼き切る光。両端が細らないよう、2本を向かい合わせに重ねる
        var aim: bool = q[2] < 0.07; var k: float = (0.34 + 0.16 * sin(T * 37.0) + 0.10 * sin(T * 91.0)) * (1.0 + 6.0 * (q[2] - 0.022)) if aim else 1.0; var w: float = q[2] * (0.55 if aim else 1.25 + 0.12 * sin(T * 73.0))
        tr.line(a0, a1, w, k); tr.line(a1, a0, w, k); tr.glow(a0, w * (3.0 if aim else 3.4), k); tr.glow(a1, 0.10 if aim else 0.62 + 0.1 * sin(T * 61.0), minf(1.0, k * 1.5))
    for k in z: mm[k].visible_instance_count = z[k]
    for q in get_children(): if q is MultiMeshInstance3D: q.visible = q.multimesh.visible_instance_count > 0      # いない種類は描かない
