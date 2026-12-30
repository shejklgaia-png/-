extends "res://works_gate/works_million_battle.gd"
## 100万最適化版。100万版の戦闘処理を引き継ぎ、形・描画・戦闘音をこの版だけ替える。
## 決め方: 幅1440の画面で、1画素 = 0.46mm × カメラからの距離(m)。輪郭のずれは半画素まで。


const SlimMachine := preload("res://works_gate/works_slim_machine.gd")
const FOOT_CUES := {"leg_fl": "foot_a", "leg_fr": "foot_b", "leg_rl": "foot_c", "leg_rr": "foot_d"}
var _se := preload("res://works_gate/works_slim_sound.gd").new()
var _machine := SlimMachine.new(_se)
var _player_prev: Dictionary = {}
var _foot_id := ""
var _foot_weight := 1.0
var _right_step: AudioStreamPlayer
var _shield_block: AudioStreamPlayer
var _kick_impact: AudioStreamPlayer
var _bash_impact: AudioStreamPlayer


func _dress_player_rig() -> void:
    rig.set_meta("sera_fixed_loadout", LOADOUT)
    rig.ready.connect(func() -> void: preload("res://works_gate/works_slim_player_look.gd").dress(rig, self), CONNECT_ONE_SHOT)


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
    add_child(_se)
    super._ready()
    var blade: Node3D = preload("res://works_gate/works_slim_slash.gd").attach(sword_trail)
    preload("res://works_gate/works_warmup.gd").run(camera, [blade])


func _new_leg_wreck() -> Node3D:
    var wreck := preload("res://works_gate/works_slim_wreck.gd").new()
    wreck.detail_sound.connect(_se.one)
    return wreck


## 親の着地・命中・噴射・砲撃の発音時刻をそのまま使う。共有リソースには書き込まない。
func _initialize_bittaran_sfx() -> void:
    _se.bind_clip(footstep_audio, "step_a")
    footstep_audio.volume_db = -14.0
    _right_step = _se.channel("step_b", -14.0)
    _right_step.max_polyphony = 2
    _shield_block = _se.channel("block", -8.0)
    _kick_impact = _se.channel("kick_hit", -7.0)
    _kick_impact.max_polyphony = 2
    _bash_impact = _se.channel("bash_hit", -7.0)
    _se.bind_clip(hit_audio, "cut_hit")
    _se.bind_clip(melee_finisher_audio, "finish_hit")
    _se.bind_clip(player_hit_audio, "damage")
    _se.bind_clip(player_bullet_hit_audio, "beam_hit")
    _se.bind_clip(guard_bullet_hit_audio, "beam_block")
    player_bullet_hit_audio.volume_db = -9.0
    guard_bullet_hit_audio.volume_db = -9.0
    _se.bind_clip(thruster_audio.get("sustained"), "jet")
    _se.bind_clip(thruster_audio.get("acceleration"), "ignite")
    thruster_audio.set("sound_ready", true)
    if bittaran_railgun != null:
        _se.bind_clip(bittaran_railgun.get("charge_audio"), "charge")
        _se.bind_clip(bittaran_railgun.get("laser_attack_audio"), "fire")
        _se.bind_clip(bittaran_railgun.get("laser_loop_audio"), "beam")


func _on_foot_contact(side: String) -> void:
    if not _se.active:
        return
    if side == "R" and player != null and player.position.y <= 0.05:
        _right_step.play()
    else:
        super._on_foot_contact(side)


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
    _player_prev.clear()
    thruster_audio.call("stop_immediately")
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
    _slim_player_tick(delta)
    var gun_time := float(bittaran_railgun.get("elapsed")) if bittaran_railgun != null else 0.0
    _machine.railgun(gun_time, delta)
    var defeat_time := r5_defeat_clock if bittaran_visual_r5 != null else boss_death_elapsed
    _machine.motion(bittaran_r5_pose, open_leg_id(), r5_down_clock, defeat_time,
        training_ko_remaining > 0.0, delta)


## プレイヤー。成立した動作と実際の接触で鳴らす。
func _slim_changed(key: StringName, value: Variant, initial: Variant = false) -> bool:
    if _player_prev.get(key, initial) == value:
        return false
    _player_prev[key] = value
    return true


func _slim_begins(key: StringName, active: bool) -> bool:
    return _slim_changed(key, active) and active


