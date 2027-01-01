extends RefCounted
## キラービー戦の数値。出撃ゲートでノーマルかハードを選ぶ(sera_gate_menu.gd の LEVELS)。
## 自機の回避・EN・盾の手触りは、ビットタラン戦と同じ物(bittaran_tuning.gd)を借りる。
const SETTINGS := "user://gheli_tuning.cfg"
const NORMAL := {"sera_hp": 800.0, "guard_cost": 0.6, "guard_heavy": 2.0, "boss_hp": 1900.0, "power": 1.0, "rest": 1.0, "feint": 0.10, "tempo": 1.0}
const HARD := {"sera_hp": 600.0, "guard_cost": 0.8, "guard_heavy": 1.55, "boss_hp": 2100.0, "power": 1.25, "rest": 0.6, "feint": 0.20, "tempo": 1.08}
static var level := "normal"
static var force := ""             # 試行の道具だけが使う
static var sera_hp := 800.0
static var guard_cost := 0.6
static var guard_heavy := 2.0      # 重い一撃を盾で受けた時の、削られる倍率
static var guard_back := 40.0
static var guard_regen := 0.0
static var boss_hp := 1900.0
static var power := 1.0
static var rest := 1.0             # 技と技の間の長さ
static var feint := 0.10           # 溜めを伸ばす最大の秒数
static var tempo := 1.0
static var fury := 0.5             # 大掃射を始める体力の割合
static var fury_tempo := 1.05
static var fury_rest := 0.85
static var heat_full := 3          # 銃の技を何回で焼き切るか
static var shut := 0.75            # 隙でない時に斬った時の倍率
static var bare := 1.5             # 隙の間に斬った時の倍率
static var burnt := 1.35           # 焼き切れて座り込んだ所を斬った時に、さらに掛かる倍率
static var gun_hp := 150.0         # ガトリング砲1門の耐久
static var stray := 0.4            # 壊れた砲の弾のうち、逸れて当たらない弾の割合
static var soak := 0.13            # 弾の線を、続けて何秒浴びたら当たりになるか。速く横切れば当たらない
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
	var me: Object = load("res://gheli_gate/gheli_tuning.gd")
	for key: String in values:
		me.set(key, values[key])
