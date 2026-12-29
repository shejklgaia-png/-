extends Node3D
## ブリキの作業ロボ。1人だけ、最初の甲板の低い排気口のかげにいる。攻撃しないし、攻撃の的にもならない(foes に入れない)。
## おろおろ → プレイヤーに気づく → 跳び上がって驚く → かげへ逃げ込み、頭を抱えて屈み、震える。
## 驚きは頭 → 肩 → ひじ → 胴 → 膝の順に遅れて伝わる。遅れは、部位ごとに固さの違うばねで出す
const AT := Vector3(19.75, 9.5, 28.6)      # 排気口の原点(機体座標)。ロボの座標もここが原点。+x=甲板の外側、-x=プレイヤーが通る側、+z=プレイヤーが来る側
const STAND := Vector3(-0.50, 0, -0.86); const HIDE := Vector3(-0.58, 0, -1.02)
const BIG := 1.62; const DUCT := 1.12 / BIG; const SEE := 7.6; const L1 := 0.25; const L2 := 0.35; const G1 := 0.31; const G2 := 0.31
## [固さ(回/秒), 減衰]。頭が先、胴が後
const F := {"pos": [2.0, 0.95], "yaw": [2.6, 0.85], "hip": [3.4, 0.52], "lean": [2.5, 0.55], "side": [2.2, 0.5], "tw": [2.8, 0.6], "hp": [5.0, 0.5], "hy": [4.6, 0.6], "hr": [4.0, 0.45], "sh": [5.5, 0.6], "L": [3.8, 0.55], "R": [3.5, 0.5], "hold": [4.0, 0.75], "lid": [9.0, 0.9], "px": [8.0, 1.0], "py": [8.0, 1.0], "ps": [9.0, 0.7], "toe": [4.0, 0.8], "in": [4.0, 0.8]}
const IDLE := {"pos": STAND, "yaw": 0.1, "hip": 0.655, "lean": 9.0, "side": 0.0, "tw": 0.0, "hp": 6.0, "hy": 0.0, "hr": 0.0, "sh": 0.03, "L": Vector3(0.10, 0.36, 0.25), "R": Vector3(-0.07, 0.20, 0.25), "hold": 0.0, "lid": -30.0, "px": 0.0, "py": 0.0, "ps": 1.0, "toe": 0.0, "in": 0.0}
## おろおろ。[始まる秒, 変える所]。物かげから覗く → 逆を見る → 重機を見上げる → 右往左往 → 後ろを気にする → 肩を落とす
const FRET := [[0.0, {"yaw": -0.25, "hy": 40.0, "hp": 4.0, "lean": 17.0, "side": 5.0, "px": 0.022, "hip": 0.64}], [0.85, {"yaw": 0.05, "hy": -44.0, "hp": 2.0, "lean": 12.0, "side": -5.0, "px": -0.022}],
    [1.6, {"hy": -18.0, "hp": -26.0, "lean": 0.0, "side": 0.0, "py": 0.018, "px": 0.0, "sh": 0.06, "lid": -40.0}], [2.35, {"pos": Vector3(-0.80, 0, -0.90), "yaw": -0.9, "hy": -20.0, "hp": 8.0, "lean": 14.0, "py": 0.0, "lid": -30.0, "sh": 0.03}],
    [3.05, {"pos": Vector3(-0.30, 0, -0.92), "yaw": 0.9, "hy": 24.0}], [3.75, {"pos": Vector3(-0.68, 0, -0.88), "yaw": -0.7, "hy": -30.0}], [4.45, {"pos": STAND, "yaw": -2.5, "hy": -26.0, "hp": 0.0, "lean": 10.0, "px": -0.02}],
    [5.3, {"yaw": 0.0, "hy": 10.0, "hp": 10.0, "px": 0.0, "R": Vector3(-0.16, 0.76, 0.22)}], [6.1, {"hy": -12.0, "hr": -8.0, "side": -4.0}], [6.7, {"R": Vector3(-0.07, 0.20, 0.25), "hr": 0.0, "side": 0.0, "hp": 22.0, "lean": 21.0, "sh": -0.03, "hip": 0.60, "lid": 18.0, "py": -0.012}], [7.7, {}]]
