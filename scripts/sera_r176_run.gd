extends RefCounted
## R17.6 RUN only. Same joint order and local offsets as the V116 sampler.
## The gameplay controller still owns actual velocity, turns, START and STOP.
const Bank = preload("res://assets/sera_r176_motion_data.gd")
const PHASES := 32
const TORSO_INDEX := 1
const CHEST_INDEX := 2
const UPPER_BYTES := 13 * 8
const LEG_BYTES := 6 + 6 * 8
const FRAME := UPPER_BYTES + 3 * LEG_BYTES
const REFERENCE_SPEED := 4.0625
const FORWARD_CYCLE := REFERENCE_SPEED / 1.875
const BACK_CYCLE := 2.10
# The bank has full forward strides from -45 to +45. Reuse the two
# outer strides in travel space up to the new symmetric sector edge.
const SOURCE_EDGE := 45.0
## 前走りをそのまま使う片側の角度と、後ろ走りへ替わり切る角度。左右で別に持つ（0が右、1が左）。
## 2026-12-31 ユーザー決定「右90°、左80°」。胸が左を向く長柄だけ、右も80度。
const EDGE_USUAL := [[90.0, 80.0], [125.0, 115.0]]
const EDGE_POLE := [[80.0, 80.0], [115.0, 115.0]]
## 決定の前の境のままにする脚。モノリスは脚の手調整が腰を大きく持ち上げるので、足が滑る（自動計算の走りで直す）。
const EDGE_BEFORE := [[125.0, 125.0], [160.0, 160.0]]
const KEEP_EDGE := ["S13", "NEON"]
## ネオンは専用の走りで、横までは腰が進む向きを向く。左右とも136度から149度の間で後ろ走りへ渡し、右後ろと左後ろで脚がねじれて重なるのを避ける。
const EDGE_NEON := [[136.0, 136.0], [149.0, 149.0]]
static var EDGES: Array = EDGE_USUAL[0]
static var FULLS: Array = EDGE_USUAL[1]
# Travel angles and corresponding authored strides, as shares of the edge-to-rear span.
const TURN_SHARE := [0.0, 0.0857, 0.3143, 0.4571, 0.6286, 0.8, 0.9714, 1.0]
const STRIDE_SHARE := [0.0, 0.0435, 0.3217, 0.4696, 0.5652, 0.7304, 0.9826, 1.0]
## 走る機体ごとに、計算の前に選ぶ。
static func choose_edge(legs: String, pole: bool) -> void:
    var pair: Array = (EDGE_NEON if legs == "NEON" else EDGE_BEFORE) if legs in KEEP_EDGE else (EDGE_POLE if pole else EDGE_USUAL)
    EDGES = pair[0]
    FULLS = pair[1]
static func rear(degrees: float) -> float:
    var d := wrapf(degrees, -180.0, 180.0)
    var side := 0 if d >= 0.0 else 1
    return smoothstep(EDGES[side], FULLS[side], absf(d))
# R07 shares the straight-leg modular link lengths and WHT sole contact
# plane. The live solver still samples the equipped R07 sole geometry.
const Letters = preload("res://scripts/sera_letter_machines.gd")
const SETS := {"A": 0, "WHT": 1, "ARIA": 2, "D02": 1, "VSP": 1, "S04": 1, "NEON": 1, "S13": 1, "S01": 1, "FIN": 1, "TIN": 1, "PAK": 1, "ORG": 1, "KRG": 1, "AST": 1, "IVR": 1, "HWK": 1, "DOM": 1, "GRN": 1, "RIN": 1, "VAL": 1, "OBS": 1, "SND": 1, "SWF": 1, "RBA": 1, "RBC": 1, "RBD": 1, "RBG": 1, "RBH": 1, "LPS": 1, "LNX": 1, "SHR": 1, "CRW": 1, "FLR": 1, "RAI": 1, "TAR": 1, "FUJ": 1, "HKG": 1, "SUI": 1, "RNG": 1, "MNO": 1, "SPK": 1, "TAL": 1, "BLD": 1, "WHL": 1, "GAI": 1, "KAM": 1, "BEN": 1, "BAN": 1, "MAK": 1, "MAR": 1, "TWN": 1, "DME": 1, "SOH": 1, "R07": 1}
static var data := PackedByteArray()
const HEAVY_SINK := 0.03
# 腰を自分の脚の高さに保って走る機体と、走る時の沈み込み（負は持ち上げ）。足先の道筋は標準の脚から取る（SeraRig._heavy_stride_goal）。
const OWN_SINK := {"RBA": 0.03, "RBC": 0.03, "RBD": 0.03, "RBG": 0.03, "RBH": 0.03, "LPS": 0.03, "LNX": 0.03, "SHR": 0.03, "CRW": 0.03, "FLR": 0.03, "RAI": 0.03, "TAR": 0.03, "FUJ": 0.03, "HKG": 0.03, "R07": HEAVY_SINK, "SUI": -0.03, "GAI": -0.05, "KAM": -0.05, "BEN": -0.05, "BAN": -0.05, "MAK": -0.05, "MAR": 0.0, "TWN": 0.0, "DME": 0.0, "SOH": 0.0, "VSP": 0.0, "RNG": 0.0, "MNO": 0.0, "SPK": 0.0, "TAL": 0.0, "BLD": 0.0, "WHL": 0.0}
static var OWN_HEIGHT: Dictionary = OWN_SINK.merged(Letters.SINK)
var active := false
var leg_offset := -1
var active_leg_set := ""
var floor_bias := 0.0
var last_angle := INF
var last_phase := INF
var a := 0
var b := 0
var c := 0
var d := 0
var across := 0.0
var along := 0.0
var reorient := false
var left_support_drop := 0.0
var yaw := Quaternion.IDENTITY
var torso_adjust := Quaternion.IDENTITY
var previous_local: Array[Vector3] = [Vector3.INF, Vector3.INF]
var planted := [false, false]
var anchors: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

