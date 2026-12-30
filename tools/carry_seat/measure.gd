extends SceneTree
## 盾と杭打ち機が前腕に触れているかを測るための書き出し。引数: 空のフォルダ, 番号, 全部の数（同時に動かす分け方）
## 1つの腕につき、手と前腕の形、NEXUSと待機の手首の向き、それぞれの盾と杭打ち機の形と置き場所を書く。
const Rig = preload("res://scripts/sera_rig.gd")
const Pose = preload("res://scripts/sera_nexus_exhibit_pose.gd")
const Catalog = preload("res://scripts/sera_prototype_catalog.gd")
const Armor = preload("res://scripts/sera_modular_armor.gd")
const PILES := ["PBA", "PBB", "PBC", "PBD", "PBE", "PBF"]
var rig: Node3D
var gear: RefCounted

func _initialize() -> void:
    await process_frame
    var args := OS.get_cmdline_user_args()
    var ids := {}
    for id: String in Catalog.selectable_order(false):
        var s: Dictionary = Catalog.spec(id)
        if not ids.has(s["slot"]): ids[s["slot"]] = []
        if s["rig_set"] not in ids[s["slot"]]: ids[s["slot"]].append(s["rig_set"])
    var player := CharacterBody3D.new()
    root.add_child(player)
    rig = Rig.new()
    rig.set_meta("sera_combat_neck_fit", true)
    player.add_child(rig)
    rig.enable_v107_locomotion()
    await process_frame
    rig.set_process(false)
    gear = rig.equipment_handler
    var arms: Array = ids["arms"]
    for n in arms.size():
        if n % int(args[2]) == int(args[1]):
            _arm(arms[n], ids, args[0])
    quit()

func _wear(slot: String, id: String) -> bool:
    gear.select_part(slot, id, false)
    return gear.current_for(slot) == id

func _idle(n: int) -> void:
    for i in n:
        rig.set_moving(false, false, Vector2(0, 1), false)
        rig._process(1.0 / 60.0)

func _joint(label: String) -> Transform3D:
    return (rig.find_child(label, true, false) as Node3D).global_transform

func _row(x: Transform3D) -> Array:
    return [x.basis.x.x, x.basis.x.y, x.basis.x.z, x.basis.y.x, x.basis.y.y, x.basis.y.z, x.basis.z.x, x.basis.z.y, x.basis.z.z, x.origin.x, x.origin.y, x.origin.z]

func _faces(slot: String, joint: String, frame: Transform3D) -> PackedVector3Array:
    var out := PackedVector3Array()
    for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
        if m.mesh == null or m.is_queued_for_deletion() or not m.is_visible_in_tree() or str(m.get_meta("sera_equipment_slot", "")) != slot:
            continue
        if joint != "":
            var up: Node = m
            while up != rig and String(up.name).get_slice("_", 0) not in ["Hand", "Forearm", "UpperArm"]:
                up = up.get_parent()
            if String(up.name) != joint: continue
        out.append_array((frame.affine_inverse() * m.global_transform) * m.mesh.get_faces())
    return out

func _arm(arms: String, ids: Dictionary, folder: String) -> void:
    for slot: String in ["head", "torso", "legs", "arms"]:
        _wear(slot, arms if arms in ids[slot] else "WHT")
    _wear("weapon_r", "AMB")
    _idle(30)
    var head := {"arms": arms, "wrist": {}, "items": []}
    var data := PackedByteArray()
    var put := func(kind: String, id: String, faces: PackedVector3Array, more := []) -> void:
        head["items"].append([kind, id, faces.size(), more])
        data.append_array(faces.to_byte_array())
    for held: String in ["AMB", "LNC"]:
        if not _wear("weapon_r", held) or (held == "AMB" and not _wear("weapon_l", "AMB")):
            continue
        var rows := []
        var note := func(what: String) -> void:
            rows.append([what, _row(_joint("Hand_L").affine_inverse() * _joint("Forearm_L"))])
        _idle(40)
        for i in 12:
            _idle(12)
            note.call("wait")
        gear.attachment_runtime.restore()
        gear.split_joints.restore()
        for bone: Node3D in rig.bones.values():
            if Pose.UPPER.has(String(bone.name)):
                bone.quaternion = Pose.UPPER[String(bone.name)]
        gear.refresh_r24_motion(false)
        note.call("nexus")
        head["wrist"][held] = rows
        _idle(30)
    if not head["wrist"].is_empty():
        put.call("hand", "", _faces("arms", "Hand_L", _joint("Hand_L")))
        put.call("fore_l", "", _faces("arms", "Forearm_L", _joint("Forearm_L")))
        _wear("weapon_r", "AMB")
        for id: String in Armor.MECH_SHIELDS:
            if _wear("weapon_l", id):
                _idle(2)
                put.call("shield", id, _faces("weapon_l", "", _joint("Hand_L")), _row(_joint("Hand_L").affine_inverse() * _shield()))
        for id: String in Armor.LANCES:
            if _wear("weapon_r", id):
                _idle(2)
                var faces := _faces("weapon_l", "", _joint("Hand_L"))
                if faces.size() > 0:
                    put.call("lance", id, faces, _row(_joint("Hand_L").affine_inverse() * _shield()) + [str(_shield_node().get_meta("sera_equipment_set", ""))])
    for id: String in PILES:
        if _wear("weapon_r", id):
            _idle(2)
            if id == "PBA": put.call("fore_r", "", _faces("arms", "Forearm_R", _joint("Forearm_R")))
            put.call("pile", id, _faces("weapon_r", "", _joint("Forearm_R")))
    var raw := JSON.stringify(head).to_utf8_buffer()
    var file := FileAccess.open(folder.path_join(arms + ".bin"), FileAccess.WRITE)
    file.store_32(raw.size())
    file.store_buffer(raw)
    file.store_buffer(data)
    file.close()
    print("OK ", arms, " ", head["items"].size())

func _shield_node() -> MeshInstance3D:
    for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
        if m.is_visible_in_tree() and str(m.get_meta("sera_equipment_slot", "")) == "weapon_l": return m
    return null

func _shield() -> Transform3D:
    return _shield_node().global_transform.orthonormalized()
