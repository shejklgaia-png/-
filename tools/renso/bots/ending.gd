extends SceneTree
## 決着だけを見る。引数: win/lose 相手の角度(機体の前から、度) 間 壊れた脚(なければ -) 難しさ
func _initialize(): _run.call_deferred()
func _run():
	var a := OS.get_cmdline_user_args()
	load("res://renso_gate/renso_tuning.gd").set("force", "hard"); seed(5); change_scene_to_file("res://renso_gate/renso_battle.tscn"); var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	RenderingServer.render_loop_enabled = false
	w.set("show_dev", false)
	if is_instance_valid(w.get("_boss_button")): w._boss_button.modulate.a = 0.0
	var m: Object = w._moves
	m.seed_with(3)
	for i in 420:
		await physics_frame
		if m.phase == "idle": break
	m.automatic = false; m._wait = 99.0
	w.target.position = Vector3(0, w.target.position.y, -8); w.target.rotation.y = 0
	for q in m._foot: m._plant(q)
	var way := Vector3(sin(deg_to_rad(float(a[1]))), 0, cos(deg_to_rad(float(a[1]))))
	w.player.global_position = Vector3(0, 0, -8) + way * float(a[2])
	for i in 70: await physics_frame
	if a[3] != "-":
		for k in a[3].split(","):
			w._parts.set("_dummy", 0) if false else null
			m.interrupt(true, true, k != "leg_l", k != "leg_r")
		for i in 260: await physics_frame
	RenderingServer.render_loop_enabled = true
	print("GO ", Engine.get_process_frames())
	for i in 20: await physics_frame
	if a[0] == "win":
		w.target_hp = 0; w._refresh_hp_bar(); w._finish_sortie("ドレッドノート   /   撃破", true)
	else:
		w.player_hp = 1.0; w.incoming_blow = false; w._last_way = -way * -1.0
		w._take_test_damage(500.0)
	for i in int(float(a[4]) * 60):
		await physics_frame
		if not is_instance_valid(w): break
		if i in [120, 180, 240, 290]:
			var low := 9.0; var who := ""
			for key in ["Base", "Turret"]:
				var box: AABB = m._actor.look.box_of(key); var t: Transform3D = m._actor.part(key)
				for c in 8: low = minf(low, (t * box.get_endpoint(c)).y)
			var tip: Transform3D = m.ground() * m._actor.bore("L"); var tip2: Transform3D = m.ground() * m._actor.bore("R")
			print("T ", snappedf(i / 60.0, 0.01), " 胴の底 ", snappedf(low, 0.01), " 砲口L ", snappedf((tip * Vector3(0, 0, 5.62)).y, 0.01), " R ", snappedf((tip2 * Vector3(0, 0, 5.62)).y, 0.01), " 自機 ", w.player.global_position, " clip ", w.rig.get("current_clip"), " ", snappedf(float(w.rig.call("get_clip_time")), 0.01))
	if is_instance_valid(w) and a[0] == "win":
		var pack = load("res://renso_gate/renso_joined.gd").book(); var arr: Array = pack.groups[0].surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var c: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]; var low := {}
		for i in range(0, v.size()):
			var key: String = pack.names[int(c[i * 4 + 3] + 0.5) / 2]
			if (m._actor.joints[key] as Node3D).visible: low[key] = minf(low.get(key, 9.0), (m._actor.part(key) * v[i]).y)
		var deep := []
		for key in low: if low[key] < -0.03 or key in ["Base", "Turret", "Slide_L", "Slide_R", "Foot_L", "Foot_R"]: deep.append("%s %.2f" % [key, low[key]])
		print("T 一番低い所 ", deep)
	print("END ", Engine.get_process_frames()); quit()
