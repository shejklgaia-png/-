extends RefCounted
## The original signed WR05 bank is one ordered source axis (ready 0, then 1..135).
## Only this time map decides where a strike ends. It never selects/edits a pose.
const SOURCE_FPS := 60.0
const START := [1, 19, 53]
const END := [19, 53, 122]
const RELEASE := [8, 41, 110]
const ORIGINAL_END := [34, 80, 135]
const STARTUP_SECONDS := [0.290, 0.490, 1.050]
const TOTAL_SECONDS := [0.450, 0.650, 1.210]
# Knots describe only clock rate. Every adjacent source key in between is used.
# The two trailing first-stage knots preserve the adopted 0.8 curve tangent.
const FRAMES := [[1.0,6.0,7.0,8.0,10.0,19.0,24.0,34.0],
    [19.0,34.0,41.0,45.0,53.0],
    [53.0,80.0,101.0,110.0,115.0,122.0]]
const TIMES := [[0.0,0.205,0.245,0.290,0.322,0.450,0.530,0.6875],
    [0.0,0.300,0.490,0.543,0.650],
    [0.0,0.475,0.823,1.050,1.117,1.210]]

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

static func _frame(stage: int, t: float) -> float:
    var timings: Array = TIMES[stage]
    var frames: Array = FRAMES[stage]
    var i := 0
    while i < timings.size() - 2 and t > timings[i + 1]:
        i += 1
    var width: float = timings[i + 1] - timings[i]
    var u: float = (t - timings[i]) / width
    var u2: float = u*u
    var u3: float = u2*u
    return (2.0*u3-3.0*u2+1.0)*frames[i] + (u3-2.0*u2+u)*width*_slope(timings,frames,i) + (-2.0*u3+3.0*u2)*frames[i+1] + (u3-u2)*width*_slope(timings,frames,i+1)

static func default_duration(stage: int) -> float:
    return float(TOTAL_SECONDS[stage])

static func duration(stage: int, fps: float) -> float:
    return default_duration(stage)*SOURCE_FPS/fps

static func frame_for_time(stage: int, seconds: float, fps: float) -> float:
    var t: float = clampf(seconds*fps/SOURCE_FPS, 0.0, default_duration(stage))
    return _frame(stage,t)

static func time_for_frame(stage: int, marker: float, fps: float) -> float:
    if marker <= float(START[stage]):
        return 0.0
    if marker >= float(END[stage]):
        return duration(stage,fps)
    var lo := 0.0
    var hi := default_duration(stage)
    for _iteration in range(46):
        var mid := (lo+hi)*0.5
        if _frame(stage,mid) < marker:
            lo = mid
        else:
            hi = mid
    return (lo+hi)*0.5*SOURCE_FPS/fps

# On a standalone swing the old authored tail plays outside contact before
# the game's original READY return. A buffered next attack receives those
# same tail poses inside its preparation instead, never twice.
static func tail_duration(stage: int, fps: float) -> float:
    return float(ORIGINAL_END[stage] - END[stage]) / fps
