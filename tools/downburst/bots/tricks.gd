extends RefCounted
## 裏をかく役の動き。run.py の --trick 名前 で使う。decide が true を返したコマは、ふだんの考えを飛ばす。false なら腕前どおりに戦う。
## 指でできる事だけを使う: p.run(向き) p.still() p.step(向き) p.tap() p.guard(秒)。
## 見てよい物: p.me() p.boss() p.gap() view.threat()(来ている技) view.opening()(隙の残り秒)。技の表の中身を先読みしない。
var world: Node
var view: RefCounted
var name := ""
var clock := 0.0
var next_tap := 0.0
var _key := ""
var _key_at := 0.0


func setup(w: Node, v: RefCounted, n: String) -> void:
	world = w
	view = v
	name = n


func decide(p: RefCounted, dt: float) -> bool:
	var shielded: Array = preload("res://tools/battle_bots/shield_habits.gd").decide(p, world, view, name)
	if shielded[0]: return shielded[1]
	clock += dt
	var out: Vector3 = (p.me() - p.boss()).normalized()
	var t: Dictionary = view.threat()
	if t.get("key", "") != _key:
		_key = t.get("key", "")
		_key_at = clock
	match name:
		"密着":        # いつも貼り付いて斬り続ける。危ない時だけ、腕前どおりに避ける
			if not t.is_empty(): return false
			if p.gap() > 0.7: p.run(-out)
			_tap(p)
			return true
		"背中":        # 真後ろに居続けて斬る
			if not t.is_empty(): return false
			if absf(_bear(p)) < 130.0 and view.opening() < 0.3: _go(p, 170.0 if _bear(p) >= 0.0 else -170.0, 6.9)
			else: _tap(p)
			return true
		"脇":          # 足元の送風機の真横に居続けて斬る
			if not t.is_empty(): return false
			var side := 1.0 if _bear(p) >= 0.0 else -1.0
			if absf(absf(_bear(p)) - 95.0) > 28.0 and view.opening() < 0.3: _go(p, side * 95.0, 5.4)
			else: _tap(p)
			return true
		"腹":          # 正面のまん中、2基の送風機の間で腹に貼り付く
			if not t.is_empty(): return false
			if absf(_bear(p)) > 14.0 or p.gap() > 1.0: _go(p, 0.0, 2.2)
			else: _tap(p)
			return true
		"隙だけ":      # 6m離れて待ち、大きな隙にだけ飛び込む
			if not t.is_empty(): return false
			if view.opening() > (0.8 if p.gap() > 3.0 else 0.25):
				_tap(p)
				return true
			if world.combat_state != 0: return true
			if p.gap() < 6.0: p.run(out)
			elif p.gap() > 8.0: p.run(-out)
			else: p.run(Vector3.UP.cross(out) * p.circle)
			return true
		"逃げ":        # ずっと遠くへ走る。斬らない
			if not t.is_empty(): return false
			p.run(out)
			return true
		"盾番":        # 貼り付いて斬り続け、構えを見て0.34秒たったら、盾だけで受ける
			if not t.is_empty() and clock - _key_at > 0.34 and float(t.eta) < 0.6:
				p.guard(0.2)
				return true
			if world.guard_active: return true
			_tap(p)
			return true
		"送風機狙い":  # 片方の送風機だけを壊しに行く。両方壊れたら、ふだんどおり
			if not t.is_empty(): return false
			var goal := Vector3.INF
			for id: String in ["fan_l", "fan_r"]:
				if world.target_parts.is_intact(id):
					var c: Vector3 = world.target_parts.get_part_center(id)
					c.y = 0
					if goal == Vector3.INF or c.distance_to(p.me()) < goal.distance_to(p.me()): goal = c
			if goal == Vector3.INF: return false
			var stand: Vector3 = goal + world.target.global_basis.z * 2.0
			if p.me().distance_to(goal) > 2.4: p.run(stand - p.me())
			else: _tap(p)
			return true
		"横封じ":      # 送風機を2基とも壊し、その後は斜め横(55〜103度)に居続けて斬る。壊れた機体は向き直りが遅く、横への技が無い
			if not t.is_empty(): return false
			var both := true
			for id: String in ["fan_l", "fan_r"]:
				if world.target_parts.is_intact(id): both = false
			return _side_hold(p, true) if both else _fans(p)
		"横封じ2":     # 隙の間も横へ回り、機体の端(95度、表面から1m)に貼り付いて斬る。向き直りに合わせて回り続ける
			if not t.is_empty(): return false
			return _side_stick(p, true)
		"横封じ待ち":  # 同じ所に居て、隙でない時は斬らない
			if not t.is_empty(): return false
			return _side_stick(p, view.opening() > 0.3)
		"嵐の裏":      # 嵐の目の間だけ、真ん中へ行かず、浮いた機体の真後ろへ回って斬り続ける。ほかはふだんどおり
			if str(t.get("key", "")).begins_with("嵐の目") and clock - _key_at > 0.34:
				_storm(p, t, out)
				return true
			return false
		"後ろ遠め":    # 真後ろの5m先に居て、突進だけを誘い、隙にだけ斬る
			if not t.is_empty(): return false
			if view.opening() > (0.7 if p.gap() > 3.0 else 0.2): _tap(p)
			elif world.combat_state != 0: return true
			elif absf(_bear(p)) < 120.0: _go(p, 170.0 if _bear(p) >= 0.0 else -170.0, 7.0)
			elif p.gap() < 4.6: p.run(out)
			elif p.gap() > 6.5: p.run(-out)
			else: p.still()
			return true
	return false


