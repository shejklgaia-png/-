extends Node3D
## 核の部屋の作業クレーン。横の壁の腕2本と、天井の鉤2本。ガーディアンの体力が4割を切ると、重機がこれを振り回して戦いに割り込む。
## 床に輪は描かない。先に肩と先端の灯りがともり、警報と蒸気が出て、作業灯が「これから通る所」を床の上でなぞってから動く。
const SHOULDER := Vector3(8.55, 16.7, -0.45); const LEN := 9.0; const FLOOR := 5.0; const CEIL := 22.4; const HOOK := 4.0
const TELL := 1.25
var c: Node; var b: Node3D; var fx: Node3D; var show: Node; var arms: Array = []; var hooks: Array = []; var job := 0; var tempo := 1.0; var n_ := 0

func setup(c_: Node) -> void:
    c = c_; b = c.boss; fx = c.fx; show = c.show; (b.parts.in_core.get_parent() as Node3D).add_child(self)
    for i in 2:
        var sx := 1.0 if i == 0 else -1.0; var a := {"sx": sx, "o": SHOULDER * Vector3(sx, 1, 1), "busy": false, "open": 0.15, "power": 0.0, "pole": Vector3(0, 0.12, 1), "w": rest(sx), "d": Vector3(0, -0.25, -1).normalized()}
        a["perch"] = mk("in_perch"); a["a0"] = mk("in_arm0"); a["a1"] = mk("in_arm1"); a["claw"] = mk("in_claw", true); a["tal"] = range(3).map(func(_k): return mk("in_talon")); a.merge(lamp())
        a.perch.transform = Transform3D(Basis(Vector3.UP, 0.0 if sx > 0.0 else PI), a.o); arms.append(a); put(a)
    for i in 2:
        var h := {"busy": false, "hook": mk("in_hook", true), "power": 0.0}; h.merge(lamp()); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = b.parts.in_link.mesh; mm.instance_count = 20
        var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = b.mats.in_link; mi.custom_aabb = AABB(Vector3(-11, 0, -14), Vector3(22, 26, 34)); add_child(mi); h["links"] = mm; h["chain"] = mi; mi.visible = false; h.hook.visible = false; hooks.append(h)
    c.sun_map.cast(self)
func rest(sx: float) -> Vector3: return Vector3(sx * 7.75, 17.9, 1.5)
func mk(k: String, own_ := false) -> MeshInstance3D:
    var n := MeshInstance3D.new(); n.mesh = b.parts[k].mesh; n.material_override = b.mats[k].duplicate() if own_ else b.mats[k]; add_child(n); return n
## 作業灯の明かり: 床の丸い光と、灯りから伸びる筋
func lamp() -> Dictionary:
    var o := {}
    for k in ["pool", "ray"]:
        var n := MeshInstance3D.new(); var m := ShaderMaterial.new(); m.shader = load("res://mega/beam.gdshader"); m.set_shader_parameter("cone", 1.0 if k == "ray" else 0.0); m.render_priority = 3; n.material_override = m; n.set_meta("sera_no_view_edges", true); n.visible = false; add_child(n); o[k] = n
        if k == "pool": var p := PlaneMesh.new(); p.size = Vector2.ONE * 2.0; n.mesh = p
        else: var q := CylinderMesh.new(); q.top_radius = 0.16; q.bottom_radius = 1.0; q.height = 1.0; q.cap_top = false; q.cap_bottom = false; q.radial_segments = 20; q.rings = 0; n.mesh = q
    return o
## 灯りを、from から床の at へ当てる。r=床の光の半径, k=明るさ
func shine(q: Dictionary, from: Vector3, at: Vector3, r: float, k: float) -> void:
    for n in ["pool", "ray"]: q[n].visible = k > 0.01; (q[n].material_override as ShaderMaterial).set_shader_parameter("power", k)
    if k <= 0.01: return
    var y: float = FLOOR + (0.13 if Vector2(at.x, at.z - 2.0).length() < 4.35 else 0.03); var d := at - from; var u := Vector2(d.x, d.z); var sl := clampf(u.length() / maxf(absf(d.y), 0.5), 0.0, 1.4); q.pool.transform = Transform3D(Basis(Vector3.UP, atan2(u.x, u.y)).scaled_local(Vector3(r, 1, r * (1.0 + 0.45 * sl))), Vector3(at.x, y, at.z))
    var z := d.normalized(); var x := z.cross(Vector3.UP if absf(z.y) < 0.98 else Vector3.RIGHT).normalized(); q.ray.transform = Transform3D(Basis(x * r, -d, x.cross(-z).normalized() * r), from + d * 0.5)

