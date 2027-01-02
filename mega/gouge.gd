extends Node3D
## 顔が食らいついて引きずった跡。歯の数だけ溝が走り、両縁の鋼板がめくれ、溝の底が赤く焼けて冷めていく。跡はそのまま甲板に残る
## 自分の -z が引きずる向き、原点が食らいついた所
const Kit = preload("res://mega/mega_kit.gd")
var mat: ShaderMaterial; var t := 0.0; var pull := 0.28; var cool := 1.9; var tips := []; var fx: Node3D; var said := 0
var _v := PackedVector3Array(); var _n := PackedVector3Array(); var _c := PackedColorArray(); var _u := PackedVector2Array(); var _e := PackedVector2Array(); var _z := PackedFloat32Array()
const STEEL := Color(0.72, 0.71, 0.72); const DECK := Color(0.50, 0.485, 0.47); const RAW := Color(0.95, 0.95, 0.97); const HOT := Color(1.0, 0.42, 0.08); const PIT := Color(0.10, 0.09, 0.10)
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, emit := 0.0, layer := 6.0) -> void:
    var n := (c - a).cross(b - a).normalized()
    for p in [a, b, c]:
        _v.append(p); _n.append(n); _c.append(col); _u.append(Vector2(p.x, p.z + p.y) / 4.0); _e.append(Vector2((layer + 0.5) / 8.0, emit)); _z.append_array([9.0, 9.0, 9.0, 0.0])
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, emit := 0.0, layer := 6.0) -> void: tri(a, b, c, col, emit, layer); tri(a, c, d, col, emit, layer)
func face_up(a: Vector3, b: Vector3, c: Vector3, col: Color, emit := 0.0, layer := 6.0) -> void:
    if (c - a).cross(b - a).y >= 0.0: tri(a, b, c, col, emit, layer)
    else: tri(a, c, b, col, emit, layer)
