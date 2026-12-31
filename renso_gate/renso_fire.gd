extends Node3D
## ドレッドノートの弾、子機の光、砲口の火、床の影、音。弾と光は1回、砲弾は1回、影は1回の描画にまとめる。
## 床に範囲は描かない。当たるのは、見えている弾と光そのものと、砲弾がはじけた周り(白い縁の衝撃波の内側)だけ。
const Ground = preload("res://renso_gate/renso_ground.gd")
const Order = preload("res://scripts/render_order_policy.gd")
const STREAK := preload("res://renso_gate/renso_streak.gdshader")
const SHADE := preload("res://renso_gate/renso_shade.gdshader")
const SOUND := "res://renso_gate/sound/%s.ogg"
const SOUNDS := {"cannon": -1.0, "light": -5.0, "gun": -13.0, "mortar": -5.0, "blast": -4.0, "stomp": -3.0, "step": -11.0, "spade": -5.0, "sweep": -7.0, "latch": -9.0,
	"load": -8.0, "servo": -16.0, "launch": -12.0, "charge": -14.0, "beam": -11.0, "whistle": -15.0, "steam": -7.0, "crash": -1.0}
const VOICES := 14
const RADIUS := 0.29            # 自機の体
const STREAKS := 112
const SHELLS := 12
const SHADES := 24
const AMBER := Color(1.0, 0.62, 0.16)
const HOT := Color(1.0, 0.80, 0.42)
const GRAVITY := 22.0
## 床を打つ当たりの大きさごとの、衝撃波の係。[届く半径, 打つ物の半径, 数]
const WAVES := {"small": [0.95, 0.32, 2], "lob": [1.35, 0.40, 3], "shell": [1.7, 0.45, 3], "big": [2.6, 0.80, 1]}

var hits: Array[Dictionary] = []     # このコマに自機へ当たった物
var jolts: Array[Array] = []         # 縦揺れ [所, 強さ]
var _streaks: MultiMesh
var _shells: MultiMesh
var _shades: MultiMesh
var _live: Array[Dictionary] = []    # 飛んでいる砲弾
var _glow: Array[Dictionary] = []    # 消えていく光と火
var _waves: Array[Dictionary] = []
var _pool := {}
var _next := {}
var dust: Node3D                     # 当たりの無い土煙と砲煙
var steam: Node3D                    # 放熱の白い蒸気
var soot: Node3D                     # 撃破の黒い煙
var _voices: Array[AudioStreamPlayer] = []
var _voice := 0
var _streams := {}
var _used := 0
var _shade_used := 0
var _was := [0, 0, 0]
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D) -> void:
	name = "RensoFire"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_streaks = _many("Streaks", _rod(), STREAK, STREAKS, true, Order.DEPTH_TESTED_EMISSIVE)
	_shades = _many("Shades", _disc(), SHADE, SHADES, false, 0)
	var steel := StandardMaterial3D.new()
	steel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steel.vertex_color_use_as_albedo = true
	steel.vertex_color_is_srgb = true
	_shells = _many("Shells", _bullet(), steel, SHELLS, false, 0)
	world.add_child(self)
	for key: String in WAVES:
		_pool[key] = []
		_next[key] = 0
		for i in int(WAVES[key][2]):
			var g := Ground.new(float(WAVES[key][0]) + RADIUS, WAVES[key][1])
			world.add_child(g)
			_pool[key].append(g)
	dust = Ground.new(1.0, 0.8)
	world.add_child(dust)
	steam = Ground.new(1.0, 0.8, [Color("#eef1f0"), Color("#c9d0d2"), Color("#97a1a6")])
	world.add_child(steam)
	soot = Ground.new(1.0, 0.8, [Color("#4a4846"), Color("#33322f"), Color("#201f1e")])
	world.add_child(soot)
	for key: String in SOUNDS:
		var path := SOUND % key
		if ResourceLoader.exists(path):
			_streams[key] = load(path)
	for i in VOICES:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)
	_rng.randomize()


func pools() -> Array:
	var all: Array = [self, dust, steam, soot]
	for key: String in _pool:
		all.append(_pool[key][0])
	return all


func seed_with(n: int) -> void:
	_rng.seed = n


