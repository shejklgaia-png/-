extends RefCounted
## 撃破の時に、機体から外れた物。車輪は跳ねて転がり、傾いて倒れる。砲身は砲口で床を突いたまま根元が落ち、前へ滑って転がる。
## 置き場所(世界)を actor.torn に書く。当たりは持たない。
const Actor = preload("res://quadtwin_gate/quadtwin_actor.gd")
const TIP_PACE := 2.3                # この速さを割ると、車輪は傾き始める
const TIP_START := 0.22              # 傾き始めの速さ(毎秒ラジアン)
const TIP_PULL := 13.5               # 傾くほど速くなる強さ
const FALL := 13.0                 # 落ちる速さの増え方。重い物が軽く見えないように、実際より強い
const HALF := 0.60                 # 車輪の厚みの半分
const TUBE := 0.36                 # 砲身を寝かせた時の、軸の高さ
var fire: Node3D
var wheel := {}
var tube := {}
var low_point := Callable()       # 外れた車輪が、床へどれだけ入っているか(m)


## 車輪を外す。from 今の置き場所、way 転がって行く向き、out 機体から離れる向き
func throw_wheel(key: String, from: Transform3D, way: Vector3, out: Vector3, spin: float, power := 1.0) -> void:
	var axle := from.basis.x.normalized()
	var turn := 1.0 if Vector3.UP.cross(way).dot(axle) > 0.0 else -1.0
	wheel = {"key": key, "at": from.origin, "was": from.basis.orthonormalized(), "u": 0.0, "way": way, "v": way * 3.5 * power + out * 0.7 + Vector3.UP * 4.0,
		"spin": spin, "turn": turn, "lean": 0.0, "fall": 0.0, "side": 1.0 if out.dot(Vector3.UP.cross(way)) > 0.0 else -1.0, "hit": 0, "down": false, "tip": false, "slam": 0, "t": 0.0}


## 砲身を外す。away 横へ転がる向き
func drop_tube(key: String, from: Transform3D, away: Vector3) -> void:
	var line := from.basis.z.normalized()
	var flat := (line * Vector3(1, 0, 1)).normalized()
	var tip := from.origin + line * Actor.MUZZLE
	tube = {"key": key, "tip": Vector3(tip.x, maxf(TUBE, tip.y), tip.z), "way": flat, "el": asin(clampf(-line.y, -1.0, 1.0)), "rate": 0.0, "slide": 4.4, "away": away, "roll": 0.0, "drift": 0.0, "hit": 0, "sag": 0.0,
		"up": from.basis.y.normalized()}


func advance(dt: float, torn: Dictionary) -> void:
	if not wheel.is_empty():
		_roll(dt)
		torn[wheel.key] = _wheel_at()
	if not tube.is_empty():
		_settle(dt)
		torn[tube.key] = _tube_at()


func _roll(dt: float) -> void:
	var w := wheel
	w.t += dt
	w.u = minf(1.0, float(w.u) + dt / 0.42)
	var v: Vector3 = w.v
	v.y -= FALL * dt
	var at: Vector3 = w.at + v * dt
	if w.u < 1.0:                             # 輪へ閉じる途中の足先が、床へ入らない高さまで持ち上げる
		at.y += clampf(low_point.call() if low_point.is_valid() else 0.0, 0.0, 16.0 * dt)
	var lean := absf(float(w.lean))
	var low := Actor.WHEEL * cos(lean) + HALF * sin(lean)
	if at.y <= low or w.tip:                  # 傾き始めたら、縁は床から離れない
		at.y = low
		if v.y < -2.0 and not w.down:             # 跳ねる。跳ねるたびに低くなる
			w.hit += 1
			fire.dust.thud(Vector3(at.x, 0.0, at.z), 1.25 if w.hit == 1 else 0.8)
			fire.sound("stomp" if w.hit == 1 else "step", 0.0, 0.9)
			v.y *= -0.34
		else:
			v.y = 0.0
		var flat := Vector3(v.x, 0, v.z)
		flat = flat.move_toward(Vector3.ZERO, (2.9 if w.slam == 0 else 7.0) * dt)
		# 横への流れは、着いた輪がつかんで消え、転がる向きだけが残る。遅くなるほど、傾いた側へ曲がる
		var way: Vector3 = w.way
		way = way.rotated(Vector3.UP, -float(w.side) * lean * 1.1 * dt * (1.0 if w.slam == 0 else 0.0)).normalized()
		w.way = way
		flat = way * flat.dot(way) + (flat - way * flat.dot(way)) * exp(-dt * 6.0)
		v = Vector3(flat.x, v.y, flat.z)
		var pace := flat.length()
		if not w.down:
			_topple(w, pace, dt)
	w.v = v
	w.spin = float(w.spin) + float(w.turn) * Vector3(v.x, 0, v.z).dot(w.way) / Actor.WHEEL * dt
	w.at = at


