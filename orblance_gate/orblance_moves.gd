extends RefCounted
## オーブランスの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、下の表が、いつ狙いを決め、いつ当たるかを決める。
const Cue = preload("res://kite_gate/kite_telegraph.gd")
const Actor = preload("res://orblance_gate/orblance_actor.gd")
const SERA_RADIUS := 0.29
const LINK := 0.26
## 宙にいる所から倒れる時は、ゆっくりつなぐ
const DROP_LINK := 0.55
const TURN := 1.25
## 歩行の動作は1周で2.6m進む。速さを上げた分だけ動作も速く回す
const WALK_STRIDE := 2.6
const WALK_SPEED := 2.7
const BACK_SPEED := 1.5
const NEAR := 4.4
const FAR := 9.5
const RUSH := 17.0
## 足元に張り付かれた時に、浮いて間合いを取り直す後退(速さ、秒、選ぶ割合)
const HOP_BACK := 12.0
const HOP_TIME := 0.85
const HOP_ODDS := 0.75
const ORB_SPEED := 24.0
const ORB_SIZE := 0.42
const BLAST := 2.6
const BEAM_SIZE := 0.16
const BEAM_REACH := 24.0
const AMBER := Color(1.0, 0.66, 0.20)
const CORE := Color(1.0, 0.93, 0.72)
## 突進で当たる幅(機体から見た範囲)
const RAM := AABB(Vector3(-1.9, 0.0, -3.4), Vector3(3.8, 3.2, 5.0))

## 時刻はすべて動作の中の秒。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  site  射線の起点(機体から見た x, z)、slope 射線の傾き(x/z)。相手が射線に乗る向きへ機体を回す
##  aim   この時刻で向きと狙いが決まり、床に合図が出る
const MOVES := {
    "砲撃": {"clip": "Attack_OrbCannon", "range": Vector2(8.0, 27.0), "weight": 1.1, "rest": 0.8, "lead": 0.35,
        "site": Vector2(0.88, 2.31), "slope": -0.385, "charge": 0.70, "aim": 1.05, "fire": 1.60, "damage": 34},
    "ビーム薙ぎ": {"clip": "Attack_BeamLance", "range": Vector2(6.5, 15.0), "weight": 1.2, "rest": 0.9,
        "site": Vector2(-1.4, 10.0), "slope": -0.14, "aim": 0.42, "lit": Vector2(0.86, 1.94), "damage": 30},
    "跳躍攻撃": {"clip": "Attack_JumpSlam", "range": Vector2(0.0, 16.0), "weight": 0.7, "rest": 0.7, "lead": 0.25,
        "aim": 0.70, "fly": Vector2(0.86, 1.80), "land": 1.84, "short": 1.4, "far": 15.0, "blast": 4.2, "damage": 36},
    "ダッシュ突進": {"clip": "Dash", "range": Vector2(9.0, 40.0), "weight": 1.0, "rest": 0.8, "lead": 0.25,
        "aim": 0.55, "go": 1.15, "past": 5.0, "span": Vector2(9.0, 30.0), "brake": 0.55, "damage": 34},
}

var phase := "stopped"
var id := ""
var clip := "Intro_Boot"
var clip_time := 0.0
var link := 1.0
var pitch := 0.0
var dirty := true
## 跳んでいる間と走り抜けている間。車体の壁を外し、カメラは振り向かない
var passing := false

