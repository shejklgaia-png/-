extends RefCounted
## Puts the authored R5 clips on the arena floor. A sole that stands keeps its
## spot in the world, the striking leg is carried to SERA and falls where the
## aim was locked, and the hull always plays the clip second for second.
const R5Timing = preload("res://scripts/bittaran_r5_timing.gd")
const BittaranTuning = preload("res://scripts/bittaran_tuning.gd")
const GROUND_CLIPS: Array[String] = ["Wait", "Idle", "Approach", "Turn", "Turn_R"]
const POSE_LABELS: Array[String] = ["body", "head", "eye", "dorsal",
    "FrontLeg_L", "FrontLowerLeg_L", "FrontHock_L", "FrontFoot_L",
    "FrontLeg_R", "FrontLowerLeg_R", "FrontHock_R", "FrontFoot_R",
    "RearLeg_L", "RearLowerLeg_L", "RearHock_L", "RearFoot_L",
    "RearLeg_R", "RearLowerLeg_R", "RearHock_R", "RearFoot_R"]
# In-place footfall order of the authored walk (Turn_R starts two beats later).
const FOOT_ORDER := ["fl", "rr", "fr", "rl"]
const GAITS := ["Approach", "Turn", "Turn_R"]
# Measures of the authored gait: share of the cycle a foot is in the air, model
# metres or degrees covered per cycle, height of the lift.
const SWING := 0.34
const MID_STANCE := 0.67
const STRIDE := 1.50
const TURN_ARC := 36.0
const LIFT := {"Approach": 0.40, "Turn": 0.36, "Turn_R": 0.36}
# A standing foot further than this from its place takes one step back to it.
const STRAY_BEFORE_BLOW := 0.20
const STRAY_WHILE_DOWN := 0.46
# Slower than this (model metres in a tick) the clip is only settling.
const STILL := 0.004

var previous_root: Transform3D
var root_known: bool = false
var gait_clock: float = 0.0
var previous_clip: String = ""
var previous_phase: String = ""
var previous_time: float = 0.0
var transition_seconds: float = 0.0
var source_pose: Dictionary = {}
var head_yaw: float = 0.0
var head_pitch: float = 0.0
var look_weight: float = 1.0
var home: Dictionary = {}
var planted: Dictionary = {}
var landing: Dictionary = {}
var displayed: Dictionary = {}
var stride_phase := 0.0
# Cycle covered since the walk began, and the feet that sit out the first beat.
var stride_run := 0.0
var held: Dictionary = {}
var lift_blend := 1.0
var plant_origin_known := false
## Soles that met the floor in this update: [{"code", "weight"}].
var touchdowns: Array[Dictionary] = []
var stray: Dictionary = {}
var stray_yaw: Dictionary = {}
var last_local: Dictionary = {}
var seat: Dictionary = {}
var strike_from: Transform3D
var strike_reference: Dictionary = {}
var aim_at := Vector3.ZERO
## 自機の床の上の速さ。戦闘側が毎コマ渡す。
var player_speed := Vector3.ZERO
## 脚ごとの、今の伸びと、このコマに伸びてよい長さ（世界のm）。
var stretched: Dictionary = {}
var allowed: Dictionary = {}
var striking := ""
## 打つ脚が伸び始める時の、脚の真っすぐさ。1で伸び切り。
const STRIKE_BEND := {"stomp": 0.93, "kick": 0.985, "sweep": 0.95}
var bend := 0.985
const RETRACT_MPS := 5.0


# Wait may be presented before the first AI tick. Store only that root;
# do not start the chassis clock, look response, or an animation blend.
func prime_root(actor: Node3D) -> void:
    if not root_known and is_instance_valid(actor):
        previous_root = actor.global_transform
        plant_origin_known = true


func reset() -> void:
    plant_origin_known = false
    home.clear()
    _forget_plants()
    root_known = false
    previous_clip = ""
    previous_phase = ""
    previous_time = 0.0
    gait_clock = 0.0
    source_pose.clear()
    head_yaw = 0.0
    head_pitch = 0.0
    look_weight = 1.0
    touchdowns.clear()
    strike_reference.clear()
    stretched.clear()


func _forget_plants() -> void:
    planted.clear()
    landing.clear()
    displayed.clear()
    stray.clear()
    stray_yaw.clear()
    last_local.clear()
    seat.clear()
    held.clear()
    stride_phase = 0.0


