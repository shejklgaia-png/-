extends "res://scripts/main.gd"
## ドレッドノートの出撃先。操作、武器、ガード、ENは共通の戦闘がそのまま受け持つ。
## 機体の時計と技は renso_moves.gd、斬れる所は renso_parts.gd。
const Actor = preload("res://renso_gate/renso_actor.gd")
const Parts = preload("res://renso_gate/renso_parts.gd")
const Moves = preload("res://renso_gate/renso_moves.gd")
const Tuning = preload("res://renso_gate/renso_tuning.gd")
const Stage = preload("res://renso_gate/renso_stage.gd")
const BattleMusic = preload("res://renso_gate/renso_music.gd")
const ENTRY_Z := -12.5
const STEP_TICK_MAX := 0.5
## 強い着地の縦揺れ(RULES_EFFECTS_ja.md の値)
const JOLT_SCREEN := 0.036
const JOLT_BOUNCES := 7.5
const JOLT_DECAY := 9.0
## 画面に収める範囲。砲を上げた先と、飛んでいる子機は、画面の端へ出てよい
const FRAME := [Vector3(2.7, 0.0, 2.6), Vector3(2.7, 0.0, -3.4), Vector3(2.6, 7.6, 1.2), Vector3(2.6, 7.8, -3.0)]
const POST := {"L": 0.62, "R": 0.62, "l": 0.42, "r": 0.42}
var _actor := Actor.new()
var _parts := Parts.new()
var _moves := Moves.new()
var _renso_music: BattleMusic
var _shared_ready := false
var _live := false
var _finished := false
var _pending: Array[Dictionary] = []
var _caption: Label
var _integrity: Label
var _last_text := ["?", "?"]
var _jolt := 0.0
var _jolt_t := 0.0
var _frozen := 0.0
var _still := 0.0                 # 決着の間の、一瞬の止め(秒)
var _end_from := {}               # 撃破の時のカメラ。始めの置き場所と、回り込む先
var _end_t := 0.0
var _posts := {}
var _corners := PackedVector3Array()
var _drawn := false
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
		push_error("RENSO: unable to load the encounter model")
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		set_process_unhandled_key_input(false)
		_request_return_to_nexus.call_deferred()
		return
	_renso_music = BattleMusic.new()
	_renso_music.prepare()
	add_child(_renso_music)
	_shared_ready = true
	BittaranTuning.begin(false)
	Tuning.begin()
	_prepare_boss_tuning("ドレッドノート", Tuning)
	set_meta(&"sera_tiled_ink", true)      # 輪郭線を、機体の近くの升目だけで塗る(sera_combat_ink.gd)
	_shield_rules()
	super._ready()
	if angle_debug_button != null:
		angle_debug_button.hide()
	_make_labels()
	_refresh_labels()
	preload("res://works_gate/works_warmup.gd").run(camera, _moves.fire.pools())
	if get_tree().root.get_node_or_null("NexusMissionTransition") == null:
		begin_mission_battle.call_deferred()


func _exit_tree() -> void:
	if _shared_ready:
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
	var scaffold := TARGET_SCAFFOLD.create_anchor(self, Vector3(0, TARGET_BASE_HEIGHT, ENTRY_Z), 2.0 * Parts.HALF, TARGET_COLLISION_LAYER)
	target = scaffold.target
	target_mesh = scaffold.marker
	target_mesh.hide()
	target_material = target_mesh.material_override as StandardMaterial3D
	target_collider = scaffold.collider
	(target_collider.get_child(0) as Node3D).position.z = Parts.MIDDLE
	target_floor_mark = TARGET_SCAFFOLD.add_floor_mark(self, target)
	if target_floor_mark != null:
		target_floor_mark.scale = Vector3(2.5, 1.0, 2.8)
	target.add_child(_actor)
	_parts.name = "RensoParts"
	target_parts = _parts
	target.add_child(_parts)
	_actor.dress()
	_parts.bind(_actor)
	var ink := OUTLINE_SCRIPT.new()
	ink.name = "ViewEdges"
	_actor.model.add_child(ink)
	for k: String in POST:
		_posts[k] = _add_post(k)
	for p: Vector3 in FRAME:
		for s: float in [-1.0, 1.0]:
			_corners.append(Vector3(p.x * s, p.y - TARGET_BASE_HEIGHT, p.z))
	_moves.setup(self, target, _actor)

	if battle_stage != null and battle_stage.demo_light != null:
		_moves.fire.bounce = battle_stage.demo_light
		battle_stage.demo_light.bind_armor(_actor.look.armor_material())
	_moves.lie_in_wait()
	_sample()


