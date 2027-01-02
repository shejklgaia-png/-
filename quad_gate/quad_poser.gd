extends RefCounted
## クアッド2機の、式で作る動き。1つの動作は「時刻、値、つなぎ方」を並べた表で、待機の姿勢からのずれで書く。角度は度、長さはm。
##  o 車体のずれ / pitch 前へ伏せる / yaw 左へ向く / roll 左の脇が上がる(右へ傾く)
##  tur 砲塔(相手の方が0、左が正) / gp 主砲の下げ / slide 主砲の前後(負が後座) / vy 機銃の開き / vp 機銃の下げ / spin 機銃の回転(回) / vent 放熱ふた / fan 羽根(回)
##  FL FR RL RR 車輪のずれ / go 機体の進み(x 左、z 相手の方) / face 機体の向き(左回り)
## つなぎ方: io なめらか、in だんだん速く(落ちる、振り出す)、out だんだん遅く、whip 最後に一気、over 行き過ぎて戻る、ring 揺れて収まる、lin 一定
const Actor = preload("res://quad_gate/quad_actor.gd")
const WHEELS := ["FL", "FR", "RL", "RR"]
const SIDED := ["yaw", "roll", "tur", "face", "aside"]
var rest: Actor.Stance
## 左右を入れ替えて使う / 動きの正面を、機体の正面から90度ずつ回した向きにする(0 前、1 左、2 後ろ、3 右)
var flip := false
var quarter := 0
var _book := {}


func has(clip: String) -> bool:
	return _book.has(clip)


func length(clip: String) -> float:
	return float(_book[clip].time)


func add(clip: String, time: float, tracks: Dictionary) -> void:
	_book[clip] = {"time": time, "tracks": tracks}


static func ease_of(kind: String, u: float) -> float:
	match kind:
		"in": return u * u * u
		"in2": return u * u
		"out": return 1.0 - pow(1.0 - u, 3.0)
		"out2": return 1.0 - (1.0 - u) * (1.0 - u)
		"whip": return u * u * u * u * (5.0 - 4.0 * u)
		"over": return 1.0 + 2.9 * pow(u - 1.0, 3.0) + 1.9 * pow(u - 1.0, 2.0)
		"ring": return 1.0 - exp(-5.5 * u) * cos(u * 3.0 * PI) * (1.0 - u)
		"lin": return u
	return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)


static func sample(keys: Array, t: float) -> Variant:
	var first: Array = keys[0]
	if t <= float(first[0]):
		var zero: Variant = Vector3.ZERO if first[1] is Vector3 else 0.0
		return lerp(zero, first[1], ease_of(first[2] if first.size() > 2 else "io", clampf(t / maxf(0.0001, float(first[0])), 0.0, 1.0))) if float(first[0]) > 0.0 else first[1]
	for i in range(1, keys.size()):
		var b: Array = keys[i]
		if t < float(b[0]):
			var a: Array = keys[i - 1]
			return lerp(a[1], b[1], ease_of(b[2] if b.size() > 2 else "io", (t - float(a[0])) / (float(b[0]) - float(a[0]))))
	return keys[-1][1]


## 表でなく、時刻ごとに姿勢を返す関数で動かす(撃破)
func add_live(clip: String, time: float, by: Callable) -> void:
	_book[clip] = {"time": time, "tracks": {}, "by": by}


func number(clip: String, key: String, t: float) -> float:
	var tracks: Dictionary = _book[clip].tracks
	if not tracks.has(key):
		return 0.0
	return float(sample(tracks[key], t)) * (-1.0 if flip and key in SIDED else 1.0)


func place(clip: String, key: String, t: float) -> Vector3:
	var tracks: Dictionary = _book[clip].tracks
	if flip and key in WHEELS:
		key = key[0] + ("R" if key[1] == "L" else "L")
	if not tracks.has(key):
		return Vector3.ZERO
	var v: Vector3 = sample(tracks[key], t)
	return Vector3(-v.x, v.y, v.z) if flip else v


func read(clip: String, t: float) -> Actor.Stance:
	if _book[clip].has("by"):
		return _book[clip].by.call(t)
	var s := Actor.Stance.new()
	var q := Basis(Vector3.UP, quarter * PI * 0.5)
	var turn := Basis(Vector3.UP, deg_to_rad(number(clip, "yaw", t))) * Basis(Vector3.RIGHT, deg_to_rad(number(clip, "pitch", t))) * Basis(Vector3.BACK, deg_to_rad(number(clip, "roll", t)))
	turn = q * turn * q.inverse()
	s.hull = Transform3D(turn, Actor.MIDDLE + q * place(clip, "o", t) - turn * Actor.MIDDLE) * rest.hull
	s.turret = deg_to_rad(number(clip, "tur", t))
	s.lift = rest.lift
	s.slide = rest.slide + number(clip, "slide", t)
	s.guns[0] = Vector2(s.turret, rest.guns[0].y + deg_to_rad(number(clip, "gp", t)))
	for i in [1, 2]:
		s.guns[i] = Vector2(s.turret + deg_to_rad(number(clip, "vy", t)) * (1.0 if i == 1 else -1.0), rest.guns[i].y + deg_to_rad(number(clip, "vp", t)))
	var spin := TAU * number(clip, "spin", t)
	s.spin = Vector2(spin, -spin)
	s.fan = TAU * number(clip, "fan", t)
	var open := deg_to_rad(number(clip, "vent", t))
	for i in rest.trim.size():
		s.trim.append(rest.trim[i] if i == 0 else rest.trim[i] * Quaternion(Vector3.BACK, open if i % 2 == 1 else -open))
	s.hubs = rest.hubs.duplicate()
	s.bends = rest.bends.duplicate()
	for i in 4:
		# 動きの正面から見た車輪の並びを、機体の車輪へ移す
		var seat := rest.hubs[i]
		var local := q.inverse() * Vector3(signf(seat.x), 0.0, signf(seat.z))
		var key := ("F" if local.z > 0.0 else "R") + ("L" if local.x > 0.0 else "R")
		s.hubs[i] = seat + q * place(clip, key, t)
		s.hubs[i].y = maxf(s.hubs[i].y, rest.hubs[i].y)
	return s
