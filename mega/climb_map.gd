extends RefCounted
## 登り道の地図。歩ける面(凸多角形+平面)と、規定の跳び場所(踏み切り線 → 着地線)を持つ。座標はすべて場面の座標。
## はじいた時: 踏み切り線から DEPTH m 以内で、向きが着地点へ ANGLE 度以内なら跳ぶ。それ以外は普通のステップで、縁から先へは出ない。
const Pile = preload("res://mega/pile.gd")
const DEPTH := 3.0
const ANGLE := 50.0
const BODY := 0.45
var rest := Transform3D(Basis.from_euler(Vector3(deg_to_rad(1.25), 0, deg_to_rad(-1.35))), Vector3.ZERO)   # 傾き終わった機体
var S := {}; var spots: Array = []

static func xz(p: Vector3) -> Vector2: return Vector2(p.x, p.z)
static func _clip(poly: PackedVector2Array, p: Vector2, n: Vector2) -> PackedVector2Array:
    var o := PackedVector2Array()
    for i in poly.size():
        var a := poly[i]; var b := poly[(i + 1) % poly.size()]; var da := (a - p).dot(n); var db := (b - p).dot(n)
        if da >= 0.0: o.append(a)
        if (da >= 0.0) != (db >= 0.0): o.append(a.lerp(b, da / (da - db)))
    return o
func _surface(k: String, corners: Array, n: Vector3, o: Vector3, boss := true) -> void:
    var poly := PackedVector2Array(); for c in corners: poly.append(xz(c))
    S[k] = {"poly": poly, "n": n, "o": o, "boss": boss, "obst": []}
func _deck(k: String, y: float, x0: float, x1: float, z0: float, z1: float) -> void:
    _surface(k, [rest * Vector3(x0, y, z0), rest * Vector3(x1, y, z0), rest * Vector3(x1, y, z1), rest * Vector3(x0, y, z1)], rest.basis.y, rest * Vector3(x0, y, z0))
## 置いてある物。中心・横軸の向き・半分の寸法(体の半径を足して持つ)
func _block(k: String, c: Vector2, ax: Vector2, h: Vector2, id := "") -> void: S[k].obst.append({"c": c, "u": ax.normalized(), "h": h + Vector2(BODY, BODY), "id": id})
func unblock(k: String, id: String) -> void: S[k].obst = S[k].obst.filter(func(q): return q.get("id", "") != id)
func _spot(name_: String, from: String, to: String, a: Vector2, b: Vector2, la: Vector2, lb: Vector2, kind := "段差", h := -1.0, sec := -1.0) -> void:
    spots.append({"name": name_, "from": from, "to": to, "a": a, "b": b, "la": la, "lb": lb, "kind": kind, "h": h, "sec": sec, "on": true})

