extends MultiMeshInstance3D
## 戦場の床に、始めから散らばっている鉄片。渦の技では、まわりの鉄片が震え、引きずられて集まり、鉄の柱になって回る。
## 渦が消えると、ばらけて落ち、落ちた所が新しい置き場所になる。だから、集めた所の床は鉄片が減る。
## 形はカイト戦の鉄片と同じ物。毎コマの動きは downburst_scrap.gdshader が計算し、全部まとめて1回で描く。
const PIECE := preload("res://kite_gate/wind_strips.tscn")
const PAINT := preload("res://downburst_gate/downburst_scrap.gdshader")
const RIM := preload("res://downburst_gate/downburst_scrap_rim.gdshader")
const COUNT := 420
const TAKE := 135                # 渦1つが集める数
const TILE := 24.0
const SETTLE := 1.9              # 崩れ始めてから、床で止まるまで
const COLUMNS := 3
var columns: Array[Dictionary] = []
var shake := Vector3.ZERO        # 風で震える所と強さ
var _paint := ShaderMaterial.new()
var _rim := ShaderMaterial.new()
var _at := PackedVector2Array()
var _owner := PackedInt32Array()
var _order := PackedFloat32Array()
var _held := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
var _dice := RandomNumberGenerator.new()      # 見た目だけの乱数。技を選ぶ乱数を進めない
var _clock := 0.0


func _init() -> void:
	name = "DownburstScrap"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_meta(&"sera_no_view_edges", true)
	_dice.seed = 20261231
	var sample := PIECE.instantiate()
	var source := sample.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	# 塗りの色は1枚ずつ変えるので、形の側の色は外す(残すと、係の番号と掛け合わさる)
	var arrays := source.mesh.surface_get_arrays(0)
	arrays[Mesh.ARRAY_COLOR] = null
	var bare := ArrayMesh.new()
	bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	multimesh.mesh = bare
	multimesh.instance_count = COUNT
	sample.free()
	_paint.shader = PAINT
	material_override = _paint
	_rim.shader = RIM
	_paint.next_pass = _rim
	_tell("tile", TILE)
	# 吹き寄せられた固まりを作り、間は空ける。固まりごとに、数と広がりが違う
	var heaps: Array[Vector3] = []
	for k in 24:
		heaps.append(Vector3(_dice.randf() * TILE, _dice.randf() * TILE, _dice.randf_range(0.7, 2.6)))
	for i in COUNT:
		if i % 10 < 4:
			_at.append(Vector2(_dice.randf(), _dice.randf()) * TILE)
		else:
			var heap := heaps[int(pow(_dice.randf(), 1.25) * heaps.size())]
			_at.append((Vector2(heap.x, heap.y) + Vector2(_dice.randfn() * 1.5, _dice.randfn() * 0.7).rotated(heap.z * 2.4) * heap.z).posmod(TILE))
		_owner.append(-1)
		_order.append(0.0)
		var big := _dice.randf()
		multimesh.set_instance_custom_data(i, Color(_dice.randf(), 0.24 + 0.17 * _dice.randf() if big < 0.62 else (0.46 + 0.22 * _dice.randf() if big < 0.93 else 0.90 + 0.45 * _dice.randf()), _dice.randf(), _dice.randf()))
		_write(i, false)


func _tell(key: String, value: Variant) -> void:
	_paint.set_shader_parameter(key, value)
	_rim.set_shader_parameter(key, value)


func _write(i: int, falling: bool) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(_at[i].x, 0.0, _at[i].y)))
	multimesh.set_instance_color(i, Color(0.2 * (_owner[i] + 1), _order[i], 1.0 if falling else 0.0, 1.0))


## 相手のそばで一番近い繰り返しの場所
static func _near(p: Vector2, centre: Vector2) -> Vector2:
	return centre + Vector2(fposmod(p.x - centre.x + TILE * 0.5, TILE) - TILE * 0.5, fposmod(p.y - centre.y + TILE * 0.5, TILE) - TILE * 0.5)


## at のまわりの鉄片を集め始める。空きが無ければ -1
func gather(at: Vector3) -> int:
	var slot := -1
	for k in COLUMNS:
		if not columns.any(func(c: Dictionary) -> bool: return c.slot == k):
			slot = k
			break
	if slot < 0:
		return -1
	var spot := Vector2(at.x, at.z)
	var free: Array = []
	for i in COUNT:
		if _owner[i] < 0:
			var p := _near(_at[i], spot)
			free.append([p.distance_to(spot), i, p])
	free.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var kept: Array[int] = []
	for n in mini(TAKE, free.size()):
		var i: int = free[n][1]
		_at[i] = free[n][2]
		_owner[i] = slot
		_order[i] = float(n) / TAKE
		_write(i, false)
		kept.append(i)
	columns.append({"slot": slot, "at": spot, "age": 0.0, "end": -1.0, "kept": kept})
	return slot


func move(slot: int, at: Vector3) -> void:
	for c in columns:
		if c.slot == slot and float(c.end) < 0.0:
			c.at = Vector2(at.x, at.z)


## 渦を崩す。鉄片は、まわりへばらけて落ちる
func scatter(slot: int) -> void:
	for c in columns:
		if c.slot == slot and float(c.end) < 0.0:
			c.end = 0.0
			for i: int in c.kept:
				var a := _dice.randf() * TAU
				_at[i] = (c.at as Vector2) + Vector2(cos(a), sin(a)) * (0.5 + 4.6 * sqrt(_dice.randf()))
				_write(i, true)


func scatter_all() -> void:
	for k in COLUMNS:
		scatter(k)


## 描くコマごとに1回
func draw(dt: float, centre: Vector3) -> void:
	_clock = fposmod(_clock + dt, 100.0)
	for n in range(columns.size() - 1, -1, -1):
		var c := columns[n]
		c.age = float(c.age) + dt
		if float(c.end) >= 0.0:
			c.end = float(c.end) + dt
			if float(c.end) > SETTLE:
				for i: int in c.kept:
					_owner[i] = -1
					_write(i, false)
				columns.remove_at(n)
				continue
		_held[c.slot] = Vector4(c.at.x, c.at.y, c.age, c.end)
	custom_aabb = AABB(Vector3(centre.x - TILE, -1.0, centre.z - TILE), Vector3(TILE * 2.0, 9.0, TILE * 2.0))
	_tell("centre", Vector3(centre.x, 0.0, centre.z))
	_tell("clock", _clock)
	_tell("shake", shake)
	if not columns.is_empty():
		_tell("column", _held)
