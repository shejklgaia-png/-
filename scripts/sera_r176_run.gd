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

# Standard ankles are flexion hinges during ordinary locomotion. Extract
# only the toe's elevation in the shin frame; neither an authored heading
# nor a backward-facing quaternion can turn the shoe around the shin.
static func ankle_pitch_only(rotation: Quaternion) -> Quaternion:
    var toe: Vector3 = rotation * Vector3.FORWARD
    return Quaternion(Vector3.RIGHT, asin(clampf(toe.y, -1.0, 1.0)))

func sample(index: int, angle: float, phase: float) -> Dictionary:
    _window(angle, phase)
    var root := UPPER_BYTES + leg_offset * LEG_BYTES
    var i := index * 8 if index < 13 else root + 6 + (index-13) * 8
    var rot := _rotation(a+i).slerp(_rotation(b+i), along).slerp(
        _rotation(c+i).slerp(_rotation(d+i), along), across).normalized()
    if index == 15 or index == 18:
        rot = ankle_pitch_only(rot)
    var offset := Vector3.ZERO
    if index == 0:
        offset = _waist(a+root).lerp(_waist(b+root), along).lerp(
            _waist(c+root).lerp(_waist(d+root), along), across)
        offset.y += floor_bias
    return {"rotation": rot, "position": offset, "scale": Vector3.ONE}

# The bake contains the alternating transfer. Only the world anchor needs
# live actor displacement. Ease out before lift and bound corrections on cuts.
func anchor(side: int, heading: float, phase: float, current: Transform3D) -> Transform3D:
    var sector := smoothstep(229.0, 244.0, heading) * (1.0 - smoothstep(257.0, 270.0, heading))
    var lateral := smoothstep(234.0, 267.0, heading)
    var mid := lerpf(0.222, -0.20, lateral) if side == 0 else lerpf(0.73, 0.414, lateral)
    var gap := absf(wrapf(phase - mid, -0.5, 0.5))
    if sector <= 0.23 or gap >= 0.315:
        planted[side] = false
        return current
    if not planted[side]:
        if gap >= 0.13:
            return current
        anchors[side] = current.origin
        planted[side] = true
    var weight := smoothstep(0.23, 0.97, sector) * (1.0 - smoothstep(0.143, 0.315, gap))
    var shift := anchors[side] - current.origin
    shift.y = 0.0
    # A planted ankle has a position target only. Its heading follows the
    # constrained leg, not a world-space orientation captured on contact.
    return Transform3D(current.basis, current.origin + shift.limit_length(0.115) * weight)
