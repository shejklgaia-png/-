extends RefCounted
## Shared A03 runtime and equipment-intake articulation adapter.
const SOURCE = "res://tools/modeling_studio/f1_mechanical_l2c_bilateral.json"
const CommonConnector = preload("res://scripts/sera_common_connector_runtime.gd")
const R07Fit = preload("res://scripts/sera_r07_fit.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")
const F1_ELBOW = preload("res://scripts/sera_split_joints.gd").F1_ELBOW
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const GREAT_LEFT: Vector3 = preload("res://scripts/sera_wr05.gd").LEFT
var common_connector := CommonConnector.new()
const NormalF1Motion = preload("res://scripts/sera_normal_f1_motion.gd")
var normal_f1 := NormalF1Motion.new()
var normal_f1_applied := false
# The F1 arm can keep its native stock anchor while a narrower chest still
# gets an actual mechanical connection. These are independent chest-local
# steel seats, not AP offsets applied to every arm (or to saved loadouts).
const STOCK_F1_SEAT := {
    "ARIA": Vector3(0.234, 0.164, 0.038),
    "D02": Vector3(0.149, 0.206, 0.019),
    "NEON": Vector3(0.100, 0.200, 0.0),
    "VSP": Vector3(0.195, 0.201, 0.024),
    "WHT": Vector3(0.149, 0.206, 0.019),
}
# R07 stock pad fit allowances. X is inset into the chest in metres,
# Y is the fraction of hub behind the visible end of the pad. ARIA needs
# more chest engagement; WHT/D02 need overlap at the opposite end.
const R07_PAD_FIT := {
    "ARIA": Vector2(0.014, 0.20),
    "D02": Vector2(0.0, 0.15),
    "WHT": Vector2(0.0, 0.15),
}
# Shift each stock pitch housing inward on its existing shaft. The
# root, real AP mating plane, elbow and physical wrist/weapon stay put.
# X: shoulder housing inset. Y: additional stationary lip engagement.
const F1_COMPACT_SOCKET_REACH := {
    "ARIA": Vector2(0.014, 0.002),
    "D02": Vector2(0.031, 0.012),
    "NEON": Vector2(0.050, 0.012),
    "VSP": Vector2(0.023, 0.007),
    "WHT": Vector2(0.031, 0.012),
}
const WAIT_CLIP := "Wait_motion"
const NEUTRAL_ADDUCTION_DEG := 11.0
# S04 already contacts its underarm flange in neutral; do not
# push the F1 frame further into that torso while closing the gap.
const NEUTRAL_CLEARANCE_LIMIT_DEG := {"S04": 0.0}
var ready_weight := 0.0
var ready_from := 0.0
var ready_goal := -1.0
var ready_clip := ""
var seat_bridges: Dictionary = {}
var seat_dimensions: Dictionary = {}
var native_socket_rest: Dictionary = {}
var applied_socket_reach: Dictionary = {}
var native_elbow_rest: Dictionary = {}

var grip_open_showcase_active := false
# One-hand Amber/R7: measured on the accepted F1 120% / default weapon AP.
# The only shape variants are the two palm plates; bones remain rigid.
const AMBER_GRIP_SHAPE_NODES := ["L__Fist_palm_frame", "L__Fist_dorsal_plate"]
const AMBER_GRIP_SHAPE_FADE := Vector2(0.015408383603345763, 0.06051885618557617)
const AMBER_GRIP_SHAPE_SCALE := Vector3(0.8305450487755331, 1.0238455809210576, 1.031372765384669)
const AMBER_GRIP_SHAPE_SHIFT := Vector3(-0.03628393687108115, 0.0, 0.0)
const AMBER_GRIP_THUMB_SHIFT := Vector3(0.0012682942896393202, 0.00500413902002844, 0.0033727119221289062)
const AMBER_GRIP_POSE := {
    "L__Finger_Index_DIP_R": Vector3(0.000000000000, -32.676235262951, 0.000000000000),
    "L__Finger_Index_MCP_R": Vector3(-2.000000000000, -30.830404682562, 0.000000000000),
    "L__Finger_Index_PIP_R": Vector3(0.000000000000, -46.775638342415, 0.000000000000),
    "L__Finger_Little_DIP_R": Vector3(0.000000000000, -20.519077043454, 0.000000000000),
    "L__Finger_Little_MCP_R": Vector3(3.000000000000, -31.673070508766, 0.000000000000),
    "L__Finger_Little_PIP_R": Vector3(0.000000000000, -12.868360164484, 0.000000000000),
    "L__Finger_Middle_DIP_R": Vector3(0.000000000000, -13.960514480264, 0.000000000000),
    "L__Finger_Middle_MCP_R": Vector3(0.000000000000, -40.269573337717, 0.000000000000),
    "L__Finger_Middle_PIP_R": Vector3(0.000000000000, -52.792926499993, 0.000000000000),
    "L__Finger_Ring_DIP_R": Vector3(0.000000000000, -31.708192936841, 0.000000000000),
    "L__Finger_Ring_MCP_R": Vector3(1.000000000000, -33.006481766282, 0.000000000000),
    "L__Finger_Ring_PIP_R": Vector3(0.000000000000, -48.195917476787, 0.000000000000),
    "L__Thumb_CMC_R": Vector3(0.000000000000, 0.000000000000, 55.469708308382),
    "L__Thumb_IP_R": Vector3(0.000000000000, -14.559600673696, 0.000000000000),
    "L__Thumb_MCP_R": Vector3(0.000000000000, -31.051068211361, 0.000000000000),
    "L__Thumb_Opposition_R": Vector3(52.637823579218, -41.296550679844, 0.000000000000),
}
const AMBER_GRIP_PALM_PIVOTS := ["L__Finger_Index_MCP_R", "L__Finger_Middle_MCP_R", "L__Finger_Ring_MCP_R", "L__Finger_Little_MCP_R", "L__Thumb_Opposition_R"]
const AMBER_GRIP_LOCAL_ORIGIN := Vector3(0.034166666667, -0.0125, -0.104166666667)
const AMBER_GRIP_LOCAL_BASIS := Basis(Vector3(0,0,-1.35), Vector3(0,1.35,0), Vector3(1.35,0,0))
var grip_amber_grasp_active := false
var grip_amber_reference: MeshInstance3D
var grip_amber_mesh_rest: Dictionary = {}
var grip_amber_mesh_grasp: Dictionary = {}
var grip_amber_pivot_rest: Dictionary = {}
var grip_amber_pivot_grasp: Dictionary = {}
var rig: Node3D
var equipment: RefCounted
var plugs: Dictionary = {}
var slide_way := 0.0 # 槌の左手を滑らせている向き(0=滑らせていない)
var slide_now := 0.0 # 滑らせている量(m)
var slide_way_next := 0.0
var slide_next := 0.0

