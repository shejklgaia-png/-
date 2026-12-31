extends RefCounted
## ダウンバーストの見方。来る当たりは downburst_moves.gd の alerts(構えと、見えている渦)だけを使う。避け方の約束はここに書く。
## 実際に避けられるかは、本物の当たり判定が決める。
var b: Node
var m: Object
const ANSWERS := {
	"slam": [{"act": "step", "lead": 0.40, "way": "off"}, {"act": "run", "lead": 0.85, "way": "off", "for": 0.9}],
	"sweep": [{"act": "run", "lead": 1.25, "way": "in", "for": 1.25}],
	"sweep_far": [{"act": "run", "lead": 1.0, "way": "out", "for": 1.2}, {"act": "step", "lead": 0.5, "way": "out"}],
	"shell": [{"act": "step", "lead": 0.22, "way": "side"}],
	"chase": [{"act": "run", "lead": 0.75, "way": "with", "for": 2.3}, {"act": "run", "lead": 0.55, "way": "with", "for": 2.2}],
	"pillar": [{"act": "step", "lead": 0.36, "way": "lane"}, {"act": "run", "lead": 0.80, "way": "lane", "for": 0.7}],
	"stomp": [{"act": "step", "lead": 0.26, "way": "off"}, {"act": "step", "lead": 0.22, "way": "out"}],
	"blow": [{"act": "step", "lead": 0.40, "way": "out"}, {"act": "run", "lead": 0.95, "way": "out", "for": 0.9}],
	"tail": [{"act": "step", "lead": 0.28, "way": "out"}, {"act": "run", "lead": 0.75, "way": "out", "for": 0.7}],
	"land": [{"act": "step", "lead": 0.42, "way": "off"}, {"act": "step", "lead": 0.36, "way": "off"}],
	"ring": [{"act": "run", "lead": 2.4, "way": "eye", "for": 2.6}, {"act": "run", "lead": 1.6, "way": "eye", "for": 1.8}],
	"whirl": [{"act": "step", "lead": 0.25, "way": "off"}, {"act": "run", "lead": 0.8, "way": "off", "for": 0.8}],
}
var _now := {}


func setup(world: Node) -> void:
	b = world
	m = b._moves


func _off(a: Dictionary) -> Vector3:
	var d: Vector3 = b.player.global_position - (a.at as Vector3)
	d.y = 0
	return d


## いちばん先に来て、自分に関わる当たり
func threat() -> Dictionary:
	_now = {}
	if m._over:
		return {}
	var me: Vector3 = b.player.global_position
	for a: Dictionary in m.alerts:
		if float(a.end) < 0.0:
			continue
		if a.kind == "stomp" and _off(a).length() > 3.4: continue
		if a.kind == "slam" and float(a.eta) < 0.5 and _off(a).length() > 3.9: continue
		if a.kind == "tail" and (m._gap(me) > 5.0 or absf(m._bearing(me)) < 40.0): continue
		if a.kind == "blow" and (m._gap(me) > 6.5 or absf(m._bearing(me)) > 75.0 and float(a.eta) < 0.45): continue
		if a.kind == "sweep" and m._gap(me) < 2.6: continue
		_now = a
		return {"key": a.key, "eta": a.eta, "chained": false, "answers": ANSWERS["sweep_far" if a.kind == "sweep" and m._gap(me) > 8.0 else a.kind], "guard": a.kind != "ring"}
	return {}


## 避ける先がもう十分なら、走るのをやめる向き(長さ0)を返す
func way(name: String) -> Vector3:
	if _now.is_empty():
		return Vector3.ZERO
	var d := _off(_now)
	match name:
		"off":
			return d.normalized() if d.length() > 0.15 else Vector3.RIGHT
		"against", "with":
			var w: Vector3 = _now.way
			return (-w if name == "against" else w).normalized() if w.length() > 0.1 else Vector3.RIGHT
		"eye":
			return -d.normalized() if d.length() > 0.5 else Vector3.ZERO
	return Vector3.ZERO


func opening() -> float:
	if b.stagger_remaining > 0.0 or b.part_break_remaining > 0.0:
		return maxf(maxf(b.stagger_remaining, b.part_break_remaining), 0.4)
	if not threat().is_empty():
		return 0.0
	return float(m.slack)


func reach() -> float: return 7.0
func hittable() -> bool: return not m.arriving() and float(m._actor.q.y) < 7.0
