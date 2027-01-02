extends "res://scripts/main.gd"
## バイシクルスターの出撃先。機体、技の時計、土と音はこのフォルダが持ち、
## 自機の操作、武器、盾、ENは共通の戦闘がそのまま受け持つ。
const Actor = preload("res://bikeman_gate/bikeman_actor.gd")
const Body = preload("res://bikeman_gate/bikeman_body.gd")
const Moves = preload("res://bikeman_gate/bikeman_rush.gd")
const Tuning = preload("res://bikeman_gate/bikeman_tuning.gd")
const DebugPanel = preload("res://bikeman_gate/bikeman_debug.gd")
const MUSIC := "res://assets/neural_flow_loop.ogg"
const ENTRY_Z := -9.0
## 自機が入れない範囲。主翼のまわりと、落ちた後の基部のまわり。
const SOLID := 0.85
const SOLID_LOW := 1.45
## 1コマに進むステップの上限。大きな機体の縁を抜けた瞬間に、遅れを取り戻して跳ぶのを防ぐ。
const STEP_TICK_MAX := 0.5
## 待機の機体が収まる点。主翼がある間と、落ちた後。
const FRAME := [Vector3(1.75, 0, 1.75), Vector3(-1.75, 0, -1.75), Vector3(1.75, 7.9, 0), Vector3(-1.75, 7.9, 0), Vector3(0, 7.9, 1.75), Vector3(0, 7.9, -1.75)]
const FRAME_LOW := [Vector3(2.2, 0, 2.2), Vector3(-2.2, 0, -2.2), Vector3(2.0, 5.4, 0), Vector3(-2.0, 5.4, 0), Vector3(0, 5.4, 2.0), Vector3(0, 5.4, -2.0)]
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
var _round: CylinderShape3D
var _jolt_t := 0.0
var last_blow_tag := ""            # 最後に受けた技の名前(試行の集計)
var _caption: Label
var _music: AudioStreamPlayer
var _framed := 0.0                 # 0 主翼がある時の引き、1 落ちた後の引き
var show_dev := Edition.dev():       # 技の名前と技デバッグ。見せる動画では消す
    set(on):
        show_dev = on
        if _debug != null: _debug.allow = on
var _debug: DebugPanel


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
        push_error("BICYCLE STAR: unable to load the encounter model")
        set_process(false)
        set_physics_process(false)
        set_process_input(false)
        set_process_unhandled_key_input(false)
        _request_return_to_nexus.call_deferred()
        return
    _shared_ready = true
    BittaranTuning.begin(false)
    Tuning.begin()
    _prepare_boss_tuning("バイシクルスター", Tuning)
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
    _round = CylinderShape3D.new()
    _round.radius = SOLID
    _round.height = 4.0
    var shape := target_collider.get_node("TargetBoxCollision") as CollisionShape3D
    shape.shape = _round
    shape.position = Vector3(0.0, 2.0 - TARGET_BASE_HEIGHT, 0.0)
    target_floor_mark = TARGET_SCAFFOLD.add_floor_mark(self, target)
    # 親の補間だけを使う。関節まで補間すると、枠線がずれる。
    _actor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    target.add_child(_actor)
    _body.name = "BicycleStarBody"
    target_parts = _body
    target.add_child(_body)
    _body.bind(_actor.meshes, _actor)
    for mesh in _actor.meshes:
        WorldCelShading.apply_imported_character_surfaces(mesh)
    var ink := OUTLINE_SCRIPT.new()
    ink.name = "ViewEdges"
    _actor.model.add_child(ink)
    _moves.setup(self, target, _actor)
    _sync_body()


func _build_boss_tuning() -> void:
    super._build_boss_tuning()
    _boss_panel.closed.connect(_whole_panel)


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
    _music.name = "BicycleStarMusic"
    _music.stream = track
    _music.volume_db = -8.0
    _music.finished.connect(_music.play.bind(0.0))
    add_child(_music)
    _music.play()


# --- 表示と技デバッグ ----------------------------------------------------

func _make_labels() -> void:
    var layer := CanvasLayer.new()
    layer.name = "BicycleStarStatus"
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
    if show_dev:
        _debug = DebugPanel.new()
        _debug.battle = self
        _debug.moves = _moves
        # 止めてもタッチが届くよう、共通の「調整」と同じく、戦闘の画面の外に置く
        var over := CanvasLayer.new()
        over.name = "BicycleStarDebug"
        over.layer = 96
        var screen := get_tree().current_scene
        (screen if screen != null and screen.is_ancestor_of(self) else self).add_child.call_deferred(over)
        over.add_child(_debug)


