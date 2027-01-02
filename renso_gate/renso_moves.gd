extends RefCounted
## ドレッドノートの頭と体。共通の戦闘の物理コマからだけ進める。
## 技は「何秒に何をするか」の列で書き、姿勢は今の形から次の形へなめらかにつなぐ。だから、どこで止められても形が飛ばない。
## 足は世界の床の点に置いたまま膝と肘を解くので、滑らない。撃つ前に後ろの鋤を床へ打ち込み、打ち込んでいる間は向きを変えられない。
## 床に範囲は描かない。合図は、鋤、砲の動き、灯り、音だけ。
const Actor = preload("res://renso_gate/renso_actor.gd")
const Wound = preload("res://renso_gate/renso_wound.gd")
const Fire = preload("res://renso_gate/renso_fire.gd")
const Drones = preload("res://renso_gate/renso_drones.gd")
const Tuning = preload("res://renso_gate/renso_tuning.gd")
const REV := 1
const SWING := 0.42              # 1歩にかかる秒
const PAUSE := 0.06
const WALK := 1.25
const TURN := 21.0               # 歩いている間に向きを変える速さ(度/秒)
const TWIST := 15.0              # 足を置いたまま胴をひねれる角度
const RAM_FULL := 0.13           # 体当たりで、胴が前へ伸び切るまでの秒
const WIND := 30.0               # 鋤を振る前の胴のひねり(度)
const ARM_SHORT := 4.1           # 鋤が当たる時の、肩から刃までの床の上の長さ。これより近いとひじが曲がったまま当たる
const ARM_LONG := 5.3
const DIG := 0.60                # 鋤が床へ入る深さ
const CLOSE := 3.6               # 相手がこれより近ければ、前へ大きく倒れて足元を撃つ
const STRETCH := 0.95            # その時の、後ろの脚の伸び(1で一直線)
const RECOIL := 0.95             # 砲身が後ろへ引く長さ(m)
const BEND := 13.0               # その時に胴をひねれる角度
const STEEP := -0.42             # 砲がこれより下を向いていれば、弾は砲口のすぐ先の床で爆ぜる
const HALF := Vector2(2.3, 2.9)
const MIDDLE := -0.45
const MG := Vector3(1.05, 0.0, 3.35)

## 番号 -> 名前。side "L" "R" は使う砲や脚
const Chase = preload("res://scripts/sera_shield_chase.gd")
const NAMES := {1: "伏せ撃ち", 2: "交互射撃", 3: "曲射", 4: "子機展開", 5: "踏み潰し", 6: "鋤落とし", 7: "鋤払い", 8: "機銃掃射", 9: "反動後退", 10: "両砲斉射", 11: "放熱", 12: "全機展開", 13: "跳び旋回", 14: "体当たり", 15: "飛び退き", 16: "振り向き体当たり", 17: "背後への子機", 18: "後ろ足の払い"}
const COUNT := 15
const FIRE_COUNTER_TAIL := 0.5

var id := 0
var striking_legs := []
var _shots_pending := 0
var _fire_counter_until := -INF
var attack_serial := 0
var phase := "stopped"           # stopped / wait / entry / idle / attack / hurt / fall
var clip_time := 0.0             # 技の中の秒
var clip := "待機"
var dirty := true
var health := 1.0
var furious := false
var automatic := true
var passing := false
var jolts: Array[Array] = []
var fire: Fire
var drones: Drones
var chart := {}
## これから来る当たり。[kind, eta, end, key, at, way]
var alerts: Array[Dictionary] = []
var slack := 0.0                 # 隙の残り秒
var slack_rate := 1.0

var _root: Node3D
var _actor: Actor
var _world: Node3D
var _rng := RandomNumberGenerator.new()
var _val := {}
var _tween := {}
var _spring := {"y": [0.0, 0.0, 3.4, 0.42], "z": [0.0, 0.0, 3.0, 0.5], "pitch": [0.0, 0.0, 2.8, 0.40], "roll": [0.0, 0.0, 2.6, 0.38]}
var _foot := {}
var _gait := false
var _gait_wait := 0.0
var _pair := 0
var _velocity := Vector3.ZERO
var _spin := 0.0                 # rad/s
var _events: Array = []
var _strikes: Array[Dictionary] = []
var _next_event := 0
var _length := 0.0
var _hold := 0.0
var _hold_at := -1.0
var _track := {}
var _side := "L"
var _spot := Vector3.ZERO
var _blast := {}                 # 撃った砲の側が押し戻される形。狙いの計算には入れず、見せる姿勢にだけ足す
var _buck_until := -1.0
var _buck_from: Array = [0.0, 0.0, 0.0]
var _mark := Vector3.ZERO        # 砲の狙う所
var _sweep := {}
var _bullets := {}
var _slide := {}
var _wait := 0.0
var _far_count := 0
const RAM_FRONT := 2.75        # 体当たりで当たる、胴の前の面(機体の中心から)
const LEAP_REST := 4.5           # 一度跳び退いたら、この秒数は跳び退かない(逃げ続けない)
var _sprung := 0.0
var leaps := 0
var chase := Chase.new()       # 盾が割れた相手への追撃
var _ram := {}
var _down_for := 0.0             # 吹っ飛んだ相手が、起きて動けるまでの秒
var _delay := 0.0                # 砲撃の始まりを待つ秒
var _last_gun := 0
const PATIENCE := 2.4             # 貼り付かれてこの秒を過ぎたら、次は必ず間を空ける
var _volley := 0                 # 間を空けた後に、続けて撃った技の数
var _since_far := 0.0            # 貼り付かれている秒
var _leapt := false              # 跳び退いた直後。次は砲を使う
var _hug := 0.0
var _astern := 0.0               # 横や後ろに居られた秒
const TAIL := 140.0              # 後ろ足の払いは、相手がこの向きより後ろに来るまで尻を回す
const CLING := 3.5               # 横や後ろに貼り付かれてこの秒を過ぎたら、次は必ず背中の相手への技(16〜18)を出す
const ORBIT := Vector2(35.0, 75.0)  # 同じ向きに、これだけ(度)回り続けられたら、先回りを始める。右の値で全力
var _orbit := 0.0                # 相手が機体のまわりを回った角度(度)。8秒ほどで薄れるので、切り返せばすぐ消える
var _cling := 0.0                # 横や後ろに、近いまま居られた秒
var _fury_due := false
var _recent: Array[int] = []
var _forced := 0
var _forced_side := ""
var _player := Vector3.ZERO
var _player_last := Vector3.INF
var _run := Vector3.ZERO
var _spade := {"l": true, "r": true}
var _leg := {"L": true, "R": true}      # 壊れていない前脚
var _plates: Array[Dictionary] = []     # 飛んで、床に落ちた装甲の板
var _spark_due := 0.0
var wound: Node3D                # 前脚のヒビ、煙、配線、油
var halt := 0.0                  # 戦い側へ頼む、一瞬の止め(秒)
const VEER := 1.7                # 壊れた前脚の側の砲は、狙いが逆の側へこれだけ(m)それる
var _seq := 0
var _clock := 0.0
var _over := false
var _lights := 1.0
var _lights_to := 1.0
var _stuck := ""
var _stand := 0.0
var _smoke_due := 0.0


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
	_world = world
	_root = target
	_actor = actor
	fire = Fire.new()
	fire.setup(world)
	wound = Wound.new()
	wound.setup(world, fire, _actor)
	drones = Drones.new()
	drones.setup(actor, target, fire)
	for key: String in ["y", "z", "x", "yaw", "pitch", "roll", "sight"]:
		_val[key] = 0.0
	for s: String in ["L", "R"]:
		_val[s + ".el"] = 14.0 if s == "L" else 6.0
		for key: String in ["rec", "vent", "collar"]:
			_val[s + "." + key] = 0.0
		_val[s + ".shield"] = 6.0
	for k: String in Actor.LEGS:
		_foot[k] = {"at": Vector3.ZERO, "yaw": 0.0, "tip": 0.0, "dur": 0.0, "t": 0.0}
		_plant(k)
	_rng.randomize()


func seed_with(n: int) -> void:
	_rng.seed = n
	drones.seed_with(n + 101)
	fire.seed_with(n + 202)


static func name_of(n: int) -> String:
	return NAMES.get(n, "")


func title() -> String:
	return ("追撃 " if chase.live else "") + name_of(id) if phase == "attack" else ""


# --- 向きと場所 -------------------------------------------------------------

static func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.0, p.z)


func ground() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _root.rotation.y), _flat(_root.global_position))


func _ahead() -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)


## 機体の前から見た、相手のいる角度(度)。左が+
func _bearing(p: Vector3) -> float:
	var off := ground().affine_inverse() * _flat(p)
	return rad_to_deg(atan2(off.x, off.z))


## 胴の面までの距離
func _gap(p: Vector3) -> float:
	var off := ground().affine_inverse() * _flat(p) - Vector3(0, 0, MIDDLE)
	return Vector2(maxf(0.0, absf(off.x) - HALF.x), maxf(0.0, absf(off.z) - HALF.y)).length()


# --- 値の動き ---------------------------------------------------------------

func _to(key: String, goal: float, dur: float, ease := "io") -> void:
	_tween[key] = [_val[key], goal, 0.0, maxf(dur, 0.001), ease]


static func _curve(u: float, ease: String) -> float:
	match ease:
		"in":
			return pow(u, 2.4)
		"out":
			return 1.0 - pow(1.0 - u, 3.0)
		"back":
			var v := u - 1.0
			return 1.0 + v * v * (2.4 * v + 1.4)
		"lin":
			return u
		"skid":
			return u * (1.6 - 0.6 * u)
	return u * u * (3.0 - 2.0 * u)


func _kick(key: String, speed: float) -> void:
	_spring[key][1] = float(_spring[key][1]) + speed


func _advance_values(dt: float) -> void:
	for key: String in _tween.keys():
		var w: Array = _tween[key]
		w[2] = minf(float(w[2]) + dt, w[3])
		_val[key] = lerpf(w[0], w[1], _curve(float(w[2]) / float(w[3]), w[4]))
		if w[2] >= w[3]:
			_tween.erase(key)


func _advance_springs(dt: float) -> void:
	for key: String in _spring:
		var s: Array = _spring[key]
		var w := TAU * float(s[2])
		for i in 2:
			var h := dt * 0.5
			s[1] = float(s[1]) + (-w * w * float(s[0]) - 2.0 * float(s[3]) * w * float(s[1])) * h
			s[0] = float(s[0]) + float(s[1]) * h


# --- 足 --------------------------------------------------------------------

func _home(k: String, base: Transform3D) -> Vector3:
	var p := base * Actor.home(k)
	if Actor.is_spade(k) and not _spade[k]:
		p.y = 0.16
	elif not Actor.is_spade(k) and not _leg[k]:      # 壊れた前脚は、外へ投げ出したまま引きずる
		p += base.basis * Vector3(0.0, 0.0, 0.24).rotated(Vector3.UP, Actor.home_yaw(k))
	return p


func _plant(k: String) -> void:
	var g := ground()
	_foot[k].at = _home(k, g)
	_foot[k].yaw = Actor.home_yaw(k) + _root.rotation.y
	_foot[k].tip = 0.0
	_foot[k].dur = 0.0


## 足を1つ運ぶ。land は着いた時に呼ぶ
func _step(k: String, to: Vector3, yaw: float, dur: float, lift: float, tip := 0.0, land := Callable(), ease := "io") -> void:
	var f: Dictionary = _foot[k]
	f["from"] = f.at
	f["to"] = to
	f["yaw0"] = f.yaw
	f["yaw1"] = f.yaw + wrapf(yaw - float(f.yaw), -PI, PI)
	f["tip0"] = f.tip
	f["tip1"] = tip
	f.dur = dur
	f.t = 0.0
	f["lift"] = lift
	f["land"] = land
	f["ease"] = ease
	f.erase("swing")


func _swinging() -> bool:
	for k: String in _foot:
		if float(_foot[k].dur) > 0.0:
			return true
	return false


func _advance_feet(dt: float) -> void:
	for k: String in _foot:
		var f: Dictionary = _foot[k]
		if float(f.dur) <= 0.0:
			continue
		f.t = minf(float(f.t) + dt, f.dur)
		var u := float(f.t) / float(f.dur)
		var e := _curve(u, f.ease)
		var at := (f.from as Vector3).lerp(f.to, e)
		at.y += float(f.lift) * sin(PI * minf(1.0, u * 1.06 if u < 0.94 else 1.0))
		if f.has("swing"):
			at = _swung(k, f, e)
		f.at = at
		f.yaw = lerpf(f.yaw0, f.yaw1, e)
		f.tip = lerpf(f.tip0, f.tip1, e)
		if u >= 1.0:
			f.dur = 0.0
			f.erase("swing")
			f.at = f.to
			f.yaw = f.yaw1
			f.tip = f.tip1
			if (f.land as Callable).is_valid():
				(f.land as Callable).call()


## 鋤の腕の付け根(世界)。胴のひねりと傾きも入る
func _shoulder(k: String) -> Vector3:
	return ground() * (_actor.body_frame() * Actor.root_of(k))


## 腕を伸ばしたまま、付け根を中心にした弧で振る。まっすぐ動かすと、途中で腕が畳まれて弱く見える
func _swing(k: String, to: Vector3, yaw: float, dur: float, tip: float, land := Callable(), ease := "io") -> void:
	_step(k, to, yaw, dur, 0.0, tip, land, ease)
	_foot[k]["swing"] = (_foot[k].at as Vector3) - _shoulder(k)


func _swung(k: String, f: Dictionary, e: float) -> Vector3:
	var hub := _shoulder(k)
	var a: Vector3 = f.swing
	var b := (f.to as Vector3) - hub
	var up_a := atan2(a.y, Vector2(a.x, a.z).length())
	var up_b := atan2(b.y, Vector2(b.x, b.z).length())
	var turn := lerp_angle(atan2(a.x, a.z), atan2(b.x, b.z), e)
	var up := lerpf(up_a, up_b, e)
	return hub + Vector3(sin(turn) * cos(up), sin(up), cos(turn) * cos(up)) * lerpf(a.length(), b.length(), e)


## 対角の足2本ずつの歩み。体の行き先を読んで、着く時の真下より半歩先へ置く
func _advance_gait(dt: float) -> void:
	if _swinging():
		return
	_gait_wait -= dt
	if not _gait or _gait_wait > 0.0:
		return
	var swing := SWING if not _track.has("face") and _velocity.length() < 1.6 else 0.30
	var ahead := swing + (swing + PAUSE * 2.0) * 0.5
	var g := ground()
	var there := Transform3D(Basis(Vector3.UP, _root.rotation.y + _spin * ahead), g.origin + _velocity * ahead)
	var moving := _velocity.length() > 0.08 or absf(_spin) > 0.03
	var worst := [0.0, 0.0]
	for side in 2:
		for k: String in [["L", "r"], ["R", "l"]][side]:
			worst[side] = maxf(worst[side], (_foot[k].at as Vector3).distance_to(_home(k, there)))
	var pick := _pair if moving else (0 if worst[0] >= worst[1] else 1)
	if worst[pick] < 0.10:
		if worst[1 - pick] < 0.10:
			return
		pick = 1 - pick
	_pair = 1 - pick
	for k: String in [["L", "r"], ["R", "l"]][pick]:
		var to := _home(k, there)
		var far := (_foot[k].at as Vector3).distance_to(to)
		if _lame(k):                      # 持ち上がらず、床を削って付いて来る
			_step(k, to, Actor.home_yaw(k) + _root.rotation.y + _spin * ahead, swing * 1.25, 0.03, 0.0, _dragged.bind(k))
			fire.dust.dust(_flat(_foot[k].at), 0.5 * minf(far, 1.0), _flat(to - (_foot[k].at as Vector3)))
			continue
		_step(k, to, Actor.home_yaw(k) + _root.rotation.y + _spin * ahead, swing, 0.22 + 0.22 * minf(far, 1.3), 0.0, _stepped.bind(k))
	_to("roll", (1.3 if pick == 0 else -1.3) * minf(1.0, worst[pick]), swing * 0.5)
	_gait_wait = PAUSE if swing == SWING else 0.02


## 向き直った後に置き遅れた対角の2本を、立ち位置へ踏み直す。胴を大きくひねる前に使う
func _square() -> void:
	var worst := 0.25
	var pair: Array = []
	for two: Array in [["L", "r"], ["R", "l"]]:
		for k: String in two:
			var off := (_foot[k].at as Vector3).distance_to(_home(k, ground())) if float(_foot[k].dur) <= 0.0 else 0.0
			if off > worst:
				worst = off
				pair = two
	for k: String in pair:
		if float(_foot[k].dur) <= 0.0:
			_step(k, _home(k, ground()), Actor.home_yaw(k) + _root.rotation.y, 0.26, 0.35, 0.0, _stepped.bind(k))


func _lame(k: String) -> bool:
	return not Actor.is_spade(k) and not _leg[k]


func _limping() -> int:
	return 2 - int(_leg.L) - int(_leg.R)


func _dragged(k: String) -> void:
	fire.dust.dust(_flat(_foot[k].at), 0.4, Vector3.ZERO)
	fire.sound("sweep", -12.0, 0.6)
	_kick("roll", -9.0 * Actor.foot_side(k))
	_kick("y", -0.5)


func _stepped(k: String) -> void:
	fire.dust.thud(_foot[k].at, 0.62 if not Actor.is_spade(k) else 0.42)
	if not Actor.is_spade(k):
		fire.sound("step")
		_kick("y", -0.42)
		_kick("pitch", 3.0)
	else:
		fire.sound("latch", -3.0, 0.78)


## 歩みを止め、足が着くのを待ってから、立ち位置へそろえる
func _halt() -> void:
	_velocity = Vector3.ZERO
	_spin = 0.0


# --- 鋤 --------------------------------------------------------------------

## 後ろの鋤を振り上げて、床へ打ち込む
func _dig(dur := 0.46, lift := 1.55) -> void:
	_gait = false
	_halt()
	for k: String in ["l", "r"]:
		var g := ground()
		var to := _home(k, g)
		if _spade[k]:
			to.y = Actor.HINGE - DIG
			_step(k, to, Actor.home_yaw(k) + _root.rotation.y, dur, lift, 0.0, _dug.bind(k), "in")
		else:
			_step(k, to, Actor.home_yaw(k) + _root.rotation.y, dur, 0.4, 0.0, _stepped.bind(k))
	fire.sound("servo")


## 両方の鋤を、肩より高く、横へ広げて掲げる。打ち込む前の合図
func _raise_spades(dur: float, high := 7.0) -> void:
	_gait = false
	_halt()
	for k: String in ["l", "r"]:
		_step(k, _arc(k, 82.0, 2.9, high if _spade[k] else 3.4), deg_to_rad(82.0) * Actor.foot_side(k) + _root.rotation.y, dur, 0.0, 125.0, Callable(), "out")
	fire.sound("servo", 2.0)