# ---- 腕
## 肩から手首までを2本の腕で届かせる。ひじは pole の側へ張り出す
func put(a: Dictionary) -> void:
    var o: Vector3 = a.o; var d: Vector3 = a.w - o; var l := clampf(d.length(), 0.8, LEN * 2.0 - 0.05); var u := d.normalized(); a.w = o + u * l; var pp: Vector3 = (a.pole - u * u.dot(a.pole)); pp = pp.normalized() if pp.length() > 0.01 else Vector3.UP
    var e: Vector3 = o + u * l * 0.5 + pp * sqrt(maxf(0.0, LEN * LEN - l * l * 0.25)); a["e"] = e; var nx := pp.cross(u).normalized()
    a.a0.transform = Transform3D(frame((e - o).normalized(), nx), o); a.a1.transform = Transform3D(frame((a.w - e).normalized(), nx), e); var cb := frame((a.d as Vector3).normalized(), nx); a.claw.transform = Transform3D(cb, a.w)
    for i in 3: a.tal[i].transform = a.claw.transform * Transform3D(Basis(Vector3.BACK, TAU * i / 3.0), Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, -a.open), Vector3(0, 0.84, 0.46))
    (a.claw.material_override as ShaderMaterial).set_shader_parameter("power", a.power)
func frame(z: Vector3, x_: Vector3) -> Basis: var x := (x_ - z * z.dot(x_)); x = x.normalized() if x.length() > 0.02 else z.cross(Vector3.UP).normalized(); return Basis(x, z.cross(x), z)
func tip(a: Dictionary, l := 2.9) -> Vector3: return a.w + (a.d as Vector3).normalized() * l
## ひじを張り出す向き。天井の弁、横の壁、本体、カメラのどれからも、いちばん離れる向きを選ぶ
func pole_for(a: Dictionary, path: Array) -> Vector3:
    var best := Vector3.UP; var score := INF; var o: Vector3 = a.o; var iv: Transform3D = b.transform.affine_inverse(); var eye: Vector3 = iv * c.cpos; var gd: Vector3 = c.hip()
    for q in [Vector3(0, 1, 0), Vector3(0, 1, 0.8), Vector3(0, 1, -0.8), Vector3(a.sx, 1, 0), Vector3(a.sx, 0.6, 0.9), Vector3(a.sx, 0.6, -0.9), Vector3(a.sx * 0.4, 0.2, 1), Vector3(a.sx * 0.4, 0.2, -1), Vector3(a.sx * 1.0, 0, 0.2)]:
        var s := 0.0
        for w in path:
            var d: Vector3 = w - o; var l := clampf(d.length(), 0.8, LEN * 2.0 - 0.05); var u := d.normalized(); var pp: Vector3 = (q - u * u.dot(q)).normalized(); var e: Vector3 = o + u * l * 0.5 + pp * sqrt(maxf(0.0, LEN * LEN - l * l * 0.25))
            for f in [0.4, 0.75, 1.0, 1.3, 1.6]:
                var p: Vector3 = o.lerp(e, f) if f <= 1.0 else e.lerp(w, f - 1.0); s += maxf(0.0, absf(p.x) - (8.6 if p.y < 17.0 else 8.6 - (p.y - 17.0) * 0.8)) * 4.0 + maxf(0.0, p.y - 21.0) * 4.0
                if p.y > 10.5: s += maxf(0.0, 3.4 - Vector2(p.x, p.z - 2.0).length()) * 3.0
                s += maxf(0.0, 3.0 - p.distance_to(eye)) * 3.0 + maxf(0.0, 3.6 - p.distance_to(gd)) * 1.5
        if s < score: score = s; best = q
    return best