# 前のコマの最後に決まった滑りを引き継ぐ(1コマに何度も合わせ直すので、コマの始めに1回だけ呼ぶ)
func keep_slide() -> void:
    slide_way = slide_way_next
    slide_now = slide_next
# Reversible weapon-carrier pose; the stock arm remains the motion driver.
var weapon_mount_originals: Dictionary = {}
var nodes: Dictionary = {}
var rest: Dictionary = {}
var bones: Dictionary = {}
var meshes: Array = []
var valid: bool = false
var wr05_wrist_active := false
var wr05_digits_active := false
var scale_percent: float = 1.20
# Source is Z-up and front -Y; game is Y-up and front -Z.
# The proper basis changes handed side labels, so use the opposite source
# half on each game bone, not a negative scale or a second mesh reflection.
const MOUNT_BASIS = Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)

# These weapons carry their own wrist: two-handed swords, long swords, the two-handed axe and hammer, the rapiers, the lance and the katanas.
const STOCK_WRIST := ["GS", "AXH", "GSA", "GSB", "GSC", "HMA", "RPA", "RPB", "RPC"] + HandRules.LANCES + HandRules.LONGSWORDS + HandRules.KATANAS

func _source_side(game_side: String) -> String:
    return "L" if game_side == "R" else "R"

func _arm_basis(game_side: String) -> Basis:
    var sign_x: float = 1.0 if game_side == "R" else -1.0
    return Basis(Vector3(0,-sign_x,0),Vector3.BACK,Vector3(-sign_x,0,0))

func _v(raw: Array) -> Vector3:
    return Vector3(float(raw[0]),float(raw[1]),float(raw[2]))

func setup(target: Node3D, handler: RefCounted) -> void:
    rig = target
    equipment = handler
    if not FileAccess.file_exists(SOURCE):
        push_warning("A03 bundled source missing: " + SOURCE)
        return
    if FileAccess.get_sha256(SOURCE) != "d27104cb82c5c7f053ebe338ea4704805141d5342c2edd7c0bbbe11ccf153edd":
        push_error("A03 source fingerprint mismatch")
        return
    var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
    if not data is Dictionary:
        return
    for bone in (rig.get("bones") as Dictionary).values():
        bones[str(bone.name)] = bone
    for side in ["R","L"]:
        if not bones.has("UpperArm_" + side) or not bones.has("Forearm_" + side):
            return
    var available: Dictionary = handler.get("available")
    var set_c: Dictionary = available.get("C",{})
    if not (set_c.get("arms",[]) as Array).is_empty():
        push_error("F1 intake: arms/C already occupied")
        return
    var mats: Dictionary = {}
    for key in data["materials"]:
        var spec: Dictionary = data["materials"][key]
        var rgb: Array = spec["rgb"]
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(float(rgb[0]),float(rgb[1]),float(rgb[2]))
        mat.metallic = float(spec.get("metallic",0.0))
        mat.roughness = float(spec.get("roughness",0.5))
        mats[key] = mat
    for raw in data["parts"]:
        var p: Dictionary = raw
        var id: String = p["name"]
        if id == "F1_Pair_Root":
            continue
        var source_side: String = id.left(1)
        var side: String = _source_side(source_side)
        var node: Node3D
        if p.get("shape") == "mesh":
            var surface := SurfaceTool.new()
            surface.begin(Mesh.PRIMITIVE_TRIANGLES)
            surface.set_smooth_group(-1)
            var verts: Array = p["vertices"]
            for face in p["faces"]:
                # Godot uses clockwise front faces; source faces are CCW.
                for idx in [face[0],face[2],face[1],face[0],face[3],face[2]]:
                    surface.add_vertex(_v(verts[int(idx)]))
            surface.generate_normals()
            var mesh := MeshInstance3D.new()
            mesh.mesh = surface.commit()
            if id in AMBER_GRIP_SHAPE_NODES:
                grip_amber_mesh_rest[id] = mesh.mesh
                grip_amber_mesh_grasp[id] = _make_amber_palm_mesh(verts, p["faces"])
            mesh.material_override = mats.get(p.get("material","frame"))
            mesh.visible = false
            mesh.set_meta("sera_equipment_set", "C")
            mesh.set_meta("sera_paint_region_id", id)
            mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            node = mesh
            meshes.append(mesh)
        else:
            node = Node3D.new()
        node.name = id
        if id.ends_with("__F1_Root"):
            var upper: Node3D = bones["UpperArm_" + side]
            # Keep the actual socket at the game shoulder pivot, with its
            # inward axis facing the torso rather than rolling with the arm.
            node.name = side + "__F1_Root"
            upper.add_child(node)
            node.basis = upper.basis.orthonormalized().inverse() * MOUNT_BASIS
        else:
            var parent: Node3D = nodes.get(p["parent"])
            if parent == null:
                return
            parent.add_child(node)
            node.position = _v(p.get("location",[0,0,0]))
            node.basis = Basis.from_euler(_v(p.get("rotation_deg",[0,0,0])) * PI / 180.0, EULER_ORDER_ZYX)
        nodes[id] = node
        rest[id] = node.basis
        if id in AMBER_GRIP_PALM_PIVOTS:
            grip_amber_pivot_rest[id] = node.position
            var grip_position := _amber_palm_vertex(node.position)
            if id == "L__Thumb_Opposition_R":
                grip_position += AMBER_GRIP_THUMB_SHIFT
            grip_amber_pivot_grasp[id] = grip_position
    if meshes.is_empty():
        return
    set_c["arms"] = meshes
    available["C"] = set_c
    # Mating plane of the source shoulder socket lip: x=-137 mm for
    # source R and +137 mm for its reflected half. Keep the model intact.
    for side in ["R","L"]:
        var prefix: String = _source_side(side) + "__"
        var root: Node3D = nodes[prefix+"F1_Root"]
        var plug := Node3D.new()
        plug.name = "A03_MatingFace_" + side
        root.add_child(plug)
        plug.position = Vector3(0.137 if side == "R" else -0.137,0,0)
        plugs[side] = plug
        native_elbow_rest[side] = (nodes[prefix + "Elbow_central_link_R"] as Node3D).position
        for name in ["Shoulder_socket_10", "Shoulder_socket_lip"]:
            var piece: MeshInstance3D = nodes[prefix + name]
            native_socket_rest[prefix + name] = piece.transform
    if not common_connector.setup_arms(nodes,scale_percent):
        push_warning("A03 R02: original rings retained")
    valid = true
    handler.set("preview_arm_adapter",self)

