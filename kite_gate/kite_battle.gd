extends "res://scripts/main.gd"
## KITE owns its rig, its attack clock and its destructible wing sockets.
## The shared combat controller owns all SERA inputs, weapons, guard and EN.
const KiteActor = preload("res://kite_gate/kite_actor.gd")
const KiteTrails = preload("res://kite_gate/kite_motion_trails.gd")
const KiteParts = preload("res://kite_gate/kite_parts.gd")
const KiteMoves = preload("res://kite_gate/kite_moves.gd")
const KiteSound = preload("res://kite_gate/kite_sound.gd")
var _kite_se: KiteSound
const MUSIC := "res://sera_boss_cyber/sera_kite_storm_dive.ogg"
const SOLID_HALF := 0.67
const Tuning = preload("res://kite_gate/kite_tuning.gd")
const Wreck = preload("res://kite_gate/kite_wreck.gd")
## 強い着地の縦揺れ(RULES_EFFECTS_ja.md の値)
const JOLT_SCREEN := 0.036
const JOLT_BOUNCES := 7.5
const JOLT_DECAY := 9.0
@export var fine := false      ## ハイ版の見た目で戦う(kite_fine_battle.tscn)。技、当たり、数値は同じ
var _jolt := 0.0
var _jolt_t := 0.0
const ENTRY_Z := -9.0
var _actor := KiteActor.new()
var _moves := KiteMoves.new()
var _trails: KiteTrails
var _fx_id := 0
var _flight_settling := false
var _airborne_last := false
var _visual_dt := 0.0
var _sockets := KiteParts.new()
var _wreck := Wreck.new()
## 下半身の傷み具合の合図。1 右の腿の装甲が割れ、火花が漏れる / 2 左の脛も割れ、火花と煙が続く
const WORN := [0.62, 0.28]
const EARLY := ["Thigh_R", "Shin_L"]
## 壊れた後に、火花が漏れる所
## 煙が立つ所。機体の後ろ側に置き、前から見た構えを隠さない
const SMOKES := {"lower": [["Thigh_L", Vector3(0.05, -0.36, -0.16)], ["Shin_R", Vector3(-0.02, -0.34, -0.14)]],
    "wing_l": [["Wing_L", Vector3(0.66, 0.06, -0.62)]], "wing_r": [["Wing_R", Vector3(-0.58, 0.06, -0.54)]]}
const LEAKS := {"lower": ["Thigh_R", "Shin_L", "Shin_R"], "wing_l": ["Wing_L"], "wing_r": ["Wing_R"]}
var _worn := 0
## 両翼が折れてから、胸の板が床で剥がれるまで(動作の中の秒)
const PEEL := 0.47
var _peeled := false
## ロックが移る時、印を今の所から次の所へ滑らせる
const GLIDE_LOCK := 0.20
var _mark_id := "?"
var _mark_from := Vector3.ZERO
var _mark_at := Vector3.ZERO
var _mark_t := 1.0
var _marking := false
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
# 天鉤・反転落とし: 右手で胸をつかんだSERAを吊り上げ、背中から床へ叩きつけ、少しの間押さえ込む。
# 手が開くと、SERAは肩越しに後ろへ転がって立つ(受け身)
const HELD_CHEST := 1.22
## 背で着いた時の胸の高さと、体の傾き(足が少し跳ね上がる)
const LYING_CHEST := 0.58
const LYING_TILT := 1.74
const CLAW_REACH := 0.32
## 叩きつけてから手が開くまで。動作の中の秒
const RELEASE_AT := 3.04
const ROLL := 0.52
var _held := false
## 足元の影。逆落としの間だけ、広さと濃さで落ちて来る時を知らせる
const SHADE := Color("202329")
const SHADE_FAR := Color("30353d")
const SHADE_NEAR := Color("07080a")
var _shade_paint: StandardMaterial3D
var _sparks := 0
## 重い技を盾で受けた時に、攻撃の向きへ押し下げられる距離(m)と、残り。受けても、そのまま斬り返せる近さには残れない
const SHOVE := 3.2
const SHOVES := [3, 5, 6, 7, 8, 9, 13, 16, 22, 23]
var _shove := Vector3.ZERO
## 盾で続けて受けるほど、盾の減り(倍)が増える。割れたら忘れる
const GUARD_WEAR := 0.12
var _held_gap := Vector3.ZERO
var _held_time := 0.0
var _held_way := Vector3.BACK
var _held_goal := 0.0
var _held_tilt := 0.0
var _held_swing := 0.0
## 足元から見た胸の高さ
var _held_height := HELD_CHEST
## 1つ前の物理コマの傾きと胸の高さ。描く時に間を取る
var _held_before := Vector2(0.0, HELD_CHEST)
var _pinned := false
## 空へ連れて行かれる間、体は手に付いて回る。つかんだ手の向きと、その時の体の向き、手から胸までの向き
const CARRY_AT := 1.54
const LET_DOWN := 2.59
var _carried := false
var _carry_hand := Basis.IDENTITY
var _carry_body := Basis.IDENTITY
var _carry_way := Vector3.DOWN
var _carry_turn := Basis.IDENTITY
var _carry_before := Basis.IDENTITY
## 錐揉みに押されている間か、当たった回数
var _bored := false
var _bore_hits := 0
## 空へ連れて行かれる時、カメラが見上げる高さ(m)
var _rise_view := 0.0
const SPIRAL_VIEW := 1.5
var _roll := 0.0
var _rig_own := Transform3D.IDENTITY
var _rig_leaned := false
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
    BittaranTuning.begin(false)
    Tuning.begin()
    _prepare_boss_tuning("カイト ハイ版" if fine else "カイト", Tuning)
    set_meta(&"sera_tiled_ink", true)      # 輪郭線を、機体の近くの升目だけで塗る(sera_combat_ink.gd)
    _shield_rules()
    super._ready()
    _kite_se = KiteSound.new()
    _kite_se.name = "KiteSE"
    add_child(_kite_se)
    get_tree().process_frame.connect(_stand_rig)
    _warm_up()
    if angle_debug_button != null:
        angle_debug_button.hide()
    _make_battle_labels()
    _refresh_labels()
    _refresh_integrity()
    if get_tree().root.get_node_or_null("NexusMissionTransition") == null:
        begin_mission_battle.call_deferred()