const LOOP := 7.9
var c: Node; var b: Node3D; var p := {}; var s := {}; var v := {}; var g := {}; var foot := []; var st := "fret"; var t := 0.0; var T := 0.0; var k := -1; var air := 0.0; var airv := 0.0; var fly := false
var cy := 0.0; var cv := 0.0; var ck := 0.0; var wind := 0.0; var wr := Transform3D(); var wv := Vector3.ZERO; var wspin := 0.0; var held := 1.0; var loose := false; var gone := 0.0; var was_shake := 0.0; var flin := 0.0; var beat := 0; var rate := 0.17; var up_ := 0.07; var next_peek := 0.0; var look := 0.0; var clanks := 0

func setup(parts: Dictionary, mat: Material) -> void:
    position = AT; scale = Vector3.ONE * BIG; set_meta("sera_no_view_edges", true)
    var own: ShaderMaterial = mat.duplicate(); own.set_shader_parameter("solid", 2.0); own.set_shader_parameter("flash", 0.09)      # 自機のまわりを透かす処理から外し、日かげでも沈まないよう少し明るくする
    for q in [["body", 1], ["head", 1], ["lid", 1], ["pupil", 2], ["cap", 1], ["key", 1], ["arm", 2], ["fore", 2], ["thigh", 2], ["shin", 2], ["foot", 2], ["wrench", 1], ["duct", 1], ["kit", 1]]:
        for i in q[1]: var mi := MeshInstance3D.new(); mi.mesh = parts["mob_tin_" + q[0]]; mi.material_override = own; mi.name = "%s%d" % [q[0], i]; add_child(mi); p[q[0] + (str(i) if q[1] > 1 else "")] = mi
    p.kit.transform = Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.10, 0, -1.62)); p.duct.scale = Vector3.ONE * DUCT; reset()
func reset() -> void:
    s = IDLE.duplicate(true); g = IDLE.duplicate(true); v.clear(); st = "fret"; t = 0.0; k = -1; air = 0.0; airv = 0.0; fly = false; cy = 0.0; cv = 0.0; ck = 0.0; held = 1.0; loose = false; gone = 0.0; flin = 0.0; beat = 0; look = 0.0; rate = 0.17; up_ = 0.07; foot = []
    for q in s: v[q] = s[q] * 0.0
    for i in 2: foot.append({"at": want(i), "yaw": s.yaw, "u": -1.0, "a": Vector3.ZERO, "ya": 0.0, "z": Vector3.ZERO, "yz": 0.0})
    pose()
func side(i: int) -> float: return 1.0 if i == 0 else -1.0
## 足を置きたい所。屈むほど内またへ
func want(i: int) -> Vector3: return s.pos + Basis(Vector3.UP, s.yaw) * Vector3(side(i) * lerpf(0.135, 0.105, s["in"]), 0, 0.02 + 0.10 * s["in"])
func go(q: Dictionary) -> void: g.merge(q, true)
## プレイヤーの位置(ロボの座標)
func who() -> Vector3: return ((b.transform.affine_inverse() * c.W()) - AT) / BIG
func seen(d: Vector3) -> bool:
    if c.surf != "deck1_f" or c.act == "leap" or c.quiet(): return false
    var cam: Camera3D = c.cam; var w: Vector3 = to_global(s.pos + Vector3.UP * 1.1)
    if cam.is_position_behind(w): return false
    var a: Vector2 = cam.unproject_position(w) / cam.get_viewport().get_visible_rect().size
    return d.length() < SEE and a.x > 0.04 and a.x < 0.96 and a.y > 0.1 and a.y < 0.95