func plug_for(key: String) -> Node3D:
    return plugs.get(key.right(1).to_upper()) as Node3D

func restore_weapon_mounts() -> void:
    for node in weapon_mount_originals:
        if is_instance_valid(node):
            node.transform = weapon_mount_originals[node]
    weapon_mount_originals.clear()

# 今見えている手の姿勢を、これから合わせ直す元にする（後から restore しても、つなぎの途中の手が古い姿勢へ戻らない）
func adopt_hands() -> void:
    for side in ["L", "R"]:
        weapon_mount_originals.erase(bones.get("Hand_" + side))

func source_transform(node: Node3D) -> Transform3D:
    return weapon_mount_originals.get(node,node.transform)

func forearm_mount_basis(side: String) -> Basis:
    var actual: Node3D = nodes.get(_source_side(side)+"__Forearm_R")
    if not is_instance_valid(actual):
        return (bones["Forearm_"+side] as Node3D).global_basis.orthonormalized()
    return actual.global_basis.orthonormalized() * _arm_basis(side).inverse()

# Align the stock weapon carrier to the actual A03 wrist. Do not move the
# upper/forearm driver or scale the weapon; its own AP is solved afterwards.
# The original stock grip-to-weapon and sheath-to-forearm transforms survive.
func align_weapon_mounts() -> void:
    restore_weapon_mounts()
    if not valid:
        return
    for side in ["L","R"]:
        var prefix: String = _source_side(side)+"__"
        var hand: Node3D = bones.get("Hand_"+side)
        var actual: Node3D = nodes.get(prefix+"Hand_R")
        var fore: Node3D = bones.get("Forearm_"+side)
        var actual_fore: Node3D = nodes.get(prefix+"Forearm_R")
        if not is_instance_valid(hand) or not is_instance_valid(actual) or not is_instance_valid(fore) or not is_instance_valid(actual_fore):
            continue
        var actual_basis: Basis = actual.global_basis.orthonormalized() * _arm_basis(side).inverse()
        weapon_mount_originals[hand] = hand.transform
        hand.global_transform = Transform3D(actual_basis.scaled(hand.global_basis.get_scale()),actual.global_position)
        if side == "L" and HandRules.is_katana(str(equipment.call("current_for","weapon_r"))):
            var sheath := fore.get_node_or_null("Katana_l") as Node3D
            if is_instance_valid(sheath):
                var stock_frame := Transform3D(fore.global_basis.orthonormalized(),fore.global_position)
                var real_frame := Transform3D(forearm_mount_basis(side),actual_fore.global_position)
                weapon_mount_originals[sheath] = sheath.transform
                sheath.global_transform = real_frame * stock_frame.affine_inverse() * sheath.global_transform

# Open exhibit pose uses only authored rigid thumb links. The physical
# wrist/palm node and the weapon carrier are not adjusted by this role.
func set_open_hand_showcase(enabled: bool) -> void:
    if not valid or grip_open_showcase_active == enabled:
        return
    for side in ["R", "L"]:
        var origin_side: String = _source_side(side)
        var prefix: String = origin_side + "__"
        var handed: float = -1.0 if origin_side == "L" else 1.0
        var poses: Dictionary = {
            "Thumb_Opposition_R": Vector3(-28.0, -handed * 5.0, 0.0),
            "Thumb_CMC_R": Vector3(0.0, 0.0, -handed * 61.0),
            "Thumb_MCP_R": Vector3(0.0, handed * 6.0, 0.0),
            "Thumb_IP_R": Vector3(0.0, handed * 4.0, 0.0),
        }
        for joint in poses:
            var key: String = prefix + joint
            var pivot: Node3D = nodes.get(key) as Node3D
            if not is_instance_valid(pivot) or not rest.has(key):
                continue
            if enabled:
                pivot.basis = Basis.from_euler((poses[joint] as Vector3) * PI / 180.0, EULER_ORDER_ZYX)
            else:
                pivot.basis = rest[key]
    grip_open_showcase_active = enabled


func _amber_palm_vertex(v: Vector3) -> Vector3:
    var t := clampf((-v.z - AMBER_GRIP_SHAPE_FADE.x) /
        (AMBER_GRIP_SHAPE_FADE.y - AMBER_GRIP_SHAPE_FADE.x), 0.0, 1.0)
    return v + (t * t * (3.0 - 2.0 * t)) * (
        (v - Vector3(0.004, 0.0, -0.026)) * (AMBER_GRIP_SHAPE_SCALE - Vector3.ONE)
        + AMBER_GRIP_SHAPE_SHIFT)


func _make_amber_palm_mesh(vertices: Array, faces: Array) -> ArrayMesh:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    surface.set_smooth_group(-1)
    for face in faces:
        for idx in [face[0],face[2],face[1],face[0],face[3],face[2]]:
            surface.add_vertex(_amber_palm_vertex(_v(vertices[int(idx)])))
    surface.generate_normals()
    return surface.commit()


# A grip role, not a new arm or a weapon AP. Each mesh and pivot returns to
# its exact authored reference when switching away. No per-frame allocations
# while active; two palm surface arrays are made once with the C adapter.
func _amber_grip_matches() -> bool:
    if not is_instance_valid(grip_amber_reference):
        var carrier: Node3D = rig.get("sword_bone") as Node3D
        if carrier == null:
            return false
        grip_amber_reference = carrier.get_node_or_null("SERA_Sword_1000T") as MeshInstance3D
        if grip_amber_reference == null:
            return false
    var hand: Node3D = nodes["L__Hand_R"] as Node3D
    var frame := hand.global_transform.affine_inverse() * grip_amber_reference.global_transform
    return frame.origin.distance_squared_to(AMBER_GRIP_LOCAL_ORIGIN) < 0.000000005625         and frame.basis.is_equal_approx(AMBER_GRIP_LOCAL_BASIS)


func set_right_amber_grip(enabled: bool) -> void:
    if not valid:
        return
    enabled = enabled and is_equal_approx(scale_percent,1.20) and _amber_grip_matches()
    if grip_amber_grasp_active == enabled:
        return
    for id in AMBER_GRIP_SHAPE_NODES:
        var n: MeshInstance3D = nodes[id] as MeshInstance3D
        n.mesh = grip_amber_mesh_grasp[id] if enabled else grip_amber_mesh_rest[id]
    for id in AMBER_GRIP_PALM_PIVOTS:
        var n: Node3D = nodes[id] as Node3D
        n.position = grip_amber_pivot_grasp[id] if enabled else grip_amber_pivot_rest[id]
    for id in AMBER_GRIP_POSE:
        var n: Node3D = nodes[id] as Node3D
        n.basis = Basis.from_euler((AMBER_GRIP_POSE[id] as Vector3) * PI / 180.0,
            EULER_ORDER_ZYX) if enabled else rest[id]
    grip_amber_grasp_active = enabled


