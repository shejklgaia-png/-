extends "res://quad_gate/quad_moves.gd"
## クアッド2機の、新しい戦闘の進行。登場、よろけ、脚の破壊、撃破は前からの動作(GLB)を使い、技は式で作る動き(quad_poser.gd)で出す。
## 技の表は機体ごとのファイル(quad_grey.gd、quad_green.gd)。当たりは、見えている砲身、車輪、弾、床の衝撃波そのものだけ。
##  time 長さ / tracks 姿勢 / range 使う間合い / weight 選ばれやすさ / rest 次までの間
##  turn 車体を相手へ向けている時刻 / square 近い90度の向きで済ませる(砲塔で殴る技) / lock 狙いが決まる時刻 / rate 砲塔と車体の追う速さ
##  go 進み [[時刻, Vector3, つなぎ]…] / live 進む向きを、いつも相手の方から取る / reach 届かせる [決める時刻, 始め, 終わり, 先の長さ, 減らす上限, 足す上限]
##  bar 砲身の当たり / wheel 車輪の当たり [始め, 終わり, 威力, 吹っ飛び] / does その時刻に起きる事 [[時刻, 名前, 引数…]]
##  hull 車体の当たり(wheel と同じ並び。どちらか1回) / guns 機銃 [[始め, 終わり]] 1門の毎秒の数 rpm、威力 chip、続けて当たる間 bite、弾着の距離 far(0なら相手の所)、走る相手からの遅れの上限 trail / slack 隙 [始め, 終わり] / parts 当てに行く部位(head 砲塔と砲、FL など脚、"" 本体)。隙の間は共通のカウンターが付く
const Fire = preload("res://quadtwin_gate/quadtwin_fire.gd")
const Ground = preload("res://quadtwin_gate/quadtwin_ground.gd")
const Poser = preload("res://quad_gate/quad_poser.gd")
const DuelDrive = preload("res://quad_gate/quad_duel_drive.gd")
const Wreck = preload("res://quad_gate/quad_wreck.gd")
const Tuning = preload("res://quad_gate/quad_duel_tuning.gd")
const BAR := 0.24
var poser := Poser.new()
var fire := Fire.new()
var health := 1.0
var automatic := true
var recover := 1.0                   # 隙から立ち直る速さ
var pace := 1.0                      # 技と技の間の倍率(quad_duel_tuning.gd の rest)
var slack := 0.0
var attack_serial := 0
var last := ""
var counts := {}
var kind := "QUAD"                   # 機体の型
var _wreck: Wreck
var _snapped := {}                   # 折れた脚
var _table := {}
var _way := 0.0                      # 進む向き(世界)。決めた後は変えない
var _base := 0.0
var _extra := INF
var _velocity := Vector3.ZERO
var _done := 0
var _bar := PackedVector3Array()
var _rims := PackedVector3Array()
var _belly := PackedVector3Array()
var _hit := {}
var _due := [0.0, 0.0]
var _bite := 0.0
var _rounds := 0
var _furrows: Array[Dictionary] = []
var _ploughed := false
var _next := ""
var _clung := 0.0
var _puff := 0.0
var _aimed := false
var _here := Vector3.ZERO


func make_table() -> Dictionary:
	return {}


func setup(target: Node3D, actor: Actor) -> void:
	super.setup(target, actor)
	poser.rest = actor.rest_stance()
	actor.poser = poser
	_table = make_table()
	for key: String in _table:
		poser.add("@" + key, _table[key].time, _table[key].tracks)


func arm(world: Node3D) -> void:
	fire.setup(world)
	# 床を走る割れと、続けて落ちる砲弾のために、衝撃波の係を足す
	for i in 5:
		var g := Ground.new(float(Fire.WAVES.lob[0]) + Fire.RADIUS, Fire.WAVES.lob[1])
		world.add_child(g)
		fire._pool.lob.append(g)


func title() -> String:
	return id.trim_suffix("*") if phase == "attack" else super.title()


func stop() -> void:
	super.stop()
	fire.clear()


