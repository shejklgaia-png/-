extends RefCounted
## 出撃先ごとの戦闘調整。パネルの編集値と、戦闘開始時に確定した値を分ける。
## 難易度のある戦闘は begin() 直後の数値を初期値にする。元の難易度ファイルには書かない。
const PlayerRules = preload("res://scripts/bittaran_tuning.gd")
const Areas = preload("res://scripts/sera_battle_areas.gd")
const MEGA := "res://mega/mega_battle.tscn"
const IDLE := "res://bikeman_gate/bikeman_battle.tscn"
const QUADS := ["res://quad_gate/quad_battle.tscn", "res://quad_gate/quad_type2_battle.tscn"]
const PART_NAMES := {
    "track": "履帯", "sg9": "第1甲板の砲台", "head": "登攀中の顎の関節", "strut": "支柱",
    "brake": "ブレーキ", "sg2": "第3甲板の砲台", "horn": "荷台の顎・第1関節",
    "face": "荷台の顎・第2関節", "raw": "顎の骨格", "warden": "ガーディアン", "core": "核"}
## 鍵、表示、下限、上限、刻み、単位、説明。該当する戦闘だけに出す。
const SPECIAL := [
    ["lower_hp", "下半身の耐久", 50, 1500, 10, "", "下半身が外れるまでに必要な部位破壊力"],
    ["lower_burst", "下半身破壊時の損傷", 0, 600, 10, "", "壊れた瞬間に本体へ入るダメージ"],
    ["wing_hp", "翼の耐久", 50, 1200, 10, "", "下半身を壊した後の翼1枚あたり"],
    ["wing_burst", "翼破壊時の損傷", 0, 600, 10, "", "翼が1枚折れるたびに本体へ入るダメージ"],
    ["bare_power", "両翼破壊後の威力", 0.3, 3.0, 0.05, " 倍", "身軽になった後の攻撃に追加で掛かる倍率"],
    ["chain", "点火後の連撃率", 0, 1, 0.05, "", "点火した後に技を続けて出す割合"],
    ["nacelle_hp", "送風機の耐久", 50, 1200, 10, "", "足元の送風機1基あたり"],
    ["nacelle_burst", "送風機破壊時の損傷", 0, 600, 10, "", "送風機が壊れた瞬間に本体へ入るダメージ"],
    ["gale", "風の強さ", 0, 2, 0.05, " 倍", "吸い寄せと吹き飛ばしの強さ"],
    ["hub", "巨大送風機へのダメージ", 0.5, 3, 0.05, " 倍", "吹き切って下がった巨大送風機を斬った時"],
    ["track_hp", "履帯の耐久", 50, 1200, 10, "", "左右の履帯1本あたり"],
    ["track_burst", "履帯破壊時の損傷", 0, 600, 10, "", "履帯が切れた瞬間に本体へ入るダメージ"],
    ["axle", "車軸へのダメージ", 0.5, 3, 0.05, " 倍", "立っている時に車軸を斬った時"],
    ["follow", "杭撃ちの追撃率", 0, 1, 0.05, "", "離れて止まった後に続けて杭を撃つ割合"],
    ["spade_hp", "鋤の耐久", 50, 1200, 10, "", "鋤1本あたりの耐久"],
    ["spade_burst", "鋤の破壊時の損傷", 0, 600, 10, "", "鋤が折れた瞬間に本体へ入るダメージ"],
    ["leg_hp", "前脚の耐久", 50, 1200, 10, "", "前脚1本あたりの耐久"],
    ["leg_burst", "前脚破壊時の損傷", 0, 600, 10, "", "脚が壊れた瞬間に本体へ入るダメージ"],
    ["rear", "背後からのダメージ", 0.5, 3, 0.05, " 倍", "放熱板の側から斬った時"],
    ["fury", "後半へ移る残り体力", 0.1, 0.9, 0.05, "", "0.50なら残り体力が半分で切り替わる"],
    ["fury_tempo", "後半の攻撃速度", 0.6, 1.6, 0.01, " 倍", "後半の技の速さに追加で掛かる倍率"],
    ["fury_rest", "後半の技の間隔", 0.3, 2.5, 0.05, " 倍", "後半の技の合間に追加で掛かる倍率"],
    ["chase_power", "盾破壊後の追撃の威力", 0.3, 3, 0.05, " 倍", "盾を割った後の追撃に掛かる倍率"],
    ["mercy", "追撃までの猶予", 0.1, 2, 0.05, " 秒", "盾を割られたセラが動けるようになってから"],
    ["guard_heavy", "強打による盾の消耗", 0.5, 4, 0.05, " 倍", "重い一撃だけに追加で掛かる倍率"],
    ["guard_back", "盾の再使用に必要な残量", 0, 100, 5, " %", "盾が割れた後に再び構えられる残量"],
    ["guard_regen", "構え中の盾の回復", 0, 1, 0.05, " 倍", "0で構え中には回復しない"]]

