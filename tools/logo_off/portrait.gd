extends SceneTree
## 出撃画面の絵(クアッド2体、超巨大重機)。背景は透明。 -- 出力.png QUAD|QUADTYPE2|MEGA x y z 見るx y z 画角
const Actor := preload("res://quad_gate/quad_actor.gd")
const Contract = preload("res://quad_gate/quad_contract.gd")
const Cel = preload("res://scripts/sera_fullbody_material_preview.gd")
const Ink = preload("res://scripts/sera_view_edges.gd")
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var view := SubViewport.new(); view.size = Vector2i(1440, 1440); view.transparent_bg = true; view.own_world_3d = true; view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.msaa_3d = Viewport.MSAA_4X; root.add_child(view)
	var world := WorldEnvironment.new(); var env := Environment.new(); env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("bbc9e1"); env.ambient_light_energy = 0.60; world.environment = env; view.add_child(world)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, 32, 0); view.add_child(sun)
	var v := PackedFloat32Array(); for q in a.slice(2): v.append(float(q))
	var eye := Camera3D.new(); view.add_child(eye); eye.fov = v[6]; eye.far = 1000; eye.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5])); eye.current = true
	var actor: Node3D
	if a[1] == "MEGA":
		actor = load("res://mega/boss_show.gd").new(); actor.fx = load("res://mega/fx.gd").new(); view.add_child(actor); view.add_child(actor.fx); actor.setup(); actor.aim_at = Vector3(v[0], 12.0, v[2]) * 0.8; actor.gaze = Vector3(v[0], v[1], v[2]) * 0.7
		for m in [actor.shared] + actor.mats.values(): m.set_shader_parameter("haze_max", 0.0)
		for i in 20: actor.advance(1.0 / 60.0); actor.apply(1.0 / 60.0); await process_frame
	else:
		actor = Actor.new(); view.add_child(actor); print("OK load ", actor.load_model(Contract.TYPES[a[1]], 0.0))
		for m in actor.meshes: Cel.apply_imported_character_surfaces(m)
		var ink := Ink.new(); ink.name = "ViewEdges"; actor.model.add_child(ink)
		actor.apply_pose("Vulcan_Fire", 0.0, 0.0)
		for i in 12: actor.apply_pose(Actor.IDLE, 0.0, 0.0); actor.place(1.0 / 60.0); await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(a[0]); print("OK saved"); quit()