func menacing() -> bool:
	return fire.inbound() or not _furrows.is_empty() or phase == "attack" and clip_time < float(_m.get("danger", 0.0))


## いまの技で当てに行く部位のうち、ロックできる物。"" は本体。共通のカウンターはここだけに付く
func striking_parts() -> Array:
	var out := []
	for part: String in _m.get("parts", []):
		out.append("leg_" + _real(part).replace("_", "").to_lower() if part in Poser.WHEELS else part)
	return out


# --- 選ぶ ---------------------------------------------------------------

func _gap(p: Vector3) -> float:
	return _floor(p - _root.global_position).length()


## 脚が折れると、その脚で当てに行く技だけが無くなる。左右どちらでも出せる技は、残った側で出す。返すのは出せる向き(true は左右を入れ替えた形)
func _sides(m: Dictionary) -> Array:
	var ways := []
	for flip: bool in ([false, true] if bool(m.get("sided", false)) else [false]):
		if m.get("parts", []).all(func(part: String) -> bool: return not _snapped.has(_other(part) if flip else part)):
			ways.append(flip)
	return ways


func _other(part: String) -> String:
	return part.left(1) + ("L" if part.ends_with("R") else "R") if part in ["FL", "FR", "RL", "RR"] else part


func break_leg(part: String, count: int) -> float:
	_snapped[part.trim_prefix("leg_").to_upper()] = true
	return super.break_leg(part, count)


func _fits(key: String, distance: float) -> bool:
	var m: Dictionary = _table[key]
	# 主砲か脚を失って技が減ったら、残った技を近くからも出す
	var near: float = m.range.x * (0.45 if not cannon or broken >= 2 else 1.0)
	if distance < near or distance > m.range.y or bool(m.get("late", false)) and health > Tuning.LATE:
		return false
	if _sides(m).is_empty():
		return false
	return cannon or not bool(m.get("main", false))


## その技を、何回前に出したか
func _ago(key: String) -> int:
	return _recent.size() - _recent.rfind(key) if _recent.has(key) else 9


func _pick(player_pos: Vector3) -> String:
	var distance := _gap(player_pos)
	var total := 0.0
	var odds := {}
	for key: String in _table:
		var w := float(_table[key].weight)
		if w <= 0.0 or not _fits(key, distance):
			continue
		var ago := _ago(key)
		if _table[key].has("kin"):                       # 出だしが似た技は、どちらかが出たばかりなら両方控える
			ago = mini(ago, _ago(_table[key].kin) + 1)
		w *= [0.0, 0.02, 0.2, 0.45, 0.8][ago] if ago <= 4 else 1.0       # ほかに出せる技が無い時だけ、同じ技を続ける
		if w > 0.0:
			odds[key] = w
			total += w
	var roll := _rng.randf() * total
	for key: String in odds:
		roll -= odds[key]
		if roll <= 0.0:
			return key
	return ""


func _choose(player_pos: Vector3) -> String:
	if _over or not automatic:
		return ""
	if _next != "":
		var forced := _next
		_next = ""
		return forced
	return _pick(player_pos)


func _begin(key: String) -> void:
	id = key
	last = key
	attack_serial += 1
	counts[key] = int(counts.get(key, 0)) + 1
	_m = _table[key]
	_recent.append(key)
	if _recent.size() > 4:
		_recent.pop_front()
	phase = "attack"
	var ways := _sides(_m)
	poser.flip = bool(_m.get("sided", false)) and (_rng.randf() < 0.5 if ways.size() != 1 else ways[0])
	poser.quarter = 0
	_base = _root.rotation.y
	if _m.get("square", false):
		poser.quarter = posmod(roundi(angle_difference(_root.rotation.y, _bearing(_foe)) / (PI * 0.5)), 4)
	_locked = false
	_aimed = false
	_extra = INF
	_done = 0
	_hit.clear()
	_bar.clear()
	_rims.clear()
	_belly.clear()
	_due = [0.0, 0.035]
	_rounds = 0
	_bite = 0.0
	_way = _bearing(_foe)
	_spot = _floor(_foe)
	_velocity = Vector3(_drive.motion.x, 0.0, _drive.motion.y)
	_drive.motion = Vector2.ZERO
	_show("@" + key, 0.0, float(_m.get("join", 0.30)))