var title: String
var groups: Array = []
var on := true:
    set(to):
        on = to
        _push()
var only: Array = []               # 技1つの画面で「初期値に戻す」を押した時に、戻す鍵。空なら全部
var _by_move: Array = []
var _live := false
var _path: String
var _initial := {}
var _draft := {}
var _active := {}
var _rules: GDScript
var _native := {}
var _player := {}
var _level := ""
var _idle := false
var tempo := 1.0
var power := 1.0
var zoom := 1.0
var outgoing := 1.0
var step_cost := 1.0
var step_speed := 1.0


func begin(world: Node, label: String, hp: int, rules: GDScript, durability: Dictionary) -> void:
    var scene := Areas.scene_of(world)
    title = label
    _rules = rules
    var machine := scene == MEGA
    _idle = scene == IDLE and rules == null
    if rules != null:
        _level = str(rules.get("level"))
    _path = "user://boss_tuning_%s_%s.cfg" % [
        scene.get_file().get_basename(), _level if _level != "" else "base"]
    var enemy: Array = []
    if not machine:
        _add(enemy, ["boss_hp", "ボスの体力", 100, 6000, 10, "", "本体の最大HP。部位の耐久は別に計算"], hp, rules)
    if not _idle:
        _add(enemy, ["power", "攻撃の威力", 0.1, 5.0, 0.01, " 倍", "ボスの攻撃で受けるダメージと盾の消耗"], 1.0, rules)
    if not machine:
        _add(enemy, ["tempo", "待機動作の速さ" if _idle else "技の速さ" if rules != null else "ボスの行動速度",
            0.5, 1.8, 0.01, " 倍", "ボスの時間だけを変更。セラの動作はそのまま"], 1.0, rules)
        _add(enemy, ["zoom", "遠距離でのズーム", 0.0, 2.0, 0.05, " 倍", "離れた時の寄り方。0で寄せない"], 1.0)
    if machine:
        _add(enemy, ["warden_tempo", "ガーディアンの技の速さ", 0.6, 1.5, 0.05, " 倍", "段階ごとの技の速さに掛ける倍率"], 1.0)
        _add(enemy, ["warden_rest", "ガーディアンの技の間隔", 0.25, 5.0, 0.05, " 倍", "次の技を選ぶまでの待ち時間"], 1.0)
    if rules != null:
        _add(enemy, ["rest", "技と技の間隔", 0.25, 3.0, 0.05, " 倍", "大きいほど次の技までの隙が長い"], 1.0, rules)
        _add(enemy, ["feint", "溜めのずらし", 0, 0.8, 0.01, " 秒", "構えを延ばす最大時間"], 0.0, rules)
    groups.append(["ボス", enemy])
    var parts: Array = []
    if rules != null:
        for item in SPECIAL:
            if rules.get(item[0]) is float and not _owns(rules, item[0]):
                _add(parts, item, 0.0, rules)
    elif machine:
        for id: String in durability:
            _add(parts, [id, PART_NAMES.get(id, id), 1, maxf(50, durability[id] * 3), 1, "", "この部位だけの最大耐久"], durability[id])
    elif scene in QUADS:
        _add(parts, ["head", "頭部の耐久", 10, 900, 5, "", "頭部破壊に必要な部位破壊力"], 180.0)
        _add(parts, ["leg", "脚の耐久", 10, 900, 5, "", "脚1本あたりの耐久"], 100.0)
    if not parts.is_empty():
        groups.append(["部位の耐久" if rules == null else "固有の調整", parts])
    if rules != null and rules.get("ITEMS") is Array:
        for group: Array in rules.get("ITEMS"):
            var rows: Array = []
            for item: Array in group[1]:
                _add(rows, item, 0.0, rules)
            groups.append([group[0], rows])
        # 技ごとの項目は数が多いので、ここの一覧には出さず、技デバッグから開く
        for n: int in rules.get("MOVES"):
            for item: Array in rules.get("MOVE_ITEMS"):
                var row := item.duplicate()
                row[0] = "%s_%d" % [item[0], n]
                row[1] = "%s %s" % [rules.get("MOVES")[n], item[1]]
                _add(_by_move, row, 0.0, rules)
    var hero: Array = []
    if not _idle:
        _add(hero, ["sera_hp", "セラの体力", 100, 2000, 10, "", "標準機の最大HP。装備による差は維持"], 320.0, rules)
        _add(hero, ["guard_cost", "盾の消耗", 0.1, 3.0, 0.05, " 倍", "大きいほど盾が早く割れる"], 1.0, rules)
    _add(hero, ["outgoing", "セラの攻撃力", 0.1, 4.0, 0.05, " 倍",
        "各部位を斬った時に与えるダメージ" if machine else "武器の威力に掛ける倍率。部位破壊力は別"], 1.0)
    groups.append(["セラ", hero])
    var dodge: Array = []
    if rules != null:
        for group in PlayerRules.ITEMS:
            for item in group[1]:
                if item[0] in ["step_dist", "step_speed", "step_en", "en_rate", "guard_hold", "guard_return", "stagger"]:
                    _add(dodge, item, 0.0, PlayerRules)
    else:
        var captions := {"step_distance_mult": "ステップの距離", "step_speed_mult": "ステップの速さ",
            "step_en": "ステップのEN消費", "en_recovery_per_second": "ENの回復"}
        for key: String in captions:
            _add(dodge, [key, captions[key], 0.5, 2.0, 0.05, " 倍", "装備と戦闘の基本値に掛ける倍率"], 1.0)
        if not _idle and not machine:
            _add(dodge, ["stagger", "怯むまでの量", 10, 400, 5, "", "攻撃を当ててこの量まで蓄積するとボスが怯む"], 50.0)
    groups.append(["回避・EN・反応", dodge])
    _read()
    _active = (_draft if on else _initial).duplicate()
    if rules != null:
        for key in _native:
            rules.set(key, _active[key])
        for key in _player:
            PlayerRules.put(key, _active[key])
    else:
        tempo = float(_active.get("tempo", 1.0))
        power = float(_active.get("power", 1.0))
        step_cost = float(_active.step_en)
        step_speed = float(_active.step_speed_mult)
    for id in durability:
        durability[id] = _active[id]
    zoom = float(_active.get("zoom", 1.0))
    outgoing = float(_active.outgoing)
    _live = rules != null and rules.get("LATER") is Array


