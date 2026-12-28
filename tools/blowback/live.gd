extends Node
## 実戦をそのまま流す。level=normal|hard hold=0|1(構え続ける) die=1(体力を戻さない) secs=
var opt := {"level":"normal","hold":"0","die":"0","secs":"90","gear":""}
var game: Node
func _ready() -> void:
    process_priority = 4096
    for a in OS.get_cmdline_user_args(): opt[a.get_slice("=",0)] = a.get_slice("=",1)
    var T := load("res://scripts/bittaran_tuning.gd")
    T.set("_picked", opt.level)
    game = load("res://scenes/bittaran_battle_world.tscn").instantiate()
    add_child(game)
    if game.has_method("begin_mission_battle"): game.call("begin_mission_battle")
    RenderingServer.render_loop_enabled = false
    for i in 30: await get_tree().physics_frame
    if T.get("level") != opt.level:
        T.call("begin", true)
    print("LV ", T.get("level"), " power ", T.get("power"), " guard ", T.get("guard_cost"), " hp ", game.player_hp)
    var tally := {}; var bad := 0; var was := ""; var began := 0; var safe_frames := 0; var after := 0
    var hp: float = game.player_hp; var clips := {}
    var out_of := []; var pushed := 0; var gone := -1; var gaps := []; var inside := 0
    for f in int(float(opt.secs) * 60):
        if opt.hold == "1": game.keyboard_guard_held = not game.damage_reaction_active
        var safe: bool = game._knockdown_safe()
        if opt.get("more","0") == "1" and game.damage_reaction_active and game.damage_blow == "Knockdown" and is_equal_approx(fmod(game.damage_knockback_elapsed * 60.0, 1000.0), 20.0):
            pushed += 1
            game._on_enemy_projectile_hit(game.player.global_position, (game.player.global_position - game.target.global_position).normalized() * Vector3(1,0,1), false, 1, false, 0.2)
        await get_tree().physics_frame
        var on: bool = game.damage_reaction_active
        var now: String = game.damage_blow if on else ""
        var kind := str(game.bittaran_attack_frame.get("kind"))
        if was == "Blowback" and not on: gone = f
        if game.player_hp < hp - 0.001:
            if was == "Blowback" and on: inside += 1
            if gone >= 0 and not (was == "Blowback" and on): gaps.append("%d%s:%s" % [f - gone, "のけぞり" if on else "砲", str(game.bittaran_attack_frame.get("kind"))]); gone = -1
            if safe: bad += 1; print("無敵の間に減った f%d %s" % [f, now])
            var key := "%s→%s%s" % [kind, (now if now != "" else "短いのけぞり") if on else "動きなし", " (盾切れ中)" if game.guard_break_remaining > 0.0 else ""]
            tally[key] = int(tally.get(key, 0)) + 1
        elif on and was == "" and now != "":
            var key2 := "%s→%s (盾で受けた)" % [kind, now]
            tally[key2] = int(tally.get(key2, 0)) + 1
        if safe: safe_frames += 1
        if game._knockdown_safe() and not on: bad += 1; print("動きが終わっても無敵 f", f)
        if on and was == "" : began = f
        var name_ := now if now != "" else ("短い" if on else "")
        if name_ != was:
            if was != "" and name_ == "":
                clips[was] = maxi(int(clips.get(was, 0)), f - began)
            was = name_
        if opt.die == "1":
            hp = game.player_hp
            if game.training_ko_remaining > 0.0 or game.player_hp <= 0.0:
                print("力尽きた f%d 動き %s y %.3f" % [f, name_, game.rig.position.y]); 
                for i in 200: await get_tree().physics_frame
                break
        else:
            if game.player_hp < float(T.get("sera_hp")) * 0.7: game.player_hp = float(T.get("sera_hp"))
            hp = game.player_hp
    print("L %s hold%s %s 秒 | %s | 最長コマ %s | 無敵だったコマ %d おかしい所 %d" % [opt.level, opt.hold, opt.secs, tally, clips, safe_frames, bad])
    print("H 吹っ飛びの途中で減った %d回 / 動けるようになってから次に減るまでのコマ %s" % [inside, gaps])
    get_tree().quit()
