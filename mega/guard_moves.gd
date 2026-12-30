extends "res://mega/script_climb.gd"
## ガーディアン戦の技。台本(script_climb.gd)の技を、3つの段階で戦える形に組み直した物。
## 技の時計 clk を1つだけ持ち、当たり、隙、音、カメラは全部この時計で合わせる。tempo で技全体の速さを変えても、ずれない。
## 突進(花・蛇・壁への叩きつけ)は左右対称に構え、飛び出す寸前に side が決まる。side は、体が寄る側(+1 = 部屋の +x 側)。
var clk := [0.0]; var tempo := 1.0; var job := 0; var side := 1.0; var told := false      # job: 増やすと、いまの技がその場で止まる / told: 左右が決まって、体に出た
var pinned := Callable()      # 相手を壁ぎわへ追い詰めているか
const LANE := 1.45            # 花の突進が、相手の場所から左右へずれる幅
const DRIFT := 0.9            # 左右が見えてから当たるまでに、狙いを寄せる速さ(m/秒)。払ったら、もう寄せない
const SHELF := 9.26           # 横の壁(あばら骨)の内側の面

func call_guard() -> void:
    super.call_guard(); var l: Vector3 = b.to_global(b.VALVE)
    for k in g.mats: g.mats[k].set_shader_parameter("lamp", Vector4(l.x, l.y, l.z, 40.0))
func ahead_in(t: float) -> Vector3: return ahead(t / tempo)
## 左右が見えた後の狙い。走りにはわずかに寄るが、一度払われたら、その場所を通り過ぎる
var slipped := false
func trail_to(mark: Vector3, t: float) -> Vector3:
    if c.get("act") == "step": slipped = true
    return mark if slipped else mark.move_toward(ahead_in(t), DRIFT * c.DT)
## 左右の決め方。壁に近くて、よける側が無い時だけは、よけられる側を空ける
func pick_side(x: float, most: float) -> float: return signf(x) if absf(x) > most else (1.0 if randf() < 0.5 else -1.0)
func sym(n: String) -> Dictionary: return M.mixq(M.B[n], M.flip(M.B[n]), 0.5)
func sided(n: String, sg: float) -> String: return n if sg > 0.0 else "-" + n

# ---- 土台
## 連撃・殴り・盾投げ
## D.quit: 真を返したら、そこで切り上げて次へ移る(相手が死角に居座っている時)
func technique(D: Dictionary, st: Dictionary, own_: Array) -> void:
    var j := job; clk[0] = 0.0; var hz_ := INF; var dt: float = c.DT * tempo; var a0: Dictionary = g.ang.duplicate(); var cr0: float = g.s.crouch; var tu0: float = g.s.turn; D = D.duplicate()
    var K: Array = D.K; var T_: float = K[-1][0]; var t := 0.0; var hi := 0; var nh := 0; blade(false, []); sweep.clear(); sweep.loc.clear(); g.grips.clear(); g.wide = [0.0, 0.0]
    while t < T_:
        dt = c.DT * tempo; clk[0] = t; own_[0] = t; while nh < D.hits.size() - 1 and t >= D.hits[nh]: nh += 1
        D["pin"] = pinned.is_valid() and D.K.size() > 13 and pinned.call()
        var q: Dictionary = M.chase(D, t, dt, g, ahead_in(D.hits[nh] - t) if t < D.hits[nh] else me(), st); q["was"] = q.cr; q.cr = lerpf(cr0, M.up(q.cr), smoothstep(0.0, 0.25, t)); q["raw"] = true; q.tk *= D.get("tk", 1.0); q.turn = lerpf(tu0, q.turn, smoothstep(0.0, 0.25, t)); M.put_swing(g, q); M.drag(g, q); ease_in(a0, t); var hold := []
        for v in D.grab:
            var f := smoothstep(v[2], v[3], t) * (1.0 - smoothstep(v[4], v[5], t))
            if f > 0.0: grab(v[0], v[1], f, 0.35 if t > v[4] and v[0] == 5 else v[6])
            else: g.loose.erase(v[0]); g.wide[0 if v[0] == 2 else 1] = 0.0
            if f >= 1.0: hold.append([v[0], v[1]])
        for v in D.get("throw", []):
            if t >= v[2] and t < v[4]:
                var f := smoothstep(v[2], v[3], t); grab(v[0], v[1], f, 0.6)
                if f >= 1.0: hold.append([v[0], v[1]])
            elif t >= v[4] and t - dt < v[4]: fling(v[0], D.get("at")[D.throw.find(v)])
        blade(true, hold)
        if hi < D.hits.size() and t >= D.hits[hi]: stomp(D.shake[hi]); c.snd("swing", 1.0); var hz: float = M.hip_at(K, D.hits[hi]); fx.dust(b.W(g.transform * Vector3(0, 0, hz + 0.8)), 1.0, 5); hi += 1
        if not (D.has("hold") and t >= D.hold and own_.size() > 1 and not own_[1]): t += dt      # 隙: 斬られるまで、この形のまま息をつく
        await c.ticked
        if j != job: return
        if D.has("quit") and t < T_ and D.quit.call(t):
            if D.get("raw", false): own_[0] = INF; return      # 形も、握った盾も、足の場所もそのままで次の技へ渡す
            hz_ = g.s.push; break
    sweep.clear(); M.done(g, K[-1][2] if hz_ == INF else hz_); for v in D.grab: g.loose.erase(v[0])
    g.plant()
## 宙と床をまたぐ動き。gate の間は時計が止まる。hang: 止まっている間の、吊られた体の揺れ
func fly(build: Callable, lock_: float, ev: Array, gate: Array, keep := false, hit := 0.0) -> void:
    var j := job; clk[0] = 0.0; slipped = false; var mark := ahead(0.4); var K: Array = build.call(mark); var t := 0.0; var yaw := g.rotation.y; var was: Vector3 = K[0].H; var a0: Dictionary = g.ang.duplicate(); var gi := 0; g.trail = [Vector3.ZERO, Vector3.ZERO]; g.trail_v = [Vector3.ZERO, Vector3.ZERO]; g.grips.clear(); var o := {}
    while t < K[-1].t:
        var dt: float = c.DT * tempo; clk[0] = t
        if t < lock_: mark = trail_to(mark, hit - t) if told else mark.lerp(ahead_in(hit - t), 1.0 - exp(-12.0 * c.DT)); K = build.call(mark)      # 左右が見えたら、狙いはほぼ動かない。早く払っても、遅く払っても外れる
        elif t < hit - 0.06: mark = trail_to(mark, hit - t); K = steer(K, build.call(mark), t)
        var hold: bool = gi < gate.size() and t >= gate[gi][0] and not gate[gi][1].call(); if gi < gate.size() and t >= gate[gi][0] and not hold: gi += 1
        var to := mark if told and hit > 0.0 else me(); var H_: Vector3 = o.get("H", was); if t < lock_: yaw = lerp_angle(yaw, PI + clampf(angle_difference(PI, atan2(to.x - H_.x, to.z - H_.z)), -0.7, 0.7), 1.0 - exp(-6.0 * c.DT))
        elif t > K[-1].t - 0.9 and not keep: yaw = lerp_angle(yaw, PI, 1.0 - exp(-7.0 * c.DT))
        for k in K: if k.get("gr", 0.0) >= 0.99 and k.t <= t and not k.has("ay"): k["ay"] = yaw      # 着いた足は、その向きのまま
        o = M.fly_put(g, K, t, yaw); ease_in(a0, t); g.sway((o.H - was) / maxf(c.DT, 0.001), c.DT, 0.06 * (1.0 - clampf(o.gr, 0, 1)), 0.35); was = o.H
        for e in ev: if t >= e[0] and t - dt < e[0] and not hold: e[1].call()
        if not hold: t += dt
        await c.ticked
        if j != job: return
    if keep: settle_down(o.H)
    else: g.rotation = Vector3(0, PI, 0); g.yaw = PI; g.limp = [Vector3.ZERO, Vector3.ZERO]; g.position = Vector3(o.H.x, 5, o.H.z); M.done(g, 0.0); g.s.wall = 0.0; g.s.bloom = 0.0; g.s.spin = 0.0; g.front_on = false; g.plant()
## 技の形のまま、ふだんの立ち方の計算へ渡す(見た目は動かない)
func settle_down(H: Vector3) -> void:
    var h0 := hipw(); g.manual = false; g.limp = [Vector3.ZERO, Vector3.ZERO]; g.rotation = Vector3(0, g.yaw, 0); g.s.crouch = clampf((8.12 - M.rise(H.y)) / 0.62, 0.0, 2.0); g.bend(); var d: Vector3 = h0 - hipw(); d.y = 0.0; g.position += d; g.position.y = 5.0; g.tw("rig", 0.0, 0.5); g.tw("turn", 0.0, 0.5)
func floor_hit(p: Vector3, r: float, k: float) -> void: stomp(k); fx.dust(b.W(Vector3(p.x, 5, p.z)), r, 6)
## 肩のタービンが横へ噴く。反対側へ押し出される前ぶれ
func thrust(sx: float, n := 3) -> void:
    var o: Vector3 = g.transform * Vector3(-sx * 1.15, 3.7, -0.45)
    for i in n: fx.steam(b.W(o + Vector3(sx * 0.35 * i, 0.12 * i, 0.0)), b.transform.basis * Vector3(sx * (7.0 + 2.0 * i), 0.5 + 0.5 * i, -0.4), 0.55 + 0.12 * i)
## 寄る側の盾を光らせる。前へ集めた盾は、1〜3番が本体の左(部屋の -x 側)
func show_side(v: float) -> void: for i in ([0, 5, 4] if side > 0.0 else [1, 2, 3]): g.flash("sh%d" % i, v)

# ---- 花の突進
## 左右対称に盾を集めて待ち、体が片側へ傾いてから、その側へ寄って飛び込む。反対側へよければ抜けられる
func bloom(done_: Callable) -> void:
    var S: Vector3 = hipw(); told = false; side = 0.0
    var build := func(P: Vector3) -> Array:
        var x := P.x + side * LANE; var E := Vector3(clampf(x, -4.3, 4.3), 7.45, clampf(P.z - 1.0, -4.9, 5.2)); var D := (Vector3(S.x, 0, S.z) - Vector3(E.x, 0, E.z)).normalized(); var at := func(d: float, y: float) -> Vector3: return Vector3(E.x, y, E.z) + D * d
        var L := Vector2(S.x - E.x, S.z - E.z).length(); var Q := Vector3(S.x, 0, S.z) + (Vector3(S.x, 0, S.z) - Vector3(P.x, 0, P.z)).normalized() * 0.9; var b1 := sided("b1", side if side != 0.0 else 1.0); var b2 := sided("b2", side if side != 0.0 else 1.0); var b3 := sided("b3", side if side != 0.0 else 1.0)
        return [{"t": 0.0, "H": S, "q": "idle", "gr": 1.0, "a": S}, {"t": 0.52, "H": Vector3(lerpf(S.x, Q.x, 0.5), 7.55, lerpf(S.z, Q.z, 0.5)), "q": "bs", "gr": 1.0, "a": S, "p": 6.0, "wall": 0.55, "bloom": 10.0}, {"t": 0.92, "H": Vector3(Q.x, 7.32, Q.z), "q": "bs", "gr": 1.0, "a": S, "p": 3.0, "wall": 1.0, "bloom": -15.0, "stop": true},
            {"t": 1.28, "H": Vector3(Q.x + side * 0.85, 7.20, Q.z + 0.15), "q": "bs", "gr": 1.0, "a": S, "p": 2.0, "r": side * 19.0, "wall": 1.0, "bloom": -17.0, "spin": -side * 26.0, "stop": true},
            {"t": 1.48, "H": at.call(L * 0.80, 7.42) + Vector3(side * 0.5, 0, 0), "q": b1, "gr": 0.0, "l": "trail", "toe": 34.0, "p": 26.0, "r": side * 22.0, "wall": 1.0, "bloom": -8.0, "spin": side * 40.0}, {"t": 1.80, "H": at.call(0.7, 7.40), "q": b1, "l": "trail", "toe": 34.0, "p": 34.0, "r": side * 8.0, "wall": 1.0, "bloom": 20.0, "spin": side * 290.0},
            {"t": 1.90, "H": at.call(-0.15, 7.45), "q": b2, "l": "hang", "toe": 20.0, "p": 22.0, "wall": 1.0, "bloom": -16.0, "spin": side * 350.0, "fast": true}, {"t": 2.12, "H": at.call(0.10, 7.62), "q": b2, "l": "fwd", "p": -8.0, "wall": 1.0, "bloom": -16.0, "spin": side * 360.0, "gr": 0.2}, {"t": 2.40, "H": at.call(0.0, 7.18), "q": b3, "gr": 1.0, "p": 10.0, "wall": 1.0, "bloom": 12.0, "spin": side * 360.0}, {"t": 2.70, "H": at.call(0.0, 7.45), "q": b3, "gr": 1.0, "p": 8.0, "wall": 1.0, "bloom": 5.0, "spin": side * 360.0}, {"t": 2.90, "H": at.call(0.0, 7.42), "q": b3, "gr": 1.0, "p": 8.0, "wall": 1.0, "bloom": 5.0, "spin": side * 360.0}]
    var ev := [[0.02, func(): g.tw("slack", 0.9, 0.5); c.snd("charge", 0.8)], [0.60, func(): c.snd("clank", 0.6)], [0.94, func(): side = pick_side(me().x, 4.0); told = true; c.snd("lock", 0.9); c.snd("steam", 0.7); show_side(1.0); thrust(-side, 4)], [1.04, func(): show_side(1.0); thrust(-side)], [1.14, func(): show_side(1.0); thrust(-side)], [1.30, func(): c.snd("boost", 1.0); g.tw("slack", 0.0, 0.25); fx.dust(b.W(Vector3(S.x, 5, S.z)), 1.8, 9)], [1.54, func(): puff_run(g.position.z)], [1.68, func(): puff_run(g.position.z)],
        [1.86, func(): g.s.taut = 1.0; g.tw("taut", 0.0, 1.0, "out"); c.snd("clank", 1.0); c.snd("slam", 0.8); floor_hit(hipw(), 2.2, 0.8)], [2.34, func(): floor_hit(hipw(), 1.0, 0.4); g.tw("hub", 1.0, 0.25)]]
    await fly(build, 1.28, ev, [[2.74, done_]], true, 1.80)

