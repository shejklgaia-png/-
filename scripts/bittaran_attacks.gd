extends RefCounted
const BittaranTuning = preload("res://scripts/bittaran_tuning.gd")
## Bittaran's twelve combinations: each real leg can STOMP, KICK or SWEEP.
## Timings are in physics seconds, independent of the authored locomotion clip.
const R5Timing = preload("res://scripts/bittaran_r5_timing.gd")
var use_r5: bool = false
const LEG_IDS: Array[String] = ["leg_fl", "leg_fr", "leg_rl", "leg_rr"]
const ATTACK_KINDS: Array[String] = ["stomp", "kick", "sweep"]
# Three confirmed SERA hits against Bittaran reserve the NEXT boss attack.
const RECEIVED_HITS_FOR_STOMP: int = 3
# v450: preserve authored front and rear Blockbench source clips and let only
# a real-time attack director control entry, clip-speed warp, holding,
# and post-attack return. No procedural attack aiming/rewriting.
const ORIGINAL_ATTACK_ONLY: bool = true
# v462 TIMING EXPERIMENT: toggle ONE bool off to restore v461 timing.
# All original durations and source animation keys remain unchanged.
const TIMING_TEST_ENABLED: bool = true
# v463: Independent, reversible experiment. true = chest and striker
# recover simultaneously; false = the original body-then-leg order.
# This does not change TIMING_TEST_ENABLED or its speed multipliers.
const TEST_PARALLEL_BODY_LEG_RETURN: bool = true
const TEST_ANTICIPATION_SPEED: float = 1.10
const TEST_HOME_RETURN_SPEED: float = 1.25
const TEST_NO_STOP_SECONDS: float = 0.0
const SOURCE_ENTRY_SECONDS: float = 0.32
# The new authored sweep contains its own windup and complete toe return.
# Keep only a short neutral-to-first-key transition before playback.
const SWEEP_ENTRY_SECONDS: float = 0.32
# Following BODY recovery, return the striking leg directly to Wait.
# No stomp windup, lift waypoint, or artificial bounce.
const SOURCE_LEG_RETURN_SECONDS: float = 1.20
const SOURCE_BODY_RETURN_SECONDS: float = 0.62
const SOURCE_KICK_STOMP_RETURN_SECONDS: float = (
    SOURCE_LEG_RETURN_SECONDS + SOURCE_BODY_RETURN_SECONDS)
const ORIGINAL_CLIP_LENGTHS: Dictionary = {
    "stomp": 1.75, "kick": 1.0, "sweep": 2.8
}
## The 22:13 source only has rear STOMP and SWEEP (not rear KICK).
const REAR_CLIP_LENGTHS: Dictionary = {
    "stomp": 1.0, "sweep": 2.5
}
const START_RANGE_METERS: float = 9.0
const STOMP_WINDUP_SECONDS: float = 1.25
# Head height is passed by the live combat controller. Standalone motion
# probes use the same 1.85m player capsule as main.gd.
const STOMP_PLAYER_HEAD_HEIGHT_METERS: float = 1.85
const STOMP_TRACK_FILTER_PER_SECOND: float = 16.0
const KICK_WINDUP_SECONDS: float = 0.70
const SWEEP_WINDUP_SECONDS: float = 0.70
const STOMP_STRIKE_SECONDS: float = 0.25
const KICK_STRIKE_SECONDS: float = 1.0
# v445: Wait -> authored sweep start takes 1.00s; the FULL outward
# stroke is 1.00s at a uniform 0.50x. The original turning key t=0.50
# is therefore reached at 2.00s after attack start. The original
# return t=0.50..1.50 stays 1.00x, no mid-outward slowdown segment.
const SWEEP_SOURCE_STRIKE_SECONDS: float = 1.50
const SWEEP_OUTBOUND_END_CLIP_SECONDS: float = 0.50
const SWEEP_OUTBOUND_TARGET_TOTAL_SECONDS: float = 2.00
const SWEEP_OUTBOUND_REAL_SECONDS: float = (
    SWEEP_OUTBOUND_TARGET_TOTAL_SECONDS - SWEEP_ENTRY_SECONDS)
const SWEEP_OUTBOUND_SPEED: float = (
    SWEEP_OUTBOUND_END_CLIP_SECONDS / SWEEP_OUTBOUND_REAL_SECONDS)
const SWEEP_STRIKE_SECONDS: float = (
    SWEEP_OUTBOUND_REAL_SECONDS +
    SWEEP_SOURCE_STRIKE_SECONDS - SWEEP_OUTBOUND_END_CLIP_SECONDS)