# --- 進める --------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
	if slack > 0.0:
		dt *= recover
	var t0 := clip_time
	var t := t0 + dt
	var lock := float(_m.get("lock", 9.0))
	var rate := float(_m.get("rate", 1.0))
	var frozen := t >= lock
	for span: Vector2 in _m.get("again", []):       # もう一度狙い直す間
		if t >= span.x and t < span.y:
			frozen = false
	for span: Vector2 in _m.get("freeze", []):
		if t >= span.x and t < span.y:
			frozen = true
	if not frozen:
		var chase := float(_m.get("chase", 0.0))
		_spot = _floor(player_pos) if chase <= 0.0 or t < float(_m.get("slow", 0.0)) else _spot.move_toward(_floor(player_pos), chase * dt)
		var trail := float(_m.get("trail", 0.0))            # 走る相手から遅れてよい長さの上限
		if trail > 0.0 and _spot.distance_to(_floor(player_pos)) > trail:
			_spot = _spot.move_toward(_floor(player_pos), _spot.distance_to(_floor(player_pos)) - trail)
		_way = _bearing(_spot)
	_locked = frozen
	for span: Vector2 in _m.get("turn", []):
		if t >= span.x and t < span.y:
			_face(_way - poser.quarter * PI * 0.5, TURN * rate, dt)
	var still: Vector2 = _m.get("still", Vector2(99.0, 99.0))
	if not _m.get("held", false) and not (t > still.x and t < still.y):
		_track(_spot, TRAVERSE * rate, dt)
	_advance(t0, t, dt, player_pos)
	_gun_goals(t)
	var s: Array = _m.get("slack", [99.0, 99.0])
	slack = maxf(0.0, float(s[1]) - t) if t >= float(s[0]) else 0.0
	if _m.has("steam") and t > _m.steam.x and t < _m.steam.y and _puff <= -0.05:
		_puff = 0.03
		for x in [-0.9, 0.9]:
			fire.steam.plume(_actor.point("Turret", Vector3(x, 2.4, -0.34 - 0.46 * _rng.randf())), Vector3(x * 0.35, 1.0, -0.15).normalized().rotated(Vector3.UP, _root.rotation.y + _actor.aim), 0.55)
	passing = t > float(_m.get("through", Vector2(99, 99)).x) and t < float(_m.get("through", Vector2(99, 99)).y)
	if t < float(_m.time):
		_show(clip, t)
	else:
		slack = 0.0
		_after()


func _after() -> void:
	_next = str(_m.get("next", ""))
	_drive.motion = _flat(_velocity).limit_length(4.0)
	_idle(float(_m.rest) * pace)


## 表の進みで機体を動かす。速さの変わり方が車体の傾きになる
func _advance(t0: float, t: float, dt: float, player_pos: Vector3) -> void:
	var step := Vector3.ZERO
	if _m.has("go"):
		step = Poser.sample(_m.go, t) - Poser.sample(_m.go, t0)
		if poser.flip:
			step.x = -step.x
	if _m.has("reach"):
		var r: Array = _m.reach
		if is_inf(_extra) and t >= float(r[0]):
			var path: float = Poser.sample(_m.go, r[2]).z - Poser.sample(_m.go, t0).z if _m.has("go") else 0.0
			_extra = clampf(_gap(_spot) - float(r[3]) - path, -float(r[4]), float(r[5]))
		if not is_inf(_extra):
			step.z += _extra * (Poser.ease_of(_m.get("pull", "io"), clampf(inverse_lerp(r[1], r[2], t), 0.0, 1.0)) - Poser.ease_of(_m.get("pull", "io"), clampf(inverse_lerp(r[1], r[2], t0), 0.0, 1.0)))
	var turned := deg_to_rad(poser.number(clip, "face", t) - poser.number(clip, "face", t0)) if t0 > 0.0 or t > 0.0 else 0.0
	if turned != 0.0:
		_turn(turned)
	var at := _root.global_position
	if step != Vector3.ZERO:
		var yaw := _bearing(player_pos) if _m.get("live", false) else _way
		_put(_drive.step(_flat(_root.position), _flat(player_pos), _flat(step.rotated(Vector3.UP, yaw)), float(_m.get("keep", 0.0))))
	elif _velocity.length() > 0.3 and not _m.has("go"):
		_velocity = _velocity.move_toward(Vector3.ZERO, Drive.STOP_ACCEL * dt)
		_put(_drive.step(_flat(_root.position), _flat(player_pos), _flat(_velocity) * dt, Drive.KEEP))
	var now := (_root.global_position - at) / dt
	var push := now - _velocity
	_velocity = now
	_actor.lean((push / dt).limit_length(7.0).rotated(Vector3.UP, -_root.rotation.y), dt)
	_dust(push / dt, dt)


