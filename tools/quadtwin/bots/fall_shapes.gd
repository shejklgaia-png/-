extends SceneTree
## 技の途中のいろいろな所で倒し、どちらの壊れ方になるかと、部品が1コマで跳ぶ距離、床への食い込みを測る。
## godot --headless --fixed-fps 60 --path . -s res://tools/quadtwin/bots/fall_shapes.gd -- 技の番号:コマ数...
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		load("res://quadtwin_gate/quadtwin_tuning.gd").set("force", "hard"); seed(4)
		change_scene_to_file("res://quadtwin_gate/quadtwin_battle.tscn")
		var w: Node = null
		for i in 1200:
			await process_frame
			if current_scene != null and current_scene.is_node_ready():
				w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
				if w != null and w.get("_live") == true: break
		var m: Object = w._moves; m.seed_with(9); m.automatic = false
		for i in 900:
			await physics_frame
			m._wait = 9.0
			if m.phase == "idle" and i > 200: break
		w.player.global_position = w.target.global_position * Vector3(1, 0, 1) + m._ahead().rotated(Vector3.UP, 0.3) * 6.0
		for i in 90: await physics_frame; m._wait = 9.0
		var was := {}; var jump := [0.0, "", 0.0]; var deep := [0.0, "", 0.0]
		m._begin(int(a.get_slice(":", 0)))
		for i in int(a.get_slice(":", 1)): await physics_frame; w.player_hp = 600.0
		var from: String = m.mode + (" 開閉%.2f" % (m._shift.t / m._shift.dur) if not m._shift.is_empty() else "") + (" 宙" if m._track.has("fly") or not m._bound.is_empty() else "")
		w.target_hp = 0; w._finish_sortie("撃破", true)
		var t := 0.0
		while t < m.fall_time():
			await physics_frame
			t += 1.0 / 60.0
			for key: String in m._actor.joints:
				if not (key.begins_with("Foot") or key.begins_with("Shin") or key.begins_with("Hub") or key in ["Body", "Barrel", "Turret"]): continue
				var at: Transform3D = m._actor.part(key)
				if was.has(key):
					var d: float = at.origin.distance_to(was[key])
					if d > jump[0]: jump = [d, key, t]
				was[key] = at.origin
				if key.begins_with("Foot") and m.mode == "stand":
					for x: float in [-0.3, 0.3]:
						for z: float in [-0.5, 0.5]:
							var y: float = (at * Vector3(x, -0.837, z)).y
							if -y > deep[0]: deep = [-y, key, t]
		print("SHAPE %s | 倒した時 %s | 終わりの姿 %s、外れた車輪 %s | 1コマの動き %.2fm %s %.2f秒 | 床へ %.2fm %s %.2f秒 | 胴の高さ %.2f 傾き %.0f %.0f" % [a, from, m.mode, "あり" if not m._wreck.wheel.is_empty() else "なし", jump[0], jump[1], jump[2], deep[0], deep[1], deep[2], m._actor.hull.high, m._actor.hull.pitch, m._actor.hull.roll])
	quit()
