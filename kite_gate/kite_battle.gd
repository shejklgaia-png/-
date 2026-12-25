extends "res://scripts/main.gd"
## KITE owns its rig, its attack clock and its destructible wing sockets.
## The shared combat controller owns all SERA inputs, weapons, guard and EN.
const KiteActor = preload("res://kite_gate/kite_actor.gd")
const KiteTrails = preload("res://kite_gate/kite_motion_trails.gd")
const KiteParts = preload("res://kite_gate/kite_parts.gd")
const KiteMoves = preload("res://kite_gate/kite_moves.gd")
const MUSIC := "res://assets/neural_flow_loop.ogg"
const SOLID_HALF := 0.67
const BATTLE_HP := 900
const ENTRY_Z := -9.0
var _actor := KiteActor.new()
var _moves := KiteMoves.new()
var _trails: KiteTrails
var _fx_id := 0
var _flight_settling := false
var _airborne_last := false
var _visual_dt := 0.0
var _sockets := KiteParts.new()
var _corners := PackedVector3Array()
var _shared_ready := false
var _live := false
var _finished := false
var _pending_contact: Dictionary = {}
var _caption: Label
var _integrity: Label
var _music: AudioStreamPlayer
var _last_status := ""
var _last_action := ""
var _falling := false
# 天鉤・反転落とし: 右手でつかんだSERAを、叩きつけまで運ぶ
const HELD_CHEST := 1.22
var _held := false
var _held_gap := Vector3.ZERO
var _held_time := 0.0
var _held_tilt := 0.0
var _held_rest := Vector3.ZERO
# 技デバッグ
var _debug_toggle: Button
var _debug_replay: Button
var _debug_panel: GridContainer
var _debug_auto: Button
var _debug_last := 0

func _ready() -> void:
    if not _actor.load_model(TARGET_BASE_HEIGHT):
        _actor.free()
        _sockets.free()
        push_error("KITE: unable to load the encounter model")
        set_process(false)
        set_physics_process(false)
        set_process_input(false)
        set_process_unhandled_key_input(false)
        _request_return_to_nexus.call_deferred()
        return
    _shared_ready = true
    super._ready()
    if angle_debug_button != null:
        angle_debug_button.hide()
    _make_battle_labels()
    _refresh_labels()
    _refresh_integrity()
    if get_tree().root.get_node_or_null("NexusMissionTransition") == null:
        begin_mission_battle.call_deferred()

func _exit_tree() -> void:
    if _shared_ready:
        _end_move_fx()
        _moves.stop()
        super._exit_tree()

func _record_sera_save(method: String, arguments: Array = []) -> void:
    # A KITE sortie does not count as training or unlock another boss's loot.
    if method == "record_game_time":
        super._record_sera_save(method, arguments)

func _target_health_cap() -> int:
    return BATTLE_HP

func _build_target() -> void:
    target_hp = _target_health_cap()
    var scaffold := TARGET_SCAFFOLD.create_anchor(self, Vector3(0, TARGET_BASE_HEIGHT, ENTRY_Z),
        Vector3(2.0 * SOLID_HALF, 2.9, 2.0 * SOLID_HALF), TARGET_COLLISION_LAYER)
    target = scaffold.target
    target_mesh = scaffold.marker
    target_mesh.hide()
    target_material = target_mesh.material_override as StandardMaterial3D
    target_collider = scaffold.collider
    target_floor_mark = TARGET_SCAFFOLD.add_floor_mark(self, target)
    target.add_child(_actor)
    _sockets.name = "KiteSockets"
    target_parts = _sockets
    target.add_child(_sockets)
    var feet: Array[Node3D] = [_actor.joints.Foot_L, _actor.joints.Foot_R]
    var knees: Array[Node3D] = [_actor.joints.Shin_L, _actor.joints.Shin_R]
    _sockets.bind(_actor.joints.Shell, _actor.joints.Pelvis, _actor.joints.Wing_L, _actor.joints.Wing_R,
        feet, knees, _actor.tips)
    for node in _actor.model.find_children("*", "MeshInstance3D", true, false):
        var mesh := node as MeshInstance3D
        WorldCelShading.apply_imported_character_surfaces(mesh)
        _sockets.register_mesh(mesh)
    var ink := OUTLINE_SCRIPT.new()
    ink.name = "ViewEdges"
    _actor.model.add_child(ink)
    _moves.setup(self, target, _actor, Vector3(player.position.x,0,player.position.z))
    _trails = KiteTrails.new()
    _trails.name = "KiteMotionTrails"
    add_child(_trails)
    _trails.bind_parts(_actor.joints, _actor.tips)
    _sample_kite()

