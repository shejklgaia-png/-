extends "res://scripts/main.gd"
## ダウンバーストの出撃先。操作、武器、ガード、ENは共通の戦闘がそのまま受け持つ。
## 機体の時計と技と風は downburst_moves.gd、斬れる所は downburst_parts.gd。
const Actor = preload("res://downburst_gate/downburst_actor.gd")
const Parts = preload("res://downburst_gate/downburst_parts.gd")
const Moves = preload("res://downburst_gate/downburst_moves.gd")
const Tuning = preload("res://downburst_gate/downburst_tuning.gd")
const Brace = preload("res://downburst_gate/downburst_brace.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const MUSIC := "res://sera_boss_cyber/sera_downburst_160.ogg"
const ENTRY_Z := -12.5
const STEP_TICK_MAX := 0.5
## 強い着地の縦揺れ(RULES_EFFECTS_ja.md の値)
const JOLT_SCREEN := 0.036
const JOLT_BOUNCES := 7.5
const JOLT_DECAY := 9.0
## 自機の足元を置いてよい、いちばん下の高さ(画面の割合)
const PLAYER_FLOOR := 0.70
## 画面に収める範囲。起こした腕の先は、画面の端へ出てよい
const FRAME := [Vector3(4.6, 0.0, 1.2), Vector3(4.6, 5.6, 0.0), Vector3(2.0, 8.4, 0.0)]
var _actor := Actor.new()
var _parts := Parts.new()
var _moves := Moves.new()
var _brace := Brace.new()
var _scuff := 0.0
var _shared_ready := false
var _live := false
var _finished := false
var _pending: Array[Dictionary] = []
var _caption: Label
var _integrity: Label
var _last_text := ["?", "?"]
var _jolt := 0.0
var _climb := 0.0
var _crown_was := 8.0
var _lift := 0.0                 # 画面を下げている量(m)
var _jolt_t := 0.0
var _corners := PackedVector3Array()
var _crown := Vector3(0.0, 8.0, 0.0)      # 腕を起こすと上がる。ゆっくり追い、画面から切れないようにする
# 技デバッグ
var _debug_toggle: Button
var show_dev := Edition.dev():       # 技の名前と技デバッグ。見せる動画では消す
	set(on):
		show_dev = on
		if _debug_toggle != null: _debug_toggle.visible = on
var _debug_panel: GridContainer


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
		_parts.free()
		push_error("DOWNBURST: unable to load the encounter model")
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		set_process_unhandled_key_input(false)
		_request_return_to_nexus.call_deferred()
		return
	_shared_ready = true
	BittaranTuning.begin(false)
	Tuning.begin()
	_prepare_boss_tuning("ダウンバースト", Tuning)
	set_meta(&"sera_tiled_ink", true)      # 輪郭線を、機体の近くの升目だけで塗る(sera_combat_ink.gd)
	_shield_rules()
	super._ready()
	_brace.attach(rig)
	if angle_debug_button != null:
		angle_debug_button.hide()
	_make_labels()
	_refresh_labels()
	preload("res://works_gate/works_warmup.gd").run(camera, _moves.fire.pools())
	if get_tree().root.get_node_or_null("NexusMissionTransition") == null:
		begin_mission_battle.call_deferred()


func _exit_tree() -> void:
	if _shared_ready:
		_moves.fire.se.clear()
		_moves.stop()
		super._exit_tree()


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


func _dodge_first() -> bool:
	return _live and _moves.menacing()


func _start_attack() -> bool:
	return false if _moves.arriving() else super._start_attack()


func _build_target() -> void:
	target_hp = _target_health_cap()
	var scaffold := TARGET_SCAFFOLD.create_anchor(self, Vector3(0, TARGET_BASE_HEIGHT, ENTRY_Z), 2.0 * Vector3(Moves.BODY[1]), TARGET_COLLISION_LAYER)
	target = scaffold.target
	target_mesh = scaffold.marker
	target_mesh.hide()
	target_material = target_mesh.material_override as StandardMaterial3D
	target_collider = scaffold.collider
	target_floor_mark = TARGET_SCAFFOLD.add_floor_mark(self, target)
	if target_floor_mark != null:
		target_floor_mark.scale = Vector3(4.4, 1.0, 2.4)
	target.add_child(_actor)
	_parts.name = "DownburstParts"
	target_parts = _parts
	target.add_child(_parts)
	_actor.dress()
	var ink := OUTLINE_SCRIPT.new()
	ink.name = "ViewEdges"
	_actor.model.add_child(ink)
	for p: Vector3 in FRAME:
		for s: float in [-1.0, 1.0]:
			_corners.append(Vector3(p.x * s, p.y - TARGET_BASE_HEIGHT, p.z))
	_moves.setup(self, target, _actor)

	if battle_stage != null and battle_stage.demo_light != null:
		_moves.fire.bounce = battle_stage.demo_light
		battle_stage.demo_light.bind_armor(_actor.look.paint)
	_parts.bind(_actor, _moves)
	_moves.lie_in_wait()
	_sample()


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
	var music := AudioStreamPlayer.new()
	music.name = "DownburstMusic"
	music.stream = track
	music.volume_db = -8.0
	music.finished.connect(music.play.bind(0.0))
	add_child(music)
	music.play()


# --- 表示 -------------------------------------------------------------------

func _make_labels() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DownburstStatus"
	layer.layer = 30
	add_child(layer)
	_caption = _label(layer, 186.0, 20, Color("#f0f8ff"))
	_integrity = _label(layer, 216.0, 17, Color("#f0c98a"))
	_make_debug(layer)


func _label(layer: CanvasLayer, top: float, size_px: int, tint: Color) -> Label:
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
		action = "送風機破壊"
	elif stagger_remaining > 0.0:
		action = "よろけ"
	var top := "ダウンバースト" + ("  HARD" if Tuning.level == "hard" else "") + ("   /   " + action if show_dev and not action.is_empty() else "")
	var low := "FAN     " + _parts.status_line()
	if top != _last_text[0]:
		_last_text[0] = top
		_caption.text = top
	if low != _last_text[1]:
		_last_text[1] = low
		_integrity.text = low


# --- 毎コマ -----------------------------------------------------------------

func _sample() -> void:
	_parts.sync_volume(_moves.ground())
	if target_floor_mark != null:
		target_floor_mark.position = Vector3(target.position.x, -0.026, target.position.z)
		target_floor_mark.rotation.y = target.rotation.y
	# 跳んでいる間と滑走の間は、機体の下を通り抜けられる。重なったまま降りた時は、外へ押し出してから元へ戻す
	if not _moves.solid or passing_through():
		target_collider.collision_layer = 0
	elif target_collider.collision_layer == 0 and _moves.room(player.global_position) > PLAYER_COLLISION_RADIUS + 0.02:
		target_collider.collision_layer = TARGET_COLLISION_LAYER


func passing_through() -> bool:
	return damage_reaction_active and incoming_blow


func _advance_target_motion(delta: float) -> void:
	_pending.clear()
	if not _live or _returning_to_nexus or hit_stop_remaining > 0.0:
		return
	_crown = _crown.lerp(_moves.crown(), 1.0 - exp(-delta * 5.0))
	_moves.health = float(target_hp) / maxf(1.0, Tuning.boss_hp)
	_moves.advance(delta, player.global_position, stagger_remaining > 0.0 or part_break_remaining > 0.0)
	_pending.append_array(_moves.fire.hits)
	_update_counter(_moves.attack_serial, _moves.phase == "attack" and _moves.slack > 0.0)
	_moves.fire.hits.clear()
	_blow_player(delta)


## 風が自機を押す。踏み出している間、振っている間、盾を構えている間は踏ん張りが利く
func _blow_player(delta: float) -> void:
	_brace.wind = Vector3.ZERO
	if player_hp <= 0.0 or damage_reaction_active:
		return
	var wind := _moves.wind_at(player.global_position)
	if wind.length_squared() < 0.0025:
		return
	var grip := 0.3 if step_active else (0.45 if guard_active else (0.6 if combat_state != CombatState.IDLE else 1.0))
	_move_player_swept(wind * grip * delta, true)
	_brace.wind = wind
	_brace.free = combat_state == CombatState.IDLE and not (step_active or jump_active or landing_active)
	_brace.hold = 1.0 if direction_input.length_squared() < 0.0001 or guard_active else 0.0
	_scuff -= delta
	if _scuff <= 0.0 and _brace.skid.is_finite():
		_scuff = 0.07
		_moves.fire.dust.drift(Vector3(_brace.skid.x, 0.06, _brace.skid.z), wind.normalized() * 1.6, 0.16, 0.34)


func _finalize_target_pose(delta: float) -> void:
	target.position.y = TARGET_BASE_HEIGHT
	target_collider.position.y = 0.0
	_sample()
	_push_out(delta)
	_refresh_labels()


## 流れて来た機体が自機に重なったら、外へ静かに押し出す
func _push_out(delta: float) -> void:
	if not _moves.solid or damage_reaction_active and damage_blow in [Blowback.BLOW, Blowback.FALL]:
		return
	var push := _moves.shove(player.global_position, PLAYER_COLLISION_RADIUS)
	if push.length_squared() > 0.0001:
		player.global_position += push.limit_length(5.0 * delta)


func _update_enemy_fire_eligibility() -> void:
	# ガードの状態が決まった後に、このコマの当たりを共通の被弾処理へ渡す。
	for hit in _pending:
		if _live and not _returning_to_nexus and target_hp > 0 and player_hp > 0.0:
			if training_ko_remaining <= 0.0 and not _knockdown_safe():
				var guarded := guard_active and guard_break_remaining <= 0.0
				_moves.fire.se.one("contact", -16.0 if guarded else -13.0, 1.26 if guarded else (0.86 if hit.blow else 1.0))
			incoming_blow = hit.blow
			last_blow_tag = hit.tag
			# 吹き飛ぶ重い一撃は、盾で受けると大きく削られる
			BittaranTuning.guard_cost = Tuning.guard_cost * (Tuning.guard_heavy if hit.blow else 1.0)
			_on_enemy_projectile_hit(player.global_position, hit.direction, false, 2, bool(hit.light) and damage_reaction_active,
				float(hit.damage) * Tuning.power * (Tuning.chase_power if _moves.chase.live and hit.tag == _moves.clip else 1.0) / float(ENEMY_ATTACK_HP_DAMAGE[2]))
			incoming_blow = false
			_shield_rules()
	_pending.clear()

## 盾の決まり。割れた盾は少し戻るまで構えられず、構えている間は戻らない
func _shield_rules() -> void:
	BittaranTuning.guard_cost = Tuning.guard_cost
	BittaranTuning.guard_back = Tuning.guard_back
	BittaranTuning.guard_regen = Tuning.guard_regen


func _on_shield_shattered() -> void:
	if Tuning.chase:
		_moves.crack(Blowback.seconds(Blowback.KNOCK))

## 剥がす技は、張り付き直すまでに一呼吸いる所まで飛ばす
const FLING := {"前面噴射": 1.6, "跳び落ち": 1.4, "腕の尾": 1.4, "嵐の目": 1.5}


func _damage_knockback_distance() -> float:
	return super._damage_knockback_distance() * (float(FLING.get(last_blow_tag, 1.0)) if damage_blow == Blowback.BLOW else 1.0)


## 最後に受けた技の名前(試行の集計)
var last_blow_tag := ""


## 閉じた装甲をどれだけ抜けるか。大剣は重さで、長槍は一点の突きで抜く。振りが遅く、隙に1回しか入らない分を釣り合わせる
func _pierce() -> float:
	var held := str(rig.call("get_equipment_selection", "weapon_r"))
	if held in HandRules.GREATBLADES:
		return Tuning.PIERCE_BLADE
	return Tuning.PIERCE_LANCE if held in HandRules.LANCES else 0.0


func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float, weak_stagger: float, extension: float) -> Dictionary:
	var before := stagger_remaining
	var rate := _moves.open_rate(player.global_position, _pierce())
	var result := super._apply_target_part_damage(kind, roundi(raw_attack * rate), raw_break * rate, weak_stagger, extension)
	if int(result.get("applied_damage", 0)) > 0 and not bool(result.get("broken", false)):
		_moves.fire.se.cue("armor", -15.0, 1.17 if float(result.part_damage) > 0.0 else 0.89)
	if bool(result.get("broken", false)):
		target_hp = maxi(0, target_hp - roundi(Tuning.nacelle_burst))
		_refresh_hp_bar()
	if target_hp <= 0:
		_finish_sortie("ダウンバースト   /   撃破", true)
	elif bool(result.get("broken", false)) or (stagger_remaining > 0.0 and before <= 0.0):
		_pending.clear()
		_light_counter(false)
		_moves.interrupt(_parts.is_intact(Parts.LEFT), _parts.is_intact(Parts.RIGHT))
	return result


