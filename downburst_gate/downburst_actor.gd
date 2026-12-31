extends Node3D
## ダウンバーストの骨組み。姿勢は焼いた動作でなく、ここで毎コマ計算する(形の設計の式と同じ)。
## 胴の高さと傾き、足元の送風機、砲、腕の段を数で受け取る。油圧の筒は、腕の角度から向きを解く。
## 上 +Y、前 +Z、機体の左 +X、床は Y=0。角度は度。設計の単位は S 倍すると m になる。
const GlbFile = preload("res://boss_motion/glb_file.gd")
const Look = preload("res://downburst_gate/downburst_look.gd")
const MODEL := "res://downburst_gate/DOWNBURST.glb"
const S := 0.80
const SIDES := {"L": 1.0, "R": -1.0}
const PETALS := 12
## 腕: 柱の付け根、ブームの付け根、節の長さ
const ARM := Vector3(0, -0.95, -1.95)
const AO := Vector2(0.0, -1.08)
const L1 := 3.9
const L2 := 6.15
const BC := [Vector2(-0.82, -0.88), Vector2(0.74, 1.95)]
const SC := [Vector2(1.12, 0.95), Vector2(0.18, -0.92)]
const WC := [Vector2(1.14, 3.40), Vector2(1.16, -0.76)]
const STACKS := [[Vector3(-2.02, 1.35, -2.16), Vector3(-2.10, 4.75, -2.62)], [Vector3(-2.84, 1.55, -2.02), Vector3(-3.02, 4.05, -2.36)]]
## 腕の段: 0 畳む、1 と 2 は途中(胴に当たらない道)、3 前へ倒す、4 真下へ向ける
const STAGES := [Vector3(197, 78, 0), Vector3(158, 97, 8), Vector3(126, 72, -12), Vector3(113, 45, -9), Vector3(102, 40, -15)]
const GUARD_Z := -0.90
## 送風機の輪の半径(m)
const MOUTH := 2.1

var model: Node3D
var joints := {}
var look: Node
## 姿勢の数。左右がある物は L R を付ける
var q := {"x": 0.0, "y": 4.75, "z": 0.0, "pitch": 0.0, "yaw": 0.0, "roll": 0.0, "nL": 20.0, "nR": 20.0, "sL": 5.0, "sR": 5.0,
	"vL": 0.0, "vR": 0.0, "petL": 5.0, "petR": 5.0, "shL": 0.0, "shR": 0.0, "gpL": 0.0, "gpR": 0.0, "gyL": 3.0, "gyR": 3.0,
	"recoil": 0.0, "slat": 4.0, "door": 0.0, "low": 0.0, "sight": 0.0, "flap": 14.0, "skid": 58.0, "fin": 0.0,
	"arm": 0.0, "ay": 0.0, "hy": 0.0}
## 回る物の角度
var fan := {"L": 0.0, "R": 0.0}
var big := 0.0
var spin := 0.0
var _rest := {}
var _petal_was := {"L": 999.0, "R": 999.0}
var _slat_was := 999.0


func load_model(floor_drop: float) -> bool:
	var raw := GlbFile.bytes(MODEL)
	if raw.is_empty():
		return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(raw, "res://downburst_gate", state) != OK:
		return false
	model = doc.generate_scene(state, 30.0, false, false)
	if model == null:
		return false
	for player: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		player.get_parent().remove_child(player)
		player.free()
	name = "DownburstRig"
	model.name = "Downburst"
	model.position.y = -floor_drop
	add_child(model)
	for n: Node in model.find_children("*", "Node3D", true, false):
		if n is MeshInstance3D:
			continue
		joints[String(n.name)] = n
		_rest[String(n.name)] = (n as Node3D).transform.origin
	return joints.has("Body") and joints.has("Big")


func dress() -> void:
	look = Look.attach(model)


static func _rx(a: float) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(a))


static func _ry(a: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(a))


static func _rz(a: float) -> Basis:
	return Basis(Vector3.BACK, deg_to_rad(a))


func _turn(key: String, basis_: Basis) -> void:
	(joints[key] as Node3D).transform = Transform3D(basis_, _rest[key])


func _put(key: String, basis_: Basis, at: Vector3) -> void:
	(joints[key] as Node3D).transform = Transform3D(basis_, at * S)


## 段の数から腕の3つの角度。段の間は、なめらかな曲線で通す
static func arm_at(stage: float) -> Vector3:
	var u := clampf(stage, 0.0, 4.0)
	var i := mini(int(u), 3)
	var a: Vector3 = STAGES[maxi(i - 1, 0)]
	var b: Vector3 = STAGES[i]
	var c: Vector3 = STAGES[i + 1]
	var d: Vector3 = STAGES[mini(i + 2, 4)]
	return b.cubic_interpolate(c, a, d, u - i)


