extends RefCounted
## Prototype: shared state transitions, not boss-specific sequence bonuses.
const MAX_STEPS: int = 4
const BUDGET: int = 9
const MAX_BONUS: float = 0.5
const GOALS = ["scrap","alloy","electronics","organic"]
const THRESHOLDS = {"scrap":[0.30,0.60],"alloy":[0.60,0.93],"electronics":[0.50,0.95],"organic":[0.50,0.95]}
const BOSSES: Dictionary = {
    "bittaran": {"name": "BITTARAN / ビットタラン", "armor": 28.0, "joint": 45.0, "electronics": 8.0, "composite": 19.0, "charge": 0.15, "heat": 0.15},
    "power_demo": {"name": "高出力型 / 仮想", "armor": 20.0, "joint": 10.0, "electronics": 55.0, "composite": 15.0, "charge": 0.95, "heat": 0.20},
    "thermal_demo": {"name": "高熱複合型 / 仮想", "armor": 25.0, "joint": 5.0, "electronics": 10.0, "composite": 60.0, "charge": 0.10, "heat": 0.95}
}
const STEPS: Dictionary = {
    "discharge": {"name": "放電", "cost": 1, "hint": "残留電力を除去"},
    "cool": {"name": "冷却", "cost": 2, "hint": "残留熱を除去"},
    "cut": {"name": "装甲切断", "cost": 3, "hint": "外装回収・内部露出"},
    "joint": {"name": "関節分離", "cost": 2, "hint": "露出した機械関節を回収"},
    "precision": {"name": "精密解体", "cost": 4, "hint": "露出した内部材を回収"},
    "crush": {"name": "圧壊", "cost": 2, "hint": "一括破砕・精密材の損失"},
    "sort": {"name": "選別", "cost": 1, "hint": "発生済みの破片を回収"}
}

static func cost(plan: Array) -> int:
    var total: int = 0
    for id in plan:
        if STEPS.has(id):
            total += int(STEPS[id]["cost"])
    return total

static func sanitize_plan(raw: Variant) -> Array:
    var plan: Array = []
    if not raw is Array:
        return plan
    for value in raw:
        if not value is String or not STEPS.has(value) or plan.has(value):
            continue
        if plan.size() < MAX_STEPS and cost(plan) + int(STEPS[value]["cost"]) <= BUDGET:
            plan.append(value)
    return plan

static func sanitize_plans(raw: Variant) -> Dictionary:
    var plans: Dictionary = {}
    if raw is Dictionary:
        for id in BOSSES:
            if raw.has(id):
                plans[id] = sanitize_plan(raw[id])
    return plans

static func _take(state: Dictionary, key: String, fraction: float, yield_rate: float, fragment_rate: float) -> void:
    var amount: float = float(state[key]) * clampf(fraction, 0.0, 1.0)
    var recovered: float = amount * clampf(yield_rate, 0.0, 1.0)
    state[key] = float(state[key]) - amount
    state["recovered"] = float(state["recovered"]) + recovered
    var family: String = "scrap" if bool(state.get("crushing",false)) else ("alloy" if key in ["armor","joint"] else ("electronics" if key == "electronics" else "organic"))
    state["recovered_by"][family] = float(state["recovered_by"][family]) + recovered
    state["fragments"] = float(state["fragments"]) + (amount - recovered) * clampf(fragment_rate, 0.0, 1.0)

static func evaluate(boss: String, raw: Variant) -> Dictionary:
    if not BOSSES.has(boss):
        return {"efficiency": 0.0, "bonus": 0.0, "log": [], "state": {}}
    var s: Dictionary = BOSSES[boss].duplicate(true)
    s["exposure"] = 0.20
    s["recovered"] = 0.0
    s["fragments"] = 0.0
    s["recovered_by"] = {"scrap":0.0,"alloy":0.0,"electronics":0.0,"organic":0.0}
    s["crushing"] = false
    var log: Array = []
    for id in sanitize_plan(raw):
        var before: float = float(s["recovered"])
        var exposure: float = float(s["exposure"])
        var charge: float = float(s["charge"])
        var heat: float = float(s["heat"])
        match id:
            "discharge":
                s["charge"] = 0.0
            "cool":
                s["heat"] = 0.0
            "cut":
                _take(s, "armor", 0.95, 0.95, 0.8)
                s["exposure"] = 1.0
            "joint":
                _take(s, "joint", exposure, 0.98, 0.8)
            "precision":
                _take(s, "joint", exposure, 0.90, 0.5)
                _take(s, "electronics", exposure, 0.98 * (1.0 - 0.8 * charge), 0.2)
                _take(s, "composite", exposure, 0.96 * (1.0 - 0.8 * heat), 0.2)
            "crush":
                s["crushing"] = true
                _take(s, "armor", 1.0, 0.78, 0.9)
                _take(s, "joint", 1.0, 0.55, 0.7)
                _take(s, "electronics", 1.0, 0.08, 0.1)
                _take(s, "composite", 1.0, 0.48 * (1.0 - 0.6 * heat), 0.5)
                s["crushing"] = false
                s["exposure"] = 1.0
            "sort":
                s["recovered_by"]["scrap"] = float(s["recovered_by"]["scrap"]) + float(s["fragments"]) * 0.85
                s["recovered"] = float(s["recovered"]) + float(s["fragments"]) * 0.85
                s["fragments"] = float(s["fragments"]) * 0.15
        log.append({"id": id, "gain": float(s["recovered"]) - before, "state": s.duplicate(true)})
    var efficiency: float = clampf(float(s["recovered"]) / 100.0, 0.0, 1.0)
    return {"efficiency": efficiency, "bonus": efficiency * MAX_BONUS, "log": log, "state": s}

## Pure calculation only. Never awards inventory or modifies other materials.
static func preview_scrap(base_amount: int, boss: String, raw: Variant) -> int:
    var base: int = clampi(base_amount, 0, 2147483647)
    var bonus: float = float(evaluate(boss, raw)["bonus"])
    return mini(2147483647, base + floori(float(base) * bonus))

# Score and payout use the same partition of the original recovered mass.
static func goal_score(boss: String, goal: String, result: Dictionary) -> float:
    if not BOSSES.has(boss) or not GOALS.has(goal):
        return 0.0
    var profile: Dictionary = BOSSES[boss]
    var denom: float = 100.0
    match goal:
        "alloy": denom = float(profile["armor"]) + float(profile["joint"])
        "electronics": denom = float(profile["electronics"])
        "organic": denom = float(profile["composite"])
    var state: Dictionary = result.get("state",{})
    var recovered: Dictionary = state.get("recovered_by",{})
    return clampf(float(recovered.get(goal,0.0))/denom,0.0,1.0) if denom > 0.0 else 0.0

static func goal_bonus(boss: String, goal: String, result: Dictionary) -> int:
    if not THRESHOLDS.has(goal):
        return 0
    var score: float = goal_score(boss,goal,result)
    var levels: Array = THRESHOLDS[goal]
    return 2 if score + 0.0000001 >= float(levels[1]) else (1 if score + 0.0000001 >= float(levels[0]) else 0)

static func targeted_preview(boss: String, goal: String, plan: Array) -> Dictionary:
    var result: Dictionary = evaluate(boss,plan)
    return {"family":goal,"count":goal_bonus(boss,goal,result),"score":goal_score(boss,goal,result),"version":2}
