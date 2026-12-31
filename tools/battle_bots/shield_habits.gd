extends RefCounted
## 盾の使い方だけが違う役。腕前(players.gd)はそのままで、run.py の --trick 名前 から使う。各ボスの tricks.gd の decide の最初に呼ぶ。
##  盾なし:   盾を一度も使わない
##  立て直し: ENが足りなくて避けられない時だけ盾で受け、攻撃が途切れたらすぐ下ろす。割れそうな盾(残り45未満)では受けない。EN が戻ったら避けに戻る
const NAMES := ["盾なし", "立て直し"]
static var _seen := {}


## [この役を扱うか, このコマのふだんの考えを飛ばすか]
static func decide(p: RefCounted, w: Node, view: RefCounted, name: String) -> Array:
	if not name in NAMES:
		return [false, false]
	if float(p.skill.guard) > 0.0:
		p.skill = p.skill.duplicate()
		p.skill.guard = 0.0
	if name == "盾なし":
		return [true, false]
	var t: Dictionary = view.threat()
	if t.is_empty():
		if w.guard_active and p.now - float(_seen.get("last", -9.0)) > 0.15:
			p._release_guard()
		return [true, w.guard_active]
	if _seen.get("key", "") != t.key or p.now < float(_seen.get("at", 0.0)):
		_seen = {"key": t.key, "at": p.now, "last": p.now}
	_seen["last"] = p.now
	if w.guard_active:
		p.guard(0.2)
		return [true, true]
	var short: bool = w.energy < w._step_energy_cost()
	if short and float(w.shield) >= 45.0 and w.get("shield_shattered") != true and w.combat_state == 0 and p.now - float(_seen.at) > float(p.skill.react) and float(t.eta) < 0.6:
		p.guard(0.2)
		return [true, true]
	return [true, false]
