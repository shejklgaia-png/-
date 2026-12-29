extends RefCounted
## Lightweight per-instance crafting modifiers, effective in combat.  Five distinct rolled effects
## are stored under each crafted UID.  Researchable module slots are separate.
const ROLL_COUNT: int = 5
const EFFECT_IDS: Array[String] = [
    "hp", "energy", "attack", "defense", "energy_recovery",
    "guard", "boost", "stagger"
]
const EFFECT_NAMES: Dictionary = {
    "hp": "最大HP", "energy": "最大EN", "attack": "攻撃",
    "defense": "防御", "energy_recovery": "EN回復",
    "guard": "ガード", "boost": "ブースト", "stagger": "怯み耐性"
}
# 1〜5%を、表示の数字のまま戦闘に効かせる（ユーザーが選んだ案B）。効き方は apply() だけに書く。
const MIN_PERCENT: int = 1
const MAX_PERCENT: int = 5
const BASE_ENERGY: float = 100.0 # 追加性能が付いていない時の最大EN

static func roll_five() -> Array:
    var choices: Array = EFFECT_IDS.duplicate()
    var output: Array = []
    for i in range(ROLL_COUNT):
        var selected: int = randi_range(0, choices.size() - 1)
        var effect_id: String = str(choices[selected])
        choices.remove_at(selected)
        output.append({
            "id": effect_id, "value": randi_range(MIN_PERCENT, MAX_PERCENT)
        })
    return output

static func valid(raw: Variant) -> bool:
    if not (raw is Array) or raw.size() != ROLL_COUNT:
        return false
    var seen: Dictionary = {}
    for effect in raw:
        if not (effect is Dictionary):
            return false
        var effect_id: String = str(effect.get("id", ""))
        var value: Variant = effect.get("value", 0)
        if not EFFECT_NAMES.has(effect_id) or seen.has(effect_id):
            return false
        # JSON.parse_string may return an integral-looking value as float.
        # Accept only lossless, in-range integers; reject fractional/corrupt data.
        if not (value is int or value is float):
            return false
        if int(value) < MIN_PERCENT or int(value) > MAX_PERCENT or (
                not is_equal_approx(float(value), float(int(value)))):
            return false
            return false
        seen[effect_id] = true
    return true

static func sanitize(raw: Variant) -> Array:
    # Legacy created gear has no effects; leave it untouched (no retroactive roll).
    if not valid(raw):
        return []
    var clean: Array = []
    for effect in raw:
        clean.append({"id": str(effect["id"]), "value": int(effect["value"])})
    return clean

## 装備ごとの追加性能を、効果ごとに足す。効果 → %
static func total(lists: Array) -> Dictionary:
    var sums: Dictionary = {}
    for raw in lists:
        for effect: Dictionary in sanitize(raw):
            sums[effect["id"]] = int(sums.get(effect["id"], 0)) + int(effect["value"])
    return sums

## 合計を、全身の戦闘の数値（sera_part_stats.gd の build）へ1回だけ掛ける。
## 受ける側（防御・ガード・怯み耐性）は割り算なので、いくら重ねても0にはならない。部位を壊す力と敵の強さは変えない。
static func apply(stats: Dictionary, totals: Dictionary) -> void:
    var gain := func(id: String) -> float: return 1.0 + float(totals.get(id, 0)) / 100.0
    stats["max_hp"] = roundf(float(stats["max_hp"]) * gain.call("hp"))
    stats["max_energy"] = BASE_ENERGY * gain.call("energy")
    stats["attack_bonus"] = gain.call("attack") - 1.0
    stats["defense"] = 1.0 - (1.0 - float(stats["defense"])) / gain.call("defense")
    stats["en_recovery_per_second"] = float(stats["en_recovery_per_second"]) * gain.call("energy_recovery")
    stats["guard_defense_mult"] = float(stats["guard_defense_mult"]) * gain.call("guard")
    # 自由に飛ぶブーストは廃止済み。斬りかかる時の突進に効かせる。
    stats["melee_boost_speed"] = float(stats["melee_boost_speed"]) * gain.call("boost")
    for key in ["damage_time_mult", "damage_push_mult"]: # のけぞる時間と、下がる距離
        stats[key] = float(stats.get(key, 1.0)) / gain.call("stagger")

static func label(effect: Dictionary) -> String:
    var id: String = str(effect.get("id", ""))
    if not EFFECT_NAMES.has(id):
        return ""
    return "%s +%d%%" % [EFFECT_NAMES[id], int(effect.get("value", 0))]

static func describe(effects: Variant) -> String:
    if not valid(effects):
        return "追加性能なし（旧装備）"
    var labels: PackedStringArray = []
    for effect in effects:
        labels.append(label(effect))
    return "\n".join(labels)
