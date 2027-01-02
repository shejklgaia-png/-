extends RefCounted
## ダウンバーストの頭と体。共通の戦闘の物理コマからだけ進める。
## 技は「何秒に何をするか」の列で書き、姿勢は今の形から次の形へなめらかにつなぐ。だから、どこで止められても形が飛ばない。
## 浮いているので足は無い。進む時は、先に足元の送風機が向きを変え、体はあとから傾く。撃った反動と風の反作用も、体の傾きと後ずさりに出る。
## 風は自機を押すだけで、傷は付けない。走りより弱いので、いつでも逆らえる。乗れば速い。
## 床に範囲は描かない。合図は、羽根の回り方、送風機の向き、噴流の明滅、音だけ。
const Actor = preload("res://downburst_gate/downburst_actor.gd")
const Air = preload("res://downburst_gate/downburst_air.gd")
const Tuning = preload("res://downburst_gate/downburst_tuning.gd")
const Chase = preload("res://scripts/sera_shield_chase.gd")
const NAMES := {1: "吹き下ろし", 2: "薙ぎ風", 3: "主砲", 4: "追い撃ち", 5: "双柱滑走", 6: "噴流踏み", 7: "前面噴射", 8: "腕の尾", 9: "跳び落ち", 10: "渦", 11: "嵐の目"}
const COUNT := 11
## ふだんの形
const REST := {"x": 0.0, "y": 4.75, "z": 0.0, "pitch": 0.0, "yaw": 0.0, "roll": 0.0, "nL": 20.0, "nR": 20.0, "sL": 5.0, "sR": 5.0,
	"petL": 5.0, "petR": 5.0, "shL": 0.0, "shR": 0.0, "gpL": 1.0, "gpR": 1.0, "gyL": 3.0, "gyR": 11.0, "recoil": 0.0, "slat": 4.0,
	"door": 0.0, "low": 0.0, "flap": 14.0, "skid": 58.0, "arm": 0.0, "ay": 0.0, "hy": 0.0, "jetL": 0.55, "jetR": 0.55, "jetC": 0.0, "blow": 0.0, "reel": 150.0, "barrel": 0.0}
const PULL := 2.7                # 吸う風の速さ(m/秒)。自機の走りは毎秒 4.06m
const PUSH := 5.5                # 吹く風の速さ
const REACH := 7.4               # 吹き下ろす時、機体の中心から、風が床を打つ所まで
const SLAM := 2.9
const TURN := 40.0               # 待機の間に向きを変える速さ(度/秒)
const WHIRL_SIDE := 4.7          # 渦を立てる所。相手から見て横へ何 m
const WHIRL_CLEAR := 5.8         # 渦が機体の中心から離れている間
const CHASE := 3.75              # 回る砲の着弾が追う速さ(m/秒)。自機の走りは毎秒 4.06m
const PILLAR := 0.95             # 噴流の柱の太さ(当たる半径)
## 斬れる所と、自機が通り抜けない所。機体の座標の [中心, 半分]
const BODY := [Vector3(0, 0, 0.0), Vector3(4.2, 2.5, 1.2)]
const BELLY := [Vector3(0, 0, -0.5), Vector3(1.3, 2.5, 2.0)]
const TAIL := [Vector3(0, 0, -4.2), Vector3(0.75, 2.5, 1.7)]

var id := 0
var stamping_fans := []
var attack_serial := 0
var phase := "stopped"           # stopped / wait / entry / idle / attack / hurt / fall
var clip_time := 0.0             # 技の中の秒
var clip := "待機"
var health := 1.0
var furious := false
var automatic := true
var jolts: Array[Array] = []
var fire: Air
var chart := {}
## これから来る当たり。[kind, eta, end, key, at, way]
var alerts: Array[Dictionary] = []
var slack := 0.0                 # 隙の残り秒
var slack_rate := 1.0
var solid := true                # 自機とぶつかるか。跳んでいる間と滑走の間は、下を通れる
var broken := {"L": false, "R": false}
var leaps := 0
var chase := Chase.new()       # 盾が割れた相手への追撃

var _root: Node3D
var _actor: Actor
var _rng := RandomNumberGenerator.new()
var _val := {}
var _tween := {}
var _spring := {"y": [0.0, 0.0, 1.9, 0.38], "z": [0.0, 0.0, 1.6, 0.5], "pitch": [0.0, 0.0, 1.7, 0.34], "roll": [0.0, 0.0, 1.6, 0.32], "yaw": [0.0, 0.0, 1.7, 0.42]}
var _velocity := Vector3.ZERO
var _want := Vector3.ZERO
var _spin := 0.0                 # rad/s
var _lean := [0.0, 0.0, 0.0, 0.0]  # 送風機の向き、体の前後、体の左右、向き直りの差。速さの変化から決まる
var _hover := 1.0
var _hover_to := 1.0
var _events: Array = []
var _strikes: Array[Dictionary] = []
var _next_event := 0
var _length := 0.0
var _hold := 0.0
var _hold_at := -1.0
var _track := {}
var _side := "L"
var _spot := Vector3.ZERO
var _slide := {}
var _beam := {}                  # 薙ぎ風
var _bullets := {}
var _spouts: Array = []          # 集めている途中の渦 [所, 鉄片の柱の番号]
var _rush := {}
var _tail := {}
var _pull := 0.0                 # 吸う風の強さ。0〜1
var _pull_to := 0.0
var _push := {}                  # 外へ押す風 [中心, 強さ, 残り秒, 届く所]
var _wait := 0.0
var _orbit := 1.0
var _orbit_swap := 0.0
var _hug := 0.0                  # 貼り付かれている秒
var _astern := 0.0               # 後ろに居られた秒
var _far := 0.0                  # 離れて居られた秒
var _sprung := 0.0
var _fury_due := false
var _recent: Array[int] = []
var _forced := 0
var _player := Vector3.ZERO
var _player_last := Vector3.INF
var _run := Vector3.ZERO
var _seq := 0
var _clock := 0.0
var _over := false
var _lights := 1.0
var _lights_to := 1.0
var _heat := 0.0
var _shown := -1.0
var _smoke := 0.0
var _wash := 0.0
var _drift := 0.0
var _sight := 0.0


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
	_root = target
	_actor = actor
	fire = Air.new()
	fire.setup(world)
	_val = REST.duplicate()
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


func _apart(p: Vector3) -> float:
	return _flat(p - _root.global_position).length()


## 機体の箱。腕を起こしている間は、後ろの腕の箱が無い。hub は、下がった巨大送風機も数えるか
func boxes(hub := false) -> Array:
	var out: Array = [BODY, BELLY]
	if float(_val.arm) < 0.45:
		out.append(TAIL)
	if hub and hub_down():
		var at := ground().affine_inverse() * _actor.mouth().origin
		out.append([Vector3(at.x, 0.0, at.z), Vector3(1.6, 2.5, 1.5)])
	return out


func _nearest(p: Vector3, all: Array) -> float:
	var off := ground().affine_inverse() * _flat(p)
	var near := INF
	for b: Array in all:
		var d: Vector3 = off - b[0]
		near = minf(near, Vector2(maxf(0.0, absf(d.x) - b[1].x), maxf(0.0, absf(d.z) - b[1].z)).length())
	return near


## 機体の表面までの距離
func _gap(p: Vector3) -> float:
	return _nearest(p, boxes())


## 斬れる所までの距離(下がった巨大送風機も数える)
func reachable(p: Vector3) -> float:
	return _nearest(p, boxes(true))


## 自機を止める所までの距離
func room(p: Vector3) -> float:
	return _nearest(p, [BODY])


## 画面に収めたい、巨大送風機の芯の少し上(機体の座標)
func crown() -> Vector3:
	return ground().affine_inverse() * (_actor.mouth().origin + Vector3.UP * 1.1)


func hub_near(p: Vector3) -> bool:
	return hub_down() and _flat(p - _actor.mouth().origin).length() < 3.2


## 重なった自機を外へ出す向きと長さ
func shove(p: Vector3, radius: float) -> Vector3:
	var g := ground()
	var off := g.affine_inverse() * _flat(p)
	var out := Vector3.ZERO
	for b: Array in boxes():
		var d: Vector3 = off - b[0]
		var x: float = b[1].x + radius - absf(d.x)
		var z: float = b[1].z + radius - absf(d.z)
		if x > 0.01 and z > 0.01:
			out += Vector3(signf(d.x) * x, 0, 0) if x < z else Vector3(0, 0, signf(d.z) * z)
	return g.basis * out


# --- 値の動き ---------------------------------------------------------------

func _to(key: String, goal: float, dur: float, ease := "io") -> void:
	_tween[key] = [_val[key], goal, 0.0, maxf(dur, 0.001), ease]


func _pair(key: String, goal: float, dur: float, ease := "io") -> void:
	for n: String in Actor.SIDES:
		_to(key + n, goal, dur, ease)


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


# --- 技の列 -----------------------------------------------------------------

func _at(t: float, what: Callable) -> void:
	_events.append([t, what])


## 当たりの予定。仮想プレイヤーが、構えと一緒に読む
func _will(t: float, until: float, kind: String, more := {}) -> void:
	var d := {"t": t, "until": until, "kind": kind, "n": _strikes.size()}
	d.merge(more)
	_strikes.append(d)


func _at_late(after: float, what: Callable) -> void:
	_events.append([clip_time + after, what])
	_events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	while _next_event > 0 and _events[_next_event - 1][0] > clip_time:
		_next_event -= 1


func _clear_act() -> void:
	for s: Array in _spouts:                   # 立てる前に止められたら、鉄片はその場で散る
		fire.se.scatter()
		fire.scrap.scatter(s[1])
	_spouts.clear()
	_events = []
	_strikes = []
	_next_event = 0
	_hold = 0.0
	_hold_at = -1.0
	_track = {}
	_beam = {}
	_bullets = {}
	_rush = {}
	_tail = {}
	_slide = {}
	_pull_to = 0.0
	_want = Vector3.ZERO
	slack = 0.0
	slack_rate = 1.0
	solid = true
	_hover_to = 1.0


func _begin(n: int) -> void:
	_clear_act()
	id = n
	attack_serial += 1
	phase = "attack"
	clip = name_of(n)
	clip_time = 0.0
	_seq += 1
	_side = "L" if _bearing(_player) >= 0.0 else "R"
	chart[clip] = int(chart.get(clip, 0)) + 1
	call(["", "_m_burst", "_m_sweep", "_m_cannon", "_m_chase", "_m_rush", "_m_stamp", "_m_blow", "_m_tail", "_m_drop", "_m_whirl", "_m_storm"][n])
	_events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _note(n: int) -> void:
	_recent.push_front(n)
	if _recent.size() > 3:
		_recent.pop_back()


func _finish() -> void:
	_note(id)
	_rest(0.75)


func _rest(time: float) -> void:
	_clear_act()
	if chase.live:
		_lights_to = 1.25 if furious else 1.0
	chase.live = false
	phase = "idle"
	clip = "待機"
	id = 0
	_wait = time * Tuning.rest * (Tuning.fury_rest if furious else 1.0) * _rng.randf_range(0.85, 1.25)
	_relax(0.7)


## ふだんの構えへ戻す。壊れた送風機の側へ傾いたまま浮く
func _relax(dur: float) -> void:
	for key: String in REST:
		if key in ["arm", "barrel"]:
			continue
		if absf(float(_val[key]) - float(REST[key])) > 0.001 or _tween.has(key):
			_to(key, REST[key], dur)
	if float(_val.arm) > 0.01:
		_to("arm", 0.0, 0.35 + 0.30 * float(_val.arm))
	_limp(dur)


func _lost() -> int:
	return int(broken.L) + int(broken.R)


func _limp(dur: float) -> void:
	if _lost() == 0:
		return
	var way := (1.0 if broken.R else 0.0) - (1.0 if broken.L else 0.0)
	_to("roll", way * 7.0, dur)
	_to("y", 4.62, dur)
	for n: String in Actor.SIDES:
		if broken[n]:
			_to("jet" + n, 0.0, dur)
			_to("n" + n, 34.0, dur)
			_to("s" + n, 2.0, dur)
		else:
			_to("jet" + n, 0.72, dur)


## 近い相手から、前を向いたまま飛びのく。間合いがあれば動かない
func _back_off(room_: float, until: float) -> void:
	var lack := room_ - _gap(_player)
	if lack > 0.4:
		_track["back"] = [minf(7.0, lack / maxf(0.3, until - 0.25)), until]


