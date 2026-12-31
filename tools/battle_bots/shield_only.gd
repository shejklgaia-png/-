extends SceneTree
## 盾を出し続けるだけで勝てるかを、どのボスでも同じ役で測る。shield_only.py から呼ぶ。
## 役: ボスの攻撃が来ている(共通の見方 _threatened())のに0.5秒気づいてから盾、来なくなって0.25秒で下ろす。来ていない間は近づいて斬るだけ。避けない、読まない。
var job: Dictionary
var w: Node

func _initialize() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	_run.call_deferred()

func _run() -> void:
	for f: Dictionary in job.fights: print("FIGHT ", JSON.stringify(await _fight(f)))
	quit()

func _fight(f: Dictionary) -> Dictionary:
	seed(int(f.seed))
	if f.get("tuning", "") != "":                 # 難しさのあるボス。道具用の force があればそれ、無ければ選んだ事にする
		var t: Script = load(f.tuning)
		if "force" in t: t.set("force", f.level)
		else: t.call("pick", f.level)
	if f.has("meta"): Engine.set_meta(f.meta[0], f.meta[1])
	change_scene_to_file(f.scene); w = null
	for i in 900:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("player") != null and w.get("_live") != false: break
	if w == null: return {"scene": f.scene, "bad": "場面が立たない"}
	if f.has("put"):                               # 試しに変える数字
		for k: String in f.put: load(f.tuning).set(k, f.put[k])
	if job.has("spill"): w.set("spill_test", job.spill)
	var mv: Object = w.get("_moves")
	if mv != null and mv.has_method("seed_with"): mv.seed_with(int(f.seed) * 7 + 1)
	for v: Node in root.find_children("*", "", true, false):       # 描くだけの係を止める
		if v.get_script() != null and v.get_script().resource_path.get_file() in ["sera_scene_id_outlines.gd", "sera_far_side.gd", "sera_battle_stage.gd", "sera_clean_training_hud.gd", "sera_runtime_perf.gd"]: v.set_process(false)
	var t := 0.0; var calm := 0.0; var seen_at := -9.0; var next := 0.0; var full: float = w.player_hp; var boss: int = w.target_hp
	var held := 0.0; var warned := 0.0; var breaks := 0; var was_break := 0.0; var hits := 0; var chase_hits := 0; var hp := full
	var mega: Object = w.get("climb") if f.has("meta") else null       # 重機戦は、最後のガーディアンの部屋だけを測る
	var limit := float(job.get("limit", 420.0))
	while t < limit and is_instance_valid(w) and w.target_hp > 0 and w.player_hp > 0.0 and w.get("_finished") != true and not (mega != null and mega.foes.warden.hp <= 0.0):
		await physics_frame
		if not is_instance_valid(w): break
		t += 1.0 / 60.0
		var red: bool = w._threatened()
		if red:
			if calm > 0.3: seen_at = t
			calm = 0.0; warned += 1.0 / 60.0
		else: calm += 1.0 / 60.0
		if w.guard_active: held += 1.0 / 60.0
		if w.guard_break_remaining > 0.0 and was_break <= 0.0: breaks += 1
		was_break = w.guard_break_remaining
		if w.player_hp < hp - 0.01:
			hits += 1
			if mv != null and mv.get("chase") != null and mv.chase.live: chase_hits += 1
		hp = w.player_hp
		if (red and t - seen_at > 0.5) or (w.guard_active and calm < 0.25): _still(); w.keyboard_guard_held = true; continue
		if w.guard_active or w.keyboard_guard_held: w.keyboard_guard_held = false; w._set_guard(false)
		var out: Vector3 = (w.player.global_position - w.target.global_position) * Vector3(1, 0, 1)
		if (out.length() if mega != null else w._distance_to_cube_surface(w.player.global_position)) > float(f.get("near", 2.0)) and w.combat_state == 0: _go(-out.normalized()); continue
		if t >= next: next = t + 0.2; _still(); w._start_attack()
	var ok := is_instance_valid(w)
	var rest: float = -1.0 if not ok else (mega.foes.warden.hp if mega != null else float(w.target_hp) / maxf(1.0, boss))
	return {"scene": f.scene, "level": f.get("level", ""), "seed": f.seed, "win": ok and rest <= 0.0, "time": snappedf(t, 0.1), "left": snappedf(maxf(0.0, w.player_hp) / full, 0.01) if ok else 0.0,
		"boss": snappedf(rest, 0.01), "held": snappedf(held / maxf(t, 0.1), 0.01), "warned": snappedf(warned / maxf(t, 0.1), 0.01), "breaks": breaks, "chased": w._moves.chase.count if ok and mv != null and mv.get("chase") != null else 0, "chase_hits": chase_hits, "hits": hits, "timeout": t >= limit}

func _still() -> void:
	w.gesture_active = false; w.gesture_max_travel = 0.0; w.direction_input = Vector2.ZERO

func _go(way: Vector3) -> void:
	var c: Basis = w.camera.global_transform.basis
	var r := (c.x * Vector3(1, 0, 1)).normalized(); var a := (-c.z * Vector3(1, 0, 1)).normalized()
	w.gesture_active = true; w.gesture_max_travel = 300.0; w.direction_input = Vector2(way.dot(r), -way.dot(a)).normalized()
	w.pointer_origin = Vector2(200, 900); w.pointer_location = w.pointer_origin + w.direction_input * 90.0
