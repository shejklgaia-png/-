extends RefCounted
## All consumers (pose, pursuit, hit, arc and finish) share the same clock.
## Source frame numbers below refer to the approved 60 Hz WR05 bank.
const SOURCE_FPS := 60.0
const START := [1, 19, 53]
const END := [19, 53, 122]
const RELEASE := [8, 41, 110]
const FIRST_TIMES := [0.0, 0.205, 0.245, 0.290, 0.322, 0.450, 0.530, 0.6875]
const FIRST_FRAMES := [1.0, 6.0, 7.0, 8.0, 10.0, 19.0, 24.0, 34.0]
# Pose keys are selections from the approved bank. These replace each old
# incidental up/down return with one lift into the next released swing.
const SECOND_PREP := 0.290
const THIRD_PREP := 0.500
const PREP_FRAMES := [[19, 41], [53, 65, 110]]
const PREP_TIMES := [[0.0, SECOND_PREP], [0.0, 0.247, THIRD_PREP]]
# Authored down-pitch accents on the wrist during the new preparation only.
# The blade stays fixed in the right palm; the other palm still fits its grip.
# Zero at both cut points; the released swing uses the original keys only.
const PITCH_KEYS := [[0.0,0.0,-3.5,-9.0,-13.0,-14.0,-10.0,-5.4,0.0],
    [0.0,-2.5,-6.0,-8.5,-10.0,-9.4,-7.0,-4.0,0.0]]

static func _slope(t: Array, f: Array, i: int) -> float:
    var last: int = t.size() - 1
    if i == 0:
        return float(f[1] - f[0]) / float(t[1] - t[0])
    if i == last:
        return float(f[last] - f[last - 1]) / float(t[last] - t[last - 1])
    var a: float = t[i] - t[i - 1]
    var b: float = t[i + 1] - t[i]
    var prev: float = float(f[i] - f[i - 1]) / a
    var next: float = float(f[i + 1] - f[i]) / b
    return (3.0*(a + b)) / ((2.0*b + a)/prev + (b + 2.0*a)/next)

static func _first_frame(t: float) -> float:
    var i := 0
    while i < 4 and t > FIRST_TIMES[i + 1]:
        i += 1
    var width: float = FIRST_TIMES[i + 1] - FIRST_TIMES[i]
    var u: float = (t - FIRST_TIMES[i]) / width
    var u2: float = u*u
    var u3: float = u2*u
    return (2.0*u3-3.0*u2+1.0)*FIRST_FRAMES[i] + (u3-2.0*u2+u)*width*_slope(FIRST_TIMES,FIRST_FRAMES,i)         + (-2.0*u3+3.0*u2)*FIRST_FRAMES[i+1] + (u3-u2)*width*_slope(FIRST_TIMES,FIRST_FRAMES,i+1)

static func default_duration(stage: int) -> float:
    if stage == 0:
        return 0.450
    return (SECOND_PREP if stage == 1 else THIRD_PREP) + float(END[stage] - RELEASE[stage])/SOURCE_FPS

static func duration(stage: int, fps: float) -> float:
    return default_duration(stage)*SOURCE_FPS/fps

static func frame_for_time(stage: int, seconds: float, fps: float) -> float:
    var t: float = clampf(seconds*fps/SOURCE_FPS, 0.0, default_duration(stage))
    if stage == 0:
        return _first_frame(t)
    var prep: float = SECOND_PREP if stage == 1 else THIRD_PREP
    if t < prep:
        return lerpf(float(START[stage]), float(RELEASE[stage]), t/prep)
    return minf(float(END[stage]), float(RELEASE[stage])+(t-prep)*SOURCE_FPS)

static func time_for_frame(stage: int, marker: float, fps: float) -> float:
    if marker <= float(START[stage]):
        return 0.0
    if marker >= float(END[stage]):
        return duration(stage,fps)
    if stage > 0:
        var prep: float = SECOND_PREP if stage == 1 else THIRD_PREP
        var baseline: float = prep + (marker-float(RELEASE[stage]))/SOURCE_FPS
        if marker < float(RELEASE[stage]):
            baseline = prep*(marker-float(START[stage]))/float(RELEASE[stage]-START[stage])
        return baseline*SOURCE_FPS/fps
    # The strictly increasing first stage is inverted only for fixed marker
    # queries; its pose, pursuit and ribbon can evaluate the forward curve.
    var lo := 0.0
    var hi := default_duration(0)
    for _iteration in range(22):
        var mid := (lo+hi)*0.5
        if _first_frame(mid) < marker:
            lo = mid
        else:
            hi = mid
    return (lo+hi)*0.5*SOURCE_FPS/fps

static func prep_sample(stage: int, seconds: float, fps: float) -> Vector3:
    if stage == 0:
        return Vector3(-1,-1,0)
    var t: float = seconds*fps/SOURCE_FPS
    var times: Array = PREP_TIMES[stage-1]
    var frames: Array = PREP_FRAMES[stage-1]
    if t >= float(times[-1]):
        return Vector3(-1,-1,0)
    var i := 0
    while i < times.size() - 2 and t > times[i+1]:
        i += 1
    var u := clampf((t-float(times[i]))/float(times[i+1]-times[i]),0.0,1.0)
    # Blend adjacent authored keys in the preparation only. Keep a shared
    # sample for torso, blade, wrist, grip, fingers and ground clearance.
    var eased := u*u*(3.0-2.0*u)
    if times.size() > 2:
        # Do not stop mid-lift at the third-stage contour key.
        eased = u*u*(2.0-u) if i==0 else u+u*u-u*u*u
    return Vector3(float(frames[i]),float(frames[i+1]),eased)


static func preparation_pitch(stage: int, pose_sample: Vector3) -> float:
    if pose_sample.x < 0.0 or stage == 0 or (stage == 2 and pose_sample.x < 65.0):
        return 0.0
    var keys: Array = PITCH_KEYS[stage-1]
    var x: float = clampf(pose_sample.z,0.0,1.0)*float(keys.size()-1)
    var i := mini(floori(x),keys.size()-2)
    var u := x-float(i)
    return lerpf(float(keys[i]),float(keys[i+1]),u*u*(3.0-2.0*u))
