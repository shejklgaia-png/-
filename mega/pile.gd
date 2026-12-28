extends RefCounted
## 切れた履帯が、上から前へずり落ちて折り重なった束。場面の座標(機体の進み advance_z を引いた値)で持つ。
## 平らに寝た層 → 折り返し → 次の層、を1本の道としてつなぎ、履板を等間隔に並べる。A・C・E の上を歩く。
const PITCH := 1.2145
const N := 46
const HALF := 3.7                 # 歩ける幅の半分
const TOP := 0.40                 # 板の中心から、足を置く高さまで
## 履帯が切れて崩れ落ちるまでの動き。剛体の鎖で解いた結果(sim/ で計算 → belt.bin)を、場面の座標で30分の1秒ごとに持つ
const SEC := 3.6
## 重い物がぶつかる瞬間 [時刻, 場所, 強さ]
const HITS := [[0.02, Vector3(17.6, 1.0, 38.6), 1.0], [0.21, Vector3(17.4, 6.2, 37.6), 0.35], [0.55, Vector3(17.4, 0.4, 39.6), 0.5], [1.16, Vector3(17.6, 1.0, 45.8), 1.0], [1.62, Vector3(17.8, 2.6, 46.2), 0.6], [2.03, Vector3(17.2, 2.4, 46.0), 0.8], [2.42, Vector3(18.6, 0.6, 50.5), 0.9], [2.85, Vector3(19.4, 0.5, 53.0), 0.7]]
## 両端が折れ曲がった板に替わる番号。折り返しの、歩かない所だけ
const BENT := [14, 17, 29, 32, 35]
## 崩れた時に飛び散って、その場に残る物 [種類, 場所, 向き(度), 大きさ, 飛び出す場所, 飛び出す時刻, 飛ぶ秒数]
const LEFT := [["wheel_x", Vector3(27.9, 0.98, 42.6), Vector3(4, 24, 74), 1.0, Vector3(20.66, 1.75, 34.5), 0.06, 1.15], ["beam_x", Vector3(24.7, 0.62, 40.0), Vector3(3, 28, 9), 1.0, Vector3(21.0, 4.2, 35.8), 0.10, 0.95], ["shoe_h", Vector3(22.6, 0.26, 56.6), Vector3(5, 34, -4), 1.0, Vector3(18, 2.0, 41), 1.16, 0.9], ["shoe_h", Vector3(12.9, 0.24, 55.6), Vector3(-4, 118, 3), 1.0, Vector3(17, 1.5, 40), 0.30, 1.1], ["shoe_h", Vector3(25.6, 0.70, 44.0), Vector3(12, -30, 34), 1.0, Vector3(19, 3.0, 42), 1.62, 0.7],
    ["dirt_x", Vector3(14.4, 0, 52.6), Vector3(0, 74, 0), 1.0, Vector3.ZERO, 2.30, 0.3], ["dirt_x", Vector3(23.6, 0, 45.2), Vector3(0, 82, 0), 0.85, Vector3.ZERO, 1.16, 0.3], ["dirt_x", Vector3(20.6, -0.12, 56.0), Vector3(0, -12, 0), 0.62, Vector3.ZERO, 2.42, 0.25], ["dirt_x", Vector3(25.0, -0.10, 49.6), Vector3(0, 40, 0), 0.5, Vector3.ZERO, 2.03, 0.25]]
## [始点, 終点, 始点の横向き, 終点の横向き]。横向き=板の長い方向
const LAY := {
    "top": [Vector3(17.4, 7.35, 29.6), Vector3(17.4, 7.05, 36.9), Vector3(1, 0, 0), Vector3(1, 0, 0)],
    "A": [Vector3(17.8, 6.75, 38.9), Vector3(18.9, 5.62, 45.6), Vector3(0.99, -0.04, -0.12), Vector3(0.975, -0.10, -0.20)],
    "B": [Vector3(18.5, 4.02, 45.2), Vector3(17.3, 4.75, 41.6), Vector3(0.99, -0.06, -0.10), Vector3(1, -0.02, 0.0)],
    "C": [Vector3(16.9, 3.45, 41.6), Vector3(15.7, 3.12, 50.2), Vector3(0.995, 0.03, 0.09), Vector3(0.975, 0.07, 0.17)],
    "D": [Vector3(16.2, 1.52, 49.8), Vector3(17.8, 2.25, 43.4), Vector3(0.985, 0.05, 0.12), Vector3(1, 0.0, 0.0)],
    "E": [Vector3(18.1, 1.0, 43.2), Vector3(20.1, 0.56, 54.6), Vector3(0.99, -0.02, -0.10), Vector3(0.965, -0.03, -0.24)]}
