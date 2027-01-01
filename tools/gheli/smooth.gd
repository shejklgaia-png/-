extends SceneTree
# 動きの滑らかさと床へのめり込みを数字で見る。技ごとに、胴の速さと回る速さが1コマで急に変わる所を出す
# 引数: 技番号 左右(1/-1) 間合い [後半なら1]
var low := {}
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	change_scene_to_file("res://gheli_gate/gheli_battle.tscn")
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves
	m.seed_with(5)
	for i in 600:
		await physics_frame
		if m.phase == "idle": break
	m.automatic = false
	# 形ごとに、いろいろな向きで一番外の点だけを先に選ぶ
	var tips := []
	for mesh: MeshInstance3D in m._actor.meshes:
		if mesh.mesh == null or not mesh.is_visible_in_tree(): continue
		var pts := PackedVector3Array(); var all := PackedVector3Array()
		for s in mesh.mesh.get_surface_count(): all.append_array(mesh.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
		for k in 40:
			var d := Vector3(sin(k * 2.4) * sqrt(1.0 - pow(1.0 - k / 20.0, 2)), 1.0 - k / 20.0, cos(k * 2.4) * sqrt(maxf(0.0, 1.0 - pow(1.0 - k / 20.0, 2)))); var best := -INF; var at := Vector3.ZERO
			for q in range(0, all.size(), 3):
				var v := all[q].dot(d)
				if v > best: best = v; at = all[q]
			pts.append(at)
		tips.append([mesh, pts])
	w.target.position = Vector3(0, w.target.position.y, -8); w.target.rotation.y = 0
	w.player.global_position = Vector3(0, 0, -8 + float(a[2]))
	for i in 40:
		m._wait = 99.0; await physics_frame
	m.side_wish = float(a[1]); m.furious = a.size() > 3
	m._player = w.player.global_position; m._begin(int(a[0]))
	var body: Node3D = m._actor.joints["Body"]
	var p0 := body.global_position; var b0 := body.global_basis.orthonormalized(); var v0 := Vector3.ZERO; var w0 := Vector3.ZERO
	var bad := []; var floor_ := [9.0, 0.0, ""]; var t := 0.0; var roll := 0.0; var after := 0.0; var on := false
	while after < 1.2:
		await physics_frame
		t += 1.0 / 60.0
		if m.phase != "attack": after += 1.0 / 60.0
		if w.hit_stop_remaining > 0.0: continue
		var b := body.global_basis.orthonormalized(); var v := (body.global_position - p0) * 60.0
		var q := (b * b0.inverse()).get_rotation_quaternion(); var ang := q.get_axis() * wrapf(q.get_angle(), -PI, PI) * 60.0 if q.get_angle() > 0.00001 else Vector3.ZERO
		if on: bad.append([rad_to_deg((ang - w0).length()), (v - v0).length(), t, m.clip, m.clip_time])
		on = true; p0 = body.global_position; b0 = b; v0 = v; w0 = ang
		roll = maxf(roll, rad_to_deg(acos(clampf(b.y.y, -1, 1))))
		if int(t * 60) % 2 == 0:
			for r in tips:
				for p in r[1]:
					var y: float = (r[0].global_transform * p).y
					var n0 := str(r[0].get_parent().name).left(4); low[n0] = minf(low.get(n0, 9.0), y)
					if y < floor_[0]: floor_ = [y, t, r[0].get_parent().name]
	bad.sort_custom(func(x, y) -> bool: return x[0] > y[0])
	var s := "root 技%s 左右%s | 傾き最大%.0f度 | 床から最低%.2fm(%.2f秒 %s) | 回る速さの急変(度/秒, 1コマ): " % [a[0], a[1], roll, floor_[0], floor_[1], floor_[2]]
	for i in 4: s += "%.0f@%.2f%s " % [bad[i][0], bad[i][2], "" if bad[i][3] == m.clip else ""]
	bad.sort_custom(func(x, y) -> bool: return x[1] > y[1])
	s += "| 速さの急変(m/秒, 1コマ): "
	for i in 4: s += "%.2f@%.2f " % [bad[i][1], bad[i][2]]
	for n0 in ["Gear", "Gun_", "Barr", "Body", "Main", "Tail"]: s += " %s%.2f" % [n0, low.get(n0, 9.0)]
	print(s); quit()
