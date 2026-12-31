extends RefCounted
## 砲身から飛び立つ子機12基。左の砲の6基と右の砲の6基が、それぞれ1つの班で動く。
## 子機はいつも画面に入る所(自機から見てボスの側と、頭の上)で構え、灯りが強くなり、止まってから撃つ。止まった後は狙いを変えない。
const Fire = preload("res://renso_gate/renso_fire.gd")
const Tuning = preload("res://renso_gate/renso_tuning.gd")
const HEART := 1.55              # 付け根から、子機のまん中まで
const NOSE := 3.05
const OPEN := 62.0               # 花びらの開き
const SPREAD := 34.0             # 飛んでいる間の羽の開き
const PRE := 1.7                 # 収まる前に、いったん並ぶ所(花びらの先)
const SPEED := 15.0
const TOP := 6.9                 # 機体の上を越える高さ
const SHOT_DAMAGE := 6.0
const COMB_DAMAGE := 16.0
const STAB_DAMAGE := 11.5
const REAR_DAMAGE := 9.0
const COMB_PITCH := 2.1
const NAMES := {"chase": "追い撃ち", "comb": "櫛", "stab": "突き立て", "rear": "背後撃ち"}

var actor: Node3D
var fire: Fire
var look: Node
## 班。state = docked / out / work / home
var squads := {}
var bugs := {}                   # 番号 -> 1基ぶん
var alerts: Array[Dictionary] = []   # これから来る当たり [kind, eta, key, at, way]
var cool := 0.0                  # 収まってから、次に飛べるまで
var chart := {}                  # 使った技の数(試行の集計)
var root: Node3D
var furious := false
var high := 0.0                  # 自機の足の高さ
var _rng := RandomNumberGenerator.new()
var _seq := 0
var _mark := Vector3.ZERO        # なめらかに追う自機の位置
var _player := Vector3.ZERO
var _run := Vector3.ZERO


func setup(a: Node3D, target: Node3D, f: Fire) -> void:
	actor = a
	root = target
	fire = f
	look = a.look
	for s: String in ["L", "R"]:
		squads[s] = {"state": "docked", "t": 0.0, "plan": [], "k": 0, "open": 0.0, "closing": 1.0}
	for n in range(1, 13):
		bugs[n] = {"state": "docked", "at": Vector3.ZERO, "vel": Vector3.ZERO, "turn": Quaternion.IDENTITY, "goal": Vector3.ZERO, "face": Vector3.FORWARD, "t": 0.0, "lamp": 1.0, "fin": 0.0, "still": false, "quick": 1.0}
	_rng.randomize()


func seed_with(n: int) -> void:
	_rng.seed = n


func away(s: String) -> bool:
	return squads[s].state != "docked"


func busy() -> bool:
	return away("L") or away("R")


## 子機が飛び立ってから、撃ち終わるまで
func working() -> bool:
	return squads.L.state in ["opening", "out", "work"] or squads.R.state in ["opening", "out", "work"]


## 背中へ回した子機が、まだ撃ち終わっていない
func guarding() -> bool:
	for s: String in squads:
		if squads[s].state in ["opening", "out", "work"] and "rear" in squads[s].plan:
			return true
	return false


## もうすぐ子機の当たりが来る。本体の技は、この間を外して始める
func pressing() -> bool:
	for a in alerts:
		if a.kind != "shot" and float(a.eta) < 0.6:
			return true
	return false


## 今、何基が砲を離れているか
func count_out() -> int:
	var k := 0
	for n: int in bugs:
		k += 1 if bugs[n].state != "docked" else 0
	return k


## 花びらが開き切った所で呼ぶ。plan は技の名前の列
func launch(s: String, plan: Array) -> void:
	squads[s].state = "out"
	squads[s].t = 0.0
	squads[s].plan = plan
	squads[s].k = 0
	_seq += 1
	squads[s]["seq"] = _seq


static func _ids(s: String) -> Array:
	return range(1, 7) if s == "L" else range(7, 13)


func recall(s: String) -> void:
	if squads[s].state in ["out", "work"]:
		_go_home(s)


