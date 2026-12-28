extends Node
## 剣の動きを実際のゲームの表示姿勢で1つずつ出し、刃が通った場所を記録する。
## 剣の動きを作り直した時、新しい剣を足した時に使う。記録から make_paths.py が assets/sword_fx/paths.gd を作る:
##   godot --headless --path . --fixed-fps 240 res://tools/sword_fx/record.tscn -- only=ROYAL out=/tmp/sword_fx
## only は RUNS の名前（カンマで複数）。省くと全部。
const RUNS := {
    "GREAT": {"weapon": "GS"}, "KATANA": {"weapon": "K"}, "RAPIER": {"weapon": "RPA"},
    "BLADE": {"head": "TWN", "torso": "TWN", "arms": "TWN", "legs": "TWN"},
    "GHEAVY": {"combo": ["GREAT", "GHEAVY"], "weapon": "GS", "clips": ["GHEAVY_1@0", "GHEAVY_2@1", "GHEAVY_A@2", "GHEAVY_M@2"]},
    "FLOW": {"combo": ["GREAT", "FLOW"], "weapon": "GS", "clips": ["FLOW_1@0", "FLOW_A@1", "FLOW_M@1", "FLOW_U_K@1", "FLOW_U_V@1", "FLOW_U_U@1", "FLOW_U_SR@1", "FLOW_U_SL@1", "FLOW_SR_K@1", "FLOW_SR_V@1", "FLOW_SR_U@1", "FLOW_SR_SR@1", "FLOW_SR_SL@1", "FLOW_SL_K@1", "FLOW_SL_V@1", "FLOW_SL_U@1", "FLOW_SL_SR@1", "FLOW_SL_SL@1"]},
    "ROYAL": {"combo": ["LONG", "ROYAL"], "weapon": "LSA", "clips": ["ROYAL_1@0", "ROYAL_2@1", "ROYAL_3@2", "ROYAL_L1@0", "ROYAL_R1@0",
        "ROYAL_L2@1", "ROYAL_R2@1", "ROYAL_2L@1", "ROYAL_2R@1", "ROYAL_3L@2", "ROYAL_3R@2"]},
    "RUSH": {"combo": ["TWIN", "RUSH"], "weapon": "TBA", "clips": ["RUSH_1@0", "RUSH_2@1", "RUSH_F@1", "RUSH_R@1", "RUSH_L@1"]},
    "QUICK": {"combo": ["TWIN", "QUICK"], "weapon": "TBA", "clips": ["QUICK_1@0", "QUICK_2@1", "QUICK_3@2", "QUICK_4@3", "QUICK_5@4",
        "QUICK_R@1", "QUICK_L@1", "QUICK_B@1", "QUICK_F@1", "QUICK_BF@1"]},
    "IAI": {"combo": ["KATANA", "IAI"], "weapon": "K", "clips": ["IAI_1@0", "IAI_2@1", "IAI_B@1"]},
    "KHEAVY": {"combo": ["KATANA", "KHEAVY"], "weapon": "K", "clips": ["KHEAVY_1@0", "KHEAVY_2@1", "KHEAVY_3@2", "KHEAVY_F@2", "KHEAVY_F2@2"]},
    "SCYTHE": {"head": "BLD", "torso": "BLD", "arms": "BLD", "legs": "BLD", "weapon": "BDB", "clips": ["SCYTHE_1@0", "SCYTHE_2@1", "SCYTHE_3@2"]}}
var game: Node
signal late

## 表示の計算がすべて終わった時に測る。
func _process(_delta: float) -> void:
    late.emit()

func _ready() -> void:
    var opt := {"out": "user://sword_fx", "only": ",".join(RUNS.keys())}
    for a in OS.get_cmdline_user_args():
        opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
    DirAccess.make_dir_recursive_absolute(opt["out"])
    game = load("res://scenes/main_world.tscn").instantiate()
    add_child(game)
    for i in 20:
        await get_tree().physics_frame
    if game.enemy_shooter != null:
        game.enemy_shooter.free()
        game.enemy_shooter = null
    game.auto_lock_enabled = false
    process_priority = 4096
    for name in String(opt["only"]).split(","):
        var found := {}
        for clip: String in RUNS[name].get("clips", ["NORMAL"]):
            if opt.has("clips") and not clip.get_slice("@", 0) in String(opt["clips"]).split(","):
                continue
            found[clip.get_slice("@", 0)] = await _play(RUNS[name], clip)
        var file := FileAccess.open("%s/%s.json" % [opt["out"], name], FileAccess.WRITE)
        file.store_string(JSON.stringify(found))
        file.close()
        print("SWORD_FX ", name, " ", found.keys())
    get_tree().quit()

func _play(run: Dictionary, job: String) -> Array:
    var label := job.get_slice("@", 0)
    var set_moves: bool = run.has("clips") # コンボセットの動き。無ければ、ふつうの連撃を通しで
    var gear: RefCounted = game.rig.equipment_handler
    if run.has("combo"):
        load("res://scripts/sera_hand_equipment_rules.gd").combo_slots[run.combo[0]] = run.combo[1]
    for slot in ["head", "torso", "arms", "legs"]:
        gear.call("select_part", slot, run.get(slot, "WHT"), false)
    gear.call("select_part", "weapon_l", "AMB", false)
    if run.has("weapon"):
        gear.call("select_part", "weapon_r", run.weapon, false)
    game._load_part_stats()
    game._cancel_attack()
    game._reset_target_after_respawn()
    game.locked_target_part_id = ""
    for i in 6:
        await get_tree().physics_frame
    game.player.position = Vector3(game.target.position.x, 0.0, game.target.position.z + 2.6)
    for i in 40:
        await get_tree().physics_frame
    game.energy = 99999.0
    game._start_attack()
    if set_moves:
        for i in 240:
            if game.combat_state == game.CombatState.STRIKE:
                break
            await late
        game.hit_stop_remaining = 0.0
        game.rig.call("set_combat_paused", false)
        game.arms_go = "Claw_0_" + label
        game._start_strike(int(job.get_slice("@", 1)))
    var rows: Array = []
    while rows.size() < 1600:
        await late
        game.energy = 99999.0
        var clip := String(game.rig.current_clip)
        if set_moves and clip != "Claw_0_" + label:
            break
        if not set_moves:
            if game.combat_state == game.CombatState.IDLE and clip == String(game.rig.WAIT_CLIP):
                break
            if game.combat_state == game.CombatState.STRIKE and game.strike_index < 2 and not game.combo_queued:
                game._start_attack()
        var back: Transform3D = (game.player as Node3D).global_transform.orthonormalized().affine_inverse()
        var chest: Vector3 = back * (game.rig.get_node("Waist/Torso/Chest") as Node3D).global_position
        var row := {"clip": clip, "f": game._heavy_frame() if set_moves else float(game.rig.clip_time) * 60.0,
            "chest": [chest.x, chest.y, chest.z], "turn": [gear.strike_aim.turn.x, gear.strike_aim.turn.y]}
        var arms: bool = set_moves or game._claw_equipped()
        for side in ["R", "L"]:
            var line: PackedVector3Array = game.rig.call("get_claw_tip_lines", side) if arms else (
                game.rig.call("get_blade_world_segment") if side == "R" else PackedVector3Array())
            row[side] = Array(line).map(func(p: Vector3) -> Array: return [(back * p).x, (back * p).y, (back * p).z])
        rows.append(row)
    return rows
