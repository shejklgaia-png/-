extends SceneTree
# look.gd -- 技 距離 難しさ
func _initialize(): _run.call_deferred()
func _run():
	var a := OS.get_cmdline_user_args()
	load("res://renso_gate/renso_tuning.gd").set("force", a[2]); change_scene_to_file("res://renso_gate/renso_battle.tscn"); var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves
	for i in 420:
		await physics_frame
		if m.phase == "idle": break
	m.automatic = false; m._wait = 99.0
	w.target.position = Vector3(0, w.target.position.y, -8); w.target.rotation.y = 0
	for q in m._foot: m._plant(q)
	w.player.global_position = Vector3(0, 0, float(a[1]) - 8)
	for i in 30: await physics_frame
	m._begin(int(a[0]), "L"); var hp: float = w.player_hp
	for i in 330:
		await physics_frame
		var d: float = Vector2(w.player.global_position.x - w.target.global_position.x, w.player.global_position.z - w.target.global_position.z).length()
		if i % 15 == 0 or w.player_hp != hp:
			var g: Transform3D = m.ground(); var b: Transform3D = g * m._actor.bore("L"); var to: Vector3 = w.player.global_position - b.origin
			print("P ", snappedf(i / 60.0, 0.01), " ", m.clip, " t", snappedf(m.clip_time, 0.01), " 中心から", snappedf(d, 0.1), " gap ", snappedf(m._gap(w.player.global_position), 0.1), " hp ", w.player_hp, " el ", snappedf(m._val["L.el"], 0.1), " yaw ", snappedf(m._val.yaw, 0.1), " 砲と相手の横ずれ度 ", snappedf(rad_to_deg(m._flat(b.basis.z).signed_angle_to(m._flat(to), Vector3.UP)), 0.1), " 倒 ", w.damage_reaction_active)
			hp = w.player_hp
	quit()