func sound(key: String, shift: float = 0.0, pitch: float = 1.0) -> void:
	if not _streams.has(key):
		return
	var v := _voices[_voice]
	_voice = (_voice + 1) % VOICES
	v.stream = _streams[key]
	v.volume_db = float(SOUNDS[key]) + shift
	v.pitch_scale = pitch * _rng.randf_range(0.96, 1.04)
	v.play()


# --- 形 -------------------------------------------------------------------

func _many(key: String, mesh: Mesh, paint: Variant, size: int, custom: bool, order: int) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = custom
	many.mesh = mesh
	many.instance_count = size
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = key
	node.multimesh = many
	var ink: Material = paint if paint is Material else ShaderMaterial.new()
	if paint is Shader:
		(ink as ShaderMaterial).shader = paint
		ink.render_priority = order
		node.set_meta(&"sera_no_view_edges", true)
	node.material_override = ink
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 90, 400))
	node.visible = false
	add_child(node)
	many.set_meta(&"node", node)
	return many


func _rod() -> ArrayMesh:
	var p := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var o := PackedInt32Array()
	const SIDES := 8
	var rows := [0.0, 0.08, 0.25, 0.5, 0.75, 0.92, 1.0]
	for r in rows.size():
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			p.append(Vector3(cos(a), sin(a), rows[r])); n.append(Vector3(cos(a), sin(a), 0.0)); uv.append(Vector2(float(i) / SIDES, rows[r]))
			if r + 1 < rows.size() and i < SIDES:
				var k := r * (SIDES + 1) + i
				o.append_array([k, k + SIDES + 1, k + 1, k + 1, k + SIDES + 1, k + SIDES + 2])
	return _pack(p, n, uv, o)


func _disc() -> ArrayMesh:
	var p := PackedVector3Array([Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)])
	var n := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	return _pack(p, n, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), PackedInt32Array([0, 1, 2, 0, 2, 3]))


func _pack(p: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, o: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = o
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## 砲弾。前(+Z)が尖った鋼の弾。半径1で作り、弾の太さへ縮める
func _bullet() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 8
	var rows := [[0.0, -2.0], [0.9, -2.0], [1.0, -1.7], [1.0, 0.7], [0.72, 1.7], [0.0, 2.7]]
	for i in range(1, rows.size()):
		for k in SIDES:
			var shade := lerpf(0.42, 1.0, 0.5 + 0.5 * sin(TAU * (k + 0.5) / SIDES)) * (1.0 if i != 3 else 0.72)
			var tone := Color(0.55, 0.53, 0.50) * shade if i != 2 else Color(0.80, 0.56, 0.20) * shade
			st.set_color(Color(tone, 1.0))
			var q: Array[Vector3] = []
			for s: Array in [[rows[i - 1], k], [rows[i - 1], k + 1], [rows[i], k + 1], [rows[i], k]]:
				var a := TAU * int(s[1]) / SIDES
				q.append(Vector3(cos(a) * s[0][0], sin(a) * s[0][0], s[0][1]))
			for v: Vector3 in [q[0], q[2], q[1], q[0], q[3], q[2]]:
				st.add_vertex(v)
	return st.commit()


# --- 置く -----------------------------------------------------------------

static func _along(at: Vector3, way: Vector3, wide: float, long: float) -> Transform3D:
	var up := Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT
	var x := up.cross(way).normalized()
	return Transform3D(Basis(x * wide, way.cross(x) * wide, way * long), at)


## このコマだけの光の筋。後ろから前へ
func streak(from: Vector3, to: Vector3, wide: float, tint: Color, tail: float = 0.2, nose: float = 0.2, flow: float = 0.0, core: float = 0.6) -> void:
	var path := to - from
	var long := path.length()
	if _used >= STREAKS or long < 0.01 or tint.a <= 0.01:
		return
	_streaks.set_instance_transform(_used, _along(from, path / long, wide, long))
	_streaks.set_instance_color(_used, tint)
	_streaks.set_instance_custom_data(_used, Color(tail, nose, flow, core))
	_used += 1


## このコマだけの床の影
func shade(at: Vector3, yaw: float, half: Vector2, high: float) -> void:
	if _shade_used >= SHADES or high > 16.0:
		return
	_shades.set_instance_transform(_shade_used, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(half.x, 1.0, half.y)), Vector3(at.x, 0.014, at.z)))
	_shades.set_instance_color(_shade_used, Color(1, 1, 1, lerpf(0.42, 0.18, clampf(high / 8.0, 0.0, 1.0))))
	_shade_used += 1


