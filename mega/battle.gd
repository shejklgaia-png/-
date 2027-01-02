extends "res://scripts/main.gd"
## 超巨大重機の出撃先。操作、画面、武器、盾、EN、体力、結果は共通の戦闘がそのまま受け持つ。
## 足元の高さは battle_climb.gd が持つ。セラは常に高さ0に立ち、重機と背景の側を下げる(脚の処理と床の決まりを変えないため)。
const Climb = preload("res://mega/battle_guard.gd")
const Parts = preload("res://mega/battle_parts.gd")
const Stage = preload("res://scripts/sera_battle_stage.gd")
const Area = preload("res://scripts/sera_battle_areas.gd")
const Score = preload("res://mega/iron_fang.gd")
var iron_fang := Score.new()
const NAME := "超巨大重機"
const BATTLE_HP := 1200
const LAND_SEC := 0.14
const FLICK_KEEP := 0.30
var climb: Node = null; var air: Environment; var _live := false; var _finished := false; var _caption: Label; var _hint: Label; var _guide: Control
var _kept := Vector2.ZERO; var _kept_t := 0.0; var _raw := false

class NoShooter extends Node3D:
    var can_fire := false
    func set_attack_type(_k: int) -> void: pass
    func trigger_attack() -> void: pass
    func set_auto_fire(_on: bool) -> void: pass
    func set_head_destroyed(_g: bool) -> void: pass
    func clear_live_attacks() -> void: pass
## 描く直前だけ絵を坂に沿わせ、次のコマの頭で戻す
class Lean extends Node:
    var climb: Node; var late := false
    func _process(_d: float) -> void:
        if late:
            climb.shear()
            # カメラ確定後、共通の輪郭が形を写す前に、映る部屋を決める。
            climb.boss.rooms()
        else: climb.lean.transform = Transform3D.IDENTITY

## 回避・EN・盾は、ビットタラン戦で合わせた数値(scripts/bittaran_tuning.gd)と同じ物を使う。あちらの「調整」で変えた値も効く
func _bittaran_tuned() -> bool: return BittaranTuning.on
## ただしステップの長さだけは、ガーディアンの部屋に入るまで、本編の元の長さ(止まるまで約5.4m)を使う。頭の噛みつきは半径3.75mに届くので、3.4mでは真下から出られない
func _step_fixed_distance_for_direction(d: Vector2) -> float: return super._step_fixed_distance_for_direction(d) if climb == null or climb.surf == "core" else STEP_SIDE_DISTANCE * float(part_stats.get("step_distance_mult", 1.0))
## 目の前の攻撃が来ている間の払いは、横蹴りや派生に取られず、必ず回避になる
func _dodge_first() -> bool: return BittaranTuning.on and BittaranTuning.bool_sure_step and climb != null and climb.threatened()
## 規定の場所へ跳ぶ時のENは、回避と違い、前の軽さのまま。続けて跳ぶ道で、息切れさせない
func _leap_cost() -> float: return _step_energy_cost() * (15.0 / maxf(15.0, BittaranTuning.step_en) if _bittaran_tuned() else 1.0)
## 画面の表示。見た目は同じまま、描く回数の少ない版(works_gate で作り、同じ絵と確かめた物)へ替える。もう入っている値は引き継ぐ
func _build_overlay() -> void:
    super._build_overlay()
    for q in [[touch_ui, "res://works_gate/works_touch_overlay.gd"], [clean_training_hud, "res://works_gate/works_vitals_hud.gd"]]:
        var n: Control = q[0]; var kept := {}
        for p: Dictionary in (n.get_script() as GDScript).get_script_property_list(): if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE: kept[p.name] = n.get(p.name)
        n.set_script(load(q[1])); for k: String in kept: n.set(k, kept[k])
        n.queue_redraw()
