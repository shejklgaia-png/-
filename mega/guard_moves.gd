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
        var q: Dictionary = M.chase(D, t, dt, g, ahead_in(D.hits[nh] - t) if t < D.hits[nh] else me(), st); q.cr = lerpf(cr0, q.cr, smoothstep(0.0, 0.25, t)); q.tk *= D.get("tk", 1.0); q.turn = lerpf(tu0, q.turn, smoothstep(0.0, 0.25, t)); M.put_swing(g, q); ease_in(a0, t); var hold := []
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
        if D.has("quit") and t < T_ and D.quit.call(t): hz_ = q.hip; break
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
    var h0 := hipw(); g.manual = false; g.limp = [Vector3.ZERO, Vector3.ZERO]; g.rotation = Vector3(0, g.yaw, 0); g.s.crouch = clampf((8.12 - H.y) / 0.62, 0.0, 2.0); g.bend(); var d: Vector3 = h0 - hipw(); d.y = 0.0; g.position += d; g.position.y = 5.0; g.tw("rig", 0.0, 0.5); g.tw("turn", 0.0, 0.5)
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
    told = false; hoop_n += 1; side = 1.0 if hoop_n % 2 == 1 else -1.0; var j := job; var S: Vector3 = hipw(); var o := Vector3(S.x, 0, S.z); var a0 := g.rotation.y; caged = true; ring_out(o, a0, j); var o0 := sided("o0", side); var o1 := sided("o1", side); var o2 := sided("o2", side)
    var build := func(_P: Vector3) -> Array: return [{"t": 0.0, "H": S, "q": "idle", "gr": 1.0, "a": S}, {"t": 0.34, "H": Vector3(S.x, 7.20, S.z), "q": "s2", "gr": 1.0, "a": S, "p": 9.0}, {"t": 0.72, "H": Vector3(S.x, 7.66, S.z), "q": "ro", "gr": 1.0, "a": S, "p": -7.0}, {"t": 1.06, "H": Vector3(S.x, 7.70, S.z), "q": "ro", "gr": 1.0, "a": S, "p": -10.0, "stop": true}, {"t": CAGE_HIT, "H": Vector3(S.x, 7.12, S.z), "q": "b3", "gr": 1.0, "a": S, "p": 15.0, "fast": true}, {"t": 1.50, "H": Vector3(S.x, 7.02, S.z), "q": "b3", "gr": 1.0, "a": S, "p": 13.0},
        {"t": HOOP_UP, "H": Vector3(S.x, 7.06, S.z), "q": "b3", "gr": 1.0, "a": S, "p": 12.0}, {"t": 2.04, "H": Vector3(S.x, 6.98, S.z), "q": o0, "gr": 1.0, "a": S, "p": 9.0, "r": -side * 4.0}, {"t": HOOP_GO - 0.04, "H": Vector3(S.x, 6.92, S.z), "q": o0, "gr": 1.0, "a": S, "p": 10.0, "r": -side * 5.0, "stop": true}, {"t": HOOP_GO + 0.16, "H": Vector3(S.x, 7.46, S.z), "q": o1, "gr": 1.0, "a": S, "p": -3.0, "r": side * 2.0, "fast": true}, {"t": HOOP_END - 0.25, "H": Vector3(S.x, 7.60, S.z), "q": o2, "gr": 1.0, "a": S, "p": -8.0, "r": side * 2.0}, {"t": HOOP_BACK, "H": Vector3(S.x, 7.56, S.z), "q": o2, "gr": 1.0, "a": S, "p": -7.0}, {"t": CAGE_END, "H": Vector3(S.x, 7.60, S.z), "q": "idle", "gr": 1.0, "a": S}, {"t": CAGE_END + 0.1, "H": Vector3(S.x, 7.60, S.z), "q": "idle", "gr": 1.0, "a": S}]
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
var dimmed := false; var hands := 0.0      # hands: 両手を床につく強さ
func last_stand() -> void:
    job += 1; await c.ticked; var S: Vector3 = hipw(); if sweep != null: sweep.clear()
    var E := Vector3(clampf(S.x, -5.0, 5.0), 0, clampf(S.z, -4.8, 5.0)); var F := Vector3(sin(g.yaw), 0, cos(g.yaw)); var R := Vector3(F.z, 0, -F.x)
    var spot := func(d: Vector3, r: float) -> bool: var p := E + d * r; return absf(p.x) < 7.0 and p.z > -8.4 and p.z < 11.0
    var D := F; for a in [38.0, -38.0, 62.0, -62.0, 90.0, -90.0, 125.0, -125.0, 180.0]: var q := F.rotated(Vector3.UP, deg_to_rad(a)); if spot.call(q, 6.4): D = q; break
    var D2 := F; for a in [14.0, -14.0, 32.0, -32.0, 55.0, -55.0, 80.0, -80.0]: var q := F.rotated(Vector3.UP, deg_to_rad(a)); if spot.call(q, 4.6): D2 = q; break
    # セラは、2つのカメラのどちらにも体と重ならない所へ
    var cams := [E + D * 6.6, E + D2.rotated(Vector3.UP, 0.55) * 4.9, E + D2 * 4.7]; var me_ := Vector3(0, 5, -5.0); var best := -INF
    for i in 32:
        var p := E + Vector3(sin(i * TAU / 16.0), 0, cos(i * TAU / 16.0)) * (3.5 if i < 16 else 4.8)
        if absf(p.x) > 5.7 or p.z < -6.2 or p.z > 7.4: continue
        var low := PI; for q in cams: var u: Vector3 = (E - q); var w: Vector3 = p - q; low = minf(low, absf(Vector2(u.x, u.z).angle_to(Vector2(w.x, w.z))))
        if low > best: best = low; me_ = Vector3(p.x, 5, p.z)
    c.stand("core", me_); scatter(E, me_); g.s.merge({"wall": 0.0, "bloom": 0.0, "spin": 0.0, "lean": 0.0, "glide": 0.0, "rear": 0.0, "gap": 0.22, "one": 0.0}, true); g.front_on = false
    # 背骨がはね飛び、体がのけぞる
    c.film(func(t): var q := D.rotated(Vector3.UP, 0.10 * t); return [b.W(E + q * (6.6 - 0.25 * t) + Vector3(0, 7.2, 0)), b.W(E + Vector3(0, 8.7 - 0.5 * smoothstep(1.0, 1.6, t), 0)), 62.0], 99.0)
    g.cut_spine(Vector3(1.6, 7.0, 13.0)); boom(g.hub_at(), 1.35, 1.1); fx.shards(g.hub_at(), 26, 0.4, 10.0); fx.spark(g.hub_at(), Vector3(0, 3, 0), 60, 13.0); fx.leak(func(): return g.hub_at(), func(): return Vector3(0.3, 0.6, 1.0), 2.6, 0.8); g.s.taut = 0.0; g.tw("hub", 0.0, 0.2); g.tw("burn", 0.22, 0.5); g.tw("power", 0.35, 0.9); c.snd("break", 1.0)
    var g0 := 1.0 if S.y < 8.4 else 0.0; var build := func(_P: Vector3) -> Array: return [{"t": 0.0, "H": S, "q": "idle", "gr": g0, "a": S}, {"t": 0.24, "H": S.lerp(E + Vector3(0, 7.4, 0), 0.35) + Vector3(0, -0.35, 0), "q": "s2", "gr": g0, "a": S, "p": 14.0}, {"t": 0.62, "H": E + Vector3(0, 8.02, 0) - F * 0.15, "q": "ro", "gr": 1.0, "p": -12.0}, {"t": 1.12, "H": E + Vector3(0, 8.06, 0) - F * 0.2, "q": "ro", "gr": 1.0, "p": -15.0, "stop": true}, {"t": 1.50, "H": E + Vector3(0, 7.10, 0) + F * 0.25, "q": "b3", "gr": 1.0, "p": 17.0}, {"t": 1.58, "H": E + Vector3(0, 7.06, 0) + F * 0.25, "q": "b3", "gr": 1.0, "p": 17.0}]
    tempo = 1.0; await fly(build, 0.0, [[0.60, func(): c.snd("creak", 1.0)], [1.02, func(): fx.spark(g.chest_at(), Vector3(0, 1, 0) - F * 2.0, 20, 6.0); c.snd("pop", 1.0)]], [], true)
    g.tw("kneel", 1.0, 0.24, "in"); g.tw("crouch", 0.0, 0.24); g.tw("rig", 0.0, 0.2); g.s.life = 0.0; g.pose("knelt", 9.0); later(0.20, func(): stomp(0.9); c.snd("slam", 1.0); fx.dust(b.W(E + Vector3(0, 5, 0)), 2.4, 14)); dimmed = true
    await c.wait(1.0)
    # 前へ折れて、両手をつく
    c.film(func(t): return [b.W(E + D2.rotated(Vector3.UP, 0.55) * (4.9 - 0.12 * t) + Vector3(0, 6.1, 0)), b.W(E + F * 0.9 + Vector3(0, 6.75, 0)), 58.0], 99.0)
    prop(); g.pose("hands", 6.5); g.tw("lean", 16.0, 0.42, "in"); g.tw("crouch", 0.30, 0.42, "in"); hands = 0.0; reach_down(0.42); await c.wait(0.42); stomp(1.0); c.snd("slam", 1.0); c.snd("clank", 0.8); fx.dust(b.W(E + F * 1.8 + Vector3(0, 5, 0)), 1.8, 12); g.kick(Vector3(60, 0, 0)); await c.wait(0.95)
    # 顔だけが、ゆっくり上がる
    c.film(func(t): return [b.W(E + D2 * (4.7 - 0.22 * t) + Vector3(0, 5.75 + 0.05 * t, 0)), b.W(E + F * 1.35 + Vector3(0, 7.0 - 0.30 * smoothstep(1.5, 2.3, t), 0)), 46.0], 99.0)
    g.pose("look", 1.9); g.tw("lean", 10.0, 1.1); c.snd("creak", 1.0); await c.wait(1.65); g.pose("slump", 3.4); g.tw("lean", 20.0, 0.6, "in"); g.tw("crouch", 0.52, 0.6, "in"); c.snd("steam", 0.9); await c.wait(0.95)