var _root: Node3D
var _actor: Actor
var _cue: Cue
var _spot: Cue
var _ring: Cue
var _orb: MeshInstance3D
var _flash: MeshInstance3D
var _beam: Node3D
var _tip: MeshInstance3D
var _flash_left := 0.0
var _orb_to := Vector3.INF
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _gait := 0.0
var _clock := 0.0
var _link_time := LINK
var _aimed := false
var _spent := false
var _crowded := false
var _goal := Vector3.ZERO
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _run_left := 0.0
var _speed := 0.0
var _edge: Array[Vector3] = []
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    var cues: Array[Cue] = []
    for key in ["OrblanceCue", "OrblanceOrbCue", "OrblanceShock"]:
        var cue := Cue.new()
        cue.name = key
        world.add_child(cue)
        cues.append(cue)
    _cue = cues[0]
    _spot = cues[1]
    _ring = cues[2]
    _orb = _ball("OrblanceOrb", CORE)
    var halo := _ball("Halo", AMBER)
    ((halo.mesh as SphereMesh).material as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_FRONT
    halo.scale = Vector3.ONE * 1.45
    halo.show()
    _orb.add_child(halo)
    _flash = _ball("OrblanceFlash", Color(1.0, 0.80, 0.45))
    _tip = _ball("OrblanceBeamTip", CORE)
    _beam = Node3D.new()
    _beam.name = "OrblanceBeam"
    _beam.add_child(_rod(BEAM_SIZE, AMBER, true))
    _beam.add_child(_rod(BEAM_SIZE * 0.5, CORE, false))
    _beam.hide()
    for node in [_orb, _flash, _tip, _beam]:
        world.add_child(node)
    _rng.randomize()


func _glow(tint: Color) -> StandardMaterial3D:
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.albedo_color = tint
    return glow


## 半径1の光る玉。大きさは scale で決める。
func _ball(key: String, tint: Color) -> MeshInstance3D:
    var ball := SphereMesh.new()
    ball.radius = 1.0
    ball.height = 2.0
    ball.radial_segments = 16
    ball.rings = 8
    ball.material = _glow(tint)
    var node := MeshInstance3D.new()
    node.name = key
    node.mesh = ball
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.hide()
    return node


## 長さ1、+Z へ伸びる光の棒。外側は裏の面だけを描き、芯を中に見せる。
func _rod(radius: float, tint: Color, shell: bool) -> MeshInstance3D:
    var rod := CylinderMesh.new()
    rod.top_radius = radius
    rod.bottom_radius = radius
    rod.height = 1.0
    rod.radial_segments = 10
    rod.rings = 0
    var glow := _glow(tint)
    if shell:
        glow.cull_mode = BaseMaterial3D.CULL_FRONT
    rod.material = glow
    var node := MeshInstance3D.new()
    node.mesh = rod
    node.rotation.x = PI * 0.5
    node.position.z = 0.5
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return node


func begin() -> void:
    if phase == "stopped":
        phase = "boot"
        _show("Intro_Boot", 0.0)


func title() -> String:
    return "起動" if phase == "boot" else id


func stop() -> void:
    phase = "stopped"
    id = ""
    passing = false
    _clear_shots()
    if _cue != null:
        _cue.hide()
        _ring.hide()


## よろけない間。宙にいる時に止めると、その場で浮いたまま固まってしまう。
func steady() -> bool:
    return phase == "boot" or clip == "Dash" or clip == "Attack_JumpSlam" and clip_time > 0.78 and clip_time < 1.95


static func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)


func _forward() -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)


func _show(next: String, time: float, blend: float = LINK) -> void:
    if next != clip:
        _actor.capture_link()
        link = 0.0
        _link_time = blend
        clip = next
    clip_time = time
    dirty = true


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    pitch = 0.0
    _wait = pause
    _seek = 0.0
    _speed = 0.0
    _cue.hide()
    _beam.hide()
    _tip.hide()
    _show("Idle", 0.0, 0.34)


# --- choosing -----------------------------------------------------------

## 射線が相手に重なる機体の向き。
func _heading(m: Dictionary, goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    if not m.has("site"):
        return atan2(away.x, away.z)
    var far := maxf(0.5, away.length())
    var side: float = m.site.x + float(m.slope) * (far - m.site.y)
    return atan2(away.x, away.z) - asin(clampf(side / far, -0.6, 0.6))


## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var distance := _floor(player_pos - _root.global_position).length()
    var total := 0.0
    var odds := {}
    for key: String in MOVES:
        var m: Dictionary = MOVES[key]
        if distance < m.range.x or distance > m.range.y:
            continue
        if absf(angle_difference(_root.rotation.y, _heading(m, player_pos))) > (1.2 if key == "跳躍攻撃" else 0.6):
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.45, 0.8][mini(_recent.size() - ago, 3)]
        # 足元では使える技が跳躍だけなので、間を置けば続けて出してよい
        if again <= 0.0 and distance < 6.5 and _seek > 1.6:
            again = 0.5
        var w := float(m.weight) * again
        if w > 0.0:
            odds[key] = w
            total += w
    var roll := _rng.randf() * total
    for key: String in odds:
        roll -= odds[key]
        if roll <= 0.0:
            return key
    return ""


func _begin(key: String) -> void:
    id = key
    _m = MOVES[key]
    _recent.append(key)
    if _recent.size() > 3:
        _recent.pop_front()
    phase = "attack"
    _aimed = false
    _spent = false
    _clock = 0.0
    _speed = 0.0
    pitch = 0.0
    _edge.clear()
    _show(_m.clip, 0.0, 0.36 if key == "ダッシュ突進" else LINK)


# --- movement -----------------------------------------------------------

func _face(yaw: float, rate: float, dt: float) -> float:
    var gap := angle_difference(_root.rotation.y, yaw)
    var turn := clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * rate, dt * rate)
    _root.rotation.y += turn
    return turn / dt