## 効果の塗りを、始まってすぐ見えない大きさで描いておく。初めて当てた時や着地した時に、塗りの準備で止まるのを防ぐ
func _warm_up() -> void:
    var speck := QuadMesh.new()
    var bench := Node3D.new()
    for paint: Material in [hit_burst.get("material"), _trails.get("_mat"), _actor.look.flash_paint()]:
        if paint == null:
            continue
        var card := MeshInstance3D.new()
        card.mesh = speck
        card.material_override = paint
        bench.add_child(card)
    preload("res://works_gate/works_warmup.gd").run(camera, [bench, _moves.get("_ground"), _moves.wind, _moves.get("_jets")])
    bench.free()

## 画面の表示。見た目は同じまま、描く回数の少ない版へ替える(works_battle.gd と同じ)
func _build_overlay() -> void:
    super._build_overlay()
    _change_script(touch_ui, preload("res://works_gate/works_touch_overlay.gd"))
    _change_script(clean_training_hud, preload("res://works_gate/works_vitals_hud.gd"))

func _change_script(node: Control, version: GDScript) -> void:
    var kept := {}
    for property: Dictionary in (node.get_script() as GDScript).get_script_property_list():
        if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
            kept[property.name] = node.get(property.name)
    node.set_script(version)
    for key: String in kept:
        node.set(key, kept[key])
    node.queue_redraw()

func _exit_tree() -> void:
    if _shared_ready:
        _end_move_fx()
        _kite_se.clear()
        _moves.stop()
        get_tree().process_frame.disconnect(_stand_rig)
        super._exit_tree()

func _record_sera_save(method: String, arguments: Array = []) -> void:
    # A KITE sortie does not count as training or unlock another boss's loot.
    if method == "record_game_time":
        super._record_sera_save(method, arguments)

func _target_health_cap() -> int:
    return roundi(Tuning.boss_hp)

## 回避、EN、盾、怯みの手触りは、作り直したビットタラン戦と同じ
func _bittaran_tuned() -> bool:
    return true

func _load_part_stats() -> void:
    super._load_part_stats()
    part_stats["max_hp"] = roundf(float(part_stats.get("max_hp", 320.0)) * Tuning.sera_hp / 320.0)
    player_hp = float(part_stats["max_hp"])

func _dodge_first() -> bool:
    return _live and _moves.menacing()

func _start_attack() -> bool:
    # 登場の間は、まだ斬る相手が降りて来ていない
    return false if _moves.arriving() else super._start_attack()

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
        _sockets.register_mesh(node as MeshInstance3D)
    var loose: Array = []
    for key: String in _actor.joints:
        if key.ends_with("_chip"):
            loose.append(_actor.joints[key])
    for part: String in KiteActor.LOOSE:
        for key: String in KiteActor.LOOSE[part]:
            loose.append(_actor.joints[key])
    _wreck.learn(loose)
    _actor.dress(fine)
    _sockets.look = _actor.look
    var ink := OUTLINE_SCRIPT.new()
    ink.name = "ViewEdges"
    _actor.model.add_child(ink)
    _moves.setup(self, target, _actor, Vector3(player.position.x,0,player.position.z))

    if battle_stage != null and battle_stage.demo_light != null:
        battle_stage.demo_light.bind_armor(_actor.look.armor_material())
    add_child(_wreck)
    _trails = KiteTrails.new()
    _trails.name = "KiteMotionTrails"
    add_child(_trails)
    _trails.bind_parts(_actor.joints, _actor.tips)
    _sample_kite()
    # 画面の収まりは立ち姿で決め、機体は空の上で待たせる
    _moves.lie_in_wait()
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
    _kite_se.active = true
    if ResourceLoader.exists(MUSIC, "AudioStream"):
        var track := ResourceLoader.load(MUSIC, "AudioStream") as AudioStreamOggVorbis
        if track != null:
            _music = AudioStreamPlayer.new()
            _music.name = "KiteBattleMusic"
            _music.stream = track
            _music.volume_db = -8.0
            _music.finished.connect(_music.play.bind(track.loop_offset))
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
        action = "部位破壊"
    elif stagger_remaining > 0.0:
        action = "よろけ"
    if action != _last_action or _caption.text.is_empty():
        _last_action = action
        _caption.text = "カイト" + ("  HARD" if Tuning.level == "hard" else "") + ("   /   " + action if Edition.dev() and not action.is_empty() else "")

func _refresh_integrity() -> void:
    if _integrity == null:
        return
    var status := _sockets.status_line()
    if _last_status != status:
        _last_status = status
        _integrity.text = status

func _sample_kite() -> void:
    if not _moves.dirty:
        return
    _actor.apply_pose(_moves.clip, _moves.clip_time, _moves.link)
    _actor.apply_lift(_moves.lift)
    _actor.apply_shift(_moves.shift)
    _actor.lean(_moves.sway())
    _actor.lamp(_moves.lamp)
    _sockets.sync_volumes()
    _measure_kite()
    _moves.dirty = false

func _advance_target_motion(delta: float) -> void:
    _pending_contact = {}
    _keep_lock_valid()
    _visual_dt = 0.0
    # 連の間は共通の物理時計が停止分を引いた後。描画側の残り時間で二重に止めない。
    if not _live or _returning_to_nexus or (hit_stop_remaining > 0.0 and not _bored):
        return
    _moves.legs = _sockets.is_intact(KiteParts.LOWER)
    if _shove.length_squared() > 0.0004 and not _held:
        var slide := _shove * (1.0 - exp(-9.0 * delta))
        _shove -= slide
        player.move_and_collide(slide)
    var stunned := stagger_remaining > 0.0 or part_break_remaining > 0.0
    if not stunned:
        _visual_dt = delta
    _pending_contact = _moves.advance(delta, player.global_position,
        _sockets.is_intact(KiteParts.LEFT), _sockets.is_intact(KiteParts.RIGHT), stunned)
    _update_counter(_moves.attack_serial, not _held and _moves.counter_open(player.global_position))
    if _moves.can_grab(player.global_position):
        _try_grab()

