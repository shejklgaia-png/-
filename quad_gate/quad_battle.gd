extends "res://scripts/main.gd"
## クアッドの出撃先。四脚の重戦車が、砲塔で相手をとらえたまま、滑り、撃ち、下半身だけで回る。
## 操作、武器、ガード、ENは共通の戦闘がそのまま受け持つ。
const Contract = preload("res://quad_gate/quad_contract.gd")
const Actor = preload("res://quad_gate/quad_actor.gd")
const Moves = preload("res://quad_gate/quad_moves.gd")
const Parts = preload("res://quad_gate/quad_parts.gd")
const Emitter = preload("res://quad_gate/quad_emitter.gd")
const BattleFx = preload("res://quad_gate/quad_battle_fx.gd")
const MUSIC := "res://assets/neural_flow_loop.ogg"
const BATTLE_HP := 1250
## 画面に収める範囲(床の中心から)。脚の外側は、近い時に画面の端へ出てよい。
const FRAME_HALF := 3.1
const FRAME_TOP := 4.6
var _actor := Actor.new()
var _moves := Moves.new()
var _boxes: Parts
var _gun: Emitter
var _fx: BattleFx
var _bind: Dictionary
var _anchor_height := 1.0
var _began_shared := false
var _live := false
var _finished := false
var _falling := false
var _pending: Array[Dictionary] = []
var _caption: Label
var _corners := PackedVector3Array()


func _ready() -> void:
    # 出撃の一覧とは別に、直接読み込まれた時もここで確かめる。
    _bind = Contract.binding()
    if not _bind.is_empty():
        _anchor_height = float(_bind.anchor_height)
    if _bind.is_empty() or not _actor.load_model(_anchor_height):
        _actor.free()
        push_error("QUAD: unable to load the encounter model")
        set_process(false)
        set_physics_process(false)
        set_process_input(false)
        _request_return_to_nexus.call_deferred()
        return
    _began_shared = true
    # 使わない装備は組み立てずに始める(共通の戦闘側の約束)。
    set_meta("sera_quad_lazy_loadout", true)
    super._ready()
    target_move_enabled = true
    if angle_debug_button != null:
        angle_debug_button.hide()
    _make_caption()
    _refresh_caption()
    if get_tree().root.get_node_or_null("NexusMissionTransition") == null:
        begin_mission_battle.call_deferred()


func _exit_tree() -> void:
    if _began_shared:
        _moves.stop()
        super._exit_tree()


func _record_sera_save(method: String, arguments: Array = []) -> void:
    # 訓練の記録にも、ほかのボスの戦果にも数えない。
    if method == "record_game_time":
        super._record_sera_save(method, arguments)


func _target_health_cap() -> int:
    return BATTLE_HP


func _build_target() -> void:
    target_hp = _target_health_cap()
    var scaffold := TARGET_SCAFFOLD.create_anchor(self, Vector3(0, TARGET_BASE_HEIGHT, -12), Vector3.ONE, TARGET_COLLISION_LAYER)
    target = scaffold.target
    target_mesh = scaffold.marker
    target_mesh.hide()
    target_collider = scaffold.collider
    (target_collider.get_node("TargetBoxCollision") as CollisionShape3D).disabled = true
    target_material = target_mesh.material_override as StandardMaterial3D
    target_motion = TARGET_MOTION_SCRIPT.new()
    target_floor_mark = TARGET_SCAFFOLD.add_floor_mark(self, target)
    target.position.y = _anchor_height
    target.add_child(_actor)
    for mesh in _actor.meshes:
        WorldCelShading.apply_imported_character_surfaces(mesh)
    _boxes = Parts.new()
    _boxes.name = "QuadContactAndLock"
    target_parts = _boxes
    target.add_child(_boxes)
    _boxes.install(_actor.model, target_collider, _volumes())
    _boxes.leg_broken.connect(_on_leg_broken)
    var ink := OUTLINE_SCRIPT.new()
    ink.name = "ViewEdges"
    _actor.model.add_child(ink)
    for x in [-FRAME_HALF, FRAME_HALF]:
        for z in [-FRAME_HALF, FRAME_HALF]:
            for y in [0.0, FRAME_TOP]:
                _corners.append(Vector3(x, y - _anchor_height, z))
    _moves.setup(target, _actor)
    _sample(0.0)


