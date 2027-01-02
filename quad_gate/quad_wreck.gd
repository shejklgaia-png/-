extends RefCounted
## クアッド2機の撃破。灰は弾薬庫が爆ぜ、砲塔が台座から跳ね上がって横へ落ちる。緑は熱が片側から噴き出し、横転してひっくり返る。
## 倒した瞬間の姿勢、向き、勢いから始める。胴は決めた傾きを、床に着いた所だけで支えて落とす。外れた物は重さのある箱として、床と胴に当たりながら転がる。脚は力の抜けた足先を、重さと残った力で引く。
## 動くのは見た目だけで、当たりは持たない。白い縁(当たりのある攻撃の印)は出さない。
const Actor = preload("res://quad_gate/quad_actor.gd")
const LONG := 5.6
const HEAVY := 13.0                 # 落ちる速さの増え方。大きい物が軽く見えないように、実際より強い
const WHEEL := 0.577
## 胴と砲塔の、床に当たる角。x は左右とも使う
const CORNERS := {
	"QUAD": {
		"hull": [Vector3(0.65, 1.98, -1.08), Vector3(0.65, 1.98, 1.08), Vector3(1, 1.92, 0.13), Vector3(0.62, 1.38, 1.22), Vector3(0.62, 1.38, -1.22), Vector3(0.99, 1.38, 0.13), Vector3(0.42, 1.09, 0.55), Vector3(0.42, 1.09, -0.55), Vector3(0.70, 1.09, 0.2), Vector3(0.70, 1.09, -0.2)],
		"top": [Vector3(0.81, 2.19, 2.06), Vector3(0.97, 1.85, -2.52), Vector3(1.19, 0.89, -2.72), Vector3(1.6, 1.42, -2.17), Vector3(0.59, 2.43, -1.72), Vector3(1.4, 2.14, -1.5), Vector3(1.6, 0.94, -2.17), Vector3(1.22, 0.83, 2.21), Vector3(1.66, 1.9, 0.37), Vector3(0.17, 0.1, 2.04),
			Vector3(1.61, 0.76, -0.12), Vector3(0.34, -0.46, -0.8), Vector3(0.8, -0.46, -0.3), Vector3(0.34, -0.46, 0.8), Vector3(0.8, -0.46, 0.3), Vector3(0.9, 0.05, 1.9), Vector3(1.3, 0.3, 1.5), Vector3(0.17, 0.87, 4.2), Vector3(0.17, 1.21, 4.2)]},
	"QUAD_TYPE2": {
		"hull": [Vector3(0.68, 1.98, 1.18), Vector3(0.68, 1.98, -1.18), Vector3(1.04, 1.8, -0.16), Vector3(0.66, 1.39, 1.29), Vector3(0.66, 1.39, -1.29), Vector3(0.91, 1.22, 0.29)],
		"top": [Vector3(1.17, 2.13, -2.61), Vector3(1.07, 2.72, -1.39), Vector3(1.04, 1.21, -2.65), Vector3(1.63, 1.33, 2.25), Vector3(1.13, 2.09, 1.65), Vector3(1.59, 1.88, 1.5), Vector3(0.24, 0.96, -2.7), Vector3(0.31, 2.63, 0.22), Vector3(1.73, 1.08, 0.92),
			Vector3(1.86, 1.1, 2.25), Vector3(1.72, 1.45, 1.0), Vector3(1.58, 1.95, -1.2), Vector3(0.49, -0.46, 0.73), Vector3(0.86, -0.46, 0.17), Vector3(0.17, -0.46, -0.86), Vector3(0.52, 0.45, 4.2), Vector3(0.52, 1.1, 4.2)]}}