func _kite_audio(delta: float) -> void:
    # 登場・錐揉みはロック対象と実機が別の位置にある。音量は実際の胴から取る。
    var shell := _actor.joints.Shell as Node3D
    var ear := player.global_position + Vector3.UP * HELD_CHEST
    _kite_se.tick(_moves, delta, shell.global_position.distance_to(ear), target.rotation.y)

func _finalize_target_pose(delta: float) -> void:
    # Remove the dummy's bob before touching the rig or querying lock geometry.
    target.position.y = TARGET_BASE_HEIGHT
    target_collider.position.y = _moves.lift
    _sample_kite()
    if _live and not _returning_to_nexus:
        _kite_audio(delta)
    if hit_stop_remaining <= 0.0:
        _advance_wreck(delta)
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
    _place_shade()
    _refresh_labels()

func _place_shade() -> void:
    if target_floor_mark != null:
        var under := target.position + _moves.shade_offset(player.global_position)
        target_floor_mark.position = Vector3(under.x, -0.026, under.z)
        var cue: Vector2 = _moves.shade()
        target_floor_mark.scale = Vector3(cue.x, 1.0, cue.x)
        if _shade_paint == null and target_floor_mark is MeshInstance3D:
            _shade_paint = (target_floor_mark as MeshInstance3D).material_override.duplicate()
            (target_floor_mark as MeshInstance3D).material_override = _shade_paint
        if _shade_paint != null:
            _shade_paint.albedo_color = SHADE.lerp(SHADE_FAR, clampf((cue.x - 1.0) / 0.95, 0.0, 1.0)).lerp(SHADE_NEAR, cue.y)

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
    _trails.sample_motion(_moves.trailing, _visual_dt, _moves.clip_time)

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
    var shielded := guard_active
    # 盾は、続けて受けるほど1回の減りが大きくなる。たまに受ける分には軽く、受けるだけで待つと割れる
    _shield_rules(power)
    if int(hit.id) == KiteMoves.PIERCE and not shielded:
        _bore(hit.direction)
        return
    if training_ko_remaining <= 0.0 and not _knockdown_safe():
        _kite_se.impact(int(hit.id), shielded, _moves.clip_time)
    incoming_blow = hit.get("blow", false)
    _on_enemy_projectile_hit(player.global_position, hit.direction, false, 2, false, power)
    incoming_blow = false
    # 当たった瞬間の軽い揺れ。盾で受けた時は半分
    _moves.jolts.append([player.global_position, clampf(float(hit.damage) / 130.0, 0.22, 0.62) * (0.5 if shielded else 1.0)])
    if not shielded and _moves.chase.on and guard_break_remaining > 0.0:
        _moves.crack(guard_break_remaining)      # 倒れている間にもう一度当たった。動けるようになる時に合わせ直す
    if shielded:
        _moves.blocked()
        if guard_break_remaining > 0.0 and shield <= 0.0:
            _moves.crack(guard_break_remaining)
            _moves.forget()
            _kite_se.one("arc_fault", -9.0, 0.8)
        if guard_active and int(hit.id) in SHOVES:
            _shove = (hit.direction as Vector3) * SHOVE

## 盾の決まり。割れた盾は少し戻るまで構えられず、構えている間は戻らない。満タンの盾は、どんな重い一撃も1回は受け止める
func _shield_rules(power := 0.0) -> void:
    BittaranTuning.guard_back = Tuning.guard_back
    BittaranTuning.guard_regen = Tuning.guard_regen
    BittaranTuning.guard_cost = Tuning.guard_cost * (1.0 + (GUARD_WEAR * _moves.worn() if power > 0.0 else 0.0))
    if power > 0.0 and shield > TEST_SH_MAX - 0.5:
        var full := float(ENEMY_ATTACK_SHIELD_COST[2]) * power * float(part_stats.get("guard_cost_mult", 1.0)) / maxf(0.2, float(part_stats.get("guard_defense_mult", 1.0)))
        BittaranTuning.guard_cost = minf(BittaranTuning.guard_cost, Tuning.guard_most / maxf(full, 0.01))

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
    _counter_contact = true
    _light_counter(false)
    _held = true
    _pinned = false
    _held_time = 0.0
    _held_goal = 0.0
    _held_swing = 0.0
    _held_way = Vector3.BACK.rotated(Vector3.UP, target.rotation.y)
    _moves.bite()
    _kite_se.one("catch", -8.0)
    _held_gap = player.global_position + Vector3.UP * HELD_CHEST - _held_chest()

## 錐揉みの鼻先に押され続ける。やられの動きは始めの1回だけで、当たるたびにやり直さない
func _bore(way: Vector3) -> void:
    if _held or player_hp <= 0.0 or down_remaining > 0.0 or training_ko_remaining > 0.0 or _knockdown_safe():
        return
    _begin_damage_reaction(way)
    if not damage_reaction_active:
        return
    _moves.bore()
    _counter_serial = _moves.attack_serial
    _counter_contact = true
    _light_counter(false)
    _held = true
    _bored = true
    _pinned = false
    _carried = false
    _bore_hits = 0
    _held_time = 0.0
    _held_way = way
    _held_swing = 0.0
    _held_gap = player.global_position + Vector3.UP * HELD_CHEST - _bored_chest()

func _bored_chest() -> Vector3:
    return _moves.nose() + _held_way * 0.16

func _advance_bore(delta: float) -> void:
    if _moves.stopped():
        player.velocity = Vector3.ZERO
        return
    _held_time += delta
    _held_swing += ((0.92 - _held_tilt) * 240.0 - _held_swing * 31.0) * delta
    _held_tilt += _held_swing * delta
    var at := _bored_chest() + _held_gap * (1.0 - smoothstep(0.0, 0.06, _held_time))
    player.global_position = at - Vector3.UP * HELD_CHEST
    player.velocity = Vector3.ZERO
    while _held and _bore_hits < _moves.bore_count():
        _bore_hits += 1
        _kite_se.drill(_bore_hits)
        var move: Dictionary = KiteMoves.MOVES[KiteMoves.BORE]
        var spark := _moves.nose()
        # The last impact already uses the common incoming hit path.
        if _bore_hits < KiteMoves.BORE_HITS:
            _take_test_damage(float(move.tick) * _moves.might())
            _begin_contact_impact(spark + (camera.global_position - spark).normalized() * 0.6,
                camera.global_basis.x, KiteMoves.BORE_STOP)
            if player_hp <= 0.0 or _finished:
                return
        else:
            var way := _held_way
            _release_grab()
            incoming_blow = true
            _on_enemy_projectile_hit(player.global_position, way, false, 2, false, float(move.last) * _moves.might() / float(ENEMY_ATTACK_HP_DAMAGE[2]))
            incoming_blow = false