## 部位の箱。動作のGLBでは、脚の関節名の前後と左右が分かれている。
func _volumes() -> Dictionary:
    var out := {}
    for id: String in _bind.volumes:
        var box: Dictionary = (_bind.volumes[id] as Dictionary).duplicate()
        for leg in Actor.LEGS:
            box.node = str(box.node).replace("_" + leg.replace("_", ""), "_" + leg)
        out[id] = box
    return {"volumes": out}


func _build_enemy_shooter() -> void:
    enemy_attack_pool = Node3D.new()
    enemy_attack_pool.name = "QuadAttackPool"
    add_child(enemy_attack_pool)
    _gun = Emitter.new()
    _gun.receiver = player
    _gun.projectile_hit.connect(_on_enemy_projectile_hit)
    _gun.visual_impact.connect(_on_shot_landed)
    var arena_floor := floor_stage.get_node_or_null("Floor") as MeshInstance3D
    if arena_floor != null and arena_floor.mesh is BoxMesh:
        var top := (arena_floor.mesh as BoxMesh).size.y * 0.5
        _gun.visual_floor_y = (arena_floor.global_transform * Vector3(0.0, top, 0.0)).y
    enemy_attack_pool.add_child(_gun)
    enemy_shooter = _gun
    _fx = BattleFx.new()
    _fx.name = "QuadBattleEffects"
    enemy_attack_pool.add_child(_fx)
    _moves.gun = _gun
    _moves.fx = _fx


func begin_mission_battle() -> void:
    if not _began_shared or _live or _finished or _returning_to_nexus:
        return
    _live = true
    _moves.begin()
    var track := ResourceLoader.load(MUSIC, "AudioStream") as AudioStream if ResourceLoader.exists(MUSIC, "AudioStream") else null
    if track == null:
        return
    var music := AudioStreamPlayer.new()
    music.name = "QuadMusic"
    music.stream = track
    music.volume_db = -8.0
    music.finished.connect(music.play.bind(0.0))
    add_child(music)
    music.play()


func _make_caption() -> void:
    _caption = Label.new()
    _caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _caption.add_theme_font_size_override("font_size", 19)
    var ui := CanvasLayer.new()
    ui.name = "QuadMissionStatus"
    ui.layer = 30
    add_child(ui)
    ui.add_child(_caption)
    _caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    _caption.offset_top = 184
    _caption.offset_bottom = 222


func _refresh_caption() -> void:
    if _caption != null and not _finished:
        var action := _moves.title()
        _caption.text = action if not action.is_empty() else Contract.PUBLIC_NAME


## 弾が床か相手に当たった。火花と、床なら土ぼこり。
func _on_shot_landed(at: Vector3, direction: Vector3, heavy: bool, grounded: bool) -> void:
    if _finished or _returning_to_nexus:
        return
    _fx.impact(at, direction, heavy, grounded)
    if heavy:
        _moves.strike(at, 1.3 if grounded else 0.7, Vector3(direction.x, 0.0, direction.z) * 0.6)
    elif grounded:
        _moves.strike(at, 0.2, Vector3(direction.x, 0.0, direction.z) * 0.5)


func _sample(delta: float) -> void:
    if _moves.dirty:
        _moves.dirty = false
        _actor.apply_pose(_moves.clip, _moves.clip_time, _moves.link)
    _actor.place(delta)
    _boxes.sync_volumes()


func _advance_target_motion(delta: float) -> void:
    _pending.clear()
    if not _live or _returning_to_nexus or hit_stop_remaining > 0.0:
        return
    _moves.advance(delta, player.global_position, stagger_remaining > 0.0 or part_break_remaining > 0.0)


func _finalize_target_pose(delta: float) -> void:
    # 訓練の的の上下動は使わない。
    target.position.y = _anchor_height
    target_collider.position.y = 0.0
    var running := _live and hit_stop_remaining <= 0.0
    _sample(delta if running else 0.0)
    if running:
        _pending.append_array(_moves.contact(player.global_position, delta))
    _show_effects(delta)
    if _moves.passing:
        target_collider.collision_layer = 0
    elif target_collider.collision_layer == 0 and _boxes.gap_to(player.global_position + Vector3.UP * 0.9) > PLAYER_COLLISION_RADIUS + 0.03:
        # 回り終えた脚が、中にいる相手の上で急に壁へ戻らないようにする
        target_collider.collision_layer = TARGET_COLLISION_LAYER
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(target.position.x, -0.026, target.position.z)
    _refresh_caption()


