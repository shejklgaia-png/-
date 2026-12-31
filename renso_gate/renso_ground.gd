extends "res://scripts/bittaran_ground_fx.gd"
## 床を打った時の土煙、破片、衝撃波。見た目の決まりは docs/agent/RULES_EFFECTS_ja.md、部品はビットタラン戦の物をそのまま使う。
var _tones := [Color("#b8b299"), Color("#8e8a75"), Color("#67645a")]


func _init(wide: float, core: float, tones: Array = []) -> void:
	if not tones.is_empty():
		_tones = tones
	sole = Vector2(core, core)
	reach = Vector2(wide, wide)
	corner = wide


## 土煙の色は、その場(旧防衛線)の床に合わせる。衝撃波の白い縁は決まりの色のまま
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


## 壊れかけた所から、細く立つ煙
func wisp(at: Vector3, way: Vector3, size: float, count: int, late := 0.0) -> void:
	for i in count:
		var stray := Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn()) * 0.10 * (1.0 if count == 1 else 2.6)
		_puff(at + stray, way * _dice.randf_range(0.7, 1.2) + stray * 2.0, 0.7, _dice.randf_range(0.8, 1.2) * size, _dice.randf_range(0.7, 1.15), late + _dice.randf_range(0.0, 0.04))


## 鋤の刃が折れて飛び散る
func shatter(at: Vector3, way: Vector3) -> void:
	for i in 22:
		_chip(at, way * _dice.randf_range(0.5, 4.5) + Vector3(_dice.randfn(), 0.0, _dice.randfn()) * 1.8 + Vector3.UP * _dice.randf_range(2.0, 6.5), _dice.randf_range(0.12, 0.34))
	dust(at, 1.6, way)


## 胴が床へ落ちた
func collapse(at: Vector3, half: Vector2) -> void:
	emit_body_fall(at, half, 1.0)