const STOMP_RECOVERY_SECONDS: float = 0.55
const KICK_RECOVERY_SECONDS: float = 0.60
# The source file already finishes the foot and chest recovery.
# This short handoff only bridges the displayed Wait/Idle contact pose.
const SWEEP_RECOVERY_SECONDS: float = 0.25
const BETWEEN_ATTACKS_SECONDS: float = 1.35
# Measured on the authored clips at boss scale: thrust sole, and swept leg.
# Both are metres from the hull to SERA, not from the resting foot.
const R5_KICK_RANGE_METERS: float = 7.4
const R5_SWEEP_RANGE_METERS: float = 7.1
# A blow starts from a leg that stands: one that is halfway through a step
# finishes it first.
const R5_STANDING_SOLE_METERS: float = 0.08
# v451: body-relative source clip reach sectors. Use the player's
# horizontal distance and bearing, not a generic 9m square hitbox.
# The STOMP is a close, all-side toe slam, KICK is a frontal thrust;
# the four-leg SWEEP covers mid/far and lateral/rear flanks. Every
# selection is also validated against the actual available foot.
const STOMP_RANGE_METERS: float = 3.00
# v542: front-only STOMP trigger reaches 3.7m from the LIVE sole.
# Rear STOMP stays at 3.0m; the existing attack-choice priority applies.
const FRONT_STOMP_RANGE_METERS: float = 3.70
# v541: broaden only the FRONT-leg KICK activation envelope.
# Use each live foot's actual sole, NOT the boss center; preserve STOMP
# for within 3m and the original Blockbench KICK hit geometry/timings.
# KICK can now be selected at a wider midrange or diagonal approach.
const KICK_MIN_RANGE_METERS: float = 3.10
const KICK_RANGE_METERS: float = 6.30
const KICK_HALF_ANGLE_DEGREES: float = 60.0
const SWEEP_MIN_RANGE_METERS: float = 2.70
const SWEEP_RANGE_METERS: float = 7.10
const SWEEP_HALF_ANGLE_DEGREES: float = 115.0
const REAR_SWEEP_HALF_ANGLE_DEGREES: float = 165.0
# v482: exact collision windows are user-authored SOURCE-CLIP seconds.
# Hit geometry is the rendered lower-leg AND foot mesh, both front and rear,
# left and right. Never derive these intervals from joint-stop guesses.
# Kick timing and damage remain unchanged.
const SOURCE_HIT_DELAY_SECONDS: float = 0.10
const KICK_EXTENSION_START_KEY_SECONDS: float = 0.25
const KICK_EXTENSION_END_KEY_SECONDS: float = 0.75
const SWEEP_FRONT_HIT_START_SECONDS: float = 0.50
const SWEEP_FRONT_HIT_END_SECONDS: float = 1.50
const SWEEP_REAR_HIT_START_SECONDS: float = 0.50
const SWEEP_REAR_HIT_END_SECONDS: float = 1.25
# The independent visual dirt trail follows the ORIGINAL first stroke:
# before v482, FX were authored over 0.75..1.25 (front) / 0.25..0.75
# (rear). Keep source-time FX unchanged when changing damage windows.
const SWEEP_FRONT_FIRST_STROKE_START_KEY_SECONDS: float = 0.50
const SWEEP_REAR_FIRST_STROKE_START_KEY_SECONDS: float = 0.50
const SWEEP_FRONT_FX_FIRST_STROKE_END_KEY_SECONDS: float = 1.50
const SWEEP_REAR_FX_FIRST_STROKE_END_KEY_SECONDS: float = 1.25

## The rendered LOWER-LEG and FOOT are still the only damage
## geometry. These are motion-time gates, not substitute hitboxes.

static func source_sweep_fx_window(attack_id: String,
        clip_time: float) -> bool:
    # Use the baked FX's OWN first grounded stroke, not the new, earlier
    # collision onset (which can precede foot-ground contact).
    var begin: float = (
        SWEEP_REAR_FIRST_STROKE_START_KEY_SECONDS
        if attack_id.begins_with("leg_r")
        else SWEEP_FRONT_FIRST_STROKE_START_KEY_SECONDS)
    var end: float = (
        SWEEP_REAR_FX_FIRST_STROKE_END_KEY_SECONDS
        if attack_id.begins_with("leg_r")
        else SWEEP_FRONT_FX_FIRST_STROKE_END_KEY_SECONDS)
    return clip_time >= begin - 0.000001 and (
        clip_time <= end + 0.000001)
static func source_hit_start_seconds(attack_kind: String,
        attack_id: String) -> float:
    if attack_kind == "kick" and attack_id.begins_with("leg_f"):
        return KICK_EXTENSION_START_KEY_SECONDS + SOURCE_HIT_DELAY_SECONDS
    if attack_kind == "sweep":
        # Both foot and lower-leg colliders begin at the exact requested
        # source timestamp, even if the sole has not yet reached ground.
        return (SWEEP_REAR_HIT_START_SECONDS
            if attack_id.begins_with("leg_r")
            else SWEEP_FRONT_HIT_START_SECONDS)
    return INF


static func source_hit_window(attack_kind: String, attack_id: String,
        clip_time: float) -> bool:
    var begin: float = source_hit_start_seconds(
        attack_kind, attack_id)
    if begin == INF or clip_time + 0.000001 < begin:
        return false
    var end: float = 0.0
    match attack_kind:
        "kick":
            end = KICK_EXTENSION_END_KEY_SECONDS
        "sweep":
            end = (SWEEP_REAR_HIT_END_SECONDS
                if attack_id.begins_with("leg_r")
                else SWEEP_FRONT_HIT_END_SECONDS)
        _:
            return false
    return clip_time <= end + 0.000001

# The leg-placement phase is outside every authored attack timeline.
# Its actual duration is owned by the four-foot IK controller.
# STOMP/KICK hold the final strike pose completely still for 1.5s.
# SWEEP has no hold and instead eases gently back over 1.4s.
const STOMP_POST_HIT_HOLD_SECONDS: float = 1.50
const KICK_POST_HIT_HOLD_SECONDS: float = 1.50
const SWEEP_POST_HIT_HOLD_SECONDS: float = 0.0

var kind: String = ""
## 壊れた脚の数。増えるほど、溜めをずらし、続けて打つ。
var broken_legs: int = 0
var pace_rng := RandomNumberGenerator.new()
var feint_seconds: float = 0.0
var link_count: int = 0
var link_wanted: bool = false
var leg_id: String = ""
var elapsed: float = 0.0
var cooldown: float = 0.0 if TIMING_TEST_ENABLED else 1.0
var next_kind_index: int = 0
var last_kind: String = ""
## 自機の床の上の速さ。戦闘側が毎コマ渡す。
var player_speed := Vector3.ZERO
## 出した技。後ろほど新しい。無い技は -1 で、いちばん古い扱いになる。
var used_kinds: Array[String] = []
var received_hit_count: int = 0
var guaranteed_stomp_pending: bool = false
## Someone who stays under the boss once a stomp is spent gets the thrust of a
## front leg next. It turns for this long to bring that leg to bear.
const STOMP_COUNTER_RANGE_METERS: float = 4.0
const STOMP_COUNTER_TURN_SECONDS: float = 1.75
var stomp_counter_left: float = 0.0
var next_leg_index: int = 0
var hit_consumed: bool = false
var preparing_stance: bool = false
var stomp_aim: Vector3 = Vector3.ZERO
var stomp_aim_valid: bool = false
# Snapshot of the *post-IK physical sole* used for selection, before
# the selected source animation/IK replant changes the displayed pose.
var selected_foot_world: Vector3 = Vector3.INF