func _go_home(s: String) -> void:
	squads[s].state = "home"
	squads[s].t = 0.0
	for n: int in _ids(s):
		if bugs[n].state != "docked":
			bugs[n].state = "home"
			bugs[n].t = -0.09 * ((n - 1) % 6)
			bugs[n].still = false
			bugs[n].quick = 1.0


## 機体が倒れた。支えを失って落ちる
func drop_all() -> void:
	alerts.clear()
	for n: int in bugs:
		if bugs[n].state != "docked":
			bugs[n].state = "dead"
			bugs[n].vel = (bugs[n].vel as Vector3) * 0.5 + Vector3(_rng.randfn() * 1.2, 1.0, _rng.randfn() * 1.2)
			bugs[n]["spin"] = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * _rng.randf_range(1.5, 4.0)
	for s: String in squads:
		if squads[s].state != "docked":
			squads[s].state = "dead"


## 砲に付いたままの外板が、衝撃で外れて落ちる(撃破の時だけ)
func shed(s: String) -> void:
	if squads[s].state != "docked":
		return
	squads[s].state = "dead"
	for n: int in _ids(s):
		var b: Dictionary = bugs[n]
		var from: Transform3D = actor.dock(n)
		b.turn = from.basis.get_rotation_quaternion()
		b.at = from.origin + from.basis.z * HEART
		var out := (b.at as Vector3) - root.global_position
		var clear := (b.at as Vector3) - _player      # 自機の上には落とさない
		out = Vector3(out.x, 0.0, out.z).normalized() + Vector3(clear.x, 0.0, clear.z).normalized()
		b.vel = Vector3(out.x, 0.0, out.z).normalized() * _rng.randf_range(1.6, 3.4) + Vector3(_rng.randfn() * 0.6, _rng.randf_range(0.8, 3.0), _rng.randfn() * 0.6)
		b["spin"] = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * _rng.randf_range(1.5, 4.0)
		b.state = "dead"
		b.t = 0.0


func advance(dt: float, player: Vector3, run: Vector3) -> void:
	alerts.clear()
	cool = maxf(0.0, cool - dt)
	_player = Vector3(player.x, 0.0, player.z)
	high = player.y
	_run = run
	_mark = _mark.lerp(_player, 1.0 - exp(-dt * 5.0)) if _mark != Vector3.ZERO else _player
	for s: String in squads:
		var q: Dictionary = squads[s]
		q.t = float(q.t) + dt
		match q.state:
			"out":
				_leave(s, q)
			"work":
				if int(q.k) >= (q.plan as Array).size():
					_go_home(s)
				else:
					var kind: String = q.plan[q.k]
					call("_" + kind, s, q)
					if float(q.t) >= float(q["end"]):
						q.k = int(q.k) + 1
						_start(s, q)
			"home":
				var all := true
				for n: int in _ids(s):
					all = all and bugs[n].state == "docked"
				if all:
					q.closing = move_toward(q.closing, 1.0, dt / 0.28)
					if q.closing >= 1.0:
						q.state = "docked"
						cool = 9.0
						fire.sound("load")
		for i in 6:
			var g: Dictionary = actor.guns[s]
			if q.state == "docked":
				g.op[i] = 0.0
			elif q.state != "dead" and q.state != "opening":
				g.op[i] = OPEN * (1.0 - smoothstep(0.0, 1.0, q.closing))
			var n := i + 1 if s == "L" else i + 7
			g.fin[i] = bugs[n].fin
	for n: int in bugs:
		if bugs[n].state != "docked":
			_fly(n, bugs[n], dt)


func _start(s: String, q: Dictionary) -> void:
	q.t = 0.0
	q["end"] = 99.0
	_seq += 1
	q["seq"] = _seq
	q["fired"] = {}
	q["side"] = 1.0 if _rng.randf() < 0.5 else -1.0
	if int(q.k) < (q.plan as Array).size():
		var kind: String = NAMES[q.plan[q.k]]
		chart[kind] = int(chart.get(kind, 0)) + 1