func _show_effects(delta: float) -> void:
    for i in 4:
        _fx.hub_step(str(i), _actor.point("Sphere_" + Actor.LEGS[i]), Actor.WHEEL, _actor.hub_step(i), _moves.skidding)
    _fx.charge_main(_actor, _moves.charge())
    _fx.update_fx(delta, _actor)


func _update_enemy_fire_eligibility() -> void:
    super._update_enemy_fire_eligibility()
    _gun.can_fire = _gun.can_fire and _live and not _finished and not _returning_to_nexus
    # ガードの状態が決まった後に、このコマの当たりを共通の被弾処理へ渡す。
    for hit in _pending:
        if _live and not _returning_to_nexus and target_hp > 0 and player_hp > 0.0:
            _on_enemy_projectile_hit(player.global_position, hit.direction, false, 2, false,
                float(hit.damage) / float(ENEMY_ATTACK_HP_DAMAGE[2]))
    _pending.clear()


func _on_leg_broken(part: String) -> void:
    if _live and not _finished and target_hp > 0:
        part_break_remaining = _moves.break_leg(part, _boxes.broken_leg_count())


func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float,
        weak_stagger: float, extension: float) -> Dictionary:
    var before := stagger_remaining
    var result := super._apply_target_part_damage(kind, raw_attack, raw_break, weak_stagger, extension)
    if target_hp <= 0:
        _finish_sortie("QUAD 撃破", true)
        return result
    if bool(result.get("broken", false)):
        if str(result.get("kind", "")) == "head":
            _moves.cannon = false
            _moves.interrupt()
        elif _moves.phase == "down":
            # 倒れて起き上がるまでを、部位破壊の間とする
            part_break_remaining = _moves.down_left()
    elif stagger_remaining > 0.0 and before <= 0.0:
        _moves.interrupt()
    return result


func _tick_target_respawn(_delta: float) -> void:
    # 1回の出撃で戦うのは1体だけ。
    if target_hp <= 0:
        _finish_sortie("QUAD 撃破", true)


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
    if defeated:
        _moves.fall()
    else:
        _moves.stop()
    _pending.clear()
    _gun.can_fire = false
    _gun.clear_live_attacks()
    _fx.cancel_muzzles()
    _fx.finish_impacts()
    _caption.text = message
    set_physics_process(false)
    set_process_input(false)
    await get_tree().create_timer(_moves.fall_time() + 0.9 if defeated else 2.0, false).timeout
    if is_inside_tree() and not _returning_to_nexus:
        _request_return_to_nexus()


func _process(delta: float) -> void:
    super._process(delta)
    # 決着の後は物理が止まる。崩れ落ちる動作だけを進める。
    if _falling and not _returning_to_nexus:
        var dt := minf(delta, 0.05)
        _moves.advance(dt, player.global_position, false)
        _sample(dt)
        _moves.contact(player.global_position, dt)


func _target_hit_aabb() -> AABB:
    return _boxes.get_part_aabb("") if is_instance_valid(_boxes) else AABB()


## 脚を広げても砲塔が傾いても、カメラの距離が揺れないよう、決まった大きさの箱を画面に収める。
func _target_fully_in_frame() -> bool:
    var area := get_viewport().get_visible_rect().size
    if _corners.is_empty() or area.x <= 0.0 or area.y <= 0.0:
        return super._target_fully_in_frame()
    for offset in _corners:
        var world := camera_target_render_position + offset
        if camera.is_position_behind(world):
            return false
        var p := camera.unproject_position(world)
        if p.x < area.x * TARGET_FRAME_MARGIN_X or p.x > area.x * (1.0 - TARGET_FRAME_MARGIN_X) or p.y < area.y * TARGET_FRAME_MARGIN_Y or p.y > area.y * TARGET_FRAME_BOTTOM:
            return false
    return true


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
            scale_factor, tan_h, tan_v, TARGET_FRAME_MARGIN_X, TARGET_FRAME_MARGIN_Y, TARGET_FRAME_BOTTOM))
    return safe
