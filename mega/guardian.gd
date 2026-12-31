extends Node3D
## ガーディアン = 重機の本体。背中の輪から太い背骨で壁の奥につながったまま戦う。立ち姿は関節ごとの角度、足は床に置いた位置から逆算、盾は6枚を輪・壁・飛び道具として動かす。
const Kit = preload("res://mega/mega_kit.gd")
const RING := Vector3(0, 3.37, -1.1)                    # 盾の輪の中心
const ANG := [-32.7, 32.7, 87.0, 138.0, -138.0, -87.0]      # 真上から時計回り。三面図の桟の向き
## 盾を支える腕。[盾, 付け根の部位, 部位の中の位置, 盾の側の関節, 太さ, 前へ回した時に手とつなぐか]。三面図の通り、上の盾は背中から太細2本、横の盾は上腕の裏と肘の裏から1本ずつ。下の盾は横の盾の角に下がる
const LINK := [[0, "torso", Vector3(-0.43, 1.06, -0.50), Vector3(0.31, 1.749, 0), 0.72, true], [0, "torso", Vector3(-0.51, 0.97, -0.47), Vector3(0.111, 1.791, 0), 0.55, false], [5, "armR", Vector3(-0.28, -0.17, -0.27), Vector3(0.865, 1.936, 0), 1.0, false], [5, "foreR", Vector3(-0.27, -0.27, -0.11), Vector3(-0.179, 1.682, 0), 0.82, true]]
var arms: Array = []
const BONES := ["torso", "head", "armL", "armR", "foreL", "foreR", "handL", "handR"]
var parts := {}; var rest := {}; var mats := {}; var body: ShaderMaterial; var shields: Array = []; var st: MultiMesh; var rods: Array = []; var T := 0.0
var s := {"wall": 0.0, "spin": 0.0, "gap": 0.0, "fold": 0.0, "crouch": 0.0, "lean": 0.0, "glide": 0.0, "fly": 0.0, "hub": 0.0, "burn": 0.0, "kneel": 0.0, "fan": 1.0, "one": 0.0, "clamp": 1.0, "cut": 0.0, "power": 1.0, "chest": 1.0, "visor": 1.0, "slack": 0.0, "taut": 0.0, "turn": 0.0, "push": 0.0, "tilt": 0.0, "arch": 0.0, "rig": 0.0, "tuck": 0.0, "rear": 0.0, "snake": 0.0, "bloom": 0.0, "life": 0.0}; var manual := false; var heel := [0.0, 0.0]; var one_i := 1      # one: 盾1枚だけを前へ出す
var tws := {}; var ang := {}; var goal := {}; var rate := 9.0
var yaw := 0.0; var feet: Array = []; var loose := {}          # loose: 盾番号 -> 手放した盾の世界での姿勢
var vel := Vector3.ZERO; var last := Vector3.ZERO; var hit := 0.0

func setup() -> void:
    var m := Kit.load_model("res://mega/guardian.glb"); add_child(m.root); parts = m.parts; body = m.shared; body.shader = Kit.shade("GUARD"); mats["body"] = body
    for k in parts: rest[k] = parts[k].transform
    mats["hub"] = body.duplicate(); parts.hub.material_override = mats.hub
    mats["face"] = body.duplicate(); parts.head.material_override = mats.face      # 目だけを、後から点ける
    parts.strut_u.visible = false
    for i in 6:
        var n := MeshInstance3D.new(); n.mesh = parts["shield%d" % i].mesh; parts["shield%d" % i].visible = false; mats["sh%d" % i] = body.duplicate(); n.material_override = mats["sh%d" % i]; add_child(n); shields.append(n)
    var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = parts.strut_u.mesh; mm.instance_count = 8; st = mm; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = body; mi.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 9, 10)); add_child(mi)
    for q in LINK:
        for sx in [1.0, -1.0]: var fl := Vector3(sx, 1, 1); arms.append([q[0] if sx > 0.0 else {0: 1, 5: 2}[q[0]], q[1] if sx > 0.0 else String(q[1]).replace("R", "L"), (q[2] as Vector3) * fl, (q[3] as Vector3) * fl, q[4], q[5]])
    for k in BONES: ang[k] = Vector3.ZERO; goal[k] = Vector3.ZERO
    pose("stand", 100.0)
    parts.vert.visible = false; parts.cable.visible = false; parts.clamp.visible = false; lights()
    for i in 2: feet.append({"p": Vector3.ZERO, "from": Vector3.ZERO, "to": Vector3.ZERO, "t": 1.0, "yaw": 0.0, "loc": Vector3.ZERO})
    plant(); advance(0.0); for i in 6: rim(i)      # 縁の点は、読み込み中に調べてある。技の始まりにまとめて調べると、その1コマが重い
## 胸のライト。左右2枚を1つの形にまとめる。描き方は headlight.gdshader
const LP := [Vector2(53.8, 266.0), Vector2(38.4, 271.2), Vector2(36.0, 273.2), Vector2(34.9, 276.0), Vector2(35.2, 278.8), Vector2(39.7, 288.6), Vector2(42.0, 289.8), Vector2(55.8, 281.8), Vector2(56.8, 278.4)]      # 中心からの横, 高さ(原画の画素)
func lights() -> void:
    var n := Vector3(0.8, 0.2163, 1.0).normalized(); var v := (Vector3.UP - n * n.y).normalized(); var u := v.cross(n)
    var at := func(q: Vector2) -> Vector3: var x := q.x / 110.4; var y := (722.0 - q.y) / 110.4; return Vector3(x, y - 3.42, 0.665 + (4.158 - y) * 0.2163 - 0.8 * (x - 0.095) + 0.024)
    var mid: Vector3 = at.call(Vector2(45.5, 278.0)); var uv := PackedVector2Array(); var ed := PackedVector3Array()
    for q in LP: var w: Vector3 = at.call(q) - mid; uv.append(Vector2(w.dot(u), w.dot(v)) / 0.085)
    for i in LP.size():
        var a := uv[i]; var e := uv[(i + 1) % LP.size()] - a; var m := Vector2(e.y, -e.x).normalized(); m *= signf(m.dot(a)); ed.append(Vector3(m.x, m.y, m.dot(a)))
    var st1 := SurfaceTool.new(); st1.begin(Mesh.PRIMITIVE_TRIANGLES); var st2 := SurfaceTool.new(); st2.begin(Mesh.PRIMITIVE_TRIANGLES)
    for sx in [1.0, -1.0]:
        var f := Vector3(sx, 1, 1)
        for i in range(1, LP.size() - 1):
            for j in [0, i, i + 1]: st1.set_normal(n * f); st1.set_tangent(Plane(u * f, sx)); st1.set_uv(uv[j]); st1.add_vertex((mid + (u * uv[j].x + v * uv[j].y) * 0.085) * f)
        for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]: st2.set_normal(n * f); st2.set_uv(c); st2.add_vertex((mid - v * 0.05) * f)
    for q in [["lens", st1, "res://mega/headlight.gdshader"], ["halo", st2, "res://mega/halo.gdshader"]]:
        var mi := MeshInstance3D.new(); mi.mesh = (q[1] as SurfaceTool).commit(); var mt := ShaderMaterial.new(); mt.shader = load(q[2]); mi.material_override = mt; mi.scale = Vector3(1.10, 1.0, 1.11); mats[q[0]] = mt; parts.torso.add_child(mi); mi.set_meta("sera_no_view_edges", true)
        if q[0] == "halo": mi.custom_aabb = AABB(Vector3(-1, 0, -0.5), Vector3(2, 1.4, 2)); mt.render_priority = 5
    mats.lens.set_shader_parameter("edge", ed)
