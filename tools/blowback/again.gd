extends Node
## シールドが切れた後に何コマごとに当て続けるかを変えて、受けた数と操作が戻るまでの長さを測る
func _ready() -> void:
    var game: Node = load("res://scenes/bittaran_battle_world.tscn").instantiate()
    add_child(game)
    if game.has_method("begin_mission_battle"): game.call("begin_mission_battle")
    RenderingServer.render_loop_enabled = false
    for i in 20: await get_tree().physics_frame
    for legs in OS.get_cmdline_user_args()[0].split(","):
        game.rig.equipment_handler.call("select_part", "legs", legs, false)
        game._load_part_stats()
        for gap in [1, 12, 20, 34, 36, 40, 60, 999]:
            game.player.global_position = Vector3(game.target.global_position.x, 0, game.target.global_position.z + 7.0)
            game.guard_break_remaining = 0.0
            for i in 60:
                hush(game); game.player_hp = 9999.0; game.energy = 50.0
                await get_tree().physics_frame
            game.keyboard_guard_held = true
            for i in 25:
                hush(game); await get_tree().physics_frame
            game.shield = 5.0
            game.keyboard_guard_held = false
            var d := Vector3(0, 0, 1)
            game._on_enemy_projectile_hit(game.player.global_position, d, false, 1, false, 1.5)
            var from: Vector3 = game.player.global_position
            var took := []; var since := 0; var t := 0; var safe := -1; var most := 0.0; var hits := 0
            while game.damage_reaction_active and t < 900:
                hush(game); await get_tree().physics_frame
                t += 1; since += 1
                if game._knockdown_safe() and safe < 0: safe = t
                if since >= gap:
                    var was: int = game.guard_break_hits
                    var hp: float = game.player_hp
                    game._on_enemy_projectile_hit(game.player.global_position, d, false, 1, false, 0.2)
                    if game.player_hp < hp - 0.001:
                        took.append(t); since = 0
                    elif was != game.guard_break_hits: took.append(-t)
            print("AG %s 規定%d 間隔%d: 受けた%s 無敵%d〜%d 動けない%.2f秒 飛んだ%.1fm SH%.0f 残り%.2f" % [legs, int(game.part_stats.get("down_hits", 3)), gap, took, safe, t, t / 60.0, (game.player.global_position - from).length(), game.shield, game.guard_break_remaining])
    get_tree().quit()
func hush(game) -> void:
    game.target_move_enabled = false
    for k in ["cooldown","rest","cooldown_remaining"]:
        if k in game.bittaran_attacks: game.bittaran_attacks.set(k, 5.0)
    if game.get("bittaran_railgun") != null: game.bittaran_railgun.set_process(false)