## 走る車輪の土煙。強く止まる時は、進む向きへ削って飛ばす
func _dust(push: Vector3, dt: float) -> void:
	_puff -= dt
	var speed := _velocity.length()
	if _puff > 0.0 or speed < 4.0:
		return
	_puff = 0.045
	var brake := push.dot(_velocity.normalized()) < -14.0
	skidding = brake
	for i in 4:
		var hub := _actor.point("Sphere_" + Actor.LEGS[i])
		if hub.y > Actor.WHEEL + 0.1:
			continue
		if brake:
			fire.dust.rooster(hub, _velocity.normalized(), clampf(speed / 12.0, 0.5, 1.2))
		elif _rng.randf() < 0.45:
			fire.dust.dust(hub, 0.55, -_velocity * 0.12)


func _gun_goals(t: float) -> void:
	if _m.has("shot"):                    # 主砲で狙う [狙い始め, 狙い切る, やめ始め, やめる, 狙う高さ]
		var h: Array = _m.shot
		_actor.goal[0] = _shot_goal(t) + Vector3.UP * float(h[4])
		_actor.level[0] = 0.0
		_actor.hold[0] = smoothstep(h[0], h[1], t) * (1.0 - smoothstep(h[2], h[3], t))
	if _m.has("guns"):
		var first: Vector2 = _m.guns[0]
		var end: Vector2 = _m.guns[-1]
		var on := smoothstep(first.x - 0.6, first.x - 0.12, t) * (1.0 - smoothstep(end.y + 0.02, end.y + 0.35, t))
		# 砲塔が遅れて回っている間も、機銃は狙った所へ首を振る。砲塔ごと振り回す技だけは、砲塔の向きに任せる
		var ahead := (_root.rotation.y + _actor.aim if _m.get("held", false) else _bearing(_spot)) + deg_to_rad(poser.number(clip, "tur", t))
		var far := float(_m.get("far", 0.0))
		if far <= 0.0:
			far = clampf(_gap(_spot), 4.5, 20.0)
		for i in [1, 2]:
			var out := ahead + deg_to_rad(poser.number(clip, "vy", t)) * (1.0 if i == 1 else -1.0)
			_actor.goal[i] = _floor(_root.global_position) + Vector3(sin(out), 0.0, cos(out)) * far + Vector3.UP * float(_m.get("high", 0.5))
			_actor.level[i] = 0.0
			_actor.hold[i] = on


## 主砲の狙う所。aside があれば、相手から見て横へ、その分だけ外す(m)
func _shot_goal(t: float) -> Vector3:
	var off := poser.number(clip, "aside", t)
	var out := _floor(_spot - _root.global_position).normalized()
	return _spot + Vector3.UP.cross(out) * off


# --- 当たり --------------------------------------------------------------

