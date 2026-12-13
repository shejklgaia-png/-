extends RefCounted
## R17.6 RUN only. Same joint order and local offsets as the V116 sampler.
## The gameplay controller still owns actual velocity, turns, START and STOP.
const Bank = preload("res://assets/sera_r176_motion_data.gd")
const PHASES := 32
const UPPER_BYTES := 13 * 8
const LEG_BYTES := 6 + 6 * 8
const FRAME := UPPER_BYTES + 3 * LEG_BYTES
const REFERENCE_SPEED := 4.0625
const FORWARD_CYCLE := REFERENCE_SPEED / 1.875
const BACK_CYCLE := 2.10
const SETS := {"A": 0, "WHT": 1, "ARIA": 2}
static var data := PackedByteArray()
var active := false
var leg_offset := -1
var floor_bias := 0.0
var last_angle := INF
var last_phase := INF
var a := 0
var b := 0
var c := 0
var d := 0
var across := 0.0
var along := 0.0
var previous_local: Array[Vector3] = [Vector3.INF, Vector3.INF]
var planted := [false, false]
var anchors: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

func select_legs(legs: String, floor_y: float) -> void:
    # The WAIT grounding cache can vary by loadout. Undo its offset once
    # in the RUN sample, including the endpoint used by the START solver.
    floor_bias = floor_y
    var offset: int = int(SETS.get(legs, -1))
    if offset == leg_offset:
        return
    release()
    leg_offset = offset
    if offset >= 0 and data.is_empty():
        var size: int = Bank.HEADINGS.size() * PHASES * FRAME
        data = Marshalls.base64_to_raw(Bank.DATA).decompress(size, FileAccess.COMPRESSION_DEFLATE)
        if data.size() != size:
            data.clear()
            push_warning("SERA R17.6 motion unavailable, using V116")
    active = offset >= 0 and not data.is_empty()

func release() -> void:
    previous_local[0] = Vector3.INF
    previous_local[1] = Vector3.INF
    planted[0] = false
    planted[1] = false

static func cycle_length(degrees: float) -> float:
    var rear := smoothstep(0.0, 45.0, 90.0 - absf(fposmod(degrees, 360.0) - 180.0))
    return lerpf(FORWARD_CYCLE, BACK_CYCLE, rear)

func _window(angle: float, phase: float) -> void:
    if angle == last_angle and phase == last_phase:
        return
    last_angle = angle
    last_phase = phase
    var heading := fposmod(rad_to_deg(angle), 360.0)
    var hi: int = Bank.HEADINGS.bsearch(heading, false)
    var lo := maxi(0, hi - 1)
    var next: float = 360.0 if hi == Bank.HEADINGS.size() else float(Bank.HEADINGS[hi])
    across = inverse_lerp(float(Bank.HEADINGS[lo]), next, heading)
    hi %= Bank.HEADINGS.size()
    var t := fposmod(phase, 1.0) * PHASES
    var p := floori(t)
    var q := (p + 1) % PHASES
    along = t - p
    a = (lo * PHASES + p) * FRAME
    b = (lo * PHASES + q) * FRAME
    c = (hi * PHASES + p) * FRAME
    d = (hi * PHASES + q) * FRAME

func _rotation(i: int) -> Quaternion:
    return Quaternion(data.decode_s16(i), data.decode_s16(i+2),
        data.decode_s16(i+4), data.decode_s16(i+6)).normalized()

func _waist(i: int) -> Vector3:
    return Vector3(data.decode_s16(i), data.decode_s16(i+2), data.decode_s16(i+4)) * 0.0001

# The Standard bind ankles are identity. Neither heading nor phase
# supplies a shoe rotation: contact leveling is solved from the live floor
# after the final leg pose; a transported foot stays at its initial angle.
func sample(index: int, angle: float, phase: float) -> Dictionary:
    if index == 15 or index == 18:
        return {"rotation": Quaternion.IDENTITY, "position": Vector3.ZERO, "scale": Vector3.ONE}
    _window(angle, phase)
    var root := UPPER_BYTES + leg_offset * LEG_BYTES
    var i := index * 8 if index < 13 else root + 6 + (index-13) * 8
    var rot := _rotation(a+i).slerp(_rotation(b+i), along).slerp(
        _rotation(c+i).slerp(_rotation(d+i), along), across).normalized()
    var offset := Vector3.ZERO
    if index == 0:
        offset = _waist(a+root).lerp(_waist(b+root), along).lerp(
            _waist(c+root).lerp(_waist(d+root), along), across)
        offset.y += floor_bias
    return {"rotation": rot, "position": offset, "scale": Vector3.ONE}

# Hold the contact point, never a world shoe orientation. Use the actual
# floor-relative height rather than a fixed phase specific to one sector.
# An abrupt change of direction or a collision can move the nominal ankle
# outside its reach. Let the anchor yield, then fade out with the lift.
func support(side: int, point: Vector3, gap: float, root: Vector3,
        velocity: Vector3, delta: float) -> Vector3:
    # The lateral bank has a second low point while the foot is crossing.
    # Separate it from a plant using the unsolved trajectory. Combine local
    # motion with velocity so extra render frames don't look like stops.
    var local := point-root
    if previous_local[side].is_finite() and delta > 0.0001:
        var rate := (local-previous_local[side])/delta+velocity
        var travel := Vector2(rate.x,rate.z).length()
        var lift := 0.038*smoothstep(2.2,5.8,travel)*(1.0-smoothstep(0.015,0.08,gap))
        point.y += lift
        gap += lift
    previous_local[side] = local
    if gap >= 0.075:
        planted[side] = false
        return point
    if not planted[side]:
        if gap > 0.004:
            return point
        anchors[side] = point
        planted[side] = true
    var shift := anchors[side]-point
    shift.y = 0.0
    shift = shift.limit_length(0.17)
    anchors[side] = point+shift
    return point+shift*(1.0-smoothstep(0.005,0.075,gap))