## 前脚と鋤の柱。足が床の近くにある間だけ、自機を止める
## 旧防衛線の床に、砲座の跡を描き足した背景
func _make_battle_stage() -> Node3D:
	return Stage.build_for(self)


func _add_post(k: String) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = "Post_" + k + ("_front" if k in ["L", "R"] else "_rear")
	body.sync_to_physics = false
	body.collision_layer = 0
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = POST[k]
	tube.height = 4.0
	shape.shape = tube
	body.add_child(shape)
	add_child(body)
	return body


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
	if _renso_music.stream != null:
		_renso_music.play()


func _update_part_music() -> void:
	var count := 0
	var lost_front := false
	for id: String in Parts.ALL:
		if not _parts.is_intact(id):
			count += 1
			if id in Parts.LEGS:
				lost_front = true
	_renso_music.parts_changed(count, lost_front)


# --- 表示 -------------------------------------------------------------------

func _make_labels() -> void:
	var layer := CanvasLayer.new()
	layer.name = "RensoStatus"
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
		action = "部位破壊"
	elif stagger_remaining > 0.0:
		action = "よろけ"
	var top := "ドレッドノート" + ("  HARD" if Tuning.level == "hard" else "") + ("   /   " + action if show_dev and not action.is_empty() else "")
	var low := _parts.status_line()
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
	for k: String in _posts:
		var at: Vector3 = _actor.feet[k].at
		var post: AnimatableBody3D = _posts[k]
		post.global_position = Vector3(at.x, 1.0, at.z)
		var low := at.y < (Actor.HINGE + 0.35 if Actor.is_spade(k) else 0.75)
		var off := Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length()
		if not low or passing_through():
			post.collision_layer = 0
		elif post.collision_layer == 0 and off > float(POST[k]) + PLAYER_COLLISION_RADIUS + 0.02:
			post.collision_layer = TARGET_COLLISION_LAYER


func passing_through() -> bool:
	return damage_reaction_active and incoming_blow


func _advance_target_motion(delta: float) -> void:
	_pending.clear()
	if not _live or _returning_to_nexus or hit_stop_remaining > 0.0:
		return
	_moves.health = float(target_hp) / maxf(1.0, Tuning.boss_hp)
	_moves.advance(delta, player.global_position, stagger_remaining > 0.0 or part_break_remaining > 0.0)
	_pending.append_array(_moves.fire.hits)
	_update_counter(_moves.attack_serial, _moves.phase == "attack" and _moves.slack > 0.0)
	_moves.fire.hits.clear()


func _finalize_target_pose(delta: float) -> void:
	target.position.y = TARGET_BASE_HEIGHT
	target_collider.position.y = 0.0
	_sample()
	_push_out(delta)
	_refresh_labels()


## 歩いて来た脚や胴が自機に重なったら、外へ静かに押し出す
func _push_out(delta: float) -> void:
	if damage_reaction_active and damage_blow in [Blowback.BLOW, Blowback.FALL]:
		return
	var at := player.global_position
	var push := Vector3.ZERO
	for k: String in _posts:
		if (_posts[k] as AnimatableBody3D).collision_layer == 0 and (_actor.feet[k].at as Vector3).y > 1.6:
			continue
		var off := Vector3(at.x - _actor.feet[k].at.x, 0.0, at.z - _actor.feet[k].at.z)
		var room := float(POST[k]) + PLAYER_COLLISION_RADIUS - off.length()
		if room > 0.01:
			push += (off.normalized() if off.length() > 0.01 else Vector3.BACK) * room
	var g := _moves.ground()
	var p := g.affine_inverse() * at - Vector3(0, 0, Parts.MIDDLE)
	var in_x := Parts.HALF.x + PLAYER_COLLISION_RADIUS - absf(p.x)
	var in_z := Parts.HALF.z + PLAYER_COLLISION_RADIUS - absf(p.z)
	if in_x > 0.01 and in_z > 0.01:
		push += g.basis * (Vector3(signf(p.x) * in_x, 0, 0) if in_x < in_z else Vector3(0, 0, signf(p.z) * in_z))
	if push.length_squared() > 0.0001:
		player.global_position += push.limit_length(5.0 * delta)