## ---- 壁とつながる背骨。背中の輪から壁の穴まで、節を同じ間隔で並べる。離れた分だけ穴の奥から繰り出される
const LIFT := 6.0; const SOCKET := Vector3(0, 9.07 + LIFT, 17.6); const DOCK := Vector3(0, 5.0 + LIFT, 13.9); const RING_Y := 8.37 + LIFT; const GAP := 0.80
const VN := 38      # 背骨の節の数
const CAB := [[Vector3(0.50, 1.02, -0.42), 3.0], [Vector3(-0.50, 1.02, -0.42), 3.4], [Vector3(0.40, 0.45, -0.30), 2.4], [Vector3(-0.40, 0.45, -0.30), 2.0], [Vector3(0.22, 0.10, -0.26), 3.8], [Vector3(-0.22, 0.10, -0.26), 4.3]]      # 背中の付け根, 背骨の何m先へ
var vt: MultiMesh; var cb: MultiMesh; var clamps: Array = []; var links: Array = []; var arcs: Array = []; var lag := Vector3.ZERO; var tail := Vector3.ZERO; var tail_v := Vector3.ZERO
func wire() -> void:
    var hold: Node3D = get_parent()
    for q in [["vert", VN], ["cable", 48]]:
        var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = parts[q[0]].mesh; mm.instance_count = q[1]; mats[q[0]] = body.duplicate(); var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mats[q[0]]; mi.custom_aabb = AABB(Vector3(-12, 0, -14), Vector3(24, 20, 36)); hold.add_child(mi)
        if q[0] == "vert": vt = mm
        else: cb = mm
    mats["clamp"] = body.duplicate()
    for i in 6:
        var n := MeshInstance3D.new(); n.mesh = parts.clamp.mesh; n.material_override = mats.clamp; hold.add_child(n); clamps.append(n)
    for q in find_children("*", "GeometryInstance3D", true, false): q.lod_bias = 2.0      # いつも見ている相手なので、部屋より細かい形で描く(ずれは1.5画素まで)