# ---------------------------------------------------------------- walking
func _stride(actor: Transform3D, clip: String, span: float) -> float:
    var travel := actor.origin - previous_root.origin
    travel.y = 0.0
    var yaw := _yaw_between(previous_root.basis.z, actor.basis.z)
    var local := actor.basis.inverse() * travel
    # A curved path also moves the outside feet sideways. Pace the same
    # authored clip to their reach. A lateral step needs slightly more room.
    var forward := (local.length() + absf(local.x) * 0.08) / STRIDE
    var turn := absf(yaw) / deg_to_rad(TURN_ARC)
    var advance := sqrt(forward * forward + turn * turn + 0.72 * forward * turn)
    # No root delta exists on first presentation or after a warp. Wait
    # for the first measurable travel before choosing the leading foot.
    var starting := not GAITS.has(previous_clip) or (stride_phase == 0.0 and landing.is_empty())
    if clip != previous_clip or starting:
        # A switch in midair must not jump between the two authored lifts.
        lift_blend = 0.0
        if not starting:
            lift_blend = float(LIFT[previous_clip]) / float(LIFT[clip])
    if starting:
        # A rear foot must be released early enough when starting from rest.
        var left_first := local.x > 0.00001 if absf(local.x) > 0.00001 else yaw > 0.0001
        stride_phase = 0.25 if local.z > 0.00001 else 0.0
        if left_first:
            stride_phase += 0.5
        if not displayed.is_empty():
            planted = displayed.duplicate()
        # Two feet overlap in the air in this walk. From rest only one lifts;
        # the one that would already be halfway stays down for this beat.
        stride_run = 0.0
        held.clear()
        for i in 4:
            var into := fposmod(stride_phase - 0.25 * i, 1.0)
            if into > 0.001 and into < SWING:
                held[FOOT_ORDER[i]] = true
    # The first steps are short and quick: no leg is dragged behind the start.
    var hurry := _hurry(stride_run)
    var pace := advance
    advance *= hurry
    stride_run += advance
    stride_phase = fposmod(stride_phase + advance, 1.0)
    for i in 4:
        var code: String = FOOT_ORDER[i]
        var a := fposmod(stride_phase - 0.25 * i, 1.0)
        if held.has(code):
            if a >= SWING:
                held.erase(code)
        elif a < SWING and not landing.has(code) and advance > 0.000001:
            # Predict halfway through the following stance ONCE, while
            # airborne. Do not chase the moving root after the shoe lands.
            var frames := (MID_STANCE - a) / (pace * _hurry(stride_run + (MID_STANCE - a) * 0.5))
            var angle := yaw * frames
            var pose := Transform3D(Basis(Vector3.UP, angle) * actor.basis,
                actor.origin + (travel * frames).rotated(Vector3.UP, angle * 0.5))
            landing[code] = pose * (home[code] as Transform3D)
        elif a >= SWING and landing.has(code):
            planted[code] = landing[code]
            landing.erase(code)
            touchdowns.append({"code": code, "weight": 1.0})
    return fposmod(stride_phase + (0.5 if clip == "Turn_R" else 0.0), 1.0) * span


func _hurry(run: float) -> float:
    return lerpf(1.45, 1.0, smoothstep(0.35, 1.2, run))


func _sole_goal(driver: Node3D, code: String, phase: float, moving: bool, weight: float) -> Transform3D:
    var goal: Transform3D = planted[code]
    var foot: Node3D = driver.call("marker", "foot_" + code)
    if moving and phase < SWING and not held.has(code):
        var u := phase / SWING
        if landing.has(code):
            # Off the floor before it travels, over the spot before it comes down.
            var v := clampf((u - 0.10) / 0.82, 0.0, 1.0)
            goal = goal.interpolate_with(landing[code], v * v * (3.0 - 2.0 * v))
        var floor_y: float = (previous_root * (home[code] as Transform3D)).origin.y
        var rise := foot.global_position.y - floor_y
        var lift := lerpf(lift_blend, 1.0, weight)
        if lift_blend == 0.0:
            lift = maxf(lift, smoothstep(0.0, 0.16, u))
        goal.origin.y = maxf(floor_y + rise * lift, lerpf(goal.origin.y, floor_y, weight))
        # Heel first off the floor, toe a little up on the way, flat to land.
        var root := previous_root.basis.orthonormalized()
        var up := root.inverse() * foot.global_basis.y.normalized()
        goal.basis = Basis(root * Basis(Quaternion(Vector3.UP, up)) * root.inverse()) * goal.basis
    elif not moving or goal.origin.y > foot.global_position.y:
        # Decelerating airborne shoes settle vertically. A planted foot
        # must not slide sideways to recover the neutral stance.
        goal.origin.y = lerpf(goal.origin.y, foot.global_position.y, weight)
        if not moving:
            # A shoe stopped halfway through a step comes down level.
            var flat := Basis(Vector3.UP, _yaw_between(foot.global_basis.z, goal.basis.z)) * foot.global_basis
            goal = goal.interpolate_with(Transform3D(flat, goal.origin), weight)
    return goal


