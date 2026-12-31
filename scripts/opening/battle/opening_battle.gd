extends "res://scripts/main.gd"
## SCENE 12 encounter. One player action runtime: same main.gd as training.
## This node only owns encounter geometry, boss actions and lesson witnesses.
## This borrowed-actor screening never enters story or reward persistence.

signal tutorial_checkpoint(data: Dictionary)
signal battle_failed(data: Dictionary)
signal battle_won(data: Dictionary)
signal battle_cancelled()
signal machine_cue(name: String, at: Vector3)
signal girder_struck(stage_index: int)

const LocalSurface = preload("res://scripts/opening/reclaimer_surface.gd")
const Profile = preload("res://scripts/opening/battle/opening_profile.gd")
const OpeningRig = preload("res://opening/cinema/opening_rig.gd")
const Parts = preload("res://scripts/opening/battle/reclaimer_parts.gd")
const CollectorSound = preload("res://scripts/opening/battle/reclaimer_sound.gd")
const Motion = preload("res://scripts/opening/battle/reclaimer_motion.gd")
const Guide = preload("res://scripts/opening/battle/opening_guide.gd")
const OpeningExhaust = preload("res://scripts/back_thruster_fx.gd")
const FIELD_CENTER := Vector3(0.0, 0.0, -5.0)
const FIELD_RADIUS := 11.5
const FOCUS_RISE := 1.05
const SCRAP_DATA := {"weapon_r": "A", "arms": "D02", "right_guard": true}
const OP_KIT := {"head": "D02", "torso": "D02", "arms": "D02", "legs": "D02",
    "booster": OpeningRig.OPENING_BOOSTER, "weapon_r": "A", "weapon_l": "NONE"}

enum Life { PREPARE, LIVE, DEFEAT, STOPPING, WON, CANCELLED }
var life := Life.PREPARE
var lesson := "approach"
var reclaimer: Node3D
var load_error := ""
var encounter := Motion.new()
var _collector_sound := CollectorSound.new()
var _impact_db := 0.0
var _start := Transform3D.IDENTITY
var _boss := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -10))
var _crate := Transform3D(Basis.IDENTITY, Vector3(1.5, 0, 1.65))
var _options: Dictionary = {}
var _return_camera: Camera3D
var _guide: Control
var _hud: CanvasLayer
var _reserves_input: Callable
var _reserved_mouse := false
var _battle_window: Window
var _previous_fps := 0
var _previous_aspect := Window.CONTENT_SCALE_ASPECT_EXPAND
var _presentation_restored := false
var _fx_pivots: Array[Node3D] = []
var _film_body_state: Dictionary = {}
var _fade := 0.0
var _approach := 0.0
var _flick_started := false
var _blade_guard_mix := 0.0
var _arm: Dictionary = {}
var _age := 0.0
var _hud_items: Array[CanvasItem] = []
var _hud_opacity: Array[float] = []
var _entry_camera := Transform3D.IDENTITY
var _entry_fov := 0.0
var _combat_fov := 0.0
var _entry_left := 0.0
var _camera_hold := false


func configure(snapshot: Dictionary) -> bool:
    if is_inside_tree():
        return false
    _options = snapshot.duplicate()
    _reserves_input = snapshot.get("reserves_input", Callable())
    var body := snapshot.get("movie_player") as CharacterBody3D
    var avatar := snapshot.get("movie_rig") as Node3D
    var yard := snapshot.get("stage") as Node3D
    reclaimer = snapshot.get("reclaimer") as Node3D
    if not is_instance_valid(body) or not is_instance_valid(avatar) or (
            avatar.get_parent() != body or not body.is_inside_tree()
            or not avatar.has_method("get_equipment_selection")
            or not bool(avatar.get_meta("sera_screening_only", false))
            or not bool(avatar.get("loading_ok"))
            or bool(body.get_meta("opening_combat_owner", false))
            or not is_instance_valid(yard) or not yard.is_inside_tree()
            or not is_instance_valid(reclaimer) or not reclaimer.is_inside_tree()
            or not _reserves_input.is_valid() or str(snapshot.get("blade_id")) != "A"):
        return false
    for slot: String in OP_KIT:
        if str(avatar.call("get_equipment_selection", slot)) != OP_KIT[slot]:
            return false
    _start = snapshot.player_transform
    _boss = snapshot.boss_transform
    _crate = snapshot.crate_transform
    return true


func _ready() -> void:
    _return_camera = get_viewport().get_camera_3d()
    _previous_fps = Engine.max_fps
    _battle_window = get_window()
    _previous_aspect = _battle_window.content_scale_aspect
    _sera_save_service = null
    super._ready()
    _collector_sound.name = "ReclaimerAudio"
    add_child(_collector_sound)
    if not bool(_options.get("muted", false)):
        _collector_sound.setup(player_hit_audio.bus if is_instance_valid(player_hit_audio) else &"Master")
    # Only these encounter-owned players are trimmed, never the shared WAV
    # or other modes. Limit the regular and finishing hits to one voice each.
    if is_instance_valid(player_hit_audio):
        _impact_db = player_hit_audio.volume_db
    if is_instance_valid(hit_audio):
        hit_audio.volume_db = -10.0
        hit_audio.max_polyphony = 1
    if is_instance_valid(melee_finisher_audio):
        melee_finisher_audio.volume_db = -8.5
        melee_finisher_audio.max_polyphony = 1
    if is_instance_valid(_return_camera):
        _return_camera.make_current()
    _hud.hide()
    if is_instance_valid(player_floor_mark):
        player_floor_mark.hide()
    if is_instance_valid(lock_line_root):
        lock_line_root.hide()
    if not load_error.is_empty():
        push_error(load_error)
        return
    _prepare_camera()


