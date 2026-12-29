extends Control
## 文字を使わない案内。上の段に「次にすること」の絵、的の上に剣、最初の2回の跳び移りだけ、指の動きの絵を出す
const INK := Color("eaf7ff"); const EDGE := Color(0.05, 0.10, 0.14, 0.85); const CY := Color("73e6ff"); const HOT := Color("ffc861")
const LEARNED := "mega_flicks"      # はじいて跳んだ回数。2回できたら、指の絵は出さない
var d: Node; var t := 0.0; var hit_t := 9.0; var foe_was := ""; var hp_was := 1.0; var fa := 0.0; var fdir := Vector2.UP
func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_preset(Control.PRESET_FULL_RECT)
func _process(dt: float) -> void:
    t += dt; if d == null: return
    var hp: float = d.foes[d.foe].hp if d.foe != "" else 0.0; hit_t += dt
    if d.foe != foe_was: foe_was = d.foe; hit_t = 9.0
    elif hp < hp_was: hit_t = 0.0
    hp_was = hp
    var on: bool = flicks() < 2 and d.live and not d.over and not d.quiet() and not d.near.is_empty() and d.leap.is_empty()
    fa = move_toward(fa, 1.0 if on else 0.0, dt * 5.0)
    if on:
        var up: Vector3 = Vector3.UP * d.world.position.y; var f: Dictionary = d.near; var a: Vector2 = d.cam.unproject_position(d.W() + up); var b: Vector2 = d.cam.unproject_position(d.map.skin(f.spot.to) * (f.land as Vector3) + up)
        if a.distance_to(b) > 4.0: fdir = fdir.lerp((b - a).normalized(), 1.0 - exp(-10.0 * dt)).normalized()
    queue_redraw()
static func flicks() -> int: return int(Engine.get_meta(LEARNED, 0))
static func flicked() -> void: Engine.set_meta(LEARNED, flicks() + 1)

## ガーディアンと戦っている間は、絵も印も出さない。技は、体の動き、光、音だけで読む
func duel() -> bool: return d.surf == "core" and d.foes.has("warden") and d.foes.warden.hp > 0.0
func _draw() -> void:
    if d == null or not d.live or d.over or duel(): return
    var vs := get_viewport_rect().size; var w := vs.x; var h := vs.y
    # 次にすること
    var a := clampf(d.hint_t * 2.0, 0.0, 1.0); var q: PackedStringArray = String(d.hint).split(",", false)
    if a > 0.01 and d.shot_w < 0.9:
        var n := q.size(); var x := w * 0.5 - (n - 1) * 52.0
        for i in n:
            var p := Vector2(x + i * 104.0, 268.0); draw_circle(p, 42.0, Color(EDGE, 0.55 * a), true, -1.0, true); draw_arc(p, 42.0, 0, TAU, 48, Color(CY, 0.65 * a), 2.5, true); glyph(q[i], p, 1.0, a)
            if i + 1 < n: chev(p + Vector2(52, 0), Vector2.RIGHT, 7.0, Color(INK, 0.8 * a), 3.0)
    # 斬れる的の上の剣
    if d.foe != "" and not d.quiet() and d.can_reach() and d.shot_w < 0.5 and hit_t > 1.2:
        var z: Vector3 = d.lock.call() + Vector3.UP * d.world.position.y
        if not d.cam.is_position_behind(z):
            var p: Vector2 = d.cam.unproject_position(z); p = p.clamp(Vector2(70, 390), Vector2(w - 70, h - 330)) + Vector2(0, -84.0 + 6.0 * sin(t * 6.0)); var k := 1.0 + 0.10 * maxf(0.0, sin(t * 6.0))
            draw_circle(p, 34.0 * k, Color(EDGE, 0.75), true, -1.0, true); draw_arc(p, 34.0 * k, 0, TAU, 40, HOT, 3.0, true); sword(p, k, HOT, 1.0); chev(p + Vector2(0, 47.0 * k), Vector2.DOWN, 9.0, HOT, 4.0)
    # 行く場所
    if d.go_at != Vector3.INF and not d.quiet():
        var z: Vector3 = d.go_at + Vector3.UP * d.world.position.y
        if not d.cam.is_position_behind(z):
            var p: Vector2 = d.cam.unproject_position(z) + Vector2(0, -24.0 - 10.0 * absf(sin(t * 4.0)))
            for i in 2: chev(p - Vector2(0, 20.0 * i), Vector2.DOWN, 17.0, Color(CY, 1.0 - 0.4 * i), 7.0)
    if fa > 0.01: swipe(Vector2(w * 0.5, h * 0.76), fdir, 190.0, fa)