func reset() -> void:
    stomp_counter_left = 0.0
    kind = ""
    leg_id = ""
    elapsed = 0.0
    cooldown = (TEST_NO_STOP_SECONDS
        if TIMING_TEST_ENABLED else 1.0)
    next_kind_index = 0
    last_kind = ""
    used_kinds.clear()
    received_hit_count = 0
    guaranteed_stomp_pending = false
    next_leg_index = 0
    hit_consumed = false
    preparing_stance = false
    stomp_aim_valid = false
    selected_foot_world = Vector3.INF

func cancel() -> void:
    stomp_counter_left = 0.0
    kind = ""
    leg_id = ""
    elapsed = 0.0
    cooldown = (TEST_NO_STOP_SECONDS
        if TIMING_TEST_ENABLED else BETWEEN_ATTACKS_SECONDS)
    hit_consumed = false
    preparing_stance = false
    stomp_aim_valid = false
    selected_foot_world = Vector3.INF

## A contact is counted by the battle's *actual* applied-damage route,
## not by input taps or a multi-frame hit effect. Once armed, further
## contacts keep the guarantee intact until a legal stomp is selected.
func register_received_hit() -> void:
    if guaranteed_stomp_pending:
        return
    received_hit_count += 1
    if received_hit_count >= RECEIVED_HITS_FOR_STOMP:
        received_hit_count = RECEIVED_HITS_FOR_STOMP
        guaranteed_stomp_pending = true


func _consume_guaranteed_stomp() -> void:
    if not guaranteed_stomp_pending:
        return
    guaranteed_stomp_pending = false
    received_hit_count = 0


func is_active() -> bool:
    return not kind.is_empty()

func _windup() -> float:
    match kind:
        "stomp": return STOMP_WINDUP_SECONDS
        "kick": return KICK_WINDUP_SECONDS
        _: return SWEEP_WINDUP_SECONDS

func _strike() -> float:
    match kind:
        "stomp": return STOMP_STRIKE_SECONDS
        "kick": return KICK_STRIKE_SECONDS
        _: return SWEEP_STRIKE_SECONDS

## Piecewise affine source clock, with constant speed per whole stroke:
## outward .50x from clip t=0 to .50; return 1.00x. No localized slow.
static func sweep_clip_time_at(real_strike_seconds: float) -> float:
    var t: float = clampf(real_strike_seconds,
        0.0, SWEEP_STRIKE_SECONDS)
    if t <= SWEEP_OUTBOUND_REAL_SECONDS:
        return t * SWEEP_OUTBOUND_SPEED
    return minf(SWEEP_SOURCE_STRIKE_SECONDS,
        SWEEP_OUTBOUND_END_CLIP_SECONDS
        + (t - SWEEP_OUTBOUND_REAL_SECONDS))

func _hold() -> float:
    match kind:
        "stomp": return STOMP_POST_HIT_HOLD_SECONDS
        "kick": return KICK_POST_HIT_HOLD_SECONDS
        _: return SWEEP_POST_HIT_HOLD_SECONDS

func _recovery() -> float:
    match kind:
        "stomp": return STOMP_RECOVERY_SECONDS
        "kick": return KICK_RECOVERY_SECONDS
        _: return SWEEP_RECOVERY_SECONDS

func _start(id: String, attack_kind: String,
        with_stance_preparation: bool = false) -> void:
    leg_id = id
    kind = attack_kind
    used_kinds.erase(attack_kind)
    used_kinds.append(attack_kind)
    elapsed = 0.0
    hit_consumed = false
    stomp_aim_valid = false
    selected_foot_world = Vector3.INF
    preparing_stance = with_stance_preparation
    feint_seconds = 0.0
    link_wanted = false
    if BittaranTuning.on:
        # 脚が無事なうちは、ほとんど素直に打つ。
        var odd: float = [0.25, 0.5, 0.6, 0.7, 0.75][clampi(broken_legs, 0, 4)]
        if pace_rng.randf() < odd:
            feint_seconds = BittaranTuning.feint * pace_rng.randf_range(0.5, 1.0)
        var link: float = [0.0, 0.35, 0.55, 0.7, 0.75][clampi(broken_legs, 0, 4)] * BittaranTuning.chain
        link_wanted = BittaranTuning.bool_chain and link_count < (1 if broken_legs < 3 else 2) and pace_rng.randf() < link


## 技の時計が進む速さ。全体の速さに、狙いを固定してから振り終わるまでは「振る瞬間の速さ」も掛ける。
## 溜めを伸ばす時は振り上げた形のまま、狙いを固定した後は一瞬だけ静まってから落とす。
## この2つの間は秒で足すので、動きを速くしても縮まない。
func _rate(cue: Dictionary, t: float) -> float:
    var lock: float = float(cue["lock"])
    var rate: float = BittaranTuning.tempo
    if t >= lock and t < float(cue["hit_end"]):
        rate *= BittaranTuning.strike
    if t >= lock - 0.20 and t < lock - 0.02 and feint_seconds > 0.0:
        return 0.18 / (0.18 / rate + feint_seconds)
    var still: float = BittaranTuning.gap + (0.08 if kind == "kick" else 0.0)
    if t >= lock and t < lock + 0.05 and still > 0.0:
        return 0.05 / (0.05 / rate + still)
    return rate


## 速さの変わり目をまたいでも、間を飛ばさない。
func _run_clock(cue: Dictionary, t: float, seconds: float) -> float:
    if not BittaranTuning.on or cue.is_empty():
        return t + seconds
    var lock: float = float(cue["lock"])
    for edge in [lock - 0.20, lock - 0.02, lock, lock + 0.05, float(cue["hit_end"]), INF]:
        if t >= edge:
            continue
        var rate: float = _rate(cue, t)
        if (edge - t) / rate >= seconds:
            return t + seconds * rate
        seconds -= (edge - t) / rate
        t = edge
    return t


