extends RefCounted
## Shared by equipment UI, archives and combat so a cached equipment choice
## never brings back a function the current arm module lacks.
const DAMAGED_ARMS: String = "D02"
const VESPA_ARMS: String = "VSP"
# 格闘腕：両腕そのもので殴る。腕の型式 → 内蔵の拳。武器と盾は持てない。動きと当たりはクローの経路（sera_claw.gd）を使う。
const FIST_ARMS: Dictionary = {"RBD": "RBF"}
# ツインブレード腕：手首から先が剣の腕。腕の型式 → 内蔵の剣。武器と盾は持てない。動きと当たりは両手クローのもの。
const BLADE_ARMS: Dictionary = {"TWN": "TWB"}
# 道具腕：手の代わりに道具が付いた腕。腕の型式 → 内蔵の道具（ボイラーの大槌と火ばさみ、ウインチの吊り鉤とつかみ具）。武器と盾は持てない。
const TOOL_ARMS: Dictionary = {"KAM": "KMB", "MAK": "MKB"}
# エネルギー格闘腕：手の代わりに結晶・砲口・花の芯が付き、エネルギーをまとって殴る腕（サクラバニー・タルトバニー・フジバニー）。武器と盾は持てない。
const ENERGY_ARMS: Dictionary = {"RAI": "RAF", "TAR": "TAF", "FUJ": "FUF"}
# 長刃腕：前腕に長い刃が付いた腕（サーベル）。右手武器で「腕の長刃」を選ぶと、両腕の刃で戦う。ほかの右手・両手の武器も持てるが、盾は持てない。
const LONG_BLADE_ARMS: Dictionary = {"BLD": "BDB"}
# 腕に作り付けの武器のうち、専用の連撃（assets/arms/poses.gd）を使うもの。コンボスロットでは選ばない
const ARM_COMBOS: Dictionary = {"KMB": "KILN", "MKB": "WINCH", "BDB": "SCYTHE", "RAF": "TSUBOMI", "TAF": "TARU", "FUF": "FUJIMAI"}
const TWO_HANDED: Dictionary = {"RBF": "格闘腕", "TWB": "ツインブレード腕", "KMB": "大槌と火ばさみ", "MKB": "吊り鉤とつかみ具", "BDB": "腕の長刃", "RAF": "つぼみの結晶拳", "TAF": "たるの砲拳", "FUF": "花の籠手", "K": "KATANA", "GS": "スラスター大剣", "AXH": "双鋼", "GSA": "鵬鋼", "GSB": "炉鋼", "GSC": "曙鋼", "HMA": "ジェットハンマー",
    "KTA": "チョクトウ", "KTB": "タチ",
    "LSA": "サファイアソード", "LSB": "クレセントソード", "LSC": "ウイングソード", "LSD": "ナイトソード", "LSE": "フランベルジュ",
    "LSF": "カーブソード", "LSG": "ピストンソード", "LSH": "リーフソード",
    "CLA": "晶鋼", "CLB": "鴉鋼", "CLC": "瞳鋼", "CLD": "熊鋼", "CLE": "隼鋼",
    "CLF": "骸鋼", "CLG": "鉤鋼", "CLH": "繰鋼", "CLI": "氷鋼", "CLJ": "鍬鋼",
    "TBA": "ストレートブレード", "TBB": "パルスブレード", "TBC": "ツインマチェット", "TBD": "ツインダガー", "TBE": "ジャックナイフ",
    "NKA": "プレスナックル", "NKB": "アーマーナックル", "NKC": "スパイクナックル", "NKD": "スタンナックル", "NKE": "スケルトンナックル",
    "PLA": "ジェットスピア", "PLB": "ナギナタ", "PLC": "バトルスタッフ", "PLD": "クラッシュピック", "PLE": "ダブルセイバー",
    "PBA": "ブリーチパイルバンカー",
    "PBB": "スライドバンカー", "PBC": "ゲートバンカー", "PBD": "シールドバンカー", "PBE": "トリプルバンカー", "PBF": "レールバンカー"}