# ---- 蛇の突進
## 背骨で鎌首をもたげ、両手の盾を左右対称に構えて狙う。引く瞬間に、どちらの脇を抜けるかが体に出る。抜けた後は床をつかんで止まり、背中が空く
const RISE := 1.15; const AIM := 0.80; const PULL := 0.42; const PASS := 0.52; const OVER := 0.60; const T1 := RISE + AIM; const T0 := T1 + PULL
func snake_(done_: Callable, wall_ := 0.0) -> void:      # wall_ != 0: その側の壁へ、盾の面を叩きつける
    var j := job; clk[0] = 0.0; slipped = false; told = false; side = 0.0; var H0: Vector3 = hipw(); var yaw := g.rotation.y; var S0 := H0; var A := H0; var E := H0; var C := H0; var t := 0.0; var pyaw := yaw; var said := 0; var H := H0; var aim := {}; var was := H0; var a0: Dictionary = g.ang.duplicate(); var mark := me(); g.trail = [Vector3.ZERO, Vector3.ZERO]; g.trail_v = [Vector3.ZERO, Vector3.ZERO]
    aim["rear"] = [2.6, 1.2]; c.snd("winch", 1.0); var ng := M.B.ns as Dictionary; var n0 := sym("n0"); var feet := []; var fy := 0.0; var end_ := T0 + PASS + OVER + 0.35; var met := false; var shy := 0.0
    var hn := "R"; var hi := 5; var rest_ := 0.0
    while t < end_ or not done_.call():
        var dt: float = c.DT * tempo; clk[0] = t; var P: Vector3 = me(); var q: Dictionary; var pitch := 0.0; var roll := 0.0; var legs: Array; var toe := 30.0; var u := (t - T0) / PASS; var sg := side if side != 0.0 else 1.0
        if t < T0:      # もたげる → 盾を構えて狙う → 引いて溜める
            var r := smoothstep(0.10, 1.0, t / RISE); var lo := smoothstep(RISE * 0.45, RISE, t); var back := smoothstep(T1, T0 - 0.06, t)
            H = H0.lerp(Vector3(0, 11.5, 9.2), r) + Vector3(side * 0.9 * back, 0.45 * back, 1.1 * back); pitch = lerpf(0.0, -9.0, sin(PI * clampf(t / RISE, 0, 1))) + 22.0 * lo - 12.0 * back; roll = side * 17.0 * back
            if told: mark = trail_to(mark, T0 + PASS - t); P = mark
            var pw := PI + clampf(angle_difference(PI, atan2(P.x - H.x, P.z - H.z)), -1.1, 1.1); yaw = lerp_angle(yaw, pw, 1.0 - exp(-8.0 * c.DT))
            q = M.mixq(n0, ng, smoothstep(0.35, RISE + 0.05, t)) if t < T1 else M.mixq(ng, M.kb(sided("c0" if wall_ != 0.0 else "n1", sg)), back); legs = [Vector3(0.52, 0.55, -0.15 - 0.2 * lo), Vector3(-0.50, 0.74, -0.50 - 0.2 * lo)]; toe = 34.0 * smoothstep(0.1, 0.5, t)
            S0 = H; pyaw = yaw
            if t > RISE + 0.1 and said == 0: said = 1; g.flash("body", 0.5); c.snd("lock", 0.8)
            if t > T1 and said == 1:      # ここで左右が決まる。+1 = 右手の盾で薙ぎ、体は相手の -x 側を抜ける
                said = 2; side = pick_side(P.x, 3.2) if wall_ == 0.0 else -wall_; told = true; mark = ahead_in(T0 + PASS - t); hn = "R" if side > 0.0 else "L"; hi = 5 if side > 0.0 else 2; c.snd("creak", 0.9); c.snd("steam", 0.7); aim["rear"] = [0.0, 0.55]; aim["taut"] = [0.8, 0.2]
            if said == 2 and t < T1 + 0.3 and fmod(t, 0.09) < dt: g.flash("sh%d" % hi, 1.0); thrust(side, 2)
        elif t < T0 + PASS + OVER:
            if u < 0.86:
                mark = trail_to(mark, (1.0 - u) * PASS)
                if wall_ == 0.0: A = Vector3(clampf(mark.x - sg * 2.2, -5.0, 5.0), 6.75, maxf(mark.z, -4.6)); var dr := Vector3(A.x - S0.x, 0, A.z - S0.z).normalized(); E = A + dr * 3.4 + Vector3(0, 0.55, 0); E.z = maxf(E.z, -5.6); E.x = clampf(E.x, -4.8, 4.8)
                else: A = Vector3(wall_ * 6.95, 6.95, clampf(mark.z + 0.35, -5.2, 6.4)); E = A + Vector3(0, 0.25, 0)
                C = Vector3(lerpf(S0.x, A.x, 0.40), 6.9, lerpf(S0.z, A.z, 0.42))      # ここまでは追う。以後は曲がらない
            if u < 1.0: var f := pow(u, 1.55); H = S0.lerp(C, f).lerp(C.lerp(A, f), f)
            else: var f := (t - T0 - PASS) / OVER; H = A.lerp(E, 1.0 - pow(1.0 - f, 2.1))
            if said == 2: said = 3; c.camto({"r": 9.8, "h": 3.4, "x": 0.0, "yaw": 0.0, "w": 0.60, "up": 1.2, "ahead": 3.0, "fov": 76.0, "k": 9.0}, 0.30); c.snd("boost", 1.0); aim["taut"] = [0.0, 0.3]
            if said == 3 and u > 0.93: said = 4; c.snd("swing", 1.0); if wall_ == 0.0: fx.dust(b.W(Vector3(H.x, 5, H.z)), 1.0, 7)
            var o2 := smoothstep(1.0, 1.0 + OVER / PASS, u)
            if wall_ == 0.0:
                var go := Vector3(A.x - S0.x, 0, A.z - S0.z); yaw = lerp_angle(pyaw, atan2(go.x, go.z), smoothstep(0.0, 0.5, u)); pitch = lerpf(10.0, 62.0, smoothstep(0.0, 0.45, u)) - 48.0 * smoothstep(1.0, 1.95, u); roll = sg * 17.0 * (1.0 - smoothstep(0.0, 0.3, u)) - sg * 12.0 * sin(PI * clampf(u, 0, 1)) + sg * 8.0 * smoothstep(0.9, 1.3, u) * (1.0 - smoothstep(1.4, 2.0, u))
                q = M.mixq(M.kb(sided("n1", sg)), M.kb(sided("n2", sg)), pow(smoothstep(0.62, 1.0, u), 1.2)) if u < 1.0 else M.mixq(M.kb(sided("n2", sg)), M.kb(sided("n3", sg)), 1.0 - pow(1.0 - clampf((u - 1.0) / 0.42, 0, 1), 1.8)); if u > 1.42: q = M.mixq(q, M.kb(sided("n4", sg)), smoothstep(1.42, 2.05, u))
            else:
                yaw = lerp_angle(pyaw, atan2(wall_, -0.30), smoothstep(0.15, 0.95, u)); pitch = lerpf(10.0, 44.0, smoothstep(0.0, 0.5, u)) - 20.0 * smoothstep(0.62, 1.0, u) - 4.0 * smoothstep(1.0, 1.6, u); roll = sg * 17.0 * (1.0 - smoothstep(0.0, 0.3, u))
                q = M.mixq(M.kb(sided("c0", sg)), M.kb(sided("c1", sg)), pow(smoothstep(0.60, 1.0, u), 1.6)) if u < 1.0 else M.mixq(M.kb(sided("c1", sg)), M.kb(sided("c2", sg)), smoothstep(1.35, 2.1, u))
            var tr := smoothstep(0.0, 0.8, u) * (1.0 - o2); legs = [Vector3(0.52, 0.55, -0.35).lerp(Vector3(0.45, 0.50, -0.70), tr).lerp(M.LEGS.std[0], o2), Vector3(-0.50, 0.74, -0.70).lerp(Vector3(-0.45, 0.85, -0.95), tr).lerp(M.LEGS.std[1], o2)]; toe = 36.0 * (1.0 - o2)
            if u > 1.25:      # 足が床をつかむ
                if feet.is_empty(): fy = yaw; for i in 2: var w: Vector3 = Vector3(E.x, 5.0, E.z) + Basis(Vector3.UP, fy) * (M.LEGS.std[i] as Vector3); w.y += g.floor_y.call(w) - 5.0; feet.append(w)
                q["gr"] = smoothstep(1.25, 1.75, u); q["world"] = feet
                if said == 5: said = 6; floor_hit(H, 1.3, 0.6); c.snd("drag", 0.8)
            if said == 4 and u > 1.0: said = 5; if wall_ != 0.0: crash(wall_, hi)
        else:      # 止まって、肩で息をする
            rest_ += dt; H = E + Vector3(0, 0.10 - 0.12 * smoothstep(0.0, 0.3, rest_) + 0.05 * sin(rest_ * 4.4), 0); pitch = lerpf(14.0 if wall_ == 0.0 else 20.0, 11.0, smoothstep(0.0, 0.5, rest_)) + 1.6 * sin(rest_ * 4.4 - 0.5); roll = 0.0; legs = M.LEGS.std; toe = 0.0
            q = M.mixq(M.kb(sided("n4", sg)), M.kb(sided("n5", sg)), smoothstep(0.0, 0.55, rest_)) if wall_ == 0.0 else M.mixq(M.kb(sided("c2", sg)), M.kb(sided("n5", sg)), smoothstep(0.75, 1.4, rest_)); q["gr"] = 1.0; q["world"] = feet
            if said == 6: said = 7; g.tw("hub", 1.0, 0.2); c.camto({"r": 8.6, "h": 3.5, "x": 0.0, "yaw": 0.0, "w": 0.34, "up": 1.9, "ahead": 4.0, "fov": 66.0, "k": 4.0}, 1.0)
        var gone := 1.0 - smoothstep(0.0, 0.40, t); q = M.mixq(q, M.kb("idle"), gone).merged({"gr": q.get("gr", 0.0), "world": q.get("world", [])}); q.tk *= smoothstep(0.30, 0.60, t); q.cr *= gone
        for z in aim: g.s[z] = lerpf(g.s[z], aim[z][0], 1.0 - exp(-3.2 * dt / aim[z][1]))
        if t > 0.0: g.sway((H - was) / maxf(c.DT, 0.001), c.DT, 0.10 * (1.0 - gone) * (1.0 - float(q.gr)), 0.40)
        was = H; M.put_air(g, q, H, yaw, pitch, roll, legs, toe); ease_in(a0, t); var gr := smoothstep(0.35, 0.70, t) * (1.0 - smoothstep(0.25 if wall_ == 0.0 else 1.0, 0.75 if wall_ == 0.0 else 1.5, rest_))
        if wall_ != 0.0 and u > 0.5:      # 盾の一番外側の点が、ちょうど壁に触れる所で止める。息をつく間も、体のどこも壁へ入れない
            if rest_ < 1.0: grab(hi, hn, 1.0)
            var over := -99.0
            if u < 1.0 or not met: over = out_of(hi, wall_)
            else: H.x -= wall_ * shy; M.put_air(g, q, H, yaw, pitch, roll, legs, toe); if rest_ < 1.0: grab(hi, hn, 1.0)
            if u >= 1.0 and not met: met = true; A.x -= wall_ * over; E.x = A.x; H.x -= wall_ * over; M.put_air(g, q, H, yaw, pitch, roll, legs, toe)
            elif u < 1.0 and over > 0.0: H.x -= wall_ * over; M.put_air(g, q, H, yaw, pitch, roll, legs, toe)
            elif u >= 1.0:
                for k in 6: over = maxf(over, out_of(k, wall_))
                over = maxf(over, c.gl(g.parts["handL" if hn == "R" else "handR"]).x * wall_ - SHELF + 0.45)
                if over > 0.0: shy += over; H.x -= wall_ * over; M.put_air(g, q, H, yaw, pitch, roll, legs, toe)
        if gr > 0.0: grab(5, "R", gr, 0.5); grab(2, "L", gr, 0.5)
        else: g.loose.erase(5); g.loose.erase(2); g.wide = [0.0, 0.0]
        blade(gr >= 1.0 and t < T0 + PASS + OVER and wall_ == 0.0, [[5, "R"], [2, "L"]]); t += dt
        await c.ticked
        if j != job: return
        if t > end_ + 6.0: break
    sweep.clear(); g.loose.erase(5); g.loose.erase(2); g.wide = [0.0, 0.0]; g.s.tuck = 0.0; g.tw("hub", 0.0, 0.3); settle_down(H); g.s.rear = 0.0
## 盾 i の一番外側の点が、横の壁から何m出ているか
func out_of(i: int, w: float) -> float:
    var z: Transform3D = (g.loose[i] if g.loose.has(i) else g.slot(i)) * Transform3D(Basis.IDENTITY, -g.MID); var o := -99.0
    for v in g.rim(i): o = maxf(o, (z * (v as Vector3)).x * w - SHELF)
    return o
## 盾の面が壁に当たった瞬間
func crash(w: float, i: int) -> void:
    var p: Vector3 = (g.loose[i] as Transform3D).origin; p.x = w * SHELF; g.s.taut = 1.0; g.tw("taut", 0.0, 0.9, "out"); b.s.shake = maxf(b.s.shake, 1.1); c.snd("slam", 1.0); c.snd("break", 0.9); c.snd("clank", 1.0); g.flash("sh%d" % i, 1.0)
    fx.shards(b.W(p), 14, 0.24, 8.5); fx.spark(b.W(p), b.transform.basis * Vector3(-w * 5.0, 1.0, 0), 34, 11.0); for z in [-1.8, 0.0, 1.8]: fx.steam(b.W(p + Vector3(0, 0.6, z)), b.transform.basis * Vector3(-w * 3.0, 0.8, z * 1.6), 0.30)
    later(0.10, func(): fx.shards(b.W(p + Vector3(0, 1.6, 0)), 7, 0.18, 5.0)); later(0.30, func(): c.snd("creak", 0.8))