func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


func _drive(step: float) -> void:
    var p := _root.global_position + _forward() * step
    _root.position.x = p.x
    _root.position.z = p.z


## 相手へ向き直りながら、歩く・足踏みで回る・下がるを選び、技の間合いを作る。
func _walk(dt: float, player_pos: Vector3) -> void:
    var gap := absf(angle_difference(_root.rotation.y, _bearing(player_pos)))
    var turning := absf(_face(_bearing(player_pos), TURN, dt))
    var distance := _floor(player_pos - _root.global_position).length()
    var want := 0.0
    if gap < 0.7:
        if distance > FAR:
            want = WALK_SPEED
        elif distance < NEAR:
            want = -BACK_SPEED
    _gait = move_toward(_gait, want, 7.0 * dt)
    _drive(_gait * dt)
    if absf(_gait) > 0.35:
        _loop("Walk", dt * _gait / WALK_STRIDE * _actor.clip_length("Walk"))
    elif turning > 0.22 or clip == "Turn" and turning > 0.08:
        _loop("Turn", dt * clampf(turning, 0.6, 1.3))
    else:
        _loop("Idle", dt)


func _loop(next: String, step: float) -> void:
    _show(next, fposmod((clip_time if next == clip else 0.0) + step, _actor.clip_length(next)), 0.3)


# --- attacks ------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    if id == "ダッシュ突進":
        _advance_rush(dt, player_pos)
        return
    var t0 := clip_time
    var t := t0 + dt
    var goal := player_pos + _player_run * float(_m.get("lead", 0.0))
    if t < float(_m.aim):
        _face(_heading(_m, goal), 1.7, dt)
    elif not _aimed:
        _aimed = true
        _goal = _floor(goal)
        _commit()
    match id:
        "砲撃":
            if t >= float(_m.charge) and t0 < float(_m.fire):
                _hold_orb(clampf((t - float(_m.charge)) / (float(_m.fire) - float(_m.charge)), 0.0, 1.0))
            if t0 < float(_m.fire) and t >= float(_m.fire):
                _shoot()
        "ビーム薙ぎ":
            _tilt_beam(t)
            if t > float(_m.lit.y):
                _cue.hide()
        "跳躍攻撃":
            passing = t > float(_m.fly.x) and t < float(_m.land)
            var u0 := smoothstep(_m.fly.x, _m.fly.y, t0)
            var u1 := smoothstep(_m.fly.x, _m.fly.y, t)
            var step := (_to - _from) * (u1 - u0)
            _root.position.x += step.x
            _root.position.z += step.z
            if t0 < float(_m.land) and t >= float(_m.land):
                _cue.hide()
                _ring.shock(_floor(_root.global_position), _m.blast)
                _crowded = true
    if t >= _actor.clip_length(clip):
        _idle(float(_m.rest))
    else:
        _show(clip, t)


## 向きと狙いが決まった瞬間。ここから先は変えない。
func _commit() -> void:
    match id:
        "砲撃":
            _orb_to = _goal
            _spot.arc(_goal, _forward(), BLAST, 1, 0.0, TAU)
        "ビーム薙ぎ":
            # 右から左へ払う扇。矢じりが払い終わる側に付く
            var reach := clampf(_floor(_goal - _root.global_position).length() + 2.5, 9.0, 17.0)
            _cue.arc(_floor(_root.global_position), _forward(), reach, -1, -0.62, 0.90)
        "跳躍攻撃":
            _from = _floor(_root.global_position)
            var away := _goal - _from
            _to = _from + away.normalized() * clampf(away.length() - float(_m.short), 0.0, _m.far)
            _cue.arc(_to, _forward(), _m.blast, 1, 0.0, TAU)


## 浮いて構える → 走り抜ける → 止まる。
func _advance_rush(dt: float, player_pos: Vector3) -> void:
    _clock += dt
    _loop("Dash", dt)
    if _clock < float(_m.aim):
        _face(_bearing(player_pos + _player_run * float(_m.lead)), 1.9, dt)
        return
    if not _aimed:
        _aimed = true
        var away := _floor(player_pos - _root.global_position)
        _run_left = clampf(away.dot(_forward()) + float(_m.past), _m.span.x, _m.span.y)
        _cue.lane(_floor(_root.global_position), _forward(), _run_left + 1.6, RAM.end.x, -RAM.position.x, 1.2)
    if _clock < float(_m.go):
        # 飛び出す前に、わずかに身を引く
        _drive(-0.9 * dt * sin(PI * clampf((_clock - float(_m.aim)) / (float(_m.go) - float(_m.aim)), 0.0, 1.0)))
        return
    passing = true
    # 止まるのに要る距離を残して減速する
    var stop: float = RUSH * float(_m.brake) * 0.5
    _speed = move_toward(_speed, RUSH, 60.0 * dt) if _run_left > stop else maxf(0.0, RUSH * sqrt(maxf(0.0, _run_left / stop)))
    var step := minf(_run_left, _speed * dt)
    _drive(step)
    _run_left -= step
    if _run_left <= 0.05:
        _idle(float(_m.rest))