func cut_spine(v: Vector3) -> void: tail = hub_in(); tail_v = v; s.cut = 1.0
func hub_in() -> Vector3: return (get_parent() as Node3D).global_transform.affine_inverse() * parts.hub.global_position
func _spine(dt: float) -> void:
    if vt == null: return
    var inv: Transform3D = (get_parent() as Node3D).global_transform.affine_inverse(); var hb: Transform3D = inv * parts.hub.global_transform; var a: Vector3 = hb * Vector3(0, 0, -0.14); var d := -hb.basis.z.normalized()
    if s.cut > 0.5:      # 切れた背骨は、はねてから床へ落ちる
        # 張っていた分だけ壁へ跳ね戻り、門の上の棚の片側へ垂れて止まる(奥への道をふさがない)
        var rest_ := Vector3(3.3, 12.2, 12.6); tail_v += (rest_ - tail) * 26.0 * dt; tail_v.y -= 9.0 * dt; tail_v *= exp(-3.0 * dt); tail += tail_v * dt
        if tail.z > 11.6 and tail.y < 12.0: tail.y = 12.0; tail_v = Vector3(tail_v.x * 0.85, -tail_v.y * 0.25 if tail_v.y < -1.5 else 0.0, tail_v.z * 0.85)
        if tail.y < 5.62: tail.y = 5.62; tail_v.y = absf(tail_v.y) * 0.3
        a = tail; d = Vector3(clampf(-tail.x * 0.2, -0.5, 0.5), 0.10 + 0.25 * smoothstep(10.0, 12.6, tail.z), 1).normalized()
    lag = lag.lerp(-vel * 0.05, 1.0 - exp(-7.0 * dt)); var L := a.distance_to(SOCKET); var k := L * 0.38
    var dn := clampf((SOCKET.y - a.y) / LIFT, 0.0, 1.0); var p1 := a + d * k; var p2 := Vector3(0, SOCKET.y, 16.1) + Vector3(0, -0.62 * dn, -1).normalized() * k; var end_ := Vector3(0, SOCKET.y, 16.1); var sw := Vector3(lag.x * 1.6 + 0.10 * sin(T * 1.3) * (1.0 - s.taut), lag.y - s.slack, 0.0); p1 += sw; p2 += sw * 0.3; p1.y += s.arch; p2.y += s.arch * 0.75      # arch: 体を吊る時、背骨が上へ弓なりに張る
    if s.cut > 0.5: p1.y = maxf(p1.y, 5.62); p2.y = SOCKET.y - lerpf(3.2, 0.9, smoothstep(9.0, 12.6, tail.z))
    p1.y += s.rear; p2.y -= s.rear * 0.55 + minf(s.rear, 1.0) * 2.6 * dn      # rear: 壁から低く出て立ち上がり、体の後ろで折れる(鎌首)
    p1.y = clampf(p1.y, 5.6, maxf(10.7, a.y + 1.4) + s.arch + s.rear * 2.2); p2.y = clampf(p2.y, 5.6, SOCKET.y + 1.0); if s.taut > 0.0: var j: Vector3 = Vector3(0.05 * sin(T * 71.0), 0.06 * sin(T * 83.0), 0) * s.taut; p1 += j; p2 -= j
    links.clear(); arcs.clear(); var out_ := -1.0; var last_ := a; var acc := 0.0; var want := 0.42; var n := 0
    for i in 91:
        var t := minf((i + 1) / 90.0, 1.0); var u := 1.0 - t; var p := a * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + end_ * t * t * t if i < 90 else SOCKET; if s.snake > 0.0 and i < 90: p.x += s.snake * sin(t * TAU * 1.15 - T * 3.4) * sin(PI * t); p.y = maxf(p.y, 5.6)
        if p.z < 15.9: p.y = maxf(p.y, lerpf(5.6, lerpf(minf(a.y - 0.1, 11.62), 11.62, smoothstep(0.0, 0.35, t)), smoothstep(10.8, 12.5, p.z)))      # 壁の張り出しの上に乗って垂れる
        var l := last_.distance_to(p); var z := (p - last_) / maxf(l, 1e-5)
        while acc + l >= want and n < VN:
            var c := last_ + z * (want - acc); var sc := lerpf(0.62, 1.0, clampf(want / 5.0, 0.0, 1.0)); var x := Vector3.UP.cross(z).normalized(); arcs.append(want); links.append(Transform3D(Basis(x * sc, z.cross(x) * sc, z * lerpf(0.80, 1.0, clampf(want / 3.0, 0.0, 1.0))), c)); n += 1; want += GAP * lerpf(0.80, 1.0, clampf(want / 3.0, 0.0, 1.0))
        if out_ < 0.0 and p.z > 15.6: out_ = acc + l * clampf((15.6 - last_.z) / maxf(p.z - last_.z, 1e-4), 0.0, 1.0)      # 背骨が壁の穴へ入る所までの長さ
        acc += l; last_ = p
    if out_ < 0.0: out_ = acc
    for i in links.size(): links[i] = (links[i] as Transform3D) * Transform3D(Basis.from_scale(Vector3.ONE * maxf(0.001, smoothstep(0.0, 0.7, acc - arcs[i]))), Vector3.ZERO)      # 穴の奥で、じわりと現れる
    for i in links.size(): vt.set_instance_transform(i, links[i])
    if vt.visible_instance_count != links.size(): vt.visible_instance_count = links.size()      # 余った節は、大きさ0で置かず、描かない(影の写しも同じ並びを見ている)
    # 背中から背骨へ渡る太い線。長さは変わらないので、近いほど大きく垂れる
    var tb: Transform3D = inv * parts.torso.global_transform; var m := 0
    for q in CAB:
        var e0: Vector3 = tb * (q[0] as Vector3); var e1 := on_spine(softmin(q[1], out_, 0.5), signf(q[0].x))      # 付け根は、節から節へ跳ばず、背骨の上をなめらかに滑る
        if s.cut > 0.5: e1 = e0 + tb.basis.orthonormalized() * Vector3(signf(q[0].x) * 0.30, -1.25, -0.62) + Vector3(0, -0.45, 0); e1.y = maxf(e1.y, 5.1)      # 切れた線は、背中に沿って垂れる
        var ch := e0.distance_to(e1); var len_: float = q[1] + 0.35; var sag := sqrt(maxf(0.0, 0.375 * ch * (len_ - ch))) if s.cut < 0.5 else 0.15; var pr := e0
        for i in 8:
            var t := (i + 1) / 8.0; var p := e0.lerp(e1, t) - Vector3(0, sag * (1.0 - 0.85 * clampf(s.arch, 0.0, 1.0)) * 4.0 * t * (1.0 - t), 0) + lag * 0.5 * sin(t * PI); p.y = maxf(p.y, 5.08); var z := p - pr; var l := maxf(z.length(), 0.001); z /= l; var x := z.cross(Vector3.UP if absf(z.y) < 0.97 else Vector3.RIGHT).normalized(); cb.set_instance_transform(m, Transform3D(Basis(x, z.cross(x), z * (l + 0.03)), pr)); pr = p; m += 1
    for i in 6:      # 壁の留め具
        var an := deg_to_rad(ANG[i]); var up := Vector3(sin(an), -cos(an), 0); var z := Vector3(0, 0, -1); var o := Vector3(-sin(an) * 4.25, RING_Y + cos(an) * 4.25, 14.6)
        clamps[i].transform = Transform3D(Basis(up.cross(z), up, z) * Basis(Vector3.RIGHT, deg_to_rad(82.0) * (1.0 - clampf(s.clamp * 1.6 - i * 0.1, 0.0, 1.0))), o)
static func softmin(a: float, b: float, k: float) -> float: var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0); return lerpf(b, a, h) - k * h * (1.0 - h)
func on_spine(at: float, x: float) -> Vector3:
    var o := Vector3(x * 0.40, -0.12, 0); if links.is_empty(): return SOCKET + o
    var i := 0; while i < links.size() - 2 and arcs[i + 1] < at: i += 1
    var j := mini(i + 1, links.size() - 1); var u := clampf((at - arcs[i]) / maxf(arcs[j] - arcs[i], 1e-3), 0.0, 1.0); return ((links[i] as Transform3D) * o).lerp((links[j] as Transform3D) * o, u)
func plant() -> void:
    for i in 2: feet[i].p = ideal(i); feet[i].t = 1.0; feet[i].yaw = rotation.y
# life: 生きている感じの強さ: 呼吸, 体重の移し替え, 腕の揺れ
var stance := [Vector3.ZERO, Vector3.ZERO]      # 踏み込む時の足のずらし(左, 右)
func tilt_body(deg: float) -> void: rotation.x = deg_to_rad(deg)      # 吊られた体が、全体でわずかに振れる
func ideal(i: int) -> Vector3: var q: Vector3 = transform * (Vector3(0.60 if i == 0 else -0.60, 0.42, 0.05 + (0.10 if i == 0 else -0.16) * (1.0 - s.kneel)) + stance[i] * (1.0 - s.kneel)); q.y += floor_y.call(q) - 5.0; return q

