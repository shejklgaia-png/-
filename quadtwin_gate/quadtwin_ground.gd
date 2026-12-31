extends "res://scripts/bittaran_ground_fx.gd"
## 床を打った時の土煙、破片、衝撃波。見た目の決まりは docs/agent/RULES_EFFECTS_ja.md、部品はビットタラン戦の物をそのまま使う。
var _tones := [Color("#b4bcc2"), Color("#89939b"), Color("#626c75")]


func _init(wide: float, core: float, tones: Array = []) -> void:
	if not tones.is_empty():
		_tones = tones
	sole = Vector2(core, core)
	reach = Vector2(wide, wide)
	corner = wide


## 土煙の色は、その場(高架空路)の床に合わせる。衝撃波の白い縁は決まりの色のまま
func _ready() -> void:
	super._ready()
	_dust_paint.set_shader_parameter("lit", _tones[0])
	_dust_paint.set_shader_parameter("mid", _tones[1])
	_dust_paint.set_shader_parameter("dark", _tones[2])


func strike(at: Vector3) -> void:
	emit_stomp(Transform3D(Basis(), at))


## 当たりの無い着地。白い縁は出さない
func thud(at: Vector3, size: float) -> void:
	emit_footstep(at, Vector2(0.75, 0.75) * size, 0.7 + 0.5 * size)


func dust(at: Vector3, size: float, way: Vector3, high: float = 0.10) -> void:
	for i in ceili(5.0 * size):
		var stray := Vector3(_dice.randf_range(-0.4, 0.4), 0.0, _dice.randf_range(-0.4, 0.4)) * size
		_puff(Vector3(at.x, high, at.z) + stray, way * _dice.randf_range(0.8, 2.6) + stray * 2.2, 0.15,
			_dice.randf_range(0.22, 0.46) * (0.6 + 0.5 * size), _dice.randf_range(0.34, 0.66))


## 砲の煙。砲口から前へ吹き、すぐ流れて消える
func smoke(at: Vector3, way: Vector3, size: float, count: int) -> void:
	for i in count:
		var stray := Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn()) * 0.16 * size
		_puff(at + way * _dice.randf_range(0.0, 1.1) * size + stray, way * _dice.randf_range(1.0, 9.0) * size + stray * 9.0,
			_dice.randf_range(0.1, 0.6), _dice.randf_range(0.26, 0.62) * size, _dice.randf_range(0.30, 0.85), _dice.randf_range(0.0, 0.05))


func sweep(at: Vector3) -> void:
	_trace_sweep(at)


func end_sweep() -> void:
	_end_sweep()


## 胴の縁から吹き出す蒸気。横へ低く流れる
func jet(at: Vector3, way: Vector3, power: float) -> void:
	for i in 2:
		_puff(at + way * _dice.randf_range(0.0, 0.3), way * _dice.randf_range(2.0, 7.5) * power + Vector3.DOWN * 0.6, -0.1,
			_dice.randf_range(0.36, 0.72) * (0.6 + 0.4 * power), _dice.randf_range(0.34, 0.72), _dice.randf_range(0.0, 0.06))


## 上へ立ちのぼる煙や蒸気。だんだん遅く、広がりながら消える
func plume(at: Vector3, way: Vector3, power: float) -> void:
	for i in ceili(3.0 + 3.0 * power):
		var stray := Vector3(_dice.randfn(), _dice.randfn() * 0.5, _dice.randfn()) * 0.16
		_puff(at + stray + way * _dice.randf_range(0.0, 0.4), way * _dice.randf_range(2.6, 6.0) * (0.6 + 0.6 * power) + stray * 3.0, 0.5,
			_dice.randf_range(0.34, 0.62) * (0.7 + 0.5 * power), _dice.randf_range(0.55, 1.05), _dice.randf_range(0.0, 0.10))


## 履帯が切れて、履板が飛び散る
func shatter(at: Vector3, way: Vector3) -> void:
	for i in 22:
		_chip(at, way * _dice.randf_range(0.5, 4.5) + Vector3(_dice.randfn(), 0.0, _dice.randfn()) * 1.8 + Vector3.UP * _dice.randf_range(2.0, 6.5), _dice.randf_range(0.12, 0.34))
	dust(at, 1.6, way)


## 胴が床へ落ちた
func collapse(at: Vector3, half: Vector2) -> void:
	emit_body_fall(at, half, 1.0)


## 空転する車輪が、床を削って後ろへ巻き上げる土煙。低く、長く流れる
func rooster(at: Vector3, way: Vector3, power: float) -> void:
	for i in 1 + int(power > 0.75):
		var stray := Vector3(_dice.randf_range(-0.35, 0.35), 0.0, _dice.randf_range(-0.2, 0.2))
		_puff(Vector3(at.x, 0.16, at.z) + stray, way * _dice.randf_range(3.0, 8.5) * power + stray * 1.6 + Vector3.UP * 0.5, 0.18,
			_dice.randf_range(0.30, 0.55) * (0.65 + 0.5 * power), _dice.randf_range(0.32, 0.62))
	if _dice.randf() < 0.25 * power:
		_chip(Vector3(at.x, 0.1, at.z), way * _dice.randf_range(4.0, 9.0) + Vector3.UP * _dice.randf_range(1.5, 4.0), _dice.randf_range(0.05, 0.13))


## 杭が床を割って飛ぶ、少しの破片
func shards(at: Vector3, count: int) -> void:
	for i in count:
		var a := _dice.randf() * TAU
		_chip(Vector3(at.x, 0.1, at.z), Vector3(sin(a), 0.0, cos(a)) * _dice.randf_range(1.2, 3.4) + Vector3.UP * _dice.randf_range(2.2, 5.0), _dice.randf_range(0.08, 0.22))


## 機関砲の着弾。床が割れて、土煙が細い柱になって跳ね上がる
func spout(at: Vector3, power: float) -> void:
	for i in 5:
		var up := 0.9 + 2.3 * i
		_puff(Vector3(at.x, 0.12, at.z) + Vector3(_dice.randf_range(-0.10, 0.10), 0.0, _dice.randf_range(-0.10, 0.10)), Vector3(_dice.randfn() * 0.25, up * power, _dice.randfn() * 0.25), 0.1,
			(0.40 - 0.062 * i) * power * _dice.randf_range(0.85, 1.15), _dice.randf_range(0.50, 0.66))
	for i in 2:
		_chip(Vector3(at.x, 0.1, at.z), Vector3(_dice.randfn(), 0.0, _dice.randfn()) * 1.5 + Vector3.UP * _dice.randf_range(3.0, 6.5), _dice.randf_range(0.06, 0.15))