## 空へ昇ってから叩きつけるまで、体は手と一緒に回る
func _carry() -> void:
    var hand := (_actor.joints.Hand_R as Node3D).global_basis.orthonormalized()
    _carry_before = _carry_turn
    if not _carried:
        _carried = true
        _carry_hand = hand
        _carry_way = _held_way * cos(_held_tilt) + Vector3.DOWN * sin(_held_tilt)
        _carry_turn = Basis.IDENTITY
        _carry_before = _carry_turn
        return
    var turn := (hand * _carry_hand.inverse()).orthonormalized()
    # 床が近づくにつれて、背中から落ちる向きへ戻す
    var home := smoothstep(LET_DOWN, 3.56, _moves.clip_time)
    _carry_turn = turn.slerp(Basis.IDENTITY, home).orthonormalized()

## 手の中にある胸の位置。立った姿勢では手のひらが胸の正面を押し、吊られるにつれて胸の上へ回る。
func _held_chest() -> Vector3:
    if _carried:
        return _moves.grip() + _carry_turn * _carry_way * CLAW_REACH
    return _moves.grip() + (_held_way * cos(_held_tilt) + Vector3.DOWN * sin(_held_tilt)) * CLAW_REACH

func _advance_damage_knockback(delta: float) -> void:
    if not _held:
        super._advance_damage_knockback(delta)
        return
    if not _moves.holding or player_hp <= 0.0 or target_hp <= 0 or _finished:
        _release_grab()
        return
    if _bored:
        _advance_bore(delta)
        return
    _held_time += delta
    if not _pinned and _moves.clip_time >= CARRY_AT:
        _carry()
    if not _pinned:
        # 胸をつかんで吊るので、持ち上がるにつれて体はあおむけに垂れ、行き過ぎてから落ち着く
        _held_goal = maxf(_held_goal, PI * 0.5 * smoothstep(1.25, 2.3, _moves.grip().y))
        _held_swing += ((_held_goal - _held_tilt) * 190.0 - _held_swing * 15.0) * delta
        _held_tilt += _held_swing * delta
        # つかんだ瞬間のずれは、手の中へゆっくり寄せる
        var at := _held_chest() - Vector3.UP * HELD_CHEST + _held_gap * (1.0 - smoothstep(0.0, 0.16, _held_time))
        at.y = maxf(0.0, at.y)
        player.global_position = at
    player.velocity = Vector3.ZERO
    var push := _held_way
    if not _pinned and _moves.thrown():
        _pinned = true
        _kite_se.one("throw", -7.0)
        _carried = false
        _carry_turn = Basis.IDENTITY
        _carry_before = Basis.IDENTITY
        _roll = 0.0
        player.global_position.y = 0.0
        _on_enemy_projectile_hit(player.global_position, push, false, 2, false,
            float(_moves.throw_damage()) * _moves.might() / float(ENEMY_ATTACK_HP_DAMAGE[2]))
    if _pinned and _held and (_moves.clip_time >= RELEASE_AT or down_remaining > 0.0):
        _release_grab()
        if down_remaining <= 0.0:
            _begin_damage_reaction(push)

func _release_grab() -> void:
    if not _held:
        return
    if not _bored:
        _kite_se.one("unclamp", -13.0)
    _held = false
    _bored = false
    _carried = false
    _carry_turn = Basis.IDENTITY
    _carry_before = Basis.IDENTITY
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
    _stand_rig()
    _held_before = Vector2(_held_tilt, _held_height)
    if _returning_to_nexus and _kite_se.active:
        _kite_se.clear()
    if _finished:
        # 決着音と最後の一撃は残し、共通側で更新されなくなる自機の持続音だけを下げる。
        _se.looping("run", false, -24.0, 1.0, delta)
        thruster_audio.call("update_audio", delta, false, false)
        # 決着の後は共通の戦闘を進めず、機体の最後の動きだけを同じ物理コマで進める(描画の補間がそろう)
        if not _returning_to_nexus:
            _moves.advance(delta, player.global_position,
                _sockets.is_intact(KiteParts.LEFT), _sockets.is_intact(KiteParts.RIGHT), false)
            _sample_kite()
            _advance_wreck(delta)
            _kite_audio(delta)
            _place_shade()
        return
    super._physics_process(delta)
    if _finished or _held_tilt == 0.0:
        return
    if _held and _bored:
        _held_height = HELD_CHEST
        return
    if _pinned:
        _held_tilt = move_toward(_held_tilt, LYING_TILT, delta * 6.0)
        if not _held:
            _roll = minf(1.0, _roll + delta / ROLL)
            _held_tilt = lerpf(LYING_TILT, TAU, smoothstep(0.0, 1.0, _roll))
    elif not _held:
        _held_tilt = move_toward(_held_tilt, 0.0, delta * 5.0)
    _held_height = _chest_above_floor(_held_tilt)
    if _held and not _pinned:
        _held_height = maxf(_held_height, _held_chest().y) - player.global_position.y
    if _held_tilt >= TAU:
        _kite_se.one("foot_l", -17.0, 1.32)
        _held_tilt = 0.0
        _held_height = HELD_CHEST
        _pinned = false

## 体がこれだけ倒れた時の胸の高さ。背で寝て、逆さを通り、転がりの終わりは腹を床から離して足で立つ
static func _chest_above_floor(tilt: float) -> float:
    if tilt <= PI * 0.5:
        return lerpf(HELD_CHEST, LYING_CHEST, sin(tilt))
    return lerpf(LYING_CHEST, HELD_CHEST, smoothstep(PI * 0.7, TAU, tilt))