## 手が、体の動きに関わらず床の同じ場所に残る
func reach_down(sec: float) -> void:
    while hands < 1.0 and not c.over: hands = minf(1.0, hands + c.DT / sec); await c.ticked
var propped := false
func prop() -> void:
    if propped: return
    propped = true; c.ticked.connect(func():
        if g == null or not is_instance_valid(g) or hands <= 0.0: return
        for sd in ["L", "R"]:
            var sx := 1.0 if sd == "L" else -1.0; var p := Vector3(0.98 * sx, 0.40, 2.30 + 0.12 * sx); var q: Dictionary = g.reach(sd, p, Vector3(0.7 * sx, 0.6, -0.8)); var f := smoothstep(0.0, 1.0, hands)
            for k in q: if g.ang.has(k): g.ang[k] = (g.ang[k] as Vector3).lerp(q[k], f); g.goal[k] = g.ang[k])
## 消えかけた光。ゆっくり脈打つ
func ember() -> void:
    if g == null or not is_instance_valid(g): return
    var v := 0.30 + 0.16 * pow(0.5 + 0.5 * sin(c.T * 2.6), 3.0); if fmod(c.T, 3.1) < 0.16: v *= 0.35
    for k in ["power", "chest", "visor"]: g.tws.erase(k); g.s[k] = lerpf(g.s[k], v, 1.0 - exp(-9.0 * c.DT))
