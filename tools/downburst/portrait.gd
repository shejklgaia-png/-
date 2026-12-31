extends SceneTree
## 出撃ゲートの一覧に出す絵を撮る(背景は透明)。
## godot --path . --rendering-driver opengl3 -s res://tools/downburst/portrait.gd -- 出力.png
const Actor := preload("res://downburst_gate/downburst_actor.gd")

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1440, 1440); view.transparent_bg = true; view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bbc9e1"); env.ambient_light_energy = 0.60
	world.environment = env; view.add_child(world)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-52, 32, 0); view.add_child(sun)
	var actor := Actor.new(); view.add_child(actor)
	actor.load_model(0.0); actor.dress()
	actor.q.pitch = 4.0; actor.q.gpL = 8.0; actor.q.gpR = 4.0
	actor.pose()
	var eye := Camera3D.new(); view.add_child(eye)
	eye.fov = 29.0
	eye.look_at_from_position(Vector3(14.0, 6.0, 26.0), Vector3(0, 5.2, -0.4)); eye.current = true
	for i in 12:
		actor.pose()
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
