extends RefCounted
## Experimental V8 numbers. Normal-mode code must not consume this catalog.
const FAMILIES = ["scrap", "alloy", "electronics", "organic"]
const BASE_REWARD = [5, 2, 1, 1]
const FIRST_REWARD = [6, 3, 2, 1]
const BREAK_REWARDS = {"head":[0,0,3,1],"leg_fl":[1,3,0,0],"leg_fr":[1,3,0,0],"leg_rl":[1,2,0,1],"leg_rr":[1,2,0,1]}
const RAW_REWARD = 12
const EXTERNAL_EP = 180
const INITIAL_CAPACITY = 500
const BAT_CAPACITY = 500
const GEN_EP = 140
const PIPE_CAPACITY = 32
const WIRE_CAPACITY = 240
const WIRE_MAINTENANCE = 0.25
const PROCESS_CAP = [4,10,24]
const PROCESS_EP = [4,3,2]
const OUTPUT_PER_RAW = [1.0,0.5,0.25]
const OUTPUT_CAP = [8,8,12]
const YIELD_BONUS = 0.25
const YIELD_MAX_LOW_EQUIVALENT = 2
const SAVE_BONUS = 0.30
const SAVE_MAX_EP = 12
const AMP_BONUS = 0.50
const STRAIGHT_BONUS = 0.15
const L_BONUS = 0.20
const COMBINED_YIELD_CAP = 0.35
const COMBINED_SAVE_CAP = 0.40
const SUPPORT_EP = {"ATK":25,"BREAK":20,"HP":15,"DEF":20,"SPD":18,"EN":18}
const SUPPORT_EFFECT = {"ATK":0.06,"BREAK":0.10,"HP":0.08,"DEF":0.06,"SPD":0.05,"EN":0.10}
const SUPPORT_LIMIT = 3
const STARTER_OWNED = {"GEN":2,"S1":1,"A1":1,"E1":1,"O1":1,"WIRE":12,"PIPE":13,"CROSS":4}
# Four low counts, four mid counts, EP. Exact grades, not low-equivalent.
const GEAR = {
    "H01":[[8,3,4,0],[0,0,0,0],60],
    "H02":[[10,2,5,1],[0,0,0,0],90],
    "H03":[[12,6,3,1],[0,1,0,0],120],
    "H04":[[10,2,5,1],[0,0,0,0],90],
    "H05":[[12,5,4,1],[2,1,2,1],150],
    "T01":[[12,6,2,2],[0,0,0,0],60],
    "T02":[[16,9,4,2],[2,2,0,1],120],
    "T03":[[12,6,2,2],[0,0,0,0],60],
    "A01":[[8,6,2,0],[0,0,0,0],60],
    "A02":[[12,8,3,1],[1,2,0,0],120],
    "L01":[[12,6,2,1],[0,0,0,0],60],
    "L02":[[16,9,4,1],[1,2,0,1],120],
    "L03":[[12,6,3,1],[0,0,0,0],90],
    "L04":[[16,9,4,1],[1,2,0,1],120],
    "B01":[[8,3,4,1],[0,0,0,0],60],
    "B02":[[12,6,4,1],[1,1,1,0],120],
    "B03":[[12,4,6,1],[2,1,2,1],150],
    "WR01":[[8,6,1,0],[0,0,0,0],60],
    "WR02":[[14,9,2,1],[1,2,0,0],120],
    "WR03":[[8,6,1,0],[0,0,0,0],60],
    "WL01":[[8,5,1,0],[0,0,0,0],60],
    "WL02":[[12,7,4,1],[1,1,1,0],120]
}
const DEVICES = {
    "GEN":[[5,3,3,0],[0,0,0,0],60,1],
    "BAT":[[3,2,2,0],[0,0,0,0],45,1],
    "WIRE":[[1,0,0,0],[0,0,0,0],5,5],
    "PIPE":[[1,0,0,0],[0,0,0,0],5,5],
    "CROSS":[[1,0,1,0],[0,0,0,0],15,2],
    "AMP":[[2,2,3,0],[0,0,0,0],45,1],
    "YIELD":[[1,2,2,1],[0,0,0,0],40,1],
    "SAVE":[[1,2,3,0],[0,0,0,0],45,1],
    "ATK":[[3,0,0,0],[0,2,2,0],90,1],
    "BREAK":[[3,0,2,0],[0,3,0,0],80,1],
    "HP":[[2,0,0,0],[0,2,0,2],80,1],
    "DEF":[[3,0,2,0],[0,3,0,0],90,1],
    "SPD":[[2,3,0,0],[0,0,0,2],80,1],
    "EN":[[2,0,0,2],[0,0,3,0],80,1]
}
const EXPANSIONS = {
    12:[ [8,5,3,0],[0,0,0,0],[0,0,0,0],65],
    14:[ [12,0,0,0],[0,4,4,0],[0,0,0,0],220],
    16:[ [0,0,0,0],[8,8,6,0],[0,0,0,0],400],
    18:[ [0,0,0,0],[0,0,0,0],[6,4,4,0],650]
}
static func material_requirements(low: Array, mid: Array, high: Array = [0,0,0,0]) -> Dictionary:
    var result: Dictionary = {}
    for i in range(4):
        for tier in range(3):
            var count: int = int([low,mid,high][tier][i])
            if count > 0:
                result[FAMILIES[i] + "_" + ["low","mid","high"][tier]] = count
    return result

