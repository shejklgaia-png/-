extends SceneTree
## クアッド2機の1戦を、仮想プレイヤーに遊ばせて音つきで丸ごと録る。秒を2つ書くと、その間だけ描いて終わりで止める(分けて並べて録り、つなぐ。音は通しで入る)
## godot --path . --fixed-fps 30 --write-movie 出力.avi -s res://tools/quad_duel/movie.gd -- grey|green 腕前 難しさ 種 [始め 終わり]
const Pilot := preload("res://tools/quadtwin/bots/pilot.gd")
const View := preload("res://tools/quad_duel/quad_view.gd")
const Tuning := preload("res://quad_gate/quad_duel_tuning.gd")
const SCENES := {"grey": "res://quad_gate/quad_battle.tscn", "green": "res://quad_gate/quad_type2_battle.tscn"}

func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var s := int(a[3]); var part := a.size() > 5
	seed(s); Tuning.force = a[2]
	change_scene_to_file(SCENES[a[0]])
	var w: Node = null
	for i in 1500:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	print("START ", Engine.get_process_frames())
	if "show_dev" in w: w.set("show_dev", false)
	var d: Object = w._duel; d._rng.seed = s * 7 + 1; d._impact._rng.seed = s
	var view := View.new(); view.setup(w)
	var p := Pilot.new(); p.setup(w, view, a[1], "free", s)
	var t := 0.0; var after := 0.0; var was := -1
	while is_instance_valid(w) and t < 330.0 and after < 5.5:
		await physics_frame
		t += 1.0 / 60.0
		if part:
			var on := t >= float(a[4]) - 0.5 and t < float(a[5]) + 0.5
			if RenderingServer.render_loop_enabled != on: RenderingServer.render_loop_enabled = on
			if t > float(a[5]) + 0.6: print("CUT ", Engine.get_process_frames()); quit(); return
		if not is_instance_valid(w) or not is_instance_valid(w._duel): break
		if w.player_hp <= 0.0: print("LOST ", snappedf(t, 0.1)); quit(3); return
		if d.attack_serial != was:
			was = d.attack_serial; print("MOVE ", snappedf(t, 0.01), " ", Engine.get_process_frames(), " ", d.last, " hp ", roundi(w.player_hp), " 間 ", snappedf(d._gap(w.player.global_position), 0.1), " 砲 ", d.cannon)
		if w._finished: after += 1.0 / 60.0
		else: p.tick(1.0 / 60.0)
	print("END ", Engine.get_process_frames(), " t ", snappedf(t, 0.1), " hp ", w.player_hp if is_instance_valid(w) else -1.0)
	quit()