func advance(dt: float) -> void:
    visible = c.surf in ["E", "C", "A", "deck1_f", "deck1_m"]
    if not visible: return
    var d := who() - Vector3(s.pos); d.y = 0.0
    if d.length() > 46.0: return
    T += dt; t += dt; var sk: float = b.s.shake
    if sk > 0.28 and was_shake <= 0.28: flinch(clampf(sk, 0.3, 0.8))
    was_shake = sk; flin = maxf(0.0, flin - dt)
    match st:
        "fret": fret(d, dt)
        "gasp": gasp(d)
        "cower": cower(d, dt)
        "rise": if t > 0.9: held = minf(1.0, held + dt * 3.0); loose = false
    if st == "rise" and t > 1.6: st = "fret"; t = 0.0; k = -1; go(IDLE); clanks = 0
    if fly: airv -= 13.0 * dt; air += airv * dt
    if fly and air <= 0.0 and airv < 0.0: air = 0.0; fly = false; v.hip -= 2.0; v.lean += 60.0; b.s.shake = maxf(b.s.shake, 0.0); c.snd("clank", 0.16)
    for q in g:
        var w: float = TAU * F[q][0]; v[q] = (v[q] + w * w * (g[q] - s[q]) * dt) / (1.0 + 2.0 * F[q][1] * w * dt + w * w * dt * dt); s[q] += v[q] * dt      # 固いばねでも発散しない解き方
    s.hip = clampf(s.hip, 0.17, 0.695); steps(dt); cap(dt); tool(dt); wind += dt * {"fret": 1.6, "gasp": 9.0, "cower": 0.5}.get(st, 1.0); pose()
## 近くで爆発や地響き: 首をすくめて目をつぶる
func flinch(a: float) -> void:
    if fly or (st == "gasp" and t < 0.6): return
    flin = 0.22 + a * 0.3; v.hip -= 2.2 * a; v.hp += 260.0 * a; v.sh += 1.2 * a; v.lean += 90.0 * a; cv = maxf(cv, 0.7 * a)
func fret(d: Vector3, dt: float) -> void:
    if t >= LOOP: t -= LOOP; k = -1
    while k + 1 < FRET.size() and t >= FRET[k + 1][0]: k += 1; go(FRET[k][1])
    var r := sin(T * TAU * 2.1) * 0.012; v.L.y += r * 6.0; v.R.y -= r * 6.0      # スパナを握り直す手
    look = look + dt if seen(d) else 0.0      # 着いてすぐは気づかない。おろおろを見せてから
    if look > (1.2 if d.length() > 6.0 else 0.15): look = 0.0; st = "gasp"; t = 0.0; beat = 0
