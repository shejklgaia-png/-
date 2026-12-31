extends RefCounted
## ドレッドノート戦の数値。出撃ゲートでノーマルかハードを選ぶ(sera_gate_menu.gd の LEVELS)。
## 値は、腕前を固定した仮想プレイヤー(tools/battle_bots/players.gd)の勝率と時間の目標に合わせて決める。1つだけ変えると釣り合いが崩れる。
## 自機の回避・EN・盾の手触りは、ビットタラン戦と同じ物(bittaran_tuning.gd)を借りる。
const SETTINGS := "user://renso_tuning.cfg"
const NORMAL := {"sera_hp": 800.0, "guard_cost": 0.6, "guard_heavy": 2.0, "boss_hp": 2000.0, "power": 1.35, "rest": 1.0, "feint": 0.12, "tempo": 1.0, "turn": 1.0, "aim": 1.0, "follow": false, "foresee": 0.0}
const HARD := {"sera_hp": 600.0, "guard_cost": 0.6, "guard_heavy": 2.1, "boss_hp": 2200.0, "power": 1.54, "rest": 0.95, "feint": 0.24, "tempo": 1.09, "turn": 1.15, "aim": 1.4, "follow": true, "foresee": 1.0}
static var level := "normal"
static var force := ""             # 試行の道具だけが使う。入っていれば、選んだ難しさより先に効く
static var sera_hp := 800.0        # 標準機(320)の体力。ほかの機体は比で変わる
static var guard_cost := 0.6
static var guard_heavy := 2.0     # 重い一撃を盾で受けた時の、削られる倍率
static var guard_back := 40.0      # 割れた盾が、また構えられるようになる残り
static var guard_regen := 0.0      # 構えている間の盾の回復
static var chase := true           # 盾が割れた所へ追撃する
static var chase_power := 1.3    # 追撃の威力の倍率
static var mercy := 0.65           # 追撃が当たるのは、自機がまた動けるようになってから何秒後か
static var boss_hp := 2600.0
static var spade_hp := 340.0       # 鋤1本の耐久
static var spade_burst := 220.0    # 鋤が折れた時に本体へ入る損傷
static var leg_hp := 280.0         # 前脚1本の耐久
static var leg_burst := 140.0      # 前脚が壊れた時に本体へ入る損傷。鋤より軽い。得は、膝をつく隙と、その後の崩れ
static var power := 2.1            # 攻撃の威力
static var rest := 1.0             # 技と技の間の長さ
static var feint := 0.12           # 溜めを伸ばす最大の秒数
static var tempo := 1.0            # 技の速さ
static var turn := 1.0             # 向き直りの速さ。歩いている間も、技の出だしも
static var aim := 1.0              # 砲が相手へ合う速さと、相手の走りを読む速さ
static var follow := false         # 溜めを伸ばして待つ間も、砲で相手を追い続ける
static var foresee := 0.0          # 同じ向きに回り続ける相手へ、撃つ瞬間に居る所まで体ごと先に向く割合
static var fury := 0.5             # 全機展開する体力の割合
static var fury_tempo := 1.06
static var fury_rest := 0.8
static var thin := 1.25            # 子機が出払った側がある間、本体が受ける損傷の倍率
static var rear := 1.25           # 後ろ(放熱板の側)から斬った時の倍率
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
	var me: Object = load("res://renso_gate/renso_tuning.gd")
	for key: String in values:
		me.set(key, values[key])
