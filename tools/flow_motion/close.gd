extends Node
## 並びどおりに出して、後ろ(ゲームのカメラ)と横から撮る。seq=K,U,V のような指定。V2=最大まで溜める V1=途中
signal late
const CELL := 300
var game: Node
var side := Camera3D.new()
var opt := {"out": "/tmp", "seq": "K,U,V", "step": "4", "cam": "side", "weapon": "GS", "arms": "WHT", "gap": "5", "from": "0", "wide": "10", "group": "GREAT", "combo": "FLOW"}
func _process(_d: float) -> void:
    if game != null:
        var at: Vector3 = game.player.get_global_transform_interpolated().origin
        var ahead: Vector3 = game.target.position - at
        ahead.y = 0.0
        ahead = ahead.normalized()
        var left := Vector3.UP.cross(ahead)
        at.y = 1.3
        var eye := at + left * 5.6 + ahead * 0.6 + Vector3.UP * 0.3
        if opt.cam == "right": eye = at - left * 5.6 + ahead * 0.6 + Vector3.UP * 0.3
        if opt.cam == "front": eye = at + ahead * 5.0 + left * 2.4 + Vector3.UP * 0.5
        if opt.cam == "back": eye = at - ahead * 5.2 + Vector3.UP * 1.3
        if opt.has("zoom"):
            side.fov = float(opt.zoom)
            at.y = (game.rig.twin_arms.joints.Chest as Node3D).global_position.y + 0.05 if game.rig.twin_arms.joints.has("Chest") else 1.5
            ahead *= 0.2
        if opt.has("near"): # 近くから。near=右への角度,上への角度,距離,見る所(R/L/C)
            var n: PackedStringArray = String(opt.near).split(",")
            var J: Dictionary = game.rig.twin_arms.joints
            var spot: Vector3 = J.Chest.global_position + Vector3.UP * 0.12 if n[3] == "C" else J["Shoulder_" + n[3]].global_position
            var back := -ahead.normalized()
            var way := back.rotated(Vector3.UP, deg_to_rad(float(n[0])))
            way = way.rotated(way.cross(Vector3.UP).normalized() * 1.0, deg_to_rad(float(n[1])))
            side.fov = 24.0
            side.near = 0.02
            side.look_at_from_position(spot + way * float(n[2]), spot)
            hide_meshes(game.target)
            if opt.has("hidepack"):
                for m in game.rig.find_children("*", "VisualInstance3D", true, false):
                    var p := str(game.rig.get_path_to(m)).to_lower()
                    if "booster" in p or "_back" in p or "pack" in p: m.visible = false
            if opt.has("nopack"): # 肩を見るため、背中と剣と光を隠す
                for m in game.rig.find_children("*", "VisualInstance3D", true, false):
                    var p := str(game.rig.get_path_to(m))
                    if not ((m is MeshInstance3D) and ("_arms__" in p or "_torso__" in p or "_head__" in p or "_legs__" in p)): m.visible = false
            late.emit(); return
        side.look_at_from_position(eye, at + (ahead * 0.6 if opt.cam != "back" else Vector3.ZERO))
    late.emit()
func _ready() -> void:
    process_priority = 4096
    for a in OS.get_cmdline_user_args(): opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
    RenderingServer.render_loop_enabled = false
    game = load("res://scenes/main_world.tscn").instantiate()
    add_child(game)
    side.fov = 40.0
    add_child(side)
    for i in 20: await get_tree().physics_frame
    if game.enemy_shooter != null:
        game.enemy_shooter.free()
        game.enemy_shooter = null
    var rules: GDScript = load("res://scripts/sera_hand_equipment_rules.gd")
    rules.combo_slots[opt.group] = opt.combo
    var gear: RefCounted = game.rig.equipment_handler
    for slot in ["head", "torso", "arms", "legs"]: gear.call("select_part", slot, opt.arms if slot == "arms" else opt.get(slot, "WHT"), false)
    gear.call("select_part", "weapon_l", "AMB", false)
    gear.call("select_part", "weapon_r", opt.weapon, false)
    game._load_part_stats()
    game._cancel_attack()
    for seqs in String(opt.seq).split("+"):
        await film(seqs)
    get_tree().quit()
