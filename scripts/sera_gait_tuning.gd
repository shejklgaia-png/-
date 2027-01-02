extends "res://scripts/sera_part_tuning.gd"
## モーションスタジオ v91 の autoWalk.gait。装備単位の調整データには混ぜない。
## 長さは mm、角度は度、割合は基準からの増減。腰高の追加分だけ脚ごとに選ぶ。
const GAIT := {
    "roll_wave": 1,
    "blade_roll": -1,
    "blade_yaw": -21,
    "grip_wave": -65,
    "R_elbow": 1,
    "cycle": 15,
    "twist_wave": 1,
    "lean": -23,
    "run_turn": 1,
    "toe_front": 22,
    "blade_pitch": 29,
    "toe_back": -64,
    "L_twist": 1,
    "grip_x": 24,
    "waist_x": -140,
    "waist_z": 180,
    "knee_out": -5,
    "kick": -41,
    "grip_z": -83,
    "grip_y": -150,
    "width": 2,
    "lift": 22,
    "duty": -5,
    "waist": 100,
    "twist": 10,
    "rear_span": 35,
    "rear_bend": 73,
    "knee": 17,
    "front_bend": -32,
    "reach": -82,
    "spk_waist": -85,
    "tal_waist": -100
}

func offset(key: String) -> float:
    return 0.0 if muted else float(GAIT.get(key, 0.0))

# 腰と胸は武器によって別々の方向を向くため、プレイヤーの正面を基準にする。
func axis_change() -> bool:
    return not muted and (GAIT.waist_z != 0.0 or GAIT.waist_x != 0.0 or offset("axis_roll") != 0.0 or offset("axis_pitch") != 0.0)

func axis_pose(forward: Vector3, weight: float) -> Transform3D:
    var front := Vector3(forward.x, 0.0, forward.z).normalized()
    var right := front.cross(Vector3.UP)
    var shift: Vector3 = (front * GAIT.waist_z + right * GAIT.waist_x) * (0.001 * weight)
    var tilt := Basis(front, deg_to_rad(offset("axis_roll") * weight)) * Basis(right, -deg_to_rad(offset("axis_pitch") * weight))
    return Transform3D(tilt, shift)

func apply_gait_height(values: Dictionary) -> void:
    for key: String in ["lift", "bob"]:
        if offset(key) != 0.0:
            values[key] = (100.0 + float(values.get(key, 0.0))) * (1.0 + offset(key) * 0.01) - 100.0

## ネオンの脚は専用計算を維持。既存の歩幅・姿勢補正を通し、通常脚への二重適用を避ける。
func stride_mean() -> float:
    var standard := super.stride_mean()
    if not muted and GAIT.cycle != 0.0 and equipment.call("current_for", "legs") == "NEON":
        return standard * (1.0 + GAIT.cycle * 0.01)
    return standard

func total(slot: String, motion: String, own := false) -> Dictionary:
    var values := super.total(slot, motion, own)
    if not muted and slot == "legs" and motion == "run" and not own and equipment.call("current_for", "legs") == "NEON":
        apply_gait_height(values)
        for key in ["toe_front","toe_back","toe_out","knee_out"]:
            if offset(key) != 0.0:
                values[key] = float(values.get(key, 0.0)) + offset(key)
    return values

# 前傾の補正は今の背骨が傾いている面内で行う。正面の走りの傾きは約42度。
# 同じ値を横走りの背骨にも向け、浅い後ろ走りを直立の反対側まで起こさない。
func _run_torso(lean: float, side: float, twist: float) -> void:
    var torso: Node3D = _joints.Torso
    var neck: Node3D = _joints.Neck
    var head: Node3D = _joints.Head
    var gaze := head.global_basis
    var frame := rig.global_basis.orthonormalized()
    var spine := frame.inverse() * (neck.global_position - torso.global_position).normalized()
    var axis := Vector3.UP.cross(spine)
    var incline := atan2(axis.length(), spine.y)
    var pitch := deg_to_rad(lean)
    if lean < 0.0:
        pitch *= minf(1.0, incline / deg_to_rad(42.0))
    axis = axis.normalized() if axis.length_squared() > 0.000001 else Vector3.LEFT
    var turn := Quaternion(Vector3.UP, -deg_to_rad(twist)) * Quaternion(Vector3.BACK, -deg_to_rad(side)) * Quaternion(axis, pitch)
    var half := Quaternion.IDENTITY.slerp(turn, 0.5)
    _turn_bone(torso, half)
    _turn_bone(_joints.Chest, half)
    _keep(head)
    head.global_basis = gaze