func _refresh_caption() -> void:
    if _caption == null or _finished:
        return
    var action := "よろけ" if stagger_remaining > 0.0 else _moves.title()
    var line := "バイシクルスター" + ("  HARD" if Tuning.level == "hard" else "") + ("   /   " + action if show_dev and not action.is_empty() else "")
    if _caption.text != line:
        _caption.text = line


func _input(event: InputEvent) -> void:
    if _debug != null and _live and _debug.opened_by(event):
        get_viewport().set_input_as_handled()
        _release_tuning_input()
        return
    super._input(event)


## 主翼を残り n にする(技デバッグ)。0 なら、その場で壊す
func debug_wing(left: float) -> void:
    if not _live or not _body.is_intact(Body.WING):
        return
    _cut(maxi(1, ceili(float(_body.parts[Body.WING].integrity) - left)))


## 基部を残り n にする。0 なら撃破
func debug_base(left: float) -> void:
    if not _live:
        return
    debug_wing(0.0)
    _cut(maxi(1, ceili(float(_body.parts[Body.BASE].integrity) - left)))


func _cut(amount: int) -> void:
    var hit := _body.apply_part_hit(_body.live_id(), ceilf(amount / (1.0 - Body.DEFENSE)), 0.0)
    target_hp = maxi(0, target_hp - int(hit.body_damage))
    _refresh_hp_bar()
    _after_hit()


func debug_restart() -> void:
    if _boss_panel != null:
        _restart_tuned_battle()
    elif not _returning_to_nexus:
        _returning_to_nexus = true
        get_tree().reload_current_scene.call_deferred()


## 技1つの調整を、共通の「調整」画面で開く。n が 0 なら、いつもの全部の画面
func debug_edit(n: int) -> bool:
    if _boss_panel == null or _boss_tune == null:
        return false
    _release_tuning_input()
    var rows: Array = []
    for item: Array in Tuning.MOVE_ITEMS:
        var row := item.duplicate()
        row[0] = "%s_%d" % [item[0], n]
        rows.append(row)
    _boss_panel.groups = [["技 %d  %s" % [n, Moves.NAMES[n]], rows]]
    _boss_panel.heading = "技ごとの調整"
    _boss_panel.last_fight = "動かした値は、すぐ効きます。"
    _boss_tune.only = rows.map(func(row: Array) -> String: return row[0])
    _boss_panel.open()
    return true


func tuning_open() -> bool:
    return _boss_panel != null and _boss_panel.visible


func _whole_panel() -> void:
    _boss_panel.groups = _boss_tune.groups
    _boss_panel.heading = _boss_tune.heading()
    _boss_tune.only = []


func _open_boss_tuning(event: InputEvent) -> bool:
    if not super._open_boss_tuning(event):
        return false
    _boss_panel.last_fight = "すぐ効きます。体力と主翼の耐久だけは、最初からの時に効きます。"
    _boss_panel.queue_redraw()
    return true


# --- 1コマの流れ ---------------------------------------------------------

func _hub() -> Vector3:
    return Vector3(_body._aim.x, 0.0, _body._aim.z) if _moves.low else _moves.hub()


func _solid_now() -> float:
    return SOLID_LOW if _moves.low else SOLID


func _sync_body() -> void:
    _body.sync_volume()
    _round.radius = _solid_now()
    var hub := _hub() - _moves.hub()
    target_collider.get_node("TargetBoxCollision").position = Vector3(hub.x, 2.0 - TARGET_BASE_HEIGHT, hub.z).rotated(Vector3.UP, -target.rotation.y)
    # 上を飛んでいる間は下を通れる。重なって降りた時は、外へ出てから壁に戻る
    if not _moves.solid:
        target_collider.collision_layer = 0
    elif target_collider.collision_layer == 0 and player != null and _floor_gap() > _solid_now() + PLAYER_COLLISION_RADIUS + 0.02:
        target_collider.collision_layer = TARGET_COLLISION_LAYER


func _floor_gap() -> float:
    var hub := _hub()
    return Vector2(hub.x - player.global_position.x, hub.z - player.global_position.z).length()


## 降りて来た機体や寄って来た機体が自機に重なったら、外へ静かに押し出す
func _push_out(delta: float) -> void:
    if not _moves.solid or damage_reaction_active and damage_blow in [Blowback.BLOW, Blowback.FALL]:
        return
    var short := _solid_now() + PLAYER_COLLISION_RADIUS - _floor_gap()
    if short > 0.01:
        var away := player.global_position - _hub()
        away.y = 0.0
        player.global_position += (away.normalized() if away.length() > 0.05 else target.global_basis.z) * minf(short, 5.0 * delta)