const POSES := {
    "stand": {"torso": Vector3(4, 0, 0), "head": Vector3(-2, 0, 0), "armL": Vector3(4, 0, 4), "armR": Vector3(4, 0, -4), "foreL": Vector3(-14, 0, 0), "foreR": Vector3(-14, 0, 0), "handL": Vector3(-8, 0, 0), "handR": Vector3(-8, 0, 0)},
    "flat": {},
    "nioh": {"torso": Vector3(-3, 0, 0), "head": Vector3(6, 0, 0), "armL": Vector3(8, 0, 20), "armR": Vector3(8, 0, -20), "foreL": Vector3(-20, 0, -14), "foreR": Vector3(-20, 0, 14), "handL": Vector3(-6, 0, 0), "handR": Vector3(-6, 0, 0)},
    "dock": {"torso": Vector3(8, 0, 0), "head": Vector3(34, 0, 0), "armL": Vector3(8, 0, 34), "armR": Vector3(8, 0, -34), "foreL": Vector3(-10, 0, -18), "foreR": Vector3(-10, 0, 18)},
    "calm": {"torso": Vector3(-4, 0, 0), "head": Vector3(12, 0, 0), "armL": Vector3(6, 0, 10), "armR": Vector3(6, 0, -10), "foreL": Vector3(-12, 0, -6), "foreR": Vector3(-12, 0, 6)},
    "ready": {"torso": Vector3(9, -9, 2), "head": Vector3(-8, 19, 0), "armL": Vector3(-34, 0, 16), "armR": Vector3(4, 0, -20), "foreL": Vector3(-62, 0, -10), "foreR": Vector3(-46, 0, 8), "handL": Vector3(-8, 0, 0), "handR": Vector3(-8, 0, 0)},
    "guard": {"torso": Vector3(10, -20, 0), "head": Vector3(-4, 18, 0), "armL": Vector3(-62, 0, 16), "armR": Vector3(24, 0, -24), "foreL": Vector3(-58, 0, -10), "foreR": Vector3(-52, 0, 0)},
    "swat": {"torso": Vector3(2, 30, 0), "head": Vector3(8, -26, 0), "armL": Vector3(10, 0, 14), "armR": Vector3(-58, 0, -40), "foreL": Vector3(-20, 0, 0), "foreR": Vector3(-40, 0, 0)},
    "fold": {"torso": Vector3(26, 0, 0), "head": Vector3(26, 0, 0), "armL": Vector3(-34, 0, -22), "armR": Vector3(-34, 0, 22), "foreL": Vector3(-86, 0, -26), "foreR": Vector3(-86, 0, 26)},
    "open": {"torso": Vector3(-5, 0, 0), "head": Vector3(4, 0, 0), "armL": Vector3(18, 0, 40), "armR": Vector3(18, 0, -40), "foreL": Vector3(-34, 0, 14), "foreR": Vector3(-34, 0, -14)},
    "brace": {"torso": Vector3(16, 0, 0), "head": Vector3(-12, 0, 0), "armL": Vector3(-68, 0, 14), "armR": Vector3(-68, 0, -14), "foreL": Vector3(-34, 0, -16), "foreR": Vector3(-34, 0, 16)},
    "throw": {"torso": Vector3(8, -26, 0), "head": Vector3(-4, 22, 0), "armL": Vector3(-86, 0, 10), "armR": Vector3(34, 0, -22), "foreL": Vector3(-12, 0, 0), "foreR": Vector3(-60, 0, 0)},
    "wind": {"torso": Vector3(-12, 38, 0), "head": Vector3(4, -34, 0), "armL": Vector3(-20, 0, 20), "armR": Vector3(66, 0, -34), "foreL": Vector3(-70, 0, -14), "foreR": Vector3(-96, 0, 0)},
    "punch": {"torso": Vector3(30, -40, 0), "head": Vector3(-18, 34, 0), "armL": Vector3(46, 0, 26), "armR": Vector3(-78, 0, 12), "foreL": Vector3(-80, 0, 0), "foreR": Vector3(-6, 0, 0), "handR": Vector3(-30, 0, 0)},
    "stagger": {"torso": Vector3(24, 14, 6), "head": Vector3(26, 6, 0), "armL": Vector3(-14, 0, 34), "armR": Vector3(-24, 0, -30), "foreL": Vector3(-40, 0, 0), "foreR": Vector3(-46, 0, 0)},
    "knelt": {"torso": Vector3(24, 6, 4), "head": Vector3(30, -4, 4), "armL": Vector3(-6, 0, 16), "armR": Vector3(-26, 0, -12), "foreL": Vector3(-22, 0, 0), "foreR": Vector3(-34, 0, 0)},
    "hands": {"torso": Vector3(50, 0, 2), "head": Vector3(26, 0, 0)},
    "look": {"torso": Vector3(40, 0, 0), "head": Vector3(-44, 0, 0)},
    "slump": {"torso": Vector3(50, 0, 4), "head": Vector3(-34, 0, 9)},
    "off": {"torso": Vector3(54, 0, 5), "head": Vector3(30, 0, 16)},
    "dead": {"torso": Vector3(40, 8, 5), "head": Vector3(38, 0, 6), "armL": Vector3(-34, 0, 10), "armR": Vector3(-30, 0, -8), "foreL": Vector3(-10, 0, 0), "foreR": Vector3(-14, 0, 0)}}
func pose(n: String, r := 9.0) -> void:
    rate = r; var q: Dictionary = POSES[n]
    for k in BONES: goal[k] = q.get(k, Vector3.ZERO)
