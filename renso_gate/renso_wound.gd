extends Node3D
## 前脚の壊れ具合。削られると装甲にヒビ(絵は renso_body.gdshader)と煙、残りわずかで膝の板が飛ぶ。
## 壊れると、ちぎれた配線が膝から垂れ、油が噴いて床に溜まる。配線、油、破片は、みな同じ短い棒を並べ、1回で描く。
## 遊びには何も関わらない。当たりも、狙う箱も変えない。
const CORDS := 4                 # 脚1本の配線
const KNOTS := 7                 # 配線1本の節
const ROOTS := [Vector3(0.26, -0.12, 0.42), Vector3(-0.22, -0.18, 0.46), Vector3(0.10, -0.40, 0.46), Vector3(-0.28, -0.52, 0.36)]
const LONG := [1.75, 1.35, 1.05, 1.60]
const PAINT := [Color("#8b8d92"), Color("#a5291f"), Color("#2a2c30"), Color("#c2992b")]
const OIL := Color("#1c1410")
const STEEL := [Color("#8f8f8d"), Color("#5a5b5e"), Color("#b9b6ad"), Color("#8c211b")]
const STICKS := 128
const GRAVITY := 13.0

var fire: Node3D
var actor: Node3D
var torn := {}                   # 壊れた脚 -> {"cords": [...], "age"}
var worn := {"L": 0, "R": 0}     # ヒビの段。0 1 2
var _drops: Array[Dictionary] = []
var _bits: Array[Dictionary] = []
var _pools: Array[Dictionary] = []
var _due := {"L": 0.0, "R": 0.0}
var _drip := {"L": 0.0, "R": 0.0}
var _many: MultiMesh
var _used := 0
var _dice := RandomNumberGenerator.new()


func setup(world: Node3D, with_fire: Node3D, with_actor: Node3D) -> void:
	name = "RensoWound"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fire = with_fire
	actor = with_actor
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.vertex_color_is_srgb = true
	_many = MultiMesh.new()
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_colors = true
	_many.mesh = _stick()
	_many.instance_count = STICKS
	_many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = _many
	node.material_override = ink
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 90, 400))
	node.visible = false
	add_child(node)
	_many.set_meta(&"node", node)
	world.add_child(self)
	_dice.randomize()


## 長さ1、半径1の五角の棒。上の面を明るく、下を暗く塗っておく
static func _stick() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := TAU * i / 5.0
		var b := TAU * (i + 1) / 5.0
		var p := Vector3(cos(a), sin(a), 0.0)
		var q := Vector3(cos(b), sin(b), 0.0)
		st.set_color(Color.WHITE * lerpf(0.55, 1.25, 0.5 + 0.5 * sin((a + b) * 0.5)))
		for v: Vector3 in [p, q + Vector3.BACK, q, p, p + Vector3.BACK, q + Vector3.BACK, Vector3(0, 0, -0.04), p, q, Vector3(0, 0, 1.04), q + Vector3.BACK, p + Vector3.BACK]:
			st.add_vertex(v)
	return st.commit()


# --- 段 -------------------------------------------------------------------

## 残りの割合から、ヒビの段を決める。段が上がった時だけ真
func wear(k: String, left: float) -> bool:
	var now := 0 if left > 0.62 else (1 if left > 0.28 else 2)
	if now <= int(worn[k]) or torn.has(k):
		return false
	worn[k] = now
	actor.look.crack(["Greave_" + k, "Cap_" + k, "Toe_" + k], 0.5 * now)
	var knee: Vector3 = _knee(k) * Vector3(0.0, -0.5, 0.5)
	shards(knee, _out(k), 5 + 5 * now)
	fire.sparks(knee, _out(k), 8 + 6 * now)
	fire.sound("peel", -3.0 if now == 1 else 1.0, 1.35 - 0.15 * now)
	_due[k] = 0.0
	return true


## ちぎれた。閃光、火花、破片、配線、油
func tear(k: String) -> void:
	var knee := _knee(k)
	var out := _out(k)
	var cords: Array = []
	for i in CORDS:
		var from: Vector3 = knee * (ROOTS[i] as Vector3)
		var points: Array[Vector3] = []
		var was: Array[Vector3] = []
		for n in KNOTS:
			var at := from + out * 0.05 * n
			points.append(at)
			was.append(at - (out * _dice.randf_range(1.5, 4.5) + Vector3.UP * _dice.randf_range(1.0, 4.0) + Vector3(_dice.randfn(), 0.0, _dice.randfn())) * (float(n) / KNOTS) / 60.0)
		cords.append({"p": points, "q": was})
	torn[k] = {"cords": cords, "age": 0.0, "zap": 0.3}
	var at: Vector3 = knee * Vector3(0.0, -0.35, 0.35)
	fire.burst(at, out)
	fire.sparks(at, out * 1.6, 26)
	fire.sparks(at, Vector3.UP * 1.2 + out * 0.4, 14)
	shards(at, out, 22)
	fire.soot.wisp(at, out * 2.6 + Vector3.UP * 1.0, 0.62, 9, 0.12)      # 閃光を隠さないよう、消える頃に広がる


