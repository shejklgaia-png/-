extends "res://tools/flow_motion/play.gd"
## ビットタラン戦を、簡単な決まりで動く指で通す。auto=溜める段 dodge=1 で脚の攻撃をはじいて避ける ticks=最長
func _ready() -> void:
    process_priority = 4096
    opt.merge({"auto": "1", "dodge": "1", "level": "normal", "ticks": "7200"}, true)
    for a in OS.get_cmdline_user_args(): opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
    RenderingServer.render_loop_enabled = false
    load("res://scripts/bittaran_tuning.gd").level = opt.level
    game = load("res://scenes/bittaran_battle_world.tscn").instantiate()
    add_child(game)
    for i in 20: await get_tree().physics_frame
    var rules: GDScript = load("res://scripts/sera_hand_equipment_rules.gd")
    rules.combo_slots["GREAT"] = opt.combo
    var gear: RefCounted = game.rig.equipment_handler
    for slot in ["head", "torso", "arms", "legs"]: gear.call("select_part", slot, opt.arms if slot == "arms" else opt.body, false)
    gear.call("select_part", "weapon_l", "AMB", false)
    gear.call("select_part", "weapon_r", opt.weapon, false)
    game._load_part_stats()
    game._restart_fight()
    for i in 90: await get_tree().physics_frame
    var size := get_viewport().get_visible_rect().size
    var home := Vector2(size.x * 0.5, size.y * 0.78)
    var hp: float = game.target_hp
    var mine: float = game.player_hp
    var last := ""
    var seen := ""
    var hits := {}
    var before: int = game.target_hp
    var lost := 0.0
    var flick := -1
    var way := 1.0
    var shots := 0
    var held := false
    var side_way := 1.0
    var start := Vector3.ZERO
    var drifted := []
    var log := []
    if opt.has("frames"): DirAccess.make_dir_recursive_absolute(opt.frames)
    var count := {"溜め": 0, "斬り": 0, "当たり": 0, "溜め中の被弾": 0, "回避": 0}
    for tick in int(opt.ticks):
        var pose: Dictionary = game.bittaran_attack_frame.get("r5", {})
        var danger := false
        if not pose.is_empty() and game.bittaran_attacks != null and not bool(game.bittaran_attacks.get("hit_consumed")):
            var t := float(pose["t"])
            danger = t < float(pose["hit_end"]) and t > float(pose["hit_end"]) - 0.34
        var key := "%s" % game.bittaran_attack_frame.get("id", "") if danger else ""
        if opt.dodge == "1" and danger and seen != key and flick < 0:
            seen = key
            flick = 0
            way = -way
            count["回避"] += 1
        if not danger: seen = ""
        if flick >= 0:
            if flick == 0:
                if held: touch(home + Vector2(side_way * 104.0, 0.0), false)
                held = false
                touch(home, true)
            elif flick < 5: move(home + Vector2(way * 40.0 * flick, 0.0))
            else:
                touch(home + Vector2(way * 180.0, 0.0), false)
            flick = -1 if flick >= 5 else flick + 1
        elif tick % 4 == 0 or held:
            var charging: bool = game.combat_state == game.CombatState.STRIKE and game.has_method("_arms_floating") and game._arms_floating()
            if opt.has("drift") and charging and game.arms_level < int(opt.auto):
                # 指を置いたまま、溜めながら左右へ飛ぶ
                if not held:
                    held = true
                    side_way = -side_way
                    start = game.player.position
                    touch(home, true)
                    for k in 4: move(home + Vector2(side_way * 26.0 * (k + 1), 0.0))
            elif held:
                held = false
                touch(home + Vector2(side_way * 104.0, 0.0), false)
                drifted.append(snappedf(start.distance_to(game.player.position), 0.01))
            elif not charging or game.arms_level >= int(opt.auto):
                touch(home, true)
                touch(home, false)
        await late
        var clip: String = game.arms_clip.trim_prefix("Claw_0_") if game.combat_state == game.CombatState.STRIKE else "state%d" % game.combat_state
        if clip != last:
            if clip in ["GHEAVY_1", "GHEAVY_2", "GHEAVY_3"]: count["溜め"] += 1
            if clip.begins_with("GHEAVY_A"): count["斬り"] += 1
            if opt.has("say"): print("T%d %s 段%d 距離%.2f 的%s 高さ%.2f" % [tick, clip, game.arms_level, game._distance_to_attack_target_surface(game.player.position), game.locked_target_part_id, game.rig.twin_arms.lift])
            last = clip
        if game.target_hp < hp:
            count["当たり"] += 1
            var k: String = clip + "/" + str(game.locked_target_part_id)
            hits[k] = hits.get(k, []) + [int(hp - game.target_hp)]
        hp = game.target_hp
        if game.player_hp < mine:
            lost += mine - game.player_hp
            if last in ["GHEAVY_1", "GHEAVY_2", "GHEAVY_3"] or clip.begins_with("GHEAVY"): count["溜め中の被弾"] += 1
            game.player_hp = float(game.part_stats.get("max_hp", 800.0))
        mine = game.player_hp
        log.append({"clip": clip, "level": game.arms_level, "hit": game.target_hp < before, "finger": way * 9.0 if flick >= 0 else side_way if held else 0.0})
        before = game.target_hp
        if opt.has("frames") and tick >= int(opt.get("from", "0")) and tick % int(opt.step) == 0:
            RenderingServer.render_loop_enabled = true
            await RenderingServer.frame_post_draw
            get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [opt.frames, shots], 0.9)
            shots += 1
            RenderingServer.render_loop_enabled = false
        if hp <= 0:
            print("TT 撃破 %.1f秒" % (tick / 60.0))
            break
    print("TT %s 残り%d 受けたダメージ%d %s" % [opt, hp, lost, count])
    for k in hits: print("TT ", k, " ", hits[k].size(), "回 平均", snappedf(hits[k].reduce(func(a, b): return a + b, 0) / float(hits[k].size()), 0.1))
    print("TT 溜めながら動いた距離 ", drifted)
    if opt.has("log"):
        var f := FileAccess.open(opt.log, FileAccess.WRITE)
        f.store_string(JSON.stringify(log))
        f.close()
    get_tree().quit()