func tw(k: String, to: float, sec: float, ease_ := "io") -> void: tws[k] = {"a": s[k], "b": to, "t": 0.0, "d": maxf(sec, 0.001), "e": ease_}
func flash(k: String, v := 1.0) -> void: mats[k].set_meta("fl", v); mats[k].set_shader_parameter("flash", v)
func out(p: Vector3) -> Vector3: return (get_parent().get_parent() as Node3D).global_transform.affine_inverse() * p      # 画面の座標 → 場面の座標
## 腕を、手の位置と武器の向きから逆に解く。hand=手首の位置, pole=ひじの張り出す向き, d=武器の伸びる向き, e=刃の進む向き(どれも本体の座標)。戻り値は pose と同じ角度
func reach(side: String, hand: Vector3, pole: Vector3, d := Vector3.ZERO, e := Vector3.ZERO) -> Dictionary:
    var inv := global_transform.affine_inverse(); var tb: Transform3D = inv * parts.torso.global_transform; var o: Vector3 = tb * (rest["arm" + side] as Transform3D).origin
    var u: Vector3 = (rest["fore" + side] as Transform3D).origin; var v: Vector3 = (rest["hand" + side] as Transform3D).origin; var l1 := u.length(); var l2 := v.length()
    var w := hand - o; var l := clampf(w.length(), 0.35, l1 + l2 - 0.0006); w = w.normalized(); var ca := clampf((l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l), -1.0, 1.0); var pp := (pole - w * w.dot(pole)).normalized()
    var el := o + (w * ca + pp * sqrt(1.0 - ca * ca)) * l1; var hd := o + w * l; var tr := tb.basis.orthonormalized()
    var ba := Basis(Quaternion((tr * u).normalized(), (el - o).normalized())) * tr; var bf := Basis(Quaternion((ba * v).normalized(), (hd - el).normalized())) * ba; var bh := bf
    if d != Vector3.ZERO:
        d = d.normalized(); e = (e - d * d.dot(e)).normalized(); var best := -9.0; var ax := (hd - el).normalized()
        for sg in [1.0, -1.0]:
            var z: Vector3 = e * sg; var q := Basis((-d).cross(z), -d, z); var f := bf.z.dot(z); if grips.has(side): var pb: Basis = grips[side][0]; f = pb.x.dot(q.x) + pb.y.dot(q.y) + pb.z.dot(q.z)      # 盾の表裏は、前のコマとつながる方
            if f > best: best = f; bh = q
        var tw_ := bf.z.signed_angle_to((bh.z - ax * ax.dot(bh.z)).normalized(), ax); if grips.has(side): tw_ = grips[side][1] + wrapf(tw_ - grips[side][1], -PI, PI)
        if manual: grips[side] = [bh, tw_]
        bf = Basis(ax, tw_ * 0.5) * bf      # ひねりは前腕と手首で半分ずつ
    var deg := func(b: Basis) -> Vector3: return b.orthonormalized().get_euler() * 180.0 / PI
    return {"arm" + side: deg.call(tr.inverse() * ba), "fore" + side: deg.call(ba.inverse() * bf), "hand" + side: deg.call(bf.inverse() * bh), "bend": rad_to_deg((el - o).angle_to(hd - el)), "wrist": rad_to_deg((hd - el).angle_to(-bh.y)), "far": (hand - o).length() - l}
var limp := [Vector3.ZERO, Vector3.ZERO]      # 吊られた時の、力の抜けた足首
var miss := [0.0, 0.0]; var grips := {}; var knee := 0.16; var knee_r := -9.0; var floor_y := func(p: Vector3) -> float: return 5.0 + 0.11 * (1.0 - smoothstep(3.7, 4.35, Vector2(p.x, p.z - 2.0).length()))      # 核の下の光る台は、床より11cm高い
## 盾を手に握る。前腕の先へ、縁を刃にして伸びる。左手は右手の鏡写し
func hold_at(side := "R") -> Transform3D:
    if side == "L":
        var h: Transform3D = (get_parent() as Node3D).global_transform.affine_inverse() * parts.handL.global_transform; var bl := Basis(h.basis.z, -h.basis.y, h.basis.x).orthonormalized()
        return Transform3D(bl, h * Vector3(-0.02, -0.40, 0.09) + bl * Vector3(0, 2.6 - 1.74, 0))
    var m: Transform3D = (get_parent() as Node3D).global_transform.affine_inverse() * parts.handR.global_transform; var bs := Basis(-m.basis.z, -m.basis.y, -m.basis.x).orthonormalized()
    return Transform3D(bs, m * Vector3(0.02, -0.40, 0.09) + bs * Vector3(0, 2.6 - 1.74, 0))
