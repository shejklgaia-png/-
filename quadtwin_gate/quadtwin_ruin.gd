extends Node3D
## 撃破で、砲身と車輪がもげた根元に出る物。垂れて揺れる配線、滴って床に溜まる油、弾ける火花、短い炎。
## 配線と油は1つの筒を並べて1回で描く。火花と炎は fire の光の筋を借りる(太い光の帯は使わない)。
const ROOM := 120
const DARK := [Color("#1d1f22"), Color("#3a2a20"), Color("#2a2d31")]
const OIL := Color("#141210")
const FLAME := Color(1.0, 0.36, 0.06, 0.95)
var fire: Node3D
var _many: MultiMesh
var _node: MultiMeshInstance3D
var _cables: Array[Dictionary] = []
var _stumps: Array[Dictionary] = []      # {"at": 今の置き場所を返す関数, "way": 口の向き, "age", "wide"}
var _sparks: Array[Dictionary] = []
var _drops: Array[Dictionary] = []
var _pools: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _n := 0


func _ready() -> void:
	name = "QuadtwinRuin"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.seed = 5
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 7
	tube.rings = 0
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	_many = MultiMesh.new()
	_many.transform_format = MultiMesh.TRANSFORM_3D
	_many.use_colors = true
	_many.mesh = tube
	_many.instance_count = ROOM
	_many.visible_instance_count = 0
	_node = MultiMeshInstance3D.new()
	_node.multimesh = _many
	_node.material_override = paint
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 90, 400))
	_node.visible = false
	add_child(_node)


## もげた根元を1つ足す。at は今の置き場所(+Z が口の向き)を返す関数
func tear(at: Callable, wide: float, drip: bool) -> void:
	var here: Transform3D = at.call()
	_stumps.append({"at": at, "age": 0.0, "wide": wide, "drip": drip, "next": 0.0, "drop": 0.35})
	for i in 5:
		var a := TAU * (i + 0.3) / 5.0
		var root := Vector3(cos(a), sin(a), 0.0) * wide * _rng.randf_range(0.45, 0.8)
		var long := _rng.randf_range(0.4, 1.3)
		var links: Array[Vector3] = []
		for k in 6:
			links.append(here * (root + Vector3(cos(a) * 0.3, sin(a) * 0.3, 1.0) * long * k / 5.0))
		_cables.append({"stump": _stumps.size() - 1, "root": root, "long": long / 5.0, "at": links, "was": links.duplicate(), "thick": _rng.randf_range(0.018, 0.034), "tint": DARK[i % 3], "live": i < 2})
	burst(here.origin, here.basis.z, 30)


## 火花をまとめて弾く
func burst(at: Vector3, way: Vector3, count: int) -> void:
	if _sparks.size() <= 46:
		fire.sound("spark", -5.0 if count < 9 else 0.0)
	for i in count:
		if _sparks.size() > 46:
			return
		var v := (way.normalized() * _rng.randf_range(1.0, 6.5) + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 2.1 + Vector3.UP * 2.0)
		_sparks.append({"at": at, "v": v, "age": 0.0, "life": _rng.randf_range(0.25, 0.75), "hop": false})


func advance(dt: float) -> void:
	_n = 0
	if _stumps.is_empty():
		return
	for s in _stumps:
		_burn(s, dt)
	for c in _cables:
		_hang(c, dt)
	var i := 0
	while i < _sparks.size():
		var p := _sparks[i]
		p.age += dt
		if p.age >= p.life:
			_sparks.remove_at(i)
			continue
		i += 1
		p.v.y -= 15.0 * dt
		p.at += p.v * dt
		if p.at.y < 0.03 and p.v.y < 0.0:
			p.at.y = 0.03
			p.v = Vector3(p.v.x * 0.55, -p.v.y * 0.35, p.v.z * 0.55)
		var u: float = p.age / p.life
		fire.streak(p.at - (p.v as Vector3) * 0.035, p.at, 0.022, Color(fire.HOT if u < 0.5 else fire.AMBER, 1.0 - u * u), 0.1, 1.0, 0.0, 0.9 - 0.6 * u)
	i = 0
	while i < _drops.size():
		var d := _drops[i]
		d.v -= 14.0 * dt
		d.at.y += d.v * dt
		if d.at.y <= 0.02:
			_drops.remove_at(i)
			_spill(d.at)
			continue
		i += 1
		_put(d.at + Vector3(0, 0.07, 0), d.at - Vector3(0, 0.07, 0), 0.026, OIL)
	for q in _pools:
		q.now = move_toward(q.now, q.wide, dt * 0.30)
		if q.now > 0.03:
			_flat(q.at, q.now * q.long, q.now, q.turn, q.high)
	_show()


