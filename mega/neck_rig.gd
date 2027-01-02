extends RefCounted
## 首と頭を、重さのある物として動かす。行き先と向きを渡すと、ばねと慣性で追いかけ、行き過ぎて、戻って収まる。
## 顔は「左右・上下・傾き」の3つの角度で持つので、首がどこを通っても顔がねじれない。
## 止まった時は、関節の遊びで跳ね返り、あごと角と装甲板が少し遅れてガタつく(clank)
const IO := Vector3(0, -1.6, 2.6); const TIP := Vector3(0, -1.5, 7.0)      # あごの軸と、あごの先(あごの座標)
var b: Node3D; var on := false; var t := 0.0
var p := Vector3.ZERO; var v := Vector3.ZERO; var to := Vector3.ZERO; var f := 1.0; var z := 0.72      # 手首。機体の座標
var e := Vector3.ZERO; var ev := Vector3.ZERO; var look := Vector3.ZERO; var fe := 1.35; var ze := 0.55      # 顔の向き(左右, 上下, 傾き) 度。上下は下が正
var idle := 1.0; var rail := false; var peak := 0.0; var acc := Vector3.ZERO; var rings: Array = []; var quiet_t := 0.0
var job := 0      # 首を動かしている振り付けの番号。新しい振り付けが始まったら、前の物は手を離す
func take() -> int: job += 1; return job
func _init(boss: Node3D) -> void: b = boss
var keep_roll := false
var _pose_set := false
func begin(soft_entry := false) -> void:
    if on: return
    _pose_set = false
    p = b.at("head"); to = p; v = Vector3.ZERO; var x: Basis = b.xf("head").basis.orthonormalized(); e = Vector3(rad_to_deg(atan2(x.z.x, x.z.z)), rad_to_deg(-asin(clampf(x.z.y, -1, 1))), rad_to_deg(asin(clampf(x.x.y, -1, 1)))); look = Vector3(e.x, e.y, 0); ev = Vector3.ZERO; acc = Vector3.ZERO; peak = 0.0; rail = false; on = true
    # 見上げる開幕では、追視中の傾きが通常の首振りの上限を超える。
    # 同じ Y-X-Z 順で引き継ぎ、ばねで範囲内へ戻してから通常の制限に戻す。
    keep_roll = soft_entry
    if soft_entry: e.z = rad_to_deg(atan2(x.x.y, x.y.y))
    b.s.free = 1.0; b.tweens = b.tweens.filter(func(q): return not q.k in ["neck", "free"])      # 向きは今の顔のまま受け取ったので、最初から全部をこちらで決める
func end() -> void:
    if not on: return
    on = false; b.fq = Quaternion(b.parts.head.transform.basis.orthonormalized()); b.gaze = b.W(b.at("head") + b.xf("head").basis.z.normalized() * 20.0)
static func face(e_: Vector3) -> Basis: return Basis(Vector3.UP, deg_to_rad(e_.x)) * Basis(Vector3.RIGHT, deg_to_rad(e_.y)) * Basis(Vector3.BACK, deg_to_rad(e_.z))
## あごの先を tip へ置く手首の場所
static func wrist(tip: Vector3, e_: Vector3, jaw: float) -> Vector3: var h := face(e_); return tip - h * (IO + Basis(Vector3.RIGHT, deg_to_rad(jaw)) * TIP)
func mouth() -> Vector3: return p + face(e) * (IO + Basis(Vector3.RIGHT, deg_to_rad(b.s.jaw)) * TIP)
## 近い回り方で、向きの目標を決める
func turn(yaw: float, pitch: float, roll := 0.0) -> void: look = Vector3(e.x + wrapf(yaw - e.x, -180.0, 180.0), pitch, roll)
## 決めた道を進む間(食らいつき)。ばねは休ませ、速さだけを渡しておくので、終わった所から勢いがつながる
func put(q: Vector3, dt: float) -> void: rail = true; v = v.lerp((q - p) / maxf(dt, 0.001), 0.6); p = q
## 位置と角度を両方指定したコマだけ、向きのばねも休める。次の追従はこの姿勢から始める。
func put_pose(q: Vector3, angles: Vector3, dt: float) -> void:
    put(q, dt)
    e = angles
    look = angles
    ev = Vector3.ZERO
    _pose_set = true
