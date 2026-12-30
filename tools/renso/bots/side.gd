extends SceneTree
## 真横から撮る。-- 技 距離 出力 秒,秒,… [カメラを止める秒]
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var w: Node
	seed(3); change_scene_to_file("res://renso_gate/renso_battle.tscn")
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves
	for i in 420:
		await physics_frame
		if m.phase == "idle": break
	m.automatic = false; m._wait = 99.0; w.set_physics_process(false); w.set_process(false)
	for v: Node in root.find_children("*", "CanvasLayer", true, false): v.visible = false
	var g: Transform3D = m.ground(); var me: Vector3 = g * Vector3(0.6, 0, float(a[1]))
	w.player.global_position = Vector3(me.x, w.player.global_position.y, me.z)
	for i in 40: m.advance(1.0 / 60.0, me, false)
	m._begin(int(a[0]), "L"); m.drones.cool = 99.0
	var times := Array(a[3].split(",")).map(func(x: String) -> float: return float(x)); var k := 0
	RenderingServer.render_loop_enabled = false; var cam: Camera3D = w.camera; cam.top_level = true; cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	var lock := float(a[4]) if a.size() > 4 else 9.0; var c := Vector3.INF
	for i in 400:
		if k >= times.size(): break
		if m.clip_time >= times[k] or m.phase == "idle":
			if m.clip_time <= lock or c == Vector3.INF: c = m._root.global_position * Vector3(1, 0, 1) + g.basis * Vector3(0, 0, 1.6 if float(a[1]) > 0.0 else -2.4)      # lock 秒の後は、滑りが見えるようにカメラを止める
			cam.fov = 60.0; cam.global_transform = Transform3D(Basis.IDENTITY, c + g.basis.x * 25.0 + Vector3.UP * 2.6).looking_at(c + Vector3.UP * 2.4)
			m.draw(1.0 / 60.0); await process_frame; RenderingServer.render_loop_enabled = true; await process_frame
			cam.global_transform = Transform3D(Basis.IDENTITY, c + g.basis.x * 25.0 + Vector3.UP * 2.6).looking_at(c + Vector3.UP * 2.4)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%02d.png" % [a[2], k]); k += 1; RenderingServer.render_loop_enabled = false
		m.advance(1.0 / 60.0, me, false); m.fire.hits.clear()
	quit()