func set_size(value: float) -> void:
    scale_percent = clampf(value,0.25,4.0)
    if valid:
        sample_pose(true)

# Only the F1 mechanical link poses change. The socket, stock skeleton and
# weapon-to-palm transform are not rotated by this layer.
func _ready_weight(weapon: String) -> float:
    var clip := str(rig.get("current_clip"))
    if weapon in STOCK_WRIST or bool(rig.get_meta("sera_screening_only", false)) \
            or equipment.get("preview_attachment_owners") is Dictionary:
        ready_goal = -1.0
        return 0.0
    if bool(rig.get_meta("sera_nexus_static_pose_only", false)):
        return 1.0
    var ready := clip == WAIT_CLIP and not bool(rig.get("combat_playback")) \
        and not bool(rig.get("guard_playback")) and not bool(rig.get("step_playback")) \
        and not bool(rig.get("jump_playback")) and not bool(rig.get("damage_playback"))
    var target := 1.0 if ready else 0.0
    if ready_goal < 0.0:
        ready_from = target
    elif ready_clip != clip or ready_goal != target:
        ready_from = ready_weight
    ready_clip = clip
    ready_goal = target
    var span := maxf(float(rig.get("blend_duration")), 0.00001)
    var weight := smoothstep(0.0, 1.0, clampf(float(rig.get("blending_for")) / span, 0.0, 1.0))
    ready_weight = lerpf(ready_from, ready_goal, weight)
    return ready_weight


func sample_pose(active: bool) -> void:
    if not valid or not active:
        return
    common_connector.update_fit(scale_percent)
    var wr05_weapon: String = equipment.call("current_for", "weapon_r")
    if wr05_wrist_active and not (wr05_weapon in STOCK_WRIST or HandRules.ARMS.has(wr05_weapon) or not HandRules.combo_for(wr05_weapon).is_empty()):
        for side in ["R","L"]:
            var reset_prefix: String = _source_side(side) + "__"
            for joint in ["WristTwist_R","Hand_R"]:
                var reset_key: String = reset_prefix + joint
                (nodes[reset_key] as Node3D).basis = rest[reset_key]
        wr05_wrist_active = false
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    var torso: String = equipment.call("current_for", "torso")
    var tuck := float(NEUTRAL_CLEARANCE_LIMIT_DEG.get(torso, NEUTRAL_ADDUCTION_DEG))
    var adduction := _ready_weight(wr05_weapon) * deg_to_rad(tuck)
    var sword_wrist := _sword_wrist_weight(wr05_weapon)
    for side in ["R","L"]:
        var prefix: String = _source_side(side) + "__"
        var root: Node3D = nodes[prefix+"F1_Root"]
        var shoulder: Node3D = nodes[prefix+"Shoulder_R"]
        var stock_upper: Node3D = bones["UpperArm_" + side]
        var stock_fore: Node3D = bones["Forearm_" + side]
        var upper_basis: Basis = (rig.global_basis.inverse() * stock_upper.global_basis).orthonormalized()
        var sign_x: float = 1.0 if side == "R" else -1.0
        var correction := Basis.IDENTITY
        if is_instance_valid(chest) and adduction > 0.00001:
            var chest_forward := (rig.global_basis.inverse() * chest.global_basis).orthonormalized().z
            correction = Basis(chest_forward, -sign_x * adduction)
            upper_basis = correction * upper_basis

        var parent: Node3D = stock_upper.get_parent_node_3d()
        var mount_rotation: Basis = (rig.global_basis.inverse() * parent.global_basis).orthonormalized()
        if bool(equipment.get("r24_motion_active")):
            mount_rotation = equipment.call("get_r24_shoulder_rotation","arms_"+side.to_lower())
        var mount_basis: Basis = mount_rotation * MOUNT_BASIS
        # Rigid mounting ring follows the actual torso socket. The plug at
        # the lip end, not the internal shoulder pivot, mates with the socket.
        # Solve the full parent-relative transform, including any animated
        # parent scale. The authored mating plane stays at the native pivot.
        var upper_in_rig: Transform3D = rig.global_transform.affine_inverse() * stock_upper.global_transform
        var root_in_rig := Transform3D(mount_basis.scaled(Vector3.ONE * scale_percent), upper_in_rig.origin)
        var plug: Node3D = plugs[side]
        root_in_rig.origin -= root_in_rig.basis * plug.position
        root.transform = upper_in_rig.affine_inverse() * root_in_rig
        # Resolve the animated upper arm into the authored mechanical chain:
        # pitch about the fixed shaft X, swing about Y, then axial roll Z.
        var target: Basis = mount_basis.inverse() * upper_basis * _arm_basis(side)
        var reach := {}
        var grip_mix := 1.0
        if wr05_weapon in HandRules.HAMMERS:
            # Both palms stay on the shaft: the right F1 wrist goes to the stock
            # wrist, the left one to the shaft held there. F1 links are longer.
            reach = _reach_shaft(side, root_in_rig.origin, upper_in_rig, mount_basis)
            target = reach.get("basis", target)
        elif side == "R" and great_grip > 0.0:
            # 長いF1の腕でも、右手は標準の手の位置へ置く。左手が柄へ届く
            target = target.orthonormalized()
            reach = _reach_shaft(side, root_in_rig.origin, upper_in_rig, mount_basis)
            if not reach.is_empty():
                grip_mix = great_grip
                target = target.slerp((reach["basis"] as Basis).orthonormalized(), grip_mix)
        elif side == "L" and shared_grip > 0.0:
            # 角度どうしを混ぜると途中で腕が飛ぶので、手の位置を先に混ぜ、その位置へ届く腕の角度を解く
            target = target.orthonormalized()
            var loose_flex := _elbow_flex((rig.global_basis * mount_basis * target).orthonormalized().inverse() * _fore_direction(stock_fore, sign_x, adduction, correction))
            var loose: Vector3 = mount_basis * target * _wrist_tip(side, loose_flex)
            reach = _reach_shaft(side, root_in_rig.origin, upper_in_rig, mount_basis, loose)
            if not reach.is_empty():
                grip_mix = smoothstep(0.0, 0.35, shared_grip)
                target = target.slerp((reach["basis"] as Basis).orthonormalized(), grip_mix)
        var angles: Vector3 = target.orthonormalized().get_euler(EULER_ORDER_XYZ)
        var swing: Node3D = nodes[prefix+"ShoulderSwing_R"]
        var upper: Node3D = nodes[prefix+"UpperArm_R"]
        shoulder.basis = Basis(Vector3.RIGHT,angles.x)
        swing.basis = Basis(Vector3.UP,angles.y)
        upper.basis = Basis(Vector3.BACK,angles.z)
        var direction: Vector3 = _fore_direction(stock_fore, sign_x, adduction, correction)
        var local_dir: Vector3 = upper.global_basis.orthonormalized().inverse() * direction
        # The authored elbow folds toward source -Y (game forward); retain
        # the accepted 80/64 split and the central-link armor.
        var flex: float = _elbow_flex(local_dir)
        flex = lerpf(flex, reach.get("flex", flex), grip_mix)
        if side == "R":
            var twist: Node3D = nodes[prefix+"WristTwist_R"]
            var palm: Node3D = nodes[prefix+"Hand_R"]
            var weapon: String = equipment.call("current_for", "weapon_r")
            if rig.has_method("normal_n04_enabled") and rig.call("normal_n04_enabled") and ModularArmor.sword_motion_set(weapon) in ["A", "AMB"] and weapon not in STOCK_WRIST:
                var eligible := bool(rig.get("combat_playback")) or str(rig.get("current_clip")) == "ComboRecovery3"
                var t: float = rig.get("clip_time")
                var mix := clampf(float(rig.get("blending_for")) / maxf(float(rig.get("blend_duration")), 0.00001), 0.0, 1.0)
                var fit := normal_f1.draw(eligible, str(rig.get("current_clip")),
                    str(equipment.call("current_for", "torso")), weapon, t, mix,
                    PackedFloat32Array([angles.x, angles.y, angles.z, deg_to_rad(flex), 0.0, 0.0]))
                shoulder.basis = Basis(Vector3.RIGHT, fit[0])
                swing.basis = Basis(Vector3.UP, fit[1])
                upper.basis = Basis(Vector3.BACK, fit[2])
                flex = rad_to_deg(fit[3])
                twist.basis = (rest[prefix+"WristTwist_R"] as Basis) * Basis(Vector3.BACK, fit[4])
                palm.basis = (rest[prefix+"Hand_R"] as Basis) * Basis(Vector3.RIGHT, fit[5])
                normal_f1_applied = true
            elif normal_f1_applied:
                normal_f1.reset()
                twist.basis = rest[prefix+"WristTwist_R"]
                palm.basis = rest[prefix+"Hand_R"]
                normal_f1_applied = false
        _fold_elbow(side, flex, torso)

        if side == "R" and sword_wrist > 0.0001:
            _follow_sword_wrist(prefix, sword_wrist)
        if wr05_weapon in STOCK_WRIST or HandRules.ARMS.has(wr05_weapon) or not HandRules.combo_for(wr05_weapon).is_empty():
            # Keep native wrist position, but use the approved wrist's rotation.
            var native_twist: Node3D = nodes[prefix+"WristTwist_R"]
            var native_palm: Node3D = nodes[prefix+"Hand_R"]
            var stock_hand: Node3D = bones["Hand_"+side]
            var wrist_target: Basis = stock_hand.global_basis.orthonormalized() * _arm_basis(side)
            native_twist.basis = rest[prefix+"WristTwist_R"]
            native_palm.basis = rest[prefix+"Hand_R"]
            var q := (native_palm.global_basis.orthonormalized().inverse()*wrist_target).get_rotation_quaternion()
            var axial := Quaternion(0,0,q.z,q.w)
            if axial.length_squared() > 0.000001:
                native_twist.basis = (rest[prefix+"WristTwist_R"] as Basis)*Basis(axial.normalized())
            native_palm.basis = native_palm.get_parent_node_3d().global_basis.orthonormalized().inverse()*wrist_target
            wr05_wrist_active = true

