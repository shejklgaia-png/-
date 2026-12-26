extends RefCounted
## ボスHの浮遊砲4機。攻撃の動作は、正面10mの的を囲む隊形で作ってある。ここで隊形を本当の相手の所へ移す。
## 本体のそばにいる間は、本体の動きに遅れて付いてくる。
const PARTS := ["Drone_1", "Drone_2", "Drone_3", "Drone_4"]
const MARK := 10.0
const NOSE := Vector3(0.0, 0.004, 0.815)
const TAIL := Vector3(0.0, 0.0, -0.95)
const RADIUS := 0.33
const HOME_SPEED := 15.0
const GRAVITY := 15.0
const LYING := 0.36
## 機ごとの、相手がいた所(突っ込む直前に決まる)、本体に遅れる分
var goals: Array[Vector3] = []
var _lag: Array[Vector3] = []
## 今の所と速さ
var _seen: Array[Vector3] = []
var _pace: Array[Vector3] = []
## はぐれて戻る途中の機と、力を失って落ちる機。機の番号 -> {at, age} と {at, speed, age}
var _lost := {}
var _loose := {}
var _before: Array[PackedVector3Array] = []
var _spent: Array[bool] = []


func _init() -> void:
    for i in 4:
        goals.append(Vector3.ZERO)
        _lag.append(Vector3.ZERO)
        _seen.append(Vector3.INF)
        _pace.append(Vector3.ZERO)
        _before.append(PackedVector3Array())
        _spent.append(false)


func begin(goal: Vector3) -> void:
    for i in 4:
        goals[i] = goal
        _spent[i] = false


## 突っ込むまでは、相手を少し遅れて追う。
func chase(i: int, goal: Vector3, dt: float) -> void:
    goals[i] += ((goal - goals[i]) * (1.0 - exp(-dt * 6.0))).limit_length(9.0 * dt)


## 技が途中で止まった時。離れている機は、今の所から飛んで戻る。
func recall(actor: Node3D) -> void:
    for i in 4:
        _lost[i] = {"at": actor.whole(PARTS[i]), "age": 0.0}


## 撃破された時。離れている機は、1機ずつ力を失って、その場に落ちる。
func drop(actor: Node3D) -> void:
    _lost.clear()
    for i in 4:
        _loose[i] = {"at": actor.whole(PARTS[i]), "speed": _pace[i].limit_length(9.0), "age": -0.16 * i}


## 本体から離れたままの機がいる。
func astray() -> bool:
    return not _lost.is_empty() or not _loose.is_empty()


## 姿勢を反映した後に呼ぶ。away は攻撃で出ている間、drift は本体の速さ。床に落ちた機の場所を返す。
func settle(actor: Node3D, root: Node3D, away: bool, drift: Vector3, dt: float) -> Array[Vector3]:
    var fallen: Array[Vector3] = []
    for i in 4:
        var at: Transform3D = actor.whole(PARTS[i])
        var yaw: float = root.rotation.y
        if away:
            var spot := (at.origin - root.global_position).rotated(Vector3.UP, -yaw)
            var far := (goals[i] - root.global_position).rotated(Vector3.UP, -yaw)
            var move := Vector3(far.x, 0.0, far.z - MARK) * smoothstep(-0.5, 5.2, spot.z)
            at.origin += move.rotated(Vector3.UP, yaw)
        _lag[i] = _lag[i].lerp(Vector3.ZERO if away else -drift * (0.13 + 0.04 * i), 1.0 - exp(-dt * (5.5 - 0.6 * i)))
        at.origin += _lag[i]
        if _loose.has(i):
            if _tumble(_loose[i], dt):
                fallen.append(_loose[i].at.origin)
            at = _loose[i].at
        elif _lost.has(i):
            if _return(_lost[i], at, root, dt):
                _lost.erase(i)
            else:
                at = _lost[i].at
        if at != actor.whole(PARTS[i]):
            actor.place(PARTS[i], at)
        if _seen[i].is_finite() and dt > 0.0:
            _pace[i] = (at.origin - _seen[i]) / dt
        _seen[i] = at.origin
    return fallen


