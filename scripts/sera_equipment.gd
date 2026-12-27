extends RefCounted
const PrototypeCatalog = preload("res://scripts/sera_prototype_catalog.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")
const EquipmentSurfaceStyle = preload("res://scripts/sera_fullbody_material_preview.gd")
const NeonArmor = preload("res://scripts/sera_neon_armor.gd")
# Collar-centre seating calibrated against the actual NEXUS head/torso
# combinations (2026-12-14). Keep a single source for both render paths.
const IRIS_SEAT_Y := {
    "A": -0.023, "B": -0.023, "C": -0.011,
    "WHT": -0.087, "D02": -0.087, "ARIA": -0.095, "VSP": -0.112, "TIN": -0.062, "PAK": -0.070, "KRG": -0.070, "AST": -0.070, "IVR": -0.070, "RBA": -0.07, "RBC": -0.07, "RBD": -0.07, "RBG": -0.07, "RBH": -0.07, "LPS": -0.07, "RAI": -0.07, "TAR": -0.07, "FUJ": -0.07, "HKG": -0.07, "SUI": -0.07, "GAI": -0.07, "KAM": -0.07, "BEN": -0.07, "BAN": -0.07, "MAK": -0.07, "MAR": -0.07, "TWN": -0.07, "DME": -0.07, "SOH": -0.07, "S13": -0.065, "RNG": -0.07, "MNO": -0.07, "SPK": -0.07, "TAL": -0.07, "BLD": -0.07, "WHL": -0.07, "HWK": -0.070, "DOM": -0.070, "RIN": -0.070, "VAL": -0.070, "OBS": -0.070, "SND": -0.070, "SWF": -0.070,
}
# IRIS has no separate Neck mesh. The centre of its flat bottom face is
# authoring-space (0,-0.2,3.4), transformed by the existing 0.66 fit.
const IRIS_BASE_IN_HEAD := Vector3(0.0, -0.032370, 0.102960)
# That contact point relative to Neck in the measured NEXUS chest frame:
# legacy Head bind 0.130m, exhibit Neck -26deg / Head +25deg about X.
const IRIS_REFERENCE_FROM_NECK := Vector3(0.0, 0.086275052, 0.046521002)
var combat_neck_fit_enabled := false
var combat_iris_seat_valid := false
var combat_iris_seat_in_chest := Vector3.ZERO
## Seven interchangeable Blockbench equipment slots driven by the existing animated A rig.
## The authored model stays in one .bbmodel: first character root=A, next=B/C/etc.
const LIVE_SOURCE: String = "res://models/core/Equipment.bbmodel"
const EMBEDDED_SOURCE = preload("res://assets/sera_equipment_data.gd")
# Author-normalized standard legs use a dedicated source, not the C head's root index.
const LOWER_BODY_D_SOURCE: String = "res://models/storage/LowerBody_D.bbmodel"
const LOWER_BODY_D_EMBEDDED = preload("res://assets/sera_lower_body_d_data.gd")
const GRAVE_HEAD = preload("res://scripts/sera_grave_head.gd")
const F1Arms = preload("res://tools/equipment_intake/f1_candidate_preview.gd")
const F1_SIZE: float = 1.20
const R24Motion = preload("res://tools/equipment_intake/r24_candidate_preview.gd")
const AttachmentFit = preload("res://scripts/sera_attachment_fit.gd")
const AttachmentRuntime = preload("res://scripts/sera_attachment_runtime.gd")
const NeckCap = preload("res://scripts/sera_neck_cap.gd")
const SplitJoints = preload("res://scripts/sera_split_joints.gd")
const PartTuning = preload("res://scripts/sera_part_tuning.gd")
const StrikeAim = preload("res://scripts/sera_strike_aim.gd")
var attachment_runtime := AttachmentRuntime.new()
var modular_shield: Node3D
var preview_attachment_owners: Variant = null
const HandThumbPose = preload("res://scripts/sera_hand_thumb_pose.gd")
var hand_thumb_pose := HandThumbPose.new()
const WR05Fingers = preload("res://scripts/sera_wr05_fingers.gd")
var wr05_fingers := WR05Fingers.new()
var preview_arm_adapter: RefCounted = null
const HEAD_C_SOURCE: String = "res://models/storage/Head_C.bbmodel"
const HEAD_C_EMBEDDED = preload("res://assets/sera_head_c_data.gd")
# Authored independent camera-eye head. Exported APKs use its embedded 16px atlas.
const CAMERA_EYE_HEAD_SOURCE: String = "res://models/storage/カメラアイ頭部.bbmodel"
const CAMERA_EYE_HEAD_EMBEDDED = preload("res://assets/sera_camera_eye_head_data.gd")
# Uniform fit of the author's complete shell and lens to the standard head joint.
# Keep the six mesh shapes and their spatial relationships unchanged.
const CAMERA_EYE_HEAD_SCALE: float = 0.66
const CAMERA_EYE_AUTHOR_CENTER: Vector3 = Vector3(0.0, 5.1, 1.0)
const CAMERA_EYE_TARGET_CENTER: Vector3 = Vector3(0.0, 28.0, 0.0)
const BST_MODEL_PATH: String = "res://tools/equipment_intake/bst_s01_r03.glb"
const BST_SIZE_PERCENT: float = 172.0
const BST_OFFSET_MM := Vector3(0, 156, 68)
const BACK_THRUSTER_FX = preload("res://scripts/back_thruster_fx.gd")
const INTEGRATED_THRUSTER_FX = preload("res://scripts/sera_integrated_thrusters.gd")
var integrated_thrusters := INTEGRATED_THRUSTER_FX.new()
const S13Stabilizer = preload("res://scripts/sera_s13_stabilizer.gd")
var s13_stabilizer := S13Stabilizer.new()
const KrgPack = preload("res://scripts/sera_krg_pack.gd")
var krg_pack := KrgPack.new()
const AstPack = preload("res://scripts/sera_ast_pack.gd")
var ast_pack := AstPack.new()
var ast_reach := preload("res://scripts/sera_ast_reach.gd").new()
var ast_wrist := preload("res://scripts/sera_ast_wrist.gd").new()

const SAVE_PATH: String = "user://sera_equipment.cfg"
const SLOTS = ["head", "torso", "legs", "arms", "booster", "weapon_r", "weapon_l"]
# v291: weapon occupation is a SHARED rule for both hands. A future
# left-hand two-handed set disables RIGHT WEAPON in exactly the same way.
# Add any new two-handed weapon IDs here; no UI-specific Katana branching.
const TWO_HANDED_WEAPON_LABELS: Dictionary = HandRules.TWO_HANDED
const MODEL_UNIT: float = 0.065
# Training's visible grid is at -0.038 with 0.009 thickness: top = -0.0335.
# This is visual only; the logical Player still moves on its Y=0 XZ plane.
const TRAINING_VISIBLE_FLOOR_Y: float = -0.0335
# B has a red palette tint; all other sets retain their authored colors.
const B_SET_TINT: Color = Color(1.0, 0.18, 0.18, 1.0)

var rig: Node3D
var available: Dictionary = {}  # set letter -> slot -> Array[MeshInstance3D]
var selected: Dictionary = {}
# T03 uses the same native controller as Equipment Intake.
# The saved selection remains the ordinary torso/C key.
var r24_motion: R24Motion
# 二重関節・多段腹部への総角度の配分。
var split_joints := SplitJoints.new()
## パーツごとの動きの調整。split_joints の内側に足すので、外す時は split_joints の後。
var part_tuning := PartTuning.new()
var strike_aim := StrikeAim.new()
var r24_motion_active: bool = false
var r24_size: float = 105.0
var r24_neck: float = 120.0
var r24_shoulder_mm := Vector3(100, 0, -44)
var r24_waist_mm := Vector3(0, 4, 34)
var r24_attachment_offsets: Dictionary = AttachmentFit.registered_local("torso", "C")
# Katanas are right-weapon sets K, KTA and KTB: sheath left, exposed blade right.
var katana_saya_meshes: Array[MeshInstance3D] = []
# Only the two meshes UNDER Katana_r_saya depict a blade in the sheath.
# Katana_l/l2/l3 are the persistent physical forearm-mounted scabbard.
var katana_sheathed_blade_meshes: Array[MeshInstance3D] = []
var katana_drawn_meshes: Array[MeshInstance3D] = []
# Both selectable booster sets have their own two nozzle effects.
var back_thruster_effects: Dictionary = {}
var bst_anchor: Node3D
var bst_mount_position: Vector3 = Vector3.ZERO
# Per-set bind-pose feet. The base reference is measured once with no motion
# to avoid raising/lowering the body at each step (which would erase the gait).
var foot_meshes: Dictionary = {}
# Cached true mesh vertices avoid AABB-only false soles for rotated shoes.
var foot_vertex_cache: Dictionary = {}
# Cache original mesh-local positions for contact-only RUN foot placement.
var contact_foot_bind_positions: Dictionary = {}
var bind_sole_heights: Dictionary = {}
# Bind soles of the Standard A/WHT/ARIA shoes, relative to each ankle pivot.
# All three have horizontal bind soles; a flat shoe's minimum Y is invariant
# under heading, so no per-frame mesh scan is needed to predict its height.
var flat_sole_offsets: Dictionary = {}
var standard_sole_y: float = 0.0
var rig_original_y: float = 0.0
var grounding_height_offset: float = 0.0
# Nexus is a camera-fitted exhibition: changing rig.position breaks the preview.
var grounding_enabled: bool = true
var _quad_equipment_initialized := false
# The authored rig-local joint transforms, copied before the first foot pass.
const QUAD_LEG_AXIS_PATHS := {
    "L": ["Waist", "Waist/Thigh_L", "Waist/Thigh_L/LowerLeg_L",
        "Waist/Thigh_L/LowerLeg_L/Foot_L"],
    "R": ["Waist", "Waist/Thigh_R", "Waist/Thigh_R/LowerLeg_R",
        "Waist/Thigh_R/LowerLeg_R/Foot_R"],
}
var _quad_neutral_leg_axes: Dictionary = {}
# Bird C alone keeps a smoothed, persistent visual root offset instead of
# resetting its soles to bind height and teleporting a shoe once per stride.
const BIRD_GROUND_FOLLOW_SECONDS: float = 0.10
# v227/v228: Only heavy B/D SLIDE receives render-only two-bone leg IK.
# B and D's shoe bottoms are planar and lie parallel to the foot's local XZ.
const SLIDE_IK_REACH_MARGIN: float = 0.003
# A slight crouch adds knee flexion before dynamically solving foot contact.
const SLIDE_IK_BASE_HIP_DROP: float = 0.07
const SLIDE_IK_MAX_HIP_DROP: float = 0.30
const SLIDE_IK_MIN_CHAIN_LENGTH: float = 0.04
var bird_grounding_render_y: float = 0.0
# A RUN contact samples true mesh vertices once per audible touchdown.
# Retain its visual-root height until the next contact instead of shifting
# an isolated shoe for one frame or resampling the floor throughout RUN.
var run_contact_visual_y: float = NAN
var slide_leg_chains: Dictionary = {}

## The film's scrap blade is registered as set A. Only the fixed opening rig
## may still select it; the retired blade never returns to regular equipment.
var opening_scrap_hands: bool = false

func setup(target_rig: Node3D, fixed_opening_look: bool = false) -> void:
    rig = target_rig
    opening_scrap_hands = fixed_opening_look
    combat_neck_fit_enabled = bool(rig.get_meta("sera_combat_neck_fit", false))
    rig_original_y = rig.position.y
    grounding_enabled = not bool(rig.get_meta("sera_static_equipment_display", false))
    for slot in SLOTS:
        selected[slot] = PrototypeCatalog.default_rig_set(slot)
        if fixed_opening_look and slot in ["torso", "arms", "legs", "weapon_r", "weapon_l"]:
            # The fixed D02 shot/battle rig starts from the original
            # skeleton, then selects its authored parts through select_part.
            selected[slot] = "A"
    _collect_original_meshes(rig)
    var data: Dictionary = _read_model()
    # Dynamic calls isolate optional installer failures from subsequent slots.
    call("_install_alternative_sets", data)
    for stage in ["_install_camera_eye_head", "_install_grave_head",
            "_install_r24_torso", "_install_f1_arms"]:
        if stage == "_install_grave_head" and rig.has_meta("sera_quad_restore_request") and (
                not request_uses_grave_head(rig.get_meta("sera_quad_restore_request") as Dictionary)):
            continue
        call(stage)
    call("_install_bst_booster")
    call("_install_standard_lower_body_d")
    call("_install_modular_armor")
    # If an optional GLB is unavailable, prefer another installed real part.
    # Do not resurrect retired visual placeholders.
    var fallback_slots: Array = ["head", "booster"] if fixed_opening_look else (
        ["head", "booster", "torso", "arms", "legs"])
    for slot in fallback_slots:
        var choices := options_for(slot)
        if slot == "booster":
            # C changes STEP speed to 4x. Never substitute it automatically.
            choices.erase("C")
            choices.erase("D02") # B07 is never an inventory fallback.
        elif not fixed_opening_look and PrototypeCatalog.WHITE_BODY_SLOTS.has(slot):
            # Do not substitute a damaged limb or a weapon arm automatically.
            choices.erase("D02")
            choices.erase("VSP")
        if not choices.is_empty() and not choices.has(selected[slot]):
            selected[slot] = choices[0]
    ModularArmor.install_hand_parts(rig.get("sword_bone") as Node3D, modular_shield, _add_mesh)
    rig.call("install_heavy_sword", _add_mesh)
    if rig.has_meta("sera_quad_restore_request"):
        _capture_quad_neutral_leg_axes()
    call("_cache_bind_foot_geometry")
    call("_cache_slide_leg_chains")
    if not fixed_opening_look:
        # The sole cache temporarily fits each option then restores the
        # original A bind. A saved WHT-to-WHT selection cannot seat the
        # installed default, so apply its bind explicitly before loading.
        for slot in PrototypeCatalog.WHITE_BODY_SLOTS:
            var set_id := current_for(slot)
            if ModularArmor.is_modular(set_id) and options_for(slot).has(set_id):
                rig.call("apply_armor_bind", slot, true, set_id)
        if _uses_modular_shoulder_mount():
            rig.call("apply_modular_shoulder_bind", true, current_for("arms"))
            ModularArmor.set_shoulder_mesh_centers(available, true)
        _fit_stock_booster_size(ModularArmor.is_modular(current_for("torso")))
    if not bool(rig.get_meta("sera_screening_only", false)):
        call("_restore_saved")
    # Restore temporary fits (including R07's lift) before binding the
    # playable head and applying its combat-specific collar fit.
    if combat_neck_fit_enabled:
        attachment_runtime.restore()
        var head_set := current_for("head")
        rig.call("apply_armor_bind", "head", ModularArmor.is_modular(head_set), head_set)
    call("_apply_part_visibility")
    if combat_neck_fit_enabled or not fixed_opening_look:
        refresh_r24_motion()
    if not bool(rig.get_meta("sera_screening_only", false)):
        integrated_thrusters.refresh(rig, available, selected)
    call("_apply_legs_grounding", current_for("legs"))
    _quad_equipment_initialized = rig.has_meta("sera_quad_restore_request")
    for slot in SLOTS:
        print("SERA equipment ", slot, ": ", options_for(slot))


func _install_f1_arms() -> void:
    var controller := F1Arms.new()
    controller.scale_percent = F1_SIZE
    controller.setup(rig, self)
    if not controller.valid:
        push_warning("SERA A03: native arm source unavailable")

func get_f1_arm_controller() -> RefCounted:
    return preview_arm_adapter

func get_r24_motion_controller() -> R24Motion:
    if r24_motion == null:
        r24_motion = R24Motion.new()
        if not r24_motion.setup(rig):
            r24_motion.restore()
            push_warning("SERA T03: articulation model unavailable")
    return r24_motion

func _install_r24_torso() -> void:
    var controller := get_r24_motion_controller()
    if not controller.valid:
        return
    for raw in controller.meshes:
        var piece := raw as MeshInstance3D
        if piece == null or piece.mesh == null:
            continue
        piece.set_meta("sera_equipment_set", "C")
        piece.set_meta("sera_paint_region_id", String(controller.model.get_path_to(piece)))
        piece.set_meta("sera_r24_torso", true)
        piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _add_mesh("C", "torso", piece)

# Nonpersistent preview fit override. The real selection is C in both paths.
func set_r24_motion_candidate(enabled: bool, size_pct: float = 105.0,
        depth_pct: float = 120.0, shoulder_mm: Vector3 = Vector3(100, 0, -44),
        waist_mm: Vector3 = Vector3(0, 4, 34), attachment_offsets: Variant = null) -> bool:
    if enabled and not select_part("torso", "C", false):
        return false
    if not enabled:
        return select_part("torso", PrototypeCatalog.default_rig_set("torso"), false)
    r24_size = size_pct
    r24_neck = depth_pct
    r24_shoulder_mm = shoulder_mm
    r24_waist_mm = waist_mm
    if attachment_offsets is Dictionary:
        r24_attachment_offsets = attachment_offsets.duplicate(true)
    refresh_r24_motion()
    return true

func restore_r24_pose_offsets() -> void:
    split_joints.restore()
    strike_aim.restore()
    part_tuning.restore()
    combat_iris_seat_valid = false
    attachment_runtime.restore()
    if preview_arm_adapter != null:
        preview_arm_adapter.call("restore_weapon_mounts")
    if r24_motion_active:
        r24_motion.restore_pose_offsets()

func r24_source_position(bone: Node3D) -> Vector3:
    if r24_motion_active and r24_motion.original_bone_positions.has(str(bone.name)):
        return r24_motion.source_position(bone)
    if preview_arm_adapter != null and (preview_arm_adapter.get("weapon_mount_originals") as Dictionary).has(bone):
        var source: Transform3D = preview_arm_adapter.call("source_transform",bone)
        return source.origin
    if attachment_runtime.originals.has(bone):
        return attachment_runtime.source_position(bone)
    return split_joints.source(bone).origin

func attachment_source_rotation(bone: Node3D) -> Quaternion:
    if preview_arm_adapter != null and (preview_arm_adapter.get("weapon_mount_originals") as Dictionary).has(bone):
        var source: Transform3D = preview_arm_adapter.call("source_transform",bone)
        return source.basis.orthonormalized().get_rotation_quaternion()
    return split_joints.source(bone).basis.get_rotation_quaternion()

func attachment_source_scale(bone: Node3D) -> Vector3:
    if preview_arm_adapter != null and (preview_arm_adapter.get("weapon_mount_originals") as Dictionary).has(bone):
        var source: Transform3D = preview_arm_adapter.call("source_transform",bone)
        return source.basis.get_scale()
    return bone.scale

func capture_preview_attachment_geometry(selection: Dictionary) -> void:
    attachment_runtime.capture_geometry(rig,self,selection)

func clear_preview_attachment_geometry() -> void:
    attachment_runtime.geometry_bindings.clear()

# Nonpersistent authoring override; the registered game profile is never mutated.
func set_r24_preview_attachment_offsets(values: Dictionary) -> void:
    if r24_motion_active:
        r24_attachment_offsets = values.duplicate(true)
        refresh_r24_motion()

# T03/A03 already share the R02 physical mating planes. Legacy AP offsets
# fit ordinary arms or torsos and must not separate this matched pair.
func _use_r24_f1_mating_faces() -> bool:
    if not r24_motion_active or current_for("arms") != "C" or preview_arm_adapter == null:
        return false
    if preview_attachment_owners is Dictionary or r24_shoulder_mm != Vector3(100, 0, -44):
        return false
    if r24_attachment_offsets != AttachmentFit.registered_local("torso", "C"):
        return false
    var arm_connector: RefCounted = preview_arm_adapter.get("common_connector")
    return r24_motion.common_connector.active and arm_connector != null and bool(arm_connector.get("active"))

# 三面図の6機の腕は、肩の内側が輪と同じ大きさの円盤。標準の腕に合わせた寄せは使わず、輪へまっすぐ差し込む。
# 前からある腕のうち、標準の腕の寄せでは輪に届かないもの(R24_SEAT)も、同じように輪へ合わせる。
func _use_r24_six_arms() -> bool:
    return r24_motion_active and (ModularArmor.MechSix.has(current_for("arms")) or R24_SEAT.has(current_for("arms"))) and not preview_attachment_owners is Dictionary \
        and r24_shoulder_mm == Vector3(100, 0, -44) and r24_attachment_offsets == AttachmentFit.registered_local("torso", "C")

func get_r24_shoulder_frame(key: String) -> Transform3D:
    return r24_motion.shoulder_frame(key, Vector3.ZERO if _use_r24_f1_mating_faces() or _use_r24_six_arms() else r24_shoulder_mm)

func get_r24_shoulder_rotation(key: String) -> Basis:
    return r24_motion.shoulder_rotation(key) if r24_motion_active else Basis.IDENTITY

## F1の胴は、体のひねりにつれて肩の受けが動く。胴と胸の向きを並べて渡すと、肩を上げ下げしていない時の
## 両肩の部品の位置を、いまの位置からの差で、肩の受けの向きと一緒に返す(胸の座標)。終わったら元の姿勢へ戻す
func r24_shoulder_sway(poses: Array) -> Array:
    var seated := _use_r24_f1_mating_faces() or _use_r24_six_arms()
    var offsets := r24_attachment_offsets.duplicate()
    if seated:
        offsets.erase("arms_l")
        offsets.erase("arms_r")
    var nodes: Dictionary = r24_motion.nodes
    var kept := {}
    for name: String in ["Torso", "Chest", "Neck", "Shoulder_L", "Shoulder_R"]:
        kept[name] = (nodes[name] as Node3D).transform
    var origins: Dictionary = r24_motion.original_bone_positions.duplicate()
    var joints := ["Torso", "Chest", "Shoulder_L", "Shoulder_R"]
    var now: Array = joints.map(func(name: String) -> Quaternion: return (nodes[name] as Node3D).quaternion)
    var level := ["Shoulder_L", "Shoulder_R"].map(func(name: String) -> Quaternion: return Basis(r24_motion.rest[name]).get_rotation_quaternion())
    var out := []
    for pose: Array in [now] + poses.map(func(turn: Array) -> Array: return turn + level) + [now]:
        for i in joints.size():
            (nodes[joints[i]] as Node3D).quaternion = pose[i]
        r24_motion.apply_fit(r24_size, r24_neck, true, Vector3.ZERO if seated else r24_shoulder_mm, r24_waist_mm, offsets)
        var chest := (rig.global_basis.inverse() * (nodes["Chest"] as Node3D).global_basis).orthonormalized().inverse()
        out.append([(nodes["Shoulder_L"] as Node3D).position, (nodes["Shoulder_R"] as Node3D).position,
            chest * get_r24_shoulder_rotation("arms_l"), chest * get_r24_shoulder_rotation("arms_r")])
    for name: String in kept:
        (nodes[name] as Node3D).transform = kept[name]
    r24_motion.original_bone_positions = origins
    return out.slice(1, -1).map(func(at: Array) -> Array: return [at[0] - out[0][0], at[1] - out[0][1], at[2], at[3]])

func preview_arm_plug(key: String) -> Node3D:
    if current_for("arms") != "C" or preview_arm_adapter == null:
        return null
    return preview_arm_adapter.call("plug_for",key) as Node3D

# Shared runtime and authoring path. Overrides are instance-local and never saved.
func set_preview_attachment_owners(values: Variant) -> void:
    attachment_runtime.restore()
    preview_attachment_owners = values.duplicate(true) if values is Dictionary else null
    if r24_motion_active:
        r24_attachment_offsets = preview_attachment_owners.get("torso",{}) if preview_attachment_owners is Dictionary else AttachmentFit.registered_local("torso","C")
    refresh_r24_motion()

func attachment_frames() -> Dictionary:
    return attachment_runtime.frames

# The locomotion contact solver measures the unmounted pose. Apply only the
# final AP-induced vertical displacement to its visual height, never to the
# CharacterBody3D, the collision shape or the cached contact height.
# Called once after the final fit in the gameplay frame; the next frame
# restores its normal grounding baseline before solving contacts again.
func preserve_attachment_grounding() -> void:
    if not grounding_enabled or not is_instance_valid(rig):
        return
    var wearer := rig.get_parent_node_3d()
    if wearer == null or absf(wearer.global_position.y) > 0.05:
        return
    rig.position.y -= (rig.transform.basis * attachment_runtime.leg_shift).y

# Clearance articulation is owned by the NEON hair links only. The mount,
# first link, head/neck and equipment sockets retain their authored transforms.
var _neon_hair_relief_deg := 0.0
var _neon_hair_yaw_deg := 0.0
var _neon_hair_fold: Node3D
var _neon_hair_tip: Node3D