func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
	_impact.advance(dt)
	fire.home = _root.global_position
	_here = player_pos
	if phase == "attack" and not _over:
		var t := clip_time
		var does: Array = _m.get("does", [])
		while _done < does.size() and t >= float(does[_done][0]):
			var act: Array = does[_done]
			_done += 1
			callv(act[1], act.slice(2))
		_sweep_bar(t, player_pos)
		_sweep_rims(t, player_pos, dt)
		_sweep_hull(t, player_pos)
		_shoot_guns(t, dt, player_pos)
	_plough(dt)
	fire.advance(dt, player_pos)
	var out: Array[Dictionary] = []
	for h: Dictionary in fire.hits:
		if _over or h.tag == "地走り弾" and _ploughed:       # 床を走る割れは、1本につき1回だけ当たる
			continue
		_ploughed = _ploughed or h.tag == "地走り弾"
		out.append(h)
	fire.hits.clear()
	return out


func _push(way: Vector3, player_pos: Vector3) -> Vector3:
	var out := _floor(player_pos - _root.global_position).normalized()
	var push := _floor(way).normalized() + out
	return push if push.length() > 0.2 and push.dot(out) > 0.0 else out


func _sweep_bar(t: float, player_pos: Vector3) -> void:
	var m := _actor.muzzle(0)
	var now := PackedVector3Array([m.origin - m.basis.z.normalized() * 2.1, m.origin])
	var was := _bar if _bar.size() == 2 else now
	_bar = now
	for i in (_m.get("bar", []) as Array).size():
		var b: Array = _m.bar[i]
		if t < float(b[0]) or t > float(b[1]) or _hit.has("bar%d" % i):
			continue
		for s in 10:
			var u := (s + 1) / 10.0
			if Fire.touches(was[0].lerp(now[0], u), was[1].lerp(now[1], u), player_pos, BAR):
				_hit["bar%d" % i] = true
				fire.hit(b[2], _push(now[1] - was[1], player_pos), b[3], id)
				fire.sound("crush")
				break


func _sweep_rims(t: float, player_pos: Vector3, dt: float) -> void:
	var now := PackedVector3Array()
	for leg: String in Actor.LEGS:
		now.append_array([_actor.point("Knee_" + leg), _actor.point("Sphere_" + leg)])
	var was := _rims if _rims.size() == 8 else now
	_rims = now
	for i in (_m.get("wheel", []) as Array).size():
		var b: Array = _m.wheel[i]
		if t < float(b[0]) or t > float(b[1]) or _hit.has("rim%d" % i):
			continue
		for leg in 4:
			var way := now[leg * 2 + 1] - was[leg * 2 + 1]
			if way.length() < STRIKE * dt:
				continue
			for s in 8:
				var u := (s + 1) / 8.0
				var ball := was[leg * 2 + 1].lerp(now[leg * 2 + 1], u)
				if Fire.touches(ball, ball, player_pos, Actor.WHEEL) or Fire.touches(was[leg * 2].lerp(now[leg * 2], u), ball, player_pos, 0.34):
					_hit["rim%d" % i] = true
					fire.hit(b[2], _push(way, player_pos), b[3], id)
					fire.sound("crush")
					break
			if _hit.has("rim%d" % i):
				break


## 車体そのものの当たり。腹の下へ逃げ込んだ相手も、低い車体が押し飛ばす
func _sweep_hull(t: float, player_pos: Vector3) -> void:
	var now := PackedVector3Array([_actor.point("Chassis", Vector3(0, 1.45, 0.7)), _actor.point("Chassis", Vector3(0, 1.45, -0.7))])
	var was := _belly if _belly.size() == 2 else now
	_belly = now
	for i in (_m.get("hull", []) as Array).size():
		var b: Array = _m.hull[i]
		if t < float(b[0]) or t > float(b[1]) or _hit.has("rim%d" % i) or _hit.has("bar%d" % i):
			continue
		for s in 6:
			var u := (s + 1) / 6.0
			if Fire.touches(was[0].lerp(now[0], u), was[1].lerp(now[1], u), player_pos, 1.15):
				_hit["rim%d" % i] = true
				fire.hit(b[2], _push(now[0] - was[0], player_pos), b[3], id)
				fire.sound("crush")
				break