## 気づく → 縮む → 跳び上がる → 固まる → 逃げ込む
func gasp(d: Vector3) -> void:
    var to := atan2(d.x, d.z); var on := func(n: int, at: float) -> bool: return beat == n and t >= at
    if on.call(0, 0.0): beat = 1; go({"hy": clampf(rad_to_deg(wrapf(to - s.yaw, -PI, PI)), -70.0, 70.0), "hp": -4.0, "hr": 0.0, "lid": -44.0, "ps": 0.55, "px": 0.0, "py": 0.0, "pos": s.pos}); v.hp += 120.0
    if on.call(1, 0.10): beat = 2; go({"sh": 0.075, "yaw": s.yaw + wrapf(to - s.yaw, -PI, PI) * 0.8}); v.sh += 0.8
    if on.call(2, 0.16): beat = 3; go({"L": Vector3(0.17, 0.44, 0.24), "R": Vector3(-0.17, 0.42, 0.24), "lean": 20.0, "hip": 0.50, "side": 0.0, "tw": 0.0}); v.hip -= 1.2
    if on.call(3, 0.31): beat = 4; fly = true; airv = 2.75; go({"hip": 0.69, "lean": -15.0, "hp": -12.0, "L": Vector3(0.44, 0.86, 0.12), "R": Vector3(-0.40, 0.92, 0.10), "hy": 0.0, "sh": 0.09, "toe": 0.7}); v.L += Vector3(2.0, 5.0, 0); v.R += Vector3(-2.0, 5.0, 0); v.hip += 1.6; cv = 3.3; ck = 1.0; drop(); c.snd("pop", 0.22)
    if on.call(4, 0.76): beat = 5; go({"hip": 0.58, "lean": -9.0, "hp": 6.0, "L": Vector3(0.15, 0.50, 0.33), "R": Vector3(-0.15, 0.60, 0.34), "toe": 0.0, "sh": 0.07, "pos": Vector3(s.pos) - Basis(Vector3.UP, to) * Vector3(0, 0, 0.12)})      # 身を引いて、両手で自分をかばう
    if on.call(5, 1.22): beat = 6; rate = 0.10; up_ = 0.09; go({"yaw": s.yaw - 1.0, "hy": 34.0, "lean": 26.0, "hip": 0.56, "pos": HIDE + Vector3(0.10, 0, -0.10), "L": Vector3(0.20, 0.62, 0.26), "R": Vector3(-0.20, 0.64, 0.26), "hold": 0.4, "lid": -20.0})
    if on.call(6, 1.52): beat = 7; go({"yaw": 0.85, "hy": 0.0, "pos": HIDE})
    if on.call(7, 1.74): beat = 8; go({"hip": 0.215, "lean": 31.0, "hp": 46.0, "hold": 1.0, "lid": 84.0, "ps": 0.8, "sh": 0.085, "toe": 1.0, "in": 1.0}); v.hip -= 1.4
    if t > 2.5: st = "cower"; t = 0.0; rate = 0.15; up_ = 0.05; next_peek = 4.2; gone = 0.0
## 頭を抱えて震える。ときどき薄目で確かめて、すぐ伏せる
func cower(d: Vector3, dt: float) -> void:
    var u := t - next_peek; var to := clampf(rad_to_deg(wrapf(atan2(d.x, d.z) - s.yaw, -PI, PI)), -50.0, 50.0)
    if u < 0.0 or flin > 0.0: go({"hip": 0.215, "lean": 31.0, "hp": 46.0, "hy": 0.0, "lid": 84.0, "hr": 0.0})
    elif u < 1.05: go({"hip": 0.27, "lean": 22.0, "hp": 2.0, "hy": to, "lid": 22.0, "hr": -6.0, "ps": 0.7})
    else: next_peek = t + 5.0 + fmod(T * 1.7, 2.4); v.hp += 200.0; v.hip -= 1.0; cv = 0.5
    gone = gone + dt if d.length() > 15.0 else 0.0
    if gone > 3.5: st = "rise"; t = 0.0; go(IDLE); go({"hip": 0.5, "lean": 24.0, "hy": 30.0, "lid": -24.0}); rate = 0.17; up_ = 0.07

func steps(dt: float) -> void:
    for i in 2:
        var f: Dictionary = foot[i]; var w := want(i)
        if fly: f.at = w + Vector3(0, 0, 0); f.yaw = s.yaw + side(i) * 0.35; f.u = -1.0; continue
        if f.u < 0.0:
            var o: Dictionary = foot[1 - i]; var e := Vector3(f.at).distance_to(w); var a := absf(wrapf(s.yaw - f.yaw, -PI, PI)); var eo := Vector3(o.at).distance_to(want(1 - i)) + absf(wrapf(s.yaw - o.yaw, -PI, PI)) * 0.2
            if o.u < 0.0 and (e > 0.085 or a > 0.42) and e + a * 0.2 >= eo: f.u = 0.0; f.a = f.at; f.ya = f.yaw
        else:
            f.u += dt / rate; f.z = w + Vector3(v.pos) * rate * 0.35; f.yz = s.yaw + side(i) * lerpf(0.10, -0.16, s["in"]); var q := clampf(f.u, 0.0, 1.0); var e := q * q * (3.0 - 2.0 * q)
            f.at = Vector3(f.a).lerp(f.z, e); f.at.y = sin(q * PI) * up_; f.yaw = lerp_angle(f.ya, f.yz, e)
            if f.u >= 1.0: f.u = -1.0; f.at.y = 0.0; cv = maxf(cv, 0.18); if d_near(): c.snd("clank", 0.05)