func hub_at() -> Vector3: return out(parts.hub.global_position)
func chest_at() -> Vector3: return out(parts.torso.global_transform * Vector3(0, 0.62, 0.3))
func eye_at() -> Vector3: return out(parts.head.global_transform * Vector3(0, 0.30, 0.3))
## 盾を手放す。姿勢は機体の座標で持ち、中心を盾の真ん中に置く
const MID := Vector3(0, 2.6, 0)
func grip(i: int) -> Transform3D: var t := transform * ring_at(i); return Transform3D(t.basis.orthonormalized(), t * MID)
static var rims := {}; var ring_up := 0.0; var need_ := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
func rim(i: int) -> Array: return study(i, shields[i].mesh)      # 盾の一番外側の点だけを抜き出す
## 戦いの読み込み中に、6枚とも調べておく(battle_climb.gd)。廊下へ降りた瞬間に調べると、その1コマが倍の長さになる
static func study(i: int, mesh: Mesh) -> Array:
    if not rims.has(i):
        var a: PackedVector3Array = Kit.hit(mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var o := {}
        for k in 26:
            var d := Vector3(sin(TAU * (k % 13) / 13.0), cos(TAU * (k % 13) / 13.0), 0.5 if k < 13 else -0.5); var b := -INF; var bv := Vector3.ZERO
            for v in a: if v.dot(d) > b: b = v.dot(d); bv = v
            o[bv.snappedf(0.02)] = bv
        rims[i] = o.values()
    return rims[i]
const TUCK := [24.0, 46.0]
var front_b := Basis.IDENTITY; var front_d := 2.55; var front_on := false      # 盾の花: 体の傾きとは別に、花の面を狙う向きへ向ける
var jolt := Vector3.ZERO; var jolt_v := Vector3.ZERO; var springy := false; var ang_v := {}
var wince := Vector3.ZERO; var wince_v := Vector3.ZERO; var neck_ := Vector3.ZERO; var neck_v := Vector3.ZERO      # 斬られた時のひるみ。上体が流れ、頭が遅れて振れ、ゆっくり戻る
func flinch(v: Vector3, push: Vector3) -> void: wince_v = wince_v * 0.4 + v; shove_v += push
var whip := Vector3.ZERO; var whip_v := Vector3.ZERO; var shove := Vector3.ZERO; var shove_v := Vector3.ZERO      # whip: 遅れて付いてくる頭と腕 / shove: 腰の押し戻し(本体の座標, m)
func kick(v: Vector3, push := Vector3.ZERO) -> void: jolt_v += v; shove_v += push      # 斬られた時の、上体のはね
var homes := {}; var wide := [0.0, 0.0]      # wide: 隣の盾(2, 5)を手に取った分だけ、下の盾が空いた側へ寄る
func slot(i: int) -> Transform3D: var t: Transform3D = transform * (homes[i] as Transform3D); return Transform3D(t.basis.orthonormalized(), t * MID)      # 今の輪の中の置き場所
func let_go(i: int, t: Transform3D) -> void: loose[i] = t

## 輪の中の盾の位置。wall=1で前へ回り、重なった壁になる。先に外へ広がり、体の横を抜けてから、前で縮む。下の2枚は、横の2枚が前へ出た後に同じ道を通る
const AMID := [-40.0, 40.0, 84.0, 96.0, -96.0, -84.0]; const ALAST := [-30.0, 30.0, 90.0, 150.0, -150.0, -90.0]
func _path(i: int, w: float, a1: float, amid: float, c1: Vector3, r1: float, late: float, wide := 1.65) -> Transform3D:
    var fe := smoothstep(0.0, 0.30, w); var fr := smoothstep(0.62, 1.0, w); var a: float = lerpf(lerpf(ANG[i], amid, smoothstep(0.17, 0.42, w)), a1, smoothstep(late, 1.0, w)); var b := Basis(Vector3.BACK, -deg_to_rad(a + s.spin))
    var nar := 1.0 - 0.20 * smoothstep(0.0, 0.16, w) * (1.0 - fr) if i == 3 or i == 4 else 1.0      # 下の2枚は、前へ回る間だけ脚を避けて細くなる
    return Transform3D(b * Basis.from_scale(Vector3(nar, 1, 1)), RING.lerp(c1, smoothstep(0.22, 0.66, w)) + b * Vector3(0, s.gap + wide * fe * (1.0 - fr) + r1 * fr, 0))
func ring_at(i: int) -> Transform3D:
    var low := i == 3 or i == 4; var w := clampf(s.wall * 1.6 - (0.6 if low else 0.0), 0.0, 1.0)
    return _path(i, w, ALAST[i], AMID[i], Vector3(0, 2.55, 2.42 + (0.24 + (0.012 * absf(s.bloom) if front_on else 0.0)) * (1.0 if i % 2 == 0 else -1.0)), -1.33, 0.80 if low else 0.62)

func advance(dt: float) -> void:
    T += dt
    for k in tws.keys():
        var q: Dictionary = tws[k]; q.t += dt; var f := clampf(q.t / q.d, 0.0, 1.0); f = {"io": f * f * (3.0 - 2.0 * f), "out": 1.0 - pow(1.0 - f, 3.0), "in": f * f * f, "back": 1.0 + 2.7 * pow(f - 1.0, 3.0) + 1.7 * pow(f - 1.0, 2.0)}[q.e]
        s[k] = lerpf(q.a, q.b, f)
        if q.t >= q.d: tws.erase(k)
    if dt > 0.0:
        wince_v += (-wince * 80.0 - wince_v * 7.6) * dt; wince += wince_v * dt; neck_v += ((wince - neck_) * 110.0 - neck_v * 7.0) * dt; neck_ += neck_v * dt
        jolt_v += (-jolt * 210.0 - jolt_v * 13.0) * dt; jolt += jolt_v * dt; whip_v += ((jolt - whip) * 150.0 - whip_v * 9.0) * dt; whip += whip_v * dt; shove_v += (-shove * 120.0 - shove_v * 17.0) * dt; shove += shove_v * dt
    if springy and not manual:      # 重さのある動き: 胴が先に動き、頭と腕の先は遅れて付いてきて、少し行き過ぎてから収まる
        for k in BONES:
            if dt <= 0.0: break
            var w0: float = rate * 1.25 * (1.0 if k == "torso" else (0.85 if String(k).begins_with("arm") else (0.72 if k == "head" else 0.66))); var v: Vector3 = ang_v.get(k, Vector3.ZERO); v += (((goal[k] as Vector3) - ang[k]) * w0 * w0 - v * 1.24 * w0) * dt; ang_v[k] = v; ang[k] = (ang[k] as Vector3) + v * dt
    else:
        ang_v.clear()
        for k in BONES: ang[k] = (ang[k] as Vector3).lerp(goal[k], 1.0 - exp(-rate * dt))
    bend(dt); _spine(dt)
    var hy := hip_y()
    ring_up = lerpf(ring_up, need_.max(), 1.0 - exp(-22.0 * dt)); need_ = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
    for i in 6:
        var n: MeshInstance3D = shields[i]; var home := ring_at(i); if i == one_i and s.one > 0.0: home = _front(i, home)
        home.origin.y += lerpf(maxf(hy - 3.12, -0.06), hy - 3.12, clampf(s.kneel * 4.0, 0.0, 1.0)); home.origin += Vector3(0, 0.03 * sin(T * 1.3 + 0.12 * i) * (1.0 - s.clamp), 0)
        if s.tilt != 0.0 or s.push != 0.0: var rc := RING + Vector3(0, hy - 3.12, 0); home = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(s.tilt)), rc + Vector3(0, 0, s.push)) * Transform3D(Basis.IDENTITY, -rc) * home; if i == 3 or i == 4: home.origin += Vector3(0.20 if i == 3 else -0.20, 0.0, -0.16) * clampf(s.tilt / 12.0, 0.0, 1.0)      # 背中の輪は、上体と一緒に前へ倒れる
        if s.rig > 0.0:      # 技の間: 輪は胸に付いて一緒に回り、残った盾は根元の軸で後ろへ畳む
            var low := i == 3 or i == 4; var tk: float = s.tuck * (1.0 if low else 0.8); var fold := Transform3D(Basis.IDENTITY, Vector3(0, 1.66, 0)) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-TUCK[1 if low else 0] * tk - (0.0 if low else 12.0 * wide[0 if i == 1 else 1]))), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -1.66, 0))
            var tb: Transform3D = parts.hip.transform * parts.torso.transform; var r0: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0, 3.12, 0)) * (rest.torso as Transform3D)
            home = home.interpolate_with(tb * r0.affine_inverse() * Transform3D(Basis(Vector3.BACK, deg_to_rad((5.0 * wide[0] if i == 3 else -5.0 * wide[1]) * s.tuck)) if low else Basis.IDENTITY, Vector3.ZERO).translated(RING).translated_local(-RING) * ring_at(i) * fold, s.rig)
            if front_on and s.wall > 0.0:      # 盾の花。根元の軸で、つぼみ(-)から反り返り(+)まで開く
                var w := clampf(s.wall * 1.6 - (0.6 if low else 0.0), 0.0, 1.0); var pet := Transform3D(Basis.IDENTITY, Vector3(0, 1.66 + 0.007 * absf(s.bloom), 0)) * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-s.bloom)), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -1.66, 0))
                var fo: Vector3 = tb * Vector3(0, 0.45, 0) + front_b * Vector3(0, 0, front_d); home = home.interpolate_with(Transform3D(front_b, fo) * Transform3D(Basis.IDENTITY, -Vector3(0, 2.55, 2.42)) * ring_at(i) * pet, smoothstep(0.25, 0.95, w) * s.rig)
        if s.rig > 0.0 or front_on or s.life > 0.0:      # 床に当たる分だけ持ち上げる。背中の輪は、1つのまとまりとして一緒に上げる
            var low_ := 9.0
            var wh := transform * home
            for v in rim(i):
                var w3: Vector3 = wh * (v as Vector3); var hi_ := w3.y - 5.0      # 床の高さは5.0〜5.11。遠い点は、床の形を調べるまでもない
                if hi_ < low_ + 0.11: low_ = minf(low_, w3.y - floor_y.call(w3) if hi_ < 0.5 else hi_)
            var need := maxf(0.0, 0.05 - low_) if not loose.has(i) else 0.0; need_[i] = need; var up := need
            if not front_on: up = maxf(need, ring_up)
            if up > 0.0: home.origin += transform.basis.inverse() * Vector3(0, up, 0)
        homes[i] = home
        if loose.has(i): n.transform = transform.affine_inverse() * (loose[i] as Transform3D) * Transform3D(Basis.IDENTITY, -MID); continue
        n.transform = home
    rods.clear(); var inv_ := global_transform.affine_inverse()
    for q in arms:
        var i: int = q[0]
        if loose.has(i): continue
        var up: bool = s.wall > 0.35 or (i == one_i and s.one > 0.35)
        if up and not q[5]: continue
        var a: Vector3 = inv_ * (parts["handL" if i in [1, 2, 3] else "handR"].global_position if up else parts[q[1]].global_transform * (q[2] as Vector3))
        rods.append(rod(a, shields[i].transform * (q[3] as Vector3), q[4]))
    for i in 8: st.set_instance_transform(i, rods[i] if i < rods.size() and rods[i].basis.z.length() < 4.8 else Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, 3, 0)))
    for k in mats:
        var f: float = mats[k].get_meta("fl", 0.0)
        if f > 0.0: f = maxf(0.0, f - dt * 8.0); mats[k].set_meta("fl", f); mats[k].set_shader_parameter("flash", f * 0.8)
        var pw: float = LAMPS_[k].call() if LAMPS_.has(k) else s.power; var now := Vector2(s.burn, pw)
        if told.get(k) != now: told[k] = now; mats[k].set_shader_parameter("burn", s.burn); mats[k].set_shader_parameter("neutral", 1.0); mats[k].set_shader_parameter("power", pw)      # 変わった時だけ伝える
    var hh: float = s.hub * (0.55 + 0.45 * sin(T * 14.0)); if told.get("heat") != hh: told["heat"] = hh; mats.hub.set_shader_parameter("heat", hh)
