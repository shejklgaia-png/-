extends RefCounted
## アリエスの四本の蹄を、着いた床の位置に留める。
## 動作どうしを混ぜている間や、動作に無い動きを機体に付けた間は、動作のままの姿勢だと蹄が床を滑る。
## 着いた蹄はその場に残し、ももと膝を折り直して合わせる。残ったずれは、次にその蹄が上がった時か、足を止めた後の踏み直しで戻す。
const LEGS := [
    ["Fore", "ForeHip_L", "ForeKnee_L", "ForeCuff_L", "ForeFetlock_L", "ForeHoof_L"],
    ["Fore", "ForeHip_R", "ForeKnee_R", "ForeCuff_R", "ForeFetlock_R", "ForeHoof_R"],
    ["Rear", "HindHip_L", "HindHock_L", "HindCuff_L", "HindFetlock_L", "HindHoof_L"],
    ["Rear", "HindHip_R", "HindHock_R", "HindCuff_R", "HindFetlock_R", "HindHoof_R"],
]
## 蹄の底の縁。四本とも同じ形
const SOLE: Array[Vector3] = [
    Vector3(-0.2737, -0.2364, -0.0089), Vector3(-0.2249, -0.2364, -0.1966), Vector3(-0.1942, -0.2364, 0.4007), Vector3(-0.1625, -0.2364, -0.2755),
    Vector3(-0.0624, -0.1956, 0.4461), Vector3(-0.0623, -0.2364, 0.4458), Vector3(0.0, -0.2362, -0.2854), Vector3(0.0623, -0.2364, 0.4458),
    Vector3(0.0624, -0.1956, 0.4461), Vector3(0.1625, -0.2364, -0.2755), Vector3(0.1942, -0.2364, 0.4007), Vector3(0.2249, -0.2364, -0.1966), Vector3(0.2737, -0.2364, -0.0089),
]
## この高さより低ければ床に着いている。蹄が SWING の幅を上がるほど、ずれを速く戻す
const TOUCH := 0.009
const SWING := Vector2(0.009, 0.06)
const RECOVER := 15.0
## 動作の蹄の位置へそろえる高さ。これより上は、関節の混ぜ合わせのまま
const NEAR_FLOOR := Vector2(0.05, 0.20)
## 踏み直しを始めるずれ(m, ラジアン)、かける秒数、上げる高さ
const RESTEP := Vector2(0.06, 0.16)
const RESTEP_TIME := 0.24
const RESTEP_LIFT := Vector2(0.045, 0.09)
## 脚が伸びきる手前とみなす、ずれと残りの長さ
const TIGHT := Vector2(0.03, 0.012)
## 一度にこれより大きく離れたら、置き直されたとみなす
const JUMP := 0.5

## 足を止めている(踏み直してよい)
var still := false
## 床をこする演技の間の蹄と、機体ごと滑る間
var loose := {}
var all_loose := false

var _model: Node3D
var _nodes: Array[Array] = []
var _shift: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _spin := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _last: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _head := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## 踏み直しの進み(0〜1、負はしていない)と、始めた時のずれ
var _step := PackedFloat32Array([-1.0, -1.0, -1.0, -1.0])
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _turned := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _low := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])


func setup(model: Node3D, joints: Dictionary) -> bool:
    _model = model
    for names: Array in LEGS:
        var row: Array[Node3D] = []
        for joint: String in names:
            if not joints.has(joint):
                push_error("ARIES: the model lacks the joint " + joint)
                return false
            row.append(joints[joint])
        _nodes.append(row)
    return true


## 今の関節の姿勢での、四本の蹄の位置(モデルの座標)。
func hoofs() -> Array[Transform3D]:
    var found: Array[Transform3D] = []
    for row: Array in _nodes:
        found.append(_base(row[0]) * row[1].transform * row[2].transform * row[4].transform * row[5].transform)
    return found


## 見えている姿勢を控えて新しい動作へつなぐ時に呼ぶ。ずれは控えた姿勢の方に入っている。
func relink() -> void:
    _shift.fill(Vector3.ZERO)
    _spin.fill(0.0)
    _step.fill(-1.0)


