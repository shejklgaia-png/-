extends RefCounted
## クアッド2機の見方。避け方を知っている役(初心者、中級、上級)だけが使う。初見、盾だけ、回るだけの役には渡さない。
## 実際に避けられるかは、本物の当たり判定が決める。 技: [[当たる時刻, 終わり, 届く間合い(中心から), [避け方…]]…]
const OUT := {"act": "step", "lead": 0.24, "way": "out"}
const SIDE := {"act": "step", "lead": 0.24, "way": "side"}
const RUN_OUT := {"act": "run", "lead": 0.75, "way": "out", "for": 0.9}
const RUN_SIDE := {"act": "run", "lead": 0.75, "way": "side", "for": 0.9}
const HITS := {
	"横殴り": [[1.30, 1.47, 7.5, [OUT, RUN_OUT]]], "叩きつけ": [[1.80, 1.98, 8.0, [OUT, SIDE, RUN_OUT, RUN_SIDE]]],
	"突き撃ち": [[1.26, 1.46, 11.5, [SIDE, OUT]], [1.90, 2.05, 7.5, [OUT]]], "挟み潰し": [[1.20, 1.34, 7.0, [OUT, RUN_OUT]]],
	"腹落とし": [[1.22, 1.42, 6.2, [OUT, RUN_OUT]]], "横滑り当て": [[1.25, 1.85, 16.0, [SIDE, RUN_SIDE]]],
	"地走り弾": [[2.0, 2.6, 30.0, [SIDE, RUN_SIDE]]], "顎機銃": [[0.85, 2.45, 22.0, [{"act": "run", "lead": 0.6, "way": "side", "for": 1.9}]]],
	"回し殴り": [[1.30, 1.47, 7.5, [OUT, RUN_OUT]], [2.34, 2.56, 8.5, [OUT]]],
	"挟み掃射": [[1.70, 2.65, 16.0, [{"act": "run", "lead": 0.9, "way": "in", "for": 1.5}, {"act": "run", "lead": 0.9, "way": "out", "for": 1.5}]]],
	"回り込み撃ち": [[0.92, 2.30, 15.0, [{"act": "run", "lead": 0.5, "way": "side", "for": 1.7}]]],
	"稲妻砲": [[1.10, 2.70, 20.0, [{"act": "run", "lead": 0.75, "way": "side", "for": 2.2}]]],
	"すれ違い払い": [[1.25, 1.70, 16.0, [SIDE, RUN_SIDE]]],
	"砲塔回し撃ち": [[1.55, 3.85, 9.0, [{"act": "run", "lead": 0.9, "way": "out", "for": 1.8}, {"act": "run", "lead": 0.9, "way": "in", "for": 1.0}]]],
	"三点砲": [[2.90, 3.05, 40.0, [SIDE]]], "突き放し": [[0.84, 0.98, 6.5, [OUT, SIDE]]], "排熱": [[1.17, 1.35, 6.2, [OUT, RUN_OUT]]],
	"過熱乱れ撃ち": [[0.90, 3.95, 24.0, [{"act": "run", "lead": 0.6, "way": "side", "for": 3.2}]]]}
var b: Node
var m: Object


func setup(world: Node) -> void: b = world; m = b._duel
func threat() -> Dictionary:
	if m._over or m.phase != "attack": return {}
	var gap: float = m._gap(b.player.global_position)
	for i in (HITS[m.id] as Array).size():
		var h: Array = HITS[m.id][i]
		if m.clip_time <= float(h[1]) and gap < float(h[2]):
			return {"key": "%d/%d" % [m.attack_serial, i], "eta": float(h[0]) - m.clip_time, "chained": i > 0, "answers": h[3], "guard": true}
	return {}
func way(_name: String) -> Vector3: return Vector3.RIGHT
func opening() -> float:
	if b.stagger_remaining > 0.0 or b.part_break_remaining > 0.0: return maxf(maxf(b.stagger_remaining, b.part_break_remaining), 0.4)
	return float(m.slack) if threat().is_empty() else 0.0
func reach() -> float: return 7.0
func hittable() -> bool: return m.phase != "wait"
