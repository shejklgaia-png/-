extends RefCounted
## クアッド2機の戦闘の数値。まだ試行で合わせていない、設計の値(技の威力と隙は quad_grey.gd、quad_green.gd の表)。
## 自機の回避・EN・盾の手触りは、ビットタラン戦と同じ物(bittaran_tuning.gd)を借りる。
const SHEETS := {
	"QUAD": {"boss_hp": 1900.0, "sera_hp": 800.0, "power": 1.5, "guard_cost": 0.5, "guard_heavy": 2.0, "rest": 1.0},
	"QUAD_TYPE2": {"boss_hp": 1700.0, "sera_hp": 800.0, "power": 1.5, "guard_cost": 0.5, "guard_heavy": 2.0, "rest": 1.0},
}
## 体力がこの割合を切ると、後半だけの技が混ざる
const LATE := 0.5