## 炎と火花と油。初めの1秒が強く、だんだん間があいて、3.5秒で炎は消える
func _burn(s: Dictionary, dt: float) -> void:
	s.age += dt
	var here: Transform3D = (s.at as Callable).call()
	var fade := clampf(1.0 - float(s.age) / 3.6, 0.0, 1.0)
	if fade > 0.12:
		for k in 5:
			var a := TAU * k / 5.0 + 0.6
			var root: Vector3 = here * (Vector3(cos(a), sin(a), -0.05) * float(s.wide) * 0.5)
			var beat := float(s.age) * (19.0 + 4.3 * k) + k * 2.1
			var lick := 0.5 + 0.3 * sin(beat) + 0.2 * sin(beat * 2.7 + 1.0)
			var long := (0.22 + 0.75 * lick) * fade * (1.35 if k == 2 else 1.0)
			var way := (Vector3.UP + here.basis.z.normalized() * 0.5 * fade + Vector3(sin(beat * 0.37), 0.0, cos(beat * 0.31 + k)) * 0.28).normalized()
			fire.streak(root, root + way * long, 0.095 * (0.5 + 0.5 * fade), FLAME, 0.9, 0.0, 9.0, 0.12)
			fire.streak(root, root + way * long * 0.55, 0.05 * (0.5 + 0.5 * fade), Color(fire.HOT, 0.95), 0.9, 0.0, 9.0, 0.45)
	s.next -= dt
	if s.next <= 0.0:
		s.next = _rng.randf_range(0.10, 0.28) + float(s.age) * 0.16
		if s.age < 6.0:
			burst(here.origin, here.basis.z, _rng.randi_range(3, 8))
	if s.drip:
		s.drop -= dt
		if s.drop <= 0.0 and s.age < 5.0:
			s.drop = 0.05 + float(s.age) * 0.035
			_drops.append({"at": here * Vector3(_rng.randf_range(-0.2, 0.2), -float(s.wide) * 0.6, 0.05), "v": 0.0})


## 油が床に落ちた所。近くにもう溜まりがあれば、それが広がる
func _spill(at: Vector3) -> void:
	for q in _pools:
		if Vector2(q.at.x - at.x, q.at.z - at.z).length() < 0.9 + float(q.wide) * 0.5:
			q.wide = minf(q.wide + 0.028, q.most)
			return
	if _pools.size() < 6:
		for k in 3:            # 重ならない大きさと向きの3枚で、いびつな形にする
			_pools.append({"at": Vector3(at.x + 0.22 * (k - 1), 0.0, at.z + _rng.randf_range(-0.16, 0.16)), "wide": 0.10 + 0.03 * k, "most": 0.42 - 0.07 * k, "now": 0.0, "long": _rng.randf_range(1.1, 1.6), "turn": _rng.randf() * PI, "high": 0.016 + 0.002 * k})


## 配線。根元だけ機体に付いて、残りは重さで垂れて揺れる。生きている線の先からは、時々火花が散る
func _hang(c: Dictionary, dt: float) -> void:
	var here: Transform3D = (_stumps[c.stump].at as Callable).call()
	var at: Array = c.at
	var was: Array = c.was
	at[0] = here * (c.root as Vector3)
	at[1] = here * ((c.root as Vector3) + Vector3((c.root as Vector3).x * 1.6, (c.root as Vector3).y * 1.6, 1.0).normalized() * float(c.long))
	for k in range(2, at.size()):
		var now: Vector3 = at[k]
		at[k] = now + (now - (was[k] as Vector3)).limit_length(0.25) * 0.965 + Vector3.DOWN * 17.0 * dt * dt
		was[k] = now
	for again in 3:
		for k in range(2, at.size()):
			var from: Vector3 = at[k - 1]
			var to: Vector3 = at[k]
			var off := to - from
			var d := off.length()
			if d < 0.0001:
				continue
			var fix := off * (1.0 - float(c.long) / d)
			if k == 2:
				at[k] = to - fix
			else:
				at[k - 1] = from + fix * 0.5
				at[k] = to - fix * 0.5
			at[k].y = maxf(at[k].y, 0.05)
	for k in range(1, at.size()):
		_put(at[k - 1], at[k], c.thick, c.tint)
	if c.live and _stumps[c.stump].age < 5.0 and _rng.randf() < dt * 2.2:
		burst(at[-1], (at[-1] as Vector3) - (at[-2] as Vector3), 4)


func _put(from: Vector3, to: Vector3, thick: float, tint: Color) -> void:
	var off := to - from
	var long := off.length()
	if _n >= ROOM or long < 0.001:
		return
	var y := off / long
	var x := (Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).cross(y).normalized()
	_many.set_instance_transform(_n, Transform3D(Basis(x * thick, off * 1.06, x.cross(y) * thick), (from + to) * 0.5))
	_many.set_instance_color(_n, tint)
	_n += 1


func _flat(at: Vector3, half_x: float, half_z: float, turn: float, high: float) -> void:
	if _n >= ROOM:
		return
	_many.set_instance_transform(_n, Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(half_x, 0.004, half_z)), Vector3(at.x, high, at.z)))
	_many.set_instance_color(_n, OIL)
	_n += 1


func _show() -> void:
	if _many.visible_instance_count != _n:
		_many.visible_instance_count = _n
		_node.visible = _n > 0
