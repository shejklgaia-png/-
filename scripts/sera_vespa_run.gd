extends RefCounted
## VESPA R10 adopted running layer, visual only. No root displacement, equipment, gameplay,
## plant or head writes. All public angles in degrees, right of target positive.
const DEFAULTS := {
    "enabled": true, "yaw_left": 15.0, "yaw_right": 6.0,
    "lean_front": 4.0, "lean_side": 3.0, "lean_back": 2.0,
    "left_cm": 3.0, "right_cm": 2.0, "lag_ms": 28.0,
    "side_mix": 0.50, "back_mix": 0.40,
}
const CEILINGS := {
    "yaw_left": 27.0, "yaw_right": 8.0,
    "lean_front": 8.0, "lean_side": 6.0, "lean_back": 5.0,
    "left_cm": 5.0, "right_cm": 4.0, "lag_ms": 65.0,
    "side_mix": 1.0, "back_mix": 1.0,
}
# First harmonic of R-L ankle separation projected onto heading, in metres.
# DC bias removed. A raw difference never changes sign at +/-141 degrees.
# The 45..125 sector shares each side's 45 degree stride by construction.
const DIR := [-180.0,-160.0,-159.0,-153.0,-147.0,-141.0,-136.0,-128.0,-125.0,-90.0,-45.0,
    0.0,45.0,90.0,125.0,128.0,136.0,141.0,147.0,153.0,159.0,160.0,180.0]
const WAVE := [
    Vector2(-0.58537,0.38805),
    Vector2(-0.59232,0.36572),
    Vector2(-0.59679,0.35766),
    Vector2(-0.62068,0.04123),
    Vector2(-0.17371,0.5359),
    Vector2(0.32749,0.41617),
    Vector2(0.42754,0.53997),
    Vector2(0.30684,1.08081),
    Vector2(0.31605,1.13118),
    Vector2(0.31605,1.13118),
    Vector2(0.31605,1.13118),
    Vector2(0.30739,1.16983),
    Vector2(0.31904,1.15437),
    Vector2(0.31904,1.15437),
    Vector2(0.31904,1.15437),
    Vector2(0.30998,1.1127),
    Vector2(0.44486,0.62031),
    Vector2(0.27402,0.47777),
    Vector2(0.12658,0.48223),
    Vector2(-0.23551,0.50998),
    Vector2(-0.57098,0.41743),
    Vector2(-0.57594,0.40948),
    Vector2(-0.58537,0.38805),
]
var settings: Dictionary = DEFAULTS.duplicate()
var active := false
var angle := 0.0
var phase := 0.0
var transition := 0
var gain := 0.0
var body := Vector3.ZERO  # x forward, y rightward turn, z rightward tilt
var motion := Vector2.ZERO # signed amplitudes relative to the torso
var _envelope := Vector3.ZERO
var _drive := Vector3.ZERO
var _brake := Vector3.ZERO
var _carry := Vector2.ZERO
var _braking_at := 0.0
var _dir := Vector2.UP
var _last_direction := Vector2.UP
var _previous_time := -1.0
var _opening := Vector2.ZERO
var _retain_opening := Vector2.ZERO
var body_offset := Quaternion.IDENTITY
var upper_left := Quaternion.IDENTITY
var upper_right := Quaternion.IDENTITY
var elbow_left := Quaternion.IDENTITY
var elbow_right := Quaternion.IDENTITY

func configure(values: Dictionary) -> void:
    for key in values:
        var value: Variant = values[key]
        if key == "enabled" and value is bool:
            settings[key] = value
        elif CEILINGS.has(key) and (value is float or value is int) and is_finite(float(value)):
            settings[key] = clampf(float(value),0.0,float(CEILINGS[key]))
    if not settings.enabled:
        reset()

func report() -> Dictionary:
    return {"active":active, "angle":angle, "phase":phase, "transition":transition,
        "yaw":body.y, "lean":body.x, "side":body.z, "left_cm":motion.x,
        "right_cm":motion.y, "open_l":_opening.x, "open_r":_opening.y, "gain":gain, "enabled":settings.enabled}

func reset() -> void:
    active = false
    body = Vector3.ZERO
    motion = Vector2.ZERO
    _opening = Vector2.ZERO
    _retain_opening = Vector2.ZERO
    body_offset = Quaternion.IDENTITY
    _envelope = Vector3.ZERO
    _previous_time = -1.0
    gain = 0.0
    transition = 0
    phase = 0.0
    angle = 0.0