func _ready() -> void:
    # 重機が画面を覆うため、升目ごとの空白探索をせず、既存の矩形描画を使う。
    set_meta(&"sera_dense_ink", true)
    BittaranTuning.begin(not SeraSave.validation_mode)
    climb = Climb.new(); climb.name = "Climb"; add_child(climb); add_child(climb.world); add_child(climb.lean)
    _prepare_boss_tuning(NAME, null, climb.durability)
    if _boss_tune != null:
        climb.warden_tempo = _boss_tune.active("warden_tempo", 1.0)
        climb.warden_rest = _boss_tune.active("warden_rest", 1.0)
    super._ready()
    get_tree().physics_interpolation = false      # 足場・機体・カメラを同じ刻みで動かす
    if angle_debug_button != null: angle_debug_button.hide()
    if player_floor_mark != null: player_floor_mark.hide()
    var args := {}
    for a in OS.get_cmdline_user_args(): args[a.get_slice("=", 0)] = a.get_slice("=", 1)
    if not args.has("start") and Engine.has_meta(climb.SAVE): args["start"] = Engine.get_meta(climb.SAVE)
    climb.setup(self, args); target_parts.d = climb
    # 重機と、侵入後に加わる GuardianHold は world 直下の別の枝。照準用の目印は非表示。
    climb.world.set_meta(&"sera_id_surface", preload("res://mega/armor_ids.gd"))
    var ink := OUTLINE_SCRIPT.new()
    ink.name = "ViewEdges"
    climb.world.add_child(ink)
    iron_fang.name = "MegaMusic"
    add_child(iron_fang)
    iron_fang.prepare(climb)
    climb.sound.bind_combat(self)
    for late in [false, true]: var n := Lean.new(); n.climb = climb; n.late = late; n.process_priority = 4096 if late else -4096; add_child(n)
    _make_caption(); _put_target(); _place_camera(); _refresh_caption()
    if get_tree().root.get_node_or_null("NexusMissionTransition") == null: begin_mission_battle.call_deferred()
func _record_sera_save(method: String, arguments: Array = []) -> void:
    if method == "record_game_time": super._record_sera_save(method, arguments)
func _target_health_cap() -> int: return BATTLE_HP
# 通常の廃材平原を組み立てて捨てず、最初から重機用の配色で一度だけ作る。
func _make_battle_stage() -> Node3D:
    var terrain := Stage.new()
    terrain.build_scene(Area.scene_of(self), load("res://mega/mega_kit.gd").area(), 3, battle_lighting)
    return terrain

func _build_world() -> void:
    super._build_world()
    air = (get_node("WorldEnvironment") as WorldEnvironment).environment
    battle_stage.reparent(climb.world, false)
    # 外の床は色だけを描く背景。地中の履帯や破片の輪郭が透けないように、
    # 地面と同じ高さの2三角だけを共通の番号画面へ登録する。床自身に線はない。
    var plane := PlaneMesh.new()
    plane.size = Vector2(120.0, 154.0)
    var floor_depth := MeshInstance3D.new()
    floor_depth.name = "GroundDepth"
    floor_depth.mesh = plane
    floor_depth.layers = 0
    floor_depth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    floor_depth.position = Vector3(0, Stage.FLOOR_Y, 22)
    floor_depth.set_meta(&"sera_outline_occluder_only", true)
    battle_stage.add_child(floor_depth)
    var edges := OUTLINE_SCRIPT.new()
    edges.name = "ViewEdges"
    floor_depth.add_child(edges)
func _build_character() -> void:
    super._build_character(); player.reparent(climb.lean, false)
func _build_target() -> void:
    target_hp = _target_health_cap(); var s := TARGET_SCAFFOLD.create_anchor(self, Vector3(18, TARGET_BASE_HEIGHT, 44), Vector3.ONE, 0)
    target = s.target; target_mesh = s.marker; target_mesh.hide(); target_material = target_mesh.material_override as StandardMaterial3D; target_collider = s.collider
    target_parts = Parts.new(); target_parts.name = "MegaParts"; target.add_child(target_parts)
func _build_enemy_shooter() -> void:
    enemy_shooter = NoShooter.new(); enemy_shooter.name = "NoShooter"; enemy_shooter.process_mode = Node.PROCESS_MODE_DISABLED; add_child(enemy_shooter)
func begin_mission_battle() -> void:
    if _live or _finished or _returning_to_nexus: return
    _live = true; climb.live = true
    iron_fang.start()

# ---- 画面(ほかのボスと同じ場所・同じ書体の1行)
func _line(size: int, top: float, bottom: float, layer: CanvasLayer) -> Label:
    var l := Label.new(); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    l.add_theme_font_override("font", LaboTypography.equipment_font()); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", Color("#f0f8ff")); l.add_theme_color_override("font_outline_color", Color("#17252f")); l.add_theme_constant_override("outline_size", 4)
    layer.add_child(l); l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); l.offset_top = top; l.offset_bottom = bottom; return l
func _make_caption() -> void:
    var layer := CanvasLayer.new(); layer.name = "MegaStatus"; layer.layer = 30; add_child(layer); _caption = _line(20, 186.0, 216.0, layer); _hint = _line(17, 216.0, 262.0, layer); _guide = climb.Guide.new(); _guide.d = climb; layer.add_child(_guide)
    for i in 8: var b := _view_button(["", "＋", "－", "標準", "", "上へ", "下へ", "標準"][i], 276.0 + 68.0 * (i % 4), layer); b.position.x += 118.0 * (i / 4); _view.append(b)
    _view_text()