# ---- 背骨に引かれて下がる。sweep_: 腕で払いながら
func pull_back() -> void: await leave(false)
func leave(sweep_: bool) -> void:
    told = false; side = 1.0 if (g.transform.affine_inverse() * me()).x < 0.0 else -1.0; var S: Vector3 = hipw(); var far := clampf(absf(S.z - 8.6) * 0.05, 0.0, 0.5); g.tw("hub", 0.0, 0.3); var F := Vector3(sin(g.yaw), 0, cos(g.yaw)); var off := 1.0 if absf(S.x + F.x * 2.6) > 6.0 or S.z + F.z * 2.6 < -7.0 else 0.0      # 目の前が壁なら、先に体を離してから振る
          # 相手のいる側から、外へ払う
    if not sweep_:
        var build := func(_P: Vector3) -> Array: return [{"t": 0.0, "H": S, "q": "idle", "gr": 1.0, "a": S}, {"t": 0.26, "H": S + Vector3(0, -0.40, -0.10) - F * 0.8 * off, "q": "b3", "gr": 1.0, "a": S, "p": 8.0}, {"t": 0.62 + far * 0.6, "H": Vector3(S.x * 0.45, 8.75, lerpf(S.z, 8.6, 0.6)), "q": "u1", "l": "fwd", "p": 14.0, "toe": 8.0}, {"t": 0.95 + far, "H": Vector3(0, 7.55, 8.6), "q": "b3", "gr": 1.0, "p": 6.0}, {"t": 1.40 + far, "H": Vector3(0, 7.655, 8.6), "q": "idle", "gr": 1.0}, {"t": 1.55 + far, "H": Vector3(0, 7.655, 8.6), "q": "idle", "gr": 1.0}]
        await fly(build, 0.0, [[0.02, func(): c.snd("winch", 1.0); g.tw("taut", 0.9, 0.2)], [0.90 + far, func(): stomp(0.5); g.tw("taut", 0.0, 0.3); c.snd("slam", 0.6); fx.dust(b.W(Vector3(0, 5, 8.6)), 1.4, 7)]], []); return
    var k0 := sided("k0", side); var k1 := sided("k1", side); var build2 := func(_P: Vector3) -> Array: return [{"t": 0.0, "H": S, "q": "idle", "gr": 1.0, "a": S}, {"t": 0.40, "H": S + Vector3(0, -0.58, 0) + F * lerpf(0.20, -1.10, off), "q": k0, "gr": 1.0, "a": S, "p": 12.0, "r": -side * 5.0}, {"t": 0.60, "H": S + Vector3(0, -0.66, 0) + F * lerpf(0.25, -1.15, off), "q": k0, "gr": 1.0, "a": S, "p": 14.0, "r": -side * 7.0, "stop": true}, {"t": 0.82, "H": S + Vector3(0, 0.25, 0) - F * lerpf(0.7, 2.2, off), "q": k1, "gr": 0.0, "l": "fwd", "p": -4.0, "r": side * 7.0, "toe": 14.0, "fast": true}, {"t": 1.18 + far * 0.6, "H": Vector3(S.x * 0.45, 9.0, lerpf(S.z, 8.6, 0.62)), "q": k1, "l": "fwd", "p": 9.0, "toe": 10.0}, {"t": 1.52 + far, "H": Vector3(0, 7.45, 8.6), "q": "b3", "gr": 1.0, "p": 9.0}, {"t": 2.00 + far, "H": Vector3(0, 7.655, 8.6), "q": "idle", "gr": 1.0}, {"t": 2.15 + far, "H": Vector3(0, 7.655, 8.6), "q": "idle", "gr": 1.0}]
    await fly(build2, 0.0, [[0.02, func(): c.snd("creak", 0.9); told = true], [0.26, func(): g.flash("body", 0.8); c.snd("lock", 0.8)], [0.54, arm_arc], [0.62, func(): c.snd("swing", 1.0); c.snd("winch", 1.0); g.tw("taut", 0.9, 0.12); floor_hit(S, 1.6, 0.3)], [1.47 + far, func(): stomp(0.6); g.tw("taut", 0.0, 0.3); c.snd("slam", 0.7); fx.dust(b.W(Vector3(0, 5, 8.6)), 1.6, 8)]], [])

# ---- 鍵の形を、速さの途切れない曲線でつなぐ土台。背後への薙ぎ払いと踏みつけで使う
## 鍵 = {t:秒, H:腰の場所, y:向き(度。回る向きへ足し続ける), q:姿勢の表の名前, f:[左足, 右足] それぞれ [足首の場所, 向き(度), かかと(度), 宙での足先(度)], look:顔の振り, kn:ひざの開き, stop:そこで止まる}
## 腰と足 → 胸 → 腕 → 反対の腕 → 顔 の順に、少しずつ遅れて動く
const LAG := [0.045, 0.020, 0.0, -0.045, -0.060]
func lay(k: Dictionary) -> Array:
    var q: Dictionary = k.q if k.q is Dictionary else M.kb(k.q); var a := [k.H.x, k.H.y, k.H.z, k.y, q.turn, k.get("kn", M.KNEE)]; for i in 2: var f: Array = k.f[i]; a.append_array([f[0].x, f[0].y, f[0].z, f[1], f[2], f[3] if f.size() > 3 else 0.0])
    return [a, [q.ch.x, q.ch.y, q.ch.z, q.tk], q.R, q.L, [k.get("look", 0.0)]]
## 場面の曲線の値。V=鍵ごとの数の並び, n=並びの番号
static func ride(K: Array, V: Array, n: int, t: float) -> Array:
    var i := 0
    while i < K.size() - 2 and t >= K[i + 1].t: i += 1
    var h: float = K[i + 1].t - K[i].t; var u := clampf((t - K[i].t) / h, 0.0, 1.0); var u2 := u * u; var u3 := u2 * u; var a: Array = V[i][n]; var z: Array = V[i + 1][n]; var o := []; o.resize(a.size())
    var s0: bool = i > 0 and not K[i].get("stop", false); var s1: bool = i + 2 < K.size() and not K[i + 1].get("stop", false); var h0: float = K[i].t - K[i - 1].t if s0 else 1.0; var h1: float = K[i + 2].t - K[i + 1].t if s1 else 1.0
    for c_ in a.size():
        var d: float = (z[c_] - a[c_]) / h; var m0 := 0.0; var m1 := 0.0
        if s0: var e: float = (a[c_] - V[i - 1][n][c_]) / h0; if e * d > 0.0: m0 = 2.0 * e * d / (e + d)
        if s1: var e: float = (V[i + 2][n][c_] - z[c_]) / h1; if e * d > 0.0: m1 = 2.0 * e * d / (e + d)
        o[c_] = a[c_] * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * h * (u3 - 2.0 * u2 + u) + z[c_] * (3.0 * u2 - 2.0 * u3) + m1 * h * (u3 - u2)
    return o
func put_key(K: Array, t: float, lead := 1.0, breath := 0.0) -> void:
    var V := K.map(lay); var a := ride(K, V, 0, t + LAG[0]); var b_ := ride(K, V, 1, t + LAG[1]); var r_ := ride(K, V, 2, t + LAG[2 if lead > 0.0 else 3]); var l_ := ride(K, V, 3, t + LAG[3 if lead > 0.0 else 2]); var e := ride(K, V, 4, t + LAG[4])
    var H := Vector3(a[0], a[1] - 0.035 * breath, a[2]); var cr := clampf((8.12 - H.y) / 0.62, 0.0, 3.0); g.yaw = deg_to_rad(a[3]); g.rotation = Vector3(0, g.yaw, 0); g.position = Vector3(H.x, H.y - 3.12 + 0.62 * cr, H.z); g.front_on = false; g.s.wall = 0.0; g.s.bloom = 0.0; g.s.spin = 0.0; g.s.glide = 0.0
    var f := []; g.limp = [Vector3.ZERO, Vector3.ZERO]; for i in 2: var n := 6 + 6 * i; f.append({"p": Vector3(a[n], a[n + 1], a[n + 2]), "yaw": deg_to_rad(a[n + 3])}); g.limp[i] = Vector3(deg_to_rad(a[n + 5]), 0, 0)
    M.put_swing(g, {"raw": true, "turn": a[4], "cr": cr, "hip": 0.0, "ch": Vector3(b_[0] + 2.4 * breath, b_[1], b_[2]), "tk": b_[3], "R": r_, "L": l_, "ul": 0.0, "ur": 0.0, "kl": a[10], "kr": a[16], "feet": f, "look": e[0], "knee": a[5]})
## 足の表(右足で踏む・右手で振る形)を、場面の場所へ直す。sg=-1 で左右を入れ替える。rows=[左足, 右足] それぞれ [左右, 前後, 向き, かかと, 高さ, 足先]
func soles_(H: Vector3, y: float, rows: Array, sg: float) -> Array:
    var o := []; var B_ := Basis(Vector3.UP, deg_to_rad(y))
    for i in 2: var w: Array = rows[i if sg > 0.0 else 1 - i]; var v := B_ * Vector3(w[0] * sg, 0, w[1]); o.append([Vector3(H.x + v.x, 5.42 + (w[4] if w.size() > 4 else 0.0), H.z + v.z), y + w[2] * sg, w[3], w[5] if w.size() > 5 else 0.0])
    return o
func feet_now(y: float) -> Array: return range(2).map(func(i): var p: Vector3 = g.feet[i].p; return [Vector3(p.x, 5.42, p.z), y + rad_to_deg(angle_difference(deg_to_rad(y), g.feet[i].yaw)), g.heel[i], 0.0])
const FEET0 := [[0.60, 0.40, 0, 0], [-0.60, -0.35, 0, 0]]
## 鍵の並びを再生する。aim(t): 鍵を作り直して返す。hold: この時刻で時計を止め、gate が真を返すまで肩で息をする
func reel(aim: Callable, ev: Array, hold_: float, gate: Callable, lead: float, each := Callable()) -> void:
    var j := job; clk[0] = 0.0; var t := 0.0; var a0: Dictionary = g.ang.duplicate(); var br := 0.0; var bt := 0.0; var K: Array = aim.call(0.0); g.grips.clear(); blade(false, []); sweep.clear(); sweep.loc.clear()
    while t < K[-1].t:
        var dt: float = c.DT * tempo; clk[0] = t; K = aim.call(t); var held: bool = t >= hold_ and not gate.call()
        bt += c.DT * 5.2; br = move_toward(br, 1.0 if held else 0.0, c.DT * 5.0); put_key(K, t, lead, br * sin(bt)); ease_in(a0, t); if each.is_valid(): each.call(t)
        for e in ev: if t >= e[0] and t - dt < e[0] and not held: e[1].call()
        if not held:
            if t >= hold_: hold_ = INF      # 一度動き出したら、もう止まらない
            t += dt
        await c.ticked
        if j != job: return
    g.limp = [Vector3.ZERO, Vector3.ZERO]; g.yaw = wrapf(g.yaw, -PI, PI); g.rotation = Vector3(0, g.yaw, 0); M.done(g, 0.0); g.position.y = 5.0; g.plant()

# ---- 連撃の途中で背後へ回られた時: 足も体の向きも変えずに、相手のいる側の腕で、前から背後までを大きく薙ぐ
## 肩ごしに相手を見る → 腕を反対側へ巻き込む → 前、横、背後の順に薙ぎ払う。どこまで薙ぐかは、振り出す寸前に相手の向きで決まる。
## 回すのは腰から上のひねりと腕だけ。振り抜いた後は、腕が背後へ流れたまま戻らず、胸も背中も空く
const REAP_GO := 1.16; const REAP_HIT := 1.54; const REAP_HOLD := 2.12
var reap_arm := ""      # 振っている手
func reap(done_: Callable) -> void:
    told = false; var S: Vector3 = hipw(); var y0 := rad_to_deg(g.yaw); var F := Vector3(sin(g.yaw), 0, cos(g.yaw)); var w0 := feet_now(y0); var lp: Vector3 = g.transform.affine_inverse() * me(); side = 1.0 if lp.x < 0.0 else -1.0; var sg := side; reap_arm = "R" if sg > 0.0 else "L"
    var had := [g.loose.has(5) and g.wide[1] > 0.99, g.loose.has(2) and g.wide[0] > 0.99]; var to := [180.0, 0.2]; S.x = clampf(S.x, -4.4, 4.4); S.z = clampf(S.z, -4.8, 9.4)
    # 右腕で振る形で書き、左腕の時は鏡に写す。a=腕を向ける角度(前が0、右が90、真後ろが180)
    var pose := func(a: float, tw: float, el: float, len_: float, lag: float, x: float, z: float, l: Array) -> Dictionary: var q := {"turn": -tw * 0.44, "ch": Vector3(x, -tw * 0.56, z), "cr": 1.6, "tk": 0.25, "R": [-a, el, len_, lag, 0], "L": l}; return q if sg > 0.0 else M.flip(q)
    var half: Dictionary = M.mixq(M.kb("idle"), pose.call(40.0, 24.0, -40.0, 0.84, 0.0, 12.0, -2.0, [56, -40, 0.80, 0, 0]), 0.6)
    var see: Dictionary = pose.call(46.0, 40.0, -44.0, 0.84, 0.0, 12.0, -4.0, [50, -42, 0.80, 0, 0]); var coil: Dictionary = pose.call(-64.0, -40.0, -26.0, 0.80, 12.0, 18.0, 5.0, [114, -12, 0.90, 0, 0]); var coil2: Dictionary = pose.call(-70.0, -46.0, -25.0, 0.80, 12.0, 19.0, 6.0, [116, -12, 0.90, 0, 0])
    const A1 := [[0.66, 0.74, 10, 0], [-0.66, -0.86, -14, 22]]; const A2 := [[0.66, 0.74, -10, 30], [-0.66, -0.86, -34, 0]]
    var aim := func(t: float) -> Array:
        if t < REAP_GO: var u: Vector3 = c.ahead((REAP_HIT - t) / tempo, 10.6) - S; to[0] = clampf(fposmod(sg * (y0 - rad_to_deg(atan2(u.x, u.z))), 360.0), 120.0, 212.0); to[1] = clampf(Vector2(u.x, u.z).length() - 2.9, 0.0, 0.42)
        var a: float = to[0]; var y1: float = deg_to_rad(y0 - sg * a); var E: Vector3 = S + Vector3(sin(y1), 0, cos(y1)) * float(to[1]); var tw := clampf(a - 82.0, 40.0, 102.0); var at := func(o: Vector3, h: float) -> Vector3: return Vector3(o.x, h, o.z)
        var f1 := soles_(S, y0, A1, sg); var f2 := soles_(S, y0, A2, sg); var li := 0 if sg > 0.0 else 1; var ri := 1 - li; var mid := func(p: Array, z: Array, k: float, up: float) -> Array: return [(p[0] as Vector3).lerp(z[0], k) + Vector3(0, up, 0), lerpf(p[1], z[1], k), 26.0, 0.0]
        var pair := func(l: Array, r: Array) -> Array: return [l, r] if sg > 0.0 else [r, l]
        var by := -sg * minf(a, 158.0); var look := func(deg: float, tot: float) -> float: return deg - (tot + clampf(-tot, -74.0, 74.0))      # 顔を向けたい角度から、put_swing が足す分を引く
        var hit: Dictionary = pose.call(a, tw, -33.0, 0.995, 6.0, 27.0, -8.0, [72, 12, 0.92, 0, 0]); var past: Dictionary = pose.call(a + 22.0, tw + 4.0, -22.0, 0.985, -10.0, 25.0, -11.0, [68, 10, 0.92, 0, 0]); var end_: Dictionary = pose.call(a + 28.0, tw + 6.0, -10.0, 0.95, -8.0, 20.0, -12.0, [66, 6, 0.90, 0, 0]); var end2: Dictionary = pose.call(a + 25.0, tw + 3.0, -14.0, 0.94, -8.0, 21.0, -11.0, [66, 4, 0.90, 0, 0])
        var rm: Dictionary = pose.call(a * 0.40, tw * 0.34, -38.0, 0.93, 30.0, 23.0, -2.0, [100, -16, 0.90, 0, 0]); var t0_: float = -sg * 24.0; var t1_: float = -sg * 40.0; var t2_: float = sg * 46.0; var tz: float = -sg * tw
        return [{"t": 0.0, "H": S, "y": y0, "q": half, "f": w0}, {"t": 0.24, "H": at.call(S + F * 0.10, 7.92), "y": y0, "q": half, "f": w0, "look": look.call(-sg * 92.0, t0_)},
            {"t": 0.42, "H": at.call(S + F * 0.06, 7.88), "y": y0, "q": see, "f": pair.call(mid.call(w0[li], f1[li], 0.5, 0.14), w0[ri]), "look": look.call(-sg * 112.0, t1_)}, {"t": 0.60, "H": at.call(S + F * 0.04, 7.66), "y": y0, "q": see, "f": pair.call(f1[li], mid.call(w0[ri], f1[ri], 0.5, 0.12)), "look": look.call(-sg * 112.0, t1_)},
            {"t": 0.92, "H": at.call(S + F * 0.02, 7.42), "y": y0, "q": coil, "f": f1, "look": look.call(-sg * 36.0, t2_)}, {"t": REAP_GO, "H": at.call(S + F * 0.02, 7.34), "y": y0, "q": coil2, "f": f1, "look": look.call(-sg * 32.0, t2_), "stop": true},
            {"t": 1.37, "H": at.call(S.lerp(E, 0.45), 7.30), "y": y0, "q": rm, "f": pair.call([f1[li][0], lerpf(f1[li][1], f2[li][1], 0.5), 14.0, 0.0], [f1[ri][0], lerpf(f1[ri][1], f2[ri][1], 0.6), 12.0, 0.0]), "look": look.call(-sg * 96.0, tz * 0.34)}, {"t": REAP_HIT, "H": at.call(E, 7.20), "y": y0, "q": hit, "f": f2, "look": look.call(by, tz)},
            {"t": 1.70, "H": at.call(E, 7.22), "y": y0, "q": past, "f": f2, "look": look.call(by, tz)}, {"t": 1.90, "H": at.call(E, 7.30), "y": y0, "q": end_, "f": f2, "look": look.call(by, tz)}, {"t": REAP_HOLD, "H": at.call(E, 7.30), "y": y0, "q": end2, "f": f2, "look": look.call(by, tz), "stop": true},
            {"t": REAP_HOLD + 0.05, "H": at.call(E, 7.30), "y": y0, "q": end2, "f": f2, "look": look.call(by, tz), "stop": true}, {"t": REAP_HOLD + 0.40, "H": at.call(S.lerp(E, 0.5), 7.88), "y": y0, "q": pose.call(96.0, 40.0, -36.0, 0.86, 0.0, 10.0, -4.0, [40, -46, 0.80, 0, 0]), "f": f2, "look": look.call(-sg * 60.0, t1_)}, {"t": REAP_HOLD + 0.80, "H": at.call(S, 8.064), "y": y0, "q": "idle", "f": soles_(S, y0, FEET0, 1.0)}, {"t": REAP_HOLD + 0.95, "H": at.call(S, 8.064), "y": y0, "q": "idle", "f": soles_(S, y0, FEET0, 1.0)}]
    var ev := [[0.02, func(): c.snd("clank", 0.9); c.snd("creak", 0.8); floor_hit(S + F * 1.0, 0.9, 0.25)], [0.44, func(): c.snd("winch", 0.8)], [0.86, func(): told = true; c.snd("lock", 0.9); g.flash("sh%d" % (5 if sg > 0.0 else 2), 1.0)], [REAP_GO, func(): c.snd("boost", 1.0); thrust(-sg, 3); fx.dust(b.W(Vector3(S.x, 5, S.z)), 1.6, 8)], [1.36, func(): c.snd("swing", 1.0)], [REAP_HIT - 0.03, func(): stomp(0.9); c.snd("swing", 0.9)], [1.92, func(): c.snd("creak", 1.0); c.snd("steam", 0.7)]]
    var each := func(t: float) -> void:
        var out_ := 1.0 - smoothstep(REAP_HOLD + 0.10, REAP_HOLD + 0.56, t); var hold := []
        for v in [[5, "R", 0], [2, "L", 1]]:
            var f: float = (1.0 if had[v[2]] else smoothstep(0.16, 0.56, t)) * out_
            if f > 0.0: grab(v[0], v[1], f, 0.35)
            else: g.loose.erase(v[0]); g.wide[0 if v[0] == 2 else 1] = 0.0
            if f >= 1.0 and v[1] == reap_arm: hold.append([v[0], v[1]])
        blade(not hold.is_empty() and t > REAP_GO and t < 2.0, hold)
    await reel(aim, ev, REAP_HOLD, done_, sg, each); sweep.clear(); reap_arm = ""; g.loose.erase(5); g.loose.erase(2); g.wide = [0.0, 0.0]
