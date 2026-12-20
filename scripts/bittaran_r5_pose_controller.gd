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

# R5's in-place footfall order (Turn_R starts two beats later).
const FOOT_ORDER := ["fl", "rr", "fr", "rl"]
const GAITS := ["Approach", "Turn", "Turn_R"]
var home: Dictionary = {}
var planted: Dictionary = {}
var landing: Dictionary = {}
var displayed: Dictionary = {}
var stride_phase := 0.0
var lift_blend := 1.0
var plant_origin_known := false

# Wait may be presented before the first AI tick. Store only that root;
# do not start the chassis clock, look response, or an animation blend.
func prime_root(actor: Node3D) -> void:
    if not root_known and is_instance_valid(actor):
        previous_root = actor.global_transform
        plant_origin_known = true

func _forget_plants() -> void:
    planted.clear()
    landing.clear()
    displayed.clear()
    stride_phase = 0.0

func _stride(actor: Transform3D, clip: String, span: float) -> float:
    var travel := actor.origin - previous_root.origin
    travel.y = 0.0
    var yaw := _yaw_between(previous_root.basis.z, actor.basis.z)
    var local := actor.basis.inverse() * travel
    # A curved path also moves the outside feet sideways. Pace the same
    # authored clip to their reach. A lateral step needs slightly more room.
    var forward := (local.length() + absf(local.x) * 0.08) / 1.25
    var turn := absf(yaw) / deg_to_rad(32.0)
    var advance := sqrt(forward * forward + turn * turn + 0.72 * forward * turn)
    # No root delta exists on first presentation or after a warp. Wait
    # for the first measurable travel before choosing the leading foot.
    var starting := not GAITS.has(previous_clip) or (stride_phase == 0.0 and landing.is_empty())
    if clip != previous_clip or starting:
        # A switch in midair must not jump between the two authored lifts.
        lift_blend = 0.0
        if not starting:
            var last := 0.545 if previous_clip == "Approach" else 0.46
            lift_blend = last / (0.545 if clip == "Approach" else 0.46)
    if starting:
        # A rear foot must be released early enough when starting from rest.
        var left_first := local.x > 0.00001 if absf(local.x) > 0.00001 else yaw > 0.0001
        stride_phase = 0.25 if local.z > 0.00001 else 0.0
        if left_first:
            stride_phase += 0.5
        if not displayed.is_empty():
            planted = displayed.duplicate()
    stride_phase = fposmod(stride_phase + advance, 1.0)
    for i in 4:
        var code: String = FOOT_ORDER[i]
        var a := fposmod(stride_phase - 0.25 * i, 1.0)
        if a < 0.215 and not landing.has(code) and advance > 0.000001:
            # Predict halfway through the following stance ONCE, while
            # airborne. Do not chase the moving root after the shoe lands.
            var frames := (0.6075 - a) / advance
            var angle := yaw * frames
            var pose := Transform3D(Basis(Vector3.UP, angle) * actor.basis,
                actor.origin + (travel * frames).rotated(Vector3.UP, angle * 0.5))
            landing[code] = pose * (home[code] as Transform3D)
        elif a >= 0.215 and landing.has(code):
            planted[code] = landing[code]
            landing.erase(code)
    return fposmod(stride_phase + (0.5 if clip == "Turn_R" else 0.0), 1.0) * span

func _sole_goal(driver: Node3D, code: String, phase: float, moving: bool, weight: float) -> Transform3D:
    var goal: Transform3D = planted[code]
    var foot: Node3D = driver.call("marker", "foot_" + code)
    if moving and phase < 0.215:
        if landing.has(code):
            # Same ramp/traverse/brake as R5's airborne transfer.
            var end: Transform3D = landing[code]
            var dist := goal.origin.distance_to(end.origin) / maxf(goal.basis.get_scale().y * 1.25, 0.001)
            var edge := lerpf(0.035, 0.014, smoothstep(1.01, 1.30, dist))
            var u := clampf((phase - edge) / (0.215 - 2.0 * edge), 0.0, 1.0)
            var r := minf(u, 1.0 - u)
            var f := (r * r / 0.36 if r < 0.18 else r - 0.09) / 0.82
            goal = goal.interpolate_with(end, f if u <= 0.5 else 1.0 - f)
        var floor_y: float = (previous_root * (home[code] as Transform3D)).origin.y
        var rise := foot.global_position.y - floor_y
        var lift := lerpf(lift_blend, 1.0, weight)
        if lift_blend == 0.0:
            lift = maxf(lift, smoothstep(0.0, 0.04, phase))
        goal.origin.y = maxf(floor_y + rise * lift, lerpf(goal.origin.y, floor_y, weight))
    elif not moving or goal.origin.y > foot.global_position.y:
        # Decelerating airborne shoes settle vertically. A planted foot
        # must not slide sideways to recover the neutral stance.
        goal.origin.y = lerpf(goal.origin.y, foot.global_position.y, weight)
    return goal

# Keep millimetre corrections even for small angular changes.
func _align(a: Vector3, b: Vector3) -> Quaternion:
    var c := a.cross(b)
    var w := a.length() * b.length() + a.dot(b)
    if w < 0.000001:
        return Quaternion(a.normalized(), b.normalized())
    return Quaternion(c.x, c.y, c.z, w).normalized()