# Compatibility sink for the inherited, hidden training HUD signals. No
# training projectile pool, timer, autonomous AI or physics callback exists.
class InactiveTrainingBridge extends Node3D:
    var can_fire := false
    func set_attack_type(_kind: int) -> void: pass
    func trigger_attack() -> void: pass
    func set_auto_fire(_on: bool) -> void: pass
    func set_head_destroyed(_gone: bool) -> void: pass
    func clear_live_attacks() -> void: pass

func _build_enemy_shooter() -> void:
    enemy_shooter = InactiveTrainingBridge.new()
    enemy_shooter.name = "InactiveTrainingBridge"
    enemy_shooter.process_mode = Node.PROCESS_MODE_DISABLED
    add_child(enemy_shooter)

func begin_mission_battle() -> void:
    if not _shared_ready or _live or _finished or _returning_to_nexus:
        return
    _live = true
    _moves.begin()
    if ResourceLoader.exists(MUSIC, "AudioStream"):
        var track := ResourceLoader.load(MUSIC, "AudioStream") as AudioStream
        if track != null:
            _music = AudioStreamPlayer.new()
            _music.name = "KiteBattleMusic"
            _music.stream = track
            _music.volume_db = -8.0
            _music.finished.connect(_music.play.bind(0.0))
            add_child(_music)
            _music.play()

func _make_battle_labels() -> void:
    var layer := CanvasLayer.new()
    layer.name = "KiteStatus"
    layer.layer = 30
    add_child(layer)
    _caption = _make_kite_label(layer, 186.0, 20, Color("#f0f8ff"))
    _integrity = _make_kite_label(layer, 216.0, 17, Color("#a4e4f5"))
    _make_debug_controls(layer)

func _make_kite_label(layer: CanvasLayer, top: float, size_px: int, tint: Color) -> Label:
    var line := Label.new()
    line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    line.add_theme_font_override("font", LaboTypography.equipment_font())
    line.add_theme_font_size_override("font_size", size_px)
    line.add_theme_color_override("font_color", tint)
    line.add_theme_color_override("font_outline_color", Color("#17252f"))
    line.add_theme_constant_override("outline_size", 4)
    layer.add_child(line)
    line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    line.offset_top = top
    line.offset_bottom = top + 30.0
    return line

func _refresh_labels() -> void:
    if _caption == null or _finished:
        return
    var action := _moves.title()
    if part_break_remaining > 0.0:
        action = "翼破壊"
    elif stagger_remaining > 0.0:
        action = "よろけ"
    if action != _last_action or _caption.text.is_empty():
        _last_action = action
        _caption.text = "KITE   /   " + (action if not action.is_empty() else "カイト")

func _refresh_integrity() -> void:
    if _integrity == null:
        return
    var status := _sockets.status_line()
    if _last_status != status:
        _last_status = status
        _integrity.text = "WING     " + status

func _sample_kite() -> void:
    if not _moves.dirty:
        return
    _actor.apply_pose(_moves.clip, _moves.clip_time, _moves.link)
    _actor.apply_lift(_moves.lift)
    _sockets.sync_volumes()
    _measure_kite()
    _moves.dirty = false

func _advance_target_motion(delta: float) -> void:
    _pending_contact = {}
    _visual_dt = 0.0
    if not _live or _returning_to_nexus or hit_stop_remaining > 0.0:
        return
    var stunned := stagger_remaining > 0.0 or part_break_remaining > 0.0
    if not stunned:
        _visual_dt = delta
    _pending_contact = _moves.advance(delta, player.global_position,
        _sockets.is_intact(KiteParts.LEFT), _sockets.is_intact(KiteParts.RIGHT), stunned)
    if _moves.can_grab(player.global_position):
        _try_grab()

