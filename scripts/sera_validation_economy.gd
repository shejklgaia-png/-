extends RefCounted
## Experimental V8 numbers. Normal-mode code must not consume this catalog.
const FAMILIES = ["scrap", "alloy", "electronics", "organic"]
const BASE_REWARD = [5, 2, 1, 1]
const FIRST_REWARD = [6, 3, 2, 1]
const BREAK_REWARDS = {"head":[0,0,3,1],"leg_fl":[1,3,0,0],"leg_fr":[1,3,0,0],"leg_rl":[1,2,0,1],"leg_rr":[1,2,0,1]}
const SPECIAL_NAMES = {"bittaran_core":"ビットタラン中枢機構","bittaran_optic":"ビットタラン複眼素子","bittaran_actuator":"ビットタラン関節駆動体"}
const SPECIAL_COSTS = {
    "HBT01":{"bittaran_core":3,"bittaran_optic":2},
    "LBT01":{"bittaran_core":4,"bittaran_actuator":4},
    "WRBT01":{"bittaran_core":3,"bittaran_actuator":3}
}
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
# Cosmetic variants use the corresponding Standard recipe and cost.
const STANDARD_RECIPE_VARIANTS = {
    "H06":"H01", "H07":"H01", "T04":"T01", "T05":"T01", "A04":"A01",
    "A05":"A01", "L05":"L01", "L06":"L01", "B04":"B01",
    "H09":"H01", "T07":"T01", "A07":"A01", "L08":"L01", "B05":"B01",
    "H10":"H01", "T08":"T01", "A08":"A01", "L09":"L01", "B06":"B01",
    "H11":"H01", "T09":"T01", "A09":"A01", "L10":"L01",
    "H12":"H01", "T10":"T01", "A10":"A01", "L11":"L01",
    "H13":"H01", "T11":"T01", "A11":"A01", "L12":"L01", "B08":"B01", "B09":"B01",
    "H14":"H01", "T12":"T01", "A12":"A01", "L13":"L01", "B10":"B01",
    "H15":"H01", "T13":"T01", "A13":"A01", "L14":"L01", "B11":"B01",
    "H16":"H01", "T14":"T01", "A14":"A01", "L15":"L01",
    "H17":"H01", "T15":"T01", "A15":"A01", "L16":"L01", "B12":"B01", # "PAK"
    "H18":"H01", "T16":"T01", "A16":"A01", "L17":"L01", "B13":"B01", # "ORG"
    "H19":"H01", "T17":"T01", "A17":"A01", "L18":"L01", "B14":"B01", # "KRG"
    "H30":"H01", "T28":"T01", "A28":"A01", "L29":"L01", "B22":"B01", # "GAI"
    "H31":"H01", "T29":"T01", "A29":"A01", "L30":"L01", "B23":"B01", # "KAM"
    "H32":"H01", "T30":"T01", "A30":"A01", "L31":"L01", "B24":"B01", # "BEN"
    "H33":"H01", "T31":"T01", "A31":"A01", "L32":"L01", # "BAN"
    "H34":"H01", "T32":"T01", "A32":"A01", "L33":"L01", "B25":"B01", # "MAK"
    "H23":"H01",    "T21":"T01",    "A21":"A01",    "L22":"L01",    "B17":"B01", # "RBA"
    "H24":"H01",    "T22":"T01",    "A22":"A01",    "L23":"L01",    "B18":"B01", # "RBC"
    "H25":"H01",    "T23":"T01",    "A23":"A01",    "L24":"L01",    "B19":"B01", # "RBD"
    "H26":"H01",    "T24":"T01",    "A24":"A01",    "L25":"L01",    "B20":"B01", # "RBG"
    "H27":"H01",    "T25":"T01",    "A25":"A01",    "L26":"L01",    "B21":"B01", # "RBH"
    "H56":"H01", "T54":"T01", "A54":"A01", "L55":"L01", "B33":"B01", # "LNX"
    "H59":"H01", "T57":"T01", "A57":"A01", "L58":"L01", "B34":"B01", # "CRW"
    "H54":"H01", "T52":"T01", "A52":"A01", "L53":"L01", "B32":"B01", # "LPS"
    "H55":"H01", "T53":"T01", "A53":"A01", "L54":"L01", # "SHR"
    "H58":"H01", "T56":"T01", "A56":"A01", "L57":"L01", # "FLR"
    "H35":"H01",    "T33":"T01",    "A33":"A01",    "L34":"L01", # "HKG"
    "WL16":"WL01", # "RBG"
    "WL17":"WL01", # "J11"
    "WL18":"WL01", "WL19":"WL01", "WL20":"WL01", "WL21":"WL01", # J12〜J15
    "H21":"H01", "T19":"T01", "A19":"A01", "L20":"L01", # "IVR"
    "H43":"H01", "T41":"T01", "A41":"A01", "L42":"L01", "B29":"B01", # "RNG"
    "H44":"H01", "T42":"T01", "A42":"A01", "L43":"L01", # "MNO"
    "H45":"H01", "T43":"T01", "A43":"A01", "L44":"L01", # "SPK"
    "H46":"H01", "T44":"T01", "A44":"A01", "L45":"L01", "B30":"B01", # "TAL"
    "H47":"H01", "T45":"T01", "A45":"A01", "L46":"L01", # "BLD"
    "H48":"H01", "T46":"T01", "A46":"A01", "L47":"L01", # "WHL"
    "H22":"H01", "T20":"T01", "A20":"A01", "L21":"L01", "B16":"B01", # "SUI"
    "H36":"H01", "T34":"T01", "A34":"A01", "L35":"L01", # "HWK"
    "H37":"H01", "T35":"T01", "A35":"A01", "L36":"L01", # "DOM"
    "H57":"H01", "T55":"T01", "A55":"A01", "L56":"L01", # "GRN"
    "H38":"H01", "T36":"T01", "A36":"A01", "L37":"L01", "B26":"B01", # "RIN"
    "H39":"H01", "T37":"T01", "A37":"A01", "L38":"L01", # "VAL"
    "H40":"H01", "T38":"T01", "A38":"A01", "L39":"L01", # "OBS"
    "H41":"H01", "T39":"T01", "A39":"A01", "L40":"L01", "B27":"B01", # "SND"
    "H42":"H01", "T40":"T01", "A40":"A01", "L41":"L01", "B28":"B01", # "SWF"
    "H28":"H01", "T26":"T01", "A26":"A01", "L27":"L01", # "MAR"
    "H29":"H01", "T27":"T01", "A27":"A01", "L28":"L01", # "TWN"
    "H51":"H01", "T49":"T01", "A49":"A01", "L50":"L01", # "RAI"
    "H52":"H01", "T50":"T01", "A50":"A01", "L51":"L01", # "TAR"
    "H53":"H01", "T51":"T01", "A51":"A01", "L52":"L01", # "FUJ"
    "H49":"H01", "T47":"T01", "A47":"A01", "L48":"L01", # "DME"
    "H50":"H01", "T48":"T01", "A48":"A01", "L49":"L01", "B31":"B01", # "SOH"
    "H20":"H01", "T18":"T01", "A18":"A01", "L19":"L01", "B15":"B01", # "AST"
    "WR04":"WR01", "WR06":"WR01", "WR07":"WR01",
    "WR08":"WR01", "WR09":"WR01", "WR10":"WR01", "WR11":"WR01", "WR12":"WR01",
    "WR13":"WR01", "WR14":"WR01", "WR15":"WR05", "WR16":"WR01", "WR17":"WR01",
    "WR18":"WR01", "WR19":"WR01", "WR20":"WR01", "WR21":"WR01", "WR22":"WR01",
    "WR23":"WR01", "WR24":"WR01", "WR25":"WR01", "WR26":"WR01", "WR27":"WR01", "WR28":"WR01",
    "WR29":"WR01", "WR30":"WR01", "WR31":"WR01", "WR32":"WR01", "WR33":"WR01",
    "WR34":"WR01", "WR35":"WR01", "WR36":"WR01", "WR37":"WR01", "WR38":"WR01", "WR39":"WR01", "WR40":"WR01", "WR41":"WR05", "WR42":"WR05", "WR43":"WR05", "WR44":"WR05",
    "WR45":"WR01", "WR46":"WR01", "WR47":"WR01", "WR48":"WR01", "WR49":"WR01",
    "WR50":"WR01", "WR51":"WR01", "WR52":"WR01", "WR53":"WR01", "WR54":"WR01",
    "WR55":"WR01", "WR56":"WR01", "WR57":"WR01", "WR58":"WR01", "WR59":"WR01",
    "WR60":"WR01", # "RPC"
    "WR61":"WR05", "WR62":"WR05", "WR63":"WR05", "WR64":"WR05", "WR65":"WR05", "WR66":"WR05", "WR67":"WR05", "WR68":"WR05", # 長剣
    "WR69":"WR03", "WR70":"WR03", # 刀
    "WR71":"WR01", "WR72":"WR01", "WR73":"WR01", "WR74":"WR01", # 片手槍
    "WR75":"WR05", "WR76":"WR05", "WR77":"WR05", "WR78":"WR05", "WR79":"WR05", "WR80":"WR05", # パイルバンカー
    "WL15":"WL01", # "AST"
    "WL03":"WL01", "WL04":"WL01",
    "WL05":"WL01", "WL06":"WL01", "WL07":"WL01", "WL08":"WL01", "WL09":"WL01",
    "WL10":"WL01", "WL11":"WL01", "WL12":"WL01", "WL13":"WL01", "WL14":"WL01",
}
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
    "A03":[[8,6,2,0],[0,0,0,0],60],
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
    "WR05":[[14,9,2,1],[1,2,0,0],120],
    "WL01":[[8,5,1,0],[0,0,0,0],60],
    "WL02":[[12,7,4,1],[1,1,1,0],120],
    "HBT01":[[6,0,0,4],[0,4,5,0],260],
    "LBT01":[[8,0,4,0],[0,6,0,5],300],
    "WRBT01":[[0,0,5,4],[5,6,0,0],280]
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
    var recipe_code := String(STANDARD_RECIPE_VARIANTS.get(code, code))
    if not GEAR.has(recipe_code):
        return {}
    var row: Array = GEAR[recipe_code]
    return {"materials":material_requirements(row[0],row[1]),"ep":row[2],
        "special":SPECIAL_COSTS.get(code,{}).duplicate(true)}

