extends RefCounted
## クアッド・アウトリガーの頭と体。共通の戦闘の物理コマからだけ進める。
## 姿は2つ。「車輪」は速く、脇を駆け抜けて遠くへ止まる。「杭」は足を開いて床へ杭を打ち、動けない代わりに大きく撃つ。
## 技は「何秒に何をするか」の列で書き、姿勢は今の形から次の形へなめらかにつなぐ。だから、どこで止められても形が飛ばない。
## 床に範囲は描かない。合図は、車輪の空転、体の沈み、杭、砲の動き、灯り、音だけ。
const Actor = preload("res://quadtwin_gate/quadtwin_actor.gd")
const Fire = preload("res://quadtwin_gate/quadtwin_fire.gd")
const Tuning = preload("res://quadtwin_gate/quadtwin_tuning.gd")
const Wreck = preload("res://quadtwin_gate/quadtwin_wreck.gd")
const REV := 1
const SQUAT := 0.20                # 畳む前の沈み
const TUCK := 0.44                 # 畳みながら跳ぶ秒
const SPREAD := 0.46               # 開きながら跳ぶ秒
const SWING_TIME := 0.40           # 1歩の秒
const WALK := 0.95
const TURN := 24.0                 # 立って向きを変える速さ(度/秒)
const RUSH := 14.0                 # 突撃の速さ
const LANE := 1.9                  # 狙う車輪の、機体の中心からの横の位置
const WIDE := 2.96                 # 車輪の外の面
const LONG := 2.30
const REACH := 3.95                # 独楽回りの届く半径
const CALL := {1: "_m_charge", 2: "_m_return", 3: "_m_spin", 4: "_m_reverse", 5: "_m_strafe", 6: "_m_shot", 7: "_m_double", 8: "_m_stomp", 9: "_m_rockets", 10: "_m_leap", 11: "_m_recoil"}

## 番号 -> 名前
const Chase = preload("res://scripts/sera_shield_chase.gd")
const NAMES := {1: "轢き突撃", 2: "折り返し突撃", 3: "独楽回り", 4: "後進轢き", 5: "追い掃射", 6: "杭撃ち", 7: "二連杭撃ち", 8: "杭踏み", 9: "六連ロケット", 10: "跳び杭", 11: "反動跳び"}
const COUNT := 11
const WHEEL_MOVES := [1, 2, 3, 4, 5, 11]
const PEEL := [3, 4, 10, 11]         # 貼り付いた相手をはがす技
const RUN_OVER := ["轢き突撃", "折り返し突撃", "後進轢き"]

var id := 0
var attack_serial := 0
var phase := "stopped"           # stopped / wait / entry / idle / attack / hurt / fall
var mode := "stand"              # stand / wheel / tuck(畳む途中) / spread(開く途中)
var clip_time := 0.0
var clip := "待機"
var dirty := true
var health := 1.0
var furious := false
var automatic := true
var jolts: Array[Array] = []
var fire: Fire
var chart := {}
## これから来る当たり。[kind, eta, end, key, at, way]
var alerts: Array[Dictionary] = []
var slack := 0.0                 # 隙の残り秒
var slack_rate := 1.0
var _slow_start := false        # 追撃は、車輪になる分だけ早く始めると決めた
var chase := Chase.new()         # 盾が割れた相手への追撃
var leaps := 0                   # 大きく離れた回数(試行の集計)
var rise := 0.0                  # カメラへ: これから、または今、どれだけ高く上がるか。溜めの間に先に引いておく
var speed := 0.0                 # 転がる速さ(前が+)

var _root: Node3D
var _actor: Actor
var _world: Node3D
var _rng := RandomNumberGenerator.new()
var _val := {"high": Actor.STAND, "x": 0.0, "z": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0, "tyaw": 0.0, "el": 2.0, "kick": 0.0, "lift": 0.0, "sight": 0.0, "pod": 0.0, "arm": 0.0, "drum": 0.0, "ram": 0.0, "shell": 0.0, "limpFL": 0.0, "limpFR": 0.0, "limpRL": 0.0, "limpRR": 0.0}
var _tween := {}
var _spring := {"y": [0.0, 0.0, 3.2, 0.42], "z": [0.0, 0.0, 2.8, 0.5], "pitch": [0.0, 0.0, 2.6, 0.38], "roll": [0.0, 0.0, 2.4, 0.38], "sway": [0.0, 0.0, 3.1, 0.22]}
var _foot := {}
var _fold := {"u": 0.0, "closing": true}
var _spin := {"L": 0.0, "R": 0.0}
var _burn := {"L": 0.0, "R": 0.0}    # 空転(度/秒)。床の上を滑るだけで、体は進まない
var _wind_down := {}                 # 開く間に、輪を切りのよい角度へ合わせる
var _hop := {}
var _shift := {}                     # 畳む、開くの進み
var _drive := {"v": 0.0, "acc": 20.0, "w": 0.0, "turn": 0.0, "bend": 12.0}
var _yaw_rate := 0.0                 # rad/s
var _slip := Vector3.ZERO            # 向きと関係なく体が流れる速さ
var _drag := 0.0                     # 流れが弱まる速さ(m/秒2)
var _skid := false                   # 足を突っ張って滑っている
var _gait := false
var _gait_wait := 0.0
var _gait_last := ""
var _events: Array = []
var _strikes: Array[Dictionary] = []
var _next_event := 0
var _length := 0.0
var _hold := 0.0
var _hold_at := -1.0
var _track := {}
var _side := "L"
var _spot := Vector3.ZERO
var _crush := {}                     # 車輪の当たり
var _bullets := {}
var _wait := 0.0
var _down_for := 0.0
var _delay := 0.0
var _near := 0.0                     # 貼り付かれている秒
var _silent := 0.0                   # 主砲を撃っていない秒
var _spun := 0                       # 貼り付きを、独楽回りで何回はがしたか。2回の次は、必ず反動跳び
var _bound := {}                     # 車輪のまま宙にある間
var _left := 2                       # 今の姿で、あと何技出すか
var _circle := 1.0
var _circle_for := 0.0
var _fury_due := false
var _recent: Array[int] = []
var _forced := 0
var _hurry := false                  # 止まった勢いのまま撃つ(構えが短い)
var _chain := 0                      # 離れた勢いで、続けて出す技(杭撃ち)
var _forced_side := ""
var _player := Vector3.ZERO
var _player_last := Vector3.INF
var _run := Vector3.ZERO
var _whole := {"L": true, "R": true}
var _seq := 0
var _clock := 0.0
var _over := false
var _lights := 1.0
var _lights_to := 1.0
var _shown := -1.0
var _dust_due := 0.0
var _smoke_due := 0.0
var _case := {}
var _stand := 0.0
var _shadow := Vector3.INF


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
	_world = world
	_root = target
	_actor = actor
	fire = Fire.new()
	fire.setup(world)
	for n: String in Actor.LEGS:
		_val["toe" + n] = 0.0
		_val["pile" + n] = 0.0
		_foot[n] = {"at": Vector3.ZERO, "dur": 0.0, "t": 0.0}
		_plant(n)
	_rng.randomize()


func seed_with(n: int) -> void:
	_rng.seed = n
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


## 体の大きさ(床の上の半分)。車輪の時は幅いっぱい、立つ時は脚の間の胴
func half() -> Vector2:
	var u: float = _fold.u
	return Vector2(lerpf(2.1, WIDE, u), lerpf(2.2, LONG, u))


## 体の面までの距離
func _gap(p: Vector3) -> float:
	var off := ground().affine_inverse() * _flat(p)
	var h := half()
	return Vector2(maxf(0.0, absf(off.x) - h.x), maxf(0.0, absf(off.z) - h.y)).length()


func _away() -> float:
	return _flat(_player - _root.global_position).length()


func rolling() -> bool:
	return mode != "stand"


## 速く動いている間は、自機を体で押さない(轢いた時は吹き飛ばす)
func sweeping() -> bool:
	return absf(speed) > 2.5 or not _hop.is_empty() or absf(_yaw_rate) > 2.5 or not _crush.is_empty() or not _bound.is_empty()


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
	return u * u * (3.0 - 2.0 * u)


func _kick(key: String, by: float) -> void:
	_spring[key][1] = float(_spring[key][1]) + by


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

func _home(n: String, base: Transform3D, brace := 0.0) -> Vector3:
	return base * Actor.home(n, brace)


func _plant(n: String, brace := 0.0) -> void:
	_foot[n].at = _home(n, ground(), brace)
	_foot[n].dur = 0.0


## 足を1つ運ぶ。land は着いた時に呼ぶ
func _step(n: String, to: Vector3, dur: float, lift: float, land := Callable(), ease := "io") -> void:
	var f: Dictionary = _foot[n]
	f["from"] = f.at
	f["to"] = to
	f.dur = dur
	f.t = 0.0
	f["lift"] = lift
	f["land"] = land
	f["ease"] = ease


func _swinging() -> bool:
	for n: String in _foot:
		if float(_foot[n].dur) > 0.0:
			return true
	return false


func _advance_feet(dt: float) -> void:
	if mode in ["wheel", "tuck"] and _fold.u > 0.35:
		return
	for n: String in _foot:
		var f: Dictionary = _foot[n]
		if float(f.dur) <= 0.0:
			continue
		f.t = minf(float(f.t) + dt, f.dur)
		var u := float(f.t) / float(f.dur)
		var at := (f.from as Vector3).lerp(f.to, _curve(u, f.ease))
		at.y += float(f.lift) * sin(PI * minf(1.0, u * 1.04))
		f.at = at
		if u >= 1.0:
			f.dur = 0.0
			f.at = f.to
			if (f.land as Callable).is_valid():
				(f.land as Callable).call()


## 1本ずつの歩み。いちばん遅れている足を、体の行き先へ半歩先に置く。前の足が下り始めてから、次を上げる
func _advance_gait(dt: float) -> void:
	if not _gait or mode != "stand":
		return
	_gait_wait -= dt
	if _gait_wait > 0.0:
		return
	var up := 0
	for n: String in _foot:
		if float(_foot[n].dur) > 0.0:
			up += 1
			if float(_foot[n].t) < float(_foot[n].dur) * 0.55:
				return
	if up > 1:
		return
	var quick := absf(_yaw_rate) > deg_to_rad(35.0)
	var swing := 0.24 if quick else SWING_TIME
	var ahead := swing * 1.75
	var g := ground()
	var there := Transform3D(Basis(Vector3.UP, _root.rotation.y + _yaw_rate * ahead), g.origin + _ahead() * speed * ahead)
	var worst := 0.10 if absf(speed) + absf(_yaw_rate) > 0.05 else 0.06
	var pick := ""
	for n: String in _foot:
		if float(_foot[n].dur) > 0.0 or n == _gait_last:
			continue
		var off := (_foot[n].at as Vector3).distance_to(_home(n, there))
		if off > worst:
			worst = off
			pick = n
	if pick == "":
		_gait_last = ""
		return
	_gait_last = pick
	# 置く所は、足が着く時の体に合わせた所から0.7mまで。遠くへ置くと、向きが変わった時に胴が引き落とされる
	var land := Transform3D(Basis(Vector3.UP, _root.rotation.y + _yaw_rate * swing), g.origin + _ahead() * speed * swing)
	var base := _home(pick, land)
	_step(pick, base + (_home(pick, there) - base).limit_length(0.7), swing, 0.26 + 0.20 * minf(worst, 1.2), _stepped.bind(pick))
	_to("roll", -1.8 * Actor.SIDE[pick], swing * 0.6)
	_to("pitch", 1.0 * Actor.FORE[pick], swing * 0.6)
	_gait_wait = 0.0 if quick else 0.03


func _stepped(n: String) -> void:
	fire.dust.thud(_foot[n].at, 0.62)
	fire.sound("step", 0.0, 0.92 + 0.05 * Actor.LEGS.find(n))
	_kick("y", -0.45)
	_kick("pitch", 3.0 * -float(Actor.FORE[n]))
	_kick("sway", 14.0)


# --- 姿を変える ---------------------------------------------------------------

## 立つ姿から車輪へ。沈んで床を蹴り、浮いている間に脚を畳む。t はこの技の中の秒。終わる秒を返す
func _tuck_at(t: float) -> float:
	_at(t, func() -> void:
		_gait = false
		_speed(0.0, 9.0)
		_to("high", Actor.STAND - 0.55, SQUAT, "out")
		_to("pitch", -4.0, SQUAT)
		_to("roll", 0.0, SQUAT)
		_to("yaw", 0.0, SQUAT + TUCK)
		_to("x", 0.0, SQUAT + TUCK)
		_to("z", 0.0, SQUAT + TUCK)
		_to("tyaw", 0.0, 0.4)
		_to("el", Actor.LOWEST, 0.2)
		_to("arm", 0.0, 0.4)
		_to("pod", 0.0, 0.3)
		for n: String in Actor.LEGS:
			_to("toe" + n, 0.0, 0.16)
			_to("pile" + n, 0.0, 0.16)
		fire.sound("servo", 3.0))
	_at(t + SQUAT, func() -> void:
		mode = "tuck"
		fire.sound("fold")
		_shift = {"t": 0.0, "dur": TUCK, "closing": true}
		_fold = {"u": 0.0, "closing": true}
		_spin.L = 0.0
		_spin.R = 0.0
		_tween.erase("high")
		_hop = {"t": 0.0, "dur": TUCK, "from": minf(_val.high, float(_actor.hull.high)), "to": Actor.WHEEL, "peak": 0.80}
		_to("pitch", -3.0, TUCK * 0.45)           # 砲を水平より下に保ったまま畳む(上の文字へ被らない)
		_at_late(TUCK * 0.5, func() -> void: _to("pitch", 0.0, TUCK * 0.5))
		for n: String in Actor.LEGS:
			fire.dust.dust(_flat(_foot[n].at), 0.8, Vector3.ZERO)
		fire.sound("latch"))
	return t + SQUAT + TUCK


## 車輪から立つ姿へ。跳ねて脚を開き、足を突っ張って滑りながら止まる
func _spread_at(t: float, stop := 12.0) -> float:
	_at(t, func() -> void:
		mode = "spread"
		fire.sound("spread")
		_crush = {}
		_shift = {"t": 0.0, "dur": SPREAD, "closing": false}
		_fold = {"u": 1.0, "closing": false}
		_tween.erase("high")
		_val.roll = _actor.hull.roll
		_hop = {"t": 0.0, "dur": SPREAD, "from": float(_actor.hull.high), "to": 2.97, "peak": 1.10}
		_wind_down = {}
		for s: String in ["L", "R"]:
			var rate := (speed + (-1.0 if s == "L" else 1.0) * _yaw_rate * Actor.WX) / Actor.WHEEL * 57.2958 + float(_burn[s])
			rate = clampf(rate, -420.0, 420.0)
			var lead: float = float(_spin[s]) + rate * SPREAD * 0.40
			_wind_down[s] = [_spin[s], rate, roundf(lead / 360.0) * 360.0]
			_burn[s] = 0.0
		if not _track.has("face"):
			_turn_to(0.0, 9.0)
		_to("pitch", 6.0, 0.18, "out")
		_to("roll", 0.0, 0.3)
		_to("z", 0.0, 0.3)
		_to("yaw", 0.0, 0.3)
		for n: String in Actor.LEGS:
			_to("pile" + n, 0.0, 0.3)
			_at_late(SPREAD - 0.18, func() -> void: _to("toe" + n, 1.0, 0.18))
		_at_late(0.2, func() -> void: _to("pitch", -4.0, SPREAD - 0.2))
		fire.dust.dust(ground() * Vector3(2.3, 0, -1.2), 1.0, -_ahead())
		fire.dust.dust(ground() * Vector3(-2.3, 0, -1.2), 1.0, -_ahead())
		fire.sound("servo", 4.0))
	_at(t + SPREAD + 0.02, func() -> void: _speed(0.0, stop))
	return t + SPREAD


