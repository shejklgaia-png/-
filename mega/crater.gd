extends "res://mega/gouge.gd"
## 顎が床を突き破って埋まった所の、崩壊した床。
## 自分の +z が顔の向き、原点があごの先。穴の中は床板より下にあるので、「穴の形の中だけ、床の面へ映して描く」方法で見せる(床の板そのものは切らない)
## 手前と後ろの板は踏み抜かれて穴の中へ折れ落ち、横と角の板は外へ大きくめくれる。縁には裂けた鋼が残る。抜けた後は、持ち上がった板が落ちて穴をふさぐ
const PITSH := """shader_type spatial;
render_mode unshaded;
uniform float r[32]; uniform vec2 c; uniform float k = 1.0; uniform vec4 edge = vec4(0.0, 0.0, 0.0, 999.0);
varying vec2 f; varying float d;
void vertex(){      // 穴の中の点を、目から見た線の上で床の面まで持ち上げる。深い所ほど、ほんの少し奥にして前後を保つ
    vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; d = clamp(-VERTEX.y / 3.0, 0.0, 1.0); float h = mix(0.15, 0.11, d);
    vec3 q = eye.y > h + 0.05 && VERTEX.y < h ? mix(eye, VERTEX, (eye.y - h) / (eye.y - VERTEX.y)) : VERTEX; f = q.xz; VERTEX = q;
}
void fragment(){
    vec2 u = f - c; float a = fract(atan(u.y, u.x) / 6.2831853 + 1.0) * 32.0; int i = int(a) % 32; float e = mix(r[i], r[(i + 1) % 32], fract(a)) * k;
    if (length(u) > e || dot(f, edge.xy) > edge.w) discard;
    ALBEDO = COLOR.rgb * mix(1.0, 0.22, smoothstep(0.0, 0.8, d));
}"""
var rim := []; var c0 := Vector2(0, -1.25); var popped := -1.0; var slabs := []; var flaps := []; var pm: ShaderMaterial; var age := 0.0; var rg := RandomNumberGenerator.new(); var wide_ := 1.0; var ex := Vector4(0, 0, 0, 999)
var lit := false      # 穴の中は光を受けない材質なので、向きの明るさを色へ入れておく
func clear_() -> void: _v = PackedVector3Array(); _n = PackedVector3Array(); _c = PackedColorArray(); _u = PackedVector2Array(); _e = PackedVector2Array(); _z = PackedFloat32Array()
func bake_(m: Material) -> MeshInstance3D:
    var am := ArrayMesh.new(); var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = _v; arr[Mesh.ARRAY_NORMAL] = _n; arr[Mesh.ARRAY_COLOR] = _c; arr[Mesh.ARRAY_TEX_UV] = _u; arr[Mesh.ARRAY_TEX_UV2] = _e; arr[Mesh.ARRAY_CUSTOM0] = _z
    am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); var mi := MeshInstance3D.new(); mi.mesh = am; mi.material_override = m; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; clear_(); return mi
## ref から外を向くように張る
func away(q: Array, ref: Vector3, col: Color, layer := 6.0) -> void:
    for i in range(1, q.size() - 1):
        var a: Vector3 = q[0]; var b: Vector3 = q[i]; var c: Vector3 = q[i + 1]; var n := (c - a).cross(b - a)
        if n.length_squared() < 1e-9: continue
        var up := n.dot((a + b + c) / 3.0 - ref) >= 0.0; var cl := col
        if lit: var m := n.normalized() * (1.0 if up else -1.0); cl = col * (0.34 + 0.52 * maxf(0.0, m.dot(Vector3(0.45, 0.75, 0.48))) + 0.14 * maxf(0.0, m.y)); cl.a = 1.0
        if up: tri(a, b, c, cl, 0.0, layer)
        else: tri(a, c, b, cl, 0.0, layer)
