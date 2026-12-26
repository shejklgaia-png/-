extends RefCounted
## クアッドの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 砲塔は相手を見続け、車体は遅れて付いてくる。弾は、見えている砲口から、砲身の向いた先へ出る。
const Drive = preload("res://quad_gate/quad_drive.gd")
const Actor = preload("res://quad_gate/quad_actor.gd")
const Impact = preload("res://boss_motion/impact.gd")
const SERA_RADIUS := 0.29
const LINK := 0.26
const CHEST := 1.0
## 車体の回る速さと、砲塔の回る速さ(毎秒ラジアン)
const TURN := 1.5
const TRAVERSE := 2.1
## 1回の連射で撃つ弾の数。左右の砲が交互に撃つ
const ROUNDS := 52
## 撃ち始めの弾は相手の手前の床へ落ち、この秒数で相手まで上がってくる
const WALK_IN := 0.55
const WALK_FROM := 3.0
## 連射中、狙いが相手を追う速さ。走る相手には追いつけない
const FOLLOW := 3.0
## 撃ちながら横へ滑る速さ
const GLIDE := 1.5
## 旋回の時、車体の中心はこれ以上相手へ寄らない
const SPIN_KEEP := 3.7

## 時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間
##  turn  この時刻まで車体を相手へ向ける / lock この時刻で狙いが決まる
##  guns  使う砲 / hold 砲が相手を狙い始め、狙い切り、やめ始め、やめる時刻 / level 動作の中で構えた砲の下げ角
##  fire  主砲を撃つ時刻 / burst バルカンを撃つ間
##  site  車輪が届く所(動作の始まりから見た前後) / go 相手に合わせて余分に進む間 / step 余分に進める距離の幅
##  hit   車輪とすねが当たる間(半回転ごとに1回) / damage 威力
const MOVES := {
    "主砲": {"clips": ["MainCannon_Fire"], "range": Vector2(10.5, 34.0), "weight": 1.3, "rest": 0.5, "turn": 0.62, "lock": 1.36,
        "guns": [0], "hold": Vector4(0.70, 1.12, 3.10, 3.70), "level": 5.0, "fire": 1.62},
    "バルカン": {"clips": ["Vulcan_Fire"], "range": Vector2(5.0, 13.0), "weight": 1.0, "rest": 0.4, "turn": 0.80, "lock": 2.62,
        "guns": [1, 2], "hold": Vector4(0.12, 0.55, 3.50, 4.00), "level": 10.0, "burst": Vector2(0.92, 2.62)},
    "掃射": {"clips": ["Vulcan_Sweep_L", "Vulcan_Sweep_R"], "range": Vector2(5.5, 12.5), "weight": 0.9, "rest": 0.5, "turn": 0.70, "lock": 1.10,
        "guns": [1, 2], "hold": Vector4(0.30, 0.85, 3.70, 4.30), "level": 13.0, "burst": Vector2(1.22, 2.86)},
    "二連旋回": {"clips": ["DoubleSpin_L", "DoubleSpin_R"], "range": Vector2(0.0, 8.2), "weight": 1.3, "rest": 0.6, "turn": 0.88, "lock": 0.90,
        "site": 5.7, "go": Vector2(0.92, 1.40), "step": Vector2(-2.2, 2.4), "hit": [Vector2(0.97, 1.60), Vector2(1.91, 2.64)], "damage": 20},
    "後退": {"clips": ["Back"], "range": Vector2(0.0, 9.0), "weight": 0.8, "rest": 0.0, "turn": 0.40, "lock": 0.40},
}
## 車輪が床に負けて滑る間と、進みのうち車輪が転がる割合
const SKID := {
    "Back": [[0.96, 1.20, 0.25]], "MainCannon_Fire": [[1.62, 2.13, 0.0]],
    "DoubleSpin_L": [[1.42, 1.78, 0.2], [2.34, 2.78, 0.15]], "DoubleSpin_R": [[1.42, 1.78, 0.2], [2.34, 2.78, 0.15]],
    "Down_FL": [[0.04, 0.66, 0.1]], "Down_FR": [[0.04, 0.66, 0.1]], "Down_RL": [[0.04, 0.66, 0.1]], "Down_RR": [[0.04, 0.66, 0.1]],
}
## 重い所が床を打つ時刻と場所、土ぼこりの強さ、流れる向き(前が正)。強さ1以上は破片も飛ぶ
const STEPS := {
    "Back": [[0.47, "Sphere_F_L", 0.6, 0.9], [0.47, "Sphere_F_R", 0.6, 0.9], [1.00, "Sphere_R_L", 0.8, -0.8], [1.00, "Sphere_R_R", 0.8, -0.8],
        [1.12, "Sphere_R_L", 0.5, -0.5], [1.12, "Sphere_R_R", 0.5, -0.5]],
    "MainCannon_Fire": [[1.66, "Sphere_R_L", 0.8, -0.8], [1.66, "Sphere_R_R", 0.8, -0.8], [1.91, "Sphere_F_L", 0.9, 0.0], [1.91, "Sphere_F_R", 0.9, 0.0]],
    "Hit": [[0.34, "Sphere_F_L", 0.7, 0.0]],
    "Defeat": [[0.42, "Sphere_F_R", 0.6, 0.0], [2.13, "Sphere_R_L", 0.8, 0.0], [2.18, "Chassis", 1.6, 0.0], [2.42, "Chassis", 0.7, 0.0], [3.55, "Main_Recoil", 0.4, 0.6]],
    "Intro": [[1.20, "Sphere_R_L", 0.4, 0.0], [1.20, "Sphere_R_R", 0.4, 0.0]],
}
## 脚が折れた車体の角が床を打つ時刻と強さ。最後の1つは、起き上がり損ねて落ちた時
const DROP := [[0.20, 0.5], [0.45, 1.3], [1.70, 0.8]]

