extends SceneTree
## 杭踏みの、踏む瞬間と杭が出る瞬間の脚の伸び(股から足首まで / 伸ばし切った長さ)。いろいろな距離と向きで測る
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var w: Node
	seed(3); change_scene_to_file("res://quadtwin_gate/quadtwin_battle.tscn")
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves; var act: Node3D = w._actor
	for i in 420:
		await physics_frame
		if m.phase == "idle": break
	m.automatic = false; w.set_physics_process(false); w.set_process(false)
	for far: float in [2.8, 3.6, 4.6]:
		for turn: float in [0.0, 30.0, 60.0, 90.0, 140.0, 180.0]:
			m._rest(99.0); for n in m._foot: m._plant(n)
			var g: Transform3D = m.ground(); var b := deg_to_rad(turn); var me: Vector3 = g * (Vector3(sin(b), 0, cos(b)) * far)
			for i in 50: m._wait = 99.0; m.advance(1.0 / 60.0, me, false)
			m._begin(8); var leg: String = m._near_leg(); var said := [0.0, 0.0]; var done := [false, false]
			for i in 100:
				m.advance(1.0 / 60.0, me, false)
				var long: float = (act.part("Hip_" + leg).origin as Vector3).distance_to(act.part("Foot_" + leg).origin) / 3.875
				for k in 2:
					if not done[k] and m.clip_time >= [0.92, 1.26][k]: done[k] = true; said[k] = snappedf(long, 0.01)
			m.fire.hits.clear(); print("P 距離 ", far, " 向き ", turn, " ", leg, " 踏む ", said[0], " 杭 ", said[1], " 着いた所と相手 ", snappedf(m._spot.distance_to(me), 0.1))
	quit()