## 外れた物。at の原点は重さの中心
class Loose:
	var at: Transform3D
	var seat: Vector3                # 節の原点から見た、重さの中心
	var v := Vector3.ZERO
	var w := Vector3.ZERO
	var spots := PackedVector3Array()
	var round := 0.0                 # 0より大きければ、この半径の球
	var inertia := Vector3.ONE
	var rub := 0.6
	var bounce := 0.18
	var floor_y := 0.0
	var age := 0.0
	var calm := 0.0
	var blow := 0.0                  # このコマで一番強く当たった速さ
	var blow_at := Vector3.ZERO
	var held := false

	func node() -> Transform3D:
		return at * Transform3D(Basis.IDENTITY, -seat)

	func step(dt: float, block: Transform3D, half: Vector3) -> void:
		blow = 0.0
		if held:
			return
		age += dt
		var part := dt / 4.0
		for k in 4:
			v.y -= HEAVY * part
			at.origin += v * part
			if w.length() > 0.0001:
				at.basis = (Basis(w.normalized(), w.length() * part) * at.basis).orthonormalized()
			var deep := 0.0
			var touching := 0
			if round > 0.0:
				deep = floor_y + round - at.origin.y
				if deep > 0.0:
					touching = 3
					_push(Vector3(0, -round, 0), Vector3.UP)
			else:
				for s in spots:
					var r := at.basis * s
					var p := at.origin + r
					if p.y < floor_y:
						deep = maxf(deep, floor_y - p.y)
						touching += 1
						_push(r, Vector3.UP)
					elif half.x > 0.0:
						var q := block.affine_inverse() * p
						var over := half - q.abs()
						if over.x > 0.0 and over.y > 0.0 and over.z > 0.0:
							var out := Vector3.UP * signf(q.y) if over.y <= over.x and over.y <= over.z else (Vector3.RIGHT * signf(q.x) if over.x <= over.z else Vector3.BACK * signf(q.z))
							out = block.basis * out
							_push(r, out)
							at.origin += out * minf(0.02, minf(over.x, minf(over.y, over.z)) * 0.2)
			at.origin.y += deep * 0.6
			if touching > 0:
				w *= exp(-part * (1.2 if round > 0.0 else 2.6))
		calm = calm + dt if v.length() < 0.28 and w.length() < 0.28 else 0.0
		held = calm > 0.25

	func _push(r: Vector3, n: Vector3) -> void:
		var slip := v + w.cross(r)
		var into := slip.dot(n)
		if into >= 0.0:
			return
		if -into > blow:
			blow = -into
			blow_at = at.origin + r
		var j := -(1.0 + (bounce if into < -1.0 else 0.0)) * into / _ease(r, n)
		_kick(r, n * j)
		var along := slip - n * into
		if along.length() > 0.001:
			var way := along.normalized()
			_kick(r, -way * minf(along.length() / _ease(r, way), rub * j))

	func _ease(r: Vector3, n: Vector3) -> float:
		return 1.0 + (_spin(r.cross(n))).cross(r).dot(n)

	func _spin(torque: Vector3) -> Vector3:
		return at.basis * ((at.basis.inverse() * torque) / inertia)

	func _kick(r: Vector3, j: Vector3) -> void:
		v += j
		w += _spin(r.cross(j))


var fire: Node3D
var _actor: Actor
var _root: Node3D
var _rest: Actor.Stance
var _kind := ""
var _t := 0.0
var _done := {}
var _rng := RandomNumberGenerator.new()
var _way := Vector3.RIGHT            # 倒れて行く向き(機体から見た床の上の向き。前後左右のどれか)
var _axis := Vector3.FORWARD         # その向きへ傾く軸
var _aim := 0.0                      # 倒した時の砲塔の向き
var _turn := 0.0                     # そこから力を失って回る角度
var _angle := 0.0                    # 傾き
var _rate := 0.0
var _y := 0.0                        # 胴の高さのずれ
var _vy := 0.0
var _drift := 0.0                    # 倒れて行く向きへ滑る速さ
var _slams := 0
var _hubs := PackedVector3Array()    # 足先(世界)
var _hub_v := PackedVector3Array()
var _seen := PackedVector3Array()
var _ways := PackedVector3Array()
var _bends := PackedVector3Array()   # ひざの張り出す向き(車体から見て)
var _power := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
var _loose := {}                     # 節の名前: Loose
var _stance: Actor.Stance
var _foe := Vector3.ZERO
var _vent := 0.0
var _grind := 0.0


