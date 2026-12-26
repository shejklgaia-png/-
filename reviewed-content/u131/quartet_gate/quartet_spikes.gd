extends Node3D
## 本当に飛んでいく大角。相手の体を通って床へ刺さり、綱で1本ずつ引き抜かれ、受け口へ戻る。
const PARTS := {"L": "Spike_L", "R": "Spike_R"}
const TIP := {"L": Vector3(0.136, -1.052, 1.636), "R": Vector3(-0.136, -1.052, 1.636)}
const SPEED := 44.0
const STAB := 0.18
const RADIUS := 0.20
## 2本の間の幅の半分
const SPREAD := 0.30
## 外に出ている角。from 出た所、way 飛ぶ向き、run 止まるまでの長さ、turn 向き、age 飛んだ秒数
var _out := {}
var _cables := {}


func _init() -> void:
    name = "QuartetSpikes"
    var rope := BoxMesh.new()
    rope.size = Vector3(0.07, 0.07, 1.0)
    var tint := StandardMaterial3D.new()
    tint.albedo_color = Color(0.13, 0.15, 0.18)
    tint.roughness = 0.6
    rope.material = tint
    for side: String in PARTS:
        var cable := MeshInstance3D.new()
        cable.mesh = rope
        cable.hide()
        add_child(cable)
        _cables[side] = cable


func fire(actor: Node3D, goal: Vector3, yaw: float) -> void:
    for side: String in PARTS:
        var socket: Transform3D = actor.socket(PARTS[side])
        var chest := goal + Vector3(SPREAD if side == "L" else -SPREAD, 1.0, 0.0).rotated(Vector3.UP, yaw)
        var way := (chest - socket.origin).normalized()
        var now := (socket.basis * (TIP[side] as Vector3)).normalized()
        var length: float = TIP[side].length()
        _out[side] = {"from": socket.origin, "way": way, "turn": Basis(Quaternion(now, way)) * socket.basis, "age": 0.0,
            "run": (socket.origin.y + STAB) / maxf(0.05, -way.y) - length, "stuck": false, "back": -1.0, "last": socket.origin, "at": socket.origin}


## 引き抜き始める。受け口へ着くまでの秒数を渡す。
func pull(side: String, seconds: float) -> void:
    if _out.has(side) and _out[side].back < 0.0:
        _out[side].back = 0.0
        _out[side].time = seconds


## 角を動かし、床へ刺さった所と受け口へ戻った角を返す。姿勢を反映した後に呼ぶ。
func advance(actor: Node3D, dt: float) -> Array[Dictionary]:
    var news: Array[Dictionary] = []
    for side: String in PARTS:
        _cables[side].hide()
        if not _out.has(side):
            continue
        var s: Dictionary = _out[side]
        var socket: Transform3D = actor.socket(PARTS[side])
        var stop: Vector3 = s.from + s.way * s.run
        s.age += dt
        s.last = s.at
        s.at = s.from + s.way * minf(s.run, SPEED * s.age)
        var turn: Basis = s.turn
        if s.back >= 0.0:
            s.back += dt
            var u := clampf(s.back / s.time, 0.0, 1.0)
            # 抜けるまでは少ししか動かず、抜けると一気に巻かれる
            var x := pow(maxf(0.0, (u - 0.14) / 0.86), 1.7)
            s.at = stop.lerp(socket.origin, x) - s.way * 0.10 * minf(1.0, u / 0.14) * (1.0 - x) + Vector3.UP * 0.55 * sin(PI * x) * (1.0 - x)
            turn = Basis(Quaternion(turn.orthonormalized()).slerp(Quaternion(socket.basis.orthonormalized()), x * x * (3.0 - 2.0 * x)))
            if u >= 1.0:
                _out.erase(side)
                news.append({"home": side})
                continue
        elif not s.stuck and s.at == stop:
            s.stuck = true
            news.append({"stab": s.at + s.way * (TIP[side] as Vector3).length(), "way": s.way})
        actor.place(PARTS[side], Transform3D(turn, s.at))
        var gap: Vector3 = s.at - socket.origin
        if gap.length() > 0.3:
            var cable: MeshInstance3D = _cables[side]
            cable.global_transform = Transform3D(Basis.looking_at(gap.normalized()).scaled_local(Vector3(1.0, 1.0, gap.length())), socket.origin + gap * 0.5)
            cable.show()
    return news


## 飛んでいる角が、このコマで相手の体を通ったか。
func hit(touches: Callable) -> bool:
    for side: String in _out:
        var s: Dictionary = _out[side]
        if s.back < 0.0 and not s.stuck and touches.call(s.last, s.at + s.way * (TIP[side] as Vector3).length(), RADIUS):
            return true
    return false


## 技が止まった時は、刺さった角も飛んでいる角もすぐに巻き戻す。
func recall() -> void:
    for side: String in _out:
        pull(side, 0.45)


func clear() -> void:
    _out.clear()
    for cable: MeshInstance3D in _cables.values():
        cable.hide()
