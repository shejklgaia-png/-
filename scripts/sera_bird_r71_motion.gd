extends RefCounted
## Bird C only. R71 steady RUN, R37 base + R51 lateral hop + R52 final hinge.
## Source Create_Tool 843fe681670b3c353aee472bebdaac6f975b7224.
const Bank = preload("res://assets/sera_portal_r71_bird.gd")
const DIRECTIONS: int = 24
const PHASES: int = 32
const FRAME_BYTES: int = 158
# Lowest support sole across the continuity-filtered cycle, recalculated in native BirdLeg
# mesh coordinates including the -22.5 degree foot element rotation.
const SUPPORT_SOLE = [0.013,0.022,0.015,0.012,0.012,0.009,0.01,0.008,-0.001,0.009,0.012,0.005,0,0.004,0.01,0.011,0.009,0.004,0.01,0.009,0.007,0.005,0.004,-0.001,0.012,0.001,0.002,0.003,0.007,0.008,0.008,0.01,0,0.005,0.003,-0.003,-0.005,-0.005,0.006,0.005,0.001,0.008,0.007,0.009,0.006,-0.002,-0.003,0.003,-0.004,0.001,0.004,0.003,0.002,0.007,0.007,0.009,-0.001,-0.001,-0.002,-0.002,0.001,0,-0.007,-0.004,-0.002,0.009,0.006,0.008,0.004,-0.007,-0.014,-0.005]
var data: PackedByteArray
var indices: Dictionary = {}
func _init() -> void:
    data = Marshalls.base64_to_raw("".join(PackedStringArray(Bank.CHUNKS)))
    for i in range(Bank.UUIDS.size()):
        indices[Bank.UUIDS[i]] = i

func valid(bones: Dictionary) -> bool:
    if data.size() != Bank.SPEEDS.size()*DIRECTIONS*PHASES*FRAME_BYTES:
        return false
    for uid in Bank.UUIDS:
        if not bones.has(uid):
            return false
    return true

func has_bone(uid: String) -> bool:
    return indices.has(uid)

func _direction_value(values: Array, angle: float) -> float:
    var d: float = fposmod(angle/TAU,1.0)*DIRECTIONS
    var i: int = floori(d)
    return lerpf(float(values[i]),float(values[(i+1)%DIRECTIONS]),d-i)

func direction_reference_speed(angle: float) -> float:
    return _direction_value(Bank.REFERENCES,angle)

func direction_factor(angle: float) -> float:
    return direction_reference_speed(angle)/float(Bank.REFERENCES[0])*(1.0-0.15*pow(sin(angle),4.0))

func phase_rate(angle: float, speed: float, ratio: float) -> float:
    var cadence: float = 1.0
    var r: float = clampf(ratio,0.5,1.6)
    if r < 0.8:
        cadence = lerpf(0.75,0.9,(r-0.5)/0.3)
    elif r < 1.0:
        cadence = lerpf(0.9,1.0,(r-0.8)/0.2)
    elif r < 1.2:
        cadence = lerpf(1.0,1.05,(r-1.0)/0.2)
    elif r < 1.4:
        cadence = lerpf(1.05,1.1,(r-1.2)/0.2)
    else:
        cadence = lerpf(1.1,1.15,(r-1.4)/0.2)
    return maxf(speed,0.0)/maxf(_direction_value(Bank.CYCLES,angle)*r/cadence,0.001)

func _frame(s: int, d: int, p: int) -> int:
    return ((s*DIRECTIONS+posmod(d,DIRECTIONS))*PHASES+posmod(p,PHASES))*FRAME_BYTES

func _quat(offset: int) -> Quaternion:
    return Quaternion(float(data.decode_s16(offset)),float(data.decode_s16(offset+2)),
        float(data.decode_s16(offset+4)),float(data.decode_s16(offset+6))).normalized()

func _root(offset: int) -> Vector3:
    return Vector3(data.decode_s16(offset+152),data.decode_s16(offset+154),
        data.decode_s16(offset+156))*0.001

func _plane(s: int, di: int, pi: int, da: float, pa: float, offset: int) -> Dictionary:
    var a: int = _frame(s,di,pi)
    var b: int = _frame(s,di,pi+1)
    var c: int = _frame(s,di+1,pi)
    var e: int = _frame(s,di+1,pi+1)
    var q: Quaternion = _quat(a+offset).slerp(_quat(b+offset),pa).slerp(
        _quat(c+offset).slerp(_quat(e+offset),pa),da).normalized()
    var pos: Vector3 = Vector3.ZERO
    if offset == 0:
        pos = _root(a).lerp(_root(b),pa).lerp(_root(c).lerp(_root(e),pa),da)
    return {"rotation":q,"position":pos,"scale":Vector3.ONE}

func sample(uid: String, angle: float, phase: float, speed_ratio: float) -> Dictionary:
    var query: float = speed_ratio
    query = clampf(query,float(Bank.SPEEDS[0]),float(Bank.SPEEDS[-1]))
    var hi: int = 1
    while hi < Bank.SPEEDS.size()-1 and query > float(Bank.SPEEDS[hi]):
        hi += 1
    var lo: int = hi-1
    var alpha: float = (query-float(Bank.SPEEDS[lo]))/(float(Bank.SPEEDS[hi])-float(Bank.SPEEDS[lo]))
    var d: float = fposmod(angle/TAU,1.0)*DIRECTIONS
    var p: float = fposmod(phase,1.0)*PHASES
    var di: int = floori(d)
    var pi: int = floori(p)
    var offset: int = int(indices[uid])*8
    var a: Dictionary = _plane(lo,di,pi,d-di,p-pi,offset)
    var b: Dictionary = _plane(hi,di,pi,d-di,p-pi,offset)
    return {"rotation":(a["rotation"] as Quaternion).slerp(b["rotation"] as Quaternion,alpha).normalized(),
        "position":(a["position"] as Vector3).lerp(b["position"] as Vector3,alpha),"scale":Vector3.ONE}

# Constant cycle floor by speed/direction, preserving the authored root bob
# and lateral airborne interval rather than pinning both feet every frame.
func support_sole(angle: float, ratio: float) -> float:
    var r: float = clampf(ratio,float(Bank.SPEEDS[0]),float(Bank.SPEEDS[2]))
    var hi: int = 1 if r <= float(Bank.SPEEDS[1]) else 2
    var lo: int = hi-1
    var t: float = (r-float(Bank.SPEEDS[lo]))/(float(Bank.SPEEDS[hi])-float(Bank.SPEEDS[lo]))
    var d: float = fposmod(angle/TAU,1.0)*DIRECTIONS
    var i: int = floori(d)
    var a: float = lerpf(float(SUPPORT_SOLE[lo*DIRECTIONS+i]),float(SUPPORT_SOLE[lo*DIRECTIONS+(i+1)%DIRECTIONS]),d-i)
    var b: float = lerpf(float(SUPPORT_SOLE[hi*DIRECTIONS+i]),float(SUPPORT_SOLE[hi*DIRECTIONS+(i+1)%DIRECTIONS]),d-i)
    return lerpf(a,b,t)