func _knee(k: String) -> Transform3D:
	return actor.part("Knee_" + k)


func _out(k: String) -> Vector3:
	var way: Vector3 = _knee(k).basis.z
	return Vector3(way.x, 0.0, way.z).normalized()


## 飛び散る破片。撃破の爆発でも使う
func shards(at: Vector3, out: Vector3, count: int) -> void:
	for i in count:
		_bits.append({"at": at, "fly": out * _dice.randf_range(1.0, 7.0) + Vector3(_dice.randfn(), 0.0, _dice.randfn()) * 1.6 + Vector3.UP * _dice.randf_range(1.5, 7.0),
			"axis": Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn() + 0.01).normalized(), "turn": _dice.randf() * TAU, "spin": _dice.randf_range(6.0, 22.0),
			"size": Vector3(_dice.randf_range(0.05, 0.13), _dice.randf_range(0.012, 0.03), _dice.randf_range(0.12, 0.36)), "tint": STEEL[_dice.randi() % 4], "left": _dice.randf_range(1.6, 2.6)})


# --- 毎コマ ---------------------------------------------------------------

func draw(dt: float, live: bool) -> void:
	_used = 0
	if torn.is_empty() and _bits.is_empty() and int(worn.L) + int(worn.R) == 0:
		if _many.visible_instance_count != 0:
			_show()
		return
	dt = minf(dt, 1.0 / 30.0)
	for k: String in ["L", "R"]:
		if torn.has(k):
			_hang(k, dt, live)
		elif int(worn[k]) > 0 and live:
			_smoulder(k, dt)
	_fly(dt)
	_oil(dt)
	_show()


## 装甲のヒビから漏れる煙。2段目は濃く、火花も散る
func _smoulder(k: String, dt: float) -> void:
	_due[k] = float(_due[k]) - dt
	if float(_due[k]) > 0.0:
		return
	var bad := int(worn[k]) == 2
	_due[k] = _dice.randf_range(0.10, 0.17) if bad else _dice.randf_range(0.20, 0.32)
	var at: Vector3 = _knee(k) * Vector3(_dice.randf_range(-0.35, 0.35), _dice.randf_range(-1.0, -0.1), 0.62)
	(fire.soot if bad else fire.steam).wisp(at, Vector3.UP * (2.2 if bad else 1.6) + _out(k) * 0.4, 0.40 if bad else 0.26, 1)
	if bad and _dice.randf() < 0.35:
		fire.sparks(at, _out(k) * 0.7, 4)


func _hang(k: String, dt: float, live: bool) -> void:
	var t: Dictionary = torn[k]
	t.age = float(t.age) + dt
	var knee := _knee(k)
	var out := _out(k)
	for i in CORDS:
		var c: Dictionary = t.cords[i]
		var p: Array[Vector3] = c.p
		var q: Array[Vector3] = c.q
		var link: float = LONG[i] / (KNOTS - 1)
		p[0] = knee * (ROOTS[i] as Vector3)
		for n in range(1, KNOTS):
			var now := p[n]
			var fly := (now - q[n]) * (0.985 if now.y > 0.06 else 0.6)
			p[n] = now + fly.limit_length(0.5) + Vector3.DOWN * GRAVITY * dt * dt
			q[n] = now
		p[1] = p[1].lerp(p[0] + out * link, 0.35)          # 切り口は、外を向いて出ている
		for pass_ in 3:
			for n in range(1, KNOTS):
				var gap := p[n] - p[n - 1]
				var far := gap.length()
				if far > 0.0001:
					var fix := gap * ((far - link) / far)
					if n > 1:
						p[n - 1] += fix * 0.5
						p[n] -= fix * 0.5
					else:
						p[n] -= fix
				p[n].y = maxf(p[n].y, 0.045)
		for n in range(1, KNOTS):
			_put(p[n - 1], p[n], 0.055 if i != 2 else 0.085, PAINT[i])
		var tip := p[KNOTS - 1]
		_put(tip, tip + (tip - p[KNOTS - 2]).normalized() * 0.10, 0.026, Color("#c98a45"))      # 剥き出しの銅
	if not live:
		return
	t.zap = float(t.zap) - dt
	if float(t.zap) <= 0.0:                                 # 切れた先が、ときどき弾ける
		t.zap = _dice.randf_range(0.25, 0.9) if float(t.age) < 4.0 else _dice.randf_range(0.7, 2.2)
		var tips: Array[Vector3] = (t.cords[_dice.randi() % CORDS] as Dictionary).p
		fire.sparks(tips[KNOTS - 1], (tips[KNOTS - 1] - tips[KNOTS - 2]).normalized() * 0.8 + Vector3.UP * 0.6, 9)
	# 油。心臓のように脈を打って噴き、だんだん滴りになる
	_drip[k] = float(_drip[k]) - dt
	if float(_drip[k]) <= 0.0:
		var age := float(t.age)
		var push := maxf(0.0, 1.0 - age / 2.6)
		_drip[k] = 0.022 if push > 0.0 else 0.38
		if push > 0.0 and sin(age * 13.0) < -0.35:
			return
		var side := knee.basis.x.normalized()
		for i in (2 if push > 0.4 else 1):
			_drops.append({"at": knee * Vector3(0.05, -0.30, 0.22), "fly": (out * 3.4 + side * _dice.randf_range(-0.7, 0.7) + Vector3.UP * 2.6) * push * _dice.randf_range(0.8, 1.15) + Vector3(_dice.randfn(), 0.0, _dice.randfn()) * 0.18,
				"size": _dice.randf_range(0.022, 0.045)})