## 向きを合わせる間。rate 度/秒、until 秒
func _face(rate: float, until: float, lead := 0.0) -> void:
	_track["face"] = [rate, until, lead]


func _open(time: float, rate: float) -> void:
	if phase == "attack":
		fire.se.cue("vent", -14.0, 0.87 if id in [1, 11] else 1.06)
	slack = time
	slack_rate = rate


## 機体ごと床の上を滑らせる
func _glide(to: Vector3, dur: float, ease := "io") -> void:
	_slide = {"from": ground().origin, "to": _flat(to), "t": 0.0, "dur": dur, "ease": ease}


## 飛び道具と風の反作用。体がのけぞり、機体が後ろへ流れる
func _thrown(back: float, up: float, twist: float) -> void:
	_kick("pitch", -up)
	_kick("yaw", twist)
	_kick("roll", twist * 0.5)
	_kick("y", -1.5)
	_velocity -= _ahead() * back


# 1 吹き下ろし -------------------------------------------------------------------
## 腕を起こして吸い寄せ、羽根を止めて逆に回し、体ごと前へ倒れて真上から風を叩きつける。
## 答え: 吸われる間は横へ走る。羽根が止まったら、その場から離れる。吹き切った送風機が下がっている間が、いちばん大きな隙
func _m_burst() -> void:
	_face(80.0, 1.1)
	_hover_to = 0.45
	_to("y", 4.02, 0.50, "back")                # 低く沈み、足を前後と左右に開いて、床へ踏ん張る
	_to("pitch", 15.0, 0.45)
	_to("nL", -34.0 * float(Actor.SIDES[_side]), 0.55)
	_to("nR", 34.0 * float(Actor.SIDES[_side]), 0.55)
	_to("slat", 0.0, 0.3)
	_pair("jet", 0.35, 0.4)
	_at(0.30, func() -> void:
		_to("arm", 3.0, 0.95, "io")
		_to("skid", 24.0, 0.8)
		_pair("s", 8.0, 0.7)
		fire.sound("servo", 3.0))
	_at(0.88, func() -> void:
		_to("y", 4.4, 0.5)
		_to("reel", 760.0, 0.5, "in")
		fire.sound("spool"))
	var draw := 1.45 if not furious else 1.25
	_at(1.20, func() -> void:
		_pull_to = 1.0
		_face(34.0, 1.2 + draw)
		_pair("n", -30.0, 0.35)                 # 前へ引かれるのを、足元の噴流を前へ向けてこらえる
		_to("pitch", 15.0, 0.9)
		_pair("jet", 0.95, 0.3))
	var stop := 1.20 + draw
	_at(stop, func() -> void:                  # 風が止まり、羽根が止まる。体を大きく引く
		_pull_to = 0.0
		_to("reel", 0.0, 0.26, "out")
		_to("pitch", -13.0, 0.40, "out")
		_to("y", 5.9, 0.42, "out")
		_to("arm", 2.72, 0.40)
		_pair("n", 26.0, 0.35)
		_pair("jet", 1.05, 0.3)
		fire.sound("brake"))
	_at(stop + 0.14, func() -> void:
		_spot = _flat(_player + _run * Tuning.lead * 0.5)       # 先に置きすぎると、引き返すだけで外れる
		var way := _spot - ground().origin
		way = way.normalized() if way.length() > 0.5 else _ahead()
		_track["swing"] = [atan2(way.x, way.z), 0.36]
		_glide(ground().origin + (_spot - way * REACH - ground().origin).limit_length(4.6), 0.42))
	_hold_at = stop + 0.44
	var hit := stop + 0.66
	_at(hit - 0.19, func() -> void:            # 腕を伸ばし切り、体ごと叩きつける
		_to("pitch", 50.0, 0.19, "in")
		_to("arm", 4.0, 0.17, "in")
		_to("y", 4.15, 0.19, "in")
		_pair("gp", 19.0, 0.16)
		_pair("n", -50.0, 0.19)
		fire.se.cue("whoosh", -12.0, 0.81)
		_to("reel", -1500.0, 0.16, "in"))
	_at(hit, func() -> void: _slam("slam", 40.0))
	_will(hit, hit + 0.16, "slam")
	_at(hit + 0.40, func() -> void:            # 吹き切った。羽根が惰性で回り、しばらく上がれない
		_open(1.75 if not furious else 1.45, 1.25)
		_to("reel", -120.0, 1.3, "out")
		_to("blow", 0.0, 0.35)
		_to("y", 3.95, 0.8)
		_glide(ground().origin - _ahead() * 2.0, 0.9)      # 吹いた勢いで少し下がる。下がった送風機が、画面から切れにくくなる
		_to("flap", 52.0, 0.3))
	var up := hit + (2.25 if not furious else 1.95)
	_at(up, func() -> void:
		_to("pitch", 0.0, 0.85)
		_to("y", 4.95, 0.7)
		_pair("n", 20.0, 0.8)
		_pair("gp", 1.0, 0.6)
		_to("arm", 0.0, 1.15)
		_to("reel", 150.0, 0.8)
		fire.sound("servo", 2.0))
	_length = up + 1.0


## 風が床を打つ。白い縁の衝撃波と、その外へ押し流す風
func _slam(size: String, damage: float, eye := 0.0) -> void:
	var m := _actor.mouth()
	var y := m.basis.y.normalized()
	var spot := m.origin + y * (m.origin.y / maxf(0.35, -y.y))
	_spot = _flat(spot)
	_val.blow = 1.0
	_to("blow", 0.85, 0.4)
	fire.wave(_spot, size, damage, true, clip, 1.0 if size == "slam" else 1.4, eye)
	fire.sound("burst")
	if size == "ring":
		fire.se.cue("ring", -7.0)
	_push = {"at": _spot, "power": 1.0, "left": 0.55, "reach": 9.0 if size == "slam" else 13.0}
	for i in 26:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * (i + _rng.randf()) / 26.0)
		fire.haze.drift(_spot + way * _rng.randf_range(1.0, 2.6) + Vector3.UP * 0.12, way * _rng.randf_range(6.0, 15.0), _rng.randf_range(0.35, 0.75), _rng.randf_range(0.5, 1.0), _rng.randf_range(0.0, 0.12))
	if eye > 0.0:                               # 真ん中を残して、まわりの床がいっせいに爆ぜる
		for i in 9:
			fire.dust.thud(_spot + Vector3.BACK.rotated(Vector3.UP, TAU * i / 9.0) * (4.0 if i % 2 == 0 else 6.6), 1.7)
	_kick("y", 1.6)
	_kick("pitch", -26.0)                       # 風の反作用で、体が一度浮く


# 2 薙ぎ風 --------------------------------------------------------------------
## 吹く向きのまま、体ごと左右へ払う。離れた相手を罰する技で、懐は風の下になる
func _m_sweep() -> void:
	var way := 1.0 if _rng.randf() < 0.5 else -1.0
	_face(80.0, 0.55, 0.15)
	_hover_to = 0.45
	_to("y", 4.35, 0.35)
	_to("slat", 0.0, 0.3)
	_to("arm", 3.0, 1.0)
	_to("reel", -500.0, 0.9, "in")
	fire.sound("servo", 3.0)
	_at(0.30, func() -> void:                  # 風を出す側の逆へ、大きくひねって溜める
		_to("yaw", way * 48.0, 0.80, "back")
		_to("hy", way * 12.0, 0.7)
		_to("roll", -way * 9.0, 0.7)
		_to("pitch", 6.0, 0.6)
		_to("y", 5.1, 0.7)
		_to("skid", 24.0, 0.6)
		_to("nL", 20.0 - way * 26.0, 0.6)
		_to("nR", 20.0 + way * 26.0, 0.6))
	_at(0.85, func() -> void: fire.sound("spool", 2.0, 1.2))
	_hold_at = 1.10
	_at(1.16, func() -> void:
		_to("pitch", 29.0, 0.20)
		_to("reel", -1300.0, 0.15)
		_to("blow", 0.9, 0.14)
		fire.sound("gust")
		_beam = {"t": 0.0, "dur": 1.20, "hit": false})
	_at(1.28, func() -> void:
		fire.se.cue("whoosh", -13.0, 0.69)
		_to("yaw", -way * 48.0, 1.02)
		_to("hy", -way * 20.0, 1.02)
		_to("roll", way * 10.0, 1.0)
		_to("nL", 20.0 + way * 26.0, 0.9)
		_to("nR", 20.0 - way * 26.0, 0.9))
	_will(1.62, 2.15, "sweep", {"way": -way})
	_at(2.36, func() -> void:
		_to("blow", 0.0, 0.25)
		_to("reel", -120.0, 0.9, "out")
		_to("pitch", 8.0, 0.5)
		_open(1.05, 1.1))
	_at(2.95, func() -> void: _relax(0.9))
	_length = 3.65


## 風の帯が床を打つ所。帯の中の自機を、風の向き(機体から外)へ飛ばす
func _advance_beam(dt: float, player: Vector3) -> void:
	if _beam.is_empty():
		return
	_beam.t = float(_beam.t) + dt
	if float(_beam.t) > float(_beam.dur):
		_beam = {}
		return
	if float(_beam.t) < 0.12:
		return
	var m := _actor.mouth()
	var way := _flat(m.basis.y).normalized()
	var from := _flat(m.origin)
	var side := Vector3.UP.cross(way)
	for i in 3:
		var d := _rng.randf_range(2.0, 11.0)
		fire.haze.drift(from + way * d + side * _rng.randf_range(-1.2, 1.2) * (0.6 + d * 0.09) + Vector3.UP * 0.15, way * _rng.randf_range(9.0, 17.0), _rng.randf_range(0.35, 0.8), _rng.randf_range(0.30, 0.55))
	if bool(_beam.hit) or player.y > 0.9:
		return
	var off := _flat(player) - from
	var along := off.dot(way)
	if along > 1.9 and along < 10.5 and absf(off.dot(side)) < 0.95 + along * 0.055 + Air.RADIUS:
		_beam.hit = true
		fire.hit(26.0, way, true, clip)


# 3 主砲 ---------------------------------------------------------------------
## 機首を下げて狙い、1発。床に踏ん張れないので、撃つと機体ごと後ろへ流れて斜めを向く
func _m_cannon() -> void:
	var shots := 1 if not furious else 2
	_face(100.0, 0.95, 0.20)
	_hover_to = 1.0
	_back_off(5.5, 0.85)
	_to("low", 0.95, 0.45, "back")
	_to("y", 4.95, 0.45)
	_to("gyR", 3.0, 0.4)
	_to("shR", 14.0, 0.4)
	fire.sound("load")
	_heat = 0.6
	var t := 1.15
	for i in shots:
		var when := t + 1.05 * i
		_at(when - (0.75 if i == 0 else 0.55), func() -> void:
			_track["gun"] = ["R", when - 0.13, 0.26]
			fire.sound("latch"))
		_at(when - 0.13, func() -> void:       # 撃つ直前に沈み、砲身を引く
			_to("y", 4.55, 0.12)
			_heat = 1.4)
		if i == 0:
			_hold_at = when - 0.13
		_at(when, func() -> void: _fire_cannon())
		_will(when, when + 0.20, "shell")
	var end := t + 1.05 * (shots - 1)
	_at(end + 0.25, func() -> void: _open(1.35, 1.15))
	_at(end + 0.55, func() -> void:
		_heat = 0.0
		_to("low", 0.0, 0.6)
		_to("pitch", 0.0, 0.8)
		_to("yaw", 0.0, 0.8))
	_at(end + 1.15, func() -> void: _relax(0.6))
	_length = end + 1.75


func _fire_cannon() -> void:
	var m := _actor.muzzle("R")
	var way := m.basis.z.normalized()
	fire.shell(m.origin, way, 58.0, 0.34, 34.0, true, "shell", 24.0, clip)
	fire.muzzle(m.origin, way, 1.3)
	fire.sound("cannon")
	fire.se.cue("recoil", -11.0)
	jolts.append([_flat(m.origin), 0.5])
	_val.recoil = 1.0
	_to("recoil", 0.0, 0.75)
	_to("slat", 46.0, 0.10, "out")
	_at_late(0.45, func() -> void: _to("slat", 4.0, 0.6))
	_thrown(4.6, 46.0, -62.0)
	_pair("n", 48.0, 0.18, "out")               # 流れるのを、噴流を後ろへ向けて止める
	_pair("jet", 1.15, 0.12)
	_at_late(0.50, func() -> void:
		_pair("n", 20.0, 0.6)
		_pair("jet", 0.6, 0.6))


