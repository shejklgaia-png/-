extends Node
## 当てた時の動きを、ゲームのカメラと横から撮る
## what=kick|break|down  cam=game|side  every=コマ  len=コマ
signal late
var opt := {"what":"kick","cam":"game","out":"/tmp/blowback","every":"3","len":"60","gap":"5.0","cellw":"270","cellh":"480","wide":"10","set":"","weapon":"","shield":"","legs":"","from":"front","scene":"res://scenes/bittaran_battle_world.tscn","video":"","boss":"1"}
var game: Node
var side := Camera3D.new()
var frozen_at := Vector3.ZERO
var ahead := Vector3.FORWARD
func _ready() -> void:
    process_priority = 4096
    for a in OS.get_cmdline_user_args(): opt[a.get_slice("=",0)] = a.get_slice("=",1)
    DirAccess.make_dir_recursive_absolute(opt.out)
    RenderingServer.render_loop_enabled = false
    game = load(opt.scene).instantiate()
    add_child(game)
    if game.has_method("begin_mission_battle"): game.call("begin_mission_battle")
    side.fov = 34.0
    add_child(side)
    for i in 20: await get_tree().physics_frame
    var gear: RefCounted = game.rig.equipment_handler
    if opt.set != "":
        for s in ["head","torso","arms","legs"]: gear.call("select_part", s, opt.set, false)
    if opt.legs != "": gear.call("select_part", "legs", opt.legs, false)
    if opt.weapon != "": gear.call("select_part", "weapon_r", opt.weapon, false)
    if opt.shield != "": gear.call("select_part", "weapon_l", opt.shield, false)
    game._load_part_stats()
    await place()
    await run()
    get_tree().quit()
func place() -> void:
    game.player.global_position = Vector3(game.target.global_position.x, 0, game.target.global_position.z + float(opt.gap))
    game.player.reset_physics_interpolation()
    for i in 40:
        await get_tree().physics_frame
        hush()
    ahead = game.target.global_position - game.player.global_position
    ahead.y = 0.0
    ahead = ahead.normalized()
    frozen_at = game.player.global_position
func hush() -> void:
    game.target_move_enabled = false
    # ボスの攻撃を始めさせない(当てる時刻をそろえるため)
    if "bittaran_attacks" in game and game.bittaran_attacks != null:
        for k in ["cooldown","rest","cooldown_remaining"]:
            if k in game.bittaran_attacks: game.bittaran_attacks.set(k, 5.0)
    if game.get("bittaran_railgun") != null: game.bittaran_railgun.set_process(false)
func _process(_d: float) -> void:
    if game != null and opt.cam != "game":
        var at: Vector3 = game.player.get_global_transform_interpolated().origin
        if opt.cam == "side": at = frozen_at - ahead * float(opt.get("back", "1.7"))
        var left := Vector3.UP.cross(ahead)
        var look := at + Vector3.UP * 1.0
        if opt.cam == "top": side.look_at_from_position(frozen_at - ahead * float(opt.get("back", "1.7")) + Vector3.UP * float(opt.get("dist", "6.6")), frozen_at - ahead * float(opt.get("back", "1.7")), ahead)
        else: side.look_at_from_position(look + left * float(opt.get("dist", "6.6")) * (-1.0 if opt.get("flip", "") != "" else 1.0) + Vector3.UP * 0.35, look)
        side.make_current()
    late.emit()