func _build_world() -> void:
    # main scrolls its training ground. Do not slide the shared movie set.
    floor_stage = Node3D.new()
    floor_stage.name = "CombatGroundAnchor"
    add_child(floor_stage)
    # The damaged R2 is a bystander, not another enemy or selectable part.
    # Use a rounded movement obstacle so the common sweep can glide past
    # the treads. The film is still the sole owner of its visual node.
    var partner := StaticBody3D.new()
    partner.name = "OpeningPartnerFootprint"
    partner.collision_layer = TARGET_COLLISION_LAYER
    partner.collision_mask = 0
    var shell := CylinderShape3D.new()
    shell.radius = 0.63
    shell.height = 1.43
    var shape := CollisionShape3D.new()
    shape.shape = shell
    partner.add_child(shape)
    partner.position = Vector3(_crate.origin.x, shell.height * 0.5, _crate.origin.z)
    add_child(partner)


func _build_character() -> void:
    # Use the same D02, repaired leg, scrap finish and B07 as the last frame.
    player = _options.movie_player
    rig = _options.movie_rig
    _add_round_ground_shadow("PlayerFloorMark", self, Vector3(0.0, -0.026, 0.0))
    player_floor_mark = get_node("PlayerFloorMark") as Node3D
    player_floor_mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    for bone: String in ["UpperArm_R", "Forearm_R", "Hand_R"]:
        _arm[bone] = rig.find_child(bone, true, false)


func _attach_combat_jets() -> void:
    var kit: Object = rig.get("equipment_handler")
    var bank: Dictionary = kit.get("back_thruster_effects")
    if bank.has(OpeningRig.OPENING_BOOSTER):
        return
    var rear := rig.get_node_or_null("Waist/Torso/Chest/BOOSTER_D02") as Node3D
    if not is_instance_valid(rear) or not rear.has_node("D02_Nozzle_L") or not rear.has_node("D02_Nozzle_R"):
        return
    var jets: Array = []
    for port in ["D02_Nozzle_L", "D02_Nozzle_R"]:
        # Only the temporary pivot steers; do not rotate the film's socket.
        var pivot := Node3D.new()
        pivot.name = "ScreeningFXPivot"
        rear.get_node(port).add_child(pivot)
        var fx := OpeningExhaust.new()
        fx.name = "ExhaustFX"
        pivot.add_child(fx)
        _fx_pivots.append(pivot)
        jets.append(fx)
    bank[OpeningRig.OPENING_BOOSTER] = jets


func _detach_combat_jets() -> void:
    if _fx_pivots.is_empty():
        return
    if is_instance_valid(rig):
        var kit: Object = rig.get("equipment_handler")
        if is_instance_valid(kit):
            var bank: Dictionary = kit.get("back_thruster_effects")
            bank.erase(OpeningRig.OPENING_BOOSTER)
    for pivot in _fx_pivots:
        if is_instance_valid(pivot):
            pivot.hide()
            pivot.queue_free()
    _fx_pivots.clear()


func _take_film_body() -> void:
    if not _film_body_state.is_empty():
        return
    _attach_combat_jets()
    _film_body_state = {
        "layer": player.collision_layer, "mask": player.collision_mask,
        "mode": player.motion_mode, "snap": player.floor_snap_length,
        "margin": player.safe_margin, "interpolation": player.physics_interpolation_mode,
        "rig_interpolation": rig.physics_interpolation_mode,
        "rig_process": rig.is_processing(), "rig_physics": rig.is_physics_processing(),
        "visible": player.visible, "velocity": player.velocity
    }
    # Match the common character's collision contract. The film owns no
    # collision shapes, so the temporary capsule is the only combat addition.
    player.set_meta("opening_combat_owner", true)
    player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    player.collision_layer = PLAYER_COLLISION_LAYER
    player.collision_mask = TARGET_COLLISION_LAYER
    player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
    player.floor_snap_length = 0.0
    player.safe_margin = 0.01
    player.velocity = Vector3.ZERO
    player.global_transform = _start
    var capsule := CapsuleShape3D.new()
    capsule.radius = PLAYER_COLLISION_RADIUS
    capsule.height = PLAYER_COLLISION_HEIGHT
    player_collision_shape = CollisionShape3D.new()
    player_collision_shape.name = "OpeningCombatBody"
    player_collision_shape.shape = capsule
    player_collision_shape.position.y = PLAYER_COLLISION_HEIGHT * 0.5
    player.add_child(player_collision_shape)
    _update_equipped_collision_height()
    if rig.has_signal("foot_contact") and not rig.is_connected("foot_contact", _on_foot_contact):
        rig.connect("foot_contact", _on_foot_contact)


