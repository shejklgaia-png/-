extends "res://scripts/main.gd"
## The training controller (main.gd) owns SERA's actions in both modes.
## Keep gesture capture, guide refresh, combo/guard/step gating and movement
## there. This scene supplies the locked part's world point and boss geometry,
## not a second input axis or a second action clock.
const BittaranScaffold = preload("res://scripts/sera_target_scaffold.gd")
const BittaranRig = preload("res://scripts/bittaran_rig.gd")
const SharedMaterialShading = preload("res://scripts/sera_fullbody_material_preview.gd")
const BittaranR5Visual = preload("res://scripts/bittaran_r5_visual.gd")
const BittaranLegWreck = preload("res://scripts/bittaran_leg_wreck.gd")
const BittaranSkin = preload("res://scripts/bittaran_skin.gd")
const BittaranR5Pose = preload("res://scripts/bittaran_r5_pose_controller.gd")
const BittaranR5Timing = preload("res://scripts/bittaran_r5_timing.gd")
const BittaranAI = preload("res://scripts/bittaran_ai.gd")
const BittaranFootIK = preload("res://scripts/bittaran_foot_ik.gd")
const BittaranParts = preload("res://scripts/bittaran_parts.gd")
const BALANCE = preload("res://scripts/bittaran_balance.gd")
const BittaranAttacks = preload("res://scripts/bittaran_attacks.gd")
const BittaranDirtFX = preload("res://scripts/bittaran_ground_fx.gd")
const BittaranSoundData = preload("res://assets/bittaran_sfx_data.gd")
const BittaranSweepLoopData = preload("res://assets/bittaran_sweep_loop_data.gd")
const BittaranRailgun = preload("res://scripts/bittaran_railgun.gd")
const BittaranSweepFXTrack = preload("res://scripts/bittaran_sweep_fx_track.gd")
const DOWN_CLEARANCE = preload("res://scripts/bittaran_down_clearance.gd")
const NAME_TEXT: String = "BITTARAN  /  ビットタラン"
# Developer-only controls scoped to this boss scene.
const DEBUG_LEG_BUTTONS_ENABLED: bool = true
const DEBUG_LEG_ORDER: Array[String] = [
    "leg_fl", "leg_fr", "leg_rl", "leg_rr"]
const DEBUG_LEG_LABELS: Dictionary = {
    "leg_fl": "前左 / BREAK",
    "leg_fr": "前右 / BREAK",
    "leg_rl": "後左 / BREAK",
    "leg_rr": "後右 / BREAK",
}
# Bittaran-only railgun pulse; both player HP and guard depletion scale.
const LASER_DAMAGE_MULTIPLIER: float = BALANCE.RAILGUN_DAMAGE_MULTIPLIER
const BOSS_WORLD_SCALE: float = 2.0
# Boss-only opening range: training's -8m start stays unchanged.
const BOSS_START_DISTANCE_METERS: float = 12.0
# Only for the fallback rig. The R5 sole hurts exactly where its steel is.
const STOMP_FOLLOW_WIDTH_MULTIPLIER: float = 1.50
const FRONT_STOMP_FOLLOW_WIDTH_MULTIPLIER: float = 1.80
const STOMP_REACH_HEIGHT_METERS: float = 2.0   # 立っている人の頭の高さ。足の裏がここまで下りると当たる
const STOMP_FOLLOW_MIN_HEIGHT_METERS: float = 0.18
# A step taken on the floor right at one of the boss' feet is a break-away: a
# little shorter than the ordinary one and far quicker off the mark.
const BOSS_FOOT_STEP_REACH_METERS: float = 5.0
const BOSS_FOOT_STEP_TRAVEL_METERS: float = 4.18
const BOSS_FOOT_STEP_LAUNCH_SPEED: float = 26.0
const BOSS_FOOT_STEP_MAX_HEIGHT_METERS: float = 0.16
# v434: isolate the actual 17:21 Blockbench rotations and positions first.
# No supporting-leg IK, pose-independent head tracking, contact snap,
# pre-attack stance, or dynamic body height compensation in this mode.
# Reintroduce support IK only after comparing source poses in Godot.
const BLOCKBENCH_SOURCE_REPLAY_ONLY: bool = false
# v435: keep v434 source keys, but enable ONLY the isolated diagonal
# locomotion IK and the three non-striking support limbs during attacks.
# The original 4k-line legacy torso/chest compensation is not reenabled.
const BLOCKBENCH_GAIT_SUPPORT_IK: bool = true
# The machine is given the time to go down: 5.4 s of collapse, then a pause.
const BOSS_DEATH_RESPAWN_SECONDS: float = 6.8
const BOSS_DEATH_SHOWN_SECONDS: float = 5.0
const ZOOM_SERA_MARGIN_X: float = 0.15   # 「調整」で寄せた時、セラを画面の左右の端からこの割合だけ離す
const ZOOM_ROOM_SPEED: float = 10.0      # そのために引く速さ m/s。一気に引くと画面が飛ぶ
# During attacks only the articulated chest can follow the player.
# The boss root, gait and planted support-foot positions stay fixed.
const ATTACK_CHEST_TURN_DEGREES_PER_SECOND: float = 100.0
# v409: the chest yaw is capped at a range a heavy quadruped torso
# can actually twist through. The old 140-degree cap (100 deg/s
# slew over the windup) let the BODY bone corkscrew up to ~127
# degrees on a STOMP when the player circled behind.
const ATTACK_CHEST_MAX_YAW_DEGREES: float = 60.0
# v409: the chest turns the ATTACKING LEG'S HIP CORNER toward the
# player, instead of facing a fixed 45 degrees across the arm.
# The corner bearings are the legs' rest hip positions in
# boss-local space (measured in-scene): the front hips sit ~34
# degrees off the nose, the rear hips ~146 degrees. The old
# formula applied the front-leg 45-degree offset to the rear legs
# too, so aiming a rear leg at a player behind asked the chest
# for ~135 degrees of yaw and the body twisted grotesquely;
# turning the rear corner toward that player needs only ~34.
const ATTACK_CHEST_CORNER_DEGREES: Dictionary = {
    "leg_fl": 34.4, "leg_fr": -33.8,
    "leg_rl": 145.8, "leg_rr": -146.0,
}
const DOWN_ESCAPE_SPEED_MPS: float = 15.0
const HEAD_TRACK_MAX_YAW_DEGREES: float = 90.0
# The returned/neutral FRONT ARM pivots form a mechanical head-look
# envelope, independent of whether the currently animated arm actually
# intersects the head. Reserve clearance before the returning shoulder.
const HEAD_ARM_RETURN_GUARD_DEGREES: float = 45.0
const HEAD_ARM_RETURN_MIN_YAW_DEGREES: float = 40.0
const HEAD_TRACK_DEGREES_PER_SECOND: float = 140.0
# HEAD looks down/up from its actual neck pivot: yaw first, then a LOCAL
# pitch, never roll. Only the part-break anticipation and shin clearance
# can translate it vertically. The player is followed through rotation.
const HEAD_PITCH_MIN_DEGREES: float = -90.0
const HEAD_PITCH_MAX_DEGREES: float = 90.0
const HEAD_PITCH_TURN_DEGREES_PER_SECOND: float = 120.0
const HEAD_PITCH_FILTER_PER_SECOND: float = 8.0
const HEAD_PITCH_MIN_HORIZONTAL_METERS: float = 0.55
const HEAD_VERTICAL_FILTER_PER_SECOND: float = 8.0
const HEAD_VERTICAL_MAX_SPEED_MPS: float = 1.40
# World-level HEAD is wider across planted shins than the old angled
# head. Clear REAL animated head/leg AABB overlap by raising the head
# (not tilting it) while its collision-safe yaw is still tracking.
const HEAD_VISUAL_OVERLAP_MAX_VOLUME_M3: float = 0.030
const HEAD_VISUAL_CLEARANCE_MAX_LIFT_METERS: float = 1.00
const HEAD_VISUAL_CLEARANCE_RELEASE_SPEED_MPS: float = 0.75
const HEAD_WINDUP_LIFT_METERS_PER_DEGREE: float = 0.0120
const HEAD_TRACK_STANDUP_START_FRACTION: float = 0.70
# A gentle, weaker head reacquisition starts at 70% ACTUAL upright pose.
# End the physical rise at only 60% head authority; the post-upright
# settle eases the remaining 40% in smoothly without a rotation snap.
const HEAD_TRACK_RISE_FOLLOW_WEIGHT: float = 0.60
const HEAD_TRACK_RECOVERY_DEGREES_PER_SECOND: float = 48.0
# Head yaw eases continuously from first overlap to zero speed at
# 20cm of oriented-mesh penetration. The knees begin folding earlier.
# tunneling. A narrow release hysteresis prevents short-range flicker.
const HEAD_LEG_ALLOWED_PENETRATION_METERS: float = (
    BittaranParts.HEAD_LEG_ALLOWED_PENETRATION_METERS)
const HEAD_TRACK_COLLISION_FILTER_PER_SECOND: float = 7.0
const HEAD_TRACK_COLLISION_RELEASE_PER_SECOND: float = 4.0
const HEAD_TRACK_COLLISION_DEADBAND_METERS: float = 0.004
const HEAD_TRACK_COLLISION_BRAKE_START_METERS: float = 0.14
const HEAD_TRACK_COLLISION_RELEASE_DEPTH_METERS: float = 0.17
const HEAD_TRACK_COLLISION_STOP_SAFETY_METERS: float = 0.0005
const HEAD_TRACK_COLLISION_SWEEP_STEPS: int = 8
# Close targets can cross the nose's local +/-Z plane, making atan2
# alternate between +/-PI. Keep a forward-facing denominator, a short
# near-field hold, and a low-pass on the desired yaw (not the mesh pose).
const HEAD_AIM_MIN_FORWARD_METERS: float = 0.70
const HEAD_AIM_HOLD_RADIUS_METERS: float = 0.50
const HEAD_AIM_NEAR_RADIUS_METERS: float = 2.20
const HEAD_AIM_NEAR_FILTER_PER_SECOND: float = 2.8
const HEAD_AIM_FAR_FILTER_PER_SECOND: float = 12.0
const HEAD_AIM_NEAR_DEADBAND_DEGREES: float = 1.8
# Bound near-field desired-yaw changes to 4deg per 60Hz physics tick
# even when the player alternates rapidly behind the head pivot.
const HEAD_AIM_NEAR_MAX_DEGREES_PER_SECOND: float = 240.0
# A depth change caused by one replanting knee cannot instantly release
# the 30cm stop. The latch releases only after a stable gap persists.
const HEAD_TRACK_COLLISION_ESCAPE_MIN_SPEED_FACTOR: float = 0.40
const HEAD_TRACK_COLLISION_ESCAPE_GUARD_METERS: float = 0.008
const HEAD_TRACK_COLLISION_RELEASE_HOLD_SECONDS: float = 0.12

var bittaran_rig: Node3D
var bittaran_railgun: Node3D
var boss_foot_step_commit: bool = false
var bittaran_visual_r5: Node3D
var bittaran_r5_load_stage: String = "SCENE"
var bittaran_r5_pose := BittaranR5Pose.new()
var bittaran_ai: RefCounted
var bittaran_foot_ik: RefCounted
var bittaran_motion: String = "Idle"
# Attack immediately when an actual foot can reach SERA.
# Safety/attack-recovery locks still apply; no gait-step quota.
var boss_name_label: Label
var victory_label: Label
var _validation_broken_parts: Array = []
var _validation_victory_awarded: bool = false
var _validation_receipt: Dictionary = {}
var _validation_result: Control
var _validation_return_approved: bool = false
var _validation_result_busy: bool = false
const ValidationResult = preload("res://scripts/sera_bittaran_result.gd")
var _validation_failed: bool = false
var _validation_supports: Array = []
const ValidationEconomy = preload("res://scripts/sera_validation_economy.gd")
var debug_defeat_button: Button
const TuningPanel = preload("res://scripts/bittaran_tuning_panel.gd")
var tuning_button: Button
var tuning_panel: Control
## この戦いの記録。調整の画面に、直前の戦いとして出す。
var fight_seconds: float = 0.0
var fight_hits: Dictionary = {}
var incoming_name: String = ""
var debug_leg_panel: Panel
var debug_leg_buttons: Dictionary = {}
# Local render-FPS readout for the Bittaran battle only.
var fps_label: Label
var fps_update_remaining: float = 0.0
var boss_death_particles: CPUParticles3D
var boss_death_elapsed: float = -1.0
var bittaran_head: Node3D
var boss_head_yaw: float = 0.0
var head_arm_return_yaw_limit_degrees: float = 65.0
var boss_head_pitch: float = 0.0
var head_look_filtered_pitch: float = 0.0
var boss_head_default_rotation: Quaternion = Quaternion.IDENTITY
var boss_head_rest_local_position: Vector3 = Vector3.ZERO
var head_player_rest_world_y: float = 0.0
var head_vertical_offset_world: float = 0.0
var head_visual_clearance_lift_world: float = 0.0
var boss_head_windup_start_yaw: float = 0.0
var head_neutral_overlap: Dictionary = {}
var head_neutral_component_overlap: Dictionary = {}
var head_collision_filtered_depth: float = 0.0
var head_collision_blocked: bool = false
var head_collision_release_elapsed: float = 0.0
var head_look_filtered_yaw: float = 0.0
var head_look_initialized: bool = false
var boss_downed_escaping: bool = false
var bittaran_attacks: RefCounted
var bittaran_attack_frame: Dictionary = {}
var bittaran_attack_cue: Label
var bittaran_attack_body_yaw: float = 0.0
var bittaran_shockwave: MeshInstance3D
var shockwave_elapsed: float = -1.0
var shockwave_half_extents: Vector2 = Vector2.ONE
# Measured from the actual final-rendered toe on every authored frame.
var stomp_follow_initial_y: float = -INF
var stomp_follow_apex_y: float = -INF
var stomp_follow_apex_passed: bool = false
var stomp_follow_previous_box: AABB = AABB()
var stomp_follow_previous_valid: bool = false
var stomp_follow_leg: String = ""
var stomp_follow_time: float = -1.0
var stomp_follow_landed: bool = false
# 下りてくる足が、立っている人に届く高さへ入った時の、足の中心。衝撃波を当たる範囲に合わせるのに使う。
var stomp_reach_from: Vector3 = Vector3.INF
var bittaran_dirt_fx: Node3D
var bittaran_leg_wreck: Node3D
var bittaran_sweep_fx_baked: bool = false
var bittaran_thud_audio: AudioStreamPlayer
# Four independent, creator-provided cues. Embedded Ogg data is available
# on Android before any asynchronous Godot audio import completes.
var bittaran_sfx_players: Dictionary = {}
var bittaran_sfx_event_counts: Dictionary = {}
var bittaran_attack_sfx_active: bool = false
# User-provided sweep rumble plays at normal pitch through the SOURCE hit window.
# A separate linear-gain three-second tail outlasts the real collision only.
const BITTARAN_SWEEP_LOOP_FADE_SECONDS: float = 3.0
const BITTARAN_SWEEP_LOOP_VOLUME_DB: float = 2.0
var bittaran_sweep_loop_audio: AudioStreamPlayer
var bittaran_sweep_loop_fade_remaining: float = 0.0
var bittaran_sweep_loop_was_hit_active: bool = false
var fall_vertical_shake_strength: float = 0.0
# 踏みつけの縦揺れ。強さは画面の高さに対する割合で持つ。
var stomp_jolt_strength: float = 0.0
var stomp_jolt_time: float = 0.0
# v454: gapless 174-BPM audio provided by the creator. The Ogg source
# must be included at this resource path for Android export; a user://
# fallback permits listening without rebuilding during development.
const BITTARAN_BGM_PATH: String = "res://assets/neural_flow_loop.ogg"
const BITTARAN_BGM_USER_PATH: String = "user://neural_flow_loop.ogg"
const BITTARAN_BGM_DURATION_SECONDS: float = 187.586207
var bittaran_bgm: AudioStreamPlayer
const BATTLE_BGM_CUE_DELAY := 0.55
var _mission_entry_pending: bool = false
var _battle_bgm_cued: bool = false
var impact_shake_strength: float = 0.0
var impact_shake_time: float = 0.0
var impact_shake_decay_rate: float = 11.0
# Keep SWEEP in a separate channel, so its shake can end EXACTLY
# with the authoritative hitbox instead of leaking through exponential decay.
var sweep_shake_strength: float = 0.0
var sweep_shake_interval_remaining: float = 0.0
var footfall_prev_stepping: Array[bool] = [false, false, false, false]
var last_attack_contact: Vector3 = Vector3.ZERO
var attack_contact_initialized: bool = false
var last_r5_fx_time: float = -1.0
# Real seconds on the authored fall and on the authored end; -1 = not playing.
var r5_down_clock: float = -1.0
# Another leg was broken while the hull was already down.
var r5_leg_gave_way: bool = false
var r5_defeat_clock: float = -1.0
var zoom_room: float = 0.0
var zoom_room_goal: float = 0.0

func _begin_tuning() -> void:
    BittaranTuning.begin(not SeraSave.validation_mode)


## 見た目だけを替える戦い(works_gate)が、ここで部品を差し替える。数値と動きはこの台本のまま。
func _new_boss_visual() -> Node3D:
    return BittaranR5Visual.new()


func _new_ground_fx() -> Node3D:
    return BittaranDirtFX.new()


func _new_boss_skin() -> RefCounted:
    return BittaranSkin.new()


func _new_leg_wreck() -> Node3D:
    return BittaranLegWreck.new()


func _ready() -> void:
    # 検証モードは報酬が付くので、端末に保存した調整は使わず、初期値で戦う。
    _begin_tuning()
    # Set before main._ready constructs player, boss and turret ViewEdges.
    # Only this battle opts into depth-resolved per-mesh visible-ID contacts;
    # no topological convex/hard-angle ribbons are drawn here.
    set_meta("sera_bittaran_id_outline", true)
    if SeraSave.validation_mode:
        _validation_supports = SeraSave.validation_begin_sortie()
    super._ready()
    _mission_entry_pending = get_tree().root.get_node_or_null("NexusMissionTransition") != null
    _prepare_neural_flow_bgm()
    if not _mission_entry_pending:
        begin_mission_battle.call_deferred()
    _initialize_bittaran_sfx()
    _initialize_bittaran_sweep_loop_audio()
    # Dedicated boss locomotion is not controlled by training-room settings.
    target_move_enabled = true
    if move_target_button != null:
        move_target_button.visible = false
    var layer := CanvasLayer.new()
    layer.name = "BittaranBattleLabels"
    layer.layer = 30
    add_child(layer)
    # Below the locked-part meter (151 + 8 + 7), with room for both titles.
    boss_name_label = _make_boss_label(layer, NAME_TEXT, 186.0, 20)
    # Device-side witness: labels the ACTUALLY attached renderer, not just
    # the repository version. Absence means the pre-R5 scene is still open.
    _show_boss_name()
    print("SERA_BITTARAN_RENDERER: ", "R5" if bittaran_visual_r5 != null else "fallback")
    victory_label = _make_boss_label(layer, "BITTARAN DEFEATED", 230.0, 26)
    victory_label.visible = false
    _build_bittaran_attack_cue(layer)
    if _debug_controls_shown():
        if not SeraSave.validation_mode:
            _build_debug_leg_buttons()
        _build_debug_defeat_button(layer)
    elif is_instance_valid(angle_debug_button):
        angle_debug_button.hide()
    if Edition.dev():
        _build_fps_label(layer)
    if not SeraSave.validation_mode and Edition.dev():
        _build_tuning(layer)
    if is_instance_valid(walk_trial):
        walk_trial.place(446.0)    # 「調整」の下
    _update_bittaran_lock_permissions()



func _show_boss_name() -> void:
    boss_name_label.text = NAME_TEXT + ("  HARD" if BittaranTuning.on and BittaranTuning.level == "hard" else "")
    if Edition.dev():
        boss_name_label.text += "  [R5]" if bittaran_visual_r5 != null \
            else "  [R5 読込エラー: " + bittaran_r5_load_stage + "]"


func _build_tuning(layer: CanvasLayer) -> void:
    tuning_button = Button.new()
    tuning_button.name = "BittaranTuningButton"
    tuning_button.text = "調整"
    tuning_button.theme = LaboTypography.common_theme()
    tuning_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    tuning_button.focus_mode = Control.FOCUS_NONE
    tuning_button.add_theme_font_override("font", LaboTypography.control_font())
    tuning_button.add_theme_font_size_override("font_size", 24)
    tuning_button.add_theme_stylebox_override("normal", LaboTypography.terminal_segment_style("normal"))
    layer.add_child(tuning_button)
    tuning_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
    tuning_button.offset_left = 14.0
    tuning_button.offset_right = 124.0
    # 制作用の脚ボタンが出ている時は、その下に置く。
    tuning_button.offset_top = 376.0 if _debug_controls_shown() else 276.0
    tuning_button.offset_bottom = tuning_button.offset_top + 60.0
    var front := CanvasLayer.new()
    front.name = "BittaranTuningLayer"
    front.layer = 95
    add_child(front)
    tuning_panel = TuningPanel.new()
    tuning_panel.name = "BittaranTuningPanel"
    front.add_child(tuning_panel)
    tuning_panel.connect("restart_requested", _restart_fight)


func _tuning_button_at(position: Vector2) -> bool:
    return is_instance_valid(tuning_button) and tuning_button.is_visible_in_tree() \
        and tuning_button.get_global_rect().has_point(position)


## 戦闘を止めて調整の画面を開く。押さえていた指は、離した扱いにする。
func _open_tuning() -> void:
    gesture_active = false
    gesture_suppressed_from_damage = false
    gesture_suppressed_from_landing = false
    direction_input = Vector2.ZERO
    jump_flick_samples.clear()
    current_touch = -1
    step_hud_touch = -1
    mouse_down = false
    step_hud_mouse_press = false
    touch_ui.call("hide_drag")
    if guard_active and not keyboard_guard_held:
        _set_guard(false)
    tuning_panel.call("open")


## 位置、体力、ボスを始めの状態へ戻す。
func _restart_fight() -> void:
    if training_ko_remaining > 0.0:
        training_ko_remaining = 0.0001
        _tick_training_ko(1.0)
    hit_stop_remaining = 0.0
    rig.call("set_combat_paused", false)
    if combat_state != CombatState.IDLE:
        _cancel_attack()
    if step_active:
        _finish_side_step(false)
    _set_guard(false)
    queued_step_flick = Vector2.ZERO
    queued_tap = false
    _show_boss_name()
    _load_part_stats()
    player_hp = float(part_stats.get("max_hp", 800.0))
    energy = TEST_EN_MAX
    shield = TEST_SH_MAX
    energy_exhausted = false
    guard_break_remaining = 0.0
    down_remaining = 0.0
    damage_reaction_active = false
    stagger_rest_until = 0.0
    rig.call("finish_damage", false)
    SURFACE_WEAR.apply_player(rig, player_hp, player_hp)
    _reset_target_after_respawn()
    player.position = Vector3.ZERO
    player.velocity = Vector3.ZERO
    player.reset_physics_interpolation()
    target.reset_physics_interpolation()
    camera_last_separation = -1.0
    _refresh_player_hp_bar()
    _refresh_hp_bar()