func _shoot_guns(t: float, dt: float, player_pos: Vector3) -> void:
	_bite -= dt
	var on := false
	for span: Vector2 in _m.get("guns", []):
		on = on or t >= span.x and t < span.y
	if not on:
		return
	for g in 2:
		_due[g] -= dt
		if _due[g] > 0.0:
			continue
		_due[g] += 1.0 / float(_m.get("rpm", 15.0))
		_rounds += 1
		var m := _actor.muzzle(g + 1)
		var way := m.basis.z.normalized()
		way = way.rotated(Vector3.UP, _rng.randfn(0.0, 0.012)).rotated(m.basis.x.normalized(), _rng.randfn(0.0, 0.010))
		var reach := (0.05 - m.origin.y) / way.y if way.y < -0.01 else 40.0
		reach = minf(reach, 40.0)
		fire.tracer(m.origin, way, reach)
		if _rounds % 2 == 0:
			fire._glow.append({"kind": "flame", "at": m.origin, "way": way, "long": 0.85, "wide": 0.17, "age": 0.0, "life": 0.05})
		if _rounds % 4 == 0:
			fire.sound("gun", -2.0)
		if reach < 39.0 and _rounds % 3 == 0:
			fire.dust.spout(m.origin + way * reach, 0.62)
		if _bite <= 0.0 and Fire.touches(m.origin, m.origin + way * reach, player_pos, 0.10):
			_bite = float(_m.get("bite", 0.11))
			fire.hit(_m.get("chip", 6.0), way, false, id, true)


# --- その時刻に起きる事 ------------------------------------------------------

## 主砲。way_out があれば、狙った所からその角度だけ横へ外す
func cannon_shot(damage: float, burst: String, blow: bool = true, size: float = 0.34, speed: float = 62.0) -> void:
	if not cannon:
		return
	var m := _actor.muzzle(0)
	var way := m.basis.z.normalized()
	fire.muzzle(m.origin, way, 1.15)
	fire.sound("cannon")
	fire.shell(m.origin, way, speed, size, damage, blow, burst, damage * 0.75, id)
	fire.dust.dust(_floor(_root.global_position) + _floor(way).normalized() * 2.6, 1.3, _floor(way) * 2.0)
	fire.jolts.append([_root.global_position, 0.45])


## 砲口の前ですぐはじける一発
func blast_here(ahead: float, size: String, damage: float) -> void:
	var m := _actor.muzzle(0)
	var way := m.basis.z.normalized()
	fire.muzzle(m.origin, way, 1.3)
	fire.sound("cannon")
	fire.sound("blast", 1.0)
	fire.wave(m.origin + _floor(way).normalized() * ahead, size, damage, true, id, 1.1)


## 砲口が床を打つ
func bar_slam(size: String, damage: float) -> void:
	var m := _actor.muzzle(0)
	fire.wave(m.origin, size, damage, true, id, 1.3)
	fire.dust.shards(m.origin, 9)
	fire.sound("crash")


## 放熱の熱風。ふたと腹の下から、床をはって四方へ抜ける
func exhaust(size: String, damage: float) -> void:
	fire.wave(_root.global_position, size, damage, true, id, 0.9)
	fire.sound("off")
	for i in 20:
		var a := TAU * i / 20.0
		var way := Vector3(sin(a), 0.0, cos(a))
		fire.steam.jet(_floor(_root.global_position) + way * 1.3 + Vector3.UP * 0.6, way, 1.3)


func belly(size: String, damage: float) -> void:
	fire.wave(_root.global_position, size, damage, true, id, 1.5)
	fire.sound("crash")


## 当たりの無い着地。leg は FL など、mine は左右を入れ替えた後の名前
func step_down(leg: String, size: float, sound: String = "stomp") -> void:
	fire.dust.thud(_floor(_actor.point("Sphere_" + _real(leg))), size)
	fire.sound(sound)
	if size >= 1.2:
		fire.jolts.append([_root.global_position, 0.3 * size])


