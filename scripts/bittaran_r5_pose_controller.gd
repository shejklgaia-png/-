extends RefCounted
## Adapts the approved R5 pose to SERA battle state without changing GLB keys.
const GROUND_CLIPS: Array[String] = ["Wait", "Idle", "Approach", "Turn", "Turn_R"]
const POSE_LABELS: Array[String] = ["body", "head", "eye",
    "FrontLeg_L", "FrontLowerLeg_L", "FrontHock_L", "FrontFoot_L",
    "FrontLeg_R", "FrontLowerLeg_R", "FrontHock_R", "FrontFoot_R",
    "RearLeg_L", "RearLowerLeg_L", "RearHock_L", "RearFoot_L",
    "RearLeg_R", "RearLowerLeg_R", "RearHock_R", "RearFoot_R"]
const HIPS := {"leg_fl": "FrontLeg_L", "leg_fr": "FrontLeg_R",
    "leg_rl": "RearLeg_L", "leg_rr": "RearLeg_R"}
var previous_root: Transform3D
var root_known: bool = false
var gait_clock: float = 0.0
var previous_clip: String = ""
var previous_phase: String = ""
var transition_seconds: float = 0.0
var source_pose: Dictionary = {}
var head_yaw: float = 0.0
var head_pitch: float = 0.0
var head_bind: Quaternion = Quaternion.IDENTITY
var head_bound: bool = false
var aim_body: float = 0.0
var aim_hip: float = 0.0
var aim_shift: Vector3 = Vector3.ZERO
var key_path: Vector3 = Vector3.ZERO

func _yaw_between(a: Vector3, b: Vector3) -> float:
    if Vector2(a.x, a.z).length_squared() < 0.00001 or (
            Vector2(b.x, b.z).length_squared() < 0.00001):
        return 0.0
    return angle_difference(atan2(a.x, a.z), atan2(b.x, b.z))

func _save_pose(driver: Node3D) -> Dictionary:
    var saved := {}
    for key in POSE_LABELS:
        var n: Node3D = driver.call("marker", key)
        if is_instance_valid(n):
            saved[key] = n.transform
    return saved

func _ease_transition(x: float) -> float:
    x = clampf(x, 0.0, 1.0)
    return x * x * x * (x * (6.0 * x - 15.0) + 10.0)


func _blend_pose(driver: Node3D, q: float) -> void:
    if source_pose.is_empty() or q >= 1.0:
        return
    q = _ease_transition(q)
    for key in source_pose:
        var n: Node3D = driver.call("marker", key)
        if is_instance_valid(n):
            var start: Transform3D = source_pose[key]
            n.transform = start.interpolate_with(n.transform, q)

func reset() -> void:
    root_known = false
    previous_clip = ""
    previous_phase = ""
    gait_clock = 0.0
    source_pose.clear()
    head_yaw = 0.0
    head_pitch = 0.0
    aim_body = 0.0
    aim_hip = 0.0
    aim_shift = Vector3.ZERO

func _look(driver: Node3D, at: Vector3, step: float, allowed: bool) -> void:
    var h: Node3D = driver.call("marker", "head")
    if h == null:
        return
    if not head_bound:
        head_bind = h.quaternion
        head_bound = true
    h.quaternion = head_bind
    var local: Vector3 = h.to_local(at)
    var yaw: float = clampf(atan2(local.x, local.z), -PI/6, PI/6) if allowed else 0.0
    var pitch: float = clampf(
        -atan2(local.y, maxf(0.001, Vector2(local.x, local.z).length())),
        -PI/9, PI/9) if allowed else 0.0
    var response: float = 1.0 - exp(-8.5 * step)
    head_yaw = lerpf(head_yaw, yaw, response)
    head_pitch = lerpf(head_pitch, pitch, response)
    h.quaternion *= Quaternion(Vector3.UP, head_yaw) * Quaternion(Vector3.RIGHT, head_pitch)

func _support_anchors(driver: Node3D, striker: String) -> Dictionary:
    var anchors := {}
    for code in ["fl", "fr", "rl", "rr"]:
        if striker == "leg_" + code:
            continue
        var foot: Node3D = driver.call("marker", "foot_" + code)
        if foot != null:
            anchors[code] = foot.global_transform
    return anchors


func _replant_supports(driver: Node3D, anchors: Dictionary) -> void:
    # Mechanical skeleton: rotate only the existing three ball joints,
    # preserving link lengths. The authored shoe attitude stays planted.
    for raw_code in anchors:
        var code: String = str(raw_code)
        var foot: Node3D = driver.call("marker", "foot_" + code)
        var goal: Transform3D = anchors[code]
        if foot == null:
            continue
        for iteration in range(4):
            if foot.global_position.distance_squared_to(goal.origin) < 0.0001:
                break
            for link in ["hock_", "shin_", "hip_"]:
                var j: Node3D = driver.call("marker", link + code)
                if j == null:
                    continue
                var old_line: Vector3 = foot.global_position - j.global_position
                var goal_line: Vector3 = goal.origin - j.global_position
                if minf(old_line.length_squared(), goal_line.length_squared()) < 0.00001:
                    continue
                var axis: Vector3 = old_line.cross(goal_line)
                if axis.length_squared() < 0.00001:
                    continue
                j.global_basis = Basis(axis.normalized(),
                    minf(old_line.angle_to(goal_line), 0.22)) * j.global_basis
        foot.global_basis = goal.basis