var phase := "stopped"
var id := ""
var clip := "Intro"
var clip_time := 0.0
var link := 1.0
var dirty := true
## 旋回の間。脚の壁を外し、当たりは車輪とすねで調べる
var passing := false
## 主砲が使えるか。頭を壊されると使えない
var cannon := true
var broken := 0
## 車輪が滑っている、または強く止まろうとしている
var skidding := false
var gun: Node3D
var fx: Node3D

var _root: Node3D
var _actor: Actor
var _drive := Drive.new()
var _impact: Impact
var _m: Dictionary = {}
var _link_time := LINK
var _wait := 0.0
var _glide := 0.0
var _locked := false
var _along := 0.0
var _spot := Vector3.ZERO
var _traverse := 0.0
var _fired := 0
var _touched := PackedByteArray([0, 0])
var _edges := PackedVector3Array()
var _leg := ""
var _recent: Array[String] = []
var _rng := RandomNumberGenerator.new()


func setup(target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    # 枠線は機体の下にある物だけの前後を見て描かれる。破片と土ぼこりも機体の下に置く
    _impact = Impact.new()
    actor.model.add_child(_impact)
    for part: MultiMeshInstance3D in _impact.find_children("*", "MultiMeshInstance3D", true, false):
        var mist := ((part.multimesh.mesh as PrimitiveMesh).material as BaseMaterial3D).transparency != 0
        part.set_meta(&"sera_skip_common_id_outline" if mist else &"sera_outline_occluder_only", true)
    _rng.randomize()
    _drive.flank = -1.0 if _rng.randf() < 0.5 else 1.0


func begin() -> void:
    if phase == "stopped":
        phase = "intro"
        _show("Intro", 0.0)


func title() -> String:
    match phase:
        "attack":
            return id
        "hurt":
            return "よろけ"
        "down":
            return "脚部破壊" if clip_time < 0.75 else ("ダウン" if clip_time < 2.5 else "体勢復帰")
    return ""


func stop() -> void:
    phase = "stopped"
    id = ""
    passing = false
    skidding = false


static func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)