func _real(leg: String) -> String:
	if poser.flip:
		leg = leg[0] + ("R" if leg[1] == "L" else "L")
	var q := Basis(Vector3.UP, poser.quarter * PI * 0.5) * Vector3(1.0 if leg[1] == "L" else -1.0, 0.0, 1.0 if leg[0] == "F" else -1.0)
	return ("F" if q.z > 0.0 else "R") + "_" + ("L" if q.x > 0.0 else "R")


func bump(size: float) -> void:
	var m := _actor.muzzle(0)
	fire.dust.dust(m.origin, size, _floor(m.basis.z) * 1.5)
	fire.dust.shards(m.origin, 4)
	fire.sound("step")


func sparks() -> void:
	var mid := (_actor.point("Sphere_F_L") + _actor.point("Sphere_F_R")) * 0.5
	fire.dust.shards(mid, 8)
	fire.dust.dust(mid, 1.2, _floor(_root.global_basis.z) * 2.0)
	fire.sound("crash", -2.0, 1.25)
	fire.jolts.append([mid, 0.6])


func noise(key: String, shift: float = 0.0, pitch: float = 1.0) -> void:
	fire.sound(key, shift, pitch)


func smoke_barrel(size: float) -> void:
	var m := _actor.muzzle(0)
	fire.dust.smoke(m.origin, Vector3.UP * 0.3, size, 4)


## 床を走る割れ。狙った向きへ、毎秒 speed で進みながら続けてはじける
func furrow(damage: float, speed: float, long: float) -> void:
	var m := _actor.muzzle(0)
	var way := _floor(_spot - m.origin).normalized()
	fire.muzzle(m.origin, m.basis.z.normalized(), 1.35)
	fire.sound("cannon", 1.0, 0.9)
	_ploughed = false
	_furrows.append({"at": _floor(m.origin) + way * 1.2, "way": way, "left": long, "speed": speed, "due": 0.0, "damage": damage, "tag": id})


func _plough(dt: float) -> void:
	for f in _furrows:
		var step := float(f.speed) * dt
		f.at += f.way * step
		f.left = float(f.left) - step
		f.due = float(f.due) - step
		if float(f.due) <= 0.0:
			f.due = 1.95
			fire.wave(f.at, "lob", f.damage, true, f.tag, 0.55)
			fire.sound("lob")
		elif _rng.randf() < 0.5:
			fire.dust.rooster(f.at, -f.way * 0.4, 0.7)
	_furrows = _furrows.filter(func(f: Dictionary) -> bool: return float(f.left) > 0.0)


# --- 途切れた時 -----------------------------------------------------------

func _break_off(next: String, joined: float) -> void:
	slack = 0.0
	poser.quarter = 0
	_next = ""
	_speed = _flat(_velocity)
	super._break_off(next, joined)


func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
	_foe = player_pos
	super.advance(dt, player_pos, stunned)
	if phase != "attack":
		_velocity = Vector3(_drive.motion.x, 0.0, _drive.motion.y)
		_clung = _clung + dt if _gap(player_pos) < 4.6 else 0.0


# --- 撃破 ---------------------------------------------------------------

func fall() -> void:
	_wreck = Wreck.new()
	_wreck.start(_actor, _root, poser.rest, fire, kind, _foe, _snapped, _velocity)
	poser.add_live("撃破", Wreck.LONG, _wreck.read)
	_break_off("撃破", 0.20)
	_actor.dropping = false
	link = 0.0
	_link_time = 0.20
	phase = "fall"


func fall_time() -> float:
	return Wreck.LONG


func wreck_middle() -> Vector3:
	return _wreck.middle()


func wreck_points() -> PackedVector3Array:
	return _wreck.points() if _wreck != null else PackedVector3Array()


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
	if phase != "fall":
		super._step(dt, player_pos, stunned)
		return
	_wreck.step(dt)
	_show(clip, clip_time + dt)


func draw(dt: float) -> void:
	fire.start_draw(dt)
	if _wreck != null:
		fire.ruin.advance(dt)
		_wreck.draw_shades()
	fire.commit()