## 砲を相手へ向ける。左右は機体ごと、上下は機首を下げて合わせる
func _lay(dt: float) -> void:
	var g: Array = _track.gun
	var n: String = g[0]
	if clip_time > float(g[1]) or _hold > 0.0:
		return
	var goal := _player + _run * float(g[2])
	_aim_at(n, Vector3(goal.x, _player.y + 0.75, goal.z), dt, 9.0)


func _aim_at(n: String, goal: Vector3, dt: float, quick: float) -> void:
	var m := _actor.muzzle(n)
	var pin := _actor.part("Gun_" + n).origin
	var off := goal - pin
	var want := rad_to_deg(atan2(-off.y, Vector2(off.x, off.z).length()))        # 見下ろす角度
	var turn := rad_to_deg(_flat(m.basis.z).signed_angle_to(_flat(off), Vector3.UP))
	var k := 1.0 - exp(-dt * quick)
	_tween.erase("yaw")
	_tween.erase("pitch")
	_tween.erase("gp" + n)
	_val.yaw = clampf(float(_val.yaw) + turn * k, -42.0, 42.0)
	var nose := clampf(want - 6.0, -4.0, 36.0)
	_val.pitch = lerpf(_val.pitch, nose, k)
	var lean := float(_val.pitch) + float(_spring.pitch[0]) + float(_lean[1]) * _hover
	_val["gp" + n] = lerpf(_val["gp" + n], clampf(lean - want, -12.0, 20.0), k)


# 4 追い撃ち ------------------------------------------------------------------
## 回る砲の着弾を足元へ追わせる。砲は走る先を読んで角度を変え、機体も相手と並ぶように横へすべって、正面にとらえ続ける。
## 着弾は走りよりわずかに遅い。同じ向きに走り続ければ当たらないが、止まるか引き返すと追い付かれる
func _m_chase() -> void:
	# 着弾が進む向き。走っている相手には後ろから、止まっている相手にはどちらかから
	var run := _run.dot(Vector3.UP.cross(_flat(_player - _root.global_position).normalized()))
	var way := signf(run) if absf(run) > 1.2 else (1.0 if _rng.randf() < 0.5 else -1.0)
	_face(150.0, 9.0, 0.22)
	_back_off(4.0, 0.60)
	_to("y", 5.35, 0.6)
	_to("roll", way * 10.0, 0.6)
	_to("barrel", 1300.0, 0.7, "in")
	fire.sound("spool", 0.0, 1.5)
	var time := 1.9 if not furious else 2.3
	_track["pursue"] = 0.0
	_at(0.95, func() -> void:
		var out := _flat(_player - _root.global_position).normalized()
		var side := Vector3.UP.cross(out) * way
		_bullets = {"at": _flat(_player) - side * 2.5 - out * 0.3, "left": time, "due": 0.0, "cool": 0.0, "hits": 0, "way": side})
	_will(1.55, 0.95 + time, "chase", {"way": way})
	var end := 0.95 + time
	_at(end, func() -> void:
		fire.se.cue("clamp", -13.0, 1.14)
		_to("barrel", 0.0, 0.8, "out")
		_track.erase("pursue")
		_to("roll", 0.0, 0.6)
		_to("gyL", REST.gyL, 0.6)
		_track.erase("face")
		_open(0.9, 1.1))
	_at(end + 0.25, func() -> void: _relax(0.7))
	_length = end + 0.95


func _advance_bullets(dt: float, player: Vector3) -> void:
	if _bullets.is_empty():
		return
	var g := _bullets
	g.left = float(g.left) - dt
	g.due = float(g.due) - dt
	g.cool = float(g.cool) - dt
	var off := _flat(player) - (g.at as Vector3)
	# 走りよりわずかに遅い速さで、走る先へ追う。向きは急に変えられない
	var pace := (CHASE if not furious else CHASE + 0.12) * Tuning.gait
	var aim := off + _run * clampf(off.length() * 0.12, 0.0, 0.35)
	g["speed"] = ((g.get("speed", (g.way as Vector3) * pace) as Vector3).move_toward(aim.normalized() * pace, 17.0 * dt))
	g.at = (g.at as Vector3) + (g.speed as Vector3) * dt
	# 砲座そのものも首を振る。機体の向きだけに頼らないので、砲が追っているのが見える
	var pin := _flat(_actor.part("Gun_L").origin)
	var miss := rad_to_deg(_flat(_actor.muzzle("L").basis.z).signed_angle_to((g.at as Vector3) - pin, Vector3.UP))
	_tween.erase("gyL")
	_val.gyL = clampf(float(_val.gyL) - miss * (1.0 - exp(-dt * 14.0)), -14.0, 21.0)
	_aim_at("L", (g.at as Vector3) + Vector3.UP * 0.05, dt, 10.0)
	var m := _actor.muzzle("L")
	if float(g.due) <= 0.0:                      # 1回に2発。弾は狙いのまわりに散り、床の火花が帯になって追う
		g.due = float(g.due) + 0.034
		g["shot"] = int(g.get("shot", 0)) + 1
		for i in 2:
			var stray := Vector3(_rng.randf_range(-0.30, 0.30), 0.0, _rng.randf_range(-0.30, 0.30))
			var from := m.origin + m.basis.x.normalized() * (0.07 - 0.14 * i)
			var path: Vector3 = (g.at as Vector3) + stray - from
			fire.tracer(from, path.normalized(), path.length(), 1.1 * i)
		fire.flash(m.origin, m.basis.z.normalized())
		if int(g.shot) % 2 == 0:
			fire.sound("gun", 1.0)
			fire.dust.dust(g.at, 0.4, (g.speed as Vector3) * 0.4, 0.12)
		_kick("pitch", -1.1)
		_kick("roll", 1.6 if int(g.shot) % 2 == 0 else -1.2)
	if float(g.cool) <= 0.0 and off.length() < 0.42 + Air.RADIUS and player.y < 0.6:
		g.cool = 0.17
		g.hits = int(g.hits) + 1
		fire.hit(9.0, _flat(player - _root.global_position), false, clip, int(g.hits) > 1)
		if int(g.hits) >= 3:                     # 捕まえたら、浴びせ続けずに撃ち終える
			g.left = minf(float(g.left), 0.22)
	if float(g.left) <= 0.0:
		_bullets = {}


# 5 双柱滑走 ------------------------------------------------------------------
## 高く浮き、足元の2本の噴流で床を焼きながら突き抜ける。2本の間は空いている
func _m_rush() -> void:
	var lane := _side
	if broken[lane]:
		lane = "R" if lane == "L" else "L"
	var s: float = Actor.SIDES[lane]
	_face(110.0, 0.72)
	_hover_to = 0.35
	_to("y", 6.15, 0.75, "out")                 # 下をくぐれる高さまで上がる
	_to("pitch", -17.0, 0.62, "out")
	_to("roll", s * 7.0, 0.5)
	_pair("n", -34.0, 0.55)
	_pair("jet", 1.0, 0.3)
	_pair("s", 3.0, 0.5)
	_to("slat", 30.0, 0.5)
	fire.sound("ignite", -4.0, 0.7)
	_velocity -= _ahead() * 1.5
	_back_off(6.0, 0.70)
	_at(0.72, func() -> void:                  # 噴流が一度しぼむ。狙いはここで決まる
		_pair("jet", 0.10, 0.12)
		_pair("pet", -14.0, 0.14)
		var way := _flat(_player + (Vector3.ZERO if chase.live else _run * Tuning.lead) - _root.global_position).normalized()
		# 狙った側の柱が、相手の真上を通る道
		var turn := asin(clampf(3.45 * s / maxf(5.0, _apart(_player)), -0.7, 0.7))
		way = way.rotated(Vector3.UP, -turn)
		_track["swing"] = [atan2(way.x, way.z), 0.24]
		_rush = {"way": way, "wait": 0.36, "t": 0.0, "dur": 1.05, "speed": 0.0, "hit": false, "spent": false}
		_to("pitch", -20.0, 0.22)
		fire.sound("latch", 3.0))
	_hold_at = 0.94
	_at(1.02, func() -> void:
		solid = false
		_pair("jet", 1.7, 0.10, "out")
		_pair("pet", 14.0, 0.08)
		_pair("n", -14.0, 0.14)
		_to("pitch", 24.0, 0.18)
		_to("roll", 0.0, 0.3)
		_to("y", 6.0, 0.2)
		_rush.wait = 0.0
		fire.se.cue("jet_pass", -10.0)
		fire.sound("ignite", 3.0))
	_will(1.24, 1.62, "pillar", {"lane": lane})
	_at(2.02, func() -> void:                  # 送風機を前へ振り、のけぞって止まる
		fire.se.cue("tilt", -12.0, 0.81)
		_pair("n", -48.0, 0.22)
		_to("pitch", -15.0, 0.32, "out")
		_to("y", 6.3, 0.35, "out")               # 腕のひじが床に付かない高さで止まる
		_pair("jet", 1.1, 0.2)
		_face(150.0, 3.2))
	_at(2.42, func() -> void:
		solid = true
		_open(1.25, 1.1)
		_to("pitch", 3.0, 0.45)
		_to("y", 4.6, 0.75)
		_pair("pet", 5.0, 0.4))
	_at(2.95, func() -> void: _relax(0.7))
	_length = 3.65


func _advance_rush(dt: float, player: Vector3) -> void:
	if _rush.is_empty():
		return
	if float(_rush.wait) > 0.0:
		return
	_rush.t = float(_rush.t) + dt
	var u := float(_rush.t) / float(_rush.dur)
	if u >= 1.0:
		_velocity = (_rush.way as Vector3) * 5.0
		_rush = {}
		return
	_velocity = Vector3.ZERO
	var speed := 17.5 * smoothstep(0.0, 0.16, u) * (1.0 - 0.72 * smoothstep(0.62, 1.0, u))
	_root.global_position += (_rush.way as Vector3) * speed * dt
	for n: String in Actor.SIDES:
		if broken[n]:
			continue
		var from := _actor.nozzle(n)
		var way := -from.basis.y.normalized()
		var foot := from.origin + way * (from.origin.y / maxf(0.3, -way.y))
		for i in 2:
			var stray := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
			fire.dust.drift(_flat(foot) + stray * 0.5 + Vector3.UP * 0.12, stray * 3.0 - (_rush.way as Vector3) * 2.5, _rng.randf_range(0.35, 0.7), _rng.randf_range(0.35, 0.7))
		if not bool(_rush.hit) and u < 0.85 and Air.touches(from.origin, foot, player, PILLAR):
			_rush.hit = true
			# 柱は機体の端を通るので、進む向きの斜め外へ飛ばす
			var out := _flat(player - _root.global_position)
			out -= (_rush.way as Vector3) * out.dot(_rush.way)
			fire.hit(32.0, (_rush.way as Vector3) * 0.8 + out.normalized(), true, clip)


# 6 噴流踏み ------------------------------------------------------------------
## 片方の送風機を高く持ち上げ、真下へ吹かしながら踏み下ろす
func _m_stamp() -> void:
	var order: Array = [_side] if not furious or chase.live else [_side, "R" if _side == "L" else "L"]      # 追撃は、いつも1回だけ踏む
	order = order.filter(func(n: String) -> bool: return not broken[n])
	if order.is_empty():
		order = ["R" if broken.L else "L"]
	_face(70.0, 0.45)
	_hover_to = 0.5
	stamping_fans.clear()
	for i in order.size():
		stamping_fans.append("fan_" + str(order[i]).to_lower())
		_stamp_with(order[i], 0.98 + 0.86 * i, i == 0)
	var end := 0.98 + 0.86 * (order.size() - 1)
	_at(end + 0.22, func() -> void: _open(1.0, 1.1))
	_at(end + 0.55, func() -> void: _relax(0.6))
	_length = end + 1.2