func alive(j: int, g: int) -> bool: return j == job and g == c.gen and not c.over
## 前ぶれ: 肩から蒸気が噴き、灯りが点滅し、警報が鳴る
func herald(p: Vector3, out: Vector3) -> void:
    c.snd("winch", 1.0); c.snd("steam", 0.8)
    for i in 2: fx.steam(b.W(p + Vector3(0, 0, 0.9 - 1.8 * i)), b.transform.basis * (out * 3.2 + Vector3(0, -0.6, 0)), 0.42)
func beep(t: float, dt: float) -> void: if fmod(t, 0.31) < dt: c.snd("alarm", 0.75)
func away(a: Dictionary, j: int, g: int) -> void:      # 元の場所へ畳む
    var w0: Vector3 = a.w; var d0: Vector3 = a.d; var p0: Vector3 = a.pole; var t := 0.0; var o0: float = a.open; c.snd("winch", 0.6)
    while t < 1.15:
        t += c.DT; var f := smoothstep(0.0, 1.0, t / 1.15); a.w = w0.lerp(rest(a.sx), f) + Vector3(0, 2.2 * sin(PI * f), 0); a.d = d0.slerp(Vector3(0, -0.25, -1).normalized(), f); a.pole = p0.lerp(Vector3(0, 0.12, 1), f); a.open = lerpf(o0, 0.15, f); a.power = 1.0 - f; put(a); shine(a, a.w, a.w, 1.0, 0.0); await c.ticked
        if not is_inside_tree() or c.over: return
    a.busy = false
## 横切り: 肩を軸に、爪が床すれすれを横切る。先に、作業灯がその道をなぞる
func swing(i: int, P: Vector3, tell := TELL) -> void:
    var a: Dictionary = arms[i]; if a.busy: return
    a.busy = true; var j := job; var g: int = c.gen; var o: Vector3 = a.o; var v := Vector2(P.x - o.x, P.z - o.z); var R := clampf(v.length(), 3.6, 14.4); var mid := atan2(v.x, v.y); var lim := []
    for s in [-1.0, 1.0]:      # 部屋の中に収まる所まで、左右へ広げる
        var k := 0.0
        while k < 1.25 and k * R < 9.0:
            var q := Vector2(o.x + sin(mid + s * (k + 0.05)) * R, o.z + cos(mid + s * (k + 0.05)) * R)
            if absf(q.x) > 7.4 or q.y < -7.6 or q.y > 9.0: break
            k += 0.05
        lim.append(mid + s * k)
    if randf() < 0.5: lim.reverse()
    if absf(lim[0] - mid) * R < 2.6: lim.reverse()      # 始まりが近すぎる側からは振らない
    var at := func(f: float) -> Vector3: var an := lerpf(lim[0], lim[1], f); return Vector3(o.x + sin(an) * R, FLOOR, o.z + cos(an) * R)
    var wr := func(f: float, lift: float) -> Array: var p: Vector3 = at.call(f); var u: Vector3 = (at.call(f + 0.02) - at.call(f - 0.02)).normalized(); var d: Vector3 = (Vector3.DOWN + u * 0.42 * (1.0 - lift) + (o - p) * Vector3(-0.03, 0, -0.03)).normalized(); return [p + Vector3(0, 0.30 + 2.6 * lift, 0) - d * 3.15, d]
    var pole := pole_for(a, [wr.call(0.0, 1.0)[0], wr.call(0.25, 0)[0], wr.call(0.5, 0)[0], wr.call(0.75, 0)[0], wr.call(1.0, 0.4)[0]]); var w0: Vector3 = a.w; var d0: Vector3 = a.d; var p0: Vector3 = a.pole; herald(o, Vector3(-a.sx, 0, 0)); var t := 0.0
    while t < tell:
        t += c.DT; var f := smoothstep(0.0, 0.62, t / tell); var z: Array = wr.call(0.0, 1.0 - 0.35 * smoothstep(0.7, 1.0, t / tell)); a.w = w0.lerp(z[0], f) + Vector3(0, 1.5 * sin(PI * f), 0); a.d = d0.slerp(z[1], f); a.pole = p0.lerp(pole, f); a.open = lerpf(0.15, 0.55, smoothstep(0.5, 0.9, t / tell)); a.power = 1.0 if fmod(t, 0.31) < 0.2 else 0.35; put(a); beep(t, c.DT)
        var s := smoothstep(0.30, 0.98, t / tell); shine(a, a.w, at.call(s), 1.55, 1.1 * smoothstep(0.22, 0.36, t / tell)); await c.ticked
        if not alive(j, g): shine(a, a.w, a.w, 1, 0); away(a, j, g); return
    t = 0.0; var hit := false; var sec := clampf(absf(lim[1] - lim[0]) * R / 19.0, 0.42, 0.80); c.snd("swing", 1.0); a.power = 1.0
    while t < sec:
        t += c.DT; var f := smoothstep(0.0, 1.0, minf(1.0, t / sec)); f = lerpf(f, t / sec, 0.5); var z: Array = wr.call(f, 0.65 * (1.0 - smoothstep(0.0, 0.16, f)) + 0.5 * smoothstep(0.9, 1.0, f)); a.w = z[0]; a.d = z[1]; put(a); var p: Vector3 = at.call(f); shine(a, a.w, p, 1.4, 0.8)
        if c.tick_n % 2 == 0: fx.spark(b.W(p + Vector3(0, 0.15, 0)), b.transform.basis * ((at.call(f + 0.02) - p).normalized() * 6.0 + Vector3.UP * 1.5), 5, 7.0); fx.dust(b.W(p), 0.7, 2)
        if not hit and flat(c.me(), p) < 1.75: hit = true; c.struck_by((at.call(f + 0.03) - at.call(f)).normalized(), 26.0)
        await c.ticked
        if not alive(j, g): break
    shine(a, a.w, a.w, 1, 0); away(a, j, g)