func _show(many: MultiMesh, count: int) -> void:
	if many.visible_instance_count != count:
		many.visible_instance_count = count
		(many.get_meta(&"node") as Node3D).visible = count > 0


# --- 撃つ -----------------------------------------------------------------

## 砲口の火。前へ伸びる1本と、制退器から左右へ抜ける2本
func muzzle(at: Vector3, way: Vector3, size: float) -> void:
	var side := Vector3.UP.cross(way).normalized()
	for s: Array in [[way, 2.3, 0.40], [(side + way * 0.25).normalized(), 1.25, 0.24], [(-side + way * 0.25).normalized(), 1.25, 0.24], [(Vector3.UP * 0.9 + way * 0.5).normalized(), 0.8, 0.18]]:
		_glow.append({"kind": "flame", "at": at, "way": s[0], "long": float(s[1]) * size, "wide": float(s[2]) * size, "age": 0.0, "life": 0.13 if size > 0.5 else 0.06})
	if size > 0.5:
		dust.smoke(at, way, size * 0.62, 9)
		dust.smoke(at, side, size * 0.5, 4)
		dust.smoke(at, -side, size * 0.5, 4)


## まっすぐ飛ぶ砲弾。burst は床か体に当たってはじける大きさの名前(空なら、はじけない)
func shell(from: Vector3, way: Vector3, speed: float, size: float, damage: float, blow: bool, burst: String, burst_damage: float, tag: String) -> void:
	_live.append({"kind": "shell", "at": from, "way": way, "speed": speed, "size": size, "damage": damage, "blow": blow, "burst": burst, "burst_damage": burst_damage, "left": 70.0, "spent": false, "tag": tag})


## 高く撃ち上げて、決めた秒に決めた所へ落ちる砲弾
func lob(from: Vector3, way: Vector3, goal: Vector3, time: float, damage: float, tag: String) -> void:
	_live.append({"kind": "lob", "at": from, "way": way, "from": from, "goal": Vector3(goal.x, 0.0, goal.z), "time": time, "age": 0.0, "size": 0.17, "damage": damage, "tag": tag, "sung": false})


## 機銃の1発。見た目の筋だけ(当たりは撃つ側が線で調べる)
func tracer(from: Vector3, way: Vector3, reach: float) -> void:
	_glow.append({"kind": "tracer", "at": from, "way": way, "gone": 0.0, "reach": reach, "age": 0.0, "life": 0.6})


## 切れた油圧と電線の火花。重さで落ちる
func sparks(at: Vector3, way: Vector3, count: int) -> void:
	for i in count:
		var fly := way * _rng.randf_range(1.0, 4.5) + Vector3(_rng.randfn(), _rng.randf_range(0.2, 2.4), _rng.randfn()) * 1.5
		_glow.append({"kind": "spark", "at": at, "way": fly, "age": 0.0, "life": _rng.randf_range(0.30, 0.65)})


## 装甲が弾け飛ぶ瞬間の閃光。白い芯と、放射に走る光の針
func burst(at: Vector3, way: Vector3) -> void:
	_glow.append({"kind": "ball", "at": at, "way": Vector3.UP, "age": 0.0, "life": 0.17})
	for i in 11:
		var out := (Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() + way * 0.55).normalized()
		_glow.append({"kind": "flame", "at": at + out * 0.25, "way": out, "long": _rng.randf_range(1.8, 4.2), "wide": _rng.randf_range(0.20, 0.38), "age": 0.0, "life": _rng.randf_range(0.13, 0.22)})


## 床の油の溜まり。縁のはっきりした、形の崩れた円
func stain(at: Vector3, wide: float, yaw: float, deep: float) -> void:
	if _shade_used >= SHADES or deep <= 0.01:
		return
	_shades.set_instance_transform(_shade_used, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(wide * 1.25, 1.0, wide)), Vector3(at.x, 0.012, at.z)))
	_shades.set_instance_color(_shade_used, Color(0, 1, 1, deep))
	_shade_used += 1