func _return_film_body() -> void:
    if _film_body_state.is_empty():
        return
    _detach_combat_jets()
    if is_instance_valid(rig):
        if rig.has_signal("foot_contact") and rig.is_connected("foot_contact", _on_foot_contact):
            rig.disconnect("foot_contact", _on_foot_contact)
        rig.set_process(_film_body_state.rig_process)
        rig.set_physics_process(_film_body_state.rig_physics)
        rig.physics_interpolation_mode = _film_body_state.rig_interpolation
        rig.call("set_combat_paused", false)
        rig.call("stop_energy_out_wave")
    if is_instance_valid(player_collision_shape):
        player_collision_shape.queue_free()
        player_collision_shape = null
    if is_instance_valid(player):
        player.collision_layer = _film_body_state.layer
        player.collision_mask = _film_body_state.mask
        player.motion_mode = _film_body_state.mode
        player.floor_snap_length = _film_body_state.snap
        player.safe_margin = _film_body_state.margin
        player.physics_interpolation_mode = _film_body_state.interpolation
        player.velocity = _film_body_state.velocity
        player.visible = _film_body_state.visible
        player.remove_meta("opening_combat_owner")
        if player.is_inside_tree():
            player.reset_physics_interpolation()
    _film_body_state.clear()


func _clear_view() -> void:
    # The orbit reaches out over the scrap at the rim of the field.
    var yard: Variant = _options.get("stage")
    if is_instance_valid(yard) and yard.has_method("open_sight"):
        yard.call("open_sight", camera.global_position, player.global_position + Vector3.UP * 0.75,
            target.global_position * Vector3(1, 0, 1) + Vector3.UP * 1.9)


func _close_view() -> void:
    var yard: Variant = _options.get("stage")
    if is_instance_valid(yard) and yard.has_method("close_sight"):
        yard.call("close_sight")


func _restore_presentation() -> void:
    if _presentation_restored:
        return
    _presentation_restored = true
    _close_view()
    Engine.max_fps = _previous_fps
    if is_instance_valid(_battle_window):
        _battle_window.content_scale_aspect = _previous_aspect


func _exit_tree() -> void:
    _return_film_body()
    super._exit_tree()
    _restore_presentation()


func _load_part_stats() -> void:
    super._load_part_stats()
    if _has_scrap_guard():
        # Same 6 EN/s, depletion, SH cost and hit reaction as the normal
        # energy-consuming guard. No off-hand, bash, two-hand or inventory unlock.
        part_stats["energy_shield"] = true


func _has_scrap_guard() -> bool:
    return (rig != null and bool(SCRAP_DATA.right_guard)
        and str(rig.call("get_equipment_selection", "arms")) == SCRAP_DATA.arms
        and str(rig.call("get_equipment_selection", "weapon_r")) == SCRAP_DATA.weapon_r
        and str(rig.call("get_equipment_selection", "weapon_l")) == "NONE")


func _guard_can_start() -> bool:
    if not _has_scrap_guard():
        return super._guard_can_start()
    return COMBAT_FLOW.guard_can_start(
        guard_active, damage_reaction_active, down_remaining,
        energy_exhausted and bool(part_stats.get("energy_shield", false)),
        guard_break_remaining, landing_active, jump_active,
        step_active, back_somersault_active,
        combat_state == CombatState.IDLE,
        rig != null and bool(rig.get("loading_ok")))


func _aim_bone(bone: Node3D, axis: Vector3, goal: Vector3, weight: float) -> void:
    if bone == null or axis.length_squared() < 0.00001:
        return
    var world_goal := (player.global_basis * goal).normalized()
    var turn := Quaternion(axis.normalized(), world_goal)
    bone.global_basis = Basis(Quaternion.IDENTITY.slerp(turn, weight)) * bone.global_basis


func _present_scrap_guard(delta: float) -> void:
    # SeraRig authors the guard timing, feet, recoil, torso and damaged side.
    # Only the right arm is redirected after the rig's render-frame sample.
    var active := guard_active and _has_scrap_guard()
    _blade_guard_mix = move_toward(_blade_guard_mix, 1.0 if active else 0.0,
        delta / (0.12 if active else 0.10))
    if _blade_guard_mix <= 0.0 or combat_state != CombatState.IDLE or damage_reaction_active:
        return
    var upper: Node3D = _arm.get("UpperArm_R")
    var elbow: Node3D = _arm.get("Forearm_R")
    var wrist: Node3D = _arm.get("Hand_R")
    if upper == null or elbow == null or wrist == null:
        return
    var right := signf(player.to_local(upper.global_position).x)
    var recoil := 0.18 if bool(rig.call("guard_reaction_playing")) else 0.0
    var t := smoothstep(0.0, 1.0, _blade_guard_mix)
    _aim_bone(upper, elbow.global_position - upper.global_position,
        Vector3(right * 0.12, -0.85, -0.55 + recoil), t)
    _aim_bone(elbow, wrist.global_position - elbow.global_position,
        Vector3(-right * 0.44, 0.63, -0.70 + recoil), t)
    var blade: PackedVector3Array = rig.call("get_blade_world_segment")
    if blade.size() == 2:
        _aim_bone(wrist, blade[1] - blade[0], Vector3(-right * 0.91, 0.56, -0.13), t)


