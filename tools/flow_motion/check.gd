extends Node
signal late
var game: Node
var opt := {"mode": "drag", "arms": "WHT", "weapon": "GS", "group": "GREAT", "combo": "FLOW"}
func _process(_d: float) -> void: late.emit()
func dist() -> float: return game._distance_to_attack_target_surface(game.player.position)
func clip() -> String: return game.arms_clip.trim_prefix("Claw_0_")
func gear(arms: String) -> void:
    var g: RefCounted = game.rig.equipment_handler
    for slot in ["head", "torso", "arms", "legs"]: g.call("select_part", slot, arms if slot == "arms" or opt.mode == "body" else "WHT", false)
    g.call("select_part", "weapon_l", "AMB", false)
    g.call("select_part", "weapon_r", opt.weapon, false)
    game._load_part_stats()
func reset(gap: float) -> void:
    game._cancel_attack()
    game._reset_target_after_respawn()
    game.player.position = Vector3(game.target.position.x, 0.0, game.target.position.z + gap)
    for i in 50: await get_tree().physics_frame
    game.energy = 99999.0
func _ready() -> void:
    process_priority = 4096
    for a in OS.get_cmdline_user_args(): opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
    game = load("res://scenes/main_world.tscn").instantiate()
    add_child(game)
    for i in 20: await get_tree().physics_frame
    if game.enemy_shooter != null:
        game.enemy_shooter.free()
        game.enemy_shooter = null
    load("res://scripts/sera_hand_equipment_rules.gd").combo_slots[opt.group] = opt.combo
    if opt.mode == "drag":
        gear("WHT")
        for t: String in ["quick", "level1", "level2", "forever", "idle"]: await drag(t)
    elif opt.mode == "first":
        gear("WHT")
        for d in [4.0, 7.0, 8.5, 10.0, 13.0, 16.0]: await first(d)
    elif opt.mode == "far":
        gear("WHT")
        for way: String in ["F", "B", "R", "L"]:
            for d in [2.0, 3.5, 5.0, 7.0]: await far(way, d)
    else:
        for a in String(opt.arms).split("+"): await body(a)
    get_tree().quit()
func touch(pos: Vector2, down: bool) -> void:
    var e := InputEventScreenTouch.new()
    e.index = 0; e.position = pos; e.pressed = down
    game._input(e)
func move(pos: Vector2) -> void:
    var e := InputEventScreenDrag.new()
    e.index = 0; e.position = pos
    game._input(e)
func drag(kind: String) -> void:
    await reset(5.0)
    var size := get_viewport().get_visible_rect().size
    var at := Vector2(size.x * 0.5, size.y * 0.72)
    if kind == "quick": print("DRAG view ", size, " area ", game._controller_start_area_contains(at), " forward ", game._touch_to_lock_forward(at))
    touch(at, true)
    await late
    await late
    print("DRAG hud ", game._pointer_on_step_hud(at), game._pointer_on_nexus_button(at), game._pointer_on_training_test_button(at), game._lock_switch_direction_at(at), game._pointer_on_lock_lines_button(at), " held ", game.gesture_active, " ", game.current_touch)
    touch(at, false)
    var log := []
    var last := ""
    var phase := 0
    var tick := 0
    var start_hp := 0.0
    var ran := 0.0
    while tick < 900:
        await late
        tick += 1
        game.energy = 99999.0
        if game.combat_state == game.CombatState.STRIKE and clip() != last:
            last = clip()
            log.append("%s@%d" % [last, tick])
        if phase == 0 and game.combat_state == game.CombatState.STRIKE and game._heavy_frame() > (50.0 if kind != "idle" else 9999.0):
            touch(at, true)
            await late
            for i in 6:
                move(at + Vector2(0, 14.0 * (i + 1)))
                await late
            log.append("drag=%s way=%s dir=%s" % [game.arms_drag, game.arms_way, game.direction_input])
            phase = 1
            if kind == "quick":
                touch(at + Vector2(0, 84), false)
                phase = 2
        if phase == 1:
            move(at + Vector2(tick % 5, 84 + tick % 9))
            if (kind == "level1" and game.arms_level >= 1) or (kind == "level2" and game.arms_level >= 2):
                touch(at + Vector2(0, 88), false)
                phase = 2
        ran = maxf(ran, game.direction_input.length() if game.combat_state == game.CombatState.STRIKE else 0.0)
        if last != "" and game.combat_state == game.CombatState.IDLE and tick > 60: break
    log.append("power=%.2f level=%d drag_after=%s runinput=%.2f state=%s" % [game.arms_power, game.arms_level, game.arms_drag, ran, game.combat_state])
    if phase == 1:
        for i in 12:
            move(at + Vector2(0, 90 + i * 2))
            await late
        log.append("still_down: run=%.2f" % game.direction_input.length())
        touch(at + Vector2(0, 120), false)
    print("DRAG ", kind, " ", log)