## SERAの骨組みは毎コマ自分の姿勢を書く。その後で体ごと胸を軸に倒し、次のコマの前に元へ戻す。
## 頭は機体から離れる側へ倒れる。当たりのカプセルは立てたまま
func _lean_rig() -> void:
    if _held_tilt == 0.0 or not is_instance_valid(rig):
        return
    var node := rig as Node3D
    var drawn := _held_before.lerp(Vector2(_held_tilt, _held_height), Engine.get_physics_interpolation_fraction())
    var stance := player.get_global_transform_interpolated().basis.orthonormalized()
    var spin := _carry_before.slerp(_carry_turn, Engine.get_physics_interpolation_fraction())
    var lean := stance.inverse() * (spin * Basis(Vector3.UP.cross(_held_way).normalized(), drawn.x)) * stance
    _rig_own = node.transform
    _rig_leaned = true
    node.transform = Transform3D(lean, Vector3.UP * drawn.y - lean * (Vector3.UP * HELD_CHEST)) * _rig_own

func _stand_rig() -> void:
    if _rig_leaned and is_instance_valid(rig):
        (rig as Node3D).transform = _rig_own
    _rig_leaned = false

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
    _debug_toggle.visible = Edition.dev()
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
            if not KiteMoves.battle_enabled(n):
                continue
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
    if not KiteMoves.battle_enabled(n) or not _live or _finished or _returning_to_nexus:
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

## 1振り目のよろけの量がこれ以上の武器を、重い武器とみなす(大剣18、片手剣10)
const HEAVY_GAIN := 16.0
func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float,
        weak_stagger: float, extension: float) -> Dictionary:
    var before := stagger_remaining
    var rate := _moves.open_rate(player.global_position)
    var heavy := kind == "melee" and float((part_stats.get("stagger_gain", [0.0]) as Array)[0]) >= HEAVY_GAIN
    if heavy:
        raw_break *= Tuning.heavy_wing
        if rate > 1.0:
            rate *= Tuning.heavy_body
            # 大きな隙に止めの一振りが入ると、よろける。続けては掛からない
            var now := float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
            if Tuning.heavy_stun > 0.0 and strike_index >= 2 and before <= 0.0 and now >= stagger_rest_until:
                stagger_remaining = Tuning.heavy_stun
                stagger_rest_until = now + Tuning.heavy_rest
    # 狙いは、今の段で削れる所だけに乗せる。壊れた部位を狙ったままの連続技も、ここで次の部位へ移る
    locked_target_part_id = _sockets.allowed(locked_target_part_id, player.global_position)
    var at := _sockets.stage()
    # 両翼が残っている間に倒し切れないように、体力の底を残す。倒すのは、炉が見えてから
    _sockets.room = INF if at == 2 else target_hp - Tuning.boss_hp * Tuning.floor_hp
    var result := super._apply_target_part_damage(kind, roundi(raw_attack * rate), raw_break * rate, weak_stagger, extension)
    if at == 1:
        result["applied_damage"] = ceili(float(result.get("part_damage", 0.0)))      # 画面の数字は、翼を削った量
    _refresh_integrity()
    _kite_se.armor(result, stagger_remaining > 0.0 and before <= 0.0)
    var broken := bool(result.get("broken", false))
    if broken:
        var burst := Tuning.lower_burst if result.kind == "lower" else Tuning.wing_burst
        target_hp = maxi(ceili(Tuning.boss_hp * Tuning.floor_hp * 0.5), target_hp - roundi(burst))
        _refresh_hp_bar()
        _tear(str(result.part))
        # 破壊した打撃の処理が終わった時点で、連撃中でも次の有効な狙いに移る。
        locked_target_part_id = _sockets.allowed(locked_target_part_id, player.global_position)
    if target_hp <= 0:
        _finish_sortie("カイト   /   撃破", true)
    elif broken or (stagger_remaining > 0.0 and before <= 0.0 and not _moves.reeling()):
        _pending_contact = {}
        _end_move_fx()
        _moves.legs = _sockets.is_intact(KiteParts.LOWER)
        _light_counter(false)
        _moves.interrupt(_sockets.is_intact(KiteParts.LEFT), _sockets.is_intact(KiteParts.RIGHT))
        _refresh_labels()
    return result

# --- 壊れる ---------------------------------------------------------------

## 部位が壊れる瞬間。一瞬止まり、割れ口が白く光って火花が吹き、割れた装甲が飛んで転がる。部位の形は残る
func _tear(part: String) -> void:
    var away := _flat(target.global_position - player.global_position).normalized()
    var lower := part == KiteParts.LOWER
    var spot := _joint_at("Pelvis" if lower else "Wing_L" if part == KiteParts.LEFT else "Wing_R")
    for key: String in KiteActor.SPLIT[part]:
        _split(key + "_chip", spot, away)
    for key: String in KiteActor.LOOSE[part]:
        _split(key, spot, away)
    for key: String in (["Shin_L", "Shin_R"] if lower else ["Wing_L" if part == KiteParts.LEFT else "Wing_R"]):
        _wreck.spray(_joint_at(key), away * 0.5 + Vector3.UP * 0.6, 16 if lower else 24, 6.2)
    if lower:
        _kite_se.one("arc_fault", -8.0)
    _actor.tear(part)
    for vent: Array in SMOKES[part]:
        _wreck.smoulder(_actor.joints[vent[0]], vent[1], 0.76 if part == KiteParts.LOWER else 1.0)
    if _sockets.stage() == 2:
        _peeled = false
    hit_stop_remaining = maxf(hit_stop_remaining, Tuning.tear_stop)
    hit_burst.start_burst(spot + (camera.global_position - spot).normalized() * 0.7, camera.global_basis.x)
    _moves.jolts.append([target.global_position, 1.35 if part == KiteParts.LOWER else 1.0])
    _white = 1.0
    _moves.dirty = true
    _refresh_integrity()

## 割れた装甲を1枚飛ばす。体の中心から外へ、斬られた向きへ流れながら
func _split(key: String, center: Vector3, away: Vector3) -> void:
    var plate: Node3D = _actor.joints[key]
    if not plate.is_visible_in_tree():
        return
    var at := (plate as MeshInstance3D).global_transform * (plate as MeshInstance3D).mesh.get_aabb().get_center()
    var out := (_flat(at - center).normalized() + away * 0.6).normalized()
    _wreck.shed(_actor.look, plate, out * 3.2 + Vector3.UP * 2.8, Vector3.UP.cross(out) * 6.5)
    plate.visible = false

static func _flat(v: Vector3) -> Vector3:
    return Vector3(v.x, 0.0, v.z)

