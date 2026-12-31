extends SceneTree
## 技を1つずつ出し、毎コマの姿勢と当たりを書き出す。食い込みの検査(coll.py)と、当たりの確かめに使う。
## godot --headless --fixed-fps 60 --path . -s res://tools/downburst/bots/trace.gd -- 出力.json 技:距離:向き:後半か[:動き] ...   動き: stand / left / right / out / in
const Pilot := preload("res://tools/downburst/bots/pilot.gd")
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var out := []
	seed(1); load("res://downburst_gate/downburst_tuning.gd").set("force", "hard"); change_scene_to_file("res://downburst_gate/downburst_battle.tscn")
	var w: Node = null
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves
	load("res://downburst_gate/downburst_tuning.gd").set("feint", 0.0)
	w.player_hp = 1000000.0; w.part_stats["max_hp"] = 1000000.0; m.automatic = false
	var view: RefCounted = load("res://tools/downburst/bots/downburst_view.gd").new(); view.setup(w)
	var pilot := Pilot.new(); pilot.setup(w, view, "expert", "free", 1)
	var log_ := func(name: String) -> Dictionary:
		var q: Dictionary = m._actor.q.duplicate(); q["t"] = snappedf(m.clip_time, 0.001); q["clip"] = m.clip; q["fanL"] = m._actor.fan.L; q["fanR"] = m._actor.fan.R; q["big"] = m._actor.big; q["name"] = name; return q
	var frames := []
	for i in 400:
		await physics_frame
		if m.phase == "entry": frames.append(log_.call("登場"))
		if m.phase == "idle": break
	out.append({"name": "登場", "frames": frames})
	for one: String in a.slice(1):
		var p := one.split(":"); var n := int(p[0]); var bear := deg_to_rad(float(p[2])); frames = []
		m._rest(99.0); m.furious = p[3] == "1"; m.fire.whirls.clear(); m.fire.clear(); w.damage_reaction_active = false; w.energy = 100.0; w.stagger_value = 0.0; w.target_hp = 2000; w.shield = 100.0; w.guard_break_remaining = 0.0
		w.target.position = Vector3(0, w.target.position.y, 0); w.target.rotation.y = 0.0; m._velocity = Vector3.ZERO; pilot.still()
		w.player.global_position = Vector3(sin(bear), 0, cos(bear)) * float(p[1]); w.player.reset_physics_interpolation()
		for i in 60:
			await physics_frame
			w.target.rotation.y = 0.0; w.target.position = Vector3(0, w.target.position.y, 0); w.player.global_position = Vector3(sin(bear), 0, cos(bear)) * float(p[1])
		if n > 0: m._begin(n)
		elif n == -1: m.interrupt(true, true)
		elif n == -2: m.broken = {"L": false, "R": false}; m.interrupt(false, true)
		elif n == -3: m.fall()
		var hp: float = w.player_hp; var got := []; var far := 0.0; var was := Vector3.ZERO; var act: String = p[4] if p.size() > 4 else "stand"
		for i in 720:
			w.energy = 100.0
			if act != "stand": pilot.run(pilot.way_of(act, (pilot.me() - pilot.boss()).normalized()))
			await physics_frame
			var k: Dictionary = log_.call(one); var me: Vector3 = w.player.global_position; var g: Transform3D = m.ground(); var rel := g.affine_inverse() * me
			k["me"] = [snappedf(rel.x, 0.01), snappedf(rel.z, 0.01)]; k["at"] = [g.origin.x, g.origin.z, w.target.rotation.y]; k["hub"] = m._actor.mouth().origin.y; var sp: Vector3 = g.affine_inverse() * m._spot; k["spot"] = [snappedf(sp.x, 0.01), snappedf(sp.z, 0.01)]; k["gap"] = m._gap(me)
			if w.player_hp < hp - 0.01: got.append([snappedf(m.clip_time, 0.01), roundi(hp - w.player_hp), w.last_blow_tag, k.me]); hp = w.player_hp
			frames.append(k)
			if m.phase == "idle" or m.phase == "fall" and m.clip_time > 4.6: break
		var spot: Vector3 = m.ground().affine_inverse() * m._spot
		print("T ", one, " ", m.name_of(n), " 秒 ", snappedf(frames.size() / 60.0, 0.1), " 当たり ", got, " 終わりの相手 ", frames[-1].me)
		out.append({"name": one, "frames": frames, "hits": got})
	var f := FileAccess.open(a[0], FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close()
	quit()
