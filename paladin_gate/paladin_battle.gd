extends "res://scripts/main.gd"
## パラディンの出撃先。歩いて間合いを詰め、斬る時は腰から全身で踏み込む、翼を持つ2.6mの騎士。
## 操作、武器、ガード、ENは共通の戦闘がそのまま受け持つ。
const Actor = preload("res://paladin_gate/paladin_actor.gd")
const Body = preload("res://paladin_gate/paladin_body.gd")
const Moves = preload("res://paladin_gate/paladin_moves.gd")
const PaladinScore = preload("res://paladin_gate/paladin_score.gd")
const PaladinShell = preload("res://paladin_gate/paladin_shell.gd")
const ENTRY_Z := -9.0
const BATTLE_HP := 1200
const STEP_TICK_MAX := 0.5
## 画面に収める範囲(床の中心から)。翼の先、宙に上がった所、振った剣の先は、画面の端へ出てよい。
const FRAME_HALF := Vector2(0.9, 0.9)
const FRAME_TOP := 2.9
var _actor := Actor.new()
var _body := Body.new()
var _moves := Moves.new()
var _shell := PaladinShell.new()
var _score: PaladinScore
var _passage := -1.0
var _waiting_for_beat := 0.0
var _purged := false
var _ready_to_fight := false
var _live := false
var _finished := false
var _falling := false
var _pending: Array[Dictionary] = []
var _caption: Label
var _corners := PackedVector3Array()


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
        push_error("PALADIN: unable to load the encounter model")
        set_process(false)
        set_physics_process(false)
        set_process_input(false)
        set_process_unhandled_key_input(false)
        _request_return_to_nexus.call_deferred()
        return
    _ready_to_fight = true
    _prepare_boss_tuning("教皇シルベスタイン")
    super._ready()
    if angle_debug_button != null:
        angle_debug_button.hide()
    _make_caption()
    _refresh_caption()
    if get_tree().root.get_node_or_null("NexusMissionTransition") == null:
        begin_mission_battle.call_deferred()


func _exit_tree() -> void:
    if is_instance_valid(_score):
        _score.stop_battle()
    if _ready_to_fight:
        _moves.stop()
        super._exit_tree()


func _record_sera_save(method: String, arguments: Array = []) -> void:
    # 訓練の記録にも、ほかのボスの戦果にも数えない。
    if method == "record_game_time":
        super._record_sera_save(method, arguments)


func _target_health_cap() -> int:
    return _adjusted_boss_hp(BATTLE_HP)


func _build_target() -> void:
    target_hp = _target_health_cap()
    var scaffold := TARGET_SCAFFOLD.create_anchor(self, Vector3(0, TARGET_BASE_HEIGHT, ENTRY_Z),
        Vector3(2.0 * Body.HALF.x, 2.0 * Body.HALF.y, 2.0 * Body.HALF.z), TARGET_COLLISION_LAYER)
    target = scaffold.target
    target_mesh = scaffold.marker
    target_mesh.hide()
    target_material = target_mesh.material_override as StandardMaterial3D
    target_collider = scaffold.collider
    target_floor_mark = TARGET_SCAFFOLD.add_floor_mark(self, target)
    if target_floor_mark != null:
        target_floor_mark.scale = Vector3(0.62, 1.0, 0.62)
    target.add_child(_actor)
    _body.name = "PaladinBody"
    target_parts = _body
    target.add_child(_body)
    _body.bind(_actor.meshes)
    _shell.prepare(_actor)
    for mesh in _actor.meshes:
        WorldCelShading.apply_imported_character_surfaces(mesh)
    var ink := OUTLINE_SCRIPT.new()
    ink.name = "ViewEdges"
    _actor.model.add_child(ink)
    for x in [-FRAME_HALF.x, FRAME_HALF.x]:
        for z in [-FRAME_HALF.y, FRAME_HALF.y]:
            for y in [0.0, FRAME_TOP]:
                _corners.append(Vector3(x, y - TARGET_BASE_HEIGHT, z))
    _moves.setup(self, target, _actor)
    _sample()


func _build_enemy_shooter() -> void:
    enemy_shooter = InactiveTrainingBridge.new()
    enemy_shooter.name = "InactiveTrainingBridge"
    enemy_shooter.process_mode = Node.PROCESS_MODE_DISABLED
    add_child(enemy_shooter)