func _update_enemy_fire_eligibility() -> void:
	# ガードの状態が決まった後に、このコマの当たりを共通の被弾処理へ渡す。
	for hit in _pending:
		if _live and not _returning_to_nexus and target_hp > 0 and player_hp > 0.0:
			incoming_blow = hit.blow
			last_blow_tag = hit.tag
			_last_way = hit.direction
			# 砲と鋤の重い一撃は、盾で受けると大きく削られる
			BittaranTuning.guard_cost = Tuning.guard_cost * (Tuning.guard_heavy if hit.blow else 1.0)
			var hp_before := player_hp
			var shield_before := shield
			_on_enemy_projectile_hit(player.global_position, hit.direction, false, 2, bool(hit.light) and damage_reaction_active,
				float(hit.damage) * Tuning.power * (Tuning.chase_power if _moves.chase.live and hit.tag == _moves.clip else 1.0) / float(ENEMY_ATTACK_HP_DAMAGE[2]))
			if (player_hp < hp_before or shield < shield_before) and (hit.tag in RAMS or hit.tag in ["鋤払い", "後ろ足の払い"]):
				_moves.fire.sound("strike", 2.0 if hit.tag in RAMS else -2.0, 0.83 if hit.tag in RAMS else 1.14)
			if hit.tag in RAMS and damage_reaction_active and damage_blow == Blowback.BLOW:
				_moves.blown(_damage_knockback_seconds())
			incoming_blow = false
			_shield_rules()
	_pending.clear()

## 盾の決まり。割れた盾は少し戻るまで構えられず、構えている間は戻らない
func _shield_rules() -> void:
	BittaranTuning.guard_cost = Tuning.guard_cost
	BittaranTuning.guard_back = Tuning.guard_back
	BittaranTuning.guard_regen = Tuning.guard_regen


func _on_shield_shattered() -> void:
	_moves.fire.sound("crack", -2.0)
	if Tuning.chase:
		_moves.crack(Blowback.seconds(Blowback.KNOCK))

const RAMS := ["体当たり", "振り向き体当たり"]
## 体当たりだけは、砲の間合いまで大きく飛ばす
func _damage_knockback_distance() -> float:
	return super._damage_knockback_distance() * (2.6 if last_blow_tag in RAMS and damage_blow == Blowback.BLOW else 1.0)


## 最後に受けた技の名前(試行の集計)
var last_blow_tag := ""
var _last_way := Vector3.BACK      # 最後に受けた攻撃の向き


func _apply_target_part_damage(kind: String, raw_attack: int, raw_break: float, weak_stagger: float, extension: float) -> Dictionary:
	var before := stagger_remaining
	var rate := _moves.open_rate(player.global_position)
	var split := raw_break * rate
	if _moves._stuck != "" and locked_target_part_id == Parts.id_of(_moves._stuck):
		split *= 2.0
	var struck := locked_target_part_id
	if struck in Parts.LEGS and _moves._limping() == 1:
		split *= 0.55                     # 片脚になると、残った前脚を引いてかばう。続けて2本は壊しにくい
	var result := super._apply_target_part_damage(kind, roundi(raw_attack * rate), split, weak_stagger, extension)
	if int(result.get("body_damage", 0)) > 0 and target_hp > 0 and not bool(result.get("broken", false)):
		_moves.fire.sound("strike", -4.0, 0.86 if struck.is_empty() else 1.13)
	if struck in Parts.LEGS:
		_moves.wear(Parts._side(struck), _parts.get_part_integrity(struck) / Tuning.leg_hp)
	if bool(result.get("broken", false)):
		target_hp = maxi(0, target_hp - roundi(Tuning.leg_burst if locked_target_part_id in Parts.LEGS else Tuning.spade_burst))
		_refresh_hp_bar()
	if target_hp <= 0:
		_finish_sortie("ドレッドノート   /   撃破", true)
	elif bool(result.get("broken", false)) or (stagger_remaining > 0.0 and before <= 0.0):
		if bool(result.get("broken", false)) and _live and not _returning_to_nexus:
			_update_part_music()
		_pending.clear()
		_light_counter(false)
		_moves.interrupt(_parts.is_intact(Parts.LEFT), _parts.is_intact(Parts.RIGHT), _parts.is_intact("leg_l"), _parts.is_intact("leg_r"))
	return result


func _tick_target_respawn(_delta: float) -> void:
	# 1回の出撃で戦うのは1体だけ。
	if target_hp <= 0:
		_finish_sortie("ドレッドノート   /   撃破", true)


func _begin_training_ko() -> void:
	if not _finished:
		super._begin_training_ko()
		_finish_sortie("作戦終了")
		_drop_player()