# ---------------------------------------------------------------- standing legs in a blow or a fall
## The clip moves this sole: it leaves the old spot along the way. The clip
## leaves it alone: it stays put, whatever the hull or the root does.
func _stand(code: String, here: Transform3D, actor: Transform3D, step: float,
        limit: float) -> Transform3D:
    var tall: float = maxf(actor.basis.get_scale().y, 0.001)
    var local: Vector3 = actor.affine_inverse() * here.origin
    var moved: float = local.distance_to(last_local.get(code, local))
    last_local[code] = local
    if seat.has(code):
        var s: Dictionary = seat[code]
        s["age"] = float(s["age"]) + step
        if float(s["age"]) <= 0.0:
            return displayed.get(code, here)
        var u: float = clampf(float(s["age"]) / float(s["span"]), 0.0, 1.0)
        var from: Transform3D = s["from"]
        var out: Transform3D = from.interpolate_with(here, u * u * (3.0 - 2.0 * u))
        out.origin.y += sin(PI * u) * float(s["lift"])
        if u >= 1.0:
            seat.erase(code)
            touchdowns.append({"code": code, "weight": 0.6})
        stray[code] = Vector3.ZERO
        stray_yaw[code] = 0.0
        return out
    if moved < STILL and displayed.has(code):
        var was: Transform3D = displayed[code]
        var off: Vector3 = was.origin - here.origin
        off.y = 0.0
        stray[code] = off
        stray_yaw[code] = _yaw_between(here.basis.z, was.basis.z)
        if off.length() > limit * tall and seat.size() < 2:
            _seat(code, was, off.length() / tall, 0.0, tall)
            return was
        # A shoe caught in the air by the change of plan comes straight down.
        was.origin.y = maxf(here.origin.y, was.origin.y - 5.0 * step)
        was.basis = Basis(Vector3.UP, float(stray_yaw[code])) * here.basis
        return was
    var keep: float = exp(-moved / 0.22)
    stray[code] = (stray.get(code, Vector3.ZERO) as Vector3) * keep
    stray_yaw[code] = float(stray_yaw.get(code, 0.0)) * keep
    here.origin += stray[code]
    here.basis = Basis(Vector3.UP, float(stray_yaw[code])) * here.basis
    return here


func _seat(code: String, from: Transform3D, off: float, wait: float, tall: float) -> void:
    seat[code] = {"from": from, "age": -wait, "span": 0.22 + 0.16 * off,
        "lift": (0.05 + 0.12 * off) * tall}


## Feet the walk left far out are set back one after the other: the stance is
## taken before the blow, never slid into.
func _take_stance(actor: Transform3D, striker: String, pace: float) -> void:
    seat.clear()
    var tall: float = maxf(actor.basis.get_scale().y, 0.001)
    var order: Array = []
    for code in FOOT_ORDER:
        if code == striker or not displayed.has(code) or not home.has(code):
            continue
        var off: Vector3 = (displayed[code] as Transform3D).origin - (
            actor * (home[code] as Transform3D)).origin
        off.y = 0.0
        if off.length() > STRAY_BEFORE_BLOW * tall:
            order.append([off.length() / tall, code])
    order.sort_custom(func(a, b): return a[0] > b[0])
    for i in order.size():
        _seat(order[i][1], displayed[order[i][1]], order[i][0], 0.09 * i / pace, tall)
        seat[order[i][1]]["span"] /= pace


