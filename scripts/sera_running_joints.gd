extends "res://scripts/sera_split_joints.gd"
# ソーンとスコーピオンの三節脚。手本の接地時計と速度だけを共有し、
# 足首をひとつの連続曲線で運び、前膝と後ろの飛節を同時に解く。
var _feet: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var planned_leg := ""
var _thigh := Vector2.ZERO
var _heading := Vector3.FORWARD

func plan(auto: RefCounted, goals: Array, hips: Vector3, basis: Basis, middle: Vector3, speed: float, stride: Vector3, spread: float) -> void:
    var tune: RefCounted = equipment.part_tuning
    var thorn: bool = equipment.current_for("legs") == "SPK"
    var key := "spk_" if thorn else "tal_"
    var bias: float = tune.offset(key + "split") * 0.01
    var pull: float = tune.offset(key + "drop") * 0.01
    var body: Node3D = rig.get_parent_node_3d()
    var front := -body.global_basis.z
    var axis := front.rotated(Vector3.UP, -deg_to_rad(auto._psi))
    _heading = front.lerp(axis, 0.65).normalized()
    # ターゲットを向く上体と独立して、足・膝・接地幅の基準を移動軸へ回す。
    var yaw := rad_to_deg(stride.signed_angle_to(front, Vector3.UP))
    var goal := wrapf(yaw + 180.0, -180.0, 180.0) if auto._backing else yaw
    var start := rad_to_deg(_heading.signed_angle_to(front, Vector3.UP))
    var mix_axis := smoothstep(0.0, 45.0, absf(yaw))
    var steer := lerpf(start, clampf(goal, -88.0, 88.0), mix_axis)
    var turn: float = steer if is_nan(auto.reverse_steer) else move_toward(auto.reverse_steer, steer, 390.0 * auto._step_time)
    auto.reverse_steer = turn
    var pivot := smoothstep(12.0, 90.0, absf(turn - steer))
    if mix_axis > 0.0 or pivot > 0.0:
        _heading = front.rotated(Vector3.UP, -deg_to_rad(turn))
    var right := _heading.cross(Vector3.UP)
    var length: float = auto.leg
    var travel: float = speed / maxf(0.01, auto._rate)
    # 前進・後退は広く、横移動は従来通り。斜めでは前後成分に応じて混ぜる。
    var along := stride.dot(front)
    var extent := length * along * along * smoothstep(0.0, length * 2.0, travel)
    var floor_y := body.global_position.y + FLOOR_Y
    var shift: Vector3 = tune.axis_pose(front, 1.0).origin * 0.9
    for i in 2:
        var sign_side := -1.0 if i == 0 else 1.0
        var u: float = auto._along_u[i]
        var support: float = auto._long[i]
        var t := clampf((u - support) / (1.0 - support), 0.0, 1.0)
        # 接地中は移動と逆向きに等速。離地・着地の位置と速度がつながる。
        var arch := sin(PI * t) ** 2
        var sweep := cos(PI * t)
        var fore := 0.5 - 0.5 * sweep
        var reach := travel * (support * 0.5 - u + t*t*(3.0-2.0*t))
        # 遊脚の両端で追加変位とその速度がゼロ。蹴り出し側は先に踵を浮かせる。
        var swing := extent * arch * sweep
        reach -= swing * (0.22 + 0.31 * sweep * sweep)
        var toe: float = lerpf(auto.own.toe_back, auto.own.toe_front, fore)
        var bend: float = lerpf(tune.offset("rear_bend"), tune.offset("front_bend"), fore)
        var rise: float = lerpf(auto.own.kick, auto.own.knee, fore)
        var lift: float = length * (0.145 + 0.020 * sweep) * (1.0 + auto.own.lift * 0.01)
        lift += (rise * 0.0005 + bend * 0.00055 + tune.offset("clearance") * 0.001)
        var pitch := deg_to_rad(arch * (toe * 0.24 - sweep * 16.0))
        var boot := Basis(Vector3.UP, -sign_side * deg_to_rad(5.0 + tune.offset("toe_out"))) * Basis(right, Vector3.UP, -_heading) * Basis(Vector3.RIGHT, pitch)
        var hip: Vector3 = hips + basis * (auto._legs[i][0].position - middle)
        var lane: float = spread + float(auto.own.width) + arch * tune.offset("arc") + 2.0 * tune.offset("knee_out")
        reach += tune.offset("reach") * 0.001 - arch * (1.0 - fore) * tune.offset("rear_span") * 0.0012
        var center := rig.global_position + front.cross(Vector3.UP).lerp(right, mix_axis * smoothstep(0.0, 80.0, absf(turn))) * (sign_side * float(auto.half))
        center += shift
        var point := center + stride * reach * (1.0 - 0.70 * pivot) + right * (sign_side * lane * 0.001)
        point.y = floor_y + auto._sole_depth(i, boot) + arch * maxf(0.02, lift)
        point.y += swing * sweep * (1.0 - fore) * (0.13 if thorn else 0.20)
        # 骨盤の偏りや斜め移動でも脚を伸ばし切らない。限界の手前から歩幅を丸める。
        var flat := Vector3(point.x - hip.x, 0.0, point.z - hip.z)
        var radius := sqrt(maxf(0.01, pow(length * (1.21 if thorn else 1.105), 2) - pow(point.y - hip.y, 2)))
        var over := flat.length() - radius * 0.75
        if over > 0.0:
            var room := radius * 0.25
            point -= flat.normalized() * (over - room * tanh(over / room))
        # v89からの追加分。大剣・前進で左右それぞれ1.35倍 / 1.30倍に校正。
        # 接地中はゼロ。低速と横移動では通常の振り幅に滑らかに戻す。
        var scale_pair := Vector2(0.5347702, 0.5435901) if thorn else Vector2(0.3885294, 0.4018173)
        var extra := (1.0 - pivot) * arch * (0.35 - sweep) * scale_pair[i] * (extent / length)
        point += stride * extra
        # 踏み替え中も着地点が左右の中央を越えないよう、足幅をなめらかに確保する。
        var room_side := (point - rig.global_position - shift).dot(right) * sign_side
        var gap := 0.155 * length - room_side
        var ease := 0.04 * length
        if gap > -ease:
            var pad := gap if gap > ease else pow(gap + ease, 2) / (4.0 * ease)
            point += right * (sign_side * pad * smoothstep(0.0, 15.0, absf(yaw)))
        var dist_xz := Vector2(point.x - hip.x, point.z - hip.z)
        var limit := length * (1.215 if thorn else 1.105)
        var edge := limit * 0.85
        if dist_xz.length() > edge:
            var margin := limit * 0.1
            var reduce := dist_xz.length() - edge
            dist_xz = dist_xz.normalized() * (edge + margin * tanh(reduce / margin))
            point.x = hip.x + dist_xz.x
            point.z = hip.z + dist_xz.y
        var safe := sqrt(maxf(0.01, limit * limit - dist_xz.length_squared()))
        var excess := hip.y - point.y - safe
        var smooth := 0.075
        if excess > -smooth and extent > 0.0:
            point.y += (excess if excess > smooth else pow(excess + smooth, 2) / (4.0 * smooth)) * smoothstep(0.0, 0.08, extent / length)
        # 増やした振り幅は主に下の関節に受け持たせ、上の膝の高さを保つ。
        var forward := (point - hip + stride * (swing * (0.19 + 0.24 * sweep * sweep) - extra * 0.4)).dot(_heading) / length
        # 下の軸が前へ出るほど上の軸を低く保つ。前膝の頂点を足先より先に通す。
        var top := 28.0 + 32.0 * forward + arch * (10.0 - 7.0 * sweep)
        top += arch * bend * 0.08
        top += bias * 12.0 - pull * (10.0 + 7.0 * arch * fore)
        _thigh[i] = deg_to_rad(top)
        _feet[i] = Transform3D(boot, point)
        goals[i][0] = point
        goals[i][1] = point.y - floor_y
        goals[i][2] = boot
        goals[i][3] = right
        goals[i][4] = 0.0