func _advance_shift(dt: float) -> void:
	if not _hop.is_empty():
		_hop.t = minf(float(_hop.t) + dt, _hop.dur)
		var u := float(_hop.t) / float(_hop.dur)
		_val.high = lerpf(_hop.from, _hop.to, u) + 4.0 * float(_hop.peak) * u * (1.0 - u)
		if _shift.has("back"):
			pass
		elif mode == "tuck":                        # 脚の先が床をこすらない高さを、体が稼ぐ
			_val.high += 1.05 * sin(PI * pow(clampf(u / 0.82, 0.0, 1.0), 0.72))
		elif mode == "spread":
			_val.high += 0.64 * sin(PI * clampf((u - 0.22) / 0.78, 0.0, 1.0))
		if u >= 1.0:
			var end := _hop
			_hop = {}
			if end.has("land"):
				(end.land as Callable).call()
	if _shift.is_empty():
		return
	if _shift.has("back"):                        # 撃破の時、始まったばかりの変形を元の姿へ戻す
		_shift.t = maxf(0.0, float(_shift.t) - dt)
		var at := float(_shift.t) / float(_shift.dur)
		_fold.u = at if _shift.closing else 1.0 - at
		if at <= 0.0:
			mode = "stand" if _shift.closing else "wheel"
			_fold = {"u": 0.0 if mode == "stand" else 1.0, "closing": true}
			_shift = {}
			_val.high = float(_actor.hull.high)
			if mode == "wheel":
				_touch_down()
			else:
				_feet_down(0.6)
		return
	_shift.t = minf(float(_shift.t) + dt, _shift.dur)
	var u := float(_shift.t) / float(_shift.dur)
	if _shift.closing:
		_fold.u = u
		if u >= 1.0:
			_shift = {}
			mode = "wheel"
			_touch_down()
	else:
		_fold.u = 1.0 - u
		for s: String in _wind_down:
			var w: Array = _wind_down[s]
			var long := SPREAD - 0.07
			var x := clampf(float(_shift.t) / long, 0.0, 1.0)
			_spin[s] = float(w[0]) * (2.0 * x * x * x - 3.0 * x * x + 1.0) + float(w[1]) * long * (x * x * x - 2.0 * x * x + x) + float(w[2]) * (3.0 * x * x - 2.0 * x * x * x)
		var g := ground()
		for n: String in _foot:
			_foot[n].at = _home(n, g, 0.45)
			_foot[n].dur = 0.0
		if u >= 1.0:
			_shift = {}
			mode = "stand"
			_spin.L = 0.0
			_spin.R = 0.0
			_fold = {"u": 0.0, "closing": true}
			_skid = true
			_feet_down(1.0)
			_to("high", 2.72, 0.12, "out")
			_to("pitch", -7.0 if speed > 1.0 else (6.0 if speed < -1.0 else 0.0), 0.16, "out")
			if not _dying:
				_at_late(0.34, func() -> void:
					_to("pitch", 0.0, 0.5)
					_to("high", Actor.STAND, 0.6))
			_at_late(0.55, func() -> void:
				for n: String in Actor.LEGS:
					_to("toe" + n, 0.0, 0.3))


func _touch_down() -> void:
	for s: float in [-1.0, 1.0]:
		fire.dust.thud(ground() * Vector3(s * Actor.WX, 0, 0), 1.0)
	fire.sound("stomp", -4.0, 0.95)
	fire.sound("latch", -1.0, 0.84)
	_kick("y", -1.1)
	_kick("sway", 40.0)
	jolts.append([_flat(_root.global_position), 0.35])


func _feet_down(size: float) -> void:
	for n: String in Actor.LEGS:
		fire.dust.thud(_foot[n].at, size)
	fire.sound("stomp", -3.0, 0.9)
	fire.sound("latch", -2.0, 1.08)
	_kick("y", -1.0)
	_kick("sway", -50.0)
	jolts.append([_flat(_root.global_position), 0.45 * size])


# --- 転がる -----------------------------------------------------------------

## 目指す速さと、変わる速さ(m/秒2)
func _speed(v: float, acc: float) -> void:
	_drive.v = v
	_drive.acc = acc


## 目指す回る速さ(rad/秒)と、変わる速さ
func _turn_to(w: float, bend: float) -> void:
	_drive.w = w
	_drive.bend = bend


func _burn_out(left: float, right: float) -> void:
	_burn.L = left
	_burn.R = right


func _advance_drive(dt: float) -> void:
	speed = move_toward(speed, _drive.v, float(_drive.acc) * dt)
	_yaw_rate = move_toward(_yaw_rate, _drive.w, float(_drive.bend) * dt)
	var bent := _yaw_rate
	if mode == "wheel" and absf(speed) > 3.0:
		# 履帯の切れた側は輪が小さく、滑る。その側へ曲がっていく
		bent += (0.34 if not _whole.L else 0.0) - (0.34 if not _whole.R else 0.0)
	_root.rotation.y = wrapf(_root.rotation.y + bent * dt, -PI, PI)
	var move := (_ahead() * speed + _slip) * dt
	_slip = _slip.move_toward(Vector3.ZERO, _drag * dt)
	_root.global_position += move
	if _skid:
		for n: String in _foot:
			_foot[n].at += move
		if absf(speed) + _slip.length() < 0.15:
			_skid = false
			_gait = phase == "idle" or _gait
	if mode == "wheel" or mode == "tuck":
		for s: String in ["L", "R"]:
			var side := 1.0 if s == "L" else -1.0
			var size := Actor.WHEEL if _whole[s] else Actor.BARE
			var was: float = _spin[s]
			_spin[s] = float(_spin[s]) + ((speed - bent * Actor.WX * side) / size * 57.2958 * (1.0 if mode == "wheel" else 0.0) + float(_burn[s])) * dt
			if not _whole[s] and mode == "wheel" and floorf((was + 90.0) / 180.0) != floorf((float(_spin[s]) + 90.0) / 180.0):
				fire.sound("step", 2.0, 0.8)
				fire.dust.dust(ground() * Vector3(side * Actor.WX, 0, 0), 0.7, Vector3.ZERO)
				_kick("sway", 26.0)
	_trail(dt)


## 車輪と足が巻き上げる土煙
func _trail(dt: float) -> void:
	_dust_due -= dt
	var g := ground()
	if mode == "wheel":
		var busy := maxf(absf(speed) / RUSH, maxf(absf(_yaw_rate) / 9.0, maxf(absf(float(_burn.L)), absf(float(_burn.R))) / 900.0))
		if busy > 0.18 and _dust_due <= 0.0:
			_dust_due = 0.045
			for s: String in ["L", "R"]:
				var side := 1.0 if s == "L" else -1.0
				var slide := (speed - _yaw_rate * Actor.WX * side) / RUSH + float(_burn[s]) / 700.0
				if absf(slide) > 0.12:
					fire.dust.rooster(g * Vector3(side * (Actor.WX + 0.25), 0, -1.1 * signf(slide)), (-g.basis.z * signf(slide) + g.basis.x * side * 0.35).normalized(), minf(1.35, absf(slide)))
	elif _skid and absf(speed) + _slip.length() > 0.8 and _dust_due <= 0.0:
		_dust_due = 0.05
		for n: String in _foot:
			fire.dust.dust(_flat(_foot[n].at), 0.45, (_ahead() * speed + _slip).normalized())


# --- 杭 --------------------------------------------------------------------

## 足を広げて踏ん張る。1本ずつ、少しずらして運ぶ
func _brace(t: float) -> void:
	for i in 4:
		var n: String = ["FL", "FR", "RL", "RR"][i]
		_at(t + 0.09 * i, func() -> void:
			_step(n, _home(n, ground(), 0.75), 0.34, 0.24, _stepped.bind(n))
			_to("toe" + n, 1.0, 0.36)
			_to("pile" + n, -0.22, 0.5))
	_at(t, func() -> void:
		_gait = false
		_speed(0.0, 6.0)
		_turn_to(0.0, 9.0)
		_to("high", Actor.BRACE + 0.20, 0.55, "back")
		fire.sound("servo", 3.0))


## 杭を1組打つ。拍に合わせて、左前、右前、左後ろ、右後ろ
func _nail(t: float, n: String, size := 1.0) -> void:
	_at(t - 0.04, func() -> void: _to("pile" + n, 1.0, 0.045, "in"))
	_at(t, func() -> void:
		var at := _flat(_foot[n].at)
		fire.dust.thud(at, 0.7 * size)
		fire.dust.shards(at, 5)
		fire.sound("pile", 0.0, 0.94 + 0.05 * Actor.LEGS.find(n))
		_kick("y", -1.7)
		_kick("roll", -26.0 * Actor.SIDE[n])
		_kick("pitch", -17.0 * Actor.FORE[n])
		_kick("sway", 40.0)
		jolts.append([at, 0.24 * size]))


func _pull(t: float) -> void:
	for i in 4:
		var n: String = ["RL", "FR", "RR", "FL"][i]
		_at(t + 0.06 * i, func() -> void:
			_to("pile" + n, 0.0, 0.20)
			_to("toe" + n, 0.0, 0.34)
			fire.dust.dust(_flat(_foot[n].at), 0.6, Vector3.ZERO)
			if i == 0:
				fire.sound("pull")
			_kick("y", 0.5))


# --- 技の列 -----------------------------------------------------------------

func _at(t: float, what: Callable) -> void:
	_events.append([t, what])


func _at_late(after: float, what: Callable) -> void:
	_events.append([clip_time + after, what])
	_sort()
	while _next_event > 0 and _events[_next_event - 1][0] > clip_time:
		_next_event -= 1


func _sort() -> void:
	for i in _events.size():                 # 同じ秒の物は、書いた順のまま
		if (_events[i] as Array).size() < 3:
			_events[i].append(_seq_event)
			_seq_event += 1
	_events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[2] < b[2])


var _seq_event := 0


## 当たりの予定。仮想プレイヤーが、構えと一緒に読む
func _will(t: float, until: float, kind: String, more := {}) -> void:
	var d := {"t": t, "until": until, "kind": kind, "n": _strikes.size()}
	d.merge(more)
	_strikes.append(d)


func _clear_plan() -> void:
	_events = []
	_strikes = []
	_next_event = 0
	_hold = 0.0
	_hold_at = -1.0
	_track = {}
	_bullets = {}
	_crush = {}
	_bound = {}
	_val.lift = 0.0
	_delay = 0.0
	_chain = 0


func _begin(n: int, side := "") -> void:
	id = n
	attack_serial += 1
	phase = "attack"
	clip = name_of(n)
	clip_time = 0.0
	_clear_plan()
	_seq += 1
	slack = 0.0
	slack_rate = 1.0
	_slip = Vector3.ZERO
	_drag = 0.0
	if mode == "stand":
		_speed(0.0, 6.0)
		_turn_to(0.0, 8.0)
	_side = side if side != "" else ("L" if _bearing(_player) >= 0.0 else "R")
	chart[clip] = int(chart.get(clip, 0)) + 1
	if n == 3:
		_spun += 1
	call(CALL[n])
	_sort()


func _finish() -> void:
	var sprang := id == 11
	_recent.push_front(id)
	if _recent.size() > 3:
		_recent.pop_back()
	_left -= 1
	if id in PEEL:
		_near = 0.0
	_rest(0.55)
	if chase.on:                             # 盾が割れた。ふだんのつなぎより、追撃を先に
		_chain = 0
	if _chain > 0:
		if sprang or mode == "stand" and _away() > 4.6 and absf(_bearing(_player)) < 70.0:
			_wait = 0.02
		else:
			_chain = 0


func _rest(time: float) -> void:
	if chase.live:
		_lights_to = 1.25 if furious else 1.0
	chase.live = false
	phase = "idle"
	clip = "待機"
	id = 0
	_track = {}
	_strikes = []
	_crush = {}
	slack = 0.0
	slack_rate = 1.0
	_wait = time * (2.0 if mode == "wheel" else 1.0) * Tuning.rest * (Tuning.fury_rest if furious else 1.0) * _rng.randf_range(0.85, 1.25)
	_stand = 0.0
	_burn_out(0.0, 0.0)
	_slip = Vector3.ZERO
	_gait = mode == "stand"
	_relax(0.6)


## 胴と砲を、ふだんの構えへ戻す
func _relax(dur: float) -> void:
	for key: String in ["x", "z", "pitch", "yaw", "tyaw", "kick"]:
		_to(key, 0.0, dur)
	_to("roll", 0.0 if mode != "wheel" else _lame(), dur)
	_to("el", 1.5, dur)
	_to("arm", 0.0, dur)
	_to("pod", 0.0, dur)
	if _hop.is_empty():
		_to("high", Actor.STAND if mode == "stand" else _axle(), dur * 1.1)
	for n: String in Actor.LEGS:
		if float(_val["toe" + n]) > 0.01:
			_to("toe" + n, 0.0, dur * 0.7)
		if absf(float(_val["pile" + n])) > 0.01:
			_to("pile" + n, 0.0, 0.2)


## 履帯の切れた側へ、車体が傾く
func _lame() -> float:
	return (3.0 if not _whole.R else 0.0) - (3.0 if not _whole.L else 0.0)


func _axle() -> float:
	return Actor.WHEEL - (0.0 if _whole.L else 0.118) - (0.0 if _whole.R else 0.118)


func _open(time: float, rate: float) -> void:
	slack = time
	slack_rate = rate


## 車輪の時、相手(からずらした所)へその場で向く。rate 度/秒、until まで。skew は狙いを外す角度
func _face(rate: float, until: float, more := {}) -> void:
	_track["face"] = {"rate": rate, "until": until}
	(_track.face as Dictionary).merge(more)
	if mode == "stand" and not _skid:
		_gait = true


## 技の始めに車輪になっておく。もう車輪なら 0 秒
func _on_wheels(late := 0.0) -> float:
	return _tuck_at(0.0) if mode == "stand" else late


func _on_feet() -> float:
	if mode == "wheel":
		return _spread_at(0.0) + 0.24
	return 0.0


# 1 轢き突撃 ------------------------------------------------------------------
## 左右どちらかの車輪で相手を狙い、その場で空転してから一気に駆け抜ける。狙った側へ車体が傾く。外側へ外れれば当たらない
func _m_charge() -> void:
	_run_over(_on_wheels(), 0.42, 0.72, true)


