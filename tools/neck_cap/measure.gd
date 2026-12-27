extends SceneTree
## 頭と胴の形、組ごとの首の骨の位置を書き出す。build.py が読む。使い方は README_ja.md
## godot --headless --path ゲーム -s res://tools/neck_cap/measure.gd -- 出力フォルダー [何番目 何分割]
const Rig := preload("res://scripts/sera_rig.gd")
const Pose := preload("res://scripts/sera_nexus_exhibit_pose.gd")
const Catalog := preload("res://scripts/sera_prototype_catalog.gd")
const NeckCap := preload("res://scripts/sera_neck_cap.gd")
const BASE := "WHT" # 頭の形は、この胴に載せた時の位置で書き出す
var rig: Node3D
var gear: RefCounted

func _initialize() -> void:
    await process_frame
    var args := OS.get_cmdline_user_args()
    var part := int(args[1]) if args.size() > 2 else 0
    var parts := int(args[2]) if args.size() > 2 else 1
    var player := CharacterBody3D.new()
    root.add_child(player)
    rig = Rig.new()
    player.add_child(rig)
    rig.enable_v107_locomotion()
    await process_frame
    rig.set_process(false)
    gear = rig.equipment_handler
    for slot in ["head", "torso", "arms", "legs", "booster"]:
        gear.select_part(slot, BASE, false)
    var heads := _sets("head")
    var torsos := _sets("torso")
    var pairs := {}
    for i in torsos.size():
        var torso: String = torsos[i]
        if i % parts != part and torso != BASE:
            continue
        gear.select_part("torso", torso, false)
        for head: String in heads:
            gear.select_part("head", head, false)
            _stand()
            var to_rig := rig.global_transform.affine_inverse()
            var at := to_rig * (rig.get_node("Waist/Torso/Chest/Neck") as Node3D).global_position
            at.y += NeckCap.drop(head, torso) # いつも、下げる前の高さから測る
            pairs[head + "/" + torso] = [at.x, at.y, at.z]
            if torso == BASE:
                _shape("%s/head_%s.bin" % [args[0], head], gear.available[head]["head"], to_rig, NeckCap.drop(head, torso))
            if head == heads[0]:
                _shape("%s/torso_%s.bin" % [args[0], torso], gear.available[torso]["torso"], to_rig, 0.0)
    var file := FileAccess.open("%s/pairs_%d.json" % [args[0], part], FileAccess.WRITE)
    file.store_string(JSON.stringify(pairs))
    file.close()
    quit()

func _sets(slot: String) -> Array:
    var out := []
    for id in Catalog.selectable_order(false):
        if Catalog.spec(id)["slot"] == slot:
            out.append(Catalog.spec(id)["rig_set"])
    return out

func _stand() -> void:
    for i in 2:
        rig.set_moving(false, false, Vector2(0, 1), false)
        rig._process(1.0 / 60.0)
    # 待機の呼吸で胸が最大17mm上下するので、NEXUS と同じ止まった姿勢に置き直してから測る
    rig.current_clip = "NEXUS_pose"
    rig.clip_time = 0.0
    rig.blending_for = 1.0
    rig.blend_duration = 0.0
    rig._apply_animation(0.0)
    gear.attachment_runtime.restore()
    gear.split_joints.restore()
    var turns: Dictionary = Pose.UPPER.merged(Pose.LEGS[BASE]["rotations"], true) # NEXUS の立ち姿
    for bone: Node3D in rig.bones.values():
        if turns.has(String(bone.name)):
            bone.quaternion = turns[String(bone.name)]
    gear.refresh_r24_motion(false)
    gear.attachment_runtime.translate_local(rig.get_node("Waist/Torso/Chest/Neck"), Vector3.UP * gear.neck_seat_y(gear.current_for("head"), gear.current_for("torso")))

func _shape(path: String, meshes: Array, to_rig: Transform3D, up: float) -> void:
    var rows := []
    var data := PackedByteArray()
    for m: MeshInstance3D in meshes:
        if m.mesh == null or not m.is_visible_in_tree():
            continue
        var points: PackedVector3Array = m.mesh.get_faces()
        var place := to_rig * m.global_transform
        for i in points.size():
            points[i] = place * points[i] + Vector3.UP * up
        rows.append([String(m.get_parent().name), points.size()])
        data.append_array(points.to_byte_array())
    var title := JSON.stringify(rows).to_utf8_buffer()
    var file := FileAccess.open(path, FileAccess.WRITE)
    file.store_32(title.size())
    file.store_buffer(title)
    file.store_buffer(data)
    file.close()