func _tick_target_respawn(_delta: float) -> void:
	# 1回の出撃で戦うのは1体だけ。
	if target_hp <= 0:
		_finish_sortie("ダウンバースト   /   撃破", true)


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
	for area: Control in [_debug_toggle, _debug_panel]:
		if area != null:
			area.hide()
	if defeated:
		_moves.fall()
		# 自機は振り終えて立ちへ戻る。照準の輪は、残骸の上に残さない
		gesture_active = false
		direction_input = Vector2.ZERO
		_cancel_attack()
	else:
		_moves.stand_down()
	_pending.clear()
	_caption.text = message
	set_process_input(false)
	set_process_unhandled_key_input(false)
	await get_tree().create_timer(_moves.fall_time() + 0.8 if defeated else 2.6, false).timeout
	if is_inside_tree() and not _returning_to_nexus:
		_request_return_to_nexus()


func _physics_process(delta: float) -> void:
	if _finished:
		# 決着の後は共通の戦闘を進めず、機体の最後の動きだけを同じ物理コマで進める
		if not _returning_to_nexus:
			if target_hp <= 0:
				super._physics_process(delta)
			_moves.advance(delta, player.global_position, false)
			_moves.fire.hits.clear()
			_sample()
		return
	super._physics_process(delta)


func _process(delta: float) -> void:
	super._process(delta)
	if _shared_ready:
		if _returning_to_nexus and _moves.fire.se.active:
			_moves.fire.se.clear()
		_moves.draw(delta)
		_shake(delta)
		if _finished and target_hp <= 0 and touch_ui != null:
			touch_ui.call("set_target_marker_projection", Vector2.ZERO, false)