# ---------------------------------------------------------------- the striking leg
## Reads the untouched clip at the moment of the blow: hull, shoulder and sole.
func _read_strike(driver: Node3D, actor: Transform3D, clip: String, at: float, code: String) -> void:
    driver.call("show_pose", clip, at)
    var back := actor.affine_inverse()
    var hip: Node3D = driver.call("marker", "hip_" + code)
    var knee: Node3D = driver.call("marker", "shin_" + code)
    var foot: Node3D = driver.call("marker", "foot_" + code)
    var sole: AABB = driver.call("render_world_box", "foot_" + code)
    strike_reference = {
        "body": back * (driver.call("marker", "body") as Node3D).global_position,
        "hip": back * hip.global_position, "foot": back * foot.global_position,
        "sole": back * sole.get_center(),
        "leg": (hip.global_position.distance_to(knee.global_position)
            + knee.global_position.distance_to(foot.global_position)) * 0.985,
        "others": []}
    for other in FOOT_ORDER:
        if other != code:
            hip = driver.call("marker", "hip_" + other)
            knee = driver.call("marker", "shin_" + other)
            foot = driver.call("marker", "foot_" + other)
            strike_reference["others"].append([back * hip.global_position, back * foot.global_position,
                (hip.global_position.distance_to(knee.global_position)
                + knee.global_position.distance_to(foot.global_position)) * 0.975])


## Largest part of this hull move that leaves the three standing legs bent.
func _hull_freedom(actor: Transform3D, body: Vector3, yaw: float, shift: Vector3) -> float:
    var free: float = 1.0
    for other in strike_reference["others"]:
        var hip: Vector3 = actor * (other[0] as Vector3)
        var foot: Vector3 = actor * (other[1] as Vector3)
        while free > 0.0:
            var moved: Vector3 = body + Basis(Vector3.UP, yaw * free) * (hip - body) + shift * free
            if moved.distance_to(foot) <= float(other[2]):
                break
            free = maxf(0.0, free - 0.04)
    return free


## Hull heading, shoulder heading, and the metres left over between the sole
## and SERA. The last part is cut to what the leg can really cover.
func _wanted_spot(player_pos: Vector3, actor: Transform3D, kind: String, pose: Dictionary, t: float) -> Vector3:
    if not BittaranTuning.on:
        return player_pos
    if kind == "stomp":
        # 走り続けるなら、足が落ちる時にいる所を踏む。
        return player_pos + player_speed * maxf(0.0, float(pose.get("lead", float(pose["contact"]) - t + BittaranTuning.gap))) * BittaranTuning.read
    if kind == "kick":
        # 前へ突き抜ける。真後ろへ下がっても逃げ切れない。
        if BittaranTuning.stretch > 0.0:
            player_pos += player_speed * float(pose.get("lead", 0.0)) * BittaranTuning.read
        var out: Vector3 = player_pos - actor.origin
        out.y = 0.0
        return player_pos + out.normalized() * BittaranTuning.kick_over
    return player_pos


## 股から狙いへ引いた線の上で、足が届くいちばん遠い所までのずれ。
func _toward(hip: Vector3, foot: Vector3, sole: Vector3, shift: Vector3, flat: float) -> Vector3:
    var ray: Vector3 = _flat(aim_at - hip)
    var need := Vector3.ZERO
    for i in 40:
        need = _flat(hip + ray * (1.0 - 0.025 * i) - sole)
        if _flat(foot + need - hip - shift).length() <= flat:
            break
    return need