var told := {}; var LAMPS_ := {"clamp": func(): return 1.0, "lens": func(): return s.chest, "halo": func(): return s.chest, "face": func(): return s.visor}
## 骨と足だけを、今の角度に合わせる。技の途中で何度も形を確かめる時はこれを使う(背骨・盾・線・色まで毎回やり直すと、1コマの計算が何倍にもなる)
func hip_y() -> float: return 3.12 - 0.62 * s.crouch - 1.02 * s.kneel + 0.02 * sin(T * 1.7) * (1.0 - s.kneel) + 0.22 * s.glide
var nod_out := Vector3.ZERO      # 首のせり出し(胸から見て)。片膝立ちだけで使う
func bend(dt := 0.0) -> void:
    rotation.y = yaw
    var br := sin(T * 1.7); var dead: float = s.kneel
    # 腰: 沈み込みと、滑る時の浮き
    var hy := hip_y()
    var hipb := Basis(Vector3.UP, deg_to_rad(s.turn + s.life * 1.6 * sin(T * 0.9 - 0.5))) * Basis.from_euler(Vector3(deg_to_rad(10.0 * s.crouch + s.lean + 8.0 * s.kneel), 0, 0));      # turn: 腰から回す
    parts.hip.transform = Transform3D(hipb, Vector3(0, hy - 0.025 * s.life * absf(sin(T * 0.9)), s.push) + shove)      # push: 腰を前へ送る(体重を前足へ乗せる)
    for k in BONES:
        var e: Vector3 = ang[k]; if k == "torso": e += Vector3(1.4 * br, s.life * (1.9 * sin(T * 0.83) + 0.9 * sin(T * 1.37 + 1.0)), s.life * (1.3 * sin(T * 0.9 + 0.6))) * (1.0 - dead)
        if k == "head" and s.life > 0.0: e -= Vector3(0.8 * br, s.life * (1.9 * sin(T * 0.83) + 0.9 * sin(T * 1.37 + 1.0)), s.life * (1.3 * sin(T * 0.9 + 0.6))) * (1.0 - dead)      # 目線は残る
        if k == "armL" or k == "armR": e.x += 1.5 * sin(T * 1.7 + 0.8) + s.life * 2.2 * sin(T * (1.13 if k == "armL" else 0.97) + (0.0 if k == "armL" else 1.9))
        if s.life > 0.0 and not manual and (k == "foreL" or k == "foreR"): e.x += 2.0 * sin(T * (1.13 if k == "foreL" else 0.97) - (0.7 if k == "foreL" else -1.2))
        if k == "torso": e += jolt + wince
        elif k == "head": e += (jolt - whip) * -1.5 - jolt * 0.35 + (neck_ - wince) * Vector3(1.5, 1.2, 1.3)
        elif k.begins_with("arm") and manual and wince != Vector3.ZERO: e += Vector3(neck_.x * 0.5, 0, neck_.x * (0.4 if k == "armL" else -0.4)) * (1.0 - s.kneel)
        elif k.begins_with("arm"): e += Vector3(whip.x * 1.1, 0, whip.x * (0.5 if k == "armL" else -0.5))
        parts[k].transform = rest[k] * Transform3D(Basis.from_euler(e * PI / 180.0), nod_out if k == "head" else Vector3.ZERO)
    legs(dt)
