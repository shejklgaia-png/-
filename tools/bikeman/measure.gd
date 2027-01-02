extends SceneTree
## 技ごとに、床へのめり込み、置いた手の滑り、刺さった主翼の滑り、急な動きを数字で見る。
## 引数: 技の番号をコンマで 左右(1/-1) 間合い [後半なら1] 技の代わりに break / fall も書ける
var skins := []
func _initialize() -> void: _run.call_deferred()

func _gather(a: Node3D) -> void:
	skins = []
	for mesh: MeshInstance3D in a.meshes:
		var pts := []; var skin := mesh.skin; var sk: Skeleton3D = a.skeleton
		for s in mesh.mesh.get_surface_count():
			var arr := mesh.mesh.surface_get_arrays(s); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var b: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var wt: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := b.size() / v.size(); var best := {}
			for k in 60:
				var y := 1.0 - (k + 0.5) / 30.0; var d := Vector3(sin(k * 2.4) * sqrt(1.0 - y * y), y, cos(k * 2.4) * sqrt(1.0 - y * y)); var top := {}
				for q in range(0, v.size(), 5):
					var bone := b[q * per]; var dot := v[q].dot(d)
					if not top.has(bone) or dot > top[bone][0]: top[bone] = [dot, q]
				for bone in top: best[top[bone][1]] = true
			for q in best:
				var i := b[q * per]; var named := skin.get_bind_name(i); var bone := sk.find_bone(named) if named != "" else skin.get_bind_bone(i)
				pts.append([bone, skin.get_bind_pose(i) * v[q]])
		skins.append([str(mesh.name).replace("Sera_", ""), mesh, pts])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	load("res://bikeman_gate/bikeman_tuning.gd").set("force", "normal")
	for kind in args[0].split(","): await _one(kind, float(args[1]), float(args[2]), args.size() > 3)
	quit()

func _one(kind: String, side: float, dist: float, late: bool) -> void:
	change_scene_to_file("res://bikeman_gate/bikeman_battle.tscn")
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves; var a: Node3D = m._actor; var n := int(kind); m.seed_with(5)
	for i in 600:
		await physics_frame
		if m.phase == "idle": break
	m.automatic = false
	if n >= 10 or kind == "fall":
		w.debug_wing(0.0)
		for i in 900:
			await physics_frame
			if m.phase == "idle": break
	_gather(a)
	w.target.position = Vector3(0, w.target.position.y, -4); w.target.rotation.y = 0
	w.player.global_position = Vector3(0, 0, -4 + dist); w.player_hp = 9999.0
	for i in 40: m._wait = 99.0; await physics_frame
	m.side_wish = side; m.furious = late; m._player = w.player.global_position
	if n > 0: m._begin(n)
	elif kind == "break": w.debug_wing(0.0)
	else: w.debug_base(0.0)
	var low := {}; var slide := {}; var planted := {}; var was := {}; var fast := {}; var jump := []; var t := 0.0; var after := 0.0; var hull_low := []; var reach := 0.0; var still := 0.0
	while after < 1.0 and t < 9.0:
		await physics_frame
		t += 1.0 / 60.0
		if m.phase == "idle" or (kind == "fall" and t > 3.0): after += 1.0 / 60.0
		if w.hit_stop_remaining > 0.0: continue
		for p in ["body", "chest", "head", "hand_L", "hand_R", "forearm_L", "forearm_R"]:
			var at: Vector3 = a.bone_point(p)
			if was.has(p):
				var v: Vector3 = (at - was[p]) * 60.0
				if fast.has(p): jump.append([(v - fast[p]).length(), p, t])
				fast[p] = v
				if m.clip_time > m._halt.x + 0.12 and m.clip_time < m._halt.y - 0.02: still = maxf(still, v.length())
			was[p] = at
		for s in ["L", "R"]:
			if float(m._val["i" + s]) >= 1.0:
				var h: Vector3 = a.palm_point(s)
				planted[s] = a.plants[s][0] + Vector3.UP * 0.10
				var d0: float = snappedf(h.distance_to(planted[s]), 0.01)
				if d0 > 0.03 and int(t * 60) % 6 == 0: slide[s] = str(slide.get(s, "")) + " %.1f:%.2f" % [t, d0]
			else: planted.erase(s)
		if m._hold >= 1.0:
			if not planted.has("T"): planted["T"] = a.tip_point()
			slide["T"] = maxf(slide.get("T", 0.0), a.tip_point().distance_to(planted["T"]))
		else: planted.erase("T")
		reach = maxf(reach, (a.tip_point() if n < 10 else a.keel_point()).distance_to(w.target.global_position))
		if int(t * 60) % 2 == 0:
			var poses := {}
			for g in skins:
				if not g[1].visible: continue
				for p in g[2]:
					if not poses.has(p[0]): poses[p[0]] = a.skeleton.global_transform * a.skeleton.get_bone_global_pose(p[0])
					var y: float = ((poses[p[0]] as Transform3D) * (p[1] as Vector3)).y
					if y < low.get(g[0], [9.0])[0]: low[g[0]] = [y, t]
					if g[0].begins_with("Hull") and int(t * 60) % 12 == 0:
						if hull_low.is_empty() or hull_low[-1][0] != t: hull_low.append([t, 9.0])
						hull_low[-1][1] = minf(hull_low[-1][1], y)
	var s := "== %s 左右%.0f 間合い%.1f | 床から最低:" % [kind, side, dist]
	for g in low: s += " %s %.2f(%.2f秒)" % [g, low[g][0], low[g][1]]
	s += "\n   手の滑り %s | 速さの急変:" % [slide]
	jump.sort_custom(func(x, y) -> bool: return x[0] > y[0])
	for i in 7: s += " %s %.1f@%.2f" % [jump[i][1], jump[i][0], jump[i][2]]
	s += "\n   基部の底:"
	for h in hull_low: s += " %.1f:%.2f" % [h[0], h[1]]
	s += "\n   立ったままの相手へ %.0f | 止まっている間の一番速い所 %.2f m/s" % [9999.0 - w.player_hp, still]
	print(s)