## 肘を曲げ、肩の箱の寄せと上腕の外装をそれに合わせる
func _fold_elbow(side: String, flex: float, torso: String) -> void:
    var prefix: String = _source_side(side) + "__"
    var root: Node3D = nodes[prefix+"F1_Root"]
    var shoulder: Node3D = nodes[prefix+"Shoulder_R"]
    folds[side] = flex
    var proximal: Node3D = nodes[prefix+"Elbow_central_link_R"]
    var distal: Node3D = nodes[prefix+"Forearm_R"]
    var inset := _compact_socket_profile(torso).x
    var housing_shift := Vector3((1.0 if side == "R" else -1.0) * inset, 0.0, 0.0)
    shoulder.position = housing_shift
    # Translate just the proximal frame: compensate in its existing parent
    # basis so the entire elbow-to-weapon chain retains its pose and grip.
    var shift_in_elbow_parent := proximal.get_parent_node_3d().global_basis.inverse() \
        * (root.global_basis * housing_shift)
    var elbow_rest: Vector3 = native_elbow_rest[side]
    proximal.position = elbow_rest - shift_in_elbow_parent
    # Stretch the existing fixed upper-arm casing between its new
    # shoulder frame and the original elbow socket, to avoid an open
    # seam at the elbow. Mesh transforms only: no collider or bone scale.
    var housing := Basis.IDENTITY
    housing.z -= shift_in_elbow_parent / elbow_rest.z
    for piece_name in ["Upper_frame_1", "Upper_biceps_armor", "Upper_triceps_armor"]:
        var piece := nodes[prefix + piece_name] as MeshInstance3D
        var stock: Basis = rest[prefix + piece_name]
        piece.basis = housing * stock
    proximal.basis = (rest[prefix+"Elbow_central_link_R"] as Basis) * Basis(Vector3.RIGHT,deg_to_rad(-flex*F1_ELBOW[0]))
    distal.basis = (rest[prefix+"Forearm_R"] as Basis) * Basis(Vector3.RIGHT,deg_to_rad(-flex*F1_ELBOW[1]))

# ---- 刀の納刀(sera_katana_noto.gd)から、腕の形を直接決める ----
var folds := {"L": 0.0, "R": 0.0} # いまの肘の曲げ(度)

## 肩の軸の中心と、そこに据えた台の向き
func shoulder_mount(side: String) -> Transform3D:
    var root: Node3D = nodes[_source_side(side) + "__F1_Root"]
    return Transform3D(root.global_basis.orthonormalized(), root.global_position)

## 台から見た上腕の向き
func upper_turn(side: String) -> Basis:
    var prefix: String = _source_side(side) + "__"
    return (nodes[prefix+"Shoulder_R"] as Node3D).basis * (nodes[prefix+"ShoulderSwing_R"] as Node3D).basis * (nodes[prefix+"UpperArm_R"] as Node3D).basis

