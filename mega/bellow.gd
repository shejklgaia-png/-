extends RefCounted
## 巨大な頭の咆哮と、痛がる芝居。どの場面の咆哮もここを通る。
## 拍は、沈む → ゆっくり起こす → 一瞬で開く → 首を振りながら吠え続ける → 閉じて余韻。手本は四足の飛竜(予備1.3秒・開く0.2秒)、
## 首の長い飛竜(真上で止まる)、人型の牙獣(右へ長く、左へ短く、また右へ長く首を振る)
## o: at=手首の休む場所, yaw=顔の左右, pitch=顔の上下, ok=続けてよいか, k=強さ, pre=ためる長さの倍率, hold=吠える長さ, m=動く幅, jaw=口の開き
static func fwd(y: float) -> Vector3: return Vector3(sin(deg_to_rad(y)), 0, cos(deg_to_rad(y)))
static func bellow(c: Node, b: Node3D, fx: Node3D, o: Dictionary) -> bool:
    var rig: RefCounted = b.rig; var ok: Callable = o.ok; var at: Callable = o.at; var yaw: Callable = o.yaw; var p0: float = o.get("pitch", 14.0); var k: float = o.get("k", 1.0); var pre: float = o.get("pre", 1.0); var hold: float = o.get("hold", 1.45); var m: float = o.get("m", 1.0); var open: float = o.get("jaw", 45.0); var dt: float = c.DT; var t := 0.0
    var tick: Callable = o.get("each", func(): pass); var j: int = rig.job; var go := func() -> bool: return rig.job == j and ok.call()
    b.tweens = b.tweens.filter(func(q): return q.k != "jaw"); var j0: float = b.s.jaw; var e0: float = o.get("eye", 0.0)
    # 1. あごを引いて、頭の重さごと沈む
    rig.rail = false; rig.f = 1.05; rig.z = 0.8; rig.idle = 0.2; var T1 := 0.46 * pre; c.snd("creak", 0.55)
    while t < T1:
        t += dt; var u := smoothstep(0.0, T1, t); var y: float = yaw.call(); rig.to = (at.call() as Vector3) + (Vector3(0, -1.5, 0) - fwd(y) * 1.5) * m * u; rig.turn(y, p0 + 13.0 * u); b.s.jaw = lerpf(j0, 3.0, u); tick.call(); await c.ticked; if not go.call(): return false
    # 2. 首がゆっくり起き上がる。力がたまるほど細かく震え、排気が濃くなる
    var T2 := 0.80 * pre; t = 0.0; rig.f = 0.95; rig.z = 0.9; c.snd("winch", 0.5); c.snd("charge", 0.5); smoke(c, b, fx, T2)
    while t < T2:
        t += dt; var u := smoothstep(0.0, T2, t); var y: float = yaw.call(); var sh := smoothstep(0.35, 1.0, t / T2); rig.to = (at.call() as Vector3) + (Vector3(0, lerpf(-1.5, 3.1, u), 0) - fwd(y) * lerpf(1.5, 2.3, u)) * m + Vector3(0.10 * sin(t * 61.0), 0.07 * sin(t * 77.0), 0) * sh; rig.turn(y, lerpf(p0 + 13.0, p0 - 26.0, u)); b.s.jaw = 3.0 + 5.0 * u + 1.2 * sin(t * 66.0) * sh; b.heat("eye", lerpf(e0, 1.0, u)); tick.call(); await c.ticked; if not go.call(): return false
    # 3. 頭を前へ突き出しながら、一瞬で開き切る。あごは止め具に当たって跳ね返る
    var y0: float = yaw.call(); b.heat("eye", 1.0); c.snd("roar", 1.0); b.s.shake = maxf(b.s.shake, 0.55 * k); rig.f = 2.1; rig.z = 0.58; breath(c, b, fx, k, hold, go); t = 0.0
    # 最初の咆哮だけ、引き上げから突き出しへ約6コマでつなぐ。合計の勢いと発声時刻は同じ。
    var first: bool = o.get("first", false)
    var from_pos: Vector3 = rig.to
    var from_pitch: float = rig.look.y
    var impulse := (fwd(y0) * 9.0 + Vector3.DOWN * 7.0) * m
    var sent := 0.0
    while t < 0.20:
        t += dt
        var u := 1.0 - pow(1.0 - clampf(t / 0.20, 0, 1), 2.4)
        var w := smoothstep(0.0, 0.1, t) if first else 1.0
        if w > sent:
            rig.kick(impulse * (w - sent), Vector3(0, 95.0 * (w - sent), 0))
            sent = w
        var goal := (at.call() as Vector3) + (fwd(y0) * 1.7 + Vector3(0, 0.6, 0)) * m
        rig.to = from_pos.lerp(goal, w) if first else goal
        rig.turn(y0, lerpf(from_pitch, p0 - 9.0, w))
        b.s.jaw = lerpf(8.0, open + 6.0, u)
        tick.call()
        await c.ticked
        if not go.call(): return false
    rig.rings.append({"t": 0.0, "k": 0.8 * k, "s": 1.0}); c.snd("clank", 0.6)
    # 4. 吠え続ける。右へ長く、左へ短く、また右へ長く。のどの震えが、あごと首に伝わる
    t = 0.0; rig.f = 1.15; rig.z = 0.62; rig.idle = 0.5
    while t < hold:
        t += dt; var x := t / hold; var w := (sin(PI * clampf(x / 0.42, 0, 1)) if x < 0.42 else (-0.8 * sin(PI * (x - 0.42) / 0.20) if x < 0.62 else 0.9 * sin(PI * (x - 0.62) / 0.38))); var y: float = yaw.call(); var fade := 1.0 - smoothstep(0.72, 1.0, x); var side := fwd(y + 90.0)
        rig.to = (at.call() as Vector3) + (fwd(y) * lerpf(0.6, 1.5, fade) + Vector3(0, 0.5 * absf(w) + 0.4 * fade, 0) + side * 0.95 * w) * m + Vector3(0.05 * sin(t * 83.0), 0.05 * sin(t * 71.0), 0) * fade; rig.turn(y + 9.0 * w, p0 - 9.0 * fade - 3.0 * absf(w), 3.0 * w); b.s.jaw = lerpf(open * 0.55, open, fade) + (6.0 * (1.0 - smoothstep(0.0, 0.12, t)) if first else 0.0) + (2.1 * sin(t * 43.0) + 1.1 * sin(t * 67.0)) * fade; b.s.shake = maxf(b.s.shake, 0.17 * k * fade); tick.call(); await c.ticked; if not go.call(): return false
    # 5. 息が切れて閉じる。頭は重さで一度下がってから、落ち着く
    t = 0.0; var j1: float = b.s.jaw; rig.f = 0.95; rig.z = 0.6; rig.idle = 0.8
    while t < 0.42: t += dt; var u := clampf(t / 0.42, 0, 1); var y: float = yaw.call(); rig.to = (at.call() as Vector3) + Vector3(0, -0.8 * sin(PI * u), 0) * m; rig.turn(y, p0 + 5.0 * sin(PI * u)); b.s.jaw = lerpf(j1, 9.0, u * u); tick.call(); await c.ticked; if not go.call(): return false
    rig.rings.append({"t": 0.0, "k": 0.45, "s": -1.0}); c.snd("clank", 0.5); return true