func build() -> void:
    S.clear(); spots.clear()
    var L := {}
    for k in ["A", "C", "E"]:
        var p := Pile.plane(k); var a := xz(p.a); var b := xz(p.b); var u := (b - a).normalized(); var x := xz(p.x).normalized(); var w := Pile.HALF - 0.25
        _surface(k, [p.a - p.x * w, p.a + p.x * w, p.b + p.x * w, p.b - p.x * w], p.n, p.a, false)
        L[k] = {"a": a, "b": b, "u": u, "x": x}
        S[k].poly = _clip(S[k].poly, b + u * 0.30, -u)
    S.E.poly = _clip(S.E.poly, L.C.b + L.C.u * 1.40, L.C.u)
    S.C.poly = _clip(S.C.poly, L.A.b + L.A.u * 1.40, L.A.u)
    var front := rest * Vector3(17.4, 9.5, 39.2)
    S.A.poly = _clip(S.A.poly, Vector2(front.x, front.z + 0.75), Vector2(0, 1))
    # 地面
    _surface("ground", [Vector3(12, 0, 46), Vector3(33, 0, 46), Vector3(33, 0, 67), Vector3(12, 0, 67)], Vector3.UP, Vector3.ZERO, false)
    var mid: Vector2 = (L.E.a + L.E.b) * 0.5
    _block("ground", mid, L.E.x, Vector2(4.0, L.E.a.distance_to(L.E.b) * 0.5 + 0.75)); _block("ground", Vector2(16.0, 48), Vector2(1, 0), Vector2(5.6, 5.2))
    for q in Pile.LOOSE:
        if q[0].y < 1.0 and q[0].z > 45.0: _block("ground", xz(q[0]), Vector2(cos(deg_to_rad(q[1].y)), -sin(deg_to_rad(q[1].y))), Vector2(3.9, 0.45))
    # 甲板
    _deck("deck1_f", 9.5, 13.9, 21.05, 22.15, 38.75); _deck("deck1_m", 9.5, 13.9, 21.05, -11.0, 16.65); _deck("deck2", 15.0, 11.5, 17.1, -9.2, -2.6)
    for q in [["deck1_f", 14.4, 34.5, 0.9, 1.3], ["deck1_f", 14.3, 31.6, 0.75, 0.75], ["deck1_f", 20.3, 33.5, 0.85, 0.95],  ["deck1_m", 14.2, 8.0, 0.8, 1.7], ["deck1_m", 14.2, 3.5, 0.75, 1.0], ["deck1_m", 20.3, -8.6, 0.9, 0.9]]:
        _block(q[0], xz(rest * Vector3(q[1], 9.5, q[2])), Vector2(1, 0), Vector2(q[3], q[4]))
    # 規定の跳び場所
    var E: Dictionary = L.E; var C: Dictionary = L.C; var A: Dictionary = L.A
    _spot("束1", "ground", "E", E.b + E.u * 1.25 - E.x * 3.5, E.b + E.u * 1.25 + E.x * 3.5, E.b - E.u * 0.9 - E.x * 2.9, E.b - E.u * 0.9 + E.x * 2.9)
    var side: Vector2 = E.b + E.x * 4.45
    _spot("束1横", "ground", "E", side - E.u * 0.2, side - E.u * 2.8, E.b + E.x * 2.7 - E.u * 0.4, E.b + E.x * 2.7 - E.u * 2.2)
    _spot("束2", "E", "C", C.b + C.u * 1.40 - C.x * 3.3, C.b + C.u * 1.40 + C.x * 3.3, C.b - C.u * 0.6 - C.x * 2.9, C.b - C.u * 0.6 + C.x * 2.9)
    _spot("束3", "C", "A", A.b + A.u * 1.40 - A.x * 3.3, A.b + A.u * 1.40 + A.x * 3.3, A.b - A.u * 0.6 - A.x * 2.9, A.b - A.u * 0.6 + A.x * 2.9)
    _spot("甲板へ", "A", "deck1_f", _d(14.4, 39.95), _d(21.0, 39.95), _d(14.6, 37.7), _d(20.8, 37.7))
    _spot("床の溝", "deck1_f", "deck1_m", _d(14.0, 22.15), _d(21.0, 22.15), _d(14.6, 16.0), _d(20.6, 16.0), "溝", 0.75)
    spot("床の溝").on = false
func _d(x: float, z: float) -> Vector2: return xz(rest * Vector3(x, 9.5, z))
func spot(n: String) -> Dictionary:
    for q in spots: if q.name == n: return q
    return {}

## 履帯が無傷の間は、地面に崩れた束が無く、履帯の正面まで近づける
# 左前の履板の左右端と先端。角は側面扱い。左奥は地上の範囲外まで塞ぐ。
const TRACK_LEFT := 13.16
const TRACK_RIGHT := 21.64
const TRACK_FRONT := 39.5
static func track_contact(p: Vector3) -> bool:
    return p.x > TRACK_LEFT and p.x < TRACK_RIGHT and absf(p.z - (TRACK_FRONT + BODY)) < 0.001

var pile_ground := {}
func whole(on_: bool) -> void:
    if on_: pile_ground = S.ground; _surface("ground", [Vector3(12, 0, 31.5), Vector3(33, 0, 31.5), Vector3(33, 0, 67), Vector3(12, 0, 67)], Vector3.UP, Vector3.ZERO, false); _block("ground", Vector2(16.4, 35.0), Vector2(1, 0), Vector2(TRACK_RIGHT - 16.4, TRACK_FRONT - 35.0))
    else: S.ground = pile_ground
