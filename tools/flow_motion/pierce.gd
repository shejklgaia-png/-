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
    for slot in ["head", "torso", "arms", "legs"]: gear.call("select_part", slot, opt.arms if slot == "arms" else "WHT", false)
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
    game._start_attack()
    var tick := 0
    var last := ""
    var held := 0
    var rest_ := 0
    var log := []
    while tick < 700:
        await late
        game.energy = 99999.0
        game.target_hp = maxf(game.target_hp, 9000.0) if "target_hp" in game else 0
        if opt.cam != "game": side.make_current()
        for layer in game.find_children("*", "CanvasLayer", true, false): layer.visible = false
        if opt.cam == "front": hide_meshes(game.target)
        for ui in game.find_children("*", "Control", false, false): ui.visible = false
        if tick > 10 and game.combat_state == game.CombatState.IDLE:
            rest_ += 1
            if rest_ > int(opt.get("after", "0")): break
        var clip: String = game.arms_clip.trim_prefix("Claw_0_")
        if game.combat_state == game.CombatState.STRIKE and clip != last:
            log.append("%s@%d" % [clip, tick])
            last = clip
        if game.combat_state == game.CombatState.STRIKE and not seq.is_empty() and game.arms_way.is_empty() and str(game._arms_info().get("charge", "")) not in ["windup", "hold"]:
            var want: String = seq.pop_front()
            var way: String = {"V": "B", "U": "F", "SR": "R", "SL": "L", "N": "N"}[want.rstrip("12")]
            held = 0 if not want.ends_with("1") and not want.ends_with("2") else int(want.right(1))
            var ok: bool = game._request_arms(way)
            if held > 0:
                game.gesture_active = true
                game.arms_drag = true
            log.append("%s:%s" % [want, ok])
        if held > 0 and game.arms_level >= held and str(game._arms_info().get("charge", "")) == "hold":
            game.arms_drag = false
            game.gesture_active = false
            held = 0
        if tick % int(opt.step) == 0 and game.combat_state == game.CombatState.STRIKE and tick >= int(opt.from): snap((clip if clip != "" else "段") + "@" + str(tick))
        tick += 1
    var f := FileAccess.open(opt.out + "/" + str(opt.get("name", "mesh")) + ".json", FileAccess.WRITE)
    f.store_string(JSON.stringify({"mesh": geo, "frames": snaps}))
    f.close()
    print("MESH ", snaps.size(), " ", geo.size(), " ", log)

var geo := {}
var snaps := []
func snap(clip: String) -> void:
    var row := {}
    for m: MeshInstance3D in game.rig.find_children("*", "MeshInstance3D", true, false):
        if not m.is_visible_in_tree() or m.mesh == null: continue
        var key := String(game.rig.get_path_to(m))
        if not geo.has(key):
            var v := m.mesh.get_faces()
            var a := []
            for p in v: a.append_array([snappedf(p.x, .0001), snappedf(p.y, .0001), snappedf(p.z, .0001)])
            geo[key] = {"v": a, "skin": m.skin != null}
        var t := m.global_transform
        row[key] = [t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]
    var js := {}
    for n in game.rig.twin_arms.joints:
        var t: Transform3D = (game.rig.twin_arms.joints[n] as Node3D).global_transform
        js[n] = [t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]
    snaps.append({"j": js, "clip": clip, "at": game.arms_frame if "arms_frame" in game else 0, "t": row})

func hide_meshes(n: Node) -> void:
    for m in n.find_children("*", "GeometryInstance3D", true, false): m.visible = false