func _build_target() -> void:
    target_move_enabled = false
    target_hp = _target_health_cap()
    target = Node3D.new()
    target.name = "RecoveryUnit"
    target.position = _boss.origin + Vector3.UP * TARGET_BASE_HEIGHT
    target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    add_child(target)
    target_collider = AnimatableBody3D.new()
    target_collider.name = "RecoveryHull"
    target_collider.collision_layer = TARGET_COLLISION_LAYER
    target_collider.collision_mask = 0
    target_collider.sync_to_physics = false
    target.add_child(target_collider)
    _solid("Body", Parts.HULL.get_center(), Parts.HULL.size)
    _solid("Intake", Parts.RAMP.get_center(), Parts.RAMP.size)
    target_parts = Parts.new()
    target_parts.name = "RecoveryLocks"
    target.add_child(target_parts)
    if reclaimer == null or not bool(target_parts.call("setup", reclaimer)):
        load_error = "SCENE 12: collection model or part markers unavailable"
        return
    if not encounter.bind(target, reclaimer, target_collider, target_parts, _boss, _crate,
            FIELD_CENTER, FIELD_RADIUS):
        load_error = "SCENE 12: collection joints unavailable"
        return
    encounter.stroke.connect(_resolve_stroke)
    encounter.cue.connect(_on_cue)
    _add_round_ground_shadow("RecoveryGroundMark", self, _boss.origin + Vector3.DOWN * 0.026)
    target_floor_mark = get_node_or_null("RecoveryGroundMark") as Node3D
    if target_floor_mark != null:
        target_floor_mark.scale = Vector3(2.05, 1.0, 2.38)
        target_floor_mark.hide()


func _solid(label: String, center: Vector3, dimensions: Vector3) -> void:
    var shape := CollisionShape3D.new()
    shape.name = label
    var bounds := BoxShape3D.new()
    bounds.size = dimensions
    shape.shape = bounds
    shape.position = center - Vector3.UP * TARGET_BASE_HEIGHT
    target_collider.add_child(shape)


func _target_health_cap() -> int:
    return 275


func opening_weather_phase() -> StringName:
    # Read-only presentation input. Teaching lock-on, the passage of time,
    # losing HP or a failed attempt on their own never advance the sky.
    if life in [Life.STOPPING, Life.WON]:
        return &"stopping"
    if life == Life.LIVE and lesson == "protect" and target_hp <= .43 * _target_health_cap():
        return &"turn"
    return &"storm"


func _target_hit_aabb() -> AABB:
    if not is_instance_valid(reclaimer):
        return super._target_hit_aabb()
    return reclaimer.global_transform * Parts.HULL


func _distance_to_cube_surface(pos: Vector3) -> float:
    if not is_instance_valid(reclaimer):
        return super._distance_to_cube_surface(pos)
    var point := reclaimer.to_local(pos)
    var closest := INF
    for box: AABB in [Parts.HULL, Parts.RAMP]:
        closest = minf(closest, Vector2(point.x - clampf(point.x, box.position.x, box.end.x),
            point.z - clampf(point.z, box.position.z, box.end.z)).length_squared())
    return sqrt(closest)


func _build_enemy_shooter() -> void:
    # main.gd binds hidden training widgets to this node. Never let the
    # training shooter generate attacks or initialize its timers here.
    training_settings["auto_fire_enabled"] = false
    super._build_enemy_shooter()
    enemy_shooter.set("can_fire", false)
    enemy_shooter.process_mode = Node.PROCESS_MODE_DISABLED


func _update_enemy_fire_eligibility() -> void:
    pass


func _build_overlay() -> void:
    super._build_overlay()
    _hud = get_node("HUD") as CanvasLayer
    nexus_button.hide()
    angle_debug_button.hide()
    if walk_trial != null:
        walk_trial.free()
    _guide = Guide.new()
    _guide.name = "OpeningGesture"
    _guide.set("left_handed", left_handed)
    _guide.theme = LaboTypography.common_theme()
    _hud.add_child(_guide)
    for item in _hud.get_children():
        if item is CanvasItem:
            _hud_items.append(item)
            _hud_opacity.append(item.modulate.a)
            item.modulate.a = 0.0


## オープニングの構図は決まっているので、離れた時の寄せは使わない
func _camera_zoom() -> Dictionary:
    return CAMERA_ZOOM.OFF