func update_neon_hair_clearance(delta: float) -> void:
    if current_for("head") != NeonArmor.SET or not r24_motion_active:
        if not is_zero_approx(_neon_hair_relief_deg):
            _neon_hair_relief_deg = 0.0
            _neon_hair_yaw_deg = 0.0
            if is_instance_valid(_neon_hair_fold):
                _neon_hair_fold.rotation = Vector3.ZERO
            if is_instance_valid(_neon_hair_tip):
                _neon_hair_tip.rotation.x = 0.0
        return
    if not is_instance_valid(_neon_hair_tip):
        _neon_hair_fold = rig.get_node_or_null(
            "Waist/Torso/Chest/Neck/Head/NEON_Hair_mount/NEON_Hair_C1/NEON_Hair_C2") as Node3D
        if not is_instance_valid(_neon_hair_fold):
            return
        _neon_hair_tip = _neon_hair_fold.get_node_or_null("NEON_Hair_C3") as Node3D
        if not is_instance_valid(_neon_hair_tip):
            return
    # Small neutral clearance, then articulate the existing two joints
    # before the shoulders close in. Release more slowly than the retreat.
    var clip := str(rig.get("current_clip"))
    var target: float = 17.0
    var yaw_target: float = 0.0
    var f1 := current_for("arms") == "C"
    if bool(rig.get("guard_playback")):
        target = 46.0 if f1 else 44.0
        yaw_target = -15.0 if f1 else 0.0
    elif clip.begins_with("run_") or clip.begins_with("Run"):
        target = 68.0 if f1 else 56.0
    elif clip.begins_with("ComboRecovery"):
        target = 44.0
    elif bool(rig.get("combat_playback")) or bool(rig.get("step_playback")) or bool(rig.get("jump_playback")) or bool(rig.get("damage_playback")):
        target = 32.0
    if is_zero_approx(_neon_hair_relief_deg):
        _neon_hair_relief_deg = target
        _neon_hair_yaw_deg = yaw_target
    else:
        var opening := target > _neon_hair_relief_deg
        var dt := clampf(delta, 0.0, 0.05)
        _neon_hair_relief_deg = lerpf(_neon_hair_relief_deg, target,
            1.0 - exp(-dt / (0.022 if opening else 0.13)))
        _neon_hair_yaw_deg = lerpf(_neon_hair_yaw_deg, yaw_target,
            1.0 - exp(-dt / (0.024 if yaw_target != 0.0 else 0.09)))
    _neon_hair_fold.rotation_degrees = Vector3(-_neon_hair_relief_deg, _neon_hair_yaw_deg, 0.0)
    _neon_hair_tip.rotation.x = -deg_to_rad(0.30 * _neon_hair_relief_deg)


# ハンマーを持つF1の手は柄へ合わせてある。調整を外す前に標準の手首へ戻さないと、合わせた分が次の姿勢に残る。
func release_f1_hammer_hands() -> void:
    if preview_arm_adapter != null and current_for("arms") == "C" and current_for("weapon_r") in HandRules.HAMMERS:
        preview_arm_adapter.call("restore_weapon_mounts")

func refresh_r24_motion(empty_hands: bool = false) -> void:
    release_f1_hammer_hands()
    split_joints.restore()
    strike_aim.restore()
    part_tuning.restore()
    var heavy := rig.get("hammer" if current_for("weapon_r") in HandRules.HAMMERS else "greatsword") as RefCounted
    if heavy != null:
        heavy.call("select", current_for("weapon_r"))
    var want_wr05 := not empty_hands and HandRules.swings_greatsword(current_for("weapon_r")) and heavy != null and is_instance_valid(heavy.get("sword")) and not bool(rig.get_meta("sera_screening_only",false))
    if not wr05_fingers.active_set.is_empty() and (not want_wr05 or wr05_fingers.active_set != current_for("arms")):
        wr05_fingers.release()
    combat_iris_seat_valid = false
    attachment_runtime.restore()
    if preview_arm_adapter != null:
        preview_arm_adapter.call("restore_weapon_mounts")
    var owners: Dictionary = {}
    for slot in SLOTS:
        owners[slot] = AttachmentFit.registered_local(slot,current_for(slot))
    if preview_attachment_owners is Dictionary:
        owners = preview_attachment_owners
    if r24_motion_active:
        owners = owners.duplicate(true)
        owners["torso"] = r24_attachment_offsets
        var shoulder_mm := r24_shoulder_mm
        if _use_r24_f1_mating_faces():
            owners["torso"] = r24_attachment_offsets.duplicate()
            owners["arms"] = (owners["arms"] as Dictionary).duplicate()
            for key in ["arms_l", "arms_r"]:
                owners["torso"].erase(key)
                owners["arms"].erase(key)
            shoulder_mm = Vector3.ZERO
        elif _use_r24_six_arms():
            owners["torso"] = r24_attachment_offsets.duplicate()
            for key in ["arms_l", "arms_r"]:
                owners["torso"].erase(key)
            shoulder_mm = Vector3.ZERO
        var socket_begin := _wr05_socket_before_fit(heavy)
        r24_motion.apply_fit(r24_size, r24_neck, true, shoulder_mm, r24_waist_mm, owners["torso"])
        r24_ring.clear()
        if R24_SEAT.has(current_for("arms")) and _use_r24_six_arms():
            for side in ["L", "R"]:
                var joint := rig.get_node_or_null("Waist/Torso/Chest/Shoulder_" + side) as Node3D
                if joint != null:
                    r24_ring[joint] = joint.position
        if socket_begin:
            _wr05_recovery_sockets(heavy,shoulder_mm,owners)

    # Update the articulated preview arm only after the actual torso girdle
    # is sampled, and before the shared AP solver measures its mating face.
    if preview_arm_adapter != null and current_for("arms") == "C":
        preview_arm_adapter.call("keep_slide")
        var swing := _great_swing_share()
        var share := -1.0 if _f1_moved(current_for("torso")) else swing
        preview_arm_adapter.call("note_shared_grip", not empty_hands and not preview_attachment_owners is Dictionary and share != 0.0, share, swing)
        preview_arm_adapter.call("sample_pose",true)
        preview_arm_adapter.call("align_weapon_mounts")
    var needs_fit: bool = preview_attachment_owners is Dictionary
    for owner in owners:
        for key in (owners[owner] as Dictionary):
            if r24_motion_active and owner == "torso" and key in ["arms_l","arms_r"]:
                continue # Already resolved by the R24 controller.
            var value: Variant = owners[owner][key]
            if value is Vector3 and not value.is_zero_approx():
                needs_fit = true
    if needs_fit:
        attachment_runtime.apply(rig,self,owners,preview_attachment_owners is Dictionary)

    var torso := current_for("torso")
    var arms := current_for("arms")
    if combat_neck_fit_enabled:
        _prepare_combat_neck_seat(current_for("head"), torso)
    if ModularArmor.is_modular(torso):
        if ModularArmor.is_modular(arms) and arms != HandRules.VESPA_ARMS:
            ModularArmor.fit_shoulder_covers(available[arms]["arms"], arms, torso)
        _fit_modular_back()
    if current_for("booster") == ModularArmor.S01:
        _seat_s01_pack()
    if current_for("booster") == ModularArmor.ORG:
        _seat_org_pack()
    if arms == ModularArmor.S04 or torso == ModularArmor.S04:
        _fit_s04(torso, arms)
    if ModularArmor.TIN in [torso, arms]:
        _fit_tin(torso, arms)
    if ModularArmor.PAK in [torso, arms, current_for("booster")]:
        _fit_pak(torso, arms)
    if ModularArmor.KRG in [torso, arms]:
        _fit_krg(torso, arms)
    if ModularArmor.AST in [torso, arms, current_for("booster")]:
        _fit_ast(torso, arms)
    if ModularArmor.R07 in [torso, arms, current_for("legs"), current_for("head"), current_for("booster")]:
        _fit_r07(torso, arms)
    if ModularArmor.SUI in [torso, arms, current_for("booster")]:
        _fit_sui(torso, arms)
    if ModularArmor.IVR in [torso, arms]:
        _fit_ivr(torso, arms)
    if OWN_SEATS.has(torso) or OWN_SEATS.has(arms) or OWN_SEATS.has(current_for("booster")):
        _fit_own(torso, arms)
    _fit_mech_six(torso, arms)
    _fit_letters(torso, arms)
    if ModularArmor.MAR in [torso, arms]:
        _fit_mar(torso, arms)
    if ModularArmor.TWN in [torso, arms]:
        _fit_twn(torso, arms)
    if ModularArmor.Rabbit.SETS.has(torso) or ModularArmor.Rabbit.SETS.has(arms) or ModularArmor.Rabbit.SETS.has(current_for("booster")):
        _fit_rabbit(torso, arms)
    if ModularArmor.Scrap.any([torso, arms, current_for("legs"), current_for("booster")]) or ModularArmor.Scrap.WAIST_OTHER.has(current_for("legs")):
        _fit_scrap(torso, arms)
    if ModularArmor.S13 in [torso, arms, current_for("head"), current_for("booster")]:
        _fit_s13(torso, arms)
    NeonArmor.fit_seats(rig, attachment_runtime, current_for("head"), torso, arms,
        ModularArmor.HEAD_BIND["Head"], ModularArmor.SHOULDER_BIND)
    _seat_old_shoulders(torso, arms)
    if arms != HandRules.VESPA_ARMS:
        _fit_modular_weapons()
    if preview_arm_adapter != null:
        var f1_enabled := arms == "C" and not bool(rig.get_meta("sera_screening_only",false))
        preview_arm_adapter.call("update_torso_seat", torso, f1_enabled)
        # The pose being left restores its own links before the new one owns
        # them. Neither role owns the real palm root or the weapon carrier.
        if f1_enabled and empty_hands:
            preview_arm_adapter.call("set_right_amber_grip",false)
            preview_arm_adapter.call("set_open_hand_showcase",true)
        else:
            preview_arm_adapter.call("set_open_hand_showcase",false)
            preview_arm_adapter.call("set_right_amber_grip",f1_enabled and current_for("weapon_r") in ModularArmor.AMBER_SOCKET)
    if want_wr05:
        if wr05_fingers.active_set != arms:
            # Undo any earlier weapon-specific thumb mesh before binding it.
            hand_thumb_pose.update(rig, arms, available.get(arms, {}).get("arms", []),
                current_for("weapon_r"), current_for("weapon_l"), is_katana_drawn(), false)
            wr05_fingers.begin(rig, arms, available.get(arms, {}).get("arms", []), preview_arm_adapter)
        wr05_fingers.present(heavy)
    else:
        if arms == NeonArmor.SET:
            var right := current_for("weapon_r")
            NeonArmor.pose_hands(rig, not empty_hands and right != HandRules.UNAVAILABLE and (
                not HandRules.is_katana(right) or is_katana_drawn()), 1.0 if (HandRules.ARMS.has(right) or not HandRules.combo_for(right).is_empty()) and not empty_hands else 0.0)
        hand_thumb_pose.update(rig, arms, available.get(arms, {}).get("arms", []),
            current_for("weapon_r"), current_for("weapon_l"), is_katana_drawn(), empty_hands)
    if not empty_hands:
        if arms == "C" and preview_arm_adapter != null and _f1_moved(torso):
            _settle_slim_f1_grasp()
        else:
            rig.call("settle_arms_grasp")
    # Within a gameplay frame this waits for the remaining pose writers.
    split_joints.apply()
    krg_pack.present()
    ast_pack.present()
    present_s13_pack()


# Pure selection policy also used by the existing NEXUS exhibit path.
func neck_seat_y(head_set: String, torso_set: String) -> float:
    var seat := _base_neck_seat_y(head_set, torso_set) - NeckCap.drop(head_set, torso_set)
    if head_set != "ARIA":
        return seat
    # Recess the complete H07 assembly, not the shared Head pivot.
    # S04 has a raised deck.
    # Preserve the 10-degree chin clearance over the legacy A/B decks.
    if torso_set in ["A", "B"]:
        return seat - 0.020
    return seat - (0.012 if torso_set == ModularArmor.S04 else 0.024)


func _base_neck_seat_y(head_set: String, torso_set: String) -> float:
    if head_set == "D":
        return float(IRIS_SEAT_Y.get(torso_set, 0.0))
    if OWN_SEATS.has(head_set) and OWN_SEATS[head_set]["head_on"].has(torso_set):
        return OWN_SEATS[head_set]["head_on"][torso_set]
    if OWN_SEATS.has(torso_set) and OWN_SEATS[torso_set]["on_head"].has(head_set):
        return OWN_SEATS[torso_set]["on_head"][head_set]
    var letter := ModularArmor.Letters.neck_seat(head_set, torso_set)
    if head_set != torso_set and head_set != ModularArmor.S13 and (ModularArmor.MechSix.has(head_set) or ModularArmor.MechSix.has(torso_set)):
        var shared: Variant = ModularArmor.Scrap.neck(head_set, torso_set)
        return float(ModularArmor.MechSix.entry(head_set, "head_on", torso_set, 0.0)) + float(ModularArmor.MechSix.entry(torso_set, "on_head", head_set, 0.0)) + (0.0 if shared == null else float(shared)) + (letter if is_finite(letter) else 0.0)
    if is_finite(letter) and head_set != ModularArmor.S13:
        return letter
    var scrap: Variant = ModularArmor.Scrap.neck(head_set, torso_set)
    if scrap != null:
        return 0.0 if head_set == ModularArmor.S13 else scrap
    if head_set == ModularArmor.PAK and PAK_HEAD_ON.has(torso_set):
        return PAK_HEAD_ON[torso_set]
    if torso_set == ModularArmor.PAK and HEAD_ON_PAK.has(head_set):
        return HEAD_ON_PAK[head_set]
    if head_set == ModularArmor.KRG and KRG_HEAD_ON.has(torso_set):
        return KRG_HEAD_ON[torso_set]
    if torso_set == ModularArmor.KRG and HEAD_ON_KRG.has(head_set):
        return HEAD_ON_KRG[head_set]
    if head_set == ModularArmor.AST and AST_HEAD_ON.has(torso_set):
        return AST_HEAD_ON[torso_set]
    if torso_set == ModularArmor.AST and HEAD_ON_AST.has(head_set):
        return HEAD_ON_AST[head_set]
    if head_set == ModularArmor.SUI and SUI_HEAD_ON.has(torso_set):
        return SUI_HEAD_ON[torso_set]
    if torso_set == ModularArmor.SUI and HEAD_ON_SUI.has(head_set):
        return HEAD_ON_SUI[head_set]
    if ModularArmor.Rabbit.SETS.has(torso_set) and (ModularArmor.Rabbit.SETS[torso_set]["on_head"] as Dictionary).has(head_set):
        return ModularArmor.Rabbit.SETS[torso_set]["on_head"][head_set]
    if ModularArmor.Rabbit.SETS.has(head_set) and (ModularArmor.Rabbit.SETS[head_set]["head_on"] as Dictionary).has(torso_set):
        return ModularArmor.Rabbit.SETS[head_set]["head_on"][torso_set]
    if head_set == ModularArmor.IVR and IVR_HEAD_ON.has(torso_set):
        return IVR_HEAD_ON[torso_set]
    if torso_set == ModularArmor.IVR and HEAD_ON_IVR.has(head_set):
        return HEAD_ON_IVR[head_set]
    if head_set == ModularArmor.MAR and MAR_HEAD_ON.has(torso_set):
        return MAR_HEAD_ON[torso_set]
    if torso_set == ModularArmor.MAR and HEAD_ON_MAR.has(head_set):
        return HEAD_ON_MAR[head_set]
    if head_set == ModularArmor.TWN and TWN_HEAD_ON.has(torso_set):
        return TWN_HEAD_ON[torso_set]
    if torso_set == ModularArmor.TWN and HEAD_ON_TWN.has(head_set):
        return HEAD_ON_TWN[head_set]
    if head_set == ModularArmor.S13:
        return 0.0 # 蓋は Chest に固定。_fit_s13 が胴ごとの高さへ置く
    if torso_set == ModularArmor.S13:
        return HEAD_ON_S13.get(head_set, S13_DISH)
    if head_set == ModularArmor.TIN and torso_set == "VSP":
        return -0.012
    if torso_set == ModularArmor.S04 and head_set != ModularArmor.S04 and ModularArmor.is_modular(head_set):
        return 0.023
    if ModularArmor.is_modular(head_set):
        if torso_set in ["A", "B"]:
            return 0.065
        if torso_set == "C":
            return 0.078
    return 0.0


func _prepare_combat_neck_seat(head_set: String, torso_set: String) -> void:
    var lift := neck_seat_y(head_set, torso_set)
    if head_set != "D" and is_zero_approx(lift):
        return
    var neck := rig.get_node_or_null(AttachmentRuntime.PATHS["head"]) as Node3D
    if not is_instance_valid(neck):
        return
    var chest := neck.get_parent_node_3d()
    if not is_instance_valid(chest):
        return
    if head_set == "D":
        # Keep the bottom-face centre at its calibrated mating point even
        # while Neck/Head change rotation. R24 owns an actual moving collar.
        combat_iris_seat_in_chest = neck.position + IRIS_REFERENCE_FROM_NECK + Vector3.UP * lift
        if r24_motion_active and is_instance_valid(r24_motion.collar):
            var collar := r24_motion.collar
            var rim_world := collar.to_global(Vector3(0.0, r24_motion.rim, 0.0))
            # Match the slight seating overlap of the exhibit (-3mm).
            rim_world -= collar.global_basis.y.normalized() * rig.global_basis.y.length() * 0.003
            combat_iris_seat_in_chest = chest.to_local(rim_world)
        combat_iris_seat_valid = true
        finish_combat_neck_pose()
        return
    # Lift the entire modular neck/head assembly, not Head alone. R24's
    # 78mm depth is along its own moving collar normal, not world Y.
    var delta := Vector3.UP * lift
    if r24_motion_active and is_instance_valid(r24_motion.collar):
        var axis := r24_motion.collar.global_basis.y.normalized()
        delta = chest.global_basis.inverse() * (axis * rig.global_basis.y.length() * lift)
    attachment_runtime.translate_local(neck, delta)


# Called again after final combat gaze/tilt. The absolute seat point makes
# this idempotent: a second call only corrects the remaining displacement.
# The AP restore pass removes the correction before animation or equipment
# changes, so it is not written into the next motion sample or saved state.
func finish_combat_neck_pose() -> void:
    if not combat_iris_seat_valid:
        return
    var neck := rig.get_node_or_null(AttachmentRuntime.PATHS["head"]) as Node3D
    if not is_instance_valid(neck):
        return
    var head := neck.get_node_or_null("Head") as Node3D
    if not is_instance_valid(head):
        return
    var contact := neck.position + neck.basis * (head.position + head.basis * IRIS_BASE_IN_HEAD)
    attachment_runtime.translate_local(neck, combat_iris_seat_in_chest - contact)


