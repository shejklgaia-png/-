extends SceneTree
## 戦闘の動きを順に流し、胸から見た肩当て・上腕・頭の向きを毎コマ書き出す（制作用の測定。既存テストではない）
## -- 出力.json 頭/胴/腕/脚/背中/右手/左手 [組をもう1つ …]
const Rig = preload("res://scripts/sera_rig.gd")
const SLOTS := ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]
const DT := 1.0 / 60.0
const SPEED := 4.0625
var player: CharacterBody3D
var rig: Node3D
var gear: RefCounted
var log := {}
var clip := ""

func _initialize() -> void:
    await process_frame
    var args := OS.get_cmdline_user_args()
    var out := {}
    for i in range(1, args.size()):
        log = {}
        await _wear(args[i].split("/"))
        await _play_all()
        out[args[i]] = log
    var f := FileAccess.open(args[0], FileAccess.WRITE)
    f.store_string(JSON.stringify(out))
    f.close()
    quit()

func _wear(ids: PackedStringArray) -> void:
    if player != null:
        player.queue_free()
        await process_frame
    player = CharacterBody3D.new()
    root.add_child(player)
    rig = Rig.new()
    rig.set_meta("sera_combat_neck_fit", true)
    rig.position.y = 0.195
    player.add_child(rig)
    rig.enable_v107_locomotion()
    await process_frame
    rig.set_process(false)
    gear = rig.equipment_handler
    for k in ids.size():
        gear.select_part(SLOTS[k], ids[k], false)
        if gear.current_for(SLOTS[k]) != ids[k]:
            print("装備できない: ", SLOTS[k], " ", ids[k], " → ", gear.current_for(SLOTS[k]))
    await _idle(30)

func _step() -> void:
    await process_frame # 肩当ては「前のコマから回った量」を見るので、本当に1コマ進める
    rig._process(DT)

func _idle(count: int) -> void:
    for i in count:
        rig.set_moving(false, false, Vector2(0, 1), false)
        await _step()

func _note() -> void:
    var chest: Node3D = rig.get_node("Waist/Torso/Chest")
    var inv := chest.global_transform.orthonormalized().affine_inverse()
    var row := _flat(inv * (chest.get_node("Neck/Head") as Node3D).global_transform)
    for s in ["L", "R"]:
        var arm: Node3D = chest.get_node("Shoulder_%s/UpperArm_%s" % [s, s])
        var pad := chest.find_child("SPLIT_%s_ShoulderArmor_%s" % [gear.current_for("arms"), s], true, false) as Node3D
        if pad == null: # 肩の骨に付く肩当て（元の形のセラホワイト）
            var found := chest.get_node("Shoulder_" + s).find_children("%s_arms__Shoulder_%s__*" % [gear.current_for("arms"), s], "MeshInstance3D", false, false)
            pad = found[0] if not found.is_empty() else null
        row.append_array(_flat(inv * (pad if pad != null else arm).global_transform))
        row.append_array(_flat(inv * arm.global_transform))
    if not log.has(clip):
        log[clip] = []
    log[clip].append(row)

func _flat(t: Transform3D) -> Array:
    var q := t.basis.orthonormalized().get_rotation_quaternion()
    return [t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w]

func _play(count: int) -> void:
    for i in count:
        await _step()
        _note()

func _until_done(limit := 240) -> void:
    var last: String = rig.current_clip
    for i in limit:
        await _step()
        _note()
        if rig.current_clip != last or rig.clip_finished(last):
            return

func _go(degrees: float, count: int, boost: bool) -> void:
    var a := deg_to_rad(degrees)
    for i in count:
        var v: Vector3 = rig.v107_move_velocity(Vector3(sin(a), 0, -cos(a)) * SPEED, SPEED, DT, boost)
        rig.set_moving(true, boost, Vector2(sin(a), cos(a)), false)
        rig.set_run_gait_speed(v.length())
        player.position += v * DT
        await _step()
        _note()

func _play_all() -> void:
    clip = "待機"; await _play(60)
    for d in [0, 45, 90, 135, 180, -135, -90, -45]:
        clip = "走行%d" % d; await _go(d, 100, false); await _idle(40)
    for d in [0, 90, 180, -90]:
        clip = "ブースト%d" % d; await _go(d, 50, true); await _idle(40)
    var held: String = gear.current_for("weapon_r")
    if held != "NONE":
        for c: String in (["Melee_katana", "Melee_katana2"] if held == "K" else rig.HeavySword.CLIPS if held == "GS" else ["melee1", "Melee2", "Melee3"]):
            clip = "攻撃 " + c; rig.start_strike(c); await _until_done()
            clip = "戻り " + c; rig.finish_attack(false, false, true); await _play(50)
        await _idle(40)
        clip = "突進"; rig.start_melee_approach(held == "K"); await _play(25); rig.finish_attack(false); await _idle(40)
    clip = "盾打ち"; rig.start_bash(); await _until_done(); rig.finish_attack(false); await _idle(40)
    clip = "ガード"; rig.start_guard(); await _play(40)
    clip = "ガード反応"; rig.trigger_guard_reaction(); await _play(30); rig.finish_guard(); await _idle(40)
    for side in [1, -1]:
        clip = "回避右" if side == 1 else "回避左"; rig.start_side_step(side); await _play(25); rig.finish_side_step(false); await _idle(30)
    clip = "回避後"; rig.start_back_step(); await _play(25); rig.finish_side_step(false); await _idle(30)
    clip = "ジャンプ"; rig.start_jump()
    for i in 40:
        rig.set_jump_progress(i / 40.0); await _play(1)
    clip = "着地"; rig.start_landing()
    for i in 13:
        rig.set_landing_progress(i / 12.0); await _play(1)
    rig.finish_jump(false); await _idle(40)
    clip = "被弾"; rig.start_damage(); await _until_done(60); rig.finish_damage(false); await _idle(30)
