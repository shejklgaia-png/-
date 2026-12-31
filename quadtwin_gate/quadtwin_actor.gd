extends Node3D
## クアッド・アウトリガーの骨組み。姿勢は焼いた動作でなく、ここで毎コマ計算する(形の設計の式と同じ)。
## 立つ時は、足首4つを世界の床の点に置き、股と膝を解く。だから接地した足は滑らない。
## 車輪の時は、脚を畳んで左右2つの輪にし、輪だけが回る。間は、関節ごとに決めた順で畳む(形どうしが当たらない順)。
## 単位は m。上 +Y、前 +Z、機体の左 +X。床は Y=0。角度は度。
const Look = preload("res://quadtwin_gate/quadtwin_look.gd")
const Joined = preload("res://quadtwin_gate/quadtwin_joined.gd")
const LEGS := ["FL", "FR", "RL", "RR"]
const SIDE := {"FL": 1.0, "RL": 1.0, "FR": -1.0, "RR": -1.0}
const FORE := {"FL": 1.0, "FR": 1.0, "RL": -1.0, "RR": -1.0}
const WX := 2.2815                 # 車軸の横の位置
const WHEEL := 2.322               # 車輪の半径
const BARE := 2.086                # 履帯の切れた輪の半径
const HIP := 0.648                 # 車軸から股
const KNEE := 1.431                # 股から膝
const SHIN := Vector3(-1.68162, -1.79248, 0.0)     # 膝から足首
const SHIN_LONG := 2.45783
const SHIN_TILT := -133.1722
const JACK_A := Vector3(0.297, -0.61425, 0.0)      # 膝を押す筒の、もも側(股から)
const JACK_B := Vector3(-0.216, -0.351, 0.0)       # すね側(膝から)
const ANKLE := 0.837               # 床から足首
const STROKE := 0.49275            # 杭の動く長さ
const FOLD := [0.0, 0.0, 0.0, -180.0, 0.0]         # 車輪の姿の、(開き, もも, すね, 足首, 足)
## 畳む時と開く時の、関節ごとの始まりと終わり(全体を1とした割合)
const CLOSE := [[0.04, 0.56], [0.0, 0.815], [0.0, 0.85], [0.04, 0.78], [0.0, 0.815]]
const OPEN := [[0.56, 1.0], [0.18, 1.0], [0.09, 0.96], [0.09, 0.86], [0.09, 0.86]]
const STAND := 3.537               # 立つ時の、車軸の高さ
const BRACE := 2.6325              # 杭を打って構える時
const TURRET := Vector3(0.0, 0.621, -0.135)
const TRUNNION := Vector3(0.0, 0.783, 0.567)
const MUZZLE := 5.72               # 耳軸から砲口
const RECOIL := 0.675
const COAX := Vector3(0.702, 0.5265, 2.44)         # 同軸の機関砲の口(耳軸から)
const LOWEST := -1.5               # 砲は胴に対して、ここより下がらない
const HIGHEST := 22.0
const SWING := 18.0                # 砲塔を振れる角度
const POD := Vector3(-0.567, 1.006, -1.188)
const MAST_AT := Vector3(0.4995, 1.4715, -2.268)
const SIGHT_AT := Vector3(-0.6345, 1.22175, -0.459)
const DRUM_AT := Vector3(0.486, 1.566, -0.999)
const RAM_TURN := -31.827          # 装填の腕が砲尾を向く角
const RAM_ARM := 0.92155
const KEEL := 1.32                 # 車軸から胴の底

