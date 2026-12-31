extends Node3D
## ダウンバーストの風、噴流、弾、砲口の火、床の影、音。噴流、風の筋、渦、弾、影は、それぞれ1回の描画にまとめる。
## 床に範囲は描かない。風は筋と土ぼこりで向きと強さを見せ、当たるのは、見えている噴流、弾、衝撃波、渦だけ。
const Ground = preload("res://downburst_gate/downburst_ground.gd")
const Scrap = preload("res://downburst_gate/downburst_scrap.gd")
const Flags = preload("res://downburst_gate/downburst_flags.gd")
const Order = preload("res://scripts/render_order_policy.gd")
const STREAK := preload("res://downburst_gate/downburst_streak.gdshader")
const SHADE := preload("res://downburst_gate/downburst_shade.gdshader")
const JET := preload("res://downburst_gate/downburst_jet.gdshader")
const WIND := preload("res://downburst_gate/downburst_wind.gdshader")
const WHIRL := preload("res://downburst_gate/downburst_whirl.gdshader")
const SOUND := "res://downburst_gate/sound/%s.ogg"
const SOUNDS := {"cannon": -1.0, "gun": -13.0, "blast": -4.0, "stomp": -3.0, "burst": 0.0, "gust": -4.0, "latch": -9.0, "load": -8.0, "servo": -14.0,
	"spool": -9.0, "brake": -8.0, "ignite": -6.0, "whirl": -12.0, "crash": -1.0, "alarm": -14.0}
const LOOPS := {"hover": -17.0, "intake": -9.0, "scrap": -13.0}
const VOICES := 12
const RADIUS := 0.29            # 自機の体
const STREAKS := 128
const SHELLS := 6
const SPARKS := 84
const SHADES := 8
const RIBBONS := 54
const WHIRLS := 3
const COILS := 6               # 鉄片のすき間に見える、細い風の筋
const AMBER := Color(1.0, 0.62, 0.16)
const HOT := Color(1.0, 0.80, 0.42)
const SPARK := Color(1.0, 0.95, 0.74)
const BLUE := [[Color(0.10, 0.30, 0.79, 0.62), 1.10, 1.0], [Color(0.30, 0.65, 0.96, 0.86), 0.80, 0.80], [Color(0.83, 0.96, 1.0, 1.0), 0.46, 0.60]]
## 床を打つ当たりの大きさごとの、衝撃波の係。[届く半径, 打つ物の半径, 数]
const WAVES := {"shell": [1.7, 0.45, 2], "stomp": [2.3, 0.75, 2], "slam": [2.9, 0.9, 1], "land": [3.2, 1.6, 1], "ring": [8.6, 2.2, 1]}

var hits: Array[Dictionary] = []     # このコマに自機へ当たった物
var jolts: Array[Array] = []         # 縦揺れ [所, 強さ]
## 床に残った渦。[at, age, life, way]
var whirls: Array[Dictionary] = []
var _streaks: MultiMesh
var _shells: MultiMesh
var _shades: MultiMesh
var _jets: MultiMesh
var _ribbons: MultiMeshInstance3D
var _coils: MultiMesh
var flags: Flags                     # 風の向きを見せる吹き流し
var scrap: Scrap                     # 床の鉄片と、鉄片の渦
var _live: Array[Dictionary] = []    # 飛んでいる砲弾
var _glow: Array[Dictionary] = []    # 消えていく光と火
var _waves: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _pool := {}
var _next := {}
var dust: Node3D                     # 噴流が床を打つ土ぼこりと砲煙
var haze: Node3D                     # 風に流れる土ぼこり
var soot: Node3D                     # 撃破と故障の黒い煙
var _voices: Array[AudioStreamPlayer] = []
var _voice := 0
var _streams := {}
var _loops := {}
var _used := 0
var _shade_used := 0
var _clock := 0.0
var _flow := 0.0
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D) -> void:
	name = "DownburstAir"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_jets = _many("Jets", _tube(), JET, 9, true, Order.DEPTH_TESTED_EMISSIVE)
	_streaks = _many("Streaks", _rod(), STREAK, STREAKS, true, Order.DEPTH_TESTED_EMISSIVE)
	_shades = _many("Shades", _disc(), SHADE, SHADES, false, 0)
	_coils = _many("Whirls", _ribbon(26), WHIRL, WHIRLS * COILS, true, Order.DEPTH_TESTED_EMISSIVE)
	var strips := _many("Wind", _ribbon(8), WIND, RIBBONS, true, Order.DEPTH_TESTED_EMISSIVE)
	_ribbons = strips.get_meta(&"node")
	for i in RIBBONS:
		var h := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		strips.set_instance_transform(i, Transform3D.IDENTITY)
		strips.set_instance_color(i, Color.WHITE)
		strips.set_instance_custom_data(i, Color(h, fposmod(sin(i * 78.233) * 12543.123, 1.0), fposmod(i * 0.381966, 1.0), float(i) / RIBBONS))
	strips.visible_instance_count = RIBBONS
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
	scrap = Scrap.new()
	world.add_child(scrap)
	flags = Flags.new()
	world.add_child(flags)
	dust = Ground.new(1.0, 0.8)
	world.add_child(dust)
	haze = Ground.new(1.0, 0.8)
	world.add_child(haze)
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
	for key: String in LOOPS:
		var path := SOUND % key
		if ResourceLoader.exists(path):
			var v := AudioStreamPlayer.new()
			v.stream = load(path)
			v.volume_db = -60.0
			v.finished.connect(v.play.bind(0.0))
			add_child(v)
			_loops[key] = v
	_rng.randomize()