## 肩の中心から見た、前腕の付け根(上腕の座標)
func elbow_tip(side: String, flex: float) -> Vector3:
    var links := _arm_links(side)
    var first := deg_to_rad(flex * F1_ELBOW[0])
    return Vector3(0, -links.y * sin(first), -links.x - links.y * cos(first))

func steer(side: String, turn: Basis, flex: float) -> void:
    var prefix: String = _source_side(side) + "__"
    var angles := turn.orthonormalized().get_euler(EULER_ORDER_XYZ)
    (nodes[prefix+"Shoulder_R"] as Node3D).basis = Basis(Vector3.RIGHT, angles.x)
    (nodes[prefix+"ShoulderSwing_R"] as Node3D).basis = Basis(Vector3.UP, angles.y)
    (nodes[prefix+"UpperArm_R"] as Node3D).basis = Basis(Vector3.BACK, angles.z)
    _fold_elbow(side, flex, equipment.call("current_for", "torso"))

## 手首のねじりと曲げで、手を決めた向き(標準の手の座標、ワールド)へ向ける
func steer_hand(side: String, turn: Basis) -> void:
    var prefix: String = _source_side(side) + "__"
    var twist: Node3D = nodes[prefix+"WristTwist_R"]
    var palm: Node3D = nodes[prefix+"Hand_R"]
    var wanted := turn.orthonormalized() * _arm_basis(side)
    twist.basis = rest[prefix+"WristTwist_R"]
    palm.basis = rest[prefix+"Hand_R"]
    var q := (palm.global_basis.orthonormalized().inverse() * wanted).get_rotation_quaternion()
    var axial := Quaternion(0, 0, q.z, q.w)
    if axial.length_squared() > 0.000001:
        twist.basis = (rest[prefix+"WristTwist_R"] as Basis) * Basis(axial.normalized())
    palm.basis = palm.get_parent_node_3d().global_basis.orthonormalized().inverse() * wanted

# 片手剣の3段と、その戻り。手首は標準の腕の手の向きに合わせ、刃が同じ道を通るようにする。戻りの間に元の手首へ戻す。
var _sword_wrist_from := 0.0
var _sword_wrist_now := 0.0
var _sword_wrist_clip := ""

func _sword_wrist_weight(weapon: String) -> float:
    var clip := str(rig.get("current_clip"))
    var goal := 0.0
    if weapon not in STOCK_WRIST and ModularArmor.sword_motion_set(weapon) in ["A", "AMB"]:
        if clip in ["melee1", "Melee2", "Melee3"]:
            goal = 1.0
        elif clip.begins_with("ComboRecovery"):
            goal = 1.0 - smoothstep(0.0, 0.30, float(rig.get("clip_time")))
    if clip != _sword_wrist_clip:
        _sword_wrist_from = _sword_wrist_now
        _sword_wrist_clip = clip
    var mix := clampf(float(rig.get("blending_for")) / maxf(float(rig.get("blend_duration")), 0.00001), 0.0, 1.0)
    _sword_wrist_now = lerpf(_sword_wrist_from, goal, mix)
    return _sword_wrist_now

func _follow_sword_wrist(prefix: String, amount: float) -> void:
    var twist: Node3D = nodes[prefix + "WristTwist_R"]
    var palm: Node3D = nodes[prefix + "Hand_R"]
    var twist_from := twist.quaternion
    var palm_from := palm.quaternion
    var wanted: Basis = (bones["Hand_R"] as Node3D).global_basis.orthonormalized() * _arm_basis("R")
    twist.basis = rest[prefix + "WristTwist_R"]
    palm.basis = rest[prefix + "Hand_R"]
    var q := (palm.global_basis.orthonormalized().inverse() * wanted).get_rotation_quaternion()
    var axial := Quaternion(0, 0, q.z, q.w)
    if axial.length_squared() > 0.000001:
        twist.basis = (rest[prefix + "WristTwist_R"] as Basis) * Basis(axial.normalized())
    palm.basis = palm.get_parent_node_3d().global_basis.orthonormalized().inverse() * wanted
    if amount < 0.9999:
        twist.quaternion = twist_from.slerp(twist.quaternion, amount)
        palm.quaternion = palm_from.slerp(palm.quaternion, amount)

# 6機の細い胴では、肩を内へ寄せた後に、両手の武器を左手で握り直す。標準の左手が柄を握っている度合いを、寄せる前の骨から測る。
# 片手を離す場面では 0 になり、これまでどおり標準の腕の角度をそのまま写す。
var slim_torso := false
var shared_grip := 0.0
var great_grip := 0.0
var shared_blade: RefCounted

# share: 0以上なら、握る度合いを測らずにその値を使う(両手剣を振る間)。swing: 右手を標準の手の位置へ置く度合い
func note_shared_grip(slim: bool, share := -1.0, swing := 0.0) -> void:
    slim_torso = slim and valid
    shared_grip = 0.0
    great_grip = 0.0
    shared_blade = null
    if not slim_torso:
        return
    var twin: RefCounted = rig.get("twin_arms")
    if bool(rig.call("_claw_equipped")) and rig.get("claw_arms") == twin:
        if twin.call("style") not in twin.HELD or float(twin.call("offhand_grasp_weight")) <= 0.001 \
                or (twin.call("style") == "KATANA" and float(twin.call("_scalar", 168)) <= 0.5):
            return
        shared_blade = twin
    else:
        var weapon: String = equipment.call("current_for", "weapon_r")
        shared_blade = rig.get("greatsword")
        if not HandRules.swings_greatsword(weapon) or weapon in HandRules.HAMMERS or shared_blade == null or not is_instance_valid(shared_blade.get("sword")):
            return
    var right: Node3D = bones["Hand_R"]
    var left: Node3D = bones["Hand_L"]
    var palm: Vector3 = left.global_position + left.global_basis.orthonormalized() * _shared_palm()
    shared_grip = 1.0 - smoothstep(0.03, 0.18, (right.global_transform * _shared_point()).distance_to(palm)) if share < 0.0 else share
    great_grip = swing

# 左手が握る場所(右手の座標)と、左の手のひらの位置(左手の座標)
func _shared_point() -> Vector3:
    if shared_blade == rig.get("twin_arms"):
        return shared_blade.grip + (shared_blade.call("_seat") as Basis) * Vector3(0.0, 0.0, float(shared_blade.call("_scalar", 160)) - float(shared_blade.call("_scalar", 162)))
    return (shared_blade.get("sword") as Node3D).transform * (shared_blade.call("_grasp_sample", 12) as Vector3)