var model: Node3D
var joints := {}
var look: Node
## 胴。x z は機体の床の中心からのずれ、high は車軸の高さ。yaw、pitch(前が上がる向きが+)、roll
var hull := {"x": 0.0, "z": 0.0, "high": STAND, "yaw": 0.0, "pitch": 0.0, "roll": 0.0}
var gun := {"yaw": 0.0, "el": 1.0, "kick": 0.0, "sight": 0.0, "pod": 0.0, "arm": 0.0, "sway": 0.0, "drum": 0.0, "ram": 0.0}
## 脚。at 足首の世界の位置、toe 足の板の開き、pile 杭の出、limp 足首の力が抜けた割合
var feet := {}
## 車輪への畳み。u 0→1、closing 畳んでいるか開いているか。spin 左右の輪の回った角度(度)
var fold := {"u": 0.0, "closing": true}
var spin := {"L": 0.0, "R": 0.0}
## 撃ち殻と次の弾の世界の置き場所。無ければ機体の中
var loose := {}
## 外れた部品の、世界の置き場所(撃破の車輪と砲身)
var torn := {}
var shell_in := 0.0                # 次の弾: 0 弾倉の腕、1 薬室
var _rest := {}
var _miss := 0.0


## 関節の木は、まとめた形(quadtwin_body.res)に一緒に入っている。GLBは読まない
func load_model(floor_drop: float) -> bool:
	var pack := Joined.book()
	if pack == null:
		return false
	name = "QuadtwinRig"
	model = Node3D.new()
	model.name = "Quadtwin"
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
	for n: String in LEGS:
		feet[n] = {"at": home(n), "toe": 0.0, "pile": 0.0, "limp": 0.0}
	return true


## 塗りと輪郭線。部品をまとめた1枚で描く
func dress() -> void:
	model.add_child(Look._floor_mask())
	look = Joined.dress(model, joints)


## 立った時と、構えた時の、足首の置き場所(機体の座標、床から)
static func home(n: String, brace := 0.0) -> Vector3:
	var front: bool = FORE[n] > 0.0
	var at := Vector3(3.24 if front else 3.132, ANKLE, 2.862 if front else 2.997)
	at = at.lerp(Vector3(3.9825 if front else 3.672, ANKLE, 3.4425 if front else 3.78), brace)
	return Vector3(at.x * SIDE[n], at.y, at.z * FORE[n])


static func side_of(n: String) -> String:
	return "L" if SIDE[n] > 0.0 else "R"


static func _ease(u: float, span: Array) -> float:
	return smoothstep(span[0], span[1], u)


## 関節 i が、立つ形にどれだけ寄っているか(1 立つ、0 車輪)
func standing(i: int) -> float:
	return 1.0 - _ease(fold.u, CLOSE[i]) if fold.closing else 1.0 - _ease(fold.u, [1.0 - float(OPEN[i][1]), 1.0 - float(OPEN[i][0])])


static func _rx(a: float) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(a))


static func _ry(a: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(a))


static func _rz(a: float) -> Basis:
	return Basis(Vector3.BACK, deg_to_rad(a))


## 脚の面(x 進む側、y 上、z 横)を、機体の座標へ
static func _leaf(d: float) -> Basis:
	return Basis(Vector3(0, 0, d), Vector3.UP, Vector3(-d, 0, 0))


func body_frame() -> Transform3D:
	return Transform3D(_ry(hull.yaw) * _rx(-float(hull.pitch)) * _rz(hull.roll), Vector3(hull.x, hull.high, hull.z))


func gun_frame() -> Transform3D:
	return body_frame() * Transform3D(_ry(gun.yaw), TURRET) * Transform3D(_rx(-float(gun.el)), TRUNNION)


func _turn(key: String, basis_: Basis) -> void:
	(joints[key] as Node3D).transform = Transform3D(basis_, (_rest[key] as Transform3D).origin)


func _put(key: String, basis_: Basis, origin: Vector3) -> void:
	(joints[key] as Node3D).transform = Transform3D(basis_, origin)