static func _flat(p: Vector3) -> Vector2:
    return Vector2(p.x, p.z)


func _forward() -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)


func _show(next: String, time: float, joined: float = LINK) -> void:
    if next != clip:
        _actor.capture_link()
        link = 0.0
        _link_time = joined
        clip = next
    clip_time = time
    dirty = true


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    _wait = pause
    _glide = _rng.randf_range(0.35, 0.75)
    if _rng.randf() < 0.45:
        _drive.flank *= -1.0
    _show(Actor.IDLE, 0.0, 0.4)


# --- choosing -----------------------------------------------------------

func _allowed(key: String, distance: float) -> bool:
    var span: Vector2 = MOVES[key].range
    if distance < span.x or distance > span.y:
        return false
    match key:
        "主砲":
            return cannon
        "二連旋回":
            return broken < 2
        "後退":
            return cannon and _drive.room(_flat(_root.position), -_flat(_forward())) > 8.0
    return true


## 間合いに合う技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var distance := _floor(player_pos - _root.global_position).length()
    if absf(angle_difference(_root.rotation.y, _bearing(player_pos))) > 0.8:
        return ""
    var total := 0.0
    var odds := {}
    for key: String in MOVES:
        if not _allowed(key, distance):
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.4, 0.8][mini(_recent.size() - ago, 3)]
        var w := float(MOVES[key].weight) * again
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
    _locked = false
    _along = 0.0
    _fired = 0
    _touched.fill(0)
    _edges.clear()
    _show(_m.clips[_rng.randi() % (_m.clips as Array).size()], 0.0)


# --- movement -----------------------------------------------------------

func _bearing(goal: Vector3) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z)


## 車体の向きを変える。砲塔は、床に対して同じ向きを保つ。
func _turn(by: float) -> void:
    _root.rotation.y += by
    _actor.aim = wrapf(_actor.aim - by, -PI, PI)


func _face(yaw: float, rate: float, dt: float) -> void:
    var gap := angle_difference(_root.rotation.y, yaw)
    _turn(clampf(gap * (1.0 - exp(-dt * 5.0)), -dt * rate, dt * rate))


## 砲塔を goal へ向ける。回り始めと止まり際に重さが出るよう、回る速さを少しずつ変える。
func _track(goal: Vector3, rate: float, dt: float) -> void:
    var gap := angle_difference(_root.rotation.y + _actor.aim, _bearing(goal))
    _traverse = move_toward(_traverse, clampf(gap * 8.0, -rate, rate), 14.0 * dt)
    _actor.aim = wrapf(_actor.aim + _traverse * dt, -PI, PI)


func _put(at: Vector2) -> void:
    _root.position.x = at.x
    _root.position.z = at.y


## 走る、止まる。速さの変わり方が、車体の傾きになる。
func _run(want: Vector2, accel: float, player_pos: Vector3, dt: float) -> void:
    var before := _drive.motion
    _put(_drive.move(_flat(_root.position), _flat(player_pos), want, accel, dt))
    _lean(before, dt)


func _lean(before: Vector2, dt: float) -> void:
    var push := (_drive.motion - before) / dt
    _actor.lean(Vector3(push.x, 0.0, push.y).rotated(Vector3.UP, -_root.rotation.y), dt)
    skidding = _drive.motion.length() > 1.6 and push.dot(_drive.motion) < 0.0 and push.length() > 4.0