## 振っている盾の、腰から見た向き(ラジアン)と、届く長さ
func reap_blade() -> Vector2:
    var z: Transform3D = g.loose[5 if reap_arm == "R" else 2]; var h: Vector3 = hipw(); var far := 0.0; for s_ in [-1.55, 1.55]: far = maxf(far, Vector2(z.origin.x + z.basis.y.x * s_ - h.x, z.origin.z + z.basis.y.z * s_ - h.z).length())
    return Vector2(atan2(z.origin.x - h.x, z.origin.z - h.z), far)

# ---- 背後にいる相手を、振り返らずに踏みつける
## 背を向けたまま浮き上がって相手の真上へ下がり、片足で踏み抜く。踏む場所は、落ちる少し前に決まる。踏んだ後は、反対のひざが床に落ちて、しばらく立てない
const STAMP_AIM := 1.12; const STAMP_HIT := 1.50; const STAMP_HOLD := 1.92; const STAMP_R := 1.95
var stamp_at := Vector3.ZERO      # 踏む場所
func stamp(done_: Callable) -> void:
    told = false; var S: Vector3 = hipw(); var y0 := rad_to_deg(g.yaw); var w0 := feet_now(y0); var lp: Vector3 = g.transform.affine_inverse() * me(); side = 1.0 if lp.x < 0.0 else -1.0; var sg := side; var Y := Basis(Vector3.UP, g.yaw); slipped = false; stamp_at = c.ahead(0.6, 10.6)
    var fit := func(p: Vector3) -> Vector3: return Vector3(clampf(p.x, -4.9, 4.9), 5.0, clampf(p.z, -5.4, 10.1))
    stamp_at = fit.call(stamp_at); var t0 := sided("t0", sg); var t1 := sided("t1", sg); var t2 := sided("t2", sg); var t3 := sided("t3", sg)
    const UP := [[0.46, -0.35, 0, 0, -2.99, 34.0], [-0.50, 1.15, 0, 0, -1.19, -14.0]]; const B2 := [[0.70, -1.10, 10, 48], [-0.45, 0.85, -4, 0]]; const B3 := [[0.60, -2.10, 6, 66], [-0.62, 1.05, -12, 0]]
    var aim := func(t: float) -> Array:
        if t < STAMP_AIM: stamp_at = stamp_at.lerp(fit.call(c.ahead((STAMP_HIT - t) / tempo, 10.6)), 1.0 - exp(-10.0 * c.DT))
        var E: Vector3 = stamp_at - Y * Vector3(-0.45 * sg, 0, 0.85); E.x = clampf(E.x, -5.2, 5.2); E.z = clampf(E.z, -5.4, 10.5); var at := func(o: Vector3, h: float) -> Vector3: return Vector3(o.x, h, o.z)
        var air := func(o: Vector3, h: float, k: float) -> Array:
            var rows := UP.duplicate(true); rows[1][1] = lerpf(-0.10, 1.15, k); rows[1][4] = lerpf(-2.70, -1.19, k); for i in 2: rows[i][4] += h - 5.42
            return soles_(o, y0, rows, sg)
        var top: Vector3 = E - Y * Vector3(0, 0, 0.10); var f2 := soles_(E, y0, B2, sg); var f3 := soles_(E, y0, B3, sg)
        return [{"t": 0.0, "H": S, "y": y0, "q": "idle", "f": w0}, {"t": 0.40, "H": at.call(S, 7.55), "y": y0, "q": t0, "f": w0, "look": -sg * 112.0, "stop": true}, {"t": 0.52, "H": at.call(S.lerp(E, 0.08), 7.95), "y": y0, "q": t0, "f": range(2).map(func(i): return [w0[i][0], w0[i][1], 46.0, 0.0]), "look": -sg * 104.0},
            {"t": 0.74, "H": at.call(S.lerp(E, 0.58), 9.75), "y": y0, "q": "ro", "f": air.call(S.lerp(E, 0.52), 9.75, 0.0), "look": -sg * 70.0}, {"t": 1.02, "H": at.call(top, 10.72), "y": y0, "q": t1, "f": air.call(top, 10.72, 0.9)}, {"t": 1.33, "H": at.call(top, 10.95), "y": y0, "q": t1 + "+", "f": air.call(top, 10.95, 1.06), "stop": true},
            {"t": STAMP_HIT, "H": at.call(E, 7.30), "y": y0, "q": t2, "f": f2}, {"t": 1.64, "H": at.call(E + Y * Vector3(0, 0, 0.10), 6.44), "y": y0, "q": t3, "f": f3, "kn": 0.20}, {"t": 1.78, "H": at.call(E + Y * Vector3(0, 0, 0.06), 6.58), "y": y0, "q": t3, "f": f3, "kn": 0.20}, {"t": STAMP_HOLD, "H": at.call(E, 6.51), "y": y0, "q": t3, "f": f3, "kn": 0.20, "stop": true}, {"t": STAMP_HOLD + 0.05, "H": at.call(E, 6.51), "y": y0, "q": t3, "f": f3, "kn": 0.20, "stop": true},
            {"t": STAMP_HOLD + 0.40, "H": at.call(E, 7.40), "y": y0, "q": t0, "f": [f3[0] if sg < 0.0 else soles_(E, y0, [[0.72, -0.9, 0, 20, 0.12], B3[1]], sg)[0], f3[1] if sg > 0.0 else soles_(E, y0, [[0.72, -0.9, 0, 20, 0.12], B3[1]], sg)[1]]}, {"t": STAMP_HOLD + 0.80, "H": at.call(E, 8.064), "y": y0, "q": "idle", "f": soles_(E, y0, FEET0, 1.0)}, {"t": STAMP_HOLD + 0.95, "H": at.call(E, 8.064), "y": y0, "q": "idle", "f": soles_(E, y0, FEET0, 1.0)}]
    var foot := "footR" if sg > 0.0 else "footL"
    var ev := [[0.02, func(): c.snd("creak", 0.9); c.snd("charge", 0.8)], [0.46, func(): told = true; c.snd("boost", 1.0); c.snd("winch", 0.8); g.tw("taut", 0.8, 0.2); floor_hit(S, 1.8, 0.4); for k in [-1.0, 1.0]: fx.steam(b.W(g.transform * Vector3(0.9 * k, 3.4, -0.6)), Vector3(0, -7.0, 0), 0.7)], [0.80, func(): var j := job; fx.warn(b.W(stamp_at), STAMP_R, STAMP_HIT - 0.80, true, func(): return Transform3D(Basis(), b.W(stamp_at)) if j == job else Transform3D(Basis(), b.W(Vector3(0, -40, 0))))], [1.12, func(): c.snd("lock", 0.9); g.flash("body", 0.7)], [1.34, func(): c.snd("swing", 1.0); g.tw("taut", 0.0, 0.2)],
        [STAMP_HIT, func(): var p: Vector3 = c.gl(g.parts[foot]); p.y = 5.0; stomp(1.4); c.snd("slam", 1.0); c.snd("boom", 0.8); fx.slam(b.W(p), STAMP_R); fx.shards(b.W(p + Vector3.UP * 0.3), 9, 0.30, 8.0)], [1.64, func(): c.snd("clank", 1.0); c.snd("slam", 0.5); stomp(0.6); fx.dust(b.W(c.gl(g.parts["shinL" if sg > 0.0 else "shinR"]) * Vector3(1, 0, 1) + Vector3(0, 5, 0)), 1.3, 8)], [1.80, func(): c.snd("steam", 0.9)], [STAMP_HOLD + 0.2, func(): c.snd("creak", 0.9)]]
    await reel(aim, ev, STAMP_HOLD, done_, sg)

# ---- 投げた盾
const THROW_R := 0.85         # 床に刺さった盾が、弾き飛ばす広さ
func fling(i: int, at: Vector3) -> void:
    var a: Transform3D = g.loose[i]; g.flash("sh%d" % i, 0.8); c.snd("swing", 1.0); var u := at - a.origin; u.y = 0.0; u = u.normalized(); var up := Basis(u, Vector3.UP, u.cross(Vector3.UP)); var e := Vector3(at.x, 5.62, at.z); var q0 := a.basis.get_rotation_quaternion(); var t := 0.0
    while t < 0.30:
        t += c.DT; var f := clampf(t / 0.30, 0.0, 1.0); var o := a.origin.lerp(e, f) + Vector3(0, 0.7 * sin(PI * f), 0); g.loose[i] = Transform3D((Basis(q0.slerp((up * Basis(Vector3.BACK, 0.42)).get_rotation_quaternion(), smoothstep(0.0, 0.75, f))) * Basis(Vector3.BACK, TAU * (1.0 - f) * smoothstep(0.0, 0.3, f))), o); await c.ticked
    b.s.shake = maxf(b.s.shake, 0.15); c.snd("slam", 0.8); c.snd("clank", 0.8); fx.slam(b.W(Vector3(at.x, 5.0, at.z)), THROW_R); fx.shards(b.W(at) + Vector3.UP * 0.3, 4, 0.26, 7.0); stick(i)
func stick(i: int) -> void:      # 刺さって、びりびり震える
    stuck_at[i] = g.loose[i]; var z: Transform3D = stuck_at[i]; var t := 0.0
    while t < 0.3 and g.loose.has(i) and stuck_at.has(i): t += c.DT; g.loose[i] = Transform3D(z.basis * Basis(Vector3.BACK, 0.07 * sin(t * 60.0) * (1.0 - t / 0.3)), z.origin); await c.ticked