## 花びらの先へ、順に飛び出す
func _leave(s: String, q: Dictionary) -> void:
	q.state = "out"
	q.closing = 0.0
	var ids := _ids(s)
	for i in 6:
		var b: Dictionary = bugs[ids[i]]
		if b.state == "docked" and float(q.t) >= 0.07 * i:
			var from: Transform3D = actor.dock(ids[i])
			b.turn = from.basis.get_rotation_quaternion()
			b.at = from.origin + from.basis.z * HEART
			b.vel = from.basis.z * 13.0 + Vector3.UP * 2.0
			b.goal = b.at + from.basis.z * 3.2 + Vector3.UP * 0.8
			b.face = from.basis.z
			b.state = "fly"
			b.t = 0.0
			b.still = false
			b.quick = 1.0
			fire.sound("launch", -2.0 if i > 0 else 0.0, 1.0 + 0.04 * i)
			fire.dust.smoke(from.origin + from.basis.z * 0.3, -from.basis.z, 0.35, 2)
	if float(q.t) >= 0.95:
		q.state = "work"
		_start(s, q)


## 自機から見て、ボスのいる向き
func _toward() -> Vector3:
	var d := Vector3(root.global_position.x, 0.0, root.global_position.z) - _mark
	return d.normalized() if d.length() > 0.3 else Vector3.FORWARD


## 機体の中を通らない高さへ直す
func _clear(p: Vector3) -> Vector3:
	var off := Vector2(p.x - root.global_position.x, p.z - root.global_position.z)
	if off.length() < 5.0:
		p.y = maxf(p.y, lerpf(TOP, p.y, smoothstep(3.4, 5.0, off.length())))
	return p


func _alert(kind: String, eta: float, key: String, at: Vector3, way: Vector3 = Vector3.ZERO) -> void:
	if eta > -0.05:
		alerts.append({"kind": kind, "eta": eta, "end": eta + 0.08, "key": key, "at": at, "way": way})


func _pull() -> float:
	return 1.0 / (Tuning.tempo * (Tuning.fury_tempo if furious else 1.0))


# --- 追い撃ち: 自機の前の弧に散り、1基ずつ狙って撃つ ----------------------------

func _chase(s: String, q: Dictionary) -> void:
	var beat := 0.70 * _pull()
	var t := float(q.t)
	var ids := _ids(s)
	var ahead := _toward()
	q["end"] = 1.05 + beat * 6.0 + 0.25
	# 機体の手前に散る。機体に近い相手には、左右へ広く開いて囲む
	var room := _mark.distance_to(Vector3(root.global_position.x, 0.0, root.global_position.z))
	var ring := clampf(room - 4.0, 3.3, 5.6)
	var wide := lerpf(84.0, 52.0, smoothstep(5.0, 9.0, room))
	for i in 6:
		var b: Dictionary = bugs[ids[i]]
		var at := 1.05 + beat * i
		var turn := deg_to_rad(lerpf(-wide, wide, float((i * 2) % 6 + (1 if i >= 3 else 0)) / 5.0) * float(q.side))
		if not b.still:
			var out := ahead.rotated(Vector3.UP, turn)
			# 待つ機体は、本体の上の空に高く控える。次に撃つ1基だけが、低く前へ出て来る
			# 機体に近い相手には、体力の表示に隠れない高さまで下げ、撃つ1基は相手の斜め横の上へ出る(機体に埋まらない)
			var next := at - t < beat + 0.30 and at - t > -0.20
			var open := smoothstep(4.5, 8.5, room)
			if next:
				if absf(turn) < deg_to_rad(62.0) and room < 7.0:
					out = ahead.rotated(Vector3.UP, deg_to_rad(62.0) * (signf(turn) if absf(turn) > 0.01 else 1.0))
				b.goal = _mark + out * ring * 0.84 + Vector3.UP * (lerpf(3.4, 2.3, open) + 0.25 * (i % 3))
			else:
				var row := 1.0 if s == "R" else 0.0       # 両方の班が出ている時は、後ろの班が一段高く、半分ずれて待つ
				out = ahead.rotated(Vector3.UP, turn + deg_to_rad(wide / 5.0) * row)
				b.goal = _mark + out * (ring + 0.5 * row) + Vector3.UP * (lerpf(4.9, 6.7, open) + 0.9 * row + 0.25 * (i % 2) + 0.10 * sin(t * 2.6 + i))
		# 3基に1基は、走る先を狙う(ハードだけ)。同じ向きへ走り続けるだけでは抜けられない
		var read := _run * 0.26 * Tuning.foresee if i % 3 == 2 else Vector3.ZERO
		_shoot(s, q, i, b, at, _player + read + Vector3.UP * 0.95, SHOT_DAMAGE, "追い撃ち", 14.0)


