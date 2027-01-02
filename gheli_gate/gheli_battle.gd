extends "res://scripts/main.gd"
## ガトリングヘリの出撃先。機体・時間割・弾の見た目はこのフォルダが持ち、
## 自機の操作、武器、盾、ENは共通の戦闘がそのまま受け持つ。
const Actor = preload("res://gheli_gate/gheli_actor.gd")
const Body = preload("res://gheli_gate/gheli_body.gd")
const Moves = preload("res://gheli_gate/gheli_moves.gd")
const Tuning = preload("res://gheli_gate/gheli_tuning.gd")
const MUSIC := "res://assets/neural_flow_loop.ogg"
const ENTRY_Z := -10.0
## 自機が入れない範囲。浮いた機体の真下と、両腕の砲の内側。
const SOLID := 1.85
## 1コマに進むステップの上限。大きな機体の縁を抜けた瞬間に、遅れを取り戻して跳ぶのを防ぐ。
const STEP_TICK_MAX := 0.5
## 画面に収める点。機首、尾、ローターの端、砲。
const FRAME := [Vector3(0, 3.0, 2.4), Vector3(0, 4.4, -3.6), Vector3(1.9, 4.7, 0), Vector3(-1.9, 4.7, 0), Vector3(2.2, 1.0, 1.6), Vector3(-2.2, 1.0, 1.6)]
## 強い着地の縦揺れ(RULES_EFFECTS_ja.md の値)
const JOLT_SCREEN := 0.036
const JOLT_BOUNCES := 7.5
const JOLT_DECAY := 9.0
var _actor := Actor.new()
var _moves := Moves.new()
var _body := Body.new()
var _shared_ready := false
var _live := false
var _finished := false
var _closing := false
var _pending: Array[Dictionary] = []
var _jolt := 0.0
var _jolt_t := 0.0
var last_blow_tag := ""            # 最後に受けた技の名前(試行の集計)
var _caption: Label
var _music: AudioStreamPlayer
var show_dev := Edition.dev():       # 技の名前と技デバッグ。見せる動画では消す
    set(on):
        show_dev = on
        if _debug_toggle != null: _debug_toggle.visible = on
var _debug_toggle: Button
var _debug_panel: VBoxContainer
var _debug_auto: Button


# 訓練用の隠れた操作が呼ぶ相手。弾もAIも持たない。
class InactiveTrainingBridge extends Node3D:
    var can_fire := false
    func set_attack_type(_kind: int) -> void: pass
    func trigger_attack() -> void: pass
    func set_auto_fire(_on: bool) -> void: pass
    func set_head_destroyed(_gone: bool) -> void: pass
    func clear_live_attacks() -> void: pass


func _ready() -> void:
    if not _actor.load_model(TARGET_BASE_HEIGHT):
        _actor.free()
        _body.free()
        push_error("GATLING HELI: unable to load the encounter model")
        set_process(false)
        set_physics_process(false)
        set_process_input(false)
        set_process_unhandled_key_input(false)
        _request_return_to_nexus.call_deferred()
        return
    _shared_ready = true
    BittaranTuning.begin(false)
    Tuning.begin()
    _prepare_boss_tuning("キラービー", Tuning)
    _shield_rules()
    super._ready()
    if angle_debug_button != null:
        angle_debug_button.hide()
    _make_labels()
    if get_tree().root.get_node_or_null("NexusMissionTransition") == null:
        begin_mission_battle.call_deferred()


func _exit_tree() -> void:
    if _shared_ready:
        _moves.stop()
        super._exit_tree()


func _record_sera_save(method: String, arguments: Array = []) -> void:
    # 訓練の記録にも、ほかのボスの戦果にも数えない。
    if method == "record_game_time":
        super._record_sera_save(method, arguments)


func _target_health_cap() -> int:
    return roundi(Tuning.boss_hp)


## 回避、EN、盾、怯みの手触りは、ビットタラン戦と同じ
func _bittaran_tuned() -> bool:
    return true


func _load_part_stats() -> void:
    super._load_part_stats()
    part_stats["max_hp"] = roundf(float(part_stats.get("max_hp", 320.0)) * Tuning.sera_hp / 320.0)
    player_hp = float(part_stats["max_hp"])