signal step
var slow := false; var done := false      # slow: 狙いが決まった時から、step が来るたびに少しずつ作る
func setup(seed_: int, deep: bool, shared: ShaderMaterial, lift := 0.0) -> void:
    var r := RandomNumberGenerator.new(); r.seed = seed_ * 7919 + 13; var big := 1.0 if deep else 0.82
    for g in [[-1.45, 2.6, 0.24], [-0.70, 3.4, 0.34], [0.05, 3.0, 0.30], [0.70, 2.2, 0.22]]:
        if slow: await step
        var x0: float = g[0] + r.randf_range(-0.10, 0.10); var l: float = g[1] * big * r.randf_range(0.88, 1.1); var w: float = g[2] * (1.18 if deep else 1.0); var n := 11; var z0 := r.randf_range(0.15, 0.55); var bend := r.randf_range(-0.16, 0.16)
        var L := []; var R_ := []
        for i in n + 1:
            var f := float(i) / n; var k := w * (smoothstep(-0.05, 0.10, f) * pow(1.0 - f, 0.55) + 0.02) * r.randf_range(0.86, 1.14); var c := Vector3(x0 + bend * f * f + r.randf_range(-0.02, 0.02), lift, z0 - l * f)
            for s in [-1.0, 1.0]:
                var h := k * r.randf_range(0.34, 0.95); var curl := r.randf() < 0.30 and i > 0 and i < n - 1
                if curl: h = k * r.randf_range(1.3, 2.3)
                var row := [c + Vector3(s * k * 0.66, 0.008, 0), c + Vector3(s * k * 1.0, h * 0.62, 0), c + Vector3(s * k * (1.55 if curl else 1.16), h, r.randf_range(-0.05, 0.05)), c + Vector3(s * k * 1.75, 0.0, 0)]
                if s < 0.0: L.append(row)
                else: R_.append(row)
        for i in n:
            if slow and i % 3 == 2: await step
            var a: Array = L[i]; var b: Array = L[i + 1]; var c: Array = R_[i]; var d: Array = R_[i + 1]; var ht := 1.0
            var f0 := float(i) / n; var lo := smoothstep(0.10, 0.85, f0)      # 溝の底。焼けて黒ずみ、熱はいちばん深い筋にだけ残って、食い込んだ側から先に冷える
            var ac: Vector3 = a[0].lerp(c[0], r.randf_range(0.36, 0.44)); var ca: Vector3 = a[0].lerp(c[0], r.randf_range(0.54, 0.64)); var bd: Vector3 = b[0].lerp(d[0], r.randf_range(0.36, 0.44)); var db_: Vector3 = b[0].lerp(d[0], r.randf_range(0.54, 0.64)); var soot := PIT.lerp(Color(0.24, 0.17, 0.14), 0.3 + 0.5 * lo)
            face_up(a[0], ac, bd, soot, 0.0, 5.0); face_up(a[0], bd, b[0], soot, 0.0, 5.0); face_up(ca, c[0], d[0], soot, 0.0, 5.0); face_up(ca, d[0], db_, soot, 0.0, 5.0)
            var hc := Color(0.40, 0.09, 0.03).lerp(Color(0.98, 0.40, 0.10), lo * lo) if i % 4 != 1 or lo > 0.7 else soot; var hh := ht if hc != soot else 0.0; face_up(ac, ca, db_, hc, hh, 5.0); face_up(ac, db_, bd, hc, hh, 5.0)
            for e in [[a, b, 1.0], [c, d, -1.0]]:
                var p: Array = e[0]; var q: Array = e[1]
                for m in [[0, 1, PIT.lerp(STEEL, 0.35)], [1, 2, RAW], [2, 3, DECK if i % 3 else STEEL]]:
                    if e[2] > 0.0: quad(p[m[0]], q[m[0]], q[m[1]], p[m[1]], m[2])
                    else: quad(p[m[0]], p[m[1]], q[m[1]], q[m[0]], m[2])
                if m_back(p, q): quad(p[2], p[1], q[1], q[2], PIT.lerp(STEEL, 0.5)) if e[2] > 0.0 else quad(p[2], q[2], q[1], p[1], PIT.lerp(STEEL, 0.5))
        tips.append(Vector3(x0 + bend, lift, z0 - l))
    # 食らいついた所: 割れて浮き上がった鋼板と、放射状のひび
    if slow: await step
    var k_ := 9; var st := r.randf() * TAU
    for i in k_:
        if slow and i > 0 and i % 3 == 0: await step
        var a := st + TAU * i / k_ + r.randf_range(-0.2, 0.2); var d := Vector3(cos(a), 0, sin(a)); var s := Vector3(-d.z, 0, d.x); var o := Vector3(-0.35, lift + 0.006, 0.35); var ln := r.randf_range(0.9, 1.7) * big; var w2 := r.randf_range(0.05, 0.10)
        var m := o + d * ln * 0.55 + s * r.randf_range(-0.12, 0.12)
        face_up(o + s * w2, o - s * w2, m + s * w2 * 0.6, PIT, 0.0, 5.0); face_up(o - s * w2, m - s * w2 * 0.6, m + s * w2 * 0.6, PIT, 0.0, 5.0); face_up(m + s * w2 * 0.6, m - s * w2 * 0.6, o + d * ln, PIT, 0.0, 5.0)
        if i % 2 == 0 or deep:      # ひびの間の板が、外へ向かって起き上がる
            var b := a + TAU * 0.5 / k_; var db := Vector3(cos(b), 0, sin(b)); var sb := Vector3(-db.z, 0, db.x); var q0 := o + db * r.randf_range(0.34, 0.5); var q1 := o + db * r.randf_range(0.95, 1.25) * big; var up := Vector3.UP * r.randf_range(0.16, 0.40) * big; var wa := r.randf_range(0.14, 0.20); var wb := r.randf_range(0.24, 0.36)
            var A := q0 - sb * wa + up; var B := q0 + sb * wa * r.randf_range(0.5, 1.1) + up * r.randf_range(0.7, 1.1); var C := q1 + sb * wb; var D := q1 - sb * wb; var T := Vector3.UP * 0.05
            quad(A + T, D + T, C + T, B + T, DECK, 0.0, 2.0); quad(A, A + T, B + T, B, RAW); quad(A, D, D + T, A + T, STEEL); quad(B, B + T, C + T, C, STEEL); quad(A, B, C, D, PIT)
    if slow: await step
    var am := ArrayMesh.new(); var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = _v; arr[Mesh.ARRAY_NORMAL] = _n; arr[Mesh.ARRAY_COLOR] = _c; arr[Mesh.ARRAY_TEX_UV] = _u; arr[Mesh.ARRAY_TEX_UV2] = _e; arr[Mesh.ARRAY_CUSTOM0] = _z
    am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
    var mi := MeshInstance3D.new(); mi.mesh = am; mat = preload("res://mega/mega_kit.gd").copy(shared); mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); scale = Vector3(1, 1, 0.12); done = true
func m_back(p: Array, q: Array) -> bool: return p[2].y > 0.22 or q[2].y > 0.22      # 大きくめくれた所だけ裏も張る
func advance(dt: float) -> void:
    if t >= 0.15 + cool: return
    var was := t
    t += dt
    if was < pull:
        var f := clampf(t / pull, 0.0, 1.0)
        scale.z = lerpf(0.12, 1.0, 1.0 - (1.0 - f) * (1.0 - f))
    var k := clampf(1.0 - (t - 0.15) / cool, 0.0, 1.0)
    mat.set_shader_parameter("power", k * k * (0.92 + 0.08 * sin(t * 31.0)))
    if fx == null: return
    if was < pull:
        # 地面の高さは歯先で決まる。甲板の高さ補正を二度掛けないよう、火花と煙はfxの座標に戻す。
        var to_fx := fx.global_transform.affine_inverse() * global_transform
        for p: Vector3 in tips:
            var tip := to_fx * p
            var dir := (to_fx.basis * Vector3(randf_range(-0.3, 0.3), 0.9, 0.7)).normalized()
            fx.spark(tip + to_fx.basis.y * 0.08, dir, 1, 11.0, tip.y)
    elif t < 1.6 and int(t * 8.0) != int(was * 8.0):
        var p: Vector3 = tips[int(t * 8.0) % tips.size()]
        fx.smoke(fx.to_local(to_global(p * Vector3(1, 1, randf()) + Vector3.UP * 0.1)), 0.16)