## 強い着地で、画面が一度沈んで上下に弾む。自機から離れた着地ほど弱い
func _shake(delta: float) -> void:
	for j: Array in _moves.jolts + _moves.fire.jolts:
		var away := Vector2(player.global_position.x - j[0].x, player.global_position.z - j[0].z).length()
		var depth := JOLT_SCREEN * float(j[1]) * lerpf(1.0, 0.5, smoothstep(2.0, 12.0, away))
		if depth > _jolt * exp(-JOLT_DECAY * _jolt_t):
			_jolt = depth
			_jolt_t = 0.0
	_moves.jolts.clear()
	_moves.fire.jolts.clear()
	if camera == null:
		return
	_lift_view(delta)
	var bounce := 0.0
	if _jolt > 0.0:
		var fading := _jolt * exp(-JOLT_DECAY * _jolt_t)
		bounce = _screen_tall(player.global_position) * fading * cos(TAU * JOLT_BOUNCES * _jolt_t)
		_jolt_t += delta
		if fading <= 0.0004:
			_jolt = 0.0
	camera.v_offset = _lift + bounce


## その場所の深さで、画面の縦が何mにあたるか
func _screen_tall(at: Vector3) -> float:
	return 2.0 * camera.global_position.distance_to(at) * tan(deg_to_rad(camera.fov) * 0.5)