## 盾は、体に載らずに床へ散らばる。落ちて跳ね、縁で回りながら倒れる。床に刺さった物は、そのまま残る
func scatter(E: Vector3, me_: Vector3) -> void:
    var used: Array = []; for i in stuck_at: if g.loose.has(i): used.append(Vector2(stuck_at[i].origin.x, stuck_at[i].origin.z))
    var from := []; for i in 6: from.append(g.loose[i] if g.loose.has(i) else g.slot(i))
    for i in 6:
        if stuck_at.has(i) and g.loose.has(i): continue
        var a: Transform3D = from[i]; g.let_go(i, a); var best := Vector2(6.3, 0.0); var sc := INF
        for p in SPOTS:
            var d := Vector2(a.origin.x, a.origin.z).distance_to(p); if Vector2(E.x, E.z).distance_to(p) < 2.9 or Vector2(me_.x, me_.z).distance_to(p) < 1.7 or used.any(func(u): return p.distance_to(u) < 2.3): d += 50.0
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
    await c.wait(0.75); g.tw("chest", 0.0, 0.6, "out"); await c.wait(0.35); g.tw("visor", 0.10, 0.07); await c.wait(0.10); g.tw("visor", 0.70, 0.05); await c.wait(0.16); g.tw("visor", 0.0, 0.7, "out"); g.tw("power", 0.0, 0.7, "out"); b.tw("lamp", 0.01, 0.8, "out"); c.redden(2.0); c.snd("steam", 0.6); g.pose("off", 2.6); g.tw("lean", 25.0, 0.8, "in"); later(0.55, func(): c.snd("clank", 0.9)); await c.wait(1.45)