func pools() -> Array:
	var all: Array = [self, scrap, dust, haze, soot]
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


## 鳴り続ける音の大きさ(0〜1)と高さ
func hum(key: String, level: float, pitch: float) -> void:
	if not _loops.has(key):
		return
	var v: AudioStreamPlayer = _loops[key]
	if level > 0.02 and not v.playing:
		v.play()
	elif level <= 0.02 and v.playing:
		v.stop()
	v.volume_db = float(LOOPS[key]) + linear_to_db(clampf(level, 0.02, 1.4))
	v.pitch_scale = clampf(pitch, 0.4, 2.0)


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


## 噴流の筒。長さ1、半径1
func _tube() -> ArrayMesh:
	var p := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var o := PackedInt32Array()
	const SIDES := 24
	const ROWS := 12
	for r in ROWS + 1:
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			var z := float(r) / ROWS
			p.append(Vector3(cos(a), sin(a), z)); n.append(Vector3(cos(a), sin(a), 0.0)); uv.append(Vector2(float(i) / SIDES, z))
			if r < ROWS and i < SIDES:
				var k := r * (SIDES + 1) + i
				o.append_array([k, k + SIDES + 1, k + 1, k + 1, k + SIDES + 1, k + SIDES + 2])
	return _pack(p, n, uv, o)


## 帯。形は塗りの計算で決める
func _ribbon(rows: int) -> ArrayMesh:
	var p := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var o := PackedInt32Array()
	for r in rows + 1:
		for i in 2:
			p.append(Vector3(i, 0, float(r) / rows)); n.append(Vector3.UP); uv.append(Vector2(i, float(r) / rows))
		if r < rows:
			var k := r * 2
			o.append_array([k, k + 1, k + 2, k + 2, k + 1, k + 3])
	return _pack(p, n, uv, o)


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


## 噴流。power 0 で消える。i は 0 左の足元、1 右の足元、2 腹の炉
func jet(i: int, from: Transform3D, power: float, wide: float) -> void:
	var way := -from.basis.y.normalized()
	var up := Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT
	var x := up.cross(way).normalized()
	for k in 3:
		var long := (0.8 + 4.8 * maxf(0.0, power - 0.15)) * float(BLUE[k][2]) * minf(1.0, power * 3.0)
		var r := wide * lerpf(0.60, 0.86, clampf(power, 0.0, 1.0)) * float(BLUE[k][1])
		var at := i + k * 3
		if power < 0.03:
			r = 0.0001
		_jets.set_instance_transform(at, Transform3D(Basis(x * r, way.cross(x) * r, way * maxf(long, 0.001)), from.origin))
		_jets.set_instance_color(at, BLUE[k][0])
		_jets.set_instance_custom_data(at, Color(5.0, 0.36, 0.55, clampf(power - 0.5, 0.0, 1.0) * 0.40))
	_show(_jets, 9)


## 巨大送風機の風。power は + で吸う、- で吹く
func wind(mouth: Transform3D, power: float, far: float, dt: float) -> void:
	_flow = fposmod(_flow + dt * (0.35 + 1.25 * absf(power)), 1000.0)
	var node := _ribbons
	node.visible = absf(power) > 0.05
	if not node.visible:
		return
	var paint: ShaderMaterial = node.material_override
	paint.set_shader_parameter("mouth", mouth.origin)
	paint.set_shader_parameter("axis", mouth.basis.y.normalized())
	paint.set_shader_parameter("across", mouth.basis.x.normalized())
	paint.set_shader_parameter("upward", mouth.basis.z.normalized())
	paint.set_shader_parameter("power", power)
	paint.set_shader_parameter("flow", _flow)
	paint.set_shader_parameter("far", far)
	paint.set_shader_parameter("swirl", 0.06 if power > 0.0 else 0.15)
	paint.set_shader_parameter("bend", 0.075 * smoothstep(0.9, 0.5, -mouth.basis.y.normalized().y) if power > 0.0 else 0.0)


# --- 撃つ -----------------------------------------------------------------