## 相手を向いたまま、浮いて後ろへ離れる。当たりはない。
func _hop() -> void:
    phase = "hop"
    _clock = 0.0
    _gait = 0.0
    _show("Dash", 0.0, 0.3)


func _advance_hop(dt: float, player_pos: Vector3) -> void:
    _clock += dt
    _loop("Dash", dt)
    _face(_bearing(player_pos), TURN, dt)
    var u := clampf((_clock - 0.12) / HOP_TIME, 0.0, 1.0)
    _drive(-HOP_BACK * sin(PI * sqrt(u)) * dt)
    if u >= 1.0:
        _idle(0.25)


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


func _result(power: int, player_pos: Vector3, from: Vector3) -> Dictionary:
    var push := _floor(player_pos - from).normalized()
    return {"damage": power, "direction": push if not push.is_zero_approx() else _forward()}


## 表示中の姿勢で当たりを調べ、ビームを砲口に合わせる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3) -> Dictionary:
    if phase != "attack":
        return {}
    match id:
        "ダッシュ突進":
            if not _spent and passing and _speed > 5.0:
                var p := _floor(player_pos - _root.global_position).rotated(Vector3.UP, -_root.rotation.y)
                p.y = player_pos.y
                if RAM.grow(SERA_RADIUS).has_point(p):
                    _spent = true
                    return _result(_m.damage, player_pos, _root.global_position)
        "跳躍攻撃":
            if not _spent and clip_time >= float(_m.land):
                _spent = true
                if player_pos.y < 1.0 and _floor(player_pos - _root.global_position).length() <= float(_m.blast) + 0.10:
                    return _result(_m.damage, player_pos, _root.global_position)
        "ビーム薙ぎ":
            return _sweep(player_pos)
    return {}


## 砲口の向きを、決めた距離で相手の胸の高さを通るように合わせる。払っている間も同じ距離を保つ。
func _tilt_beam(t: float) -> void:
    if not _aimed:
        return
    var from := _actor.muzzle("R")
    var reach := maxf(2.5, _floor(_goal - _root.global_position).length() - _floor(from.origin - _root.global_position).length())
    var now := -asin(clampf(from.basis.z.normalized().y, -1.0, 1.0))
    var want := atan2(from.origin.y - 1.0, reach)
    var ease := smoothstep(_m.aim, _m.lit.x, t) * (1.0 - smoothstep(_m.lit.y, _m.lit.y + 0.3, t))
    pitch = lerpf(pitch, clampf(pitch + want - now, -Actor.LANCE_LIMIT, Actor.LANCE_LIMIT), 0.5) if ease > 0.0 else 0.0
    if ease < 1.0:
        pitch *= ease


func _sweep(player_pos: Vector3) -> Dictionary:
    var lit: Vector2 = _m.lit
    if clip_time < lit.x or clip_time > lit.y:
        _beam.hide()
        _tip.hide()
        _edge.clear()
        return {}
    var from := _actor.muzzle("R")
    var way := from.basis.z.normalized()
    var reach := BEAM_REACH
    if way.y < -0.01:
        reach = minf(reach, from.origin.y / -way.y)
    reach *= smoothstep(lit.x, lit.x + 0.08, clip_time)
    var end := from.origin + way * reach
    var width := 1.0 - smoothstep(lit.y - 0.12, lit.y, clip_time) * 0.85
    _beam.global_transform = Transform3D(Basis.looking_at(-way).scaled_local(Vector3(width, width, maxf(0.01, reach))), from.origin)
    _beam.show()
    _tip.global_position = end
    _tip.scale = Vector3.ONE * (0.30 + 0.07 * sin(clip_time * 90.0)) * width
    _tip.show()
    var before := _edge
    _edge = [from.origin, end]
    if _spent or before.size() != 2 or width < 0.5:
        return {}
    # 速い払いがすり抜けないよう、前のコマとの間を細かく刻む
    for s in 8:
        var u := (s + 1) / 8.0
        if _touches(before[0].lerp(_edge[0], u), before[1].lerp(_edge[1], u), player_pos, BEAM_SIZE + SERA_RADIUS):
            _spent = true
            return _result(_m.damage, player_pos, from.origin)
    return {}


