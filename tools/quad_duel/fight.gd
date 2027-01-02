extends SceneTree
## 通しの確かめ。盾だけの人と、仕組みを知らずに横へ走るだけの人で、短く戦わせて記録する。勝率を決める試行ではない
## godot --headless --fixed-fps 60 -s res://tools/quad_duel/fight.gd -- scene 役(盾|走る|橙=走って、付いた橙の部位を自分で狙う) 種 上限秒
const Pilot := preload("res://tools/quadtwin/bots/pilot.gd")
var w: Node
var d: Object
var p: RefCounted
var seen := ""
var seen_at := 0.0

class View extends RefCounted:
	func threat() -> Dictionary: return {}
	func opening() -> float: return 0.0

func _initialize() -> void: _run.call_deferred()

func _play(role: String, t: float) -> void:
	var mark := "%s%d" % [d.id, d.counts.get(d.id, 0)] if d.phase == "attack" else ""
	if mark != seen: seen = mark; seen_at = t
	var coming: bool = mark != "" and d.menacing() and t - seen_at > 0.5
	var out: Vector3 = (p.me() - p.boss()).normalized()
	if coming and role == "盾": p.still(); w.keyboard_guard_held = true; return
	if w.keyboard_guard_held: w.keyboard_guard_held = false; w._set_guard(false)
	if coming: p.run(Vector3.UP.cross(out) * p.circle + out * 0.25); return
	if role == "橙" and not w._counter_ids.is_empty(): w.locked_target_part_id = w._counter_ids[0]
	if w.combat_state != 0 or p.gap() < 2.2:
		p.still()
		if t >= p._next_tap: p._next_tap = t + 0.22; p.tap()
	else: p.run(-out)

func _run() -> void:
	var a := OS.get_cmdline_user_args(); seed(int(a[2])); change_scene_to_file(a[0])
	for i in 1500:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	d = w._duel; d._rng.seed = int(a[2]); p = Pilot.new(); p.setup(w, View.new(), "novice", "free", int(a[2]))
	var t := 0.0; var full: float = w.player_hp; var boss: int = w.target_hp; var hp := full; var hurt := {}; var log := []; var was := ""; var broke := 0; var sh := 100.0; var opened := 0.0; var lit := 0.0; var aimed := 0.0; var quiet := 0.0; var longest := 0.0
	while t < float(a[3]) and is_instance_valid(w) and not w._finished and w.player_hp > 0.0 and w.target_hp > 0:
		await physics_frame
		t += 1.0 / 60.0; p.now = t; _play(a[1], t)
		if not is_instance_valid(w): break
		if d.clip != was and d.phase == "attack": was = d.clip; log.append("%.1f:%s(%.1f)" % [t, d.id, d._gap(w.player.global_position)])
		if d.phase != "attack": was = ""; quiet += 1.0 / 60.0; longest = maxf(longest, quiet)
		else: quiet = 0.0
		if d.slack > 0.0: opened += 1.0 / 60.0
		if not w._counter_ids.is_empty(): lit += 1.0 / 60.0; aimed += 1.0 / 60.0 if w.locked_target_part_id in w._counter_ids else 0.0
		if w.player_hp < hp: hurt[d.last] = hurt.get(d.last, 0.0) + hp - w.player_hp
		hp = w.player_hp
		if w.shield <= 0.0 and sh > 0.0: broke += 1
		sh = w.shield
	print("F ", JSON.stringify({"役": a[1], "秒": roundi(t), "自機": roundi(100 * hp / full), "ボス": roundi(100.0 * (w.target_hp if is_instance_valid(w) else 0) / boss), "盾割れ": broke, "隙の割合": snappedf(opened / t, 0.01), "橙の秒": roundi(lit), "橙の部位を狙えた秒": roundi(aimed), "技の空き最長": snappedf(longest, 0.1), "被弾": hurt, "回数": d.counts}))
	print("L ", " ".join(log.slice(0, 40)))
	quit()