## 嵐の間、機体を突き抜けて真後ろへ出て斬る。輪(半径8.6m)は機体の後ろまで届かない
func _storm(p: RefCounted, t: Dictionary, out: Vector3) -> void:
	if world.step_active: return
	var behind := absf(_bear(p)) > 115.0
	if p.gap() < 1.4 and float(t.eta) > 1.7 and float(t.eta) < 3.1: _tap(p)
	elif float(t.eta) < 1.7:
		if behind and p.gap() > 0.5: p.still()
		else: p.run(-world.target.global_basis.z)
	elif behind and world.gesture_active == false or behind and p.gap() > 0.6: _tap(p)
	elif world.combat_state != 0: return
	elif p.gap() > 1.5 and world.energy >= 31.0 and float(t.eta) < 3.1: p.step(-out)
	elif float(t.eta) > 3.1: p.still()
	else: p.run(-world.target.global_basis.z)


## 斜め横の、技の無い所に居続ける
func _side_hold(p: RefCounted, cut: bool) -> bool:
	var b := _bear(p)
	var side := 1.0 if b >= 0.0 else -1.0
	if view.opening() > 0.35:
		_tap(p)
		return true
	if absf(b) < 62.0 or absf(b) > 100.0 or p.gap() > 3.8:
		if world.combat_state != 0: return true
		if absf(b) < 45.0 and world.energy > 65.0 and p.gap() < 5.0:
			p.step(Vector3.UP.cross((p.me() - p.boss()).normalized()) * side)
			return true
		_go(p, side * 88.0, 7.0)
	elif cut: _tap(p)
	else: _go(p, side * 90.0, 7.2)
	return true


func _side_stick(p: RefCounted, cut: bool) -> bool:
	var b := _bear(p)
	var side := 1.0 if b >= 0.0 else -1.0
	if world.combat_state != 0 and absf(b) > 58.0 and cut:
		_tap(p)
	elif world.combat_state != 0 and absf(b) > 45.0: return true
	elif absf(b) < 74.0 or absf(b) > 114.0 or p.gap() > 2.6:
		if absf(b) < 60.0 and world.energy > 65.0 and p.gap() < 4.0 and not world.step_active:
			p.step(Vector3.UP.cross((p.me() - p.boss()).normalized()) * side)
		else: _go(p, side * 98.0, 5.4)
	elif cut: _tap(p)
	else: _go(p, side * 96.0, 5.4)
	return true


func _fans(p: RefCounted) -> bool:
	var goal := Vector3.INF
	for id: String in ["fan_l", "fan_r"]:
		if world.target_parts.is_intact(id):
			var c: Vector3 = world.target_parts.get_part_center(id)
			c.y = 0
			if goal == Vector3.INF or c.distance_to(p.me()) < goal.distance_to(p.me()): goal = c
	var stand: Vector3 = goal + world.target.global_basis.z * 2.0
	if p.me().distance_to(goal) > 2.4: p.run(stand - p.me())
	else: _tap(p)
	return true


func _tap(p: RefCounted) -> void:
	if clock >= next_tap:
		next_tap = clock + 0.2
		p.tap()


func _bear(p: RefCounted) -> float:
	return world._moves._bearing(p.me())


## 機体のまわりを、角度と距離で指した所へ回り込む
func _go(p: RefCounted, bear: float, far: float) -> void:
	var now := _bear(p)
	var next := now + clampf(wrapf(bear - now, -180.0, 180.0), -35.0, 35.0)
	var g: Transform3D = world._moves.ground()
	var goal := g * (Vector3(sin(deg_to_rad(next)), 0, cos(deg_to_rad(next))) * maxf(far, 5.4 if absf(next) > 40.0 and absf(next) < 140.0 else far))
	var way: Vector3 = goal - p.me()
	if way.length() > 0.3: p.run(way)
	else: p.still()
