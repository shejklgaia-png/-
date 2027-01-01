extends "res://works_gate/works_million_battle.gd"
## ビットタラン ハイ（旧100万最適化版）。白色工廠の戦闘を引き継ぎ、自機は通常の出撃装備を使う。
## 決め方: 幅1440の画面で、1画素 = 0.46mm × カメラからの距離(m)。輪郭のずれは半画素まで。


const SlimMachine := preload("res://works_gate/works_slim_machine.gd")
const FOOT_CUES := {"leg_fl": "foot_a", "leg_fr": "foot_b", "leg_rl": "foot_c", "leg_rr": "foot_d"}
var _machine := SlimMachine.new(_se)
var _foot_id := ""
var _foot_weight := 1.0


# 最適化版だけで使う。ダウン時の頭・胴と、連撃中の固定は元の処理を維持する。
func _acquire_stable_camera_part(delta: float, current_broken: bool) -> void:
    var previous := locked_target_part_id
    super._acquire_stable_camera_part(delta, current_broken)
    if not auto_lock_enabled or current_broken or player == null or target == null:
        return
    var parts := target_parts as BittaranParts
    if parts != null and not parts.down_lock_enabled:
        locked_target_part_id = parts.approach_shin_or_hull(player.global_position,
            _auto_lock_move_direction(), previous, locked_target_part_id)


func _dress_player_rig() -> void:
    # 親の固定装備と外見の置き換えを行わず、SeraRig が現在の装備と塗装を復元する。
    pass


func _make_battle_stage() -> Node3D:
    _works = preload("res://works_gate/works_slim_stage.gd").make(self)
    return _works


func _new_boss_skin() -> RefCounted:
    _skin = preload("res://works_gate/works_slim_boss_skin.gd").new()
    return _skin


func _new_ground_fx() -> Node3D:
    return preload("res://works_gate/works_slim_ground_fx.gd").new()


func _dress_railgun() -> void:
    preload("res://works_gate/works_slim_railgun_look.gd").dress(bittaran_railgun)


func _ready() -> void:
    _bittaran_name = "ビットタラン ハイ"
    _bittaran_code = "BITTARAN HIGH"
    _se.include_boss = true
    super._ready()
    var mat := _shadow.material_override as ShaderMaterial
    mat.set_shader_parameter(&"lean", Vector2(0.31, -0.07))
    mat.set_shader_parameter(&"shade", Color(0.045,0.072,0.096,0.43))
    _works._floor_look.set_shader_parameter(&"grit", preload("res://works_gate/works_grit.res"))
    var blade: Node3D = preload("res://works_gate/works_slim_slash.gd").attach(sword_trail)
    preload("res://works_gate/works_warmup.gd").run(camera, [blade])


func _new_leg_wreck() -> Node3D:
    var wreck := preload("res://works_gate/works_slim_wreck.gd").new()
    wreck.detail_sound.connect(_se.one)
    return wreck


## 親の着地・命中・噴射・砲撃の発音時刻をそのまま使う。共有リソースには書き込まない。
func _initialize_bittaran_sfx() -> void:
    if bittaran_railgun != null:
        _se.bind_clip(bittaran_railgun.get("charge_audio"), "charge")
        _se.bind_clip(bittaran_railgun.get("laser_attack_audio"), "fire")
        _se.bind_clip(bittaran_railgun.get("laser_loop_audio"), "beam")


func _land_bittaran_foot(leg_id: String, weight: float) -> void:
    _foot_id = leg_id
    _foot_weight = weight
    super._land_bittaran_foot(leg_id, weight)
    _foot_id = ""
    _foot_weight = 1.0


func _play_bittaran_sound(cue: String) -> void:
    match cue:
        "footstep":
            _se.one(FOOT_CUES.get(_foot_id, "foot_a"), -16.0 + 6.0 * _foot_weight,
                1.11 - 0.12 * _foot_weight)
        "collapse":
            _se.one("collapse", -6.0)
        "punch":
            _se.one("buckle", -12.0)


func _make_bittaran_thud() -> AudioStreamWAV:
    # 親の合成音チャンネルは未使用。下の接地点別の音を使う。
    return null


func _play_bittaran_thud(point: Vector3, pitch: float, base_volume_db: float) -> void:
    # 親が渡す音程は順に胴の跳ね返り、踏みつけ、なぎ払い、弾き。
    var key := "bounce" if pitch < 1.0 else "stomp"
    if pitch > 1.0:
        key = "scrape" if pitch < 1.4 else "gouge"
        if base_volume_db >= -4.0:
            key = "connect"
    var distance := camera.global_position.distance_to(point) if camera != null else 6.0
    _se.one(key, base_volume_db - 2.0 - clampf((distance - 6.0) * 0.55, 0.0, 10.0))


func _tick_bittaran_attack_sfx() -> void:
    _machine.attack(bittaran_attack_frame)


func _initialize_bittaran_sweep_loop_audio() -> void:
    # 専用ループは _se が保持。親の長い余韻を次の技へ持ち越さない。
    pass


func _tick_bittaran_sweep_loop_audio(delta: float) -> void:
    _se.looping("drag", _sweep_hit_window_active(), -13.0, 1.0, delta)


func _handle_bittaran_leg_break(hit_id: String, result: Dictionary,
        active_at_hit: bool, attacking_leg_at_hit: String) -> void:
    super._handle_bittaran_leg_break(hit_id, result, active_at_hit, attacking_leg_at_hit)
    # ダウン中の追加破壊も、1本ごとに鳴らす。
    if bool(result.get("broken", false)) and str(result.get("kind", "")) == "leg":
        _machine.attack({})
        _se.one("break", -6.0, 0.91 if hit_id.begins_with("leg_r") else 1.0)


func _reset_target_after_respawn() -> void:
    _se.clear()
    _machine = SlimMachine.new(_se)
    super._reset_target_after_respawn()


func _physics_process(delta: float) -> void:
    if not _se.active and not (_mission_entry_pending or _validation_result != null or _returning_to_nexus):
        _se.active = true
        _se.one("start", -11.0)
    super._physics_process(delta)
    if _mission_entry_pending or _validation_result != null or _returning_to_nexus:
        if _se.active or _returning_to_nexus:
            _se.clear()
            thruster_audio.call("stop_immediately")
        return
    if not _se.active:
        return
    var gun_time := float(bittaran_railgun.get("elapsed")) if bittaran_railgun != null else 0.0
    _machine.railgun(gun_time, delta)
    var defeat_time := r5_defeat_clock if bittaran_visual_r5 != null else boss_death_elapsed
    _machine.motion(bittaran_r5_pose, open_leg_id(), r5_down_clock, defeat_time,
        training_ko_remaining > 0.0, delta)

func _process(delta: float) -> void:
    super._process(delta)
    if is_instance_valid(target) and is_instance_valid(_works):
        var p := target.get_global_transform_interpolated().origin
        _works._floor_look.set_shader_parameter(&"works_body", Vector2(p.x,p.z))
