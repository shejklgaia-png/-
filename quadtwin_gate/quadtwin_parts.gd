extends "res://scripts/target_parts.gd"
## 斬れる所。胴は機体の向きと一緒に回る箱で、立つ姿と車輪の姿で大きさが変わる。左右の履帯は、切れる部位。
## 立つ時の4本の足は、自機が通り抜けない柱としても働く(quadtwin_battle.gd)。
const Tuning = preload("res://quadtwin_gate/quadtwin_tuning.gd")
const LEFT := "track_l"
const RIGHT := "track_r"
const TRACKS := [LEFT, RIGHT]
const HALF := Vector3(2.96, 2.5, 2.3)     # 共通の足場に渡す、いちばん大きい時
const AIM := Vector3(0.0, 2.9, 0.3)
const PATCH := 1.0
const DEFENSE := 0.15
const TRACK_NEAR := 3.1          # ここまで近づくと、履帯を狙う
const BODY_KEYS := ["Body", "Turret", "Gun"]
var look: Node
var _actor: Node3D
var _ground := Transform3D.IDENTITY
var _boxes := {}
var half := Vector3(2.1, 2.5, 2.2)
var _left := 0.0
var _flashing := ""


func _ready() -> void:
	pass # 訓練用の的の部品は作らない。


func bind(actor: Node3D) -> void:
	_actor = actor
	look = actor.look
	for id: String in TRACKS:
		parts[id] = {"node": actor.joints["Hub_L" if id == LEFT else "Hub_R"], "display": "TRACK L" if id == LEFT else "TRACK R",
			"integrity": Tuning.track_hp, "max_integrity": Tuning.track_hp, "broken": false}


func sync_volume(ground: Transform3D, wide: Vector2) -> void:
	_ground = ground
	half = Vector3(wide.x, HALF.y, wide.y)
	for id: String in TRACKS:
		# 車軸の外側。立つ時は高い所にあるので、手の届く高さまで下へ伸ばす
		var hub: Vector3 = _actor.part("Hub_L" if id == LEFT else "Hub_R").origin
		_boxes[id] = AABB(Vector3(hub.x - 1.15, 0.0, hub.z - 1.15), Vector3(2.3, maxf(2.6, hub.y + 0.6), 2.3))


func distance_to(pos: Vector3) -> float:
	var p := _ground.affine_inverse() * pos
	return Vector2(maxf(0.0, absf(p.x) - half.x), maxf(0.0, absf(p.z) - half.z)).length()


## 相手にいちばん近い体の面に接する、軸の揃った箱。共通の剣と拳の判定はこの形で調べる。
func box_near(pos: Vector3) -> AABB:
	var p := _ground.affine_inverse() * pos
	var edge := Vector3(clampf(p.x, -half.x, half.x), 0.0, clampf(p.z, -half.z, half.z))
	var out := Vector3(p.x - edge.x, 0.0, p.z - edge.z)
	if out.length_squared() < 0.0001:
		if half.x - absf(p.x) < half.z - absf(p.z):
			out = Vector3(1.0 if p.x >= 0.0 else -1.0, 0.0, 0.0)
			edge.x = half.x * out.x
		else:
			out = Vector3(0.0, 0.0, 1.0 if p.z >= 0.0 else -1.0)
			edge.z = half.z * out.z
	out = _ground.basis * out.normalized()
	var center := _ground * (edge) - out * (absf(out.x) + absf(out.z)) * PATCH
	return AABB(center - Vector3(PATCH, 0.0, PATCH), Vector3(2.0 * PATCH, 2.0 * HALF.y, 2.0 * PATCH))


func get_part_center(id: String) -> Vector3:
	return (_boxes[id] as AABB).get_center() if _boxes.has(id) else _ground * AIM


func get_part_aabb(id: String) -> AABB:
	return _boxes[id] if _boxes.has(id) else _ground * AABB(Vector3(-half.x, 0.0, -half.z), 2.0 * half)


func get_part_aim_world(id: String) -> Vector3:
	return get_part_center(id)


func get_part_local_aim(id: String) -> Vector3:
	return get_part_center(id) - global_position


func is_targetable(id: String) -> bool:
	return is_intact(id)


func get_visible_part_ids(_origin: Vector3, _core_box: AABB) -> Array[String]:
	var ids: Array[String] = []
	for id: String in TRACKS:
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


## 履帯のすぐそばに立てば履帯を、ほかは胴を狙う。手前にある方を、体の向きのまま斬れる
func select_actor_parallel_lines_part(actor_origin: Vector3, _body_center: Vector3) -> String:
	var selected := ""
	var nearest := TRACK_NEAR
	for id: String in TRACKS:
		if not is_intact(id):
			continue
		var center := (get_part_aabb(id) as AABB).get_center()
		var distance := Vector2(center.x - actor_origin.x, center.z - actor_origin.z).length()
		if distance < nearest and distance < distance_to(actor_origin) + 1.9:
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
	var left := str(ceili(get_part_integrity(LEFT))) if is_intact(LEFT) else "×"
	var right := str(ceili(get_part_integrity(RIGHT))) if is_intact(RIGHT) else "×"
	return "L  %s     R  %s" % [left, right]


func trigger_part_hit_fx(id: String, duration: float) -> void:
	_flashing = id if is_intact(id) else ""
	_left = duration * 0.6
	var side := "L" if _flashing == LEFT else "R"
	look.flash(BODY_KEYS if _flashing == "" else ["Hub_" + side])


func advance_part_hit_fx(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		look.flash([])


func reset_parts() -> void:
	_left = 0.0
	look.flash([])
	for id: String in TRACKS:
		parts[id].integrity = Tuning.track_hp
		parts[id].broken = false


func show_counter(ids: Array) -> void:
	var keys := []
	for id: String in ids:
		keys.append("Hub_L" if id == LEFT else "Hub_R")
	look.counter(keys)