func _shield_rules() -> void:
    BittaranTuning.guard_cost = Tuning.guard_cost
    BittaranTuning.guard_back = Tuning.guard_back
    BittaranTuning.guard_regen = Tuning.guard_regen


func _dodge_first() -> bool:
    return _live and _moves.menacing()


func _start_attack() -> bool:
    return false if _moves.arriving() else super._start_attack()


func _build_target() -> void:
    target_hp = _target_health_cap()
    var scaffold := TARGET_SCAFFOLD.create_anchor(self, Vector3(0, TARGET_BASE_HEIGHT, ENTRY_Z),
        Vector3(2.0 * SOLID, 2.9, 2.0 * SOLID), TARGET_COLLISION_LAYER)
    target = scaffold.target
    target_mesh = scaffold.marker
    target_mesh.hide()
    target_material = target_mesh.material_override as StandardMaterial3D
    target_collider = scaffold.collider
    # 向きが変わっても自機を押しのけない、丸い囲みにする。
    var round_body := CapsuleShape3D.new()
    round_body.radius = SOLID
    round_body.height = SOLID * 2.0 + 2.4
    var solid := target_collider.get_node("TargetBoxCollision") as CollisionShape3D
    solid.shape = round_body
    solid.position = Vector3(0.0, 1.2 - TARGET_BASE_HEIGHT, Body.AHEAD)
    target_floor_mark = TARGET_SCAFFOLD.add_floor_mark(self, target)
    # 親の補間だけを使う。関節まで補間すると、回るローターから枠線がずれる。
    _actor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    target.add_child(_actor)
    _body.name = "GatlingHeliBody"
    target_parts = _body
    target.add_child(_body)
    _body.bind(_actor.meshes)
    _body.arm(_actor)
    for mesh in _actor.meshes:
        WorldCelShading.apply_imported_character_surfaces(mesh)
    var ink := OUTLINE_SCRIPT.new()
    ink.name = "ViewEdges"
    _actor.model.add_child(ink)
    _moves.setup(self, target, _actor)
    if preload("res://scripts/sera_edition.gd").demo():
        for form in _actor.model.find_children("*_form", "MeshInstance3D", true, false):
            var plate := (form as MeshInstance3D).material_override as ShaderMaterial
            if plate != null and plate.shader == preload("res://gheli_gate/gheli_plate.gdshader"):
                _counter_armor.append(plate)
    _sync_body()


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
    var track := ResourceLoader.load(MUSIC, "AudioStream") as AudioStream if ResourceLoader.exists(MUSIC, "AudioStream") else null
    if track == null:
        return
    _music = AudioStreamPlayer.new()
    _music.name = "GatlingHeliMusic"
    _music.stream = track
    _music.volume_db = -8.0
    _music.finished.connect(_music.play.bind(0.0))
    add_child(_music)
    _music.play()


# --- 表示と技デバッグ ----------------------------------------------------

func _make_labels() -> void:
    var layer := CanvasLayer.new()
    layer.name = "GatlingHeliStatus"
    layer.layer = 30
    add_child(layer)
    _caption = Label.new()
    _caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _caption.add_theme_font_override("font", LaboTypography.equipment_font())
    _caption.add_theme_font_size_override("font_size", 20)
    _caption.add_theme_color_override("font_color", Color("#f0f8ff"))
    _caption.add_theme_color_override("font_outline_color", Color("#17252f"))
    _caption.add_theme_constant_override("outline_size", 4)
    layer.add_child(_caption)
    _caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    _caption.offset_top = 186.0
    _caption.offset_bottom = 216.0
    _refresh_caption()
    _debug_toggle = _debug_button("HeliDebugToggle", "技デバッグ", _toggle_debug)
    layer.add_child(_debug_toggle)
    _pin(_debug_toggle, -146.0, 239.0, 285.0)
    _debug_toggle.visible = show_dev
    _debug_panel = VBoxContainer.new()
    _debug_panel.name = "HeliDebugPanel"
    _debug_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    layer.add_child(_debug_panel)
    _pin(_debug_panel, -244.0, 291.0, 291.0)
    _debug_auto = _debug_button("ModeAuto", "", _toggle_automatic)
    _add_row(_debug_auto)
    for n in range(1, Moves.COUNT + 1):
        _add_row(_debug_button("Move%d" % n, "%d  %s" % [n, Moves.name_of(n)], _select_move.bind(n)))
    _debug_panel.hide()


