extends SceneTree
# 立つ角度と遠さを変えて、ロック先と、斬った時に入る所を見る
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://gheli_gate/gheli_battle.tscn")
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves
	for i in 600:
		await physics_frame
		if m.phase == "idle": break
	for far in [2.6, 4.0, 6.0, 8.0]:
		var line := "%.1fm " % far
		for deg in [0, 30, 45, 60, 90, 120, 135, 150, 180, -45, -90, -135]:
			m.automatic = false; w.target.position = Vector3(0, w.target.position.y, -8); w.target.rotation.y = 0
			w.player.global_position = Vector3(sin(deg_to_rad(deg)), 0, cos(deg_to_rad(deg))) * far + Vector3(0, 0, -8)
			w.stagger_remaining = 0.0; w.energy = 300.0
			w.target.rotation.y = 0
			for i in 20:
				m._wait = 99.0; m._want = Vector3.ZERO; m._velocity = Vector3.ZERO; m._turn = 0.0; w.target.rotation.y = 0; w.target.position = Vector3(0, w.target.position.y, -8); await physics_frame
			var id: String = w.locked_target_part_id
			for g in ["gun_l", "gun_r"]: w.target_parts.parts[g].integrity = 999.0
			var hp: int = w.target_hp
			w._start_attack()
			for i in 70: await physics_frame
			var got: String = ("L" if w.target_parts.parts.gun_l.integrity < 999.0 else "") + ("R" if w.target_parts.parts.gun_r.integrity < 999.0 else "")
			line += " %d度:%s%s" % [deg, {"": "胴", "gun_l": "砲L", "gun_r": "砲R"}[id], "→" + got if got != "" else ("→胴" if w.target_hp < hp else "→外れ")]
			w.target_hp = 1900
			for i in 50: await physics_frame
		print("root ", line)
	quit()
