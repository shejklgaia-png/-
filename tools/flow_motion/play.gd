extends Node
## 指の操作の並びをそのまま入れて、通しで撮る・記録する。
## seq="0:tap;60:drag,1,0;120:up;130:tap" (コマ:操作)。drag は画面の向き(右,上)。cam=game|left|back|right frames=出力先 log=記録
signal late
var game: Node
var side := Camera3D.new()
var smooth := Vector3.ZERO
var opt := {"seq": "0:tap;60:tap", "ticks": "200", "gap": "5", "cam": "game", "weapon": "GS", "arms": "WHT", "body": "WHT", "combo": "GHEAVY", "scene": "res://scenes/main_world.tscn", "step": "2", "hp": "1"}
var finger := Vector2.ZERO
func _process(_d: float) -> void:
    if game != null and opt.cam != "game":
        var at: Vector3 = game.player.get_global_transform_interpolated().origin
        var ahead: Vector3 = game.target.position - at
        ahead.y = 0.0
        ahead = -(game.player as Node3D).get_global_transform_interpolated().basis.z
        ahead.y = 0.0
        ahead = ahead.normalized()
        smooth = ahead if smooth == Vector3.ZERO else smooth.lerp(ahead, 0.06).normalized()
        ahead = smooth
        var left := Vector3.UP.cross(ahead)
        at.y = 1.45
        var eye := at + left * 6.4 + ahead * 0.5 + Vector3.UP * 0.4
        if opt.cam == "right": eye = at - left * 6.4 + ahead * 0.5 + Vector3.UP * 0.4
        if opt.cam == "back": eye = at - ahead * 6.0 + Vector3.UP * 0.9
        side.look_at_from_position(eye, at + (ahead * 0.5 if opt.cam != "back" else Vector3.ZERO))
    late.emit()