func _desired_camera_follow_focus_xz() -> Vector2:
    # At the ten-metre establishing distance only, compensate the extra
    # separation floor by looking toward the tall collector. By 7.4 metres
    # tracking is back at the same 2 m look-ahead used by training.
    var actor := Vector2(camera_player_render_position.x, camera_player_render_position.z)
    var unit := Vector2(camera_target_render_position.x, camera_target_render_position.z)
    var extra := clampf(actor.distance_to(unit) - 7.4, 0.0, 2.6)
    return CAMERA_MATH.desired_follow_focus(actor, unit, CAMERA_PLAYER_FOCUS_LEAD_METERS + extra)


func _place_camera() -> void:
    # Keep the shared shoulder, projection, yaw, pitch, touch and dolly laws.
    # Raise the entire orbit, not the HUD, for the higher collection mouth.
    super._place_camera()
    camera.position.y += FOCUS_RISE


func _prepare_camera() -> void:
    camera_player_render_position = player.global_position
    camera_target_render_position = target.global_position
    camera_focus_follow_xz = _desired_camera_follow_focus_xz()
    camera_near_bearing_initialized = false
    var radial := player.position - target.position
    # The shared camera enforces at least separation + 2 on the first live
    # frame. Prime that floor now, rather than dollying out during transfer.
    camera_radius = maxf(CAMERA_BASE_RADIUS * CAMERA_DISTANCE_SCALE,
        Vector2(radial.x, radial.z).length() + 2.0)
    camera_follow_radius = camera_radius
    camera_yaw = atan2(radial.x, radial.z) - deg_to_rad(CAMERA_COMBAT_SHOULDER_DEGREES)
    _place_camera()
    # Settle the inherited camera *before* the movie samples the endpoint,
    # not one rendered frame later. A 5.85 m unit cannot use the cube bounds.
    camera_fit_radius_floor = _minimum_boost_camera_radius() + CAMERA_FIT_RADIUS_RESERVE
    camera_radius = maxf(camera_follow_radius, camera_fit_radius_floor)
    _place_camera()


func _frame_points() -> PackedVector3Array:
    # The wide shot already established the full machine. In play, prioritize
    # Sera, the moving intake, the active part and the warning light. A
    # full industrial roof fit here would shrink Sera below readable scale.
    var pose := _boss if life == Life.PREPARE else reclaimer.global_transform
    var points := PackedVector3Array()
    for side: float in [-1.0, 1.0]:
        points.append(pose * Vector3(side * 1.86, 0.0, -4.21))
        points.append(pose * Vector3(side * 1.86, 1.65, -4.21))
        points.append(pose * Vector3(side * 2.18, 3.10, -2.7))
        points.append(pose * Vector3(side * 2.75, 0.0, 1.85))
    points.append(pose * Vector3(0.0, 3.56, -2.69))
    points.append(pose * Vector3(-1.62, 5.65, 0.41))
    if is_instance_valid(target_parts) and target_parts.call("has_part", locked_target_part_id):
        points.append(target_parts.call("get_part_aim_world", locked_target_part_id))
    return points


func _minimum_boost_camera_radius() -> float:
    var minimum := super._minimum_boost_camera_radius()
    if camera == null or not is_instance_valid(reclaimer):
        return minimum
    var extent := get_viewport().get_visible_rect().size
    if extent.x <= 0 or extent.y <= 0:
        return minimum
    var vertical := tan(deg_to_rad(camera.fov) * 0.5)
    var horizontal := vertical * extent.x / extent.y
    var outward := Vector3(sin(camera_yaw), CAMERA_ELEVATION_RATIO, cos(camera_yaw))
    var focus := Vector3(camera_focus_follow_xz.x, TARGET_BASE_HEIGHT - CAMERA_FOCUS_DROP + FOCUS_RISE,
        camera_focus_follow_xz.y)
    for height: float in [0.08, CAMERA_HEAD_HEIGHT]:
        minimum = maxf(minimum, _camera_radius_for_safe_point(
            camera_player_render_position + Vector3.UP * height, focus, camera.global_basis.x,
            camera.global_basis.y, outward.normalized(), outward.length(), horizontal, vertical,
            0.0, SCREEN_MARGIN_TOP, SCREEN_MARGIN_BOTTOM))
    for point: Vector3 in _frame_points():
        minimum = maxf(minimum, _camera_radius_for_safe_point(point, focus,
            camera.global_basis.x, camera.global_basis.y, outward.normalized(), outward.length(),
            horizontal, vertical, TARGET_FRAME_MARGIN_X, TARGET_FRAME_MARGIN_Y, TARGET_FRAME_BOTTOM))
    return minimum


func _target_fully_in_frame() -> bool:
    if camera == null or not is_instance_valid(reclaimer):
        return true
    var extent := get_viewport().get_visible_rect().size
    for point: Vector3 in _frame_points():
        if camera.is_position_behind(point):
            return false
        var uv := camera.unproject_position(point) / extent
        if uv.x < TARGET_FRAME_MARGIN_X or uv.x > 1.0 - TARGET_FRAME_MARGIN_X or (
                uv.y < TARGET_FRAME_MARGIN_Y or uv.y > TARGET_FRAME_BOTTOM):
            return false
    return true


func get_combat_camera_snapshot() -> Dictionary:
    if not is_instance_valid(camera):
        return {}
    return {"transform": camera.global_transform, "fov": camera.fov,
        "near": camera.near, "far": camera.far}