## t から向きを合わせ、aim 秒で狙い、burn 秒空転して出る。stop なら脚を開いて止まる
func _run_over(t: float, aim: float, burn: float, stop: bool) -> float:
	var lane := 1.0 if _rng.randf() < 0.5 else -1.0
	var go := t + aim + burn
	_at(t, func() -> void:
		_speed(0.0, 26.0)
		_face(270.0, go - 0.20, {"lane": lane, "slow": t + aim, "lead": 0.12})
		_to("pitch", 8.0, 0.24, "out")
		_to("z", 0.35, 0.24, "out")
		_to("high", _axle(), 0.2)
		fire.sound("squeal", -4.0))
	_at(t + aim, func() -> void:             # 前へ伏せ、狙う側の車輪へ重さを乗せ、空転する
		_burn_out(880.0, 880.0)
		_to("pitch", -11.0, 0.30, "back")
		_to("z", -0.75, 0.40, "back")
		_to("roll", -8.0 * lane + _lame(), 0.34, "back")
		_to("el", 0.0, 0.3)
		_lights_to = 2.4
		fire.sound("rev", 1.0, 0.9 if burn > 0.6 else 1.1))
	_at(t + aim + burn * 0.5, func() -> void:
		_to("z", -1.0, burn * 0.5)
		_to("pitch", -13.0, burn * 0.5))
	_hold_at = go - 0.12 if stop else -1.0
	_at(go, func() -> void:
		_burn_out(160.0, 160.0)
		_speed(RUSH, 70.0)
		_turn_to(0.0, 30.0)
		_to("z", 0.0, 0.16, "out")
		_to("pitch", 7.0, 0.14, "out")        # 蹴り出しで前が浮く
		_at_late(0.18, func() -> void: _to("pitch", -2.0, 0.35))
		_kick("sway", -120.0)
		_crush = {"way": 1.0, "damage": 26.0, "hit": false}
		fire.sound("rush")
		jolts.append([_flat(_root.global_position), 0.35])
		var far := clampf((_player - _root.global_position).dot(_ahead()), 2.0, 24.0)
		# 相手の横を抜けたら、すぐ強く制動する
		var pass_at := (far + 1.8) / RUSH + 0.10
		_at_late(pass_at, func() -> void: _burn_out(0.0, 0.0))
		if stop:
			_at_late(pass_at, func() -> void:       # 尻を振り回して向き直り、流れたまま脚を開く
				var way := signf(_bearing(_player)) if absf(_bearing(_player)) > 4.0 else (1.0 if _rng.randf() < 0.5 else -1.0)
				_slip = _ahead() * 8.5
				_drag = 7.0
				speed = 3.0
				_speed(0.0, 9.0)
				_face(400.0, clip_time + 0.62, {})
				_crush["fade"] = 0.12
				_to("roll", 8.0 * way, 0.18, "out")
				_to("pitch", -6.0, 0.16, "out")
				fire.sound("squeal", 2.0))
			var land := clip_time + pass_at + 0.46
			_spread_at(land, 11.0)
			var follow := _lost() != 1 and _rng.randf() < Tuning.follow
			if follow:                              # 脚が着いたら、そのまま杭を打って撃つ
				_chain = 7 if furious and _rng.randf() < 0.5 else 6
			else:
				_at(land + SPREAD + 0.15, func() -> void: _open(1.15 + (1.1 if _lost() == 1 else 0.0), 1.2))
			if _lost() == 1:                       # 両方切れれば左右の高さがそろい、もう傾かない
				_topple(land + SPREAD + 0.12)
			_length = land + SPREAD + (0.30 if follow else 1.30 + (1.1 if _lost() == 1 else 0.0))
			_sort()
		else:
			_track["passed"] = clip_time + pass_at)
	_will(go, go + 2.4, "charge", {"lane": lane})
	_length = go + 9.0
	return go


## 履帯が切れていると、止まり切れずに傾いて膝を突く
func _topple(t: float) -> void:
	var way := -1.0 if not _whole.L else 1.0
	_at(t, func() -> void:
		_to("roll", 9.0 * way, 0.22, "in")
		_to("high", 2.45, 0.24, "in")
		_to("pitch", -6.0, 0.24, "in")
		fire.sound("crash", -9.0)
		fire.dust.thud(ground() * Vector3(-way * 2.6, 0, 1.6), 1.2)
		jolts.append([_flat(_root.global_position), 0.5])
		_kick("sway", 80.0))
	_at(t + 1.35, func() -> void:
		_relax(0.6)
		fire.sound("servo", 3.0))


# 2 折り返し突撃 ----------------------------------------------------------------
## 駆け抜けた先で車体を振り回して向き直り、もう一度来る。最後は熱を吐いて長く止まる
func _m_return() -> void:
	var left := 3 if furious else 2
	var t := _on_wheels()
	_run_over(t, 0.62, 0.50, false)
	_track["again"] = left - 1
	# 1回だけの突撃と見分ける合図: 伏せる前に、砲を立てて前を持ち上げ、左右へ2度首を振る
	_at(t + 0.01, func() -> void:
		_to("pitch", 12.0, 0.26, "back")
		_to("el", 0.0, 0.2)
		_to("yaw", 13.0, 0.17)
		_lights_to = 2.6
		_burn_out(420.0, -420.0))
	_at(t + 0.19, func() -> void:
		_to("yaw", -13.0, 0.22)
		_burn_out(-420.0, 420.0)
		fire.sound("squeal", -3.0, 1.15))
	_at(t + 0.42, func() -> void: _to("yaw", 0.0, 0.20))


func _advance_return() -> void:
	if id != 2 or not _track.has("passed") or clip_time < float(_track.passed):
		return
	var left: int = _track.again
	_track.erase("passed")
	_crush["fade"] = 0.12
	var t := clip_time
	if left > 0:
		# 横滑りしながら、半回転
		var way := signf(_bearing(_player)) if absf(_bearing(_player)) > 4.0 else (1.0 if _rng.randf() < 0.5 else -1.0)
		_speed(0.0, 25.0)
		_slip = _ahead() * minf(speed, 9.0) * 0.55
		_turn_to(way * 6.6, 42.0)
		_to("roll", 8.0 * way, 0.18, "out")
		_to("pitch", -4.0, 0.2)
		fire.sound("squeal", 2.0, 0.95)
		_at_late(0.10, func() -> void: speed = move_toward(speed, 0.0, 4.0))
		_at_late(0.30, func() -> void: _slip *= 0.5)
		_at_late(0.44, func() -> void:
			_slip = Vector3.ZERO
			_turn_to(0.0, 26.0))
		var next := _run_over(t + 0.50, 0.26, 0.46, false)
		_track["again"] = left - 1
		_track["from"] = t
		_sort()
		_length = next + 9.0
	else:
		_speed(4.0, 30.0)
		_to("pitch", -9.0, 0.16, "out")
		fire.sound("squeal")
		_spread_at(t + 0.30, 12.0)
		var down := t + 0.30 + SPREAD
		if _lost() == 1:
			_topple(down + 0.12)
		_at(down + 0.10, func() -> void:
			_open(1.9, 1.3)
			_lights_to = 0.5
			_at_late(0.40, func() -> void:          # 熱が抜けるまで、鼻先を落としてうずくまる
				_to("high", 2.75, 0.55)
				_to("pitch", -8.0, 0.55)
				_to("el", -1.0, 0.7)))
		for i in 7:
			_at(down + 0.12 + 0.16 * i, func() -> void: _vent(1.0 - 0.10 * i))
		_at(down + 1.62, func() -> void:
			_lights_to = 1.25 if furious else 1.0
			_relax(0.5))
		_length = down + 2.05
		_left = _rng.randi_range(3, 4)
		_sort()


## 後ろの排気から、熱い蒸気を吐く
func _vent(power: float) -> void:
	fire.sound("steam", 6.0 * (power - 1.0), 0.77 + 0.25 * power)
	var body := ground() * _actor.body_frame()
	for s: float in [-1.0, 1.0]:
		fire.steam.plume(body * Vector3(s * 0.86, 0.62, -2.3), body.basis * Vector3(s * 0.45, 0.55, -1.0).normalized(), power)


# 3 独楽回り -------------------------------------------------------------------
## 左右の車輪を逆に回し、その場で回って周りを轢く。貼り付いた相手をはがす
func _m_spin() -> void:
	var t := _on_wheels(0.05)
	var way := 1.0 if _side == "L" else -1.0
	_at(t, func() -> void:
		_speed(0.0, 24.0)
		_turn_to(0.0, 14.0)
		_burn_out(-520.0 * way, 520.0 * way)
		_to("yaw", -37.0 * way, 0.50, "back")          # 回る向きと逆へ、車体をねじって溜める
		_to("pitch", 6.0, 0.45)
		_to("roll", 11.0 * way + _lame(), 0.45, "back")
		_to("tyaw", -14.0 * way, 0.45)
		_lights_to = 2.4
		fire.sound("rev", 0.0, 0.8)
		fire.sound("squeal", -6.0, 0.8))
	_at(t + 0.35, func() -> void: _burn_out(-900.0 * way, 900.0 * way))
	_at(t + 0.72, func() -> void:
		_burn_out(-200.0 * way, 200.0 * way)
		_turn_to(way * 10.5, 90.0)
		_to("yaw", 0.0, 0.18, "out")
		_to("tyaw", 10.0 * way, 0.2, "out")
		_to("roll", -7.0 * way + _lame(), 0.25)
		_to("pitch", -3.0, 0.2)
		_slip = _flat(_player - _root.global_position).limit_length(1.0) * 2.0
		_crush = {"round": true, "damage": 25.0, "hit": false}
		fire.sound("rush", 0.0, 0.85))
	_at(t + 1.55, func() -> void:
		_burn_out(0.0, 0.0)
		_turn_to(0.0, 16.0)
		_slip *= 0.3
		_to("roll", _lame(), 0.5)
		fire.sound("squeal", -2.0, 0.9)
		_lights_to = 1.25 if furious else 1.0)
	_at(t + 1.72, func() -> void:
		_crush = {}
		_slip = Vector3.ZERO)
	_at(t + 2.05, func() -> void:
		_open(0.95, 1.15)
		_to("pitch", -6.0, 0.25)                 # 止まった勢いで砲が振れ、車体が2度揺り返す
		_kick("roll", -42.0 * way)
		_kick("pitch", 30.0)
		_kick("sway", 90.0)
		_vent(0.7)
		_to("tyaw", 15.0 * way, 0.22, "out")
		_at_late(0.26, func() -> void:
			_to("tyaw", -9.0 * way, 0.34)
			_kick("roll", 26.0 * way))
		_at_late(0.62, func() -> void: _to("tyaw", 0.0, 0.35)))
	_will(t + 0.76, t + 1.66, "spin")
	_length = t + 3.0


# 4 後進轢き -------------------------------------------------------------------
## 後ろに回った相手を、急に下がって轢く。正面に貼り付いた相手からは、下がって離れる。止まったら砲へつなぐ
func _m_reverse() -> void:
	var t := _on_wheels(0.10)
	var behind := absf(_bearing(_player)) > 96.0
	_at(t, func() -> void:
		_speed(0.0, 24.0)
		if behind:
			_face(150.0, t + 0.30, {"tail": true})
		else:
			_face(150.0, t + 0.30, {})
		_burn_out(-760.0, -760.0)
		_to("z", 0.55, 0.34, "back")
		_to("pitch", 8.0, 0.34, "back")          # 尻を沈める
		_lights_to = 2.0
		fire.sound("rev", 0.0, 1.15))
	_at(t + 0.40, func() -> void:
		_burn_out(-120.0, -120.0)
		_turn_to(0.0, 20.0)
		_speed(-12.5, 60.0)
		leaps += 1
		_to("z", 0.0, 0.2, "out")
		_to("pitch", -10.0, 0.16, "out")
		_at_late(0.3, func() -> void: _to("pitch", 0.0, 0.3))
		_crush = {"way": -1.0, "damage": 24.0, "hit": false}
		fire.sound("rush", -1.0, 1.1)
		var far := clampf(_away() + 1.0, 5.0, 10.0) if behind else 7.0
		var brake := far / 12.5 + 0.10
		_at_late(brake, func() -> void:
			_burn_out(0.0, 0.0)
			_speed(-4.5, 34.0)
			_to("pitch", 9.0, 0.16, "out")
			fire.sound("squeal"))
		var land := clip_time + brake + 0.22
		_spread_at(land, 11.0)
		if _rng.randf() < Tuning.follow:
			_chain = 7 if furious and _rng.randf() < 0.5 else 6
		else:
			_at(land + SPREAD + 0.10, func() -> void: _open(0.6, 1.1))
		_length = land + SPREAD + (0.25 if _chain > 0 else 0.62)
		_sort())
	if behind:
		_will(t + 0.42, t + 1.3, "reverse")
	_length = t + 4.0


# 5 追い掃射 -------------------------------------------------------------------
## 車輪でその場を回りながら、同軸の機関砲で掃く。行きと帰りで2度通る
func _m_strafe() -> void:
	var t := _on_wheels()
	var way := 1.0 if _side == "L" else -1.0
	_at(t, func() -> void:
		_speed(0.0, 22.0)
		_face(240.0, t + 0.55, {"skew": 46.0 * way})
		_to("tyaw", 0.0, 0.3)
		_track["floor"] = true
		_to("el", 0.0, 0.3)
		_to("roll", 6.0 * way + _lame(), 0.4)
		fire.sound("latch", 1.0))
	_at(t + 0.80, func() -> void:
		_track.erase("face")
		_turn_to(way * deg_to_rad(66.0), 6.0)
		_bullets = {"left": 1.30, "due": 0.0, "hits": 0, "cool": 0.0})
	_at(t + 2.10, func() -> void:
		if _gap(_player) < 2.0:                    # 懐に入られたら、帰りの掃射をやめて次の技へ
			_events = _events.slice(0, _next_event)
			_strikes = []
			_track.erase("floor")
			_turn_to(0.0, 9.0)
			_open(0.35, 1.0)
			_length = clip_time + 0.40
			return
		_turn_to(0.0, 9.0)
		_to("roll", -6.0 * way + _lame(), 0.3)
		fire.sound("latch"))
	_at(t + 2.45, func() -> void:
		_turn_to(-way * deg_to_rad(74.0), 7.0)
		fire.sound("latch", 3.0, 1.1)
		_bullets = {"left": 1.10, "due": 0.0, "hits": 0, "cool": 0.0})
	_at(t + 3.55, func() -> void:
		_turn_to(0.0, 7.0)
		_track.erase("floor")
		_to("pitch", 3.0, 0.4)
		_to("roll", _lame(), 0.4)
		_open(0.8, 1.1))
	_will(t + 1.50, t + 1.85, "strafe", {"way": -way})
	_will(t + 2.92, t + 3.3, "strafe", {"way": way})
	_length = t + 4.2


func _advance_bullets(dt: float, player: Vector3) -> void:
	if _bullets.is_empty():
		return
	var g := _bullets
	g.left = float(g.left) - dt
	g.due = float(g.due) - dt
	g.cool = float(g.cool) - dt
	var frame := ground() * _actor.coax()
	var from := frame.origin
	var ahead := _flat(frame.basis.z).normalized()
	# 相手と同じ遠さの床へ当てる。着弾の列が床を走って来るのが見える
	var far := clampf(_flat(player - from).length(), 3.0, 18.0)
	var way := (ahead * far + Vector3.UP * (0.22 - from.y)).normalized()
	if g.due <= 0.0:
		g.due = 0.042
		var stray := way.rotated(Vector3.UP, _rng.randf_range(-0.012, 0.012))
		var reach := minf(28.0, (from.y - 0.02) / maxf(0.02, -stray.y))
		fire.tracer(from, stray, reach)
		fire.muzzle(from, stray, 0.34)
		fire.sound("gun")
		_kick("pitch", 1.2)
		# 着弾が床を割って柱になる。列の先頭ほど高く、通った跡はしばらく残るので、迫る速さと折り返す所が読める
		fire.dust.spout(from + stray * reach, 1.0)
		fire.sound("ricochet")
	if g.cool <= 0.0 and Fire.touches(from, from + way * 26.0, player, 0.16):
		g.cool = 0.16
		g.hits = int(g.hits) + 1
		fire.hit(8.0, way, false, clip, int(g.hits) > 1)
	if g.left <= 0.0:
		_bullets = {}


# 6 杭撃ち / 7 二連杭撃ち ----------------------------------------------------------
## 足を開いて踏ん張り、杭を4拍で打ち、次の拍で撃つ。杭が刺さっている間は動けない
func _m_shot() -> void:
	_shoot(1)


func _m_double() -> void:
	_shoot(2)