## ground = 機体の床の中心(世界、向きつき)
func pose(ground: Transform3D) -> void:
	var body := body_frame()
	var whole := ground * body
	_put("Body", body.basis, body.origin)
	_put("Hub_L", _rx(spin.L), Vector3(WX, 0, 0))
	_put("Hub_R", _rx(spin.R), Vector3(-WX, 0, 0))
	_miss = 0.0
	for n: String in LEGS:
		_leg(n, whole)
	var closed := 1.0 - standing(1)
	_put("Turret", _ry(gun.yaw), TURRET)
	_put("Gun", _rx(-float(gun.el)), TRUNNION)
	_put("Barrel", Basis(), Vector3(0, 0, -RECOIL * float(gun.kick)))
	var arm := lerpf(-8.0, -82.0, closed) * (1.0 - float(gun.arm)) + 6.0 * float(gun.arm) + float(gun.sway)
	_put("PodArm", _rx(arm), POD)
	_turn("Pod", _rx(-arm - 6.0 * (1.0 - closed) - float(gun.pod)))
	_put("Mast", _rx(float(gun.sway) * 0.5), MAST_AT - Vector3(0, 0.459 * closed, 0))
	_put("Sight", _ry(gun.sight), SIGHT_AT)
	var hold := lerpf(20.0, RAM_TURN, gun.ram)
	_put("Drum", _rz(gun.drum), DRUM_AT)
	_put("Rammer", _rz(hold), DRUM_AT)
	# 次の弾。腕の先から砲尾へ運んで押し込む
	var turret := ground * body * Transform3D(_ry(gun.yaw), TURRET)
	var tray := Transform3D(Basis(), DRUM_AT + _rz(hold) * Vector3(0, -RAM_ARM, 0))
	var chamber := Transform3D(_rx(-float(gun.el)), TRUNNION) * Transform3D(Basis(), Vector3(0, 0, -RECOIL * float(gun.kick) - lerpf(1.56, 0.135, shell_in)))
	var at := chamber if shell_in > 0.0 else tray
	if shell_in > 0.0 and shell_in < 0.25:
		at.origin = tray.origin.lerp(chamber.origin, shell_in * 4.0)
	(joints["Shell"] as Node3D).global_transform = loose.get("Shell", _lift() * turret * at)
	for key: String in torn:
		(joints[key] as Node3D).global_transform = torn[key]
	(joints["Case"] as Node3D).global_transform = loose.get("Case", _lift() * turret * Transform3D(_rx(-float(gun.el)), TRUNNION) * Transform3D(Basis(), Vector3(0, 0, -0.135 - RECOIL * float(gun.kick))))


## 戦場の置き場所は床が 0。機体の根元が高さを持つ分の差(いつも0になる作りだが、試しの場面でずれても壊れないように)
func _lift() -> Transform3D:
	return Transform3D.IDENTITY


