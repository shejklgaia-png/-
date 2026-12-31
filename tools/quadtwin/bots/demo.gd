extends SceneTree
## 仕上げの前後を見比べる場面を、音つきで録る。pile = 杭撃ちの後に懐へ入って斬る / fall = 撃破 / roll = 車輪で走っている途中の撃破 / 技の番号:コマ数 = その技を始めてから、そのコマ数の後の撃破
## godot --path . --fixed-fps 30 --write-movie 出力.avi -s res://tools/quadtwin/bots/demo.gd -- pile
const Pilot := preload("res://tools/quadtwin/bots/pilot.gd")

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var what := OS.get_cmdline_user_args()[0]
	load("res://quadtwin_gate/quadtwin_tuning.gd").set("force", "hard"); seed(4)
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://quadtwin_gate/quadtwin_battle.tscn")
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	w.set("show_dev", false)
	var m: Object = w._moves
	m.seed_with(9); m.automatic = false
	var view: RefCounted = load("res://tools/quadtwin/bots/quadtwin_view.gd").new(); view.setup(w)
	var p := Pilot.new(); p.setup(w, view, "expert", "free", 3)
	for i in 900:
		await physics_frame
		m._wait = 9.0
		if m.phase == "idle" and i > 200: break
	w.player.global_position = w.target.global_position * Vector3(1, 0, 1) + m._ahead().rotated(Vector3.UP, deg_to_rad(float(OS.get_cmdline_user_args()[1])) if OS.get_cmdline_user_args().size() > 1 else 0.2) * (9.0 if what == "pile" else 5.2)
	for i in 90:
		await physics_frame
		m._wait = 9.0
	RenderingServer.render_loop_enabled = true
	print("START ", Engine.get_process_frames())
	var t := 0.0
	if what == "pile": m._begin(6)
	else:
		if what == "roll":              # 車輪で突撃している途中で倒す
			m._begin(1)
			for i in 84: await physics_frame; w.player_hp = 600.0
		if ":" in what:
			m._begin(int(what.get_slice(":", 0)))
			for i in int(what.get_slice(":", 1)): await physics_frame; w.player_hp = 600.0
		w.target_hp = 0; w._finish_sortie("クアッド・アウトリガー   /   撃破", true)
	var side := 1.0; var next := 0.0
	while t < (7.6 if what == "pile" else 7.0):
		await physics_frame
		t += 1.0 / 60.0
		if what != "pile": continue
		w.player_hp = maxf(w.player_hp, 300.0); m._wait = 9.0; m._chain = 0
		var out: Vector3 = (w.player.global_position - w.target.global_position) * Vector3(1, 0, 1)
		if t < 1.62: p.still(); continue
		if t < 2.1 and not w.step_active: p.step(Vector3.UP.cross(out).normalized() * 1.0); continue
		if t < 2.5: continue
		if p.gap() > 0.7 and next == 0.0:
			if w.combat_state == 0: p.run(-out)
			continue
		if t >= next: next = t + 0.2; p.tap()
	print("END ", Engine.get_process_frames()); quit()