func _slim_player_tick(delta: float) -> void:
    if training_ko_remaining > 0.0:
        _se.looping("run", false, -24.0, 1.0, delta)
        if _slim_changed(&"ko", true):
            _se.one("ko", -5.0)
        return
    var speed := Vector2(player.velocity.x, player.velocity.z).length()
    var idle := combat_state == CombatState.IDLE and not (step_active or jump_active
        or landing_active or damage_reaction_active or guard_active or back_somersault_active)
    var moving := idle and speed > 0.05
    var motor := moving or step_active or jump_active or back_somersault_active or combat_state != CombatState.IDLE
    var pitch := clampf(0.82 + 0.1 * speed, 0.82, 1.32) if idle else (1.31 if step_active else 1.08)
    _se.looping("run", motor and not damage_reaction_active, -24.0 if moving else -28.0, pitch, delta)
    if _slim_changed(&"move", moving):
        if moving:
            _se.one("engage", -16.0)
        elif idle:
            _se.one("brake", -16.0)
    if _slim_changed(&"step", step_active) and not step_active and not damage_reaction_active:
        _se.one("brake", -14.0, 1.1)
    if _slim_begins(&"second_kick", side_kick_active and side_kick_travel_anchor_set):
        _se.one("kick", -9.0, 1.14)
    if _slim_begins(&"exit", side_kick_linear_active):
        _se.one("dash", -14.0, 1.12)
    if _slim_begins(&"back", back_somersault_active):
        _se.one("kick", -9.0, 0.86)
    if _slim_begins(&"flip", back_somersault_launched):
        _se.one("flip", -10.0)
    if _slim_begins(&"jump", jump_active):
        _se.one("jump")
    # 攻撃中の着地は着地専用モーションを経由しない。
    var grounded := player.position.y <= 0.0001
    var touched := _slim_changed(&"ground", grounded, true) and grounded
    if _slim_begins(&"landing", landing_active) or (touched and not damage_reaction_active and not back_somersault_active):
        _se.one("land", -9.0, 0.9 if landing_from_somersault else 1.0)
    if _slim_changed(&"guard", guard_active) and guard_break_remaining <= 0.0:
        _se.one("guard_up" if guard_active else "guard_down", -12.0)
    if _slim_changed(&"hurt", damage_reaction_active):
        _se.one("flinch" if damage_reaction_active else "rise", -14.0)
    if _slim_changed(&"empty", energy_out):
        if energy_out:
            _slim_empty()
        else:
            _se.one("recover", -16.0)
    if _slim_changed(&"lock", locked_target_part_id, "") and target_hp > 0:
        _se.one("lock", -19.0, 0.86 if locked_target_part_id.is_empty() else 1.0)
    # 追尾なしで次の段へ移る時も、段番号で判別。3段目は剣の軌跡に合わせて遅らせる。
    if _slim_changed(&"state", combat_state, CombatState.IDLE):
        match combat_state:
            CombatState.MELEE_APPROACH, CombatState.STRIKE_TRACK:
                _se.one("draw", -13.0)
            CombatState.DASH, CombatState.BASH_TRACK, CombatState.BACK_KICK_TRACK:
                _se.one("engage", -12.0, 1.16)
            CombatState.BASH:
                _se.one("bash", -9.0)
    var stage := strike_index if combat_state == CombatState.STRIKE else -1
    if _slim_changed(&"strike", stage, -1):
        _player_prev[&"swung"] = false
    if stage >= 0 and not bool(_player_prev.get(&"swung", false)):
        if float(rig.call("get_clip_time")) >= float(STRIKE_TRAIL_OFFSETS[stage]):
            _se.one("swing%d" % (stage + 1), -9.0)
            _player_prev[&"swung"] = true


func _start_omni_step(flick: Vector2) -> bool:
    var started := super._start_omni_step(flick)
    if started:
        _se.one("kick" if side_kick_active else "dash", -10.0, 1.0 - step_flick_direction.y * 0.08)
    return started


func _toggle_auto_lock_mode() -> void:
    super._toggle_auto_lock_mode()
    _se.one("lock", -15.0, 1.22 if auto_lock_enabled else 0.8)


func _toggle_lock_lines() -> void:
    super._toggle_lock_lines()
    _se.one("lock", -16.0, 1.14 if lock_lines_visible else 0.76)


func _slim_empty() -> void:
    var now := Time.get_ticks_msec()
    if now - int(_player_prev.get(&"warn_ms", -200)) >= 200:
        _se.one("empty", -12.0)
        _player_prev[&"warn_ms"] = now


func _warn_flick_out_of_energy() -> void:
    super._warn_flick_out_of_energy()
    _slim_empty()


func _player_slammed() -> void:
    super._player_slammed()
    _se.one("slam", -7.0)


## 蹴り・盾打ちだけ、親が共用する剣の命中音を専用音に替える。
func _register_side_kick_hit() -> void:
    var sword := hit_audio
    hit_audio = _kick_impact
    _kick_impact.pitch_scale = 0.93 if back_somersault_active else 1.0
    super._register_side_kick_hit()
    hit_audio = sword


func _register_bash_hit() -> void:
    var sword := hit_audio
    hit_audio = _bash_impact
    super._register_bash_hit()
    hit_audio = sword


func _on_enemy_projectile_hit(world_position: Vector3, incoming_direction: Vector3, is_bullet: bool,
        attack_type: int, non_staggering: bool = false, damage_multiplier: float = 1.0) -> void:
    var vulnerable := training_ko_remaining <= 0.0 and not _knockdown_safe()
    var broken := guard_break_remaining > 0.0
    var guarding := guard_active
    var hull := player_hit_audio
    if guarding and not is_bullet:
        player_hit_audio = _shield_block
    super._on_enemy_projectile_hit(world_position, incoming_direction, is_bullet,
        attack_type, non_staggering, damage_multiplier)
    player_hit_audio = hull
    if not vulnerable:
        return
    # 盾破壊時と、破壊後の追撃は親の通常の被弾音より前に処理が終わる。
    if broken:
        _se.one("beam_hit" if is_bullet else "damage", -10.0)
    elif guarding and guard_break_remaining > 0.0:
        _se.one("shatter", -6.0)