static func gear_recipe(code: String) -> Dictionary:
    if not GEAR.has(code):
        return {}
    var row: Array = GEAR[code]
    return {"materials":material_requirements(row[0],row[1]),"ep":row[2]}

static func device_recipe(code: String) -> Dictionary:
    if DEVICES.has(code):
        var row: Array = DEVICES[code]
        return {"materials":material_requirements(row[0],row[1]),"ep":row[2],"count":row[3]}
    if code.length() != 2 or not "SAEO".contains(code.left(1)) or not ["1","2","3"].has(code.right(1)):
        return {}
    var family: int = "SAEO".find(code.left(1))
    var grade: int = int(code.right(1))
    var low: Array = [0,0,0,0]
    var mid: Array = [0,0,0,0]
    if grade == 1:
        low = [2,1,1,0]
        low[family] += 1
    elif grade == 2:
        low = [4,2,2,0]
        low[family] += 2
    else:
        mid = [3,2,2,0]
        mid[family] += 2
    return {"materials":material_requirements(low,mid),"ep":[25,60,120][grade-1],"count":1}

static func expansion_recipe(side: int) -> Dictionary:
    if not EXPANSIONS.has(side):
        return {}
    var row: Array = EXPANSIONS[side]
    return {"materials":material_requirements(row[0],row[1],row[2]),"ep":row[3]}

static func initial_state() -> Dictionary:
    return {"version":8,"wins":0,"ep":0.0,"raw":0,"side":10,
        "owned":STARTER_OWNED.duplicate(true),"allocation":[4,4,3,1],"last_reward":{}}

# Explicitly a fixed starter-layout settlement, NOT a general routing simulator.
# All 16 powered cells are charged; no time-based production.
static func settle_starter(state: Dictionary, broken: Array, base_scrap: int) -> Dictionary:
    var next: Dictionary = state.duplicate(true)
    var first: bool = int(next.get("wins",0)) == 0
    var reward: Array = BASE_REWARD.duplicate()
    reward[0] = base_scrap
    for part in BREAK_REWARDS:
        if broken.has(part):
            for i in range(4):
                reward[i] += BREAK_REWARDS[part][i]
    if first:
        for i in range(4):
            reward[i] += FIRST_REWARD[i]
    var raw: int = maxi(0,int(next.get("raw",0))) + RAW_REWARD
    var allocation: Array = [4,4,4,0] if first else [4,4,3,1]
    var generated: Array = [0,0,0,0]
    var cost: float = 16 * WIRE_MAINTENANCE
    for i in range(4):
        var count: int = mini(raw,int(allocation[i]))
        generated[i] = count
        raw -= count
        cost += count * PROCESS_EP[0]
    var ep_before: float = maxf(0.0,float(next.get("ep",0.0)))
    var gain: float = EXTERNAL_EP - cost
    var balance: float = ep_before + gain
    next["ep"] = minf(INITIAL_CAPACITY,balance)
    next["raw"] = raw
    next["wins"] = int(next.get("wins",0)) + 1
    next["last_reward"] = {"direct":reward.duplicate(),"grid":generated.duplicate(),"ep_gain":gain,"overflow":maxf(0.0,balance-INITIAL_CAPACITY)}
    for i in range(4):
        reward[i] += generated[i]
    return {"state":next,"materials":material_requirements(reward,[0,0,0,0])}