## long: 脚がさらに伸びてよい長さ。
func _solve_strike(actor: Transform3D, kind: String, long: float) -> Dictionary:
    var limits: Dictionary = R5Timing.aim(kind)
    var body: Vector3 = actor * (strike_reference["body"] as Vector3)
    var hip: Vector3 = actor * (strike_reference["hip"] as Vector3)
    var foot: Vector3 = actor * (strike_reference["foot"] as Vector3)
    var sole: Vector3 = actor * (strike_reference["sole"] as Vector3)
    var wide: float = deg_to_rad(float(limits["yaw"]))
    var yaw: float = clampf(_yaw_between(sole - body, aim_at - body), -wide, wide)
    var turn := Basis(Vector3.UP, yaw)
    hip = body + turn * (hip - body)
    foot = body + turn * (foot - body)
    sole = body + turn * (sole - body)
    wide = deg_to_rad(float(limits["hip"]))
    var swing: float = clampf(_yaw_between(sole - hip, aim_at - hip), -wide, wide)
    turn = Basis(Vector3.UP, swing)
    foot = hip + turn * (foot - hip)
    sole = hip + turn * (sole - hip)
    var need: Vector3 = aim_at - sole
    need.y = 0.0
    var out: float = 0.0
    if kind == "sweep":
        # なぎ払いは向きを変えず、股から外へ伸ばして相手の少し先まで払う。
        out = clampf(_flat(aim_at - hip).length() + 0.55 - _flat(sole - hip).length(), 0.0, long)
        long = 0.0
    need = need.limit_length(float(limits["reach"]) + long)
    var drop: float = foot.y - hip.y
    var length: float = float(strike_reference["leg"]) + long * 0.96
    var flat: float = sqrt(maxf(length * length - drop * drop, 0.01))
    # 弾きだけは、車体ごと踏み込んで突く。
    var lean: float = 0.8 + (BittaranTuning.kick_lunge if BittaranTuning.on and kind == "kick" else 0.0)
    var free: float = _hull_freedom(actor, body, yaw, (need * 0.45).limit_length(lean))
    if kind == "kick" and long > 0.0:
        # 伸びる突きは、股から相手へまっすぐ。届き切らない時も、相手の横へは逸れない。
        var shift: Vector3 = (need * 0.45).limit_length(lean) * free
        var short: float = float(strike_reference["leg"])
        return {"yaw": yaw * free, "swing": swing, "shift": shift, "out": 0.0,
            "need": _toward(hip, foot, sole, shift, flat),
            "near": _toward(hip, foot, sole, shift, sqrt(maxf(short * short - drop * drop, 0.01)))}
    for i in 24:
        var shift: Vector3 = (need * 0.45).limit_length(lean) * free
        if _flat(foot + need - hip - shift).length() <= flat:
            break
        need *= 0.95
    return {"yaw": yaw * free, "swing": swing, "need": need, "out": out,
        "shift": (need * 0.45).limit_length(lean) * free}


func _flat(v: Vector3) -> Vector3:
    return Vector3(v.x, 0.0, v.z)


func _ease(x: float) -> float:
    x = clampf(x, 0.0, 1.0)
    return x * x * x * (x * (6.0 * x - 15.0) + 10.0)


# ---------------------------------------------------------------- joints
# Keep millimetre corrections even for small angular changes.
func _align(a: Vector3, b: Vector3) -> Quaternion:
    var c := a.cross(b)
    var w := a.length() * b.length() + a.dot(b)
    if w < 0.000001:
        return Quaternion(a.normalized(), b.normalized())
    return Quaternion(c.x, c.y, c.z, w).normalized()


## この姿勢の脚を、股から足まで length にするのに要る伸び。
func _stretch_for(driver: Node3D, code: String, l1: float, length: float) -> float:
    var knee: Vector3 = (driver.call("marker", "shin_" + code) as Node3D).global_position
    var hock: Vector3 = (driver.call("marker", "hock_" + code) as Node3D).global_position
    var foot: Vector3 = (driver.call("marker", "foot_" + code) as Node3D).global_position
    var u: Vector3 = foot - knee
    var short: float = u.length_squared() - pow(maxf(length - l1, 0.0), 2.0)
    if short >= 0.0:
        return 0.0
    var v: Vector3 = ((hock - knee).normalized() + (foot - hock).normalized()) * 0.5
    var a: float = v.length_squared()
    var b: float = u.dot(v)
    return (sqrt(b * b - a * short) - b) / a


func _place_sole(driver: Node3D, code: String, goal: Transform3D) -> void:
    driver.call("rest_leg", code)
    var hip: Node3D = driver.call("marker", "hip_" + code)
    var knee: Node3D = driver.call("marker", "shin_" + code)
    var foot: Node3D = driver.call("marker", "foot_" + code)
    # Rotate the hip and knee around the existing authored bend plane.
    # Treat shin + hock as one chord: the third joint keeps its keyed bend.
    var upper := knee.global_position - hip.global_position
    var reach := foot.global_position - hip.global_position
    var target := goal.origin - hip.global_position
    var l1 := upper.length()
    var most: float = float(allowed.get(code, 0.0))
    var more: float = 0.0
    if most > 0.0:
        more = minf(most, _stretch_for(driver, code, l1, target.length() / (bend if code == striking else 0.985)))
    stretched[code] = more
    driver.call("stretch_leg", code, more)
    reach = foot.global_position - hip.global_position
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