func begin_battle() -> bool:
    if not is_node_ready() or life != Life.PREPARE or not load_error.is_empty():
        return false
    LocalSurface.style(reclaimer)
    _take_film_body()
    encounter.reset(true)
    _accept_movie_camera()
    _activate()
    return true


func _accept_movie_camera() -> void:
    # Normally the movie samples get_combat_camera_snapshot() and nothing
    # needs blending. For a differently sized screen or an old end key,
    # display the exact final movie frame, then settle onto dynamic framing.
    var pose: Variant = _options.get("camera_transform", _options.get("camera"))
    var fov: Variant = _options.get("camera_fov", camera.fov)
    if not pose is Transform3D or not (fov is int or fov is float):
        return
    var frame: Transform3D = pose
    if not frame.is_finite() or absf(frame.basis.determinant()) < 0.0001 or (
            not is_finite(float(fov)) or float(fov) <= 1.0 or float(fov) >= 179.0):
        return
    _entry_camera = frame
    _entry_fov = float(fov)
    _combat_fov = camera.fov
    if camera.global_transform.is_equal_approx(frame) and is_equal_approx(_entry_fov, camera.fov):
        return
    camera.global_transform = frame
    camera.fov = _entry_fov
    _entry_left = 0.7
    _camera_hold = true


func _activate() -> void:
    life = Life.LIVE
    _fade = 0.0
    _age = 0.0
    _approach = 0.0
    _flick_started = false
    _blade_guard_mix = 0.0
    player.show()
    rig.set_process(true)
    reclaimer.show()
    if is_instance_valid(player_floor_mark):
        player_floor_mark.position = Vector3(player.position.x, -0.026, player.position.z)
        player_floor_mark.show()
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(target.position.x, -0.026, target.position.z)
        target_floor_mark.show()
    lock_line_root.visible = lock_lines_visible
    _hud.show()
    camera.make_current()
    player.reset_physics_interpolation()
    target.reset_physics_interpolation()
    blur_last_player_position = player.position
    _acquire_stable_camera_part(0.0, false)
    _update_target_marker_projection()
    _present_guidance()
    tutorial_checkpoint.emit(_marker("battle"))


func _release_controls() -> void:
    current_touch = -1
    step_hud_touch = -1
    mouse_down = false
    step_hud_mouse_press = false
    gesture_active = false
    keyboard_guard_held = false
    direction_input = Vector2.ZERO
    if guard_active:
        _set_guard(false)
    if touch_ui != null:
        touch_ui.call("hide_drag")
        touch_ui.call("cancel_gesture_effects")
    if thruster_audio != null:
        thruster_audio.call("update_audio", 1.0, false, false)


func _coast_to_rest(delta: float) -> void:
    # The training physics loop has stopped. A nozzle under the borrowed
    # movie rig would otherwise retain its final attack jet indefinitely.
    # Advance the stock 0.22 s flame / 0.34 s wake and afterimages, without
    # moving the player, spending energy or changing the camera.
    if not is_instance_valid(rig):
        return
    thruster_presentation.update(rig, false, Vector3.ZERO, delta, 0.0,
        Vector3.ZERO, false, false, false, false, false)
    rig.call("update_motion_afterimages", delta, false, false)


func retry_battle() -> bool:
    if life != Life.DEFEAT:
        return false
    _release_controls()
    _collector_sound.silence()
    # The common KO recovery already resets HP, parts, locks and cooldowns.
    super._tick_training_ko(TRAINING_KO_RECOVERY + 1.0)
    player.global_transform = _start
    hit_stop_remaining = 0.0
    hit_flash_remaining = 0.0
    rig.call("set_combat_paused", false)
    encounter.reset()
    _entry_left = 0.0
    _camera_hold = false
    if _combat_fov > 0.0:
        camera.fov = _combat_fov
    _prepare_camera()
    _activate()
    return true


func release_to_film() -> Dictionary:
    # No parent switch, no camera snap, no writes. Keep the stopped
    # reclaimer and the same set visible under the reunion camera.
    if life != Life.WON or not is_instance_valid(player) or not is_instance_valid(camera):
        return {}
    _collector_sound.silence()
    if is_instance_valid(sword_trail):
        sword_trail.call("stop_swing")
    # Small yaw rotations accumulate basis drift over long encounters. The
    # film uses quaternion interpolation, which expects an orthonormal basis.
    # Never change the live body's orientation or position to repair it.
    var pose := {"sera": player.global_transform.orthonormalized(), "camera": camera.global_transform,
        "camera_fov": camera.fov, "salvage": reclaimer.global_transform}
    # Apply the return aspect before Director samples and the late ID pass
    # copies its new camera. queue_free() runs after that pass; resizing from
    # _exit_tree would let color and IDs render at different aspects once.
    _restore_presentation()
    _hud.hide()
    _return_film_body()
    # Restore the caller's interpolation before Director writes its hard cut.
    # Otherwise the queued combat exit can stop the scene interpolation pass
    # after that write, leaving the last combat transforms in the color pass.
    if is_inside_tree():
        get_tree().physics_interpolation = _previous_physics_interpolation
    if is_instance_valid(player_floor_mark):
        player_floor_mark.hide()
    lock_line_root.hide()
    return pose