## 起こした送風機がボス名と体力の表示に重ならないように、画面全体を少し下げる。
## 距離は変えないので、機体は小さくならない。自機は、指を置く所(画面の下)まで下げない
func _lift_view(delta: float) -> void:
	var tall := get_viewport().get_visible_rect().size.y
	var goal := 0.0
	if tall > 1.0 and (_live or _moves.phase == "fall"):      # 倒れる間も、上がった送風機を画面に入れる
		# 急に上がる時は、少し先の高さへ先に動く
		var rise := _moves.crown()
		_climb = lerpf(_climb, clampf((rise.y - _crown_was) / maxf(delta, 0.001), -2.0, 9.0), 1.0 - exp(-delta * 20.0))
		_crown_was = rise.y
		var top := target.global_transform * (rise + Vector3.UP * maxf(0.0, _climb) * 0.28 + Vector3(0.0, 2.1 - TARGET_BASE_HEIGHT, 0.0))
		if not camera.is_position_behind(top) and not camera.is_position_behind(player.global_position):
			var now := camera.v_offset
			var over := (_integrity.get_global_rect().end.y - camera.unproject_position(top).y) / tall * _screen_tall(top)
			var room := (PLAYER_FLOOR * tall - camera.unproject_position(player.global_position).y) / tall * _screen_tall(player.global_position)
			goal = maxf(0.0, now + minf(over, room))
	_lift = lerpf(_lift, goal, 1.0 - exp(-delta * (9.0 if goal > _lift else 3.0)))