# ---- 視野角とカメラの上下。左上の「視野」「上下」を押すと、その下に ＋・－・標準(上へ・下へ・標準) が出る。戦いは止めず、その場で変わる。視野の値は設定の「視野角」と同じ物
var _view: Array[Button] = []; var _view_left := 0.0; var _view_col := 0; var _view_finger := -2
func _view_button(text: String, top: float, layer: CanvasLayer) -> Button:
    var b := Button.new(); b.text = text; b.theme = LaboTypography.common_theme(); b.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_override("font", LaboTypography.control_font()); b.add_theme_font_size_override("font_size", 22)
    b.add_theme_stylebox_override("normal", LaboTypography.terminal_segment_style("normal")); layer.add_child(b); b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT); b.offset_left = 14.0; b.offset_right = 124.0; b.offset_top = top; b.offset_bottom = top + 60.0; return b
func _view_text() -> void: _view[0].text = "視野 %d°" % DisplayProfile.get_battle_fov(); _view[4].text = "上下 %+d" % DisplayProfile.get_battle_rise() if DisplayProfile.get_battle_rise() != 0 else "上下 0"
func _view_tick(dt: float) -> void:
    _view_left = maxf(0.0, _view_left - dt); var on: bool = _live and not _finished and climb.shot_w < 0.5
    for i in 8: _view[i].visible = on and (i % 4 == 0 or (_view_left > 0.0 and i / 4 == _view_col))
func _view_press(at: Vector2) -> bool:
    for i in _view.size():
        if not _view[i].is_visible_in_tree() or not _view[i].get_global_rect().has_point(at): continue
        var k := i % 4; _view_left = 0.0 if k == 0 and _view_left > 0.0 and _view_col == i / 4 else 6.0; _view_col = i / 4
        if k > 0 and i > 4: DisplayProfile.set_battle_rise(0 if k == 3 else DisplayProfile.get_battle_rise() + (1 if k == 1 else -1)); _view_text()
        elif k > 0: DisplayProfile.set_battle_fov(DisplayProfile.BATTLE_FOV_DEFAULT if i == 3 else DisplayProfile.get_battle_fov() + DisplayProfile.BATTLE_FOV_STEP * (1 if i == 1 else -1)); _view_text()
        return true
    return false
func _input(e: InputEvent) -> void:
    var finger := -2
    if e is InputEventScreenTouch or e is InputEventScreenDrag: finger = e.index
    elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not OS.has_feature("mobile"): finger = -1
    if finger > -2:
        if not e is InputEventScreenDrag and e.pressed and _view_press(e.position): _view_finger = finger; get_viewport().set_input_as_handled(); return
        if finger == _view_finger:      # ボタンを押した指は、離すまで操作に使わない
            if not e is InputEventScreenDrag and not e.pressed: _view_finger = -2
            get_viewport().set_input_as_handled(); return
    super._input(e)
func _refresh_caption() -> void:
    if _caption == null or _finished: return
    _caption.text = NAME
func _update_target_marker_projection() -> void:
    if climb != null and climb.running and climb.foe != "" and climb.lock_on and climb.shot_w < 0.5: super._update_target_marker_projection()
    elif touch_ui != null: touch_ui.call("set_target_marker_projection", Vector2.ZERO, false)

# ---- 1コマ
func _physics_process(real: float) -> void:
    var delta: float = real * climb.pace if climb != null else real
    if not _finished:
        climb.before(delta); climb.sync_counter(); super._physics_process(delta)
        if _kept_t > 0.0:
            _kept_t -= delta
            if climb.leap.is_empty() and not damage_reaction_active: var f := _kept; _kept_t = 0.0; _start_omni_step(f)
    else: climb.before(delta)
    climb.after(delta); climb.sync_counter(); _put_target(); _refresh_caption(); _view_tick(real)
func _put_target() -> void:
    var p: Vector3 = climb.lock.call() + Vector3.UP * climb.world.position.y; target.position = p; camera_target_render_position = p
func _advance_target_motion(_delta: float) -> void: pass
func _finalize_target_pose(_delta: float) -> void: target_collider.position.y = 0.0; _put_target()
func _update_enemy_fire_eligibility() -> void: pass
func _screen_drag_to_ground(drag: Vector2) -> Vector3: return climb.to_world(drag) if climb.shot_w > 0.5 else super._screen_drag_to_ground(drag)
func _begin_drag(pos: Vector2) -> void:
    if not climb.peek in ["", "rise", "over"] and not climb.over: climb.peek = ""; climb.game_cam(5.0)      # 頭が襲ってくる絵と覗き込む絵だけは、触っても切れない。操作はその間も効く
    super._begin_drag(pos)