func select_legs(legs: String, floor_y: float) -> void:
    # The WAIT grounding cache can vary by loadout. Undo its offset once
    # in the RUN sample, including the endpoint used by the START solver.
    floor_bias = floor_y
    var offset: int = int(SETS.get(legs, -1))
    if legs == active_leg_set and offset == leg_offset:
        return
    release()
    leg_offset = offset
    active_leg_set = legs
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
    return lerpf(FORWARD_CYCLE, BACK_CYCLE, rear(degrees))

static func _source_angle(travel: float) -> float:
    var side := 0 if travel >= 0.0 else 1
    var magnitude := absf(travel)
    if magnitude <= EDGES[side]:
        return minf(magnitude, SOURCE_EDGE)
    if magnitude >= FULLS[side]:
        return magnitude
    var u := inverse_lerp(EDGES[side], FULLS[side], magnitude)
    var i: int = TURN_SHARE.bsearch(u)
    var t := inverse_lerp(TURN_SHARE[i - 1], TURN_SHARE[i], u)
    return lerpf(SOURCE_EDGE, FULLS[side], lerpf(STRIDE_SHARE[i - 1], STRIDE_SHARE[i], t))

func _window(angle: float, phase: float) -> void:
    if angle == last_angle and phase == last_phase:
        return
    last_angle = angle
    last_phase = phase
    var travel := wrapf(rad_to_deg(angle), -180.0, 180.0)
    var magnitude := absf(travel)
    reorient = magnitude > SOURCE_EDGE and magnitude < FULLS[0 if travel >= 0.0 else 1]
    var heading := fposmod(travel, 360.0)
    left_support_drop = 0.0
    if reorient:
        # Pass through the authored lateral strides instead of directly
        # mixing opposing thigh swings, which would cancel the stride.
        var source := signf(travel) * _source_angle(travel)
        # Left support is centred just after phase wrap in the right crossover.
        # Ease it down to the floor before speed-based contact selection.
        var lateral := smoothstep(86.0, 101.0, source) * (1.0 - smoothstep(110.0, 122.0, source))
        var landing := absf(wrapf(phase - 0.02, -0.5, 0.5))
        left_support_drop = 0.093 * lateral * (1.0 - smoothstep(0.065, 0.235, landing))
        heading = fposmod(source, 360.0)
        yaw = Quaternion(Vector3.UP, deg_to_rad(source - travel))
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
    if reorient:
        # Undo all added travel yaw at the abdomen, in the tilted
        # waist's local frame. The legs keep their full travel angle.
        var waist := _sample_rotation(0)
        torso_adjust = (waist.inverse() * yaw.inverse() * waist).normalized()

func _sample_rotation(i: int) -> Quaternion:
    var first := _rotation(a+i).slerp(_rotation(b+i), along)
    if across == 0.0:
        return first.normalized()
    return first.slerp(_rotation(c+i).slerp(_rotation(d+i), along), across).normalized()

func _rotation(i: int) -> Quaternion:
    return Quaternion(data.decode_s16(i), data.decode_s16(i+2),
        data.decode_s16(i+4), data.decode_s16(i+6)).normalized()

