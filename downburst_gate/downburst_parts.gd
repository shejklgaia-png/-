extends "res://scripts/target_parts.gd"
## 斬れる所。機体の向きと一緒に回る箱を重ねた物(downburst_moves.gd の boxes)。足元の送風機2基は、壊れる部位。
## 吹き切って下がった巨大送風機も、下がっている間だけ斬れる。
const Tuning = preload("res://downburst_gate/downburst_tuning.gd")
const LEFT := "fan_l"
const RIGHT := "fan_r"
const FANS := [LEFT, RIGHT]
const AIM := Vector3(0.0, 2.7, 0.4)
const PATCH := 1.0
const DEFENSE := 0.15
const NEAR := 2.6                # ここまで近づくと、送風機を狙う
var look: Node
var _actor: Node3D
var _moves: Object
var _ground := Transform3D.IDENTITY
var _boxes := {}
var _left := 0.0
var _flashing := -1


func _ready() -> void:
	pass # 訓練用の的の部品は作らない。


func bind(actor: Node3D, moves: Object) -> void:
	_actor = actor
	_moves = moves
	look = actor.look
	for id: String in FANS:
		parts[id] = {"node": actor.joints["Nac_L" if id == LEFT else "Nac_R"], "display": "FAN L" if id == LEFT else "FAN R",
			"integrity": Tuning.nacelle_hp, "max_integrity": Tuning.nacelle_hp, "broken": false}


func sync_volume(ground: Transform3D) -> void:
	_ground = ground
	for id: String in FANS:
		var at: Vector3 = _actor.part("Nac_L" if id == LEFT else "Nac_R").origin
		_boxes[id] = AABB(Vector3(at.x - 1.25, 0.0, at.z - 1.25), Vector3(2.5, 4.2, 2.5))


func distance_to(pos: Vector3) -> float:
	return _moves.reachable(pos)


## 相手にいちばん近い体の面に接する、軸の揃った箱。共通の剣と拳の判定はこの形で調べる。
func box_near(pos: Vector3) -> AABB:
	var pick: Array = []
	var nearest := INF
	var p := Vector3.ZERO
	for b: Array in _moves.boxes(true):
		var q := _ground.affine_inverse() * pos - (b[0] as Vector3)
		var half: Vector3 = b[1]
		var d := Vector2(maxf(0.0, absf(q.x) - half.x), maxf(0.0, absf(q.z) - half.z)).length()
		if d < nearest:
			nearest = d
			pick = b
			p = q
	var half: Vector3 = pick[1]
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
	var wide := minf(PATCH, minf(half.x, half.z))
	var center := _ground * (edge + (pick[0] as Vector3)) - out * (absf(out.x) + absf(out.z)) * wide
	return AABB(center - Vector3(wide, 0.0, wide), Vector3(2.0 * wide, 5.0, 2.0 * wide))


func get_part_center(id: String) -> Vector3:
	return (_boxes[id] as AABB).get_center() if _boxes.has(id) else _ground * AIM


func get_part_aabb(id: String) -> AABB:
	return _boxes[id] if _boxes.has(id) else _ground * AABB(Vector3(-4.2, 0.0, -1.6), Vector3(8.4, 5.0, 3.0))


func get_part_aim_world(id: String) -> Vector3:
	return get_part_center(id)


func get_part_local_aim(id: String) -> Vector3:
	return get_part_center(id) - global_position


func is_targetable(id: String) -> bool:
	return is_intact(id)


func get_visible_part_ids(_origin: Vector3, _core_box: AABB) -> Array[String]:
	var ids: Array[String] = []
	for id: String in FANS:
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


## 送風機のそばに立てば送風機を、ほかは胴を狙う。下がった巨大送風機が近ければ、そちらを先に斬る
func select_actor_parallel_lines_part(actor_origin: Vector3, _body_center: Vector3) -> String:
	if _moves.hub_near(actor_origin):
		return ""
	var selected := ""
	var nearest := NEAR
	for id: String in FANS:
		if not is_intact(id):
			continue
		var center := (get_part_aabb(id) as AABB).get_center()
		var distance := Vector2(center.x - actor_origin.x, center.z - actor_origin.z).length()
		if distance < nearest:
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


## 斬られた組だけを、一瞬明るくする
func trigger_part_hit_fx(id: String, duration: float) -> void:
	_glow(0.0)
	_flashing = (1 if id == LEFT else 2) if is_intact(id) else (3 if _moves.hub_down() else 0)
	_left = duration * 0.6
	_glow(1.0 if _flashing in [1, 2] else 0.6)


func _glow(level: float) -> void:
	if _flashing >= 0:
		look.mood(_flashing, 1, level)


func advance_part_hit_fx(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		_glow(0.0)


func reset_parts() -> void:
	_left = 0.0
	_glow(0.0)
	for id: String in FANS:
		parts[id].integrity = Tuning.nacelle_hp
		parts[id].broken = false


func show_counter(ids: Array) -> void:
	look.mood(1, 3, 1.0 if LEFT in ids else 0.0)
	look.mood(2, 3, 1.0 if RIGHT in ids else 0.0)
	look.mood(3, 3, 1.0 if "" in ids else 0.0)
