extends RefCounted
## ビットタラン戦の数値。戦闘中の「調整」(bittaran_tuning_panel.gd)で変えられる。
## on を切ると、この作り直しの前の数値と動きに戻る。ほかのボスには効かない。
## 初期値は、腕前ごとの勝率と時間の目標（上手い人95%・3分、慣れた人70%・6分、慣れていない人40%・8分）に
## 合わせてある。連打だけでは勝てない事も確かめてある。1つだけ変えると釣り合いが崩れる。
## 決め方と測った結果は、python3 tools/ledger.py search ビットタラン 初期値 で探せる。
const SELF := "res://scripts/bittaran_tuning.gd"
const SETTINGS := "user://bittaran_tuning.cfg"
static var on: bool = true
static var level: String = "normal"    # 今の戦いの難しさ。"normal" か "hard"
## 上から下までの数値はノーマルの初期値。ハードは、ここに書いた数値だけが違う。
const HARD := {"power": 2.0, "sera_hp": 600.0, "guard_cost": 0.5}
static var bool_swing_lock: bool = true # 振り抜いている間は回避で中断できない
static var bool_chain: bool = true      # 脚が壊れるほど続けて打つ
static var bool_sure_step: bool = true  # 攻撃が来ている間の払いは必ず回避になり、走る指で途中で切れない
static var bool_gun_alone: bool = true  # 背の砲を撃つ間は、脚の攻撃を新しく始めない
# --- 自機
static var sera_hp: float = 800.0       # 標準機の体力。ほかの機体は比で変わる
static var step_dist: float = 3.4       # 止まるまでの距離 m
static var step_speed: float = 18.0     # 踏み出しの速さ m/s
static var step_en: float = 30.0
static var en_rate: float = 20.0        # 毎秒の回復
static var en_pause: float = 0.6        # 使ってから回復が始まるまで
static var guard_cost: float = 0.6
static var guard_rate: float = 10.0
static var guard_pause: float = 1.0
static var leg_break: float = 4.0       # 空を切って開いた脚への部位破壊力
static var leg_damage: float = 2.0      # 空を切って開いた脚への本体ダメージ
# --- ビットタラン
static var boss_hp: float = 2800.0
static var leg_hp: float = 700.0        # 前脚。後脚はこの0.86倍
static var broken_rate: float = 0.60    # 壊れた脚を斬った時の本体ダメージ
static var break_burst: float = 200.0   # 脚が折れた時に本体へ入る損傷
static var open_rate: float = 1.6       # 4本とも壊した後の本体ダメージ
static var stagger: float = 360.0       # 怯むまでに要る量（3段で44）
static var head_rate: float = 2.5
static var power: float = 1.5           # 脚の攻撃の威力
static var beam: float = 0.3            # 背の砲の威力
static var gun_track: float = 0.30      # 砲が追う速さ（走りに対する割合）
static var read: float = 1.0            # 踏みつけと突きが走る先を読む強さ
static var kick_over: float = 4.0       # 弾きが狙いの先まで伸びる距離 m
static var kick_lunge: float = 1.2      # 弾きで車体が踏み込む距離 m
static var gap: float = 0.40            # 狙いを固定してから落とすまでに足す間
static var feint: float = 0.36          # 溜めを伸ばす最大の秒数
static var turn_loss: float = 0.20      # 脚が1本壊れるごとに、向き直りが鈍る割合
static var chain: float = 1.0           # 連携の出やすさ
static var tempo: float = 1.5           # 脚の攻撃の動き全体の速さ
static var strike: float = 1.4          # 狙いを固定してから振り終わるまでの速さ。tempo に掛ける
static var stride: float = 1.3         # 歩きと向き直りの速さ
static var stretch: float = 2.4         # 脚が伸びる長さ m。すねと足首側の2か所を合わせた値
# --- 見え方。強さには関わらない
static var zoom: float = 1.0            # 大きいほどカメラが寄る。1.0でボス全体が収まる距離

# --- ガード(試作)。どの瞬間に構えても効果は同じ。タイミングへの見返りは作らない
static var guard_hold: float = 0.16     # 指を止めてから構えるまで
static var guard_return: float = 34.0   # 走る指を、置いた所からこの距離まで戻して止めると構える。0で無し
static var guard_regen: float = 1.0     # 構えている間の盾の回復
static var guard_back: float = 0.0      # 割れた盾が、また構えられるようになる残り(0〜100)。0なら、割れてもすぐ構え直せる(前からの決まり)