## 近い相手へ撃つ時の構え。後ろの脚を突っ張って伸ばし、胴を前へ大きく倒して、砲口を自分の足元の先へ向ける
func _stoop(dur: float, dug: float) -> void:
	_gait = false
	_halt()
	var gap := _gap(_player)
	var lean := lerpf(-39.0, -28.0, clampf(gap / CLOSE, 0.0, 1.0))
	var back := lerpf(-1.0, -0.4, clampf(gap / CLOSE, 0.0, 1.0))
	var g := ground()
	# 足元に居る相手は砲口の内側に入るので、その分だけ後ろへ下がりながら構える
	var give := clampf(1.7 - gap, 0.0, 1.7) if absf(_bearing(_player)) < 60.0 else 0.0
	if give > 0.05:
		_slide = {"by": -_ahead() * give, "t": 0.0, "dur": dur * 0.8, "from": g.origin}
		g.origin -= _ahead() * give
	var to := {}
	for k: String in ["l", "r"]:
		to[k] = _home(k, g)
		to[k] += g.basis * Vector3(0.0, 0.0, (back + 0.4) * 0.8)       # 体を引いた分、後ろの脚も遠くへ突く
		to[k].y = Actor.HINGE - dug if _spade[k] else 0.34
	for k: String in ["L", "R"]:              # 前脚も、ふだんの立ち位置へそろえる
		to[k] = _home(k, g)
		if (_foot[k].at as Vector3).distance_to(to[k]) > 0.08 or float(_foot[k].dur) > 0.0:
			_step(k, to[k], Actor.home_yaw(k) + _root.rotation.y, dur * 0.6, 0.25, 0.0, _stepped.bind(k))
	# 脚が伸び切る手前まで、胴を持ち上げる。鋤が折れて脚が短い時は、倒れ方を浅くする
	var high := _stoop_high(g, lean, back, to)
	while high < 0.0 and lean < -20.0:
		lean += 2.0
		high = _stoop_high(g, lean, back, to)
	for k: String in ["l", "r"]:
		_step(k, to[k], Actor.home_yaw(k) + _root.rotation.y, dur * 0.8, 0.1, 0.0, (_dug if _spade[k] and dug > 0.3 else _stepped).bind(k), "in")
	_to("pitch", lean, dur)
	_to("z", back, dur)
	_to("y", high, dur)
	fire.sound("servo", 3.0, 0.85)


## その傾きで、4本の脚が届く一番高い胴の高さ(ふだんとの差)。胴をひねって狙う分も入れる
func _stoop_high(g: Transform3D, lean: float, back: float, feet: Dictionary) -> float:
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-lean))
	var high := 0.9
	for k: String in Actor.LEGS:
		var foot := g.affine_inverse() * (feet[k] as Vector3)
		var reach := (Actor.BOOM + Actor.FORE) * STRETCH if Actor.is_spade(k) else (Actor.THIGH + Actor.SHIN) * 0.96
		for turn: float in [-BEND, BEND]:
			var hub := Basis(Vector3.UP, deg_to_rad(turn)) * tilt * Actor.root_of(k) + Vector3(0.0, Actor.BASE_Y, back)
			var flat := Vector2(foot.x - hub.x, foot.z - hub.z).length()
			high = minf(high, foot.y + sqrt(maxf(0.0, reach * reach - flat * flat)) - hub.y)
	return high


## 砲の線が床に当たる所。砲口より手前にはならない
func _floor_at(s: String) -> Vector3:
	var m := _muzzle(s)
	return _flat(m.origin) + _flat(m.basis.z).normalized() * clampf(m.origin.y / maxf(0.05, -m.basis.z.y) * Vector2(m.basis.z.x, m.basis.z.z).length(), 0.3, 0.6)


## 跳んでいる間に狙いを付け、前脚が床へ着くのと同時に撃つ。先に刺さった鋤が反動を受ける
func _land_shot(s: String, up: float, land: float) -> void:
	_at(up + 0.06, func() -> void:
		fire.sound("latch")
		_actor.look.lamp("Collar_" + s, 2.8)
		_to(s + ".collar", 30.0, 0.3)
		_to(s + ".shield", 30.0, 0.3)
		_track = {"gun": [s], "low": 0.55, "lead": 0.30, "twist": 24.0, "quick": 22.0, "until": land - 0.12, "steady": land})
	_at_shot(land + 0.01, func() -> void:
		_cannon(s, 18.0, true)                 # 何度も出る一発なので、伏せ撃ちより軽い
		_blast["tilt"] = 3.4                   # 踏ん張る前に撃つので、撃った側が大きく持ち上がり、反対の脚と尻へ沈む
		_to("y", -0.78, 0.13, "out")
		_skid(1.5, 0.62, s, 1.5 if not _lame(s) else 0.5)
		if _lame(s):
			_stumble(s))
	_will(land, land + 0.30, "shell", {"side": s})


func _dug(k: String) -> void:
	var at := _flat(_foot[k].at)
	fire.dust.thud(at, 0.95)
	fire.sound("spade", -1.0)
	_kick("y", -0.7)
	_kick("pitch", 6.0)
	jolts.append([at, 0.28])


func _pull_out(dur := 0.42) -> void:
	for k: String in ["l", "r"]:
		if float(_foot[k].dur) <= 0.0 and (_foot[k].at as Vector3).y < Actor.HINGE - 0.05 and _spade[k]:
			_step(k, _home(k, ground()), Actor.home_yaw(k) + _root.rotation.y, dur, 0.55, 0.0, _stepped.bind(k))
			fire.dust.dust(_flat(_foot[k].at), 0.8, Vector3.ZERO)
			fire.sound("pull")
		elif float(_foot[k].dur) <= 0.0 and _flat(_foot[k].at).distance_to(_flat(_home(k, ground()))) > 0.2:
			_step(k, _home(k, ground()), Actor.home_yaw(k) + _root.rotation.y, dur, 0.35, 0.0, _stepped.bind(k))
	_stuck = ""


# --- 技の列 -----------------------------------------------------------------

func _at(t: float, what: Callable) -> void:
	_events.append([t, what])


## 当たりの予定。仮想プレイヤーが、構えと一緒に読む
func _will(t: float, until: float, kind: String, more := {}) -> void:
	var d := {"t": t, "until": until, "kind": kind, "n": _strikes.size()}
	d.merge(more)
	_strikes.append(d)


# 反動後退の着地弾など、実際に組まれた発射だけ数える。弾間も受付を切らない。
func _at_shot(t: float, shoot: Callable) -> void:
	_shots_pending += 1
	_at(t, func() -> void:
		_shots_pending -= 1
		_fire_counter_until = INF if _shots_pending > 0 else _clock + FIRE_COUNTER_TAIL
		shoot.call())


func firing_counter() -> bool:
	# 高速時に構え直しが先に終わっても、残りの0.5秒は技の速度で縮めない。
	return (phase == "attack" or (phase == "idle" and _fire_counter_until < INF)) and _clock < _fire_counter_until


func counter_open() -> bool:
	# 子機展開・全機展開・背後への子機。展開時の隙は通常の弱点倍率だけに使う。
	if id in [4, 12, 17]:
		return false
	if _shots_pending > 0 or _fire_counter_until > -INF:
		return firing_counter()
	return phase == "attack" and slack > 0.0


func _begin(n: int, side := "") -> void:
	_shots_pending = 0
	_fire_counter_until = -INF
	id = n
	attack_serial += 1
	phase = "attack"
	clip = name_of(n)
	clip_time = 0.0
	_events = []
	_strikes = []
	_next_event = 0
	_hold = 0.0
	_hold_at = -1.0
	_track = {}
	_sweep = {}
	_bullets = {}
	_ram = {}
	_delay = 0.0
	_slide = {}
	_seq += 1
	slack = 0.0
	slack_rate = 1.0
	_halt()
	_side = side if side != "" else ("L" if _bearing(_player) >= 0.0 else "R")
	chart[clip] = int(chart.get(clip, 0)) + 1
	call(["", "_m_low", "_m_pair", "_m_lob", "_m_drones", "_m_stomp", "_m_drop", "_m_sweep", "_m_strafe", "_m_recoil", "_m_line", "_m_heat", "_m_all", "_m_hop", "_m_ram", "_m_back", "_m_turn_ram", "_m_rear_drones", "_m_tail"][n])
	_events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _finish() -> void:
	var last := id
	_recent.push_front(id)
	if _recent.size() > 3:
		_recent.pop_back()
	_rest(0.62)
	if chase.on:                  # 盾が割れた。ふだんのつなぎより、追撃を先に
		_volley = 0
		_down_for = 0.0
		return
	if last == 13:
		_astern = 0.0
	if last in [16, 17, 18]:
		_cling = CLING - 1.2 if last == 18 and _down_for <= 0.0 else 0.0      # 払いを避けられたら、向き直らないうちに次を出す
	if last in [9, 14, 15] or last == 16 and _down_for > 0.0:
		_volley = 0
		if _gap(_player) > 2.6 and _chain():
			return
	elif last in [1, 2, 3, 10] and _volley == 1 and _gap(_player) > 2.8 and _chain():
		return                    # まだ遠ければ、違う砲でもう一度
	_volley = 0
	_down_for = 0.0
	if last == 9 or last == 13:
		# 跳び退いて間合いが開いたら、すぐ次の砲を向ける
		_wait = 0.12
		_leapt = true


func _rest(time: float) -> void:
	if chase.live:
		_lights_to = 1.25 if furious else 1.0
	chase.live = false
	phase = "idle"
	clip = "待機"
	id = 0
	_track = {}
	_strikes = []
	slack = 0.0
	slack_rate = 1.0
	_wait = time * Tuning.rest * (Tuning.fury_rest if furious else 1.0) * (1.0 - 0.16 * _limping()) * _rng.randf_range(0.85, 1.25)      # 脚を失うほど、撃ち急ぐ
	_stand = 0.0
	_gait = true
	_relax(0.6)


## 胴と砲を、ふだんの構えへ戻す
func _relax(dur: float) -> void:
	if _stuck in ["L", "R"]:                # 踏み込んだ前脚の力が抜ける
		_stuck = ""
	for key: String in ["x", "z", "pitch", "roll", "yaw"]:
		_to(key, 0.0, dur)
	_to("y", 0.0, dur * 1.1)
	_broken_lean(dur)
	for s: String in ["L", "R"]:
		_to(s + ".rec", 0.0, 0.3)
		_to(s + ".vent", 0.0, dur)
		_to(s + ".collar", 0.0, dur)
		_to(s + ".shield", 6.0, dur)
		if not drones.away(s):
			_to(s + ".el", 14.0 if s == "L" else 6.0, dur * 1.3)


func _lost() -> int:
	return 2 - int(_spade.l) - int(_spade.r)


func _broken_lean(dur: float) -> void:
	# 鋤を失った側の後ろが下がる
	var lost := 0.0
	var tilt := 0.0
	for k: String in ["l", "r"]:
		if not _spade[k]:
			lost += 1.0
			tilt += 1.6 * Actor.foot_side(k)
	# 前脚が壊れた側は、前の角が下がる
	var limp := 0.0
	for k: String in ["L", "R"]:
		if not _leg[k]:
			limp += 1.0
			tilt += 4.5 * Actor.foot_side(k)
	if lost + limp > 0.0:
		_to("pitch", 1.8 * lost - 4.0 * limp, dur)
		_to("roll", -tilt, dur)
		_to("y", -0.10 * lost - 0.16 * limp, dur)


## 向きを合わせる間。足を踏み替えながら、速めに向く
func _face(rate: float, until: float) -> void:
	_track["face"] = [rate, until]
	_gait = true


# 1 伏せ撃ち ------------------------------------------------------------------
## 鋤を打ち込み、前へ伏せ、砲を寝かせて撃つ。装填が長い
func _m_low() -> void:
	var s := _side
	var rest := "R" if s == "L" else "L"
	_track = {"lead": 0.30, "skew": Actor.foot_side(s)}
	_face(75.0, 0.28)
	_to(s + ".el", 20.0, 0.4)
	fire.sound("latch")
	_at(0.10, func() -> void: _actor.look.lamp("Collar_" + s, 2.4))
	_at(0.28, func() -> void:                 # 両方の鋤を高く広げて、いったん一番大きく見せる
		_raise_spades(0.34)
		_to("y", 0.16, 0.34)
		_to("pitch", 3.0, 0.34)
		if not drones.away(rest):
			_to(rest + ".el", 66.0, 0.45, "back"))
	_at(0.74, func() -> void:
		if _gap(_player) < CLOSE:
			_stoop(0.42, 0.45)
		else:
			_dig(0.34, 0.1)
			_to("y", -0.80, 0.72, "back")
			_to("pitch", -10.0, 0.72, "back")
			_to("z", 0.18, 0.7)
		_to(s + ".shield", 30.0, 0.5)
		_to(s + ".collar", 30.0, 0.45)
		_track["gun"] = [s]
		_track["low"] = 0.55
		_track["until"] = 1.24)
	_hold_at = 1.24
	_at_shot(1.42, func() -> void: _cannon(s, 38.0, true))
	_will(1.42, 1.62, "shell", {"side": s})
	_after_shot(1.42, s, 3.35, 1.5, 0.30)


## 撃った後。大きく後座し、排気の板が開き、次の弾を込める。鋤が折れていれば、反動で大きく崩れる
func _after_shot(t: float, s: String, end: float, rate: float, wait: float) -> void:
	var lost := _lost()
	var falls := _lame(s)
	var more := 1.3 if lost > 0 or falls else 0.0
	_at(t + wait, func() -> void: _open(end - t - wait + more - 0.25, rate if more == 0.0 else rate + 0.25))
	if falls:
		_at(t + 0.01, func() -> void: _stumble(s))
	elif more > 0.0:
		_at(t + 0.01, func() -> void: _reel(s, float(lost)))
	_at(t + 0.55 + more, func() -> void:
		_to("y", -0.35, 0.5)
		_to("pitch", -3.0, 0.5)
		_to(s + ".el", 24.0, 0.55)
		fire.sound("load"))
	_at(end - 0.75 + more, func() -> void: _pull_out())
	_at(end - 0.55 + more, func() -> void: _relax(0.55))
	_length = end + more


## 支えの無い側へ、撃った勢いで機体が回って傾く
func _reel(s: String, lost: float) -> void:
	var way := 1.0 if not _spade.l and _spade.r else (-1.0 if not _spade.r and _spade.l else (1.0 if s == "L" else -1.0))
	_to("yaw", way * 13.0, 0.35, "out")
	_to("pitch", 11.0 + 3.0 * lost, 0.30, "out")
	_to("roll", -way * 8.0, 0.35, "out")
	_to("y", -0.55, 0.45)
	_at_late(0.45, func() -> void:
		_to("pitch", 6.0, 0.35, "in")
		_kick("y", -1.4)
		fire.dust.thud(ground() * Vector3(way * 2.4, 0.0, -3.0), 1.1)
		fire.sound("stomp", -4.0)
		jolts.append([_flat(_root.global_position), 0.5]))


## 前脚が壊れた側の砲を撃つと、反動を支えられない。のけぞった後、壊れた側の前の角から床へつんのめる
func _stumble(s: String) -> void:
	var way := Actor.foot_side(s)
	if not _blast.is_empty():
		_blast["falls"] = true
	_at_late(0.20, func() -> void:
		_to("pitch", -18.0, 0.36, "in")
		_to("roll", (-17.0 if _limping() == 1 else -9.0) * way, 0.36, "in")
		_to("yaw", 9.0 * way, 0.40, "in")
		_to("y", -0.82, 0.36, "in")
		_to("z", 0.35, 0.36, "in")
		_to(s + ".el", -4.0, 0.40, "in")
		fire.sound("servo", 2.0, 0.6))
	_at_late(0.56, func() -> void:
		_kick("pitch", 26.0)
		_kick("roll", 24.0 * way)
		_kick("y", 1.0)
		var at := _flat(ground() * Vector3(2.0 * way, 0.0, 2.6))
		fire.dust.thud(at, 1.3)
		fire.sound("stomp", -1.0, 0.85)
		fire.sparks(_actor.part("Knee_" + s).origin, _ahead(), 9)
		jolts.append([at, 0.55]))


func _at_late(after: float, what: Callable) -> void:
	_events.append([clip_time + after, what])
	_events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	while _next_event > 0 and _events[_next_event - 1][0] > clip_time:
		_next_event -= 1


func _open(time: float, rate: float) -> void:
	slack = time
	slack_rate = rate


func _muzzle(s: String) -> Transform3D:
	var bore := ground() * _actor.bore(s)
	return Transform3D(bore.basis, bore.origin + bore.basis.z * Actor.MUZZLE)


## 主砲を撃つ
func _cannon(s: String, damage: float, big: bool, burst := "shell") -> void:
	var m := _muzzle(s)
	var way := m.basis.z
	var steep := way.y < STEEP
	if steep:                                  # 足元撃ち。弾は砲口のすぐ先の床で爆ぜる
		fire.wave(_floor_at(s), "big" if big else "shell", damage, big, clip, 1.0)
	else:
		fire.shell(m.origin, way, 58.0 if big else 46.0, 0.34 if big else 0.24, damage, big, burst if big else "", damage * 0.75, clip)
	fire.muzzle(m.origin, way, 1.25 if big else 0.8)
	fire.sound("cannon" if big else "light")
	_actor.look.lamp("Collar_" + s, 1.0)
	_recoil(s, 1.0 if big else 0.6)
	if steep:
		fire.sound("blast", -3.0, 0.90)
	elif big and m.origin.y < 2.9:
		# 低い砲口から出た爆風が、すぐ下の床を打つ
		fire.sound("blast", -6.0, 0.85)
		fire.wave(_flat(m.origin) + _flat(way) * 0.5, "big", damage * 0.7, true, clip, 1.0)
	else:
		jolts.append([_flat(m.origin), 0.45 if big else 0.25])


func _recoil(s: String, power: float, thrown := true) -> void:
	fire.sound("recoil", -4.0 * (1.0 - power), 1.12 - 0.17 * power)
	_to(s + ".rec", RECOIL * power, 0.05, "out")
	_to(s + ".vent", 55.0 * power, 0.12, "out")
	_at_late(0.14, func() -> void: _to(s + ".rec", 0.0, 0.70))
	if thrown:
		_buck(power)
		if float(_buck_from[0]) < -15.0 and _slide.is_empty():
			_skid(0.55 * power, 0.30, s)        # 前へ倒れた構えは、足ごと押し下げられる
		elif power > 0.9:
			_hop_front(s)
		_blast = {"side": s, "from": _clock, "power": power}
	_at_late(0.75, func() -> void: _to(s + ".vent", 0.0, 0.5))
	_kick("z", -8.0 * power)
	_kick("y", -2.4 * power)
	_kick("pitch", (78.0 if float(_val.pitch) > -15.0 else 46.0) * power)      # 前へ倒れている時は、突っ張った脚が受ける
	_kick("roll", (16.0 if s == "L" else -16.0) * power)
	for k: String in ["l", "r"]:
		fire.dust.dust(_flat(_foot[k].at), 0.9 * power, -_ahead())