func _note_fight(won: bool) -> void:
    if tuning_panel == null or fight_seconds < 1.0:
        return
    var hits: Array[String] = []
    for name in ["踏みつけ", "弾き", "なぎ払い", "背中の砲"]:
        if int(fight_hits.get(name, 0)) > 0:
            hits.append("%s%d" % [name, fight_hits[name]])
    var left := "残り体力%d%%" % roundi(100.0 * player_hp / maxf(1.0, float(part_stats.get("max_hp", 800.0)))) if won else "ボスの残り%d" % target_hp
    tuning_panel.set("last_fight", "前回 %s %d:%02d / %s / %s" % ["撃破" if won else "敗北",
        int(fight_seconds) / 60, int(fight_seconds) % 60, left, "被弾 " + "・".join(hits) if not hits.is_empty() else "被弾なし"])


func _on_enemy_projectile_hit(world_position: Vector3, incoming_direction: Vector3, is_bullet: bool,
        attack_type: int, non_staggering: bool = false, damage_multiplier: float = 1.0) -> void:
    incoming_name = ["背中の砲", "弾き", "踏みつけ", "なぎ払い"][clampi(attack_type, 0, 3)]
    super._on_enemy_projectile_hit(world_position, incoming_direction, is_bullet, attack_type, non_staggering, damage_multiplier)
    incoming_name = ""


## The creator's buttons belong to the project source; the installed app
## (an exported build) never shows them.
static func _debug_controls_shown() -> bool:
    return OS.has_feature("editor") and Edition.dev()


## Four independent creator-only buttons. Existing base _input uses raw
## touch/mouse hit testing, so never let Control buttons receive a duplicate.
func _build_debug_leg_buttons() -> void:
    if not DEBUG_LEG_BUTTONS_ENABLED:
        return
    var layer: CanvasLayer = get_node_or_null(
        "BittaranBattleLabels") as CanvasLayer
    if layer == null:
        return
    debug_leg_panel = Panel.new()
    debug_leg_panel.name = "BittaranLegBreakDebug"
    debug_leg_panel.theme = LaboTypography.common_theme()
    debug_leg_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var background := StyleBoxFlat.new()
    background.bg_color = Color(0.06, 0.13, 0.18, 0.88)
    background.border_color = Color("#55798A")
    background.set_border_width_all(1)
    background.set_corner_radius_all(3)
    debug_leg_panel.add_theme_stylebox_override("panel", background)
    layer.add_child(debug_leg_panel)
    # Full-width strip beneath the boss title / victory label, instead of
    # the previous 2x2 grid covering the middle of the play field.
    debug_leg_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    debug_leg_panel.offset_left = 14.0
    debug_leg_panel.offset_right = -14.0
    debug_leg_panel.offset_top = 276.0
    debug_leg_panel.offset_bottom = 368.0

    var caption := Label.new()
    caption.name = "LegBreakDebugTitle"
    caption.text = "DEBUG  /  LEG BREAK"
    caption.position = Vector2(12.0, 5.0)
    caption.size = Vector2(570.0, 27.0)
    caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    caption.add_theme_font_override(
        "font", LaboTypography.tracked_data_font())
    caption.add_theme_font_size_override("font_size", 16)
    caption.add_theme_color_override("font_color", Color("#9eb6c3"))
    debug_leg_panel.add_child(caption)

    # One responsive horizontal row. Expand-fill keeps four equally sized
    # touch targets aligned on the 720px portrait design viewport.
    var row := HBoxContainer.new()
    row.name = "LegBreakDebugRow"
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_theme_constant_override("separation", 8)
    debug_leg_panel.add_child(row)
    row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    row.offset_left = 10.0
    row.offset_right = -10.0
    row.offset_top = 38.0
    row.offset_bottom = 82.0

    for i in range(DEBUG_LEG_ORDER.size()):
        var id: String = DEBUG_LEG_ORDER[i]
        var button := Button.new()
        button.name = "Break_" + id
        button.text = str(DEBUG_LEG_LABELS[id])
        button.custom_minimum_size = Vector2(128.0, 44.0)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.mouse_filter = Control.MOUSE_FILTER_IGNORE
        button.focus_mode = Control.FOCUS_NONE
        button.add_theme_font_override("font", LaboTypography.control_font())
        button.add_theme_font_size_override("font_size", 17)
        button.add_theme_stylebox_override(
            "normal", LaboTypography.terminal_segment_style("normal"))
        button.add_theme_stylebox_override(
            "hover", LaboTypography.terminal_segment_style("hover"))
        button.add_theme_stylebox_override(
            "pressed", LaboTypography.terminal_segment_style("pressed"))
        button.add_theme_stylebox_override(
            "disabled", LaboTypography.terminal_segment_style("disabled"))
        button.add_theme_color_override("font_color", Color("#d4e5ed"))
        button.add_theme_color_override(
            "font_disabled_color", Color("#6c8592"))
        row.add_child(button)
        debug_leg_buttons[id] = button
    _sync_debug_leg_buttons()


# Lightweight render-FPS display in the right side of the existing debug
# header. CanvasLayer 30 stays above the world and below nothing interactive.
# Separate from the leg-break panel, so disabling its buttons keeps FPS shown.
func _build_fps_label(layer: CanvasLayer) -> void:
    fps_label = Label.new()
    fps_label.name = "BittaranRenderFPS"
    fps_label.text = "FPS --"
    fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(fps_label)
    fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    fps_label.offset_left = -135.0
    fps_label.offset_right = -25.0
    fps_label.offset_top = 280.0
    fps_label.offset_bottom = 309.0
    fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    fps_label.add_theme_font_override(
        "font", LaboTypography.tracked_data_font())
    fps_label.add_theme_font_size_override("font_size", 16)
    fps_label.add_theme_color_override("font_color", Color("#c8ebff"))
    fps_update_remaining = 0.0


func _sync_debug_leg_buttons() -> void:
    if debug_leg_buttons.is_empty():
        return
    for id in DEBUG_LEG_ORDER:
        var button: Button = debug_leg_buttons.get(id) as Button
        if button == null:
            continue
        var intact: bool = target_parts != null and bool(
            target_parts.call("is_intact", id))
        button.disabled = not intact or target_hp <= 0
        var normal_label: String = str(DEBUG_LEG_LABELS[id])
        button.text = (normal_label if intact
            else normal_label.replace("BREAK", "DONE"))


func _debug_leg_button_at(position: Vector2) -> String:
    if not DEBUG_LEG_BUTTONS_ENABLED or debug_leg_panel == null or (
            not debug_leg_panel.is_visible_in_tree()):
        return ""
    # Disabled buttons still consume touch; they must never fire a sword tap.
    for id in DEBUG_LEG_ORDER:
        var button: Button = debug_leg_buttons.get(id) as Button
        if button != null and button.get_global_rect().has_point(position):
            return id
    return ""


## Fracture only this limb's independent gauge, preserving actual common
## boss HP, player guard and recorded sword hit counters.
## Delegate the resulting collapse to exactly the real combat down handler.
func _debug_break_leg(id: String) -> bool:
    if SeraSave.validation_mode:
        return false
    if not DEBUG_LEG_BUTTONS_ENABLED or (
            not DEBUG_LEG_ORDER.has(id)) or (
            target_parts == null or bittaran_foot_ik == null) or (
            target_hp <= 0 or training_ko_remaining > 0.0) or (
            not bool(target_parts.call("is_intact", id))):
        return false
    var remaining: float = float(target_parts.call(
        "get_part_integrity", id))
    if remaining <= 0.0:
        return false
    var entries: Dictionary = target_parts.get("parts")
    var entry: Dictionary = entries.get(id, {})
    var mitigation: float = clampf(
        float(entry.get("break_defense", 0.0)), 0.0, 0.99)
    var raw_break: float = remaining / (1.0 - mitigation) + 1.0
    var result: Dictionary = target_parts.call(
        "apply_part_hit", id, 0.0, raw_break)
    if not bool(result.get("broken", false)) or (
            str(result.get("kind", "")) != "leg"):
        return false
    target_parts.call("trigger_part_hit_fx", id, HIT_FLASH_SECONDS)
    # A test break during an authored foot attack must retain the real
    # stomp-windup interruption, just like an ordinary melee fracture.
    var attacking_leg_at_hit: String = (str(
        bittaran_rig.get("authored_leg_id")) if bittaran_rig != null else "")
    var active_at_hit: bool = (bittaran_rig != null and not str(
        bittaran_rig.get("active_authored_attack")).is_empty()
        and not attacking_leg_at_hit.is_empty())
    _handle_bittaran_leg_break(
        id, result, active_at_hit, attacking_leg_at_hit)
    _sync_debug_leg_buttons()
    _refresh_numeric_status_hud()
    _update_bittaran_lock_permissions()
    print("BITTARAN_DEBUG_LEG_BREAK: ", id,
        " broken_legs=", int(result.get("broken_legs", 0)))
    return true


func _input(event: InputEvent) -> void:
    if SeraSave.validation_mode and target_hp <= 0 and not _validation_return_approved:
        if _validation_result == null or bool(_validation_result.call("handle_action_pointer",event)):
            get_viewport().set_input_as_handled()
        return
    if _mission_entry_pending or _returning_to_nexus:
        get_viewport().set_input_as_handled()
        return
    if event is InputEventScreenTouch and event.pressed:
        if _tuning_button_at(event.position):
            get_viewport().set_input_as_handled()
            _open_tuning()
            return
        if _debug_defeat_at(event.position):
            step_hud_touch = event.index
            get_viewport().set_input_as_handled()
            _debug_defeat_bittaran()
            return
        var id: String = _debug_leg_button_at(event.position)
        if not id.is_empty():
            step_hud_touch = event.index
            _debug_break_leg(id)
            get_viewport().set_input_as_handled()
            return
    elif not OS.has_feature("mobile") and (
            event is InputEventMouseButton and event.pressed and
            event.button_index == MOUSE_BUTTON_LEFT):
        if _tuning_button_at(event.position):
            get_viewport().set_input_as_handled()
            _open_tuning()
            return
        if _debug_defeat_at(event.position):
            step_hud_mouse_press = true
            get_viewport().set_input_as_handled()
            _debug_defeat_bittaran()
            return
        var id: String = _debug_leg_button_at(event.position)
        if not id.is_empty():
            step_hud_mouse_press = true
            _debug_break_leg(id)
            get_viewport().set_input_as_handled()
            return
    super._input(event)

## Only Bittaran's battle scene owns this player: no training-room
## BGM leakage. ResourceLoader loads Godot's imported Ogg on desktop
## and Android. The user:// fallback loads a development-time Ogg
## placed in the application's writable folder when the imported
## asset has not yet been copied into the repository.
## Load the imported stream when possible. On Android a fresh Git
## sync can leave an .ogg source present before the editor finishes
## generating the .godot imported cache; load the raw Vorbis bytes
## in that case instead of silently skipping music.
# A committed encounter always prepares this exact stream, even on direct
# battle launch. Read it while constructing the boss, after the player/GRAVE
# startup load. No new player, seek, fade or audible playback is introduced.
var _entry_bgm_request := false

func _prepare_neural_flow_bgm() -> void:
    var music: AudioStream = null
    var loaded_via: String = ""
    if _entry_bgm_request:
        _entry_bgm_request = false
        music = ResourceLoader.load_threaded_get(BITTARAN_BGM_PATH) as AudioStream
        if music != null:
            loaded_via = "imported"
    if music == null and ResourceLoader.exists(BITTARAN_BGM_PATH):
        music = ResourceLoader.load(BITTARAN_BGM_PATH) as AudioStream
        if music != null:
            loaded_via = "imported"
    if music == null and FileAccess.file_exists(BITTARAN_BGM_PATH):
        var ogg_bytes: PackedByteArray = FileAccess.get_file_as_bytes(
            BITTARAN_BGM_PATH)
        if ogg_bytes.size() > 0:
            music = AudioStreamOggVorbis.load_from_buffer(ogg_bytes)
            if music != null:
                loaded_via = "direct-res"
    if music == null and FileAccess.file_exists(
            BITTARAN_BGM_USER_PATH):
        music = AudioStreamOggVorbis.load_from_file(
            BITTARAN_BGM_USER_PATH)
        if music != null:
            loaded_via = "user-fallback"
    if music == null:
        push_error("SERA_BGM_MISSING: Cannot load Neural Flow at "
            + BITTARAN_BGM_PATH + "; check Godot audio import")
        return
    if music is AudioStreamOggVorbis:
        var ogg: AudioStreamOggVorbis = music
        ogg.bpm = 174.0
        ogg.bar_beats = 4
        ogg.beat_count = 544
        ogg.loop = true
        ogg.loop_offset = 0.0
    bittaran_bgm = AudioStreamPlayer.new()
    bittaran_bgm.name = "NeuralFlowBGM"
    bittaran_bgm.bus = "Master"
    # Give the boss's attack warning a clear spectral/dynamic lead.
    bittaran_bgm.volume_db = -8.0
    bittaran_bgm.stream = music
    add_child(bittaran_bgm)
    print("SERA_BGM_PREPARED: ", loaded_via, " length=", music.get_length())

# The reveal is complete before gameplay starts. Direct battle launches
# also receive the same short cue delay, without waiting for an overlay.
func begin_mission_battle() -> void:
    _mission_entry_pending = false
    if _battle_bgm_cued:
        return
    _battle_bgm_cued = true
    await get_tree().create_timer(BATTLE_BGM_CUE_DELAY, false).timeout
    if not is_inside_tree() or not is_instance_valid(bittaran_bgm):
        return
    # Start at the normal mix level immediately; no fade-in or crossfade.
    bittaran_bgm.play(0.0)
    print("SERA_BGM_STARTED: playing=", bittaran_bgm.playing)
    call_deferred("_verify_neural_flow_bgm")


func _verify_neural_flow_bgm() -> void:
    if bittaran_bgm == null or bittaran_bgm.stream == null:
        return
    if not bittaran_bgm.playing:
        bittaran_bgm.play()
    if not bittaran_bgm.playing:
        push_error("SERA_BGM_PLAY_FAILED: Neural Flow stream loaded, "
            + "but AudioStreamPlayer did not start")


func _make_boss_label(parent: CanvasLayer, caption: String,
        y: float, font_size: int) -> Label:
    var label := Label.new()
    label.name = "BittaranName" if caption == NAME_TEXT else "BittaranVictory"
    label.text = caption
    label.set_anchors_preset(Control.PRESET_TOP_WIDE)
    label.offset_top = y
    label.offset_bottom = y + 34.0
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color("#c8ebff"))
    parent.add_child(label)
    return label

# Display-only melee phase cue. No predicted hit area, input target,
# or timing changes. The existing victory row is reused while alive.
func _build_bittaran_attack_cue(layer: CanvasLayer) -> void:
    bittaran_attack_cue = Label.new()
    bittaran_attack_cue.name = "BittaranAttackPhaseCue"
    bittaran_attack_cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bittaran_attack_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bittaran_attack_cue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    bittaran_attack_cue.add_theme_font_override("font", LaboTypography.control_font())
    bittaran_attack_cue.add_theme_font_size_override("font_size", 24)
    bittaran_attack_cue.add_theme_color_override("font_color", Color("#e8f4ff"))
    bittaran_attack_cue.add_theme_color_override("font_outline_color", Color("#102029"))
    bittaran_attack_cue.add_theme_constant_override("outline_size", 5)
    layer.add_child(bittaran_attack_cue)
    bittaran_attack_cue.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    bittaran_attack_cue.offset_left = 14.0
    bittaran_attack_cue.offset_right = -14.0
    bittaran_attack_cue.offset_top = 230.0
    bittaran_attack_cue.offset_bottom = 264.0
    bittaran_attack_cue.hide()


func _refresh_bittaran_attack_cue() -> void:
    if not is_instance_valid(bittaran_attack_cue):
        return
    if _mission_entry_pending or _returning_to_nexus or target_hp <= 0.0 or (
            player_hp <= 0.0 or training_ko_remaining > 0.0 or
            _bittaran_weapons_downed() or bittaran_attack_frame.is_empty()):
        bittaran_attack_cue.hide()
        return
    var frame: Dictionary = bittaran_attack_frame
    var kind: String = str(frame.get("kind", ""))
    var attack_name: String = str({
        "stomp": "踏みつけ", "kick": "弾き", "sweep": "なぎ払い"
    }.get(kind, ""))
    if attack_name.is_empty():
        bittaran_attack_cue.hide()
        return
    var phase: String = str(frame.get("phase", ""))
    var aim_state: String = str(frame.get("presentation_aim_state", ""))
    var caption: String = "準備"
    var active_hit: bool = bool(frame.get("hit_window", false))
    if kind == "stomp":
        # Stomp damage follows the measured descending toe, not source hit_window.
        active_hit = (phase == "entry" or phase == "windup" or phase == "strike") and (
            stomp_follow_apex_passed and not stomp_follow_landed)
    if bool(frame.get("stance_prepare", false)):
        caption = "準備"
    elif active_hit:
        caption = "！ 攻撃動作"
    elif phase == "recovery":
        caption = "復帰動作"
    elif phase == "hold":
        caption = "保持"
    elif aim_state == "tracking":
        caption = "↻ 照準追従"
    elif aim_state == "fixed":
        # The sweep is source-locked; no claim about an exact safe area.
        caption = "◆ 軌道固定" if kind == "sweep" else "◆ 照準追従終了"
    elif phase == "strike":
        caption = "攻撃動作"
    var message: String = attack_name + "  /  " + caption
    if bittaran_attack_cue.text != message:
        bittaran_attack_cue.text = message
    bittaran_attack_cue.show()


var lock_flare_age := 0.0

func _dodge_first() -> bool:
    var pose: Dictionary = bittaran_attack_frame.get("r5", {})
    return BittaranTuning.on and BittaranTuning.bool_sure_step and not pose.is_empty() and bittaran_attacks != null \
        and not bool(bittaran_attacks.get("hit_consumed")) and float(pose["t"]) < float(pose["hit_end"])


## 背中の砲も数える。光が縮んで撃つ直前から、光線が消えるまで。脚の攻撃と違い、歩いた後の払いにだけ使う。
func _threatened() -> bool:
    if super._threatened():
        return true
    if bittaran_railgun == null or not bool(bittaran_railgun.get("ready_to_fire")) or _bittaran_weapons_downed():
        return false
    var t := float(bittaran_railgun.get("elapsed"))
    return t > BittaranRailgun.FLASH_END - 0.8 and t < BittaranRailgun.BEAM_END


## 空を切って、引き戻すまで床に残っている脚。機体か盾で受け止めた時は開かない。
func open_leg_id() -> String:
    return str(bittaran_attack_frame.get("id", "")) if open_leg_left() > 0.0 else ""

## 開いている時間の残り。1で開いた瞬間、0で閉じる。
func open_leg_left() -> float:
    var pose: Dictionary = bittaran_attack_frame.get("r5", {})
    if not BittaranTuning.on or pose.is_empty() or bittaran_attacks == null or bool(bittaran_attacks.get("hit_consumed")):
        return 0.0
    var t: float = float(pose["t"])
    var from: float = float(pose["hit_end"])
    if t < from:
        return 0.0
    return clampf((float(pose["home"]) - t) / (float(pose["home"]) - from), 0.0, 1.0)


func _target_health_cap() -> int:
    return BALANCE.max_hp()