static func _turned(from: Basis, to: Basis, share: float) -> Basis:
    return Basis(from.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), share))


## 本体のまわりを回り込んで持ち場へ戻る。まっすぐ戻すと胸の中を通ってしまう。着いたら真。
func _return(s: Dictionary, home: Transform3D, root: Node3D, dt: float) -> bool:
    var yaw: float = root.rotation.y
    var here := ((s.at as Transform3D).origin - root.global_position).rotated(Vector3.UP, -yaw)
    var goal := (home.origin - root.global_position).rotated(Vector3.UP, -yaw)
    var far := Vector2(here.x, here.z).length()
    var side := atan2(here.x, here.z)
    var gap := Vector3(angle_difference(side, atan2(goal.x, goal.z)) * maxf(1.0, far), goal.y - here.y, Vector2(goal.x, goal.z).length() - far)
    if gap.length() < 0.06:
        return true
    s.age += dt
    var step := (gap * (1.0 - exp(-dt * 6.5))).limit_length(HOME_SPEED * minf(1.0, s.age * 3.5) * dt)
    side += step.x / maxf(1.0, far)
    far += step.z
    var next := root.global_position + Vector3(sin(side) * far, here.y + step.y, cos(side) * far).rotated(Vector3.UP, yaw)
    var way: Vector3 = next - s.at.origin
    var turn := Basis.looking_at(way.normalized(), Vector3.UP, true) if gap.length() > 1.6 and way.length() > 0.02 else home.basis
    s.at = Transform3D(_turned(s.at.basis, turn, 1.0 - exp(-dt * 9.0)), next)
    return false


## 鼻を下げて落ち、1度だけ小さくはねて横に寝る。床に当たったコマだけ真。
func _tumble(s: Dictionary, dt: float) -> bool:
    s.age += dt
    var at: Transform3D = s.at
    var nose := at.basis * Vector3.BACK
    nose = Vector3(nose.x, 0.0, nose.z).normalized() if absf(nose.y) < 0.98 else Vector3.BACK
    if s.age < 0.0:
        # まだ力が残っている間は、流れながら沈む
        s.speed = (s.speed as Vector3).lerp(Vector3.DOWN * 0.5, 1.0 - exp(-dt * 5.0))
        at.origin += s.speed * dt
        s.at = at
        return false
    var hit := false
    s.speed.y -= GRAVITY * dt
    at.origin += s.speed * dt
    if at.origin.y <= LYING:
        hit = s.speed.y < -2.0
        s.speed = Vector3(s.speed.x * 0.4, -0.24 * s.speed.y if hit else 0.0, s.speed.z * 0.4)
        at.origin.y = LYING
        s.down = true
    var lie := Basis.looking_at(nose, Vector3.UP, true) * Basis(Vector3.BACK, 0.7)
    at.basis = _turned(at.basis, lie if s.has("down") else Basis.looking_at((nose + Vector3.DOWN * 0.8).normalized(), Vector3.UP, true), 1.0 - exp(-dt * (11.0 if s.has("down") else 3.0)))
    s.at = at
    return hit


func nose(actor: Node3D, i: int) -> Vector3:
    return actor.point(PARTS[i], NOSE)


## 突っ込んでいる機の胴が、前のコマから今までに相手の体を通ったか。
func ram(actor: Node3D, i: int, diving: bool, touches: Callable) -> bool:
    var now := PackedVector3Array([actor.point(PARTS[i], TAIL), nose(actor, i)])
    var last := _before[i]
    _before[i] = now if diving else PackedVector3Array()
    if not diving or _spent[i] or last.is_empty():
        return false
    for s in 4:
        var u := (s + 1) / 4.0
        if touches.call(last[0].lerp(now[0], u), last[1].lerp(now[1], u), RADIUS):
            _spent[i] = true
            return true
    return false
