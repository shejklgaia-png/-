extends SceneTree
## 骨組みだけを、決めた姿勢で撮る。xvfb-run godot --rendering-driver opengl3 --path . -s res://tools/renso/view.gd -- 出力の頭 [old]
const Actor := preload("res://renso_gate/renso_actor.gd")
var out := ""
func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(760, 640)
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#8fa3ad")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.55
	world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, 32, 0); sun.light_energy = 1.1; world.add_child(sun)
	var floor_ := MeshInstance3D.new(); floor_.mesh = PlaneMesh.new(); floor_.mesh.size = Vector2(40, 40)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color("#6e675c"); floor_.material_override = fm; world.add_child(floor_)
	var cam := Camera3D.new(); cam.fov = 38; world.add_child(cam); cam.current = true
	var a := Actor.new(); world.add_child(a); a.load_model(0.0); a.dress()
	var ref: Node3D = null
	if "old" in OS.get_cmdline_user_args():
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		doc.append_from_file("res://renso_gate/RENSO.glb", st); ref = doc.generate_scene(st)
		world.add_child(ref); ref.hide(); preload("res://renso_gate/renso_look.gd").attach(ref)
		for v in ref.find_children("*", "MeshInstance3D", true, false): preload("res://scripts/sera_fullbody_material_preview.gd").apply_imported_character_surfaces(v)
	var poses := {
		"idle": func() -> void: pass,
		"crouch": func() -> void:
			a.hull.y = -0.9; a.hull.pitch = -10.0; a.guns.L.el = -8.0; a.guns.L.shield = 30.0; a.guns.L.collar = 30.0
			for k in ["l", "r"]: a.feet[k].at.y = 0.66
			a.feet.L.at += Vector3(0.35, 0, 0.3); a.feet.R.at += Vector3(-0.35, 0, 0.3),
		"recoil": func() -> void:
			a.hull.y = -0.95; a.hull.z = -0.35; a.hull.pitch = -4.0; a.guns.L.el = -8.0; a.guns.L.rec = 0.7; a.guns.L.vent = 55.0
			for k in ["l", "r"]: a.feet[k].at.y = 0.66,
		"bloom": func() -> void:
			a.guns.L.el = 38.0
			for i in 6: a.guns.L.op[i] = 62.0; a.guns.L.fin[i] = 60.0,
		"stomp": func() -> void:
			a.hull.roll = 5.0; a.hull.pitch = 8.0; a.feet.L.at += Vector3(-0.6, 1.5, 0.9); a.feet.L.tip = -14.0,
		"spade": func() -> void:
			a.hull.pitch = -5.0; a.feet.l.at += Vector3(0.7, 3.0, -0.4); a.feet.l.tip = 40.0,
		"walk": func() -> void:
			a.hull.z = 0.35; a.feet.L.at += Vector3(0, 0.3, 0.7); a.feet.r.at += Vector3(0, 0.5, 0.6),
	}
	for p: String in poses:
		for k: String in a.LEGS: a.feet[k] = {"at": a.home(k), "yaw": a.home_yaw(k), "tip": 0.0}
		for k: String in a.hull: a.hull[k] = 0.0
		for s: String in ["L", "R"]:
			a.guns[s] = {"el": 24.0 if s == "L" else 10.0, "rec": 0.0, "vent": 0.0, "collar": 0.0, "shield": 6.0, "op": PackedFloat32Array([0,0,0,0,0,0]), "fin": PackedFloat32Array([0,0,0,0,0,0])}
		poses[p].call(); a.pose(Transform3D.IDENTITY)
		for v: Array in [["f", Vector3(9, 7, 13)], ["s", Vector3(15.5, 4, -1.0)], ["b", Vector3(-9, 8, -13)]]:
			cam.position = v[1]; cam.look_at(Vector3(0, 2.6, 0.3))
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%s_%s.png" % [out, p, v[0]])
			if p == "idle" and ref != null:
				a.hide(); ref.show()
				for i in 3: await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s_ref_%s.png" % [out, v[0]])
				a.show(); ref.hide()
	quit()