func _finalize_target_pose(_delta: float) -> void:
    # Remove the dummy's bob before touching the rig or querying lock geometry.
    target.position.y = TARGET_BASE_HEIGHT
    target_collider.position.y = _moves.lift
    _sample_kite()
    _advance_move_fx()
    if _moves.passing:
        if target_collider.collision_layer != 0:
            target_collider.collision_layer = 0
    elif target_collider.collision_layer == 0:
        # A passing chassis never turns solid on top of the player's capsule.
        var p := target.to_local(player.global_position)
        var clearance := Vector2(maxf(0.0, absf(p.x) - SOLID_HALF), maxf(0.0, absf(p.z) - SOLID_HALF))
        if clearance.length() > PLAYER_COLLISION_RADIUS + 0.025:
            target_collider.collision_layer = TARGET_COLLISION_LAYER
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(target.position.x, -0.026, target.position.z)
    _refresh_labels()

func _end_move_fx(natural: bool = false) -> void:
    if _fx_id == 0 and not _flight_settling:
        return
    _trails.stop()
    _flight_settling = natural and _moves.wind.is_flight_scattering()
    if not _flight_settling:
        _moves.wind.end_flight()
    _fx_id = 0
    _airborne_last = false

func _advance_move_fx() -> void:
    if _moves.phase != "attack":
        if _fx_id != 0:
            _end_move_fx(_moves.phase == "idle")
        if _flight_settling and _visual_dt > 0.0:
            _moves.wind.set_flight_sample(Vector3.ZERO, _visual_dt, false)
            if not _moves.wind.is_flight_scattering():
                _end_move_fx()
        return
    if _visual_dt <= 0.0:
        return
    if _moves.id != _fx_id:
        _end_move_fx()
        _fx_id = _moves.id
        _trails.begin_attack(_fx_id)
        _moves.wind.begin_flight()
    var air := _moves.airborne
    if air or _airborne_last or _moves.wind.is_flight_scattering():
        _moves.wind.set_flight_sample((_actor.joints.Shell as Node3D).global_position, _visual_dt, air)
    _airborne_last = air
    _trails.sample_motion(_moves.trailing, _visual_dt)

func _update_enemy_fire_eligibility() -> void:
    # Guard state is now up to date. Consume this tick's single contact via
    # SERA's existing shield costs, armor, hit reaction and knockout path.
    if _pending_contact.is_empty():
        return
    var hit := _pending_contact
    _pending_contact = {}
    if not _live or _returning_to_nexus or target_hp <= 0 or player_hp <= 0.0:
        return
    var power := float(hit.damage) / float(ENEMY_ATTACK_HP_DAMAGE[2])
    _on_enemy_projectile_hit(player.global_position, hit.direction, false, 2, false, power)

# --- 天鉤・反転落とし ----------------------------------------------------

## ガードは崩してつかむ。ステップ・跳躍・後方宙返りの最中はつかめない。
func _try_grab() -> void:
    if _held or not _live or player_hp <= 0.0 or down_remaining > 0.0 or training_ko_remaining > 0.0:
        return
    if step_active or back_somersault_active or jump_active or landing_active:
        return
    if guard_active:
        _set_guard(false)
    var push := player.global_position - target.global_position
    _begin_damage_reaction(Vector3(push.x, 0.0, push.z))
    if not damage_reaction_active:
        return
    if _held_tilt == 0.0:
        _held_rest = (rig as Node3D).position
    _held = true
    _held_time = 0.0
    _held_gap = player.global_position + Vector3.UP * HELD_CHEST - _moves.grip()
    _moves.holding = true

func _advance_damage_knockback(delta: float) -> void:
    if not _held:
        super._advance_damage_knockback(delta)
        return
    if not _moves.holding or player_hp <= 0.0 or target_hp <= 0 or _finished:
        _release_grab()
        return
    _held_time += delta
    # つかんだ瞬間のずれは、手の中へゆっくり寄せる
    var at := _moves.grip() - Vector3.UP * HELD_CHEST + _held_gap * (1.0 - smoothstep(0.0, 0.16, _held_time))
    at.y = maxf(0.0, at.y)
    player.global_position = at
    player.velocity = Vector3.ZERO
    if _moves.thrown():
        var push := Vector3.BACK.rotated(Vector3.UP, target.rotation.y)
        _release_grab()
        player.global_position.y = 0.0
        _moves.show_shock(player.global_position, 1.3)
        _on_enemy_projectile_hit(player.global_position, push, false, 2, false,
            float(_moves.throw_damage()) / float(ENEMY_ATTACK_HP_DAMAGE[2]))