func _stamp_with(n: String, t: float, first: bool) -> void:
	var s: float = Actor.SIDES[n]
	var other := "R" if n == "L" else "L"
	var wind := 0.80 if first else 0.62
	_at(t - wind, func() -> void:              # 逆へ傾いて、片足を高く上げる。噴流がしぼむ
		_to("roll", s * 21.0, wind * 0.72, "out")
		_to("y", 5.35, wind * 0.7, "out")
		_to("s" + n, 6.0, wind * 0.6)
		_to("jet" + n, 0.08, 0.3)
		_to("pet" + n, -15.0, 0.4)
		_to("n" + n, -8.0, wind * 0.6)
		_to("jet" + other, 1.0, 0.2)
		_to("pitch", -3.0, 0.4)
		fire.sound("servo", 2.0, 0.8))
	var set_off := 0.60 if chase.live else 0.42      # 追撃は、相手が動けるようになった所で踏む場所を決める。すぐ離れれば当たらない
	_at(t - set_off, func() -> void:              # 踏む足が相手の真上へ来る所まで、機体ごと寄る
		var foot := ground() * Vector3(s * 3.35, 0.0, 0.3)
		var ahead := Vector3.ZERO if chase.live else _run * Tuning.lead * 0.25
		_spot = foot + (_flat(_player + ahead) - foot).limit_length(4.4 if chase.live else 2.6 * Tuning.gait)   # 追撃は、膝をついた相手の上まで大きく寄る
		_glide(ground().origin + _spot - foot, set_off - 0.10))
	if first:
		_hold_at = t - 0.16
	_at(t - 0.14, func() -> void:
		_to("roll", -s * 9.0, 0.14, "in")
		_to("y", 4.50, 0.14, "in")
		_to("pet" + n, 14.0, 0.10)
		fire.se.cue("jet_pass", -14.0, 1.14 + 0.07 * s)
		_to("jet" + n, 1.6, 0.12, "in"))
	_at(t, func() -> void:
		var at := _actor.nozzle(n).origin
		fire.wave(at, "stomp", 27.0, false, clip, 0.8)
		fire.sound("stomp")
		_kick("roll", -s * 26.0)
		_kick("y", 2.0)
		_at_late(0.22, func() -> void:
			_to("jet" + n, 0.55, 0.35)
			_to("roll", 0.0, 0.5)))
	_will(t, t + 0.16, "stomp", {"nozzle": n})


# 7 前面噴射 ------------------------------------------------------------------
## 足を2本とも前へ振り上げ、腹の扉を開いて吹き飛ばす。正面に貼り付いた相手を剥がす
func _m_blow() -> void:
	# 横に張り付いた相手へは、構えながら機体ごと素早く向き直る。その間も体は外へ傾く
	var off := _bearing(_player)
	_face(190.0 if absf(off) > 45.0 else 60.0, 0.62 if absf(off) > 45.0 else 0.5)
	if absf(off) > 45.0:
		_to("roll", signf(off) * -6.0, 0.28)
		_glide(_flat(_player) - _flat(_player - _root.global_position).normalized() * 3.7, 0.95)   # 向き直ると体が薄くなる分、寄る
		_at(0.50, func() -> void: _to("roll", 0.0, 0.35))
	_hover_to = 0.2
	_to("y", 4.35, 0.35)
	_pair("n", 40.0, 0.35)
	_to("pitch", 9.0, 0.35)
	_pair("pet", -14.0, 0.4)
	_pair("jet", 0.35, 0.3)
	fire.sound("alarm")
	_at(0.36, func() -> void:
		fire.se.cue("tilt", -11.0)
		_pair("n", -86.0, 0.52, "back")
		_to("y", 5.25, 0.5, "back")
		_to("pitch", -7.0, 0.5)
		_pair("s", 4.0, 0.4)
		_pair("jet", 0.06, 0.25))
	_at(0.74, func() -> void:
		_to("door", 98.0, 0.26, "back")
		_to("low", 0.95, 0.26)
		_heat = 1.6
		fire.sound("latch", 4.0))
	_hold_at = 1.02
	_at(1.16, func() -> void:
		_pair("jet", 1.75, 0.08)
		_to("jetC", 1.45, 0.08)                 # 腹の炉からも噴く。3本で、前の床を端から端まで焼く
		_pair("n", -62.0, 0.10)
		_pair("pet", 14.0, 0.06)
		_to("pitch", 9.0, 0.10, "out")
		_to("slat", 46.0, 0.12)
		_velocity -= _ahead() * 6.5             # 噴いた反動で後ろへ下がる
		_push = {"at": ground().origin - _ahead() * 1.0, "power": 1.0, "left": 0.9, "reach": 11.0, "ahead": _ahead()}
		_tail = {"kind": "blow", "t": 0.0, "dur": 0.55, "hit": false, "from": ground()}
		jolts.append([_flat(_root.global_position) + _ahead() * 2.5, 0.6])
		fire.sound("ignite", 4.0, 0.8))
	_will(1.16, 1.60, "blow")
	_at(1.95, func() -> void:
		_heat = 0.0
		_pair("jet", 0.3, 0.2)
		_to("jetC", 0.0, 0.2)
		_pair("n", 12.0, 0.6)
		_to("pitch", 5.0, 0.5)
		_to("y", 4.5, 0.5)
		_open(1.15, 1.2))                      # 腹の炉が開いたまま冷える
	_at(2.75, func() -> void: _relax(0.6))
	_length = 3.3


# 8 腕の尾 -------------------------------------------------------------------
## 畳んだ腕のひじを低く落とし、体ごと回って後ろを払う
func _m_tail() -> void:
	var way := 1.0 if _bearing(_player) >= 0.0 else -1.0      # 相手の居る側から払う
	_hover_to = 0.3
	_to("pitch", -8.0, 0.4)
	_to("y", 4.85, 0.4)
	_to("yaw", way * 34.0, 0.58, "back")        # 逆へひねって溜める
	_to("roll", way * 10.0, 0.5)
	_to("nL", 20.0 - way * 30.0, 0.4)
	_to("nR", 20.0 + way * 30.0, 0.4)
	_pair("jet", 0.9, 0.3)
	fire.sound("servo", 3.0, 0.7)
	_at(0.42, func() -> void: _to("pitch", -15.0, 0.30))
	_hold_at = 0.68
	_at(0.76, func() -> void:
		# ひねった分を向きへ渡し、そこから一気に回る
		var turn := deg_to_rad(float(_val.yaw))
		_root.rotation.y = wrapf(_root.rotation.y + turn, -PI, PI)
		_tween.erase("yaw")
		_val.yaw = 0.0
		_tail = {"kind": "tail", "t": 0.0, "dur": 0.62, "way": -way, "turn": deg_to_rad(214.0), "gone": 0.0, "hit": false}
		_to("roll", -way * 13.0, 0.3)
		var near := _flat(_player - _root.global_position)
		if near.length() < 7.5:                  # 払いながら、相手の方へ体を寄せる
			_glide(ground().origin + near.normalized() * clampf(near.length() - 4.4, 0.0, 1.3), 0.34)
		_pair("jet", 1.2, 0.1)
		fire.se.cue("whoosh", -9.0)
		fire.sound("gust", 2.0, 1.3))
	_will(0.88, 1.26, "tail")
	_at(1.38, func() -> void:
		_to("roll", 0.0, 0.5)
		_to("pitch", 3.0, 0.4)
		_open(1.1, 1.1))
	_at(1.75, func() -> void: _relax(0.6))
	_length = 2.35


func _advance_tail(dt: float, player: Vector3) -> void:
	if _tail.is_empty():
		return
	_tail.t = float(_tail.t) + dt
	var u := clampf(float(_tail.t) / float(_tail.dur), 0.0, 1.0)
	if _tail.kind == "blow":
		var g: Transform3D = _tail.from
		for i in 4:
			var x := _rng.randf_range(-4.6, 4.6)
			fire.haze.drift(g * Vector3(x, 0.15, _rng.randf_range(1.4, 3.6)), g.basis * Vector3(x * 0.6, 0, _rng.randf_range(9, 16)), _rng.randf_range(0.35, 0.8), _rng.randf_range(0.4, 0.8))
		var p := g.affine_inverse() * player
		if not bool(_tail.hit) and p.z > 0.0 and p.z < 4.7 and absf(p.x) < 4.7 and player.y < 1.0:
			_tail.hit = true
			fire.hit(30.0, g.basis * Vector3(p.x * 0.35, 0.0, 3.0), true, clip)
	else:
		var before := float(_tail.gone)
		_tail.gone = float(_tail.turn) * _curve(u, "io")
		var step := (float(_tail.gone) - before) * float(_tail.way)
		_root.rotation.y = wrapf(_root.rotation.y + step, -PI, PI)
		var elbow := _actor.part("Stick").origin
		var hub := _root.global_position
		if u > 0.12 and u < 0.92:
			var way := _flat(elbow - hub).normalized()
			for i in 2:
				var d := _rng.randf_range(3.0, 5.8)
				fire.dust.drift(_flat(hub) + way * d + Vector3.UP * 0.15, Vector3.UP.cross(way) * float(_tail.way) * _rng.randf_range(4.0, 10.0) + way * 2.0, _rng.randf_range(0.3, 0.6), _rng.randf_range(0.3, 0.6))
			if not bool(_tail.hit) and Air.touches(_actor.part("Boom").origin, elbow, player, 0.62):
				_tail.hit = true
				fire.hit(30.0, _flat(player - hub), true, clip)
	if u >= 1.0:
		_tail = {}


# 9 跳び落ち ------------------------------------------------------------------
## 真上へ跳び上がり、相手の頭上で噴流を切って落ちる。どこに貼り付いていても剥がす
func _m_drop() -> void:
	_hover_to = 0.5
	leaps += 1
	_to("y", 4.32, 0.42)
	_pair("pet", -15.0, 0.4)
	_pair("jet", 0.12, 0.35)
	_to("skid", 30.0, 0.3)
	_pair("s", 9.0, 0.4)
	_to("flap", 52.0, 0.3)
	fire.sound("alarm", 2.0)
	_at(0.55, func() -> void:                  # 噴き上がる。足元の相手は外へ押される
		solid = false
		_pair("jet", 1.9, 0.06)
		_pair("pet", 14.0, 0.06)
		_to("y", 10.6, 0.62, "out")
		_to("pitch", -6.0, 0.3)
		_push = {"at": ground().origin, "power": 1.0, "left": 0.5, "reach": 8.0}
		for n: String in Actor.SIDES:
			fire.dust.thud(_flat(_actor.nozzle(n).origin), 1.5)
		fire.sound("ignite", 4.0))
	_track["hunt"] = [0.75, 1.46]
	_face(120.0, 1.4)
	_at(1.10, func() -> void:
		_pair("jet", 0.8, 0.3)
		_to("pitch", 6.0, 0.4))
	_hold_at = 1.54
	_at(1.60, func() -> void:                  # 噴流が切れて落ちる
		_pair("jet", 0.03, 0.08)
		_to("pitch", 2.0, 0.3)
		_to("skid", 4.0, 0.25)
		_to("y", 10.9, 0.12, "out")
		fire.se.cue("clamp", -12.0, 0.92)
		fire.sound("brake", 2.0, 1.3))
	_at(1.74, func() -> void: _to("y", 4.24, 0.30, "in"))
	_at(2.04, func() -> void:
		solid = true
		fire.wave(ground().origin, "land", 38.0, true, clip, 1.2)
		fire.se.cue("wreck", -10.0, 1.17)
		fire.sound("crash", -2.0)
		_kick("y", -3.4)
		_kick("roll", _rng.randf_range(-18.0, 18.0))
		_to("low", 0.0, 0.2))
	_will(2.04, 2.21, "land")
	_at(2.30, func() -> void:
		_open(1.7, 1.2)                        # 支えの足で座り込んだまま、噴流が戻るまで動けない
		_pair("jet", 0.18, 0.5))
	_at(3.75, func() -> void:
		_pair("jet", 1.0, 0.3)
		fire.sound("ignite", -4.0, 0.8))
	_at(3.95, func() -> void: _relax(0.8))
	_length = 4.6
	_sprung = 9.0


