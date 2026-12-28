extends Node
## 装備の画面を開き、指定した組を構えさせて撮る。 -- out=/tmp/a set=WHT weapon=AXH[,GS,…] yaw=0
func _ready() -> void:
    var opt := {"out": "/tmp/hangar", "set": "WHT", "weapon": "AXH", "left": "AMB", "yaw": "0"}
    for a in OS.get_cmdline_user_args(): opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
    RenderingServer.render_loop_enabled = false # 撮る時だけ描く
    DirAccess.make_dir_recursive_absolute(opt.out)
    var room: Node = load("res://scenes/command_nexus.tscn").instantiate()
    add_child(room)
    for i in 60: await get_tree().process_frame
    var nexus: Node = room
    if not nexus.has_method("_begin_target_focus"):
        for n in room.find_children("*", "", true, false):
            if n.has_method("_begin_target_focus"): nexus = n
    var gear: RefCounted = nexus.sera_display_rig.equipment_handler
    for slot in ["head", "torso", "arms", "legs", "booster"]: gear.call("select_part", slot, opt.set, false)
    nexus.focused_target = "CUSTOMIZE"
    nexus._begin_target_focus("CUSTOMIZE")
    for i in 150: await get_tree().process_frame
    var sheet: Node = nexus.customize_part_picker
    sheet.go("mine")
    for i in 40: await get_tree().process_frame
    for w in String(opt.weapon).split(","):
        gear.call("select_part", "weapon_l", opt.left, false)
        gear.call("select_part", "weapon_r", w, false)
        sheet.show_exhibit()
        for yaw in String(opt.yaw).split("/"):
            sheet._face(deg_to_rad(float(yaw)), true)
            for i in 50: await get_tree().process_frame
            RenderingServer.render_loop_enabled = true
            for i in 3: await RenderingServer.frame_post_draw
            nexus.cam.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [opt.out, w, yaw])
            RenderingServer.render_loop_enabled = false
    get_tree().quit()
