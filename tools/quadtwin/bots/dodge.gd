extends SceneTree
## 攻撃の後に歩いてから払った時、どの技の予兆中でも回避になるか。0.1秒ごとに、本物の指の受け口(押す、動かす、離す)で払って確かめる。
## godot --headless --fixed-fps 60 --path . -s res://tools/quadtwin/bots/dodge.gd -- [技の番号...]
var w: Node
var _sure := false                 # 派生より回避を優先する判断になったか

func _initialize() -> void: _run.call_deferred()

func _load() -> void:
	load("res://quadtwin_gate/quadtwin_tuning.gd").set("force", "hard"); seed(3)
	change_scene_to_file("res://quadtwin_gate/quadtwin_battle.tscn"); w = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	for i in 420:
		await process_frame
		if w._moves.phase == "idle": break

## 3段目の後に歩いた姿にしてから払う。返すのは、回避になったか
func _flick() -> bool:
	w._cancel_attack(); w.step_active = false; w.energy = 100.0
	w.chain_left = 0.9; w.chain_finisher = true; w.bash_followup_window_remaining = 0.0; w.chain_gesture_ms = -5; w.chain_weapon = w._chain_weapon()
	w.gesture_active = false; w.keyboard_guard_held = false
	var from := Vector2(260, 800)
	w._begin_drag(from); w.gesture_start_ms -= 70; w._change_drag(from + Vector2(60, 0)); w._change_drag(from + Vector2(130, 0)); _sure = w._chain_dodge()
	w._end_drag(from + Vector2(140, 0))
	var ok: bool = w.step_active and w.combat_state == 0 and _sure
	w._cancel_attack(); w.step_active = false
	return ok

func _run() -> void:
	await _load()
	var m: Object = w._moves; m.automatic = false
	var list := OS.get_cmdline_user_args(); if list.is_empty(): list = PackedStringArray(range(1, 12).map(func(n: int) -> String: return str(n)))
	m._wait = 99.0
	print("DODGE 待機(攻撃なし) 回避 ", _flick(), " 優先 ", _sure, " 動き ", w.combat_state)
	for s in list:
		var n := int(s); var good := 0; var bad: Array = []; var last := 0.0
		for i in 600:
			await process_frame
			if m.phase == "idle" and m.fire._live.is_empty(): break
		w.damage_reaction_active = false
		w.player.global_position = w.target.global_position * Vector3(1, 0, 1) + (-1.0 if n == 4 else 1.0) * m._ahead() * 5.0
		m._player = w.player.global_position
		m._begin(n)
		for k in 420:
			if m.phase != "attack": break
			w.player_hp = 600.0; w.damage_reaction_active = false
			var due := 0.0
			for h: Dictionary in m._strikes: due = maxf(due, float(h.t))
			last = maxf(last, due)
			if k % 6 == 0 and (m.clip_time < due or n == 9 and m.clip_time < 2.0):
				if _flick(): good += 1
				else: bad.append(snappedf(m.clip_time, 0.1))
			await process_frame
		m._chain = 0; m._wait = 99.0
		print("DODGE ", n, " ", m.name_of(n), " 回避 ", good, " / ", good + bad.size(), " だめな秒 ", bad)
	quit()