func _ready() -> void:
    process_priority = 4096
    for a in OS.get_cmdline_user_args(): opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
    RenderingServer.render_loop_enabled = false
    game = load(opt.scene).instantiate()
    add_child(game)
    side.fov = float(opt.get("fov", "42"))
    side.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    add_child(side)
    for i in 20: await get_tree().physics_frame
    if game.enemy_shooter != null:
        game.enemy_shooter.free()
        game.enemy_shooter = null
    var rules: GDScript = load("res://scripts/sera_hand_equipment_rules.gd")
    rules.combo_slots["GREAT"] = opt.combo
    for g: String in rules.COMBO_SETS: rules.combo_slots[g] = opt.combo
    var gear: RefCounted = game.rig.equipment_handler
    for slot in ["head", "torso", "arms", "legs"]: gear.call("select_part", slot, opt.arms if slot == "arms" else opt.body, false)
    gear.call("select_part", "weapon_l", "AMB", false)
    gear.call("select_part", "weapon_r", opt.weapon, false)
    game._load_part_stats()
    game._cancel_attack()
    game._reset_target_after_respawn()
    game.player.position = Vector3(game.target.position.x, 0.0, game.target.position.z + float(opt.gap))
    for i in 90: await get_tree().physics_frame
    var jobs := {}
    for part in String(opt.seq).split(";"):
        var t := int(part.get_slice(":", 0))
        jobs[t] = jobs.get(t, []) + [part.get_slice(":", 1)]
    var rows := []
    var last := ""
    var shots := 0
    var hp: float = game.target_hp
    if opt.has("frames"): DirAccess.make_dir_recursive_absolute(opt.frames)
    var size := get_viewport().get_visible_rect().size
    var home := Vector2(size.x * 0.5, size.y * 0.78)
    for tick in int(opt.ticks):
        for job: String in jobs.get(tick, []):
            var kind := job.get_slice(",", 0)
            if kind == "tap":
                touch(home, true)
                touch(home, false)
            elif kind == "drag":
                finger = home
                touch(home, true)
                for k in 4:
                    finger = home + Vector2(float(job.get_slice(",", 1)), -float(job.get_slice(",", 2))) * 26.0 * (k + 1)
                    move(finger)
            elif kind == "turn":
                finger = home + Vector2(float(job.get_slice(",", 1)), -float(job.get_slice(",", 2))) * 104.0
                move(finger)
            elif kind == "up": touch(finger, false)
            elif kind == "flick":
                touch(home, true)
                var to := home + Vector2(float(job.get_slice(",", 1)), -float(job.get_slice(",", 2))) * 120.0
                move(home.lerp(to, 0.5))
                move(to)
                touch(to, false)
        if opt.has("auto") and tick % 3 == 0:
            # 溜めが auto 段に届いたら斬り、それ以外は次の溜めを先に入れておく
            var charging: bool = game._arms_floating()
            if (charging and game.arms_level >= int(opt.auto)) or not charging:
                touch(home, true)
                touch(home, false)
        await late
        if opt.get("en", "0") == "0": game.energy = 100.0
        for layer in game.find_children("*", "CanvasLayer", true, false): layer.visible = opt.has("ui")
        if opt.cam != "game": side.make_current()
        var clip: String = game.arms_clip.trim_prefix("Claw_0_") if game.combat_state == game.CombatState.STRIKE else "state%d" % game.combat_state
        if clip != last:
            print("T%d %s 段%d 溜め%d 距離%.2f 位置(%.2f,%.2f)" % [tick, clip, game.strike_index, game.arms_level, game._distance_to_attack_target_surface(game.player.position), game.player.position.x, game.player.position.z])
            last = clip
        if game.target_hp < hp:
            print("T%d   当たり %d" % [tick, hp - game.target_hp])
        if opt.hp == "1": game.target_hp = 9000
        hp = game.target_hp
        var seg: PackedVector3Array = game.rig.call("get_blade_world_segment")
        if opt.has("log") and seg.size() == 2:
            var row := {"tick": tick, "clip": clip, "seg": [seg[0].x, seg[0].y, seg[0].z, seg[1].x, seg[1].y, seg[1].z], "px": game.player.position.x, "pz": game.player.position.z, "level": game.arms_level, "tx": game.target.position.x, "tz": game.target.position.z, "fx": -game.player.global_basis.z.x, "fz": -game.player.global_basis.z.z}
            var j: Dictionary = game.rig.twin_arms.joints
            for b: String in j:
                var o: Transform3D = (j[b] as Node3D).global_transform
                var q := o.basis.get_rotation_quaternion()
                row[b] = [o.origin.x, o.origin.y, o.origin.z, q.x, q.y, q.z, q.w]
            rows.append(row)
        if opt.has("frames") and tick % int(opt.step) == 0:
            RenderingServer.render_loop_enabled = true
            await RenderingServer.frame_post_draw
            get_viewport().get_texture().get_image().save_jpg("%s/%04d.jpg" % [opt.frames, shots], 0.9)
            shots += 1
            RenderingServer.render_loop_enabled = false
    if opt.has("mesh"):
        var j2: Dictionary = game.rig.twin_arms.joints
        var m := {}
        for b2: String in ["Head", "Chest"]: m[b2] = verts(j2[b2], j2)
        var g := FileAccess.open(opt.mesh, FileAccess.WRITE)
        g.store_string(JSON.stringify(m))
        g.close()
    if opt.has("log"):
        var f := FileAccess.open(opt.log, FileAccess.WRITE)
        f.store_string(JSON.stringify(rows))
        f.close()
    get_tree().quit()
func touch(at: Vector2, down: bool) -> void:
    var e := InputEventScreenTouch.new()
    e.index = 0
    e.position = at
    e.pressed = down
    game._input(e)
func move(at: Vector2) -> void:
    var e := InputEventScreenDrag.new()
    e.index = 0
    e.position = at
    game._input(e)

## その骨に付いている、見えている面の頂点(骨から見た場所)。ほかの骨の下は除く
func verts(bone: Node3D, all: Dictionary) -> Array:
    var out := []
    var todo: Array[Node] = [bone]
    while not todo.is_empty():
        var n: Node = todo.pop_back()
        for c in n.get_children():
            if not c in all.values(): todo.append(c)
        if n is MeshInstance3D and n.is_visible_in_tree() and n.mesh != null:
            var t: Transform3D = bone.global_transform.affine_inverse() * n.global_transform
            for v: Vector3 in n.mesh.get_faces():
                var p := t * v
                out.append([snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)])
    return out