const PRIME := Color(0.56, 0.44, 0.36); const RIB := Color(0.62, 0.60, 0.57)
var skin := DECK; var skin_l := 2.0      # 床板の表の色と絵。荷台では、荷台の床と同じ物にする
## 裂けて反った厚い床板。o=付け根 out=伸びる向き l=長さ a0,a1=根元と先の起き上がり(度)。先は裂けてぎざぎざ、裏には錆止めの色と、等間隔の補強の骨が残る
func bent(o: Vector3, out: Vector3, w0: float, w1: float, l: float, a0: float, a1: float, th := 0.16, top := Color(-1, 0, 0), ribs := true) -> void:
    if top.r < 0.0: top = skin
    var s := Vector3(-out.z, 0, out.x); var C := 5 if w0 > 0.9 else 3; var R := 3 if absf(a1 - a0) > 12.0 else 2; var p := o; var rows := []; var un := []; var ns := []; var cs := [o]; var tip := []
    for i in C + 1: tip.append(rg.randf_range(0.45, 1.0) if i % 2 == 0 else rg.randf_range(0.95, 1.45))
    var up0 := out * -sin(deg_to_rad(a0)) + Vector3.UP * cos(deg_to_rad(a0))
    for k in R + 1:
        var a := deg_to_rad(lerpf(a0, a1, pow(float(k) / R, 0.8))); var d := out * cos(a) + Vector3.UP * sin(a); var n := out * -sin(a) + Vector3.UP * cos(a); var w: float = lerpf(w0, w1, float(k) / R); var e := []; var u := []
        if k > 0: p += d * l / R; cs.append(p)
        for i in C + 1:
            var f := -1.0 + 2.0 * i / C; var q := p + s * f * w * 0.5
            if k == R: q += d * (tip[i] - 0.95) * l / R + s * rg.randf_range(-0.10, 0.10) * w
            elif k > 0 and (i == 0 or i == C): q += s * f * rg.randf_range(-0.16, 0.10) * w
            e.append(q); u.append(q - n * th * (1.0 if k < R else 0.7))
        rows.append(e); un.append(u); ns.append(n)
    for k in R:
        var mid: Vector3 = (cs[k] + cs[k + 1]) * 0.5; var n: Vector3 = ((ns[k] as Vector3) + ns[k + 1]).normalized()
        for i in C: away([rows[k][i], rows[k][i + 1], rows[k + 1][i + 1], rows[k + 1][i]], mid - n * 3.0, top, skin_l); away([un[k][i], un[k][i + 1], un[k + 1][i + 1], un[k + 1][i]], mid + n * 3.0, PRIME * (1.0 if (k + i) % 3 else 0.86))
        for i in [0, C]: away([rows[k][i], rows[k + 1][i], un[k + 1][i], un[k][i]], mid, RAW)
    for i in C: away([rows[R][i], rows[R][i + 1], un[R][i + 1], un[R][i]], o, RAW)
    if not ribs or w0 < 1.0: return
    var m := maxi(1, int(w0 / 0.62))      # 裏の骨: 腹板とつば。裂け目の手前で折れて終わる
    for b in m:
        var f := (b + 0.5) / m - 0.5; var last := R if (b + int(w0 * 7.0)) % 3 else R - 1; var h := 0.24
        for k in last:
            var a: Vector3 = cs[k] + s * f * w0 - ns[k] * th; var c: Vector3 = cs[k + 1] + s * f * lerpf(w0, w1, float(k + 1) / R) - ns[k + 1] * th; if k == last - 1: c = a.lerp(c, 0.8)
            var a2: Vector3 = a - ns[k] * h; var c2: Vector3 = c - ns[k + 1] * h * (1.0 if k < last - 1 else 0.55); var md := (a + c + a2 + c2) * 0.25
            for z in [-1.0, 1.0]: away([a + s * 0.025 * z, c + s * 0.025 * z, c2 + s * 0.025 * z, a2 + s * 0.025 * z], md - s * z, RIB * 0.72)
            away([a2 - s * 0.10, a2 + s * 0.10, c2 + s * 0.10, c2 - s * 0.10], md + ns[k] * 2.0, RIB); away([a2 - s * 0.10, a2 + s * 0.10, c2 + s * 0.10, c2 - s * 0.10], md - ns[k] * 2.0, RIB * 0.8)
            if k == last - 1: away([c - s * 0.03, c + s * 0.03, c2 + s * 0.10, c2 - s * 0.10], a, RAW)