## 砲が項垂れた後: 砲身・砲塔の屋根が歩ける面になる
func gun_down(b: Node3D) -> void:
    var g := func(p: Vector3) -> Vector3: return rest * b.at("mt_L1_b", p)
    var r := func(p: Vector3) -> Vector3: return rest * b.at("mt_L1", p)
    var n: Vector3 = (g.call(Vector3(0, 1, 6)) - g.call(Vector3(0, 0, 6))).normalized()
    _surface("barrel", [g.call(Vector3(-0.42, 0.97, 1.55)), g.call(Vector3(0.42, 0.97, 1.55)), g.call(Vector3(0.42, 0.97, 12.0)), g.call(Vector3(-0.42, 0.97, 12.0))], n, g.call(Vector3(0, 0.97, 6)))
    S.barrel["lip"] = [xz(g.call(Vector3(0, 1, 10.5))), xz(g.call(Vector3(0, 1, 12.4)) - g.call(Vector3(0, 1, 10.5))).normalized(), 0.22]
    var m: Vector3 = (r.call(Vector3(0, 1, 0)) - r.call(Vector3.ZERO)).normalized()
    _surface("roof", [r.call(Vector3(-1.45, 3.52, -1.35)), r.call(Vector3(0.42, 3.52, -1.35)), r.call(Vector3(0.42, 3.52, 0.95)), r.call(Vector3(-1.45, 3.52, 0.95))], m, r.call(Vector3(0, 3.52, 0)))
    var tip: Vector2 = xz(g.call(Vector3(0, 0, 12.5))); var u: Vector2 = (tip - xz(g.call(Vector3(0, 0, 6)))).normalized(); var x := Vector2(u.y, -u.x)      # x=砲身の左右(機体の外側が正)
    _spot("砲口", "deck1_m", "barrel", tip + u * 1.0 - x * 1.9, tip + u * 1.0 + x * 1.0, xz(g.call(Vector3(-0.2, 1, 11.2))), xz(g.call(Vector3(0.2, 1, 11.2))), "段差", 0.9)
    _spot("砲口横", "deck1_m", "barrel", tip - x * 1.95 + u * 0.4, tip - x * 1.95 - u * 2.6, xz(g.call(Vector3(-0.1, 1, 11.6))), xz(g.call(Vector3(-0.1, 1, 9.6))), "段差", 0.9)
    _spot("砲塔へ", "barrel", "roof", xz(g.call(Vector3(-0.42, 1, 1.55))), xz(g.call(Vector3(0.42, 1, 1.55))), xz(r.call(Vector3(-0.5, 3.5, 0.2))), xz(r.call(Vector3(-0.1, 3.5, 0.2))), "段差", 0.6)
    _spot("第2甲板へ", "roof", "deck2", xz(r.call(Vector3(-1.45, 3.5, 0.4))), xz(r.call(Vector3(-0.6, 3.5, -1.35))), xz(rest * Vector3(12.6, 15, -5.1)), xz(rest * Vector3(14.0, 15, -5.5)), "段差", 1.3)

func height(k: String, p: Vector2) -> float:
    var s: Dictionary = S[k]; var n: Vector3 = s.n; var o: Vector3 = s.o
    var y := o.y - (n.x * (p.x - o.x) + n.z * (p.y - o.z)) / n.y
    if s.has("lip"): y += s.lip[2] * smoothstep(-0.25, 0.1, (p - s.lip[0]).dot(s.lip[1]))
    return y