## 技の時刻 t から to までに、実際にかかる秒数。
func _seconds_until(cue: Dictionary, t: float, to: float) -> float:
    var spent: float = 0.0
    var lock: float = float(cue["lock"])
    for edge in [lock - 0.20, lock - 0.02, lock, lock + 0.05, float(cue["hit_end"]), INF]:
        if t >= edge or t >= to:
            continue
        spent += (minf(edge, to) - t) / _rate(cue, t)
        t = edge
    return spent


## 前の技の脚が戻り始めたところで、別の脚が続けて打つ。
func _try_link(cue: Dictionary, player_position: Vector3, feet: Dictionary, boss_yaw: float) -> bool:
    if not link_wanted or cue.is_empty() or elapsed < float(cue["release"]) - 0.02:
        return false
    link_wanted = false
    var from: String = leg_id
    var was: String = kind
    var ready: Dictionary = {}
    for id in LEG_IDS:
        if id != from and feet.has(id) and (feet[id] as Vector3).y <= R5_STANDING_SOLE_METERS + 0.05:
            ready[id] = feet[id]
    for next in {"stomp": ["kick", "stomp", "sweep"], "kick": ["sweep", "stomp"], "sweep": ["stomp", "kick", "sweep"]}[was]:
        var id: String = _choose_leg(player_position, ready, next, Vector3.ZERO, boss_yaw)
        if id.is_empty():
            continue
        link_count += 1
        _start(id, next, false)
        selected_foot_world = ready[id]
        last_kind = next
        next_leg_index = (LEG_IDS.find(id) + 1) % LEG_IDS.size()
        return true
    return false


func force_start(id: String, attack_kind: String) -> bool:
    # Legacy deterministic clip tests start straight at authored t=0.
    # Actual AI selections always use _start(..., true) below.
    if not LEG_IDS.has(id) or not ATTACK_KINDS.has(attack_kind) or (
            id.begins_with("leg_r") and attack_kind == "kick"):
        return false
    _start(id, attack_kind, false)
    return true


func force_start_with_stance(id: String, attack_kind: String) -> bool:
    # Deterministic entry into the *actual* pre-attack IK stage.
    if not LEG_IDS.has(id) or not ATTACK_KINDS.has(attack_kind) or (
            id.begins_with("leg_r") and attack_kind == "kick"):
        return false
    _start(id, attack_kind, true)
    return true

## 脚が伸びる分だけ、遠くの相手にも技を出す。踏みつけは走って逃げる分を残す。
static func _longer(attack_kind: String) -> float:
    if not BittaranTuning.on:
        return 0.0
    return BittaranTuning.stretch * float({"stomp": 0.7, "kick": 0.75}.get(attack_kind, 1.0))


## v460: All ATTACK DISTANCES are measured from each LIVE physical
## foot sole to SERA on the XZ plane — never from the torso/root.
## The body yaw gives only the heading of authored kick/sweep sectors.
## Rear KICK has no Blockbench source and must never be fabricated.
static func _leg_can_reach(attack_kind: String, id: String,
        player_position: Vector3, foot_position: Vector3,
        boss_yaw: float, r5: bool = false) -> bool:
    if not LEG_IDS.has(id):
        return false
    var to_player: Vector2 = Vector2(
        player_position.x - foot_position.x,
        player_position.z - foot_position.z)
    var distance: float = to_player.length()
    if distance > START_RANGE_METERS + (_longer(attack_kind) if r5 else 0.0):
        return false
    if attack_kind == "stomp":
        if r5:
            return distance <= STOMP_RANGE_METERS + _longer("stomp")
        if id.begins_with("leg_f"):
            return distance <= FRONT_STOMP_RANGE_METERS
        return distance <= STOMP_RANGE_METERS
    var angle_degrees: float = absf(rad_to_deg(wrapf(
        atan2(to_player.x, to_player.y) - boss_yaw, -PI, PI)))
    if r5:
        if attack_kind == "kick":
            return id.begins_with("leg_f") and _r5_kick_covers(id, player_position, foot_position, boss_yaw)
        if attack_kind == "sweep":
            return distance > STOMP_RANGE_METERS and angle_degrees <= 100.0 and (
                _r5_sweep_covers(id, player_position, foot_position, boss_yaw))
    if attack_kind == "kick":
        return id.begins_with("leg_f") and (
            distance >= KICK_MIN_RANGE_METERS and
            distance <= KICK_RANGE_METERS and
            angle_degrees <= KICK_HALF_ANGLE_DEGREES)
    if attack_kind == "sweep":
        # Front: 230-degree total arc; rear: 330-degree total arc.
        # A directly backward blind spot still requires TURN.
        var limit: float = (
            REAR_SWEEP_HALF_ANGLE_DEGREES if id.begins_with("leg_r")
            else SWEEP_HALF_ANGLE_DEGREES)
        return distance >= SWEEP_MIN_RANGE_METERS and (
            distance <= SWEEP_RANGE_METERS and
            angle_degrees <= limit)
    return false


## Bearing (degrees, positive towards the leg's own side) and distance of SERA
## seen from the hull, which is found from the sole and the stance.
static func _r5_from_hull(id: String, player_position: Vector3,
        foot_position: Vector3, boss_yaw: float) -> Vector2:
    var side: float = 1.0 if id.ends_with("r") else -1.0
    var stance := Vector3(3.48 * side, 0.0, 3.04 if id.begins_with("leg_f") else -3.00)
    var hull: Vector3 = foot_position - Basis(Vector3.UP, boss_yaw) * stance
    var flat := Basis(Vector3.UP, -boss_yaw) * (player_position - hull)
    return Vector2(rad_to_deg(atan2(flat.x * side, flat.z)), Vector2(flat.x, flat.z).length())


## No blow is started at someone the steel cannot reach. The thrust goes ahead
## and to its own side; the laid-out leg covers everything between the two ends
## of its stroke.
static func _r5_kick_covers(id: String, player_position: Vector3,
        foot_position: Vector3, boss_yaw: float) -> bool:
    var seen: Vector2 = _r5_from_hull(id, player_position, foot_position, boss_yaw)
    return seen.y <= R5_KICK_RANGE_METERS + _longer("kick") and seen.x >= 0.0 and seen.x <= 36.0