func free_() -> void: _pose_set = false; rail = false; v = v.limit_length(16.0); to = p
func kick(dv: Vector3, de := Vector3.ZERO) -> void: v += dv; ev += de
func step(dt: float) -> void:
    t += dt; quiet_t += dt
    for q in rings: q.t += dt
    rings = rings.filter(func(q): return q.t < 1.6)
    var fixed_angles := _pose_set
    _pose_set = false
    if not on: return
    var was := v; var k := idle
    var sway := Vector3(0.42 * sin(t * 0.93) + 0.20 * sin(t * 2.17 + 1.0), 0.30 * sin(t * 1.41 + 0.5) + 0.10 * sin(t * 3.30), 0.34 * sin(t * 0.71 + 2.0) + 0.14 * sin(t * 1.90)) * k      # 息づかい。周期の違う波を重ね、同じ動きを繰り返さない
    if not rail:
        for i in 2: var h := dt * 0.5; var w := TAU * f; v += ((to + sway - p) * w * w - v * 2.0 * z * w) * h; p += v * h
    acc = acc.lerp((v - was) / maxf(dt, 0.001), 0.25)
    if not fixed_angles:
        var fwd := Vector3(sin(deg_to_rad(e.x)), 0, cos(deg_to_rad(e.x))); var side := Vector3(fwd.z, 0, -fwd.x)
        # 頭の重さは手首より前にある。上へ引かれると鼻先が遅れて下がり、横へ振られると顔が遅れてついてくる
        var lag := Vector3(clampf(-acc.dot(side) * 0.34, -11, 11), clampf(acc.y * 0.24 - acc.dot(fwd) * 0.10, -10, 10), 0.0)
        var g := look + lag + Vector3(2.6 * sin(t * 0.81 + 0.4) + 1.1 * sin(t * 2.30), 2.0 * sin(t * 1.41 - 0.35) + 0.6 * sin(t * 2.9), 1.0 * sin(t * 0.63 + 1.1)) * k
        for i in 2: var h := dt * 0.5; var w := TAU * fe; ev += ((g - e) * w * w - ev * 2.0 * ze * w) * h; e += ev * h
    if keep_roll and absf(e.z) <= 4.0: keep_roll = false
    if not keep_roll: e.z = clampf(e.z, -4.0, 4.0)
    var sp := v.length(); peak = maxf(peak * (1.0 - 0.6 * dt), sp)      # 大きく動いて止まった所で鳴る
    if peak > 7.0 and sp < peak * 0.16 and quiet_t > 0.7 and not rail: clank(clampf(peak / 26.0, 0.3, 1.0)); peak = 0.0
## ガシャン。軸が止まり、続けて遊びの先のあごと板が鳴る
func clank(k: float) -> void:
    quiet_t = 0.0; rings.append({"t": 0.0, "k": k, "s": 1.0 if rings.size() % 2 == 0 else -1.0}); ev += Vector3(0, 34.0 * k, 0); b.s.shake = maxf(b.s.shake, 0.30 * k)
    if b.snd.is_valid(): b.snd.call("clank", 0.55 + 0.45 * k)
    for q in [["boom", Vector3(0, 1.0, 19.6)], ["arm", Vector3(0, 0.6, 16.4)]]:
        for i in int(2 + 4 * k): b.fx.dust(b.wat(q[0], q[1] + Vector3(randf_range(-1.6, 1.6), 0, 0)), 0.7, 1)
        b.fx.spark(b.wat(q[0], q[1]), Vector3.DOWN * 3.0, int(4 + 8 * k), 6.0)
## 鳴っている間の振れ。hz=速さ, damp=おさまる早さ, lag=遅れ
func ring(hz: float, damp: float, lag := 0.0) -> float:
    var a := 0.0
    for q in rings: var u: float = q.t - lag; if u > 0.0: a += q.k * q.s * exp(-damp * u) * sin(TAU * hz * u)
    return a
