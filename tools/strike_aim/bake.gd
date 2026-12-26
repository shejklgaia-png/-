extends Node
## 攻撃の構えの表 assets/sera_strike_aim_data.gd を、実際のゲームの表示姿勢から作る。
## 攻撃の動きを作り直した時に使う:
##   godot --headless --path . --fixed-fps 60 res://tools/strike_aim/bake.tscn -- out=assets/sera_strike_aim_data.gd
const RATE := 30.0
## 表を作る機体。F1 の腕だけは独自の振り方をするので、別の表にする。
const FRAMES := {"": {"head": "WHT", "torso": "WHT", "arms": "WHT", "legs": "WHT"}, "F1/": {"arms": "C"}, "FST/": {"head": "RBD", "torso": "RBD", "arms": "RBD", "legs": "RBD"}}
const Heavy = preload("res://scripts/sera_wr05.gd")
const Hammer = preload("res://scripts/sera_hammer.gd")
## 当たりの時間は main.gd の STRIKE_ACTIVE_* と同じ。
const RUNS := {"AMB": "", "K": "", "LNC": "LNC/", "RPA": "RP/", "GS": "", "CLA": "", "HMA": ""}
var game: Node
var rows := {}
var prefix := ""

func _ready() -> void:
    var out := "assets/sera_strike_aim_data.gd"
    for a in OS.get_cmdline_user_args():
        if a.begins_with("out="):
            out = a.substr(4)
    game = load("res://scenes/main_world.tscn").instantiate()
    add_child(game)
    for i in 20: await get_tree().physics_frame
    if game.enemy_shooter != null:
        game.enemy_shooter.free()
        game.enemy_shooter = null
    var gear: RefCounted = game.rig.equipment_handler
    gear.strike_aim.muted = true
    var arms := {}
    for table: String in FRAMES:
        prefix = table
        for slot: String in FRAMES[table]:
            gear.call("select_part", slot, FRAMES[table][slot], false)
        for weapon: String in (["RBF"] if table == "FST/" else RUNS.keys()):
            gear.call("select_part", "weapon_l", "AMB", false)
            gear.call("select_part", "weapon_r", weapon, false)
            game._load_part_stats()
            await _swing(weapon)
        var j := _joints()
        arms[table] = snappedf(j.UpperArm_R.global_position.distance_to(j.Forearm_R.global_position)
            + j.Forearm_R.global_position.distance_to(j.Hand_R.global_position), 0.0001)
    var text := "extends RefCounted\n## 各攻撃の、当たりの時間が終わるまでの構え。tools/strike_aim/bake.gd が作る。手で直さない。\n"
    text += "## 動作: [当たりの始め, 終わり(秒), 胸・肩・手の位置と手の向き(機体の足元から。1コマ13個のfloat32)]\n"
    text += "const RATE := %.1f\n## 表を作った機体の、肩から手までの長さ(m)。\nconst ARMS := %s\nconst CLIPS := {\n" % [RATE, JSON.stringify(arms)]
    for key: String in rows:
        var span := _window(key.get_slice("/", key.get_slice_count("/") - 1))
        text += "    \"%s\": [%.4f, %.4f, \"%s\"],\n" % [key, span.x, span.y, Marshalls.raw_to_base64(_resample(rows[key], span.y).to_byte_array())]
        print("BAKE ", key, " ", rows[key].size(), " ", span)
    text += "}\n"
    var f := FileAccess.open(out if out.is_absolute_path() else "res://" + out, FileAccess.WRITE)
    f.store_string(text)
    f.close()
    get_tree().quit()

func _joints() -> Dictionary:
    var found := {}
    for uid in game.rig.bones:
        var bone: Node3D = game.rig.bones[uid]
        found[String(bone.name)] = bone
    return found

func _window(clip: String) -> Vector2:
    var stage := int(clip.right(1)) - 1
    if clip.begins_with("Heavy"):
        var hit := float(Heavy.HIT[stage])
        return Vector2(Heavy.Timing.time_for_frame(stage, hit - 3.0, game.wr05_fps), Heavy.Timing.time_for_frame(stage, hit + (7.0 if stage == 2 else 4.0), game.wr05_fps))
    if clip.begins_with("Hammer"):
        var span: Vector2 = game.HAMMER_ACTIVE[stage]
        return Vector2(float(Hammer.Poses.HIT[stage]) + span.x, float(Hammer.Poses.HIT[stage]) + span.y) / Hammer.FPS
    if clip.begins_with("Melee_katana"):
        return Vector2(game.STRIKE_ACTIVE_FROM, game.STRIKE_ACTIVE_TO)
    return Vector2(game.STRIKE_ACTIVE_FROM_TIMES[stage], game.STRIKE_ACTIVE_TO_TIMES[stage])

func _swing(weapon: String) -> void:
    game._cancel_attack()
    game._reset_target_after_respawn()
    game.auto_lock_enabled = false
    game.locked_target_part_id = ""
    game.player.position = Vector3(game.target.position.x, 0.0, game.target.position.z + 6.0)
    for i in 60: await get_tree().physics_frame
    game._start_attack()
    var joints := _joints()
    for i in 600:
        await get_tree().process_frame
        if game.combat_state == game.CombatState.IDLE:
            break
        game.energy = 99999.0
        if game.combat_state != game.CombatState.STRIKE or game.hit_stop_remaining > 0.0:
            continue
        if game.strike_index < 2 and not game.combo_queued:
            game._start_attack()
        var key: String = prefix + String(RUNS.get(weapon, "")) + String(game.rig.current_clip)
        var side := String(game.rig.claw_arms.striking) if game.rig._claw_equipped() else "R"
        var back: Transform3D = (game.player as Node3D).global_transform.orthonormalized().affine_inverse()
        if not rows.has(key):
            rows[key] = []
        rows[key].append([float(game.rig.clip_time), back * joints["Chest"].global_position, back * joints["UpperArm_" + side].global_position,
            back * joints["Hand_" + side].global_position, (back.basis * joints["Hand_" + side].global_basis.orthonormalized()).get_rotation_quaternion()])

func _resample(list: Array, until: float) -> PackedFloat32Array:
    var data := PackedFloat32Array()
    for n in int(ceil(until * RATE)) + 1:
        var t := n / RATE
        var i := 0
        while i < list.size() - 2 and float(list[i + 1][0]) < t: i += 1
        var a: Array = list[i]
        var b: Array = list[i + 1]
        var mix := clampf((t - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0])), 0.0, 1.0)
        for k in [1, 2, 3]:
            var v: Vector3 = (a[k] as Vector3).lerp(b[k], mix)
            data.append_array([snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)])
        var q: Quaternion = (a[4] as Quaternion).slerp(b[4], mix)
        data.append_array([q.x, q.y, q.z, q.w])
    return data