## 倒れる動き。速い間は立ったまま転がり、遅くなると支えを失う。傾き始めはゆっくりで、傾くほど重さで速くなり、床に当たって小さく跳ねる
func _topple(w: Dictionary, pace: float, dt: float) -> void:
	if not w.tip and w.hit > 0 and pace < TIP_PACE:
		w.tip = true
		w.fall = maxf(float(w.fall), TIP_START)
	if not w.tip:
		w.lean = minf(0.06, float(w.lean) + 0.06 * dt)
		return
	w.fall = float(w.fall) + TIP_PULL * maxf(0.12, sin(float(w.lean))) * dt
	w.lean = float(w.lean) + float(w.fall) * dt
	if w.lean < PI * 0.5:
		return
	w.lean = PI * 0.5
	w.slam += 1
	if w.slam == 1:
		fire.dust.collapse(Vector3(w.at.x, 0.0, w.at.z), Vector2(1.9, 1.9))
		fire.sound("crash", -2.0, 0.92)
	elif w.slam == 2:
		fire.dust.thud(Vector3(w.at.x, 0.0, w.at.z), 0.6)
		fire.sound("step", 0.0, 0.8)
	w.fall = -float(w.fall) * 0.26
	if w.slam >= 3 or w.fall > -0.35:
		w.fall = 0.0
		w.down = true


func _wheel_at() -> Transform3D:
	var w := wheel
	var way: Vector3 = w.way
	var axle := Vector3.UP.cross(way) * float(w.turn)       # 輪の軸(+X)。+Xまわりの正の回りは、上が +Z へ進む
	var stand := Basis(axle, Vector3.UP, axle.cross(Vector3.UP))
	var tip := Basis(way, float(w.side) * float(w.lean))     # side の側へ倒れる
	var roll := tip * stand * Basis(Vector3.RIGHT, float(w.spin))
	return Transform3D((w.was as Basis).slerp(roll.orthonormalized(), smoothstep(0.0, 1.0, float(w.u))), w.at)


## 床の影。置き場所、向き、半分の大きさ、高さ
func shades() -> Array:
	var out := []
	if not wheel.is_empty():
		var lean := absf(float(wheel.lean))
		out.append([wheel.at, atan2(wheel.way.x, wheel.way.z), Vector2(lerpf(0.9, Actor.WHEEL, sin(lean)), Actor.WHEEL), maxf(0.0, float(wheel.at.y) - Actor.WHEEL)])
	if not tube.is_empty():
		out.append([tube.tip - tube.way * 2.7, atan2(tube.way.x, tube.way.z), Vector2(0.6, 2.9), 0.0])
	return out


## カメラに入れておきたい点(外れた車輪)
func points() -> PackedVector3Array:
	if wheel.is_empty():
		return PackedVector3Array()
	var out := PackedVector3Array([wheel.at + Vector3(0, 1.2, 0)])
	var wide := Actor.WHEEL * 1.12 * smoothstep(0.0, 1.0, float(wheel.t) / 0.7)      # 外れた瞬間にカメラが跳ばないように、広げていく
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		out.append(wheel.at + side * wide)
	return out


func _settle(dt: float) -> void:
	var g := tube
	g.rate = float(g.rate) + 5.2 * cos(float(g.el)) * dt
	g.el = float(g.el) - float(g.rate) * dt
	if g.el <= 0.0:
		g.el = 0.0
		if g.rate > 0.5:
			g.hit += 1
			var mid: Vector3 = g.tip - g.way * 3.0
			fire.dust.thud(Vector3(mid.x, 0, mid.z), 1.0 if g.hit == 1 else 0.6)
			fire.sound("stomp" if g.hit == 1 else "step", 0.0, 1.25)
			if g.hit == 1:
				g.drift = 1.5
		g.rate = -float(g.rate) * 0.22 if g.rate > 0.5 else 0.0
	g.slide = maxf(0.0, float(g.slide) - 3.6 * dt)
	g.tip = g.tip + g.way * float(g.slide) * dt
	g.tip.y = move_toward(g.tip.y, TUBE, dt * 1.5)
	g.drift = maxf(0.0, float(g.drift) - 1.0 * dt)
	g.tip = g.tip + g.away * float(g.drift) * dt
	g.roll = float(g.roll) + float(g.drift) / TUBE * dt


func _tube_at() -> Transform3D:
	var g := tube
	var line: Vector3 = (g.way * cos(float(g.el)) + Vector3.DOWN * sin(float(g.el))).normalized()
	var up: Vector3 = ((g.up as Vector3) - line * (g.up as Vector3).dot(line)).normalized()
	var basis := Basis(up.cross(line), up, line)
	var toward := signf(g.away.dot(basis.x))
	basis = Basis(line, -toward * float(g.roll)) * basis
	return Transform3D(basis, g.tip - line * Actor.MUZZLE)