# --- orb ----------------------------------------------------------------

## 溜めている間の玉。砲口の前で膨らむ。
func _hold_orb(charge: float) -> void:
    var from := _actor.muzzle("L")
    var size := ORB_SIZE * (0.15 + 0.85 * charge) * (1.0 + 0.06 * sin(clip_time * 80.0))
    _orb.scale = Vector3.ONE * size
    _orb.global_position = from.origin + from.basis.z.normalized() * size * 0.6
    _orb.show()


func _shoot() -> void:
    var from := _actor.muzzle("L")
    _orb.scale = Vector3.ONE * ORB_SIZE
    _orb.global_position = from.origin
    _orb.show()
    _orb.set_meta(&"flying", true)
    _burst(from.origin, 1.1)


func _burst(at: Vector3, size: float) -> void:
    _flash.global_position = at
    _flash.set_meta(&"size", size)
    _flash_left = 0.18
    _flash.scale = Vector3.ONE * size * 0.5
    _flash.show()


func _clear_shots() -> void:
    _orb_to = Vector3.INF
    if _orb != null:
        _orb.set_meta(&"flying", false)
        for node in [_orb, _flash, _spot, _beam, _tip]:
            node.hide()


func _flying() -> bool:
    return bool(_orb.get_meta(&"flying", false))


func _advance_orb(dt: float, player_pos: Vector3) -> Dictionary:
    if _flash_left > 0.0:
        _flash_left -= dt
        _flash.scale = Vector3.ONE * float(_flash.get_meta(&"size")) * maxf(0.05, sin(PI * clampf(_flash_left / 0.18, 0.0, 1.0) * 0.5))
        if _flash_left <= 0.0:
            _flash.hide()
    if not _flying():
        return {}
    var goal := _orb_to + Vector3.UP * 0.5
    var a := _orb.global_position
    var b := a.move_toward(goal, ORB_SPEED * dt)
    _orb.global_position = b
    var struck := _touches(a, b, player_pos, ORB_SIZE + SERA_RADIUS)
    if not struck and b.distance_squared_to(goal) > 0.0001:
        return {}
    _orb.set_meta(&"flying", false)
    _orb.hide()
    _spot.hide()
    _orb_to = Vector3.INF
    _burst(b, 1.9)
    _ring.shock(_floor(b), BLAST)
    if struck or player_pos.y < 1.2 and _floor(player_pos).distance_to(_floor(b)) <= BLAST + 0.10:
        return _result(MOVES["砲撃"].damage, player_pos, a)
    return {}


# --- being hit ----------------------------------------------------------

## よろけ。起動中、跳躍の空中、突進の間は受け付けない。
func interrupt() -> void:
    if phase == "stopped" or phase == "fall" or steady():
        return
    phase = "hurt"
    id = ""
    passing = false
    pitch = 0.0
    _gait = 0.0
    _cue.hide()
    _beam.hide()
    _tip.hide()
    if not _flying():
        _spot.hide()
        _orb.hide()
    clip = ""
    _show("Hit", 0.0)


## 撃破。宙にいる時は、降りながら崩れ落ちる。
func fall() -> void:
    var high := clip == "Dash" or clip == "Attack_JumpSlam"
    phase = "fall"
    id = ""
    passing = true
    pitch = 0.0
    _clear_shots()
    _cue.hide()
    _show("Defeat", 0.0, DROP_LINK if high else LINK)


## 撃破の動作が終わるまでの秒数の目安。
func fall_time() -> float:
    return _actor.clip_length("Defeat")


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> Dictionary:
    if phase == "stopped" or dt <= 0.0:
        return {}
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    _ring.advance_shock(dt)
    if phase == "fall":
        _speed = move_toward(_speed, 0.0, 30.0 * dt)
        _drive(_speed * dt)
        _show("Defeat", minf(clip_time + dt, _actor.clip_length("Defeat")))
        return {}
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    var hit := _advance_orb(dt, player_pos)
    if stunned and phase != "hurt" and not steady():
        return hit
    match phase:
        "boot", "hurt":
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.4)
        "idle":
            _wait -= dt
            _walk(dt, player_pos)
            if _wait <= 0.0:
                if _crowded:
                    _crowded = false
                    if _floor(player_pos - _root.global_position).length() < 6.5 and _rng.randf() < HOP_ODDS:
                        _hop()
                        return hit
                _seek += dt
                var next := _choose(player_pos)
                if not next.is_empty():
                    _gait = 0.0
                    _begin(next)
        "hop":
            _advance_hop(dt, player_pos)
        "attack":
            _advance_attack(dt, player_pos)
    return hit