## 痛みで跳ねのき、頭を振って、うなだれてから戻る。away=逃げる向き(機体の座標)
static func agony(c: Node, b: Node3D, fx: Node3D, o: Dictionary) -> bool:
    var rig: RefCounted = b.rig; var ok: Callable = o.ok; var at: Callable = o.at; var yaw: Callable = o.yaw; var away: Vector3 = o.get("away", Vector3.UP); var k: float = o.get("k", 1.0); var sec: float = o.get("sec", 1.0); var dt: float = c.DT; var t := 0.0; var j: int = rig.job; var tick: Callable = o.get("each", func(): pass)
    var go := func() -> bool: return rig.job == j and ok.call()
    b.tweens = b.tweens.filter(func(q): return q.k != "jaw"); rig.rail = false; rig.f = 1.5; rig.z = 0.5; rig.idle = 0.2; rig.kick(away * 15.0 * k + Vector3(0, 9.0, 0) * k, Vector3(60.0 * signf(away.x + 0.001), -170.0, 0) * k); c.snd("roar", 1.0); c.snd("clank", 0.8); b.s.shake = maxf(b.s.shake, 0.6 * k); breath(c, b, fx, 0.7 * k, 0.5 * sec, go); var j0: float = b.s.jaw
    while t < sec:      # のけぞったまま、首を振って痛みを逃がす。振れは大きく始まり、だんだん重くなる
        t += dt; var x := t / sec; var w := sin(TAU * (2.4 * x - 0.55 * x * x)) * (1.0 - 0.75 * x); var y: float = yaw.call(); rig.to = (at.call() as Vector3) + away * 3.0 * k + Vector3(0, 3.2 * k * (1.0 - x * x), 0) + fwd(y + 90.0) * 1.5 * w; rig.turn(y + 19.0 * w, lerpf(-20.0, 6.0, x), 4.0 * w); b.s.jaw = lerpf(j0, lerpf(46.0, 20.0, x), minf(1.0, t / 0.14)) + 2.6 * sin(t * 47.0) * (1.0 - x); tick.call(); await c.ticked; if not go.call(): return false
    # 力が抜けて頭が落ち、途中で踏みとどまる
    t = 0.0; rig.f = 0.9; rig.z = 0.55; c.snd("creak", 0.8); var j1: float = b.s.jaw
    while t < 0.62: t += dt; var u := t / 0.62; var y: float = yaw.call(); rig.to = (at.call() as Vector3) + away * 1.6 * k + Vector3(0, -1.7 * sin(PI * minf(u * 1.25, 1.0)), 0); rig.turn(y, 6.0 + 20.0 * sin(PI * minf(u * 1.2, 1.0))); b.s.jaw = lerpf(j1, 11.0, u); tick.call(); await c.ticked; if not go.call(): return false
    return true