## 突き: 爪が斜め上から、灯りの当たった所へ突っ込んで床に食い込む
func stab(i: int, tell := TELL) -> void:
    var a: Dictionary = arms[i]; if a.busy: return
    a.busy = true; var j := job; var g: int = c.gen; var o: Vector3 = a.o; var P: Vector3 = c.me(); P.y = FLOOR; herald(o, Vector3(-a.sx, 0, 0)); var w0: Vector3 = a.w; var d0: Vector3 = a.d; var p0: Vector3 = a.pole; var t := 0.0
    var aim := func(p: Vector3) -> Vector3: var h := Vector3(p.x - o.x, 0, p.z - o.z).limit_length(6.0) * 0.10; return (h + Vector3.DOWN).normalized()
    var pole := pole_for(a, [P - aim.call(P) * 8.0, P - aim.call(P) * 5.5, P - aim.call(P) * 3.0])
    while t < tell:
        t += c.DT; if t < tell - 0.40: P = P.lerp(Vector3(clampf(c.me().x, -6.3, 6.3), FLOOR, clampf(c.me().z, -6.3, 7.0)), 1.0 - exp(-7.0 * c.DT))      # 0.4秒前に、狙いが止まる
        var f := smoothstep(0.0, 0.60, t / tell); var d: Vector3 = aim.call(P); var up := 7.6 + 0.7 * smoothstep(0.72, 1.0, t / tell); a.w = w0.lerp(P - d * up, f); a.d = d0.slerp(d, f); a.pole = p0.lerp(pole, f); a.open = lerpf(0.15, 0.72, smoothstep(0.3, 0.6, t / tell)) - 0.45 * smoothstep(0.75, 1.0, t / tell); a.power = 1.0 if fmod(t, 0.31) < 0.2 or t > tell - 0.4 else 0.35; put(a); beep(t, c.DT)
        shine(a, a.w, P, lerpf(2.1, 1.45, smoothstep(0.4, 1.0, t / tell)), 1.15 * smoothstep(0.15, 0.32, t / tell) * (1.35 if t > tell - 0.4 else 1.0)); await c.ticked
        if not alive(j, g): shine(a, a.w, a.w, 1, 0); away(a, j, g); return
    var D: Vector3 = aim.call(P); var a_: Vector3 = a.w; var z := P - D * 2.72; t = 0.0; c.snd("swing", 1.0)
    while t < 0.15: t += c.DT; a.w = a_.lerp(z, pow(clampf(t / 0.15, 0, 1), 1.8)); put(a); shine(a, a.w, P, 1.4, 1.2); await c.ticked
    shine(a, a.w, a.w, 1, 0); fx.slam(b.W(P), 1.6); fx.shards(b.W(P + Vector3(0, 0.3, 0)), 8, 0.26, 7.5); c.snd("slam", 1.0); c.snd("clank", 0.8); b.s.shake = maxf(b.s.shake, 0.45); if alive(j, g) and flat(c.me(), P) < 1.95: c.struck_by((c.me() - P) * Vector3(1, 0, 1), 30.0)
    t = 0.0
    while t < 0.62 and alive(j, g): t += c.DT; a.open = 0.27 + 0.05 * sin(t * 46.0) * exp(-t * 5.0); a.w = z + Vector3(0.05 * sin(t * 58.0), 0, 0) * exp(-t * 6.0); put(a); await c.ticked
    fx.shards(b.W(P), 4, 0.18, 4.0); away(a, j, g)

