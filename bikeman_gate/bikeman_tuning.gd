extends RefCounted
## バイシクルスター戦の数値。出撃ゲートでノーマルかハードを選ぶ(sera_gate_menu.gd の LEVELS)。
## 自機の回避・EN・盾の手触りは、ビットタラン戦と同じ物(bittaran_tuning.gd)を借りる。
const SETTINGS := "user://bikeman_tuning.cfg"
const NORMAL := {"sera_hp": 800.0, "guard_cost": 0.6, "guard_heavy": 2.0, "boss_hp": 1900.0, "power": 0.75, "rest": 1.0, "feint": 0.10, "tempo": 1.0}
const HARD := {"sera_hp": 600.0, "guard_cost": 0.8, "guard_heavy": 1.55, "boss_hp": 2100.0, "power": 0.92, "rest": 0.6, "feint": 0.20, "tempo": 1.08}
static var level := "normal"
static var force := ""             # 試行の道具だけが使う
static var sera_hp := 800.0
static var guard_cost := 0.6
static var guard_heavy := 2.0      # 重い一撃を盾で受けた時の、削られる倍率
static var guard_back := 40.0
static var guard_regen := 0.0
static var chase := true           # 盾が割れた所へ追撃する
static var chase_power := 1.3
static var mercy := 0.65           # 追撃が当たるのは、自機がまた動けるようになってから何秒後か
static var boss_hp := 1900.0
static var power := 0.75
static var rest := 1.0             # 技と技の間の長さ
static var feint := 0.10           # 溜めを伸ばす最大の秒数
static var tempo := 1.0
static var fury := 0.5             # 星を描き始める主翼(落ちた後は基部)の残りの割合
static var fury_tempo := 1.05
static var fury_rest := 0.85
static var shut := 0.75            # 隙でない時に斬った時の倍率
static var bare := 1.5             # 隙の間に斬った時の倍率
static var stuck := 1.3            # 主翼が床から抜けない間と、落ちて動けない間に斬った時に、さらに掛かる倍率
static var leg_hp := 1000.0        # 主翼の耐久。全体の体力のうち、この分を削ると主翼が壊れる。残りが基部の耐久
static var down_time := 3.4        # 主翼が壊れて落ちた後、動けない秒
static var stop := 1.0             # 攻撃の終わりで止まっている長さ(全部の技)
static var low := 1.52             # 主翼が無くなった後の、車体の中心の高さ(m)
static var swing_wide := 345.0     # 横振りで基部が回る角度(度)
static var slam_far := 2.95        # 縦振りで、手をついた所から基部が落ちる所まで(m)
static var lag := 1.0              # 基部が上体から遅れて付いてくる量
# 技ごとの倍率。数字は技の番号(bikeman_moves.gd の NAMES)。wind 溜め、pace 速さ、gap 隙、hurt 威力、reach 届く距離、odds 出やすさ
static var wind_1 := 1.0
static var pace_1 := 1.0
static var gap_1 := 1.0
static var stop_1 := 1.0
static var hurt_1 := 1.0
static var reach_1 := 1.0
static var odds_1 := 1.0
static var wind_2 := 1.0
static var pace_2 := 1.0
static var gap_2 := 1.0
static var stop_2 := 1.0
static var hurt_2 := 1.0
static var reach_2 := 1.0
static var odds_2 := 1.0
static var wind_3 := 1.0
static var pace_3 := 1.0
static var gap_3 := 1.0
static var stop_3 := 1.0
static var hurt_3 := 1.0
static var reach_3 := 1.0
static var odds_3 := 1.0
static var wind_4 := 1.0
static var pace_4 := 1.0
static var gap_4 := 1.0
static var stop_4 := 1.0
static var hurt_4 := 1.0
static var reach_4 := 1.0
static var odds_4 := 1.0
static var wind_5 := 1.0
static var pace_5 := 1.0
static var gap_5 := 1.0
static var stop_5 := 1.0
static var hurt_5 := 1.0
static var reach_5 := 1.0
static var odds_5 := 1.0
static var wind_6 := 1.0
static var pace_6 := 1.0
static var gap_6 := 1.0
static var stop_6 := 1.0
static var hurt_6 := 1.0
static var reach_6 := 1.0
static var odds_6 := 1.0
static var wind_7 := 1.0
static var pace_7 := 1.0
static var gap_7 := 1.0
static var stop_7 := 1.0
static var hurt_7 := 1.0
static var reach_7 := 1.0
static var odds_7 := 1.0
static var wind_8 := 1.0
static var pace_8 := 1.0
static var gap_8 := 1.0
static var stop_8 := 1.0
static var hurt_8 := 1.0
static var reach_8 := 1.0
static var odds_8 := 1.0
static var wind_9 := 1.0
static var pace_9 := 1.0
static var gap_9 := 1.0
static var stop_9 := 1.0
static var hurt_9 := 1.0
static var reach_9 := 1.0
static var odds_9 := 1.0
static var wind_10 := 1.0
static var pace_10 := 1.0
static var gap_10 := 1.0
static var stop_10 := 1.0
static var hurt_10 := 1.0
static var reach_10 := 1.0
static var odds_10 := 1.0
static var wind_11 := 1.0
static var pace_11 := 1.0
static var gap_11 := 1.0
static var stop_11 := 1.0
static var hurt_11 := 1.0
static var reach_11 := 1.0
static var odds_11 := 1.0
static var wind_12 := 1.0
static var pace_12 := 1.0
static var gap_12 := 1.0
static var stop_12 := 1.0
static var hurt_12 := 1.0
static var reach_12 := 1.0
static var odds_12 := 1.0
static var wind_13 := 1.0
static var pace_13 := 1.0
static var gap_13 := 1.0
static var stop_13 := 1.0
static var hurt_13 := 1.0
static var reach_13 := 1.0
static var odds_13 := 1.0
static var wind_14 := 1.0
static var pace_14 := 1.0
static var gap_14 := 1.0
static var stop_14 := 1.0
static var hurt_14 := 1.0
static var reach_14 := 1.0
static var odds_14 := 1.0
static var wind_15 := 1.0
static var pace_15 := 1.0
static var gap_15 := 1.0
static var stop_15 := 1.0
static var hurt_15 := 1.0
static var reach_15 := 1.0
static var odds_15 := 1.0