static func _owns(rules: GDScript, key: String) -> bool:
    if rules.get("ITEMS") is Array:
        for group: Array in rules.get("ITEMS"):
            for item: Array in group[1]:
                if item[0] == key:
                    return true
    return false


## LATER を持つ戦闘だけ、動かした値をその場で効かせる。LATER の鍵は、次の戦いから
func _push() -> void:
    if not _live:
        return
    for key: String in _initial:
        if key in _rules.get("LATER"):
            continue
        var to := float((_draft if on else _initial)[key])
        _active[key] = to
        if _native.has(key):
            _rules.set(key, to)
        elif _player.has(key):
            PlayerRules.put(key, to)
    zoom = float(_active.get("zoom", 1.0))
    outgoing = float(_active.outgoing)


func _add(rows: Array, item: Array, initial: float, source: GDScript = null) -> void:
    var key: String = item[0]
    if source != null:
        initial = float(source.get(key))
        if source == PlayerRules:
            _player[key] = initial
        else:
            _native[key] = initial
    _initial[key] = initial
    rows.append(item)


func restore() -> void:
    _live = false
    for key in _native:
        _rules.set(key, _native[key])
    for key in _player:
        PlayerRules.put(key, _player[key])


func apply_player(stats: Dictionary) -> void:
    if _rules != null:
        return # 専用戦闘は自分の _load_part_stats と _shield_rules で適用する
    if not _idle:
        if _active.sera_hp != 320.0:
            stats.max_hp = roundf(float(stats.max_hp) * _active.sera_hp / 320.0)
        stats.guard_cost_mult = float(stats.get("guard_cost_mult", 1.0)) * _active.guard_cost
    for key in ["step_distance_mult", "en_recovery_per_second"]:
        stats[key] = float(stats.get(key, 24.0 if key == "en_recovery_per_second" else 1.0)) * _active[key]