# ---- 天井の鉤
func chain(h: Dictionary, o: Vector3, l: float, dir: Vector3, spin: float) -> void:
    var n := int(ceil(l)); var y := -dir; var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized(); var ba := Basis(x, y, x.cross(y)); for i in 20: h.links.set_instance_transform(i, Transform3D(ba, o + dir * (l - n + i)) if i < n else Transform3D(Basis.from_scale(Vector3.ZERO), o))
    h.hook.transform = Transform3D(Basis(dir, spin) * ba, o + dir * l); h.hook.visible = true; h.chain.visible = true; (h.hook.material_override as ShaderMaterial).set_shader_parameter("power", h.power)
## 鉤: 天井から鎖で下り、端へ引かれて止まり、振り子で突っ込む。across=横切る, でなければ奥から手前へ
func hook(i: int, P: Vector3, across: bool, tell := TELL) -> void:
    var h: Dictionary = hooks[i]; if h.busy: return
    h.busy = true; var j := job; var g: int = c.gen; var o: Vector3; var ax: Vector3; var th := 0.50; var sg: float
    if across: o = Vector3(0, CEIL, clampf(P.z, -6.4, -1.6)); ax = Vector3.RIGHT; sg = -1.0 if P.x > 0.6 else (1.0 if P.x < -0.6 else (1.0 if randf() < 0.5 else -1.0))      # 遠い側の端から来る
    else: var x := clampf(absf(P.x), 5.3, 6.1); o = Vector3(signf(P.x) * x, lerpf(21.4, 20.6, (x - 5.3) / 0.8), clampf(P.z, -5.5, 0.5)); ax = Vector3.BACK; sg = 1.0; th = clampf(asin(clampf((12.6 - o.z) / (o.y - FLOOR), 0.0, 0.80)), 0.4, 0.86)
    var L: float = o.y - FLOOR - HOOK - 0.32; var dir := func(q: float) -> Vector3: return (Vector3.DOWN * cos(q) + ax * sin(q)).normalized()
    herald(o + Vector3(0, -2.0, 0), ax); c.snd("chain", 0.9); var t := 0.0; var lane := func(f: float) -> Vector3: return Vector3(o.x, FLOOR, o.z) + ax * sg * lerpf(sin(th) * (L + 2.6), -sin(th) * (L + 2.6), f)
    while t < tell:
        t += c.DT; var u := t / tell; h.power = 1.0 if fmod(t, 0.31) < 0.2 else 0.35; beep(t, c.DT)
        if across:      # 目の前へ下りてきて、横へ大きく引かれる。引かれた側から、振り子で戻ってくる
            var q: float = th * sg * (smoothstep(0.34, 0.86, u) + 0.07 * smoothstep(0.86, 1.0, u)); var ll := lerpf(0.6, L * 0.62, smoothstep(0.0, 0.34, u)) + L * 0.38 * smoothstep(0.40, 0.84, u); var d: Vector3 = dir.call(q); chain(h, o, ll, d, 0.0); var p: Vector3 = o + d * (ll + HOOK); shine(h, o + d * ll, Vector3(clampf(p.x, -6.8, 6.8), FLOOR, p.z), 1.5, 1.2 * smoothstep(0.14, 0.26, u))
        else:
            var q: float = th * sg * (smoothstep(0.05, 0.66, u) + 0.07 * smoothstep(0.74, 1.0, u)); chain(h, o, lerpf(0.6, L, smoothstep(0.0, 0.62, u)) + 0.10 * sin(t * 30.0) * exp(-absf(u - 0.64) * 24.0), dir.call(q), PI * 0.5)
            var p: Vector3 = lane.call(smoothstep(0.32, 0.98, u)); shine(h, o + dir.call(q) * L, Vector3(clampf(p.x, -6.6, 6.6), p.y, clampf(p.z, -7.4, 9.0)), 1.35, 1.1 * smoothstep(0.24, 0.38, u))
        await c.ticked
        if not alive(j, g): break
    t = 0.0; var hit := false; var sec := 1.10 if across else 1.25; var l := L; c.snd("swing", 1.0); c.snd("chain", 0.8); h.power = 1.0
    while t < sec and alive(j, g):
        t += c.DT; var f := t / sec; var q: float = th * 1.07 * sg * cos(PI * f); if not across and f > 0.56: l = maxf(1.0, l - 17.0 * c.DT)      # 手前へ抜けたら、カメラに当たる前に巻き上げる
        var d: Vector3 = dir.call(q); chain(h, o, l, d, 0.0 if across else PI * 0.5); var p: Vector3 = o + d * (l + HOOK - 1.1); shine(h, o + d * l, Vector3(p.x, FLOOR, p.z), 1.2, 0.9 * (1.0 - smoothstep(0.6, 0.9, f)))
        if absf(cos(PI * f)) < 0.35 and c.tick_n % 2 == 0: fx.spark(b.W(Vector3(p.x, FLOOR + 0.2, p.z)), b.transform.basis * (-ax * sg * 7.0 + Vector3.UP * 1.6), 5, 8.0); fx.dust(b.W(Vector3(p.x, FLOOR, p.z)), 0.7, 2)
        if not hit and p.y < FLOOR + 3.0 and flat(c.me(), p) < 1.5: hit = true; c.struck_by(-ax * sg, 28.0)
        await c.ticked
    var qe: float = -th * sg if alive(j, g) else 0.0; var l0 := l; t = 0.0; c.snd("winch", 0.7); shine(h, o, o, 1, 0)
    while t < 0.85: t += c.DT; h.power = 1.0 - t / 0.85; chain(h, o + Vector3(0, 6.5 * smoothstep(0.55, 1.0, t / 0.85), 0), lerpf(l0, 0.6, smoothstep(0.0, 0.8, t / 0.85)), dir.call(qe * (1.0 - smoothstep(0.0, 1.0, t / 0.85))), 0.0 if across else PI * 0.5); await c.ticked; if not is_inside_tree() or c.over: return
    h.hook.visible = false; h.chain.visible = false; h.busy = false
