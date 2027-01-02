extends "res://scripts/sera_battle_stage.gd"
## 旧防衛線の、砲座の跡。遠景と空は旧防衛線と同じで、床の1区画(24m)の模様だけを描き足す。
## どれも平たい絵で、当たりも高さも無い。床は今までと同じ1枚(描く回数は増えない)。色は地域の色から作る。
const Areas2 = preload("res://scripts/sera_battle_areas.gd")


static func build_for(battle: Node) -> Node3D:
	var scene: String = Areas2.scene_of(battle)
	if scene.is_empty():
		return null
	var stage: Node3D = load("res://renso_gate/renso_stage.gd").new()
	stage.build_scene(scene, Areas2.area("front"), Areas2.order_of(scene), battle.battle_lighting)
	return stage


## 遠くの区画には、板、わだち、着弾の穴だけを置く。細かい物は40mより近い区画だけ(三角形を減らす)
func _lay_ground() -> void:
	_flat([Vector2(-REACH, -REACH), Vector2(REACH, -REACH), Vector2(REACH, REACH), Vector2(-REACH, REACH)], area["ground"], 0.0)
	var keep := [_points, _colors, _order]
	_order = PackedInt32Array()
	_points = PackedVector3Array()
	_colors = PackedColorArray()
	_mark_plain()
	var plain := _points.size()
	var plain_indices := _order.size()
	_mark_fine()
	var tile := _points
	var paint := _colors
	var indices := _order
	_order = keep[2]
	_points = keep[0]
	_colors = keep[1]
	var span := int(REACH / TILE)
	for x in range(-span, span):
		for z in range(-span, span):
			var move := Vector3((float(x) + 0.5) * TILE, 0.0, (float(z) + 0.5) * TILE)
			var away := move.length()
			if away > 92.0:
				continue
			var count := tile.size() if away < 40.0 else plain
			var first := _points.size()
			var nindices := indices.size() if away < 40.0 else plain_indices
			for k in nindices:
				_order.append(first + indices[k])
			for i in count:
				_points.append(tile[i] + move)
			_colors.append_array(paint.slice(0, count))
	# 4mごとの線。動いた距離と間合いの目安なので、どの地域にも残す
	for n in range(-160, 161, 4):
		_strip(Vector2(float(n), -160.0), Vector2(float(n), 160.0), 0.034, area["line"], 0.007)
		_strip(Vector2(-160.0, float(n)), Vector2(160.0, float(n)), 0.034, area["line"], 0.007)


func _mark_plain() -> void:
	var ground: Color = area["ground"]
	var line: Color = area["line"]
	var pale: Color = ground.lerp(_tones[0], 0.52)
	_slabs(ground, line, pale)
	_ruts(Vector2(-7.4, 0.0), ground, line)
	for c: Array in [[Vector2(-2.6, 7.4), 1.9], [Vector2(9.2, 7.2), 1.25], [Vector2(-3.4, -8.6), 1.1]]:
		_crater(c[0], c[1], ground, line, pale)


func _mark_fine() -> void:
	var ground: Color = area["ground"]
	var line: Color = area["line"]
	var pale: Color = ground.lerp(_tones[0], 0.52)
	for side in [-1.35, 1.35]:                  # 履板の横すじ
		for n in 24:
			_strip(Vector2(-7.4 + side - 0.42, -11.75 + 1.0 * n), Vector2(-7.4 + side + 0.42, -11.5 + 1.0 * n), 0.30, line, 0.0060)
	_emplacement(Vector2(4.0, -3.4), ground, line)
	for c: Array in [[Vector2(-10.6, 2.0), 0.8], [Vector2(2.7, 4.9), 0.62]]:
		_crater(c[0], c[1], ground, line, pale)
	_sandbags(Vector2(4.0, -3.4), 7.3, 205.0, 268.0, line)
	_sandbags(Vector2(4.0, -3.4), 7.3, 20.0, 78.0, line)
	_sandbags(Vector2(4.0, -3.4), 7.3, 118.0, 150.0, line)
	for c: Array in [[Vector2(0.4, 1.2), 0.5, 4.6], [Vector2(6.6, 10.6), 3.6, 3.6], [Vector2(-10.8, -9.6), 1.0, 3.4], [Vector2(10.8, -9.0), 2.2, 3.2]]:
		_crack(c[0], c[1], c[2], line)
	_shells(Vector2(0.9, 3.4), 9, line)
	_shells(Vector2(7.6, -0.4), 7, line)
	for i in 26:                                # 欠けたコンクリートの破片
		_blot(_anywhere(1.0), _pick(0.07, 0.24), pale.lerp(ground, _pick(0.0, 0.5)), 0.0125, _pick(0.5, 0.9), 5)