func run() -> void:
    var cells: Array[Image] = []
    var dir := -ahead
    if opt.from == "left": dir = Vector3.UP.cross(ahead) * -1.0
    if opt.from == "right": dir = Vector3.UP.cross(ahead)
    if opt.from == "back": dir = ahead
    var info := []
    if opt.what in ["break", "down", "fall"]:
        game.keyboard_guard_held = true
        for i in 25:
            await get_tree().physics_frame
            hush()
        game.shield = 5.0
        game.keyboard_guard_held = false if false else true
    var start: Vector3 = game.player.global_position
    var pre := int(opt.get("pre", "0"))
    if pre == 0: strike(dir)
    else:
        RenderingServer.render_loop_enabled = true
        for i in 3: await RenderingServer.frame_post_draw
        RenderingServer.render_loop_enabled = false
    for t0 in int(opt.len):
        var t := t0 - pre
        if pre > 0 and t == 0: strike(dir)
        await late
        hush()
        if str(t) == opt.get("ko", ""):
            game.player_hp = 1.0
            game._on_enemy_projectile_hit(game.player.global_position, dir, false, 1, false, 1.5)
        if opt.what == "fall" and t == 25:
            game.guard_break_hits = 9
            game._on_enemy_projectile_hit(game.player.global_position, dir, false, 1, false, 0.2)
        if opt.what == "down" and t in Array(opt.get("again", "30,60,90").split(",")).map(func(x): return int(x)): game._on_enemy_projectile_hit(game.player.global_position, dir, false, 1, false, 0.2)
        if opt.cam != "game":
            for layer in game.find_children("*", "CanvasLayer", true, false): layer.visible = false
        if t0 % int(opt.every) == 0:
            RenderingServer.render_loop_enabled = true
            await RenderingServer.frame_post_draw
            var shot := get_viewport().get_texture().get_image()
            RenderingServer.render_loop_enabled = false
            if opt.video != "":
                var eye := get_viewport().get_camera_3d()
                marks.append([eye.unproject_position(_part("Head")), eye.unproject_position(_part("Waist")), _part("Head") - _part("Waist"), -game.player.global_basis.z, -game.rig.global_basis.z])
                shot.save_jpg("%s/%s_%04d.jpg" % [opt.out, opt.video, cells.size()], 0.93)
            if opt.cam != "game":
                shot.resize(480, 270, Image.INTERPOLATE_LANCZOS)
            else: shot.resize(int(opt.cellw), int(opt.cellh), Image.INTERPOLATE_LANCZOS)
            shot.convert(Image.FORMAT_RGB8)
            cells.append(shot)
        info.append("%d:%s%.2f" % [t, str(game.rig.current_clip).left(5), (game.player.global_position - start).length()])
    if marks: FileAccess.open(opt.out + "/marks.txt", FileAccess.WRITE).store_string("\n".join(marks.map(func(m): return "%f %f %f %f %f %f %f | %s %s" % [m[0].x, m[0].y, m[1].x, m[1].y, m[2].x, m[2].y, m[2].z, m[3], m[4]])))
    var wide := int(opt.wide)
    var cs := cells[0].get_size()
    var sheet := Image.create(cs.x * wide, cs.y * ceili(float(cells.size()) / wide), false, Image.FORMAT_RGB8)
    for i in cells.size(): sheet.blit_rect(cells[i], Rect2i(Vector2i.ZERO, cs), Vector2i(i % wide, i / wide) * cs)
    sheet.save_jpg("%s/%s_%s%s.jpg" % [opt.out, opt.what, opt.cam, opt.get("tag", "")], 0.92)
    print("SHEET ", cells.size(), " ", " ".join(info.filter(func(x): return x.get_slice(":", 0).to_int() % 10 == 0)))

func strike(dir: Vector3) -> void:
    if opt.what == "kick":
        if "incoming_blow" in game: game.incoming_blow = true
        game._on_enemy_projectile_hit(game.player.global_position, dir, false, 1, false, 1.5)
    if opt.what in ["break", "down", "fall"]: game._on_enemy_projectile_hit(game.player.global_position, dir, false, 1, false, 1.5)
    game.keyboard_guard_held = false

var marks := []
func _part(n: String) -> Vector3:
    for uid: String in game.rig.bones:
        if String((game.rig.bones[uid] as Node3D).name) == n: return (game.rig.bones[uid] as Node3D).global_position
    return Vector3.ZERO