func start(actor: Actor, root: Node3D, rest: Actor.Stance, fx: Node3D, kind: String, foe: Vector3, snapped: Dictionary, speed: Vector3) -> void:
	_actor = actor
	_root = root
	_rest = rest
	fire = fx
	_kind = kind
	_foe = foe
	_rng.seed = 11
	_aim = actor.aim + actor.shown().turret
	var look := _level(root.global_position - foe).normalized()
	var turret := Basis(Vector3.UP, root.global_rotation.y + _aim) * Vector3.BACK
	var most := -INF
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:      # 自機から見て横へ倒れる。折れた脚、砲の向き、滑っていた向きの側を選ぶ
		var out := root.global_basis * way
		var score := absf(out.cross(look).y) * 2.0 + out.dot(look) * 0.5 + out.dot(turret) * 0.25 + clampf(out.dot(speed) * 0.25, -0.6, 0.6)
		for leg: String in snapped:
			score += 0.35 * signf(way.x * (1.0 if leg.ends_with("L") else -1.0) + way.z * (1.0 if leg.begins_with("F") else -1.0))
		if score > most:
			most = score
			_way = way
	_axis = Vector3.UP.cross(_way)
	_drift = clampf((root.global_basis * _way).dot(speed), 0.0, 4.0)
	for i in 4:
		_hubs.append(_world() * actor.shown().hubs[i])
		_hub_v.append(_level(speed) * 0.4)
	_shape()


func _level(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.0, p.z)


func _world() -> Transform3D:
	return _actor.model.global_transform


func read(_time: float) -> Actor.Stance:
	return _stance


## カメラが見る所。外れた砲塔との間へ、ゆっくり寄る
func middle() -> Vector3:
	var at := _root.global_position
	if not _loose.has("Turret"):
		return at
	var b: Loose = _loose.Turret
	return at.lerp(b.at.origin, 0.6 * smoothstep(0.1, 1.0, b.age))


## カメラに入れておきたい点
func points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for key: String in _loose:
		var b: Loose = _loose[key]
		if key == "Turret" or b.round > 0.0:
			var near := smoothstep(0.0, 1.3, b.age)
			var wide := (2.6 if key == "Turret" else WHEEL + 0.3) * near
			for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				out.append(_root.global_position.lerp(b.at.origin, near) + side * wide)
	return out


func step(dt: float) -> void:
	var was := _t
	_t += dt
	if _kind == "QUAD":
		_toss(dt)
	else:
		_overturn(dt)
	_limp(dt)
	var block := _world() * _hull() * Transform3D(Basis.IDENTITY, Vector3(0, 1.55, 0))
	for key: String in _loose:
		var b: Loose = _loose[key]
		b.step(dt, block, Vector3(0.95, 0.42, 1.2) if key == "Turret" and b.age > 0.30 else Vector3.ZERO)
		_land(key, b)
		_actor.torn[key] = b.node()
	_shape()
	_smoke(was)


## 外れた物の、床の影
func draw_shades() -> void:
	for key: String in _loose:
		var b: Loose = _loose[key]
		var at := b.at.origin
		var half := Vector2(1.3, 1.9) if key == "Turret" else (Vector2(0.5, 0.5) if b.round > 0.0 else Vector2(0.24, 0.2))
		var line := b.at.basis.z
		fire.shade(Vector3(at.x, 0.0, at.z), atan2(line.x, line.z), half, maxf(0.0, at.y - (1.1 if key == "Turret" else b.round)))


## その時刻を過ぎた時に1回だけ
func _when(t: float, tag: String) -> bool:
	if _t < t or _done.has(tag):
		return false
	_done[tag] = true
	return true


# --- 灰 ------------------------------------------------------------------

const COOK := 1.02                   # 弾薬庫が爆ぜる