func _shoot(count: int) -> void:
	var t := 0.0
	var off := absf(_bearing(_player))
	if mode == "wheel":                      # 車輪のうちに、素早く向き直ってから開く
		var spun := clampf(off / 200.0, 0.05, 0.75) if off > 8.0 else 0.0
		if spun > 0.0:
			_face(270.0, spun)
		t = _spread_at(spun) + 0.24
		_at(t, func() -> void: _face(40.0, t + 0.26))
		_hurry = false
	else:
		if off > 22.0:                       # 大きく向き直る時は、回り終えてから足を開く
			_hurry = false
		var look := 0.12 if _hurry else clampf(off / 48.0, 0.24, 1.4) + 0.06
		_face(48.0, look)
		t = -0.45 if _hurry else look - 0.20
	_hurry = false
	_brace(t + 0.30)
	for i in 4:
		_nail(t + 1.10 + 0.13 * i, ["FL", "FR", "RL", "RR"][i])
	_at(t + 1.55, func() -> void:
		_to("high", Actor.BRACE - 0.16, 0.22, "out")
		_to("z", 0.16, 0.24)
		_to("kick", 0.22, 0.24, "out"))
	_at(t + 0.55, func() -> void:
		_track["gun"] = {"low": 0.55, "lead": 0.30, "until": t + 1.62, "quick": 6.0}
		_lights_to = 2.2
		fire.sound("latch"))
	_hold_at = t + 1.66
	_at(t + 1.82, func() -> void: _cannon(38.0))
	_will(t + 1.82, t + 2.05, "shell")
	var last := t + 1.82
	if count > 1:
		_reload(t + 1.82)
		_at(t + 2.55, func() -> void:
			_track["gun"] = {"low": 0.55, "lead": 0.34, "until": t + 3.36, "quick": 5.0}
			_lights_to = 2.4)
		last = t + 3.56
		_at(last, func() -> void: _cannon(38.0))
		_will(last, last + 0.23, "shell")
	_at(last + 0.35, func() -> void:
		_track.erase("gun")
		_lights_to = 1.25 if furious else 1.0
		_open(1.55 + 0.25 * count, 1.0))
	_reload(last)
	_pull(last + 1.55 + 0.25 * (count - 1))
	var end := last + 1.80 + 0.25 * (count - 1)
	for i in 4:
		var n: String = ["RL", "FR", "RR", "FL"][i]
		_at(end + 0.10 * i, func() -> void: _step(n, _home(n, ground()), 0.30, 0.24, _stepped.bind(n)))
	_at(end, func() -> void: _relax(0.7))
	_length = end + 0.72


## 撃ち殻を抜き、腕が次の弾を運んで押し込む
func _reload(t: float) -> void:
	_at(t + 0.36, func() -> void:
		var turret := ground() * _actor.gun_frame()
		_case = {"at": turret * Transform3D(Basis(), Vector3(0, 0, -1.25)), "speed": turret.basis * Vector3(-0.25, 3.2, -5.2), "age": 0.0, "turn": 0.0}
		fire.sound("case"))
	_at(t + 0.55, func() -> void:
		_to("ram", 1.0, 0.24)
		fire.sound("load"))
	_at(t + 0.80, func() -> void: _to("shell", 1.0, 0.18))
	_at(t + 1.02, func() -> void:
		_to("ram", 0.0, 0.26)
		_kick("sway", 18.0))
	_at(t + 1.30, func() -> void:
		_val.shell = 0.0
		_case = {}
		_to("drum", float(_val.drum) + 60.0, 0.22, "back"))


func _muzzle() -> Transform3D:
	return ground() * _actor.muzzle()


## 主砲。反動は砲身、砲塔、車体、足の順に伝わる
func _cannon(damage: float) -> void:
	_silent = 0.0
	var m := _muzzle()
	var way := m.basis.z
	fire.shell(m.origin, way, 60.0, 0.34, damage, true, "shell", damage * 0.75, clip)
	fire.muzzle(m.origin, way, 1.35)
	fire.sound("cannon")
	var pitch: float = _val.pitch
	_to("kick", 1.0, 0.055, "out")
	_at_late(0.17, func() -> void: _to("kick", 0.0, 0.62))
	_tween.erase("pitch")
	_to("pitch", pitch + 10.0, 0.09, "out")
	_to("z", -0.34, 0.10, "out")
	_to("high", Actor.BRACE - 0.34, 0.14, "out")
	_at_late(0.26, func() -> void:
		_to("pitch", pitch, 0.7)
		_to("z", 0.0, 0.7)
		_to("high", Actor.BRACE, 0.7))
	_kick("pitch", 60.0)
	_kick("y", -2.6)
	_kick("sway", -190.0)
	# 杭ごと後ろへ引きずられ、床が削れる
	var by := -_ahead() * 0.55
	_track["shove"] = {"by": by, "left": 0.16, "dur": 0.16}
	for n: String in Actor.LEGS:
		fire.dust.dust(_flat(_foot[n].at), 1.0, -_ahead())
		fire.dust.shards(_flat(_foot[n].at), 3)
	jolts.append([_flat(m.origin), 0.65])


func _advance_shove(dt: float) -> void:
	if not _track.has("shove"):
		return
	var s: Dictionary = _track.shove
	var step := minf(dt, s.left)
	var move := (s.by as Vector3) * step / float(s.dur)
	s.left = float(s.left) - step
	_root.global_position += move
	for n: String in _foot:
		_foot[n].at += move
	if float(s.left) <= 0.0:
		_track.erase("shove")


# 8 杭踏み --------------------------------------------------------------------
## いちばん近い脚を高く上げて踏み、一拍おいて、その足の杭を打ち込む。二度目の方が広い
func _m_stomp() -> void:
	var t := _on_feet()
	var n := _near_leg()
	_stamp(n, t)
	var end := t + 1.30
	if furious and not chase.live:            # 追撃は、いつも1本の脚だけ
		_at(t + 1.42, func() -> void:
			_to("pile" + n, 0.0, 0.16)
			_to("toe" + n, 0.0, 0.2)
			fire.sound("pull")
			_step(n, _home(n, ground()), 0.28, 0.45, _stepped.bind(n))    # 踏んだ脚を戻してから、反対の脚を上げる
			var m := _near_leg(n)
			_stamp(m, clip_time + 0.26)
			_track["second"] = m
			_sort())
		_will(t + 1.68 + 0.92, t + 1.68 + 1.06, "stomp")
		_will(t + 1.68 + 1.26, t + 1.68 + 1.40, "pile")
		end = t + 1.68 + 1.30
	_at(end + 0.05, func() -> void: _open(1.25, 1.1))
	# 深く刺さって抜けない。2度揺する
	for i in 2:
		_at(end + 0.42 + 0.36 * i, func() -> void:
			_kick("pitch", 14.0)
			_kick("y", 0.8)
			_kick("sway", 40.0)
			fire.sound("servo", -2.0))
	_at(end + 1.20, func() -> void:
		var m: String = _track.get("second", n)
		_to("pile" + m, 0.0, 0.22)
		_to("toe" + m, 0.0, 0.3)
		fire.sound("pull")
		fire.dust.dust(_flat(_foot[m].at), 0.8, Vector3.ZERO)
		for k: String in [n, m]:
			_step(k, _home(k, ground()), 0.36, 0.45, _stepped.bind(k))
		_relax(0.6))
	_length = end + 1.62


func _near_leg(but := "") -> String:
	var best := "FL"
	var near := 1e9
	for n: String in Actor.LEGS:
		var d := _flat(_home(n, ground())).distance_to(_flat(_player))
		if n != but and d < near:
			near = d
			best = n
	return best


func _stamp(n: String, t: float) -> void:
	var s: float = Actor.SIDE[n]
	var f: float = Actor.FORE[n]
	_at(t, func() -> void:
		_gait = false
		var home := _home(n, ground())
		var out := (home - ground().origin).normalized()
		_step(n, _flat(home) + out * 0.45 + Vector3.UP * 3.45, 0.50, 0.0, Callable(), "out")
		_to("pile" + n, -0.22, 0.4)
		_to("roll", 7.5 * s, 0.50, "back")       # 上げた脚と反対へ、体を預ける
		_to("pitch", 7.0 * f, 0.50, "back")
		_to("el", -1.0, 0.4)
		_to("x", -0.42 * s, 0.50)
		_to("z", -0.34 * f, 0.50)
		_to("high", Actor.STAND + 0.10, 0.45)
		_lights_to = 1.8
		fire.sound("servo", 2.0))
	_at(t + 0.51, func() -> void:
		_step(n, (_foot[n].at as Vector3) + Vector3.UP * 0.28, 0.24, 0.0, Callable(), "lin")
		_to("roll", 9.5 * s, 0.24)
		_to("pitch", 8.5 * f, 0.24)
		_to("high", Actor.STAND + 0.18, 0.24))
	_at(t + 0.76, func() -> void:
		var home := _home(n, ground())
		var goal := _flat(home) + (_flat(_player + _run * 0.16) - _flat(home)).limit_length(2.6)
		var local := ground().affine_inverse() * goal
		local.x = clampf(local.x * s, 1.9, 5.2) * s
		local.z = clampf(local.z * f, 1.5 + maxf(0.0, absf(local.x) - 2.6) * 0.75, 4.8) * f
		goal = ground() * local
		_spot = _within(n, goal)
		_step(n, _spot + Vector3.UP * Actor.ANKLE, 0.16, 0.0, _stamped.bind(n), "in")
		_to("roll", -4.5 * s, 0.16, "in")
		_to("pitch", -5.0 * f, 0.16, "in")
		# 踏む瞬間に脚が伸び切るように、近い所を踏む時は胴を反対へ逃がす
		var from := ground().basis.inverse() * (_spot - _flat(ground() * Vector3(s * Actor.WX, 0, f * Actor.HIP)))
		var short := clampf(2.55 - Vector2(from.x, from.z).length(), -0.22, 0.80)
		var back := Vector2(from.x, from.z).normalized() * -short
		_to("x", back.x, 0.16, "in")
		_to("z", back.y, 0.16, "in")
		var wide := minf(3.25, Vector2(from.x + back.x * -1.0, from.z + back.y * -1.0).length())
		_to("high", clampf(Actor.ANKLE + sqrt(3.40 * 3.40 - wide * wide), 2.75, 3.62), 0.16, "in"))
	_at(t + 1.02, func() -> void: _to("pile" + n, -0.30, 0.18))
	_at(t + 1.22, func() -> void: _to("pile" + n, 1.12, 0.045, "in"))
	_at(t + 1.26, func() -> void:
		fire.wave(_flat(_foot[n].at), "big", 30.0, true, clip, 1.0)
		fire.sound("pile", 4.0, 0.8)
		fire.sound("blast", -4.0)
		fire.dust.shards(_flat(_foot[n].at), 12)
		_kick("y", 1.6)
		_kick("roll", 22.0 * s)
		_kick("sway", 60.0)
		_lights_to = 1.25 if furious else 1.0)
	if t < 0.9:
		_will(t + 0.92, t + 1.06, "stomp")
		_will(t + 1.26, t + 1.40, "pile")


func _stamped(n: String) -> void:
	fire.wave(_flat(_foot[n].at), "shell", 18.0, false, clip, 0.8)
	fire.sound("stomp")
	_kick("y", -1.6)
	_kick("sway", -40.0)


## 脚が伸び切らずに届く所まで
func _within(n: String, goal: Vector3) -> Vector3:
	var hip := ground() * Vector3(Actor.SIDE[n] * Actor.WX + 0.22 * Actor.SIDE[n], 3.02, Actor.FORE[n] * (Actor.HIP + 0.22))
	var down := hip.y - Actor.ANKLE
	var off := _flat(goal) - _flat(hip)
	# 真下は踏まない。脚を縮めた踏みつけは弱く見えるので、少し外へ伸ばした所へ落とす
	return _flat(hip) + (off.normalized() if off.length() > 0.05 else _flat(ground().basis.x) * Actor.SIDE[n]) * clampf(off.length(), 1.95, sqrt(3.60 * 3.60 - down * down))


# 9 六連ロケット ------------------------------------------------------------------
## 発射器を起こして6発。相手の足元を追って順に落ちる。落ちる間も、本体は次へ動く
func _m_rockets() -> void:
	if mode == "stand":
		_gait = false
	else:
		_speed(0.0, 16.0)
		_turn_to(0.0, 8.0)
	_to("arm", 1.0, 0.36, "back")
	_to("pod", 62.0, 0.50, "back")
	_to("pitch", 9.0, 0.55, "back")      # 砲は立てない(画面の上の文字に重なる)
	_to("el", -1.0, 0.4)
	if mode == "stand":
		_to("high", Actor.STAND - 0.60, 0.55, "back")
		_to("z", -0.30, 0.5)
	fire.sound("servo", 3.0)
	for i in 6:
		var beat := 0.72 + 0.19 * i + (0.10 if i > 2 else 0.0)      # 3発、ひと息、3発
		_at(beat, func() -> void:
			var pod: Transform3D = _actor.part("Pod")
			var from := pod * Vector3(((i % 3) - 1) * 0.277, 0.317 + (i / 3) * 0.33, 0.75)
			var way := pod.basis.z
			var late := 1.45 + 0.13 * i
			var goal: Vector3 = _player + _run * [0.0, 0.55, 1.0, 1.35, 0.5, 1.7][i]
			if i == 3 or i == 5:                # 逃げる先だけでなく、内側の逃げ道にも1発
				goal += (_flat(_root.global_position) - _flat(_player)).normalized() * 2.2
			goal += Vector3(_rng.randf_range(-0.45, 0.45), 0, _rng.randf_range(-0.45, 0.45))
			fire.lob(from, way, goal, late, 22.0, clip)
			fire.muzzle(from, way, 0.45)
			fire.muzzle(from - way * 1.6, -way, 0.55)
			fire.steam.plume(from - way * 1.8, (-way + Vector3.UP * 0.3).normalized(), 0.5)
			fire.sound("rocket")
			# 反動は後ろ脚へ抜ける。1発ごとに尻が沈み、次の発射までに戻りきらず、だんだん深くなる
			_to("pitch", 14.0 + 0.8 * i, 0.05, "out")
			_at_late(0.06, func() -> void: _to("pitch", 5.0 + 1.0 * i, 0.13))
			if mode == "stand":
				_to("high", Actor.STAND - 1.02 - 0.04 * i, 0.05, "out")
				_at_late(0.06, func() -> void: _to("high", Actor.STAND - 0.48 - 0.05 * i, 0.13))
				_to("z", -0.66 - 0.02 * i, 0.05, "out")
				_at_late(0.06, func() -> void: _to("z", -0.24 - 0.02 * i, 0.13))
				for n: String in ["RL", "RR"]:
					fire.dust.dust(_flat(_foot[n].at), 0.4, -_ahead())
			_kick("roll", 24.0 * (1.0 - (i % 3)))
			_kick("sway", -70.0)
			jolts.append([_flat(from), 0.16]))
	_at(2.00, func() -> void:
		_open(0.5, 1.0)
		_to("pod", 0.0, 0.5)
		_to("arm", 0.0, 0.5)
		_relax(0.6))
	_length = 2.30


# 10 跳び杭(後半だけ) --------------------------------------------------------------
## 深く沈んで高く跳び、4本の脚と8本の杭で相手の居た所へ落ちる。刺さって長く動けない
func _m_leap() -> void:
	var t := _on_feet()
	_at(t, func() -> void:
		_gait = false
		_to("high", 2.75, 0.30, "out")
		_to("pitch", 9.0, 0.30, "out")
		_to("z", -0.35, 0.3, "out")
		_at_late(0.31, func() -> void:
			_to("high", 2.02, 0.42, "back")
			_to("pitch", -5.0, 0.42)
			_to("z", 0.10, 0.42))
		for n: String in Actor.LEGS:
			_to("toe" + n, 1.0, 0.4)
			_to("pile" + n, -0.25, 0.5)
		_lights_to = 2.6
		fire.sound("rev", 1.0, 0.7))
	_at(t + 0.35, func() -> void:
		for n: String in Actor.LEGS:
			fire.dust.dust(_flat(_foot[n].at), 0.9, Vector3.ZERO))
	_at(t + 0.80, func() -> void:
		leaps += 1
		var goal := _flat(_player + _run * 0.35)
		var from := ground().origin
		goal = from + (goal - from).limit_length(11.0)
		_spot = goal
		_shadow = goal
		_tween.erase("high")
		_hop = {"t": 0.0, "dur": 0.95, "from": _val.high, "to": Actor.BRACE + 0.05, "peak": 2.9, "land": _crashed}
		_track["fly"] = {"from": from, "to": goal, "t": 0.0, "dur": 0.95, "yaw": _root.rotation.y, "turn": clampf(deg_to_rad(_bearing(_player)), -1.0, 1.0)}
		_to("pitch", 4.0, 0.2, "out")
		_to("el", -1.0, 0.2)
		_at_late(0.35, func() -> void: _to("pitch", -6.0, 0.5))
		for n: String in Actor.LEGS:
			fire.dust.dust(_flat(_foot[n].at), 1.4, Vector3.ZERO)
			_to("toe" + n, 0.2, 0.2)
			_at_late(0.70, func() -> void: _to("toe" + n, 1.0, 0.25))
		_kick("sway", -90.0)
		fire.sound("rush", 2.0, 0.8)
		fire.sound("stomp", -2.0)
		jolts.append([from, 0.5]))
	_will(t + 0.80 + 0.95, t + 0.80 + 1.10, "leap")
	var land := t + 1.75
	_at(land + 0.12, func() -> void: _open(2.15, 1.15))
	for i in 3:
		_at(land + 0.75 + 0.42 * i, func() -> void:
			_to("high", Actor.BRACE + 0.22, 0.14, "out")      # 脚を突っ張って引き抜こうとし、抜けずに沈む
			_at_late(0.15, func() -> void: _to("high", Actor.BRACE - 0.12, 0.16, "in"))
			_kick("pitch", [30.0, -34.0, 38.0][i])
			_kick("roll", [-26.0, 30.0, -20.0][i])
			_kick("y", 0.9)
			_kick("sway", 45.0)
			fire.sound("servo", -1.0))
	_pull(land + 2.05)
	for i in 4:
		var n: String = ["RL", "FR", "RR", "FL"][i]
		_at(land + 2.32 + 0.10 * i, func() -> void: _step(n, _home(n, ground()), 0.30, 0.24, _stepped.bind(n)))
	_at(land + 2.30, func() -> void: _relax(0.7))
	_length = land + 3.0


