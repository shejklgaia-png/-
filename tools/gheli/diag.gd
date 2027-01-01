extends SceneTree
# 弾の線の向きを数字で見る: 技番号 間合い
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
	for i in 600:
		await physics_frame
		if m.phase == "idle": break
	w.target.position = Vector3(0, w.target.position.y, -8); w.target.rotation.y = 0
	w.player.global_position = Vector3(0, 0, -8 + float(a[1]))
	m.side_wish = 1.0 if a.size() < 3 else float(a[2]); m.furious = int(a[0]) == 8; m._player = w.player.global_position; m._begin(int(a[0])); m.automatic = false
	var k := 0
	while m.phase == "attack" and m.id == int(a[0]):
		await physics_frame
		k += 1
		if m.id == 9 and not m._path.is_empty():
			var d: Array = m._actor.rotor_disc(); var n: Vector3 = d[1]; var low: Vector3 = (Vector3.DOWN - n * Vector3.DOWN.dot(n)).normalized() * 2.22 + d[0]; var o: Vector3 = w.player.global_position - low; o.y = 0
			print("root %.2f x%.2f 傾き%.0f 一番低い縁の高さ%.2f 自機まで%.2f hp%d 速さ%.1f" % [m.clip_time, m._path.x, m._val.roll, low.y, o.length(), w.player_hp, m._push.length()])
		if k % 8 == 0 and not m._stream.is_empty() and not m._stream.has("chase"):
			var s := "%.2f root z%.1f hp%d soak%.2f" % [m.clip_time, w.target.position.z, w.player_hp, m._soak]
			for n in ["L", "R"]:
				var at: Transform3D = m._actor.muzzle(n); var ax := at.basis.z.normalized(); var to: Vector3 = w.player.global_position - at.origin; to.y = 0
				var f := Vector3(ax.x, 0, ax.z).normalized()
				s += " | %s h%.2f 下%.0f度 先%.1f 横%.2f" % [n, at.origin.y, -rad_to_deg(asin(ax.y)), to.dot(f), to.cross(f).y]
			print(s)
	quit()