## 子機の光。出た瞬間に先まで届き、細くなって消える
func beam(from: Vector3, to: Vector3, wide: float, life: float) -> void:
	_glow.append({"kind": "beam", "at": from, "to": to, "wide": wide, "age": 0.0, "life": life})


## 床を打つ当たり。見える衝撃波の縁が届いた所まで、0.13秒で広がる
func wave(at: Vector3, size: String, damage: float, blow: bool, tag: String, jolt: float = 1.0) -> void:
	var spot := Vector3(at.x, 0.0, at.z)
	var crew: Array = _pool[size]
	(crew[_next[size]] as Node3D).call("strike", spot)
	_next[size] = (int(_next[size]) + 1) % crew.size()
	jolts.append([spot, jolt])
	if damage > 0.0:
		_waves.append({"at": spot, "reach": float(WAVES[size][0]), "age": 0.0, "damage": damage, "blow": blow, "tag": tag})


func clear() -> void:
	_live.clear()
	_waves.clear()


## 空から落ちてくる弾。仮想プレイヤーが、見えている物として読む
func falling() -> Array[Dictionary]:
	return _live.filter(func(s: Dictionary) -> bool: return s.kind == "lob")


static func body_low(p: Vector3) -> Vector3:
	return p + Vector3.UP * 0.29


## 線分 a-b が、自機の体に radius まで近づくか
static func touches(a: Vector3, b: Vector3, player: Vector3, radius: float) -> bool:
	var near := Geometry3D.get_closest_points_between_segments(a, b, player + Vector3.UP * 0.29, player + Vector3.UP * 1.71)
	return near[0].distance_to(near[1]) <= radius + RADIUS


func hit(damage: float, way: Vector3, blow: bool, tag: String, light: bool = false) -> void:
	var push := Vector3(way.x, 0.0, way.z)
	hits.append({"damage": damage, "direction": push.normalized() if push.length_squared() > 0.0001 else Vector3.BACK, "blow": blow, "tag": tag, "light": light})


# --- 進める ---------------------------------------------------------------

func advance(dt: float, player: Vector3) -> void:
	var i := 0
	while i < _live.size():
		var s := _live[i]
		if (_fly(s, dt, player) if s.kind == "shell" else _fall(s, dt)):
			_live.remove_at(i)
		else:
			i += 1
	i = 0
	while i < _waves.size():
		var w := _waves[i]
		w.age = float(w.age) + dt
		var off := Vector3(player.x - w.at.x, 0.0, player.z - w.at.z)
		if player.y < 0.5 and off.length() <= float(w.reach) * clampf(float(w.age) / 0.13, 0.0, 1.0) + RADIUS:
			hit(w.damage, off, w.blow, w.tag)
			_waves.remove_at(i)
		elif float(w.age) > 0.17:
			_waves.remove_at(i)
		else:
			i += 1


func _fly(s: Dictionary, dt: float, player: Vector3) -> bool:
	var a: Vector3 = s.at
	var way: Vector3 = s.way
	var step := float(s.speed) * dt
	var b := a + way * step
	s.left = float(s.left) - step
	var ground := b.y <= 0.05 and way.y < -0.001
	if ground:
		b = a + way * maxf(0.0, (0.05 - a.y) / way.y)
	if not s.spent and touches(a, b, player, s.size):
		s.spent = true
		hit(s.damage, way, s.blow, s.tag)
		if s.burst != "":
			# 体に当たった砲弾は、その足元ではじける。二重には当てない
			wave(player, s.burst, 0.0, false, s.tag, 0.8)
			sound("blast")
		else:
			# 小さい砲弾は、当たった体の所ではじけて消える
			dust.smoke(player + Vector3.UP * 1.0, -way, 0.6, 9)
			sound("latch", 3.0, 0.8)
		return true
	s.at = b
	if ground:
		if s.burst != "":
			wave(b, s.burst, 0.0 if s.spent else float(s.burst_damage), s.blow, s.tag, 1.0)
			sound("blast")
		else:
			dust.thud(b, 0.7)
		return true
	return float(s.left) <= 0.0