## 打ち継いだコンクリートの板。1枚ずつ明るさが違い、継ぎ目は暗く、片側の角だけ明るい
func _slabs(ground: Color, line: Color, pale: Color) -> void:
	var shade := [0.42, -0.30, 0.14, -0.05, 0.62, -0.42, 0.26, -0.18, 0.06]
	for n in 9:
		var at := Vector2(float(n % 3) - 1.5, float(n / 3) - 1.5) * 8.0
		var k: float = shade[n]
		var tone := ground.lerp(pale, k * 0.80) if k > 0.0 else ground.lerp(line, -k * 1.0)
		_flat([at, at + Vector2(8, 0), at + Vector2(8, 8), at + Vector2(0, 8)], tone, 0.002)
		# 割れて色の変わった角
		if n % 2 == 0:
			_flat([at + Vector2(8, 8), at + Vector2(_pick(5.0, 6.6), 8), at + Vector2(_pick(6.4, 7.0), _pick(6.2, 7.0)), at + Vector2(8, _pick(5.0, 6.4))], tone.lerp(line, 0.34), 0.0032)
		# 雨だれの染み
		_blot(at + Vector2(_pick(2.0, 6.0), _pick(2.0, 6.0)), _pick(0.9, 2.2), tone.lerp(line, _pick(0.10, 0.24)), 0.0034, _pick(0.35, 0.8), 9)
	for x in 3:
		var v := (float(x) - 1.5) * 8.0
		_strip(Vector2(v, -12.0), Vector2(v, 12.0), 0.15, line, 0.0074)
		_strip(Vector2(-12.0, v), Vector2(12.0, v), 0.15, line, 0.0074)
		_strip(Vector2(v + 0.13, -12.0), Vector2(v + 0.13, 12.0), 0.07, pale, 0.0072)
		_strip(Vector2(-12.0, v + 0.13), Vector2(12.0, v + 0.13), 0.07, pale, 0.0072)


## 重い車両のわだち。左右2本の帯(履板の横すじは近い区画だけ)
func _ruts(at: Vector2, ground: Color, line: Color) -> void:
	for side in [-1.35, 1.35]:
		var x: float = at.x + side
		_strip(Vector2(x, -12.0), Vector2(x, 12.0), 0.98, ground.lerp(line, 0.42), 0.0052)


## 砲を据えていた跡。塗りのはげた目盛りの環と、アンカーの丸い座
func _emplacement(at: Vector2, ground: Color, line: Color) -> void:
	var paint: Color = ground.lerp(area["glow"], 0.34)
	for i in 40:
		if i % 9 == 4 or i % 13 == 7:
			continue
		_wedge(at, 5.35, 5.55, 9.0 * i, 9.0 * i + 9.0, paint.lerp(ground, _pick(0.0, 0.45)), 0.0092)
	for i in 24:
		var long := 0.75 if i % 6 == 0 else 0.36
		_wedge(at, 5.55, 5.55 + long, 15.0 * i - 0.9, 15.0 * i + 0.9, paint, 0.0092)
	_disk(at, 2.5, 18, ground.lerp(line, 0.55), 0.0086)
	_disk(at, 2.15, 18, ground.lerp(line, 0.20), 0.0090)
	for i in 8:
		var bolt := at + Vector2.from_angle(TAU * i / 8.0) * 2.32
		_disk(bolt, 0.15, 6, line, 0.0096)


func _wedge(at: Vector2, near: float, far: float, from: float, to: float, tone: Color, height: float) -> void:
	var a := Vector2.from_angle(deg_to_rad(from))
	var b := Vector2.from_angle(deg_to_rad(to))
	_flat([at + a * near, at + a * far, at + b * far, at + b * near], tone, height)