func _phase_vector(d: float) -> Vector2:
    assert(DIR.size() == WAVE.size())
    var i := clampi(DIR.bsearch(d),1,DIR.size()-1)
    var c: Vector2 = WAVE[i-1]
    return c.lerp(WAVE[i],inverse_lerp(DIR[i-1],DIR[i],d)).normalized()

func sample(delta: float, heading: Vector2, cycle: float, cadence: float, speed: float,
        stage: int, elapsed: float, remaining_yaw: float, instant: bool, legs: String) -> void:
    # Screen-relative drag never enters this layer: use the same filtered
    # sector and normalized clock already consumed by the feet.
    angle = wrapf(rad_to_deg(atan2(heading.x,heading.y)),-180.0,180.0)
    phase = fposmod(cycle,1.0)
    if not settings.enabled:
        active = false
        transition = stage
        return
    var dt := clampf(delta,0.0,0.10)
    if not instant and active and dt <= 0.0:
        return
    if stage != transition or elapsed < _previous_time:
        _drive = body
        _brake = body
        _carry = motion
        _last_direction = _dir
        _braking_at = gain
        _retain_opening = _opening
    transition = stage
    _previous_time = elapsed
    var h := absf(angle)
    var sign_x := signf(angle)
    var rear := smoothstep(125.0,160.0,h)
    var lateral := smoothstep(0.0,90.0,h)
    var side_weight := (1.0 - 0.22*smoothstep(90.0,125.0,h))*(1.0-rear)
    var yaw_shape := (0.62*smoothstep(0.0,45.0,h) + 0.38*smoothstep(45.0,90.0,h))
    yaw_shape *= 1.0 - 0.86*smoothstep(120.0,160.0,h) - 0.14*smoothstep(160.0,180.0,h)
    var yaw := sign_x*float(settings.yaw_right if angle >= 0.0 else settings.yaw_left)*yaw_shape
    # Positive residual yaw in Godot means lock to the left. Never worsen
    # that residual when the R10's naturally right-facing chest is near its stop.
    if yaw > 0.0:
        yaw *= 1.0 - smoothstep(2.0,10.0,remaining_yaw)
    elif yaw < 0.0:
        yaw *= 1.0 - smoothstep(17.0,28.0,-remaining_yaw)
    var lean := float(settings.lean_front)*(1.0-smoothstep(0.0,125.0,h))-float(settings.lean_back)*rear
    var roll := sign_x*float(settings.lean_side)*lateral*side_weight
    var desired := Vector3(lean,yaw,roll)
    var speed_gain := smoothstep(0.06,0.82,speed/4.0625)
    if instant or not active:
        _envelope = desired
        gain = speed_gain
    else:
        _envelope.x = move_toward(_envelope.x,lean,65.0*dt)
        _envelope.y = move_toward(_envelope.y,yaw,95.0*dt)
        _envelope.z = move_toward(_envelope.z,roll,65.0*dt)
        gain = move_toward(gain,speed_gain,dt*8.0)
    # Rotate about the upper-arm shaft's local Z axis. On this folded
    # silhouette that axis passes close to the glove, lifting the elbow
    # away from the leading leg without displacing the fist by an arm length.
    var outer := smoothstep(0.0,30.0,angle)*(1.0-smoothstep(95.0,119.0,angle))
    var crossover := smoothstep(88.0,110.0,angle)*(1.0-smoothstep(134.0,147.0,angle))
    var tail := smoothstep(141.0,153.0,h)
    var open := Vector2(6.0,7.0+12.0*outer+5.0*crossover+13.0*tail)
    if legs == "ARIA":
        open.x = 15.0
        open.y = 11.0+10.0*outer+15.0*crossover+19.0*tail
        open.y = minf(30.0,open.y)
    elif legs in ["WHT","D02"]:
        open = Vector2(4.0,7.0+13.0*tail)
    if instant or not active:
        _opening = open*gain
    else:
        _opening = _opening.move_toward(open*gain,dt*130.0)
    active = true
    _dir = heading.normalized()
    var wave := _phase_vector(angle)
    var phase_angle := TAU*(phase - cadence*float(settings.lag_ms)*0.001)
    var signal_shape := wave.dot(Vector2(cos(phase_angle),sin(phase_angle)))
    var spread := lerpf(lerpf(1.0,float(settings.side_mix),lateral),float(settings.back_mix),rear)
    spread *= 1.0 - 0.52*smoothstep(113.0,141.0,h)*(1.0-smoothstep(147.0,160.0,h))
    var amp := Vector2(float(settings.left_cm),-float(settings.right_cm))*spread
    body = _envelope*gain
    motion = amp*signal_shape*gain
    if stage == 1:
        # Carry the interrupted STOP through load; do not invent a new gait phase.
        var blend := smoothstep(0.045,0.35,elapsed)
        var wave_join := smoothstep(0.18,0.35,elapsed)
        var load := smoothstep(0.0,0.105,elapsed)*(1.0-smoothstep(0.105,0.27,elapsed))
        body = _drive.lerp(body,blend)
        _opening = _retain_opening.lerp(open*gain,smoothstep(0.015,0.29,elapsed))
        body.x += _dir.y*0.9*load*speed_gain
        body.z += _dir.x*0.75*load*speed_gain
        motion = _carry*(1.0-smoothstep(0.0,0.145,elapsed)) + motion*wave_join
        _dir = _last_direction.lerp(_dir,smoothstep(0.0,0.18,elapsed))
    elif stage == 2:
        # End all offsets before the existing final 100 ms idle handoff.
        var settle := 1.0-smoothstep(0.018,0.52,elapsed)
        var coast := smoothstep(0.0,0.12,elapsed)*(1.0-smoothstep(0.12,0.33,elapsed))
        gain = _braking_at*settle
        _dir = _last_direction
        body = _brake*settle
        _opening = _retain_opening*settle
        body.x -= _dir.y*1.6*coast*_braking_at
        body.z -= _dir.x*1.15*coast*_braking_at
        motion = _carry*(1.0-smoothstep(0.0,0.19,elapsed))
    body_offset = (Quaternion(Vector3.BACK,deg_to_rad(-body.z))
        * Quaternion(Vector3.RIGHT,deg_to_rad(-body.x))
        * Quaternion(Vector3.UP,deg_to_rad(-body.y))).normalized()
    _solve_arms(signal_shape)