## 上りは砲口の向きのまま見えなくなるまで。下りは真上より少し手前から、まっすぐ速く
func _fall(s: Dictionary, dt: float) -> bool:
	s.age = float(s.age) + dt
	var rest := float(s.time) - float(s.age)
	if rest <= 0.0:
		wave(s.goal, "lob", s.damage, false, s.tag, 0.8)
		sound("blast")
		return true
	if float(s.age) < 0.8:
		s.at = (s.at as Vector3) + (s.way as Vector3) * 46.0 * dt
	else:
		var back := (s.from as Vector3) - (s.goal as Vector3)
		var slope := (Vector3(back.x, 0.0, back.z).limit_length(1.0) * 0.28 + Vector3.UP).normalized()
		s.at = (s.goal as Vector3) + slope * (rest * 30.0 + rest * rest * 5.0)
		s.way = -slope
	if not s.sung and rest < 0.74:
		s.sung = true
		sound("whistle")
	return false


# --- 描く -----------------------------------------------------------------

## 1コマの始めに呼ぶ。この後に streak と shade を足し、commit で出す
func start_draw(dt: float) -> void:
	_used = 0
	_shade_used = 0
	for s in _live:
		var at: Vector3 = s.at
		var way: Vector3 = s.way
		var size := float(s.size)
		streak(at - way * size * (15.0 if s.kind == "shell" else 20.0), at - way * size * 0.5, size * 1.15, Color(AMBER, 0.75), 0.0, 1.0, 0.0, 0.55)
		if at.y < 16.0:
			shade(at, 0.0, Vector2(0.36, 0.36), at.y)
	var i := 0
	while i < _glow.size():
		var g := _glow[i]
		g.age = float(g.age) + dt
		var u := float(g.age) / float(g.life)
		if u >= 1.0:
			_glow.remove_at(i)
			continue
		i += 1
		match g.kind:
			"flame":
				var grow := 1.0 - pow(1.0 - minf(1.0, u * 2.2), 2.0)
				var from: Vector3 = g.at + (g.way as Vector3) * float(g.long) * u * 0.35
				streak(from, g.at + (g.way as Vector3) * float(g.long) * (0.35 + 0.75 * grow), float(g.wide) * (1.0 - u * 0.75), Color(HOT, 1.0 - u * u), 0.35, 0.0, 0.0, 0.8 - u * 0.5)
			"tracer":
				g.gone = float(g.gone) + 150.0 * dt
				if float(g.gone) >= float(g.reach):
					g.age = g.life
				var head: Vector3 = g.at + (g.way as Vector3) * float(g.gone)
				streak(head - (g.way as Vector3) * minf(2.8, float(g.gone)), head, 0.065, Color(HOT, 0.95), 0.0, 0.8, 0.0, 0.8)
			"ball":
				var big := (0.80 + 0.70 * minf(1.0, u * 4.0)) * sqrt(1.0 - u)
				streak((g.at as Vector3) + Vector3.DOWN * big, (g.at as Vector3) + Vector3.UP * big, big, Color(HOT, 1.0 - u * u * u * u), 0.0, 0.0, 0.0, 1.0)
			"spark":
				var fly: Vector3 = g.way
				g.at = (g.at as Vector3) + fly * dt
				g.way = fly + Vector3.DOWN * 14.0 * dt
				if (g.at as Vector3).y > 0.03:
					streak(g.at, (g.at as Vector3) + fly * 0.07, 0.075, Color(HOT if u < 0.4 else AMBER, 1.0 - u * u), 0.3, 0.6, 0.0, 0.8)
			"beam":
				var thin := 1.0 if u < 0.3 else 1.0 - (u - 0.3) / 0.7
				streak(g.at, g.to, float(g.wide) * 2.0 * thin, Color(AMBER, 0.42 * thin), 0.5, 0.6, 60.0, 0.0)
				streak(g.at, g.to, float(g.wide) * (0.35 + 0.65 * thin), Color(HOT, thin), 0.7, 0.7, 90.0, 0.8)


func commit() -> void:
	var n := 0
	for s in _live:
		if n < SHELLS:
			var way: Vector3 = s.way
			var x := (Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT).cross(way).normalized()
			_shells.set_instance_transform(n, Transform3D(Basis(x, way.cross(x), way) * Basis.from_scale(Vector3.ONE * float(s.size)), s.at))
			_shells.set_instance_color(n, Color.WHITE)
			n += 1
	_show(_streaks, _used)
	_show(_shades, _shade_used)
	_show(_shells, n)