# --- 斬れる所とカメラ -----------------------------------------------------------

func _target_hit_aabb() -> AABB:
	return _parts.box_near(player.global_position)


func _distance_to_cube_surface(pos: Vector3) -> float:
	return _parts.distance_to(pos)


func _visible_hit_surface(hit: Vector3) -> Vector3:
	var box := _target_hit_aabb()
	return hit.clamp(box.position, box.end)


func _move_player_swept(motion: Vector3, slide_on_wall: bool) -> void:
	# 大きな体の角を抜けた瞬間に、遅れを一気に取り戻して跳んで見えないようにする
	super._move_player_swept(motion.limit_length(STEP_TICK_MAX) if step_active else motion, slide_on_wall)


func _acquire_stable_camera_part(delta: float, current_broken: bool) -> void:
	if player == null or target == null or target_parts == null:
		return
	if not auto_lock_enabled:
		locked_target_part_id = ""
		return
	locked_target_part_id = LOCK_MANAGEMENT.flank(_moves.ground(), player.global_position, _parts, "fan")
	auto_lock_initialized = true
	auto_lock_pending_part = ""
	auto_lock_pending_elapsed = 0.0

func _switch_lock_screen_direction(direction: int) -> void:
	if direction == 0 or auto_lock_enabled or camera == null or not _live:
		return
	if _combo_lock_retention_active() or training_ko_remaining > 0.0:
		return
	var order: Array[String] = [""]
	var screen_x := {"": camera.unproject_position(_parts.get_part_aim_world("")).x}
	for id: String in Parts.FANS:
		var aim := _parts.get_part_aim_world(id)
		if not _parts.is_intact(id) or camera.is_position_behind(aim):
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
	return camera_target_render_position + _parts.get_part_local_aim(locked_target_part_id)


func _adaptive_camera_yaw(player_bearing: float, delta: float) -> float:
	return rotate_toward(camera_yaw, super._adaptive_camera_yaw(player_bearing, delta), deg_to_rad(115.0) * delta)


func _stable_shoulder_camera_yaw(player_bearing: float, delta: float) -> float:
	return _adaptive_camera_yaw(player_bearing, delta)


