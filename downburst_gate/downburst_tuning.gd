extends RefCounted
## ダウンバースト戦の数値。出撃ゲートでノーマルかハードを選ぶ(sera_gate_menu.gd の LEVELS)。
## 値は、腕前を固定した仮想プレイヤーの勝率と時間の目標に合わせて決める。1つだけ変えると釣り合いが崩れる。
## 自機の回避・EN・盾の手触りは、ビットタラン戦と同じ物(bittaran_tuning.gd)を借りる。
const SETTINGS := "user://downburst_tuning.cfg"
const NORMAL := {"sera_hp": 800.0, "guard_cost": 0.6, "guard_heavy": 2.0, "boss_hp": 2000.0, "power": 1.55, "rest": 1.0, "feint": 0.10, "tempo": 1.0, "gait": 1.0, "lead": 0.0, "gale": 1.0}
const HARD := {"sera_hp": 600.0, "guard_cost": 0.8, "guard_heavy": 1.55, "boss_hp": 2100.0, "power": 1.62, "rest": 0.42, "feint": 0.20, "tempo": 1.09, "gait": 1.2, "lead": 0.30, "gale": 1.2}
static var level := "normal"
static var force := ""             # 試行の道具だけが使う。入っていれば、選んだ難しさより先に効く
static var sera_hp := 800.0        # 標準機(320)の体力。ほかの機体は比で変わる
static var guard_cost := 0.6
static var guard_heavy := 2.0      # 重い一撃を盾で受けた時の、削られる倍率
static var guard_back := 40.0      # 割れた盾が、また構えられるようになる残り
static var guard_regen := 0.0      # 構えている間の盾の回復
static var chase := true           # 盾が割れた所へ追撃する
static var chase_power := 1.3    # 追撃の威力の倍率
static var mercy := 0.65           # 追撃が当たるのは、自機がまた動けるようになってから何秒後か
static var boss_hp := 2000.0
static var nacelle_hp := 360.0     # 足元の送風機1基の耐久
static var nacelle_burst := 200.0  # 送風機が壊れた時に本体へ入る損傷
static var power := 1.55           # 攻撃の威力
static var rest := 1.0             # 技と技の間の長さ
static var feint := 0.10           # 溜めを伸ばす最大の秒数
static var tempo := 1.0            # 技の速さ
static var fury := 0.5             # 嵐を起こす体力の割合
static var fury_tempo := 1.05
static var fury_rest := 0.85
static var gale := 1.0             # 風の強さ。1 で毎秒 PULL / PUSH の速さ
# 自機の走りが毎秒4.06mから4.875mになった分(v954)。走っているだけでは避けられないように、ハードだけ合わせる
static var gait := 1.0             # 追う速さの倍率。ガトリングの着弾と横すべり、待機の向き直り、逃げる相手の追跡、踏みつけの寄り、渦を立てる所の遠さと寄り、跳び落ちの追い込み
static var lead := 0.0             # 落とす所を、走る先へ何秒分ずらすか。吹き下ろし、跳び落ち、噴流踏み、双柱滑走
static var shut := 0.7             # 隙でない時に斬った時の倍率
const PIERCE_BLADE := 0.85         # 大剣(GSA〜GSC)が、閉じた装甲へ通る倍率(ほかの武器は shut)。大剣の威力を上げたので 1.2 から下げた
const PIERCE_LANCE := 1.05         # 長槍が、閉じた装甲へ通る倍率
static var bare := 1.6             # 隙の間に斬った時の倍率
static var hub := 1.4              # 吹き切って下がった巨大送風機を斬った時の倍率
static var _picked := "?"


static func picked() -> String:
	if _picked == "?":
		var file := ConfigFile.new()
		_picked = str(file.get_value("battle", "level", "")) if file.load(SETTINGS) == OK else ""
	return _picked


static func pick(to: String) -> void:
	_picked = to
	var file := ConfigFile.new()
	file.load(SETTINGS)
	file.set_value("battle", "level", to)
	file.save(SETTINGS)


## 戦闘の始めに一度呼ぶ
static func begin() -> void:
	level = force if force != "" else ("hard" if picked() == "hard" else "normal")
	var values := NORMAL.duplicate()
	if level == "hard":
		values.merge(HARD, true)
	var me: Object = load("res://downburst_gate/downburst_tuning.gd")
	for key: String in values:
		me.set(key, values[key])