func _release_grab() -> void:
    if not _held:
        return
    _held = false
    _moves.holding = false
    damage_reaction_active = false
    damage_knockback_direction = Vector3.ZERO
    damage_knockback_elapsed = 0.0
    passive_fall_velocity = 0.0
    if is_instance_valid(rig) and bool(rig.get("loading_ok")):
        rig.call("finish_damage", false)

func _resolve_passive_vertical_motion(delta: float, before_y: float, owns: bool) -> void:
    if _held:
        passive_fall_velocity = 0.0
        player.position.y = before_y
        return
    super._resolve_passive_vertical_motion(delta, before_y, owns)

func _physics_process(delta: float) -> void:
    super._physics_process(delta)
    if not is_instance_valid(rig) or not (_held or _held_tilt != 0.0):
        return
    # 運ばれる間だけ、見た目を胸を軸に傾ける。当たりのカプセルは立てたまま
    var want := 0.62 * smoothstep(0.10, 0.45, _held_time) if _held else 0.0
    _held_tilt = move_toward(_held_tilt, want, delta * (3.2 if _held else 6.0))
    var pivot := Vector3.UP * HELD_CHEST
    var lean := Basis(Vector3.RIGHT, _held_tilt)
    var node := rig as Node3D
    node.rotation.x = _held_tilt
    node.position = _held_rest + (pivot - lean * pivot)

# --- 技デバッグ ----------------------------------------------------------

func _debug_button(key: String, caption: String, size_px: int, callback: Callable) -> Button:
    var b := Button.new()
    b.name = key
    b.text = caption
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_override("font", LaboTypography.equipment_font())
    b.add_theme_font_size_override("font_size", size_px)
    b.pressed.connect(callback)
    return b

func _pin_debug(node: Control, left: float, top: float, right: float, bottom: float) -> void:
    node.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    node.offset_left = left
    node.offset_right = right
    node.offset_top = top
    node.offset_bottom = bottom

func _make_debug_controls(layer: CanvasLayer) -> void:
    _debug_toggle = _debug_button("KiteDebugToggle", "技デバッグ", 18, _toggle_debug)
    layer.add_child(_debug_toggle)
    _pin_debug(_debug_toggle, -146, 239, -14, 285)
    _debug_replay = _debug_button("KiteDebugReplay", "もう一度", 18, func() -> void: _select_move(_debug_last))
    layer.add_child(_debug_replay)
    _pin_debug(_debug_replay, -146, 291, -14, 337)
    _debug_replay.hide()

func _toggle_debug() -> void:
    if not _live or _finished or _returning_to_nexus:
        return
    if _debug_panel == null:
        _debug_panel = GridContainer.new()
        _debug_panel.name = "KiteDebugPanel"
        _debug_panel.columns = 2
        _debug_panel.mouse_filter = Control.MOUSE_FILTER_STOP
        _debug_toggle.get_parent().add_child(_debug_panel)
        _pin_debug(_debug_panel, -470, 291, -14, 291)
        _debug_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
        _debug_auto = _debug_button("ModeAuto", "", 17, _toggle_automatic)
        _add_debug_row(_debug_auto)
        _add_debug_row(_debug_button("Close", "閉じる", 17, _toggle_debug))
        for n in range(1, KiteMoves.COUNT + 1):
            _add_debug_row(_debug_button("Move%02d" % n, "%02d  %s" % [n, KiteMoves.name_of(n)], 17, _select_move.bind(n)))
    else:
        _debug_panel.visible = not _debug_panel.visible
    _refresh_debug()

func _add_debug_row(b: Button) -> void:
    b.custom_minimum_size = Vector2(226, 45)
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    _debug_panel.add_child(b)

func _toggle_automatic() -> void:
    _moves.set_automatic(not _moves.automatic)
    _refresh_debug()

func _select_move(n: int) -> void:
    if n == 0 or not _live or _finished or _returning_to_nexus:
        return
    _debug_last = n
    _moves.select_attack(n)
    if _debug_panel != null:
        _debug_panel.hide()
    _refresh_debug()