func slope(k: String) -> Vector2: var n: Vector3 = S[k].n; return Vector2(-n.x / n.y, -n.z / n.y)
func inside(k: String, p: Vector2) -> bool: return fit(k, p).distance_to(p) < 0.02
## 面の中へ収める。縁では止まり、縁に沿っては滑る。物は回り込む
func fit(k: String, p: Vector2, extra: Array = []) -> Vector2:
    var poly: PackedVector2Array = S[k].poly
    for it in 4:
        var q := p
        for o in S[k].obst + extra:
            var d: Vector2 = q - o.c; var v := Vector2(-o.u.y, o.u.x); var a := d.dot(o.u); var b := d.dot(v)
            if absf(a) < o.h.x and absf(b) < o.h.y:
                if o.h.x - absf(a) < o.h.y - absf(b): a = o.h.x * (1.0 if a >= 0 else -1.0)
                else: b = o.h.y * (1.0 if b >= 0 else -1.0)
                q = o.c + o.u * a + v * b
        if not Geometry2D.is_point_in_polygon(q, poly):
            var best := Vector2.ZERO; var bd := INF
            for i in poly.size():
                var c := Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()]); var e := c.distance_squared_to(q)
                if e < bd: bd = e; best = c
            q = best
        if q.distance_to(p) < 0.0005: return q
        p = q
    return p
## 今の場所から使える跳び場所。dir を渡せば向きも調べる。戻り値 {spot, land(Vector3), dist, off(度)} か空
func find(k: String, p: Vector2, dir := Vector2.ZERO, depth := DEPTH) -> Dictionary:
    var best := {}; var score := INF
    for q in spots:
        if q.from != k or not q.on: continue
        var ab: Vector2 = q.b - q.a; var t: float = (p - q.a).dot(ab) / ab.length_squared(); var e: Vector2 = q.a + ab * clampf(t, 0, 1); var dist: float = e.distance_to(p)
        if dist > depth: continue
        var l: Vector2 = fit(q.to, q.la.lerp(q.lb, clampf(t, 0.0, 1.0))); var off := 0.0
        if dir != Vector2.ZERO: off = rad_to_deg(absf(dir.angle_to(l - p))); if off > ANGLE: continue
        var sc := dist * 8.0 + off
        if sc < score: score = sc; best = {"spot": q, "land": Vector3(l.x, height(q.to, l), l.y), "dist": dist, "off": off, "edge": e}
    return best
## 跳ぶ弧。長さと高さは、距離と段の高さから決める
static func arc(a: Vector3, b: Vector3, h := -1.0) -> Dictionary:
    var rise := b.y - a.y
    if h < 0.0: h = 0.55 + 0.30 * maxf(rise, 0.0)
    return {"h": maxf(h, 0.30 * maxf(rise, 0.0) + 0.35), "sec": clampf(0.27 + 0.034 * a.distance_to(b), 0.36, 0.60)}
static func on_arc(a: Vector3, b: Vector3, h: float, f: float) -> Vector3:
    var p := a.lerp(b, f); p.y += h * 4.0 * f * (1.0 - f); return p

# ------------------------------------------------ 第2甲板から先
## 動く床は、面に部品の名と「元の場所」を持たせ、描く時に部品の今の動きを掛ける(面の座標そのものは動かさない)
var b: Node3D
const HOIST := Vector3(21.1, 15.28342, -27.28454)      # てんびんの皿が低い時の、つり台の場所
const FLOOR := [Vector2(-4.0, -7.2), Vector2(4.0, -7.2), Vector2(6.1, -5.2), Vector2(6.1, 8.8), Vector2(4.2, 11.0), Vector2(-4.2, 11.0), Vector2(-6.1, 8.8), Vector2(-6.1, -5.2)]
func carry(k: String) -> Transform3D: return b.xf(S[k].part) * Transform3D(Basis.IDENTITY, -(S[k].base as Vector3)) if S.has(k) and S[k].has("part") else Transform3D.IDENTITY
## 面の座標 → 場面の座標
func skin(k: String) -> Transform3D: return b.transform * carry(k) * rest.affine_inverse() if b != null and S.has(k) and S[k].boss else Transform3D.IDENTITY
func m2(x: float, y: float, z: float) -> Vector2: return xz(rest * Vector3(x, y, z))
func _flat(k: String, y: float, pts: Array) -> void:
    var q := []; for p in pts: q.append(rest * Vector3(p.x, y, p.y))
    _surface(k, q, rest.basis.y, rest * Vector3(pts[0].x, y, pts[0].y))
