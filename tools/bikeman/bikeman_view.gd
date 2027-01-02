extends RefCounted
## バイシクルスターの見方(仮想プレイヤー用)。来る当たりは bikeman_moves.gd の alerts だけを使う。避け方の約束はここに書く。
## 向きの名前は、共通の仮想プレイヤーが見方へ聞いてくる off / cross / against だけを使う(ほかの名前だと横へ動く)。cross は軸の手の方、against は線から外れる方。
## 実際に避けられるかは、本物の当たり判定が決める。
var b: Node
var m: Object
const ANSWERS := {
	"pass": [{"act": "step", "lead": 0.26, "way": "out"}, {"act": "step", "lead": 0.24, "way": "side"}],
	"cut": [{"act": "step", "lead": 0.26, "way": "out"}, {"act": "step", "lead": 0.26, "way": "side"}],
	"press": [{"act": "step", "lead": 0.30, "way": "side"}],
	"drop": [{"act": "step", "lead": 0.30, "way": "off"}],
	"lance": [{"act": "step", "lead": 0.26, "way": "side"}],
	"sweep": [{"act": "step", "lead": 0.30, "way": "out"}, {"act": "run", "lead": 0.9, "way": "out", "for": 0.9}],
	"spin": [{"act": "run", "lead": 1.2, "way": "out", "for": 2.4}, {"act": "step", "lead": 0.30, "way": "out"}],
	"heel": [{"act": "step", "lead": 0.32, "way": "side"}],
	"flip": [{"act": "step", "lead": 0.28, "way": "side"}, {"act": "step", "lead": 0.30, "way": "out"}],
	"comet": [{"act": "step", "lead": 0.30, "way": "side"}],
	"claw": [{"act": "step", "lead": 0.26, "way": "out"}, {"act": "step", "lead": 0.26, "way": "side"}],
	"star": [{"act": "step", "lead": 0.28, "way": "against"}, {"act": "run", "lead": 0.8, "way": "against", "for": 0.7}],
	"swing": [{"act": "step", "lead": 0.36, "way": "off"}, {"act": "run", "lead": 1.1, "way": "off", "for": 1.4}],
	"inside": [{"act": "step", "lead": 0.36, "way": "cross"}, {"act": "run", "lead": 0.8, "way": "cross", "for": 0.9}],
	"slam": [{"act": "step", "lead": 0.34, "way": "side"}],
	"land": [{"act": "step", "lead": 0.34, "way": "out"}, {"act": "run", "lead": 0.9, "way": "out", "for": 0.9}],
	"ram": [{"act": "step", "lead": 0.30, "way": "side"}],
}
## この間合いより遠ければ、避けなくてよい
const FAR := {"pass": 7.0, "cut": 6.0, "sweep": 5.0, "flip": 4.6, "claw": 4.4, "land": 3.0, "swing": 6.6, "spin": 6.0}
var _now := {}


func setup(world: Node) -> void:
	b = world
	m = b._moves


func threat() -> Dictionary:
	_now = {}
	for a: Dictionary in m.alerts:
		if FAR.has(a.kind) and m._gap(b.player.global_position) > FAR[a.kind]: continue
		_now = a
		return {"key": a.key, "eta": a.eta, "chained": a.kind in ["spin", "star"], "answers": ANSWERS["inside" if a.kind == "swing" and _from(a.at) < 3.4 else a.kind], "guard": true}
	return {}


func _from(at: Vector3) -> float:
	return Vector2(b.player.global_position.x - at.x, b.player.global_position.z - at.z).length()


func way(name: String) -> Vector3:
	if _now.is_empty():
		return Vector3.ZERO
	var d: Vector3 = b.player.global_position - (_now.at as Vector3)
	d.y = 0
	match name:
		"off":
			return d.normalized() if d.length() > 0.15 else Vector3.RIGHT
		"cross":                                  # 軸の手のそばは、基部が頭の上も足元も通らない
			return -d.normalized() if d.length() > 0.5 else Vector3.ZERO
		"against":
			var w: Vector3 = _now.way
			var out := d - w * d.dot(w)
			return out.normalized() if out.length() > 0.05 else w.cross(Vector3.UP)
	return Vector3.ZERO


func opening() -> float:
	if b.stagger_remaining > 0.0 or b.part_break_remaining > 0.0:
		return maxf(maxf(b.stagger_remaining, b.part_break_remaining), 0.4)
	if not threat().is_empty():
		return 0.0
	return float(m.slack)


func reach() -> float: return 7.0
func hittable() -> bool: return not m.arriving() and m.solid or m.slack > 0.0
func gap() -> float: return b._floor_gap() - b._sword_reach()