## 指が触れて、すばやくはじいて、離れる。1.3秒でくり返す
func swipe(c: Vector2, dir: Vector2, len_: float, a: float, s := 1.0) -> void:
    var f := fmod(t, 1.3) / 1.3; var go := smoothstep(0.30, 0.52, f); go = go * go * (3.0 - 2.0 * go); var show_ := smoothstep(0.0, 0.12, f) * (1.0 - smoothstep(0.66, 0.84, f)); var o := c - dir * len_ * 0.5; var p := o + dir * len_ * go
    for i in 3: var g := smoothstep(0.34 + 0.07 * i, 0.44 + 0.07 * i, f) * (1.0 - smoothstep(0.78, 0.98, f)); chev(o + dir * len_ * (0.45 + 0.33 * i), dir, 20.0 * s, Color(CY, a * g), 8.0 * s)
    if go > 0.02: var tail := o + dir * len_ * maxf(0.0, go - 0.55); draw_line(tail, p, Color(CY, 0.45 * a * show_), 22.0 * s, true)
    var press := smoothstep(0.10, 0.26, f) * (1.0 - smoothstep(0.52, 0.62, f)); if press > 0.0: draw_arc(p, (20.0 + 14.0 * press) * s, 0, TAU, 32, Color(CY, a * press), 4.0 * s, true)
    hand(p + Vector2(4, 8) * (1.0 - press) * s, 1.0 * s, a * show_)
## 人さし指を立てた手。p は指先
func hand(p: Vector2, s: float, a: float) -> void:
    for q in [[EDGE, 5.0], [INK, 0.0]]:
        var c := Color(q[0], a * (0.95 if q[1] == 0.0 else 0.8)); var e: float = q[1]
        var r := func(x0: Vector2, x1: Vector2, wd: float) -> void: draw_line(p + x0 * s, p + x1 * s, c, (wd + e * 2.0) * s, true); draw_circle(p + x0 * s, (wd * 0.5 + e) * s, c, true, -1.0, true); draw_circle(p + x1 * s, (wd * 0.5 + e) * s, c, true, -1.0, true)
        r.call(Vector2(3, 10), Vector2(16, 62), 19.0); r.call(Vector2(30, 48), Vector2(34, 66), 18.0); r.call(Vector2(46, 48), Vector2(48, 66), 17.0); r.call(Vector2(60, 52), Vector2(60, 68), 15.0); r.call(Vector2(2, 66), Vector2(20, 88), 16.0); r.call(Vector2(28, 80), Vector2(48, 80), 42.0)
func chev(p: Vector2, u: Vector2, s: float, c: Color, wd: float) -> void:
    var r := u.orthogonal(); var l := PackedVector2Array([p - u * s * 0.5 + r * s, p + u * s * 0.5, p - u * s * 0.5 - r * s]); draw_polyline(l, Color(EDGE, c.a * 0.7), wd + 4.0, true); draw_polyline(l, c, wd, true)
func sword(p: Vector2, s: float, c: Color, a: float) -> void:
    c.a *= a; var u := Vector2(0.68, -0.73); var r := u.orthogonal(); var g := p - u * 9.0 * s
    draw_colored_polygon(PackedVector2Array([g + r * 4.5 * s, g - r * 4.5 * s, p + u * 17.0 * s - r * 4.0 * s, p + u * 25.0 * s, p + u * 17.0 * s + r * 4.0 * s]), c); draw_line(g + r * 11.0 * s, g - r * 11.0 * s, c, 5.0 * s, true); draw_line(g, g - u * 14.0 * s, c, 5.5 * s, true)