func _box(k: String, y: float, x: float, z: float, hx: float, hz: float, id := "") -> void: _block(k, m2(x, y, z), Vector2(1, 0), Vector2(hx, hz), id)
func _hop(name_: String, from: String, to: String, y0: float, a: Vector2, b_: Vector2, y1: float, la: Vector2, lb: Vector2, h: float, sec := -1.0, on := false) -> void:
    _spot(name_, from, to, m2(a.x, y0, a.y), m2(b_.x, y0, b_.y), m2(la.x, y1, la.y), m2(lb.x, y1, lb.y), "段差", h, sec); spots[-1].on = on
func belt(f: float) -> Vector3: return Vector3(b.conv.S[0], b.conv.S[1] + 0.25, b.conv.S[2]).lerp(Vector3(b.conv.E[0], b.conv.E[1] + 0.25, b.conv.E[2]), f)
func build_late(boss: Node3D) -> void:
    b = boss
    _deck("deck2", 15.0, 11.85, 17.25, -29.9, -2.6); _box("deck2", 15.0, 17.2, -10.75, 0.85, 0.95, "strut"); _box("deck2", 15.0, 14.55, -16.35, 12.0, 6.0, "strut");      # 支柱の錠に掛かった門が、通路の幅いっぱいをふさぐ。錠を壊すまで奥へは行けない。払いは、止められている間の分もまとめて進むので、手前の面だけが効くよう、奥へ厚く取る
    _box("deck2", 15.0, 17.0, -19.0, 1.0, 1.25)
    var o := []; for i in 10: o.append(Vector2(HOIST.x, HOIST.z) + Vector2.UP.rotated(TAU * i / 10.0) * 1.55)
    _flat("hoist", HOIST.y + 0.02, o); S.hoist["part"] = "crane_hook"; S.hoist["base"] = HOIST; _box("hoist", HOIST.y, HOIST.x, HOIST.z - 1.35, 0.35, 0.1)
    _deck("deck3", 22.5, 9.2, 15.0, -30.4, 15.0); for q in [[10.7, 4.2, 2.3, 2.7], [10.3, 13.9, 1.35, 1.9], [14.7, -15.5, 0.45, 0.4], [14.7, -29.0, 0.45, 0.4], [12.9, 7.5, 0.25, 0.4]]: _box("deck3", 22.5, q[0], q[1], q[2], q[3])
    var n: Vector3 = (belt(0.0) - belt(1.0)).cross(Vector3.RIGHT).normalized(); if n.y < 0.0: n = -n
    var c := []; for q in [[9.2, 0.03], [12.0, 0.03], [12.0, 0.965], [9.2, 0.965]]: var e := belt(q[1]); c.append(rest * Vector3(q[0], e.y, e.z))
    _surface("conv", c, rest.basis * n, rest * belt(0.0))
    bed_poly(-39.0, -13.4, -11.4, 11.4)
    _hop("台へ", "deck2", "hoist", 15.0, Vector2(17.25, -28.6), Vector2(17.25, -25.9), HOIST.y, Vector2(20.2, -27.9), Vector2(20.2, -26.7), 0.6)
    _hop("第3甲板へ", "hoist", "deck3", HOIST.y, Vector2(19.55, -28.0), Vector2(19.55, -26.4), 22.5, Vector2(14.2, -27.6), Vector2(14.2, -26.0), 0.7)
    _hop("コンベアへ", "deck3", "conv", 22.5, Vector2(9.7, 8.2), Vector2(11.7, 8.2), belt(0.09).y, Vector2(10.0, belt(0.09).z), Vector2(11.3, belt(0.09).z), 0.8)
    _hop("荷台へ", "conv", "bed", belt(0.96).y, Vector2(9.2, belt(0.96).z), Vector2(12.0, belt(0.96).z), 30.0, Vector2(7.9, -15.4), Vector2(10.2, -15.4), 1.3, 0.72, true)
    # 内部。棚は、模型の床板をそのまま使う
    _flat("sh0", 22.4, [Vector2(-3.4, -31.0), Vector2(3.3, -31.0), Vector2(3.3, -25.0), Vector2(-3.4, -25.0)]); _flat("sh1", 18.2, [Vector2(-4.4, -38.4), Vector2(-2.65, -38.4), Vector2(-2.65, -34.5), Vector2(-4.4, -34.5)]); _flat("sh2", 14.0, [Vector2(2.65, -38.4), Vector2(4.4, -38.4), Vector2(4.4, -34.7), Vector2(2.65, -34.7)]); _flat("sh3", 9.6, [Vector2(-4.4, -38.4), Vector2(-2.65, -38.4), Vector2(-2.65, -34.7), Vector2(-4.4, -34.7)])
    _flat("keel", 5.0, [Vector2(-4.4, -36.5), Vector2(4.4, -36.5), Vector2(4.4, -31.9), Vector2(1.6, -31.9), Vector2(1.6, -8.0), Vector2(-1.6, -8.0), Vector2(-1.6, -31.9), Vector2(-4.4, -31.9)]); _box("keel", 5.0, 3.0, -33.3, 0.55, 0.65); _box("keel", 5.0, -3.6, -33.9, 0.5, 0.3)
    _flat("core", 5.0, FLOOR)
    _hop("穴へ", "bed", "sh0", 30.0, Vector2(-3.0, -31.2), Vector2(2.0, -31.2), 22.4, Vector2(-1.6, -26.3), Vector2(-0.3, -26.3), 1.9, 0.92)
    _hop("棚1", "sh0", "sh1", 22.4, Vector2(-3.4, -31.0), Vector2(1.5, -31.0), 18.2, Vector2(-3.8, -35.6), Vector2(-3.0, -36.4), 0.9, 0.72, true); _hop("棚2", "sh1", "sh2", 18.2, Vector2(-2.65, -38.4), Vector2(-2.65, -34.5), 14.0, Vector2(3.3, -37.4), Vector2(3.3, -35.8), 0.9, 0.72, true)
    _hop("棚3", "sh2", "sh3", 14.0, Vector2(2.65, -38.4), Vector2(2.65, -34.7), 9.6, Vector2(-3.3, -37.4), Vector2(-3.3, -35.8), 0.9, 0.72, true); _hop("底へ", "sh3", "keel", 9.6, Vector2(-2.65, -38.4), Vector2(-2.65, -34.7), 5.0, Vector2(0.7, -36.0), Vector2(0.7, -34.6), 0.9, 0.70, true)
    # 崩れ落ちた本体。背中と肩に載った盾2枚が、核への足場になる