## 調整の画面に出す順。[鍵, 名前, 最小, 最大, 刻み, 単位, 説明]
const ITEMS := [
    ["カメラ", [
        ["zoom", "カメラのズーム", 0.7, 2.0, 0.05, " 倍", "大きいほど寄る。1.0より上げると、ボスが画面からはみ出す"]]],
    ["ビットタランの速さと間合い", [
        ["tempo", "攻撃の動きの速さ", 0.6, 3.0, 0.05, " 倍", "振り上げから戻りまで全部。元は1.0"],
        ["strike", "振る瞬間の速さ", 0.6, 3.0, 0.05, " 倍", "狙いを決めた後だけ、上の速さにさらに掛ける"],
        ["stride", "歩きと向き直りの速さ", 0.6, 3.0, 0.05, " 倍", "元は1.0。背中を取られにくくなる"],
        ["stretch", "脚の伸び", 0.0, 3.2, 0.1, " m", "攻撃で脚が伸びる長さ。0で伸びない"]]],
    ["回避", [
        ["step_dist", "ステップの距離", 1.5, 5.5, 0.1, " m", "元は約5.4m、足元では約4.2m"],
        ["step_speed", "ステップの速さ", 10.0, 30.0, 1.0, " m/s", "元は15、足元では26"],
        ["step_en", "ステップのEN消費", 10.0, 50.0, 1.0, "", "元は15。ENは全部で100"],
        ["en_rate", "ENの回復", 8.0, 40.0, 1.0, "", "毎秒の量。元は24"]]],
    ["攻めと守り", [
        ["leg_break", "灯った脚への部位破壊力", 1.0, 4.0, 0.1, " 倍", "空を切らせて、橙色に灯った脚を斬った時"],
        ["leg_damage", "灯った脚への本体ダメージ", 1.0, 4.0, 0.1, " 倍", "同じく、ボスの体力を削る量"],
        ["guard_cost", "盾の消耗", 0.5, 3.0, 0.1, " 倍", "大きいほど、盾が早く割れる"],
        ["sera_hp", "セラの体力", 200.0, 800.0, 20.0, "", "標準機の値。元は320"]]],
    ["ビットタランの攻撃", [
        ["read", "踏みつけと突きの先読み", 0.0, 1.5, 0.1, "", "走る先をどれだけ読むか。0で今いる所を狙う"],
        ["kick_over", "弾きの伸び", 0.0, 4.0, 0.1, " m", "狙いの先まで突き抜ける距離"],
        ["gap", "合図から当たるまでの間", 0.0, 0.8, 0.02, " 秒", "元より足している時間。長いほど避けやすい"],
        ["feint", "溜めのずらし", 0.0, 0.9, 0.02, " 秒", "脚を壊すほど、よく溜めをずらす"],
        ["chain", "続けて打つ割合", 0.0, 1.4, 0.1, " 倍", "脚を壊した後の連携の出やすさ"],
        ["power", "脚の攻撃の威力", 0.4, 3.0, 0.1, " 倍", "元は1.0"],
        ["beam", "背中の砲の威力", 0.0, 2.0, 0.1, " 倍", "元は1.0"],
        ["gun_track", "砲が追う速さ", 0.2, 1.0, 0.05, " 倍", "セラの走りに対する割合"]]],
    ["ビットタランの耐久", [
        ["boss_hp", "ボスの体力", 800.0, 5000.0, 50.0, "", "元は2550"],
        ["leg_hp", "脚の耐久", 100.0, 900.0, 20.0, "", "前脚の値。元は720"],
        ["turn_loss", "脚を壊した時の鈍り", 0.0, 0.25, 0.01, "", "1本ごとに、向き直りがこの割合だけ遅くなる"],
        ["broken_rate", "壊れた脚へのダメージ", 0.1, 1.0, 0.05, " 倍", "本体へ通る割合。元は0.75"],
        ["break_burst", "脚が折れた時の損傷", 0.0, 400.0, 10.0, "", "1本壊すたびに、ボスの体力が減る量"],
        ["stagger", "怯むまでの量", 50.0, 400.0, 10.0, "", "3段斬りで44たまる。元は50"]]],
    ["ガード（試作）", [
        ["guard_hold", "構えるまでの時間", 0.08, 0.32, 0.02, " 秒", "指を止めてから。元は0.32"],
        ["guard_return", "走りから構える戻し幅", 0.0, 60.0, 2.0, "", "走る指を、置いた所の近くへ戻して止める。0で無し。元は0"],
        ["guard_regen", "構え中の盾の回復", 0.0, 1.0, 0.1, " 倍", "0で回復しない。試作の目安は0"]]],
]
static var _normal: Dictionary = {}   # ノーマルの初期値
static var _defaults: Dictionary = {} # 今の難しさの初期値
static var _picked: String = "?"      # 出撃ゲートで選んだ難しさ。"?" はまだ読んでいない
static var _zoom_key: String = "zoom" # ズームを保存する時の名前。場所ごとに初めの寄り方が違うので分ける