# ---- 盾の檻 → 盾の輪
## 背中の輪がほどけて、6枚の盾が頭の上で円になり、自分のまわりの床へ一斉に突き立つ。足元にも背後にも居られない。外へ1回払えば届かない。
## 突き立てた盾は床から抜けて腰のまわりへ縮み、弾けるように回り始めて、輪のまま少しずつ広がっていく。広がるほど回りは遅くなり、盾と盾の間が開く。輪の届く先まで離れるか、開いた間から中へ入れば当たらない
const CAGE_R := 2.15; const CAGE_UP := 0.46; const CAGE_HIT := 1.24
const HOOP_UP := 1.66; const HOOP_GO := 2.34; const HOOP_END := 4.34; const HOOP_BACK := 4.50; const CAGE_END := 5.20      # 抜ける / 回り始める / 広がり切る / 輪へ戻し始める / 終わり
const HOOP_R0 := 1.72; const HOOP_R1 := 5.40      # 縮み切った半径と、広がり切った半径
var caged := false; var hooping := false; var hoop_n := 0
func cage(up_: Callable, down_: Callable) -> void:      # up_: 盾が上がり切った時, down_: 突き立った時
    told = false; hoop_n += 1; side = 1.0 if hoop_n % 2 == 1 else -1.0; var j := job; var S: Vector3 = hipw(); var o := Vector3(S.x, 0, S.z); var a0 := g.rotation.y; caged = true; ring_out(o, a0, j); var o0 := sided("o0", side); var o1 := sided("o1", side); var o2 := sided("o2", side); var F := Vector3(sin(a0), 0, cos(a0)); var at := func(z: float, h: float) -> Vector3: return Vector3(S.x + F.x * z, h, S.z + F.z * z)
    var build := func(_P: Vector3) -> Array: return [{"t": 0.0, "H": S, "q": "idle", "gr": 1.0, "a": S}, {"t": 0.34, "H": Vector3(S.x, 7.20, S.z), "q": "s2", "gr": 1.0, "a": S, "p": 9.0}, {"t": 0.72, "H": at.call(-0.08, 7.66), "q": "ro", "gr": 1.0, "a": S, "p": -7.0, "st": 0.35}, {"t": 1.06, "H": at.call(-0.12, 7.70), "q": "ro", "gr": 1.0, "a": S, "p": -10.0, "st": 0.45, "stop": true}, {"t": CAGE_HIT, "H": at.call(0.26, 6.40), "q": "b3", "gr": 1.0, "a": S, "p": 15.0, "st": 1.0, "fast": true}, {"t": 1.50, "H": at.call(0.28, 6.30), "q": "b3", "gr": 1.0, "a": S, "p": 13.0, "st": 1.0},
        {"t": HOOP_UP, "H": at.call(0.22, 6.45), "q": "b3", "gr": 1.0, "a": S, "p": 12.0, "st": 1.0}, {"t": 2.04, "H": at.call(-0.05, 6.40), "q": o0, "gr": 1.0, "a": S, "p": 7.0, "st": 1.0, "r": -side * 4.0}, {"t": HOOP_GO - 0.04, "H": at.call(-0.10, 6.30), "q": o0, "gr": 1.0, "a": S, "p": 7.0, "st": 1.0, "r": -side * 5.0, "stop": true}, {"t": HOOP_GO + 0.16, "H": at.call(0.24, 6.50), "q": o1, "gr": 1.0, "a": S, "p": 7.0, "st": 1.0, "r": side * 2.0, "fast": true}, {"t": HOOP_END - 0.25, "H": at.call(0.28, 6.75), "q": o2, "gr": 1.0, "a": S, "p": 6.0, "st": 1.0, "r": side * 2.0}, {"t": HOOP_BACK, "H": at.call(0.24, 6.85), "q": o2, "gr": 1.0, "a": S, "p": 5.0, "st": 0.9}, {"t": CAGE_END, "H": Vector3(S.x, 7.60, S.z), "q": "idle", "gr": 1.0, "a": S}, {"t": CAGE_END + 0.1, "H": Vector3(S.x, 7.60, S.z), "q": "idle", "gr": 1.0, "a": S}]
    var ev := [[0.02, func(): c.snd("charge", 0.9); g.tw("slack", 0.8, 0.3)], [CAGE_UP, func(): told = true; c.snd("lock", 0.9); up_.call()], [0.72, func(): c.snd("roar", 0.7)], [1.05, func(): c.snd("boost", 0.9); g.tw("slack", 0.0, 0.2)], [CAGE_HIT, func(): stomp(1.0); c.snd("slam", 1.0); c.snd("clank", 1.0); down_.call()],
        [HOOP_UP, func(): c.snd("winch", 1.0); c.snd("creak", 0.8); g.tw("slack", 0.7, 0.3)], [2.02, func(): c.snd("lock", 1.0); c.snd("charge", 0.7); for i in 6: g.flash("sh%d" % i, 1.0)], [HOOP_GO - 0.02, func(): c.snd("boost", 1.0); c.snd("swing", 1.0); g.tw("slack", 0.0, 0.15); g.tw("arch", 0.5, 0.3); stomp(0.6)], [HOOP_END, func(): g.tw("arch", 0.0, 0.5); c.snd("creak", 0.5)]]
    await fly(build, 0.0, ev, []); if j == job: caged = false; hooping = false
## 6枚の盾の道: 輪から離れて上へ、円になって切っ先を下へ、落ちて刺さり、床から抜けて回り、最後に背中の輪へ戻る
func ring_out(o: Vector3, a0: float, j: int) -> void:
    var from := {}; var q0 := {}
    for i in 6: g.let_go(i, g.loose[i] if g.loose.has(i) else g.grip(i)); from[i] = g.loose[i].origin; q0[i] = (g.loose[i] as Transform3D).basis.get_rotation_quaternion(); stuck_at.erase(i)
    var hit_ := false; hooping = false; await c.ticked
    while j == job and clk[0] < HOOP_UP and is_instance_valid(g):
        var t: float = clk[0]; var up := smoothstep(0.0, 0.62, t); var dn := pow(clampf((t - 1.08) / (CAGE_HIT - 1.08), 0.0, 1.0), 1.6)
        if not hit_:
            for i in 6:
                var ang: float = a0 + TAU * (i + 0.5) / 6.0 + lerpf(-1.5, 0.0, smoothstep(0.1, 1.0, t)); var n := Vector3(sin(ang), 0, cos(ang)); var y := lerpf(11.0 + 0.5 * smoothstep(0.7, 1.08, t), 5.62, dn); var p := o + n * CAGE_R + Vector3(0, y, 0); var f: Vector3 = from[i]
                var way := f.lerp(p, up); way += (way - o - Vector3(0, way.y, 0)).normalized() * 0.9 * sin(PI * up)      # 体の外側を回って上がる
                var bs := Basis(Vector3.UP.cross(n), Vector3.UP, n) * Basis(Vector3.BACK, PI * smoothstep(0.15, 0.85, t)); g.loose[i] = Transform3D(Basis((q0[i] as Quaternion).slerp(bs.get_rotation_quaternion(), smoothstep(0.05, 0.55, t))), way)
            if t > CAGE_UP and t < 1.05 and fmod(t, 0.20) < c.DT * tempo: for i in 6: g.flash("sh%d" % i, 0.6)
            if t >= CAGE_HIT:
                hit_ = true
                for i in 6: var p: Vector3 = g.loose[i].origin; fx.slam(b.W(Vector3(p.x, 5, p.z)), CAGE_REACH, i % 2 == 0); fx.shards(b.W(Vector3(p.x, 5.3, p.z)), 3, 0.24, 6.0); stick(i)
        await c.ticked
    if j != job or not is_instance_valid(g): return
    await hoop(o, a0, j); if j != job or not is_instance_valid(g): return
    for i in 6: recall(i, 0.50)
const CAGE_REACH := 1.30      # 1枚が弾き飛ばす広さ。6枚で、腰から3.45mまで隙間なく埋まる
## 回る盾の輪の、いまの半径
static func hoop_r(t: float) -> float: var u := clampf((t - HOOP_GO) / (HOOP_END - HOOP_GO), 0.0, 1.0); return lerpf(HOOP_R0, HOOP_R1, lerpf(u, smoothstep(0.0, 1.0, u), 0.5))
## 抜けて縮む → 止まる → 弾けて回る → 広がる。輪の中心は、広がるにつれて壁から離れる。盾は互いに重ならない角度に傾け、羽根車のように並べる
func hoop(o: Vector3, a0: float, j: int) -> void:
    var from := {}; for i in 6: from[i] = g.loose[i]; fx.shards(b.W(Vector3(g.loose[i].origin.x, 5.2, g.loose[i].origin.z)), 4, 0.22, 6.0)
    stuck_at.clear(); var a := 0.0; var w := 0.0; var gone := 0.0; var beat := 0.0; var far := Vector3(clampf(o.x, -2.7, 2.7), 0, clampf(o.z, -3.2, 7.2)); blade(false, []); sweep.clear(); sweep.loc.clear(); sweep.sub = 1; sweep.fast = Vector2(3.0, 15.0); c.snd("clank", 0.8); fx.dust(b.W(Vector3(o.x, 5, o.z)), 1.6, 8)
    while j == job and clk[0] < HOOP_BACK and is_instance_valid(g):
        var t: float = clk[0]; var dt: float = c.DT * tempo; var up := smoothstep(HOOP_UP, HOOP_UP + 0.36, t); var go := smoothstep(HOOP_GO - 0.03, HOOP_GO + 0.13, t); var r := hoop_r(t) if t > HOOP_GO else lerpf(CAGE_R, HOOP_R0, up); var u := clampf((t - HOOP_GO) / (HOOP_END - HOOP_GO), 0.0, 1.0); hooping = t > HOOP_GO - 0.02 and t < HOOP_END + 0.06
        w = -0.75 * sin(PI * clampf((t - HOOP_UP) / (HOOP_GO - HOOP_UP), 0.0, 1.0)) if t < HOOP_GO - 0.03 else lerpf(16.0, 9.0, u) / maxf(r, 2.1) * go * (1.0 - 0.75 * smoothstep(HOOP_END, HOOP_BACK, t)); a += w * side * dt; var m := o.lerp(far, smoothstep(0.0, 1.0, u)); var pitch := deg_to_rad(lerpf(26.0, 7.0, smoothstep(HOOP_R0, 3.2, r))) * up      # 前になる縁が、外へ出る
        var lean := deg_to_rad(3.6) * go * exp(-1.1 * maxf(0.0, t - HOOP_GO)); var tip_ := Vector3(sin(t * 5.2 + a0), 0, cos(t * 5.2 + a0))      # 放った直後は、輪ごとゆらぐ
        for i in 6:
            var ang: float = a0 + TAU * (i + 0.5) / 6.0 + a; var n := Vector3(sin(ang), 0, cos(ang)); var y := 6.02 + 0.16 * up + (0.05 + n.dot(tip_) * sin(lean)) * r * go * 0.5
            var bs := Basis(Vector3.UP.cross(n), Vector3.UP, n) * Basis(Vector3.UP, -side * pitch) * Basis(Vector3.RIGHT, deg_to_rad(7.0) * go) * Basis(Vector3.BACK, PI); var z: Transform3D = from[i]; var p := (m + n * r) + Vector3(0, y, 0); if up < 1.0: p = z.origin.lerp(p, up); p.y += 0.22 * sin(PI * up)
            g.loose[i] = Transform3D(Basis(z.basis.get_rotation_quaternion().slerp(bs.get_rotation_quaternion(), up)) if up < 1.0 else bs, p)
        if go > 0.0:
            var iv: Transform3D = sweep.global_transform.affine_inverse() * g.get_parent().global_transform
            for i in 6: var q: Transform3D = g.loose[i]; var s_: MeshInstance3D = g.shields[i]; sweep.feed("sh%d" % i, s_, iv * q * Transform3D(Basis.IDENTITY, -g.MID), iv * (q * Vector3(0, -0.4, 0)), iv * (q * Vector3(-side * 2.0, 3.0, 0)))
            gone += absf(w) * r * dt
            if gone > 0.62 and t < HOOP_END:      # 盾の下の縁が床をこする。通った所の埃だけを、低く外へ流す
                gone = 0.0; for i in 6: if (i + int(t * 60.0)) % 2 == 0: var q: Vector3 = g.loose[i].origin; var n := ((q - m) * Vector3(1, 0, 1)).normalized(); fx.add_puff(b.W(Vector3(q.x, 5.12, q.z)), b.transform.basis * (n * 2.4 + n.cross(Vector3.UP) * -side * 1.2 + Vector3(0, 0.35, 0)), 0.26, 0.42, fx.dust_col, false, 1.6)
            beat -= dt * absf(w); if beat <= 0.0 and t < HOOP_END: beat = 1.35; c.snd("swing", lerpf(0.95, 0.5, u)); b.s.shake = maxf(b.s.shake, lerpf(0.28, 0.10, u))
        sweep.step(c.DT); await c.ticked
    hooping = false; trail_off()
func trail_off() -> void:      # 残った光の筋を消し切ってから、ふだんの設定へ戻す
    var j := job; for k in 20: if j == job and is_instance_valid(g): sweep.step(c.DT); await c.ticked
    if j == job: sweep.clear(); sweep.loc.clear()
    sweep.sub = 5; sweep.fast = Vector2(11.0, 24.0)

## 腕の振りの動線。速く振っている間だけ、手先の通った道が光る
func arm_arc() -> void:
    var j := job; var t := 0.0; blade(false, []); sweep.clear(); sweep.loc.clear()
    while t < 0.95 and j == job and is_instance_valid(g):
        t += c.DT
        if t < 0.55:
            var iv: Transform3D = sweep.global_transform.affine_inverse()
            for sd in ["L", "R"]: var h: MeshInstance3D = g.parts["hand" + sd]; sweep.feed("hand" + sd, h, iv * h.global_transform, iv * (g.parts["fore" + sd] as Node3D).global_position, iv * (g.parts["arm" + sd] as Node3D).global_position)
        sweep.step(c.DT); await c.ticked
    sweep.clear(); sweep.loc.clear()

# ---- 段階の変わり目
## よろけた体を背骨が吊り上げ、両腕を開いてのけぞる。輪が1回まわり、床へ踏み下ろして、次の立ち方に入る
func rally(n: int) -> void:
    var S: Vector3 = hipw(); var U := Vector3(0, 10.6, 8.2); var Z := Vector3(0, 7.45, 6.4)
    var build := func(_P: Vector3) -> Array: return [{"t": 0.0, "H": S, "q": "idle", "gr": 1.0, "a": S}, {"t": 0.42, "H": S + Vector3(0, -0.70, 0), "q": "s2", "gr": 1.0, "a": S, "p": 14.0}, {"t": 1.00, "H": U, "q": "u0", "l": "hang", "p": 4.0, "toe": 30.0}, {"t": 1.35, "H": U + Vector3(0, 0.45, 0.1), "q": "ro", "l": "hang", "p": -13.0, "toe": 34.0, "spin": 60.0}, {"t": 2.05, "H": U + Vector3(0, 0.55, 0.1), "q": "ro", "l": "hang", "p": -15.0, "toe": 34.0, "spin": 330.0, "stop": true}, {"t": 2.36, "H": Z + Vector3(0, -0.15, 0), "q": "b3", "gr": 1.0, "p": 15.0, "spin": 360.0}, {"t": 2.60, "H": Z + Vector3(0, -0.35, 0), "q": "b3", "gr": 1.0, "p": 12.0, "spin": 360.0}, {"t": 3.05, "H": Z, "q": "idle", "gr": 1.0, "spin": 360.0}, {"t": 3.15, "H": Z, "q": "idle", "gr": 1.0, "spin": 360.0}]
    await fly(build, 0.0, [[0.05, func(): c.snd("creak", 1.0); g.tw("slack", 0.8, 0.3)], [0.50, func(): c.snd("winch", 1.0); g.tw("slack", 0.0, 0.3); g.tw("arch", 0.6, 0.5)], [1.10, func(): c.snd("roar", 1.0); g.flash("body", 0.8); g.tw("power", 1.0, 0.2)], [1.35, func(): c.snd("charge", 1.0); for i in 6: later(0.07 * i, func(): g.flash("sh%d" % i, 1.0))], [2.08, func(): c.snd("boost", 1.0); g.tw("arch", 0.0, 0.3)],
        [2.36, func(): b.s.shake = maxf(b.s.shake, 1.0); c.snd("slam", 1.0); c.snd("clank", 1.0); fx.dust(b.W(Vector3(Z.x, 5, Z.z)), 3.0, 16); fx.shards(b.W(Vector3(Z.x, 5.2, Z.z - 1.2)), 12, 0.26, 7.0)]], [])
    M.stance = n; fight_on(); g.tw("crouch", M.CR[n], 0.5)

