extends SceneTree
## 撃破の時、外れた車輪が画面に入り続けるか、自機に当たって見えないかを、自機の居場所ごとに測る。
## godot --headless --fixed-fps 60 --path . -s res://tools/quadtwin/bots/wreck.gd -- 向き(度)...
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
		w.player.global_position = w.target.global_position * Vector3(1, 0, 1) + m._ahead().rotated(Vector3.UP, deg_to_rad(float(a))) * 4.6
		for i in 90: await physics_frame; m._wait = 9.0
		if OS.has_environment("MOVE"):              # 技の番号:コマ数。その技の途中で倒す
			m._begin(int(OS.get_environment("MOVE").get_slice(":", 0)))
			for i in int(OS.get_environment("MOVE").get_slice(":", 1)): await physics_frame; w.player_hp = 600.0
		print("倒す時の姿 ", m.mode)
		w.target_hp = 0; w._finish_sortie("撃破", true)
		var t := 0.0; var out := 0.0; var part := 0.0; var close := 99.0; var row := ""; var all := 0.0; var R := 2.32; var marks := ""; var was := [false, 0, false]
		while t < m.fall_time():
			await physics_frame
			t += 1.0 / 60.0
			if m._wreck.wheel.is_empty(): continue
			all += 1.0 / 60.0
			var now := [m._wreck.wheel.tip, m._wreck.wheel.slam, m._wreck.wheel.down]
			if now != was: marks += " %s@%.2f" % [["傾き始め", "床に着く", "止まる"][2 if now[2] and not was[2] else (1 if now[1] != was[1] else 0)], t]; was = now
			var cam: Camera3D = w.camera; var box: Rect2 = w.get_viewport().get_visible_rect(); var at: Transform3D = m._wreck._wheel_at()
			var lo := Vector2(9, 9); var hi := Vector2(-9, -9)
			for k in 12:
				for s: float in [-0.5, 0.5]:
					var p := cam.unproject_position(at * Vector3(s, sin(TAU * k / 12.0) * R, cos(TAU * k / 12.0) * R)) / box.size; lo = lo.min(p); hi = hi.max(p)
			var mid := (lo + hi) * 0.5
			if mid.x < 0.0 or mid.x > 1.0: out += 1.0 / 60.0
			if lo.x < 0.0 or hi.x > 1.0: part += 1.0 / 60.0
			close = minf(close, Vector2(at.origin.x - w.player.global_position.x, at.origin.z - w.player.global_position.z).length())
			if int(t * 60.0) % 40 == 0: row += " %.2f..%.2f(%.1fm)" % [lo.x, hi.x, Vector2(at.origin.x - w.player.global_position.x, at.origin.z - w.player.global_position.z).length()]
		if not m._wreck.wheel.is_empty():
			var side := 9.0; var here: Vector3 = m._wreck.wheel.at; var lie: Transform3D = m.ground() * m._actor.body_frame()
			for x in [-1.2, 0.0, 1.2]:
				for z in [-2.6, -1.3, 0.0, 1.3, 2.2]: var q: Vector3 = lie * Vector3(x, -0.9, z); side = minf(side, Vector2(q.x - here.x, q.z - here.z).length())
			print("車輪の縁から胴まで %.2f m" % (side - R))
		print("画面 ", w.get_viewport().get_visible_rect().size, " WHEEL 向き %4s 見えた秒 %.1f はみ出し %.1f 中心が外 %.1f 自機まで %.1f 倒れた %s 時刻%s / %.1f 横の範囲%s 向き %s" % [a, all, part, out, close, str(m._wreck.wheel.get("down")), marks, m.fall_time(), row, m.ground().basis.inverse() * m._wreck.wheel.get("way", Vector3.ZERO)])
	quit()