## 穴の中を通る管。b が切れた端
func tube(a: Vector3, m: Vector3, b: Vector3, w: float, col: Color, cut_ := true) -> void:
    var P := [a, m, b]; var R := []
    for i in 3:
        var d: Vector3 = (P[mini(i + 1, 2)] - P[maxi(i - 1, 0)]).normalized(); var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized(); var y := x.cross(d); var q := []
        for k in 5: q.append(P[i] + (x * cos(TAU * k / 5.0) + y * sin(TAU * k / 5.0)) * w)
        R.append(q)
    for i in 2: for k in 5: away([R[i][k], R[i][(k + 1) % 5], R[i + 1][(k + 1) % 5], R[i + 1][k]], (P[i] + P[i + 1]) * 0.5, col)
    if cut_: away([R[2][0], R[2][1], R[2][2], R[2][3], R[2][4]], m, RAW)
func inside_(p: Vector3) -> bool: return Vector2(p.x, p.z).dot(Vector2(ex.x, ex.y)) < ex.w - 0.1
func rad(a: float) -> float: var x := fposmod(a / TAU, 1.0) * 32.0; return lerpf(rim[int(x) % 32], rim[(int(x) + 1) % 32], x - floorf(x))
func at_(a: float, k := 1.0, y := 0.0) -> Vector3: var r := rad(a) * k; return Vector3(c0.x + cos(a) * r, y, c0.y + sin(a) * r)
## edge: 甲板の縁までの距離(機体の x の、sx の向き)。縁の外には何も置かない
## 作るのに時間がかかる(スマホで0.1秒ほど)ので、狙いが決まった時から見えない所で少しずつ作る。slow の間は step が来るたびに1区切り進み、
## 間に合わなければ slow を下ろして step を出せば、その場で最後まで作る
func dig(seed_: int, shared: ShaderMaterial, edge := 999.0, yaw := 0.0, wide := 1.0, sx := 1.0, bed := false) -> void:
    pull = 0.0
    if bed: skin = Color(0.46, 0.45, 0.465); skin_l = 4.0
    rg.seed = seed_ * 7919 + 71; wide_ = wide; ex = Vector4(cos(yaw) * sx, sin(yaw) * sx, 0, edge); mat = preload("res://mega/mega_kit.gd").copy(shared); mat.set_shader_parameter("solid", 1.0); mat.set_shader_parameter("wear", 0.4)
    for i in 32:      # 横に長い、角のそろわない穴
        var a := TAU * i / 32.0; var hx := 3.95 * wide; var hz := 2.75 if sin(a) > 0.0 else 2.9; var q := 1.0 / pow(pow(absf(cos(a)) / hx, 3.2) + pow(absf(sin(a)) / hz, 3.2), 1.0 / 3.2); rim.append(q * (rg.randf_range(0.97, 1.09) if i % 2 == 0 else rg.randf_range(0.80, 0.93)))
    # 穴の中: 切れた床板の厚み、折れた梁、暗い底
    clear_(); if slow: await step
    var n := 32; var W1 := Color(0.62, 0.61, 0.63); var W2 := Color(0.21, 0.20, 0.23); var W3 := Color(0.12, 0.11, 0.13); var mid := Vector3(c0.x, -1.4, c0.y)
    for i in n:
        if slow and not bed and i > 0 and i % 8 == 0: await step
        var a := TAU * i / n; var b := TAU * (i + 1) / n
        for q in [[1.0, 0.0, 1.0, -0.20, W1], [1.06, -0.20, 1.0, -1.1, W2], [1.0, -1.1, 0.92, -2.9, W3]]: var s0 := at_(a, q[0], q[1]); var s1 := at_(b, q[0], q[1]); var s2 := at_(b, q[2], q[3]); var s3 := at_(a, q[2], q[3]); var m := mid + Vector3(0, 0, 0); away([s0, s1, s2, s3], ((s0 + s1 + s2 + s3) * 0.25) * 2.0 - m, q[4])
        tri(at_(a, 0.92, -2.9), at_(b, 0.92, -2.9), Vector3(c0.x, -2.9, c0.y), Color(0.09, 0.08, 0.10)); tri(at_(b, 0.92, -2.9), at_(a, 0.92, -2.9), Vector3(c0.x, -2.9, c0.y), Color(0.09, 0.08, 0.10))
    if slow: await step
    for q in [[-2.7, 0.10, 0.80], [-1.75, 0.05, 0.62], [-0.8, 0.30, 1.0], [0.15, 0.0, 0.30], [1.1, 0.12, 0.70], [2.05, 0.3, 1.0], [2.95, 0.2, 0.9]]:      # 前後に通る根太。等間隔。真ん中で折れて垂れる
        for h in [[q[1] - 0.5, 1.0, -1.0], [q[2], -0.9, 1.0]]:
            if slow and h[2] < 0.0: await step
            var z0 := c0.y - 2.6 if h[2] < 0.0 else c0.y + 2.4; var z1: float = lerpf(z0, c0.y, 0.55 + 0.3 * absf(q[1])); beam_(Vector3(q[0] * wide, -0.55, z0), Vector3(q[0] * wide + rg.randf_range(-0.25, 0.25), -0.55 - rg.randf_range(0.5, 1.2), z1))
    if slow: await step
    lit = true
    for q in [[-1.25, -0.62, 0.10, Color(0.62, 0.38, 0.24)], [-0.95, -0.66, 0.07, Color(0.62, 0.38, 0.24)], [0.55, -0.60, 0.12, Color(0.42, 0.42, 0.46)]]:      # 根太を横切る管。裂け目で切れて、垂れている
        if slow and not bed: await step
        for h in [-1.0, 1.0]: var e_: float = rg.randf_range(0.5, 1.5); tube(Vector3(3.9 * h * wide, q[1], c0.y + q[0]), Vector3((e_ + 0.7) * h * wide, q[1] - 0.04, c0.y + q[0]), Vector3(e_ * h * wide, q[1] - rg.randf_range(0.25, 0.7), c0.y + q[0] + rg.randf_range(-0.2, 0.2)), q[2], q[3])
    for i in 7:
        if slow and not bed and i % 2 == 0: await step
        var x_ := rg.randf_range(-3.0, 3.0) * wide; var z_ := c0.y + (2.3 if i % 2 else -2.5); var g := -signf(z_ - c0.y); tube(Vector3(x_, -0.35, z_), Vector3(x_ + 0.1, -0.75, z_ + g * 0.45), Vector3(x_ + rg.randf_range(-0.3, 0.3), -rg.randf_range(1.3, 2.1), z_ + g * rg.randf_range(0.5, 0.9)), 0.045, Color(0.20, 0.20, 0.23) if i % 3 else Color(0.62, 0.38, 0.24))
    lit = false
    for q in [[-1.7, 0.10], [0.2, -0.16]]: beam_(Vector3(-3.7 * wide, -0.95, c0.y + q[0]), Vector3(3.7 * wide, -0.95 + q[1], c0.y + q[0] + 0.2))
    lit = true      # 穴の中へ折れ落ちた床板
    for i in 13:
        if slow and i % 2 == 0: await step
        var a := TAU * (i + rg.randf_range(-0.22, 0.22)) / 13.0; var o := at_(a, 1.05, 0.01); var out := Vector3(cos(a), 0, sin(a)); var fr := sin(a)
        if absf(fr) < 0.45: continue
        var lo := rg.randf_range(14, 30); bent(o, (-out + Vector3(rg.randf_range(-0.25, 0.25), 0, 0)).normalized(), rg.randf_range(1.5, 2.1), rg.randf_range(0.5, 1.2), rg.randf_range(1.2, 1.9) if fr > 0.0 else rg.randf_range(1.0, 1.6), -lo, -lo - rg.randf_range(14, 40), 0.17, Color(0.52, 0.50, 0.50), false)
    lit = false
    if slow: await step
    pm = ShaderMaterial.new(); pm.shader = Kit.paint(PITSH); pm.set_shader_parameter("r", PackedFloat32Array(rim)); pm.set_shader_parameter("c", c0); pm.set_shader_parameter("edge", ex); var pit := bake_(pm); pit.set_meta("sera_no_view_edges", true); pit.extra_cull_margin = 4.0; add_child(pit)
    if slow: await step
    # 縁に残った、裂けた鋼。穴の形がはっきり見えるように、明るい切り口をぐるりと残す
    for i in n:
        var a := TAU * i / n; var b := TAU * (i + 1) / n; var p0 := at_(a, 0.99, 0.02); var p1 := at_(b, 0.99, 0.02); var h := rg.randf_range(0.05, 0.13) if sin(a) > 0.3 else rg.randf_range(0.10, 0.30)
        if not inside_(p0) or not inside_(p1): continue
        var o0 := at_(a, 1.05, 0.02); var o1 := at_(b, 1.05, 0.02); var m := (p0 + p1) * 0.5 * rg.randf_range(0.97, 1.0) + Vector3.UP * h; var c := Vector3(c0.x, 0.0, c0.y)
        away([p0, p1, m], p0 * 2.0 - c, RAW); away([o0, o1, m], c, STEEL)
    for i in 7:      # 外へ散った床板のかけら
        if slow and i % 3 == 0: await step
        var a := TAU * (i + rg.randf_range(-0.35, 0.35)) / 7.0; var o := at_(a, rg.randf_range(1.22, 1.55), 0.10); if not inside_(o * 1.12): continue
        var w := rg.randf_range(0.35, 0.8); bent(o, Vector3(sin(a * 3.7), 0, cos(a * 3.7)), w, w * 0.7, w * 1.1, rg.randf_range(-4, 4), rg.randf_range(4, 26), 0.12, skin, false)
    for i in 11:      # 周りへ走るひびと、浮いた継ぎ目
        var a := TAU * (i + rg.randf_range(-0.3, 0.3)) / 11.0; var o := at_(a, 1.0, 0.018); var d := Vector3(cos(a), 0, sin(a)); var s := Vector3(-d.z, 0, d.x); var ln := rg.randf_range(1.2, 2.8); var m := o + d * ln * 0.5 + s * rg.randf_range(-0.3, 0.3); var w2 := rg.randf_range(0.09, 0.17)
        if not inside_(o + d * ln): continue
        face_up(o + s * w2, o - s * w2, m, PIT, 0.0, 5.0); face_up(m + s * w2 * 0.6, m - s * w2 * 0.6, o + d * ln + s * rg.randf_range(-0.2, 0.2), PIT, 0.0, 5.0)
    add_child(bake_(mat)); if slow: await step
    for q in [[0.16, 2.5, 44, 1.5], [-0.30, 2.2, 62, 1.3], [PI - 0.20, 2.5, 48, 1.5], [PI + 0.28, 2.2, 60, 1.3], [PI * 0.5 + 0.62, 1.7, 26, 1.0], [PI * 0.5 - 0.66, 1.7, 30, 1.0]]:      # 横と角: 外へめくれ上がった大きな板。引かれるたびにあおられる
        var a: float = q[0]; var o := at_(a, 1.0, 0.03); var out := Vector3(cos(a), 0, sin(a) * 0.55).normalized(); if not inside_(o + out * 1.3): continue
        bent(Vector3.ZERO, Vector3(0, 0, -1), q[1], q[1] * rg.randf_range(0.4, 0.7), q[3] * rg.randf_range(0.85, 1.15), 0.0, rg.randf_range(14, 30), 0.17); var mi := bake_(mat); mi.position = o + out * 0.15; add_child(mi); if slow: await step
        flaps.append({"n": mi, "a": float(q[2]) + rg.randf_range(-5, 5), "r": rg.randf_range(-6, 6), "yaw": atan2(-out.x, -out.z), "v": 0.0, "x": 0.0})
    for i in 9:      # くわえ込まれていた床板。抜ける時に落ちて、穴をふさぐ
        var q := Vector3(rg.randf_range(-2.7, 2.7) * wide, 0, c0.y + rg.randf_range(-1.9, 1.7)); if not inside_(q + Vector3(0.8, 0, 0)): continue
        bent(Vector3(0, 0, -0.85), Vector3(0, 0, 1), rg.randf_range(1.2, 1.9), rg.randf_range(0.9, 1.6), rg.randf_range(1.5, 2.3), 0.0, rg.randf_range(-6, 12), 0.15, skin if i % 3 else PRIME, i % 3 == 0); var mi := bake_(mat); mi.visible = false; add_child(mi); if slow and i % 2 == 0: await step
        slabs.append({"n": mi, "p": q + Vector3(0, 0.10 + 0.035 * i, 0), "b": Basis.from_euler(Vector3(rg.randf_range(-0.09, 0.09), rg.randf_range(-3, 3), rg.randf_range(-0.09, 0.09))), "h": rg.randf_range(1.2, 3.2), "w": rg.randf_range(0.0, 0.16), "s": rg.randf_range(-2.4, 2.4)})
    pose_(); done = true
