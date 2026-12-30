extends SceneTree
## 当たるコマの形を測る。-- 技 距離 向き(度)   腕と脚の伸び(付け根から先までの長さ / 節を伸ばし切った長さ)、ひじの角、付け根の横の角、当てる面の向き
const Actor := preload("res://quadtwin_gate/quadtwin_actor.gd")
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var w: Node
	seed(3); change_scene_to_file("res://quadtwin_gate/quadtwin_battle.tscn")
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves; var act: Node3D = w._actor
	for i in 420:
		await physics_frame
		if m.phase == "idle": break
	m.automatic = false; m._wait = 99.0; w.set_physics_process(false); w.set_process(false)
	var g: Transform3D = m.ground(); var b := deg_to_rad(float(a[2]))
	var me: Vector3 = g * (Vector3(sin(b), 0, cos(b)) * float(a[1]))
	for i in 40: m.advance(1.0 / 60.0, me, false)
	m._begin(int(a[0]), "L"); m.fire.hits.clear()
	var said := false; var trace := []
	for i in 260:
		m.advance(1.0 / 60.0, me, false)
		var t := {"t": snappedf(m.clip_time, 0.01)}
		for s: String in ["L", "R"]:
			var hub: Transform3D = act.part("Boom_" + s); var tip: Vector3 = act.part("Blade_" + s).origin
			var el: Vector3 = act.part("Fore_" + s).origin
			t["腕" + s] = snappedf(hub.origin.distance_to(tip) / (Actor.BOOM + Actor.FORE), 0.01)
			var d: Vector3 = (m.ground().basis * act.body_frame().basis).inverse() * (tip - hub.origin)
			t["腕の向き" + s] = roundi(rad_to_deg(atan2(d.x * (1 if s == "L" else -1), d.z)))
			t["ひじ" + s] = roundi(rad_to_deg((hub.origin - el).angle_to(tip - el)))
			var hip: Vector3 = act.part("Hip_" + s).origin; var foot: Vector3 = act.part("Foot_" + s).origin
			t["脚" + s] = snappedf(hip.distance_to(foot) / (Actor.THIGH + Actor.SHIN), 0.01)
			var f: Vector3 = (m.ground().basis * act.body_frame().basis).inverse() * (foot - hip)
			t["脚の向き" + s] = roundi(rad_to_deg(atan2(f.x * (1 if s == "L" else -1), f.z)))
		t["胴z"] = snappedf(m._val.z, 0.01); t["前後"] = snappedf(m._val.pitch, 0.1); t["ひねり"] = snappedf(m._val.yaw, 0.1)
		trace.append(t)
		if not said and (not m.fire.hits.is_empty() or m.fire._waves.size() > 0):
			said = true; print("P 技", a[0], " 距離", a[1], " 向き", a[2], " 当たり ", t)
			for q in [12, 6, 3]: print("P    ", q, "コマ前 ", trace[maxi(0, trace.size() - 1 - q)])
	if not said: print("P 技", a[0], " 距離", a[1], " 向き", a[2], " 当たらず")
	quit()