## 体力が尽きた自機。立ったまま固まらせず、受けた攻撃の方向へ飛ばされ、うつ伏せに倒れたまま起きない
const DOWN_HOLD := 36.0 / 60.0           # 吹っ飛びの動きの、床に伏せて起き始める前のコマ
func _drop_player() -> void:
	training_ko_remaining = 99.0          # 訓練用の復活はさせない。出撃は、この後そのまま終わる
	rig.call("set_training_ko", false)
	damage_reaction_active = false
	_begin_damage_reaction(_last_way, Blowback.BLOW)


func _advance_player_down(delta: float) -> void:
	rig.call("update_back_thruster_fx", false, Vector3.BACK, delta)      # 走っていた噴射は、すぐ消す
	if not damage_reaction_active or damage_blow != Blowback.BLOW:
		return
	var left := DOWN_HOLD - damage_knockback_elapsed
	if left > 0.0:
		_advance_damage_knockback(minf(delta, left))
	if float(rig.call("get_clip_time")) >= DOWN_HOLD:
		rig.call("set_combat_paused", true)


func _finish_sortie(message: String, defeated: bool = false) -> void:
	if _finished:
		return
	_finished = true
	_light_counter(false)
	_live = false
	_renso_music.finish(defeated)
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
	await get_tree().create_timer(_moves.fall_time() + 0.8 if defeated else 3.4, false).timeout
	if is_inside_tree() and not _returning_to_nexus:
		_request_return_to_nexus()


func _physics_process(delta: float) -> void:
	if _finished:
		# 決着の後は共通の戦闘を進めず、機体の最後の動きだけを同じ物理コマで進める
		if not _returning_to_nexus:
			if target_hp <= 0:
				super._physics_process(delta)
			else:
				_advance_player_down(delta)
			if _moves.halt > 0.0:                 # とどめと、胴の芯が爆ぜた瞬間は、敵だけでなく火花まで止まる
				_frozen = maxf(_frozen, _moves.halt)
				_still = _moves.halt
				_moves.halt = 0.0
			_still = maxf(0.0, _still - delta)
			if _still > 0.0:
				return
			_moves.advance(delta, player.global_position, false)
			_moves.fire.hits.clear()
			_sample()
		return
	super._physics_process(delta)
	if _moves != null and _moves.halt > 0.0:          # 前脚が壊れた瞬間。斬った手応えの止めより長く、全体を止める
		hit_stop_remaining = maxf(hit_stop_remaining, _moves.halt)
		_moves.halt = 0.0
		_frozen = hit_stop_remaining


func _process(delta: float) -> void:
	super._process(delta)
	if _shared_ready:
		if _returning_to_nexus and _moves.fire.se.active:
			_moves.fire.se.clear()
		_frozen = maxf(0.0, _frozen - delta)
		_moves.draw(delta * (0.22 if _frozen > 0.0 else 1.0))      # 止めている間は、閃光と火花も宙に止まりかける
		if _finished:
			_end_view(delta, target_hp > 0)
		_shake(delta)
		if _finished and touch_ui != null:
			touch_ui.call("set_target_marker_projection", Vector2.ZERO, false)