func _joint_at(key: String) -> Vector3:
    return (_actor.joints[key] as Node3D).global_position

## 傷みの合図と、落ちた部品と、断面から漏れる火花
func _advance_wreck(delta: float) -> void:
    var level := 0
    if _sockets.stage() == 0:
        for line: float in WORN:
            level += int(_sockets.share(KiteParts.LOWER) <= line)
    var waist := Vector3.ZERO
    if level > _worn:
        waist = _joint_at("Pelvis")
        _wreck.spray(waist, Vector3.UP * 0.2 + _flat(player.global_position - waist).normalized(), 12, 4.5)
        _kite_se.one("arc_fault", -13.0, 0.95)
        var away := _flat(target.global_position - player.global_position).normalized()
        for key: String in EARLY.slice(_worn, level):
            _split(key + "_chip", waist, away)
            _actor.crack(key)
            _moves.dirty = true
    _worn = level
    if level > 0:
        waist = _joint_at("Pelvis")
        # 自機と機体に隠れないよう、画面で見て腰の両脇から漏らす
        var side := _flat(camera.global_basis.x).normalized() * (1.0 if _wreck.turn() else -1.0)
        if _wreck.leak("lower", waist + side * 0.34, side + Vector3.UP * 0.5, 0.8 if level == 1 else 0.26, delta, 1.6 if level == 1 else 2.2):
            _moves.smoke(waist + side * 0.55, 0.7 if level == 1 else 1.3)
    if _sockets.stage() > 0 and not _finished:
        for part: String in LEAKS:
            if _sockets.is_intact(part):
                continue
            for key: String in LEAKS[part]:
                var out := _flat(_joint_at(key) - _joint_at("Pelvis")).normalized() + Vector3.UP * 0.3
                _wreck.leak(key, _joint_at(key) + out * 0.16, out, 1.5, delta)
    if not _peeled and _sockets.stage() == 2 and (_moves.clip != KiteMoves.BARE or _moves.clip_time >= PEEL):
        # 顔から床へ落ちて、胸の板が剥がれる。起き上がると炉が見える
        _peeled = true
        var chest := _joint_at("Collar")
        var out := Vector3.BACK.rotated(Vector3.UP, target.rotation.y)
        _wreck.shed(_actor.look, _actor.joints.Collar, out * 3.0 + Vector3.UP * 3.0, Vector3.UP.cross(out) * 7.0)
        _wreck.spray(chest, out + Vector3.UP * 0.4, 16, 5.0)
        _actor.tear("chest")
        _kite_se.one("tear", -11.0, 1.2)
    _wreck.breathe(delta, not _moves.hidden())
    _wreck.advance(delta, 0.0)
    for hit: Array in _wreck.landed:
        _moves.smoke(hit[0], 0.9 * float(hit[1]))
        _moves.jolts.append([hit[0], 0.35 * float(hit[1])])
        _kite_se.one("crash", -17.0 + 7.0 * float(hit[1]), 1.12)
    _wreck.landed.clear()
    for at: Vector3 in _wreck.gone:
        _moves.smoke(Vector3(at.x, 0.05, at.z), 1.1)
    _wreck.gone.clear()

func _tick_target_respawn(_delta: float) -> void:
    # A sortie has one boss life. The next deployment instantiates a new rig.
    if target_hp <= 0:
        _finish_sortie("カイト   /   撃破", true)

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
    _release_grab()
    if _held_tilt != 0.0:
        # この後は共通の戦闘が進まない。叩きつけで決着したら倒れたまま、運ばれている途中なら床に立たせる
        _held_tilt = LYING_TILT if _pinned and player_hp <= 0.0 else 0.0
        _held_height = LYING_CHEST
        player.global_position.y = 0.0
    for area: Control in [_debug_toggle, _debug_replay, _debug_panel]:
        if area != null:
            area.hide()
    _end_move_fx()
    if defeated:
        _kite_se.one("fail", -9.0)
        _moves.fall()
    else:
        _moves.stand_down()
    _pending_contact = {}
    _caption.text = message
    _integrity.text = _sockets.status_line()
    set_process_input(false)
    set_process_unhandled_key_input(false)
    # 撃破は、灯が消えて翼が垂れ、静まるまで見せる。敗北は、機体が動作を終えるまで
    await get_tree().create_timer(5.0 if defeated else 2.6, false).timeout
    if is_inside_tree() and not _returning_to_nexus:
        _request_return_to_nexus()

## 部位が壊れた瞬間だけ、灯りと割れ口が白く飛ぶ。1 から 0 へ
var _white := 0.0

func _process(delta: float) -> void:
    super._process(delta)
    if battle_stage != null and battle_stage.demo_light != null:
        _moves.reflect_jets(battle_stage.demo_light)
    _last_sparks()
    if _white > 0.0:
        _actor.look.whiten(_white)
        _white = maxf(0.0, _white - delta / 0.16)
        if _white <= 0.0:
            _actor.look.whiten(0.0)
    _lean_rig()
    _shake(delta)
    if camera != null:
        _moves.screen_right = Vector3(camera.global_basis.x.x, 0.0, camera.global_basis.x.z).normalized()

## 撃破で崩れる間、体のあちこちから火花が出る
func _last_sparks() -> void:
    if not _finished or target_hp > 0 or _sparks >= KiteMoves.LAST_SPARKS.size() or _moves.clip != KiteMoves.DEAD:
        return
    var next: Array = KiteMoves.LAST_SPARKS[_sparks]
    if _moves.clip_time >= float(next[0]):
        _sparks += 1
        _kite_se.one("arc_fault", -14.0, 0.86 + 0.08 * (_sparks % 4))
        var at: Vector3 = (_actor.joints[next[1]] as Node3D).global_position
        hit_burst.start_burst(at + (camera.global_position - at).normalized() * 0.7, camera.global_basis.x)
        _wreck.spray(at, Vector3.UP * 0.6, 9, 4.5)