static func _spin2(a: float, p: Vector2) -> Vector2:
	var c := cos(deg_to_rad(a))
	var s := sin(deg_to_rad(a))
	return Vector2(p.x * c - p.y * s, p.x * s + p.y * c)


## 柱の座標の向き d を、角 a の関節の中で +Z に合わせる
static func _aim(d: Vector2, a: float) -> Basis:
	var p := _spin2(-a, d)
	return Basis(Vector3.RIGHT, atan2(-p.x, p.y))


func body_frame() -> Transform3D:
	return Transform3D(_ry(q.yaw) * _rx(q.pitch) * _rz(q.roll), Vector3(q.x, q.y, q.z) * S)


func pose() -> void:
	var body := body_frame()
	(joints["Body"] as Node3D).transform = body
	_turn("Sight", _ry(q.sight))
	_turn("Radar", _ry(q.sight * 2.0))
	for i in 2:
		var y: Vector3 = ((STACKS[i][1] as Vector3) - (STACKS[i][0] as Vector3)).normalized()
		var x := y.cross(Vector3.RIGHT.cross(y).normalized())
		_turn("Flap%d" % (i + 1), Basis(x, y, x.cross(y)) * _rx(-q.flap))
	_arm()
	_put("Guard", Basis.IDENTITY, Vector3(0, -q.low, GUARD_Z - q.low * 0.19))
	_turn("Spin", _rz(spin))
	(joints["Recoil"] as Node3D).transform.origin = Vector3(0, 0, -q.recoil * S)
	for n: String in SIDES:
		var s: float = SIDES[n]
		_turn("Hip_" + n, _rz(s * q["s" + n]))
		_turn("Nac_" + n, _rx(q["n" + n]))
		_turn("Fan_" + n, _ry(s * fan[n]))
		_turn("Shield_" + n, _rx(-q["sh" + n]))
		_turn("Vec_" + n, _rx(q["v" + n]))
		_turn("GunYaw_" + n, _ry(-s * q["gy" + n]))
		_turn("Gun_" + n, _rx(-q["gp" + n]))
		_turn("Skid_" + n, _rz(s * 9.0) * _rx(q.skid))
		_turn("Fin_" + n, _ry(q.fin))
		_turn("Door_" + n, _rz(s * 2.0) * _rx(10.8) * _ry(s * q.door) * _rx(-10.8) * _rz(-s * 2.0))
		if absf(_petal_was[n] - float(q["pet" + n])) > 0.05:
			_petal_was[n] = q["pet" + n]
			for k in PETALS:
				_turn("Petal%d_%s" % [k + 1, n], _ry(s * 360.0 * k / PETALS) * _rx(-q["pet" + n]))
	if absf(_slat_was - float(q.slat)) > 0.05:
		_slat_was = q.slat
		for n: String in SIDES:
			for j in 3:
				_turn("Slat%d_%s" % [j + 1, n], _rz(float(SIDES[n]) * -19.0) * _rx(-q.slat))


func _arm() -> void:
	var t := arm_at(q.arm)
	_turn("ArmBase", _ry(q.ay))
	_turn("Boom", _rx(-t.x))
	_turn("Stick", _rx(t.x - t.y))
	_turn("Wrist", _rx(t.y - t.z))
	_turn("Yoke", _ry(q.hy))
	_turn("BigFan", _ry(big))
	_turn("BigFan2", _ry(-big * 0.8))
	var e := AO + _spin2(-t.x, Vector2(0, L1))
	var w := e + _spin2(-t.y, Vector2(0, L2))
	_ram("B", BC[0], AO + _spin2(-t.x, BC[1]), 0.0, -t.x)
	_ram("S", AO + _spin2(-t.x, SC[0]), e + _spin2(-t.y, SC[1]), -t.x, -t.y)
	_ram("W", e + _spin2(-t.y, WC[0]), w + _spin2(-t.z, WC[1]), -t.y, -t.z)


func _ram(key: String, a: Vector2, b: Vector2, at_a: float, at_b: float) -> void:
	_turn("Cyl" + key, _aim(b - a, at_a))
	_turn("Rod" + key, _aim(a - b, at_b))


func part(key: String) -> Transform3D:
	return (joints[key] as Node3D).global_transform


## 噴射口の先と、噴く向き(世界)。基底の y の逆が向き
func nozzle(n: String) -> Transform3D:
	var g := part("Vec_" + n)
	return Transform3D(g.basis, g.origin - g.basis.y * 0.62)


## 主砲と多銃身の先。基底の z が弾の向き
func muzzle(n: String) -> Transform3D:
	if n == "R":
		var g := part("Recoil")
		return Transform3D(g.basis, g * (Vector3(-0.06, 0, 6.62) * S))
	var p := part("Spin")
	return Transform3D(p.basis, p * (Vector3(0, 0, 4.05) * S))


## 巨大送風機。基底の y が、押す時に風の吹く向き
func mouth() -> Transform3D:
	return part("Big")
