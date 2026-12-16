extends RefCounted
## Normal NEON locomotion authored rails for high lateral and rear stances.
## World player velocity stays in V107. A left and right cycle is four metres
## at reference speed; support interval, not cadence, shortens towards the side.
const Front = preload("res://scripts/sera_neon_race.gd")
const SIDE_SUPPORT := 0.132
const REAR_SUPPORT := 0.171
const OUTER_WAIST := [Vector2(0.0,0.865), Vector2(0.055,0.854),
    Vector2(0.139,0.867), Vector2(0.212,0.879), Vector2(0.316,0.894),
    Vector2(0.414,0.887), Vector2(0.471,0.869), Vector2(0.5,0.865)]
const OUTER_CLEARANCE := [Vector2(0.0,0.0),Vector2(0.12,0.18),
    Vector2(0.28,0.68),Vector2(0.42,1.0),Vector2(0.63,0.82),
    Vector2(0.80,0.43),Vector2(0.93,0.09),Vector2(1.0,0.0)]

static func blend(angle: float) -> float:
    return smoothstep(36.0,74.0,absf(wrapf(angle,-180.0,180.0)))

static func stance_seconds(angle: float) -> float:
    var rear := smoothstep(120.0,168.0,absf(wrapf(angle,-180.0,180.0)))
    return lerpf(Front.STANCE_SECONDS,lerpf(SIDE_SUPPORT,REAR_SUPPORT,rear),blend(angle))

static func hip_height(phase: float, angle: float) -> float:
    return lerpf(Front.hip_height(phase),
        Front.sample(OUTER_WAIST,fposmod(phase,0.5)),blend(angle))

static func flight(phase: float, side: int, stride: float, angle: float) -> Vector3:
    var outer := blend(angle)
    if outer <= 0.00001:
        return Front.flight(phase,side,stride)
    var t := fposmod(phase+0.5*side,1.0)
    var seconds := stance_seconds(angle)
    var support := seconds/Front.CYCLE
    var h := 0.5*seconds*Front.REFERENCE_SPEED*stride
    var lane := lerpf(Front.LANE,0.082,outer)
    var sign_x := -1.0 if side==0 else 1.0
    if t <= support:
        var release := 0.024*smoothstep(support-0.021/Front.CYCLE,support,t)
        return Vector3(sign_x*lane,release,lerpf(-h,h,t/support))
    var u := (t-support)/(1.0-support)
    var clip_lift := lerpf(Front.HOP*Front.sample(Front.SWING_Y,u),
        0.249*Front.sample(OUTER_CLEARANCE,u),outer)
    var release_tail := 0.024*(1.0-smoothstep(0.0,0.085,u))
    # Widen the free shoe slightly during the transfer, never its contact lane.
    var clearance := maxf(clip_lift,release_tail)
    var sweep := lerpf(Front.SWING_LANE,0.045,outer)*Front.sample(Front.SWING_X,u)
    return Vector3(sign_x*(lane+sweep),clearance,h*Front.sample(Front.SWING_Z,u))
