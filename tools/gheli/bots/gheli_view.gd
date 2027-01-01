extends RefCounted
## キラービーの見方。来る当たりは gheli_moves.gd の alerts だけを使う。避け方の約束はここに書く。
## 実際に避けられるかは、本物の当たり判定が決める。
var b: Node
var m: Object
const ANSWERS := {
	"sweep": [{"act": "step", "lead": 0.22, "way": "against"}],
	"great": [{"act": "step", "lead": 0.22, "way": "against"}],
	"pincer": [{"act": "run", "lead": 1.15, "way": "in", "for": 2.2}, {"act": "step", "lead": 0.22, "way": "against"}],
	"arc": [{"act": "step", "lead": 0.22, "way": "against"}],
	"cut": [{"act": "step", "lead": 0.36, "way": "off"}],
	"pass": [{"act": "step", "lead": 0.30, "way": "side"}, {"act": "run", "lead": 0.55, "way": "side", "for": 0.9}],
	"rotor": [{"act": "step", "lead": 0.36, "way": "out"}, {"act": "step", "lead": 0.34, "way": "side"}],
	"tail": [{"act": "step", "lead": 0.34, "way": "out"}, {"act": "run", "lead": 0.8, "way": "out", "for": 0.8}],
	"drop": [{"act": "step", "lead": 0.36, "way": "off"}],
	"sting": [{"act": "step", "lead": 0.26, "way": "side"}],
}
var _now := {}


func setup(world: Node) -> void:
	b = world
	m = b._moves


func threat() -> Dictionary:
	_now = {}
	for a: Dictionary in m.alerts:
		if a.kind == "rotor" and m._gap(b.player.global_position) > 4.0: continue
		if a.kind == "tail" and m._gap(b.player.global_position) > 3.2: continue
		if a.kind == "sting" and m._gap(b.player.global_position) > 7.5: continue
		if a.kind in ["sweep", "great", "pincer", "arc"] and float(a.eta) > 5.0: continue
		_now = a
		return {"key": a.key, "eta": a.eta, "chained": a.kind in ["sweep", "great", "pincer", "arc"] and not m._stream.is_empty(), "answers": ANSWERS[a.kind], "guard": true}
	return {}


func way(name: String) -> Vector3:
	if _now.is_empty():
		return Vector3.ZERO
	var d: Vector3 = b.player.global_position - (_now.at as Vector3)
	d.y = 0
	match name:
		"off":
			return d.normalized() if d.length() > 0.15 else Vector3.RIGHT
		"against":
			var w: Vector3 = _now.way
			return -w.normalized() if w.length() > 0.1 else Vector3.RIGHT
	return Vector3.ZERO


func opening() -> float:
	if b.stagger_remaining > 0.0 or b.part_break_remaining > 0.0:
		return maxf(maxf(b.stagger_remaining, b.part_break_remaining), 0.4)
	if not threat().is_empty():
		return 0.0
	return float(m.slack)


func reach() -> float: return 7.0
func hittable() -> bool: return not m.arriving() and m.height() < 4.4
func gap() -> float: return m._gap(b.player.global_position)
