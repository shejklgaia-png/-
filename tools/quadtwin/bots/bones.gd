extends SceneTree
## 骨組みの検査。技を全部、いろいろな向きの相手へ出し、足の滑り(解いた足先と床の点のずれ)、床への入り、1コマの急な変化を測る。
## -- 種  で乱数を変える
const Actor := preload("res://quadtwin_gate/quadtwin_actor.gd")
var w: Node
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	seed(1); change_scene_to_file("res://quadtwin_gate/quadtwin_battle.tscn")
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves; var a: Node3D = w._actor; m.seed_with(int(OS.get_cmdline_user_args()[0]))
	w.set_physics_process(false); w.set_process(false)
	var rng := RandomNumberGenerator.new(); rng.seed = int(OS.get_cmdline_user_args()[0])
	var slip := {}; var deep := {}; var jump := {}; var last := {}; var where := Vector3(0, 0, -4); var goal := where
	var n := 0; var broke := 0; var book: Resource = load("res://quadtwin_gate/quadtwin_body.res")
	# 部品ごとの、実際の形の点(15cmの升目で間引く)
	var cloud := {}; var arr: Array = book.groups[0].surface_get_arrays(0); var tag: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	for i in arr[0].size():
		var r := int(tag[i * 4 + 3] + 0.5) / 2
		if not cloud.has(r): cloud[r] = {}
		cloud[r][(arr[0][i] as Vector3).snapped(Vector3.ONE * 0.15)] = arr[0][i]
	var walk := {}; var secs := {}; var shift := {}
	var before := {}
	for i in 60 * 170:
		if i % 90 == 0:
			var b := rng.randf() * TAU; goal = w.target.global_position * Vector3(1, 0, 1) + Vector3(sin(b), 0, cos(b)) * rng.randf_range(3.6, 11.0)
		where = where.move_toward(goal, 4.0 / 60.0)
		if i == 60 * 80 or i == 60 * 125: broke += 1; m.interrupt(false, broke < 2)
		if i % 1700 == 1600: m.interrupt(m._whole.L, m._whole.R)
		m.health = 1.0 if i < 60 * 50 else 0.4
		if i == 60 * 162: m.fall()
		m.advance(1.0 / 60.0, where, false); m.fire.hits.clear(); m.draw(1.0 / 60.0); n += 1
		var key: String = m.clip; secs[key] = secs.get(key, 0.0) + 1.0 / 60.0
		for k: String in Actor.LEGS:
			var at: Vector3 = a.feet[k].at
			if m.mode == "stand":
				var e: float = a.part("Foot_" + k).origin.distance_to(at)
				if e > float(slip.get(key + " " + k, 0.02)): slip[key + " " + k] = snappedf(e, 0.001)
				# 床に着いた足が、滑りの場面(制動)でも反動でもないのに動いた距離
				if before.has(k) and at.y < Actor.ANKLE + 0.02 and (before[k] as Vector3).y < Actor.ANKLE + 0.02 and not m._skid and not m._track.has("shove") and float(m._foot[k].dur) <= 0.0:
					var d := Vector2(at.x - before[k].x, at.z - before[k].z).length()
					if d > 0.002: walk[key] = snappedf(float(walk.get(key, 0.0)) + d, 0.01)
				before[k] = at
			else: before.erase(k)
		if i % 2 == 0:
			for r in book.names.size():
				var part: String = book.names[r]
				if m.mode != "stand" and not m._shift.is_empty(): continue
				if part.begins_with("Tread") and not m._whole["L" if part.ends_with("L") else "R"]: continue
				if part.begins_with("Pile") or part.begins_with("Toe") or part.begins_with("Ext") or part in ["Shell", "Case"]: continue
				var t: Transform3D = a.part(part); var box: AABB = book.boxes[r]; var y := INF
				for c in 8: y = minf(y, (t * box.get_endpoint(c)).y)
				if y > -0.03 or not cloud.has(r): continue
				y = INF
				for c: Vector3 in cloud[r].values(): y = minf(y, (t * c).y)
				if y < float((deep.get(part + " " + key, [-0.05]) as Array)[0]): deep[part + " " + key] = [snappedf(y, 0.01), snappedf(m.clip_time, 0.01)]
		if not m._shift.is_empty():                     # 畳む、開く間に、いちばん低い点がどれだけ床へ入るか
			var u := snappedf(float(m._shift.t) / float(m._shift.dur), 0.1); var kind := ("畳む " if m._shift.closing else "開く ") + str(u); var y := INF
			for r in book.names.size():
				var part: String = book.names[r]
				if part in ["Shell", "Case"] or not cloud.has(r) or part.begins_with("Pile"): continue
				if part.begins_with("Tread") and not m._whole["L" if part.ends_with("L") else "R"]: continue
				var t: Transform3D = a.part(part)
				for c: Vector3 in cloud[r].values(): y = minf(y, (t * c).y)
			shift[kind] = snappedf(minf(float(shift.get(kind, 9.0)), y), 0.01)
		var now := {"胴": a.part("Body"), "砲塔": a.part("Turret"), "砲": a.part("Gun")}
		for q: String in now:
			if last.has(q):
				var t0: Transform3D = last[q]; var t1: Transform3D = now[q]
				var turn := rad_to_deg((t0.basis.orthonormalized().inverse() * t1.basis.orthonormalized()).get_rotation_quaternion().get_angle())
				if turn > float((jump.get(q + " " + key, [3.0]) as Array)[0]): jump[q + " " + key] = [snappedf(turn, 0.1), snappedf(m.clip_time, 0.01)]
				var d := t0.origin.distance_to(t1.origin)
				if d > float((jump.get(q + "移動 " + key, [0.2]) as Array)[0]): jump[q + "移動 " + key] = [snappedf(d, 0.01), snappedf(m.clip_time, 0.01)]
		last = now
	print("X コマ ", n, " 技 ", m.chart); print("X 秒 ", secs)
	print("X 姿を変える間の低い点 ", shift)
	print("X 足先のずれ(m) ", slip); print("X 着いた足が動いた合計(m) ", walk); print("X 床より下(m, 秒) ", deep); print("X 1コマの変化(度かm, 秒) ", jump)
	quit()
