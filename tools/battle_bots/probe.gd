extends SceneTree
## 技ごとに、決まった動きをする相手へ1回ずつ出し、当たるかを数える。避け方の表(kite_answers.json)を、思い込みでなく結果から作るため。
## job: {scene, tuning, level, moves:[番号], dists:{番号:[..]}, acts:[[名前, 種類, 向き, 早さ..]], lost}
var job: Dictionary
var w: Node
var pilot: RefCounted
const Pilot := preload("res://tools/battle_bots/pilot.gd")

func _initialize() -> void:
    job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])); _run.call_deferred()

func _run() -> void:
    seed(1); load(job.tuning).set("force", job.level); change_scene_to_file(job.scene)
    for i in 1200:
        await process_frame
        if current_scene != null and current_scene.is_node_ready():
            w = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
            if w != null and w.get("_live") == true: break
    var m: Object = w._moves
    for i in 500:
        await physics_frame
        if m.phase == "idle": break
    var view: RefCounted = load(job.view).new(); view.setup(w); pilot = Pilot.new(); pilot.setup(w, view, "expert", "free", 1)
    load(job.tuning).set("feint", 0.0); m.automatic = false; w.player_hp = 1000000.0; w.part_stats["max_hp"] = 1000000.0
    if str(job.get("lost", "")) != "":
        for side in str(job.lost):          # b 下半身、l r 左右の翼。この順に壊す
            w.locked_target_part_id = "lower" if side == "b" else "wing_" + side
            w._apply_target_part_damage("melee", 1, 999.0, 0.0, 0.0)
            for i in 700:
                await physics_frame
                if m.phase == "idle" and i > 60: break
            m._wait = 99.0
    for n in job.moves:
        for d in job.dists[str(int(n))]:
            var line := "%-8s %4.1fm " % [m.MOVES[int(n)].clip, d]
            for a: Array in job.acts:
                line += "| " + str(a[0]) + " "
                for lead in a.slice(3) if a.size() > 3 else [0.0]: line += str(await _try(m, int(n), float(d), a[1], a[2], float(lead)))
            print("P ", line)
    quit()

func _try(m: Object, n: int, d: float, act: String, way: String, lead: float) -> String:
    w.target_hp = 1800; w.stagger_value = 0.0; w.energy = 100.0; w.shield = 100.0; w.energy_exhausted = false; w._cancel_attack(); w.damage_reaction_active = false; w.guard_break_remaining = 0.0
    pilot.still(); pilot._release_guard(); w.queued_step_flick = Vector2.ZERO
    m._idle(99.0); m._drift = Vector3.ZERO; m.furious = false
    w.target.position = Vector3(0, w.target.position.y, 0); w.target.rotation.y = 0.0; w.player.global_position = Vector3(0, 0, d if m.MOVES[n].get("side", "") != "back" else -d); w.player.reset_physics_interpolation()
    m._player_last = Vector3.INF; m._player_run = Vector3.ZERO
    for i in 25: await physics_frame
    var hp: float = w.player_hp; var hits := 0; m._begin(n); var hit0: float = m._m.hit[0][0] if not m._m.hit.is_empty() else (m._m.grab[0] if m._m.has("grab") else 9.0)
    var goes: Array = []                      # 当たりの始まりごとに1回動く
    for h: Array in m._m.hit: goes.append(float(h[0]))
    if goes.is_empty(): goes = [hit0]
    var k := 0; var out := Vector3.BACK; var hold := 0.0; var hitstr := ""
    for i in 420:
        await physics_frame
        if m.phase != "attack": break
        out = (pilot.me() - pilot.boss()).normalized()
        if k < goes.size() and m.clip_time >= goes[k] - lead:
            k += 1
            if act == "step" or act.begins_with("go") and way != "stand": pilot.step(pilot.way_of(way, out))
            elif act == "guard": pilot.guard(9.0)
        if act == "run": pilot.run(pilot.way_of(way, out))
        elif act.begins_with("go"): pilot.run(Vector3.UP.cross(out) * (0.5 if act.begins_with("go+") else -0.5) - out)   # 横へ回りながら詰め寄る途中で避け、避けた後もまた詰め寄る(仮想プレイヤーの普段の足)
        if w._held: hits += 1; w._release_grab(); m._idle(9.0); break
        if w.player_hp < hp - 0.01: hits += 1; hp = w.player_hp
    return "12345"[mini(hits, 5) - 1] if hits > 0 else "."
