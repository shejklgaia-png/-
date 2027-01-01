extends SceneTree
## 立ち位置ごとに、ロックの先と、そこから1回斬って当たるかを見る。主翼がある間と、落ちた後
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://bikeman_gate/bikeman_battle.tscn")
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves
	for low in [false, true]:
		for i in 900:
			await physics_frame
			if m.phase == "idle": break
		m.automatic = false
		if low:
			w.debug_wing(0.0)
			for i in 900:
				await physics_frame
				if m.phase == "idle": break
		for far in [1.9, 2.8, 4.0]:
			var s := "%s %.1fm:" % ["落ちた後" if low else "主翼あり", far]
			for k in 8:
				m._wait = 99.0
				w.target.position = Vector3(0, w.target.position.y, 0); w.target.rotation.y = 0.0
				w.player.global_position = Vector3(sin(k * PI / 4), 0, cos(k * PI / 4)) * far
				for i in 30:
					m._wait = 99.0; await physics_frame
				var was: int = w.target_hp
				w._start_attack()
				for i in 60: m._wait = 99.0; await physics_frame
				s += " %d度 %s %s" % [k * 45, w.target_parts.get_part_name(w.locked_target_part_id), str(was - w.target_hp) if w.target_hp < was else "×"]
				for i in 40: await physics_frame
			print(s)
	quit()
