extends RefCounted
## ドレッドノートの見方。来る当たりは renso_moves.gd の alerts(構えと、見えている弾と子機)だけを使う。避け方の約束はここに書く。
## 実際に避けられるかは、本物の当たり判定が決める。
var b: Node
var m: Object
const S := {"act": "step", "lead": 0.22, "way": "side"}
const ANSWERS := {
	"shell": [{"act": "step", "lead": 0.24, "way": "side"}],
	"light": [{"act": "step", "lead": 0.20, "way": "side"}],
	"line": [{"act": "step", "lead": 0.24, "way": "side"}],
	"stomp": [{"act": "step", "lead": 0.22, "way": "out"}, {"act": "step", "lead": 0.12, "way": "side"}],
	"drop": [{"act": "step", "lead": 0.13, "way": "side"}, {"act": "step", "lead": 0.20, "way": "in"}],
	"sweep": [{"act": "step", "lead": 0.10, "way": "out"}],
	"strafe": [{"act": "step", "lead": 0.24, "way": "against"}, {"act": "run", "lead": 0.70, "way": "against", "for": 1.2}],
	"blast": [{"act": "step", "lead": 0.24, "way": "off"}],
	"ram": [{"act": "step", "lead": 0.26, "way": "side"}],
	"turn_ram": [{"act": "step", "lead": 0.30, "way": "out"}, {"act": "run", "lead": 0.75, "way": "out", "for": 0.8}],
	"tail": [{"act": "step", "lead": 0.14, "way": "out"}],
	"heat": [{"act": "step", "lead": 0.24, "way": "out"}],
	"lob": [{"act": "step", "lead": 0.20, "way": "side"}, {"act": "run", "lead": 0.60, "way": "off", "for": 0.6}],
	"shot": [{"act": "run", "lead": 0.34, "way": "cross", "for": 0.45}, {"act": "run", "lead": 0.30, "way": "cross", "for": 0.4}, {"act": "step", "lead": 0.12, "way": "cross"}],
	"comb": [{"act": "run", "lead": 0.36, "way": "slot", "for": 0.2}],
	"stab": [{"act": "run", "lead": 0.50, "way": "side", "for": 0.60}],
	"stab_read": [{"act": "step", "lead": 0.18, "way": "side"}],
}

func setup(world: Node) -> void:
	b = world; m = b._moves

var _now := {}
## いちばん先に来て、自分に関わる当たり
func threat() -> Dictionary:
	_now = {}
	if m._over: return {}
	var me: Vector3 = b.player.global_position
	for a: Dictionary in m.alerts:
		if float(a.end) < 0.0: continue
		if a.kind == "lob" and Vector2(me.x - a.at.x, me.z - a.at.z).length() > 2.9: continue
		if a.kind == "heat" and m._gap(me) > 2.6: continue
		_now = a
		return {"key": a.key, "eta": a.eta, "chained": a.kind in ["shot", "stab", "stab_read", "light"], "answers": ANSWERS[a.kind], "guard": true}
	return {}

## 名前のついた向き。櫛は光の隙間へ、曲射は落ちる所から離れる方へ
func way(name: String) -> Vector3:
	if name == "against": return (_now.way as Vector3).normalized() if _now.get("way") is Vector3 else Vector3.RIGHT
	if name == "slot": return _now.way if _now.get("way") is Vector3 else Vector3.ZERO
	if name == "cross":                       # 光の向きと直角へ
		var w: Vector3 = _now.way if _now.get("way") is Vector3 else Vector3.FORWARD
		w = Vector3.UP.cross(Vector3(w.x, 0, w.z)).normalized()
		return w if w.dot(b.player.velocity) >= 0.0 else -w
	if name == "off" and _now.has("at"):
		var d: Vector3 = b.player.global_position - _now.at; d.y = 0
		return d.normalized() if d.length() > 0.05 else Vector3.RIGHT
	return Vector3.ZERO

func opening() -> float:
	if b.stagger_remaining > 0.0 or b.part_break_remaining > 0.0: return maxf(maxf(b.stagger_remaining, b.part_break_remaining), 0.4)
	if not threat().is_empty(): return 0.0
	return float(m.slack)
func reach() -> float: return 7.0
func hittable() -> bool: return not m.arriving()