func flat(a: Vector3, z: Vector3) -> float: return Vector2(a.x - z.x, a.z - z.z).length()

# ---- どれを出すか
func busy() -> int: return arms.filter(func(a): return a.busy).size() + hooks.filter(func(h): return h.busy).size()
## いまのセラの場所に合う物を1つ選んで動かす。同じ種類は続けない
var was := ""
func strike(tell := TELL) -> void:
    var P: Vector3 = c.me(); var near_ := 0 if P.x > 0.0 else 1; var l := []
    for i in 2: if not arms[i].busy and flat(P, arms[i].o) > 4.2 and flat(P, arms[i].o) < 14.0: l.append(["swing", i])
    for i in [near_, 1 - near_]: if not arms[i].busy and flat(P, arms[i].o) < 12.5: l.append(["stab", i]); break
    var hk := 0 if not hooks[0].busy else (1 if not hooks[1].busy else -1)
    if hk >= 0 and P.z < -1.0: l.append(["across", hk])
    if hk >= 0 and absf(P.x) > 4.2 and P.z < 1.5: l.append(["lane", hk]); l.append(["lane", hk])
    var m := l.filter(func(q): return q[0] != was); if not m.is_empty(): l = m
    if l.is_empty(): return
    var q: Array = l[randi() % l.size()]; was = q[0]; n_ += 1; c.note("crane", q[0])
    match q[0]:
        "swing": swing(q[1], P, tell)
        "stab": stab(q[1], tell)
        "across": hook(q[1], P, true, tell)
        "lane": hook(q[1], P, false, tell)
## 全部止めて、畳む
func stop() -> void: job += 1
