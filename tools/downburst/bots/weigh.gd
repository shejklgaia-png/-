extends SceneTree
## 戦闘の重さ。場面を開き、決めた秒ごとに、描く回数、三角形、1コマの時間(中央)を出す。
## godot --path . --fixed-fps 60 --resolution 720x1560 -s res://tools/downburst/bots/weigh.gd -- 場面 技(0は任せる) 秒,秒,…
const Clock := preload("res://tools/capture_common/shot_clock.gd")
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args(); seed(1); change_scene_to_file(a[0]); var w: Node = null
	for i in 1500:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			for n: Node in current_scene.find_children("*BattleWorld", "", true, false): w = n
			if w != null and (w.get("_live") == true or not "_live" in w and i > 60): break      # _live の無い戦闘は、開いてすぐ測る
	if w != null and "_moves" in w and int(a[1]) != 0:
		for i in 900:
			await physics_frame
			if w._moves.phase == "idle": break
		w._moves.automatic = false; w._moves.furious = true; w._moves._begin(int(a[1])); w.player_hp = 100000.0
	var t := 0.0; var clock := Clock.new(60.0)
	for s: String in a[2].split(","):
		while t < float(s): await physics_frame; t += 1.0 / 60.0
		clock.draw(); var ms := []; var calls := 0; var tris := 0
		for i in 7:
			var from := Time.get_ticks_usec(); await RenderingServer.frame_post_draw; ms.append((Time.get_ticks_usec() - from) / 1000.0)
			calls = maxi(calls, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		ms.sort(); clock.rest(); t += 7.0 / 60.0
		print("WEIGH ", a[0].get_file(), " 技", a[1], " ", s, "秒 描く回数 ", calls, " 三角 ", tris, " ms ", snappedf(ms[3], 0.1))
	var by := {}                           # 何が何枚あるかの内訳
	for v: Node in current_scene.find_children("*", "GeometryInstance3D", true, false):
		if not v.is_visible_in_tree() or v.layers == 0: continue
		var n: int = v.mesh.get_surface_count() if v is MeshInstance3D and v.mesh != null else 1
		if v is MultiMeshInstance3D and v.multimesh != null: n = v.multimesh.mesh.get_surface_count() if v.multimesh.visible_instance_count != 0 else 0
		var key := str(w.get_path_to(v)).get_slice("/", 0) + "/" + str(w.get_path_to(v)).get_slice("/", 1); by[key] = by.get(key, 0) + n
	print("WEIGH 内訳 ", by)
	quit()