## 外から: 内側からの爆発が連なって、機体が崩れる
func collapse() -> void:
    c.siren_off(); c.warden = null; g.get_parent().queue_free(); c.room = AABB(); indoors(false); b.near(0); c.show_ui = false; c.title = ""; c.title_no = ""; c.hint = ""
    var M: Transform3D = b.transform      # カメラは地面に置く。機体の傾きがそのまま見える
    c.film(func(t): var q: float = smoothstep(0.2, 4.4, t); var a: float = lerpf(1.2, 0.62, q); var r: float = lerpf(58.0, 92.0, q); return [M * Vector3(sin(a) * r + 4.0, lerpf(48.0, 62.0, q), cos(a) * r - 10.0 * (1.0 - q)), M * Vector3(lerpf(1.0, 4.0, q), lerpf(24.0, 12.0, q), lerpf(-8.0, 6.0, q)), 60.0], 99.0)
    var pts := [Vector3(0, 30, -26), Vector3(12, 17, 14), Vector3(-10, 14, 24), Vector3(4, 29, 24), Vector3(10, 24, -6), Vector3(-8, 24, -18), Vector3(16, 13, -24), Vector3(0, 28, 6), Vector3(0, 14, 40)]
    b.tw("sway", 0.0, 0.3); b.tw("watch", 0.0, 0.3); smoulder([Vector3(0, 31, -26), Vector3(15, 24, 2), Vector3(-6, 30, 18), Vector3(13, 24, 20), Vector3(19, 17, -16), Vector3(20, 12, 30), Vector3(5, 31, 30)])
    for i in pts.size():      # 小さな火が走り、だんだん大きくなって、最後に機体が折れて沈む
        var s := 4.5 + 0.75 * i; boom(b.W(pts[i]), s, 0.6 + 0.06 * i); fx.steam(b.W(pts[i]), Vector3(0, 9, 0), 2.6); if i % 2 == 0: boom(b.W(pts[(i + 4) % pts.size()] + Vector3(3, 1, -3)), s * 0.55, 0.4)
        if i == 2: b.tw("gunpitch", 16.0, 1.1, "bounce"); c.snd("creak", 1.0)
        if i == 4: b.tw("t1pitch", 14.0, 1.0, "bounce"); b.tw("t0pitch", 13.0, 1.2, "bounce")
        if i == 5: b.tw("tilt", 1.4, 0.9, "in"); c.snd("creak", 1.0)
        await c.wait(0.36 - 0.02 * i)
    b.shared.set_shader_parameter("burn", 0.28); b.tw("tilt", 6.0, 0.95, "bounce"); await c.wait(0.42); b.s.shake = 1.5; c.snd("slam", 1.0); c.snd("boom", 1.0); for q in [Vector3(26, 0, -30), Vector3(26, 0, 0), Vector3(26, 0, 30), Vector3(10, 0, 46)]: fx.dust(b.W(q), 7.0, 16)
    c.big = ""; await c.wait(2.4)
    for i in 40: c.fade = (i + 1) / 40.0; await c.ticked
## 崩れた機体から、煙が立ちのぼり続ける
func smoulder(pts: Array) -> void:
    var t := 0.0; var n := 0
    while not c.over and is_instance_valid(b):
        t += c.DT
        if t > n * 0.075: var q: Vector3 = pts[(n * 5) % pts.size()]; n += 1; if t > 0.36 * ((n * 5) % pts.size()): fx.add_puff(b.W(q) + fx.soft3(1.4), Vector3(1.2, 7.5, 0.6), 2.0 + 0.8 * (n % 3), 2.8, Color(0.10, 0.095, 0.09), false, 2.6); if n % 4 == 0: fx.add_puff(b.W(q) + fx.soft3(1.2), Vector3(0.2, 3.0, 0.0), 1.5, 0.5, Color.WHITE, true, 0.7)
        await c.ticked
