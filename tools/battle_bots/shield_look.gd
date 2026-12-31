extends SceneTree
## 盾のひびの見え方を、本物の戦闘の画面で撮る。
## xvfb-run -a godot --path 写し --audio-driver Dummy --fixed-fps 60 --resolution 540x1170 --rendering-driver opengl3 -s res://tools/battle_bots/shield_look.gd -- 出力の頭 [場面] [near]
const Clock := preload("res://tools/capture_common/shot_clock.gd")
const SHOTS := [[100.0, false], [72.0, false], [45.0, false], [18.0, false], [0.0, true], [30.0, true]]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var clock: RefCounted = Clock.new(60.0)
	change_scene_to_file(a[1] if a.size() > 1 else "res://downburst_gate/downburst_battle.tscn")
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	w.set("show_dev", false)
	clock.pause()
	for i in 420:
		await process_frame
		if w._moves.phase == "idle": break
	w._moves.automatic = false
	w._moves.phase = "stopped"
	w.target.position = Vector3(0, w.target.position.y, 0)
	w.player.global_position = w.target.global_position * Vector3(1, 0, 1) + Vector3(0, 0, 6.0)
	for i in 60: await process_frame
	for k in SHOTS.size():
		var s: Array = SHOTS[k]
		w.keyboard_guard_held = not s[1]
		w.shield_shattered = s[1]
		if s[1]: w._set_guard(false)
		for i in 40:
			w.shield = s[0]
			if s[1]: w.shield_shattered = true
			await process_frame
		if a.size() > 2:                  # 盾の正面へ寄る
			var piece: MeshInstance3D = w.rig.get_equipment_visible_meshes("weapon_l")[0]
			var at: Vector3 = piece.global_transform * piece.get_aabb().get_center()
			w.set_process(false); w.set_physics_process(false)
			var c := Camera3D.new(); w.add_child(c); c.fov = 40.0
			c.look_at_from_position(at + (w.target.global_position * Vector3(1, 0, 1) - w.player.global_position).normalized() * 1.9 + Vector3(0.5, 0.25, 0), at); c.make_current()
			await process_frame
			clock.draw(); await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%d.png" % [a[0], k]); clock.rest()
			c.queue_free(); w.set_process(true); w.set_physics_process(true)
		else:
			clock.draw(); await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%d.png" % [a[0], k]); clock.rest()
	if a.size() <= 2:                     # 受けた時と割れた時の破片。0.05秒ごとに
		for blow in 2:
			for i in 90:
				w.shield = 100.0 if blow == 0 else 30.0; w.shield_shattered = false; w.guard_break_remaining = 0.0; w.keyboard_guard_held = true
				await process_frame
			w._moves.automatic = false
			w._on_enemy_projectile_hit(w.player.global_position, Vector3(0, 0, 1), false, 2, false, 1.6)
			for i in 6:
				for j in 3: await process_frame
				clock.draw(); await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s_hit%d%d.png" % [a[0], blow, i]); clock.rest()
	quit()
