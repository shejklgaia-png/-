extends RefCounted
## 武装のきまり。弾は必ず砲口から、砲身の軸の向きに出る。
##  - 射界(arcs.json): 向き5度ごとに、砲身がほかの部品に触れない上下の範囲。ここから外へは向かない
##  - 機体の形(部品ごとの当たり): 射線がふさがっていれば撃たない。弾は最初に当たった所で止まる
##  - ミサイルは筒の軸に沿って出て、通れる道だけを飛ぶ。通れる道が無ければ撃たない
## 座標はすべて機体の座標。角度は度。上下は下向きが正
var b: Node3D; var fx: Node3D; var arcs := {}; var st := {}; var log_ := []
const VARS := {"gun": ["gunyaw", "gunpitch"], "mt_L1": ["t1yaw", "t1pitch"], "mt_L0": ["t0yaw", "t0pitch"]}
const RATE := {"gun": 62.0, "mt": 80.0, "sg": 190.0}
var sp: RID; var ds: PhysicsDirectSpaceState3D; var body := {}; var who := {}; var at_ := {}; var shapes := []; var live := {}
const SOFT := ["root", "shoe", "shoe_d", "shoe_e", "shoe_h", "wheel_x", "beam_x", "dirt_x", "bent", "left_wheel_x", "left_beam_x", "left_shoe_h", "left_dirt_x", "mob_fly", "mob_rotor", "mob_run", "mob_leg", "cleat", "u_sleeve", "u_rod", "u_cable", "scrap0", "scrap1", "scrap2", "head_x", "eye_x", "horn_x", "eye", "mill", "crown", "deck1_torn", "loose", "kcore", "in_gear"]

func setup(boss: Node3D) -> void:
    b = boss; fx = boss.fx; fx.block = func(a: Vector3, e: Vector3, own: Array): var iv: Transform3D = b.transform.affine_inverse(); var h := ray(iv * a, iv * e, own); return null if h.is_empty() else b.W(h.p)
    var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://mega/arcs.json"))
    for k in raw: arcs[k] = raw[k]
    for k in raw:
        if not b.rest.has(k): continue      # 外した砲(第2甲板の1番)
        var e: Vector3 = b.rest[k].basis.get_euler(); st[k] = {"y": rad_to_deg(e.y), "p": -4.0, "wy": rad_to_deg(e.y), "wp": -4.0, "dir": 0.0, "on": true, "hold": 0, "rate": RATE.gun if k == "gun" else RATE.mt if k.begins_with("mt") else RATE.sg}
        if VARS.has(k): st[k].y = b.s[VARS[k][0]]; st[k].p = b.s[VARS[k][1]]; st[k].wy = st[k].y; st[k].wp = st[k].p
func solids() -> void:          # 機体の形。1度だけ作る
    if sp.is_valid(): return
    sp = PhysicsServer3D.space_create(); PhysicsServer3D.space_set_active(sp, true)
    for k in b.parts:
        if k in SOFT or k.begins_with("belt_") or not (b.parts[k] is MeshInstance3D) or b.parts[k].mesh == null: continue
        var sh: Shape3D = preload("res://mega/mega_kit.gd").hit(b.parts[k].mesh).create_trimesh_shape(); sh.backface_collision = true; shapes.append(sh)
        var r := PhysicsServer3D.body_create(); PhysicsServer3D.body_set_mode(r, PhysicsServer3D.BODY_MODE_KINEMATIC); PhysicsServer3D.body_add_shape(r, sh.get_rid()); PhysicsServer3D.body_set_state(r, PhysicsServer3D.BODY_STATE_TRANSFORM, b.xf(k)); PhysicsServer3D.body_set_space(r, sp)
        body[k] = r; who[r] = k; at_[k] = b.xf(k); live[k] = true
    ds = PhysicsServer3D.space_get_direct_state(sp)