func _disk(at: Vector2, size: float, sides: int, tone: Color, height: float) -> void:
	var ring := []
	for i in sides:
		ring.append(at + Vector2.from_angle(TAU * i / sides) * size)
	_flat(ring, tone, height)


## 砲弾の跡。外へ散った土、めくれた縁、暗い底、焦げの筋
func _crater(at: Vector2, size: float, ground: Color, line: Color, pale: Color) -> void:
	for i in 9:
		var way := Vector2.from_angle(TAU * (i + _pick(0.0, 0.7)) / 9.0)
		var wide := way.orthogonal() * size * _pick(0.10, 0.20)
		_flat([at + way * size * 0.9 + wide, at + way * size * _pick(1.7, 2.6), at + way * size * 0.9 - wide], ground.lerp(line, 0.60), 0.0100)
	_blot(at, size * 1.34, ground.lerp(pale, 0.85), 0.0104, 1.0, 11)
	_blot(at, size * 1.02, ground.lerp(line, 0.72), 0.0126, 1.0, 11)
	_blot(at + Vector2(0.06, 0.10) * size, size * 0.66, line.darkened(0.30), 0.0148, 1.0, 9)


## 崩れて平たくなった土のうの列。1つずつ、暗い影、明るい上の面、縫い目としぼった口
func _sandbags(at: Vector2, far: float, from: float, to: float, line: Color) -> void:
	var count := int(deg_to_rad(to - from) * far / 0.60)
	for row in 2:
		for i in count:
			if row == 1 and i % 5 == 3:
				continue
			var a := deg_to_rad(lerpf(from, to, (i + 0.5 * row) / count))
			var spot := at + Vector2.from_angle(a) * (far + 0.34 * row + _pick(-0.04, 0.04))
			var turn := a + PI * 0.5 + _pick(-0.16, 0.16)
			var tone: Color = _tones[1].lerp(_tones[0], _pick(0.0, 0.5)).lerp(area["ground"], 0.30)
			var up := 0.0116 + 0.0014 * row
			_bag(spot + Vector2(0.04, 0.08), turn, 0.36, 0.23, line, up)
			_bag(spot, turn, 0.32, 0.18, tone.lerp(line, 0.30), up + 0.0004)
			_bag(spot - Vector2(0.02, 0.04), turn, 0.27, 0.12, tone, up + 0.0008)
			var way := Vector2.from_angle(turn)
			_strip(spot + way * 0.30, spot + way * 0.40, 0.09, tone.lerp(line, 0.30), up + 0.0004)


func _bag(at: Vector2, turn: float, long: float, wide: float, tone: Color, height: float) -> void:
	var ring := []
	for p: Vector2 in [Vector2(-1, -0.45), Vector2(-0.8, -0.95), Vector2(0.8, -0.95), Vector2(1, -0.45), Vector2(1, 0.45), Vector2(0.8, 0.95), Vector2(-0.8, 0.95), Vector2(-1, 0.45)]:
		ring.append(at + (p * Vector2(long, wide)).rotated(turn))
	_flat(ring, tone, height)


## コンクリートのひび。折れながら細くなる
func _crack(at: Vector2, turn: float, long: float, line: Color) -> void:
	var spot := at
	for i in 5:
		var next := spot + Vector2.from_angle(turn) * long * _pick(0.16, 0.26)
		_strip(spot, next, 0.10 - 0.017 * i, line, 0.0078)
		if i == 1 or i == 2:
			_strip(next, next + Vector2.from_angle(turn + (0.9 if i == 1 else -0.8)) * long * 0.20, 0.045, line, 0.0078)
		spot = next
		turn += _pick(-0.6, 0.6)


## 散らばった空の薬きょう
func _shells(at: Vector2, count: int, line: Color) -> void:
	for i in count:
		var spot := at + Vector2.from_angle(_pick(0.0, TAU)) * _pick(0.2, 1.5)
		var way := Vector2.from_angle(_pick(0.0, TAU)) * 0.21
		_strip(spot - way + Vector2(0.03, 0.05), spot + way + Vector2(0.03, 0.05), 0.15, line, 0.0126)
		_strip(spot - way, spot + way, 0.11, (_tones[3] as Color).lerp(area["glow"], 0.25).lerp(area["ground"], 0.30), 0.0130)