func release_for_epilogue() -> void:
    release_to_film()


func cancel_battle() -> void:
    if life in [Life.CANCELLED, Life.WON]:
        return
    life = Life.CANCELLED
    _collector_sound.silence()
    _release_controls()
    _coast_to_rest(1.0)
    if is_instance_valid(sword_trail):
        sword_trail.call("stop_swing")
    _hud.hide()
    hide()
    _close_view()
    encounter.restore()
    _return_film_body()
    if is_instance_valid(_return_camera):
        _return_camera.make_current()
    battle_cancelled.emit()


func _request_return_to_nexus() -> void:
    if life in [Life.LIVE, Life.DEFEAT]:
        cancel_battle()


func _record_sera_save(_method: String, _arguments: Array = []) -> void:
    # Common combat calls this for hits, damage, wins and training time.
    # No stats, combat time or rewards belong in a screening.
    pass


func _toggle_handedness() -> void:
    # Common main writes a ConfigFile directly here. Keep changes local.
    left_handed = not left_handed
    if is_instance_valid(rig):
        rig.call("set_run_left_handed", left_handed)
    if is_instance_valid(_guide):
        _guide.set("left_handed", left_handed)
    _refresh_handedness_button()
    _layout_lock_control_buttons()


func _tick_target_respawn(_delta: float) -> void:
    pass


func _tick_training_ko(_delta: float) -> void:
    pass


func _begin_training_ko() -> void:
    if life != Life.LIVE:
        return
    super._begin_training_ko()
    life = Life.DEFEAT
    # The press emits its impact and resolves damage on this same frame.
    _collector_sound.silence(true)
    _release_controls()
    _coast_to_rest(1.0)
    _guide.hide()
    _hud.hide()
    lock_line_root.hide()
    battle_failed.emit.call_deferred(_marker("battle"))


func _marker(state: String) -> Dictionary:
    return {"version": Profile.VERSION, "state": state, "lesson": lesson}


func _credit(current: String) -> void:
    if life != Life.LIVE or lesson != current or lesson == "protect":
        return
    lesson = Profile.LESSONS[Profile.LESSONS.find(current) + 1]
    if lesson == "dodge":
        # Let Sera finish the buffered third strike before modelling a flick.
        # Changing the guide must not create a fresh enemy attack mid-combo.
        encounter.allow_recovery()
    _flick_started = false
    _age = 0
    tutorial_checkpoint.emit(_marker("battle"))


func _input(event: InputEvent) -> void:
    if life != Life.LIVE or not _reserves_input.is_valid():
        return
    # A child can receive _input before its host. Never let a touch that
    # belongs to the screening UI reach the one-thumb gesture interpreter.
    if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            _reserved_mouse = bool(_reserves_input.call(event))
        elif _reserved_mouse:
            _reserved_mouse = false
            return
    if _reserved_mouse and (event is InputEventMouseButton or event is InputEventMouseMotion):
        return
    if bool(_reserves_input.call(event)):
        return
    if event is InputEventScreenTouch and event.canceled:
        if event.index == current_touch:
            _release_controls()
        elif event.index == step_hud_touch:
            step_hud_touch = -1
        return
    super._input(event)


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and life == Life.LIVE:
        _reserved_mouse = false
        _release_controls()


func _unhandled_key_input(_event: InputEvent) -> void:
    # Never expose the training hit/KO/jump shortcuts in the story.
    pass


func _advance_homing_toward_target(delta: float, reach: float, consume_energy: bool = true) -> bool:
    var previous := player.position
    var before := energy
    var pursuit := combat_state == CombatState.DASH
    var success := super._advance_homing_toward_target(delta, reach, consume_energy)
    if pursuit and success and energy < before and player.position.distance_to(previous) > 0.0001:
        _credit("pursuit")
    return success


func _start_omni_step(flick: Vector2) -> bool:
    var started := super._start_omni_step(flick)
    if started and lesson == "dodge" and encounter.can_dodge:
        _flick_started = true
    return started


func _switch_lock_screen_direction(direction: int) -> void:
    var old := locked_target_part_id
    super._switch_lock_screen_direction(direction)
    if not auto_lock_enabled and not locked_target_part_id.is_empty() and old != locked_target_part_id:
        _credit("lock")


func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float,
        weak_stagger: float, extension: float) -> Dictionary:
    var result := super._apply_target_part_damage(kind, raw_attack, raw_break, weak_stagger, extension)
    if int(result.get("applied_damage", 0)) <= 0:
        return result
    if kind == "melee" and combat_state == CombatState.STRIKE:
        # Only a confirmed hit on the collector, before the victory handoff.
        if life == Life.LIVE:
            _collector_sound.strike(strike_index, target_hp <= 0)
            if target_hp > 0:
                girder_struck.emit(strike_index)
        if lesson == "strike":
            _credit("strike")
        elif lesson == "combo" and strike_index >= 1:
            _credit("combo")
        elif (lesson == "lock" and auto_lock_enabled and not locked_target_part_id.is_empty()
                and str(result.get("part", "")) == locked_target_part_id):
            _credit("lock")
    if target_hp <= 0 and life == Life.LIVE:
        life = Life.STOPPING
        _age = 0.0
        target_respawn_remaining = 0.0
        encounter.halt()
        _release_controls()
        _hud.hide()
        lock_line_root.hide()
    return result