## 動作に書かれた道筋に、相手へ届かせる分を足して、機体を進める。
func _follow(t0: float, t: float, player_pos: Vector3) -> void:
    var a := _actor.travel(clip, t0)
    var b := _actor.travel(clip, t)
    var step := Vector3(b.x - a.x, 0.0, b.z - a.z)
    if _m.has("go") and phase == "attack":
        step.z += _along * (smoothstep(_m.go.x, _m.go.y, t) - smoothstep(_m.go.x, _m.go.y, t0))
    if step.is_zero_approx():
        return
    var way := step.rotated(Vector3.UP, _root.rotation.y - a.y)
    _put(_drive.step(_flat(_root.position), _flat(player_pos), _flat(way), SPIN_KEEP if way.dot(_forward()) > 0.0 else 0.0))


func _slip(t: float) -> void:
    _actor.grip = 1.0
    for part: Array in SKID.get(clip, []):
        if t > float(part[0]) and t < float(part[1]):
            _actor.grip = part[2]
            skidding = true


## 立ち止まって重さを移しては、相手のまわりを滑って回り込む。
func _prowl(dt: float, player_pos: Vector3) -> void:
    var before := _drive.motion
    var at := _flat(_root.position)
    _glide -= dt
    if _glide <= 0.0:
        _put(_drive.maneuver(at, _flat(player_pos), dt))
    else:
        _put(_drive.settle(at, _flat(player_pos), dt))
    _lean(before, dt)
    var gap := angle_difference(_root.rotation.y, _bearing(player_pos))
    if absf(gap) > 0.10:
        _face(_bearing(player_pos), 0.55 + 0.6 * smoothstep(0.3, 1.2, absf(gap)), dt)
    var length := _actor.clip_length(Actor.IDLE)
    _show(Actor.IDLE, fmod((clip_time if clip == Actor.IDLE else 0.0) + dt, length))


# --- attacks ------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var t0 := clip_time
    var t := t0 + dt
    if t < float(_m.turn):
        _face(_bearing(player_pos), TURN, dt)
    if not _locked and t >= float(_m.lock):
        _locked = true
        if _m.has("site"):
            _along = clampf(_floor(player_pos - _root.global_position).length() - float(_m.site), _m.step.x, _m.step.y)
    match id:
        "バルカン":
            _aim_burst(t, dt, player_pos)
        "掃射":
            if not _locked:
                _spot = _floor(player_pos)
                _actor.fan = clampf(_floor(player_pos - _root.global_position).length(), 5.0, 14.0)
        "主砲":
            if not _locked:
                _spot = _floor(player_pos)
        _:
            _spot = _floor(player_pos)
    _track(_spot, TRAVERSE, dt)
    for i: int in _m.get("guns", []):
        _actor.goal[i] = _spot + Vector3.UP * CHEST
        _actor.level[i] = deg_to_rad(float(_m.level))
        _actor.hold[i] = smoothstep(_m.hold.x, _m.hold.y, t) * (1.0 - smoothstep(_m.hold.z, _m.hold.w, t))
    if id == "バルカン" and t < 3.3:
        # 横へ滑りながら撃ち、撃ち終えてから止まる
        var away := (_flat(_root.position) - _flat(player_pos)).normalized()
        _run(Vector2(-away.y, away.x) * _drive.flank * GLIDE, 2.6, player_pos, dt)
        if t > float(_m.burst.x):
            var short := WALK_FROM * (1.0 - smoothstep(0.0, WALK_IN, t - float(_m.burst.x)))
            var back := _floor(_root.global_position - _spot).normalized()
            for i: int in _m.guns:
                _actor.goal[i] = _spot + back * short + Vector3.UP * CHEST * (1.0 - short / WALK_FROM)
    else:
        _run(Vector2.ZERO, Drive.STOP_ACCEL, player_pos, dt)
    _follow(t0, t, player_pos)
    _slip(t)
    passing = id == "二連旋回" and t > 0.88 and t < 2.80
    if t < _actor.clip_length(clip):
        _show(clip, t)
    elif id == "後退" and _allowed("主砲", _floor(player_pos - _root.global_position).length()):
        _begin("主砲")
    else:
        _idle(float(_m.rest))