## 決着のカメラ。どこで斬り終えても、機体の正面の斜めへ低く回り込み、崩れ落ちる全身を収める
const END_TURN := 1.25                # 回り込む秒数
const END_SIDE := [22.0, 50.0]        # 正面からずらす角度。自機が後ろに居るほど、そちらへ大きくずらす
const END_FOCUS := 1.75               # 見る高さ
const END_LOW := 0.20                 # 見下ろす傾き(距離に対する高さ)
const LOST_SIDE := [12.0, 80.0]       # 敗北の時は、自機の側へもっと回り、低い所から敵を見上げる
const LOST_LOW := 0.02
const LOST_WAIT := 0.55               # 自機が床に伏せるまで待つ秒数
const END_WIDE := 5.4                 # 画面の横に収める、機体の中心からの幅
func _end_view(delta: float, lost: bool) -> void:
	if camera == null:
		return
	var g := _moves.ground()
	var centre := g.origin + Vector3.UP * END_FOCUS
	var off := camera.global_position - centre
	if _end_from.is_empty():
		var face := atan2(g.basis.z.x, g.basis.z.z)
		var now := atan2(off.x, off.z)
		var me := g.affine_inverse() * player.global_position
		var round_ := atan2(me.x, me.z)
		var wide := absf(rad_to_deg(round_))
		wide = clampf(wide - 14.0, LOST_SIDE[0], LOST_SIDE[1]) if lost else clampf(wide * 0.4, END_SIDE[0], END_SIDE[1])
		var side := deg_to_rad(wide) * (signf(round_) if round_ != 0.0 else 1.0)
		var room := 2.4 if lost else 1.3                                    # 伏せた自機は横に長い
		var aside := Vector2(me.x, me.z).length() * sin(round_ - side)      # 画面の横での、機体から自機までのずれ
		var size := get_viewport().get_visible_rect().size
		var half := atan(tan(deg_to_rad(camera.fov) * 0.5) * size.x / maxf(1.0, size.y))
		var nearer := Vector2(me.x, me.z).length() * cos(round_ - side) * tan(half) / END_WIDE
		aside *= clampf(1.0 / (1.0 - nearer), 1.0, 1.8)                     # 手前に居るほど、画面では外へ大きく映る
		var left := minf(-END_WIDE, aside - room)
		var right := maxf(END_WIDE, aside + room)
		_end_from = {"yaw": now, "turn": wrapf(face + side - now, -PI, PI), "far": Vector2(off.x, off.z).length(), "high": off.y,
			"look": camera.global_position - camera.global_basis.z * off.length(), "to": (right - left) * 0.5 / tan(half), "slide": Vector3(cos(face + side), 0.0, -sin(face + side)) * (left + right) * 0.5}
	_end_t += delta * (0.25 if _still > 0.0 else 1.0)
	var u := smoothstep(0.0, 1.0, (_end_t - (LOST_WAIT if lost else 0.0)) / END_TURN)
	if u <= 0.0:
		_end_from.clear()                 # 待つ間は、ふだんのカメラのまま
		return
	centre += (_end_from.slide as Vector3) * u      # 機体と自機の、両方の真ん中へ寄せる
	var yaw: float = float(_end_from.yaw) + float(_end_from.turn) * u
	var far := lerpf(_end_from.far, _end_from.to, u)
	var high := lerpf(_end_from.high, float(_end_from.to) * (LOST_LOW if lost else END_LOW), u)
	camera.global_position = centre + Vector3(sin(yaw) * far, high, cos(yaw) * far)
	camera.look_at((_end_from.look as Vector3).lerp(centre + Vector3.DOWN * float(_end_from.to) * (0.04 if lost else 0.10), u), Vector3.UP)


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
	if _jolt <= 0.0 or camera == null:
		return
	var fading := _jolt * exp(-JOLT_DECAY * _jolt_t)
	var tall := 2.0 * camera.global_position.distance_to(player.global_position) * tan(deg_to_rad(camera.fov) * 0.5)
	camera.v_offset = tall * fading * cos(TAU * JOLT_BOUNCES * _jolt_t)
	_jolt_t += delta
	if fading <= 0.0004:
		_jolt = 0.0
		camera.v_offset = 0.0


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
	var frame := _moves.ground()
	frame.origin += frame.basis.z * Parts.MIDDLE
	var angle := LOCK_MANAGEMENT.bearing(frame, player.global_position)
	var side := "_l" if angle > 0.0 else "_r"
	var id := ""
	if absf(angle) >= 24.0 and absf(angle) < 97.0:
		id = "leg" + side
	elif absf(angle) >= 97.0 and absf(angle) < 160.0:
		id = "spade" + side
	locked_target_part_id = id if _parts.is_intact(id) else ""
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
	for id: String in Parts.ALL:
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


func _zoom_points() -> PackedVector3Array:
	var points := PackedVector3Array()
	var turn := Basis(Vector3.UP, target.rotation.y)
	for offset in _corners:
		points.append(camera_target_render_position + turn * offset)
	return points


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
	for offset in _corners:
		safe = maxf(safe, _camera_radius_for_safe_point(camera_target_render_position + turn * offset, focus,
			camera.global_basis.x.normalized(), camera.global_basis.y.normalized(), radial / scale_factor,
			scale_factor, tan_h, tan_v, 0.02, 0.17, TARGET_FRAME_BOTTOM))
	return safe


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
	_debug_toggle = _debug_button("RensoDebugToggle", "技デバッグ", 18, _toggle_debug)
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
		1, 2, 3, 8, 9, 10: return Parts.ALL   # 砲撃を支えた前脚と後部の鋤
		5, 13: return _moves.striking_legs
		6, 7, 18: return ["spade_" + _moves._side.to_lower()]
		14, 16: return [""]
	return []