static func _r5_sweep_covers(id: String, player_position: Vector3,
        foot_position: Vector3, boss_yaw: float) -> bool:
    var seen: Vector2 = _r5_from_hull(id, player_position, foot_position, boss_yaw)
    if seen.y > R5_SWEEP_RANGE_METERS + _longer("sweep"):
        return false
    if id.begins_with("leg_f"):
        return seen.x >= -24.0 and seen.x <= 104.0
    return seen.x >= 72.0 or seen.x <= -160.0


func _choose_leg(player_position: Vector3, feet: Dictionary,
        attack_kind: String, _boss_position: Vector3 = Vector3.ZERO,
        boss_yaw: float = 0.0) -> String:
    var best: String = ""
    var best_score: float = INF
    # 離れていく相手には、当たる頃にもまだ届く技だけを出す。
    var out := Vector3.ZERO
    var away: float = 0.0
    var arrival: float = 0.0
    if use_r5 and _longer(attack_kind) > 0.0 and feet.size() == LEG_IDS.size():
        for id in feet:
            out += player_position - (feet[id] as Vector3)
        out = Vector3(out.x, 0.0, out.z).normalized()
        away = player_speed.dot(out)
        arrival = 1.5 / BittaranTuning.tempo + BittaranTuning.gap
    for n in range(LEG_IDS.size()):
        var index: int = (next_leg_index + n) % LEG_IDS.size()
        var id: String = LEG_IDS[index]
        if not feet.has(id):
            continue
        var foot: Vector3 = feet[id]
        if not _leg_can_reach(attack_kind, id, player_position,
                foot, boss_yaw, use_r5):
            continue
        if away > 0.0 and not _leg_can_reach(attack_kind, id, player_position + out * away * arrival,
                foot, boss_yaw, true):
            continue
        # Select the real closest legal foot, with only a centimetre-
        # scale tie-break to distribute repeated symmetric actions.
        var distance: float = Vector2(
            foot.x - player_position.x,
            foot.z - player_position.z).length()
        var score: float = distance + float(n) * 0.015
        if score < best_score:
            best_score = score
            best = id
    return best


## Closest-to-sole attack selection, BEFORE an authored clip starts:
## 1) any near foot -> STOMP, 2) widened front kick -> KICK,
## 3) a legal front/rear foot -> SWEEP. If no leg has an attack in its
## own sector/range, keep walking/turning instead of attacking from
## the boss center or inventing hitbox reach.
func _choose_kind(player_position: Vector3, feet: Dictionary,
        boss_yaw: float) -> String:
    for candidate in ATTACK_KINDS:
        if not _choose_leg(player_position, feet, candidate,
                Vector3.ZERO, boss_yaw).is_empty():
            return candidate
    return ""


## Prefer a different LEGAL technique when one is available,
## but never require walking just to avoid repeating the last one.
## A same-kind attack is valid if that is the only move whose real
## foot range/sector reaches the player this frame.
func repeat_kind_blocked(_player_position: Vector3,
        _boss_position: Vector3, _boss_yaw: float,
        _feet: Dictionary = {}) -> bool:
    return false


func _choose_nonrepeating_kind(player_position: Vector3,
        feet: Dictionary, boss_yaw: float) -> String:
    if guaranteed_stomp_pending:
        # Do not launch a fake long-range STOMP. Walk/turn until at least
        # one real physical sole has a legal STOMP (front 3.7m/rear 3.0m).
        # This overrides both the normal KICK/SWEEP selection and the
        # previous-kind alternation, without changing attack hitboxes.
        if not _choose_leg(player_position, feet, "stomp",
                Vector3.ZERO, boss_yaw).is_empty():
            return "stomp"
        # 踏みつけが届かない所で斬られ続けても、立ち尽くさずに届く技を出す。
        if not BittaranTuning.on:
            return ""
    if use_r5 and _longer("stomp") > 0.0 and not _near_any_foot(player_position, feet, STOMP_RANGE_METERS):
        # 脚を伸ばして届く間合いでは、3つの技のうち、しばらく出していない物から選ぶ。
        var oldest: String = ""
        for candidate in ATTACK_KINDS:
            if not _choose_leg(player_position, feet, candidate, Vector3.ZERO, boss_yaw).is_empty() and (
                    oldest.is_empty() or used_kinds.find(candidate) < used_kinds.find(oldest)):
                oldest = candidate
        return oldest
    var fallback: String = ""
    for candidate in ATTACK_KINDS:
        if _choose_leg(player_position, feet, candidate,
                Vector3.ZERO, boss_yaw).is_empty():
            continue
        if fallback.is_empty():
            fallback = candidate
        if candidate != last_kind:
            return candidate
    return fallback

## v445: BODY returns first (sweep 1.40s, others 0.62s).
## THEN the attacking chain eases directly to Wait in 1.20s, with
## quintic acceleration / deceleration applied by bittaran_rig.gd.
## The sweep outward turnaround is 2.00s from attack start; no
## localized slow-motion and no intermediate leg-lift waypoint.
## Shared with the 2-pair foot replant IK, also guarded by this switch.
static func source_return_speed() -> float:
    return TEST_HOME_RETURN_SPEED if TIMING_TEST_ENABLED else 1.0


## Blockbench authored windup ends at the first real strike frame.
## Early keys accelerate; later swing/hit source speed stays unchanged.
static func source_authored_windup_clip_seconds(
        attack_kind: String, attack_id: String = "") -> float:
    match attack_kind:
        "stomp":
            return 0.833333 if attack_id.begins_with("leg_r") else 1.375
        "kick":
            return 0.458333
        "sweep":
            return 0.25
    return 0.0


static func source_original_windup_play_seconds(
        attack_kind: String, attack_id: String = "") -> float:
    var source_t: float = source_authored_windup_clip_seconds(
        attack_kind, attack_id)
    # The new sweep is sampled at EXACT Blockbench time, not 0.5x.
    return source_t


static func source_anticipation_saved_seconds(
        attack_kind: String, attack_id: String = "") -> float:
    if not TIMING_TEST_ENABLED:
        return 0.0
    var original: float = source_original_windup_play_seconds(
        attack_kind, attack_id)
    return original * (1.0 - 1.0 / TEST_ANTICIPATION_SPEED)