func _base(node: Node3D) -> Transform3D:
    var at := node.transform
    var up := node.get_parent() as Node3D
    while up != _model and up != null:
        at = up.transform * at
        up = up.get_parent() as Node3D
    return at


static func _sole(at: Transform3D) -> PackedVector3Array:
    var points := PackedVector3Array()
    for corner in SOLE:
        points.append(at * corner)
    return points


static func _lowest(points: PackedVector3Array) -> float:
    var low := INF
    for p in points:
        low = minf(low, p.y)
    return low


static func _heading(at: Transform3D) -> float:
    return atan2(-at.basis.x.z, at.basis.x.x)


## want: 混ぜ合わせた動作の蹄の位置(モデルの座標)。関節はもう混ぜ合わせた姿勢になっている。
func settle(want: Array[Transform3D], dt: float) -> void:
    var stage := _model.global_transform
    var floor_y := stage.origin.y
    var airborne := 0
    for k in 4:
        if _low[k] > TOUCH or _step[k] >= 0.0:
            airborne |= 1 << k
    for k in 4:
        var row := _nodes[k]
        var base := _base(row[0])
        var hip: Transform3D = base * row[1].transform
        var knee: Transform3D = hip * row[2].transform
        var fetlock: Transform3D = knee * row[4].transform
        var hoof: Transform3D = fetlock * row[5].transform
        # 関節の角度を混ぜると、着いているはずの蹄が浮いたり沈んだりする。床の近くでは蹄の位置どうしの混ぜ合わせに合わせる
        var goal := hoof.interpolate_with(want[k], 1.0 - smoothstep(NEAR_FLOOR.x, NEAR_FLOOR.y, _lowest(_sole(want[k]))))
        goal.origin.y -= minf(0.0, _lowest(_sole(goal)))
        var free := all_loose or loose.has(LEGS[k][5])
        var at := stage * goal
        var lift := 0.0
        if _step[k] >= 0.0:
            _step[k] = minf(1.0, _step[k] + dt / RESTEP_TIME)
            var u := smoothstep(0.12, 0.88, _step[k])
            _shift[k] = _from[k] * (1.0 - u)
            _spin[k] = _turned[k] * (1.0 - u)
            lift = sin(PI * _step[k]) * clampf(_from[k].length() * 0.4, RESTEP_LIFT.x, RESTEP_LIFT.y)
        at = _placed(at, k)
        var sole := _sole(at)
        var low := _lowest(sole) - floor_y
        _low[k] = low
        if lift > 0.0:
            # 動作の方が高く上げていれば、そのまま
            lift = maxf(0.0, lift - low)
        var down := low + lift < TOUCH
        if _step[k] >= 1.0:
            _step[k] = -1.0
        elif down and free:
            _shift[k] *= exp(-dt * 3.0)
            _spin[k] *= exp(-dt * 3.0)
        elif down and not _last[k].is_empty():
            _spin[k] -= angle_difference(_head[k], _heading(at))
            at = _placed(stage * goal, k)
            sole = _sole(at)
            var gap := Vector3.ZERO
            var count := 0
            for i in sole.size():
                if sole[i].y - floor_y < low + 0.006 and _last[k][i].y - floor_y < TOUCH + 0.006:
                    gap += _last[k][i] - sole[i]
                    count += 1
            if count > 0:
                gap = Vector3(gap.x, 0.0, gap.z) / count
                if gap.length() > JUMP:
                    _shift[k] = Vector3.ZERO
                    _spin[k] = 0.0
                else:
                    _shift[k] += gap
            var pair := 1 << k | 1 << (3 - k)
            # 歩いている間も、体に置いていかれて脚が伸びきる前には踏み直す
            var tight := _shift[k].length() > TIGHT.x and _reach(stage.affine_inverse() * _placed(stage * goal, k) * row[5].transform.affine_inverse(), hip) > _length(hip, knee, fetlock) - TIGHT.y
            var busy := 0
            for i in 4:
                busy += (airborne & ~(1 << k)) >> i & 1
            if tight and busy < 2 or still and airborne & ~pair == 0 and (_shift[k].length() > RESTEP.x or absf(_spin[k]) > RESTEP.y):
                _step[k] = 0.0
                _from[k] = _shift[k]
                _turned[k] = _spin[k]
                airborne |= 1 << k
        elif not down and _step[k] < 0.0:
            var back := exp(-dt * RECOVER * smoothstep(SWING.x, SWING.y, low))
            _shift[k] *= back
            _spin[k] *= back
        # 脚が届く所までに収める
        var length := _length(hip, knee, fetlock)
        var foot: Transform3D = row[5].transform.affine_inverse()
        var inside := stage.affine_inverse()
        if _reach(inside * _placed(stage * goal, k) * foot, hip) > length and _reach(goal * foot, hip) <= length:
            var a := 0.0
            var b := 1.0
            var full := _shift[k]
            for i in 7:
                var m := (a + b) * 0.5
                _shift[k] = full * m
                if _reach(inside * _placed(stage * goal, k) * foot, hip) > length:
                    b = m
                else:
                    a = m
            _shift[k] = full * a
        at = _placed(stage * goal, k)
        at.origin.y += lift
        _last[k] = _sole(at) if down else PackedVector3Array()
        _head[k] = _heading(at)
        var local := inside * at
        if local.origin.distance_squared_to(hoof.origin) > 1e-7 or local.basis.x.distance_squared_to(hoof.basis.x) + local.basis.y.distance_squared_to(hoof.basis.y) > 1e-6:
            _bend(row, k, base, hip, knee, fetlock, local * foot, length)