func _waist(i: int) -> Vector3:
    return Vector3(data.decode_s16(i), data.decode_s16(i+2), data.decode_s16(i+4)) * 0.0001

# The Standard bind ankles are identity. Neither heading nor phase
# supplies a shoe rotation: contact leveling is solved from the live floor
# after the final leg pose; a transported foot stays at its initial angle.
func sample(index: int, angle: float, phase: float) -> Dictionary:
    # The standard abdomen and chest have aligned bind axes. Carry their
    # composed orientation at Torso and keep the chest socket at bind.
    if index == CHEST_INDEX or index == 15 or index == 18:
        return {"rotation": Quaternion.IDENTITY, "position": Vector3.ZERO, "scale": Vector3.ONE}
    _window(angle, phase)
    var root := UPPER_BYTES + leg_offset * LEG_BYTES
    var i := index * 8 if index < 13 else root + 6 + (index-13) * 8
    var rot := _sample_rotation(i)
    var offset := Vector3.ZERO
    if index == 0:
        offset = _waist(a+root).lerp(_waist(b+root), along).lerp(
            _waist(c+root).lerp(_waist(d+root), along), across)
        if reorient:
            rot = (yaw * rot).normalized()
            offset = yaw * offset
        offset.y += floor_bias
        if OWN_HEIGHT.has(active_leg_set):
            offset.y -= float(OWN_HEIGHT[active_leg_set])
        if active_leg_set == "NEON" or active_leg_set == "S04":
            # Use the authored forward/rear transition, not a new gait.
            # The two bind lengths need different pelvis heights. Keeping the
            # deep forward offset in reverse pinned both S04 boots too long.
            var turn := rear(rad_to_deg(angle))
            if active_leg_set == "NEON":
                offset.y -= lerpf(0.216, 0.158, turn)
            else:
                offset.y -= lerpf(0.180, 0.144, turn)
        if active_leg_set == "TIN":
            # ブリキ機の脚は共通脚より114mm短い。前進・横は90mm、後退は34mm腰を下げる。
            offset.y -= lerpf(0.090, 0.034, rear(rad_to_deg(angle)))
        if active_leg_set == "S13":
            # セラ13 重装型の脚は共通脚より225mm長い。黒鋼機と同じ考えで腰を下げる。
            offset.y -= lerpf(0.230, 0.150, rear(rad_to_deg(angle)))
        if active_leg_set == "AST":
            # アストラ機は腿が長く、すねと靴が短い。黒鋼機と同じ下げ方では足が床に届かず、浮いたまま走っていた。
            offset.y -= lerpf(0.290, 0.180, rear(rad_to_deg(angle)))
        if active_leg_set in ["KRG", "IVR"]:
            # 黒鋼機の脚は共通脚より193mm長い。膝を曲げた分だけ余るので腰を下げる。
            offset.y -= lerpf(0.190, 0.120, rear(rad_to_deg(angle)))
    elif index == TORSO_INDEX:
        rot = (rot * _sample_rotation(CHEST_INDEX * 8)).normalized()
        if reorient:
            rot = (torso_adjust * rot).normalized()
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
    if side == 0 and left_support_drop > 0.0:
        var drop := minf(maxf(0.0, gap), left_support_drop)
        point.y -= drop
        gap -= drop
    var local := point-root
    if previous_local[side].is_finite() and delta > 0.0001:
        var rate := (local-previous_local[side])/delta+velocity
        var travel := Vector2(rate.x,rate.z).length()
        var lift := 0.038*smoothstep(2.2,5.8,travel)*(1.0-smoothstep(0.015,0.08,gap))
        if active_leg_set == "LNX":
            # 細く長い足。止まる前の足が床すれすれを流れるので、遅い動きでも床から離しておく。
            lift = 0.045*smoothstep(1.2,3.4,travel)*(1.0-smoothstep(0.015,0.08,gap))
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
    if active_leg_set == "NEON" or active_leg_set == "S04":
        # The fitted leg has a shorter travel envelope. Roll off the support
        # at toe-off instead of dragging an exhausted anchor along the floor.
        var separation := 0.018 * smoothstep(0.148, 0.205, shift.length()) * (1.0 - smoothstep(0.004, 0.05, gap))
        point.y += separation
        gap += separation
    shift = shift.limit_length(0.17)
    anchors[side] = point+shift
    return point+shift*(1.0-smoothstep(0.005,0.075,gap))