static func special_inventory(raw: Variant) -> Dictionary:
    var result: Dictionary = {}
    for id in SPECIAL_NAMES:
        var count: Variant = raw.get(id,0) if raw is Dictionary else 0
        result[id] = clampi(int(count),0,2147483647) if count is int or count is float else 0
    return result

static func special_reward(broken: Array) -> Dictionary:
    var result: Dictionary = {"bittaran_core":1,"bittaran_optic":1 if broken.has("head") else 0,"bittaran_actuator":0}
    for id in ["leg_fl","leg_fr","leg_rl","leg_rr"]:
        if broken.has(id):
            result["bittaran_actuator"] += 1
    return result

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

# Representative V7.2 routed layouts. This is a bounded economic profile,
# not a runtime graph solver. Only the explicitly budgeted configurations
# can settle; the ordinary 3D draft cannot affect experimental income.
const LAYOUTS = {
    10:{"wire":12,"pipe":13,"cross":4,"gen":2,"bat":0,"aux":[],"support":[],"nodes":["S1","A1","E1","O1"],"allocation":[4,4,3,1],"bank_limit":[16]},
    12:{"wire":25,"pipe":28,"cross":7,"gen":2,"bat":0,"aux":[],"support":["BREAK","EN"],"nodes":["S1","A1","E1","O1","S2","A2"],"allocation":[0,0,2,2,4,4],"bank_limit":[16,20]},
    14:{"wire":37,"pipe":37,"cross":8,"gen":3,"bat":1,"aux":["AMP","YIELD","SAVE"],"support":["BREAK","EN","HP"],"nodes":["S1","A1","E1","O1","S2","A2","E2","O2"],"allocation":[0,0,0,0,4,4,3,1],"bank_limit":[16,32],"yield":"S2","save":"S1"},
    16:{"wire":51,"pipe":43,"cross":11,"gen":4,"bat":1,"aux":["AMP","YIELD","SAVE"],"support":["BREAK","EN","HP"],"nodes":["S1","A1","E1","O1","S2","A2","S3","A3","E3","O3"],"allocation":[0,0,0,0,0,0,4,4,3,1],"bank_limit":[32,32],"yield":"S3","save":"A3"},
    18:{"wire":58,"pipe":67,"cross":14,"gen":3,"bat":1,"aux":["AMP","YIELD","SAVE"],"support":["ATK","BREAK","HP","DEF","SPD","EN"],"nodes":["S1","A1","E1","O1","S2","A2","E2","O2","S3","A3","E3","O3"],"allocation":[0,0,0,0,0,0,0,0,4,4,3,1],"bank_limit":[16,32,32],"yield":"S3","save":"A3"}
}
static func initial_state() -> Dictionary:
    return {"version":8,"wins":0,"ep":0.0,"raw":0,"side":10,"profile":10,
        "owned":STARTER_OWNED.duplicate(true),"allocation":[4,4,3,1],
        "carry":{},"support":[],"pending":false,"last_reward":{},
        "special":special_inventory({})}