func _build_target() -> void:
    if not ResourceLoader.has_cached(BITTARAN_BGM_PATH) and ResourceLoader.exists(BITTARAN_BGM_PATH, "AudioStream"):
        _entry_bgm_request = ResourceLoader.load_threaded_request(BITTARAN_BGM_PATH, "AudioStream", false) == OK
    # Set the actual boss health before main builds HUD and combat nodes.
    target_hp = _target_health_cap()
    # Install the common root without building and discarding training parts
    # and their movement solids.
    var core_size := Vector3(
        TARGET_HALF_SIZE * 2.0, TARGET_HALF_SIZE * 2.0, TARGET_BODY_HALF_DEPTH * 2.0)
    var scaffold := BittaranScaffold.create_anchor(
        self, Vector3(0, TARGET_BASE_HEIGHT, -8.0), core_size,
        TARGET_COLLISION_LAYER)
    target = scaffold.target
    target_mesh = scaffold.marker
    target_collider = scaffold.collider
    target_motion = TARGET_MOTION_SCRIPT.new()
    target_material = target_mesh.material_override as StandardMaterial3D
    # Do not change the existing outline-root registration/ID ordering.
    var anchor_ink := OUTLINE_SCRIPT.new()
    anchor_ink.name = "ViewEdges"
    target_mesh.add_child(anchor_ink)
    target_floor_mark = BittaranScaffold.add_floor_mark(self, target)
    target.position.z = -BOSS_START_DISTANCE_METERS
    if target_floor_mark != null:
        target_floor_mark.position.z = -BOSS_START_DISTANCE_METERS
    # Scale the full target root (model, lock positions and collision shapes)
    # as one object; scaling the mesh alone would leave combat hits behind.
    target.scale = Vector3.ONE * BOSS_WORLD_SCALE
    target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    target_mesh.visible = false
    bittaran_rig = BittaranRig.new()
    bittaran_rig.name = "BittaranRig"
    # The authored head faces -Z; SERA's target-space forward is +Z.
    # Only the model turns 180 degrees here; AI owns the root yaw.
    bittaran_rig.rotation.y = PI
    bittaran_rig.position.y = (
        0.0 if BLOCKBENCH_SOURCE_REPLAY_ONLY or (
            BLOCKBENCH_GAIT_SUPPORT_IK) else -1.12)
    target.add_child(bittaran_rig)
    bittaran_visual_r5 = _new_boss_visual()
    bittaran_visual_r5.name = "BittaranVisualR5"
    target.add_child(bittaran_visual_r5)
    if bool(bittaran_visual_r5.call("setup")):
        bittaran_visual_r5.call("show_pose", "Wait", 0.0)
        var sole: float = INF
        for leg in ["fl", "fr", "rl", "rr"]:
            var bound: AABB = bittaran_visual_r5.call("render_world_box", "foot_" + leg)
            if bound.has_volume():
                sole = minf(sole, bound.position.y)
        if is_finite(sole):
            bittaran_visual_r5.position.y -= sole / maxf(
                absf(target.global_basis.get_scale().y), 0.001)
        bittaran_r5_pose.prime_root(target)
        bittaran_rig.hide()
        SharedMaterialShading.apply_to_subtree(bittaran_visual_r5, true, true)
        var ink := preload("res://scripts/sera_view_edges.gd").new()
        ink.name = "ViewEdges"
        bittaran_visual_r5.add_child(ink)
    else:
        bittaran_r5_load_stage = str(bittaran_visual_r5.get("load_stage"))
        push_error("Bittaran R5 visual unavailable; preserving the source rig")
        bittaran_visual_r5.queue_free()
        bittaran_visual_r5 = null
    var model: Node3D = bittaran_visual_r5 if bittaran_visual_r5 != null else bittaran_rig
    var railgun_body := model.find_child("Body", true, false) as Node3D
    if railgun_body != null:
        bittaran_railgun = BittaranRailgun.new()
        bittaran_railgun.name = "IndependentDorsalRailgun"
        railgun_body.add_child(bittaran_railgun)
        if not bool(bittaran_railgun.call("setup", bittaran_rig, bittaran_visual_r5)):
            push_error("Bittaran: dorsal presentation setup failed")
    bittaran_head = bittaran_rig.find_child("Head", true, false) as Node3D
    if bittaran_head != null:
        boss_head_default_rotation = bittaran_head.quaternion
        boss_head_rest_local_position = bittaran_head.position
        head_arm_return_yaw_limit_degrees = _head_arm_return_yaw_limit()
        if player != null:
            head_player_rest_world_y = player.global_position.y
        head_vertical_offset_world = 0.0
        head_visual_clearance_lift_world = 0.0
    bittaran_ai = BittaranAI.new()
    bittaran_ai.set("use_r5_motion_pace", bittaran_visual_r5 != null)
    bittaran_ai.call("reset")
    bittaran_foot_ik = BittaranFootIK.new()
    if not bool(bittaran_foot_ik.call("setup", bittaran_rig,
            BLOCKBENCH_SOURCE_REPLAY_ONLY or BLOCKBENCH_GAIT_SUPPORT_IK)):
        push_error("Bittaran: four-leg IK setup failed")
    if BLOCKBENCH_SOURCE_REPLAY_ONLY or BLOCKBENCH_GAIT_SUPPORT_IK:
        # Calibrate just the single VISUAL ROOT to the authored Wait
        # foot plane. This is a fixed initial placement (not IK).
        # No per-animation / per-mesh offsets or torso poses are changed.
        var min_wait_sole_y: float = INF
        var meshes: Dictionary = bittaran_rig.get("mesh_nodes_by_uuid")
        for uid in meshes.keys():
            var piece: MeshInstance3D = meshes[uid]
            if piece.name.begins_with("FrontFoot_") or (
                    piece.name.begins_with("RearFoot_")):
                min_wait_sole_y = minf(min_wait_sole_y, float(
                    bittaran_rig.call("_ground_mesh_lowest_world_y",
                        str(uid))))
        if is_finite(min_wait_sole_y):
            var root_parent_scale: float = maxf(absf(
                target.global_basis.get_scale().y), 0.001)
            bittaran_rig.position.y += (
                -min_wait_sole_y / root_parent_scale)
    if BLOCKBENCH_GAIT_SUPPORT_IK:
        bittaran_rig.set("source_ground_ik_active", true)
        # Save the fixed Blockbench-ground placement as the true respawn
        # height; setup(source_only=true) recorded the root BEFORE
        # the initial floor adjustment.
        bittaran_foot_ik.set(
            "rest_actor_local_y", bittaran_rig.position.y)
        if not bool(bittaran_foot_ik.call("initialize_source_ground_ik")):
            push_error("Bittaran: v435 simple skeletal IK setup failed")
    # Install the real boss lock and damage adapter on the shared anchor.
    target_parts = BittaranParts.new()
    target_parts.name = "BittaranTargetParts"
    target_mesh.add_child(target_parts)
    if not bool(target_parts.call("setup_bittaran", model, target_collider)):
        push_error("Bittaran: six-part lock adapter failed")
    # The shared physical HEAD/leg AABBs form a self-contact constraint
    # on down. Godot cannot collide sibling shapes on one AnimatableBody3D.
    bittaran_foot_ik.call("set_collision_parts", target_parts)
    # The railgun now has an independent WORLD transform. The authored
    # floor/IK calibration above moves the rig AFTER gun.setup(), so sync
    # its pivot here before the first beam/contact/camera query.
    if bittaran_railgun != null:
        bittaran_railgun.call("_level_mount")
    bittaran_attacks = BittaranAttacks.new()
    bittaran_attacks.set("use_r5", bittaran_visual_r5 != null)
    if bittaran_railgun != null:
        SharedMaterialShading.apply_to_subtree(bittaran_railgun, false, true)
    _build_bittaran_shockwave()
    _build_boss_death_particles()

func _build_bittaran_shockwave() -> void:
    # 衝撃波、土煙、破片、ひびは、まとめて bittaran_ground_fx.gd が描く。
    bittaran_shockwave = null
    bittaran_dirt_fx = _new_ground_fx()
    bittaran_dirt_fx.name = "BittaranDirtFX"
    add_child(bittaran_dirt_fx)
    if bittaran_visual_r5 != null:
        # 斬られた瞬間の光と、体力で増える傷。いつ何段目かは bittaran_parts が知らせる。
        var skin := _new_boss_skin()
        skin.call("setup", bittaran_visual_r5)
        target_parts.set("skin", skin)
        bittaran_leg_wreck = _new_leg_wreck()
        bittaran_leg_wreck.name = "BittaranLegWreck"
        add_child(bittaran_leg_wreck)
        bittaran_leg_wreck.call("setup", bittaran_visual_r5, bittaran_dirt_fx.get("dust_sprite_mesh"), skin)
    bittaran_thud_audio = AudioStreamPlayer.new()
    bittaran_thud_audio.name = "BittaranThud"
    bittaran_thud_audio.stream = _make_bittaran_thud()
    bittaran_thud_audio.volume_db = -6.0
    bittaran_thud_audio.max_polyphony = 3
    add_child(bittaran_thud_audio)


func _initialize_bittaran_sfx() -> void:
    var encoded: Dictionary = {
        "footstep": BittaranSoundData.FOOTSTEP,
        "arm": BittaranSoundData.ARM,
        "collapse": BittaranSoundData.COLLAPSE,
        "punch": BittaranSoundData.PUNCH
    }
    var gain_db: Dictionary = {
        "footstep": -13.0, "arm": 4.0,
        "collapse": -4.0, "punch": -4.0
    }
    for cue in encoded:
        var pcm: PackedByteArray = Marshalls.base64_to_raw(str(encoded[cue]))
        var stream: AudioStreamOggVorbis = (
            AudioStreamOggVorbis.load_from_buffer(pcm))
        if stream == null:
            push_error("BITTARAN_SFX_MISSING: " + str(cue))
            continue
        stream.loop = false
        var channel := AudioStreamPlayer.new()
        channel.name = "BittaranSFX_" + str(cue)
        channel.stream = stream
        channel.volume_db = float(gain_db[cue])
        channel.max_polyphony = 2
        add_child(channel)
        bittaran_sfx_players[cue] = channel
        bittaran_sfx_event_counts[cue] = 0


func _play_bittaran_sound(cue: String) -> void:
    var channel: AudioStreamPlayer = (
        bittaran_sfx_players.get(cue, null) as AudioStreamPlayer)
    if channel == null:
        return
    channel.play()
    bittaran_sfx_event_counts[cue] = (
        int(bittaran_sfx_event_counts.get(cue, 0)) + 1)


func _tick_bittaran_attack_sfx() -> void:
    # The stance is a preparation step, not the authored attack motion.
    # A latched entry triggers exactly once per attack, regardless of
    # animation speed, frame rate or consecutive attacks of the same kind.
    var playing: bool = not bittaran_attack_frame.is_empty() and (
        not bool(bittaran_attack_frame.get("stance_prepare", false)))
    if playing and not bittaran_attack_sfx_active:
        _play_bittaran_sound("arm")
    bittaran_attack_sfx_active = playing



func _initialize_bittaran_sweep_loop_audio() -> void:
    var bytes: PackedByteArray = Marshalls.base64_to_raw(
        BittaranSweepLoopData.SWEEP)
    var stream: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_buffer(bytes)
    if stream == null:
        push_error("BITTARAN_SWEEP_LOOP_MISSING: creator sound unreadable")
        return
    stream.loop = true
    var player := AudioStreamPlayer.new()
    player.name = "BittaranSweepHitLoop"
    player.bus = "Master"
    player.stream = stream
    player.max_polyphony = 1
    player.pitch_scale = 1.0
    player.volume_db = BITTARAN_SWEEP_LOOP_VOLUME_DB
    add_child(player)
    bittaran_sweep_loop_audio = player


func _reset_bittaran_sweep_loop_audio() -> void:
    bittaran_sweep_loop_fade_remaining = 0.0
    bittaran_sweep_loop_was_hit_active = false
    if bittaran_sweep_loop_audio != null:
        bittaran_sweep_loop_audio.stop()
        bittaran_sweep_loop_audio.pitch_scale = 1.0
        bittaran_sweep_loop_audio.volume_db = BITTARAN_SWEEP_LOOP_VOLUME_DB


func _tick_bittaran_sweep_loop_audio(delta: float) -> void:
    if bittaran_sweep_loop_audio == null:
        return
    # Same front 0.67..1.38 / rear 0.17..0.63 SOURCE hitbox as damage.
    # This intentionally ignores the one-hit damage latch, because the
    # dangerous leg remains in motion until its complete hit window ends.
    var hit_active: bool = _sweep_hit_window_active()
    if hit_active:
        if not bittaran_sweep_loop_audio.playing:
            bittaran_sweep_loop_audio.play()
        bittaran_sweep_loop_audio.pitch_scale = 1.0
        bittaran_sweep_loop_audio.volume_db = BITTARAN_SWEEP_LOOP_VOLUME_DB
        bittaran_sweep_loop_fade_remaining = 0.0
    else:
        if bittaran_sweep_loop_was_hit_active:
            bittaran_sweep_loop_fade_remaining = BITTARAN_SWEEP_LOOP_FADE_SECONDS
        if bittaran_sweep_loop_fade_remaining > 0.0:
            bittaran_sweep_loop_fade_remaining = maxf(
                0.0, bittaran_sweep_loop_fade_remaining - maxf(0.0, delta))
            if bittaran_sweep_loop_fade_remaining <= 0.0:
                bittaran_sweep_loop_audio.stop()
                bittaran_sweep_loop_audio.volume_db = BITTARAN_SWEEP_LOOP_VOLUME_DB
            else:
                # A 3.0-second linear-volume fade, not a 3s dB ramp.
                var ratio: float = bittaran_sweep_loop_fade_remaining / (
                    BITTARAN_SWEEP_LOOP_FADE_SECONDS)
                bittaran_sweep_loop_audio.volume_db = (
                    BITTARAN_SWEEP_LOOP_VOLUME_DB + linear_to_db(ratio))
    bittaran_sweep_loop_was_hit_active = hit_active


func _make_bittaran_thud() -> AudioStreamWAV:
    # Original heavy ground thud for the boss (v401); 16-bit PCM
    # generated once at startup, mirroring the mechanical-footstep
    # synthesis in main.gd. No copyrighted sample, no runtime synth.
    var rate: int = 22050
    var frame_count: int = 8379  # 0.38 s
    var samples := PackedByteArray()
    samples.resize(frame_count * 2)
    var seed: int = 41731
    for i in range(frame_count):
        var t: float = float(i) / float(rate)
        seed = (seed * 1664525 + 1013904223) & 0x7fffffff
        var noise: float = (float(seed % 65536) / 32768.0) - 1.0
        var body: float = sin(TAU * (46.0 * t + 9.0 * t * t)) * exp(-t * 11.0)
        var partial: float = sin(
            TAU * (93.0 * t + 21.0 * t * t)) * exp(-t * 19.0)
        var crunch: float = noise * exp(-t * 42.0)
        var signal_level: float = clampf(
            body * 0.72 + partial * 0.22 + crunch * 0.16, -0.96, 0.96)
        samples.encode_s16(i * 2, roundi(signal_level * 32767.0))
    var sound := AudioStreamWAV.new()
    sound.mix_rate = rate
    sound.format = AudioStreamWAV.FORMAT_16_BITS
    sound.stereo = false
    sound.data = samples
    return sound


## Impact camera feedback. main.gd does not modify frustum offsets.
## v486: strongly vertical oscillation with independent impulse damping;
## every effect resolves to exactly zero and does not drift the follow camera.
const BITTARAN_SHAKE_MULTIPLIER: float = 1.5
const BITTARAN_SHAKE_VERTICAL_WEIGHT: float = 1.55
const BITTARAN_SHAKE_HORIZONTAL_WEIGHT: float = 0.60
const BITTARAN_FOOTFALL_SHAKE_RADIUS_METERS: float = 10.0
const BITTARAN_SWEEP_SHAKE_INTERVAL_SECONDS: float = 0.14
## 踏みつけの縦揺れ。画面が一度大きく沈み、上下に弾んで約0.4秒で止まる。
## 割合で持つので、カメラが遠くても近くても、画面の上では同じ大きさに見える。
const STOMP_JOLT_SCREEN: float = 0.036      # 足元で受けた時の、最初の沈み(画面の高さの割合)
const PLAYER_SLAM_JOLT: float = 0.55         # 自機が叩きつけられた時の縦揺れ。踏みつけに対する割合
const STOMP_JOLT_FAR: float = 0.5           # 12m以上離れた時は、この倍率まで弱める
const STOMP_JOLT_BOUNCES: float = 7.5       # 1秒に上下する回数
const STOMP_JOLT_DECAY: float = 9.0

func _add_impact_shake(strength: float,
        decay_rate: float = 11.0) -> void:
    var amplitude: float = maxf(strength, 0.0) * BITTARAN_SHAKE_MULTIPLIER
    if amplitude > impact_shake_strength:
        impact_shake_strength = amplitude
        impact_shake_decay_rate = maxf(decay_rate, 0.1)


## 自機が床に叩きつけられた時の土煙と破片と縦揺れ。当たりのない物なので、白い縁は出さない(RULES_EFFECTS)
func _player_slammed() -> void:
    if bittaran_dirt_fx != null:
        bittaran_dirt_fx.call("emit_footstep", player.global_position, Vector2(0.72, 0.95), 0.95)
    stomp_jolt_strength = STOMP_JOLT_SCREEN * PLAYER_SLAM_JOLT
    stomp_jolt_time = 0.0

func _start_stomp_jolt(point: Vector3) -> void:
    if player == null:
        return
    var away := Vector2(player.global_position.x - point.x, player.global_position.z - point.z).length()
    stomp_jolt_strength = STOMP_JOLT_SCREEN * lerpf(1.0, STOMP_JOLT_FAR, smoothstep(2.0, 12.0, away))
    stomp_jolt_time = 0.0


func _add_bittaran_attack_shake(kind: String, point: Vector3) -> void:
    match kind:
        "stomp":
            # A forceful earth strike, including misses, with a short tail.
            var distance: float = (
                camera.global_position.distance_to(point)
                if camera != null else 0.0)
            _add_impact_shake(lerpf(0.44, 0.17,
                clampf(distance / 26.0, 0.0, 1.0)), 13.5)
        "kick":
            # One instantaneous, heavy jerk which dies more quickly.
            _add_impact_shake(0.38, 20.0)
        "sweep":
            # The source hitbox (front 0.67-1.38s / rear 0.17-0.63s)
            # is the ONLY allowed vibration window, including FX triggers.
            if _sweep_hit_window_active():
                sweep_shake_strength = maxf(sweep_shake_strength,
                    0.16 * BITTARAN_SHAKE_MULTIPLIER)


func _footfall_shake_factor(point: Vector3) -> float:
    if player == null:
        return 0.0
    # Distance from SERA to the ACTUAL foot landing on the ground:
    # the elevated camera would mismeasure close footsteps.
    var offset := Vector2(point.x - player.global_position.x,
        point.z - player.global_position.z)
    var t: float = clampf(offset.length() /
        BITTARAN_FOOTFALL_SHAKE_RADIUS_METERS, 0.0, 1.0)
    return 1.0 - t * t * (3.0 - 2.0 * t)


func _sweep_hit_window_active() -> bool:
    # The ground sweep audio/shake follows the committed, grounded stroke.
    # Preparation, endpoint hold and return remain silent.
    return target_hp > 0.0 and player_hp > 0.0 and (
        str(bittaran_attack_frame.get("kind", "")) == "sweep") and (
        str(bittaran_attack_frame.get("phase", "")) == "strike") and (
        bool(bittaran_attack_frame.get("sweep_fx_window", false))) and (
        not bool(bittaran_attack_frame.get("stance_prepare", false)))


func _tick_bittaran_sweep_shake(delta: float) -> void:
    if not _sweep_hit_window_active():
        # Hard cutoff when the damage collider is no longer active.
        # The separate generic channel preserves walking/stomp/kick shake.
        sweep_shake_interval_remaining = 0.0
        sweep_shake_strength = 0.0
        return
    sweep_shake_interval_remaining -= maxf(delta, 0.0)
    if sweep_shake_interval_remaining <= 0.0:
        _add_bittaran_attack_shake("sweep", Vector3.ZERO)
        sweep_shake_interval_remaining = BITTARAN_SWEEP_SHAKE_INTERVAL_SECONDS


func _tick_impact_shake(delta: float) -> void:
    if camera == null:
        return
    impact_shake_time += maxf(delta, 0.0)
    # Only the repeating sweep channel is forcibly cleared at hitbox end.
    # All unrelated impulses retain their own preexisting decay.
    if not _sweep_hit_window_active():
        sweep_shake_strength = 0.0
    if (impact_shake_strength <= 0.0004 and
            sweep_shake_strength <= 0.0004 and
            stomp_jolt_strength <= 0.0004 and
            fall_vertical_shake_strength <= 0.0004):
        impact_shake_strength = 0.0
        sweep_shake_strength = 0.0
        stomp_jolt_strength = 0.0
        fall_vertical_shake_strength = 0.0
        if camera.h_offset != 0.0 or camera.v_offset != 0.0:
            camera.h_offset = 0.0
            camera.v_offset = 0.0
        return
    var dt: float = maxf(delta, 0.0)
    impact_shake_strength *= exp(-impact_shake_decay_rate * dt)
    sweep_shake_strength *= exp(-11.5 * dt)
    fall_vertical_shake_strength *= exp(-8.5 * dt)
    var amplitude: float = maxf(impact_shake_strength, sweep_shake_strength)
    var t: float = impact_shake_time
    var nx: float = sin(t * 43.7) * 0.62 + sin(t * 29.3 + 1.7) * 0.38
    var ny: float = sin(t * 37.9 + 0.6) * 0.62 + sin(t * 24.1 + 2.9) * 0.38
    camera.h_offset = nx * amplitude * BITTARAN_SHAKE_HORIZONTAL_WEIGHT
    var lift: float = ny * maxf(
        amplitude * BITTARAN_SHAKE_VERTICAL_WEIGHT,
        fall_vertical_shake_strength)
    if stomp_jolt_strength > 0.0004:
        # 踏みつけの間は、細かい縦揺れを引っ込めて、はっきりした上下だけにする。
        var depth: float = camera.global_position.distance_to(camera_player_render_position)
        var screen: float = 2.0 * depth * tan(deg_to_rad(camera.fov) * 0.5)
        var fading: float = stomp_jolt_strength * exp(-STOMP_JOLT_DECAY * stomp_jolt_time)
        lift *= 1.0 - clampf(fading / 0.012, 0.0, 1.0)
        lift += screen * fading * cos(TAU * STOMP_JOLT_BOUNCES * stomp_jolt_time)
        stomp_jolt_time += dt
        if fading <= 0.0004:
            stomp_jolt_strength = 0.0
    camera.v_offset = lift


func _play_bittaran_thud(point: Vector3, pitch: float,
        base_volume_db: float) -> void:
    if bittaran_thud_audio == null or camera == null:
        return
    var distance: float = camera.global_position.distance_to(point)
    if distance > 30.0:
        return
    bittaran_thud_audio.pitch_scale = pitch
    bittaran_thud_audio.volume_db = base_volume_db - clampf(
        (distance - 6.0) * 0.55, 0.0, 12.0)
    bittaran_thud_audio.play()


## A sole meets the floor: the sound, the grit and the jolt belong to that
## moment and that spot, whether it was a step or the end of a blow.
func _land_bittaran_foot(leg_id: String, weight: float) -> void:
    var contact: Vector3 = _bittaran_ground_fx_contact(leg_id)
    _play_bittaran_sound("footstep")
    var near: float = _footfall_shake_factor(contact)
    if near > 0.0:
        _add_impact_shake(0.20 * near * weight, 10.5)
    var bounds: AABB = _bittaran_attack_foot_bounds(leg_id)
    if bittaran_dirt_fx != null and bounds.has_volume():
        bittaran_dirt_fx.call("emit_footstep", bounds.get_center(), Vector2(bounds.size.x, bounds.size.z) * 0.48, lerpf(0.75, 1.0, weight))


func _tick_bittaran_footfalls() -> void:
    if bittaran_foot_ik == null or camera == null:
        return
    if bittaran_visual_r5 != null:
        for landed in bittaran_r5_pose.touchdowns:
            _land_bittaran_foot("leg_" + str(landed["code"]), float(landed["weight"]))
        bittaran_r5_pose.touchdowns.clear()
        return
    var legs: Array = bittaran_foot_ik.get("legs")
    if legs.size() != 4:
        return
    for i in range(legs.size()):
        var leg: Dictionary = legs[i]
        var stepping: bool = bool(leg["stepping"])
        if footfall_prev_stepping[i] and not stepping:
            var foot: Node3D = leg["foot"]
            # Only a finished locomotion step creates walking FX.
            # Interruptions by an attack/death must not manufacture a
            # landing plume. Both feet of a diagonal can fire together.
            var walking: bool = (
                bittaran_motion == "Approach" or bittaran_motion == "Turn")
            if (foot != null and target_hp > 0.0 and walking
                    and bittaran_attack_frame.is_empty()):
                var leg_id: String = BittaranFootIK.LEG_PART_IDS[i]
                var contact: Vector3 = _bittaran_ground_fx_contact(leg_id)
                _play_bittaran_sound("footstep")
                var footfall_factor: float = _footfall_shake_factor(contact)
                if footfall_factor > 0.0:
                    _add_impact_shake(0.20 * footfall_factor, 10.5)
                if bittaran_dirt_fx != null:
                    var bounds: AABB = _bittaran_attack_foot_bounds(leg_id)
                    if bounds.has_volume():
                        var footprint: Vector2 = Vector2(
                            clampf(bounds.size.x * 0.30, 0.10, 0.27),
                            clampf(bounds.size.z * 0.30, 0.10, 0.27))
                        bittaran_dirt_fx.call(
                            "emit_footstep", contact, footprint)
        footfall_prev_stepping[i] = stepping


