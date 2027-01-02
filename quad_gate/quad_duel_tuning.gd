extends RefCounted
## クアッド2機の戦闘の数値。難しさはノーマルとハード(技の形、合図、隙は同じ。技の表は quad_grey.gd、quad_green.gd)。
## 値は、腕前を固定した仮想プレイヤー(tools/quad_duel/trial.py)の勝率に合わせて決める。
## 自機の回避・EN・盾の手触りは、ビットタラン戦と同じ物(bittaran_tuning.gd)を借りる。
## rest 技と技の間の倍率 / recover 隙から立ち直る速さ
const SETTINGS := "user://quad_duel_tuning.cfg"
const SHEETS := {
	"QUAD": {
		"normal": {"boss_hp": 1900.0, "sera_hp": 800.0, "power": 1.6, "guard_cost": 0.8, "guard_heavy": 1.9, "rest": 0.8, "recover": 1.0},
		"hard": {"boss_hp": 1900.0, "sera_hp": 600.0, "power": 2.5, "guard_cost": 0.8, "guard_heavy": 2.0, "rest": 0.4, "recover": 1.3}},
	"QUAD_TYPE2": {
		"normal": {"boss_hp": 1700.0, "sera_hp": 800.0, "power": 1.75, "guard_cost": 1.1, "guard_heavy": 1.9, "rest": 1.0, "recover": 1.0},
		"hard": {"boss_hp": 1700.0, "sera_hp": 600.0, "power": 1.9, "guard_cost": 1.1, "guard_heavy": 2.0, "rest": 0.9, "recover": 1.0}},
}
## 部位の丈夫さの倍率(元の値は砲塔180、脚100)。緑は主砲が序盤で壊れて砲の技が消えるので、2倍
const STURDY := {"QUAD_TYPE2": {"head": 2.0}}
## 体力がこの割合を切ると、後半だけの技が混ざる
const LATE := 0.5
static var force := ""             # 試行の道具だけが使う。入っていれば、選んだ難しさより先に効く
static var put := {}               # 試行の道具だけが使う。試しに変える数字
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


static func sheet(type: String) -> Dictionary:
	var level := force if force != "" else ("hard" if picked() == "hard" else "normal")
	var values: Dictionary = (SHEETS[type][level] as Dictionary).duplicate()
	values.merge(put, true)
	return values