static func value(key: String) -> float:
    return float((load(SELF) as Object).get(key))


static func put(key: String, to: float) -> void:
    (load(SELF) as Object).set(key, to)


static func default_of(key: String) -> float:
    return float(_defaults.get(key, value(key)))


## 前に選んだ難しさ。まだ選んでいなければ空。
static func picked() -> String:
    if _picked == "?":
        var file := ConfigFile.new()
        _picked = str(file.get_value("battle", "level", "")) if file.load(SETTINGS) == OK else ""
    return _picked


## 出撃ゲートで難しさを選んだ時に呼ぶ。次の戦いの始めに効き、次に遊ぶ時まで覚えておく。
static func pick(to: String) -> void:
    _picked = to
    var file := ConfigFile.new()
    file.load(SETTINGS)
    file.set_value("battle", "level", to)
    file.save(SETTINGS)


## 戦闘の始めに一度呼ぶ。custom が false なら、選んだ難しさと保存した調整を使わず、ノーマルの初期値で戦う。
## place と place_zoom は、初めから寄って戦う場所(works_gate)用。ズームの保存も、その場所だけの名前になる。
static func begin(custom: bool, place: String = "", place_zoom: float = 1.0) -> void:
    if _normal.is_empty():
        for group in ITEMS:
            for item in group[1]:
                _normal[item[0]] = value(item[0])
    level = "hard" if custom and picked() == "hard" else "normal"
    _defaults = _normal.duplicate()
    if level == "hard":
        _defaults.merge(HARD, true)
    _zoom_key = "zoom" + ("_" + place if place != "" else "")
    if place != "":
        _defaults["zoom"] = place_zoom
    reset()
    guard_back = 0.0                   # 要るボスだけが、この後で入れる
    on = true
    var file := ConfigFile.new()
    if not custom or file.load(SETTINGS) != OK:
        return
    on = bool(file.get_value("battle", _own("on"), true))
    for group in ITEMS:
        for item in group[1]:
            if file.has_section_key(_own("values"), _saved_as(item[0])):
                put(item[0], clampf(float(file.get_value(_own("values"), _saved_as(item[0]))), item[2], item[3]))


## 保存する時の名前。ハードは別の名前で残すので、ノーマルの調整と混ざらない。
static func _own(key: String) -> String:
    return key + "_hard" if level == "hard" else key


static func _saved_as(key: String) -> String:
    return _zoom_key if key == "zoom" else key


static func level_name() -> String:
    return "ハード" if level == "hard" else "ノーマル"


static func reset() -> void:
    for key in _defaults:
        put(key, _defaults[key])


## 初期値から変えた物だけを残す。初期値を直した時に、触っていない数値へ新しい値が届く。
static func save() -> bool:
    var file := ConfigFile.new()
    file.load(SETTINGS) # 選んだ難しさと、もう片方の難しさの値を残す
    file.set_value("battle", _own("on"), on)
    var zooms := {}                    # ほかの場所で決めたズームは消さない
    if file.has_section(_own("values")):
        for key in file.get_section_keys(_own("values")):
            if key.begins_with("zoom") and key != _zoom_key:
                zooms[key] = file.get_value(_own("values"), key)
        file.erase_section(_own("values"))
    for key in zooms:
        file.set_value(_own("values"), key, zooms[key])
    for key in _defaults:
        if not is_equal_approx(value(key), _defaults[key]):
            file.set_value(_own("values"), _saved_as(key), value(key))
    return file.save(SETTINGS) == OK


static func shown(item: Array) -> String:
    var step: float = item[4]
    return ("%.2f" if step < 0.1 else ("%.1f" if step < 1.0 else "%.0f")) % value(item[0]) + str(item[5])


static func as_text(boss_name: String = "ビットタラン") -> String:
    var lines: Array[String] = [boss_name + "戦 " + (level_name() + " 調整した値" if on else "元の値")]
    for group in ITEMS:
        for item in group[1]:
            lines.append("%s %s%s" % [item[1], shown(item), "" if is_equal_approx(value(item[0]), default_of(item[0])) else "（変更）"])
    return "\n".join(lines)