## 荷台で歩ける範囲。場面で変わる
## ガーディアンを倒した後: 奥の門が開き、短い通路の先の、核の部屋まで1枚の床になる
const HEART := Vector2(0, 27.0)
func open_heart() -> void:
    var q: Array = [Vector2(-4.0, -7.2), Vector2(4.0, -7.2), Vector2(6.1, -5.2), Vector2(6.1, 8.8), Vector2(4.2, 11.0), Vector2(1.5, 11.0), Vector2(1.5, 21.6)]
    for i in 13: var a := PI - 0.34 - (TAU - 0.68) * i / 12.0; q.append(HEART + Vector2(sin(a), cos(a)) * 5.2)
    q += [Vector2(-1.5, 21.6), Vector2(-1.5, 11.0), Vector2(-4.2, 11.0), Vector2(-6.1, 8.8), Vector2(-6.1, -5.2)]
    _flat("core", 5.0, q); _box("core", 5.0, 0.0, 27.0, 1.75, 1.75, "core")
func bed_poly(z0: float, z1: float, x0: float, x1: float) -> void:
    var old: Array = S.bed.obst if S.has("bed") else []; _deck("bed", 30.0, x0, x1, z0, z1); S.bed["part"] = "bed"; S.bed["base"] = b.rest["bed"].origin; S.bed.obst = old
