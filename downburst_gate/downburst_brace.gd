extends Node
## 風を受けた自機の踏ん張り。共通の機体の姿勢が決まった後に、上体と足だけを風の向きに合わせて重ねる。
## 見た目だけの係で、操作、速さ、当たりには関わらない。次のコマの前に、重ねた分を元へ戻す。
const LEGS := [["Thigh_L", "LowerLeg_L", "Foot_L"], ["Thigh_R", "LowerLeg_R", "Foot_R"], ["Bird_Thigh_L", "Bird_LowerLeg_L", "Bird_Foot_L"], ["Bird_Thigh_R", "Bird_LowerLeg_R", "Bird_Foot_R"]]
var wind := Vector3.ZERO         # 自機が受けている風(m/秒、世界の向き)
var hold := 1.0                  # 1 立って踏ん張る、0 足は共通の動きのまま(走り、盾は上体だけ)
var free := true                 # 踏み出し、斬り、吹き飛びの間は false
var skid := Vector3.INF          # 後ろ足が床を擦っている所(土ぼこりを出す側が読む)
var _rig: Node3D
var _bones := {}
var _kept := {}
var _felt := Vector3.ZERO
var _stand := 0.0
var _clock := 0.0


class Undo extends Node:
	var owner_: Node
	func _process(_dt: float) -> void: owner_.restore()


func attach(rig: Node3D) -> void:
	_rig = rig
	process_priority = 40
	for key: String in ["Waist", "Torso", "Chest", "Neck"]:
		_bones[key] = rig.find_child(key, true, false)
	for leg: Array in LEGS:
		for key: String in leg:
			_bones[key] = rig.find_child(key, true, false)
	var undo := Undo.new()
	undo.owner_ = self
	undo.process_priority = -20
	add_child(undo)
	rig.get_parent().add_child(self)


func restore() -> void:
	for n: Node3D in _kept:
		if is_instance_valid(n):
			n.transform = _kept[n]
	_kept.clear()


func _keep(n: Node3D) -> void:
	if not _kept.has(n):
		_kept[n] = n.transform


func _process(dt: float) -> void:
	_felt = _felt.lerp(wind if free else Vector3.ZERO, 1.0 - exp(-dt * (9.0 if free else 24.0)))
	_stand = move_toward(_stand, hold if free else 0.0, dt * 6.0)
	skid = Vector3.INF
	var k := clampf(_felt.length() / 2.7, 0.0, 1.35)
	var waist: Node3D = _bones.get("Waist")
	if k < 0.05 or waist == null:
		_clock = 0.0
		return
	_clock += dt
	var d := _felt.normalized()
	var lean := Vector3.UP.cross(-d).normalized()
	var shiver := 1.0 + 0.10 * sin(_clock * 23.0) + 0.06 * sin(_clock * 37.0)
	# 足の置き場所を先に決める。風下の足は後ろへ張り、少しずつ滑っては踏み直す
	var goals: Array = []
	for leg: Array in LEGS:
		var foot: Node3D = _bones[leg[2]]
		goals.append(foot.global_transform if foot != null else null)
	if _stand > 0.01:
		var spread := k * _stand
		var beat := fposmod(_clock, 0.62)
		var slide := beat / 0.48 if beat < 0.48 else 1.0 - (beat - 0.48) / 0.14
		for pair in [0, 2]:
			if goals[pair] == null or goals[pair + 1] == null:
				continue
			var a: Transform3D = goals[pair]
			var b: Transform3D = goals[pair + 1]
			var rear: int = pair if a.origin.dot(d) > b.origin.dot(d) else pair + 1
			var lead: int = pair + 1 if rear == pair else pair
			var back := goals[rear] as Transform3D
			back.origin += d * spread * (0.14 + 0.13 * slide) + Vector3.UP * (0.07 * spread * sin(PI * (beat - 0.48) / 0.14) if beat >= 0.48 else 0.0)
			goals[rear] = back
			var front := goals[lead] as Transform3D
			front.origin -= d * spread * 0.10
			goals[lead] = front
			# 足幅を広げて、低く構える
			var side := lean * signf((goals[pair] as Transform3D).origin.dot(lean) - (goals[pair + 1] as Transform3D).origin.dot(lean) + 0.0001)
			for n: Array in [[pair, 1.0], [pair + 1, -1.0]]:
				var wide := goals[n[0]] as Transform3D
				wide.origin += side * float(n[1]) * 0.12 * spread
				goals[n[0]] = wide
			if pair == 0 and beat < 0.48 and k > 0.35:
				skid = back.origin
	_keep(waist)
	waist.global_position += (-d * 0.13 + Vector3.DOWN * 0.17) * k * _stand
	_tilt(waist, lean, 9.0 * k * _stand)
	_tilt(_bones.Torso, lean, (13.0 + 6.0 * _stand) * k * shiver)
	_tilt(_bones.Chest, lean, (9.0 + 4.0 * _stand) * k * shiver)
	_tilt(_bones.Neck, lean, -17.0 * k)
	if _stand > 0.01:
		for i in LEGS.size():
			if goals[i] != null:
				_reach(_bones[LEGS[i][0]], _bones[LEGS[i][1]], _bones[LEGS[i][2]], goals[i])


func _tilt(n: Node3D, axis: Vector3, angle: float) -> void:
	if n == null:
		return
	_keep(n)
	n.global_basis = Basis(axis, deg_to_rad(angle)) * n.global_basis


## 腿とすねの2本で、足先を goal へ届かせる。ひざの向きは今のまま
func _reach(thigh: Node3D, shin: Node3D, foot: Node3D, goal: Transform3D) -> void:
	if thigh == null or shin == null or foot == null:
		return
	_keep(thigh)
	_keep(shin)
	_keep(foot)
	var hip := thigh.global_position
	var knee := shin.global_position
	var a := hip.distance_to(knee)
	var b := knee.distance_to(foot.global_position)
	var way := goal.origin - hip
	var far := clampf(way.length(), absf(a - b) + 0.01, (a + b) * 0.995)
	way = way.normalized()
	var bend := (knee - hip) - way * (knee - hip).dot(way)
	if bend.length() < 0.01:
		bend = _rig.global_basis * Vector3.FORWARD
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var next := hip + way * along + bend.normalized() * sqrt(maxf(0.0, a * a - along * along))
	thigh.global_basis = Basis(Quaternion((knee - hip).normalized(), (next - hip).normalized())) * thigh.global_basis
	shin.global_basis = Basis(Quaternion((foot.global_position - shin.global_position).normalized(), (hip + way * far - shin.global_position).normalized())) * shin.global_basis
	foot.global_basis = goal.basis