# 10 渦 ----------------------------------------------------------------------
## 腕を畳んだまま、体を大きく傾けて一回りし、床の鉄片を集める。その勢いで腕を振り出し、鉄片の渦を立てる。渦はゆっくり相手へ寄り、少し引き寄せる
func _m_whirl() -> void:
	var count := 2 if furious else 1
	_hover_to = 0.3
	_to("y", 5.35, 0.40, "out")
	_to("roll", 15.0, 0.36, "out")
	_to("pitch", -4.0, 0.3)
	_to("nL", 48.0, 0.35)                       # 左右の足を互い違いに振って、回る力を作る
	_to("nR", -48.0, 0.35)
	_to("slat", 0.0, 0.3)
	_pair("jet", 1.0, 0.3)
	_to("reel", 900.0, 0.9, "in")
	fire.sound("servo", 3.0)
	fire.sound("spool")
	_at(0.30, func() -> void:
		var goal := atan2(_player.x - _root.global_position.x, _player.z - _root.global_position.z)
		_tail = {"kind": "spin", "t": 0.0, "dur": 0.98, "way": -1.0, "turn": TAU - wrapf(goal - _root.rotation.y, -PI, PI), "gone": 0.0, "hit": true}
		# 渦の立つ所は、ここで決まる。まわりの鉄片が、先に震えて集まり始める
		# 機体の正面には立てない。相手の横に立て、足元の送風機と自機を隠さない
		var face := Transform3D(Basis(Vector3.UP, goal), _flat(_root.global_position))
		var far := clampf(_flat(_player - _root.global_position).length() + 1.0, 4.6, 11.0)
		var side := signf(_run.dot(face.basis.x))
		if side == 0.0:
			side = 1.0 if _rng.randf() < 0.5 else -1.0
		for i in count:
			var at := face * Vector3(side * Tuning.gait * (WHIRL_SIDE if i == 0 else -WHIRL_SIDE), 0.0, far)
			_spouts.append([at, fire.scrap.gather(at)])
		fire.se.cue("whoosh", -15.0, 0.64)
		fire.sound("latch", -4.0, 0.7))
	_at(0.72, func() -> void:
		_to("arm", 3.0, 0.62, "in")
		_to("roll", -14.0, 0.56))
	_hold_at = 1.28
	_at(1.30, func() -> void:
		_to("pitch", 32.0, 0.18, "in")
		_to("y", 4.7, 0.25)
		_to("nL", 10.0, 0.3)
		_to("nR", 10.0, 0.3)
		_to("blow", 0.7, 0.12)
		fire.sound("gust", 0.0, 0.8))
	_at(1.46, func() -> void:
		for s: Array in _spouts:
			fire.whirl(s[0], 7.2, s[1])
			fire.dust.thud(s[0], 1.3)
		_spouts.clear()
		# 渦を残して下がる。渦と機体が重なって見えない間を空ける
		_track["back"] = [clampf(6.4 - _gap(_player), 0.0, 5.0), 2.6]
		fire.sound("whirl", 6.0))
	_at(1.76, func() -> void:
		_to("blow", 0.0, 0.3)
		_to("reel", 150.0, 0.8)
		_open(0.8, 1.05)
		_relax(0.9))
	_length = 2.6


## 渦の根元で床が削れ、土が舞う(巻かれて昇る破片は downburst_air.gd)
func _swirl(w: Dictionary, dt: float) -> void:
	w["grit"] = float(w.get("grit", 0.0)) - dt
	if float(w.grit) > 0.0 or float(w.life) - float(w.age) < 0.8:
		return
	w.grit = 0.09
	var a := _rng.randf() * TAU
	var out := Vector3(sin(a), 0.0, cos(a))
	var round_ := Vector3.UP.cross(out)
	fire.dust.drift((w.at as Vector3) + out * _rng.randf_range(0.7, 1.4) + Vector3.UP * 0.12, round_ * 3.4 + out * 0.8 + (w.way as Vector3), _rng.randf_range(0.30, 0.55), _rng.randf_range(0.35, 0.6))


func _advance_whirls(dt: float, player: Vector3) -> void:
	for i in range(fire.whirls.size() - 1, -1, -1):
		var w := fire.whirls[i]
		w.age = float(w.age) + dt
		w.cool = maxf(0.0, float(w.cool) - dt)
		if float(w.age) >= float(w.life):
			fire.se.scatter()
			fire.scrap.scatter(w.slot)
			fire.whirls.remove_at(i)
			continue
		var off := _flat(player) - (w.at as Vector3)
		# 機体の前を横切らない。まず相手の真横へ回り、そこから寄る。機体の幅の中へは入らない
		var mid := _flat(_root.global_position)
		var out := (_flat(player) - mid).normalized()
		var side := Vector3.UP.cross(out)
		var from := (w.at as Vector3) - mid
		var deep := from.dot(out) - (_flat(player) - mid).length()
		var wing := side * (1.0 if from.dot(side) >= 0.0 else -1.0)
		var goal := off if deep > -0.4 else _flat(player) + wing * 3.2 - (w.at as Vector3)
		w.way = (w.way as Vector3).move_toward(goal.normalized() * 1.9 * Tuning.gait, 2.4 * Tuning.gait * dt)
		if from.length() < WHIRL_CLEAR:
			w.way = (w.way as Vector3) + from.normalized() * (WHIRL_CLEAR - from.length()) * 5.0 * dt
		for j in fire.whirls.size():             # 渦どうしは離れる
			if j != i:
				var apart: Vector3 = (w.at as Vector3) - (fire.whirls[j].at as Vector3)
				if apart.length() < 4.0:
					w.way = (w.way as Vector3) + apart.normalized() * 2.4 * dt
		w.at = (w.at as Vector3) + (w.way as Vector3) * dt
		fire.scrap.move(w.slot, w.at)
		_swirl(w, dt)
		if float(w.age) > 0.8 and float(w.cool) <= 0.0 and off.length() < 0.90 + Air.RADIUS and player.y < 1.0:
			w.cool = 1.4
			fire.hit(15.0, off, false, "渦")


# 11 嵐の目 ------------------------------------------------------------------
## 体力が半分になると起こす大技。高く上がって床の一点へ強く吸い寄せ、輪になった衝撃波を外へ広げる。
## 吸われた先の真ん中だけが静かで、当たらない。風に逆らわず、乗るのが答え
func _m_storm() -> void:
	_hover_to = 0.3
	_face(70.0, 1.4)
	_to("y", 4.30, 0.45)                        # 足をそろえて縮み、噴流を絞る
	_to("pitch", -6.0, 0.45)
	_pair("s", -3.0, 0.45)
	_pair("n", 6.0, 0.4)
	_pair("jet", 0.10, 0.35)
	_pair("pet", -15.0, 0.4)
	_to("skid", 40.0, 0.4)
	_to("slat", 46.0, 0.4)
	_heat = 1.2
	fire.sound("alarm", 4.0)
	_at(0.60, func() -> void:                  # 腕は畳んだまま、2本の柱で真上へ昇る
		solid = false
		_to("y", 10.2, 0.85, "out")
		_to("pitch", -14.0, 0.35, "out")
		_pair("jet", 1.9, 0.08)
		_pair("pet", 14.0, 0.06)
		_pair("n", 14.0, 0.3)
		for n: String in Actor.SIDES:
			fire.dust.thud(_flat(_actor.nozzle(n).origin), 1.6)
		fire.sound("ignite", 4.0))
	_at(1.35, func() -> void:                  # 高い所で腕を開き、下を向く
		_to("slat", 0.0, 0.2)
		_to("arm", 4.0, 1.05, "io")
		_to("y", 8.6, 1.0)
		_pair("jet", 1.5, 0.3)
		_pair("s", 5.0, 0.6)
		_to("reel", 1500.0, 1.0, "in")
		_pair("gp", 19.0, 0.8)
		_to("skid", 24.0, 0.8)
		fire.sound("servo", 4.0))
	_at(1.45, func() -> void:
		_to("pitch", 50.0, 0.95)
		_pair("n", -50.0, 0.95)
		_spot = ground().origin + _flat(_player - ground().origin).limit_length(9.0)
		var way := _flat(_spot - ground().origin).normalized()
		_track["swing"] = [atan2(way.x, way.z), 0.8]
		_glide(_spot - way * 8.6, 0.9))
	_at(2.40, func() -> void:
		var m := _actor.mouth()
		_spot = _flat(m.origin + m.basis.y * (m.origin.y / maxf(0.35, -m.basis.y.y)))
		_pull_to = 1.0
		_track["eye"] = true
		fire.sound("spool", 4.0, 0.8))
	var stop := 4.90
	_at(stop, func() -> void:
		_pull_to = 0.0
		_to("reel", 0.0, 0.3, "out")
		_to("pitch", 40.0, 0.4, "out")
		_to("y", 9.3, 0.4, "out")
		fire.sound("brake", 4.0))
	_at(stop + 0.50, func() -> void:
		_to("reel", -1700.0, 0.12)
		_to("pitch", 50.0, 0.14, "in")
		_to("y", 8.0, 0.14, "in"))
	_at(stop + 0.64, func() -> void: _slam("ring", 52.0, 2.0))
	_will(stop + 0.64, stop + 0.80, "ring")
	_at(stop + 1.15, func() -> void:
		_track.erase("eye")
		_to("blow", 0.0, 0.3)
		_to("reel", -100.0, 1.5, "out")
		_to("y", 4.0, 1.0)
		_pair("jet", 0.7, 0.6))
	_at(stop + 1.9, func() -> void:
		solid = true
		_heat = 0.0
		_open(2.2, 1.25))
	_at(stop + 4.0, func() -> void:
		_to("pitch", 0.0, 0.9)
		_pair("n", 20.0, 0.9)
		_pair("gp", 1.0, 0.7)
		_to("arm", 0.0, 1.2)
		_to("y", 4.9, 0.8))
	_length = stop + 5.1


# --- 風 --------------------------------------------------------------------

## 自機を押す風の速さ(m/秒)。踏み出している間は、battle 側で弱める
func wind_at(p: Vector3) -> Vector3:
	var out := Vector3.ZERO
	var at := _flat(p)
	if _pull > 0.01:
		var goal := _pull_goal()
		var off := goal - at
		var far := off.length()
		var storm: bool = _track.has("eye")
		if storm or absf(_bearing(p)) < 82.0 or far < 2.0:
			var force := (1.0 - smoothstep(9.0, 15.0, far)) if not storm else 1.15 * (1.0 - smoothstep(13.0, 20.0, far))
			out += off.normalized() * PULL * force * _pull * smoothstep(0.3, 1.6, far)
	if not _push.is_empty():
		var off := at - (_push.at as Vector3)
		var far := off.length()
		if not _push.has("ahead") or off.normalized().dot(_push.ahead) > 0.55:
			out += off.normalized() * PUSH * float(_push.power) * (1.0 - smoothstep(float(_push.reach) * 0.55, _push.reach, far))
	for w in fire.whirls:
		var off := (w.at as Vector3) - at
		var far := off.length()
		if far > 0.6 and float(w.age) > 0.8:
			out += off.normalized() * 1.1 * (1.0 - smoothstep(1.6, 3.6, far))
	return out * Tuning.gale


## 吸い寄せる先。巨大送風機の真下の、少し前
func _pull_goal() -> Vector3:
	if _track.has("eye"):
		return _spot
	return ground() * Vector3(0.0, 0.0, 5.2)


func _advance_wind(dt: float, player: Vector3) -> void:
	_pull = move_toward(_pull, _pull_to, dt * (3.0 if _pull_to > _pull else 6.0))
	if not _push.is_empty():
		_push.left = float(_push.left) - dt
		_push.power = clampf(float(_push.left) / 0.4, 0.0, 1.0)
		if float(_push.left) <= 0.0:
			_push = {}
	# 吸う風は、床の土ぼこりが送風機へ流れて行くのが見える
	if _pull > 0.3:
		_drift -= dt
		if _drift <= 0.0:
			_drift = 0.045
			var goal := _pull_goal()
			var storm: bool = _track.has("eye")
			for i in 2:
				var a := _rng.randf_range(-1.35, 1.35) + _root.rotation.y if not storm else _rng.randf() * TAU
				var far := _rng.randf_range(3.4, 10.5)
				var at := goal + Vector3(sin(a), 0, cos(a)) * far
				var way := (goal - at).normalized()
				if storm:                          # 渦を巻いて集まる。真ん中には土ぼこりが入らない
					way = (way + Vector3.UP.cross(way) * 1.1).normalized()
				fire.haze.drift(at + Vector3.UP * 0.12, way * _rng.randf_range(4.0, 7.5), _rng.randf_range(0.24, 0.52), _rng.randf_range(0.45, 0.8))


