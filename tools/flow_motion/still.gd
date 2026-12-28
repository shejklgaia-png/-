extends Node
## 決めポーズを1つずつ、実際のゲームの場面で撮る。list=ポーズの一覧(JSON: name, row, tick) frames=出力先
signal late
var game: Node
var near: Dictionary = {}
var side := Camera3D.new()
var opt := {"list": "", "frames": "/tmp", "clip": "FLOW_1", "group": "GREAT", "combo": "FLOW", "weapon": "GS", "arms": "WHT", "gap": "5", "zoom": "50"}
func _process(_d: float) -> void:
    if game != null:
        var at: Vector3 = game.player.get_global_transform_interpolated().origin
        var ahead: Vector3 = game.target.position - at
        ahead.y = 0.0
        ahead = ahead.normalized()
        var left := Vector3.UP.cross(ahead)
        at.y = 1.5
        var j: Dictionary = game.rig.twin_arms.joints
        if j.has("Chest"): at.y = (j.Chest as Node3D).global_position.y + 0.05
        side.fov = float(opt.zoom)
        if not near.is_empty(): # 手元の拡大
            var hand: Vector3 = (j["Hand_" + String(near.hand)] as Node3D).global_position
            side.fov = 30.0
            side.look_at_from_position(hand + (left * float(near.eye[0]) + Vector3.UP * float(near.eye[1]) + ahead * float(near.eye[2])).normalized() * float(near.far), hand)
            late.emit()
            return
        side.look_at_from_position(at + left * 5.6 + ahead * 0.1 + Vector3.UP * 0.3, at + ahead * 0.12)
    late.emit()
func _ready() -> void:
    process_priority = 4096
    for a in OS.get_cmdline_user_args(): opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
    RenderingServer.render_loop_enabled = false
    game = load("res://scenes/main_world.tscn").instantiate()
    add_child(game)
    side.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    add_child(side)
    for i in 20: await get_tree().physics_frame
    if game.enemy_shooter != null:
        game.enemy_shooter.free()
        game.enemy_shooter = null
    var rules: GDScript = load("res://scripts/sera_hand_equipment_rules.gd")
    rules.combo_slots[opt.group] = opt.combo
    var gear: RefCounted = game.rig.equipment_handler
    for slot in ["head", "torso", "arms", "legs"]: gear.call("select_part", slot, opt.arms if slot == "arms" else "WHT", false)
    gear.call("select_part", "weapon_l", "AMB", false)
    gear.call("select_part", "weapon_r", opt.weapon, false)
    game._load_part_stats()
    game._cancel_attack()
    DirAccess.make_dir_recursive_absolute(opt.frames)
    var bank: GDScript = load("res://assets/arms/poses.gd")
    var info: Dictionary = bank.CLIPS[opt.clip]
    for pose: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(opt.list)): await still(pose, info, bank.STRIDE)
    get_tree().quit()
func still(pose: Dictionary, info: Dictionary, stride: int) -> void:
    var arms: RefCounted = game.rig.twin_arms
    var one := PackedByteArray()
    one.resize(stride)
    for i in pose.row.size(): one.encode_s16(i * 2, int(pose.row[i]))
    var rows: PackedByteArray = arms.rows
    for t in int(info.total) + 1:
        for i in stride: rows[(int(info.start) + t) * stride + i] = one[i]
    arms.rows = rows
    game._cancel_attack()
    game._reset_target_after_respawn()
    game.player.position = Vector3(game.target.position.x, 0.0, game.target.position.z + float(opt.gap))
    for i in 60: await get_tree().physics_frame
    game.camera.make_current()
    near = {}
    game._start_attack()
    var tick := 0
    while tick <= int(pose.tick) + 3:
        await late
        game.energy = 99999.0
        for layer in game.find_children("*", "CanvasLayer", true, false): layer.visible = false
        for n in game.find_children("*", "Node3D", true, false):
            if n.get_script() != null and String(n.get_script().resource_path).ends_with("sera_sword_cuts.gd"): n.visible = false
        if tick >= int(pose.tick):
            if tick == int(pose.tick):
                var jj: Dictionary = arms.joints
                var ch: Node3D = jj.Chest
                print("YDATA %s chest_y %.4f scale %.4f hand_l_y %.4f player_y %.4f" % [pose.name, ch.global_position.y, ch.global_basis.get_scale().y, (jj.Hand_L as Node3D).global_position.y, game.player.global_position.y])
            if tick > int(pose.tick):
                side.make_current()
                if pose.get("clear", false):
                    for m in game.target.find_children("*", "GeometryInstance3D", true, false): m.visible = false
            RenderingServer.render_loop_enabled = true
            await RenderingServer.frame_post_draw
            if tick != int(pose.tick) + 2: get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [opt.frames, pose.name, ["game", "left", "", "hand"][tick - int(pose.tick)]])
            if tick == int(pose.tick) + 1: near = pose.near
            RenderingServer.render_loop_enabled = false
        tick += 1
    print("STILL ", pose.name, " state ", game.combat_state, " clip ", game.arms_clip)