func _solve_arms(wave: float) -> void:
    # Inverse local differential at the R10 authored fist centres. Two
    # upper-arm rotations and one local elbow hinge per side; the elbow may
    # bend only around Y. No link translations or moving wrist pivots.
    var v := body_offset.inverse()*Vector3(_dir.x,0.0,-_dir.y)
    var lift := 0.14*absf(wave)
    var left := (v+Vector3.UP*lift)*motion.x
    var right := (v-Vector3.UP*lift)*motion.y
    var lx := clampf(Vector3(-0.410,0.976,-0.400).dot(left),-3.0,3.0)
    var ly := clampf(Vector3(-1.586,-0.402,0.556).dot(left),-4.0,4.0)
    var le := clampf(Vector3(0.683,-0.145,-0.964).dot(left),-3.2,3.2)
    var rx := clampf(Vector3(0.698,0.588,0.299).dot(right),-3.0,3.0)
    var ry := clampf(Vector3(-0.340,0.864,-1.168).dot(right),-3.5,3.5)
    var re := clampf(Vector3(-0.272,-0.125,1.147).dot(right),-2.8,2.8)
    upper_left = Quaternion(Vector3.RIGHT,deg_to_rad(lx))*Quaternion(Vector3.UP,deg_to_rad(ly))
    upper_right = Quaternion(Vector3.RIGHT,deg_to_rad(rx))*Quaternion(Vector3.UP,deg_to_rad(ry))
    upper_left = (upper_left*Quaternion(Vector3.BACK,deg_to_rad(-_opening.x))).normalized()
    upper_right = (upper_right*Quaternion(Vector3.BACK,deg_to_rad(_opening.y))).normalized()
    elbow_left = Quaternion(Vector3.UP,deg_to_rad(le))
    elbow_right = Quaternion(Vector3.UP,deg_to_rad(re))

func arm_offset(joint: StringName) -> Quaternion:
    match joint:
        &"UpperArm_L": return upper_left
        &"UpperArm_R": return upper_right
        &"Forearm_L": return elbow_left
        &"Forearm_R": return elbow_right
    return Quaternion.IDENTITY

func forward_influence() -> float:
    return gain * (1.0 - smoothstep(25.0,85.0,absf(angle))) if active else 0.0