const ORDER := ["top", "A", "B", "C", "D", "E"]
## 外れて散らばった板: 位置と、向き(度)
const LOOSE := [[Vector3(24.3, 1.75, 47.4), Vector3(8, 82, 58)], [Vector3(26.4, 0.42, 50.2), Vector3(4, 58, 3)], [Vector3(12.0, 1.9, 47.8), Vector3(-6, 95, -52)], [Vector3(11.0, 0.45, 53.0), Vector3(-5, -52, -4)], [Vector3(23.4, 0.9, 42.4), Vector3(20, 76, 14)],
    [Vector3(16.4, 0.40, 58.8), Vector3(3, 27, -2)], [Vector3(27.4, 0.38, 46.0), Vector3(-3, 118, 2)], [Vector3(13.6, 4.75, 43.6), Vector3(24, 34, -13)], [Vector3(9.8, 0.42, 47.5), Vector3(2, 14, 5)]]
var mv := PackedFloat32Array(); var frames := 0; var rel := PackedFloat32Array(); var limp := PackedByteArray()
var P := PackedVector3Array(); var X := PackedVector3Array(); var S := PackedFloat32Array()
var shoes: Array[Transform3D] = []; var tone := PackedColorArray(); var loose: Array[Transform3D] = []; var loose_tone := PackedColorArray()

func _init() -> void:
    for i in ORDER.size():
        var q: Array = LAY[ORDER[i]]
        var n := 24
        for k in n + 1:
            var f := float(k) / n
            _pt(q[0].lerp(q[1], f) + Vector3.UP * (-0.10 * sin(PI * f) if i > 0 else 0.0), q[2].lerp(q[3], f))
        if i + 1 < ORDER.size():
            var z: Array = LAY[ORDER[i + 1]]; var a: Vector3 = q[1]; var d: Vector3 = z[0]; var h := 1.45 if i > 0 else 0.7
            var b: Vector3 = a + (q[1] - q[0]).normalized() * h; var c: Vector3 = d - (z[1] - z[0]).normalized() * h
            for k in range(1, 16):
                var f := k / 16.0; _pt(a.bezier_interpolate(b, c, d, f), q[3].lerp(z[2], f))
    var rng := RandomNumberGenerator.new(); rng.seed = 11
    var total := S[S.size() - 1]
    for i in N:
        var t := at(minf(PITCH * (i + 0.5), total - 0.2))
        var r := 1.0 if i > 7 else 0.15
        var j := Basis.from_euler(Vector3(rng.randf_range(-4.5, 4.5), rng.randf_range(-2.6, 2.6), rng.randf_range(-1.3, 1.3)) * r * PI / 180.0)
        t.basis = t.basis * j; t.origin += t.basis * Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.04, 0.05), 0) * r
        if i == N - 1: t.basis = t.basis * Basis.from_euler(Vector3(-0.22, 0.10, 0)); t.origin.y += 0.10
        shoes.append(t)
    var raw := FileAccess.get_file_as_bytes("res://mega/belt.bin").to_float32_array(); frames = int(raw[1])
    for i in N: limp.append(int(raw[2 + i])); rel.append(raw[2 + N + i])
    mv = raw.slice(2 + N * 2)
    for i in N: if limp[i]: shoes[i] = pose(i, SEC)      # 歩かない折り返しは、落ちたままの向きで残す
    for q in LOOSE: loose.append(Transform3D(Basis.from_euler(q[1] * PI / 180.0), q[0]))
    var all := shoes + loose
    for i in all.size():
        var v := _open(all, i); var m := rng.randf()
        # 土の付き方と錆を1枚ずつ少し変える
        var c := Color(1, 1, 1).lerp(Color(1.18, 0.98, 0.80), 0.55 * m) * lerpf(0.86, 1.10, rng.randf()); c.a = v
        if i < N: tone.append(c)
        else: loose_tone.append(c)