func glyph(k: String, p: Vector2, s: float, a: float) -> void:
    var c := Color(INK, a); var b := fmod(t, 1.0)
    match k:
        "slash": sword(p, s, HOT, a); draw_arc(p, 29.0, -0.5, 0.7, 16, Color(HOT, a * (1.0 - b)), 4.0, true)
        "flick": swipe(p + Vector2(-8, -4), Vector2.UP, 38.0, a, 0.40)
        "run": hand(p + Vector2(-10, -14) + Vector2(0, -4) * sin(t * 4.0), 0.45, a); chev(p + Vector2(18, -20 - 5.0 * b), Vector2.UP, 9.0, Color(CY, a), 4.0)
        "side": body(p, 0.8, c); for x in [-1.0, 1.0]: chev(p + Vector2(x * (20.0 + 6.0 * b), 2), Vector2(x, 0), 9.0, Color(CY, a), 4.0)
        "back": body(p + Vector2(0, -10), 0.8, c); chev(p + Vector2(0, 21.0 + 6.0 * b), Vector2.DOWN, 10.0, Color(CY, a), 4.0)
        "around": body(p, 0.62, c); draw_arc(p, 25.0, 0.4, 0.4 + 4.2, 28, Color(CY, a), 4.0, true); var e := p + Vector2.from_angle(4.6) * 25.0; chev(e, Vector2.from_angle(4.6 + PI * 0.5), 8.0, Color(CY, a), 4.0)
        "away":      # 落ちてくる影から離れる
            var g := smoothstep(0.0, 0.7, b); draw_set_transform(p + Vector2(-9, 17), 0.0, Vector2(1.0, 0.42)); draw_circle(Vector2.ZERO, lerpf(12.0, 21.0, g), Color(0.02, 0.02, 0.04, a * lerpf(0.4, 0.95, g)), true, -1.0, true); draw_arc(Vector2.ZERO, lerpf(12.0, 21.0, g), 0, TAU, 32, Color(HOT, a), 3.0, true); draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
            chev(p + Vector2(-9, -20 + 14.0 * g), Vector2.DOWN, 9.0, Color(HOT, a), 4.0); body(p + Vector2(8.0 + 6.0 * g, -2), 0.62, c); chev(p + Vector2(25.0 + 4.0 * g, 0), Vector2.RIGHT, 7.0, Color(CY, a), 4.0)
        "wait": draw_arc(p, 22.0, 0, TAU, 32, Color(INK, a * 0.5), 4.0, true); draw_arc(p, 22.0, -PI * 0.5, -PI * 0.5 + TAU * b, 32, Color(HOT, a), 5.0, true); draw_line(p, p + Vector2(0, -12), c, 4.0, true); draw_line(p, p + Vector2(9, 4), c, 4.0, true)
        "noslash": shield(p, a); sword(p, 0.62, Color(HOT, 1), a); draw_line(p + Vector2(-20, -20), p + Vector2(20, 20), Color("ff5a5a", a), 5.0, true)
func body(p: Vector2, s: float, c: Color) -> void: draw_circle(p + Vector2(0, -14) * s, 7.0 * s, c, true, -1.0, true); draw_line(p + Vector2(0, -5) * s, p + Vector2(0, 7) * s, c, 13.0 * s, true); draw_line(p + Vector2(-3, 6) * s, p + Vector2(-6, 22) * s, c, 6.0 * s, true); draw_line(p + Vector2(3, 6) * s, p + Vector2(6, 22) * s, c, 6.0 * s, true)
func shield(p: Vector2, a: float) -> void: draw_colored_polygon(PackedVector2Array([p + Vector2(-19, -20), p + Vector2(19, -20), p + Vector2(17, 6), p + Vector2(0, 24), p + Vector2(-17, 6)]), Color("7d93a3", a))