## 撃った勢いで上体がのけぞり、脚が曲がって沈み、ゆっくり戻る
func _buck(power: float) -> void:
	if _clock > _buck_until:                   # 続けて撃つ時も、戻る所は初めの構え
		_buck_from = [_val.pitch, _val.y, _val.z]
	_buck_until = _clock + 0.95
	var from := _buck_from
	var braced := float(from[0]) < -15.0
	_to("pitch", float(from[0]) + (15.0 if braced else 13.0) * power, 0.09, "out")
	_to("z", float(from[2]) - (0.30 if braced else 0.45) * power, 0.10, "out")
	_to("y", maxf(-0.96, float(from[1]) - (0.55 if braced else 0.40) * power), 0.16, "out")
	_at_late(0.24, func() -> void:
		_to("pitch", from[0], 0.70)
		_to("z", from[2], 0.75)
		_to("y", from[1], 0.70))


## 正面からは、砲身が引いても見えない。撃った側の肩が後ろへ回り、砲口が跳ね上がり、その側の前脚が浮く
func _hop_front(s: String) -> void:
	if float(_foot[s].dur) <= 0.0:
		_step(s, _foot[s].at, _foot[s].yaw, 0.34, 0.42, _foot[s].tip, _stepped.bind(s))


## 0.06秒で跳ね、0.12秒止まり、0.65秒かけて戻る
func _jerk(s: String) -> float:
	if _blast.is_empty() or (s != "" and s != _blast.side):
		return 0.0
	var t := _clock - float(_blast.from)
	if t < 0.06:
		return float(_blast.power) * t / 0.06
	var stay := 0.18 if not _blast.has("tilt") else 0.34
	if _blast.has("falls"):                    # 踏ん張れず、のけぞりから一気に前へ返る
		return float(_blast.power) * (1.0 - smoothstep(0.16, 0.50, t))
	return float(_blast.power) * (1.0 - smoothstep(stay, stay + 0.65, t))


## 着いた勢いと反動で、4本の足が床を削りながら後ろへ滑る
func _skid(far: float, dur: float, heavy := "", high := 0.42) -> void:
	var by := -_ahead() * far
	_slide = {"by": by, "t": 0.0, "dur": dur, "from": ground().origin, "skid": true}
	for k: String in Actor.LEGS:
		var tip: float = _foot[k].tip
		var up := high if k == heavy else 0.0      # 撃った側の前脚は浮き、引きずられて着く
		_step(k, (_foot[k].at as Vector3) + by, _foot[k].yaw, dur, up, tip, _stepped.bind(k) if up > 0.0 else Callable(), "skid")
	for i in 3:
		_at_late(0.02 + dur * 0.28 * i, func() -> void:
			for k: String in Actor.LEGS:
				fire.dust.dust(_flat(_foot[k].at), 1.0 - 0.25 * i, -_ahead()))
	fire.sound("sweep", -6.0, 0.7)


# 2 交互射撃 ------------------------------------------------------------------
## 左右を交互に撃つ。走る先を読んで撃つので、止まるか、向きを変えるか、ステップで外す
func _m_pair() -> void:
	var other := "R" if _side == "L" else "L"
	var order: Array = [_side, other] + ([_side] if furious else [])
	var free: Array = order.filter(func(s: String) -> bool: return not drones.away(s))
	if free.size() < order.size():
		free = [free[0], free[0]] if not free.is_empty() else order
	elif _limping() == 1:                    # 支えの無い側は、最後に撃つ。つんのめったら、次は撃てない
		free.sort_custom(func(a: String, b: String) -> bool: return _lame(b) and not _lame(a))
	_track = {"lead": 0.34, "skew": 0.0 if free.has("L") and free.has("R") else Actor.foot_side(free[0])}
	_face(50.0, 0.60)
	_at(0.60, func() -> void:
		_gait = false
		if _gap(_player) < CLOSE:
			_stoop(0.5, 0.15)
		else:
			_to("y", 0.10, 0.4)
			_to("pitch", -3.0, 0.4))
	var t := 1.30
	for i in free.size():
		var s: String = free[i]
		var when := t + 0.78 * i
		_at(when - 0.68, func() -> void:
			_track["gun"] = [s]
			_track["low"] = 0.95
			_track["twist"] = 30.0
			_track["until"] = when - 0.14
			_to(s + ".collar", 30.0, 0.35)
			_to(s + ".shield", 58.0, 0.35, "back")
			# 撃つ側へ体を傾け、休む側の砲を高く上げる。左右が入れ替わる
			var rest := "R" if s == "L" else "L"
			_to("roll", 7.0 * Actor.foot_side(s), 0.42, "back")
			_to(rest + ".shield", 6.0, 0.35)
			if not drones.away(rest) and i + 1 < free.size() or not drones.away(rest) and i > 0:
				_to(rest + ".el", 64.0, 0.42, "back")
			_actor.look.lamp("Collar_" + s, 2.2)
			fire.sound("latch"))
		_at_shot(when, func() -> void: _cannon(s, 24.0, false))
		_will(when, when + 0.35, "light", {"side": s})
	var last := t + 0.78 * (free.size() - 1)
	var falls := _lame(free[-1])
	var more := 1.0 if falls else 0.0
	if falls:
		_at(last + 0.01, func() -> void: _stumble(free[-1]))
	_at(last + 0.25, func() -> void: _open(1.0 + more, 1.15 if not falls else 1.4))
	_at(last + 0.45 + more, func() -> void:
		_pull_out()
		_relax(0.7))
	_length = last + 1.3 + more


# 3 曲射 ---------------------------------------------------------------------
## 砲を高く上げて3発。落ちて来る間も、機体は次の動きへ移る
func _m_lob() -> void:
	var guns: Array = ["L", "R"].filter(func(s: String) -> bool: return not drones.away(s))
	if guns.is_empty():
		guns = ["L"]
	_gait = false
	for s: String in guns:
		_to(s + ".el", 50.0, 0.75, "back")
		_to(s + ".shield", 18.0, 0.5)
	_to("pitch", 5.0, 0.7)
	_to("y", -0.30, 0.6)
	fire.sound("servo", 3.0)
	var count := 4 if furious else 3
	for i in count:
		var s: String = guns[i % guns.size()]
		_at_shot(0.95 + 0.38 * i, func() -> void:
			var m := _muzzle(s)
			var scatter := Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5))
			fire.lob(m.origin, m.basis.z, _lob_spot(i) + scatter, 2.05 + 0.24 * i, 31.0, "曲射")
			fire.muzzle(m.origin, m.basis.z, 0.9)
			fire.sound("mortar")
			fire.sound("recoil", -3.0, 1.13)
			_to(s + ".rec", 0.42, 0.05, "out")
			_at_late(0.08, func() -> void: _to(s + ".rec", 0.0, 0.3))
			_kick("y", -2.2)
			_kick("pitch", -16.0)
			jolts.append([_flat(m.origin), 0.22]))
	var last := 0.95 + 0.38 * (count - 1)
	_at(last + 0.35, func() -> void:
		_open(0.8, 1.1)
		_relax(0.8))
	_length = last + 1.1


# 4 子機展開 / 12 全機展開 -------------------------------------------------------
## 落とす所。同じ向きに回り続ける相手には、そのまま回れば着く所(弧の先)へ、2発目から落とす
func _lob_spot(i: int) -> Vector3:
	if _circled() < 0.3 or i == 0:
		return _player + _run * [0.0, 0.7, 1.25, 0.3][i]
	var hub := _flat(_root.global_position)
	var arm := _flat(_player) - hub
	var pace := _run.length() / maxf(2.0, arm.length()) * signf(_orbit)
	return hub + arm.rotated(Vector3.UP, clampf(pace * (2.05 + 0.24 * i) * [0.0, 0.55, 1.0, 0.8][i], -2.4, 2.4))


func _bloom(s: String, t: float) -> void:
	_at(t, func() -> void:
		_to(s + ".el", 30.0, 0.5, "back")
		_to(s + ".shield", 26.0, 0.5)
		fire.sound("servo", 2.0))
	_at(t + 0.40, func() -> void:
		_to(s + ".collar", 30.0, 0.22, "back")
		fire.sound("latch", 2.0))
	_at(t + 0.55, func() -> void:
		drones.squads[s].state = "opening"
		_track_open(s))


func _track_open(s: String) -> void:
	drones.squads[s]["bloom"] = 0.0


## 花びらは1枚ずつ少し遅れて開く
func _advance_bloom(dt: float) -> void:
	for s: String in drones.squads:
		var q: Dictionary = drones.squads[s]
		if q.state != "opening":
			continue
		q["bloom"] = float(q.bloom) + dt
		var done := true
		for i in 6:
			var u := clampf((float(q.bloom) - 0.035 * [0, 3, 1, 4, 2, 5][i]) / 0.42, 0.0, 1.0)
			_actor.guns[s].op[i] = Drones.OPEN * _curve(u, "back")
			_actor.guns[s].fin[i] = Drones.SPREAD * smoothstep(0.4, 1.0, u)
			drones.bugs[i + 1 if s == "L" else i + 7].fin = _actor.guns[s].fin[i]
			done = done and u >= 1.0
		if done:
			drones.launch(s, q.plan)


func _plan() -> Array:
	var bag := ["chase", "comb", "stab"]
	for i in range(bag.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var x: String = bag[i]
		bag[i] = bag[j]
		bag[j] = x
	return bag.slice(0, 2 if furious else 1)


func _m_drones() -> void:
	var s := _side
	if drones.away(s):
		s = "R" if s == "L" else "L"
	_side = s
	drones.squads[s].plan = _plan()
	_gait = false
	_to("pitch", 3.0, 0.5)
	_to("y", -0.25, 0.5)
	_bloom(s, 0.10)
	_at(1.15, func() -> void:
		_kick("pitch", -14.0)
		_kick("y", -0.8)
		if _gap(_player) < 3.5 and _sprung <= 0.0:
			_shove_off()
			_length = 3.1)
	_at(1.55, func() -> void: _open(_length - 1.6, 1.1))      # 跳んだ時は、着いてから1秒あまり止まる。追いつけば斬れる
	_at(1.75, func() -> void: _relax(0.6))
	_length = 2.3


## 子機を放った勢いで、貼り付いた相手から離れる。離れた所から子機に攻めさせる
func _shove_off() -> void:
	_halt()
	var turn := _bearing(_player)
	var back := -_ahead().rotated(Vector3.UP, deg_to_rad(clampf(turn, -50.0, 50.0)))
	_leap(back * 8.0, 0.72, 0.85)
	_to("y", 0.30, 0.24, "out")
	_at_late(0.26, func() -> void: _to("y", -0.45, 0.30, "in"))


func _m_all() -> void:
	drones.squads.L.plan = ["comb", "chase"]
	drones.squads.R.plan = ["chase", "stab"]
	_gait = false
	_dig(0.5)
	_to("y", -0.5, 0.6)
	_to("pitch", 6.0, 0.7)
	_at(0.10, func() -> void:
		_lights_to = 1.8
		fire.sound("steam", -3.0)
		_vent_steam(0.8))
	for s: String in ["L", "R"]:
		if not drones.away(s):
			_bloom(s, 0.55 if s == "L" else 0.95)
	_at(1.9, func() -> void: _kick("pitch", -20.0))
	_at(2.3, func() -> void: _open(1.0, 1.25))
	_at(3.0, func() -> void:
		_pull_out()
		_relax(0.7))
	_length = 3.6


# 5 踏み潰し ------------------------------------------------------------------
## 近い側の前脚を高く上げ、相手の足元へ落とす
func _m_stomp() -> void:
	striking_legs = ["leg_" + _side.to_lower()]
	_stomp_with(_side, 0.0, _pace())
	var end := 1.02
	if furious or _rng.randf() < 0.25:
		var other := "R" if _side == "L" else "L"
		striking_legs.append("leg_" + other.to_lower())
		_stomp_with(other, 1.02, 0.9)
		end = 2.0
	_at(end + 0.10, func() -> void: _open(0.95, 1.2))
	_at(end + 0.35, func() -> void: _relax(0.6))
	_at(end + 0.40, func() -> void: _gait = true)
	_length = end + 1.05


func _pace() -> float:
	return 1.0


func _stomp_with(k: String, t: float, _speed: float) -> void:
	var s := Actor.foot_side(k)
	_at(t, func() -> void:
		_gait = false
		var home := _home(k, ground())
		_step(k, home + Vector3.UP * 1.95 - _ahead() * 0.25, Actor.home_yaw(k) + _root.rotation.y, 0.52, 0.0, -16.0, Callable(), "out")
		_to("roll", -5.5 * s, 0.5)
		_to("pitch", 6.5, 0.5)
		_to("x", -0.35 * s, 0.5)
		_to("y", 0.10, 0.5)
		fire.sound("servo", 1.0))
	_at(t + 0.78, func() -> void:
		var home := _home(k, ground())
		var off := _flat(_player + _run * 0.16) - _flat(home)
		# 膝が届く所まで
		var to := home + off.limit_length(2.7)
		var local := ground().affine_inverse() * to
		local.x = clampf(local.x * s, 1.5, 4.9) * s
		local.z = clampf(local.z, -0.1, 4.0)
		to = _within_leg(k, ground() * local, -0.35, -6.0, 4.5 * s)
		_spot = _flat(to)
		fire.sound("sweep", -2.0, 1.5)
		_swing(k, to, Actor.home_yaw(k) + _root.rotation.y, 0.17, 0.0, _stomped.bind(k), "in")
		_to("roll", 4.5 * s, 0.17, "in")
		_to("pitch", -6.0, 0.17, "in")
		_to("y", -0.20, 0.17, "in"))
	_will(t + 0.95, t + 1.09, "stomp", {"side": k})


## 前脚の付け根から、膝を伸ばし切らずに届く所へ縮める。胴の着く時の形で測る
func _within_leg(k: String, to: Vector3, y: float, pitch: float, roll: float) -> Vector3:
	var body := ground() * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-pitch)) * Basis(Vector3.BACK, deg_to_rad(roll)), Vector3(_val.x, Actor.BASE_Y + y, 0.0))
	var hip := body * Actor.root_of(k)
	var down := hip.y - to.y
	var reach := sqrt(maxf(0.5, 3.36 * 3.36 - down * down))
	return _flat(hip) + (_flat(to) - _flat(hip)).limit_length(reach) + Vector3.UP * to.y


func _stomped(k: String) -> void:
	fire.wave(_foot[k].at, "shell", 20.5, false, clip, 1.0)
	_stuck = k                       # 体重を乗せ切った足は、しばらく上がらない。ここを斬ると壊れやすい
	fire.sound("stomp")
	_kick("y", -1.5)
	_kick("pitch", -14.0)


# 6 鋤落とし ------------------------------------------------------------------
## 後ろや横の相手へ、鋤を高く振り上げて突き刺す。深く刺さり、しばらく抜けない
func _m_drop() -> void:
	var k := _side.to_lower()
	var s := Actor.foot_side(k)
	_gait = false
	var twist := _wind(k, _player)
	_at(0.0, func() -> void:
		# 胴をひねって肩を相手から遠ざけ、腕を伸ばしたまま、空へ高く振り上げる
		var spot := _chop_spot(k, _player, twist)
		var hub := _shoulder_at(k, twist)
		var out := _flat(spot - hub).normalized()
		_swing(k, hub + out * 3.3 + Vector3.UP * 4.0, atan2(out.x, out.z), 0.62, 24.0, Callable(), "out")
		_to("yaw", twist, 0.58, "back")
		_to("pitch", -5.5 if absf(_bearing(_player)) < 120.0 else 6.0, 0.55)
		_to("roll", -5.0 * s, 0.55)
		_to("y", 0.05, 0.5)
		fire.sound("servo", 2.0)
		_actor.look.lamp("Fore_" + _side, 2.0))
	_at(0.82, func() -> void:
		_spot = _chop_spot(k, _player + _run * 0.18, twist)
		var to := _spot + Vector3.UP * (Actor.HINGE - DIG - 0.12)
		var out := _spot - _shoulder_at(k, twist)
		fire.sound("sweep", -2.0, 1.3)
		_swing(k, to, atan2(out.x, out.z), 0.17, 0.0, _dropped.bind(k), "in")
		_to("pitch", 4.0, 0.17, "in")
		_to("roll", 5.0 * s, 0.17, "in")
		_to("y", -0.45, 0.17, "in"))
	_will(0.99, 1.13, "drop", {"side": _side})
	_at(1.10, func() -> void: _open(1.25, 1.35))
	# 抜こうとして2度揺する
	for i in 2:
		_at(1.45 + 0.38 * i, func() -> void:
			_kick("pitch", -16.0)
			_kick("y", 0.9)
			fire.dust.dust(_spot, 0.6, Vector3.ZERO)
			fire.sound("servo", -2.0))
	_at(2.25, func() -> void:
		_pull_out(0.4)
		_actor.look.lamp("Fore_" + _side, 1.0)
		_relax(0.6))
	_length = 2.75


## 胴をひねった時の、鋤の腕の付け根(床の上)
func _shoulder_at(k: String, twist: float) -> Vector3:
	var at := Actor.TURRET + Vector3(Actor.foot_side(k) * Actor.SHOULDER.x, Actor.SHOULDER.y + Actor.BASE_Y, Actor.SHOULDER.z)
	return ground() * at.rotated(Vector3.UP, deg_to_rad(twist))


## 腕が伸び切って当たるように、胴をどちらへひねるか。肩が相手からいちばん離れる向き
func _wind(k: String, p: Vector3) -> float:
	var best := 0.0
	var far := 0.0
	for t: float in [-WIND, 0.0, WIND]:
		var d := minf(ARM_LONG, _flat(_shoulder_at(k, t)).distance_to(_flat(p)))
		if d > far + 0.05:
			far = d
			best = t
	return best


## 鋤が刺さる所。腕がほぼ伸び切る長さの中で、相手にいちばん近い所
func _chop_spot(k: String, p: Vector3, twist: float) -> Vector3:
	var s := Actor.foot_side(k)
	var turned := ground().basis.rotated(Vector3.UP, deg_to_rad(twist))
	var hub := _flat(_shoulder_at(k, twist))
	var off := turned.inverse() * (_flat(p) - hub)
	var turn := clampf(rad_to_deg(atan2(off.x * s, off.z)), 62.0, 205.0) if off.x * s > 0.0 or off.z < 0.0 else 62.0
	var far := clampf(Vector2(off.x, off.z).length(), ARM_SHORT, ARM_LONG)
	return hub + turned * (Vector3(sin(deg_to_rad(turn)) * s, 0, cos(deg_to_rad(turn))) * far)


func _dropped(k: String) -> void:
	_stuck = k
	fire.wave(_flat(_foot[k].at), "big", 48.0, false, clip, 1.1)
	fire.sound("spade", 2.0, 0.85)
	fire.sound("stomp", -5.0)
	_kick("y", -1.0)


