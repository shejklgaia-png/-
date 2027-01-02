extends SceneTree
## バイシクルスターを撮る。film.py から呼ぶ。描くのは保存するコマだけ。
## job: {out, level, runs:[{move, side, dist, bear, cam, times:[秒] | every, to, from, player, seed, tag, furious}]}
## move: 技の番号 / "entry" / "break" 主翼の破壊 / "fall" 撃破 / "idle" / "low" 落ちた後の待機 / "fight" 仮想プレイヤーに任せる
## cam: "" いつもの画面 / side / front / back / top
const Clock := preload("res://tools/capture_common/shot_clock.gd")
var job: Dictionary
var w: Node
var clock: RefCounted
var eye: Camera3D

func _initialize() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	_run.call_deferred()

func _load(r: Dictionary) -> void:
	seed(int(r.get("seed", 1)))
	load("res://bikeman_gate/bikeman_tuning.gd").set("force", job.get("level", "normal"))
	change_scene_to_file("res://bikeman_gate/bikeman_battle.tscn"); w = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	w._moves.seed_with(int(r.get("seed", 1)) * 7 + 1)
	if job.get("clean", true):
		w.set("show_dev", false)
		if w.get("_boss_panel") != null: w._boss_panel.opener = null; w._boss_button.hide()

func _shot(path: String, cam: String) -> void:
	if cam != "":
		if not is_instance_valid(eye):
			eye = Camera3D.new(); eye.fov = 48.0; eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; w.add_child(eye)
		var at: Vector3 = w._moves.hub().lerp(w.player.global_position * Vector3(1, 0, 1), 0.35) + Vector3.UP * 2.6
		var f: Vector3 = (w.player.global_position - w._moves.hub()) * Vector3(1, 0, 1); f = f.normalized() if f.length() > 0.1 else Vector3.BACK
		var off: Vector3 = {"side": Vector3.UP.cross(f) * 20.0, "front": f * 20.0 + Vector3.UP * 1.0, "back": -f * 20.0 + Vector3.UP * 1.0, "top": Vector3.UP * 22.0 + f * 0.1, "hero": f * 13.0 + Vector3.UP.cross(f) * 9.0 + Vector3.UP * 3.0}[cam]
		eye.look_at_from_position(at + off, at, Vector3.UP); eye.make_current()
	clock.draw(); await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(path, 0.92)
	clock.rest()
	if cam != "": w.camera.make_current()

## 走りの記録。位置、向き、速さ、カメラの向き、画面の中の位置(0〜1)
func _trace(t: float, m: Object) -> Dictionary:
	var h: Vector3 = m.hub(); var p: Vector3 = w.player.global_position; var size: Vector2 = root.get_visible_rect().size; var tip: Vector3 = w._actor.tip_point()
	var on := func(at: Vector3) -> Array: return [-9, -9] if w.camera.is_position_behind(at) else [snappedf(w.camera.unproject_position(at).x / size.x, 0.001), snappedf(w.camera.unproject_position(at).y / size.y, 0.001)]
	return {"t": t, "phase": m.phase, "id": m.id, "ct": m.clip_time, "b": [h.x, h.y, h.z], "tip": [tip.x, tip.y, tip.z], "p": [p.x, p.y, p.z], "yaw": w.camera_yaw, "s": on.call(h), "st": on.call(tip), "blade": not m._blade.is_empty(), "slack": m.slack, "hp": w.player_hp, "bhp": w.target_hp, "v": m.vel.length(), "ride": m.get("_riding") == true, "stage": m.get("stage"), "lap": m.get("lap"), "hip": [w._actor.hip_point().x, w._actor.hip_point().y, w._actor.hip_point().z], "sh": on.call(w._actor.hip_point()), "cam": w.camera_radius, "yw": rad_to_deg(w._actor.wing_basis().y.angle_to(Vector3.DOWN)), "cut": m.cut_angle}

func _wait_idle() -> void:
	for i in 720:
		await process_frame
		if w._moves.phase == "idle": break