func active(key: String, fallback: float) -> float:
    return float(_active.get(key, fallback))


func _read() -> void:
    reset()
    var file := ConfigFile.new()
    if file.load(_path) != OK:
        return
    var enabled: Variant = file.get_value("battle", "on", true)
    on = enabled if enabled is bool else true
    for group in groups + [["", _by_move]]:
        for item in group[1]:
            var key: String = item[0]
            var v: Variant = file.get_value("values", key, _initial[key])
            if (v is float or v is int) and is_finite(float(v)):
                put(key, clampf(float(v), item[2], item[3]))


func save() -> bool:
    var file := ConfigFile.new()
    file.set_value("battle", "on", on)
    for key in _draft:
        if not is_equal_approx(value(key), default_of(key)):
            file.set_value("values", key, value(key))
    return file.save(_path) == OK


func reset() -> void:
    if only.is_empty():
        _draft = _initial.duplicate()
    for key: String in only:
        _draft[key] = _initial[key]
    _push()


func value(key: String) -> float:
    return float(_draft[key])


func put(key: String, to: float) -> void:
    _draft[key] = to
    _push()


func default_of(key: String) -> float:
    return float(_initial[key])


func shown(item: Array) -> String:
    var step: float = item[4]
    return ("%.2f" if step < 0.1 else ("%.1f" if step < 1.0 else "%.0f")) % value(item[0]) + str(item[5])


func heading() -> String:
    return title + "戦の調整" + ("" if _level == "" else ("（ハード）" if _level == "hard" else "（ノーマル）"))


func as_text() -> String:
    var lines: Array[String] = [heading() + ("　調整した値" if on else "　元の値")]
    for group in groups:
        lines.append("【%s】" % group[0])
        for item in group[1]:
            var key: String = item[0]
            var changed := not is_equal_approx(value(key), default_of(key))
            lines.append("%s %s%s" % [item[1], shown(item), "（変更）" if changed else ""])
    var moved := _by_move.filter(func(item: Array) -> bool: return not is_equal_approx(value(item[0]), default_of(item[0])))
    if not _by_move.is_empty():
        lines.append("【技ごと】" + ("" if not moved.is_empty() else "変更なし"))
    for item: Array in moved:
        lines.append("%s %s（変更）" % [item[1], shown(item)])
    return "\n".join(lines)