## 毎コマ全部品を見るので、節と前の置き方を並びで控えておき、名前で引き直さない
var inner := []; var roll := []      # [節, 当たり, 名前, 前の置き方, 前に見えていたか, 右側の部品か]
func sync() -> void:            # 動いた部品だけ合わせる
    if not sp.is_valid(): return
    if roll.is_empty(): for k in body: roll.append([b.parts[k], body[k], k, at_[k], live[k], String(k).contains("__R")])
    var side: bool = b.hidden_side and not b.within; var top: Node = b.model
    if b.within and b.rest_n > 1 and b.rest_n % 12 != 0:      # 内部にいる間、外側は隠れていて当たりも切れている。中の部品と、まだ当たりが生きている物だけを毎コマ見る
        if inner.is_empty(): inner = roll.filter(func(q): return String(q[2]).begins_with("in_") or q[4] and q[0].get_parent() == b.parts.in_core.get_parent())      # 隠れた部品の子(首の先など)は、12コマに1度だけ合わせる
    else: inner = []
    for q in (roll if inner.is_empty() else inner):
        var n: Node3D = q[0]; var on: bool = n.visible or (side and q[5])
        if on != q[4]: q[4] = on; PhysicsServer3D.body_set_collision_layer(q[1], 1 if on else 0)
        if not on: continue
        var t: Transform3D = n.transform if n.get_parent() == top else b.xf(q[2])
        if t != q[3]: q[3] = t; PhysicsServer3D.body_set_state(q[1], PhysicsServer3D.BODY_STATE_TRANSFORM, t)
## 点 p が部品の中にあれば、to の側の外へ出した点を返す(カメラ用)
func outside(p: Vector3, to: Vector3) -> Vector3:
    solids(); var u := (to - p).normalized()
    for i in 4:
        var q := PhysicsRayQueryParameters3D.create(p, to); var h := ds.intersect_ray(q); if h.is_empty(): return p
        q.hit_back_faces = false; var g := ds.intersect_ray(q)
        if not g.is_empty() and g.position.distance_to(p) < h.position.distance_to(p) + 0.02: return p
        p = h.position + u * 0.45
    return p
func ray(a: Vector3, z: Vector3, skip: Array = []) -> Dictionary:
    solids(); var q := PhysicsRayQueryParameters3D.create(a, z); var ex: Array[RID] = []
    for k in skip: if body.has(k): ex.append(body[k])
    q.exclude = ex; var h := ds.intersect_ray(q)
    return {} if h.is_empty() else {"p": h.position, "n": h.normal, "k": who.get(h.rid, "")}
func drop_all() -> void:
    for k in body: PhysicsServer3D.free_rid(body[k])
    if sp.is_valid(): PhysicsServer3D.free_rid(sp)

# ---- 射界
func lim(k: String, yaw: float):
    var f := fposmod(yaw + 180.0, 360.0) / 5.0; var i := int(f) % 72; var a = arcs[k][i]; var z = arcs[k][(i + 1) % 72]; var t := f - floorf(f)
    if a == null or z == null: return a if (t < 0.02 and a != null) else (z if (t > 0.98 and z != null) else null)
    var lo := maxf(a[0], z[0]); var hi := minf(a[1], z[1]); return [lo, hi] if lo <= hi else (a if t < 0.08 else z if t > 0.92 else null)
func route(k: String, from: float, to: float) -> float:        # 回る向き。ふさがった角度を通らない方
    var d := wrapf(to - from, -180.0, 180.0); var best := 0.0
    for sgn in [signf(d) if d != 0.0 else 1.0, -signf(d) if d != 0.0 else -1.0]:
        var len_: float = absf(d) if sgn == signf(d) or d == 0.0 else 360.0 - absf(d); var ok := true; var x := 2.5
        while x < len_:
            if lim(k, from + sgn * x) == null: ok = false; break
            x += 2.5
        if ok: return sgn
    return best
func parts_of(k: String) -> Array: return [k, k + "_b"] if b.parts.has(k + "_b") else [k, "sgb__L0", "sgb__R0"]
## 砲口と軸。i は小砲台の左右
func muzzle(k: String, yaw: float, pitch: float, i := 0) -> Array:
    var y := Basis(Vector3.UP, deg_to_rad(yaw)); var x := y * Basis(Vector3.RIGHT, deg_to_rad(pitch)); var o: Vector3 = b.rest[k].origin
    if b.parts.has(k + "_b"): return [o + y * b.rest[k + "_b"].origin + x.z * (12.0 if k == "gun" else 12.55), x.z]
    return [o + x * Vector3(0.3 if i % 2 == 0 else -0.3, 0, 2.5), x.z]
func now(k: String, i := 0) -> Array: return muzzle(k, st[k].y, st[k].p, i)
## 点 to をまっすぐ狙う角度
func direct(k: String, to: Vector3) -> Vector2:
    var o: Vector3 = b.rest[k].origin; var d := to - o; var yaw := rad_to_deg(atan2(d.x, d.z)); var a := o
    if b.parts.has(k + "_b"): a = o + Basis(Vector3.UP, deg_to_rad(yaw)) * b.rest[k + "_b"].origin
    d = to - a; var back: bool = d.dot(Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))) < 0.0
    return Vector2(yaw, -rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))) if not back else Vector2(yaw, 90.0)