# WR18〜WR27：左右1組のクロー（sera_claw.gd）。手の代わりに付き、盾は持たない。
const CLAWS: Array[String] = ["CLA", "CLB", "CLC", "CLD", "CLE", "CLF", "CLG", "CLH", "CLI", "CLJ"]
# WR45〜WR59：両手の武器3種、WR75〜WR80：パイルバンカー（sera_arms.gd）。値は武器種。
const ARMS: Dictionary = {
    "TBA": "TWIN", "TBB": "TWIN", "TBC": "TWIN", "TBD": "TWIN", "TBE": "TWIN",
    "NKA": "FIST", "NKB": "FIST", "NKC": "FIST", "NKD": "FIST", "NKE": "FIST",
    "PLA": "POLE", "PLB": "POLE", "PLC": "POLE", "PLD": "POLE", "PLE": "POLE",
    "PBA": "PILE", "PBB": "PILE", "PBC": "PILE", "PBD": "PILE", "PBE": "PILE", "PBF": "PILE"}
# 武器種ごとに選べるコンボセット。先頭が、はじめに入っているもの。
# NORMAL は、その武器のもともとの連撃（両手剣・刀・クローは、選ぶまで今までと同じ動き。長剣は、両手剣の連撃を使う）。動きは sera_arms.gd、画面は sera_combo_sheet.gd。
const NORMAL: String = "NORMAL"
const COMBO_SETS: Dictionary = {
    "TWIN": ["RUSH", "QUICK"], "FIST": ["STRIKE"], "POLE": ["SENBU", "THRUST"], "PILE": ["BREACH"],
    "LONG": ["ROYAL", NORMAL, "FLOW"], "GREAT": [NORMAL, "GHEAVY", "FLOW"], "KATANA": [NORMAL, "IAI", "KHEAVY"], "CLAW": [NORMAL, "RIPPER"]}
# 選んでいるコンボセット（武器種 → セット）。セーブの値を sera_save.gd が入れる。
static var combo_slots: Dictionary = {}:       # 選び直す時は、中を書き換えず丸ごと入れ替える
    set(slots):
        combo_slots = slots
        _combo_known.clear()
        _claw_known.clear()

# 答えは武器の名前とコンボの選び方だけで決まり、戦闘では1コマに何十回も聞かれるので、控えておく
static var _class_known: Dictionary = {}
static var _combo_known: Dictionary = {}
static var _claw_known: Dictionary = {}

static func weapon_class(set_id: String) -> String:
    var known: Variant = _class_known.get(set_id)
    if known == null:
        known = _weapon_class(set_id)
        _class_known[set_id] = known
    return known

static func _weapon_class(set_id: String) -> String:
    if ARMS.has(set_id):
        return ARMS[set_id]
    if set_id in CLAWS:
        return "CLAW"
    if is_katana(set_id):
        return "KATANA"
    if set_id in LONGSWORDS:
        return "LONG"
    return "GREAT" if swings_greatsword(set_id) and set_id not in HAMMERS else ""

static func combo_choice(group: String) -> String:
    var sets: Array = COMBO_SETS.get(group, [])
    var chosen := str(combo_slots.get(group, ""))
    return chosen if chosen in sets else ("" if sets.is_empty() else str(sets[0]))

# その武器で今使うコンボセット。空なら、もともとの連撃
static func combo_for(set_id: String) -> String:
    var known: Variant = _combo_known.get(set_id)
    if known == null:
        known = _combo_for(set_id)
        _combo_known[set_id] = known
    return known

static func _combo_for(set_id: String) -> String:
    if ARM_COMBOS.has(set_id):
        return ARM_COMBOS[set_id]
    var chosen := combo_choice(weapon_class(set_id))
    return "" if chosen == NORMAL else chosen

# セーブの値から、知っている組だけを残す
static func clean_combos(raw: Variant) -> Dictionary:
    var clean: Dictionary = {}
    if raw is Dictionary:
        for group: String in COMBO_SETS:
            if str(raw.get(group, "")) in COMBO_SETS[group]:
                clean[group] = str(raw[group])
    return clean