func _kite_rising() -> bool:
    return _moves.phase == "attack" and _moves.id == KiteMoves.RISE and (_moves.spiralling() or _moves.airborne)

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
    # 空へ連れて行かれる間は、カメラも見上げて、自機とカイトを画面に残す
    var goal := 0.0
    if _held and not _bored and not _pinned:
        goal = maxf(0.0, player.global_position.y - 1.6)
    elif _moves.spiralling():
        goal = SPIRAL_VIEW          # 螺旋で昇る間は、引く代わりに少し見上げる
    _rise_view = lerpf(_rise_view, goal, 1.0 - exp(-delta * (16.0 if goal < _rise_view else 11.0)))
    if _rise_view < 0.01:
        _rise_view = 0.0
    if _kite_rising():
        _jolt = 0.0
    if _jolt <= 0.0:
        camera.v_offset = _rise_view
        return
    var fading := _jolt * exp(-JOLT_DECAY * _jolt_t)
    var tall := 2.0 * camera.global_position.distance_to(player.global_position) * tan(deg_to_rad(camera.fov) * 0.5)
    camera.v_offset = _rise_view + tall * fading * cos(TAU * JOLT_BOUNCES * _jolt_t)
    _jolt_t += delta
    if fading <= 0.0004:
        _jolt = 0.0
        camera.v_offset = _rise_view

## 自機が床に叩きつけられた時の土煙と縦揺れ
func _player_slammed() -> void:
    _moves.slam(player.global_position)

func _acquire_stable_camera_part(delta: float, current_broken: bool) -> void:
    if player == null or target == null or target_parts == null:
        return
    if not auto_lock_enabled:
        locked_target_part_id = _sockets.allowed(locked_target_part_id, player.global_position)
        return
    locked_target_part_id = _sockets.select_actor_parallel_lines_part(player.global_position, target.global_position)
    auto_lock_initialized = true
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0

func _switch_lock_screen_direction(direction: int) -> void:
    if direction == 0 or auto_lock_enabled or camera == null or not _live:
        return
    if _combo_lock_retention_active() or training_ko_remaining > 0.0:
        return
    # 候補が2つの時は必ず左右の翼。片方が画面端を越えていても切り替えられる。
    var order := _sockets.targets()
    if order.is_empty():
        return
    var current := order.find(locked_target_part_id)
    locked_target_part_id = order[0] if current < 0 else order[posmod(current + signi(direction), order.size())]
    manual_part_lock_active = true
    auto_lock_pending_part = ""
    auto_lock_pending_elapsed = 0.0
    _update_target_marker_projection()

## 手動で選んだ部位が壊れたり、段が変わったりしたら、次に狙える所へ移す
func _keep_lock_valid() -> void:
    if _live and not _combo_lock_retention_active():
        locked_target_part_id = _sockets.allowed(locked_target_part_id, player.global_position)

func _current_lock_aim_world() -> Vector3:
    if _marking and _mark_t < 1.0:
        return camera_target_render_position + _mark_at
    return camera_target_render_position + _sockets.get_part_local_aim(locked_target_part_id)

## 印は、ロックが移ると短い間に滑って移る。攻撃の向きは、滑らせずに次の部位を見る
func _update_target_marker_projection() -> void:
    var goal := _sockets.get_part_local_aim(locked_target_part_id)
    if _mark_id != locked_target_part_id:
        _mark_from = _mark_at if _mark_id != "?" else goal
        _mark_t = 0.0 if _mark_id != "?" else 1.0
        _mark_id = locked_target_part_id
    _mark_t = minf(1.0, _mark_t + get_process_delta_time() / GLIDE_LOCK)
    _mark_at = _mark_from.lerp(goal, smoothstep(0.0, 1.0, _mark_t))
    _marking = true
    super._update_target_marker_projection()
    _marking = false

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

# 「昇」は0.73秒で向きが決まり、0.80秒から旋回する。
# 画面の左右軸で軌道を一度だけ測り、見上げ中に翼や機体を追い回さない。
var _rise_framed := false
var _rise_start := Vector3.ZERO
var _rise_center := Vector3.ZERO
var _rise_end := Vector3.ZERO
var _rise_edge := Vector3.ZERO
var _rise_near := Vector3.ZERO
var _rise_render_target := Vector3.ZERO
var _rise_camera_active := false

func _frame_rise() -> void:
    var clip := _moves.clip
    var yaw := target.rotation.y - _actor.clip_value(clip, _moves.clip_time, "turn")
    var right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
    var near_axis := right.cross(Vector3.UP)
    var now := _actor.clip_point(clip, _moves.clip_time, "ride")
    var origin := target.global_position - Vector3(now.x, 0.0, now.z).rotated(Vector3.UP, yaw)
    var start := _actor.clip_point(clip, 0.80, "ride")
    _rise_start = origin + Vector3(start.x, 0.0, start.z).rotated(Vector3.UP, yaw)
    var last := _actor.clip_point(clip, _actor.clip_length(clip), "ride")
    _rise_end = origin + Vector3(last.x, 0.0, last.z).rotated(Vector3.UP, yaw)
    var low := Vector2.ZERO
    var high := Vector2.ZERO
    # hidden() で姿が消えるまでの60Hzの軌道。奥行きは手前側で余裕を取る。
    for i in range(roundi(0.80 * KiteActor.HZ), ceili(1.75 * KiteActor.HZ) + 1):
        var point := _actor.clip_point(clip, i / KiteActor.HZ, "ride")
        var offset := Vector3(point.x - start.x, 0.0, point.z - start.z).rotated(Vector3.UP, yaw)
        var projected := Vector2(offset.dot(right), offset.dot(near_axis))
        low = low.min(projected)
        high = high.max(projected)
    var mid := (low + high) * 0.5
    _rise_center = _rise_start + right * mid.x + near_axis * mid.y
    var wing := 0.0
    for corner in _corners:
        wing = maxf(wing, absf(corner.dot(right)))
    _rise_edge = right * ((high.x - low.x) * 0.5 + wing)
    _rise_near = near_axis * (high.y - mid.y)
    _rise_framed = true

func _advance_camera_follow_focus(delta: float) -> void:
    # 距離・方位・画角に同じ中心を使う。消えた後は旋回を追わず終点へつなぐ。
    if not _kite_rising() or _moves.clip_time < 0.73:
        _rise_framed = false
    else:
        if not _rise_framed:
            _frame_rise()
        var t := _moves.clip_time
        var enter := smoothstep(0.73, 0.95, t)
        var leave := smoothstep(1.75, _actor.clip_length(_moves.clip), t)
        _rise_render_target = camera_target_render_position
        _rise_camera_active = true
        camera_target_render_position = _rise_start.lerp(_rise_center, enter).lerp(_rise_end, leave)
        var span := enter * (1.0 - leave)
        _corners.append((_rise_near - _rise_edge) * span)
        _corners.append((_rise_near + _rise_edge) * span)
    super._advance_camera_follow_focus(delta)