func _toss(dt: float) -> void:
	if _when(0.0, "hit"):
		fire.sound("break", -2.0, 0.85)
		fire.sound("squeal", -3.0, 0.6)
		_sparks(Vector3(0, 1.7, 0) + _way * 0.8, _way, 14)
		_jolt(0.4)
		var out := Basis(Vector3.UP, _root.global_rotation.y).inverse() * Vector3.ZERO
		_grind = clampf(angle_difference(_aim, atan2(_way.x, _way.z)) + out.x, -2.1, 2.1)
	if _t < COOK:
		# 倒れる側の脚から力が抜け、砲塔の重さで台座が回りながら、その角へ沈んで行く
		for i in 4:
			if _rest.hubs[i].dot(_way) > 0.0:
				_power[i] = move_toward(_power[i], 0.10, dt * (1.5 if i % 2 == 0 else 1.1))
		_angle = lerpf(0.0, -3.0, smoothstep(0.0, 0.16, _t)) + 16.0 * pow(clampf((_t - 0.16) / 0.86, 0.0, 1.0), 2.2)
		_y = -0.42 * pow(clampf((_t - 0.1) / 0.92, 0.0, 1.0), 2.0)
		_turn = _grind * 0.82 * pow(clampf(_t / COOK, 0.0, 1.0), 2.0)
		for k in 3:
			if _when(0.24 + 0.22 * k, "grind%d" % k):
				_sparks(Vector3(0, 1.95, 0) + _way.rotated(Vector3.UP, _turn) * 1.1, _way + Vector3.UP * 0.3, 7)
		if _when(0.55, "groan"):
			fire.sound("steam", -2.0, 0.6)
			fire.sound("squeal", -2.0, 0.45)
		return
	if _when(COOK, "cook"):
		_cook_off()
	# 砲塔を失った車体は、床へ叩き付けられて腹で跳ねる
	for i in 4:
		_power[i] = move_toward(_power[i], 0.0, dt * 2.6)
	_vy -= HEAVY * dt
	_y += _vy * dt
	_rate += ((5.0 - _angle) * 60.0 - _rate * 7.0) * dt
	_angle += _rate * dt
	_rest_on_floor(false, 0.20)


func _cook_off() -> void:
	var ring := _world() * _hull() * Transform3D(Basis.IDENTITY, Vector3(0, 1.9, 0))
	var out := (_root.global_basis * _way).normalized()
	var b := Loose.new()
	b.seat = Vector3(0, 1.1, 0.05)
	var node: Node3D = _actor.joints["Turret"]
	b.at = Transform3D(node.global_basis.orthonormalized(), node.global_transform * b.seat)
	for p: Vector3 in CORNERS[_kind].top:
		b.spots.append(p - b.seat)
		b.spots.append(Vector3(-p.x, p.y, p.z) - b.seat)
	b.inertia = Vector3(2.1, 2.4, 1.2)
	b.floor_y = _world().origin.y
	b.rub = 0.55
	b.bounce = 0.16
	b.v = out * 3.0 + Vector3.UP * 5.0
	b.w = Vector3.UP.cross(out) * 1.9 + Vector3.UP * 0.5 * signf(_grind + 0.01)
	_loose["Turret"] = b
	_vy = -3.4
	_rate = -60.0
	fire.sound("death", 1.0, 0.86)
	fire.sound("tear", 0.0, 0.8)
	fire.muzzle(ring.origin, Vector3.UP, 2.3)
	fire.muzzle(ring.origin + out * 0.5, (Vector3.UP + out).normalized(), 1.6)
	fire.muzzle(ring.origin - out * 0.5, (Vector3.UP - out * 0.8).normalized(), 1.4)
	fire.dust.shatter(_level(ring.origin), out)
	fire.ruin.tear(func() -> Transform3D: return _world() * _hull() * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 1.9, 0)), 0.72, true)
	fire.ruin.tear(func() -> Transform3D: return _loose.Turret.node() * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.4, 0)), 0.55, true)
	_jolt(1.0)


# --- 緑 ------------------------------------------------------------------

const VENT := 0.50                   # 熱が噴き出す