func _place_sole(driver: Node3D, code: String, goal: Transform3D) -> void:
    var hip: Node3D = driver.call("marker", "hip_" + code)
    var knee: Node3D = driver.call("marker", "shin_" + code)
    var foot: Node3D = driver.call("marker", "foot_" + code)
    # Rotate the hip and knee around the existing authored bend plane.
    # Treat shin + hock as one chord: the third joint keeps its keyed bend.
    var upper := knee.global_position - hip.global_position
    var reach := foot.global_position - hip.global_position
    var target := goal.origin - hip.global_position
    var l1 := upper.length()
    var l2 := (reach - upper).length()
    var d := clampf(target.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
    var axis := target.normalized()
    var pole := (_align(reach, axis) * upper).slide(axis).normalized()
    var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
    var next := axis * along + pole * sqrt(maxf(0.0, l1 * l1 - along * along))
    hip.global_basis = Basis(_align(upper, next)) * hip.global_basis
    var lower := foot.global_position - knee.global_position
    knee.global_basis = Basis(_align(lower, axis * d - next)) * knee.global_basis
    foot.global_basis = goal.basis

# Ground only the striking foot. The authored XZ path and foot basis
# are preserved; the existing two-link solver adjusts the hip/knee with
# fixed bone lengths, after torso/shoulder aim and the support-leg solve.
func _plant_sweep_sole(driver: Node3D, code: String, weight: float) -> void:
    if weight <= 0.0:
        return
    var foot: Node3D = driver.call("marker", "foot_" + code)
    var box: AABB = driver.call("render_world_box", "foot_" + code)
    if foot == null or not box.has_volume():
        return
    var goal: Transform3D = foot.global_transform
    goal.origin.y -= box.position.y * weight
    _place_sole(driver, code, goal)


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
    plant_origin_known = false
    home.clear()
    _forget_plants()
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
    var leg_time := -1.0
    var grounded := pose.is_empty() and fallen.is_empty()
    var moving := GAITS.has(clip)
    if home.is_empty() and grounded:
        driver.call("show_pose", "Wait", 0.0)
        for code in FOOT_ORDER:
            var foot: Node3D = driver.call("marker", "foot_" + code)
            home[code] = actor_xform.affine_inverse() * foot.global_transform
    if grounded:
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
        var continuous := (root_known or plant_origin_known) and (
            actor_xform.origin.distance_to(previous_root.origin) <= 1.5 and
            absf(_yaw_between(previous_root.basis.z, actor_xform.basis.z)) <= 0.5)
        if not continuous:
            _forget_plants()
        if moving and span > 0.0:
            if planted.is_empty():
                var start := previous_root if continuous else actor_xform
                for code in FOOT_ORDER:
                    planted[code] = start * (home[code] as Transform3D)
            if continuous:
                leg_time = _stride(actor_xform, clip, span)
        elif not moving and GAITS.has(previous_clip):
            planted = displayed.duplicate()
            landing.clear()
    elif not planted.is_empty():
        _forget_plants()
    plant_origin_known = false
    root_known = true
    previous_root = actor_xform
    previous_clip = clip
    previous_phase = phase
    transition_seconds += step
    driver.call("show_pose", clip, t)
    if leg_time >= 0.0 and not is_equal_approx(leg_time, t):
        # Keep the original chassis and head clock (also used by part bounds).
        # Only the legs use the contact-safe phase, via the same absolute clip.
        var chassis: Node3D = driver.call("marker", "body")
        var original := chassis.transform
        driver.call("show_pose", clip, leg_time)
        chassis.transform = original
    # Blend only on entry; an in-progress strike never mixes with gait.
    var blend: float = (float(frame.get("entry_seconds", 0.33))
        if phase == "entry" else (0.34 if clip == "Idle" else 0.28))
    if pose.is_empty():
        if grounded and not planted.is_empty():
            for i in 4:
                var code: String = FOOT_ORDER[i]
                displayed[code] = _sole_goal(driver, code, fposmod(stride_phase - 0.25 * i, 1.0),
                    moving and leg_time >= 0.0, _ease_transition(transition_seconds / blend))
        _blend_pose(driver, transition_seconds / blend)
        if grounded:
            for code in displayed:
                _place_sole(driver, code, displayed[code])
    var body: Node3D = driver.call("marker", "body")
    if not pose.is_empty() and body != null:
        var hip: Node3D = driver.call("marker", str(HIPS[leg]))
        if hip != null and bool(pose["track"]):
            var hip_offset: Vector3 = hip.global_position - body.global_position
            var facing := Quaternion(Vector3.UP, aim_body)
            var target_yaw: float = clampf(_yaw_between(hip_offset,
                player_pos - body.global_position), -PI/6, PI/6)
            # Stomp and flick remain responsive right up to release;
            # their final aim is retained for the entire committed stroke.
            # The sweep keeps its original gradual lock-in.
            var response: float = 1.0 - exp(-24.0 * step)
            if kind == "sweep":
                var time_to_lock: float = (float(pose["lock"]) - t) / maxf(float(pose["lock"]), 0.001)
                response = (1.0 - exp(-7.5 * step)) * smoothstep(0.0, 0.16, time_to_lock)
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
        if kind == "sweep":
            _plant_sweep_sole(driver, leg.right(2), float(pose.get("sweep_ground_weight", 0.0)))
        if phase == "entry":
            _blend_pose(driver, transition_seconds / blend)
        frame["presentation_aim_state"] = "tracking" if bool(pose["track"]) else "fixed"
    _look(driver, player_pos, step, fallen.is_empty())
