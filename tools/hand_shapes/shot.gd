extends SceneTree
# 手の拡大。上から素手、片手剣、大剣、盾の手。左から甲、手のひら、親指の側、指先の斜め。
# xvfb-run -a godot --path . --rendering-driver opengl3 -s res://tools/hand_shapes/shot.gd -- 出力.png LPS
const Rig = preload("res://scripts/sera_rig.gd")
const Lighting = preload("res://scripts/sera_part_preview_lighting.gd")
const SLOTS := ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]
const CELL := 360

func _initialize() -> void:
    await process_frame
    var args := OS.get_cmdline_user_args()
    root.size = Vector2i(CELL, CELL)
    var stage := Node3D.new()
    root.add_child(stage)
    Lighting.install(stage)
    var camera := Camera3D.new()
    camera.projection = Camera3D.PROJECTION_ORTHOGONAL
    camera.size = 0.42
    camera.near = 0.01
    stage.add_child(camera)
    camera.make_current()
    var arms := args[1].trim_suffix("_HI") # _HI はハイモデル版の形
    load("res://scripts/sera_prototype_catalog.gd").high_models_only = arms != args[1]
    var sheet := Image.create(CELL*4, CELL*4, false, Image.FORMAT_RGB8)
    var rows := [["AMB", "R", true], ["AMB", "R", false], ["GS", "R", false], ["AMB", "L", false]]
    for k in 4:
        var player := CharacterBody3D.new()
        root.add_child(player)
        var rig: Node3D = Rig.new()
        rig.set_meta("sera_combat_neck_fit", true)
        player.add_child(rig)
        rig.enable_v107_locomotion()
        await process_frame
        rig.set_process(false)
        var gear: RefCounted = rig.equipment_handler
        var ids := [arms, arms, arms, arms, "NONE", rows[k][0], "AMB"]
        for i in 7:
            gear.select_part(SLOTS[i], ids[i], false)
        for i in 60:
            rig.set_moving(false, false, Vector2(0, 1), false)
            rig._process(1.0/60.0)
            OS.delay_msec(4)
        if rows[k][2]:
            gear.refresh_r24_motion(true)
        var side: String = rows[k][1]
        var hand: Transform3D = rig.find_child("Hand_"+side, true, false).global_transform.orthonormalized()
        for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
            var keep := false
            var p: Node = m
            while p != rig and p != null:
                keep = keep or String(p.name) in ["Hand_"+side, "Forearm_"+side]
                p = p.get_parent()
            if not keep or (rows[k][2] and String(m.get_meta("sera_equipment_slot", "")).begins_with("weapon")):
                m.visible = false
        var out := hand.basis.x * (1.0 if side == "R" else -1.0)
        var focus := hand.origin + out*0.09 - hand.basis.y*0.02
        var ways := [hand.basis.y, -hand.basis.y, -hand.basis.z, (-hand.basis.z*0.6-hand.basis.y*0.55+out*0.6).normalized()]
        for v in 4:
            camera.global_transform = Transform3D(Basis.looking_at(-ways[v], -out if v < 3 else hand.basis.y), focus+ways[v]*0.6)
            for i in 2:
                await process_frame
                await RenderingServer.frame_post_draw
            var image := root.get_texture().get_image()
            image.convert(Image.FORMAT_RGB8)
            sheet.blit_rect(image, Rect2i(0, 0, CELL, CELL), Vector2i(v, k)*CELL)
        player.queue_free()
        await process_frame
    sheet.save_png(args[0])
    print("撮った ", args[0])
    quit()