# ---- 上からの花。up_: これが真になるまで、吊られたまま待つ(40%を切った時の見せ場)
func dive_(done_: Callable, up_ := Callable()) -> void:
    var S: Vector3 = hipw(); g.s.rear = 0.0; told = false; side = 1.0; var ex := clampf((Vector2(S.x, S.z - 9.4).length() - 2.5) * 0.07, 0.0, 0.7)
    var build := func(P_: Vector3) -> Array:
        var E := Vector3(clampf(P_.x, -4.2, 4.2), 7.55, clampf(P_.z + 2.2, -3.6, 5.0)); var U := Vector3(0.10 * sin(c.T * 1.6), 11.2 + 0.10 * sin(c.T * 2.3), 9.4)
        return [{"t": 0.0, "H": S, "q": "idle", "gr": 1.0, "a": S}, {"t": 0.32, "H": S + Vector3(0, -0.45, 0.10), "q": "b3", "gr": 1.0, "a": S, "p": 8.0}, {"t": 0.72 + ex, "H": Vector3(lerpf(S.x, U.x, 0.7), 9.0, lerpf(S.z, U.z, 0.72)), "q": "u1", "l": "fwd", "p": 9.0, "toe": 10.0, "wall": 0.0}, {"t": 1.25 + ex, "H": U, "q": "u0", "l": "hang", "p": -8.0, "toe": 32.0, "wall": 0.35, "bloom": 10.0, "spin": 0.0, "fa": 0.0}, {"t": 1.75 + ex, "H": U + Vector3(0, 0.15, 0.15), "q": "bs", "l": "hang", "p": 8.0, "toe": 34.0, "wall": 1.0, "bloom": 6.0, "spin": 60.0, "fa": 22.0}, {"t": 2.25 + ex, "H": U + Vector3(0, 0.45, 0.75), "q": "bs", "l": "hang", "p": 2.0, "toe": 34.0, "wall": 1.0, "bloom": -14.0, "spin": 300.0, "fa": 28.0, "stop": true},
            {"t": 2.50 + ex, "H": U.lerp(E, 0.42) + Vector3(0, 0.55, 0), "q": "b1", "l": "trail", "toe": 36.0, "p": 34.0, "wall": 1.0, "bloom": 8.0, "spin": 560.0, "fa": 34.0}, {"t": 2.68 + ex, "H": E, "q": "b1", "l": "trail", "toe": 34.0, "p": 34.0, "wall": 1.0, "bloom": 20.0, "spin": 716.0, "fa": 30.0}, {"t": 2.78 + ex, "H": E + Vector3(0, -0.10, -0.35), "q": "b2", "l": "hang", "toe": 24.0, "p": 26.0, "wall": 1.0, "bloom": 2.0, "spin": 720.0, "fa": 20.0, "fast": true}, {"t": 3.00 + ex, "H": E + Vector3(0, 0.25, 0.05), "q": "b2", "l": "fwd", "p": -2.0, "gr": 0.3, "wall": 1.0, "bloom": -10.0, "spin": 720.0, "fa": 6.0}, {"t": 3.28 + ex, "H": E + Vector3(0, -0.40, 0), "q": "b3", "gr": 1.0, "p": 12.0, "wall": 1.0, "bloom": 10.0, "spin": 720.0}, {"t": 3.60 + ex, "H": E + Vector3(0, -0.12, 0), "q": "b3", "gr": 1.0, "p": 9.2, "wall": 1.0, "bloom": 4.0, "spin": 720.0}, {"t": 3.75 + ex, "H": E + Vector3(0, -0.14, 0), "q": "b3", "gr": 1.0, "p": 9.2, "wall": 1.0, "bloom": 4.0, "spin": 720.0}]
    var ev := [[0.02, func(): g.tw("slack", -0.6, 0.5); c.snd("winch", 1.0)], [0.36, func(): c.snd("boost", 0.8); fx.dust(b.W(Vector3(S.x, 5, S.z)), 1.4, 7)], [1.20 + ex, func(): c.snd("roar", 0.8)], [1.70 + ex, func(): c.snd("charge", 1.0)], [2.12 + ex, func(): told = true; c.snd("lock", 0.8); for i in 6: g.flash("sh%d" % i, 0.7)], [2.30 + ex, func(): g.tw("slack", 0.0, 0.3); c.snd("boost", 1.0)],
        [2.68 + ex, func(): var h := hipw(); g.s.taut = 1.0; g.tw("taut", 0.0, 1.2, "out"); stomp(1.0); c.snd("slam", 1.0); c.snd("break", 0.6); fx.slam(b.W(Vector3(h.x, 5, h.z - 2.4)), 2.4, false); fx.shards(b.W(Vector3(h.x, 5.4, h.z - 2.6)), 9, 0.36, 10.0)], [3.22 + ex, func(): stomp(0.4); fx.dust(b.W(Vector3(hipw().x, 5, hipw().z)), 1.0, 5); g.tw("hub", 1.0, 0.2)]]
    var gates := [[3.66 + ex, done_]]; if up_.is_valid(): gates.push_front([1.28 + ex, up_])
    await fly(build, 2.25 + ex, ev, gates, true, 2.68 + ex)

# ---- 最期
## 背骨が断たれ、のけぞって一度止まる → 片膝をつく → 前へ折れて両手をつく → ゆっくり顔を上げる → うなだれる。
## 目と胸の光は、弱く脈打ったまま消えない(核がまだ生きている)
const SPOTS := [Vector2(5.9, -4.4), Vector2(-5.9, -4.2), Vector2(6.3, -0.6), Vector2(-6.3, -0.8), Vector2(6.2, 3.2), Vector2(-6.2, 3.4), Vector2(4.8, 7.4), Vector2(-4.8, 7.2), Vector2(3.2, -6.7), Vector2(-3.2, -6.7), Vector2(3.9, 1.4), Vector2(-3.9, 1.2), Vector2(3.4, 5.0), Vector2(-3.4, 5.2)]
var dimmed := false
func last_stand() -> void:
    job += 1; await c.ticked; var S: Vector3 = hipw(); if sweep != null: sweep.clear()
    var F := Vector3(sin(g.yaw), 0, cos(g.yaw)); var E := S + F * BOW_GO; E = Vector3(clampf(E.x, -5.0, 5.0), 0, clampf(E.z, -4.8, 5.0)); var S0 := Vector3(S.x, 0, S.z)      # 背中の爆発で、3歩よろけて止まる所
    var spot := func(d: Vector3, r: float) -> bool: var p := E + d * r; return absf(p.x) < 7.0 and p.z > -8.4 and p.z < 11.0
    # 3つのカメラは、どれも体の同じ側から撮る。下りていく右ひざが見える、右の側を先に選ぶ
    var D := F; var D2 := F; var D3 := F; var most := -1
    for sg in [-1.0, 1.0]:
        var o := []; var n := 0
        for z in [[[38.0, 52.0, 66.0, 24.0], 6.9], [[62.0, 74.0, 50.0, 88.0, 36.0], 6.6], [[14.0, 32.0, 55.0, 80.0], 4.6]]:
            var hit := F; for a in z[0]: var q := F.rotated(Vector3.UP, deg_to_rad(a * sg)); if spot.call(q, z[1]): hit = q; n += 1; break
            o.append(hit)
        if n > most: most = n; D = o[0]; D2 = o[1]; D3 = o[2]
    # セラは、2つのカメラのどちらにも体と重ならない所へ
    var cams := [E + D * 6.8, E + D2 * 6.4, E + D3 * 4.7]; var me_ := Vector3(0, 5, -5.0); var best := -INF
    for i in 32:
        var p := E + Vector3(sin(i * TAU / 16.0), 0, cos(i * TAU / 16.0)) * (3.5 if i < 16 else 4.8)
        if absf(p.x) > 5.7 or p.z < -6.2 or p.z > 7.4: continue
        var low := PI; for q in cams: var u: Vector3 = (E - q); var w: Vector3 = p - q; low = minf(low, absf(Vector2(u.x, u.z).angle_to(Vector2(w.x, w.z))))
        if p.distance_to(Geometry3D.get_closest_point_to_segment(p, S0, E)) < 2.6: low -= 10.0      # よろけて通る道は空ける
        if low > best: best = low; me_ = Vector3(p.x, 5, p.z)
    c.stand("core", me_); scatter(E, me_, S0); g.s.merge({"wall": 0.0, "bloom": 0.0, "spin": 0.0, "lean": 0.0, "glide": 0.0, "rear": 0.0, "gap": 0.22, "one": 0.0}, true); g.front_on = false
    # 背骨がはね飛び、体が前へよろける。目線は、よろける体に付いていく
    c.film(func(t): var w := 1.0 - smoothstep(0.0, 1.7, t); return [b.W(E + D * (6.5 - 0.10 * t) + (S0 - E) * lerpf(0.10, 0.36, w) + Vector3(0, 7.0, 0)), b.W(E + (S0 - E) * lerpf(0.15, 0.85, w) + Vector3(0, 8.0 - 0.2 * smoothstep(0.3, 2.0, t), 0)), 62.0], 99.0)
    g.cut_spine(Vector3(1.6, 7.0, 13.0)); boom(g.hub_at(), 1.35, 1.1, "wreck"); fx.shards(g.hub_at(), 26, 0.4, 10.0); fx.spark(g.hub_at(), Vector3(0, 3, 0), 60, 13.0); fx.leak(func(): return g.hub_at(), func(): return Vector3(0.3, 0.6, 1.0), 2.6, 0.8); g.s.taut = 0.0; g.tw("hub", 0.0, 0.2); g.tw("burn", 0.22, 0.5); g.tw("power", 0.35, 0.9); c.snd("break", 1.0)
    # 爆風は背中から。腰が前へ押し出され、頭と両腕がその場に残る → 左、右、左と足を出してこらえる → 立てたひざに左手をつき、右ひざをゆっくり床へ下ろす
    g.s.life = 0.0; g.tw("rig", 0.0, 0.2); bow_at = Transform3D(Basis(Vector3.UP, g.yaw), Vector3(E.x, 5.0, E.z))
    var knee_hit := func(k: float) -> void: stomp(k); c.snd("slam", k); c.snd("clank", 0.8); fx.dust(b.W(bow_at * Vector3(-0.74, 0, 1.3)), 1.2 + k, 12)
    var dr := clampf((S.y - 8.1) * 0.15, 0.0, 0.42) + clampf((S0.distance_to(E) - BOW_GO) * 0.07, 0.0, 0.25)      # 宙や部屋の端にいた時は、落ちて届く分だけ遅らせる
    var foot := func(k: float, x: float, z: float) -> void: stomp(k); c.snd("slam", 0.35 + 0.6 * k); fx.dust(b.W(bow_at * Vector3(x, 0, z)), 0.9 + 0.7 * k, 7)
    bow([[BOW_L, func(): foot.call(0.45, 0.9, -2.1)], [0.74, func(): c.snd("creak", 0.8)], [BOW_R, func(): foot.call(0.40, -0.50, -1.05); c.snd("clank", 0.6)], [1.24, func(): fx.spark(g.chest_at(), Vector3(0, 1, 0) + F * 2.0, 12, 5.0); c.snd("pop", 0.8)], [BOW_L2, func(): foot.call(0.32, 0.86, -0.3)], [1.90, func(): dimmed = true; c.snd("creak", 0.9)],
        [2.64, func(): c.snd("creak", 0.6)], [BOW_L3, func(): foot.call(0.28, 0.84, 1.9)], [3.92, func(): c.snd("clank", 0.5)], [4.04, func(): c.snd("winch", 0.35); c.snd("creak", 0.7)], [4.94, func(): knee_hit.call(0.35)], [6.52, func(): c.snd("creak", 0.6)], [7.39, func(): c.snd("steam", 0.8)]], 0, dr)
    await c.wait(2.66 + dr)
    # 手を立てたひざにつき、こらえながら、右ひざをゆっくり下ろす
    c.film(func(t): return [b.W(E + D2 * (6.6 - 0.14 * t) + Vector3(0, 6.8 - 0.12 * t, 0)), b.W(E + F * lerpf(0.2, 0.95, smoothstep(0.0, 1.0, t)) + Vector3(0, 7.15 - 0.45 * smoothstep(0.7, 2.4, t), 0)), 56.0], 99.0); await c.wait(3.14)
    # 顔だけが、ゆっくり上がる。目が合った所で力が尽きて、また垂れる
    c.film(func(t): return [b.W(E + D3 * (5.3 - 0.20 * t) + Vector3(0, 5.75 + 0.05 * t, 0)), b.W(E + F * 1.0 + Vector3(0, 7.35 - 0.25 * smoothstep(1.6, 2.4, t), 0)), 46.0], 99.0); await c.wait(2.70)

