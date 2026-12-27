extends RefCounted
const BittaranTuning = preload("res://scripts/bittaran_tuning.gd")
## One clock: a clip second is a fight second. Every cue is read off the
## authored clips (models/bosses/bittaran_r5.glb), so the blow that is seen is
## the blow that lands. Nothing is drawn on the floor; the raised, folded or
## laid-across leg is the only warning.
const CLIPS := {
    "leg_fl": {"stomp": "踏みつけ_L", "kick": "弾き", "sweep": "なぎ払い"},
    "leg_fr": {"stomp": "踏みつけ_R", "kick": "弾き_R", "sweep": "なぎ払い_R"},
    "leg_rl": {"stomp": "後足踏みつけ_L", "sweep": "後足なぎ払い_L"},
    "leg_rr": {"stomp": "後足踏みつけ_R", "sweep": "後足なぎ払い_R"},
}
const ENTER := 0.30
## lift: the striking sole leaves the floor. lock: the aim is final.
## hit..hit_end: the blow. impact: first contact (stomp) or the moment the leg
## points at SERA. hold_key: the blow is over, the weight stays in it.
## release: the leg is taken back. home: its sole stands on its own spot.
const FRONT := {
    "stomp": {"lift": 0.36, "lock": 1.44, "hit": 1.60, "impact": 1.76, "hit_end": 1.80,
        "hold_key": 2.06, "release": 3.14, "home": 4.02, "end": 4.60, "steps": [[4.02, 0.7]]},
    "kick": {"lift": 0.26, "lock": 0.98, "hit": 1.08, "impact": 1.24, "hit_end": 1.32,
        "hold_key": 1.40, "release": 2.62, "home": 3.36, "end": 3.90,
        "steps": [[2.25, 1.0], [3.36, 0.7]]},
    "sweep": {"lift": 0.22, "lock": 1.18, "hit": 1.32, "impact": 1.62, "hit_end": 1.98,
        "hold_key": 2.10, "release": 2.46, "home": 3.36, "end": 4.00,
        "steps": [[0.88, 0.8], [3.36, 0.7]]},
}
const REAR := {
    "stomp": {"lift": 0.36, "lock": 1.44, "hit": 1.60, "impact": 1.76, "hit_end": 1.80,
        "hold_key": 2.06, "release": 2.96, "home": 3.84, "end": 4.40, "steps": [[3.84, 0.7]]},
    "sweep": {"lift": 0.22, "lock": 1.08, "hit": 1.22, "impact": 1.50, "hit_end": 1.88,
        "hold_key": 2.00, "release": 2.30, "home": 3.18, "end": 3.80,
        "steps": [[0.84, 0.8], [3.18, 0.7]]},
}
## How far the real leg can be brought to SERA. yaw/hip: degrees the hull and
## the shoulder may add. reach: metres the sole path may be stretched.
const AIM := {
    "stomp": {"yaw": 24.0, "hip": 20.0, "reach": 2.3},
    "kick": {"yaw": 28.0, "hip": 16.0, "reach": 0.9},
    "sweep": {"yaw": 16.0, "hip": 0.0, "reach": 0.0},
}
## Knock-down: seconds on the clip. The hull lies until DOWN_HOLD, then rises.
const DOWN_IMPACTS := [[0.72, 1.0], [3.20, 0.45]]
const DOWN_AGAIN := 3.03
const DOWN_HOLD := 6.57
const DOWN_END := 8.73
## Soles set down again while it gathers itself: far diagonal, the broken leg,
## the diagonal once more, the leg beside it.
const DOWN_STEPS := [[0.95, "far", 0.6], [7.33, "hit", 0.7], [7.51, "far", 0.6], [7.71, "near", 0.7]]
const DEFEAT := "機能停止"
const DEFEAT_IMPACTS := [[2.47, 1.0], [3.90, 0.35]]
const DEFEAT_LYING := 2.60
const LAMP := [[0.0, 1.0], [0.52, 1.0], [0.60, 0.35], [0.68, 0.80], [0.76, 0.45],
    [1.05, 1.0], [2.40, 1.0], [2.48, 0.12], [2.56, 0.70], [2.66, 0.25], [2.90, 0.55],
    [3.85, 0.30], [3.93, 0.05], [4.05, 0.22], [4.60, 0.0]]


static func aim(kind: String) -> Dictionary:
    var limits: Dictionary = AIM[kind]
    if BittaranTuning.on and kind == "kick":
        limits = limits.duplicate()
        limits["reach"] = float(limits["reach"]) + BittaranTuning.kick_over
    return limits


static func cues(kind: String, leg: String) -> Dictionary:
    var table: Dictionary = REAR if leg.begins_with("leg_r") else FRONT
    if not table.has(kind):
        return {}
    var data: Dictionary = (table[kind] as Dictionary).duplicate()
    data["kind"] = kind
    data["clip"] = (CLIPS.get(leg, {}) as Dictionary).get(kind, "")
    return data


## Blow, held weight, way back. ENTER is counted separately by the director.
static func durations(c: Dictionary) -> Vector3:
    return Vector3(float(c["hold_key"]) - ENTER,
        float(c["release"]) - float(c["hold_key"]),
        float(c["end"]) - float(c["release"]))


static func state(c: Dictionary, phase: String, phase_age: float) -> Dictionary:
    var start: float = float({"entry": 0.0, "strike": ENTER,
        "hold": c["hold_key"], "recovery": c["release"]}.get(phase, 0.0))
    var t: float = minf(start + maxf(phase_age, 0.0), float(c["end"]))
    var kind: String = str(c["kind"])
    var lock: float = float(c["lock"])
    var hit: bool = phase == "strike" and t >= float(c["hit"]) and t <= float(c["hit_end"])
    var ground: float = 0.0
    if kind == "sweep":
        # The sole is laid on the floor before the swing and stays there.
        ground = smoothstep(lock - 0.36, lock - 0.26, t) * (
            1.0 - smoothstep(float(c["release"]), float(c["release"]) + 0.14, t))
    return {"clip": str(c["clip"]), "t": t, "kind": kind,
        "track": t < lock, "hit": hit, "sweep_fx": kind == "sweep" and hit,
        "sweep_ground_weight": ground,
        "contact": float(c["impact"]), "blow": float(c["hit"]), "lock": lock, "hit_end": float(c["hit_end"]),
        "steps": c.get("steps", []), "lift": float(c["lift"]), "release": float(c["release"]), "home": float(c["home"]),
        "kick_fx": kind == "kick" and t >= (float(c["hit"]) if BittaranTuning.on else lock) and t <= float(c["impact"])}


## Light left in the eye during the defeat clip (seconds; negative = alive).
static func lamp(t: float) -> float:
    if t <= 0.0:
        return 1.0
    for i in range(1, LAMP.size()):
        if t < float(LAMP[i][0]):
            return lerpf(LAMP[i - 1][1], LAMP[i][1],
                inverse_lerp(LAMP[i - 1][0], LAMP[i][0], t))
    return float(LAMP[-1][1])