func _refresh_caption() -> void:
    if _caption == null or _finished:
        return
    var action := "よろけ" if stagger_remaining > 0.0 else _moves.title()
    var line := "キラービー" + ("  HARD" if Tuning.level == "hard" else "") + ("   /   " + action if show_dev and not action.is_empty() else "")
    if _caption.text != line:
        _caption.text = line


func _debug_button(key: String, caption: String, callback: Callable) -> Button:
    var b := Button.new()
    b.name = key
    b.text = caption
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_override("font", LaboTypography.equipment_font())
    b.add_theme_font_size_override("font_size", 18)
    b.pressed.connect(callback)
    return b


func _add_row(b: Button) -> void:
    b.custom_minimum_size = Vector2(230, 46)
    b.alignment = HORIZONTAL_ALIGNMENT_LEFT
    _debug_panel.add_child(b)


func _pin(node: Control, left: float, top: float, bottom: float) -> void:
    node.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    node.offset_left = left
    node.offset_right = -14.0
    node.offset_top = top
    node.offset_bottom = bottom


func _toggle_debug() -> void:
    if _live and not _finished and not _returning_to_nexus:
        _debug_panel.visible = not _debug_panel.visible
        _refresh_debug()


func _toggle_automatic() -> void:
    _moves.set_automatic(not _moves.automatic)
    _refresh_debug()


func _select_move(n: int) -> void:
    if _live and not _finished and not _returning_to_nexus:
        _moves.select_attack(n)
        _refresh_debug()


func _refresh_debug() -> void:
    _debug_auto.text = "自動で攻撃  " + ("ON" if _moves.automatic else "OFF")


func _pointer_on_step_hud(pos: Vector2) -> bool:
    # 見えているボタンの上だけ、自機の操作に渡さない。
    for area: Control in [_debug_toggle, _debug_panel]:
        if area != null and area.is_visible_in_tree() and area.get_global_rect().has_point(pos):
            return true
    return super._pointer_on_step_hud(pos)


# --- 1コマの流れ ---------------------------------------------------------

func _hub() -> Vector3:
    return target.global_position + Vector3(0.0, -TARGET_BASE_HEIGHT, Body.AHEAD).rotated(Vector3.UP, target.rotation.y)


func _sync_body() -> void:
    var low := minf(_actor.muzzle("L").origin.y, _actor.muzzle("R").origin.y) - 0.3
    _body.sync_volume(_hub(), clampf(low, 0.1, 1.2) if _moves.height() < 4.4 else low, _actor.body_point())
    # 上を飛んでいる間は下を通れる。重なって降りた時は、外へ出てから壁に戻る
    if not _moves.solid:
        target_collider.collision_layer = 0
    elif target_collider.collision_layer == 0 and player != null and _floor_gap() > SOLID + PLAYER_COLLISION_RADIUS + 0.02:
        target_collider.collision_layer = TARGET_COLLISION_LAYER


func _floor_gap() -> float:
    var hub := _hub()
    return Vector2(hub.x - player.global_position.x, hub.z - player.global_position.z).length()


## 降りて来た機体や寄って来た機体が自機に重なったら、外へ静かに押し出す
func _push_out(delta: float) -> void:
    if not _moves.solid or damage_reaction_active and damage_blow in [Blowback.BLOW, Blowback.FALL]:
        return
    var short := SOLID + PLAYER_COLLISION_RADIUS - _floor_gap()
    if short > 0.01:
        var away := player.global_position - _hub()
        away.y = 0.0
        player.global_position += (away.normalized() if away.length() > 0.05 else target.global_basis.z) * minf(short, 5.0 * delta)


func _advance_target_motion(delta: float) -> void:
    _pending.clear()
    if not _live or _returning_to_nexus or hit_stop_remaining > 0.0:
        return
    _moves.health = float(target_hp) / maxf(1.0, Tuning.boss_hp)
    _moves.advance(delta, player.global_position, stagger_remaining > 0.0)
    _pending.append_array(_moves.hits)
    _update_counter(_moves.attack_serial, _moves.phase == "attack" and _moves.slack > 0.0)
    _moves.hits.clear()