# Lay the sweeping sole exactly on the floor; the path itself is the clip's.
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


func _blend_pose(driver: Node3D, q: float) -> void:
    if source_pose.is_empty() or q >= 1.0:
        return
    q = _ease(q)
    for key in source_pose:
        var n: Node3D = driver.call("marker", key)
        if is_instance_valid(n):
            var start: Transform3D = source_pose[key]
            n.transform = start.interpolate_with(n.transform, q)


## Standing, the head keeps its lens on SERA however the hull leans. Down or
## dead it belongs to the clip.
func _look(driver: Node3D, at: Vector3, step: float, allowed: bool) -> void:
    var h: Node3D = driver.call("marker", "head")
    if h == null:
        return
    var authored: Quaternion = h.quaternion
    var bind: Quaternion = driver.call("rest_rotation", "head")
    h.quaternion = bind
    var local: Vector3 = h.to_local(at)
    var yaw: float = clampf(atan2(local.x, local.z), -PI/6, PI/6)
    var pitch: float = clampf(
        -atan2(local.y, maxf(0.001, Vector2(local.x, local.z).length())), -PI/7, PI/9)
    var response: float = 1.0 - exp(-6.5 * step)
    head_yaw = lerpf(head_yaw, yaw, response)
    head_pitch = lerpf(head_pitch, pitch, response)
    look_weight = move_toward(look_weight, 1.0 if allowed else 0.0, step / (0.55 if allowed else 0.18))
    var watching: Quaternion = bind * Quaternion(Vector3.UP, head_yaw) * Quaternion(Vector3.RIGHT, head_pitch)
    h.quaternion = authored.slerp(watching, _ease(look_weight))