func _refresh_debug() -> void:
    var open := _debug_panel != null and _debug_panel.visible
    if _debug_auto != null:
        _debug_auto.text = "自動で攻撃  " + ("ON" if _moves.automatic else "OFF")
    _debug_toggle.text = "技デバッグ" if _moves.automatic else "技を選ぶ"
    _debug_replay.visible = not open and not _moves.automatic and _debug_last != 0

func _pointer_on_step_hud(pos: Vector2) -> bool:
    # Reserve only the visible buttons; they get the real GUI event and no
    # SERA attack or drag is synthesized from the same touch.
    for area: Control in [_debug_toggle, _debug_replay, _debug_panel]:
        if area != null and area.is_visible_in_tree() and area.get_global_rect().has_point(pos):
            return true
    return super._pointer_on_step_hud(pos)

func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float,
        weak_stagger: float, extension: float) -> Dictionary:
    var before := stagger_remaining
    var result := super._apply_target_part_damage(kind, raw_attack, raw_break, weak_stagger, extension)
    _refresh_integrity()
    if bool(result.get("broken",false)):
        _actor.set_broken_wings(not _sockets.is_intact(KiteParts.LEFT),not _sockets.is_intact(KiteParts.RIGHT))
        _moves.dirty = true
    if target_hp <= 0:
        _finish_sortie("KITE   /   撃破", true)
    elif bool(result.get("broken", false)) or (stagger_remaining > 0.0 and before <= 0.0):
        _pending_contact = {}
        _end_move_fx()
        _moves.interrupt()
        _refresh_labels()
    return result

func _tick_target_respawn(_delta: float) -> void:
    # A sortie has one boss life. The next deployment instantiates a new rig.
    if target_hp <= 0:
        _finish_sortie("KITE   /   撃破", true)

func _begin_training_ko() -> void:
    if not _finished:
        super._begin_training_ko()
        _finish_sortie("作戦終了")

func _finish_sortie(message: String, defeated: bool = false) -> void:
    if _finished:
        return
    _finished = true
    _live = false
    _release_grab()
    if _held_tilt != 0.0:
        # 運ばれている最中に決着したら、ここで立たせる(この後は物理が進まない)
        _held_tilt = 0.0
        (rig as Node3D).rotation.x = 0.0
        (rig as Node3D).position = _held_rest
        player.global_position.y = 0.0
    for area: Control in [_debug_toggle, _debug_replay, _debug_panel]:
        if area != null:
            area.hide()
    _end_move_fx()
    if defeated:
        _falling = true
        _moves.fall()
    else:
        _moves.stop()
    _pending_contact = {}
    _caption.text = message
    _integrity.text = "WING     " + _sockets.status_line()
    set_physics_process(false)
    set_process_input(false)
    set_process_unhandled_key_input(false)
    await get_tree().create_timer(3.0 if defeated else 2.0, false).timeout
    if is_inside_tree() and not _returning_to_nexus:
        _request_return_to_nexus()

func _process(delta: float) -> void:
    super._process(delta)
    # Physics is already off once the sortie is decided; only the fall plays on.
    if _falling and not _returning_to_nexus:
        _moves.advance(minf(delta, 0.05), player.global_position, false, false, false)
        _sample_kite()

func _acquire_stable_camera_part(delta: float, current_broken: bool) -> void:
    # main.gd calls this only after the last buffered hit/link window.
    # Reacquisition goes through BODY once, even in MANUAL mode.
    if current_broken:
        locked_target_part_id = ""
        auto_lock_initialized = true
        auto_lock_pending_part = ""
        auto_lock_pending_elapsed = 0.0
        return
    super._acquire_stable_camera_part(delta, false)