# ---- 片ひざ立ち。右ひざとつま先が床に着き、左の手のひらを立てたひざに置く
## 鍵 = [秒, 腰(機体の前後と高さ), 腰の前傾, 胸, 頭, 左手, 右手(どちらも腰の真下の床から), 左足[前後, 高さ, かかと], 右足[前後, 高さ, かかと], そこで止まるか, [腰の左右, 体の横倒れ, 腰のひねり, 左足の左右, 右足の左右, 右ひざの開き, 左ひざの開き, 左ひじの高さ](無ければ、ひざ立ちの形。開きとひじは、無ければ立っている時の値)]。場所は、崩れた床の点(bow_at)から
const KNEE_L := Vector3(1.06, 2.56, 0.60)      # ひざに手を置いている印。手首のおおよその場所(正確な場所は PALM)
## ひざに置いた左手。すねの部品から見た、手首の場所と手の向き。手のひらをひざ頭の一番高い面へ、体の側から載せる。形どうしを当てて求めた
const PALM := Transform3D(Basis(Vector3(0.1177, 0.7148, 0.6893), Vector3(0.1241, 0.6781, -0.7244), Vector3(-0.9853, 0.1708, -0.0089)), Vector3(0.235, 0.423, 0.205))
const BOW := [
    # 突き飛ばされる: 腰が先に出て、胸が反り、腕と頭が残る → 左足を出して受ける
    [0.10, -3.38, 7.90, -1, Vector3(-5, -3, 2), Vector3(-6, 2, -2), Vector3(1.02, 2.78, -0.18), Vector3(-1.05, 2.74, -0.28), [-3.26, 0.03, 9.0], [-3.93, 0.0, 5.0], false, [0.02, 0.0, 0.0, 0.74, -0.74]],
    [0.24, -3.00, 7.86, 3, Vector3(-7, -5, 1), Vector3(-9, 3, -2), Vector3(1.04, 2.76, -0.42), Vector3(-1.06, 2.70, -0.48), [-2.78, 0.17, 10.0], [-3.93, 0.0, 16.0], false, [0.02, 0.0, -2.0, 0.82, -0.74]],
    [0.44, -2.44, 7.70, 9, Vector3(3, -4, 0), Vector3(-4, 2, 0), Vector3(1.02, 2.62, -0.26), Vector3(-1.05, 2.52, -0.40), [-2.15, 0.0, 0.0], [-3.93, 0.0, 30.0], false, [0.07, 1.0, -5.0, 0.90, -0.74]],
    # 止まり切れず、右足が前へ出る。体は右へ流れる
    [0.62, -2.02, 7.60, 13, Vector3(12, 1, 4), Vector3(9, -1, 3), Vector3(0.98, 2.44, 0.32), Vector3(-1.00, 2.36, 0.14), [-2.15, 0.0, 0.0], [-3.30, 0.14, 30.0], false, [0.13, 2.5, -3.0, 0.90, -0.72]],
    [0.80, -1.64, 7.74, 9, Vector3(9, 6, 3), Vector3(8, -4, 2), Vector3(1.02, 2.58, 0.42), Vector3(-1.06, 2.60, 0.30), [-2.15, 0.0, 6.0], [-2.16, 0.21, 10.0], false, [0.05, 1.0, 3.0, 0.90, -0.62]],
    [1.00, -1.30, 7.71, 6, Vector3(4, 7, -4), Vector3(3, -4, -4), Vector3(1.10, 2.62, 0.14), Vector3(-1.14, 2.54, 0.20), [-2.15, 0.0, 18.0], [-1.10, 0.0, 0.0], false, [-0.11, -2.2, 5.0, 0.90, -0.50]],
    # もう一歩。左足がそろいかけて、ようやく止まる
    [1.20, -1.06, 7.61, 9, Vector3(9, 4, -5), Vector3(10, -2, -5), Vector3(1.08, 2.50, 0.02), Vector3(-1.12, 2.34, 0.16), [-1.84, 0.10, 26.0], [-1.10, 0.0, 0.0], false, [-0.18, -3.6, 3.0, 0.90, -0.50]],
    [1.38, -0.89, 7.69, 8, Vector3(5, 0, -3), Vector3(6, 0, -3), Vector3(1.06, 2.58, -0.10), Vector3(-1.10, 2.46, -0.10), [-0.92, 0.18, 6.0], [-1.10, 0.0, 0.0], false, [-0.11, -2.0, 0.0, 0.88, -0.50]],
    [1.56, -0.75, 7.67, 9, Vector3(7, -2, 1), Vector3(4, 1, 1), Vector3(1.04, 2.56, 0.02), Vector3(-1.08, 2.46, -0.06), [-0.30, 0.0, 0.0], [-1.10, 0.0, 4.0], false, [-0.01, 0.0, -2.0, 0.86, -0.50]],
    [1.86, -0.62, 7.55, 13, Vector3(13, -2, 4), Vector3(14, 1, 4), Vector3(0.98, 2.34, 0.42), Vector3(-1.02, 2.26, 0.36), [-0.30, 0.0, 0.0], [-1.10, 0.0, 9.0], false, [0.08, 1.8, -2.0, 0.86, -0.50]],
    # 体を起こして、立ち直りかける
    [2.30, -0.74, 7.72, 5, Vector3(2, 1, 1), Vector3(4, -1, 1), Vector3(1.06, 2.60, 0.10), Vector3(-1.10, 2.56, 0.06), [-0.30, 0.0, 0.0], [-1.10, 0.0, 3.0], false, [0.03, 0.4, 0.0, 0.86, -0.50]],
    [2.58, -0.66, 7.68, 7, Vector3(5, 1, 1), Vector3(9, -1, 1), Vector3(1.05, 2.54, 0.16), Vector3(-1.09, 2.48, 0.12), [-0.30, 0.0, 2.0], [-1.10, 0.0, 6.0], false, [-0.04, -0.6, 0.0, 0.86, -0.50]],
    # 力が抜ける。左足がふらりと前へ出て、体が沈んでいく
    [2.82, -0.38, 7.58, 10, Vector3(8, 2, 0), Vector3(12, -2, 1), Vector3(1.05, 2.48, 0.20), Vector3(-1.10, 2.38, 0.14), [0.16, 0.12, 14.0], [-1.10, 0.0, 16.0], false, [-0.09, -1.2, 0.0, 0.86, -0.50, 0.28, 0.40, -1.1]],
    [3.06, 0.02, 7.43, 12, Vector3(8, 2, 0), Vector3(12, -2, 1), Vector3(1.05, 2.48, 0.22), Vector3(-1.12, 2.26, 0.12), [1.20, 0.15, 2.0], [-1.10, 0.0, 28.0], false, [-0.06, -0.8, 0.0, 0.85, -0.50, 0.21, 0.46, -1.1]],
    [3.30, 0.34, 7.27, 13, Vector3(9, 3, 1), Vector3(12, -2, 1.5), Vector3(1.05, 2.46, 0.36), Vector3(-1.14, 2.08, 0.18), [1.84, 0.0, 0.0], [-1.10, 0.0, 37.0], false, [-0.01, 0.0, 0.0, 0.84, -0.50, 0.15, 0.52, -1.1]],
    # 手を立てたひざにつき、こらえながら、右ひざをゆっくり床へ下ろす
    [3.62, 0.54, 7.1, 13, Vector3(10, 4, 2), Vector3(14, -3, 2), Vector3(1.02, 2.56, 0.58), Vector3(-1.18, 1.9, 0.32), [1.84, 0.0, 0.0], [-1.10, 0.0, 45.0], false],
    [3.94, 0.62, 6.96, 12, Vector3(9, 4, 2), Vector3(14, -3, 2), KNEE_L, Vector3(-1.2, 1.75, 0.36), [1.84, 0.0, 0.0], [-1.10, 0.0, 50.0], false],
    [4.44, 0.7, 6.71, 11, Vector3(9, 4.5, 3), Vector3(17, -3, 2), KNEE_L, Vector3(-1.23, 1.48, 0.42), [1.84, 0.0, 0.0], [-1.10, 0.0, 58.0], false],
    [4.94, 0.76, 6.425, 10.5, Vector3(10, 5, 4), Vector3(20, -4, 3), KNEE_L, Vector3(-1.26, 1.2, 0.48), [1.84, 0.0, 0.0], [-1.10, 0.0, 65.0], false],
    # ひざが着いた後、胸が前へ沈み、頭と右腕が垂れる
    [5.36, 0.79, 6.39, 12, Vector3(16, 5.4, 5), Vector3(24, -6, 3.5), KNEE_L, Vector3(-1.28, 0.9, 0.6), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], false],
    [5.92, 0.8, 6.4, 12, Vector3(17, 5, 5), Vector3(28, -7, 4), KNEE_L, Vector3(-1.28, 0.84, 0.55), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], true],
    [6.02, 0.8, 6.4, 12, Vector3(17, 5, 5), Vector3(28, -7, 4), KNEE_L, Vector3(-1.28, 0.84, 0.55), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], true],
    [6.86, 0.8, 6.415, 11, Vector3(13, 4.6, 4), Vector3(-9, -4, 2), KNEE_L, Vector3(-1.28, 0.92, 0.52), [1.84, 0.0, 0.0], [-1.10, 0.0, 65.5], false],
    [7.18, 0.8, 6.415, 11, Vector3(13, 4.6, 4), Vector3(-10, -4, 2), KNEE_L, Vector3(-1.28, 0.92, 0.52), [1.84, 0.0, 0.0], [-1.10, 0.0, 65.5], true],
    [7.96, 0.8, 6.39, 12.4, Vector3(18, 5.4, 5), Vector3(29, -7, 4), KNEE_L, Vector3(-1.28, 0.82, 0.58), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], false],
    [8.44, 0.8, 6.4, 12, Vector3(17, 5, 5), Vector3(28, -7, 4), KNEE_L, Vector3(-1.28, 0.84, 0.55), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], true],
    [8.46, 0.8, 6.4, 12, Vector3(17, 5, 5), Vector3(28, -7, 4), KNEE_L, Vector3(-1.28, 0.84, 0.55), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], true]]
const BOW_GO := 3.60      # 突き飛ばされてから止まるまでに、腰が進む長さ(崩れる点までの分)
const BOW_L := 0.44; const BOW_R := 1.00; const BOW_L2 := 1.56; const BOW_L3 := 3.30      # 足が着く時: 左 → 右 → 左 → (ひざをつくための)左
## 光が落ちた後: 左腕がひざから滑り落ち、胸がひざへもたれて止まる
const BOW_OFF := [
    [0.50, 0.8, 6.39, 12.4, Vector3(18, 5.5, 5.5), Vector3(30, -7, 5), KNEE_L, Vector3(-1.28, 0.82, 0.58), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], false],
    [0.66, 0.81, 6.385, 13.5, Vector3(20, 6.2, 7), Vector3(31, -7, 7), Vector3(1.26, 2.2, 0.74), Vector3(-1.28, 0.78, 0.64), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], false],
    [0.86, 0.82, 6.38, 15, Vector3(24, 7, 9), Vector3(33, -8, 9), Vector3(1.36, 1.02, 0.8), Vector3(-1.27, 0.7, 0.74), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], false],
    [1.16, 0.82, 6.385, 14.5, Vector3(22.5, 7, 9), Vector3(32, -8, 8), Vector3(1.34, 0.98, 0.58), Vector3(-1.28, 0.74, 0.62), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], false],
    [1.60, 0.82, 6.382, 14.8, Vector3(23, 7, 9), Vector3(32.5, -8, 8.5), Vector3(1.35, 0.98, 0.66), Vector3(-1.28, 0.72, 0.67), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], true],
    [1.62, 0.82, 6.382, 14.8, Vector3(23, 7, 9), Vector3(32.5, -8, 8.5), Vector3(1.35, 0.98, 0.66), Vector3(-1.28, 0.72, 0.67), [1.84, 0.0, 0.0], [-1.10, 0.0, 66.0], true]]
var bow_at := Transform3D(); var bow_v: Array = []; var bow_n := 0; var bow_r := [0.0, 0.0]      # bow_r: 技の途中だった時の、腰のひねりと体の傾き。0.25秒で消す / bow_v: いまの値。次に動き出す時は、ここから始める
## 腰 → 胸 → 手 → 頭 の順に遅れて動く。終わった後も、形はそのまま残る
func bow(ev: Array, part: int, dr := 0.0) -> void:
    bow_n += 1; var n := bow_n; var K := [{"t": 0.0}]; var iv := bow_at.affine_inverse(); var a0: Dictionary = g.ang.duplicate() if part == 0 else {}; bow_r = [g.s.turn, g.rotation.z] if part == 0 else [0.0, 0.0]
    if bow_v.is_empty():      # 立っている形から始める
        g.bend(); var h := iv * hipw(); var g_: Transform3D = Transform3D(Basis(Vector3.UP, g.yaw), Vector3(hipw().x, 5.0, hipw().z)); var o := [h.z, h.y + 5.0, rad_to_deg((Basis(Vector3.UP, g.yaw).inverse() * g.transform.basis * (g.parts.hip.transform.basis as Basis)).get_euler().x), h.x]; var tr: Vector3 = g.ang.torso; var hd: Vector3 = g.ang.head; var hl: Vector3 = g_.affine_inverse() * c.gl(g.parts.handL); var hr: Vector3 = g_.affine_inverse() * c.gl(g.parts.handR)
        for i in 2: var f: Vector3 = iv * (g.feet[i].p as Vector3); o.append_array([f.z, f.y - 0.42, g.heel[i], f.x, rad_to_deg(angle_difference(g.yaw, g.feet[i].yaw))])
        bow_v = [o, [tr.x, tr.y, tr.z], [hl.x, hl.y, hl.z, hr.x, hr.y, hr.z, 0.0], [hd.x, hd.y, hd.z]]
    var V := [bow_v]
    # 宙や部屋の端、技の途中で倒された時は、ふつうに立っていた時との差(gap_)を、よろけの一歩ごとに消す。着いている足は動かさない。高さは、左足が着くまでに落ちる速さで減らす
    var gap_ := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
    if part == 0:
        var o: Array = bow_v[0]; o.append_array([0.0, 0.0, 0.35, 0.35, -1.1]); var up: float = o[1] - 7.90; gap_ = [o[3], up, o[0] + BOW_GO, o[7] - 0.74, o[5], o[4] + BOW_GO - 0.25, o[12] + 0.74, o[10], o[9] + BOW_GO + 0.33]
        o[3] = 0.0; o[1] -= up; o[0] = -BOW_GO; o[7] = 0.74; o[5] = 0.0; o[4] = 0.25 - BOW_GO; o[12] = -0.74; o[10] = 0.0; o[9] = -0.33 - BOW_GO; bow_v[2][1] -= up; bow_v[2][4] -= up
    for k in (BOW if part == 0 else BOW_OFF):
        var w: Array = k[11] if k.size() > 11 else [0.0, 0.0, 0.0, 0.84, -0.50, 0.03, 0.62, -1.2]; var kn_: Array = w.slice(5) if w.size() > 5 else [0.35, 0.35, -1.1]; var ya: Array = [bow_v[0][8] if part == 0 and k[0] < 0.2 else 12.0, bow_v[0][13] if part == 0 and k[0] <= BOW_L else -2.0]
        K.append({"t": k[0] + (dr if k[0] > 0.2 else 0.0), "stop": k[10]}); V.append([[k[1], k[2], k[3], w[0], k[8][0], k[8][1], k[8][2], w[3], ya[0], k[9][0], k[9][1], k[9][2], w[4], ya[1], w[1], w[2], kn_[0], kn_[1], kn_[2]], [k[4].x, k[4].y, k[4].z], [k[6].x, k[6].y, k[6].z, k[7].x, k[7].y, k[7].z, 1.0 if k[6] == KNEE_L else 0.0], [k[5].x, k[5].y, k[5].z]])
    var t := 0.0
    while n == bow_n and t < K[-1].t + 0.2 and is_instance_valid(g):
        t += c.DT; bow_v = [ride(K, V, 0, t), ride(K, V, 1, t - 0.02), ride(K, V, 2, t - 0.03), ride(K, V, 3, t - 0.05)]
        if part == 0 and t < BOW_L2 + dr:
            var u := clampf(t / (BOW_L + dr), 0.0, 1.0); var o: Array = bow_v[0]; var f := 1.0 - smoothstep(0.0, BOW_L2 + dr, t); var fy := 1.0 - u * u if gap_[1] > 0.0 else 1.0 - smoothstep(0.0, 1.0, u); o[3] += gap_[0] * f; o[1] += gap_[1] * fy; o[0] += gap_[2] * f; bow_v[2][1] += gap_[1] * fy; bow_v[2][4] += gap_[1] * fy
            var fl := 1.0 - 0.4 * smoothstep(0.08, BOW_L + dr, t) - 0.6 * smoothstep(BOW_R + 0.08 + dr, BOW_L2 + dr, t); var fr := 1.0 - smoothstep(BOW_L + 0.04 + dr, BOW_R + dr, t); fr *= 1.0 - 0.45 * smoothstep(0.3, 1.2, gap_[1]) * smoothstep(0.0, BOW_L + dr, t)      # 宙にいた時は、右足も体に付いて下りる
            for i in 2: var w: float = fl if i == 0 else fr; o[7 + 5 * i] += gap_[3 + 3 * i] * w; o[4 + 5 * i] += gap_[5 + 3 * i] * w; o[5 + 5 * i] = maxf(0.0, o[5 + 5 * i] + gap_[4 + 3 * i] * (1.0 - u * u))
        bow_put(t)
        if part == 0: ease_in(a0, t)
        for e in ev: if t >= e[0] + dr and t - c.DT < e[0] + dr: e[1].call()
        await c.ticked
