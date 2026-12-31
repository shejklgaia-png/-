extends "res://scripts/main.gd"
## バイクマンの出撃先。いまは待機モーションの再生だけで、攻撃も移動もしない。
## 剣は当たる。耐久が0になっても倒れる動きがまだないので、訓練の的と同じく全快する。
const Actor = preload("res://bikeman_gate/bikeman_actor.gd")
const Body = preload("res://bikeman_gate/bikeman_body.gd")
const MUSIC := "res://assets/neural_flow_loop.ogg"
const ENTRY_Z := -9.0
const BATTLE_HP := 1200
## 待機中の機体が収まる範囲(床の中心から)。カメラの引きに使う。
const FRAME_HALF := Vector2(1.75, 1.75)
const FRAME_TOP := 7.9
var _actor := Actor.new()
var _body := Body.new()
var _ready_to_fight := false
var _begun := false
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
        push_error("BIKEMAN: unable to load the encounter model")
        set_process(false)
        set_physics_process(false)
        set_process_input(false)
        set_process_unhandled_key_input(false)
        _request_return_to_nexus.call_deferred()
        return
    _ready_to_fight = true
    _prepare_boss_tuning("バイシクルスター")
    super._ready()
    if angle_debug_button != null:
        angle_debug_button.hide()
    _make_caption()
    if get_tree().root.get_node_or_null("NexusMissionTransition") == null:
        begin_mission_battle.call_deferred()


func _exit_tree() -> void:
    if _ready_to_fight:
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
        Vector3(2.0 * Body.HALF, 2.9, 2.0 * Body.HALF), TARGET_COLLISION_LAYER)
    target = scaffold.target
    target_mesh = scaffold.marker
    target_mesh.hide()
    target_material = target_mesh.material_override as StandardMaterial3D
    target_collider = scaffold.collider
    target_floor_mark = TARGET_SCAFFOLD.add_floor_mark(self, target)
    target.add_child(_actor)
    _body.name = "BikemanBody"
    target_parts = _body
    target.add_child(_body)
    _body.bind(_actor.meshes)
    for mesh in _actor.meshes:
        WorldCelShading.apply_imported_character_surfaces(mesh)
    var ink := OUTLINE_SCRIPT.new()
    ink.name = "ViewEdges"
    _actor.model.add_child(ink)
    for x in [-FRAME_HALF.x, FRAME_HALF.x]:
        for z in [-FRAME_HALF.y, FRAME_HALF.y]:
            for y in [0.0, FRAME_TOP]:
                _corners.append(Vector3(x, y - TARGET_BASE_HEIGHT, z))
    _sync_body()


func _build_enemy_shooter() -> void:
    enemy_shooter = InactiveTrainingBridge.new()
    enemy_shooter.name = "InactiveTrainingBridge"
    enemy_shooter.process_mode = Node.PROCESS_MODE_DISABLED
    add_child(enemy_shooter)


func begin_mission_battle() -> void:
    if not _ready_to_fight or _begun or _returning_to_nexus:
        return
    _begun = true
    var track := ResourceLoader.load(MUSIC, "AudioStream") as AudioStream if ResourceLoader.exists(MUSIC, "AudioStream") else null
    if track == null:
        return
    var music := AudioStreamPlayer.new()
    music.name = "BikemanMusic"
    music.stream = track
    music.volume_db = -8.0
    music.finished.connect(music.play.bind(0.0))
    add_child(music)
    music.play()


func _make_caption() -> void:
    var layer := CanvasLayer.new()
    layer.name = "BikemanStatus"
    layer.layer = 30
    add_child(layer)
    var line := Label.new()
    line.text = "BICYCLE STAR   /   バイシクルスター"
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


func _sync_body() -> void:
    var ground := target.global_position - Vector3(0.0, TARGET_BASE_HEIGHT, 0.0)
    _body.sync_volume(ground, _actor.bone_point("body"), _actor.bone_point("chest"))


func _advance_target_motion(delta: float) -> void:
    if hit_stop_remaining <= 0.0:
        _actor.advance_idle(delta)


func _finalize_target_pose(_delta: float) -> void:
    # 訓練の的の上下動は使わない。
    target.position.y = TARGET_BASE_HEIGHT
    target_collider.position.y = 0.0
    _sync_body()
    if target_floor_mark != null:
        target_floor_mark.position = Vector3(target.position.x, -0.026, target.position.z)


func _update_enemy_fire_eligibility() -> void:
    pass


func _target_hit_aabb() -> AABB:
    return _body.get_part_aabb("")


func _distance_to_cube_surface(pos: Vector3) -> float:
    var box := _target_hit_aabb()
    var nearest := pos.clamp(box.position, box.end)
    return Vector2(nearest.x - pos.x, nearest.z - pos.z).length()


func _visible_hit_surface(hit: Vector3) -> Vector3:
    var box := _target_hit_aabb()
    return hit.clamp(box.position, box.end)


## 全高8m。頭から主脚の先まで画面に入る所までカメラを引く。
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
