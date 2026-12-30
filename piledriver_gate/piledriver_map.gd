extends RefCounted
## 二段の工事床の地図。低い広場(0m)と、北と西を囲む上の床(3m)、坂2本。床の高さは式で決まり、縁、柵、坂の横では必ず止まる。
## 下りるのは、縁へ向けてはじいた時の自分の跳びだけ。上へは、坂か、打ち込まれた鉄骨を通る。
const Y3 := 3.0; const BODY := 0.55; const EPS := 0.45
const X0 := -20.5; const X1 := 19.0; const Z0 := -20.5; const Z1 := 19.0      # 柵
const EX := -10.0; const EZ := -9.0                                            # 上の床の縁
const RW := [-10.0, 2.5, 14.5]; const RE := [10.0, -9.0, 3.5]                  # 坂: 内側の縁の x、上端の z、下端の z
const HALF := 0.03; const MID := 0.10; const TOP := 0.03
var bridge := Transform3D.IDENTITY; var laid := false; var S0 := 0.0; var S1 := 5.0; var foot := Vector3.ZERO; var low := Vector3.ZERO      # 鉄骨: S0=上の端、S1=床と交わる所
var boss := {"p": Vector3.ZERO, "u": Vector2(0, 1), "h": Vector2(1.9, 1.7)}
static func xz(p: Vector3) -> Vector2: return Vector2(p.x, p.z)
static func hy(p: Vector2) -> float:
	if p.x <= EX and p.y > RW[1]: return Y3 * clampf((RW[2] - p.y) / (RW[2] - RW[1]), 0, 1)
	if p.x >= RE[0] and p.y > RE[1]: return Y3 * clampf((RE[2] - p.y) / (RE[2] - RE[1]), 0, 1)
	return Y3 if p.y <= EZ or p.x <= EX else 0.0
static func inside(p: Vector2, r := BODY) -> bool: return p.x > X0 + r and p.x < X1 - r and p.y > Z0 + r and p.y < Z1 - r
## 立てるか: 柵の内で、体の幅のどこも、足元との段が小さい。坂の横の縁には重ならない
static func ok(p: Vector2, r := BODY) -> bool:
	if not inside(p, r): return false
	if (absf(p.x - RW[0]) < r and p.y > RW[1] - 0.2 and p.y < RW[2]) or (absf(p.x - RE[0]) < r and p.y > RE[1] - 0.2 and p.y < RE[2]): return false
	if racked(p, r): return false
	var h := hy(p)
	for i in 8:
		var a := i * TAU / 8.0
		if absf(hy(p + Vector2(cos(a), sin(a)) * r) - h) > EPS: return false
	return true
## 壁の足元の配管の棚(奥行1.3m)。壁に張り付くと、追うカメラが上の床に隠れるので、離しておく
static func racked(p: Vector2, r: float) -> bool: return (p.y > EZ and p.y < EZ + 1.3 + r and p.x > EX - r and p.x < RE[0]) or (p.x > EX and p.x < EX + 1.3 + r and p.y > EZ and p.y < RW[1] + r)
## 歩く、回避、吹っ飛びの1コマぶん。段と柵では、縁に沿って滑るか、止まる
func step(p: Vector2, v: Vector2) -> Vector2:
	var n := maxi(1, ceili(v.length() / 0.08)); var d := v / n
	for i in n:
		var moved := false
		for c in [d, Vector2(d.x, 0), Vector2(0, d.y)]:
			if c == Vector2.ZERO: continue
			var q: Vector2 = p + c
			if ok(q) and absf(hy(q) - hy(p)) < 0.2 and not blocked(p, q): p = q; moved = true; break
		if not moved: break
	return p