# ---------------------------------------------------------------- one frame
func update(driver: Node3D, actor: Node3D, frame: Dictionary,
        walk: String, fallen: String, fallen_t: float,
        player_pos: Vector3, delta: float) -> void:
    var step: float = maxf(delta, 0.0)
    touchdowns.clear()
    var pose: Dictionary = frame.get("r5", {})
    var kind: String = str(frame.get("kind", ""))
    var leg: String = str(frame.get("id", ""))
    var actor_x: Transform3D = actor.global_transform
    var clip: String = walk if GROUND_CLIPS.has(walk) else "Idle"
    if root_known and clip == "Turn":
        var turned: float = _yaw_between(previous_root.basis.z, actor_x.basis.z)
        if turned > 0.0001 or (previous_clip == "Turn_R" and is_zero_approx(turned)):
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
    var grounded := pose.is_empty() and fallen.is_empty()
    var pace: float = float(pose.get("pace", 1.0))
    var long: float = BittaranTuning.stretch if BittaranTuning.on else 0.0
    striking = leg.right(2) if not pose.is_empty() else ""
    bend = float(STRIKE_BEND.get(kind, 0.985))
    for code in FOOT_ORDER:
        # 打つ脚だけが伸びる。ほかの脚は、残っている伸びを縮めるだけ。
        allowed[code] = long if code == striking else maxf(0.0, float(stretched.get(code, 0.0)) - RETRACT_MPS * pace * step)
    var moving := GAITS.has(clip)
    # A second break moves the clip clock: that is a new motion as well.
    var changed: bool = clip != previous_clip or (phase == "entry" and previous_phase != "entry") or (
        not fallen.is_empty() and (t < previous_time - 0.001 or t > previous_time + 0.2))
    if changed:
        source_pose = _save_pose(driver)
        transition_seconds = 0.0
        gait_clock = 0.0
    if home.is_empty():
        driver.call("show_pose", "Wait", 0.0)
        for code in FOOT_ORDER:
            var foot: Node3D = driver.call("marker", "foot_" + code)
            home[code] = actor_x.affine_inverse() * foot.global_transform
    var leg_time := -1.0
    if grounded:
        var span: float = float(driver.call("clip_length", clip))
        gait_clock += step
        t = fposmod(gait_clock, span) if span > 0.0 else 0.0
        var continuous := (root_known or plant_origin_known) and (
            actor_x.origin.distance_to(previous_root.origin) <= 1.5 and
            absf(_yaw_between(previous_root.basis.z, actor_x.basis.z)) <= 0.5)
        if not continuous:
            _forget_plants()
        if moving and span > 0.0:
            t = 0.0
            if planted.is_empty():
                var start := previous_root if continuous else actor_x
                for code in FOOT_ORDER:
                    planted[code] = start * (home[code] as Transform3D)
            if continuous:
                leg_time = _stride(actor_x, clip, span)
                t = leg_time
        elif changed and not displayed.is_empty():
            planted = displayed.duplicate()
            landing.clear()
    else:
        if changed:
            planted.clear()
            landing.clear()
            stride_phase = 0.0
            last_local.clear()
            if displayed.is_empty():
                for code in FOOT_ORDER:
                    displayed[code] = actor_x * (home[code] as Transform3D)
            seat.clear()
            if not pose.is_empty():
                var striker: String = leg.right(2)
                _take_stance(actor_x, striker, pace)
                strike_from = displayed[striker]
                _read_strike(driver, actor_x, clip, float(pose["contact"]), striker)
                aim_at = player_pos
        if not pose.is_empty() and bool(pose["track"]):
            # The raised leg follows at the pace of a heavy arm, not of a cursor.
            var to: Vector3 = _wanted_spot(player_pos, actor_x, kind, pose, t) - aim_at
            to.y = 0.0
            aim_at += to.limit_length(minf(to.length() * (1.0 - exp(-11.0 * pace * step)), 7.0 * pace * step))
    if not changed:
        _note_steps(pose, leg, fallen, previous_time, t)
    plant_origin_known = false
    root_known = true
    previous_root = actor_x
    previous_clip = clip
    previous_phase = phase
    previous_time = t
    transition_seconds += step
    driver.call("show_pose", clip, t)
    if grounded:
        var blend: float = 0.42 if clip == "Idle" else 0.30
        if not planted.is_empty():
            for i in 4:
                var code: String = FOOT_ORDER[i]
                displayed[code] = _sole_goal(driver, code, fposmod(stride_phase - 0.25 * i, 1.0),
                    moving and leg_time >= 0.0, _ease(transition_seconds / blend))
        _blend_pose(driver, transition_seconds / blend)
        for code in displayed:
            _place_sole(driver, code, displayed[code])
    else:
        _present_action(driver, actor_x, pose, kind, leg, t, step, long)
    if not striking.is_empty():
        driver.call("note_leg", striking)
    if frame.has("r5"):
        frame["presentation_aim_state"] = "tracking" if bool(pose.get("track", false)) else "fixed"
    driver.set("gun_pose", (driver.call("marker", "dorsal") as Node3D).transform)
    _look(driver, player_pos, step, fallen.is_empty())


## Soles the clip itself sets down: the way home after a blow, the legs that
## are gathered before the hull is heaved up.
func _note_steps(pose: Dictionary, leg: String, fallen: String, before: float, now: float) -> void:
    if not pose.is_empty():
        for mark in pose["steps"]:
            if before < float(mark[0]) and now >= float(mark[0]):
                touchdowns.append({"code": leg.right(2), "weight": float(mark[1])})
    elif fallen.ends_with("_L") or fallen.ends_with("_R"):
        var here: String = fallen.right(1).to_lower()
        var over: String = "r" if here == "l" else "l"
        var front: bool = fallen.begins_with("前")
        var codes := {"hit": ("f" if front else "r") + here,
            "near": ("f" if front else "r") + over, "far": ("r" if front else "f") + over}
        for mark in R5Timing.DOWN_STEPS:
            if before < float(mark[0]) and now >= float(mark[0]):
                touchdowns.append({"code": codes[mark[1]], "weight": float(mark[2])})


