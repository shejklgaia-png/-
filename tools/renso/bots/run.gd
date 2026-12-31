extends SceneTree
## ボス戦を、仮想プレイヤーに画面なしで戦わせて数える。run.py から呼ぶ。
## godot --headless --fixed-fps 60 --path . -s res://tools/renso/bots/run.gd -- job.json
const Pilot := preload("res://tools/renso/bots/pilot.gd")
var job: Dictionary
var world: Node
var pilot: RefCounted
var view: RefCounted
var out: Array = []

func _initialize() -> void:
    job = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
    if OS.has_environment("SERA_GEAR"):   # 右手の武器だけを替えて測る(保存の無い新しい場所で走るので、ほかは標準のまま)
        var cfg := ConfigFile.new(); cfg.set_value("equipment", "schema_version", 2); cfg.set_value("equipment", "legs", "WHT"); cfg.set_value("equipment", "weapon_r", OS.get_environment("SERA_GEAR"))
        cfg.save("user://sera_equipment.cfg")
    _run.call_deferred()

func _run() -> void:
    for f: Dictionary in job.fights:
        out.append(await _fight(f))
        print("FIGHT ", JSON.stringify(out[-1]))
    quit()

func _fight(f: Dictionary) -> Dictionary:
    seed(int(f.seed))
    if job.has("level") and ResourceLoader.exists(str(job.tuning)):
        load(str(job.tuning)).set("force", job.level)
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
            if v.get_script() != null and v.get_script().resource_path.get_file() in ["sera_scene_id_outlines.gd", "sera_far_side.gd", "sera_battle_stage.gd", "renso_ground.gd", "renso_joined.gd", "sera_clean_training_hud.gd", "sera_runtime_perf.gd"]: v.set_process(false)
    var limit: float = float(job.get("limit", 420.0))
    if f.has("put"):                       # 試しに変える数字(調整の周回で使う)
        for k: String in f.put: load(str(job.tuning)).set(k, f.put[k])
    world._moves.seed_with(int(f.seed) * 7 + 1)
    view = load(job.view).new(); view.setup(world)
    pilot = Pilot.new(); pilot.setup(world, view, f.who, f.get("habit", "free"), int(f.seed))
    if f.has("trick"):
        var t: Script = load("res://tools/renso/bots/tricks.gd")
        pilot.trick = t.new(); pilot.trick.setup(world, view, str(f.trick))
    var m: Object = world._moves
    var hp: float = world.player_hp
    var full := hp
    var boss_full: int = world.target_hp
    if OS.has_environment("SERA_GEAR"): print("GEAR ", world.rig.call("get_equipment_selection", "weapon_r"))
    var t := 0.0
    var hurt := {}; var struck := {}; var used := {}; var guarded := {}
    var last_id := 0; var last_clip := 0.0; var last_name := ""; var quiet := 0.0; var quiet_max := 0.0
    var gape := 0.0; var knelt := 0; var late := {"time": 0.0, "lost": 0.0, "given": 0}      # late = 最初の部位が壊れた後の合計
    #          # 隙の合計(秒)、膝をついている間に与えた損傷
    var shattered := 0; var was_break := 0.0; var chase_hits := 0
    var broke: Array = []; var hits := 0; var dealt := {"open": 0, "other": 0, "back": 0}; var bhp := boss_full
    var lost := {"boss": 0.0, "me": 0.0, "far": 0.0, "gun": 0.0, "check": 0.0}; var leap_at := -99.0; var leap_min := 999.0; var leap_n := 0; var room := {"near": 0.0, "mid": 0.0, "far": 0.0}; var near_in := {}; var shield: float = world.shield; var stage_at := {}; var causes := {}
    while t < limit and is_instance_valid(world) and not world._finished:
        await physics_frame
        t += 1.0 / 60.0
        if not is_instance_valid(world) or world._finished: break
        if m.phase == "attack" and (last_id != m.id or m.clip_time < last_clip):
            var n: String = m.name_of(m.id); used[n] = int(used.get(n, 0)) + 1
        var apart: float = view.gap() if view.has_method("gap") else pilot.gap()
        room["near" if apart < 2.0 else ("mid" if apart < 5.0 else "far")] += 1.0 / 60.0
        if apart < 2.0: near_in[world._moves.clip] = near_in.get(world._moves.clip, 0.0) + 1.0 / 60.0
        if t > 6.0 and world.camera != null:     # 画面から外れた時間。ボスの胴、自機、砲の先
            var box: Rect2 = world.get_viewport().get_visible_rect(); var cam: Camera3D = world.camera
            var see := func(p: Vector3) -> bool: return not cam.is_position_behind(p) and box.has_point(cam.unproject_position(p))
            if not see.call(world.target.global_position * Vector3(1, 0, 1) + Vector3.UP * 2.0): lost.boss += 1.0 / 60.0
            if not see.call(world.player.global_position + Vector3.UP): lost.me += 1.0 / 60.0
            if not see.call(m._muzzle("L").origin) or not see.call(m._muzzle("R").origin): lost.gun += 1.0 / 60.0
            if not see.call(world.target.global_position + cam.global_basis.x * 40.0): lost.check += 1.0 / 60.0   # 必ず外れる点。数え方そのものの確かめ
            lost.far = maxf(lost.far, apart)
        if m.leaps > leap_n: leap_n = m.leaps; leap_min = minf(leap_min, t - leap_at); leap_at = t
        quiet = 0.0 if m.phase == "attack" else quiet + 1.0 / 60.0
        quiet_max = maxf(quiet_max, quiet)
        if m.phase == "attack": last_name = m.name_of(m.id)
        last_id = m.id if m.phase == "attack" else 0; last_clip = m.clip_time
        if world.guard_break_remaining > 0.0 and was_break <= 0.0: shattered += 1
        was_break = world.guard_break_remaining
        if world.player_hp < hp - 0.01 and m.get("chase") != null and m.chase.live: chase_hits += 1
        if world.player_hp < hp - 0.01:
            last_name = world.last_blow_tag
            var why := _why(m); causes[why] = int(causes.get(why, 0)) + 1; hurt[last_name] = float(hurt.get(last_name, 0.0)) + hp - world.player_hp; struck[last_name] = int(struck.get(last_name, 0)) + 1; hits += 1
            if not broke.is_empty(): late.lost += hp - world.player_hp
        hp = world.player_hp
        if world.guard_active and world.shield < shield - 3.0: guarded[world.last_blow_tag] = int(guarded.get(world.last_blow_tag, 0)) + 1
        shield = world.shield
        if world.target_hp < bhp:
            var d: int = bhp - world.target_hp
            var ahead: Vector3 = world.target.global_transform.basis.z
            var off: Vector3 = world.player.global_position - world.target.global_position; off.y = 0
            if m.clip == "膝つき": knelt += d
            if not broke.is_empty(): late.given += d
            dealt["open" if view.opening() > 0.0 else "other"] += d
            if off.normalized().dot(ahead) < -0.2: dealt.back += d
            bhp = world.target_hp
        if view.opening() > 0.0: gape += 1.0 / 60.0
        if not broke.is_empty(): late.time += 1.0 / 60.0
        for id in ["leg_l", "leg_r", "spade_l", "spade_r"]:
            if not world.target_parts.is_intact(id) and not stage_at.has(id): stage_at[id] = snappedf(t, 0.1); broke.append([id, snappedf(t, 0.1)])
        pilot.tick(1.0 / 60.0)
    var ok := is_instance_valid(world)
    var r := {"who": f.who, "habit": f.get("habit", "free"), "trick": f.get("trick", ""), "seed": f.seed, "win": ok and world.target_hp <= 0, "time": snappedf(t, 0.1),
        "left": snappedf(maxf(0.0, world.player_hp) / full, 0.01) if ok else 0.0, "full": full, "boss": world.target_hp if ok else -1, "boss_full": boss_full, "hurt": hurt, "struck": struck, "used": used, "guarded": guarded,
        "near_in": near_in, "shattered": shattered, "chased": m.chase.count if ok and m.get("chase") != null else 0, "chase_hits": chase_hits, "hits": hits, "causes": causes, "steps": pilot.steps, "starved": pilot.starved, "taps": pilot.taps, "quiet": snappedf(quiet_max, 0.1), "front": snappedf(pilot.front / maxf(t, 0.1), 0.01), "back": snappedf(pilot.back / maxf(t, 0.1), 0.01), "dealt": dealt, "room": room, "lost": lost, "leaps": leap_n, "leap_min": snappedf(leap_min, 0.1), "broke": broke, "gape": snappedf(gape, 0.1), "knelt": knelt, "late": late, "timeout": t >= limit}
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
