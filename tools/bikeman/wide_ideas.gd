extends "res://bikeman_gate/bikeman_arc.gd"
## 大薙ぎ1技を、終わり方の違う4つの案で動かす。見比べる動画のためだけの物で、ゲームには入れない。
## 撮る時に、写しの bikeman_battle.gd の Moves をこの台本へ差し替える(tools/bikeman/wide_ideas.py)。
## 形の表は、列ごとに [秒, 値] を並べる。横と向きは、振り抜く向き(画面の右)が+。数字の読み方は still.gd と同じ。
## 列ごとの動き出しの遅れ。車体の向きが先で、主翼、胴、頭の順に追う
const LATE := {"side": -0.02, "deep": -0.02, "up": 0.0, "yaw": 0.0, "roll": 0.0, "swing": 0.03, "sp": 0.06, "sy": 0.06, "hp": 0.11, "hy": 0.11, "ls": 0.05}
var _rows := {}                    # 列 -> [[秒, 値], ...]
var _bite_at := INF                   # 主翼の先が床をつかむ時刻
var _bite_end := INF                   # 先が床から離れる時刻
var _skid := Vector3.ZERO          # 先が床を滑る速さ
var _skid_rub := 0.0               # 滑りが落ちる割合(毎秒)
var _skid_low := 0.0               # 滑りの底の速さ
var _nail := Vector3.ZERO
var _nailed := false
var _slack_at := Vector3.ZERO      # 先を離した時の、表の場所とのずれ
var _spark := 0.0
var _veer := 0.0                    # 相手が動いた分の、見える向きのずれ


func _begin_arc(n: int) -> void:
	_rows = {}
	_bite_at = INF
	_bite_end = INF
	_skid = Vector3.ZERO
	_nailed = false
	_veer = 0.0
	_hold = 0.0
	_hold_goal = 0.0
	super._begin_arc(n)
	clip = "大薙ぎ"


func _a_wide() -> void:
	_idea(1)


func _a_slab() -> void:
	_idea(2)


func _a_axe() -> void:
	_idea(3)


func _a_snake() -> void:
	_idea(4)


## 列 name に [秒, 値] を足す
func _row(key: String, list: Array) -> void:
	var now := _here(key)
	if key == "yaw":
		now = float(list[0][1]) + wrapf(now - float(list[0][1]), -180.0, 180.0)
	_rows[key] = [[0.0, now]] + list


func _here(key: String) -> float:
	var off := _flat(_root.global_position - _mark)
	match key:
		"side": return off.dot(_flank()) * _flow
		"deep": return off.dot(_front)
		"up": return HEIGHT_MID + float(_val.y)
		"yaw": return _yaw_to_key(_root.rotation.y)
		"swing": return float(_val.lp) - float(_val.pitch) + 20.0
		"roll": return -float(_val.roll) * _flow
		"sy": return -float(_val.sy) * _flow
		"hy": return -float(_val.hy) * _flow
	return float(_val[key])


