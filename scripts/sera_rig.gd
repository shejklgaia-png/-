## v101: User-authored stationary Guard pose with guarded animation state.
## v99: Retimed airborne keys and separate 0.375->0.500 landing sequence.
extends Node3D
signal foot_contact(side: String)
## Rebuilds the original Blockbench meshes and its bone animation hierarchy.
## No Blender/glTF export is required: bone keyframes are read from the source JSON.
## IMPORTANT: Blockbench free-model bones use ZYX Euler order, not Godot's default YXZ.
## Rotation keys are converted to quaternions before interpolation to prevent
## unintended multi-revolution limb spins (-720 degrees etc.).

const UNIT: float = 0.065
const HeavySword = preload("res://scripts/sera_wr05.gd")
const ClawArms = preload("res://scripts/sera_claw.gd")
const Hammer = preload("res://scripts/sera_hammer.gd")
# 大剣とクローとハンマーは同じ全身姿勢の経路を使う。装備中のものを heavy_sword が指す。
var greatsword := HeavySword.new()
const TwinArms = preload("res://scripts/sera_arms.gd")
var claws := ClawArms.new()
var twin_arms := TwinArms.new()
# クローと両手の武器3種。装備中のほうを指す
var claw_arms: ClawArms = claws
var hammer := Hammer.new()
var heavy_sword: HeavySword = greatsword
static var HEAVY_CLIPS: Array = ["Heavy_01", "Heavy_02", "Heavy_03", "Claw_01", "Claw_02", "Claw_03", "Hammer_01", "Hammer_02", "Hammer_03"] + TwinArms.strike_clips()
static var HEAVY_RETURNS: Array = ["Heavy_Return_01", "Heavy_Return_02", "Heavy_Return_03", "Claw_Return_01", "Claw_Return_02", "Claw_Return_03", "Hammer_Return_01", "Hammer_Return_02", "Hammer_Return_03"] + TwinArms.return_clips()
var _wr05_blade_hull := PackedVector3Array()
var _wr05_hull_mesh: Mesh

func install_heavy_sword(register: Callable) -> void:
    greatsword.install(bones, register)
    claws.install(bones, register)
    claws.leg_links = _blade_leg_links
    twin_arms.greatsword = greatsword
    twin_arms.claws = claws
    twin_arms.install(bones, register)
    hammer.install(bones, register)

func present_heavy_exhibit() -> void:
    if _heavy_equipped():
        heavy_sword.exhibit(get_equipment_selection("arms"))
        if heavy_sword != claw_arms:
            equipment_handler.part_tuning.bake_exhibit()

## 展示の機体に、戦闘と同じ待機を取らせる。毎コマ呼べば、待機の動きが続く。floor_y は、親から見た床の高さ。
## 展示の機体は、動きに要る準備を省いて作ってある。待機に要る分だけを、初めて構える時に足す。
var _idle_y := 0.0
func present_exhibit_idle(delta: float, floor_y: float) -> void:
    if _normal_sword_nodes.is_empty():
        for bone: Node3D in bones.values():
            _normal_sword_nodes[str(bone.name)] = bone
        _cache_leg_hinge_constraints()
        _normal_sword_bank = NORMAL_SWORD_POSE.make_tracks(self, false)
        lance_motion.install(animations, bones)
        rapier_motion.install(animations, bones)
        enable_v107_locomotion()
    if not loading_ok:
        loading_ok = true
        remove_meta("sera_nexus_static_pose_only")
        set_meta("sera_combat_neck_fit", true)
        equipment_handler.combat_neck_fit_enabled = true
        equipment_handler.grounding_enabled = true
        _idle_y = 0.195
        _switch_clip(WAIT_CLIP, 0.0)
        blending_for = 1.0
    # 足と床の計算は、原点に等倍で立つ戦闘の機体のもの。姿勢を決める間だけ、同じ場所に立たせる
    var stand := get_parent_node_3d()
    var stood := stand.global_transform
    var shown := transform
    stand.global_transform = Transform3D.IDENTITY
    transform = Transform3D(Basis.IDENTITY, Vector3.UP * _idle_y)
    equipment_handler.part_tuning.snap = delta <= 0.0 # 替えた直後は、なじませずに決まった姿勢で見せる
    _process(delta)
    _idle_y = position.y
    transform = shown
    position.y = floor_y + scale.y * (_idle_y - EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y)
    stand.global_transform = stood

func exhibit_idles() -> bool:
    return loading_ok and equipment_display_ready and bool(get_meta("sera_static_equipment_display", false))

## 待機をやめ、展示の姿勢を写せる状態へ戻す。
func release_exhibit_idle() -> void:
    _lift_part_tuning()
    equipment_handler.part_tuning.lifted = false
    equipment_handler.attachment_runtime.restore()
    loading_ok = false
    set_meta("sera_nexus_static_pose_only", true)
    remove_meta("sera_combat_neck_fit")
    equipment_handler.combat_neck_fit_enabled = false
    set_exhibition_mode(true)
    equipment_handler._apply_part_visibility() # 抜いた刀を、鞘に納めた形へ戻す
    for uid in bones:
        (bones[uid] as Node3D).position = bind_positions[uid]
    if _claw_equipped(): # 待機で開いた指を、棚に掛ける形へ戻す
        claw_arms.clock = 0.0
        claw_arms.sample_still("nexus")
        claw_arms.mount(get_equipment_selection("arms"))

func _heavy_equipped() -> bool:
    var weapon := get_equipment_selection("weapon_r")
    var claw := ClawArms.is_claw(weapon)
    claw_arms = twin_arms if not HandRules.combo_for(weapon).is_empty() else claws
    heavy_sword = claw_arms if claw else (hammer if Hammer.is_hammer(weapon) else greatsword)
    if claw:
        claw_arms.wear(weapon)
        if claw_arms == twin_arms:
            twin_arms.neck_shown = get_equipment_selection("head") in TwinArms.NECK_SETS and get_equipment_selection("torso") in TwinArms.NECK_SETS
    # 納刀の間は、コンボを入れた刀も普段の刀と同じ部品と骨で動かす
    return (claw or HandRules.swings_greatsword(weapon)) and is_instance_valid(heavy_sword.sword) and not katana_noto.leads()

# コンボセットの武器を構えている間だけ、肩の位置が決まった後で両手を柄へ合わせ直す
func settle_arms_grasp() -> void:
    if not _claw_equipped() or claw_arms != twin_arms or not animations.has(current_clip) \
            or (HandRules.is_katana(claw_arms.worn) and has_meta("sera_nexus_static_pose_only")):
        return
    var clip: Dictionary = animations[current_clip]
    if not (clip.has("heavy_stage") or clip.has("heavy_return") or current_clip in RUN_CLIPS or current_clip in BOOST_CLIPS
            or current_clip in [WAIT_CLIP, MELEE_APPROACH_CLIP, GUARD_CLIP, GUARD_REACTION_CLIP, "NEXUS_pose", "NEXUSpose"]):
        return
    var mix := 1.0 if blend_duration <= 0.000001 else clampf(blending_for / blend_duration, 0.0, 1.0)
    for _i in 2:
        twin_arms.fit_grasp(mix)
    twin_arms.hand_over(current_clip, mix)

func settle_katana_grasp() -> void:
    if HandRules.is_katana(get_equipment_selection("weapon_r")):
        settle_arms_grasp()
        katana_noto.settle()

# ツインブレード腕の待機が、足を床に置いたまま脚を解くための寸法。標準の脚の角度から写す脚と鳥脚は、標準の寸法を使う
func _blade_leg_links() -> Dictionary:
    var fitted: Dictionary = LONG_LEGS.get(get_equipment_selection("legs"), {})
    if not fitted.has("bind"):
        return ModularArmor.LEG_BIND
    if not fitted.get("retarget", false):
        return fitted["bind"]
    var links := ModularArmor.LEG_BIND.duplicate()
    links["travel"] = (fitted["bind"]["Waist"] as Vector3).y / (ModularArmor.LEG_BIND["Waist"] as Vector3).y
    return links

func blade_stance() -> float:
    return claws.blade_stance() if _claw_equipped() and heavy_sword == claws and (current_clip == WAIT_CLIP or current_clip in HEAVY_RETURNS) else 0.0

func _claw_equipped() -> bool:
    return _heavy_equipped() and heavy_sword == claw_arms

func _hammer_equipped() -> bool:
    return _heavy_equipped() and heavy_sword == hammer

# ベスパの拳の振れに掛ける倍率。ガードを緩めた分だけ大きく揺れる
const CLAW_SWAY := 2.8
var _claw_last_y := 0.0

func _claw_run_active() -> bool:
    return _vespa_run.active and _claw_equipped()

func _claw_upper() -> Dictionary:
    var pose := {}
    for uid in heavy_sword.columns:
        if uid in [RUN_TORSO_BONE_UUID, RUN_CHEST_BONE_UUID, RUN_NECK_BONE_UUID, RUN_HEAD_BONE_UUID] or heavy_sword.arm_columns.has(uid):
            pose[uid] = heavy_sword.rotation(heavy_sword.columns[uid])
    return pose

# 待機、走行、ブースト、突進、ガード、展示で使う姿勢
func _sample_claw_arms(delta: float) -> void:
    claw_arms.clock += delta
    var pose := ""
    if current_clip in RUN_CLIPS:
        pose = "run"
    elif current_clip in BOOST_CLIPS:
        pose = "boost"
    elif current_clip == MELEE_APPROACH_CLIP:
        pose = "approach"
    elif current_clip == GUARD_CLIP:
        pose = "guard"
    elif current_clip == GUARD_REACTION_CLIP:
        pose = "guard_hit"
    elif current_clip in ["NEXUS_pose", "NEXUSpose"]:
        pose = "nexus"
    if current_clip == WAIT_CLIP:
        claw_arms.rest += delta
        claw_arms.sample_idle()
    elif current_clip == BASH_CLIP and claw_arms.is_fist():
        claw_arms.sample_bash(clip_time)
    elif pose.is_empty():
        claw_arms.sample(0.0)
    else:
        claw_arms.sample_still(pose)
    if delta > 0.0:
        claw_arms.mount(get_equipment_selection("arms"))

# ハンマーの待機は腰が低い。ほかの動きへ移る時は、体の高さも姿勢と同じ割合でつなぐ
var _hammer_from_y := NAN
# 宙で終わるステップから立つ時に、靴底が床から浮いていた高さ。なじませる間に床へ下ろす
var _hammer_gap := 0.0
# 追尾の出だしは、重い槌が落ちて見えないように、体ごとゆっくり切りかえる
const HAMMER_APPROACH_BLEND := 0.14
# ジャンプ中に振った後は、重い槌を振り終わりの位置から肩の上まで戻しながら落ちる
const HAMMER_FALL_BLEND := 0.26

func _hammer_air_gap() -> float:
    var wearer := get_parent_node_3d()
    var soles: Dictionary = equipment_handler.call("get_active_foot_heights", true)
    if wearer == null or absf(wearer.global_position.y) > 0.05 or not soles.has("L") or not soles.has("R"):
        return 0.0
    return maxf(0.0, position.y + minf(float(soles.L), float(soles.R)) - EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y)

func _join_hammer_height() -> void:
    var mix := clampf(blending_for / maxf(blend_duration, 0.00001), 0.0, 1.0)
    if mix >= 1.0 or not _hammer_equipped():
        _hammer_from_y = NAN
        _hammer_gap = 0.0
        return
    if is_nan(_hammer_from_y):
        position.y += _hammer_gap * (1.0 - smoothstep(0.0, 0.6, mix))
        return
    if step_playback and directional_step_active:
        mix = smoothstep(0.0, 1.0, mix)
    position.y = lerpf(_hammer_from_y, position.y, mix)
    var wearer := get_parent_node_3d()
    var soles: Dictionary = equipment_handler.call("get_active_foot_heights", true)
    if wearer != null and absf(wearer.global_position.y) <= 0.05 and soles.has("L") and soles.has("R"):
        position.y = maxf(position.y, EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y - minf(float(soles.L), float(soles.R)))

# ハンマーの、待機・走行・ブースト・突進・展示で使う姿勢
func _sample_hammer(delta: float) -> void:
    if hammer.settling >= 0 and hammer.settle(delta):
        pass
    elif current_clip == WAIT_CLIP:
        hammer.rest += delta
        hammer.sample_idle()
    elif current_clip in RUN_CLIPS:
        hammer.sample_still("run")
    elif current_clip in BOOST_CLIPS:
        hammer.sample_still("boost")
    elif current_clip == MELEE_APPROACH_CLIP:
        hammer.sample_still("approach")
    elif current_clip in ["NEXUS_pose", "NEXUSpose"]:
        hammer.sample_still("nexus")
    elif current_clip in Hammer.HELD:
        hammer.sample_still("run")
    else:
        hammer.sample(0.0)
    if delta > 0.0:
        hammer.mount(get_equipment_selection("arms"))

# クローの軌跡用。装備中だけ、指ごとの[途中, 先端]を返す
func get_claw_tip_lines(side: String) -> PackedVector3Array:
    return claw_arms.tip_lines(side) if _claw_equipped() else PackedVector3Array()

func _heavy_stance() -> bool:
    return (current_clip == WAIT_CLIP or current_clip in HEAVY_CLIPS
        or current_clip in HEAVY_RETURNS) and _heavy_equipped()

# v84: Render the Swordeffect board at its exact Blockbench location.
# No additional Z offset or geometry fitting is applied in Godot.
const BLEND_SECONDS: float = 0.16
const SOURCE_PATH: String = "res://models/core/Standard.bbmodel"
# Import only newly authored kick tracks from the synced Blockbench source.
# This is a model read, not a mesh replacement or re-export.
const KICK_AUTHORING_SOURCE: String = "res://models/core/Standard.bbmodel"
# v293: import only the new authored second Katana clip; leave A meshes intact.
const KATANA_SECOND_AUTHORING_SOURCE: String = "res://models/core/Katana.bbmodel"
const EMBEDDED = preload("res://assets/sera_data.gd")
const NormalN04 = preload("res://scripts/sera_normal_sword_n04.gd")
var normal_n04 := NormalN04.new()
const LanceMotion = preload("res://scripts/sera_lance_motion.gd")
var lance_motion := LanceMotion.new()
const RapierMotion = preload("res://scripts/sera_rapier_motion.gd")
var rapier_motion := RapierMotion.new()
const NORMAL_SWORD_POSE = preload("res://scripts/sera_normal_sword_motion.gd")
const COMBO_RECOVERY = preload("res://assets/sera_combo_recovery_v01.gd")
const KatanaNoto = preload("res://scripts/sera_katana_noto.gd")
var katana_noto := KatanaNoto.new()
const Blowback = preload("res://scripts/sera_blowback.gd")
var blowback := Blowback.new()
const KATANA_EMBEDDED = preload("res://assets/sera_katana_data.gd")
# Independently versioned 39KB authored kick-only resource. Mandatory for
# v272: do not rely solely on a potentially stale source/whole-model embed.
const KICK_PACK = preload("res://assets/sera_kick_clips.gd")
const VespaPose = preload("res://scripts/sera_vespa_pose.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")
const NeonProfile = preload("res://scripts/sera_neon_profile.gd")
const EQUIPMENT_SCRIPT = preload("res://scripts/sera_equipment.gd")
const OUTLINE_SCRIPT = preload("res://scripts/sera_view_edges.gd")
const MaterialShading = preload("res://scripts/sera_fullbody_material_preview.gd")
const EquipmentPaint = preload("res://scripts/sera_equipment_paint.gd")
const FACE_CULLING = preload("res://scripts/sera_face_culling.gd")
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const BIRD_EMBEDDED = preload("res://assets/sera_bird_data.gd")
const BIRD_LIVE_SOURCE: String = "res://models/core/BirdLeg.bbmodel"
const SERA_TEXTURE = preload("res://assets/sera_godot_shading_texture.png")
const WAIT_CLIP: String = "Wait_motion"
const RUN_CLIP: String = "run_front_original"
const RUN_BACK_CLIP: String = "run_back"
const RUN_RIGHT_CLIP: String = "run_right"
const RUN_LEFT_CLIP: String = "run_Left"
const RUN_CLIPS = [RUN_CLIP, RUN_BACK_CLIP, RUN_RIGHT_CLIP, RUN_LEFT_CLIP]
# v107: The four RUN clips in SERA_back.bbmodel were authored with their
# locomotion forward axis pointing left relative to Godot's target-facing -Z.
# Correct their Waist root transform, never the Player / target / camera.
const RUN_ROOT_BONE_UUID: String = "67435cb7-b6af-23e4-10f1-3cd13d8429fa"  # Waist
const RUN_ROOT_YAW_OFFSET_RADIANS: float = -PI * 0.5
# v295: the collision root stays target-facing, but RUN Waist must retain
# the movement-facing yaw. Only torso/chest/neck/head twist toward the boss;
# a 25-degree Waist clamp caused sideways feet to face the wrong direction.
# Long-drag movement uses an authored single-pose clip, separate from flick steps.
const BOOST_CLIP: String = "Boost_front"
const BOOST_BACK_CLIP: String = "Boost_back"
const BOOST_RIGHT_CLIP: String = "Boost_right"
const BOOST_LEFT_CLIP: String = "Boost_Left"
const BOOST_CLIPS = [BOOST_CLIP, BOOST_BACK_CLIP, BOOST_RIGHT_CLIP, BOOST_LEFT_CLIP]
# v151: Angular interpolation stays continuous through ±180° and shares
# the visual turn response with RUN. Only rendered poses are filtered.
const BOOST_DIRECTION_BLEND_SECONDS: float = 0.045
# Keep the fast 0.08s fade for entering BOOST or leaving it for WAIT.
const BOOST_STATE_BLEND_SECONDS: float = 0.08
# v162: after main's 0.50s BOOST pose hold, smoothly enter RUN over 0.20s.
const BOOST_TO_RUN_BLEND_SECONDS: float = 0.20
# A heavy leg's ordinary SLIDE uses at most half of the Boost_* posture;
# the rest stays in the authored idle pose. Actual BOOST remains full strength.
const SLIDE_BOOST_POSE_MAX_WEIGHT: float = 0.50
# v229: SLIDE and BOOST share Boost_*; soften their pose and foot IK together.
const SLIDE_BOOST_TRANSITION_SECONDS: float = 0.18
const MELEE_APPROACH_CLIP: String = "meleeboost"
const STRIKE_CLIP: String = "melee1"
const STRIKE_2_CLIP: String = "Melee2"
const STRIKE_3_CLIP: String = "Melee3"
const KATANA_CLIP: String = "Melee_katana"
# Authored Katana2 final planted key; preserve physical landing.
const KATANA_TOUCHDOWN := 0.33333
const KATANA_SECOND_CLIP: String = "Melee_katana2"
# The tap-to-ready phase lasts exactly 0.2 s before Katana homing starts.
const KATANA_APPROACH_BLEND_SECONDS: float = 0.20
const STEP_RIGHT_CLIP: String = "Step_R"
const STEP_LEFT_CLIP: String = "Step_L"
const STEP_BACK_CLIP: String = "Backstep"
const STEP_FORWARD_CLIP: String = "Frontstep"
# Keep the dodge's vertical compression independent of authored rotations.
const STEP_DODGE_LOWER_METERS: float = 0.14
const JUMP_CLIP: String = "Jump"
const BACK_SOMERSAULT_CLIP: String = "Kick_b"  # optional authored source; fallback is the existing Jump pose  # takeoff/ascent/descent then a new landing key
const JUMP_AIR_CLIP_END: float = 0.375  # old final fall key; flight ends here
const JUMP_LANDING_CLIP_END: float = 0.500  # new final landing key
const WAIT_RUN_LANDING_SECONDS: float = 0.20
const WAIT_RUN_EXIT_BLEND_SECONDS: float = 0.11
const JUMP_FALL_CLIP_START: float = 0.20833 / JUMP_AIR_CLIP_END
const DAMAGE_CLIP: String = "Damageknock"
const GUARD_CLIP: String = "Guard"
const GUARD_REACTION_CLIP: String = "Guard_REACTION"
const BASH_CLIP: String = "Bash"
# v116: The existing 1.5x RUN animation is accelerated by 1.25x (1.5 * 1.25).
const RUN_ANIMATION_SPEED: float = 1.875  # Motion playback only; does not change movement speed
# Keep the RUN waist below the authored WAIT height (-3 Blockbench units).
# The original RUN first key raised the waist to +1.5 units (a ~0.29 m pop).
# Preserve a small fraction of gait bob without lifting into an upright pose.
const RUN_LOW_STANCE_ROOT_Y: float = -0.235
const RUN_LOW_STANCE_BOB_SCALE: float = 0.25
# v151: Filter only rendered RUN direction, leaving actual steering instant.
# Angle-based smoothing avoids the zero-vector flip from Vector2.lerp at 180°.
const RUN_DIRECTION_BLEND_SECONDS: float = 0.055
# Gameplay cuts sample the input bearing directly. Blend the prior displayed
# skeleton into the destination pose, not an arc of intermediate gait samples.
const RUN_DIRECT_CUT_DEGREES: float = 30.0
const RUN_DIRECT_CUT_BLEND_SECONDS: float = 0.08
# v112: Give the dominant-thumb side a larger forward RUN sector.
# Right-hand preset widens LEFT; left-hand preset mirrors it to RIGHT.
# The other side retains v111's center 100° and ±5° hysteresis.
const RUN_MODE_BASE_CENTER_DEGREES: float = 100.0
const RUN_PREFERRED_SIDE_EXTRA_DEGREES: float = 20.0
const RUN_MODE_HYSTERESIS_DEGREES: float = 5.0
const RUN_MODE_BLEND_SECONDS: float = 0.085
const RUN_UPPER_TRACKING_SECONDS: float = 0.05
# A few degrees of finger jitter must not continuously twitch the model.
const VISUAL_TURN_DEADBAND_DEGREES: float = 3.0
# Near-opposite inputs can dither across +180/-180; remember turn side.
const VISUAL_OPPOSITE_TURN_BAND_DEGREES: float = 12.0
const RUN_ROOT_TURN_SPEED_DEGREES: float = 1440.0
# Sole-height hysteresis avoids repeating hits while a planted foot vibrates.
const FOOT_LIFTED_GAP: float = 0.055
const FOOT_TOUCH_GAP: float = 0.020
const FOOT_CONTACT_MIN_INTERVAL: float = 0.13
const RUN_TORSO_BONE_UUID: String = "29fad052-d2b7-1a2a-eefa-30dd75fa7d0a"
const RUN_CHEST_BONE_UUID: String = "1b13d772-8cee-ef23-dc57-4da6bba6ce39"
const RUN_NECK_BONE_UUID: String = "6c0141f8-17fe-6484-21e1-938ae81a620c"
const RUN_HEAD_BONE_UUID: String = "a4a11a19-29e6-e88c-b28d-3c9f2d4345ad"
# v113: Retain 35% of cyclic head angular sway relative to the Waist.
# Keep the existing target-facing joint yaw and intentional root turning bank.
const RUN_HEAD_SWAY_RETENTION: float = 0.35
# v552: retain more natural motion. The RUN bank already stabilizes the
# authored head, so include some neck inclination before leveling.
# Target yaw is independent of both inclination weights.
const LOCK_HEAD_LEVEL_WEIGHT: float = 0.50
const LOCK_HEAD_NECK_TILT_WEIGHT: float = 0.50
var lock_head_target_world: Vector3 = Vector3.ZERO
var lock_head_target_valid: bool = false
# Retain displayed WORLD yaw across target teleports and body turns.
const LOCK_HEAD_YAW_RESPONSE: float = 18.0
const LOCK_HEAD_YAW_MAX_SPEED: float = 480.0
# R4 provisional mechanical stops, local YXZ angles: pitch/yaw/roll in degrees.
const NECK_LIMIT_DEG := Vector3(15.0, 20.0, 10.0)
const HEAD_LIMIT_DEG := Vector3(25.0, 45.0, 12.0)
const HEAD_CHEST_LIMIT_DEG := Vector3(30.0, 60.0, 15.0)

var lock_head_yaw: float = 0.0
var lock_head_yaw_ready: bool = false

const SwordGaze = preload("res://scripts/sera_sword_gaze.gd")
var _sword_gaze_yaw_ready := false
var _sword_gaze_yaw := 0.0
var _one_hand_gaze := SwordGaze.new()
const RUN_HEAD_REFERENCE_PHASES = [0.0, 0.25, 0.5, 0.75]
const RUN_HEAD_PARENT_BONES = [RUN_TORSO_BONE_UUID, RUN_CHEST_BONE_UUID, RUN_NECK_BONE_UUID]
const RUN_HEAD_UPPER_BONES = [RUN_TORSO_BONE_UUID, RUN_CHEST_BONE_UUID, RUN_NECK_BONE_UUID, RUN_HEAD_BONE_UUID]
# Cumulative target-facing weights: torso 20%, chest 50%, neck 75%, head 100%.
# Joint-level contributions have conservative anatomical clamping.
const RUN_UPPER_YAW_PARTS = [0.20, 0.30, 0.25, 0.25]
const RUN_UPPER_YAW_LIMITS_DEGREES = [25.0, 30.0, 25.0, 35.0]
# v109: Subtle procedural bank only while the RUN direction is changing.
const RUN_TURN_MAX_LEAN_DEGREES: float = 15.0
const RUN_TURN_RATE_AT_MAX_LEAN: float = 7.0  # rad/s, after v108 smoothing
const RUN_TURN_LEAN_ATTACK_SECONDS: float = 0.06
const RUN_TURN_LEAN_RETURN_SECONDS: float = 0.20

var bones: Dictionary = {}                  # uuid -> Node3D
var bind_positions: Dictionary = {}         # uuid -> Vector3
# Original bind positions for joints that use equipment-dependent proportions.
var _original_armor_binds: Dictionary = {}
var bind_rotations: Dictionary = {}
# Cached [thigh, knee, thigh bind, knee bind, thigh long axis].
var _leg_hinge_constraints: Array = []
var bind_scales: Dictionary = {}         # uuid -> Quaternion
var animations: Dictionary = {}             # name -> {length, tracks}
var current_clip: String = WAIT_CLIP
var clip_time: float = 0.0
# RUN has only two authored base poses; direction changes rotate the rendered
# root without touching CharacterBody3D's target-facing transform or collider.
var run_motion_initialized: bool = false
var boost_direction_initialized: bool = false
var boost_direction_target: Vector2 = Vector2(0.0, 1.0)
var boost_direction_smoothed: Vector2 = Vector2(0.0, 1.0)
var run_left_handed: bool = false  # Right-handed by default.
# v204: SLIDE is a semantic movement state, not another authored animation.
# Heavy legs reuse Boost_* while moving normally; effects must not infer
# actual BOOST input from current_clip == BOOST_CLIP.
var heavy_slide_run_enabled: bool = false
var locomotion_mode: String = "idle"
var slide_blend_weight: float = 0.0
var slide_blend_start: float = 0.0
var slide_blend_target: float = 0.0
var slide_blend_elapsed: float = SLIDE_BOOST_TRANSITION_SECONDS
var run_direction_target: Vector2 = Vector2(0.0, 1.0)
var run_direction_smoothed: Vector2 = Vector2(0.0, 1.0)
var run_turn_sign: float = 1.0
var boost_turn_sign: float = 1.0
var run_retreat_mode: bool = false
var run_retreat_blend: float = 0.0
# Hold turn side across center-back while forward/back gait is blending.
var run_retreat_turn_sign: float = 1.0
var run_facing_yaw: float = 0.0
var run_upper_yaw_offsets: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
# A positive bank leans toward the right side of the current travel heading.
var run_turn_lean_degrees: float = 0.0
var run_turn_previous_direction: Vector2 = Vector2.ZERO
var blending_for: float = BLEND_SECONDS
var blend_duration: float = BLEND_SECONDS
var _wr05_bridge_clip := ""
var _wr05_authored_hit_segment := PackedVector3Array()
var _wr05_unfitted_sword := Transform3D.IDENTITY
var _wr05_unfitted_gap := -1.0
var _wr05_first_direct_link := false
var _wr05_bridge_source := Transform3D.IDENTITY
var _wr05_bridge_root_y := 0.0
var _wr05_bridge_source_sole := 0.0
var _wr05_bridge_joints := {}
var _wr05_bridge_turns := {} # 関節ごとの、前のコマの目標の向き。回る側を途中で入れ替えないために使う
var _wr05_pickup := false # 3段目を振り抜いた形から、すぐ1段目へつなぐ間
var _wr05_bridge_source_t := -1.0
var _wr05_bridge_anchor := Transform3D.IDENTITY
const WR05_JOIN_DURATION := 0.165
var _wr05_bridge_seconds := WR05_JOIN_DURATION
var _wr05_bridge_late_return := false
var _wr05_f1_release_mechanics: Dictionary = {}
var _wr05_f1_preceding_mechanics: Dictionary = {}
# Apply ease-in/out only to the targeted BOOST -> RUN 0.20s transition.
var boost_to_run_crossfade: bool = false
## 待機で最後に表示した脚の姿勢。近接後の復帰はこの足位置へ着地する。
var _idle_leg_pose: Dictionary = {}
var _idle_leg_set: String = ""
var _idle_waist_y: float = 0.0
var _guard_to_wait_crossfade: bool = false
var combat_playback: bool = false
var step_playback: bool = false
var side_kick_clip_name: String = ""
var side_kick_playback_scale: float = 1.0
var somersault_authored: bool = false
var somersault_final_pose_sampled: bool = false
# Distinguish the grounded landing phase from the airborne Jump pose.
var landing_pose_active: bool = false
# Visual-only idle->walk anticipation. It never sets jump_playback or
# physical landing_active, so movement/STEP/attack remain fully interactive.
var wait_to_run_landing_active: bool = false
var wait_to_run_landing_elapsed: float = 0.0
# Do not depend on a stale / manually edited Android res:// JSON export.
# The integrated generated GDScript always carries both real authored clips.
var embedded_side_kick_restore_attempted: bool = false
var embedded_side_kick_restored: bool = false
var dedicated_side_kick_attempted: bool = false
var dedicated_side_kick_status: String = "NOT CHECKED"
# A complete 360-degree flick uses a continuous blend of authored cardinal
# step poses; forward movement uses the authored Frontstep pose.
var directional_step_active: bool = false
var directional_step_vector: Vector2 = Vector2.UP
var jump_playback: bool = false
var damage_playback: bool = false
var guard_playback: bool = false
var freeze_attack_pose: bool = false
var combat_paused: bool = false
# Assigned by battles only. Preview and menu rigs keep their original clock.
var contact_impact: Node
var sword_bone: Node3D
var katana_drawn_bone: Node3D
var sword_effect_mesh: MeshInstance3D
var sword_effect_bone: Node3D
var prior_rotations: Dictionary = {}
var prior_scales: Dictionary = {}        # uuid -> Quaternion
var prior_offsets: Dictionary = {}          # uuid -> Vector3
var loading_ok: bool = false
var equipment_display_ready: bool = false
var equipment_guard_transition: float = 0.095
var equipment_reaction_speed: float = 1.0
var equipment_damage_scale: float = 1.0
var equipment_melee_attack_speed_scale: float = 1.0
var equipment_guard_speed: float = 1.0
var training_ko_active: bool = false
var _ko_material: ShaderMaterial
var _ko_material_b: ShaderMaterial
const KO_DARK_SHADER = preload("res://shaders/sera_ko_dark.gdshader")
const EnergyOutWave = preload("res://scripts/sera_energy_out_wave.gd")
var _energy_out_wave := EnergyOutWave.new()
# v182: ping-pong only the AUTHORED early windup keyframes while chasing.
# Release jumps to the actual windup endpoint with a 0.025s pose blend.
var attack_windup_active: bool = false
var attack_windup_clip: String = ""
var attack_windup_end: float = 0.0
var attack_windup_phase: float = 0.0
var equipment_handler: RefCounted
const V107Motion = preload("res://scripts/sera_v107_locomotion.gd")
const RunSpeedPolicy = preload("res://scripts/sera_run_speed_policy.gd")
var run_gait_target: float = 1.0
var run_gait_ratio: float = 1.0
var native_run_speed: float = 0.0
# Dedicated R71 C bank; load only for gameplay C. A's V116 remains untouched.
const BirdR71Motion = preload("res://scripts/sera_bird_r71_motion.gd")
const BirdTransitions = preload("res://scripts/sera_bird_r71_transitions.gd")
var bird_transitions: BirdTransitions
var bird_dynamic_written: bool = false
var bird_r71: RefCounted
var bird_r71_sampled: bool = false
var bird_r71_logged: bool = false
var bird_r71_attempted: bool = false
var bird_r71_phase: float = 0.0
var bird_r71_speed: float = 0.0
var bird_r71_ratio: float = 1.0
var bird_r71_angle: float = 0.0
var bird_r71_max: float = 4.0625
var bird_r71_started: bool = false
var bird_r71_filtered_rate: float = 0.0

func _ensure_bird_r71() -> void:
    if bird_r71_attempted or v107 == null or equipment_handler == null \
            or str(equipment_handler.call("current_for","legs")) != "C":
        return
    bird_r71_attempted = true
    var candidate: RefCounted = BirdR71Motion.new()
    if bool(candidate.call("valid",bones)):
        bird_r71 = candidate
        bird_transitions = BirdTransitions.new()
        bird_transitions.sampler = bird_r71
        print("SERA BIRD C R71: bank ready / 2304 frames / 19 joints")
        return
    push_error("SERA BIRD C R71: bank size or skeleton mismatch; legacy RUN prohibited")

func _bird_r71_selected() -> bool:
    return v107 != null and equipment_handler != null and str(equipment_handler.call("current_for","legs")) == "C"

func _bird_dynamic_allowed() -> bool:
    return bird_transitions != null and _bird_r71_selected() and loading_ok \
        and not heavy_slide_run_enabled and not training_ko_active \
        and not combat_playback and not step_playback and not jump_playback \
        and not damage_playback and not guard_playback

func _bird_r71_run() -> bool:
    return bird_r71 != null and _bird_r71_selected() and current_clip in RUN_CLIPS

func get_bird_r71_status() -> String:
    if not _bird_r71_selected():
        return ""
    if bird_r71 == null:
        return "BIRD C / R71 ERROR"
    if bird_transitions != null:
        if bird_transitions.turn_stage != 0:
            return "BIRD C / R71 TURN"
        if bird_transitions.transition == 1:
            return "BIRD C / R71 START"
        if bird_transitions.transition == 2:
            return "BIRD C / R71 STOP"
    if bird_r71_sampled and current_clip in RUN_CLIPS:
        return "BIRD C / R71 RUN"
    if current_clip == BOOST_CLIP:
        return "BIRD C / BOOST"
    return "BIRD C / R71 READY"

func _advance_bird_r71(delta: float) -> void:
    if not _bird_r71_run():
        bird_r71_started = false
        bird_r71_speed = 0.0
        bird_r71_filtered_rate = 0.0
        return
    if combat_paused:
        return
    var dt: float = clampf(delta,0.0,0.10)
    bird_r71_angle = atan2(run_direction_smoothed.x,run_direction_smoothed.y)
    var ref_speed: float = maxf(0.001,bird_r71_max*float(bird_r71.call("direction_reference_speed",bird_r71_angle))/float(bird_r71.call("direction_reference_speed",0.0)))
    if not bird_r71_started:
        bird_r71_started = true
        bird_r71_speed = native_run_speed
        bird_r71_ratio = clampf(bird_r71_speed/ref_speed,0.5,1.6)
        # Enter the closest cyclic pose instead of forcing an arbitrary foot.
        var best: float = INF
        for i in range(16):
            var p: float = float(i)/16.0
            var error: float = 0.0
            for uid in bird_bone_ids:
                var sample: Dictionary = bird_r71.call("sample",uid,bird_r71_angle,p,bird_r71_ratio)
                var previous: Quaternion = prior_rotations.get(uid,(bones[uid] as Node3D).quaternion)
                error += 1.0-absf(previous.dot(sample["rotation"]))
            if error < best:
                best = error
                bird_r71_phase = p
    bird_r71_speed = lerpf(bird_r71_speed,native_run_speed,1.0-exp(-dt/0.075))
    bird_r71_ratio = lerpf(bird_r71_ratio,clampf(bird_r71_speed/ref_speed,0.5,1.6),1.0-exp(-dt/0.10))
    var wanted_rate: float = float(bird_r71.call("phase_rate",bird_r71_angle,bird_r71_speed,bird_r71_ratio))
    bird_r71_filtered_rate = lerpf(bird_r71_filtered_rate,wanted_rate,1.0-exp(-dt/0.055))
    if bird_transitions != null and bird_transitions.transition == 1:
        bird_r71_phase = bird_transitions.start_phase()
    else:
        bird_r71_phase = fposmod(bird_r71_phase+dt*bird_r71_filtered_rate,1.0)

var native_run_speed_smoothed: float = 0.0
var native_correction_gain: float = 0.0
var native_correction_set: String = ""
var native_delta_history: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var native_rotation_history: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var native_correction_alpha: float = 1.0

# Smooth only the additive correction, never the underlying authored gait.
# Local rig coordinates prevent world movement/target yaw from feeding back.
func _update_native_correction(delta: float) -> void:
    var dt: float = clampf(delta,0.0,0.10)
    native_correction_alpha = 1.0-exp(-dt/0.045)
    var legs: String = str(equipment_handler.call("current_for","legs")) if equipment_handler != null else ""
    var running: bool = _adaptive_run_active() and run_motion_initialized and ModularArmor.uses_standard_legs(legs)
    if not running or legs != native_correction_set:
        native_correction_gain = 0.0
        native_run_speed_smoothed = native_run_speed if running else 0.0
        native_delta_history.assign([Vector3.ZERO,Vector3.ZERO])
        native_rotation_history.assign([Quaternion.IDENTITY,Quaternion.IDENTITY])
        native_correction_set = legs if running else ""
    if running:
        native_run_speed_smoothed = lerpf(native_run_speed_smoothed,native_run_speed,1.0-exp(-dt/0.09))
        native_correction_gain = lerpf(native_correction_gain,1.0,1.0-exp(-dt/0.10))

func _native_correction_idle() -> bool:
    for side in range(2):
        if native_delta_history[side].length_squared() > 0.00000001 \
                or absf(native_rotation_history[side].w) < 0.999999:
            return false
    return true

func _solve_native_correction(side: int, foot: Node3D, goal: Transform3D) -> void:
    var source: Transform3D = foot.global_transform
    var frame: Basis = global_basis.orthonormalized()
    var local_delta: Vector3 = frame.inverse()*(goal.origin-source.origin)
    native_delta_history[side] = native_delta_history[side].lerp(local_delta,native_correction_alpha)
    var source_q: Quaternion = source.basis.get_rotation_quaternion()
    var local_source: Quaternion = (frame.inverse()*source.basis).get_rotation_quaternion()
    var local_goal: Quaternion = (frame.inverse()*goal.basis).get_rotation_quaternion()
    var local_rotation: Quaternion = (local_goal*local_source.inverse()).normalized()
    native_rotation_history[side] = native_rotation_history[side].slerp(local_rotation,native_correction_alpha).normalized()
    var world_delta: Quaternion = frame.get_rotation_quaternion()*native_rotation_history[side]*frame.get_rotation_quaternion().inverse()
    goal.origin = source.origin+frame*native_delta_history[side]
    goal.basis = Basis((world_delta*source_q).normalized())
    # Use the same hinge-constrained solve as the native rig, with the
    # current authored knee branch as reference, instead of free IK then
    # projecting it back to the hinge (which could change the branch).
    for chain in _leg_hinge_constraints:
        if chain[5] != foot:
            continue
        var thigh: Node3D = chain[0]
        var knee: Node3D = chain[1]
        var thigh_bind: Quaternion = chain[2]
        var knee_bind: Quaternion = chain[3]
        var axis: Vector3 = chain[4]
        var q: Quaternion = (thigh_bind.inverse()*thigh.quaternion).normalized()
        var reference: Quaternion = (q*_leg_axis_twist(q,axis).inverse()).normalized()
        var knee_reference: Quaternion = _leg_axis_twist((knee_bind.inverse()*knee.quaternion).normalized(),Vector3.RIGHT)
        var ankle: Quaternion = foot.quaternion
        if native_delta_history[side].length_squared() > 0.00000001:
            _fit_hinge_ankle_goal(chain,goal,reference,knee_reference)
        if not bool(chain[6]):
            # Standard low-speed correction is position-only. Keep the
            # local flexion rather than counter-rotating against the shin.
            foot.quaternion = ankle
        else:
            foot.global_basis = goal.basis
        return

var _normal_sword_bank:Dictionary={}
var _normal_sword_nodes:Dictionary={}

var v107: V107Motion
var v107_floor_y: float = -0.03556323
# Reset rendered contact history when the equipped standard legs change.
var standard_ankle_floor_set: String = ""
# Last rendered contact envelope, captured on START and STOP.
var standard_ankle_contact_weights: Vector2 = Vector2.ZERO
var neon_run_fit_elapsed: float = 0.0
const NeonRace = preload("res://scripts/sera_neon_race.gd")
const NeonHighGait = preload("res://scripts/sera_neon_high_gait.gd")
const NeonWaistBank = preload("res://scripts/sera_neon_waist_bank.gd")
const NEON_WAIST_IDLE_LIFT := 0.090
const NEON_WAIST_REACH_RESERVE := 0.012
var neon_race_elapsed: float = 0.0
var neon_race_enabled: bool = true
var _neon_race_influence: float = 0.0
var _neon_race_turn_direction: Vector2 = Vector2.ZERO
var _neon_race_turn_time: float = 1.0
var _neon_race_last_height: float = 0.0
var _neon_race_last_axis: Vector3 = Vector3.BACK
var _neon_race_link_axis: Vector3 = Vector3.BACK
var _neon_race_release: Array[bool] = [false,false]
var _neon_race_link_height: float = 0.0
var _neon_race_last_root: Vector3 = Vector3.ZERO
var _neon_race_link_root: Vector3 = Vector3.ZERO
var _neon_race_last_ankles: Array[Vector3] = [Vector3.INF,Vector3.INF]
var _neon_race_link_ankles: Array[Vector3] = [Vector3.INF,Vector3.INF]
var _neon_race_last_support: Array[bool] = [false,false]
var _neon_race_link_support: Array[bool] = [false,false]
var neon_run_pelvis_rise: float = 0.0
var neon_run_previous_sole: Vector2 = Vector2.INF
# Last presented root before the per-frame attachment compensation.
var standard_visual_root_y: float = INF
var _planning_locomotion := false
# The greatsword waits in its own stance, not in the one-handed idle. START,
# STOP and turning on the spot must aim at the stance WAIT really displays.
var _heavy_ready: Dictionary = {}
var _planning_ready_stance := false
# World attitude of each boot [L, R]: the one it leaves, and the one it lands in.
var _heavy_boot_from: Array[Basis] = []
var _heavy_boot_to: Array[Basis] = []
var _heavy_boot_leave := Vector2.ZERO
var _heavy_boot_arrive := Vector2.ZERO
# Grip on the outgoing swing. The run carry holds the handle differently.
var _heavy_mount_from := Transform3D.IDENTITY
var _heavy_mount_blend := false
var _heavy_two_hands := false
var _heavy_carrying := false
# Each boot's ankle at the moment its step lets go of the ground.
var _heavy_boot_hold: Array = [null, null]
var _heavy_boot_turn: Array = [null, null]
var _heavy_boot_clock := INF
const START_LAND_HEIGHT := 0.045
const HEAVY_FOOT_IDS := ["0c3eaba5-a458-69e8-82a2-953db329f62a", "5ca5a292-ba81-ea2a-ff06-f12b60e9c3bb"]
# Swing -> run: the blade travels as one object, the ankles leave from where
# they were drawn. Clock < 0 means there is nothing to join.
const HEAVY_CARRY_SECONDS := 0.32
var _heavy_carry_way := 0.0 # turn direction round the front; 0 = the short way
var _heavy_carry_clock := -1.0
var _heavy_carry_from := Transform3D.IDENTITY
var _heavy_carry_roll := 0.0
var _heavy_ankle_join := false
var _heavy_ankle_raw: Array[Vector3] = []
# First stride of the foot that pushes off second.
const FIRST_STRIDE_LIFT := 0.15
const FIRST_STRIDE_REACH_SOFT := 0.06
const FIRST_STRIDE_JOIN := 0.72
var _first_stride: Dictionary = {}
# A sharp change of direction is being blended (see _blend_run_cut).
var _run_cut := false
var bird_authoring: Dictionary = {}
var bird_bone_ids: Array[String] = []
var head_c_proxy: Node3D
var head_c_proxy_base_position: Vector3 = Vector3.ZERO
var foot_contact_initialized: bool = false
var foot_lifted: Dictionary = {"L": false, "R": false}
var foot_contact_elapsed: float = 1.0

func _ready() -> void:
    neon_race_enabled=not bool(get_meta("sera_neon_legacy_preview",false))
    var source: String = ""
    if FileAccess.file_exists(SOURCE_PATH):
        source = FileAccess.get_file_as_string(SOURCE_PATH)
    if source.is_empty():
        source = EMBEDDED.get_json()
    if source.is_empty():
        push_error("Sera model data is missing")
        return
    var parsed: Variant = JSON.parse_string(source)
    if not (parsed is Dictionary):
        push_error("Cannot parse Blockbench data")
        return
    var data: Dictionary = parsed
    # Shared combat builds Player/SeraRig below the battle; no other scene
    # opts in. Read the same restore request once, before any equipment is built.
    var player_parent := get_parent()
    var battle_root: Node = player_parent.get_parent() if player_parent != null else null
    var quad_loadout := battle_root != null and bool(battle_root.get_meta("sera_quad_lazy_loadout", false)) and (
        not bool(get_meta("sera_static_equipment_display", false)) and not bool(get_meta("sera_screening_only", false)))
    # タイトル・ネクサス・格納庫の展示機も、着けている装備の分だけを組み立てる。
    # 着せ替えで選んだ機体は、select_part がその場で足す。
    # 構えの間は sera_nexus_static_pose_only が外れるので、別の印に控える。
    var on_demand := not quad_loadout and bool(get_meta("sera_nexus_static_pose_only", false))
    if on_demand:
        set_meta("sera_display_on_demand", true)
    if quad_loadout or on_demand:
        # 装備を決め打ちにする戦い(works_gate)は、保存した装備を読まずにこちらを着せる。
        var request: Dictionary = get_meta("sera_fixed_loadout") if has_meta("sera_fixed_loadout") else EQUIPMENT_SCRIPT.read_restore_requests(self)
        set_meta("sera_quad_restore_request", request)
    _build_model(data)
    if not preload("res://scripts/sera_wr03_model.gd").install(self):
        push_warning("WR03 native mesh unavailable. Keeping stock meshes.")
    else:
        preload("res://scripts/sera_wr03_model.gd").install_others(self, TwinArms.KATANA_MODELS)
    if bool(get_meta("sera_static_equipment_display", false)):
        set_meta("equipment_init_stage", "bird")
        call("_install_bird_model")
        set_meta("equipment_init_stage", "equipment")
        call("_initialize_equipment_display")
        if bool(get_meta("sera_nexus_static_pose_only", false)):
            # The actual NEXUS exhibition only samples its two historical
            # pose names. WAIT is also required for bird-joint fallback.
            var exhibit_clips: Array[String] = [WAIT_CLIP, "NEXUS_pose", "NEXUSpose"]
            _build_animations(data, exhibit_clips)
        else:
            _build_animations(data)
        _merge_bird_animation_tracks()
        set_process(false)
        return
    _install_bird_model()
    _cache_leg_hinge_constraints()
    _build_animations(data)
    COMBO_RECOVERY.install(self)
    katana_noto.install(self)
    blowback.install(self)
    greatsword.playback_fps = float(get_meta("wr05_fps", HeavySword.DEFAULT_FPS))
    greatsword.install_clips(animations)
    claws.install_clips(animations)
    twin_arms.install_clips(animations)
    hammer.install_clips(animations)
    _merge_authored_katana_second_clip()
    _build_katana_second_strike()
    # Standard was just parsed and all its authored clips have been built.
    # Only a distinct authoring file can supply additional side kicks.
    if KICK_AUTHORING_SOURCE != SOURCE_PATH:
        _merge_authored_side_kick_clips()
    # A dedicated, small Godot script resource is independent of both the
    # live JSON and the large generated whole-model GDScript. It also maps
    # authored UUIDs to runtime joint names if an older file changed UUIDs.
    _restore_dedicated_side_kicks()
    _restore_embedded_side_kicks()
    _merge_bird_animation_tracks()
    _initialize_equipment_display()
    # Use the author's Standard melee1/Melee2/Melee3 chain and pre-experiment recovery
    # from animations; retain overrides only for the approved branch attacks.
    _normal_sword_bank=NORMAL_SWORD_POSE.make_tracks(self, false)
    if normal_n04_enabled():
        normal_n04.install(animations, bones)
    lance_motion.install(animations, bones)
    rapier_motion.install(animations, bones)
    for uid in bones:
        var bone:Node3D=bones[uid]
        _normal_sword_nodes[str(bone.name)]=bone
    loading_ok = (bones.size() > 0 and animations.has(WAIT_CLIP)
        and animations.has(RUN_CLIP) and animations.has(RUN_BACK_CLIP)
        and animations.has(RUN_RIGHT_CLIP) and animations.has(RUN_LEFT_CLIP)
        and animations.has(BOOST_CLIP) and animations.has(BOOST_BACK_CLIP)
        and animations.has(BOOST_RIGHT_CLIP) and animations.has(BOOST_LEFT_CLIP)
        and animations.has(MELEE_APPROACH_CLIP)
        and animations.has(STRIKE_CLIP) and animations.has(STRIKE_2_CLIP)
        and animations.has(STRIKE_3_CLIP) and animations.has(STEP_RIGHT_CLIP)
        and animations.has(STEP_LEFT_CLIP) and animations.has(STEP_BACK_CLIP)
        and animations.has(STEP_FORWARD_CLIP)
        and animations.has(DAMAGE_CLIP) and animations.has(JUMP_CLIP)
        and animations.has(GUARD_CLIP)
        and animations.has(GUARD_REACTION_CLIP) and animations.has(BASH_CLIP))
    if not loading_ok:
        push_error("Sera hierarchy or animation missing; equipment display ready: " + str(equipment_display_ready))
        return
    _apply_animation(0.0)
    # First frame must already contact the visual floor (no one-frame float).
    equipment_handler.call("snap_grounded_sole_to_floor")
    _build_motion_afterimage_pool()
    equipment_handler.call("sync_afterimages")
    # Independent camera-dependent contours; no alteration of source materials.
    var ink := OUTLINE_SCRIPT.new()
    ink.name = "ViewEdges"
    add_child(ink)
    # Must update the authored blade transforms before main.gd tests contact.
    process_priority = -1
    set_process(true)

func _initialize_equipment_display() -> void:
    # Mesh alternatives reuse the original animated pivots/UUIDs unchanged.
    set_meta("equipment_init_stage", "handler new")
    equipment_handler = EQUIPMENT_SCRIPT.new()
    if equipment_handler == null:
        return
    set_meta("equipment_init_stage", "handler setup")
    equipment_handler.call("setup", self)
    set_meta("equipment_init_stage", "slot validation")
    # The SAME material classification is used in combat, NEXUS, LAB and
    # equipment/warehouse viewers. All selectable sets are shaded on build.
    equipment_display_ready = bones.size() > 0
    for slot in ["head", "torso", "arms", "legs"]:
        if equipment_handler.call("options_for", slot).is_empty():
            equipment_display_ready = false
            push_warning("SERA equipment display missing slot: " + slot)
    MaterialShading.apply_to_rig(self)
    EquipmentPaint.apply_to_rig(self)
    set_meta("equipment_init_stage", "complete")

func set_equipment_motion_scales(damage_scale: float, guard_speed: float,
        transition: float, reaction_type: String) -> void:
    equipment_damage_scale = clampf(damage_scale, 0.5, 2.0)
    equipment_guard_speed = clampf(guard_speed, 0.5, 2.0)
    equipment_guard_transition = clampf(transition, 0.04, 0.25)
    equipment_reaction_speed = 1.3 if reaction_type == "small" else (
        0.8 if reaction_type == "large" else 1.0)

func set_melee_attack_speed_scale(scale: float) -> void:
    # Weight affects the authored sword/Bash clip clock, without retiming
    # HIT_STOP, combo input windows, or dedicated kick locomotion.
    equipment_melee_attack_speed_scale = clampf(scale, 0.5, 2.0)

func set_heavy_slide_run_enabled(enabled: bool) -> void:
    heavy_slide_run_enabled = enabled

# Actual rendered front (Head is stabilized and visually aimed at boss).
# The collision root faces the locked enemy, while RUN Waist rotates
# independently. Resolve a visible bone for the directional UI/combos.
# Head C uses the same bone orientation, so this works for all head sets.
func set_locomotion_head_target(point: Vector3, active: bool) -> void:
    if not active or not lock_head_target_valid:
        lock_head_yaw_ready = false
    lock_head_target_world = point
    lock_head_target_valid = active

func _neck_limit_basis(value: Basis, limits: Vector3) -> Basis:
    var angles: Vector3 = value.orthonormalized().get_euler(EULER_ORDER_YXZ)
    var radians := limits * (PI / 180.0)
    return Basis.from_euler(angles.clamp(-radians, radians), EULER_ORDER_YXZ)

func _neck_inside(value: Basis, limits: Vector3) -> bool:
    var angles: Vector3 = value.orthonormalized().get_euler(EULER_ORDER_YXZ).abs() * (180.0 / PI)
    return angles.x <= limits.x + 0.0001 and angles.y <= limits.y + 0.0001 and angles.z <= limits.z + 0.0001

func _neck_head_envelope(neck_local: Basis, desired_local: Basis) -> Basis:
    # Both the local head stop and accumulated chest-to-head stop are enforced.
    var limited: Basis = _neck_limit_basis(desired_local, HEAD_LIMIT_DEG)
    if _neck_inside(neck_local * limited, HEAD_CHEST_LIMIT_DEG):
        return limited
    var q: Quaternion = limited.get_rotation_quaternion()
    var lo: float = 0.0
    var hi: float = 1.0
    for i in range(14):
        var mid: float = (lo+hi)*0.5
        var b := Basis(Quaternion.IDENTITY.slerp(q, mid))
        if _neck_inside(b, HEAD_LIMIT_DEG) and _neck_inside(neck_local*b, HEAD_CHEST_LIMIT_DEG):
            lo = mid
        else:
            hi = mid
    return Basis(Quaternion.IDENTITY.slerp(q, lo))

func _apply_locomotion_head_lock(delta: float) -> void:
    # Gameplay explicitly supplies a target; NEXUS and authored combat,
    # hit reactions, jumps, steps, guards and KO keep their original poses.
    if not lock_head_target_valid or combat_playback or damage_playback \
            or guard_playback or step_playback or jump_playback or training_ko_active:
        lock_head_yaw_ready = false
        return
    if current_clip != WAIT_CLIP and current_clip != BOOST_CLIP and current_clip not in RUN_CLIPS:
        lock_head_yaw_ready = false
        return
    var head: Node3D = bones.get(RUN_HEAD_BONE_UUID) as Node3D
    if not is_instance_valid(head):
        lock_head_yaw_ready = false
        return
    var aim_origin: Vector3 = head.global_position
    if is_instance_valid(head_c_proxy) and equipment_handler != null \
            and str(equipment_handler.call("current_for", "head")) == "C":
        aim_origin = head_c_proxy.global_position
    var aim: Vector3 = lock_head_target_world-aim_origin
    aim.y = 0.0
    if aim.length_squared() <= 0.000001:
        return
    # YXZ isolates world heading (Y) from pitch (X) and roll (Z).
    # Aim smoothly along the shortest world-yaw arc, independently of
    # body yaw and the freshly sampled pose. Preserve the pitch/roll policy.
    var parent: Node3D = head.get_parent() as Node3D
    if parent == null:
        return
    var neck_local: Basis = _neck_limit_basis(parent.basis, NECK_LIMIT_DEG)
    parent.quaternion = neck_local.get_rotation_quaternion().normalized()
    # Preserve HEAD C's distinct aiming pivot after adjusting the neck.
    aim_origin = head.global_position
    if is_instance_valid(head_c_proxy) and equipment_handler != null \
            and str(equipment_handler.call("current_for", "head")) == "C":
        aim_origin = head_c_proxy.global_position
    aim = lock_head_target_world - aim_origin
    aim.y = 0.0
    if aim.length_squared() <= 0.000001:
        aim = -head.global_basis.z
        aim.y = 0.0
    var e: Vector3 = head.global_basis.orthonormalized().get_euler(EULER_ORDER_YXZ)
    var neck: Vector3 = parent.global_basis.orthonormalized().get_euler(EULER_ORDER_YXZ)
    e.x = lerpf(e.x, neck.x, LOCK_HEAD_NECK_TILT_WEIGHT) * (1.0-LOCK_HEAD_LEVEL_WEIGHT)
    e.z = lerpf(e.z, neck.z, LOCK_HEAD_NECK_TILT_WEIGHT) * (1.0-LOCK_HEAD_LEVEL_WEIGHT)
    var desired_yaw: float = atan2(-aim.x, -aim.z)
    if not lock_head_yaw_ready:
        lock_head_yaw = e.y
        lock_head_yaw_ready = true
    var dt: float = clampf(delta, 0.0, 0.10)
    var error: float = wrapf(desired_yaw-lock_head_yaw, -PI, PI)
    var max_step: float = deg_to_rad(LOCK_HEAD_YAW_MAX_SPEED)*dt
    var step: float = clampf(error*(1.0-exp(-LOCK_HEAD_YAW_RESPONSE*dt)), -max_step, max_step)
    if absf(error) <= deg_to_rad(0.15) and absf(error) <= max_step:
        step = error
    lock_head_yaw = wrapf(lock_head_yaw+step, -PI, PI)
    e.y = lock_head_yaw
    var requested_world: Basis = Basis.from_euler(e, EULER_ORDER_YXZ)
    var parent_world: Basis = parent.global_basis.orthonormalized()
    var head_local: Basis = _neck_head_envelope(neck_local, parent_world.inverse()*requested_world)
    head.quaternion = head_local.get_rotation_quaternion().normalized()
    var final_basis: Basis = parent_world*head_local
    # Feed back the displayed orientation to prevent windup at the stop.
    lock_head_yaw = final_basis.get_euler(EULER_ORDER_YXZ).y
    if is_instance_valid(head_c_proxy):
        var proxy_parent: Node3D = head_c_proxy.get_parent() as Node3D
        if proxy_parent != null:
            head_c_proxy.quaternion = (proxy_parent.global_basis.orthonormalized().inverse()*final_basis).get_rotation_quaternion().normalized()

# Only the authored three-hit one-handed chain. All combat and target
# mechanics are unchanged; use the lock point already supplied to this rig.
func _apply_normal_sword_gaze(delta: float) -> void:
    if _apply_one_hand_gaze(delta):
        _sword_gaze_yaw_ready = false
        return
    var influence: float = SwordGaze.weight(current_clip, clip_time,
        equipment_handler != null and (get_equipment_selection("weapon_r") in ModularArmor.LANCES or _rapier_equipped()))
    if influence <= 0.00001 or not combat_playback or not lock_head_target_valid \
            or guard_playback or damage_playback or step_playback or jump_playback:
        _sword_gaze_yaw_ready = false
        return
    var head: Node3D = bones.get(RUN_HEAD_BONE_UUID) as Node3D
    var neck: Node3D = bones.get(RUN_NECK_BONE_UUID) as Node3D
    if not is_instance_valid(head) or not is_instance_valid(neck):
        _sword_gaze_yaw_ready = false
        return
    var origin := head.global_position
    if is_instance_valid(head_c_proxy) and get_equipment_selection("head") == "C":
        origin = head_c_proxy.global_position
    var ray := lock_head_target_world - origin
    if Vector2(ray.x, ray.z).length_squared() <= 0.0001:
        _sword_gaze_yaw_ready = false
        return
    var starting: Basis = head.global_basis.orthonormalized()
    var authored: Vector3 = starting.get_euler(EULER_ORDER_YXZ)
    if not _sword_gaze_yaw_ready:
        _sword_gaze_yaw_ready = true
        _sword_gaze_yaw = authored.y
    var requested_yaw := atan2(-ray.x, -ray.z)
    _sword_gaze_yaw = SwordGaze.chase_yaw(_sword_gaze_yaw, requested_yaw, 0.0 if combat_paused else delta)
    var neck_angles: Vector3 = neck.basis.orthonormalized().get_euler(EULER_ORDER_YXZ)
    var stop := deg_to_rad(NECK_LIMIT_DEG.y)
    var turn := 0.28 * wrapf(_sword_gaze_yaw - authored.y, -PI, PI)
    neck_angles.y = lerp_angle(neck_angles.y, clampf(neck_angles.y + turn, -stop, stop), influence)
    neck.quaternion = Basis.from_euler(neck_angles, EULER_ORDER_YXZ).get_rotation_quaternion()
    var aim := SwordGaze.world_look(authored, _sword_gaze_yaw, ray).get_rotation_quaternion()
    var world := Basis(starting.get_rotation_quaternion().slerp(aim, influence))
    var joint_world: Basis = neck.global_basis.orthonormalized()
    var limited := _neck_head_envelope(neck.basis.orthonormalized(), joint_world.inverse() * world)
    head.quaternion = limited.get_rotation_quaternion()
    if is_instance_valid(head_c_proxy):
        var proxy_parent: Node3D = head_c_proxy.get_parent_node_3d()
        if is_instance_valid(proxy_parent):
            head_c_proxy.quaternion = (proxy_parent.global_basis.orthonormalized().inverse() * joint_world * limited).get_rotation_quaternion()



## 片手剣の3段と、その後の戻り。顔は、動きの表の首と頭ではなく、いつも敵(いなければ正面)から決める。
## 表の頭は、段の終わりから戻りにかけて、胸が横を向いたまま待機の首の角度へ戻るので、顔まで横を向いてしまう。
## 扱った時は true。槍とレイピアは、これまでどおり上の計算を使う。
func _apply_one_hand_gaze(delta: float) -> bool:
    var recovering := current_clip in COMBO_RECOVERY.CLIPS
    if not (recovering or combat_playback and current_clip in [STRIKE_CLIP, STRIKE_2_CLIP, STRIKE_3_CLIP]) \
            or guard_playback or damage_playback or step_playback or jump_playback \
            or equipment_handler == null \
            or ModularArmor.sword_motion_set(get_equipment_selection("weapon_r")) not in ["A", "AMB"] \
            or get_equipment_selection("weapon_r") in ModularArmor.LANCES or _rapier_equipped():
        _one_hand_gaze.stop()
        return false
    var head: Node3D = bones.get(RUN_HEAD_BONE_UUID) as Node3D
    var neck: Node3D = bones.get(RUN_NECK_BONE_UUID) as Node3D
    if not is_instance_valid(head) or not is_instance_valid(neck):
        _one_hand_gaze.stop()
        return false
    var front: Vector3 = -get_parent_node_3d().global_basis.z
    var proxy: bool = is_instance_valid(head_c_proxy) and get_equipment_selection("head") == "C"
    var ray := lock_head_target_world - (head_c_proxy if proxy else head).global_position
    if not lock_head_target_valid or Vector2(ray.x, ray.z).length_squared() <= 0.0001:
        ray = front
    # 戻りの終わりは、待機の首と頭へ渡す。
    var left := float(animations[current_clip]["length"]) - clip_time if recovering else INF
    _one_hand_gaze.present(neck, head, ray, 0.0 if combat_paused else delta, smoothstep(0.0, SwordGaze.HAND_OVER, left), current_clip == STRIKE_3_CLIP)
    if is_instance_valid(head_c_proxy):
        var proxy_parent: Node3D = head_c_proxy.get_parent_node_3d()
        if is_instance_valid(proxy_parent):
            head_c_proxy.quaternion = (proxy_parent.global_basis.orthonormalized().inverse() * head.global_basis.orthonormalized()).get_rotation_quaternion()
    return true


func get_visible_facing_pivot() -> Node3D:
    if not loading_ok:
        return null
    for uid in [RUN_HEAD_BONE_UUID, RUN_CHEST_BONE_UUID, RUN_ROOT_BONE_UUID]:
        var pivot: Node3D = bones.get(uid) as Node3D
        if not is_instance_valid(pivot):
            continue
        var forward: Vector3 = -pivot.global_transform.basis.z
        forward.y = 0.0
        if forward.length_squared() > 0.0001:
            return pivot
    return null


# The authored Torso pivot supplies the visible body center used by the
# lock-direction UI. It does not affect physics, bone posing or the camera.
func get_visible_torso_world() -> Vector3:
    var torso: Node3D = bones.get(RUN_TORSO_BONE_UUID) as Node3D
    if loading_ok and is_instance_valid(torso):
        return torso.global_position
    return global_position + Vector3.UP * 1.05


func get_locomotion_mode() -> String:
    return locomotion_mode


func _set_slide_blend_target(weight: float, immediate: bool = false) -> void:
    var requested: float = clampf(weight, 0.0, 1.0)
    if immediate:
        slide_blend_weight = requested
        slide_blend_start = requested
        slide_blend_target = requested
        slide_blend_elapsed = SLIDE_BOOST_TRANSITION_SECONDS
        return
    if is_equal_approx(requested, slide_blend_target):
        return
    # Reverse from the current visible pose, never a preset endpoint.
    slide_blend_start = slide_blend_weight
    slide_blend_target = requested
    slide_blend_elapsed = 0.0


func _advance_slide_blend(delta: float) -> void:
    if slide_blend_elapsed >= SLIDE_BOOST_TRANSITION_SECONDS:
        return
    slide_blend_elapsed = minf(SLIDE_BOOST_TRANSITION_SECONDS,
        slide_blend_elapsed + maxf(delta, 0.0))
    var t: float = clampf(slide_blend_elapsed /
        SLIDE_BOOST_TRANSITION_SECONDS, 0.0, 1.0)
    var smooth: float = t * t * (3.0 - 2.0 * t)
    slide_blend_weight = lerpf(slide_blend_start, slide_blend_target, smooth)


# The back-nozzle FX follows a *visible* BOOST pose during thumb turns:
# confirmed BOOST, the 0.50s pose hold and the remaining 0.20s RUN crossfade.
# SLIDE reuses Boost_* for heavy legs but is NOT a true BOOST pose here.
func is_boost_exhaust_pose_visible() -> bool:
    if not loading_ok or training_ko_active or combat_playback or step_playback \
            or guard_playback or damage_playback or jump_playback:
        return false
    if current_clip == BOOST_CLIP:
        return locomotion_mode == "boost" or locomotion_mode == "boost_grace"
    return (current_clip == RUN_CLIP and boost_to_run_crossfade
        and blending_for < blend_duration)

# Future VFX connections: SLIDE enables legs only, confirmed BOOST also
# enables the back booster. The visual pose hold is separately tracked by
# is_boost_exhaust_pose_visible(), not by a heavyweight SLIDE state.
# These are intent channels only; no new thruster particles are created yet.
func get_thruster_intent() -> Dictionary:
    return {
        "legs": locomotion_mode == "slide" or locomotion_mode == "boost",
        "back": locomotion_mode == "boost"
    }

# v206: Only the combat controller may activate authored back-nozzle VFX.
# This does not change gameplay animations or SLIDE's legs-only intent.
func update_back_thruster_fx(active: bool, exhaust_world: Vector3,
        delta: float, backstroke_weight: float = 0.0,
        left_sector_world: Vector3 = Vector3.ZERO,
        acceleration_burst: bool = false,
        melee_sustain: bool = false) -> void:
    if equipment_handler != null:
        equipment_handler.call("update_back_thruster_fx",
            active, exhaust_world, delta, backstroke_weight,
            left_sector_world, acceleration_burst, melee_sustain)

## Equipment categories are intentionally independent of animation clips.
func get_equipment_options(slot: String) -> Array:
    return equipment_handler.call("options_for", slot) if equipment_handler != null else []

func get_equipment_selection(slot: String) -> String:
    return str(equipment_handler.call("current_for", slot)) if equipment_handler != null else ""


func get_equipment_saved_selection(slot: String) -> String:
    return str(equipment_handler.call("saved_for", slot)) if equipment_handler != null else ""

func get_equipment_two_handed_blocker(slot: String) -> Dictionary:
    return (equipment_handler.call("two_handed_blocker", slot)
        if equipment_handler != null else {})


func get_equipment_visible_meshes(slot: String) -> Array:
    return (equipment_handler.call("visible_meshes_for", slot)
        if equipment_handler != null else [])


# Indexed once per arm change. The locomotion planner and visible rig
# must sample the same destination when braking into the lowered stance.
const VespaRunLayer = preload("res://scripts/sera_vespa_run.gd")
var _vespa_run := VespaRunLayer.new()

var _vespa_upper: Dictionary = {}
var _vespa_stance: Dictionary = {}
var _vespa_exhibit: Dictionary = {}


## その機体の、部位ごとの骨の位置。足裏の高さを後から測る時も同じ表を読む。
func armor_bind_positions(slot: String, set_id: String) -> Dictionary:
    var fitted: Dictionary = ModularArmor.SLOT_BIND.get(slot, {})
    if set_id == NeonProfile.SET:
        match slot:
            "torso": fitted = NeonProfile.TORSO_BIND
            "arms": fitted = NeonProfile.ARMS_BIND
            "legs": fitted = NeonProfile.LEGS_BIND
    if set_id == ModularArmor.TIN:
        match slot:
            "torso": fitted = ModularArmor.TIN_TORSO_BIND
            "arms": fitted = ModularArmor.TIN_ARM_BIND
            "legs": fitted = ModularArmor.TIN_LEG_BIND
    if set_id == ModularArmor.S13:
        match slot:
            "torso": fitted = ModularArmor.S13_TORSO_BIND
            "arms": fitted = ModularArmor.S13_ARM_BIND
            "legs": fitted = ModularArmor.S13_LEG_BIND
    if set_id == ModularArmor.KRG:
        match slot:
            "torso": fitted = ModularArmor.KRG_TORSO_BIND
            "arms": fitted = ModularArmor.KRG_ARM_BIND
            "legs": fitted = ModularArmor.KRG_LEG_BIND
    if set_id == ModularArmor.AST:
        match slot:
            "torso": fitted = ModularArmor.AST_TORSO_BIND
            "arms": fitted = ModularArmor.AST_ARM_BIND
            "legs": fitted = ModularArmor.AST_LEG_BIND
    if set_id == ModularArmor.SUI:
        match slot:
            "torso": fitted = ModularArmor.SUI_TORSO_BIND
            "arms": fitted = ModularArmor.SUI_ARM_BIND
            "legs": fitted = ModularArmor.SUI_LEG_BIND
    if set_id == ModularArmor.MAR:
        match slot:
            "torso": fitted = ModularArmor.MAR_TORSO_BIND
            "arms": fitted = ModularArmor.MAR_ARM_BIND
            "legs": fitted = ModularArmor.MAR_LEG_BIND
    if set_id == ModularArmor.TWN:
        match slot:
            "torso": fitted = ModularArmor.TWN_TORSO_BIND
            "arms": fitted = ModularArmor.TWN_ARM_BIND
            "legs": fitted = ModularArmor.TWN_LEG_BIND
    if set_id == ModularArmor.IVR:
        match slot:
            "torso": fitted = ModularArmor.IVR_TORSO_BIND
            "arms": fitted = ModularArmor.IVR_ARM_BIND
            "legs": fitted = ModularArmor.IVR_LEG_BIND
    if ModularArmor.OWN_BINDS.has(set_id):
        fitted = ModularArmor.OWN_BINDS[set_id].get(slot, fitted)
    if ModularArmor.Rabbit.SETS.has(set_id) and (ModularArmor.Rabbit.SETS[set_id] as Dictionary).has(slot):
        fitted = ModularArmor.Rabbit.SETS[set_id][slot]
    if ModularArmor.Scrap.has(set_id):
        fitted = (ModularArmor.Scrap.BIND[set_id] as Dictionary).get(slot, fitted)
    if set_id in ModularArmor.Letters.IDS:
        fitted = ModularArmor.Letters.BIND[set_id].get(slot, fitted)
    if set_id == ModularArmor.S04:
        if slot == "arms":
            fitted = ModularArmor.S04_ARM_BIND
        elif slot == "legs":
            fitted = ModularArmor.S04_LEG_BIND
    if set_id == ModularArmor.R07:
        match slot:
            "head": fitted = ModularArmor.R07_HEAD_BIND
            "torso": fitted = ModularArmor.R07_TORSO_BIND
            "arms": fitted = ModularArmor.R07_ARM_BIND
            "legs": fitted = ModularArmor.R07_LEG_BIND
    if ModularArmor.MechSix.has(set_id):
        fitted = ModularArmor.MechSix.bind(set_id, slot, fitted)
    if slot == "head" and ModularArmor.BodyShape.has(set_id): # 首を伸ばした頭
        fitted = {"Head": ModularArmor.HEAD_BIND["Head"] + Vector3.UP * ModularArmor.BodyShape.neck(set_id)}
    return fitted


func apply_armor_bind(slot: String, modular: bool, set_id: String = "") -> void:
    var fitted := armor_bind_positions(slot, set_id)
    if slot == "arms":
        _vespa_run.reset()
        _vespa_upper.clear()
        _vespa_stance.clear()
        _vespa_exhibit.clear()
        if set_id == HandRules.VESPA_ARMS:
            fitted = VespaPose.ARM_BIND
            for uid in bones:
                var joint_name := String((bones[uid] as Node3D).name)
                if VespaPose.EXHIBIT.has(joint_name):
                    _vespa_exhibit[uid] = VespaPose.EXHIBIT[joint_name]
                if VespaPose.UPPER.has(joint_name):
                    _vespa_upper[uid] = VespaPose.UPPER[joint_name]
                elif VespaPose.STANCE.has(joint_name):
                    _vespa_stance[uid] = VespaPose.STANCE[joint_name]
    _set_equipment_bind_positions(fitted, modular)
    if slot == "legs" and not _leg_hinge_constraints.is_empty():
        _cache_leg_hinge_constraints(bool(LONG_LEGS.get(set_id, {}).get("retarget", false)))


func apply_modular_shoulder_bind(fitted: bool, arms: String = "") -> void:
    var mount: Dictionary = (VespaPose.SHOULDER_BIND if arms == HandRules.VESPA_ARMS
        else ModularArmor.SHOULDER_BIND)
    if arms == ModularArmor.S04:
        mount = ModularArmor.S04_SHOULDER_BIND
    if arms == ModularArmor.R07:
        mount = ModularArmor.R07_SHOULDER_BIND
    if arms == ModularArmor.TIN:
        mount = ModularArmor.TIN_SHOULDER_BIND
    if arms == ModularArmor.S13:
        mount = ModularArmor.S13_SHOULDER_BIND
    if arms == ModularArmor.KRG:
        mount = ModularArmor.KRG_SHOULDER_BIND
    if ModularArmor.Scrap.has(arms):
        mount = ModularArmor.Scrap.BIND[arms]["shoulder"]
    if ModularArmor.Rabbit.SETS.has(arms):
        mount = ModularArmor.Rabbit.SETS[arms]["shoulder"]
    if arms == ModularArmor.SUI:
        mount = ModularArmor.SUI_SHOULDER_BIND
    if arms == ModularArmor.MAR:
        mount = ModularArmor.MAR_SHOULDER_BIND
    if arms == ModularArmor.TWN:
        mount = ModularArmor.TWN_SHOULDER_BIND
    if arms == ModularArmor.IVR:
        mount = ModularArmor.IVR_SHOULDER_BIND
    if ModularArmor.OWN_BINDS.has(arms):
        mount = ModularArmor.OWN_BINDS[arms]["shoulder"]
    if arms in ModularArmor.Letters.IDS:
        mount = ModularArmor.Letters.BIND[arms]["shoulder"]
    if arms == ModularArmor.AST:
        mount = ModularArmor.AST_SHOULDER_BIND
    if ModularArmor.MechSix.has(arms):
        mount = ModularArmor.MechSix.SETS[arms]["shoulder"]
    if arms == NeonProfile.SET and equipment_handler.call("current_for", "torso") == NeonProfile.SET:
        mount = NeonProfile.SHOULDER_BIND
    _set_equipment_bind_positions(mount, fitted)


func _set_equipment_bind_positions(fitted: Dictionary, modular: bool) -> void:
    for uid in bones:
        var joint: Node3D = bones[uid]
        var joint_name := String(joint.name)
        if not fitted.has(joint_name):
            continue
        var current: Vector3 = bind_positions[uid]
        if not modular and not _original_armor_binds.has(uid):
            continue
        if not _original_armor_binds.has(uid):
            _original_armor_binds[uid] = current
        var next: Vector3 = fitted[joint_name] if modular else _original_armor_binds[uid]
        # Preserve the already sampled animation offset when swapping in
        # NEXUS. Future samples read the same bind from bind_positions.
        joint.position += next - current
        bind_positions[uid] = next
        if not modular:
            _original_armor_binds.erase(uid)


func set_equipment_selection(slot: String, set_id: String) -> bool:
    if equipment_handler == null:
        return false
    var prior := get_equipment_selection(slot)
    var worn := EquipmentPaint.worn_sets(self)
    var changed: bool = bool(equipment_handler.call("select_part", slot, set_id))
    if changed:
        if current_clip in [HeavySword.RETURNS[0], HeavySword.RETURNS[1]] \
                and prior != get_equipment_selection(slot):
            _switch_clip(WAIT_CLIP,0.07)
        EquipmentPaint.apply_to_rig(self, slot)
        # 腕や胴を替えると、持てる武器や付くブースターも変わる。
        var now := EquipmentPaint.worn_sets(self)
        for other: String in now:
            if other != slot and now[other] != worn[other]:
                EquipmentPaint.apply_to_rig(self, other)
    return changed

func set_exhibition_mode(enabled: bool) -> void:
    # Display in NEXUS uses camera-relative screen fitting, not the XZ
    # training floor. Equipment swaps must NEVER move its root transform.
    if equipment_handler != null:
        equipment_handler.call("set_grounding_enabled", not enabled)


# v189: The distinct bird-leg skeleton lives alongside A's original hidden leg
# rig. Only its 6 authored pivots and 10 meshes are imported. A animations remain
# unchanged, with bird UUID tracks sampled on the same timeline.
func _read_bird_authoring() -> Dictionary:
    if FileAccess.file_exists(BIRD_LIVE_SOURCE):
        var live_value: Variant = JSON.parse_string(FileAccess.get_file_as_string(BIRD_LIVE_SOURCE))
        if live_value is Dictionary and live_value.has("groups") and live_value.has("animations"):
            return live_value
    var embedded: Variant = JSON.parse_string(BIRD_EMBEDDED.get_json())
    return embedded if embedded is Dictionary else {}

func _tag_bird_meshes(node: Node) -> void:
    if node is MeshInstance3D:
        node.set_meta("sera_bird_leg", true)
        node.visible = false
    for child in node.get_children():
        _tag_bird_meshes(child)

func _install_bird_model() -> void:
    var data: Dictionary = _read_bird_authoring()
    if data.is_empty() or not bones.has(RUN_ROOT_BONE_UUID):
        return
    var groups: Dictionary = {}
    var elements: Dictionary = {}
    for raw_group in data.get("groups", []):
        groups[str(raw_group.get("uuid", ""))] = raw_group
    for raw_element in data.get("elements", []):
        elements[str(raw_element.get("uuid", ""))] = raw_element
    var entries: Array = data.get("outliner", [])
    for candidate in entries:
        if candidate is Dictionary:
            var name: String = str(groups.get(str(candidate.get("uuid", "")), {}).get("name", ""))
            if name == "Waist":
                entries = candidate.get("children", [])
                break
    var base_root: Node3D = bones[RUN_ROOT_BONE_UUID]
    var root_origin: Vector3 = base_root.get_meta("bb_origin", Vector3.ZERO)
    var installed: int = 0
    for entry in entries:
        if entry is Dictionary:
            var uid: String = str(entry.get("uuid", ""))
            var group: Dictionary = groups.get(uid, {})
            if str(group.get("name", "")) not in ["Bird_Thigh_L", "Bird_Thigh_R"]:
                continue
            _add_entry(entry, base_root, root_origin, groups, elements)
            if bones.has(uid):
                _tag_bird_meshes(bones[uid])
                installed += 1
        elif entry is String:
            var element: Dictionary = elements.get(str(entry), {})
            if not str(element.get("name", "")).begins_with("Bird_Waist_Armor"):
                continue
            var previous_count: int = base_root.get_child_count()
            _add_entry(entry, base_root, root_origin, groups, elements)
            if base_root.get_child_count() > previous_count:
                _tag_bird_meshes(base_root.get_child(previous_count))
    if installed != 2:
        push_warning("SERA bird-leg skeleton incomplete: expected two thighs")
        return
    for side in ["L", "R"]:
        for part in ["Thigh", "LowerLeg", "Foot"]:
            var expected: String = "Bird_%s_%s" % [part, side]
            for group in groups.values():
                if str(group.get("name", "")) == expected and bones.has(str(group.get("uuid", ""))):
                    bird_bone_ids.append(str(group.get("uuid", "")))
    if bird_bone_ids.size() == 6:
        bird_authoring = data
    else:
        push_warning("SERA bird-leg skeleton incomplete: missing joint")

func _merge_bird_animation_tracks(only_clip: String = "") -> void:
    if bird_authoring.is_empty():
        return
    for raw_clip in bird_authoring.get("animations", []):
        var clip_name: String = str(raw_clip.get("name", ""))
        # Historical authored Jump clip uses a Japanese name in this file.
        if clip_name == "ジャンプ":
            clip_name = "Jump"
        if not animations.has(clip_name) or (not only_clip.is_empty() and clip_name != only_clip):
            continue
        var tracks: Dictionary = animations[clip_name]["tracks"]
        var source_tracks: Dictionary = raw_clip.get("animators", {})
        for uid in bird_bone_ids:
            if not source_tracks.has(uid):
                continue
            var animator: Dictionary = source_tracks[uid]
            var channels: Dictionary = {"rotation": [], "position": [], "scale": []}
            for frame in animator.get("keyframes", []):
                var channel: String = str(frame.get("channel", ""))
                if not channels.has(channel):
                    continue
                var points: Array = frame.get("data_points", [])
                if points.is_empty():
                    continue
                var point: Dictionary = points[0]
                var value := Vector3(float(point.get("x", 0)), float(point.get("y", 0)),
                    float(point.get("z", 0)))
                (channels[channel] as Array).append({"time": float(frame.get("time", 0)), "value": value})
            for channel in ["rotation", "position", "scale"]:
                var frames: Array = channels[channel]
                frames.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
                    return a["time"] < b["time"])
                if channel == "rotation":
                    for keyframe in frames:
                        keyframe["quaternion"] = _blockbench_rotation(keyframe["value"])
                channels[channel] = frames
            tracks[uid] = channels
    if not only_clip.is_empty():
        return
    # No newly authored keys for these clips yet. Preserve motion in every
    # gameplay state by reusing the nearest compatible bird movement/pose.
    _fallback_bird_animation("run_back", "run_front_original")
    _fallback_bird_animation("run_right", "run_Left")
    _fallback_bird_animation("Jump", "Wait_motion")
    # Some Step/Boost/Guard/Frontstep clips have only 3-5 of 6 bird joint
    # keys. A missing track previously reset those joints to the *bind*
    # rotation in one frame. Hold their authored Wait_motion pose instead.
    var idle_tracks: Dictionary = animations[WAIT_CLIP]["tracks"]
    for clip_key in animations.keys():
        var clip_tracks: Dictionary = animations[clip_key]["tracks"]
        for uid in bird_bone_ids:
            var idle_channels: Dictionary = idle_tracks.get(uid, {})
            var idle_rotations: Array = idle_channels.get("rotation", [])
            if idle_rotations.is_empty():
                continue
            if not clip_tracks.has(uid):
                clip_tracks[uid] = {"rotation": [], "position": [], "scale": []}
            var channels: Dictionary = clip_tracks[uid]
            if (channels.get("rotation", []) as Array).is_empty():
                channels["rotation"] = [idle_rotations[0].duplicate(true)]

func _fallback_bird_animation(target: String, source: String) -> void:
    if not animations.has(target) or not animations.has(source):
        return
    var target_tracks: Dictionary = animations[target]["tracks"]
    var source_tracks: Dictionary = animations[source]["tracks"]
    for uid in bird_bone_ids:
        if not target_tracks.has(uid) and source_tracks.has(uid):
            target_tracks[uid] = (source_tracks[uid] as Dictionary).duplicate(true)

# C uses its own corrected head pivot; it inherits the authored A Head rotation
# without shifting the shared A/B skeleton or their animation keyframes.
func register_head_c_pivot(pivot: Node3D) -> void:
    head_c_proxy = pivot
    head_c_proxy_base_position = pivot.position

# v190: A single bind-pose sole measurement drives both equipment height and
# audible footfalls. Training has a visual XZ plane, not physics floor collisions.
func get_grounding_height_offset() -> float:
    return float(equipment_handler.call("get_grounding_height_offset")) if equipment_handler != null else 0.0

func reset_foot_contacts() -> void:
    if equipment_handler != null:
        equipment_handler.call("clear_run_contact_height")
    foot_contact_initialized = false
    foot_lifted["L"] = false
    foot_lifted["R"] = false
    foot_contact_elapsed = 1.0

func _update_foot_contacts(delta: float, measured_heights: Dictionary = {}, absolute_floor: bool = false) -> void:
    foot_contact_elapsed += maxf(delta, 0.0)
    if equipment_handler == null or current_clip not in RUN_CLIPS:
        reset_foot_contacts()
        return
    var wearer: Node = get_parent()
    # The existing gameplay floor is horizontal Y=0 (jump is debug-only).
    if wearer is Node3D and absf((wearer as Node3D).position.y) > 0.05:
        reset_foot_contacts()
        return
    var heights: Dictionary = measured_heights if not measured_heights.is_empty() else equipment_handler.call("get_active_foot_heights")
    if not heights.has("L") or not heights.has("R"):
        reset_foot_contacts()
        return
    # The training stage has no floor collider. Treat the lower of the two
    # rendered soles as the planted reference for each grounded RUN frame.
    # This tracks authored stride motion even if its root bob floats above
    # A's bind-pose floor; height correction itself still uses A's static sole.
    var effective_ground: float = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y-global_position.y if absolute_floor else minf(float(heights["L"]), float(heights["R"]))
    if not absolute_floor and _v107_run() and v107.run176.active and v107.transition == 0:
        # The four neighboring rotations can interpolate slightly below
        # the baked sole. Lift only the visual rig, preserving flight.
        var floor_y := EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
        position.y += maxf(0.0, floor_y - global_position.y - effective_ground)
    for side in ["L", "R"]:
        var gap: float = float(heights[side]) - effective_ground
        if not foot_contact_initialized:
            foot_lifted[side] = gap > FOOT_LIFTED_GAP
        elif gap >= FOOT_LIFTED_GAP:
            foot_lifted[side] = true
        elif gap <= FOOT_TOUCH_GAP and bool(foot_lifted[side]):
            foot_lifted[side] = false
            if foot_contact_elapsed >= FOOT_CONTACT_MIN_INTERVAL:
                foot_contact_elapsed = 0.0
                # On an actual touchdown, use the lowest mesh vertex of
                # BOTH feet to align the visual rig. This also includes bird C.
                if not _v107_run() and not _bird_r71_run():
                    equipment_handler.call("snap_run_contact_foot_to_floor", side)
                foot_contact.emit(side)
    foot_contact_initialized = true

func _build_model(data: Dictionary) -> void:
    var groups_by_uuid: Dictionary = {}
    var elements_by_uuid: Dictionary = {}
    for group in data.get("groups", []):
        groups_by_uuid[str(group.get("uuid", ""))] = group
    for element in data.get("elements", []):
        elements_by_uuid[str(element.get("uuid", ""))] = element
    for entry in data.get("outliner", []):
        _add_entry(entry, self, Vector3.ZERO, groups_by_uuid, elements_by_uuid)

func _add_entry(entry: Variant, parent: Node3D, parent_origin: Vector3, groups: Dictionary, elements: Dictionary) -> void:
    if entry is Dictionary:
        var uid: String = str(entry.get("uuid", ""))
        if not groups.has(uid):
            return
        var group: Dictionary = groups[uid]
        var origin: Vector3 = _to_v3(group.get("origin", [0, 0, 0]))
        var pivot := Node3D.new()
        pivot.name = str(group.get("name", "Bone"))
        pivot.position = (origin - parent_origin) * UNIT
        # Keep the authored absolute pivot for retargeting geometry if a new
        # set's group/mesh names have changed but its hierarchy still matches.
        pivot.set_meta("bb_origin", origin)
        parent.add_child(pivot)
        bones[uid] = pivot
        bind_positions[uid] = pivot.position
        bind_rotations[uid] = _blockbench_rotation(_to_v3(group.get("rotation", [0, 0, 0])))
        bind_scales[uid] = Vector3.ONE
        pivot.quaternion = bind_rotations[uid]
        if pivot.name == "Sword":
            sword_bone = pivot
        elif pivot.name == "Katana_r_nukimi":
            katana_drawn_bone = pivot
        elif pivot.name == "Swordeffect":
            sword_effect_bone = pivot
        for child in entry.get("children", []):
            _add_entry(child, pivot, origin, groups, elements)
    elif entry is String:
        var uid: String = str(entry)
        if not elements.has(uid):
            return
        var element: Dictionary = elements[uid]
        if not element.has("vertices") or not element.has("faces"):
            return
        var piece := _make_mesh(element)
        if piece == null:
            return
        piece.name = str(element.get("name", "Mesh"))
        piece.position = (_to_v3(element.get("origin", [0, 0, 0])) - parent_origin) * UNIT
        if str(piece.name).begins_with("Bird_") or (
                str(parent.name).begins_with("Katana_")):
            # v291: the saya has a free-model mesh under Katana_l3 with
            # an authored +90deg Y rotation. Only bird-foot meshes were
            # applying element rotation before, so the LEFT FOREARM sheath
            # rendered at the wrong angle despite correct group pivots.
            # Respect the authored mesh-local rotation for Katana meshes
            # without changing unrelated equipment/rig orientations.
            piece.quaternion = _blockbench_rotation(
                _to_v3(element.get("rotation", [0, 0, 0])))
        parent.add_child(piece)
        if piece.name == "Swordeffect":
            sword_effect_mesh = piece
            sword_effect_mesh.visible = false

# v34: a second draw pass on Sera only, enabled while the slash is visible.
# Draws *after* sword FX without overwriting the original shading/palette.
const SERA_FOREGROUND_SHADER = preload("res://shaders/sera_foreground.gdshader")
const SERA_MOTION_BLUR_SHADER = preload("res://shaders/sera_motion_ghost.gdshader")
# v78: per-snapshot fade lifetime (step unchanged, boost shorter).
# v77: reuse one 3-instance MultiMesh for each original character part.
# Positions AND full poses are captured at emission time and never followed
# until the pool slot is reused. No duplicate skeleton, viewport, or CPU mesh.
const AFTERIMAGE_LAYERS: int = 3
const AFTERIMAGE_INTERVAL: float = 0.055
const AFTERIMAGE_STEP_LIFETIME: float = 0.22
const AFTERIMAGE_BOOST_LIFETIME: float = 0.14
const AFTERIMAGE_STEP_ALPHA: float = 0.34
const AFTERIMAGE_BOOST_ALPHA: float = 0.28
var _foreground_mat: ShaderMaterial
var _foreground_mat_b: ShaderMaterial
const B_SET_TINT_RGB: Vector3 = Vector3(1.0, 0.18, 0.18)
var _foreground_parts: Array[MeshInstance3D] = []
var _foreground_enabled: bool = false
var _afterimage_root: Node3D
var _afterimage_material: ShaderMaterial
var _afterimage_material_b: ShaderMaterial
var _afterimage_meshes: Array[MultiMeshInstance3D] = []
var _afterimage_ages: Array[float] = [-1.0, -1.0, -1.0]
var _afterimage_base_alphas: Array[float] = [0.0, 0.0, 0.0]
var _afterimage_lifetimes: Array[float] = [AFTERIMAGE_STEP_LIFETIME, AFTERIMAGE_STEP_LIFETIME, AFTERIMAGE_STEP_LIFETIME]
var _afterimage_next_slot: int = 0
var _afterimage_since_emit: float = 0.0
var _afterimage_was_moving: bool = false
var _afterimage_pool_visible: bool = false

func set_training_ko(active: bool) -> void:
    if training_ko_active == active:
        return
    training_ko_active = active
    if active:
        attack_windup_active = false
        _clear_motion_afterimages()
        # Force the last AUTHORED damage key, not the clip's nominal end
        # (which can include hold frames). Bypass transition blending.
        combat_playback = false
        step_playback = false
        jump_playback = false
        guard_playback = false
        damage_playback = true
        combat_paused = false
        freeze_attack_pose = true
        var thrown := Blowback.playing(current_clip)
        if loading_ok and animations.has(DAMAGE_CLIP):
            current_clip = DAMAGE_CLIP
            clip_time = float(animations[DAMAGE_CLIP]["last_key_time"])
            prior_rotations.clear()
            prior_offsets.clear()
            prior_scales.clear()
            blending_for = BLEND_SECONDS
            blend_duration = BLEND_SECONDS
            boost_to_run_crossfade = false
            _apply_animation(0.0)
            if thrown:
                blowback.stand(EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y)
    else:
        # Restore the normal wait pose and animation state from any KO.
        freeze_attack_pose = false
        combat_paused = false
        damage_playback = false
        guard_playback = false
        combat_playback = false
        step_playback = false
        jump_playback = false
        if loading_ok:
            if current_clip == WAIT_CLIP:
                clip_time = 0.0
                _apply_animation(0.0)
            else:
                _switch_clip(WAIT_CLIP, 0.10)
    _refresh_character_overlay()

## ENが切れた時の波。体に沿って1回だけ、上から下へ通る。
func start_energy_out_wave() -> void:
    if not training_ko_active:
        _energy_out_wave.start(self)


func advance_energy_out_wave(delta: float) -> void:
    _energy_out_wave.advance(self, delta)


func stop_energy_out_wave() -> void:
    _energy_out_wave.stop(self)


func sync_shoulder_relay_overlay() -> void:
    if equipment_handler != null:
        equipment_handler.call("sync_shoulder_relay")


func set_slash_player_foreground(enabled: bool) -> void:
    if enabled == _foreground_enabled:
        return
    _foreground_enabled = enabled
    _refresh_character_overlay()

func _refresh_character_overlay() -> void:
    # KO has visual priority over the slash foreground and preserves A/B tint.
    if training_ko_active and _ko_material == null:
        _ko_material = ShaderMaterial.new()
        _ko_material.shader = KO_DARK_SHADER
        _ko_material.set_shader_parameter("sera_palette", SERA_TEXTURE)
        _ko_material_b = _ko_material.duplicate() as ShaderMaterial
        _ko_material_b.set_shader_parameter("set_tint", B_SET_TINT_RGB)
    for part in _foreground_parts:
        if not is_instance_valid(part):
            continue
        var overlay: Material = null
        if training_ko_active:
            overlay = _ko_material_b if str(part.get_meta("sera_equipment_set", "A")) == "B" else _ko_material
        elif _energy_out_wave.active():
            continue # EN切れの波が通っている間は、振り始めと終わりで波を消さない
        # A separate depth-test-disabled transparent slash overlay obscured
        # the original opaque UV/material pass on Android. Its palette also
        # replaced the authored solid-color C/D/booster materials, making
        # body textures appear/disappear when the swing finished. Keep the
        # true per-part base material visible during swings; the sword trail
        # remains a separate FX pass. KO overlay retains priority.
        part.material_overlay = overlay
    sync_shoulder_relay_overlay()

func _build_motion_afterimage_pool() -> void:
    # The afterimage root is a sibling of Player (world anchored), not under
    # the animated bones / moving player. This prevents old poses following
    # the live character and keeps each capture at its historical location.
    var player_body: Node = get_parent()
    if player_body == null or player_body.get_parent() == null:
        return
    _afterimage_root = Node3D.new()
    _afterimage_root.name = "SeraTemporalAfterimages"
    player_body.get_parent().add_child(_afterimage_root)
    _afterimage_material = ShaderMaterial.new()
    _afterimage_material.shader = SERA_MOTION_BLUR_SHADER
    _afterimage_material.render_priority = RENDER_ORDER.AFTERIMAGE
    _afterimage_material.set_shader_parameter("sera_palette", SERA_TEXTURE)
    _afterimage_material.set_shader_parameter("trail_alphas", Vector3.ZERO)
    _afterimage_material_b = _afterimage_material.duplicate() as ShaderMaterial
    _afterimage_material_b.set_shader_parameter("set_tint", B_SET_TINT_RGB)
    for source in _foreground_parts:
        var batch := MultiMesh.new()
        batch.transform_format = MultiMesh.TRANSFORM_3D
        batch.mesh = source.mesh  # Shared GPU geometry; no mesh copies.
        batch.instance_count = AFTERIMAGE_LAYERS
        batch.visible_instance_count = 0
        # The culling box is recentered at each emission, so the effect also
        # works far away from the scene origin during unrestricted movement.
        batch.custom_aabb = AABB(Vector3(-6.0, -6.0, -6.0), Vector3(12.0, 12.0, 12.0))
        var ghosts := MultiMeshInstance3D.new()
        ghosts.name = source.name + "_AfterimageBatch"
        ghosts.multimesh = batch
        ghosts.material_override = _afterimage_material_b if str(source.get_meta(
            "sera_equipment_set", "A")) == "B" else _afterimage_material
        ghosts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _afterimage_root.add_child(ghosts)
        _afterimage_meshes.append(ghosts)

func _clear_motion_afterimages() -> void:
    _afterimage_was_moving = false
    _afterimage_since_emit = 0.0
    _afterimage_pool_visible = false
    for slot in range(AFTERIMAGE_LAYERS):
        _afterimage_ages[slot] = -1.0
        _afterimage_base_alphas[slot] = 0.0
    if _afterimage_material != null:
        _afterimage_material.set_shader_parameter("trail_alphas", Vector3.ZERO)
    if _afterimage_material_b != null:
        _afterimage_material_b.set_shader_parameter("trail_alphas", Vector3.ZERO)
    for ghosts in _afterimage_meshes:
        if is_instance_valid(ghosts) and ghosts.multimesh != null:
            ghosts.multimesh.visible_instance_count = 0

func update_motion_afterimages(delta: float, fast_movement: bool, stepping: bool) -> void:
    if training_ko_active:
        return
    if _afterimage_root == null or _afterimage_material == null:
        return
    var dt: float = maxf(delta, 0.0)
    var layer_opacity := Vector3.ZERO
    var any_visible: bool = false
    # Existing snapshots fade even after the step/boost input ends.
    for slot in range(AFTERIMAGE_LAYERS):
        if _afterimage_ages[slot] < 0.0:
            continue
        var age: float = _afterimage_ages[slot] + dt
        # Each capture retains the lifetime of its own movement mode, even
        # if the player switches between step and boost during the fade.
        var lifetime: float = _afterimage_lifetimes[slot]
        if age >= lifetime:
            _afterimage_ages[slot] = -1.0
            continue
        _afterimage_ages[slot] = age
        var remaining: float = 1.0 - age / lifetime
        layer_opacity[slot] = _afterimage_base_alphas[slot] * remaining * remaining
        any_visible = true

    if fast_movement:
        if not _afterimage_was_moving:
            # Capture as soon as the fast movement begins.
            _afterimage_since_emit = AFTERIMAGE_INTERVAL
        else:
            _afterimage_since_emit += dt
        if _afterimage_since_emit >= AFTERIMAGE_INTERVAL:
            _emit_motion_afterimage(stepping)
            var emitted_slot: int = (_afterimage_next_slot + AFTERIMAGE_LAYERS - 1) % AFTERIMAGE_LAYERS
            layer_opacity[emitted_slot] = _afterimage_base_alphas[emitted_slot]
            any_visible = true
            # One capture at most per rendered frame (avoid stacked duplicates
            # after a temporary framerate drop).
            _afterimage_since_emit = 0.0
        _afterimage_was_moving = true
    else:
        _afterimage_was_moving = false
        _afterimage_since_emit = 0.0

    _afterimage_material.set_shader_parameter("trail_alphas", layer_opacity)
    _afterimage_material_b.set_shader_parameter("trail_alphas", layer_opacity)
    if any_visible != _afterimage_pool_visible:
        _afterimage_pool_visible = any_visible
        for ghosts in _afterimage_meshes:
            ghosts.multimesh.visible_instance_count = AFTERIMAGE_LAYERS if any_visible else 0

# v315: one launch-position pose snapshot that fades exactly with the
# 0.05s static nozzle burst. Later STEP snapshots use the normal 0.22s pool.
func capture_step_launch_afterimage(lifetime: float) -> void:
    if _afterimage_root == null or _afterimage_meshes.is_empty() or training_ko_active:
        return
    _emit_motion_afterimage(true)
    var launch_slot: int = (_afterimage_next_slot + AFTERIMAGE_LAYERS - 1) % AFTERIMAGE_LAYERS
    _afterimage_lifetimes[launch_slot] = maxf(0.001, lifetime)
    _afterimage_since_emit = 0.0
    _afterimage_was_moving = true


func spawn_step_launch_flare(world_travel: Vector3, lifetime: float) -> void:
    if equipment_handler != null:
        equipment_handler.call("spawn_step_launch_flare", world_travel, lifetime)


func _emit_motion_afterimage(stepping: bool) -> void:
    var slot: int = _afterimage_next_slot
    _afterimage_next_slot = (slot + 1) % AFTERIMAGE_LAYERS
    _afterimage_ages[slot] = 0.0
    _afterimage_base_alphas[slot] = AFTERIMAGE_STEP_ALPHA if stepping else AFTERIMAGE_BOOST_ALPHA
    _afterimage_lifetimes[slot] = AFTERIMAGE_STEP_LIFETIME if stepping else AFTERIMAGE_BOOST_LIFETIME
    var to_local: Transform3D = _afterimage_root.global_transform.affine_inverse()
    var local_center: Vector3 = _afterimage_root.to_local(global_position)
    var bounds := AABB(local_center - Vector3(6.0, 6.0, 6.0), Vector3(12.0, 12.0, 12.0))
    for i in range(_foreground_parts.size()):
        var source: MeshInstance3D = _foreground_parts[i]
        var ghosts: MultiMeshInstance3D = _afterimage_meshes[i]
        # Capture the full animated transform of every limb in WORLD space;
        # it remains untouched throughout this snapshot's lifetime.
        ghosts.multimesh.set_instance_transform(slot, to_local * source.global_transform)
        ghosts.multimesh.custom_aabb = bounds

# 一時的にツリーを離れるだけなら装備を保つ。
func _notification(what: int) -> void:
    if what == NOTIFICATION_PREDELETE and equipment_handler != null:
        equipment_handler.release_rig(self)

func _exit_tree() -> void:
    if is_instance_valid(_afterimage_root):
        _afterimage_root.queue_free()

func _make_mesh(element: Dictionary) -> MeshInstance3D:
    var vertex_map: Dictionary = element.get("vertices", {})
    var faces: Dictionary = element.get("faces", {})
    if vertex_map.is_empty() or faces.is_empty():
        return null
    var winding: Dictionary = FACE_CULLING.inspect_element(element)
    var reverse_faces: Dictionary = winding["reverse_faces"]
    var safe_closed: bool = bool(winding["cull_back"])

    var tool := SurfaceTool.new()
    tool.begin(Mesh.PRIMITIVE_TRIANGLES)
    var triangle_count: int = 0
    var capture_faces: bool = bool(get_meta("texture_studio_capture_faces",false))
    var authored_faces := PackedInt32Array()
    var polygon_index: int = 0
    var is_sword_fx: bool = str(element.get("name", "")) == "Swordeffect"
    for face_id in faces.keys():
        polygon_index += 1
        var face: Dictionary = faces[face_id]
        # Blockbench free-model UVs are keyed per-face/per-vertex. Preserve
        # their correspondence when changing polygon winding for Godot.
        var points: Array[Vector3] = []
        var face_uvs: Array[Vector2] = []
        var uv_lookup: Dictionary = face.get("uv", {})
        for key in face.get("vertices", []):
            if vertex_map.has(key):
                points.append(_to_v3(vertex_map[key]) * UNIT)
                var coords: Array = uv_lookup.get(key, [0.0, 0.0])
                # The effect's UV is a self-contained 16 x 16 square,
                # not the character's 96 x 32 palette atlas.
                if is_sword_fx:
                    face_uvs.append(Vector2(float(coords[0]) / 16.0, float(coords[1]) / 16.0))
                else:
                    face_uvs.append(Vector2(float(coords[0]) / 96.0, float(coords[1]) / 32.0))
        if points.size() < 3:
            continue
        var facing: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
        if facing.length_squared() < 0.000000001:
            continue
        # Topology-wide winding correction; never flip a concave face solely
        # because its center is inward relative to a global centroid.
        if bool(reverse_faces.get(face_id, false)):
            points.reverse()
            face_uvs.reverse()
        # Each Blockbench-authored polygon (often one quad) must retain ONE
        # flat face normal across its triangulation. Otherwise non-planar quads
        # acquire artificial dark diagonals under polygon-step shading.
        # Do not smooth distinct authored faces or move any geometry/UVs.
        var authored_normal: Vector3 = Vector3.ZERO
        for i in range(1, points.size() - 1):
            authored_normal += (points[i] - points[0]).cross(
                points[i + 1] - points[0])
        if authored_normal.length_squared() < 0.000000001:
            # Nearly twisted/opposing triangles: preserve the authored
            # polygon rather than dropping it from the mesh entirely.
            authored_normal = facing
        authored_normal = authored_normal.normalized()
        for i in range(1, points.size() - 1):
            var p0: Vector3 = points[0]
            var p1: Vector3 = points[i]
            var p2: Vector3 = points[i + 1]
            if (p1 - p0).cross(p2 - p0).length_squared() < 0.000000001:
                continue
            for index in [0, i, i + 1]:
                tool.set_normal(authored_normal)
                tool.set_uv(face_uvs[index])
                tool.add_vertex(points[index])
            triangle_count += 1
            if capture_faces:
                authored_faces.append(polygon_index)
    if triangle_count == 0:
        return null

    var result := MeshInstance3D.new()
    result.mesh = tool.commit()
    if capture_faces:
        result.set_meta("texture_studio_authored_faces",authored_faces)
    var material := StandardMaterial3D.new()
    # All six authored orientations are colored in the Blockbench PNG.
    # Use unshaded to avoid lighting undoing the baked upper/side/lower values.
    material.albedo_color = Color.WHITE
    material.albedo_texture = SERA_TEXTURE
    material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.metallic = 0.0
    material.roughness = 1.0
    # Open/ambiguous geometry stays two-sided. Canonical positive-volume
    # Blockbench faces are outward by their mathematical normal but have the
    # opposite winding from Godot's clockwise SurfaceTool front-face rule.
    # CULL_FRONT hides the actual inward faces, preserving outer armor colors.
    material.cull_mode = (BaseMaterial3D.CULL_FRONT if safe_closed else
        BaseMaterial3D.CULL_DISABLED)
    result.set_meta("sera_single_sided", safe_closed)
    result.material_override = material
    if not is_sword_fx:
        if _foreground_mat == null:
            _foreground_mat = ShaderMaterial.new()
            _foreground_mat.shader = SERA_FOREGROUND_SHADER
            _foreground_mat.render_priority = RENDER_ORDER.CHARACTER_FOREGROUND
            _foreground_mat.set_shader_parameter("sera_palette", SERA_TEXTURE)
        _foreground_parts.append(result)
    # v36: Sera already uses an unshaded authored palette; do not cast
    # dynamic shadows on the ground. The separate circular floor mark replaces them.
    result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return result

func _merge_authored_side_kick_clips() -> void:
    if not FileAccess.file_exists(KICK_AUTHORING_SOURCE):
        return
    var raw: Variant = JSON.parse_string(
        FileAccess.get_file_as_string(KICK_AUTHORING_SOURCE))
    if not (raw is Dictionary):
        return
    var kick_clips: Array = []
    for candidate in raw.get("animations", []):
        if not (candidate is Dictionary):
            continue
        var name: String = str(candidate.get("name", ""))
        var lower: String = name.to_lower()
        if not (lower.contains("kick") or lower.contains("キック") or lower.contains("蹴")):
            continue
        if animations.has(name):
            continue  # Integrated runtime source wins; never overwrite old clips.
        kick_clips.append(candidate)
    if not kick_clips.is_empty():
        _build_animations({"animations": kick_clips})


func _build_animations(data: Dictionary, only_names: Array[String] = []) -> void:
    for raw_clip in data.get("animations", []):
        var clip_name: String = str(raw_clip.get("name", ""))
        if not only_names.is_empty() and not only_names.has(clip_name):
            continue
        var tracks: Dictionary = {}
        var last_key_time: float = 0.0
        var raw_animators: Dictionary = raw_clip.get("animators", {})
        for uid_variant in raw_animators.keys():
            var uid: String = str(uid_variant)
            if not bones.has(uid):
                continue
            var animator: Dictionary = raw_animators[uid_variant]
            var channels: Dictionary = {"rotation": [], "position": [], "scale": []}
            for frame_value in animator.get("keyframes", []):
                var frame: Dictionary = frame_value
                var channel: String = str(frame.get("channel", ""))
                if channel != "rotation" and channel != "position" and channel != "scale":
                    continue
                var points: Array = frame.get("data_points", [])
                if points.is_empty():
                    continue
                var raw_point: Dictionary = points[0]
                var point := Vector3(
                    float(raw_point.get("x", 0)),
                    float(raw_point.get("y", 0)),
                    float(raw_point.get("z", 0))
                )
                var key_time: float = float(frame.get("time", 0))
                last_key_time = maxf(last_key_time, key_time)
                channels[channel].append({"time": key_time, "value": point})
            for channel in ["rotation", "position", "scale"]:
                var channel_frames: Array = channels[channel]
                channel_frames.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] < b["time"])
                if channel == "rotation":
                    for frame in channel_frames:
                        frame["quaternion"] = _blockbench_rotation(frame["value"])
                channels[channel] = channel_frames
            tracks[uid] = channels
        animations[clip_name] = {
            "length": float(raw_clip.get("length", 1.0)),
            "looped": str(raw_clip.get("loop", "loop")) != "once",
            "last_key_time": last_key_time,
            "tracks": tracks
        }

# v293: Read the new user-authored second slash from the latest Blockbench
# working model. This imports ONLY the animation and does not replace the A
# rig, equipment geometry, other clips, or the generated embedded source.
# Both Katana1 and Katana2 come from the same authored weapon file.
# The Standard base's Katana1 track is only a backward-compatible fallback.
func _merge_authored_katana_second_clip() -> void:
    var source: String = ""
    # Shipped Katana.bbmodel also contains unrelated meshes and embedded
    # textures. The generated snapshot keeps both original animation dictionaries.
    # A different live file must still win when editing/updating the game.
    if FileAccess.file_exists(KATANA_SECOND_AUTHORING_SOURCE) and (
            FileAccess.get_sha256(KATANA_SECOND_AUTHORING_SOURCE) != KATANA_EMBEDDED.SOURCE_SHA256):
        source = FileAccess.get_file_as_string(KATANA_SECOND_AUTHORING_SOURCE)
    if source.is_empty():
        source = KATANA_EMBEDDED.get_json()
    var parsed: Variant = JSON.parse_string(source)
    if not (parsed is Dictionary):
        push_warning("Katana animation source invalid; keeping compatibility fallback")
        return
    var imported_second: bool = false
    for candidate in parsed.get("animations", []):
        if not (candidate is Dictionary):
            continue
        var authored: Dictionary = candidate
        var name: String = str(authored.get("name", ""))
        if name != KATANA_CLIP and name != KATANA_SECOND_CLIP:
            continue
        var raw_animators: Dictionary = authored.get("animators", {})
        var keyed_tracks: int = 0
        for raw_uid in raw_animators.keys():
            if not bones.has(str(raw_uid)):
                continue
            var animator: Variant = raw_animators[raw_uid]
            if animator is Dictionary and not (animator as Dictionary).get("keyframes", []).is_empty():
                keyed_tracks += 1
        if keyed_tracks == 0:
            push_warning("Katana animation joints do not match: " + name)
            continue
        _build_animations({"animations": [authored]})
        if name == KATANA_SECOND_CLIP:
            imported_second = true
    if not imported_second:
        push_warning("Katana2 authored clip unavailable; using compatibility fallback")

# v290 fallback: when no user-authored Katana2 can load, derive a playable
# second clip from first slash without mutating any original keyframes.
# Derive an ACTUAL second clip from Melee_katana's seven keyed combat poses,
# reversing the twist of the torso and sword arm while retaining the 24fps
# timing, weapon pivots, untouched source JSON and real blade AABB.
# This is a distinct animation dictionary; repeated tap never gets swallowed
# by _switch_clip's wanted==current_clip guard.
func _build_katana_second_strike() -> void:
    if animations.has(KATANA_SECOND_CLIP) or not animations.has(KATANA_CLIP):
        return
    var second: Dictionary = (animations[KATANA_CLIP] as Dictionary).duplicate(true)
    var tracks: Dictionary = second["tracks"]
    var reverse_twist: Array[String] = [
        "Waist", "Torso", "Chest", "Shoulder_R", "UpperArm_R",
        "Forearm_R", "Hand_R", "Katana_r_nukimi"
    ]
    for raw_uid in tracks.keys():
        var uid: String = str(raw_uid)
        if not bones.has(uid) or not reverse_twist.has(str((bones[uid] as Node3D).name)):
            continue
        var channels: Dictionary = tracks[uid]
        for keyframe in channels.get("rotation", []):
            var original: Vector3 = keyframe["value"]
            # Reverse horizontal slash twist, preserving original authored
            # pitch, roll and the swing-through / blade contact times.
            var opposite: Vector3 = Vector3(original.x, -original.y, original.z)
            keyframe["value"] = opposite
            keyframe["quaternion"] = _blockbench_rotation(opposite)
    second["looped"] = false
    animations[KATANA_SECOND_CLIP] = second


# 姿勢をまぜる間、行き先は体の向きにつれて動く。毎コマ近い方へ回すと、差が180度を越えた所で回る側が入れ替わり、
# 上半身が1コマで裏返る。最初に近い方を選び、その後は前のコマの続きの側を回る
var _blend_sides := {}
var _blend_arm_sides := {}

func _blend_turn(sides: Dictionary, uid: String, from: Quaternion, to: Quaternion, weight: float) -> Quaternion:
    if to.dot(sides.get(uid, from)) < 0.0:
        to = -to
    sides[uid] = to
    return from.slerpni(to, weight).normalized() if from.dot(to) < 0.0 else from.slerp(to, weight)

func _capture_locomotion_pose() -> void:
    # Capture the actual displayed pose to avoid popping at state transitions and cuts.
    _blend_sides.clear()
    _blend_arm_sides.clear()
    prior_rotations.clear()
    prior_offsets.clear()
    prior_scales.clear()
    var r24_active: bool = equipment_handler != null
    for uid in bones.keys():
        var pivot: Node3D = bones[uid]
        prior_rotations[uid] = pivot.quaternion
        prior_scales[uid] = pivot.scale
        var source_position: Vector3 = pivot.position
        if r24_active:
            source_position = equipment_handler.call("r24_source_position", pivot)
            prior_rotations[uid] = equipment_handler.call("attachment_source_rotation",pivot)
            prior_scales[uid] = equipment_handler.call("attachment_source_scale",pivot)
        prior_offsets[uid] = source_position - bind_positions[uid]

# パーツごとの調整は、姿勢を読む前に外す。調整が空なら何もしない。
func _lift_part_tuning() -> void:
    if auto_run.applied():
        equipment_handler.release_f1_hammer_hands()
        equipment_handler.split_joints.restore()
        auto_run.restore()
    if equipment_handler != null and (equipment_handler.part_tuning.applied() or equipment_handler.strike_aim.applied()):
        equipment_handler.release_f1_hammer_hands()
        equipment_handler.split_joints.restore()
        equipment_handler.strike_aim.restore()
        equipment_handler.part_tuning.restore()
        equipment_handler.part_tuning.lifted = true

## 標的との高低差と向きに合わせて、攻撃の腕と胸を傾ける(sera_strike_aim.gd)。
func _present_strike_aim(delta: float) -> void:
    var weapon := get_equipment_selection("weapon_r")
    var striking := combat_playback and not damage_playback and not guard_playback
    equipment_handler.strike_aim.raised = Vector3.UP * equipment_handler.split_joints.hip_rise()
    if striking and _claw_equipped() and claw_arms == twin_arms:
        twin_arms.note_shoulder((twin_arms.joints.UpperArm_R as Node3D).global_position.y + equipment_handler.split_joints.hip_rise() - twin_arms.ground, delta)
    var blade := get_blade_world_segment() if striking else PackedVector3Array()
    # 床までの高さは、前に足した傾きを外した姿勢で測る
    equipment_handler.strike_aim.restore()
    equipment_handler.strike_aim.present(current_clip, clip_time, striking, weapon, get_equipment_selection("arms"),
        str(claw_arms.striking) if _claw_equipped() else "R",
        blade, get_parent_node_3d(), delta,
        twin_arms.beyond if _claw_equipped() and claw_arms == twin_arms else 0.0, _blade_low_point(weapon))
    if equipment_handler.strike_aim.applied() and get_equipment_selection("arms") == "C":
        var adapter: RefCounted = equipment_handler.get("preview_arm_adapter")
        if adapter != null:
            adapter.call("restore_weapon_mounts")
            adapter.call("sample_pose", true)
            adapter.call("align_weapon_mounts")


## 床を避ける剣の形。両手剣は1つ、片手剣は登録された部品。ほかの武器は空。
func _floor_pieces(weapon: String) -> Array:
    if _heavy_equipped():
        return [heavy_sword.sword] if heavy_sword == greatsword and not _claw_equipped() else []
    if ModularArmor.sword_motion_set(weapon) in ["A", "AMB"] and weapon not in ModularArmor.LANCES and not _rapier_equipped():
        return equipment_handler.available.get(weapon, {}).get("weapon_r", [])
    return []

## 片手剣・両手剣を振って戻るまでの間の、武器の一番低い点。ほかの時は INF。
var _floor_ready := ""
func _blade_low_point(weapon: String) -> Vector3:
    var low := Vector3.INF
    var pieces: Array = []
    if current_clip in HeavySword.CLIPS or current_clip in HeavySword.RETURNS or current_clip in FLOOR_CLIPS:
        pieces = _floor_pieces(weapon)
    elif weapon != _floor_ready:
        # 持ち替えた時に外側の点を選んでおき、最初の一振りで待たせない
        _floor_ready = weapon
        for piece: MeshInstance3D in _floor_pieces(weapon):
            if is_instance_valid(piece) and piece.mesh != null:
                _outermost(piece.mesh)
    for piece: MeshInstance3D in pieces:
        if not is_instance_valid(piece) or piece.mesh == null:
            continue
        for point: Vector3 in piece.global_transform * _outermost(piece.mesh):
            if not low.is_finite() or point.y < low.y:
                low = point
    return low

## 形の外側の点。26方向それぞれで一番遠い点だけを、形ごとに1度だけ選ぶ。
var _outer_points: Dictionary = {}
func _outermost(shape: Mesh) -> PackedVector3Array:
    var key := shape.get_instance_id()
    if not _outer_points.has(key):
        var ways: Array[Vector3] = []
        for x in [-1, 0, 1]:
            for y in [-1, 0, 1]:
                for z in [-1, 0, 1]:
                    if x != 0 or y != 0 or z != 0:
                        ways.append(Vector3(x, y, z).normalized())
        var far := PackedVector3Array()
        far.resize(ways.size())
        var reach := PackedFloat32Array()
        reach.resize(ways.size())
        reach.fill(-INF)
        # 外側の点だけに減らしてから選ぶ（凸包はエンジンが作るので軽い）
        for point: Vector3 in shape.create_convex_shape(true, false).points:
            for i in ways.size():
                var out := ways[i].dot(point)
                if out > reach[i]:
                    reach[i] = out
                    far[i] = point
        _outer_points[key] = far
    return _outer_points[key]

const FLOOR_CLIPS: Array[String] = ["melee1", "Melee2", "Melee3", "ComboRecovery1", "ComboRecovery2", "ComboRecovery3"]

func set_strike_target(box: AABB, live: bool) -> void:
    if equipment_handler != null:
        equipment_handler.strike_aim.set_box(box, live)
    twin_arms.goal = box if live else AABB()
    twin_arms.ground = (get_parent_node_3d() as Node3D).global_position.y


func _switch_clip(wanted: String, fade_seconds: float) -> void:
    if wanted == current_clip or not animations.has(wanted):
        return
    # 納刀の途中で斬る時は、抜いたままの刀で始める
    katana_noto.held = wanted == KATANA_CLIP and current_clip in KatanaNoto.CLIPS and katana_noto.drawn(clip_time)
    if current_clip in KatanaNoto.CLIPS:
        katana_noto.part_ways()
    elif wanted in HEAVY_CLIPS:
        twin_arms.stowed = false
    _lift_part_tuning()
    if wanted != JUMP_CLIP:
        wait_to_run_landing_active = false
    if current_clip in HEAVY_CLIPS:
        heavy_sword.stop_jets()
    # Cache the prior rendered pose for the EXIT blend only; WAIT->landing
    # bypasses this blend to display the very first landing key immediately.
    # Capture BOOST -> RUN intent BEFORE changing current_clip. If a new
    # BOOST starts during the fade, _switch_clip resets this flag immediately.
    boost_to_run_crossfade = (current_clip == BOOST_CLIP and wanted == RUN_CLIP)
    _guard_to_wait_crossfade = wanted == WAIT_CLIP and current_clip in [GUARD_CLIP, GUARD_REACTION_CLIP]
    _capture_locomotion_pose()
    if current_clip in COMBO_RECOVERY.CLIPS and wanted in RUN_CLIPS and _v107_allowed() \
            and prior_offsets.has(RUN_ROOT_BONE_UUID):
        # RUN stands on its own cached rig height. Start the blend from the
        # height the recovery really displayed instead of dropping the waist.
        prior_offsets[RUN_ROOT_BONE_UUID] += Vector3.UP * (position.y - v107_floor_y)
    _run_cut = false
    _heavy_mount_blend = false
    _heavy_ankle_join = false
    if wanted not in RUN_CLIPS:
        _first_stride.clear()
    if _heavy_equipped():
        var held := current_clip in HEAVY_CLIPS or current_clip in HEAVY_RETURNS
        # F1 and S04 arms re-fit the grip themselves afterwards; steering the
        # blade fights that, so those two keep the plain joint blend for now.
        # With the hammer the F1 wrists follow the stock ones, so it is steered.
        var steered := (get_equipment_selection("arms") not in ["C", ModularArmor.S04] or (heavy_sword == hammer and get_equipment_selection("arms") == "C")) and not _claw_equipped()
        _heavy_two_hands = held and steered
        # Idle and run hold the same grip: nothing to blend once it is reached.
        _heavy_carrying = _heavy_carrying and (current_clip == WAIT_CLIP or current_clip in RUN_CLIPS)
        if held and steered and wanted not in HEAVY_CLIPS and wanted not in HEAVY_RETURNS:
            _heavy_mount_from = heavy_sword.sword.transform
            _heavy_mount_blend = true
            if wanted in RUN_CLIPS and not _claw_equipped() and heavy_sword != hammer:
                _begin_heavy_carry()
        if not held or wanted not in RUN_CLIPS:
            _heavy_carry_clock = -1.0
        if heavy_sword == hammer:
            # ハンマーは構えごとに握る向きが違う。手と一緒に、少しずつ持ち替える
            _heavy_mount_from = heavy_sword.sword.transform
            _heavy_mount_blend = true
            hammer.begin_shift()
            _hammer_from_y = NAN
            _hammer_gap = _hammer_air_gap() if current_clip in [STEP_RIGHT_CLIP, STEP_LEFT_CLIP, STEP_BACK_CLIP, STEP_FORWARD_CLIP] else 0.0
            if wanted != WAIT_CLIP and wanted not in RUN_CLIPS:
                hammer.settling = -1
                if wanted not in HEAVY_CLIPS and wanted not in HEAVY_RETURNS:
                    _hammer_from_y = position.y
            elif held:
                hammer.begin_settle(current_clip, clip_time)
        if wanted in RUN_CLIPS and _heavy_ready_known() and prior_offsets.has(RUN_ROOT_BONE_UUID):
            # Leave from the height really displayed.
            var shown: float = position.y + (transform.basis * equipment_handler.attachment_runtime.leg_shift).y
            prior_offsets[RUN_ROOT_BONE_UUID] += Vector3.UP * (shown - v107_floor_y)
            _heavy_ankle_join = true
    if current_clip in KatanaNoto.CLIPS and wanted == WAIT_CLIP and _v107_allowed():
        # 納刀の終わりに向きがまだ遅れていたら、待機の足さばきがそのまま引き継ぐ
        v107.heading = wrapf(get_parent_node_3d().global_rotation.y + rotation.y, -PI, PI)
        v107.initialized = true
    elif v107 != null and (wanted not in RUN_CLIPS and wanted != WAIT_CLIP or current_clip in KatanaNoto.CLIPS):
        # Rebase the outgoing displayed root into the physical actor frame.
        var visual_yaw := Quaternion(Vector3.UP, rotation.y)
        if prior_rotations.has(RUN_ROOT_BONE_UUID):
            prior_rotations[RUN_ROOT_BONE_UUID] = (visual_yaw * (prior_rotations[RUN_ROOT_BONE_UUID] as Quaternion)).normalized()
            prior_offsets[RUN_ROOT_BONE_UUID] = visual_yaw * (prior_offsets[RUN_ROOT_BONE_UUID] as Vector3)
        cancel_v107_locomotion()
    if equipment_handler != null and wanted in RUN_CLIPS and current_clip not in RUN_CLIPS and current_clip != WAIT_CLIP:
        equipment_handler.call("reset_bird_run_grounding")
    attack_windup_active = false
    _reset_weapon_smear()
    current_clip = wanted
    # Reset RUN's cached travel heading at the transition, not later in
    # _process(): a complete melee can begin/end between render frames.
    # Without this, the first RUN after a strike inherits its old bearing.
    if wanted not in RUN_CLIPS:
        run_motion_initialized = false
        run_turn_previous_direction = Vector2.ZERO
        run_turn_lean_degrees = 0.0
    clip_time = 0.0
    blending_for = 0.0
    blend_duration = fade_seconds

func start_guard() -> void:
    if not loading_ok or guard_playback or combat_playback or step_playback or jump_playback or damage_playback:
        return
    guard_playback = true
    _switch_clip(GUARD_CLIP, equipment_guard_transition / equipment_guard_speed)

func finish_guard() -> void:
    if not guard_playback:
        return
    guard_playback = false
    _switch_clip(WAIT_CLIP, 0.11)

func trigger_guard_reaction() -> void:
    if not loading_ok or not guard_playback:
        return
    _switch_clip(GUARD_REACTION_CLIP, 0.045)
    # If two impacts arrive during the same reaction, restart its authored
    # sequence instead of ignoring the second contact.
    clip_time = 0.0

func guard_reaction_playing() -> bool:
    return guard_playback and current_clip == GUARD_REACTION_CLIP

# Input is target-relative (X right, Y toward target); never rotate the
# actual movement vector, touch input, step direction or player collision.
func _standard_forward_sector() -> bool:
    return v107 != null and v107.run176.active and _v107_allowed()

func _run_forward_sector_center(direction: Vector2) -> float:
    if _standard_forward_sector():
        return V107Motion.Run176.EDGES[0 if direction.x >= 0.0 else 1]
    var favored_side: bool = (
        (direction.x < 0.0 and not run_left_handed)
        or (direction.x > 0.0 and run_left_handed))
    return RUN_MODE_BASE_CENTER_DEGREES + (
        RUN_PREFERRED_SIDE_EXTRA_DEGREES if favored_side else 0.0)

func _run_input_angle_degrees(direction: Vector2) -> float:
    var degrees := absf(rad_to_deg(atan2(direction.x, direction.y)))
    # A Vector2 round trip can put an input exactly on the edge just outside.
    var edge: float = V107Motion.Run176.EDGES[0 if direction.x >= 0.0 else 1]
    if is_equal_approx(degrees, edge) and _standard_forward_sector():
        return edge
    return degrees

func set_run_left_handed(enabled: bool) -> void:
    if run_left_handed == enabled:
        return
    run_left_handed = enabled
    if run_motion_initialized:
        # Explicit preset changes should update the active gait immediately,
        # but existing crossfade / root yaw limits still smooth the visual pose.
        run_retreat_mode = (_run_input_angle_degrees(run_direction_smoothed)
            > _run_forward_sector_center(run_direction_smoothed))

func _set_run_motion_direction(local_direction: Vector2) -> void:
    if local_direction.length_squared() < 0.000001:
        return
    var direction: Vector2 = local_direction.normalized()
    if not run_motion_initialized or current_clip not in RUN_CLIPS:
        run_motion_initialized = true
        run_direction_target = direction
        run_direction_smoothed = direction
        run_turn_sign = 1.0
        run_retreat_mode = (_run_input_angle_degrees(direction)
            > _run_forward_sector_center(direction))
        run_retreat_turn_sign = 1.0 if direction.x >= 0.0 else -1.0
        run_retreat_blend = 1.0 if run_retreat_mode else 0.0
        run_facing_yaw = _run_yaw_for_direction(direction, run_retreat_blend)
        run_upper_yaw_offsets = _run_joint_yaw_targets()
        run_turn_previous_direction = _run_heading_from_weights()
        run_turn_lean_degrees = 0.0
        return
    # In gameplay a sharp cut blends directly from the displayed pose into
    # the destination gait, keeping the current cycle time/phase.
    if _direct_gameplay_run() and absf(run_direction_smoothed.angle_to(direction)) >= deg_to_rad(RUN_DIRECT_CUT_DEGREES):
        _capture_locomotion_pose()
        blending_for = 0.0
        blend_duration = RUN_DIRECT_CUT_BLEND_SECONDS
        boost_to_run_crossfade = false
        # NEON's race gait blends its own change of direction.
        _run_cut = _v107_allowed() and v107.run176.active_leg_set != NeonProfile.SET
        if _heavy_carry_clock >= 0.0:
            _begin_heavy_carry()
        run_turn_previous_direction = direction
        run_turn_lean_degrees = 0.0
        if _v107_allowed():
            v107.run176.release()
    run_direction_target = direction

func _direct_gameplay_run() -> bool:
    return _v107_allowed() or _bird_dynamic_allowed()

func _update_run_retreat_mode(direction: Vector2) -> void:
    var angle: float = _run_input_angle_degrees(direction)
    var edge_center: float = _run_forward_sector_center(direction)
    # Keep the original retreat turn hemisphere while the mixed gait is
    # transitioning. Raw x sign at center-back otherwise flips the Waist.
    if not run_retreat_mode and run_retreat_blend < 0.05 and absf(direction.x) > 0.02:
        run_retreat_turn_sign = 1.0 if direction.x >= 0.0 else -1.0
    # The standard bank blends continuously past its inclusive edge.
    # Keep handedness and hysteresis only for the legacy binary clips.
    if _standard_forward_sector():
        run_retreat_mode = angle > edge_center
        return
    if run_retreat_mode:
        if angle < edge_center - RUN_MODE_HYSTERESIS_DEGREES:
            run_retreat_mode = false
    elif angle > edge_center + RUN_MODE_HYSTERESIS_DEGREES:
        run_retreat_mode = true

func _run_yaw_for_direction(direction: Vector2, retreat_weight: float) -> float:
    # As gait changes to backpedal, rotate the Waist continuously instead of
    # jumping 180° when the RUN/retreat mode first changes.
    var travel_angle: float = atan2(direction.x, direction.y)
    # Right-back rotates toward the right; left-back toward the left.
    # One unconditional -PI sends right-back through the long rotation arc.
    var travel_yaw: float = wrapf(
        -travel_angle + PI * retreat_weight * run_retreat_turn_sign, -PI, PI)
    # Preserve the actual travel yaw (up to the front/back gait sector).
    # Facing the boss is handled by CharacterBody3D and upper-body joints,
    # not by suppressing 90-degree sideways RUN at the Waist.
    return travel_yaw

# A normalized angle blend never shrinks a 180° reversal through Vector2.ZERO.
# The last turn sign resolves noisy input on opposite sides of ±180°.
func _smooth_visual_direction(current: Vector2, target: Vector2,
        delta: float, response_seconds: float, last_turn_sign: float) -> Dictionary:
    var angle_now: float = atan2(current.x, current.y)
    var angle_goal: float = atan2(target.x, target.y)
    var angle_delta: float = wrapf(angle_goal - angle_now, -PI, PI)
    var updated_sign: float = last_turn_sign
    if absf(absf(angle_delta) - PI) < deg_to_rad(VISUAL_OPPOSITE_TURN_BAND_DEGREES):
        angle_delta = absf(angle_delta) * updated_sign
    elif absf(angle_delta) > 0.0001:
        updated_sign = 1.0 if angle_delta > 0.0 else -1.0
    var new_angle: float = angle_now
    var deadband := deg_to_rad(VISUAL_TURN_DEADBAND_DEGREES)
    if current_clip in RUN_CLIPS and _standard_forward_sector():
        # Do not strand the pose on the other side of a sector boundary.
        var magnitude := absf(rad_to_deg(angle_goal))
        var edge_side := 0 if angle_goal >= 0.0 else 1
        if magnitude >= float(V107Motion.Run176.EDGES[edge_side]) - VISUAL_TURN_DEADBAND_DEGREES and (
                magnitude <= float(V107Motion.Run176.FULLS[edge_side]) + VISUAL_TURN_DEADBAND_DEGREES):
            deadband = 0.0
    if absf(angle_delta) > deadband:
        var alpha: float = 1.0 - exp(-maxf(delta, 0.0) / response_seconds)
        new_angle += angle_delta * alpha
    return {"heading": Vector2(sin(new_angle), cos(new_angle)),
        "turn_sign": updated_sign}

func get_run_dominant_clip() -> String:
    if _bird_r71_selected():
        return "R71_BIRD_C" if bird_r71_sampled else "R71_BIRD_C_NOT_SAMPLED"
    return RUN_BACK_CLIP if run_retreat_mode else RUN_CLIP

# Four authored BOOST poses are static Blockbench keyframes. Blend the two
# neighboring cardinal poses in target-relative travel space; leave RUN's
# forward/retreat gait and body tracking completely separate.
func _set_boost_motion_direction(local_direction: Vector2) -> void:
    if local_direction.length_squared() < 0.000001:
        return
    var direction: Vector2 = local_direction.normalized()
    if not boost_direction_initialized or current_clip != BOOST_CLIP:
        boost_direction_initialized = true
        boost_direction_smoothed = direction
        boost_turn_sign = 1.0
    boost_direction_target = direction

func get_boost_dominant_clip() -> String:
    if absf(boost_direction_smoothed.x) > absf(boost_direction_smoothed.y):
        return BOOST_RIGHT_CLIP if boost_direction_smoothed.x >= 0.0 else BOOST_LEFT_CLIP
    return BOOST_CLIP if boost_direction_smoothed.y >= 0.0 else BOOST_BACK_CLIP

func _sample_boost_pose(clip_name: String, uid: String) -> Dictionary:
    var source_tracks: Dictionary = animations[clip_name]["tracks"]
    var bone_tracks: Dictionary = source_tracks.get(uid, {})
    var rotations: Array = bone_tracks.get("rotation", [])
    var positions: Array = bone_tracks.get("position", [])
    var scales: Array = bone_tracks.get("scale", [])
    return {
        "rotation": _rotation_at(rotations, 0.0) if not rotations.is_empty() else bind_rotations[uid],
        "position": _value_at(positions, 0.0) * UNIT,
        "scale": _value_at(scales, 0.0) if not scales.is_empty() else Vector3.ONE
    }

func _blended_boost_pose(uid: String) -> Dictionary:
    var direction: Vector2 = boost_direction_smoothed
    if direction.length_squared() < 0.000001:
        direction = Vector2(0.0, 1.0)
    var fore_aft: String = BOOST_CLIP if direction.y >= 0.0 else BOOST_BACK_CLIP
    var lateral: String = BOOST_RIGHT_CLIP if direction.x >= 0.0 else BOOST_LEFT_CLIP
    # 0=forward/back, 1=right/left; exact authored cardinal poses at endpoints.
    var lateral_weight: float = atan2(absf(direction.x), absf(direction.y)) / (PI * 0.5)
    var fore_aft_pose: Dictionary = _sample_boost_pose(fore_aft, uid)
    var lateral_pose: Dictionary = _sample_boost_pose(lateral, uid)
    var fore_aft_rotation: Quaternion = fore_aft_pose["rotation"]
    var lateral_rotation: Quaternion = lateral_pose["rotation"]
    var fore_aft_position: Vector3 = fore_aft_pose["position"]
    var lateral_position: Vector3 = lateral_pose["position"]
    var fore_aft_scale: Vector3 = fore_aft_pose["scale"]
    var lateral_scale: Vector3 = lateral_pose["scale"]
    return {
        "rotation": fore_aft_rotation.slerp(lateral_rotation, lateral_weight).normalized(),
        "position": fore_aft_position.lerp(lateral_position, lateral_weight),
        "scale": fore_aft_scale.lerp(lateral_scale, lateral_weight)
    }

# Only the gameplay rig opts in. Keep exhibition, bird C and heavy SLIDE unchanged.
func enable_v107_locomotion(automatic := true) -> void:
    if automatic: # 映画の場面は、床や物に合わせて作った動きのまま
        auto_run.setup(self, equipment_handler)
    v107 = V107Motion.new()
    v107.enabled = v107.valid()
    v107.tuning = equipment_handler.part_tuning if equipment_handler != null else null
    v107_floor_y = position.y
    _ensure_bird_r71()

func _v107_allowed() -> bool:
    return v107 != null and v107.enabled and loading_ok and equipment_handler != null \
        and str(equipment_handler.call("current_for", "legs")) != "C" \
        and not heavy_slide_run_enabled and not training_ko_active \
        and not combat_playback and not step_playback and not jump_playback \
        and not damage_playback and not guard_playback

func _v107_run() -> bool:
    return _v107_allowed() and current_clip in RUN_CLIPS

func set_run_gait_speed(speed: float) -> void:
    native_run_speed = maxf(0.0, speed)
    run_gait_target = RunSpeedPolicy.ratio_for(speed)

func _adaptive_run_active() -> bool:
    return v107 != null and current_clip in RUN_CLIPS and not heavy_slide_run_enabled \
        and not combat_playback and not step_playback and not jump_playback \
        and not damage_playback and not guard_playback and not combat_paused \
        and (not _v107_run() or v107.transition == 0)

func _apply_adaptive_run_pose() -> void:
    if _bird_r71_selected() or not _adaptive_run_active() or not run_motion_initialized:
        return
    # Fade the correction in with the existing clip blend; exact identity at nominal speed.
    var weight: float = clampf(blending_for / maxf(blend_duration, 0.00001), 0.0, 1.0)
    var stride_delta: float = (RunSpeedPolicy.stride(run_gait_ratio) - 1.0) * weight
    var speed_delta: float = (run_gait_ratio - 1.0) * weight
    var bird_legs: bool = equipment_handler != null and str(equipment_handler.call("current_for", "legs")) == "C"
    var front_stride: float = 1.0 if bird_legs else equipment_handler.part_tuning.ratio("run", "front")
    var back_stride: float = 1.0 if bird_legs else equipment_handler.part_tuning.ratio("run", "back")
    if absf(stride_delta) < 0.001 and front_stride == 1.0 and back_stride == 1.0:
        return
    var local_dir := Vector3(run_direction_smoothed.x, 0.0, -run_direction_smoothed.y)
    var direction: Vector3 = global_basis * local_dir
    direction.y = 0.0
    if direction.length_squared() < 0.0001:
        return
    direction = direction.normalized()
    var waist: Node3D = bones.get(RUN_ROOT_BONE_UUID) as Node3D
    if waist == null or equipment_handler == null:
        return
    var bird: bool = str(equipment_handler.call("current_for", "legs")) == "C"
    var chain: Array[Node3D] = []
    if bird:
        if bird_bone_ids.size() != 6:
            return
        for uid in bird_bone_ids:
            chain.append(bones.get(uid) as Node3D)
    else:
        chain = v107._chains(self)
    if chain.size() != 6:
        return
    for joint in chain:
        if not is_instance_valid(joint):
            return
    # Store authored ankle goals before adding pelvis lean/bob. Only travel-axis
    # excursion changes; lateral spacing, sole rotation and vertical ankle path stay.
    var goals: Array[Transform3D] = []
    for side in range(2):
        var hip: Node3D = chain[side * 3]
        var foot: Node3D = chain[side * 3 + 2]
        var goal: Transform3D = foot.global_transform
        var along: float = (goal.origin - hip.global_position).dot(direction)
        goal.origin += direction * clampf(along * stride_delta, -0.22, 0.22)
        # 前後の比は足の軌道ごとずらす。接地中の速さが変わらず、足が滑らない。
        goal.origin += direction * clampf((along * ((front_stride + back_stride) * 0.5 - 1.0)
            + (front_stride - back_stride) * 0.5 * equipment_handler.part_tuning.STRIDE_HALF) * weight, -0.25, 0.25)
        goals.append(goal)
    # Small visual-only pelvis response; preserve authored support/flight timing.
    var idle: Dictionary = _sample_step_clip_pose(WAIT_CLIP, RUN_ROOT_BONE_UUID, 0.0)
    var idle_offset: Vector3 = idle["position"]
    var bind: Vector3 = bind_positions[RUN_ROOT_BONE_UUID]
    var bob: float = waist.position.y - bind.y - idle_offset.y
    waist.position.y += clampf(bob * speed_delta * (0.22 if bird else 0.14), -0.025, 0.025)
    var axis: Vector3 = Vector3.UP.cross(direction).normalized()
    waist.global_basis = Basis(Quaternion(axis, deg_to_rad(speed_delta * (5.0 if bird else 3.0)))) * waist.global_basis
    # Existing rigid two-link solver clamps unreachable goals, retains knee plane
    # and ankle orientation, and never stretches the bone/mesh.
    for side in range(2):
        if not bird and _solve_v107_standard_foot(chain[side * 3 + 2], goals[side]):
            continue
        v107._solve(chain[side * 3], chain[side * 3 + 1], chain[side * 3 + 2], goals[side])

# 重装の脚は標準より長い。同じ関節の角度のままでは歩幅が広がり、接地中の足が滑る。
# 標準の脚で同じ姿勢をとったときの足首の道筋を使い、長い脚はIKで届かせる。
func _heavy_stride_goal(chain: Array, side: int) -> Vector3:
    var hip: Node3D = chain[0]
    var knee: Node3D = chain[1]
    var mark := "L" if side == 0 else "R"
    var shin: Vector3 = ModularArmor.LEG_BIND["LowerLeg_" + mark]
    var ankle: Vector3 = ModularArmor.LEG_BIND["Foot_" + mark]
    var legs: String = v107.run176.active_leg_set
    var bind: Dictionary = LONG_LEGS[legs]["bind"]
    var own: Vector3 = bind["LowerLeg_" + mark] + bind["Foot_" + mark]
    var spare := own - shin - ankle
    var reach := hip.global_basis.orthonormalized() * (shin + knee.basis.orthonormalized() * ankle)
    var lane := global_basis.orthonormalized()
    if LONG_LEGS[legs].get("retarget", false):
        # 付け根から外へ開いた脚。横走りでは腰ごと向きが変わるので、開きも腰の向きに合わせ、左右の足跡の間を保つ。
        var ahead: Vector3 = (bones[RUN_ROOT_BONE_UUID] as Node3D).global_basis * Vector3.FORWARD
        lane = Basis(Vector3.UP, atan2(-ahead.x, -ahead.z))
    return hip.global_position + reach + Vector3.UP * (spare.y + float(v107.run176.OWN_HEIGHT[legs])) \
        + lane * Vector3(spare.x, 0.0, spare.z)

static var HB_TOE := 0.75
static var HB_LOW := 0.3
static var HB_HIGH := 0.6
func _plant_r176_support(delta: float) -> void:
    if v107.transition != 0 or combat_paused or not _standard_ankle_contact_enabled():
        _reset_neon_run_fit()
        v107.run176.release()
        return
    var floor_targets := _standard_brake_ankle_y()
    if floor_targets.size() != 2:
        _reset_neon_run_fit()
        v107.run176.release()
        return
    if v107.run176.active_leg_set == NeonProfile.SET and v107.turn_stage == 0:
        neon_run_fit_elapsed = minf(0.36,neon_run_fit_elapsed + delta)
        if neon_race_enabled:
            neon_race_elapsed = minf(0.55,neon_race_elapsed+delta)
            var race_weight := smoothstep(0.033,0.48,neon_race_elapsed)
            if race_weight > 0.0001 and _plant_neon_race(delta,race_weight,floor_targets):
                _blend_neon_race_turn(delta,floor_targets,race_weight)
                return
        else:
            neon_race_elapsed = 0.0
        var mix := smoothstep(0.038,0.30,neon_run_fit_elapsed)
        # The rear crossover already crosses the inner thigh shells.
        # Respect that lane separately from ordinary backpedalling.
        var angle := absf(rad_to_deg(atan2(run_direction_smoothed.x,run_direction_smoothed.y)))
        var rear_cross := smoothstep(153.0,162.0,angle)*(1.0-smoothstep(168.0,176.0,angle))
        # Pure side strides also cross the broad boots late in transfer.
        # At that sector preserve both the original lanes and root height.
        var sidestep := smoothstep(56.0,74.0,angle)*(1.0-smoothstep(125.0,130.0,angle))
        mix *= (1.0-rear_cross)*(1.0-sidestep)
        if mix <= 0.0001:
            neon_run_pelvis_rise = 0.0
            neon_run_previous_sole = Vector2.INF
        if mix > 0.0001 and _plant_narrow_neon_run(delta,mix,floor_targets):
            _blend_neon_race_turn(delta,floor_targets,0.0)
            return
    else:
        _reset_neon_run_fit()
    var run_goals := []
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var foot: Node3D = chain[5]
        if not is_instance_valid(foot):
            continue
        var side := 0 if foot.name == &"Foot_L" else 1
        var goal: Transform3D = foot.global_transform
        if v107.run176.OWN_HEIGHT.has(v107.run176.active_leg_set):
            goal.origin = _heavy_stride_goal(chain, side)
        goal.origin.y = v107.standard_stride_y(goal.origin.y,floor_targets[side])
        goal.origin = v107.run176.support(side,goal.origin,goal.origin.y-floor_targets[side],
            global_position,v107.velocity,delta)
        run_goals.append([foot, goal, side])
    if auto_run.ready() or v107.run176.active_leg_set not in V107Motion.Run176.KEEP_EDGE:
        _share_run_twist(delta)
        _open_run_feet(run_goals, floor_targets)
        _hold_run_turn(run_goals, floor_targets, delta)
    for pair in run_goals:
        _solve_v107_standard_foot(pair[0], pair[1])
    _blend_neon_race_turn(delta,floor_targets,0.0)

## 左と斜め後ろへ走る時に、左右の足が重なって見える脚。（片側、m）
## [左走りで足す幅, 左走りで振る足を外へ回す量, 右後ろの幅, 右後ろの回す量, 左後ろの幅, 左後ろの回す量]
const OPEN_FEET := {
    "AST": [0.04, 0.05, 0.13, 0.12, 0.09, 0.11], "FLR": [0.07, 0.07, 0.08, 0.10, 0.09, 0.13], "FUJ": [0.08, 0.09, 0.09, 0.12, 0.10, 0.15],
    "HWK": [0.07, 0.07, 0.08, 0.09, 0.07, 0.15], "RAI": [0.08, 0.08, 0.09, 0.11, 0.10, 0.14], "SUI": [0.07, 0.07, 0.08, 0.09, 0.07, 0.15],
    "SWF": [0.07, 0.08, 0.08, 0.10, 0.075, 0.16], "TAR": [0.09, 0.10, 0.10, 0.13, 0.11, 0.16], "VAL": [0.07, 0.07, 0.08, 0.09, 0.07, 0.15],
}
## すねが太いバニー3体は、前走りでも両足が1本の線に乗って、すねがめり込む。前と斜め前で足す幅
const OPEN_FRONT := {"FUJ": 0.06, "RAI": 0.05, "TAR": 0.07}
const OPEN_HIP := 10.0 # 斜め後ろで、腰を敵の正面からこの角度までにそろえる
const OPEN_HIP_MAX := 45.0
const OPEN_DROP := 0.02
const OPEN_LEAD := 0.11 # 左後ろだけ、左足を進む側、右足を残す側へずらす。右後ろの走りは元からこの形
## 足の行き先を腰の左右へ開く。着いている足は幅が一定なので床を滑らない。
## 後ろ走りの腰は構えのぶん右を向き、右後ろでは横歩きのように脚が重なる。斜め後ろだけ、腰を敵の正面へ戻す。
func _open_run_feet(goals: Array, floors: Array[float]) -> void:
    if not OPEN_FEET.has(v107.run176.active_leg_set):
        return
    var amount: Array = OPEN_FEET[v107.run176.active_leg_set]
    var angle := rad_to_deg(atan2(run_direction_smoothed.x, run_direction_smoothed.y))
    var weight := clampf(blending_for / maxf(blend_duration, 0.00001), 0.0, 1.0)
    var left := smoothstep(-78.0, -88.0, angle) * smoothstep(-104.0, -94.0, angle) * weight
    var rear := smoothstep(108.0, 128.0, absf(angle)) * smoothstep(176.0, 158.0, absf(angle)) * weight
    var front := float(OPEN_FRONT.get(v107.run176.active_leg_set, 0.0)) * smoothstep(106.0, 92.0, angle) * smoothstep(-88.0, -78.0, angle) * weight
    if left + rear + front < 0.0001:
        return
    var facing := get_parent_node_3d().global_basis.orthonormalized()
    var way := facing * Vector3(sin(deg_to_rad(angle)), 0.0, -cos(deg_to_rad(angle)))
    var waist: Node3D = bones[RUN_ROOT_BONE_UUID]
    var torso: Node3D = bones[RUN_TORSO_BONE_UUID]
    var turn := 0.0
    if rear > 0.0:
        var ahead := facing.inverse() * waist.global_basis * Vector3.FORWARD
        var yaw := rad_to_deg(atan2(ahead.x, -ahead.z)) # 右向きが正
        var back := wrapf(angle + 180.0, -180.0, 180.0)
        turn = -deg_to_rad(clampf(clampf(back, -OPEN_HIP, OPEN_HIP) - yaw, -OPEN_HIP_MAX, OPEN_HIP_MAX)) * rear
        var keep := torso.global_basis
        waist.global_basis = Basis(Vector3.UP, turn) * waist.global_basis
        torso.global_basis = keep
        waist.global_position.y -= OPEN_DROP * rear # 足を開いた分、伸び切って引きずらないように腰を下げる
    var right := Vector3(waist.global_basis.x.x, 0.0, waist.global_basis.x.z).normalized()
    var across := way.cross(Vector3.UP).normalized()
    var lateral := clampf(right.dot(across) / 0.5, -1.0, 1.0)
    var lanes := across * lateral + way * signf(right.dot(way)) * sqrt(maxf(0.0, 1.0 - lateral * lateral))
    var kind := 4 if angle < 0.0 else 2
    for pair in goals:
        var goal: Transform3D = pair[1]
        var sign_of := -1.0 if pair[2] == 0 else 1.0
        var lift := smoothstep(0.06, 0.17, goal.origin.y - floors[pair[2]])
        goal.origin += lanes * sign_of * ((float(amount[0]) + float(amount[1]) * lift) * left
            + (float(amount[kind]) + float(amount[kind + 1]) * lift) * rear + front)
        if angle < 0.0:
            goal.origin -= way * sign_of * OPEN_LEAD * rear
        goal.basis = Basis(Vector3.UP, turn) * goal.basis
        pair[1] = goal

## 横や斜め後ろへ走る時、腰だけを真横へ向け切らず、残りを胸と分け合う。足の行き先は変えない。
var _run_footing: RefCounted = preload("res://scripts/sera_run_footing.gd").new()
var _run_held_angle := INF
var _run_held_tick := -9
func _hold_run_turn(goals: Array, floors: Array[float], delta: float) -> void:
    var angle := atan2(run_direction_smoothed.x, run_direction_smoothed.y)
    var facing := get_parent_node_3d().global_basis.get_euler().y
    if _run_held_tick < Engine.get_process_frames() - 1 or blending_for < blend_duration:
        _run_footing.reset()
        _run_held_angle = INF
    _run_held_tick = Engine.get_process_frames()
    var swept := absf(wrapf(angle - _run_held_angle, -PI, PI)) if is_finite(_run_held_angle) else 0.0
    var turned := swept > deg_to_rad(4.0)
    _run_footing.turning = swept > deg_to_rad(30.0) * delta
    _run_held_angle = angle
    for pair in goals:
        var goal: Transform3D = pair[1]
        goal.origin = _run_footing.foot(pair[2], goal.origin, goal.origin.y - floors[pair[2]], turned, delta)
        pair[1] = goal
    for id in [RUN_ROOT_BONE_UUID, RUN_TORSO_BONE_UUID]:
        var bone: Node3D = bones[id]
        var under: Node3D = bones[RUN_TORSO_BONE_UUID]
        var keep := under.global_basis
        var now := atan2(bone.global_basis.z.x, bone.global_basis.z.z)
        var shown: float = _run_footing.yaw(id, now - facing, turned, delta) + facing
        bone.global_basis = Basis(Vector3.UP, shown - now) * bone.global_basis
        if id == RUN_ROOT_BONE_UUID:
            under.global_basis = keep

var auto_run: RefCounted = preload("res://scripts/sera_auto_run.gd").new()
## 胸の向きは武器の構えで違う（片手剣と大剣は右、長柄は左を向く）。腰と胸のねじれを測り、TWIST_KEEP を超えた分を分け合う。
const TWIST_KEEP := 25.0
var _run_chest_yaw := INF
func _share_run_twist(delta: float) -> void:
    var angle := rad_to_deg(atan2(run_direction_smoothed.x, run_direction_smoothed.y))
    var waist: Node3D = bones[RUN_ROOT_BONE_UUID]
    var torso: Node3D = bones[RUN_TORSO_BONE_UUID]
    var chest: Node3D = bones[RUN_CHEST_BONE_UUID]
    var facing := get_parent_node_3d().global_basis.get_euler().y
    var now := wrapf(atan2(chest.global_basis.z.x, chest.global_basis.z.z) - facing, -PI, PI)
    if not is_finite(_run_chest_yaw) or _run_held_tick < Engine.get_process_frames() - 1:
        _run_chest_yaw = now
    _run_chest_yaw += wrapf(now - _run_chest_yaw, -PI, PI) * (1.0 - exp(-delta / 0.22))
    var amount := (1.0 - V107Motion.Run176.rear(angle)) * clampf(blending_for / maxf(blend_duration, 0.00001), 0.0, 1.0)
    # 右回りを正にした、胸から見た腰の向き
    var twist := wrapf(angle + rad_to_deg(_run_chest_yaw) + rad_to_deg(_run_tuned_twist), -180.0, 180.0)
    # 真後ろ近くまでねじれた時に、分け合う向きを左右へ行き来させない
    if absf(twist) > 140.0 and _run_share_side * twist < 0.0 and _run_shared != Vector2.ZERO:
        twist -= 360.0 * signf(twist)
    _run_share_side = signf(twist)
    var over := maxf(0.0, absf(twist) - TWIST_KEEP) * amount
    var hip := minf(over, 20.0 + 0.15 * maxf(0.0, over - 38.0))
    var upper := minf(over - hip, 50.0)
    if _run_held_tick < Engine.get_process_frames() - 1:
        _run_shared = Vector2(hip, upper) * signf(twist)
    # 進む向きが急に変わっても、胸と腰を1コマで回さない
    _run_shared = _run_shared.lerp(Vector2(hip, upper) * signf(twist), 1.0 - exp(-delta / 0.05))
    var keep := torso.global_basis
    waist.global_basis = Basis(Vector3.UP, deg_to_rad(_run_shared.x)) * waist.global_basis
    torso.global_basis = Basis(Vector3.UP, -deg_to_rad(_run_shared.y)) * keep
    _run_plain_twist = _flat_yaw(chest) - _flat_yaw(waist)

## 部品ごとの調整は姿勢の後から足される。その分のねじれを1コマ遅れで覚えておく。
var _run_tuned_twist := 0.0
var _run_shared := Vector2.ZERO
var _run_share_side := 0.0
var _run_plain_twist := INF
static func _flat_yaw(bone: Node3D) -> float:
    return atan2(bone.global_basis.z.x, bone.global_basis.z.z)
func _note_run_twist(delta: float) -> void:
    if not is_finite(_run_plain_twist):
        return
    var shown := _flat_yaw(bones[RUN_CHEST_BONE_UUID]) - _flat_yaw(bones[RUN_ROOT_BONE_UUID])
    _run_tuned_twist += wrapf(shown - _run_plain_twist - _run_tuned_twist, -PI, PI) * (1.0 - exp(-delta / 0.12))
    _run_plain_twist = INF

# A fitted NEON leg stance, independent of which torso, arms or head is
# mounted. This pass owns visual height only, after the native contact.
# Keep the planned world-space ankle marks and the sampled waist attitude.
func _raise_neon_waist(sole_heights: Dictionary, idle: bool) -> void:
    var waist: Node3D = bones.get(RUN_ROOT_BONE_UUID)
    if waist == null or not sole_heights.has("L") or not sole_heights.has("R"):
        return
    if (idle or v107.transition == 2) and _heavy_ready_known():
        return # The greatsword's stance has no added lift to arrive at.
    var target := NEON_WAIST_IDLE_LIFT
    if not idle and current_clip in RUN_CLIPS:
        var direction := rad_to_deg(atan2(run_direction_smoothed.x, run_direction_smoothed.y))
        target = NeonWaistBank.sample(direction, clip_time)
        # The high side/rear rails own the actual pelvis curve. Keep the
        # older waist adjustment only where the old gait is contributing.
        target *= 1.0-NeonHighGait.blend(direction)*_neon_race_influence
        # The authored envelope is measured at ordinary speed. Keep some
        # height for an analogue walk without inheriting the run pose gain.
        target *= lerpf(0.62, 1.0, smoothstep(1.3, 4.0625, native_run_speed))
    # The outgoing stance is already raised in the native START/STOP source.
    # Add height only to the fraction arriving from an uncorrected take.
    if v107.transition == 1:
        target *= v107._s5((v107.transition_time - V107Motion.START_LOAD)
            / (V107Motion.START_SECONDS - V107Motion.START_LOAD))
    elif v107.transition == 2:
        target = NEON_WAIST_IDLE_LIFT * v107._ease(v107.transition_time / 0.55)
    elif not idle and current_clip in RUN_CLIPS and blending_for < blend_duration:
        target *= smoothstep(0.0, 1.0, blending_for / maxf(blend_duration, 0.0001))
    if target < 0.0005:
        return
    var standard_chains: Array[Array] = []
    var goals: Array[Transform3D] = []
    var reach_lift := INF
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var hip: Node3D = chain[0]
        var knee: Node3D = chain[1]
        var foot: Node3D = chain[5]
        if not is_instance_valid(foot) or not hip.scale.is_equal_approx(Vector3.ONE):
            return
        var mark := foot.global_transform
        var offset := mark.origin - hip.global_position
        var reach := (knee.position.length() + (knee.scale * foot.position).length()
            - NEON_WAIST_REACH_RESERVE) * waist.global_basis.y.length()
        # Reserve a little bend past the shell joints, even near extension.
        # An outlying stance or swing mark caps height; don't drag it inwards.
        var planar_sq := offset.x * offset.x + offset.z * offset.z
        reach_lift = minf(reach_lift, offset.y + sqrt(maxf(0.0, reach*reach-planar_sq)))
        standard_chains.append(chain)
        goals.append(mark)
    if standard_chains.size() != 2 or reach_lift <= 0.0:
        return
    var rising := target * tanh(reach_lift / target)
    if rising <= 0.0005:
        return
    # Ramp only the newly enabled WAIT lift over the displayed guard pose.
    # The reach cap and terminal contact solve are unchanged.
    if _guard_to_wait_crossfade and current_clip == WAIT_CLIP and blending_for < blend_duration:
        rising *= smoothstep(0.0, blend_duration, blending_for)
        if rising <= 0.0:
            return
    waist.global_position.y += rising
    for i in range(2):
        var chain: Array = standard_chains[i]
        var thigh: Node3D = chain[0]
        var knee: Node3D = chain[1]
        var foot: Node3D = chain[5]
        var q: Quaternion = (chain[2] as Quaternion).inverse() * thigh.quaternion
        var axis: Vector3 = chain[4]
        var swing := (q * _leg_axis_twist(q, axis).inverse()).normalized()
        var bend: Quaternion = (chain[3] as Quaternion).inverse() * knee.quaternion
        _fit_hinge_ankle_goal(chain, goals[i], swing, bend)
        var side := "L" if foot.name == &"Foot_L" else "R"
        var sole_gap := global_position.y + float(sole_heights[side]) - EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
        # Preserve the ground-facing boot exactly while near a plant.
        # A freely swinging shoe retains the stock shin-relative bind.
        var influence := 1.0 - smoothstep(0.025, 0.105, sole_gap)
        foot.quaternion = _standard_ankle_bind(foot)
        var neutral := foot.global_basis.get_rotation_quaternion()
        foot.global_basis = Basis(neutral.slerp(goals[i].basis.get_rotation_quaternion(), influence))


func _reset_neon_run_fit() -> void:
    neon_race_elapsed = 0.0
    _neon_race_influence = 0.0
    _neon_race_turn_direction = Vector2.ZERO
    _neon_race_turn_time = 1.0
    neon_run_fit_elapsed = 0.0
    neon_run_pelvis_rise = 0.0
    neon_run_previous_sole = Vector2.INF


# Follow the newly requested travel direction immediately. Only the previous
# visual support foot and pelvis height survive the abrupt change of bank.
# The held boot is released before the incoming leg can exceed its rigid reach.
func _blend_neon_race_turn(delta: float, floors: Array[float], influence: float) -> void:
    if not neon_race_enabled or v107.run176.active_leg_set!=NeonProfile.SET or v107.turn_stage!=0:
        return
    var heading := run_direction_smoothed.normalized()
    var now_forward:=absf(rad_to_deg(atan2(heading.x,heading.y)))<58.0
    var prior_side_or_back:=absf(rad_to_deg(atan2(_neon_race_turn_direction.x,_neon_race_turn_direction.y)))>=58.0
    var bridge:=_neon_race_influence>0.24 or (now_forward and prior_side_or_back)
    if bridge and not heading.is_zero_approx() and not _neon_race_turn_direction.is_zero_approx() \
            and heading.dot(_neon_race_turn_direction)<0.910:
        _neon_race_turn_time=0.0
        _neon_race_link_height=_neon_race_last_height
        _neon_race_link_axis=_neon_race_last_axis
        _neon_race_link_root=_neon_race_last_root
        for i in 2:
            _neon_race_link_ankles[i]=_neon_race_last_ankles[i]
            _neon_race_link_support[i]=_neon_race_last_support[i]
            _neon_race_release[i]=false
    _neon_race_influence=influence
    _neon_race_turn_direction=heading
    _neon_race_turn_time=minf(1.0,_neon_race_turn_time+delta)
    if _neon_race_turn_time>=0.34 or not _neon_race_link_ankles[0].is_finite() or not _neon_race_link_ankles[1].is_finite():
        return
    var t:=_neon_race_turn_time
    var pose:=smoothstep(0.0,0.19,t)
    var waist: Node3D=bones[RUN_ROOT_BONE_UUID]
    var torso: Node3D=bones[RUN_TORSO_BONE_UUID]
    var original_torso:=torso.global_basis.get_rotation_quaternion()
    var axis:=Vector3(waist.global_basis.z.x,0.0,waist.global_basis.z.z).normalized()
    var twist:=clampf(axis.signed_angle_to(_neon_race_link_axis,Vector3.UP),-0.48,0.48)
    twist*=1.0-smoothstep(0.035,0.135,t)
    waist.global_basis=Basis(Vector3.UP,twist)*waist.global_basis
    # The corrective hip twist is small and temporary, never a turn of the
    # underlying movement/target; restore most of the original weapon aim.
    torso.global_basis=Basis(torso.global_basis.get_rotation_quaternion().slerp(original_torso,0.60))
    var lateral:=Vector3(waist.global_basis.x.x,0.0,waist.global_basis.x.z).normalized()
    if t<=0.038 and _neon_race_link_support[0]!=_neon_race_link_support[1]:
        var id:=0 if _neon_race_link_support[0] else 1
        var sign_x:=-1.0 if id==0 else 1.0
        var reach:=sign_x*(_neon_race_link_ankles[id]-waist.global_position).dot(lateral)
        var correct:=clampf(0.094-reach,0.0,0.076)
        waist.global_position-=lateral*sign_x*correct
    var goal_height := lerpf(_neon_race_link_height,waist.global_position.y,pose)
    var goals: Array[Transform3D]=[Transform3D.IDENTITY,Transform3D.IDENTITY]
    var feet: Array[Node3D]=[null,null]
    var drift:=global_position-_neon_race_link_root
    drift.y=0.0
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var foot: Node3D=chain[5]
        var hip: Node3D=chain[0]
        var knee: Node3D=chain[1]
        if not is_instance_valid(foot):
            continue
        var side:=0 if foot.name==&"Foot_L" else 1
        feet[side]=foot
        var target:=foot.global_transform
        var source:=_neon_race_link_ankles[side]
        var sign_x:=-1.0 if side==0 else 1.0
        var crossed:=sign_x*(source-waist.global_position).dot(lateral)<0.075
        if _neon_race_link_support[side] and (t>0.038 or crossed):
            _neon_race_release[side]=true
            _neon_race_link_support[side]=false
        var keep:=_neon_race_link_support[side]
        if keep:
            target.origin=source
            target.origin.y=maxf(floors[side],target.origin.y)
            v107.run176.anchors[side]=target.origin
            v107.run176.planted[side]=true
        else:
            var launch:=source+drift
            target.origin=launch.lerp(target.origin,pose)
            var clearance:=0.126*(1.0-smoothstep(0.235,0.34,t))
            var lateral_goal:=sign_x*(target.origin-waist.global_position).dot(lateral)
            var correction:=maxf(0.0,clearance-lateral_goal)
            target.origin+=lateral*sign_x*correction
            if _neon_race_release[side]:
                var kick:=smoothstep(0.0,0.025,t)*(1.0-smoothstep(0.085,0.19,t))
                target.origin.y=maxf(target.origin.y,floors[side]+0.080*kick)
            if correction>0.010 and t>0.10:
                # Don't glue the native R17.6 anchor to a foot being routed
                # out of an armor crossover. Only land once the pass is clear.
                target.origin.y=maxf(target.origin.y,floors[side]+0.064*smoothstep(0.01,0.13,correction))
                v107.run176.planted[side]=false
            elif t<=0.055:
                v107.run176.planted[side]=false
            # A settling sole may only claim new support once its next
            # anchor is reachable and quiet. Reuse a reachable touchdown,
            # or finish the transfer in the air instead of dragging a boot.
            var last:=_neon_race_last_ankles[side]
            var path:=target.origin-last
            path.y=0.0
            if _neon_race_last_support[side] and last.is_finite() and path.length()>0.010 and target.origin.y-floors[side]<0.035:
                var hip_at_height:=hip.global_position+Vector3.UP*(goal_height-waist.global_position.y)
                var link_length:=knee.position.length()+foot.position.length()-0.038
                var on_own_side:=sign_x*(last-waist.global_position).dot(lateral)>=0.092
                if on_own_side and last.distance_to(hip_at_height)<link_length:
                    target.origin=Vector3(last.x,floors[side],last.z)
                    v107.run176.anchors[side]=target.origin
                    v107.run176.planted[side]=true
                    keep=true
                else:
                    target.origin.y=maxf(target.origin.y,floors[side]+0.050)
                    v107.run176.planted[side]=false
        var offset:=target.origin-hip.global_position
        var reach:=knee.position.length()+foot.position.length()-0.024
        var available:=sqrt(maxf(0.0,reach*reach-Vector2(offset.x,offset.z).length_squared()))
        var top:=target.origin.y+available-(hip.global_position.y-waist.global_position.y)
        if keep:
            goal_height=minf(goal_height,top)
        elif top<goal_height:
            # A free foot may tuck up or reach less far; it must not pull
            # the pelvis down as though it were the current support leg.
            target.origin.y+=minf(0.048,goal_height-top)
        goals[side]=target
    if feet[0]==null or feet[1]==null:
        return
    waist.global_position.y=goal_height
    for side in 2:
        _solve_v107_standard_foot(feet[side],goals[side])


func _remember_neon_race_support(sole_heights: Dictionary) -> void:
    if not neon_race_enabled or v107.run176.active_leg_set!=NeonProfile.SET or v107.transition!=0 or v107.turn_stage!=0:
        return
    if not sole_heights.has("L") or not sole_heights.has("R"):
        return
    var waist:Node3D=bones[RUN_ROOT_BONE_UUID]
    _neon_race_last_height=waist.global_position.y
    _neon_race_last_axis=Vector3(waist.global_basis.z.x,0.0,waist.global_basis.z.z).normalized()
    _neon_race_last_root=global_position
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var foot: Node3D=chain[5]
        if not is_instance_valid(foot):
            continue
        var side:=0 if foot.name==&"Foot_L" else 1
        var gap:=global_position.y+float(sole_heights["L" if side==0 else "R"])-EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
        _neon_race_last_support[side]=absf(gap)<=0.004
        _neon_race_last_ankles[side]=foot.global_position


## ネオンの後ろ走り。腰を進む線へ寄せる割合、足の幅（前と横の片側82mmに掛ける）、斜めで足す幅、斜めで振る足を外へ回す量
const NEON_BACK_SQUARE := 0.85
const NEON_BACK_LANE := 1.6
const NEON_DIAGONAL_LANE := 2.2
const NEON_DIAGONAL_ARC := 4.5
const NEON_HIP_RATE := 14.0 # 腰と胸の向きが回る速さの上限（ラジアン/秒）
var _neon_hip_yaw := NAN
var _neon_chest_yaw := 0.0
var _neon_hip_tick := -9
func _plant_neon_race(delta: float, weight: float, floors: Array[float]) -> bool:
    var walker: Node3D = get_parent_node_3d()
    if walker == null:
        return false
    var travel := Vector3(v107.velocity.x,0.0,v107.velocity.z).normalized()
    if travel.length_squared() < 0.95:
        return false
    var angle:=rad_to_deg(atan2(run_direction_smoothed.x,run_direction_smoothed.y))
    var transverse := travel.cross(Vector3.UP).normalized()
    var waist: Node3D = bones[RUN_ROOT_BONE_UUID]
    var original: Transform3D = waist.global_transform
    # 足の左右は、進む向きではなく腰の左右で決める。後ろへ走る時は腰が敵を向いたままなので、
    # 進む向きで決めると左右の足が入れ替わって交差する。前と横は、腰が進む向きを向くので元のまま。
    var hip_right := Vector3(original.basis.x.x,0.0,original.basis.x.z).normalized()
    var facing_side := hip_right.dot(transverse)
    var backing := 1.0-smoothstep(-0.35,0.35,facing_side)
    # 腰の向きを先に決める。前と横は元のまま、進む向きへ少しひねる。
    # 後ろへ走る時は逆に、腰の背中側を進む向きへ寄せる。腰が横を向いたまま後ろへ踏むと、膝が内へ入って脚が重なる。
    var forward := Vector3(-original.basis.z.x,0.0,-original.basis.z.z).normalized()
    var toward := clampf(forward.signed_angle_to(travel,Vector3.UP)*0.45,deg_to_rad(-14.0),deg_to_rad(14.0))*weight*(1.0-backing)
    var square := clampf(forward.signed_angle_to(-travel,Vector3.UP)*NEON_BACK_SQUARE,deg_to_rad(-50.0),deg_to_rad(50.0))*backing*weight
    # 前走りと後ろ走りの境をまたぐ時に、腰を1コマで裏返さない。回す速さに上限を付ける。
    var enemy_way := -walker.global_basis.z
    var hip_goal := Vector3(enemy_way.x,0.0,enemy_way.z).normalized().signed_angle_to(forward,Vector3.UP)+toward+square
    var tuning: RefCounted = equipment_handler.get("part_tuning")
    var turn_step: float = NEON_HIP_RATE * delta * (1.0 + tuning.offset("run_turn") * 0.01)
    var tick := Engine.get_process_frames()
    var fresh := not is_finite(_neon_hip_yaw) or tick-_neon_hip_tick>1
    if fresh:
        _neon_hip_yaw=hip_goal
    _neon_hip_yaw=wrapf(_neon_hip_yaw+clampf(wrapf(hip_goal-_neon_hip_yaw,-PI,PI),-turn_step,turn_step),-PI,PI)
    _neon_hip_tick=tick
    var late := wrapf(_neon_hip_yaw-hip_goal,-PI,PI)
    var hip_turn := Basis(Vector3.UP,toward+square+late)
    hip_right=hip_turn*hip_right
    facing_side=hip_right.dot(transverse)
    var lateral := clampf(facing_side/0.5,-1.0,1.0)
    var lanes := transverse*lateral+travel*signf(hip_right.dot(travel))*sqrt(maxf(0.0,1.0-lateral*lateral))
    # 後ろ走りは靴が斜めを向くぶん横に広い。すれ違う時に重ならない幅まで離す。
    # 斜め後ろは、振る足が横へも動くので、そのぶんさらに離す。
    lanes *= lerpf(1.0,NEON_BACK_LANE+NEON_DIAGONAL_LANE*absf(sin(deg_to_rad(angle))),backing)
    var goals: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
    var feet: Array[Node3D] = [null,null]
    # R17.6 left/right support centers are at .83/.32. Put the center of
    # .23 seconds of contact at the same phase before blending directions.
    var phase := clip_time+0.288
    var outer:=NeonHighGait.blend(angle)
    var old_period:=V107Motion.Run176.cycle_length(angle)
    var new_period:=NeonRace.CYCLE
    var cadence: float=lerpf(RunSpeedPolicy.REFERENCE_SPEED/old_period,1.0/new_period,weight)*RunSpeedPolicy.cadence(run_gait_ratio)/equipment_handler.part_tuning.stride_mean()
    var fore: float=(equipment_handler.part_tuning.ratio("run","front")-equipment_handler.part_tuning.ratio("run","back"))*0.5*equipment_handler.part_tuning.STRIDE_HALF
    var ratio: float=v107.velocity.length()/maxf(0.001,RunSpeedPolicy.REFERENCE_SPEED*cadence*new_period)
    var duty: float = tuning.offset("duty")
    var span: float = tuning.offset("rear_span") * 0.01
    var rear_bend: float = tuning.offset("rear_bend")
    var front_bend: float = tuning.offset("front_bend")
    var bends := Vector2.ZERO
    var support := NeonHighGait.stance_seconds(angle) / NeonRace.CYCLE
    var contact := clampf(support * (1.0 + 0.01 * duty), 0.01, 0.49)
    var lane_mm: float = tuning.offset("width") + smoothstep(95.0, 150.0, absf(angle)) * tuning.offset("rear_width") + absf(sin(deg_to_rad(angle))) * tuning.offset("side_width")
    var reach_mm: float = tuning.offset("reach")
    var swing_mm: float = tuning.offset("arc")
    var knee_mm: float = tuning.offset("knee")
    var kick_mm: float = tuning.offset("kick")
    var clearance_mm: float = tuning.offset("clearance")
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var foot: Node3D = chain[5]
        if not is_instance_valid(foot):
            continue
        var side := 0 if foot.name == &"Foot_L" else 1
        feet[side]=foot
        var g := foot.global_transform
        g.basis=Basis(Vector3.UP,square+late)*g.basis
        var foot_phase := phase
        var foot_ratio := ratio
        var t := fposmod(phase + 0.5 * side + (contact - support) * 0.5, 1.0)
        var flight := clampf((t - contact) / (1.0 - contact), 0.0, 1.0)
        if duty != 0.0:
            foot_phase = (t * support / contact if t <= contact else lerpf(support, 1.0, flight)) - 0.5 * side
            foot_ratio *= contact / support
        var step := NeonHighGait.flight(foot_phase,side,foot_ratio,angle)
        # 斜め後ろで足がすれ違う時は、振る足を外へ回して通す
        var swing_out := maxf(0.0,absf(step.x)-0.082)*signf(step.x)*NEON_DIAGONAL_ARC*absf(sin(deg_to_rad(angle)))*backing
        var mark := global_position+lanes*step.x+lanes.normalized()*swing_out-travel*(step.z-fore)
        mark.y = floors[side]+step.y
        var free := smoothstep(0.0, 0.15, flight) * smoothstep(1.0, 0.85, flight)
        if reach_mm != 0.0 or lane_mm != 0.0 or swing_mm != 0.0:
            mark += travel * (reach_mm * 0.001) + lanes.normalized() * ((-0.001 if side == 0 else 0.001) * (lane_mm + swing_mm * free))
        if free > 0.0 and (knee_mm != 0.0 or kick_mm != 0.0 or clearance_mm != 0.0):
            var rise := lerpf(kick_mm, knee_mm, smoothstep(-0.22, 0.22, -step.z))
            mark.y = floors[side] + maxf(0.4 * step.y, step.y + 0.001 * free * (clearance_mm + rise * smoothstep(0.02, 0.12, step.y)))
        var air_edit := free * smoothstep(0.008, 0.070, mark.y - floors[side])
        if span != 0.0 and step.z > 0.0:
            mark -= travel * (step.z * span * air_edit * smoothstep(0.0, 0.15, step.z))
        bends[side] = weight * air_edit * lerpf(rear_bend, front_bend, smoothstep(-0.22, 0.22, -step.z))
        var legacy := g.origin
        legacy.y = v107.standard_stride_y(legacy.y,floors[side])
        g.origin=legacy.lerp(mark,weight)
        var saved_drop:=v107.run176.left_support_drop
        var before_plant:bool=v107.run176.planted[side]
        # The outside track has its own lower timing and must not inherit
        # the expected left-foot depression of the old crossover.
        v107.run176.left_support_drop*=1.0-outer*weight
        g.origin=v107.run176.support(side,g.origin,g.origin.y-floors[side],
            global_position,v107.velocity,delta)
        v107.run176.left_support_drop=saved_drop
        if not before_plant and v107.run176.planted[side] \
                and absf(angle)>=74.0 and absf(angle)<=110.0 \
                and neon_race_elapsed>0.20 and neon_race_elapsed<0.45:
            # START-to-RUN can reach its first lateral mark just after the
            # blend settles. If the prior flat boot already grazed the
            # floor, accept its presented XZ as the first footprint.
            var prior:=_neon_race_last_ankles[side]
            var gap:=prior.y-floors[side]
            var settle:=Vector2(g.origin.x-prior.x,g.origin.z-prior.z).length()
            if prior.is_finite() and gap>=0.001 and gap<=0.007 and settle<=0.045:
                g.origin.x=prior.x
                g.origin.z=prior.z
                v107.run176.anchors[side]=g.origin
        goals[side]=g
    if feet[0]==null or feet[1]==null:
        return false
    var desired := original
    desired.origin.x=lerpf(original.origin.x,global_position.x,weight)
    desired.origin.z=lerpf(original.origin.z,global_position.z,weight)
    desired.origin.y=lerpf(original.origin.y,NeonHighGait.hip_height(phase,angle)+walker.global_position.y,weight)
    var height_mm: float = tuning.offset("waist")
    var sway_mm: float = tuning.offset("sway")
    var sink_mm: float = tuning.offset("sink")
    if height_mm != 0.0 or sway_mm != 0.0 or sink_mm != 0.0:
        var center_phase := phase - 0.5 * support
        var landing := 1.0 - smoothstep(0.0, contact * 0.5, absf(wrapf(center_phase, -0.25, 0.25)))
        desired.origin.y += weight * 0.001 * (height_mm - sink_mm * landing)
        desired.origin += hip_right * (weight * 0.001 * sway_mm * sin(TAU * clip_time))
    # Keep the user's original waist/torso forward lean and upper pose
    # for A; only change pelvis trajectory, footsteps and stance width.
    var head: Node3D = bones[RUN_HEAD_BONE_UUID]
    var gaze := head.global_basis
    # Same authored pitch and roll. Reduce yaw sway only. The pelvis and
    # ankle lanes agree, so the leg approaches center from the hip.
    desired.basis=hip_turn*original.basis
    # 後ろ走りで腰を寄せた分は、胸と腕の構えへ伝えない。
    var torso_kept: Node3D = bones[RUN_TORSO_BONE_UUID]
    var chest_hold := Basis(Vector3.UP,toward)*torso_kept.global_basis
    var chest_goal := atan2(-chest_hold.z.x,-chest_hold.z.z)-walker.global_rotation.y
    if fresh:
        _neon_chest_yaw=chest_goal
    _neon_chest_yaw=wrapf(_neon_chest_yaw+clampf(wrapf(chest_goal-_neon_chest_yaw,-PI,PI),-turn_step,turn_step),-PI,PI)
    var chest_late := wrapf(_neon_chest_yaw-chest_goal,-PI,PI)
    chest_hold=Basis(Vector3.UP,chest_late)*chest_hold
    var axis_edit: bool = tuning.axis_change()
    if axis_edit:
        var change: Transform3D = tuning.axis_pose(enemy_way, weight)
        desired.origin += change.origin
        desired.basis = change.basis * desired.basis
        chest_hold = change.basis * chest_hold
        gaze = change.basis * gaze
    if axis_edit or outer*weight>0.005:
        # A true planted boot has first priority at the ends of the new
        # short contact rail. A free shoe may pick up instead of lowering
        # the whole body. The same rigid-link solver is used below.
        var highest:=desired.origin.y
        for chain in _leg_hinge_constraints:
            if bool(chain[6]):
                continue
            var hip:Node3D=chain[0]
            var knee:Node3D=chain[1]
            var foot:Node3D=chain[5]
            var side:=0 if foot.name==&"Foot_L" else 1
            var goal:Transform3D=goals[side]
            var planned_hip:=desired*(original.affine_inverse()*hip.global_position)
            var across:=Vector2(goal.origin.x-planned_hip.x,goal.origin.z-planned_hip.z).length_squared()
            var usable:=knee.position.length()+foot.position.length()-0.026
            var drop:=sqrt(maxf(0.0,usable*usable-across))
            var limit:=goal.origin.y+drop-(planned_hip.y-desired.origin.y)
            if goal.origin.y<=floors[side]+0.012:
                highest=minf(highest,limit if axis_edit else lerpf(desired.origin.y,limit,smoothstep(0.15,0.9,outer*weight)))
            else:
                goal.origin.y+=minf(0.045,maxf(0.0,desired.origin.y-limit))*outer*weight
                goals[side]=goal
        desired.origin.y=highest
    waist.global_transform=desired
    if backing*weight>0.0001 or absf(late)+absf(chest_late)>0.0001:
        torso_kept.global_basis=chest_hold
    _swing_neon_back(goals,enemy_way,backing*weight)
    # Retain the already solved target gaze, not a head dip or sideways aim.
    head.global_basis=gaze
    for side in 2:
        _solve_v107_standard_foot(feet[side],goals[side])
        if bends[side] != 0.0 and not v107.run176.planted[side]:
            tuning.swing_knee(feet[side], bends[side], floors[side])
    return true


## 後ろ走りの胴と腕。前へ出た足と反対の肩と腕を前へ出す。両手で持つ武器は握りを崩さないよう、胸ごとだけ動かす。
const NEON_BACK_TORSO := Vector3(8.0,3.5,2.5) # 左右の回り、横の傾き、前後の弾み（度）
const NEON_BACK_ARMS := Vector2(10.0,17.0) # 左腕、右腕の前後の振り（度）
func _swing_neon_back(goals: Array[Transform3D],ahead: Vector3,amount: float) -> void:
    if amount<0.001:
        return
    var way:=Vector3(ahead.x,0.0,ahead.z).normalized()
    var side:=way.cross(Vector3.UP).normalized()
    var apart:=goals[0].origin-goals[1].origin
    var swing:=sin(clampf(apart.dot(way)/0.62,-1.0,1.0)*PI*0.5)
    var torso: Node3D=bones[RUN_TORSO_BONE_UUID]
    # 足が開いた時に沈み、そろった時に起きる
    var dip:=absf(swing)-0.5
    torso.global_basis=Basis(Vector3.UP,deg_to_rad(NEON_BACK_TORSO.x*swing*amount))\
        *Basis(way,deg_to_rad(NEON_BACK_TORSO.y*swing*amount))\
        *Basis(side,deg_to_rad(-NEON_BACK_TORSO.z*dip*amount))*torso.global_basis
    if not equipment_handler.two_handed_blocker("weapon_l").is_empty() or not equipment_handler.two_handed_blocker("weapon_r").is_empty():
        return
    for i in 2:
        var arm: Node3D=_normal_sword_nodes.get("UpperArm_L" if i==0 else "UpperArm_R")
        if arm==null:
            continue
        var turn:=(-NEON_BACK_ARMS.x if i==0 else NEON_BACK_ARMS.y)*swing*amount
        arm.global_basis=Basis(side,deg_to_rad(turn))*arm.global_basis
        # ひじで逆へ返し、剣と盾の傾きを構えから大きく変えない
        var fore: Node3D=_normal_sword_nodes.get("Forearm_L" if i==0 else "Forearm_R")
        if fore!=null:
            fore.global_basis=Basis(side,deg_to_rad(-turn*0.75))*fore.global_basis


func _plant_narrow_neon_run(delta: float, mix: float, floor_targets: Array[float]) -> bool:
    # Work in the pelvis's own frontal plane, never the target/stick yaw.
    var waist: Node3D = bones[RUN_ROOT_BONE_UUID]
    var axis := waist.global_basis.x
    var lateral := Vector3(axis.x,0.0,axis.z).normalized()
    if lateral.length_squared() < 0.95:
        return false
    var chains: Array[Array] = [[],[]]
    var raw: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var foot: Node3D = chain[5]
        if not is_instance_valid(foot):
            continue
        var side := 0 if foot.name == &"Foot_L" else 1
        chains[side] = chain
        raw[side] = foot.global_transform
    if chains[0].is_empty() or chains[1].is_empty():
        return false
    # Don't further narrow a projected crossover or a paired touchdown.
    var between := raw[1].origin-raw[0].origin
    var stagger := absf(between.dot(Vector3.UP.cross(lateral)))
    var spacing := lerpf(0.207,0.106,smoothstep(0.14,0.37,stagger))
    var widening := maxf(0.0,between.dot(lateral)-spacing)
    var left := clampf((waist.global_position-raw[0].origin).dot(lateral)-0.039,0.0,0.072)
    var right := clampf((raw[1].origin-waist.global_position).dot(lateral)-0.039,0.0,0.072)
    # Preserve the rapid criss-cross turn before the rear-banked gait.
    var turn_angle := absf(rad_to_deg(atan2(run_direction_smoothed.x,run_direction_smoothed.y)))
    var crossover := smoothstep(126.0,135.0,turn_angle)*(1.0-smoothstep(138.0,149.0,turn_angle))
    # A side-step has overlapping boot trajectories, unlike a fore-aft
    # stride. Keep its original stance lanes and retarget height only.
    var sidestep := smoothstep(56.0,74.0,turn_angle)*(1.0-smoothstep(125.0,130.0,turn_angle))
    # Boots are 355 mm long with an exposed side rim. Preserve clearance
    # during the transfer when the installed shells can actually overlap.
    var boot_clearance := smoothstep(0.268,0.435,Vector2(between.x,between.z).length())
    var knee_l: Node3D = chains[0][1]
    var knee_r: Node3D = chains[1][1]
    var k := knee_r.global_position-knee_l.global_position
    var leg_clearance := smoothstep(0.135,0.233,Vector2(k.x,k.z).length())
    var budget := minf(1.0,widening/maxf(left+right,0.000001))*mix \
        * (1.0-0.75*crossover)*(1.0-sidestep)*minf(boot_clearance,leg_clearance)
    var moves := [left*budget,-right*budget]
    for side in 2:
        var hip: Node3D = chains[side][0]
        var foot: Node3D = chains[side][5]
        var original := raw[side].origin-hip.global_position
        # Roll the entire leg around the current shoe's longitudinal
        # direction, so the frontal edit doesn't intentionally add toe-in.
        var shoe := foot.global_basis.z
        var axis_forward := Vector3(shoe.x,0.0,shoe.z).normalized()
        if axis_forward.dot(Vector3.UP.cross(lateral)) < 0.0:
            axis_forward = -axis_forward
        if absf(axis_forward.dot(lateral)) > 0.72:
            continue # Already side-facing: leave the original support lane.
        var gain := (axis_forward.cross(original)).dot(lateral)
        if absf(gain) < 0.24:
            continue
        var tilt := clampf(float(moves[side])/gain,-0.077,0.077)
        var roll := Basis(Quaternion(axis_forward,tilt))
        hip.global_basis = roll*hip.global_basis
        var ankle := hip.global_position+roll*original
        raw[side].origin.x = ankle.x
        raw[side].origin.z = ankle.z

    # Preserve the original ankle time/height; raise the pelvis only if the
    # already-chosen support or swing target remains in the two-link reach.
    # The wide diagonal stride carries its plant further behind the
    # pelvis than a straight stride. Reserve room for that last toe-off.
    var diagonal := smoothstep(25.0,43.0,turn_angle)*(1.0-smoothstep(49.0,70.0,turn_angle))
    var allowed_rise := lerpf(0.035-0.010*diagonal,0.052,smoothstep(125.0,165.0,turn_angle))*mix
    allowed_rise *= lerpf(0.60,1.0,leg_clearance)*lerpf(1.0,lerpf(0.25,1.0,boot_clearance),sidestep)
    for side in 2:
        var goal := raw[side]
        goal.origin.y = v107.standard_stride_y(goal.origin.y,floor_targets[side])
        goal.origin = v107.run176.support(side,goal.origin,goal.origin.y-floor_targets[side],
            global_position,v107.velocity,delta)
        raw[side] = goal
        var hip: Node3D = chains[side][0]
        var knee: Node3D = chains[side][1]
        var foot: Node3D = chains[side][5]
        var d := goal.origin-hip.global_position
        var reach := knee.position.length()+foot.position.length()-0.018
        var gap := goal.origin.y-floor_targets[side]
        var previous := neon_run_previous_sole[side]
        var horizon := clampf(0.042/maxf(delta,1e-5),0.0,4.0)
        var forecast := gap if not is_finite(previous) else gap+clampf(horizon*(gap-previous),-0.067,0.0)
        neon_run_previous_sole[side] = gap
        var contact := 1.0-smoothstep(0.006,0.078,forecast)
        if contact > 0.0:
            # Look three render frames down the existing contact lane;
            # ease off before the leg gets so straight that the shoe drags.
            var future := d-v107.velocity*(0.045*contact)
            var span := maxf(Vector2(d.x,d.z).length(),Vector2(future.x,future.z).length())+0.024
            var extension := maxf(0.0,sqrt(maxf(0.0,reach*reach-span*span))+d.y)
            allowed_rise = minf(allowed_rise,lerpf(allowed_rise,extension,contact))
    var slew := 0.23 if neon_run_pelvis_rise < allowed_rise else 0.36
    neon_run_pelvis_rise = move_toward(neon_run_pelvis_rise,allowed_rise,slew*maxf(delta,0.0))
    waist.position.y += neon_run_pelvis_rise
    # Existing constrained IK: move the hip, retain a one-axis knee and an
    # un-twisted ankle. The existing sole pass levels a supported boot only.
    for side in 2:
        _solve_v107_standard_foot(chains[side][5],raw[side])
    return true



func _apply_native_r71_ankle_correction() -> void:
    # Retain the existing low-speed clearance and rear spacing correction.
    # Do not derive any ankle orientation from movement/rig heading.
    # Do not touch C's authored clip or B/D.
    if v107 == null or not _v107_run() or v107.transition != 0 or v107.turn_stage != 0 \
            or combat_paused or not run_motion_initialized or equipment_handler == null \
            or not ModularArmor.uses_standard_legs(str(equipment_handler.call("current_for", "legs"))):
        return
    var blend: float = clampf(blending_for/maxf(blend_duration,0.00001),0.0,1.0)
    # The R17.6 ankle paths already include their clearance. The legacy
    # low-speed suppressor pulls the moving shoe toward the other foot and
    # changes its vertical path. Retain it only for the V116 fallback.
    var slow: float = 0.0 if v107.run176.active else (1.0-smoothstep(1.0,4.0625,native_run_speed_smoothed))*blend*native_correction_gain
    var angle: float = absf(rad_to_deg(atan2(run_direction_smoothed.x,run_direction_smoothed.y)))
    # Rear spacing is already fitted per shoe in R17.6. Keep the
    # independent low-speed clearance correction for partial input.
    var rear: float = 0.0 if v107.run176.active else smoothstep(115.0,155.0,angle)*blend*native_correction_gain
    if slow < 0.0001 and rear < 0.0001 and _native_correction_idle():
        return
    var chain: Array[Node3D] = v107._chains(self)
    if chain.size() != 6:
        return
    # Evaluate clearance using the horizontal-sole candidate heights, not
    # the neutral swing shoe's lowered toe. The final contact solve is the
    # only place that reacts to actual sole penetration.
    var offsets: Dictionary = equipment_handler.call("get_active_flat_sole_offsets")
    var heights: Dictionary = {}
    if offsets.has("L") and offsets.has("R"):
        heights["L"] = to_local(chain[2].global_position).y+float(offsets["L"])
        heights["R"] = to_local(chain[5].global_position).y+float(offsets["R"])
    else:
        heights = equipment_handler.call("get_active_foot_heights")
    if not heights.has("L") or not heights.has("R"):
        return
    var ground: float = minf(float(heights["L"]),float(heights["R"]))
    if is_nan(ground) or is_inf(ground):
        return
    var frame: Basis = global_basis.orthonormalized()
    var waist: Node3D = bones.get(RUN_ROOT_BONE_UUID) as Node3D
    if waist == null:
        return
    var right: Vector3 = frame.x
    right.y = 0.0
    if right.length_squared() < 0.000001:
        return
    right = right.normalized()
    var goals: Array[Transform3D] = []
    for side in range(2):
        var foot: Node3D = chain[side*3+2]
        goals.append(foot.global_transform)
    # The shoe attitude is not changed here; the existing measured sole
    # gaps are the reference for the position-only clearance correction.
    for side in range(2):
        var key: String = "L" if side == 0 else "R"
        var goal: Transform3D = goals[side]
        var gap: float = maxf(0.0,float(heights[key])-ground)
        var low_gap: float = 0.009*(1.0-exp(-gap/0.009))
        var target_y: float = ground+lerpf(gap,low_gap,slow)
        goal.origin.y += clampf(target_y-float(heights[key]),-0.045,0.045)
        # Rear-only, reduce overly wide stance without crossing the feet.
        # Limit the per-pose displacement to 3 cm per side.
        var lateral: float = (goal.origin-waist.global_position).dot(right)
        var rail: float = -0.165 if side == 0 else 0.165
        if lateral*rail > 0.0 and absf(lateral) > absf(rail):
            goal.origin += right*clampf(rail-lateral,-0.03,0.03)*rear
        goals[side] = goal
    for side in range(2):
        _solve_native_correction(side,chain[side*3+2],goals[side])
    # The existing native hinge projection and attachment correction follow.

# R51 lateral support/recovery timing on the real C skeleton. Preserve the
# native upper body, hip joints, authored forward/back clips and root position.
func _apply_native_r51_bird_lateral() -> void:
    if _bird_r71_selected() or v107 == null or equipment_handler == null or current_clip not in RUN_CLIPS \
            or not run_motion_initialized or heavy_slide_run_enabled or combat_paused \
            or combat_playback or step_playback or jump_playback or damage_playback \
            or guard_playback or training_ko_active \
            or str(equipment_handler.call("current_for","legs")) != "C" \
            or bird_bone_ids.size() != 6:
        return
    var heading_local: Vector2 = run_direction_smoothed.normalized()
    var lateral: float = smoothstep(0.62,0.98,absf(heading_local.x))
    var weight: float = lateral*smoothstep(0.0,0.55,native_run_speed_smoothed) \
        *clampf(blending_for/maxf(blend_duration,0.00001),0.0,1.0)*native_correction_gain
    if weight < 0.0001 and _native_correction_idle():
        return
    var direction: Vector3 = global_basis*Vector3(heading_local.x,0.0,-heading_local.y)
    direction.y = 0.0
    if direction.length_squared() < 0.000001:
        return
    direction = direction.normalized()
    var chain: Array[Node3D] = []
    for uid in bird_bone_ids:
        var joint: Node3D = bones.get(uid) as Node3D
        if not is_instance_valid(joint):
            return
        chain.append(joint)
    var heights: Dictionary = equipment_handler.call("get_active_foot_heights")
    if not heights.has("L") or not heights.has("R"):
        return
    var ground: float = minf(float(heights["L"]),float(heights["R"]))
    if is_nan(ground) or is_inf(ground):
        return
    var cycle: float = maxf(float(animations[current_clip].get("length",1.0)),0.001)
    var phase: float = fposmod(clip_time,cycle)/cycle
    var stance: float = 0.205
    var travel: float = clampf(0.49*RunSpeedPolicy.stride(run_gait_ratio),0.33,0.54)
    var half: float = fposmod(phase*2.0,1.0)
    var flight: float = pow(sin(PI*(half-0.41)/0.59),2.0) if half > 0.41 else 0.0
    for side in range(2):
        var hip: Node3D = chain[side*3]
        var foot: Node3D = chain[side*3+2]
        var goal: Transform3D = foot.global_transform
        var p: float = fposmod(phase+0.5*side,1.0)
        var role: float = (-1.0 if side == 0 else 1.0)*signf(heading_local.x)
        var front: float = 0.23+0.15*role
        var rear: float = front-travel
        var reach: float
        var lift: float
        if p < stance:
            reach = lerpf(front,rear,smoothstep(0.0,1.0,p/stance))
            lift = 0.002
        else:
            var u: float = (p-stance)/(1.0-stance)
            reach = lerpf(rear,front,smoothstep(0.0,1.0,u))
            lift = 0.002+0.253*pow(maxf(0.0,sin(PI*u)),2.0)
        lift = maxf(lift,0.175*flight)
        var key: String = "L" if side == 0 else "R"
        var gap: float = maxf(0.0,float(heights[key])-ground)
        var along: float = (goal.origin-hip.global_position).dot(direction)
        # Bounded delta, not a replacement ankle transform: keep C's
        # actual equipment geometry and knee branch. Native hinge follows.
        goal.origin += direction*clampf(reach-along,-0.10,0.10)*weight
        goal.origin.y += clampf(lift-gap,-0.08,0.08)*weight
        _solve_native_correction(side,foot,goal)

# R46: use the equipment's current forward speed, not the portal's
# absolute preview speed. Apply only to bird C's ordinary locomotion.
func v107_move_velocity(wanted: Vector3, maximum: float, delta: float, boost_pose: bool) -> Vector3:
    _lift_part_tuning()
    _ensure_bird_r71()
    if v107 != null and equipment_handler != null and not boost_pose \
            and not heavy_slide_run_enabled and str(equipment_handler.call("current_for","legs")) == "C" \
            and not combat_playback and not step_playback and not jump_playback \
            and not damage_playback and not guard_playback and not training_ko_active \
            and wanted.length_squared() > 0.0001:
        var wearer: Node3D = get_parent() as Node3D
        if wearer != null:
            var local_move: Vector3 = wearer.global_basis.orthonormalized().inverse() * wanted
            var angle: float = atan2(local_move.x,-local_move.z)
            if bird_r71 != null:
                bird_r71_max = maxf(0.001,maximum)
                wanted *= float(bird_r71.call("direction_factor",angle))
            else:
                wanted *= 1.0-0.15*pow(sin(angle),4.0)
    if _bird_dynamic_allowed() and not boost_pose:
        v107.cancel()
        bird_r71_max = maxf(0.001,maximum)
        bird_transitions.sample_ratio = bird_r71_ratio
        var travel: Vector3 = wanted if wanted.length_squared() > 0.0001 else bird_transitions.velocity
        var local_travel: Vector3 = global_basis.orthonormalized().inverse()*travel
        var travel_angle: float = atan2(local_travel.x,-local_travel.z)
        if bird_transitions.transition != 1:
            bird_transitions.action_rate = float(bird_r71.call("phase_rate",travel_angle,bird_r71_max*float(bird_r71.call("direction_factor",travel_angle)),1.0))
        bird_transitions.prepare_transition(self,wanted,current_clip in RUN_CLIPS,current_clip == WAIT_CLIP,maximum,delta)
        return bird_transitions.motion_velocity(wanted,maximum,delta)
    if not _v107_allowed() or boost_pose:
        cancel_v107_locomotion()
        return wanted
    if bird_transitions != null and bird_transitions.initialized:
        bird_transitions.cancel()
    # Select before choosing the lead foot. Reach planning, playback and
    # the exact START endpoint must read the very same equipped bank.
    v107.run176.select_legs(str(equipment_handler.call("current_for", "legs")),
        EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y - v107_floor_y)
    # The greatsword ready stance skips the ankle policy, but the RUN it starts
    # uses it. Plan that START like any other, or its last frame changes the
    # foot height rule while a foot is still in the air.
    _planning_locomotion = true
    _planning_ready_stance = _heavy_ready_known()
    var was_starting: bool = v107.transition == 1
    v107.prepare_transition(self, wanted, current_clip in RUN_CLIPS, current_clip == WAIT_CLIP, maximum, delta)
    if v107.has_standard_start_contact() and not was_starting:
        _land_start_lead()
        _begin_first_stride()
    _planning_ready_stance = false
    _planning_locomotion = false
    return v107.motion_velocity(wanted, maximum, delta)

func v107_visual_forward(fallback: Vector3) -> Vector3:
    if _bird_dynamic_allowed() and bird_transitions.initialized:
        return Basis(Vector3.UP,bird_transitions.heading)*Vector3.FORWARD
    if _v107_allowed() and v107.initialized:
        return Basis(Vector3.UP, v107.heading) * Vector3.FORWARD
    return fallback

func cancel_v107_locomotion() -> void:
    if v107 != null:
        if v107.initialized:
            lock_head_yaw_ready = false
        v107.cancel()
    if bird_transitions != null:
        bird_transitions.cancel()
    bird_dynamic_written = false
    rotation.y = 0.0

func set_moving(moving: bool, boosting: bool = false,
        local_direction: Vector2 = Vector2(0.0, 1.0),
        boost_input_active: bool = false) -> void:
    if not loading_ok or combat_playback or step_playback or jump_playback or damage_playback or guard_playback:
        return
    _choose_run_edge()
    _ensure_bird_r71()
    # A purely visual recovery never locks movement or any other action.
    if (current_clip in COMBO_RECOVERY.CLIPS or current_clip in KatanaNoto.CLIPS or current_clip in HEAVY_RETURNS) and not moving:
        locomotion_mode = "idle"
        return
    if _bird_dynamic_allowed() and not boosting:
        if bird_transitions.turn_stage != 0:
            moving = false
        elif bird_transitions.transition != 0:
            moving = true
    if _v107_allowed() and not boosting and (v107.transition != 0 or (
            _standard_ankle_contact_enabled() and v107.requested and current_clip in RUN_CLIPS)):
        # STOP remains visually active after physical velocity reaches zero.
        # A resumed input selects START; all combat/boost paths still override.
        # A held reversal can cross zero speed for exactly one physics
        # tick. Do not enter WAIT and reset the sampled phase on that tick.
        moving = true
    # Boosting includes the old 0.50s visual grace. Actual BOOST is passed
    # separately so reusing its pose for heavy SLIDE never enables BOOST FX.
    var sliding: bool = (moving and heavy_slide_run_enabled
        and not boost_input_active and not boosting)
    var use_boost_pose: bool = boosting or sliding
    if not moving:
        locomotion_mode = "idle"
    elif boost_input_active:
        locomotion_mode = "boost"
    elif sliding:
        locomotion_mode = "slide"
    elif boosting:
        locomotion_mode = "boost_grace"
    else:
        locomotion_mode = "run"
    if moving and use_boost_pose:
        _set_boost_motion_direction(local_direction)
    elif moving:
        _set_run_motion_direction(local_direction)
    var wanted: String = WAIT_CLIP
    if moving:
        wanted = BOOST_CLIP if use_boost_pose else RUN_CLIP
    # v162: BOOST pose stays for 0.50s (main.gd), then BOOST -> RUN uses
    # a distinct 0.20s blend. BOOST entry and BOOST -> WAIT keep 0.08s;
    # RUN <-> WAIT remains 0.16s. Heavy SLIDE uses the same static 4-way pose.
    var fade_seconds: float = BLEND_SECONDS
    if current_clip == BOOST_CLIP and wanted == RUN_CLIP:
        fade_seconds = BOOST_TO_RUN_BLEND_SECONDS
    elif wanted == BOOST_CLIP or current_clip == BOOST_CLIP:
        fade_seconds = BOOST_STATE_BLEND_SECONDS
    # One shot only when transitioning from WAIT to ordinary RUN.
    # Do not trigger for BOOST, SLIDE, movement-direction reversals or
    # an action/step resuming into RUN.
    if wait_to_run_landing_active:
        if wanted == RUN_CLIP:
            return
        wait_to_run_landing_active = false
    if current_clip == WAIT_CLIP and wanted == RUN_CLIP and not _v107_allowed() \
            and not _bird_r71_selected() \
            and not jump_playback and not combat_playback and not step_playback:
        wait_to_run_landing_elapsed = 0.0
        _switch_clip(JUMP_CLIP, 0.0)  # ENTRY: no interpolation
        wait_to_run_landing_active = true
        clip_time = JUMP_AIR_CLIP_END  # only the authored landing section
        blending_for = 1.0  # zero-duration ENTRY must weight authored pose 100%
        _apply_animation(0.0)
        equipment_handler.call("snap_grounded_sole_to_floor", true)
        return
    var was_boost_clip: bool = current_clip == BOOST_CLIP
    _switch_clip(wanted, fade_seconds)
    # Both SLIDE and BOOST use the same clip, bypassing _switch_clip's fade.
    # For a new clip, the existing WAIT/RUN crossfade already fades the pose.
    if wanted == BOOST_CLIP:
        _set_slide_blend_target(1.0 if sliding else 0.0, not was_boost_clip)
    else:
        _set_slide_blend_target(0.0, true)

func _vespa_standard_stance() -> bool:
    return not _vespa_upper.is_empty() and ModularArmor.uses_standard_legs(
        get_equipment_selection("legs"))


func _vespa_idle_offset(uid: String) -> Vector3:
    if uid == RUN_ROOT_BONE_UUID:
        return Vector3.UP * (VespaPose.WAIST_HEIGHT - (bind_positions[uid] as Vector3).y)
    return Vector3.ZERO


# Solve the greatsword's ready legs once per leg set, exactly as WAIT draws
# them, then put the live joints back. Called while the source pose is active.
func _cache_heavy_ready() -> void:
    var legs := get_equipment_selection("legs")
    if _heavy_ready_fits(legs) or not ModularArmor.uses_standard_legs(legs):
        return
    var waist: Node3D = bones.get(RUN_ROOT_BONE_UUID)
    var chains: Array = _leg_hinge_constraints.filter(func(chain: Array) -> bool:
        return not bool(chain[6]) and is_instance_valid(chain[5]))
    if waist == null or chains.size() != 2:
        return
    var joints: Array[Node3D] = [waist]
    for chain in chains:
        joints.append_array([chain[0], chain[1], chain[5]])
    var live: Array[Transform3D] = []
    for joint in joints:
        live.append(joint.transform)
    var clip := current_clip
    var planning := _planning_locomotion
    var root_y := position.y
    current_clip = WAIT_CLIP
    _planning_locomotion = false
    heavy_sword.sample(0.0)
    var ids: Dictionary = {}
    for uid in bones:
        var joint: Node3D = bones[uid]
        if joint in joints:
            ids[uid] = joint
            joint.quaternion = heavy_sword.rotation(heavy_sword.columns[uid])
            joint.position = (bind_positions[uid] as Vector3) + (heavy_sword.waist() if joint == waist else Vector3.ZERO)
    if legs == ModularArmor.S04:
        _fit_s04_stride(1.0)
    _enforce_leg_hinge_constraints()
    var soles: Dictionary = equipment_handler.call("get_active_foot_heights", true)
    var low := minf(float(soles.get("L", INF)), float(soles.get("R", INF)))
    var ready := {"legs": legs, "stance": heavy_sword, "blades": heavy_sword == claws and HandRules.is_arm_blade(claws.worn), "root_y": EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y - low, "pose": {}, "boots": {}}
    for uid in ids:
        var joint: Node3D = ids[uid]
        ready.pose[uid] = {"rotation": joint.quaternion,
            "position": joint.position - (bind_positions[uid] as Vector3), "scale": Vector3.ONE}
    var to_rig := global_transform.affine_inverse()
    for chain in chains:
        var boot: Node3D = chain[5]
        ready.boots["L" if boot.name == &"Foot_L" else "R"] = (to_rig * boot.global_transform).basis.orthonormalized()
    for i in joints.size():
        joints[i].transform = live[i]
    current_clip = clip
    _planning_locomotion = planning
    position.y = root_y
    if is_finite(low):
        _heavy_ready = ready


# The ready legs belong to one leg set and one kind of two-handed weapon.
func _heavy_ready_fits(legs: String) -> bool:
    return str(_heavy_ready.get("legs", "")) == legs and _heavy_ready.get("stance") == heavy_sword \
        and bool(_heavy_ready.get("blades")) == (heavy_sword == claws and HandRules.is_arm_blade(claws.worn))

func _heavy_ready_known() -> bool:
    return _heavy_equipped() and _v107_allowed() and _heavy_ready_fits(get_equipment_selection("legs"))


# A boot turns to a new attitude only while its own step carries it. Before
# that it keeps the attitude it was planted with.
func _plan_heavy_boots() -> void:
    _heavy_boot_leave = Vector2.ZERO
    _heavy_boot_arrive = Vector2.ZERO
    if not _heavy_ready_known():
        return
    if v107.transition == 0:
        # No planned step here: the ankle eases out with the pose blend.
        _heavy_boot_from.clear()
        if blending_for < blend_duration:
            var left := 1.0 - smoothstep(0.0, 1.0, blending_for / blend_duration)
            _heavy_boot_leave = Vector2(left, left)
        return
    if v107.action_feet.size() != 2:
        return
    var t: float = v107.transition_time
    if t < _heavy_boot_clock:
        _heavy_boot_hold = [null, null]
        _heavy_boot_turn = [null, null]
    _heavy_boot_clock = t
    var lead: int = v107.action_lead
    _heavy_boot_from.assign([v107.action_feet[0].basis.orthonormalized(), v107.action_feet[1].basis.orthonormalized()])
    if v107.transition == 1:
        for i in 2:
            var begin: float = V107Motion.START_LEAD_BEGIN if i == lead else V107Motion.START_TOE_OFF
            _heavy_boot_leave[i] = 1.0 - v107._s5((t - begin) / (0.13 if i == lead else 0.20))
        return
    var turned := global_transform.basis.orthonormalized()
    _heavy_boot_to.assign([turned * (_heavy_ready.boots.L as Basis), turned * (_heavy_ready.boots.R as Basis)])
    for i in 2:
        var first: float = 0.0 if i == lead else V107Motion.BRAKE_OTHER_BEGIN
        _heavy_boot_leave[i] = 1.0 - v107._s5((t - first) / 0.10)
        # The braking foot steps ahead first and reaches its stance second.
        var begin: float = V107Motion.BRAKE_OTHER_PLANT if i == lead else 0.09
        var finish: float = V107Motion.BRAKE_RETURN_END if i == lead else V107Motion.BRAKE_OTHER_PLANT
        _heavy_boot_arrive[i] = v107._s5((t - begin) / (finish - begin))


# A boot on the ground is held in place. Once its step lets go, body and boot
# can face opposite ways, so the ankle eases out against its own shin.
func _present_heavy_boot(foot: Node3D, index: int) -> void:
    var uid: String = HEAVY_FOOT_IDS[index]
    var leave := _heavy_boot_leave[index]
    var arrive := _heavy_boot_arrive[index]
    if leave > 0.0001:
        if _heavy_boot_from.size() != 2:
            if prior_rotations.has(uid):
                foot.quaternion = foot.quaternion.slerp(prior_rotations[uid], leave)
        else:
            var level := foot.quaternion
            if leave > 0.9999 or _heavy_boot_hold[index] == null:
                foot.global_basis = _heavy_boot_from[index]
                _heavy_boot_hold[index] = foot.quaternion
            foot.quaternion = level.slerp(_heavy_boot_hold[index], leave)
    if arrive > 0.0001 and _heavy_boot_to.size() == 2:
        # Turn towards the landing attitude, always the same way round.
        var now := foot.global_basis.orthonormalized()
        var turn := (_heavy_boot_to[index].get_rotation_quaternion() * now.get_rotation_quaternion().inverse()).normalized()
        var before: Variant = _heavy_boot_turn[index]
        if (before == null and turn.w < 0.0) or (before != null and turn.dot(before) < 0.0):
            turn = -turn
        _heavy_boot_turn[index] = turn
        var axis := Vector3(turn.x, turn.y, turn.z)
        if axis.length_squared() > 0.00000001:
            foot.global_basis = Basis(axis.normalized(), 2.0 * acos(clampf(turn.w, -1.0, 1.0)) * arrive) * now


# S13 has no toe joint. ORG bends its long toe on the floor. Where the ball of the foot or the heel
# still dips, tip the shoe back towards level, only as far as its real sole
# dips. Pure function of the finished pose.
const LONG_BOOTS := {"FIN": 0.32, "ORG": 0.32, "S13": 0.40, "GAI": 0.37, "KAM": 0.374, "BEN": 0.416, "BAN": 0.351, "MAK": 0.382}
func _clear_long_boots() -> void:
    var reach := float(LONG_BOOTS.get(get_equipment_selection("legs"), 0.0))
    if reach <= 0.0:
        return
    var floor_y: float = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
    for attempt in 5:
        var heights: Dictionary = equipment_handler.call("get_active_foot_heights")
        var dipped := false
        for side: String in ["L", "R"]:
            var foot := get_node_or_null("Waist/Thigh_%s/LowerLeg_%s/Foot_%s" % [side, side, side]) as Node3D
            if foot == null:
                continue
            var depth := floor_y - global_position.y - float(heights.get(side, INF))
            var up := foot.global_basis.y.normalized()
            var tilt := up.angle_to(Vector3.UP)
            if depth > 0.001 and tilt > 0.002:
                foot.global_basis = Basis(up.cross(Vector3.UP).normalized(), minf(tilt, depth / reach)) * foot.global_basis
                dipped = true
        if not dipped:
            return


# Tip a boot back towards level, only as far as its real sole dips.
func _clear_heavy_boots(feet: Dictionary, heights: Dictionary, floor_y: float) -> Dictionary:
    if _heavy_boot_leave == Vector2.ZERO and _heavy_boot_arrive == Vector2.ZERO:
        return heights
    for attempt in 5:
        var dipped := false
        for side: String in ["L", "R"]:
            var foot: Node3D = feet[side]
            var depth: float = floor_y - global_position.y - float(heights.get(side, INF))
            var up := foot.global_basis.y.normalized()
            var tilt := up.angle_to(Vector3.UP)
            if depth > 0.002 and tilt > 0.002:
                var axis := up.cross(Vector3.UP).normalized()
                foot.global_basis = Basis(axis, minf(tilt, depth / 0.26)) * foot.global_basis
                dipped = true
        if not dipped:
            break
        heights = equipment_handler.call("get_active_foot_heights")
    return heights


# Turning on the spot: the planted boot keeps its attitude, the stepping one
# turns with its step. The planner's own slerp falls back to no rotation at all
# when a basis has drifted from unit length, so use clean ones and hand them back.
func _heavy_turn_boot(side: int) -> Basis:
    var pose: Transform3D = v107.current_feet[side]
    pose.basis = pose.basis.orthonormalized()
    if side == v107.swing and v107.foot_start.size() == 2 and v107.foot_goal.size() == 2:
        var u := clampf((v107.timer - 0.025) / maxf(v107.duration, 0.001), 0.0, 1.0)
        pose.basis = (v107.foot_start[side] as Transform3D).basis.orthonormalized().slerp(
            (v107.foot_goal[side] as Transform3D).basis.orthonormalized(), v107._ease((u - 0.08) / 0.62))
    v107.current_feet[side] = pose
    return pose.basis


# Reversing sideways asks the hips for almost half a turn. The shortest way
# then changed sides between two frames, or took them round the back while the
# torso unwound round the front and spun the chest. Always pass the front.
func _blend_run_cut(from: Quaternion, to: Quaternion, weight: float) -> Quaternion:
    var turn_from := _leg_axis_twist(from, Vector3.UP)
    var turn_to := _leg_axis_twist(to, Vector3.UP)
    var yaw := lerpf(wrapf(2.0 * atan2(turn_from.y, turn_from.w), -PI, PI),
        wrapf(2.0 * atan2(turn_to.y, turn_to.w), -PI, PI), weight)
    var lean := (turn_from.inverse() * from).normalized().slerp((turn_to.inverse() * to).normalized(), weight)
    return (Quaternion(Vector3.UP, yaw) * lean).normalized()


# START picks the gait phase with the longest reach. Sideways that maximum is
# flat, and for the right foot it fell 24 cm above the ground: the step rose to
# the apex, hung there and dropped. Follow the same stride on to its landing.
func _land_start_lead() -> void:
    var local: Vector3 = global_basis.orthonormalized().inverse() * v107.action_direction
    var angle := atan2(local.x, -local.z)
    var low := INF
    for i in V107Motion.Bank.PHASES:
        low = minf(low, v107._foot_local(self, v107.action_lead, angle, float(i) / V107Motion.Bank.PHASES, false).origin.y)
    for i in 8:
        var height: float = v107._foot_local(self, v107.action_lead, angle, v107.action_match, false).origin.y - low
        if height <= START_LAND_HEIGHT:
            return
        v107.action_match = fposmod(v107.action_match + 1.0 / 32.0, 1.0)


func _stride_height(side: int, angle: float, phase: float) -> float:
    return v107._foot_local(self, side, angle, phase, false).origin.y


# The other foot starts well behind the body. Handing it the steady stride at
# once lifted it to full height on the spot and left it hanging there until the
# gait came round. Give it one stride of its own, from its print to its landing.
func _begin_first_stride() -> void:
    _first_stride.clear()
    var side: int = 1 - v107.action_lead
    var local: Vector3 = global_basis.orthonormalized().inverse() * v107.action_direction
    var angle := atan2(local.x, -local.z)
    var low := INF
    for i in V107Motion.Run176.PHASES:
        low = minf(low, _stride_height(side, angle, float(i) / V107Motion.Run176.PHASES))
    var phase: float = v107.action_match
    var lifted := false
    for i in V107Motion.Run176.PHASES:
        var up := _stride_height(side, angle, phase) - low > START_LAND_HEIGHT
        # Going back and sideways the foot also dips once in mid-swing, on its
        # way through. It has landed where it stays down.
        if lifted and not up and range(1, 4).all(func(k): return _stride_height(side, angle,
                fposmod(phase + float(k) / V107Motion.Run176.PHASES, 1.0)) - low <= START_LAND_HEIGHT):
            _first_stride = {"side": side, "land": phase, "from": v107.action_feet[side].origin,
                "heading": v107.action_direction, "clock": 0.0, "left": INF}
            return
        lifted = lifted or up
        phase = fposmod(phase + 1.0 / V107Motion.Run176.PHASES, 1.0)


func _present_first_stride(delta: float) -> void:
    if _first_stride.is_empty():
        return
    var floors := _standard_brake_ankle_y()
    var speed: Vector3 = v107.velocity
    if current_clip not in RUN_CLIPS or v107.transition == 2 or floors.size() != 2 \
            or (speed.length_squared() > 0.01 and speed.normalized().dot(_first_stride.heading) < cos(deg_to_rad(RUN_DIRECT_CUT_DEGREES))):
        _first_stride.clear()
        return
    _first_stride.clock += maxf(delta, 0.0)
    var pace: float = equipment_handler.part_tuning.ratio("start", "time") * V107Motion.START_PACE
    var elapsed: float = _first_stride.clock - V107Motion.START_TOE_OFF*pace
    # START rolls its phase in from before the chosen sample.
    var ahead: float = maxf(0.0, V107Motion.START_SECONDS*pace - float(_first_stride.clock))
    var phase: float = v107.action_match if ahead > 0.0 else clip_time
    var left: float = ahead + fposmod(float(_first_stride.land) - phase, 1.0) \
        / (RUN_ANIMATION_SPEED * maxf(1.0, RunSpeedPolicy.cadence(RunSpeedPolicy.ratio_for(speed.length())))) * equipment_handler.part_tuning.stride_mean()
    if left > float(_first_stride.left) + 0.1:
        _first_stride.clear() # Landed; the steady run owns the foot again.
        return
    _first_stride.left = left
    if elapsed <= 0.0:
        return
    var side: int = _first_stride.side
    var foot: Node3D = _normal_sword_nodes.get("Foot_L" if side == 0 else "Foot_R")
    if not is_instance_valid(foot):
        return
    var u := elapsed / (elapsed + left)
    var heading: Vector3 = speed.normalized() if speed.length_squared() > 0.01 else _first_stride.heading
    var local: Vector3 = global_basis.orthonormalized().inverse() * heading
    var landing: Vector3 = global_transform * (v107._foot_local(self, side, atan2(local.x, -local.z), _first_stride.land, false) as Transform3D).origin
    var reach := (landing - global_position).dot(heading)
    landing += speed * left
    landing.y = floors[side]
    var step: Vector3 = (_first_stride.from as Vector3).lerp(landing, v107._s5(u))
    # The body is still on its way there. A foot held out ahead of it runs out
    # of leg, and NEON's waist gives way to it: go no further than the landing.
    var over := (step - global_position).dot(heading) - reach + FIRST_STRIDE_REACH_SOFT
    if over > 0.0:
        step -= heading * (over - FIRST_STRIDE_REACH_SOFT * tanh(over / FIRST_STRIDE_REACH_SOFT))
    var arc := sin(PI * u)
    step.y += FIRST_STRIDE_LIFT * arc * arc
    # NEON's own rails land elsewhere than the planner's stride: close that gap
    # on the way down, not in the last frame.
    var goal := foot.global_transform
    var gait := goal.origin
    goal.origin = step.lerp(gait, smoothstep(FIRST_STRIDE_JOIN, 1.0, u))
    goal.origin.y = lerpf(step.y, gait.y, smoothstep(0.93, 1.0, u))
    _solve_v107_standard_foot(foot, goal)


# RUN caps and plants its ankles from the first frame on. Coming from a swing
# the boots can be far outside that, so ease into it with the pose blend.
func _join_heavy_ankles() -> void:
    if not _heavy_ankle_join or v107.transition != 0 or blending_for >= blend_duration or _heavy_ankle_raw.size() != 2:
        _heavy_ankle_join = _heavy_ankle_join and v107.transition == 0 and blending_for < blend_duration
        return
    var mix := smoothstep(0.0, 1.0, blending_for / blend_duration)
    var floors := _standard_brake_ankle_y()
    for side in 2:
        var foot: Node3D = _normal_sword_nodes.get("Foot_L" if side == 0 else "Foot_R")
        var goal := foot.global_transform
        goal.origin = (global_transform * _heavy_ankle_raw[side]).lerp(goal.origin, mix)
        if floors.size() == 2:
            goal.origin.y = maxf(goal.origin.y, floors[side])
        for chain in _leg_hinge_constraints:
            if chain[5] == foot:
                var thigh: Node3D = chain[0]
                var swing: Quaternion = (chain[2] as Quaternion).inverse() * thigh.quaternion
                _fit_hinge_ankle_goal(chain, goal, (swing * _leg_axis_twist(swing, chain[4]).inverse()).normalized(),
                    _leg_axis_twist((chain[3] as Quaternion).inverse() * (chain[1] as Node3D).quaternion, Vector3.RIGHT))


func _blade_roll(pose: Basis) -> float:
    var level := Basis.looking_at(-pose.z, Vector3.UP)
    return atan2(pose.x.dot(level.y), pose.x.dot(level.x))


func _begin_heavy_carry() -> void:
    _heavy_carry_from = get_parent_node_3d().global_transform.affine_inverse() * heavy_sword.sword.global_transform
    _heavy_mount_from = heavy_sword.sword.transform
    _heavy_carry_clock = 0.0
    _heavy_carry_roll = 0.0


# Blending each arm joint on its own swung the blade once round the body and
# through the floor. Steer the blade itself along the short way to the carry
# and let both arms follow it.
func _present_heavy_carry(delta: float) -> void:
    var to_world := get_parent_node_3d().global_transform
    var blade: Node3D = heavy_sword.sword
    heavy_sword.mount(get_equipment_selection("arms"))
    for id in heavy_sword.arm_columns:
        var joint: Node3D = bones[id]
        joint.quaternion = heavy_sword.rotation(heavy_sword.arm_columns[id])
        joint.position = bind_positions[id]
    heavy_sword.fit_grasp(1.0)
    var raw := to_world.affine_inverse() * blade.global_transform
    var started := _heavy_carry_clock == 0.0
    _heavy_carry_clock += maxf(delta, 0.0)
    if _heavy_carry_clock >= HEAVY_CARRY_SECONDS:
        _heavy_carry_clock = -1.0
        return
    # The torso is still unwinding from the swing. Head for the carry it will
    # settle in, or the short way round changes sides halfway.
    var u := _heavy_carry_clock / HEAVY_CARRY_SECONDS
    var heading := atan2(run_direction_smoothed.x, run_direction_smoothed.y)
    var settled := transform.basis
    for uid in [RUN_ROOT_BONE_UUID, RUN_TORSO_BONE_UUID, RUN_CHEST_BONE_UUID]:
        settled = settled * Basis(v107.sample(uid, heading, clip_time)["rotation"] as Quaternion)
    var chest: Node3D = (heavy_sword.joints.Shoulder_R as Node3D).get_parent_node_3d()
    var from_chest := (to_world.affine_inverse() * chest.global_transform).orthonormalized()
    var held := from_chest.affine_inverse() * raw
    var end := Transform3D(settled * held.basis, from_chest.origin + settled * held.origin)
    end = end.interpolate_with(raw, smoothstep(0.5, 1.0, u))
    # Leaves with some speed, like the swing it comes from, and settles to none.
    var mix := u * (0.8 + u * (1.4 - 1.2 * u))
    var way := _heavy_carry_from.interpolate_with(end, mix)
    var a := atan2(_heavy_carry_from.basis.z.x, _heavy_carry_from.basis.z.z)
    var b := atan2(end.basis.z.x, end.basis.z.z)
    if started:
        # +Z is behind the actor. A low blade may not take the short way there:
        # it would pass through the hips. The recoveries go round the front too.
        var turn := wrapf(b - a, -PI, PI)
        var crosses := a * (a + turn) < 0.0 and absf(a + turn) < PI and absf(turn) > deg_to_rad(60.0)
        # Close to half a turn the short way can change sides on its own, so a
        # wide turn keeps the side it starts on.
        if absf(_heavy_carry_from.basis.z.y) < 0.5 and (crosses or absf(turn) > deg_to_rad(110.0)):
            _heavy_carry_way = -signf(turn) if crosses else signf(turn)
        else:
            _heavy_carry_way = 0.0
    if _heavy_carry_way != 0.0:
        var turn := fposmod(b - a, TAU) if _heavy_carry_way > 0.0 else fposmod(b - a, TAU) - TAU
        var yaw := a + turn * mix
        var rise := lerpf(_heavy_carry_from.basis.z.y, end.basis.z.y, mix)
        var flat := sqrt(maxf(0.0, 1.0 - rise * rise))
        var axis := Vector3(sin(yaw) * flat, rise, cos(yaw) * flat)
        var roll := _blade_roll(_heavy_carry_from.basis)
        _heavy_carry_roll += wrapf(_blade_roll(end.basis) - roll - _heavy_carry_roll, -PI, PI)
        roll += _heavy_carry_roll * mix
        way.basis = Basis.looking_at(-axis, Vector3.UP) * Basis(Vector3.BACK, roll)
        way.origin += Vector3(0.0, 0.10, -0.30) * sin(PI * mix)
    var goal := to_world * way
    for id in heavy_sword.arm_columns:
        if prior_rotations.has(id):
            var joint: Node3D = bones[id]
            joint.quaternion = (prior_rotations[id] as Quaternion).slerp(joint.quaternion, mix)
    blade.position = _heavy_mount_from.origin.lerp(blade.position, mix)
    var hand: Node3D = heavy_sword.joints.Hand_R
    heavy_sword._reach("R", chest.to_local(goal.origin - hand.global_basis * blade.position), 1.0)
    for i in 2:
        blade.global_basis = goal.basis
        heavy_sword.fit_grasp(1.0)
    blade.global_basis = goal.basis


func _sample_step_clip_pose(clip_name: String, uid: String, elapsed: float) -> Dictionary:
    if _planning_ready_stance and clip_name == WAIT_CLIP and heavy_sword.columns.has(uid):
        if (_heavy_ready.pose as Dictionary).has(uid):
            return _heavy_ready.pose[uid]
        return {"rotation": heavy_sword.rotation(heavy_sword.columns[uid]),
            "position": heavy_sword.shoulder_offset(bones[uid]), "scale": Vector3.ONE}
    if clip_name == WAIT_CLIP and not _vespa_upper.is_empty():
        if _vespa_upper.has(uid):
            return {"rotation": _vespa_upper[uid], "position": Vector3.ZERO, "scale": Vector3.ONE}
        if _vespa_stance.has(uid) and _vespa_standard_stance():
            return {"rotation": _vespa_stance[uid], "position": _vespa_idle_offset(uid), "scale": Vector3.ONE}
    var sample_t: float = minf(maxf(0.0, elapsed), float(animations[clip_name]["length"]))
    var tracks: Dictionary = animations[clip_name]["tracks"]
    var joint: Dictionary = tracks.get(uid, {})
    var rotations: Array = joint.get("rotation", [])
    var positions: Array = joint.get("position", [])
    var scales: Array = joint.get("scale", [])
    return {
        "rotation": _rotation_at(rotations, sample_t) if not rotations.is_empty() else bind_rotations[uid],
        "position": _value_at(positions, sample_t) * UNIT,
        "scale": _value_at(scales, sample_t) if not scales.is_empty() else Vector3.ONE
    }

func _blended_directional_step_pose(uid: String, t: float) -> Dictionary:
    # Cardinal keys are exact. Any diagonal smoothly interpolates between
    # lateral STEP_L/R and authored forward Frontstep or backward Backstep.
    var direction: Vector2 = directional_step_vector
    var fore_aft: Dictionary = _sample_step_clip_pose(STEP_FORWARD_CLIP, uid, 0.0) if direction.y < 0.0 else (
        _sample_step_clip_pose(STEP_BACK_CLIP, uid, 0.0))
    var side_clip: String = STEP_RIGHT_CLIP if direction.x >= 0.0 else STEP_LEFT_CLIP
    var lateral: Dictionary = _sample_step_clip_pose(side_clip, uid, t)
    var alpha: float = atan2(absf(direction.x), absf(direction.y)) / (PI * 0.5)
    # Ease the angular weight to zero slope at the four authored
    # cardinals so pose transitions stay continuous across quadrants.
    alpha = alpha * alpha * (3.0 - 2.0 * alpha)
    return {
        "rotation": (fore_aft["rotation"] as Quaternion).slerp(lateral["rotation"], alpha).normalized(),
        "position": (fore_aft["position"] as Vector3).lerp(lateral["position"], alpha),
        "scale": (fore_aft["scale"] as Vector3).lerp(lateral["scale"], alpha)
    }

# Preserve the user-authored lateral twist of Step_R (9.2.2). Previous
# locomotion yaw cancellation rotated the entire rightward pose back to
# enemy-front, making it look like Frontstep. Weight its yaw retention by
# the SAME eased angular interpolation used for the STEP pose, so diagonal
# transitions stay continuous while front/left/back keep boss-facing yaw.
func _step_right_authored_yaw_weight() -> float:
    if (not step_playback or not directional_step_active
            or directional_step_vector.x <= 0.0):
        return 0.0
    var direction: Vector2 = directional_step_vector
    var angle: float = atan2(absf(direction.x), absf(direction.y)) / (PI * 0.5)
    return angle * angle * (3.0 - 2.0 * angle)


func start_omni_step(direction: Vector2) -> void:
    if not loading_ok or damage_playback or guard_playback or direction.length_squared() < 0.000001:
        return
    # Use the authored Step_R timeline as the interpolation clock; its
    # animation is not imposed on left/back/forward at weight zero.
    # Full-pose crossfade captures the exact displayed frame for entry.
    directional_step_vector = direction.normalized()
    directional_step_active = true
    step_playback = true
    if current_clip == STEP_RIGHT_CLIP:
        # _switch_clip would otherwise ignore a repeated rightward step.
        current_clip = WAIT_CLIP
    _switch_clip(STEP_RIGHT_CLIP, 0.12)

# SERA always turns to track the currently locked boss during STEP.
# Rebase the four authored clip weights against that changing LOCAL
# heading without restarting the step or snapping between four clips.
func update_omni_step_direction(direction: Vector2, delta: float) -> void:
    if not step_playback or not directional_step_active or direction.length_squared() < 0.000001:
        return
    var blend: float = 1.0 - exp(-maxf(delta, 0.0) / 0.08)
    directional_step_vector = directional_step_vector.slerp(
        direction.normalized(), blend).normalized()

# The user-authored Kick clips may be published to the runtime source later.
# Resolve actual available clip names, never fabricate a visual clip.
# A clip dictionary may exist but have NO keyframes on an installed bone.
# Such a clip cannot produce the user's authored kick, despite its name.
func _usable_side_kick_clip(name: String) -> bool:
    if not animations.has(name):
        return false
    var clip: Dictionary = animations[name]
    if float(clip.get("length", 0.0)) <= 0.01:
        return false
    var clip_tracks: Dictionary = clip.get("tracks", {})
    for raw_uid in clip_tracks.keys():
        if not bones.has(str(raw_uid)):
            continue
        var channels: Dictionary = clip_tracks[raw_uid]
        for channel in ["rotation", "position", "scale"]:
            if not (channels.get(channel, []) as Array).is_empty():
                return true
    return false


# This dedicated two-clip payload is a separate NEW res:// GDScript file.
# In contrast to the ~550KB historical whole-model embed, its small payload
# cannot be silently shadowed by old source/sera_data files. Preserve the
# 22-bone authored frames; where bone UUIDs differ, map by UNIQUE bone name.
# Do NOT guess at ambiguous bone names or transform any mesh/model Pivot.
func _restore_dedicated_side_kicks() -> void:
    if dedicated_side_kick_attempted:
        return
    dedicated_side_kick_attempted = true
    if _usable_side_kick_clip("Kick_l") and _usable_side_kick_clip("Kick_r"):
        dedicated_side_kick_status = "ALREADY READY"
        return
    var pack: Dictionary = KICK_PACK.get_data()
    if str(pack.get("format", "")) != "SERA_KICK_PACK_v1":
        dedicated_side_kick_status = "PACK PARSE ERROR"
        push_warning("SERA Kick: dedicated GDScript pack could not be decoded")
        return
    var group_names: Dictionary = {}
    for group_variant in pack.get("groups", []):
        if not (group_variant is Dictionary):
            continue
        var group: Dictionary = group_variant
        group_names[str(group.get("uuid", ""))] = str(group.get("name", ""))
    # A duplicate runtime name must NEVER map arbitrary animation joints.
    var runtime_names: Dictionary = {}
    for uid_variant in bones.keys():
        var uid: String = str(uid_variant)
        var pivot: Node3D = bones[uid]
        var bone_name: String = str(pivot.name)
        if runtime_names.has(bone_name):
            runtime_names[bone_name] = ""
        else:
            runtime_names[bone_name] = uid
    var clips_recovered: int = 0
    var best_bones: int = 0
    for clip_variant in pack.get("animations", []):
        if not (clip_variant is Dictionary):
            continue
        var raw_clip: Dictionary = clip_variant
        var clip_name: String = str(raw_clip.get("name", ""))
        if clip_name not in ["Kick_l", "Kick_r"] or _usable_side_kick_clip(clip_name):
            continue
        var animators: Dictionary = raw_clip.get("animators", {})
        var compatible: Dictionary = {}
        var animated_bones: int = 0
        for src_uid_variant in animators.keys():
            var src_uid: String = str(src_uid_variant)
            var destination_uid: String = src_uid
            if not bones.has(destination_uid):
                var bone_name: String = str(group_names.get(src_uid, ""))
                destination_uid = str(runtime_names.get(bone_name, ""))
            if destination_uid.is_empty() or not bones.has(destination_uid):
                continue
            var animator: Dictionary = animators[src_uid_variant]
            compatible[destination_uid] = animator
            if not (animator.get("keyframes", []) as Array).is_empty():
                animated_bones += 1
        best_bones = maxi(best_bones, animated_bones)
        # Both authored kicks animate >=16 unique joints. Reject a bogus
        # remap onto a single generic pivot or incomplete custom skeleton.
        if animated_bones < 8:
            continue
        var remapped_clip: Dictionary = raw_clip.duplicate(true)
        remapped_clip["animators"] = compatible
        _build_animations({"animations": [remapped_clip]})
        if _usable_side_kick_clip(clip_name):
            clips_recovered += 1
    if _usable_side_kick_clip("Kick_l") and _usable_side_kick_clip("Kick_r"):
        dedicated_side_kick_status = "READY"
        print("SERA Kick: both authored side kicks loaded from dedicated v272 data, repaired=",
            clips_recovered)
    else:
        dedicated_side_kick_status = "BONES %d/%d" % [best_bones, bones.size()]
        push_warning("SERA Kick: dedicated clip has insufficient matching rig bones: "
            + dedicated_side_kick_status)


# Integrated model data is an independent fallback from SOURCE_PATH.
# Android Godot may load an older res:// JSON with no Kick_l / Kick_r;
# earlier versions never consulted EMBEDDED if that file existed.
# Never replace a valid runtime clip or modify the authored keyframes.
func _restore_embedded_side_kicks() -> void:
    if embedded_side_kick_restore_attempted:
        return
    embedded_side_kick_restore_attempted = true
    if _usable_side_kick_clip("Kick_l") and _usable_side_kick_clip("Kick_r"):
        return
    var parsed: Variant = JSON.parse_string(EMBEDDED.get_json())
    if not (parsed is Dictionary):
        push_warning("SERA Kick: embedded runtime JSON cannot be parsed")
        return
    var needed: Array = []
    for candidate in parsed.get("animations", []):
        if not (candidate is Dictionary):
            continue
        var name: String = str(candidate.get("name", ""))
        if name not in ["Kick_l", "Kick_r"] or _usable_side_kick_clip(name):
            continue
        needed.append(candidate)
    if not needed.is_empty():
        _build_animations({"animations": needed})
    embedded_side_kick_restored = (
        _usable_side_kick_clip("Kick_l") and _usable_side_kick_clip("Kick_r"))
    if embedded_side_kick_restored:
        print("SERA Kick: restored authored Kick_l / Kick_r from embedded model data")
    else:
        push_warning("SERA Kick: embedded recovery failed; check bone UUIDs and exported assets")


func get_side_kick_diagnostic(side: int) -> String:
    if side != 1 and side != -1:
        return "BAD SIDE %d" % side
    var side_name: String = "R" if side == 1 else "L"
    if not loading_ok:
        return side_name + " RIG NOT READY"
    var canonical: String = "Kick_r" if side == 1 else "Kick_l"
    # The status recorded at startup does not prove lookup/playability NOW.
    # Show an independent live keyframe check, not 'ALREADY READY' history.
    if _usable_side_kick_clip(canonical):
        var chosen: String = _side_kick_clip_for(side)
        return side_name + (" LOOKUP FAIL" if chosen.is_empty() else " READY")
    return side_name + " " + dedicated_side_kick_status


# The two authored clips have FIXED names in the same primary animation
# dictionary as Melee3 and Bash. Use direct key lookup, exactly like those
# working actions. The old typed Array[String] = [...] if ... else [...] may
# fail at runtime in Godot even when static source checks pass.
func _side_kick_clip_for(side: int) -> String:
    if side != -1 and side != 1:
        return ""
    var canonical: String = "Kick_r" if side == 1 else "Kick_l"
    if _usable_side_kick_clip(canonical):
        return canonical
    # Compatibility for legacy custom clip names; a plain untyped array is
    # deliberate here (no ternary assignment to Array[String]).
    var alternate_names: Array = []
    if side == 1:
        alternate_names = ["Kick_R", "Kick_Right", "RightKick", "KickRight", "KickR", "右蹴り", "右キック"]
    else:
        alternate_names = ["Kick_L", "Kick_Left", "LeftKick", "KickLeft", "KickL", "左蹴り", "左キック"]
    for alias_name in alternate_names:
        if _usable_side_kick_clip(str(alias_name)):
            return str(alias_name)
    for raw_name in animations.keys():
        var candidate: String = str(raw_name)
        var lower: String = candidate.to_lower()
        if not (lower.contains("kick") or lower.contains("キック") or lower.contains("蹴")):
            continue
        if not _usable_side_kick_clip(candidate):
            continue
        if side == 1 and (lower.ends_with("_r") or lower.ends_with("right")
                or lower.ends_with("kickr") or lower.contains("右")):
            return candidate
        if side == -1 and (lower.ends_with("_l") or lower.ends_with("left")
                or lower.ends_with("kickl") or lower.contains("左")):
            return candidate
    return ""


func has_side_kick(side: int) -> bool:
    if not loading_ok or (side != 1 and side != -1):
        return false
    # Repair the missing-clip path even if an Android file changed after
    # _ready(). This is attempted only once per rig instance.
    if _side_kick_clip_for(side).is_empty():
        _restore_dedicated_side_kicks()
        if _side_kick_clip_for(side).is_empty():
            _restore_embedded_side_kicks()
    return not _side_kick_clip_for(side).is_empty()


func start_side_kick(side: int, movement_duration: float) -> bool:
    if not loading_ok or damage_playback or guard_playback:
        return false
    if not has_side_kick(side):
        return false
    # The availability check may have recovered the clip. Resolve its
    # actual name AFTER that check, otherwise a stale empty name is used.
    var chosen: String = _side_kick_clip_for(side)
    if chosen.is_empty():
        return false
    # Keep the authored kick's full timing mapped onto the normal STEP travel.
    side_kick_clip_name = chosen
    side_kick_playback_scale = maxf(0.001, float(animations[chosen]["length"])) / maxf(movement_duration, 0.01)
    step_playback = true
    directional_step_active = false
    _switch_clip(chosen, 0.10)
    clip_time = 0.0
    return true


func start_side_step(side: int) -> void:
    if not loading_ok or damage_playback or guard_playback or (side != 1 and side != -1):
        return
    step_playback = true
    directional_step_active = false
    _switch_clip(STEP_RIGHT_CLIP if side > 0 else STEP_LEFT_CLIP, 0.12)

func start_back_step() -> void:
    # The authored Backstep clip is a single-key pose (time 0).
    # Travel is handled collision-safely by main.gd, never by root motion.
    if not loading_ok or damage_playback or guard_playback:
        return
    step_playback = true
    directional_step_active = false
    _switch_clip(STEP_BACK_CLIP, 0.12)

func finish_side_step(resume_moving: bool, airborne_fall: bool = false) -> void:
    if not step_playback:
        return
    step_playback = false
    directional_step_active = false
    side_kick_clip_name = ""
    side_kick_playback_scale = 1.0
    if airborne_fall:
        resume_jump_fall()
    else:
        _switch_clip(RUN_CLIP if resume_moving else WAIT_CLIP, 0.16)

# The user-authored Kick_b will be used automatically once its actual
# Blockbench keyframes are integrated. Current GitHub source lacks Kick_b,
# so play the genuine Jump pose while the main controller supplies the
# physical backward arc and a procedural full somersault. No fabricated
# Kick_b keyframes are inserted into the source model.
func has_back_somersault_clip() -> bool:
    return _usable_side_kick_clip(BACK_SOMERSAULT_CLIP)


func start_back_somersault() -> bool:
    if not loading_ok or damage_playback or guard_playback or jump_playback or step_playback:
        return false
    somersault_authored = has_back_somersault_clip()
    somersault_final_pose_sampled = false
    landing_pose_active = false
    # BACK_KICK_TRACK previously used start_melee_approach(), which sets
    # combat_playback=true. Entering Kick_b did not clear that flag:
    # finish_jump then returned to WAIT/RUN but set_moving was blocked
    # forever by the stale combat flag. Explicitly hand animation ownership
    # from the melee tracker to the airborne authored somersault.
    combat_playback = false
    combat_paused = false
    freeze_attack_pose = false
    attack_windup_active = false
    jump_playback = true
    _switch_clip(BACK_SOMERSAULT_CLIP if somersault_authored else JUMP_CLIP, 0.055)
    clip_time = 0.0
    return true


func back_somersault_uses_authored_clip() -> bool:
    return somersault_authored


# True only AFTER the terminal authored pose passed through _apply_animation.
func back_somersault_final_pose_sampled() -> bool:
    return somersault_authored and somersault_final_pose_sampled


func set_back_somersault_progress(progress: float) -> void:
    if not jump_playback:
        return
    var fraction: float = clampf(progress, 0.0, 1.0)
    if somersault_authored and current_clip == BACK_SOMERSAULT_CLIP:
        var duration: float = float(animations[BACK_SOMERSAULT_CLIP]["length"])
        # Reach the exact terminal time; never end a frame early.
        clip_time = minf(duration * fraction, duration)
    elif current_clip == JUMP_CLIP:
        set_jump_progress(fraction)


func start_jump() -> void:
    if not loading_ok or damage_playback or guard_playback or jump_playback:
        return
    wait_to_run_landing_active = false
    landing_pose_active = false
    jump_playback = true
    _switch_clip(JUMP_CLIP, 0.055)

func set_jump_progress(progress: float) -> void:
    # The source is now 0.5s, but 0..0.375s is the unchanged airborne clip.
    # Never reach the new 0.5s landing pose before actual floor contact.
    if not jump_playback or current_clip != JUMP_CLIP:
        return
    clip_time = JUMP_AIR_CLIP_END * clampf(progress, 0.0, 1.0)

func start_landing(from_back_somersault: bool = false) -> void:
    if not loading_ok or damage_playback:
        return
    wait_to_run_landing_active = false
    somersault_authored = false
    somersault_final_pose_sampled = false
    landing_pose_active = true
    jump_playback = true
    # Blend the completed Kick_b into the original 0.20s landing, without
    # modifying how ordinary Jump lands.
    _switch_clip(JUMP_CLIP, 0.055 if from_back_somersault else 0.0)
    clip_time = JUMP_AIR_CLIP_END

func set_landing_progress(progress: float) -> void:
    if not jump_playback or damage_playback or current_clip != JUMP_CLIP:
        return
    clip_time = lerpf(JUMP_AIR_CLIP_END, JUMP_LANDING_CLIP_END, clampf(progress, 0.0, 1.0))

func resume_jump_fall() -> void:
    # Re-enter just the authored descending keys, never the takeoff pose.
    if not loading_ok or damage_playback:
        return
    landing_pose_active = false
    jump_playback = true
    _switch_clip(JUMP_CLIP, HAMMER_FALL_BLEND if _hammer_equipped() else 0.075)
    set_jump_progress(JUMP_FALL_CLIP_START)

func land_during_attack() -> void:
    # Release flight ownership without switching away from the follow-through.
    if current_clip == KATANA_SECOND_CLIP or _hammer_equipped():
        jump_playback = false
        landing_pose_active = false

func finish_jump(resume_moving: bool, boosting: bool = false) -> void:
    if not jump_playback:
        return
    jump_playback = false
    landing_pose_active = false
    somersault_authored = false
    somersault_final_pose_sampled = false
    # Be robust if BACK_KICK_TRACK entered via melee tracking, including
    # interrupted or missed kicks. No stale combat state may suppress
    # set_moving() after the 0.2-second landing animation.
    combat_playback = false
    combat_paused = false
    freeze_attack_pose = false
    attack_windup_active = false
    _switch_clip((BOOST_CLIP if boosting else RUN_CLIP) if resume_moving else WAIT_CLIP, 0.11)

func set_combat_paused(paused: bool) -> void:
    combat_paused = paused

func get_clip_time() -> float:
    return clip_time

func get_blade_world_segment(authored: bool = false) -> PackedVector3Array:
    if not loading_ok:
        return PackedVector3Array()
    if _heavy_equipped():
        if authored and combat_playback and _wr05_authored_hit_segment.size() == 2:
            return _wr05_authored_hit_segment
        return heavy_sword.segment()
    if equipment_handler != null and HandRules.is_katana(str(equipment_handler.call("current_for", "weapon_r"))):
        if katana_drawn_bone == null:
            return PackedVector3Array()
        # Authored mesh vertices, corrected for the original element origin.
        var start: Vector3 = katana_drawn_bone.to_global(Vector3(0.2, 0.2, -3.2) * UNIT)
        var end: Vector3 = katana_drawn_bone.to_global(Vector3(0.2, 0.2, -24.4) * UNIT)
        return PackedVector3Array([start, end])
    if equipment_handler != null and get_equipment_selection("weapon_r") in ModularArmor.LANCES:
        return lance_motion.segment(_normal_sword_nodes["Hand_R"])
    if sword_bone == null:
        return PackedVector3Array()
    if _rapier_equipped():
        return rapier_motion.segment(sword_bone)
    # Derived from the original Blockbench 'Blade' mesh vertices:
    # core blade Y=3..5, Z=-8..8 in sword bone local units; not guessed screen points.
    var base: Vector3 = sword_bone.to_global(Vector3(0, 4.0 * UNIT, 7.5 * UNIT))
    var tip: Vector3 = sword_bone.to_global(Vector3(0, 4.0 * UNIT, -7.5 * UNIT))
    return PackedVector3Array([base, tip])

const VespaPunch = preload("res://scripts/sera_vespa_punch.gd")
const VespaPlants = preload("res://scripts/sera_vespa_plants.gd")
var _vespa_legs_bank: Dictionary = {}
var _vespa_leg_type := 0
var _vespa_rows := PackedByteArray()
var _vespa_glide := PackedByteArray()
var _vespa_brake := PackedByteArray()
var _vespa_shift_weight := 0.0
var _vespa_brake_weight := 0.0

# Four frames to lean in. On actual stop, compress for two, release over four.
func set_vespa_slide(active: bool, delta: float) -> void:
    if active:
        _vespa_shift_weight = move_toward(_vespa_shift_weight, 1.0, delta * 15.0)
        _vespa_brake_weight = move_toward(_vespa_brake_weight, 0.0, delta * 30.0)
    elif _vespa_shift_weight > 0.0:
        if _vespa_brake_weight < 1.0:
            _vespa_brake_weight = move_toward(_vespa_brake_weight, 1.0, delta * 30.0)
        else:
            _vespa_shift_weight = move_toward(_vespa_shift_weight, 0.0, delta * 15.0)
            if _vespa_shift_weight == 0.0:
                _vespa_brake_weight = 0.0

var _vespa_base_y := 0.0
var _vespa_columns: Dictionary = {}

func _select_vespa_plant() -> void:
    var legs := get_equipment_selection("legs")
    var modular := ModularArmor.is_modular(legs)
    var bird := legs == "C"
    _vespa_leg_type = 0 if modular else (2 if bird else 1)
    # Use the existing equipment bind cache once. No live mesh, ray or foot query.
    var soles: Dictionary = equipment_handler.get("bind_sole_heights")
    var ankle_bind_y := 0.23426551 if modular else 0.26
    _vespa_base_y = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y + ankle_bind_y - 0.234 - float(soles.get(legs, 0.0))
    _vespa_columns.clear()
    var names := ["Thigh_L", "LowerLeg_L", "Foot_L", "Thigh_R", "LowerLeg_R", "Foot_R"]
    for uid in bones:
        var joint := String((bones[uid] as Node3D).name)
        if joint == "Waist":
            _vespa_columns[uid] = 1
        elif joint.begins_with("Bird_") == bird:
            var index := names.find(joint.trim_prefix("Bird_"))
            if index >= 0:
                _vespa_columns[uid] = index + 2

func start_vespa_motion(name_key: String, from_rush: bool = false) -> bool:
    if not loading_ok or damage_playback or guard_playback or _vespa_upper.is_empty():
        return false
    if not VespaPunch.install(animations, bones) or not animations.has(name_key):
        return false
    combat_playback = true
    combat_paused = false
    freeze_attack_pose = false
    if name_key == VespaPunch.RUSH or (name_key == VespaPunch.CLIPS[0] and not from_rush):
        _select_vespa_plant()
    var stage := 0 if name_key == VespaPunch.RUSH else VespaPunch.CLIPS.find(name_key)
    var bank_key := stage * 3 + _vespa_leg_type
    if not _vespa_legs_bank.has(bank_key):
        _vespa_legs_bank[bank_key] = Marshalls.base64_to_raw(VespaPlants.DATA[bank_key])
    _vespa_rows = _vespa_legs_bank[bank_key]
    var shift_key := bank_key * 2
    var cache_key := VespaPlants.DATA.size() + shift_key
    if not _vespa_legs_bank.has(cache_key):
        _vespa_legs_bank[cache_key] = Marshalls.base64_to_raw(VespaPlants.SHIFT[shift_key])
        _vespa_legs_bank[cache_key + 1] = Marshalls.base64_to_raw(VespaPlants.SHIFT[shift_key + 1])
    _vespa_glide = _vespa_legs_bank[cache_key]
    _vespa_brake = _vespa_legs_bank[cache_key + 1]
    if not from_rush:
        _vespa_shift_weight = 0.0
        _vespa_brake_weight = 0.0
    var lead := minf(clip_time, float(VespaPunch.PULL_END_FRAME) / 60.0)
    _switch_clip(name_key, 0.065 if from_rush else 0.085)
    if from_rush:
        clip_time = lead
    return current_clip == name_key

func vespa_knuckle(left: bool, hand_center: bool = false) -> Vector3:
    var joint := "Hand_L" if left else "Hand_R"
    for uid in _vespa_upper:
        var hand := bones[uid] as Node3D
        if hand.name == joint:
            if hand_center:
                return hand.global_position
            return hand.to_global(Vector3(-0.11 if left else 0.11, 0, 0))
    return Vector3.INF

func start_melee_approach(katana_equipped: bool = false) -> void:
    if not loading_ok or damage_playback or guard_playback:
        return
    combat_playback = true
    combat_paused = false
    freeze_attack_pose = false
    if katana_equipped and animations.has(KATANA_CLIP):
        # Start from the CURRENT rendered pose, crossfade over 0.2 seconds
        # to Melee_katana's exact time-zero keys, and do not advance its
        # playback during the approach. The blade stays in its sheath.
        _switch_clip(KATANA_CLIP, KATANA_APPROACH_BLEND_SECONDS)
        clip_time = 0.0
        freeze_attack_pose = true
        return
    _switch_clip(MELEE_APPROACH_CLIP, HAMMER_APPROACH_BLEND if _hammer_equipped() else 0.045)

func melee_approach_last_key_reached() -> bool:
    if loading_ok and current_clip == KATANA_CLIP and freeze_attack_pose:
        # Blend completion starts the movement phase, not the strike.
        return blending_for >= KATANA_APPROACH_BLEND_SECONDS
    return (loading_ok and current_clip == MELEE_APPROACH_CLIP
        and clip_time >= float(animations[MELEE_APPROACH_CLIP]["last_key_time"]))

func hold_melee_approach_last_pose() -> void:
    if not loading_ok:
        return
    if current_clip == KATANA_CLIP and freeze_attack_pose:
        # Holding frame 0 during DASH allows start_strike() to unfreeze the
        # SAME clip with no reset/pop when contact distance is reached.
        clip_time = 0.0
        _apply_animation(0.0)
        return
    if current_clip != MELEE_APPROACH_CLIP:
        return
    # Exactly the last authored key, not the nominal clip duration (0.5s).
    clip_time = float(animations[MELEE_APPROACH_CLIP]["last_key_time"])
    freeze_attack_pose = true
    _apply_animation(0.0)

func start_attack_windup(clip_name: String, windup_end: float) -> void:
    # Bash, Melee2 and Melee3 each use their own Blockbench windup key.
    if not loading_ok or damage_playback or guard_playback:
        return
    if clip_name != BASH_CLIP and clip_name != STRIKE_2_CLIP and clip_name != STRIKE_3_CLIP and clip_name != KATANA_CLIP and clip_name != KATANA_SECOND_CLIP:
        return
    combat_paused = false
    freeze_attack_pose = false
    combat_playback = true
    _switch_clip(clip_name, 0.065)
    attack_windup_clip = clip_name
    attack_windup_end = minf(maxf(windup_end, 0.01),
        float(animations[clip_name]["last_key_time"]))
    attack_windup_phase = 0.0
    attack_windup_active = true
    clip_time = 0.0

func release_attack_windup() -> void:
    if not attack_windup_active or current_clip != attack_windup_clip:
        return
    # On entering reach, stop ONLY the ping-pong loop. Never jump to the
    # windup's final keyframe: that skipped the authored preparatory motion
    # whenever the enemy was already close or approached mid-loop.
    # Retain the exact currently rendered clip_time and advance the same
    # animation normally through its remaining windup and contact frames.
    # The combat state/target chase ends at the exact same time as v182.
    attack_windup_active = false

func start_strike(clip_name: String = STRIKE_CLIP) -> void:
    if not loading_ok or damage_playback or guard_playback:
        return
    if clip_name in HEAVY_CLIPS:
        if _heavy_equipped() or katana_noto.leads(): # 納刀の途中からも、次の技をすぐ出せる
            freeze_attack_pose = false
            combat_paused = false
            combat_playback = true
            # Capture and refit the undistributed joints; split them once below.
            _lift_part_tuning()
            equipment_handler.split_joints.restore()
            equipment_handler.split_joints.hold = true
            # Adjacent stages share the exact same boundary pose.
            if heavy_sword != greatsword:
                _wr05_bridge_clip = ""
                _wr05_first_direct_link = false
                var join_time := 0.04 if current_clip in HEAVY_CLIPS else 0.07
                if claw_arms == twin_arms and current_clip.begins_with(TwinArms.STRIKE_HEAD):
                    # 前の動きからそのままつながる時は短く、別の姿勢から入る時や遅れて入力した時は長くまぜる
                    var late := clip_time - float(twin_arms.clip_info(current_clip).cancel) / TwinArms.FPS
                    var joined: bool = current_clip.trim_prefix(TwinArms.STRIKE_HEAD) in twin_arms.clip_info(clip_name).from
                    # 技の途中から出る派生は、構えが離れているので長くまぜる
                    var early: bool = late < -0.02 and twin_arms.clip_info(clip_name).has("derive")
                    join_time = clampf(late, 0.04, 0.12) if joined and not early else 0.10
                _switch_clip(clip_name, join_time)
            else:
                var join := current_clip == WAIT_CLIP or current_clip in HeavySword.RETURNS or current_clip in RUN_CLIPS
                if clip_time <= 0.000001 and (
                        (clip_name == HeavySword.CLIPS[1] and current_clip == HeavySword.RETURNS[0])
                        or (clip_name == HeavySword.CLIPS[2] and current_clip == HeavySword.RETURNS[1])):
                    join = false # Native shared boundary, before the return poses diverge.
                _wr05_first_direct_link = not join and clip_name == HeavySword.CLIPS[1] and current_clip in [HeavySword.CLIPS[0], HeavySword.RETURNS[0]]
                _wr05_authored_hit_segment.clear()
                _wr05_unfitted_gap = -1.0
                _wr05_bridge_clip = clip_name if join else ""
                _wr05_bridge_seconds = WR05_JOIN_DURATION
                # 歩いた後に2段目と3段目を続ける時も、体を大きく回して構えるので、長くまぜる
                _wr05_bridge_late_return = join and (clip_name != HeavySword.CLIPS[0] or (current_clip in HeavySword.RETURNS and clip_time > 0.018))
                _wr05_pickup = join and clip_name == HeavySword.CLIPS[0] and current_clip == HeavySword.RETURNS[2] and clip_time < HeavySword.PICKUP_LATE
                if _wr05_pickup:
                    heavy_sword.begin_pickup()
                _wr05_f1_release_mechanics = {}
                if join and current_clip == HeavySword.RETURNS[1] and clip_name == HeavySword.CLIPS[2] \
                        and _wr05_ready_key().begins_with("C/C/"):
                    _wr05_f1_release_mechanics = equipment_handler.call("sample_wr05_native_f1_pose")
                    _wr05_f1_preceding_mechanics = _wr05_f1_release_mechanics
                if join:
                    _wr05_bridge_source = get_parent_node_3d().global_transform.affine_inverse() * heavy_sword.sword.global_transform
                    _wr05_bridge_root_y = position.y
                    var soles: Dictionary = equipment_handler.call("get_active_foot_heights")
                    _wr05_bridge_source_sole = minf(float(soles.get("L",0.0)),float(soles.get("R",0.0))) + global_position.y
                    _wr05_bridge_source_t = -1.0
                    _wr05_bridge_joints.clear()
                    _wr05_bridge_turns.clear()
                    for pivot: Node3D in bones.values():
                        _wr05_bridge_joints[pivot] = pivot.transform
                    # The swing faces the foe at once. Turn the body there with the
                    # bridge instead of dropping the displayed heading in one frame.
                    var root_joint: Node3D = bones[RUN_ROOT_BONE_UUID]
                    _wr05_bridge_joints[root_joint] = Transform3D(Basis(Vector3.UP, rotation.y), Vector3.ZERO) * root_joint.transform
                _switch_clip(clip_name, 0.0 if join or current_clip in HeavySword.CLIPS or current_clip in HeavySword.RETURNS else 0.07)
            _apply_animation(0.0)
            if _wr05_first_direct_link:
                _present_wr05_fitted_blade()
            equipment_handler.part_tuning.apply(0.0)
            equipment_handler.split_joints.hold = false
            equipment_handler.split_joints.apply()
        return
    if clip_name != STRIKE_CLIP and clip_name != STRIKE_2_CLIP and clip_name != STRIKE_3_CLIP and clip_name != KATANA_CLIP and clip_name != KATANA_SECOND_CLIP:
        return
    freeze_attack_pose = false
    combat_paused = false
    combat_playback = true
    # Follow-up swings interrupt recovery through the existing pose blend.
    _switch_clip(clip_name, 0.065)

# Evaluate the authored frame once; align the outgoing visible sword with
# the new clip's first observed pose, then decay that ONE translation and
# orientation error. Do not choose a shortest-angle branch anew every tick.
func _wr05_present_input_bridge(delta: float) -> void:
    if _wr05_pickup:
        _wr05_present_pickup()
        return
    var native_f1_target: Dictionary = {}
    if not _wr05_f1_release_mechanics.is_empty():
        native_f1_target = equipment_handler.call("sample_wr05_native_f1_pose")
    var xf := get_parent_node_3d().global_transform
    var raw := xf.affine_inverse() * heavy_sword.sword.global_transform
    if _wr05_bridge_source_t < 0.0:
        _wr05_bridge_source_t = clip_time
        _wr05_bridge_anchor = raw
    var correction_q := (_wr05_bridge_source.basis.get_rotation_quaternion() * _wr05_bridge_anchor.basis.get_rotation_quaternion().inverse()).normalized()
    if _wr05_bridge_late_return and _wr05_bridge_seconds == WR05_JOIN_DURATION:
        # Only a real tap from a settled portion of the passive return can
        # be this far from the next authored pickup. Use more of that
        # pickup for presentation, without moving the attack/contact clock.
        var difference := 2.0*acos(clampf(absf(correction_q.w),0.0,1.0))
        var joining := HeavySword.CLIPS.find(current_clip)
        var start_contact := HeavySword.Timing.time_for_frame(joining,float(HeavySword.HIT[joining])-3.0,heavy_sword.playback_fps)
        var limit: float = minf([0.260,0.302,0.292][joining],maxf(WR05_JOIN_DURATION,start_contact-0.01))
        _wr05_bridge_seconds = lerpf(WR05_JOIN_DURATION,limit,smoothstep(0.42,2.05,difference))
    var ph := clampf(clip_time/_wr05_bridge_seconds,0.0,1.0)
    var f := smoothstep(0.0,1.0,ph)
    if _wr05_bridge_seconds > WR05_JOIN_DURATION + 0.00001:
        const RAMP := 0.19
        const SPEED := 1.0/(1.0-RAMP)
        f = (ph-0.5*RAMP)*SPEED
        if ph < RAMP:
            f = ph*ph*SPEED/(2.0*RAMP)
        elif ph > 1.0-RAMP:
            f = 1.0-(1.0-ph)*(1.0-ph)*SPEED/(2.0*RAMP)
    var wanted_q := Quaternion.IDENTITY.slerp(correction_q,1.0-f)*raw.basis.get_rotation_quaternion()
    var wanted_p := raw.origin + (_wr05_bridge_source.origin - _wr05_bridge_anchor.origin)*(1.0-f)
    var s0: Dictionary = equipment_handler.call("get_active_foot_heights")
    var to_sole := minf(float(s0.get("L",0.0)),float(s0.get("R",0.0))) + global_position.y
    for pivot: Node3D in _wr05_bridge_joints:
        var old: Transform3D = _wr05_bridge_joints[pivot]
        _wr05_turn_joint(pivot,old,f)
    if _v107_leg_bridge():
        _enforce_leg_hinge_constraints()
    position.y = lerpf(_wr05_bridge_root_y,position.y,f)
    var s1: Dictionary = equipment_handler.call("get_active_foot_heights")
    var live_sole := minf(float(s1.get("L",0.0)),float(s1.get("R",0.0))) + global_position.y
    position.y += lerpf(_wr05_bridge_source_sole,to_sole,f) - live_sole
    if native_f1_target.is_empty():
        heavy_sword.fit_transition(xf*Transform3D(Basis(wanted_q),wanted_p))
        if get_equipment_selection("arms") == "C":
            _refit_f1_hands()
    else:
        heavy_sword.sword.global_basis = xf.basis*Basis(wanted_q)
        _wr05_f1_finalize(_wr05_f1_release_mechanics,native_f1_target,f,delta,false)

# 3段目からすぐ1段目へ。腰が先に回り出し、胸、腕が続く
func _wr05_present_pickup() -> void:
    heavy_sword.aim_pickup()
    var ph := clampf(clip_time/HeavySword.PICKUP_SECONDS,0.0,1.0)
    var f := smoothstep(0.0,1.0,ph)
    var lead := smoothstep(0.0,1.0,clampf(ph*1.18,0.0,1.0))
    var to_sole := _wr05_sole()
    var waist: Node3D = bones[RUN_ROOT_BONE_UUID]
    for pivot: Node3D in _wr05_bridge_joints:
        var old: Transform3D = _wr05_bridge_joints[pivot]
        _wr05_turn_joint(pivot,old,lead if pivot == waist else f)
    if _v107_leg_bridge():
        _enforce_leg_hinge_constraints()
    position.y = lerpf(_wr05_bridge_root_y,position.y,f)
    position.y += lerpf(_wr05_bridge_source_sole,to_sole,f)-_wr05_sole()
    heavy_sword.present_pickup(f)
    if get_equipment_selection("arms") == "C":
        _refit_f1_hands()

func _wr05_sole() -> float:
    var heights: Dictionary = equipment_handler.call("get_active_foot_heights")
    return minf(float(heights.get("L",0.0)),float(heights.get("R",0.0))) + global_position.y

# 目標は振りかぶりで回り続ける。毎コマ近い方へ回すと、差が180度を越えた所で回る側が入れ替わり、体が1コマで裏返る。
# 最初に近い方を選び、その後は前のコマの続きの側を回る
func _wr05_turn_joint(pivot: Node3D, old: Transform3D, amount: float) -> void:
    var from := old.basis.get_rotation_quaternion()
    var to := pivot.transform.basis.get_rotation_quaternion()
    if to.dot(_wr05_bridge_turns.get(pivot, from)) < 0.0:
        to = -to
    _wr05_bridge_turns[pivot] = to
    var long_way := from.dot(to) < 0.0
    pivot.transform = old.interpolate_with(pivot.transform, amount)
    if long_way:
        pivot.basis = Basis(from.slerpni(to, amount).normalized()).scaled_local(pivot.basis.get_scale())

# 標準の腕で決めた今の手の姿勢へ、F1の腕を合わせ直す
func _refit_f1_hands() -> void:
    var adapter: RefCounted = equipment_handler.get("preview_arm_adapter")
    if adapter == null:
        return
    adapter.call("adopt_hands")
    adapter.call("sample_pose", true)
    adapter.call("align_weapon_mounts")

# Blended thighs pick up a little long-axis twist. Standard legs re-solve the
# same ankles without it; the bird leg keeps its own solver.
func _v107_leg_bridge() -> bool:
    return ModularArmor.uses_standard_legs(get_equipment_selection("legs"))

func _wr05_f1_finalize(release: Dictionary, native: Dictionary, f: float, dt: float, finish: bool) -> void:
    var solved: Dictionary = equipment_handler.call("present_wr05_native_f1_pose",
        heavy_sword,release,native,f,_wr05_f1_preceding_mechanics,dt)
    _wr05_f1_preceding_mechanics = solved["pose"]
    if finish and not bool(solved["limited"]):
        _wr05_f1_release_mechanics.clear()

func start_bash() -> void:
    if not loading_ok or damage_playback or guard_playback:
        return
    freeze_attack_pose = false
    combat_paused = false
    combat_playback = true
    _switch_clip(BASH_CLIP, 0.055)

# 機体ごとに、1段目の振り抜きで刃の角度を少し逃がす表。今の動きは脚の前を通るので空。
# 値は Vector2(左右の角度, 上下の角度)、キーは「胴/腕/脚」。
const WR05_FIRST_WEAPON_FIT := {}

func _present_wr05_fitted_blade() -> void:
    var key := _wr05_ready_key()
    var fit: Vector2 = WR05_FIRST_WEAPON_FIT.get(key,Vector2.ZERO)
    var amount := 0.0
    if current_clip == HeavySword.CLIPS[0]:
        amount = smoothstep(19.3,22.0,heavy_sword.frame)
        if key in ["C/C/D","C/WHT/D"]:
            # Only as the tip clears the larger thigh armor. Fade this
            # temporary variation out before the existing finish pose.
            fit.y += 4.0*(1.0-smoothstep(23.6,27.6,heavy_sword.frame))
    elif current_clip == HeavySword.CLIPS[1] and _wr05_first_direct_link:
        amount = 1.0-smoothstep(0.026,0.131,clip_time)
    if amount <= 0.00001:
        return
    if fit.is_zero_approx():
        return
    var blade: Node3D = heavy_sword.sword
    if combat_playback:
        if _wr05_authored_hit_segment.is_empty():
            _wr05_authored_hit_segment = heavy_sword.segment()
        if current_clip == HeavySword.CLIPS[0]:
            _wr05_unfitted_sword = blade.global_transform
            _wr05_unfitted_gap = heavy_sword.grasp_gap()
    var swing_axis := blade.global_basis.z.cross(Vector3.UP).normalized()
    if swing_axis.length_squared() < 0.0001:
        return
    blade.global_basis = Basis(Vector3.UP,deg_to_rad(fit.x)*amount) * Basis(swing_axis,deg_to_rad(fit.y)*amount) * blade.global_basis
    heavy_sword.fit_grasp(1.0)

func _wr05_ready_key() -> String:
    return "%s/%s/%s" % [get_equipment_selection("torso"),
        get_equipment_selection("arms"), get_equipment_selection("legs")]


func finish_attack(resume_moving: bool, airborne_fall: bool = false,
        allow_combo_recovery: bool = false) -> void:
    if damage_playback:
        return
    freeze_attack_pose = false
    combat_paused = false
    combat_playback = false
    if airborne_fall:
        resume_jump_fall()
    elif allow_combo_recovery and not resume_moving and not jump_playback and _begin_katana_noto():
        pass
    elif allow_combo_recovery and not resume_moving and not jump_playback and _heavy_stance():
        var stage := HEAVY_CLIPS.find(current_clip)
        if stage >= 0 and heavy_sword != greatsword:
            _switch_clip(HEAVY_RETURNS[stage], 0.0)
        elif stage >= 0 and stage < HeavySword.RETURNS.size():
            # Display the LAST released pose immediately, including at 30 Hz.
            _lift_part_tuning()
            equipment_handler.split_joints.restore()
            equipment_handler.split_joints.hold = true
            var padded_shell := get_equipment_selection("arms") == ModularArmor.S04 \
                and get_equipment_selection("torso") == ModularArmor.S04
            heavy_sword.begin_recovery(global_transform, _wr05_ready_key(), stage, padded_shell)
            heavy_sword.front_fit_source = heavy_sword.recovery_sword
            if stage == 0 and _wr05_unfitted_gap >= 0.0:
                # The ordinary return must sample its original start; otherwise
                # this local part fit would be applied twice after the join.
                heavy_sword.recovery_sword = global_transform.affine_inverse()*_wr05_unfitted_sword
                heavy_sword.released_offset_grip = padded_shell or _wr05_unfitted_gap > 0.025
            _wr05_unfitted_gap = -1.0
            _switch_clip(HeavySword.RETURNS[stage], 0.0)
            blending_for = 1.0
            _apply_animation(0.0)
            if stage == 0 and _wr05_first_direct_link:
                _present_wr05_fitted_blade()
            heavy_sword.restore_front_release(global_transform)
            equipment_handler.part_tuning.apply(0.0)
            equipment_handler.split_joints.hold = false
            equipment_handler.split_joints.apply()
        else:
            _switch_clip(WAIT_CLIP, 0.0)
    elif allow_combo_recovery and not resume_moving and not jump_playback \
            and equipment_handler != null \
            and ModularArmor.uses_standard_legs(str(equipment_handler.call("current_for", "legs"))) \
            and ModularArmor.sword_motion_set(str(equipment_handler.call("current_for", "weapon_r"))) in ["A", "AMB"] \
            and absf((get_parent() as Node3D).global_position.y) <= 0.05:
        var index: int = [STRIKE_CLIP, STRIKE_2_CLIP, STRIKE_3_CLIP].find(current_clip)
        if index >= 0 and animations.has(COMBO_RECOVERY.CLIPS[index]):
            # Capture the actual strike pose; the approved grounded recovery
            # has a different visual height from the legacy combat baseline.
            _switch_clip(COMBO_RECOVERY.CLIPS[index], 0.065)
            return
        _switch_clip(WAIT_CLIP, BLEND_SECONDS)
    else:
        _switch_clip(RUN_CLIP if resume_moving else WAIT_CLIP, BLEND_SECONDS)

# 刀の攻撃の後。入力が無ければ納刀を見せる。見た目だけの戻りなので、どの操作でも途中で抜けられる。
func _begin_katana_noto() -> bool:
    var stage: int = KatanaNoto.AFTER.get(current_clip, -1)
    if stage < 0 or equipment_handler == null \
            or not katana_noto.fits(equipment_handler) \
            or absf((get_parent() as Node3D).global_position.y) > 0.05:
        return false
    var height := position.y
    katana_noto.take_over(stage)
    _switch_clip(KatanaNoto.CLIPS[stage], KatanaNoto.FADE if stage < 2 else KatanaNoto.COMBO_FADE)
    if prior_offsets.has(RUN_ROOT_BONE_UUID):
        # 納刀の表は待機と同じ床の高さで作ってある。見えていた腰の高さから始める。
        prior_offsets[RUN_ROOT_BONE_UUID] += Vector3.UP * (height - KatanaNoto.Table.FLOOR_Y)
    return true

func start_damage() -> void:
    # The short Blockbench damage pose is visual-only. World displacement
    # for knockback is handled by the CharacterBody3D in main.gd.
    if not loading_ok or damage_playback or guard_playback:
        return
    combat_playback = false
    step_playback = false
    jump_playback = false
    combat_paused = false
    freeze_attack_pose = false
    damage_playback = true
    _switch_clip(DAMAGE_CLIP, 0.025)

## 吹っ飛びとノックダウン。from_side は、攻撃の来た方が正面からどれだけずれているか(ラジアン、左が正)。
## もう吹っ飛びかノックダウンの途中なら、今の姿勢から最初へ戻してやり直す。
func start_blowback(clip: String, from_side: float, distance: float) -> void:
    var again := damage_playback and Blowback.playing(current_clip)
    if not loading_ok or guard_playback or not animations.has(clip) or (damage_playback and not again):
        return
    combat_playback = false
    step_playback = false
    jump_playback = false
    combat_paused = false
    freeze_attack_pose = false
    damage_playback = true
    blowback.begin(clip, from_side, distance)
    if again:
        _capture_locomotion_pose()
        blending_for = 0.0
        blend_duration = 0.05
        clip_time = 0.0
        current_clip = clip
    else:
        _switch_clip(clip, 0.035)

func damage_finished() -> bool:
    return damage_playback and (clip_finished(DAMAGE_CLIP) or (Blowback.playing(current_clip) and clip_finished(current_clip)))

func finish_damage(resume_moving: bool) -> void:
    if not damage_playback:
        return
    damage_playback = false
    _switch_clip(RUN_CLIP if resume_moving else WAIT_CLIP, Blowback.TO_WAIT if Blowback.playing(current_clip) else 0.085)

func clip_finished(name: String) -> bool:
    if not loading_ok or current_clip != name or not animations.has(name):
        return false
    return clip_time >= float(animations[name]["length"])

# WHT body / F1 arms / retained WHT or R07 legs, WR05 second swing only.
# The off-hand thumb eases beside the already authored handle trajectory.
# These offsets touch only visible thumb pivots, never the hand/weapon IK.
const WR05_WHT_F1_THUMB_REST := [
    [36.50,Vector3.ZERO,Vector2.ZERO],
    [37.40,Vector3(-0.5,0.0,-1.0),Vector2(-10.0,0.0)],
    [37.94,Vector3(12.5,-6.0,0.0),Vector2(-16.0,-12.0)],
    [38.52,Vector3(20.5,-6.0,2.0),Vector2(-12.0,-12.0)],
    [39.16,Vector3(20.0,-4.0,0.0),Vector2(-12.0,-12.0)],
    [39.86,Vector3(16.0,0.0,-5.5),Vector2(-12.0,-12.0)],
    [40.66,Vector3.ZERO,Vector2(-7.0,-12.0)],
    [41.61,Vector3.ZERO,Vector2.ZERO],
]
const WR05_REST_THUMB_NODES := ["Thumb_CMC_R","Thumb_MCP_R","Thumb_IP_R","Thumb_Opposition_R"]
var _wr05_thumb_rest_restore: Dictionary = {}


func _restore_wr05_thumb_rest() -> void:
    for pivot: Node3D in _wr05_thumb_rest_restore:
        if is_instance_valid(pivot):
            pivot.basis = _wr05_thumb_rest_restore[pivot]
    _wr05_thumb_rest_restore.clear()


func _present_wr05_thumb_rest() -> void:
    if not combat_playback or current_clip != HeavySword.CLIPS[1] or not (_wr05_ready_key() in ["WHT/C/WHT","WHT/C/R07"]):
        return
    var source_frame: float = heavy_sword.frame
    if source_frame <= 36.50 or source_frame >= 41.61:
        return
    var bends := Vector3.ZERO
    var opposition := Vector2.ZERO
    for i in range(WR05_WHT_F1_THUMB_REST.size()-1):
        var a: Array = WR05_WHT_F1_THUMB_REST[i]
        var b: Array = WR05_WHT_F1_THUMB_REST[i+1]
        if source_frame >= float(a[0]) and source_frame <= float(b[0]):
            var weight := smoothstep(float(a[0]),float(b[0]),source_frame)
            bends = (a[1] as Vector3).lerp(b[1] as Vector3,weight)
            opposition = (a[2] as Vector2).lerp(b[2] as Vector2,weight)
            break
    var f1: RefCounted = equipment_handler.call("get_f1_arm_controller")
    if f1 == null:
        return
    var prefix: String = f1.call("_source_side","L")+"__"
    var native_nodes: Dictionary = f1.get("nodes")
    var pivots: Array[Node3D] = []
    for suffix: String in WR05_REST_THUMB_NODES:
        var pivot: Node3D = native_nodes.get(prefix+suffix)
        if not is_instance_valid(pivot):
            return
        pivots.append(pivot)
    for pivot: Node3D in pivots:
        _wr05_thumb_rest_restore[pivot] = pivot.basis
    pivots[0].basis = pivots[0].basis*Basis(Vector3.BACK,deg_to_rad(bends.x))
    pivots[1].basis = pivots[1].basis*Basis(Vector3.UP,deg_to_rad(bends.y))
    pivots[2].basis = pivots[2].basis*Basis(Vector3.UP,deg_to_rad(bends.z))
    pivots[3].basis = pivots[3].basis*Basis(Vector3.RIGHT,deg_to_rad(opposition.x))*Basis(Vector3.UP,deg_to_rad(opposition.y))



const WR05_SUPPORT_TOUCH := [
    [52.00000,Vector4(0.000000000,0.000000000,0.000000000,0.000000000),Vector4(0.000000000,0.000000000,0.000000000,0.000000000)],
    [54.00000,Vector4(-4.000000000,8.000000000,8.000000000,5.000000000),Vector4(-2.222222222,4.800000000,4.235294118,3.076923077)],
    [56.00000,Vector4(-9.000000000,20.000000000,17.000000000,13.000000000),Vector4(-2.727272727,4.800000000,5.142857143,4.800000000)],
    [58.00000,Vector4(-15.000000000,28.000000000,29.000000000,25.000000000),Vector4(-2.093023256,2.274881517,1.376673040,1.376673040)],
    [59.20000,Vector4(-17.000000000,30.000000000,30.000000000,26.000000000),Vector4(-1.320754717,1.320754717,0.958904110,0.000000000)],
    [60.10000,Vector4(-18.000000000,31.000000000,31.000000000,26.000000000),Vector4(-1.481481481,0.000000000,0.000000000,0.000000000)],
    [61.00000,Vector4(-20.000000000,31.000000000,30.000000000,28.000000000),Vector4(0.000000000,0.000000000,0.000000000,0.000000000)],
    [61.45000,Vector4(-20.000000000,31.000000000,30.000000000,28.000000000),Vector4(0.000000000,0.000000000,0.000000000,0.000000000)],
    [62.10000,Vector4(-17.000000000,31.000000000,30.000000000,28.000000000),Vector4(5.282331512,0.000000000,0.000000000,0.000000000)],
    [62.90000,Vector4(-12.000000000,29.000000000,28.000000000,24.000000000),Vector4(6.818181818,-3.571428571,-3.333333333,-4.285714286)],
    [63.70000,Vector4(-6.000000000,24.000000000,24.000000000,21.000000000),Vector4(7.500000000,-6.250000000,-6.000000000,-4.687500000)],
    [64.50000,Vector4(0.000000000,19.000000000,18.000000000,16.000000000),Vector4(0.000000000,-6.694302346,-7.101200686,-6.135151156)],
    [66.00000,Vector4(0.000000000,8.000000000,8.000000000,7.000000000),Vector4(0.000000000,-5.759083782,-5.537130497,-4.902723735)],
    [67.70000,Vector4(0.000000000,0.000000000,0.000000000,0.000000000),Vector4(0.000000000,0.000000000,0.000000000,0.000000000)],
]
const WR05_SUPPORT_PIVOTS := ["Hand_R","Finger_Index_MCP_R","Finger_Index_PIP_R","Finger_Index_DIP_R"]
var _wr05_touch_restore: Dictionary = {}

func _restore_wr05_support_touch() -> void:
    for pivot: Node3D in _wr05_touch_restore:
        if is_instance_valid(pivot):
            pivot.basis = _wr05_touch_restore[pivot]
    _wr05_touch_restore.clear()

func _present_wr05_support_touch() -> void:
    # Restrict this appeal correction to the measured stock third swing.
    # The late-return bridge has a distinct two-arm pose at the same clock.
    if not combat_playback or current_clip != HeavySword.CLIPS[2] or _wr05_bridge_late_return or _wr05_ready_key() != "WHT/C/WHT":
        return
    var frame: float = heavy_sword.frame
    if frame <= 52.0 or frame >= 67.7:
        return
    var adapter: RefCounted = equipment_handler.call("get_f1_arm_controller")
    if adapter == null:
        return
    var pad: Dictionary = adapter.get("nodes")
    var prefix: String = adapter.call("_source_side","L")+"__"
    var joints: Array[Node3D] = []
    for suffix: String in WR05_SUPPORT_PIVOTS:
        var p: Node3D = pad.get(prefix+suffix)
        if not is_instance_valid(p):
            return
        joints.append(p)
    var left_socket: Vector3 = heavy_sword.call("_grasp_sample",12)
    var grip_error: float = (heavy_sword.sword.to_local(joints[0].global_position)-left_socket).length()
    var weight := 1.0-smoothstep(0.247,0.290,grip_error)
    if weight <= 0.000001:
        return
    var angles := Vector4.ZERO
    for i in range(WR05_SUPPORT_TOUCH.size()-1):
        var a: Array = WR05_SUPPORT_TOUCH[i]
        var b: Array = WR05_SUPPORT_TOUCH[i+1]
        if frame > float(b[0]):
            continue
        var dt := float(b[0])-float(a[0])
        var p: float = (frame-float(a[0]))/dt
        var pp := p*p
        var ppp := pp*p
        angles = (a[1] as Vector4)*(2.0*ppp-3.0*pp+1.0) + (b[1] as Vector4)*(-2.0*ppp+3.0*pp)
        angles += dt*((a[2] as Vector4)*(ppp-2.0*pp+p)+(b[2] as Vector4)*(ppp-pp))
        break
    for i in range(4):
        var pivot := joints[i]
        _wr05_touch_restore[pivot] = pivot.basis
        pivot.basis = pivot.basis*Basis(Vector3.RIGHT if i==0 else Vector3.UP,deg_to_rad(angles[i]*weight))

func _choose_run_edge() -> void:
    if equipment_handler != null:
        V107Motion.Run176.choose_edge("" if auto_run.ready() else get_equipment_selection("legs"), HandRules.weapon_class(get_equipment_selection("weapon_r")) == "POLE")
        if auto_run.ready():
            var e: Array = auto_run.edges()
            V107Motion.Run176.EDGES = e
            V107Motion.Run176.FULLS = [e[0] + 20.0, e[1] + 20.0]

# 通常3段の刀先の最高速を中心に各5コマ。追加面だけ白、判定・接地・噴射用meshは維持。
# 各クリップの開始を0として数える。大剣は再生速度の変更にも合わせる。
const _SMEAR_START := {
    STRIKE_CLIP: 8, STRIKE_2_CLIP: 8, STRIKE_3_CLIP: 17,
    "Heavy_01": 16, "Heavy_02": 30, "Heavy_03": 64,
}
const _SMEAR_BANK := {
    STRIKE_CLIP: [
        preload("res://assets/sword_fx/smear_AMB0.res"),
        preload("res://assets/sword_fx/smear_AMB1.res"),
        preload("res://assets/sword_fx/smear_AMB2.res"),
        preload("res://assets/sword_fx/smear_AMB3.res"),
        preload("res://assets/sword_fx/smear_AMB4.res"),
    ],
    STRIKE_2_CLIP: [
        preload("res://assets/sword_fx/smear_AMB2_0.res"),
        preload("res://assets/sword_fx/smear_AMB2_1.res"),
        preload("res://assets/sword_fx/smear_AMB2_2.res"),
        preload("res://assets/sword_fx/smear_AMB2_3.res"),
        preload("res://assets/sword_fx/smear_AMB2_4.res"),
    ],
    STRIKE_3_CLIP: [
        preload("res://assets/sword_fx/smear_AMB3_0.res"),
        preload("res://assets/sword_fx/smear_AMB3_1.res"),
        preload("res://assets/sword_fx/smear_AMB3_2.res"),
        preload("res://assets/sword_fx/smear_AMB3_3.res"),
        preload("res://assets/sword_fx/smear_AMB3_4.res"),
    ],
    "Heavy_01": [
        preload("res://assets/sword_fx/smear_GS0.res"),
        preload("res://assets/sword_fx/smear_GS1.res"),
        preload("res://assets/sword_fx/smear_GS2.res"),
        preload("res://assets/sword_fx/smear_GS3.res"),
        preload("res://assets/sword_fx/smear_GS4.res"),
    ],
    "Heavy_02": [
        preload("res://assets/sword_fx/smear_GS2_0.res"),
        preload("res://assets/sword_fx/smear_GS2_1.res"),
        preload("res://assets/sword_fx/smear_GS2_2.res"),
        preload("res://assets/sword_fx/smear_GS2_3.res"),
        preload("res://assets/sword_fx/smear_GS2_4.res"),
    ],
    "Heavy_03": [
        preload("res://assets/sword_fx/smear_GS3_0.res"),
        preload("res://assets/sword_fx/smear_GS3_1.res"),
        preload("res://assets/sword_fx/smear_GS3_2.res"),
        preload("res://assets/sword_fx/smear_GS3_3.res"),
        preload("res://assets/sword_fx/smear_GS3_4.res"),
    ],
}
var _smear_part: MeshInstance3D
var _smear_index := -1

func _smear_display(part: MeshInstance3D, shape: Mesh, restore: bool) -> void:
    var instance := part.get_instance()
    RenderingServer.instance_set_base(instance, shape.get_rid())
    for i in part.mesh.get_surface_count():
        var mat := part.get_surface_override_material(i) if restore else part.get_active_material(i)
        RenderingServer.instance_set_surface_override_material(instance, i, mat.get_rid() if mat else RID())

func _end_smear() -> void:
    if is_instance_valid(_smear_part) and _smear_part.mesh != null:
        _smear_display(_smear_part, _smear_part.mesh, true)
    _smear_part = null
    _smear_index = -1

const WeaponSmear = preload("res://scripts/sera_weapon_smear.gd")
var _live_smear: WeaponSmear

func _reset_weapon_smear() -> void:
    if _smear_index >= 0:
        _end_smear()
    if _live_smear != null:
        _live_smear.reset()

func _present_weapon_smear() -> void:
    if not combat_playback or attack_windup_active:
        _reset_weapon_smear()
        return
    var weapon := get_equipment_selection("weapon_r")
    if _SMEAR_START.has(current_clip) and weapon == ("GS" if current_clip.begins_with("Heavy_") else "AMB"):
        _present_smear()
        return
    var frame := clip_time * 60.0
    var hits: Array = []
    var sides: Array = ["R"]
    var mode := "blade"
    if current_clip.begins_with(TwinArms.STRIKE_HEAD):
        var info := twin_arms.clip_info(current_clip)
        hits = info.get("hits", [])
        sides = info.get("sides", [])
        mode = "arms"
    elif current_clip in ClawArms.STRIKES:
        var stage := ClawArms.STRIKES.find(current_clip)
        hits = [ClawArms.Poses.HIT[stage]]
        sides = [["R", "L", "RL"][stage]]
        mode = "arms"
    elif current_clip in Hammer.STRIKES:
        hits = [Hammer.Poses.HIT[Hammer.STRIKES.find(current_clip)]]
    elif current_clip in HeavySword.CLIPS:
        frame = clip_time * greatsword.playback_fps
        hits = [int(_SMEAR_START[current_clip]) + 2]
    elif current_clip in [KATANA_CLIP, KATANA_SECOND_CLIP]:
        hits = [10 if current_clip == KATANA_CLIP else 16]
    elif current_clip in [STRIKE_CLIP, STRIKE_2_CLIP, STRIKE_3_CLIP] and weapon != "NONE":
        var stage := [STRIKE_CLIP, STRIKE_2_CLIP, STRIKE_3_CLIP].find(current_clip)
        hits = [[9, 10, 20][stage] if _rapier_equipped() else int(_SMEAR_START[current_clip]) + 2]
    elif current_clip in VespaPunch.CLIPS:
        var stage := VespaPunch.CLIPS.find(current_clip)
        hits = [VespaPunch.HIT[stage]]
        sides = ["L" if stage % 2 == 0 else "R"]
        mode = "punch"
    elif current_clip == BASH_CLIP:
        hits = [15]
        mode = "bash"
    if hits.is_empty() or sides.size() != hits.size():
        _reset_weapon_smear()
        return
    if _live_smear == null:
        _live_smear = WeaponSmear.new()
        add_child(_live_smear)
    _live_smear.sample(frame, hits, sides, self, mode)

func _present_smear() -> void:
    if not combat_playback or not _SMEAR_START.has(current_clip):
        _end_smear()
        return
    var heavy := current_clip.begins_with("Heavy_")
    var fps := greatsword.playback_fps if heavy else 60.0
    var index := roundi(clip_time * fps) - int(_SMEAR_START[current_clip])
    if index < 0 or index >= 5:
        _end_smear()
        return
    var key := "GS" if heavy else "AMB"
    if get_equipment_selection("weapon_r") != key:
        _end_smear()
        return
    var items: Array = equipment_handler.available.get(key, {}).get("weapon_r", [])
    var part := items.front() as MeshInstance3D if not items.is_empty() else null
    var shape: Mesh = _SMEAR_BANK[current_clip][index]
    if part == null or not part.is_visible_in_tree() or part.mesh == null or part.mesh.get_surface_count() + 1 != shape.get_surface_count():
        _end_smear()
        return
    if _smear_part != part:
        _end_smear()
    elif index == _smear_index:
        return
    _smear_part = part
    _smear_index = index
    _smear_display(part, shape, false)

func _process(delta: float) -> void:
    if contact_impact != null:
        delta = float(contact_impact.call("pose_delta", delta))
    _choose_run_edge()
    _lift_part_tuning()
    _restore_wr05_support_touch()
    _restore_wr05_thumb_rest()
    if not loading_ok or training_ko_active:
        _reset_weapon_smear()
        return
    if wait_to_run_landing_active and current_clip == JUMP_CLIP:
        wait_to_run_landing_elapsed = minf(WAIT_RUN_LANDING_SECONDS,
            wait_to_run_landing_elapsed + maxf(delta, 0.0))
        var landing_progress: float = (wait_to_run_landing_elapsed /
            WAIT_RUN_LANDING_SECONDS)
        clip_time = lerpf(JUMP_AIR_CLIP_END, JUMP_LANDING_CLIP_END,
            landing_progress)
    elif attack_windup_active and not combat_paused and current_clip == attack_windup_clip:
        # Reverse within 0..windup_end instead of restarting at frame zero.
        # This continuously loops the real windup keys without a snap at wrap.
        attack_windup_phase += maxf(delta, 0.0) * equipment_melee_attack_speed_scale
        var cycle: float = attack_windup_end * 2.0
        var phase: float = fposmod(attack_windup_phase, cycle)
        clip_time = phase if phase <= attack_windup_end else cycle - phase
    elif not combat_paused and current_clip in HeavySword.RETURNS and _heavy_equipped():
        # Passive landing/recovery has its own clock. A new action can
        # interrupt it without changing the authored attack source rows.
        clip_time = minf(clip_time+maxf(delta,0.0),float(animations[current_clip]["length"]))
    elif not freeze_attack_pose and not combat_paused and not (jump_playback
            and current_clip in [JUMP_CLIP, BACK_SOMERSAULT_CLIP]):
        var playback_rate: float = RUN_ANIMATION_SPEED if current_clip in RUN_CLIPS else (
            1.0 / equipment_damage_scale if current_clip in [DAMAGE_CLIP, Blowback.BLOW] else (
                equipment_reaction_speed if current_clip == GUARD_REACTION_CLIP else 1.0))
        if _adaptive_run_active():
            run_gait_ratio = lerpf(run_gait_ratio, run_gait_target, 1.0 - exp(-maxf(delta, 0.0) / 0.10))
            if _v107_run() and v107.run176.active:
                var degrees := rad_to_deg(atan2(run_direction_smoothed.x, run_direction_smoothed.y))
                playback_rate = RunSpeedPolicy.REFERENCE_SPEED / V107Motion.Run176.cycle_length(degrees)
                if neon_race_enabled and v107.run176.active_leg_set == NeonProfile.SET:
                    var gate := smoothstep(0.033,0.48,neon_race_elapsed)
                    playback_rate = lerpf(playback_rate,1.0/NeonRace.CYCLE,gate)
            playback_rate *= RunSpeedPolicy.cadence(run_gait_ratio)
            if _v107_run():
                playback_rate /= equipment_handler.part_tuning.stride_mean()
            if auto_run.ready() and _v107_run() and v107.run176.active:
                playback_rate = auto_run.rate(RunSpeedPolicy.cadence(run_gait_ratio))
        elif _v107_run():
            # START/STOP retain the authored transition behavior.
            playback_rate *= 0.65 + 0.35 * v107.speed_ratio
            if v107.transition == 1:
                # 短い走り出しでは、歩幅もその間に合わせ始める
                run_gait_ratio = lerpf(run_gait_ratio, run_gait_target, 1.0 - exp(-maxf(delta, 0.0) / 0.04))
        else:
            run_gait_ratio = 1.0
        if current_clip in [STRIKE_CLIP, STRIKE_2_CLIP, STRIKE_3_CLIP,
                KATANA_CLIP, KATANA_SECOND_CLIP, BASH_CLIP] or current_clip in VespaPunch.CLIPS or current_clip in HEAVY_CLIPS:
            playback_rate *= equipment_melee_attack_speed_scale
            if claw_arms == twin_arms and current_clip.begins_with(TwinArms.STRIKE_HEAD):
                playback_rate *= twin_arms.rate
        if current_clip == side_kick_clip_name:
            playback_rate = side_kick_playback_scale
        clip_time += delta * playback_rate
    if guard_reaction_playing() and clip_time >= float(animations[GUARD_REACTION_CLIP]["length"]):
        # The authored clip is tagged loop, but each guarded hit plays once.
        _switch_clip(GUARD_CLIP, 0.075)
    if _bird_dynamic_allowed() and current_clip in RUN_CLIPS and not combat_paused:
        bird_transitions.advance_transition(delta)
    if _v107_run() and not combat_paused:
        v107.advance_transition(delta)
        if v107.transition == 1:
            clip_time = v107.start_phase()
    if not combat_paused:
        blending_for += delta
        if current_clip in RUN_CLIPS and run_motion_initialized:
            if _direct_gameplay_run():
                # Do not sweep the heading through intermediate motion-bank
                # sectors. Existing pose crossfade handles abrupt cuts.
                run_direction_smoothed = run_direction_target
            else:
                var run_update: Dictionary = _smooth_visual_direction(
                    run_direction_smoothed, run_direction_target, delta,
                    RUN_DIRECTION_BLEND_SECONDS, run_turn_sign)
                run_direction_smoothed = run_update["heading"]
                run_turn_sign = run_update["turn_sign"]
            var heading: Vector2 = _run_heading_from_weights()
            # Destination gait mode follows the same direction sample.
            _update_run_retreat_mode(heading)
            if _direct_gameplay_run():
                run_retreat_blend = 1.0 if run_retreat_mode else 0.0
            else:
                var retreat_alpha: float = 1.0 - exp(-maxf(delta, 0.0) / RUN_MODE_BLEND_SECONDS)
                run_retreat_blend = lerpf(run_retreat_blend, 1.0 if run_retreat_mode else 0.0, retreat_alpha)
            if not heading.is_zero_approx():
                var wanted_yaw: float = _run_yaw_for_direction(heading, run_retreat_blend)
                if _direct_gameplay_run():
                    run_facing_yaw = wanted_yaw
                else:
                    var yaw_error: float = wrapf(wanted_yaw - run_facing_yaw, -PI, PI)
                    var yaw_step: float = deg_to_rad(RUN_ROOT_TURN_SPEED_DEGREES) * maxf(delta, 0.0)
                    run_facing_yaw = wrapf(
                        run_facing_yaw + clampf(yaw_error, -yaw_step, yaw_step), -PI, PI)
            var upper_targets: PackedFloat32Array = _run_joint_yaw_targets()
            var upper_alpha: float = 1.0 - exp(-maxf(delta, 0.0) / RUN_UPPER_TRACKING_SECONDS)
            for i in range(4):
                run_upper_yaw_offsets[i] = lerpf(
                    run_upper_yaw_offsets[i], upper_targets[i], upper_alpha)
            _update_run_turn_lean(delta)
        else:
            # Non-RUN actions preserve their authored poses and previous fade.
            run_motion_initialized = false
            run_turn_previous_direction = Vector2.ZERO
            run_turn_lean_degrees = 0.0
        if current_clip == BOOST_CLIP and boost_direction_initialized:
            var boost_update: Dictionary = _smooth_visual_direction(
                boost_direction_smoothed, boost_direction_target, delta,
                BOOST_DIRECTION_BLEND_SECONDS, boost_turn_sign)
            boost_direction_smoothed = boost_update["heading"]
            boost_turn_sign = boost_update["turn_sign"]
        else:
            boost_direction_initialized = false
    if current_clip == BOOST_CLIP and not combat_paused:
        _advance_slide_blend(delta)
    if v107 != null and ((not _v107_allowed() and not _bird_dynamic_allowed()) or (current_clip not in RUN_CLIPS and current_clip != WAIT_CLIP)):
        cancel_v107_locomotion()
    bird_dynamic_written = false
    _advance_bird_r71(delta)
    var standard_contact_policy: bool = _standard_ankle_contact_enabled()
    var contact_set: String = str(equipment_handler.call("current_for","legs")) if standard_contact_policy else ""
    if contact_set != standard_ankle_floor_set:
        standard_ankle_floor_set = contact_set
        standard_ankle_contact_weights = Vector2.ZERO
        standard_visual_root_y = INF
    var standard_turning: bool = false
    var standard_finish_brake: bool = false
    var planned_contact: Vector2 = Vector2(-1.0,-1.0)
    var planned_contact_mix: Vector2 = Vector2.ONE
    var brake_idle_join: float = 0.0
    if current_clip not in RUN_CLIPS:
        _reset_neon_run_fit()
    # Distribute the joint angles once, after every pose writer below.
    equipment_handler.split_joints.hold = true
    _apply_animation(delta, true)
    # v299: Only WAIT poses and RUN touchdown events measure the true
    # lowest foot vertices for root-height correction. Other poses restore
    # the original static equip-height baseline; no added contact logic for
    # strike/guard/step/boost/jump. Restore any legacy shoe translations first.
    equipment_handler.call("restore_grounding_baseline")
    if combat_playback and (current_clip == VespaPunch.RUSH or current_clip in VespaPunch.CLIPS):
        position.y = _vespa_base_y
    equipment_handler.call("restore_run_contact_foot_positions")
    if _heavy_equipped() and current_clip == WAIT_CLIP and _v107_allowed():
        _cache_heavy_ready()
    _apply_adaptive_run_pose()
    _enforce_leg_hinge_constraints()
    if _heavy_ankle_join:
        _heavy_ankle_raw.clear()
        for side in ["Foot_L", "Foot_R"]:
            _heavy_ankle_raw.append(to_local((_normal_sword_nodes[side] as Node3D).global_position))
    _lock_standard_locomotion_ankles()
    _update_native_correction(delta)
    _apply_native_r71_ankle_correction()
    _apply_native_r51_bird_lateral()
    if (current_clip == WAIT_CLIP and not step_playback and not combat_playback
            and not guard_playback and not jump_playback and not damage_playback):
        equipment_handler.call("clear_run_contact_height")
        if not standard_contact_policy or not _align_standard_idle_baseline():
            equipment_handler.call("snap_grounded_sole_to_floor")
        if not standard_contact_policy and _v107_allowed() and blending_for >= blend_duration and v107.turn_stage == 0:
            v107_floor_y = position.y
    elif (landing_pose_active or wait_to_run_landing_active) and current_clip == JUMP_CLIP:
        # The completed Kick_b is crossfaded into authored Jump 0.375..0.5.
        # Plant the actual lowest foot throughout that transition; the
        # 0.055s pose blend and the original final Kick_b sample remain.
        equipment_handler.call("snap_grounded_sole_to_floor", true)
        reset_foot_contacts()
    elif current_clip in RUN_CLIPS and not step_playback:
        if not combat_playback and not guard_playback and not jump_playback \
                and not damage_playback:
            # Keep the previous contact height between touches; sample a new
            # lowest-foot position only at the next foot_contact sound event.
            if _v107_run():
                position.y = v107_floor_y
                if standard_contact_policy and v107.has_standard_start_contact():
                    position.y = lerpf(v107.start_root_y,v107_floor_y,v107.standard_start_root_blend())
            elif str(equipment_handler.call("current_for","legs")) != "C":
                equipment_handler.call("restore_run_contact_height")
            if not standard_contact_policy and (not _v107_run() or (v107.transition == 0 and not v107.run176.active)):
                _update_foot_contacts(delta)
            if _bird_r71_run():
                var run_mix: float = smoothstep(0.0,0.55,bird_r71_speed)*smoothstep(0.0,1.0,clampf(blending_for/maxf(blend_duration,0.00001),0.0,1.0))
                equipment_handler.call("apply_bird_r71_grounding",float(bird_r71.call("support_sole",bird_r71_angle,bird_r71_ratio)),run_mix,delta)
            elif str(equipment_handler.call("current_for","legs")) == "C":
                equipment_handler.call("restore_run_contact_height",delta)
        else:
            equipment_handler.call("clear_run_contact_height")
            reset_foot_contacts()
    elif current_clip == BOOST_CLIP and heavy_slide_run_enabled \
            and slide_blend_weight > 0.00001 \
            and not combat_playback and not guard_playback and not damage_playback \
            and not jump_playback and not step_playback:
        equipment_handler.call("clear_run_contact_height")
        # Fade IK with the shared SLIDE/BOOST pose so the hips/feet never snap.
        equipment_handler.call("apply_slide_leg_ik", slide_blend_weight)
        _enforce_leg_hinge_constraints()
        reset_foot_contacts()
    else:
        equipment_handler.call("clear_run_contact_height")
        reset_foot_contacts()
    if _v107_allowed() and (current_clip in RUN_CLIPS or current_clip == WAIT_CLIP):
        var player_node: Node3D = get_parent() as Node3D
        if player_node != null:
            var target_forward: Vector3 = -player_node.global_basis.z
            var target_yaw: float = atan2(-target_forward.x, -target_forward.z)
            var was_turning: bool = v107.turn_stage != 0
            _planning_ready_stance = _heavy_ready_known()
            v107.present(self, delta, current_clip in RUN_CLIPS, target_yaw)
            _planning_ready_stance = false
            _lock_standard_locomotion_ankles()
            standard_turning = was_turning or v107.turn_stage != 0
            if current_clip in RUN_CLIPS and v107.run176.active:
                # Use the final visual yaw, then emit contacts only once.
                _plant_r176_support(delta)
                if v107.transition == 0 and not standard_contact_policy:
                    _update_foot_contacts(delta)
            else:
                _reset_neon_run_fit()
                v107.run176.release()
            var was_braking: bool = v107.transition == 2
            if current_clip in RUN_CLIPS and v107.transition == 0:
                _plan_heavy_boots()
            if current_clip in RUN_CLIPS and v107.transition != 0:
                if standard_contact_policy:
                    if v107.has_standard_start_contact():
                        planned_contact = v107.standard_start_contact_weights()
                        planned_contact_mix = v107.standard_start_contact_mix()
                    elif v107.has_standard_brake_contact():
                        planned_contact = v107.standard_brake_contact_weights()
                        brake_idle_join = v107.standard_brake_idle_join()
                _plan_heavy_boots()
                _planning_ready_stance = _heavy_ready_known()
                v107.apply_transition(self)
                _planning_ready_stance = false
                _enforce_leg_hinge_constraints()
                _lock_standard_locomotion_ankles()
                if not standard_contact_policy:
                    _update_foot_contacts(delta)
            if was_braking and v107.transition == 0:
                # Capture the terminal WAIT pose after its final ankle solve.
                if standard_contact_policy:
                    standard_finish_brake = true
                else:
                    _switch_clip(WAIT_CLIP, 0.0)
                    reset_foot_contacts()
            # The separate HEAD C proxy follows the final procedural head pose too.
            if is_instance_valid(head_c_proxy) and bones.has(RUN_HEAD_BONE_UUID):
                head_c_proxy.quaternion = (bones[RUN_HEAD_BONE_UUID] as Node3D).quaternion
    if _bird_dynamic_allowed() and (current_clip in RUN_CLIPS or current_clip == WAIT_CLIP) and not combat_paused:
        var wearer: Node3D = get_parent_node_3d()
        if wearer != null:
            var forward: Vector3 = -wearer.global_basis.z
            var target_yaw: float = atan2(-forward.x,-forward.z)
            bird_transitions.sample_ratio = bird_r71_ratio
            bird_transitions.present(self,delta,current_clip in RUN_CLIPS,target_yaw)
            var was_braking: bool = bird_transitions.transition == 2
            if current_clip in RUN_CLIPS and bird_transitions.transition != 0:
                bird_transitions.apply_transition(self)
            bird_dynamic_written = bird_transitions.dynamic_written
            if was_braking and bird_transitions.transition == 0:
                _switch_clip(WAIT_CLIP,0.08)
                reset_foot_contacts()
            if is_instance_valid(head_c_proxy) and bones.has(RUN_HEAD_BONE_UUID):
                head_c_proxy.quaternion = (bones[RUN_HEAD_BONE_UUID] as Node3D).quaternion
    if standard_contact_policy and current_clip in RUN_CLIPS:
        if _heavy_equipped():
            _join_heavy_ankles()
        _present_first_stride(delta)
    # Enforce after all locomotion / IK writers, then solve ground contact
    # once, before contact events and the upper-body/attachment updates.
    _enforce_leg_hinge_constraints()
    if standard_contact_policy:
        var idle_plant: bool = (current_clip == WAIT_CLIP and not standard_turning) or standard_finish_brake
        var sole_heights: Dictionary = _apply_standard_ankle_contact_pose(idle_plant,planned_contact,planned_contact_mix,brake_idle_join)
        standard_visual_root_y = position.y
        if current_clip in RUN_CLIPS:
            _remember_neon_race_support(sole_heights)
            if ModularArmor.Scrap.has(get_equipment_selection("legs")):
                _clear_long_boots()
                sole_heights = equipment_handler.call("get_active_foot_heights")
            _update_foot_contacts(delta,sole_heights,true)
        elif idle_plant and blending_for >= blend_duration and v107.turn_stage == 0:
            v107_floor_y = position.y
        if contact_set == NeonProfile.SET:
            _raise_neon_waist(sole_heights, idle_plant)
        if standard_finish_brake:
            # Preserve the unmounted terminal root for immediate re-input,
            # even when no WAIT frame is rendered before the next START.
            v107_floor_y = position.y
            _switch_clip(WAIT_CLIP,0.0)
            reset_foot_contacts()
    if not _vespa_upper.is_empty() or _claw_equipped():
        _present_vespa_guard(delta)
    # Locomotion also writes the arms after clip sampling. Keep its stride
    # and facing, but carry the sword with both hands on run/boost/idle.
    if _heavy_equipped() and not _claw_run_active() and not combat_playback and not step_playback and not damage_playback and (
            current_clip in RUN_CLIPS or current_clip in BOOST_CLIPS or current_clip == WAIT_CLIP):
        # A zero-length hand-off (STOP ends in WAIT) is already complete.
        var carry := 1.0 if blend_duration <= 0.000001 or _heavy_carrying else clampf(blending_for / blend_duration, 0.0, 1.0)
        if _claw_equipped():
            _sample_claw_arms(delta)
        elif _hammer_equipped():
            _sample_hammer(delta)
            carry = hammer.shift(delta)
        for id in heavy_sword.arm_columns:
            var joint: Node3D = bones[id]
            var target := heavy_sword.rotation(heavy_sword.arm_columns[id])
            if _hammer_equipped():
                joint.quaternion = hammer.shifted(joint, target)
            else:
                joint.quaternion = _blend_turn(_blend_arm_sides, id, prior_rotations[id], target, carry) if carry < 1.0 and prior_rotations.has(id) else target
            joint.position = bind_positions[id]
        # Both hands were on the handle already: do not let one drift off it.
        heavy_sword.fit_grasp(1.0 if _heavy_two_hands or _hammer_equipped() else carry)
        if current_clip in RUN_CLIPS and _heavy_carry_clock >= 0.0:
            _present_heavy_carry(delta)
        elif carry >= 1.0:
            _heavy_carrying = true
    _present_krg_pack(delta)
    _present_lance(delta)
    var normal_sword_visual := _normal_sword_visual_enabled()
    # R24's separate articulated collar must sample the final torso/chest
    # lean/twist, not the pre-NORMAL sword pose. Other rigs keep their order.
    var sword_before_r24 := normal_sword_visual and equipment_handler != null \
        and bool(get_meta("sera_combat_neck_fit", false)) \
        and bool(equipment_handler.get("r24_motion_active"))
    if sword_before_r24:
        NORMAL_SWORD_POSE.present(self,_normal_sword_nodes,_leg_hinge_constraints,delta)
        _enforce_leg_hinge_constraints()
    if equipment_handler != null:
        equipment_handler.call("refresh_r24_motion")
        # Contact height was solved before the AP adapter moved the leg roots.
        # Retain the existing WAIT/RUN/landing/slide contact policy, including
        # V107's cached floor. Do not feed the AP correction into that cache.
        var contact_pose: bool = (current_clip == WAIT_CLIP or current_clip in RUN_CLIPS or (current_clip == BOOST_CLIP and heavy_slide_run_enabled and slide_blend_weight > 0.00001)) and not step_playback and not combat_playback and not guard_playback and not jump_playback and not damage_playback
        if contact_pose or ((landing_pose_active or wait_to_run_landing_active) and current_clip == JUMP_CLIP):
            equipment_handler.call("preserve_attachment_grounding")
    if normal_sword_visual and not sword_before_r24:
        NORMAL_SWORD_POSE.present(self,_normal_sword_nodes,_leg_hinge_constraints,delta)
        _enforce_leg_hinge_constraints()
    elif not normal_sword_visual and has_meta(&"normal_air_landing"):
        NORMAL_SWORD_POSE.clear_grounding_latch(self,delta)
    _apply_locomotion_head_lock(delta)
    _apply_normal_sword_gaze(delta)
    _present_vespa_forward_gaze()
    var return_reference: Array[Transform3D] = []
    if _heavy_stance() and current_clip in HeavySword.RETURNS:
        for label: String in HeavySword.ARM_NAMES:
            return_reference.append((heavy_sword.joints[label] as Node3D).transform)
    var split_s04_wr05 := get_equipment_selection("arms") == ModularArmor.S04 \
        and get_equipment_selection("torso") == ModularArmor.S04
    _match_long_legs()
    if _heavy_stance():
        if current_clip in HeavySword.RETURNS and not split_s04_wr05:
            heavy_sword.carry_neutral(global_transform)
        # Cancel the legacy +0.195 WAIT bias. The physical actor stays at
        # floor level. Reapply the authored air gap to the fitted boots.
        var soles: Dictionary = equipment_handler.call("get_active_foot_heights", true)
        var low := minf(float(soles.get("L",INF)),float(soles.get("R",INF)))
        if is_finite(low):
            position.y = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y + heavy_sword.clearance() - low
            if current_clip in HeavySword.RETURNS:
                _settle_wr05_supported(soles, low)
                if not split_s04_wr05:
                    _wr05_keep_recovery_blade_clear()
            if current_clip.begins_with("Claw_") or current_clip.begins_with("Hammer_"):
                position.y = heavy_sword.ease_height(_claw_last_y, position.y, EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y - low, delta)
    elif get_equipment_selection("legs") in [ModularArmor.S04, NeonProfile.SET, ModularArmor.TIN, ModularArmor.KRG, ModularArmor.IVR, ModularArmor.SUI, ModularArmor.GAI, ModularArmor.KAM, ModularArmor.BEN, ModularArmor.BAN, ModularArmor.MAK, ModularArmor.MAR, ModularArmor.TWN, ModularArmor.DME, ModularArmor.SOH, "RNG", "MNO", "SPK", "TAL", "BLD", "WHL", ModularArmor.AST, ModularArmor.S13, ModularArmor.R07, "RBA", "RBC", "RBD", "RBG", "RBH", "HKG", "RAI", "TAR", "FUJ", "LPS", "LNX", "SHR", "CRW", "FLR"] or get_equipment_selection("legs") in ModularArmor.Letters.IDS or _mixed_fitted_plant() or (step_playback and _hammer_equipped()):
        _ground_fitted_action()
    if not is_nan(_hammer_from_y) or _hammer_gap > 0.0:
        _join_hammer_height()
    _claw_last_y = position.y
    _settle_combo_recovery()
    if current_clip in KatanaNoto.CLIPS:
        position.y = KatanaNoto.Table.FLOOR_Y
        rotation.y = katana_noto.turn_lag(0.0 if combat_paused else delta)
        if katana_noto.landed(clip_time):
            equipment_handler.call("snap_grounded_sole_to_floor")
    # C-leg's alternate heel touches a few millimetres earlier than the
    # common authored landing. Correct only the visible root if it penetrates.
    if normal_n04_enabled() and current_clip in [STRIKE_3_CLIP, "ComboRecovery3"] \
            and ModularArmor.sword_motion_set(get_equipment_selection("weapon_r")) in ["A", "AMB"] \
            and get_equipment_selection("legs") == "C":
        _ground_normal_n04_bird()
    if equipment_handler != null and combat_playback and current_clip == KATANA_SECOND_CLIP and clip_time >= KATANA_TOUCHDOWN:
        equipment_handler.call("snap_grounded_sole_to_floor", true)
    # ハンマーは握る位置を胸の前へ出してある(sera_part_tuning)。腕だけを後からずらすと、柄から離れる
    if split_s04_wr05 and not _hammer_equipped():
        _clear_s04_chest()
        if _heavy_stance() and current_clip in HeavySword.RETURNS:
            heavy_sword.carry_neutral(global_transform)
            _wr05_keep_recovery_blade_clear()
    if not return_reference.is_empty() and clip_time < float(animations[current_clip]["length"]):
        for i in HeavySword.ARM_NAMES.size():
            (heavy_sword.joints[HeavySword.ARM_NAMES[i]] as Node3D).transform = return_reference[i]
        heavy_sword.front_return_pose(global_transform,clip_time)
        if current_clip == HeavySword.RETURNS[1] and _wr05_ready_key().begins_with("C/C/"):
            equipment_handler.call("finish_wr05_recovery_native_arms",heavy_sword)
        elif get_equipment_selection("arms") == "C":
            _refit_f1_hands()
    _wr05_authored_hit_segment.clear()
    if not _wr05_bridge_clip.is_empty() and current_clip == _wr05_bridge_clip and _heavy_equipped() and clip_time < (HeavySword.PICKUP_SECONDS if _wr05_pickup else _wr05_bridge_seconds):
        if _wr05_bridge_late_return or _wr05_pickup:
            # Contact always sees the native clip, even when the prior visual
            # sample of the sweep came from this larger pickup interpolation.
            _wr05_authored_hit_segment = heavy_sword.segment()
        _wr05_present_input_bridge(delta)
    elif current_clip == HeavySword.CLIPS[2] and combat_playback and _heavy_equipped() and not _wr05_f1_release_mechanics.is_empty():
        var cutoff: float = HeavySword.Timing.time_for_frame(2,float(HeavySword.HIT[2])-4.0,heavy_sword.playback_fps)
        # Catch up from the last bridge pose before the active swing, never
        # by delaying or retiming the clip or releasing a previous hit sample.
        if clip_time <= minf(_wr05_bridge_seconds+0.115,cutoff):
            var native: Dictionary = equipment_handler.call("sample_wr05_native_f1_pose")
            _wr05_authored_hit_segment = heavy_sword.segment()
            _wr05_f1_finalize(native,native,1.0,delta,true)
        else:
            _wr05_f1_release_mechanics.clear()
    _wr05_unfitted_gap = -1.0
    if _heavy_stance() and current_clip != WAIT_CLIP:
        _present_wr05_fitted_blade()
        _present_wr05_thumb_rest()
        _present_wr05_support_touch()
    if _heavy_stance() and heavy_sword == greatsword and current_clip == WAIT_CLIP and blending_for >= blend_duration:
        heavy_sword.remember_neutral(global_transform, _wr05_ready_key())
    if equipment_handler != null and bool(get_meta("sera_combat_neck_fit", false)):
        equipment_handler.call("finish_combat_neck_pose")
    if equipment_handler != null:
        equipment_handler.call("update_neon_hair_clearance", delta)
    # 腕に作り付けの長い剣と拳と道具は、着地や回避でも床へ入らないように、いつも持ち上げる
    if not Blowback.playing(current_clip) and _claw_equipped() and (_heavy_stance() or claw_arms.is_fist() or HandRules.is_arm_blade(claw_arms.worn) or HandRules.ARM_COMBOS.has(claw_arms.worn)):
        claw_arms.chest_front = float(ModularArmor.CHEST_FRONT.get(get_equipment_selection("torso"), 0.0))
        claw_arms.clear_floor(get_parent_node_3d().global_position.y + EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y)
    _clear_long_boots()
    if get_equipment_selection("weapon_r") in ModularArmor.LANCES:
        lance_motion.keep_off_floor(_normal_sword_nodes["Hand_R"], get_parent_node_3d().global_position.y)
    elif _rapier_equipped() and not guard_playback:
        rapier_motion.level(_normal_sword_nodes, sword_bone, current_clip, clip_time, get_parent_node_3d().global_position.y, 0.0 if combat_paused else delta)
        rapier_motion.keep_off_floor(_normal_sword_nodes["Hand_R"], sword_bone, get_parent_node_3d().global_position.y)
    equipment_handler.ast_wrist.present(equipment_handler, not combat_playback and not damage_playback
        and not guard_playback and current_clip not in [GUARD_CLIP, GUARD_REACTION_CLIP],
        ModularArmor.sword_motion_set(get_equipment_selection("weapon_r")) == "AMB" and get_equipment_selection("weapon_r") not in ModularArmor.LANCES and not _rapier_equipped(),
        get_parent_node_3d().global_position.y, 0.00001 if combat_paused else delta)
    equipment_handler.ast_reach.present(equipment_handler, 0.00001 if combat_paused else delta)
    equipment_handler.part_tuning.apply(delta)
    _note_run_twist(delta)
    if auto_run.ready():
        auto_run.apply(0.0 if combat_paused else delta, _v107_run() and v107.run176.active and v107.transition == 0 and v107.turn_stage == 0,
            v107.velocity if v107 != null else Vector3.ZERO, clip_time)
    _present_strike_aim(0.0 if combat_paused else delta)
    katana_noto.conform()
    if Blowback.playing(current_clip):
        blowback.conform(current_clip, clip_time, EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y, delta)
    var aimed_low := _blade_low_point(get_equipment_selection("weapon_r")).y
    equipment_handler.split_joints.hold = false
    equipment_handler.split_joints.apply()
    equipment_handler.strike_aim.sunk = aimed_low + equipment_handler.strike_aim.raised.y - _blade_low_point(get_equipment_selection("weapon_r")).y if is_finite(aimed_low) else 0.0
    if Blowback.playing(current_clip):
        blowback.ground(current_clip, clip_time, EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y, delta)
    else:
        blowback.prepare(equipment_handler)
    equipment_handler.krg_pack.present()
    equipment_handler.crw_cape.present()
    equipment_handler.ast_pack.present(0.00001 if combat_paused else delta)
    equipment_handler.present_s13_pack()
    twin_arms.present_energy(get_equipment_selection("arms"), current_clip, current_clip in [GUARD_CLIP, GUARD_REACTION_CLIP], 0.0 if combat_paused else delta)
    if (current_clip in COMBO_RECOVERY.CLIPS or (current_clip in HEAVY_RETURNS and current_clip not in HeavySword.RETURNS)) \
            and clip_finished(current_clip):
        # The final sample already stands in the displayed WAIT stance
        # (_settle_combo_recovery), so WAIT continues without a root or foot jump.
        _switch_clip(WAIT_CLIP, 0.0)
    elif current_clip in KatanaNoto.CLIPS and (clip_finished(current_clip) or not katana_noto.fits(equipment_handler)):
        _switch_clip(WAIT_CLIP, KatanaNoto.TO_WAIT)
    elif current_clip in HeavySword.RETURNS and (not _heavy_equipped()
            or clip_finished(current_clip)):
        # WR05's recovery already arrived at the original ready key. Do not
        # replay a wind-up or start an extra pose fade at this handoff.
        _switch_clip(WAIT_CLIP, 0.0)
    if wait_to_run_landing_active \
            and wait_to_run_landing_elapsed >= WAIT_RUN_LANDING_SECONDS:
        # Sample the complete final grounded key BEFORE switching to RUN.
        # _switch_clip captures that pose for a smooth 0.11s EXIT blend.
        wait_to_run_landing_active = false
        _switch_clip(RUN_CLIP, WAIT_RUN_EXIT_BLEND_SECONDS)
    if equipment_handler.part_tuning.lifted:
        equipment_handler.part_tuning.apply(0.0)
        _present_strike_aim(0.0)
        equipment_handler.split_joints.apply()
    if combat_playback or _smear_index >= 0 or (_live_smear != null and _live_smear.visible):
        _present_weapon_smear()

# The standard RUN bank and START / STOP planner also write sword-arm
# rotations. Restore the authored local chain after those writers and
# before attachment fitting and the independent head lock. Retain waist
# travel and the turn controller's tracking, including during backpedals.
func _present_vespa_guard(delta: float = 0.0) -> void:
    if step_playback or combat_playback or guard_playback or jump_playback or damage_playback:
        _vespa_run.reset()
        return
    var claw := _claw_equipped()
    var standard := _vespa_standard_stance()
    var upper := _vespa_upper
    if claw:
        standard = current_clip in RUN_CLIPS and ModularArmor.uses_standard_legs(get_equipment_selection("legs"))
        if standard:
            _sample_claw_arms(delta)
            upper = _claw_upper()
    if (claw or current_clip != WAIT_CLIP) and not (standard and current_clip in RUN_CLIPS):
        _vespa_run.reset()
        return
    var weight := clampf(blending_for / maxf(blend_duration, 0.00001), 0.0, 1.0)
    if boost_to_run_crossfade:
        weight = smoothstep(0.0, 1.0, weight)
    var tracking := Vector3.ZERO
    if _v107_allowed() and v107.initialized:
        tracking = v107.twist
    var waist: Node3D = bones[RUN_ROOT_BONE_UUID]
    if standard and _v107_run() and v107.run176.active:
        var d := run_direction_smoothed
        var degrees := rad_to_deg(atan2(d.x,d.y))
        var rate := RunSpeedPolicy.REFERENCE_SPEED / V107Motion.Run176.cycle_length(degrees)
        rate *= RunSpeedPolicy.cadence(run_gait_ratio)
        var error_yaw := tracking.z
        if lock_head_target_valid:
            var ray: Vector3 = lock_head_target_world - waist.global_position
            if ray.x*ray.x + ray.z*ray.z > 0.0001:
                var toward := atan2(-ray.x,-ray.z)
                error_yaw = rad_to_deg(wrapf(toward-v107.heading,-PI,PI))-tracking.x-tracking.y
        _vespa_run.sample(0.0 if combat_paused else delta,d,clip_time,rate,native_run_speed,
            v107.transition,v107.transition_time,error_yaw,false,get_equipment_selection("legs"))
    else:
        _vespa_run.reset()
    for uid in upper:
        var joint: Node3D = bones[uid]
        var target: Quaternion = upper[uid]
        if uid == RUN_TORSO_BONE_UUID:
            var turn := Quaternion(Vector3.UP, deg_to_rad(tracking.x + tracking.y))
            if standard:
                var stance: Quaternion = heavy_sword.rotation(heavy_sword.columns[RUN_ROOT_BONE_UUID]) if claw else VespaPose.STANCE["Waist"]
                if _vespa_run.active:
                    turn = (turn * _vespa_run.body_offset).normalized()
                target = (waist.quaternion.inverse() * turn * stance * target).normalized()
            else:
                target = (turn * target).normalized()
        elif uid == RUN_HEAD_BONE_UUID:
            target = (Quaternion(Vector3.UP, deg_to_rad(tracking.z)) * target).normalized()
        elif _vespa_run.active and not claw and joint.name in [&"UpperArm_L",&"UpperArm_R",&"Forearm_L",&"Forearm_R"]:
            target = (target * _vespa_run.arm_offset(joint.name)).normalized()
        var offset := Vector3.ZERO
        if weight < 1.0 and prior_rotations.has(uid):
            target = _blend_turn(_blend_arm_sides, uid, prior_rotations[uid], target, weight)
            offset = (prior_offsets[uid] as Vector3).lerp(Vector3.ZERO, weight)
        joint.quaternion = target
        joint.position = (bind_positions[uid] as Vector3) + offset
    if _vespa_run.active:
        if claw:
            var chest: Node3D = bones[RUN_CHEST_BONE_UUID]
            var ahead := Vector3(run_direction_smoothed.x, 0.0, -run_direction_smoothed.y).normalized()
            claw_arms.sway((chest.global_basis.orthonormalized().inverse() * get_parent_node_3d().global_basis.orthonormalized() * ahead),
                _vespa_run.motion * 0.01 * CLAW_SWAY * weight)
        _present_vespa_forward_settle()
    if is_instance_valid(head_c_proxy):
        head_c_proxy.quaternion = (bones[RUN_HEAD_BONE_UUID] as Node3D).quaternion


# The production default uses the approved 100% body/arm blend in tandem
# with the shared RUN gait. Neither routine writes the waist or leg transforms.
func _present_vespa_forward_settle() -> void:
    var influence: float = _vespa_run.forward_influence()
    if influence <= 0.0001:
        return
    var chest: Node3D = bones[RUN_CHEST_BONE_UUID]
    var right: Vector3 = chest.global_basis.x
    right.y = 0.0
    if right.length_squared() <= 0.001:
        return
    right = right.normalized() * (-1.0 if right.x > 0.0 else 1.0)
    var wearer: Node3D = get_parent_node_3d()
    # Sign is relative to the character's forward, not to the arena axes.
    if right.cross(Vector3.UP).dot(-wearer.global_basis.z) < 0.0:
        right = -right
    var cycle: float = TAU * _vespa_run.phase
    var footfall: float = cos(2.0 * cycle - 4.39)
    var bend := Basis(right, deg_to_rad((4.6 + 0.40 * footfall) * influence))
    var roll := Basis(right.cross(Vector3.UP).normalized(), deg_to_rad(0.65 * sin(cycle) * influence))
    chest.global_basis = roll * bend * chest.global_basis
    for side in [&"L", &"R"]:
        var shoulder: Node3D = chest.get_node_or_null("Shoulder_" + side) as Node3D
        if shoulder == null:
            continue
        var hand: Node3D = shoulder.get_node_or_null("UpperArm_%s/Forearm_%s/Hand_%s" % [side,side,side]) as Node3D
        if hand == null:
            continue
        var lever: Vector3 = hand.global_position - shoulder.global_position
        lever.y = 0.0
        if lever.length_squared() <= 0.0049:
            continue
        var beat: float = sin(cycle - 0.35) * (1.0 if side == &"L" else -1.0)
        var angle := deg_to_rad((2.7 + 0.75 * beat + 0.30 * footfall) * influence)
        var axis: Vector3 = lever.cross(Vector3.DOWN).normalized()
        shoulder.global_basis = Basis(axis, angle) * shoulder.global_basis

func _present_vespa_forward_gaze() -> void:
    if not _vespa_run.active:
        return
    var influence: float = _vespa_run.forward_influence()
    if influence <= 0.0001:
        return
    var neck: Node3D = bones.get(RUN_NECK_BONE_UUID)
    var head: Node3D = bones.get(RUN_HEAD_BONE_UUID)
    if not is_instance_valid(neck) or not is_instance_valid(head):
        return
    # Tilt the neck about its mating axis. Counter-rotate through the head
    # joint to keep the face near level, retaining existing lock yaw.
    var look: Vector3 = head.global_basis.orthonormalized().get_euler(EULER_ORDER_YXZ)
    var local_neck: Vector3 = neck.basis.orthonormalized().get_euler(EULER_ORDER_YXZ)
    local_neck.x = lerpf(local_neck.x, deg_to_rad(-14.5), influence)
    neck.quaternion = Basis.from_euler(local_neck,EULER_ORDER_YXZ).get_rotation_quaternion()
    look.x = lerpf(look.x, deg_to_rad(-2.0), influence)
    look.z *= 1.0 - 0.72 * influence
    if not lock_head_target_valid:
        var front: Vector3 = -get_parent_node_3d().global_basis.z
        look.y = lerp_angle(look.y, atan2(-front.x, -front.z), influence)
    var neck_world: Basis = neck.global_basis.orthonormalized()
    var requested := neck_world.inverse() * Basis.from_euler(look,EULER_ORDER_YXZ)
    var limited: Basis = _neck_head_envelope(neck.basis.orthonormalized(), requested)
    head.quaternion = limited.get_rotation_quaternion()
    if is_instance_valid(head_c_proxy):
        var proxy_parent: Node3D = head_c_proxy.get_parent_node_3d()
        if is_instance_valid(proxy_parent):
            head_c_proxy.quaternion = (proxy_parent.global_basis.orthonormalized().inverse()
                * neck_world * limited).get_rotation_quaternion()

func _run_heading_from_weights() -> Vector2:
    # Kept for v109 banking compatibility; now uses smoothed travel direction.
    if run_direction_smoothed.length_squared() < 0.0001:
        return Vector2.ZERO
    return run_direction_smoothed.normalized()

# Desired joint angles are calculated as differences of cumulative gaze targets,
# not 20% + 50% + 75% + 100% independently applied to each joint.
func _run_joint_yaw_targets() -> PackedFloat32Array:
    var look_error: float = wrapf(-run_facing_yaw, -PI, PI)
    var targets := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
    for i in range(4):
        var requested: float = look_error * float(RUN_UPPER_YAW_PARTS[i])
        var limit: float = deg_to_rad(float(RUN_UPPER_YAW_LIMITS_DEGREES[i]))
        targets[i] = clampf(requested, -limit, limit)
    return targets

func _update_run_turn_lean(delta: float) -> void:
    if delta <= 0.0:
        return
    var heading: Vector2 = _run_heading_from_weights()
    var desired_lean: float = 0.0
    if not heading.is_zero_approx() and not run_turn_previous_direction.is_zero_approx():
        var signed_turn: float = (
            run_turn_previous_direction.y * heading.x
            - run_turn_previous_direction.x * heading.y)
        var turn_rate: float = signed_turn / delta
        desired_lean = RUN_TURN_MAX_LEAN_DEGREES * clampf(
            turn_rate / RUN_TURN_RATE_AT_MAX_LEAN, -1.0, 1.0)
    run_turn_previous_direction = heading
    var moving_toward_turn: bool = (absf(desired_lean) > absf(run_turn_lean_degrees)
        or desired_lean * run_turn_lean_degrees < 0.0)
    var response: float = (RUN_TURN_LEAN_ATTACK_SECONDS if moving_toward_turn
        else RUN_TURN_LEAN_RETURN_SECONDS)
    var alpha: float = 1.0 - exp(-delta / response)
    run_turn_lean_degrees = lerpf(run_turn_lean_degrees, desired_lean, alpha)

# Sample forward-run / backpedal clips at a SHARED 1-second gait phase.
# Each source is first corrected by v107's 90-degree authored-root offset.
# Procedural root yaw, upper target tracking and 15-degree turning bank are
# applied only after the poses have been mixed.
# Stabilize the *combined* upper-body/head orientation. Damping only the
# Head's authored keys would remove their compensation for torso/chest motion.
# Average four phases of the current front/back blend, with gaze offsets
# included; this preserves target tracking and avoids locking to world space.
func _run_head_reference_orientation() -> Quaternion:
    var reference: Quaternion = Quaternion.IDENTITY
    var sample_count: int = 0
    for phase in RUN_HEAD_REFERENCE_PHASES:
        var upper_orientation: Quaternion = Quaternion.IDENTITY
        for bone_uuid in RUN_HEAD_UPPER_BONES:
            # Disable stabilization during reference sampling to avoid recursion.
            var sampled: Dictionary = _blended_run_pose(str(bone_uuid), float(phase), false)
            var joint_rotation: Quaternion = sampled["rotation"]
            upper_orientation = (upper_orientation * joint_rotation).normalized()
        sample_count += 1
        if sample_count == 1:
            reference = upper_orientation
        else:
            reference = reference.slerp(
                upper_orientation, 1.0 / float(sample_count)).normalized()
    return reference

func _stabilize_run_head_rotation(t: float, authored_head: Quaternion) -> Quaternion:
    var parent_orientation: Quaternion = Quaternion.IDENTITY
    for bone_uuid in RUN_HEAD_PARENT_BONES:
        var sampled: Dictionary = _blended_run_pose(str(bone_uuid), t, false)
        var joint_rotation: Quaternion = sampled["rotation"]
        parent_orientation = (parent_orientation * joint_rotation).normalized()
    var current_orientation: Quaternion = (parent_orientation * authored_head).normalized()
    var target_orientation: Quaternion = _run_head_reference_orientation()
    var stabilized: Quaternion = target_orientation.slerp(
        current_orientation, RUN_HEAD_SWAY_RETENTION).normalized()
    # Head local space cancels only periodic motion inherited from its parents.
    # The Waist's current facing/bank and all non-RUN animations remain intact.
    return (parent_orientation.inverse() * stabilized).normalized()

func _blended_run_pose(uid: String, t: float, stabilize_head: bool = true) -> Dictionary:
    if _bird_r71_selected():
        var idle: Dictionary = _sample_step_clip_pose(WAIT_CLIP,uid,0.0)
        # No legacy/prototype RUN on C, even if bank validation fails.
        if bird_r71 == null or not bool(bird_r71.call("has_bone",uid)):
            return idle
        var sample: Dictionary = bird_r71.call("sample",uid,bird_r71_angle,bird_r71_phase,bird_r71_ratio)
        if uid == RUN_ROOT_BONE_UUID:
            bird_r71_sampled = true
            if not bird_r71_logged:
                bird_r71_logged = true
                print("SERA BIRD C R71: first RUN pose sampled")
        var weight: float = smoothstep(0.0,0.55,bird_r71_speed)
        return {"rotation":(idle["rotation"] as Quaternion).slerp(sample["rotation"],weight).normalized(),
            "position":(idle["position"] as Vector3).lerp(sample["position"],weight),"scale":Vector3.ONE}
    if _v107_run():
        if v107.has_bone(uid):
            # Match the normalized phase used for the live contact anchor,
            # independent of the duration of the legacy source track.
            var phase_176 := clip_time if v107.run176.active else t
            return v107.sample(uid, atan2(run_direction_smoothed.x, run_direction_smoothed.y), phase_176)
        # V107 moves equipped items through their existing hand parents.
        var idle_tracks: Dictionary = animations[WAIT_CLIP]["tracks"].get(uid, {})
        var idle_rotations: Array = idle_tracks.get("rotation", [])
        var idle_positions: Array = idle_tracks.get("position", [])
        var idle_scales: Array = idle_tracks.get("scale", [])
        return {"rotation": _rotation_at(idle_rotations, 0.0) if not idle_rotations.is_empty() else bind_rotations[uid],
            "position": _value_at(idle_positions, 0.0) * UNIT,
            "scale": _value_at(idle_scales, 0.0) if not idle_scales.is_empty() else Vector3.ONE}
    var total_weight: float = 0.0
    var blended_rotation: Quaternion = Quaternion.IDENTITY
    var blended_translation: Vector3 = Vector3.ZERO
    var blended_scale: Vector3 = Vector3.ONE
    for i in range(2):
        var weight: float = (1.0 - run_retreat_blend) if i == 0 else run_retreat_blend
        if weight <= 0.000001:
            continue
        var source_name: String = RUN_CLIP if i == 0 else RUN_BACK_CLIP
        var source_tracks: Dictionary = animations[source_name]["tracks"]
        var bone_tracks: Dictionary = source_tracks.get(uid, {})
        var rotation_values: Array = bone_tracks.get("rotation", [])
        var position_values: Array = bone_tracks.get("position", [])
        var scale_values: Array = bone_tracks.get("scale", [])
        var sample_rotation: Quaternion = _rotation_at(rotation_values, t) if not rotation_values.is_empty() else bind_rotations[uid]
        var sample_translation: Vector3 = _value_at(position_values, t) * UNIT
        var sample_scale: Vector3 = _value_at(scale_values, t) if not scale_values.is_empty() else Vector3.ONE
        if uid == RUN_ROOT_BONE_UUID:
            var run_yaw_correction := Quaternion(Vector3.UP, RUN_ROOT_YAW_OFFSET_RADIANS)
            sample_rotation = run_yaw_correction * sample_rotation
            sample_translation = run_yaw_correction * sample_translation
        if total_weight <= 0.000001:
            blended_rotation = sample_rotation
            blended_translation = sample_translation
            blended_scale = sample_scale
        else:
            var fraction: float = weight / (total_weight + weight)
            blended_rotation = blended_rotation.slerp(sample_rotation, fraction).normalized()
            blended_translation = blended_translation.lerp(sample_translation, fraction)
            blended_scale = blended_scale.lerp(sample_scale, fraction)
        total_weight += weight
    if uid == RUN_ROOT_BONE_UUID:
        # Same vertical basis across front/back RUN and all travel headings.
        # Do this to the sampled pose, before the normal WAIT->RUN crossfade:
        # no transient full-height gait key can appear at clip start.
        blended_translation.y = RUN_LOW_STANCE_ROOT_Y + clampf(
            blended_translation.y * RUN_LOW_STANCE_BOB_SCALE, -0.035, 0.025)
        var facing := Quaternion(Vector3.UP, run_facing_yaw)
        blended_rotation = (facing * blended_rotation).normalized()
        # Source waist sway/position must follow the same travel-facing axis;
        # rotating only the quaternion leaves lateral motion in target space.
        blended_translation = facing * blended_translation
        if not is_zero_approx(run_turn_lean_degrees):
            # Bank axis rotates WITH locomotion facing, not with the target.
            # The collider and camera remain unbanked.
            var bank_axis: Vector3 = facing * Vector3.BACK
            var bank := Quaternion(bank_axis, -deg_to_rad(run_turn_lean_degrees))
            blended_rotation = (bank * blended_rotation).normalized()
    else:
        var part_index: int = -1
        if uid == RUN_TORSO_BONE_UUID:
            part_index = 0
        elif uid == RUN_CHEST_BONE_UUID:
            part_index = 1
        elif uid == RUN_NECK_BONE_UUID:
            part_index = 2
        elif uid == RUN_HEAD_BONE_UUID:
            part_index = 3
        if part_index >= 0:
            # Joint contributions sum to 100% gaze compensation when possible.
            # Each is clamped individually, including at large side angles.
            var gaze := Quaternion(Vector3.UP, run_upper_yaw_offsets[part_index])
            blended_rotation = (gaze * blended_rotation).normalized()
    if uid == RUN_HEAD_BONE_UUID and stabilize_head:
        blended_rotation = _stabilize_run_head_rotation(t, blended_rotation)
    return {"rotation": blended_rotation, "position": blended_translation, "scale": blended_scale}

# v292: physical lock rotates CharacterBody3D toward the selected part.
# For BOOST and non-right STEP, neutralize additional Waist yaw visually
# without modifying hit/lock geometry. v310 intentionally RETAINS the
# authored lateral Waist yaw of Step_R so the right-step pose remains
# recognizable. Blend that exception continuously into diagonal poses.
func _face_locked_boss_with_waist(q: Quaternion,
        blend_weight: float) -> Quaternion:
    var authored_forward: Vector3 = q * Vector3.FORWARD
    var planar: Vector2 = Vector2(authored_forward.x, authored_forward.z)
    if planar.length_squared() < 0.0001:
        return q
    var skeleton_yaw: float = atan2(-authored_forward.x, -authored_forward.z)
    var correction: float = -wrapf(skeleton_yaw, -PI, PI)
    return (Quaternion(Vector3.UP,
        correction * clampf(blend_weight, 0.0, 1.0)) * q).normalized()



# A/B/D share Standard pivots; C uses BirdLeg pivots. Both authored models
# have identity bind rotations and a local X knee hinge. Use the actual
# hip-to-knee bind link for the thigh swing/twist axis, not world UP.
# plain は、付け根から外へ開いた脚。腿のひねりは標準の脚の軸で測り、標準の脚と同じ角度にする。
func _cache_leg_hinge_constraints(plain := false) -> void:
    _leg_hinge_constraints.clear()
    var chains: Array = [
        ["fb7eeab3-e819-4476-d6fc-164e20235528", "251412d1-08a8-f36c-d0bd-48cfa6355b1f", "0c3eaba5-a458-69e8-82a2-953db329f62a", false],
        ["a5d943e1-db7a-1d7b-8273-9a46bf1ad981", "72fc68ce-31d7-e90a-b974-f839e892ed02", "5ca5a292-ba81-ea2a-ff06-f12b60e9c3bb", false],
        ["c658536e-634b-fcb1-f0ed-3ae39da0396a", "adf675e3-588d-25dc-1426-4e1dc2474086", "f8574612-379f-1960-c735-fe543c392396", true],
        ["299a3adb-d992-e236-33ee-0d5c3145c7ef", "3dd3280d-7a2d-b910-d177-960386e3a067", "9a5f9df5-84a5-88d7-0c18-463d0733e138", true]
    ]
    for chain in chains:
        var hip_id: String = chain[0]
        var knee_id: String = chain[1]
        if not bones.has(hip_id) or not bones.has(knee_id):
            continue
        var axis: Vector3 = ModularArmor.LEG_BIND["LowerLeg_L"] if plain else bind_positions[knee_id]
        if axis.length_squared() < 0.00000001:
            continue
        _leg_hinge_constraints.append([bones[hip_id], bones[knee_id],
            bind_rotations[hip_id], bind_rotations[knee_id], axis.normalized(),
            bones.get(chain[2]) as Node3D, bool(chain[3])])

# Project a normalized rotation onto its twist subgroup. At a
# singular 180-degree swing the twist is undefined; choose identity.
func _leg_axis_twist(q: Quaternion, axis: Vector3) -> Quaternion:
    var projection: Vector3 = axis * Vector3(q.x, q.y, q.z).dot(axis)
    var magnitude: float = projection.length_squared() + q.w * q.w
    if magnitude < 0.000000000001:
        return Quaternion.IDENTITY
    return Quaternion(projection.x, projection.y, projection.z, q.w).normalized()

# The bind-relative initial ankle angle is the only swing-foot attitude.
func _standard_ankle_bind(foot: Node3D) -> Quaternion:
    var uid: String = "0c3eaba5-a458-69e8-82a2-953db329f62a" if foot.name == &"Foot_L" else "5ca5a292-ba81-ea2a-ff06-f12b60e9c3bb"
    return bind_rotations.get(uid, Quaternion.IDENTITY)

# For standard legs the IK goal is an ankle POSITION, never a world-space
# shoe orientation. The initial angle is restored before the contact solve.
# Native start/stop/turn, adaptive stride and R17.6 support all use this.
func _solve_v107_standard_foot(foot: Node3D, goal: Transform3D) -> bool:
    if not _v107_allowed() or not ModularArmor.uses_standard_legs(str(equipment_handler.call("current_for", "legs"))):
        return false
    for chain in _leg_hinge_constraints:
        if bool(chain[6]) or chain[5] != foot:
            continue
        var thigh: Node3D = chain[0]
        var knee: Node3D = chain[1]
        var thigh_bind: Quaternion = chain[2]
        var knee_bind: Quaternion = chain[3]
        var axis: Vector3 = chain[4]
        var source: Quaternion = (thigh_bind.inverse()*thigh.quaternion).normalized()
        var reference: Quaternion = (source*_leg_axis_twist(source,axis).inverse()).normalized()
        var knee_reference: Quaternion = _leg_axis_twist((knee_bind.inverse()*knee.quaternion).normalized(),Vector3.RIGHT)
        var ankle: Quaternion = _standard_ankle_bind(foot)
        if _standard_ankle_contact_enabled():
            goal.origin = _standard_reachable_goal(thigh,knee,foot,goal.origin)
        _fit_hinge_ankle_goal(chain,goal,reference,knee_reference)
        foot.quaternion = ankle
        if _planning_ready_stance and current_clip == WAIT_CLIP:
            foot.global_basis = _heavy_turn_boot(0 if foot.name == &"Foot_L" else 1)
        return true
    return false

# Use the horizontal part of the reach budget for stride adaptation.
# A distant XZ goal must not drag the pelvis down or fold the knee back
# through the hip. Blend into the limit before reaching full extension.
func _standard_reachable_goal(hip: Node3D, knee: Node3D, foot: Node3D, point: Vector3) -> Vector3:
    var upper := knee.position.length()
    var lower := foot.position.length()
    var offset := point-hip.global_position
    var planar := Vector2(offset.x,offset.z)
    var min_sq := upper*upper+lower*lower+2.0*upper*lower*cos(deg_to_rad(128.0))
    var side := "L" if foot.name == &"Foot_L" else "R"
    var soles: Dictionary = equipment_handler.call("get_active_flat_sole_offsets")
    var wearer := get_parent_node_3d()
    if not soles.has(side) or wearer == null or absf(wearer.global_position.y) > 0.05:
        return point
    var floor_y := EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y-float(soles[side])
    # A smooth lower bound on hip-to-ankle drop keeps a trailing leg from
    # snapping through the folded singularity when it passes under the hip.
    var drop := maxf(0.235,sqrt(min_sq)-0.82*planar.length_squared())
    # Preserve the initial lift of a transfer even at the bottom of a
    # crouch. A height limit must never turn it into a planted slide.
    var clearance := clampf(point.y-floor_y,0.0,0.055)
    offset.y = maxf(floor_y+clearance-hip.global_position.y,minf(-drop,offset.y))
    var reach := upper+lower-0.014
    var radius := sqrt(maxf(0.0,reach*reach-offset.y*offset.y))
    var span := minf(0.045,radius)
    var length := planar.length()
    if span > 0.0001 and length > radius-span:
        planar *= (radius-span+span*tanh((length-radius+span)/span))/length
    elif radius <= 0.0001:
        planar = Vector2.ZERO
    return hip.global_position+Vector3(planar.x,offset.y,planar.y)

# This contract applies only to ordinary Standard gameplay locomotion.
# Equipment display, attack, dodge, boost, bird and slide are excluded.
func _standard_ankle_contact_enabled() -> bool:
    if current_clip == WAIT_CLIP and _heavy_equipped() and not _planning_locomotion:
        return false # Keep R16's two planted boot angles on the ready frame.
    return _v107_allowed() and bool(equipment_handler.get("grounding_enabled")) \
        and ModularArmor.uses_standard_legs(str(equipment_handler.call("current_for","legs"))) \
        and (current_clip in RUN_CLIPS or current_clip == WAIT_CLIP)

# Give the brake planner absolute ground-level ankle pivots for the
# equipped shoes. Geometry is cached at setup, so no extra mesh scan.
func _standard_brake_ankle_y() -> Array[float]:
    if not _standard_ankle_contact_enabled():
        return []
    var wearer: Node3D = get_parent_node_3d()
    if wearer == null or absf(wearer.global_position.y) > 0.05:
        return []
    var offsets: Dictionary = equipment_handler.call("get_active_flat_sole_offsets")
    if not offsets.has("L") or not offsets.has("R"):
        return []
    var floor_y: float = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
    var left: float = float(offsets["L"])
    var right: float = float(offsets["R"])
    if is_inf(left) or is_nan(left) or is_inf(right) or is_nan(right):
        return []
    return [floor_y-left,floor_y-right]

# Before other positional corrections, strip any ankle rotation left by
# animation blending. The ground solver is the last ankle writer.
func _lock_standard_locomotion_ankles() -> void:
    if not _standard_ankle_contact_enabled():
        return
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var foot: Node3D = chain[5]
        if is_instance_valid(foot):
            foot.quaternion = _standard_ankle_bind(foot)

# Remove the minimum tilt needed to make the sole horizontal, without
# copying movement yaw or dividing by the length of a projected lateral
# axis. An airborne boot retains its bind orientation at full clearance.
func _standard_level_ankle(foot: Node3D, weight: float) -> void:
    var bind: Quaternion = _standard_ankle_bind(foot)
    foot.quaternion = bind
    if weight <= 0.0:
        return
    var neutral: Basis = foot.global_basis.orthonormalized()
    var flat := Basis(Quaternion(neutral.y,Vector3.UP))*neutral
    var parent: Node3D = foot.get_parent_node_3d()
    if parent == null:
        return
    var local: Quaternion = (parent.global_basis.orthonormalized().inverse()*flat).get_rotation_quaternion()
    foot.quaternion = bind.slerp(local,weight).normalized()

# Use a reachable footprint for both the sampled WAIT and the planners.
# The old rear ankle lies well behind the maximum grounded reach once
# the tilted boot is made horizontal. Keep the stance and its handedness.
func _standard_stance_point(hip: Vector3, ankle: Vector3) -> Vector3:
    if _planning_ready_stance:
        return ankle
    var flat := Vector2(ankle.x-hip.x,ankle.z-hip.z).limit_length(0.32)
    return Vector3(hip.x+flat.x,ankle.y,hip.z+flat.y)

# WAIT and the turn planner use a common baseline: the original ankle
# pivot plus its flat sole offset. Do not first ground the tilted bind
# shoe and then move the entire rig again for the leveled shoe.
func _align_standard_idle_baseline(weight: float = 1.0) -> bool:
    if _planning_ready_stance:
        # The legs already hold the greatsword's stance; only its height is left.
        position.y = lerpf(position.y, float(_heavy_ready.root_y), clampf(weight, 0.0, 1.0))
        return true
    var wearer: Node3D = get_parent_node_3d()
    if wearer == null or absf(wearer.global_position.y) > 0.05:
        return false
    var offsets: Dictionary = equipment_handler.call("get_active_flat_sole_offsets")
    if not offsets.has("L") or not offsets.has("R"):
        return false
    var lowest: float = INF
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var foot: Node3D = chain[5]
        if not is_instance_valid(foot):
            continue
        var side: String = "L" if foot.name == &"Foot_L" else "R"
        lowest = minf(lowest,foot.global_position.y+float(offsets[side]))
    if is_inf(lowest) or is_nan(lowest):
        return false
    position.y += (EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y-lowest)*clampf(weight,0.0,1.0)
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var foot: Node3D = chain[5]
        var hip: Node3D = chain[0]
        if not is_instance_valid(foot):
            continue
        var side: String = "L" if foot.name == &"Foot_L" else "R"
        var goal: Transform3D = foot.global_transform
        goal.origin = _standard_stance_point(hip.global_position,goal.origin)
        goal.origin.y = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y-float(offsets[side])
        _solve_v107_standard_foot(foot,goal)
    return true

# Evaluate a fixed-length Standard leg in its legal local parameter space:
# a thigh swing vector perpendicular to the bind link, and one knee angle.
# This is pure FK; no live joint is written during derivative evaluation.
func _standard_clearance_fk(chain: Array, swing_vector: Vector3, knee_angle: float) -> Vector3:
    var thigh: Node3D = chain[0]
    var knee: Node3D = chain[1]
    var thigh_bind: Quaternion = chain[2]
    var knee_bind: Quaternion = chain[3]
    var foot: Node3D = chain[5]
    var parent: Node3D = thigh.get_parent_node_3d()
    var swing: Quaternion = Quaternion.IDENTITY
    if swing_vector.length_squared() > 0.0000000001:
        swing = Quaternion(swing_vector.normalized(),swing_vector.length())
    var bend: Quaternion = knee_bind*Quaternion(Vector3.RIGHT,knee_angle)
    var endpoint: Vector3 = knee.position+bend*(knee.scale*foot.position)
    return thigh.global_position+parent.global_basis*((thigh_bind*swing)*(thigh.scale*endpoint))

# Only remove residual penetration, or align a deliberately stationary
# idle shoe. Use a small damped local correction about the existing pose,
# not another exact inverse-kinematic branch selection. Keep the XZ target,
# knee branch, zero thigh twist and original bone lengths.
func _fit_standard_contact_height(foot: Node3D, correction: float) -> bool:
    if absf(correction) < 0.0005:
        return false
    for chain in _leg_hinge_constraints:
        if bool(chain[6]) or chain[5] != foot:
            continue
        var thigh: Node3D = chain[0]
        var knee: Node3D = chain[1]
        var thigh_bind: Quaternion = chain[2]
        var knee_bind: Quaternion = chain[3]
        var axis: Vector3 = chain[4]
        if thigh.get_parent_node_3d() == null or knee.get_parent() != thigh or foot.get_parent() != knee:
            return false
        var q: Quaternion = (thigh_bind.inverse()*thigh.quaternion).normalized()
        q = (q*_leg_axis_twist(q,axis).inverse()).normalized()
        if q.w < 0.0:
            q = -q
        var swing_vector := Vector3.ZERO
        if q.get_angle() > 0.00001:
            swing_vector = q.get_axis()*q.get_angle()
        swing_vector -= axis*swing_vector.dot(axis)
        var knee_q: Quaternion = _leg_axis_twist((knee_bind.inverse()*knee.quaternion).normalized(),Vector3.RIGHT)
        var knee_angle: float = wrapf(2.0*atan2(knee_q.x,knee_q.w),-PI,PI)
        var source_swing: Vector3 = swing_vector
        var source_knee: float = knee_angle
        var tangent: Vector3 = axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
        var bitangent: Vector3 = axis.cross(tangent).normalized()
        # The maximum-extension angle separates the two hinge branches.
        var lower: Vector3 = knee.scale*foot.position
        var radial: Vector3 = lower-Vector3.RIGHT*lower.x
        var upper: Vector3 = knee_bind.inverse()*knee.position
        var extension: float = atan2(upper.dot(Vector3.RIGHT.cross(radial)),upper.dot(radial))
        extension = source_knee+wrapf(extension-source_knee,-PI,PI)
        var branch_sign: float = signf(source_knee-extension)
        var source_pos: Vector3 = _standard_clearance_fk(chain,swing_vector,knee_angle)
        var target: Vector3 = source_pos+Vector3.UP*correction
        const EPS: float = 0.001
        const DAMP: float = 0.0049
        # Two bounded DLS updates. They remain continuous even for a nearly
        # straight knee and never select the other inverse solution.
        for iteration in range(2):
            var base: Vector3 = _standard_clearance_fk(chain,swing_vector,knee_angle)
            var error: Vector3 = target-base
            if error.length_squared() < 0.00000025:
                break
            var j0: Vector3 = (_standard_clearance_fk(chain,swing_vector+tangent*EPS,knee_angle)-base)/EPS
            var j1: Vector3 = (_standard_clearance_fk(chain,swing_vector+bitangent*EPS,knee_angle)-base)/EPS
            var j2: Vector3 = (_standard_clearance_fk(chain,swing_vector,knee_angle+EPS)-base)/EPS
            var jac := Basis(j0,j1,j2)
            var normal: Basis = jac*jac.transposed()
            normal.x += Vector3(DAMP,0.0,0.0)
            normal.y += Vector3(0.0,DAMP,0.0)
            normal.z += Vector3(0.0,0.0,DAMP)
            if absf(normal.determinant()) < 0.00000001:
                break
            var step: Vector3 = jac.transposed()*(normal.inverse()*error)
            var next_swing: Vector3 = source_swing+(swing_vector+tangent*step.x+bitangent*step.y-source_swing).limit_length(deg_to_rad(6.0))
            next_swing -= axis*next_swing.dot(axis)
            var next_knee: float = source_knee+clampf(knee_angle+step.z-source_knee,-deg_to_rad(9.0),deg_to_rad(9.0))
            if branch_sign != 0.0 and (next_knee-extension)*branch_sign < 0.0:
                next_knee = extension
            var next_pos: Vector3 = _standard_clearance_fk(chain,next_swing,next_knee)
            if next_pos.distance_squared_to(target) >= error.length_squared():
                break
            swing_vector = next_swing
            knee_angle = next_knee
        if (swing_vector-source_swing).length_squared() < 0.0000000001 and absf(knee_angle-source_knee) < 0.00001:
            return false
        var final_swing := Quaternion.IDENTITY
        if swing_vector.length_squared() > 0.0000000001:
            final_swing = Quaternion(swing_vector.normalized(),swing_vector.length())
        thigh.quaternion = (thigh_bind*final_swing).normalized()
        knee.quaternion = (knee_bind*Quaternion(Vector3.RIGHT,knee_angle)).normalized()
        return true
    return false

# Foot-height authority belongs to the sampled gait or planned START/STOP/
# turn targets. This final pass changes the ankle attitude, not the planned
# height: no pull-down of a swing shoe, no second exact leg IK, and no
# reactive whole-rig lift. Correct only actual residual floor penetration
# using the bounded local clearance solve. A stationary idle is the sole
# exception, since both feet are intentionally on the ground.
func _apply_standard_ankle_contact_pose(force_idle: bool,
        planned_contact: Vector2 = Vector2(-1.0,-1.0),
        planned_mix: Vector2 = Vector2.ONE, idle_join: float = 0.0) -> Dictionary:
    _lock_standard_locomotion_ankles()
    var has_plan: bool = planned_contact.x >= 0.0 and planned_contact.y >= 0.0
    var idle_weight: float = 1.0 if force_idle else clampf(idle_join,0.0,1.0)
    standard_ankle_contact_weights = Vector2.ZERO
    var wearer: Node3D = get_parent_node_3d()
    if wearer == null or absf(wearer.global_position.y) > 0.05:
        return {}
    var offsets: Dictionary = equipment_handler.call("get_active_flat_sole_offsets")
    if not offsets.has("L") or not offsets.has("R"):
        return equipment_handler.call("get_active_foot_heights")
    var feet: Dictionary = {}
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var foot: Node3D = chain[5]
        if is_instance_valid(foot):
            feet["L" if foot.name == &"Foot_L" else "R"] = foot
    if feet.size() != 2:
        return {}
    var floor_y: float = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
    for side in ["L", "R"]:
        var foot: Node3D = feet[side]
        var flat_gap: float = foot.global_position.y+float(offsets[side])-floor_y
        var weight: float = 1.0 if force_idle else 1.0-smoothstep(0.005,0.065,flat_gap)
        var index: int = 0 if side == "L" else 1
        if has_plan and not force_idle:
            weight = lerpf(weight,clampf(planned_contact[index],0.0,1.0),clampf(planned_mix[index],0.0,1.0))
        # A low pivot has too little room for the full neutral boot to
        # rotate. Reserve clearance while rolling off and before touchdown.
        var tilt: float = foot.global_basis.y.angle_to(Vector3.UP)
        var available: float = maxf(0.0,flat_gap-0.006)
        # 重装の靴はつま先が長い(足首から約0.53m)。同じ傾きでも、より高く上がるまで底を水平に保つ。
        var heavy_boot := get_equipment_selection("legs") == ModularArmor.R07 or bool((ModularArmor.Rabbit.SETS.get(get_equipment_selection("legs"), {}) as Dictionary).get("big_boot", false))
        var roll: float = available / maxf(0.001,(HB_TOE if heavy_boot else 0.45)*tilt)
        # A has a longer toe than the two modular shoes.
        var release := (smoothstep(0.21,0.40,available) if standard_ankle_floor_set == "A"
            else smoothstep(HB_LOW,HB_HIGH,available) if heavy_boot
            else smoothstep(0.12,0.35,available))
        var free: float = lerpf(minf(roll,1.0),1.0,release)
        weight = maxf(weight,1.0-minf(free,smoothstep(0.0,0.12,available)))
        standard_ankle_contact_weights[index] = weight
        _standard_level_ankle(foot,weight)
        _present_heavy_boot(foot,index)
    var heights: Dictionary = equipment_handler.call("get_active_foot_heights")
    if not heights.has("L") or not heights.has("R"):
        return heights
    heights = _clear_heavy_boots(feet,heights,floor_y)
    var corrected: bool = false
    for side in ["L", "R"]:
        var gap: float = global_position.y+float(heights[side])-floor_y
        if is_inf(gap) or is_nan(gap):
            continue
        # No pull-down during a swing. Introduce the stationary WAIT
        # correction only during STOP's terminal pose handoff, so the
        # very next idle frame cannot suddenly enable a new Y correction.
        # The greatsword's ready stance is already placed: never pull it down.
        var correction: float = lerpf(maxf(0.0,-gap-0.001),-gap,0.0 if _heavy_boot_arrive != Vector2.ZERO else idle_weight)
        correction = clampf(correction,-0.025,0.06)
        var foot: Node3D = feet[side]
        var attitude := foot.global_basis
        if _fit_standard_contact_height(foot,correction):
            var index: int = 0 if side == "L" else 1
            _standard_level_ankle(foot,standard_ankle_contact_weights[index])
            if _heavy_boot_leave[index] > 0.0 or _heavy_boot_arrive[index] > 0.0:
                foot.global_basis = attitude
            corrected = true
    return equipment_handler.call("get_active_foot_heights") if corrected else heights


# Preserve locomotion ankle targets instead of projecting the solved IK pose
# and letting its downstream joints move. Both constraints are imposed in the
# same local-space solve; no limb translations or link stretching are added.
func _enforce_leg_hinge_constraints() -> void:
    # Preserve the authored WR05 ankle targets through the same constrained
    # swing-only hip / hinge-knee solve as the grounded locomotion rig.
    var heavy_stance := _heavy_stance()
    var locomotion: bool = (current_clip in RUN_CLIPS or current_clip == WAIT_CLIP
        or current_clip == BOOST_CLIP) and not step_playback and not combat_playback \
        and not guard_playback and not jump_playback and not damage_playback
    var bird_active: bool = equipment_handler != null \
        and str(equipment_handler.call("current_for", "legs")) == "C"
    var lower := get_equipment_selection("legs")
    for chain in _leg_hinge_constraints:
        var thigh: Node3D = chain[0]
        var knee: Node3D = chain[1]
        var thigh_bind: Quaternion = chain[2]
        var knee_bind: Quaternion = chain[3]
        var axis: Vector3 = chain[4]
        var foot: Node3D = chain[5]
        # R71 C is already a hinge-constrained, continuity-filtered source.
        # Do not solve the same ankle target again: the two-bone branch can
        # select a drastically different swing from quantization or blending.
        if bool(chain[6]) and bird_dynamic_written:
            continue
        if bool(chain[6]) and _bird_r71_run():
            var source_thigh: Quaternion = (thigh_bind.inverse()*thigh.quaternion).normalized()
            var swing_only: Quaternion = (source_thigh*_leg_axis_twist(source_thigh,axis).inverse()).normalized()
            if swing_only.w < 0.0:
                swing_only = -swing_only
            var angle: float = swing_only.get_angle()
            if angle > 0.000001:
                var rv: Vector3 = swing_only.get_axis()*angle
                rv.x = clampf(rv.x,deg_to_rad(-48.0),deg_to_rad(115.0))
                rv.z = clampf(rv.z,deg_to_rad(-38.0),deg_to_rad(38.0))
                rv -= axis*rv.dot(axis)
                swing_only = Quaternion(rv.normalized(),rv.length()) if rv.length_squared() > 0.00000001 else Quaternion.IDENTITY
            else:
                swing_only = Quaternion.IDENTITY
            var source_knee: Quaternion = _leg_axis_twist((knee_bind.inverse()*knee.quaternion).normalized(),Vector3.RIGHT)
            var bend: float = clampf(wrapf(2.0*atan2(source_knee.x,source_knee.w),-PI,PI),deg_to_rad(-112.0),deg_to_rad(-2.0))
            thigh.quaternion = (thigh_bind*swing_only).normalized()
            knee.quaternion = (knee_bind*Quaternion(Vector3.RIGHT,bend)).normalized()
            continue
        # 付け根から外へ開いた脚は、標準の脚の寸法で関節の角度を決める。足の位置は最後に背丈の比で写す(sera_split_joints の _scaled_foot)。
        var stand_in: bool = not locomotion and bool(LONG_LEGS.get(lower, {}).get("retarget", false)) and is_instance_valid(foot)
        var own_links := [knee.position, foot.position if stand_in else Vector3.ZERO]
        if stand_in:
            var mark := "L" if foot.name == &"Foot_L" else "R"
            knee.position = ModularArmor.LEG_BIND["LowerLeg_" + mark]
            foot.position = ModularArmor.LEG_BIND["Foot_" + mark]
        # 溜めながら飛んで脚がなびく間は、なびく前の脚で角度を決めてから、その分をまとめて足す。なびいた後で決めると、解が切り替わる所で脚が跳ねる
        var trailing: Quaternion = twin_arms.leg_trail() if heavy_stance and heavy_sword == twin_arms else Quaternion.IDENTITY
        if trailing != Quaternion.IDENTITY:
            thigh.quaternion = (trailing.inverse() * thigh.quaternion).normalized()
        var preserve_goal: bool = (locomotion or heavy_stance) and bool(chain[6]) == bird_active and is_instance_valid(foot)
        var goal: Transform3D = Transform3D.IDENTITY
        if preserve_goal:
            goal = foot.global_transform
        var thigh_delta: Quaternion = (thigh_bind.inverse() * thigh.quaternion).normalized()
        var thigh_twist: Quaternion = _leg_axis_twist(thigh_delta, axis)
        var thigh_swing: Quaternion = (thigh_delta * thigh_twist.inverse()).normalized()
        var knee_delta: Quaternion = (knee_bind.inverse() * knee.quaternion).normalized()
        var knee_twist: Quaternion = _leg_axis_twist(knee_delta, Vector3.RIGHT)
        # Already legal poses need no new IK. Still remove rounding residuals.
        # A quantized/interpolated Standard key can have a tiny illegal
        # component. Project it out, but do not run inverse IK just to
        # compensate sub-degree rounding noise (especially near extension).
        var solve_threshold: float = 0.0000000001
        if locomotion and not bool(chain[6]) and _standard_ankle_contact_enabled():
            solve_threshold = 0.00000076 # approximately 0.1 degree
        var changed: bool = Vector3(thigh_twist.x, thigh_twist.y, thigh_twist.z).length_squared() > solve_threshold \
            or Vector2(knee_delta.y, knee_delta.z).length_squared() > solve_threshold
        thigh.quaternion = (thigh_bind * thigh_swing).normalized()
        knee.quaternion = (knee_bind * knee_twist).normalized()
        if preserve_goal and changed:
            _fit_hinge_ankle_goal(chain, goal, thigh_swing, knee_twist)
            if heavy_stance:
                var boot := foot.quaternion
                foot.global_basis = goal.basis
                foot.quaternion = boot.slerp(foot.quaternion, heavy_sword.planted_weight())
            else:
                # Preserve authored toe angle or the slide solver's leveled outsole.
                foot.global_basis = goal.basis
        if trailing != Quaternion.IDENTITY:
            thigh.quaternion = (trailing * thigh.quaternion).normalized()
        if stand_in:
            knee.position = own_links[0]
            foot.position = own_links[1]


# The convex hull preserves the exact minimum of rigid sword vertices in any
# direction. Sample only its support vertices, not the full render mesh.
func _wr05_min_blade_world_y() -> float:
    var blade: MeshInstance3D = heavy_sword.sword
    if not is_instance_valid(blade) or blade.mesh == null:
        return INF
    if _wr05_blade_hull.is_empty() or _wr05_hull_mesh != blade.mesh:
        _wr05_hull_mesh = blade.mesh
        var hull: ConvexPolygonShape3D = blade.mesh.create_convex_shape(true, false)
        if hull != null:
            _wr05_blade_hull = hull.points
    var lowest: float = INF
    var blade_space := blade.global_transform
    for point in _wr05_blade_hull:
        lowest = minf(lowest, (blade_space * point).y)
    return lowest


# Preserve ground clearance without lifting the actor, changing the hilt's
# tracked height, or touching any attack-key direction.
func _wr05_keep_recovery_blade_clear() -> void:
    if heavy_sword.weight <= 0.00001 or heavy_sword.weight >= 0.99999:
        return
    var floor_y: float = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y + 0.004
    for _attempt in range(2):
        var need: float = floor_y - _wr05_min_blade_world_y()
        if need <= 0.0:
            return
        var blade: Node3D = heavy_sword.sword
        var pitch := blade.global_basis.z.cross(Vector3.UP).normalized()
        if pitch.length_squared() < 0.0001:
            return
        blade.global_basis = Basis(pitch, clampf(need*0.70,0.0,0.23)) * blade.global_basis
        heavy_sword.fit_grasp(1.0)


# Passive landing only; the arms retain the independent recovery's pose.
# Release the temporary foot fit into the existing steady neutral support.
func _settle_wr05_supported(soles: Dictionary, support_sole: float) -> void:
    if not soles.has("L") or not soles.has("R") or combat_playback or jump_playback:
        return
    var u: float = heavy_sword.return_progress
    if u <= 0.00001:
        return
    var landing_fit: float = 1.0 - smoothstep(0.78, 1.0, heavy_sword.weight)
    if landing_fit <= 0.00001:
        return
    var phase: float = smoothstep(0.0, 1.0, u) * landing_fit
    var plant: float = smoothstep(0.20, 1.0, u) * landing_fit
    var air: float = heavy_sword.clearance()
    var floor_y: float = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
    var blade_at_rest: float = _wr05_min_blade_world_y() - air
    if not is_finite(blade_at_rest):
        return
    var bird := str(equipment_handler.call("current_for", "legs")) == "C"
    var chains: Array = []
    var required_hip_drop: float = 0.0
    for chain in _leg_hinge_constraints:
        var boot: Node3D = chain[5]
        if bool(chain[6]) != bird or not is_instance_valid(boot):
            continue
        var side: String = "L" if str(boot.name).ends_with("_L") else "R"
        var thigh: Node3D = chain[0]
        var knee: Node3D = chain[1]
        var hip := thigh.global_position
        var ankle := boot.global_position
        var gap: float = float(soles[side]) - support_sole
        var reach: float = hip.distance_to(knee.global_position) + knee.global_position.distance_to(ankle) - 0.035
        var planar := Vector2(ankle.x-hip.x, ankle.z-hip.z).length()
        # Give the longer swinging legs a small lateral recovery allowance.
        # Shorten the visible-root descent only as far as the blade permits.
        var lateral: float = maxf(0.0, planar - (0.075 if gap > 0.03 else 0.0))
        var vertical: float = sqrt(maxf(0.0, reach*reach-lateral*lateral))
        required_hip_drop = maxf(required_hip_drop, maxf(0.0, hip.y - ankle.y + gap - vertical))
        chains.append([chain, side, gap, thigh.quaternion, knee.quaternion, boot.quaternion])
    if chains.size() != 2:
        return
    # Stopping the downward translation at the blade plane is not a re-lift:
    # no pitch/angle changes and clearance remains bounded by the exit key.
    var blade_room: float = blade_at_rest - floor_y - 0.0025
    var extra: float = -minf(clampf(required_hip_drop,0.0,0.09), blade_room) * phase
    # Maintain an existing launch if no requested root correction is safe.
    var start_air: float = float(HeavySword.Data.HEIGHT_MM[roundi(heavy_sword.frame)]) * 0.001
    extra = minf(extra, maxf(0.0, start_air-air))
    position.y += extra
    for entry in chains:
        var chain: Array = entry[0]
        var thigh: Node3D = chain[0]
        var knee: Node3D = chain[1]
        var boot: Node3D = chain[5]
        var gap: float = entry[2]
        if absf(extra) <= 0.0001 and gap <= 0.004:
            continue
        var target := boot.global_transform
        target.origin.y -= maxf(0.0,gap-0.002)*plant+extra
        var hip := thigh.global_position
        var reach := hip.distance_to(knee.global_position) + knee.global_position.distance_to(boot.global_position) - 0.013
        var y: float = target.origin.y-hip.y
        var planar: float = sqrt(maxf(0.0,reach*reach-y*y))
        var lateral := Vector2(target.origin.x-hip.x,target.origin.z-hip.z)
        if lateral.length() > planar and planar > 0.0:
            var inward := lateral.limit_length(maxf(planar,lateral.length()-0.15*plant))
            target.origin.x = hip.x+inward.x
            target.origin.z = hip.z+inward.y
        var upper_ref := ((chain[2] as Quaternion).inverse()*thigh.quaternion).normalized()
        var knee_ref := ((chain[3] as Quaternion).inverse()*knee.quaternion).normalized()
        _fit_hinge_ankle_goal(chain,target,upper_ref,knee_ref,true)
        boot.global_basis = target.basis


# Solve the knee angle from the desired hip-ankle distance. Unlike the old
# free-rotation IK followed by projection, this uses the hinge geometry
# itself. Then find a pure swing mapping the local endpoint to the target.
# Single bounded C solve for planted turn/start/stop goals. Use the negative
# knee branch, with rate-limited local swing and no axial thigh rotation.
func _fit_bird_dynamic_goal(foot: Node3D, goal: Transform3D, previous: Array[Quaternion], delta: float) -> Array:
    for chain in _leg_hinge_constraints:
        if not bool(chain[6]) or chain[5] != foot:
            continue
        var thigh: Node3D = chain[0]
        var knee: Node3D = chain[1]
        var thigh_bind: Quaternion = chain[2]
        var knee_bind: Quaternion = chain[3]
        var axis: Vector3 = chain[4]
        var start_thigh: Quaternion = previous[0] if previous.size() == 2 else thigh.quaternion
        var start_knee: Quaternion = previous[1] if previous.size() == 2 else knee.quaternion
        var source: Quaternion = (thigh_bind.inverse()*start_thigh).normalized()
        source = (source*_leg_axis_twist(source,axis).inverse()).normalized()
        # Negative branch reference ensures a reverse joint, even close to straight.
        _fit_hinge_ankle_goal(chain,goal,source,Quaternion(Vector3.RIGHT,deg_to_rad(-75.0)))
        var swing: Quaternion = (thigh_bind.inverse()*thigh.quaternion).normalized()
        swing = (swing*_leg_axis_twist(swing,axis).inverse()).normalized()
        if swing.w < 0.0:
            swing = -swing
        var angle: float = swing.get_angle()
        var rv: Vector3 = swing.get_axis()*angle if angle > 0.000001 else Vector3.ZERO
        rv.x = clampf(rv.x,deg_to_rad(-48.0),deg_to_rad(115.0))
        rv.z = clampf(rv.z,deg_to_rad(-38.0),deg_to_rad(38.0))
        rv -= axis*rv.dot(axis)
        swing = Quaternion(rv.normalized(),rv.length()) if rv.length_squared() > 0.00000001 else Quaternion.IDENTITY
        var bend: Quaternion = _leg_axis_twist((knee_bind.inverse()*knee.quaternion).normalized(),Vector3.RIGHT)
        var knee_angle: float = clampf(wrapf(2.0*atan2(bend.x,bend.w),-PI,PI),deg_to_rad(-112.0),deg_to_rad(-2.0))
        var old_bend: Quaternion = _leg_axis_twist((knee_bind.inverse()*start_knee).normalized(),Vector3.RIGHT)
        var old_angle: float = clampf(wrapf(2.0*atan2(old_bend.x,old_bend.w),-PI,PI),deg_to_rad(-112.0),deg_to_rad(-2.0))
        var max_step: float = deg_to_rad(540.0)*clampf(delta,0.0,0.10)
        var amount: float = minf(1.0,max_step/maxf(source.angle_to(swing),0.00001))
        var stable: Quaternion = source.slerp(swing,amount).normalized()
        stable = (stable*_leg_axis_twist(stable,axis).inverse()).normalized()
        thigh.quaternion = (thigh_bind*stable).normalized()
        knee.quaternion = (knee_bind*Quaternion(Vector3.RIGHT,move_toward(old_angle,knee_angle,max_step))).normalized()
        foot.global_basis = goal.basis.orthonormalized()
        return [thigh.quaternion,knee.quaternion]
    return []

func _fit_hinge_ankle_goal(chain: Array, goal: Transform3D, reference: Quaternion,
        knee_reference: Quaternion, preserve_bend: bool = false) -> void:
    var thigh: Node3D = chain[0]
    var knee: Node3D = chain[1]
    var thigh_bind: Quaternion = chain[2]
    var knee_bind: Quaternion = chain[3]
    var twist_axis: Vector3 = chain[4]
    var foot: Node3D = chain[5]
    var parent: Node3D = thigh.get_parent_node_3d()
    if parent == null or knee.get_parent() != thigh or foot.get_parent() != knee:
        return
    # Rigid links use unit (or uniform positive) thigh scale. Keep constraints
    # on unexpected nonuniform animation scales instead of distorting joints.
    var uniform_scale: float = thigh.scale.x
    if uniform_scale <= 0.000001 or absf(thigh.scale.y - uniform_scale) > 0.00001 \
            or absf(thigh.scale.z - uniform_scale) > 0.00001:
        return
    if absf(parent.global_basis.determinant()) < 0.000001:
        return
    var target: Vector3 = thigh_bind.inverse() * (parent.global_basis.inverse() \
        * (goal.origin - thigh.global_position)) / uniform_scale
    var upper: Vector3 = knee.position
    var lower: Vector3 = foot.position * knee.scale
    if target.length_squared() < 0.000001 or upper.length_squared() < 0.000001 \
            or lower.length_squared() < 0.000001:
        return
    var upper_in_hinge: Vector3 = knee_bind.inverse() * upper
    var parallel: Vector3 = Vector3.RIGHT * lower.x
    var radial: Vector3 = lower - parallel
    var tangent: Vector3 = Vector3.RIGHT.cross(radial)
    var c: float = upper_in_hinge.dot(radial)
    var d: float = upper_in_hinge.dot(tangent)
    var amplitude: float = sqrt(c * c + d * d)
    if amplitude < 0.00000001:
        return
    var fixed: float = upper.length_squared() + lower.length_squared() \
        + 2.0 * upper_in_hinge.dot(parallel)
    var phase: float = atan2(d, c)
    # Clamp impossible reaches to the rigid hinge's reachable distance.
    var arc: float = acos(clampf((target.length_squared() - fixed) / (2.0 * amplitude), -1.0, 1.0))
    var current: float = wrapf(2.0 * atan2(knee_reference.x, knee_reference.w), -PI, PI)
    var plus: float = wrapf(phase + arc - current, -PI, PI)
    var minus: float = wrapf(phase - arc - current, -PI, PI)
    # Standard travel always bends toward the same side of full extension.
    # Other rigs and clips retain the branch closest to the source.
    var angle: float = phase - arc
    if preserve_bend:
        var branch: float = signf(wrapf(current - phase, -PI, PI))
        if absf(branch) < 0.00001:
            branch = -1.0
        angle = phase + branch * arc
        angle = current + wrapf(angle-current,-PI,PI)
        if current * angle < 0.0:
            angle = signf(current) * minf(absf(current), deg_to_rad(5.0))
    elif bool(chain[6]) or not _standard_ankle_contact_enabled():
        angle = current + (plus if absf(plus) <= absf(minus) else minus)
    var hinge := Quaternion(Vector3.RIGHT, angle)
    var endpoint: Vector3 = upper + knee_bind * (hinge * lower)
    if endpoint.length_squared() < 0.000001:
        return
    var direction: Vector3 = target.normalized()
    var q0 := Quaternion(endpoint.normalized(), direction)
    # All rotations mapping endpoint to direction lie on this quaternion
    # circle. Choose the combination whose vector part is orthogonal to the
    # thigh long axis (exactly zero added thigh twist).
    var q1: Quaternion = Quaternion(direction.x, direction.y, direction.z, 0.0) * q0
    var p: float = Vector3(q0.x, q0.y, q0.z).dot(twist_axis)
    var q: float = Vector3(q1.x, q1.y, q1.z).dot(twist_axis)
    var alpha: float = q
    var beta: float = -p
    if alpha * alpha + beta * beta < 0.000000000001:
        # At the underdetermined swing singularity use the closest source
        # orientation in the solution circle, not an arbitrary 180-degree roll.
        alpha = q0.dot(reference)
        beta = q1.dot(reference)
        if alpha * alpha + beta * beta < 0.000000000001:
            alpha = 1.0
            beta = 0.0
    var swing := Quaternion(q0.x * alpha + q1.x * beta, q0.y * alpha + q1.y * beta,
        q0.z * alpha + q1.z * beta, q0.w * alpha + q1.w * beta).normalized()
    # Numerical cleanup also keeps the singular branch strictly swing-only.
    swing = (swing * _leg_axis_twist(swing, twist_axis).inverse()).normalized()
    thigh.quaternion = (thigh_bind * swing).normalized()
    knee.quaternion = (knee_bind * hinge).normalized()


# Dedicated normal sword profile. Do not inherit old procedural branch overlays
# and do not run inside the cinematic/static exhibition adapters.
func normal_n04_enabled() -> bool:
    return bool(get_meta("sera_combat_neck_fit", false)) and bool(get_meta("normal_n04_enabled", true))


func _normal_sword_visual_enabled() -> bool:
    if equipment_handler==null or not _normal_sword_bank.has(current_clip):return false
    if lance_motion.owns(current_clip, get_equipment_selection("weapon_r")):return false
    if _rapier_equipped() and rapier_motion.has_clip(current_clip):return false
    if ModularArmor.sword_motion_set(str(equipment_handler.call("current_for","weapon_r"))) not in ["A","AMB"]:return false
    if not ModularArmor.uses_standard_legs(str(equipment_handler.call("current_for","legs"))):return false
    if current_clip==BASH_CLIP and str(equipment_handler.call("current_for","weapon_l"))=="NONE":return false
    return true

# S04 has a forward-set knee and a longer heel link. Redistribute flexion
# around its local hinge, preserving the ankle pitch. Fade to zero at full
# extension, and do not reapply the correction to the outgoing blend pose.
func _fit_s04_stride(weight: float) -> void:
    for chain in _leg_hinge_constraints:
        if bool(chain[6]):
            continue
        var thigh: Node3D = chain[0]
        var shin: Node3D = chain[1]
        var foot: Node3D = chain[5]
        if not is_instance_valid(foot):
            continue
        var q: Quaternion = (chain[3] as Quaternion).inverse() * shin.quaternion
        var bend := -wrapf(2.0 * atan2(q.x, q.w), -PI, PI)
        var fit := weight * smoothstep(0.03, 0.93, bend)
        thigh.rotate_object_local(Vector3.RIGHT, -0.151 * fit)
        shin.rotate_object_local(Vector3.RIGHT, 0.267 * fit)
        foot.quaternion = Quaternion(Vector3.RIGHT, -0.116 * fit) * foot.quaternion

# Evaluate the forearm segment against the padded chest shell in chest
# space. Rotate at the upper joint, carrying the hand socket and its item.
func _clear_s04_chest() -> void:
    var chest: Node3D = _normal_sword_nodes.get("Chest")
    if not is_instance_valid(chest):
        return
    var to_chest := chest.global_transform.affine_inverse()
    for side in ["L", "R"]:
        var arm: Node3D = _normal_sword_nodes.get("UpperArm_" + side)
        var elbow: Node3D = _normal_sword_nodes.get("Forearm_" + side)
        var wrist: Node3D = _normal_sword_nodes.get("Hand_" + side)
        if not is_instance_valid(arm) or not is_instance_valid(elbow) or not is_instance_valid(wrist):
            continue
        var outward := -1.0 if side == "L" else 1.0
        var base := to_chest * arm.global_position
        var start := to_chest * elbow.global_position
        var end := to_chest * (wrist.global_transform * Vector3(outward * 0.08, 0.0, 0.0))
        var center := Vector3(0.0, 0.035, 0.0)
        var radii := Vector3(0.576, 0.55, 0.495)
        var segment := (end - start) / radii
        var u := clampf(((center - start) / radii).dot(segment) / maxf(segment.length_squared(), 0.0001), 0.0, 1.0)
        var point := start.lerp(end, u)
        var depth := 1.0 - ((point - center) / radii).length()
        # The two high round housings protrude beyond the main breastplate.
        var pod := Vector3(0.365 * outward, 0.35, 0.065)
        var elbow_depth := 0.225 - start.distance_to(pod)
        var pod_mix := smoothstep(-0.02, 0.02, elbow_depth - depth * 0.76)
        point = point.lerp(start, pod_mix)
        depth = maxf(depth, elbow_depth / 0.76)
        if depth <= 0.0:
            continue
        var push := Vector3(outward, 0.0, lerpf(-1.35, 0.8, smoothstep(0.0, 0.14, point.z))).normalized()
        if elbow_depth > 0.0:
            push = push.lerp(Vector3(outward, 0.0, 0.0), smoothstep(0.0, 0.05, elbow_depth)).normalized()
        var from_chest := arm.get_parent_node_3d().global_basis.inverse() * chest.global_basis
        var source := from_chest * (point - base)
        var target := source + from_chest * push * minf(0.36, depth * 0.76)
        if source.length_squared() < 0.0001 or target.length_squared() < 0.0001:
            continue
        var correction := Quaternion(source.normalized(), target.normalized())
        arm.quaternion = (correction * arm.quaternion).normalized()

# B14 hangs its binders at rest and folds them inward on the run. While it is
# worn, a run keeps the arms in one carried pose instead of swinging them.
func _rapier_equipped() -> bool:
    return equipment_handler != null and get_equipment_selection("weapon_r") in ModularArmor.RAPIERS


func _present_lance(delta: float) -> void:
    if equipment_handler == null:
        return
    # アストラ機は膝が前へ高く上がる。ほかの武器でも、盾を持って走る間は盾の腕を構えたままにする。
    var lance := get_equipment_selection("weapon_r") in ModularArmor.LANCES
    var rapier := _rapier_equipped()
    if not lance and not rapier and (get_equipment_selection("legs") != ModularArmor.AST or Blowback.playing(current_clip) or equipment_handler.split_joints.shield_disc().is_empty()):
        return
    var free := not combat_playback and not step_playback and not damage_playback and not jump_playback \
        and not guard_playback and current_clip not in [GUARD_CLIP, GUARD_REACTION_CLIP]
    var kind := ""
    if free and current_clip in RUN_CLIPS:
        kind = "run" if run_direction_smoothed.y > 0.7 else ("left" if run_direction_smoothed.x < -0.4 else "strafe")
    elif free and current_clip in BOOST_CLIPS:
        kind = "boost"
    elif free and current_clip == WAIT_CLIP:
        kind = "idle"
    elif damage_playback:
        kind = "hit"
    elif jump_playback or step_playback:
        kind = "air"
    if rapier:
        rapier_motion.carry(self, _normal_sword_nodes, kind, current_clip in COMBO_RECOVERY.CLIPS, 0.0 if combat_paused else delta)
        return
    lance_motion.carry(self, _normal_sword_nodes, kind, current_clip in COMBO_RECOVERY.CLIPS, 0.0 if combat_paused else delta, lance, get_equipment_selection("arms"))


func _present_krg_pack(delta: float) -> void:
    if equipment_handler == null:
        return
    var pack: RefCounted = equipment_handler.krg_pack
    var free := not combat_playback and not step_playback and not damage_playback and not jump_playback
    if equipment_handler.crw_cape.worn():
        var kind := "strike" if combat_playback else ("air" if step_playback or jump_playback or damage_playback else ("rest" if current_clip not in RUN_CLIPS else ("boost" if locomotion_mode in ["boost", "boost_grace"] else "run")))
        equipment_handler.crw_cape.advance(delta, kind)
    var guarding := guard_playback or current_clip in [GUARD_CLIP, GUARD_REACTION_CLIP]
    var running: bool = free and not guarding and current_clip in RUN_CLIPS
    pack.advance(delta, guarding or (free and current_clip == WAIT_CLIP), running)
    if not pack.worn() or _heavy_equipped() or not _vespa_upper.is_empty() or guarding or not free \
            or current_clip not in RUN_CLIPS + [WAIT_CLIP]:
        return
    pack.hold_arms(_normal_sword_nodes, get_equipment_selection("weapon_r"),
        atan2(run_direction_smoothed.x, run_direction_smoothed.y), clip_time / maxf(float(animations[current_clip]["length"]), 0.001))


const MechSix = preload("res://scripts/sera_mech_six.gd")
const OWN_LEGS := {
    "RNG": {"bind": MechSix.SETS["RNG"]["bind"]["legs"], "boot": [0.0917, -0.2169, -0.2465, 0.1367],
        "tips": [Vector3(-0.0740, -0.2169, -0.2465), Vector3(-0.0362, -0.2117, -0.2454), Vector3(0.0260, -0.2088, -0.1563), Vector3(-0.0917, -0.2169, -0.1907), Vector3(0.0303, -0.2109, -0.0728), Vector3(-0.0109, -0.2149, 0.1367), Vector3(0.0069, -0.2139, 0.1363)]},
    "MNO": {"bind": MechSix.SETS["MNO"]["bind"]["legs"], "boot": [0.1613, -0.205, -0.366, 0.2267],
        "tips": [Vector3(-0.1526, -0.1968, -0.3471), Vector3(-0.0312, -0.1932, -0.3660), Vector3(-0.0036, -0.1906, -0.3658), Vector3(-0.1613, -0.2015, -0.3372), Vector3(0.0065, -0.1941, -0.3560), Vector3(-0.0402, -0.1980, -0.3559), Vector3(-0.0264, -0.2050, -0.3293), Vector3(0.0082, -0.1989, -0.3403), Vector3(-0.1597, -0.2041, -0.3235), Vector3(-0.1269, -0.2050, -0.3122), Vector3(0.0753, -0.2001, 0.2014), Vector3(0.0623, -0.2027, 0.1913), Vector3(0.0306, -0.1958, 0.2195), Vector3(0.0404, -0.1946, 0.2267), Vector3(0.0762, -0.1964, 0.2173), Vector3(0.0652, -0.1947, 0.2263)]},
    "SPK": {"bind": MechSix.SETS["SPK"]["bind"]["legs"], "boot": [0.1366, -0.2646, -0.306, 0.0844],
        "tips": [Vector3(-0.1349, -0.2646, -0.2623), Vector3(-0.0287, -0.2619, -0.3055), Vector3(0.0049, -0.2646, -0.3021), Vector3(-0.1149, -0.2539, -0.1433), Vector3(0.0171, -0.2343, -0.1406), Vector3(-0.0272, -0.2381, -0.0797), Vector3(-0.0682, -0.2162, -0.0578), Vector3(-0.0272, -0.2162, -0.0578), Vector3(0.0557, -0.0502, 0.0604), Vector3(-0.0401, -0.0099, 0.0844), Vector3(0.0559, -0.0138, 0.0843)]},
    "TAL": {"bind": MechSix.SETS["TAL"]["bind"]["legs"], "boot": [0.1453, -0.2503, -0.3386, 0.1592],
        "tips": [Vector3(-0.1425, -0.2503, -0.3386), Vector3(0.0276, -0.2503, -0.3251), Vector3(0.0973, -0.2467, -0.2705), Vector3(-0.1290, -0.2503, -0.3307), Vector3(-0.0015, -0.2503, 0.1530), Vector3(0.0132, -0.2503, 0.1592)]},
    "BLD": {"bind": MechSix.SETS["BLD"]["bind"]["legs"], "boot": [0.0863, -0.2789, -0.285, 0.0672],
        "tips": [Vector3(-0.0751, -0.2741, -0.2850), Vector3(-0.0460, -0.2753, -0.2831), Vector3(-0.0833, -0.2731, -0.2327), Vector3(0.0515, -0.2680, -0.0241), Vector3(-0.0515, -0.2685, 0.0670), Vector3(-0.0320, -0.2783, 0.0672), Vector3(0.0402, -0.2665, 0.0277), Vector3(0.0142, -0.2675, 0.0653)]},
    "WHL": {"bind": MechSix.SETS["WHL"]["bind"]["legs"], "boot": [0.0872, -0.1407, -0.2576, 0.1518],
        "tips": [Vector3(-0.0356, -0.1372, -0.2576), Vector3(0.0112, -0.1353, -0.2559), Vector3(-0.0629, -0.1381, 0.0851), Vector3(0.0218, -0.1407, 0.0538), Vector3(0.0598, -0.1338, 0.0605), Vector3(-0.0260, -0.1407, 0.0866), Vector3(0.0598, -0.1338, 0.0896), Vector3(-0.0632, -0.1280, 0.1121), Vector3(0.0208, -0.1307, 0.1157), Vector3(0.0599, -0.1226, 0.1165), Vector3(-0.0640, -0.1085, 0.1332), Vector3(0.0600, -0.1021, 0.1370), Vector3(-0.0653, -0.0823, 0.1450), Vector3(-0.0274, -0.0767, 0.1518), Vector3(0.0602, -0.0752, 0.1481)]},
    "KRG": {"bind": ModularArmor.KRG_LEG_BIND, "boot": [0.06, -0.234, -0.29, 0.15]},
    "AST": {"bind": ModularArmor.AST_LEG_BIND, "boot": [0.02, -0.2008, -0.190, 0.093]},
    "R07": {"bind": ModularArmor.R07_LEG_BIND, "boot": [0.22, -0.227, -0.517, 0.234],
        # 靴底の輪郭（左足。右足はxを反転）。先細りの大きな靴なので、箱の四隅では低く見積もりすぎる。
        "tips": [Vector3(-0.145, -0.226, -0.494), Vector3(0.073, -0.205, -0.512), Vector3(0.057, -0.226, -0.51),
            Vector3(0.22, -0.226, -0.074), Vector3(0.23, -0.226, 0.011), Vector3(-0.232, -0.226, -0.033), Vector3(-0.222, -0.226, 0.051),
            Vector3(0.165, -0.222, 0.181), Vector3(0.082, -0.211, 0.23), Vector3(-0.114, -0.207, 0.221), Vector3(-0.131, -0.222, 0.207)]},
    "MAR": {"bind": ModularArmor.MAR_LEG_BIND, "boot": [0.111, -0.2049, -0.297, 0.129],
        "tips": [Vector3(0.0638, -0.2049, 0.1229), Vector3(-0.0638, -0.2049, 0.1229), Vector3(-0.0922, -0.2049, 0.0615), Vector3(-0.1017, -0.2049, -0.0473), Vector3(-0.1064, -0.2049, -0.1466), Vector3(-0.0898, -0.2049, -0.2317), Vector3(-0.0473, -0.2049, -0.2837), Vector3(0.0473, -0.2049, -0.2837), Vector3(0.0898, -0.2049, -0.2317), Vector3(0.1064, -0.2049, -0.1466), Vector3(0.1017, -0.2049, -0.0473), Vector3(0.0922, -0.2049, 0.0615), Vector3(-0.0494, -0.1721, -0.2966), Vector3(0.0494, -0.1721, -0.2966), Vector3(0.0939, -0.1721, -0.2423), Vector3(0.1112, -0.1721, -0.1533), Vector3(0.1063, -0.1721, -0.0494), Vector3(0.0964, -0.1721, 0.0643), Vector3(0.0695, -0.1714, 0.1248), Vector3(-0.0667, -0.1721, 0.1285), Vector3(-0.0964, -0.1721, 0.0643), Vector3(-0.1063, -0.1721, -0.0494), Vector3(-0.1112, -0.1721, -0.1533), Vector3(-0.0939, -0.1721, -0.2423)]},
    "TWN": {"bind": ModularArmor.TWN_LEG_BIND, "boot": [0.125, -0.2048, -0.307, 0.1],
        "tips": [Vector3(0.0696, -0.2048, 0.0998), Vector3(-0.0744, -0.2048, 0.0998), Vector3(-0.0984, -0.2048, 0.0739), Vector3(-0.1248, -0.2048, -0.0776), Vector3(-0.1236, -0.2048, -0.1959), Vector3(-0.0984, -0.2048, -0.268), Vector3(-0.0624, -0.2048, -0.3031), Vector3(-0.0156, -0.2048, -0.3068), Vector3(0.0432, -0.2048, -0.3031), Vector3(0.0792, -0.2048, -0.268), Vector3(0.1044, -0.2048, -0.1959), Vector3(0.1056, -0.2048, -0.0776), Vector3(0.0936, -0.2048, 0.0739)]},
    "SUI": {"bind": ModularArmor.SUI_LEG_BIND, "boot": [0.06, -0.3, -0.332, 0.156]},
    "IVR": {"bind": ModularArmor.IVR_LEG_BIND, "boot": [0.09, -0.195, -0.294, 0.106],
        # 靴底の輪郭（左足。右足はxを反転）。二つに割れた先細りの靴なので、箱の四隅では低く見積もりすぎる。
        "tips": [Vector3(-0.0748, -0.1837, 0.1142), Vector3(0.0194, -0.1941, -0.2996), Vector3(0.042, 0.006, 0.098), Vector3(0.0736, -0.1819, -0.1779), Vector3(-0.0731, -0.1938, 0.0875), Vector3(-0.1072, -0.1793, 0.0818), Vector3(-0.1027, -0.1702, 0.1142), Vector3(-0.0587, -0.1922, -0.2099), Vector3(-0.0702, -0.1879, 0.1085), Vector3(-0.0312, -0.1941, -0.2738)]},
    "RBA": {"bind": ModularArmor.Rabbit.SETS["RBA"]["legs"], "boot": ModularArmor.Rabbit.SETS["RBA"]["boot"], "tips": ModularArmor.Rabbit.SETS["RBA"]["tips"]},
    "RBC": {"bind": ModularArmor.Rabbit.SETS["RBC"]["legs"], "boot": ModularArmor.Rabbit.SETS["RBC"]["boot"], "tips": ModularArmor.Rabbit.SETS["RBC"]["tips"]},
    "RBD": {"bind": ModularArmor.Rabbit.SETS["RBD"]["legs"], "boot": ModularArmor.Rabbit.SETS["RBD"]["boot"], "tips": ModularArmor.Rabbit.SETS["RBD"]["tips"]},
    "RBG": {"bind": ModularArmor.Rabbit.SETS["RBG"]["legs"], "boot": ModularArmor.Rabbit.SETS["RBG"]["boot"], "tips": ModularArmor.Rabbit.SETS["RBG"]["tips"]},
    "RBH": {"bind": ModularArmor.Rabbit.SETS["RBH"]["legs"], "boot": ModularArmor.Rabbit.SETS["RBH"]["boot"], "tips": ModularArmor.Rabbit.SETS["RBH"]["tips"]},
    "LPS": {"bind": ModularArmor.Rabbit.SETS["LPS"]["legs"], "boot": ModularArmor.Rabbit.SETS["LPS"]["boot"], "tips": ModularArmor.Rabbit.SETS["LPS"]["tips"]},
    "LNX": {"bind": ModularArmor.Rabbit.SETS["LNX"]["legs"], "boot": ModularArmor.Rabbit.SETS["LNX"]["boot"], "tips": ModularArmor.Rabbit.SETS["LNX"]["tips"]},
    "CRW": {"bind": ModularArmor.Rabbit.SETS["CRW"]["legs"], "boot": ModularArmor.Rabbit.SETS["CRW"]["boot"], "tips": ModularArmor.Rabbit.SETS["CRW"]["tips"]},
    "SHR": {"bind": ModularArmor.Rabbit.SETS["SHR"]["legs"], "boot": ModularArmor.Rabbit.SETS["SHR"]["boot"], "tips": ModularArmor.Rabbit.SETS["SHR"]["tips"]},
    "FLR": {"bind": ModularArmor.Rabbit.SETS["FLR"]["legs"], "boot": ModularArmor.Rabbit.SETS["FLR"]["boot"], "tips": ModularArmor.Rabbit.SETS["FLR"]["tips"]},
    "RAI": {"bind": ModularArmor.Rabbit.SETS["RAI"]["legs"], "boot": ModularArmor.Rabbit.SETS["RAI"]["boot"], "tips": ModularArmor.Rabbit.SETS["RAI"]["tips"]},
    "TAR": {"bind": ModularArmor.Rabbit.SETS["TAR"]["legs"], "boot": ModularArmor.Rabbit.SETS["TAR"]["boot"], "tips": ModularArmor.Rabbit.SETS["TAR"]["tips"]},
    "FUJ": {"bind": ModularArmor.Rabbit.SETS["FUJ"]["legs"], "boot": ModularArmor.Rabbit.SETS["FUJ"]["boot"], "tips": ModularArmor.Rabbit.SETS["FUJ"]["tips"]},
    "HKG": {"bind": ModularArmor.Rabbit.SETS["HKG"]["legs"], "boot": ModularArmor.Rabbit.SETS["HKG"]["boot"], "tips": ModularArmor.Rabbit.SETS["HKG"]["tips"]},
    "GAI": {"bind": ModularArmor.Scrap.BIND["GAI"]["legs"], "boot": [0.196656, -0.266064, -0.370176, 0.150384],
        "tips": [Vector3(-0.176412, -0.266064, -0.370176), Vector3(0.026028, -0.266064, -0.370176), Vector3(0.054948, -0.266064, -0.349932), Vector3(-0.196656, -0.266064, -0.341256), Vector3(0.104112, -0.263172, -0.011568), Vector3(0.104112, -0.263172, 0.150384), Vector3(-0.109896, -0.263172, 0.150384)]},
    "KAM": {"bind": ModularArmor.Scrap.BIND["KAM"]["legs"], "boot": [0.23604, -0.22199, -0.37373, 0.29224],
        "tips": [Vector3(-0.1967, -0.20232, -0.37373), Vector3(0.13488, -0.20232, -0.35406), Vector3(-0.21637, -0.22199, -0.35406), Vector3(-0.23604, -0.20232, -0.35406), Vector3(0.17141, -0.22199, -0.30067), Vector3(-0.21637, -0.22199, 0.27257), Vector3(-0.23604, -0.20232, 0.27257), Vector3(0.17141, -0.22199, 0.28381), Vector3(0.09554, -0.20232, 0.29224)]},
    "BEN": {"bind": ModularArmor.Scrap.BIND["BEN"]["legs"], "boot": [0.17952, -0.22032, -0.41616, 0.18224],
        "tips": [Vector3(-0.17952, -0.22032, -0.41616), Vector3(0.13872, -0.22032, -0.41616), Vector3(-0.17952, -0.22032, -0.07888), Vector3(0.11968, -0.22032, 0.18224), Vector3(-0.14416, -0.22032, 0.18224)]},
    "BAN": {"bind": ModularArmor.Scrap.BIND["BAN"]["legs"], "boot": [0.0917, -0.13886, -0.35108, 0.15196],
        "tips": [Vector3(-0.02096, -0.13886, -0.34584), Vector3(-0.08646, -0.13886, -0.34584), Vector3(0.0917, -0.13886, -0.34584), Vector3(-0.08646, -0.13886, -0.17554), Vector3(0.0917, -0.13886, -0.17554), Vector3(0.0655, -0.13886, 0.14148), Vector3(0.05502, -0.13886, 0.15196), Vector3(-0.05502, -0.13886, 0.15196)]},
    "MAK": {"bind": ModularArmor.Scrap.BIND["MAK"]["legs"], "boot": [0.32865, -0.29109, -0.38186, 0.25666],
        "tips": [Vector3(-0.215031, -0.29109, -0.38186), Vector3(-0.029109, -0.29109, -0.38186), Vector3(-0.32865, -0.29109, -0.268241), Vector3(0.08451, -0.29109, -0.268241), Vector3(-0.32865, -0.29109, -0.076059), Vector3(0.17528, -0.29109, 0.170585), Vector3(-0.26292, -0.29109, 0.170585), Vector3(-0.176845, -0.29109, 0.25666), Vector3(0.089205, -0.29109, 0.25666)]},
    # 靴底の輪郭（左足。右足はxを反転）
    "VSP": {"bind": ModularArmor.OWN_BINDS["VSP"]["legs"], "boot": [0.165, -0.155, -0.33, 0.21], "retarget": true,
        "tips": [Vector3(-0.16, -0.155, 0.17), Vector3(0.16, -0.155, 0.17), Vector3(-0.15, -0.155, -0.15), Vector3(0.14, -0.155, -0.15), Vector3(-0.09, -0.155, -0.32), Vector3(0.05, -0.155, -0.32)]},
    "DME": {"bind": ModularArmor.OWN_BINDS["DME"]["legs"], "boot": [0.12, -0.1256, -0.3168, 0.1758], "retarget": true,
        "tips": [Vector3(-0.1192, -0.1088, -0.0828), Vector3(-0.1177, -0.1096, -0.0523), Vector3(-0.1124, -0.1256, -0.0578), Vector3(-0.1118, -0.1001, -0.2609), Vector3(-0.1052, -0.1256, -0.2543), Vector3(-0.096, -0.1025, 0.1507), Vector3(-0.0934, -0.1025, 0.1654), Vector3(-0.0917, -0.1256, 0.1454), Vector3(-0.0836, -0.0989, -0.3069), Vector3(-0.0778, -0.1256, -0.299), Vector3(-0.0714, -0.1025, 0.1758), Vector3(-0.0673, -0.1256, 0.1683), Vector3(-0.0449, -0.1025, 0.1743), Vector3(-0.0005, -0.1256, -0.3078), Vector3(0.0034, -0.0989, -0.3168), Vector3(0.0362, -0.1256, -0.2704), Vector3(0.0412, -0.1001, -0.2783), Vector3(0.0643, -0.1025, 0.1618), Vector3(0.0848, -0.1256, 0.1509), Vector3(0.0875, -0.1256, -0.0806), Vector3(0.0885, -0.1088, -0.1065), Vector3(0.0904, -0.1025, 0.1574), Vector3(0.0939, -0.1096, -0.0764), Vector3(0.1034, -0.1256, 0.1231), Vector3(0.1095, -0.1025, 0.1423)]},
    # 靴底の輪郭（左足。右足はxを反転）
    "SOH": {"bind": ModularArmor.OWN_BINDS["SOH"]["legs"], "boot": [0.142, -0.1473, -0.3076, 0.1569], "retarget": true,
        "tips": [Vector3(-0.1415, -0.1473, -0.0747), Vector3(-0.1353, -0.1473, -0.2117), Vector3(-0.1216, -0.1473, -0.249), Vector3(-0.1154, -0.1248, -0.249), Vector3(-0.0718, -0.1473, 0.1345), Vector3(-0.0668, -0.1373, 0.0523), Vector3(-0.0593, -0.1473, -0.2939), Vector3(-0.0519, -0.141, -0.3076), Vector3(-0.0494, -0.1473, 0.1569), Vector3(0.0303, -0.141, -0.3076), Vector3(0.0365, -0.1473, -0.2939), Vector3(0.0727, -0.1473, 0.1569), Vector3(0.0826, -0.1373, 0.0523), Vector3(0.0951, -0.1473, 0.1345), Vector3(0.1168, -0.1248, -0.249), Vector3(0.1228, -0.1473, -0.249), Vector3(0.136, -0.1473, -0.2117), Vector3(0.142, -0.1473, -0.0747)]},
    "S13": {"bind": ModularArmor.S13_LEG_BIND, "boot": [0.15, -0.2745, -0.40, 0.25]},
    # 長さは標準に近いが、腿とすねの比率と靴の形が違う脚。靴底の輪郭（左足。右足はxを反転）で高さを比べる。
    "S04": {"bind": ModularArmor.S04_LEG_BIND, "boot": [0.16, -0.1968, -0.342, 0.194],
        "tips": [Vector3(-0.0351, -0.1968, -0.3335), Vector3(0.0714, -0.1968, -0.3303), Vector3(-0.0902, -0.1968, 0.1507), Vector3(0.1419, -0.1968, 0.0785), Vector3(-0.1607, -0.1968, -0.2581), Vector3(-0.1385, -0.1968, -0.3082), Vector3(0.1196, -0.1968, 0.1286), Vector3(0.1036, -0.1968, -0.2859), Vector3(0.0162, -0.1968, 0.1539), Vector3(0.1206, -0.0798, 0.1666), Vector3(0.0203, -0.0702, 0.1936), Vector3(-0.0834, -0.0798, 0.188)]},
    "NEON": {"bind": NeonProfile.LEGS_BIND, "boot": [0.066, -0.225, -0.221, 0.109],
        "tips": [Vector3(-0.06, -0.225, -0.199), Vector3(0.06, -0.225, -0.199), Vector3(0.04, -0.225, 0.093), Vector3(-0.04, -0.225, 0.093), Vector3(0.064, -0.225, -0.149), Vector3(-0.064, -0.225, -0.107), Vector3(0.036, -0.2092, 0.109), Vector3(-0.036, -0.2092, 0.109), Vector3(-0.04, -0.2092, -0.221), Vector3(0.04, -0.2092, -0.221)]},
    "TIN": {"bind": ModularArmor.TIN_LEG_BIND, "boot": [0.156, -0.2446, -0.294, 0.185],
        "tips": [Vector3(-0.1389, -0.2446, -0.2297), Vector3(0.0891, -0.2446, 0.1199), Vector3(0.0262, -0.2446, 0.1694), Vector3(-0.0759, -0.2446, 0.1694), Vector3(-0.1389, -0.2446, 0.1199), Vector3(-0.0759, -0.2446, -0.2793), Vector3(0.0262, -0.2446, -0.2793), Vector3(0.0891, -0.2446, -0.2297), Vector3(0.0296, -0.228, -0.2945), Vector3(-0.0794, -0.228, -0.2945), Vector3(-0.0794, -0.228, 0.1847), Vector3(0.0296, -0.228, 0.1847), Vector3(-0.1712, -0.2446, -0.1332), Vector3(0.1215, -0.2446, 0.0233), Vector3(-0.1812, -0.228, -0.1385), Vector3(0.1314, -0.228, 0.0286)]},
}
static var LONG_LEGS: Dictionary = OWN_LEGS.merged(ModularArmor.Letters.LEGS)

# These legs are longer than the common pair the clips were made on. A folded leg
# therefore ends higher. Lower the visible rig until the lowest toe or heel is
# where the common leg would put it. Grounded clips already solve their own height.
# 標準の脚なら腰が来る高さ。浮く動きだけ値が入り、sera_split_joints が機体の背丈へ換算する。
var common_waist_y := INF
# 標準の脚で待機した時の、床から腰までの高さ。骨の傾きが標準と違ううさぎ機の脚で、腰の高さの基準にする。
var _stand_bones := {}
func standard_wait_height() -> float:
    if _stand_bones.is_empty():
        for uid: String in bones:
            _stand_bones[String((bones[uid] as Node3D).name)] = uid
    var at := clip_time if current_clip == WAIT_CLIP else 0.0
    var turn := func(label: String) -> Quaternion:
        return _sample_step_clip_pose(WAIT_CLIP, _stand_bones[label], at)["rotation"]
    var common: Dictionary = ModularArmor.LEG_BIND
    var drop := 0.0
    for side: String in ["L", "R"]:
        var ankle: Vector3 = common["Thigh_" + side] + turn.call("Thigh_" + side) * (common["LowerLeg_" + side]
            + turn.call("LowerLeg_" + side) * common["Foot_" + side])
        drop = maxf(drop, -(turn.call("Waist") * ankle).y)
    return drop + 0.234
var common_drop := 0.0
func _match_long_legs() -> void:
    common_waist_y = INF
    common_drop = 0.0
    var legs := get_equipment_selection("legs")
    if not LONG_LEGS.has(legs) or current_clip == WAIT_CLIP or current_clip in RUN_CLIPS \
            or current_clip in ["NEXUS_pose", "NEXUSpose"] or _heavy_stance() \
            or not bool(equipment_handler.get("grounding_enabled")):
        return
    var landing := landing_pose_active or wait_to_run_landing_active
    var common: Dictionary = ModularArmor.LEG_BIND
    var fitted: Dictionary = LONG_LEGS[legs]["bind"]
    var box: Array = LONG_LEGS[legs]["boot"] # half width, sole, toe, heel from the ankle
    var waist: Node3D = bones[RUN_ROOT_BONE_UUID]
    var now := INF
    var wanted := INF
    for side: String in ["L", "R"]:
        var thigh: Node3D = _normal_sword_nodes["Thigh_" + side]
        var shin: Node3D = _normal_sword_nodes["LowerLeg_" + side]
        var foot: Node3D = _normal_sword_nodes["Foot_" + side]
        for bind: Dictionary in [fitted, common]:
            var half: float = box[0] if bind == fitted else 0.15
            var sole: float = box[1] if bind == fitted else -0.234
            var toe: float = box[2] if bind == fitted else -0.29
            var heel: float = box[3] if bind == fitted else 0.15
            var tips: Array = [Vector3(-half, sole, toe), Vector3(half, sole, toe),
                    Vector3(-half, sole, heel), Vector3(half, sole, heel)]
            if bind == fitted and LONG_LEGS[legs].has("tips"):
                tips = LONG_LEGS[legs]["tips"]
                if side == "R":
                    tips = tips.map(func(p: Vector3) -> Vector3: return Vector3(-p.x, p.y, p.z))
            for tip: Vector3 in tips:
                var point: Vector3 = bind["Thigh_" + side] + thigh.quaternion * (bind["LowerLeg_" + side]
                    + shin.quaternion * (bind["Foot_" + side] + foot.quaternion * tip))
                var height: float = (waist.quaternion * point).y + (bind["Waist"] as Vector3).y
                if bind == fitted:
                    now = minf(now, height)
                else:
                    wanted = minf(wanted, height)
    if landing: # 高さは着地側で決まっている。標準の脚で立った時の腰の高さだけを控える。
        common_waist_y = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y + (common["Waist"] as Vector3).y - wanted
        return
    if not (guard_playback or current_clip in [GUARD_CLIP, GUARD_REACTION_CLIP, "Wait_Pose"] or current_clip in COMBO_RECOVERY.CLIPS):
        common_waist_y = waist.global_position.y + (common["Waist"] as Vector3).y - (fitted["Waist"] as Vector3).y
    elif ModularArmor.Rabbit.SETS.has(legs): # 防御と、攻撃からの戻り。標準の脚で立った時の腰の高さを控える（自分の背丈への換算は plan_hips）
        common_waist_y = get_parent_node_3d().global_position.y + EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y + (common["Waist"] as Vector3).y - wanted
    if ModularArmor.Rabbit.SETS.has(legs):
        # うさぎ機は足の形が共通と大きく違う。見積もりではなく、いまの靴底の一番低い点で合わせる。
        var soles: Dictionary = equipment_handler.call("get_active_foot_heights", true)
        now = minf(float(soles.get("L", now)), float(soles.get("R", now))) - waist.position.y + (fitted["Waist"] as Vector3).y
    if (fitted["Waist"] as Vector3).y - (common["Waist"] as Vector3).y < 0.1 or ModularArmor.Scrap.has(legs):
        # 背丈がほぼ同じ脚と廃材機の脚は、足が高く残る分を下げるだけ。上げるのは床との判定に任せる。
        common_drop = maxf(now - wanted, 0.0)
        position.y -= common_drop
        return
    # 靴が標準より大きい機体は、つま先が低く届く分まで空中で体を持ち上げない。床に入る分は床との判定で直る。
    position.y -= maxf(now - wanted, 0.0) if legs in ModularArmor.Letters.IDS else now - wanted


# Guard and recovery can also be carried by an ordinary lower set after
# changing the torso or arms. Do not change unmodified rigs, special legs,
# running, or airborne actions just because a NEON or S04 part was selected.
func _mixed_fitted_plant() -> bool:
    if not (guard_playback or current_clip in [GUARD_CLIP, GUARD_REACTION_CLIP, "Wait_Pose"]
            or current_clip in COMBO_RECOVERY.CLIPS
            or (current_clip in [STRIKE_3_CLIP, MELEE_APPROACH_CLIP]
                and ModularArmor.sword_motion_set(get_equipment_selection("weapon_r")) in ["A", "AMB"])):
        return false
    return ModularArmor.uses_standard_legs(get_equipment_selection("legs")) and (
        get_equipment_selection("torso") in [ModularArmor.S04, NeonProfile.SET, ModularArmor.TIN, ModularArmor.KRG, ModularArmor.IVR, ModularArmor.SUI, ModularArmor.GAI, ModularArmor.KAM, ModularArmor.BEN, ModularArmor.BAN, ModularArmor.MAK, ModularArmor.MAR, ModularArmor.TWN, ModularArmor.DME, ModularArmor.SOH, "RNG", "MNO", "SPK", "TAL", "BLD", "WHL", ModularArmor.AST, ModularArmor.S13, ModularArmor.R07, "RBA", "RBC", "RBD", "RBG", "RBH", "HKG", "RAI", "TAR", "FUJ", "LPS", "LNX", "SHR", "CRW", "FLR"]
        or get_equipment_selection("arms") in [ModularArmor.S04, NeonProfile.SET, ModularArmor.TIN, ModularArmor.KRG, ModularArmor.IVR, ModularArmor.SUI, ModularArmor.GAI, ModularArmor.KAM, ModularArmor.BEN, ModularArmor.BAN, ModularArmor.MAK, ModularArmor.MAR, ModularArmor.TWN, ModularArmor.DME, ModularArmor.SOH, "RNG", "MNO", "SPK", "TAL", "BLD", "WHL", ModularArmor.AST, ModularArmor.S13, ModularArmor.R07, "RBA", "RBC", "RBD", "RBG", "RBH", "HKG", "RAI", "TAR", "FUJ", "LPS", "LNX", "SHR", "CRW", "FLR"]
        or ModularArmor.Letters.any(get_equipment_selection("torso"), get_equipment_selection("arms")))


# The normal WAIT/RUN solver owns its own cached baseline. Elsewhere adjust
# the visible rig only, after all equipment overlays and before the next
# restore_grounding_baseline. Never lower a jumping player to the floor.
func _ground_fitted_action() -> void:
    if (get_equipment_selection("legs") == ModularArmor.R07 or ModularArmor.Rabbit.SETS.has(get_equipment_selection("legs"))) and current_clip in RUN_CLIPS:
        # 重装の靴は標準より大きく、つま先が先に床へ届く。床へ入った分だけ見た目の機体を持ち上げる。
        var boots: Dictionary = equipment_handler.call("get_active_foot_heights")
        var wearer_node := get_parent_node_3d()
        if boots.has("L") and boots.has("R") and wearer_node != null and absf(wearer_node.global_position.y) < 0.05:
            position.y += maxf(0.0, EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y - position.y - minf(boots.L, boots.R))
        return
    if current_clip == WAIT_CLIP or current_clip in RUN_CLIPS or current_clip in ["NEXUS_pose", "NEXUSpose"]:
        return
    var owner_node := get_parent_node_3d()
    if owner_node == null or absf(owner_node.global_position.y) > 0.05 or not bool(equipment_handler.get("grounding_enabled")):
        return
    var soles: Dictionary = equipment_handler.call("get_active_foot_heights", true)
    if not soles.has("L") or not soles.has("R"):
        return
    if guard_playback or current_clip in [GUARD_CLIP, GUARD_REACTION_CLIP]:
        # Bring the higher boot down using the bounded hinge solver. Keep
        # its authored world orientation and let the lower sole own height.
        var high_left := float(soles.L) > float(soles.R)
        var shoe: Node3D = _normal_sword_nodes.get("Foot_L" if high_left else "Foot_R")
        if is_instance_valid(shoe):
            var attitude := shoe.global_basis
            var drop := minf(0.08, absf(float(soles.L) - float(soles.R)))
            if _fit_standard_contact_height(shoe, -drop):
                shoe.global_basis = attitude
                soles = equipment_handler.call("get_active_foot_heights", true)
                var residual := (float(soles.L) - float(soles.R)) * (1.0 if high_left else -1.0)
                if residual > 0.002 and _fit_standard_contact_height(shoe, -minf(residual, 0.025)):
                    shoe.global_basis = attitude
                    soles = equipment_handler.call("get_active_foot_heights", true)
    var gap := position.y + minf(soles.L, soles.R) - EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
    if not is_finite(gap):
        return
    var planted := guard_playback or current_clip in [GUARD_CLIP, GUARD_REACTION_CLIP, "Wait_Pose"] \
        or current_clip in COMBO_RECOVERY.CLIPS
    if current_clip == VespaPunch.RUSH or current_clip in VespaPunch.CLIPS:
        planted = _vespa_shift_weight < 0.001
    var landing := 1.0
    if gap > 0.0 and current_clip in COMBO_RECOVERY.CLIPS and (get_equipment_selection("weapon_r") in ModularArmor.LANCES or _rapier_equipped()):
        landing = pow(clampf(clip_time / LanceMotion.LANDING, 0.0, 1.0), 2.0)
    if gap < 0.0 and not planted and ModularArmor.Scrap.has(get_equipment_selection("legs")):
        _tuck_scrap_feet(soles)
        return
    if planted or gap < 0.0:
        position.y -= gap * landing
    # A mixed standard leg only needs negative sole penetration removed
    # during the approach and third swing. Its authored lift is untouched.
    elif ((get_equipment_selection("legs") in [ModularArmor.S04, NeonProfile.SET, ModularArmor.TIN, ModularArmor.KRG, ModularArmor.IVR, ModularArmor.SUI, ModularArmor.GAI, ModularArmor.KAM, ModularArmor.BEN, ModularArmor.BAN, ModularArmor.MAK, ModularArmor.MAR, ModularArmor.TWN, ModularArmor.DME, ModularArmor.SOH, "RNG", "MNO", "SPK", "TAL", "BLD", "WHL", ModularArmor.AST, ModularArmor.S13, ModularArmor.R07, "RBA", "RBC", "RBD", "RBG", "RBH", "HKG", "RAI", "TAR", "FUJ", "LPS", "LNX", "SHR", "CRW", "FLR"] or get_equipment_selection("legs") in ModularArmor.Letters.IDS)
            and not jump_playback and not step_playback and current_clip not in BOOST_CLIPS):
        position.y -= minf(gap, 0.04)


# 廃材機5体の脚。浮く動きで靴が床へ入る時は、体を持ち上げず、入った分だけ足を上げて膝の曲げで受ける。
# 体ごと持ち上げると、攻撃や突進の出だしで腰が1コマに20cm近く跳ねる。靴の向きは変えない。
func _tuck_scrap_feet(soles: Dictionary) -> void:
    for chain in _leg_hinge_constraints:
        if bool(chain[6]) or not is_instance_valid(chain[5]):
            continue
        var foot: Node3D = chain[5]
        var sink: float = EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y - position.y - float(soles["L" if foot.name == &"Foot_L" else "R"])
        if sink <= 0.0:
            continue
        var goal := foot.global_transform
        goal.origin.y += sink
        var source: Quaternion = ((chain[2] as Quaternion).inverse() * (chain[0] as Node3D).quaternion).normalized()
        var reference := (source * _leg_axis_twist(source, chain[4]).inverse()).normalized()
        var bend := _leg_axis_twist(((chain[3] as Quaternion).inverse() * (chain[1] as Node3D).quaternion).normalized(), Vector3.RIGHT)
        _fit_hinge_ankle_goal(chain, goal, reference, bend)
        foot.global_basis = goal.basis


# The recovery keys end on an older WAIT stance, authored below the floor.
# Land each leg in the stance WAIT really displays and ease the waist to its
# height. A shoe that would enter the floor is raised by its own knee and hip
# (hinge-only knee, zero added thigh twist); it never props the body up.
func _settle_combo_recovery() -> void:
    var recovering := current_clip in COMBO_RECOVERY.CLIPS
    if not recovering and current_clip != WAIT_CLIP:
        return
    var legs := get_equipment_selection("legs")
    var waist: Node3D = bones.get(RUN_ROOT_BONE_UUID)
    var wearer := get_parent_node_3d()
    if waist == null or wearer == null or absf(wearer.global_position.y) > 0.05 \
            or not ModularArmor.uses_standard_legs(legs) or not bool(equipment_handler.get("grounding_enabled")):
        return
    if not recovering:
        if v107 != null and v107.transition == 0 and v107.turn_stage == 0 \
                and blending_for >= blend_duration and _standard_ankle_contact_enabled():
            _idle_leg_set = legs
            _idle_waist_y = waist.global_position.y
            for chain in _leg_hinge_constraints:
                if not bool(chain[6]):
                    for joint: Node3D in [chain[0], chain[1], chain[5]]:
                        _idle_leg_pose[joint] = joint.quaternion
        return
    if _idle_leg_set != legs:
        return
    var phase := clampf(clip_time / float(animations[current_clip]["length"]), 0.0, 1.0)
    var landing := smoothstep(0.35, 1.0, phase)
    waist.global_position.y = lerpf(waist.global_position.y, _idle_waist_y, landing)
    var flat: Dictionary = equipment_handler.call("get_active_flat_sole_offsets")
    var shoes: Dictionary = {}
    for chain in _leg_hinge_constraints:
        if bool(chain[6]) or not _idle_leg_pose.has(chain[0]):
            continue
        for joint: Node3D in [chain[0], chain[1], chain[5]]:
            joint.quaternion = joint.quaternion.slerp(_idle_leg_pose[joint], landing).normalized()
        if landing >= 1.0:
            continue
        var thigh: Node3D = chain[0]
        var swing: Quaternion = (chain[2] as Quaternion).inverse() * thigh.quaternion
        thigh.quaternion = ((chain[2] as Quaternion) * swing * _leg_axis_twist(swing, chain[4]).inverse()).normalized()
        var shoe: Node3D = chain[5]
        var side := "L" if shoe.name == &"Foot_L" else "R"
        if not flat.has(side):
            continue
        # Level the shoe as its ankle nears the ground, as in locomotion.
        var gap := shoe.global_position.y + float(flat[side]) - EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
        var level := (1.0 - smoothstep(0.0, 0.12, gap)) * smoothstep(0.0, 0.2, phase)
        var tilt := Quaternion(shoe.global_basis.y.normalized(), Vector3.UP)
        _raise_recovery_shoe(shoe, maxf(0.0, -gap), Quaternion.IDENTITY.slerp(tilt, level))
        shoes[side] = shoe
    if shoes.is_empty():
        return
    var soles: Dictionary = equipment_handler.call("get_active_foot_heights", true)
    for side: String in shoes:
        if soles.has(side):
            var depth := EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y - global_position.y - float(soles[side])
            if is_finite(depth) and depth > 0.0:
                _raise_recovery_shoe(shoes[side], depth, Quaternion.IDENTITY)


func _raise_recovery_shoe(shoe: Node3D, height: float, turn: Quaternion) -> void:
    var attitude := Basis(turn) * shoe.global_basis
    if height > 0.0001:
        var goal := shoe.global_transform
        goal.origin.y += height
        _solve_v107_standard_foot(shoe, goal)
    shoe.global_basis = attitude


func _ground_normal_n04_bird() -> void:
    var wearer := get_parent_node_3d()
    if wearer == null or absf(wearer.global_position.y) > 0.05 \
            or equipment_handler == null or not bool(equipment_handler.get("grounding_enabled")):
        return
    var soles: Dictionary = equipment_handler.call("get_active_foot_heights")
    if not soles.has("L") or not soles.has("R"):
        return
    var gap := position.y + minf(soles.L, soles.R) - EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
    if is_finite(gap) and gap < 0.0:
        position.y -= maxf(gap, -0.026)


func _apply_animation(_delta: float, defer_r24_fit: bool = false) -> void:
    if equipment_handler != null:
        equipment_handler.call("restore_r24_pose_offsets")
    var clip:Dictionary=_normal_sword_bank[current_clip] if _normal_sword_visual_enabled() else animations[current_clip]
    if normal_n04_enabled():
        var take := normal_n04.resolve(current_clip, get_equipment_selection("weapon_r"),
            get_equipment_selection("torso"), get_equipment_selection("arms"), get_equipment_selection("head"))
        if not take.is_empty():
            clip = take
    if lance_motion.owns(current_clip, get_equipment_selection("weapon_r")):
        clip = lance_motion.resolve(current_clip, get_equipment_selection("weapon_r"), get_equipment_selection("arms"))
    elif _rapier_equipped() and rapier_motion.has_clip(current_clip):
        clip = rapier_motion.resolve(current_clip)
    var clip_length: float = maxf(float(clip.get("length", 1.0)), 0.001)
    # 'once' clips MUST NOT wrap. A boost is frozen on its final authored
    # keyframe for the entire approach, until 'melee1' begins.
    # KO must use the last key even when Blockbench marks Damageknock looped:
    # fposmod(last_key_time, clip_length) would wrap at the final frame.
    var t: float = clip_time if (step_playback and directional_step_active) else (
        clip_time if training_ko_active and current_clip == DAMAGE_CLIP else (
        fposmod(clip_time, clip_length) if bool(clip["looped"]) else minf(clip_time, clip_length)))
    var tracks: Dictionary = clip["tracks"]
    var blend_weight: float = clampf(blending_for / maxf(blend_duration, 0.00001), 0.0, 1.0)
    if boost_to_run_crossfade or (step_playback and directional_step_active):
        # Cubic easing avoids a hard acceleration change at either endpoint.
        blend_weight = blend_weight * blend_weight * (3.0 - 2.0 * blend_weight)
    var running_pose: bool = current_clip in RUN_CLIPS
    var planted := clip.has("punch_data") and not _vespa_rows.is_empty()
    # Rush holds the sixth frame. Each strike owns a full baked step.
    var plant_frame := clampf(t * 60.0, 0.0, clip_length * 60.0)
    var plant_index := floori(plant_frame)
    var plant_a := plant_index * VespaPlants.STRIDE
    var plant_b := mini(plant_a + VespaPlants.STRIDE, _vespa_rows.size() - VespaPlants.STRIDE)
    var vespa_idle := current_clip == WAIT_CLIP and not _vespa_upper.is_empty()
    var vespa_legs := vespa_idle and _vespa_standard_stance()
    var s04_legs := get_equipment_selection("legs") == ModularArmor.S04
    var s04_return := s04_legs and current_clip == COMBO_RECOVERY.CLIPS[1] and not _normal_sword_visual_enabled()
    var heavy := _heavy_equipped()
    var heavy_all := heavy and (clip.has("heavy_stage") or clip.has("heavy_return") or current_clip == WAIT_CLIP)
    var claw := heavy and _claw_equipped()
    # 格闘腕の突進と体当たりは、体ごと専用の姿勢。進みと高さは共通の動きのまま
    var fist_body := claw and current_clip in [MELEE_APPROACH_CLIP, BASH_CLIP] and claw_arms.is_fist()
    var heavy_upper := heavy and (running_pose or fist_body or current_clip in BOOST_CLIPS
        or current_clip in ["NEXUS_pose", "NEXUSpose"]
        or (claw and current_clip in [MELEE_APPROACH_CLIP, GUARD_CLIP, GUARD_REACTION_CLIP])
        or (heavy_sword == hammer and (current_clip == MELEE_APPROACH_CLIP or current_clip in Hammer.HELD)))
    var heavy_columns := heavy_sword.columns if heavy_all or fist_body else heavy_sword.arm_columns
    if heavy:
        var stage := int(clip.get("heavy_stage", -1))
        if clip.has("heavy_return"):
            heavy_sword.sample_return(int(clip["heavy_return"]), t)
        elif stage >= 0:
            var picking: bool = _wr05_pickup and _wr05_bridge_clip == current_clip and stage == 0
            heavy_sword.sample_stage(stage,maxf(t,HeavySword.PICKUP_AIM) if picking else t)
            if picking:
                heavy_sword.jet_frame = HeavySword.Timing.frame_for_time(stage,t,heavy_sword.playback_fps)
        else:
            heavy_sword.sample(0.0)
            if claw:
                _sample_claw_arms(0.0)
            elif heavy_sword == hammer:
                _sample_hammer(0.0)
        heavy_sword.mount(get_equipment_selection("arms"))
        if _heavy_mount_blend:
            heavy_sword.sword.transform = _heavy_mount_from.interpolate_with(heavy_sword.sword.transform, blend_weight)
            _heavy_mount_blend = blend_weight < 1.0
        heavy_sword.present_jets(stage)
    var vespa_display := current_clip in ["NEXUS_pose", "NEXUSpose"] and not _vespa_exhibit.is_empty()
    bird_r71_sampled = false
    for uid in bones.keys():
        var bone: Node3D = bones[uid]
        var q: Quaternion = Quaternion.IDENTITY
        var translation: Vector3 = Vector3.ZERO
        var scale_value: Vector3 = Vector3.ONE
        if step_playback and directional_step_active:
            var step_pose: Dictionary = _blended_directional_step_pose(str(uid), t)
            q = step_pose["rotation"]
            translation = step_pose["position"]
            scale_value = step_pose["scale"]
        elif running_pose:
            var pose: Dictionary = _blended_run_pose(str(uid), t)
            q = pose["rotation"]
            translation = pose["position"]
            scale_value = pose["scale"]
        elif current_clip == BOOST_CLIP:
            var boost_pose: Dictionary = _blended_boost_pose(str(uid))
            q = boost_pose["rotation"]
            translation = boost_pose["position"]
            scale_value = boost_pose["scale"]
            if heavy_slide_run_enabled and slide_blend_weight > 0.00001:
                # 50%-100% continuous pose strength over SLIDE/real BOOST.
                var slide_pose_strength: float = lerpf(
                    1.0, SLIDE_BOOST_POSE_MAX_WEIGHT, slide_blend_weight)
                var idle_pose: Dictionary = _sample_step_clip_pose(WAIT_CLIP, str(uid), 0.0)
                q = (idle_pose["rotation"] as Quaternion).slerp(
                    q, slide_pose_strength).normalized()
                translation = (idle_pose["position"] as Vector3).lerp(
                    translation, slide_pose_strength)
                scale_value = (idle_pose["scale"] as Vector3).lerp(
                    scale_value, slide_pose_strength)
        elif clip.has("punch_data") and clip["offsets"].has(uid):
            var bytes: PackedByteArray = clip["punch_data"]
            var frame := clampf(t * 60.0, 0.0, clip_length * 60.0)
            var first := floori(frame) * VespaPunch.STRIDE
            var second := mini(first + VespaPunch.STRIDE, bytes.size() - VespaPunch.STRIDE)
            var mix_weight := frame - floorf(frame)
            var offset: int = clip["offsets"][uid]
            q = VespaPunch.rotation(bytes, first + offset).slerp(
                VespaPunch.rotation(bytes, second + offset), mix_weight)
            if uid == RUN_ROOT_BONE_UUID:
                translation = VespaPunch.waist(bytes, first).lerp(
                    VespaPunch.waist(bytes, second), mix_weight) - (bind_positions[uid] as Vector3)
        elif clip.has("noto") and katana_noto.owns(uid):
            q = katana_noto.turn(uid, int(clip["noto"]), t)
            translation = katana_noto.offset(uid, int(clip["noto"]), t)
        elif clip.has("blow") and blowback.owns(uid):
            q = blowback.rotation(uid, int(clip["blow"]), t)
            translation = blowback.offset(uid, int(clip["blow"]), t)
        else:
            var tracks_for_bone: Dictionary = tracks.get(uid, {})
            var rotation_values: Array = tracks_for_bone.get("rotation", [])
            var position_values: Array = tracks_for_bone.get("position", [])
            var scale_values: Array = tracks_for_bone.get("scale", [])
            scale_value = _value_at(scale_values, t) if not scale_values.is_empty() else Vector3.ONE
            translation = _value_at(position_values, t) * UNIT
            q = _rotation_at(rotation_values, t) if not rotation_values.is_empty() else bind_rotations[uid]
            # The legacy second recovery crosses the knee-extension branch
            # mid-step on S04. Join the same left-leg endpoints by pure swing.
            if s04_return and bone.name in [&"Thigh_L", &"LowerLeg_L", &"Foot_L"] and rotation_values.size() > 1:
                var first_pose := _rotation_at(rotation_values, 0.0)
                var last_pose := _rotation_at(rotation_values, clip_length)
                q = first_pose.slerp(last_pose, smoothstep(0.0, clip_length, t))
            if current_clip == BACK_SOMERSAULT_CLIP and uid == RUN_ROOT_BONE_UUID \
                    and not rotation_values.is_empty():
                # The original Kick_b Waist X keys climb from -12 to 369deg.
                # Quaternion SLERP chooses shortest turns, including the
                # 125->335deg segment, reversing the intended backflip.
                # Interpolate the authored Euler values before converting to
                # a quaternion, solely for this multi-turn root joint.
                q = _blockbench_rotation(_value_at(rotation_values, t))
            if uid in bird_bone_ids and current_clip == WAIT_CLIP \
                    and rotation_values.size() > 1:
                # The authored bird idle ankle's final key is at ~0.22s,
                # but the loop lasts 3.6s. Fade it back to its first key
                # over the final 0.20s so there is no loop-boundary snap.
                var loop_return_start: float = maxf(
                    float(rotation_values[rotation_values.size() - 1]["time"]),
                    clip_length - 0.20)
                if t > loop_return_start and clip_length > loop_return_start:
                    var loop_alpha: float = clampf(
                        (t - loop_return_start) / (clip_length - loop_return_start),
                        0.0, 1.0)
                    q = q.slerp(rotation_values[0]["quaternion"], loop_alpha).normalized()
        if (heavy_all or heavy_upper) and heavy_columns.has(uid):
            q = heavy_sword.rotation(heavy_columns[uid])
            if uid != RUN_ROOT_BONE_UUID:
                translation = heavy_sword.shoulder_offset(bone)
            elif not fist_body:
                translation = heavy_sword.waist()
            scale_value = Vector3.ONE
        elif vespa_idle and _vespa_upper.has(uid):
            q = _vespa_upper[uid]
            translation = Vector3.ZERO
        elif vespa_legs and _vespa_stance.has(uid):
            q = _vespa_stance[uid]
            translation = _vespa_idle_offset(uid)
        elif vespa_display and _vespa_exhibit.has(uid):
            q = _vespa_exhibit[uid]
            translation = Vector3.ZERO
        # A new Katana arc owns its whole authoring pivot, not a blend
        # from the prior stage's different angle, scale and offset.
        var katana_pivot := bone == sword_effect_bone and current_clip in [KATANA_CLIP, KATANA_SECOND_CLIP]
        if not katana_pivot and blend_weight < 1.0 and prior_rotations.has(uid):
            q = _blend_run_cut(prior_rotations[uid], q, blend_weight) if _run_cut and running_pose \
                    and uid == RUN_ROOT_BONE_UUID else _blend_turn(_blend_sides, uid, prior_rotations[uid], q, blend_weight)
            translation = (prior_offsets[uid] as Vector3).lerp(translation, blend_weight)
            scale_value = (prior_scales[uid] as Vector3).lerp(scale_value, blend_weight)
        if uid == RUN_ROOT_BONE_UUID and (
                current_clip == BOOST_CLIP
                or (step_playback and directional_step_active)):
            # BOOST and front/left/back STEP retain the existing correction.
            # For RIGHT STEP use the actual authored 9.2.2 waist yaw, or it
            # looks like a forward step despite the correct source clip.
            # CharacterBody3D itself remains target-facing for lock/hit tests.
            var facing_weight: float = blend_weight
            if step_playback and directional_step_active:
                facing_weight *= 1.0 - _step_right_authored_yaw_weight()
            q = _face_locked_boss_with_waist(q, facing_weight)
        if uid == RUN_ROOT_BONE_UUID and step_playback and directional_step_active:
            # Preserve the clip and lock-facing rotation; only lower the waist.
            translation.y -= STEP_DODGE_LOWER_METERS * blend_weight
        # Authored link frames meet at the wide stance. Do not blend a
        # planted support foot with the previous arm follow-through.
        if planted and _vespa_columns.has(uid):
            var column: int = _vespa_columns[uid]
            var joint_offset := 6 + (column - 1) * 8
            var fraction := plant_frame - float(plant_index)
            q = VespaPunch.rotation(_vespa_rows, plant_a + joint_offset).slerp(
                VespaPunch.rotation(_vespa_rows, plant_b + joint_offset), fraction)
            translation = Vector3.ZERO
            if column == 1:
                translation = VespaPunch.waist(_vespa_rows, plant_a).lerp(
                    VespaPunch.waist(_vespa_rows, plant_b), fraction) - (bind_positions[uid] as Vector3)
            if _vespa_shift_weight > 0.0 and plant_b < _vespa_glide.size():
                var glide_q := VespaPunch.rotation(_vespa_glide, plant_a + joint_offset).slerp(
                    VespaPunch.rotation(_vespa_glide, plant_b + joint_offset), fraction)
                var brake_q := VespaPunch.rotation(_vespa_brake, plant_a + joint_offset).slerp(
                    VespaPunch.rotation(_vespa_brake, plant_b + joint_offset), fraction)
                q = q.slerp(glide_q.slerp(brake_q, _vespa_brake_weight), _vespa_shift_weight)
                if column == 1:
                    var glide_p := VespaPunch.waist(_vespa_glide, plant_a).lerp(
                        VespaPunch.waist(_vespa_glide, plant_b), fraction)
                    var brake_p := VespaPunch.waist(_vespa_brake, plant_a).lerp(
                        VespaPunch.waist(_vespa_brake, plant_b), fraction)
                    var shift_p := glide_p.lerp(brake_p, _vespa_brake_weight)
                    translation = translation.lerp(shift_p - (bind_positions[uid] as Vector3), _vespa_shift_weight)
        bone.quaternion = q
        bone.position = (bind_positions[uid] as Vector3) + translation
        bone.scale = scale_value
    if heavy_all or heavy_upper:
        # A zero-fade combo handoff is already fully blended. Fit both
        # hands even on this exact shared terminal/next preparation key.
        var grip_mix: float = 1.0 if blend_duration <= 0.000001 else blend_weight
        var passive_f1_offhand := current_clip == HeavySword.RETURNS[1] and _wr05_ready_key().begins_with("C/C/") \
                and t < clip_length - 0.00001
        if not passive_f1_offhand:
            heavy_sword.fit_grasp(grip_mix)
    if s04_legs and current_clip not in ["NEXUS_pose", "NEXUSpose"]:
        _fit_s04_stride(blend_weight)
    _enforce_leg_hinge_constraints()
    if somersault_authored and current_clip == BACK_SOMERSAULT_CLIP \
            and t >= float(animations[BACK_SOMERSAULT_CLIP]["length"]) - 0.000001 \
            and blend_weight >= 0.999999:
        # Only acknowledge a FULL, unblended terminal authored sample.
        # A render during the initial crossfade must not prematurely end it.
        somersault_final_pose_sampled = true
    if equipment_handler != null:
        equipment_handler.call("update_katana_visibility", current_clip, t)
        if not defer_r24_fit:
            equipment_handler.call("refresh_r24_motion")
    if is_instance_valid(head_c_proxy) and bones.has(RUN_HEAD_BONE_UUID):
        var standard_head: Node3D = bones[RUN_HEAD_BONE_UUID]
        head_c_proxy.quaternion = standard_head.quaternion
        head_c_proxy.scale = standard_head.scale
        head_c_proxy.position = head_c_proxy_base_position + (
            standard_head.position - bind_positions[RUN_HEAD_BONE_UUID])

## Blockbench/Three.js default is ZYX: Rz * Ry * Rx.
## Normalize multi-turn authoring values so large angles don't amplify numerical error.
func _blockbench_rotation(angles: Vector3) -> Quaternion:
    var x: float = deg_to_rad(wrapf(angles.x, -180.0, 180.0))
    var y: float = deg_to_rad(wrapf(angles.y, -180.0, 180.0))
    var z: float = deg_to_rad(wrapf(angles.z, -180.0, 180.0))
    return (Quaternion(Vector3.BACK, z) \
        * Quaternion(Vector3.UP, y) \
        * Quaternion(Vector3.RIGHT, x)).normalized()

## Shortest-arc spherical interpolation avoids Euler wrap and gimbal artifacts.
## Key poses are preserved exactly: only the in-between rotations change.
func _rotation_at(keys: Array, t: float) -> Quaternion:
    if keys.is_empty():
        return Quaternion.IDENTITY
    if t <= float(keys[0]["time"]):
        return keys[0]["quaternion"]
    for i in range(1, keys.size()):
        var end_t: float = float(keys[i]["time"])
        if t <= end_t:
            var start_t: float = float(keys[i - 1]["time"])
            var factor: float = clampf((t - start_t) / maxf(end_t - start_t, 0.000001), 0.0, 1.0)
            var a: Quaternion = keys[i - 1]["quaternion"]
            var b: Quaternion = keys[i]["quaternion"]
            return a.slerp(b, factor).normalized()
    return keys[keys.size() - 1]["quaternion"]

func _value_at(keys: Array, t: float) -> Vector3:
    if keys.is_empty():
        return Vector3.ZERO
    if t <= float(keys[0]["time"]):
        return keys[0]["value"]
    for i in range(1, keys.size()):
        var end_t: float = float(keys[i]["time"])
        if t <= end_t:
            var start_t: float = float(keys[i - 1]["time"])
            var factor: float = clampf((t - start_t) / maxf(end_t - start_t, 0.000001), 0.0, 1.0)
            return (keys[i - 1]["value"] as Vector3).lerp(keys[i]["value"], factor)
    return keys[keys.size() - 1]["value"]

func _to_v3(value: Variant) -> Vector3:
    if value is Array and value.size() >= 3:
        return Vector3(float(value[0]), float(value[1]), float(value[2]))
    return Vector3.ZERO

func get_sword_effect_mesh() -> MeshInstance3D:
    return sword_effect_mesh