## World-space rectangular prism continuously follows the actual
## front/rear foot MESH after Blockbench playback and support-leg IK.
## Only X/Z are widened: front 1.8x and rear 1.5x.
## Y follows true mesh height; a small floor avoids flat-foot thinness.
func _bittaran_stomp_follow_box(leg_id: String) -> AABB:
    var foot_box: AABB = _bittaran_attack_foot_bounds(leg_id)
    if not foot_box.has_volume():
        return AABB()
    var width_multiplier: float = 1.0 if bittaran_visual_r5 != null else (
        FRONT_STOMP_FOLLOW_WIDTH_MULTIPLIER
        if leg_id.begins_with("leg_f")
        else STOMP_FOLLOW_WIDTH_MULTIPLIER)
    var size := Vector3(
        foot_box.size.x * width_multiplier,
        maxf(foot_box.size.y, STOMP_FOLLOW_MIN_HEIGHT_METERS),
        foot_box.size.z * width_multiplier)
    return AABB(foot_box.get_center() - size * 0.5, size)


func _bittaran_stomp_ground_half_extents(leg_id: String) -> Vector2:
    var box: AABB = _bittaran_stomp_follow_box(leg_id)
    if not box.has_volume():
        return Vector2.ZERO
    return Vector2(box.size.x, box.size.z) * 0.5


## 足の攻撃で飛ばす向き。ビットタランの体の中心から見て外側(2026-12-28 本人の指示:
## 「ビットタランの攻撃方向（ビットタランから見て外側）に合わせて。以後、攻撃の方向へ吹き飛ばされるようにして。ノックバックもおなじ」)。
## 足先から見た向きにすると、足が通り過ぎた後に当たった時、敵の方へ飛んでしまう。体の真下では、当てた足のある側へ飛ばす
func _bittaran_push_way(contact: Vector3) -> Vector3:
    for from_to: Vector3 in [player.global_position - target.global_position, contact - target.global_position]:
        var way := Vector3(from_to.x, 0.0, from_to.z)
        if way.length() > 0.6:
            return way.normalized()
    return Vector3.BACK.rotated(Vector3.UP, target.rotation.y)


func _bittaran_stomp_follow_hit(box: AABB) -> void:
    if not box.has_volume() or player == null or (
            bittaran_attacks == null or target_hp <= 0.0
            or player_hp <= 0.0 or training_ko_remaining > 0.0
            or bool(bittaran_attacks.get("hit_consumed"))):
        return
    if bittaran_visual_r5 != null:
        # The sole itself, turned as it is seen, against a person 2 m tall.
        if not bool(bittaran_visual_r5.call("touches", stomp_follow_leg.right(2),
                player.global_position, true, BittaranTuning.on)):
            return
    elif not _bittaran_player_overlap(box):
        return
    # One hit per attack, ONLY after the foot has passed its real apex.
    # The preceding frame is merged with this one to avoid tunneling
    # on a fast downward swing. Damage never depends on an FX emitter.
    bittaran_attacks.set("hit_consumed", true)
    _on_enemy_projectile_hit(
        player.global_position, _bittaran_push_way(box.get_center()), false, 2, false,
        BALANCE.incoming_damage_multiplier("stomp"))


func _reset_bittaran_stomp_follow() -> void:
    stomp_follow_previous_valid = false
    stomp_follow_previous_box = AABB()
    stomp_follow_leg = ""
    stomp_follow_time = -1.0
    stomp_follow_landed = false
    stomp_reach_from = Vector3.INF
    stomp_follow_initial_y = -INF
    stomp_follow_apex_y = -INF
    stomp_follow_apex_passed = false


func _update_bittaran_stomp_follow() -> void:
    if bittaran_attack_frame.is_empty() or target_hp <= 0.0 or (
            str(bittaran_attack_frame.get("kind", "")) != "stomp"
            or bool(bittaran_attack_frame.get("stance_prepare", false))):
        _reset_bittaran_stomp_follow()
        return
    var leg_id: String = str(bittaran_attack_frame.get("id", ""))
    if not BittaranFootIK.LEG_PART_IDS.has(leg_id):
        _reset_bittaran_stomp_follow()
        return
    var attack_time: float = float(bittaran_attack_frame.get("time", 0.0))
    if stomp_follow_leg != leg_id or attack_time < stomp_follow_time - 0.001:
        _reset_bittaran_stomp_follow()
    stomp_follow_leg = leg_id
    stomp_follow_time = attack_time
    var phase: String = str(bittaran_attack_frame.get("phase", ""))
    var moving: bool = (phase == "entry" or phase == "windup" or
        phase == "strike")
    var original: bool = bool(bittaran_attack_frame.get(
        "original_attack_only", false))
    var clip_time: float = float(bittaran_attack_frame.get(
        "authored_time", 0.0))
    var r5: Dictionary = bittaran_attack_frame.get("r5", {})
    if not r5.is_empty():
        clip_time = float(r5["t"])
    var mesh_box: AABB = _bittaran_attack_foot_bounds(leg_id)
    var foot_box: AABB = _bittaran_stomp_follow_box(leg_id)
    if not foot_box.has_volume() or not mesh_box.has_volume():
        stomp_follow_previous_valid = false
        return

    # Start sampling the RENDERED toe only once authored playback begins.
    # A planted foot in the initial entry pose must never arm the hit.
    # On first true descent (>6 cm below its measured maximum) the foot
    # has already finished raising to the highest point. Rear/front
    # source clips reach their apex at different times, so the clock is
    # merely an early-noise guard; actual Y reversal drives the gate.
    if phase == "strike" or phase == "windup":
        var height: float = mesh_box.position.y
        if stomp_follow_initial_y == -INF:
            stomp_follow_initial_y = height
            stomp_follow_apex_y = height
        stomp_follow_apex_y = maxf(stomp_follow_apex_y, height)
        var rose_enough: bool = (
            stomp_follow_apex_y >= stomp_follow_initial_y + 0.25)
        var source_ready: bool = (clip_time >= float(r5["lock"]) and not bool(r5["track"])
            if not r5.is_empty() else (not original or
                clip_time >= (0.40 if leg_id.begins_with("leg_r") else 0.75)))
        if rose_enough and source_ready and (
                stomp_follow_apex_y - height >= 0.06):
            stomp_follow_apex_passed = true
    elif (phase == "hold" or phase == "recovery") and (
            stomp_follow_apex_y >= stomp_follow_initial_y + 0.25):
        # An unusually low frame rate may skip the first descending
        # physics sample; an already-finished authored stroke is safe.
        stomp_follow_apex_passed = true

    # Completely INVISIBLE collision volume. While the foot is rising
    # the player is safe even inside its expanded front/rear footprint.
    # Once the measured peak is behind us, follow the foot all the
    # way to first floor contact. Sweep previous->current only AFTER
    # arming, so ascending-only positions cannot deal phantom damage.
    # R5 may cache a raised sample at its fixed descent key for the first drop.
    if moving and stomp_follow_apex_passed and not stomp_follow_landed:
        var collision_box: AABB = foot_box
        if stomp_follow_previous_valid:
            collision_box = collision_box.merge(stomp_follow_previous_box)
        _bittaran_stomp_follow_hit(collision_box)
        if not stomp_reach_from.is_finite() and foot_box.position.y <= STOMP_REACH_HEIGHT_METERS:
            stomp_reach_from = foot_box.get_center()
            if stomp_follow_previous_valid and stomp_follow_previous_box.position.y > STOMP_REACH_HEIGHT_METERS:
                stomp_reach_from = stomp_follow_previous_box.get_center().lerp(stomp_reach_from, inverse_lerp(
                    stomp_follow_previous_box.position.y, foot_box.position.y, STOMP_REACH_HEIGHT_METERS))
        stomp_follow_previous_box = foot_box
        stomp_follow_previous_valid = true
    elif not r5.is_empty() and moving and not stomp_follow_landed and (
            clip_time >= float(r5["lock"])):
        # Cache the last raised/early-descending pose, without dealing damage.
        # The faster drop can sweep from this sample once descent is armed.
        stomp_follow_previous_box = foot_box
        stomp_follow_previous_valid = true
    else:
        stomp_follow_previous_valid = false

    # Ground FX remains a ONE-SHOT even if SERA was already struck
    # by the descending foot. Never spawn particles from the apex.
    var descent_key: float = (float(r5["contact"]) - 0.025 if not r5.is_empty()
        else (0.93 if leg_id.begins_with("leg_r") else 1.375))
    var landing_possible: bool = (
        (phase == "strike" and (
            not original or clip_time >= descent_key))
        or phase == "hold" or (phase == "recovery" and
            float(bittaran_attack_frame.get("phase_elapsed", 1.0)) <= 0.12))
    if not stomp_follow_landed and stomp_follow_apex_passed and (
            landing_possible and _bittaran_striking_foot_grounded(leg_id)):
        stomp_follow_landed = true
        stomp_follow_previous_valid = false
        _emit_bittaran_shockwave(
            _bittaran_original_attack_contact(leg_id) if original
                else bittaran_foot_ik.call("attack_contact_world"),
            _bittaran_stomp_ground_half_extents(leg_id),
            _bittaran_ground_fx_contact(leg_id))
        if bittaran_dirt_fx != null:
            bittaran_dirt_fx.set("stomped_this_attack", true)


func _emit_bittaran_shockwave(point: Vector3, half_size: Vector2,
        surface_fx_point: Vector3 = Vector3.INF) -> void:
    if half_size.x <= 0.0 or half_size.y <= 0.0:
        return
    # 衝撃波は見た目だけ。当たるのは、上の下りてくる足。大きさは、その足が当たる範囲に合わせる。
    if bittaran_dirt_fx != null:
        var sole := Transform3D(target.global_basis.orthonormalized(),
            surface_fx_point if surface_fx_point != Vector3.INF else point)
        if bittaran_visual_r5 != null:
            sole = (bittaran_visual_r5.call("marker", "foot_" + stomp_follow_leg.right(2)) as Node3D).global_transform
        var drift := Vector3.ZERO
        if stomp_reach_from.is_finite():
            drift = stomp_reach_from - _bittaran_attack_foot_bounds(stomp_follow_leg).get_center()
            drift.y = 0.0
        bittaran_dirt_fx.call("emit_stomp", sole, drift.limit_length(0.4))
    # The actual foot contacting ground causes one large, quickly
    # converging shake whether or not SERA was hit.
    _add_bittaran_attack_shake("stomp", point)
    _start_stomp_jolt(point)
    _play_bittaran_thud(point, 1.0, -3.0)


func _tick_bittaran_shockwave(_delta: float) -> void:
    # Compatibility entry point only. No square shockwave is rendered.
    pass


## The IK fall clock fires this event only when the chassis has actually
## reached the floor. A second part break while prone never emits it again.
func _tick_bittaran_body_fall_fx() -> void:
    if target_hp <= 0.0 or bittaran_foot_ik == null or (
            bittaran_dirt_fx == null or target_parts == null):
        return
    if not bool(bittaran_foot_ik.call("consume_body_fall_impact")):
        return
    if bittaran_visual_r5 == null:
        _land_bittaran_hull(1.0)


## The hull meets the floor, on the frame it is seen to.
func _land_bittaran_hull(weight: float) -> void:
    if bittaran_dirt_fx == null or target_parts == null:
        return
    var body: AABB = target_parts.call("get_body_hit_aabb")
    if not body.has_volume():
        push_warning("Bittaran: fall-impact BODY bounds are unavailable")
        return
    var contact: Vector3 = body.get_center()
    contact.y = 0.0
    # AABB is the current rendered mesh bound, after head/leg IK.
    # 70% half-width on each side creates a 140%-wide surface footprint.
    var half_extents := Vector2(
        maxf(body.size.x * 0.70, 0.80),
        maxf(body.size.z * 0.70, 0.80))
    bittaran_dirt_fx.call("emit_body_fall", contact, half_extents * lerpf(0.55, 1.0, weight), weight)
    # One physical event owns dust, vertical-only camera impulse and SE.
    # The fall impulse is ~2x the previous collapse's vertical amplitude;
    # it decays smoothly and has no added lateral camera movement.
    fall_vertical_shake_strength = maxf(fall_vertical_shake_strength, 2.1 * weight)
    impact_shake_time = 0.0
    if weight >= 0.8:
        _play_bittaran_sound("collapse")
    else:
        _play_bittaran_thud(contact, 0.8, -5.0)


## Which fall is playing, and how far: real seconds on the authored clip. The
## hull lies until the combat clock lets it up, and the rise follows that clock.
func _bittaran_fall_state(delta: float) -> Array:
    var step: float = maxf(delta, 0.0)
    if r5_defeat_clock >= 0.0:
        var from: float = r5_defeat_clock
        r5_defeat_clock += step
        _pass_hull_impacts(from, r5_defeat_clock, BittaranR5Timing.DEFEAT_IMPACTS)
        return [BittaranR5Timing.DEFEAT, r5_defeat_clock]
    if bittaran_foot_ik == null or not bool(bittaran_foot_ik.call("break_reaction_active")):
        r5_down_clock = -1.0
        r5_leg_gave_way = false
        return ["", 0.0]
    var lying: float = float(bittaran_foot_ik.get("break_elapsed"))
    var gather_at: float = float(bittaran_foot_ik.get("break_recover_start"))
    var end: float = float(bittaran_foot_ik.get("break_duration"))
    var gather: float = BittaranFootIK.DOWN_REPLANT_SECONDS
    var hold: float = BittaranR5Timing.DOWN_HOLD
    if r5_down_clock < 0.0:
        r5_down_clock = 0.0
    elif lying >= gather_at:
        var rise: float = clampf((lying - gather_at - gather)
            / maxf(end - gather_at - gather, 0.001), 0.0, 1.0)
        r5_down_clock = hold + minf(lying - gather_at, gather) + (
            BittaranR5Timing.DOWN_END - hold - gather) * rise
    else:
        if r5_leg_gave_way and r5_down_clock > 1.2:
            # Another leg gives way: the half-raised hull is dropped again.
            r5_down_clock = BittaranR5Timing.DOWN_AGAIN
        var before: float = r5_down_clock
        if r5_down_clock > 3.4 and lying >= 0.0:
            # However long it lies, it starts gathering its legs from the hold.
            step *= clampf((hold - r5_down_clock) / maxf(gather_at - lying, 0.02), 0.0, 2.0)
        r5_down_clock = minf(r5_down_clock + step, hold)
        _pass_hull_impacts(before, r5_down_clock, BittaranR5Timing.DOWN_IMPACTS)
    r5_leg_gave_way = false
    return [str(bittaran_foot_ik.get("authored_down_clip")), r5_down_clock]


func _pass_hull_impacts(before: float, now: float, marks: Array) -> void:
    for mark in marks:
        if before < float(mark[0]) and now >= float(mark[0]):
            _land_bittaran_hull(float(mark[1]))


func _bittaran_player_overlap(box: AABB) -> bool:
    if player == null:
        return false
    var capsule_box := AABB(
        player.global_position + Vector3(-0.40, 0.08, -0.40),
        Vector3(0.80, 1.70, 0.80))
    return box.intersects(capsule_box)


func _check_bittaran_attack_hit() -> void:
    if bittaran_attack_frame.is_empty() or bittaran_attacks == null \
            or target_parts == null or player == null or target_hp <= 0 \
            or player_hp <= 0 or training_ko_remaining > 0.0:
        return
    if bool(bittaran_attack_frame.get("stance_prepare", false)):
        return
    if bool(bittaran_attacks.get("hit_consumed")):
        return
    var kind: String = str(bittaran_attack_frame.get("kind", ""))
    var leg_id: String = str(bittaran_attack_frame.get("id", ""))
    if not BittaranFootIK.LEG_PART_IDS.has(leg_id):
        return
    # STOMP has its own continuously-following 3D toe volume. It is
    # processed before this source-key gate, including after a first hit.
    if kind == "stomp":
        return
    var original: bool = bool(bittaran_attack_frame.get(
        "original_attack_only", false))
    var is_impact: bool = bool(bittaran_attack_frame.get("impact", false))
    var hit_window: bool = bool(bittaran_attack_frame.get("hit_window", false))
    if original:
        # The director sets the authored hit window. R5 sweep also checks
        # actual foot contact after the final pose has been applied.
        is_impact = false
        hit_window = bool(bittaran_attack_frame.get("hit_window", false))
    if not is_impact and not hit_window:
        return
    var contact: Vector3 = (
        _bittaran_original_attack_contact(leg_id) if original
        else bittaran_foot_ik.call("attack_contact_world"))
    # The ONLY attack collision volumes are rendered components below the
    # knee joint: lower-leg mesh + its attached foot. No upper limb,
    # torso, head, broad shin lock box or shockwave radius can deal damage.
    var struck: bool = false
    var boxes: Array = target_parts.call("get_leg_attack_mesh_boxes", leg_id)
    if bittaran_visual_r5 != null:
        # Shin, hock and sole as the solid bars they are, not their boxes.
        boxes = []
        struck = bool(bittaran_visual_r5.call("touches", leg_id.right(2),
            player.global_position, false, BittaranTuning.on))
    for raw in boxes:
        var box: AABB = raw
        if box.has_volume() and _bittaran_player_overlap(box.grow(0.08)):
            struck = true
            break
    if not struck:
        return
    bittaran_attacks.set("hit_consumed", true)
    if kind == "kick":
        _add_bittaran_attack_shake("kick", contact)
        _play_bittaran_thud(player.global_position, 1.5, -4.0)
    elif kind == "sweep":
        _add_bittaran_attack_shake("sweep", contact)
        _play_bittaran_thud(player.global_position, 1.25, -4.0)
    # SERA's existing guard/HP/knockback and KO logic remains authoritative.
    var damage_index: int = 1 if kind == "kick" else 3
    incoming_blow = true  # 弾きとなぎ払いは、受けると吹っ飛ぶ
    _on_enemy_projectile_hit(
        player.global_position, _bittaran_push_way(contact), false,
        damage_index, false, BALANCE.incoming_damage_multiplier(kind))
    incoming_blow = false

func _at_bittaran_foot_for_ground_step() -> bool:
    if player == null or jump_active or player.global_position.y > BOSS_FOOT_STEP_MAX_HEIGHT_METERS:
        return false
    for leg_id in BittaranFootIK.LEG_PART_IDS:
        if not _bittaran_attack_foot_bounds(leg_id).has_volume():
            continue
        var contact: Vector3 = _bittaran_ground_fx_contact(leg_id)
        if Vector2(player.global_position.x - contact.x, player.global_position.z - contact.z
                ).length() <= BOSS_FOOT_STEP_REACH_METERS:
            return true
    return false


func _step_fixed_distance_for_direction(direction: Vector2) -> float:
    if not boss_foot_step_commit:
        return super._step_fixed_distance_for_direction(direction)
    # The base step adds a braking tail to this length: take it off first so
    # that the whole move, tail included, covers the intended metres.
    var tail: float = (1.0 + STEP_ACCEL_FRACTION) * STEP_BRAKE_TAIL_DURATION_RATIO / (
        (1.0 + STEP_ACCEL_FRACTION * 0.5) * STEP_BRAKE_EASE_POWER)
    return BOSS_FOOT_STEP_TRAVEL_METERS * float(
        part_stats.get("step_distance_mult", 1.0)) / (1.0 + tail)


func _start_omni_step(flick: Vector2) -> bool:
    boss_foot_step_commit = not BittaranTuning.on and step_kick_side_request == 0 and _at_bittaran_foot_for_ground_step()
    var started: bool = super._start_omni_step(flick)
    if started and boss_foot_step_commit:
        var quicker: float = STEP_SPEED / BOSS_FOOT_STEP_LAUNCH_SPEED
        step_duration_current *= quicker
        step_elapsed *= quicker
        step_speed_current /= quicker
        _refresh_step_status_ui()
    boss_foot_step_commit = false
    return started


func _bittaran_attack_candidates() -> Dictionary:
    var candidates: Dictionary = {}
    if bittaran_visual_r5 != null:
        for leg_id in BittaranFootIK.LEG_PART_IDS:
            var world: AABB = _bittaran_attack_foot_bounds(leg_id)
            if world.has_volume():
                var center: Vector3 = world.get_center()
                candidates[leg_id] = Vector3(center.x, world.position.y, center.z)
        return candidates
    if bittaran_foot_ik == null or target_parts == null or (
            not bool(bittaran_foot_ik.get("ready"))):
        return candidates
    # The old available_attack_feet() exposes IK's PLANNED anchors,
    # not the actual rendered soles. At three gait touchdowns, some
    # feet have not yet reached their stored anchor — using them
    # would select an attack from a phantom position. Read each live
    # articulated foot in world space after IK instead.
    var legs: Array = bittaran_foot_ik.get("legs")
    for i in range(mini(BittaranFootIK.LEG_PART_IDS.size(), legs.size())):
        var leg: Dictionary = legs[i]
        var foot: Node3D = leg.get("foot", null) as Node3D
        if foot == null:
            continue
        var sole_local: Vector3 = leg.get(
            "sole_local", Vector3.ZERO)
        var world_sole: Vector3 = foot.to_global(sole_local)
        if is_finite(world_sole.x) and is_finite(world_sole.z):
            candidates[BittaranFootIK.LEG_PART_IDS[i]] = world_sole
    return candidates


func _build_boss_death_particles() -> void:
    # Use depth-tested opaque fragments rather than transparent boss overlays.
    boss_death_particles = CPUParticles3D.new()
    boss_death_particles.name = "BittaranDeathFragments"
    boss_death_particles.emitting = false
    boss_death_particles.one_shot = true
    boss_death_particles.amount = 90
    boss_death_particles.lifetime = 1.15
    boss_death_particles.explosiveness = 1.0
    boss_death_particles.direction = Vector3.UP
    boss_death_particles.spread = 180.0
    boss_death_particles.gravity = Vector3(0.0, -3.0, 0.0)
    boss_death_particles.initial_velocity_min = 2.5
    boss_death_particles.initial_velocity_max = 7.0
    boss_death_particles.scale_amount_min = 0.08
    boss_death_particles.scale_amount_max = 0.22
    var fragment := BoxMesh.new()
    fragment.size = Vector3(0.2, 0.07, 0.14)
    var sparks := StandardMaterial3D.new()
    sparks.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    sparks.albedo_color = Color("#ff7540")
    sparks.emission_enabled = true
    sparks.emission = Color("#ff4a22")
    sparks.emission_energy_multiplier = 1.8
    fragment.material = sparks
    boss_death_particles.mesh = fragment
    add_child(boss_death_particles)

func _start_boss_death_fx() -> void:
    boss_death_elapsed = 0.0
    if boss_death_particles != null and target_parts != null:
        var body_bounds: AABB = target_parts.call("get_body_hit_aabb")
        boss_death_particles.global_position = body_bounds.get_center()
        boss_death_particles.emitting = true
        boss_death_particles.restart()