## 山なりに撃つ角度。sec 秒で届く放物線の、出だしの向き
func lob(k: String, to: Vector3, arc: float) -> Vector2:
    var q := direct(k, to)
    for i in 8:
        var m: Vector3 = muzzle(k, q.x, q.y)[0]; var v := (to - m) + Vector3.UP * 4.0 * arc; var n := Vector2(rad_to_deg(atan2(v.x, v.z)), -rad_to_deg(atan2(v.y, Vector2(v.x, v.z).length()))); q = Vector2(q.x + wrapf(n.x - q.x, -180.0, 180.0) * 0.7, lerpf(q.y, n.y, 0.7))
    return q
func aim(k: String, q: Vector2) -> bool:      # 向かせる。射界の外なら、いちばん近い所で止めて false
    var s: Dictionary = st[k]; var ok := true; var l = lim(k, q.x)
    if l == null: ok = false; return false
    var p := clampf(q.y, l[0], l[1]); if absf(p - q.y) > 0.7: ok = false
    s.wy = q.x; s.wp = p; return ok
func ready(k: String, e := 0.8) -> bool: var s: Dictionary = st[k]; return absf(wrapf(s.wy - s.y, -180.0, 180.0)) < e and absf(s.wp - s.p) < e
func advance(dt: float) -> void:
    for k in st:
        var s: Dictionary = st[k]
        if VARS.has(k) and (not s.on or b.tweens.any(func(q): return q.k in VARS[k])): s.y = b.s[VARS[k][0]]; s.p = b.s[VARS[k][1]]; s.wy = s.y; s.wp = s.p; continue      # 倒れる動きなどを別に付けている間
        if not s.on: continue
        if s.hold > 0: s.hold -= 1; continue      # 撃った瞬間は反動で止まる
        var d := wrapf(s.wy - s.y, -180.0, 180.0)
        if absf(d) > 0.01:
            var sg := route(k, s.y, s.wy) if absf(d) > 3.0 else signf(d)
            var left: float = absf(d) if sg == signf(d) else 360.0 - absf(d); var ny: float = s.y + sg * minf(s.rate * dt, left); var l = lim(k, ny); var l2 = lim(k, s.y + sg * minf(left, 6.0))
            if l != null:
                if l2 != null: l = [maxf(l[0], l2[0]), minf(l[1], l2[1])]
                if s.p >= l[0] - 0.3 and s.p <= l[1] + 0.3: s.y = ny
                s.p = move_toward(s.p, clampf(s.wp, l[0], l[1]), s.rate * dt)
        else: s.p = move_toward(s.p, s.wp, s.rate * dt)
        if VARS.has(k): b.s[VARS[k][0]] = s.y; b.s[VARS[k][1]] = s.p
func set_now(k: String, y: float, p: float) -> void: var s: Dictionary = st[k]; s.y = y; s.p = p; s.wy = y; s.wp = p; if VARS.has(k): b.s[VARS[k][0]] = y; b.s[VARS[k][1]] = p

# ---- 当たり: 太さのある棒が、いま触れている部品
func touch(a: Vector3, z: Vector3, r: float, skip: Array) -> Array:
    solids(); var cp := CapsuleShape3D.new(); cp.radius = r; cp.height = a.distance_to(z) + 2.0 * r; var q := PhysicsShapeQueryParameters3D.new(); q.shape = cp; var y := (z - a).normalized(); var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized(); q.transform = Transform3D(Basis(x, y, x.cross(y)), (a + z) * 0.5)
    var ex: Array[RID] = []; for k in skip: if body.has(k): ex.append(body[k])
    q.exclude = ex; var o := []; for h in ds.intersect_shape(q, 16): var k: String = who.get(h.rid, ""); if not k in o: o.append(k)
    return o
## 山なりの道が、機体のどこにも触れないか
func arc_ok(k: String, to: Vector3, arc: float) -> bool:
    var a := lob(k, to, arc); var l = lim(k, a.x); if l == null or a.y < l[0] - 0.1 or a.y > l[1] + 0.1: return false
    var m: Vector3 = muzzle(k, a.x, a.y)[0]; var was := m
    for i in range(1, 17):
        var f := i / 17.0; var p := m.lerp(to, f) + Vector3.UP * arc * 4.0 * f * (1.0 - f); if not ray(was, p, parts_of(k)).is_empty(): return false
        was = p
    return true