func begin_mission_battle() -> void:
    if not _ready_to_fight or _live or _finished or _returning_to_nexus:
        return
    _live = true
    _moves.begin()
    _score = PaladinScore.new()
    add_child(_score)
    _score.start_battle()


func _break_armor(id: String) -> void:
    _shell.release(id)
    var count := _body.broken_count
    _moves.rest_scale = 1.0 - 0.1 * mini(count, 2)
    if _score != null:
        _score.set_break_count(count)
    if count == Body.ARMOR.size():
        _moves.hold_attack = true


func _advance_purge(delta: float) -> void:
    if _body.broken_count != Body.ARMOR.size() or _passage >= PaladinScore.RELEASE + PaladinScore.BUILD:
        return
    if _passage < 0.0:
        # 次の拍を待つ。音声が停止・遅延した場合にも戦闘を止めない。
        _waiting_for_beat += delta
        if _score != null and not _score.passage_started() and _waiting_for_beat < 1.7:
            return
        _passage = 0.0
    _passage += delta
    if _passage < PaladinScore.RELEASE:
        # 表示のみに小さな震えを加える。コリジョンやロックの中心は動かさない。
        var strength := smoothstep(0.0, PaladinScore.RELEASE, _passage)
        if _moves.phase == "idle":
            _actor.position.x = (0.003 + 0.008 * strength) * sin(_passage * 72.0)
        else:
            _actor.position.x = 0.0
        return
    if not _purged:
        _actor.position.x = 0.0
        _shell.release("purge")
        _moves.hold_attack = false
        _purged = true
    var rage := smoothstep(0.0, PaladinScore.BUILD, _passage - PaladinScore.RELEASE)
    _moves.rest_scale = lerpf(0.8, 0.45, rage)


func _make_caption() -> void:
    var layer := CanvasLayer.new()
    layer.name = "PaladinStatus"
    layer.layer = 30
    add_child(layer)
    var line := Label.new()
    _caption = line
    line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    line.add_theme_font_override("font", LaboTypography.equipment_font())
    line.add_theme_font_size_override("font_size", 20)
    line.add_theme_color_override("font_color", Color("#f0f8ff"))
    line.add_theme_color_override("font_outline_color", Color("#17252f"))
    line.add_theme_constant_override("outline_size", 4)
    layer.add_child(line)
    line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    line.offset_top = 186.0
    line.offset_bottom = 216.0


func _refresh_caption() -> void:
    if _caption != null and not _finished:
        var action := "よろけ" if _moves.phase == "hurt" else _moves.title()
        if not _live:
            action = "教皇シルベスタイン"
        elif action.is_empty():
            if _moves.hold_attack:
                action = "震え"
            elif _purged:
                action = "猛攻" if _passage >= PaladinScore.RELEASE + PaladinScore.BUILD else "全身パージ"
            else:
                action = _body.status_line()
        _caption.text = "POPE SILVESTEIN   /   " + action


func _sample() -> void:
    if _moves.dirty:
        _moves.dirty = false
        _actor.apply_pose(_moves.clip, _moves.clip_time, _moves.link)
    _body.sync_volume(target.global_position - Vector3(0.0, TARGET_BASE_HEIGHT, 0.0), target.rotation.y)


func _advance_target_motion(delta: float) -> void:
    _pending.clear()
    if not _live or _returning_to_nexus or hit_stop_remaining > 0.0:
        return
    _moves.advance(delta, player.global_position, stagger_remaining > 0.0)


func _finalize_target_pose(delta: float) -> void:
    # 訓練の的の上下動は使わない。
    target.position.y = TARGET_BASE_HEIGHT
    target_collider.position.y = 0.0
    _sample()
    if _live and hit_stop_remaining <= 0.0:
        _pending.append_array(_moves.contact(player.global_position, delta))
    if _moves.passing:
        target_collider.collision_layer = 0
    elif target_collider.collision_layer == 0 and _body.distance_to(player.global_position) > PLAYER_COLLISION_RADIUS + 0.025:
        # 走り抜けた機体や、降りてきた機体が、中にいる相手の上で急に壁へ戻らないようにする
        target_collider.collision_layer = TARGET_COLLISION_LAYER
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(target.position.x, -0.026, target.position.z)
        target_floor_mark.rotation.y = target.rotation.y
    _refresh_caption()


