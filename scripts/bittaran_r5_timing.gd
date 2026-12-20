extends RefCounted
## R5 game-animation cues; times are measured from the approved horizontal-toe
## GLB, never copied verbatim from the prototype Blockbench clip. No damage
## travels through telegraphs, dust, or the old rig's geometry.
const CLIPS := {
    "leg_fl": {"stomp": "踏みつけ_L", "kick": "弾き", "sweep": "なぎ払い"},
    "leg_fr": {"stomp": "踏みつけ_R", "kick": "弾き_R", "sweep": "なぎ払い_R"},
    "leg_rl": {"stomp": "後足踏みつけ_L", "sweep": "後足なぎ払い_L"},
    "leg_rr": {"stomp": "後足踏みつけ_R", "sweep": "後足なぎ払い_R"},
}
const ENTER := 0.33
const ANTICIPATION_RATE := 0.91
const RECOVERY_RATE := 1.02
const STRIKE_RATE := 0.96
# Hold the raised foot at the last aimable key, then commit to a fast drop.
const STOMP_AIM_HOLD_SECONDS := 0.35
# From attack selection, including the neutral-to-first-key blend.
const STOMP_PREP_SECONDS := 1.70
const STOMP_DROP_RATE := 2.40
const SWEEP_RATE := 0.88
const TAIL_RATE_RATIO := 0.90

static func cues(kind: String, leg: String) -> Dictionary:
    var rear: bool = leg.begins_with("leg_r")
    var data: Dictionary
    match kind:
        "stomp":
            data = {"lock": 0.936, "hit": 0.936, "impact": 1.214,
                "hit_end": 1.214, "hold_key": 1.45, "end": 2.1751516} if rear else {
                "lock": 1.330, "hit": 1.330, "impact": 1.655,
                "hit_end": 1.655, "hold_key": 2.00, "end": 2.8759091}
        "kick":
            data = {"lock": 0.700, "hit": 0.800, "impact": 0.700,
                "hit_end": 0.865, "hold_key": 1.155, "end": 2.2092423}
        "sweep":
            data = {"lock": 0.820, "hit": 0.820, "impact": 1.106,
                "hit_end": 1.392, "hold_key": 1.719, "end": 2.9909091} if rear else {
                "lock": 0.971, "hit": 0.971, "impact": 1.252,
                "hit_end": 1.532, "hold_key": 1.866, "end": 3.2909091}
        _:
            return {}
    data["strike_rate"] = (STOMP_DROP_RATE if kind == "stomp"
        else (SWEEP_RATE if kind == "sweep" else STRIKE_RATE))
    data["aim_hold"] = STOMP_AIM_HOLD_SECONDS if kind == "stomp" else 0.0
    data["anticipation_seconds"] = (STOMP_PREP_SECONDS - ENTER - STOMP_AIM_HOLD_SECONDS
        if kind == "stomp" else float(data["lock"]) / ANTICIPATION_RATE)
    if kind == "sweep":
        # Measured on the approved GLB: the foot stops at these keys,
        # later than the existing time-warp brake key (hit_end).
        data["sweep_stop"] = 1.577 if rear else 1.717
        data["sweep_plant_begin"] = 0.625 if rear else 0.775
        data["sweep_plant_end"] = float(data["lock"]) - 0.060
    # Post-impact settling keeps its original pace, even after a fast drop.
    data["tail_rate"] = (SWEEP_RATE if kind == "sweep" else STRIKE_RATE) * TAIL_RATE_RATIO
    data["kind"] = kind
    data["clip"] = (CLIPS.get(leg, {}) as Dictionary).get(kind, "")
    # Stomp and flick retain the authored moment of weight after contact.
    # The sweep instead flows straight into its return without a pause.
    data["hold"] = 0.0 if kind == "sweep" else 1.5
    return data

static func durations(c: Dictionary) -> Vector3:
    var rate: float = float(c["strike_rate"])
    var brake: float = float(c["hit_end"])
    var active: float = float(c["anticipation_seconds"]) + float(c["aim_hold"]) + (
        (brake - float(c["lock"])) / rate) + (
        (float(c["hold_key"]) - brake) / float(c["tail_rate"]))
    var recover: float = (float(c["end"]) - float(c["hold_key"])) / RECOVERY_RATE
    return Vector3(active, float(c["hold"]), recover)

# Cubic Hermite time in [0,1]. Endpoint velocities are explicit, so
# release keeps its snap without a rate step at the anticipation boundary.
static func _time_curve(u: float, start_speed: float, end_speed: float) -> float:
    u = clampf(u, 0.0, 1.0)
    var u2: float = u * u
    var u3: float = u2 * u
    return (u3 - 2.0 * u2 + u) * start_speed + (
        -2.0 * u3 + 3.0 * u2) + (u3 - u2) * end_speed


static func state(c: Dictionary, phase: String, phase_age: float) -> Dictionary:
    var authored: float = 0.0
    var lock: float = float(c["lock"])
    var hold_key: float = float(c["hold_key"])
    var strike_rate: float = float(c["strike_rate"])
    var tail_rate: float = float(c["tail_rate"])
    var kind: String = str(c["kind"])
    var early: float = float(c["anticipation_seconds"])
    var release: float = early + float(c["aim_hold"])
    if phase == "strike":
        if phase_age <= early:
            authored = lock * _time_curve(phase_age / early,
                0.45, 0.0 if kind == "stomp" else strike_rate / ANTICIPATION_RATE)
        elif phase_age <= release:
            authored = lock
        else:
            # Do not soften the impact frame or the flick's rapid release.
            # Brake only after the last effective portion of the stroke.
            var brake: float = float(c["hit_end"])
            var advancing: float = lock + (phase_age - release) * strike_rate
            if advancing < brake:
                authored = advancing
            else:
                var tail: float = maxf(hold_key - brake, 0.001)
                authored = brake + tail * _time_curve(
                    (advancing - brake) / strike_rate * tail_rate / tail,
                    strike_rate / tail_rate, 0.28 if float(c["hold"]) > 0.0 else 0.74)
    elif phase == "hold":
        authored = hold_key
    elif phase == "recovery":
        var distance: float = float(c["end"]) - hold_key
        authored = hold_key + distance * _time_curve(
            phase_age * RECOVERY_RATE / maxf(distance, 0.001),
            0.75 if float(c["hold"]) > 0.0 else (
                0.74 * tail_rate / RECOVERY_RATE),
            0.78)
    var stroke_window: bool = phase == "strike" and (
        authored + 0.00001 >= float(c["hit"]) and
        authored <= float(c["hit_end"]) + 0.00001)
    var hit_window: bool = stroke_window and phase_age >= release
    var sweep_ground_weight: float = 0.0
    if kind == "sweep":
        # Plant during the authored stationary windup, before the swing.
        # Keep the foot grounded through the endpoint hold, then release
        # the correction with the authored lift back to its home pose.
        sweep_ground_weight = smoothstep(float(c["sweep_plant_begin"]),
            float(c["sweep_plant_end"]), authored) * (
            1.0 - smoothstep(hold_key, hold_key + 0.23, authored))
        hit_window = phase == "strike" and authored >= float(c["hit"]) and (
            authored < float(c["sweep_stop"]))
    return {"clip": str(c["clip"]), "t": authored,
        "track": phase == "entry" or (phase == "strike" and phase_age < release),
        "hit": hit_window, "sweep_fx": kind == "sweep" and hit_window,
        "sweep_ground_weight": sweep_ground_weight,
        "contact": float(c["impact"]), "lock": lock}