func _finalize_target_pose(delta: float) -> void:
    # 訓練の的の上下動は使わない。
    target.position.y = TARGET_BASE_HEIGHT
    target_collider.position.y = 0.0
    _sync_body()
    _push_out(delta)
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(target.position.x, -0.026, target.position.z)
    _refresh_caption()


func _update_enemy_fire_eligibility() -> void:
    # 盾の状態がこのコマのものに更新された後で当てる。
    for hit in _pending:
        if _live and not _returning_to_nexus and target_hp > 0 and player_hp > 0.0:
            incoming_blow = hit.blow
            last_blow_tag = hit.tag
            BittaranTuning.guard_cost = Tuning.guard_cost * (Tuning.guard_heavy if hit.blow else 1.0)
            _on_enemy_projectile_hit(player.global_position, hit.direction, not hit.blow, 2, not hit.blow and damage_reaction_active,
                float(hit.damage) * Tuning.power / float(ENEMY_ATTACK_HP_DAMAGE[2]))
            incoming_blow = false
            _shield_rules()
    _pending.clear()


func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float,
        weak_stagger: float, extension: float) -> Dictionary:
    var before := stagger_remaining
    var rate := _moves.open_rate()
    _body.broke = ""
    var result := super._apply_target_part_damage(kind, roundi(raw_attack * rate), raw_break * rate, weak_stagger, extension)
    if _body.broke != "":
        _moves.wreck(Body.GUNS[_body.broke])
        _body.broke = ""
    if target_hp <= 0:
        _finish_sortie("キラービー   /   撃破", true)
    elif stagger_remaining > 0.0 and before <= 0.0:
        _pending.clear()
        _moves.interrupt()
        _refresh_caption()
    return result


func _tick_target_respawn(_delta: float) -> void:
    if target_hp <= 0:
        _finish_sortie("キラービー   /   撃破", true)


func _begin_training_ko() -> void:
    if not _finished:
        super._begin_training_ko()
        _finish_sortie("作戦終了")


func _finish_sortie(message: String, defeated: bool = false) -> void:
    if _finished:
        return
    _finished = true
    _light_counter(false)
    _live = false
    _pending.clear()
    _debug_toggle.hide()
    _debug_panel.hide()
    _closing = true
    if defeated:
        _moves.fall()
    else:
        _moves.stand_down()
    _caption.text = message
    _refresh_numeric_status_hud()
    set_physics_process(false)
    set_process_input(false)
    set_process_unhandled_key_input(false)
    await get_tree().create_timer(5.0 if defeated else 2.6, false).timeout
    if is_inside_tree() and not _returning_to_nexus:
        _request_return_to_nexus()


func _process(delta: float) -> void:
    super._process(delta)
    # 決着の後は物理が止まる。最後の動きだけを進める。
    if _closing and not _returning_to_nexus:
        _moves.advance(minf(delta, 0.05), player.global_position, false)
    if _shared_ready:
        _shake(delta)


## 強い着地で、画面が一度沈んで上下に弾む。自機から離れた着地ほど弱い
func _shake(delta: float) -> void:
    for j: Array in _moves.jolts:
        var away := Vector2(player.global_position.x - j[0].x, player.global_position.z - j[0].z).length()
        var depth := JOLT_SCREEN * float(j[1]) * lerpf(1.0, 0.5, smoothstep(2.0, 12.0, away))
        if depth > _jolt * exp(-JOLT_DECAY * _jolt_t):
            _jolt = depth
            _jolt_t = 0.0
    _moves.jolts.clear()
    if camera == null:
        return
    var bounce := 0.0
    if _jolt > 0.0:
        var fading := _jolt * exp(-JOLT_DECAY * _jolt_t)
        var tall := 2.0 * camera.global_position.distance_to(player.global_position) * tan(deg_to_rad(camera.fov) * 0.5)
        bounce = tall * fading * cos(TAU * JOLT_BOUNCES * _jolt_t)
        _jolt_t += delta
        if fading <= 0.0004:
            _jolt = 0.0
    camera.v_offset = bounce