## ためる間の黒煙と、あごの軸の蒸気。だんだん濃くなる
static func smoke(c: Node, b: Node3D, fx: Node3D, sec: float) -> void:
    var t := 0.0; var n := 0
    while t < sec and is_instance_valid(b):
        t += c.DT; n += 1
        if n % 4 == 0:
            for q in [Vector3(2.08, 4.2, 1.9), Vector3(2.85, 4.4, 2.6)]:
                for sx in ([-b.face] if b.wrecked else [1.0, -1.0]): fx.add_puff(b.wat("head", Vector3(q.x * sx, q.y, q.z)), Vector3(0, 7.0, 0), lerpf(0.22, 0.48, t / sec), 0.55, Color("35302f"), false, 2.4)
        if n % 8 == 0: for sx in [1.0, -1.0]: fx.steam(b.wat("head", Vector3(3.7 * sx, -1.6, 2.6)), Vector3(3.0 * sx, 1.0, 0), 0.26)
        await c.ticked
## 吠える息。口から前へ熱い息が流れ、床のほこりが低く外へ押し流される。機体の板や継ぎ目からも、ほこりが落ちる
static func breath(c: Node, b: Node3D, fx: Node3D, k: float, sec: float, go: Callable) -> void:
    var t := 0.0; var n := 0
    while t < sec * 0.8 and go.call():
        t += c.DT; n += 1; var h: Transform3D = b.transform * b.xf("jaw"); var z := h.basis.z.normalized(); var x := h.basis.x.normalized(); var f := 1.0 - t / (sec * 0.8)
        var s := sin(n * 2.4); fx.trace.smoke(h * Vector3(2.0 * s, 0.7, 4.4), z * (19.0 + 8.0 * f) + x * s * 4.5 + Vector3(0, 1.0, 0), 0.40, 2.3, 0.50, 0.17 * k, Color(0.42, 0.39, 0.36))      # のどから押し出される熱い息
        if n % 5 == 0:
            var p: Vector3 = h * Vector3(0, 0, 9.0 + 5.0 * (1.0 - f)); var w: Vector3 = c.W(); if absf(p.y - w.y) < 6.0: var a := z * Vector3(1, 0, 1); p.y = w.y + 0.12; for sx in [-1.0, 1.0]: fx.trace.smoke(p + x * sx * (1.4 + 1.4 * sin(n)), a.normalized() * 11.0 + x * sx * 6.0 + Vector3(0, 0.5, 0), 0.40, 1.9, 0.85, 0.34 * k, Color(0.34, 0.29, 0.235))
        if n % 9 == 0: for q in [["arm", Vector3(0, -1.2, 5.0 + 9.0 * fposmod(n * 0.37, 1.0))], ["boom", Vector3(0, -1.4, 6.0 + 10.0 * fposmod(n * 0.61, 1.0))]]: fx.add_puff(b.wat(q[0], q[1]), Vector3(0, -5.0, 0), 0.28 * k + 0.1, 0.7, Color("8f8578"), false, 1.2)
        await c.ticked