func _overturn(dt: float) -> void:
	var out := (_root.global_basis * _way).normalized()
	if _when(0.0, "hit"):
		fire.sound("squeal", 1.0, 0.8)
		fire.sound("break", -3.0, 1.0)
		_sparks(Vector3(0, 1.7, 0) - _way * 0.8, -_way, 12)
		_jolt(0.3)
	if _t < VENT:
		# 力の抜けた側へ沈み、ふたが開き切って熱がたまる
		for i in 4:
			_power[i] = move_toward(_power[i], 0.5 if _rest.hubs[i].dot(_way) < 0.0 else 0.8, dt * 1.5)
		_angle = -11.0 * smoothstep(0.0, VENT, _t)
		_y = -0.30 * smoothstep(0.0, VENT, _t)
		_vent = 62.0 * smoothstep(0.0, 0.34, _t)
		_slide(maxf(_drift, 0.0) * (1.0 - 0.5 * _t / VENT), dt)
		for k in 3:
			if _when(0.10 + 0.12 * k, "hiss%d" % k):
				fire.steam.plume(_world() * _hull() * Vector3(0.6 * (1.0 if k % 2 == 0 else -1.0), 4.2, -0.6), Vector3(0.1, 1.0, 0.0), 0.8)
				if k == 0:
					fire.sound("steam", 1.0, 0.9)
		return
	if _when(VENT, "burst"):
		_burst_open(out)
	for i in 4:
		_power[i] = move_toward(_power[i], 0.0, dt * 2.2)
	_vy -= HEAVY * dt
	_y += _vy * dt
	# 起き上がる所は重く、越えてからは自分の重さで倒れ込む。肩で一度ぶつかり、屋根まで返って、揺れて止まる
	var pull := 290.0 * sin(deg_to_rad(_angle - 34.0)) if _slams == 0 else (330.0 * sin(deg_to_rad(maxf(_angle, 96.0) - 62.0)) if _slams == 1 else (STAY - _angle) * 42.0 - _rate * 5.5)
	_rate += pull * dt
	_angle += _rate * dt
	if _slams == 0 and _angle >= 98.0:
		_slams = 1
		_rate *= 0.42
		_slam(1.25, 0.72, out * 1.3)
		_drop_wheel(out)
	elif _slams == 1 and _angle >= STAY + 6.0:
		_slams = 2
		_rate = -_rate * 0.30
		_slam(1.0, 0.85, out * 0.4)
	elif _slams == 2 and _when(VENT + 2.0, "settle"):
		fire.dust.thud(_level(_root.global_position), 0.8)
		fire.sound("step", 0.0, 0.7)
	_drift = move_toward(_drift, 0.0, dt * (0.4 if _vy != 0.0 and _slams == 0 else 3.4))
	_slide(_drift, dt)
	_rest_on_floor(true, 0.12)
	if _slams > 0 and _drift > 0.5:
		for k in 5:
			if _when(1.35 + 0.1 * k, "scrape%d" % k):
				_sparks_at(_level(_root.global_position) + out * 0.9 + Vector3.UP * 0.06, -out + Vector3.UP * 0.3, 6 - k)

const STAY := 166.0


func _burst_open(out: Vector3) -> void:
	var low := _level(_root.global_position) - out * 1.5 + Vector3.UP * 0.7
	_vy = 4.3
	_rate = 128.0
	_drift = maxf(_drift, 0.0) * 0.5 + 2.1
	fire.sound("death", 0.0, 1.08)
	fire.sound("blast", 1.0)
	fire.muzzle(low, (-out + Vector3.DOWN * 0.3).normalized(), 2.1)
	fire.steam.jet(_level(low), -out, 1.6)
	fire.steam.jet(_level(low), (-out).rotated(Vector3.UP, 0.7), 1.2)
	fire.steam.jet(_level(low), (-out).rotated(Vector3.UP, -0.7), 1.2)
	fire.dust.shatter(_level(low), -out)
	_jolt(0.9)
	var i := 0
	for key: String in ["Vent1_L", "Vent2_L", "Vent1_R", "Vent2_R"]:      # 放熱ふたが飛ぶ
		if not _actor.joints.has(key):
			continue
		var node: Node3D = _actor.joints[key]
		var b := Loose.new()
		b.seat = Vector3(0.29 * (1.0 if key.ends_with("L") else -1.0), -0.08, 0)
		b.at = Transform3D(node.global_basis.orthonormalized(), node.global_transform * b.seat)
		for x in [-0.28, 0.28]:
			for z in [-0.19, 0.19]:
				for y in [-0.06, 0.06]:
					b.spots.append(Vector3(x, y, z))
		b.inertia = Vector3(0.02, 0.05, 0.035)
		b.floor_y = _world().origin.y
		b.bounce = 0.34
		b.v = Vector3.UP * (5.6 + 0.7 * i) - out * (1.2 + 0.9 * i) + (node.global_basis.z.normalized() * (0.9 if i % 2 == 0 else -1.1))
		b.w = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-5, 5), _rng.randf_range(-9, 9))
		_loose[key] = b
		i += 1
	fire.ruin.tear(func() -> Transform3D: return _world() * _hull() * Transform3D(Basis(_way.cross(Vector3.UP), Vector3.UP, -_way) if absf(_way.x) > 0.5 else Basis(Vector3.UP, 0.0 if _way.z < 0.0 else PI), Vector3(0, 1.55, 0) - _way * 0.95), 0.5, true)


