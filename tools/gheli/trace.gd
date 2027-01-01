extends SceneTree
# 下がる、折り返す、突っ込む、抜ける の道を1コマずつ見る。引数: 技番号 左右 間合い [種] [細かく出すなら1]
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	change_scene_to_file("res://gheli_gate/gheli_battle.tscn")
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves
	m.seed_with(5)
	for i in 600:
		await physics_frame
		if m.phase == "idle": break
	m.automatic = false
	w.target.position = Vector3(0, w.target.position.y, 0); w.target.rotation.y = 0
	w.player.global_position = Vector3(0, 0, float(a[2]))
	for i in 40:
		m._wait = 99.0; await physics_frame
	m.seed_with(int(a[3]) if a.size() > 3 else 5)
	m.side_wish = float(a[1]); m._player = w.player.global_position; m._begin(int(a[0]))
	var p0: Vector3 = w.target.global_position; var hp: float = w.player_hp; var t := 0.0; var slow := 99.0; var slow_t := 0.0; var wait: float = m._length - (3.9 if int(a[0]) == 9 else 4.7)
	var hit := -1.0; var pass_t := -1.0; var back := 0.0; var s := ""; var was := Vector3.ZERO; var jerk := 0.0; var jt := 0.0; var apex := 0.0
	while m.phase == "attack" and t < 6.0:
		await physics_frame
		t += 1.0 / 60.0
		if w.hit_stop_remaining > 0.0: continue
		var p: Vector3 = w.target.global_position; var v := (p - p0) * 60.0; v.y = 0; p0 = p
		var off: Vector3 = w.player.global_position - p; off.y = 0
		if off.length() > back: back = off.length(); apex = t
		if t > 0.1 and (v - was).length() > jerk: jerk = (v - was).length(); jt = t
		was = v
		if t > 0.3 and t < 2.3 and v.length() < slow: slow = v.length(); slow_t = t
		if hit < 0.0 and w.player_hp < hp: hit = t
		if pass_t < 0.0 and off.dot(Basis(Vector3.UP, w.target.rotation.y) * Vector3.BACK) < 0.0: pass_t = t
		if a.size() > 4 and int(round(t * 60)) % 6 == 0:
			s += "%.1f x%.1f z%.1f v%.1f yaw%.0f p%.0f r%.0f y%.2f\n" % [t, p.x, p.z, v.length(), rad_to_deg(w.target.rotation.y), m._val.pitch, m._val.roll, m._val.y]
	print("root 技%s 左右%s %sm 溜め延び%.2f | 一番離れる%.1fm(%.2f秒) | 0.3〜2.3秒の最低の速さ%.1f(%.2f秒) | 横を通る%.2f秒 | 当たり%.2f秒 減り%.0f | 速さの1コマの変化 最大%.2f(%.2f秒)\n%s" % [a[0], a[1], a[2], wait, back, apex, slow, slow_t, pass_t, hit, hp - w.player_hp, jerk, jt, s])
	quit()
