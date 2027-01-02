extends SceneTree
## クアッド2機の技を、本編の戦闘画面のまま撮る。film.py から呼ぶ。描くのは保存するコマだけ(tools/capture_common/shot_clock.gd)。
## job: {scene, out, views:["game","side"], runs:[{move, dist, bear, z, times | every, to, from, tag, mirror, late, player, kill 技のその時刻で倒す}]}
## 測定(job.measure): 床への入り、床に着いた車輪の滑り、脚の伸び、砲身と脚の近さ、関節の1コマの回転
const Clock := preload("res://tools/capture_common/shot_clock.gd")
const Actor := preload("res://quad_gate/quad_actor.gd")
var job: Dictionary
var w: Node
var clock: RefCounted
var spare: Camera3D
var mid := Vector3.INF
var side_way := Vector3.ZERO
var far := 1.0
var hidden: Array[Node] = []

func _initialize() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	_run.call_deferred()

func _load() -> void:
	change_scene_to_file(job.scene); w = null
	for i in 1500:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	w._duel.automatic = false

func _side() -> void:
	if not is_instance_valid(spare):
		spare = w.camera.duplicate(0); spare.top_level = true; w.camera.get_parent().add_child(spare)
		spare.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; spare.keep_aspect = Camera3D.KEEP_WIDTH; spare.h_offset = 0.0; spare.v_offset = 0.0
	var a: Vector3 = w.target.global_position * Vector3(1, 0, 1); var b: Vector3 = w.player.global_position * Vector3(1, 0, 1); var goal := a.lerp(b, 0.42)
	if not mid.is_finite():
		var way := (b - a).normalized(); mid = goal; side_way = Vector3.UP.cross(way) * 18.0 + way * 7.0 + Vector3.UP * 5.0
	mid = mid.lerp(goal, 0.3); far = lerpf(far, clampf(a.distance_to(b) / 9.0, 1.0, 1.7), 0.1)
	spare.fov = 46.0
	spare.global_transform = Transform3D(Basis.IDENTITY, mid + side_way * far).looking_at(mid + Vector3.UP * 1.7)
	spare.make_current()

## swap: 画面を1コマずつ交互に撮る。続けて2枚撮ると、その分だけ戦闘が先へ進んでしまうため
func _shot(name: String, turn: int) -> void:
	var views: Array = job.get("views", ["game"])
	for v: String in [views[turn % views.size()]] if job.get("swap", false) else views:
		if v == "side":
			_side()
			for c: Node in root.find_children("*", "CanvasLayer", true, false):
				if c.get("visible"): hidden.append(c); c.set("visible", false)
		clock.draw(); await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.save_jpg("%s_%s_%s.jpg" % [job.out, v, name], 0.9)
		if job.get("mask", false) and v == "game":          # 影絵。機体を消した同じ画面との差で、機体の形だけを取り出す
			paused = true; w._actor.visible = false
			await process_frame; await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s_mask_%s.jpg" % [job.out, name], 0.95)
			w._actor.visible = true; paused = false
		clock.rest()
		if v == "side":
			w.camera.make_current()
			for c in hidden: c.set("visible", true)
			hidden.clear()

var worst := {}
var was := {}
func _note(key: String, v: float, at: float) -> void:
	if not worst.has(key) or v > worst[key][0]: worst[key] = [snappedf(v, 0.001), snappedf(at, 0.01)]

## 実際の形の頂点で、床への入りを測る。車輪は球なので中心の高さで見る
var cloud := {}
var dots := PackedVector3Array()
var held := 0.0
func _measure(t: float) -> void:
	var act: Node3D = w._actor
	if cloud.is_empty():
		for mi: MeshInstance3D in act.meshes:
			var pts := PackedVector3Array()
			for s in mi.mesh.get_surface_count():
				var vs: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for i in range(0, vs.size(), 3): pts.append(vs[i])
			cloud[mi] = pts
	for mi: MeshInstance3D in cloud:
		var x := mi.global_transform; var box := x * mi.get_aabb()
		if box.position.y > 0.0: continue
		var low := 9.0
		for p in cloud[mi]: low = minf(low, (x * p).y)
		_note("床 " + ("車輪" if str(mi.name).begins_with("Ball") and not "Ring" in str(mi.name) and not "Bowl" in str(mi.name) else ("砲身" if "Barrel" in str(mi.name) or "Brake" in str(mi.name) else "体 " + str(mi.name))), -low, t)
	var all := PackedVector3Array([act.muzzle(0).origin, act.muzzle(1).origin, act.point("Chassis", Vector3(0, 1.5, 1.5)), act.point("Chassis", Vector3(1.2, 1.5, -1.5))])
	for leg: String in Actor.LEGS: all.append_array([act.point("Knee_" + leg), act.point("Sphere_" + leg)])
	if t < float(job.get("end", 99.0)) and dots.size() == all.size():
		var fast := 0.0
		for i in all.size(): fast = maxf(fast, all[i].distance_to(dots[i]) * 60.0)
		held = held + 1.0 / 60.0 if fast < 0.45 else 0.0
		_note("止まって見える秒", held, t)
	dots = all
	var seat: Vector3 = act.gun_seat(0); var tip: Vector3 = act.muzzle(0).origin
	for i in 4:
		var hip: Vector3 = act.point("Hip_" + Actor.LEGS[i]); var knee: Vector3 = act.point("Knee_" + Actor.LEGS[i]); var hub: Vector3 = act.point("Sphere_" + Actor.LEGS[i])
		_note("脚の伸び", hip.distance_to(hub) / 3.09, t)
		for s in [[hip, knee, 0.45], [knee, hub, 0.5]]:
			var q := Geometry3D.get_closest_points_between_segments(seat.lerp(tip, 0.15), tip, s[0], s[1])
			_note("砲身と脚の重なり", 0.24 + float(s[2]) - q[0].distance_to(q[1]), t)
	for k in ["Chassis", "Turret", "Knee_F_L", "Knee_F_R", "Knee_R_L", "Knee_R_R", "Hip_F_L", "Hip_R_R"]:
		var b: Basis = (act.joints[k] as Node3D).global_basis.orthonormalized()
		if was.has(k): _note("1コマの回転 " + k, rad_to_deg((was[k] as Basis).get_rotation_quaternion().angle_to(b.get_rotation_quaternion())), t)
		was[k] = b