func beam_(a: Vector3, b: Vector3) -> void:
    var u := (b - a).normalized(); var x := u.cross(Vector3.UP).normalized(); var y := x.cross(u); var m := (a + b) * 0.5
    for q in [[0.20, 0.05, 0.16], [0.05, 0.16, 0.0], [0.20, 0.05, -0.16]]:
        var h := []; for e in [a, b]: for s in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: h.append(e + x * q[0] * s[0] + y * (q[1] * s[1] + q[2]))
        for f in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [0, 3, 7, 4]]: away([h[f[0]], h[f[1]], h[f[2]], h[f[3]]], m + y * q[2] + u * u.dot((h[f[0]] + h[f[2]]) * 0.5 - m) * 0.9, Color(0.52, 0.50, 0.53) if f[0] == 2 else Color(0.30, 0.29, 0.32))
func pose_() -> void:
    var up := smoothstep(0.0, 0.10, age)
    for i in flaps.size(): var q: Dictionary = flaps[i]; q.n.basis = Basis(Vector3.UP, q.yaw) * Basis(Vector3.RIGHT, deg_to_rad(lerpf(4.0, q.a, up) + q.x)) * Basis(Vector3.BACK, deg_to_rad(q.r))
    pm.set_shader_parameter("k", lerpf(0.35, 1.0, up) * (1.0 - 0.30 * smoothstep(0.25, 0.6, popped)))