## 撃つ前はぴたりと追い、撃ち始めてからは、ゆっくりしか追えない。
func _aim_burst(t: float, dt: float, player_pos: Vector3) -> void:
    if t < float(_m.burst.x):
        _spot = _floor(player_pos)
    elif t < float(_m.burst.y):
        _spot = _spot.move_toward(_floor(player_pos), FOLLOW * dt)


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var ends := Geometry3D.get_closest_points_between_segments(a, b, foot + Vector3.UP * 0.29, foot + Vector3.UP * 1.71)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


## 4本の脚のすね(ひざから車輪)と、車輪の球。前のコマの位置から今の位置まで動く間に相手へ触れたか。
func _swept(foot: Vector3) -> bool:
    var lines := PackedVector3Array()
    for leg: String in Actor.LEGS:
        lines.append_array([_actor.point("Knee_" + leg), _actor.point("Sphere_" + leg)])
    var before := _edges if _edges.size() == lines.size() else lines
    _edges = lines
    for s in 8:
        var u := (s + 1) / 8.0
        for i in 4:
            var knee := before[i * 2].lerp(lines[i * 2], u)
            var ball := before[i * 2 + 1].lerp(lines[i * 2 + 1], u)
            if _touches(ball, ball, foot, Actor.WHEEL + SERA_RADIUS) or _touches(knee, ball, foot, 0.36 + SERA_RADIUS):
                return true
    return false


## 表示中の姿勢の砲口から弾を出し、車輪とすねの当たりを調べる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    var hits: Array[Dictionary] = []
    _impact.advance(dt)
    if phase != "attack":
        _edges.clear()
        return hits
    if _m.has("fire") and _fired == 0 and clip_time >= float(_m.fire):
        _fired = 1
        _shoot(0)
    elif _m.has("burst"):
        var gap: float = (_m.burst.y - _m.burst.x) / ROUNDS
        while _fired < ROUNDS and clip_time >= float(_m.burst.x) + _fired * gap:
            _shoot(1 + _fired % 2)
            _fired += 1
    elif _m.has("hit"):
        var half := -1
        for i in 2:
            if clip_time >= _m.hit[i].x and clip_time <= _m.hit[i].y:
                half = i
        if half < 0:
            _edges.clear()
        elif _swept(player_pos) and _touched[half] == 0:
            _touched[half] = 1
            # 回る脚が払った向きへ、外側に飛ばす
            var out := _floor(player_pos - _root.global_position).normalized()
            var side := out.cross(Vector3.UP) * (-1.0 if clip.ends_with("_L") else 1.0)
            hits.append({"damage": _m.damage, "direction": (out + side * 0.8).normalized()})
    return hits


func _shoot(i: int) -> void:
    if gun == null or i == 0 and not cannon:
        return
    var from := _actor.muzzle(i)
    var way := from.basis.z.normalized()
    if i > 0:
        way = way.rotated(from.basis.x.normalized(), _rng.randfn(0.0, 0.0035)).rotated(from.basis.y.normalized(), _rng.randfn(0.0, 0.0035))
    if gun.shoot(from.origin, way, i == 0, ["main", "left", "right"][i]):
        fx.pulse(["main", "left", "right"][i])
        if i == 0:
            fx.smoke(from.origin, way)
            _impact.dust(from.origin + _floor(way) * 0.6, 1.1, _floor(way))


## 主砲を撃つ直前、砲身の奥が光り始める強さ。
func charge() -> float:
    if phase != "attack" or id != "主砲" or not cannon or _fired > 0:
        return 0.0
    return smoothstep(1.08, float(_m.fire), clip_time)


func strike(at: Vector3, power: float, way: Vector3) -> void:
    if power >= 1.0:
        _impact.strike(at, power, way)
    else:
        _impact.dust(at, power, way)


# --- being hit ----------------------------------------------------------