## 1基が灯りを強め、止まり、撃つまで。撃つ瞬間の秒 at
func _shoot(s: String, q: Dictionary, i: int, b: Dictionary, at: float, aim: Vector3, damage: float, tag: String, reach: float) -> void:
	var t := float(q.t)
	var left := at - t
	if left <= 0.45 and left > 0.0:
		if not q.fired.has("c%d" % i):
			q.fired["c%d" % i] = true
			if tag != "櫛" or i % 6 == 0:
				fire.sound("charge")
		b.lamp = 1.0 + 1.6 * (1.0 - left / 0.45)
	if left > 0.24:
		b.face = (aim - (b.at as Vector3)).normalized()
		b.quick = 1.0 if left > 0.45 else 2.2
	elif left > 0.0 and not b.still:
		b.still = true
		b["lock"] = (aim - (b.at as Vector3)).normalized()
		b.face = b.lock
	if left > -0.05 and left < 0.95:
		_alert("shot", left, "%s/%d/%d" % [tag, int(q.seq), i], b.at, b.face)
	if left <= 0.0 and not q.fired.has(i):
		q.fired[i] = true
		_blast(b, damage, tag, reach)


func _blast(b: Dictionary, damage: float, tag: String, reach: float) -> void:
	var way: Vector3 = b.get("lock", b.face)
	var from: Vector3 = b.at + way * (NOSE - HEART)
	var to := from + way * reach
	if way.y < -0.01 and to.y < 0.03:
		to = from + way * ((0.03 - from.y) / way.y)
		fire.dust.dust(to, 0.35, Vector3(way.x, 0.0, way.z))
		fire.sound("arc", -4.0)
	fire.beam(from, to, 0.11, 0.20)
	fire.sound("ray", 1.5 if tag == "櫛" else 0.0)
	if Fire.touches(from, to, _player + Vector3.UP * high, 0.12):
		fire.hit(damage, way, false, tag, true)
	b.vel = (b.vel as Vector3) - way * 6.0
	b.lamp = 0.35
	b.still = false


# --- 櫛: 6基が一列に並び、平行な光を同時に撃つ。半分ずれて、もう一度 -------------------

