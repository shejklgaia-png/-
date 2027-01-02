extends "res://tools/bikeman/film.gd"
## 動きを作る前に、形だけを置いて、いつもの戦闘の画面で撮る。
## job: {out, level, poses:[{tag, side, up, deep, yaw, swing, roll, sp, sy, ...}]}  値の読み方は bikeman_arc.gd の _key と同じ。
## ほかの鍵は bikeman_actor.gd の REST の名前で、そのまま形へ渡す。shot は "" いつもの画面 / "side" など
func _run() -> void:
	clock = Clock.new(60.0)
	await _load({"seed": 2})
	var m: Object = w._moves
	clock.pause()
	await _wait_idle()
	m.automatic = false
	m._wait = 9999.0
	w.player.global_position = Vector3(0, w.player.global_position.y, 4.0)
	for p: Dictionary in job.poses:
		var spot: Vector3 = w.player.global_position * Vector3(1, 0, 1)
		for i in int(p.get("wait", 50)):
			m.phase = "idle"
			m._sway_share = 0.0
			m._drag = Vector2.ZERO
			m._tween.clear()
			for k: String in m._val:
				m._val[k] = float(p.get(k, {"lw": 1.0, "look": 0.0}.get(k, 0.0)))
			m._val.y = float(p.up) - float(m.HEIGHT_MID)
			m._val.yaw = 0.0
			m._square = 1.0
			var share: float = float(p.get("lp", clampf(float(p.swing) * 0.62 - 12.0, -58.0, 46.0)))
			m._val.lp = share
			m._val.pitch = share + 20.0 - float(p.swing)
			# 敵はいつも画面の奥(-Z)。横は画面の右が+
			m._root.global_position = Vector3(spot.x + float(p.side), m._root.global_position.y, spot.z - float(p.deep))
			m._root.rotation.y = deg_to_rad(float(p.yaw))
			await process_frame
		await _shot("%s_%s.jpg" % [job.out, p.tag], p.get("shot", ""))
		# 影絵用に、敵だけを1色で塗ってもう1枚
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color(1, 0, 1)
		var old := []
		for mesh: MeshInstance3D in w._actor.meshes:
			old.append(mesh.material_override)
			mesh.material_override = ink
		await _shot("%s_%s_k.jpg" % [job.out, p.tag], p.get("shot", ""))
		for i in old.size():
			w._actor.meshes[i].material_override = old[i]
		print("STILL ", p.tag, " tip ", w._actor.tip_point() - spot, " hip ", w._actor.hip_point() - spot)
	RenderingServer.render_loop_enabled = true
	quit()