## Compute the head's independent rotational ceiling from the ACTUAL
## returning front-arm shoulder pivots in BODY-local coordinates, not the
## instantaneous collision shape of an arm during an attack. This keeps
## the nose inside the place where the arms will come BACK even when the
## arms are currently swung outward and leave the head unobstructed.
func _head_arm_return_yaw_limit() -> float:
    if bittaran_rig == null or bittaran_head == null:
        return HEAD_TRACK_MAX_YAW_DEGREES
    var cap: float = HEAD_TRACK_MAX_YAW_DEGREES
    for name in ["FrontLeg_L", "FrontLeg_R"]:
        var arm: Node3D = bittaran_rig.find_child(
            name, true, false) as Node3D
        if arm == null or arm.get_parent() != bittaran_head.get_parent():
            continue
        var offset: Vector3 = arm.position - boss_head_rest_local_position
        var arm_return_bearing: float = rad_to_deg(
            absf(atan2(offset.x, -offset.z)))
        cap = minf(cap, maxf(HEAD_ARM_RETURN_MIN_YAW_DEGREES,
            arm_return_bearing - HEAD_ARM_RETURN_GUARD_DEGREES))
    return cap

func _head_penetration_depth(base_pose: Quaternion,
        relative_yaw: float, relative_pitch: float = NAN) -> float:
    if bittaran_head == null or target_parts == null:
        return 0.0
    var checked_pitch: float = (boss_head_pitch if is_nan(relative_pitch)
        else relative_pitch)
    bittaran_head.quaternion = _head_oriented_local_pose(
        base_pose, relative_yaw, checked_pitch)
    var depths: Dictionary = target_parts.call(
        "get_head_leg_penetration_depths")
    var deepest: float = 0.0
    for value in depths.values():
        deepest = maxf(deepest, float(value))
    return deepest


func _head_collision_motion_scale(current_depth: float,
        next_depth: float, delta: float) -> float:
    # Filter actual physical penetration in world metres; closing contacts
    # react promptly, opening contacts relax more slowly. The 4mm deadband
    # prevents tiny SAT/AABB pose changes from modulating HEAD yaw.
    var observed: float = maxf(0.0, next_depth)
    var rate: float = (HEAD_TRACK_COLLISION_FILTER_PER_SECOND
        if observed > head_collision_filtered_depth
        else HEAD_TRACK_COLLISION_RELEASE_PER_SECOND)
    if absf(observed - head_collision_filtered_depth) > (
            HEAD_TRACK_COLLISION_DEADBAND_METERS):
        var alpha: float = 1.0 - exp(-rate * maxf(delta, 0.0))
        head_collision_filtered_depth = lerpf(
            head_collision_filtered_depth, observed, alpha)
    var u: float = clampf(
        (head_collision_filtered_depth - HEAD_TRACK_COLLISION_BRAKE_START_METERS)
        / (HEAD_LEG_ALLOWED_PENETRATION_METERS
            - HEAD_TRACK_COLLISION_BRAKE_START_METERS), 0.0, 1.0)
    var brake: float = 1.0 - u * u * (3.0 - 2.0 * u)
    # Escaping an obstruction is possible even when already over 20cm.
    # However, do not jump to 100% speed merely because the moving knee
    # changed the sampled contact by a few millimetres in one frame.
    var escaping: bool = next_depth < (
        current_depth - HEAD_TRACK_COLLISION_ESCAPE_GUARD_METERS)
    if current_depth >= HEAD_LEG_ALLOWED_PENETRATION_METERS - 0.00001:
        head_collision_blocked = true
        head_collision_release_elapsed = 0.0
    if head_collision_blocked:
        if (current_depth <= HEAD_TRACK_COLLISION_RELEASE_DEPTH_METERS
                and head_collision_filtered_depth <= (
                HEAD_TRACK_COLLISION_RELEASE_DEPTH_METERS)):
            head_collision_release_elapsed += maxf(delta, 0.0)
            if head_collision_release_elapsed >= (
                    HEAD_TRACK_COLLISION_RELEASE_HOLD_SECONDS):
                head_collision_blocked = false
                head_collision_release_elapsed = 0.0
        else:
            head_collision_release_elapsed = 0.0
        if head_collision_blocked:
            return (maxf(brake, HEAD_TRACK_COLLISION_ESCAPE_MIN_SPEED_FACTOR)
                if escaping else 0.0)
    return (maxf(brake, HEAD_TRACK_COLLISION_ESCAPE_MIN_SPEED_FACTOR)
        if escaping else brake)


func _update_head_look_target(delta: float) -> void:
    # Sample the true world-space bearing of the HEAD's short -Z nose
    # face. BODY's authored roll/pitch must never corrupt yaw acquisition.
    if bittaran_head == null or player == null:
        return
    var parent_joint: Node3D = bittaran_head.get_parent() as Node3D
    if parent_joint == null:
        return
    var target_point: Vector3 = player.global_position + Vector3.UP * 0.9
    var toward: Vector3 = target_point - bittaran_head.global_position
    var front: Vector3 = -parent_joint.global_basis.z
    front.y = 0.0
    if front.length_squared() <= 0.000001:
        front = Vector3.FORWARD
    var horizontal: float = Vector2(toward.x, toward.z).length()
    if head_look_initialized and horizontal <= HEAD_AIM_HOLD_RADIUS_METERS:
        return
    var raw_bearing: float = wrapf(
        atan2(toward.x, toward.z) - atan2(front.x, front.z),
        -PI, PI)
    # Directly behind the neck, the true bearing flips +/-180deg when
    # the player moves a few centimetres. Use the OLD safe positive
    # forward denominator only in the near field, fading to the exact
    # short-face bearing at normal distances. Preserve turn direction.
    var right: Vector3 = Vector3(-front.z, 0.0, front.x).normalized()
    var lateral: float = -right.dot(toward)
    var ahead: float = front.dot(toward)
    var near_bearing: float = atan2(lateral,
        maxf(ahead, HEAD_AIM_MIN_FORWARD_METERS))
    var near_weight: float = smoothstep(
        HEAD_AIM_HOLD_RADIUS_METERS,
        HEAD_AIM_NEAR_RADIUS_METERS, horizontal)
    # Never interpolate the two +/-PI representatives directly.
    raw_bearing = near_bearing + wrapf(
        raw_bearing - near_bearing, -PI, PI) * near_weight
    var mechanical_limit: float = deg_to_rad(
        minf(HEAD_TRACK_MAX_YAW_DEGREES,
            head_arm_return_yaw_limit_degrees))
    var raw_yaw: float = clampf(raw_bearing,
        -mechanical_limit, mechanical_limit)
    if not head_look_initialized:
        head_look_filtered_yaw = raw_yaw
        head_look_initialized = true
        return
    var error: float = wrapf(
        raw_yaw - head_look_filtered_yaw, -PI, PI)
    if absf(error) < deg_to_rad(HEAD_AIM_NEAR_DEADBAND_DEGREES) \
            and horizontal < HEAD_AIM_NEAR_RADIUS_METERS:
        return
    var distance_weight: float = smoothstep(
        HEAD_AIM_HOLD_RADIUS_METERS, HEAD_AIM_NEAR_RADIUS_METERS,
        horizontal)
    var speed: float = lerpf(HEAD_AIM_NEAR_FILTER_PER_SECOND,
        HEAD_AIM_FAR_FILTER_PER_SECOND, distance_weight)
    var alpha: float = 1.0 - exp(-speed * maxf(delta, 0.0))
    var yaw_step: float = error * alpha
    if horizontal < HEAD_AIM_NEAR_RADIUS_METERS:
        var cap: float = deg_to_rad(
            HEAD_AIM_NEAR_MAX_DEGREES_PER_SECOND) * maxf(delta, 0.0)
        yaw_step = clampf(yaw_step, -cap, cap)
    head_look_filtered_yaw = clampf(
        head_look_filtered_yaw + yaw_step,
        -mechanical_limit, mechanical_limit)


func _head_pitch_target(delta: float) -> void:
    if bittaran_head == null or player == null:
        return
    var toward: Vector3 = (
        player.global_position + Vector3.UP * 0.9
        - bittaran_head.global_position)
    var horizontal: float = maxf(Vector2(
        toward.x, toward.z).length(), HEAD_PITCH_MIN_HORIZONTAL_METERS)
    var desired: float = clampf(atan2(toward.y, horizontal),
        deg_to_rad(HEAD_PITCH_MIN_DEGREES),
        deg_to_rad(HEAD_PITCH_MAX_DEGREES))
    var alpha: float = 1.0 - exp(
        -HEAD_PITCH_FILTER_PER_SECOND * maxf(delta, 0.0))
    head_look_filtered_pitch = lerpf(
        head_look_filtered_pitch, desired, alpha)


## Yaw about the LEVEL world-up axis FIRST, then pitch about the new
## local right axis. No Euler reordering / arbitrary camera-style roll:
## head's visible short -Z face points toward SERA at any BODY pitch.
func _head_oriented_local_pose(base_pose: Quaternion,
        yaw: float, pitch: float) -> Quaternion:
    # A single physical 30deg envelope is authoritative in every state:
    # Idle, Turn, authored attacks, interrupted attacks, down and standup.
    # Clamp at the FINAL joint writer too, not just in the look target,
    # so an inherited/recovery yaw can never exceed the limit.
    var safe_yaw: float = clampf(yaw,
        -deg_to_rad(HEAD_TRACK_MAX_YAW_DEGREES),
        deg_to_rad(HEAD_TRACK_MAX_YAW_DEGREES))
    return (base_pose * Quaternion(Vector3.UP, safe_yaw)
        * Quaternion(Vector3.RIGHT, pitch)).normalized()

func _head_limit_yaw_to_30cm(base_pose: Quaternion, from_yaw: float,
        candidate_yaw: float, current_depth: float) -> float:
    if absf(candidate_yaw - from_yaw) <= 0.0000001:
        return from_yaw
    var limit: float = HEAD_LEG_ALLOWED_PENETRATION_METERS
    var candidate_depth: float = _head_penetration_depth(
        base_pose, candidate_yaw)
    if candidate_depth < limit - HEAD_TRACK_COLLISION_STOP_SAFETY_METERS:
        return candidate_yaw
    # Already embedded >30cm? Never advance INTO the overlap; let
    # backwards / outward tracking immediately escape it.
    if current_depth >= limit - HEAD_TRACK_COLLISION_STOP_SAFETY_METERS:
        return (candidate_yaw if candidate_depth <
            current_depth - HEAD_TRACK_COLLISION_DEADBAND_METERS
            else from_yaw)
    if candidate_depth <= current_depth:
        return candidate_yaw
    # A frame may cross 30cm even with soft damping at low FPS.
    # Clamp its FINAL angle to <=29.9cm, with no backwards snapping.
    var lo: float = 0.0
    var hi: float = 1.0
    for _i in range(HEAD_TRACK_COLLISION_SWEEP_STEPS):
        var mid: float = (lo + hi) * 0.5
        var probe: float = lerpf(from_yaw, candidate_yaw, mid)
        if _head_penetration_depth(base_pose, probe) < (
                limit - HEAD_TRACK_COLLISION_STOP_SAFETY_METERS):
            lo = mid
        else:
            hi = mid
    return lerpf(from_yaw, candidate_yaw, lo)


## PITCH is a second live tracking axis. It must pass the SAME actual
## head-vs-shin OBB depth bound as YAW; otherwise a low SERA causes the
## face to pitch straight INTO a stationary knee while the yaw-only
## collision solver incorrectly reports that turning was safe.
func _head_limit_pitch_to_10cm(base_pose: Quaternion,
        from_pitch: float, candidate_pitch: float,
        yaw: float, current_depth: float) -> float:
    if absf(candidate_pitch - from_pitch) <= 0.0000001:
        return from_pitch
    var safe: float = (HEAD_LEG_ALLOWED_PENETRATION_METERS
        - HEAD_TRACK_COLLISION_STOP_SAFETY_METERS)
    var candidate_depth: float = _head_penetration_depth(
        base_pose, yaw, candidate_pitch)
    if candidate_depth <= safe:
        return candidate_pitch
    # Existing contact may deepen as the support leg animates. Allow
    # ONLY motions which actually reduce the measured mesh penetration.
    if current_depth >= safe:
        return (candidate_pitch if candidate_depth < current_depth
            - HEAD_TRACK_COLLISION_STOP_SAFETY_METERS else from_pitch)
    if candidate_depth <= current_depth:
        return candidate_pitch
    var lo: float = 0.0
    var hi: float = 1.0
    for _i in range(HEAD_TRACK_COLLISION_SWEEP_STEPS):
        var mid: float = (lo + hi) * 0.5
        var candidate: float = lerpf(from_pitch, candidate_pitch, mid)
        if _head_penetration_depth(base_pose, yaw, candidate) < safe:
            lo = mid
        else:
            hi = mid
    return lerpf(from_pitch, candidate_pitch, lo)


func _head_smootherstep(t: float) -> float:
    # Quintic: zero first AND second derivatives at each boundary.
    # Unlike the older cubic-squared ramp this has no harsh late surge.
    var x: float = clampf(t, 0.0, 1.0)
    return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


func _head_post_upright_progress() -> float:
    if bittaran_foot_ik == null:
        return 1.0
    var remaining: float = float(bittaran_foot_ik.get(
        "post_down_idle_remaining"))
    return clampf(1.0 - remaining /
        BittaranFootIK.POST_DOWN_IDLE_SETTLE_SECONDS, 0.0, 1.0)


func _head_recovery_follow_weight() -> float:
    if bittaran_foot_ik == null:
        return 1.0
    if bool(bittaran_foot_ik.call("down_pose_active")):
        var upright: float = float(bittaran_foot_ik.call(
            "standup_pose_fraction"))
        if upright <= HEAD_TRACK_STANDUP_START_FRACTION:
            return 0.0
        var ratio: float = clampf(
            (upright - HEAD_TRACK_STANDUP_START_FRACTION) /
            (1.0 - HEAD_TRACK_STANDUP_START_FRACTION), 0.0, 1.0)
        # Weak S-curve: only 60% authority at the end of physical rise.
        # Smootherstep squared is gentler than the old cubic-squared ramp.
        var eased: float = _head_smootherstep(ratio)
        return HEAD_TRACK_RISE_FOLLOW_WEIGHT * eased * eased
    var remaining: float = float(bittaran_foot_ik.get(
        "post_down_idle_remaining"))
    if remaining > 0.0:
        # No abrupt 60% -> 100% jump on the first fully upright frame.
        return lerpf(HEAD_TRACK_RISE_FOLLOW_WEIGHT, 1.0,
            _head_smootherstep(_head_post_upright_progress()))
    return 1.0


func _head_recovery_turn_speed() -> float:
    if bittaran_foot_ik == null:
        return HEAD_TRACK_DEGREES_PER_SECOND
    if bool(bittaran_foot_ik.call("down_pose_active")):
        return HEAD_TRACK_RECOVERY_DEGREES_PER_SECOND
    if float(bittaran_foot_ik.get("post_down_idle_remaining")) > 0.0:
        # Blend from 48°/s to the normal 140°/s during upright settle,
        # rather than accelerating in a single frame at the boundary.
        return lerpf(HEAD_TRACK_RECOVERY_DEGREES_PER_SECOND,
            HEAD_TRACK_DEGREES_PER_SECOND,
            _head_smootherstep(_head_post_upright_progress()))
    return HEAD_TRACK_DEGREES_PER_SECOND


func _head_knee_look_weight() -> float:
    # The chest turns from the FIRST rise frame, but HEAD follows only
    # after 70% upright. Anticipate the future head sweep gently so the
    # remaining knees can clear its path DURING stand-up instead of
    # waiting for a collision at the last frame.
    var follow: float = _head_recovery_follow_weight()
    if bittaran_foot_ik != null and bool(
            bittaran_foot_ik.call("standup_knee_enabled")):
        var upright: float = float(bittaran_foot_ik.call(
            "standup_pose_fraction"))
        var anticipation: float = (HEAD_TRACK_RISE_FOLLOW_WEIGHT
            * _head_smootherstep(clampf(
            upright / HEAD_TRACK_STANDUP_START_FRACTION, 0.0, 1.0)))
        return maxf(follow, anticipation)
    return follow


## World-level neutral reference for HEAD. BODY pitch/roll is removed
## here; the yaw and independent down/up pitch are composed afterward
## in this order. This leaves HEAD with zero artificial side roll.
func _head_level_local_base_pose() -> Quaternion:
    if bittaran_head == null:
        return boss_head_default_rotation
    var parent: Node3D = bittaran_head.get_parent() as Node3D
    if parent == null:
        return boss_head_default_rotation
    var front: Vector3 = -parent.global_basis.z
    front.y = 0.0
    if front.length_squared() <= 0.000001:
        front = Vector3.FORWARD
    var flat_world: Quaternion = Basis.looking_at(
        front.normalized(), Vector3.UP).get_rotation_quaternion()
    var parent_world: Quaternion = parent.global_basis.orthonormalized(
        ).get_rotation_quaternion()
    return (parent_world.inverse() * flat_world).normalized()


## Absolute local reset prevents cumulative drift. Vertical shifting is
## reserved for actual down-anticipation and visible shin clearance;
## player elevation is tracked with head PITCH, not neck translation.
func _update_head_vertical_follow(delta: float, follow: float) -> void:
    if bittaran_head == null or player == null:
        return
    var wanted: float = 0.0
    if bittaran_foot_ik != null and bool(
            bittaran_foot_ik.call("windup_active")):
        # Preserve the existing knockdown anticipation height while
        # normal tracking now rotates the actual head toward the player.
        var windup_degrees: float = float(bittaran_foot_ik.get(
            "head_windup_pitch_degrees"))
        wanted += windup_degrees * HEAD_WINDUP_LIFT_METERS_PER_DEGREE
    var alpha: float = 1.0 - exp(
        -HEAD_VERTICAL_FILTER_PER_SECOND * maxf(delta, 0.0))
    head_vertical_offset_world = move_toward(
        head_vertical_offset_world,
        lerpf(head_vertical_offset_world, wanted, alpha),
        HEAD_VERTICAL_MAX_SPEED_MPS * maxf(delta, 0.0))
    if bittaran_foot_ik != null and bool(
            bittaran_foot_ik.call("down_pose_active")) and follow <= 0.0:
        head_visual_clearance_lift_world = move_toward(
            head_visual_clearance_lift_world, 0.0,
            HEAD_VISUAL_CLEARANCE_RELEASE_SPEED_MPS * maxf(delta, 0.0))
    bittaran_head.position = boss_head_rest_local_position
    # Include the persistent visual-leg clearance BEFORE testing yaw
    # collision, then only add an incremental new lift after final yaw.
    bittaran_head.global_position += Vector3.UP * (
        head_vertical_offset_world + head_visual_clearance_lift_world)


## The pitched head's live collision AABB can overlap a shin. After
## yaw/pitch, prevent the rendered mesh from crossing the visible leg.
## This extra clearance is upward only; it never changes rotations,
## IK foot anchors, or player aim. Upward avoidance is immediate to
## prevent tunnelling, but release is gradual to avoid a bobbing head.
func _avoid_head_visual_leg_overlap(delta: float) -> void:
    if bittaran_head == null or target_parts == null:
        return
    var head_box: AABB = (target_parts.call(
        "get_head_swing_aabb") as AABB).grow(0.05)
    var required: float = 0.0
    for id in ["leg_fl", "leg_fr", "leg_rl", "leg_rr"]:
        var leg_box: AABB = target_parts.call(
            "get_leg_visual_aabb", id)
        if not leg_box.has_volume() or not head_box.intersects(leg_box):
            continue
        var overlap: AABB = head_box.intersection(leg_box)
        var horizontal_area: float = overlap.size.x * overlap.size.z
        if horizontal_area <= 0.00001:
            continue
        var overlap_volume: float = overlap.get_volume()
        if overlap_volume > HEAD_VISUAL_OVERLAP_MAX_VOLUME_M3:
            required = maxf(required, overlap.size.y -
                HEAD_VISUAL_OVERLAP_MAX_VOLUME_M3 / horizontal_area
                + 0.005)
    required = clampf(required, 0.0,
        HEAD_VISUAL_CLEARANCE_MAX_LIFT_METERS)
    # The previous collision lift has ALREADY been applied before yaw
    # testing: otherwise the mesh penetration solver locks the head
    # before it gets a chance to rise away from the visible shin.
    # The remaining intersection requires EXTRA positive world Y.
    var previous_lift: float = head_visual_clearance_lift_world
    head_visual_clearance_lift_world = clampf(maxf(
        previous_lift + required,
        move_toward(previous_lift, 0.0,
            HEAD_VISUAL_CLEARANCE_RELEASE_SPEED_MPS * maxf(delta, 0.0))),
        0.0, HEAD_VISUAL_CLEARANCE_MAX_LIFT_METERS)
    bittaran_head.global_position += Vector3.UP * (
        head_visual_clearance_lift_world - previous_lift)


## The yaw/pitch limit prevents new rotation-based intrusion, but a knee
## can still move INTO an already stopped head, or a low chest can bring
## the face through an arm without either HEAD angle changing. Search
## small WORLD-UP displacements only when actual mesh SAT exceeds 20cm.
## Recompute from the same absolute neck baseline on every tick; never
## accumulate IK-style corrections in the HEAD joint's local origin.
func _resolve_head_deep_leg_overlap() -> void:
    if bittaran_head == null or target_parts == null:
        return
    var depths: Dictionary = target_parts.call(
        "get_head_leg_penetration_depths")
    var current: float = 0.0
    for depth in depths.values():
        current = maxf(current, float(depth))
    var safe: float = HEAD_LEG_ALLOWED_PENETRATION_METERS - 0.002
    if current <= safe:
        return
    var original: Vector3 = bittaran_head.global_position
    var available: float = maxf(0.0,
        HEAD_VISUAL_CLEARANCE_MAX_LIFT_METERS
        - head_visual_clearance_lift_world)
    if available <= 0.001:
        return
    var best_offset: float = 0.0
    var best_depth: float = current
    # First acceptable offset wins; if none is fully safe, use the
    # candidate with least penetration, never blindly lift INTO a shin.
    for fraction in [0.06, 0.13, 0.25, 0.42, 0.63, 0.82, 1.0]:
        var offset: float = minf(float(fraction), available)
        bittaran_head.global_position = original + Vector3.UP * offset
        var candidate_depths: Dictionary = target_parts.call(
            "get_head_leg_penetration_depths")
        var candidate: float = 0.0
        for value in candidate_depths.values():
            candidate = maxf(candidate, float(value))
        if candidate < best_depth - 0.001:
            best_depth = candidate
            best_offset = offset
        if candidate <= safe:
            break
    bittaran_head.global_position = original + Vector3.UP * best_offset
    head_visual_clearance_lift_world += best_offset