# 7 鋤払い --------------------------------------------------------------------
## 鋤を前へ引いてから、床すれすれを後ろへ払う。刃の動く向きへ吹っ飛ぶ
func _m_sweep() -> void:
	var k := _side.to_lower()
	var s := Actor.foot_side(k)
	_gait = false
	# 後ろ寄りの相手は前から後ろへ、横に居る相手は後ろから前へ払う。どちらも、当たる時に腕が伸び切る
	var back := _lane(k) != -1
	var hub := ground() * (Actor.TURRET + Vector3(s * Actor.SHOULDER.x, 0, Actor.SHOULDER.z))
	var far := clampf(_flat(_player).distance_to(_flat(hub)), 4.9, 5.4)
	var from := 82.0 if back else 192.0      # 胴も同じ側へひねって構える。胴から見て58〜214度の中
	var to := 184.0 if back else 80.0
	var wind := 24.0 * s if back else -22.0 * s
	_at(0.0, func() -> void:
		_swing(k, _arc(k, from + (4.0 if back else -4.0), 2.9, 2.2), deg_to_rad(from) * s + _root.rotation.y, 0.58, 30.0, Callable(), "out")
		_to("yaw", wind, 0.55)
		_to("roll", -3.5 * s, 0.55)
		_to("pitch", -3.0, 0.55)
		_actor.look.lamp("Fore_" + _side, 2.0)
		fire.sound("servo", 2.0))
	_at(0.62, func() -> void: _step(k, _arc(k, from, 2.7, 1.5), deg_to_rad(from) * s + _root.rotation.y, 0.24, 0.0, 34.0, Callable()))      # ひじを曲げて引き切り、いったん止まる
	_at(0.98, func() -> void:
		_sweep = {"k": k, "from": from, "to": to, "t": 0.0, "dur": 0.46, "far": far, "last": []}
		_to("yaw", -wind, 0.42, "in" if back else "io")
		_to("roll", -6.0 * s, 0.20)              # 腕と逆へ胴を傾け、肩を上げて腕を遠くまで出す
		_at_late(0.32, func() -> void: _to("roll", 3.0 * s, 0.40))
		fire.sound("sweep"))
	_will(1.05, 1.38, "sweep", {"side": _side, "way": s if back else -s})
	_at(1.44, func() -> void: _open(1.0, 1.25))
	_at(1.74, func() -> void:
		_step(k, _home(k, ground()), Actor.home_yaw(k) + _root.rotation.y, 0.45, 0.35, 0.0, _stepped.bind(k))
		_actor.look.lamp("Fore_" + _side, 1.0)
		_relax(0.6))
	_length = 2.37


## 鋤払いが届くか。1 前から後ろへ、-1 後ろから前へ、-2 届かない
func _lane(k: String) -> int:
	var s := Actor.foot_side(k)
	for way: int in [1, -1]:
		var lane := ground().basis.inverse() * (_flat(_player) - _flat(_shoulder_at(k, (24.0 if way > 0 else 12.0) * s)))
		var turn := fposmod(rad_to_deg(atan2(lane.x * s, lane.z)), 360.0)
		if lane.length() > 3.9 and lane.length() < 6.4 and turn > (96.0 if way > 0 else 82.0) and turn < (184.0 if way > 0 else 160.0):
			return way
	return -2


## 肩を中心に、横へ開いた角度(前が0、後ろが180)と、出した長さの所
func _arc(k: String, degrees: float, far: float, high: float) -> Vector3:
	var s := Actor.foot_side(k)
	var g := ground()
	var hub := _shoulder(k)
	var a := deg_to_rad(degrees)
	return _flat(hub) + g.basis * (Vector3(sin(a) * s, 0, cos(a)) * far) + Vector3.UP * high


func _advance_sweep(dt: float) -> void:
	if _sweep.is_empty():
		return
	var w := _sweep
	w.t = minf(float(w.t) + dt, w.dur)
	var u := float(w.t) / float(w.dur)
	var turn := lerpf(w.from, w.to, _curve(u, "io"))
	var f: Dictionary = _foot[w.k]
	# 胴の回りに腕が遅れて付いて来て、払いながら伸び、相手の前で伸び切る
	f.at = _arc(w.k, turn, lerpf(2.7, w.far, smoothstep(0.0, w.get("out", 0.25), u)), lerpf(1.5, 1.18, smoothstep(0.0, 0.3, u)))
	f.yaw = deg_to_rad(turn) * Actor.foot_side(w.k) + _root.rotation.y
	f.tip = 34.0
	f.dur = 0.0
	fire.dust.sweep(_flat(f.at) + (f.at - _arc(w.k, turn, 0.0, 1.18)).normalized() * 0.6)
	w["live"] = u > float(w.get("from_u", 0.2)) and u < 0.98
	if u >= 1.0:
		fire.dust.end_sweep()
		_sweep = {}


## 払う鋤の当たり。肘から刃先までの、今の形で調べる
func _sweep_contact(player: Vector3) -> void:
	if _sweep.is_empty() or not _sweep.get("live", false) or _sweep.get("hit", false):
		return
	var side: String = str(_sweep.k).to_upper()
	var fore := _actor.part("Fore_" + side)
	var blade := _actor.part("Blade_" + side)
	var now := [fore.origin, blade.origin, blade.origin - blade.basis.y * 1.1]
	var last: Array = _sweep.get("last", [])
	if last.is_empty():
		last = now
	for step in 3:
		var u := (step + 1) / 3.0
		var a: Vector3 = (last[0] as Vector3).lerp(now[0], u)
		var b: Vector3 = (last[1] as Vector3).lerp(now[1], u)
		var c: Vector3 = (last[2] as Vector3).lerp(now[2], u)
		if Fire.touches(a, b, player, 0.50) or Fire.touches(b, c, player, 0.42):
			var out := _flat(player) - _flat(_root.global_position)
			var along := _flat(now[1] - last[1]).normalized()
			fire.hit(26.0, (along * 0.4 if id == 18 else along * 1.2) + out.normalized(), true, clip)
			_sweep["hit"] = true
			break
	_sweep["last"] = now


# 8 機銃掃射 ------------------------------------------------------------------
## 胴を片側へひねり、反対側へ掃く。ひねった側の逆へステップすれば、掃き終わりの外へ抜けられる
func _m_strafe() -> void:
	var way := 1.0 if _rng.randf() < 0.5 else -1.0
	if _circled() > 0.3:
		way = -signf(_orbit)                  # 走る向きと同じ向きへ掃く。逆へ切り返せば抜けられる
	_track = {}
	_face(50.0, 0.55)
	_at(0.55, func() -> void:
		_gait = false
		_square()
		_to("yaw", way * (35.0 if _lost() == 0 else 20.0), 0.44, "back")      # 胴を大きくひねり、砲を高くどけて、胴の機銃だけを残す
		_to("roll", -8.0 * way, 0.44)
		_to("y", 0.10, 0.45)
		_to("pitch", -9.0, 0.45)
		for s: String in ["L", "R"]:
			if not drones.away(s):
				_to(s + ".el", 44.0, 0.42)
			_to(s + ".shield", 44.0, 0.42)
		fire.sound("latch", 1.0))
	_at(1.10, func() -> void:
		_to("yaw", -way * 24.0, 1.25)
		_to("roll", 5.0 * way, 1.25)
		_fire_counter_until = INF
		_bullets = {"left": 1.25, "due": 0.0, "hits": 0, "cool": 0.0})
	_will(1.66, 2.10, "strafe", {"way": -way})
	_at(2.40, func() -> void: _open(0.7, 1.1))
	_at(2.50, func() -> void: _relax(0.6))
	_length = 3.1


func _advance_bullets(dt: float, player: Vector3) -> void:
	if _bullets.is_empty():
		return
	var g := _bullets
	g.left = float(g.left) - dt
	g.due = float(g.due) - dt
	g.cool = float(g.cool) - dt
	var frame := ground() * _actor.body_frame()
	var from := frame * (Actor.TURRET + MG)
	# 相手の足元の床へ当てる。着弾の列が床を走って来るのが見える
	var flat := _flat(frame.basis.z).normalized()
	var far := clampf(_flat(player - from).length(), 3.0, 16.0)
	var way := (flat * far + Vector3.UP * (0.22 - from.y)).normalized()
	if g.due <= 0.0:
		g.due = 0.042
		var stray := way.rotated(Vector3.UP, _rng.randf_range(-0.012, 0.012))
		var reach := minf(26.0, (from.y - 0.02) / maxf(0.02, -stray.y))
		fire.tracer(from, stray, reach)
		fire.muzzle(from, stray, 0.34)
		fire.sound("gun")
		_kick("pitch", 1.6)
		if reach < 25.0:
			fire.dust.dust(from + stray * reach, 0.55, flat, 0.12)
			fire.sound("ricochet", -3.0)
	if g.cool <= 0.0 and Fire.touches(from, from + way * 24.0, player, 0.16):
		g.cool = 0.16
		g.hits = int(g.hits) + 1
		fire.hit(8.0, way, false, clip, int(g.hits) > 1)
	if g.left <= 0.0:
		_fire_counter_until = _clock + FIRE_COUNTER_TAIL
		_bullets = {}


# 9 反動後退 ------------------------------------------------------------------
## 正面に居座る相手へ。鋤を浮かせたまま足元へ撃ち、その反動で後ろへ跳び退く
func _m_recoil() -> void:
	var s := _side if not drones.away(_side) else ("R" if _side == "L" else "L")
	_gait = false
	_face(45.0, 0.35)
	_at(0.0, func() -> void:                  # 止まって見えないよう、すぐに片方の砲を下げ始める
		fire.sound("latch")
		_to(s + ".el", 2.0, 0.5)
		_to(s + ".collar", 30.0, 0.5)
		_to("y", -0.25, 0.3))
	_at(0.20, func() -> void:
		_gait = false
		_raise_spades(0.26))                  # 後ろの脚を高く振り上げ、
	_at(0.48, func() -> void:
		_stoop(0.40, 0.15)                     # 遠くの床へ突いて伸ばし、前へ大きく倒れて足元を狙う
		_to(s + ".collar", 30.0, 0.35)
		_to(s + ".shield", 30.0, 0.4)
		_actor.look.lamp("Collar_" + s, 2.6)
		_track = {"gun": [s], "low": 0.0, "until": 0.92})
	_hold_at = 0.90
	var other := "R" if s == "L" else "L"
	_at_shot(1.06, func() -> void:
		var m := _muzzle(s)
		fire.muzzle(m.origin, m.basis.z, 1.35)
		fire.wave(_floor_at(s), "big", 24.0, true, clip, 1.0)
		fire.sound("cannon")
		fire.sound("blast", -3.0)
		_recoil(s, 1.0, false)                 # 体は跳び退く勢いになる
		_actor.look.lamp("Collar_" + s, 1.0)
		_leap(-_ahead() * 9.0, 0.74, 1.05, true)
		_to("z", 0.0, 0.4)
		_to("y", 0.42, 0.24, "out")           # 反動で前が跳ね上がって宙に浮き、後ろの鋤から着く
		_to("pitch", 8.0, 0.24, "out")
		if not drones.away(other):
			_at_late(0.12, func() -> void: _to(s + ".el", 55.0, 0.45))      # 撃ち終わった砲は上げて、次に撃つ砲を見せる
		_at_late(0.26, func() -> void:
			_to("y", -0.66, 0.42, "in")
			_to("pitch", -8.0, 0.30)))
	_will(1.06, 1.23, "blast", {"side": s, "floor": s})
	var land := 1.06 + 0.78
	if not drones.away(other):
		_land_shot(other, 1.06, land)
	var more := 1.0 if _lame(other) and not drones.away(other) else 0.0
	_at(land + 0.30, func() -> void: _open(1.0 + more, 1.3 if more == 0.0 else 1.45))
	_at(land + 0.45 + more, func() -> void: _pull_out())
	_at(land + 0.55 + more, func() -> void: _relax(0.6))
	_length = land + 1.15 + more


## 4本とも床を離れ、体ごと移る。着いた足はそのまま床に止まる
func _leap(by: Vector3, dur: float, high: float, bite := false) -> void:
	_sprung = LEAP_REST
	leaps += 1
	fire.sound("jump")
	var g := ground()
	# 跳んでいる間に、相手の居る方へ向き直る。回り込む相手にも、着いた時に砲が向く
	var see := _flat(_ahead_of(dur * 0.6) if Tuning.foresee > 0.0 else _player + _run * (dur * 0.6)) - _flat(g.origin + by)
	var turn := clampf(_flat(g.basis.z).signed_angle_to(see, Vector3.UP), -deg_to_rad(55.0), deg_to_rad(55.0))
	_slide = {"by": by, "t": 0.0, "dur": dur, "from": g.origin, "yaw": _root.rotation.y, "turn": turn}
	var there := Transform3D(Basis(Vector3.UP, _root.rotation.y + turn), g.origin + by)
	for k: String in Actor.LEGS:
		var to := _home(k, there)
		if bite and Actor.is_spade(k) and _spade[k]:
			to.y = Actor.HINGE - 0.45          # 着く勢いのまま、鋤を床へ打ち込む
		_step(k, to, Actor.home_yaw(k) + _root.rotation.y + turn, dur + (-0.07 if Actor.is_spade(k) else 0.04), high * (0.75 if Actor.is_spade(k) else 1.0), 0.0, _landed.bind(k), "lin")
		fire.dust.dust(_flat(_foot[k].at), 1.1, by.normalized())


func _landed(k: String) -> void:
	fire.dust.thud(_foot[k].at, 1.05)
	fire.dust.dust(_flat(_foot[k].at), 1.2, -_ahead())
	fire.sound("stomp", -5.0)
	_kick("y", -0.8)
	jolts.append([_flat(_foot[k].at), 0.4])


func _advance_slide(dt: float) -> void:
	if _slide.is_empty():
		return
	_slide.t = minf(float(_slide.t) + dt, _slide.dur)
	var u := float(_slide.t) / float(_slide.dur)
	var at := (_slide.from as Vector3) + (_slide.by as Vector3) * (u * (1.6 - 0.6 * u))
	_root.global_position.x = at.x
	_root.global_position.z = at.z
	if _slide.has("turn"):
		_root.rotation.y = wrapf(float(_slide.yaw) + float(_slide.turn) * _curve(u, "io"), -PI, PI)
		if u < 1.0 and _slide.has("near"):
			# 宙にある脚は、胴と一緒に回る
			for k: String in Actor.LEGS:
				_foot[k].at = _home(k, ground()) + Vector3.UP * 0.75 * sin(PI * u) + (ground().basis * (_slide.reach as Vector3) * u if k == _slide.near else Vector3.ZERO)
				_foot[k].yaw = Actor.home_yaw(k) + _root.rotation.y
	if u >= 1.0:
		_slide = {}


# 10 両砲斉射(後半だけ) ----------------------------------------------------------
## 左右の砲を平行にそろえ、3回続けて撃つ。2本の線の間、機体の真正面に抜け道が空く
func _m_line() -> void:
	_track = {"lead": 0.10}
	_face(50.0, 0.55)
	for s: String in ["L", "R"]:
		_to(s + ".el", 30.0, 0.5)
		_to(s + ".shield", 24.0, 0.5)
	fire.sound("latch")
	_at(0.55, func() -> void:
		_raise_spades(0.36)
		_to("y", 0.10, 0.34))
	_at(1.00, func() -> void:
		_dig(0.36, 0.1)
		_to("y", -0.86, 0.5, "back")
		_to("pitch", -10.0, 0.8, "back")
		_lights_to = 2.2
		for s: String in ["L", "R"]:
			_to(s + ".collar", 60.0, 0.6)
			_to(s + ".shield", 78.0, 0.45, "back")
			_actor.look.lamp("Collar_" + s, 2.8)
		fire.sound("servo", 4.0)
		_track["gun"] = ["L", "R"]
		_track["low"] = 0.55
		_track["until"] = 1.42)
	_hold_at = 1.50
	for i in 3:
		var t := 1.75 + 0.30 * i
		_at_shot(t, func() -> void:
			for s: String in ["L", "R"]:
				var m := _muzzle(s)
				fire.shell(m.origin, m.basis.z, 62.0, 0.42, 50.0, true, "lob", 38.0, clip)
				fire.muzzle(m.origin, m.basis.z, 1.15)
				_recoil(s, 0.62)
			_kick("roll", 0.0)
			fire.sound("salvo", -0.7 * i, 0.94 + 0.05 * i)
			jolts.append([_flat(_root.global_position), 0.8]))
		_will(t, t + 0.24, "line")
	_at(2.4, func() -> void: _lights_to = 1.0 if not furious else 1.25)
	_after_shot(2.35, "R" if _lame("R") else "L", 4.6, 1.6, 0.25)


# 13 跳び旋回 -------------------------------------------------------------------
## 横や後ろに居座る相手へ。4本の脚で跳んで一気に向き直り、近い側の前脚で着地を打つ。すぐ砲へつなぐ
func _m_hop() -> void:
	_gait = false
	_halt()
	_to("y", -0.92, 0.46, "back")
	_to("pitch", -3.5, 0.4)
	fire.sound("servo", 4.0, 0.85)
	for k: String in Actor.LEGS:              # 踏ん張った足元から土煙
		_at(0.16, func() -> void: fire.dust.dust(_flat(_foot[k].at), 1.0, Vector3.ZERO))
		_at(0.40, func() -> void: fire.dust.dust(_flat(_foot[k].at), 0.7, Vector3.ZERO))
	_lights_to = 2.0
	_at(0.62, func() -> void:
		fire.sound("jump", 0.0, 1.10)
		# 相手が、斜め前(前脚の下りる所)へ来るだけ回る
		var gap := _bearing(_player + _run * 0.3)
		var turn := clampf(gap - signf(gap) * 34.0, -115.0, 115.0)
		var g := ground()
		var there := Transform3D(Basis(Vector3.UP, _root.rotation.y + deg_to_rad(turn)), g.origin)
		_slide = {"by": Vector3.ZERO, "t": 0.0, "dur": 0.44, "from": g.origin, "yaw": _root.rotation.y, "turn": deg_to_rad(turn)}
		_side = "L" if turn >= 0.0 else "R"
		var near := "L" if (there * Actor.home("L")).distance_to(_player) < (there * Actor.home("R")).distance_to(_player) else "R"
		if _limping() == 1:
			near = "L" if _leg.L else "R"
		var reach := there.affine_inverse() * (_flat(_player + _run * 0.3)) - there.affine_inverse() * _flat(there * Actor.home(near))
		reach = Vector3(reach.x, 0.0, reach.z).limit_length(1.25)
		# 膝の伸び切らない所まで
		var hip := _flat(Actor.root_of(near))
		var rest := _flat(Actor.home(near))
		reach = hip + (rest + reach - hip).limit_length(2.6) - rest
		striking_legs = ["leg_" + near.to_lower()]
		_slide["near"] = near
		_slide["reach"] = reach
		for k: String in Actor.LEGS:
			_step(k, _home(k, there) + (there.basis * reach if k == near else Vector3.ZERO), Actor.home_yaw(k) + _root.rotation.y + deg_to_rad(turn), 0.44, 0.75, 0.0, _hopped.bind(k, k == near), "lin")
			fire.dust.dust(_flat(_foot[k].at), 0.9, Vector3.ZERO)
		_spot = _flat(there * Actor.home(near)) + there.basis * reach
		_to("y", 0.35, 0.22, "out")
		_at_late(0.24, func() -> void: _to("y", -0.35, 0.20, "in"))
		_to("roll", -5.0 * signf(turn), 0.3)
		_at_late(0.3, func() -> void: _to("roll", 0.0, 0.3)))
	_will(1.06, 1.20, "stomp")
	_at(1.25, func() -> void:
		_lights_to = 1.25 if furious else 1.0
		_open(0.55, 1.1)
		_relax(0.5))
	_length = 1.85


