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
const ENTER := 0.24
const ANTICIPATION_RATE := 1.10
const RECOVERY_RATE := 1.25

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
    data["clip"] = (CLIPS.get(leg, {}) as Dictionary).get(kind, "")
    # Stomp and flick retain the authored moment of weight after contact.
    # The sweep instead flows straight into its return without a pause.
    data["hold"] = 0.0 if kind == "sweep" else 1.5
    return data

static func durations(c: Dictionary) -> Vector3:
    var active: float = float(c["lock"]) / ANTICIPATION_RATE + (
        float(c["hold_key"]) - float(c["lock"]))
    var recover: float = (float(c["end"]) - float(c["hold_key"])) / RECOVERY_RATE
    return Vector3(active, float(c["hold"]), recover)

static func state(c: Dictionary, phase: String, phase_age: float) -> Dictionary:
    var authored: float = 0.0
    var lock: float = float(c["lock"])
    var hold_key: float = float(c["hold_key"])
    if phase == "strike":
        var early: float = lock / ANTICIPATION_RATE
        authored = (phase_age * ANTICIPATION_RATE if phase_age <= early
            else lock + phase_age - early)
        authored = minf(authored, hold_key)
    elif phase == "hold":
        authored = hold_key
    elif phase == "recovery":
        authored = minf(float(c["end"]), hold_key + phase_age * RECOVERY_RATE)
    return {"clip": str(c["clip"]), "t": authored,
        "track": phase == "entry" or (phase == "strike" and authored < lock),
        "hit": phase == "strike" and authored + 0.00001 >= float(c["hit"])
            and authored <= float(c["hit_end"]) + 0.00001,
        "contact": float(c["impact"]), "lock": lock}
