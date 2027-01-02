extends "res://scripts/target_parts.gd"
## 斬れる所。胴は機体の向きと一緒に回る箱。前脚2本と後ろの鋤2本は、壊れる部位。
## 前脚と鋤は、自機が通り抜けない柱としても働く(renso_battle.gd)。
const Tuning = preload("res://renso_gate/renso_tuning.gd")
const LEFT := "spade_l"
const RIGHT := "spade_r"
const SPADES := [LEFT, RIGHT]
const LEGS := ["leg_l", "leg_r"]
const ALL := ["leg_l", "leg_r", LEFT, RIGHT]
const HALF := Vector3(2.3, 2.5, 2.9)
const MIDDLE := -0.45
const AIM := Vector3(0.0, 2.9, 0.5)
const PATCH := 1.0
const DEFENSE := 0.15
const SPADE_NEAR := 2.5          # ここまで近づくと、鋤を狙う
const LEG_NEAR := 2.0            # 前脚は、胴の正面に立つ人の狙いを取らないよう、すぐそばだけ
const BODY_KEYS := ["Turret", "Base", "Shield_L", "Shield_R"]
var look: Node
var _actor: Node3D
var _ground := Transform3D.IDENTITY
var _boxes := {}
var _left := 0.0
var _flashing := ""


func _ready() -> void:
	pass # 訓練用の的の部品は作らない。


func bind(actor: Node3D) -> void:
	_actor = actor
	look = actor.look
	for id: String in SPADES:
		parts[id] = {"node": actor.joints["Fore_L" if id == LEFT else "Fore_R"], "display": "SPADE L" if id == LEFT else "SPADE R",
			"integrity": Tuning.spade_hp, "max_integrity": Tuning.spade_hp, "broken": false}
	for id: String in LEGS:
		parts[id] = {"node": actor.joints["Knee_" + _side(id)], "display": "FORELEG " + _side(id),
			"integrity": Tuning.leg_hp, "max_integrity": Tuning.leg_hp, "broken": false}


static func _side(id: String) -> String:
	return "L" if id.ends_with("_l") else "R"


## 部位の名前。技の側の足の名前(L R 前脚、l r 鋤)から
static func id_of(k: String) -> String:
	return ("spade_" if k in ["l", "r"] else "leg_") + k.to_lower()


func sync_volume(ground: Transform3D) -> void:
	_ground = ground
	for id: String in SPADES:
		var side := "L" if id == LEFT else "R"
		# 肘から刃までの、手の届く高さ
		var elbow: Vector3 = _actor.part("Fore_" + side).origin
		var hinge: Vector3 = _actor.part("Blade_" + side).origin
		var low := minf(elbow.y, hinge.y)
		var mid := hinge.lerp(elbow, clampf((1.4 - hinge.y) / maxf(0.2, elbow.y - hinge.y), 0.0, 0.45))
		_boxes[id] = AABB(Vector3(mid.x - 0.62, maxf(0.0, low - 1.2), mid.z - 0.62), Vector3(1.24, 3.0, 1.24))
	for id: String in LEGS:
		# すね。膝から足首まで
		var knee: Vector3 = _actor.part("Knee_" + _side(id)).origin
		var ankle: Vector3 = _actor.part("Foot_" + _side(id)).origin
		var mid := knee.lerp(ankle, 0.45)
		_boxes[id] = AABB(Vector3(mid.x - 0.7, maxf(0.0, ankle.y - 0.34), mid.z - 0.7), Vector3(1.4, maxf(1.6, knee.y - ankle.y + 0.8), 1.4))


func distance_to(pos: Vector3) -> float:
	var p := _ground.affine_inverse() * pos
	return Vector2(maxf(0.0, absf(p.x) - HALF.x), maxf(0.0, absf(p.z - MIDDLE) - HALF.z)).length()


## 相手にいちばん近い体の面に接する、軸の揃った箱。共通の剣と拳の判定はこの形で調べる。
func box_near(pos: Vector3) -> AABB:
	var p := _ground.affine_inverse() * pos - Vector3(0, 0, MIDDLE)
	var edge := Vector3(clampf(p.x, -HALF.x, HALF.x), 0.0, clampf(p.z, -HALF.z, HALF.z))
	var out := Vector3(p.x - edge.x, 0.0, p.z - edge.z)
	if out.length_squared() < 0.0001:
		if HALF.x - absf(p.x) < HALF.z - absf(p.z):
			out = Vector3(1.0 if p.x >= 0.0 else -1.0, 0.0, 0.0)
			edge.x = HALF.x * out.x
		else:
			out = Vector3(0.0, 0.0, 1.0 if p.z >= 0.0 else -1.0)
			edge.z = HALF.z * out.z
	out = _ground.basis * out.normalized()
	var center := _ground * (edge + Vector3(0, 0, MIDDLE)) - out * (absf(out.x) + absf(out.z)) * PATCH
	return AABB(center - Vector3(PATCH, 0.0, PATCH), Vector3(2.0 * PATCH, 2.0 * HALF.y, 2.0 * PATCH))


