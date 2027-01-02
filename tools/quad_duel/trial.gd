extends SceneTree
## クアッド2機を、仮想プレイヤーに画面なしで戦わせて数える。trial.py から呼ぶ
const Pilot := preload("res://tools/quadtwin/bots/pilot.gd")
const View := preload("res://tools/quad_duel/quad_view.gd")
const Unknowing := preload("res://tools/quad_duel/unknowing.gd")
const Tuning := preload("res://quad_gate/quad_duel_tuning.gd")
const DRAW_ONLY := ["sera_scene_id_outlines.gd", "sera_far_side.gd", "sera_battle_stage.gd", "quadtwin_ground.gd", "sera_clean_training_hud.gd", "sera_runtime_perf.gd"]
var w: Node

func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	for f: Dictionary in job.fights: print("FIGHT ", JSON.stringify(await _fight(job, f)))
	quit()

func _fight(job: Dictionary, f: Dictionary) -> Dictionary:
	seed(int(f.seed)); Tuning.force = str(f.level); Tuning.put = job.get("put", {})
	change_scene_to_file(job.scene); w = null
	for i in 1500:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	if job.get("bare", true):
		for v: Node in root.find_children("*", "", true, false):
			if v.get_script() != null and v.get_script().resource_path.get_file() in DRAW_ONLY: v.set_process(false)
	var d: Object = w._duel; d._rng.seed = int(f.seed) * 7 + 1; d._impact._rng.seed = int(f.seed)
	var knows: bool = f.who in ["novice", "middle", "expert", "masher"]
	var view := View.new(); view.setup(w)
	var p := Pilot.new(); p.setup(w, view, f.who if knows else "novice", f.get("habit", "free"), int(f.seed))
	if not knows: p.trick = Unknowing.new(); p.trick.setup(w, view, str(f.who))
	var full: float = w.player_hp; var hp := full; var bfull: int = w.target_hp; var bhp := bfull; var t := 0.0
	var hurt := {}; var lit := 0.0; var aimed := 0.0; var open := 0.0; var quiet := 0.0; var longest := 0.0; var broke := {}; var extra := 0
	while t < float(job.get("limit", 300.0)) and is_instance_valid(w) and not w._finished:
		await physics_frame
		t += 1.0 / 60.0
		if not is_instance_valid(w) or w._finished: break
		if d.slack > 0.0: open += 1.0 / 60.0
		if not w._counter_ids.is_empty():
			lit += 1.0 / 60.0
			if w.locked_target_part_id in w._counter_ids: aimed += 1.0 / 60.0
		quiet = 0.0 if d.phase == "attack" else quiet + 1.0 / 60.0; longest = maxf(longest, quiet)
		if w.player_hp < hp - 0.01: hurt[w.last_blow_tag] = hurt.get(w.last_blow_tag, 0.0) + hp - w.player_hp
		hp = w.player_hp; bhp = w.target_hp
		for id: String in w.target_parts.parts:
			if w.target_parts.parts[id].broken and not broke.has(id): broke[id] = snappedf(t, 0.1)
		p.tick(1.0 / 60.0)
	var ok := is_instance_valid(w)
	var r := {"who": f.who, "level": f.level, "habit": f.get("habit", "free"), "seed": f.seed, "win": ok and w.target_hp <= 0, "time": snappedf(t, 0.1), "left": snappedf(maxf(0.0, w.player_hp if ok else 0.0) / full, 0.01), "boss": snappedf(float(w.target_hp if ok else bhp) / bfull, 0.01),
		"hurt": hurt, "used": d.counts.duplicate(), "lit": snappedf(lit, 0.1), "aimed": snappedf(aimed, 0.1), "open": snappedf(open, 0.1), "quiet": snappedf(longest, 0.1), "broke": broke, "timeout": t >= float(job.get("limit", 300.0))}
	w = null
	return r
