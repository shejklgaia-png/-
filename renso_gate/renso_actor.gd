extends Node3D
## ドレッドノートの骨組み。姿勢は焼いた動作でなく、ここで毎コマ計算する(形の設計の式と同じ)。
## 胴の置き場所と傾き、左右の砲、防盾、測距儀を数で受け取り、足4本は世界の床の点から膝と肘を解く。だから接地した足は滑らない。
## 単位は m。上 +Y、前 +Z、機体の左 +X。床は Y=0。角度は度。
const Look = preload("res://renso_gate/renso_look.gd")
const Joined = preload("res://renso_gate/renso_joined.gd")
const SIDES := {"L": 1.0, "R": -1.0}
## 足の名前: L R 前脚、l r 後ろの鋤
const LEGS := ["L", "R", "l", "r"]
const BASE_Y := 2.12
const HIP := 1.45
const HIP_TURN := 66.0
const KNEE := Vector3(0.0, 0.32, 1.35)
const THIGH := 1.38741
const THIGH_TILT := 0.23272
const SHIN := 2.20
const ANKLE := 0.34
const FOOT_OUT := 3.65
const DAMP_A := Vector3(0.0, -0.40, 0.45)
const DAMP_B := Vector3(0.0, -0.75, -0.30)
const TURRET := Vector3(0.0, 0.45, 0.0)
const SHOULDER := Vector3(2.88, 1.15, -2.88)
const SPADE_TURN := 146.0
const BOOM := 2.05
const FORE := 4.35
const SPADE_OUT := 2.25
## 鋤の蝶番の高さ(刃先は、この下 1.29m)
const HINGE := 1.21
const BLADE := 1.29
const RAM_A := Vector3(0.0, -0.95, 0.25)
const RAM_B := Vector3(0.0, -0.30, 1.0)
const JIB_A := Vector3(0.0, 0.62, 0.28)
const JIB_B := Vector3(0.0, 0.72, -0.04)
const MOUNT := Vector3(2.05, 1.90, -0.75)
const EQ_A := Vector3(0.40, -1.58, 0.85)
const EQ_B := Vector3(0.40, -0.38, 0.46)
const MUZZLE := 5.62
const PETAL_AT := 1.70

