extends SceneTree
# 右手の座標で、片手剣と大剣の柄の三角形を書き出す。
# godot --headless --path . -s res://tools/hand_shapes/dump.gd -- 出力.json LPS,RNG
const Rig = preload("res://scripts/sera_rig.gd")
const HandShapes = preload("res://scripts/sera_hand_shapes.gd")
const SLOTS := ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]

func _initialize() -> void:
    await process_frame
    var args := OS.get_cmdline_user_args()
    var out := {}
    for look in args[1].split(","):
        var arms: String = look.trim_suffix("_HI") # _HI はハイモデル版の形
        load("res://scripts/sera_prototype_catalog.gd").high_models_only = look != arms
        var one := {}
        for weapon in ["AMB", "GS", "HMA"]:
            var player := CharacterBody3D.new()
            root.add_child(player)
            var rig: Node3D = Rig.new()
            rig.set_meta("sera_combat_neck_fit", true)
            player.add_child(rig)
            rig.enable_v107_locomotion()
            await process_frame
            rig.set_process(false)
            var gear: RefCounted = rig.equipment_handler
            var ids := [arms, arms, arms, arms, "NONE", weapon, "NONE"]
            for k in 7:
                gear.select_part(SLOTS[k], ids[k], false)
            for i in 60:
                rig.set_moving(false, false, Vector2(0, 1), false)
                rig._process(1.0/60.0)
            if gear.current_for("arms") == arms and gear.current_for("weapon_r") == weapon:
                for side: String in (["R"] if weapon != "GS" else ["R", "L"]): # 左手は鏡にして、右手と同じ向きで書く
                    var hand: Transform3D = rig.find_child("Hand_"+side, true, false).global_transform.orthonormalized()
                    var back: Transform3D = Transform3D(Basis.IDENTITY, -HandShapes.seat(arms)) if weapon == "AMB" else Transform3D.IDENTITY
                    var list := []
                    for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
                        if m.mesh == null or not m.is_visible_in_tree() or String(m.get_meta("sera_equipment_slot", "")) != "weapon_r":
                            continue
                        var face := m.mesh.get_faces()
                        var x := back * hand.affine_inverse() * m.global_transform
                        for i in range(0, face.size(), 3):
                            var tri := [x*face[i], x*face[i+1], x*face[i+2]]
                            if minf(absf(tri[0].z), minf(absf(tri[1].z), absf(tri[2].z))) < 0.12 or signf(tri[0].z) != signf(tri[2].z) or signf(tri[0].z) != signf(tri[1].z):
                                for p: Vector3 in tri:
                                    list.append_array([snappedf(p.x*(1.0 if side == "R" else -1.0), 1e-5), snappedf(p.y, 1e-5), snappedf(p.z, 1e-5)])
                    one[weapon if side == "R" else weapon+"_L"] = list
            player.free()
        out[look] = one
    FileAccess.open(args[0], FileAccess.WRITE).store_string(JSON.stringify(out))
    print("柄を書き出した ", out.keys())
    quit()