func far(way: String, d: float) -> void:
    await reset(4.0)
    game._start_attack()
    var asked := false
    var start := Vector3.ZERO
    var hits := 0
    var from := 0.0
    var stop_was := 0.0
    for i in 700:
        await late
        game.energy = 99999.0
        if game.combat_state == game.CombatState.STRIKE and not asked and game._heavy_frame() > 60.0:
            asked = true
            game._request_arms(way)
        if asked and clip() != "FLOW_1" and start == Vector3.ZERO:
            game.player.position.z += d - dist()
            start = game.player.position
            from = dist()
        if start != Vector3.ZERO and game.hit_stop_remaining > stop_was: hits += 1
        stop_was = game.hit_stop_remaining
        if i > 60 and game.combat_state == game.CombatState.IDLE: break
    print("FAR %s gap %.1f -> %.2f moved %.2f hit=%s" % [way, from, dist(), start.distance_to(game.player.position), hits])
func first(d: float) -> void:
    await reset(d)
    var s := dist()
    game._start_attack()
    var hit := false
    var i := 0
    while i < 400:
        await late
        i += 1
        if game.combat_state == game.CombatState.STRIKE and game.hit_stop_remaining > 0.0: hit = true
        if i > 40 and game.combat_state == game.CombatState.IDLE: break
    print("FIRST gap %.1f end %.2f hit=%s" % [s, dist(), hit])
func body(arms: String) -> void:
    gear(arms)
    for text: String in (String(opt.seqs).split("+") if opt.has("seqs") else ["U,V2", "SR,SL", "SL,U", "V,SR", "V1,V"]):
        await reset(4.0)
        game._start_attack()
        var seq := Array(text.split(","))
        var held := 0
        var low := {}
        for i in 900:
            await late
            game.energy = 99999.0
            if i > 20 and game.combat_state == game.CombatState.IDLE: break
            if game.combat_state != game.CombatState.STRIKE: continue
            var charge := str(game._arms_info().get("charge", ""))
            if not seq.is_empty() and game.arms_way.is_empty() and charge not in ["windup", "hold"]:
                var want: String = seq.pop_front()
                held = int(want.right(1)) if want.right(1) in ["1", "2"] else 0
                game._request_arms({"V": "B", "U": "F", "SR": "R", "SL": "L"}[want.rstrip("12")])
                game.arms_drag = held > 0
                game.gesture_active = held > 0
            if held > 0 and charge == "hold" and game.arms_level >= held:
                game.arms_drag = false; game.gesture_active = false; held = 0
            var info: Dictionary = game._arms_info()
            var f: float = game._heavy_frame()
            if f > float(info.cancel): continue
            var key := clip()
            var row: Dictionary = low.get_or_add(key, {"foot": 9.0, "tip": 9.0, "gap": 0.0, "gf": 0.0, "hits": 0, "bend": 0.0})
            var a: RefCounted = game.rig.twin_arms
            for s in ["L", "R"]:
                if f > 16.0 or key != "FLOW_1": row.foot = minf(row.foot, (a.joints["Foot_" + s] as Node3D).global_position.y - 0.08)
            row.tip = minf(row.tip, (game.rig.call("get_blade_world_segment") as PackedVector3Array)[1].y)
            var r: Transform3D = (a.joints.Hand_R as Node3D).global_transform
            var l: Transform3D = (a.joints.Hand_L as Node3D).global_transform
            var want_at: Vector3 = r * (a.grip + a._seat() * Vector3(0, 0, a._scalar(160) - a._scalar(162)))
            var gap: float = (l * a.left_grip).distance_to(want_at)
            if gap > row.gap: row.gap = gap; row.gf = f
            for h in info.hits:
                if absf(f - float(h)) <= 1.0:
                    var sh: Vector3 = (a.joints.UpperArm_R as Node3D).global_position
                    var tp: Vector3 = (game.rig.call("get_blade_world_segment") as PackedVector3Array)[1]
                    row.bend = maxf(row.bend, rad_to_deg((r.origin - sh).angle_to(tp - r.origin)))
            row.hits = maxi(row.hits, game.arms_hit)
        var out := []
        for k: String in low: out.append("%s foot%.2f tip%.2f gap%.0fmm@%d h%d 折れ%.0f" % [k.trim_prefix("FLOW_"), low[k].foot, low[k].tip, low[k].gap * 1000, low[k].gf, low[k].hits, low[k].bend])
        print("BODY ", arms, " ", opt.weapon, " [", text, "] ", " | ".join(out))