static func active_profile(state: Dictionary) -> Dictionary:
    return LAYOUTS.get(int(state.get("profile",10)),LAYOUTS[10])

static func layout_requirements(side: int) -> Dictionary:
    if not LAYOUTS.has(side):
        return {}
    var p: Dictionary = LAYOUTS[side]
    var result: Dictionary = {"WIRE":p["wire"],"PIPE":p["pipe"],"CROSS":p["cross"],"GEN":p["gen"],"BAT":p["bat"]}
    for code in p["nodes"] + p["aux"] + p["support"]:
        result[code] = 1
    return result

static func layout_missing_cost(side: int, owned: Dictionary) -> Dictionary:
    var requirement: Dictionary = layout_requirements(side)
    var materials: Dictionary = {}
    var counts: Dictionary = {}
    var ep: int = 0
    for code in requirement:
        var needed: int = maxi(0,int(requirement[code])-int(owned.get(code,0)))
        if needed == 0:
            continue
        var recipe: Dictionary = device_recipe(code)
        var batches: int = ceili(float(needed)/float(recipe["count"]))
        counts[code] = batches * int(recipe["count"])
        ep += batches * int(recipe["ep"])
        for id in recipe["materials"]:
            materials[id] = int(materials.get(id,0)) + batches * int(recipe["materials"][id])
    return {"materials":materials,"ep":ep,"counts":counts}