func _slam(power: float, pitch: float, off: Vector3) -> void:
	var at := _level(_root.global_position) + off
	fire.sound("crash", 1.0, pitch)
	fire.sound("stomp", 2.0, pitch)
	fire.dust.collapse(at, Vector2(1.9, 2.3) * power * 0.9)
	fire.dust.shatter(at, _root.global_basis * _way)
	_sparks_at(at + Vector3.UP * 0.1, (_root.global_basis * _way) + Vector3.UP * 0.5, 16)
	_jolt(power)
	for i in 4:                       # 当たった勢いで、力の抜けた脚が振られる
		_hub_v[i] += (_root.global_basis * _way) * 2.2 * power + Vector3.UP * 1.6 * power


## 床を蹴っていた側の前の球が、脚の先から外れて転がって行く
func _drop_wheel(out: Vector3) -> void:
	var best := -1
	var most := -INF
	for i in 4:
		var score := _rest.hubs[i].dot(_way) + (_root.global_basis * _rest.hubs[i]).dot(_level(_root.global_position - _foe).normalized()) * 0.4
		if score > most:
			most = score
			best = i
	var key: String = "Sphere_" + str(Actor.LEGS[best])
	var node: Node3D = _actor.joints[key]
	var b := Loose.new()
	b.seat = Vector3.ZERO
	b.at = Transform3D(node.global_basis.orthonormalized(), node.global_position)
	b.round = WHEEL
	b.inertia = Vector3.ONE * 0.16
	b.floor_y = _world().origin.y
	b.rub = 0.5
	b.bounce = 0.3
	var away := _level(_root.global_position - _foe).normalized()
	b.v = (out * 2.7 + away * 0.9) + Vector3.UP * 2.6
	_loose[key] = b
	var shin: Node3D = _actor.joints["Knee_" + str(Actor.LEGS[best])]
	var tip: Vector3 = node.position
	fire.sound("tear", 0.0, 1.1)
	fire.ruin.tear(func() -> Transform3D: return shin.global_transform * Transform3D(Basis(Quaternion(Vector3.BACK, tip.normalized())), tip * 0.84), 0.30, true)


# --- 共通 ----------------------------------------------------------------

func _slide(speed: float, dt: float) -> void:
	var at := _root.position + _root.basis * _way * speed * dt
	_root.position = Vector3(at.x, _root.position.y, at.z)


func _hull() -> Transform3D:
	var middle := Actor.MIDDLE
	var turn := Basis(_axis, deg_to_rad(_angle))
	return Transform3D(turn, middle + Vector3.UP * _y - turn * middle)


## 一番低い角が床より下なら、その分だけ持ち上げて、落ちる速さを殺す
func _rest_on_floor(top: bool, bounce: float) -> void:
	var hull := _hull()
	var low := INF
	for p: Vector3 in CORNERS[_kind].hull:
		low = minf(low, minf((hull * p).y, (hull * Vector3(-p.x, p.y, p.z)).y))
	if top:
		var seat := hull * Transform3D(Basis(Vector3.UP, _aim + _turn), Vector3(0, 1.86, 0))
		for p: Vector3 in CORNERS[_kind].top:
			low = minf(low, minf((seat * p).y, (seat * Vector3(-p.x, p.y, p.z)).y))
	if top:                           # 体の下になった脚も、つぶれながら体を支える
		for leg: String in Actor.LEGS:
			var knee := (_actor.joints["Knee_" + leg] as Node3D).global_position.y - _world().origin.y - 0.42
			if knee < 0.0:
				_y -= knee * 0.35
				_vy = maxf(_vy, -1.0)
	if low >= 0.0:
		return
	_y -= low
	if _vy < 0.0:
		if _vy < -2.0 and not top and _slams < 2:
			_slams += 1
			if _slams == 1:
				_slam(1.15, 0.75, Vector3.ZERO)
			else:
				fire.dust.thud(_level(_root.global_position), 1.0)
				fire.sound("step", 1.0, 0.7)
		_vy = -_vy * bounce if _vy < -1.5 else 0.0


