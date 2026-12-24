extends RefCounted
## Shared by equipment UI, archives and combat so a cached equipment choice
## never brings back a function the current arm module lacks.
const DAMAGED_ARMS: String = "D02"
const VESPA_ARMS: String = "VSP"
const TWO_HANDED: Dictionary = {"K": "KATANA", "GS": "スラスター大剣", "AXH": "双鋼"}
# WR15 is swung with the WR05 clips, grip and combat values.
const GREATSWORD: String = "GS"
const GREATAXE: String = "AXH"
const UNAVAILABLE: String = "NONE"
const DISABLED_LEFT: String = UNAVAILABLE
const FALLBACK_RIGHT: String = "AMB"

static func swings_greatsword(set_id: String) -> bool:
    return set_id == GREATSWORD or set_id == GREATAXE

static func is_weapon_arm(selection: Dictionary) -> bool:
    return str(selection.get("arms", "A")) == VESPA_ARMS

static func left_hand_available(selection: Dictionary) -> bool:
    return str(selection.get("arms", "A")) not in [DAMAGED_ARMS, VESPA_ARMS]

static func booster_mount_blocked(selection: Dictionary) -> bool:
    return str(selection.get("head", "")) == "NEON" or str(selection.get("torso", "")) == "S04"

static func can_equip(selection: Dictionary, slot: String, set_id: String) -> bool:
    if slot == "booster":
        return not booster_mount_blocked(selection)
    if slot not in ["weapon_l", "weapon_r"] or left_hand_available(selection):
        return true
    return not is_weapon_arm(selection) and slot == "weapon_r" and not TWO_HANDED.has(set_id)

static func effective(selection: Dictionary, slot: String) -> String:
    var set_id: String = str(selection.get(slot, "A"))
    if slot == "booster" and booster_mount_blocked(selection):
        return UNAVAILABLE
    if not can_equip(selection, slot, set_id):
        return UNAVAILABLE if slot == "weapon_l" or is_weapon_arm(selection) else FALLBACK_RIGHT
    return set_id