func _aim_bittaran_head(delta: float) -> void:
    # v424: independent 90-degree horizontal/vertical look-at.
    # No head collision brake, knee-avoidance or stand-up tracking gate.
    if bittaran_head == null or player == null or target_hp <= 0:
        return
    bittaran_head.position = boss_head_rest_local_position
    var base_pose: Quaternion = _head_level_local_base_pose()
    var parent: Node3D = bittaran_head.get_parent() as Node3D
    if parent == null:
        return
    var world_quat: Quaternion = (
        parent.global_basis.orthonormalized().get_rotation_quaternion()
        * base_pose).normalized()
    var world_direction: Vector3 = (
        player.global_position + Vector3.UP * 0.9
        - bittaran_head.global_position)
    if world_direction.length_squared() <= 0.000001:
        return
    var direction: Vector3 = Basis(world_quat).inverse() * world_direction
    var horizontal: float = Vector2(direction.x, direction.z).length()
    var desired_yaw: float = clampf(-atan2(direction.x, -direction.z),
        -PI * 0.5, PI * 0.5)
    var desired_pitch: float = clampf(atan2(direction.y,
        maxf(horizontal, 0.00001)), -PI * 0.5, PI * 0.5)
    boss_head_yaw = move_toward(boss_head_yaw, desired_yaw,
        deg_to_rad(HEAD_TRACK_DEGREES_PER_SECOND) * maxf(delta, 0.0))
    boss_head_pitch = move_toward(boss_head_pitch, desired_pitch,
        deg_to_rad(HEAD_PITCH_TURN_DEGREES_PER_SECOND) * maxf(delta, 0.0))
    head_look_filtered_yaw = boss_head_yaw
    head_look_filtered_pitch = boss_head_pitch
    head_look_initialized = true
    bittaran_head.quaternion = _head_oriented_local_pose(
        base_pose, boss_head_yaw, boss_head_pitch)

func _push_player_out_of_downed_body(delta: float) -> void:
    if player == null or target_parts == null or bittaran_foot_ik == null:
        return
    if r5_defeat_clock < 1.9 and (target_hp <= 0 or not bool(bittaran_foot_ik.call(
            "break_reaction_active"))):
        boss_downed_escaping = false
        return
    var body: AABB = target_parts.call("get_body_hit_aabb")
    if player.global_position.y > body.end.y + 0.35:
        # SERA is airborne ABOVE the collapsing body, not underneath it.
        return
    var foot_boxes: Array[AABB] = []
    for id in ["leg_fl", "leg_fr", "leg_rl", "leg_rr"]:
        foot_boxes.append(target_parts.call("get_part_aabb", id))
    var route: Dictionary = DOWN_CLEARANCE.escape_waypoint(
        player.global_position, body, foot_boxes, PLAYER_COLLISION_RADIUS,
        target.global_transform.basis.z)
    if not bool(route["active"]):
        boss_downed_escaping = false
        return
    boss_downed_escaping = true
    var destination: Vector3 = route["waypoint"]
    var position: Vector3 = player.global_position
    var difference: Vector3 = destination - position
    difference.y = 0.0
    if difference.length_squared() < 0.000001:
        return
    var step: Vector3 = difference.limit_length(
        DOWN_ESCAPE_SPEED_MPS * maxf(delta, 0.0))
    var wanted: Vector3 = position + step
    var safe: Vector3 = DOWN_CLEARANCE.safe_advance(
        position, wanted, foot_boxes, PLAYER_COLLISION_RADIUS)
    # Direct horizontal recovery while the torso overlap is active avoids
    # Godot solving penetration along -Y through the visual-only floor.
    # Foot boxes are treated as 2D barriers and the path follows a side.
    player.global_position = Vector3(safe.x, maxf(position.y, 0.0), safe.z)


func _build_enemy_shooter() -> void:
    # Bittaran's requested initial moveset is movement only, not the
    # unrelated training cube's automatic bullet/ARC attacks.
    super._build_enemy_shooter()
    if enemy_shooter != null:
        enemy_shooter.set("auto_fire_enabled", false)

func _advance_target_motion(delta: float) -> void:
    if target == null or player == null or bittaran_ai == null:
        return
    # The fall and its 0.60s anticipation remain motion-locked, but
    # Turn/Approach animation, root yaw and approaching movement must all
    # begin on the SAME tick that the physical stand-up first starts.
    # IK advances after AI, so preview its next fall/recovery timer tick.
    var rising_now: bool = (bittaran_foot_ik != null
        and bool(bittaran_foot_ik.call("standup_turn_enabled", delta)))
    var recovered: bool = (bittaran_foot_ik == null
        or bool(bittaran_foot_ik.call("locomotion_ready")))
    var recovery_motion_locked: bool = not (rising_now or recovered)
    # A 2nd/3rd broken shin gives main.gd a 3.5s part-break stun.
    # Its timer outlasts this boss's physical stand-up, suppressing
    # Turn/Approach on every subsequent destruction. The Bittaran IK
    # reaction already owns this freeze; while physically rising the
    # generic part-break/stagger timers must not block its AI again.
    var rising_after_break: bool = rising_now and bittaran_foot_ik != null \
        and bool(bittaran_foot_ik.call("down_pose_active"))
    var generic_damage_frozen: bool = (
        (stagger_remaining > 0.0 or part_break_remaining > 0.0)
        and not rising_after_break)
    # v461: finish both diagonal pair steps before starting another
    # attack or moving the chassis. Supports stay planted while the
    # returning pair lifts and swings to its authored Wait footprint.
    # The director returns a terminal source frame and immediately
    # clears is_active(). On the very next tick source-IK has not yet
    # been told to start its two diagonal replant steps. Freeze that
    # one-frame handoff too, instead of walking the actor root while
    # capture/replant anchors are being initialized.
    var source_return_pending: bool = (
        bittaran_foot_ik != null and bittaran_attacks != null
        and not bool(bittaran_attacks.call("is_active"))
        and not str(bittaran_foot_ik.get(
            "source_ik_attacking_id")).is_empty())
    var postattack_replanting: bool = bittaran_visual_r5 == null and (source_return_pending or (
        bittaran_foot_ik != null and bool(bittaran_foot_ik.call(
            "source_postattack_replant_active"))))
    # A valid real toe-to-SERA range authorizes a new attack on THIS
    # frame. The attack director owns the exact foot/sector test; do
    # not delay it for walking, and never interrupt an active strike.
    var gun_turn: bool = BittaranTuning.on and BittaranTuning.bool_gun_alone and bittaran_railgun != null and (
        float(bittaran_railgun.get("elapsed")) > 11.0 and float(bittaran_railgun.get("elapsed")) < 13.7
        and not bool(bittaran_attacks.call("is_active")))
    var attack_permitted: bool = (
        not gun_turn and target_move_enabled and target_hp > 0 and player_hp > 0
        and not generic_damage_frozen and recovered
        and not postattack_replanting
        and down_remaining <= 0.0 and training_ko_remaining <= 0.0
        and (bittaran_foot_ik == null or not bool(
            bittaran_foot_ik.call("front_height_recovery_active"))))
    var previous_front_attack: bool = (
        not bittaran_attack_frame.is_empty()
        and bool(bittaran_attack_frame.get("direct_front_test", false))
        and not bool(bittaran_attack_frame.get("original_attack_only", false))
        and not bool(bittaran_attack_frame.get("stance_prepare", false)))
    if bittaran_attacks != null:
        bittaran_attacks.set("broken_legs", int(target_parts.call("broken_leg_count")) if target_parts != null else 0)
        if bittaran_r5_pose != null:
            bittaran_attacks.set("player_speed", bittaran_r5_pose.player_speed)
        bittaran_ai.set("pace", BittaranTuning.stride if BittaranTuning.on else 1.0)
        bittaran_ai.set("turn_scale", maxf(0.3, 1.0 - BittaranTuning.turn_loss * int(bittaran_attacks.get("broken_legs"))) if BittaranTuning.on else 1.0)
    bittaran_attack_frame = (bittaran_attacks.call(
        "advance", delta, player.global_position,
        _bittaran_attack_candidates(), attack_permitted,
        player.global_position + Vector3.UP * PLAYER_COLLISION_HEIGHT,
        bittaran_foot_ik != null and bool(
            bittaran_foot_ik.call("attack_stance_is_ready")),
        target.global_position, target.rotation.y)
        if bittaran_attacks != null else {})
    _tick_bittaran_attack_sfx()
    var attacking: bool = not bittaran_attack_frame.is_empty()
    # On the LAST attack frame the director may already return {}; stage
    # the leg-home/body-rise recovery before permitting any next gait.
    var front_just_completed: bool = (
        previous_front_attack and not attacking and attack_permitted)
    var front_restoring: bool = (front_just_completed
        or (bittaran_foot_ik != null and bool(
            bittaran_foot_ik.call("front_height_recovery_active"))))
    if previous_front_attack and not attacking and not attack_permitted             and bittaran_foot_ik != null:
        # A KO, leg break, or disabled combat is interruption, not a
        # normal recovery. It must discard all temporary height state.
        bittaran_foot_ik.call("clear_attack_pose")
    if attacking and ["leg_fl", "leg_fr"].has(str(
            bittaran_attack_frame.get("id", ""))):
        bittaran_attack_frame["direct_front_test"] = true
    var preparing_stance: bool = bool(
        bittaran_attack_frame.get("stance_prepare", false))
    if bittaran_foot_ik != null and not preparing_stance and bool(
            bittaran_foot_ik.get("attack_stance_active")):
        # The first TRUE attack frame starts only AFTER all four feet
        # finish their two diagonal IK replants. Release the staging
        # metadata, keeping the new world-planted neutral anchors.
        bittaran_foot_ik.call("clear_attack_stance")
    if bittaran_rig != null:
        if attacking and not preparing_stance and not bool(
                bittaran_attack_frame.get("original_attack_only", false)):
            bittaran_rig.call("start_authored_attack",
                str(bittaran_attack_frame.get("kind", "")),
                str(bittaran_attack_frame.get("id", "")))
        else:
            # Original-only clips have no procedural start/end blend.
            bittaran_rig.call("end_authored_attack")
    if attacking and not preparing_stance and not bool(
            bittaran_attack_frame.get("direct_front_test", false)):
        # Each attack tracks SERA while drawing back, then freezes the
        # attack heading on release; no mid-swing re-aim.
        # Unlike normal Turn, this yaw belongs solely to the BODY bone:
        # target.root position and orientation never change in an attack.
        if bool(bittaran_attack_frame.get("tracking", false)):
            var player_offset: Vector3 = player.global_position - target.global_position
            player_offset.y = 0.0
            if player_offset.length_squared() > 0.0001:
                # v409: yaw the chest so the attacking leg's hip
                # corner (ATTACK_CHEST_CORNER_DEGREES) faces the
                # player, capped at ATTACK_CHEST_MAX_YAW_DEGREES.
                # Its yaw owns target tracking; IK only keeps the
                # other soles planted.
                var corner: float = deg_to_rad(float(
                    ATTACK_CHEST_CORNER_DEGREES.get(str(
                        bittaran_attack_frame.get("id", "")), 0.0)))
                var desired: float = wrapf(
                    atan2(player_offset.x, player_offset.z)
                    - target.rotation.y
                    - corner, -PI, PI)
                desired = clampf(desired,
                    -deg_to_rad(ATTACK_CHEST_MAX_YAW_DEGREES),
                    deg_to_rad(ATTACK_CHEST_MAX_YAW_DEGREES))
                bittaran_attack_body_yaw = move_toward(
                    bittaran_attack_body_yaw, desired,
                    deg_to_rad(ATTACK_CHEST_TURN_DEGREES_PER_SECOND)
                        * maxf(delta, 0.0))
        bittaran_attack_frame["body_yaw"] = bittaran_attack_body_yaw
    else:
        bittaran_attack_body_yaw = 0.0
    var frozen: bool = (
        attacking or front_restoring or postattack_replanting
        or not target_move_enabled or target_hp <= 0
        or generic_damage_frozen
        or down_remaining > 0.0 or training_ko_remaining > 0.0
        or recovery_motion_locked)
    # Normal pursuit happens only when no foot has a legal attack:
    # no forced three-step orbit and no retreat to force a different
    # attack type. The source director handles range and variation.
    var result: Dictionary = bittaran_ai.call("advance", delta,
        target.position, target.rotation.y, player.position, frozen,
        false, false,
        str(bittaran_attacks.get("last_kind"))
            if bittaran_attacks != null else "")
    # During physical stand-up the CHEST always turns toward SERA at the
    # stationary 34deg/s turn rate, even when Approach would normally use
    # the slower moving-turn rate. The feet stay world-planted until upright.
    # Approach is still allowed to translate as in v366; rebuild its next
    # root XZ using the corrected chassis yaw and the SAME traveled distance.
    var rising: bool = (bittaran_foot_ik != null
        and bool(bittaran_foot_ik.call("down_pose_active"))
        and rising_now and not frozen)
    if rising:
        var toward: Vector3 = player.global_position - target.global_position
        toward.y = 0.0
        if toward.length_squared() > 0.000001:
            var desired_yaw: float = atan2(toward.x, toward.z)
            var yaw_error: float = wrapf(
                desired_yaw - target.rotation.y, -PI, PI)
            var turn_rate: float = (BittaranAI.R5_RISE_TURN_DEG_PER_SEC if bittaran_visual_r5 != null
                else BittaranAI.STATIONARY_TURN_DEG_PER_SEC)
            var yaw_limit: float = deg_to_rad(turn_rate) * maxf(delta, 0.0)
            var upright_yaw: float = target.rotation.y + clampf(
                yaw_error, -yaw_limit, yaw_limit)
            if bittaran_visual_r5 != null:
                result["position"] = target.position
            elif str(result["motion"]) == "Approach":
                var step: Vector3 = (result["position"] as Vector3) - target.position
                var distance: float = Vector2(step.x, step.z).length()
                result["position"] = target.position + Vector3(
                    sin(upright_yaw), 0.0, cos(upright_yaw)) * distance
            result["yaw"] = upright_yaw
    var reviewed_yaw_rate: float = wrapf(float(result["yaw"])
        - target.rotation.y, -PI, PI) / maxf(delta, 0.000001)
    target.position = result["position"]
    target.rotation.y = float(result["yaw"])
    bittaran_motion = (
        "Idle" if attacking or front_restoring or postattack_replanting
        else str(result["motion"]))
    if bittaran_rig != null:
        # The rig NEVER writes the Head quaternion while changing clips;
        # current procedural yaw persists until the tracking controller's
        # next collision-safe update at the end of this physics frame.
        bittaran_rig.call("set_reviewed_turn_rate", reviewed_yaw_rate)
        bittaran_rig.call("set_motion", bittaran_motion, delta)
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(
            target.position.x, -0.026, target.position.z)

func _update_bittaran_lock_permissions() -> void:
    if target_parts == null or bittaran_foot_ik == null or target == null:
        return
    var down: bool = target_hp > 0 and bool(
        bittaran_foot_ik.call("break_reaction_active"))
    target_parts.call("set_down_lock_enabled", down)
    # Empty ID means BODY in the inherited AUTO code. Replace that fallback
    # with a shin whenever the boss is standing, even during a held combo.
    if not down and not bool(target_parts.call(
            "can_lock_boss_part", locked_target_part_id)):
        if player != null:
            locked_target_part_id = str(target_parts.call(
                "select_actor_parallel_lines_part",
                player.global_position, target.global_position))
        else:
            locked_target_part_id = "leg_fl"
        auto_lock_pending_part = ""
        auto_lock_pending_elapsed = 0.0
        auto_lock_initialized = true
        _update_target_marker_projection()

## 倒れて頭が床に着き、自動の狙いを頭へ移してよい時。
func _head_lies_open() -> bool:
    if target_hp <= 0 or bittaran_foot_ik == null:
        return false
    if bittaran_visual_r5 != null:
        return r5_down_clock >= float(BittaranR5Timing.DOWN_IMPACTS[0][0])
    return bool(bittaran_foot_ik.call("down_pose_active"))


## 倒れている間の自動の狙い。頭より前にいれば頭、横か後ろにいれば、すぐ斬れる胴体（2026-12-28 ユーザー指示。
## 前は、どこにいても頭だった）。前にいても、頭が床に着くまでは胴体。
const DOWN_SIDE_HOLD := 0.4   # 境目で行き来しないように、今の狙いを続ける幅(m)

func _down_auto_part() -> String:
    if not _head_lies_open():
        return "body"
    var head: Vector3 = target_parts.call("get_part_aim_world", "head")
    var ahead: float = (player.global_position - head).dot(target.global_basis.z.normalized())
    return "head" if ahead >= (-DOWN_SIDE_HOLD if locked_target_part_id == "head" else DOWN_SIDE_HOLD) else "body"


## 連打を続けていても、倒れたら、今の連撃が終わった所で狙いを放して、頭か胴体へ移す。
func _combo_lock_retention_active() -> bool:
    if BittaranTuning.on and auto_lock_enabled and combat_state == CombatState.IDLE \
            and target_hp > 0 and target_parts != null and player != null and target != null \
            and bool(target_parts.get("down_lock_enabled")):
        if _down_auto_part() != locked_target_part_id:
            return COMBAT_FLOW.combo_retains_lock(false, side_kick_active, back_somersault_active,
                landing_active and landing_from_somersault, false)
    return super._combo_lock_retention_active()


## 倒れた頭へ刃が届く、頭の真ん中からの距離。
## 頭の外枠の箱は首や部品まで含んで広く、箱の端からでは空を切る。
const FALLEN_HEAD_REACH := 2.4

func _aims_at_fallen_head() -> bool:
    return BittaranTuning.on and locked_target_part_id == "head" and _head_lies_open()


func _fallen_head_gap(pos: Vector3) -> float:
    var head: Vector3 = target_parts.call("get_part_aim_world", "head")
    return Vector2(pos.x - head.x, pos.z - head.z).length()


func _distance_to_attack_target_surface(pos: Vector3) -> float:
    var edge: float = super._distance_to_attack_target_surface(pos)
    if not _aims_at_fallen_head():
        return edge
    var gap: float = _fallen_head_gap(pos) - FALLEN_HEAD_REACH
    return edge if gap <= 0.0 else maxf(edge, gap + MELEE_SURFACE_REACH)


func _aims_at_fallen_hull() -> bool:
    return BittaranTuning.on and locked_target_part_id == "body" and target_hp > 0 \
        and bool(target_parts.get("down_lock_enabled"))


## 倒れた頭や胴体へ斬りかかる時、間に脚や車体があれば、よけて回り込む。
func _homing_point() -> Vector3:
    var to_hull: bool = _aims_at_fallen_hull()
    if to_hull:
        if _distance_to_attack_target_surface(player.position) <= MELEE_SURFACE_REACH:
            return super._homing_point()
    elif not _aims_at_fallen_head() or _fallen_head_gap(player.position) <= FALLEN_HEAD_REACH:
        return super._homing_point()
    var hull: AABB = target_parts.call("get_body_hit_aabb")
    var solids: Array[AABB] = []
    if not to_hull:
        solids.append(hull)
    for id in ["leg_fl", "leg_fr", "leg_rl", "leg_rr"]:
        solids.append(target_parts.call("get_part_aabb", id))
    if to_hull:
        return DOWN_CLEARANCE.hull_waypoint(player.global_position, hull, solids,
            PLAYER_COLLISION_RADIUS, MELEE_SURFACE_REACH - 0.2)
    return DOWN_CLEARANCE.approach_waypoint(player.global_position,
        target_parts.call("get_part_aim_world", "head"), solids, PLAYER_COLLISION_RADIUS,
        FALLEN_HEAD_REACH - 0.2, target.global_basis.z)


func _acquire_stable_camera_part(delta: float,
        current_broken: bool) -> void:
    # In the standing boss only, resolve the left/right overlap with a
    # symmetric lateral deadband. The generic training-room target and
    # downed BODY/HEAD AUTO selection keep their original behavior.
    if target_parts == null or player == null or target == null:
        super._acquire_stable_camera_part(delta, current_broken)
        return
    if bool(target_parts.get("down_lock_enabled")):
        # Paired body rays strike low BODY/limbs before HEAD, so AUTO would
        # almost never reach HEAD. The side SERA stands on decides instead.
        # MANUAL picks any head/body/leg part independently.
        locked_target_part_id = _down_auto_part()
        auto_lock_initialized = true
        auto_lock_pending_part = ""
        auto_lock_pending_elapsed = 0.0
        return
    locked_target_part_id = str(target_parts.call(
        "select_stable_actor_parallel_lines_part",
        player.global_position, target.global_position, locked_target_part_id))
    auto_lock_initialized = true
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0


# v464: camera fit is computed from EVERY rendered Bittaran mesh, not the
# smaller training-dummy frame. Preserve margin for animated legs and cannon.
const BITTARAN_FRAME_WORLD_PADDING: float = 0.42

# 1コマの間に、カメラ合わせから何度も聞かれる。姿勢は変わらないので使い回す。
var _model_bounds := AABB()
var _model_bounds_frame: int = -1

func _bittaran_model_world_bounds() -> AABB:
    if Engine.is_in_physics_frame():
        return _measure_model_world_bounds()
    var frame: int = Engine.get_process_frames()
    if _model_bounds_frame != frame:
        _model_bounds_frame = frame
        _model_bounds = _measure_model_world_bounds()
    return _model_bounds


func _measure_model_world_bounds() -> AABB:
    if bittaran_rig == null:
        return AABB()
    # 数える部品は、組み立てが終わった後は変わらない。毎コマさがさず、見つけた物を控える。
    var meshes: Array = _framed_meshes
    if meshes.is_empty():
        meshes = _find_framed_meshes()
        if bittaran_leg_wreck != null and is_node_ready():
            _framed_meshes = meshes
    var found: bool = false
    var result := AABB()
    # These are all 18 imported source meshes, including the mobile
    # head, four real articulated legs/feet and the two dorsal rails.
    for raw in meshes:
        if not is_instance_valid(raw):
            continue
        var part: MeshInstance3D = raw as MeshInstance3D
        if part == null or part.mesh == null:
            continue
        # The box around the eight turned corners, in one engine call.
        var box: AABB = part.global_transform * part.get_aabb()
        result = result.merge(box) if found else box
        found = true
    return result.grow(BITTARAN_FRAME_WORLD_PADDING) if found else AABB()


var _framed_meshes: Array = []

func _find_framed_meshes() -> Array:
    var meshes: Array = (bittaran_rig.get("mesh_nodes_by_uuid") as Dictionary).values()
    if bittaran_visual_r5 != null:
        meshes = []
        for raw in bittaran_visual_r5.find_children("*", "MeshInstance3D", true, false):
            var visual: MeshInstance3D = raw
            if bittaran_railgun == null or not bittaran_railgun.is_ancestor_of(visual):
                if not str(visual.name).begins_with("View"):
                    meshes.append(visual)
    # Also keep the newly added side charge boxes visible at any barrel
    # rotation. Exclude the laser itself: its 45m ray should not zoom out.
    if bittaran_railgun != null:
        for side in ["L", "R"]:
            meshes.append(bittaran_railgun.find_child(
                "RailgunSideBox_" + side, true, false))
    return meshes