## 足先。残った力で元の所へ寄り、力が抜けるほど重さで落ちる。付け根から届く所を離れない
func _limp(dt: float) -> void:
	var hull := _world() * _hull()
	var floor_y := _world().origin.y + WHEEL + 0.34 * clampf(1.0 - hull.basis.y.y, 0.0, 1.0)      # 体が傾くと、車輪の覆いの縁が先に床へ着く
	for i in 4:
		var seat := _actor.hip_rest(i)
		var hip := hull * seat
		var want := hull * _rest.hubs[i]
		if _t < (COOK if _kind == "QUAD" else VENT):
			# まだ立っている間は床をつかむ。力の抜けた側だけ外へ滑る
			want = _world() * (_rest.hubs[i] + (_level(_rest.hubs[i]).normalized() + _way) * 0.5 * (1.0 - _power[i]))
		var pull := (want - _hubs[i]) * (26.0 + 150.0 * _power[i]) * maxf(_power[i], 0.03)
		if _power[i] < 0.2 and _hubs[i].y > hip.y:      # 真上に立ったまま釣り合わないよう、外へ倒す
			pull += _level(_hubs[i] - hip + _root.global_basis * _level(seat) * 0.6).normalized() * 7.0
		var v := _hub_v[i] + (pull + Vector3.DOWN * HEAVY * (1.0 - _power[i])) * dt
		if _kind == "QUAD" and _t > COOK and _t < COOK + 0.5:      # 落ちて来る車体に押されて、外へ開く
			v += (_root.global_basis * (_level(_rest.hubs[i]).normalized() * 9.0 - _way * 0.0)) * dt * 1.6
		v *= exp(-dt * lerpf(1.6, 9.0, _power[i]))
		var at := _hubs[i] + v * dt
		if at.y < floor_y:
			at.y = floor_y
			v = Vector3(v.x, maxf(0.0, -v.y * 0.2), v.z) * exp(-dt * 3.5)
		var gap := at - hip
		var far := clampf(gap.length(), 1.7, 2.98)
		if not is_equal_approx(far, gap.length()):
			var way := gap.normalized()
			at = hip + way * far
			v -= way * v.dot(way)
			if at.y < floor_y:
				at.y = floor_y
		_hubs[i] = at
		_hub_v[i] = v


func _shape() -> void:
	var s := Actor.Stance.new()
	s.hull = _hull() * _rest.hull
	s.turret = _aim + _turn - _actor.aim
	s.lift = _rest.lift
	s.slide = _rest.slide
	var sag := deg_to_rad(10.0) * smoothstep(0.1, 1.0, _t)
	s.guns[0] = Vector2(s.turret, _rest.guns[0].y + sag)
	for i in [1, 2]:
		s.guns[i] = Vector2(s.turret, _rest.guns[i].y + sag * 1.6)
	for i in _rest.trim.size():
		s.trim.append(_rest.trim[i] if i == 0 else _rest.trim[i] * Quaternion(Vector3.BACK, deg_to_rad(_vent if i % 2 == 1 else -_vent)))
	var back := _world().affine_inverse()
	for i in 4:
		# 車体から見た脚の向きが、1コマで飛ばないようにする
		var hip := _actor.hip_rest(i)
		var seen := s.hull.affine_inverse() * (back * _hubs[i]) - hip
		if _seen.size() < 4:
			_seen.append(seen)
		if _t > (COOK if _kind == "QUAD" else VENT):
			var from := _seen[i].normalized()
			var apart := from.angle_to(seen.normalized())
			seen = (from.slerp(seen.normalized(), minf(1.0, 0.13 / maxf(0.0001, apart))) if apart < 3.1 else from) * move_toward(_seen[i].length(), seen.length(), 0.12)
		_seen[i] = seen
		s.hubs.append(s.hull * (_seen[i] + hip))
	# ひざの向きは、前のコマから急に裏返らないように、つないでいく
	if _bends.is_empty():
		_bends = _actor.shown().bends.duplicate()
	for i in 4:
		var way := (s.hull.affine_inverse() * s.hubs[i] - _actor.hip_rest(i)).normalized()
		if _ways.size() < 4:
			_ways.append(way)
		var now := Quaternion(_ways[i], way) * _bends[i]           # 脚の向きが変わった分だけ、ひざも一緒に回す
		now = (now - way * now.dot(way)).normalized()
		_ways[i] = way
		var want := _rest.bends[i] - way * _rest.bends[i].dot(way)
		if want.length() > 0.2 and now.dot(want) > -0.3:
			now = now.lerp(want.normalized(), 0.12).normalized()
		_bends[i] = now
		s.bends.append(now)
	_stance = s
	# 灯り。爆ぜた時に落ち、またたいて消える
	var last := COOK if _kind == "QUAD" else VENT
	_actor.lamp = 1.0 if _t < 0.08 else (0.35 + 0.65 * float(int(_t * 17.0) % 2) if _t < last else (0.0 if _t > last + 1.1 else 0.45 * float(int(_t * 13.0) % 3 == 0) * (1.0 - (_t - last) / 1.1)))