func _run() -> void:
	clock = Clock.new(60.0)
	for r: Dictionary in job.runs:
		seed(int(r.get("seed", 1)))
		await _load()
		mid = Vector3.INF; far = 1.0; worst = {}; was = {}; cloud = {}; dots = PackedVector3Array(); held = 0.0; spare = null
		var d: Object = w._duel; d._rng.seed = int(r.get("seed", 1)); d._impact._rng.seed = 1
		clock.pause()
		for i in 600:
			await process_frame
			if d.phase == "idle": break
		var z := float(r.get("z", -8.0)); w.target.position = Vector3(0, w.target.position.y, z); w.target.rotation.y = 0.0
		var bear := deg_to_rad(float(r.get("bear", 0.0)))
		w.player.global_position = Vector3(sin(bear), 0, cos(bear)) * float(r.dist) + Vector3(0, 0, z)
		if bear != 0.0: d.phase = "stopped"
		for i in 55: d._wait = 9.0; d._glide = 9.0; d._drive.motion = Vector2.ZERO; await process_frame
		d.phase = "idle"
		var hp: float = w.player_hp; var t := 0.0; var k := 0; var log := []
		d.health = 0.4 if r.get("late", false) else 1.0
		d._foe = w.player.global_position
		if str(r.move) == "撃破": w.target_hp = 0; w._finish_sortie("撃破", true)
		elif str(r.move) == "登場": d.phase = "stopped"; d.begin()
		else:
			d._begin(str(r.move))
			if r.has("mirror"): d.poser.flip = bool(r.mirror)
		var times: Array = r.get("times", [])
		if times.is_empty():
			var s := float(r.get("from", 0.0))
			while s <= float(r.to): times.append(s); s += float(r.every)
		var go := {"left": Vector2(-1, 0), "right": Vector2(1, 0), "back": Vector2(0, 1), "fore": Vector2(0, -1)}
		while k < times.size():
			if t >= float(times[k]) - 0.0001:
				if not job.get("measure", false) and not job.get("table", false): await _shot("%s_%05d" % [r.get("tag", "a"), roundi(float(times[k]) * 1000)], k)
				k += 1
			if r.has("kill") and t >= float(r.kill) and not w._finished: w.target_hp = 0; w._finish_sortie("撃破", true)
			await process_frame
			t += 1.0 / 60.0
			if job.get("measure", false): _measure(t)
			if job.get("trace", false) and t > float(job.trace[0]) and t < float(job.trace[1]):
				var m: Transform3D = w._actor.muzzle(0); var rel: Vector3 = (m.origin - w.target.global_position); var b0: Vector3 = (w.player.global_position - w.target.global_position)
				print("M t %.2f clip %.2f tip r %.2f yaw %.0f y %.2f | me r %.2f yaw %.0f" % [t, d.clip_time, Vector2(rel.x, rel.z).length(), rad_to_deg(atan2(rel.x, rel.z)), m.origin.y, Vector2(b0.x, b0.z).length(), rad_to_deg(atan2(b0.x, b0.z))])
			if w.player_hp < hp - 0.5: log.append([snappedf(t, 0.01), roundi(hp - w.player_hp)]); hp = w.player_hp
			if r.get("player", "") in go and t > float(r.get("when", 0.0)) and t < float(r.get("until", 99.0)):
				w.gesture_active = true; w.gesture_max_travel = 300.0; w.direction_input = go[r.player]; w.pointer_origin = Vector2(200, 900); w.pointer_location = w.pointer_origin + go[r.player] * 90.0
			elif w.gesture_active: w.gesture_active = false; w.direction_input = Vector2.ZERO
			if str(r.get("player", "")).begins_with("step") and t >= float(r.get("when", 0.5)) and not r.has("done"): r["done"] = true; w._start_omni_step({"L": Vector2(-1, 0), "R": Vector2(1, 0), "B": Vector2(0, 1), "F": Vector2(0, -1)}[str(r.player).right(1)])
			if r.get("guard", false): w.keyboard_guard_held = true
		print("T ", JSON.stringify({"move": r.move, "tag": r.get("tag", ""), "hits": log, "shield": snappedf(w.shield, 0.1), "sum": log.reduce(func(a, x): return a + x[1], 0)})) if job.get("table", false) else print("RUN ", r.move, " ", r.get("tag", ""), " hits ", log, " shield ", snappedf(w.shield, 0.1), " gap ", snappedf(w.target.global_position.distance_to(w.player.global_position), 0.1))
		if job.get("measure", false): print("M ", r.move, " ", JSON.stringify(worst))
		RenderingServer.render_loop_enabled = true
	quit()