## ボスの体と、低い所の鉄骨。中へ入る向きだけ止める(中から出るのは止めない)
func depth(p: Vector2) -> float:
	var h := hy(p); var out := 0.0; var d: Vector2 = p - xz(boss.p)
	if absf(h - boss.p.y) < 2.2:
		var a: float = absf(d.dot(Vector2(boss.u.y, -boss.u.x))) - boss.h.x; var b: float = absf(d.dot(boss.u)) - boss.h.y; out = maxf(out, -maxf(a, b))
	if laid and absf(h - foot.y) < 1.0:
		var c := Geometry2D.get_closest_point_to_segment(p, xz(foot), xz(low)); out = maxf(out, 0.78 - c.distance_to(p))
	return out
func blocked(p: Vector2, q: Vector2) -> bool: var b := depth(q); return b > 0.0 and b > depth(p)
## 押し出し: ボスが来た時は、横へ少しずつ滑らせる。縁の外へは押さない
func push(p: Vector2, k := 0.14) -> Vector2:
	var b := depth(p)
	if b <= 0.0: return p
	var best := p; var bd := b
	for i in 16:
		var q := p + Vector2(cos(i * TAU / 16), sin(i * TAU / 16)) * minf(k, b + 0.02)
		if ok(q) and absf(hy(q) - hy(p)) < 0.2 and depth(q) < bd - 0.001: bd = depth(q); best = q
	return best
## 縁から下へ跳ぶ: 向いた先の2.2m以内に段があれば、下の床の着く所を返す
func edge_leap(p: Vector2, u: Vector2) -> Dictionary:
	var h := hy(p)
	for a in [0.0, 0.35, -0.35, 0.7, -0.7]:
		var d: Vector2 = u.rotated(a); var s := 0.4
		while s < 2.2:
			if inside(p + d * s) and hy(p + d * s) < h - 1.0:
				for e in [1.3, 1.7, 2.2, 2.8]:
					var q: Vector2 = p + d * (s + e)
					if ok(q) and hy(q) < h - 1.0 and depth(q) <= 0.0: return {"to": "gnd", "land": Vector3(q.x, hy(q), q.y)}
				break
			s += 0.2
	return {}
## 近くの立てる所(鉄骨から下りる時)
func near(p: Vector2, h := -1.0) -> Vector2:
	for r in [0.0, 0.4, 0.8, 1.2, 1.7, 2.3, 3.0, 4.0]:
		for i in 16:
			var q: Vector2 = p + Vector2(cos(i * TAU / 16), sin(i * TAU / 16)) * r
			if ok(q) and depth(q) <= 0.0 and (h < 0.0 or absf(hy(q) - h) < 0.6): return q
	return Vector2(0, 8)
func on_bridge(q: Vector2) -> Vector3: return bridge * Vector3(q.x, -q.y, TOP)
func to_bridge(p: Vector3) -> Vector2: var l := bridge.affine_inverse() * p; return Vector2(l.x, -l.y)
func fit_bridge(q: Vector2) -> Vector2: return Vector2(clampf(q.x, MID - HALF, MID + HALF), clampf(q.y, S0, S1 + 0.4))
## 刺さった鉄骨の、床と交わる所を測る。top: 鉄骨の座標で、上の端
func measure(top: float) -> void:
	var u := -bridge.basis.y.normalized(); var o := bridge * Vector3(0, 0, TOP); S1 = 5.0
	for i in 3: var e := o + u * S1; S1 = (o.y - hy(xz(e))) / -u.y
	S0 = clampf(top, -2.6, S1 - 0.6); foot = o + u * S1; low = o + u * (S1 - 3.0)
static func arc(a: Vector3, b: Vector3) -> Dictionary:
	var rise := b.y - a.y; var d := xz(a).distance_to(xz(b)); return {"h": maxf(0.7 + 0.30 * maxf(rise, 0.0), 0.35), "sec": clampf(0.27 + 0.034 * d + 0.05 * absf(rise), 0.36, 0.80)}
static func on_arc(a: Vector3, b: Vector3, h: float, f: float) -> Vector3: var p := a.lerp(b, f); p.y += h * 4.0 * f * (1.0 - f); return p