func _advance_target_motion(delta: float) -> void:
    _pending.clear()
    if not _live or _returning_to_nexus or hit_stop_remaining > 0.0:
        return
    _moves.wing = _body.wing_share()
    _moves.base = _body.base_share()
    _moves.advance(delta, player.global_position, stagger_remaining > 0.0)
    _pending.append_array(_moves.hits)
    _moves.hits.clear()


func _finalize_target_pose(delta: float) -> void:
    # 訓練の的の上下動は使わない。
    target.position.y = TARGET_BASE_HEIGHT
    target_collider.position.y = 0.0
    _sync_body()
    _push_out(delta)
    if target_floor_mark != null:
        var under := _hub()
        target_floor_mark.position = Vector3(under.x, -0.026, under.z)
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
    var result := super._apply_target_part_damage(kind, roundi(raw_attack * rate), raw_break * rate, weak_stagger, extension)
    _after_hit()
    if _live and stagger_remaining > 0.0 and before <= 0.0 and _moves.phase != "down":
        _pending.clear()
        _moves.interrupt()
        _refresh_caption()
    return result


func _after_hit() -> void:
    if _body.broke:
        _body.broke = false
        _pending.clear()
        stagger_remaining = 0.0
        stagger_value = 0.0
        _moves.lose_wing()
        _acquire_stable_camera_part(0.0, true)
        _refresh_caption()
    if target_hp <= 0:
        _finish_sortie("バイシクルスター   /   撃破", true)


func _on_shield_shattered() -> void:
    if Tuning.chase:
        _moves.crack(Blowback.seconds(Blowback.KNOCK))


func _tick_target_respawn(_delta: float) -> void:
    if target_hp <= 0:
        _finish_sortie("バイシクルスター   /   撃破", true)


func _begin_training_ko() -> void:
    if not _finished:
        super._begin_training_ko()
        _finish_sortie("作戦終了")


func _finish_sortie(message: String, defeated: bool = false) -> void:
    if _finished:
        return
    _finished = true
    _live = false
    _pending.clear()
    if _debug != null:
        _debug.allow = false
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
        _framed = move_toward(_framed, 1.0 if _moves.low else 0.0, delta * 0.5)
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


## ロックできるのは、いつも1か所だけ。主翼がある間は主翼、落ちた後は基部
func _acquire_stable_camera_part(_delta: float, _current_broken: bool) -> void:
    if player == null or target == null or target_parts == null:
        return
    locked_target_part_id = _body.live_id()
    auto_lock_initialized = true
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0


func _switch_lock_screen_direction(_direction: int) -> void:
    pass


func _current_lock_aim_world() -> Vector3:
    return camera_target_render_position + _body.get_part_local_aim(locked_target_part_id)


func _sword_reach() -> float:
    return Body.REACH_LOW if _moves.low else Body.REACH


func _distance_to_cube_surface(pos: Vector3) -> float:
    var hub := _hub()
    return maxf(0.0, Vector2(hub.x - pos.x, hub.z - pos.z).length() - _sword_reach())


func _visible_hit_surface(hit: Vector3) -> Vector3:
    var hub := _hub()
    var arm := Vector2(hit.x - hub.x, hit.z - hub.z).limit_length(_sword_reach())
    var box := _target_hit_aabb()
    return Vector3(hub.x + arm.x, clampf(hit.y, box.position.y, box.end.y), hub.z + arm.y)


## 画面に収める点。落ちた後は、低い形へゆっくり寄せる
func _frame_points() -> PackedVector3Array:
    var points := PackedVector3Array()
    for i in FRAME.size():
        var at: Vector3 = (FRAME[i] as Vector3).lerp(FRAME_LOW[i], _framed)
        points.append(at.rotated(Vector3.UP, target.rotation.y) + Vector3.UP * (_moves.lift() * (0.55 if at.y < 1.0 else 1.0) - TARGET_BASE_HEIGHT))
    return points


func _zoom_points() -> PackedVector3Array:
    var points := PackedVector3Array()
    for at in _frame_points():
        points.append(camera_target_render_position + at)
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
    for offset in _frame_points():
        safe = maxf(safe, _camera_radius_for_safe_point(camera_target_render_position + offset, focus,
            camera.global_basis.x.normalized(), camera.global_basis.y.normalized(), radial / scale_factor,
            scale_factor, tan_h, tan_v, 0.04, 0.19, TARGET_FRAME_BOTTOM))
    return safe