## 砲口の火。前へ伸びる1本と、制退器から左右へ抜ける2本
func muzzle(at: Vector3, way: Vector3, size: float) -> void:
	var side := Vector3.UP.cross(way).normalized()
	for s: Array in [[way, 2.3, 0.40], [(side + way * 0.25).normalized(), 1.25, 0.24], [(-side + way * 0.25).normalized(), 1.25, 0.24], [(Vector3.UP * 0.9 + way * 0.5).normalized(), 0.8, 0.18]]:
		if size < 0.5 and s[0] != way:
			continue
		_glow.append({"kind": "flame", "at": at, "way": s[0], "long": float(s[1]) * size, "wide": float(s[2]) * size, "age": 0.0, "life": 0.13 if size > 0.5 else 0.06})
	if size > 0.5:
		dust.smoke(at, way, size * 0.62, 9)
		dust.smoke(at, side, size * 0.5, 4)
		dust.smoke(at, -side, size * 0.5, 4)


## まっすぐ飛ぶ砲弾。burst は床か体に当たってはじける大きさの名前(空なら、はじけない)
func shell(from: Vector3, way: Vector3, speed: float, size: float, damage: float, blow: bool, burst: String, burst_damage: float, tag: String) -> void:
	_live.append({"kind": "shell", "at": from, "way": way, "speed": speed, "size": size, "damage": damage, "blow": blow, "burst": burst, "burst_damage": burst_damage, "left": 70.0, "spent": false, "tag": tag})


## 機銃の1発。見た目の筋だけ(当たりは撃つ側が線で調べる)。床に着くと、火花と砂が跳ね上がる
func tracer(from: Vector3, way: Vector3, reach: float, gone := 0.0) -> void:
	_glow.append({"kind": "tracer", "at": from, "way": way, "gone": gone, "reach": reach, "age": 0.0, "life": 0.6})


## 回る砲の口の火。撃つたびに向きと長さが変わる。横へ薬莢が1つ飛ぶ
func flash(at: Vector3, way: Vector3) -> void:
	var side := Vector3.UP.cross(way).normalized()
	var up := way.cross(side)
	_glow.append({"kind": "flame", "at": at, "way": way, "long": _rng.randf_range(0.9, 1.7), "wide": _rng.randf_range(0.26, 0.38), "age": 0.0, "life": 0.05})
	var turn := _rng.randf() * TAU
	for k in 3:
		var a := turn + TAU * k / 3.0
		_glow.append({"kind": "flame", "at": at, "way": (side * cos(a) + up * sin(a) + way * 0.45).normalized(), "long": _rng.randf_range(0.35, 0.75), "wide": 0.13, "age": 0.0, "life": 0.05})
	if _sparks.size() < SPARKS:
		_sparks.append({"at": at - way * 1.5, "speed": side * _rng.randf_range(1.5, 3.0) + Vector3.UP * _rng.randf_range(1.0, 2.4), "age": 0.0, "life": 0.7, "wide": 0.05, "tint": AMBER})


## 弾が床に着いた所。火花が低く散り、砂が真上へ細く跳ねる
func spat(at: Vector3) -> void:
	sparks(at + Vector3.UP * 0.05, Vector3.UP * 0.8, 2)
	dust.spurt(at)


## 金属が裂けた所から飛ぶ火花。白に近い細い筋で、重さで落ち、床で一度跳ねる
func sparks(at: Vector3, way: Vector3, count: int) -> void:
	for i in count:
		if _sparks.size() >= SPARKS:
			_sparks.pop_front()
		var speed := (way + Vector3(_rng.randfn(), _rng.randfn() * 0.8, _rng.randfn()) * 0.55).normalized() * _rng.randf_range(3.0, 11.0)
		_sparks.append({"at": at, "speed": speed, "age": 0.0, "life": _rng.randf_range(0.25, 0.75), "wide": _rng.randf_range(0.05, 0.10)})


## 床を打つ当たり。見える衝撃波の縁が届いた所まで、0.13秒で広がる
func wave(at: Vector3, size: String, damage: float, blow: bool, tag: String, jolt: float = 1.0, eye: float = 0.0) -> void:
	var spot := Vector3(at.x, 0.0, at.z)
	var crew: Array = _pool[size]
	(crew[_next[size]] as Node3D).call("strike", spot)
	_next[size] = (int(_next[size]) + 1) % crew.size()
	jolts.append([spot, jolt])
	if damage > 0.0:
		_waves.append({"at": spot, "reach": float(WAVES[size][0]), "age": 0.0, "damage": damage, "blow": blow, "tag": tag, "eye": eye})


## 渦を置く。slot は、集まった鉄片の柱の番号
func whirl(at: Vector3, life: float, slot: int = -1) -> void:
	if whirls.size() < WHIRLS:
		whirls.append({"at": Vector3(at.x, 0.0, at.z), "age": 0.0, "life": life, "way": Vector3.ZERO, "cool": 0.0, "id": _rng.randi() % 9999, "slot": slot})


