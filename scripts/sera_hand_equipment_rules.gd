extends RefCounted
## Shared by equipment UI, archives and combat so a cached weapon choice
## never brings back a function the current arm module lacks.
const DAMAGED_ARMS: String = "D02"
const TWO_HANDED: Dictionary = {"K": "KATANA"}
const DISABLED_LEFT: String = "NONE"
const FALLBACK_RIGHT: String = "A"

static func left_hand_available(selection: Dictionary) -> bool:
    return str(selection.get("arms", "A")) != DAMAGED_ARMS

static func can_equip(selection: Dictionary, slot: String, set_id: String) -> bool:
    if slot not in ["weapon_l", "weapon_r"] or left_hand_available(selection):
        return true
    return slot == "weapon_r" and not TWO_HANDED.has(set_id)

static func effective(selection: Dictionary, slot: String) -> String:
    var set_id: String = str(selection.get(slot, "A"))
    if not can_equip(selection, slot, set_id):
        return DISABLED_LEFT if slot == "weapon_l" else FALLBACK_RIGHT
    return set_id
