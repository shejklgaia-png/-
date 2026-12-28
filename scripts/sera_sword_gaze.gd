extends RefCounted
## Display-only policy, sampled in original 24fps source time.
## 槍とレイピアの3段目で、顔の向きを動きの原本に任せる時間。
const SPIN_ENTRY: float = 1.0 / 24.0
const SPIN_END: float = 11.0 / 24.0
const SPIN_RECOVERED: float = 13.0 / 24.0

## 下の present は片手剣、この weight と world_look は槍とレイピア(poke)と、そのほかに使う。
## 片手剣の顔は、3段とも標的を見る（体ごと1回転する3段目は、present の spin で先に回して見つけ直す）。
static func weight(clip: String, at: float, poke := false) -> float:
    if clip in ["melee1", "Melee2"] or (clip == "Melee3" and not poke):
        return 1.0
    if clip != "Melee3":
        return 0.0
    if at < SPIN_ENTRY:
        return 1.0 - smoothstep(0.0, SPIN_ENTRY, at)
    if at <= SPIN_END:
        return 0.0
    return smoothstep(SPIN_END, SPIN_RECOVERED, at)

static func chase_yaw(current: float, desired: float, delta: float) -> float:
    var dt := clampf(delta, 0.0, 0.10)
    var err := wrapf(desired - current, -PI, PI)
    var max_change := deg_to_rad(680.0) * dt
    return wrapf(current + clampf(err * (1.0 - exp(-24.0 * dt)), -max_change, max_change), -PI, PI)

static func world_look(authored: Vector3, yaw: float, aim: Vector3) -> Basis:
    var flat := Vector2(aim.x, aim.z).length()
    var pitch := clampf(atan2(aim.y, flat), -deg_to_rad(6.0), deg_to_rad(6.0))
    var roll := clampf(authored.z * 0.20, -deg_to_rad(4.0), deg_to_rad(4.0))
    return Basis.from_euler(Vector3(pitch, yaw, roll), EULER_ORDER_YXZ)

## ---- 片手剣の3段と戻り ----
## 胸に対して、首と頭がいっしょに回れる範囲。動きの原本(v720)が使っている、いちばん大きい値に合わせた。
const TWIST_MAX := deg_to_rad(80.0)
const LEAN_MAX := deg_to_rad(42.0)
## 胸に対する向きのうち、首が受け持つ割合と、首だけの範囲(縦・横・かしげ)。
const NECK_SHARE := 0.28
const NECK_MAX := Vector3(deg_to_rad(15.0), deg_to_rad(20.0), deg_to_rad(10.0))
## 顔が1秒に回る角度の上限。胸が急に返っても、頭だけがはね返らない。
const FACE_SPEED := deg_to_rad(840.0)
## 1回転する3段目で、顔が胸に対して1秒に回る角度の上限と、顔を反対側へ回し始める、胸から見た相手の角度。
const SPIN_SPEED := deg_to_rad(1500.0)
const SPIN_LEAD := deg_to_rad(145.0)
## 段の始めに、前の首の角度から移る時間と、戻りの終わりに待機へ渡す時間。
const TAKE_OVER := 0.065
const HAND_OVER := 0.10
var _live := false
var _yaw := 0.0
var _face := Quaternion.IDENTITY
var _since := 0.0

func stop() -> void:
    _live = false

## ray は、頭から見る相手への向き。keep が1より小さい時は、その分だけ動きの原本の首と頭へ戻す。
## spin は、体ごと右へ1回転している間(3段目)。相手が真後ろを過ぎたら、顔は体の正面を通って先に反対側へ回り、相手を見つけ直す。
func present(neck: Node3D, head: Node3D, ray: Vector3, delta: float, keep: float, spin := false) -> void:
    var chest: Quaternion = (neck.get_parent() as Node3D).global_basis.get_rotation_quaternion()
    var plain_neck := neck.quaternion
    var plain_head := head.quaternion
    var plain := (chest * plain_neck * plain_head).normalized()
    if not _live:
        _live = true
        _face = plain
        _yaw = Basis(plain).get_euler(EULER_ORDER_YXZ).y
        _since = 0.0
    _since += delta
    _yaw = chase_yaw(_yaw, atan2(-ray.x, -ray.z), delta)
    var pitch := clampf(atan2(ray.y, Vector2(ray.x, ray.z).length()), -deg_to_rad(6.0), deg_to_rad(6.0))
    var wanted := Basis.from_euler(Vector3(pitch, _yaw, 0.0), EULER_ORDER_YXZ).get_rotation_quaternion()
    if spin:
        wanted = chest * _lead_round(chest, Basis.from_euler(Vector3(pitch, atan2(-ray.x, -ray.z), 0.0), EULER_ORDER_YXZ).get_rotation_quaternion(), delta)
    else:
        var away := _face.angle_to(wanted)
        if away > 0.00001:
            wanted = _face.slerp(wanted, minf(1.0, FACE_SPEED * clampf(delta, 0.0, 0.10) / away))
    var turn := reach((chest.inverse() * wanted).normalized())
    _face = (chest * turn).normalized()
    var angles := Basis(Quaternion.IDENTITY.slerp(turn, NECK_SHARE)).get_euler(EULER_ORDER_YXZ).clamp(-NECK_MAX, NECK_MAX)
    var own := Basis.from_euler(angles, EULER_ORDER_YXZ).get_rotation_quaternion()
    neck.quaternion = plain_neck.slerp(own, minf(keep, smoothstep(0.0, TAKE_OVER, _since)))
    var shown := _face if keep >= 1.0 else plain.slerp(_face, keep).normalized()
    head.quaternion = ((chest * neck.quaternion).inverse() * shown).normalized()

## 1回転の間の顔。胸から見た向きのまま動かすので、首の外側(背中側)を通らない。
func _lead_round(chest: Quaternion, aim: Quaternion, delta: float) -> Quaternion:
    var goal := (chest.inverse() * aim).normalized()
    if goal.w < 0.0:
        goal = -goal
    var side := 2.0 * atan2(goal.y, goal.w)
    goal = reach(goal)
    if side > SPIN_LEAD: # 相手が左の真後ろまで来たら、右から先に回す
        goal = Quaternion(Vector3.UP, -TWIST_MAX)
    var now := reach((chest.inverse() * _face).normalized())
    var gap := now.angle_to(goal)
    return now if gap < 0.00001 else now.slerp(goal, minf(1.0, SPIN_SPEED * clampf(delta, 0.0, 0.10) / gap))

## 胸から見た顔の向きを、首の軸まわりのひねりと、そこからの傾きに分けて、届く範囲へ収める。
static func reach(turn: Quaternion) -> Quaternion:
    if turn.w < 0.0:
        turn = -turn
    var twist := Quaternion(0.0, turn.y, 0.0, turn.w)
    if twist.length_squared() < 0.000001:
        return Quaternion.IDENTITY
    twist = twist.normalized()
    var lean := (turn * twist.inverse()).normalized()
    var bent := lean.get_angle()
    if bent > PI:
        bent = TAU - bent
    if bent > LEAN_MAX:
        lean = Quaternion.IDENTITY.slerp(lean, LEAN_MAX / bent)
    var spun := clampf(2.0 * atan2(twist.y, twist.w), -TWIST_MAX, TWIST_MAX)
    return (lean * Quaternion(Vector3.UP, spun)).normalized()