var model: Node3D
var joints := {}
var look: Node
var eye: ShaderMaterial
## 胴。x y z は設計の置き場所からのずれ。yaw pitch(前が上がる向きが+) roll
var hull := {"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0, "sight": 0.0}
## 左右の砲。el 仰角、rec 後座(m)、vent 排気の板、collar 締め輪、shield 防盾、op と fin は子機6枚ぶん
var guns := {}
## 足。at 世界の位置(前脚は足首、後ろは鋤の蝶番)、yaw 世界の向き、tip 刃や足の裏の傾き(度)
var feet := {}
## 飛んでいる子機の世界の置き場所。無い番号は砲に付いている
var loose := {}
## 壊れた前脚。L R。油圧の筒が外れて垂れる
var lame := {}
## 垂れた油圧の筒の角。胴が床に着いた時は、床の上へ寝かせる
var hang := 74.0
## 外れて飛んだ装甲の、世界の置き場所
var torn := {}
const PLATES := ["Greave_", "Toe_", "Cap_"]
var _rest := {}
var _j := {}
var _body := Transform3D.IDENTITY


## 関節の木は、まとめた形(renso_body.res)に一緒に入っている。GLBは読まない
func load_model(floor_drop: float) -> bool:
	var pack := Joined.book()
	if pack == null:
		return false
	name = "RensoRig"
	model = Node3D.new()
	model.name = "Renso"
	model.position.y = -floor_drop
	add_child(model)
	for bone: Dictionary in pack.meta.bones:
		var node := Node3D.new()
		node.name = bone.name
		node.transform = bone.at
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		(joints[bone.parent] if joints.has(bone.parent) else model).add_child(node)
		joints[bone.name] = node
		_rest[bone.name] = bone.at
	var glass := MeshInstance3D.new()
	glass.name = "EyeGlass"
	glass.mesh = pack.meta.eye
	glass.transform = pack.meta.eye_at
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(joints[pack.meta.eye_joint] as Node3D).add_child(glass)
	for s: String in SIDES:
		guns[s] = {"el": 24.0 if s == "L" else 10.0, "rec": 0.0, "vent": 0.0, "collar": 0.0, "shield": 6.0,
			"op": PackedFloat32Array([0, 0, 0, 0, 0, 0]), "fin": PackedFloat32Array([0, 0, 0, 0, 0, 0])}
	for k: String in LEGS:
		feet[k] = {"at": home(k), "yaw": home_yaw(k), "tip": 0.0}
	return true


## 塗りと輪郭線。部品をまとめた1枚で描く
func dress() -> void:
	eye = Look.attach(model)
	look = Joined.dress(model, joints)


static func foot_side(k: String) -> float:
	return 1.0 if k in ["L", "l"] else -1.0


static func is_spade(k: String) -> bool:
	return k in ["l", "r"]


## 立った時の足の置き場所(機体の座標、床から)
static func home(k: String) -> Vector3:
	var s := foot_side(k)
	if is_spade(k):
		return Vector3(s * SHOULDER.x, 0.0, SHOULDER.z) + Vector3(0, 0, SPADE_OUT).rotated(Vector3.UP, deg_to_rad(s * SPADE_TURN)) + Vector3(0.0, HINGE, 0.0)
	return Vector3(0, 0, FOOT_OUT).rotated(Vector3.UP, deg_to_rad(s * HIP_TURN)) + Vector3(0.0, ANKLE, 0.0)


static func home_yaw(k: String) -> float:
	return deg_to_rad(foot_side(k) * (SPADE_TURN if is_spade(k) else HIP_TURN))


## 付け根(胴の座標)
static func root_of(k: String) -> Vector3:
	var s := foot_side(k)
	if is_spade(k):
		return TURRET + Vector3(s * SHOULDER.x, SHOULDER.y, SHOULDER.z)
	return Vector3(0, 0, HIP).rotated(Vector3.UP, deg_to_rad(s * HIP_TURN))


static func _aim(d: Vector3) -> Basis:
	return Basis(Vector3.RIGHT, -atan2(d.y, d.z))


static func _rx(a: float) -> Basis:
	return Basis(Vector3.RIGHT, a)


static func _ry(a: float) -> Basis:
	return Basis(Vector3.UP, a)


## 2本の節。付け根から先への向き → (左右の角, 付け根の角, 節の角)
static func _limb(t: Vector3, a: float, tilt: float, b: float) -> Vector3:
	var o := Vector2(t.x, t.z).length()
	var d := maxf(0.01, Vector2(o, t.y).length())
	var th := atan2(t.y, o) + acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var ps := atan2(t.y - a * sin(th), o - a * cos(th))
	return Vector3(atan2(t.x, t.z), th - tilt, ps + PI * 0.5 - (th - tilt))


func _put(key: String, basis_: Basis, origin: Vector3) -> void:
	(joints[key] as Node3D).transform = Transform3D(basis_, origin)


func _turn(key: String, basis_: Basis) -> void:
	(joints[key] as Node3D).transform = Transform3D(basis_, (_rest[key] as Transform3D).origin)


## 機体の座標での胴の置き場所
func body_frame() -> Transform3D:
	return Transform3D(_ry(deg_to_rad(hull.yaw)) * _rx(deg_to_rad(-hull.pitch)) * Basis(Vector3.BACK, deg_to_rad(hull.roll)),
		Vector3(hull.x, BASE_Y + hull.y, hull.z))


## ground = 機体の床の中心(世界、向きつき)
func pose(ground: Transform3D) -> void:
	_body = body_frame()
	var back := (ground * _body).affine_inverse()
	var turn := ground.basis * _body.basis
	_put("Base", _body.basis, _body.origin)
	for s: String in SIDES:
		_leg(s, back, turn)
		_spade(s, back, turn)
		_gun(s)
	_turn("Sight", _ry(deg_to_rad(hull.sight)))
	_turn("Shield_L", _ry(deg_to_rad(guns.L.shield)))
	_turn("Shield_R", _ry(deg_to_rad(-guns.R.shield)))
	for n: int in loose:
		(joints["Funnel%d" % n] as Node3D).global_transform = loose[n]
	for key: String in torn:
		(joints[key] as Node3D).global_transform = torn[key]


func _leg(s: String, back: Transform3D, turn: Basis) -> void:
	var foot: Dictionary = feet[s]
	var at := root_of(s)
	var a := _limb(back * (foot.at as Vector3) - at, THIGH, THIGH_TILT, SHIN)
	var hip := _ry(a.x) * _rx(-a.y)
	var knee := _rx(-a.z)
	_put("Hip_" + s, hip, at)
	_turn("Knee_" + s, knee)
	_turn("Foot_" + s, (turn * hip * knee).inverse() * _ry(foot.yaw) * _rx(deg_to_rad(foot.tip)))
	if lame.has(s):                       # 抜けた油圧の筒は、腿から床へ垂れる。すね側の棒は外を向いたまま
		_turn("DampCyl_" + s, hip.inverse() * _body.basis.inverse() * _rx(deg_to_rad(hang)))
		_turn("DampRod_" + s, _rx(deg_to_rad(38.0)))
		return
	var v := KNEE + knee * DAMP_B - DAMP_A
	_turn("DampCyl_" + s, _aim(v))
	_turn("DampRod_" + s, knee.inverse() * _aim(-v))


func _spade(s: String, back: Transform3D, turn: Basis) -> void:
	var foot: Dictionary = feet[s.to_lower()]
	var at := Vector3(SIDES[s] * SHOULDER.x, SHOULDER.y, SHOULDER.z)
	var a := _limb(back * (foot.at as Vector3) - TURRET - at, BOOM, 0.0, FORE)
	var h := _ry(a.x)
	var boom := h * _rx(-a.y)
	var fore := _rx(-a.z)
	_put("Boom_" + s, boom, at)
	_turn("Fore_" + s, fore)
	_turn("Blade_" + s, (turn * boom * fore).inverse() * _ry(foot.yaw) * _rx(deg_to_rad(foot.tip)))
	var v := _rx(-a.y) * RAM_B - RAM_A
	_put("RamCyl_" + s, h * _aim(v), at + h * RAM_A)
	_turn("RamRod_" + s, _rx(a.y) * _aim(-v))
	var w := Vector3(0, 0, BOOM) + fore * JIB_B - JIB_A
	_turn("JibCyl_" + s, _aim(w))
	_turn("JibRod_" + s, fore.inverse() * _aim(-w))


func _gun(s: String) -> void:
	var g: Dictionary = guns[s]
	var el := _rx(deg_to_rad(-float(g.el)))
	_turn("Cradle_" + s, el)
	_put("Slide_" + s, Basis.IDENTITY, Vector3(0, 0, -float(g.rec)))
	_turn("Collar_" + s, Basis(Vector3.BACK, deg_to_rad(g.collar)))
	for p: String in SIDES:
		var y: float = SIDES[p]
		_turn("Vent_" + p + s, _ry(deg_to_rad(-y * float(g.vent))))
		var a := Vector3(y * EQ_A.x, EQ_A.y, EQ_A.z)
		var v := el * Vector3(y * EQ_B.x, EQ_B.y, EQ_B.z) - a
		_turn("EqCyl_" + p + s, _aim(v))
		_turn("EqRod_" + p + s, el.inverse() * _aim(-v))
	for i in 6:
		var n := drone(s, i)
		_turn("Petal%d" % n, (_rest["Petal%d" % n] as Transform3D).basis * _rx(deg_to_rad(-g.op[i])))
		if not loose.has(n):
			(joints["Funnel%d" % n] as Node3D).transform = Transform3D.IDENTITY
		for q: String in SIDES:
			_turn("Fin%s%d" % [q, n], (_rest["Fin%s%d" % [q, n]] as Transform3D).basis * Basis(Vector3.BACK, deg_to_rad(-SIDES[q] * g.fin[i])))


## 子機の番号。左の砲 1〜6、右の砲 7〜12
static func drone(s: String, i: int) -> int:
	return i + 1 if s == "L" else i + 7


static func gun_of(n: int) -> String:
	return "L" if n <= 6 else "R"


## 機体の座標での、砲の線(根元の向きつき)
func bore(s: String) -> Transform3D:
	var g: Dictionary = guns[s]
	return body_frame() * Transform3D(_rx(deg_to_rad(-float(g.el))), TURRET + Vector3(SIDES[s] * MOUNT.x, MOUNT.y, MOUNT.z))


## 子機が砲に収まる時の、世界の置き場所
func dock(n: int) -> Transform3D:
	return (joints["Petal%d" % n] as Node3D).global_transform


func part(key: String) -> Transform3D:
	return (joints[key] as Node3D).global_transform


## 壊れた前脚。装甲の板を外し、焦げた芯だけで立つ。外した板の、今の置き場所を返す
func lose_leg(k: String) -> Dictionary:
	lame[k] = true
	var out := {}
	for key: String in PLATES:
		if not torn.has(key + k) and (joints[key + k] as Node3D).visible:      # 膝の板は、先に飛んでいる事がある
			out[key + k] = part(key + k)
	look.burn(["Knee_" + k, "Hip_" + k, "DampCyl_" + k, "DampRod_" + k], 0.22)
	look.burn(["Foot_" + k], 0.2)
	return out


func hide_plate(key: String) -> void:
	torn.erase(key)
	(joints[key] as Node3D).transform = Transform3D.IDENTITY
	(joints[key] as Node3D).hide()


## 壊れた鋤は、刃を失って短くなる
func lose_spade(k: String) -> void:
	(joints["Blade_" + k.to_upper()] as Node3D).hide()