func _switch_lock_screen_direction(direction: int) -> void:
    if direction == 0 or auto_lock_enabled or camera == null or not _live:
        return
    if _combo_lock_retention_active() or training_ko_remaining > 0.0:
        return
    # Shared manual selection uses "" as its no-result sentinel. KITE needs
    # BODY as an explicit selectable entry between the two wing roots.
    var order: Array[String] = [""]
    var screen_x := {"": camera.unproject_position(_sockets.get_part_aim_world("")).x}
    for id in KiteParts.WINGS:
        if not _sockets.is_intact(id):
            continue
        var aim := _sockets.get_part_aim_world(id)
        if camera.is_position_behind(aim):
            continue
        var x := camera.unproject_position(aim).x
        var index := 0
        while index < order.size() and screen_x[order[index]] <= x:
            index += 1
        order.insert(index, id)
        screen_x[id] = x
    var current := order.find(locked_target_part_id)
    if current < 0:
        locked_target_part_id = ""
    else:
        locked_target_part_id = order[posmod(current + signi(direction), order.size())]
    manual_part_lock_active = true
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0
    _update_target_marker_projection()

func _current_lock_aim_world() -> Vector3:
    return camera_target_render_position + _sockets.get_part_local_aim(locked_target_part_id)

func _target_hit_aabb() -> AABB:
    return _sockets.get_part_aabb("")

func _distance_to_cube_surface(pos: Vector3) -> float:
    var box := _target_hit_aabb()
    var nearest := pos.clamp(box.position, box.end)
    return Vector2(nearest.x - pos.x, nearest.z - pos.z).length()

func _distance_to_attack_target_surface(pos: Vector3) -> float:
    # Retain the usual reach, but keep the horizontal assist from awarding
    # ground strikes on a chassis that has already cleared the player.
    var distance := super._distance_to_attack_target_surface(pos)
    var id := locked_target_part_id if _locked_part_hit_volume_available() else ""
    var vertical := maxf(0.0, _sockets.get_part_aabb(id).position.y - pos.y - PLAYER_COLLISION_HEIGHT)
    return Vector2(distance, vertical).length()

func _visible_hit_surface(hit: Vector3) -> Vector3:
    var box := _target_hit_aabb()
    return hit.clamp(box.position, box.end)

func _measure_kite() -> void:
    # Store offsets once per physics sample. A missing tip cannot enlarge the
    # camera envelope after that wing is lost. Add a little armor clearance.
    _corners.clear()
    for point in _actor.markers:
        if point.is_visible_in_tree():
            # The nose swings overhead for a moment while unfolding. Following it
            # would pump the camera in and out on every transformation.
            var offset := point.global_position - target.global_position
            offset.y = minf(offset.y, _moves.headroom())
            _corners.append(offset)

func _minimum_boost_camera_radius() -> float:
    var safe := super._minimum_boost_camera_radius()
    var area := get_viewport().get_visible_rect().size
    if _corners.is_empty() or area.x <= 1.0 or area.y <= 1.0:
        return safe
    var aspect := area.x / area.y
    var tan_v := tan(deg_to_rad(camera.fov) * 0.5)
    var tan_h := tan_v * aspect
    if camera.keep_aspect == Camera3D.KEEP_WIDTH:
        tan_h = tan_v
        tan_v = tan_h / aspect
    var radial := Vector3(sin(camera_yaw), CAMERA_ELEVATION_RATIO, cos(camera_yaw))
    var scale_factor := radial.length()
    var outward := radial / scale_factor
    var right := camera.global_basis.x.normalized()
    var up := camera.global_basis.y.normalized()
    var focus := Vector3(camera_focus_follow_xz.x, TARGET_BASE_HEIGHT - CAMERA_FOCUS_DROP,
        camera_focus_follow_xz.y)
    for offset in _corners:
        safe = maxf(safe, _camera_radius_for_safe_point(camera_target_render_position + offset,
            focus, right, up, outward, scale_factor, tan_h, tan_v, 0.056, 0.205, TARGET_FRAME_BOTTOM))
    return safe

func _adaptive_camera_yaw(player_bearing: float, delta: float) -> float:
    # Preserve the player's reference direction through the crossing. Track
    # the departing target gradually, using the same continuous frame fit.
    if _moves.airborne:
        return camera_yaw
    var desired := super._adaptive_camera_yaw(player_bearing, delta)
    return rotate_toward(camera_yaw, desired, deg_to_rad(115.0) * delta)

func _stable_shoulder_camera_yaw(player_bearing: float, delta: float) -> float:
    return _adaptive_camera_yaw(player_bearing, delta)

func _enforce_screen_edge(bearing: float, delta: float) -> void:
    if not _moves.airborne:
        super._enforce_screen_edge(bearing, delta)
