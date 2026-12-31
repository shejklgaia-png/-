extends RefCounted
## クアッド・アウトリガー戦の数値。出撃ゲートでノーマルかハードを選ぶ(sera_gate_menu.gd の LEVELS)。
## 値は、腕前を固定した仮想プレイヤー(tools/quadtwin/bots/players.gd)の勝率と時間の目標に合わせて決める。1つだけ変えると釣り合いが崩れる。
## 自機の回避・EN・盾の手触りは、ビットタラン戦と同じ物(bittaran_tuning.gd)を借りる。
const SETTINGS := "user://quadtwin_tuning.cfg"
const NORMAL := {"sera_hp": 800.0, "guard_cost": 0.45, "guard_heavy": 1.7, "boss_hp": 2000.0, "power": 1.65, "rest": 1.0, "feint": 0.12, "tempo": 1.0}
const HARD := {"sera_hp": 600.0, "guard_cost": 0.5, "guard_heavy": 2.4, "boss_hp": 1950.0, "power": 1.56, "rest": 0.9, "feint": 0.26, "tempo": 1.06}
static var level := "normal"
static var force := ""             # 試行の道具だけが使う。入っていれば、選んだ難しさより先に効く
static var sera_hp := 800.0        # 標準機(320)の体力。ほかの機体は比で変わる
static var guard_cost := 0.6
static var guard_heavy := 2.0     # 重い一撃を盾で受けた時の、削られる倍率
static var guard_back := 40.0      # 割れた盾が、また構えられるようになる残り
static var guard_regen := 0.0      # 構えている間の盾の回復
static var chase := true           # 盾が割れた所へ追撃する
static var spill := false     # 割れた時、受け切れなかった威力も体に入る(v930の決まり)。追撃と二重になるので切った
static var chase_power := 1.3    # 追撃の威力の倍率
static var mercy := 0.65           # 追撃が当たるのは、自機がまた動けるようになってから何秒後か
static var boss_hp := 2000.0
static var track_hp := 340.0       # 履帯1本の耐久
static var track_burst := 110.0    # 履帯が切れた時に本体へ入る損傷
static var power := 1.5            # 攻撃の威力
static var rest := 1.0             # 技と技の間の長さ
static var feint := 0.12           # 溜めを伸ばす最大の秒数
static var tempo := 1.0            # 技の速さ
static var fury := 0.5             # 跳び杭を使い始める体力の割合
static var fury_tempo := 1.06
static var fury_rest := 0.8
static var patience := 3.2         # 貼り付かれて、はがす技を出すまでの秒(技の間も数える)
static var follow := 0.65          # 離れて止まった後、続けて杭撃ちを出す割合
static var armour := 0.7           # 転がっている車輪を斬った時の倍率
static var axle := 1.25            # 立っている時に、横の車軸を斬った時の倍率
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
	var me: Object = load("res://quadtwin_gate/quadtwin_tuning.gd")
	for key: String in values:
		me.set(key, values[key])