func _placed(at: Transform3D, k: int) -> Transform3D:
    at.basis = Basis(Vector3.UP, _spin[k]) * at.basis
    at.origin += _shift[k]
    return at


static func _length(hip: Transform3D, knee: Transform3D, fetlock: Transform3D) -> float:
    return knee.origin.distance_to(hip.origin) + fetlock.origin.distance_to(knee.origin) - 0.002


static func _reach(fetlock: Transform3D, hip: Transform3D) -> float:
    return fetlock.origin.distance_to(hip.origin)


## 足首を goal に置くように、ももと膝を折り直す。膝の折れる向きは今の姿勢のまま。
func _bend(row: Array, k: int, base: Transform3D, hip: Transform3D, knee: Transform3D, fetlock: Transform3D, goal: Transform3D, length: float) -> void:
    var axis := hip.basis.x.normalized()
    var thigh := knee.origin - hip.origin
    var shin := fetlock.origin - knee.origin
    var a := thigh.length()
    var b := shin.length()
    var aim := goal.origin - hip.origin
    var far := clampf(aim.length(), absf(a - b) + 0.02, length)
    var bent := thigh.signed_angle_to(shin, axis)
    # 前脚の膝は前へ、後脚の飛節は後ろへ出る
    var side := signf(bent) if absf(bent) > 0.02 else (1.0 if k < 2 else -1.0)
    var turn := side * acos(clampf((far * far - a * a - b * b) / (2.0 * a * b), -1.0, 1.0)) - bent
    var fold := Basis(axis, turn)
    var tip := thigh + fold * shin
    var swing := Basis(Quaternion(tip.normalized(), aim.normalized()))
    var new_hip := (swing * hip.basis).orthonormalized()
    var new_knee := (swing * fold * knee.basis).orthonormalized()
    # 足首の帯は、足首の曲がりの半分だけ追う
    var before: Basis = knee.basis.orthonormalized().inverse() * fetlock.basis.orthonormalized()
    var after := new_knee.inverse() * goal.basis.orthonormalized()
    row[1].basis = base.basis.orthonormalized().inverse() * new_hip
    row[2].basis = new_hip.inverse() * new_knee
    row[3].basis = row[3].basis * Basis(Quaternion.IDENTITY.slerp((before.inverse() * after).get_rotation_quaternion(), 0.5))
    row[4].basis = after.orthonormalized()