static func source_entry_seconds(attack_kind: String) -> float:
    var base: float = (
        SWEEP_ENTRY_SECONDS if attack_kind == "sweep"
        else SOURCE_ENTRY_SECONDS)
    return base / TEST_ANTICIPATION_SPEED if TIMING_TEST_ENABLED else base


static func source_clip_length(attack_kind: String,
        attack_id: String = "") -> float:
    if attack_id.begins_with("leg_r"):
        return float(REAR_CLIP_LENGTHS.get(attack_kind, 0.0))
    return float(ORIGINAL_CLIP_LENGTHS.get(attack_kind, 0.0))


static func source_play_seconds(attack_kind: String,
        attack_id: String = "") -> float:
    var length: float = source_clip_length(attack_kind, attack_id)
    var original: float = length
    if attack_kind == "sweep":
        return length
    return original - source_anticipation_saved_seconds(
        attack_kind, attack_id)


static func source_hold_seconds(attack_kind: String) -> float:
    if TIMING_TEST_ENABLED:
        return TEST_NO_STOP_SECONDS
    if attack_kind == "sweep":
        return 0.0
    return 1.50


static func source_body_return_seconds(attack_kind: String) -> float:
    var base: float = (
        SWEEP_RECOVERY_SECONDS if attack_kind == "sweep"
        else SOURCE_BODY_RETURN_SECONDS)
    return base / source_return_speed()


static func source_leg_return_seconds(attack_kind: String = "") -> float:
    if attack_kind == "sweep":
        return SWEEP_RECOVERY_SECONDS / source_return_speed()
    return SOURCE_LEG_RETURN_SECONDS / source_return_speed()


static func source_return_seconds(attack_kind: String) -> float:
    if TEST_PARALLEL_BODY_LEG_RETURN:
        # Start both motions together. Continue until BOTH finish.
        return maxf(source_body_return_seconds(attack_kind),
            source_leg_return_seconds(attack_kind))
    return (source_body_return_seconds(attack_kind)
        + source_leg_return_seconds(attack_kind))


static func source_total_seconds(attack_kind: String,
        attack_id: String = "") -> float:
    return (source_entry_seconds(attack_kind)
        + source_play_seconds(attack_kind, attack_id)
        + source_hold_seconds(attack_kind)
        + source_return_seconds(attack_kind))


static func source_clip_time(attack_kind: String,
        real_attack_seconds: float, attack_id: String = "") -> float:
    var play_t: float = clampf(real_attack_seconds, 0.0,
        source_play_seconds(attack_kind, attack_id))
    var length: float = source_clip_length(attack_kind, attack_id)
    # Do not remap internal windup, swing, or toe-return key timestamps.
    if attack_kind == "sweep":
        return minf(play_t, length)
    if TIMING_TEST_ENABLED:
        var windup: float = source_original_windup_play_seconds(
            attack_kind, attack_id)
        var faster_windup: float = windup / TEST_ANTICIPATION_SPEED
        if play_t < faster_windup:
            var base_speed: float = (
                SWEEP_OUTBOUND_SPEED if attack_kind == "sweep"
                else 1.0)
            return minf(play_t * base_speed
                * TEST_ANTICIPATION_SPEED, length)
        # Skip only the saved windup time. The authored actual
        # strike/outbound return retain their original source speeds.
        play_t += windup - faster_windup
    if attack_kind == "sweep":
        return minf(sweep_clip_time_at(play_t), length)
    return minf(play_t, length)


static func source_playback_speed(attack_kind: String,
        play_t: float, attack_id: String = "") -> float:
    if attack_kind == "sweep":
        return 1.0
    var source_t: float = play_t
    if TIMING_TEST_ENABLED:
        var windup: float = source_original_windup_play_seconds(
            attack_kind, attack_id)
        var faster_windup: float = windup / TEST_ANTICIPATION_SPEED
        if play_t < faster_windup:
            var base_speed: float = (
                SWEEP_OUTBOUND_SPEED if attack_kind == "sweep"
                else 1.0)
            return base_speed * TEST_ANTICIPATION_SPEED
        source_t += windup - faster_windup
    if attack_kind == "sweep" and (
            source_t < SWEEP_OUTBOUND_REAL_SECONDS):
        return SWEEP_OUTBOUND_SPEED
    return 1.0


