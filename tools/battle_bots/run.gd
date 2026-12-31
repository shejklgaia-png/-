extends SceneTree
## ボス戦を、仮想プレイヤーに画面なしで戦わせて数える。run.py から呼ぶ。
## godot --headless --fixed-fps 60 --path . -s res://tools/battle_bots/run.gd -- job.json
const Pilot := preload("res://tools/battle_bots/pilot.gd")
var job: Dictionary
var world: Node
var pilot: RefCounted
var view: RefCounted
var out: Array = []

func _initialize() -> void:
    job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
    _run.call_deferred()

func _run() -> void:
    var gear := OS.get_environment("SERA_GEAR")      # 右手の武器の型式。間合いの違う武器でも試す時
    if gear != "":
        var rules: GDScript = load("res://scripts/sera_hand_equipment_rules.gd")
        var kit := ConfigFile.new()
        kit.set_value("equipment", "schema_version", 2)
        kit.set_value("equipment", "weapon_r", gear)
        if rules.get_script_constant_map().TWO_HANDED.has(gear): kit.set_value("equipment", "weapon_l", "NONE")
        kit.save("user://sera_equipment.cfg")
    for f: Dictionary in job.fights:
        out.append(await _fight(f))
        print("FIGHT ", JSON.stringify(out[-1]))
    quit()