# --- 選び方 ------------------------------------------------------------------

func _choices() -> Array:
	var off := absf(_bearing(_player))
	var gap := _gap(_player)
	var out: Array = []
	if off < 50.0:
		if gap > 1.2 and gap < 9.0:
			out.append([1, 1.5])
		if gap > 4.2:
			out.append([2, 1.3 + 0.5 * minf(_far, 3.0)])
		out.append([3, 1.4 if gap > 4.0 else 0.8])
		out.append([4, 1.1 if gap > 2.6 else 0.6])
		if gap < 16.0 and _lost() < 2:          # 遠い相手には、間合いを詰める技になる
			out.append([5, 3.4 if gap > 9.0 else (1.3 if gap > 2.4 else 0.8)])
		if gap < 2.0:
			out.append([7, 1.6 + 0.5 * minf(_hug, 3.0)])
	elif off > 68.0 and gap < 4.0:              # 横に張り付いた相手も、腕の尾が届く
		out.append([8, 2.4 if off > 105.0 else 1.5])
	if off >= 50.0 and off < 115.0 and gap < 2.4:
		out.append([7, 1.3 + 0.5 * minf(_hug, 3.0)])
	if off < 115.0 and gap < 2.2 and _lost() < 2 and fire.whirls.is_empty():     # 渦が、上げた足の合図に重なる間は踏まない
		out.append([6, 1.3])
	if off >= 50.0 and gap > 4.0 and _lost() < 2:
		out.append([5, 0.6])
	if _sprung <= 0.0 and _lost() < 2 and (_hug > 2.0 or _astern > 2.0):
		out.append([9, 1.2 + 0.8 * minf(maxf(_hug, _astern), 4.0)])
	if fire.whirls.is_empty() and off < 60.0 and gap > 2.0:
		out.append([10, 1.2 if furious else 0.35])
	if furious and gap > 1.0 and not 11 in _recent:
		out.append([11, 0.25])
	if out.is_empty():                          # どの向きでも、向き直りから始まる技が必ず1つ残る
		out.append([8 if gap < 4.0 else 3, 1.0])
	return out


func _choose() -> bool:
	var bag := _choices()
	var total := 0.0
	for c: Array in bag:
		var w := float(c[1])
		if not _recent.is_empty() and _recent[0] == c[0]:
			w = 0.0 if bag.size() > 1 else 0.4      # 同じ技を続けない
		elif c[0] in _recent:
			w *= 0.35
		c[1] = w
		total += w
	if total <= 0.0:
		return false
	var roll := _rng.randf() * total
	for c: Array in bag:
		roll -= float(c[1])
		if roll <= 0.0 and float(c[1]) > 0.0:
			_begin(c[0])
			return true
	return false


# --- 時計 --------------------------------------------------------------------

## 出撃前。支えの足で座り、灯りも羽根も止まっている
func lie_in_wait() -> void:
	phase = "wait"
	_val.merge({"y": 4.24, "skid": 4.0, "jetL": 0.0, "jetR": 0.0, "reel": 0.0, "nL": 0.0, "nR": 0.0, "sL": 8.0, "sR": 8.0,
		"petL": -14.0, "petR": -14.0, "gpL": -10.0, "gpR": -10.0, "slat": 0.0}, true)
	_lights = 0.0
	_lights_to = 0.0
	_pose(0.0)
	_shine(0.0)


## 登場。噴流が点いて浮き上がり、腕を起こして一度吹き、構えに戻る
func begin() -> void:
	if phase not in ["stopped", "wait"]:
		return
	_clear_act()
	fire.se.active = true
	phase = "entry"
	clip = "登場"
	clip_time = 0.0
	_at(0.25, func() -> void:
		_lights_to = 1.0
		fire.se.cue("arrival", -11.0)
		_to("reel", 300.0, 1.2, "in")
		fire.sound("spool", 0.0, 0.7))
	_at(0.75, func() -> void:
		_pair("jet", 1.3, 0.15)
		_pair("pet", 12.0, 0.15)
		_to("y", 5.5, 0.9, "back")
		_to("skid", 58.0, 0.7)
		_push = {"at": ground().origin, "power": 0.7, "left": 0.5, "reach": 9.0}
		for n: String in Actor.SIDES:
			fire.dust.thud(_flat(_actor.nozzle(n).origin), 1.5)
		fire.sound("ignite", 2.0))
	_at(1.05, func() -> void:
		_to("arm", 3.0, 1.0)
		_to("pitch", -10.0, 0.6)
		_pair("gp", 14.0, 0.6)
		fire.sound("servo", 4.0))
	_at(1.95, func() -> void:
		_to("pitch", 26.0, 0.22, "in")
		_to("reel", -1400.0, 0.2)
		_to("blow", 1.0, 0.15)
		_to("slat", 40.0, 0.2)
		fire.sound("gust", 4.0))
	_at(2.55, func() -> void:
		_to("blow", 0.0, 0.3)
		_relax(0.95))
	_length = 3.45


func arriving() -> bool:
	return phase in ["wait", "stopped"] or phase == "entry" and clip_time < 1.0


## 当たる攻撃がこの後に残っているか。避けの入力を先に通す合図
func menacing() -> bool:
	for a in alerts:
		if float(a.eta) < 1.4:
			return true
	return false


## 斬った時の倍率。吹き切って下がった巨大送風機は、羽根の中心がむき出しになる
func open_rate(from: Vector3, pierce := 0.0) -> float:
	# 構えている間は装甲の羽板が閉じていて通りにくい。隙の間は開いて、深く入る
	var rate := slack_rate * Tuning.bare if slack > 0.0 else maxf(Tuning.shut, pierce)
	if hub_near(from):
		rate *= Tuning.hub
	return rate


func hub_down() -> bool:
	return slack > 0.0 and float(_val.arm) > 3.5 and float(_val.y) < 5.0


func select_attack(n: int) -> void:
	automatic = false
	_forced = n
	if phase == "idle":
		_wait = 0.0


func set_automatic(on: bool) -> void:
	automatic = on


## 送風機が壊れた、よろけた
func interrupt(left: bool, right: bool, defeat := false) -> void:
	if phase in ["fall", "stopped"]:
		return
	var gone := ""
	for n: String in Actor.SIDES:
		var whole := left if n == "L" else right
		if not broken[n] and not whole:
			gone = n
			broken[n] = true
	if id > 0:                                  # 途中で止められた技も、出した技に数える
		_note(id)
	_clear_act()
	chase.drop()
	_lights_to = 1.25 if furious else 1.0
	_velocity *= 0.3
	id = 0
	phase = "hurt"
	clip = "送風機破損" if gone != "" else "よろけ"
	clip_time = 0.0
	_heat = 0.0
	_lights = 0.35
	_to("blow", 0.0, 0.15)
	_to("reel", 60.0, 0.5)
	_to("barrel", 0.0, 0.5)
	if float(_val.arm) > 0.01:
		_to("arm", 0.0, 0.6 + 0.30 * float(_val.arm))
	if gone != "":
		_wreck(gone)
	else:
		_length = 1.30
		_to("pitch", -9.0, 0.16, "out")
		_to("y", 4.35, 0.24, "out")
		_to("yaw", 0.0, 0.4)
		_pair("jet", 0.25, 0.1)
		_pair("n", 10.0, 0.3)
		_kick("roll", _rng.randf_range(-70.0, 70.0))
		_kick("pitch", -40.0)
		if not defeat:
			fire.se.cue("stall", -11.0)
			fire.sound("stomp", -5.0)
		_at(0.45, func() -> void: _pair("jet", 1.0, 0.2))
		_at(0.65, func() -> void: _relax(0.6))


## 片方の送風機が死に、その側から床へ落ちる。残った1基で、傾いたまま浮き直す
func _wreck(n: String) -> void:
	var s: float = Actor.SIDES[n]
	_length = 3.9
	var at := _actor.part("Nac_" + n).origin
	var side := ground().basis.x * s
	_shed("Shield_" + n, side * 3.4 + _ahead() * 1.6 + Vector3.UP * 6.0, 3.6, 3.2)
	for k in [3, 4, 5, 9]:
		_shed("Petal%d_%s" % [k, n], side * _rng.randf_range(1.0, 4.0) + _ahead() * _rng.randf_range(-3.0, 2.0) + Vector3.UP * _rng.randf_range(2.5, 6.0), 8.0, 2.4)
	fire.sparks(at, (side + Vector3.UP * 0.6).normalized(), 20)
	var group := 1 if n == "L" else 2
	_actor.look.mood(group, 0, 0.0)
	_actor.look.mood(group, 2, 0.75)
	fire.dust.shatter(at, ground().basis * Vector3(s, 0.3, 0.6))
	fire.muzzle(at, ground().basis * Vector3(s, 0.4, 0.3).normalized(), 1.2)
	fire.se.cue("rupture", -7.0, 1.03 if n == "L" else 0.95)
	fire.sound("crash", -3.0)
	_to("jet" + n, 0.0, 0.05)
	_to("pitch", 4.0, 0.3)
	_to("yaw", 0.0, 0.5)
	_to("roll", -s * 13.0, 0.40, "in")
	_to("y", 4.06, 0.40, "in")
	_to("s" + n, 2.0, 0.3)
	_to("n" + n, 4.0, 0.4)
	_to("skid", 10.0, 0.3)
	_to("low", 0.0, 0.2)
	_to("door", 0.0, 0.3)
	_at(0.40, func() -> void:
		var spot := _flat(_actor.part("Nac_" + n).origin)
		fire.dust.collapse(spot, Vector2(1.7, 1.7))
		fire.sound("stomp", 2.0)
		jolts.append([spot, 0.9])
		_kick("roll", s * 42.0)
		_kick("y", 2.4))
	_at(0.45, func() -> void: _open(2.7, 1.3))
	_at(2.95, func() -> void:
		for m: String in Actor.SIDES:
			if not broken[m]:
				_to("jet" + m, 1.4, 0.2)
		if _lost() < 2:
			fire.se.cue("stall", -14.0, 1.19)
			fire.sound("ignite", -2.0, 0.8))
	_at(3.10, func() -> void: _relax(0.8))


## 部品が外れて飛ぶ。turn は回る速さ(ラジアン/秒)。stay 秒の後、床へ沈む(0 なら残る)
func _shed(joint: String, speed: Vector3, turn: float, stay := 0.0) -> void:
	_actor.look.fling(joint, speed, Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * turn, stay)


## 巨大送風機の羽根が1枚折れて飛ぶ
func _snap(k: int, power: float) -> void:
	var mouth := _actor.mouth()
	var blade: String = _actor.look.blades[k]
	var out := (_actor.look.blade_at(k) as Vector3) - mouth.origin
	out = out.normalized()
	var round_ := mouth.basis.y.normalized().cross(out)
	_shed(blade, (out * 0.6 + round_ * 0.8).normalized() * power + Vector3.UP * 2.6, 9.0)
	fire.sparks(mouth.origin + out * 1.3, round_, 12)
	fire.se.cue("blade", -11.0, 0.83 + float(k) * 0.067)
	fire.sound("latch", -2.0, 0.7)


