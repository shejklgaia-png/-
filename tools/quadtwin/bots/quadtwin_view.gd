extends RefCounted
## クアッド・アウトリガーの見方。来る当たりは quadtwin_moves.gd の alerts(構えと、見えている弾)だけを使う。避け方の約束はここに書く。
## 実際に避けられるかは、本物の当たり判定が決める。
var b: Node
var m: Object
const ANSWERS := {
	"charge": [{"act": "step", "lead": 0.26, "way": "against"}, {"act": "run", "lead": 0.80, "way": "against", "for": 0.9}],   # 狙われた車輪の、外側へ
	"reverse": [{"act": "step", "lead": 0.26, "way": "against"}],
	"spin": [{"act": "step", "lead": 0.24, "way": "out"}, {"act": "run", "lead": 0.60, "way": "out", "for": 0.9}],
	"strafe": [{"act": "step", "lead": 0.24, "way": "against"}],
	"shell": [{"act": "step", "lead": 0.24, "way": "side"}],
	"stomp": [{"act": "step", "lead": 0.22, "way": "off"}, {"act": "step", "lead": 0.20, "way": "side"}],
	"pile": [{"act": "step", "lead": 0.22, "way": "off"}],
	"lob": [{"act": "step", "lead": 0.20, "way": "side"}, {"act": "run", "lead": 0.60, "way": "off", "for": 0.6}],
	"blast": [{"act": "step", "lead": 0.24, "way": "off"}, {"act": "step", "lead": 0.24, "way": "side"}, {"act": "run", "lead": 0.70, "way": "off", "for": 0.7}],   # 砲口の先の床から外れる
	"leap": [{"act": "run", "lead": 1.40, "way": "off", "for": 1.4}],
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
		if a.kind == "spin" and Vector2(me.x - b.target.global_position.x, me.z - b.target.global_position.z).length() > 7.5: continue
		if a.kind == "leap" and Vector2(me.x - a.at.x, me.z - a.at.z).length() > 6.5: continue
		if a.kind == "blast" and Vector2(me.x - a.at.x, me.z - a.at.z).length() > 3.6: continue
		if a.kind in ["stomp", "pile"] and m._gap(me) > 5.0: continue
		_now = a
		return {"key": a.key, "eta": a.eta, "chained": a.kind in ["pile"], "answers": ANSWERS[a.kind], "guard": true}
	return {}

## 名前のついた向き
func way(name: String) -> Vector3:
	if name == "against": return (_now.way as Vector3).normalized() if _now.get("way") is Vector3 else Vector3.RIGHT
	if name == "off" and _now.has("at"):
		var from: Vector3 = _now.at if _now.kind in ["lob", "pile", "leap", "blast"] else b.target.global_position
		var d: Vector3 = b.player.global_position - from; d.y = 0
		return d.normalized() if d.length() > 0.05 else Vector3.RIGHT
	return Vector3.ZERO

## 今の隙の残り。体の周りで斬れる時だけ
func opening() -> float:
	if b.stagger_remaining > 0.0 or b.part_break_remaining > 0.0: return maxf(maxf(b.stagger_remaining, b.part_break_remaining), 0.4)
	if not threat().is_empty(): return 0.0
	return float(m.slack)
func reach() -> float: return 7.0
func hittable() -> bool: return not m.arriving() and m.phase != "wait"