# 14 体当たり -------------------------------------------------------------------
## 貼り付いた相手へ。重心を大きく後ろへ引いて止まり、4本の脚で床を蹴って、胴ごと前へぶつける。
## 当たれば相手は外へ大きく吹っ飛び、そのまま砲撃へつなぐ。避ければ、行き過ぎて止まった機体の脇が空く
func _m_ram() -> void:
	var lead := 1.0 if _rng.randf() < 0.5 else -1.0      # どちらの肩からぶつけるか
	_face(80.0, 0.34)
	fire.sound("charge", 2.0, 0.75)
	_to("y", -0.30, 0.34)
	for s: String in ["L", "R"]:
		_to(s + ".shield", 72.0, 0.55, "back")
		if not drones.away(s):
			_to(s + ".el", 4.0, 0.45)
	_to("yaw", 16.0 * lead, 0.34)
	_at(0.36, func() -> void:
		_gait = false
		_halt()
		_lights_to = 2.0
		_to("z", -1.25, 0.40, "back")          # 後ろへ引いて、前脚が伸び、尻が沈む
		_to("y", -0.72, 0.40, "back")
		_to("pitch", 9.0, 0.40, "back")
		_to("yaw", 36.0 * lead, 0.40, "back")
		_to("roll", 9.0 * lead, 0.40, "back")
		fire.sound("servo", 4.0, 0.75))
	# 胴を引いてひねる分だけ、前の2本を後ろへ踏み直す。床を引っかくように、片足ずつ
	for i in 2:
		var k: String = ["L", "R"][i] if lead > 0.0 else ["R", "L"][i]
		_at(0.34 + 0.13 * i, func() -> void:
			var base := ground() * Transform3D(Basis(Vector3.UP, deg_to_rad(30.0 * lead)), Vector3(0, 0, -1.15))
			_step(k, _home(k, base), Actor.home_yaw(k) + _root.rotation.y + deg_to_rad(30.0 * lead), 0.20, 0.34, 0.0, _stepped.bind(k)))
	for i in 2:
		var k: String = ["r", "l"][i] if lead > 0.0 else ["l", "r"][i]
		_at(0.36 + 0.10 * i, func() -> void:
			var base := ground() * Transform3D(Basis(Vector3.UP, deg_to_rad(33.0 * lead)), Vector3(0, 0, -1.25))
			var wide := base.basis * Vector3(0, 0, 1.2).rotated(Vector3.UP, Actor.home_yaw(k))      # 沈む分、鋤は外へ張って突っ張る
			_step(k, _home(k, base) + wide, Actor.home_yaw(k) + _root.rotation.y + deg_to_rad(33.0 * lead), 0.22, 0.30, 0.0, _stepped.bind(k)))
	_hold_at = 0.92
	_at(1.00, func() -> void:
		var g := ground()
		var far := clampf((_flat(_player + _run * 0.12) - g.origin).dot(_ahead()) - RAM_FRONT + 1.1, 2.2, 6.5 if _limping() == 0 else 4.2)
		var dur := 0.26 + 0.035 * far
		var there := Transform3D(g.basis, g.origin + _ahead() * far)
		_slide = {"by": _ahead() * far, "t": 0.0, "dur": dur, "from": g.origin}
		_ram = {"left": dur + 0.05, "wait": RAM_FULL - 0.02}
		_spot = g.origin
		for k: String in Actor.LEGS:
			fire.dust.dust(_flat(_foot[k].at), 1.3, -_ahead())
			if not Actor.is_spade(k):
				_step(k, _home(k, there), Actor.home_yaw(k) + _root.rotation.y, dur * 0.85, 0.42, 0.0, _landed.bind(k), "out")
			else:                         # 鋤脚は床に残して体を押し出し、伸び切ってから引き寄せる
				_at_late(0.03, func() -> void: _step(k, _home(k, there), Actor.home_yaw(k) + _root.rotation.y, dur + 0.09, 0.42, 0.0, _landed.bind(k), "lin"))
		_to("z", 0.75, RAM_FULL)
		_to("y", -0.18, RAM_FULL)
		_to("pitch", -11.0, RAM_FULL)
		_to("yaw", -14.0 * lead, RAM_FULL)
		_to("roll", -5.0 * lead, RAM_FULL)
		for s: String in ["L", "R"]:
			_to(s + ".shield", 20.0, 0.14)
		fire.sound("ram", 0.0, 0.96)
		_at_late(dur, func() -> void:
			_to("y", -0.78, 0.16, "out")
			_to("z", 0.45, 0.35)
			_to("pitch", -5.0, 0.30)
			_lights_to = 1.25 if furious else 1.0
			if _down_for <= 0.0:                  # 空振り。行き過ぎて止まる
				_open(1.35, 1.25)))
	_sprung = LEAP_REST
	_will(1.12, 1.36, "ram")
	_at(2.55, func() -> void: _relax(0.6))
	_length = 3.0


## 体当たりの当たり。胴の前の板が、相手に触れたか
func _advance_ram(dt: float, player: Vector3) -> void:
	if _ram.is_empty():
		return
	_ram.left = float(_ram.left) - dt
	_ram.wait = float(_ram.wait) - dt
	if float(_ram.wait) > 0.0:
		return                    # 胴が伸び切る前には当てない
	var p := ground().affine_inverse() * _flat(player)
	var front := RAM_FRONT + maxf(0.0, _val.z)
	if absf(p.x) < 2.3 and p.z > 0.0 and p.z < front + 0.35 and player.y < 2.4:
		fire.hit(25.0 if id == 16 else 23.0, _flat(player - _root.global_position), true, clip)
		fire.dust.dust(_flat(player), 1.2, _ahead())
		jolts.append([_flat(player), 0.9])
		_kick("z", -2.2)
		_ram = {}
	elif float(_ram.left) <= 0.0:
		_ram = {}


## 戦場から: 今の一撃で相手が吹っ飛んだ。起き上がって避けられる間を残して、砲撃へつなぐ
func blown(seconds: float) -> void:
	_down_for = seconds + 0.55
	if phase == "attack" and id in [14, 16]:
		_length = minf(_length, clip_time + 0.55)


# 15 飛び退き -------------------------------------------------------------------
## 貼り付いた相手から、一気に離れる。沈む、4本で床を蹴って後ろへ跳ぶ、鋤から深く着く。着いた勢いのまま砲撃へつなぐ
func _m_back() -> void:
	_gait = false
	_halt()
	_to("y", -0.98, 0.34, "back")
	_to("pitch", -8.0, 0.34)
	fire.sound("servo", 4.0, 0.9)
	for s: String in ["L", "R"]:
		_to(s + ".shield", 60.0, 0.34, "back")
		if not drones.away(s):
			_to(s + ".el", 8.0, 0.34)
	var gun := _side if not drones.away(_side) else ("R" if _side == "L" else "L")
	var shoots := not drones.away(gun)
	_at(0.46, func() -> void:
		var turn := _bearing(_player)
		_leap(-_ahead().rotated(Vector3.UP, deg_to_rad(clampf(turn, -45.0, 45.0))) * 11.5, 0.78, 1.5, shoots)
		for k: String in Actor.LEGS:
			fire.dust.dust(_flat(_foot[k].at), 1.4, _ahead())
		fire.sound("sweep", 2.0, 0.8)
		_to("y", 0.80, 0.30, "out")
		_to("pitch", 9.0, 0.24, "out")          # 前を上げて宙に浮き、すぐに砲を相手へ伏せる
		for s: String in ["L", "R"]:
			if not drones.away(s) and (s != gun or not shoots):
				_to(s + ".el", 60.0, 0.40)       # 撃たない方の砲は高く上げて、撃つ砲を見せる
		_at_late(0.24, func() -> void: _to("pitch", -8.0, 0.34))
		_at_late(0.38, func() -> void: _to("y", -0.30, 0.40, "in")))      # 腰を残して着く。撃った勢いで沈む分
	if not shoots:
		_length = 1.36
		return
	var land := 0.46 + 0.82
	_land_shot(gun, 0.46, land)
	_last_gun = 1
	var more := 1.1 if _lame(gun) else 0.0
	_at(land + 0.25, func() -> void: _open(0.7 + more, 1.2 if more == 0.0 else 1.45))
	_at(land + 0.55 + more, func() -> void: _pull_out())
	_at(land + 0.60 + more, func() -> void: _relax(0.45))
	_length = land + 1.05 + more


## 間合いが空いた後の砲撃。同じ物を続けない。撃てる砲が無ければ false
func _chain() -> bool:
	if (drones.away("L") and drones.away("R")) or (drones.working() and not furious):
		return false              # 子機が撃っている。前半は砲を重ねない
	var bag: Array = [1, 2, 3] + ([10] if furious and not drones.busy() else [])
	bag.erase(_last_gun)
	var pick: int = bag[_rng.randi() % bag.size()]
	if _down_for <= 0.0 and not drones.busy() and drones.cool <= 2.5 * _limping() and not _fury_due:
		pick = 4                  # 子機は、離れた所から放つ。寄って来る相手を、本体の前で足止めする
	_last_gun = pick
	var side := "L" if _bearing(_player) >= 0.0 else "R"
	if drones.away(side):
		side = "R" if side == "L" else "L"
	# 倒れている相手には、起き上がってから避けられる時間に着くように始める
	var lead: float = {1: 1.42, 2: 1.30, 3: 3.0, 4: 0.0, 10: 1.75}[pick]
	var spare := maxf(0.0, _down_for * Tuning.tempo - lead)
	_down_for = 0.0
	_begin(pick, side)
	_volley += 1
	_delay = spare
	_since_far = 0.0
	return true


func _hopped(k: String, strikes: bool) -> void:
	if strikes:
		fire.wave(_foot[k].at, "shell", 35.0, false, clip, 1.0)
		fire.sound("stomp")
	else:
		fire.dust.thud(_foot[k].at, 1.0)
	_kick("y", -0.9)
	_kick("pitch", 6.0 if Actor.is_spade(k) else -6.0)


# 16 振り向き体当たり -----------------------------------------------------------
## 背中の相手へ。振り向く側の防盾を立て、胴を逆へひねって溜め、対角の足を2回踏みかえて向き直り、
## 最後の一歩で、振り向く側の肩(防盾と胴の前の角)から当たる。離れれば届かない
func _m_turn_ram() -> void:
	var s := _side
	var d := Actor.foot_side(s)               # 振り向く向き。防盾と測距儀で先に見せる
	var o := "R" if s == "L" else "L"
	_gait = false
	_halt()
	fire.sound("charge", 2.0, 0.7)
	_to("y", -0.50, 0.40)
	_to("yaw", -24.0 * d, 0.48, "back")
	_to("roll", -7.0 * d, 0.48, "back")
	_to("pitch", 4.0, 0.45)
	_to(s + ".shield", 80.0, 0.42, "back")
	_to(o + ".shield", 20.0, 0.42)
	for q: String in ["L", "R"]:
		if not drones.away(q):
			_to(q + ".el", 12.0, 0.45)
	_lights_to = 2.2
	_actor.look.lamp("Collar_" + s, 2.8)
	# 軸にする反対側の後ろ足を、いったん上げて打ち直す
	_at(0.14, func() -> void: _step(o.to_lower(), _home(o.to_lower(), ground()), Actor.home_yaw(o.to_lower()) + _root.rotation.y, 0.30, 0.8, 0.0, _stepped.bind(o.to_lower())))
	var plan := {}
	var beat := func(first: bool, share: float, dur: float) -> void:
		# 胴が share だけ回り、対角の2本が先にその先の置き場所へ着く
		if first:
			plan["left"] = _full_turn(d)
		var turn: float = float(plan.left) * share
		plan["left"] = float(plan.left) - turn
		var there := Transform3D(Basis(Vector3.UP, _root.rotation.y + deg_to_rad(turn)), ground().origin)
		_slide = {"by": Vector3.ZERO, "t": 0.0, "dur": dur, "from": ground().origin, "yaw": _root.rotation.y, "turn": deg_to_rad(turn)}
		var pair: Array = [s, o.to_lower()] if first else [o, s.to_lower()]
		var rest: Array = [o, s.to_lower()] if first else [s, o.to_lower()]
		for i in 2:
			for k: String in (pair if i == 0 else rest):
				_at_late(dur * 0.42 * i, func() -> void: _step(k, _home(k, there), Actor.home_yaw(k) + there.basis.get_euler().y, dur * 0.56, 0.55, 0.0, _stepped.bind(k)))
		fire.sound("servo", 3.0, 0.8)
	_at(0.58, beat.bind(true, 0.38, 0.40))
	_at(0.99, beat.bind(false, 0.45, 0.36))
	_at(1.38, func() -> void:
		var turn := clampf(_full_turn(d), 0.0, 70.0) if d > 0.0 else clampf(_full_turn(d), -70.0, 0.0)
		var g := ground()
		var way := _flat(_player - g.origin).normalized()
		var far := clampf(_flat(_player - g.origin).length() - RAM_FRONT + 0.7, 1.2, 3.0)
		var dur := 0.30
		var there := Transform3D(Basis(Vector3.UP, _root.rotation.y + deg_to_rad(turn)), g.origin + way * far)
		_slide = {"by": way * far, "t": 0.0, "dur": dur, "from": g.origin, "yaw": _root.rotation.y, "turn": deg_to_rad(turn)}
		_ram = {"left": dur + 0.06, "wait": RAM_FULL - 0.02, "side": d}
		_spot = _flat(_player)
		for k: String in Actor.LEGS:
			fire.dust.dust(_flat(_foot[k].at), 1.2, -way)
			if not Actor.is_spade(k):
				_step(k, _home(k, there), Actor.home_yaw(k) + there.basis.get_euler().y, dur * 0.85, 0.42, 0.0, _landed.bind(k), "out")
			else:
				_at_late(0.03, func() -> void: _step(k, _home(k, there), Actor.home_yaw(k) + there.basis.get_euler().y, dur + 0.09, 0.45, 0.0, _landed.bind(k), "lin"))
		_to("z", 0.70, RAM_FULL)
		_to("y", -0.22, RAM_FULL)
		_to("pitch", -9.0, RAM_FULL)
		_to("yaw", 20.0 * d, RAM_FULL)          # 溜めたひねりを返し、肩を先に出す
		_to("roll", 6.0 * d, RAM_FULL)
		_to(s + ".shield", 34.0, RAM_FULL)
		fire.sound("ram", 0.0, 1.08)
		_at_late(dur, func() -> void:
			_to("y", -0.75, 0.16, "out")
			_to("z", 0.4, 0.35)
			_to("pitch", -4.0, 0.3)
			_lights_to = 1.25 if furious else 1.0
			_actor.look.lamp("Collar_" + s, 1.0)
			if _down_for <= 0.0:
				_open(1.05, 1.2)))
	_will(1.50, 1.74, "turn_ram")
	_at(2.75, func() -> void: _relax(0.6))
	_length = 3.15


## 振り向く側へ回って、相手を正面のやや手前に入れるまでの角度
func _full_turn(d: float) -> float:
	var turn := _bearing(_player + _run * 0.15)
	if turn * d < 0.0 and absf(turn) > 90.0:      # 真後ろを越えられても、決めた向きへ回り切る
		turn += 360.0 * d
	return turn - 12.0 * d if absf(turn) > 12.0 else 0.0


# 17 背後への子機 --------------------------------------------------------------
## 本体は前を向いたまま。6基だけが両脇を回って背中の上へ並び、狙いの線を見せてから順に撃つ
func _m_rear_drones() -> void:
	var s := _side
	if drones.away(s):
		s = "R" if s == "L" else "L"
	_side = s
	drones.squads[s].plan = ["rear"]
	_gait = false
	_to("pitch", 3.0, 0.5)
	_to("y", -0.30, 0.5)
	_to("sight", 0.0, 0.3)
	_bloom(s, 0.05)
	_at(1.10, func() -> void:
		_kick("pitch", -14.0)
		_kick("y", -0.8))
	_at(1.40, func() -> void: _open(0.7, 1.1))
	_at(1.60, func() -> void: _relax(0.5))
	_length = 2.1


# 18 後ろ足の払い --------------------------------------------------------------
## 横や背中の相手へ。相手の側の後ろ足を外へ引きながら、残りの3本を踏みかえて尻を相手へ向け、前へ1歩出て重さを預ける。
## 引いた足で尻の後ろを横切り、床すれすれを払う。離れた分だけ間が開くので、刃が相手の前へ来る時に腕が伸び切る
func _m_tail() -> void:
	var k := _side.to_lower()
	var s := Actor.foot_side(k)
	var o := "r" if k == "l" else "l"
	var turn := _bearing(_player)
	var cross := turn * s < 0.0                  # 相手が反対の側に居る。胴も一緒に回して、そこまで届かせる
	var swing := 0.0 if cross else -s * deg_to_rad(clampf(TAIL - absf(turn), 0.0, 42.0))      # 横に居る相手には、尻を向けてから払う
	var yaw := _root.rotation.y + swing
	var there := Transform3D(Basis(Vector3.UP, yaw), ground().origin)
	# 刃が相手へ届く時に、肩から相手までが腕の伸び切る長さになるだけ、前へ出る
	var off := there.basis.inverse() * (_flat(_player) - _flat(there * (Actor.TURRET + Vector3(Actor.SHOULDER.x * s, 0, Actor.SHOULDER.z))))
	var by := there.basis.z * clampf(sqrt(maxf(1.0, 23.0 - off.x * off.x)) + off.z - 0.85, 0.7, 3.1)
	there.origin += by
	var hub := _flat(ground().affine_inverse() * _shoulder(k))
	var held := func(degrees: float, far: float, high: float) -> Vector3:      # 踏みかえた後の、肩から見た鋤の所
		var a := deg_to_rad(degrees)
		return _flat(there * (hub + Vector3(sin(a) * s, 0, cos(a)) * far)) + Vector3.UP * high
	_gait = false
	_halt()
	_at(0.0, func() -> void:
		_swing(k, held.call(98.0, 3.0, 2.3) - by, deg_to_rad(98.0) * s + yaw, 0.56, 30.0, Callable(), "out")
		_to("yaw", (-14.0 if cross else 14.0) * s, 0.60)
		_to("y", -0.42, 0.55)
		_to("roll", 6.0 * s, 0.60)                  # 払う側を下げて、反対の3本へ乗る
		_to("pitch", -4.0, 0.60)
		_actor.look.lamp("Fore_" + _side, 2.2)
		_lights_to = 1.8
		fire.sound("servo", 3.0, 0.9))
	var step := func(q: String) -> void:
		_step(q, _home(q, there) if not _lame(q) else there * Actor.home(q) - by * 0.12, Actor.home_yaw(q) + yaw, 0.36, 0.45, 0.0, _stepped.bind(q))
	_at(0.08, func() -> void:
		_slide = {"by": by, "t": 0.0, "dur": 0.74, "from": ground().origin, "yaw": _root.rotation.y, "turn": swing}
		step.call("L" if s > 0.0 else "R"))
	_at(0.20, func() -> void: step.call(o))
	_at(0.32, func() -> void: step.call("L" if s < 0.0 else "R"))
	_at(0.60, func() -> void: _step(k, held.call(84.0, 2.8, 1.55), deg_to_rad(84.0) * s + yaw, 0.36, 0.0, 34.0, Callable()))      # ひじを曲げて引き切り、止まる
	_at(1.02, func() -> void:
		_sweep = {"k": k, "from": 84.0, "to": 236.0 if cross else 216.0, "t": 0.0, "dur": 0.56, "far": clampf(_flat(_player).distance_to(_flat(_shoulder(k)) + _ahead() * 0.8) + 0.45, 4.75, 5.2), "last": [], "out": 0.50, "from_u": 0.42}
		_to("yaw", (22.0 if cross else -6.0) * s, 0.50, "in")
		_to("roll", -7.0 * s, 0.26)               # 払う側の肩を上げ、腕を遠くまで出す
		_to("z", 0.85, 0.34)                      # 払いながら、胴をさらに前へ送る
		_at_late(0.46, func() -> void: _to("roll", 2.0 * s, 0.40))
		fire.sound("sweep", 2.0, 0.85))
	_will(1.32, 1.56, "tail", {"side": _side, "way": -s})
	_at(1.62, func() -> void: _open(0.55, 1.2))
	_at(1.86, func() -> void:
		_step(k, _home(k, ground()), Actor.home_yaw(k) + _root.rotation.y, 0.50, 0.7, 0.0, _stepped.bind(k))
		_actor.look.lamp("Fore_" + _side, 1.0)
		_lights_to = 1.25 if furious else 1.0
		_relax(0.6))
	_length = 2.5