func _on_cue(cue_name: String, point: Vector3) -> void:
    if cue_name == "mark":
        _flick_started = false
    _collector_sound.accent(cue_name)
    machine_cue.emit(cue_name, point)


func _resolve_stroke(at: Vector3, axis: Vector3, width: float, reach: float, cycle: int) -> void:
    if life != Life.LIVE or down_remaining > 0 or player_hp <= 0.0:
        return
    var offset := player.global_position - at
    var along := offset.dot(axis)
    var crossing := absf(offset.dot(Vector3(-axis.z, 0.0, axis.x)))
    var intersects := (along >= -PLAYER_COLLISION_RADIUS and along <= reach + PLAYER_COLLISION_RADIUS
        and crossing <= width + PLAYER_COLLISION_RADIUS and player.position.y < 1.65)
    if not intersects:
        if _flick_started:
            _credit("dodge")
        _flick_started = false
        return
    var defended := guard_active
    if is_instance_valid(player_hit_audio):
        # This encounter has one press at a time. Restore the unguarded
        # level on the next unblocked hit, without editing the shared bank.
        player_hit_audio.volume_db = _impact_db - (2.5 if defended else 0.0)
    var before := shield
    var strength := 1.35 if lesson in ["lock", "protect"] else 0.85
    _on_enemy_projectile_hit(player.global_position, axis, false, 2 if cycle != 2 else 3,
        false, strength)
    if defended and shield < before and shield > 0.0 and guard_break_remaining <= 0.0:
        _credit("guard")
    _flick_started = false


func _advance_target_motion(delta: float) -> void:
    if hit_stop_remaining > 0.0:
        return
    encounter.advance(delta, player.position, lesson, float(target_hp) / float(_target_health_cap()),
        part_break_remaining > 0.0, stagger_remaining > 0.0)
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(target.position.x, -0.026, target.position.z)


func _finalize_target_pose(_delta: float) -> void:
    target.position.y = TARGET_BASE_HEIGHT
    target_collider.position.y = 0.0


func _physics_process(delta: float) -> void:
    if life != Life.LIVE:
        return
    var before := player.position
    var direction := (target.position - before) * Vector3(1, 0, 1)
    super._physics_process(delta)
    if life != Life.LIVE:
        return
    var radius := (player.position - FIELD_CENTER) * Vector3(1, 0, 1)
    if radius.length() > FIELD_RADIUS:
        var clipped := FIELD_CENTER + radius.limit_length(FIELD_RADIUS)
        player.position = Vector3(clipped.x, player.position.y, clipped.z)
    if (lesson == "approach" and gesture_active and direction_input.length_squared() > 0.001
            and not step_active and combat_state == CombatState.IDLE):
        _approach = maxf(0.0, _approach + (player.position - before).dot(direction.normalized()))
        if _approach >= 1.15:
            _credit("approach")


func _present_guidance() -> void:
    _guide.show()
    _guide.call("present", lesson, auto_lock_enabled, encounter.warning,
        _distance_to_attack_target_surface(player.position), energy_exhausted, guard_active)


func _process(delta: float) -> void:
    if life == Life.STOPPING:
        _age += delta
        _coast_to_rest(delta)
        encounter.advance(delta, player.position, lesson, 0.0, false)
        if hit_stop_remaining > 0.0:
            hit_stop_remaining = maxf(0.0, hit_stop_remaining - delta)
            if hit_stop_remaining <= 0.0:
                rig.call("set_combat_paused", false)
                _cancel_attack()
        _advance_hit_fx(delta)
        if _age >= 0.82:
            life = Life.WON
            battle_won.emit(_marker("reunion"))
        return
    if life != Life.LIVE:
        return
    if _entry_left > 0.0:
        camera.fov = _combat_fov
        _place_camera()
    super._process(delta)
    if life != Life.LIVE:
        return
    if _entry_left > 0.0:
        if not _camera_hold:
            _entry_left = maxf(0.0, _entry_left - delta)
        _camera_hold = false
        var weight := smoothstep(0.0, 0.7, 0.7 - _entry_left)
        camera.global_transform = _entry_camera.interpolate_with(camera.global_transform, weight)
        camera.fov = lerpf(_entry_fov, _combat_fov, weight)
        _update_target_marker_projection()
    _clear_view()
    _present_scrap_guard(delta)
    _present_guidance()
    if _fade < 1.0:
        _fade = minf(1.0, _fade + delta / 0.38)
        for i: int in _hud_items.size():
            if is_instance_valid(_hud_items[i]):
                _hud_items[i].modulate.a = _hud_opacity[i] * smoothstep(0.0, 1.0, _fade)