func _advance_original_only(delta: float, player_position: Vector3,
        available_feet: Dictionary, permitted: bool,
        boss_position: Vector3, boss_yaw: float) -> Dictionary:
    if not permitted:
        stomp_counter_left = 0.0
        if is_active():
            cancel()
        else:
            cooldown = maxf(cooldown,
                TEST_NO_STOP_SECONDS if TIMING_TEST_ENABLED
                else BETWEEN_ATTACKS_SECONDS)
        return {}
    if not is_active():
        cooldown = maxf(0.0, cooldown - maxf(delta, 0.0))
        if cooldown > 0.0:
            return {}
        # All four physical legs participate. Rear attacks are limited to
        # the two newly authored techniques; there is no invented rear kick.
        var authored_feet: Dictionary = {}
        for id in LEG_IDS:
            if available_feet.has(id) and (not use_r5
                    or (available_feet[id] as Vector3).y <= R5_STANDING_SOLE_METERS):
                authored_feet[id] = available_feet[id]
        var selected_kind: String = ""
        var selected: String = ""
        if use_r5 and stomp_counter_left > 0.0:
            selected = _stomp_counter_leg(player_position, authored_feet, boss_yaw)
            if not selected.is_empty():
                selected_kind = "kick"
                stomp_counter_left = 0.0
            elif _near_any_foot(player_position, authored_feet):
                stomp_counter_left = maxf(0.0, stomp_counter_left - maxf(delta, 0.0))
                if stomp_counter_left > 0.0:
                    return {}
            else:
                stomp_counter_left = 0.0
        if selected_kind.is_empty():
            selected_kind = _choose_nonrepeating_kind(
                player_position, authored_feet, boss_yaw)
            if selected_kind.is_empty():
                return {}
            selected = _choose_leg(
                player_position, authored_feet, selected_kind,
                boss_position, boss_yaw)
        if selected.is_empty():
            return {}
        link_count = 0
        _start(selected, selected_kind, false)
        if selected_kind == "stomp":
            _consume_guaranteed_stomp()
        selected_foot_world = authored_feet[selected]
        last_kind = selected_kind
        next_kind_index = (ATTACK_KINDS.find(selected_kind) + 1) % ATTACK_KINDS.size()
        next_leg_index = (LEG_IDS.find(selected) + 1) % LEG_IDS.size()
    preparing_stance = false
    var length: float = source_clip_length(kind, leg_id)
    if length <= 0.0:
        cancel()
        return {}
    var r5: Dictionary = R5Timing.cues(kind, leg_id) if use_r5 else {}
    if _try_link(r5, player_position, available_feet, boss_yaw):
        r5 = R5Timing.cues(kind, leg_id)
        length = source_clip_length(kind, leg_id)
    var r5_durations: Vector3 = R5Timing.durations(r5) if not r5.is_empty() else Vector3.ZERO
    var entry_end: float = R5Timing.ENTER if use_r5 else source_entry_seconds(kind)
    var strike_duration: float = r5_durations.x if use_r5 else source_play_seconds(kind, leg_id)
    var hold_duration: float = r5_durations.y if use_r5 else source_hold_seconds(kind)
    var recovery_duration: float = r5_durations.z if use_r5 else source_return_seconds(kind)
    var play_end: float = entry_end + strike_duration
    var hold_end: float = play_end + hold_duration
    var total: float = hold_end + recovery_duration
    var before: float = elapsed
    elapsed = minf(total, _run_clock(r5, elapsed, maxf(delta, 0.0)))
    var phase: String = "entry"
    var clip_time: float = 0.0
    var speed: float = 0.0
    var phase_elapsed: float = elapsed
    var recovery_stage: String = ""
    if elapsed >= hold_end:
        phase = "recovery"
        phase_elapsed = elapsed - hold_end
        clip_time = length
        var body_seconds: float = source_body_return_seconds(kind)
        if TEST_PARALLEL_BODY_LEG_RETURN:
            # Both timelines use phase_elapsed starting at ZERO.
            recovery_stage = "parallel"
        else:
            # Legacy: keep the toe planted until the torso finishes,
            # then run the leg return as a separate recovery stage.
            if phase_elapsed <= body_seconds + 0.000001:
                recovery_stage = "body"
            else:
                recovery_stage = "leg"
    elif elapsed >= play_end:
        phase = "hold"
        phase_elapsed = elapsed - play_end
        clip_time = length
    elif elapsed >= entry_end:
        phase = "strike"
        phase_elapsed = elapsed - entry_end
        clip_time = source_clip_time(kind, phase_elapsed, leg_id)
        speed = source_playback_speed(kind, phase_elapsed, leg_id)
    var frame: Dictionary = {
        "id": leg_id, "kind": kind,
        "selection_foot_world": selected_foot_world,
        "original_attack_only": true,
        "source_timed_attack": true,
        "direct_front_test": true,
        "time": elapsed,
        "authored_time": clip_time,
        "authored_playback_speed": speed,
        "entry_seconds": entry_end,
        "phase_elapsed": phase_elapsed,
        "phase": phase,
        "recovery_stage": recovery_stage,
        "parallel_recovery": TEST_PARALLEL_BODY_LEG_RETURN,
        "windup": entry_end,
        "strike": source_play_seconds(kind, leg_id),
        "hold": source_hold_seconds(kind),
        "recovery": source_return_seconds(kind),
        "leg_return_seconds": source_leg_return_seconds(kind),
        "authored_full_sweep": kind == "sweep",
        "reviewed_sweep": kind == "sweep",
        "body_return_seconds": source_body_return_seconds(kind),
        "stance_prepare": false,
        "tracking": false,
        "hit_window": phase == "strike" and source_hit_window(
            kind, leg_id, clip_time),
        # FX follow the approved sweep stroke window and actual toe contact.
        # Keep those clouds independent from player-damage hit windows.
        "sweep_fx_window": phase == "strike" and kind == "sweep" and (
            source_sweep_fx_window(leg_id, clip_time)),
        "hit_start_seconds": source_hit_start_seconds(kind, leg_id),
        "impact": false
    }
    if use_r5:
        var pose: Dictionary = R5Timing.state(r5, phase, phase_elapsed)
        frame["r5"] = pose
        if BittaranTuning.on:
            pose["lead"] = _seconds_until(r5, elapsed, float(pose["contact"]))
            pose["pace"] = BittaranTuning.tempo
            # 1コマで当たりの時間帯を通り越しても、その間に通った所で当てる。
            pose["hit"] = elapsed >= float(r5["hit"]) and before < float(r5["hit_end"])
        frame["windup"] = entry_end
        frame["strike"] = strike_duration
        frame["hold"] = hold_duration
        frame["recovery"] = recovery_duration
        frame["tracking"] = pose["track"]
        frame["hit_window"] = pose["hit"]
        frame["sweep_fx_window"] = bool(pose["sweep_fx"])
        frame["r5_release_fx"] = phase == "strike" and bool(pose["kick_fx"])
        # The old rig is kept only as the existing down/AI support proxy.
        # Its clip follows the new phase without driving R5 mesh damage.
        if phase == "strike":
            frame["authored_time"] = length * phase_elapsed / maxf(strike_duration, 0.001)
    # Return the exact terminal frame once (source->Wait at weight 1),
    # then begin cooldown. No premature gait resampling at the boundary.
    if elapsed >= total - 0.000001:
        # The final sweep recovery sample can still hit. Do not reset its
        # single-hit guard until the next attack starts.
        var terminal_hit_consumed: bool = hit_consumed
        var stomped: bool = use_r5 and kind == "stomp"
        cancel()
        if stomped:
            stomp_counter_left = STOMP_COUNTER_TURN_SECONDS
        hit_consumed = terminal_hit_consumed
    return frame