func get_part_center(id: String) -> Vector3:
	return (_boxes[id] as AABB).get_center() if _boxes.has(id) else _ground * AIM


func get_part_aabb(id: String) -> AABB:
	return _boxes[id] if _boxes.has(id) else _ground * AABB(Vector3(-HALF.x, 0.0, MIDDLE - HALF.z), 2.0 * HALF)


func get_part_aim_world(id: String) -> Vector3:
	return get_part_center(id)


func get_part_local_aim(id: String) -> Vector3:
	return get_part_center(id) - global_position


func is_targetable(id: String) -> bool:
	return is_intact(id)


func get_visible_part_ids(_origin: Vector3, _core_box: AABB) -> Array[String]:
	var ids: Array[String] = []
	for id: String in ALL:
		if is_intact(id):
			ids.append(id)
	return ids


func select_camera_front_part(_view_camera: Camera3D, current: String) -> String:
	return current if is_intact(current) else ""


func _camera_lock_body_volume_distance(a: Vector3, b: Vector3) -> float:
	return _camera_lock_part_volume_distance(a, b, "")


func _camera_lock_part_volume_distance(a: Vector3, b: Vector3, id: String) -> float:
	if not id.is_empty() and not is_intact(id):
		return INF
	var box := get_part_aabb(id)
	var center := box.get_center()
	var size := box.size * CAMERA_LOCK_VOLUME_SCALE
	a.y = center.y
	b.y = center.y
	var hit: Variant = AABB(center - size * 0.5, size).intersects_segment(a, b)
	return INF if hit == null else a.distance_squared_to(hit as Vector3)


## 鋤のすぐそばに立てば鋤を、ほかは胴を狙う。手前にある方を、体の向きのまま斬れる
func select_actor_parallel_lines_part(actor_origin: Vector3, _body_center: Vector3) -> String:
	var selected := ""
	var nearest := SPADE_NEAR
	for id: String in ALL:
		if not is_intact(id):
			continue
		var center := (get_part_aabb(id) as AABB).get_center()
		var distance := Vector2(center.x - actor_origin.x, center.z - actor_origin.z).length()
		if distance < nearest and distance < distance_to(actor_origin) + 1.5 and (id in SPADES or distance < LEG_NEAR):
			nearest = distance
			selected = id
	return selected


func get_part_defense(_id: String) -> float:
	return DEFENSE


func apply_part_hit(id: String, raw_attack: float, raw_break: float) -> Dictionary:
	var result := {"part": id, "body_damage": maxi(1, roundi(raw_attack * (1.0 - DEFENSE))),
		"part_damage": 0.0, "broken": false, "kind": "", "broken_legs": 0}
	if not is_intact(id):
		return result
	var p: Dictionary = parts[id]
	var before := float(p.integrity)
	p.integrity = maxf(0.0, before - maxf(0.0, raw_break))
	result.part_damage = before - float(p.integrity)
	if p.integrity <= 0.0:
		p.broken = true
		result.broken = true
		result.kind = "wing"
	return result


func status_line() -> String:
	var left := []
	for id: String in ALL:
		left.append(str(ceili(get_part_integrity(id))) if is_intact(id) else "×")
	return "FORELEG  L %s  R %s     SPADE  L %s  R %s" % left


func trigger_part_hit_fx(id: String, duration: float) -> void:
	_flashing = id if is_intact(id) else ""
	_left = duration * 0.6
	look.flash(_part_keys(_flashing))


func _part_keys(id: String) -> Array:
	if id == "":
		return BODY_KEYS
	var side := _side(id)
	if id in LEGS:
		return ["Hip_" + side, "Knee_" + side, "Foot_" + side, "Greave_" + side, "Toe_" + side, "Cap_" + side]
	return ["Boom_" + side, "Fore_" + side, "Blade_" + side]


func show_counter(ids: Array) -> void:
	var keys := []
	for id: String in ids:
		keys.append_array(_part_keys(id))
	look.counter(keys)


func advance_part_hit_fx(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		look.flash([])


func reset_parts() -> void:
	_left = 0.0
	look.flash([])
	for id: String in SPADES:
		parts[id].integrity = Tuning.spade_hp
		parts[id].broken = false
	for id: String in LEGS:
		parts[id].integrity = Tuning.leg_hp
		parts[id].broken = false
