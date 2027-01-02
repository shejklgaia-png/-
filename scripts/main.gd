## v101: Hold-to-guard user-authored pose, lock actions, suppress damage reaction.
## v100: Jump removed from normal touch input; debug-only TEST button/keyboard J.
## v99: Authored jump landing pose, hold 0.60s after landing before standing.
extends Node3D
## Shared SERA player-action runtime. Training and sortie scenes use the
## same input classification, animation dispatch, timing and action gates.
## Encounter overrides supply enemy/lock geometry, not player-action rules.
const BittaranTuning = preload("res://scripts/bittaran_tuning.gd")
const BossTuning = preload("res://scripts/sera_boss_tuning.gd")
const BossPanel = preload("res://scripts/bittaran_tuning_panel.gd")
const Edition = preload("res://scripts/sera_edition.gd")
const VersionIndicator = preload("res://scripts/version_indicator.gd")
const BattleStage = preload("res://scripts/sera_battle_stage.gd")
const WorldCelShading = preload("res://scripts/sera_fullbody_material_preview.gd")
const CombatReturnTransition = preload("res://scripts/sera_combat_return_transition.gd")
const LaboTypography = preload("res://scripts/sera_labo_round_skin.gd")
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const CombatVitals = preload("res://scripts/combat_vitals.gd")
const CAMERA_ZOOM = preload("res://scripts/sera_camera_zoom.gd")
const CAMERA_MATH = preload("res://scripts/sera_camera_math.gd")
const CAMERA_FRAMING = preload("res://scripts/sera_camera_framing.gd")
const INPUT_GESTURES = preload("res://scripts/sera_input_gestures.gd")
const MOVEMENT_MATH = preload("res://scripts/sera_movement_math.gd")
const RESOURCE_RULES = preload("res://scripts/sera_resource_rules.gd")
const LOCK_MANAGEMENT = preload("res://scripts/sera_lock_management.gd")
const COMBAT_FLOW = preload("res://scripts/sera_combat_flow.gd")
const COMBAT_TIMERS = preload("res://scripts/sera_combat_timers.gd")
const HIT_FX_PRESENTATION = preload("res://scripts/sera_hit_fx_presentation.gd")
const DAMAGE_POPUP_SPACING = preload("res://scripts/sera_damage_popup_spacing.gd")
const TARGET_LIFECYCLE = preload("res://scripts/sera_target_lifecycle.gd")
const PHYSICS_FRAME = preload("res://scripts/sera_physics_frame_rules.gd")
const MOTION_DIRECTION = preload("res://scripts/sera_motion_direction.gd")
const NOZZLE_STEERING = preload("res://scripts/sera_nozzle_steering.gd")
const THRUSTER_PRESENTATION = preload("res://scripts/sera_thruster_presentation.gd")
const THRUSTER_AUDIO = preload("res://scripts/sera_thruster_audio.gd")
const COMBAT_HUD_TEXT = preload("res://scripts/sera_combat_hud_text.gd")
const NUMERIC_HUD = preload("res://scripts/sera_numeric_hud.gd")
const HUD_LAYOUT = preload("res://scripts/sera_hud_layout.gd")
const DisplayProfile = preload("res://scripts/sera_display_profile.gd")
const GraphicsSettings = preload("res://scripts/sera_graphics_settings.gd")
const CLEAN_TRAINING_HUD = preload("res://scripts/sera_clean_training_hud.gd")
const FACING_ANGLE_DEBUG = preload("res://scripts/sera_facing_angle_debug.gd")
const DEV_DIAGNOSTICS = preload("res://scripts/dev_diagnostics.gd")
# Resolve the existing Save autoload at runtime. SceneTree --script probes may
# compile this scene before autoload singleton names are registered.
@onready var _sera_save_service: Node = get_node_or_null("/root/SeraSave")

func _record_sera_save(method: String, arguments: Array = []) -> void:
    if is_instance_valid(_sera_save_service) and (
            _sera_save_service.has_method(method)):
        _sera_save_service.callv(method, arguments)
## v84: Authored 3-stage Swordeffect atlas, exact board placement.
## v83: Three-stage tap melee combo; cancel 2 authored frames after follow-through.
## v82: Close-range side-step camera bound by target-relative player/camera bearing.
## One-finger portrait prototype: drag/hold to move, release to idle.
## v53: restore v51 camera elevation angle; preserve v52 camera screen-height framing; step minimum 2.0m.
## v54: project the target center through the final camera every frame for HUD marker following.
## v55: compact top-only HUD and lower camera focus, preserving the v51/v53 overhead angle.
## v56: slightly increase camera overhead angle while keeping v55 focus, zoom and HUD limits.
## v62: close step speed follows the target box SURFACE, not its center.
## v63: smoothly reduce side-step speed from 10m/s at 5m surface distance to 6m/s at 2m.
## v45 release-only flick classification and v9 held drag remain unchanged.
## v66: isolated, low-frequency enemy shooter with telegraph and projectile collision.
## v68: Blockbench-authored damage reaction on projectile hit.
## v69: Short Damageknock + direction-accurate collision-aware knockback.
## v70: Knockback range 1.20m; Damageknock clip retimed to 0.22s.
## v72: Radial run/boost toggle, with outer-ring input at 1.5x movement speed.
## v73: Full 168px radius is a single RUN disc; BOOST activates only beyond its rim.
## v74: Minimum side-step speed raised from 6m/s to 8m/s; smooth distance falloff retained.
## v77: time-delayed, fading player pose snapshots during step/boost.
## v90: RUN edge snap, 125%/110% BOOST hysteresis, 0.10s confirm and 0.15s acceleration.
## v92: Restore BOOST eligibility after damage without requiring touch release.
## v93: Shared user-authored metal impact sound on both enemy and player damage.
## v94: Supplied sound per actual hit: projectile, melee1/2, melee3; keep metal for areas.
## v91: Enemy attack-mode debug controls and four telegraphed enemy attacks.

const MOVE_SPEED: float = 3.25
const GROUND_MOVE_SPEED_SCALE: float = 1.25  # v148: speed up ground RUN and BOOST; debug airborne control unchanged.
# Analog RUN is the sole free-movement mode; outer drag clamps to full RUN.
const RUN_CONTROL_RADIUS: float = 105.0
const RUN_INPUT_DEADZONE_PIXELS: float = 16.875
# A side step is classified only when the finger is RELEASED.  In particular,
# a long horizontal hold/drag never becomes a step, even if it ends quickly.
const STEP_FLICK_MAX_SECONDS: float = 0.24
const STEP_FLICK_MIN_HORIZONTAL: float = 78.0  # viewport pixels (720px wide virtual screen)
const STEP_FLICK_MIN_PIXELS_PER_SEC: float = 500.0
const STEP_FLICK_MAX_VERTICAL_RATIO: float = 0.42  # abs(dy) / abs(dx)
# Downward release flick is BACKSTEP; v97 upward flick is JUMP only when debug-enabled.
# Preserve the side-step release-only threshold and orthogonal direction guard.
const STEP_FLICK_MIN_VERTICAL: float = 78.0  # Backstep unchanged; jump has a shorter threshold.
const STEP_FLICK_MAX_HORIZONTAL_RATIO: float = 0.42
# v256: Bash alone gets forgiving human-thumb timings. These constants are
# separate from STEP and archived JUMP so the 45-degree 8-way rule remains.
const BASH_FLICK_MAX_SECONDS: float = 0.42  # old: 0.24s
const BASH_FLICK_MIN_FORWARD_PIXELS: float = 30.0  # old: 50px
const BASH_FLICK_MIN_FORWARD_SPEED: float = 200.0  # old: 500px/s
const BASH_FLICK_CANDIDATE_GRACE_PIXELS: float = 38.0  # old: 18px
const BASH_FLICK_REVERSAL_RATIO: float = 1.35  # old: 1.20
const BASH_FLICK_TAIL_SECONDS: float = BASH_FLICK_MAX_SECONDS
const STEP_BACK: int = 2  # step_side: -1=left, +1=right, 2=back
# v100: Jump is archived as an optional debug-only action. It is NOT part of
# ordinary touch controls. Turning this flag on restores the v99 up-flick path
# without deleting the authored Jump animation, air actions or landing code.
const JUMP_TOUCH_INPUT_ENABLED: bool = false
const JUMP_FLICK_TAIL_SECONDS: float = 0.20
const JUMP_FLICK_MIN_VERTICAL: float = 50.0  # Reduced from 78px; backstep unchanged.
const JUMP_HEIGHT: float = 1.50  # fixed world-space apex above takeoff plane
# v300: Melee3 -> screen-DOWN flick: 5m rearward arc / 1.5m apex.
# Unlike archived ordinary Jump, this is a dedicated combo action.
const BACK_SOMERSAULT_DISTANCE: float = 5.0
const BACK_SOMERSAULT_HEIGHT: float = 1.5
# Symmetrical cubic Bezier controls at 4/3 of the actual 1.5m apex.
# Starts vertically, moves fastest near its peak, ends vertically.
const BACK_SOMERSAULT_ARC_CONTROL_HEIGHT_RATIO: float = 4.0 / 3.0
const BACK_SOMERSAULT_FLIGHT_SECONDS: float = 0.80
const BACK_SOMERSAULT_LANDING_SECONDS: float = 0.20
# Additional rear travel during the authored landing; ends at zero velocity.
const BACK_SOMERSAULT_LANDING_SLIDE_DISTANCE: float = 0.30
const BACK_SOMERSAULT_VISUAL_PIVOT_HEIGHT: float = 0.90
# Kick_b's extended right leg at original 0.20833s/0.79167s.
const BACK_SOMERSAULT_HIT_PROGRESS: float = 0.20833 / 0.79167
# v284: authored foot extension precedes liftoff. One 0.8s clip has
# contact at 0.20833/0.79167 of its duration and a post-hit rear flight.
const BACK_SOMERSAULT_STRIKE_SECONDS: float = (
    BACK_SOMERSAULT_FLIGHT_SECONDS * BACK_SOMERSAULT_HIT_PROGRESS)
const BACK_SOMERSAULT_REAR_FLIGHT_SECONDS: float = (
    BACK_SOMERSAULT_FLIGHT_SECONDS - BACK_SOMERSAULT_STRIKE_SECONDS)
const JUMP_FLIGHT_SECONDS: float = 0.80  # 0.000..0.375 authored seconds are retimed over flight
# New authored landing transition 0.375->0.500 runs after floor contact.
const JUMP_LANDING_MOTION_SECONDS: float = 0.125
const JUMP_LANDING_HOLD_SECONDS: float = 0.60  # hold the last landing key before standing
const JUMP_TAKEOFF_HORIZONTAL_FACTOR: float = 0.80  # retain 80% of horizontal speed
const JUMP_AIR_STEER_SPEED_FACTOR: float = 0.30  # ground RUN speed; never boosts in air
const JUMP_GRAVITY: float = 8.0 * JUMP_HEIGHT / (JUMP_FLIGHT_SECONDS * JUMP_FLIGHT_SECONDS)
# Authored clip's fall pose begins at the 0.20833s key of its 0.375s duration.
const JUMP_FALL_CLIP_START: float = 0.20833 / 0.375
# v318: all 360-degree dodge STEP directions travel 4m at base 15m/s,
# independent of lock target/distance. Equipment multipliers still apply.
# Side-kick follow-up retains its separate original 3m/10m/s timing.
const BACK_STEP_DISTANCE: float = 4.0
const STEP_FORWARD_DISTANCE: float = 4.0
const STEP_SIDE_DISTANCE: float = 4.0
# v339: a 0.1m swept launch, counted within the unchanged full 4m STEP.
const STEP_LAUNCH_WARP_DISTANCE: float = 0.1
const STEP_LAUNCH_FX_SECONDS: float = 0.05
const STEP_SPEED: float = 15.0  # m/s, equipment-adjusted
# Normal STEP covers its original 4m while accelerating from 15m/s,
# then spends additional time on a smooth braking tail. BOOST keeps the
# better sustained distance/time efficiency. Side kicks are independent.
const STEP_ACCEL_FRACTION: float = 0.15
const STEP_BRAKE_TAIL_DURATION_RATIO: float = 1.35
const STEP_BRAKE_EASE_POWER: float = 4.0
const SIDE_KICK_STEP_SPEED: float = 10.0  # preserve legacy combo kick timing
# Legacy speed policy retained for historic tests, not called by STEP.
const STEP_CLOSE_SPEED: float = 8.0
const STEP_CLOSE_SURFACE_DISTANCE: float = 2.0
const STEP_FALLOFF_START_SURFACE_DISTANCE: float = 5.0
const STEP_ORBIT_ANGLE_DEGREES: float = 35.0  # legacy-only reference
const STEP_MIN_ARC_LENGTH: float = 4.0
const STEP_MAX_ARC_LENGTH: float = 4.0
const STEP_MAX_DURATION: float = 0.50  # 4m / 15m/s = ~0.267s
const STEP_MIN_ORBIT_RADIUS: float = 0.10  # tangent is unstable at the exact center
const STEP_CLOSE_ORBIT_MAX_DEGREES: float = 120.0  # prevent circular loops when overlapping target
# v82: At point-blank range the player may orbit around the target rapidly.
# Limit the camera/player ANGULAR SEPARATION around the target, not the total
# camera rotation from a step's starting orientation. The rate cap prevents
# an instantaneous camera whip if the constraint is first exceeded.
const STEP_CLOSE_CAMERA_SURFACE_DISTANCE: float = 1.0  # distance to cube face (meters)
# v285: narrower target-centered camera/player separation during close orbit.
const STEP_CLOSE_CAMERA_MAX_RELATIVE_DEGREES: float = 45.0
# v287/v288: retain the low shoulder camera and prevent attack-by-attack
# zoom pumping. v288 also pursues SERA's position and yaw DURING attacks;
# the hold timer below controls zoom recovery, not angular follow.
# Never raise the pitch for combat: retain v56's 0.21 elevation.
const CAMERA_COMBAT_VISIBILITY_DISTANCE: float = 6.5
const CAMERA_COMBAT_YAW_HOLD_SECONDS: float = 0.45
const CAMERA_COMBAT_SHOULDER_DEGREES: float = 12.0
# Mirror the corrective shoulder only when SERA passes the target's SCREEN X.
# 2.5% of viewport width eliminates side swaps caused by camera micro-moves.
const CAMERA_SIDE_CROSS_HYSTERESIS_RATIO: float = 0.025
const CAMERA_SHOULDER_MIRROR_RATE: float = 7.0
const CAMERA_COMBAT_MAX_PLAYER_SIDE_DEGREES: float = 30.0
# v288: small SERA-follow lag with a hard distance/angle leash. Beyond the
# leash the camera moves at exactly the player's rate, never falling farther
# behind during fast movement or homing attacks.
const CAMERA_PLAYER_FOCUS_LEAD_METERS: float = 2.0
const CAMERA_PLAYER_FOCUS_FOLLOW_RATE: float = 15.0
const CAMERA_PLAYER_FOCUS_MAX_LAG_METERS: float = 0.65
const CAMERA_PLAYER_YAW_FOLLOW_RATE: float = 10.0
const CAMERA_PLAYER_YAW_MAX_LAG_DEGREES: float = 12.0
# v318: lateral room applies to yaw only. Translational / zoom sensitivity
# and the existing 10/s response outside this room remain unchanged.
const CAMERA_NORMAL_SIDE_ROOM_DEGREES: float = 22.0
const CAMERA_YAW_SMOOTH_MAX_TURN_DEGREES_PER_SECOND: float = 300.0
const CAMERA_STEP_ENTRY_SECONDS: float = 0.07
const CAMERA_STEP_RECOVERY_HOLD_SECONDS: float = 0.06
const CAMERA_STEP_RECOVERY_TOTAL_SECONDS: float = 0.30
const CAMERA_MELEE_FOLLOW_ACCEL_SECONDS: float = 0.65
const CAMERA_MELEE_FOLLOW_RELEASE_SECONDS: float = 0.18
const CAMERA_MELEE_FOCUS_PEAK_RATE: float = 27.0
const CAMERA_MELEE_YAW_PEAK_RATE: float = 20.0
const CAMERA_COMBAT_MIN_RADIUS: float = 11.3
const CAMERA_COMBAT_ZOOM_OUT_SPEED: float = 8.0
# v286: minimum safe target->SERA orbit radius includes the wide outer
# legs and SERA's shoulder width, not merely the central hitbox.
# Four metres AFTER second kick contact, never part of an orbit.
const SIDE_KICK_BOOST_DISTANCE: float = 4.0
# Authored Kick_l/Kick_r each last 0.65s at default stats:
# 3m / 10m/s * (13/6). Post-second-hit travel remains a separate 4m dash.
const SIDE_KICK_DURATION_REFERENCE_DISTANCE: float = 3.0
const SIDE_KICK_SAFE_ORBIT_RADIUS: float = 3.55  # historic bound; not boost distance
const STEP_CLOSE_CAMERA_MAX_TURN_RATE_DEGREES: float = 300.0
const STEP_CLOSE_CAMERA_RECOVERY_SECONDS: float = 0.18
# Attack begins on a short tap. Dragging still uses v9's screen-space controls.
const TAP_MAX_TRAVEL: float = 18.0  # Pixels, measured over the full pointer gesture.
const TAP_MAX_DURATION: float = 0.32  # Seconds; long holds are not attacks.
const GUARD_HOLD_SECONDS: float = TAP_MAX_DURATION  # Hold still for 0.32s to raise shield.
# v185: The attack starts when the player's center is within 2m of the
# target collision surface; this also terminates PRE-attack melee homing.
const MELEE_SURFACE_REACH: float = 2.0
# 1段目と刀の2段目は、振っている間に標的が離れても刃が届くよう、ここまで詰める。槍は長いので詰めない。
const FIRST_CLOSE_STOP: float = 1.50
const KATANA_DROP_STOP: float = 1.30
# Preserve v183 melee contact assist and independent Bash activation distance.
const MELEE_HIT_ASSIST_BASE_REACH: float = 0.75
const MELEE_BOOST_DEFAULT_SPEED: float = 11.5  # v181: A speed; per-booster stat overrides.
const MELEE_BOOST_DEFAULT_DURATION: float = 0.4  # v182 A pre-strike homing cap.
# Preserve v13 hit timing (confirmed by user).
const TARGET_MAX_HP: int = 500
const STRIKE_DAMAGE = [12, 12, 26]  # Per-stage damage for melee1, Melee2, Melee3.
const STRIKE_ACTIVE_FROM: float = 0.130
const STRIKE_ACTIVE_TO: float = 0.345
const STRIKE_ASSIST_AT: float = 0.170
const HeavySword = preload("res://scripts/sera_wr05.gd")
const ClawArms = preload("res://scripts/sera_claw.gd")
const ClawArc = preload("res://scripts/sera_claw_arc.gd")
const CLAW_STOP := 1.15 # 剣より短い間合いまで寄る
var claw_arc: ClawArc
# 両手の武器（ツインブレード・ナックル・ポール・両手剣・刀）のコンボセット。動き・数値・段のつながりは assets/arms/poses.gd
const ArmsArc = preload("res://scripts/sera_arms_arc.gd")
var arms_arc: ArmsArc
var arms_clip := "" # いま出している動き(クリップ名)
var arms_last := "" # 終わったばかりの技。続きの受付中だけ使う
var arms_last_stage := 0
var arms_way := "" # 受け付け済みの入力（N=タップ F・R・B・L=フリック）
var arms_drag := false # 引いたまま溜めている
var arms_go := "" # これから始める動き
var arms_hit := 0 # 次に判定する命中の番号
var arms_carry := 0.0 # 端数の威力。次の一撃へ足す
var arms_from := Vector3.ZERO # 動きながら出す攻撃の始点（目標から見た位置）
var arms_gap := 0.0
var arms_turn := 0.0 # 目標のまわりを回る角度(ラジアン)
var arms_clock := 0.0
var arms_taps: Array[float] = [] # 連打の時刻。旋武の回転の速さを決める
var arms_level := 0 # 溜めの段
var arms_float_time := 0.0 # タップで溜める技: 溜め始めてからの秒数
var arms_float_velocity := Vector3.ZERO # 溜めながら飛ぶ速さ
var arms_rush := 0.0 # タップで放してから、標的へ詰めている秒数
var charge_view := 0.0 # 溜め斬りの寄り(0=ふだん 1=寄り切り)
var charge_view_low := 0.0 # 振り下ろしの低さ
var charge_view_side := 0.0 # 寄る側の肩
var charge_view_kick := 0.0 # 当たった時の縦揺れ
var arms_power := 1.0
var arms_armor := 0.0 # スーパーアーマーが耐えられる残りのダメージ
const ARMS_TAP_WINDOW := 0.9 # 連打を数える時間の幅(秒)
const ARMS_FLOAT_SPEED := 2.4 # 溜めながら飛ぶ速さ(m/秒)。走りの約6割
const ARMS_FLOAT_EASE := 6.0 # 飛び始めと止まり方のなめらかさ
const ARMS_ARMOR := 40.0 # 仮の値：1回の攻撃で耐えられる合計ダメージ
const Hammer = preload("res://scripts/sera_hammer.gd")
const HammerArc = preload("res://scripts/sera_hammer_arc.gd")
const HAMMER_STOP := 1.35 # 打撃面が届く間合い
const HAMMER_THICKNESS := 0.32 # 頭は半径0.4mあるので、刃より太く当たる
# 当たりの表のコマから見た、当たりの始まりと終わり。3段目は振り下ろした後だけ当たる
const HAMMER_ACTIVE := [Vector2(-3.0, 4.0), Vector2(-3.0, 4.0), Vector2(0.0, 7.0)]
# 高い所から攻撃した時に、標的の高さまで降りる動き。[加速, 減速](m/秒²)と、頭が通る高さ(足元から, m)
const HAMMER_DIVE := [45.0, 30.0]
const HAMMER_SWING_HEIGHT := 1.5
var hammer_arc: HammerArc
var hammer_dive_speed := 0.0
var wr05_fps := HeavySword.DEFAULT_FPS
# The Blockbench clips use 24 fps. Cancel roughly two frames (0.0833 s)
# after each authored follow-through, without shortening standalone recovery.
const STRIKE_CLIPS = ["melee1", "Melee2", "Melee3"]
const KATANA_STRIKE_CLIP: String = "Melee_katana"
const KATANA_SECOND_STRIKE_CLIP: String = "Melee_katana2"
# Katana's 2-stage chain ends on its second authored-derived slash,
# while the original sword keeps its independent 3-stage chain.
# v167: a forward flick after stage 3 triggers the authored shield bash.
# Allow a brief post-finisher window, then one tap after Bash to loop to stage 1.
const BASH_LINK_SECONDS: float = 0.65
# Post-Melee3 lateral flick uses the same trajectory and cost as a STEP.
# Kick damage borrows melee1 until dedicated kick stats are specified.
# Both authored kicks straighten alternate legs at these original 1s keys.
const SIDE_KICK_HIT_PROGRESS = [0.25, 0.58333]
# v280: start lateral travel at each authored SECOND windup, not on kick start.
# Original 1.0s Blockbench keys: Kick_r=0.33333, Kick_l=0.41667.
const SIDE_KICK_SECOND_WINDUP_R: float = 0.33333
const SIDE_KICK_SECOND_WINDUP_L: float = 0.41667
# v343: 0.65s nominal duration, mapped over the complete authored
# Kick_l / Kick_r timeline. Equipment step-time/speed modifiers still apply.
# Does not retime the unrelated 0.80s Kick_b or affect 4m exit distance.
const SIDE_KICK_MOTION_TIME_MULTIPLIER: float = 13.0 / 6.0
const SIDE_KICK_REACH: float = MELEE_SURFACE_REACH
const BASH_CONTACT_TIME: float = 0.25
const BASH_TRACK_SECONDS: float = 0.20  # Max time to enter Bash reach before launch.
const FOLLOWUP_TRACK_SECONDS: float = 0.20  # Melee2/Melee3 pre-strike homing cap.
const ARMS_CLOSE_FRAMES: float = 12.0 # コンボセット：当たる直前に、もう一度詰め始めるコマ。遅い一撃ほど早くから詰める
const ARMS_CLOSE_SHARE: float = 0.12
const ARMS_SLIP_WAIT: float = 8.0 # 回避を兼ねる派生：このコマ以内に当たる一撃だけは、当ててから出す
const ARMS_KEEP_SPEED: float = 9.0 # 間合いを保つ武器が、近すぎる時に下がる速さ
# Verified Blockbench key times from assets/sera_source.json (v181 model).
const BASH_WINDUP_KEY: float = 0.20833
const FOLLOWUP_WINDUP_KEYS = [0.0, 0.08333, 0.20833]
const BASH_DAMAGE: int = 12
const BASH_REACH: float = 0.95  # Unchanged from v183 (0.75 + 0.20).
const STRIKE_CANCEL_TIMES = [7.0 / 24.0, 7.0 / 24.0, 15.0 / 24.0]
# v284: a reserved cardinal flick cancels Melee3 0.05s after its
# authored 15/24s swing-through. Melee1 restart remains unchanged.
const MELEE3_FLICK_CANCEL_DELAY: float = 0.05
# Each strike has an independent active window and close-range assist.
# melee1 preserves the original hit and impact timing exactly.
const STRIKE_ACTIVE_FROM_TIMES = [0.130, 0.130, 0.290]
const STRIKE_ACTIVE_TO_TIMES = [0.345, 0.345, 0.625]
const STRIKE_ASSIST_TIMES = [0.170, 0.170, 0.350]
# Stage 3 is longer; keep the v82 sword-trail frames in sync with its swing.
const STRIKE_TRAIL_OFFSETS = [0.012, 0.012, 0.180]
const BLADE_THICKNESS: float = 0.14
const HIT_FLASH_SECONDS: float = 0.145
const TARGET_RESPAWN_SECONDS: float = 1.35
enum CombatState { IDLE, MELEE_APPROACH, DASH, STRIKE, BASH, BASH_TRACK, STRIKE_TRACK, BACK_KICK_TRACK }
# v112: Persistent handedness changes RUN animation selection only.
const FrameRateSettings = preload("res://scripts/sera_frame_rate_settings.gd")
const HANDEDNESS_SETTINGS_FILE: String = "user://sera_settings.cfg"
const NEXUS_SCENE: String = "res://scenes/command_nexus.tscn"
const CAMERA_FOLLOW_RATE: float = 1.65
const CAMERA_IDLE_RECENTER_RATE: float = 1.05  # How quickly the player eases toward a clear centered resting position.
const CAMERA_MOVING_YAW_SCALE: float = 0.55  # Softer rotation during drag to preserve left/right movement.
# v229: anticipate screen edges, cap angular corrections and reserve zoom.
const CAMERA_EDGE_GUARD_RATIO: float = 0.008
const CAMERA_EDGE_MAX_CORRECTION_DEGREES_PER_SECOND: float = 240.0
const CAMERA_FIT_RADIUS_RESERVE: float = 0.12
const CAMERA_FIT_RELAX_SPEED: float = 1.25
const CAMERA_ZOOM_RECOVERY_RATE: float = 3.0
const TARGET_CAMERA_BOB_ENVELOPE: float = 0.07
# v234: responsive but slightly trailing camera dolly as the player closes
# distance to the target. These govern zoom IN only, never safety zoom OUT.
const CAMERA_NEAR_DOLLY_BLEND_START: float = 8.0
const CAMERA_NEAR_DOLLY_BLEND_FULL: float = 5.0
const CAMERA_NEAR_DOLLY_PLAYER_SPEED_RATIO: float = 0.88
const CAMERA_NEAR_DOLLY_SPEED_FILTER_RATE: float = 10.0
const CAMERA_NEAR_DOLLY_MAX_ACCEL: float = 24.0
const CAMERA_NEAR_DOLLY_SETTLE_SPEED: float = 0.70
const CAMERA_NEAR_DOLLY_GAP_RATE: float = 6.0
const CAMERA_NEAR_DOLLY_MAX_CLOSING_SAMPLE: float = 12.0
const TARGET_IDLE_GAP_RATIO: float = 0.034  # Resting silhouette gap as a fraction of viewport width.
const SIDE_SWITCH_PIXELS: float = 2.0  # Only used while moving and on release: no 3.5% dead-band.
const MAX_SIDE_SEARCH_ANGLE: float = 1.5  # radians; only the nearest clear orbit angle is used
# Scale the preferred combat orbit, not frame-fit/clearance corrections.
const CAMERA_DISTANCE_SCALE: float = 0.60
const MIN_SEPARABLE_DISTANCE: float = 1.9  # closer than silhouettes: orbit cannot solve occlusion
const CAMERA_BASE_RADIUS: float = 16.0
const CAMERA_CLOSE_RADIUS: float = 8.8  # v233: slightly wider closest framing (previously 7.8m).
const CAMERA_CLOSE_RANGE: float = 1.5  # Player-target distance where zoom-in is complete.
const CAMERA_FAR_RANGE: float = 12.0  # Restore standard view beyond this separation.
const CAMERA_ELEVATION_RATIO: float = 0.21  # v56: slightly stronger bird's-eye pitch (11.9 degrees vs 7.5 degrees).
const CAMERA_FOCUS_DROP: float = 1.35  # v55: move camera AND focus down 0.45m; preserve the pitch via elevation ratio.
const SCREEN_MARGIN_X: float = 0.02  # Only 2% margin for the core torso; forearms may leave view.
const SCREEN_MARGIN_TOP: float = 0.145  # v55: keep the whole player below the compact top HUD.
const SCREEN_MARGIN_BOTTOM: float = 0.75  # v52: reserve bottom 25% for thumb / on-screen controls.
const CAMERA_BODY_HALF_WIDTH: float = 0.78  # Idle composition silhouette (shoulders/arms)
const CAMERA_SAFE_CORE_HALF_WIDTH: float = 0.38  # Hard edge limit only protects the core torso
const CAMERA_HEAD_HEIGHT: float = 1.85
const TARGET_BASE_HEIGHT: float = 1.53
const TARGET_HALF_SIZE: float = 1.0  # 2m wide and 2m tall (X/Y).
const TARGET_BODY_HALF_DEPTH: float = 1.70  # v239: 3.4m nose-to-tail along Z.
# Framing includes the attached head, side-frame legs and feet (not only the core).
const TARGET_FRAME_HALF_WIDTH: float = 2.35  # v240 broad arm/leg outer frame.
const TARGET_FRAME_HALF_HEIGHT: float = 1.53
const TARGET_FRAME_HALF_DEPTH: float = 2.35
# Only the target blocks movement. The visual ground is deliberately unbounded.
const PLAYER_COLLISION_LAYER: int = 1
const TARGET_COLLISION_LAYER: int = 2
# Root motion stays y=0; this standing capsule covers the character's torso/legs.
const PLAYER_COLLISION_RADIUS: float = 0.40
const PLAYER_COLLISION_HEIGHT: float = 1.85
const TARGET_FRAME_MARGIN_X: float = 0.025  # Keep all target corners onscreen
const TARGET_FRAME_MARGIN_Y: float = 0.145  # v55: do not frame the target behind the top HUD.
const TARGET_FRAME_BOTTOM: float = 0.75  # v52: reserve the same lower control area for target corners.
const FAR_SIDE_SCRIPT = preload("res://scripts/sera_far_side.gd")
const SERA_SCRIPT = preload("res://scripts/sera_rig.gd")
const PART_STATS = preload("res://scripts/sera_part_stats.gd")
const TARGET_SCAFFOLD = preload("res://scripts/sera_target_scaffold.gd")
const TARGET_MOTION_SCRIPT = preload("res://scripts/training_target_motion.gd")
const TARGET_PARTS_SCRIPT = preload("res://scripts/target_parts.gd")
const SURFACE_WEAR = preload("res://scripts/sera_surface_wear.gd")
const OUTLINE_SCRIPT = preload("res://scripts/sera_view_edges.gd")
# Shared screen projection and directional rules for new flick actions.
const FLICK_DIRECTION_POLICY = preload("res://scripts/flick_direction_policy.gd")
const TrainingDefaults = preload("res://scripts/training_defaults.gd")
# v178 prototype damage table: AIM, LEAD, SHOCK, ARC, respectively.
const ENEMY_ATTACK_HP_DAMAGE = [18.0, 22.0, 28.0, 34.0]
const ENEMY_ATTACK_SHIELD_COST = [23.0, 28.0, 36.0, 42.0]
const TRAINING_KO_RECOVERY: float = 2.5
const UI_SCRIPT = preload("res://scripts/touch_overlay.gd")
const SWORD_TRAIL_SCRIPT = preload("res://scripts/sword_trail.gd")
const HIT_BURST_SCRIPT = preload("res://scripts/hit_burst.gd")
const ENEMY_SHOOTER_SCRIPT = preload("res://scripts/enemy_shooter.gd")
const ENEMY_DEBUG_SCRIPT = preload("res://scripts/enemy_debug_ui.gd")
const PROJECTILE_HIT_FLASH_SECONDS: float = 0.22
# Knockback is real CharacterBody3D displacement, not Blockbench root motion.
# A brief ease-out moves up to 1.2 m without passing through the target cube.
const DAMAGE_KNOCKBACK_DISTANCE: float = 1.20  # meters
const DAMAGE_KNOCKBACK_DURATION: float = 0.24  # seconds
const Blowback = preload("res://scripts/sera_blowback.gd")
const BLOW_TURN_SPEED := deg_to_rad(600.0)  # 吹っ飛びとノックダウンの間に、向き直る速さの上限
const BLOWBACK_DISTANCE: float = 3.4  # 吹っ飛ぶ距離 m。機体の重さで変わる割合は、短いのけぞりと同じ
const FALL_DISTANCE: float = 1.9  # 規定回数まで受けて、うつ伏せに倒れる時の距離 m
# v77: temporal afterimages are world-space pose snapshots, not offset
# overlays of the current rig pose. No background blur or post-process.

# v177: trial A medium/B heavy equipment performance.
const TEST_EN_MAX: float = 100.0
const EN_RECOVERY_UNLOCK_RATIO: float = 0.60
const TEST_SH_MAX: float = 100.0
var part_stats: Dictionary = {}
var player_hp: float = 800.0
var energy: float = TEST_EN_MAX
var shield: float = TEST_SH_MAX
var energy_exhausted: bool = false
var energy_out: bool = false  # 回避1回分のENが無い間
var energy_recovery_pause: float = 0.0
var shield_recovery_pause: float = 0.0
var guard_break_remaining: float = 0.0
var guard_break_hits: int = 0
var _shield_cracks := preload("res://scripts/sera_shield_cracks.gd").new()
var shield_shattered: bool = false  # 割れてから、構えられる残り(BittaranTuning.guard_back)に戻るまで
var down_remaining: float = 0.0
var resources_label: Label
var vitals_hud: Control
var clean_training_hud: Control
var angle_debug_overlay: Control
var angle_debug_button: Button
var visual_torso_screen: Vector2 = Vector2.ZERO
var visual_torso_screen_initialized: bool = false
const TARGET_HP_BAR_WIDTH: float = 246.0
var core_label: Label
var test_hit_button: Button
var test_break_button: Button
var move_target_button: Button
var diagnostic_button: Button
var diagnostic_copy_button: Button
var diagnostic_overlay: Control
var diagnostic_enabled: bool = false
var diagnostic_sample_elapsed: float = 0.0
var incoming_damage_label: Label
var incoming_damage_remaining: float = 0.0
var training_ko_remaining: float = 0.0
var target_motion: RefCounted
var target_floor_mark: Node3D
var target_move_enabled: bool = true
var training_settings: Dictionary = {}
var stagger_value: float = 0.0
var stagger_remaining: float = 0.0
var part_break_remaining: float = 0.0
var last_hit_time: float = -100.0

var player: CharacterBody3D
var rig: Node3D
var camera: Camera3D
var target: Node3D
var target_parts: Node3D
var locked_target_part_id: String = ""
# An empty part ID identifies BODY; auto_lock_initialized distinguishes
# an intentional BODY lock from initial acquisition (manual compatibility).
var auto_lock_initialized: bool = false
var manual_part_lock_active: bool = false
var auto_lock_enabled: bool = true
# v305: AUTO has no confirmation timer. Retain the historic constant and
# pending variables only as zeroed compatibility state for older callers.
const AUTO_LOCK_SWITCH_CONFIRM_SECONDS: float = 0.0
var auto_lock_pending_part: String = ""
var auto_lock_pending_elapsed: float = 0.0
var lock_switch_left_button: Button
var lock_switch_right_button: Button
var lock_mode_button: Button
# v303: optional two-ray world visualization, OFF by default.
var lock_lines_button: Button
var lock_lines_visible: bool = false
var lock_line_root: Node3D
var lock_line_meshes: Array[MeshInstance3D] = []
const LOCK_LINE_BEAM_RADIUS: float = 0.017
const LOCK_LINES_BUTTON_SIZE: Vector2 = Vector2(128.0, 43.0)
# Horizontal lock layout is preserved: left near center, AUTO at 75%,
# right at the edge. Only the vertical anchor is moved below combatants.
const CONTROLLER_REGION_START_RATIO: float = 0.50
# v286: keep persistent LOCK UI off the middle of the combat scene.
const LOCK_CONTROLS_VERTICAL_RATIO: float = 0.76
const LOCK_SWITCH_BUTTON_SIZE: Vector2 = Vector2(104.0, 58.0)
const LOCK_MODE_BUTTON_SIZE: Vector2 = Vector2(128.0, 58.0)
const CONTROLLER_BUTTON_TOP_INSET: float = 8.0
const LOCK_SWITCH_EDGE_INSET: float = 8.0
var target_parts_label: Label
var target_collider: AnimatableBody3D
var enemy_shooter: Node3D
var enemy_attack_pool: Node3D
var enemy_debug_ui: Control
var projectile_hit_overlay: ColorRect
var projectile_hit_flash_remaining: float = 0.0
var damage_reaction_active: bool = false
var guard_active: bool = false
var guard_still_ms: int = 0             # 指が止まり始めた時刻(ビットタラン戦の試作)
var guard_still_pos: Vector2 = Vector2.ZERO
var guard_took_hit: bool = false
var keyboard_guard_held: bool = false
var damage_knockback_elapsed: float = 0.0
var damage_blow: String = ""  # 今受けている動き。空なら短いのけぞり
var incoming_blow: bool = false  # 次に受ける攻撃は吹っ飛ぶ
var damage_knockback_direction: Vector3 = Vector3.ZERO
var touch_ui: Control
var state_label: Label
var hud_panel: Panel  # v55: compact header; a single v112 preference button receives touch.
var handedness_button: Button
var nexus_button: Button
var _returning_to_nexus: bool = false
var _previous_quit_on_go_back: bool = true
# v231: sample the same physics-interpolated actor positions that render.
var _previous_physics_interpolation: bool = false
var camera_player_render_position: Vector3 = Vector3.ZERO
var camera_target_render_position: Vector3 = Vector3.ZERO
var left_handed: bool = false
var step_status_label: Label
var bird_motion_source_label: Label
var step_detail_label: Label
var step_hud_touch: int = -1
var step_hud_mouse_press: bool = false
var current_touch: int = -1
var mouse_down: bool = false
var pointer_origin: Vector2 = Vector2.ZERO
var touch_lock_origin_initialized: bool = false
var pointer_location: Vector2 = Vector2.ZERO
# Analog 360-degree input is continuous; no 45-degree quantization.
var direction_input: Vector2 = Vector2.ZERO
# Persistent nozzle presentation shared by STEP and combat.
var thruster_presentation = THRUSTER_PRESENTATION.new()
var thruster_audio: Node
var gesture_active: bool = false
var gesture_suppressed_from_damage: bool = false
var gesture_suppressed_from_landing: bool = false
var gesture_start_ms: int = 0
var gesture_max_travel: float = 0.0
var gesture_start_ground_velocity: Vector3 = Vector3.ZERO
var jump_flick_samples: Array[Dictionary] = []
var jump_active: bool = false
var jump_elapsed: float = 0.0
var jump_horizontal_velocity: Vector3 = Vector3.ZERO
# An aerial step/attack suspends the ascent/descent. Once finished, gravity
# resumes from the actual current height, playing only Jump's falling keys.
var jump_fall_after_action: bool = false
var jump_fall_elapsed: float = 0.0
var jump_fall_start_height: float = 0.0
var jump_fall_duration: float = 0.0
# The visual training floor is not a PhysicsBody. World Y is exclusively
# owned by authored flight/STEP/MELEE or this passive gravity recovery.
var passive_fall_velocity: float = 0.0
# Landing is a separate grounded, input-locked state. The exact final authored
# key is held 0.60s AFTER the 0.125s landing transition finishes.
var landing_active: bool = false
var landing_elapsed: float = 0.0
var landing_from_somersault: bool = false
var back_somersault_landing_slide_previous: float = 0.0
var back_somersault_active: bool = false
var back_somersault_launched: bool = false  # set only after confirmed foot contact
var back_somersault_elapsed: float = 0.0
var back_somersault_start: Vector3 = Vector3.ZERO
var back_somersault_direction: Vector3 = Vector3.ZERO
var back_somersault_original_rig_y: float = 0.195
var back_somersault_has_authored_clip: bool = false
var back_somersault_hit: bool = false
var back_somersault_hit_checked: bool = false
var back_kick_track_elapsed: float = 0.0
var player_floor_mark: Node3D
var step_active: bool = false
var step_kick_side_request: int = 0  # transient; keep STEP method API unchanged
var side_kick_active: bool = false
var side_kick_side: int = 0  # -1 Kick_l, +1 Kick_r; distinct from screen travel
var side_kick_travel_anchor_set: bool = false  # second windup reached
# No circular phase: second contact, then NEXT tick a fixed 4m dash.
var side_kick_linear_active: bool = false
var side_kick_linear_start: Vector2 = Vector2.ZERO
var side_kick_linear_start_elapsed: float = 0.0
var side_kick_linear_direction: Vector2 = Vector2.ZERO
var side_kick_linear_distance: float = 0.0
var side_kick_world_direction_request: Vector3 = Vector3.ZERO
var side_kick_did_hit: bool = false
var side_kick_hit_mask: int = 0
var side_kick_hit_count: int = 0
var step_elapsed: float = 0.0
var step_duration_current: float = STEP_MIN_ARC_LENGTH / STEP_SPEED
var step_speed_current: float = STEP_SPEED  # snapshotted once on each flick
var step_arc_length: float = 0.0
var step_start_offset: Vector2 = Vector2.ZERO  # Player XZ relative to target.
var step_target_center: Vector2 = Vector2.ZERO
var step_signed_angle: float = 0.0
var step_linear_fallback: bool = false  # ordinary screen STEPs linear; side kicks orbit target
var step_linear_offset: Vector2 = Vector2.ZERO
# In screen-directed flicks, this holds forward/back step distance signed
# against SERA's own facing; legacy debug STEPs retain their old orbit.
var step_radial_delta: float = 0.0
var step_flick_direction: Vector2 = Vector2.ZERO
var step_side: int = 0  # -1 left / +1 right / STEP_BACK backward
var step_close_camera: bool = false
# Shared across _physics_process and _process. Avoid a cross-function local.
var close_step_camera_this_frame: bool = false
var close_step_camera_recovery_remaining: float = 0.0
var camera_step_entry_elapsed: float = CAMERA_STEP_ENTRY_SECONDS
var camera_step_recovery_elapsed: float = CAMERA_STEP_RECOVERY_TOTAL_SECONDS
var camera_step_recovery_active: bool = false
var camera_melee_follow_weight: float = 0.0
var step_traveled_distance: float = 0.0  # Measured, not the intended orbit length.
var step_last_elapsed: float = 0.0
var step_has_last: bool = false
var combat_state: CombatState = CombatState.IDLE
var elapsed: float = 0.0
var camera_yaw: float = 0.0
var camera_focus_follow_xz: Vector2 = Vector2.ZERO
var camera_near_filtered_bearing: float = 0.0
var camera_near_bearing_initialized: bool = false
var camera_combat_hold_remaining: float = 0.0
var camera_lateral_follow_weight: float = 0.0
var camera_radius: float = CAMERA_BASE_RADIUS * CAMERA_DISTANCE_SCALE
var camera_follow_radius: float = CAMERA_BASE_RADIUS * CAMERA_DISTANCE_SCALE
var camera_fit_radius_floor: float = 0.0
var camera_zoom := CAMERA_ZOOM.new()
var camera_last_separation: float = -1.0
var camera_filtered_closing_speed: float = 0.0
var camera_dolly_in_speed: float = 0.0
var camera_near_dolly_weight: float = 0.0
var player_screen_side: int = 1  # Last observed side relative to TARGET screen X.
var camera_shoulder_mirror: float = 1.0  # Smooth +1(right) to -1(left).
var was_running: bool = false
var floor_stage: Node3D
var battle_stage: Node3D  # ボス戦の地域の背景。トレーニングでは null
var blur_last_player_position: Vector3 = Vector3.ZERO
var blur_velocity: Vector3 = Vector3.ZERO
var blur_active_this_physics_frame: bool = false
var blur_step_this_physics_frame: bool = false
var _motion_blur_option_enabled: bool = true
var battle_lighting: bool = true  # 出撃ごとに一度だけ読み、背景・装甲・影で共有。
# v216: one acceleration flare for each STEP or new melee homing action,
# not a continuous flicker while the action remains active.
var thruster_accel_previous_step: bool = false
var thruster_accel_previous_somersault: bool = false
var thruster_accel_previous_tracking_state: int = -1
# v36: One shared low-cost circular ground shadow for both combatants.
var ground_shadow_mesh: CylinderMesh
var ground_shadow_material: StandardMaterial3D
# v13 strike timing and v9 camera retained; v17 crescent texture and larger sparks.
var target_mesh: MeshInstance3D
var target_material: StandardMaterial3D
var hp_label: Label
var hp_fill: ColorRect
var damage_label: Label
var hit_burst: Node3D
var hit_audio: AudioStreamPlayer  # Combo stages 1+2, on confirmed target hit only.
var melee_finisher_audio: AudioStreamPlayer  # Combo stage 3, confirmed hit only.
var player_hit_audio: AudioStreamPlayer  # v93 metal sound retained for area attacks.
var player_bullet_hit_audio: AudioStreamPlayer  # AIM/LEAD projectile hit only.
var guard_bullet_hit_audio: AudioStreamPlayer  # Guarded AIM/LEAD projectile hit only.
var _se := preload("res://works_gate/works_slim_sound.gd").new()
var _player_prev: Dictionary = {}
var _right_step: AudioStreamPlayer
var _shield_block: AudioStreamPlayer
var _kick_impact: AudioStreamPlayer
var _bash_impact: AudioStreamPlayer
var footstep_audio: AudioStreamPlayer  # Visual sole contacts; no timer-based walking beat.
var player_collision_shape: CollisionShape3D
var collision_height_extension: float = 0.0
var sword_trail: Node3D
var target_hp: int = TARGET_MAX_HP
var hit_stop_remaining: float = 0.0
var _contact_impact := preload("res://scripts/sera_contact_impact.gd").new()
var _molten_cuts := preload("res://scripts/sera_molten_cut.gd").new()
var _cut_window := Vector2.ZERO
var hit_flash_remaining: float = 0.0
var target_respawn_remaining: float = 0.0
var damage_popup_remaining: float = 0.0
var impact_origin: Vector3 = Vector3.ZERO
# Keep the legacy newest popup for test/scene compatibility, but allow up
# to five older impacts to remain visible during fast attack combos.
const DAMAGE_POPUP_HISTORY_CAPACITY: int = 5
var damage_popup_offset: Vector2 = Vector2.ZERO
var damage_popup_history: Array[Dictionary] = []
var strike_index: int = 0  # Zero-based stage within the active chain.
var combo_queued: bool = false  # One buffered tap for the next attack stage.
var bash_queued: bool = false
var bash_combo_queued: bool = false
# A flick during Melee3 is buffered until 0.10s after its strike-through key.
var buffered_side_kick_flick: Vector2 = Vector2.ZERO
var buffered_side_kick_world_direction: Vector3 = Vector3.ZERO
var buffered_side_kick_side: int = 0  # -1=Kick_l, +1=Kick_r, 2=Kick_b
var bash_flick_candidate: bool = false
var side_kick_flick_candidate: bool = false
var kick_touch_started_in_window: bool = false
var kick_debug_text: String = ""
var kick_debug_remaining: float = 0.0
var last_melee3_finished_ms: int = -9999999
var gesture_screen_forward: Vector2 = Vector2.UP  # Screen-projected SERA front at flick start.
var guard_flick_axis_captured: bool = false  # A long GUARD hold can outlast camera recentering.
var bash_followup_window_remaining: float = 0.0
var bash_loop_window_remaining: float = 0.0
var bash_did_hit: bool = false
var bash_prev_time: float = 0.0
var bash_track_elapsed: float = 0.0
var melee_boost_elapsed: float = 0.0
var katana_drop_y := 0.0
var followup_track_elapsed: float = 0.0
var strike_did_hit: bool = false
var strike_prev_time: float = 0.0
var strike_prev_blade: PackedVector3Array = PackedVector3Array()

var _previous_combat_input_accumulation: bool = true

# 出撃先が明示的に参加する。訓練・OP・ビットタラン専用の戦闘には生成しない。
var _boss_tune: BossTuning
var _boss_panel: BossPanel
var _boss_button: Button
var _boss_hits := 0


func _prepare_boss_tuning(label: String, rules: GDScript = null, durability: Dictionary = {}) -> void:
    if not Edition.dev() or Edition.demo():
        return
    var save := get_node_or_null("/root/SeraSave")
    if save == null or bool(save.get("validation_mode")) or BossTuning.Areas.scene_of(self).is_empty():
        return
    var hp := _target_health_cap()
    _boss_tune = BossTuning.new()
    _boss_tune.begin(self, label, hp, rules, durability)


func _adjusted_boss_hp(hp: int) -> int:
    return roundi(_boss_tune.active("boss_hp", hp)) if _boss_tune != null else hp


func _build_boss_tuning() -> void:
    var layer := CanvasLayer.new()
    layer.name = "BossTuningLayer"
    layer.layer = 95
    # 戦闘を止めてもタッチが届くよう、SubViewport の外の同じ大きさの画面に置く。
    var screen := get_tree().current_scene
    if screen != null and screen.is_ancestor_of(self):
        screen.add_child(layer)
    else:
        add_child(layer)
    # 重機は左端に視野・上下の2列を使う。
    var left := 250.0 if BossTuning.Areas.scene_of(self) == BossTuning.MEGA else 14.0
    _boss_button = BossPanel.make_button(layer, "BossTuningButton", left, 276.0)
    _boss_panel = BossPanel.new()
    _boss_panel.name = "BossTuningPanel"
    _boss_panel.tuning = _boss_tune
    _boss_panel.groups = _boss_tune.groups
    _boss_panel.heading = _boss_tune.heading()
    _boss_panel.opener = _boss_button
    _boss_panel.battle = self
    _boss_panel.restart_requested.connect(_restart_tuned_battle)
    layer.add_child(_boss_panel)


func _release_tuning_input() -> void:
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
    keyboard_guard_held = false
    if guard_active:
        _set_guard(false)
    queued_tap = false
    queued_step_flick = Vector2.ZERO


func _open_boss_tuning(event: InputEvent) -> bool:
    if not is_instance_valid(_boss_button) or not _boss_button.is_visible_in_tree() or get_tree().paused:
        return false
    var touch: bool = event is InputEventScreenTouch and event.pressed
    var click: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
        and event.pressed and not OS.has_feature("mobile"))
    if not (touch or click) or not _boss_button.get_global_rect().has_point(event.position):
        return false
    get_viewport().set_input_as_handled()
    _release_tuning_input()
    _boss_panel.last_fight = "今回 %d:%02d　被弾 %d回　再戦で変更を反映" % [
        floori(elapsed / 60.0), int(elapsed) % 60, _boss_hits]
    _boss_panel.open()
    return true


func _restart_tuned_battle() -> void:
    # 途中の飛び道具、掴み、部位破壊、段階遷移を持ち越さない。
    if _returning_to_nexus:
        return
    _returning_to_nexus = true
    _reload_tuned_battle.call_deferred()


func _reload_tuned_battle() -> void:
    if get_tree().reload_current_scene() != OK:
        _returning_to_nexus = false
        _boss_panel.last_fight = "再戦できませんでした。出撃ゲートから再出撃してください。"
        _boss_panel.open()


func _ready() -> void:
    _previous_combat_input_accumulation = Input.use_accumulated_input
    Input.use_accumulated_input = false
    set_meta("sera_graphics_outline_category", "character")
    # Training uses the shared RGB12 ID algorithm with its OWN numerical
    # 1px mesh-contact preset. Bittaran sets its own flag before super._ready
    # and must keep its existing 0/3/1px profile instead.
    if not bool(get_meta("sera_bittaran_id_outline", false)):
        set_meta("sera_training_id_outline", true)
    # ViewEdges may be used by NEXUS and BASE as well. Only the combat root
    # enables the mesh-derived, depth-tested visible convex-corner pass.
    set_meta("sera_combat_convex_ink", true)
    _motion_blur_option_enabled = GraphicsSettings.get_enabled("motion_blur")
    battle_lighting = GraphicsSettings.get_enabled("battle_lighting")
    DisplayProfile.apply(get_window())
    FrameRateSettings.apply("combat")
    # Enable interpolation only in training. Animated joints and menus must
    # retain render-frequency evaluation; opt-in physics-driven actors below.
    _previous_physics_interpolation = get_tree().physics_interpolation
    get_tree().physics_interpolation = true
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    # Android Back must not close the app here.
    _previous_quit_on_go_back = get_tree().quit_on_go_back
    get_tree().quit_on_go_back = false
    # 画面の端から始めたフリックも、端末の「戻る」ではなく、戦闘の操作にする。
    var back_guard := get_node_or_null("/root/SeraAndroidBackGuard")
    if back_guard != null:
        back_guard.call("hold_edges", self)
    _load_handedness_preference()
    training_settings = TrainingDefaults.load_defaults()
    target_move_enabled = bool(training_settings.get("move_enabled", true))
    _build_world()
    _build_character()
    if battle_stage != null:
        battle_stage.follow = player
    _update_equipped_collision_height()
    _load_part_stats()
    _build_target()
    _build_enemy_shooter()
    _build_camera()
    _build_lock_line_visuals()
    _build_overlay()
    if _boss_tune != null:
        _build_boss_tuning.call_deferred()
    _build_hit_effects()
    _build_motion_blur()
    _update_target_marker_projection()  # Initial position before the first rendered frame.

func _exit_tree() -> void:
    if _boss_tune != null:
        _boss_tune.restore()
    Input.use_accumulated_input = _previous_combat_input_accumulation
    get_tree().quit_on_go_back = _previous_quit_on_go_back
    get_tree().physics_interpolation = _previous_physics_interpolation

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        _on_system_back()

## 端末の「戻る」。端のフリックで意図せず入るので、戦闘中は帰らない。帰るのは画面の「< NEXUS」。
func _on_system_back() -> void:
    if is_instance_valid(_boss_panel) and _boss_panel.visible:
        _boss_panel.close()

func _request_return_to_nexus() -> void:
    if _returning_to_nexus:
        return
    _returning_to_nexus = true
    call_deferred("_change_to_nexus")

func _change_to_nexus() -> void:
    var root := get_tree().root
    if root.get_node_or_null("NexusEntryTransition") != null:
        _returning_to_nexus = false
        return
    # Use the existing NEXUS entry-cover contract for budgeted startup,
    # input blocking and BGM handoff, with a black combat-return cover.
    var transition := CombatReturnTransition.new()
    transition.name = "NexusEntryTransition"
    root.add_child(transition)
    transition.run(self, NEXUS_SCENE)

func _load_handedness_preference() -> void:
    var settings := ConfigFile.new()
    if settings.load(HANDEDNESS_SETTINGS_FILE) == OK:
        left_handed = bool(settings.get_value("controls", "left_handed", false))
        auto_lock_enabled = bool(settings.get_value(
            "controls", "auto_lock_enabled", true))
    manual_part_lock_active = not auto_lock_enabled

func _toggle_handedness() -> void:
    left_handed = not left_handed
    if rig != null:
        rig.call("set_run_left_handed", left_handed)
    _refresh_handedness_button()
    _layout_lock_control_buttons()
    var settings := ConfigFile.new()
    settings.load(HANDEDNESS_SETTINGS_FILE)
    settings.set_value("controls", "left_handed", left_handed)
    var save_result: Error = settings.save(HANDEDNESS_SETTINGS_FILE)
    if save_result != OK:
        push_warning("Could not save SERA handedness setting: %d" % save_result)

func _refresh_handedness_button() -> void:
    if handedness_button != null:
        handedness_button.text = "HAND: LEFT" if left_handed else "HAND: RIGHT"

func _load_part_stats() -> void:
    var chosen: Dictionary = {}
    for slot in ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]:
        chosen[slot] = str(rig.call("get_equipment_selection", slot))
    part_stats = PART_STATS.build(chosen)
    if _boss_tune != null:
        _boss_tune.apply_player(part_stats)
    rig.call("set_heavy_slide_run_enabled", str(part_stats.get("run_motion", "run")) == "slide")
    rig.call("set_melee_attack_speed_scale", float(part_stats.get("attack_motion_speed_mult", 1.0)))
    player_hp = float(part_stats.get("max_hp", 800.0))
    SURFACE_WEAR.apply_player(rig, player_hp, float(part_stats.get("max_hp", 800.0)))
    rig.call("set_equipment_motion_scales", float(part_stats.get("damage_time_mult", 1.0)),
        float(part_stats.get("guard_speed_mult", 1.0)),
        float(part_stats.get("guard_transition", 0.095)),
        str(part_stats.get("guard_reaction", "medium")))

func _enter_energy_exhaustion() -> void:
    if energy_exhausted:
        return
    energy_exhausted = true

## フリックの回避1回に使うEN。
func _step_energy_cost() -> float:
    var base := BittaranTuning.step_en if _bittaran_tuned() else 15.0
    if _boss_tune != null:
        base *= _boss_tune.step_cost
    return base * float(part_stats.get("energy_cost_mult", 1.0)) / maxf(0.01, float(part_stats.get("movement_en_efficiency", 1.0)))

## 回避1回分のENを割った瞬間を「EN切れ」として、機体に波を1回通す。また回避できるまで戻ったら、次に備える。
## (BOOSTを廃止してからは、ENがちょうど0になることは、ほとんど無い)
func _watch_energy_out() -> void:
    var out: bool = energy_exhausted or energy + 0.0001 < _step_energy_cost()
    if out and not energy_out and rig != null:
        rig.call("start_energy_out_wave")
    energy_out = out

## ENが足りず、フリックの動き(回避、横蹴り、後ろ蹴り、派生)が出なかった時の合図。
func _warn_flick_out_of_energy() -> void:
    _player_se_empty()
    if clean_training_hud != null:
        clean_training_hud.call("flash_en_denied")

func _tick_energy_out_wave(delta: float) -> void:
    if rig != null:
        rig.call("advance_energy_out_wave", delta)

func _spend_energy(amount: float) -> bool:
    # Preserve free actions and the global positive-cost EN lock.
    if amount <= 0.0:
        return true
    var state: Dictionary = RESOURCE_RULES.energy_spend(
        energy, energy_exhausted, amount, 0.0001)
    if not bool(state["allowed"]):
        if bool(state["trigger_exhaustion"]):
            _enter_energy_exhaustion()
        return false
    energy = float(state["remaining"])
    energy_recovery_pause = BittaranTuning.en_pause if _bittaran_tuned() else 0.25
    if bool(state["trigger_exhaustion"]):
        _enter_energy_exhaustion()
    return true


func _tick_resources(delta: float) -> void:
    # Pauses advance before recovery; the frame reaching zero may recover.
    energy_recovery_pause = RESOURCE_RULES.next_recovery_pause(
        energy_recovery_pause, delta)
    shield_recovery_pause = RESOURCE_RULES.next_recovery_pause(
        shield_recovery_pause, delta)
    energy = RESOURCE_RULES.recovered_energy(
        energy, energy_recovery_pause, delta, TEST_EN_MAX,
        float(part_stats.get("en_recovery_per_second", 24.0)) * (BittaranTuning.en_rate / 24.0 if _bittaran_tuned() else 1.0))
    shield = RESOURCE_RULES.recovered_shield(
        shield, shield_recovery_pause, guard_break_remaining, down_remaining,
        delta, TEST_SH_MAX, BittaranTuning.guard_rate * (BittaranTuning.guard_regen if guard_active else 1.0) if _bittaran_tuned() else 16.0)
    if shield_shattered and shield >= BittaranTuning.guard_back:
        shield_shattered = false
        _se.one("guard_up", -8.0)
    if _bittaran_tuned() and BittaranTuning.guard_back > 0.0:
        var held := _has_usable_left_weapon()      # 大剣などの、構えられない武器では出さない
        if held:
            _shield_cracks.advance(self, rig, shield / TEST_SH_MAX, shield_shattered, delta)
        if clean_training_hud != null:
            clean_training_hud.call("set_shield", shield / TEST_SH_MAX if held else -1.0, shield_shattered, BittaranTuning.guard_back / TEST_SH_MAX)
    if RESOURCE_RULES.exhaustion_unlocked(
            energy_exhausted, energy, TEST_EN_MAX, EN_RECOVERY_UNLOCK_RATIO):
        energy_exhausted = false
    _watch_energy_out()
    _refresh_player_hp_bar()
    _refresh_numeric_status_hud()


func _refresh_numeric_status_hud() -> void:
    # 旧パネルが隠れている間は、全部位の一覧などの文字列を組み立てない。
    # 画面に出ているロック部位の帯には、従来と同じタイミングで値を渡す。
    if resources_label != null and resources_label.is_visible_in_tree():
        resources_label.text = NUMERIC_HUD.defense_shield_text(
            float(part_stats.get("defense", 0.16)), shield)
    var show_core := core_label != null and core_label.is_visible_in_tree()
    if show_core or clean_training_hud != null:
        var label_name: String = "BODY"
        var integrity: float = float(target_hp)
        var maximum: float
        if target_parts != null and not locked_target_part_id.is_empty():
            label_name = str(target_parts.call("get_part_name", locked_target_part_id))
            integrity = float(target_parts.call("get_part_integrity", locked_target_part_id))
            maximum = float(target_parts.call("get_part_max_integrity", locked_target_part_id))
        else:
            maximum = float(_target_health_cap())
        if show_core:
            core_label.text = NUMERIC_HUD.target_lock_text(
                label_name, integrity, maximum, stagger_value,
                part_break_remaining, stagger_remaining, target_move_enabled)
        if clean_training_hud != null:
            clean_training_hud.call("set_locked_part", label_name, integrity, maximum)
    if target_parts_label != null and target_parts_label.is_visible_in_tree() and target_parts != null:
        var next_status: String = str(target_parts.call("status_line"))
        if target_parts_label.text != next_status:
            target_parts_label.text = next_status


func _take_test_damage(raw: float) -> void:
    if training_ko_remaining > 0.0 or player_hp <= 0.0:
        return
    var final_damage: float = raw * (
        1.0 - clampf(float(part_stats.get("defense", 0.16)), 0.0, 0.90))
    if _boss_tune != null and final_damage > 0.0:
        _boss_hits += 1
    player_hp = maxf(0.0, player_hp - final_damage)
    SURFACE_WEAR.apply_player(rig, player_hp, float(part_stats.get("max_hp", 800.0)))
    _refresh_player_hp_bar()
    incoming_damage_remaining = 0.75
    if incoming_damage_label != null:
        incoming_damage_label.text = "-%d HP" % ceili(final_damage)
        incoming_damage_label.modulate.a = 1.0
        incoming_damage_label.visible = true
    if player_hp <= 0.0:
        _begin_training_ko()

func _begin_training_ko() -> void:
    # Training-only recovery. Hold the exact final Damageknock keyframe.
    training_ko_remaining = TRAINING_KO_RECOVERY
    _refresh_player_hp_bar()
    if guard_active:
        _set_guard(false)
    if step_active:
        _finish_side_step(false)
    if back_somersault_active:
        _cancel_back_somersault()
    if landing_from_somersault:
        landing_active = false
        landing_elapsed = 0.0
        landing_from_somersault = false
        back_somersault_landing_slide_previous = 0.0
        if rig != null:
            rig.call("finish_jump", false, false)
    if combat_state != CombatState.IDLE:
        _cancel_attack()
    # Complete any ordinary action transitions before locking the KO pose.
    if rig != null:
        rig.call("set_training_ko", true)
    direction_input = Vector2.ZERO
    gesture_active = false
    rig.call("stop_energy_out_wave")
    player.velocity = Vector3.ZERO
    if touch_ui != null:
        touch_ui.call("hide_drag")
    if enemy_shooter != null:
        enemy_shooter.set("can_fire", false)
    if is_instance_valid(enemy_shooter) and enemy_shooter.has_method("clear_live_attacks"):
        enemy_shooter.call("clear_live_attacks")
    elif enemy_attack_pool != null:
        for active_attack in enemy_attack_pool.get_children():
            active_attack.queue_free()

func _tick_training_ko(delta: float) -> void:
    if training_ko_remaining <= 0.0:
        return
    training_ko_remaining = maxf(0.0, training_ko_remaining - delta)
    if training_ko_remaining > 0.0:
        return
    player_hp = float(part_stats.get("max_hp", 800.0))
    SURFACE_WEAR.apply_player(rig, player_hp, float(part_stats.get("max_hp", 800.0)))
    energy = TEST_EN_MAX
    shield = TEST_SH_MAX
    energy_exhausted = false
    energy_recovery_pause = 0.0
    shield_recovery_pause = 0.0
    guard_break_remaining = 0.0
    guard_break_hits = 0
    down_remaining = 0.0
    damage_reaction_active = false
    damage_knockback_elapsed = 0.0
    damage_knockback_direction = Vector3.ZERO
    if rig != null:
        rig.call("set_training_ko", false)
    _refresh_player_hp_bar()
    player.position = Vector3.ZERO
    player.velocity = Vector3.ZERO
    target.position = Vector3(0.0, TARGET_BASE_HEIGHT, -8.0)
    # Teleports never blend from previous physics-frame transforms.
    player.reset_physics_interpolation()
    target.reset_physics_interpolation()
    # Reset the derivative estimator after teleports; otherwise the new
    # separation can be mistaken for a huge physical approach velocity.
    camera_last_separation = -1.0
    camera_filtered_closing_speed = 0.0
    camera_dolly_in_speed = 0.0
    camera_near_dolly_weight = 0.0
    camera_player_render_position = player.global_position
    camera_target_render_position = target.global_position
    camera_focus_follow_xz = _desired_camera_follow_focus_xz()
    # Teleport returns behind SERA: clear the old crossed-side correction.
    player_screen_side = 1
    camera_shoulder_mirror = 1.0
    var respawn_radial: Vector2 = Vector2(
        player.position.x - target.position.x, player.position.z - target.position.z)
    if respawn_radial.length_squared() > 0.000001:
        camera_yaw = atan2(respawn_radial.x, respawn_radial.y) - deg_to_rad(
            CAMERA_COMBAT_SHOULDER_DEGREES)
    target_motion = TARGET_MOTION_SCRIPT.new()
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(0.0, -0.026, -8.0)
    _reset_target_after_respawn()

func _advance_target_motion(delta: float) -> void:
    if target == null or player == null or target_motion == null:
        return
    # The projectile/ARC telegraph snapshots its origin and facing at warning
    # start. Freeze the moving target until launch to keep that cue truthful.
    var warning: bool = enemy_shooter != null and bool(
        enemy_shooter.call("warning_in_progress"))
    var frozen: bool = TARGET_LIFECYCLE.movement_frozen(
        target_move_enabled, warning, target_hp, stagger_remaining,
        part_break_remaining, down_remaining, training_ko_remaining)
    target.position = target_motion.call("advance", delta, target.position,
        player.position, frozen)
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(
            target.position.x, -0.026, target.position.z)

## 吹っ飛びと、シールドが切れた時のノックダウンで、もう攻撃を受けない間か。
## 2026-12-28 本人の指示: 「シールド切れて膝をつくまでの間にダメージを受けたら再度モーション再生し、
## 規定回数になるか膝をつくところまでモーションが再生されたら無敵状態になるようにして」
## 「吹っ飛びはうつ伏せに倒れる動きにして。連続ヒットにならないように」
## 「無敵なし」の決まりの例外は、ここだけ。操作が戻った時に終わる。
func _knockdown_safe() -> bool:
    return damage_reaction_active and (damage_blow in [Blowback.BLOW, Blowback.FALL] or damage_blow == Blowback.KNOCK
        and damage_knockback_elapsed >= Blowback.knee(Blowback.KNOCK))

var stagger_rest_until := 0.0

func _register_test_hit(stagger_amount: float, extension: float) -> void:
    # Weak stagger accumulates on the entire boss, not on separate limbs.
    # Old shared CORE 75 break gauge has been replaced by per-part durability.
    var now: float = float(Time.get_ticks_msec()) / 1000.0
    if _bittaran_tuned():
        now = float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
        # 殴り続けるだけで固まらないように、怯みは一定量ごとに一度だけ。
        if stagger_remaining <= 0.0 and now >= stagger_rest_until:
            stagger_value += stagger_amount
            if stagger_value >= BittaranTuning.stagger:
                stagger_value = 0.0
                stagger_remaining = 0.9
                stagger_rest_until = now + 6.0
        last_hit_time = now
        return
    if stagger_remaining > 0.0:

        if now - last_hit_time <= 0.36:
            stagger_remaining = minf(1.5, stagger_remaining + extension)
    else:
        stagger_value += stagger_amount
        if stagger_value >= (_boss_tune.active("stagger", 50.0) if _boss_tune != null else 50.0):
            stagger_value = 0.0
            stagger_remaining = 0.55
    last_hit_time = now

func _build_world() -> void:
    var world := WorldEnvironment.new()
    world.name = "WorldEnvironment"
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    # Dark navy matched the outline ink too closely; the moderate blue-grey
    # backdrop keeps battle/training silhouettes legible without changing light.
    env.background_color = Color("#70899a")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("bbc9e1")
    env.ambient_light_energy = 0.60
    world.environment = env
    add_child(world)

    var sun := DirectionalLight3D.new()
    sun.name = "KeyLight"
    sun.rotation_degrees = Vector3(-52.0, -24.0, 0.0)
    sun.light_color = Color("e3ecff")
    sun.light_energy = 1.7
    sun.shadow_enabled = false  # v36: remove real-time cast shadows; use circular ground marks instead
    add_child(sun)

    # ボス戦は、地域の床・遠景・空を使う。トレーニングは前のまま。
    battle_stage = _make_battle_stage()
    if battle_stage != null:
        battle_stage.tint(env, sun)
        add_child(battle_stage)
    if not battle_lighting:
        # 共通の平行光を描画から外す。標準材質は一定の環境光で読みやすく保つ。
        sun.visible = false
        env.ambient_light_color = Color("eef1f6")
        env.ambient_light_energy = 1.0

    # The ground is a repeating visual tile, not a physical movement boundary.
    # Snap its origin by one grid interval to avoid visible grid drift.
    floor_stage = Node3D.new()
    floor_stage.name = "ScrollingGround"
    add_child(floor_stage)

    var floor_mesh := BoxMesh.new()
    floor_mesh.size = Vector3(160.0, 0.12, 160.0)
    var floor_mat := StandardMaterial3D.new()
    floor_mat.albedo_color = Color("303233")
    floor_mat.roughness = 1.0
    var floor_instance := MeshInstance3D.new()
    floor_instance.name = "Floor"
    floor_instance.mesh = floor_mesh
    floor_instance.material_override = floor_mat
    floor_instance.position.y = -0.105
    floor_stage.add_child(floor_instance)
    if battle_stage != null:
        # 床の高さを調べる処理のために部品は残し、描くのは地域の床だけにする。
        floor_stage.visible = false
        return
    # Preserve grid markers and ground shadows; only the physical floor tint.
    WorldCelShading.apply_environment_to_geometry(floor_instance, 0.20)

    var grid_mat := StandardMaterial3D.new()
    grid_mat.albedo_color = Color("1f2021")  # v37: higher-contrast dark grid
    grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    # 82本の線を1つの形にまとめ、1回で描く。
    var lines := SurfaceTool.new()
    for n in range(-80, 81, 4):
        _add_floor_line(lines, Vector3(float(n), -0.038, 0.0), Vector3(0.032, 0.009, 160.0))
        _add_floor_line(lines, Vector3(0.0, -0.038, float(n)), Vector3(160.0, 0.009, 0.032))
    var grid := MeshInstance3D.new()
    grid.name = "FloorLines"
    grid.mesh = lines.commit()
    grid.material_override = grid_mat
    floor_stage.add_child(grid)

func _build_motion_blur() -> void:
    # Player-only afterimages. No distant environment blur in v76.
    blur_last_player_position = player.global_position


func _update_motion_blur(delta: float) -> void:
    if rig == null:
        return
    # Actual BOOST input (or STEP) alone emits afterimages. The heavy-leg
    # SLIDE animation reuses Boost_* poses without enabling boost effects.
    var active: bool = (_motion_blur_option_enabled
        and blur_active_this_physics_frame
        and blur_velocity.length_squared() > 0.16)
    # Always tick the temporal pool: no new snapshots while inactive, but
    # previously captured poses continue fading for their remaining lifetime.
    rig.call("update_motion_afterimages", delta, active, blur_step_this_physics_frame)


func _add_floor_line(lines: SurfaceTool, center: Vector3, dimensions: Vector3) -> void:
    var box := BoxMesh.new()
    box.size = dimensions
    lines.append_from(box, 0, Transform3D(Basis.IDENTITY, center))

func _build_character() -> void:
    # 戦闘中は装備を替えない。使わない機体の部品まで組み立てると、隠れたまま
    # 毎コマ動かすことになるので、着けている装備の分だけを組み立てる。
    set_meta("sera_quad_lazy_loadout", true)
    player = CharacterBody3D.new()
    player.name = "Player"
    player.set_meta("sera_player_outline", true)
    player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    player.collision_layer = PLAYER_COLLISION_LAYER
    player.collision_mask = TARGET_COLLISION_LAYER
    # Enemy solid collisions must never be treated as a floor/ramp.
    # The scene has a visual-only floor; grounded Y is resolved separately.
    player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
    player.floor_snap_length = 0.0
    player.safe_margin = 0.01
    add_child(player)
    var player_capsule := CapsuleShape3D.new()
    player_capsule.radius = PLAYER_COLLISION_RADIUS
    player_capsule.height = PLAYER_COLLISION_HEIGHT
    player_collision_shape = CollisionShape3D.new()
    player_collision_shape.name = "PlayerBodyCollision"
    player_collision_shape.shape = player_capsule
    player_collision_shape.position.y = PLAYER_COLLISION_HEIGHT * 0.5
    player.add_child(player_collision_shape)
    rig = SERA_SCRIPT.new()
    rig.set("contact_impact", _contact_impact)
    wr05_fps = 60.0 * int(training_settings.get("wr05_percent", 100)) / 100.0
    rig.set_meta("wr05_fps", wr05_fps)
    rig.name = "SeraRig"
    # Only the playable combat rig (training and inherited boss battles)
    # receives the neck-fit policy. Keep cinematic and exhibit rigs intact.
    rig.set_meta("sera_combat_neck_fit", true)
    # Only parent world motion is interpolated; joints/IK run per render.
    rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    rig.position.y = 0.195  # Compensates for -3 BB units in Wait_motion root track
    _dress_player_rig()
    player.add_child(rig)
    vespa_skid.position.y = SERA_SCRIPT.EQUIPMENT_SCRIPT.TRAINING_VISIBLE_FLOOR_Y
    player.add_child(vespa_skid)
    rig.call("enable_v107_locomotion")
    # Far-side arm and leg tint, playable combat rig only.
    rig.add_child(FAR_SIDE_SCRIPT.new())
    if rig.has_signal("foot_contact"):
        rig.connect("foot_contact", Callable(self, "_on_foot_contact"))
    # v97: anchor the ground marker to the world, not the jumping player's Y.
    _add_round_ground_shadow("PlayerFloorMark", self, Vector3(0.0, -0.026, 0.0))
    player_floor_mark = get_node_or_null("PlayerFloorMark") as Node3D
    if player_floor_mark != null:
        player_floor_mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON

## 機体を場面に入れる直前に呼ぶ。装備を決め打ちにする戦い(works_gate)が中身を足す。
func _dress_player_rig() -> void:
    pass


## 戦う地域の背景。自分の背景を持つ戦い(works_gate)が差し替える。
func _make_battle_stage() -> Node3D:
    return BattleStage.make(self)


func _build_target() -> void:
    var core_size := Vector3(
        TARGET_HALF_SIZE * 2.0, TARGET_HALF_SIZE * 2.0, TARGET_BODY_HALF_DEPTH * 2.0)
    var scaffold := TARGET_SCAFFOLD.create_anchor(
        self, Vector3(0, TARGET_BASE_HEIGHT, -8.0), core_size, TARGET_COLLISION_LAYER)
    target = scaffold.target
    target_mesh = scaffold.marker
    target_collider = scaffold.collider
    target_motion = TARGET_MOTION_SCRIPT.new()
    target_material = target_mesh.material_override as StandardMaterial3D

    # Five independent opaque rectangular parts follow the extended body.
    # Keep the camera anchor at the same center even when the length changes.
    target_parts = TARGET_PARTS_SCRIPT.new()
    target_parts.name = "TargetBreakableParts"
    target_mesh.add_child(target_parts)
    # v251: the same moving physical body holds the core, the modeled
    # part solids and hidden limb/body junction guards. Physical collisions
    # never affect the separate per-lock sword hit AABBs.
    target_parts.call("install_movement_colliders", target_collider)
    var target_ink := OUTLINE_SCRIPT.new()
    target_ink.name = "ViewEdges"
    target_mesh.add_child(target_ink)

    target_floor_mark = TARGET_SCAFFOLD.add_floor_mark(self, target)

func _build_enemy_shooter() -> void:
    # Keep all live enemy bullets/areas isolated so debug-mode switches can
    # remove only these attacks, never scene objects or combat effects.
    enemy_attack_pool = Node3D.new()
    enemy_attack_pool.name = "EnemyAttackPool"
    add_child(enemy_attack_pool)
    enemy_shooter = ENEMY_SHOOTER_SCRIPT.new()
    enemy_shooter.name = "EnemyRangedAI"
    enemy_shooter.set("target_node", target)
    enemy_shooter.set("player_node", player)
    enemy_shooter.set("projectile_parent", enemy_attack_pool)
    # Apply the saved starting mode before the AI enters the scene tree.
    enemy_shooter.set("selected_attack", int(training_settings.get("attack_type", 0)))
    enemy_shooter.set("auto_fire_enabled", bool(training_settings.get("auto_fire_enabled", true)))
    enemy_shooter.connect("projectile_hit", Callable(self, "_on_enemy_projectile_hit"))
    add_child(enemy_shooter)

# 本編・体験版で共通の通常ボス用。ビットタランは脚ごと、重機は区間ごとに独自判定。
# "" は本体。空の配列なら本体も含めて受付なし。
var _counter_ids: Array = []
var _counter_contact := false
var _counter_serial := -1

func _counter_candidates() -> Array:
    return []

func _update_counter(serial: int, opening: bool) -> void:
    if serial != _counter_serial:
        _counter_serial = serial
        _counter_contact = false
    _light_counter(opening and not _counter_contact and stagger_remaining <= 0.0
        and part_break_remaining <= 0.0 and player_hp > 0.0 and target_hp > 0)

func _light_counter(value: bool) -> void:
    if not value and _counter_ids.is_empty():
        return
    var eligible := []
    if value:
        for part: String in _counter_candidates():
            if part.is_empty() or target_parts.call("is_targetable", part):
                eligible.append(part)
    if eligible != _counter_ids:
        _counter_ids = eligible
        target_parts.call("show_counter", eligible)


func _on_enemy_projectile_hit(_world_position: Vector3, incoming_direction: Vector3,
        is_bullet: bool, attack_type: int,
        non_staggering: bool = false,
        damage_multiplier: float = 1.0) -> void:
    var old_hp := player_hp
    var old_shield := shield
    _resolve_incoming_impact(incoming_direction, is_bullet, attack_type, non_staggering, damage_multiplier)
    if player_hp < old_hp or shield < old_shield:
        if _counter_serial >= 0:
            _counter_contact = true
            _light_counter(false)
        var point := _world_position
        var chest := player.global_position + Vector3.UP * 1.05
        if point.distance_squared_to(player.global_position) < 0.01 or point.distance_squared_to(chest) > 2.25:
            point = chest - incoming_direction.normalized() * 0.27
        _begin_contact_impact(point, incoming_direction)


func _resolve_incoming_impact(incoming_direction: Vector3, is_bullet: bool,
        attack_type: int, non_staggering: bool, damage_multiplier: float) -> void:
    if training_ko_remaining > 0.0 or _knockdown_safe():
        return
    # The attack subtype is captured when the projectile or area is created.
    # Changing the debug selection cannot change damage on an attack in flight.
    var attack_index: int = clampi(attack_type, 0, ENEMY_ATTACK_HP_DAMAGE.size() - 1)
    # Default 1.0 preserves every previous projectile/area attack.
    # Boss-specific beam power may change without nerfing training shots.
    var power: float = maxf(damage_multiplier, 0.0)
    if _boss_tune != null:
        power *= _boss_tune.power
    var incoming_damage: float = (
        float(ENEMY_ATTACK_HP_DAMAGE[attack_index]) * power)
    if guard_break_remaining > 0.0:
        _se.one("beam_hit" if is_bullet else "damage", -10.0)
        _take_test_damage(incoming_damage)
        if training_ko_remaining > 0.0 or non_staggering:
            # Beam damage should not knock SERA down or interrupt BOOST;
            # other enemy projectiles still use the ordinary hit reaction.
            return
        guard_break_hits += 1
        # 規定回数に届いたら、軽く飛ばされてうつ伏せに倒れる。まだなら、ノックダウンを最初からやり直す
        var blow: String = Blowback.FALL if guard_break_hits >= int(part_stats.get("down_hits", 3)) else Blowback.KNOCK
        _begin_damage_reaction(incoming_direction, blow, true)
        guard_break_remaining = Blowback.seconds(blow)
        return
    if guard_active:
        var cost: float = float(ENEMY_ATTACK_SHIELD_COST[attack_index]) * power * (
            float(part_stats.get("guard_cost_mult", 1.0)) * (BittaranTuning.guard_cost if _bittaran_tuned() else 1.0) /
            maxf(0.2, float(part_stats.get("guard_defense_mult", 1.0))))
        guard_took_hit = true
        shield = maxf(0.0, shield - cost)
        shield_recovery_pause = BittaranTuning.guard_pause if _bittaran_tuned() else 0.45
        _record_sera_save("record_defensive_impact", [true])
        if shield <= 0.0:
            _se.one("shatter", -6.0)
            _set_guard(false)
            if not non_staggering:
                _begin_damage_reaction(incoming_direction, Blowback.KNOCK)
            guard_break_remaining = Blowback.seconds(Blowback.KNOCK)
            guard_break_hits = 0
            shield_shattered = _bittaran_tuned() and BittaranTuning.guard_back > 0.0
            _on_shield_shattered()
            return
        var guard_sound: AudioStreamPlayer = guard_bullet_hit_audio if is_bullet else _shield_block
        if is_instance_valid(guard_sound) and guard_sound.stream != null:
            guard_sound.play()
        if rig != null and bool(rig.get("loading_ok")):
            rig.call("trigger_guard_reaction")
        return
    _record_sera_save("record_defensive_impact", [false])
    _take_test_damage(incoming_damage)
    # Keep the preexisting projectile and area hit sound identities.
    projectile_hit_flash_remaining = PROJECTILE_HIT_FLASH_SECONDS
    if projectile_hit_overlay != null:
        projectile_hit_overlay.visible = true
    var damage_sound: AudioStreamPlayer = player_bullet_hit_audio if is_bullet else player_hit_audio
    if is_instance_valid(damage_sound) and damage_sound.stream != null:
        damage_sound.play()
    if training_ko_remaining <= 0.0 and not non_staggering and not _arms_armor_holds(incoming_damage):
        _begin_damage_reaction(incoming_direction, Blowback.BLOW if incoming_blow else "")

## 盾が割れた時。追撃を持つボスが足す
func _on_shield_shattered() -> void:
    pass

func _begin_damage_reaction(incoming_direction: Vector3, blow: String = "", again: bool = false) -> void:
    # A second projectile can flash the screen but cannot restart an in-progress
    # animation or overwrite its knockback vector (avoids permanent stun).
    if guard_active or (damage_reaction_active and not again) or rig == null or not bool(rig.get("loading_ok")):
        return
    _close_chain()
    if step_active:
        _finish_side_step(false)
    if back_somersault_active:
        _cancel_back_somersault()
    if combat_state != CombatState.IDLE:
        _cancel_attack()
    # Cancel attack hit-stop / frozen sword pose before entering damage state.
    hit_stop_remaining = 0.0
    _contact_impact.cancel_stop()
    rig.call("set_combat_paused", false)

    # Project the incoming bullet velocity onto the ground. This is more
    # accurate than assuming the player is still on the enemy's centerline.
    var horizontal_push: Vector3 = Vector3(incoming_direction.x, 0.0, incoming_direction.z)
    if horizontal_push.length_squared() < 0.000001:
        horizontal_push = player.global_position - target.global_position
        horizontal_push.y = 0.0
    if horizontal_push.length_squared() < 0.000001:
        horizontal_push = player.global_transform.basis.z
        horizontal_push.y = 0.0
    damage_knockback_direction = horizontal_push.normalized()
    damage_knockback_elapsed = 0.0
    if jump_active:
        _enter_jump_fall()
    if landing_active:
        # Real damage interrupts landing recovery. Damageknock has priority.
        landing_active = false
        landing_elapsed = 0.0
        if landing_from_somersault:
            landing_from_somersault = false
            back_somersault_landing_slide_previous = 0.0
            rig.call("finish_jump", false, false)
    damage_blow = blow
    if blow.is_empty():
        rig.call("start_damage")
    else:
        var source: Vector3 = player.global_basis.inverse() * -damage_knockback_direction
        rig.get("blowback").set("view", atan2(camera.global_basis.z.x, camera.global_basis.z.z))
        rig.call("start_blowback", blow, atan2(-source.x, -source.z), _damage_knockback_distance())
    damage_reaction_active = true
    if gesture_active:
        gesture_suppressed_from_damage = true

## 自機が床に叩きつけられた時。土煙と画面の揺れは、出せる戦場が足す
func _player_slammed() -> void:
    pass

func _damage_knockback_seconds() -> float:
    if damage_blow in [Blowback.KNOCK, Blowback.FALL]:
        return Blowback.seconds(damage_blow)
    return (DAMAGE_KNOCKBACK_DURATION if damage_blow.is_empty() else Blowback.seconds(damage_blow)) * float(part_stats.get("damage_time_mult", 1.0))

func _damage_knockback_distance() -> float:
    return (BLOWBACK_DISTANCE if damage_blow == Blowback.BLOW else FALL_DISTANCE if damage_blow == Blowback.FALL else DAMAGE_KNOCKBACK_DISTANCE) * float(part_stats.get("damage_push_mult", 1.0))

func _advance_damage_knockback(delta: float) -> void:
    if not damage_reaction_active or damage_knockback_elapsed >= _damage_knockback_seconds():
        return
    # Quadratic ease-out: maximum displacement on impact, smoothly settles.
    # Step by the difference of cumulative progress so travel is FPS-independent.
    var duration: float = _damage_knockback_seconds()
    var old_progress: float = clampf(damage_knockback_elapsed / duration, 0.0, 1.0)
    damage_knockback_elapsed = minf(duration, damage_knockback_elapsed + delta)
    var new_progress: float = damage_knockback_elapsed / duration
    var old_eased: float = 1.0 - pow(1.0 - old_progress, 2.0)
    var new_eased: float = 1.0 - pow(1.0 - new_progress, 2.0)
    var slam: float = Blowback.slam(damage_blow) * duration / Blowback.seconds(damage_blow) if not damage_blow.is_empty() else INF
    if old_progress * duration < slam and damage_knockback_elapsed >= slam:
        _player_slammed()
        _se.one("slam", -7.0)
    if not damage_blow.is_empty():
        old_eased = Blowback.travelled(damage_blow, old_progress)
        new_eased = Blowback.travelled(damage_blow, new_progress)
    # The same swept collision routine used by steps slides along the cube.
    _move_player_swept(damage_knockback_direction * (_damage_knockback_distance() * (new_eased - old_eased)), true)

func _advance_projectile_hit_overlay(delta: float) -> void:
    if projectile_hit_overlay == null:
        return
    projectile_hit_flash_remaining = COMBAT_TIMERS.remaining_after_delta(
        projectile_hit_flash_remaining, delta)
    HIT_FX_PRESENTATION.present_projectile_hit(
        projectile_hit_overlay, projectile_hit_flash_remaining, PROJECTILE_HIT_FLASH_SECONDS)

func _add_round_ground_shadow(node_name: String, owner: Node3D, local_position: Vector3) -> void:
    # Exactly the same size/color/thickness as v35's target floor circle.
    # The mesh/material are shared to keep the two shadows visually identical.
    if ground_shadow_mesh == null:
        ground_shadow_mesh = CylinderMesh.new()
        ground_shadow_mesh.top_radius = 1.38
        ground_shadow_mesh.bottom_radius = 1.38
        ground_shadow_mesh.height = 0.014
    if ground_shadow_material == null:
        ground_shadow_material = StandardMaterial3D.new()
        ground_shadow_material.albedo_color = Color("202329")  # v37: dark gray for both ground markers
        ground_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    var mark := MeshInstance3D.new()
    mark.name = node_name
    mark.mesh = ground_shadow_mesh
    mark.material_override = ground_shadow_material
    mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mark.position = local_position
    if node_name == "PlayerFloorMark":
        mark.scale = Vector3(0.5, 1.0, 0.5)  # v37: half diameter, unchanged target circle
    owner.add_child(mark)

func _build_camera() -> void:
    camera = Camera3D.new()
    camera.name = "DelayedTargetCamera"
    # Camera itself updates each render and must not be interpolated twice.
    camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    camera_player_render_position = player.global_position
    camera_target_render_position = target.global_position
    camera_focus_follow_xz = _desired_camera_follow_focus_xz()
    camera.keep_aspect = Camera3D.KEEP_HEIGHT
    camera.fov = DisplayProfile.vertical_fov(
        DisplayProfile.battle_fov_for(DisplayProfile.COMBAT_REFERENCE_VERTICAL_FOV),
        get_viewport().get_visible_rect().size)  # Original horizontal framing
    camera.near = 0.08
    camera.far = 200.0
    add_child(camera)
    camera.current = true
    camera_yaw = 0.0
    camera_radius = CAMERA_BASE_RADIUS * CAMERA_DISTANCE_SCALE
    camera_follow_radius = CAMERA_BASE_RADIUS * CAMERA_DISTANCE_SCALE
    camera_fit_radius_floor = 0.0
    camera_combat_hold_remaining = 0.0
    player_screen_side = 1
    camera_shoulder_mirror = 1.0
    _place_camera()
    # Start behind SERA with a mild 12deg shoulder offset. The old
    # silhouette-search could choose a near-90deg sideways first view.
    var start_delta: Vector2 = Vector2(player.position.x - target.position.x,
        player.position.z - target.position.z)
    var start_bearing: float = atan2(start_delta.x, start_delta.y)
    camera_yaw = start_bearing - deg_to_rad(CAMERA_COMBAT_SHOULDER_DEGREES)
    _place_camera()

func _build_overlay() -> void:
    var layer := CanvasLayer.new()
    layer.name = "HUD"
    layer.layer = 2 # Shared visible-mesh ID ink is CanvasLayer 1.
    add_child(layer)
    touch_ui = UI_SCRIPT.new()
    touch_ui.name = "DragGuide"
    touch_ui.theme = LaboTypography.common_theme()
    touch_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(touch_ui)
    touch_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_lock_switch_buttons(layer)
    _layout_lock_control_buttons()
    # Temporary, read-only source indicator for the reported C regression.
    bird_motion_source_label = Label.new()
    bird_motion_source_label.name = "BirdMotionSource"
    bird_motion_source_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bird_motion_source_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bird_motion_source_label.add_theme_font_size_override("font_size", 14)
    bird_motion_source_label.add_theme_color_override("font_color", Color("#dbeef5"))
    bird_motion_source_label.add_theme_color_override("font_outline_color", Color("#101820"))
    bird_motion_source_label.add_theme_constant_override("outline_size", 4)
    layer.add_child(bird_motion_source_label)
    bird_motion_source_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    bird_motion_source_label.offset_left = -140.0
    bird_motion_source_label.offset_right = 140.0
    bird_motion_source_label.offset_top = 5.0
    bird_motion_source_label.offset_bottom = 25.0
    bird_motion_source_label.hide()
    _update_melee_lock_marker()  # Initial state before the first physics frame.

    hud_panel = HUD_LAYOUT.build_panel(layer)
    hud_panel.theme = LaboTypography.common_theme()

    # Hand preference is selected exclusively in NEXUS > SYSTEM.
    if rig != null:
        rig.call("set_run_left_handed", left_handed)

    # NEXUS return is a standalone HUD control, outside the hidden legacy
    # combat panel. Right/top anchors remain correct on other screen widths.
    # Raw touch/mouse _input owns the press on Android and desktop, so the
    # Control must not intercept a second event or trigger a melee tap.
    nexus_button = Button.new()
    nexus_button.name = "ReturnToNexus"
    nexus_button.text = "< NEXUS"
    nexus_button.add_theme_font_override("font", LaboTypography.tracked_display_font())
    nexus_button.flat = true
    nexus_button.focus_mode = Control.FOCUS_NONE
    nexus_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    nexus_button.add_theme_font_size_override("font_size", 18)
    nexus_button.add_theme_color_override(
        "font_color", Color("#dbeef5"))
    nexus_button.add_theme_color_override(
        "font_hover_color", Color("#42feff"))
    nexus_button.add_theme_color_override(
        "font_pressed_color", Color("#42feff"))
    layer.add_child(nexus_button)
    nexus_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    nexus_button.offset_left = -168.0
    nexus_button.offset_right = -12.0
    nexus_button.offset_top = 8.0
    nexus_button.offset_bottom = 48.0
    nexus_button.pressed.connect(_request_return_to_nexus)

    var primary_widgets: Dictionary = HUD_LAYOUT.build_primary_status(
        hud_panel, CombatVitals, TARGET_HP_BAR_WIDTH)
    state_label = primary_widgets["state"]
    hp_label = primary_widgets["target_hp_label"]
    hp_fill = primary_widgets["target_hp_fill"]
    vitals_hud = primary_widgets["vitals"]
    _refresh_player_hp_bar()

    # Keep the floating hit number out of the fixed HUD, so it still follows
    # world-space impact positions as in v54.
    damage_label = Label.new()
    damage_label.name = "DamagePopup"
    damage_label.text = "12"
    damage_label.add_theme_font_override("font", LaboTypography.tracked_data_font())
    damage_label.add_theme_font_size_override("font_size", 36)
    damage_label.add_theme_color_override("font_color", Color("ffd883"))
    damage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    damage_label.visible = false
    layer.add_child(damage_label)
    # Preallocate the tiny fixed history once; no scene/node allocation per
    # hit and no unbounded popup build-up during rapid combo strings.
    for popup_index in range(DAMAGE_POPUP_HISTORY_CAPACITY):
        var history_label: Label = Label.new()
        history_label.name = "DamagePopupHistory%d" % popup_index
        history_label.add_theme_font_override("font", LaboTypography.tracked_data_font())
        history_label.add_theme_font_size_override("font_size", 36)
        history_label.add_theme_color_override("font_color", Color("ffd883"))
        history_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        history_label.visible = false
        layer.add_child(history_label)
        damage_popup_history.append({
            "label": history_label, "world": Vector3.ZERO,
            "remaining": 0.0, "offset": Vector2.ZERO
        })
    # Most recent hit stays on top of its older overlapping numbers.
    layer.move_child(damage_label, layer.get_child_count() - 1)
    _refresh_hp_bar()
    resources_label = Label.new()
    resources_label.position = Vector2(226.0, 103.0)
    resources_label.add_theme_font_override("font", LaboTypography.tracked_data_font())
    resources_label.add_theme_font_size_override("font_size", 12)
    resources_label.add_theme_color_override("font_color", Color("bbd9e5"))
    resources_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud_panel.add_child(resources_label)
    core_label = Label.new()
    core_label.position = Vector2(22.0, 239.0)
    core_label.add_theme_font_override("font", LaboTypography.tracked_display_font())
    core_label.add_theme_font_size_override("font_size", 16)
    core_label.add_theme_color_override("font_color", Color("b5e4f5"))
    core_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(core_label)
    target_parts_label = Label.new()
    target_parts_label.name = "TargetPartsStatus"
    target_parts_label.position = Vector2(22.0, 320.0)
    target_parts_label.add_theme_font_override("font", LaboTypography.equipment_font())
    target_parts_label.add_theme_font_size_override("font_size", 13)
    target_parts_label.add_theme_color_override("font_color", Color("e0b8a8"))
    target_parts_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(target_parts_label)
    # Android-safe debug triggers: touches never reach movement/attack gestures.
    test_hit_button = Button.new()
    test_hit_button.name = "DebugIncomingHit"
    test_hit_button.text = "TEST HIT"
    test_hit_button.position = Vector2(22.0, 268.0)
    test_hit_button.size = Vector2(122.0, 42.0)
    test_hit_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(test_hit_button)
    test_break_button = Button.new()
    test_break_button.name = "DebugGuardBreak"
    test_break_button.text = "TEST BREAK"
    test_break_button.position = Vector2(154.0, 268.0)
    test_break_button.size = Vector2(150.0, 42.0)
    test_break_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(test_break_button)
    move_target_button = Button.new()
    move_target_button.name = "DebugTargetMotion"
    move_target_button.text = "MOVE: ON" if target_move_enabled else "MOVE: OFF"
    move_target_button.position = Vector2(314.0, 268.0)
    move_target_button.size = Vector2(148.0, 42.0)
    move_target_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(move_target_button)
    # Development-only telemetry. Sampling and panel are OFF by default.
    # Both buttons use the existing raw UI hit-test; touches do not fire attacks.
    diagnostic_button = Button.new()
    diagnostic_button.name = "DiagnosticToggle"
    diagnostic_button.text = "DIAG: OFF"
    diagnostic_button.position = Vector2(558.0, 268.0)
    diagnostic_button.size = Vector2(140.0, 42.0)
    diagnostic_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    diagnostic_button.focus_mode = Control.FOCUS_NONE
    layer.add_child(diagnostic_button)
    diagnostic_copy_button = Button.new()
    diagnostic_copy_button.name = "DiagnosticCopy"
    diagnostic_copy_button.text = "COPY LOG"
    diagnostic_copy_button.position = Vector2(558.0, 318.0)
    diagnostic_copy_button.size = Vector2(140.0, 42.0)
    diagnostic_copy_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    diagnostic_copy_button.focus_mode = Control.FOCUS_NONE
    diagnostic_copy_button.visible = false
    layer.add_child(diagnostic_copy_button)
    diagnostic_overlay = DEV_DIAGNOSTICS.new()
    diagnostic_overlay.name = "DiagnosticPanel"
    diagnostic_overlay.position = Vector2(18.0, 385.0)
    diagnostic_overlay.size = Vector2(682.0, 166.0)
    layer.add_child(diagnostic_overlay)
    incoming_damage_label = Label.new()
    incoming_damage_label.name = "PlayerDamagePopup"
    incoming_damage_label.position = Vector2(476.0, 275.0)
    incoming_damage_label.add_theme_font_size_override("font_size", 22)
    incoming_damage_label.add_theme_color_override("font_color", Color("ff9c88"))
    incoming_damage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    incoming_damage_label.visible = false
    layer.add_child(incoming_damage_label)
    _tick_resources(0.0)

    var step_widgets: Dictionary = HUD_LAYOUT.build_step_telemetry(hud_panel)
    step_status_label = step_widgets["status"]
    step_detail_label = step_widgets["detail"]
    _refresh_step_status_ui()

    # A brief, non-interactive hit tint; no HP or shield logic is implied.
    projectile_hit_overlay = ColorRect.new()
    projectile_hit_overlay.name = "ProjectileHitTint"
    projectile_hit_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    projectile_hit_overlay.color = Color(1.0, 0.26, 0.15, 0.0)
    projectile_hit_overlay.visible = false
    layer.add_child(projectile_hit_overlay)
    projectile_hit_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    # v91: Touch-enabled but separate from the game's movement/attack gestures.
    # Compact row immediately below the old HUD; no existing HUD is reshaped.
    enemy_debug_ui = ENEMY_DEBUG_SCRIPT.new()
    enemy_debug_ui.name = "EnemyAttackDebug"
    layer.add_child(enemy_debug_ui)
    enemy_debug_ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    enemy_debug_ui.offset_left = 18.0
    enemy_debug_ui.offset_right = -18.0
    enemy_debug_ui.offset_top = 156.0
    enemy_debug_ui.offset_bottom = 233.0
    enemy_debug_ui.connect("attack_selected", Callable(enemy_shooter, "set_attack_type"))
    enemy_debug_ui.connect("fire_requested", Callable(enemy_shooter, "trigger_attack"))
    enemy_debug_ui.connect("auto_fire_changed", Callable(enemy_shooter, "set_auto_fire"))
    enemy_debug_ui.connect("jump_test_requested", Callable(self, "_debug_jump"))
    enemy_debug_ui.call("apply_initial_defaults",
        int(training_settings.get("attack_type", 0)),
        bool(training_settings.get("auto_fire_enabled", true)))
    # Keep legacy nodes for compatibility. Update their readouts only while visible.
    hud_panel.visible = false
    if vitals_hud != null:
        vitals_hud.set_process(false)  # No legacy meter pulse work.
    # Standalone NEXUS control must remain visible despite the legacy HUD.
    nexus_button.visible = true
    enemy_debug_ui.visible = false
    test_hit_button.visible = false
    test_break_button.visible = false
    move_target_button.visible = false
    diagnostic_button.visible = false
    diagnostic_copy_button.visible = false
    core_label.visible = false
    target_parts_label.visible = false
    clean_training_hud = CLEAN_TRAINING_HUD.new()
    clean_training_hud.name = "CleanTrainingBars"
    clean_training_hud.theme = LaboTypography.common_theme()
    clean_training_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(clean_training_hud)
    clean_training_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    clean_training_hud.offset_top = 0.0
    clean_training_hud.offset_bottom = 180.0
    _refresh_player_hp_bar()
    _refresh_hp_bar()
    _refresh_numeric_status_hud()

    angle_debug_overlay = FACING_ANGLE_DEBUG.new()
    angle_debug_overlay.name = "FacingAngleDiagnostic"
    angle_debug_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(angle_debug_overlay)
    angle_debug_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    angle_debug_overlay.visible = false
    angle_debug_button = Button.new()
    angle_debug_button.name = "FacingAngleToggle"
    angle_debug_button.text = "ANGLE OFF"
    angle_debug_button.add_theme_font_override("font", LaboTypography.tracked_display_font())
    angle_debug_button.flat = true
    angle_debug_button.focus_mode = Control.FOCUS_NONE
    angle_debug_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    angle_debug_button.add_theme_font_size_override("font_size", 15)
    angle_debug_button.add_theme_color_override("font_color", Color("7acfe5"))
    layer.add_child(angle_debug_button)
    angle_debug_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    angle_debug_button.offset_left = -145.0
    angle_debug_button.offset_right = -10.0
    angle_debug_button.offset_top = 52.0
    angle_debug_button.offset_bottom = 82.0
    angle_debug_button.visible = Edition.dev()

## いま指を倒し切った時の走る速さ(m/s)
func run_speed_now() -> float:
    return float(part_stats.get("run_speed", 4.875))

## 指の倒し具合(0〜1)ごとの倍率。最高速は1.2倍にしたが、指を3割倒した時は前と同じ遅さ(毎秒1.22m)のまま。細かい位置合わせのため。
const RUN_GAIN := 1.2
const RUN_NEAR_TILT := 0.3
func _run_tilt(amount: float) -> float:
    return pow(maxf(amount, 0.001), log(RUN_GAIN) / -log(RUN_NEAR_TILT))

func _build_lock_switch_buttons(layer: CanvasLayer) -> void:
    # Three lock controls sit on the lower floor portion of the portrait
    # screen, not on top of SERA's body / the boss's legs as in v285.
    # Their gesture exclusion, styling and hit boxes are unchanged.
    var normal_style := StyleBoxFlat.new()
    normal_style.bg_color = Color(0.055, 0.12, 0.17, 0.82)
    normal_style.border_color = Color(0.28, 0.72, 0.78, 0.88)
    normal_style.set_border_width_all(2)
    normal_style.set_corner_radius_all(10)
    var press_style := normal_style.duplicate() as StyleBoxFlat
    press_style.bg_color = Color(0.13, 0.34, 0.41, 0.95)
    var disabled_style := normal_style.duplicate() as StyleBoxFlat
    disabled_style.bg_color = Color(0.055, 0.12, 0.17, 0.38)
    disabled_style.border_color = Color(0.20, 0.36, 0.42, 0.45)
    for direction in [-1, 1]:
        var button := Button.new()
        button.name = "LockSwitchLeft" if direction < 0 else "LockSwitchRight"
        button.text = "◀" if direction < 0 else "▶"
        button.focus_mode = Control.FOCUS_NONE
        # Android native touch is processed in _input, not Button signals.
        button.mouse_filter = Control.MOUSE_FILTER_IGNORE
        button.add_theme_font_size_override("font_size", 29)
        button.add_theme_color_override("font_color", Color("b9f5ff"))
        button.add_theme_color_override("font_disabled_color", Color("68858c"))
        button.add_theme_stylebox_override("normal", normal_style)
        button.add_theme_stylebox_override("hover", normal_style)
        button.add_theme_stylebox_override("pressed", press_style)
        button.add_theme_stylebox_override("disabled", disabled_style)
        button.anchor_top = LOCK_CONTROLS_VERTICAL_RATIO
        button.anchor_bottom = LOCK_CONTROLS_VERTICAL_RATIO
        button.offset_top = CONTROLLER_BUTTON_TOP_INSET
        button.offset_bottom = CONTROLLER_BUTTON_TOP_INSET + LOCK_SWITCH_BUTTON_SIZE.y
        if direction < 0:
            lock_switch_left_button = button
        else:
            lock_switch_right_button = button
        layer.add_child(button)
    lock_mode_button = Button.new()
    lock_mode_button.name = "LockSite"
    lock_mode_button.focus_mode = Control.FOCUS_NONE
    lock_mode_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lock_mode_button.text = ""
    lock_mode_button.add_theme_font_size_override("font_size", 16)
    lock_mode_button.add_theme_color_override("font_color", Color("f4f9fc"))
    lock_mode_button.add_theme_stylebox_override("normal", normal_style)
    lock_mode_button.add_theme_stylebox_override("hover", normal_style)
    lock_mode_button.add_theme_stylebox_override("pressed", press_style)
    lock_mode_button.anchor_top = LOCK_CONTROLS_VERTICAL_RATIO
    lock_mode_button.anchor_bottom = LOCK_CONTROLS_VERTICAL_RATIO
    lock_mode_button.offset_top = CONTROLLER_BUTTON_TOP_INSET
    lock_mode_button.offset_bottom = CONTROLLER_BUTTON_TOP_INSET + LOCK_MODE_BUTTON_SIZE.y
    layer.add_child(lock_mode_button)
    var icon: Control = preload("res://scripts/lock_site_icon.gd").new()
    icon.name = "LockSiteGlyph"
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lock_mode_button.add_child(icon)
    icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    # The optional dual-ray diagnostic lives outside the three-symbol
    # lock control group; it never overlays the operation arrows. Lines
    # three existing LOCK button hitboxes, size and anchors unchanged.
    lock_lines_button = Button.new()
    lock_lines_button.name = "LockLinesVisibility"
    lock_lines_button.focus_mode = Control.FOCUS_NONE
    lock_lines_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    lock_lines_button.add_theme_font_size_override("font_size", 14)
    lock_lines_button.add_theme_color_override("font_color", Color("b9f5ff"))
    lock_lines_button.add_theme_stylebox_override("normal", normal_style)
    lock_lines_button.add_theme_stylebox_override("hover", normal_style)
    lock_lines_button.add_theme_stylebox_override("pressed", press_style)
    lock_lines_button.anchor_left = 0.80
    lock_lines_button.anchor_right = 0.80
    lock_lines_button.anchor_top = 0.35
    lock_lines_button.anchor_bottom = 0.35
    lock_lines_button.offset_left = -LOCK_LINES_BUTTON_SIZE.x * 0.5
    lock_lines_button.offset_right = LOCK_LINES_BUTTON_SIZE.x * 0.5
    lock_lines_button.offset_top = 0.0
    lock_lines_button.offset_bottom = LOCK_LINES_BUTTON_SIZE.y
    layer.add_child(lock_lines_button)
    _refresh_lock_mode_buttons()
    _refresh_lock_lines_button()
    lock_lines_button.visible = false  # Replaced by the angle-only debug toggle.


# The three-symbol cluster fits inside one half of the 720px HUD.
# Right hand -> LEFT edge, left hand -> RIGHT edge. No fixed screen X.
func _layout_lock_control_buttons() -> void:
    if lock_switch_left_button == null or lock_mode_button == null \
            or lock_switch_right_button == null:
        return
    var base: float = 0.5 if left_handed else 0.0
    var offset: float = LOCK_SWITCH_EDGE_INSET
    for button in [lock_switch_left_button, lock_mode_button, lock_switch_right_button]:
        var width: float = (LOCK_MODE_BUTTON_SIZE.x if button == lock_mode_button
            else LOCK_SWITCH_BUTTON_SIZE.x)
        button.anchor_left = base
        button.anchor_right = base
        button.offset_left = offset
        button.offset_right = offset + width
        offset += width + LOCK_SWITCH_EDGE_INSET


func _refresh_lock_mode_buttons() -> void:
    # NEXUS > SYSTEM is the sole AUTO/MANUAL authority. Do not leave
    # invisible AUTO hit zones that consume touches during combat.
    var manual: bool = not auto_lock_enabled
    if lock_mode_button != null:
        lock_mode_button.text = ""
        lock_mode_button.visible = manual
    if lock_switch_left_button != null:
        lock_switch_left_button.disabled = not manual
        lock_switch_left_button.visible = manual
    if lock_switch_right_button != null:
        lock_switch_right_button.disabled = not manual
        lock_switch_right_button.visible = manual


# Lines are world-space, depth-tested, narrow non-colliding beams;
# this is an optional observation aid and must never change lock decisions.
func _build_lock_line_visuals() -> void:
    lock_line_root = Node3D.new()
    lock_line_root.name = "DualLockRayDebug"
    lock_line_root.visible = lock_lines_visible
    add_child(lock_line_root)
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.albedo_color = Color(0.36, 0.93, 1.0, 0.82)
    material.no_depth_test = false
    material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
    material.render_priority = RENDER_ORDER.DEPTH_TESTED_EMISSIVE
    for side in range(2):
        var cylinder := CylinderMesh.new()
        cylinder.top_radius = LOCK_LINE_BEAM_RADIUS
        cylinder.bottom_radius = LOCK_LINE_BEAM_RADIUS
        cylinder.height = 1.0
        var line := MeshInstance3D.new()
        line.name = "LeftParallelLockRay" if side == 0 else "RightParallelLockRay"
        line.mesh = cylinder
        line.material_override = material
        line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        lock_line_root.add_child(line)
        lock_line_meshes.append(line)


func _refresh_lock_lines_button() -> void:
    if lock_lines_button != null:
        lock_lines_button.text = "LINES ON" if lock_lines_visible else "LINES OFF"


func _toggle_lock_lines() -> void:
    lock_lines_visible = not lock_lines_visible
    _se.one("lock", -16.0, 1.14 if lock_lines_visible else 0.76)
    if lock_line_root != null:
        lock_line_root.visible = lock_lines_visible
    _refresh_lock_lines_button()
    if lock_lines_visible:
        _update_lock_line_visuals()


func _update_lock_line_visuals() -> void:
    if not lock_lines_visible or lock_line_root == null \
            or target_parts == null or player == null or target == null:
        return
    # Interpolated positions match the render camera's own coordinate
    # sampling. Both beams use the very same pair-line geometry as AUTO.
    var endpoints: PackedVector3Array = target_parts.call(
        "get_actor_parallel_lock_segments",
        camera_player_render_position, camera_target_render_position)
    if endpoints.size() != 4:
        return
    for side in range(2):
        var from_point: Vector3 = endpoints[side * 2]
        var to_point: Vector3 = endpoints[side * 2 + 1]
        var segment: Vector3 = to_point - from_point
        var line: MeshInstance3D = lock_line_meshes[side]
        if segment.length_squared() < 0.000001:
            line.visible = false
            continue
        line.visible = true
        line.global_position = (from_point + to_point) * 0.5
        line.global_basis = Basis(Quaternion(Vector3.UP, segment.normalized()))
        line.scale = Vector3(1.0, segment.length(), 1.0)


func _toggle_auto_lock_mode() -> void:
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0
    auto_lock_enabled = not auto_lock_enabled
    _se.one("lock", -15.0, 1.22 if auto_lock_enabled else 0.8)
    manual_part_lock_active = not auto_lock_enabled
    if auto_lock_enabled:
        # MANUAL can intentionally hold BODY; a fresh AUTO acquires immediately.
        auto_lock_initialized = false
    # Only pre-acquisition emptiness needs the legacy MANUAL center fallback.
    # Do not replace an intentionally selected BODY lock on mode toggle.
    if not auto_lock_enabled and locked_target_part_id.is_empty() \
            and not auto_lock_initialized and target_parts != null and camera != null:
        locked_target_part_id = str(target_parts.call(
            "select_camera_front_part", camera, ""))
    _refresh_lock_mode_buttons()
    _update_target_marker_projection()


# 部位への接近は移動の入力だけから読む。回避、被弾、ガードによる移動は含めない。
func _auto_lock_move_direction() -> Vector3:
    if not gesture_active or guard_active or damage_reaction_active or step_active \
            or camera == null or direction_input.length_squared() <= 0.01:
        return Vector3.ZERO
    return _screen_drag_to_ground(direction_input).normalized()


# v305: AUTO selection applies on the SAME physics tick as the dual-ray
# intersection test. No pending candidate, debounce or 0.22s confirmation.
# The caller continues to suppress acquisition throughout attack/combo
# retention; MANUAL keeps its independent selection/part-break behavior.
# Keep the historical function signature for compatibility with tests/tools.
func _acquire_stable_camera_part(delta: float,
        current_broken: bool) -> void:
    if target_parts == null or player == null or target == null:
        return
    # State ownership and zero-delay acquisition remain in main.gd.
    locked_target_part_id = LOCK_MANAGEMENT.select_auto_part(
        target_parts, player.global_position, target.global_position)
    auto_lock_initialized = true
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0

# v305: yaw SERA toward the actual current LOCK target. HEAD and each leg
# use their world-space authored aim/pivot; BODY ("") uses the boss center.
# A broken part retained by an active combo keeps its original aim point.
# Never pitch or roll the collision root toward low/high parts.
func _locked_target_facing_direction() -> Vector3:
    if player == null or target == null:
        return Vector3.ZERO
    return LOCK_MANAGEMENT.target_facing_direction(
        player.global_position, target.global_position, target_parts,
        locked_target_part_id)

func _controller_start_area_contains(pos: Vector2) -> bool:
    # v246: all viewport pixels can start an analog drag; UI hit-tests run first.
    return INPUT_GESTURES.controller_contains(
        pos, get_viewport().get_visible_rect().size)


func _pointer_on_angle_debug_button(pos: Vector2) -> bool:
    return (angle_debug_button != null and angle_debug_button.visible
        and angle_debug_button.get_global_rect().has_point(pos))


func _toggle_angle_debug() -> void:
    if angle_debug_overlay == null:
        return
    angle_debug_overlay.visible = not angle_debug_overlay.visible
    angle_debug_button.text = "ANGLE ON" if angle_debug_overlay.visible else "ANGLE OFF"
    _refresh_angle_debug_overlay()


func _refresh_angle_debug_overlay() -> void:
    if angle_debug_overlay == null or not angle_debug_overlay.visible             or camera == null or target == null or player == null:
        return
    var aim: Vector3 = _current_lock_aim_world()
    if camera.is_position_behind(aim):
        return
    if not touch_lock_origin_initialized:
        return
    # Diagnostics now originate at the last actual finger-down point.
    # Cyan is the current touch-to-target line; amber is the captured
    # flick axis while held, so camera drift is immediately observable.
    angle_debug_overlay.call("set_geometry", pointer_origin,
        camera.unproject_position(aim),
        _touch_to_lock_forward(pointer_origin), gesture_screen_forward,
        gesture_active)


func _pointer_on_lock_lines_button(pos: Vector2) -> bool:
    return (lock_lines_button != null and lock_lines_button.visible
        and lock_lines_button.get_global_rect().has_point(pos))


func _pointer_on_lock_mode_button(pos: Vector2) -> bool:
    return (lock_mode_button != null and lock_mode_button.visible
        and lock_mode_button.get_global_rect().has_point(pos))


func _lock_switch_direction_at(pos: Vector2) -> int:
    if (lock_switch_left_button != null and lock_switch_left_button.visible
            and lock_switch_left_button.get_global_rect().has_point(pos)):
        return -1
    if (lock_switch_right_button != null and lock_switch_right_button.visible
            and lock_switch_right_button.get_global_rect().has_point(pos)):
        return 1
    return 0


func _switch_lock_screen_direction(direction: int) -> void:
    if (direction == 0 or auto_lock_enabled or target_parts == null
            or camera == null or training_ko_remaining > 0.0
            or _combo_lock_retention_active()):
        return
    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
        return
    # Screen-X candidate ordering and edge wrapping are pure lock policy;
    # attack suppression, MANUAL state and UI remain owned by main.
    var next_id: String = LOCK_MANAGEMENT.manual_screen_neighbor(
        direction, locked_target_part_id, viewport_size, camera,
        target_parts, _target_hit_aabb())
    if next_id.is_empty():
        return
    locked_target_part_id = next_id
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0
    manual_part_lock_active = true
    _update_target_marker_projection()

# One shared aim point for lock marker AND directional controller.
# Use the exact physics-interpolated position sampled for this RENDER frame:
# resampling mid-touch or post-camera produces different projection clocks.
func _current_lock_aim_world() -> Vector3:
    if target == null:
        return Vector3.ZERO
    var aim: Vector3 = camera_target_render_position
    if target_parts != null and not locked_target_part_id.is_empty() \
            and bool(target_parts.call("has_part", locked_target_part_id)):
        aim += target_parts.call("get_part_local_aim", locked_target_part_id)
    return aim


func _update_target_marker_projection() -> void:
    # Same 3D point as combat input. The reticle may be edge-clamped, but
    # the heading is based on the unclamped world projection.
    if camera == null or target == null or touch_ui == null:
        return
    var center_world: Vector3 = _current_lock_aim_world()
    var marker: Dictionary = LOCK_MANAGEMENT.reticle_projection(
        camera, center_world, get_viewport().get_visible_rect().size)
    if not bool(marker["visible"]):
        touch_ui.call("set_target_marker_projection", Vector2.ZERO, false)
        return
    touch_ui.call("set_target_marker_projection",
        marker["position"], true, marker["offscreen"])

func _step_speed_for_player_position(pos: Vector3) -> float:
    # v63: Use the target BOX SURFACE (not its center), as introduced in v62.
    # From 5m down to 2m, smoothly interpolate 10m/s -> 8m/s.
    # Smoothstep has a zero slope at both ends, preventing sudden speed jumps.
    var surface_distance: float = _distance_to_cube_surface(pos)
    var falloff: float = clampf(
        (STEP_FALLOFF_START_SURFACE_DISTANCE - surface_distance)
        / (STEP_FALLOFF_START_SURFACE_DISTANCE - STEP_CLOSE_SURFACE_DISTANCE),
        0.0, 1.0)
    var eased: float = falloff * falloff * (3.0 - 2.0 * falloff)
    return lerpf(STEP_SPEED, STEP_CLOSE_SPEED, eased) * float(part_stats.get("step_speed_mult", 1.0))

func _refresh_step_status_ui() -> void:
    if step_status_label == null or step_detail_label == null:
        return
    if not step_status_label.is_visible_in_tree():
        return
    step_status_label.text = NUMERIC_HUD.step_speed_text(
        step_speed_current, step_active, STEP_SPEED,
        float(part_stats.get("step_speed_mult", 1.0)))
    step_detail_label.text = NUMERIC_HUD.step_detail_text(
        back_somersault_active, landing_from_somersault, step_active,
        side_kick_active, side_kick_side, step_arc_length,
        kick_debug_remaining, kick_debug_text, step_has_last,
        step_traveled_distance, step_last_elapsed)


# Record why an intended combo flick did or did not become a kick.
# Visible for two seconds in the existing debug HUD; no new UI widgets.
func _record_kick_debug(message: String) -> void:
    kick_debug_text = "KICK: " + message
    kick_debug_remaining = 2.0
    _refresh_step_status_ui()


func _pointer_on_training_test_button(pos: Vector2) -> bool:
    if test_hit_button == null or test_break_button == null:
        return false
    return ((test_hit_button.visible and test_hit_button.get_global_rect().has_point(pos))
        or (test_break_button.visible and test_break_button.get_global_rect().has_point(pos))
        or (move_target_button != null and move_target_button.visible
            and move_target_button.get_global_rect().has_point(pos))
        or (diagnostic_button != null and diagnostic_button.visible
            and diagnostic_button.get_global_rect().has_point(pos))
        or (diagnostic_copy_button != null and diagnostic_copy_button.visible
            and diagnostic_copy_button.get_global_rect().has_point(pos)))

func _press_training_test_button(pos: Vector2) -> void:
    if diagnostic_button != null and diagnostic_button.get_global_rect().has_point(pos):
        _toggle_diagnostics()
        return
    if (diagnostic_copy_button != null and diagnostic_copy_button.visible
            and diagnostic_copy_button.get_global_rect().has_point(pos)):
        _copy_diagnostics()
        return
    if move_target_button != null and move_target_button.get_global_rect().has_point(pos):
        target_move_enabled = not target_move_enabled
        move_target_button.text = "MOVE: ON" if target_move_enabled else "MOVE: OFF"
        return
    if training_ko_remaining > 0.0:
        return
    if test_break_button != null and test_break_button.get_global_rect().has_point(pos):
        if not guard_active:
            _set_guard(true)
        if guard_active:
            shield = 1.0
    var incoming: Vector3 = player.global_position - target.global_position
    if incoming.length_squared() < 0.000001:
        incoming = Vector3.FORWARD
    _on_enemy_projectile_hit(player.global_position, incoming.normalized(), true, 0)

# Opt-in only. No trace sampling or clipboard work during regular play.
func _toggle_diagnostics() -> void:
    diagnostic_enabled = not diagnostic_enabled
    diagnostic_sample_elapsed = 0.0
    if diagnostic_overlay != null:
        diagnostic_overlay.call("set_collecting", diagnostic_enabled)
    if diagnostic_copy_button != null:
        diagnostic_copy_button.visible = diagnostic_enabled
    if diagnostic_button != null:
        diagnostic_button.text = "DIAG: ON" if diagnostic_enabled else "DIAG: OFF"

func _copy_diagnostics() -> void:
    if diagnostic_enabled and diagnostic_overlay != null:
        diagnostic_overlay.call("copy_trace")

func _sample_diagnostics(delta: float) -> void:
    if not diagnostic_enabled or diagnostic_overlay == null:
        return
    diagnostic_sample_elapsed += maxf(delta, 0.0)
    if diagnostic_sample_elapsed < 0.12:
        return
    diagnostic_sample_elapsed = 0.0
    var desired_focus: Vector2 = _desired_camera_follow_focus_xz()
    var camera_lag: float = camera_focus_follow_xz.distance_to(desired_focus)
    diagnostic_overlay.call("record_sample", {
        "fps": Engine.get_frames_per_second(),
        "clip": str(rig.get("current_clip")) if rig != null else "NONE",
        "combat": str(combat_state),
        "lock": "BODY" if locked_target_part_id.is_empty() else locked_target_part_id,
        "camera_yaw": camera_yaw,
        "camera_radius": camera_radius,
        "camera_lag": camera_lag,
        "step": step_traveled_distance,
        "drag_x": direction_input.x,
        "drag_y": direction_input.y,
        "boost": false, # Legacy diagnostic field; free-movement BOOST removed.
        "energy": energy,
    })

func _pointer_on_nexus_button(pos: Vector2) -> bool:
    return (nexus_button != null and nexus_button.visible
        and nexus_button.get_global_rect().has_point(pos))

func _pointer_on_step_hud(pos: Vector2) -> bool:
    # v246: Reserve actual interactive UI buttons, not read-only HUD panels.
    # This preserves GUI control without unnecessarily restricting gestures.
    if (handedness_button != null and handedness_button.visible
            and handedness_button.get_global_rect().has_point(pos)):
        return true
    if enemy_debug_ui != null and enemy_debug_ui.visible:
        for gui_node in enemy_debug_ui.find_children("*", "Button", true, false):
            var gui_button := gui_node as Button
            if (gui_button != null and gui_button.is_visible_in_tree()
                    and gui_button.get_global_rect().has_point(pos)):
                return true
    return false

# The body remains on the original XZ plane; lift the visual model to keep
# enlarged soles on that plane, and extend only the capsule's upper envelope.
# Do not touch velocity, the movement controller, or collision radius.
func _update_equipped_collision_height() -> void:
    if rig == null or player_collision_shape == null:
        return
    var lift: float = maxf(0.0, float(rig.call("get_grounding_height_offset")))
    if absf(lift - collision_height_extension) < 0.001:
        return
    collision_height_extension = lift
    var capsule: CapsuleShape3D = player_collision_shape.shape as CapsuleShape3D
    if capsule == null:
        return
    capsule.height = PLAYER_COLLISION_HEIGHT + collision_height_extension
    player_collision_shape.position.y = capsule.height * 0.5

## プレイヤー。成立した動作と実際の接触で鳴らす。
func _player_se_changed(key: StringName, value: Variant, initial: Variant = false) -> bool:
    if _player_prev.get(key, initial) == value:
        return false
    _player_prev[key] = value
    return true


func _player_se_begins(key: StringName, active: bool) -> bool:
    return _player_se_changed(key, active) and active


func _player_se_tick(delta: float) -> void:
    if training_ko_remaining > 0.0:
        _se.looping("run", false, -24.0, 1.0, delta)
        if _player_se_changed(&"ko", true):
            _se.one("ko", -5.0)
        return
    _player_prev[&"ko"] = false
    var speed := Vector2(player.velocity.x, player.velocity.z).length()
    var idle := combat_state == CombatState.IDLE and not (step_active or jump_active
        or landing_active or damage_reaction_active or guard_active or back_somersault_active)
    var moving := idle and speed > 0.05
    var motor := moving or step_active or jump_active or back_somersault_active or combat_state != CombatState.IDLE
    var pitch := clampf(0.82 + 0.1 * speed, 0.82, 1.32) if idle else (1.31 if step_active else 1.08)
    _se.looping("run", motor and not damage_reaction_active, -24.0 if moving else -28.0, pitch, delta)
    if _player_se_changed(&"move", moving):
        if moving:
            _se.one("engage", -16.0)
        elif idle:
            _se.one("brake", -16.0)
    if _player_se_changed(&"step", step_active) and not step_active and not damage_reaction_active:
        _se.one("brake", -14.0, 1.1)
    if _player_se_begins(&"second_kick", side_kick_active and side_kick_travel_anchor_set):
        _se.one("kick", -9.0, 1.14)
    if _player_se_begins(&"exit", side_kick_linear_active):
        _se.one("dash", -14.0, 1.12)
    if _player_se_begins(&"back", back_somersault_active):
        _se.one("kick", -9.0, 0.86)
    if _player_se_begins(&"flip", back_somersault_launched):
        _se.one("flip", -10.0)
    if _player_se_begins(&"jump", jump_active):
        _se.one("jump")
    # 攻撃中の着地は着地専用モーションを経由しない。
    var grounded := player.position.y <= 0.0001
    var touched := _player_se_changed(&"ground", grounded, true) and grounded
    if _player_se_begins(&"landing", landing_active) or (touched and not damage_reaction_active and not back_somersault_active):
        _se.one("land", -9.0, 0.9 if landing_from_somersault else 1.0)
    if _player_se_changed(&"guard", guard_active) and guard_break_remaining <= 0.0:
        _se.one("guard_up" if guard_active else "guard_down", -12.0)
    if _player_se_changed(&"hurt", damage_reaction_active):
        _se.one("flinch" if damage_reaction_active else "rise", -14.0)
    if _player_se_changed(&"empty", energy_out):
        if energy_out:
            _player_se_empty()
        else:
            _se.one("recover", -16.0)
    if _player_se_changed(&"lock", locked_target_part_id, "") and target_hp > 0:
        _se.one("lock", -19.0, 0.86 if locked_target_part_id.is_empty() else 1.0)
    # 追尾なしで次の段へ移る時も、段番号で判別。3段目は剣の軌跡に合わせて遅らせる。
    if _player_se_changed(&"state", combat_state, CombatState.IDLE):
        match combat_state:
            CombatState.MELEE_APPROACH, CombatState.STRIKE_TRACK:
                _se.one("draw", -13.0)
            CombatState.DASH, CombatState.BASH_TRACK, CombatState.BACK_KICK_TRACK:
                _se.one("engage", -12.0, 1.16)
            CombatState.BASH:
                _se.one("bash", -9.0)
    var stage := strike_index if combat_state == CombatState.STRIKE else -1
    if _player_se_changed(&"strike", stage, -1):
        _player_prev[&"swung"] = false
    if stage >= 0 and not bool(_player_prev.get(&"swung", false)):
        # 武装やベスパの連撃には4段目以降もある。
        var cue := mini(stage, STRIKE_TRAIL_OFFSETS.size() - 1)
        # WR05 のみ、刀身ノズルが点火する絶対フレームで鳴らす。命中音は接触側のまま。
        var jets := stage < HeavySword.HIT.size() and str(rig.call("get_equipment_selection", "weapon_r")) == HandSlots.GREATSWORD
        var ready_to_play := _heavy_frame() >= float(HeavySword.HIT[stage]) - 8.0 if jets else float(rig.call("get_clip_time")) >= float(STRIKE_TRAIL_OFFSETS[cue])
        if ready_to_play:
            _se.one(("heavy%d" % (stage + 1)) if jets else ("swing%d" % (cue + 1)), -9.0)
            _player_prev[&"swung"] = true


func _player_se_empty() -> void:
    var now := Time.get_ticks_msec()
    if now - int(_player_prev.get(&"warn_ms", -200)) >= 200:
        _se.one("empty", -12.0)
        _player_prev[&"warn_ms"] = now


func _on_foot_contact(side: String) -> void:
    if footstep_audio == null or footstep_audio.stream == null:
        return
    if player == null or player.position.y > 0.05:
        return
    if not _se.active:
        return
    if side == "R":
        _right_step.play()
        return
    # A small pitch alternation keeps repeated mechanical contacts readable.
    footstep_audio.pitch_scale = 0.96 if side == "L" else 1.03
    footstep_audio.play()

# v480: user's metallic impact used ONLY at actual visual sole contacts.
# Raw Ogg loading also works on Android when GitSync precedes Godot import.
const PLAYER_FOOTSTEP_SFX_PATH: String = "res://assets/sera_player_footstep_v480.ogg"

func _load_player_footstep_stream() -> AudioStream:
    var sound: AudioStreamOggVorbis = null
    if ResourceLoader.exists(PLAYER_FOOTSTEP_SFX_PATH):
        sound = ResourceLoader.load(PLAYER_FOOTSTEP_SFX_PATH) as AudioStreamOggVorbis
    if sound == null and FileAccess.file_exists(PLAYER_FOOTSTEP_SFX_PATH):
        var raw: PackedByteArray = FileAccess.get_file_as_bytes(
            PLAYER_FOOTSTEP_SFX_PATH)
        if not raw.is_empty():
            sound = AudioStreamOggVorbis.load_from_buffer(raw)
    if sound == null:
        var user_path: String = "user://" + PLAYER_FOOTSTEP_SFX_PATH.get_file()
        if FileAccess.file_exists(user_path):
            sound = AudioStreamOggVorbis.load_from_file(user_path)
    if sound != null:
        sound.loop = false
        return sound
    push_warning("SERA_FOOTSTEP_SFX_MISSING: " + PLAYER_FOOTSTEP_SFX_PATH)
    return _make_mechanical_footstep()


func _make_mechanical_footstep() -> AudioStreamWAV:
    # Original short metallic sole impact; 16-bit PCM generated once at startup.
    # No copyrighted sound sample and no continuous CPU audio synthesizer.
    var rate: int = 22050
    var frame_count: int = 3087  # 0.14 s
    var samples := PackedByteArray()
    samples.resize(frame_count * 2)
    var seed: int = 93157
    for i in range(frame_count):
        var t: float = float(i) / float(rate)
        seed = (seed * 1664525 + 1013904223) & 0x7fffffff
        var noise: float = (float(seed % 65536) / 32768.0) - 1.0
        var low: float = sin(TAU * (78.0 * t + 36.0 * t * t)) * exp(-t * 36.0)
        var shell: float = sin(TAU * (440.0 * t + 105.0 * t * t)) * exp(-t * 64.0)
        var edge: float = noise * exp(-t * 110.0)
        var signal_level: float = clampf(low * 0.62 + shell * 0.19 + edge * 0.10, -0.96, 0.96)
        samples.encode_s16(i * 2, roundi(signal_level * 32767.0))
    var sound := AudioStreamWAV.new()
    sound.mix_rate = rate
    sound.format = AudioStreamWAV.FORMAT_16_BITS
    sound.stereo = false
    sound.data = samples
    return sound

func _build_hit_effects() -> void:
    # One persistent audio owner for 01 sustain and 13-1 launch. Gameplay
    # and rig FX are the source of truth for activation, not animation tags.
    thruster_audio = THRUSTER_AUDIO.new()
    thruster_audio.name = "SeraThrusterAudio"
    add_child(thruster_audio)
    footstep_audio = AudioStreamPlayer.new()
    footstep_audio.name = "GroundFootContact"
    footstep_audio.stream = _load_player_footstep_stream()
    footstep_audio.volume_db = -8.0
    footstep_audio.max_polyphony = 3
    add_child(footstep_audio)
    # v95: All three confirmed combo hits use the same decoded user-provided sound.
    # Separate AudioStreamPlayers preserve overlapping impact tails.
    hit_audio = AudioStreamPlayer.new()
    hit_audio.name = "SwordHitSound"
    hit_audio.stream = load("res://assets/sera_melee_hit_all.wav")
    hit_audio.volume_db = -5.0
    hit_audio.max_polyphony = 4
    add_child(hit_audio)

    melee_finisher_audio = AudioStreamPlayer.new()
    melee_finisher_audio.name = "MeleeFinisherHitSound"
    melee_finisher_audio.stream = load("res://assets/sera_melee_hit_all.wav")
    melee_finisher_audio.volume_db = -5.0
    melee_finisher_audio.max_polyphony = 3
    add_child(melee_finisher_audio)

    player_bullet_hit_audio = AudioStreamPlayer.new()
    player_bullet_hit_audio.name = "PlayerBulletHitSound"
    player_bullet_hit_audio.stream = load("res://assets/sera_player_bullet_hit_v96.wav")
    player_bullet_hit_audio.volume_db = -5.0
    player_bullet_hit_audio.max_polyphony = 3
    add_child(player_bullet_hit_audio)

    guard_bullet_hit_audio = AudioStreamPlayer.new()
    guard_bullet_hit_audio.name = "GuardBulletHitSound"
    guard_bullet_hit_audio.stream = load("res://assets/sera_bullet_hit_short.wav")
    guard_bullet_hit_audio.volume_db = -5.0
    guard_bullet_hit_audio.max_polyphony = 3
    add_child(guard_bullet_hit_audio)

    # Areas are not bullets: preserve v93's metal contact sound for them.
    player_hit_audio = AudioStreamPlayer.new()
    player_hit_audio.name = "PlayerDamageSound"
    player_hit_audio.stream = load("res://assets/metal_damage_hit.wav")
    player_hit_audio.volume_db = -5.0
    player_hit_audio.max_polyphony = 3
    add_child(player_hit_audio)
    add_child(_se)
    _se.active = not _se.include_boss
    _se.bind_clip(footstep_audio, "step_a")
    footstep_audio.volume_db = -14.0
    _right_step = _se.channel("step_b", -14.0)
    _right_step.max_polyphony = 2
    _shield_block = _se.channel("block", -8.0)
    _kick_impact = _se.channel("kick_hit", -7.0)
    _kick_impact.max_polyphony = 2
    _bash_impact = _se.channel("bash_hit", -7.0)
    _se.bind_clip(hit_audio, "cut_hit")
    _se.bind_clip(melee_finisher_audio, "finish_hit")
    _se.bind_clip(player_hit_audio, "damage")
    _se.bind_clip(player_bullet_hit_audio, "beam_hit")
    _se.bind_clip(guard_bullet_hit_audio, "beam_block")
    player_bullet_hit_audio.volume_db = -9.0
    guard_bullet_hit_audio.volume_db = -9.0
    _se.bind_clip(thruster_audio.get("sustained"), "jet")
    _se.bind_clip(thruster_audio.get("acceleration"), "ignite")
    thruster_audio.set("sound_ready", true)

    # No Sprite3D/black-alpha impact tiles: sparks are depth-tested triangles.
    # The separate sword crescent uses an alpha-masked additive mesh shader.
    add_child(_contact_impact)
    add_child(_molten_cuts)
    hit_burst = _new_hit_burst()
    hit_burst.name = "LargeVisibleHitBurst"
    add_child(hit_burst)
    hit_burst.set("view_camera", camera)
    hit_burst.set("target_node", target)

    sword_trail = SWORD_TRAIL_SCRIPT.new()
    sword_trail.name = "CurvedSlashTexture"
    add_child(sword_trail)
    sword_trail.set("view_camera", camera)
    sword_trail.set("target_node", target)
    sword_trail.set("player_node", player)
    sword_trail.set("rig_node", rig)
    sword_trail.call("attach_to_rig", rig)

## 剣の当たりの火花。場面ごとの見た目に替える時だけ、子の場面で上書きする。
func _new_hit_burst() -> Node3D:
    return HIT_BURST_SCRIPT.new()


func _refresh_player_hp_bar() -> void:
    if vitals_hud != null and vitals_hud.is_visible_in_tree():
        NUMERIC_HUD.present_player_vitals(vitals_hud, player_hp,
            float(part_stats.get("max_hp", 800.0)), energy, TEST_EN_MAX,
            energy_exhausted)
    if clean_training_hud != null:
        clean_training_hud.call("set_vitals", player_hp,
            float(part_stats.get("max_hp", 800.0)), energy, TEST_EN_MAX,
            energy_exhausted)


## Overridden by authored bosses; the training target retains its own 500 HP.
func _target_health_cap() -> int:
    return TARGET_MAX_HP


func _refresh_hp_bar() -> void:
    var maximum: int = _target_health_cap()
    if is_instance_valid(target_parts) and target_parts.has_method("set_body_wear"):
        target_parts.call("set_body_wear", target_hp, maximum)
    NUMERIC_HUD.present_target_health(
        hp_label, hp_fill, target_hp, maximum, TARGET_HP_BAR_WIDTH)
    if clean_training_hud != null:
        clean_training_hud.call("set_boss_health", target_hp, maximum)


func _clear_strike_tracking() -> void:
    _molten_cuts.finish_swing()
    strike_did_hit = false
    strike_prev_time = 0.0
    strike_prev_blade = PackedVector3Array()

func _target_hit_aabb() -> AABB:
    # This matches the actual 2m x 2m x 3.4m physical body.
    var extents := Vector3(TARGET_HALF_SIZE, TARGET_HALF_SIZE, TARGET_BODY_HALF_DEPTH)
    return AABB(target.global_position - extents, extents * 2.0)

# Broken and dead-target geometry stays attackable and lockable throughout
# the respawn countdown, including after any combo input window expires.
func _locked_part_hit_volume_available() -> bool:
    return (target_parts != null
        and not locked_target_part_id.is_empty()
        and bool(target_parts.call("has_part", locked_target_part_id))
        and (bool(target_parts.call("is_targetable", locked_target_part_id))
            or _combo_lock_retention_active()))


## 刃の当たりを判定する箱と同じもの。攻撃の狙い補正に渡す。
func _strike_target_box() -> AABB:
    if _locked_part_hit_volume_available():
        return target_parts.call("get_part_aabb", locked_target_part_id)
    return _target_hit_aabb()


func _blade_contact(from_pt: Vector3, to_pt: Vector3) -> Variant:
    # Sword sweeps may hit an exterior head or leg without crossing the cube.
    # v251 movement solids are separate; lock-exclusive hit AABBs stay intact.
    if _locked_part_hit_volume_available():
        var part_box: AABB = target_parts.call("get_part_aabb", locked_target_part_id)
        # v249: Locked part is exclusive; never fall through to the core.
        return part_box.grow(_blade_thickness()).intersects_segment(from_pt, to_pt)
    return _target_hit_aabb().grow(_blade_thickness()).intersects_segment(from_pt, to_pt)

func _blade_thickness() -> float:
    return HAMMER_THICKNESS if _hammer_equipped() else BLADE_THICKNESS

func _check_strike_contact() -> void:
    if combat_state != CombatState.STRIKE or strike_did_hit:
        return
    if hit_stop_remaining > 0.0:
        return
    if vespa_chain:
        _check_punch_contact()
        return
    if _arms_equipped():
        _check_arms_contact()
        return
    var strike_t: float = float(rig.call("get_clip_time"))
    var blade: PackedVector3Array = rig.call("get_blade_world_segment", true)
    if blade.size() != 2:
        return

    # Only evaluate *clipped active* sword motion. In v11 the first sword pose
    # (windup) could bleed into the hit sweep as soon as the window opened.
    # This also works if low FPS skips across the start or end timestamp.
    var contact: Variant = null
    var active_from: float = STRIKE_ACTIVE_FROM if _katana_equipped() else float(STRIKE_ACTIVE_FROM_TIMES[strike_index])
    var active_to: float = STRIKE_ACTIVE_TO if _katana_equipped() else float(STRIKE_ACTIVE_TO_TIMES[strike_index])
    var assist_at: float = STRIKE_ASSIST_AT if _katana_equipped() else float(STRIKE_ASSIST_TIMES[strike_index])
    if _hammer_equipped():
        var hammer_hit := float(Hammer.Poses.HIT[strike_index])
        assist_at = hammer_hit / Hammer.FPS
        active_from = (hammer_hit + HAMMER_ACTIVE[strike_index].x) / Hammer.FPS
        active_to = (hammer_hit + HAMMER_ACTIVE[strike_index].y) / Hammer.FPS
    elif _heavy_equipped() and not _claw_equipped():
        # Approved WR05 markers are absolute. Blade sampling runs on stage-local time.
        var hit_frame: float = float(HeavySword.HIT[strike_index])
        assist_at = HeavySword.Timing.time_for_frame(strike_index,hit_frame,wr05_fps)
        active_from = HeavySword.Timing.time_for_frame(strike_index,hit_frame-3.0,wr05_fps)
        active_to = HeavySword.Timing.time_for_frame(strike_index,
            hit_frame+(7.0 if strike_index==2 else 4.0),wr05_fps)
    var interval_begin: float = maxf(active_from, strike_prev_time)
    var interval_end: float = minf(active_to, strike_t)
    if interval_begin <= interval_end and strike_t >= active_from:
        _cut_window = Vector2(active_from, active_to)
        if strike_prev_blade.size() == 2 and strike_t > strike_prev_time + 0.000001:
            var duration: float = strike_t - strike_prev_time
            var begin_alpha: float = clampf((interval_begin - strike_prev_time) / duration, 0.0, 1.0)
            var end_alpha: float = clampf((interval_end - strike_prev_time) / duration, 0.0, 1.0)
            var begin_base: Vector3 = strike_prev_blade[0].lerp(blade[0], begin_alpha)
            var begin_tip: Vector3 = strike_prev_blade[1].lerp(blade[1], begin_alpha)
            var end_base: Vector3 = strike_prev_blade[0].lerp(blade[0], end_alpha)
            var end_tip: Vector3 = strike_prev_blade[1].lerp(blade[1], end_alpha)
            # Inspect the blade at both active endpoints, plus swept root, tip,
            # and midpoint. The pre-0.130s windup is excluded.
            contact = _blade_contact(begin_base, begin_tip)
            if contact == null:
                contact = _blade_contact(end_base, end_tip)
            if contact == null:
                contact = _blade_contact(begin_base, end_base)
            if contact == null:
                contact = _blade_contact(begin_tip, end_tip)
            if contact == null:
                contact = _blade_contact((begin_base + begin_tip) * 0.5,
                    (end_base + end_tip) * 0.5)
        elif strike_t <= active_to:
            # First available sample is already inside the attack window.
            contact = _blade_contact(blade[0], blade[1])
        if contact != null:
            _register_strike_hit(contact as Vector3)
        elif interval_end >= assist_at and _distance_to_attack_target_surface(player.position) <= MELEE_HIT_ASSIST_BASE_REACH + 0.08 * float(part_stats.get("tracking", 1.0)):
            # Assist checks the locked part rather than another nearby surface.
            var hit_point: Vector3 = Vector3(
                clampf(player.position.x, target.position.x - TARGET_HALF_SIZE, target.position.x + TARGET_HALF_SIZE),
                target.position.y,
                clampf(player.position.z, target.position.z - TARGET_BODY_HALF_DEPTH, target.position.z + TARGET_BODY_HALF_DEPTH)
            )
            if _locked_part_hit_volume_available():
                var part_box: AABB = target_parts.call("get_part_aabb", locked_target_part_id)
                hit_point = Vector3(
                    clampf(player.position.x, part_box.position.x, part_box.end.x),
                    part_box.get_center().y,
                    clampf(player.position.z, part_box.position.z, part_box.end.z))
            _register_strike_hit(hit_point)
    if not strike_did_hit and strike_t <= active_to and not _hammer_equipped():
        _molten_cuts.remember(rig, strike_t, _claw_equipped())
    strike_prev_time = strike_t
    strike_prev_blade = blade

func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float,
        weak_stagger: float, extension: float) -> Dictionary:
    # Equipment may change with a buffered follow-up still in flight.
    var arm_hit := vespa_chain and combat_state == CombatState.STRIKE and _vespa_equipped() and kind == "melee"
    if not arm_hit and not _has_usable_right_weapon():
        return {"applied_damage": 0, "body_damage": 0, "part_damage": 0.0, "broken": false}
    # A-type damage: one confirmed contact reduces common boss HP AND the
    # locked part's independent break gauge. The two powers are independent.
    var hp_before_hit: int = target_hp
    var result: Dictionary = {
        "body_damage": 0, "part_damage": 0.0, "broken": false
    }
    # Enemy predictive shields are disabled; only the part's normal armor
    # defense mitigates the incoming attack. Break power stays independent.
    if target_parts != null:
        if locked_target_part_id in _counter_ids:
            raw_attack = roundi(raw_attack * BittaranTuning.COUNTER_MULTIPLIER)
            raw_break *= BittaranTuning.COUNTER_MULTIPLIER
        if _boss_tune != null:
            raw_attack = roundi(raw_attack * _boss_tune.outgoing)
        result = target_parts.call(
            "apply_part_hit", locked_target_part_id, raw_attack, raw_break)
        if bool(result["broken"]) or int(result["body_damage"]) >= target_hp:
            _light_counter(false)
        # Every strike/Bash/kick hit now animates the struck module too,
        # including a part just destroyed or already broken in this combo.
        target_parts.call("trigger_part_hit_fx",
            locked_target_part_id, HIT_FLASH_SECONDS)
        # A part hit must not flash the central BODY. Conversely, BODY
        # hits have no part ID and only run the core material flash.
        # Use the LOCKED ID even if a broken part is held by a combo:
        # apply_part_hit() may report BODY damage for its broken gauge.
        hit_flash_remaining = (
            HIT_FLASH_SECONDS if locked_target_part_id.is_empty() else 0.0)
        target_hp = maxi(0, target_hp - int(result["body_damage"]))
        # A KO target can still be struck, but stagger no longer accumulates.
        if hp_before_hit > 0:
            _register_test_hit(weak_stagger, extension)
        if bool(result["broken"]):
            # Every break causes a stronger reaction. Two leg breaks satisfy
            # this training boss's explicitly configurable long-down rule.
            part_break_remaining = maxf(part_break_remaining, 1.0)
            stagger_remaining = 0.0
            stagger_value = 0.0
            if str(result["kind"]) == "leg" and int(result["broken_legs"]) >= 2:
                part_break_remaining = maxf(part_break_remaining, 3.5)
            elif str(result["kind"]) == "head" and enemy_shooter != null:
                enemy_shooter.call("set_head_destroyed", true)
            # Keep the broken ID and its hitbox until all linked attacks
            # and 0.65s input windows have finished; reacquire only then.
    # Display the mitigated power of this confirmed hit, not the HP delta.
    # Clamping the boss at 0 HP must never show 0 or a truncated last hit.
    var actual_damage: int = int(result["body_damage"])
    result["applied_damage"] = actual_damage
    _record_sera_save("record_target_hit", [kind, actual_damage,
        hp_before_hit > 0 and target_hp == 0])
    if hp_before_hit > 0 and target_hp == 0:
        target_respawn_remaining = TARGET_RESPAWN_SECONDS
    _refresh_hp_bar()
    return result

func _register_strike_hit(world_hit: Vector3) -> void:
    if strike_did_hit:
        return
    strike_did_hit = true
    var hit_part: String = locked_target_part_id
    var damages: Array = VespaPunch.DAMAGE if vespa_chain else part_stats.get("attack_damage", STRIKE_DAMAGE)
    var strike_damage: int = roundi(float(damages[strike_index]) * float(part_stats.get("attack_mult", 1.0)))
    var breaks: Array = VespaPunch.BREAK_POWER if vespa_chain else part_stats.get("break_damage", [14, 14, 32])
    var staggers: Array = VespaPunch.STAGGER if vespa_chain else part_stats.get("stagger_gain", [10.0, 10.0, 24.0])
    var result: Dictionary = _apply_target_part_damage("melee", strike_damage,
        float(breaks[strike_index]), float(staggers[strike_index]),
        float(part_stats.get("stagger_extend", 0.18)))
    if not vespa_chain and not _hammer_equipped():
        var side := str(["R", "L", "RL"][strike_index]) if _claw_equipped() else ""
        _begin_molten_cut(hit_part, result, _cut_window, side, world_hit)
    _show_target_damage_popup(int(result["applied_damage"]),
        _part_hit_surface(hit_part, world_hit))
    var strike_sound: AudioStreamPlayer = melee_finisher_audio if _is_strike_finisher() else hit_audio
    if is_instance_valid(strike_sound) and strike_sound.stream != null:
        strike_sound.play()
    _spawn_sparks(impact_origin, true)
    if not vespa_chain and not _heavy_equipped() and sword_trail != null:
        sword_trail.call("on_hit", impact_origin)

## Only outgoing, confirmed blade contacts. Lock changes on break must not
## reattach the old mark to the next part or the body.
func _begin_molten_cut(hit_part: String, result: Dictionary, window: Vector2, side: String,
        contact := Vector3.INF) -> void:
    if int(result.get("applied_damage", 0)) <= 0 and float(result.get("part_damage", 0.0)) <= 0.0:
        return
    var weapon := str(rig.call("get_equipment_selection", "weapon_r"))
    if weapon == "NONE" or HandSlots.is_fist(weapon) or side in ["P", "S"]:
        return
    if _arms_equipped():
        var style: String = _arms().style()
        if style in ["FIST", "PILE"] or (style == "BUILT" and weapon not in HandSlots.LONG_BLADE_ARMS.values()):
            return
        if style == "POLE" and weapon in ["PLC", "PLD"]:
            return
        if side not in ["L", "RL"] and not (side == "E" and weapon == "PLE"):
            side = "R"
    var part := str(result.get("part", ""))
    if part.is_empty():
        part = hit_part
    var anchor := target
    var box: AABB
    if not part.is_empty():
        if not is_instance_valid(target_parts) or not target_parts.call("has_part", part):
            return
        box = target_parts.call("get_part_aabb", part)
    else:
        box = _target_hit_aabb()
    if is_instance_valid(target_parts) and target_parts.has_method("cut_anchor"):
        anchor = target_parts.call("cut_anchor", part, target)
    _molten_cuts.begin(rig, anchor, box, player.global_position, window, side,
        weapon in HandSlots.CLAWS, BLADE_THICKNESS, contact)


# Reuse melee1 equipment damage parameters for this single foot impact.
# No sword trail; the STEP collision sweep stays intact.
func _register_side_kick_hit() -> void:
    side_kick_did_hit = true
    var hit_part: String = locked_target_part_id
    var damages: Array = part_stats.get("attack_damage", STRIKE_DAMAGE)
    var breaks: Array = part_stats.get("break_damage", [14, 14, 32])
    var staggers: Array = part_stats.get("stagger_gain", [10.0, 10.0, 24.0])
    var damage: int = roundi(float(part_stats.get("kick_damage", damages[0])) *
        float(part_stats.get("attack_mult", 1.0)))
    var result: Dictionary = _apply_target_part_damage("melee", damage,
        float(breaks[0]), float(staggers[0]),
        float(part_stats.get("stagger_extend", 0.18)))
    var closest: Vector3 = Vector3(
        clampf(player.position.x, target.position.x - TARGET_HALF_SIZE, target.position.x + TARGET_HALF_SIZE),
        target.position.y,
        clampf(player.position.z, target.position.z - TARGET_BODY_HALF_DEPTH, target.position.z + TARGET_BODY_HALF_DEPTH))
    _show_target_damage_popup(int(result["applied_damage"]),
        _part_hit_surface(hit_part, closest))
    _kick_impact.pitch_scale = 0.93 if back_somersault_active else 1.0
    _kick_impact.play()
    _begin_contact_impact(impact_origin, target.global_position - player.global_position)


func _part_hit_surface(id: String, hit: Vector3) -> Vector3:
    if target_parts == null or id.is_empty():
        return _visible_hit_surface(hit)
    # Even on the breaking blow, place sparks on the struck limb, not the core.
    var box: AABB = target_parts.call("get_part_aabb", id)
    var visible: Vector3 = hit.clamp(box.position, box.end)
    var toward_camera: Vector3 = camera.global_position - box.get_center()
    if absf(toward_camera.x) > absf(toward_camera.z):
        visible.x = box.get_center().x + signf(toward_camera.x) * (box.size.x * 0.5 + 0.035)
    else:
        visible.z = box.get_center().z + signf(toward_camera.z) * (box.size.z * 0.5 + 0.035)
    return visible

func _visible_hit_surface(hit: Vector3) -> Vector3:
    # Collision/assist can report an interior point; project its spark onto
    # the camera-facing surface of the elongated rectangular body.
    var visible: Vector3 = Vector3(
        clampf(hit.x, target.global_position.x - TARGET_HALF_SIZE, target.global_position.x + TARGET_HALF_SIZE),
        clampf(hit.y, target.global_position.y - TARGET_HALF_SIZE, target.global_position.y + TARGET_HALF_SIZE),
        clampf(hit.z, target.global_position.z - TARGET_BODY_HALF_DEPTH, target.global_position.z + TARGET_BODY_HALF_DEPTH)
    )
    var toward_camera: Vector3 = camera.global_position - target.global_position
    if absf(toward_camera.x) > absf(toward_camera.z):
        visible.x = target.global_position.x + signf(toward_camera.x) * (TARGET_HALF_SIZE + 0.035)
    else:
        visible.z = target.global_position.z + signf(toward_camera.z) * (TARGET_BODY_HALF_DEPTH + 0.035)
    return visible

func _begin_contact_impact(point: Vector3, sweep: Vector3, hold_seconds: float = 0.0) -> void:
    _contact_impact.begin(point, sweep, camera, hold_seconds)
    hit_stop_remaining = maxf(hit_stop_remaining, _contact_impact.remaining())


func _spawn_sparks(world_hit: Vector3, confirmed := false) -> void:
    if not confirmed and hit_burst == null:
        return
    var current_blade: PackedVector3Array = rig.call("get_blade_world_segment")
    var sweep: Vector3 = Vector3.ZERO
    if current_blade.size() == 2 and strike_prev_blade.size() == 2:
        sweep = current_blade[1] - strike_prev_blade[1]
    if sweep.length_squared() < 0.0002 and current_blade.size() == 2:
        # A single-frame assisted hit still uses the ACTUAL blade orientation.
        var blade_axis: Vector3 = current_blade[1] - current_blade[0]
        sweep = blade_axis.cross((target.global_position - player.global_position).normalized())
    if confirmed:
        _begin_contact_impact(world_hit, sweep)
    else:
        # Charge feedback is not a contact.
        hit_burst.call("start_burst", world_hit, sweep)

# v344: retain the previous damage label instead of overwriting it when
# multiple body/part hits project into approximately the same screen area.
# The smallest available lateral/upward nudge is chosen only when necessary;
# the result is then locked for this number's lifetime (no frame jitter).
func _show_target_damage_popup(amount: int, hit_world: Vector3) -> void:
    if damage_label == null:
        impact_origin = hit_world
        return
    if damage_popup_remaining > 0.0 and damage_label.visible:
        var slot_index: int = -1
        for i in range(damage_popup_history.size()):
            if float(damage_popup_history[i]["remaining"]) <= 0.0:
                slot_index = i
                break
        if slot_index < 0:
            # Pool full: reuse the oldest/most-faded number.
            var shortest: float = INF
            for i in range(damage_popup_history.size()):
                var remaining: float = float(damage_popup_history[i]["remaining"])
                if remaining < shortest:
                    shortest = remaining
                    slot_index = i
        if slot_index >= 0:
            var previous: Dictionary = damage_popup_history[slot_index]
            var history_label: Label = previous["label"] as Label
            history_label.text = damage_label.text
            history_label.visible = true
            history_label.position = damage_label.position
            history_label.modulate.a = damage_label.modulate.a
            previous["world"] = impact_origin
            previous["remaining"] = damage_popup_remaining
            previous["offset"] = damage_popup_offset
            damage_popup_history[slot_index] = previous

    var projected_neighbors: Array[Vector2] = []
    if camera != null:
        for entry in damage_popup_history:
            var remaining: float = float(entry["remaining"])
            if remaining <= 0.0:
                continue
            var old_world: Vector3 = entry["world"]
            var projected: Vector2 = camera.unproject_position(
                old_world + Vector3.UP * 0.28)
            var rise: float = (0.58 - remaining) * 75.0
            projected_neighbors.append(
                projected - Vector2(26.0, 30.0 + rise)
                + (entry["offset"] as Vector2))
        var new_base: Vector2 = camera.unproject_position(
            hit_world + Vector3.UP * 0.28) - Vector2(26.0, 30.0)
        damage_popup_offset = DAMAGE_POPUP_SPACING.choose_offset(
            new_base, projected_neighbors)
    else:
        damage_popup_offset = Vector2.ZERO
    damage_popup_remaining = 0.58
    impact_origin = hit_world
    damage_label.text = "%d" % amount
    damage_label.modulate.a = 1.0
    damage_label.visible = true


func _advance_hit_fx(delta: float) -> void:
    # UI and particles continue during all five stops.
    if hit_flash_remaining > 0.0:
        hit_flash_remaining = COMBAT_TIMERS.remaining_after_delta(hit_flash_remaining, delta)
    if target_material != null:
        HIT_FX_PRESENTATION.present_target_body_flash(
            target_material, hit_flash_remaining, HIT_FLASH_SECONDS)
    # TargetBreakableParts is a CHILD of target_mesh. Moving/rotating
    # that parent on any BODY hit would wobble every head/leg together,
    # even though their materials and own pivots are otherwise isolated.
    # Keep the parent transform fixed; core retains its dark-red material
    # flash, and only the actual struck limb gets a localized visual wobble.
    if target_mesh != null:
        target_mesh.position = Vector3.ZERO
        target_mesh.rotation_degrees.z = 0.0
    if target_parts != null:
        target_parts.call("advance_part_hit_fx", delta)
    if hit_burst != null:
        hit_burst.call("advance", delta)
    if damage_popup_remaining > 0.0:
        damage_popup_remaining = COMBAT_TIMERS.remaining_after_delta(
            damage_popup_remaining, delta)
        if camera != null:
            HIT_FX_PRESENTATION.present_damage_popup(
                damage_label, camera, impact_origin, damage_popup_remaining)
            damage_label.position += damage_popup_offset
    elif damage_label != null:
        damage_label.visible = false
    # Preserve all older simultaneous impacts, each with an independent
    # world projection, vertical lift and existing fade timing.
    for i in range(damage_popup_history.size()):
        var entry: Dictionary = damage_popup_history[i]
        var old_remaining: float = float(entry["remaining"])
        if old_remaining <= 0.0:
            continue
        old_remaining = COMBAT_TIMERS.remaining_after_delta(
            old_remaining, delta)
        entry["remaining"] = old_remaining
        var history_label: Label = entry["label"] as Label
        if old_remaining > 0.0 and camera != null:
            HIT_FX_PRESENTATION.present_damage_popup(
                history_label, camera, entry["world"], old_remaining)
            history_label.position += entry["offset"] as Vector2
        else:
            history_label.visible = false
        damage_popup_history[i] = entry
    incoming_damage_remaining = COMBAT_TIMERS.remaining_after_delta(
        incoming_damage_remaining, delta)
    if incoming_damage_label != null and incoming_damage_label.visible:
        HIT_FX_PRESENTATION.present_incoming_damage_popup(
            incoming_damage_label, incoming_damage_remaining)
    _tick_target_respawn(delta)


func _tick_target_respawn(delta: float) -> void:
    # Called at the END of the render-frequency hit-FX tick, even during
    # hit-stop. An already-zero countdown must not repeatedly reset the boss.
    if target_respawn_remaining <= 0.0:
        return
    target_respawn_remaining = COMBAT_TIMERS.remaining_after_delta(
        target_respawn_remaining, delta)
    # Resolve combo ownership only when the countdown reaches zero.
    # In particular, a broken locked leg/head must not be erased mid-combo.
    var combo_held: bool = (
        target_respawn_remaining <= 0.0 and _combo_lock_retention_active())
    var action: int = TARGET_LIFECYCLE.respawn_action(
        target_respawn_remaining, combo_held)
    if action == TARGET_LIFECYCLE.RESPAWN_RETRY:
        target_respawn_remaining = 0.01
    elif action == TARGET_LIFECYCLE.RESPAWN_RESET:
        _reset_target_after_respawn()


func _reset_target_after_respawn() -> void:
    _molten_cuts.clear_marks()
    _stop_player_audio()
    _se.active = not _se.include_boss
    # Shared by timer expiration and training KO recovery. Reset each
    # part, lock-selection cache, ranged enemy head state and boss HUD ONCE.
    target_hp = _target_health_cap()
    target_respawn_remaining = 0.0
    if target_parts != null:
        target_parts.call("reset_parts")
    locked_target_part_id = ""
    auto_lock_initialized = false
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0
    manual_part_lock_active = not auto_lock_enabled
    if enemy_shooter != null:
        enemy_shooter.call("set_head_destroyed", false)
    stagger_value = 0.0
    stagger_remaining = 0.0
    part_break_remaining = 0.0
    _refresh_hp_bar()


func _update_enemy_fire_eligibility() -> void:
    # Remains on the same physics-frame boundary, AFTER stagger countdown
    # and BEFORE player damage/down recovery.
    if enemy_shooter != null:
        enemy_shooter.set("can_fire", TARGET_LIFECYCLE.fire_allowed(
            target_hp, player_hp, stagger_remaining, part_break_remaining))

func _input(event: InputEvent) -> void:
    if _returning_to_nexus:
        get_viewport().set_input_as_handled()
        return
    if _boss_tune != null and _open_boss_tuning(event):
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            # Any new finger press cancels a prior tap ripple immediately,
            # including taps on HUD buttons (which must keep their own input).
            if touch_ui != null:
                touch_ui.call("cancel_gesture_effects")
            if _pointer_on_angle_debug_button(event.position):
                step_hud_touch = event.index
                _toggle_angle_debug()
                get_viewport().set_input_as_handled()
                return
            if _pointer_on_lock_lines_button(event.position):
                step_hud_touch = event.index
                _toggle_lock_lines()
                get_viewport().set_input_as_handled()
                return
            if _pointer_on_lock_mode_button(event.position):
                step_hud_touch = event.index
                # Center glyph is display-only; mode is selected in SYSTEM.
                get_viewport().set_input_as_handled()
                return
            var switch_direction: int = _lock_switch_direction_at(event.position)
            if switch_direction != 0:
                step_hud_touch = event.index
                _switch_lock_screen_direction(switch_direction)
                get_viewport().set_input_as_handled()
                return
            if _pointer_on_training_test_button(event.position):
                step_hud_touch = event.index
                _press_training_test_button(event.position)
                get_viewport().set_input_as_handled()
                return
            if _pointer_on_nexus_button(event.position):
                step_hud_touch = event.index
                _request_return_to_nexus()
                get_viewport().set_input_as_handled()
                return
            if _pointer_on_step_hud(event.position):
                # GUI handles the button event; gameplay owns no such touch.
                step_hud_touch = event.index
                return
            if _controller_start_area_contains(event.position):
                if current_touch < 0:
                    current_touch = event.index
                    _begin_drag(event.position)
                else:
                    next_touch = event.index
                    next_touch_from = event.position
                    next_touch_at = event.position
                    next_touch_ms = Time.get_ticks_msec()
        elif event.index == step_hud_touch:
            step_hud_touch = -1
            return
        elif event.index == next_touch:
            next_touch = -1
        elif event.index == current_touch:
            current_touch = -1
            _end_drag(event.position)
            _take_over_next_touch()
    elif event is InputEventScreenDrag:
        if event.index == step_hud_touch:
            return
        if event.index == current_touch:
            _change_drag(event.position)
        elif event.index == next_touch:
            next_touch_at = event.position
    elif not OS.has_feature("mobile"):
        # Desktop editor test: drag with left mouse button; HUD tap is isolated.
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                if touch_ui != null:
                    touch_ui.call("cancel_gesture_effects")
                if _pointer_on_angle_debug_button(event.position):
                    step_hud_mouse_press = true
                    _toggle_angle_debug()
                    get_viewport().set_input_as_handled()
                    return
                if _pointer_on_lock_lines_button(event.position):
                    step_hud_mouse_press = true
                    _toggle_lock_lines()
                    get_viewport().set_input_as_handled()
                    return
                if _pointer_on_lock_mode_button(event.position):
                    step_hud_mouse_press = true
                    # Center glyph is display-only; mode is selected in SYSTEM.
                    get_viewport().set_input_as_handled()
                    return
                var switch_direction: int = _lock_switch_direction_at(event.position)
                if switch_direction != 0:
                    step_hud_mouse_press = true
                    _switch_lock_screen_direction(switch_direction)
                    get_viewport().set_input_as_handled()
                    return
                if _pointer_on_training_test_button(event.position):
                    step_hud_mouse_press = true
                    _press_training_test_button(event.position)
                    get_viewport().set_input_as_handled()
                    return
                if _pointer_on_nexus_button(event.position):
                    step_hud_mouse_press = true
                    _request_return_to_nexus()
                    get_viewport().set_input_as_handled()
                    return
                if _pointer_on_step_hud(event.position):
                    step_hud_mouse_press = true
                    return
                if not _controller_start_area_contains(event.position):
                    return
                mouse_down = true
                _begin_drag(event.position)
            elif step_hud_mouse_press:
                step_hud_mouse_press = false
                return
            elif mouse_down:
                mouse_down = false
                _end_drag(event.position)
        elif event is InputEventMouseMotion and mouse_down and not step_hud_mouse_press:
            _change_drag(event.position)

## 前の指を離し切る前に触れた次の指は、押した事が捨てられて、倒しても歩かなかった。離れた時に引き継ぐ。
## 置いたままの別の指までは拾わない
func _take_over_next_touch() -> void:
    if next_touch < 0:
        return
    var index := next_touch
    next_touch = -1
    if gesture_active or Time.get_ticks_msec() - next_touch_ms > NEXT_TOUCH_MS:
        return
    current_touch = index
    _begin_drag(next_touch_from)
    if next_touch_at != next_touch_from:
        _change_drag(next_touch_at)

func _has_usable_right_weapon() -> bool:
    return rig != null and str(rig.call("get_equipment_selection", "weapon_r")) != "NONE"


func _has_usable_left_weapon() -> bool:
    if _arms_equipped() and _arms().style() in ["GREAT", "KATANA"]:
        return false
    return _claw_equipped() or (rig != null and not _heavy_equipped() and str(rig.call("get_equipment_selection", "weapon_l")) != "NONE")


func _guard_can_start() -> bool:
    return not shield_shattered and _has_usable_left_weapon() and COMBAT_FLOW.guard_can_start(
        guard_active, damage_reaction_active, down_remaining,
        energy_exhausted and bool(part_stats.get("energy_shield", false)),
        guard_break_remaining, landing_active, jump_active,
        step_active, back_somersault_active,
        combat_state == CombatState.IDLE,
        rig != null and bool(rig.get("loading_ok")))


func _set_guard(active: bool) -> void:
    if active == guard_active:
        return
    if active:
        if not _guard_can_start():
            return
        guard_active = true
        guard_took_hit = false
        guard_started_ms = Time.get_ticks_msec()
        guard_tilt_ms = 0
        _close_chain()
        bash_followup_window_remaining = 0.0
        bash_loop_window_remaining = 0.0
        direction_input = Vector2.ZERO
        player.velocity = Vector3.ZERO
        if touch_ui != null:
            touch_ui.call("set_analog_direction", Vector2.ZERO)
            touch_ui.call("hide_drag")
        rig.call("start_guard")
    else:
        guard_active = false
        if rig != null:
            rig.call("finish_guard")

func _update_guard_hold() -> void:
    if back_somersault_active or landing_active:
        return
    # A hold with <18px maximum travel enters Guard on a physics frame.
    # Only a fresh release lowers the shield; dragging during Guard has no
    # movement, attack, flick or boost semantics.
    if guard_active:
        if not keyboard_guard_held and not gesture_active:
            _set_guard(false)
        elif _guard_turned_to_walk():
            _set_guard(false)
            guard_still_pos = pointer_location
            gesture_max_travel = pointer_location.distance_to(pointer_origin)
            touch_ui.call("show_drag", pointer_origin, pointer_location, RUN_CONTROL_RADIUS)
        return
    var touch_held: bool = (gesture_active
        and not gesture_suppressed_from_damage and not gesture_suppressed_from_landing
        and gesture_max_travel <= TAP_MAX_TRAVEL
        and float(Time.get_ticks_msec() - gesture_start_ms) / 1000.0 >= GUARD_HOLD_SECONDS)
    if _bittaran_tuned():
        touch_held = _guard_finger_still()
    if keyboard_guard_held or touch_held:
        _set_guard(true)

## 攻撃や回避の終わりを待って指を置いていると、終わった瞬間に構えてしまい、そのまま倒しても歩かなかった。
## まだ何も受けていない構えで、構えてすぐ大きく倒して止めた時だけ、歩きとして受け取る
func _guard_turned_to_walk() -> bool:
    if not gesture_active or keyboard_guard_held or guard_took_hit \
            or pointer_location.distance_to(pointer_origin) < GUARD_WALK_TILT:
        guard_tilt_ms = 0
        return false
    var now := Time.get_ticks_msec()
    if guard_tilt_ms == 0:
        guard_tilt_ms = now
        guard_still_pos = pointer_location
        guard_still_ms = now
    return guard_tilt_ms - guard_started_ms <= GUARD_WALK_MS and now - guard_still_ms >= STICK_SETTLE_MS

## 指が、置いた所の近くで止まっているか。走っている途中でも、離さずに戻して止めれば構える。
func _guard_finger_still() -> bool:
    if not gesture_active or gesture_suppressed_from_damage or gesture_suppressed_from_landing:
        return false
    var near: float = TAP_MAX_TRAVEL if gesture_max_travel <= TAP_MAX_TRAVEL else BittaranTuning.guard_return
    return (pointer_location.distance_to(pointer_origin) <= near
        and float(Time.get_ticks_msec() - guard_still_ms) / 1000.0 >= BittaranTuning.guard_hold)

func _begin_drag(pos: Vector2) -> void:
    if gesture_active:
        return
    gesture_active = true
    arms_drag = false
    # v337: front = finger-down -> currently LOCKED part on the screen.
    # Freeze this once per gesture; future target/camera movement cannot
    # reclassify a flick or rotate the controller under the player's thumb.
    pointer_origin = pos
    touch_lock_origin_initialized = true
    gesture_screen_forward = _touch_to_lock_forward(pos)
    guard_flick_axis_captured = false
    # Preserve third strike while classifying a SERA-forward Bash flick;
    # unrelated drags still cancel attacks as before.
    bash_flick_candidate = ((combat_state == CombatState.STRIKE
        or combat_state == CombatState.STRIKE_TRACK)
        and _is_strike_finisher()) or _finisher_link_open()
    # Accept lateral kick input DURING the last authored strike as a buffer.
    # It launches at Melee3's dedicated flick cancel point. Touch-down
    # during the 0.65s post-finisher link is also accepted.
    side_kick_flick_candidate = (
        ((combat_state == CombatState.STRIKE or combat_state == CombatState.STRIKE_TRACK)
            and _is_strike_finisher())
        or _finisher_link_open())
    if vespa_chain:
        bash_flick_candidate = false
        side_kick_flick_candidate = false
    if _arms_equipped() and _arms_derive_open():
        # 派生のあるコンボは、前後左右の短いフリックを派生に使う
        bash_flick_candidate = false
        side_kick_flick_candidate = true
    if _arms_floating():
        # 溜めている間は、なぞると飛んで動き、はじくと回避、タップで斬る
        bash_flick_candidate = false
        side_kick_flick_candidate = false
    kick_touch_started_in_window = side_kick_flick_candidate
    # New drag/tap takes over immediately: never retain close-step recovery
    # camera mode during a new move, boost, or attack.
    close_step_camera_recovery_remaining = 0.0
    gesture_suppressed_from_damage = damage_reaction_active
    gesture_suppressed_from_landing = landing_active
    gesture_start_ms = Time.get_ticks_msec()
    guard_still_ms = gesture_start_ms
    guard_still_pos = pos
    gesture_max_travel = 0.0
    gesture_start_ground_velocity = Vector3(player.velocity.x, 0.0, player.velocity.z)
    jump_flick_samples.clear()
    _remember_jump_flick_sample(pos)
    pointer_origin = pos
    pointer_location = pos
    direction_input = Vector2.ZERO
    touch_ui.call("set_analog_direction", Vector2.ZERO)
    if not guard_active:
        touch_ui.call("show_drag", pointer_origin, pointer_location, RUN_CONTROL_RADIUS)
        touch_ui.call("set_flick_sector_forward", gesture_screen_forward, 0.0, true)

func _analog_stick_direction(pos: Vector2) -> Vector2:
    var displacement: Vector2 = pos - pointer_origin
    return INPUT_GESTURES.analog_stick_direction(
        displacement, RUN_INPUT_DEADZONE_PIXELS, RUN_CONTROL_RADIUS)


func _change_drag(pos: Vector2) -> void:
    if not gesture_active:
        return
    if back_somersault_active:
        # The committed arc is not steerable or cancellable by another drag.
        pointer_location = pos
        direction_input = Vector2.ZERO
        return
    if guard_active:
        # Guard uses the exact finger-down direction, including its final
        # release-only flick. Never rebase to SERA or the moving camera.
        if not guard_flick_axis_captured and pos.distance_to(pointer_origin) >= TAP_MAX_TRAVEL:
            guard_flick_axis_captured = true
        if pos.distance_to(guard_still_pos) > TAP_MAX_TRAVEL:
            guard_still_pos = pos
            guard_still_ms = Time.get_ticks_msec()
        pointer_location = pos
        _remember_jump_flick_sample(pos)
        return
    if pos.distance_to(guard_still_pos) > TAP_MAX_TRAVEL:
        guard_still_pos = pos
        guard_still_ms = Time.get_ticks_msec()
    pointer_location = pos
    _remember_jump_flick_sample(pos)
    gesture_max_travel = maxf(gesture_max_travel, pos.distance_to(pointer_origin))
    _read_stick()
    # The compact RUN ring rotates its indicator without moving its anchor.
    touch_ui.call("show_drag", pointer_origin, pointer_location, RUN_CONTROL_RADIUS)


## 倒している指を読み、移動の向き、派生の払い待ち、技のやめ時を決める。指が動いた時と、毎コマ(_hold_stick)に呼ぶ
func _read_stick() -> void:
    var displacement: Vector2 = pointer_location - pointer_origin
    if _take_arms_drag(displacement):
        direction_input = Vector2.ZERO
        touch_ui.call("set_analog_direction", direction_input)
        return
    if bash_flick_candidate and gesture_max_travel > BASH_FLICK_CANDIDATE_GRACE_PIXELS:
        # Initial finger wobble will not immediately cancel the combo.
        # Candidate and final Bash both use the fixed 90deg screen-UP sector.
        if not FLICK_DIRECTION_POLICY.within_sector(
                displacement, gesture_screen_forward, STEP_FLICK_MAX_HORIZONTAL_RATIO):
            bash_flick_candidate = false
    # 払いかもしれない間だけ待つ。0.42秒を過ぎた指と、当て終わった後に倒したまま止めた指は、払いではなく移動
    if (bash_flick_candidate or side_kick_flick_candidate) and (
            float(Time.get_ticks_msec() - gesture_start_ms) / 1000.0 > BASH_FLICK_MAX_SECONDS
            or (gesture_max_travel > TAP_MAX_TRAVEL and Time.get_ticks_msec() - guard_still_ms >= STICK_SETTLE_MS
                and _swing_spent(_swing_linger()))):
        bash_flick_candidate = false
        side_kick_flick_candidate = false
    # 技の間は払いを待つ。技が終わっていれば、待たずに歩き出し、離し方が払いなら派生にする
    var waiting: bool = (bash_flick_candidate or side_kick_flick_candidate) and combat_state != CombatState.IDLE \
        and (Time.get_ticks_msec() - gesture_start_ms <= STEP_FLICK_MAX_SECONDS * 1000.0 or not _swing_spent(_swing_linger()))
    var direction: Vector2 = Vector2.ZERO if waiting else _analog_stick_direction(pointer_location)
    if direction != direction_input:
        direction_input = direction
        touch_ui.call("set_analog_direction", direction_input)
    if direction_input.length_squared() > 0.000001:
        chain_act = Callable()
        _cancel_combo_followup_windows_for_movement()
    if gesture_max_travel > TAP_MAX_TRAVEL and not waiting:
        if step_active and not jump_active and not _step_holds():
            _finish_side_step(true)
        if combat_state != CombatState.IDLE and not _swing_locked() and not _arms_keeps_drag():
            _leave_attack_by_moving()


## 倒したまま止まった指は、動いた知らせが来ない。毎コマ読み直し、技や回避が終わった時に、押し直さなくても歩き出す
func _hold_stick() -> void:
    if (current_touch < 0 and not mouse_down) or not is_processing_input() or not gesture_active or guard_active or back_somersault_active \
            or gesture_max_travel <= TAP_MAX_TRAVEL or pointer_location.distance_to(pointer_origin) <= RUN_INPUT_DEADZONE_PIXELS:
        return
    _read_stick()


func _end_drag(release_pos: Vector2) -> void:
    if not gesture_active:
        return
    if guard_active:
        # Guard takes priority; only a brisk forward flick ON RELEASE may
        # change it into Bash, never ordinary movement or an attack tap.
        pointer_location = release_pos
        _remember_jump_flick_sample(release_pos)
        # Android may coalesce movement into a release event. The axis
        # captured at _begin_drag() is still authoritative in that case.
        var guard_bash_requested: bool = _classify_recent_character_forward_flick() and not keyboard_guard_held
        # A long-held guard responds to a short final facing-direction swipe.
        var guard_flick_origin: Vector2 = pointer_origin
        if not jump_flick_samples.is_empty():
            guard_flick_origin = jump_flick_samples[0]["pos"]
        bash_flick_candidate = false
        # 押すのが少し長いタップは、構えかけても攻撃として出す(前と同じ0.32秒まで)。
        var slow_tap: bool = (_bittaran_tuned() and not keyboard_guard_held and not guard_took_hit
            and gesture_max_travel <= TAP_MAX_TRAVEL and release_pos.distance_to(pointer_origin) <= TAP_MAX_TRAVEL
            and float(Time.get_ticks_msec() - gesture_start_ms) / 1000.0 <= TAP_MAX_DURATION)
        # Consume the whole hold, including any movement made before release.
        # Keyboard G may continue Guard after the finger lifts.
        gesture_active = false
        gesture_suppressed_from_damage = false
        gesture_suppressed_from_landing = false
        direction_input = Vector2.ZERO
        jump_flick_samples.clear()
        touch_ui.call("hide_drag")
        if not keyboard_guard_held:
            _set_guard(false)
            if guard_bash_requested:
                _start_bash()
                if combat_state == CombatState.BASH_TRACK:
                    touch_ui.call("show_flick_wake", guard_flick_origin, release_pos)
            elif slow_tap and _start_attack():
                touch_ui.call("acknowledge_combo_tap")
                touch_ui.call("show_attack_ripple", release_pos)
        return
    if arms_drag:
        # 引いて出した技は、もう受け付けてある。離した時は溜めを止めるだけ
        arms_drag = false
        side_kick_flick_candidate = false
        kick_touch_started_in_window = false
        gesture_active = false
        gesture_suppressed_from_damage = false
        gesture_suppressed_from_landing = false
        direction_input = Vector2.ZERO
        jump_flick_samples.clear()
        touch_ui.call("hide_drag")
        touch_ui.call("show_flick_wake", pointer_origin, release_pos)
        return
    # Include release coordinates: some devices coalesce the final drag event.
    pointer_location = release_pos
    _remember_jump_flick_sample(release_pos)
    gesture_max_travel = maxf(gesture_max_travel, release_pos.distance_to(pointer_origin))
    var press_duration: float = float(Time.get_ticks_msec() - gesture_start_ms) / 1000.0
    var was_tap: bool = (gesture_max_travel <= TAP_MAX_TRAVEL
        and press_duration <= TAP_MAX_DURATION)
    var slow_dodge: bool = false
    if _dodge_first() or _chain_dodge():
        # 攻撃が来ている間の払いは、横蹴りや派生に取られず、必ず回避になる。
        # 3段目の後は遅めの払いも受けていたので、その遅さのまま回避にする。
        slow_dodge = side_kick_flick_candidate
        bash_flick_candidate = false
        side_kick_flick_candidate = false
        kick_touch_started_in_window = false
    var bash_requested: bool = (bash_flick_candidate
        and _is_character_forward_flick(release_pos - pointer_origin, press_duration)
        and gesture_max_travel <= (release_pos - pointer_origin).length() * BASH_FLICK_REVERSAL_RATIO)
    var side_kick_requested: bool = side_kick_flick_candidate
    var kick_started_eligible: bool = kick_touch_started_in_window
    kick_touch_started_in_window = false
    bash_flick_candidate = false
    side_kick_flick_candidate = false
    # Release flicks retain their original duration and travel gates.
    # v100: no normal UP flick launches a jump. The v99 recognizers remain
    # available for a future design revision when the debug flag is enabled.
    var jump_from_initial_flick: bool = JUMP_TOUCH_INPUT_ENABLED \
        and _is_upward_jump_flick(release_pos - pointer_origin, press_duration) \
        and gesture_max_travel <= (release_pos - pointer_origin).length() * 1.20
    var jump_requested: bool = JUMP_TOUCH_INPUT_ENABLED \
        and (jump_from_initial_flick or _classify_recent_upward_flick())
    var suppress_flick: bool = jump_requested
    var flick_direction: Vector2 = Vector2.ZERO if suppress_flick else _classify_step_flick(
        release_pos - pointer_origin, press_duration)
    if slow_dodge and not suppress_flick and flick_direction.length_squared() < 0.000001:
        flick_direction = _classify_combo_kick_flick(release_pos - pointer_origin, press_duration)
    # Melee3 reserves a valid flick until 0.1s after the final swing;
    # Kick uses the Bash 0.42s threshold; normal STEP stays at 0.24s.
    var kick_flick_direction: Vector2 = Vector2.ZERO if suppress_flick or not side_kick_requested \
        else _classify_combo_kick_flick(release_pos - pointer_origin, press_duration)
    var takeoff_momentum: Vector3 = gesture_start_ground_velocity if jump_from_initial_flick else Vector3(player.velocity.x, 0.0, player.velocity.z)
    gesture_active = false
    var suppress_release_action: bool = gesture_suppressed_from_damage or gesture_suppressed_from_landing
    gesture_suppressed_from_damage = false
    gesture_suppressed_from_landing = false
    direction_input = Vector2.ZERO
    jump_flick_samples.clear()
    touch_ui.call("hide_drag")
    # A valid 360-degree STEP cancels *any* landing frame, including its
    # first rendered transition key. Other input stays suppressed.
    if landing_active:
        if not damage_reaction_active and flick_direction.length_squared() > 0.000001:
            if _start_omni_step(flick_direction):
                touch_ui.call("show_flick_wake", pointer_origin, release_pos)
        return
    if damage_reaction_active or back_somersault_active or suppress_release_action:
        return
    # A screen-left/right/down combo swipe MUST resolve to a kick before
    # screen-UP Bash or general 360-degree STEP. If it does not,
    # show the reason in the existing debug panel for recorded phone tests.
    var screen_sector: int = FLICK_DIRECTION_POLICY.sector_index(
        release_pos - pointer_origin, gesture_screen_forward)
    var recent_finisher: bool = (Time.get_ticks_msec() - last_melee3_finished_ms < 1600)
    if side_kick_requested and _arms_has_derives():
        side_kick_requested = false
        kick_started_eligible = false
        if kick_flick_direction.length_squared() > 0.000001 and _request_arms_derive(screen_sector):
            touch_ui.call("show_flick_wake", pointer_origin, release_pos)
            return
    if side_kick_requested and kick_flick_direction.length_squared() > 0.000001 \
            and _combo_kick_side_for_flick(kick_flick_direction) != 0:
        if _request_combo_side_kick(kick_flick_direction):
            touch_ui.call("show_flick_wake", pointer_origin, release_pos)
        return
    if kick_started_eligible and screen_sector in [1, 2, 3]:
        if not side_kick_requested:
            _record_kick_debug("HOLD >0.42s")
        elif kick_flick_direction.length_squared() < 0.000001:
            _record_kick_debug("TOO SHORT / SLOW")
        else:
            _record_kick_debug("ANGLE")
    elif recent_finisher and screen_sector in [1, 2, 3] \
            and (release_pos - pointer_origin).length() >= BASH_FLICK_MIN_FORWARD_PIXELS:
        _record_kick_debug("WINDOW CLOSED")
    if bash_requested and _request_combo_bash():
        touch_ui.call("show_flick_wake", pointer_origin, release_pos)
        return
    if jump_requested:
        _start_jump(takeoff_momentum)
        if jump_active:
            touch_ui.call("show_flick_wake", pointer_origin, release_pos)
    elif flick_direction.length_squared() > 0.000001:
        if _start_omni_step(flick_direction):
            touch_ui.call("show_flick_wake", pointer_origin, release_pos)
    elif was_tap:
        # The finger has already been released; play feedback only if the
        # combat state accepted this tap (including buffered combo inputs).
        if _start_attack():
            touch_ui.call("acknowledge_combo_tap")
            touch_ui.call("show_attack_ripple", release_pos)

func _remember_jump_flick_sample(pos: Vector2) -> void:
    var now_ms: int = Time.get_ticks_msec()
    jump_flick_samples.append({"ms": now_ms, "pos": pos})
    # GUARD Bash gets a larger tail for a slower, shorter final flick.
    # Archived debug-only Jump retains its original 0.20s sample window.
    var tail_seconds: float = BASH_FLICK_TAIL_SECONDS if guard_active else JUMP_FLICK_TAIL_SECONDS
    while jump_flick_samples.size() > 1 and now_ms - int(jump_flick_samples[0]["ms"]) > int(tail_seconds * 1000.0):
        jump_flick_samples.pop_front()
    if jump_flick_samples.size() > 32:
        jump_flick_samples.pop_front()

# v337: Bash, lateral kicks, and Guard all share the finger-down -> lock
# screen direction frozen at touch-down; recent Guard flicks keep this axis.
func _is_character_forward_flick(displacement: Vector2, seconds: float) -> bool:
    return FLICK_DIRECTION_POLICY.is_flick(
        displacement, seconds, gesture_screen_forward,
        BASH_FLICK_MAX_SECONDS, BASH_FLICK_MIN_FORWARD_PIXELS,
        BASH_FLICK_MIN_FORWARD_SPEED, STEP_FLICK_MAX_HORIZONTAL_RATIO)

func _classify_recent_character_forward_flick() -> bool:
    if jump_flick_samples.size() < 2:
        return false
    var first: Dictionary = jump_flick_samples[0]
    var last: Dictionary = jump_flick_samples[jump_flick_samples.size() - 1]
    var duration: float = float(int(last["ms"]) - int(first["ms"])) / 1000.0
    return _is_character_forward_flick(
        (last["pos"] as Vector2) - (first["pos"] as Vector2), duration)

func _is_upward_jump_flick(displacement: Vector2, seconds: float) -> bool:
    return INPUT_GESTURES.upward_jump_flick(
        displacement, seconds, STEP_FLICK_MAX_SECONDS, JUMP_FLICK_MIN_VERTICAL,
        STEP_FLICK_MIN_PIXELS_PER_SEC, STEP_FLICK_MAX_HORIZONTAL_RATIO)


func _classify_recent_upward_flick() -> bool:
    if jump_flick_samples.size() < 2:
        return false
    var first: Dictionary = jump_flick_samples[0]
    var last: Dictionary = jump_flick_samples[jump_flick_samples.size() - 1]
    var duration: float = float(int(last["ms"]) - int(first["ms"])) / 1000.0
    return _is_upward_jump_flick((last["pos"] as Vector2) - (first["pos"] as Vector2), duration)

func _start_jump(inherited_velocity: Vector3) -> void:
    # A second jump is never allowed until the original flight has landed.
    if guard_active or jump_active or landing_active or damage_reaction_active or step_active or combat_state != CombatState.IDLE \
            or rig == null or not bool(rig.get("loading_ok")):
        return
    jump_active = true
    jump_elapsed = 0.0
    jump_fall_after_action = false
    jump_fall_elapsed = 0.0
    jump_fall_start_height = 0.0
    jump_fall_duration = 0.0
    landing_elapsed = 0.0
    jump_horizontal_velocity = Vector3(inherited_velocity.x, 0.0, inherited_velocity.z) * JUMP_TAKEOFF_HORIZONTAL_FACTOR
    rig.call("start_jump")
    rig.call("set_jump_progress", 0.0)

func _enter_jump_fall() -> void:
    if not jump_active:
        return
    # Each newly completed aerial action restarts descent from its actual
    # current height, including actions launched during a previous fall.
    jump_fall_after_action = true
    jump_fall_elapsed = 0.0
    jump_fall_start_height = maxf(player.position.y, 0.0)
    jump_fall_duration = maxf(0.05, sqrt(2.0 * jump_fall_start_height / JUMP_GRAVITY))
    # Aerial action takes ownership of XZ displacement. In the following fall
    # only fresh thumb steering (30% RUN) applies; no old pre-action drift.
    jump_horizontal_velocity = Vector3.ZERO

func _advance_jump(delta: float) -> void:
    if not jump_active:
        return
    # Aerial STEP/MELEE uses its existing authored motion at constant altitude.
    # Do not play/replace those clips or finish the jump during an action.
    if (step_active or combat_state != CombatState.IDLE) and not damage_reaction_active:
        player.velocity = Vector3.ZERO
        return
    var y_wanted: float = 0.0
    var clip_progress: float = 0.0
    var vertical_speed: float = 0.0
    var flight_complete: bool = false
    if jump_fall_after_action:
        jump_fall_elapsed = minf(jump_fall_duration, jump_fall_elapsed + maxf(delta, 0.0))
        var fall_ratio: float = clampf(jump_fall_elapsed / jump_fall_duration, 0.0, 1.0)
        # Gravity starts from rest at the action's ending altitude; no pop to
        # the ordinary parabola, and no jump ascent is replayed.
        y_wanted = maxf(0.0, jump_fall_start_height - 0.5 * JUMP_GRAVITY * jump_fall_elapsed * jump_fall_elapsed)
        clip_progress = lerpf(JUMP_FALL_CLIP_START, 1.0, fall_ratio)
        vertical_speed = -JUMP_GRAVITY * jump_fall_elapsed
        flight_complete = jump_fall_elapsed >= jump_fall_duration
    else:
        jump_elapsed = minf(JUMP_FLIGHT_SECONDS, jump_elapsed + maxf(delta, 0.0))
        var progress: float = clampf(jump_elapsed / JUMP_FLIGHT_SECONDS, 0.0, 1.0)
        y_wanted = JUMP_HEIGHT * 4.0 * progress * (1.0 - progress)
        clip_progress = progress
        vertical_speed = 4.0 * JUMP_HEIGHT / JUMP_FLIGHT_SECONDS * (1.0 - 2.0 * progress)
        flight_complete = jump_elapsed >= JUMP_FLIGHT_SECONDS
    # The enemy has movement solids but is never a walkable platform;
    # authored Jump determines its own height without vertical collision.
    player.position.y = y_wanted
    # Air-control is additive to launch inertia, capped at 30% of RUN speed.
    # No pose/animation change occurs when the thumb changes direction.
    var steering_velocity: Vector3 = Vector3.ZERO
    if gesture_active and not damage_reaction_active:
        steering_velocity = _screen_drag_to_ground(direction_input) * (MOVE_SPEED * JUMP_AIR_STEER_SPEED_FACTOR)
    var horizontal_velocity: Vector3 = jump_horizontal_velocity + steering_velocity
    if not damage_reaction_active:
        _move_player_swept(horizontal_velocity * delta, true)
    player.velocity = horizontal_velocity + Vector3.UP * vertical_speed
    if rig != null and not damage_reaction_active:
        rig.call("set_jump_progress", clip_progress)
    if flight_complete:
        player.position.y = 0.0
        jump_active = false
        jump_elapsed = 0.0
        jump_horizontal_velocity = Vector3.ZERO
        jump_fall_after_action = false
        jump_fall_elapsed = 0.0
        jump_fall_start_height = 0.0
        jump_fall_duration = 0.0
        player.velocity = Vector3.ZERO
        if not damage_reaction_active and rig != null:
            _begin_landing()

func _begin_landing(from_back_somersault: bool = false) -> void:
    landing_from_somersault = from_back_somersault
    back_somersault_landing_slide_previous = 0.0
    # Airborne traversal is over. Keep the authored landing motion in control;
    # no movement, boost, attack, step or second jump before the 0.60s hold ends.
    landing_active = true
    landing_elapsed = 0.0
    player.velocity = Vector3.ZERO
    if gesture_active:
        gesture_suppressed_from_landing = true
    rig.call("start_landing", from_back_somersault)

func _advance_landing(delta: float) -> void:
    if not landing_active:
        return
    landing_elapsed += maxf(delta, 0.0)
    player.velocity = Vector3.ZERO
    if landing_from_somersault and back_somersault_hit:
        var landing_t: float = clampf(
            landing_elapsed / BACK_SOMERSAULT_LANDING_SECONDS, 0.0, 1.0)
        # Cumulative cubic ease-out: nonzero speed at touchdown, settling
        # to zero on the final landing key, independent of physics FPS.
        var coast_offset: float = _back_somersault_landing_slide_offset(landing_t)
        var coast_distance: float = maxf(0.0,
            coast_offset - back_somersault_landing_slide_previous)
        _move_player_swept(back_somersault_direction * coast_distance, true)
        back_somersault_landing_slide_previous = coast_offset
    # Archived Jump remains 0.125s + 0.60s hold. Only Kick_b uses the
    # authored Jump landing keys at 0.20s with no subsequent static hold.
    var duration: float = (BACK_SOMERSAULT_LANDING_SECONDS
        if landing_from_somersault else JUMP_LANDING_MOTION_SECONDS)
    var hold: float = 0.0 if landing_from_somersault else JUMP_LANDING_HOLD_SECONDS
    var landing_fraction: float = clampf(landing_elapsed / duration, 0.0, 1.0)
    if rig != null:
        rig.call("set_landing_progress", landing_fraction)
    # 足が着いて姿勢が決まれば、倒している指ですぐ歩き出せる
    var walk_out: bool = landing_from_somersault and landing_elapsed >= SOMERSAULT_WALK_OUT_SECONDS \
        and gesture_active and _analog_stick_direction(pointer_location) != Vector2.ZERO
    if landing_elapsed >= duration + hold or walk_out:
        var was_somersault_landing: bool = landing_from_somersault
        landing_active = false
        landing_elapsed = 0.0
        landing_from_somersault = false
        back_somersault_landing_slide_previous = 0.0
        if was_somersault_landing and gesture_active:
            # The kickoff of Kick_b zeroes the old movement vector. If a
            # finger is already held at touchdown, re-read that SAME stick
            # position instead of waiting for an extra Android motion event
            # before RUN can begin again.
            direction_input = _analog_stick_direction(pointer_location)
            if touch_ui != null:
                touch_ui.call("set_analog_direction", direction_input)
        if rig != null:
            rig.call("finish_jump",
                gesture_active and direction_input.length_squared() > 0.000001, false)

func _classify_side_flick(displacement: Vector2, seconds: float) -> int:
    # Only classify at release; do not turn a held horizontal RUN into STEP.
    return INPUT_GESTURES.side_flick(
        displacement, seconds, STEP_FLICK_MAX_SECONDS, STEP_FLICK_MIN_HORIZONTAL,
        STEP_FLICK_MIN_PIXELS_PER_SEC, STEP_FLICK_MAX_VERTICAL_RATIO,
        gesture_max_travel)


func _classify_step_flick(displacement: Vector2, seconds: float) -> Vector2:
    # Full 360-degree screen direction is retained for both travel and clip mix.
    return INPUT_GESTURES.step_flick(
        displacement, seconds, STEP_FLICK_MAX_SECONDS, STEP_FLICK_MIN_HORIZONTAL,
        STEP_FLICK_MIN_PIXELS_PER_SEC, gesture_max_travel)

# The same Bash-like timing applies to four projected SERA-facing sectors.
func _classify_combo_kick_flick(displacement: Vector2, seconds: float) -> Vector2:
    return INPUT_GESTURES.combo_kick_flick(
        displacement, seconds, BASH_FLICK_MAX_SECONDS,
        BASH_FLICK_MIN_FORWARD_PIXELS, BASH_FLICK_MIN_FORWARD_SPEED,
        gesture_max_travel, BASH_FLICK_REVERSAL_RATIO)

# The touch-down -> lock screen axis, not world SERA forward or screen-UP,
# defines the four 90-degree combo sectors.
func _combo_kick_side_for_flick(flick: Vector2) -> int:
    return INPUT_GESTURES.combo_kick_side(flick, gesture_screen_forward)

# Locked-target forward defines SERA's STEP motion frame. The actual
# world movement remains camera/screen-relative; only pose selection is
# actor-relative and follows the currently locked part (v311).
func _step_local_pose_direction(world_direction: Vector3) -> Vector2:
    if world_direction.length_squared() < 0.000001:
        return Vector2.UP
    return MOVEMENT_MATH.step_local_pose_direction(
        world_direction, _locked_target_facing_direction(),
        -player.global_transform.basis.z)

# v311: choose cardinal/diagonal STEP pose relative to SERA's actual
# locked-target facing. Without an active lock, preserve v310's screen-relative
# fallback. This never affects the committed world displacement or kick input.
func _step_motion_direction(world_direction: Vector3,
        screen_direction: Vector2) -> Vector2:
    var has_lock: bool = (
        auto_lock_enabled or manual_part_lock_active
        or auto_lock_initialized or not locked_target_part_id.is_empty())
    if has_lock:
        return _step_local_pose_direction(world_direction)
    return screen_direction.normalized()


# Kick sectors are projected SERA-right/left/back; travel stays screen-relative.
# An unavailable kick consumes a reserved lateral gesture (never STEP).
func _request_combo_side_kick(flick: Vector2) -> bool:
    if not _has_usable_right_weapon():
        return false
    # _end_drag calls this only for a kick gesture latched during _begin_drag.
    # The 0.65s follow-up window must be checked on touch-down, NOT again on
    # release: a valid flick may outlast the remaining window by up to 0.24s.
    var side: int = _combo_kick_side_for_flick(flick)
    if side == 0:
        return false
    if rig == null:
        _record_kick_debug("CLIP MISSING RIG")
        return false
    # Kick_b uses a genuine authored clip when present. Until the uploaded
    # .bbmodel includes Kick_b, the same action has an explicit Jump-pose +
    # rotating-body fallback (not a phantom CLIP MISSING).
    if side != 2 and not bool(rig.call("has_side_kick", side)):
        _record_kick_debug("CLIP MISSING " + str(rig.call("get_side_kick_diagnostic", side)))
        return false
    if (combat_state == CombatState.STRIKE or combat_state == CombatState.STRIKE_TRACK) \
            and _is_strike_finisher():
        buffered_side_kick_flick = flick.normalized()
        # Snapshot at the original recognized flick, not at queued playback.
        buffered_side_kick_world_direction = (
            _screen_drag_to_ground(flick).normalized() if side != 2
            else Vector3.ZERO)
        buffered_side_kick_side = side
        bash_queued = false  # Latest combo direction wins.
        _record_kick_debug("QUEUED " + ("B" if side == 2 else ("R" if side > 0 else "L")))
        return true
    if combat_state != CombatState.IDLE:
        _record_kick_debug("STATE BLOCKED")
        return false
    if chain_flick_wait > 0.0:
        chain_act = _launch_combo_side_kick.bind(flick, side,
            _screen_drag_to_ground(flick).normalized() if side != 2 else Vector3.ZERO)
        return true
    return _launch_combo_side_kick(flick, side,
        _screen_drag_to_ground(flick).normalized() if side != 2 else Vector3.ZERO)


func _launch_combo_side_kick(flick: Vector2, side: int,
        accepted_world_direction: Vector3 = Vector3.ZERO) -> bool:
    if not _has_usable_right_weapon():
        return false
    if side == 2:
        var launched: bool = (_start_back_somersault()
            if _distance_to_attack_target_surface(player.position) <= BASH_REACH
            else _start_back_kick_track())
        _record_kick_debug("START B" if launched else "B EN / ACTION BLOCKED")
        return launched
    if (side != 1 and side != -1) or rig == null \
            or not bool(rig.call("has_side_kick", side)):
        return false
    step_kick_side_request = side
    side_kick_world_direction_request = accepted_world_direction
    if side_kick_world_direction_request.length_squared() < 0.000001:
        side_kick_world_direction_request = _screen_drag_to_ground(flick)
    side_kick_world_direction_request.y = 0.0
    side_kick_world_direction_request = side_kick_world_direction_request.normalized()
    var started: bool = _start_omni_step(flick)
    step_kick_side_request = 0
    side_kick_world_direction_request = Vector3.ZERO
    _record_kick_debug(("START " + ("R" if side > 0 else "L")) if started
        else "EN / ACTION BLOCKED")
    return started


# Same maximum 0.2s lock-on approach as Bash, before (never during) rear flight.
func _start_back_kick_track() -> bool:
    if (guard_active or damage_reaction_active or landing_active or jump_active
            or step_active or back_somersault_active
            or combat_state != CombatState.IDLE or rig == null
            or not bool(rig.get("loading_ok"))):
        return false
    if energy_exhausted or energy < 15.0 * float(part_stats.get("energy_cost_mult", 1.0)):
        _warn_flick_out_of_energy()
        return false
    combat_state = CombatState.BACK_KICK_TRACK
    back_kick_track_elapsed = 0.0
    direction_input = Vector2.ZERO
    _close_chain()
    _cancel_combo_followup_windows_for_movement()
    rig.call("start_melee_approach")
    return true

# Backward somersault is a distinct aerial combo, NOT a STEP: the 5m
# displacement is behind SERA / away from the lock target even when the
# on-screen DOWN flick points in a different world direction. A 1.5m arc
# keeps player collision physically airborne, with a single foot impact.
# Capture the opposite target heading only AFTER homing is shut off,
# so the retreat arc starts precisely at the kick impact location.
func _capture_back_somersault_retreat_direction() -> void:
    back_somersault_direction = player.global_position - target.global_position
    back_somersault_direction.y = 0.0
    if back_somersault_direction.length_squared() < 0.000001:
        back_somersault_direction = player.global_transform.basis.z
        back_somersault_direction.y = 0.0
    back_somersault_direction = back_somersault_direction.normalized()


func _start_back_somersault() -> bool:
    if (back_somersault_active or landing_active or jump_active or step_active
            or guard_active or damage_reaction_active
            or combat_state != CombatState.IDLE or rig == null
            or not bool(rig.get("loading_ok"))):
        return false
    if not _spend_energy(15.0 * float(part_stats.get("energy_cost_mult", 1.0))):
        _warn_flick_out_of_energy()
        return false
    if not bool(rig.call("start_back_somersault")):
        return false
    _close_chain()
    _cancel_combo_followup_windows_for_movement()
    back_somersault_active = true
    back_somersault_launched = false
    back_somersault_elapsed = 0.0
    back_somersault_hit = false
    back_somersault_hit_checked = false
    back_somersault_start = player.position
    back_somersault_original_rig_y = rig.position.y
    back_somersault_has_authored_clip = bool(rig.call("back_somersault_uses_authored_clip"))
    back_somersault_landing_slide_previous = 0.0
    # The final retreat vector is captured AT CONTACT, after the last
    # homing movement; the initial fallback is kept for animation setup.
    _capture_back_somersault_retreat_direction()
    direction_input = Vector2.ZERO
    return true


# The 5m flight finishes with a NONZERO rearward speed. Its last Bezier
# derivative matches the 0.20s landing ease-out at touchdown exactly.
# Vertical Bezier control points remain identical (1.5m maximum height).
func _back_somersault_arc_offset(progress: float) -> Vector3:
    var p: float = clampf(progress, 0.0, 1.0)
    var finish: Vector3 = back_somersault_direction * BACK_SOMERSAULT_DISTANCE
    var control_up: Vector3 = Vector3.UP * (
        BACK_SOMERSAULT_HEIGHT * BACK_SOMERSAULT_ARC_CONTROL_HEIGHT_RATIO)
    var terminal_rear_control: Vector3 = finish - (
        back_somersault_direction
        * BACK_SOMERSAULT_LANDING_SLIDE_DISTANCE
        * BACK_SOMERSAULT_REAR_FLIGHT_SECONDS
        / BACK_SOMERSAULT_LANDING_SECONDS)
    return Vector3.ZERO.bezier_interpolate(
        control_up, terminal_rear_control + control_up, finish, p)


func _back_somersault_landing_slide_offset(progress: float) -> float:
    var remaining: float = 1.0 - clampf(progress, 0.0, 1.0)
    return BACK_SOMERSAULT_LANDING_SLIDE_DISTANCE * (
        1.0 - remaining * remaining * remaining)


# v284: Pre-impact Kick_b is a grounded, homing strike. Only a real hit
# triggers the curved leap. On a miss the complete pose still plays, but
# there is no phantom retreat or landing. The authored clip clock remains
# 0..0.8s and its last sample is held until the rig has rendered it.
func _advance_back_somersault(delta: float) -> void:
    if not back_somersault_active:
        return
    var remaining: float = maxf(0.0, delta)
    if not back_somersault_hit_checked:
        var strike_dt: float = minf(remaining, maxf(
            0.0, BACK_SOMERSAULT_STRIKE_SECONDS - back_somersault_elapsed))
        if strike_dt > 0.0:
            # Reuse the normal melee swept chase, EN and current target lock.
            # Do not allow this chase to continue once a kick connects.
            _advance_homing_toward_target(strike_dt, BASH_REACH)
            back_somersault_elapsed += strike_dt
            remaining -= strike_dt
        rig.call("set_back_somersault_progress",
            back_somersault_elapsed / BACK_SOMERSAULT_FLIGHT_SECONDS)
        if back_somersault_elapsed >= BACK_SOMERSAULT_STRIKE_SECONDS - 0.000001:
            back_somersault_hit_checked = true
            if _distance_to_attack_target_surface(player.position) <= SIDE_KICK_REACH:
                back_somersault_hit = true
                _register_side_kick_hit()
                # This is the FIRST frame of the retreat: no arc displacement
                # occurred during pursuit or windup.
                back_somersault_launched = true
                back_somersault_start = player.position
                _capture_back_somersault_retreat_direction()
    var previous: float = clampf(
        (back_somersault_elapsed - BACK_SOMERSAULT_STRIKE_SECONDS)
            / BACK_SOMERSAULT_REAR_FLIGHT_SECONDS, 0.0, 1.0)
    back_somersault_elapsed = minf(
        BACK_SOMERSAULT_FLIGHT_SECONDS, back_somersault_elapsed + remaining)
    var progress: float = clampf(
        (back_somersault_elapsed - BACK_SOMERSAULT_STRIKE_SECONDS)
            / BACK_SOMERSAULT_REAR_FLIGHT_SECONDS, 0.0, 1.0)
    if back_somersault_launched:
        # Horizontal and vertical path are one swept cubic curve. No chase
        # is ever applied in flight, even if the target keeps moving.
        var previous_offset: Vector3 = _back_somersault_arc_offset(previous)
        var next_offset: Vector3 = _back_somersault_arc_offset(progress)
        var arc_delta: Vector3 = next_offset - previous_offset
        _move_player_swept(Vector3(arc_delta.x, 0.0, arc_delta.z), true)
        # Preserve the existing ascent arc, but ease any pre-existing
        # floating height down to floor Y=0 by the end of the backflip.
        # Target limbs may obstruct XZ, never vertical retreat/landing.
        var wanted_y: float = lerpf(back_somersault_start.y, 0.0,
            progress) + next_offset.y
        player.position.y = wanted_y
        player.velocity = Vector3.ZERO
    # Keep the authored 0.80s Kick_b clip and 5m/1.5m flight;
    # the extra rear slide belongs exclusively to _advance_landing().
    var pose_progress: float = back_somersault_elapsed / BACK_SOMERSAULT_FLIGHT_SECONDS
    if not back_somersault_has_authored_clip and back_somersault_launched:
        # Procedural rotation is fallback-only and begins on contact.
        var angle: float = TAU * progress
        rig.rotation.x = angle
        rig.position.y = back_somersault_original_rig_y + (
            BACK_SOMERSAULT_VISUAL_PIVOT_HEIGHT * (1.0 - cos(angle)))
    rig.call("set_back_somersault_progress", pose_progress)
    if back_somersault_elapsed >= BACK_SOMERSAULT_FLIGHT_SECONDS:
        if back_somersault_launched:
            player.position.y = 0.0
            player.velocity = Vector3.ZERO
        if back_somersault_has_authored_clip and not bool(
                rig.call("back_somersault_final_pose_sampled")):
            return
        back_somersault_active = false
        back_somersault_launched = false
        back_somersault_elapsed = 0.0
        rig.rotation.x = 0.0
        rig.position.y = back_somersault_original_rig_y
        if back_somersault_hit:
            _begin_landing(true)
        else:
            # Miss: do not fabricate airborne movement or landing.
            rig.call("finish_jump", false, false)


func _cancel_back_somersault() -> void:
    if not back_somersault_active:
        return
    back_somersault_active = false
    back_somersault_launched = false
    back_somersault_elapsed = 0.0
    back_somersault_hit = false
    back_somersault_hit_checked = false
    back_somersault_landing_slide_previous = 0.0
    if rig != null:
        rig.rotation.x = 0.0
        rig.position.y = back_somersault_original_rig_y
        rig.call("finish_jump", false, false)
    if player != null:
        player.position.y = 0.0
        player.velocity = Vector3.ZERO


# v314: all 360-degree dodge angles share a single, fixed 5m distance.
# A direction changes pose/travel vector, not duration or displacement.
func _step_fixed_distance_for_direction(_direction: Vector2) -> float:
    if _bittaran_tuned():
        # 止まるまでの距離から、後ろの減速ぶんを引いて渡す。
        return BittaranTuning.step_dist * float(part_stats.get("step_distance_mult", 1.0)) / (1.0 + (1.0 + STEP_ACCEL_FRACTION) * STEP_BRAKE_TAIL_DURATION_RATIO / (
            (1.0 + STEP_ACCEL_FRACTION * 0.5) * STEP_BRAKE_EASE_POWER))
    return STEP_SIDE_DISTANCE * float(part_stats.get("step_distance_mult", 1.0))


# Touch flicks only: direct legacy back/side helpers and combo kicks are unchanged.
func _start_omni_step(flick: Vector2) -> bool:
    var started := _try_omni_step(flick)
    if started:
        _se.one("kick" if side_kick_active else "dash", -10.0, 1.0 - step_flick_direction.y * 0.08)
    return started


func _try_omni_step(flick: Vector2) -> bool:
    if (guard_active or damage_reaction_active
            or rig == null or not bool(rig.get("loading_ok"))
            or flick.length_squared() < 0.000001):
        return false
    if _swing_locked():
        queued_step_flick = flick
        return false
    if not _spend_energy(_step_energy_cost()):
        _warn_flick_out_of_energy()
        return false
    # Only a committed STEP may terminate a landing. Preserve its existing
    # complete-pose crossfade for every other action/input.
    if landing_active:
        landing_active = false
        landing_from_somersault = false
        landing_elapsed = 0.0
        gesture_suppressed_from_landing = false
        rig.call("finish_jump", false, false)
    _close_chain()
    # A successfully initiated STEP cancels both follow-up input links.
    # Do this only AFTER EN is spent, never for an unsuccessful STEP.
    _cancel_combo_followup_windows_for_movement()
    if combat_state != CombatState.IDLE:
        _cancel_attack()
    if step_active:
        _finish_side_step(false)

    # v263: one gesture, one SCREEN-space direction for all 360 degrees.
    # The earlier mix of camera RIGHT and ACTOR FORWARD was non-orthogonal
    # near the boss, so rear/side diagonal commands could cancel or rotate.
    # Snapshot the same orthogonal CAMERA basis used by normal RUN/BOOST;
    # hold camera YAW for the committed STEP to preserve screen alignment.
    var direction: Vector2 = flick.normalized()
    var radial: Vector2 = Vector2(
        player.position.x - target.position.x,
        player.position.z - target.position.z)
    # No target-radius term in distance or speed. The committed motion is
    # screen-directed, so lock/pose rotation cannot change its trajectory.
    step_speed_current = BittaranTuning.step_speed * clampf(float(part_stats.get("step_speed_mult", 1.0)), 0.85, 1.25) \
        if _bittaran_tuned() else STEP_SPEED * float(part_stats.get("step_speed_mult", 1.0))
    if _boss_tune != null:
        step_speed_current *= _boss_tune.step_speed
    step_arc_length = _step_fixed_distance_for_direction(direction)
    step_radial_delta = 0.0

    # Project BOTH screen axes through the camera. No actor-forward
    # component in the path: even if SERA faces screen-right, UP+RIGHT
    # flicks do not cancel or rotate into unrelated directions.
    var world_step: Vector3 = _screen_drag_to_ground(direction)
    if world_step.length_squared() < 0.000001:
        world_step = Vector3(direction.x, 0.0, direction.y)
    world_step = world_step.normalized() * step_arc_length
    # v311: During lock-on, SERA's forward is toward the selected part.
    # Select STEP pose using the world travel projected onto that facing.
    # Physical travel still follows the original screen-space flick.
    var pose_direction: Vector2 = _step_motion_direction(world_step, direction)
    step_start_offset = radial
    step_target_center = Vector2(target.position.x, target.position.z)
    step_linear_fallback = true
    step_signed_angle = 0.0
    step_linear_offset = Vector2(world_step.x, world_step.z)

    var accel_duration: float = (step_arc_length / step_speed_current
        * (1.0 if _bittaran_tuned() else float(part_stats.get("step_time_mult", 1.0)))
        / (1.0 + STEP_ACCEL_FRACTION * 0.5))
    step_duration_current = accel_duration * (1.0 + STEP_BRAKE_TAIL_DURATION_RATIO)
    # Side kicks preserve close-combat camera protection through pursuit
    # and the 4m straight exit; ordinary STEP retains
    # the older 1m proximity threshold and committed screen trajectory.
    step_close_camera = (
        (step_kick_side_request != 0
            and _distance_to_cube_surface(player.position) <= MELEE_SURFACE_REACH)
        or (absf(pose_direction.x) > 0.001
            and _distance_to_cube_surface(player.position) <= STEP_CLOSE_CAMERA_SURFACE_DISTANCE))
    close_step_camera_recovery_remaining = 0.0
    camera_step_recovery_active = false
    camera_step_entry_elapsed = 0.0
    if jump_active:
        jump_horizontal_velocity = Vector3.ZERO
    step_active = true
    step_flick_direction = direction
    step_side = STEP_BACK if direction.y > 0.8 else (1 if direction.x > 0.0 else -1)
    step_elapsed = 0.0
    step_traveled_distance = 0.0
    side_kick_active = step_kick_side_request != 0
    side_kick_side = step_kick_side_request
    side_kick_travel_anchor_set = false
    side_kick_linear_active = false
    side_kick_linear_start = Vector2.ZERO
    side_kick_linear_start_elapsed = 0.0
    side_kick_linear_direction = Vector2.ZERO
    side_kick_linear_distance = 0.0
    if side_kick_active:
        # 4m post-contact displacement and the complete 0.65s kick clip.
        step_arc_length = SIDE_KICK_BOOST_DISTANCE
        step_speed_current = SIDE_KICK_STEP_SPEED * float(
            part_stats.get("step_speed_mult", 1.0))
        step_duration_current = (
            SIDE_KICK_DURATION_REFERENCE_DISTANCE / step_speed_current
            * float(part_stats.get("step_time_mult", 1.0))
            * SIDE_KICK_MOTION_TIME_MULTIPLIER)
        step_linear_fallback = false
        step_signed_angle = 0.0
        side_kick_linear_distance = SIDE_KICK_BOOST_DISTANCE
        var accepted: Vector3 = side_kick_world_direction_request
        if accepted.length_squared() < 0.000001:
            accepted = world_step
        accepted.y = 0.0
        side_kick_linear_direction = Vector2(
            accepted.x, accepted.z).normalized()
    side_kick_did_hit = false
    side_kick_hit_mask = 0
    side_kick_hit_count = 0
    if side_kick_active:
        if not bool(rig.call("start_side_kick", step_kick_side_request, step_duration_current)):
            # Do not claim KICK START if the rig refused playback.
            _finish_side_step(false)
            return false
    else:
        rig.call("start_omni_step", pose_direction)
        # Snapshot both effects BEFORE the player moves, independent of the
        # next physics tick's nozzle animation / afterimage emission.
        if _motion_blur_option_enabled:
            rig.call("capture_step_launch_afterimage", STEP_LAUNCH_FX_SECONDS)
        rig.call("spawn_step_launch_flare", world_step, STEP_LAUNCH_FX_SECONDS)
        # A 'warp' is visually immediate, but its physical relocation is
        # collision-swept. An obstructed launch cannot tunnel through a wall.
        var launch_origin: Vector3 = player.global_position
        _move_player_swept(world_step.normalized() * minf(
            STEP_LAUNCH_WARP_DISTANCE, step_arc_length), false)
        var actual_launch: Vector3 = player.global_position - launch_origin
        var launch_distance: float = Vector2(
            actual_launch.x, actual_launch.z).length()
        # Invert the acceleration distance curve so the 0.1m swept launch
        # starts at precisely the corresponding time, without a speed jump.
        step_traveled_distance = launch_distance
        var launch_fraction: float = clampf(
            launch_distance / maxf(step_arc_length, 0.0001), 0.0, 1.0)
        var launch_phase: float = (sqrt(1.0 + 2.0 * STEP_ACCEL_FRACTION
            * (1.0 + STEP_ACCEL_FRACTION * 0.5) * launch_fraction) - 1.0
            ) / STEP_ACCEL_FRACTION
        step_elapsed = (step_duration_current
            / (1.0 + STEP_BRAKE_TAIL_DURATION_RATIO)) * launch_phase
        if launch_distance > 0.00001:
            player.reset_physics_interpolation()
    _refresh_step_status_ui()
    return true

func _start_back_step() -> bool:
    if guard_active or damage_reaction_active or landing_active or rig == null or not bool(rig.get("loading_ok")):
        return false
    if not _spend_energy(15.0 * float(part_stats.get("energy_cost_mult", 1.0)) / maxf(0.01, float(part_stats.get("movement_en_efficiency", 1.0)))):
        return false
    if combat_state != CombatState.IDLE:
        _cancel_attack()  # Same attack-cancel behavior as left/right steps.
    if step_active:
        _finish_side_step(false)

    # The character looks toward the target. Backward travel follows that
    # facing, independent of camera yaw, and keeps the original y coordinate.
    var away: Vector3 = player.position - target.position
    away.y = 0.0
    if away.length_squared() < 0.000001:
        away = player.global_transform.basis.z
        away.y = 0.0
    away = away.normalized()
    step_start_offset = Vector2(player.position.x - target.position.x,
        player.position.z - target.position.z)
    step_target_center = Vector2(target.position.x, target.position.z)
    step_linear_offset = Vector2(away.x, away.z) * (BACK_STEP_DISTANCE * float(part_stats.get("step_distance_mult", 1.0)))
    step_linear_fallback = true  # Reuse collision-swept linear step travel.
    step_signed_angle = 0.0
    step_arc_length = BACK_STEP_DISTANCE * float(part_stats.get("step_distance_mult", 1.0))
    step_speed_current = STEP_SPEED * float(part_stats.get("step_speed_mult", 1.0))
    # 5m at 15m/s = ~0.333 seconds before equipment scaling.
    step_duration_current = step_arc_length / step_speed_current * float(part_stats.get("step_time_mult", 1.0))
    # Unlike side steps, back steps do not orbit the target. Do not engage
    # the point-blank side-step camera constraint for backward movement.
    step_close_camera = false
    close_step_camera_recovery_remaining = 0.0
    if jump_active:
        jump_horizontal_velocity = Vector3.ZERO
    step_active = true
    step_side = STEP_BACK
    step_elapsed = 0.0
    step_traveled_distance = 0.0
    rig.call("start_back_step")
    _refresh_step_status_ui()
    return true

func _start_side_step(side: int) -> bool:
    if guard_active or damage_reaction_active or landing_active or side == 0 or rig == null or not bool(rig.get("loading_ok")):
        return false
    if not _spend_energy(15.0 * float(part_stats.get("energy_cost_mult", 1.0)) / maxf(0.01, float(part_stats.get("movement_en_efficiency", 1.0)))):
        return false
    if combat_state != CombatState.IDLE:
        # v45: a flick can cancel an in-progress attack.
        _cancel_attack()
    if step_active:
        _finish_side_step(false)

    # Legacy direct side-step entry (touch uses _start_omni_step):
    # use the same 5m arc length while this helper retains its orbit path.
    var radial: Vector2 = Vector2(
        player.position.x - target.position.x,
        player.position.z - target.position.z
    )
    var radius: float = radial.length()
    var camera_right: Vector3 = _screen_drag_to_ground(Vector2.RIGHT).normalized()
    # A tiny radius would require circling the target multiple times to
    # cover 2.0m. Only in this extreme overlap state use a 2.0m tangent
    # translation instead; the player must never spin in place.
    var weighted_step_length: float = STEP_SIDE_DISTANCE * float(part_stats.get("step_distance_mult", 1.0))
    var close_radius_limit: float = (weighted_step_length
        / deg_to_rad(STEP_CLOSE_ORBIT_MAX_DEGREES))
    step_linear_fallback = radius < close_radius_limit

    # +theta tangent in XZ coordinates is (-z, +x). Choose the sign to match
    # camera-left/right for BOTH the normal orbit and the overlap fallback.
    var orbit_tangent: Vector3 = camera_right
    if radius >= STEP_MIN_ORBIT_RADIUS:
        orbit_tangent = Vector3(-radial.y, 0.0, radial.x).normalized()
    var tangent_side: float = orbit_tangent.dot(camera_right)
    var orbit_sign: float = 1.0 if tangent_side * float(side) >= 0.0 else -1.0

    step_start_offset = radial
    step_target_center = Vector2(target.position.x, target.position.z)
    step_linear_offset = Vector2.ZERO
    # Dedicated legacy left/right input also uses the 5m dodge speed/range.
    # This direct orbit helper is not the screen-linear touch STEP.
    step_speed_current = STEP_SPEED * float(part_stats.get("step_speed_mult", 1.0))
    var path_length: float = weighted_step_length
    if step_linear_fallback:
        step_signed_angle = 0.0
        step_linear_offset = Vector2(orbit_tangent.x, orbit_tangent.z) * (
            weighted_step_length * orbit_sign)
    else:
        step_signed_angle = weighted_step_length / radius * orbit_sign
    step_arc_length = path_length
    # Keep the selected speed for the entire step (do not change mid-orbit).
    # At 5m/15m/s the base duration is ~0.333s.
    step_duration_current = path_length / step_speed_current * float(part_stats.get("step_time_mult", 1.0))
    # The orbit is measured around the target, not the old absolute camera
    # direction. At point-blank distance its bearing changes quickly.
    step_close_camera = _distance_to_cube_surface(player.position) <= STEP_CLOSE_CAMERA_SURFACE_DISTANCE
    close_step_camera_recovery_remaining = 0.0
    if jump_active:
        jump_horizontal_velocity = Vector3.ZERO
    step_active = true
    step_side = side
    step_elapsed = 0.0
    step_traveled_distance = 0.0
    rig.call("start_side_step", side)
    _refresh_step_status_ui()
    return true

## 攻撃が来ている間は、払いを回避だけに使う。戦闘側が決める。
func _dodge_first() -> bool:
    return false


## ボスの攻撃が来ているか。どのボス戦でも同じ見方をする
func _threatened() -> bool:
    return _dodge_first() or BOSS_THREAT.coming(get("_moves"), player.position)


## 攻撃の後に歩いてから置いた指の払いは、攻撃が来ている間は派生にせず、回避にする。
## 振っている間に置いた指と、歩かずに受け付けている間の払いは、今までどおり派生
func _chain_dodge() -> bool:
    return _chain_open() and bash_followup_window_remaining <= 0.0 and gesture_start_ms != chain_gesture_ms and _threatened()


## 踏み出している間は、指を置き直して走っても回避を切らない。減速に入ってからは走りへ移れる。
func _step_holds() -> bool:
    return _bittaran_tuned() and BittaranTuning.bool_sure_step and not side_kick_active \
        and step_elapsed < step_duration_current / (1.0 + STEP_BRAKE_TAIL_DURATION_RATIO)


func _finish_side_step(resume_moving: bool) -> void:
    if not step_active:
        return
    step_last_elapsed = step_elapsed
    step_has_last = true
    # Side-kick motion belongs to the melee chain, not the ordinary STEP
    # recovery. Only normal dodges trigger the 0.30-second yaw ramp.
    if not side_kick_active:
        camera_step_recovery_elapsed = 0.0
        camera_step_recovery_active = true
    step_active = false
    side_kick_active = false
    side_kick_side = 0
    side_kick_travel_anchor_set = false
    side_kick_linear_active = false
    side_kick_linear_start = Vector2.ZERO
    side_kick_linear_start_elapsed = 0.0
    side_kick_linear_direction = Vector2.ZERO
    side_kick_linear_distance = 0.0
    side_kick_world_direction_request = Vector3.ZERO
    side_kick_did_hit = false
    side_kick_hit_mask = 0
    side_kick_hit_count = 0
    if step_close_camera:
        # Retain the target-relative guard very briefly after the final
        # physics tick so idle recenter cannot immediately undo it.
        close_step_camera_recovery_remaining = STEP_CLOSE_CAMERA_RECOVERY_SECONDS
    step_close_camera = false
    step_side = 0
    step_flick_direction = Vector2.ZERO
    step_radial_delta = 0.0
    step_elapsed = 0.0
    var resume_fall: bool = jump_active and not damage_reaction_active
    if resume_fall:
        _enter_jump_fall()
    rig.call("finish_side_step", resume_moving, resume_fall)
    _refresh_step_status_ui()

# Kick pursuit checks the live locked hit volume, not an orbit pivot.
# The accepted flick is the only direction for the post-contact exit.


func _advance_side_step(delta: float) -> void:
    if not step_active:
        return
    var previous_progress: float = step_elapsed / step_duration_current
    step_elapsed = minf(step_duration_current, step_elapsed + delta)
    var progress: float = step_elapsed / step_duration_current
    var before: Vector3 = player.position
    if side_kick_active:
        var second_windup: float = (SIDE_KICK_SECOND_WINDUP_R
            if side_kick_side > 0 else SIDE_KICK_SECOND_WINDUP_L)
        var second_hit: float = float(SIDE_KICK_HIT_PROGRESS[1])
        var previous_seconds: float = step_duration_current * previous_progress
        # Existing first kick homing; never overwrite its contact frame.
        var chase_until: float = minf(
            BASH_TRACK_SECONDS, step_duration_current * second_windup)
        var chase_dt: float = minf(
            maxf(delta, 0.0), maxf(0.0, chase_until - previous_seconds))
        if chase_dt > 0.0 and not side_kick_travel_anchor_set:
            _advance_homing_toward_target(chase_dt, BASH_REACH)
        if not side_kick_travel_anchor_set and progress >= second_windup:
            side_kick_travel_anchor_set = true

        if not side_kick_linear_active:
            # SECOND windup -> authored foot contact: chase, NOT orbit.
            # Clip time and hit-frame thresholds remain completely unchanged.
            var second_chase_start: float = maxf(
                previous_seconds, step_duration_current * second_windup)
            var second_chase_end: float = minf(
                step_elapsed, step_duration_current * second_hit)
            var second_chase_dt: float = maxf(
                0.0, second_chase_end - second_chase_start)
            if second_chase_dt > 0.0:
                _advance_homing_toward_target(second_chase_dt, SIDE_KICK_REACH)
            if previous_progress < second_hit and progress >= second_hit:
                # Hit must be resolved before the linear 4m displacement.
                if (side_kick_hit_mask & 2) == 0:
                    side_kick_hit_mask |= 2
                    if _distance_to_attack_target_surface(
                            player.position) <= SIDE_KICK_REACH:
                        _register_side_kick_hit()
                        side_kick_hit_count += 1
                side_kick_linear_active = true
                side_kick_linear_start = Vector2(
                    player.position.x, player.position.z)
                side_kick_linear_start_elapsed = step_elapsed
                # No travel this hit frame. Next physics tick begins the dash.
        else:
            # Frozen at flick ACCEPTANCE. Target/camera movement cannot turn it.
            # Fit the full 4m into the clip's UNCHANGED remaining time.
            var line_progress: float = clampf(
                (step_elapsed - side_kick_linear_start_elapsed)
                / maxf(step_duration_current - side_kick_linear_start_elapsed,
                    0.00001), 0.0, 1.0)
            var line_goal: Vector2 = side_kick_linear_start + (
                side_kick_linear_direction * side_kick_linear_distance * line_progress)
            _move_player_swept(Vector3(
                line_goal.x - player.position.x, 0.0,
                line_goal.y - player.position.z), true)
    else:
        # First travel the original 4m at increasing velocity (15m/s at
        # launch). Only after that distance, add a smooth zero-speed tail.
        # The 0.1m swept warp is already included in the original 4m.
        var accel_end: float = 1.0 / (1.0 + STEP_BRAKE_TAIL_DURATION_RATIO)
        var motion_progress: float
        if progress <= accel_end:
            var accel_t: float = clampf(progress / accel_end, 0.0, 1.0)
            motion_progress = ((accel_t + STEP_ACCEL_FRACTION
                * 0.5 * accel_t * accel_t)
                / (1.0 + STEP_ACCEL_FRACTION * 0.5))
        else:
            var brake_t: float = clampf(
                (progress - accel_end) / (1.0 - accel_end), 0.0, 1.0)
            var brake_distance_ratio: float = ((1.0 + STEP_ACCEL_FRACTION)
                * STEP_BRAKE_TAIL_DURATION_RATIO
                / ((1.0 + STEP_ACCEL_FRACTION * 0.5) * STEP_BRAKE_EASE_POWER))
            motion_progress = 1.0 + brake_distance_ratio * (
                1.0 - pow(1.0 - brake_t, STEP_BRAKE_EASE_POWER))
        var new_offset: Vector2 = step_start_offset + step_linear_offset * motion_progress
        var requested: Vector3 = Vector3(
            step_target_center.x + new_offset.x - player.position.x,
            0.0,
            step_target_center.y + new_offset.y - player.position.z)
        _move_player_swept(requested, true)
    step_traveled_distance += Vector2(
        player.position.x - before.x, player.position.z - before.z).length()
    if side_kick_active:
        # Both authored foot-contact keys are still used exactly once.
        # The second key is resolved BEFORE the next-frame straight dash.
        for i in range(SIDE_KICK_HIT_PROGRESS.size()):
            var impact_progress: float = float(SIDE_KICK_HIT_PROGRESS[i])
            var bit: int = 1 << i
            if (side_kick_hit_mask & bit) != 0:
                continue
            if previous_progress < impact_progress and progress >= impact_progress:
                side_kick_hit_mask |= bit
                if _distance_to_attack_target_surface(player.position) <= SIDE_KICK_REACH:
                    _register_side_kick_hit()
                    side_kick_hit_count += 1
    if step_elapsed >= step_duration_current:
        _finish_side_step(gesture_active and direction_input.length_squared() > 0.000001)

func _move_player_swept(motion: Vector3, slide_on_wall: bool) -> void:
    # Used for the curved step and attack dash. move_and_collide() performs
    # continuous motion collision detection, even for large physics deltas.
    # Sliding is intentionally horizontal and never teleports the root.
    var fixed_y: float = player.position.y
    var remainder: Vector3 = Vector3(motion.x, 0.0, motion.z)
    var max_attempts: int = 3 if slide_on_wall else 1
    for _attempt in range(max_attempts):
        if remainder.length_squared() <= 0.00000001:
            break
        var collision: KinematicCollision3D = player.move_and_collide(remainder)
        if collision == null:
            break
        if not slide_on_wall:
            break
        remainder = collision.get_remainder().slide(collision.get_normal())
        remainder.y = 0.0
    # Collision recovery can have a vertical component even when the
    # requested sweep lies in XZ. Only the flight owner may change Y.
    player.position.y = fixed_y

# Explicit debug entry point: retained for future jump/air-combat experiments.
# No movement flick, tap or boost gesture calls this while the flag is false.
func _debug_jump() -> void:
    if player != null:
        _start_jump(Vector3(player.velocity.x, 0.0, player.velocity.z))

func _unhandled_key_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.is_action_pressed("ui_cancel") or event.keycode == KEY_BACK:
            _request_return_to_nexus()
            get_viewport().set_input_as_handled()
            return
    if event is InputEventKey and event.keycode == KEY_G and not event.echo:
        keyboard_guard_held = event.pressed
        if not keyboard_guard_held and not gesture_active:
            _set_guard(false)
        elif keyboard_guard_held:
            _update_guard_hold()
        get_viewport().set_input_as_handled()
        return
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
            _start_attack()
            get_viewport().set_input_as_handled()
        elif event.keycode == KEY_J:
            _debug_jump()
            get_viewport().set_input_as_handled()
        elif event.keycode == KEY_C and sword_trail != null:
            sword_trail.call("set_red_palette", not bool(sword_trail.get("use_red_palette")))
            get_viewport().set_input_as_handled()

const BOSS_THREAT = preload("res://scripts/boss_threat.gd")
const VespaPunch = preload("res://scripts/sera_vespa_punch.gd")
const HandSlots = preload("res://scripts/sera_hand_equipment_rules.gd")
const VespaSkid = preload("res://scripts/sera_vespa_skid.gd")
var vespa_skid := VespaSkid.new()
var vespa_sliding := false
var vespa_chain := false
var vespa_prev_fist := Vector3.INF
var vespa_prev_hand := Vector3.INF

func _vespa_equipped() -> bool:
    return rig != null and str(rig.call("get_equipment_selection", "arms")) == HandSlots.VESPA_ARMS

func _begin_vespa() -> bool:
    var gap := _distance_to_attack_target_surface(player.position)
    vespa_chain = true
    melee_boost_elapsed = 0.0
    if gap <= VespaPunch.RELEASE:
        return _launch_punch(0)
    combat_state = CombatState.DASH
    if not rig.call("start_vespa_motion", VespaPunch.RUSH):
        _cancel_attack()
        return false
    return true

func _launch_punch(stage: int) -> bool:
    var rushed := combat_state == CombatState.DASH
    combat_state = CombatState.STRIKE
    strike_index = stage
    combo_queued = false
    _clear_strike_tracking()
    vespa_prev_fist = Vector3.INF
    vespa_prev_hand = Vector3.INF
    if stage > 0:
        melee_boost_elapsed = 0.0
    if not rig.call("start_vespa_motion", VespaPunch.CLIPS[stage], rushed):
        _cancel_attack()
        return false
    return true

func _advance_vespa(delta: float) -> void:
    if not _vespa_equipped():
        _cancel_attack()
        return
    var cap := float(part_stats.get("melee_boost_duration", MELEE_BOOST_DEFAULT_DURATION))
    if strike_index > 0:
        cap = FOLLOWUP_TRACK_SECONDS
    var clock := float(rig.call("get_clip_time")) * 60.0
    var rush := combat_state == CombatState.DASH
    # Complete the authored draw-back before spending the chase window.
    if (rush or strike_index == 0) and clock < float(VespaPunch.PULL_END_FRAME):
        return
    # Only chase while both baked soles are down. Reserve the remaining
    # wind-up for braking and rotation, even when the target moves away.
    if rush or (not strike_did_hit and clock <= VespaPunch.GLIDE_END_FRAME + 0.0001):
        var dt := COMBAT_FLOW.tracking_slice(delta, melee_boost_elapsed, cap)
        if dt > 0.0 and _distance_to_attack_target_surface(player.position) > VespaPunch.STOP:
            var before := player.position
            if not _advance_homing_toward_target(dt, VespaPunch.STOP):
                if rush:
                    _cancel_attack()
                    return
            var moved := player.position - before
            # The baked skid is anchored to both shoes only during the glide.
            # After toe-off the authored step takes over, without a contact query.
            # Both shoes finish the opening step 15 cm forward.
            vespa_skid.position.z = -0.15 if strike_index > 0 else 0.0
            vespa_sliding = moved.x * moved.x + moved.z * moved.z > 0.000001
            melee_boost_elapsed += dt
    rig.call("set_vespa_slide", vespa_sliding and not jump_active and not landing_active, delta)
    if rush:
        if _distance_to_attack_target_surface(player.position) <= VespaPunch.RELEASE:
            _launch_punch(0)
        elif melee_boost_elapsed >= cap - 0.00001:
            _cancel_attack()
        return
    _check_punch_contact()
    if hit_stop_remaining > 0.0:
        return
    if combo_queued and strike_index < VespaPunch.LINK.size() and clock >= VespaPunch.LINK[strike_index]:
        _launch_punch(strike_index + 1)
    elif rig.call("clip_finished", VespaPunch.CLIPS[strike_index]):
        _cancel_attack()

func _check_punch_contact() -> void:
    if strike_did_hit or hit_stop_remaining > 0.0 or not _vespa_equipped():
        return
    var t := float(rig.call("get_clip_time"))
    var hit_time: float = VespaPunch.HIT[strike_index] / 60.0
    var fist: Vector3 = rig.call("vespa_knuckle", strike_index % 2 == 0)
    if not fist.is_finite() or t <= strike_prev_time:
        return
    var previous := vespa_prev_fist if vespa_prev_fist.is_finite() else fist
    var hand: Vector3 = rig.call("vespa_knuckle", strike_index % 2 == 0, true)
    if not hand.is_finite():
        return
    var prior_hand := vespa_prev_hand if vespa_prev_hand.is_finite() else hand
    vespa_prev_hand = hand
    vespa_prev_fist = fist
    var start := maxf(strike_prev_time, hit_time - 0.033)
    var end := minf(t, hit_time + 0.05)
    var last := strike_prev_time
    strike_prev_time = t
    if start > end:
        return
    var box := _target_hit_aabb()
    if _locked_part_hit_volume_available():
        box = target_parts.call("get_part_aabb", locked_target_part_id)
    var lo := (start - last) / (t - last)
    var hi := (end - last) / (t - last)
    # Sweep the knuckles and the hand separately against the same locked part.
    var a := previous.lerp(fist, lo)
    var b := previous.lerp(fist, hi)
    var contact: Variant = box.grow(0.17).intersects_segment(a, b)
    if contact == null:
        a = prior_hand.lerp(hand, lo)
        b = prior_hand.lerp(hand, hi)
        contact = box.grow(0.12).intersects_segment(a, b)
    if contact != null:
        _register_strike_hit((contact as Vector3).clamp(box.position, box.end))
    elif last < hit_time and t >= hit_time and _distance_to_attack_target_surface(player.position) <= 1.26:
        # Sample the existing assist at impact even if the tick skipped past it.
        var impact := previous.lerp(fist, (hit_time - last) / (t - last))
        var nearest := impact.clamp(box.position, box.end)
        if impact.distance_squared_to(nearest) <= 0.48 * 0.48:
            _register_strike_hit(nearest)

# Keep the existing 1 -> 2 recovery allowance; give 2 -> 3 more time.
const CHAIN_SECONDS := 1.0 # 技を離れてから、派生と次の段を受け付ける時間。歩いて間合いを直し、指を置き直すまで
const STICK_SETTLE_MS := 100 # 倒した指がこれだけ止まったら、払いではなく移動
const SWING_LINGER := {"": 0.10, "KATANA": 0.15, "POLE": 0.15, "LONG": 0.18, "GREAT": 0.25, "PILE": 0.25} # 秒
const SWING_MISS_SECONDS := 0.08 # 当たる時刻からこれだけ過ぎても当たらなければ、空振り
const SOMERSAULT_WALK_OUT_SECONDS := 0.08
const GUARD_WALK_TILT := 60.0 # 画素
const GUARD_WALK_MS := 500 # 構えてから倒し始めるまで
const NEXT_TOUCH_MS := 250 # これより前から置いてある別の指は引き継がない
var chain_left := 0.0
var chain_wait := 0.0 # 次の段を出せるまで
var chain_flick_wait := 0.0 # 派生を出せるまで
var chain_stage := -1
var chain_finisher := false
var chain_weapon := ""
var chain_gesture_ms := -1 # 技を抜けた時に触れていた指
var chain_act := Callable() # 出せる時刻まで待っている、受け付け済みの続き
var guard_started_ms := 0
var guard_tilt_ms := 0
var next_touch := -1
var next_touch_from := Vector2.ZERO
var next_touch_at := Vector2.ZERO
var next_touch_ms := 0
const WR05_FOLLOW_GRACE := 0.30
const WR05_THIRD_FOLLOW_GRACE := 0.45
func _wr05_late_followup_stage() -> int:
    if combat_state != CombatState.IDLE or not _heavy_equipped() or rig == null:
        return 0
    var clip := str(rig.get("current_clip"))
    var elapsed := float(rig.call("get_clip_time"))
    if clip == HeavySword.RETURNS[0] and elapsed <= WR05_FOLLOW_GRACE + 0.000001:
        return 1
    if clip == HeavySword.RETURNS[1] and elapsed <= WR05_THIRD_FOLLOW_GRACE + 0.000001:
        return 2
    return 0

## 振り抜いている間は、回避も走りも受け付けない。入力は振り終わりに出る。両手武器と刀は今までどおり。
var queued_step_flick := Vector2.ZERO
var queued_tap := false

## 作り直した戦闘の数値(bittaran_tuning.gd)を使うか。ビットタラン戦だけが上書きする。
func _bittaran_tuned() -> bool:
    return false

func _swing_locked() -> bool:
    if not _bittaran_tuned() or not BittaranTuning.bool_swing_lock or combat_state != CombatState.STRIKE or vespa_chain or rig == null \
            or _heavy_equipped() or _katana_equipped():
        return false
    var t: float = float(rig.call("get_clip_time"))
    return t >= STRIKE_ACTIVE_FROM_TIMES[strike_index] - 0.03 and t < STRIKE_ACTIVE_TO_TIMES[strike_index]

func _tick_action_buffers() -> void:
    if damage_reaction_active or down_remaining > 0.0 or training_ko_remaining > 0.0:
        queued_step_flick = Vector2.ZERO
        queued_tap = false
        return
    if queued_step_flick != Vector2.ZERO and not _swing_locked():
        var flick := queued_step_flick
        queued_step_flick = Vector2.ZERO
        _start_omni_step(flick)
    if queued_tap and not step_active:
        queued_tap = false
        _start_attack()

# フロウでは距離は命中と移動だけに使い、攻撃の受付には使わない。
func _flow_equipped() -> bool:
    return _arms_equipped() and _arms().combo_name() == "FLOW"

func _tap_in_range() -> bool:
    return _flow_equipped() or _distance_to_attack_target_surface(player.position) <= float(part_stats.get("lock_range", 24.0))

func _start_attack() -> bool:
    if _bittaran_tuned() and step_active and not side_kick_active:
        # 踏み出しの後の減速は、斬り始めで打ち切れる。踏み出しの間なら予約する。
        if step_elapsed >= step_duration_current / (1.0 + STEP_BRAKE_TAIL_DURATION_RATIO):
            _finish_side_step(false)
        else:
            queued_tap = true
            return true
    if not _has_usable_right_weapon() and not _vespa_equipped():
        return false
    # True means this tap was accepted, not necessarily that a hit connected.
    # Keyboard callers ignore the return value; only touch release uses it
    # to prevent false ripple feedback during guard, damage or approach.
    if guard_active or damage_reaction_active or landing_active or back_somersault_active \
            or step_active or rig == null or not rig.get("loading_ok"):
        return false
    if combat_state == CombatState.BASH or combat_state == CombatState.BASH_TRACK:
        # One follow-up melee tap can be buffered during tracking or Bash.
        bash_combo_queued = true
        return true
    if combat_state == CombatState.STRIKE and _arms_equipped():
        return _request_arms("N")
    if combat_state == CombatState.STRIKE:
        if vespa_chain and combo_queued:
            return false
        # Taps never restart the current attack. Buffer exactly one follow-up;
        # _advance_attack() consumes it at or after the authored cancel point.
        if strike_index < _strike_stage_count() - 1:
            combo_queued = true
            return true
        return false
    # No extra strikes can be queued before the initial melee has landed in
    # STRIKE (during MELEE_APPROACH/DASH), or while a side-step is playing.
    if combat_state != CombatState.IDLE:
        return false
    if not _tap_in_range():
        return false
    var late_stage := _wr05_late_followup_stage()
    if late_stage > 0:
        _start_strike(late_stage)
        return combat_state == CombatState.STRIKE and strike_index == late_stage
    if _chain_next_ready():
        if chain_wait > 0.0:
            chain_act = _launch_chain
            return true
        return _launch_chain()
    _close_chain()
    if _vespa_equipped() and energy_exhausted and _distance_to_attack_target_surface(player.position) > 1.26:
        return false
    if not _vespa_equipped() and bash_loop_window_remaining > 0.0 and _distance_to_attack_target_surface(player.position) <= MELEE_SURFACE_REACH:
        bash_loop_window_remaining = 0.0
        _start_strike(0)
        return true
    bash_loop_window_remaining = 0.0
    bash_followup_window_remaining = 0.0
    strike_index = 0
    combo_queued = false
    _clear_strike_tracking()
    if sword_trail != null:
        sword_trail.call("stop_swing")
    if jump_active:
        jump_horizontal_velocity = Vector3.ZERO
    if _vespa_equipped():
        return _begin_vespa()
    if (_heavy_equipped() and not _claw_equipped() and not _hammer_equipped()) or (_arms_equipped() and _arms().combo().has("tap")):
        _start_strike(0)
        return combat_state == CombatState.STRIKE
    if energy_exhausted and _distance_to_attack_target_surface(player.position) > MELEE_SURFACE_REACH:
        _start_strike(0)  # EN exhausted: stationary swing remains available.
        return true
    melee_boost_elapsed = 0.0
    combat_state = CombatState.MELEE_APPROACH
    rig.call("start_melee_approach", _katana_equipped())
    return true

# The Melee3->Bash and Bash->Melee1 input windows persist in IDLE,
# but the active combo must still hold the same lock during either.
func _combo_followup_input_window_open() -> bool:
    return _wr05_late_followup_stage() > 0 or COMBAT_FLOW.followup_window_open(
        bash_followup_window_remaining, bash_loop_window_remaining)



# v289: a combo includes all three strikes, Bash, the buffered side/back
# kicks, the resulting somersault landing and the two link windows. Broken
# part IDs must stay locked for EVERY frame of this entire lifecycle.
func _combo_lock_retention_active() -> bool:
    return COMBAT_FLOW.combo_retains_lock(
        combat_state != CombatState.IDLE, side_kick_active,
        back_somersault_active,
        landing_active and landing_from_somersault,
        _combo_followup_input_window_open())



# RUN/BOOST or a confirmed STEP cancels pending follow-up input.
# Do not alter selected ID or AUTO/MANUAL preference here.
func _cancel_combo_followup_windows_for_movement() -> void:
    bash_followup_window_remaining = 0.0
    bash_loop_window_remaining = 0.0

# ---- 移動を挟んだ派生と次の段(2026-12-31 ユーザー指示)
# 当て終わってから技を離れた時に、その技の続きを CHAIN_SECONDS の間だけ残す。歩いている間も減る。
# 回避、被弾、構え、武器の替わりで消える。続きは、歩かなかった時に出せたはずの時刻より早くは出さない(連撃を速くしない)。

func _close_chain() -> void:
    chain_left = 0.0
    chain_wait = 0.0
    chain_flick_wait = 0.0
    chain_stage = -1
    chain_finisher = false
    chain_act = Callable()
    if combat_state == CombatState.IDLE:
        arms_last = ""

func _chain_weapon() -> String:
    return str(rig.call("get_equipment_selection", "weapon_r")) + str(rig.call("get_equipment_selection", "arms"))

## 今の技の続きを残す。技の状態を消す前に呼び、消した後に _keep_chain へ渡す
func _chain_from_swing() -> Dictionary:
    if combat_state != CombatState.STRIKE or not _swing_landed():
        return {}
    var t := float(rig.call("get_clip_time"))
    var cancel := _strike_cancel_time(strike_index)
    var flick := _melee3_flick_cancel_time() if not vespa_chain else cancel
    if _arms_equipped():
        flick = t if _arms().combo().has("slip") and not _arms_info().has("derive") else cancel
    return {"stage": strike_index, "clip": arms_clip, "finisher": _is_strike_finisher() and not vespa_chain,
        "wait": maxf(0.0, cancel - t) + hit_stop_remaining, "flick": maxf(0.0, flick - t) + hit_stop_remaining}

func _keep_chain(from: Dictionary) -> void:
    if from.is_empty():
        return
    chain_left = CHAIN_SECONDS
    chain_wait = from.wait
    chain_flick_wait = from.flick
    chain_stage = from.stage
    chain_finisher = from.finisher
    chain_weapon = _chain_weapon()
    chain_act = Callable()
    arms_last = from.clip
    arms_last_stage = from.stage

func _leave_attack_by_moving() -> void:
    var from := _chain_from_swing()
    var kick := side_kick_flick_candidate
    var bash := bash_flick_candidate
    _cancel_attack()
    _keep_chain(from)
    chain_gesture_ms = gesture_start_ms
    if chain_left > 0.0:
        # ゆっくりした払いかもしれない指は、歩き出した後も、離し方で決める
        side_kick_flick_candidate = kick
        bash_flick_candidate = bash

func _chain_open() -> bool:
    return chain_left > 0.0 and combat_state == CombatState.IDLE

## 最後の段の後の、蹴り、盾打ち、最後の段からの派生を受け付けるか
func _finisher_link_open() -> bool:
    return combat_state == CombatState.IDLE and (bash_followup_window_remaining > 0.0 or (chain_left > 0.0 and chain_finisher))

## 次の段を、タップで続けられるか
func _chain_next_ready() -> bool:
    if not _chain_open() or chain_weapon != _chain_weapon():
        return false
    if _arms_equipped():
        if arms_last.is_empty():
            return false
        var found := _arms_route("N")
        if found.is_empty() or str(found[0]) == "@again":
            return false
    elif vespa_chain or _vespa_equipped() or chain_stage + 1 >= _strike_stage_count():
        return false
    return _flow_equipped() or _distance_to_attack_target_surface(player.position) <= _chain_reach()

## 続きの段が届く距離。これより離れたら、いつもどおり1段目の接近から始める
func _chain_reach() -> float:
    var speed := float(part_stats.get("melee_boost_speed", MELEE_BOOST_DEFAULT_SPEED)) * float(part_stats.get("tracking_speed_mult", 1.0))
    var seconds := float(part_stats.get("melee_boost_duration", MELEE_BOOST_DEFAULT_DURATION))
    var stop := MELEE_SURFACE_REACH
    if _arms_equipped():
        var info: Dictionary = _arms().clip_info(str(_arms_route("N")[0]))
        stop = float(_arms().combo().reach)
        if not (info.hits as Array).is_empty():
            seconds = minf(seconds, float(info.hits[0]) / ClawArms.FPS)
    return stop + speed * seconds * 0.9

func _launch_chain() -> bool:
    if not _chain_next_ready() or guard_active or damage_reaction_active or landing_active or step_active or back_somersault_active:
        return false
    var stage := chain_stage + 1
    if _arms_equipped():
        var found := _arms_route("N")
        arms_go = found[0]
        stage = int(found[1])
    _start_strike(stage)
    # 離れた所から続ける時は、1段目と同じだけ追う
    var more := maxf(0.0, float(part_stats.get("melee_boost_duration", MELEE_BOOST_DEFAULT_DURATION)) - FOLLOWUP_TRACK_SECONDS)
    if combat_state == CombatState.STRIKE_TRACK:
        followup_track_elapsed = -more
    elif not _arms_equipped() or _arms().move_of(arms_clip).is_empty():
        melee_boost_elapsed = -more
    return combat_state in [CombatState.STRIKE, CombatState.STRIKE_TRACK]

func _tick_chain(delta: float) -> void:
    if chain_left <= 0.0:
        return
    if combat_state != CombatState.IDLE or jump_active or step_active or damage_reaction_active or guard_active:
        _close_chain()
        return
    chain_left -= delta
    chain_wait = maxf(0.0, chain_wait - delta)
    chain_flick_wait = maxf(0.0, chain_flick_wait - delta)
    if chain_act.is_valid() and (chain_wait if chain_act == Callable(_launch_chain) else chain_flick_wait) <= 0.0:
        var act := chain_act
        chain_act = Callable()
        act.call()
    if chain_left <= 0.0 and combat_state == CombatState.IDLE:
        _close_chain()

## 今の技の、最後の当たりの時刻(秒)。当てる物がない技は、次へつなげられる時刻
func _last_hit_time() -> float:
    if _arms_equipped():
        var hits: Array = _arms_info().hits
        return float(hits[-1]) / ClawArms.FPS if not hits.is_empty() else _strike_cancel_time(strike_index)
    if _claw_equipped():
        return float(ClawArms.Poses.HIT[strike_index]) / ClawArms.FPS
    if _hammer_equipped():
        return float(Hammer.Poses.HIT[strike_index]) / Hammer.FPS
    if _heavy_equipped():
        return HeavySword.Timing.time_for_frame(strike_index, float(HeavySword.HIT[strike_index]), wr05_fps)
    if vespa_chain:
        return float(VespaPunch.HIT[strike_index]) / 60.0
    return STRIKE_ASSIST_AT if _katana_equipped() else float(STRIKE_ASSIST_TIMES[strike_index])

## 今の技が、最後の当たりまで終わったか。空振りは、当たるはずの時刻で終わったとみなす。溜めは終わらない
func _swing_landed() -> bool:
    if combat_state != CombatState.STRIKE or (_arms_equipped() and not str(_arms_info().get("charge", "")) in ["", "release", "max"]):
        return false
    return (strike_did_hit and not (_arms_equipped() and (_arms_info().hits as Array).is_empty())) \
        or float(rig.call("get_clip_time")) >= _last_hit_time() + SWING_MISS_SECONDS

## 当て終わって seconds 過ぎたか。技の外なら true
func _swing_spent(seconds: float) -> bool:
    if combat_state == CombatState.IDLE:
        return true
    return hit_stop_remaining <= 0.0 and _swing_landed() and float(rig.call("get_clip_time")) >= _last_hit_time() + seconds

## 当たってから、倒した指で歩き出せるまでに残す余韻
func _swing_linger() -> float:
    var weapon := str(rig.call("get_equipment_selection", "weapon_r"))
    if _hammer_equipped():
        return SWING_LINGER.GREAT
    return float(SWING_LINGER.get(HandSlots.weapon_class(weapon), SWING_LINGER[""]))

func _cancel_attack() -> void:
    if combat_state == CombatState.IDLE:
        return
    combat_state = CombatState.IDLE
    if vespa_chain:
        vespa_skid.display_slide(false, 0.0)
    vespa_chain = false
    melee_boost_elapsed = 0.0
    bash_track_elapsed = 0.0
    back_kick_track_elapsed = 0.0
    followup_track_elapsed = 0.0
    combo_queued = false
    bash_queued = false
    bash_combo_queued = false
    buffered_side_kick_flick = Vector2.ZERO
    buffered_side_kick_world_direction = Vector3.ZERO
    buffered_side_kick_side = 0
    side_kick_flick_candidate = false
    bash_flick_candidate = false
    bash_followup_window_remaining = 0.0
    bash_loop_window_remaining = 0.0
    bash_did_hit = false
    strike_index = 0
    arms_clip = ""
    arms_last = ""
    arms_way = ""
    hit_stop_remaining = 0.0
    _contact_impact.cancel_stop()
    rig.call("set_combat_paused", false)
    _clear_strike_tracking()
    if sword_trail != null:
        sword_trail.call("stop_swing")
    if jump_active and not damage_reaction_active:
        _enter_jump_fall()
    rig.call("finish_attack", direction_input.length_squared() > 0.000001, jump_active and not damage_reaction_active)

func _request_combo_bash() -> bool:
    if not _has_usable_left_weapon():
        return false
    if (combat_state == CombatState.STRIKE or combat_state == CombatState.STRIKE_TRACK) \
            and _is_strike_finisher():
        buffered_side_kick_flick = Vector2.ZERO
        buffered_side_kick_world_direction = Vector3.ZERO
        buffered_side_kick_side = 0
        bash_queued = true
        return true
    if _finisher_link_open():
        if chain_flick_wait > 0.0:
            chain_act = _start_bash
        else:
            _start_bash()
        return true
    return false

func _start_bash() -> void:
    if not _has_usable_left_weapon():
        return
    if guard_active or damage_reaction_active or landing_active or step_active \
            or rig == null or not bool(rig.get("loading_ok")):
        return
    if combat_state != CombatState.IDLE and not (combat_state == CombatState.STRIKE
            and _is_strike_finisher()):
        return
    combat_state = CombatState.BASH_TRACK
    bash_track_elapsed = 0.0
    bash_queued = false
    bash_combo_queued = false
    buffered_side_kick_flick = Vector2.ZERO
    buffered_side_kick_world_direction = Vector3.ZERO
    buffered_side_kick_side = 0
    bash_flick_candidate = false
    bash_followup_window_remaining = 0.0
    bash_loop_window_remaining = 0.0
    bash_did_hit = false
    bash_prev_time = 0.0
    combo_queued = false
    direction_input = Vector2.ZERO
    _clear_strike_tracking()
    if sword_trail != null:
        sword_trail.call("stop_swing")
    # Loop the actual Bash windup keys (0..0.20833s) during the chase.
    # Release immediately on entering range; never delay a close-range Bash.
    rig.call("start_attack_windup", "Bash", BASH_WINDUP_KEY)
    if _distance_to_attack_target_surface(player.position) <= BASH_REACH:
        _launch_bash_after_tracking()

func _launch_bash_after_tracking() -> void:
    if combat_state != CombatState.BASH_TRACK:
        return
    combat_state = CombatState.BASH
    rig.call("release_attack_windup")
    bash_prev_time = float(rig.call("get_clip_time"))

## 斬りかかる時に、機体が向かう点。
func _homing_point() -> Vector3:
    if _locked_part_hit_volume_available():
        return target_parts.call("get_part_aim_world", locked_target_part_id)
    return target.position

func _advance_homing_toward_target(delta: float, reach: float, consume_energy: bool = true) -> bool:
    # Uses live target coordinates on every physics tick. True means homing
    # was allowed (or is already in range), not that an attack connected.
    if _distance_to_attack_target_surface(player.position) <= reach:
        return true
    if delta <= 0.0:
        return true
    if consume_energy and not _spend_energy(16.0 * delta * float(part_stats.get("energy_cost_mult", 1.0))):
        return false
    var destination_delta: Vector3 = _homing_point() - player.position
    destination_delta.y = 0.0
    if destination_delta.length_squared() < 0.000001:
        return true
    var speed: float = float(part_stats.get("melee_boost_speed", MELEE_BOOST_DEFAULT_SPEED)) * float(part_stats.get("tracking_speed_mult", 1.0))
    var travel: float = minf(speed * delta, destination_delta.length())
    var next_position: Vector3 = player.position + destination_delta.normalized() * travel
    if _distance_to_attack_target_surface(next_position) <= reach:
        # End at the first edge of the strike/bash range; never overshoot.
        var low: float = 0.0
        var high: float = 1.0
        for _i in range(16):
            var mid: float = (low + high) * 0.5
            if _distance_to_attack_target_surface(player.position.lerp(next_position, mid)) <= reach:
                high = mid
            else:
                low = mid
        _move_player_swept(player.position.lerp(next_position, high) - player.position, true)
    else:
        _move_player_swept(next_position - player.position, true)
    # v251: melee homing glides along visible part solids / joint guards,
    # rather than stopping at the first solid while chasing the lock.
    return true

func _check_bash_contact() -> void:
    if not _has_usable_left_weapon():
        return
    if combat_state != CombatState.BASH or bash_did_hit or hit_stop_remaining > 0.0:
        return
    var bash_t: float = float(rig.call("get_clip_time"))
    # After the strike key, keep checking range on EVERY frame until a
    # confirmed hit or Bash ends. A moving target can evade the first sample.
    if bash_t >= BASH_CONTACT_TIME:
        if _distance_to_attack_target_surface(player.position) <= BASH_REACH:
            _register_bash_hit()
    bash_prev_time = bash_t

func _register_bash_hit() -> void:
    bash_did_hit = true
    var hit_part: String = locked_target_part_id
    var bash_damage: int = roundi(float(part_stats.get("bash_damage", BASH_DAMAGE)) *
        float(part_stats.get("attack_mult", 1.0)))
    var result: Dictionary = _apply_target_part_damage("bash", bash_damage,
        float(part_stats.get("bash_break", 12)), 12.0, 0.08)
    var closest: Vector3 = Vector3(
        clampf(player.position.x, target.position.x - TARGET_HALF_SIZE, target.position.x + TARGET_HALF_SIZE),
        target.position.y,
        clampf(player.position.z, target.position.z - TARGET_BODY_HALF_DEPTH, target.position.z + TARGET_BODY_HALF_DEPTH))
    _show_target_damage_popup(int(result["applied_damage"]),
        _part_hit_surface(hit_part, closest))
    _bash_impact.play()
    var shield_force: Vector3 = target.global_position - player.global_position
    shield_force.y = 0.0
    _begin_contact_impact(impact_origin, shield_force.normalized())

func _update_melee_lock_marker() -> void:
    # Match the *same* distance rule used to stop the melee approach.
    # v39: Reticle distance cue remains active even with 0 HP.
    if touch_ui == null or player == null or target == null:
        return
    var reach := VespaPunch.RELEASE if _vespa_equipped() else MELEE_SURFACE_REACH
    var can_melee: bool = _distance_to_attack_target_surface(player.position) <= reach
    touch_ui.call("set_melee_in_range", can_melee)

func _distance_to_cube_surface(pos: Vector3) -> float:
    # 2D point-to-AABB distance; unlike center-to-center, it is accurate
    # near edges/corners of the enlarged target box.
    var dx: float = maxf(absf(pos.x - target.position.x) - TARGET_HALF_SIZE, 0.0)
    var dz: float = maxf(absf(pos.z - target.position.z) - TARGET_BODY_HALF_DEPTH, 0.0)
    return Vector2(dx, dz).length()

func _distance_to_attack_target_surface(pos: Vector3) -> float:
    # Chase, Bash and assisted hits share the active lock's horizontal AABB.
    if _locked_part_hit_volume_available():
        var part_box: AABB = target_parts.call("get_part_aabb", locked_target_part_id)
        var nearest_x: float = clampf(pos.x, part_box.position.x, part_box.end.x)
        var nearest_z: float = clampf(pos.z, part_box.position.z, part_box.end.z)
        return Vector2(pos.x - nearest_x, pos.z - nearest_z).length()
    # Unlocked attacks preserve the original core range.
    return _distance_to_cube_surface(pos)

# Weapon-specific playback; preserve existing combo stage/damage and controls.
func _heavy_equipped() -> bool:
    return rig != null and (HandSlots.swings_greatsword(str(rig.call("get_equipment_selection", "weapon_r"))) or _claw_equipped())

func _claw_equipped() -> bool:
    return rig != null and ClawArms.is_claw(str(rig.call("get_equipment_selection", "weapon_r")))

func _arms_equipped() -> bool:
    return rig != null and not HandSlots.combo_for(str(rig.call("get_equipment_selection", "weapon_r"))).is_empty()

func _arms() -> RefCounted:
    return rig.get("twin_arms")

func _arms_info() -> Dictionary:
    return _arms().clip_info(_active_strike_clip(strike_index))

func _arms_live() -> bool:
    return combat_state == CombatState.STRIKE and not arms_clip.is_empty()

# タップで溜め始め、次のタップまで溜め続ける技の、溜めの間か
func _arms_floating() -> bool:
    return combat_state == CombatState.STRIKE and _arms_equipped() and not arms_clip.is_empty() and str(_arms_info().get("charge", "")) == "tap"

# なぞっても技をやめない間。溜めの間と、次の溜めを受け付けた後（そのまま指をなぞり続けて、溜めながら飛べる）
func _arms_keeps_drag() -> bool:
    return _arms_floating() or (_arms_live() and arms_way == "N" and _arms().combo().has("tap"))

# 攻撃の中で、武器が届く最後のコマ。攻撃のない動きは、移動の終わり
func _arms_last_hit() -> float:
    var info := _arms_info()
    var hits: Array = info.hits
    return float(hits[-1]) if not hits.is_empty() else float(info.cancel) * 0.7

func _arms_has_derives() -> bool:
    return _arms_equipped() and _arms().has_flicks()

# 構え・突進中はまだ arms_clip がない。初段の派生表を直接使う。
func _flow_approaching() -> bool:
    return combat_state in [CombatState.MELEE_APPROACH, CombatState.DASH] and _flow_equipped()

# 今フリックしたら派生として受け付けるか
func _arms_derive_open() -> bool:
    if not _arms_has_derives():
        return false
    if _flow_approaching():
        return true
    if _arms_live():
        return _arms().takes_flick(arms_clip, strike_index)
    return _chain_open() and chain_weapon == _chain_weapon() and not arms_last.is_empty() and _arms().takes_flick(arms_last, arms_last_stage)

func _request_arms_derive(sector: int) -> bool:
    if guard_active or step_active or sector < 0 or sector > 3 or not _arms_derive_open():
        return false
    var way: String = ["F", "R", "B", "L"][sector]
    # 大剣・長剣フロウの構えと追尾中は、袈裟斬りを当てずに初段を選び直す。
    # 間合いの中から始めても同じように、最初の打点まで受け付ける。
    if _flow_approaching() or (_arms_live() and strike_index == 0 and _flow_equipped()
            and arms_clip == _arms().first_clip() and arms_hit == 0 and _heavy_frame() < _arms_last_hit()):
        var opening: Array = _arms().route(_arms().first_clip(), 0, way)
        if opening.is_empty():
            return false
        arms_go = opening[0]
        _start_strike(0)
        return _arms_live()
    return _request_arms(way)

func _arms_route(way: String) -> Array:
    var live := _arms_live()
    return _arms().route(arms_clip if live else arms_last, strike_index if live else arms_last_stage, way,
        not _flow_equipped() and _distance_to_attack_target_surface(player.position) > float(_arms().combo().reach))

# タップとフリックを1つだけ先に受け付ける。後から来たフリックは、前の受付を上書きする
func _request_arms(way: String) -> bool:
    if way == "N":
        arms_taps.append(arms_clock)
        if not arms_way.is_empty():
            return false
    if _arms_route(way).is_empty():
        return false
    if not _arms_live() and chain_flick_wait > 0.0:
        chain_act = _launch_arms_way.bind(way)
        return true
    arms_way = way
    combo_queued = way == "N"
    return true if _arms_live() else _launch_arms()

func _launch_arms_way(way: String) -> bool:
    if guard_active or step_active or not _arms_derive_open():
        return false
    arms_way = way
    return _launch_arms()

# 受け付けた動きを始める
func _launch_arms() -> bool:
    var found := _arms_route(arms_way)
    arms_way = ""
    combo_queued = false
    if found.is_empty():
        return false
    if str(found[0]) == "@again":
        # 離脱した後は、もう一度追いかける所から
        _finish_strike_and_release_queued_kick()
        _start_attack()
        return true
    # 武器の攻撃はENを使わない(2026-12-31 ユーザー指示)。斬らずに避けるだけの派生は、STEP と同じ EN を使い、足りなければ出さない
    var branch: Dictionary = _arms().clip_info(found[0])
    if branch.has("derive") and (branch.hits as Array).is_empty() and not _spend_energy(15.0 * float(part_stats.get("energy_cost_mult", 1.0)) / maxf(0.01, float(part_stats.get("movement_en_efficiency", 1.0)))):
        _warn_flick_out_of_energy()
        return false
    arms_go = found[0]
    _start_strike(int(found[1]))
    return true

# 段の始まり。_start_strike から呼ぶ
func _begin_arms() -> void:
    var first := arms_go.is_empty()
    arms_clip = _arms().first_clip() if first else arms_go
    arms_go = ""
    arms_last = ""
    arms_way = ""
    arms_hit = 0
    # 構えから直接派生した時も初段。前の連撃の溜めを引き継がない。
    if first or _flow_approaching():
        arms_taps = [arms_clock]
        _arms().rate = _arms().tap_rate(0.0)
        arms_level = 0
    var info := _arms_info()
    if str(info.get("charge", "")) == "tap":
        arms_level = 0
        arms_float_time = 0.0
        arms_float_velocity = Vector3.ZERO
        arms_rush = 0.0
    arms_power = float(info.power[mini(arms_level, (info.power as Array).size() - 1)]) if info.has("power") else 1.0
    if strike_index == _strike_stage_count() - 1:
        arms_power *= float(_arms().combo().get("last", 1.0))
    arms_armor = ARMS_ARMOR if info.has("armor") else 0.0
    arms_from = player.position - target.position
    arms_from.y = 0.0
    arms_gap = minf(_distance_to_cube_surface(player.position), _distance_to_attack_target_surface(player.position))
    arms_turn = _arms_turn_limit(_arms().move_of(arms_clip))
    if arms_arc == null:
        arms_arc = ArmsArc.new()
        add_child(arms_arc)

# 前派生の溜め：決まった量までは、ひるまずに続ける（ダメージは受ける）
func _arms_armor_holds(damage: float) -> bool:
    if not _arms_equipped() or not _arms_live() or not _arms_info().has("armor"):
        return false
    var span: Array = _arms_info().armor
    if _heavy_frame() < float(span[0]) or _heavy_frame() > float(span[1]):
        return false
    arms_armor -= damage
    return arms_armor > 0.0

func _arms_orbit(angle: float, gap: float) -> Vector3:
    var out := arms_from.normalized().rotated(Vector3.UP, angle)
    var low := 0.0
    var high := 14.0
    for _i in 18:
        var mid := (low + high) * 0.5
        var spot := target.position + out * mid
        if minf(_distance_to_cube_surface(spot), _distance_to_attack_target_surface(spot)) < gap:
            low = mid
        else:
            high = mid
    return target.position + out * high

# 大きな敵の部位を狙っている時は、回り込みすぎて次の段が届かなくなる。続けて攻める動きは届く所までにする
func _arms_turn_limit(move: Dictionary) -> float:
    var whole := deg_to_rad(-float(move.get("arc", 0.0)))
    if move.has("leave") or whole == 0.0:
        return whole
    var gap := float(_arms().combo().stop)
    for i in range(16, -11, -1):
        if _distance_to_attack_target_surface(_arms_orbit(whole * i / 16.0, gap)) <= maxf(MELEE_SURFACE_REACH, float(_arms().combo().reach)) - 0.1:
            return whole * i / 16.0
    return 0.0

# 攻撃の姿勢のまま、目標のまわりを回る・離れる・詰める
func _advance_arms_move(delta: float) -> void:
    var move: Dictionary = _arms().move_of(arms_clip)
    var f := _heavy_frame()
    var first := float(move.get("from", 0))
    var final := float(move.get("to", 1))
    if f <= first or melee_boost_elapsed < 0.0:
        return
    var t := clampf((f - first) / (final - first), 0.0, 1.0)
    var before := clampf(melee_boost_elapsed, 0.0, 1.0)
    melee_boost_elapsed = t if t < 1.0 else -1.0
    # 回り込みは、当てるまで間合いを保ってから加速する。離れる動きは出だしを速くする
    var now := smoothstep(0.0, 1.0, t) if move.has("arc") and not move.has("leave") and not move.has("dart") else 1.0 - pow(1.0 - t, 2.0)
    var was := 1.0 - pow(1.0 - before, 2.0)
    var stop := float(_arms().combo().stop)
    if move.has("home"):
        var gap := _distance_to_attack_target_surface(player.position)
        if gap > stop:
            var speed := maxf(MELEE_BOOST_DEFAULT_SPEED, minf(24.0, (gap - stop) / maxf(0.02, (final - f) / 60.0)))
            _advance_homing_toward_target(delta * speed / maxf(0.1, float(part_stats.get("melee_boost_speed", MELEE_BOOST_DEFAULT_SPEED)) * float(part_stats.get("tracking_speed_mult", 1.0))), stop, false)
        return
    if move.has("arc"):
        # 続けて攻める動きは、回りながら武器の間合いまで詰める
        var near := arms_gap if move.has("leave") else lerpf(arms_gap, stop, now)
        var goal := _arms_orbit(arms_turn * now, near + float(move.get("out", 0.0)) * now)
        _move_player_swept(Vector3(goal.x - player.position.x, 0.0, goal.z - player.position.z), true)
        return
    var away := player.position - target.position
    away.y = 0.0
    _move_player_swept(away.normalized() * float(move.get("back", 0.0)) * (now - was), true)

# 指を動かさずに押しているか（両手剣の溜め）
func _arms_pressing() -> bool:
    return gesture_active and not gesture_suppressed_from_damage and (arms_drag or gesture_max_travel <= TAP_MAX_TRAVEL)

# 引いたまま溜める技：指が決まった向きへ届いた時に、離すのを待たずに受け付ける。離すまでは溜めの長さだけに使う
func _take_arms_drag(displacement: Vector2) -> bool:
    if arms_drag:
        # 技が終わった後も引いていれば、いつもの移動へ戻す
        # 溜めて斬り終えた後は、技の終わりを待たない
        arms_drag = (combat_state == CombatState.STRIKE and not _swing_spent(_swing_linger())) or not arms_way.is_empty()
        return arms_drag
    if not side_kick_flick_candidate or not _arms_has_derives() or not _arms().combo().has("drag") \
            or displacement.length() < BASH_FLICK_MIN_FORWARD_PIXELS or _chain_dodge():
        return false
    var sector: int = FLICK_DIRECTION_POLICY.sector_index(displacement, gesture_screen_forward)
    if sector < 0 or sector > 3 or ["F", "R", "B", "L"][sector] != str(_arms().combo().drag):
        return false
    arms_drag = _request_arms_derive(sector)
    return arms_drag

# 溜め：押している間だけ続け、離した所の段で振る。最大まで溜めたら自動で振る
func _advance_arms_charge(info: Dictionary) -> bool:
    var f := _heavy_frame()
    if str(info.get("charge", "")) == "hold":
        var level := (info.levels as Array).filter(func(x: float) -> bool: return f >= x).size()
        if level > arms_level:
            arms_level = level
            if is_instance_valid(hit_audio) and hit_audio.stream != null:
                hit_audio.play()
            _spawn_sparks((rig.call("get_blade_world_segment") as PackedVector3Array)[1])
        if _arms_pressing() and f < float(info.cancel):
            return true
        arms_way = str(level)
    elif f >= float(info.cancel):
        arms_way = "H" if _arms_pressing() else "0"
    else:
        return true
    _launch_arms()
    return true

# タップで溜める技: 溜めている間は、敵を向いたまま、なぞった向きへゆっくり飛ぶ。指を離しても溜めは続く。
# もう一度のタップで、遠ければ標的へ詰めてから、溜めた段で斬る
func _advance_arms_float(info: Dictionary, delta: float) -> void:
    arms_float_time += delta
    var f := arms_float_time * 60.0
    var rushing := arms_way == "N" and f >= float(info.ready)
    if not rushing:
        var level := (info.levels as Array).filter(func(x: float) -> bool: return f >= x).size()
        if level > arms_level:
            arms_level = level
            if is_instance_valid(hit_audio) and hit_audio.stream != null:
                hit_audio.play()
            _spawn_sparks((rig.call("get_blade_world_segment") as PackedVector3Array)[1])
        _arms().charge_level = arms_level
    var wanted := _screen_drag_to_ground(direction_input) * ARMS_FLOAT_SPEED if gesture_active and gesture_max_travel > TAP_MAX_TRAVEL and arms_way.is_empty() else Vector3.ZERO
    arms_float_velocity = arms_float_velocity.lerp(wanted, 1.0 - exp(-ARMS_FLOAT_EASE * delta))
    if arms_float_velocity.length_squared() > 0.0004:
        _move_player_swept(arms_float_velocity * delta, true)
    if not rushing:
        return
    var near := float(_arms().combo().stop)
    var cap := float(part_stats.get("melee_boost_duration", MELEE_BOOST_DEFAULT_DURATION)) * float(_arms().combo().get("chase", 1.0))
    if arms_rush < cap and _distance_to_attack_target_surface(player.position) > near + 0.02:
        arms_rush += delta
        _advance_homing_toward_target(delta, near)
        return
    _launch_arms()

# 当たる直前に詰め直す。最初の追尾は出だしで終わるので、遅い一撃や連撃の後ろの方は、その間に動いた相手へ届かなくなる
func _arms_closing() -> bool:
    var hits: Array = _arms_info().hits
    if arms_hit >= hits.size() or not _arms().combo().has("close") or _arms_info().has("still"):
        return false
    var left := float(hits[arms_hit]) - _heavy_frame()
    return left >= 0.0 and left <= ARMS_CLOSE_FRAMES + ARMS_CLOSE_SHARE * float(hits[arms_hit])

# 間合いを保つ武器は、近すぎる時に下がりながら構え、離れた所から突く
func _keep_arms_distance(delta: float) -> void:
    var hits: Array = _arms_info().hits
    if arms_hit >= hits.size() or _heavy_frame() >= float(hits[arms_hit]) - 2.0:
        return
    var short := float(_arms().combo().stop) - _distance_to_attack_target_surface(player.position)
    var away := player.position - target.position
    away.y = 0.0
    if short > 0.03 and away.length_squared() > 0.0001:
        _move_player_swept(away.normalized() * minf(short, ARMS_KEEP_SPEED * delta), true)

# 回避を兼ねる派生は、技の終わりを待たずに出す
func _arms_slips() -> bool:
    if arms_way not in ["F", "R", "B", "L"] or not _arms().combo().has("slip") or _arms_info().has("derive"):
        return false
    var hits: Array = _arms_info().hits
    return arms_hit >= hits.size() or float(hits[arms_hit]) - _heavy_frame() > ARMS_SLIP_WAIT

func _advance_arms(delta: float) -> void:
    arms_clock += delta
    var info := _arms_info()
    if str(info.get("charge", "")) == "tap":
        _advance_arms_float(info, delta)
        return
    var move: Dictionary = _arms().move_of(arms_clip)
    if move.is_empty():
        _heavy_pursuit(delta)
        if _arms().combo().has("keep"):
            _keep_arms_distance(delta)
    else:
        # 斬ってから離れる動きは、斬るまでは詰める
        if move.has("back") or move.has("leave"):
            if _arms_closing() and _heavy_frame() <= float(move.get("from", 0)):
                _advance_homing_toward_target(delta, float(_arms().combo().stop))
        _advance_arms_move(delta)
    if _arms().combo().has("taps"):
        while not arms_taps.is_empty() and arms_taps[0] < arms_clock - ARMS_TAP_WINDOW:
            arms_taps.pop_front()
        var goal: float = _arms().tap_rate(arms_taps.size() / minf(ARMS_TAP_WINDOW, maxf(0.35, arms_clock - (arms_taps[0] if not arms_taps.is_empty() else 0.0))))
        _arms().rate = move_toward(_arms().rate, goal, delta * 1.2)
    if str(info.get("charge", "")) in ["windup", "hold"]:
        _advance_arms_charge(info)
        return
    # 溜められる段は、押し続けても始められる
    if arms_way.is_empty() and _arms_pressing() and float(Time.get_ticks_msec() - gesture_start_ms) / 1000.0 >= TAP_MAX_DURATION:
        var ahead := _arms_route("N")
        if not ahead.is_empty() and _arms().clip_info(ahead[0]).get("charge", "") == "windup":
            _request_arms("N")
    if not arms_way.is_empty() and (_heavy_frame() >= float(info.cancel) or _arms_slips()):
        _check_arms_contact()
        if hit_stop_remaining > 0.0 or _launch_arms():
            return
    if rig.call("clip_finished", _active_strike_clip(strike_index)):
        _check_arms_contact()
        if hit_stop_remaining <= 0.0:
            _finish_strike_and_release_queued_kick(true)

# 命中は、決まったコマに間合いの中にいるかで見る。1つの動きに何度もある
func _check_arms_contact() -> void:
    if hit_stop_remaining > 0.0 or strike_did_hit:
        return
    var info := _arms_info()
    var hits: Array = info.hits
    var f := _heavy_frame()
    while arms_hit < hits.size() and f >= float(hits[arms_hit]):
        var reach := float(_arms().combo().reach) + 0.08 * float(part_stats.get("tracking", 1.0))
        if _distance_to_attack_target_surface(player.position) <= reach:
            _register_arms_hit(info, arms_hit)
            arms_hit += 1
            strike_did_hit = arms_hit >= hits.size()
            break
        var until := float(hits[arms_hit]) + 5.0
        if arms_hit + 1 < hits.size():
            until = minf(until, float(hits[arms_hit + 1]) - 1.0)
        if f < until:
            break
        arms_hit += 1
        strike_did_hit = arms_hit >= hits.size()
    if not strike_did_hit and arms_hit < hits.size() and f >= float(hits[arms_hit]) - 6.0:
        _molten_cuts.remember(rig, f / ClawArms.FPS, true)
    strike_prev_blade = rig.call("get_blade_world_segment")

func _register_arms_hit(info: Dictionary, index: int) -> void:
    var part := locked_target_part_id
    # 大剣のヘヴィとフロウ、刀のイアイとヘビィは、もともとの3段と別の威力(combo_damage)を持つ
    var base: Array = part_stats.get("combo_damage", part_stats.get("attack_damage", STRIKE_DAMAGE))
    var whole := maxf(1.0, float(base[0]) + float(base[1]) + float(base[2]))
    # 表の威力は標準の剣(12+12+26)が基準。武器の攻撃力・破壊力・よろめきの合計に合わせて伸ばす
    var portion := float(info.damage[index]) / 50.0 * arms_power
    var wanted := portion * whole * float(part_stats.get("attack_mult", 1.0)) + arms_carry
    var damage := maxi(1, roundi(wanted))
    arms_carry = wanted - float(damage)
    var breaks: Array = part_stats.get("break_damage", [14, 14, 32])
    var staggers: Array = part_stats.get("stagger_gain", [10.0, 10.0, 24.0])
    var result: Dictionary = _apply_target_part_damage("melee", damage,
        portion * (float(breaks[0]) + float(breaks[1]) + float(breaks[2])),
        portion * (float(staggers[0]) + float(staggers[1]) + float(staggers[2])),
        float(part_stats.get("stagger_extend", 0.18)))
    # Timed combinations use reach instead of a swept damage volume. Follow
    # each striking edge only through its own authored follow-through.
    var side := str(info.sides[index])
    var contact_frame := float(info.hits[index])
    var stop_frame := maxf(contact_frame, _heavy_frame()) + (3.0 if side == "T" else ArmsArc.TAIL)
    if index + 1 < info.hits.size():
        stop_frame = minf(stop_frame, float(info.hits[index + 1]))
    _begin_molten_cut(part, result, Vector2(contact_frame - 1.0, stop_frame) / ClawArms.FPS, side)
    var heavy: bool = float(index) in (info.heavy as Array) or index in (info.heavy as Array) \
        or (str(info.get("charge", "")) == "release" and arms_level >= 2) # 強打の効果音を選択
    var box := AABB(target.global_position, Vector3.ZERO)
    if _locked_part_hit_volume_available():
        box = target_parts.call("get_part_aabb", locked_target_part_id)
    else:
        box = _target_hit_aabb()
    var tip: Vector3 = player.position + Vector3.UP * 1.3
    var blade: PackedVector3Array = rig.call("get_blade_world_segment")
    if blade.size() == 2:
        tip = blade[1]
    _show_target_damage_popup(int(result["applied_damage"]), _part_hit_surface(part, tip.clamp(box.position, box.end)))
    var sound: AudioStreamPlayer = melee_finisher_audio if heavy else hit_audio
    if is_instance_valid(sound) and sound.stream != null:
        sound.play()
    _spawn_sparks(impact_origin, true)

func _hammer_equipped() -> bool:
    return rig != null and Hammer.is_hammer(str(rig.call("get_equipment_selection", "weapon_r")))

# 追尾と振りかぶりの間に、噴射で標的の高さまで降りる。高いジャンプから振ると、胸を傾けるだけでは頭が標的の上を通り過ぎる。
# 床まで降りたら空中の扱いを終え、続きは地上からの攻撃と同じになる。
func _advance_hammer_dive(delta: float) -> void:
    var rest := player.position.y - maxf(_strike_target_box().get_center().y - HAMMER_SWING_HEIGHT, 0.0)
    if rest <= 0.0 or combat_state not in [CombatState.MELEE_APPROACH, CombatState.DASH, CombatState.STRIKE] \
            or (combat_state == CombatState.STRIKE and strike_did_hit):
        hammer_dive_speed = 0.0
        return
    hammer_dive_speed = minf(hammer_dive_speed + HAMMER_DIVE[0] * delta, sqrt(2.0 * HAMMER_DIVE[1] * rest))
    if hammer_dive_speed * delta < rest - 0.002:
        player.position.y -= hammer_dive_speed * delta
        return
    player.position.y -= rest
    hammer_dive_speed = 0.0
    if player.position.y <= 0.0:
        _land_during_attack()

func _heavy_frame() -> float:
    if _claw_equipped():
        return float(rig.call("get_clip_time")) * ClawArms.FPS
    if _hammer_equipped():
        return float(rig.call("get_clip_time")) * Hammer.FPS
    return HeavySword.Timing.frame_for_time(strike_index,float(rig.call("get_clip_time")),wr05_fps)

func _heavy_pursuit(delta: float) -> void:
    # Only physics moves the character. The WR05 flight height is already
    # present in Waist. Delay tracking until each authored boost marker.
    var f := _heavy_frame()
    var claw := _claw_equipped()
    if _arms_equipped():
        # 最後の一撃まで追う。間合いは武器ごと
        var hits: Array = _arms_info().hits
        if strike_did_hit or (f >= _arms_last_hit() and not _arms_info().has("charge")):
            return
        var near := float(_arms().combo().stop)
        var limit := float(part_stats.get("melee_boost_duration", MELEE_BOOST_DEFAULT_DURATION)) if strike_index == 0 \
            else FOLLOWUP_TRACK_SECONDS * (1.0 + 0.35 * maxi(0, hits.size() - 1))
        # 溜めの長い動きは、表の track 倍だけ長く追う
        limit *= float(_arms_info().get("track", 1.0))
        var step := COMBAT_FLOW.tracking_slice(delta, melee_boost_elapsed, limit)
        if _distance_to_attack_target_surface(player.position) <= near:
            return
        if step > 0.0:
            _advance_homing_toward_target(step, near)
            melee_boost_elapsed += step
        elif _arms_closing():
            _advance_homing_toward_target(delta, near)
        return
    var hammer := _hammer_equipped()
    var begin := 0.0 if claw or hammer else float(HeavySword.BOOST[strike_index])
    var until := float(HeavySword.HIT[strike_index])
    if claw:
        until = float(ClawArms.Poses.HIT[strike_index])
    elif hammer:
        until = float(Hammer.Poses.HIT[strike_index])
    if strike_did_hit or f < begin or f >= until:
        return
    var stop := CLAW_STOP if claw else (HAMMER_STOP if hammer else 1.55)
    var cap := float(part_stats.get("melee_boost_duration", MELEE_BOOST_DEFAULT_DURATION))
    if strike_index > 0:
        cap = FOLLOWUP_TRACK_SECONDS
    var dt := COMBAT_FLOW.tracking_slice(delta, melee_boost_elapsed, cap)
    if dt > 0.0 and _distance_to_attack_target_surface(player.position) > stop:
        _advance_homing_toward_target(dt, stop)
        melee_boost_elapsed += dt

func _katana_equipped() -> bool:
    return rig != null and HandSlots.is_katana(str(rig.call("get_equipment_selection", "weapon_r"))) and not _arms_equipped()

func _lance_equipped() -> bool:
    return rig != null and str(rig.call("get_equipment_selection", "weapon_r")) in HandSlots.LANCES

func _strike_stage_count() -> int:
    if vespa_chain:
        return VespaPunch.CLIPS.size()
    if _arms_equipped():
        return _arms().stage_total()
    return COMBAT_FLOW.strike_stage_count(
        _katana_equipped(), STRIKE_CLIPS.size())



func _is_strike_finisher() -> bool:
    if _arms_equipped() and (_arms_info().has("derive") or str(_arms_info().get("charge", "")) in ["windup", "hold"]):
        return false
    return COMBAT_FLOW.strike_is_finisher(
        strike_index, _strike_stage_count())



func _active_strike_clip(stage: int) -> String:
    if _arms_equipped():
        return arms_clip if not arms_clip.is_empty() else _arms().first_clip()
    if _claw_equipped():
        return ClawArms.STRIKES[stage]
    if _hammer_equipped():
        return Hammer.STRIKES[stage]
    if _heavy_equipped():
        return HeavySword.CLIPS[stage]
    if vespa_chain:
        return VespaPunch.CLIPS[stage]
    return COMBAT_FLOW.active_strike_clip(
        stage, _katana_equipped(),
        KATANA_STRIKE_CLIP, KATANA_SECOND_STRIKE_CLIP, STRIKE_CLIPS)


func _strike_cancel_time(stage: int) -> float:
    if _arms_equipped():
        return float(_arms_info().cancel) / ClawArms.FPS
    if _claw_equipped():
        return float(ClawArms.Poses.CANCEL[stage]) / ClawArms.FPS
    if _hammer_equipped():
        return float(Hammer.Poses.CANCEL[stage]) / Hammer.FPS
    if _heavy_equipped():
        return HeavySword.Timing.duration(stage,wr05_fps)
    return COMBAT_FLOW.strike_cancel_time(
        stage, _katana_equipped(), STRIKE_CANCEL_TIMES)



func _melee3_flick_cancel_time() -> float:
    if _arms_equipped():
        return _strike_cancel_time(strike_index)
    if _claw_equipped() or _hammer_equipped():
        return _strike_cancel_time(2) + MELEE3_FLICK_CANCEL_DELAY
    if _heavy_equipped():
        return HeavySword.Timing.time_for_frame(2,float(HeavySword.FOLLOW[2]),wr05_fps)
    # Katana and the three-stage blade keep their distinct authored gates.
    return COMBAT_FLOW.melee3_flick_cancel_time(
        _katana_equipped(), STRIKE_CANCEL_TIMES,
        STRIKE_CLIPS.size(), MELEE3_FLICK_CANCEL_DELAY)



func _start_strike(stage: int = 0) -> void:
    if not _has_usable_right_weapon():
        return
    chain_left = 0.0
    chain_act = Callable()
    var next_stage: int = clampi(stage, 0, _strike_stage_count() - 1)
    if next_stage == 1 and _katana_equipped():
        katana_drop_y = maxf(player.position.y, 0.0)
    strike_index = next_stage
    combo_queued = false
    if _arms_equipped():
        _begin_arms()
    buffered_side_kick_flick = Vector2.ZERO
    buffered_side_kick_world_direction = Vector3.ZERO
    buffered_side_kick_side = 0
    _clear_strike_tracking()
    if sword_trail != null:
        sword_trail.call("finish_swing")
    if _heavy_equipped():
        combat_state = CombatState.STRIKE
        melee_boost_elapsed = 0.0
        var heavy_clip: String = _active_strike_clip(next_stage)
        rig.call("start_strike", heavy_clip)
        if str(rig.get("current_clip")) != heavy_clip:
            _cancel_attack()
            return
        if _arms_equipped():
            return
        if _claw_equipped():
            if claw_arc == null:
                claw_arc = ClawArc.new()
                add_child(claw_arc)
            claw_arc.clear_arc()
            return
        if _hammer_equipped():
            if hammer_arc == null:
                hammer_arc = HammerArc.new()
                add_child(hammer_arc)
            hammer_arc.clear_arc()
            return
        return
    if next_stage > 0:
        # Melee2/3 loop their authored backswing while pursuing for up to
        # 0.2s. Do not begin the sword trail or hit window until in range.
        combat_state = CombatState.STRIKE_TRACK
        followup_track_elapsed = 0.0
        var windup_end: float = float(FOLLOWUP_WINDUP_KEYS[strike_index])
        if _katana_equipped():
            windup_end = minf(windup_end, 2.0 / 24.0)
        rig.call("start_attack_windup", _active_strike_clip(strike_index), windup_end)
        if _distance_to_attack_target_surface(player.position) <= MELEE_SURFACE_REACH:
            _launch_followup_strike()
        return
    # Melee1 keeps the existing normal attack clip after its booster approach.
    combat_state = CombatState.STRIKE
    if sword_trail != null:
        sword_trail.call("begin_swing", 0.0 if _katana_equipped() else float(STRIKE_TRAIL_OFFSETS[strike_index]))
    rig.call("start_strike", _active_strike_clip(strike_index))

func _launch_followup_strike() -> void:
    if combat_state != CombatState.STRIKE_TRACK:
        return
    combat_state = CombatState.STRIKE
    rig.call("release_attack_windup")
    _clear_strike_tracking()
    if sword_trail != null:
        sword_trail.call("begin_swing", 0.0 if _katana_equipped() else float(STRIKE_TRAIL_OFFSETS[strike_index]))

# Exit an authored strike once, then dispatch any queued lateral/back Kick.
# Called either at Melee3's flick cancel point or at a clip's normal end.
# Only stage 3 opens the existing post-finisher Bash/Kick link window.
func _finish_strike_and_release_queued_kick(natural_end: bool = false) -> void:
    var committed_kick_flick: Vector2 = Vector2.ZERO
    var committed_kick_world_direction: Vector3 = Vector3.ZERO
    var committed_kick_side: int = 0
    var chain := _chain_from_swing()
    if _is_strike_finisher():
        bash_followup_window_remaining = BASH_LINK_SECONDS
        last_melee3_finished_ms = Time.get_ticks_msec()
        committed_kick_flick = buffered_side_kick_flick
        committed_kick_world_direction = buffered_side_kick_world_direction
        committed_kick_side = buffered_side_kick_side
    buffered_side_kick_flick = Vector2.ZERO
    buffered_side_kick_world_direction = Vector3.ZERO
    buffered_side_kick_side = 0
    combat_state = CombatState.IDLE
    combo_queued = false
    bash_queued = false
    strike_index = 0
    arms_clip = ""
    arms_way = ""
    if committed_kick_side == 0:
        _keep_chain(chain)
    if sword_trail != null:
        sword_trail.call("finish_swing")
    _clear_strike_tracking()
    if jump_active and not damage_reaction_active:
        _enter_jump_fall()
    rig.call("finish_attack", false, jump_active and not damage_reaction_active,
        natural_end and committed_kick_side == 0 and direction_input.length_squared() <= 0.000001)
    if committed_kick_side != 0 and committed_kick_flick.length_squared() > 0.000001:
        _launch_combo_side_kick(committed_kick_flick, committed_kick_side,
            committed_kick_world_direction)


func _katana_second_active() -> bool:
    return strike_index == 1 and combat_state in [CombatState.STRIKE_TRACK, CombatState.STRIKE] and _katana_equipped()

# The looping approach is separate from the released clip. Sample its clock
# so hit-stop also freezes descent. Land before the finisher cancel gate.
func _advance_katana_drop() -> void:
    var t := clampf(float(rig.call("get_clip_time")) / SERA_SCRIPT.KATANA_TOUCHDOWN, 0.0, 1.0)
    player.position.y = katana_drop_y * (1.0 - t * t)
    if t < 1.0:
        return
    _land_during_attack()

# 攻撃の途中で床に着いた。動きは切りかえずに、空中の扱いだけを終える。
func _land_during_attack() -> void:
    player.velocity.y = 0.0
    passive_fall_velocity = 0.0
    if jump_active:
        rig.call("land_during_attack")
        jump_active = false
        jump_elapsed = 0.0
        jump_horizontal_velocity = Vector3.ZERO
        jump_fall_after_action = false
        jump_fall_elapsed = 0.0
        jump_fall_start_height = 0.0
        jump_fall_duration = 0.0

# フロウは追尾が尽きても振る。命中は各打点で _check_arms_contact が判定する。
func _end_short_dash() -> void:
    if _flow_approaching():
        _start_strike()
    else:
        _cancel_attack()

func _advance_attack(delta: float) -> void:
    if vespa_chain:
        _advance_vespa(delta)
        return
    if _hammer_equipped():
        _advance_hammer_dive(delta)
    match combat_state:
        CombatState.MELEE_APPROACH:
            if rig.call("melee_approach_last_key_reached"):
                if _distance_to_attack_target_surface(player.position) <= MELEE_SURFACE_REACH:
                    _start_strike()
                else:
                    rig.call("hold_melee_approach_last_pose")
                    melee_boost_elapsed = 0.0
                    combat_state = CombatState.DASH
        CombatState.DASH:
            # Booster duration caps the MOVING portion of normal melee boost;
            # the preceding authored approach animation stays unchanged.
            if _distance_to_attack_target_surface(player.position) <= MELEE_SURFACE_REACH:
                _start_strike()
                return
            var maximum_duration: float = maxf(0.01,
                float(part_stats.get("melee_boost_duration", MELEE_BOOST_DEFAULT_DURATION)))
            if _arms_equipped():
                # 1段目を遠くから出せるコンボは、近づく時間が長い
                maximum_duration *= float(_arms().combo().get("chase", 1.0))
            var boost_dt: float = COMBAT_FLOW.tracking_slice(
                delta, melee_boost_elapsed, maximum_duration)
            if boost_dt <= 0.0:
                _end_short_dash()
                return
            if not _advance_homing_toward_target(boost_dt, MELEE_SURFACE_REACH):
                _end_short_dash()
                return
            melee_boost_elapsed += boost_dt
            if _distance_to_attack_target_surface(player.position) <= MELEE_SURFACE_REACH:
                _start_strike()
            elif melee_boost_elapsed >= maximum_duration - 0.00001:
                _end_short_dash()
        CombatState.BACK_KICK_TRACK:
            # Share the actual Bash homing function, target, EN and collisions.
            var kick_dt: float = COMBAT_FLOW.tracking_slice(
                delta, back_kick_track_elapsed, BASH_TRACK_SECONDS)
            if _distance_to_attack_target_surface(player.position) > BASH_REACH:
                if kick_dt > 0.0 and not _advance_homing_toward_target(kick_dt, BASH_REACH):
                    _cancel_attack()
                    return
                back_kick_track_elapsed += kick_dt
            if _distance_to_attack_target_surface(player.position) <= BASH_REACH:
                combat_state = CombatState.IDLE
                back_kick_track_elapsed = 0.0
                if not _start_back_somersault():
                    rig.call("finish_attack", false)
            elif back_kick_track_elapsed >= BASH_TRACK_SECONDS - 0.00001:
                # Match Bash: abort if the target escaped the homing window.
                _cancel_attack()
        CombatState.BASH_TRACK:
            # Chase for up to 0.2s while the authored Bash windup ping-pongs.
            # Launch immediately on reaching range, including on frame 0.
            if _distance_to_attack_target_surface(player.position) <= BASH_REACH:
                _launch_bash_after_tracking()
                return
            var track_dt: float = COMBAT_FLOW.tracking_slice(
                delta, bash_track_elapsed, BASH_TRACK_SECONDS)
            if track_dt > 0.0:
                # EN exhaustion prevents displacement but the target can move
                # into range during the remaining windup time.
                _advance_homing_toward_target(track_dt, BASH_REACH)
                bash_track_elapsed += track_dt
            if _distance_to_attack_target_surface(player.position) <= BASH_REACH:
                _launch_bash_after_tracking()
            elif bash_track_elapsed >= BASH_TRACK_SECONDS - 0.00001:
                _cancel_attack()
        CombatState.STRIKE_TRACK:
            # Same windup chase for second/third melee, 0.2s each.
            if _distance_to_attack_target_surface(player.position) <= MELEE_SURFACE_REACH:
                _launch_followup_strike()
                return
            var follow_dt: float = COMBAT_FLOW.tracking_slice(
                delta, followup_track_elapsed, FOLLOWUP_TRACK_SECONDS)
            if follow_dt > 0.0:
                _advance_homing_toward_target(follow_dt, MELEE_SURFACE_REACH)
                followup_track_elapsed += follow_dt
            if _distance_to_attack_target_surface(player.position) <= MELEE_SURFACE_REACH:
                _launch_followup_strike()
            elif followup_track_elapsed >= FOLLOWUP_TRACK_SECONDS - 0.00001:
                _cancel_attack()
        CombatState.STRIKE:
            if _heavy_equipped():
                if str(rig.get("current_clip")) != _active_strike_clip(strike_index):
                    _cancel_attack()
                    return
                if _arms_equipped() and not (_is_strike_finisher() and (bash_queued or buffered_side_kick_side != 0)):
                    _advance_arms(delta)
                    return
                _heavy_pursuit(delta)
            elif _katana_second_active():
                _advance_katana_drop()
                if not strike_did_hit:
                    _advance_homing_toward_target(delta, KATANA_DROP_STOP, false)
            # Continue homing during the actual blade swing until a hit is
            # confirmed (or the authored clip finishes). This is separate
            # from the pre-strike time cap and avoids misses on moving bosses.
            elif not strike_did_hit:
                # 標的が下がり続けても刃が届く所まで詰める。ENを使うのは、射程の外から追う時だけ。
                var hold_distance := _distance_to_attack_target_surface(player.position)
                var stop_distance: float = MELEE_SURFACE_REACH
                if COMBAT_FLOW.normal_followup_reposition(strike_index, _katana_equipped(), 0.0, MELEE_SURFACE_REACH):
                    stop_distance = COMBAT_FLOW.FOLLOWUP_CLOSE_STOP
                elif strike_index == 0 and not _lance_equipped():
                    stop_distance = FIRST_CLOSE_STOP
                _advance_homing_toward_target(delta, stop_distance, hold_distance > MELEE_SURFACE_REACH)
            # Stage 3 alone can cancel into a RESERVED flick 0.05s after
            # its authored 15/24s swing-through. Do not unlock ordinary
            # Melee1 here: without a flick, the full 0.83333s clip runs.
            if _is_strike_finisher() \
                    and float(rig.call("get_clip_time")) >= _melee3_flick_cancel_time() \
                    and (bash_queued or buffered_side_kick_side != 0):
                if not strike_did_hit:
                    _check_strike_contact()
                    if hit_stop_remaining > 0.0:
                        return
                if bash_queued:
                    _start_bash()
                else:
                    _finish_strike_and_release_queued_kick()
                return
            # Existing Melee1 -> Melee2 -> Melee3 TAP progression is untouched.
            if (combo_queued and strike_index < _strike_stage_count() - 1
                    and float(rig.call("get_clip_time")) >= _strike_cancel_time(strike_index)):
                if not strike_did_hit:
                    _check_strike_contact()
                    if hit_stop_remaining > 0.0:
                        return
                _start_strike(strike_index + 1)
                return
            if rig.call("clip_finished", _active_strike_clip(strike_index)):
                # A frame skip can jump over contact: sample it before exit.
                if not strike_did_hit:
                    _check_strike_contact()
                    if hit_stop_remaining > 0.0:
                        return
                _finish_strike_and_release_queued_kick(true)
        CombatState.BASH:
            # Follow the moving target during the actual shield impact too.
            if not bash_did_hit:
                _advance_homing_toward_target(delta, BASH_REACH)
            _check_bash_contact()
            if hit_stop_remaining > 0.0:
                return
            if rig.call("clip_finished", "Bash"):
                if bash_combo_queued:
                    _start_strike(0)
                    return
                bash_loop_window_remaining = BASH_LINK_SECONDS
                combat_state = CombatState.IDLE
                rig.call("finish_attack", false)

func _screen_drag_to_ground(screen_drag: Vector2) -> Vector3:
    if screen_drag.length_squared() < 0.000001:
        return Vector3.ZERO
    # Camera/scene state remains owned by main; pure XZ projection is separate.
    return MOVEMENT_MATH.screen_drag_to_ground(
        screen_drag, camera.global_transform.basis)



func _tick_combo_window_timers(delta: float) -> void:
    # The queued-input windows advance before guard and attack input.
    bash_followup_window_remaining = COMBAT_TIMERS.remaining_after_delta(
        bash_followup_window_remaining, delta)
    bash_loop_window_remaining = COMBAT_TIMERS.remaining_after_delta(
        bash_loop_window_remaining, delta)
    if kick_debug_remaining > 0.0:
        kick_debug_remaining = COMBAT_TIMERS.remaining_after_delta(
            kick_debug_remaining, delta)
        if kick_debug_remaining == 0.0:
            _refresh_step_status_ui()


func _tick_target_recovery_timers(delta: float) -> void:
    # Stagger recovers AFTER EN/SH but BEFORE enemy fire eligibility.
    # Reaching zero on this tick also starts decaying the stagger meter.
    stagger_remaining = COMBAT_TIMERS.remaining_after_delta(
        stagger_remaining, delta)
    part_break_remaining = COMBAT_TIMERS.remaining_after_delta(
        part_break_remaining, delta)
    stagger_value = COMBAT_TIMERS.stagger_after_countdown(
        stagger_value, stagger_remaining, delta, 3.0 if _bittaran_tuned() else 8.0)




# Gravity only applies while no committed aerial/melee animation owns Y.
# It deliberately ignores enemy tops: the training floor is Y=0.
func _resolve_passive_vertical_motion(delta: float, before_collision_y: float,
        action_owns_height: bool) -> void:
    if action_owns_height:
        passive_fall_velocity = 0.0
        return
    # move_and_slide() can recover a horizontally moving capsule *upward*
    # out of a leg box, even with zero vertical velocity.
    player.position.y = maxf(0.0, before_collision_y)
    if player.position.y > 0.00001:
        passive_fall_velocity = minf(40.0,
            passive_fall_velocity + JUMP_GRAVITY * maxf(delta, 0.0))
        player.position.y = maxf(0.0,
            player.position.y - passive_fall_velocity * maxf(delta, 0.0))
    else:
        player.position.y = 0.0
    if player.position.y <= 0.00001:
        player.position.y = 0.0
        passive_fall_velocity = 0.0


func _finalize_target_pose(_delta: float) -> void:
    # Boss-specific contact IK must finish after root motion/bob and before
    # collisions, attacks and AUTO sample the visible part geometry.
    pass


func _stop_player_audio() -> void:
    _se.clear()
    _player_prev.clear()
    thruster_audio.call("stop_immediately")


func _physics_process(delta: float) -> void:
    var motion_dt := _contact_impact.physics_delta(delta)
    if motion_dt > 0.0:
        _advance_combat_frame(motion_dt)
    if _returning_to_nexus:
        _stop_player_audio()
    elif _se.active:
        _player_se_tick(delta)


func _advance_combat_frame(delta: float) -> void:
    _update_equipped_collision_height()
    _tick_training_ko(delta)
    if training_ko_remaining > 0.0:
        if thruster_audio != null:
            thruster_audio.call("update_audio", delta, false, false)
        if state_label != null:
            state_label.text = "SERA KO / RESTART %.1fs" % training_ko_remaining
        _tick_resources(delta)
        _tick_energy_out_wave(delta)
        return
    # 技の進行と接触判定は同じ刻み。セラ・カメラ・戦闘時計には掛けない。
    var enemy_delta: float = delta * _boss_tune.tempo if _boss_tune != null else delta
    _advance_target_motion(enemy_delta)
    # An interpolated target must not update its bob inside _process().
    if hit_stop_remaining <= 0.0:
        elapsed += delta
        target.position.y = TARGET_BASE_HEIGHT + sin(elapsed * 1.4) * 0.07
    # The boss bob is purely visual vertically. A rising leg collider can
    # otherwise carry the capsule upward as a moving platform.
    target_collider.position.y = TARGET_BASE_HEIGHT - target.position.y
    _finalize_target_pose(enemy_delta)
    _tick_combo_window_timers(delta)
    _tick_chain(delta)
    _tick_action_buffers()
    _update_guard_hold()
    _hold_stick()
    if guard_active and bool(part_stats.get("energy_shield", false)):
        if energy_exhausted or not _spend_energy(6.0 * delta):
            # Energy-backed guards must not become free while EN is locked.
            _set_guard(false)
    _tick_resources(delta)
    _tick_energy_out_wave(delta)
    _tick_target_recovery_timers(delta)
    # When the training cube is at zero HP, suspend its firing cycle.
    _update_enemy_fire_eligibility()
    # The authored 0.16667s reaction runs while the body moves. Only regain
    # control when BOTH the animation and short physical knockback are done.
    if guard_break_remaining > 0.0:
        guard_break_remaining = COMBAT_TIMERS.remaining_after_delta(guard_break_remaining, delta)
    # 飛ばされて倒れている間は、敵の脚に追い付かれても横へ押し出されず、攻撃の方向へ飛び切る
    player.collision_mask = 0 if damage_reaction_active and damage_blow in [Blowback.BLOW, Blowback.FALL] else TARGET_COLLISION_LAYER
    if damage_reaction_active:
        _advance_damage_knockback(delta)
        if guard_break_remaining <= 0.0 and down_remaining <= 0.0 and damage_knockback_elapsed >= _damage_knockback_seconds() and rig != null and bool(rig.call("damage_finished")):
            if damage_blow == Blowback.FALL:
                # 規定回数まで受けた時は、前からの決まりどおり、立ち直る時にENとシールドが満タンに戻る
                energy = TEST_EN_MAX
                shield = TEST_SH_MAX
                energy_exhausted = false
                energy_recovery_pause = 0.0
                shield_recovery_pause = 0.0
            damage_reaction_active = false
            damage_knockback_direction = Vector3.ZERO
            rig.call("finish_damage", gesture_active and direction_input.length_squared() > 0.000001)
            if jump_active:
                rig.call("resume_jump_fall")
    var running: bool = direction_input.length() > 0.001
    var stepping_this_frame: bool = step_active
    var jumping_this_frame: bool = jump_active
    var somersault_this_frame: bool = back_somersault_active
    var landing_this_frame: bool = landing_active
    # Snapshot before _advance_side_step() can finish the step on this frame.
    close_step_camera_this_frame = stepping_this_frame and step_close_camera
    var step_side_this_frame: int = step_side
    var kick_side_this_frame: int = side_kick_side
    var step_flick_this_frame: Vector2 = step_flick_direction
    if step_active:
        _advance_side_step(delta)
    if back_somersault_active:
        _advance_back_somersault(delta)
    if jump_active:
        _advance_jump(delta)
    if landing_this_frame:
        # Begin counting only from the first frame AFTER ground contact.
        _advance_landing(delta)
    vespa_sliding = false
    if combat_state != CombatState.IDLE:
        if running and gesture_max_travel > TAP_MAX_TRAVEL and not _swing_locked() and not _arms_keeps_drag() \
                and not (bash_flick_candidate or side_kick_flick_candidate):
            _leave_attack_by_moving()
        elif hit_stop_remaining <= 0.0:
            _advance_attack(delta)
    var before_slide_y: float = player.position.y
    if rig != null and (damage_reaction_active or stepping_this_frame or jumping_this_frame or landing_this_frame or somersault_this_frame or back_somersault_active or landing_active or combat_state != CombatState.IDLE):
        rig.call("cancel_v107_locomotion")
    if damage_reaction_active:
        # Freeze player input while physical knockback is applied above;
        # keep collision recovery available even in the damage state.
        player.velocity = Vector3.ZERO
        player.move_and_slide()
    elif PHYSICS_FRAME.flight_owns_displacement(
            jumping_this_frame, landing_this_frame, somersault_this_frame,
            back_somersault_active, landing_active):
        # Any committed flight or landing owns displacement; no RUN tick
        # can interrupt the somersault on its first or final physics frame.
        player.velocity = Vector3.ZERO
    elif combat_state == CombatState.IDLE and not stepping_this_frame:
        # Keep v9 camera-relative input and choose animation relative to the
        # target-facing character, not to the camera or the screen.
        var world_move: Vector3 = _screen_drag_to_ground(direction_input) if running else Vector3.ZERO
        var maximum: float = run_speed_now()
        var wanted_velocity: Vector3 = world_move * maximum * _run_tilt(world_move.length())
        var applied_velocity: Vector3 = wanted_velocity
        if rig != null:
            var target_forward: Vector3 = _locked_target_facing_direction()
            applied_velocity = rig.call("v107_move_velocity", wanted_velocity, maximum, delta, false)
            var pose_forward: Vector3 = rig.call("v107_visual_forward", target_forward)
            var local_run_direction: Vector2 = MOTION_DIRECTION.local_run_direction(
                applied_velocity, pose_forward, -player.global_transform.basis.z)
            var show_moving_pose: bool = applied_velocity.length_squared() > 0.0025
            rig.call("set_moving", show_moving_pose, false, local_run_direction, false)
        player.velocity = applied_velocity
        player.move_and_slide()
        if rig != null:
            # Visual gait follows collision-resolved horizontal speed, never drives physics.
            var actual: Vector3 = player.get_real_velocity()
            rig.call("set_run_gait_speed", Vector3(actual.x, 0.0, actual.z).length())
    elif not stepping_this_frame and combat_state != CombatState.DASH \
            and combat_state != CombatState.BASH_TRACK and combat_state != CombatState.STRIKE_TRACK \
            and combat_state != CombatState.BACK_KICK_TRACK:
        # Even with no input, resolve any pre-existing body penetration.
        player.velocity = Vector3.ZERO
        player.move_and_slide()
    # Restore ground Y after body collision recovery, or let an already
    # elevated player descend at the physical gravity rate after actions.
    _resolve_passive_vertical_motion(delta, before_slide_y,
        PHYSICS_FRAME.flight_owns_displacement(
            jumping_this_frame, landing_this_frame, somersault_this_frame,
            back_somersault_active, landing_active)
        or stepping_this_frame or combat_state != CombatState.IDLE)
    # Ignore upward collision recovery during WR03 descent and planted hold.
    if _katana_second_active():
        player.position.y = before_slide_y
    # 大きな敵に密着したまま攻撃すると、重なりの解消で体が床下へ押される。どの武器でも床で止める
    if player.position.y < 0.0:
        player.position.y = maxf(before_slide_y, 0.0)
    # Sample actual collision-resolved displacement, including curved steps.
    # Steps move by move_and_collide(), not by player.velocity.
    blur_velocity = PHYSICS_FRAME.displacement_velocity(
        player.global_position, blur_last_player_position, delta)
    vespa_skid.display_slide(vespa_chain and vespa_sliding and not jump_active
        and not landing_active and not damage_reaction_active, delta)
    blur_last_player_position = player.global_position
    if player_floor_mark != null:
        player_floor_mark.position = Vector3(player.position.x, -0.026, player.position.z)
    blur_step_this_physics_frame = stepping_this_frame and not damage_reaction_active
    # Free RUN never emits propulsion afterimages; STEP retains them.
    blur_active_this_physics_frame = blur_step_this_physics_frame
    # The paired SERA->BODY rays still determine AUTO candidates. Lock
    # selection never depends on the SERA body's displayed facing.
    # Keep a locked ID across the whole combo and its input windows.
    var aim: Vector3 = Vector3.ZERO
    if target_parts != null:
        var combo_held: bool = _combo_lock_retention_active()
        var locked_part_broken: bool = (
            not locked_target_part_id.is_empty()
            and not bool(target_parts.call("is_targetable", locked_target_part_id)))
        if not combo_held:
            if not manual_part_lock_active or locked_part_broken:
                # No AUTO delay: change to the current paired-ray candidate
                # in this tick after the committed combo has finished.
                # MANUAL and broken-part fallback retain their own gates.
                _acquire_stable_camera_part(delta, locked_part_broken)
                if locked_part_broken:
                    manual_part_lock_active = not auto_lock_enabled
            elif locked_part_broken:
                locked_target_part_id = ""
                manual_part_lock_active = not auto_lock_enabled
        else:
            # Keep the current lock through the full combo and follow-up
            # windows even though ordinary AUTO now changes immediately.
            auto_lock_pending_part = ""
            auto_lock_pending_elapsed = 0.0
    # SERA's collision root looks at the SELECTED part's horizontal
    # direction (BODY center when BODY is locked). Evaluate this after
    # the AUTO switch so heading and reticle agree in the same tick.
    aim = _locked_target_facing_direction()
    if aim.length_squared() > 0.000001:
        # look_at() は直前の拡大率を掛け直すので、毎コマ呼ぶと丸め誤差が積もり、
        # 足の補間が「正規化されていない」と失敗する。向きだけを新しく作る。
        var facing := Basis.looking_at(aim, Vector3.UP)
        if damage_reaction_active and not damage_blow.is_empty():
            # 受けた瞬間に狙う部位が替わっても、倒れる途中の体を1コマで振り向かせない
            var left: float = wrapf(facing.get_euler().y - player.global_basis.get_euler().y, -PI, PI)
            var most: float = BLOW_TURN_SPEED * delta
            facing = Basis(Vector3.UP, player.global_basis.get_euler().y + clampf(left, -most, most))
        player.global_basis = facing
    # Supply the actual lock point, not the body yaw. The head may be offset
    # from the collision root, especially when strafing near a selected leg.
    if rig != null:
        var head_aim: Vector3 = Vector3.ZERO
        if is_instance_valid(target):
            head_aim = target.global_position
            if target_parts != null and not locked_target_part_id.is_empty() \
                    and bool(target_parts.call("has_part", locked_target_part_id)):
                head_aim = target_parts.call("get_part_aim_world", locked_target_part_id)
        rig.call("set_locomotion_head_target", head_aim, is_instance_valid(target))
        rig.call("set_strike_target", _strike_target_box() if is_instance_valid(target) else AABB(), is_instance_valid(target))
        if _arms_equipped():
            var drift := player.global_basis.inverse() * (arms_float_velocity / ARMS_FLOAT_SPEED) if _arms_floating() else Vector3.ZERO
            _arms().fly(Vector2(drift.x, -drift.z), delta, _arms_floating())
    # v311: physical travel is the committed screen vector, while the pose
    # continuously follows current locked-target forward. A target switch
    # can smoothly rebase the animation without changing displacement.
    # Side-kick uses its own authored clip/orbit and stays independent.
    if stepping_this_frame and rig != null and step_linear_fallback:
        var committed_world_step: Vector3 = Vector3(
            step_linear_offset.x, 0.0, step_linear_offset.y)
        rig.call("update_omni_step_direction", _step_motion_direction(
            committed_world_step, step_flick_this_frame), delta)
    # The shared FX contracts still accept boost flags; free movement never sets them.
    var boost_exhaust: bool = false
    var boost_pose_exhaust: bool = false
    var tracking_exhaust: bool = (
        combat_state == CombatState.DASH
        or combat_state == CombatState.BASH_TRACK
        or combat_state == CombatState.BACK_KICK_TRACK
        or combat_state == CombatState.STRIKE_TRACK
        or (combat_state == CombatState.STRIKE and not strike_did_hit)
        or (combat_state == CombatState.BASH and not bash_did_hit))
    # When a wall prevents a chase, do not display a false pursuing jet.
    # This movement-only condition is also the source for the acceleration
    # burst; it must NOT suppress the ordinary exhaust during a sword swing.
    tracking_exhaust = (tracking_exhaust
        or (back_somersault_active and not back_somersault_hit_checked)
        or (side_kick_active and step_elapsed < BASH_TRACK_SECONDS)) \
        and blur_velocity.length_squared() > 0.04
    # v284: Bash and all kicks share the three normal strikes' continuous
    # exhaust across homing, hit-stop and final follow-through. No chase-only
    # special-case remains for Bash.
    # WR03 cuts both pursuit and sustained emission from windup onward.
    # homing, strike, contact and full authored follow-through. The same
    # stable rearward nozzle is used whenever a swing has little velocity.
    var normal_melee_exhaust: bool = (
        combat_state == CombatState.MELEE_APPROACH
        or combat_state == CombatState.DASH
        or combat_state == CombatState.STRIKE_TRACK
        or combat_state == CombatState.STRIKE
        or combat_state == CombatState.BASH_TRACK
        or combat_state == CombatState.BASH
        or combat_state == CombatState.BACK_KICK_TRACK)
    var normal_kick_exhaust: bool = (kick_side_this_frame != 0
        or somersault_this_frame)
    var normal_attack_exhaust: bool = normal_melee_exhaust or normal_kick_exhaust
    if combat_state == CombatState.STRIKE and _heavy_equipped():
        var f := _heavy_frame()
        if _arms_equipped():
            normal_attack_exhaust = f < _arms_last_hit() + 4.0 or _arms_floating()
        elif _claw_equipped():
            normal_attack_exhaust = f < ClawArms.Poses.HIT[strike_index] + 4.0
        elif _hammer_equipped():
            normal_attack_exhaust = f < Hammer.Poses.HIT[strike_index] + 4.0
        else:
            normal_attack_exhaust = f >= HeavySword.BOOST[strike_index] and f < HeavySword.FOLLOW[strike_index]
        tracking_exhaust = tracking_exhaust and normal_attack_exhaust
    if _katana_second_active():
        tracking_exhaust = false
        normal_attack_exhaust = false
    var exhaust_on: bool = PHYSICS_FRAME.exhaust_allowed(
        damage_reaction_active, jump_active, landing_active, guard_active,
        energy_exhausted, boost_exhaust, boost_pose_exhaust,
        stepping_this_frame, tracking_exhaust, normal_attack_exhaust)
    # A short visual burst marks the *start* of high acceleration. STEP can
    # use move_and_collide() (not player.velocity); a homing attack must have
    # actual displacement before emitting, avoiding false wall-blocked jets.
    # Repeated strike/bash homing phases can restart a new flare when the
    # tracking state changes. Do not retrigger every physics frame.
    var tracking_accel_state: int = combat_state if tracking_exhaust else -1
    if combat_state == CombatState.STRIKE and _arms_equipped() and (_arms().combo().has("calm") or (strike_index > 0 and not _arms_info().has("derive"))):
        tracking_accel_state = -1  # 段の間の小さな詰めでは、加速の光を出し直さない。calm の武器は、1段目の振りの間も出さない
    # Launch backflip with the existing one-shot acceleration flare.
    var new_somersault_burst: bool = (somersault_this_frame
        and back_somersault_launched and not thruster_accel_previous_somersault)
    var acceleration_burst: bool = PHYSICS_FRAME.acceleration_burst(
        exhaust_on, stepping_this_frame, thruster_accel_previous_step,
        new_somersault_burst, tracking_accel_state,
        thruster_accel_previous_tracking_state)
    thruster_accel_previous_step = stepping_this_frame
    thruster_accel_previous_somersault = somersault_this_frame and back_somersault_launched
    thruster_accel_previous_tracking_state = tracking_accel_state
    var requested_boost: Vector3 = Vector3.ZERO
    var direction_of_exhaust: Vector3 = MOTION_DIRECTION.exhaust_direction(
        blur_velocity, boost_pose_exhaust, running, requested_boost,
        thruster_presentation.held_boost_exhaust_direction, somersault_this_frame,
        back_somersault_launched, back_somersault_direction,
        normal_attack_exhaust, tracking_exhaust, stepping_this_frame,
        player.global_transform.basis.z)
    # Preserve the actor-relative backward priority and the camera-left
    # down/right fan, including its diagonal blend back toward world DOWN.
    var intended_boost: Vector3 = Vector3.ZERO
    var backstroke_weight: float = NOZZLE_STEERING.backstroke_weight(
        stepping_this_frame, step_linear_fallback, step_linear_offset,
        step_flick_this_frame, step_side_this_frame, STEP_BACK,
        somersault_this_frame, back_somersault_launched,
        boost_exhaust, boost_pose_exhaust, intended_boost,
        player.global_transform.basis.z, thruster_presentation.held_boost_backstroke_weight)
    var leftward_weight: float = NOZZLE_STEERING.leftward_weight(
        stepping_this_frame, step_flick_this_frame, step_side_this_frame,
        boost_exhaust or boost_pose_exhaust, direction_input)
    var screen_right: Vector3 = Vector3.ZERO
    if exhaust_on and leftward_weight > 0.0:
        screen_right = _screen_drag_to_ground(Vector2.RIGHT).normalized()
    var left_sector_world: Vector3 = NOZZLE_STEERING.left_sector_direction(
        exhaust_on, leftward_weight, screen_right, backstroke_weight)
    thruster_presentation.update(rig, exhaust_on,
        direction_of_exhaust, delta, backstroke_weight, left_sector_world,
        acceleration_burst, normal_attack_exhaust,
        boost_pose_exhaust, running, boost_exhaust)
    # Keep 01 continuous across full STEP and all homing attacks.
    # Only the existing one-frame acceleration flare triggers 13-1,
    # including STEP, melee pursuit, bash and follow-up pursuit.
    if thruster_audio != null:
        thruster_audio.call("update_audio", delta, exhaust_on,
            acceleration_burst)
    _update_melee_lock_marker()  # Update after player movement and auto-approach.
    # The idle HUD shows lateral step speed; equipment changes still refresh it.
    if not step_active and step_status_label != null and step_status_label.is_visible_in_tree():
        var next_speed_label: String = NUMERIC_HUD.step_speed_text(
            step_speed_current, false, STEP_SPEED,
            float(part_stats.get("step_speed_mult", 1.0)))
        if step_status_label.text != next_speed_label:
            _refresh_step_status_ui()
    if floor_stage != null:
        floor_stage.position = Vector3(
            roundf(player.position.x / 4.0) * 4.0,
            0.0,
            roundf(player.position.z / 4.0) * 4.0
        )
    _refresh_combat_state_hud(
        running, stepping_this_frame, kick_side_this_frame,
        step_flick_this_frame, step_side_this_frame, somersault_this_frame,
        landing_this_frame, jumping_this_frame)


func _refresh_combat_state_hud(running: bool, stepping_this_frame: bool,
        kick_side_this_frame: int, step_flick_this_frame: Vector2,
        step_side_this_frame: int, somersault_this_frame: bool,
        landing_this_frame: bool, jumping_this_frame: bool) -> void:
    # The old telemetry remains for compatibility but is never drawn.
    if state_label == null or not state_label.is_visible_in_tree():
        return
    # Keep original exclusive priority: invulnerability -> guard break ->
    # damage/guard -> dedicated kicks -> jump/step -> normal combat/locomotion.
    # Reading the rig's clip names remains lazy (only the selected status).
    if _knockdown_safe():
        state_label.text = "DOWN / INVULNERABLE"
    elif guard_break_remaining > 0.0:
        state_label.text = "GUARD BREAK  %d/%d" % [
            guard_break_hits, int(part_stats.get("down_hits", 3))]
    elif damage_reaction_active:
        state_label.text = "DAMAGE  |  Damageknock"
    elif guard_active:
        state_label.text = COMBAT_HUD_TEXT.guard_label(
            bool(rig.call("guard_reaction_playing")))
    elif back_somersault_active or somersault_this_frame:
        state_label.text = COMBAT_HUD_TEXT.somersault_label(
            back_somersault_has_authored_clip)
    elif landing_this_frame or landing_active:
        state_label.text = COMBAT_HUD_TEXT.landing_label(landing_from_somersault)
    elif jumping_this_frame and combat_state == CombatState.IDLE and not stepping_this_frame:
        state_label.text = COMBAT_HUD_TEXT.jump_label(jump_fall_after_action)
    elif stepping_this_frame:
        state_label.text = COMBAT_HUD_TEXT.step_label(
            kick_side_this_frame, step_flick_this_frame, step_side_this_frame)
    else:
        match combat_state:
            CombatState.MELEE_APPROACH:
                state_label.text = "MELEE APPROACH  |  meleeboost"
            CombatState.DASH:
                state_label.text = COMBAT_HUD_TEXT.dash_label(
                    float(part_stats.get("melee_boost_speed", MELEE_BOOST_DEFAULT_SPEED)),
                    melee_boost_elapsed,
                    float(part_stats.get("melee_boost_duration", MELEE_BOOST_DEFAULT_DURATION)))
            CombatState.STRIKE:
                var count: int = _strike_stage_count()
                var clip: String = ""
                if buffered_side_kick_side == 0:
                    clip = _active_strike_clip(strike_index)
                state_label.text = COMBAT_HUD_TEXT.strike_label(
                    strike_index, count, buffered_side_kick_side, clip)
            CombatState.BACK_KICK_TRACK:
                state_label.text = COMBAT_HUD_TEXT.back_kick_track_label(
                    back_kick_track_elapsed, BASH_TRACK_SECONDS)
            CombatState.BASH_TRACK:
                state_label.text = COMBAT_HUD_TEXT.bash_track_label(
                    bash_track_elapsed, BASH_TRACK_SECONDS)
            CombatState.STRIKE_TRACK:
                state_label.text = COMBAT_HUD_TEXT.strike_track_label(
                    strike_index, followup_track_elapsed, FOLLOWUP_TRACK_SECONDS)
            CombatState.BASH:
                state_label.text = "SHIELD BASH  |  Bash"
            _:
                if running:
                    state_label.text = COMBAT_HUD_TEXT.run_label(
                        str(rig.call("get_run_dominant_clip")))
                else:
                    state_label.text = "WAIT  |  Wait_motion"

func _process(delta: float) -> void:
    if bird_motion_source_label != null and rig != null:
        var motion_source: String = str(rig.call("get_bird_r71_status"))
        bird_motion_source_label.visible = not motion_source.is_empty()
        if bird_motion_source_label.text != motion_source:
            bird_motion_source_label.text = motion_source
    # At 90-120Hz render vs 60Hz physics, current tick positions alternate
    # between stale and new values. Follow what the interpolated actors show.
    camera_player_render_position = player.get_global_transform_interpolated().origin
    camera_target_render_position = target.get_global_transform_interpolated().origin
    _update_lock_line_visuals()
    # Elapsed training time stays in the active profile until an explicit SAVE.
    _record_sera_save("record_training_time", [delta])
    _record_sera_save("record_game_time", [delta])
    _advance_projectile_hit_overlay(delta)
    # rig がスミアを更新した後、命中と停止を処理する。
    # The rig (priority -1) sampled this interval before this parent.
    _contact_impact.advance(delta)
    _molten_cuts.advance(delta, rig, combat_state == CombatState.STRIKE, BLADE_THICKNESS)
    var hit_stop_at_frame_start: bool = hit_stop_remaining > 0.0
    var heavy_active := combat_state == CombatState.STRIKE and _heavy_equipped()
    var arms_active := heavy_active and _arms_equipped()
    # 剣の弧は生成しない。拳・槍・爪・道具の専用演出だけを残す。
    var cut_key := _active_strike_clip(strike_index).trim_prefix("Claw_0_") if arms_active else ""
    if arms_arc != null:
        if arms_active and not preload("res://scripts/sera_sword_cuts.gd").owns(_arms().style(), cut_key):
            if not hit_stop_at_frame_start:
                arms_arc.draw_edges(_active_strike_clip(strike_index), _arms_info(), _arms().style(), _heavy_frame(), {
                    "R": rig.call("get_claw_tip_lines", "R"), "L": rig.call("get_claw_tip_lines", "L")})
        elif arms_arc.visible:
            arms_arc.clear_arc()
    var claw_active := heavy_active and _claw_equipped() and not arms_active
    var hammer_active := heavy_active and _hammer_equipped()
    if claw_arc != null:
        if claw_active and not HandSlots.BLADE_ARMS.values().has(str(rig.call("get_equipment_selection", "weapon_r"))):
            if not hit_stop_at_frame_start:
                claw_arc.draw_claws(strike_index, _heavy_frame(), {
                    "R": rig.call("get_claw_tip_lines", "R"), "L": rig.call("get_claw_tip_lines", "L")})
        elif claw_arc.visible:
            claw_arc.clear_arc()
    if hammer_arc != null:
        if hammer_active:
            if not hit_stop_at_frame_start:
                hammer_arc.draw_arc(strike_index, _heavy_frame(), rig.call("get_blade_world_segment"))
        elif hammer_arc.visible:
            hammer_arc.clear_arc()
    if not heavy_active and not vespa_chain and sword_trail != null and combat_state == CombatState.STRIKE and not hit_stop_at_frame_start and sword_trail.sampling_lance():
        var blade_for_trail: PackedVector3Array = rig.call("get_blade_world_segment")
        if blade_for_trail.size() == 2:
            sword_trail.call("sample_swing", blade_for_trail[0], blade_for_trail[1],
                float(rig.call("get_clip_time")), delta)
    if hit_stop_at_frame_start:
        hit_stop_remaining = maxf(0.0, hit_stop_remaining - delta)
        if hit_stop_remaining == 0.0:
            rig.call("set_combat_paused", false)
    elif combat_state == CombatState.STRIKE:
        _check_strike_contact()
    if sword_trail != null:
        sword_trail.call("advance", delta, hit_stop_remaining > 0.0)
    _advance_hit_fx(delta)
    _advance_camera_response_profile(delta)
    if hit_stop_remaining > 0.0:
        _update_visual_torso_screen(delta)
        _update_controller_flick_guide(delta)
        _refresh_angle_debug_overlay()
        _update_target_marker_projection()  # Still track externally moving targets during hit-stop.
        _update_motion_blur(delta)
        _sample_diagnostics(delta)
        return  # Hold target bob and camera for the impact beat.
    # Sample the camera follow focus once per rendered frame. _place_camera
    # and fit searches must all use the same frozen focus for that frame.
    _advance_camera_follow_focus(delta)
    var radial: Vector2 = Vector2(
        camera_player_render_position.x - camera_target_render_position.x,
        camera_player_render_position.z - camera_target_render_position.z
    )
    var separation: float = radial.length()
    camera_zoom.advance(camera, _battle_camera_zoom(), separation, _zoom_feet(), delta)
    # Auto-approach is camera movement, not idle recentering.
    var running: bool = (direction_input.length_squared() > 0.000001
        or combat_state == CombatState.DASH
        or combat_state == CombatState.BASH_TRACK
        or combat_state == CombatState.STRIKE_TRACK
        or (combat_state == CombatState.BASH and not bash_did_hit)
        or (combat_state == CombatState.STRIKE and not strike_did_hit)
        or step_active)
    var bearing: float = camera_yaw
    if separation > 0.08:
        var raw_bearing: float = atan2(radial.x, radial.y)
        if not camera_near_bearing_initialized:
            camera_near_filtered_bearing = raw_bearing
            camera_near_bearing_initialized = true
        # Farther than the overlap zone retain the existing responsive yaw.
        # Close to or crossing the target, do not invert the view in one tick.
        camera_near_filtered_bearing = CAMERA_MATH.stable_near_bearing(
            camera_near_filtered_bearing, raw_bearing, separation, delta)
        bearing = camera_near_filtered_bearing

    # When the player approaches the target, dolly IN smoothly (but stop at
    # a wider close-up than v51). Never crop
    # the rectangular boss: _fit_full_frame() tests all eight outer corners.
    # At longer distances, retain the original standard composition.
    # The close STEP camera retains its own independent angular limit.

    # A combo or committed kick uses a stable combat zoom target while
    # still recovering excess distance from earlier frame-fit expansion.
    # Retain this composition 0.45s after the final blow.
    var active_attack_camera: bool = (
        combat_state != CombatState.IDLE
        or side_kick_active or back_somersault_active
        or landing_active or damage_reaction_active
        or hit_stop_remaining > 0.0)
    if active_attack_camera:
        camera_combat_hold_remaining = CAMERA_COMBAT_YAW_HOLD_SECONDS
    else:
        camera_combat_hold_remaining = maxf(0.0,
            camera_combat_hold_remaining - maxf(delta, 0.0))
    var hold_attack_camera: bool = camera_combat_hold_remaining > 0.0
    var easing: float = 1.0 - exp(-CAMERA_FOLLOW_RATE * delta)
    var zoom_ratio: float = clampf(
        (separation - CAMERA_CLOSE_RANGE) / (CAMERA_FAR_RANGE - CAMERA_CLOSE_RANGE),
        0.0, 1.0
    )
    zoom_ratio = zoom_ratio * zoom_ratio * (3.0 - 2.0 * zoom_ratio)
    var preferred_radius: float = lerpf(
        CAMERA_CLOSE_RADIUS, CAMERA_BASE_RADIUS, zoom_ratio) * CAMERA_DISTANCE_SCALE
    # A requested closer zoom must NEVER override the player-behind-camera
    # safety clearance; frame-fit can also move the camera farther out.
    preferred_radius = maxf(preferred_radius, separation + 2.0)
    # v234: derive near-field dolly speed from the ACTUAL interpolated
    # player-target closing rate. A filtered derivative prevents small physics
    # corrections or input turns from shaking the zoom. This controls only
    # inward movement; outward zoom retains the existing exponential follow.
    var raw_closing_speed: float = 0.0
    if camera_last_separation >= 0.0 and delta > 0.00001:
        raw_closing_speed = clampf(
            (camera_last_separation - separation) / delta,
            0.0, CAMERA_NEAR_DOLLY_MAX_CLOSING_SAMPLE)
    camera_last_separation = separation
    var closing_blend: float = 1.0 - exp(
        -CAMERA_NEAR_DOLLY_SPEED_FILTER_RATE * maxf(delta, 0.0))
    camera_filtered_closing_speed = lerpf(
        camera_filtered_closing_speed, raw_closing_speed, closing_blend)
    camera_near_dolly_weight = clampf(
        (CAMERA_NEAR_DOLLY_BLEND_START - separation) /
        (CAMERA_NEAR_DOLLY_BLEND_START - CAMERA_NEAR_DOLLY_BLEND_FULL),
        0.0, 1.0)
    camera_near_dolly_weight = camera_near_dolly_weight * camera_near_dolly_weight * (
        3.0 - 2.0 * camera_near_dolly_weight)
    var follow_easing: float = easing * 0.9
    if hold_attack_camera:
        # Recover toward a stable combat composition in either direction;
        # a prior forced zoom must not remain latched throughout a combo.
        camera_follow_radius = move_toward(
            camera_follow_radius,
            maxf(preferred_radius, CAMERA_COMBAT_MIN_RADIUS * CAMERA_DISTANCE_SCALE),
            CAMERA_COMBAT_ZOOM_OUT_SPEED * maxf(delta, 0.0))
        camera_dolly_in_speed = 0.0
        camera_filtered_closing_speed = 0.0
    elif camera_follow_radius > preferred_radius and delta > 0.00001:
        var distance_to_preferred: float = camera_follow_radius - preferred_radius
        var old_inward_speed: float = distance_to_preferred * follow_easing / delta
        var near_inward_speed: float = maxf(
            CAMERA_NEAR_DOLLY_SETTLE_SPEED,
            maxf(camera_filtered_closing_speed * CAMERA_NEAR_DOLLY_PLAYER_SPEED_RATIO,
                distance_to_preferred * CAMERA_ZOOM_RECOVERY_RATE))
        var requested_inward_speed: float = lerpf(
            old_inward_speed, near_inward_speed, camera_near_dolly_weight)
        if camera_near_dolly_weight <= 0.00001:
            # Far-field behavior is exactly the original follow equation.
            camera_dolly_in_speed = old_inward_speed
        else:
            # Acceleration/deceleration bounded, with no sign reversal or
            # overshoot even when target movement suddenly stops.
            camera_dolly_in_speed = move_toward(
                camera_dolly_in_speed, requested_inward_speed,
                CAMERA_NEAR_DOLLY_MAX_ACCEL * delta)
        # Exponential gap braking avoids a hard stop at the exact preferred
        # radius, including when input/target motion changes abruptly.
        var gap_stop_speed: float = distance_to_preferred * (
            1.0 - exp(-CAMERA_NEAR_DOLLY_GAP_RATE * delta)) / delta
        camera_dolly_in_speed = minf(camera_dolly_in_speed, gap_stop_speed)
        camera_follow_radius = maxf(
            preferred_radius, camera_follow_radius - camera_dolly_in_speed * delta)
    else:
        camera_follow_radius = lerpf(
            camera_follow_radius, preferred_radius, follow_easing)
        camera_dolly_in_speed = 0.0
    # The normal dolly must not try to erase a forced frame-fit zoom.
    camera_radius = maxf(camera_follow_radius, camera_fit_radius_floor)
    _place_camera()
    # Resolve side ONCE per render, relative to the actual TARGET on screen,
    # before adjusting yaw. Measuring again after yaw creates a feedback
    # loop between the camera and the crossover detector.
    _update_side_from_screen()
    camera_shoulder_mirror = CAMERA_MATH.smooth_shoulder_mirror(
        camera_shoulder_mirror, player_screen_side, delta,
        CAMERA_SHOULDER_MIRROR_RATE)

    var protect_close_step: bool = (close_step_camera_this_frame
        or (close_step_camera_recovery_remaining > 0.0 and not gesture_active))
    # During combos and all side-kick
    # animations DO NOT change camera yaw at all, even during the orbit.
    # Normal 360deg STEP also retains its committed screen camera basis.
    if hold_attack_camera or step_active or close_step_camera_this_frame:
        # Dodge starts with a short fade out of angular response, then the
        # same camera recovers after a brief beat. Combo kicks retain
        # continuous melee tracking, including their orbit and followups.
        if separation > 0.08:
            camera_yaw = _adaptive_camera_yaw(bearing, delta)
        _place_camera()
    elif protect_close_step and separation > 0.08:
        # An ordinary close STEP may gently recover, never with the old
        # frame-by-frame silhouette-search or sudden 45deg corrections.
        camera_yaw = _adaptive_camera_yaw(bearing, delta)
        _place_camera()
    elif running:
        camera_yaw = _adaptive_camera_yaw(bearing, delta)
        _place_camera()
        if not camera_step_recovery_active \
                and separation > CAMERA_COMBAT_VISIBILITY_DISTANCE \
                and absf(camera_shoulder_mirror) >= 0.95:
            _enforce_screen_edge(bearing, delta)
    else:
        # Never snap behind a leg or abruptly switch the camera shoulder
        # after an attack. Use one continuous, low-speed idle follow.
        if separation > 0.08:
            # Hard-leash fallback is kept for damage displacement outside STEP
            # recovery; ordinary idle/side movement never snaps to the target.
            if damage_reaction_active and not camera_step_recovery_active:
                camera_yaw = _stable_shoulder_camera_yaw(bearing, delta)
            else:
                camera_yaw = _adaptive_camera_yaw(bearing, delta)
        _place_camera()
        if not camera_step_recovery_active \
                and separation > CAMERA_COMBAT_VISIBILITY_DISTANCE \
                and absf(camera_shoulder_mirror) >= 0.95:
            _enforce_screen_edge(bearing, delta)

    # Frame protection applies in BOTH modes, but never enforces the gap
    # during drag. This maintains full left-to-right control.
    _fit_full_frame()
    _relax_camera_fit_radius(delta)
    _place_camera()
    _apply_charge_view(delta)

    # Do NOT override depth testing or render priority for the target.
    # If the player stands between the camera and the cube, it is naturally occluded.
    was_running = running
    # Project after final camera placement; one shared render-frame torso
    # sample drives the sector display, swipe input, and angle debug overlay.
    _update_visual_torso_screen(delta)
    _update_controller_flick_guide(delta)
    _refresh_angle_debug_overlay()
    # Always project AFTER the camera's yaw / zoom / framing corrections.
    # This follows both camera movement and a target whose world position changes.
    _update_target_marker_projection()
    _update_motion_blur(delta)
    close_step_camera_recovery_remaining = maxf(
        0.0, close_step_camera_recovery_remaining - delta)
    _sample_diagnostics(delta)


# v288: keep the tracking anchor near SERA, with a short (up to 2m)
# lead toward the target for composition. At long range it translates
# with SERA essentially one-for-one instead of orbiting a stationary boss.
# v334: use the projected SERA-to-actual-LOCK-POINT screen line
# including the selected part's height. 3D yaw stays planar for movement
# and attack tracking, but UI and directional flicks share one 2D axis.
func _visual_torso_screen_point() -> Vector2:
    if visual_torso_screen_initialized:
        return visual_torso_screen
    if camera != null and rig != null:
        return camera.unproject_position(rig.call("get_visible_torso_world"))
    return camera.unproject_position(camera_player_render_position + Vector3.UP * 1.05)


func _update_visual_torso_screen(delta: float) -> void:
    if camera == null or rig == null:
        return
    var torso_world: Vector3 = rig.call("get_visible_torso_world")
    if camera.is_position_behind(torso_world):
        return
    var sample: Vector2 = camera.unproject_position(torso_world)
    # Filter small animated Torso jitter without lagging far-behind teleports
    # or rapid camera crossover. 18Hz critically damps pose micro-movement.
    if not visual_torso_screen_initialized or visual_torso_screen.distance_to(sample) > 160.0:
        visual_torso_screen = sample
        visual_torso_screen_initialized = true
    else:
        visual_torso_screen = visual_torso_screen.lerp(sample,
            1.0 - exp(-18.0 * maxf(delta, 0.0)))


func _projected_sera_facing() -> Vector2:
    if player == null or camera == null or target == null:
        return Vector2.UP
    var torso: Vector3 = camera_player_render_position + Vector3.UP * 1.05
    var fallback: Vector2 = FLICK_DIRECTION_POLICY.projected_lock_forward(
        camera, torso - Vector3.UP * 1.05,
        _locked_target_facing_direction(), gesture_screen_forward)
    var aim: Vector3 = _current_lock_aim_world()
    if camera.is_position_behind(aim):
        return fallback
    # Exactly the visual Torso -> authored lock-aim SCREEN line, including
    # target-part height and perspective. No arbitrary +1.05m actor origin.
    var pixels: Vector2 = camera.unproject_position(aim) - _visual_torso_screen_point()
    return pixels.normalized() if pixels.length_squared() >= 16.0 else fallback


# The same un-clamped authored aim point used by the reticle is the
# destination for both the touch controller and the actual flick classifier.
# The fallback is needed only for the degenerate touch-on-target case, where
# a point-to-point angle does not mathematically exist.
func _touch_to_lock_forward(origin_screen: Vector2) -> Vector2:
    if camera == null or target == null:
        return Vector2.UP
    return FLICK_DIRECTION_POLICY.touch_to_target_forward(
        camera, origin_screen, _current_lock_aim_world(),
        _projected_sera_facing())


# The controller stays visible during attack clips and both follow-up
# windows; readiness comes from exactly the same state gates as input.
# Icons indicate the next ACCEPTED action, not just the current animation.
func _combo_normal_attack_ready() -> bool:
    if not _has_usable_right_weapon() and not _vespa_equipped():
        return false
    if guard_active or damage_reaction_active or landing_active \
            or back_somersault_active or step_active or rig == null \
            or not bool(rig.get("loading_ok")):
        return false
    if combat_state == CombatState.BASH or combat_state == CombatState.BASH_TRACK:
        return not bash_combo_queued
    if combat_state == CombatState.STRIKE:
        if _arms_equipped():
            return arms_way.is_empty() and not _arms_route("N").is_empty()
        return strike_index < _strike_stage_count() - 1 and not combo_queued
    if combat_state == CombatState.IDLE and (_combo_followup_input_window_open() or _chain_next_ready()):
        return _tap_in_range()
    return false


func _combo_flick_attack_ready() -> bool:
    if not _has_usable_right_weapon():
        return false
    if guard_active or damage_reaction_active or landing_active \
            or back_somersault_active or step_active or rig == null \
            or not bool(rig.get("loading_ok")):
        return false
    if _arms_has_derives():
        return _arms_derive_open()
    if combat_state == CombatState.STRIKE or combat_state == CombatState.STRIKE_TRACK:
        return _is_strike_finisher() and not bash_queued \
            and buffered_side_kick_side == 0
    return _finisher_link_open()


func _update_controller_flick_guide(delta: float) -> void:
    if touch_ui == null:
        return
    var combo_visible: bool = (_combo_lock_retention_active() or _finisher_link_open()
        or (_chain_open() and (_arms_derive_open() or _chain_next_ready()))) \
        and not damage_reaction_active and training_ko_remaining <= 0.0
    touch_ui.call("set_combo_presentation", combo_visible,
        combo_visible and _combo_normal_attack_ready(),
        combo_visible and _combo_flick_attack_ready())
    if not gesture_active and not combo_visible:
        return
    # RUN/BOOST uses the current finger-down -> lock projection every
    # rendered frame, including when the camera or target moves. Commit the
    # same live axis for release classification, so the colored compass
    # never disagrees with the eventual flick direction.
    # Combo/Guard swipes are deliberately frozen until finger release:
    # moving the camera must not switch Bash into a lateral Kick mid-input.
    var live_locomotion: bool = gesture_active and not guard_active         and not damage_reaction_active and not bash_flick_candidate         and not side_kick_flick_candidate and not step_active         and direction_input.length_squared() > 0.000001
    if live_locomotion:
        gesture_screen_forward = _touch_to_lock_forward(pointer_origin)
    var forward: Vector2 = gesture_screen_forward
    if not gesture_active and touch_lock_origin_initialized:
        forward = _touch_to_lock_forward(pointer_origin)
    # The presentation is snapped to the current actual classification
    # heading; no independent filter or deferred animation can lag it.
    touch_ui.call("set_flick_sector_forward", forward, delta, true)


func _desired_camera_follow_focus_xz() -> Vector2:
    # Use the same render-interpolated player/target samples as before.
    var player_xz: Vector2 = Vector2(
        camera_player_render_position.x, camera_player_render_position.z)
    var target_xz: Vector2 = Vector2(
        camera_target_render_position.x, camera_target_render_position.z)
    return CAMERA_MATH.desired_follow_focus(
        player_xz, target_xz, CAMERA_PLAYER_FOCUS_LEAD_METERS)

# Light exponential damping followed by a hard 0.65m leash. Once the
# cap is reached, translation matches SERA frame-for-frame with no
# accumulating spring momentum, oscillation, or long catch-up delay.
func _advance_camera_follow_focus(delta: float) -> void:
    var desired: Vector2 = _far_focus(_desired_camera_follow_focus_xz())
    camera_focus_follow_xz = CAMERA_MATH.advance_follow_focus(
        camera_focus_follow_xz, desired, delta,
        lerpf(CAMERA_PLAYER_FOCUS_FOLLOW_RATE, CAMERA_MELEE_FOCUS_PEAK_RATE,
            camera_melee_follow_weight), CAMERA_PLAYER_FOCUS_MAX_LAG_METERS)

# Carry combo tracking through Melee1-3, Katana, Bash and side/back flick
# followups, including the open link windows between attacks. Weight changes
# only once per render frame, never at a strike boundary.
func _advance_camera_response_profile(delta: float) -> void:
    var chain_active: bool = (combat_state != CombatState.IDLE
        or side_kick_active or back_somersault_active
        or (landing_active and landing_from_somersault)
        or _combo_followup_input_window_open())
    var transition_seconds: float = (
        CAMERA_MELEE_FOLLOW_ACCEL_SECONDS if chain_active
        else CAMERA_MELEE_FOLLOW_RELEASE_SECONDS)
    camera_melee_follow_weight = move_toward(
        camera_melee_follow_weight, 1.0 if chain_active else 0.0,
        maxf(0.0, delta) / transition_seconds)
    if step_active and not side_kick_active:
        camera_step_entry_elapsed = minf(CAMERA_STEP_ENTRY_SECONDS,
            camera_step_entry_elapsed + maxf(0.0, delta))
    elif camera_step_recovery_active:
        camera_step_recovery_elapsed = minf(
            CAMERA_STEP_RECOVERY_TOTAL_SECONDS,
            camera_step_recovery_elapsed + maxf(0.0, delta))
        if camera_step_recovery_elapsed >= CAMERA_STEP_RECOVERY_TOTAL_SECONDS:
            camera_step_recovery_active = false


func _adaptive_camera_yaw(player_bearing: float, delta: float) -> float:
    # Side room allows SERA to move to either side of the boss on screen
    # without the yaw immediately cancelling that movement. Outside the
    # room the original 10/s sensitivity is retained.
    # The slack is screen-lateral only: forward/backward commands retain
    # the baseline yaw sensitivity and do not inherit an orbit dead zone.
    var lateral_fraction: float = 0.0
    if direction_input.length_squared() > 0.000001:
        lateral_fraction = absf(direction_input.x) / direction_input.length()
    camera_lateral_follow_weight = lerpf(camera_lateral_follow_weight,
        lateral_fraction, 1.0 - exp(-8.0 * maxf(delta, 0.0)))
    var side_room: float = (CAMERA_NORMAL_SIDE_ROOM_DEGREES
        * camera_lateral_follow_weight * (1.0 - camera_melee_follow_weight) * camera_zoom.shoulder())
    var follow_rate: float = lerpf(
        CAMERA_PLAYER_YAW_FOLLOW_RATE, CAMERA_MELEE_YAW_PEAK_RATE,
        camera_melee_follow_weight)
    var response: float = 1.0
    if step_active and not side_kick_active:
        response = 1.0 - CAMERA_MATH.smooth_response(
            camera_step_entry_elapsed / CAMERA_STEP_ENTRY_SECONDS)
    elif camera_step_recovery_active:
        response = CAMERA_MATH.step_recovery_response(
            camera_step_recovery_elapsed, CAMERA_STEP_RECOVERY_HOLD_SECONDS,
            CAMERA_STEP_RECOVERY_TOTAL_SECONDS)
    return CAMERA_MATH.follow_yaw_with_side_room(
        camera_yaw, player_bearing, delta,
        CAMERA_COMBAT_SHOULDER_DEGREES * camera_shoulder_mirror * camera_zoom.shoulder(),
        follow_rate * response, side_room,
        CAMERA_YAW_SMOOTH_MAX_TURN_DEGREES_PER_SECOND)


# Retained for legacy hard-leash diagnostics; live camera uses the smooth
# angular response above to avoid frame-long snaps after a 4m STEP.
func _stable_shoulder_camera_yaw(player_bearing: float, delta: float) -> float:
    return CAMERA_MATH.stable_shoulder_yaw(
        camera_yaw, player_bearing, delta,
        CAMERA_COMBAT_SHOULDER_DEGREES * camera_shoulder_mirror * camera_zoom.shoulder(),
        CAMERA_PLAYER_YAW_FOLLOW_RATE, CAMERA_PLAYER_YAW_MAX_LAG_DEGREES)

func _close_step_target_relative_yaw(player_bearing: float, easing: float, delta: float) -> float:
    # Preserve current yaw and all gameplay tunables; delegate pure geometry.
    return CAMERA_FRAMING.close_step_target_relative_yaw(
        camera_yaw, player_bearing, easing, delta,
        CAMERA_MOVING_YAW_SCALE, STEP_CLOSE_CAMERA_MAX_RELATIVE_DEGREES,
        STEP_CLOSE_CAMERA_MAX_TURN_RATE_DEGREES)

func _update_side_from_screen() -> void:
    if camera == null or player == null or target == null:
        return
    var viewport: Vector2 = get_viewport().get_visible_rect().size
    if viewport.x <= 0.0:
        return
    var torso: Vector3 = camera_player_render_position + Vector3.UP * 1.05
    var boss_center: Vector3 = _camera_target_frame_center()
    if camera.is_position_behind(torso) \
            or camera.is_position_behind(boss_center):
        return
    var player_x: float = camera.unproject_position(torso).x
    var target_x: float = camera.unproject_position(boss_center).x
    player_screen_side = CAMERA_MATH.screen_side_after_crossing(
        player_screen_side, player_x, target_x,
        viewport.x * CAMERA_SIDE_CROSS_HYSTERESIS_RATIO)


func _signed_screen_gap(side: int) -> float:
    # Project the elongated body plus its four rectangular outer legs.
    # Using the camera's RIGHT vector works even after orbiting 90+ degrees.
    var view_right: Vector3 = camera.global_transform.basis.x.normalized()
    var torso: Vector3 = camera_player_render_position + Vector3(0.0, 1.05, 0.0)
    var pleft: Vector3 = torso - view_right * CAMERA_BODY_HALF_WIDTH
    var pright: Vector3 = torso + view_right * CAMERA_BODY_HALF_WIDTH
    if camera.is_position_behind(pleft) or camera.is_position_behind(pright):
        return -1.0e7
    var px_min: float = camera.unproject_position(pleft).x
    var px_max: float = camera.unproject_position(pright).x
    # A rectangular mechanical boss can be wider diagonally than its 2m core.
    var tx_min: float = INF
    var tx_max: float = -INF
    for dx in [-TARGET_FRAME_HALF_WIDTH, TARGET_FRAME_HALF_WIDTH]:
        for dz in [-TARGET_FRAME_HALF_DEPTH, TARGET_FRAME_HALF_DEPTH]:
            var corner: Vector3 = camera_target_render_position + Vector3(dx, 0.0, dz)
            if camera.is_position_behind(corner):
                return -1.0e7
            var x: float = camera.unproject_position(corner).x
            tx_min = minf(tx_min, x)
            tx_max = maxf(tx_max, x)
    return px_min - tx_max if side > 0 else tx_min - px_max


func _has_target_clearance(side: int, extra_gap_ratio: float) -> bool:
    var size: Vector2 = get_viewport().get_visible_rect().size
    return _signed_screen_gap(side) >= size.x * extra_gap_ratio


func _nearest_clear_yaw(bearing: float, side: int, gap_ratio: float) -> float:
    # Search from the dead-on angle toward the current side. First safe angle
    # is the closest position to screen center without covering the box.
    var saved_yaw: float = camera_yaw
    var low: float = 0.0
    var high: float = MAX_SIDE_SEARCH_ANGLE
    var found: bool = false
    var previous_angle: float = 0.0
    for step in range(1, 16):
        var angle: float = float(step) * 0.1
        camera_yaw = bearing - float(side) * angle
        _place_camera()
        if _has_target_clearance(side, gap_ratio):
            low = previous_angle
            high = angle
            found = true
            break
        previous_angle = angle
    if found:
        for i in range(13):
            var middle: float = (low + high) * 0.5
            camera_yaw = bearing - float(side) * middle
            _place_camera()
            if _has_target_clearance(side, gap_ratio):
                high = middle
            else:
                low = middle
    # If too close for any orbit to separate the objects, use a modest side
    # bias instead of spinning the camera toward an impossible solution.
    var result: float = bearing - float(side) * (high if found else 0.55)
    camera_yaw = saved_yaw
    _place_camera()
    return result


func _enforce_screen_edge(bearing: float, delta: float) -> void:
    # Only the outer safe frame is a hard limit while dragging. The target
    # overlap area has no force-field and can be crossed in either direction.
    # Start correction before either hard edge, preventing left/right yaw snap.
    if _horizontal_safe(CAMERA_EDGE_GUARD_RATIO):
        return
    var old_yaw: float = camera_yaw
    camera_yaw = bearing
    _place_camera()
    if not _horizontal_safe(CAMERA_EDGE_GUARD_RATIO):
        # If yaw alone cannot protect the frame, use existing fit zoom.
        camera_yaw = old_yaw
        _place_camera()
        return
    var low: float = 0.0
    var high: float = 1.0
    for i in range(17):
        var fraction: float = (low + high) * 0.5
        camera_yaw = lerp_angle(old_yaw, bearing, fraction)
        _place_camera()
        if _horizontal_safe(CAMERA_EDGE_GUARD_RATIO):
            high = fraction
        else:
            low = fraction
    var safe_yaw: float = lerp_angle(old_yaw, bearing, high)
    var delta_yaw: float = wrapf(safe_yaw - old_yaw, -PI, PI)
    var max_step: float = deg_to_rad(
        CAMERA_EDGE_MAX_CORRECTION_DEGREES_PER_SECOND) * maxf(delta, 0.0)
    camera_yaw = old_yaw + clampf(delta_yaw, -max_step, max_step)
    _place_camera()


# v232: perspective fitting is algebraic when yaw, pitch and focus are fixed.
# The minimum camera radius follows from the screen-space margin inequalities
# for each protected point. This is O(corners), not 16+ recursive reprojections.
func _camera_radius_for_safe_point(point: Vector3, focus: Vector3,
        screen_right: Vector3, screen_up: Vector3, outward: Vector3,
        radial_scale: float, tan_h: float, tan_v: float,
        margin_x: float, margin_top: float, margin_bottom: float) -> float:
    # Pass live Camera3D clip plane to the stateless required-radius rule.
    return CAMERA_FRAMING.required_radius_for_point(
        point, focus, screen_right, screen_up, outward, radial_scale,
        tan_h, tan_v, margin_x, margin_top, margin_bottom, camera.near)

# Fit the complete idle hover envelope instead of chasing its phase.
# Keep the live interpolated target for locks, markers and hit detection.
func _camera_target_frame_center() -> Vector3:
    return Vector3(camera_target_render_position.x, TARGET_BASE_HEIGHT,
        camera_target_render_position.z)


## 離れた時に、どこから、どれだけ寄せるか。戦闘ごとに変える時は、ここを置き換える(sera_camera_zoom.gd)
func _camera_zoom() -> Dictionary:
    return CAMERA_ZOOM.PLAIN


## 戦闘ごとに決めた画角と、寄せない場面を維持する。
func _battle_camera_zoom() -> Dictionary:
    var values := _camera_zoom()
    if _boss_tune == null or is_equal_approx(_boss_tune.zoom, 1.0):
        return values
    var tuned := values.duplicate()
    tuned["most"] = 1.0 + (float(values.get("most", 1.0)) - 1.0) * _boss_tune.zoom
    return tuned


## 相手の形を囲む点(世界の座標)。これが画面に入る所まで引く
func _zoom_points() -> PackedVector3Array:
    var points := PackedVector3Array()
    var own: Variant = get("_corners")
    if own is PackedVector3Array and not own.is_empty():
        for offset: Vector3 in own:
            points.append(camera_target_render_position + offset)
        return points
    var tall := TARGET_FRAME_HALF_HEIGHT + TARGET_CAMERA_BOB_ENVELOPE
    for x: float in [-TARGET_FRAME_HALF_WIDTH, TARGET_FRAME_HALF_WIDTH]:
        for y: float in [-tall, tall]:
            for z: float in [-TARGET_FRAME_HALF_DEPTH, TARGET_FRAME_HALF_DEPTH]:
                points.append(_camera_target_frame_center() + Vector3(x, y, z))
    return points


## 画面の下へ切れてはいけない足元(自機と、相手のカメラに近い側)
func _zoom_feet() -> Array:
    var feet := [Vector3(camera_player_render_position.x, minf(camera_player_render_position.y, 0.0), camera_player_render_position.z)]
    var near := Vector3.ZERO
    var best := INF
    for at in _zoom_points():
        var depth := (at - camera.global_position).dot(-camera.global_basis.z)
        if depth < best:
            best = depth
            near = at
    if best < INF:
        feet.append(Vector3(near.x, minf(near.y, 0.0), near.z))
    return feet


## 離れて左右に分かれた時は、2機の真ん中を映す。奥行きの向きは、これまでどおり
func _far_focus(plain: Vector2) -> Vector2:
    var weight := camera_zoom.weight
    if weight <= 0.0:
        return plain
    var side := Vector2(cos(camera_yaw), -sin(camera_yaw))
    var middle := Vector2(camera_target_render_position.x, camera_target_render_position.z).lerp(
        Vector2(camera_player_render_position.x, camera_player_render_position.z), camera_zoom.toward)
    return plain + side * (middle - plain).dot(side) * weight


## 画面に収めるのに要る距離。近い時はこれまでの収め方、離れるほど、機体の形だけを収める新しい収め方
func _fit_radius() -> float:
    var values := _battle_camera_zoom()
    var weight := camera_zoom.weight
    camera_zoom.fits = weight > 0.0 or camera_zoom.lift > 0.01
    if not camera_zoom.fits:
        return camera_zoom.keep(_minimum_boost_camera_radius())
    var area: Vector2 = get_viewport().get_visible_rect().size
    if area.x <= 1.0 or area.y <= 1.0:
        return camera_radius
    var aspect := area.x / area.y
    var tan_v := tan(deg_to_rad(camera.fov) * 0.5)
    var tan_h := tan_v * aspect
    if camera.keep_aspect == Camera3D.KEEP_WIDTH:
        tan_h = tan_v
        tan_v = tan_h / aspect
    var right := camera.global_basis.x.normalized()
    var up := camera.global_basis.y.normalized()
    var outward := Vector3(sin(camera_yaw), CAMERA_ELEVATION_RATIO, cos(camera_yaw))
    var scale_factor := outward.length()
    outward /= scale_factor
    var focus := Vector3(camera_focus_follow_xz.x, TARGET_BASE_HEIGHT - CAMERA_FOCUS_DROP + camera_zoom.lift, camera_focus_follow_xz.y)
    # 自機は、体の幅と、頭から足まで。いつも画面の中に入れる
    var safe := 0.0
    var body := camera_player_render_position + Vector3.UP * 1.05
    for x: float in [-CAMERA_BODY_HALF_WIDTH, CAMERA_BODY_HALF_WIDTH]:
        safe = maxf(safe, _camera_radius_for_safe_point(body + right * x, focus, right, up, outward, scale_factor, tan_h, tan_v, 0.04, 0.0, 1.0))
    for y: float in [CAMERA_HEAD_HEIGHT, 0.08]:
        safe = maxf(safe, _camera_radius_for_safe_point(camera_player_render_position + Vector3.UP * y, focus, right, up, outward, scale_factor, tan_h, tan_v, 0.0, SCREEN_MARGIN_TOP, SCREEN_MARGIN_BOTTOM))
    # 相手は、wish がきれいに収まる距離、must が画面から出ない距離。急に跳んだ時は、引くのを少し待つ
    var side := float(values.get("side", CAMERA_ZOOM.PLAIN.side))
    var top := float(values.get("top", CAMERA_ZOOM.PLAIN.top))
    var wide := float(values.get("calm", CAMERA_ZOOM.PLAIN.calm)) * 1.25
    var wish := 0.0
    var must := 0.0
    for at in _zoom_points():
        var across := right * (at - focus).dot(right)
        wish = maxf(wish, _camera_radius_for_safe_point(at - across, focus, right, up, outward, scale_factor, tan_h, tan_v, 0.0, top, TARGET_FRAME_BOTTOM))
        wish = maxf(wish, minf(wide, _camera_radius_for_safe_point(at, focus, right, up, outward, scale_factor, tan_h, tan_v, side, 0.0, 1.0)))
        must = maxf(must, _camera_radius_for_safe_point(at, focus, right, up, outward, scale_factor, tan_h, tan_v, side * 0.5, top * 0.55, 0.80))
    var fresh := maxf(safe, camera_zoom.ease_fit(wish, must))
    if weight >= 1.0:
        return fresh
    return lerpf(_minimum_boost_camera_radius(), fresh, weight)


func _minimum_boost_camera_radius() -> float:
    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
        return camera_radius
    var aspect: float = viewport_size.x / viewport_size.y
    # Camera3D KEEP_HEIGHT is the project's default: FOV is vertical.
    var tan_v: float = tan(deg_to_rad(camera.fov) * 0.5)
    var tan_h: float = tan_v * aspect
    if camera.keep_aspect == Camera3D.KEEP_WIDTH:
        tan_h = tan(deg_to_rad(camera.fov) * 0.5)
        tan_v = tan_h / aspect
    var screen_right: Vector3 = camera.global_transform.basis.x.normalized()
    var screen_up: Vector3 = camera.global_transform.basis.y.normalized()
    var outward: Vector3 = Vector3(
        sin(camera_yaw), CAMERA_ELEVATION_RATIO, cos(camera_yaw))
    var radial_scale: float = outward.length()
    outward /= radial_scale
    var focus: Vector3 = Vector3(
        camera_focus_follow_xz.x, TARGET_BASE_HEIGHT - CAMERA_FOCUS_DROP,
        camera_focus_follow_xz.y)

    var min_radius: float = 0.0
    var torso: Vector3 = camera_player_render_position + Vector3(0.0, 1.05, 0.0)
    for lateral in [-CAMERA_SAFE_CORE_HALF_WIDTH, 0.0, CAMERA_SAFE_CORE_HALF_WIDTH]:
        min_radius = maxf(min_radius, _camera_radius_for_safe_point(
            torso + screen_right * lateral, focus,
            screen_right, screen_up, outward, radial_scale, tan_h, tan_v,
            SCREEN_MARGIN_X, 0.0, 1.0))
    for height in [CAMERA_HEAD_HEIGHT, 0.08]:
        min_radius = maxf(min_radius, _camera_radius_for_safe_point(
            camera_player_render_position + Vector3(0.0, height, 0.0), focus,
            screen_right, screen_up, outward, radial_scale, tan_h, tan_v,
            0.0, SCREEN_MARGIN_TOP, SCREEN_MARGIN_BOTTOM))
    for dx in [-TARGET_FRAME_HALF_WIDTH, TARGET_FRAME_HALF_WIDTH]:
        for dy in [-TARGET_FRAME_HALF_HEIGHT - TARGET_CAMERA_BOB_ENVELOPE,
                TARGET_FRAME_HALF_HEIGHT + TARGET_CAMERA_BOB_ENVELOPE]:
            for dz in [-TARGET_FRAME_HALF_DEPTH, TARGET_FRAME_HALF_DEPTH]:
                min_radius = maxf(min_radius, _camera_radius_for_safe_point(
                    _camera_target_frame_center() + Vector3(dx, dy, dz), focus,
                    screen_right, screen_up, outward, radial_scale, tan_h, tan_v,
                    TARGET_FRAME_MARGIN_X, TARGET_FRAME_MARGIN_Y,
                    TARGET_FRAME_BOTTOM))
    return min_radius


func _camera_fit_release_speed(fitted_radius: float) -> float:
    # Near-field closing uses the SAME inward speed budget for the fitted
    # safety radius. A fixed 1.25m/s release would otherwise leave the camera
    # far behind the player's approach even after the follow dolly speeds up.
    # This does not relax a minimum frame-safe radius.
    return maxf(CAMERA_FIT_RELAX_SPEED, maxf(
        camera_dolly_in_speed * camera_near_dolly_weight,
        (camera_fit_radius_floor - fitted_radius
            - CAMERA_FIT_RADIUS_RESERVE) * CAMERA_ZOOM_RECOVERY_RATE)) * camera_zoom.approach()


func _fit_boost_frame_analytically(delta: float) -> void:
    var fitted_radius := _fit_radius()
    var safe_radius := fitted_radius + CAMERA_FIT_RADIUS_RESERVE
    # Only shrink when safely ABOVE the newly required radius. The old
    # _relax_camera_fit_radius could shrink below a margin and force the next
    # frame to enlarge again: a small but persistent zoom sawtooth.
    if camera_fit_radius_floor < safe_radius:
        camera_fit_radius_floor = safe_radius
    else:
        camera_fit_radius_floor = move_toward(camera_fit_radius_floor,
            safe_radius, _camera_fit_release_speed(fitted_radius) * maxf(delta, 0.0))
    camera_radius = maxf(camera_follow_radius, camera_fit_radius_floor)
    _place_camera()


func _fit_full_frame() -> void:
    # v326: use the same continuous perspective-fit floor as BOOST before
    # considering the legacy reprojection/bisection fallback. Without this,
    # normal movement repeatedly crosses a one-pixel crop boundary and
    # alternates sudden zoom-out with release zoom-in (camera judder).
    var safe_floor: float = (
        _fit_radius() + CAMERA_FIT_RADIUS_RESERVE)
    camera_fit_radius_floor = maxf(camera_fit_radius_floor, safe_floor)
    camera_radius = maxf(camera_follow_radius, camera_fit_radius_floor)
    _place_camera()
    if _full_frame_safe():
        return
    var lower_radius: float = camera_radius
    var upper_radius: float = camera_radius
    for i in range(22):
        if _full_frame_safe():
            break
        upper_radius *= 1.35
        camera_radius = upper_radius
        _place_camera()
    if _full_frame_safe():
        for i in range(16):
            var test_radius: float = (lower_radius + upper_radius) * 0.5
            camera_radius = test_radius
            _place_camera()
            if _full_frame_safe():
                upper_radius = test_radius
            else:
                lower_radius = test_radius
        # Reserve a little room to prevent the follow-zoom from oscillating
        # across an exactly fitted boundary on the next rendered frame.
        camera_radius = upper_radius + CAMERA_FIT_RADIUS_RESERVE
        # A fitted radius must survive the next frame's preferred close zoom;
        # otherwise the camera repeatedly expands and contracts at the edge.
        camera_fit_radius_floor = maxf(camera_fit_radius_floor, camera_radius)
        _place_camera()


func _relax_camera_fit_radius(delta: float) -> void:
    if camera_fit_radius_floor <= 0.0:
        return
    # 直前の _fit_full_frame() でカメラ位置が変わる。ここで測り直し、
    # カメラを動かす前の速度と下限の計算でだけ、同じ測定値を使う。
    var fitted_radius := _fit_radius()
    # Trial-release the guard slowly; commit only when the actual target and
    # player silhouettes still fit. No fixed timer, distance guess or repeated
    # forced-zoom sawtooth near the left/rear BOOST screen boundary.
    var candidate_floor: float = maxf(0.0,
        camera_fit_radius_floor - _camera_fit_release_speed(fitted_radius) * maxf(delta, 0.0))
    # Never release below the analytic frame-safe radius; otherwise the
    # next render frame expands it again and creates a visible sawtooth.
    var safe_floor := fitted_radius + CAMERA_FIT_RADIUS_RESERVE
    candidate_floor = maxf(candidate_floor, safe_floor)
    var candidate_radius: float = maxf(camera_follow_radius, candidate_floor)
    if candidate_radius >= camera_radius:
        camera_fit_radius_floor = candidate_floor
        return
    var previous_radius: float = camera_radius
    camera_radius = candidate_radius
    _place_camera()
    if _full_frame_safe():
        camera_fit_radius_floor = candidate_floor
    else:
        camera_radius = previous_radius
        _place_camera()


# 溜め斬りの画角: 溜める間は背中の低い所へ寄り、振り下ろしは足もとから見上げる。終わると戻る。
# ふだんのカメラを置いた後に重ねるだけなので、距離や向きの計算には残らない。
func _apply_charge_view(delta: float) -> void:
    var info: Dictionary = _arms_info() if _arms_equipped() and combat_state == CombatState.STRIKE else {}
    var on: bool = not info.is_empty() and str(_arms().combo().get("view", "")) == "charge"
    var hold: bool = on and str(info.get("charge", "")) == "hold"
    var swing: bool = on and arms_level > 0 and str(info.get("charge", "")) in ["release", "max"]
    var goal := 0.0
    var rate := 3.0
    if hold:
        goal = [0.55, 0.8, 1.0][mini(arms_level, 2)]
        rate = 5.0
    elif swing and _heavy_frame() < _arms_last_hit() + 26.0:
        goal = 0.8 if arms_level == 1 else 1.0
        rate = 12.0
    charge_view = lerpf(charge_view, goal, 1.0 - exp(-rate * delta))
    charge_view_low = lerpf(charge_view_low, 1.0 if swing and goal > 0.0 else 0.0, 1.0 - exp(-(11.0 if swing else 4.0) * delta))
    if swing and arms_hit > 0 and hit_stop_remaining > 0.0:
        charge_view_kick = 1.0
    charge_view_kick = move_toward(charge_view_kick, 0.0, delta * 3.2)
    if charge_view < 0.002:
        charge_view = 0.0
        return
    var at := camera_player_render_position
    var ahead := camera_target_render_position - at
    ahead.y = 0.0
    if ahead.length_squared() < 0.0025:
        return
    ahead = ahead.normalized()
    var right := ahead.cross(Vector3.UP)
    var base := camera.global_transform
    # 今いる側の肩を保ち、寄る時に体を横切らない
    var side := 1.0 if (base.origin - at).dot(right) >= 0.0 else -1.0
    if charge_view_side == 0.0 or charge_view < 0.05:
        charge_view_side = side
    var low := charge_view_low
    var eye := at - ahead * lerpf(4.3, 3.5, low) + right * charge_view_side * lerpf(1.3, 1.7, low) + Vector3.UP * lerpf(1.15, 0.42, low)
    var look := at + ahead * lerpf(0.6, 1.0, low) + Vector3.UP * lerpf(0.75, 0.95, low)
    var far := base.origin.distance_to(at)
    var base_look := base.origin - base.basis.z * far
    var w := charge_view * charge_view * (3.0 - 2.0 * charge_view)
    var bob := sin(charge_view_kick * 28.0) * charge_view_kick * charge_view_kick * 0.10
    camera.global_position = base.origin.lerp(eye, w) + Vector3.UP * bob
    camera.look_at(base_look.lerp(look, w) + Vector3.UP * bob * 0.4, Vector3.UP)


func _place_camera() -> void:
    # Look below the target center so both combatants sit in the upper
    # playable portion of the portrait screen. Moving the camera with the
    # lower focus (rather than applying a canvas or HUD offset) preserves
    # world projection for drag, hit effects and screen-edge checks.
    # Fixed vertical reference avoids idle-bob camera shake. Elevation is
    # unchanged (the previous overhead adjustment stays removed).
    var focus: Vector3 = Vector3(
        camera_focus_follow_xz.x, TARGET_BASE_HEIGHT - CAMERA_FOCUS_DROP + camera_zoom.lift,
        camera_focus_follow_xz.y)
    camera.position = focus + Vector3(
        sin(camera_yaw) * camera_radius,
        CAMERA_ELEVATION_RATIO * camera_radius,
        cos(camera_yaw) * camera_radius
    )
    camera.far = maxf(200.0, camera_radius * 3.0)
    camera.look_at(focus, Vector3.UP)


func _horizontal_safe(extra_margin_ratio: float = 0.0) -> bool:
    var size: Vector2 = get_viewport().get_visible_rect().size
    if size.x <= 0.0:
        return true
    var right: Vector3 = camera.global_transform.basis.x.normalized()
    var torso: Vector3 = camera_player_render_position + Vector3(0.0, 1.05, 0.0)
    for x_offset in [-CAMERA_SAFE_CORE_HALF_WIDTH, 0.0, CAMERA_SAFE_CORE_HALF_WIDTH]:
        var point: Vector3 = torso + right * x_offset
        if camera.is_position_behind(point):
            return false
        var screen: Vector2 = camera.unproject_position(point)
        if screen.x < size.x * (SCREEN_MARGIN_X + extra_margin_ratio) \
                or screen.x > size.x * (1.0 - SCREEN_MARGIN_X - extra_margin_ratio):
            return false
    return true


func _target_fully_in_frame() -> bool:
    # Fit all corners of the rectangular boss including head and side legs,
    # not merely the center of the physical torso.
    var size: Vector2 = get_viewport().get_visible_rect().size
    if size.x <= 0.0 or size.y <= 0.0:
        return true
    for dx in [-TARGET_FRAME_HALF_WIDTH, TARGET_FRAME_HALF_WIDTH]:
        for dy in [-TARGET_FRAME_HALF_HEIGHT - TARGET_CAMERA_BOB_ENVELOPE,
                TARGET_FRAME_HALF_HEIGHT + TARGET_CAMERA_BOB_ENVELOPE]:
            for dz in [-TARGET_FRAME_HALF_DEPTH, TARGET_FRAME_HALF_DEPTH]:
                var world_corner: Vector3 = _camera_target_frame_center() + Vector3(dx, dy, dz)
                if camera.is_position_behind(world_corner):
                    return false
                var projected: Vector2 = camera.unproject_position(world_corner)
                if projected.x < size.x * TARGET_FRAME_MARGIN_X:
                    return false
                if projected.x > size.x * (1.0 - TARGET_FRAME_MARGIN_X):
                    return false
                if projected.y < size.y * TARGET_FRAME_MARGIN_Y:
                    return false
                if projected.y > size.y * TARGET_FRAME_BOTTOM:
                    return false
    return true


func _full_frame_safe() -> bool:
    if not _horizontal_safe() or not (camera_zoom.fits or _target_fully_in_frame()):
        return false
    var size: Vector2 = get_viewport().get_visible_rect().size
    if size.y <= 0.0:
        return true
    var top: Vector3 = camera_player_render_position + Vector3(0.0, CAMERA_HEAD_HEIGHT, 0.0)
    var bottom: Vector3 = camera_player_render_position + Vector3(0.0, 0.08, 0.0)
    if camera.is_position_behind(top) or camera.is_position_behind(bottom):
        return false
    var upper_screen: Vector2 = camera.unproject_position(top)
    var lower_screen: Vector2 = camera.unproject_position(bottom)
    return upper_screen.y >= size.y * SCREEN_MARGIN_TOP and lower_screen.y <= size.y * SCREEN_MARGIN_BOTTOM