## 撃破。噴流が片方ずつ消え、前へつんのめって落ち、腕が巨大送風機の重さで倒れる
func fall() -> void:
	interrupt(not broken.L, not broken.R, true)
	_clear_act()
	phase = "fall"
	clip = "撃破"
	clip_time = 0.0
	_tween.clear()
	fire.clear()
	_lights = 1.6
	_lights_to = 0.0
	var s := 1.0 if not broken.L else -1.0
	var n := "L" if s > 0.0 else "R"
	_to("jet" + n, 0.0, 0.1)
	_to("jet" + ("R" if n == "L" else "L"), 1.5, 0.1)
	_to("reel", 700.0, 0.6)
	_to("pitch", -12.0, 0.5, "out")
	_to("y", 5.5, 0.55, "out")
	_to("roll", -s * 9.0, 0.6)
	_to("yaw", s * 16.0, 1.1)
	_to("door", 70.0, 0.3)
	_to("arm", 2.6, 1.25)
	fire.se.cue("detonate", -5.0)
	fire.sound("crash", -4.0)
	fire.muzzle(_actor.part("Nac_" + n).origin, Vector3.UP, 1.4)
	_at(0.62, func() -> void:
		_pair("jet", 0.0, 0.2)
		_to("y", 4.34, 0.50, "in")
		_to("pitch", 7.0, 0.50, "in")
		_to("roll", -s * 4.5, 0.50, "in")
		_to("door", 0.0, 0.4)
		_to("skid", 50.0, 0.4)
		_pair("gp", 20.0, 0.6)
		_pair("n", 0.0, 0.5))
	_at(1.12, func() -> void:
		fire.se.cue("collapse", -10.0)
		fire.sound("stomp", 1.0)
		fire.dust.collapse(ground() * Vector3(0, 0, 0), Vector2(4.4, 2.4))
		_kick("y", 2.4)
		_kick("roll", s * 14.0)
		jolts.append([_flat(_root.global_position), 1.2])
		_to("reel", 220.0, 2.6, "out"))
	_at(1.40, func() -> void:                  # 腕が支えを失い、巨大送風機の重さで、体ごと前へ突っ伏す
		_to("arm", 4.0, 0.85, "in")
		_to("pitch", 51.0, 0.95, "in")
		_to("y", 2.98, 0.95, "in")
		_to("roll", 0.0, 0.95, "in")
		_to("yaw", s * 8.0, 0.95, "in")
		_to("gyR", 15.0, 0.9, "in")              # 砲は力が抜けて、外へ開いて垂れる
		_to("gyL", 12.0, 0.9, "in")
		_pair("s", 4.0, 0.6)
		_pair("n", -50.0, 0.95, "in"))
	_at(2.35, func() -> void:
		var m := _flat(_actor.mouth().origin)
		_kick("pitch", -30.0)
		_kick("y", 1.8)
		fire.se.cue("wreck", -8.0)
		fire.se.cue("dying", -10.0)
		fire.sound("crash", -3.0, 0.85)
		fire.dust.thud(m, 1.8)
		jolts.append([m, 1.0])
		_to("reel", 0.0, 1.9, "out"))
	for i in 46:
		_at(0.25 + 0.10 * i, func() -> void:
			fire.soot.column(_actor.part("Nac_" + n).origin + Vector3.UP * 1.35)
			if clip_time > 2.3:
				fire.soot.column(ground() * Vector3(_rng.randf_range(-1.2, 1.2), 0.0, -1.4) + Vector3.UP * 4.6))
	# 装甲が剥がれ、回っていた巨大送風機の羽根が、枠に当たって1枚ずつ折れる
	var side := ground().basis.x * s
	_shed("Shield_" + n, side * 4.0 + _ahead() * 2.2 + Vector3.UP * 5.5, 4.0)
	_shed("Door_" + n, side * 3.0 + _ahead() * 3.0 + Vector3.UP * 4.0, 6.0)
	for k in [2, 3, 4, 8, 10]:
		_shed("Petal%d_%s" % [k, n], side * _rng.randf_range(1.0, 5.0) + _ahead() * _rng.randf_range(-3.0, 3.0) + Vector3.UP * _rng.randf_range(2.0, 6.0), 8.0)
	fire.sparks(_actor.part("Nac_" + n).origin, (side + Vector3.UP * 0.5).normalized(), 26)
	_actor.look.mood(1 if n == "L" else 2, 2, 0.75)
	_at(0.55, func() -> void: _snap(0, 7.0))
	_at(0.68, func() -> void: _snap(3, 8.5))
	_at(1.12, func() -> void:
		var m := "R" if n == "L" else "L"
		_shed("Shield_" + m, ground().basis.x * -s * 3.2 + _ahead() * 2.6 + Vector3.UP * 3.6, 3.4)
		_shed("Skid_" + n, side * 3.0 + Vector3.UP * 3.0, 6.0)
		_shed("Slat2_" + n, _ahead() * 4.0 + side * 1.5 + Vector3.UP * 4.0, 7.0)
		fire.sparks(_flat(_actor.part("Nac_" + n).origin) + Vector3.UP * 0.3, Vector3.UP, 18))
	_at(1.20, func() -> void: _snap(5, 6.0))
	_at(2.35, func() -> void:
		for k in [1, 6]:
			_snap(k, 5.0)
		_actor.look.mood(0, 2, 0.35)             # 煤で黒ずむ
		_actor.look.mood(3, 2, 0.45)
		_shed("Fin_L", ground().basis.x * 3.0 + Vector3.UP * 4.0, 6.0)
		_shed("Door_" + ("R" if n == "L" else "L"), ground().basis.x * -s * 3.0 + _ahead() * 2.0 + Vector3.UP * 3.0, 5.0)
		fire.sparks(_flat(_actor.mouth().origin) + Vector3.UP * 0.4, Vector3.UP, 30))
	for k in 5:                                # 止まった後も、裂けた配線から時々散る
		_at(2.9 + 0.42 * k + 0.2 * _rng.randf(), func() -> void:
			fire.se.cue("arc", -15.0, 0.84 + float(k) * 0.085)
			fire.sparks(_actor.part("Body") * Vector3(_rng.randf_range(-1.4, 1.4), 0.4, 0.9), Vector3.UP, 7))
	# 前へ突っ伏すので、浮いている間に後ろへ流れて、近くの相手に被さらない間を空ける
	var off := _flat(_root.global_position - _player)
	if off.length() < 9.4:
		var back := off.normalized() if off.length() > 0.5 else -_ahead()
		_glide(_flat(_player) + back * 9.4, 1.25, "out")
	_events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_length = 99.0


func fall_time() -> float:
	return 4.4


## 自機が倒れた後。今の技を終えたら、浮いたまま見下ろす
func stand_down() -> void:
	_over = true


func stop() -> void:
	phase = "stopped"
	fire.clear()


func advance(dt: float, player: Vector3, stunned: bool) -> void:
	if dt <= 0.0 or phase == "stopped":
		return
	if phase == "wait":
		_pose(0.0)
		return
	_clock += dt
	if _player_last.is_finite():
		var run := _flat(player - _player_last) / dt
		_run = _run.lerp(run.limit_length(5.0), 1.0 - exp(-dt * 9.0))
	_player_last = player
	_player = player
	var gap := _gap(player)
	_hug = _hug + dt if gap < 1.8 else maxf(0.0, _hug - dt * 1.5)
	_astern = _astern + dt if absf(_bearing(player)) > 95.0 else maxf(0.0, _astern - dt * 3.0)
	_far = _far + dt if gap > 6.0 else maxf(0.0, _far - dt * 2.0)
	_sprung = maxf(0.0, _sprung - dt)
	slack = maxf(0.0, slack - dt)
	chase.tick(dt)
	if phase == "attack" and id != 11 and _bullets.is_empty() and _beam.is_empty() and _rush.is_empty() and _tail.is_empty() and chase.spent(_strikes, clip_time):
		_note(id)                                # 当たりは済んだ。構え直しを飛ばして追撃へ
		_rest(0.0)
	var pace := Tuning.tempo * (Tuning.fury_tempo if furious else 1.0) if phase == "attack" else 1.0
	match phase:
		"idle":
			_think(dt, stunned)
		"attack", "entry", "hurt", "fall":
			if not (stunned and phase == "attack"):
				_play(dt * pace)
	_steer(dt)
	_advance_values(dt * pace)
	_advance_springs(dt)
	_advance_slide(dt * pace)
	if phase != "fall":
		_advance_rush(dt * pace, player)
		_advance_tail(dt * pace, player)
	_pose(dt)
	if phase != "fall":
		_advance_beam(dt * pace, player)
		_advance_bullets(dt * pace, player)
	_advance_wind(dt, player)
	_advance_whirls(dt, player)
	fire.advance(dt, player)
	_look_around(dt)
	fire.se.drive(dt, _actor.q, _val, broken, _pull, fire.scrap.columns.size(), gap, phase == "fall")
	_foresee()


## 技の列を進める。当たる直前の溜めだけ、毎回少し長さが変わる
func _play(dt: float) -> void:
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
			_rest(0.45 if phase == "entry" else 0.25)


func _think(dt: float, stunned: bool) -> void:
	if stunned or _over:
		_want = Vector3.ZERO
		_spin = 0.0
		return
	_wait -= dt
	var gap := _gap(_player)
	var turn := _bearing(_player)
	if chase.on and _pursue(dt, gap, turn):
		return
	_orbit_swap -= dt
	if _orbit_swap <= 0.0:
		_orbit_swap = _rng.randf_range(1.6, 3.6)
		_orbit = 1.0 if _rng.randf() < 0.5 else -1.0
	# 5〜8mの間合いを、横へ流れながら保つ
	var out := _flat(_player - _root.global_position).normalized()
	var side := Vector3.UP.cross(out) * _orbit
	var slow := 1.0 - 0.25 * _lost()
	var want := side * 1.5
	if gap > 13.0:                              # 逃げる相手は、噴流を吹かして追う
		want += out * 8.0 * Tuning.gait
	elif gap > 9.0:
		want += out * 3.6
	elif gap > 6.5:
		want += out * 1.4
	elif gap < 4.0:
		want -= out * 2.8
	_want = want * slow
	# 横や後ろへ回られるほど、急いで向き直る
	var rate := deg_to_rad(TURN * Tuning.gait * (1.15 if furious else 1.0) * slow * (1.0 + 0.35 * smoothstep(45.0, 80.0, absf(turn))))
	_spin = move_toward(_spin, clampf(deg_to_rad(turn) * 2.0, -rate, rate) if absf(turn) > 3.0 else 0.0, dt * 2.6)
	if _wait > 0.0:
		return
	if _forced != 0:
		var n := _forced
		_forced = 0
		_begin(n)
		return
	if not automatic:
		return
	if gap > 13.0:                              # 遠すぎる相手には撃たず、追いついてから仕掛ける
		return
	if not furious and health <= Tuning.fury:
		furious = true
		_lights_to = 1.25
		_begin(11)
		return
	if not _choose():
		_wait = 0.2


## 戦場から: 盾が割れた。stun 秒、相手は動けない
func crack(stun: float) -> void:
	if _over or not automatic:
		return
	chase.crack(stun, Tuning.mercy)
	_lights_to = 1.9
	fire.sound("alarm", 1.0, 1.25)


const CHASE_LEAD := {3: 1.15, 5: 1.34, 6: 0.98, 7: 1.16, 8: 0.95}
## 膝をついた相手へ滑り寄り、足が届けば踏む。届かなければ2本の噴流で焼き抜ける。true の間は、ふだんの間合いの取り方をしない
func _pursue(dt: float, gap: float, turn: float) -> bool:
	var off := absf(turn)
	var far := _apart(_player)
	var n := 3
	if not _recent.is_empty() and _recent[0] == 6 and gap < 2.6 and off < 45.0:
		n = 7                                    # 踏んで割った後は、2本の足をそろえて噴き飛ばす
	elif _lost() < 2 and far < 7.4 and fire.whirls.is_empty():
		n = 6
	elif off > 68.0 and gap < 4.0:
		n = 8
	elif gap < 2.0:
		n = 7
	elif _lost() < 2 and off < 60.0:
		n = 5
	var lead: float = CHASE_LEAD[n] / (Tuning.tempo * (Tuning.fury_tempo if furious else 1.0))
	if chase.missed(lead) or far > 20.0:
		chase.drop()
		_lights_to = 1.25 if furious else 1.0
		return false
	var out := _flat(_player - _root.global_position).normalized()
	_want = out * clampf((far - 4.4) * 3.0, -4.0, 8.0)
	_velocity = _velocity.move_toward(_want, dt * 9.0)
	var rate := deg_to_rad(105.0)
	_spin = move_toward(_spin, clampf(deg_to_rad(turn) * 3.0, -rate, rate) if off > 3.0 else 0.0, dt * 6.0)
	if chase.ready(lead):
		chase.go()
		fire.se.cue("pursuit", -10.0)
		_begin(n)
	return true