func _near_any_foot(player_position: Vector3, feet: Dictionary, within: float = STOMP_COUNTER_RANGE_METERS) -> bool:
    for id in LEG_IDS:
        if feet.has(id) and _planar_distance(player_position, feet[id]) <= within:
            return true
    return false


## The nearer front leg that both stands close to SERA and can reach SERA.
func _stomp_counter_leg(player_position: Vector3, feet: Dictionary,
        boss_yaw: float) -> String:
    var best: String = ""
    var nearest: float = STOMP_COUNTER_RANGE_METERS
    for id in LEG_IDS:
        if not id.begins_with("leg_f") or not feet.has(id):
            continue
        var distance: float = _planar_distance(player_position, feet[id])
        if distance <= nearest and _leg_can_reach("kick", id, player_position, feet[id], boss_yaw, true):
            nearest = distance
            best = id
    return best


static func _planar_distance(a: Vector3, b: Vector3) -> float:
    return Vector2(a.x - b.x, a.z - b.z).length()

func advance(delta: float, player_position: Vector3,
        available_feet: Dictionary, permitted: bool,
        player_head_position: Vector3 = Vector3.INF,
        stance_ready: bool = false,
        boss_position: Vector3 = Vector3.ZERO,
        boss_yaw: float = 0.0) -> Dictionary:
    if ORIGINAL_ATTACK_ONLY:
        return _advance_original_only(delta, player_position,
            available_feet, permitted, boss_position, boss_yaw)
    if not permitted:
        if is_active():
            cancel()
        else:
            cooldown = maxf(cooldown,
                TEST_NO_STOP_SECONDS if TIMING_TEST_ENABLED
                else BETWEEN_ATTACKS_SECONDS)
        return {}
    if not is_active():
        cooldown = maxf(0.0, cooldown - maxf(delta, 0.0))
        if cooldown > 0.0:
            return {}
        var selected_kind: String = _choose_nonrepeating_kind(
            player_position, available_feet, boss_yaw)
        if selected_kind.is_empty():
            return {}
        var selected: String = _choose_leg(
            player_position, available_feet, selected_kind,
            boss_position, boss_yaw)
        if selected.is_empty():
            return {}
        _start(selected, selected_kind, true)
        if selected_kind == "stomp":
            _consume_guaranteed_stomp()
        selected_foot_world = available_feet[selected]
        last_kind = selected_kind
        next_kind_index = (ATTACK_KINDS.find(selected_kind) + 1) % ATTACK_KINDS.size()
        stomp_aim = player_position
        stomp_aim_valid = false
        next_leg_index = (LEG_IDS.find(selected) + 1) % LEG_IDS.size()
    if preparing_stance:
        if not stance_ready:
            # No attack clock, author keys, body turn or hitboxes during
            # the two diagonal IK replanting steps. The selected strike
            # is held and cannot switch targets halfway through.
            return {
                "kind": kind, "id": leg_id, "phase": "stance",
                "stance_prepare": true, "time": 0.0,
                "tracking": false, "hit_window": false,
                "impact": false
            }
        preparing_stance = false
        # The first true attack frame is now t=delta: every attack uses
        # its original complete authored anticipation and strike timing.
        stomp_aim_valid = false
    var previous: float = elapsed
    var windup: float = _windup()
    # The raised STOMP foot follows the player's HEAD, not their
    # ground marker. Smooth the head target during the full 1.00s lift,
    # sample its last position at the swing boundary and then stop tracking.
    # All three attacks track SERA through windup, then lock their aim.
    # STOMP uses the player's head; KICK/SWEEP target the ground position.
    if previous < windup:
        var next_aim: Vector3 = player_position
        if kind == "stomp":
            next_aim = (player_head_position
                if player_head_position != Vector3.INF else
                player_position + Vector3.UP * STOMP_PLAYER_HEAD_HEIGHT_METERS)
        if not stomp_aim_valid:
            stomp_aim = next_aim
        elif kind == "stomp":
            var alpha: float = 1.0 - exp(
                -STOMP_TRACK_FILTER_PER_SECOND * maxf(delta, 0.0))
            stomp_aim = stomp_aim.lerp(next_aim, alpha)
        else:
            stomp_aim = next_aim
        stomp_aim_valid = true
    var strike: float = _strike()
    var recovery: float = _recovery()
    var hold: float = _hold()
    var total: float = windup + strike + hold + recovery
    elapsed = minf(total, elapsed + maxf(delta, 0.0))
    # STOMP's authored clip begins at attack t=0 and contains its
    # full 1.25s windup. KICK/SWEEP source clips begin AFTER the 0.70s
    # preparatory crouch. Preserve this existing timing distinction.
    var authored_time: float = (elapsed if kind == "stomp" else
        maxf(elapsed - windup, 0.0))
    var source_rate: float = 1.0
    if kind == "sweep":
        var wall_strike_t: float = clampf(
            authored_time, 0.0, SWEEP_STRIKE_SECONDS)
        authored_time = sweep_clip_time_at(wall_strike_t)
        source_rate = source_playback_speed("sweep", wall_strike_t)
    var result: Dictionary = {
        "kind": kind, "id": leg_id, "time": elapsed,
        "selection_foot_world": selected_foot_world,
        "authored_time": authored_time,
        "authored_playback_speed": source_rate,
        "stomp_aim": stomp_aim if stomp_aim_valid else Vector3.INF,
        "aim": stomp_aim if stomp_aim_valid else Vector3.INF,
        "tracking": previous < windup,
        "strike_start": previous < windup and elapsed >= windup,
        "player_tracking_disabled": false,
        "windup": windup, "strike": strike, "hold": hold,
        "recovery": recovery,
        "phase": ("windup" if elapsed < windup else
            ("strike" if elapsed < windup + strike else
            ("hold" if elapsed < windup + strike + hold else "recovery"))),
        "impact": kind == "stomp" and previous < windup + strike
            and elapsed >= windup + strike,
        "hit_window": kind != "stomp" and elapsed >= windup
            and elapsed <= windup + strike and not hit_consumed
    }
    if elapsed >= total:
        cancel()
    return result