func d_near() -> bool: return who().length() < 9.0
## 帽子は頭に乗っているだけ。跳ねて、少し遅れて戻る
func cap(dt: float) -> void:
    cv -= 11.0 * dt; cy += cv * dt; ck = maxf(0.0, ck - dt * 1.3)
    if cy < 0.0: cy = 0.0; cv = -cv * 0.32 if cv < -0.5 else 0.0
func drop() -> void: loose = true; held = 0.0; wr = p.wrench.transform; wv = Vector3(-0.9, 1.6, 0.5); wspin = 13.0; clanks = 0
func tool(dt: float) -> void:
    if not loose: return
    wv.y -= 9.8 * dt; wr.origin += wv * dt
    if wr.origin.y > 0.03: wr.basis = wr.basis.rotated(Vector3(0.3, 0.2, 1.0).normalized(), wspin * dt).orthonormalized()
    if wr.origin.y <= 0.03:
        wr.origin.y = 0.03; var lie := Basis(Vector3(0.8, 0, 0.6), Vector3(-0.6, 0, 0.8), Vector3(0, -1, 0)); wr.basis = Basis(wr.basis.get_rotation_quaternion().slerp(lie.get_rotation_quaternion(), 1.0 if wv.y > -1.2 else 0.6))
        if wv.y < -0.8 and clanks < 3: c.snd("clank", 0.34 / (1 + clanks)); clanks += 1
        wv = Vector3(wv.x * 0.45, -wv.y * 0.34 if wv.y < -0.8 else 0.0, wv.z * 0.45); wspin *= 0.4