## 向きと進み。浮いているので、速さはゆっくり変わる
func _steer(dt: float) -> void:
	if phase == "attack" or phase == "entry":
		_spin = 0.0
		if _track.has("swing"):
			var w: Array = _track.swing
			var left := float(w[1])
			var gap := wrapf(float(w[0]) - _root.rotation.y, -PI, PI)
			_spin = gap / maxf(left, dt)
			w[1] = left - dt
			if left <= dt:
				_track.erase("swing")
		elif _track.has("face") and clip_time < float(_track.face[1]) and _hold <= 0.0:
			var goal := _player + _run * float(_track.face[2])
			var rate := deg_to_rad(float(_track.face[0]))
			_spin = clampf(deg_to_rad(_bearing(goal)) * 5.0, -rate, rate)
		if _track.has("orbit"):
			var out := _flat(_player - _root.global_position).normalized()
			var gap := _gap(_player)
			_want = Vector3.UP.cross(out) * float(_track.orbit[0]) + out * (1.6 if gap > 8.0 else (-1.8 if gap < 5.0 else 0.0))
		elif _track.has("pursue") and clip_time > 0.45:
			# 相手が横へ走る速さに合わせて並ぶ。体は進む向きへ傾く
			var out := _flat(_player - _root.global_position).normalized()
			var side := Vector3.UP.cross(out)
			var gap := _gap(_player)
			_track.pursue = lerpf(float(_track.pursue), clampf(_run.dot(side) * 1.15, -5.0 * Tuning.gait, 5.0 * Tuning.gait), 1.0 - exp(-dt * 7.0))
			_want = side * float(_track.pursue) + out * (2.6 if gap > 7.0 else (-2.2 if gap < 3.6 else 0.0))
			_velocity = _velocity.move_toward(_want, dt * 13.0)
			if clip_time > 0.80:                 # 溜めの傾きから、すべる向きへ大きく傾き直す
				_tween.erase("roll")
				_val.roll = lerpf(_val.roll, float(_track.pursue) * -2.6, 1.0 - exp(-dt * 6.0))
		elif _track.has("hunt") and clip_time > float(_track.hunt[0]) and clip_time < float(_track.hunt[1]):
			var off := _flat(_player + _run * (0.15 + Tuning.lead) - _root.global_position)
			_want = (off * 5.0).limit_length(9.0 * Tuning.gait)
			_velocity = _velocity.move_toward(_want, dt * 26.0)
		elif _track.has("back") and clip_time < float(_track.back[1]):
			_want = -_ahead() * float(_track.back[0])
			_velocity = _velocity.move_toward(_want, dt * 14.0)
		else:
			_want = Vector3.ZERO
			if _track.has("hunt") and clip_time >= float(_track.hunt[1]):
				_velocity = _velocity.move_toward(Vector3.ZERO, dt * 60.0)
		if _track.has("gun"):
			_lay(dt)
	elif phase in ["hurt", "fall"]:
		_want = Vector3.ZERO
		_spin = 0.0
	var before := _velocity
	if _rush.is_empty() or float(_rush.wait) > 0.0:
		_velocity = _velocity.move_toward(_want, dt * (5.5 if phase != "fall" else 8.0))
		_root.global_position += _velocity * dt
	_root.rotation.y = wrapf(_root.rotation.y + _spin * dt, -PI, PI)
	# 送風機は速さの変化へすぐ向き、体はあとから傾く
	var back := ground().basis.inverse()
	var push := back * ((_velocity - before) / dt)
	var move := back * _velocity
	var goal := [clampf(push.z * 5.0 + move.z * 4.0, -46.0, 40.0), clampf(push.z * 1.6 + move.z * 1.7, -12.0, 13.0), clampf(-push.x * 1.8 - move.x * 2.4, -13.0, 13.0), clampf(rad_to_deg(_spin) * 0.45, -26.0, 26.0)]
	var quick := [7.0, 2.6, 2.6, 6.0]
	for i in 4:
		_lean[i] = lerpf(_lean[i], goal[i], 1.0 - exp(-dt * float(quick[i])))
	_hover = move_toward(_hover, _hover_to if phase != "fall" else 0.0, dt * 2.5)


func _advance_slide(dt: float) -> void:
	if _slide.is_empty():
		return
	_slide.t = minf(float(_slide.t) + dt, _slide.dur)
	var at := (_slide.from as Vector3).lerp(_slide.to, _curve(float(_slide.t) / float(_slide.dur), _slide.ease))
	_root.global_position = Vector3(at.x, _root.global_position.y, at.z)
	_velocity = Vector3.ZERO
	if _slide.t >= _slide.dur:
		_slide = {}


func _pose(dt: float) -> void:
	var q := _actor.q
	for key: String in REST:
		if q.has(key):
			q[key] = _val[key]
	var alive := phase not in ["fall", "wait"]
	var sway := _hover if alive else 0.0
	q.y = float(_val.y) + float(_spring.y[0]) + 0.09 * sin(_clock * 2.6) * sway
	q.z = float(_val.z) + float(_spring.z[0])
	q.yaw = float(_val.yaw) + float(_spring.yaw[0])
	q.pitch = float(_val.pitch) + float(_spring.pitch[0]) + float(_lean[1]) * _hover + 0.9 * sin(_clock * 2.6 - 0.7) * sway
	q.roll = float(_val.roll) + float(_spring.roll[0]) + float(_lean[2]) * _hover + 1.0 * sin(_clock * 1.7) * sway
	q.nL = clampf(float(_val.nL) + (float(_lean[0]) - float(_lean[3])) * _hover + 1.8 * sin(_clock * 2.6 + 0.8) * sway, -92.0, 60.0)
	q.nR = clampf(float(_val.nR) + (float(_lean[0]) + float(_lean[3])) * _hover + 1.8 * sin(_clock * 2.6 + 1.1) * sway, -92.0, 60.0)
	for n: String in Actor.SIDES:
		q["s" + n] = clampf(q["s" + n], -4.0, 10.0 if absf(q["n" + n]) <= 30.0 else 6.0 + 4.0 * clampf((40.0 - absf(q["n" + n])) / 10.0, 0.0, 1.0))
		q["v" + n] = 1.8 * sin(_clock * 3.2 + (0.0 if n == "L" else 1.0)) * sway
		if float(_val["jet" + n]) > 1.3:          # 強く吹かしている間は、花びらと機体が震える
			q["pet" + n] = float(q["pet" + n]) + 1.2 * sin(_clock * 97.0)
			q.roll += 0.25 * sin(_clock * 81.0)
		_actor.fan[n] = fposmod(float(_actor.fan[n]) + dt * (0.0 if broken[n] else 260.0 + 1200.0 * minf(1.0, float(_val["jet" + n]))), 360.0) if float(_val["jet" + n]) > 0.02 else _actor.fan[n]
	if _pull > 0.3 or float(_val.blow) > 0.3:
		q.arm = float(q.arm) + 0.006 * sin(_clock * 83.0)
		q.roll += 0.25 * sin(_clock * 77.0)
	q.fin = 5.0 * sin(_clock * 1.7 + 1.0) * sway
	q.flap = float(_val.flap) + 5.0 * absf(sin(_clock * 9.0)) * sway
	q.sight = _sight
	_actor.big = fposmod(_actor.big + float(_val.reel) * dt, 3600.0)
	_actor.spin = fposmod(_actor.spin + float(_val.barrel) * dt, 360.0)
	_actor.pose()


## 測距儀は相手を追い、灯りは落ち着いた明るさへ戻る
func _look_around(dt: float) -> void:
	var goal := clampf(_bearing(_player) - float(_val.yaw), -70.0, 70.0) if phase in ["idle", "attack"] else 0.0
	_sight = move_toward(_sight, lerpf(_sight, goal, 1.0 - exp(-dt * 7.0)), 150.0 * dt)
	_lights = move_toward(_lights, _lights_to, dt * (0.9 if phase == "fall" else 2.4))
	var flick := 0.4 if phase in ["fall", "hurt"] and fmod(_clock * 13.0, 1.0) < 0.35 else 1.0
	if absf(_shown - _lights * flick - _heat * 10.0) > 0.001:
		_shine(_lights * flick)
	for n: String in Actor.SIDES:                 # 壊れた送風機は、煙を引き続ける
		if broken[n] and phase != "fall":
			_smoke -= dt
			if _smoke <= 0.0:
				_smoke = 0.16
				fire.soot.plume(_actor.part("Nac_" + n).origin + Vector3.UP * 0.7, (Vector3.UP - _velocity * 0.12).normalized(), 0.55)


func _shine(level: float) -> void:
	_shown = level + _heat * 10.0
	_actor.look.eye("power", level)
	_actor.look.eye("heat", clampf(_heat, 0.0, 2.0))
	_actor.look.mood(0, 0, clampf(level, 0.0, 1.0))
	_actor.look.mood(3, 0, clampf(level, 0.0, 1.0))


## これから来る当たりを、残りの秒の順にそろえる
func _foresee() -> void:
	alerts.clear()
	if phase == "attack":
		var pace := Tuning.tempo * (Tuning.fury_tempo if furious else 1.0)
		for s in _strikes:
			if clip_time < float(s.until):
				var at := _spot if s.kind in ["slam", "ring"] else ground().origin
				if s.kind == "slam" and clip_time < float(s.t) - 0.52:
					at = _flat(_player)                 # まだ決まっていない。相手の足元へ来る
				if s.has("nozzle"):
					at = _flat(_actor.nozzle(s.nozzle).origin)
				var way := Vector3.ZERO
				if s.has("way"):
					way = Vector3.UP.cross(_flat(_player - _root.global_position).normalized()) * float(s.way)
				alerts.append({"kind": s.kind, "eta": (float(s.t) - clip_time) / pace, "end": (float(s.until) - clip_time) / pace, "key": "%s/%d/%d" % [clip, _seq, s.n], "at": at, "way": way, "lane": s.get("lane", "")})
	for w in fire.whirls:
		var off := _flat(_player) - (w.at as Vector3)
		if float(w.cool) <= 0.0 and off.length() < 2.2:
			alerts.append({"kind": "whirl", "eta": maxf(0.05, (off.length() - 1.1) / 1.8), "end": 0.5, "key": "渦/%d/%d" % [w.id, int(float(w.age) / 1.2)], "at": w.at, "way": Vector3.ZERO, "lane": ""})
	alerts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.eta < b.eta)


## 描くコマごとの、噴流、風、弾、影
func draw(dt: float) -> void:
	var i := 0
	var thrust := 0.0
	for n: String in Actor.SIDES:
		var from := _actor.nozzle(n)
		var p := float(_val["jet" + n])
		fire.jet(i, from, p, 0.92)
		thrust += p * 0.5
		i += 1
		# 噴流が床を打つ所から、低く外へ流れる土ぼこり
		if p > 0.15 and from.basis.y.y > 0.3:
			_wash -= dt * p
			if _wash <= 0.0:
				_wash = 0.055
				var way := -from.basis.y.normalized()
				var spot := _flat(from.origin + way * (from.origin.y / maxf(0.3, -way.y)))
				var near := clampf(1.25 - from.origin.y / 6.0, 0.0, 1.0) * p
				if near > 0.12:
					var a := _rng.randf() * TAU
					var out := Vector3(sin(a), 0, cos(a))
					fire.dust.drift(spot + out * 0.6 + Vector3.UP * 0.10, out * (2.0 + 3.5 * near) + _flat(way) * 3.0, 0.20 + 0.26 * near, 0.45 + 0.25 * near)
	var core := _actor.part("Body")
	var spout := core.basis * Vector3(0.0, -0.64, 1.0).normalized()
	fire.jet(2, Transform3D(Basis(core.basis.x, -spout, core.basis.x.cross(-spout)), core * Vector3(0.0, -0.62, 0.70)), float(_val.jetC), 0.62)
	fire.wind(_actor.mouth(), _pull if _pull > 0.02 else -float(_val.blow), 12.0, dt)
	var gusty := _pull * 0.45 if _pull > 0.05 else 0.0
	var where := _pull_goal() if gusty > 0.0 else Vector3.ZERO
	if not _spouts.is_empty():
		gusty = 0.6
		where = _spouts[0][0]
	fire.scrap.shake = Vector3(where.x, where.z, gusty)
	fire.scrap.draw(dt, _flat(_player))
	# 吹き流し。吸う間は送風機の下へ、吹いた時は外へなびく
	var focus := _pull_goal()
	var force := _pull
	var reach := 20.0 if _track.has("eye") else 15.0
	if not _push.is_empty():
		focus = _push.at
		force = -1.2 * float(_push.power)
		reach = float(_push.reach) + 4.0
	fire.flags.draw(dt, _flat(_player), focus, force, reach, _flat(_root.global_position), minf(1.0, thrust * 0.6))
	fire.start_draw(dt)
	var high := float(_actor.q.y) * Actor.S - 2.9
	fire.shade(_root.global_position, _root.rotation.y, Vector2(4.6, 2.4), high * 0.7)
	fire.commit()