func _raw(i: int, f: int) -> Transform3D:
    var k := (f * N + i) * 7; return Transform3D(Basis(Quaternion(mv[k + 3], mv[k + 4], mv[k + 5], mv[k + 6]).normalized()), Vector3(mv[k], mv[k + 1], mv[k + 2]))
## 崩れ始めてから t 秒の、i 枚目の置き場所
func pose(i: int, t: float) -> Transform3D:
    var f := clampf(t * 30.0, 0.0, frames - 1.0); var a := int(f); return _raw(i, a).interpolate_with(_raw(i, mini(a + 1, frames - 1)), f - a)
func _pt(p: Vector3, x: Vector3) -> void:
    S.append(0.0 if P.is_empty() else S[S.size() - 1] + p.distance_to(P[P.size() - 1])); P.append(p); X.append(x)
## 道のりからその場の向きを返す。z=履帯の後ろ向き、y=板の外側(爪のある側)
func at(d: float) -> Transform3D:
    var k := 1
    while k < S.size() - 1 and S[k] < d: k += 1
    var f := clampf((d - S[k - 1]) / maxf(S[k] - S[k - 1], 0.0001), 0, 1)
    var a := _look(d - 0.45); var b := _look(d + 0.45); var t := (b - a).normalized()
    var x := X[k - 1].lerp(X[k], f).normalized(); var u := t.cross(x).normalized(); x = u.cross(t)
    return Transform3D(Basis(-x, u, -t), P[k - 1].lerp(P[k], f))
func _look(d: float) -> Vector3:
    d = clampf(d, 0.0, S[S.size() - 1])
    var k := 1
    while k < S.size() - 1 and S[k] < d: k += 1
    return P[k - 1].lerp(P[k], clampf((d - S[k - 1]) / maxf(S[k] - S[k - 1], 0.0001), 0, 1))
## 板の外側と裏側のうち、開けている方の空の見え方(0〜1)。横から見た断面で調べる
func _open(all: Array, i: int) -> float:
    var t: Transform3D = all[i]; var best := 0.0
    for sg in [1.0, -1.0]:
        var u: Vector3 = t.basis.y * sg; var un := Vector2(u.z, u.y)
        if un.length() < 0.2: best = maxf(best, 0.8); continue
        un = un.normalized(); var o := Vector2(t.origin.z, t.origin.y) + un * 0.45; var hit := 0.0; var sum := 0.0
        for k in 9:
            var a := deg_to_rad(-76.0 + 19.0 * k); var d := un.rotated(a); var w := cos(a); sum += w; var near := 99.0
            if d.y < -0.02: near = minf(near, -o.y / d.y)
            for j in all.size():
                if absi(j - i) < 2 or absf(all[j].origin.x - t.origin.x) > 5.5: continue
                var c := Vector2(all[j].origin.z, all[j].origin.y); var e := Vector2(all[j].basis.z.z, all[j].basis.z.y) * 0.65
                var h = Geometry2D.segment_intersects_segment(o, o + d * 7.0, c - e, c + e)
                if h != null: near = minf(near, o.distance_to(h))
            hit += w * pow(clampf(near / 7.0, 0, 1), 0.6)
        best = maxf(best, hit / sum)
    return clampf(best, 0.12, 1.0)
## 歩ける面。中心・進む向き・横向き。高さは平面で返す
static func plane(k: String) -> Dictionary:
    var q: Array = LAY[k]; var a: Vector3 = q[0]; var b: Vector3 = q[1]; var x: Vector3 = (q[2] + q[3]).normalized(); var u := (b - a).normalized(); var n := u.cross(x).normalized()
    return {"a": a + n * TOP, "b": b + n * TOP, "x": x, "n": n}