func _oil(dt: float) -> void:
	for d: Dictionary in _drops.duplicate():
		d.fly = (d.fly as Vector3) + Vector3.DOWN * GRAVITY * dt
		d.at = (d.at as Vector3) + (d.fly as Vector3) * dt
		if (d.at as Vector3).y <= 0.02:
			_drops.erase(d)
			_spill(d.at, float(d.size))
			continue
		var fly: Vector3 = d.fly
		_put(d.at, (d.at as Vector3) + fly.normalized() * clampf(fly.length() * 0.07, 0.05, 0.42), d.size, OIL)
	for s: Dictionary in _pools.duplicate():
		s.age = float(s.age) + dt
		if float(s.age) > 14.0:
			_pools.erase(s)
			continue
		s.wide = lerpf(s.wide, s.goal, 1.0 - exp(-dt * 3.0))
		fire.stain(s.at, s.wide, s.yaw, 0.86 * (1.0 - smoothstep(11.0, 14.0, float(s.age))))


## 近くに落ちた油は、1つの溜まりになって広がる
func _spill(at: Vector3, size: float) -> void:
	for s: Dictionary in _pools:
		if Vector2(at.x - s.at.x, at.z - s.at.z).length() < float(s.goal) + 0.35:
			s.goal = minf(float(s.goal) + size * 0.75, 0.80)
			s.age = minf(float(s.age), 6.0)
			return
	if _pools.size() < 9:
		_pools.append({"at": Vector3(at.x, 0.0, at.z), "wide": 0.04, "goal": 0.12 + size, "yaw": _dice.randf() * TAU, "age": 0.0})


func _fly(dt: float) -> void:
	for b: Dictionary in _bits.duplicate():
		b.left = float(b.left) - dt
		if float(b.left) <= 0.0:
			_bits.erase(b)
			continue
		var at: Vector3 = b.at
		if float(b.spin) > 0.0:
			b.fly = (b.fly as Vector3) + Vector3.DOWN * GRAVITY * dt
			at += (b.fly as Vector3) * dt
			b.turn = float(b.turn) + float(b.spin) * dt
			if at.y < 0.04 and (b.fly as Vector3).y < 0.0:
				at.y = 0.04
				if (b.fly as Vector3).y < -2.5:
					b.fly = Vector3(b.fly.x * 0.5, -float(b.fly.y) * 0.3, b.fly.z * 0.5)
				else:
					b.spin = 0.0
			b.at = at
		if _used < STICKS:
			var size: Vector3 = b.size * minf(1.0, float(b.left) * 3.0)
			_many.set_instance_transform(_used, Transform3D(Basis(b.axis, float(b.turn)) * Basis.from_scale(size), at))
			_many.set_instance_color(_used, b.tint)
			_used += 1


func _put(from: Vector3, to: Vector3, wide: float, tint: Color) -> void:
	var way := to - from
	var long := way.length()
	if _used >= STICKS or long < 0.002:
		return
	way /= long
	var x := (Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT).cross(way).normalized()
	_many.set_instance_transform(_used, Transform3D(Basis(x * wide, way.cross(x) * wide, way * long), from))
	_many.set_instance_color(_used, tint)
	_used += 1


func _show() -> void:
	if _many.visible_instance_count != _used:
		_many.visible_instance_count = _used
		(_many.get_meta(&"node") as Node3D).visible = _used > 0