func _run() -> void:
	clock = Clock.new(60.0)
	for r: Dictionary in job.runs:
		await _load(r)
		var m: Object = w._moves; var kind := str(r.move) if r.move is String else str(int(r.move)); var pilot: RefCounted = null; var t := 0.0; var k := 0; var trace: FileAccess = FileAccess.open(r.trace, FileAccess.WRITE) if r.has("trace") else null
		clock.pause()
		var n := int(kind) if kind.is_valid_int() else 0
		if kind == "rush": m.script_runs = (r.get("runs", []) as Array).duplicate()
		if kind not in ["entry", "fight", "rush"]:
			await _wait_idle()
			m.automatic = false
			if n >= 10 or kind in ["low", "fall"]:
				w.debug_wing(0.0); await _wait_idle()
			var z: float = float(r.get("z", -4.0)); var turn := deg_to_rad(float(r.get("bear", 0.0)))
			w.target.position = Vector3(0, w.target.position.y, z); w.target.rotation.y = 0
			w.player.global_position = Vector3(sin(turn), 0, cos(turn)) * float(r.get("dist", 4.5)) + Vector3(0, 0, z)
			m._wait = 99.0; m.phase = "stopped"
			for i in 50: await process_frame
			m.phase = "idle"; m.side_wish = float(r.get("side", 1.0)); m._player = w.player.global_position
			if n > 0: m.furious = bool(r.get("furious", false)); m._begin(n)
			elif kind == "break": w.debug_wing(0.0)
			elif kind == "fall": w.debug_base(0.0)
		if kind == "fight" or kind == "rush" and r.get("player", "") != "stand" or r.get("player", "") == "dodge":
			var view: RefCounted = load("res://tools/bikeman/bikeman_view.gd").new(); view.setup(w)
			pilot = load("res://tools/downburst/bots/%s.gd" % ("pilot" if kind in ["fight", "rush"] else "dodger")).new(); pilot.setup(w, view, r.get("who", "expert"), r.get("habit", "free"), int(r.get("seed", 1)))
			if kind not in ["fight", "rush"]: pilot.set("answer", int(r.get("answer", 0))); pilot.set("slash", bool(r.get("slash", true))); pilot.circle = float(r.get("circle", 1.0))
		var times: Array = r.get("times", [])
		if times.is_empty():
			var s := float(r.get("from", 0.0))
			while s <= float(r.to): times.append(s); s += float(r.every)
		var go := {"left": Vector2(-1, 0), "right": Vector2(1, 0), "back": Vector2(0, 1), "fore": Vector2(0, -1)}
		while k < times.size() and is_instance_valid(w):
			if t >= float(times[k]) - 0.0001:
				await _shot("%s_%s_%05d.jpg" % [job.out, r.get("tag", kind), k] if times.size() > 60 else "%s_%s_%05.2f.jpg" % [job.out, r.get("tag", kind), times[k]], r.get("cam", ""))
				k += 1
			await process_frame
			t += 1.0 / 60.0
			if trace != null and is_instance_valid(w): trace.store_line(JSON.stringify(_trace(t, m)))
			if pilot != null:
				if not w._finished: pilot.tick(1.0 / 60.0)
			elif go.has(r.get("player", "stand")): w.gesture_active = true; w.gesture_max_travel = 300.0; w.direction_input = go[r.player]; w.pointer_origin = Vector2(200, 900); w.pointer_location = w.pointer_origin + go[r.player] * 90.0
			elif r.has("end") and w.target_hp <= 0 and times.size() > k + int(float(r.end) / float(r.every)): times = times.slice(0, k + int(float(r.end) / float(r.every)))
			if kind == "fight" and w._finished and not r.has("cut"): r["cut"] = true; times = times.slice(0, mini(times.size(), k + int(float(r.get("end", 5.0)) / float(r.every))))
		print("RUN ", r.get("tag", kind), " t ", snappedf(t, 0.01), " hp ", w.player_hp if is_instance_valid(w) else -1, " boss ", w.target_hp if is_instance_valid(w) else -1, " blow ", w.last_blow_tag)
		RenderingServer.render_loop_enabled = true
	quit()