func _bend(link: Node3D, limb: Dictionary, side: String, spec: Dictionary, keep_end: bool) -> void:
    var auto: RefCounted = rig.get("auto_run")
    if limb["link"] != "Knee_" or planned_leg == "" or planned_leg != equipment.current_for("legs") or auto == null or not auto.applied() or equipment.part_tuning.muted or equipment.part_tuning.motion_key() != "run":
        super._bend(link, limb, side, spec, keep_end)
        return
    var i := 0 if side == "L" else 1
    var upper: Node3D = _nodes[limb["root"] + side]
    var lower: Node3D = _nodes[limb["bone"] + side]
    var foot: Node3D = _nodes[limb["end"] + side]
    for n: Node3D in [upper,lower,foot]:
        if not _source.has(n):
            _source[n] = n.transform
    var mirror := Vector3(1.0 if i == 0 else -1.0,1,1)
    var near: Vector3 = spec.near * mirror
    var far: Vector3 = spec.far * mirror
    var pivot := lower.position + near
    var middle := far - near
    var tip := foot.position - far
    var a := Vector2(pivot.y, pivot.z)
    var b := Vector2(middle.y, middle.z)
    var c := Vector2(tip.y, tip.z)
    var aim := _feet[i].origin - upper.global_position
    var down := (aim - _heading * aim.dot(_heading)).normalized()
    var plane := Basis(down.cross(_heading).normalized(), -down, -_heading)
    var ankle := Vector2(-aim.dot(down), -aim.dot(_heading))
    # 伸び切りの特異点より手前で大腿の振りを滑らかに足首へ寄せる。
    var dist := maxf(ankle.length(), 0.001)
    var room := b.length() + c.length() - 0.028
    var cone := acos(clampf((a.length_squared() + dist * dist - room * room) / (2.0 * a.length() * dist), -1.0, 1.0))
    var direction := Vector2.LEFT.angle_to(ankle)
    var offset := _thigh[i] - direction
    var above := offset - cone
    var below := offset + cone
    var angle := direction + 0.5 * (sqrt(below * below + 0.025) - sqrt(above * above + 0.025))
    var knee := Vector2.LEFT.rotated(angle) * a.length()
    var line := ankle - knee
    # 飛節は常に後方の解。脚をたたむ途中でも曲げる向きが切り替わらない。
    var arc := acos(clampf((line.length_squared() + b.length_squared() - c.length_squared()) / (2.0 * b.length() * maxf(0.001, line.length())), -1.0, 1.0))
    var hock := line.normalized().rotated(-arc) * b.length()
    var thigh_angle := a.angle_to(knee)
    var first := Basis(Vector3.RIGHT, b.angle_to(hock) - thigh_angle)
    var total := Basis(Vector3.RIGHT, c.angle_to(line - hock) - thigh_angle)
    upper.global_basis = plane * Basis(Vector3.RIGHT, thigh_angle)
    link.transform = Transform3D(first, pivot - first * near)
    lower.position = pivot + first * middle - total * far
    lower.quaternion = total.get_rotation_quaternion()
    foot.global_basis = _feet[i].basis