func _apply_charge_view(delta: float) -> void:
    super._apply_charge_view(delta)
    # カメラ配置終了。入力ガイドと部位マーカーは補間された実機位置に戻す。
    if _rise_camera_active:
        camera_target_render_position = _rise_render_target
        _corners.resize(_corners.size() - 2)
        _rise_camera_active = false

func _measure_kite() -> void:
    # Store offsets once per physics sample. A missing tip cannot enlarge the
    # camera envelope after that wing is lost. Add a little armor clearance.
    # 錐揉みの上昇中は回転する翼端でズームが往復しないよう、直前の画角計算用の点を保つ。
    if (_moves.arriving() or _kite_rising()) and not _corners.is_empty():
        return
    _corners.clear()
    for point in _actor.markers:
        if point.is_visible_in_tree():
            # The nose swings overhead for a moment while unfolding. Following it
            # would pump the camera in and out on every transformation.
            var offset := point.global_position - target.global_position - _moves.offset()
            offset.y = minf(offset.y, _moves.headroom())
            _corners.append(offset)

## 空へ連れて行かれる間は、カメラが見上げて追う。引いて全部を入れようとしない
func _soaring() -> bool:
    return _rise_view > 0.0 and _held or _held and not _bored and _moves.clip_time >= CARRY_AT and not _pinned

func _full_frame_safe() -> bool:
    return true if _soaring() else super._full_frame_safe()

## 速く飛んでいる間は、少し先(LOOK_AHEAD 秒後)の形も画面に入れる。翼の先が、1、2コマ遅れて外へ出るのを防ぐ
const LOOK_AHEAD := 0.05
var _seen_frame := -1
var _seen_at := Vector3.ZERO
var _seen_way := Vector3.ZERO
func _zoom_points() -> PackedVector3Array:
    var points := super._zoom_points()
    var frame := Engine.get_process_frames()
    if frame != _seen_frame:
        var way := (camera_target_render_position - _seen_at) / maxf(get_process_delta_time(), 0.001)
        _seen_way = way.limit_length(40.0) if frame == _seen_frame + 1 else Vector3.ZERO
        _seen_frame = frame
        _seen_at = camera_target_render_position
    if _rise_camera_active:
        _seen_way = Vector3.ZERO
    if _seen_way.length_squared() > 36.0 and _camera_turned():
        for i in points.size():
            points.append(points[i] + _seen_way * LOOK_AHEAD)
    return points

## 通り過ぎたり飛ばされたりして、カメラの向きが2機を結ぶ線から大きく外れている(2機が左右に開いて映る)
func _camera_turned() -> bool:
    var apart := camera_player_render_position - camera_target_render_position
    return camera != null and absf(wrapf(atan2(apart.x, apart.z) - camera_yaw, -PI, PI)) > 0.6

## 2機が画面の左右へ同じだけ離れて映る所。手前の機体ほど大きく横へずれて映るので、カメラからの奥行きで分ける
func _even_share() -> float:
    var out := -camera.global_basis.z
    var mine := maxf(1.0, (camera_player_render_position - camera.global_position).dot(out))
    var its := maxf(1.0, (camera_target_render_position - camera.global_position).dot(out))
    return its / (its + mine)

## 離れるほど寄せて、次の技の予備動作を大きく見せる。飛んで来る直前と、空へ消えている間は寄せない
func _camera_zoom() -> Dictionary:
    if _soaring():
        return CAMERA_ZOOM.OFF
    var busy := _held or _rise_view > 0.0 or _finished or _moves.phase == "entry" or _moves.rushing(0.12)
    var hurled := damage_reaction_active or down_remaining > 0.0 or _camera_turned()
    return {"near": 3.0, "far": 7.5, "most": 1.5, "room": 0.0 if busy else 1.0, "calm": 20.0, "side": 0.056, "top": 0.205,
        "hurry": 5.0 if hurled else 1.0, "toward": _even_share() if hurled else CAMERA_ZOOM.TOWARD,   # 飛ばされて離れた間は、左右いっぱいを使って引かずに済ませる
        "lift": 0.0 if _held or _moves.phase == "away" or _moves.id >= KiteMoves.RISE and _moves.id <= KiteMoves.BORE else 1.0}


func _minimum_boost_camera_radius() -> float:
    var tall := camera_player_render_position.y
    if _soaring():
        camera_player_render_position.y = minf(tall, 0.6)
    var safe := super._minimum_boost_camera_radius()
    camera_player_render_position.y = tall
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
    if _rise_camera_active:
        return camera_yaw
    # Preserve the player's reference direction through the crossing. Track
    # the departing target gradually, using the same continuous frame fit.
    if _moves.airborne and not (camera_zoom.fits and damage_reaction_active and _moves.clip_time > 1.3):
        return camera_yaw
    var desired := super._adaptive_camera_yaw(player_bearing, delta)
    # 離れて左右に分かれた時は、早く相手の方へ回り込む。2機を小さくせずに済む
    var turn := 115.0
    if camera_zoom.fits:
        if damage_reaction_active or down_remaining > 0.0:
            turn = 260.0
            desired = lerp_angle(camera_yaw, player_bearing, 0.9)
        elif absf(wrapf(player_bearing - camera_yaw, -PI, PI)) > 0.8:
            turn = 190.0
    return rotate_toward(camera_yaw, desired, deg_to_rad(turn) * delta)

func _stable_shoulder_camera_yaw(player_bearing: float, delta: float) -> float:
    return _adaptive_camera_yaw(player_bearing, delta)

func _enforce_screen_edge(bearing: float, delta: float) -> void:
    if not _rise_camera_active and not _moves.airborne:
        super._enforce_screen_edge(bearing, delta)


func _counter_candidates() -> Array:
    # よろけに移ると id はゼロに戻る。直前の攻撃の当たりを使う。
    var used := _moves.striking_parts
    var ids := []
    for part in _sockets.targets():
        if part in used:
            ids.append(part)
    return ids