func _bittaran_camera_bounds_corners() -> Array[Vector3]:
    var bounds: AABB = _bittaran_model_world_bounds()
    var corners: Array[Vector3] = []
    if not bounds.has_volume():
        return corners
    for x in [bounds.position.x, bounds.end.x]:
        for y in [bounds.position.y, bounds.end.y]:
            for z in [bounds.position.z, bounds.end.z]:
                corners.append(Vector3(x, y, z))
    return corners


## 広げた脚が、離れていても画面の幅いっぱいまである。寄せると脚が切れるか、自機が小さくなるので、寄せない
func _camera_zoom() -> Dictionary:
    return CAMERA_ZOOM.OFF


## A boss this large has to stay in the picture: look at a point halfway
## between the usual one beside SERA and its own middle.
func _desired_camera_follow_focus_xz() -> Vector2:
    var core := Vector2(camera_target_render_position.x, camera_target_render_position.z)
    return super._desired_camera_follow_focus_xz().lerp(core, 0.5)


func _minimum_boost_camera_radius() -> float:
    # Retain SERA's player/lock safety margins, then fit the actual entire
    # moving boss at every view heading and during BOOST as well.
    var safe_radius: float = super._minimum_boost_camera_radius()
    if camera == null:
        return safe_radius
    var corners: Array[Vector3] = _bittaran_camera_bounds_corners()
    if corners.is_empty():
        return safe_radius
    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
        return safe_radius
    var aspect: float = viewport_size.x / viewport_size.y
    var tan_v: float = tan(deg_to_rad(camera.fov) * 0.5)
    var tan_h: float = tan_v * aspect
    if camera.keep_aspect == Camera3D.KEEP_WIDTH:
        tan_h = tan(deg_to_rad(camera.fov) * 0.5)
        tan_v = tan_h / aspect
    var right: Vector3 = camera.global_basis.x.normalized()
    var up: Vector3 = camera.global_basis.y.normalized()
    var outward: Vector3 = Vector3(
        sin(camera_yaw), CAMERA_ELEVATION_RATIO, cos(camera_yaw))
    var radial_scale: float = outward.length()
    outward /= radial_scale
    # Use the SAME focus and elevation as main.gd's _place_camera().
    var focus := Vector3(camera_focus_follow_xz.x,
        TARGET_BASE_HEIGHT - CAMERA_FOCUS_DROP, camera_focus_follow_xz.y)
    for point in corners:
        safe_radius = maxf(safe_radius, _camera_radius_for_safe_point(
            point, focus, right, up, outward, radial_scale, tan_h, tan_v,
            TARGET_FRAME_MARGIN_X, TARGET_FRAME_MARGIN_Y,
            TARGET_FRAME_BOTTOM))
    if not BittaranTuning.on or is_equal_approx(BittaranTuning.zoom, 1.0):
        return safe_radius
    # 「調整」のズーム。引く時は全体を遠ざける。寄る時は、ボスを収める決まりだけをゆるめ、セラは画面に残す。
    if BittaranTuning.zoom < 1.0:
        return maxf(safe_radius, camera_follow_radius) / BittaranTuning.zoom
    var near: float = safe_radius / BittaranTuning.zoom
    var core: Vector3 = camera_player_render_position + Vector3(0.0, 1.05, 0.0)
    zoom_room_goal = 0.0
    for lateral in [-CAMERA_SAFE_CORE_HALF_WIDTH, CAMERA_SAFE_CORE_HALF_WIDTH]:
        near = maxf(near, _camera_radius_for_safe_point(
            core + right * lateral, focus, right, up, outward, radial_scale, tan_h, tan_v,
            SCREEN_MARGIN_X, 0.0, 1.0))
        zoom_room_goal = maxf(zoom_room_goal, _camera_radius_for_safe_point(
            core + right * lateral, focus, right, up, outward, radial_scale, tan_h, tan_v,
            ZOOM_SERA_MARGIN_X, 0.0, 1.0))
    for height in [CAMERA_HEAD_HEIGHT, 0.08]:
        near = maxf(near, _camera_radius_for_safe_point(
            camera_player_render_position + Vector3(0.0, height, 0.0), focus,
            right, up, outward, radial_scale, tan_h, tan_v,
            0.0, SCREEN_MARGIN_TOP, SCREEN_MARGIN_BOTTOM))
    return maxf(near, zoom_room)


func _target_fully_in_frame() -> bool:
    # Called by inherited fit/binary-search and release code. Never
    # substitute the training cube's smaller static ±2.35m corner set.
    if camera == null:
        return true
    if BittaranTuning.on and BittaranTuning.zoom > 1.0:
        return true   # 寄せた時は、ボスがはみ出してよい
    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
        return true
    for point in _bittaran_camera_bounds_corners():
        if camera.is_position_behind(point):
            return false
        var screen_pos: Vector2 = camera.unproject_position(point)
        if screen_pos.x < viewport_size.x * TARGET_FRAME_MARGIN_X or (
                screen_pos.x > viewport_size.x * (
                1.0 - TARGET_FRAME_MARGIN_X)):
            return false
        if screen_pos.y < viewport_size.y * TARGET_FRAME_MARGIN_Y or (
                screen_pos.y > viewport_size.y * TARGET_FRAME_BOTTOM):
            return false
    return true

func _physics_process(delta: float) -> void:
    if _mission_entry_pending:
        return
    if SeraSave.validation_mode and target_hp <= 0 and (
            _validation_result != null or _returning_to_nexus):
        return
    # Provide the policy *before* base AUTO/MANUAL selection, then refresh
    # after IK finishes its fall/recovery tick. Do not allow a one-frame leak.
    _update_bittaran_lock_permissions()
    if target_hp > 0 and player_hp > 0.0 and training_ko_remaining <= 0.0:
        fight_seconds += delta
    super._physics_process(delta)
    # The arena ground is visual (no floor physics). Enemy collision recovery
    # may push an action-locked capsule below zero while the torso descends.
    if player != null and player.position.y < 0.0:
        player.position.y = 0.0
        passive_fall_velocity = 0.0
    _tick_bittaran_shockwave(delta)
    _tick_bittaran_railgun(delta)
    _tick_bittaran_footfalls()
    _tick_bittaran_sweep_shake(delta)
    _tick_bittaran_sweep_loop_audio(delta)
    _tick_impact_shake(delta)
    _update_bittaran_lock_permissions()

func _bittaran_weapons_downed() -> bool:
    # From the first break windup, throughout the fallen/stand-up pose.
    # Do not permit a single charged beam frame on the break-hit tick.
    return bittaran_foot_ik != null and bool(
        bittaran_foot_ik.call("break_reaction_active"))

func _tick_bittaran_railgun(delta: float) -> void:
    if bittaran_railgun == null or player == null:
        return
    # Repeated overlapping beam pulses may damage SERA throughout the 2s
    # illumination; the railgun owns a frame-rate-independent contact timer.
    # Normal Damageknock cannot restart mid-animation (main.gd contract).
    # On player KO the beam VFX persists until its authored endpoint.
    var active: bool = target_hp > 0.0 and (
        not _bittaran_weapons_downed())
    var boost_speed_mps: float = (
        float(part_stats.get("boost_speed", 6.09375)) *
        float(part_stats.get("boost_speed_mult", 1.0)))
    var run_speed_mps: float = run_speed_now()
    var laser_pulse: bool = bool(bittaran_railgun.call(
        "advance", delta, player.global_position, active,
        # 自由移動のブーストは廃止済み。追う速さは、今の走りを基準にする。
        run_speed_mps if BittaranTuning.on else boost_speed_mps, run_speed_mps))
    if laser_pulse and player_hp > 0.0 and training_ko_remaining <= 0.0:
        var incoming: Vector3 = (
            player.global_position - bittaran_railgun.global_position)
        if incoming.length_squared() < 0.000001:
            incoming = Vector3.FORWARD
        # Keep normal guard/shield/HP and physical knockback; no cap on
        # the number of real contacts in a single beam.
        _on_enemy_projectile_hit(player.global_position,
            # 当たるたびに固まると、一度捕まったら抜け出せない。削られながらでも走れる。
            incoming.normalized(), true, 0, BittaranTuning.on, LASER_DAMAGE_MULTIPLIER * (BittaranTuning.beam if BittaranTuning.on else 1.0))

## Read the actual world-space striking-foot mesh after source replay + IK.
## The legacy procedural attack_pose stays empty during source replay.
func _bittaran_attack_foot_bounds(leg_id: String) -> AABB:
    if bittaran_visual_r5 != null:
        return bittaran_visual_r5.call("render_world_box", "foot_" + leg_id.right(2))
    if bittaran_foot_ik == null:
        return AABB()
    var index: int = BittaranFootIK.LEG_PART_IDS.find(leg_id)
    var legs: Array = bittaran_foot_ik.get("legs")
    if index < 0 or index >= legs.size():
        return AABB()
    var foot: Node3D = legs[index].get("foot", null) as Node3D
    if foot == null:
        return AABB()
    var first: bool = true
    var low: Vector3 = Vector3.ZERO
    var high: Vector3 = Vector3.ZERO
    for child in foot.get_children():
        if not child is MeshInstance3D:
            continue
        var mesh_node: MeshInstance3D = child as MeshInstance3D
        if mesh_node.mesh == null:
            continue
        var bounds: AABB = mesh_node.mesh.get_aabb()
        for vertex_index in range(8):
            var vertex: Vector3 = mesh_node.to_global(
                bounds.get_endpoint(vertex_index))
            if first:
                low = vertex
                high = vertex
                first = false
            else:
                low = low.min(vertex)
                high = high.max(vertex)
    return AABB() if first else AABB(low, high - low)


func _bittaran_original_attack_contact(leg_id: String) -> Vector3:
    var bounds: AABB = _bittaran_attack_foot_bounds(leg_id)
    if not bounds.has_volume():
        return Vector3.ZERO
    var center: Vector3 = bounds.get_center()
    return Vector3(center.x, bounds.position.y, center.z)


## Sole FX anchor: sample the actual transformed mesh box corners on
## the lowest 8.5cm strip, not the CENTER of the long tilted toe AABB.
## Unlike collision, this changes only the visual emitter position.
## It works for each mirrored leg after source playback and live IK.
func _bittaran_ground_fx_contact(leg_id: String) -> Vector3:
    if bittaran_visual_r5 != null:
        var toe: Node3D = bittaran_visual_r5.call("marker", "toe_" + leg_id.right(2))
        if toe != null:
            return Vector3(toe.global_position.x, 0.025, toe.global_position.z)
    var bounds: AABB = _bittaran_attack_foot_bounds(leg_id)
    if not bounds.has_volume() or bittaran_foot_ik == null:
        return _bittaran_original_attack_contact(leg_id)
    var leg_index: int = BittaranFootIK.LEG_PART_IDS.find(leg_id)
    var legs: Array = bittaran_foot_ik.get("legs")
    if leg_index < 0 or leg_index >= legs.size():
        return _bittaran_original_attack_contact(leg_id)
    var foot: Node3D = legs[leg_index].get("foot", null) as Node3D
    if foot == null:
        return _bittaran_original_attack_contact(leg_id)
    var points: Array[Vector3] = []
    var lowest: float = INF
    for child in foot.get_children():
        if not child is MeshInstance3D:
            continue
        var piece: MeshInstance3D = child as MeshInstance3D
        if piece.mesh == null:
            continue
        var box: AABB = piece.mesh.get_aabb()
        for corner in range(8):
            var vertex: Vector3 = piece.to_global(box.get_endpoint(corner))
            points.append(vertex)
            lowest = minf(lowest, vertex.y)
    if points.is_empty():
        return _bittaran_original_attack_contact(leg_id)
    # A hard 8.5cm cutoff swaps discrete mesh corners as the toe
    # rotates. That snaps the emitter from one side of the foot to
    # another. Continuous soft-minimum weights preserve the ground
    # contact without a discontinuous choice of bottom vertices.
    var weighted: Vector3 = Vector3.ZERO
    var weight_total: float = 0.0
    for vertex in points:
        var height: float = maxf(vertex.y - lowest, 0.0)
        var weight: float = exp(-minf(height / 0.12, 18.0))
        weighted += vertex * weight
        weight_total += weight
    if weight_total <= 0.000001:
        return _bittaran_original_attack_contact(leg_id)
    return Vector3(weighted.x / weight_total, lowest,
        weighted.z / weight_total)


func _bittaran_striking_foot_grounded(leg_id: String) -> bool:
    var bounds: AABB = _bittaran_attack_foot_bounds(leg_id)
    if not bounds.has_volume():
        return false
    # Godot's arena floor is Y=0. A mesh is contacting ground only when
    # its actual rendered volume intersects the floor within 6 cm.
    # A foot above the floor, or one entirely buried below it, emits none.
    return (bounds.position.y <= 0.06 and bounds.end.y >= -0.02)


## The striking leg between leaving the floor and standing on it again.
func _bittaran_passing_leg() -> String:
    var pose: Dictionary = bittaran_attack_frame.get("r5", {})
    if pose.is_empty() or str(bittaran_attack_frame.get("phase", "")) == "hold":
        return ""
    var t: float = float(pose["t"])
    return str(bittaran_attack_frame.get("id", "")) if (
        t >= float(pose["lift"]) - 0.03 and t < float(pose["home"])) else ""


func _finalize_target_pose(delta: float) -> void:
    # A walking machine does not hover: the training cube's vertical bob is
    # taken out before any sole is put on the floor.
    if bittaran_visual_r5 != null and target != null:
        target.position.y = TARGET_BASE_HEIGHT
        if target_collider != null:
            target_collider.position.y = 0.0
    # v434 is a strict staging phase. Source animation runs on the 14-joint
    # hierarchy without ANY subsequent IK/head/body/contact correction.
    # Physics collision and lock-part synchronization remain enabled.
    if BLOCKBENCH_SOURCE_REPLAY_ONLY:
        if bittaran_rig != null and not bittaran_attack_frame.is_empty() and (
                bool(bittaran_attack_frame.get(
                    "original_attack_only", false))):
            bittaran_rig.call("apply_original_attack_only",
                bittaran_attack_frame)
    elif BLOCKBENCH_GAIT_SUPPORT_IK:
        # The source animation owns the BODY and all 4 joint chains first.
        # Then apply IK ONLY to locomotion soles or to 3 support limbs.
        # No mesh offsets, no chassis pitch/height/crouch corrections,
        # and no legacy front-attack floor solver.
        if bittaran_rig != null and not bittaran_attack_frame.is_empty() and (
                bool(bittaran_attack_frame.get(
                    "original_attack_only", false))):
            bittaran_rig.call("apply_original_attack_only",
                bittaran_attack_frame)
            if player != null and bittaran_visual_r5 == null:
                # Apply bounded BODY hip-corner and shoulder aim AFTER
                # authored clip replay, BEFORE all three support IK solves.
                # The authored rotations remain immutable source data.
                bittaran_rig.call("apply_source_attack_aim",
                    bittaran_attack_frame, player.global_position, delta)
        if bittaran_foot_ik != null and target != null and target_hp > 0:
            var authored_fall_active: bool = bool(
                bittaran_foot_ik.call("break_reaction_active"))
            bittaran_foot_ik.call("advance_source_ground_ik",
                delta, bittaran_motion, bittaran_attack_frame)
            if authored_fall_active and bittaran_rig != null:
                var down_clip: String = str(
                    bittaran_foot_ik.get("authored_down_clip"))
                var author_t: float = float(
                    bittaran_foot_ik.call("authored_down_motion_time"))
                var rising_fraction: float = float(
                    bittaran_foot_ik.call("standup_pose_fraction"))
                # The clock's last tick resets break_elapsed to -1;
                # force the exact final standing key that frame.
                # The approved DOWN timer runs AFTER the authored
                # 1.75s impact. Two planted diagonal foot swaps then
                # finish before the original 1.0/1.3s BODY rise begins.
                var recovery_start: float = (
                    float(bittaran_foot_ik.get("break_recover_start"))
                    + BittaranFootIK.DOWN_REPLANT_SECONDS)
                var recovery_end: float = float(
                    bittaran_foot_ik.get("break_duration"))
                var raw_phase: float = clampf(
                    (float(bittaran_foot_ik.get("break_elapsed"))
                        - recovery_start)
                    / maxf(recovery_end - recovery_start, 0.001),
                    0.0, 1.0)
                if not bool(bittaran_foot_ik.call(
                        "break_reaction_active")):
                    rising_fraction = 1.0
                    raw_phase = 1.0
                bittaran_rig.call("apply_authored_down_pose",
                    down_clip, author_t, rising_fraction, raw_phase,
                    BittaranFootIK.STANDUP_BACK_LEAN_DEGREES)
                # Replant actual mesh toes after each sampled source
                # pose. Without this, rotating/downward-authored foot
                # tips penetrate the arena even though the rig is valid.
                bittaran_foot_ik.call("apply_authored_down_grounding")
        # Preserve actual post-IK bone locals for the NEXT rear attack.
        # This capture happens only outside source attacks so the
        # first entry pose stays fixed across all transition frames.
        if bittaran_rig != null and bittaran_attack_frame.is_empty():
            bittaran_rig.call("remember_source_grounded_attack_entry")
        # The source-IK branch previously skipped live HEAD tracking;
        # only the legacy solver's else branch called this. Restore
        # player-facing head yaw/pitch with its existing collision and
        # stand-up clearance limits on every active combat frame.
        _aim_bittaran_head(delta)
    else:
        if bittaran_foot_ik != null and target != null and target_hp > 0:
            var attack_frame: Dictionary = bittaran_attack_frame.duplicate()
            var preparing_stance: bool = bool(
                attack_frame.get("stance_prepare", false))
            if preparing_stance:
                bittaran_foot_ik.call("begin_attack_stance",
                    str(attack_frame.get("id", "")))
                attack_frame.clear()
            if not attack_frame.is_empty() and bittaran_rig != null:
                bittaran_rig.call("apply_authored_attack_pose", attack_frame)
                attack_frame["authored"] = true
            elif bittaran_rig != null and bool(bittaran_foot_ik.call(
                    "attack_down_windup_active")):
                var progress: float = clampf(
                    (float(bittaran_foot_ik.get("windup_elapsed"))
                    + maxf(delta, 0.0))
                    / BittaranFootIK.LEG_BREAK_WINDUP_SECONDS, 0.0, 1.0)
                bittaran_rig.call("apply_stomp_down_windup", progress)
            elif bittaran_rig != null and bool(bittaran_foot_ik.call(
                    "down_pose_active")):
                bittaran_rig.call("clear_stomp_down_windup")
            bittaran_foot_ik.call("set_attack_pose", attack_frame)
            bittaran_foot_ik.call("advance_ik", delta, bittaran_motion)
        _aim_bittaran_head(delta)
    if bittaran_visual_r5 != null:
        var fall: Array = _bittaran_fall_state(delta)
        var look_at_player: Vector3 = (
            player.global_position + Vector3.UP * 1.25 if player != null
            else target.global_position + target.global_basis.z.normalized() * 4.0)
        var ground_speed: Vector3 = blur_velocity
        ground_speed.y = 0.0
        # ステップの速さまでは読まない。読むのは走る速さまで。
        bittaran_r5_pose.player_speed = bittaran_r5_pose.player_speed.lerp(
            ground_speed.limit_length(run_speed_now()), 1.0 - exp(-10.0 * delta))
        bittaran_r5_pose.update(bittaran_visual_r5, target, bittaran_attack_frame,
            bittaran_motion, str(fall[0]), float(fall[1]), look_at_player, delta)
    # No mesh is individually moved in either branch. v433's intact
    # parent-child hierarchy is kept unchanged.
    if target_parts != null:
        target_parts.set("passing_leg", _bittaran_passing_leg())
        target_parts.call("sync_bittaran_parts")
    _tick_bittaran_body_fall_fx()
    _push_player_out_of_downed_body(delta)
    _update_bittaran_stomp_follow()
    if bittaran_visual_r5 != null and str(bittaran_attack_frame.get("kind", "")) == "sweep":
        # Damage starts only once the rendered sole is on the arena floor,
        # and ends at the authored stop key before the return starts.
        var sweep_grounded: bool = _bittaran_striking_foot_grounded(
            str(bittaran_attack_frame.get("id", "")))
        bittaran_attack_frame["hit_window"] = bool(
            bittaran_attack_frame.get("hit_window", false)) and sweep_grounded
        bittaran_attack_frame["sweep_fx_window"] = bool(
            bittaran_attack_frame.get("sweep_fx_window", false)) and sweep_grounded
    _check_bittaran_attack_hit()
    if bittaran_dirt_fx != null and bittaran_foot_ik != null:
        var original: bool = bool(bittaran_attack_frame.get(
            "original_attack_only", false))
        # Prepare all four ORIGINAL source-clip toe trajectories during
        # the FIRST SWEEP ENTRY (before any dust is ever emitted).
        # The renderer then reads a fixed time->position table; it
        # never chases IK foot jitter during the first ground scrape.
        if bittaran_visual_r5 == null and not bittaran_sweep_fx_baked and original and (
                str(bittaran_attack_frame.get("kind", "")) == "sweep"
                and str(bittaran_attack_frame.get(
                    "phase", "")) == "entry"):
            var tracks: Dictionary = (
                BittaranSweepFXTrack.bake_from_authored_clips(
                    self, bittaran_rig, target))
            if tracks.size() == BittaranAttacks.LEG_IDS.size():
                bittaran_dirt_fx.call(
                    "configure_prebaked_sweeps", tracks, target)
                bittaran_sweep_fx_baked = true
        if bittaran_attack_frame.is_empty() or bool(
                bittaran_attack_frame.get("stance_prepare", false)):
            bittaran_dirt_fx.call("advance_attack", {}, Vector3.ZERO,
                Vector3.ZERO, delta, false)
            attack_contact_initialized = false
        else:
            var leg_id: String = str(bittaran_attack_frame.get("id", ""))
            if bittaran_visual_r5 != null:
                var fx_time: float = float(bittaran_attack_frame.get("time", 0.0))
                if last_r5_fx_time >= 0.0 and fx_time < last_r5_fx_time:
                    bittaran_dirt_fx.call("advance_attack", {}, Vector3.ZERO,
                        Vector3.ZERO, 0.0, false)
                    attack_contact_initialized = false
                last_r5_fx_time = fx_time
            # Use the visible foot's real mesh bounds AFTER authored replay
            # and IK, not the procedural floor target or attack timer.
            # VFX-only tolerance: animated toes may hover a few
            # centimetres above the floor between physics samples.
            # Damage still uses the STRICT mesh contact check.
            var grounded: bool = _bittaran_striking_foot_grounded(leg_id)
            if not grounded:
                var fx_box: AABB = _bittaran_attack_foot_bounds(leg_id)
                grounded = fx_box.has_volume() and (
                    fx_box.position.y <= 0.12 and fx_box.end.y >= -0.05)
            # R5 flick releases above the floor; transfer the visual-only
            # grit impulse to the arena beneath the real toe. Do not alter
            # any hit volume or attach particles to the airborne shoe.
            if bittaran_visual_r5 != null and str(bittaran_attack_frame.get("kind")) == "kick":
                grounded = bool(bittaran_attack_frame.get("r5_release_fx", false))
            if bittaran_visual_r5 != null and str(bittaran_attack_frame.get("kind")) == "sweep":
                var shoe: AABB = _bittaran_attack_foot_bounds(leg_id)
                grounded = shoe.has_volume() and shoe.position.y <= 0.60
            var contact: Vector3 = (
                _bittaran_ground_fx_contact(leg_id) if original
                else bittaran_foot_ik.call("attack_contact_world"))
            var previous: Vector3 = (
                last_attack_contact if attack_contact_initialized else contact)
            var had_kick: bool = bool(bittaran_dirt_fx.get(
                "kicked_this_attack"))
            var had_sweep: bool = bool(bittaran_dirt_fx.get("sweep_active"))
            # The FX module prioritizes the measured horizontal
            # foot travel. Only if there was no usable motion does it
            # fall back to the direction of SERA from the contact.
            var player_dir: Vector3 = (
                player.global_position - contact
                if player != null else Vector3.ZERO)
            if bittaran_visual_r5 == null and original and bittaran_rig != null and str(
                    bittaran_attack_frame.get("kind", "")) == "sweep":
                # Reorient the baked source sweep ARC to its actual
                # frozen BODY+shoulder yaw. It cannot keep following
                # the untouched authored track after player aiming.
                bittaran_attack_frame["sweep_aim_yaw"] = float(
                    bittaran_rig.get("source_aim_body_yaw")) + float(
                    bittaran_rig.get("source_aim_shoulder_yaw"))
                # The player-aimed foot no longer lies on the baked
                # baseline: place each timed puff on the LIVE toe.
                bittaran_attack_frame["sweep_player_tracked"] = true
            bittaran_dirt_fx.call("advance_attack",
                bittaran_attack_frame, contact, previous, delta,
                grounded, player_dir)
            if original and target_hp > 0:
                var kind: String = str(bittaran_attack_frame.get("kind", ""))
                var phase: String = str(
                    bittaran_attack_frame.get("phase", ""))
                # STOMP's gameplay/contact pulse is handled in
                # _check_bittaran_attack_hit() at the first true floor
                # contact. Never let FX update schedule a second or
                # late impact during recovery/slow aftermath.
                if kind == "kick" and not had_kick and bool(
                        bittaran_dirt_fx.get("kicked_this_attack")):
                    _add_bittaran_attack_shake("kick", contact)
                    _play_bittaran_thud(contact, 1.5, -10.0)
                elif kind == "sweep" and not had_sweep and bool(
                        bittaran_dirt_fx.get("sweep_active")):
                    _add_bittaran_attack_shake("sweep", contact)
                    _play_bittaran_thud(contact, 1.25, -9.0)
            last_attack_contact = contact
            attack_contact_initialized = true
    _update_bittaran_lock_permissions()