# WR15 is swung with the WR05 clips, grip and combat values.
const GREATSWORD: String = "GS"
const GREATAXE: String = "AXH"
# WR41-WR43: two-handed swords swung the same way.
const GREATBLADES: Array[String] = ["GSA", "GSB", "GSC"]
# WR61〜WR68：長剣。大剣と同じ軸・握りで、両手で振る。武器種とコンボセットは大剣と別に選ぶ
const LONGSWORDS: Array[String] = ["LSA", "LSB", "LSC", "LSD", "LSE", "LSF", "LSG", "LSH"]
# 刀。WR03 と、同じ動き・握り・性能の WR69・WR70
const KATANAS: Array[String] = ["K", "KTA", "KTB"]
# 片手槍。WR28 と、同じ動き・握り・性能の WR71〜WR74
const LANCES: Array[String] = ["LNC", "LNA", "LNB", "LND", "LNE"]
# WR44: two-handed hammer. Same grip and hand rules, its own clips (sera_hammer.gd).
const HAMMERS: Array[String] = ["HMA"]
const UNAVAILABLE: String = "NONE"
const DISABLED_LEFT: String = UNAVAILABLE
const FALLBACK_RIGHT: String = "AMB"

static func swings_greatsword(set_id: String) -> bool:
    return set_id == GREATSWORD or set_id == GREATAXE or set_id in GREATBLADES or set_id in LONGSWORDS or set_id in HAMMERS

static func is_katana(set_id: String) -> bool:
    return set_id in KATANAS

# 両手で1本の柄を握るもの。ひじの処理で手の位置を動かさない
static func holds_shaft(set_id: String) -> bool:
    return swings_greatsword(set_id) or (not combo_for(set_id).is_empty() and weapon_class(set_id) in ["POLE", "KATANA"])

static func is_claw(set_id: String) -> bool:
    var known: Variant = _claw_known.get(set_id)
    if known == null:
        known = _is_claw(set_id)
        _claw_known[set_id] = known
    return known

static func _is_claw(set_id: String) -> bool:
    return set_id in CLAWS or is_fist(set_id) or is_arm_blade(set_id) or not combo_for(set_id).is_empty()

# 盾を持たず、両腕で受けるもの（クロー・格闘腕・ツインブレード腕・道具腕・腕の長刃・双剣・拳・長柄）。大剣・長剣・刀は、コンボセットを入れても受けない
static func guards_with_arms(set_id: String) -> bool:
    return set_id in CLAWS or is_fist(set_id) or is_arm_blade(set_id) or ARMS.has(set_id) or ARM_COMBOS.has(set_id)

# 手の形を隠し、武器が手の代わりになるもの
static func replaces_hands(set_id: String) -> bool:
    return set_id in CLAWS or (ARMS.get(set_id, "") == "FIST")

static func is_fist(set_id: String) -> bool:
    return set_id in FIST_ARMS.values()

static func is_fist_arm(selection: Dictionary) -> bool:
    return FIST_ARMS.has(str(selection.get("arms", "A")))

static func is_arm_blade(set_id: String) -> bool:
    return set_id in BLADE_ARMS.values()

# 腕に作り付けで、ほかの武器を持てなくする武器（格闘腕の拳、ツインブレード腕の剣、道具腕の道具、エネルギー格闘腕の拳）。なければ空
static func built_in_weapon(selection: Dictionary) -> String:
    var arms := str(selection.get("arms", "A"))
    return str(FIST_ARMS.get(arms, BLADE_ARMS.get(arms, TOOL_ARMS.get(arms, ENERGY_ARMS.get(arms, "")))))

# 右手武器として選べる、腕の刃（長刃腕だけ）。なければ空
static func arm_blade_choice(selection: Dictionary) -> String:
    return str(LONG_BLADE_ARMS.get(str(selection.get("arms", "A")), ""))

# 盾を持てる腕か
static func shield_available(selection: Dictionary) -> bool:
    return left_hand_available(selection) and arm_blade_choice(selection).is_empty()

# 展示で、専用の全身姿勢を使うもの
static func holds_with_body(set_id: String) -> bool:
    return swings_greatsword(set_id) or guards_with_arms(set_id)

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
    if set_id in LONG_BLADE_ARMS.values() and set_id != arm_blade_choice(selection):
        return false
    if slot == "weapon_l" and not shield_available(selection):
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
