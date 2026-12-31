extends SceneTree
## 仮想プレイヤーの1戦を、音つきで丸ごと録る。
## 5つ目と6つ目に秒を書くと、その間だけ描いて、終わりで止める(分けて並べて録り、つなぐ)。音は通しで入る
## godot --path . --fixed-fps 30 --write-movie 出力.avi -s res://tools/quadtwin/bots/movie.gd -- 腕前 難しさ 種
const Pilot := preload("res://tools/quadtwin/bots/pilot.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	load("res://quadtwin_gate/quadtwin_tuning.gd").set("force", a[1])
	seed(int(a[2]))
	change_scene_to_file("res://quadtwin_gate/quadtwin_battle.tscn")
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	print("START ", Engine.get_process_frames())
	w._moves.seed_with(int(a[2]) * 7 + 1)
	w.set("show_dev", false)
	var view: RefCounted = load("res://tools/quadtwin/bots/quadtwin_view.gd").new(); view.setup(w)
	var pilot := Pilot.new(); pilot.setup(w, view, a[0], "free", int(a[2]))
	var after := 0.0; var t := 0.0; var was := ""
	while is_instance_valid(w) and t < 330.0 and after < 5.5:
		await physics_frame
		t += 1.0 / 60.0
		if a.size() > 5:
			var on := t >= float(a[4]) - 0.5 and t < float(a[5]) + 0.5
			if RenderingServer.render_loop_enabled != on: RenderingServer.render_loop_enabled = on
			if t > float(a[5]) + 0.6: print("CUT ", Engine.get_process_frames()); quit(); return
		if not is_instance_valid(w) or not is_instance_valid(w._moves): break
		if w.player_hp <= 0.0 and a.size() > 3: print("LOST ", snappedf(t, 0.1)); quit(3); return      # 4つ目に何か書くと、負けた時すぐ止める
		if w._moves.clip != was:
			was = w._moves.clip; print("MOVE ", snappedf(t, 0.01), " ", Engine.get_process_frames(), " ", was, " 間 ", snappedf(w._moves._gap(w.player.global_position), 0.1), " hp ", roundi(w.player_hp))
		if w._finished: after += 1.0 / 60.0
		else: pilot.tick(1.0 / 60.0)
	print("END ", Engine.get_process_frames(), " t ", snappedf(t, 0.1), " hp ", w.player_hp if is_instance_valid(w) else -1.0, " boss ", w.target_hp if is_instance_valid(w) else -1)
	quit()
