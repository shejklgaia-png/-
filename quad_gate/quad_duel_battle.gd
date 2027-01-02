extends "res://quad_gate/quad_battle.gd"
## クアッドとクアッド・タイプ2の新しい戦闘。型ごとに技の表(quad_grey.gd、quad_green.gd)が替わる。
## 部位、狙い、ロックオン、カメラは前からの物(quad_battle.gd)のまま。
const Duel = preload("res://quad_gate/quad_duel_moves.gd")
const Tuning = preload("res://quad_gate/quad_duel_tuning.gd")
const FIGHTERS := {"QUAD": preload("res://quad_gate/quad_grey.gd"), "QUAD_TYPE2": preload("res://quad_gate/quad_green.gd")}
const JOLT_SCREEN := 0.036
const JOLT_BOUNCES := 7.5
const JOLT_DECAY := 9.0
var _sheet: Dictionary
var _duel: Duel
var last_blow_tag := ""
var _jolt := 0.0
var _jolt_t := 0.0


func _ready() -> void:
	_sheet = Tuning.sheet(type)
	_duel = FIGHTERS[type].new()
	_duel.kind = type
	_sturdy = Tuning.STURDY.get(type, {})
	_duel.pace = float(_sheet.rest)
	_duel.recover = float(_sheet.recover)
	_moves = _duel
	BittaranTuning.begin(false)
	_shield_rules()
	super._ready()


## 回避、EN、盾、怯みの手触りは、ビットタラン戦と同じ
func _bittaran_tuned() -> bool:
	return true


func _shield_rules() -> void:
	BittaranTuning.guard_cost = float(_sheet.guard_cost)
	BittaranTuning.guard_back = 40.0
	BittaranTuning.guard_regen = 0.0


func _load_part_stats() -> void:
	super._load_part_stats()
	part_stats["max_hp"] = roundf(float(part_stats.get("max_hp", 320.0)) * float(_sheet.sera_hp) / 320.0)
	player_hp = float(part_stats["max_hp"])


func _target_health_cap() -> int:
	return _adjusted_boss_hp(roundi(_sheet.boss_hp))


func _build_enemy_shooter() -> void:
	super._build_enemy_shooter()
	_duel.arm(self)


func _advance_target_motion(delta: float) -> void:
	_duel.health = float(target_hp) / maxf(1.0, float(_sheet.boss_hp))
	super._advance_target_motion(delta)
	_update_counter(_duel.attack_serial, _live and _duel.phase == "attack" and _duel.slack > 0.0)


func _update_enemy_fire_eligibility() -> void:
	var hits := _pending.duplicate()
	_pending.clear()
	super._update_enemy_fire_eligibility()
	for hit: Dictionary in hits:
		if _live and not _returning_to_nexus and target_hp > 0 and player_hp > 0.0:
			last_blow_tag = str(hit.get("tag", ""))
			incoming_blow = hit.blow
			# 重い一撃は、盾で受けると大きく削られる
			BittaranTuning.guard_cost = float(_sheet.guard_cost) * (float(_sheet.guard_heavy) if hit.blow else 1.0)
			_on_enemy_projectile_hit(player.global_position, hit.direction, false, 2, bool(hit.light) and damage_reaction_active,
				float(hit.damage) * float(_sheet.power) / float(ENEMY_ATTACK_HP_DAMAGE[2]))
			incoming_blow = false
			_shield_rules()


## カウンターは全戦闘で共通の仕組み(main.gd の _update_counter)。ここでは、隙の間と、技で使った部位だけを渡す
func _counter_candidates() -> Array:
	return _duel.striking_parts() if _duel.phase == "attack" else []


func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float, weak_stagger: float, extension: float) -> Dictionary:
	var before := stagger_remaining
	var result := super._apply_target_part_damage(kind, raw_attack, raw_break, weak_stagger, extension)
	if target_hp <= 0 or bool(result.get("broken", false)) or (stagger_remaining > 0.0 and before <= 0.0):
		_light_counter(false)
	return result


func _finish_sortie(message: String, defeated: bool = false) -> void:
	if not _finished:
		_duel.fire.clear()
		_light_counter(false)
	super._finish_sortie(message, defeated)


func _desired_camera_follow_focus_xz() -> Vector2:
	if _duel == null or _duel.phase != "fall":
		return super._desired_camera_follow_focus_xz()
	var mid: Vector3 = _duel.wreck_middle()
	return CAMERA_MATH.desired_follow_focus(Vector2(camera_player_render_position.x, camera_player_render_position.z), Vector2(mid.x, mid.z), CAMERA_PLAYER_FOCUS_LEAD_METERS)


func _zoom_points() -> PackedVector3Array:
	var out := super._zoom_points()
	out.append_array(_duel.wreck_points())
	return out


## 撃破の間は、外れた砲塔や車輪も画面に入れる
func _minimum_boost_camera_radius() -> float:
	var safe := super._minimum_boost_camera_radius()
	var area := get_viewport().get_visible_rect().size
	var points: PackedVector3Array = _duel.wreck_points()
	if points.is_empty() or area.x <= 1.0 or area.y <= 1.0:
		return safe
	var tan_v := tan(deg_to_rad(camera.fov) * 0.5)
	var tan_h := tan_v * area.x / area.y
	if camera.keep_aspect == Camera3D.KEEP_WIDTH:
		tan_h = tan_v
		tan_v = tan_h * area.y / area.x
	var radial := Vector3(sin(camera_yaw), CAMERA_ELEVATION_RATIO, cos(camera_yaw))
	var focus := Vector3(camera_focus_follow_xz.x, TARGET_BASE_HEIGHT - CAMERA_FOCUS_DROP, camera_focus_follow_xz.y)
	for point in points:
		safe = maxf(safe, _camera_radius_for_safe_point(point, focus, camera.global_basis.x.normalized(), camera.global_basis.y.normalized(),
			radial / radial.length(), radial.length(), tan_h, tan_v, TARGET_FRAME_MARGIN_X, TARGET_FRAME_MARGIN_Y, TARGET_FRAME_BOTTOM))
	return safe


func _process(delta: float) -> void:
	super._process(delta)
	if _duel != null and _began_shared:
		_duel.draw(delta)
		_shake(delta)


## 強い着地で、画面が一度沈んで上下に弾む(RULES_EFFECTS_ja.md の値)
func _shake(delta: float) -> void:
	for j: Array in _duel.fire.jolts:
		var away := Vector2(player.global_position.x - j[0].x, player.global_position.z - j[0].z).length()
		var depth := JOLT_SCREEN * float(j[1]) * lerpf(1.0, 0.5, smoothstep(2.0, 12.0, away))
		if depth > _jolt * exp(-JOLT_DECAY * _jolt_t):
			_jolt = depth
			_jolt_t = 0.0
	_duel.fire.jolts.clear()
	if _jolt <= 0.0 or camera == null:
		return
	var fading := _jolt * exp(-JOLT_DECAY * _jolt_t)
	var tall := 2.0 * camera.global_position.distance_to(player.global_position) * tan(deg_to_rad(camera.fov) * 0.5)
	camera.v_offset = tall * fading * cos(TAU * JOLT_BOUNCES * _jolt_t)
	_jolt_t += delta
	if fading <= 0.0004:
		_jolt = 0.0
		camera.v_offset = 0.0
