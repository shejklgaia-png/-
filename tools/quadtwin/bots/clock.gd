extends SceneTree
## 機体の計算が、1コマに何マイクロ秒かかるかを測る
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	seed(1); change_scene_to_file("res://quadtwin_gate/quadtwin_battle.tscn"); var w: Node
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves
	for i in 220: await physics_frame
	var a := Time.get_ticks_usec(); for i in 600: await physics_frame
	print("X 全体 ", (Time.get_ticks_usec() - a) / 600.0)
	w.set_physics_process(false); w.set_process(false)
	var t := {"advance": 0, "pose": 0, "drones": 0, "draw": 0, "parts": 0, "ink": 0}
	for i in 600:
		a = Time.get_ticks_usec(); m.advance(1.0 / 60.0, w.player.global_position, false); t.advance += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec(); m._pose(); t.pose += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec(); w._sample(); t.parts += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec(); m.draw(1.0 / 60.0); t.draw += Time.get_ticks_usec() - a
		a = Time.get_ticks_usec(); w._actor.look._process(1.0 / 60.0); t.ink += Time.get_ticks_usec() - a
	for k in t: print("X ", k, " ", t[k] / 600.0)
	w.set_physics_process(false); a = Time.get_ticks_usec(); for i in 600: await physics_frame
	print("X 止めた後 ", (Time.get_ticks_usec() - a) / 600.0)
	for v: Node in root.find_children("*", "", true, false):
		if v.is_processing() or v.is_physics_processing():
			v.set_process(false); v.set_physics_process(false); a = Time.get_ticks_usec()
			for i in 90: await physics_frame
			print("X  ", v.name, " ", v.get_script().resource_path if v.get_script() != null else v.get_class(), " → ", (Time.get_ticks_usec() - a) / 90.0)
	w._actor.hide(); a = Time.get_ticks_usec(); for i in 90: await physics_frame
	print("X 機体を隠す ", (Time.get_ticks_usec() - a) / 90.0)
	w.rig.hide(); a = Time.get_ticks_usec(); for i in 90: await physics_frame
	print("X 自機を隠す ", (Time.get_ticks_usec() - a) / 90.0)
	w.process_mode = Node.PROCESS_MODE_DISABLED; w.hide(); a = Time.get_ticks_usec(); for i in 90: await physics_frame
	print("X 全部隠す ", (Time.get_ticks_usec() - a) / 90.0)
	quit()