## 宙にある間の、体の進みと、畳んで伸ばす脚
func _advance_fly(dt: float) -> void:
	if not _track.has("fly"):
		return
	var f: Dictionary = _track.fly
	f.t = minf(float(f.t) + dt, f.dur)
	var u := float(f.t) / float(f.dur)
	var at := (f.from as Vector3).lerp(f.to, u)
	_root.global_position.x = at.x
	_root.global_position.z = at.z
	_root.rotation.y = wrapf(float(f.yaw) + float(f.turn) * _curve(u, "io"), -PI, PI)
	var g := ground()
	var hang: float = float(_val.high)
	for n: String in _foot:
		# 上がる間は垂れた脚を引き寄せ、落ちる前に、下へ突き出して伸ばす
		var tuck := sin(PI * clampf(u * 1.18, 0.0, 1.0))
		var rest := _home(n, g, lerpf(0.0, 0.55, smoothstep(0.35, 1.0, u)))
		var low := Actor.ANKLE + maxf(0.0, hang - Actor.BRACE)
		_foot[n].at = Vector3(rest.x, minf(low + 0.95 * tuck, hang + 0.5), rest.z).lerp(Vector3(g.origin.x, hang, g.origin.z), 0.16 * tuck)
		_foot[n].dur = 0.0
	if u >= 1.0:
		_track.erase("fly")
		_shadow = Vector3.INF
		for n: String in _foot:
			_plant(n, 0.55)


func _crashed() -> void:
	fire.wave(ground().origin, "huge", 40.0, true, clip, 1.4)
	fire.sound("crash", -2.0)
	fire.sound("pile", 5.0, 0.75)
	for n: String in Actor.LEGS:
		_tween.erase("pile" + n)
		_val["pile" + n] = 1.0
		fire.dust.shards(_flat(_foot[n].at), 7)
	_to("high", Actor.BRACE - 0.42, 0.10, "out")
	_at_late(0.14, func() -> void: _to("high", Actor.BRACE - 0.12, 0.6))
	_to("pitch", -6.0, 0.12, "out")
	_kick("y", -3.0)
	_kick("sway", 160.0)
	_lights_to = 1.25


# 11 反動跳び ------------------------------------------------------------------
## 車輪で下がりながら鼻先を伏せ、足元の床へ主砲を撃ち、その反動で後ろへ飛び退く。離れた所から、必ず機関砲か主砲へつなぐ
func _m_recoil() -> void:
	var t := _on_wheels(0.05)
	var shot := t + 1.16
	_at(t, func() -> void:
		_speed(0.0, 24.0)
		# 舞台の外へ飛ばないように、中心から遠い時は斜めに下がる
		var back := -_flat(_player - _root.global_position).normalized()
		var skew := 0.0
		if (_flat(_root.global_position) + back * 12.0).length() > 21.0:
			var a := (_flat(_root.global_position) + back.rotated(Vector3.UP, deg_to_rad(-30.0)) * 12.0).length()
			var b := (_flat(_root.global_position) + back.rotated(Vector3.UP, deg_to_rad(30.0)) * 12.0).length()
			skew = 30.0 if a < b else -30.0
		_face(420.0, t + 0.62, {"skew": skew, "slow": t + 0.46})
		_to("pitch", 6.0, 0.20, "out")
		_to("el", 6.0, 0.24, "out")               # 一度砲を上げてから、床へ下ろす
		_to("tyaw", clampf(skew, -Actor.SWING, Actor.SWING), 0.4)
		_lights_to = 2.6
		fire.sound("latch"))
	_at(t + 0.20, func() -> void:                 # まず、急に後ろへ転がる
		_speed(-7.5, 30.0)
		_to("pitch", -7.0, 0.22, "out")
		fire.sound("squeal", -2.0, 0.8)
		fire.sound("rev", 1.0, 0.85))
	_at(t + 0.54, func() -> void:                 # 転がりながら、砲口を床へ下ろす
		_to("pitch", -24.0, 0.36, "back")
		_to("el", Actor.LOWEST, 0.30, "back")
		fire.sound("servo", 2.0))
	_at(t + 0.80, func() -> void:                 # 撃つ直前、制動して、砲身を前へせり出して止める
		_speed(-1.5, 22.0)
		_to("kick", -0.10, 0.18, "out")
		fire.sound("latch", 3.0, 1.15))
	_hold_at = shot - 0.10
	_at(shot, _blast_off)
	_will(shot, shot + 0.14, "blast")
	_length = shot + 9.0


## 砲口が火を噴く → 砲身が下がる → 砲塔と胴がのけぞる → 車輪が床を離れる、の順に伝わる
func _blast_off() -> void:
	_silent = 0.0
	_spun = 0                                # 撃つ前によろけた時は、次の張り付きでまた出す
	var m := _muzzle()
	var way := m.basis.z
	var spot := _floor_spot()
	fire.muzzle(m.origin, way, 1.6)
	fire.sound("cannon", 1.0, 0.92)
	fire.wave(spot, "big", 30.0, true, clip, 1.0)
	fire.dust.collapse(spot, Vector2(1.3, 1.3))
	fire.dust.shards(spot, 10)
	_to("kick", 1.0, 0.05, "out")
	_at_late(0.30, func() -> void: _to("kick", 0.0, 0.75))
	# 砲口を床へ向けたまま火と爆発を見せてから、のけぞる
	_at_late(0.07, func() -> void:
		_to("pitch", 6.0, 0.10, "out")
		_to("z", -0.75, 0.10, "out")
		_kick("sway", -230.0))
	jolts.append([_flat(m.origin), 0.8])
	_at_late(0.12, func() -> void:
		leaps += 1
		speed = -11.5
		_speed(-11.5, 60.0)
		_turn_to(0.0, 30.0)
		_bound = {"t": 0.0, "dur": 0.66, "peak": 1.75}
		_to("pitch", 17.0, 0.20, "out")           # 前が先に持ち上がり、尻から流れて飛ぶ
		_at_late(0.24, func() -> void: _to("pitch", 2.0, 0.40))
		_to("z", 0.0, 0.5)
		_to("el", 3.0, 0.5)
		for side: float in [-1.0, 1.0]:
			fire.dust.dust(ground() * Vector3(side * Actor.WX, 0, 0.6), 1.5, _ahead())
		fire.sound("rush", 1.0, 0.8))


## 砲口の先の床
func _floor_spot() -> Vector3:
	var m := _muzzle()
	var way := m.basis.z
	return _flat(m.origin + way * clampf((m.origin.y - 0.05) / maxf(0.12, -way.y), 0.0, 1.6))


func _advance_bound(dt: float) -> void:
	if id == 11 and phase == "attack" and _bound.is_empty() and _strikes.size() > 0 and clip_time < float(_strikes[0].t):
		_spot = _floor_spot()
	if _bound.is_empty():
		return
	_bound.t = minf(float(_bound.t) + dt, _bound.dur)
	var u := float(_bound.t) / float(_bound.dur)
	_val.lift = 4.0 * float(_bound.peak) * u * (1.0 - u)
	if u < 1.0:
		return
	_bound = {}
	_val.lift = 0.0
	if phase == "attack" and id == 11:
		_come_down()


## 着地。車輪が沈み、尻を落として滑り、弾を込めながら止まる。滑り終わりが短い隙
func _come_down() -> void:
	_touch_down()
	_touch_down()
	_speed(0.0, 15.0)
	speed = -8.0
	_crush = {"way": -1.0, "damage": 20.0, "hit": false, "fade": 0.40}
	_to("pitch", -9.0, 0.14, "out")
	_at_late(0.15, func() -> void: _to("pitch", 6.0, 0.26))
	_at_late(0.44, func() -> void: _to("pitch", 0.0, 0.36))
	_kick("pitch", -40.0)
	_kick("sway", 170.0)
	fire.sound("squeal", 2.0, 0.85)
	jolts.append([_flat(_root.global_position), 0.6])
	_reload(clip_time - 0.10)
	_sort()
	_at_late(0.30, func() -> void:
		_open(0.95, 1.15)
		_lights_to = 1.25 if furious else 1.0
		_vent(0.8))
	var r := _rng.randf()
	_chain = 5 if r < 0.55 and _away() > 7.5 else (7 if furious and r > 0.75 else 6)      # 近くまで追われていたら、掃射では外れる
	_length = clip_time + 1.18


# --- 車輪の当たり --------------------------------------------------------------

func _advance_crush(dt: float, player: Vector3) -> void:
	if _crush.is_empty():
		return
	if _crush.has("fade"):
		_crush.fade = float(_crush.fade) - dt
		if float(_crush.fade) <= 0.0:
			_crush = {}
			return
	if _crush.hit or player.y > 1.6:
		return
	var p := ground().affine_inverse() * _flat(player)
	var touched := false
	if _crush.has("round"):
		touched = absf(_yaw_rate) > 3.0 and Vector2(p.x, p.z).length() < REACH
	else:
		touched = absf(speed) > 3.0 and absf(p.x) < WIDE + Fire.RADIUS and absf(p.z) < LONG + Fire.RADIUS
	if not touched:
		return
	_crush.hit = true
	# 機体から見て外側へ。走っている時は、進む向きも足す
	var out := _flat(player - _root.global_position).normalized()
	var way := out
	if not _crush.has("round"):                 # 走る車輪は、横の外側へ跳ね飛ばす。前へ飛ばすと、また下に入る
		way = ground().basis.x * (signf(p.x) if absf(p.x) > 0.02 else 1.0) + _ahead() * signf(speed) * 0.35
	fire.hit(_crush.damage, way, true, clip)
	fire.dust.dust(_flat(player), 1.2, way.normalized())
	fire.sound("crush", 0.0, 0.9)
	jolts.append([_flat(player), 0.9])
	_kick("pitch", 12.0)


## 戦場から: 今の一撃で相手が吹っ飛んだ
func blown(seconds: float) -> void:
	_down_for = seconds + 0.55


# --- 選ぶ --------------------------------------------------------------------

## 貼り付かれたか。独楽回りを2回見せた後は、待たずに見切る
func _clung() -> bool:
	return _near > (Tuning.patience if _spun < 2 else 0.8) and _gap(_player) < 2.8

func _lost() -> int:
	return 2 - int(_whole.L) - int(_whole.R)


func _choices() -> Array:
	var turn := _bearing(_player)
	var off := absf(turn)
	var gap := _gap(_player)
	var far := _away()
	var side := "L" if turn >= 0.0 else "R"
	var out: Array = []
	if mode == "wheel":
		if _left > 0:
			if gap < 3.4:
				out.append([3, 0.5, side])
				out.append([4, 0.9 if off > 96.0 else 0.35, ""])
			out.append([2, 1.2 if furious else 0.9, ""])
			if gap > 2.4:
				out.append([5, 1.8, side])
				out.append([9, 0.4, ""])
			return out
		# 車輪の番の終わり。轢いて抜けるか、離れていれば、その場で杭を打って撃つ
		out.append([1, 1.6, ""])
		if far > 8.0:
			out.append([6, 1.2, ""])
			out.append([7, 0.9 if furious else 0.4, ""])
		elif gap < 2.5:
			out.append([4, 0.7, ""])
		return out
	# 杭の姿
	if _left <= 0:
		# 車輪へ。貼り付かれていれば、はがす技から始める
		if gap < 3.2:
			out.append([3, 1.3, side])
			out.append([4, 1.4 if off > 96.0 else 0.6, ""])
			out.append([1, 1.0, ""])
		else:
			out.append([1, 0.8, ""])
			out.append([5, 0.9, side])
		out.append([2, 1.0, ""])
		return out
	if far > 6.2 and off < 50.0:
		out.append([6, 1.7, ""])
		out.append([7, 1.5 if furious else 0.8, ""])
	elif gap > 1.2 and off < 70.0 and _silent > 10.0:          # 自走砲なので、主砲を長く黙らせない
		out.append([6, minf(4.0, (_silent - 10.0) * 0.35), ""])
	if gap > 3.0:
		out.append([9, 1.0, ""])
	if gap < 3.4:
		out.append([8, 1.5, ""])
		out.append([4, 1.2 if off > 110.0 else 0.35, ""])
		out.append([9, 0.5, ""])
		out.append([1, 0.5, ""])
	if far > 14.0:                    # 遠くへ逃げる相手は、転がって追う
		out.append([1, 1.6, ""])
		out.append([2, 1.6, ""])
	if furious and far > 4.0 and far < 13.0:
		out.append([10, 0.95, ""])
	return out


func _choose() -> bool:
	var bag := _choices()
	var total := 0.0
	for c: Array in bag:
		var w := float(c[1])
		if not _recent.is_empty() and _recent[0] == c[0]:
			w = 0.0 if bag.size() > 1 else 0.4
		elif c[0] in _recent:
			w *= 0.4
		c[1] = w
		total += w
	if total <= 0.0:
		return false
	var roll := _rng.randf() * total
	for c: Array in bag:
		roll -= float(c[1])
		if roll <= 0.0 and float(c[1]) > 0.0:
			_pick(c[0], c[2])
			return true
	return false


## 姿が変わる技なら、次の姿で出す数を決め直す
func _pick(n: int, side: String) -> void:
	var was := mode
	_begin(n, side)
	if was == "stand" and n == 4:             # 下がって脚を開くだけ。立つ番が続く
		return
	if was == "stand" and n in WHEEL_MOVES:
		_left = _rng.randi_range(1, 2)
	if n == 1 or (was == "wheel" and n in [4, 6, 7, 8, 10]):
		_left = _rng.randi_range(2, 3) + 1          # この技が終わると立っている


# --- 時計 --------------------------------------------------------------------

const FROM := 26.0                 # 登場で転がって来る距離


func lie_in_wait() -> void:
	phase = "wait"
	mode = "wheel"
	_fold = {"u": 1.0, "closing": true}
	_val.high = Actor.WHEEL
	_lights = 0.0
	_lights_to = 0.0
	_shine(0.0)
	_root.global_position -= _ahead() * FROM
	_pose()


## 遠くから転がって来て、横滑りで向き直り、脚を開いて立つ
func begin() -> void:
	if phase not in ["stopped", "wait"]:
		return
	phase = "entry"
	fire.se.active = true
	clip = "登場"
	clip_time = 0.0
	_clear_plan()
	_lights_to = 1.6
	speed = 15.0
	_speed(15.0, 30.0)
	_to("pitch", -3.0, 0.3)
	_at(0.02, func() -> void: fire.sound("rush", -4.0))
	_at(FROM / 15.0 - 0.32, func() -> void:
		_speed(4.0, 26.0)
		_to("pitch", -10.0, 0.2, "out")
		fire.sound("squeal"))
	var land := _spread_at(FROM / 15.0 + 0.10, 10.0)
	_at(land + 0.75, func() -> void:
		_to("el", 16.0, 0.4, "back")
		_to("arm", 1.0, 0.4, "back")
		_to("pod", 30.0, 0.4, "back")
		_to("pitch", 5.0, 0.4)
		fire.sound("load")
		_vent(1.0))
	_at(land + 1.35, func() -> void:
		_lights_to = 1.0
		_relax(0.6))
	_length = land + 1.75