func _fight(f: Dictionary) -> Dictionary:
    seed(int(f.seed))
    if job.has("level") and ResourceLoader.exists(str(job.tuning)):
        load(str(job.tuning)).set("force", job.level)
    if OS.get_environment("KITE_HI") != "": load("res://kite_gate/kite_look.gd").set("fine", true)      # ハイ版で描く
    change_scene_to_file(job.scene)
    world = null
    for i in 1200:
        await process_frame
        if current_scene != null and current_scene.is_node_ready():
            world = current_scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame/BittaranBattleWorld")
            if world != null and world.get("_live") == true: break
    if OS.has_environment("LISTPROC"):
        for v: Node in root.find_children("*", "", true, false):
            if v.is_processing() or v.is_physics_processing(): print("PROC ", v.is_processing(), v.is_physics_processing(), " ", v.name, " ", v.get_script().resource_path if v.get_script() != null else v.get_class())
    if job.get("bare", true):              # 描くだけの係を止める。動き、当たり、数字には関わらない(同じ種で結果が同じ事を確かめた)
        for v: Node in root.find_children("*", "", true, false):
            if v.get_script() != null and v.get_script().resource_path.get_file() in ["sera_scene_id_outlines.gd", "sera_far_side.gd", "sera_battle_stage.gd", "kite_ground_fx.gd", "kite_motion_trails.gd", "sera_clean_training_hud.gd", "kite_jets.gd", "sera_runtime_perf.gd"]: v.set_process(false)
    if OS.get_environment("SERA_GEAR") != "" and world != null:
        for v: Node in root.find_children("*", "", true, false):
            if v.get("equipment_handler") != null: print("GEAR ", v.equipment_handler.selected)
    if OS.get_environment("SERA_EN") == "B": world.part_stats["attack_energy"] = [0.0, 0.0, 0.0]      # 試しに、通常攻撃のEN消費を無くして比べる時だけ使う
    var limit: float = float(job.get("limit", 420.0))
    if f.has("put"):                       # 試しに変える数字(調整の周回で使う)
        for k: String in f.put: load(str(job.tuning)).set(k, f.put[k])
    if world._moves.get("_rng") != null: world._moves._rng.seed = int(f.seed) * 7 + 1
    view = load(job.view).new(); view.setup(world)
    pilot = Pilot.new(); pilot.setup(world, view, f.who, f.get("habit", "free"), int(f.seed))
    if f.has("trick"):
        var t: Script = load("res://tools/battle_bots/tricks.gd")
        pilot.trick = t.new(); pilot.trick.setup(world, view, str(f.trick))
    if f.has("weapon"): pass
    var m: Object = world._moves
    var hp: float = world.player_hp
    var full := hp
    var boss_full: int = world.target_hp
    var t := 0.0
    var hurt := {}; var struck := {}; var used := {}; var guarded := {}
    var last_id := 0; var last_clip := 0.0; var last_name := ""; var quiet := 0.0; var quiet_max := 0.0
    var broke: Array = []; var last_stage: Array = []; var hits := 0; var dealt := {"open": 0, "other": 0, "back": 0}; var bhp := boss_full
    var band := 2; var swaps := 0; var fresh := 0.0; var span := [0.0, 0.0, 0.0]
    var shield: float = world.shield; var stage_at := {}; var causes := {}
    while t < limit and is_instance_valid(world) and not world._finished:
        await physics_frame
        t += 1.0 / 60.0
        if not is_instance_valid(world) or world._finished: break
        if m.phase == "attack" and (last_id != m.id or m.clip_time < last_clip):
            var n: String = m.name_of(m.id); used[n] = int(used.get(n, 0)) + 1
            if world.get("_sockets") != null and world._sockets.stage() == 2: last_stage.append(m.id)          # 本体だけの段で出した技
        quiet = 0.0 if m.phase == "attack" else quiet + 1.0 / 60.0
        quiet_max = maxf(quiet_max, quiet)
        if m.phase == "attack": last_name = m.name_of(m.id)
        last_id = m.id if m.phase == "attack" else 0; last_clip = m.clip_time
        if world.player_hp < hp - 0.01:
            var why := _why(m); causes[why] = int(causes.get(why, 0)) + 1; hurt[last_name] = float(hurt.get(last_name, 0.0)) + hp - world.player_hp; struck[last_name] = int(struck.get(last_name, 0)) + 1; hits += 1
        hp = world.player_hp
        if world.guard_active and world.shield < shield - 3.0: guarded[last_name] = int(guarded.get(last_name, 0)) + 1
        shield = world.shield
        if world.target_hp < bhp:
            var d: int = bhp - world.target_hp
            var ahead: Vector3 = world.target.global_transform.basis.z
            var off: Vector3 = world.player.global_position - world.target.global_position; off.y = 0
            dealt["open" if view.opening() > 0.0 else "other"] += d
            if off.normalized().dot(ahead) < -0.2: dealt.back += d
            bhp = world.target_hp
        for id in ["lower", "wing_l", "wing_r"]:
            if not world.target_parts.is_intact(id) and not stage_at.has(id): stage_at[id] = snappedf(t, 0.1); broke.append([id, snappedf(t, 0.1)])
        # 間合い: 近(2.2m以内、剣が届く) 中(6.5mまで) 遠。行き来は、0.7秒より長く続いた時だけ数える
        var d: float = pilot.gap() if m.lift < 6.0 and not m.get("_afar") else 12.0
        var zone := 0 if d < 2.2 else (1 if d < 6.5 else 2)
        fresh = fresh + 1.0 / 60.0 if zone != band else 0.0
        if fresh > 0.7: band = zone; swaps += 1; fresh = 0.0
        span[band] += 1.0 / 60.0
        pilot.tick(1.0 / 60.0)
    var ok := is_instance_valid(world)
    var r := {"who": f.who, "habit": f.get("habit", "free"), "trick": f.get("trick", ""), "seed": f.seed, "win": ok and world.target_hp <= 0, "time": snappedf(t, 0.1),
        "left": snappedf(maxf(0.0, world.player_hp) / full, 0.01) if ok else 0.0, "full": full, "boss": world.target_hp if ok else -1, "boss_full": boss_full, "hurt": hurt, "struck": struck, "used": used, "guarded": guarded,
        "hits": hits, "causes": causes, "steps": pilot.steps, "starved": pilot.starved, "taps": pilot.taps, "quiet": snappedf(quiet_max, 0.1), "front": snappedf(pilot.front / maxf(t, 0.1), 0.01), "back": snappedf(pilot.back / maxf(t, 0.1), 0.01), "dealt": dealt, "broke": broke, "last_stage": last_stage, "span": span.map(func(x: float) -> float: return snappedf(x / maxf(t, 0.1), 0.01)), "swaps": swaps, "timeout": t >= limit}
    world = null
    return r

## 当たった時、指が何をしていたか。難しすぎるのか、腕の失敗なのかを分ける
func _why(m: Object) -> String:
    var p: Dictionary = pilot._plan
    if p.is_empty(): return m.clip + ":計画なし"
    if p.get("bad", "") != "": return "腕の失敗"
    if not p.get("known", false) and not p.get("done", false): return m.clip + ":気づく前"
    if not p.get("done", false): return m.clip + (":斬っていた" if world.combat_state != 0 else ":動く前")
    return m.clip + ":" + str(p.act) + str(p.get("way", "")) + ("・EN切れ" if p.get("dry", false) else "") + ("・振り中" if world.queued_step_flick != Vector2.ZERO else "")