static func storage_capacity(state: Dictionary) -> int:
    return INITIAL_CAPACITY + int(active_profile(state)["bat"]) * BAT_CAPACITY

static func valid_allocation(state: Dictionary, quotas: Array) -> bool:
    var p: Dictionary = active_profile(state)
    var nodes: Array = p["nodes"]
    if quotas.size() != nodes.size():
        return false
    var total: int = 0
    for i in range(nodes.size()):
        var n: int = int(quotas[i])
        var tier: int = int(str(nodes[i]).right(1))-1
        if n < 0 or n > PROCESS_CAP[tier]:
            return false
        total += n
    # Bittaran workload only; never infer arbitrary post-boss routing.
    return total <= RAW_REWARD

static func settle_starter(state: Dictionary, broken: Array, recovery: Dictionary) -> Dictionary:
    var next: Dictionary = state.duplicate(true)
    var first: bool = int(next.get("wins",0)) == 0
    var reward: Array = BASE_REWARD.duplicate()
    var recovery_family: String = str(recovery.get("family","scrap"))
    var recovery_index: int = FAMILIES.find(recovery_family)
    if recovery_index < 0:
        recovery_index = 0
        recovery_family = "scrap"
    var recovery_count: int = clampi(int(recovery.get("count",0)),0,2)
    reward[recovery_index] += recovery_count
    for part in BREAK_REWARDS:
        if broken.has(part):
            for i in range(4):
                reward[i] += BREAK_REWARDS[part][i]
    if first:
        for i in range(4):
            reward[i] += FIRST_REWARD[i]
    var raw: int = maxi(0,int(next.get("raw",0))) + RAW_REWARD
    var profile: Dictionary = active_profile(next)
    var nodes: Array = profile["nodes"]
    var allocation: Array = next.get("allocation",profile["allocation"]).duplicate()
    if first and int(next.get("profile",10)) == 10:
        allocation = [4,4,4,0]
    if not valid_allocation(next,allocation):
        allocation = profile["allocation"].duplicate()
    var generated: Dictionary = {}
    var carry: Dictionary = next.get("carry",{}).duplicate(true)
    var maintenance: float = (int(profile["wire"]) + int(profile["cross"])) * WIRE_MAINTENANCE
    var cost: float = maintenance
    var balance: float = maxf(0.0,float(next.get("ep",0.0))) + EXTERNAL_EP
    for i in range(nodes.size()):
        var code: String = str(nodes[i])
        var tier: int = int(code.right(1))-1
        var family: int = "SAEO".find(code.left(1))
        var count: int = mini(raw,int(allocation[i]))
        var processing: float = count * PROCESS_EP[tier]
        if str(profile.get("save","")) == code:
            processing -= minf(processing * SAVE_BONUS,SAVE_MAX_EP)
        while count > 0 and cost + processing > balance:
            count -= 1
            processing = count * PROCESS_EP[tier]
            if str(profile.get("save","")) == code:
                processing -= minf(processing * SAVE_BONUS,SAVE_MAX_EP)
        if count <= 0:
            continue
        var output: float = count * OUTPUT_PER_RAW[tier]
        if str(profile.get("yield","")) == code:
            output += minf(output * YIELD_BONUS,float(YIELD_MAX_LOW_EQUIVALENT)/pow(2,tier))
        var id: String = FAMILIES[family] + "_" + ["low","mid","high"][tier]
        var value: float = output + float(carry.get(id,0.0))
        var whole: int = floori(value + 0.0000001)
        carry[id] = maxf(0.0,value-whole)
        generated[id] = int(generated.get(id,0)) + whole
        raw -= count
        cost += processing
    var gain: float = EXTERNAL_EP - cost
    next["ep"] = maxf(0.0,balance-cost)
    next["pending"] = true
    next["raw"] = raw
    next["carry"] = carry
    next["wins"] = int(next.get("wins",0)) + 1
    next["last_reward"] = {"direct":reward.duplicate(),"grid":generated.duplicate(),"ep_gain":gain,
        "overflow":maxf(0.0,float(next["ep"])-storage_capacity(next)),
        "raw_received":RAW_REWARD,"raw_processed":maxi(0,int(state.get("raw",0)))+RAW_REWARD-raw,
        "raw_remaining":raw,"external_ep":EXTERNAL_EP,"processing_ep":cost-maintenance,
        "maintenance_ep":maintenance,"ep_balance":next["ep"],"capacity":storage_capacity(next),
        "first":first,"base_bonus":recovery_count,"recovery_family":recovery_family,
        "recovery_version":int(recovery.get("version",1)),"broken":broken.duplicate()}
    var awarded: Dictionary = special_reward(broken)
    var special: Dictionary = special_inventory(next.get("special",{}))
    for id in awarded:
        # Never silently discard a unique drop at the integer limit.
        if int(special[id]) > 2147483647 - int(awarded[id]):
            return {}
        special[id] += int(awarded[id])
    next["special"] = special
    next["last_reward"]["special"] = awarded
    var materials: Dictionary = material_requirements(reward,[0,0,0,0])
    for id in generated:
        materials[id] = int(materials.get(id,0)) + int(generated[id])
    return {"state":next,"materials":materials}