func _comb(s: String, q: Dictionary) -> void:
	var t := float(q.t)
	var first := 1.35 * _pull()
	var second := first + 0.85 * _pull()
	q["end"] = second + 0.35
	var ids := _ids(s)
	if not q.fired.has("set"):
		q.fired["set"] = true
		q["axis"] = _toward()
		q["center"] = _player
		q["slip"] = _rng.randf_range(-0.35, 0.35)
	var volley := 0 if t < first + 0.12 else 1
	var at := first if volley == 0 else second
	if at - t > 0.42 and volley == 0:
		q.axis = (q.axis as Vector3).slerp(_toward(), 0.06).normalized()
		q.center = _player
	elif volley == 1 and at - t > 0.42:
		q.center = (q.center as Vector3).lerp(_player, 0.15)
	var axis: Vector3 = q.axis
	var line := Vector3.UP.cross(axis)
	var center: Vector3 = q.center
	# 機体のすぐそばに居る相手へは、機体の上から、急な角度で撃ち下ろす
	var near := smoothstep(7.6, 6.2, center.distance_to(Vector3(root.global_position.x, 0.0, root.global_position.z)))
	var way := (-axis * lerpf(3.7, 1.8, near) + Vector3.DOWN * lerpf(2.9, 5.9, near)).normalized()
	var shift := float(q.slip) + (COMB_PITCH * 0.5 if volley == 1 else 0.0) * float(q.side)
	for i in 6:
		var b: Dictionary = bugs[ids[i]]
		var foot := center + line * ((i - 2.5) * COMB_PITCH + shift) + Vector3.UP * 0.8
		if not b.still:
			b.goal = foot - way * lerpf(4.7, 6.2, near)
			b.quick = 1.6 if volley == 1 else 1.0
		var left := at - t
		b.face = way
		if left <= 0.5 and left > 0.0:
			b.lamp = 1.0 + 1.6 * (1.0 - left / 0.5)
			if not q.fired.has("h%d" % volley):
				q.fired["h%d" % volley] = true
				fire.sound("charge", 2.0)
		if left <= 0.16 and left > 0.0 and not b.still:
			b.still = true
			b["lock"] = way
		if left <= 0.0 and not q.fired.has(i + volley * 6):
			q.fired[i + volley * 6] = true
			_blast(b, COMB_DAMAGE, "櫛", 14.0)
	var eta := at - t
	if eta < 0.95 and eta > -0.05:
		# 光と光の間へ入るための、いちばん近い横の向き
		var x := (_player - center).dot(line) - shift
		var slot := roundf(x / COMB_PITCH) * COMB_PITCH    # 光は (i-2.5) に並ぶので、まん中の隙間は 0 の所
		_alert("comb", eta, "櫛/%d/%d" % [int(q.seq), volley], center, line * (slot - x))


# --- 突き立て: 頭の上へ1基ずつ回り、真下へ刺さる ----------------------------------

func _stab(s: String, q: Dictionary) -> void:
	var t := float(q.t)
	var beat := 0.72 * _pull()
	var ids := _ids(s)
	q["end"] = 1.1 + beat * 6.0 + 1.15
	for i in 6:
		var b: Dictionary = bugs[ids[i]]
		var at := 1.1 + beat * i          # 床に着く秒
		var left := at - t
		if b.state == "stuck":
			if left < -0.95:
				b.state = "fly"
				b.vel = Vector3.UP * 9.0
				fire.sound("pull", -4.0, 1.35)
				b.lamp = 1.0
				fire.dust.dust(b.at, 0.5, Vector3.ZERO)
			continue
		if left < -0.9:
			b.face = Vector3.DOWN.lerp(_toward(), 0.6).normalized()
			b.goal = _clear(_mark + _toward().rotated(Vector3.UP, (i - 2.5) * 0.42) * 5.6 + Vector3.UP * (7.0 + 0.3 * (i % 2)))
			continue
		if left > 0.74:
			b.goal = _clear(_mark + _toward().rotated(Vector3.UP, deg_to_rad((i - 2.5) * 22.0)) * 3.2 + Vector3.UP * (5.2 + 0.2 * (i % 2)))
			b.face = (_player - (b.at as Vector3)).normalized()
			continue
		if left > 0.40:
			# 頭の上へ。3基に1基は、走る先を読む。同じ向きへ走り続けるだけでは抜けられない
			b.goal = _player + _run * (0.45 if i % 3 == 2 else 0.05) + Vector3.UP * 6.0
			b.goal.y = maxf(b.goal.y, 6.0)
			b.quick = 3.0
			b.face = Vector3.DOWN
			b.lamp = 2.2
			if not q.fired.has("c%d" % i):
				q.fired["c%d" % i] = true
				fire.sound("charge")
		elif left > 0.16:
			if not b.still:
				b.still = true
				b["lock"] = Vector3.DOWN
				b["spot"] = Vector3(b.at.x, 0.0, b.at.z)
		elif b.still or b.state == "dive":
			b.still = false
			if b.state != "dive":
				fire.sound("sweep", -5.0, 1.5)
			b.state = "dive"
			b.face = Vector3.DOWN
			b.at = Vector3(b.spot.x, lerpf(NOSE - HEART - 0.65, 6.0, pow(clampf(left / 0.16, 0.0, 1.0), 0.8)), b.spot.z)
			b.vel = Vector3.ZERO
			if left <= 0.0:
				b.state = "stuck"
				b.lamp = 0.3
				fire.wave(b.spot, "small", STAB_DAMAGE, false, "突き立て", 0.55)
				fire.sound("spade", -3.0, 1.2)
		if left > -0.05 and left < 1.2:
			var spot: Vector3 = b.get("spot", Vector3(b.goal.x, 0.0, b.goal.z)) if b.still or b.state == "dive" else Vector3(b.goal.x, 0.0, b.goal.z)
			_alert("stab" if i % 3 != 2 else "stab_read", left, "突き立て/%d/%d" % [int(q.seq), i], spot)