func _leg(n: String, whole: Transform3D) -> void:
	var s: float = SIDE[n]
	var d: float = FORE[n]
	var turn: float = spin[side_of(n)]
	var hub := whole * Transform3D(_rx(turn), Vector3(s * WX, 0, 0)) * Transform3D(Basis(), Vector3(0, 0, d * HIP))
	var a := [0.0, 0.0, 0.0, -180.0, 0.0]
	if (standing(1) > 0.0 or standing(2) > 0.0):
		var t := hub.affine_inverse() * (feet[n].at as Vector3)
		var yaw := rad_to_deg(atan2(s * t.x, d * t.z))
		var out := Vector2(t.x, t.z).length()
		var far := Vector2(out, t.y).length()
		_miss = maxf(_miss, far - (KNEE + SHIN_LONG - 0.0135))
		far = clampf(far, SHIN_LONG - KNEE + 0.02, KNEE + SHIN_LONG - 0.0135)
		var up := atan2(t.y, out)
		var thigh := up + acos(clampf((KNEE * KNEE + far * far - SHIN_LONG * SHIN_LONG) / (2.0 * KNEE * far), -1.0, 1.0))
		var rest := Vector2(cos(up), sin(up)) * far - Vector2(cos(thigh), sin(thigh)) * KNEE
		var knee := wrapf(rad_to_deg(rest.angle()) - SHIN_TILT - rad_to_deg(thigh), -180.0, 180.0)
		var leaf := whole.basis * _ry(yaw * s * d) * _leaf(d) * _rz(rad_to_deg(thigh) + knee)
		var down := leaf.inverse() * Vector3.DOWN
		var goal := [yaw, rad_to_deg(thigh), knee, minf(-68.0, rad_to_deg(atan2(down.x, -down.y))), rad_to_deg(asin(clampf(-down.z, -1.0, 1.0)))]
		for i in 5:
			a[i] = lerpf(FOLD[i], goal[i], standing(i))
		a[3] += 20.0 * float(feet[n].limp)          # 撃破で力の抜けた足首。板が床から起きる
		a[4] += 13.0 * float(feet[n].limp)
	var root := "_" + n
	_put("Hip" + root, _ry(a[0] * s * d) * _leaf(d), Vector3(0, 0, d * HIP))
	_put("Thigh" + root, _rz(a[1]), Vector3.ZERO)
	_put("Shin" + root, _rz(a[2]), Vector3(KNEE, 0, 0))
	_put("Spade" + root, _rz(a[3]), SHIN)
	_put("Foot" + root, _rx(a[4]), Vector3.ZERO)
	var v := Vector3(KNEE, 0, 0) + _rz(a[2]) * JACK_B - JACK_A
	_put("Jack" + root, _rz(rad_to_deg(atan2(v.y, v.x))), JACK_A)
	var w := _rz(-float(a[2])) * -v
	_put("Rod" + root, _rz(rad_to_deg(atan2(w.y, w.x))), JACK_B)
	# 車輪の時は、杭の後ろの端が輪の外へ出ないように押し出しておく
	var tucked := 1.10 * (smoothstep(0.04, 0.59, fold.u) if fold.closing else smoothstep(0.0, 0.44, fold.u))
	_put("Pile" + root, Basis(), Vector3(0, -STROKE * maxf(float(feet[n].pile), tucked), 0))
	var open: float = float(feet[n].toe)
	var slide := smoothstep(0.55, 1.0, open)
	var flap := smoothstep(0.0, 0.7, open)
	var front := _rz(93.0 - 96.5 * flap)
	var wide := _rz(90.0 - 93.5 * flap)
	_put("ToeF" + root, front, Vector3(0.2889, -0.6642, 0))
	_put("ToeB" + root, _ry(180.0) * front, Vector3(-0.2889, -0.6642, 0))
	_put("ToeO" + root, _ry(-90.0) * wide, Vector3(0, -0.6642, 0.53325))
	_put("ToeI" + root, _ry(90.0) * wide, Vector3(0, -0.6642, -0.53325))
	for k: String in ["F", "B"]:
		_put("Ext" + k + root, Basis(), Vector3(0.24975 * slide, 0, 0))
	var outer := "O" if -s * d > 0.0 else "I"
	for k: String in ["O", "I"]:
		_put("Ext" + k + root, Basis(), Vector3((0.29025 if k == outer else 0.216) * slide, 0, 0))


## 股の、世界の位置
func hip(n: String, ground: Transform3D) -> Vector3:
	return ground * body_frame() * Vector3(SIDE[n] * WX, 0, FORE[n] * HIP)


## 機体の座標での砲の線
func muzzle() -> Transform3D:
	var g := gun_frame()
	return Transform3D(g.basis, g.origin + g.basis.z * (MUZZLE - RECOIL * float(gun.kick)))


func coax() -> Transform3D:
	var g := gun_frame()
	return Transform3D(g.basis, g * COAX)


func part(key: String) -> Transform3D:
	return (joints[key] as Node3D).global_transform


## 履帯が切れた側は、履帯の部品を失う
func lose_track(side: String) -> void:
	for n: String in LEGS:
		if side_of(n) == side:
			for key: String in ["Tread_", "TreadLow_"]:
				(joints[key + n] as Node3D).hide()