func _update_enemy_fire_eligibility() -> void:
    # ガードの状態が決まった後に、このコマの当たりを共通の被弾処理へ渡す。
    for hit in _pending:
        if _live and not _returning_to_nexus and target_hp > 0 and player_hp > 0.0:
            _on_enemy_projectile_hit(player.global_position, hit.direction, false, 2, false,
                float(hit.damage) / float(ENEMY_ATTACK_HP_DAMAGE[2]))
    _pending.clear()


func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float,
        weak_stagger: float, extension: float) -> Dictionary:
    var before := stagger_remaining
    var result := super._apply_target_part_damage(kind, raw_attack, raw_break, weak_stagger, extension)
    if target_hp <= 0:
        _finish_sortie("POPE SILVESTEIN   /   撃破", true)
    elif _live and bool(result["broken"]):
        _break_armor(str(result["part"]))
    elif stagger_remaining > 0.0 and before <= 0.0:
        _moves.interrupt()
    return result


func _tick_target_respawn(_delta: float) -> void:
    # 1回の出撃で戦うのは1体だけ。
    if target_hp <= 0:
        _finish_sortie("POPE SILVESTEIN   /   撃破", true)


func _begin_training_ko() -> void:
    if not _finished:
        super._begin_training_ko()
        _finish_sortie("作戦終了")


func _finish_sortie(message: String, defeated: bool = false) -> void:
    if _finished:
        return
    _finished = true
    _live = false
    _falling = defeated
    _actor.position.x = 0.0
    var return_delay := 2.0
    if defeated:
        _moves.fall()
        return_delay = _moves.fall_time() + 0.9
        if _score != null:
            return_delay = maxf(return_delay, _score.on_defeated())
    else:
        _moves.stop()
        if _score != null:
            _score.stop_battle()
    _pending.clear()
    _caption.text = message
    set_physics_process(false)
    set_process_input(false)
    set_process_unhandled_key_input(false)
    await get_tree().create_timer(return_delay, false).timeout
    if is_inside_tree() and not _returning_to_nexus:
        _request_return_to_nexus()


func _process(delta: float) -> void:
    super._process(delta)
    if _live and not _returning_to_nexus:
        _advance_purge(delta)
    # 決着の後は物理が止まる。崩れ落ちる動作だけを進める。
    if _falling and not _returning_to_nexus:
        _moves.advance(minf(delta, 0.05), player.global_position, false)
        _sample()


func _target_hit_aabb() -> AABB:
    return _body.box_near(player.global_position)


func _distance_to_cube_surface(pos: Vector3) -> float:
    return _body.distance_to(pos)


func _move_player_swept(motion: Vector3, slide_on_wall: bool) -> void:
    # ステップは出発点から引いた線の上へ戻ろうとする。大きな機体に止められた後、角を抜けた
    # 瞬間に遅れを一気に取り戻して跳んで見えるので、1コマに進む長さを抑える。
    super._move_player_swept(motion.limit_length(STEP_TICK_MAX) if step_active else motion, slide_on_wall)


func _visible_hit_surface(hit: Vector3) -> Vector3:
    var box := _target_hit_aabb()
    return hit.clamp(box.position, box.end)


func _adaptive_camera_yaw(player_bearing: float, delta: float) -> float:
    # 突進がすれ違う間と、跳んでいる間は向きを保ち、抜けた後にゆっくり追う。
    if _moves.passing:
        return camera_yaw
    var desired := super._adaptive_camera_yaw(player_bearing, delta)
    return rotate_toward(camera_yaw, desired, deg_to_rad(115.0) * delta)


func _stable_shoulder_camera_yaw(player_bearing: float, delta: float) -> float:
    return _adaptive_camera_yaw(player_bearing, delta)


func _enforce_screen_edge(bearing: float, delta: float) -> void:
    if not _moves.passing:
        super._enforce_screen_edge(bearing, delta)


## 頭頂2.6m、伸び上がって2.9m。頭から足まで画面に入る所までカメラを引く。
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
    for offset in _corners:
        safe = maxf(safe, _camera_radius_for_safe_point(camera_target_render_position + offset, focus,
            camera.global_basis.x.normalized(), camera.global_basis.y.normalized(), radial / scale_factor,
            scale_factor, tan_h, tan_v, 0.04, 0.19, TARGET_FRAME_BOTTOM))
    return safe