## 外れた物が床に当たった時の土煙と音
func _land(key: String, b: Loose) -> void:
	if b.blow < 1.6:
		return
	var at := _level(b.blow_at)
	if key == "Turret":
		var hard := clampf(b.blow / 6.0, 0.0, 1.3)
		if b.blow > 3.0 and _when(_t, "slam%d" % int(_t * 4.0)):
			fire.sound("crash" if hard > 0.6 else "stomp", 1.0, 0.68 if hard > 0.6 else 0.8)
			fire.dust.collapse(at, Vector2(1.5, 1.5) * (0.6 + hard * 0.5))
			_sparks_at(at + Vector3.UP * 0.08, _level(b.v) + Vector3.UP, 12)
			_jolt(0.35 + hard * 0.75)
			if hard > 0.6:
				fire.dust.shatter(at, _level(b.v))
		elif _when(_t, "tap%d" % int(_t * 5.0)):
			fire.dust.thud(at, 0.7)
	elif b.round > 0.0:
		if _when(_t, "ball%d" % int(_t * 4.0)):
			fire.dust.thud(at, 0.9 if b.blow > 3.0 else 0.6)
			fire.sound("stomp" if b.blow > 3.0 else "step", -2.0, 1.2)
	elif _when(_t, "%s%d" % [key, int(_t * 3.0)]):
		fire.dust.thud(at, 0.35)
		fire.sound("step", -6.0, 1.9)


func _smoke(was: float) -> void:
	var from := COOK if _kind == "QUAD" else VENT
	if _t < from + 0.85 or _t > LONG + 0.6 or int(was / 0.12) == int(_t / 0.12):
		return
	var hull := _world() * _hull()
	var at := hull * (Vector3(0, 2.0, 0) if _kind == "QUAD" else Vector3(0, 1.55, 0) - _way * 0.8)
	fire.soot.plume(at, Vector3(0.12, 1.0, -0.1).normalized(), 1.7)
	if _kind == "QUAD_TYPE2" and _t < from + 2.6 and _slams > 0:       # 下になった放熱口から、熱が床を這って抜ける
		var out := Vector3.RIGHT.rotated(Vector3.UP, _t * 5.0)
		fire.steam.jet(_level(_root.global_position) + out * 1.5, out, 0.5)
	if _when(from + 1.9, "second"):
		fire.muzzle(at + Vector3.UP * 0.2, (Vector3.UP - _root.global_basis * _way * 0.4).normalized(), 1.1)
		fire.sound("break", -4.0, 0.7)
		_sparks_at(at, Vector3.UP, 16)
	if _when(from + 1.15, "off"):
		fire.sound("off")


func _sparks(spot: Vector3, way: Vector3, count: int) -> void:
	_sparks_at(_world() * _hull() * spot, _world().basis * way, count)


func _sparks_at(at: Vector3, way: Vector3, count: int) -> void:
	fire.ruin.burst(at, way, count)


func _jolt(power: float) -> void:
	fire.jolts.append([_root.global_position, power])