# 11 放熱 ---------------------------------------------------------------------
## 貼り付かれた時だけ。放熱板を開いて、胴の周りへ熱い蒸気を吹く
func _m_heat() -> void:
	_gait = false
	_to("y", -0.98, 0.8)                          # 深く沈み、砲を伏せ、防盾と鋤を左右いっぱいに広げる
	_to("pitch", 0.0, 0.6)
	fire.sound("charge", 3.0, 0.7)
	_at(0.0, func() -> void:
		for s: String in ["L", "R"]:
			_to(s + ".vent", 55.0, 0.7)
			_to(s + ".shield", 84.0, 0.62, "back")
			if not drones.away(s):
				_to(s + ".el", -6.0, 0.6, "back")
		for k: String in ["l", "r"]:
			_step(k, _arc(k, 104.0, 4.1, Actor.HINGE), deg_to_rad(104.0) * Actor.foot_side(k) + _root.rotation.y, 0.55, 0.9, 0.0, _stepped.bind(k))
		_lights_to = 2.4)
	# 漏れる湯気が、当たる所の端まで少しずつ広がる
	for i in 6:
		_at(0.12 + 0.14 * i, func() -> void:
			if i == 0:
				fire.sound("vent", -4.0)
			_vent_steam(0.40 + 0.13 * i, 0.28 * i))
	_at(0.98, func() -> void:
		_to("y", 0.05, 0.14, "out")
		_vent_steam(1.6)
		_vent_steam(1.2, 1.0)
		fire.sound("steam")
		_kick("y", 2.0)
		jolts.append([_flat(_root.global_position), 0.35])
		_bullets = {}
		if _gap(_player) <= 1.75 and _player.y < 2.0:
			var off := _flat(_player) - _flat(ground() * Vector3(0, 0, MIDDLE))
			fire.hit(11.0, off, true, clip))
	_will(0.98, 1.06, "heat")
	_at(1.25, func() -> void:
		_lights_to = 1.25 if furious else 1.0
		_open(0.95, 1.2)
		for k: String in ["l", "r"]:
			_step(k, _home(k, ground()), Actor.home_yaw(k) + _root.rotation.y, 0.6, 0.5, 0.0, _stepped.bind(k))
		_relax(0.8))
	_length = 2.25


## 胴の縁から外へ吹く蒸気。低く、外へ流れる
func _vent_steam(power: float, out_by := 0.0) -> void:
	var g := ground()
	var n := 9 if power < 0.7 else 24
	for i in n:
		var a := TAU * (i + _rng.randf() * 0.6) / n
		var way := Vector3(sin(a), 0, cos(a))
		var edge := Vector3(clampf(way.x * 4.2, -HALF.x, HALF.x), 0.0, clampf(way.z * 4.2, -HALF.y, HALF.y) + MIDDLE)
		fire.steam.jet(g * (edge + way * out_by) + Vector3.UP * maxf(0.35, 1.15 - out_by * 0.6), g.basis * way, power)
	# 砲の付け根の放熱板から、斜め上へ
	var body := g * _actor.body_frame()
	for s: String in ["L", "R"]:
		var out := body.basis * Vector3(Actor.foot_side(s) * 0.8, 0.75, -0.25).normalized()
		fire.steam.plume(body * (Actor.TURRET + Vector3(Actor.foot_side(s) * 2.1, 1.9, -1.0)), out, power)


# --- 選ぶ --------------------------------------------------------------------

func _choices() -> Array:
	var turn := _bearing(_player)
	var off := absf(turn)
	var side := "L" if turn >= 0.0 else "R"
	var gap := _gap(_player)
	var both := drones.away("L") and drones.away("R")
	var any := drones.busy()
	var gun_free := not drones.away("L") or not drones.away("R")
	var near_gun := side if not drones.away(side) else ("R" if side == "L" else "L")
	var out: Array = []
	var k := side.to_lower()
	if off > 62.0 and gap < 3.4:
		var rear := _rear_choices(turn, k, both, any)
		if _cling > CLING and not rear.is_empty():
			return rear
		for c: Array in rear:                 # 貼り付かれて間もないうちも、たまに出す
			c[1] = float(c[1]) * lerpf(0.3, 1.3, _circled())      # 同じ向きに回り続けて横へ出た相手には、すぐ出す
		out.append_array(rear)
	if drones.working():
		# 後半だけ。子機の合間に、短い技を重ねる
		if gun_free and off < 40.0 and gap > 1.0:
			out.append([1, 0.8, near_gun])
			out.append([2, 1.0, near_gun])
		if gun_free and gap > 2.0:
			out.append([3, 0.9, ""])
		if off < 40.0 and gap > 1.6 and gap < 13.0:
			out.append([8, 0.52, ""])
		if off < 100.0 and gap < 2.6:
			out.append([5, 0.8, side])
		if off > 62.0 and _spade[k] and _within_spade(k):
			out.append([6, 0.8, side])
		if _astern > 3.0:
			out.append([13, 0.8, ""])
		if _sprung <= 0.0 and gap < 3.0 and off < 80.0 and _since_far > PATIENCE:
			return [[15, 1.0, ""]] + ([[14, 1.5, ""]] if off < 38.0 else [])        # 子機が攻めている間も、貼り付かれたままにはしない
		return out
	if off < 40.0:
		if gap < 3.4:
			out.append([5, 0.55, side])
			if gun_free:
				out.append([9, 1.25, near_gun])
			out.append([8, 0.2, ""])
		if gap > 1.4 and gun_free:
			out.append([1, 1.9, near_gun])
			out.append([2, 1.3, near_gun])
		if gap > 1.6 and gap < 13.0:
			out.append([8, 0.52, ""])
		if furious and not any and gap > 1.0:
			out.append([10, 1.5, ""])
		if gap > 4.0 and gun_free:
			out.append([3, 1.2, ""])
		if not any and drones.cool <= 2.5 * _limping() and not _fury_due and gap > 3.0:
			out.append([4, 1.0, side])
	else:
		if off < 100.0 and gap < 2.6:
			out.append([5, 1.1, side])
		if off > 62.0 and _spade[k] and _within_spade(k):
			out.append([6, 1.3, side])
		if off > 62.0 and _spade[k] and _lane(k) > -2:
			out.append([7, 3.0, side])         # 払う刃の通り道に居る時だけ
		if not any and drones.cool <= 2.5 * _limping() and not _fury_due and gap > 3.0:
			out.append([4, 1.3, side])
		if gap > 2.0 and gun_free:
			out.append([3, 1.1, ""])
	if _astern > (4.6 if _lost() == 0 else 3.0) and gap < 7.0:
		out.append([13, 0.9 + 0.7 * _lost(), ""])
	if _hug > 2.2 and gap < 1.6:
		out.append([11, 1.4, ""])
	if both and off < 40.0 and gap >= 3.4:
		out.append([8, 1.2, ""])
	_favour_guns(out, off, gap, gun_free, near_gun, any)
	var round_and := _circled()
	if round_and > 0.0 and gap > 1.4 and gap < 13.0 and off < 75.0:
		out.append([8, 1.2 * round_and, ""])            # 回り続ける相手を、後ろから掃いて追う
		if gun_free:
			out.append([3, 1.0 * round_and, ""])        # 回る先へ落として、道をふさぐ
	if round_and > 0.0:                                 # 回る人に一番よく刺さるのは、足元まで届く前傾の砲
		for c: Array in out:
			if int(c[0]) in [1, 9]:
				c[1] = float(c[1]) * (1.0 + (1.2 + Tuning.foresee) * round_and)
	if _sprung <= 0.0 and gap < 3.0 and off < 80.0:
		# 貼り付かれている時間が長いほど、体当たりか飛び退きで間を空ける
		var eager := 0.5 + 0.9 * minf(_since_far, 5.0)
		if _since_far > PATIENCE:
			out.clear()
		if off < 38.0:
			out.append([14, 1.5 * eager, ""])
		out.append([15, 0.7 * eager, ""])
	if _limping() > 0:
		out = _limp_choices(out, off, gap, gun_free)
	return out if _sprung <= 0.0 else out.filter(func(c: Array) -> bool: return c[0] != 9)


## 前脚が壊れた後。壊れた脚で踏む技は消え、突っ込みと飛び跳ねが減る。代わりに、床に据えたまま出せる機銃、曲射、子機が増える
func _limp_choices(out: Array, off: float, gap: float, gun_free: bool) -> Array:
	var both := _limping() == 2
	var kept: Array = []
	for c: Array in out:
		match int(c[0]):
			5:
				if _lame(c[2]):
					continue
			1, 13:
				if both:
					continue
			14:
				if both:
					continue
				c[1] = float(c[1]) * 0.6
			9, 18:                                  # 残った後ろの脚で踏ん張れる技は、両方壊れると増える
				c[1] = float(c[1]) * (1.0 if not both else 1.8)
			8, 3, 4: c[1] = float(c[1]) * (1.4 if not both else 1.8)
		kept.append(c)
	if off < 75.0 and gap > 1.2 and gap < 13.0:
		kept.append([8, 0.5 * _limping(), ""])
	if gun_free and gap > 1.6:
		kept.append([3, 0.4 * _limping(), ""])
	return kept


## 砲で戦うボスにする。足は、砲を向ける間を作るための物で、続けては踏まない
func _favour_guns(out: Array, off: float, gap: float, gun_free: bool, gun: String, any: bool) -> void:
	for c: Array in out:
		match int(c[0]):
			5: c[1] = float(c[1]) * (0.45 if not 5 in _recent else 0.25)
			1: c[1] = float(c[1]) * 1.35
			10: c[1] = float(c[1]) * 1.7
			9: c[1] = float(c[1]) * 1.3
	if gun_free and off >= 40.0 and off < 75.0:
		out.append([9, 1.2, gun])                       # 斜めに貼り付かれたら、砲を下へ撃って離れる
		if gap > 1.4:
			out.append([1, 1.2, gun])
			if furious and not any:
				out.append([10, 1.2, ""])


## 横や後ろに貼り付いた相手への3つ。避け方がそれぞれ違う(離れる / 走り続ける / 合わせて外へ跳ぶ)
func _rear_choices(turn: float, k: String, both: bool, any: bool) -> Array:
	var out: Array = []
	var side := k.to_upper()
	if absf(turn) > 80.0 and _limping() < 2:       # 壊れた側へは、踏みかえが重いので少し減る。両方壊れると、できない
		out.append([16, 1.0 if not _lame(side) else 0.7, side])
	if not any and drones.cool <= 4.0 and not _fury_due:
		out.append([17, 1.2, side])
	if absf(turn) > 97.0 and _spade[k]:
		out.append([18, 2.2, side])
	elif absf(turn) > 155.0 and _spade["r" if k == "l" else "l"]:
		out.append([18, 3.0, "R" if side == "L" else "L"])      # その側の鋤が折れていれば、反対の足で尻の後ろを横切る
	return out


## 同じ向きに回り続けられている強さ(0〜1)
func _circled() -> float:
	return clampf((absf(_orbit) - ORBIT.x) / (ORBIT.y - ORBIT.x), 0.0, 1.0)


func _within_spade(k: String) -> bool:
	return _chop_spot(k, _player, _wind(k, _player)).distance_to(_flat(_player)) < 2.3


func _choose() -> bool:
	var bag := _choices()
	if _leapt:
		_leapt = false
		var guns := bag.filter(func(c: Array) -> bool: return c[0] in [1, 2, 3, 10])
		if not guns.is_empty():
			bag = guns
	var total := 0.0
	var gap := _gap(_player)
	for c: Array in bag:
		var w := float(c[1])
		if not _recent.is_empty() and _recent[0] == c[0]:
			# ほかに出せる技がある時は、同じ技を続けない
			w = 0.0 if bag.size() > 1 else 0.4
		elif c[0] in _recent:
			w *= 0.4
		if _far_count >= 2 and gap < 9.0 and c[0] in [1, 2, 3]:
			w *= 0.25
		c[1] = w
		total += w
	if total <= 0.0:
		return false
	var roll := _rng.randf() * total
	for c: Array in bag:
		roll -= float(c[1])
		if roll <= 0.0 and float(c[1]) > 0.0:
			_far_count = _far_count + 1 if c[0] in [1, 2, 3, 10] else 0
			_begin(c[0], c[2])
			return true
	return false


# --- 時計 --------------------------------------------------------------------

func lie_in_wait() -> void:
	phase = "wait"
	_val.y = -0.86
	_val.pitch = -2.0
	_val["L.el"] = -5.0
	_val["R.el"] = -5.0
	_val["L.shield"] = 0.0
	_val["R.shield"] = 0.0
	_lights = 0.0
	_lights_to = 0.0
	for k: String in Actor.LEGS:
		_plant(k)
	_shine(0.0)
	_pose()


func begin() -> void:
	if phase not in ["stopped", "wait"]:
		return
	fire.se.active = true
	phase = "entry"
	clip = "登場"
	clip_time = 0.0
	_events = []
	_strikes = []
	_next_event = 0
	_at(0.35, func() -> void:
		_lights_to = 1.0
		fire.sound("charge", 2.0, 0.6))
	_at(0.80, func() -> void:
		_to("y", 0.16, 0.8, "io")
		_to("pitch", 2.5, 0.8)
		fire.sound("servo", 6.0, 0.8)
		fire.sound("vent", -6.0, 1.16)
		_vent_steam(0.35))
	_at(1.30, func() -> void: _dig(0.55))
	_at(1.95, func() -> void:
		_to("y", -0.22, 0.35)
		_to("pitch", -2.0, 0.4)
		for s: String in ["L", "R"]:
			_to(s + ".shield", 26.0, 0.45, "back")
			_to(s + ".collar", 30.0, 0.4)
			_to(s + ".vent", 45.0, 0.4)
			_to(s + ".el", 48.0 if s == "L" else 38.0, 0.65, "back")
		fire.sound("vent", -4.0)
		_vent_steam(0.6)
		fire.sound("load"))
	_at(2.62, func() -> void:
		fire.sound("latch")
		_kick("y", -1.0)
		_kick("pitch", 10.0))
	_at(2.90, func() -> void:
		_pull_out()
		_relax(0.75))
	_length = 3.35


func arriving() -> bool:
	return phase in ["wait", "stopped"] or phase == "entry" and clip_time < 1.0


## 当たる攻撃がこの後に残っているか。避けの入力を先に通す合図
func menacing() -> bool:
	for a in alerts:
		if float(a.eta) < 1.4:
			return true
	return false


func open_rate(from: Vector3) -> float:
	var rate := slack_rate if slack > 0.0 else 1.0
	if absf(_bearing(from)) > 100.0:      # 前は厚い装甲、後ろは放熱板。後ろから斬ると深く入る
		rate *= Tuning.rear
	if drones.count_out() > 0:
		rate *= Tuning.thin
	return rate


func exposed() -> bool:
	return slack > 0.0


func select_attack(n: int) -> void:
	automatic = false
	_forced = n
	if phase == "idle":
		_wait = 0.0


func set_automatic(on: bool) -> void:
	automatic = on