# ---- はじく: 規定の場所なら跳び移る。違えば普通のステップ
func _start_omni_step(flick: Vector2) -> bool:
    if _raw or climb == null or not _live: return super._start_omni_step(flick)
    if not climb.leap.is_empty(): _kept = flick; _kept_t = FLICK_KEEP + 0.6; return true
    if damage_reaction_active or guard_active or back_somersault_active or rig == null or flick.length_squared() < 0.000001: return super._start_omni_step(flick)
    if _swing_locked(): queued_step_flick = flick; return false
    var f: Dictionary = climb.leap_for(flick, _screen_drag_to_ground(flick.normalized()).normalized())
    if f.is_empty(): return super._start_omni_step(flick)
    if not _spend_energy(_leap_cost()): _warn_flick_out_of_energy(); return false
    hop(f); return true
## 規定の場所へ跳ぶ。払った時と、ベルトの端で自動で飛び込む時に使う
func hop(f: Dictionary) -> void:
    if landing_active: landing_active = false; landing_from_somersault = false; landing_elapsed = 0.0; gesture_suppressed_from_landing = false; rig.call("finish_jump", false, false)
    _cancel_combo_followup_windows_for_movement(); if combat_state != CombatState.IDLE: _cancel_attack()
    if step_active: _finish_side_step(false)
    climb.leap_begin(f); jump_active = true; jump_elapsed = 0.0; jump_fall_after_action = false; jump_horizontal_velocity = Vector3.ZERO; player.velocity = Vector3.ZERO
    rig.call("start_jump"); rig.call("set_jump_progress", 0.0)
    if _motion_blur_option_enabled: rig.call("capture_step_launch_afterimage", STEP_LAUNCH_FX_SECONDS)
    rig.call("spawn_step_launch_flare", climb.face, STEP_LAUNCH_FX_SECONDS)
func plain_step(flick: Vector2) -> void: _raw = true; _start_omni_step(flick); _raw = false
func stop_attack() -> void: if combat_state != CombatState.IDLE: _cancel_attack()
func _advance_jump(delta: float) -> void:
    if climb.leap.is_empty(): super._advance_jump(delta)
    else: player.velocity = Vector3.ZERO; rig.call("set_jump_progress", climb.leap_f())
func _enter_jump_fall() -> void: if climb.leap.is_empty(): super._enter_jump_fall()
func leap_show() -> void:      # 演出で跳ぶ時
    jump_active = true; jump_elapsed = 0.0; jump_fall_after_action = false; jump_horizontal_velocity = Vector3.ZERO; player.velocity = Vector3.ZERO; rig.call("start_jump"); rig.call("set_jump_progress", 0.0)
func leap_done() -> void: jump_active = false; jump_elapsed = 0.0; player.velocity = Vector3.ZERO; landing_from_somersault = false; landing_active = true; landing_elapsed = 0.0; rig.call("start_landing", false)
func _advance_landing(delta: float) -> void:
    if climb.land_t < 0.0: super._advance_landing(delta); return
    if not landing_active: climb.land_t = -1.0; return
    landing_elapsed += delta; rig.call("set_landing_progress", clampf(landing_elapsed / LAND_SEC, 0.0, 1.0)); var go: bool = gesture_active and direction_input.length_squared() > 0.000001
    if landing_elapsed >= LAND_SEC or (landing_elapsed > 0.05 and go): landing_active = false; landing_elapsed = 0.0; climb.land_t = -1.0; gesture_suppressed_from_landing = false; rig.call("finish_jump", go, false)
func _start_attack() -> bool: return false if not climb.leap.is_empty() else super._start_attack()
func _start_bash() -> void: if climb.leap.is_empty(): super._start_bash()

# ---- 届く所にいない時は、その場で振る(追いかけない・当たらない)
func _distance_to_cube_surface(_pos: Vector3) -> float: return 24.0
func _distance_to_attack_target_surface(pos: Vector3) -> float: return super._distance_to_attack_target_surface(pos) if climb.can_reach() or (_combo_lock_retention_active() and not locked_target_part_id.is_empty()) else MELEE_SURFACE_REACH - 0.01
func _target_hit_aabb() -> AABB: return AABB(target.global_position + Vector3.UP * 60.0, Vector3.ONE * 0.1)
func _homing_point() -> Vector3: return super._homing_point() if climb.can_reach() else player.position
func _can_hit() -> bool: return climb.can_hit(locked_target_part_id)
func _register_strike_hit(p: Vector3) -> void:
    if _can_hit():
        var normal := hit_audio
        if strike_index == 1 and climb.sound.second_hit != null: hit_audio = climb.sound.second_hit
        super._register_strike_hit(p)
        hit_audio = normal