# ---- 撃つ
func clear(a: Vector3, z: Vector3, k: String) -> bool:      # a から z まで見通せるか(z の手前0.5mまで)
    var h := ray(a, z, parts_of(k)); return h.is_empty() or h.p.distance_to(z) < 0.6
## まっすぐ撃つ。戻り値は着弾点(場面の座標)
func fire(k: String, speed: float, r: float, col: Color, done: Callable, i := 0, trail := false, far := 70.0) -> Vector3:
    var q := now(k, i); var m: Vector3 = q[0]; var e: Vector3 = m + q[1] * far; var h := ray(m, e, parts_of(k))
    var solid_end := not h.is_empty() or (e.y < 0.0 and m.y > 0.0)
    if not h.is_empty(): e = h.p
    elif e.y < 0.0 and m.y > 0.0: e = m.lerp(e, m.y / (m.y - e.y))
    var w: Vector3 = b.W(e)
    var impact := Callable()
    if k.begins_with("sg_") and b.snd.is_valid(): impact = b.snd.bind("mob_ricochet", 0.32)
    var fired: bool = fx.bullet(b.W(m), w, speed, r, col, done.bind(w), trail, 0.0, parts_of(k), impact, solid_end)
    if fired and impact.is_valid(): b.snd.call("mob_turret", 0.48)
    fx.muzzle(b.W(m), (w - b.W(m)).normalized(), r * 1.0); st[k].hold = 3; return w
## 山なりに撃つ。lob() で向き終わっていること
func fire_lob(k: String, to_w: Vector3, sec: float, arc: float, r: float, col: Color, done: Callable) -> void:
    st[k].hold = 8; var m: Vector3 = b.W(now(k)[0]); fx.bullet(m, to_w, m.distance_to(to_w) / sec, r, col, done, true, arc, parts_of(k)); fx.muzzle(m, (b.transform.basis * (now(k)[1] as Vector3)).normalized(), r)
## ミサイル: 筒から軸のとおりに出て、上へ回り、真上から落ちる。通れる道を探して返す(機体の座標。無ければ空)
var hitch := {}      # [砲, 案] -> 前にぶつかった所。次もまずそこを見ると、通れない案をすぐ捨てられる(選ばれる道は同じ)
func plan(k: String, tube: int, to: Vector3) -> PackedVector3Array:
    var no := -1
    var t: Transform3D = b.xf(k); var m: Vector3 = t * Vector3(-1.45 + 0.58 * (tube % 6), -0.4 + 0.8 * (int(tube / 6.0) % 2), 1.92); var z: Vector3 = t.basis.z.normalized(); var side := Vector3.UP.cross(z).normalized()
    # [筒の向きへ伸ばす長さ, 落ちてくる高さ, 横, 外側へのずらし]。上に張り出しがある所へは、外側から斜めに入る
    for q in [[13.0, 17.0, 0.0, 3.7], [10.0, 20.0, 0.0, 4.4], [16.0, 24.0, 0.0, 5.0], [13.0, 20.0, 7.0, 4.4], [13.0, 20.0, -7.0, 4.4], [18.0, 28.0, 0.0, 2.0], [20.0, 32.0, 0.0, 0.0], [12.0, 10.0, 0.0, 15.0], [14.0, 8.0, 0.0, 19.0], [16.0, 6.0, 0.0, 22.0], [14.0, 8.0, 6.0, 19.0], [14.0, 8.0, -6.0, 19.0], [18.0, 12.0, 0.0, 24.0]]:
        var p1: Vector3 = m + z * q[0]; var out_: Vector3 = z * q[3]; var p2: Vector3 = to + Vector3.UP * q[1] + side * q[2] + out_; var o := PackedVector3Array(); var bad := false
        for i in 33:
            o.append(m.bezier_interpolate(p1, p2, to, pow(i / 32.0, 1.35)))
        no += 1; var key := "%s%d" % [k, no]; var off := [Vector3.ZERO, side * 0.7, side * -0.7, Vector3.UP * -0.6]
        if hitch.has(key): var w: Vector2i = hitch[key]; if not ray(o[w.x - 1] + off[w.y], o[w.x] + off[w.y], [k]).is_empty(): continue
        for i in range(1, 32):
            var a := o[i - 1]; var e := o[i]
            for j in (4 if i > 3 and i < 28 else 1):
                var d: Vector3 = off[j]; var h := ray(a + d, e + d, [k]); if not h.is_empty(): bad = true; hitch[key] = Vector2i(i, j); break
            if bad: break
        if not bad: return o
    return PackedVector3Array()