## 鋤が折れた、よろけた
func interrupt(left: bool, right: bool, fore_left := true, fore_right := true) -> void:
	_fire_counter_until = -INF
	_shots_pending = 0
	if phase in ["fall", "stopped"]:
		return
	var gone := ""
	for k: String in ["l", "r"]:
		var whole := left if k == "l" else right
		if _spade[k] and not whole:
			gone = k
			_spade[k] = false
			_actor.lose_spade(k)
	for k: String in ["L", "R"]:
		if _leg[k] and not (fore_left if k == "L" else fore_right):
			gone = k
			_leg[k] = false
			_stuck = ""
			_shed(k)
	chase.drop()
	_events = []
	_strikes = []
	_next_event = 0
	_track = {}
	_bullets = {}
	fire.dust.end_sweep()
	_sweep = {}
	_hold = 0.0
	_hold_at = -1.0
	_gait = false
	_ram = {}
	_delay = 0.0
	_halt()
	# 跳んでいる途中で崩れたら、残りの勢いを少しだけ使って、その下に足を着く
	var under := ground()
	if not _slide.is_empty() and not _slide.has("near"):
		var goal := (_slide.from as Vector3) + (_slide.by as Vector3)
		var rest := (goal - under.origin) * Vector3(1, 0, 1) * 0.35
		_slide = {"by": rest, "t": 0.0, "dur": 0.26, "from": under.origin}
		under.origin += rest
	id = 0
	phase = "hurt"
	clip = "よろけ" if gone == "" else ("膝つき" if gone in ["L", "R"] else "鋤折れ")
	clip_time = 0.0
	for s: String in ["L", "R"]:
		_actor.look.lamp("Collar_" + s, 1.0)
		_actor.look.lamp("Fore_" + s, 1.0)
		if drones.squads[s].state == "opening":
			drones.launch(s, drones.squads[s].plan)
	_lights = 0.35
	if gone in ["L", "R"]:
		_kneel(gone, under)
	elif gone != "":
		var way := Actor.foot_side(gone)
		_length = 2.5
		_foot[gone].dur = 0.0
		_step(gone, _home(gone, under) - _ahead() * 0.2, Actor.home_yaw(gone) + _root.rotation.y, 0.30, 0.1, 0.0, _landed.bind(gone), "in")
		_to("pitch", 12.0, 0.32, "in")
		_to("roll", -way * 9.0, 0.32, "in")
		_to("y", -0.62, 0.34, "in")
		_to("yaw", way * 7.0, 0.4)
		_to("z", 0.0, 0.28, "out")
		for s: String in ["L", "R"]:
			_to(s + ".el", 20.0 if s == "L" else 14.0, 0.5)
		fire.sound("crash", -5.0)
		fire.dust.shatter(_flat(_foot[gone].at) + Vector3.UP * 1.0, -_ahead())
		_at(1.55, func() -> void:
			_relax(0.85)
			fire.sound("servo", 3.0))
		_at(0.0, func() -> void: _open(2.2, 1.35))
	else:
		_length = 1.25
		_to("pitch", 7.0, 0.16, "out")
		_to("y", -0.50, 0.24, "out")
		_to("z", 0.0, 0.24, "out")
		_to("yaw", 0.0, 0.26, "out")
		_kick("roll", _rng.randf_range(-40.0, 40.0))
		fire.sound("stomp", -5.0)
		_pull_out(0.5)
		_at(0.6, func() -> void: _relax(0.6))
	for k: String in Actor.LEGS:
		if k != gone and (float(_foot[k].dur) > 0.0 or _flat(_foot[k].at).distance_to(_flat(_home(k, under))) > 0.9 or (_foot[k].at as Vector3).y > 1.5 or k in ["L", "R"] and (_foot[k].at as Vector3).y > 0.4):
			_step(k, _home(k, under), Actor.home_yaw(k) + _root.rotation.y, 0.28, 0.0, 0.0, _stepped.bind(k), "in")


## 前脚が壊れた。装甲が飛び、支えを失った前の角から膝をつく。砲口が床を向き、背中の放熱板が上がる
func _kneel(k: String, under: Transform3D) -> void:
	var way := Actor.foot_side(k)
	var both := _limping() == 2
	_length = 3.9
	_foot[k].dur = 0.0
	fire.sound("tear")
	fire.sound("blast", -5.0, 1.35)
	fire.sound("charge", -4.0, 0.5)
	_at(0.10, func() -> void: fire.sound("vent", -3.0, 1.2))      # 油圧が抜ける
	jolts.append([_flat(_player), 1.5])
	halt = 0.15
	_to("roll", 5.0 * way, 0.10, "out")                  # 撃ち抜かれた脚が跳ね、
	_to("pitch", 5.0, 0.10, "out")
	_to("z", 0.0, 0.3)
	_to("yaw", 0.0, 0.2)
	_step(k, _home(k, under) + under.basis * Vector3(0.0, 0.0, 0.30).rotated(Vector3.UP, Actor.home_yaw(k)), Actor.home_yaw(k) + _root.rotation.y + 0.25 * way, 0.46, 0.18, 0.0, Callable(), "in")
	_at(0.12, func() -> void:                             # その角から落ちる
		_to("pitch", -17.0, 0.36, "in")
		_to("roll", (-15.0 if not both else -7.0) * way, 0.36, "in")
		_to("yaw", 8.0 * way, 0.40, "in")
		_to("y", -0.80, 0.36, "in")
		for s: String in ["L", "R"]:
			if not drones.away(s):
				_to(s + ".el", -4.0 if s.to_upper() == k else 26.0, 0.42, "in")
			_to(s + ".shield", 34.0, 0.4, "in"))
	_at(0.48, func() -> void:
		var at := _flat(ground() * Vector3(2.0 * way, 0.0, 2.6))
		_kick("pitch", 40.0)
		_kick("roll", 36.0 * way)
		_kick("y", 1.6)
		fire.dust.thud(at, 1.7)
		fire.sound("stomp", 2.0, 0.8)
		fire.sparks(_actor.part("Knee_" + k).origin, _ahead(), 16)
		jolts.append([at, 1.0]))
	for i in 4:                                           # 立とうとして、力が抜ける
		_at(1.0 + 0.42 * i, func() -> void:
			fire.sparks(_actor.part("Knee_" + k).origin, Vector3.UP * 0.6 + _ahead() * 0.5, 6))
	_at(1.55, func() -> void:
		_to("pitch", -7.0, 0.38)
		_to("roll", (-9.0 if not both else -4.0) * way, 0.38)
		_to("y", -0.46, 0.38)
		fire.sound("servo", 3.0, 0.6)
		_at_late(0.40, func() -> void:
			_to("pitch", -17.0, 0.22, "in")
			_to("roll", (-15.0 if not both else -7.0) * way, 0.22, "in")
			_to("y", -0.80, 0.22, "in"))
		_at_late(0.62, func() -> void:
			_kick("pitch", 22.0)
			fire.dust.thud(_flat(ground() * Vector3(2.0 * way, 0.0, 2.6)), 0.9)
			fire.sound("stomp", -6.0)))
	_at(0.40, func() -> void: _open(2.9, 1.4))
	_at(2.95, func() -> void:
		_relax(0.85)
		fire.sound("servo", 3.0))


## 外れた装甲を飛ばす。すねの板は外へ、膝の板は上へ、足首の板はその場へ落ちる
func _shed(k: String) -> void:
	_throw(_actor.lose_leg(k), k, 1.45)
	wound.tear(k)


## 前脚が削られた。段が上がると、ヒビが走って膝の板が飛ぶ(残りわずかの時)
func wear(k: String, left: float) -> void:
	if not _leg[k] or left <= 0.0 or not wound.wear(k, left):
		return
	jolts.append([_flat(_foot[k].at), 0.35])
	if int(wound.worn[k]) == 2:
		_throw({"Cap_" + k: _actor.part("Cap_" + k)}, k, 1.0)


func _throw(plates: Dictionary, k: String, hard: float) -> void:
	var out := (ground().basis * Vector3(0, 0, 1).rotated(Vector3.UP, Actor.home_yaw(k))).normalized() if k != "" else Vector3.ZERO
	for key: String in plates:
		var push: float = {"G": 4.2, "C": 2.6, "T": 3.4, "S": 3.6}[key[0]]
		var up: float = {"G": 5.5, "C": 8.0, "T": 3.0, "S": 6.5}[key[0]]
		if k == "":                           # 撃破の時は、付いていた側の真横へ
			out = ground().basis.x * Actor.foot_side(key.right(1))
		var box: AABB = _actor.look.box_of(key)
		var middle := box.get_center()
		_plates.append({"key": key, "basis": (plates[key] as Transform3D).basis, "middle": middle, "at": plates[key] * middle,
			"fly": out * push * hard + Vector3(_rng.randfn(), 0.0, _rng.randfn()) * 0.8 + Vector3.UP * up * sqrt(hard),
			"axis": Vector3(_rng.randfn(), 0.4, _rng.randfn()).normalized(), "spin": _rng.randf_range(4.0, 8.0), "left": 6.0, "half": box.size * 0.5, "flat": 0.0})


## 今の傾きで、真ん中から床までの高さ
func _plate_low(q: Dictionary) -> float:
	var up := (q.basis as Basis).transposed() * Vector3.UP
	return (up.abs() * (q.half as Vector3)).dot(Vector3.ONE) * 0.94


func _advance_plates(dt: float) -> void:
	for q: Dictionary in _plates.duplicate():
		q.left = float(q.left) - dt
		if float(q.left) <= 0.0:
			_actor.hide_plate(q.key)
			_plates.erase(q)
			continue
		if float(q.spin) > 0.0:
			q.fly = (q.fly as Vector3) + Vector3.DOWN * 16.0 * dt
			q.at = (q.at as Vector3) + (q.fly as Vector3) * dt
			q.basis = Basis(q.axis, float(q.spin) * dt) * (q.basis as Basis)
			if (q.at as Vector3).y < _plate_low(q) and (q.fly as Vector3).y < 0.0:
				q.at.y = _plate_low(q)
				fire.dust.dust(_flat(q.at), 0.8, Vector3.ZERO)
				fire.sound("clatter", 0.0 if (q.fly as Vector3).y < -3.0 else -7.0, 0.89)
				if (q.fly as Vector3).y < -3.0:      # 一度だけ弾む
					q.fly = Vector3(q.fly.x * 0.4, -float(q.fly.y) * 0.22, q.fly.z * 0.4)
					q.spin = float(q.spin) * 0.4
				else:                                 # 一番近い面を下にして寝る
					q.spin = 0.0
					q.lie = q.basis
					var up := (q.basis as Basis).transposed() * Vector3.UP
					var most := (q.half as Vector3).min_axis_index()      # 薄い向きを上下に
					var face := Vector3.ZERO
					face[most] = signf(up[most])
					var from: Vector3 = (q.basis as Basis) * face
					q.goal = Basis(Quaternion(from, Vector3.UP)) * (q.basis as Basis) if from.dot(Vector3.UP) < 0.9999 else q.basis
		elif float(q.flat) < 1.0:
			q.flat = minf(1.0, float(q.flat) + dt / 0.22)
			q.basis = (q.lie as Basis).orthonormalized().slerp((q.goal as Basis).orthonormalized(), float(q.flat) * float(q.flat))
			q.at.y = _plate_low(q)
		var sink := maxf(0.0, 0.5 - float(q.left)) * 1.6      # 最後は床へ沈んで消える
		_actor.torn[q.key] = Transform3D(q.basis, (q.at as Vector3) - (q.basis as Basis) * (q.middle as Vector3) + Vector3.DOWN * sink)
	# 壊れた脚からは、ときどき火花と薄い煙
	_spark_due -= dt
	if _limping() > 0 and _spark_due <= 0.0 and phase != "fall":
		_spark_due = _rng.randf_range(0.5, 1.3)
		for k: String in ["L", "R"]:
			if not _leg[k]:
				fire.soot.wisp(_actor.part("Knee_" + k).origin, Vector3.UP * 2.0, 0.42, 2)


## 撃破。斬られて仰け反り、体のあちこちが順に弾け、最後に胴の芯が爆ぜて、4本の脚が開いたまま床まで落ちる。
## 砲は、自機から遠い方が床へ倒れ、近い方は空を指したまま止まる(自機の上へは倒さない)
const BLASTS := [[0.26, "Hip_", Vector3(0.0, 0.2, 0.9)], [0.50, "Boom_", Vector3(0.0, 0.3, 0.9)], [0.72, "Mount_", Vector3(0.0, 0.0, 0.6)], [0.90, "Vent_", Vector3(0.0, 0.1, 0.4)]]
const CORE_AT := 1.14
const FALLEN := 1.76
func fall() -> void:
	interrupt(_spade.l, _spade.r, _leg.L, _leg.R)
	phase = "fall"
	clip = "撃破"
	_events = []
	_next_event = 0
	clip_time = 0.0
	_tween.clear()
	halt = 0.24                               # とどめの一太刀。普通の手応えより長く、全体を止める
	var near := "L" if (ground().affine_inverse() * _player).x > 0.0 else "R"
	var far := "R" if near == "L" else "L"
	var way := Actor.foot_side(far)
	_lights = 2.2
	_lights_to = 0.35
	drones.drop_all()
	fire.clear()
	_to("pitch", 10.0, 0.22, "out")
	_to("y", 0.10, 0.22, "out")
	_to("yaw", 0.0, 0.5)
	_to(near + ".el", 46.0, 0.9, "back")
	_to(far + ".el", 30.0, 0.7, "back")
	fire.sound("tear", -3.0, 0.78)
	jolts.append([_flat(_player), 0.8])
	for i in BLASTS.size():
		var one: Array = BLASTS[i]
		_at(one[0], _pop.bind(i, String(one[1]) + ("L" + far if one[1] == "Vent_" else (far if i % 2 == 0 else near)), one[2]))
	_at(0.55, func() -> void:                 # 膝が笑って、一度踏みこたえる
		_to("pitch", 3.0, 0.42)
		_to("y", -0.35, 0.42)
		_to("roll", -5.0 * way, 0.45))
	_at(CORE_AT, _core_out.bind(far, near))
	_at(CORE_AT + 0.10, func() -> void:       # 4本の脚が、支えを失って外へ開く
		_gait = false
		_to("y", SUNK, FALLEN - CORE_AT - 0.10, "in")
		_to("pitch", -6.0, 0.52, "in")
		_to("roll", 7.0 * way, 0.52, "in")
		_actor.hang = 22.0
		for k: String in ["L", "R"]:
			_step(k, _within_leg(k, _home(k, ground()) + ground().basis * Vector3(1.15 * Actor.foot_side(k), 0.0, 0.35), SUNK, -6.0, 7.0 * way), Actor.home_yaw(k) + _root.rotation.y + 0.30 * Actor.foot_side(k), 0.52, 0.0, 0.0, Callable(), "in")
		for k: String in ["l", "r"]:
			var out := _flat(_foot[k].at) - _flat(ground().origin)
			_step(k, (_foot[k].at as Vector3) * Vector3(1, 0, 1) + Vector3.UP * _home(k, ground()).y + out.normalized() * 0.7, float(_foot[k].yaw), 0.52, 0.0, 0.0, Callable(), "in")
		for s: String in ["L", "R"]:
			_to(s + ".rec", 0.55, 0.40, "in"))
	_at(FALLEN, func() -> void:               # 胴が床を打つ
		fire.sound("crash", 1.0, 0.80)
		fire.sound("stomp", 2.0, 0.7)
		fire.sound("vent", -1.0, 0.82)
		fire.dust.collapse(ground() * Vector3(0, 0, MIDDLE), Vector2(3.0, 3.6))
		for spot: Vector3 in [Vector3(2.4, 0, 2.6), Vector3(-2.4, 0, 2.6), Vector3(2.8, 0, -2.4), Vector3(-2.8, 0, -2.4)]:
			fire.dust.thud(ground() * spot, 1.6)
		_kick("y", 1.6)
		_kick("roll", 26.0 * way)
		_kick("pitch", 16.0)
		jolts.append([_flat(_player), 1.5])
		_to(near + ".vent", 55.0, 0.10, "out")      # 抜けた圧で、残った砲の放熱板が開く
		_to(near + ".collar", 30.0, 0.16, "out")
		_to(near + ".el", 34.0, 0.7, "back")
		_to("sight", 24.0 * way, 0.5, "out")
		_lights = 0.0)
	_at(FALLEN + 0.55, func() -> void: _lights = 1.4)       # 一度だけまたたいて、消える
	_at(FALLEN + 0.72, func() -> void: _lights = 0.0)
	_at(FALLEN + 0.22, func() -> void: _to(far + ".el", DROPPED, 0.62, "in"))
	_at(FALLEN + 0.84, func() -> void:        # 遅れて、砲身が床へ倒れる
		_kick("roll", 14.0 * way)
		_kick("pitch", -10.0)
		var tip := ground() * _actor.bore(far) * Vector3(0, 0, Actor.MUZZLE - 0.7)
		fire.dust.thud(_flat(tip), 1.3)
		fire.sound("crash", -5.0, 1.2)
		fire.sound("clatter")
		jolts.append([_flat(_player), 0.7]))
	for i in 30:                              # 爆ぜた胴の芯から、黒い煙が立ち続ける
		_at(CORE_AT + 0.12 + 0.14 * i, func() -> void:
			fire.soot.plume(ground() * _actor.body_frame() * (Actor.TURRET + Vector3(1.0 * way, 1.7, 0.1)), Vector3(0.12, 1.0, -0.1).normalized(), 2.6 if i < 18 else 1.6))
	for i in 4:                               # 倒れた後も、ときどき火花が漏れる
		_at(FALLEN + 0.5 + 0.55 * i, func() -> void:
			fire.sparks(_actor.part(["Hip_", "Boom_", "Mount_", "Hip_"][i] + (far if i % 2 == 0 else near)).origin, Vector3.UP * 0.8 + _ahead() * 0.5, 8))
	_length = 99.0


const SUNK := -1.26                         # 胴の底が床に着く深さ
const DROPPED := -30.0                      # 倒れた砲の角。砲口が床に着く


## 順に弾ける1つ。閃光、火花、黒煙で、体が反対へ振れる
func _pop(i: int, key: String, off: Vector3) -> void:
	var at: Vector3 = _actor.part(key) * off
	var out := _flat(at - _root.global_position).normalized()
	fire.burst(at, out + Vector3.UP * 0.3, 1.15)
	fire.sparks(at, out * 1.3, 14)
	fire.soot.wisp(at, out * 1.8 + Vector3.UP * 1.6, 0.6, 6, 0.10)
	wound.shards(at, out, 9)
	fire.sound("blast", -3.0 + i, 1.25 - 0.08 * i)
	_actor.look.burn([key], 0.3)
	_lights = 2.0 if i % 2 == 0 else 0.1
	var push := signf((ground().affine_inverse() * at).x)
	_kick("roll", -46.0 * push)
	_kick("y", 1.3)
	_kick("pitch", -20.0 if i % 2 == 0 else 24.0)
	jolts.append([_flat(_player), 0.45])


## 胴の芯が爆ぜる。大きな閃光で一度止まり、防盾と膝の板、砲の外板が飛び、全身が焦げて灯が消える
func _core_out(far: String, near: String) -> void:
	var at := ground() * _actor.body_frame() * (Actor.TURRET + Vector3(0.0, 0.7, 0.2))
	halt = 0.18
	fire.burst(at, Vector3.UP * 0.4, 3.0)
	fire.sparks(at, Vector3.UP * 1.8, 30)
	for i in 8:
		var a := TAU * i / 8.0
		var out := Vector3(sin(a), 0.0, cos(a))
		fire.soot.wisp(at + out * 1.2, out * 6.0 + Vector3.UP * 0.6, 1.0, 4, 0.10)
		fire.dust.dust(_flat(at) + out * 3.0, 1.4, out * 2.2)
	wound.shards(at, Vector3.UP * 0.8, 26)
	fire.sound("core", 2.0)
	fire.sound("blast", 3.0, 0.62)
	fire.sound("tear", 0.0, 0.7)
	jolts.append([_flat(_player), 1.5])
	drones.shed("L")
	drones.shed("R")
	var plates := {}
	for s: String in [far, near]:
		for key: String in ["Shield_" + s, "Cap_" + s]:
			if not _actor.torn.has(key) and (_actor.joints[key] as Node3D).visible:
				plates[key] = _actor.part(key)
	_throw(plates, "", 1.5)
	_actor.look.burn(_actor.look.keys(), 0.34)
	_lights = 3.0
	_lights_to = 0.0
	_kick("y", 2.6)
	_kick("pitch", 30.0)


func fall_time() -> float:
	return 4.9


## 自機が倒れた後。今の技を終えたら、砲を下ろして見下ろす
func stand_down() -> void:
	_over = true
	for s: String in ["L", "R"]:
		drones.recall(s)
	if phase == "idle":
		_halt()


