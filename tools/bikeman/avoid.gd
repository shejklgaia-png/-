extends "res://tools/bikeman/measure.gd"
## 技を、仮想プレイヤーの決めた避け方(bikeman_view.gd の1つ目と2つ目)で避けられるかを見る。引数: 技の番号をコンマで 間合いをコンマで
func _run() -> void:
	var args := OS.get_cmdline_user_args(); load("res://bikeman_gate/bikeman_tuning.gd").set("force", "hard")
	for kind in args[0].split(","):
		for ans in [0, 1]:
			var l := ""
			for d in args[1].split(","):
				for side in [1.0, -1.0]: l += " %s%s:%s" % [d, "左" if side > 0 else "右", await _try(int(kind), ans, float(d), side)]
			print("## 技%s 避け方%d %s" % [kind, ans, l])
	quit()
func _try(n: int, ans: int, dist: float, side: float) -> String:
	change_scene_to_file("res://bikeman_gate/bikeman_battle.tscn")
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves; m.seed_with(5)
	for i in 600:
		await physics_frame
		if m.phase == "idle": break
	m.automatic = false
	if n >= 10:
		w.debug_wing(0.0)
		for i in 900:
			await physics_frame
			if m.phase == "idle": break
	w.target.position = Vector3(0, w.target.position.y, -4); w.target.rotation.y = 0
	w.player.global_position = Vector3(0, 0, -4 + dist); w.player_hp = 600.0
	for i in 40: m._wait = 99.0; await physics_frame
	var view: RefCounted = load("res://tools/bikeman/bikeman_view.gd").new(); view.setup(w)
	var p: RefCounted = load("res://tools/downburst/bots/dodger.gd").new(); p.setup(w, view, "expert", "free", 3); p.set("answer", ans); p.slash = false
	m.side_wish = side; m._begin(n); var hit := ""; var t0: Vector3 = w.player.global_position; var moved := 0.0; var t := 0.0
	while m.phase == "attack" and t < 9.0:
		await process_frame
		t += 1.0 / 60.0
		if not w._finished: p.tick(1.0 / 60.0)
		moved = maxf(moved, (w.player.global_position - t0).length())
		if w.player_hp < 599.0 and hit == "": hit = "×%.2f(軸から%.1f)" % [m.clip_time, Vector2(w.player.global_position.x - m._actor.pivot.x, w.player.global_position.z - m._actor.pivot.z).length()]
	return hit if hit != "" else "○%.1fm" % moved