## A blow, a fall or the end: the clip owns the hull; every sole is then put
## where it really stands, and the striking one where it is meant to land.
func _present_action(driver: Node3D, actor: Transform3D, pose: Dictionary,
        kind: String, leg: String, t: float, step: float, long: float) -> void:
    var soles := {}
    for code in FOOT_ORDER:
        soles[code] = (driver.call("marker", "foot_" + code) as Node3D).global_transform
    var body: Node3D = driver.call("marker", "body")
    var striker: String = leg.right(2) if not pose.is_empty() else ""
    var goal := Transform3D.IDENTITY
    if not striker.is_empty():
        # The hull lets go of the aim at once, the sole only when it is up.
        var off: float = float(pose["release"])
        var back: float = float(pose["home"]) - 0.08
        var lift: float = float(pose["lift"])
        var hull: float = _ease(t / (float(pose["lock"]) * 0.80)) * (
            1.0 - _ease((t - off) / maxf(back - off, 0.05)))
        var limb: float = _ease((t - lift) / minf(0.62, float(pose["lock"]) - lift - 0.06)) * (
            1.0 - _ease((t - off - 0.15) / maxf(back - off - 0.15, 0.05)))
        var aim: Dictionary = _solve_strike(actor, kind, long)
        var need: Vector3 = aim["need"]
        if long > 0.0 and kind == "kick":
            # 溜めの間は元の長さ。突く瞬間に伸びて飛び出し、戻る時は先に縮む。
            var shot: float = smoothstep(float(pose["blow"]), float(pose["contact"]), t) * (
                1.0 - _ease((t - off) / maxf((back - off) * 0.6, 0.05)))
            need = (aim["near"] as Vector3).lerp(need, shot)
        var shift: Vector3 = aim["shift"]
        # Where the authored sole goes once hull, shoulder and reach are aimed.
        var clip_sole: Transform3D = soles[striker]
        var pivot: Vector3 = body.global_position
        var turn := Basis(Vector3.UP, float(aim["yaw"]))
        var hip: Vector3 = pivot + shift + turn * (
            (driver.call("marker", "hip_" + striker) as Node3D).global_position - pivot)
        var swing := Basis(Vector3.UP, float(aim["swing"]))
        var spot: Vector3 = pivot + shift + turn * (clip_sole.origin - pivot)
        spot = hip + swing * (spot - hip) + need - shift
        if long > 0.0 and kind == "kick":
            # 撃ち出した足は、股から相手へ引いた線の上を走る。横から回り込まない。
            var ray: Vector3 = _flat(aim_at - hip).normalized()
            var tip: Vector3 = _flat(spot - hip + swing * turn * actor.basis * (
                (strike_reference["sole"] as Vector3) - (strike_reference["foot"] as Vector3)))
            spot -= (tip - ray * tip.dot(ray)) * smoothstep(float(pose["lock"]), float(pose["blow"]) + 0.06, t) * (
                1.0 - _ease((t - off) / maxf((back - off) * 0.6, 0.05)))
        goal = clip_sole.interpolate_with(Transform3D(swing * turn * clip_sole.basis, spot), limb)
        driver.call("set_aim", leg, float(aim["yaw"]) * hull, 0.0, shift * hull)
        # Before it lifts the sole stands where the walk had left it.
        var free: float = smoothstep(lift - 0.04, lift + 0.30, t)
        var height: float = goal.origin.y
        # A shoe caught in the air comes down level, never toe first.
        var level := Transform3D(Basis(Vector3.UP, _yaw_between(clip_sole.basis.z, strike_from.basis.z)) * clip_sole.basis, strike_from.origin)
        goal = strike_from.interpolate_with(level, smoothstep(0.0, 0.14, t)).interpolate_with(goal, free)
        goal.origin.y = height + maxf(0.0, strike_from.origin.y - (
            actor * (home[striker] as Transform3D)).origin.y) * (1.0 - smoothstep(0.0, 0.14, t))
        if float(aim["out"]) > 0.0:
            var laid: float = smoothstep(float(pose["lock"]) - 0.50, float(pose["lock"]) - 0.04, t) * (
                1.0 - _ease((t - off) / maxf((back - off) * 0.6, 0.05)))
            goal.origin += _flat(goal.origin - hip).normalized() * float(aim["out"]) * laid
    _blend_pose(driver, transition_seconds * float(pose.get("pace", 1.0)) / (R5Timing.ENTER if not pose.is_empty() else 0.14))
    for code in FOOT_ORDER:
        displayed[code] = goal if code == striker else _stand(code, soles[code], actor, step,
            1000.0 if not pose.is_empty() else STRAY_WHILE_DOWN)
        _place_sole(driver, code, displayed[code])
    if kind == "sweep" and not striker.is_empty():
        _plant_sweep_sole(driver, striker, float(pose.get("sweep_ground_weight", 0.0)))