func clear() -> void:
	_live.clear()
	_waves.clear()
	for w in whirls:
		w.life = minf(w.life, float(w.age) + 0.4)


static func body_low(p: Vector3) -> Vector3:
	return p + Vector3.UP * 0.29


## 線分 a-b が、自機の体に radius まで近づくか
static func touches(a: Vector3, b: Vector3, player: Vector3, radius: float) -> bool:
	var near := Geometry3D.get_closest_points_between_segments(a, b, player + Vector3.UP * 0.29, player + Vector3.UP * 1.71)
	return near[0].distance_to(near[1]) <= radius + RADIUS


func hit(damage: float, way: Vector3, blow: bool, tag: String, light: bool = false) -> void:
	var push := Vector3(way.x, 0.0, way.z)
	hits.append({"damage": damage, "direction": push.normalized() if push.length_squared() > 0.0001 else Vector3.BACK, "blow": blow, "tag": tag, "light": light})


func advance(dt: float, player: Vector3) -> void:
	var i := 0
	while i < _live.size():
		var s := _live[i]
		if _fly(s, dt, player):
			_live.remove_at(i)
		else:
			i += 1
	i = 0
	while i < _waves.size():
		var w := _waves[i]
		w.age = float(w.age) + dt
		var off := Vector3(player.x - w.at.x, 0.0, player.z - w.at.z)
		# 台風の目: 輪の内側には当たらない
		if off.length() >= float(w.get("eye", 0.0)) and player.y < 0.5 and off.length() <= float(w.reach) * clampf(float(w.age) / 0.13, 0.0, 1.0) + RADIUS:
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


# --- 描く -----------------------------------------------------------------

## 1コマの始めに呼ぶ。この後に streak と shade を足し、commit で出す
func start_draw(dt: float) -> void:
	_used = 0
	_shade_used = 0
	_clock = fposmod(_clock + dt, 600.0)
	((_jets.get_meta(&"node") as MultiMeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("clock", _clock)
	_draw_whirls()
	for s in _live:
		var at: Vector3 = s.at
		var way: Vector3 = s.way
		var size := float(s.size)
		streak(at - way * size * 15.0, at - way * size * 0.5, size * 1.15, Color(AMBER, 0.75), 0.0, 1.0, 0.0, 0.55)
		if at.y < 16.0:
			shade(at, 0.0, Vector2(0.36, 0.36), at.y)
	_draw_sparks(dt)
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
				g.gone = float(g.gone) + 125.0 * dt
				if float(g.gone) >= float(g.reach):
					g.age = g.life
					spat((g.at as Vector3) + (g.way as Vector3) * float(g.reach))
				var head: Vector3 = g.at + (g.way as Vector3) * float(g.gone)
				streak(head - (g.way as Vector3) * minf(2.8, float(g.gone)), head, 0.085, Color(HOT, 0.98), 0.0, 0.8, 0.0, 0.85)


func _draw_sparks(dt: float) -> void:
	var i := 0
	while i < _sparks.size():
		var s := _sparks[i]
		s.age = float(s.age) + dt
		if float(s.age) >= float(s.life):
			_sparks.remove_at(i)
			continue
		i += 1
		var speed: Vector3 = s.speed
		speed.y -= 13.0 * dt
		var at: Vector3 = (s.at as Vector3) + speed * dt
		if at.y < 0.03:
			at.y = 0.03
			speed = Vector3(speed.x * 0.5, absf(speed.y) * 0.35, speed.z * 0.5)
		s.at = at
		s.speed = speed
		var fade := 1.0 - pow(float(s.age) / float(s.life), 2.0)
		streak(at - speed * 0.055, at, float(s.wide), Color(s.get("tint", SPARK), fade), 0.0, 0.7, 0.0, 0.9)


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


func _draw_whirls() -> void:
	var n := 0
	for w in whirls:
		var size := smoothstep(0.0, 0.9, float(w.age)) * smoothstep(0.0, 0.7, float(w.life) - float(w.age))
		if size <= 0.01:
			continue
		for i in COILS:
			var h := fposmod(sin(i * 12.9898 + 4.0) * 43758.5453, 1.0)
			_coils.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(1.0, 0.78, 1.0) * size), w.at))
			_coils.set_instance_color(n, Color.WHITE)
			_coils.set_instance_custom_data(n, Color((i + 0.5) / COILS, h, fposmod(i * 0.381966, 1.0), 0.16 + 0.12 * h))
			n += 1
		shade(w.at, 0.0, Vector2(1.5, 1.5) * size, 0.0)
	_show(_coils, n)
	if n > 0:
		((_coils.get_meta(&"node") as MultiMeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("clock", _clock)
