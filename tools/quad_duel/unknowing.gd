extends RefCounted
## 仕組みを知らない役。技の名前、当たる時刻、隙の長さ、正しい避け方は使わない。見ているのは、相手との距離と、動き出した事、弾や武器がまだ動いている事だけ。
##  初見 動き出しに気づいて、横へ走る、横か後ろへステップ、盾、何もしない、をその場の気分で選ぶ。止まったら近づいて斬る
##  盾だけ 気づいたら盾を出すだけ / 回るだけ 近くを回り続けて、ずっと叩く
var who := ""
var w: Node
var d: Object
var _mark := -1
var _at := 0.0
var _slow := 0.5
var _plan := ""
var _when := 0.0
var _did := false
var _tap := 0.0


func setup(world: Node, _view: RefCounted, name: String) -> void: w = world; d = world._duel; who = name
func decide(p: RefCounted, _dt: float) -> bool:
	var out: Vector3 = (p.me() - p.boss()).normalized(); var side: Vector3 = Vector3.UP.cross(out) * p.circle
	if who == "回るだけ":
		if p.now >= _tap and p.gap() < 2.6: _tap = p.now + 0.30; p.tap()
		elif w.combat_state == 0: p.run(side + (-out * 0.8 if p.gap() > 1.6 else Vector3.ZERO))
		return true
	if d.phase == "attack" and d.attack_serial != _mark:
		_mark = d.attack_serial; _at = p.now; _did = false
		_slow = clampf(p.dice.randfn(0.5, 0.12), 0.25, 0.9); _when = p.dice.randf_range(0.1, 1.1)
		var roll: float = p.dice.randf(); _plan = "盾" if who == "盾だけ" else ("走る" if roll < 0.45 else ("ステップ" if roll < 0.75 else ("盾" if roll < 0.9 else "")))
		if p.dice.randf() < 0.3: p.circle *= -1.0
	var coming: bool = d.phase == "attack" and d.menacing() and p.now - _at > _slow
	if w.keyboard_guard_held and not (coming and _plan == "盾"): w.keyboard_guard_held = false; w._set_guard(false)
	if coming and _plan != "":
		if _plan == "盾": p.still(); w.keyboard_guard_held = true; return true
		if _plan == "走る": p.run(side + out * 0.3); return true
		if not _did and p.now - _at > _slow + _when: _did = true; p.step(out if p.dice.randf() < 0.5 else side); return true
		if not _did: p.run(side); return true
	if w.combat_state != 0 or p.gap() < 2.4:
		p.still()
		if p.now >= _tap: _tap = p.now + 0.24; p.tap()
	else: p.run(-out + side * 0.3)
	return true
