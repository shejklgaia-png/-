extends SceneTree
## 盾が割れてから追撃までを、本物の戦闘の画面で撮る。shield_chase_film.py から呼ぶ。
## job: {boss, level, move(割る技), dist, bear, seed, mode:"hold"(盾を押し続ける) | "dodge"(動けるようになったら避ける), out, before, after, every, furious}
const Clock := preload("res://tools/capture_common/shot_clock.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var job: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var b: String = job.boss
	var clock: RefCounted = Clock.new(60.0)
	load("res://%s_gate/%s_tuning.gd" % [b, b]).set("force", job.level)
	seed(int(job.seed))
	change_scene_to_file("res://%s_gate/%s_battle.tscn" % [b, b])
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	w.set("show_dev", false)
	var m: Object = w._moves
	m.seed_with(int(job.seed) * 7 + 1)
	clock.pause()
	for i in 600:
		await process_frame
		if m.phase == "idle": break
	m._wait = 99.0
	var bear := deg_to_rad(float(job.get("bear", 0.0)))
	w.target.position = Vector3(0, w.target.position.y, -3.0); w.target.rotation.y = 0.0
	w.player.global_position = Vector3(sin(bear), 0, cos(bear)) * float(job.dist) + Vector3(0, 0, -3.0)
	for i in 70:
		m._wait = 99.0
		await process_frame
	m.furious = bool(job.get("furious", false))
	m._begin(int(job.move))
	w.keyboard_guard_held = true
	var view: RefCounted = load("res://tools/%s/bots/%s_view.gd" % [b, b]).new(); view.setup(w)
	var pilot: RefCounted = load("res://tools/%s/bots/pilot.gd" % b).new(); pilot.setup(w, view, job.get("who", "expert"), "free", int(job.seed))
	if not job.has("who"): pilot.skill = pilot.skill.duplicate(); pilot.skill.guard = 0.0; pilot.skill.read = 1.0      # who を渡した時は、その腕前のまま避けられるか数える
	var t := 0.0; var broke := -1.0; var k := 0; var said := ""; var hp: float = w.player_hp; var free := -1.0; var ring: Array = []
	var every := float(job.every); var next := 0.0 if every < 100.0 else every; var started := false; var n0 := 0
	while t < 14.0:
		await process_frame
		t += 1.0 / 60.0
		if broke < 0.0:
			w.shield = minf(w.shield, 14.0); w.keyboard_guard_held = true
			if w.guard_break_remaining > 0.0: broke = t; print("BREAK ", snappedf(t, 0.01), " 技 ", m.clip)
		else:
			if free < 0.0 and not w.damage_reaction_active: free = t; print("FREE ", snappedf(t - broke, 0.01))
			if job.get("debug", false) and int(t * 60) % 9 == 0: print("DBG ", snappedf(t - broke, 0.01), " on ", m.chase.on, " left ", snappedf(m.chase.left, 0.01), " ", m.phase, " ", m.clip, " ", snappedf(m.clip_time, 0.01), " 間 ", snappedf(m._gap(w.player.global_position), 0.1), " 向き ", roundi(m._bearing(w.player.global_position)), " swing ", m._swinging() if m.has_method("_swinging") else "")
			if m.chase.live and m.clip != said: said = m.clip; print("CHASE ", snappedf(t - broke, 0.01), " ", said, " 間 ", snappedf(m._gap(w.player.global_position), 0.1), " 向き ", roundi(m._bearing(w.player.global_position)))
			if job.mode == "dodge":
				w.keyboard_guard_held = false
				if free > 0.0: pilot.tick(1.0 / 60.0)
			if w.player_hp < hp - 0.01: print("HIT ", snappedf(t - broke, 0.01), " ", w.last_blow_tag, " -", roundi(hp - w.player_hp), " 盾", snappedf(w.shield, 1))
			if t > broke + float(job.after): break
		hp = w.player_hp
		if t >= next:
			next += every
			clock.draw(); await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s_%05d.jpg" % [job.out, k], 0.93); clock.rest()
			k += 1
	print("FRAMES ", k, " broke ", snappedf(broke / every, 0.1))
	quit()