func stop() -> void:
	phase = "stopped"
	fire.clear()
	fire.se.clear()


func advance(dt: float, player: Vector3, stunned: bool) -> void:
	if dt <= 0.0 or phase in ["stopped"]:
		return
	if phase == "wait":
		_pose()
		return
	_clock += dt
	if _player_last.is_finite():
		var run := _flat(player - _player_last) / dt
		_run = _run.lerp(run.limit_length(5.0), 1.0 - exp(-dt * 9.0 * Tuning.aim))
		var was := _flat(_player_last - _root.global_position)
		if was.length() > 1.0 and _slide.is_empty() and _ram.is_empty():
			_orbit += rad_to_deg(was.signed_angle_to(_flat(player - _root.global_position), Vector3.UP))
		_orbit *= exp(-dt / 8.0)
	_player_last = player
	_player = player
	_hug = _hug + dt if _gap(player) < 1.3 else maxf(0.0, _hug - dt * 2.0)
	_astern = _astern + dt if absf(_bearing(player)) > 62.0 else maxf(0.0, _astern - dt * 3.0)
	drones.furious = furious
	chase.tick(dt)
	if phase == "attack" and not id in [4, 11, 12, 17] and _bullets.is_empty() and _ram.is_empty() and _sweep.is_empty() and _slide.is_empty() and not _swinging() and chase.spent(_strikes, clip_time):
		_cut()
	var pace := Tuning.tempo * (Tuning.fury_tempo if furious else 1.0) if phase == "attack" else 1.0
	if phase == "attack" and Tuning.foresee > 0.0 and _landed_all():
		pace *= 1.0 + 0.4 * Tuning.foresee * _circled()      # 回り続ける相手には、撃った後の構え直しを急ぐ。当たる前の構えの長さは変えない
	slack = maxf(0.0, slack - dt)
	_cling = _cling + dt if _gap(player) < 3.0 and absf(_bearing(player)) > 62.0 else maxf(0.0, _cling - dt * 0.7)
	_sprung = maxf(0.0, _sprung - dt)
	_down_for = maxf(0.0, _down_for - dt)
	_since_far = _since_far + dt if _gap(player) < 2.6 else maxf(0.0, _since_far - dt * 2.0)
	match phase:
		"idle":
			_think(dt, stunned)
		"attack", "entry", "hurt", "fall":
			if not (stunned and phase == "attack"):
				_play(dt * pace)
	_steer(dt)
	_advance_values(dt * pace)
	_advance_springs(dt)
	_advance_gait(dt)
	_advance_feet(dt * pace)
	_advance_sweep(dt * pace)
	_advance_slide(dt * pace)
	_advance_bloom(dt)
	_advance_plates(dt)
	if phase != "fall":
		_advance_bullets(dt, player)
		_advance_ram(dt * pace, player)
	_pose()
	if phase != "fall" or true:
		drones.advance(dt, player, _run)
	_pose_drones()
	_sweep_contact(player)
	fire.advance(dt, player)
	_look_around(dt)
	_foresee()
	var moving_legs := _swinging()
	var pumping := moving_legs or not _tween.is_empty() or not _sweep.is_empty()
	var scraping := _slide.has("skid") or not _sweep.is_empty() or (_limping() > 0 and _gait and moving_legs)
	fire.se.tick(dt, _root.global_position.distance_to(player), _root.rotation.y + deg_to_rad(float(_val.yaw)),
		_val, pumping, scraping, drones.count_out(), furious, phase != "fall")


## 技の列を進める。撃つ直前の止めだけ、毎回少し長さが変わる
func _play(dt: float) -> void:
	if _delay > 0.0:
		_delay -= dt
		return
	if _hold > 0.0:
		_hold -= dt
		return
	if _hold_at > 0.0 and clip_time >= _hold_at and phase == "attack":
		_hold_at = -1.0
		_hold = Tuning.feint * _rng.randf() if _rng.randf() < 0.6 else 0.0
	clip_time += dt
	while _next_event < _events.size() and clip_time >= float(_events[_next_event][0]):
		_next_event += 1
		(_events[_next_event - 1][1] as Callable).call()
	if clip_time >= _length and phase != "fall":
		if phase == "attack":
			_finish()
		else:
			_rest(0.35 if phase == "entry" else 0.25)


func _think(dt: float, stunned: bool) -> void:
	if stunned or _over:
		_halt()
		return
	_wait -= dt
	_stand += dt
	var gap := _gap(_player)
	var turn := _bearing(_player)
	if chase.on and _pursue(dt, gap, turn):
		return
	var want := 0.0
	# 砲の間合い(5〜9m)を保つ。詰められたら、砲を向けたまま後ずさる
	if gap > 12.0:
		want = 2.1
	elif gap > 9.0:
		want = WALK
	elif gap < (6.0 if drones.working() else 4.0) and absf(turn) < 60.0:
		want = -WALK * (1.1 if drones.working() else 0.8)
	if absf(turn) > 55.0:
		want *= 0.35
	_velocity = _velocity.move_toward(_ahead() * want, dt * 1.6)
	# 鋤を1本失うごとに、向き直りも遅くなる
	# 同じ向きに回り続ける相手には、先回りして向く。切り返されると、置いて行かれる
	var led := _circled()
	var rate := deg_to_rad(TURN * Tuning.turn * (1.15 if furious else 1.0) * (1.0 - 0.2 * _lost()) * (1.0 + 0.9 * led))
	turn += 14.0 * led * signf(_orbit)
	if _lame("L" if turn > 0.0 else "R"):
		rate *= lerpf(0.65, 1.0, led)      # 壊れた側へは、踏み替えが遅れる。回り続ける相手には、残った3本で踏ん張って追う
	var spin := clampf(deg_to_rad(turn) * 1.6, -rate, rate) if absf(turn) > 5.0 else 0.0
	if drones.guarding():                 # 背中は子機に任せ、本体は向き直らない
		spin = 0.0
	_spin = move_toward(_spin, spin, dt * 1.6 * Tuning.turn)
	_gait = true
	var stuck := _sprung <= 0.0 and _since_far > PATIENCE and _gap(_player) < 3.0 and absf(_bearing(_player)) < 80.0      # 後ろは死角。回り込んだ相手からは、すぐには離れられない
	if _wait > 0.0 and not stuck:
		return
	if _swinging() and _stand < 6.0 and not stuck:
		return
	if _forced != 0:
		var n := _forced
		_forced = 0
		_begin(n, _forced_side)
		return
	if not automatic:
		return
	if not furious and health <= Tuning.fury:
		# 子機が戻ってから、両方の砲を開く
		_fury_due = true
		if not drones.busy():
			_fury_due = false
			furious = true
			_lights_to = 1.25
			_begin(12)
			return
	# 子機が撃っている間、本体は砲も脚も止めて操るのに専念する。後半は、子機の合間に短い技を重ねる
	if drones.working():
		if not furious or drones.pressing():
			if stuck:
				_begin(14 if absf(_bearing(_player)) < 38.0 and _rng.randf() < 0.6 else 15)      # 子機に攻めさせている間に、間を空け直す
				return
			_wait = 0.15
			return
	if not _choose():
		_wait = 0.25


## 戦場から: 盾が割れた。stun 秒、相手は動けない
func crack(stun: float) -> void:
	if _over or not automatic:
		return
	chase.crack(stun, Tuning.mercy)
	_lights_to = 1.9
	fire.sound("charge", -3.0, 1.3)


## 当たりの済んだ技の構え直しを切り上げる。刺さった鋤を抜き、足を戻してから追撃へ
func _cut() -> void:
	_recent.push_front(id)
	if _recent.size() > 3:
		_recent.pop_back()
	_pull_out(0.30)
	_rest(0.0)


## 追撃: 相手へ向き直って詰め、近ければ体当たり、背中なら振り向き体当たり、遠ければ伏せ撃ち
func _pursue(dt: float, gap: float, turn: float) -> bool:
	var off := absf(turn)
	var side := "L" if turn >= 0.0 else "R"
	var gun := side if not drones.away(side) else ("R" if side == "L" else "L")
	var armed := not drones.away(gun) and _limping() < 2
	var n := 0
	var lead := 1.42
	if off > 80.0 and gap < 3.4 and _limping() < 2:
		n = 16
		lead = 1.50
		gun = side
	elif _limping() < 2 and gap < 5.4 and off < 40.0 or not armed and off < 40.0 and _limping() < 2:
		n = 14
		lead = 1.18
	elif armed and off < 45.0:
		n = 1
	elif off < 60.0:
		n = 8
		lead = 1.3
	lead /= Tuning.tempo * (Tuning.fury_tempo if furious else 1.0)
	if chase.missed(lead) or gap > 20.0:
		chase.drop()
		_lights_to = 1.25 if furious else 1.0
		return false
	_velocity = _velocity.move_toward(_ahead() * (2.1 if gap > 3.0 and off < 55.0 else 0.0), dt * 3.0)
	var rate := deg_to_rad(46.0) * (1.0 - 0.2 * _lost())
	_spin = move_toward(_spin, clampf(deg_to_rad(turn) * 2.0, -rate, rate) if off > 4.0 else 0.0, dt * 3.0)
	_gait = true
	if n > 0 and chase.ready(lead) and not _swinging():
		chase.go()
		fire.sound("pursue")
		_begin(n, gun if n == 1 else side)
	return true


## 狙いと向き。歩みで回す分と、足を置いたまま胴をひねる分
func _steer(dt: float) -> void:
	if phase == "idle" or phase == "attack":
		var spin := _spin
		if phase == "attack":
			spin = 0.0
			if _track.has("face"):
				if clip_time < float(_track.face[1]):
					var goal := _ahead_of(float(_track.get("lead", 0.0)) + _until_hit() * Tuning.foresee * _circled())
					# 撃つ砲は胴の中心から2m横にあるので、その分だけ機体を斜めに向ける
					var skew := asin(clampf(Actor.MOUNT.x * float(_track.get("skew", 0.0)) / maxf(3.0, _flat(goal - _root.global_position).length()), -0.6, 0.6))
					var gap := deg_to_rad(_bearing(goal)) - skew
					var most := deg_to_rad(float(_track.face[0]) * Tuning.turn) * (0.6 if _lame("L" if gap > 0.0 else "R") else 1.0)
					spin = clampf(gap * 5.0, -most, most)
				else:
					_track.erase("face")
			_spin = spin
			_velocity = Vector3.ZERO
		_root.rotation.y = wrapf(_root.rotation.y + spin * dt, -PI, PI)
		_root.global_position += _velocity * dt
	if _track.has("gun") and _hold <= 0.0:
		if clip_time <= float(_track.until):
			_mark = _ahead_of(float(_track.get("lead", 0.0)))
			_lay(dt)
		elif clip_time <= float(_track.get("steady", -1.0)):
			_lay(dt)                             # 狙う所はもう決めた。沈む体の分だけ、砲を合わせ続ける


## 今の技の当たりが、もう全部済んだか
func _landed_all() -> bool:
	return not _strikes.is_empty() and _strikes.all(func(s: Dictionary) -> bool: return clip_time > float(s.until))


## 今の技の、最初の当たりまでの秒
func _until_hit() -> float:
	return maxf(0.0, float(_strikes[0].t) - clip_time) if not _strikes.is_empty() else 0.0


## 相手が、この秒の後に居る所。同じ向きに回り続ける相手は、まっすぐでなく、機体のまわりの弧に沿って先へ行くと読む
func _ahead_of(time: float) -> Vector3:
	var led := _circled()
	if led <= 0.0:
		return _player + _run * time
	var arm := _flat(_player - _root.global_position)
	var round_speed := arm.cross(_run).y / maxf(2.0, arm.length_squared())
	var bend := arm.rotated(Vector3.UP, clampf(round_speed * (time + 0.16 * led), -0.9, 0.9))
	return (_player + _run * time).lerp(_player - arm + bend, led)


## 砲を相手へ合わせる。胴のひねりは12度まで。それより横にいる相手には向かない
func _lay(dt: float) -> void:
	var aim := _mark
	aim.y = _player.y + float(_track.low)
	var guns: Array = _track.gun
	var g := ground()
	if guns.size() == 1 and _lame(guns[0]):
		aim -= g.basis.x * VEER * (1.0 - 0.8 * _circled()) * Actor.foot_side(guns[0])      # 同じ向きに回り続ける相手には、それを見込んで撃つ
	var off := g.affine_inverse() * _flat(aim)
	var most: float = BEND if float(_val.pitch) < -15.0 else float(_track.get("twist", TWIST))
	var yaw := rad_to_deg(atan2(off.x, off.z))
	if guns.size() == 1:
		# 胴の傾きも入った、今の砲口の向きから、足りない分だけ回す
		var one := g * _actor.bore(guns[0])
		yaw = float(_val.yaw) + rad_to_deg(_flat(one.basis.z).signed_angle_to(_flat(aim - one.origin), Vector3.UP))
	if float(_val.pitch) >= -15.0 and guns.size() == 1:      # 回り続ける相手には、胴をもっとひねって追う
		most = lerpf(most, maxf(most, 30.0), Tuning.foresee * _circled())
	yaw = clampf(yaw, -most, most)
	_tween.erase("yaw")
	_val.yaw = lerpf(_val.yaw, yaw, 1.0 - exp(-dt * float(_track.get("quick", 9.0)) * Tuning.aim))
	for s: String in guns:
		var bore := g * _actor.bore(s)
		var flat := maxf(0.5, _flat(aim - bore.origin).length())
		# 近い相手には砲口が下がり切らず、頭の上を越える
		var want := rad_to_deg(atan2(aim.y - bore.origin.y, flat)) - float(_val.pitch) - float(_spring.pitch[0])
		_tween.erase(s + ".el")
		_val[s + ".el"] = lerpf(_val[s + ".el"], clampf(want, -8.0, 60.0), 1.0 - exp(-dt * float(_track.get("quick", 10.0)) * Tuning.aim))


func _pose() -> void:
	var breathe := sin(_clock * 1.7) if phase != "fall" and phase != "wait" else 0.0
	_actor.hull.x = _val.x
	_actor.hull.y = float(_val.y) + float(_spring.y[0]) + 0.022 * breathe
	_actor.hull.z = float(_val.z) + float(_spring.z[0])
	var jerk := _jerk("")
	var turned := jerk * (Actor.foot_side(_blast.side) if jerk > 0.0 else 0.0)
	var tilt: float = _blast.get("tilt", 1.0)
	_actor.hull.yaw = float(_val.yaw) + 9.0 * turned * (1.0 + 0.45 * (tilt - 1.0))
	_actor.hull.pitch = float(_val.pitch) + float(_spring.pitch[0]) + 0.25 * breathe
	_actor.hull.roll = float(_val.roll) + float(_spring.roll[0]) + 4.0 * turned * tilt
	_actor.hull.sight = _val.sight
	for s: String in ["L", "R"]:
		for key: String in ["el", "rec", "vent", "collar", "shield"]:
			_actor.guns[s][key] = _val[s + "." + key]
		_actor.guns[s].el = minf(float(_val[s + ".el"]) + 30.0 * _jerk(s), maxf(58.0, float(_val[s + ".el"])))
	for k: String in _foot:
		_actor.feet[k].at = _foot[k].at
		_actor.feet[k].yaw = _foot[k].yaw
		_actor.feet[k].tip = _foot[k].tip
	_actor.pose(ground())
	for k: String in ["L", "R"]:              # 壊れた脚は踏ん張れない。伸び切ったら、床を引きずられて付いて来る
		if not _leg[k] and float(_foot[k].dur) <= 0.0 and phase != "fall":
			var tip := _actor.part("Foot_" + k).origin
			if tip.distance_to(_foot[k].at) > 0.03:
				_foot[k].at = Vector3(tip.x, (_foot[k].at as Vector3).y, tip.z)
				_actor.feet[k].at = _foot[k].at
	dirty = true


## 子機は花びらの位置から動くので、体の姿勢が決まった後に置き直す
func _pose_drones() -> void:
	for n: int in _actor.loose:
		(_actor.joints["Funnel%d" % n] as Node3D).global_transform = _actor.loose[n]


## 測距儀は相手を追い、灯りは落ち着いた明るさへ戻る
func _look_around(dt: float) -> void:
	var goal := 0.0
	if phase in ["idle", "attack"]:
		goal = clampf(_bearing(_player) - float(_val.yaw), -75.0, 75.0)
	elif phase == "fall":
		goal = 18.0
	_val.sight = move_toward(_val.sight, lerpf(_val.sight, goal, 1.0 - exp(-dt * 7.0)), 150.0 * dt)
	_lights = move_toward(_lights, _lights_to, dt * (0.9 if phase == "fall" else 2.4))
	var flick := 0.4 if phase in ["fall", "hurt"] and fmod(_clock * 13.0, 1.0) < 0.35 else 1.0
	if absf(_shown - _lights * flick) > 0.001:
		_shine(_lights * flick)


var _shown := -1.0


func _shine(level: float) -> void:
	_shown = level
	if _actor.eye != null:
		_actor.eye.set_shader_parameter("power", level)
	for key: String in ["Turret", "Slide_L", "Slide_R"]:
		_actor.look.lamp(key, level)


## これから来る当たりを、残りの秒の順にそろえる
func _foresee() -> void:
	alerts.clear()
	if phase == "attack":
		var pace := Tuning.tempo * (Tuning.fury_tempo if furious else 1.0)
		for s in _strikes:
			if clip_time < float(s.until):
				var kind: String = s.kind
				var at: Vector3 = ground() * (s.spot as Vector3) if s.has("spot") else _spot
				if s.has("floor"):
					at = _floor_at(s.floor)
				elif kind in ["shell", "light"] and s.has("side") and (ground().basis * _actor.bore(s.side).basis).z.y < STEEP:
					kind = "blast"                 # 足元を狙っている
					at = _floor_at(s.side)
				alerts.append({"kind": kind, "eta": (float(s.t) - clip_time) / pace, "end": (float(s.until) - clip_time) / pace, "key": "%s/%d/%d" % [clip, _seq, s.n], "at": at, "way": ground().basis.x * float(s.get("way", 0.0)), "side": s.get("side", "")})
	for s in fire.falling():
		var rest := float(s.time) - float(s.age)
		if rest < 0.95:
			alerts.append({"kind": "lob", "eta": rest, "end": rest + 0.13, "key": "曲射/%d" % hash(s.goal), "at": s.goal, "way": Vector3.ZERO})
	alerts.append_array(drones.alerts)
	alerts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.eta < b.eta)


## 描くコマごとの、弾と影と噴射
func draw(dt: float) -> void:
	fire.start_draw(dt)
	drones.draw()
	wound.draw(dt, phase != "fall" or clip_time < CORE_AT)
	fire.commit()
	if phase == "fall" and clip_time > FALLEN + 0.2:
		_smoke_due -= dt
		if _smoke_due <= 0.0 and clip_time < FALLEN + 1.6:
			_smoke_due = 0.16
			fire.dust.dust(ground() * Vector3(_rng.randf_range(-2.6, 2.6), 0, _rng.randf_range(-3, 3)), 0.5, Vector3.ZERO)
