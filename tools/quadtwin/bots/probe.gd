extends SceneTree
## 技ごとに、決まった動きをする相手へ出し、何回当たるかを数える。避け方の表(renso_view.gd)を、思い込みでなく結果から作るため。
## job: {moves:[[番号, 距離, 向き, side, {plan, furious}]], acts:[[名前, 種類, 向き, 早さ]], reps}
var job: Dictionary
var w: Node
var pilot: RefCounted
var view: RefCounted
const Pilot := preload("res://tools/quadtwin/bots/pilot.gd")

func _initialize() -> void:
	job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])); _run.call_deferred()

func _run() -> void:
	seed(1); load("res://quadtwin_gate/quadtwin_tuning.gd").set("force", "hard"); change_scene_to_file("res://quadtwin_gate/quadtwin_battle.tscn")
	for i in 1200:
		await process_frame
		if current_scene != null and current_scene.is_node_ready():
			w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
			if w != null and w.get("_live") == true: break
	var m: Object = w._moves
	for i in 500:
		await physics_frame
		if m.phase == "idle": break
	view = load("res://tools/quadtwin/bots/quadtwin_view.gd").new(); view.setup(w); pilot = Pilot.new(); pilot.setup(w, view, "expert", "free", 1)
	load("res://quadtwin_gate/quadtwin_tuning.gd").set("feint", 0.0); m.automatic = false; w.player_hp = 1000000.0; w.part_stats["max_hp"] = 1000000.0
	for one: Array in job.moves:
		var line := "%-6s %4.1fm %4.0f° %s " % [m.name_of(int(one[0])) + str(one[4].get("plan", "")), one[1], one[2], one[3]]
		for a: Array in job.acts: line += "| %s %s" % [a[0], await _try(m, one, a)]
		print("P ", line)
	quit()

func _try(m: Object, one: Array, a: Array) -> String:
	var said := ""
	for rep in int(job.get("reps", 2)):
		w.target_hp = 2000; w.stagger_value = 0.0; w.shield = 100.0; w.energy_exhausted = false; w._cancel_attack(); w.damage_reaction_active = false; w.guard_break_remaining = 0.0
		pilot.still(); pilot._release_guard(); w.queued_step_flick = Vector2.ZERO
		for s in ["L", "R"]:
			for n in m.drones._ids(s): m.drones.bugs[n].state = "docked"; w._actor.loose.erase(n)
			m.drones.squads[s].state = "docked"
		m.fire.clear(); m.fire._live.clear(); m._rest(99.0); m.furious = bool(one[4].get("furious", false)); m._hug = 0.0
		w.target.position = Vector3(0, w.target.position.y, 0); w.target.rotation.y = 0.0
		for k in m._foot: m._plant(k)
		var bear := deg_to_rad(float(one[2])); w.player.global_position = Vector3(sin(bear), 0, cos(bear)) * float(one[1]); w.player.reset_physics_interpolation()
		m._player_last = Vector3.INF; m._run = Vector3.ZERO; m.seed_with(rep * 13 + 5)
		var walk := str(a[1]) == "walk"
		for i in 20:
			if walk: pilot.run(pilot.way_of(a[2], (pilot.me() - pilot.boss()).normalized()))
			await physics_frame
		m._begin(int(one[0]), one[3])
		if one[4].has("plan"): m.drones.squads[m._side].plan = [one[4].plan]
		var hits := 0; var hp: float = w.player_hp; var seen := {}; var hold := 0
		for i in 900:
			w.energy = 100.0; pilot.now += 1.0 / 60.0; hold -= 1
			var t: Dictionary = view.threat()
			if walk: pilot.run(pilot.way_of(a[2], (pilot.me() - pilot.boss()).normalized()))
			elif not t.is_empty() and not seen.has(t.key) and float(t.eta) <= float(a[3]):
				seen[t.key] = 1
				var way: Vector3 = pilot.way_of(a[2], (pilot.me() - pilot.boss()).normalized())
				if a[1] == "step": pilot.step(way)
				elif a[1] == "run": pilot._run_way = way; hold = roundi(float(a[4]) * 60.0)
				elif a[1] == "guard": pilot.guard(9.0)
			if not walk and a[1] == "run":
				if hold > 0: pilot.run(pilot._run_way)
				elif hold == 0: pilot.still()
			await physics_frame
			if w.player_hp < hp - 0.01: hits += 1; hp = w.player_hp
			if m.phase != "attack" and not m.drones.busy() and m.fire._live.is_empty(): break
		said += str(mini(hits, 9)) if hits > 0 else "."
	return said