## 2本の骨を、曲がる向き pole で届かせる。[上の姿勢, 下の姿勢]。骨は -y へ伸びる
func ik(a: Vector3, e: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
    var d := e - a; var L := clampf(d.length(), 0.05, (l1 + l2) * 0.998); var n := d.normalized(); var x := (l1 * l1 - l2 * l2 + L * L) / (2.0 * L); var h := sqrt(maxf(0.0, l1 * l1 - x * x)); var q := (pole - n * pole.dot(n)).normalized(); var m := a + n * x + q * h
    return [Transform3D(bone(m - a, q), a), Transform3D(bone(a + n * L - m, q), m)]
func bone(d: Vector3, f: Vector3) -> Basis: var y := -d.normalized(); var x := y.cross(f); x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT; return Basis(x, y, x.cross(y))
func pose() -> void:
    # 震え。細かい揺れに、強弱の波を重ねる。ずっと同じ強さで震わせない
    var a: float = {"cower": 1.0, "gasp": 0.55 if t > 0.75 else 0.0}.get(st, 0.12) * (0.55 + 0.45 * sin(T * 2.3) * sin(T * 0.9 + 1.0) + (0.7 if flin > 0.0 else 0.0)); var j := sin(T * TAU * 10.7) + 0.45 * sin(T * TAU * 16.9 + 0.7); var j2 := sin(T * TAU * 11.9 + 1.9) + 0.4 * sin(T * TAU * 18.3)
    var B0 := Basis(Vector3.UP, s.yaw + a * j2 * 0.010); var lean := deg_to_rad(s.lean); var hip: Vector3 = s.pos + Vector3(0, s.hip + air + a * j2 * 0.0035, 0) + B0 * Vector3(a * j * 0.0065, 0, -sin(lean) * 0.17)
    var Bt := B0 * Basis(Vector3.UP, deg_to_rad(s.tw)) * Basis(Vector3.RIGHT, lean + a * j2 * 0.006) * Basis(Vector3.BACK, deg_to_rad(s.side) + a * j * 0.010)
    p.body.transform = Transform3D(Bt, hip); p.key.transform = p.body.transform * Transform3D(Basis(Vector3.BACK, wind + a * j * 0.10), Vector3(0, 0.43, -0.215))
    var Bh := Bt * Basis(Vector3.UP, deg_to_rad(s.hy)) * Basis(Vector3.RIGHT, deg_to_rad(s.hp) + a * j * 0.014) * Basis(Vector3.BACK, deg_to_rad(s.hr) + a * j2 * 0.022); var H := Transform3D(Bh, hip + Bt * Vector3(0, 0.655, 0.0)); p.head.transform = H
    var blink := 1.0 if (st == "fret" and fmod(T, 2.7) < 0.10) or flin > 0.0 else 0.0
    p.lid.transform = H * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(lerpf(clampf(s.lid, -50.0, 88.0), 84.0, blink))), Vector3(0, 0.248, 0.172))
    for i in 2: p["pupil%d" % i].transform = H * Transform3D(Basis.from_scale(Vector3(s.ps, s.ps, 1.0)), Vector3(side(i) * 0.092 + s.px, 0.248 + s.py, 0.234 - (s.px * s.px + s.py * s.py) * 9.0))
    if c.fx.get("trace") != null and visible: var q: Vector3 = to_global(H * Vector3(0, 0.44 + cy, 0.20)); c.fx.trace.glow(c.fx.to_local(q), 0.20 + 0.02 * sin(T * 9.0), 0.75, Color(1.0, 0.74, 0.36))      # 帽子の小さな灯り。目につく印
    p.cap.transform = H * Transform3D(Basis.from_euler(Vector3(-ck * 0.35 * minf(1.0, cy * 8.0) + 0.05, 0.0, ck * 0.30 * minf(1.0, cy * 8.0) + a * j * 0.02)), Vector3(0, 0.405 + cy + a * absf(j) * 0.003, 0.0))
    var W := Transform3D(Basis(Vector3.BACK, -0.62) * Basis(Vector3.UP, 0.0), Vector3(0.015, 0.29, 0.235))      # 胸に抱えたスパナ
    if loose: p.wrench.transform = wr
    else: p.wrench.transform = wr.interpolate_with(p.body.transform * W, held) if held < 1.0 else p.body.transform * W
    for i in 2:
        var x := side(i); var sh: Vector3 = hip + Bt * Vector3(x * 0.305, 0.505 + s.sh, 0.0); var to: Vector3 = hip + Bt * (s.L if i == 0 else s.R); var ho: Vector3 = H * Vector3(x * 0.265, 0.435 + cy * 0.5, -0.01); to = to.lerp(ho, s.hold) + Bt * Vector3(a * j * 0.004, a * j2 * 0.005, 0)
        var pole: Vector3 = Bt * Vector3(x * 0.85, -0.55, -0.30).lerp(Vector3(x * 0.62, -0.62, 0.62), s.hold); var r := ik(sh, to, L1, L2, pole); p["arm%d" % i].transform = r[0]; p["fore%d" % i].transform = r[1]
        var f: Dictionary = foot[i]; var toe: float = deg_to_rad(28.0) * s.toe * (1.0 if not fly else 1.4); var Bf := Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, toe); var an: Vector3 = f.at + Vector3(0, 0.08 + air + sin(toe) * 0.14, 0) + Basis(Vector3.UP, f.yaw) * Vector3(0, 0, (1.0 - cos(toe)) * 0.10)
        var hj: Vector3 = hip + B0 * Vector3(x * 0.105, -0.02, 0); var kp: Vector3 = Basis(Vector3.UP, lerp_angle(s.yaw, f.yaw, 0.5)) * Vector3(x * lerpf(0.06, -0.10, s["in"]), 0.0, 1.0); var q := ik(hj, an, G1, G2, kp)
        p["thigh%d" % i].transform = q[0]; p["shin%d" % i].transform = q[1]; p["foot%d" % i].transform = Transform3D(Bf, an)