func _register_side_kick_hit() -> void: if _can_hit(): super._register_side_kick_hit()
func _register_bash_hit() -> void: if _can_hit(): super._register_bash_hit()
func _register_arms_hit(info: Dictionary, index: int) -> void: if _can_hit(): super._register_arms_hit(info, index)
func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float, weak: float, ext: float) -> Dictionary:
    var r := super._apply_target_part_damage(kind, raw_attack, raw_break, weak, ext); target_hp = clampi(roundi(BATTLE_HP * climb.left()), 1, BATTLE_HP); return r
func _tick_target_respawn(_delta: float) -> void: pass
## 受けた力。守り・盾・EN・よろけは共通の処理のまま
func take(damage: float, dir: Vector3, bullet: bool, light: bool) -> void:
    if not _live or _finished or player_hp <= 0.0 or climb.safe > 0.0:
        return
    var hp_before := player_hp
    var shield_before := shield
    red_ = maxf(red_ * projectile_hit_flash_remaining / PROJECTILE_HIT_FLASH_SECONDS, clampf(damage / 26.0, 0.16, 1.0))
    _on_enemy_projectile_hit(player.global_position, dir, bullet, 2, light, damage / float(ENEMY_ATTACK_HP_DAMAGE[2]))
    if player_hp < hp_before or shield < shield_before:
        climb.counter_contact()

## 画面の赤みは、傷の大きさに合わせる。小さな弾では、うっすらと
var red_ := 1.0
func _advance_projectile_hit_overlay(delta: float) -> void:
    super(delta)
    if projectile_hit_overlay != null: projectile_hit_overlay.color.a *= red_

# ---- 終わり方
func hands_off() -> void:
    set_process_input(false); set_process_unhandled_key_input(false); direction_input = Vector2.ZERO; gesture_active = false; keyboard_guard_held = false; current_touch = -1; touch_ui.call("hide_drag")
func hands_on() -> void:
    if not _finished: set_process_input(true); set_process_unhandled_key_input(true)
func goal_reached() -> void:
    if Engine.has_meta(climb.SAVE): Engine.remove_meta(climb.SAVE)
    target_hp = 0; _finish(NAME + "   /   撃破", 2.6)
## 調整での再戦は、倒された時の再開位置を使わず履帯から始める。
func _restart_tuned_battle() -> void:
    if Engine.has_meta(climb.SAVE):
        Engine.remove_meta(climb.SAVE)
    super._restart_tuned_battle()

## 倒された時は、次の出撃をその場面の頭から始める。自分で帰った時は、最初から
func _request_return_to_nexus() -> void:
    if not _finished and climb != null and Engine.has_meta(climb.SAVE): Engine.remove_meta(climb.SAVE)
    super._request_return_to_nexus()
func _begin_training_ko() -> void:
    if not _finished: super._begin_training_ko(); climb.keep_point(); _finish("作戦終了", 2.0)
func _finish(text: String, sec: float) -> void:
    if _finished: return
    _stop_player_audio()
    _finished = true; climb.over = true; climb.gen += 1; _caption.text = text; _hint.text = ""; hands_off(); await get_tree().create_timer(sec, false).timeout
    if is_inside_tree() and not _returning_to_nexus: _request_return_to_nexus()

# ---- カメラは登り道の構図。寄り・溜めの演出は共通のまま
func _place_camera() -> void:
    if climb != null and climb.running: camera.global_transform = climb.view; camera.v_offset = climb.cam.v_offset; camera_yaw = climb.cyaw + PI
    else: super._place_camera()
func _adaptive_camera_yaw(_b: float, _d: float) -> float: return climb.cyaw + PI
func _stable_shoulder_camera_yaw(_b: float, _d: float) -> float: return climb.cyaw + PI
func _enforce_screen_edge(_b: float, _d: float) -> void: pass
## 登り道は専用のカメラを使うので、離れた時の寄せは使わない
func _camera_zoom() -> Dictionary:
    return CAMERA_ZOOM.OFF

func _fit_full_frame() -> void: pass
func _relax_camera_fit_radius(_d: float) -> void: pass
