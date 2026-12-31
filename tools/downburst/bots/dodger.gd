extends "res://tools/downburst/bots/pilot.gd"
## 技の見せ場のための指。来た技を、決めた避け方で避ける。隙には斬る。ほかの間は立って見る。
var answer := 0
var slash := true


func setup(world: Node, boss_view: RefCounted, who: String, how: String, seed_: int) -> void:
	super.setup(world, boss_view, who, how, seed_)
	skill = skill.duplicate()
	skill.react = 0.2
	circle = 1.0


func _decide(threat: Dictionary, _out: Vector3) -> Dictionary:
	var a: Dictionary = threat.answers[mini(answer, threat.answers.size() - 1)].duplicate()
	a["react"] = 0.2
	return a


func _fight(_threat: Dictionary, out: Vector3, _ahead: Vector3, _facing: float) -> void:
	if slash and view.opening() > 0.5 and gap() < 8.0 and view.hittable():
		if now >= _next_tap:
			_next_tap = now + 0.17
			tap()
	elif b.combat_state == 0:
		still()