# --- 背後撃ち: 機体の両脇を回って背中の上へ並び、狙いの線を引いてから順に撃つ ----------------

func _rear(s: String, q: Dictionary) -> void:
	var t := float(q.t)
	var beat := 0.38 * _pull()
	var first := 1.55 * _pull()
	var ids := _ids(s)
	q["end"] = first + beat * 6.0 + 0.30
	var middle := Vector3(root.global_position.x, 0.0, root.global_position.z)
	var back := -(root.global_transform.basis.z * Vector3(1, 0, 1)).normalized()
	var side := Vector3.UP.cross(back)
	for i in 6:
		var b: Dictionary = bugs[ids[i]]
		var wing := -1.0 if i % 2 == 0 else 1.0        # 左右の脇へ3基ずつ
		var at := first + beat * i
		var left := at - t
		if not b.still:
			if t < 0.50 * _pull():
				b.goal = middle + side * wing * (5.6 + 0.4 * (i / 2)) + Vector3.UP * (3.6 + 0.6 * (i / 2))
				b.face = back
				b.quick = 1.3
			else:                                  # 尻の上に、背中を守る弧で並ぶ。相手からは、機体の上に見える
				b.goal = middle + back * (3.7 - 0.45 * (i / 2)) + side * wing * (0.85 + 1.45 * (i / 2)) + Vector3.UP * (7.5 - 0.45 * (i / 2) + 0.06 * sin(t * 3.0 + i))
				b.quick = 1.5
				b.face = (_player + Vector3.UP * 0.8 - (b.at as Vector3)).normalized()
		var aim := _player + Vector3.UP * 0.8
		b["sight"] = clampf(1.0 - (left - 0.20) / 0.45, 0.0, 1.0) if left > 0.0 and left < 0.65 else 0.0
		_shoot(s, q, i, b, at, aim, REAR_DAMAGE, "背後撃ち", 14.0)
		if left <= 0.0:
			b["sight"] = 0.0


# --- 1基の動き ------------------------------------------------------------------

