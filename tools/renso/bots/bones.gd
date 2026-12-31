extends SceneTree
## 骨組みの検査。技を全部、いろいろな向きの相手へ出し、足の滑り(解いた足先と床の点のずれ)、床への入り、1コマの急な変化を測る。
## -- 種  で乱数を変える
const Actor := preload("res://renso_gate/renso_actor.gd")
var w: Node
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	seed(1); change_scene_to_file("res://renso_gate/renso_battle.tscn")
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves; var a: Node3D = w._actor; m.seed_with(int(OS.get_cmdline_user_args()[0]))
	w.set_physics_process(false); w.set_process(false)
	var rng := RandomNumberGenerator.new(); rng.seed = int(OS.get_cmdline_user_args()[0])
	var slip := {}; var deep := {}; var jump := {}; var last := {}; var where := Vector3(0, 0, -4); var goal := where
	var n := 0; var broke := 0; var book: Resource = load("res://renso_gate/renso_body.res")
	# 部品ごとの、実際の形の点(15cmの升目で間引く)
	var cloud := {}; var arr: Array = book.groups[0].surface_get_arrays(0); var tag: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	for i in arr[0].size():
		var r := int(tag[i * 4 + 3] + 0.5) / 2
		if not cloud.has(r): cloud[r] = {}
		cloud[r][(arr[0][i] as Vector3).snapped(Vector3.ONE * 0.15)] = arr[0][i]
	for i in 60 * 150:
		if i % 90 == 0:
			var b := rng.randf() * TAU; goal = w.target.global_position * Vector3(1, 0, 1) + Vector3(sin(b), 0, cos(b)) * rng.randf_range(3.6, 11.0)
		where = where.move_toward(goal, 4.0 / 60.0)
		if i == 60 * 20 or i == 60 * 80: broke += 1; m.interrupt(m._spade.l, m._spade.r, m._leg.L and broke != 1, m._leg.R and broke != 2)
		if i == 60 * 110: m.interrupt(false, true, m._leg.L, m._leg.R)
		if i % 1700 == 1600: m.interrupt(m._spade.l, m._spade.r, m._leg.L, m._leg.R)
		m.health = 1.0 if i < 60 * 40 else 0.4
		m.advance(1.0 / 60.0, where, false); m.fire.hits.clear(); m.draw(1.0 / 60.0); n += 1
		var key: String = m.clip
		for k: String in Actor.LEGS:
			if Actor.is_spade(k) and not m._spade[k] and false: continue
			var tip: Vector3 = a.part(("Blade_" if Actor.is_spade(k) else "Foot_") + k.to_upper()).origin
			var e: float = tip.distance_to(a.feet[k].at)
			if e > 0.12 and i % 5 == 0: print("X ずれ ", key, " ", k, " t ", snappedf(m.clip_time, 0.01), " e ", snappedf(e, 0.01), " 肩から ", ((a.part(("Boom_" if Actor.is_spade(k) else "Hip_") + k.to_upper()).origin as Vector3) - (a.feet[k].at as Vector3)), " dur ", m._foot[k].dur, " 残 ", m._spade)
			if e > float(slip.get(key + " " + k, 0.02)): slip[key + " " + k] = snappedf(e, 0.001)
			if not Actor.is_spade(k):      # 足の裏の四隅
				var f: Transform3D = a.part("Foot_" + k)
				for x in [-0.9, 0.9]:
					for z in [-0.85, 0.95]:
						var y: float = (f * Vector3(x, -0.34, z)).y
						if y < float(deep.get("足 " + key, -0.03)): deep["足 " + key] = snappedf(y, 0.001)
		for r in book.names.size():
			var part: String = book.names[r]
			if part.begins_with("Blade") or part.begins_with("Foot_") or part.begins_with("Funnel") or part.begins_with("Fin") or not a.joints[part].visible: continue
			var t: Transform3D = a.part(part); var box: AABB = book.boxes[r]; var y := INF
			for c in 8: y = minf(y, (t * box.get_endpoint(c)).y)
			if y < -0.03 and i % 3 == 0:
				y = INF
				for c: Vector3 in cloud[r].values(): y = minf(y, (t * c).y)
			else: continue
			if y < -0.09: print("X 深い ", part, " ", key, " t ", snappedf(m.clip_time, 0.01), " y ", snappedf(y, 0.01), " 足 ", a.feet["L"].at - w.target.global_position, " 胴 ", m._val.y, " roll ", m._val.roll)
			if y < float(deep.get(part + " " + key, -0.05)): deep[part + " " + key] = snappedf(y, 0.01)
		var now := {"胴": a.part("Turret"), "砲L": a.part("Slide_L"), "砲R": a.part("Slide_R")}
		for q: String in now:
			if last.has(q):
				var t0: Transform3D = last[q]; var t1: Transform3D = now[q]
				var turn := rad_to_deg((t0.basis.orthonormalized().inverse() * t1.basis.orthonormalized()).get_rotation_quaternion().get_angle())
				if turn > float(jump.get(q + " " + key, 2.2)): jump[q + " " + key] = snappedf(turn, 0.1)
				var d := t0.origin.distance_to(t1.origin)
				if d > float(jump.get(q + "移動 " + key, 0.16)): jump[q + "移動 " + key] = snappedf(d, 0.01)
		last = now
	print("X コマ ", n, " 技 ", m.chart, " 子機 ", m.drones.chart)
	print("X 足先のずれ(m) ", slip); print("X 床より下(m) ", deep); print("X 1コマの変化(度/m) ", jump)
	quit()