func _move_player_swept(motion: Vector3, slide_on_wall: bool) -> void:
    super._move_player_swept(motion.limit_length(STEP_TICK_MAX) if step_active else motion, slide_on_wall)


# --- 間合いとカメラ ------------------------------------------------------

func _target_hit_aabb() -> AABB:
    return _body.get_part_aabb("")


## ロックは、機体の中心から見た自機の角度だけで選ぶ。距離、動き、直前のロック先は見ない
func _acquire_stable_camera_part(_delta: float, _current_broken: bool) -> void:
    if player == null or target == null or target_parts == null:
        return
    if not auto_lock_enabled:
        locked_target_part_id = ""
        return
    locked_target_part_id = LOCK_MANAGEMENT.flank(_moves.ground(), player.global_position, _body, "gun")
    auto_lock_initialized = true
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0


func _switch_lock_screen_direction(direction: int) -> void:
    if direction == 0 or auto_lock_enabled or camera == null or not _live:
        return
    if _combo_lock_retention_active() or training_ko_remaining > 0.0:
        return
    var order: Array[String] = [""]
    var screen_x := {"": camera.unproject_position(_body.get_part_aim_world("")).x}
    for id: String in Body.GUNS:
        var aim := _body.get_part_aim_world(id)
        if not _body.is_intact(id) or camera.is_position_behind(aim):
            continue
        var x := camera.unproject_position(aim).x
        var index := 0
        while index < order.size() and screen_x[order[index]] <= x:
            index += 1
        order.insert(index, id)
        screen_x[id] = x
    var current := order.find(locked_target_part_id)
    locked_target_part_id = "" if current < 0 else order[posmod(current + signi(direction), order.size())]
    manual_part_lock_active = true
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0
    _update_target_marker_projection()


func _current_lock_aim_world() -> Vector3:
    return camera_target_render_position + _body.get_part_local_aim(locked_target_part_id)


func _distance_to_cube_surface(pos: Vector3) -> float:
    var hub := _hub()
    return maxf(0.0, Vector2(hub.x - pos.x, hub.z - pos.z).length() - Body.REACH)


func _visible_hit_surface(hit: Vector3) -> Vector3:
    var hub := _hub()
    var arm := Vector2(hit.x - hub.x, hit.z - hub.z).limit_length(Body.REACH)
    var box := _target_hit_aabb()
    return Vector3(hub.x + arm.x, clampf(hit.y, box.position.y, box.end.y), hub.z + arm.y)


func _zoom_points() -> PackedVector3Array:
    var points := PackedVector3Array()
    for point: Vector3 in FRAME:
        points.append(camera_target_render_position + point.rotated(Vector3.UP, target.rotation.y) - Vector3.UP * TARGET_BASE_HEIGHT)
    return points


func _minimum_boost_camera_radius() -> float:
    var safe := super._minimum_boost_camera_radius()
    var area := get_viewport().get_visible_rect().size
    if area.x <= 1.0 or area.y <= 1.0:
        return safe
    var aspect := area.x / area.y
    var tan_v := tan(deg_to_rad(camera.fov) * 0.5)
    var tan_h := tan_v * aspect
    if camera.keep_aspect == Camera3D.KEEP_WIDTH:
        tan_h = tan_v
        tan_v = tan_h / aspect
    var radial := Vector3(sin(camera_yaw), CAMERA_ELEVATION_RATIO, cos(camera_yaw))
    var scale_factor := radial.length()
    var focus := Vector3(camera_focus_follow_xz.x, TARGET_BASE_HEIGHT - CAMERA_FOCUS_DROP, camera_focus_follow_xz.y)
    for point: Vector3 in FRAME:
        var offset := point.rotated(Vector3.UP, target.rotation.y) - Vector3.UP * TARGET_BASE_HEIGHT
        safe = maxf(safe, _camera_radius_for_safe_point(camera_target_render_position + offset, focus,
            camera.global_basis.x.normalized(), camera.global_basis.y.normalized(), radial / scale_factor,
            scale_factor, tan_h, tan_v, 0.04, 0.19, TARGET_FRAME_BOTTOM))
    return safe