# Only the S04 arms and legs use the longer local links. The transient
# translations are owned by the same restore pass as the other mixed rigs.
func _fit_s04(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if arms == ModularArmor.S04 and torso == NeonArmor.SET:
        # The narrow NEON shell ends well inside the generic 339 mm seat.
        # Seat the inner rim, leaving the S04 elbow/wrist links unscaled.
        _s04_shoulder_shift(chest, 0.205 - 0.39943813, 0.02135871, -0.09945608)
    elif arms == ModularArmor.S04 and torso != ModularArmor.S04:
        var reach: float = {"WHT":0.277, "D02":0.277, "ARIA":0.305,
                "VSP":0.286}.get(torso, 0.339)
        _s04_shoulder_shift(chest, reach - 0.39943813, 0.01335871, -0.04645608)
    elif torso == ModularArmor.S04 and ModularArmor.is_modular(arms) and arms != ModularArmor.S04:
        var width := 0.360
        var origin := 0.26434014
        if arms == "VSP":
            width = 0.398
            origin = 0.2843399
        _s04_shoulder_shift(chest, width - origin, -0.00737313, 0.035022)
    if torso == ModularArmor.S04:
        var pack := current_for("booster")
        var rear := chest.get_node_or_null("BOOSTER_" + pack) as Node3D
        if pack == "C":
            rear = bst_anchor
        if rear != null:
            attachment_runtime.translate_local(rear, Vector3.BACK * (0.180 if pack == "VSP" else 0.200))


# ブリキ機の肩軸は共通位置より低く前寄り。混成では肩ごと動かし、腕の長さは変えない。
const TIN_SEAT := Vector3(-0.00728214, -0.05324813, -0.04673141)
const TIN_ARMS_ON := {
    "NEON": Vector3(-0.098, 0.004, -0.046),
    "WHT": Vector3(-0.012, 0, 0), "D02": Vector3(-0.012, 0, 0), "FIN": Vector3(-0.004, 0, 0),
}
const ARMS_ON_TIN := {
    "S04": Vector3(-0.020, 0, 0),
    "NEON": Vector3(-0.034, 0, 0),
}
const TIN_BACK_DELTAS := {
    "WHT": Vector3(0, 0, 0.022), "D02": Vector3(0, 0, 0.022), "ARIA": Vector3(0, 0, 0.072),
    "VSP": Vector3(0, 0, 0.046), "R07": Vector3(0, 0, 0.072), "FIN": Vector3(0, 0, 0.079),
    "S01": Vector3(0, 0, 0.030), "C": Vector3(0, 0, 0.072),
}

func _fit_tin(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if torso != ModularArmor.TIN:
        var on: Vector3 = -TIN_SEAT + TIN_ARMS_ON.get(torso, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    elif torso == ModularArmor.TIN and arms != ModularArmor.TIN:
        var on: Vector3 = TIN_SEAT + ARMS_ON_TIN.get(arms, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    if torso == ModularArmor.TIN:
        var pack := current_for("booster")
        var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
        if rear != null:
            attachment_runtime.translate_local(rear, TIN_BACK_DELTAS.get(pack, Vector3.ZERO))


# バックパック機。共通の肩位置を使うので、合わないものだけ混成で寄せる。
const PAK_HEAD_ON := {"VSP": -0.008, "S01": -0.017, "C": 0.050}
const HEAD_ON_PAK := {}
const ARMS_ON_PAK := {
    "S04": Vector3(-0.016, 0, 0), "NEON": Vector3(-0.026, 0, 0),
}
const PAK_PACK_ON := {"TIN": Vector3(0, 0, 0.022)}

func _fit_pak(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if torso == ModularArmor.PAK and ARMS_ON_PAK.has(arms):
        var on: Vector3 = ARMS_ON_PAK[arms]
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    if current_for("booster") == ModularArmor.PAK and PAK_PACK_ON.has(torso):
        var rear := chest.get_node_or_null("BOOSTER_PAK") as Node3D
        if rear != null:
            attachment_runtime.translate_local(rear, PAK_PACK_ON[torso])


# 黒鋼機の肩軸は共通位置より内側・上・後ろ。混成では肩ごと動かし、腕の長さは変えない。
const KRG_SEAT := Vector3(0.0, 0.07462687, -0.075978)
const KRG_ARMS_ON := {"NEON": Vector3(-0.069, 0, 0)}
const ARMS_ON_KRG := {
    "S04": Vector3(-0.036, 0, 0), "NEON": Vector3(-0.053, 0, 0),
    "VSP": Vector3(-0.008, 0, 0),
}
const KRG_BACK_DELTAS := {}
const KRG_HEAD_ON := {"S01": -0.006}
const HEAD_ON_KRG := {"NEON": -0.042, "PAK": -0.009}

func _fit_krg(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if torso != ModularArmor.KRG:
        var on: Vector3 = -KRG_SEAT + KRG_ARMS_ON.get(torso, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
        return
    if arms != ModularArmor.KRG:
        var on: Vector3 = KRG_SEAT + ARMS_ON_KRG.get(arms, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    if rear != null and pack != ModularArmor.KRG:
        attachment_runtime.translate_local(rear, KRG_BACK_DELTAS.get(pack, Vector3.ZERO))


# アストラ機の肩軸は共通位置より内側・下・前。混成では肩ごと動かし、腕の長さは変えない。
const AST_SEAT := Vector3(-0.036, -0.098373, -0.072978)
const AST_ARMS_ON := {"NEON": Vector3(-0.072, 0, 0), "S13": Vector3(-0.004, 0, 0)}
const ARMS_ON_AST := {
    "WHT": Vector3(-0.034, 0, 0), "D02": Vector3(-0.034, 0, 0), "ARIA": Vector3(-0.046, 0, 0),
    "VSP": Vector3(-0.046, 0, 0), "R07": Vector3(-0.062, 0, 0), "S04": Vector3(-0.096, 0, 0),
    "NEON": Vector3(-0.097, 0, 0), "S01": Vector3(-0.022, 0, 0), "FIN": Vector3(-0.022, 0, 0),
    "TIN": Vector3(-0.056, 0, 0), "KRG": Vector3(-0.026, 0, 0), "C": Vector3(-0.062, 0, 0),
}
const AST_PACK_ON := {}
const PACK_ON_AST := {
    "WHT": Vector3(0, 0, -0.057), "D02": Vector3(0, 0, -0.057), "ARIA": Vector3(0, 0, -0.010),
    "C": Vector3(0, 0, -0.008), "VSP": Vector3(0, 0, -0.046), "PAK": Vector3(0, 0, -0.020), "R07": Vector3(0, 0, -0.008),
}
const AST_HEAD_ON := {}
const HEAD_ON_AST := {"WHT": -0.012, "D02": -0.012, "VSP": -0.043, "S04": -0.010, "TIN": -0.008, "PAK": -0.030, "ORG": -0.037, "NEON": -0.040, "KRG": -0.018}

func _fit_ast(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if arms == ModularArmor.AST and torso != ModularArmor.AST:
        var on: Vector3 = -AST_SEAT + AST_ARMS_ON.get(torso, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    if torso == ModularArmor.AST and arms != ModularArmor.AST:
        var on: Vector3 = AST_SEAT + ARMS_ON_AST.get(arms, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    if rear == null or (pack == ModularArmor.AST) == (torso == ModularArmor.AST):
        return
    attachment_runtime.translate_local(rear, AST_PACK_ON.get(torso, Vector3.ZERO) if pack == ModularArmor.AST else PACK_ON_AST.get(pack, Vector3.ZERO))


# 翠嵐機の肩軸は共通位置より外・下・前。混成では肩ごと動かし、腕の長さは変えない。
const SUI_SEAT := Vector3(0.02066, -0.01587, -0.03098)
const SUI_ARMS_ON := {"NEON": Vector3(-0.11, 0.0, -0.03), "S13": Vector3(-0.041, 0.0, 0.0), "AST": Vector3(-0.046, 0.0, 0.0), "WHT": Vector3(-0.007, 0.0, 0.0), "D02": Vector3(-0.007, 0.0, 0.0)}
const ARMS_ON_SUI := {"NEON": Vector3(-0.024, 0.0, 0.0), "S04": Vector3(-0.019, 0.0, 0.0)}
const SUI_PACK_ON := {"R07": Vector3(0.0, 0.0, -0.022), "IVR": Vector3(0.0, 0.0, -0.016)}
const PACK_ON_SUI := {"WHT": Vector3(0.0, 0.0, -0.049), "D02": Vector3(0.0, 0.0, -0.049), "VSP": Vector3(0.0, 0.0, -0.047), "ARIA": Vector3(0.0, 0.0, -0.011), "PAK": Vector3(0.0, 0.0, -0.013)}
const SUI_HEAD_ON := {}
const HEAD_ON_SUI := {"NEON": -0.057, "TIN": -0.007, "PAK": -0.006}

func _fit_sui(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if arms == ModularArmor.SUI and torso != ModularArmor.SUI:
        var on: Vector3 = -SUI_SEAT + SUI_ARMS_ON.get(torso, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    if torso == ModularArmor.SUI and arms != ModularArmor.SUI:
        var on: Vector3 = SUI_SEAT + ARMS_ON_SUI.get(arms, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    if rear == null or (pack == ModularArmor.SUI) == (torso == ModularArmor.SUI):
        return
    attachment_runtime.translate_local(rear, SUI_PACK_ON.get(torso, Vector3.ZERO) if pack == ModularArmor.SUI else PACK_ON_SUI.get(pack, Vector3.ZERO))


# 白刃機の肩軸は共通位置より内側・上・後ろ。混成では肩ごと動かし、腕の長さは変えない。
const IVR_SEAT := Vector3(-0.009340, 0.049630, -0.035978)
const IVR_ARMS_ON := {"NEON": Vector3(-0.022, 0, 0)}
const ARMS_ON_IVR := {"NEON": Vector3(-0.037, 0, 0)}
const IVR_BACK_DELTAS := {
    "WHT": Vector3(0, 0, -0.059), "D02": Vector3(0, 0, -0.059), "ARIA": Vector3(0, 0, -0.068),
    "VSP": Vector3(0, 0, -0.022), "PAK": Vector3(0, 0, -0.012), "AST": Vector3(0, 0, -0.011),
}
const IVR_HEAD_ON := {"S01": -0.009}
const HEAD_ON_IVR := {}

func _fit_ivr(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if torso != ModularArmor.IVR:
        var on: Vector3 = -IVR_SEAT + IVR_ARMS_ON.get(torso, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
        return
    if arms != ModularArmor.IVR:
        var on: Vector3 = IVR_SEAT + ARMS_ON_IVR.get(arms, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    if rear != null:
        attachment_runtime.translate_local(rear, IVR_BACK_DELTAS.get(pack, Vector3.ZERO))


# うさぎ機。肩の軸と背中の座が機体ごとに違う。混成では肩ごと動かし、腕の長さは変えない。
func _fit_rabbit(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    var sets: Dictionary = ModularArmor.Rabbit.SETS
    # 胴の上が丸く張り出す機体では、小さい頭が埋もれない位置まで首ごと出す
    var neck := chest.get_node_or_null("Neck") as Node3D
    if neck != null and sets.has(torso):
        attachment_runtime.translate_local(neck, sets[torso]["head_out"].get(current_for("head"), Vector3.ZERO))
    if arms != torso:
        var on := Vector3.ZERO
        if sets.has(torso):
            on += sets[torso]["seat"] + sets[torso]["on_arms"].get(arms, Vector3.ZERO)
        if sets.has(arms):
            on += -sets[arms]["seat"] + sets[arms]["arms_on"].get(torso, Vector3.ZERO)
        if not on.is_zero_approx():
            _s04_shoulder_shift(chest, on.x, on.y, on.z)
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    if rear == null:
        return
    if pack == torso:
        if sets.has(torso):
            attachment_runtime.translate_local(rear, sets[torso]["own_pack"])
        return
    var back := Vector3.ZERO
    if sets.has(torso):
        back += sets[torso]["on_pack"].get(pack, Vector3.ZERO)
    if sets.has(pack):
        back += sets[pack]["pack_on"].get(torso, Vector3.ZERO)
    attachment_runtime.translate_local(rear, back)


# 噴射口の数と位置が機体ごとに違うので、口ごとに炎の軸を置く。
func _install_rabbit_exhaust(set_id: String) -> void:
    var rear := rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + set_id) as Node3D
    if rear == null or back_thruster_effects.has(set_id):
        return
    var emitters: Array = []
    for at: Vector3 in ModularArmor.Rabbit.SETS[set_id]["nozzles"]:
        var nozzle := Node3D.new()
        nozzle.name = set_id + "_Nozzle_%d" % emitters.size()
        nozzle.position = at
        rear.add_child(nozzle)
        var fx: Node3D = BACK_THRUSTER_FX.new()
        fx.name = "ExhaustFX"
        nozzle.add_child(fx)
        emitters.append(fx)
    back_thruster_effects[set_id] = emitters


# 丸装甲機の肩軸と共通の肩位置の差。混成では肩ごと動かし、腕の長さは変えない。
const MAR_SEAT := Vector3(0.03566, 0.064627, -0.055978)
const MAR_ARMS_ON := {"NEON": Vector3(-0.072, 0.0, 0.0), "S13": Vector3(-0.007, 0.0, 0.0), "AST": Vector3(-0.005, 0.0, 0.0), "RBD": Vector3(-0.0095, 0.0, 0.0)}
const ARMS_ON_MAR := {"R07": Vector3(-0.022, 0.0, 0.0), "S04": Vector3(-0.04, 0.0, 0.0), "NEON": Vector3(-0.052, 0.0, 0.0), "ARIA": Vector3(-0.004, 0.0, 0.0), "VSP": Vector3(-0.005, 0.0, 0.0), "SUI": Vector3(-0.005, 0.0, 0.0)}
const PACK_ON_MAR := {"WHT": Vector3(0.0, 0.0, -0.0134), "D02": Vector3(0.0, 0.0, -0.0134)}
const MAR_HEAD_ON := {"AST": -0.0085}
const HEAD_ON_MAR := {}

func _fit_mar(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if arms == ModularArmor.MAR and torso != ModularArmor.MAR:
        var on: Vector3 = -MAR_SEAT + MAR_ARMS_ON.get(torso, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    if torso == ModularArmor.MAR and arms != ModularArmor.MAR:
        var on: Vector3 = MAR_SEAT + ARMS_ON_MAR.get(arms, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    if torso != ModularArmor.MAR:
        return
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    if rear != null:
        attachment_runtime.translate_local(rear, PACK_ON_MAR.get(pack, Vector3.ZERO))


# 双剣機の肩軸と共通の肩位置の差。混成では肩ごと動かし、腕の長さは変えない。
const TWN_SEAT := Vector3(0.08066, 0.074627, -0.045978)
const TWN_ARMS_ON := {"NEON": Vector3(-0.076, 0.0, 0.0), "S13": Vector3(-0.011, 0.0, 0.0), "AST": Vector3(-0.009, 0.0, 0.0), "RBD": Vector3(-0.0145, 0.0, 0.0)}
const ARMS_ON_TWN := {"R07": Vector3(-0.022, 0.0, 0.0), "S04": Vector3(-0.044, 0.0, 0.0), "NEON": Vector3(-0.047, 0.0, 0.0), "ARIA": Vector3(-0.005, 0.0, 0.0)}
const PACK_ON_TWN := {"WHT": Vector3(0.0, 0.0, -0.0158), "D02": Vector3(0.0, 0.0, -0.016)}
const TWN_HEAD_ON := {"AST": -0.014, "S01": -0.005}
const HEAD_ON_TWN := {}

func _fit_twn(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if arms == ModularArmor.TWN and torso != ModularArmor.TWN:
        var on: Vector3 = -TWN_SEAT + TWN_ARMS_ON.get(torso, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    if torso == ModularArmor.TWN and arms != ModularArmor.TWN:
        var on: Vector3 = TWN_SEAT + ARMS_ON_TWN.get(arms, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    if torso != ModularArmor.TWN:
        return
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    if rear != null:
        attachment_runtime.translate_local(rear, PACK_ON_TWN.get(pack, Vector3.ZERO))


# 廃材機5体。肩・背・腰の合わせは sera_scrap_fit.gd の表。
func _fit_scrap(torso: String, arms: String) -> void:
    var Scrap := ModularArmor.Scrap
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if Scrap.any([torso, arms]) and torso != arms:
        var on: Vector3 = Scrap.shoulder(torso, arms, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    if rear != null and Scrap.any([torso, pack]):
        attachment_runtime.translate_local(rear, Scrap.pack(torso, pack))
    var spine := rig.get_node_or_null("Waist/Torso") as Node3D
    var seat: Vector3 = Scrap.waist(torso, current_for("legs"))
    if spine != null and not seat.is_zero_approx():
        attachment_runtime.translate_local(spine, seat)


# 三面図から起こした機体群。寄せる量は sera_letter_machines.gd の表。腕の長さは変えない。
func _fit_letters(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if ModularArmor.Letters.any(torso, arms):
        var on := ModularArmor.Letters.shoulder_shift(torso, arms)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    var pack := current_for("booster")
    if ModularArmor.Letters.any(torso, pack):
        var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
        if rear != null:
            attachment_runtime.translate_local(rear, ModularArmor.Letters.pack_shift(torso, pack))
    var spine := rig.get_node_or_null("Waist/Torso") as Node3D
    var seat := ModularArmor.Letters.waist_shift(torso, current_for("legs"))
    if spine != null and not seat.is_zero_approx():
        attachment_runtime.translate_local(spine, seat)


## 白兵機の背部は胴の後ろを左右から挟む形で、細い胴には触れる所がない。新しい胴に付けた時だけ、間をつなぐ横棒を出す。
var _six_mount: MeshInstance3D
const SIX_MOUNT := AABB(Vector3(-0.212, 0.302, 0.17), Vector3(0.424, 0.056, 0.075))


func _sync_six_mount() -> void:
    var needed: bool = current_for("booster") == ModularArmor.S13 and ModularArmor.MechSix.has(current_for("torso"))
    if needed and not is_instance_valid(_six_mount):
        var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
        var pack := chest.get_node_or_null("BOOSTER_S13") as Node3D if chest != null else null
        var donor: MeshInstance3D = null
        for piece: MeshInstance3D in available.get(ModularArmor.S13, {}).get("booster", []):
            if piece.get_parent() == pack and str(piece.name).ends_with("BOOSTER_Frame"):
                donor = piece
        if donor == null:
            return
        var box := BoxMesh.new()
        box.size = SIX_MOUNT.size
        var arrays := box.surface_get_arrays(0)
        var ink: Variant = donor.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
        if ink is PackedVector2Array and not ink.is_empty():
            var flat: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
            flat.fill(ink[0])
            arrays[Mesh.ARRAY_TEX_UV] = flat
        var bar := ArrayMesh.new()
        bar.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        _six_mount = MeshInstance3D.new()
        _six_mount.name = "Six_PackMount"
        _six_mount.mesh = bar
        _six_mount.material_override = donor.material_override if donor.material_override != null else donor.mesh.surface_get_material(0)
        _six_mount.set_meta("sera_equipment_set", ModularArmor.S13)
        _six_mount.set_meta("sera_equipment_slot", "booster")
        _six_mount.set_meta("sera_graphics_outline_category", "part")
        _six_mount.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        pack.add_child(_six_mount)
        _six_mount.position = SIX_MOUNT.get_center() - Vector3(0, 0.091807, 0.208940)
    if is_instance_valid(_six_mount):
        _six_mount.visible = needed


# T03の胴の肩の輪に、6機の肩の円盤を差す。輪の中心に来ている肩軸を外へずらす。
# 肩の骨が回っても円盤が輪の中心に残るように、ずらす向きも一緒に回す。
func _seat_six_on_r24(chest: Node3D, arms: String) -> void:
    var reach: float = ModularArmor.MechSix.SETS[arms]["r24_reach"]
    for side in ["L", "R"]:
        var joint := chest.get_node_or_null("Shoulder_" + side) as Node3D
        if joint != null:
            attachment_runtime.translate_local(joint, joint.basis.orthonormalized() * Vector3(reach if side == "R" else -reach, 0.0, 0.0))


# 6機の細い胴にF1の腕を付けた時。標準の腕が柄を握る計算は、内へ寄せる前の肩で行う(寄せた肩では近すぎて、ひじの向きが途中で裏返る)。
# そのあとで、寄せた肩に付いているF1の腕を合わせ直す。
func _settle_slim_f1_grasp() -> void:
    var moved := {}
    for side in ["L", "R"]:
        var joint := rig.get_node_or_null("Waist/Torso/Chest/Shoulder_" + side) as Node3D
        if joint != null:
            moved[joint] = joint.position
            joint.position = f1_before.get(joint, attachment_runtime.originals.get(joint, joint.position))
    preview_arm_adapter.call("restore_weapon_mounts")
    rig.call("settle_arms_grasp")
    preview_arm_adapter.call("note_shared_grip", not preview_attachment_owners is Dictionary, -1.0, _great_swing_share())
    for joint: Node3D in moved:
        joint.position = moved[joint]
    preview_arm_adapter.call("sample_pose", true)
    preview_arm_adapter.call("align_weapon_mounts")

# A03の腕(rig_set C)を前からある胴に付けた時に、肩を内へ寄せる量(m)。肩の高さと前後、腕の長さは変えない。
const F1_INSET := {"LPS": 0.032, "RBD": 0.138, "DOM": 0.158, "S13": 0.13, "RBC": 0.12, "RIN": 0.098, "RBG": 0.088, "HWK": 0.086, "OBS": 0.086, "VAL": 0.1, "MAR": 0.068, "SND": 0.08, "KRG": 0.078, "FIN": 0.066, "RBA": 0.074, "RBH": 0.074, "TWN": 0.05, "AST": 0.05, "DME": 0.048, "TIN": 0.04, "SWF": 0.05, "PAK": 0.046, "SUI": 0.068, "KAM": 0.038, "WHT": 0.03, "D02": 0.03, "BAN": 0.058, "VSP": 0.03, "GAI": 0.018, "IVR": 0.05, "MAK": 0.01, "ARIA": 0.029}
# A03の腕は、振ると肩の円盤が弧を描いて動く。肩の小さい胴では攻撃の途中で外れるので、円盤を元の位置へ戻す割合(1で動かない)。
const F1_HOLD := {"KRG": 1.0, "RBC": 1.0, "SUI": 0.9, "S01": 1.0, "RBH": 0.8, "OBS": 0.7, "AST": 0.6, "NEON": 0.6, "PAK": 0.6, "RBA": 0.5, "BEN": 0.5, "MAK": 0.4, "VSP": 0.4, "IVR": 0.3, "S04": 0.3, "SND": 0.3, "ARIA": 0.3}
const F1_SWING := 0.092 # 回る中心から円盤までの距離(m)
# 前からある機体どうしで、まだ肩が離れていた組み合わせの寄せ(m、内へ)。[胴][腕]
const PAIR_INSET := {"FIN": {"S04": 0.055}, "WHT": {"VSP": 0.024}, "D02": {"VSP": 0.024}, "NEON": {"KRG": 0.028, "ARIA": 0.006},
    "S01": {"S04": 0.026}, "WHL": {"MAR": 0.007}, "SND": {"HKG": 0.007}, "C": {"ARIA": 0.018}}
# 前からある腕を、T03の胴の肩の輪へ直接合わせる時の、輪の中心から肩軸までの距離(m、右肩。左は鏡。外・上・後ろが正)
const R24_SEAT := {"LPS": Vector3(0.08, 0.0, 0.0), "RBH": Vector3(0.059, 0.029, 0.016), "RBC": Vector3(0.047, 0.006, -0.013), "AST": Vector3(-0.026, 0, 0), "SWF": Vector3(0.048, 0, 0.002), "RBA": Vector3(0.055, 0.011, 0.003), "NEON": Vector3(-0.015, 0.002, -0.006), "TIN": Vector3(-0.03, -0.01, 0), "SND": Vector3(0.067, 0, 0), "RBD": Vector3(0.075, -0.007, -0.015), "KRG": Vector3(0, 0, 0), "MAR": Vector3(0.051, 0, 0), "SUI": Vector3(0.021, 0, 0), "IVR": Vector3(0.097, 0, 0)}
var r24_ring: Dictionary = {}
var f1_before: Dictionary = {}


# 寄せない胴にF1の腕を付けた時も、両手剣を振る間は左手で柄を握る。構えへ戻る間に、元の腕の形へ戻す。
var _great_share := 0.0
var _great_share_frame := -1

func _great_swing_share() -> float:
    var now := Engine.get_process_frames()
    if now == _great_share_frame:
        return _great_share
    _great_share_frame = now
    var goal := 0.0
    var weapon := current_for("weapon_r")
    if HandRules.swings_greatsword(weapon) and weapon not in HandRules.HAMMERS:
        var clip := str(rig.get("current_clip"))
        if clip in ["Heavy_01", "Heavy_02", "Heavy_03"]:
            goal = 1.0
        elif clip.begins_with("Heavy_Return_"):
            goal = 1.0 - smoothstep(0.30, 0.52, float(rig.get("clip_time")))
    _great_share = move_toward(_great_share, goal, rig.get_process_delta_time() / 0.12)
    return _great_share


func _f1_moved(torso: String) -> bool:
    return ModularArmor.MechSix.has(torso) or F1_INSET.has(torso) or F1_HOLD.has(torso)


# 前からある機体の肩。機体ごとの寄せが全部済んだ後に、A03の腕とT03の胴だけを合わせ直す。
func _seat_old_shoulders(torso: String, arms: String) -> void:
    f1_before.clear()
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if arms == "C" and _f1_moved(torso) and not ModularArmor.MechSix.has(torso) and preview_arm_adapter != null:
        for side in ["L", "R"]:
            var joint := chest.get_node_or_null("Shoulder_" + side) as Node3D
            if joint != null:
                f1_before[joint] = joint.position
        _s04_shoulder_shift(chest, -float(F1_INSET.get(torso, 0.0)), 0.0, 0.0)
        var hold: float = F1_SWING * float(F1_HOLD.get(torso, 0.0))
        for joint: Node3D in f1_before:
            var out := Vector3.RIGHT if str(joint.name) == "Shoulder_R" else Vector3.LEFT
            attachment_runtime.translate_local(joint, (out - joint.basis.orthonormalized() * out) * hold)
        # 肩を寄せた後の位置で、手首と両手の武器を合わせ直す
        preview_arm_adapter.call("restore_weapon_mounts")
        preview_arm_adapter.call("sample_pose", true)
        preview_arm_adapter.call("align_weapon_mounts")
    elif torso == "SPK" and arms == torso:
        # ソーン自身の腕。大きく振った時だけ、離れる分を内へ寄せる(構え・走りでは0)。
        for side in ["L", "R"]:
            var joint := chest.get_node_or_null("Shoulder_" + side) as Node3D
            if joint != null:
                var turn := smoothstep(0.74, 0.52, joint.basis.orthonormalized().x.x)
                attachment_runtime.translate_local(joint, Vector3(-0.028 if side == "R" else 0.028, 0.0, 0.0) * turn)
    elif PAIR_INSET.has(torso) and PAIR_INSET[torso].has(arms):
        _s04_shoulder_shift(chest, -float(PAIR_INSET[torso][arms]), 0.0, 0.0)
    elif torso == "C" and R24_SEAT.has(arms) and _use_r24_six_arms():
        var seat: Vector3 = R24_SEAT[arms]
        for joint: Node3D in r24_ring:
            var out := seat if str(joint.name) == "Shoulder_R" else Vector3(-seat.x, seat.y, seat.z)
            attachment_runtime.translate_local(joint, r24_ring[joint] + joint.basis.orthonormalized() * out - joint.position)


# 三面図から起こした新しい機体。値はすべて sera_mech_six.gd の表にある。
func _fit_mech_six(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    var side: Vector3 = ModularArmor.MechSix.shoulder(torso, arms)
    if not side.is_zero_approx():
        _s04_shoulder_shift(chest, side.x, side.y, side.z)
    if ModularArmor.MechSix.has(arms) and _use_r24_six_arms():
        _seat_six_on_r24(chest, arms)
    if arms == "C" and preview_arm_adapter != null and ModularArmor.MechSix.has(torso):
        # 肩を寄せた後の位置で、手首と両手の武器を合わせ直す
        preview_arm_adapter.call("restore_weapon_mounts")
        preview_arm_adapter.call("sample_pose", true)
        preview_arm_adapter.call("align_weapon_mounts")
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    var back: Vector3 = ModularArmor.MechSix.pack(torso, pack)
    if rear != null and not back.is_zero_approx():
        attachment_runtime.translate_local(rear, back)
    var lift: Vector3 = ModularArmor.MechSix.waist(torso, current_for("legs"))
    if not lift.is_zero_approx():
        attachment_runtime.translate_local(rig.get_node("Waist/Torso") as Node3D, lift)


# 表で座を決める機体。肩軸の共通位置との差(seat)と、混成ごとの寄せ。
#   arms_on: この腕を別の胴へ / on_arms: 別の腕をこの胴へ / back: 別の背部をこの胴へ / pack_on: この背部を別の胴へ
#   head_on: この頭を別の胴へ / on_head: 別の頭をこの胴へ (首の上下 m)
const OWN_SEATS := {
    "DME": {"seat": Vector3(-0.00934, 0.017627, 0.012022),
        "arms_on": {"NEON": Vector3(-0.045, 0.0, 0.0), "DOM": Vector3(-0.022, 0.0, 0.0), "SPK": Vector3(-0.055, 0.0, 0.0), "WHL": Vector3(-0.045, 0.0, 0.0)},
        "on_arms": {"S04": Vector3(-0.026, 0.0, 0.0), "NEON": Vector3(-0.022, 0.0, 0.0)},
        "back": {"RIN": Vector3(0.0, 0.0, -0.004)},
        "pack_on": {},
        "head_on": {"S01": -0.04, "VSP": -0.016, "KRG": -0.03, "AST": -0.046},
        "on_head": {}},
    "SOH": {"seat": Vector3(-0.03234, 0.030627, 0.006422),
        "arms_on": {"NEON": Vector3(-0.045, 0.0, 0.0), "DOM": Vector3(-0.022, 0.0, 0.0), "SPK": Vector3(-0.055, 0.0, 0.0), "WHL": Vector3(-0.045, 0.0, 0.0)},
        "on_arms": {},
        "back": {},
        "pack_on": {"R07": Vector3(0.0, 0.0, -0.03), "SUI": Vector3(0.0, 0.0, -0.03)},
        "head_on": {"TIN": 0.045},
        "on_head": {}},
}

func _fit_own(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if torso != arms:
        var on := Vector3.ZERO
        if OWN_SEATS.has(arms):
            on += -(OWN_SEATS[arms]["seat"] as Vector3) + (OWN_SEATS[arms]["arms_on"].get(torso, Vector3.ZERO) as Vector3)
        if OWN_SEATS.has(torso):
            on += (OWN_SEATS[torso]["seat"] as Vector3) + (OWN_SEATS[torso]["on_arms"].get(arms, Vector3.ZERO) as Vector3)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    if rear == null or pack == torso:
        return
    var back := Vector3.ZERO
    if OWN_SEATS.has(torso):
        back += OWN_SEATS[torso]["back"].get(pack, Vector3.ZERO) as Vector3
    if OWN_SEATS.has(pack):
        back += OWN_SEATS[pack]["pack_on"].get(torso, Vector3.ZERO) as Vector3
    attachment_runtime.translate_local(rear, back)


func present_s13_pack() -> void:
    if current_for("booster") == ModularArmor.S13:
        s13_stabilizer.present(rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_S13") as Node3D,
            TRAINING_VISIBLE_FLOOR_Y, grounding_enabled)


# セラ13 重装型の肩軸は共通位置より外・上・後ろ。混成では肩ごと動かし、腕の長さは変えない。
const S13_SEAT := Vector3(0.186706, 0.114372, 0.08581)
# 胴Cは肩を内側・下・後ろへ寄せるので、その分を戻す。
const S13_ARMS_ON := {"NEON": Vector3(-0.043, 0, 0), "C": Vector3(0.216, 0.110, 0.086)}
const ARMS_ON_S13 := {
    "WHT": Vector3(-0.040, 0, 0),
    "D02": Vector3(-0.040, 0, 0),
    "ARIA": Vector3(-0.046, 0, 0),
    "VSP": Vector3(-0.047, 0, 0),
    "S04": Vector3(-0.088, 0, 0),
    "NEON": Vector3(-0.106, 0, 0),
    "S01": Vector3(-0.027, 0, 0),
    "FIN": Vector3(-0.027, 0, 0),
    "TIN": Vector3(-0.047, 0, 0),
    "KRG": Vector3(-0.031, 0, 0),
}
# 背部は共通の座に合わせて作ってあり、背中の深い自機の胴では後ろへ下げる。
const S13_BACK := Vector3(0, 0, 0.0725)
const S13_PACK_ON := {
    "WHT": Vector3(0, -0.130, -0.056),
    "D02": Vector3(0, -0.130, -0.054),
    "VSP": Vector3(0, -0.120, -0.066),
    "FIN": Vector3(0, -0.110, -0.034),
    "TIN": Vector3(0, -0.110, 0.062),
    "S01": Vector3(0, -0.040, -0.017),
    "NEON": Vector3(0, -0.025, -0.051),
    "AST": Vector3(0, -0.140, -0.030),
}
# 頭の蓋を、胴ごとの首穴の高さへ置く（Chest から見た移動）。
const S13_LID_ON := {
    "WHT": Vector3(0, -0.143, 0.037),
    "D02": Vector3(0, -0.143, 0.037),
    "ARIA": Vector3(0, -0.157, 0.037),
    "VSP": Vector3(0, -0.168, 0.037),
    "S04": Vector3(0, -0.104, 0.037),
    "NEON": Vector3(0, -0.075, -0.006),
    "S01": Vector3(0, -0.181, 0.037),
    "FIN": Vector3(0, -0.154, 0.037),
    "TIN": Vector3(0, -0.108, 0.037),
    "PAK": Vector3(0, -0.146, 0.037),
    "ORG": Vector3(0, -0.140, 0.037),
    "C": Vector3(0, -0.065, 0.037),
    "KRG": Vector3(0, -0.127, 0),
    "IVR": Vector3(0, -0.127, 0),
    "DME": Vector3(0.0, -0.127, 0.0),
    "SOH": Vector3(0.0, -0.127, 0.0),
    "RNG": Vector3(0.0, -0.175956, 0.0089),
    "MNO": Vector3(0.0, -0.161652, -0.119836),
    "SPK": Vector3(0.0, -0.208372, -0.081691),
    "TAL": Vector3(0.0, -0.343424, -0.00302),
    "BLD": Vector3(0.0, -0.187876, 0.042276),
    "WHL": Vector3(0.0, -0.104436, 0.027972),
    "HWK": Vector3(0.0, -0.1463, 0.0),
    "DOM": Vector3(0.0, -0.127, 0.0),
    "RIN": Vector3(0.0, -0.127, 0.0),
    "VAL": Vector3(0.0, -0.1507, 0.0),
    "OBS": Vector3(0.0, -0.1698, 0.0),
    "SND": Vector3(0.0, -0.13, 0.0),
    "SWF": Vector3(0.0, -0.1458, 0.0),
    "RBA": Vector3(0.0, -0.174094, 0.1068),
    "RBC": Vector3(0.0, -0.107194, -0.0376),
    "RBD": Vector3(0.0, 0.172406, -0.1132),
    "RBG": Vector3(0.0, -0.130594, 0.02),
    "RBH": Vector3(0.0, -0.203694, 0.0456),
    "LPS": Vector3(0.0, -0.248, 0.0),
    "RAI": Vector3(0.0, -0.243114, 0.06826),
    "TAR": Vector3(0.0, -0.279094, 0.0632),
    "FUJ": Vector3(0.0, -0.275794, 0.0668),
    "HKG": Vector3(0.0, -0.2118, 0.0023),
    "SUI": Vector3(0.0, -0.18, 0.03),
    "GAI": Vector3(0.0, -0.142, 0.0),
    "KAM": Vector3(0.0, -0.029, 0.0),
    "BEN": Vector3(0.0, -0.137, 0.0),
    "BAN": Vector3(0.0, -0.157, 0.0),
    "MAK": Vector3(0.0, -0.167, 0.0),
    "MAR": Vector3(0.0, -0.03, -0.04),
    "TWN": Vector3(0.0, -0.037, -0.03),
    "AST": Vector3(0, -0.198, -0.003),
    "R07": Vector3(0, 0.01, 0),
}
# 蓋の台座は首の基準より高い。他機の頭は台座の上まで持ち上げる。
const S13_DISH := 0.022
const HEAD_ON_S13 := {"KRG": 0.038}

func _fit_s13(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    if torso != ModularArmor.S13:
        if current_for("head") == ModularArmor.S13 and S13_LID_ON.has(torso):
            for lid: MeshInstance3D in available[ModularArmor.S13]["head"]:
                attachment_runtime.translate_local(lid, S13_LID_ON[torso])
        if arms == ModularArmor.S13:
            var at: Vector3 = -S13_SEAT + S13_ARMS_ON.get(torso, Vector3.ZERO)
            _s04_shoulder_shift(chest, at.x, at.y, at.z)
        if current_for("booster") == ModularArmor.S13 and S13_PACK_ON.has(torso):
            var own := chest.get_node_or_null("BOOSTER_S13") as Node3D
            if own != null:
                attachment_runtime.translate_local(own, S13_PACK_ON[torso])
        return
    if arms != ModularArmor.S13:
        var on: Vector3 = S13_SEAT + ARMS_ON_S13.get(arms, Vector3.ZERO)
        _s04_shoulder_shift(chest, on.x, on.y, on.z)
    var pack := current_for("booster")
    var rear := bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack) as Node3D
    if rear != null:
        attachment_runtime.translate_local(rear, S13_BACK)


## 重装と標準寸法の部位を組み合わせたときの座。値は各部位の接合面どうしの差（m）。
func _fit_r07(torso: String, arms: String) -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    var heavy := ModularArmor.R07_SHOULDER_BIND["Shoulder_R"] as Vector3
    var usual := ModularArmor.SHOULDER_BIND["Shoulder_R"] as Vector3
    if arms == ModularArmor.R07 and torso != ModularArmor.R07 and ModularArmor.is_modular(torso):
        var to := usual + (R07_ARMS_ON.get(torso, R07_ARMS_ON[""]) as Vector3)
        _s04_shoulder_shift(chest, to.x - heavy.x, to.y - heavy.y, to.z - heavy.z)
    elif torso == ModularArmor.R07 and arms != ModularArmor.R07 and ModularArmor.is_modular(arms):
        var at := heavy + (R07_TORSO_WITH.get(arms, R07_TORSO_WITH[""]) as Vector3)
        var own := (ModularArmor.S04_SHOULDER_BIND["Shoulder_R"] as Vector3) if arms == ModularArmor.S04 else usual
        if arms != ModularArmor.S04:
            _s04_shoulder_shift(chest, at.x - own.x, at.y - own.y, at.z - own.z)
    var pack := current_for("booster")
    var rear := (bst_anchor if pack == "C" else chest.get_node_or_null("BOOSTER_" + pack)) as Node3D
    if rear != null:
        if torso == ModularArmor.R07 and pack != ModularArmor.R07:
            attachment_runtime.translate_local(rear, R07_BACK.get(pack, R07_BACK[""]))
        elif pack == ModularArmor.R07 and torso != ModularArmor.R07:
            attachment_runtime.translate_local(rear, R07_PODS_ON.get(torso, R07_PODS_ON[""]))
    var spine := rig.get_node_or_null("Waist/Torso") as Node3D
    var legs := current_for("legs")
    if spine != null and (legs == ModularArmor.R07) != (torso == ModularArmor.R07):
        attachment_runtime.translate_local(spine, R07_LEGS_UNDER.get(torso, R07_LEGS_UNDER[""]) if legs == ModularArmor.R07 else R07_TORSO_OVER)
    var neck := chest.get_node_or_null("Neck") as Node3D
    var head := current_for("head")
    if neck != null and (head == ModularArmor.R07) != (torso == ModularArmor.R07):
        attachment_runtime.translate_local(neck, R07_HEAD_ON if head == ModularArmor.R07 else R07_NECK_FOR.get(head, R07_NECK_FOR[""]))


const R07_ARMS_ON := {"NEON": Vector3(-0.144, 0, 0), "": Vector3(0.0, 0.0, 0.0), "WHT": Vector3(-0.052, 0.0, 0.0), "D02": Vector3(-0.052, 0.0, 0.0), "VSP": Vector3(-0.031, 0.0, 0.0), "FIN": Vector3(-0.04, 0.0, 0.0), "S01": Vector3(-0.01, 0.0, 0.0), "S13": Vector3(-0.068, 0.0, 0.0), "KRG": Vector3(-0.025, 0.0, 0.0)}
const R07_TORSO_WITH := {"": Vector3(0.0, 0.0, 0.0)}
const R07_BACK := {"": Vector3(0.0, 0.15, 0.36), "WHT": Vector3(0.0, 0.15, 0.312), "D02": Vector3(0.0, 0.15, 0.312), "ARIA": Vector3(0.0, 0.15, 0.299), "VSP": Vector3(0.0, 0.15, 0.336), "S13": Vector3(0.0, 0.15, 0.228), "S01": Vector3(0.0, 0.15, 0.297), "PAK": Vector3(0.0, 0.15, 0.347), "FIN": Vector3(0.0, 0.15, 0.355)}
const R07_PODS_ON := {"": Vector3(0.0, 0.0, 0.0)}
const R07_LEGS_UNDER := {"": Vector3(0.0, 0.0, 0.0), "WHT": Vector3(0.0, -0.011, 0.0), "D02": Vector3(0.0, -0.011, 0.0), "NEON": Vector3(0.0, -0.041, 0.0), "S13": Vector3(0.0, -0.024, 0.0)}
const R07_TORSO_OVER := Vector3(0.0, 0.0, 0.0)
const R07_HEAD_ON := Vector3(0.0, 0.0, 0.0)
const R07_NECK_FOR := {"": Vector3(0.0, 0.0, 0.0), "S04": Vector3(0.0, 0.05, 0.0)}


func _s04_shoulder_shift(chest: Node3D, dx: float, dy: float, dz: float) -> void:
    for side in ["L", "R"]:
        var joint := chest.get_node_or_null("Shoulder_" + side) as Node3D
        if joint != null:
            attachment_runtime.translate_local(joint, Vector3(dx if side == "R" else -dx, dy, dz))


var _s04_link: MeshInstance3D


func _sync_s04_link() -> void:
    var needed := current_for("legs") == ModularArmor.S04 and current_for("torso") != ModularArmor.S04
    if needed and not is_instance_valid(_s04_link):
        var waist := rig.get_node_or_null("Waist") as Node3D
        if waist == null:
            return
        var donor := ModularArmor._load_scene("res://models/modular/s04_coupler.glb")
        if donor == null:
            return
        var pieces := donor.find_children("*", "MeshInstance3D", true, false)
        if not pieces.is_empty():
            _s04_link = MeshInstance3D.new()
            _s04_link.mesh = (pieces[0] as MeshInstance3D).mesh
            _s04_link.name = "S04_WaistLink"
            _s04_link.scale = Vector3(0.186, 0.204, 0.186)
            _s04_link.position = Vector3(0, 0.081, -0.013)
            _s04_link.set_meta("sera_equipment_set", ModularArmor.S04)
            _s04_link.set_meta("sera_equipment_slot", "legs")
            _s04_link.set_meta("sera_graphics_outline_category", "part")
            _s04_link.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            waist.add_child(_s04_link)
        donor.free()
    if is_instance_valid(_s04_link):
        _s04_link.visible = needed


# Use one shared slide for both tanks. Work in Chest coordinates after
# attachment_runtime.restore(), never integrate last frame's correction.
func _seat_s01_pack() -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    var rear := chest.get_node_or_null("BOOSTER_S01") as Node3D
    if rear == null:
        return
    var sweep := 0.0
    for side in ["L", "R"]:
        var shoulder := chest.get_node_or_null("Shoulder_" + side) as Node3D
        if shoulder == null:
            continue
        var upper := shoulder.get_node_or_null("UpperArm_" + side) as Node3D
        if upper == null:
            continue
        var elbow := upper.get_node_or_null("Forearm_" + side) as Node3D
        if elbow != null:
            var point := shoulder.transform * (upper.transform * elbow.position)
            sweep = maxf(sweep, smoothstep(0.105, 0.275, point.z - ModularArmor.Scrap.pack(current_for("torso"), "S01").z))
    if sweep > 0.0:
        attachment_runtime.translate_local(rear, Vector3.BACK * (0.132 * sweep))


# The long rear binders of ORG sit where the elbows swing. Slide the whole back
# straight rearward with the elbow sweep, in Chest coordinates like the S01 pack.
func _seat_org_pack() -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    var rear := chest.get_node_or_null("BOOSTER_ORG") as Node3D
    if rear == null:
        return
    var sweep := 0.0
    for side in ["L", "R"]:
        var shoulder := chest.get_node_or_null("Shoulder_" + side) as Node3D
        if shoulder == null:
            continue
        var upper := shoulder.get_node_or_null("UpperArm_" + side) as Node3D
        if upper == null:
            continue
        var elbow := upper.get_node_or_null("Forearm_" + side) as Node3D
        if elbow != null:
            var point := shoulder.transform * (upper.transform * elbow.position)
            sweep = maxf(sweep, smoothstep(0.10, 0.22, point.z - ModularArmor.Scrap.pack(current_for("torso"), "ORG").z))
    if sweep > 0.0:
        attachment_runtime.translate_local(rear, Vector3.BACK * (0.15 * sweep))


func _fit_modular_back() -> void:
    var booster := current_for("booster")
    if current_for("torso") == NeonArmor.SET:
        _fit_neon_back(booster)
        return
    if booster == "C" and is_instance_valid(bst_anchor):
        attachment_runtime.translate_local(bst_anchor, ModularArmor.BACK_CONTACT - ModularArmor.BST_STANDARD_FACE)
    elif booster in ["A", "B"]:
        var anchor := rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + booster) as Node3D
        if anchor != null:
            var origin := attachment_runtime.source_position(anchor)
            var face := origin + (ModularArmor.STOCK_BOOSTER_FACE - origin) * anchor.scale.x
            attachment_runtime.translate_local(anchor, ModularArmor.BACK_CONTACT - face)


# Rear face of the actual T10 rigid spine is 85–106 mm from Chest in
# the common mating region. The other modular torso uses the 143 mm seat.
const NEON_BACK_DELTAS := {
    "C": Vector3(0, -0.048, -0.102),
    "ARIA": Vector3(0, -0.025, -0.075),
    "VSP": Vector3(0, -0.038, -0.081),
    "R07": Vector3(0, -0.030, -0.046),
    "D02": Vector3(0, 0, -0.106),
    "WHT": Vector3(0, 0, -0.106),
    "FIN": Vector3(0, -0.025, -0.044),
    "ORG": Vector3(0, -0.025, -0.044),
    "PAK": Vector3(0, -0.025, -0.044),
}
# R07の胴は背面が標準の座より約13cm後ろ。フィンの噴射パックが埋まらない位置へ下げる。

func _fit_neon_back(booster: String) -> void:
    var anchor := bst_anchor if booster == "C" else (
        rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + booster) as Node3D)
    if anchor == null:
        return
    if NEON_BACK_DELTAS.has(booster):
        attachment_runtime.translate_local(anchor, NEON_BACK_DELTAS[booster])
    elif booster in ["A", "B"]:
        var origin := attachment_runtime.source_position(anchor)
        var face := origin + (ModularArmor.STOCK_BOOSTER_FACE - origin) * anchor.scale.x
        attachment_runtime.translate_local(anchor, Vector3(0, 0.092, 0.092) - face)


func _fit_modular_weapons() -> void:
    if HandRules.swings_greatsword(current_for("weapon_r")) or claw_equipped():
        return # Dedicated socket lives under the hand, outside Sword.
    var arms := current_for("arms")
    if arms == "C" and preview_arm_adapter != null and preview_arm_adapter.get("valid"):
        # F1 has a shallower palm. Keep these adjustments on the animated
        # mount and restore them on every pose update / change of equipment.
        if current_for("weapon_r") in ModularArmor.AMBER_SOCKET:
            var carrier := rig.get("sword_bone") as Node3D
            if carrier != null:
                var target := Vector3(0.125, -0.041, -0.015)
                var grip_pos := attachment_runtime.source_position(carrier) + carrier.basis * ModularArmor.AMBER_GRIP
                attachment_runtime.translate_local(carrier, target - grip_pos)
    if not ModularArmor.is_modular(arms):
        return
    var held_root: Node3D = rig.get("sword_bone") as Node3D
    # The shield follows its authored mount. The right grip is from the straight handle meshes in
    # Standard.bbmodel. B shares A's socket. The drawn katana has its own.
    var grip := Vector3(0.0, 4.0, 16.0) * MODEL_UNIT
    if current_for("weapon_r") in ModularArmor.AMBER_SOCKET:
        grip = ModularArmor.AMBER_GRIP
    elif HandRules.is_katana(current_for("weapon_r")):
        held_root = rig.get("katana_drawn_bone") as Node3D
        grip = Vector3(0.2, 0.2, -0.6) * MODEL_UNIT
    if is_instance_valid(held_root):
        var grip_before_attachments := attachment_runtime.source_position(held_root) + held_root.basis * grip
        attachment_runtime.translate_local(held_root, _right_grip(arms) - grip_before_attachments)


# 手の中で、右手の武器の握りを置く所
func _right_grip(arms: String) -> Vector3:
    var grip_target := ModularArmor.RIGHT_GRIP
    if arms == ModularArmor.S01:
        grip_target = Vector3(0.112, -0.068, 0.0)
    if arms == ModularArmor.FIN:
        grip_target = ModularArmor.FIN_GRIP
    if arms == ModularArmor.R07:
        grip_target = ModularArmor.R07_GRIP
    if arms == ModularArmor.ORG:
        grip_target = ModularArmor.ORG_GRIP
    if arms == ModularArmor.PAK:
        grip_target = ModularArmor.PAK_GRIP
    if arms == ModularArmor.AST:
        grip_target = ModularArmor.AST_GRIP
    if arms == ModularArmor.S13:
        grip_target = ModularArmor.S13_GRIPS.get(ModularArmor.sword_motion_set(current_for("weapon_r")), grip_target)
    if arms == ModularArmor.SUI:
        grip_target = ModularArmor.SUI_GRIP
    if arms == ModularArmor.IVR:
        grip_target = ModularArmor.IVR_GRIP
    if ModularArmor.OWN_GRIPS.has(arms):
        grip_target = ModularArmor.OWN_GRIPS[arms]
    if ModularArmor.MechSix.has(arms):
        grip_target = ModularArmor.MechSix.SETS[arms]["grip"]
    if arms in ModularArmor.Letters.IDS:
        grip_target = ModularArmor.Letters.GRIP[arms]
    if arms == ModularArmor.MAR:
        grip_target = ModularArmor.MAR_GRIP
    if arms == ModularArmor.TWN:
        grip_target = ModularArmor.TWN_GRIP
    if ModularArmor.Rabbit.SETS.has(arms):
        grip_target = ModularArmor.Rabbit.SETS[arms]["grip"]
    if ModularArmor.Scrap.has(arms):
        grip_target = ModularArmor.Scrap.GRIP[arms]
    if arms == ModularArmor.KRG:
        grip_target = ModularArmor.KRG_GRIPS.get(ModularArmor.sword_motion_set(current_for("weapon_r")), grip_target)
    if arms == ModularArmor.TIN and not HandRules.is_katana(current_for("weapon_r")):
        grip_target = ModularArmor.TIN_GRIP
    if arms == ModularArmor.S04 and not HandRules.is_katana(current_for("weapon_r")):
        grip_target = Vector3(0.139, -0.002, -0.009)
    if arms == NeonArmor.SET and not HandRules.is_katana(current_for("weapon_r")):
        grip_target = NeonArmor.SWORD_CONTACT
    return grip_target

## 刀の握りを置く所(納刀の合わせ込みが読む)
func katana_grip() -> Vector3:
    return _right_grip(current_for("arms")) if ModularArmor.is_modular(current_for("arms")) else ModularArmor.RIGHT_GRIP


func options_for(slot: String) -> Array:
    if not SLOTS.has(slot):
        return []
    var options: Array = []
    for set_id in available.keys():
        if (_opening_scrap(slot, str(set_id)) or not PrototypeCatalog.is_retired_set(slot, str(set_id))) and (
                (available[set_id] as Dictionary).get(slot, []).size() > 0):
            options.append(str(set_id))
    if slot == "weapon_r":
        # 腕の長刃。形は腕の部品なので、右手武器としての部品は持たない
        options.append_array(HandRules.LONG_BLADE_ARMS.values())
    options.sort()
    return options

func _opening_scrap(slot: String, set_id: String) -> bool:
    return opening_scrap_hands and slot in ["weapon_r", "weapon_l"] and set_id == "A"

func current_for(slot: String) -> String:
    return HandRules.effective(selected, slot)

func saved_for(slot: String) -> String:
    return str(selected.get(slot, PrototypeCatalog.default_rig_set(slot)))


# Returns a named occupant when the OTHER hand holds a two-handed
# weapon. Keep the off-hand's saved selection in the background so it
# becomes visible again when the two-handed weapon is removed.
func two_handed_blocker(slot: String) -> Dictionary:
    if slot == "booster" and HandRules.booster_mount_blocked(selected):
        var head_blocks := current_for("head") == NeonArmor.SET
        return {"owner": "head" if head_blocks else "torso",
            "set": NeonArmor.SET if head_blocks else ModularArmor.S04,
            "name": "ブースター\n接続不可"}
    if slot != "weapon_l" and slot != "weapon_r":
        return {}
    if HandRules.is_fist_arm(selected):
        return {"owner": "arms", "set": current_for("arms"), "name": "格闘腕 / 装備不可"}
    if HandRules.BLADE_ARMS.has(current_for("arms")):
        return {"owner": "arms", "set": current_for("arms"), "name": "ツインブレード腕 / 装備不可"}
    if HandRules.ENERGY_ARMS.has(current_for("arms")):
        return {"owner": "arms", "set": current_for("arms"), "name": "格闘腕 / 装備不可"}
    if HandRules.TOOL_ARMS.has(current_for("arms")):
        return {"owner": "arms", "set": current_for("arms"), "name": "道具腕 / 装備不可"}
    if HandRules.is_weapon_arm(selected):
        return {"owner": "arms", "set": HandRules.VESPA_ARMS, "name": "武器腕 / 装備・攻撃不可"}
    if slot == "weapon_l" and not HandRules.left_hand_available(selected):
        return {"owner": "arms", "set": HandRules.DAMAGED_ARMS, "name": "左腕欠損 / 使用不可"}
    if slot == "weapon_l" and not HandRules.shield_available(selected):
        return {"owner": "arms", "set": current_for("arms"), "name": "長刃腕 / 盾は装備不可"}
    var other_slot: String = "weapon_r" if slot == "weapon_l" else "weapon_l"
    var other_id: String = current_for(other_slot)
    if TWO_HANDED_WEAPON_LABELS.has(other_id):
        return {
            "owner": other_slot,
            "set": other_id,
            "name": str(TWO_HANDED_WEAPON_LABELS[other_id])
        }
    return {}


# Live visible geometry for a single equipped slot. The NEXUS overlay never
# touches cached or reserved two-handed offhand parts.
func visible_meshes_for(slot: String) -> Array:
    var pieces: Array = []
    if not SLOTS.has(slot) or not two_handed_blocker(slot).is_empty():
        return pieces
    var set_parts: Dictionary = available.get(current_for(slot), {})
    for candidate in set_parts.get(slot, []):
        if candidate is MeshInstance3D:
            var piece: MeshInstance3D = candidate as MeshInstance3D
            if piece.visible:
                pieces.append(piece)
    return pieces


# A movie may preview D02 without inventory. A persisted rig key alone
# never proves ownership; only a current, valid booster UID does.
func _owns_d02_booster() -> bool:
    return _archive_owns_d02_booster(rig.get_node_or_null("/root/SeraSave"))

static func _archive_owns_d02_booster(archive: Node) -> bool:
    if archive == null or int(archive.get("active_slot")) <= 0:
        return false
    for item: Dictionary in archive.call("get_visible_owned_prototypes", "booster"):
        if item.get("blueprint", "") == "B07" and (
                PrototypeCatalog.valid_uid(str(item.get("uid", "")), "B07")):
            return true
    return false


func select_part(slot: String, set_id: String, persist: bool = true) -> bool:
    if persist and bool(rig.get_meta("sera_screening_only", false)):
        return false
    if persist and slot == "booster" and set_id == "D02" and not _owns_d02_booster():
        return false
    if not persist and not _opening_scrap(slot, set_id):
        set_id = PrototypeCatalog.live_rig_set(slot, set_id)
    if _quad_equipment_initialized and SLOTS.has(slot):
        _ensure_quad_requested_part(slot, set_id)
    if not options_for(slot).has(set_id):
        return false
    # A user tap/programmatic equip cannot fill a two-hand occupant's
    # reserved off-hand. Non-persistent restore may recover the offhand
    # saved state invisibly without breaking the visible two-hand weapon.
    if persist and (not two_handed_blocker(slot).is_empty() or (
            not HandRules.can_equip(selected, slot, set_id))):
        return false
    # A head/arm/etc. selection may have loaded this family earlier.
    # Sample only when its legs become an actual, valid selection.
    if _quad_equipment_initialized and slot == "legs" and ModularArmor.is_modular(set_id) \
            and not bind_sole_heights.has(set_id):
        if not _append_quad_bind_foot_geometry(set_id):
            return false
    # 二重関節の配分を先に戻す。残したまま腕や脚の骨の長さを替えると、
    # 直後の restore() が前の機体の位置へ戻し、手足が離れて見える。
    split_joints.restore()
    strike_aim.restore()
    part_tuning.restore()
    attachment_runtime.restore()
    if preview_arm_adapter != null:
        preview_arm_adapter.call("restore_weapon_mounts")
    if slot == "torso":
        if r24_motion != null:
            r24_motion.restore()
        r24_motion_active = set_id == "C" and r24_motion != null and r24_motion.valid
        # Equip/restore always starts from the approved, immutable fit.
        r24_size = 105.0
        r24_neck = 120.0
        r24_shoulder_mm = Vector3(100, 0, -44)
        r24_waist_mm = Vector3(0, 4, 34)
        r24_attachment_offsets = AttachmentFit.registered_local("torso", "C")
        _fit_stock_booster_size(ModularArmor.is_modular(set_id))
    # VESPA has different shoulder, elbow and wrist pivots even within
    # the modular family. Rebind when entering or leaving that arm set.
    var change_arm_fit := slot == "arms" and current_for(slot) != set_id and (
        set_id == HandRules.VESPA_ARMS or HandRules.is_weapon_arm(selected) or ModularArmor.MechSix.changes(set_id, current_for("arms")) or
        ModularArmor.S04 in [set_id, current_for("arms")] or ModularArmor.TIN in [set_id, current_for("arms")] or
        ModularArmor.Rabbit.SETS.has(set_id) or ModularArmor.Rabbit.SETS.has(current_for("arms")) or
        ModularArmor.KRG in [set_id, current_for("arms")] or ModularArmor.IVR in [set_id, current_for("arms")] or ModularArmor.Scrap.any([set_id, current_for("arms")]) or ModularArmor.SUI in [set_id, current_for("arms")] or ModularArmor.Letters.any(set_id, current_for("arms")) or ModularArmor.MAR in [set_id, current_for("arms")] or ModularArmor.TWN in [set_id, current_for("arms")] or ModularArmor.AST in [set_id, current_for("arms")] or ModularArmor.S13 in [set_id, current_for("arms")] or
        ModularArmor.R07 in [set_id, current_for("arms")] or ModularArmor.OWN_BINDS.has(set_id) or ModularArmor.OWN_BINDS.has(current_for("arms")))
    var change_leg_fit := slot == "legs" and current_for(slot) != set_id and (
        ModularArmor.S04 in [set_id, current_for(slot)] or ModularArmor.TIN in [set_id, current_for(slot)] or
        ModularArmor.Rabbit.SETS.has(set_id) or ModularArmor.Rabbit.SETS.has(current_for(slot)) or
        ModularArmor.KRG in [set_id, current_for(slot)] or ModularArmor.AST in [set_id, current_for(slot)] or ModularArmor.IVR in [set_id, current_for(slot)] or ModularArmor.Scrap.any([set_id, current_for(slot)]) or ModularArmor.SUI in [set_id, current_for(slot)] or ModularArmor.Letters.any(set_id, current_for(slot)) or ModularArmor.MAR in [set_id, current_for(slot)] or ModularArmor.TWN in [set_id, current_for(slot)] or ModularArmor.S13 in [set_id, current_for(slot)])
    # R07 Fitは、頭と胴にも専用の骨の位置がある。
    var heavy_change := current_for(slot) != set_id and (ModularArmor.R07 in [current_for(slot), set_id]
        or ModularArmor.Scrap.any([current_for(slot), set_id]) or ModularArmor.MechSix.changes(current_for(slot), set_id)
        or ModularArmor.OWN_BINDS.has(set_id) or ModularArmor.OWN_BINDS.has(current_for(slot)))
    var tin_torso := slot == "torso" and current_for(slot) != set_id and (
        ModularArmor.Rabbit.SETS.has(set_id) or ModularArmor.Rabbit.SETS.has(current_for(slot)) or
        ModularArmor.TIN in [set_id, current_for(slot)] or ModularArmor.KRG in [set_id, current_for(slot)] or ModularArmor.AST in [set_id, current_for(slot)] or ModularArmor.IVR in [set_id, current_for(slot)] or ModularArmor.Scrap.any([set_id, current_for(slot)]) or ModularArmor.SUI in [set_id, current_for(slot)] or ModularArmor.Letters.any(set_id, current_for(slot)) or ModularArmor.MAR in [set_id, current_for(slot)] or ModularArmor.TWN in [set_id, current_for(slot)] or
        ModularArmor.S13 in [set_id, current_for(slot)])
    var neon_change := current_for(slot) != set_id and NeonArmor.SET in [current_for(slot), set_id]
    var neon_mount_change := neon_change and (slot == "arms" or (
        slot == "torso" and current_for("arms") == NeonArmor.SET))
    if ModularArmor.SLOT_BIND.has(slot) and (change_arm_fit or change_leg_fit or tin_torso or neon_change or heavy_change or
            ModularArmor.is_modular(current_for(slot)) != ModularArmor.is_modular(set_id)):
        rig.call("apply_armor_bind", slot, ModularArmor.is_modular(set_id), set_id)
    var previous_modular_mount := _uses_modular_shoulder_mount()
    selected[slot] = set_id
    if slot == "booster" and set_id != ModularArmor.S13:
        s13_stabilizer.reset()
    var fitted_modular_mount := _uses_modular_shoulder_mount()
    if change_arm_fit or neon_mount_change or previous_modular_mount != fitted_modular_mount:
        rig.call("apply_modular_shoulder_bind", fitted_modular_mount, current_for("arms"))
        ModularArmor.set_shoulder_mesh_centers(available, fitted_modular_mount)
    _apply_part_visibility()
    refresh_r24_motion()
    if slot == "head" or slot == "torso":
        update_neon_hair_clearance(0.0)
    if not bool(rig.get_meta("sera_screening_only", false)):
        integrated_thrusters.refresh(rig, available, selected)
    if slot == "legs":
        _apply_legs_grounding(set_id)
        rig.call("reset_foot_contacts")
    _sync_afterimage_visibility()
    if persist:
        _save_selection()
    return true

func _fit_stock_booster_size(modular_torso: bool) -> void:
    # The wider stock packs need space around the modular hips and pauldrons.
    # Scale at the mount; _fit_modular_back restores the front contact point.
    var size := ModularArmor.STOCK_BOOSTER_FIT_SCALE if modular_torso else 1.0
    for booster in ["A", "B"]:
        var anchor := rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + booster) as Node3D
        if anchor != null:
            anchor.scale = Vector3.ONE * size


func _uses_modular_shoulder_mount() -> bool:
    return current_for("arms") in [ModularArmor.S04, NeonArmor.SET, ModularArmor.TIN, ModularArmor.KRG, ModularArmor.AST, ModularArmor.IVR, ModularArmor.SUI, ModularArmor.GAI, ModularArmor.KAM, ModularArmor.BEN, ModularArmor.BAN, ModularArmor.MAK, ModularArmor.MAR, ModularArmor.TWN, ModularArmor.DME, ModularArmor.SOH, "RNG", "MNO", "SPK", "TAL", "BLD", "WHL", ModularArmor.S13, ModularArmor.R07, "RBA", "RBC", "RBD", "RBG", "RBH", "HKG", "RAI", "TAR", "FUJ", "LPS"] or current_for("arms") in ModularArmor.Letters.IDS or HandRules.is_weapon_arm(selected) or (
        ModularArmor.is_modular(current_for("torso")) and ModularArmor.is_modular(current_for("arms")))


const ClawArms = preload("res://scripts/sera_claw.gd")

func claw_equipped() -> bool:
    return ClawArms.is_claw(current_for("weapon_r")) and not rig.katana_noto.leads()

# クローは手の代わりに付く。手首から先の形だけを隠す。
func _hide_hands_for_claw() -> void:
    if not HandRules.replaces_hands(current_for("weapon_r")) or not HandRules.built_in_weapon(selected).is_empty():
        return
    for piece: MeshInstance3D in available.get(current_for("arms"), {}).get("arms", []):
        var node: Node = piece.get_parent()
        while node != null and node != rig:
            if "Hand_" in String(node.name) or "Fist_" in String(node.name):
                piece.visible = false
                break
            node = node.get_parent()


func _apply_part_visibility() -> void:
    _sync_s04_link()
    _sync_six_mount()
    var left_reserved: bool = not two_handed_blocker("weapon_l").is_empty()
    var right_reserved: bool = not two_handed_blocker("weapon_r").is_empty()
    for set_key in available.keys():
        var set_id: String = str(set_key)
        var parts: Dictionary = available[set_id]
        for slot_key in parts.keys():
            var slot: String = str(slot_key)
            for raw_piece in parts[slot]:
                var piece: MeshInstance3D = raw_piece
                var reserved: bool = (slot == "weapon_l" and left_reserved) \
                    or (slot == "weapon_r" and right_reserved)
                # A normal LEFT WEAPON shield was still rendered over the
                # Katana saya on Forearm_L. Two-handed occupancy suppresses
                # ALL regular opposite-hand meshes, not just the UI option.
                piece.visible = not reserved and set_id == current_for(slot)
                # 他機の胴を載せたときだけ使う腰つなぎ
                if (set_id == ModularArmor.TIN or ModularArmor.OWN_BINDS.has(set_id)) and slot == "legs" and String(piece.name).ends_with("__Link"):
                    piece.visible = piece.visible and current_for("torso") != set_id
                if set_id == ModularArmor.KRG and String(piece.name).ends_with("__Link"):
                    piece.visible = piece.visible and current_for("torso" if slot == "legs" else "legs") != ModularArmor.KRG
                if set_id == ModularArmor.S13 and String(piece.name).ends_with("__Link"):
                    piece.visible = piece.visible and current_for("torso") == NeonArmor.SET
                if ModularArmor.Rabbit.SETS.has(set_id) and String(piece.name).ends_with("__Link"):
                    piece.visible = piece.visible and (current_for("torso") != set_id if slot == "legs" else current_for("booster") == ModularArmor.S13)
                # 首の後ろの柱と管は自機の頭の時だけ、腰つなぎは丈の短い胴の時だけ使う
                if set_id == ModularArmor.PAK and "__Nape" in String(piece.name):
                    piece.visible = piece.visible and current_for("head") == ModularArmor.PAK
                if set_id == ModularArmor.PAK and String(piece.name).ends_with("__Link"):
                    piece.visible = piece.visible and current_for("torso") == NeonArmor.SET
                if set_id == NeonArmor.SET and piece.visible:
                    NeonArmor.refresh_coat(piece)
    for shield_set: String in ModularArmor.MECH_SHIELDS:
        var mechanical: Dictionary = available.get(shield_set, {})
        for shield: MeshInstance3D in mechanical.get("weapon_l", []):
            ModularArmor.seat_mechanical_shield(shield, current_for("arms"))
    _hide_hands_for_claw()
    update_katana_visibility(str(rig.get("current_clip")), float(rig.get("clip_time")))
    var katana := current_for("weapon_r") if HandRules.is_katana(current_for("weapon_r")) else "K"
    rig.twin_arms.show_katana(available.get(katana, {}).get("weapon_r", []), _katana_by_combo(), katana)


# v321: keep the THREE physical scabbard meshes visible throughout both
# Katana strikes; toggle only the TWO stowed blade and TWO drawn blade meshes.
# Use both GeometryInstance3D.transparency and visible for blade switching.
# The fourth Blockbench 24fps frame is 3/24 seconds into the first strike.
# A second Katana slash never re-sheathes between combo hits.
func _set_katana_mesh_display(piece: MeshInstance3D, display: bool) -> bool:
    if not is_instance_valid(piece):
        return false
    var next_transparency: float = 0.0 if display else 1.0
    var changed: bool = piece.visible != display or absf(
        piece.transparency - next_transparency) > 0.001
    piece.transparency = next_transparency
    piece.visible = display
    return changed


func _katana_set(piece: MeshInstance3D) -> String:
    return str(piece.get_meta("sera_equipment_set", "K"))

func _katana_drawn_at(clip_name: String, t: float) -> bool:
    return HandRules.is_katana(current_for("weapon_r")) and (
        clip_name == "Melee_katana2"
        or (clip_name in rig.KatanaNoto.CLIPS and rig.katana_noto.drawn(t))
        or (clip_name == "Melee_katana" and rig.katana_noto.held)
        or (clip_name == "Melee_katana" and t >= 3.0 / 24.0 - 0.00001))

# コンボセットを入れた刀。NEXUSと一覧の展示では、いつも鞘に納めた形で見せる
func _katana_by_combo() -> bool:
    return HandRules.is_katana(current_for("weapon_r")) and not HandRules.combo_for("K").is_empty() and not rig.has_meta("sera_nexus_static_pose_only") and not rig.katana_noto.leads()

func is_katana_drawn() -> bool:
    # Use the same visibility state the animation sampler just applied.
    # This also handles looping/clamped clip time without another sampler.
    if _katana_by_combo():
        return rig.twin_arms.katana_drawn()
    for piece in katana_drawn_meshes:
        if is_instance_valid(piece) and piece.visible:
            return true
    return false

func update_katana_visibility(clip_name: String, t: float) -> void:
    var worn := current_for("weapon_r") # 同じ支点に3本分の部品がある。装備中の刀だけを見せる
    var equipped: bool = HandRules.is_katana(worn)
    # コンボセットを入れた刀は、鞘と納めた刀だけをここで見せ、抜いた刀は sera_arms.gd が右手に持たせる
    var by_combo := _katana_by_combo()
    var drawn: bool = rig.twin_arms.katana_drawn() if by_combo else _katana_drawn_at(clip_name,t)
    var changed: bool = false
    for piece in katana_saya_meshes:
        var is_stowed_blade: bool = katana_sheathed_blade_meshes.has(piece)
        changed = _set_katana_mesh_display(
            piece, equipped and _katana_set(piece) == worn and (not is_stowed_blade or not drawn)) or changed
    for piece in katana_drawn_meshes:
        changed = _set_katana_mesh_display(piece, equipped and _katana_set(piece) == worn and drawn and not by_combo) or changed
    if changed:
        _sync_afterimage_visibility()

func set_grounding_enabled(enabled: bool) -> void:
    grounding_enabled = enabled
    if not grounding_enabled:
        # In the preview the camera fitter owns the entire rig transform.
        grounding_height_offset = 0.0
        rig.position.y = rig_original_y
        bird_grounding_render_y = rig.position.y
        return
    _apply_legs_grounding(str(selected.get("legs", "A")))

func _foot_side(piece: MeshInstance3D) -> String:
    var node: Node = piece.get_parent()
    while node != null and node != rig:
        var name: String = str(node.name).to_lower()
        if name.contains("foot"):
            if name.ends_with("_l"):
                return "L"
            if name.ends_with("_r"):
                return "R"
            return ""
        node = node.get_parent()
    return ""

func _mesh_lowest_y(piece: MeshInstance3D) -> float:
    if piece.mesh == null:
        return INF
    # Actual triangles, not the transformed eight corners of their AABB.
    # For a tilted boot the AABB extends below geometry and makes the actual
    # sole appear to hover even if the bounding box is planted.
    var cache_key: int = piece.get_instance_id()
    if not foot_vertex_cache.has(cache_key):
        var vertices := PackedVector3Array()
        for surface in range(piece.mesh.get_surface_count()):
            var arrays: Array = piece.mesh.surface_get_arrays(surface)
            if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
                vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
        foot_vertex_cache[cache_key] = vertices
    var vertices: PackedVector3Array = foot_vertex_cache[cache_key]
    if vertices.is_empty():
        return INF
    # All transforms are relative to the rig, so adjusting rig.position.y
    # does not change this measurement and create a feedback loop.
    var to_rig: Transform3D = rig.global_transform.affine_inverse() * piece.global_transform
    var sole_y: float = INF
    for vertex in vertices:
        sole_y = minf(sole_y, (to_rig * vertex).y)
    return sole_y

func _cache_bind_foot_geometry() -> void:
    foot_meshes.clear()
    foot_vertex_cache.clear()
    contact_foot_bind_positions.clear()
    bind_sole_heights.clear()
    flat_sole_offsets.clear()
    var using_modular_legs := false
    var previous_s04 := false
    var previous_neon := false
    var previous_tin := false
    var previous_krg := false
    var previous_scrap := ""
    var previous_rabbit := ""
    var previous_ivr := false
    var previous_six := ""
    var previous_letter := ""
    var previous_sui := false
    var previous_round := ""
    var previous_ast := false
    var previous_s13 := false
    var previous_heavy := false
    var previous_own := ""
    for set_key in available.keys():
        var set_id: String = str(set_key)
        var fitted := ModularArmor.is_modular(set_id)
        var s04 := set_id == ModularArmor.S04
        var neon := set_id == NeonArmor.SET
        var tin := set_id == ModularArmor.TIN
        var krg := set_id == ModularArmor.KRG
        var scrap := set_id if ModularArmor.Scrap.has(set_id) else ""
        var rabbit := set_id if ModularArmor.Rabbit.SETS.has(set_id) else ""
        var ivr := set_id == ModularArmor.IVR
        var six := set_id if ModularArmor.MechSix.has(set_id) else ""
        var letter := set_id if set_id in ModularArmor.Letters.IDS else ""
        var sui := set_id == ModularArmor.SUI
        var round_set := set_id if set_id in [ModularArmor.MAR, ModularArmor.TWN] else ""
        var ast := set_id == ModularArmor.AST
        var s13 := set_id == ModularArmor.S13
        var heavy := set_id == ModularArmor.R07
        var own := set_id if ModularArmor.OWN_BINDS.has(set_id) else ""
        if previous_six != six or previous_own != own or previous_heavy != heavy or previous_s13 != s13 or previous_scrap != scrap or previous_rabbit != rabbit or previous_ivr != ivr or previous_sui != sui or previous_letter != letter or previous_round != round_set or previous_krg != krg or previous_ast != ast or previous_tin != tin or fitted != using_modular_legs or previous_s04 != s04 or previous_neon != neon:
            rig.call("apply_armor_bind", "legs", fitted, set_id)
            previous_s04 = s04
            previous_neon = neon
            previous_tin = tin
            previous_krg = krg
            previous_scrap = scrap
            previous_rabbit = rabbit
            previous_ivr = ivr
            previous_six = six
            previous_letter = letter
            previous_sui = sui
            previous_round = round_set
            previous_ast = ast
            previous_s13 = s13
            previous_heavy = heavy
            previous_own = own
            using_modular_legs = fitted
        var side_meshes: Dictionary = {"L": [], "R": []}
        var side_min: Dictionary = {"L": INF, "R": INF}
        var sole_y: float = INF
        for part in (available[set_id] as Dictionary).get("legs", []):
            var piece: MeshInstance3D = part
            var side: String = _foot_side(piece)
            if side.is_empty():
                continue
            (side_meshes[side] as Array).append(piece)
            contact_foot_bind_positions[piece.get_instance_id()] = piece.position
            var mesh_low: float = _mesh_lowest_y(piece)
            side_min[side] = minf(float(side_min[side]), mesh_low)
            sole_y = minf(sole_y, mesh_low)
        if sole_y < INF and not (side_meshes["L"] as Array).is_empty() and not (side_meshes["R"] as Array).is_empty():
            foot_meshes[set_id] = side_meshes
            bind_sole_heights[set_id] = sole_y
            if ModularArmor.uses_standard_legs(set_id):
                var offsets: Dictionary = {}
                for side in ["L", "R"]:
                    var ankle := rig.get_node_or_null("Waist/Thigh_"+side+"/LowerLeg_"+side+"/Foot_"+side) as Node3D
                    if ankle != null and not is_inf(float(side_min[side])):
                        offsets[side] = float(side_min[side]) - rig.to_local(ankle.global_position).y
                if offsets.size() == 2:
                    flat_sole_offsets[set_id] = offsets
    if using_modular_legs:
        rig.call("apply_armor_bind", "legs", false)
    standard_sole_y = float(bind_sole_heights.get("A", 0.0))

func _capture_quad_neutral_leg_axes() -> void:
    for side: String in ["L", "R"]:
        for path: String in QUAD_LEG_AXIS_PATHS[side]:
            if _quad_neutral_leg_axes.has(path):
                continue
            var axis := rig.get_node_or_null(path) as Node3D
            if axis != null:
                _quad_neutral_leg_axes[path] = axis.transform


func _quad_neutral_ankle(side: String, set_id: String) -> Variant:
    # Same bind positions as the normal apply_armor_bind("legs") path,
    # but leave the live rig and its currently sampled pose untouched.
    var fitted: Dictionary = ModularArmor.LEG_BIND
    if set_id == ModularArmor.S04:
        fitted = ModularArmor.S04_LEG_BIND
    elif set_id == NeonArmor.SET:
        fitted = NeonArmor.Profile.LEGS_BIND
    var to_rig := Transform3D.IDENTITY
    for path: String in QUAD_LEG_AXIS_PATHS[side]:
        if not _quad_neutral_leg_axes.has(path):
            return null
        var local_axis: Transform3D = _quad_neutral_leg_axes[path]
        local_axis.origin = fitted.get(path.get_file(), local_axis.origin)
        to_rig = to_rig * local_axis
    return to_rig


func _append_quad_bind_foot_geometry(set_id: String) -> bool:
    if bind_sole_heights.has(set_id):
        return true
    var side_meshes: Dictionary = {"L": [], "R": []}
    for piece: MeshInstance3D in (available.get(set_id, {}) as Dictionary).get("legs", []):
        var side := _foot_side(piece)
        if not side.is_empty():
            (side_meshes[side] as Array).append(piece)
    var local_vertex_cache: Dictionary = {}
    var local_contact_positions: Dictionary = {}
    var side_min: Dictionary = {}
    var offsets: Dictionary = {}
    for side: String in ["L", "R"]:
        var paths: Array = QUAD_LEG_AXIS_PATHS[side]
        var ankle := rig.get_node_or_null(paths.back()) as Node3D
        var sample: Variant = _quad_neutral_ankle(side, set_id)
        if ankle == null or not sample is Transform3D:
            return false
        var ankle_rest: Transform3D = sample
        var side_low: float = INF
        for piece: MeshInstance3D in side_meshes[side]:
            # The catalog's rigid feet attach directly to the named ankle.
            # Do not fall back to measuring an unknown live subtree.
            if piece.get_parent() != ankle:
                return false
            var key := piece.get_instance_id()
            local_contact_positions[key] = piece.position
            if piece.mesh == null:
                continue
            var vertices := PackedVector3Array()
            for surface in range(piece.mesh.get_surface_count()):
                var arrays: Array = piece.mesh.surface_get_arrays(surface)
                if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
                    vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
            local_vertex_cache[key] = vertices
            var to_rig: Transform3D = ankle_rest * piece.transform
            for vertex: Vector3 in vertices:
                side_low = minf(side_low, (to_rig * vertex).y)
        if not is_finite(side_low):
            return false
        side_min[side] = side_low
        offsets[side] = side_low - ankle_rest.origin.y
    # Publish one completed set. Leave every old key and A's reference alone.
    foot_vertex_cache.merge(local_vertex_cache, false)
    contact_foot_bind_positions.merge(local_contact_positions, false)
    foot_meshes[set_id] = side_meshes
    bind_sole_heights[set_id] = minf(side_min["L"], side_min["R"])
    flat_sole_offsets[set_id] = offsets
    return true


func _apply_legs_grounding(set_id: String) -> void:
    # A baseline remains unchanged; the selected sole is aligned to A's
    # ground plane. A larger downward foot raises the model and its head.
    if not grounding_enabled:
        grounding_height_offset = 0.0
        return
    grounding_height_offset = standard_sole_y - float(
        bind_sole_heights.get(set_id, standard_sole_y))
    rig.position.y = rig_original_y + grounding_height_offset
    bird_grounding_render_y = rig.position.y

func restore_grounding_baseline() -> void:
    # v200: all combat / step / airborne poses keep v198's fixed bind offset.
    # This only changes the visible rig; NEXUS preview stays camera-fitted.
    if not grounding_enabled or rig == null:
        return
    # All non-contact poses, including bird C, use the unchanged bind offset.
    # Otherwise the last bird RUN/WAIT adjustment leaked into attack/STEP.
    rig.position.y = rig_original_y + grounding_height_offset

func smooth_bird_grounding(delta: float) -> void:
    # Unlike A/B/D, reverse-jointed C has a large changing sole envelope.
    # Follow the actual lower sole smoothly each frame, maintaining support
    # across steps without a one-frame character-root or mesh teleport.
    if not grounding_enabled or rig == null or str(selected.get("legs", "A")) != "C":
        return
    var wearer: Node3D = rig.get_parent() as Node3D
    if wearer == null or absf(wearer.global_position.y) > 0.05 \
            or bool(rig.get("jump_playback")):
        return
    var heights: Dictionary = get_active_foot_heights()
    if not heights.has("L") or not heights.has("R"):
        return
    var lowest: float = minf(float(heights["L"]), float(heights["R"]))
    if is_inf(lowest) or is_nan(lowest):
        return
    var sole_world_y: float = rig.to_global(Vector3(0.0, lowest, 0.0)).y
    var goal_y: float = rig.position.y + (TRAINING_VISIBLE_FLOOR_Y - sole_world_y)
    var blend: float = 1.0 - exp(-maxf(delta, 0.0) / BIRD_GROUND_FOLLOW_SECONDS)
    bird_grounding_render_y = lerpf(bird_grounding_render_y, goal_y, blend)
    rig.position.y = bird_grounding_render_y

func snap_grounded_sole_to_floor(allow_landing: bool = false) -> void:
    # v199: evaluate the *current animated pose*, not only the bind pose.
    # The logical Player still stays on its existing XZ plane at world Y=0.
    # This translates only Sera's visual rig; it does not modify gameplay
    # velocity, collision mask, capsule dimensions, or authoring keyframes.
    if not grounding_enabled or rig == null:
        return
    var wearer: Node3D = rig.get_parent() as Node3D
    if wearer == null:
        return
    # During an authored/debug jump, preserve actual air height. The next
    # grounded frame resumes the exact sole-plane correction automatically.
    if absf(wearer.global_position.y) > 0.05 or (
            bool(rig.get("jump_playback")) and not allow_landing):
        return
    var heights: Dictionary = get_active_foot_heights(true)
    if not heights.has("L") or not heights.has("R"):
        return
    var current_sole: float = minf(float(heights["L"]), float(heights["R"]))
    if is_inf(current_sole) or is_nan(current_sole):
        return
    # Ground plane is the top of the visible training grid. Player logical
    # height/velocity stay unchanged. The translation exactly plants one foot.
    rig.position.y = TRAINING_VISIBLE_FLOOR_Y - current_sole - wearer.global_position.y
    if str(selected.get("legs", "A")) == "C":
        bird_grounding_render_y = rig.position.y

# Restore last frame's contact-only foot translation before measuring the
# next animated pose. No player root translation or authored bone changes.
func restore_run_contact_foot_positions() -> void:
    for set_key in foot_meshes.keys():
        var sides: Dictionary = foot_meshes[set_key]
        for side in ["L", "R"]:
            for raw_piece in sides.get(side, []):
                var piece: MeshInstance3D = raw_piece
                if is_instance_valid(piece) and contact_foot_bind_positions.has(piece.get_instance_id()):
                    piece.position = contact_foot_bind_positions[piece.get_instance_id()]

# Hold the last verified RUN contact height between footstep events. This
# preserves the root/legs hierarchy and avoids one-frame shoe-only movement.
func restore_run_contact_height(delta: float = 0.0) -> void:
    if not grounding_enabled or rig == null:
        return
    if str(selected.get("legs","A")) == "C" and delta > 0.0:
        if not is_inf(run_contact_visual_y) and not is_nan(run_contact_visual_y):
            bird_grounding_render_y = lerpf(bird_grounding_render_y,run_contact_visual_y,
                1.0-exp(-clampf(delta,0.0,0.10)/0.075))
        rig.position.y = bird_grounding_render_y
    elif not is_inf(run_contact_visual_y) and not is_nan(run_contact_visual_y):
        rig.position.y = run_contact_visual_y


# R71 cycle support plane: the sampled root already includes hop and bob.
# Only move the visual rig baseline; never snap the airborne phase to ground.
func apply_bird_r71_grounding(support: float, run_mix: float, delta: float) -> void:
    if not grounding_enabled or not is_instance_valid(rig):
        return
    var wearer: Node3D = rig.get_parent_node_3d()
    if wearer == null or absf(wearer.global_position.y) > 0.05:
        return
    var floor_y: float = TRAINING_VISIBLE_FLOOR_Y-wearer.global_position.y
    var target: float = floor_y-support
    if run_mix < 0.999:
        var heights: Dictionary = get_active_foot_heights()
        if heights.has("L") and heights.has("R"):
            var low: float = minf(float(heights["L"]),float(heights["R"]))
            if not is_nan(low) and not is_inf(low):
                target = lerpf(floor_y-low,target,run_mix)
    bird_grounding_render_y = lerpf(bird_grounding_render_y,target,1.0-exp(-clampf(delta,0.0,0.10)/0.075))
    rig.position.y = bird_grounding_render_y

func reset_bird_run_grounding() -> void:
    if grounding_enabled and rig != null and str(selected.get("legs","A")) == "C":
        run_contact_visual_y = NAN
        bird_grounding_render_y = rig_original_y+grounding_height_offset

func clear_run_contact_height() -> void:
    run_contact_visual_y = NAN


func snap_run_contact_foot_to_floor(side: String) -> void:
    if not grounding_enabled or rig == null or side not in ["L", "R"]:
        return
    var wearer: Node3D = rig.get_parent() as Node3D
    if wearer == null or absf(wearer.global_position.y) > 0.05 \
            or bool(rig.get("jump_playback")):
        return
    var heights: Dictionary = get_active_foot_heights(true)
    if not heights.has("L") or not heights.has("R"):
        return
    # Use the actual minimum of BOTH visible feet at the contact frame,
    # not the shoe pivot, coarse AABB, or a time-based animation estimate.
    var lowest: float = minf(float(heights["L"]), float(heights["R"]))
    if is_inf(lowest) or is_nan(lowest):
        return
    run_contact_visual_y = TRAINING_VISIBLE_FLOOR_Y - lowest - wearer.global_position.y
    # Bird C consumes this target in restore_run_contact_height(delta);
    # the touchdown event itself must not teleport the whole visible rig.
    if str(selected.get("legs", "A")) != "C":
        rig.position.y = run_contact_visual_y


func get_grounding_height_offset() -> float:
    return grounding_height_offset

func get_standard_sole_y() -> float:
    return standard_sole_y

func get_active_flat_sole_offsets() -> Dictionary:
    return flat_sole_offsets.get(str(selected.get("legs", "A")), {})

## planted: つま先を床に着けた形で測る。機体の高さを足裏に合わせるときに使う。
func get_active_foot_heights(planted := false) -> Dictionary:
    split_joints.settle_toes(planted)
    var feet: Dictionary = foot_meshes.get(str(selected.get("legs", "A")), {})
    var result: Dictionary = {}
    for side in ["L", "R"]:
        var minimum: float = INF
        for piece in feet.get(side, []):
            minimum = minf(minimum, _mesh_lowest_y(piece))
        if minimum < INF:
            result[side] = minimum
    return result

# v227: Two-bone IK keeps BOTH B/D soles on the training floor while their
# upper body continues following the existing half-strength BOOST SLIDE pose.
# This is intentionally not a foot-mesh translation: thigh and shin rotate,
# then the authored global foot orientation is restored. The feet travel with
# the sliding character instead of locking at their previous world XZ position.
func _cache_slide_leg_chains() -> void:
    slide_leg_chains.clear()
    for side in ["L", "R"]:
        var thigh: Node3D = rig.get_node_or_null("Waist/Thigh_" + side) as Node3D
        var knee: Node3D = rig.get_node_or_null(
            "Waist/Thigh_" + side + "/LowerLeg_" + side) as Node3D
        var foot: Node3D = rig.get_node_or_null(
            "Waist/Thigh_" + side + "/LowerLeg_" + side + "/Foot_" + side) as Node3D
        if thigh == null or knee == null or foot == null:
            push_warning("SERA SLIDE IK: missing standard %s leg joint chain" % side)
            continue
        slide_leg_chains[side] = {"thigh": thigh, "knee": knee, "foot": foot}


func _solve_slide_two_bone_ik(chain: Dictionary, target: Vector3, side: String) -> void:
    var thigh: Node3D = chain["thigh"] as Node3D
    var knee: Node3D = chain["knee"] as Node3D
    var foot: Node3D = chain["foot"] as Node3D
    var hip_pos: Vector3 = thigh.global_position
    var knee_pos: Vector3 = knee.global_position
    var ankle_pos: Vector3 = foot.global_position
    var upper: float = hip_pos.distance_to(knee_pos)
    var lower: float = knee_pos.distance_to(ankle_pos)
    if upper < SLIDE_IK_MIN_CHAIN_LENGTH or lower < SLIDE_IK_MIN_CHAIN_LENGTH:
        return
    var to_goal: Vector3 = target - hip_pos
    if to_goal.length_squared() < 0.000001:
        return
    var direction: Vector3 = to_goal.normalized()
    # Clamping prevents straight-leg singularities and impossible stretches.
    var distance: float = clampf(to_goal.length(),
        absf(upper - lower) + SLIDE_IK_REACH_MARGIN,
        upper + lower - SLIDE_IK_REACH_MARGIN)
    var reachable_goal: Vector3 = hip_pos + direction * distance
    var along: float = (upper * upper + distance * distance - lower * lower) / (2.0 * distance)
    var away: float = sqrt(maxf(0.0, upper * upper - along * along))
    # Preserve the authored knee bend side rather than flipping at near-full
    # extension. A rig-relative lateral pole is the degenerate fallback.
    var pole: Vector3 = knee_pos - hip_pos
    pole -= direction * pole.dot(direction)
    if pole.length_squared() < 0.000001:
        pole = rig.global_basis * (Vector3.LEFT if side == "L" else Vector3.RIGHT)
        pole -= direction * pole.dot(direction)
    if pole.length_squared() < 0.000001:
        pole = rig.global_basis * Vector3.BACK
        pole -= direction * pole.dot(direction)
    if pole.length_squared() < 0.000001:
        return
    var desired_knee: Vector3 = hip_pos + direction * along + pole.normalized() * away
    var foot_basis: Basis = foot.global_basis
    var hip_turn := Quaternion(
        (knee_pos - hip_pos).normalized(), (desired_knee - hip_pos).normalized())
    thigh.global_basis = Basis(hip_turn) * thigh.global_basis
    var knee_after: Vector3 = knee.global_position
    var ankle_after: Vector3 = foot.global_position
    var shin_from: Vector3 = ankle_after - knee_after
    var shin_to: Vector3 = reachable_goal - knee_after
    if shin_from.length_squared() > 0.000001 and shin_to.length_squared() > 0.000001:
        var knee_turn := Quaternion(shin_from.normalized(), shin_to.normalized())
        knee.global_basis = Basis(knee_turn) * knee.global_basis
    # Undo the inherited thigh/shin twist on the shoe, preserving the authored
    # boost/slide toe angle and the actual lowest-triangle sole measurement.
    foot.global_basis = foot_basis


func apply_slide_leg_ik(weight: float = 1.0) -> void:
    var influence: float = clampf(weight, 0.0, 1.0)
    if influence <= 0.00001 or not grounding_enabled or rig == null \
            or not (str(selected.get("legs", "A")) in ["B", "D"]):
        return
    if not slide_leg_chains.has("L") or not slide_leg_chains.has("R"):
        return
    var wearer: Node3D = rig.get_parent() as Node3D
    if wearer == null or absf(wearer.global_position.y) > 0.05 or bool(rig.get("jump_playback")):
        return
    # Capture uncorrected pose BEFORE leveling shoes and moving the hip.
    var baseline_rig_y: float = rig.position.y
    var original_rotations: Dictionary = {}
    if influence < 0.99999:
        for side in ["L", "R"]:
            var chain: Dictionary = slide_leg_chains[side]
            original_rotations[side] = {
                "thigh": (chain["thigh"] as Node3D).quaternion,
                "knee": (chain["knee"] as Node3D).quaternion,
                "foot": (chain["foot"] as Node3D).quaternion
            }
    # v228: B and D have genuinely flat shoe undersides in the authoring
    # geometry (mesh-local Y constant, zero mesh rotation). Correct both
    # shoes' pitch/roll BEFORE sampling vertices and solving ankle targets;
    # v227 preserved the tilted BOOST ankle pose, causing toe/heel floating.
    # The shortest-arc rotation preserves heading as much as possible.
    for side in ["L", "R"]:
        var foot: Node3D = slide_leg_chains[side]["foot"] as Node3D
        var sole_up: Vector3 = foot.global_basis * Vector3.UP
        if sole_up.length_squared() < 0.000001:
            return
        var level_rotation := Quaternion(sole_up.normalized(), Vector3.UP)
        foot.global_basis = Basis(level_rotation) * foot.global_basis
    var soles: Dictionary = get_active_foot_heights()
    if not soles.has("L") or not soles.has("R"):
        return
    var targets: Dictionary = {}
    var needed_hip_drop: float = 0.0
    for side in ["L", "R"]:
        var sole_y: float = float(soles[side])
        if is_nan(sole_y) or is_inf(sole_y):
            return
        var chain: Dictionary = slide_leg_chains[side]
        var thigh: Node3D = chain["thigh"] as Node3D
        var knee: Node3D = chain["knee"] as Node3D
        var foot: Node3D = chain["foot"] as Node3D
        # The leveled shoe orientation is retained by the IK solver;
        # using its real lowest triangles plants the entire flat outsole.
        var sole_world_y: float = rig.to_global(Vector3(0.0, sole_y, 0.0)).y
        var goal: Vector3 = foot.global_position + Vector3.UP * (
            TRAINING_VISIBLE_FLOOR_Y - sole_world_y)
        targets[side] = goal
        var hip: Vector3 = thigh.global_position
        var reach: float = thigh.global_position.distance_to(knee.global_position) + (
            knee.global_position.distance_to(foot.global_position)) - SLIDE_IK_REACH_MARGIN
        var lateral: float = Vector2(goal.x - hip.x, goal.z - hip.z).length()
        if reach > lateral:
            var vertical_reach: float = sqrt(maxf(0.0, reach * reach - lateral * lateral))
            needed_hip_drop = maxf(needed_hip_drop, hip.y - goal.y - vertical_reach)
    # Only the visual rig moves, never CharacterBody3D or its collision.
    # The existing grounding baseline is restored at the next frame.
    var hip_drop: float = clampf(maxf(SLIDE_IK_BASE_HIP_DROP,
        needed_hip_drop + SLIDE_IK_REACH_MARGIN), 0.0, SLIDE_IK_MAX_HIP_DROP)
    rig.position.y -= hip_drop
    for side in ["L", "R"]:
        _solve_slide_two_bone_ik(slide_leg_chains[side], targets[side], side)
    # Fade the solved hip, thigh, knee and leveled foot together.
    if influence < 0.99999:
        rig.position.y = lerpf(baseline_rig_y, rig.position.y, influence)
        for side in ["L", "R"]:
            var chain: Dictionary = slide_leg_chains[side]
            var start: Dictionary = original_rotations[side]
            for joint in ["thigh", "knee", "foot"]:
                var bone: Node3D = chain[joint] as Node3D
                bone.quaternion = (start[joint] as Quaternion).slerp(
                    bone.quaternion, influence).normalized()


func sync_afterimages() -> void:
    _sync_afterimage_visibility()

func _collect_original_meshes(root: Node) -> void:
    for child in root.get_children():
        if child is MeshInstance3D:
            var slot: String = _slot_for_bone(child.get_parent())
            var katana_role: String = _katana_role(child.get_parent())
            if not katana_role.is_empty():
                if not child.has_meta("sera_equipment_set"):
                    child.set_meta("sera_equipment_set", "K")
                _add_mesh(_katana_set(child), "weapon_r", child)
                if katana_role == "drawn":
                    katana_drawn_meshes.append(child)
                else:
                    katana_saya_meshes.append(child)
                    if katana_role == "stowed_blade":
                        katana_sheathed_blade_meshes.append(child)
            elif bool(child.get_meta("sera_bird_leg", false)):
                # Existing reverse-jointed lower body now occupies C, freeing
                # D for the new complete standard-skeleton lower-body set.
                _add_mesh("C", "legs", child)
            elif not slot.is_empty() and child.name != "Swordeffect":
                _add_mesh("A", slot, child)
        else:
            _collect_original_meshes(child)

func _katana_role(node: Node) -> String:
    var parent: Node = node
    while parent != null and parent != rig:
        var group_name: String = str(parent.name).to_lower()
        if group_name == "katana_r_nukimi":
            return "drawn"
        if group_name == "katana_r_saya":
            return "stowed_blade"
        if group_name.begins_with("katana_"):
            return "saya"
        parent = parent.get_parent()
    return ""

func _add_mesh(set_id: String, slot: String, mesh: MeshInstance3D) -> void:
    if not available.has(set_id):
        available[set_id] = {}
    var parts: Dictionary = available[set_id]
    if not parts.has(slot):
        parts[slot] = []
    (parts[slot] as Array).append(mesh)

func _read_model() -> Dictionary:
    # Live Blockbench files work in the Android editor. Exported games use
    # the embedded snapshot generated by tools/rebuild_equipment_data.py.
    if FileAccess.file_exists(LIVE_SOURCE):
        var current: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIVE_SOURCE))
        if current is Dictionary:
            return current
    var backup: Variant = JSON.parse_string(EMBEDDED_SOURCE.get_json())
    return backup if backup is Dictionary else {}

# Head C is authored and exported independently of A/B equipment.
# Preserve its original Waist3/Torso3/Chest3/Neck3/Head3 pivots.
func _read_head_c() -> Dictionary:
    if FileAccess.file_exists(HEAD_C_SOURCE):
        var live: Variant = JSON.parse_string(FileAccess.get_file_as_string(HEAD_C_SOURCE))
        if live is Dictionary and live.has("groups") and live.has("outliner"):
            return live
    var embedded: Variant = JSON.parse_string(HEAD_C_EMBEDDED.get_json())
    return embedded if embedded is Dictionary else {}


func _install_head_c() -> void:
    var data: Dictionary = _read_head_c()
    var roots: Array = data.get("outliner", [])
    if roots.size() != 1 or data.get("elements", []).size() != 2:
        push_error("SERA Head C: expected one authored root and two meshes")
        return
    var base_root: Node3D = null
    for child in rig.get_children():
        if child is Node3D and child.has_meta("bb_origin"):
            base_root = child
            break
    if base_root == null:
        push_error("SERA Head C: base waist pivot is missing")
        return
    var groups: Dictionary = {}
    var elements: Dictionary = {}
    for group in data.get("groups", []):
        if group is Dictionary:
            groups[str(group.get("uuid", ""))] = group
    for mesh in data.get("elements", []):
        if mesh is Dictionary:
            elements[str(mesh.get("uuid", ""))] = mesh
    _attach_group_meshes(roots[0], base_root, groups, elements, "C")
    var imported: Array = (available.get("C", {}) as Dictionary).get("head", [])
    if imported.size() != 2:
        push_error("SERA Head C: missing imported head meshes (%d/2)" % imported.size())


# A standalone Blockbench author source has six root meshes and no
# skeleton folders. Mount them under A's actual animated Head pivot; this
# preserves every existing clip, HEAD A/B/C, Neck and afterimage visibility.
func _read_camera_eye_head() -> Dictionary:
    if FileAccess.file_exists(CAMERA_EYE_HEAD_SOURCE):
        var live: Variant = JSON.parse_string(
            FileAccess.get_file_as_string(CAMERA_EYE_HEAD_SOURCE))
        if live is Dictionary and not live.get("elements", []).is_empty() \
                and not live.get("textures", []).is_empty():
            return live
    var embedded: Variant = JSON.parse_string(CAMERA_EYE_HEAD_EMBEDDED.get_json())
    return embedded if embedded is Dictionary else {}


func _install_camera_eye_head() -> void:
    var data: Dictionary = _read_camera_eye_head()
    var elements: Array = data.get("elements", [])
    var textures: Array = data.get("textures", [])
    if elements.is_empty() or textures.is_empty() or not textures[0] is Dictionary:
        push_warning("SERA Camera Eye: source mesh or texture missing")
        return
    var head: Node3D = rig.get_node_or_null("Waist/Torso/Chest/Neck/Head") as Node3D
    if head == null or not head.has_meta("bb_origin"):
        push_error("SERA Camera Eye: animated A Head pivot unavailable")
        return
    var texture_spec: Dictionary = textures[0]
    var source: String = str(texture_spec.get("source", ""))
    if not source.begins_with("data:image/png;base64,"):
        push_error("SERA Camera Eye: expected embedded PNG texture")
        return
    var png: PackedByteArray = Marshalls.base64_to_raw(source.substr(
        "data:image/png;base64,".length()))
    var image := Image.new()
    if image.load_png_from_buffer(png) != OK or image.get_width() <= 0 \
            or image.get_height() <= 0:
        push_error("SERA Camera Eye: invalid embedded PNG")
        return
    var color_texture: ImageTexture = ImageTexture.create_from_image(image)
    var uv_x: float = 96.0 / float(image.get_width())
    var uv_y: float = 32.0 / float(image.get_height())

    var pivot := Node3D.new()
    pivot.name = "CameraEyeHeadD"
    var original_head: Vector3 = head.get_meta("bb_origin", Vector3.ZERO)
    pivot.position = (CAMERA_EYE_TARGET_CENTER -
        CAMERA_EYE_AUTHOR_CENTER * CAMERA_EYE_HEAD_SCALE - original_head) * MODEL_UNIT
    pivot.scale = Vector3.ONE * CAMERA_EYE_HEAD_SCALE
    head.add_child(pivot)
    var imported: Array[MeshInstance3D] = []
    for raw_element in elements:
        if not raw_element is Dictionary:
            push_error("SERA Camera Eye: non-mesh element")
            pivot.queue_free()
            return
        var element: Dictionary = raw_element.duplicate(true)
        if not element.has("vertices") or not element.has("faces"):
            push_error("SERA Camera Eye: malformed authored mesh")
            pivot.queue_free()
            return
        # _make_mesh converts UVs against the standard 96x32 atlas.
        # Rescale the authored 16x16 UVs without changing their original file.
        for face_value in (element["faces"] as Dictionary).values():
            var face: Dictionary = face_value
            var uv: Dictionary = face.get("uv", {})
            for vertex_key in uv.keys():
                var coord: Array = uv[vertex_key]
                uv[vertex_key] = [float(coord[0]) * uv_x, float(coord[1]) * uv_y]
        var piece: MeshInstance3D = rig.call("_make_mesh", element)
        if piece == null:
            push_error("SERA Camera Eye: mesh triangulation failed")
            pivot.queue_free()
            return
        piece.name = "D_CameraEye_" + str(imported.size()) + "_" + str(
            raw_element.get("name", "Mesh"))
        piece.position = _v3(raw_element.get("origin", [0, 0, 0])) * MODEL_UNIT
        piece.quaternion = rig.call("_blockbench_rotation",
            _v3(raw_element.get("rotation", [0, 0, 0])))
        var material: StandardMaterial3D = (
            piece.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
        material.albedo_color = Color.WHITE
        material.albedo_texture = color_texture
        material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
        piece.material_override = material
        piece.set_meta("sera_equipment_set", "D")
        pivot.add_child(piece)
        piece.visible = false
        imported.append(piece)
    for piece in imported:
        _add_mesh("D", "head", piece)


func _install_grave_head() -> void:
    var head: Node3D = rig.get_node_or_null("Waist/Torso/Chest/Neck/Head") as Node3D
    if head == null:
        return
    var grave_parts: Array[MeshInstance3D] = GRAVE_HEAD.instantiate(head)
    for piece in grave_parts:
        _add_mesh("E", "head", piece)
    if grave_parts.is_empty():
        return
    var standard_parts: Array = (available.get("A", {}) as Dictionary).get("head", [])
    var ref_box: AABB = _head_local_bounds(head, standard_parts)
    var source_box: AABB = _head_local_bounds(head, grave_parts)
    if ref_box.size.x <= 0.0 or ref_box.size.y <= 0.0 or ref_box.size.z <= 0.0 or (
            source_box.size.x <= 0.0 or source_box.size.y <= 0.0 or source_box.size.z <= 0.0):
        push_warning("SERA H05: cannot normalize head bounds")
        return
    # H05 intake: uniform A-bounds normalization, then 135% about the shared centre.
    var ratios: Vector3 = ref_box.size / source_box.size
    var fit: float = minf(ratios.x, minf(ratios.y, ratios.z)) * 1.35
    var pivot: Node3D = grave_parts[0].get_parent() as Node3D
    pivot.scale = Vector3.ONE * fit
    pivot.position = ref_box.get_center() - source_box.get_center() * fit


func _head_local_bounds(head: Node3D, parts: Array) -> AABB:
    var lo := Vector3(INF, INF, INF)
    var hi := Vector3(-INF, -INF, -INF)
    var inv: Transform3D = head.global_transform.affine_inverse()
    for piece in parts:
        if not piece is MeshInstance3D or piece.mesh == null:
            continue
        var local: Transform3D = inv * piece.global_transform
        var bounds: AABB = piece.mesh.get_aabb()
        for i in range(8):
            var point: Vector3 = local * bounds.get_endpoint(i)
            lo = lo.min(point)
            hi = hi.max(point)
    if is_inf(lo.x):
        return AABB()
    return AABB(lo, hi - lo)


func _install_alternative_sets(data: Dictionary) -> void:
    var groups: Dictionary = {}
    for raw_group in data.get("groups", []):
        if raw_group is Dictionary:
            groups[str(raw_group.get("uuid", ""))] = raw_group
    var elements: Dictionary = {}
    for raw_mesh in data.get("elements", []):
        if raw_mesh is Dictionary:
            elements[str(raw_mesh.get("uuid", ""))] = raw_mesh
    var roots: Array = []
    for entry in data.get("outliner", []):
        if not entry is Dictionary:
            continue
        var group: Dictionary = groups.get(str(entry.get("uuid", "")), {})
        if _simple_name(str(group.get("name", ""))).begins_with("set"):
            var wrapped: Dictionary = _find_character_root(entry, groups)
            if not wrapped.is_empty():
                roots.append(wrapped)
        elif _is_character_root(entry, groups):
            roots.append(entry)
    if roots.size() < 2:
        return
    var base_root: Node3D = null
    for child in rig.get_children():
        if child is Node3D and child.has_meta("bb_origin"):
            base_root = child
            break
    if base_root == null:
        push_warning("SERA equipment: base root unavailable")
        return
    for index in range(1, mini(roots.size(), 26)):
        var letter: String = String.chr(65 + index)
        var entry: Dictionary = roots[index]
        _attach_group_meshes(entry, base_root, groups, elements, letter)
        if not available.has(letter):
            push_warning("SERA equipment set %s has no matching meshes" % letter)

# v194: LOWER BODY D comes only from the normalized 12-mesh standard-leg asset.
# The combined Waist3 root is also used for HEAD C, so it must not install a
# second copy of the legs. Export builds use the embedded equivalent.
func _read_standard_lower_body_d() -> Dictionary:
    if FileAccess.file_exists(LOWER_BODY_D_SOURCE):
        var live: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOWER_BODY_D_SOURCE))
        if live is Dictionary and live.has("groups") and live.has("elements") and live.has("outliner"):
            return live
        push_warning("SERA lower body D: invalid live model, using embedded copy")
    var fallback: Variant = JSON.parse_string(LOWER_BODY_D_EMBEDDED.get_json())
    return fallback if fallback is Dictionary else {}


# The combined authoring model contains the temporary BOOSTER under A Chest.
# It is a separate equipment slot and follows Chest even if TORSO=B is selected.
func _find_outliner_group(entry: Dictionary, groups: Dictionary, name: String) -> Dictionary:
    var group: Dictionary = groups.get(str(entry.get("uuid", "")), {})
    if str(group.get("name", "")) == name:
        return entry
    for child in entry.get("children", []):
        if child is Dictionary:
            var found: Dictionary = _find_outliner_group(child, groups, name)
            if not found.is_empty():
                return found
    return {}

func _install_back_booster_placeholder(data: Dictionary) -> void:
    var roots: Array = data.get("outliner", [])
    if roots.is_empty() or not roots[0] is Dictionary:
        return
    var groups: Dictionary = {}
    var elements: Dictionary = {}
    for group in data.get("groups", []):
        if group is Dictionary:
            groups[str(group.get("uuid", ""))] = group
    for element in data.get("elements", []):
        if element is Dictionary:
            elements[str(element.get("uuid", ""))] = element
    var a_chest_entry: Dictionary = _find_outliner_group(roots[0], groups, "Chest")
    if a_chest_entry.is_empty():
        push_warning("SERA booster: A Chest authoring group is missing")
        return
    var booster_entry: Dictionary = _find_outliner_group(a_chest_entry, groups, "BOOSTER")
    if booster_entry.is_empty():
        return
    var chest_bone: Node3D = rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest_bone == null or not chest_bone.has_meta("bb_origin"):
        push_warning("SERA booster: A Chest runtime pivot is missing")
        return
    var chest_origin: Vector3 = chest_bone.get_meta("bb_origin", Vector3.ZERO)
    for set_id in ["A", "B"]:
        _attach_back_booster_group(booster_entry, chest_bone,
            chest_origin, groups, elements, set_id)

# B03 shares the accepted GLB and Chest-local fit with Equipment Intake.
func _install_bst_booster() -> void:
    var chest := rig.get_node_or_null("Waist/Torso/Chest") as Node3D
    if chest == null:
        return
    var model: Node3D = null
    if ResourceLoader.exists(BST_MODEL_PATH, "PackedScene"):
        var packed: PackedScene = ResourceLoader.load(BST_MODEL_PATH, "PackedScene") as PackedScene
        if packed != null:
            model = packed.instantiate() as Node3D
    if model == null and FileAccess.file_exists(BST_MODEL_PATH):
        var document: GLTFDocument = GLTFDocument.new()
        var state: GLTFState = GLTFState.new()
        var result: Error = document.append_from_file(BST_MODEL_PATH, state)
        if result == OK:
            model = document.generate_scene(state) as Node3D
    if model == null:
        push_warning("SERA BST: optional booster model unavailable; other equipment remains enabled")
    if model == null:
        return
    bst_anchor = Node3D.new()
    bst_anchor.name = "BST_S01"
    # Authored chest-local socket: ([0,20,4] - [0,20,0]) * MODEL_UNIT.
    # It must exist independently of the retired A/B pack meshes.
    bst_mount_position = Vector3(0.0, 0.0, 4.0 * MODEL_UNIT)
    chest.add_child(bst_anchor)
    bst_anchor.add_child(model)
    # Match the original R03 intake: Blender rear maps to Godot -Z.
    model.rotation.y = PI
    model.set_meta("sera_graphics_outline_category", "part")
    set_bst_fit(BST_SIZE_PERCENT, BST_OFFSET_MM)
    for raw in model.find_children("*", "MeshInstance3D", true, false):
        var piece := raw as MeshInstance3D
        if piece == null or piece.mesh == null:
            continue
        piece.set_meta("sera_equipment_slot", "booster")
        piece.set_meta("sera_equipment_set", "C")
        piece.set_meta("sera_graphics_outline_category", "part")
        piece.set_meta("sera_paint_region_id", String(model.get_path_to(piece)))
        # R03 GLB has one material surface per authored element.
        if piece.mesh.get_surface_count() == 1:
            var material := piece.get_active_material(0)
            if material is StandardMaterial3D:
                piece.material_override = material
                piece.set_meta("sera_paint_material_id", "native")
        piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        piece.visible = false
        _add_mesh("C", "booster", piece)
    # The rear openings are not propulsion FX emitters. Reuse the standard
    # visual exhaust only at the two lower rims. A separate FX hinge avoids
    # rotating the authored fixed mesh when the standard effect steers.
    for side in ["L", "R"]:
        var nozzle := model.find_child("Lower_Thruster_" + side, true, false) as Node3D
        if nozzle == null:
            continue
        var pivot := Node3D.new()
        pivot.name = "BST_Thruster_" + side + "_FXPivot"
        bst_anchor.add_child(pivot)
        # R03 housing extends to local Blender z=-0.051 (glTF y=-0.051).
        pivot.position = bst_anchor.to_local(nozzle.to_global(Vector3(0, -0.052, 0)))
        var fx: Node3D = BACK_THRUSTER_FX.new()
        fx.name = "ExhaustFX"
        pivot.add_child(fx)
        if not back_thruster_effects.has("C"):
            back_thruster_effects["C"] = []
        (back_thruster_effects["C"] as Array).append(fx)

func _quad_starting_modular_families() -> Variant:
    if not rig.has_meta("sera_quad_restore_request"):
        return null # The standard installer still visits every source.
    var request: Dictionary = rig.get_meta("sera_quad_restore_request")
    var families: Array[String] = []
    for slot in SLOTS:
        var default_set := PrototypeCatalog.default_rig_set(slot)
        var selected_set := PrototypeCatalog.live_rig_set(slot, str(request.get(slot, default_set)))
        for family: String in [default_set, selected_set]:
            if ModularArmor.is_modular(family) and not families.has(family):
                families.append(family)
    return families


func _finish_modular_family(set_id: String) -> void:
    match set_id:
        "ARIA":
            _install_modular_exhaust("ARIA", Vector3(0.21, 0.30, 0.40) - ModularArmor.BACK_SOCKET)
        "VSP":
            _install_modular_exhaust("VSP", Vector3(0.0993, 0.2157, 0.252))
        ModularArmor.S01:
            _install_modular_exhaust(ModularArmor.S01, Vector3(0.46, 0.064, 0.252))
        ModularArmor.FIN:
            _install_modular_exhaust(ModularArmor.FIN, Vector3(0.129, -0.02, 0.05))
        ModularArmor.ORG:
            _install_modular_exhaust(ModularArmor.ORG, Vector3(0.195, 0.0135, 0.089))
        "RBA", "RBC", "RBD", "RBG", "RBH", "LPS":
            _install_rabbit_exhaust(set_id)
        ModularArmor.SUI:
            _install_modular_exhaust(ModularArmor.SUI, Vector3(0.135, -0.086, 0.06))
        "RNG":
            _install_modular_exhaust("RNG", Vector3(0.362684, 0.271337, 0.028531))
        "TAL":
            _install_modular_exhaust("TAL", Vector3(0.03, 0.387846, 0.348673))
        ModularArmor.SOH:
            _install_modular_exhaust(ModularArmor.SOH, Vector3(0.279, 0.104, 0.023))
        ModularArmor.PAK:
            _install_modular_exhaust(ModularArmor.PAK, Vector3(0.137, -0.045, 0.15))
        ModularArmor.KRG:
            if krg_pack.setup(rig, self, available.get(ModularArmor.KRG, {}).get("booster", [])):
                var krg_fx: Array = []
                for nozzle: Node3D in krg_pack.emitters:
                    var fx: Node3D = BACK_THRUSTER_FX.new()
                    fx.name = "ExhaustFX"
                    nozzle.add_child(fx)
                    krg_fx.append(fx)
                back_thruster_effects[ModularArmor.KRG] = krg_fx
        ModularArmor.GAI:
            _install_scrap_exhaust(ModularArmor.GAI, [Vector3(-0.237, 0.1, 0.05), Vector3(0.237, 0.1, 0.05)])
        ModularArmor.KAM:
            _install_scrap_exhaust(ModularArmor.KAM, [Vector3(-0.5, 0.734, -0.063)])
        ModularArmor.BEN:
            _install_scrap_exhaust(ModularArmor.BEN, [Vector3(-0.367, 0.493, -0.024), Vector3(-0.27, 0.4, -0.05)])
        ModularArmor.MAK:
            _install_scrap_exhaust(ModularArmor.MAK, [Vector3(0.429, 0.015, 0.167)])
        ModularArmor.AST:
            if ast_pack.setup(rig, self, available.get(ModularArmor.AST, {}).get("booster", [])):
                var ast_fx: Array = []
                for nozzle: Node3D in ast_pack.emitters:
                    var fx: Node3D = BACK_THRUSTER_FX.new()
                    fx.name = "ExhaustFX"
                    nozzle.add_child(fx)
                    ast_fx.append(fx)
                back_thruster_effects[ModularArmor.AST] = ast_fx
        ModularArmor.S13:
            if s13_stabilizer.bind(available.get(ModularArmor.S13, {}).get("booster", [])):
                # Rear mouths of the two side thrusters of the heavy pack.
                _install_modular_exhaust(ModularArmor.S13, Vector3(0.2685, 0.0038, 0.036))


func _ensure_quad_requested_part(slot: String, set_id: String) -> void:
    if PrototypeCatalog.is_retired_set(slot, set_id) or not (available.get(set_id, {}) as Dictionary).get(slot, []).is_empty():
        return
    if slot == "head" and set_id == "E":
        var warm_grave := GRAVE_HEAD.begin_combat_detail_load()
        _install_grave_head()
        if warm_grave:
            GRAVE_HEAD.finish_combat_detail_load()
    elif ModularArmor.is_modular(set_id) and slot in ModularArmor.REQUIRED[set_id]:
        ModularArmor.install(rig, _add_mesh, [set_id])
        if not available.has(set_id):
            return # An invalid/missing resource is not an equip choice.
        split_joints.setup(rig, self)
        _finish_modular_family(set_id)
        ModularArmor.set_shoulder_mesh_centers(available, _uses_modular_shoulder_mount())
    else:
        return
    if not available.has(set_id):
        return
    # The canonical synchronous surface pass reads this table. Give it only
    # the new family, so already-equipped paint/wear is never reinitialized.
    var all_equipment := available
    var just_loaded: Dictionary = {}
    just_loaded[set_id] = all_equipment[set_id]
    available = just_loaded
    EquipmentSurfaceStyle.apply_to_rig(rig)
    available = all_equipment


func _install_modular_armor() -> void:
    part_tuning.setup(rig, self)
    strike_aim.setup(rig.get("bones"))
    var aria_installed := ModularArmor.install(rig, _add_mesh, _quad_starting_modular_families())
    split_joints.setup(rig, self)
    if aria_installed:
        _finish_modular_family("ARIA")
    _finish_modular_family("VSP")
    _finish_modular_family(ModularArmor.S01)
    _finish_modular_family(ModularArmor.FIN)
    _finish_modular_family(ModularArmor.ORG)
    _finish_modular_family(ModularArmor.PAK)
    _finish_modular_family("RNG")
    _finish_modular_family("TAL")
    _finish_modular_family(ModularArmor.SUI)
    _finish_modular_family(ModularArmor.SOH)
    _finish_modular_family(ModularArmor.KRG)
    _finish_modular_family(ModularArmor.AST)
    _finish_modular_family(ModularArmor.GAI)
    _finish_modular_family(ModularArmor.KAM)
    _finish_modular_family(ModularArmor.BEN)
    _finish_modular_family(ModularArmor.MAK)
    _finish_modular_family(ModularArmor.S13)
    # The shipped movie keeps its dedicated B07 material and animated effects.
    var d02_rear: Node3D = null
    if not bool(rig.get_meta("sera_screening_only", false)):
        d02_rear = ModularArmor.install_d02_booster(rig, _add_mesh)
    if d02_rear != null:
        var fx_pair: Array = []
        for port_name in ModularArmor.D02_PORTS:
            # BackThrusterFX steers its own parent. Never rotate the GLB socket.
            var pivot := Node3D.new()
            pivot.name = "FXPivot"
            d02_rear.get_node(port_name).add_child(pivot)
            var fx: Node3D = BACK_THRUSTER_FX.new()
            fx.name = "ExhaustFX"
            pivot.add_child(fx)
            fx_pair.append(fx)
        back_thruster_effects["D02"] = fx_pair
    if not bool(rig.get_meta("sera_screening_only", false)):
        var white_rear := ModularArmor.install_white_booster(rig, _add_mesh)
        if white_rear != null:
            var white_fx: Array = []
            for port_name in ModularArmor.WHITE_PORTS:
                var pivot := Node3D.new()
                pivot.name = "FXPivot"
                white_rear.get_node(port_name).add_child(pivot)
                var fx: Node3D = BACK_THRUSTER_FX.new()
                fx.name = "ExhaustFX"
                pivot.add_child(fx)
                white_fx.append(fx)
            back_thruster_effects["WHT"] = white_fx
    var modular_left_hand := rig.get_node_or_null(AttachmentRuntime.PATHS["weapon_l"]) as Node3D
    if modular_left_hand != null:
        modular_shield = modular_left_hand.get_node_or_null("Shield") as Node3D


# The twin rear housings carry the same boost effect and timing as A.
# 廃材機の噴き出し口。左右が同じ形ではないので、口の位置を1つずつ渡す。
func _install_scrap_exhaust(set_id: String, points: Array) -> void:
    var rear := rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + set_id) as Node3D
    if rear == null:
        return
    var emitters: Array = []
    for point: Vector3 in points:
        var nozzle := Node3D.new()
        nozzle.name = "%s_Nozzle_%d" % [set_id, emitters.size()]
        nozzle.position = point
        rear.add_child(nozzle)
        var fx: Node3D = BACK_THRUSTER_FX.new()
        fx.name = "ExhaustFX"
        nozzle.add_child(fx)
        emitters.append(fx)
    back_thruster_effects[set_id] = emitters


func _install_modular_exhaust(set_id: String, offset: Vector3) -> void:
    var rear := rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_" + set_id) as Node3D
    if rear == null:
        return
    var emitters: Array = []
    for side in [-1.0, 1.0]:
        # Exhaust steers its parent nozzle, so give each side an FX pivot.
        # The rear equipment's mating frame must keep its authored basis.
        var nozzle := Node3D.new()
        nozzle.name = set_id + ("_Nozzle_L" if side < 0.0 else "_Nozzle_R")
        nozzle.position = Vector3(side * offset.x, offset.y, offset.z)
        rear.add_child(nozzle)
        var fx: Node3D = BACK_THRUSTER_FX.new()
        fx.name = "ExhaustFX"
        nozzle.add_child(fx)
        emitters.append(fx)
    back_thruster_effects[set_id] = emitters


func set_bst_fit(size_percent: float, offset_mm: Vector3) -> void:
    if not is_instance_valid(bst_anchor):
        return
    # Translation is not multiplied by the part's uniform size.
    bst_anchor.position = bst_mount_position + Vector3(offset_mm.x, offset_mm.y, -offset_mm.z) / 1000.0
    bst_anchor.scale = Vector3.ONE * clampf(size_percent, 25.0, 400.0) / 100.0

func _attach_back_booster_group(entry: Dictionary, parent: Node3D, parent_origin: Vector3,
        groups: Dictionary, elements: Dictionary, set_id: String) -> void:
    var group: Dictionary = groups.get(str(entry.get("uuid", "")), {})
    if group.is_empty():
        return
    var group_origin: Vector3 = _v3(group.get("origin", [0, 0, 0]))
    var pivot := Node3D.new()
    pivot.name = str(group.get("name", "BOOSTER")) + "_" + set_id
    # Blockbench group origins are absolute authoring-space positions. Each
    # child local transform must be measured from its immediate parent's Pivot.
    pivot.position = (group_origin - parent_origin) * MODEL_UNIT
    pivot.quaternion = rig.call("_blockbench_rotation",
        _v3(group.get("rotation", [0, 0, 0])))
    parent.add_child(pivot)
    for child in entry.get("children", []):
        if child is Dictionary:
            _attach_back_booster_group(child, pivot, group_origin, groups, elements, set_id)
        elif child is String and elements.has(child):
            var element: Dictionary = elements[child]
            if not element.has("vertices") or not element.has("faces"):
                continue
            var piece: MeshInstance3D = rig.call("_make_mesh", element)
            if piece == null:
                continue
            piece.name = set_id + "_" + str(element.get("name", "BoosterMesh"))
            piece.position = (_v3(element.get("origin", [0, 0, 0])) - group_origin) * MODEL_UNIT
            piece.quaternion = rig.call("_blockbench_rotation",
                _v3(element.get("rotation", [0, 0, 0])))
            var authored_name: String = str(element.get("name", ""))
            var mat: StandardMaterial3D = piece.material_override as StandardMaterial3D
            if mat != null:
                var steel: StandardMaterial3D = mat.duplicate() as StandardMaterial3D
                steel.albedo_texture = null
                if set_id == "B":
                    # Heavy booster is red only. Keep dark nozzle interiors and
                    # baked steel facets; no red global material or FX tint.
                    steel.albedo_color = Color("#5e2028") if authored_name.ends_with("_Inner") else (
                        Color("#a9343b") if authored_name.ends_with("_Outer") else Color("#ec4a4e"))
                if set_id == "A":
                    steel.albedo_color = Color("#141e2a") if authored_name.ends_with("_Inner") else (
                        Color("#48535f") if authored_name.ends_with("_Outer") else Color("#77818b"))
                piece.material_override = steel
            piece.set_meta("sera_equipment_set", set_id)
            # v205 mistakenly added pieces to the *parent*, bypassing the
            # pivot translation. Attach under the authoring group itself.
            pivot.add_child(piece)
            piece.visible = false
            _add_mesh(set_id, "booster", piece)
    if str(group.get("name", "")).begins_with("Thruster_"):
        _add_back_thruster_effect(pivot, group, entry, elements, set_id)


# Anchor flames on the authored OUTER nozzle rim, not on a hard-coded pivot.
# Re-editing any nozzle group origin in Blockbench keeps the nozzle and flame
# together. Local +Z is the rectangular exhaust's outward axis.
func _add_back_thruster_effect(pivot: Node3D, group: Dictionary,
        entry: Dictionary, elements: Dictionary, set_id: String) -> void:
    var side_name: String = str(group.get("name", ""))
    var outer: Dictionary = {}
    for child in entry.get("children", []):
        if child is String:
            var candidate: Dictionary = elements.get(child, {})
            if str(candidate.get("name", "")) == side_name + "_Outer":
                outer = candidate
                break
    if outer.is_empty():
        push_warning("SERA booster: missing authored nozzle rim %s" % side_name)
        return
    var far_z: float = -INF
    for vertex in (outer.get("vertices", {}) as Dictionary).values():
        var position: Vector3 = _v3(vertex)
        far_z = maxf(far_z, position.z)
    if is_inf(far_z):
        return
    var author_rim: Vector3 = _v3(outer.get("origin", [0, 0, 0]))
    author_rim.z += far_z + 0.08  # 0.08 Blockbench units outside the metal.
    var fx: Node3D = BACK_THRUSTER_FX.new()
    fx.name = side_name + "_ExhaustFX"
    fx.position = (author_rim - _v3(group.get("origin", [0, 0, 0]))) * MODEL_UNIT
    pivot.add_child(fx)
    if not back_thruster_effects.has(set_id):
        back_thruster_effects[set_id] = []
    (back_thruster_effects[set_id] as Array).append(fx)

# v315: freeze the existing decagonal acceleration jet at the STEP origin.
# The copies own their ShaderMaterials and exist in world space for 0.05s,
# instead of following the moving Chest/Thruster pivot after the warp.
func spawn_step_launch_flare(world_travel: Vector3, lifetime: float) -> void:
    if rig == null or world_travel.length_squared() < 0.000001:
        return
    var player_body: Node3D = rig.get_parent() as Node3D
    if player_body == null or not (player_body.get_parent() is Node3D):
        return
    var world_parent: Node3D = player_body.get_parent() as Node3D
    var selected_booster := current_for("booster")
    var compact := selected_booster == HandRules.UNAVAILABLE
    var source_flares: Array = integrated_thrusters.emitters if compact else (
        back_thruster_effects.get(selected_booster, []))
    if source_flares.is_empty():
        return
    var launch_root := Node3D.new()
    launch_root.name = "StepLaunchWorldFlare"
    world_parent.add_child(launch_root)
    # The decagonal tubes extend along local +Z, opposite the actual travel.
    var nozzle_basis: Basis = Basis.looking_at(
        world_travel.normalized(), Vector3.UP)
    for raw_fx in source_flares:
        var source_fx: Node3D = raw_fx as Node3D
        if source_fx == null or not is_instance_valid(source_fx):
            continue
        for raw_mesh in source_fx.get_children():
            var source_mesh: MeshInstance3D = raw_mesh as MeshInstance3D
            if source_mesh == null or not source_mesh.name.begins_with("DecagonalExhaust"):
                continue
            var source_material: ShaderMaterial = source_mesh.material_override as ShaderMaterial
            if source_material == null:
                continue
            var frozen := MeshInstance3D.new()
            frozen.name = source_mesh.name + "_Launch"
            frozen.mesh = source_mesh.mesh
            frozen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            var frozen_material: ShaderMaterial = source_material.duplicate() as ShaderMaterial
            # Preserve DEPTH_TESTED_EMISSIVE priority and the original shader.
            frozen_material.set_shader_parameter("strength", 1.0)
            frozen_material.set_shader_parameter("burst", 0.0 if compact else 1.0)
            frozen_material.set_shader_parameter("melee_sustain", 0.0)
            frozen.material_override = frozen_material
            launch_root.add_child(frozen)
            var fixed_basis := source_fx.global_basis.orthonormalized() if compact else nozzle_basis
            frozen.global_transform = Transform3D(fixed_basis, source_fx.global_position)
    if launch_root.get_child_count() == 0:
        launch_root.queue_free()
        return
    # The independent timer clears even if STEP ends or another starts.
    rig.get_tree().create_timer(maxf(lifetime, 0.001)).timeout.connect(
        launch_root.queue_free)


func update_back_thruster_fx(active: bool, exhaust_world: Vector3,
        delta: float, backstroke_weight: float = 0.0,
        left_sector_world: Vector3 = Vector3.ZERO,
        acceleration_burst: bool = false,
        melee_sustain: bool = false) -> void:
    var selected_booster := current_for("booster")
    if selected_booster == ModularArmor.S13:
        s13_stabilizer.advance(active, delta)
    elif s13_stabilizer.deployment > 0.0:
        s13_stabilizer.reset()
    integrated_thrusters.update_exhaust(active and selected_booster == HandRules.UNAVAILABLE, delta)
    for set_id in back_thruster_effects.keys():
        for raw_fx in back_thruster_effects[set_id]:
            var fx: Node3D = raw_fx
            if is_instance_valid(fx):
                fx.call("set_exhaust", active and str(set_id) == selected_booster,
                    exhaust_world, delta, backstroke_weight, left_sector_world,
                    acceleration_burst, melee_sustain)

func _install_standard_lower_body_d() -> void:
    var data: Dictionary = _read_standard_lower_body_d()
    var groups: Dictionary = {}
    var elements: Dictionary = {}
    for group in data.get("groups", []):
        if group is Dictionary:
            groups[str(group.get("uuid", ""))] = group
    for mesh in data.get("elements", []):
        if mesh is Dictionary:
            elements[str(mesh.get("uuid", ""))] = mesh
    var roots: Array = data.get("outliner", [])
    if roots.size() != 1 or groups.size() != 7 or elements.size() != 12:
        push_error("SERA lower body D requires one root, seven bones and twelve meshes")
        return
    var root_entry: Variant = roots[0]
    if not root_entry is Dictionary or _simple_name(str(groups.get(
            str(root_entry.get("uuid", "")), {}).get("name", ""))) != "waist":
        push_error("SERA lower body D: Waist root not found")
        return
    var base_root: Node3D = null
    for child in rig.get_children():
        if child is Node3D and child.has_meta("bb_origin"):
            base_root = child
            break
    if base_root == null:
        push_error("SERA lower body D: original waist bone not found")
        return
    # All meshes inherit A's existing hip/knee/ankle animation pivots.
    _attach_group_meshes(root_entry, base_root, groups, elements, "D")
    var imported: Array = (available.get("D", {}) as Dictionary).get("legs", [])
    if imported.size() != 12:
        push_error("SERA lower body D: %d / 12 meshes imported" % imported.size())
        for raw_piece in imported:
            var piece: MeshInstance3D = raw_piece
            piece.visible = false
        available.erase("D")

func _find_character_root(entry: Dictionary, groups: Dictionary) -> Dictionary:
    for child in entry.get("children", []):
        if child is Dictionary:
            if _is_character_root(child, groups):
                return child
            var result: Dictionary = _find_character_root(child, groups)
            if not result.is_empty():
                return result
    return {}

func _is_character_root(entry: Dictionary, groups: Dictionary) -> bool:
    var group: Dictionary = groups.get(str(entry.get("uuid", "")), {})
    var name: String = _simple_name(str(group.get("name", "")))
    if name.begins_with("waist"):
        return true
    var torso_found: bool = false
    var leg_found: bool = false
    for child in entry.get("children", []):
        if not child is Dictionary:
            continue
        var child_group: Dictionary = groups.get(str(child.get("uuid", "")), {})
        var child_name: String = _simple_name(str(child_group.get("name", "")))
        torso_found = torso_found or child_name.contains("torso") or child_name.contains("chest")
        leg_found = leg_found or child_name.contains("thigh") or child_name.contains("leg")
    return torso_found and leg_found

func _attach_group_meshes(entry: Dictionary, target_bone: Node3D, groups: Dictionary,
        elements: Dictionary, set_id: String) -> void:
    for child in entry.get("children", []):
        if child is Dictionary:
            var group: Dictionary = groups.get(str(child.get("uuid", "")), {})
            if group.is_empty():
                continue
            # Head C's authored pivot is not A Head's original pivot.
            # Place a parallel controller below A Neck so A and B remain unchanged.
            if set_id == "C" and _simple_name(str(group.get("name", ""))) == "head":
                var pivot := Node3D.new()
                pivot.name = "HeadC_AuthorPivot"
                var source_origin: Vector3 = _v3(group.get("origin", [0, 0, 0]))
                var target_origin: Vector3 = target_bone.get_meta("bb_origin", Vector3.ZERO)
                pivot.position = (source_origin - target_origin) * MODEL_UNIT
                pivot.set_meta("bb_origin", source_origin)
                target_bone.add_child(pivot)
                rig.call("register_head_c_pivot", pivot)
                _attach_group_meshes(child, pivot, groups, elements, set_id)
                continue
            var match_bone: Node3D = _match_child_bone(target_bone, group)
            if match_bone != null:
                _attach_group_meshes(child, match_bone, groups, elements, set_id)
            else:
                push_warning("SERA equipment: ambiguous joint %s under %s" % [
                    str(group.get("name", "?")), target_bone.name])
        elif child is String and elements.has(child):
            var element: Dictionary = elements[child]
            var slot: String = _slot_for_bone(target_bone)
            # Waist3's legacy embedded D geometry is superseded by the
            # dedicated D source. Retain Head C from this root unchanged.
            if set_id == "C" and slot == "legs":
                continue
            if slot.is_empty() or not element.has("vertices") or not element.has("faces"):
                continue
            var piece: MeshInstance3D = rig.call("_make_mesh", element)
            if piece == null:
                continue
            # Authored Waist3 contains Head C and a full human lower body.
            # Only lower-body geometry becomes set D; HEAD stays C.
            var equipment_set: String = "D" if set_id == "C" and slot == "legs" else set_id
            piece.name = "%s_%s" % [equipment_set, str(element.get("name", "Mesh"))]
            _apply_equipment_tint(piece, equipment_set, int(element.get("color", -1)))
            var base_origin: Vector3 = target_bone.get_meta("bb_origin", Vector3.ZERO)
            piece.position = (_v3(element.get("origin", [0, 0, 0])) - base_origin) * MODEL_UNIT
            # User-authored Head C meshes have nonzero local rotations.
            piece.quaternion = rig.call("_blockbench_rotation", _v3(element.get("rotation", [0, 0, 0])))
            target_bone.add_child(piece)
            piece.visible = false
            _add_mesh(equipment_set, slot, piece)

func _apply_equipment_tint(piece: MeshInstance3D, set_id: String, color_index: int = -1) -> void:
    # Keep A untouched and isolate B's material from other variants.
    piece.set_meta("sera_equipment_set", set_id)
    # Blockbench free-model material color is an editor palette index. The
    # author's D uses rose pelvis/leg armor and pale-blue boots; its 16x16
    # UVs are not valid coordinates for the normal SERA 96x32 character atlas.
    # Do not render it with A's palette, which made the D set appear like A.
    if set_id == "D":
        var authored: StandardMaterial3D = piece.material_override as StandardMaterial3D
        if authored != null:
            var material_d: StandardMaterial3D = authored.duplicate() as StandardMaterial3D
            material_d.albedo_texture = null
            match color_index:
                1:
                    material_d.albedo_color = Color("#c98d8d") # pelvis
                3:
                    material_d.albedo_color = Color("#ce8585") # thighs + shins
                5:
                    material_d.albedo_color = Color("#adc7df") # boots
                _:
                    material_d.albedo_color = Color("#afb8c2")
            piece.material_override = material_d
        return
    # No texture is embedded in the Head C Blockbench source. Tint only C,
    # which otherwise samples the nearly white corner of SERA's palette.
    if set_id == "C" and str(piece.name).contains("HeadC_"):
        var original_c: StandardMaterial3D = piece.material_override as StandardMaterial3D
        if original_c != null:
            var material_c: StandardMaterial3D = original_c.duplicate() as StandardMaterial3D
            # HEAD C has no authored texture. Sampling the shared 96x32
            # character atlas created artificial face tones and made it look
            # like several different materials. Treat this as solid ARMOR.
            material_c.albedo_texture = null
            material_c.albedo_color = Color(0.60, 0.65, 0.72, 1.0)
            piece.material_override = material_c
        return
    if set_id != "B":
        return
    var original: StandardMaterial3D = piece.material_override as StandardMaterial3D
    if original == null:
        return
    var tinted: StandardMaterial3D = original.duplicate() as StandardMaterial3D
    tinted.albedo_color = B_SET_TINT
    # Keep the original palette texture, UVs and authored light/dark shading.
    piece.material_override = tinted

func _match_child_bone(target_parent: Node3D, source_group: Dictionary) -> Node3D:
    var name: String = _simple_name(str(source_group.get("name", "")))
    var source_origin: Vector3 = _v3(source_group.get("origin", [0, 0, 0]))
    var nearest: Node3D = null
    var best: float = INF
    var next_best: float = INF
    for child in target_parent.get_children():
        if not child is Node3D or not child.has_meta("bb_origin"):
            continue
        if _simple_name(child.name) == name:
            return child
        var score: float = source_origin.distance_squared_to(
            child.get_meta("bb_origin", Vector3.ZERO))
        if score < best:
            next_best = best
            best = score
            nearest = child
        elif score < next_best:
            next_best = score
    # Hierarchy and authored pivot location are stronger than minor renames.
    # Do not silently attach an uncertain left/right or otherwise remote joint.
    if nearest != null and best < 16.0 and next_best - best > 0.01:
        return nearest
    return null

func _slot_for_bone(node: Node) -> String:
    var current: Node = node
    while current != null and current != rig:
        var name: String = _simple_name(current.name)
        if name.contains("sword") or name.contains("weaponr") or name.contains("rightweapon"):
            return "weapon_r"
        if name.contains("shield") or name.contains("weaponl") or name.contains("leftweapon"):
            return "weapon_l"
        if name.contains("head") or name.contains("neck"):
            return "head"
        if name.contains("shoulder") or name.contains("upperarm") or name.contains("forearm") or name.contains("hand"):
            return "arms"
        if name.contains("thigh") or name.contains("lowerleg") or name.contains("foot"):
            return "legs"
        if name.contains("chest") or name.contains("torso"):
            return "torso"
        if name.contains("waist") or name.contains("hip"):
            return "legs"
        current = current.get_parent()
    return ""

func _simple_name(raw_name: String) -> String:
    var name: String = raw_name.to_lower().replace("_", "").replace("-", "").replace(" ", "")
    while not name.is_empty() and name.substr(name.length() - 1, 1).is_valid_int():
        name = name.substr(0, name.length() - 1)
    return name

func _v3(value: Variant) -> Vector3:
    if value is Array and value.size() >= 3:
        return Vector3(float(value[0]), float(value[1]), float(value[2]))
    return Vector3.ZERO

static func request_uses_grave_head(request: Dictionary) -> bool:
    return PrototypeCatalog.live_rig_set("head", str(request.get("head", PrototypeCatalog.default_rig_set("head")))) == "E"


static func read_restore_requests(target_rig: Node3D) -> Dictionary:
    var request: Dictionary = {}
    # Active v1 local profiles are migrated to the new v2 leg IDs by SeraSave.
    var archive: Node = target_rig.get_node_or_null("/root/SeraSave")
    if archive != null and int(archive.get("active_slot")) > 0:
        var working: Dictionary = archive.call("get_working_equipment")
        for slot in SLOTS:
            var target := str(working.get(slot, PrototypeCatalog.default_rig_set(slot)))
            if slot == "booster" and target == "D02" and not _archive_owns_d02_booster(archive):
                continue
            request[slot] = target
        return request
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) != OK:
        return request
    # Historical v191/v192 global cfg files lack schema_version and may
    # contain the removed FEET slot. v193+ cfg values must not be remapped.
    var legacy: bool = int(cfg.get_value("equipment", "schema_version", 1)) < 2
    var legs: String = str(cfg.get_value("equipment", "legs", "A"))
    if legacy:
        var feet: String = str(cfg.get_value("equipment", "feet", "A"))
        if legs == "D":  # v189-v192 D = bird
            legs = "C"
        elif legs == "C" or feet == "C":  # v191 C or v192 FEET C = human
            legs = "D"
    for slot in SLOTS:
        var saved_set: String = str(cfg.get_value("equipment", slot,
            PrototypeCatalog.default_rig_set(slot))).strip_edges().to_upper()
        if slot == "legs":
            saved_set = legs
        if slot == "booster" and saved_set == "D02":
            continue # A global config has no active profile to prove ownership.
        request[slot] = saved_set
    return request


func _restore_saved() -> void:
    var request: Dictionary = rig.get_meta("sera_quad_restore_request") if rig.has_meta("sera_quad_restore_request") else read_restore_requests(rig)
    for slot in SLOTS:
        if request.has(slot):
            select_part(slot, str(request[slot]), false)

func _save_selection() -> void:
    var archive: Node = rig.get_node_or_null("/root/SeraSave")
    if archive != null:
        for slot in SLOTS:
            archive.call("update_working_equipment", slot, str(selected.get(slot, "A")))
    var cfg := ConfigFile.new()
    for slot in SLOTS:
        cfg.set_value("equipment", slot, selected.get(slot, "A"))
    cfg.set_value("equipment", "schema_version", 2)
    if cfg.save(SAVE_PATH) != OK:
        push_warning("SERA equipment: unable to save selection")

func _sync_afterimage_visibility() -> void:
    if rig == null:
        return
    var source_meshes: Array = rig.get("_foreground_parts")
    var ghost_meshes: Array = rig.get("_afterimage_meshes")
    for i in range(mini(source_meshes.size(), ghost_meshes.size())):
        var source: MeshInstance3D = source_meshes[i]
        var ghost: MultiMeshInstance3D = ghost_meshes[i]
        ghost.visible = source.visible

const WR05_SOCKET_DATA = preload("res://assets/wr05/poses.gd")
var _wr05_return_socket_clip := ""
var _wr05_return_socket_start: Array[Vector2] = []
func _wr05_socket_before_fit(heavy: RefCounted) -> bool:
    var clip: String = rig.get("current_clip")
    if heavy == null or not HandRules.swings_greatsword(current_for("weapon_r")) or clip != "Heavy_Return_02" or current_for("arms") != "C" \
            or preview_attachment_owners is Dictionary:
        _wr05_return_socket_clip = ""
        return false
    var controller: RefCounted = r24_motion.get("solver")
    if controller == null:
        return false
    if _wr05_return_socket_clip != clip:
        _wr05_return_socket_clip = clip
        _wr05_return_socket_start.clear()
        for i in range(2):
            _wr05_return_socket_start.append(Vector2(controller.shoulder_up[i],controller.shoulder_forward[i]))
    return true

func _wr05_recovery_sockets(heavy: RefCounted, shoulder_mm: Vector3, owners: Dictionary) -> void:
    var controller: RefCounted = r24_motion.get("solver")
    var align: Basis = r24_motion.get("alignment")
    var rest_bones: Dictionary = r24_motion.get("rest")
    var fitted_bones: Dictionary = r24_motion.get("nodes")
    # These stops belong to the visible girdle, not to the attack skeleton.
    # Blend from the real socket at release to the ready pose before the
    # angular limits, avoiding the opposite ends of the Euler wrap.
    for i in range(2):
        var side := "L" if i == 0 else "R"
        var key := "arms_"+side.to_lower()
        var joint := "Shoulder_"+side
        var sign_x := 1.0 if i == 0 else -1.0
        var ready : Quaternion = heavy.call("_quat",WR05_SOCKET_DATA.JOINTS.find(joint)*8)
        var basis := align.inverse() * Basis(rest_bones[joint]).inverse() * Basis(ready) * align
        var a := basis.get_euler(EULER_ORDER_YXZ)*180.0/PI
        var stop := Vector2(clampf(a.z*sign_x,-10.0,10.0),clampf(-a.y*sign_x,-12.0,12.0))
        var motion := _wr05_return_socket_start[i].lerp(stop,float(heavy.get("weight")))
        controller.call("set_shoulder",i,motion.x,motion.y)
        var group: Node3D = fitted_bones[joint]
        var driver: Node3D = fitted_bones["UpperArm_"+side]
        var socket: Transform3D = r24_motion.shoulder_frame(key,shoulder_mm)
        var offset: Vector3 = (owners["torso"] as Dictionary).get(key,Vector3.ZERO)
        group.global_position += rig.to_global(AttachmentFit.point(socket,offset))-driver.global_position

func finish_wr05_recovery_native_arms(heavy: RefCounted) -> void:
    if preview_arm_adapter == null or current_for("arms") != "C":
        return
    var blade: Node3D = heavy.get("sword")
    var direction := blade.global_basis
    preview_arm_adapter.call("sample_pose",true)
    preview_arm_adapter.call("align_weapon_mounts")
    blade.global_basis = direction
    preview_arm_adapter.call("update_torso_seat",current_for("torso"),true)


const WR05_F1_JOIN_LINKS := ["Shoulder_R","ShoulderSwing_R","UpperArm_R",
    "Elbow_central_link_R","Forearm_R","WristTwist_R","Hand_R"]

func sample_wr05_native_f1_pose() -> Dictionary:
    if preview_arm_adapter == null or current_for("arms") != "C":
        return {}
    var nodes: Dictionary = preview_arm_adapter.get("nodes")
    var pose: Dictionary = {}
    for side in ["L","R"]:
        var source_side: String = preview_arm_adapter.call("_source_side",side)
        var prefix := source_side+"__"
        var origin: Node3D = nodes.get(prefix+"F1_Root")
        if not is_instance_valid(origin):
            return {}
        var hinges: Dictionary = {}
        for part in WR05_F1_JOIN_LINKS:
            var hinge: Node3D = nodes.get(prefix+part)
            if is_instance_valid(hinge):
                hinges[hinge] = hinge.transform
        var solver: RefCounted = r24_motion.get("solver")
        var i: int = 0 if side=="L" else 1
        var palm: Node3D = nodes.get(prefix+"Hand_R")
        pose[origin] = {"root":rig.global_transform.affine_inverse()*origin.global_transform,
            "hinges":hinges,"side":side,"stop":Vector2(solver.shoulder_up[i],solver.shoulder_forward[i]),
            "palm":rig.to_local(palm.global_position)}
    return pose

func _apply_wr05_native_arm_frames(release: Dictionary, native: Dictionary, amount: float) -> void:
    for node: Node3D in native:
        if not is_instance_valid(node) or not release.has(node):
            continue
        var a: Dictionary = release[node]
        var b: Dictionary = native[node]
        var a_root: Transform3D = a["root"]
        var side: String = b["side"]
        var i: int = 0 if side=="L" else 1
        var start_stop: Vector2 = a["stop"]
        var stop := start_stop.lerp(b["stop"],amount)
        var solver: RefCounted = r24_motion.get("solver")
        solver.call("set_shoulder",i,stop.x,stop.y)
        node.global_transform = rig.global_transform*a_root.interpolate_with(b["root"],amount)
        var connector: Node3D = (preview_arm_adapter.get("plugs") as Dictionary).get(side)
        var socket: Transform3D = get_r24_shoulder_frame("arms_"+side.to_lower())
        if is_instance_valid(connector):
            node.global_position += rig.to_global(socket.origin)-connector.global_position
        var a_hinges: Dictionary = a["hinges"]
        var b_hinges: Dictionary = b["hinges"]
        for hinge: Node3D in b_hinges:
            if is_instance_valid(hinge) and a_hinges.has(hinge):
                var release_hinge: Transform3D = a_hinges[hinge]
                hinge.transform = release_hinge.interpolate_with(b_hinges[hinge],amount)


func _wr05_native_palm_travel(previous: Dictionary, displayed: Dictionary) -> float:
    var travel := 0.0
    for node in displayed:
        if previous.has(node):
            travel=maxf(travel,(displayed[node]["palm"] as Vector3).distance_to(previous[node]["palm"]))
    return travel

func present_wr05_native_f1_pose(heavy: RefCounted, release: Dictionary, native: Dictionary, amount: float,
        previous: Dictionary, dt: float) -> Dictionary:
    var blade: Node3D = heavy.get("sword")
    var direction := blade.global_basis
    _apply_wr05_native_arm_frames(release,native,amount)
    var shown := sample_wr05_native_f1_pose()
    # Follow the ordinary assembly once the pick-up is ready. A single
    # unreachable retarget sample must not fling the visible wrist ahead.
    # Limit only this visual joint handover, not the clip/contact clock.
    var travel_budget := clampf(dt,0.0,0.05)*7.2
    var target := shown
    var mix := 1.0
    var limited := false
    for _i in range(3):
        var travel := _wr05_native_palm_travel(previous,shown)
        if travel <= travel_budget + 0.002:
            break
        limited=true
        mix *= clampf(travel_budget / maxf(travel,0.0001),0.0,0.95)
        _apply_wr05_native_arm_frames(previous,target,mix)
        shown = sample_wr05_native_f1_pose()
    preview_arm_adapter.call("align_weapon_mounts")
    blade.global_basis = direction
    preview_arm_adapter.call("update_torso_seat",current_for("torso"),true)
    return {"pose":shown,"limited":limited}