func _fly(n: int, b: Dictionary, dt: float) -> void:
	b.t = float(b.t) + dt
	var at: Vector3 = b.at
	var vel: Vector3 = b.vel
	var turn: Quaternion = b.turn
	b.fin = move_toward(b.fin, SPREAD if b.state in ["fly", "dive", "stuck"] else 0.0, dt * 160.0)
	b.lamp = move_toward(b.lamp, 1.0, dt * 1.4)
	match b.state:
		"dead":
			if at.y > 0.345:
				vel.y -= 14.0 * dt
				at += vel * dt
				var spin: Vector3 = b.get("spin", Vector3.UP)
				turn = Quaternion(spin.normalized(), spin.length() * dt) * turn
				if at.y <= 0.34:
					at.y = 0.34
					fire.dust.thud(at, 0.55)
					fire.sound("clatter", -3.0, 1.24)
			else:
				# 床に寝る
				var z := turn * Vector3.BACK
				turn = turn.slerp(_facing(Vector3(z.x, 0.0, z.z).normalized() if Vector2(z.x, z.z).length() > 0.1 else Vector3.BACK), 1.0 - exp(-dt * 9.0))
			b.lamp = maxf(0.0, b.lamp - dt * 2.4)
		"stuck", "dive":
			turn = turn.slerp(_facing(Vector3.DOWN), 1.0 - exp(-dt * 26.0))
		"home":
			var dock: Transform3D = actor.dock(n)
			var seat := dock.origin + dock.basis.z * HEART
			if float(b.t) > 0.0:
				var slide: float = b.get("slide", 0.0)
				var rest := dock.basis.get_rotation_quaternion()
				if slide <= 0.0:
					var wait := seat + dock.basis.z * PRE
					var gap := wait - at
					vel = vel.lerp((gap * 8.0).limit_length(SPEED * 1.4), 1.0 - exp(-dt * 11.0))
					at += vel * dt
					turn = turn.slerp(rest, 1.0 - exp(-dt * 12.0))
					if gap.length() < 0.22 and turn.angle_to(rest) < 0.14 or float(b.t) > 1.6:
						b["slide"] = 0.001
						b["from"] = at
						b["was"] = turn
				else:
					slide = minf(1.0, slide + dt / 0.24)
					b.slide = slide
					var u := slide * slide
					at = (b.from as Vector3).lerp(seat, u)
					turn = (b.was as Quaternion).slerp(rest, minf(1.0, slide * 1.6))
					if slide >= 1.0:
						b.state = "docked"
						b.fin = 0.0
						b.lamp = 1.0
						b.erase("slide")
						actor.loose.erase(n)
						look.lamp("Funnel%d" % n, 1.0)
						fire.sound("dock")
						return
		_:
			var goal: Vector3 = b.goal
			if b.still:
				vel *= exp(-dt * 26.0)
			else:
				var want := ((goal - at) * 4.6 * float(b.quick)).limit_length(SPEED * float(b.quick))
				vel = vel.lerp(want, 1.0 - exp(-dt * 7.0 * float(b.quick)))
			at += vel * dt
			at.y = maxf(at.y, 0.7)
			turn = turn.slerp(_facing(b.face), 1.0 - exp(-dt * (13.0 if not b.still else 30.0)))
	b.at = at
	b.vel = vel
	b.turn = turn
	var basis := Basis(turn)
	actor.loose[n] = Transform3D(basis, at - basis.z * HEART)
	look.lamp("Funnel%d" % n, b.lamp)


static func _facing(way: Vector3) -> Quaternion:
	var up := Vector3.UP if absf(way.y) < 0.97 else Vector3.FORWARD
	var x := up.cross(way).normalized()
	return Basis(x, way.cross(x), way).get_rotation_quaternion()


## 描くコマごとに、影と噴射の火を出す
func draw() -> void:
	for n: int in bugs:
		var b: Dictionary = bugs[n]
		if b.state == "docked":
			continue
		var at: Vector3 = b.at
		var z := (b.turn as Quaternion) * Vector3.BACK
		var flat := Vector2(z.x, z.z).length()
		if b.state != "stuck":
			fire.shade(at, atan2(z.x, z.z), Vector2(0.42, 0.42 + 1.1 * flat), maxf(0.0, at.y - 0.3))
		var heat := clampf((float(b.lamp) - 1.0) / 1.6, 0.0, 1.0)
		if heat > 0.02:
			# 撃つ前、砲口に光がたまる
			var tip := at + z * (NOSE - HEART)
			var size := 0.10 + 0.24 * heat
			fire.streak(tip - z * size * 0.6, tip + z * size * 1.5, size, Color(Fire.AMBER, 0.35 + 0.6 * heat), 0.0, 0.0, 30.0, 0.35 + 0.5 * heat)
		if float(b.get("sight", 0.0)) > 0.01 and z.y < -0.05:
			# 狙いの線。止まった後は動かないので、線から外れれば当たらない
			var tip := at + z * (NOSE - HEART)
			var far := tip + z * ((0.04 - tip.y) / z.y)
			fire.streak(tip, far, 0.05 + 0.03 * float(b.sight), Color(1.0, 0.30, 0.16, 0.25 + 0.6 * float(b.sight)), 0.0, 0.0, 0.0, 0.8)
		if b.state in ["fly", "home", "dive"]:
			var speed := (b.vel as Vector3).length() if b.state != "dive" else 20.0
			var tail := at - z * (HEART - 0.05)
			fire.streak(tail, tail - z * (0.22 + 0.055 * minf(speed, 16.0)), 0.10, Color(Fire.HOT, 0.85), 0.9, 0.0, 0.0, 0.7)