## 「調整」画面に出す項目 [鍵, 表示, 下限, 上限, 刻み, 単位, 説明]。ここの値は、動かした瞬間から戦闘に効く(体力と耐久は、最初からの時)
const ITEMS := [["主翼と基部", [
	["leg_hp", "主翼の耐久", 100, 4000, 10, "", "全体の体力のうち、主翼の分。残りが基部の耐久"],
	["down_time", "落ちた後の隙", 1.0, 8.0, 0.1, " 秒", "主翼が壊れて落ちてから、動き出すまで"],
	["stop", "終わりの停止の長さ", 0.1, 3.0, 0.05, " 倍", "全部の技の、振り抜いた後に止まる間。技ごとにも変えられる"],
	["low", "主翼が無い時の高さ", 1.4, 3.0, 0.02, " m", "床から車体の中心まで。1.40で底が床に付く"],
	["swing_wide", "横振りの大きさ", 200, 520, 5, " 度", "基部が腕を軸に回る角度"],
	["slam_far", "縦振りの大きさ", 2.4, 3.3, 0.05, " m", "手をついた所から、基部が落ちる所まで"],
	["lag", "基部の遅れ", 0, 2, 0.05, " 倍", "振る時に、基部が上体から遅れて付いてくる量"],
	["stuck", "抜けない時のダメージ", 1, 3, 0.05, " 倍", "刺さって抜けない間と、落ちた後に斬った時の追加の倍率"],
	["bare", "隙のダメージ", 1, 3, 0.05, " 倍", "技の後の隙に斬った時"],
	["shut", "隙でない時のダメージ", 0.1, 1.5, 0.05, " 倍", "隙でない時に斬った時"],
]]]
const MOVES := {1: "突き下ろし", 2: "槍突き", 3: "薙ぎ", 4: "独楽", 5: "踵落とし", 6: "宙返り蹴り", 7: "彗星突き", 8: "爪の連打", 9: "星",
	10: "横振り", 11: "縦振り", 12: "横から縦", 13: "連続縦振り", 14: "跳ね落ち", 15: "振り出し"}
## 技を1つ選んだ時に出す項目。鍵の後ろに技の番号を付ける
const MOVE_ITEMS := [
	["wind", "溜めの長さ", 0.5, 2.5, 0.05, " 倍", "動き出しから、振り始めるまで"],
	["pace", "振りの速さ", 0.5, 1.8, 0.05, " 倍", "振り始めてから、隙に入るまで"],
	["gap", "隙の長さ", 0.3, 3.0, 0.05, " 倍", "振り終わってから、次に動くまで"],
	["stop", "終わりの停止の長さ", 0.1, 3.0, 0.05, " 倍", "振り抜いた形で、ぴたりと止まっている間"],
	["hurt", "威力", 0, 4, 0.05, " 倍", "この技だけのダメージ"],
	["reach", "届く距離", 0.5, 1.8, 0.05, " 倍", "踏み込みの長さと、床を打つ範囲"],
	["odds", "出やすさ", 0, 5, 0.1, " 倍", "0でこの技を出さない"],
]
## 戦っている途中でも、すぐ効かせない鍵
const LATER := ["boss_hp", "leg_hp", "sera_hp"]
static var _picked := "?"


static func move(key: String, n: int) -> float:
	return float(_self().get("%s_%d" % [key, n])) if n > 0 else 1.0


static func _self() -> GDScript:
	return load("res://bikeman_gate/bikeman_tuning.gd")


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
	var me: Object = load("res://bikeman_gate/bikeman_tuning.gd")
	for key: String in values:
		me.set(key, values[key])