# 本編の部位補正後、接地と腕の干渉回避・二重関節配分の前に加える。
# 時計は走行の1周を共有。停止中の編集でも、前コマに足さず同じ姿勢を再計算する。
func apply(delta: float) -> void:
    var empty := entries.is_empty()
    if empty:
        for slot in _now:
            if not (_now[slot] as Dictionary).is_empty():
                empty = false
                break
    super.apply(delta)
    if muted or equipment == null or rig == null or rig.get_meta("sera_screening_only", false) or not rig._v107_run():
        return
    var motion := motion_key()
    if motion not in ["run", "start", "stop"]:
        return
    if empty and equipment.call("current_for", "legs") == "NEON":
        # 個別補正が0件のときは親の apply が早期終了する。
        _watch_pose(delta)
        _delta = delta
        _present_legs(_legs_target())
    var mix := 1.0
    if motion != "run":
        var moving: RefCounted = rig.get("v107")
        var t: float = moving.transition_time / (moving.START_SECONDS if motion == "start" else moving.STOP_SECONDS)
        mix = smoothstep(0.0, 1.0, t if motion == "start" else 1.0 - t)
    if not rig._run_cut:
        mix *= smoothstep(0.0, maxf(0.00001, rig.blend_duration), rig.blending_for)
    var phase := TAU * fposmod(float(rig.get("clip_time")), 1.0)
    var wave := sin(phase)
    var bounce := cos(phase * 2.0)
    if mix > 0.0:
        _run_torso(mix * (GAIT.lean + offset("pitch_wave") * bounce),
            mix * (offset("side") + GAIT.roll_wave * wave),
            mix * (GAIT.twist + GAIT.twist_wave * wave))
        _present_head({"nod":mix * (offset("nod") + offset("nod_wave") * bounce),
            "turn":mix * (offset("turn") + offset("turn_wave") * wave), "tilt":mix * offset("tilt")})
    if HandRules.swings_greatsword(String(equipment.call("current_for", "weapon_r"))):
        if mix > 0.0:
            _present_two_hands({"grip_x":mix * GAIT.grip_x, "grip_y":mix * (GAIT.grip_y + GAIT.grip_wave * bounce),
                "grip_z":mix * GAIT.grip_z, "blade_pitch":mix * GAIT.blade_pitch,
                "blade_yaw":mix * GAIT.blade_yaw, "blade_roll":mix * GAIT.blade_roll})
    else:
        _swing_arms(phase, mix)
    _clear_floor()
    for bone: Node3D in _saved:
        _shown[bone] = bone.quaternion
    for bone: Node3D in _moved:
        _moved[bone][1] = bone.position

func _swing_arms(phase: float, mix: float) -> void:
    var oscillation := sin(phase + deg_to_rad(offset("arm_phase")))
    var values := {}
    for side: String in ["L", "R"]:
        var wave := oscillation if side == "L" else -oscillation
        values[side + "_swing"] = mix * (offset(side + "_swing") + offset("swing") * wave)
        for name_key in ["_open","_twist","_wrist"]:
            values[side + name_key] = mix * offset(side + name_key)
        if offset("shoulder_wave") != 0.0:
            _turn_bone(_joints["Shoulder_" + side], Quaternion(Vector3.RIGHT, deg_to_rad(mix * offset("shoulder_wave") * wave)))
        var elbow: float = mix * (offset(side + "_elbow") + offset("elbow_wave") * wave)
        if elbow != 0.0:
            var fore: Node3D = _joints["Forearm_" + side]
            _keep(fore)
            var axis := Vector3.DOWN if side == "L" else Vector3.UP
            fore.quaternion = (Quaternion(axis, deg_to_rad(elbow)) * fore.quaternion).normalized()
    super._present_arms(values, "run")

# 足を振る間だけ膝を曲げ直す。足首の方向を保って腿も回し、靴の傾きは元に戻す。
func swing_knee(foot: Node3D, degrees: float, floor_y: float) -> void:
    if degrees == 0.0:
        return
    var shin := foot.get_parent_node_3d()
    var thigh := shin.get_parent_node_3d()
    var boot := foot.global_basis
    var aim := foot.global_position - thigh.global_position
    shin.quaternion = (Quaternion(Vector3.RIGHT, -deg_to_rad(degrees)) * shin.quaternion).normalized()
    var actual := foot.global_position - thigh.global_position
    if actual.length_squared() > 0.000001 and aim.length_squared() > 0.000001:
        var target := aim.normalized()
        # 伸ばすときに靴底が床を突き抜けないよう、足先を少し前後に逃がす。
        var low := (floor_y - thigh.global_position.y) / actual.length()
        if target.y < low and low < 0.0:
            var flat := Vector3(target.x, 0.0, target.z)
            if flat.length_squared() < 0.000001:
                flat = Vector3.FORWARD
            target = flat.normalized() * sqrt(1.0 - low * low) + Vector3.UP * low
        thigh.global_basis = Basis(Quaternion(actual.normalized(), target)) * thigh.global_basis
    foot.global_basis = boot