func _idea(n: int) -> void:
	_pull(0.0)
	_keys.append([1.0, 0.0, 4.0, 4.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	match n:
		1: _bite()
		2: _hang_down()
		3: _lay_down()
		4: _scrape()


## 引き(案1と4): 横腹を見せて低く沈み、主翼だけを真上に立てる。頂点で少しだけ粘る
func _raise_wing() -> void:
	_row("side", [[0.55, -5.2], [0.80, -5.9], [1.05, -6.1], [1.35, -2.3], [1.62, 3.0]])
	_row("deep", [[0.55, 4.6], [1.05, 4.7], [1.35, 3.1], [1.62, 3.6]])
	_row("up", [[0.55, 3.5], [0.80, 3.1], [1.05, 2.9], [1.35, 2.3], [1.62, 3.3]])
	_row("yaw", [[0.55, -56.0], [0.80, -72.0], [1.05, -78.0], [1.35, 34.0], [1.62, 76.0]])
	_row("swing", [[0.55, 140.0], [0.80, 174.0], [1.05, 180.0], [1.35, 80.0], [1.62, 104.0]])
	_row("roll", [[0.55, 0.0], [1.05, -6.0], [1.35, 14.0], [1.62, -26.0]])
	_row("sp", [[0.55, 30.0], [0.80, 42.0], [1.05, 46.0], [1.35, 0.0], [1.62, -10.0]])
	_row("sy", [[0.55, 30.0], [1.05, 46.0], [1.35, -36.0], [1.62, -34.0]])
	_row("hp", [[0.55, -12.0], [1.05, -22.0], [1.35, 0.0], [1.62, 6.0]])
	_row("hy", [[1.05, 0.0]])
	_row("ls", [[1.05, 0.0]])


func _more(key: String, list: Array) -> void:
	_rows[key] += list


## 案1 刃を床に噛ませる。先だけが床に残り、体は勢いのまま通り過ぎて、減速しながら伸びていく
func _bite() -> void:
	_raise_wing()
	_hit(1.35, "line", 64.0)
	_bite_at = 1.88
	_bite_end = 3.06
	_skid = Vector3.ZERO
	_more("side", [[1.88, 4.4], [3.06, 6.4], [3.42, 6.6]])
	_more("deep", [[1.88, 3.6], [3.06, 3.0], [3.42, 3.8]])
	_more("up", [[1.88, 3.9], [3.06, 2.6], [3.42, 4.2]])
	_more("yaw", [[1.88, 66.0], [2.30, 42.0], [3.06, 26.0], [3.42, -20.0]])
	_more("swing", [[1.88, 6.0], [2.20, -52.0], [2.60, -64.0], [3.06, -70.0], [3.24, -30.0], [3.42, 10.0]])
	_more("roll", [[1.88, -6.0], [2.25, 10.0], [3.06, 4.0], [3.42, 0.0]])
	_more("sp", [[1.88, 10.0], [2.28, 44.0], [2.66, 14.0], [3.06, 26.0], [3.42, 6.0]])
	_more("sy", [[1.88, -10.0], [2.40, 16.0], [3.06, 0.0]])
	_more("hp", [[1.88, 0.0], [2.34, 30.0], [3.06, -14.0], [3.42, 0.0]])
	_end(1.96, 3.06, 3.42)


## 案2 巻いて、ほどいて、逆さに垂れる。主翼が先に跳ね上がり、胴と頭が遅れて垂れて、振り子のように揺れる
func _hang_down() -> void:
	_row("side", [[0.55, -4.6], [0.80, -5.2], [1.05, -5.4], [1.35, -2.3], [1.62, 2.8], [1.95, 4.4], [2.40, 5.2], [3.06, 5.9], [3.42, 6.2]])
	_row("deep", [[0.55, 5.0], [1.05, 5.0], [1.35, 3.3], [1.62, 3.8], [2.10, 4.3], [3.06, 3.9], [3.42, 3.9]])
	_row("up", [[0.55, 2.7], [0.80, 2.2], [1.05, 2.1], [1.35, 2.5], [1.62, 3.1], [1.95, 3.9], [2.35, 3.2], [3.06, 2.9], [3.42, 4.2]])
	_row("yaw", [[0.55, -128.0], [0.80, -156.0], [1.05, -162.0], [1.35, 36.0], [1.62, 84.0], [1.95, 116.0], [2.40, 134.0], [3.06, 124.0], [3.42, -10.0]])
	_row("swing", [[0.55, 58.0], [0.80, 74.0], [1.05, 78.0], [1.35, 86.0], [1.62, 100.0], [1.95, 160.0], [2.20, 184.0], [2.60, 170.0], [3.06, 176.0], [3.42, 10.0]])
	_row("roll", [[1.05, 0.0], [1.35, 10.0], [1.62, -16.0], [1.95, -20.0], [2.35, 16.0], [2.75, -4.0], [3.06, 2.0], [3.42, 0.0]])
	_row("sp", [[0.55, 42.0], [0.80, 56.0], [1.05, 60.0], [1.35, 0.0], [1.62, -12.0], [2.00, -30.0], [2.40, 20.0], [2.80, 4.0], [3.06, 8.0]])
	_row("sy", [[0.55, -30.0], [1.05, -50.0], [1.35, 36.0], [1.62, 30.0], [2.20, 0.0], [2.60, 18.0], [3.06, 8.0], [3.42, 0.0]])
	_row("hp", [[1.05, 14.0], [1.35, 0.0], [2.20, -20.0], [2.60, 12.0], [3.06, 0.0]])
	_row("hy", [[1.05, 0.0]])
	_row("ls", [[1.05, -10.0], [1.62, 0.0], [2.20, 30.0], [3.06, 24.0], [3.42, 0.0]])
	_hit(1.35, "line", 64.0)
	_end(2.05, 3.06, 3.42)


## 案3 車体を寝かせて滑る。振り抜きで斜め上へ跳ね、そこから寝たまま床すれすれへ落ちて、流れながら減速する
func _lay_down() -> void:
	_row("side", [[0.55, -5.0], [0.80, -5.7], [1.05, -5.9], [1.35, 2.6], [1.62, 3.8], [2.00, 5.0], [2.40, 6.0], [3.06, 6.8], [3.42, 7.0]])
	_row("deep", [[0.55, 4.8], [1.05, 4.8], [1.35, 3.1], [1.62, 4.2], [2.00, 4.3], [3.06, 2.9], [3.42, 3.6]])
	_row("up", [[0.55, 3.7], [0.80, 3.5], [1.05, 3.4], [1.35, 1.9], [1.62, 3.7], [1.72, 3.7], [2.02, 1.75], [2.40, 1.62], [3.06, 1.55], [3.42, 4.2]])
	_row("yaw", [[0.55, 22.0], [0.80, 8.0], [1.05, 2.0], [1.35, 48.0], [1.62, 116.0], [2.02, 142.0], [2.50, 130.0], [3.06, 114.0], [3.42, -10.0]])
	_row("swing", [[0.55, 10.0], [1.35, 6.0], [1.62, 12.0], [2.02, 4.0], [3.06, 14.0], [3.42, 10.0]])
	_row("roll", [[0.55, -92.0], [0.80, -120.0], [1.05, -126.0], [1.35, -84.0], [1.62, -134.0], [2.02, -74.0], [2.40, -82.0], [3.06, -76.0], [3.42, 0.0]])
	_row("sp", [[1.05, 16.0], [1.35, 0.0], [1.62, -14.0], [2.10, 24.0], [2.60, 6.0], [3.06, 10.0]])
	_row("sy", [[1.05, 26.0], [1.35, -26.0], [1.62, -20.0], [2.20, 20.0], [3.06, 0.0]])
	_row("hp", [[1.05, -10.0], [1.62, 0.0], [2.20, 20.0], [3.06, 0.0]])
	_row("hy", [[1.05, 0.0], [2.20, 30.0], [3.06, 10.0], [3.42, 0.0]])
	_row("ls", [[1.05, 0.0], [1.35, -12.0], [2.10, 20.0], [3.06, 6.0], [3.42, 0.0]])
	_hit(1.35, "line", 64.0)
	_end(2.00, 3.06, 3.42)


## 案4 1と3を合わせた形。低く伏せた体が、主翼の先を床に引きずって滑る。刃が床から離れたら終わり
func _scrape() -> void:
	_raise_wing()
	_hit(1.35, "line", 64.0)
	_bite_at = 1.84
	_bite_end = 3.10
	_skid_rub = 3.0
	_skid_low = 1.5
	_skid = Vector3.ONE                 # つかんだ瞬間に、体の速さから決める
	_more("side", [[1.84, 4.2], [3.10, 7.4], [3.44, 7.8]])
	_more("deep", [[1.84, 3.6], [3.10, 2.6], [3.44, 3.6]])
	_more("up", [[1.84, 3.7], [3.10, 1.9], [3.44, 4.2]])
	_more("yaw", [[1.84, 70.0], [2.30, 40.0], [3.10, 20.0], [3.44, -20.0]])
	_more("swing", [[1.84, 4.0], [2.12, -68.0], [2.50, -78.0], [3.10, -80.0], [3.22, -96.0], [3.44, 10.0]])
	_more("roll", [[1.84, -10.0], [2.20, -34.0], [2.70, -24.0], [3.10, -20.0], [3.44, 0.0]])
	_more("sp", [[1.84, 10.0], [2.20, 82.0], [2.60, 66.0], [3.10, 72.0], [3.44, 6.0]])
	_more("sy", [[1.84, -16.0], [2.40, 22.0], [3.10, 6.0], [3.44, 0.0]])
	_more("hp", [[1.84, 0.0], [2.34, -44.0], [3.10, -40.0], [3.44, 0.0]])
	_end(1.94, 3.10, 3.44)


func _end(from: float, until: float, over: float) -> void:
	_at(from, func() -> void:
		stage = "流れ"
		_blade = {})
	_at(until, func() -> void: stage = "引き")
	_length = over


## 列の値。行き過ぎない滑らかな曲線でつなぐ
func _read(key: String, t: float) -> float:
	var list: Array = _rows[key]
	t -= float(LATE[key])
	if t <= float(list[0][0]):
		return float(list[0][1])
	for i in range(1, list.size()):
		if t <= float(list[i][0]):
			var h := float(list[i][0]) - float(list[i - 1][0])
			var u := (t - float(list[i - 1][0])) / h
			var a := float(list[i - 1][1])
			var b := float(list[i][1])
			var m0 := _lean(list, i - 1) * h
			var m1 := _lean(list, i) * h
			var u2 := u * u
			var u3 := u2 * u
			return a * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * (u3 - 2.0 * u2 + u) + b * (3.0 * u2 - 2.0 * u3) + m1 * (u3 - u2)
	return float(list[-1][1])


func _lean(list: Array, i: int) -> float:
	if i == 0 or i == list.size() - 1:
		return 0.0
	var h0 := float(list[i][0]) - float(list[i - 1][0])
	var h1 := float(list[i + 1][0]) - float(list[i][0])
	var d0 := (float(list[i][1]) - float(list[i - 1][1])) / h0
	var d1 := (float(list[i + 1][1]) - float(list[i][1])) / h1
	if d0 * d1 <= 0.0:
		return 0.0
	var w0 := 2.0 * h1 + h0
	var w1 := h1 + 2.0 * h0
	return (w0 + w1) / (w0 / d0 + w1 / d1)


func _steer(dt: float, step: float) -> void:
	if phase != "attack" or low or _rows.is_empty():
		super._steer(dt, step)
		return
	_clock += dt
	_firm = 1.0
	_square = 1.0
	if clip_time < float(_hits[0]) - 0.30:
		_mark += (_player - _mark).limit_length(16.0 * step)
	var was := _root.global_position
	_root.rotation.y = atan2(-_front.x, -_front.z) + deg_to_rad(_read("yaw", clip_time)) * -_flow
	# 振り抜いた後の形は、今の相手から見た向きで決める(避けて動いた分を足す)
	var seen := smoothstep(1.55, 2.05, clip_time)
	if seen > 0.0:
		var a := _flat(was - _mark)
		var b := _flat(was - _player)
		if seen < 1.0:                      # 落ちついた後は、相手を追って回らない
			_veer = lerp_angle(_veer, a.signed_angle_to(b, Vector3.UP), 1.0 - exp(-dt * 9.0))
		_root.rotation.y += _veer * seen
	_val.yaw = 0.0
	_val.y = _read("up", clip_time) - HEIGHT_MID
	var swing := _read("swing", clip_time)
	var share: float = clampf(swing * 0.62 - 12.0, -58.0, 46.0)
	_val.lp = share
	_val.pitch = share + 20.0 - swing
	_val.roll = -_read("roll", clip_time) * _flow
	_val.sp = _read("sp", clip_time)
	_val.sy = -_read("sy", clip_time) * _flow
	_val.hp = _read("hp", clip_time)
	_val.hy = -_read("hy", clip_time) * _flow
	_val.ls = _read("ls", clip_time)
	for key: String in ["yaw", "y", "lp", "pitch", "roll", "sp", "sy", "tw", "hp", "hy", "ls"]:
		_tween.erase(key)
	_val.tw = 0.0
	var at := _mark + _flank() * _read("side", clip_time) * _flow + _front * _read("deep", clip_time)
	at.y = was.y
	if clip_time >= _bite_at and clip_time < _bite_end:
		if not _nailed:
			_nailed = true
			_nail = _actor.tip_point() * Vector3(1, 0, 1) + Vector3.UP * 0.02
			if _skid != Vector3.ZERO:
				_skid = vel.limit_length(13.0)
				fx.grind(1.0)
			else:
				fx.stab(_nail, 0.6, 0.7)
		if _skid != Vector3.ZERO:
			var go := _skid.length()
			go = _skid_low + (go - _skid_low) * exp(-step * _skid_rub)
			# 相手のまわりへ、ゆるく曲がる
			_skid = _skid.normalized().rotated(Vector3.UP, step * 0.55 * _flow) * go
			_nail += _skid * step
			_spark -= step * go
			if _spark < 0.0:
				_spark = 0.22
				fx.sparks(_nail, 5)
			fx.drag(_nail, dt)
		_pin = _nail
		_hold = 1.0
		_hold_goal = 1.0
		# 先を留めて動いた車体の真下へ、機体の場所を合わせる(カメラとロックはこの場所を見る)
		var body := (_actor.skeleton.global_transform * _actor.skeleton.get_bone_global_pose(_actor._bone.body)).origin
		at = Vector3(body.x, was.y, body.z)
		_slack_at = at - (_mark + _flank() * _read("side", clip_time) * _flow + _front * _read("deep", clip_time))
		_slack_at.y = 0.0
	elif _nailed:
		if _hold_goal > 0.0:
			_hold_goal = 0.0
			_hold_rate = 1.0 / 0.16
			fx.grind(0.0)
			fx.pluck(_nail, vel)
		_slack_at *= exp(-step * 5.0)
		at += _slack_at
	_root.global_position = at
	vel = (at - was) / maxf(dt, 0.0001)
	_speed_now = []
	var tall := float(_val.y) + HEIGHT_MID + 2.2 - 7.9
	_rise = lerpf(_rise, clampf(tall, -1.6, 1.3), 1.0 - exp(-dt * 5.0))
	if stage in ["当たり", "振り抜き"] or float(_hits[0]) - clip_time < 0.3 and clip_time < float(_hits[0]):
		fx.sweep(_actor.tip_point(), _actor.hip_point(), false)