func arriving() -> bool:
	return phase in ["wait", "stopped"] or phase == "entry" and clip_time < 1.6


## 当たりが間近か。斬っている間の払いも、横蹴りや派生に取られず回避になる
func pressing() -> bool:
	for a in alerts:
		if float(a.eta) < 1.4:
			return true
	return false


## ボスの攻撃が来ているか。構え始めから、最後の当たりと、撃った弾が消えるまで(scripts/boss_threat.gd が聞く)。
## 攻撃の後に歩いてからの払いは、この間は必ず回避になる
func menacing() -> bool:
	if _over or phase != "attack":
		return fire.inbound()
	return not alerts.is_empty() or clip_time < 0.05 or id == 9 and clip_time < 2.0 or fire.inbound()


## 立った機体の懐に、自機がいる
func standing_close() -> bool:
	return mode != "wheel" and phase in ["idle", "attack", "hurt"] and _gap(_player) < 3.0


## カメラ eye から自機の胸 chest への線が、脚か砲身からどれだけ離れているか(m)。0 より小さければ隠れている
func veil(eye: Vector3, chest: Vector3) -> float:
	if mode == "wheel" or phase not in ["idle", "attack", "hurt"]:
		return 9.0
	var near := chest.lerp(eye, 0.05)
	var room := 9.0
	for n: String in _foot:
		var hip := _actor.part("Thigh_" + n).origin
		var knee := _actor.part("Shin_" + n).origin
		var foot := _actor.part("Foot_" + n).origin
		room = minf(room, minf(_apart(eye, near, hip, knee), _apart(eye, near, knee, foot)) - 0.55)
	var gun := _muzzle()
	return minf(room, _apart(eye, near, gun.origin, gun.origin - gun.basis.z.normalized() * 4.0) - 0.34)