func bow_put(t: float) -> void:
    var a: Array = bow_v[0]; var ch := Vector3(bow_v[1][0], bow_v[1][1], bow_v[1][2]); var m: Array = bow_v[2]; var hd := Vector3(bow_v[3][0], bow_v[3][1], bow_v[3][2]); var up := smoothstep(6.43, 6.49, a[1]) * (1.0 - smoothstep(7.15, 7.40, a[1])); ch.x += 0.40 * up * sin(t * 52.0); hd.x -= 0.45 * up * sin(t * 47.0)      # 踏ん張っている間だけ、こきざみに震える
    var cr: float = clampf((8.12 - a[1]) / 0.62, 0.0, 3.0); g.manual = true; g.rate = 1000.0; g.limp = [Vector3.ZERO, Vector3.ZERO]; g.s.crouch = cr; g.s.lean = a[2] - 10.0 * cr; g.s.kneel = 0.0; g.knee = a[17]; g.knee_r = a[16]; for k in ["push", "tilt", "tuck", "glide"]: g.s[k] = 0.0
    var rs := 1.0 - smoothstep(0.0, 0.25, t) if t < 0.25 else 0.0; g.s.turn = bow_r[0] * rs + a[15]; var roll_ := deg_to_rad(a[14])
    var H := bow_at * Vector3(a[3], 0, a[0]); g.yaw = bow_at.basis.get_euler().y; g.rotation = Vector3(0, g.yaw, bow_r[1] * rs + roll_); var lift := maxf(0.0, a[1] - 8.12); g.position = Vector3(H.x, 5.0 + lift, H.z); g.heel = [a[6], a[11]]
    if g.rotation.z != 0.0: var hy := Vector3(0, g.hip_y(), 0); g.position -= g.transform.basis * hy - hy      # 傾きは腰を軸に戻す
    for i in 2: var o := 4 + 5 * i; var p := bow_at * Vector3(a[o + 3], 0.42 + a[o + 1], a[o]); p.y += g.floor_y.call(p) - 5.0; g.feet[i].p = p; g.feet[i].t = 1.0; g.feet[i].yaw = g.yaw + deg_to_rad(a[o + 4])
    var nd := maxf(0.0, hd.x - 4.0) / 30.0; g.nod_out = Vector3(0, 0.055 * nd + 0.035 * clampf((-hd.x - 6.0) / 18.0, 0.0, 1.5), 0.02 * nd)      # 頭を垂れる分だけ首をせり出す。付け根が襟の奥なので、倒すだけだとあごが胸に沈む
    g.goal.torso = ch; g.ang.torso = ch; g.goal.head = hd; g.ang.head = hd; g.bend(); var iv: Transform3D = g.global_transform.affine_inverse()
    var on: Transform3D = (g.parts.shinL.global_transform as Transform3D).orthonormalized() * PALM; var w := clampf(m[6], 0.0, 1.0)      # ひざが動いても、置いた手はひざに付いていく
    for q in [["L", Vector3(m[0], m[1] - lift, m[2]).lerp(iv * on.origin, w), Vector3(0.55, 0.1, -0.85).lerp(Vector3(0.9, a[18], -0.3), w)], ["R", Vector3(m[3], m[4] - lift, m[5]), Vector3(-0.8, 0.1, -0.5)]]:
        var o_: Vector3 = iv * ((g.parts.torso.global_transform as Transform3D) * (g.rest["arm" + q[0]] as Transform3D).origin); var l_: float = (g.rest["fore" + q[0]] as Transform3D).origin.length() + (g.rest["hand" + q[0]] as Transform3D).origin.length(); var d_: Vector3 = q[1] - o_; var x_ := d_.length() / l_      # 伸び切る手前で、やわらかく止める(ひじが急に伸びて跳ねない)
        if x_ > 0.88: q[1] = o_ + d_.normalized() * l_ * (0.88 + 0.10 * tanh((x_ - 0.88) / 0.10))
        var r: Dictionary = g.reach(q[0], q[1], q[2])
        for k in r: if g.ang.has(k): g.ang[k] = r[k]; g.goal[k] = r[k]
    g.bend(); if w <= 0.0: return
    var fb: Basis = (g.parts.foreL.global_transform as Transform3D).basis.orthonormalized() * ((g.rest.handL as Transform3D).basis.orthonormalized()); var q0 := Quaternion.from_euler((g.ang.handL as Vector3) * PI / 180.0); var e := q0.slerp((fb.inverse() * on.basis).get_rotation_quaternion(), smoothstep(0.0, 1.0, w)).get_euler() * 180.0 / PI
    g.ang.handL = e; g.goal.handL = e; g.bend()
## 消えかけた光。ゆっくり脈打つ
func ember() -> void:
    if g == null or not is_instance_valid(g): return
    var v := 0.30 + 0.16 * pow(0.5 + 0.5 * sin(c.T * 2.6), 3.0); if fmod(c.T, 3.1) < 0.16: v *= 0.35
    for k in ["power", "chest", "visor"]: g.tws.erase(k); g.s[k] = lerpf(g.s[k], v, 1.0 - exp(-9.0 * c.DT))
## 盾は、体に載らずに床へ散らばる。落ちて跳ね、縁で回りながら倒れる。床に刺さった物は、そのまま残る
func scatter(E: Vector3, me_: Vector3, S0: Vector3) -> void:
    var way := func(p: Vector3) -> float: return Vector2(p.x, p.z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(S0.x, S0.z), Vector2(E.x, E.z)))      # よろけて通る道までの近さ
    for i in stuck_at.keys(): if g.loose.has(i) and way.call(stuck_at[i].origin) < 1.7: stuck_at.erase(i)
    var used: Array = []; for i in stuck_at: if g.loose.has(i): used.append(Vector2(stuck_at[i].origin.x, stuck_at[i].origin.z))
    var from := []; for i in 6: from.append(g.loose[i] if g.loose.has(i) else g.slot(i))
    for i in 6:
        if stuck_at.has(i) and g.loose.has(i): continue
        var a: Transform3D = from[i]; g.let_go(i, a); var best := Vector2(6.3, 0.0); var sc := INF
        for p in SPOTS:
            var d := Vector2(a.origin.x, a.origin.z).distance_to(p); if Vector2(E.x, E.z).distance_to(p) < 2.9 or way.call(Vector3(p.x, 0, p.y)) < 2.3 or Vector2(me_.x, me_.z).distance_to(p) < 1.7 or used.any(func(u): return p.distance_to(u) < 2.3): d += 50.0
            if d < sc: sc = d; best = p
        used.append(best); tumble(i, a, best, 0.05 + 0.13 * i)
func tumble(i: int, a: Transform3D, p: Vector2, delay: float) -> void:
    await c.wait(delay); var up := 1.0 if i % 2 == 0 else -1.0; var yw := randf() * TAU; var flat_ := Basis(Vector3.UP, yw) * Basis(Vector3.RIGHT, up * PI * 0.5); var y1: float = 5.0 + g.floor_y.call(Vector3(p.x, 5, p.y)) - 5.0 + 0.20; var z := Vector3(p.x, y1, p.y); var sec := 0.62 + 0.05 * i; var t := 0.0
    var qa := a.basis.orthonormalized().get_rotation_quaternion(); var qz := flat_.get_rotation_quaternion(); var ax := Vector3(cos(yw), 0, sin(yw))
    while t < sec: t += c.DT; var f := clampf(t / sec, 0, 1); var o := a.origin.lerp(z, f); o.y = lerpf(a.origin.y, z.y + 0.55, f * f) + 1.5 * sin(f * PI) * (1.0 - 0.5 * f); g.let_go(i, Transform3D(Basis(qa.slerp(qz, smoothstep(0.0, 1.0, f))) .rotated(ax, 0.62 * f), o)); await c.ticked
    stomp(0.35); c.snd("clank", 1.0); c.snd("guard", 0.5); fx.dust(b.W(z), 1.1, 6); fx.spark(b.W(z), Vector3.UP * 2.0, 10, 5.0); t = 0.0
    while t < 1.15: t += c.DT; var k := exp(-t * 3.4); var th := 0.62 * k * (0.35 + 0.65 * absf(cos(t * 9.0))); g.let_go(i, Transform3D(flat_.rotated(ax.rotated(Vector3.UP, t * 7.0 * k), th), z + Vector3(0, 0.88 * sin(th), 0))); await c.ticked
    g.let_go(i, Transform3D(flat_, z)); c.snd("clank", 0.4)

# ---- 核が砕けた後
## 光が一斉に消える。ガーディアンの目と胸も、ここで初めて落ちる
func lights_out() -> void:
    var Q: Vector3 = hipw(); var F := Vector3(sin(g.yaw), 0, cos(g.yaw)); var D := F.rotated(Vector3.UP, 0.42); if absf((Q + D * 5.4).x) > 7.2 or (Q + D * 5.4).z < -8.6 or (Q + D * 5.4).z > 13.0: D = F.rotated(Vector3.UP, -0.42)
    var h: Vector3 = b.transform.affine_inverse() * (g.eye_at() as Vector3); dimmed = false; c.film(func(t): return [b.W(Vector3(h.x, 5, h.z) + D * (3.1 + 0.12 * t) + Vector3(0, 0.55, 0)), b.W(h + Vector3(0, -0.10 - 0.35 * smoothstep(1.3, 2.4, t), 0)), 44.0], 99.0); for k in ["power", "chest", "visor"]: g.s[k] = 0.95
    await c.wait(0.75); g.tw("chest", 0.0, 0.6, "out"); await c.wait(0.35); g.tw("visor", 0.10, 0.07); await c.wait(0.10); g.tw("visor", 0.70, 0.05); await c.wait(0.16); g.tw("visor", 0.0, 0.7, "out"); g.tw("power", 0.0, 0.7, "out"); b.tw("lamp", 0.01, 0.8, "out"); c.redden(2.0); c.snd("steam", 0.6); bow([[0.80, func(): c.snd("clank", 0.9)]], 1); await c.wait(1.45)
## 外から: 内側からの爆発が連なって、機体が崩れる
func collapse() -> void:
    c.siren_off(); c.warden = null; g.get_parent().queue_free(); c.room = AABB(); indoors(false); b.near(0); c.show_ui = false; c.title = ""; c.title_no = ""; c.hint = ""
    var M: Transform3D = b.transform      # カメラは地面に置く。機体の傾きがそのまま見える
    c.film(func(t): var q: float = smoothstep(0.2, 4.4, t); var a: float = lerpf(1.2, 0.62, q); var r: float = lerpf(58.0, 92.0, q); return [M * Vector3(sin(a) * r + 4.0, lerpf(48.0, 62.0, q), cos(a) * r - 10.0 * (1.0 - q)), M * Vector3(lerpf(1.0, 4.0, q), lerpf(24.0, 12.0, q), lerpf(-8.0, 6.0, q)), 60.0], 99.0)
    var pts := [Vector3(0, 30, -26), Vector3(12, 17, 14), Vector3(-10, 14, 24), Vector3(4, 29, 24), Vector3(10, 24, -6), Vector3(-8, 24, -18), Vector3(16, 13, -24), Vector3(0, 28, 6), Vector3(0, 14, 40)]
    b.tw("sway", 0.0, 0.3); b.tw("watch", 0.0, 0.3); smoulder([Vector3(0, 31, -26), Vector3(15, 24, 2), Vector3(-6, 30, 18), Vector3(13, 24, 20), Vector3(19, 17, -16), Vector3(20, 12, 30), Vector3(5, 31, 30)])
    for i in pts.size():      # 小さな火が走り、だんだん大きくなって、最後に機体が折れて沈む
        var s := 4.5 + 0.75 * i; boom(b.W(pts[i]), s, 0.6 + 0.06 * i, "wreck", 0.56 + 0.04 * i); fx.steam(b.W(pts[i]), Vector3(0, 9, 0), 2.6); if i % 2 == 0: boom(b.W(pts[(i + 4) % pts.size()] + Vector3(3, 1, -3)), s * 0.55, 0.4, "", 0.0)
        if i == 2: b.tw("gunpitch", 16.0, 1.1, "bounce"); c.snd("creak", 1.0)
        if i == 4: b.tw("t1pitch", 14.0, 1.0, "bounce"); b.tw("t0pitch", 13.0, 1.2, "bounce")
        if i == 5: b.tw("tilt", 1.4, 0.9, "in"); c.snd("creak", 1.0)
        await c.wait(0.36 - 0.02 * i)
    b.shared.set_shader_parameter("burn", 0.28); b.tw("tilt", 6.0, 0.95, "bounce"); await c.wait(0.42); b.s.shake = 1.5; c.snd("slam", 1.0); c.snd("wreck", 1.0); for q in [Vector3(26, 0, -30), Vector3(26, 0, 0), Vector3(26, 0, 30), Vector3(10, 0, 46)]: fx.dust(b.W(q), 7.0, 16)
    c.big = ""; await c.wait(2.4)
    for i in 40: c.fade = (i + 1) / 40.0; await c.ticked
## 崩れた機体から、煙が立ちのぼり続ける
func smoulder(pts: Array) -> void:
    var t := 0.0; var n := 0
    while not c.over and is_instance_valid(b):
        t += c.DT
        if t > n * 0.075: var q: Vector3 = pts[(n * 5) % pts.size()]; n += 1; if t > 0.36 * ((n * 5) % pts.size()): fx.add_puff(b.W(q) + fx.soft3(1.4), Vector3(1.2, 7.5, 0.6), 2.0 + 0.8 * (n % 3), 2.8, Color(0.10, 0.095, 0.09), false, 2.6); if n % 4 == 0: fx.add_puff(b.W(q) + fx.soft3(1.2), Vector3(0.2, 3.0, 0.0), 1.5, 0.5, Color.WHITE, true, 0.7)
        await c.ticked