func _minimum_boost_camera_radius() -> float:
	var safe := super._minimum_boost_camera_radius()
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
	var focus := Vector3(camera_focus_follow_xz.x, TARGET_BASE_HEIGHT - CAMERA_FOCUS_DROP, camera_focus_follow_xz.y)
	var turn := Basis(Vector3.UP, target.rotation.y)
	var reach := _corners.duplicate()
	for s: float in [-1.5, 1.5]:
		reach.append(_crown + Vector3(s, -TARGET_BASE_HEIGHT, 0.0))
	for offset in reach:
		safe = maxf(safe, _camera_radius_for_safe_point(camera_target_render_position + turn * offset, focus,
			camera.global_basis.x.normalized(), camera.global_basis.y.normalized(), radial / scale_factor,
			scale_factor, tan_h, tan_v, 0.02, 0.17, TARGET_FRAME_BOTTOM))
	return safe


## 寄せるカメラが画面に収める点。機体の角と、起こした巨大送風機の上の縁
func _zoom_points() -> PackedVector3Array:
	var points := PackedVector3Array()
	var turn := Basis(Vector3.UP, target.rotation.y)
	for offset: Vector3 in _corners:
		points.append(camera_target_render_position + turn * offset)
	for s: float in [-1.5, 1.5]:
		points.append(camera_target_render_position + turn * (_crown + Vector3(s, -TARGET_BASE_HEIGHT, 0.0)))
	return points


## 離れるほど寄せるカメラ(共通の処理が読む値)。
## 幅10mの機体なので、近い時は寄せず、寄せる上限も小さい。突っ込む技、跳ぶ技、昇る技、登場と撃破の間は寄せない
func _camera_zoom() -> Dictionary:
	var steady: bool = _moves.phase in ["idle", "attack", "hurt"] and not _moves.id in [5, 9, 11]
	return {"near": 7.0, "far": 14.0, "most": 1.35, "room": 1.0 if steady else 0.0, "calm": 24.0, "lift": 1.0, "side": 0.03, "top": 0.19}


# --- 技デバッグ ----------------------------------------------------------------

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


func _make_debug(layer: CanvasLayer) -> void:
	_debug_toggle = _debug_button("DownburstDebugToggle", "技デバッグ", 18, _toggle_debug)
	layer.add_child(_debug_toggle)
	_pin_debug(_debug_toggle, -146, 239, -14, 285)
	_debug_toggle.visible = show_dev


func _toggle_debug() -> void:
	if not _live or _finished:
		return
	if _debug_panel == null:
		_debug_panel = GridContainer.new()
		_debug_panel.columns = 2
		_debug_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		_debug_toggle.get_parent().add_child(_debug_panel)
		_pin_debug(_debug_panel, -470, 291, -14, 291)
		_debug_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_add_debug_row(_debug_button("Auto", "自動で攻撃", 17, func() -> void:
			_moves.set_automatic(true)
			_toggle_debug()))
		for n in range(1, Moves.COUNT + 1):
			_add_debug_row(_debug_button("Move%02d" % n, "%02d  %s" % [n, Moves.name_of(n)], 17, func() -> void:
				_moves.select_attack(n)
				_toggle_debug()))
	else:
		_debug_panel.visible = not _debug_panel.visible


func _add_debug_row(b: Button) -> void:
	b.custom_minimum_size = Vector2(226, 45)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_debug_panel.add_child(b)


func _pointer_on_step_hud(pos: Vector2) -> bool:
	for area: Control in [_debug_toggle, _debug_panel]:
		if area != null and area.is_visible_in_tree() and area.get_global_rect().has_point(pos):
			return true
	return super._pointer_on_step_hud(pos)


func _counter_candidates() -> Array:
	match _moves.id:
		5: return Parts.FANS
		6: return _moves.stamping_fans
		1, 2, 10, 11: return [""] if _moves.hub_near(player.global_position) else []
	return []