static func _apart(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> float:
	var q := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	return q[0].distance_to(q[1])


## 速く大きく動いていて、カメラを引いておきたい間
func lunging() -> bool:
	return phase in ["wait", "entry", "fall"] or phase == "attack" and (id in [1, 2, 3, 4, 10] or id == 11 and _chain == 0) or mode in ["tuck", "spread"]


func open_rate(from: Vector3) -> float:
	var rate := slack_rate if slack > 0.0 else 1.0
	var off := absf(_bearing(from))
	if mode == "wheel" and slack <= 0.0:
		rate *= Tuning.armour          # 回っている車輪は、斬っても浅い
	elif off > 48.0 and off < 132.0:
		rate = maxf(rate, Tuning.axle)     # 横の車軸が弱い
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


## 履帯が切れた、よろけた
func interrupt(left: bool, right: bool) -> void:
	if phase in ["fall", "stopped"]:
		return
	var gone := ""
	for s: String in ["L", "R"]:
		if _whole[s] and not (left if s == "L" else right):
			gone = s
			_whole[s] = false
			_actor.lose_track(s)
	var aloft := _bound
	var lift := float(_val.lift)
	var flying := _track.has("fly")
	var fly: Dictionary = _track.get("fly", {})
	chase.drop()
	_lights_to = 1.25 if furious else 1.0
	_clear_plan()
	_burn_out(0.0, 0.0)
	_slip = Vector3.ZERO
	_gait = false
	id = 0
	phase = "hurt"
	clip = "履帯切れ" if gone != "" else "よろけ"
	clip_time = 0.0
	_lights = 0.35
	_turn_to(0.0, 14.0)
	_speed(0.0, 16.0)
	if gone != "":
		var at := ground() * Vector3(Actor.WX * (1.0 if gone == "L" else -1.0), 0.8, 0.0)
		fire.dust.shatter(at, _ahead() * 0.4 + ground().basis.x * (1.0 if gone == "L" else -1.0))
		fire.sound("spark", 2.0, 0.85)
	var t := 0.0
	if flying:                                 # 宙で崩れたら、当たりを消してそのまま落ちる
		_track["fly"] = fly
		_hop["land"] = func() -> void: _feet_down(1.2)
		t = float(_hop.dur) - float(_hop.t) + 0.05
	elif not aloft.is_empty():
		_bound = aloft
		_val.lift = lift
		t = float(aloft.dur) - float(aloft.t) + 0.05
	elif mode == "tuck":
		t = TUCK - float(_shift.get("t", 0.0)) + 0.06
	if mode in ["wheel", "tuck"]:
		t = _spread_at(t + 0.16) + 0.05
	elif mode == "spread":
		t = SPREAD - float(_shift.get("t", 0.0)) + 0.05
	_kick("roll", 40.0 * (1.0 if _rng.randf() < 0.5 else -1.0))
	_kick("sway", 120.0)
	fire.sound("stomp", -5.0)
	if gone != "":
		_topple(t + 0.05)
		_at(t + 0.05, func() -> void: _open(1.8, 1.3))
		_length = t + 2.1
	else:
		_at(t, func() -> void:
			var way := 1.0 if _bearing(_player) >= 0.0 else -1.0     # 斬られた側と反対へ、膝が抜けて大きく傾く
			_to("pitch", 8.0, 0.16, "out")
			_to("roll", 9.0 * way, 0.20, "out")
			_to("yaw", -7.0 * way, 0.20, "out")
			_to("tyaw", -16.0 * way, 0.26, "out")
			_to("high", 2.72, 0.24, "out")
			_to("z", -0.40, 0.2, "out")
			_to("x", -0.45 * way, 0.2, "out")
			_at_late(0.26, func() -> void:
				_to("pitch", -5.0, 0.22)
				_to("roll", -4.0 * way, 0.24)
				_to("high", 2.95, 0.24))
			fire.dust.thud(ground() * Vector3(-3.2 * way, 0, 0), 1.0)
			for n: String in Actor.LEGS:
				_to("pile" + n, 0.0, 0.2)
				_to("toe" + n, 0.0, 0.3)
				if (_foot[n].at as Vector3).y > Actor.ANKLE + 0.05 or _flat(_foot[n].at).distance_to(_flat(_home(n, ground()))) > 0.5:
					_step(n, _home(n, ground()), 0.26, 0.10, _stepped.bind(n), "in"))
		_at(t + 0.62, func() -> void: _relax(0.55))
		_length = t + 1.2
	_left = maxi(_left, 1)
	_sort()


## 撃破。倒した時の姿のまま壊れる。脚の時は脚のまま崩れ、車輪の時は片方の車輪が外れて転がり、もう片方は車輪のまま残る。
## 畳む途中と開く途中は、近い方の姿へ寄せてから壊れる
func fall() -> void:
	interrupt(_whole.L, _whole.R)
	var fly: Dictionary = _track.get("fly", {})
	var hop := _hop if not fly.is_empty() else {}
	var aloft := _bound
	var lift := float(_val.lift)
	_clear_plan()
	phase = "fall"
	_dying = true
	clip = "撃破"
	_length = 99.0
	_lights = 1.8
	_lights_to = 0.0
	fire.clear()
	fire.sound("crash")
	var t := 0.0
	if not fly.is_empty():                       # 宙で倒れたら、そのまま落ちてから崩れる
		_track["fly"] = fly
		_hop = hop
		t = float(fly.dur) - float(fly.t) + 0.02
	elif not aloft.is_empty():
		_bound = aloft
		_val.lift = lift
		t = float(aloft.dur) - float(aloft.t) + 0.02
		_at(t, _touch_down)
	else:
		t = _nearest_shape()
	var near := "L" if _bearing(_player) > 0.0 else "R"        # 自機のいる側。壊れる所がよく見える
	var wheels := mode == "wheel" or mode == "tuck" and not _shift.has("back") or mode == "spread" and _shift.has("back")
	if wheels and _flat(ground() * Vector3(Actor.WX if near == "L" else -Actor.WX, 0, 0) - _player).length() < 2.5:
		near = "R" if near == "L" else "L"                     # 自機がその車輪のすぐ横にいる時は、当たって見えるので反対側
	_fall_from = t
	_wreck.fire = fire
	if wheels:
		_fall_on_wheels(t, near)
	else:
		_fall_on_legs(t, near)
	_sort()


## 畳む途中か開く途中なら、近い方の姿へ寄せる。寄せ終わるまでの秒を返す
func _nearest_shape() -> float:
	if _shift.is_empty():
		return 0.0
	var gone := float(_shift.t)
	var left := float(_shift.dur) - gone
	if gone >= left:
		return left + 0.02
	_shift["back"] = true
	_hop = {"t": 0.0, "dur": maxf(gone, 0.05), "from": float(_actor.hull.high), "to": 2.9 if mode == "tuck" else Actor.WHEEL, "peak": 0.10}
	return gone + 0.02


## 脚の姿。自機側の前脚の膝が壊れて外へ抜け、もう片方の前脚も折れて鼻先が落ちる。砲身がもげ、機関部が爆ぜ、残る脚も力を失って外へ滑り、胴が腹から落ちる
func _fall_on_legs(t: float, near: String) -> void:
	var far := "R" if near == "L" else "L"
	var g := 1.0 if near == "L" else -1.0
	_burst_at = t + 1.93
	_fall_long = 5.4
	_slipped = "F" + near
	_at(t, func() -> void:
		_gait = false
		_speed(0.0, 16.0)
		_to("pitch", 9.0, 0.18, "out")
		_to("roll", 7.0 * g, 0.18, "out")
		_to("tyaw", -14.0 * g, 0.3, "out")
		for n: String in Actor.LEGS:
			_to("pile" + n, 0.0, 0.3))
	_at(t + 0.18, func() -> void:             # 膝が壊れ、前脚が外へ滑って抜ける
		_tween.erase("high")
		_step("F" + near, _home("F" + near, ground(), 1.0) + ground().basis * Vector3(0.75 * g, 0.14, 0.35), 0.44, 0.0, Callable(), "in")
		var knee := "Shin_F" + near
		fire.ruin.tear(func() -> Transform3D: return Transform3D(ground().basis, _actor.part(knee).origin + ground().basis * Vector3(0.05 * g, -0.05, 0.62)), 0.34, true)
		_to("limpF" + near, 1.0, 0.44, "in")
		_to("pitch", -13.0, 0.46, "in")
		_to("roll", -13.0 * g, 0.46, "in")
		_to("yaw", -9.0 * g, 0.46, "in")
		_to("high", 2.45, 0.46, "in")
		_to("el", -3.0, 0.4)
		_to("tyaw", -17.0 * g, 0.4)
		fire.sound("break", -3.0, 0.80)
		fire.dust.shatter(_actor.part(knee).origin, ground().basis.x * g))
	_at(t + 0.66, func() -> void:             # 耐えかけて一度止まる
		fire.sound("stomp")
		fire.dust.thud(_foot["F" + near].at, 1.4)
		_kick("pitch", 34.0)
		_kick("sway", 160.0)
		jolts.append([_flat(_root.global_position), 0.6]))
	_at(t + 0.96, func() -> void:             # もう片方の前脚も、膝から折れる
		fire.sound("break", -4.0, 1.13)
		_step("F" + far, _home("F" + far, ground(), 0.9) + ground().basis * Vector3(-0.35 * -g, 0.0, 0.5), 0.30, 0.0, Callable(), "in")
		_to("pitch", -27.0, 0.32, "in")
		_to("roll", -8.0 * g, 0.32, "in")
		_to("high", 1.88, 0.32, "in")
		_to("el", -4.5, 0.32, "in"))
	_at(t + 1.28, _lose_gun.bind(-g))
	_at(t + 1.93, func() -> void:             # 機関部が爆ぜ、残る脚も力を失って外へ滑り、胴が腹から落ちる
		_blow_up()
		for one: Array in [["R" + near, 0.0], ["F" + far, 0.06], ["R" + far, 0.20]]:      # 残る脚も、少しずつ遅れて外へ抜け、伸び切って床に寝る
			var n: String = one[0]
			_at_late(one[1], func() -> void:
				_step(n, _home(n, ground(), 1.0) + ground().basis * Vector3(1.5 * Actor.SIDE[n], 0.10, 0.9 * Actor.FORE[n]), 0.42, 0.0, Callable(), "in")
				_to("limp" + n, 0.8, 0.42, "in")
				_to("toe" + n, 0.0, 0.3))
			_at_late(float(one[1]) + 0.42, func() -> void: fire.dust.thud(_actor.part("Shin_" + n).origin, 1.1))
		_at_late(0.10, func() -> void:
			_to("pitch", -13.0, 0.36, "in")
			_to("roll", -3.0 * g, 0.36, "in")
			_to("tyaw", 17.0 * g, 0.5, "in")
			_to("high", 1.2, 0.36, "in")))
	_at(t + 2.39, func() -> void:
		fire.sound("crash", 0.0, 0.7)
		fire.sound("stomp", 2.0, 0.75)
		fire.dust.collapse(ground() * Vector3(1.3, 0.0, -0.4), Vector2(1.8, 2.8))
		fire.dust.collapse(ground() * Vector3(-1.3, 0.0, -0.4), Vector2(1.8, 2.8))
		_kick("pitch", 30.0)
		_kick("roll", 34.0 * g)
		_kick("sway", 240.0)
		jolts.append([_flat(_root.global_position), 1.2]))
	_smoke(t)


## 車輪の姿。二輪で立っていた力が消え、制動しながら鼻先と砲口が床を突いて、砲身がもげる。
## 機関部が爆ぜ、自機側の車輪が車軸から外れて転がって行く。支えの無くなった側へ胴が落ち、残った車輪に引かれて床をこする
func _fall_on_wheels(t: float, near: String) -> void:
	var g := 1.0 if near == "L" else -1.0
	_burst_at = t + 1.62
	_fall_long = 5.6
	_at(t, func() -> void:
		_speed(clampf(speed, -2.4, 2.4), 15.0)
		_turn_to(clampf(_yaw_rate, -0.6, 0.6), 14.0)
		_to("pitch", 8.0, 0.22, "out")            # 暴れて前が浮く
		_to("yaw", 6.0 * g, 0.22, "out")
		_to("tyaw", -12.0 * g, 0.4, "out")
		_to("arm", 0.0, 0.3)
		_burn_out(260.0, -260.0)
		fire.sound("squeal", 1.0, 0.75))
	_at(t + 0.26, func() -> void:             # つり合いを失い、車軸を中心に鼻先が落ちて行く
		_burn_out(0.0, 0.0)
		_to("yaw", -4.0 * g, 0.55)
		_to("pitch", -27.5, 0.62, "in")
		_to("el", -8.0, 0.60, "in"))
	_at(t + 0.88, func() -> void:
		_speed(clampf(speed, -1.2, 1.2), 9.0)
		_lose_gun(-g)
		_at_late(0.06, func() -> void: _to("pitch", -35.0, 0.34)))      # つっかえていた砲身が無くなり、鼻先がさらに落ちる
	_at(t + 1.62, func() -> void:             # 機関部が爆ぜ、車輪が車軸から外れて飛ぶ
		_blow_up()
		var hub := _actor.part("Hub_" + near)
		fire.sound("break", -4.0, 0.81)
		var out := (ground().basis.x * g).normalized()
		fire.muzzle(hub.origin - out * 0.9, out, 1.3)
		fire.ruin.tear(func() -> Transform3D: return ground() * _actor.body_frame() * Transform3D(Basis(Vector3.UP, g * PI * 0.5), Vector3(1.32 * g, 0, 0)), 0.55, true)
		var way := _clear_way(hub.origin, out)
		# 画面の横へ離れて行く向きの時は、弱く転がして、倒れる所まで画面に残す
		var wide := absf((_flat(hub.origin + way * 4.4) - _flat(_player)).cross((_flat(_root.global_position) - _flat(_player)).normalized()).y)
		_wreck.throw_wheel("Hub_" + near, hub, way, out, deg_to_rad(float(_spin[near])), clampf(3.4 / maxf(wide, 0.1), 0.6, 1.0))
		_bare_side = near
		speed = 1.3 * signf(speed) if absf(speed) > 0.2 else 0.9        # 残った車輪に押され、床をこすって少し回る
		_speed(0.0, 1.5)
		_yaw_rate = 0.34 * g
		_turn_to(0.0, 0.42)
		_at_late(0.10, func() -> void:            # 支えの無くなった側へ、胴が落ちる
			_to("pitch", -17.0, 0.46, "in")
			_to("roll", -27.0 * g, 0.46, "in")))
	_at(t + 2.14, func() -> void:
		var down := ground() * Vector3(1.5 * g, 0.0, 0.6)
		fire.sound("stomp", 0.0, 0.8)
		fire.sound("squeal", 0.0, 0.6)
		fire.dust.collapse(down, Vector2(1.6, 2.2))
		_kick("roll", 46.0 * g)
		_kick("sway", 190.0)
		jolts.append([_flat(_root.global_position), 0.9]))
	for i in 5:                               # 胴の角が床をこする火花
		_at(t + 2.18 + 0.09 * i, func() -> void:
			fire.ruin.burst(ground() * Vector3(1.25 * g, 0.06, 1.7), -_ahead() * signf(speed + 0.001), 6 - i))
	_smoke(t - 0.3)


## 鼻先と砲口が床を突き、砲身が付け根からもげる。away 砲身が転がる側
func _lose_gun(away: float) -> void:
	var tip := _flat(_muzzle().origin)
	fire.sound("crash", -3.0, 0.85)
	fire.sound("tear")
	fire.dust.collapse(ground() * Vector3(0, 0, 1.6), Vector2(2.6, 1.8))
	fire.dust.shatter(tip, _ahead())
	fire.dust.thud(tip, 1.3)
	fire.ruin.tear(func() -> Transform3D: return ground() * _actor.gun_frame() * Transform3D(Basis(), Vector3(0, 0, 1.95)), 0.42, true)
	_wreck.drop_tube("Barrel", _actor.part("Barrel"), ground().basis.x * away)
	fire.muzzle(ground() * _actor.gun_frame() * Vector3(0, 0, 1.5), ground().basis * _actor.gun_frame().basis.z, 0.9)
	_at_late(0.05, func() -> void: _to("el", 5.0, 0.16, "out"))      # 重い砲身を失った根元が跳ね上がり、垂れる
	_at_late(0.40, func() -> void: _to("el", -9.0, 0.45, "in"))
	_kick("pitch", 62.0)
	_kick("roll", -30.0 * away)
	_kick("sway", 260.0)
	_to("arm", -0.15, 0.35, "in")
	_to("pod", -26.0, 0.35, "in")
	jolts.append([_flat(_root.global_position), 1.0])


## 機関部が爆ぜる
func _blow_up() -> void:
	var body := ground() * _actor.body_frame()
	var at := body * Vector3(0.2, 0.7, -2.2)
	fire.muzzle(at, (body.basis * Vector3(0.15, 0.7, -1.0)).normalized(), 1.7)
	fire.dust.shatter(at, -_ahead())
	fire.sound("death", 0.0, 0.94 if mode == "wheel" else 1.02)
	_kick("pitch", -46.0)
	_kick("y", 2.4)
	_kick("sway", -200.0)
	_lights = 2.2
	jolts.append([_flat(_root.global_position), 0.8])


func _smoke(t: float) -> void:
	_at(_burst_at - 1.10, func() -> void: fire.sound("steam", -1.0, 0.68))
	_at(_burst_at + 1.25, func() -> void: fire.sound("off"))
	for i in 9:
		_at(maxf(0.0, t + 0.70 + 0.14 * i), func() -> void:
			var body := ground() * _actor.body_frame()
			fire.soot.plume(body * Vector3(0.38, 1.0, -2.2), Vector3(0.12, 1.0, -0.1).normalized(), 0.7))
	for i in 34:
		_at(t + 1.96 + 0.13 * i, func() -> void:
			var body := ground() * _actor.body_frame()
			fire.soot.plume(body * Vector3(0.25, 0.9, -2.2), Vector3(0.12, 1.0, -0.1).normalized(), 2.0))


## 外れた車輪の行き先。機体から斜め外へ開いて、自機から離れて行く方(まっすぐ後ろだと、機体の陰に隠れて見えない)。
## カメラは自機の後ろから機体を見るので、その線から横へ離れすぎる向きは選ばない(画面の外へ出る)
func _clear_way(from: Vector3, out: Vector3) -> Vector3:
	var best := _ahead()
	var most := -INF
	var look := (_flat(_root.global_position) - _flat(_player)).normalized()
	for way: Vector3 in [_ahead(), -_ahead()]:
		for turn: float in [0.15, 0.35, 0.6, 0.9]:
			var w := (way + out * turn).normalized()
			var room := 5.0
			for i in 10:
				room = minf(room, _flat(from + w * (0.5 + 0.5 * i) - _player).length())
			room -= maxf(0.0, 3.3 - room) * 4.0            # 自機に当たって見える向きは選ばない
			var end := _flat(from + w * 4.4 - _player)
			var wide := absf(end.cross(look).y)
			room -= maxf(0.0, wide - 3.2) * 1.2 + maxf(0.0, 1.9 - wide) * 1.2 + maxf(0.0, 2.0 - end.dot(look)) * 0.8
			if room > most:
				most = room
				best = w
	return best


var _dying := false
var _sag := 0.0                    # 届かない足のために、胴を下げている高さ
var _tick := 1.0 / 60.0
var _fall_from := 0.0
var _wreck := Wreck.new()
var _slipped := "FL"               # 撃破で膝の壊れた前脚
var _bare_side := ""               # 撃破で車輪が外れた側
var _burst_at := 0.0               # 撃破で機関部が爆ぜる時
var _fall_long := 5.4


## 撃破の時に、画面に入れておく点
func wreck_points() -> PackedVector3Array:
	var out := _wreck.points()
	if _dying and _wreck.wheel.is_empty() and mode == "stand":      # 抜けた前脚の先まで見せる
		for n: String in [_slipped, "FR" if _slipped == "FL" else "FL"]:
			out.append(_flat(_foot[n].at) + Vector3.UP * 0.6)
	return out


func fall_time() -> float:
	return _fall_long + _fall_from


## 自機が倒れた後。今の技を終えたら、砲を下ろして見下ろす
func stand_down() -> void:
	_over = true
	if phase == "idle":
		_speed(0.0, 10.0)
		_turn_to(0.0, 6.0)


func stop() -> void:
	phase = "stopped"
	fire.se.clear()
	fire.clear()


func advance(dt: float, player: Vector3, stunned: bool) -> void:
	if dt <= 0.0 or phase in ["stopped"]:
		return
	if phase == "wait":
		_pose()
		return
	_clock += dt
	_tick = dt
	if _player_last.is_finite():
		var run := _flat(player - _player_last) / dt
		_run = _run.lerp(run.limit_length(5.0), 1.0 - exp(-dt * 9.0))
	_player_last = player
	_player = player
	var gap := _gap(player)
	fire.se.listen(dt, gap)
	_silent += dt
	_near = _near + dt if gap < 2.4 and phase in ["idle", "attack"] else maxf(0.0, _near - dt * 1.5)
	var pace := Tuning.tempo * (Tuning.fury_tempo if furious else 1.0) if phase == "attack" else 1.0
	slack = maxf(0.0, slack - dt)
	_down_for = maxf(0.0, _down_for - dt)
	chase.tick(dt)
	if phase == "attack" and mode in ["stand", "wheel"] and _shift.is_empty() and _hop.is_empty() and _bound.is_empty() and _bullets.is_empty() and _crush.is_empty() and not _skid and absf(speed) < 1.5 and chase.spent(_strikes, clip_time):
		_cut()
	match phase:
		"idle":
			_think(dt, stunned)
		"attack", "entry", "hurt", "fall":
			if not (stunned and phase == "attack"):
				_play(dt * pace)
	_aim(dt)
	_advance_values(dt * pace)
	_advance_springs(dt)
	_advance_drive(dt * pace)
	_advance_shift(dt * pace)
	_advance_bound(dt * pace)
	_advance_gait(dt)
	_advance_feet(dt * pace)
	_advance_fly(dt * pace)
	_advance_shove(dt)
	if phase == "attack":
		_advance_return()
	var up := 0.0
	if phase == "attack" and id == 10 and clip_time > 0.15 and (_strikes.is_empty() or clip_time < float(_strikes[0].t) - 0.25):
		up = 2.1
	elif phase == "attack" and id == 11 and (_strikes.is_empty() or clip_time > float(_strikes[0].t) - 0.25) and _chain == 0:
		up = 1.3
	if mode == "tuck" or phase == "attack" and mode == "stand" and id in WHEEL_MOVES:
		up = maxf(up, 0.9)
	rise = move_toward(rise, up, (5.0 if up > rise else 2.5) * dt)
	_advance_case(dt)
	if _dying:
		_wreck.advance(dt, _actor.torn)
	_pose()
	if phase != "fall":
		_advance_bullets(dt, player)
		_advance_crush(dt, player)
	fire.home = _root.global_position
	fire.advance(dt, player)
	_look_around(dt)
	_drive_sound(dt)
	_foresee()


## 変形、空転、横滑り、照準の実測値を機関音に渡す。宙では接地音を切る。
func _drive_sound(dt: float) -> void:
	var powered := not _dying or clip_time < _burst_at
	var rolling := 0.0
	var slip := 0.0
	if _hop.is_empty() and _bound.is_empty():
		if mode == "wheel":
			rolling = (absf(speed) + absf(_yaw_rate) * Actor.WX) / RUSH
			slip = maxf(absf(float(_burn.L)), absf(float(_burn.R))) / 900.0
			slip = maxf(slip, _slip.length() / 6.0)
		elif _skid:
			slip = (absf(speed) + _slip.length()) / 7.0
	if not _wreck.wheel.is_empty() and _wreck.wheel.hit > 0 and not _wreck.wheel.down:
		var v: Vector3 = _wreck.wheel.v
		rolling = maxf(rolling, Vector2(v.x, v.z).length() / 6.0)
	var pumping := not _shift.is_empty() or (mode == "stand" and _swinging()) or _tween.has("high") or _tween.has("ram") or _tween.has("kick")
	var angles := Vector3(_val.tyaw, _val.el, _val.pod)
	fire.se.machinery(dt, powered, furious, minf(rolling, 1.0), minf(slip, 1.0), pumping, angles)


## 技の列を進める。撃つ直前、走り出す直前の止めだけ、毎回少し長さが変わる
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
		_speed(0.0, 10.0)
		_turn_to(0.0, 6.0)
		return
	_wait -= dt
	_stand += dt
	if chase.on and _pursue(dt):
		return
	if mode == "wheel":
		_cruise(dt)
	elif mode == "stand":
		var turn := _bearing(_player)
		var far := _away()
		var want := 0.0
		if far > 13.0:
			want = WALK
		elif far < 8.0 and absf(turn) < 60.0:
			want = -WALK * 0.7
		_speed(want * (0.35 if absf(turn) > 55.0 else 1.0), 1.6)
		var rate := deg_to_rad(TURN * (1.2 if furious else 1.0))
		_turn_to(clampf(deg_to_rad(turn) * 1.6, -rate, rate) if absf(turn) > 5.0 else 0.0, 1.8)
		_gait = not _skid and _wait > 0.0
	var stuck := mode in ["stand", "wheel"] and _clung()
	if _wait > 0.0 and not stuck:
		return
	if mode == "stand" and _swinging() and not stuck:      # 上げた足を下ろしてから、次の技へ
		_gait = false
		_speed(0.0, 6.0)
		_turn_to(0.0, 6.0)
		return
	if _forced != 0:
		var n := _forced
		_forced = 0
		_begin(n, _forced_side)
		return
	if not automatic:
		return
	if _chain > 0:
		var n := _chain
		_chain = 0
		_hurry = mode == "stand"
		if mode == "wheel" and n in [6, 7]:
			_left = _rng.randi_range(2, 3) + 1
		_begin(n)
		return
	if not furious and health <= Tuning.fury:
		furious = true
		fire.sound("rev", 1.0, 1.28)
		_lights_to = 1.25
		_left = 2
		_begin(10)                   # 体力が半分になったら、一度必ず跳ぶ
		return
	if stuck:                        # はがす技の順は決まっている。独楽回り、独楽回り、反動跳び
		_near = 0.0
		if _spun >= 2:
			_pick(11, "")
		else:
			_pick(3, "L" if _bearing(_player) >= 0.0 else "R")
		return
	if not _choose():
		_wait = 0.2


## 戦場から: 盾が割れた。stun 秒、相手は動けない
func crack(stun: float) -> void:
	if _over or not automatic:
		return
	chase.crack(stun, Tuning.mercy)
	_slow_start = false
	_lights_to = 1.9
	fire.sound("rev", 2.0, 1.3)


## 当たりの済んだ技の構え直しを切り上げ、追撃へ
func _cut() -> void:
	_recent.push_front(id)
	if _recent.size() > 3:
		_recent.pop_back()
	_left -= 1
	_chain = 0
	_rest(0.0)


## 追撃: 車輪なら轢き突撃、立っていれば、近い相手は杭踏み、遠い相手は杭撃ち、真後ろなら後進轢き
func _pursue(dt: float) -> bool:
	if not mode in ["stand", "wheel"]:
		return false
	var turn := _bearing(_player)
	var off := absf(turn)
	var gap := _gap(_player)
	var n := 1
	var lead := 1.14
	if mode == "stand":
		n = 8
		lead = 0.92
		if not _recent.is_empty() and _recent[0] == 8 and chase.left > (SQUAT + TUCK + 0.9) / Tuning.tempo or _slow_start:
			n = 1                             # 踏んで割った後は、車輪になって轢きに行く。同じ技を続けない
			lead = SQUAT + TUCK + 1.14
			_slow_start = true
		elif off > 125.0 and gap < 4.0:
			n = 4
			lead = SQUAT + TUCK + 0.46
		elif gap > 3.2 and off < 60.0:
			n = 6
			lead = 1.37 if off < 22.0 else 2.0
		elif gap > 3.2:
			n = 1
			lead = SQUAT + TUCK + 1.14
	lead /= Tuning.tempo * (Tuning.fury_tempo if furious else 1.0)
	if chase.missed(lead) or _away() > 20.0:
		chase.drop()
		_slow_start = false
		_lights_to = 1.25 if furious else 1.0
		return false
	if mode == "wheel":
		_cruise(dt)
	else:
		_speed(WALK * 1.4 if gap > 2.0 and off < 50.0 else 0.0, 2.4)
		var rate := deg_to_rad(44.0)
		_turn_to(clampf(deg_to_rad(turn) * 2.0, -rate, rate) if off > 5.0 else 0.0, 3.0)
		_gait = not _skid
		if chase.ready(lead) and _swinging():      # 上げた足を下ろしてから
			_gait = false
			_speed(0.0, 6.0)
			_turn_to(0.0, 6.0)
			return true
	if chase.ready(lead):
		_hurry = n == 6 and off < 22.0
		_near = 0.0
		_slow_start = false
		chase.go()
		fire.sound("chase")
		_pick(n, "L" if turn >= 0.0 else "R")
	return true


## 車輪で相手の周りを回る。近づき過ぎず、離れ過ぎず
func _cruise(dt: float) -> void:
	_circle_for -= dt
	if _circle_for <= 0.0:
		_circle_for = _rng.randf_range(1.6, 3.4)
		_circle = 1.0 if _rng.randf() < 0.5 else -1.0
	var far := _away()
	var off := lerpf(122.0, 28.0, smoothstep(5.0, 12.0, far)) * _circle
	var turn := wrapf(_bearing(_player) + off, -180.0, 180.0)
	_speed(6.2 * (1.0 if absf(turn) < 70.0 else 0.45), 11.0)
	_turn_to(clampf(deg_to_rad(turn) * 2.6, -2.1, 2.1), 7.0)
	var lean := clampf(_yaw_rate * speed * 0.55, -5.0, 5.0)
	_to("roll", lean + _lame(), 0.25)
	_to("tyaw", clampf(_bearing(_player), -Actor.SWING, Actor.SWING), 0.3)


## 狙いと向き
func _aim(dt: float) -> void:
	if _track.has("face"):
		var f: Dictionary = _track.face
		if clip_time < float(f.until):
			var goal := _player + _run * float(f.get("lead", 0.0))
			var turn := _bearing(goal)
			if f.has("tail"):
				turn = wrapf(turn - 180.0, -180.0, 180.0)
			if f.has("lane"):
				turn -= rad_to_deg(asin(clampf(LANE * float(f.lane) / maxf(2.5, _flat(goal - _root.global_position).length()), -0.8, 0.8)))
			turn = wrapf(turn - float(f.get("skew", 0.0)), -180.0, 180.0)
			var rate := deg_to_rad(float(f.rate) if not f.has("slow") or clip_time < float(f.slow) else 70.0)
			_turn_to(clampf(deg_to_rad(turn) * 7.0, -rate, rate), 9.0 if mode == "stand" else 40.0)
		else:
			_track.erase("face")
			_turn_to(0.0, 9.0 if mode == "stand" else 40.0)
	if _track.has("gun") and _hold <= 0.0 and clip_time <= float(_track.gun.until):
		_lay(dt, _track.gun)
	if _track.has("floor"):                      # 機関砲を床へ向けるため、車体ごと前へ傾ける
		var c := ground() * _actor.coax()
		var goal := -rad_to_deg(atan2(c.origin.y - 0.3, maxf(3.0, _flat(_player - c.origin).length())))
		_tween.erase("pitch")
		_val.pitch = lerpf(_val.pitch, clampf(goal, -19.0, 0.0), 1.0 - exp(-dt * 6.0))


## 砲を相手へ合わせる。砲は胴より下を向けないので、車体ごと前へ傾ける
func _lay(dt: float, how: Dictionary) -> void:
	var goal := _player + _run * float(how.lead)
	goal.y = _player.y + float(how.low)
	var g := ground() * _actor.gun_frame()
	var quick := 1.0 - exp(-dt * float(how.quick))
	var off := goal - g.origin
	var turn := rad_to_deg(_flat(g.basis.z).signed_angle_to(_flat(off), Vector3.UP))
	# 砲塔で足りない分は、足を置いたまま胴をひねる
	var whole := clampf(float(_val.tyaw) + float(_val.yaw) + turn, -Actor.SWING - 12.0, Actor.SWING + 12.0)
	var by := clampf(whole, -Actor.SWING, Actor.SWING)
	for key: String in ["tyaw", "yaw", "el", "pitch"]:
		_tween.erase(key)
	_val.tyaw = lerpf(_val.tyaw, by, quick)
	_val.yaw = lerpf(_val.yaw, whole - by, quick)
	var line := rad_to_deg(atan2(off.y, maxf(2.0, _flat(off).length())))
	var lean := clampf(line + 1.0, -33.0, 0.0)      # 近い相手には、鼻先が床に着くほど伏せる
	_val.pitch = lerpf(_val.pitch, lean, quick)
	_val.el = clampf(lerpf(_val.el, line - float(_val.pitch) - float(_spring.pitch[0]), quick), Actor.LOWEST, Actor.HIGHEST)


func _advance_case(dt: float) -> void:
	if _case.is_empty():
		_actor.loose.erase("Case")
		return
	_case.age = float(_case.age) + dt
	var at: Transform3D = _case.at
	var v: Vector3 = _case.speed
	v.y -= 15.0 * dt
	at.origin += v * dt
	if at.origin.y < 0.14:
		at.origin.y = 0.14
		if v.y < -1.0:
			fire.sound("case", -5.0, 0.8)
		v = Vector3(v.x * 0.45, -v.y * 0.28, v.z * 0.45) if v.y < -1.2 else Vector3(v.x * 0.9, 0.0, v.z * 0.9)
		_case.turn = 0.0
		at.basis = at.basis.slerp(Basis(Vector3.UP, at.basis.get_euler().y), 0.4).orthonormalized()
	else:
		at.basis = at.basis * Basis(Vector3.RIGHT, 9.0 * dt)
	_case.speed = v
	_case.at = at
	_actor.loose["Case"] = at


func _pose() -> void:
	var breathe := sin(_clock * 1.7) if phase not in ["fall", "wait"] else 0.0
	var rev := minf(1.0, (absf(float(_burn.L)) + absf(float(_burn.R))) / 1500.0) if mode == "wheel" else 0.0
	var shake := sin(_clock * 83.0) * 0.016 * rev
	_actor.hull.x = _val.x
	_actor.hull.z = float(_val.z) + float(_spring.z[0])
	_actor.hull.high = float(_val.high) + (float(_spring.y[0]) if mode != "wheel" else 0.0) + 0.025 * breathe * (1.0 if mode == "stand" else 0.0) + shake
	_actor.hull.yaw = _val.yaw
	_actor.hull.pitch = float(_val.pitch) + float(_spring.pitch[0]) + 0.3 * breathe + 1.3 * sin(_clock * 31.0) * rev      # 空転の間、前後に小刻みに暴れる
	_actor.hull.roll = float(_val.roll) + float(_spring.roll[0])
	if mode == "wheel":                          # 傾けば片輪が浮く。低い方の輪が、ちょうど床に着く高さにする
		var left := _radius("L")
		var right := _radius("R")
		_actor.hull.roll = rad_to_deg(asin((left - right) / (2.0 * Actor.WX))) + (float(_actor.hull.roll) - _lame()) * 0.6
		var lean := deg_to_rad(_actor.hull.roll)
		var edge := 0.62 * absf(sin(lean)) if absf(left - right) < 0.01 else 0.0
		_actor.hull.high = maxf(left * cos(lean) - Actor.WX * sin(lean), right * cos(lean) + Actor.WX * sin(lean)) + edge + shake + float(_val.lift)
		if _dying:
			_actor.hull.roll = float(_val.roll) + float(_spring.roll[0])
			_actor.hull.high = _slump() + float(_val.lift)
	_actor.gun.yaw = _val.tyaw
	_actor.gun.el = clampf(float(_val.el) + 0.8 * sin(_clock * 1.1), Actor.LOWEST if phase != "fall" else -9.8, Actor.HIGHEST)
	_actor.gun.kick = _val.kick
	_actor.gun.sight = _val.sight
	_actor.gun.pod = _val.pod
	_actor.gun.arm = _val.arm
	_actor.gun.sway = clampf(_spring.sway[0], -9.0, 9.0)
	_actor.gun.drum = _val.drum
	_actor.gun.ram = _val.ram
	_actor.shell_in = _val.shell
	_actor.fold.u = _fold.u
	_actor.fold.closing = _fold.closing
	_actor.spin.L = _spin.L
	_actor.spin.R = _spin.R
	for n: String in _foot:
		_actor.feet[n].at = _foot[n].at
		_actor.feet[n].toe = _val["toe" + n]
		_actor.feet[n].pile = _val["pile" + n]
		_actor.feet[n].limp = _val["limp" + n]
	if mode == "stand" and not _track.has("fly"):
		_reach_down()
	_actor.pose(ground())
	dirty = true


## 撃破の時の、車軸の高さ。残っている車輪と、胴の角のうち、いちばん先に床へ着く物で支える
func _slump() -> float:
	var lie := _lie()
	var high := _belly(lie)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		if side != _bare_side:
			var axle := lie * Vector3(s, 0, 0)
			var rim := _radius(side) * sqrt(maxf(0.0, 1.0 - axle.y * axle.y)) + 0.62 * absf(axle.y)
			high = maxf(high, rim - (lie * Vector3(s * Actor.WX, 0, 0)).y)
	return high


## 胴のどこかの角が床に着く、車軸の高さ。角は、胴の形から拾った
func _belly(lie: Basis) -> float:
	var high := 0.0
	for p: Vector3 in [Vector3(0.7, -0.65, 2.2), Vector3(0.9, -0.7, 1.95), Vector3(0.7, -1.1, 1.45), Vector3(0.5, -1.26, 1.25), Vector3(1.23, -0.8, 0.0), Vector3(0.55, -1.26, -1.4), Vector3(0.9, -0.95, -2.35)]:
		high = maxf(high, -minf((lie * p).y, (lie * Vector3(-p.x, p.y, p.z)).y))
	return high + 0.02


func _lie() -> Basis:
	return Actor._ry(_actor.hull.yaw) * Actor._rx(-float(_actor.hull.pitch)) * Actor._rz(_actor.hull.roll)


## 床に着く輪の半径。履帯が切れた輪は小さく、前後2か所の膝の金具だけが出ているので、半回転ごとにがたんと持ち上がる
func _radius(side: String) -> float:
	if _whole[side]:
		return Actor.WHEEL
	var off := fposmod(float(_spin[side]) + 90.0, 180.0)
	return maxf(Actor.BARE, 2.42 * cos(deg_to_rad(minf(off, 180.0 - off))))


## 着いた足に脚が届くところまで、胴を下げる。足を滑らせるより、体が沈む方が自然
func _reach_down() -> void:
	var g := ground()
	var whole: float = _actor.hull.high
	for again in 2:
		var over := 0.0
		for n: String in _foot:
			var at: Vector3 = _foot[n].at
			var hip := _actor.hip(n, g)
			var wide := Vector2(hip.x - at.x, hip.z - at.z).length()
			over = maxf(over, hip.y - at.y - sqrt(maxf(0.04, 3.86 * 3.86 - wide * wide)))
		if over <= 0.0:
			break
		_actor.hull.high -= over
	# 前へ傾けた時に、鼻先が床へ入らない高さは残す
	var nose := deg_to_rad(absf(float(_actor.hull.pitch)))
	var side := deg_to_rad(absf(float(_actor.hull.roll)))
	# 届かない分だけ胴を下げる。急に下げると1コマで落ちて見えるので、毎秒4mまで。残りは足の方が滑る
	_sag = move_toward(_sag, whole - float(_actor.hull.high), 4.0 * _tick)
	_actor.hull.high = whole - _sag
	if _dying:                              # 倒れる時は、胴の底が床に着く高さまで落とす
		_actor.hull.high = maxf(_actor.hull.high, _belly(_lie()))
	else:
		_actor.hull.high = maxf(_actor.hull.high, Actor.KEEL * cos(nose) + 2.45 * sin(nose) + 1.2 * sin(side) + 0.06)
	# それでも届かない足は、引かれて床を滑る
	for n: String in _foot:
		var at: Vector3 = _foot[n].at
		var hip := _actor.hip(n, g)
		var off := Vector3(at.x - hip.x, 0.0, at.z - hip.z)
		var most := sqrt(maxf(0.04, 3.86 * 3.86 - (hip.y - at.y) * (hip.y - at.y)))
		if off.length() > most:
			var to := Vector3(hip.x, at.y, hip.z) + off.normalized() * most
			if at.y < Actor.ANKLE + 0.02 and at.distance_to(to) > 0.03:
				fire.dust.dust(_flat(at), 0.6, off.normalized())
			_foot[n].at = to
			_actor.feet[n].at = to


## 照準器は相手を追い、灯りは落ち着いた明るさへ戻る
func _look_around(dt: float) -> void:
	var goal := 0.0
	if phase in ["idle", "attack"]:
		goal = clampf(_bearing(_player) - float(_val.yaw) - float(_val.tyaw), -75.0, 75.0)
	elif phase == "fall":
		goal = 18.0
	_val.sight = move_toward(_val.sight, lerpf(_val.sight, goal, 1.0 - exp(-dt * 7.0)), 170.0 * dt)
	if _dying:
		_die_out()
		return
	_lights = move_toward(_lights, _lights_to, dt * 2.6)
	var flick := 0.4 if phase == "hurt" and fmod(_clock * 13.0, 1.0) < 0.35 else 1.0
	if absf(_shown - _lights * flick) > 0.001:
		_shine(_lights * flick)


## 倒れる時の灯り。前の灯りは爆発と一緒に短くちらついて消え、目は少し遅れて、最後に一度だけ弱く点いて消える
func _die_out() -> void:
	var t := clip_time - _burst_at
	var shake := 0.35 if fmod(_clock * 13.0, 1.0) < 0.4 else 1.0
	var lamp := 1.4 * shake if t < 0.0 else (1.6 if t < 0.30 and fmod(t * 11.0, 1.0) < 0.45 else 0.0)
	var eye := 1.4 * shake if t < 0.25 else (1.1 if t < 0.85 and fmod(t * 7.0, 1.0) < 0.4 else (0.6 if t > 1.25 and t < 1.37 else 0.0))
	_actor.look.lamps(lamp, eye)


func _shine(level: float) -> void:
	_shown = level
	if _actor.look != null:
		_actor.look.lamps(level)


## これから来る当たりを、残りの秒の順にそろえる
func _foresee() -> void:
	alerts.clear()
	if phase == "attack":
		var pace := Tuning.tempo * (Tuning.fury_tempo if furious else 1.0)
		for s in _strikes:
			var kind: String = s.kind
			var eta := (float(s.t) - clip_time) / pace
			var end := (float(s.until) - clip_time) / pace
			var way := ground().basis.x * float(s.get("way", 0.0))
			if kind == "charge":
				if float(s.t) < float(_track.get("from", -1.0)) or clip_time < float(_track.get("from", -1.0)) or clip_time > float(s.t) and _crush.is_empty():
					continue
				var p := ground().affine_inverse() * _flat(_player)
				if eta > 0.0:
					eta += maxf(0.0, _away() - LONG - 0.3) / RUSH + 0.10
				else:
					if _crush.get("hit", true) or absf(p.x) > WIDE + 0.45 or p.z < -1.0:
						continue
					eta = maxf(0.0, p.z - LONG - 0.3) / maxf(6.0, speed)
				end = eta + 0.2
				way = ground().basis.x * float(s.lane)
			elif kind == "reverse":
				var p := ground().affine_inverse() * _flat(_player)
				if absf(p.x) > WIDE + 0.45 or p.z > 1.0:
					continue
				eta = maxf(0.0, eta) + maxf(0.0, -p.z - LONG - 0.3) / 11.0
				end = maxf(end, eta)
				way = ground().basis.x * (signf(p.x) if absf(p.x) > 0.05 else 1.0)
			if end <= 0.0:
				continue
			if kind == "leap" and _shadow == Vector3.INF and eta > 0.0:
				_spot = _flat(_player)           # 跳ぶまでは、今居る所へ来る
			alerts.append({"kind": kind, "eta": eta, "end": end, "key": "%s/%d/%d" % [clip, _seq, s.n], "at": _spot, "way": way})
	for s in fire.falling():
		var rest := float(s.time) - float(s.age)
		if rest < 0.95:
			alerts.append({"kind": "lob", "eta": rest, "end": rest + 0.13, "key": "六連ロケット/%d" % hash(s.goal), "at": s.goal, "way": Vector3.ZERO})
	alerts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.eta < b.eta)


## 描くコマごとの、弾と影と噴射
func draw(dt: float) -> void:
	fire.start_draw(dt)
	if _shadow.is_finite():                      # 跳んでいる間の、機体の影
		fire.shade(ground().origin, _root.rotation.y, Vector2(4.6, 4.4), maxf(0.0, float(_val.high) - 2.6))
	elif not _bound.is_empty():
		fire.shade(ground().origin, _root.rotation.y, Vector2(3.5, 2.7), float(_val.lift))
	elif not _hop.is_empty() and _hop.has("dur"):
		fire.shade(ground().origin, _root.rotation.y, Vector2(3.6, 3.2), 0.5)
	if _dying:
		fire.ruin.advance(dt)
		for one: Array in _wreck.shades():
			fire.shade(one[0], one[1], one[2], one[3])
	fire.commit()