func _rebase() -> void:
    var turned := _actor.rebase()
    if turned != 0.0:
        _turn(turned)
        # 向きを変えたのと同じコマのうちに、見えている姿勢を置き直す
        _actor.place(0.0)
        _root.reset_physics_interpolation()


func _break_off(next: String, joined: float) -> void:
    _rebase()
    id = ""
    passing = false
    clip = ""
    _show(next, 0.0, joined)


## よろけ。脚が折れて倒れている間は受け付けない。
func interrupt() -> void:
    if phase in ["idle", "attack", "hurt"]:
        phase = "hurt"
        _break_off("Hit", 0.08)


## 脚が折れた。その角から床へ落ちる。返す値は、起き上がるまでの秒数。
func break_leg(part: String, count: int) -> float:
    if phase in ["stopped", "fall"]:
        return 0.0
    broken = count
    phase = "down"
    _leg = part.trim_prefix("leg_").to_upper()
    _break_off("Down_" + _leg, 0.10)
    return down_left()


## 倒れてから起き上がり終えるまでの、残りの秒数。
func down_left() -> float:
    return _actor.clip_length(clip) - clip_time - (1.48 if broken < 2 and clip_time < 1.02 else 0.0)


## 撃破。
func fall() -> void:
    phase = "fall"
    _break_off("Defeat", 0.18)


func fall_time() -> float:
    return _actor.clip_length("Defeat")


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    skidding = false
    _actor.grip = 1.0
    for i in 3:
        if phase != "attack" or not i in _m.get("guns", []):
            _actor.hold[i] = move_toward(_actor.hold[i], 0.0, 4.0 * dt)
    if id != "掃射" and _actor.hold[1] <= 0.0:
        _actor.fan = 0.0
    var before := clip
    var from := clip_time
    _step(dt, player_pos, stunned)
    if clip != before:
        return
    for mark: Array in STEPS.get(clip, []):
        if from < float(mark[0]) and clip_time >= float(mark[0]):
            strike(_actor.point(mark[1]), mark[2], _forward() * float(mark[3]))
    if clip.begins_with("Down_"):
        var corner := "Sphere_%s_%s" % [_leg[0], _leg[1]]
        for mark: Array in DROP:
            if from < float(mark[0]) and clip_time >= float(mark[0]):
                strike(_actor.point(corner).lerp(_actor.point("Hip_%s_%s" % [_leg[0], _leg[1]]), 0.6 if mark[1] >= 1.0 else 0.0), mark[1], Vector3.ZERO)


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    var t := clip_time + dt
    match phase:
        "intro":
            if t > 3.1:
                _track(player_pos, TRAVERSE, dt)
            if t >= _actor.clip_length(clip):
                _idle(0.5)
            else:
                _show(clip, t)
        "fall":
            _run(Vector2.ZERO, Drive.STOP_ACCEL, player_pos, dt)
            _show(clip, minf(t, _actor.clip_length(clip)))
        "hurt", "down":
            _run(Vector2.ZERO, Drive.STOP_ACCEL, player_pos, dt)
            _slip(t)
            if phase == "hurt" or t > 2.7:
                _track(player_pos, TRAVERSE * 0.6, dt)
            else:
                _traverse = 0.0
            if phase == "down" and broken < 2 and t >= 1.02 and t < 2.50:
                # 1本だけなら、すぐに脚を引き寄せて起き上がる(1.02秒と2.50秒は同じ姿勢)
                t += 1.48
            if t >= _actor.clip_length(clip):
                _idle(0.35)
            else:
                _show(clip, t)
        "idle":
            _wait -= dt
            _track(player_pos, TRAVERSE, dt)
            _prowl(dt, player_pos)
            if _wait <= 0.0 and not stunned:
                var key := _choose(player_pos)
                if not key.is_empty():
                    _begin(key)
        "attack":
            _advance_attack(dt, player_pos)