func burst() -> void:
    if popped >= 0.0: return
    popped = 0.0
    for q in flaps: q.v = rg.randf_range(60, 170)
    for q in slabs: q.n.visible = true
func advance(dt: float) -> void:
    age += dt; if popped >= 0.0 and popped > 3.0: return
    for i in flaps.size():
        var q: Dictionary = flaps[i]
        if popped < 0.0: q.x = lerpf(q.x, pull * (14.0 + 5.0 * (i % 3)), 1.0 - exp(-20.0 * dt))      # 引かれるたびに、板があおられる
        else:      # あおられてから、半分だけ寝て止まる
            q.v -= 520.0 * dt; q.x += q.v * dt; var lo: float = -0.45 * q.a
            if q.x < lo: q.x = lo; q.v = -q.v * 0.24 if absf(q.v) > 40.0 else 0.0
    if popped >= 0.0:
        popped += dt
        for q in slabs:
            if q.has("end"): continue
            var t: float = maxf(0.0, popped - q.w); var y: float = maxf(0.0, q.h + 3.0 * t - 11.0 * t * t); var f: float = y / q.h; q.n.transform = Transform3D(q.b * Basis(Vector3(1, 0.2, 0.3).normalized(), q.s * minf(f, 1.0)), q.p + Vector3(0, y, 0))
            if y <= 0.0:
                q["end"] = true
                if fx != null: fx.dust(fx.to_local(to_global(q.p)), 0.8, 3)
    pose_()
## くわえた1枚の床板
static func plate(shared: ShaderMaterial) -> Node3D:
    var q = load("res://mega/crater.gd").new(); q.rg.seed = 5; q.bent(Vector3(0, 0, -1.0), Vector3(0, 0, 1), 2.2, 1.6, 2.3, 0.0, 34.0, 0.18); var m: MeshInstance3D = q.bake_(shared); q.free(); return m
