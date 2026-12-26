extends RefCounted
## Shared by equipment UI, archives and combat so a cached equipment choice
## never brings back a function the current arm module lacks.
const DAMAGED_ARMS: String = "D02"
const VESPA_ARMS: String = "VSP"
# 格闘腕：両腕そのもので殴る。腕の型式 → 内蔵の拳。武器と盾は持てない。動きと当たりはクローの経路（sera_claw.gd）を使う。
const FIST_ARMS: Dictionary = {"RBD": "RBF"}
# ツインブレード腕：手首から先が剣の腕。腕の型式 → 内蔵の剣。武器と盾は持てない。動きと当たりは両手クローのもの。
const BLADE_ARMS: Dictionary = {"TWN": "TWB"}
const TWO_HANDED: Dictionary = {"RBF": "格闘腕", "TWB": "ツインブレード腕", "K": "KATANA", "GS": "スラスター大剣", "AXH": "双鋼", "GSA": "鵬鋼", "GSB": "炉鋼", "GSC": "曙鋼", "HMA": "轟鋼",
    "CLA": "晶鋼", "CLB": "鴉鋼", "CLC": "瞳鋼", "CLD": "熊鋼", "CLE": "隼鋼",
    "CLF": "骸鋼", "CLG": "鉤鋼", "CLH": "繰鋼", "CLI": "氷鋼", "CLJ": "鍬鋼"}
# WR18〜WR27：左右1組のクロー（sera_claw.gd）。手の代わりに付き、盾は持たない。
const CLAWS: Array[String] = ["CLA", "CLB", "CLC", "CLD", "CLE", "CLF", "CLG", "CLH", "CLI", "CLJ"]
# WR15 is swung with the WR05 clips, grip and combat values.
const GREATSWORD: String = "GS"
const GREATAXE: String = "AXH"
# WR41-WR43: two-handed swords swung the same way.
const GREATBLADES: Array[String] = ["GSA", "GSB", "GSC"]
# WR44: two-handed hammer. Same grip and hand rules, its own clips (sera_hammer.gd).
const HAMMERS: Array[String] = ["HMA"]
const UNAVAILABLE: String = "NONE"
const DISABLED_LEFT: String = UNAVAILABLE
const FALLBACK_RIGHT: String = "AMB"

static func swings_greatsword(set_id: String) -> bool:
    return set_id == GREATSWORD or set_id == GREATAXE or set_id in GREATBLADES or set_id in HAMMERS

static func is_claw(set_id: String) -> bool:
    return set_id in CLAWS or is_fist(set_id) or is_arm_blade(set_id)

static func is_fist(set_id: String) -> bool:
    return set_id in FIST_ARMS.values()

static func is_fist_arm(selection: Dictionary) -> bool:
    return FIST_ARMS.has(str(selection.get("arms", "A")))

static func is_arm_blade(set_id: String) -> bool:
    return set_id in BLADE_ARMS.values()

# 腕に作り付けの武器（格闘腕の拳、ツインブレード腕の剣）。なければ空
static func built_in_weapon(selection: Dictionary) -> String:
    var arms := str(selection.get("arms", "A"))
    return str(FIST_ARMS.get(arms, BLADE_ARMS.get(arms, "")))

# 展示で、専用の全身姿勢を使うもの
static func holds_with_body(set_id: String) -> bool:
    return swings_greatsword(set_id) or is_claw(set_id)

static func is_weapon_arm(selection: Dictionary) -> bool:
    return str(selection.get("arms", "A")) == VESPA_ARMS or not built_in_weapon(selection).is_empty()

static func left_hand_available(selection: Dictionary) -> bool:
    return str(selection.get("arms", "A")) not in [DAMAGED_ARMS, VESPA_ARMS]

static func booster_mount_blocked(selection: Dictionary) -> bool:
    return str(selection.get("head", "")) == "NEON" or str(selection.get("torso", "")) == "S04"

static func can_equip(selection: Dictionary, slot: String, set_id: String) -> bool:
    if slot == "booster":
        return not booster_mount_blocked(selection)
    if slot not in ["weapon_l", "weapon_r"]:
        return true
    if not built_in_weapon(selection).is_empty():
        return false
    if left_hand_available(selection):
        return true
    return not is_weapon_arm(selection) and slot == "weapon_r" and not TWO_HANDED.has(set_id)

static func effective(selection: Dictionary, slot: String) -> String:
    var set_id: String = str(selection.get(slot, "A"))
    if slot == "booster" and booster_mount_blocked(selection):
        return UNAVAILABLE
    if slot == "weapon_r" and not built_in_weapon(selection).is_empty():
        return built_in_weapon(selection)
    if not can_equip(selection, slot, set_id):
        return UNAVAILABLE if slot == "weapon_l" or is_weapon_arm(selection) else FALLBACK_RIGHT
    return set_id