func rod(a: Vector3, e: Vector3, w: float) -> Transform3D: var d := e - a; var l := maxf(d.length(), 0.01); var z := d / l; var x := Vector3.UP.cross(z).normalized() if absf(z.y) < 0.95 else Vector3.RIGHT; return Transform3D(Basis(x * w, z.cross(x) * w, z * l), a)
## 盾1枚だけを、体の横を回して前へかざす
func _front(i: int, _home: Transform3D) -> Transform3D: return _path(i, s.one, 0.0, signf(ANG[i]) * 62.0, Vector3(0, 0.62, 2.05), 0.0, 0.62, 1.95)
## かかとを上げた時の足首のずれ。つま先の一番低い所が、床の同じ場所に残るように
var soles := {}
func toe(side: String, deg: float) -> Vector3:
    if not soles.has(side):      # 前後と高さだけで決まるので、横から見た輪郭の点とつま先の点だけを残す(全部の点を毎回調べた時と、答えは同じ)
        var pts := PackedVector2Array(); var tp := Vector3(0, 0, -9); var y0 := 9.0
        for v in Kit.hit(parts["foot" + side].mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
            pts.append(Vector2(v.z, v.y)); y0 = minf(y0, v.y)
            if v.z > tp.z and v.y < -0.2: tp = v
        soles[side] = [Geometry2D.convex_hull(pts), tp, y0]
    var a := deg_to_rad(deg); var ca := cos(a); var sa := sin(a); var y := 9.0; var q: Array = soles[side]; var tip: Vector3 = q[1]
    for v in (q[0] as PackedVector2Array): y = minf(y, v.y * ca - v.x * sa)
    return Vector3(0, float(q[2]) - y, tip.z - (tip.y * sa + tip.z * ca))
func legs(dt: float) -> void:
    for i in 2:
        var f: Dictionary = feet[i]; var side := "L" if i == 0 else "R"; var want := ideal(i)
        if manual: f.t = 1.0      # 足の位置は技の側で決める
        elif s.glide > 0.5:      # 滑る時: 足は床から浮いて後ろへ流れる
            f.loc = (f.loc as Vector3).lerp(transform.affine_inverse() * (want + Vector3(0, 0.34 + 0.05 * sin(T * 9.0 + i), 0) - (vel * 0.055).limit_length(0.42)), 1.0 - exp(-16.0 * dt)); f.p = transform * (f.loc as Vector3); f.t = 1.0; f.yaw = rotation.y      # 体から見た位置で追う。速く動いても置いていかれない
        elif f.t < 1.0:
            f.t = minf(1.0, f.t + dt / 0.30); var q: float = f.t; f.p = (f.from as Vector3).lerp(want, q * q * (3.0 - 2.0 * q)) + Vector3(0, 0.36 * sin(q * PI), 0); f.yaw = lerp_angle(f.yaw, rotation.y, q)
            if f.t >= 1.0: f.land = true
        elif feet[1 - i].t >= 1.0 and ((f.p as Vector3).distance_to(want) > 0.42 or absf(angle_difference(f.yaw, rotation.y)) > 0.5) and s.kneel < 0.1: f.from = f.p; f.t = 0.0
        var inv := transform.affine_inverse(); var ank: Vector3 = inv * (f.p as Vector3); f.loc = ank; var hp: Vector3 = parts.hip.transform * (rest["thigh" + side] as Transform3D).origin
        var l1: float = (rest["shin" + side] as Transform3D).origin.length(); var l2: float = (rest["foot" + side] as Transform3D).origin.length()
        if heel[i] != 0.0: ank += toe(side, heel[i])      # つま先を残して、かかとを上げる
        if s.kneel > 0.0 and i == 1: ank = ank.lerp(Vector3(-0.62, 0.82, -1.05), s.kneel)
        var d := ank - hp; miss[i] = maxf(0.0, d.length() - l1 - l2 + 0.004); var l := clampf(d.length(), 0.4, l1 + l2 - 0.004); var u := d.normalized(); var ca := clampf((l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l), -1.0, 1.0)
        var kx := ((knee if i == 0 or knee_r < -8.0 else knee_r) if manual else 0.0) * (1.0 if i == 0 else -1.0); var fw := (Vector3(kx, 0, 1) - u * u.dot(Vector3(kx, 0, 1))).normalized(); var kn := hp + (u * ca + fw * sqrt(1.0 - ca * ca)) * l1
        var ra: Vector3 = (rest["shin" + side] as Transform3D).origin.normalized(); var rb: Vector3 = (rest["foot" + side] as Transform3D).origin.normalized(); var hb: Basis = parts.hip.transform.basis
        var g1 := Basis(Quaternion(ra, (kn - hp).normalized())); var g2 := Basis(Quaternion(rb, (hp + u * l - kn).normalized()))
        parts["thigh" + side].transform = Transform3D(hb.inverse() * g1, (rest["thigh" + side] as Transform3D).origin)
        parts["shin" + side].transform = Transform3D(g1.inverse() * g2, (rest["shin" + side] as Transform3D).origin)
        var fb := Basis(Vector3.UP, angle_difference(rotation.y, f.yaw)) * Basis(Vector3.RIGHT, 0.55 * s.kneel if i == 1 else 0.35 * s.glide) * Basis(Vector3.RIGHT, deg_to_rad(heel[i])) * Basis.from_euler(limp[i])
        parts["foot" + side].transform = Transform3D(g2.inverse() * fb, (rest["foot" + side] as Transform3D).origin)

## 宙にいる時、足は進む向きと反対へ少し残り、止まると前へ振れて収まる。左右で少し速さを変える
var trail := [Vector3.ZERO, Vector3.ZERO]; var trail_v := [Vector3.ZERO, Vector3.ZERO]
func sway(v: Vector3, dt: float, gain := 0.24, most := 0.42) -> void:
    var want := (-Vector3(v.x, 0, v.z) * gain).limit_length(most)
    for i in 2: var w0: float = [7.4, 6.5][i]; trail_v[i] += ((want - trail[i]) * w0 * w0 - trail_v[i] * 2.0 * 0.42 * w0) * dt; trail[i] += trail_v[i] * dt
func hang(i: int, k := 1.0) -> Vector3: var d: Vector3 = trail[i] * k; return d + Vector3(0, d.length_squared() / 5.6, 0)      # 脚は振り子なので、残した分だけ上がる
