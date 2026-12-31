extends RefCounted
## 走りの途中で、進む向きや姿勢の元が急に変わった時に、足と腰を1コマで跳ばせない。
## 変わった分を「ずれ」として残し、足が宙にある間だけ消す。床に着いた足は動かさない。
const AIR_SECONDS := 0.075
const TURN_SECONDS := 0.070
## 着いた足が元の位置からこれより離れたら、踏み替えて追いつく(m)。
const STRETCH := 0.34
var _seen := [Vector3.INF, Vector3.INF]
var _pace := [Vector3.ZERO, Vector3.ZERO]
var _off := [Vector3.ZERO, Vector3.ZERO]
var _hop := [0.0, 0.0]
var _yaw := {}
var _shown := [Vector3.INF, Vector3.INF]
var _rise := [0.0, 0.0]
## 向きを変え続けている間は真
var turning := false
## 向きを変えている間は、1コマでこれより跳んだら「ずれ」として受ける(m)。まっすぐ走る間の速い振り出しは、ずれに数えない
var leap := 0.22
var _fresh := [0.0, 0.0]
const SKIM := 0.042

func reset() -> void:
    _seen = [Vector3.INF, Vector3.INF]
    _off = [Vector3.ZERO, Vector3.ZERO]
    _hop = [0.0, 0.0]
    _shown = [Vector3.INF, Vector3.INF]
    _rise = [0.0, 0.0]
    _yaw.clear()

## point は元の足首の行き先(世界)、gap は床からの高さ。turned はこのコマで向きが変わったか。
func foot(side: int, point: Vector3, gap: float, turned: bool, delta: float) -> Vector3:
    var seen: Vector3 = _seen[side]
    if delta <= 0.0:
        return point + (_off[side] as Vector3) + Vector3.UP * float(_hop[side])
    if seen.is_finite():
        var jump := seen + (_pace[side] as Vector3) * delta - point
        if turned or float(_fresh[side]) > 0.0 and jump.length() > leap:
            _off[side] += jump
        else:
            _pace[side] = (point - seen) / delta
    else:
        _pace[side] = Vector3.ZERO
    _seen[side] = point
    var off: Vector3 = _off[side]
    var flat := Vector3(off.x, 0.0, off.z)
    var free := smoothstep(0.012, 0.05, gap)
    # 伸びきる前に、着いた足も軽く上げて踏み替える
    free = maxf(free, smoothstep(STRETCH * 0.8, STRETCH, flat.length()))
    off.y *= exp(-delta / 0.03)
    _off[side] = Vector3(0.0, off.y, 0.0) + flat * exp(-delta * free / AIR_SECONDS)
    _hop[side] = lerpf(_hop[side], 0.05 * free * smoothstep(0.03, 0.16, flat.length()) * (1.0 - smoothstep(0.03, 0.12, gap)), 1.0 - exp(-delta / 0.025))
    var out := point + (_off[side] as Vector3)
    out.y = maxf(out.y, point.y - gap) + float(_hop[side])
    # 床すれすれで流れる足は、擦って見えないように床から離しておく
    var last: Vector3 = _shown[side]
    if last.is_finite():
        var pace := Vector2(out.x - last.x, out.z - last.z).length() / delta
        var room := out.y - (point.y - gap)
        _fresh[side] = 1.0 if turned or turning else maxf(0.0, float(_fresh[side]) - delta / 0.6)
        var want := maxf(0.0, SKIM - room) * smoothstep(0.5, 1.8, pace) * minf(1.0, float(_fresh[side]) * 2.0)
        _rise[side] = lerpf(_rise[side], want, 1.0 - exp(-delta / (0.008 if want > float(_rise[side]) else 0.020)))
        out.y += float(_rise[side])
    _shown[side] = out
    return out

## 腰や胸の向き(世界、ラジアン)を、急に変わった分だけ遅らせて返す。
func yaw(key: String, value: float, turned: bool, delta: float) -> float:
    var s: Array = _yaw.get(key, [])
    if s.is_empty():
        _yaw[key] = [value, 0.0, 0.0]
        return value
    if delta > 0.0:
        var jump := wrapf(float(s[0]) + float(s[1]) * delta - value, -PI, PI)
        if turned:
            s[2] = wrapf(float(s[2]) + jump, -PI, PI)
        else:
            s[1] = wrapf(value - float(s[0]), -PI, PI) / delta
        s[0] = value
        s[2] = float(s[2]) * exp(-delta / TURN_SECONDS)
    return value + float(s[2])