func film(text: String) -> void:
    game._cancel_attack()
    game._reset_target_after_respawn()
    game.player.position = Vector3(game.target.position.x, 0.0, game.target.position.z + float(opt.gap))
    for i in 60: await get_tree().physics_frame
    var seq := Array(text.split(","))
    var cells: Array[Image] = []
    seq.pop_front()
    var lead := int(opt.get("lead", "0")) # 斬る前に、構えをこのコマ数だけ写す
    if lead == 0: game._start_attack()
    var tick := 0
    var last := ""
    var held := 0
    var rest_ := 0
    var log := []
    var poses_ := []
    while tick < 700:
        await late
        game.energy = 99999.0
        game.target_hp = maxf(game.target_hp, 9000.0) if "target_hp" in game else 0
        if lead > 0 and tick == lead: game._start_attack()
        if opt.cam != "game": side.make_current()
        for layer in game.find_children("*", "CanvasLayer", true, false): layer.visible = false
        if opt.cam == "front": hide_meshes(game.target)
        for ui in game.find_children("*", "Control", false, false): ui.visible = false
        if tick > lead + 10 and game.combat_state == game.CombatState.IDLE:
            rest_ += 1
            if rest_ > int(opt.get("after", "0")): break
        var normal: bool = opt.combo == "NORMAL" # ノーマル3段は別の仕組み(sera_wr05.gd)で動く
        var clip: String = str(game.rig.current_clip) if normal else game.arms_clip.trim_prefix("Claw_0_")
        var source: RefCounted = game.rig.heavy_sword if normal else game.rig.twin_arms
        if normal and not seq.is_empty() and (clip.begins_with("Heavy_0") or clip.begins_with("Hammer_0")) and clip != last:
            seq.pop_front()
            game._start_attack()
        if opt.has("dodge") and tick == int(opt.dodge): # この時に横ステップで抜ける
            log.append("回避:%s" % str(game._start_side_step(int(opt.get("side", "1")))))
        if game.combat_state == game.CombatState.STRIKE and clip != last:
            log.append("%s@%d" % [clip, tick])
            last = clip
        if not normal and game.combat_state == game.CombatState.STRIKE and not seq.is_empty() and game.arms_way.is_empty() and str(game._arms_info().get("charge", "")) not in ["windup", "hold"]:
            var want: String = seq.pop_front()
            var way: String = {"V": "B", "U": "F", "SR": "R", "SL": "L", "N": "N", "R": "R", "L": "L"}[want.rstrip("123")]
            held = int(want.right(1)) if want.right(1) in ["1", "2", "3"] else 0
            var ok: bool = game._request_arms(way)
            if held > 0:
                game.gesture_active = true
                game.arms_drag = true
            log.append("%s:%s" % [want, ok])
        if held > 0 and game.arms_level >= held and str(game._arms_info().get("charge", "")) == "hold":
            game.arms_drag = false
            game.gesture_active = false
            held = 0
        if opt.has("log"): # 関節の実際の位置を1コマずつ残す
            var row_ := {"tick": tick, "clip": str(game.rig.current_clip) if opt.has("dodge") else clip, "aim": [game.target.position.x - game.player.position.x, game.target.position.z - game.player.position.z], "lift": 0.0 if normal else game.rig.twin_arms.lift, "ground": game.rig.twin_arms.ground, "off": game.rig.twin_arms.frame_offset, "mid": game.rig.twin_arms.goal.get_center().y, "size": game.rig.twin_arms.goal.size.y, "beyond": game.rig.twin_arms.beyond}
            for b_: String in source.joints:
                var n_: Node3D = source.joints[b_]
                var q_ := n_.global_basis.get_rotation_quaternion()
                row_[b_] = [n_.global_position.x, n_.global_position.y, n_.global_position.z, q_.x, q_.y, q_.z, q_.w]
            for m_: MeshInstance3D in game.rig.find_children("*_arms__Shoulder_*", "MeshInstance3D", true, false):
                var n__ := str(m_.name)
                if m_.is_visible_in_tree() and not row_.has("Cover_" + ("R" if "Shoulder_R" in n__ else "L")):
                    var g_ := m_.global_basis.get_rotation_quaternion()
                    row_["Cover_" + ("R" if "Shoulder_R" in n__ else "L")] = [m_.global_position.x, m_.global_position.y, m_.global_position.z, g_.x, g_.y, g_.z, g_.w]
            var sg_: PackedVector3Array = source.segment()
            if sg_.size() == 2: row_["seg"] = [sg_[0].x, sg_[0].y, sg_[0].z, sg_[1].x, sg_[1].y, sg_[1].z]
            poses_.append(row_)
        if tick % int(opt.step) == 0 and tick >= int(opt.from):
            # 使う1コマだけ描く(固定コマ数で動かすこと)
            RenderingServer.render_loop_enabled = true
            await RenderingServer.frame_post_draw
            var shot := get_viewport().get_texture().get_image()
            if opt.has("frames"):
                DirAccess.make_dir_recursive_absolute(opt.frames)
                shot.save_jpg("%s/%04d.jpg" % [opt.frames, cells.size()], 0.92)
            if shot.get_height() > shot.get_width(): shot = shot.get_region(Rect2i(0, 0, shot.get_width(), shot.get_width()))
            shot.resize(CELL, CELL,  Image.INTERPOLATE_LANCZOS)
            shot.convert(Image.FORMAT_RGB8)
            cells.append(shot)
            RenderingServer.render_loop_enabled = false
        tick += 1
    if opt.has("log"): FileAccess.open(opt.log, FileAccess.WRITE).store_string(JSON.stringify(poses_))
    var wide := int(opt.wide)
    var sheet := Image.create(CELL * wide, CELL * ceili(float(cells.size()) / wide), false, Image.FORMAT_RGB8)
    for i in cells.size(): sheet.blit_rect(cells[i], Rect2i(0, 0, CELL, CELL), Vector2i(i % wide, i / wide) * CELL)
    sheet.save_png("%s/%s_%s.png" % [opt.out, text.replace(",", "-"), opt.cam])
    print("FILM ", text, " cells ", cells.size(), " ticks ", tick, " ", log)

func hide_meshes(n: Node) -> void:
    for m in n.find_children("*", "GeometryInstance3D", true, false): m.visible = false
