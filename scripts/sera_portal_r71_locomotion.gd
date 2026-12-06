extends RefCounted
## R71 cyclic steady-state banks. Native transitions and hinge correction remain in the rig.
const Std = preload("res://assets/sera_portal_r71_standard.gd")
const Bird = preload("res://assets/sera_portal_r71_bird.gd")
const DIRECTIONS: int = 24
const PHASES: int = 32
const FRAME_BYTES: int = 158
var mode: String = ""
var speed: float = 0.0
var _std: PackedByteArray = Marshalls.base64_to_raw("".join(PackedStringArray(Std.CHUNKS)))
var _bird: PackedByteArray = Marshalls.base64_to_raw("".join(PackedStringArray(Bird.CHUNKS)))
var _data: PackedByteArray
var _speeds: Array = []
var _ids: Array = []
var _indices: Dictionary = {}

func select(legs: String) -> bool:
    var next: String = ""
    if legs == "A" and _std.size() == Std.SPEEDS.size()*DIRECTIONS*PHASES*FRAME_BYTES:
        next = "A"
    elif legs == "C" and _bird.size() == Bird.SPEEDS.size()*DIRECTIONS*PHASES*FRAME_BYTES:
        next = "C"
    if next == mode:
        return false
    mode = next
    speed = 0.0
    _indices.clear()
    _ids = []
    _speeds = []
    _data = PackedByteArray()
    if mode != "":
        _data = _bird if mode == "C" else _std
        _ids = Bird.UUIDS if mode == "C" else Std.UUIDS
        _speeds = Bird.SPEEDS if mode == "C" else Std.SPEEDS
        for i in range(_ids.size()):
            _indices[_ids[i]] = i
    return true

func active() -> bool:
    return mode != ""

func ids() -> Array:
    return _ids

func has_bone(uid: String) -> bool:
    return _indices.has(uid)

func _direction_value(values: Array, angle: float) -> float:
    var d: float = fposmod(angle/TAU, 1.0)*DIRECTIONS
    var i: int = floori(d)
    return lerpf(float(values[i]), float(values[(i+1)%DIRECTIONS]), d-i)

func reference(angle: float) -> float:
    return _direction_value(Bird.REFERENCES, angle) if mode == "C" else 4.0625

func direction_factor(angle: float) -> float:
    # Retain equipment forward speed as the physical baseline; relative
    # bird directional envelope and the extra lateral 85% are from the portal.
    if mode != "C":
        return 1.0
    return reference(angle)/float(Bird.REFERENCES[0])*(1.0-0.15*pow(sin(angle),4.0))

func base_cycle(angle: float) -> float:
    return _direction_value(Bird.CYCLES,angle) if mode == "C" else 4.0625*0.5333333333

func phase_rate(angle: float) -> float:
    var ratio: float = clampf(speed/reference(angle),0.5,1.6)
    var cadence: float = 1.0
    if ratio < 0.8:
        cadence = lerpf(0.75,0.9,(ratio-0.5)/0.3)
    elif ratio < 1.0:
        cadence = lerpf(0.9,1.0,(ratio-0.8)/0.2)
    elif ratio < 1.2:
        cadence = lerpf(1.0,1.05,(ratio-1.0)/0.2)
    elif ratio < 1.4:
        cadence = lerpf(1.05,1.1,(ratio-1.2)/0.2)
    else:
        cadence = lerpf(1.1,1.15,(ratio-1.4)/0.2)
    var stride: float = ratio/cadence
    var cycle: float = base_cycle(angle)
    var rate: float = speed/maxf(cycle*stride,0.001)
    if mode == "A":
        var rear: float = smoothstep(115.0,155.0,absf(rad_to_deg(wrapf(angle,-PI,PI))))
        var rear_cycle: float = 0.90+0.75*smoothstep(0.0,4.0625,speed)
        rate = lerpf(rate,speed/rear_cycle,rear)
    return rate

func _frame(s: int, d: int, p: int) -> int:
    return ((s*DIRECTIONS+posmod(d,DIRECTIONS))*PHASES+posmod(p,PHASES))*FRAME_BYTES

func _quat(offset: int) -> Quaternion:
    return Quaternion(float(_data.decode_s16(offset)),float(_data.decode_s16(offset+2)),
        float(_data.decode_s16(offset+4)),float(_data.decode_s16(offset+6))).normalized()

func _root(offset: int) -> Vector3:
    return Vector3(_data.decode_s16(offset+152),_data.decode_s16(offset+154),
        _data.decode_s16(offset+156))*0.001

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

func sample(uid: String, angle: float, phase: float) -> Dictionary:
    var query: float = speed/reference(angle) if mode == "C" else speed
    query = clampf(query,float(_speeds[0]),float(_speeds[-1]))
    var hi: int = 1
    while hi < _speeds.size()-1 and query > float(_speeds[hi]):
        hi += 1
    var lo: int = hi-1
    var alpha: float = (query-float(_speeds[lo]))/(float(_speeds[hi])-float(_speeds[lo]))
    var d: float = fposmod(angle/TAU,1.0)*DIRECTIONS
    var p: float = fposmod(phase,1.0)*PHASES
    var di: int = floori(d)
    var pi: int = floori(p)
    var offset: int = int(_indices[uid])*8
    var a: Dictionary = _plane(lo,di,pi,d-di,p-pi,offset)
    var b: Dictionary = _plane(hi,di,pi,d-di,p-pi,offset)
    return {"rotation":(a["rotation"] as Quaternion).slerp(b["rotation"] as Quaternion,alpha).normalized(),
        "position":(a["position"] as Vector3).lerp(b["position"] as Vector3,alpha),"scale":Vector3.ONE}