func _shared_palm() -> Vector3:
    if shared_blade == rig.get("twin_arms"):
        return shared_blade.get("left_grip")
    return (shared_blade.call("_grasp_sample", 6) as Vector3) + (shared_blade.get("left_grip") as Vector3) - GREAT_LEFT

func _fore_direction(stock_fore: Node3D, sign_x: float, adduction: float, correction: Basis) -> Vector3:
    var direction: Vector3 = stock_fore.global_basis.orthonormalized() * Vector3(sign_x, 0, 0)
    if adduction > 0.00001:
        var rig_orientation := rig.global_basis.orthonormalized()
        direction = rig_orientation * correction * rig_orientation.inverse() * direction
    return direction

func _elbow_flex(local_dir: Vector3) -> float:
    return clampf(rad_to_deg(atan2(-local_dir.y, -local_dir.z)), 0.0, 144.0)

func _arm_links(side: String) -> Vector3:
    var prefix: String = _source_side(side) + "__"
    return Vector3(absf((native_elbow_rest[side] as Vector3).z), absf((nodes[prefix + "Forearm_R"] as Node3D).position.z),
        absf((nodes[prefix + "WristTwist_R"] as Node3D).position.z)) * scale_percent

func folded_square(side: String) -> float:
    var reach := _wrist_tip(side, 144.0).length() + 0.002
    return reach * reach

# ひじの角度から、上腕の座標での手首の位置
func _wrist_tip(side: String, flex: float) -> Vector3:
    var links := _arm_links(side)
    var first := deg_to_rad(flex * F1_ELBOW[0])
    var second := deg_to_rad(flex)
    return Vector3(0, -links.y * sin(first) - links.z * sin(second), -links.x - links.y * cos(first) - links.z * cos(second))

# Fold and upper-arm orientation that bring one F1 wrist to its place on the
# hammer, with the elbow on the stock side. Rig space, authored link lengths.
func _reach_shaft(side: String, root: Vector3, stock_upper: Transform3D, mount: Basis, loose: Vector3 = Vector3.ZERO) -> Dictionary:
    var into: Transform3D = rig.global_transform.affine_inverse()
    var wrist: Node3D = bones["Hand_" + side]
    var goal := wrist.global_position
    var hammering: bool = str(equipment.call("current_for", "weapon_r")) in HandRules.HAMMERS
    var heavy := rig.get("hammer") as RefCounted
    if side == "R" and hammering and heavy != null:
        goal += (rig.get_node("Waist/Torso/Chest") as Node3D).global_basis.orthonormalized() * (heavy.get("short_by") as Vector3)
    var slide := Vector3.ZERO
    if side == "L" and (not hammering or (heavy != null and is_instance_valid(heavy.get("sword")))):
        var lead: Node3D = nodes[_source_side("R") + "__Hand_R"]
        var held := Transform3D(lead.global_basis.orthonormalized() * _arm_basis("R").inverse(), lead.global_position)
        if hammering:
            var shaft: Transform3D = held * (heavy.get("sword") as Node3D).transform
            goal = shaft * (heavy.call("_grasp_sample", 12) as Vector3) \
                - wrist.global_basis.orthonormalized() * (heavy.get("left_grip") as Vector3)
            if slim_torso:
                slide = into.basis.orthonormalized() * shaft.basis.z.normalized()
        else:
            goal = held * _shared_point() - wrist.global_basis.orthonormalized() * _shared_palm()
    var span: Vector3 = into * goal - root
    if loose != Vector3.ZERO:
        span = loose.lerp(span, shared_grip)
    if slide != Vector3.ZERO:
        var along := span.dot(slide)
        var spare := folded_square(side) - span.length_squared()
        var goal_slide := 0.0
        slide_way_next = 0.0
        if spare > 0.0:
            # 余り始めた時に近かったほうへ滑らせ、余っている間は向きを変えない
            slide_way_next = slide_way if slide_way != 0.0 else (1.0 if along > 0.06 else -1.0)
            goal_slide = clampf(slide_way_next * sqrt(along * along + spare) - along, -0.32, 0.32)
        # 手は柄の上を動く。1回に動く量を抑えて、向きが変わる所や余りが無くなる所で飛ばないようにする
        slide_next = move_toward(slide_now, goal_slide, 0.045)
        span += slide * slide_next
    var low := 2.0 # never fully straight: the fold keeps its side
    var high := 144.0
    var tip := Vector3.ZERO
    for i in 14:
        var middle := (low + high) * 0.5
        tip = _wrist_tip(side, middle)
        if tip.length_squared() > span.length_squared():
            low = middle
        else:
            high = middle
    var line := span.normalized()
    var stock_elbow: Vector3 = into * (bones["Forearm_" + side] as Node3D).global_position
    var pole := (stock_elbow - root).slide(line) + stock_upper.basis.z.normalized().slide(line) * 0.06
    var fold := Vector3(0, 0, -_arm_links(side).x).slide(tip.normalized())
    if line.is_zero_approx() or pole.length_squared() < 0.0000001 or fold.length_squared() < 0.0000001:
        return {}
    pole = pole.normalized()
    fold = fold.normalized()
    var from := Basis(tip.normalized(), fold, tip.normalized().cross(fold))
    return {"basis": mount.inverse() * Basis(line, pole, line.cross(pole)) * from.transposed(), "flex": (low + high) * 0.5}

# The measured F1 joint line and both load-bearing endpoints stay fixed.
# Borrow the actual R07 Fit arm adapter's stock plate and concentric hub
# stack, not its longer shoulder cover (outside the F1 clearance envelope).
func _make_shared_torso_seat(side: String) -> void:
    var parts := R07Fit.make_compact_shoulder_parts(side)
    if parts.size() != 4:
        for piece: MeshInstance3D in parts.values():
            piece.free()
        return
    var holder := Node3D.new()
    holder.name = "F1_TorsoSeat_" + side
    (plugs[side] as Node3D).add_child(holder)
    var hub_bounds: AABB = (parts["Hub"] as MeshInstance3D).get_aabb()
    for key in ["Pad", "Hub", "HubRing", "HubCap"]:
        var piece: MeshInstance3D = parts[key]
        if key != "Pad":
            hub_bounds = hub_bounds.merge(piece.get_aabb())
        holder.add_child(piece)
        R07Fit.shade_adapter_piece(piece)
    seat_bridges[side] = holder
    seat_dimensions[side] = {
        "parts": parts,
        "pad": (parts["Pad"] as MeshInstance3D).get_aabb(),
        "hub": hub_bounds,
    }


