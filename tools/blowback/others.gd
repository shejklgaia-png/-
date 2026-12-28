extends Node
## ほかのボス: いろいろな所に立たせて当たりを受け、飛ぶ向きと、敵から見て外側との差を集める
var game: Node
func flat(v: Vector3) -> Vector3: return Vector3(v.x,0,v.z)
func _ready() -> void:
    process_priority = 4096
    var a := OS.get_cmdline_user_args(); var secs := float(a[1])
    var top: Node = load(a[0]).instantiate(); add_child(top)
    RenderingServer.render_loop_enabled = false
    for q in top.find_children("*", "", true, false):
        if q.get("player_hp") != null: game = q; break
    var rng := RandomNumberGenerator.new(); rng.seed = 5
    var full: float = 0.0; var was := false; var e0 := 9.0; var seen := {}; var n := 0; var worst := 0.0; var next := 400; var inward := 0
    for f in int(secs*60):
        await get_tree().physics_frame
        if f % 30 == 0 and f < 300 and game.has_method("begin_mission_battle"): game.call("begin_mission_battle")
        full = maxf(full, game.player_hp)
        if f < 300: continue
        game.player_hp = full
        if game.target_hp <= 0: break
        var on: bool = game.damage_reaction_active
        if on and (not was or game.damage_knockback_elapsed < e0) and not (game.get("_held") == true):
            var d: Vector3 = game.damage_knockback_direction; var out := flat(game.player.global_position - game.target.global_position)
            var g := rad_to_deg(d.angle_to(out)); n += 1; worst = maxf(worst, g); inward += int(g > 90.0)
            var mv = game.get("_moves"); var id := str(mv.get("id")) if mv != null else "?"
            if not seen.has(id): seen[id] = []
            seen[id].append(int(g))
        was = on; e0 = game.damage_knockback_elapsed if on else 9.0
        if on: next = f + 30
        elif f >= next and not (game.get("_held") == true):
            var out := flat(game.player.global_position - game.target.global_position); var r := out.length()
            var w := out.rotated(Vector3.UP, rng.randf_range(-.6,.6)).normalized() * rng.randf_range(1.2, 5.0)
            game.player.global_position = flat(game.target.global_position) + w + Vector3.UP*game.player.global_position.y; next = f + 70
    print("O %s 当たり %d 最大の差 %d度 90度を超えた %d | %s" % [a[0].get_file(), n, worst, inward, seen])
    get_tree().quit()