func update(driver: Node3D, actor: Node3D, frame: Dictionary,
        walk: String, fallen: String, fallen_t: float,
        player_pos: Vector3, delta: float) -> void:
    var step: float = maxf(delta, 0.0)
    var pose: Dictionary = frame.get("r5", {})
    var kind: String = str(frame.get("kind", ""))
    var leg: String = str(frame.get("id", ""))
    var clip: String = walk if GROUND_CLIPS.has(walk) else "Idle"
    if root_known and clip == "Turn":
        if _yaw_between(previous_root.basis.z, actor.global_basis.z) > 0.0001:
            clip = "Turn_R"
        elif previous_clip == "Turn_R" and is_zero_approx(
                _yaw_between(previous_root.basis.z, actor.global_basis.z)):
            clip = "Turn_R"
    var phase: String = str(frame.get("phase", ""))
    var t: float = 0.0
    if not fallen.is_empty():
        clip = fallen
        t = fallen_t
        pose = {}
    elif not pose.is_empty():
        clip = str(pose["clip"])
        t = float(pose["t"])
    var changed: bool = clip != previous_clip or (phase == "entry" and previous_phase != "entry")
    if changed:
        source_pose = _save_pose(driver)
        transition_seconds = 0.0
        gait_clock = 0.0
        aim_body = 0.0
        aim_hip = 0.0
        aim_shift = Vector3.ZERO
        key_path = Vector3.ZERO
        if not pose.is_empty():
            driver.call("show_pose", clip, float(pose["contact"]))
            var hip_key: Node3D = driver.call("marker", str(HIPS[leg]))
            var toe_key: Node3D = driver.call("marker", "toe_" + leg.right(2))
            if hip_key != null and toe_key != null:
                key_path = actor.global_basis.inverse() * (toe_key.global_position - hip_key.global_position)
    var actor_xform: Transform3D = actor.global_transform
    if pose.is_empty() and fallen.is_empty():
        var span: float = float(driver.call("clip_length", clip))
        var scale_y: float = maxf(actor_xform.basis.get_scale().y, 0.001)
        if root_known and clip == "Approach":
            var travel: Vector3 = actor_xform.origin - previous_root.origin
            # R5's in-place cycle represents 1.25 model metres of travel.
            gait_clock += Vector2(travel.x, travel.z).length() * span / (1.25 * scale_y)
        elif root_known and (clip == "Turn" or clip == "Turn_R"):
            gait_clock += absf(_yaw_between(previous_root.basis.z,
                actor_xform.basis.z)) * span / deg_to_rad(32.0)
        else:
            gait_clock += step
        t = fposmod(gait_clock, span) if span > 0.0 else 0.0
    root_known = true
    previous_root = actor_xform
    previous_clip = clip
    previous_phase = phase
    transition_seconds += step
    driver.call("show_pose", clip, t)
    # Blend only on entry; an in-progress strike never mixes with gait.
    var blend: float = (float(frame.get("entry_seconds", 0.33))
        if phase == "entry" else (0.34 if clip == "Idle" else 0.28))
    if pose.is_empty():
        _blend_pose(driver, transition_seconds / blend)
    var body: Node3D = driver.call("marker", "body")
    if not pose.is_empty() and body != null:
        var hip: Node3D = driver.call("marker", str(HIPS[leg]))
        if hip != null and bool(pose["track"]):
            var hip_offset: Vector3 = hip.global_position - body.global_position
            var facing := Quaternion(Vector3.UP, aim_body)
            var target_yaw: float = clampf(_yaw_between(hip_offset,
                player_pos - body.global_position), -PI/6, PI/6)
            # Fade tracking velocity towards the authored lock, rather
            # than snapping from full rotation/shift to a frozen angle.
            var time_to_lock: float = (float(pose["lock"]) - t) / maxf(float(pose["lock"]), 0.001)
            var release_ease: float = smoothstep(0.0, 0.16, time_to_lock)
            var response: float = (1.0 - exp(-7.5 * step)) * release_ease
            aim_body = lerpf(aim_body, target_yaw, response)
            facing = Quaternion(Vector3.UP, aim_body)
            var hip_predicted: Vector3 = body.global_position + facing * hip_offset
            var toward_stroke: Vector3 = facing * (actor_xform.basis * key_path)
            var hip_target: float = clampf(_yaw_between(toward_stroke,
                player_pos - hip_predicted), -PI/6, PI/6)
            aim_hip = lerpf(aim_hip, hip_target, response)
            var target_shift: Vector3 = player_pos - (hip_predicted
                + Quaternion(Vector3.UP, aim_hip) * toward_stroke)
            target_shift.y = 0.0
            aim_shift = aim_shift.lerp(target_shift.limit_length(
                1.0 if kind == "stomp" else 0.45), response)
        var weight: float = 1.0
        if phase == "entry":
            weight = _ease_transition(transition_seconds / blend)
        elif phase == "recovery":
            weight = 1.0 - _ease_transition(float(frame["phase_elapsed"])
                / maxf(float(frame["recovery"]), 0.001))
        var plants: Dictionary = _support_anchors(driver, leg)
        driver.call("set_aim", leg, aim_body * weight, aim_hip * weight, aim_shift * weight)
        _replant_supports(driver, plants)
        if phase == "entry":
            _blend_pose(driver, transition_seconds / blend)
        frame["presentation_aim_state"] = "tracking" if bool(pose["track"]) else "fixed"
    _look(driver, player_pos, step, fallen.is_empty())