func _fit_shared_torso_seat(side: String, frame: Basis, inside: Vector3,
        length: float, radius_scale: float, fit: Vector2) -> void:
    var spec: Dictionary = seat_dimensions[side]
    var parts: Dictionary = spec["parts"]
    var pad_bounds: AABB = spec["pad"]
    var hub_bounds: AABB = spec["hub"]
    var axis := frame.x if side == "R" else -frame.x
    var hub_depth := minf(0.031 * radius_scale, 0.40 * length)
    # The plate runs into the hub as on R07; the outermost cap nests into the
    # existing F1 socket. Scale the whole hub stack together, preserving
    # the authored ring seams/relative positions and the shared stock paint.
    var inset := radius_scale * fit.x
    var pad_depth := length - hub_depth * fit.y + inset
    var pad_basis := frame * Basis.from_scale(Vector3(
        pad_depth / pad_bounds.size.x, 0.043 * radius_scale / pad_bounds.size.y,
        0.046 * radius_scale / pad_bounds.size.z))
    var hub_basis := frame * Basis.from_scale(Vector3(
        hub_depth / hub_bounds.size.x, 0.077 * radius_scale / hub_bounds.size.y,
        0.073 * radius_scale / hub_bounds.size.z))
    (parts["Pad"] as MeshInstance3D).global_transform = Transform3D(pad_basis,
        inside + axis * (0.5 * pad_depth - inset) - pad_basis * pad_bounds.get_center())
    var hub_transform := Transform3D(hub_basis,
        inside + axis * (length - 0.14 * hub_depth) - hub_basis * hub_bounds.get_center())
    for key in ["Hub", "HubRing", "HubCap"]:
        (parts[key] as MeshInstance3D).global_transform = hub_transform


func _compact_socket_profile(torso: String) -> Vector2:
    if equipment.get("preview_attachment_owners") is Dictionary \
            or bool(rig.get_meta("sera_screening_only", false)):
        return Vector2.ZERO
    return F1_COMPACT_SOCKET_REACH.get(torso, Vector2.ZERO)


# Shift the fixed receiver with the actual F1 shoulder housing and shorten the
# R07 seat to its new face. Preserve the metal overlap on both ends.
func _extend_compact_socket(side: String, profile: Vector2) -> Vector3:
    var sign_x := 1.0 if side == "R" else -1.0
    var plug := plugs[side] as Node3D
    if applied_socket_reach.get(side, Vector2(-1, -1)) != profile:
        var prefix := _source_side(side) + "__"
        var sleeve_name := prefix + "Shoulder_socket_10"
        var ring_name := prefix + "Shoulder_socket_lip"
        var sleeve := nodes[sleeve_name] as MeshInstance3D
        var ring := nodes[ring_name] as MeshInstance3D
        var sleeve_base: Transform3D = native_socket_rest[sleeve_name]
        var ring_base: Transform3D = native_socket_rest[ring_name]
        var bounds := sleeve.get_aabb()
        var rear_edge := bounds.position.x if side == "R" else bounds.end.x
        var wide := 1.0 + profile.y / maxf(bounds.size.x, 0.001)
        sleeve.transform = sleeve_base * Transform3D(
            Basis.from_scale(Vector3(wide, 1.0, 1.0)),
            Vector3(rear_edge * (1.0 - wide) + sign_x * profile.x, 0.0, 0.0))
        ring.transform = ring_base.translated_local(Vector3(sign_x * (profile.x + profile.y), 0.0, 0.0))
        applied_socket_reach[side] = profile
    return plug.to_global(Vector3(sign_x * (profile.x + profile.y), 0.0, 0.0))


func update_torso_seat(torso: String, active: bool) -> void:
    if not valid:
        return
    var enabled := active and STOCK_F1_SEAT.has(torso) \
        and not equipment.get("preview_attachment_owners") is Dictionary
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    for side in ["R", "L"]:
        var prefix := _source_side(side) + "__"
        var lip := nodes[prefix + "Shoulder_socket_lip"] as MeshInstance3D
        var has_part := enabled and is_instance_valid(chest) and lip.visible
        var reach := _compact_socket_profile(torso) if has_part else Vector2.ZERO
        var coupling_origin := _extend_compact_socket(side, reach)
        if not seat_bridges.has(side):
            if not has_part:
                continue
            _make_shared_torso_seat(side)
            if not seat_bridges.has(side):
                continue
        var bridge := seat_bridges[side] as Node3D
        bridge.visible = has_part
        if not has_part:
            continue
        var seat: Vector3 = STOCK_F1_SEAT[torso]
        if side == "L":
            seat.x = -seat.x
        var inside := chest.to_global(seat)
        var extension := coupling_origin - inside
        var length := extension.length()
        if length < 0.009:
            bridge.hide()
            continue
        var x := extension / length if side == "R" else -extension / length
        var z := x.cross(chest.global_basis.y).normalized()
        var y := z.cross(x)
        var scale := chest.global_basis.x.length()
        _fit_shared_torso_seat(side, Basis(x, y, z), inside, length, scale,
            R07_PAD_FIT.get(torso, Vector2(0.0, 0.38)))


func pose_wr05_digits(heavy: RefCounted) -> void:
    if not valid:
        return
    for side in ["R","L"]:
        var prefix: String = _source_side(side)+"__"
        var digits := ["Index","Middle","Ring","Little"]
        var joints := ["MCP","PIP","DIP"]
        for d in range(4):
            var previous := 0.0
            for j in range(3):
                var key: String = prefix+"Finger_%s_%s_R" % [digits[d],joints[j]]
                var pivot: Node3D = nodes.get(key)
                var angle: float = heavy.call("finger_delta_angle",side,d*3+j)
                if pivot != null and rest.has(key):
                    pivot.basis = (rest[key] as Basis)*Basis(Vector3.UP,clampf(wrapf(angle-previous,-PI,PI),-.7,.7))
                previous = angle
        var thumb_joints := ["Thumb_CMC_R","Thumb_MCP_R","Thumb_IP_R"]
        var previous := 0.0
        for j in range(3):
            var key: String = prefix+thumb_joints[j]
            var pivot: Node3D = nodes.get(key)
            var angle: float = heavy.call("finger_delta_angle",side,12+j)
            if pivot != null and rest.has(key):
                pivot.basis = (rest[key] as Basis)*Basis(Vector3.BACK if j==0 else Vector3.UP,clampf(wrapf(angle-previous,-PI,PI),-.65,.65))
            previous=angle
    wr05_digits_active = true

func clear_wr05_digits() -> void:
    if not wr05_digits_active:
        return
    for key in nodes:
        if ("__Finger_" in key or "__Thumb_" in key) and rest.has(key):
            (nodes[key] as Node3D).basis = rest[key]
    wr05_digits_active = false