func _target_hit_aabb() -> AABB:
    if target_parts != null and target_parts.has_method("get_body_hit_aabb"):
        return target_parts.call("get_body_hit_aabb")
    return super._target_hit_aabb()


func _blade_contact(from_pt: Vector3, to_pt: Vector3) -> Variant:
    # HEAD attack contact follows each visible mesh element's rotated
    # geometry, rather than the empty corners of the old axis-aligned box.
    # Keep the original lock-exclusive rules and sword thickness.
    if locked_target_part_id == "head" and _locked_part_hit_volume_available() \
            and target_parts != null:
        return target_parts.call("get_head_mesh_blade_contact",
            from_pt, to_pt, BLADE_THICKNESS)
    return super._blade_contact(from_pt, to_pt)

func _current_lock_aim_world() -> Vector3:
    if target_parts != null and target != null:
        if not locked_target_part_id.is_empty():
            return target_parts.call("get_part_aim_world", locked_target_part_id)
        if target_parts.has_method("get_body_hit_aabb"):
            var body: AABB = target_parts.call("get_body_hit_aabb")
            return body.get_center()
    return super._current_lock_aim_world()

func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float,
        weak_stagger: float, extension: float) -> Dictionary:
    if _validation_supports.has("ATK") and kind == "melee":
        raw_attack = roundi(float(raw_attack) * (1.0 + ValidationEconomy.SUPPORT_EFFECT["ATK"]))
    if _validation_supports.has("BREAK"):
        raw_break *= 1.0 + ValidationEconomy.SUPPORT_EFFECT["BREAK"]
    var hit_id: String = locked_target_part_id
    if BittaranTuning.on and not hit_id.is_empty() and hit_id == open_leg_id():
        # 打ち終えて床に残っている脚は、装甲の合わせ目が開いている。
        raw_attack = roundi(raw_attack * BittaranTuning.leg_damage)
        raw_break *= BittaranTuning.leg_break
    var attacking_leg_at_hit: String = (str(
        bittaran_rig.get("authored_leg_id")) if bittaran_rig != null else "")
    var active_at_hit: bool = (bittaran_rig != null and not str(
        bittaran_rig.get("active_authored_attack")).is_empty()
        and not attacking_leg_at_hit.is_empty())
    var alive_before: bool = target_hp > 0
    var result: Dictionary = super._apply_target_part_damage(
        kind, raw_attack, raw_break, weak_stagger, extension)
    # Each confirmed boss hit counts ONCE. Hits from a combo are
    # separate actual contacts; idle taps, zero damage and dead targets
    # never count. This does not count Bittaran hitting the player.
    if alive_before and int(result.get("applied_damage", 0)) > 0 and (
            bittaran_attacks != null):
        bittaran_attacks.call("register_received_hit")
    _handle_bittaran_leg_break(
        hit_id, result, active_at_hit, attacking_leg_at_hit)
    _sync_debug_leg_buttons()
    if SeraSave.validation_mode and alive_before and bool(result.get("broken",false)) and not _validation_broken_parts.has(hit_id):
        _validation_broken_parts.append(hit_id)
    if alive_before and target_hp == 0:
        _finish_bittaran_defeat(active_at_hit, bool(result.get("broken", false)))
    return result


## Shared real-melee / creator-debug down path; do not change authored IK.
func _handle_bittaran_leg_break(hit_id: String, result: Dictionary,
        active_at_hit: bool, attacking_leg_at_hit: String) -> void:
    if not bool(result.get("broken", false)) or (
            str(result.get("kind", "")) != "leg"):
        return
    if bittaran_attacks != null:
        bittaran_attacks.call("cancel")
    bittaran_attack_frame.clear()
    bittaran_attack_sfx_active = false
    bittaran_attack_body_yaw = 0.0
    if bittaran_foot_ik != null:
        bittaran_foot_ik.call("clear_attack_pose")
    if bittaran_foot_ik != null and target_parts != null:
        var already_recoiling: bool = bool(
            bittaran_foot_ik.call("break_reaction_active"))
        boss_head_windup_start_yaw = boss_head_yaw
        head_collision_filtered_depth = 0.0
        head_collision_blocked = false
        head_collision_release_elapsed = 0.0
        var head_world: Vector3 = target_parts.call("get_part_aim_world", "head")
        bittaran_foot_ik.call("start_leg_break_slide", hit_id, head_world.y,
            int(result.get("broken_legs", 0)) >= 4)
        r5_leg_gave_way = already_recoiling
        if not already_recoiling and bool(
                bittaran_foot_ik.call("break_reaction_active")):
            _play_bittaran_sound("punch")
        # On an INTERRUPTED attack retain the player's head tracker.
        # Shift the authored combat BODY and striking limb to the
        # real STOMP raised prepose over the existing separate 0.60s
        # down anticipation, rather than resetting to Wait instantly.
        # Non-attacking knockdowns retain their old nose-up telegraph.
        if active_at_hit and bittaran_rig != null:
            if bool(bittaran_rig.call(
                    "begin_stomp_down_windup",
                    attacking_leg_at_hit)):
                bittaran_foot_ik.call(
                    "begin_attack_down_windup", attacking_leg_at_hit)
                # Stop the old swing controller but do NOT reset
                # the actual currently displayed joint angles.
                bittaran_rig.call("end_authored_attack")
            else:
                bittaran_rig.call("cancel_authored_attack_for_down")
        # The base training boss starts a generic 1s/3.5s animation
        # freeze on every broken limb. Bittaran's longer physical
        # knockdown replaces it entirely; otherwise 2nd+ breaks
        # remain animation-locked past the first upward recovery.
        part_break_remaining = 0.0
        stagger_remaining = 0.0
        # Weakpoints become lockable in this very hit frame.
        target_parts.call("set_down_lock_enabled", true)

func _tick_target_respawn(delta: float) -> void:
    if SeraSave.validation_mode and target_hp <= 0:
        if not _returning_to_nexus and _validation_result == null:
            target_respawn_remaining = maxf(0.0,target_respawn_remaining-delta)
            if target_respawn_remaining <= BOSS_DEATH_RESPAWN_SECONDS - BOSS_DEATH_SHOWN_SECONDS:
                _show_validation_result()
        return
    # Shared countdown resets BODY and all parts together after combo finishes.
    super._tick_target_respawn(delta)

func _reset_target_after_respawn() -> void:
    _validation_broken_parts.clear()
    fight_seconds = 0.0
    fight_hits.clear()
    if target_parts != null:
        # 脚の耐久は部位を作る時に一度だけ読まれるので、今の数値を入れ直す。
        for id in ["leg_fl", "leg_fr", "leg_rl", "leg_rr"]:
            target_parts.parts[id]["max_integrity"] = BALANCE.part_integrity(id)
    # A player KO or boss revival starts a full-health encounter.
    super._reset_target_after_respawn()
    # Main's KO path moves the training dummy to -8m before this callback;
    # restore the Bittaran-only distance on every fresh encounter.
    if target != null:
        target.position.z = -BOSS_START_DISTANCE_METERS
    if target_floor_mark != null:
        target_floor_mark.position.z = -BOSS_START_DISTANCE_METERS
    boss_death_elapsed = -1.0
    r5_defeat_clock = -1.0
    r5_down_clock = -1.0
    boss_head_yaw = 0.0
    if bittaran_rig != null:
        bittaran_rig.call("clear_stomp_down_windup")
    if bittaran_railgun != null:
        bittaran_railgun.call("reset")
    bittaran_r5_pose.reset()
    boss_head_pitch = 0.0
    head_look_filtered_pitch = 0.0
    boss_head_windup_start_yaw = 0.0
    head_neutral_overlap.clear()
    head_neutral_component_overlap.clear()
    head_collision_filtered_depth = 0.0
    head_collision_blocked = false
    head_collision_release_elapsed = 0.0
    head_look_filtered_yaw = 0.0
    head_look_initialized = false
    head_vertical_offset_world = 0.0
    head_visual_clearance_lift_world = 0.0
    if player != null:
        head_player_rest_world_y = player.global_position.y
    if bittaran_head != null:
        bittaran_head.position = boss_head_rest_local_position
    boss_downed_escaping = false
    bittaran_attack_sfx_active = false
    _reset_bittaran_sweep_loop_audio()
    fall_vertical_shake_strength = 0.0
    impact_shake_strength = 0.0
    sweep_shake_strength = 0.0
    stomp_jolt_strength = 0.0
    impact_shake_time = 0.0
    footfall_prev_stepping = [false, false, false, false]
    for cue in bittaran_sfx_players:
        (bittaran_sfx_players[cue] as AudioStreamPlayer).stop()
        bittaran_sfx_event_counts[cue] = 0
    if boss_death_particles != null:
        boss_death_particles.emitting = false
    if bittaran_ai != null:
        bittaran_ai.call("reset")
    if bittaran_attacks != null:
        bittaran_attacks.call("reset")
    # Clear last encounter's world-fixed smoke and source-sweep
    # play cursor. Immutable four-leg pre-baked templates stay loaded.
    if bittaran_dirt_fx != null:
        bittaran_dirt_fx.call("reset")
    bittaran_attack_frame.clear()
    bittaran_attack_body_yaw = 0.0
    shockwave_elapsed = -1.0
    _reset_bittaran_stomp_follow()
    if bittaran_shockwave != null:
        bittaran_shockwave.visible = false
    if target != null:
        target.rotation.y = 0.0
        if bittaran_visual_r5 != null:
            bittaran_r5_pose.prime_root(target)
    if bittaran_foot_ik != null:
        bittaran_foot_ik.call("reset")
    _update_bittaran_lock_permissions()
    _sync_debug_leg_buttons()

func _process(delta: float) -> void:
    if _mission_entry_pending or _validation_result != null:
        return
    zoom_room = move_toward(zoom_room, zoom_room_goal, ZOOM_ROOM_SPEED * delta)
    super._process(delta)
    # Engine FPS is the rendered frame rate, not the physics tick rate.
    # Update four times per second to avoid per-frame text layout work.
    if is_instance_valid(fps_label):
        fps_update_remaining -= maxf(delta, 0.0)
        if fps_update_remaining <= 0.0:
            fps_update_remaining = 0.25
            fps_label.text = "FPS %d" % Engine.get_frames_per_second()
    if boss_death_elapsed >= 0.0 and target_parts != null:
        boss_death_elapsed += maxf(0.0, delta)
        # The armour goes cold as the pressure leaves the legs, not at the blow.
        target_parts.call("set_death_visual",
            clampf(boss_death_elapsed / 0.70, 0.0, 1.0) if r5_defeat_clock < 0.0
            else smoothstep(1.9, 4.6, r5_defeat_clock))
    if bittaran_visual_r5 != null:
        # The eye wavers with the first sag, holds while it braces once more,
        # is knocked out by the fall and fades with the last leg.
        # 狙いを固定した瞬間、目の灯がひとつ強く光る。床には何も描かない。
        var pose: Dictionary = bittaran_attack_frame.get("r5", {})
        if BittaranTuning.on and not pose.is_empty() and not bool(pose["track"]):
            lock_flare_age += delta
        else:
            lock_flare_age = 0.0
        var flare: float = 1.0
        if lock_flare_age > 0.0 and lock_flare_age < 0.22:
            flare = lerpf(6.0, 1.0, lock_flare_age / 0.22)
        # 空を切った脚は、合わせ目が開いて灯る。閉じるにつれて消える。
        if target_parts != null:
            target_parts.open_leg_id = open_leg_id()
            target_parts.open_leg_power = open_leg_left()
        var open_leg: String = open_leg_id()
        # 閉じぎわだけ、すっと消える。
        bittaran_visual_r5.call("set_open_leg", open_leg.right(2) if open_leg != "" else "", minf(1.0, open_leg_left() * 5.0))
        if bittaran_leg_wreck != null and target_parts != null:
            bittaran_leg_wreck.call("sync", target_parts.get("parts"), target_hp > 0)
        bittaran_visual_r5.call("set_power", flare if r5_defeat_clock < 0.0 else BittaranR5Timing.lamp(r5_defeat_clock))
    if boss_name_label != null:
        boss_name_label.visible = target_hp > 0
    if victory_label != null:
        victory_label.visible = target_hp <= 0
    if is_instance_valid(debug_defeat_button):
        debug_defeat_button.visible = target_hp > 0 and player_hp > 0 and training_ko_remaining <= 0.0 and not _returning_to_nexus
    _refresh_bittaran_attack_cue()

func _bittaran_tuned() -> bool:
    return BittaranTuning.on

func _load_part_stats() -> void:
    super._load_part_stats()
    if BittaranTuning.on:
        # 数値は標準機(320)のもの。機体ごとの体力の差は、比のまま残す。
        part_stats["max_hp"] = roundf(float(part_stats.get("max_hp", 320.0)) * BittaranTuning.sera_hp / 320.0)
        player_hp = float(part_stats["max_hp"])
    if _validation_supports.has("HP"):
        part_stats["max_hp"] = float(part_stats.get("max_hp",800.0)) * (1.0 + ValidationEconomy.SUPPORT_EFFECT["HP"])
        player_hp = float(part_stats["max_hp"])
    if _validation_supports.has("SPD"):
        part_stats["run_speed"] = float(part_stats.get("run_speed",4.0625)) * (1.0 + ValidationEconomy.SUPPORT_EFFECT["SPD"])
        part_stats["boost_speed"] = float(part_stats.get("boost_speed",6.09375)) * (1.0 + ValidationEconomy.SUPPORT_EFFECT["SPD"])
    if _validation_supports.has("EN"):
        part_stats["en_recovery_per_second"] = float(part_stats.get("en_recovery_per_second",24.0)) * (1.0 + ValidationEconomy.SUPPORT_EFFECT["EN"])

func _take_test_damage(raw: float) -> void:
    if SeraSave.validation_mode and target_hp <= 0:
        return
    if incoming_name != "":
        fight_hits[incoming_name] = int(fight_hits.get(incoming_name, 0)) + 1
    if _validation_supports.has("DEF"):
        raw *= 1.0 - ValidationEconomy.SUPPORT_EFFECT["DEF"]
    super._take_test_damage(raw)

func _begin_training_ko() -> void:
    if SeraSave.validation_mode:
        _validation_failed = true
    _note_fight(false)
    super._begin_training_ko()

func _tick_training_ko(delta: float) -> void:
    if SeraSave.validation_mode and _validation_failed:
        training_ko_remaining = maxf(0.0,training_ko_remaining-delta)
        if training_ko_remaining <= 0.0 and not _returning_to_nexus:
            _request_return_to_nexus()
        return
    super._tick_training_ko(delta)

func _try_validation_reward_save() -> void:
    if _validation_victory_awarded or _validation_failed:
        return
    if _validation_receipt.is_empty():
        _validation_receipt = SeraSave.prepare_validation_victory(_validation_broken_parts)
    _validation_victory_awarded = SeraSave.commit_validation_victory(_validation_receipt)
    if not _validation_victory_awarded:
        push_warning("SERA validation: victory reward could not be saved")

func _show_validation_result() -> void:
    if _validation_result != null or _validation_failed:
        return
    var layer := CanvasLayer.new()
    layer.name = "ValidationResultLayer"
    layer.layer = 90
    add_child(layer)
    _stop_player_audio()
    _validation_result = ValidationResult.new()
    layer.add_child(_validation_result)
    _validation_result.connect("action_requested",_on_validation_result_action)
    _validation_result.call("present",_validation_receipt,_validation_victory_awarded)

func _on_validation_result_action() -> void:
    if _validation_result_busy or _returning_to_nexus:
        return
    _validation_result_busy = true
    if _validation_victory_awarded:
        _validation_return_approved = true
        _request_return_to_nexus()
    else:
        _try_validation_reward_save()
        _validation_result.call("present",_validation_receipt,_validation_victory_awarded)
    _validation_result_busy = false

## 端末の「戻る」は、調整の画面が開いていれば、それを閉じるだけ。
func _on_system_back() -> void:
    if tuning_panel != null and tuning_panel.visible:
        tuning_panel.call("close")

func _request_return_to_nexus() -> void:
    if tuning_panel != null and tuning_panel.visible:
        tuning_panel.call("close")
        return
    # Never abandon a won encounter with an unsaved reward through another HUD
    # or platform back route. A saved result still waits for confirmation.
    if SeraSave.validation_mode and target_hp <= 0 and not _validation_failed and not _validation_return_approved:
        return
    super._request_return_to_nexus()


func _finish_bittaran_defeat(active_at_hit: bool, broke_on_hit: bool) -> void:
    _note_fight(true)
    if SeraSave.validation_mode and not _validation_failed and not _validation_victory_awarded:
        _validation_receipt = SeraSave.prepare_validation_victory(_validation_broken_parts)
        _try_validation_reward_save()
    if bittaran_attacks != null:
        bittaran_attacks.call("cancel")
    bittaran_attack_frame.clear()
    if bittaran_foot_ik != null:
        bittaran_foot_ik.call("clear_attack_pose")
    if bittaran_rig != null:
        bittaran_rig.call("clear_stomp_down_windup")
    if bittaran_foot_ik != null:
        bittaran_foot_ik.call("clear_attack_down_windup")
    if active_at_hit and bittaran_rig != null and not broke_on_hit:
        bittaran_rig.call("cancel_authored_attack_for_down")
    target_respawn_remaining = BOSS_DEATH_RESPAWN_SECONDS
    if bittaran_visual_r5 != null:
        # Already lying: it does not get up again to die.
        var lying: bool = r5_down_clock > 0.5 and r5_down_clock < BittaranR5Timing.DOWN_HOLD + 1.0
        r5_defeat_clock = BittaranR5Timing.DEFEAT_LYING if lying else 0.0
        r5_down_clock = -1.0
    _start_boss_death_fx()

func _build_debug_defeat_button(layer: CanvasLayer) -> void:
    debug_defeat_button = Button.new()
    debug_defeat_button.name = "DebugInstantDefeat"
    debug_defeat_button.text = "DEBUG / 即死"
    debug_defeat_button.theme = LaboTypography.common_theme()
    debug_defeat_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    debug_defeat_button.focus_mode = Control.FOCUS_NONE
    debug_defeat_button.add_theme_font_override("font", LaboTypography.control_font())
    debug_defeat_button.add_theme_font_size_override("font_size", 20)
    debug_defeat_button.add_theme_stylebox_override("normal", LaboTypography.terminal_segment_style("normal"))
    debug_defeat_button.add_theme_stylebox_override("hover", LaboTypography.terminal_segment_style("hover"))
    debug_defeat_button.add_theme_color_override("font_color", Color("#ffb58e"))
    layer.add_child(debug_defeat_button)
    debug_defeat_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    debug_defeat_button.offset_left = -218.0
    debug_defeat_button.offset_right = -14.0
    debug_defeat_button.offset_top = 276.0 if SeraSave.validation_mode else 376.0
    debug_defeat_button.offset_bottom = debug_defeat_button.offset_top + 54.0

func _debug_defeat_at(position: Vector2) -> bool:
    return is_instance_valid(debug_defeat_button) and debug_defeat_button.is_visible_in_tree() and debug_defeat_button.get_global_rect().has_point(position)

func _debug_defeat_bittaran() -> void:
    if target_hp <= 0 or player_hp <= 0 or training_ko_remaining > 0.0 or _mission_entry_pending or _returning_to_nexus or _validation_failed:
        return
    # Do not fabricate part breaks or combat hit statistics. Existing actual
    # breaks and the normal victory settlement remain intact.
    target_hp = 0
    _refresh_hp_bar()
    if is_instance_valid(debug_defeat_button):
        debug_defeat_button.hide()
    _finish_bittaran_defeat(true, false)
