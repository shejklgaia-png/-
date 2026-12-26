extends RefCounted
## オーブランスの戦闘の進行。共通の物理の1コマごとに戦闘側から進める。
## 1技は1つの動作で、下の表が、いつ狙いを決め、いつ当たるかを決める。
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Actor = preload("res://orblance_gate/orblance_actor.gd")
const SERA_RADIUS := 0.29
const LINK := 0.24
## 宙にいる所から倒れる時は、ゆっくりつなぐ
const DROP_LINK := 0.5
const TURN := 1.0
## 足踏みは1周で60度、歩行は1周で4.6m。進む速さに合わせて動作を回す
const TURN_STEP := 1.0472
const WALK_STRIDE := 4.6
const WALK_SPEED := 2.6
const FAR := 9.5
const RUSH := 17.0
## 走りの半周で進む距離。どちらかの足が着く所で止まり始める
const HALF_STRIDE := 5.45
## 突進を止めて滑る距離。Dash_End がこの分を進む
const SKID := 5.0
## これより近いと、使える技は跳躍だけになる。後ろへ跳んで間合いを取り直す(選ぶ割合)
const NEAR := 4.5
const HOP_ODDS := 0.75
const ORB_SIZE := 0.42
const BEAM_SIZE := 0.15
const AMBER := Color(1.0, 0.66, 0.20)
const CORE := Color(1.0, 0.93, 0.72)
## 当たる部品の太さ
const LANCE := 0.18
const LEG := 0.26
const CLAW := 0.20
const HULL := 0.42

## 時刻はすべて動作の中の秒。溜めも余韻も動作の中にあり、ここでは止めない。
##  range 使う間合い(機体の中心から) / weight 選ばれやすさ / rest 次までの間 / lead 相手の何秒先を狙うか
##  aim   この時刻で向きと狙いが決まる / side 武器が通る横の位置(左+)。相手がその線に乗る向きへ機体を回す
##  fire  砲弾を撃つ時刻 / lit 光の槍が出ている間 / hits 脚が当たる間 / land 床に着く時刻 / stop 足が着く所までの距離
##  go    跳んでよい距離の範囲 / blast 飛び散る物に巻き込まれる半径 / past 相手を通り過ぎる距離 / span 突進の距離の範囲
const MOVES := {
    "砲撃": {"clip": "Attack_OrbCannon", "range": Vector2(7.0, 27.0), "weight": 1.1, "rest": 0.6, "lead": 0.35, "side": 0.77,
        "charge": 0.72, "aim": 1.15, "fire": 1.50, "blast": 1.7, "damage": 34},
    "ビーム薙ぎ": {"clip": "Attack_BeamLance", "range": Vector2(4.5, 13.0), "weight": 1.2, "rest": 0.6, "lead": 0.15,
        "aim": 0.80, "lit": Vector2(0.90, 1.72), "damage": 30},
    "跳躍攻撃": {"clip": "Attack_JumpSlam", "range": Vector2(0.0, 16.0), "weight": 0.7, "rest": 0.5, "lead": 0.45, "side": 0.92,
        "aim": 0.72, "hits": Vector2(1.52, 1.98), "land": 1.76, "stop": 1.35, "go": Vector2(0.0, 14.8), "blast": 1.3, "damage": 36},
    "ダッシュ突進": {"clip": "Dash_Ready", "range": Vector2(9.0, 40.0), "weight": 1.0, "rest": 0.5, "lead": 0.30, "side": -0.76,
        "aim": 0.98, "past": 4.5, "span": Vector2(9.0, 30.0), "damage": 34},
}
## 足や機体が床を打つ時刻、場所、強さ。1以上は床の破片もはねる
const STEPS := {
    "Walk": [[0.03, "claw_L", 0.35], [0.93, "claw_R", 0.35]],
    "Dash": [[0.02, "claw_L", 0.7], [0.34, "claw_R", 0.7]],
    "Attack_OrbCannon": [[0.42, "foot_R", 0.5], [0.72, "foot_L", 0.9], [1.52, "foot_R", 1.0], [1.58, "foot_L", 0.7]],
    "Attack_BeamLance": [[0.42, "foot_R", 0.6], [0.64, "foot_L", 0.4], [1.12, "foot_R", 0.6]],
    "Attack_JumpSlam": [[1.00, "claw_L", 0.9], [1.02, "claw_R", 0.9]],
    "Dash_Ready": [[0.34, "foot_R", 0.5], [0.76, "claw_R", 0.5], [0.84, "claw_R", 0.6], [1.08, "claw_R", 0.9], [1.22, "claw_R", 1.0]],
    "Dash_End": [[0.05, "foot_L", 1.0], [0.14, "foot_R", 0.9], [0.24, "foot_L", 0.8], [0.36, "foot_R", 0.7]],
    "Dash_End_R": [[0.05, "foot_R", 1.0], [0.14, "foot_L", 0.9], [0.24, "foot_R", 0.8], [0.36, "foot_L", 0.7]],
    "Back": [[0.26, "claw_L", 0.6], [0.63, "foot_R", 0.7], [0.71, "foot_L", 0.7]],
    "Hit": [[0.29, "foot_R", 0.6]],
    "Defeat": [[0.86, "tip", 0.6], [2.03, "hock_L", 1.3], [2.20, "muzzle", 1.1], [3.60, "hock_R", 0.7]],
    "Intro_Boot": [[3.84, "foot_R", 0.7], [4.62, "foot_L", 1.0]],
}
## 灯りの強さの移り変わり。起動で順に点き、撃たれると揺らぎ、撃破で消える
const LAMPS := {
    "Intro_Boot": [0.50, 0.0, 0.54, 0.6, 0.66, 0.04, 0.80, 0.04, 0.84, 0.9, 0.96, 0.15, 1.10, 1.0],
    "Hit": [0.0, 1.0, 0.05, 0.25, 0.12, 0.9, 0.18, 0.35, 0.34, 1.0],
    "Defeat": [0.0, 1.0, 0.05, 0.3, 0.13, 1.0, 1.98, 1.0, 2.04, 0.2, 2.16, 0.9, 3.30, 0.75, 3.38, 0.15, 3.52, 0.7, 3.62, 0.1, 3.95, 0.45, 4.05, 0.05, 4.30, 0.25, 4.75, 0.0],
}
## 開いた肩から熱を抜く時刻
const VENTS := {"Attack_OrbCannon": 2.60, "Intro_Boot": 1.24}

var phase := "stopped"
var id := ""
var clip := "Intro_Boot"
var clip_time := 0.0
var link := 1.0
## 狙いの上下の補正。x が槍、y が砲
var aim := Vector2.ZERO
var lamps := Vector2(0.0, 1.0)
var dirty := true
## 跳んでいる間と走り抜けている間。車体の壁を外し、カメラは振り向かない
var passing := false

var _root: Node3D
var _actor: Actor
var _shots: Shots
var _orb: Node3D
var _beam: Node3D
var _vents: Array[CPUParticles3D] = []
var _m: Dictionary = {}
var _wait := 0.0
var _seek := 0.0
var _gait := 0.0
var _link_time := LINK
var _aimed := false
var _spent := false
var _hop := false
var _goal := Vector3.ZERO
## 動作に書かれた進みに掛ける割合。跳躍の距離を相手に合わせる
var _stretch := 1.0
## 技の武器や足が通る横の位置(左+)
var _side := 0.0
var _run_left := 0.0
var _edges: Array[Array] = []
var _recent: Array[String] = []
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(world: Node3D, target: Node3D, actor: Actor) -> void:
    _root = target
    _actor = actor
    _shots = Shots.new()
    _shots.name = "OrblanceShots"
    _orb = Node3D.new()
    _orb.name = "OrblanceCharge"
    _orb.add_child(_glow(SphereMesh.new(), CORE, 1.0))
    _orb.add_child(_glow(SphereMesh.new(), AMBER, 1.5))
    # 長さ1、+Z へ伸びる光の槍。先へ細く尖る
    _beam = Node3D.new()
    _beam.name = "OrblanceBeam"
    for tint: Array in [[CORE, 0.52], [AMBER, 1.0]]:
        for part: Array in [[1.0, 0.8, 0.0, 0.62], [0.8, 0.0, 0.62, 0.38]]:
            var rod := CylinderMesh.new()
            rod.bottom_radius = part[0]
            rod.top_radius = part[1]
            rod.height = part[3]
            rod.radial_segments = 10
            rod.rings = 0
            var piece := _glow(rod, tint[0], 1.0)
            piece.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3(BEAM_SIZE * tint[1], BEAM_SIZE * tint[1], 1.0)), Vector3(0.0, 0.0, part[2] + part[3] * 0.5))
            _beam.add_child(piece)
    # 枠線は機体の下にある物だけの前後を見て描かれる。光る物も下に置き、機体の線が光の上に出ないようにする
    for node: Node3D in [_shots, _orb, _beam]:
        node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
        actor.model.add_child(node)
        for part in node.find_children("*", "GeometryInstance3D", true, false):
            var mist: bool = part is MultiMeshInstance3D and ((part.multimesh.mesh as PrimitiveMesh).material as BaseMaterial3D).transparency != 0
            part.set_meta(&"sera_skip_common_id_outline" if mist else &"sera_outline_occluder_only", true)
    _orb.hide()
    _beam.hide()
    for side in 2:
        _vents.append(_steam())
        world.add_child(_vents[side])
    _rng.randomize()


## 光る形。外側の大きい方は裏の面だけを描き、芯を中に見せる。
func _glow(shape: PrimitiveMesh, tint: Color, size: float) -> MeshInstance3D:
    var glow := StandardMaterial3D.new()
    glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    glow.albedo_color = tint
    if tint == AMBER:
        glow.cull_mode = BaseMaterial3D.CULL_FRONT
    if shape is SphereMesh:
        shape.radius = 1.0
        shape.height = 2.0
        shape.radial_segments = 14
        shape.rings = 7
    shape.material = glow
    var node := MeshInstance3D.new()
    node.mesh = shape
    node.scale = Vector3.ONE * size
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return node


## 肩から抜ける熱い蒸気。縁のぼけた煙を重ね、勢いよく噴いてから漂って消える。
func _steam() -> CPUParticles3D:
    var soft := GradientTexture2D.new()
    soft.fill = GradientTexture2D.FILL_RADIAL
    soft.fill_from = Vector2(0.5, 0.5)
    soft.fill_to = Vector2(1.0, 0.5)
    soft.gradient = Gradient.new()
    soft.gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
    soft.gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
    var mist := StandardMaterial3D.new()
    mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mist.vertex_color_use_as_albedo = true
    mist.albedo_texture = soft
    mist.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
    mist.billboard_keep_scale = true
    var puff := QuadMesh.new()
    puff.material = mist
    var steam := CPUParticles3D.new()
    steam.mesh = puff
    steam.emitting = false
    steam.one_shot = true
    steam.amount = 26
    steam.lifetime = 1.1
    steam.explosiveness = 0.55
    steam.direction = Vector3(0.0, 1.0, -0.5)
    steam.spread = 9.0
    steam.gravity = Vector3.UP * 0.6
    steam.initial_velocity_min = 4.0
    steam.initial_velocity_max = 9.0
    steam.damping_min = 8.0
    steam.damping_max = 11.0
    steam.scale_amount_min = 1.6
    steam.scale_amount_max = 2.6
    var grow := Curve.new()
    grow.add_point(Vector2(0.0, 0.25))
    grow.add_point(Vector2(0.35, 0.75))
    grow.add_point(Vector2(1.0, 1.0))
    steam.scale_amount_curve = grow
    var fade := Gradient.new()
    fade.set_color(0, Color(0.92, 0.94, 0.96, 0.42))
    fade.set_color(1, Color(0.92, 0.94, 0.96, 0.0))
    steam.color_ramp = fade
    steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return steam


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
    if _shots != null:
        _drop_effects()
        _shots.clear()


## よろけない間。宙や突進の途中で止めると、その場で浮いたまま固まってしまう。
func steady() -> bool:
    return phase == "boot" or phase == "hop" or clip == "Dash" or clip == "Dash_Ready" and clip_time > 1.04 \
        or clip.begins_with("Dash_End") and clip_time < 0.50 or clip == "Attack_JumpSlam" and clip_time > 0.90 and clip_time < 1.98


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


func _drop_effects() -> void:
    aim = Vector2.ZERO
    _orb.hide()
    _beam.hide()
    _edges.clear()


func _idle(pause: float) -> void:
    phase = "idle"
    id = ""
    passing = false
    _wait = pause
    _seek = 0.0
    _drop_effects()
    _show("Idle", 0.0, 0.3)


# --- choosing -----------------------------------------------------------

## 間合いに合い、向きも足りている技から選ぶ。続けて同じ技は出さない。
func _choose(player_pos: Vector3) -> String:
    var distance := _floor(player_pos - _root.global_position).length()
    var gap := absf(angle_difference(_root.rotation.y, _bearing(player_pos)))
    var total := 0.0
    var odds := {}
    for key: String in MOVES:
        var m: Dictionary = MOVES[key]
        if distance < m.range.x or distance > m.range.y or gap > (1.2 if key == "跳躍攻撃" else 0.6):
            continue
        var ago := _recent.rfind(key)
        var again: float = 1.0 if ago < 0 else [0.0, 0.0, 0.45, 0.8][mini(_recent.size() - ago, 3)]
        # 足元では使える技が跳躍だけなので、間を置けば続けて出してよい
        if again <= 0.0 and distance < NEAR and _seek > 1.4:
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
    _stretch = 1.0
    _side = _m.get("side", 0.0)
    _show(_m.clip, 0.0)


# --- movement -----------------------------------------------------------

func _face(yaw: float, rate: float, dt: float) -> float:
    var gap := angle_difference(_root.rotation.y, yaw)
    var turn := clampf(gap * (1.0 - exp(-dt * 8.0)), -dt * rate, dt * rate)
    _root.rotation.y += turn
    return turn / dt


## 相手が、機体の正面から side だけ横の線に乗る向き。
func _bearing(goal: Vector3, side: float = 0.0) -> float:
    var away := _floor(goal - _root.global_position)
    return atan2(away.x, away.z) - asin(clampf(side / maxf(0.5, away.length()), -0.6, 0.6))


func _drive(step: float) -> void:
    var p := _root.global_position + _forward() * step
    _root.position.x = p.x
    _root.position.z = p.z


## 相手へ向き直りながら、歩く・足踏みで回るを選び、技の間合いを作る。
func _walk(dt: float, player_pos: Vector3) -> void:
    var gap := absf(angle_difference(_root.rotation.y, _bearing(player_pos)))
    var turning := _face(_bearing(player_pos), TURN, dt)
    var distance := _floor(player_pos - _root.global_position).length()
    _gait = move_toward(_gait, WALK_SPEED if gap < 0.7 and distance > FAR else 0.0, 7.0 * dt)
    _drive(_gait * dt)
    if _gait > 0.35:
        _loop("Walk", dt * _gait / WALK_STRIDE)
    elif absf(turning) > 0.25 or clip.begins_with("Turn") and absf(turning) > 0.08:
        _loop("Turn" if turning > 0.0 else "Turn_R", dt * clampf(absf(turning), 0.4, TURN) / TURN_STEP)
    else:
        _loop("Idle", dt / _actor.clip_length("Idle"))


## 繰り返す動作を、1周を1とした量だけ進める。
func _loop(next: String, turns: float) -> void:
    var length := _actor.clip_length(next)
    _show(next, fposmod((clip_time if next == clip else 0.0) + turns * length, length), 0.26)


## 動作に書かれた道筋の差だけ機体を進める。
func _follow(t0: float, t: float) -> void:
    _drive((_actor.travel(clip, t) - _actor.travel(clip, t0)).z * _stretch)


## 砲と槍を相手に向けたまま、低く跳んで離れる。当たりはない。
func _advance_hop(dt: float, player_pos: Vector3) -> void:
    var t := clip_time + dt
    if t < 0.20:
        _face(_bearing(player_pos), TURN, dt)
    _follow(clip_time, t)
    if t >= _actor.clip_length(clip):
        _idle(0.15)
    else:
        _show(clip, t)


# --- attacks ------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    if clip == "Dash":
        _advance_run(dt)
        return
    var t0 := clip_time
    var t := t0 + dt
    var goal := player_pos + _player_run * float(_m.lead)
    if t0 <= 0.0 and id == "跳躍攻撃" and angle_difference(_root.rotation.y, _bearing(goal)) < 0.0:
        # 相手のいる側の足で踏む
        _side = -_side
    if t < float(_m.aim):
        _face(_bearing(goal, _side), 1.6, dt)
        _goal = _floor(goal)
    elif not _aimed:
        _aimed = true
        _commit()
    _follow(t0, t)
    match id:
        "砲撃":
            _lay_gun(t0, t)
        "ビーム薙ぎ":
            _lay_lance(t)
        "跳躍攻撃":
            passing = t > 0.98 and t < float(_m.land)
            if t0 < float(_m.land) and t >= float(_m.land):
                for side in ["L", "R"]:
                    _shots.strike(_actor.point("foot_" + side), 1.3, _forward() * 0.4)
        "ダッシュ突進":
            passing = clip == "Dash_Ready" and t > 1.04 or clip != "Dash_Ready" and t < 0.42
    if t < _actor.clip_length(clip):
        _show(clip, t)
    elif clip == "Dash_Ready":
        _show("Dash", 0.0, 0.08)
    else:
        _hop = _rng.randf() < HOP_ODDS
        _idle(float(_m.rest))


## 向きと狙いが決まった瞬間。ここから先は変えない。
func _commit() -> void:
    var gap := (_goal - _floor(_root.global_position)).length()
    match id:
        "跳躍攻撃":
            _stretch = clampf(sqrt(maxf(0.0, gap * gap - _side * _side)) - float(_m.stop), _m.go.x, _m.go.y) / _actor.travel(clip, 99.0).z
        "ダッシュ突進":
            # 足の運びが途切れない所で止まり始める
            var run := clampf(gap + float(_m.past), _m.span.x, _m.span.y) - _actor.travel(clip, 99.0).z - SKID
            _run_left = maxf(1.0, roundf(run / HALF_STRIDE)) * HALF_STRIDE


## 槍を低く抱えたまま走り抜ける。
func _advance_run(dt: float) -> void:
    passing = true
    var step := minf(_run_left, RUSH * dt)
    _drive(step)
    _run_left -= step
    if _run_left <= 0.01:
        _show("Dash_End" if absf(clip_time / _actor.clip_length("Dash") - 0.5) > 0.25 else "Dash_End_R", 0.0, 0.08)
    else:
        _loop("Dash", step / (HALF_STRIDE * 2.0))


## 砲身を狙った所へ向けて溜め、撃つ。
func _lay_gun(t0: float, t: float) -> void:
    var fire: float = _m.fire
    if t0 >= fire:
        aim.y *= 0.9
        lamps.y = lerpf(0.2, 1.0, smoothstep(fire + 0.4, fire + 1.8, t))
        return
    var from := _actor.muzzle("L")
    var way := from.basis.z.normalized()
    var drop := atan2(from.origin.y - 0.9, maxf(2.0, _floor(_goal - from.origin).length()))
    aim.y = clampf(aim.y + drop - asin(clampf(-way.y, -1.0, 1.0)), -Actor.AIM_LIMIT, Actor.AIM_LIMIT) * smoothstep(0.5, 0.9, t)
    var charge := clampf((t - float(_m.charge)) / (fire - float(_m.charge)), 0.0, 1.0)
    # 機体の灯りを落とし、力を砲へ回す
    lamps = Vector2(1.0 - 0.7 * charge, 1.0 + 4.0 * charge)
    if t >= fire:
        _shots.fire([from.origin] as Array[Vector3], [way] as Array[Vector3], _goal,
            {"size": ORB_SIZE, "speed": 28.0, "arc": 0.25, "blast": _m.blast, "damage": _m.damage})


## 光の槍が、狙った間合いで人の胸の高さを通るように手首を合わせる。
func _lay_lance(t: float) -> void:
    var lit: Vector2 = _m.lit
    var from := _actor.muzzle("R")
    var drop := atan2(from.origin.y - 1.15, _reach() - 1.6)
    aim.x = clampf(aim.x + drop - asin(clampf(-from.basis.z.normalized().y, -1.0, 1.0)), -Actor.AIM_LIMIT, Actor.AIM_LIMIT) \
        * smoothstep(0.45, lit.x, t) * (1.0 - smoothstep(lit.y, lit.y + 0.4, t))
    lamps.x = 1.0 - 0.75 * smoothstep(0.50, lit.x, t) * (1.0 - smoothstep(lit.y, lit.y + 0.5, t))


## 砲口や槍の先で膨らむ光。
func _hold_orb(from: Transform3D, size: float) -> void:
    _orb.visible = size > 0.01
    size = maxf(size, 0.01) * (1.0 + 0.06 * sin(clip_time * 80.0))
    _orb.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * size), from.origin + from.basis.z.normalized() * size * 0.7)


## 光の槍の長さ。正面を通る時に、先が狙った相手の1.6m先へ届く。
func _reach() -> float:
    return clampf((_goal - _floor(_root.global_position)).length() - 3.0, 1.9, 10.4) + 1.6


# --- contact ------------------------------------------------------------

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius


## 部品を [端, 端, 太さ] で受け取り、前のコマの位置から今の位置まで動く間に相手へ触れたかを調べる。
## 速い振りがすり抜けないよう細かく刻む。
func _swept(parts: Array[Array], foot: Vector3) -> bool:
    var before := _edges if _edges.size() == parts.size() else parts
    _edges = parts
    for s in 8:
        var u := (s + 1) / 8.0
        for k in parts.size():
            if _touches(before[k][0].lerp(parts[k][0], u), before[k][1].lerp(parts[k][1], u), foot, parts[k][2] + SERA_RADIUS):
                return true
    return false


func _result(player_pos: Vector3, along: Vector3 = Vector3.ZERO) -> Dictionary:
    _spent = true
    # 機体から離れる向きに、当たった物が動いた向きを足した方へ飛ばす
    var push := (_floor(player_pos - _root.global_position).normalized() + _floor(along).normalized()).normalized()
    return {"damage": _m.damage, "direction": push if not push.is_zero_approx() else _forward()}


## 表示中の姿勢で当たりを調べ、光の槍を砲口に合わせる。姿勢を反映した後に、同じ1コマの中で呼ぶ。
func contact(player_pos: Vector3, dt: float) -> Array[Dictionary]:
    var hits: Array[Dictionary] = []
    for s in _shots.advance(dt, player_pos):
        hits.append({"damage": s.damage, "direction": s.push})
    if phase != "attack":
        return hits
    var hit := {}
    match id:
        "砲撃":
            var charge := clampf((clip_time - float(_m.charge)) / (float(_m.fire) - float(_m.charge)), 0.0, 1.0)
            _hold_orb(_actor.muzzle("L"), ORB_SIZE * (0.12 + 0.88 * charge * charge) if charge > 0.0 and charge < 1.0 else 0.0)
        "ビーム薙ぎ":
            hit = _sweep(player_pos)
        "跳躍攻撃":
            hit = _stamp(player_pos)
        "ダッシュ突進":
            hit = _ram(player_pos)
    if not hit.is_empty():
        hits.append(hit)
    return hits


func _sweep(player_pos: Vector3) -> Dictionary:
    var lit: Vector2 = _m.lit
    var from := _actor.muzzle("R")
    _hold_orb(from, 0.2 * smoothstep(0.55, lit.x, clip_time) * (1.0 - smoothstep(lit.y - 0.05, lit.y + 0.25, clip_time)))
    var width := smoothstep(lit.x, lit.x + 0.05, clip_time) * (1.0 - smoothstep(lit.y - 0.10, lit.y, clip_time))
    _beam.visible = width > 0.0
    if width <= 0.0:
        _edges.clear()
        return {}
    var way := from.basis.z.normalized()
    var reach := _reach() * smoothstep(lit.x - 0.02, lit.x + 0.11, clip_time)
    var pulse := width * (1.0 + 0.10 * sin(clip_time * 95.0))
    _beam.global_transform = Transform3D(Basis.looking_at(-way).scaled_local(Vector3(pulse, pulse, maxf(0.01, reach))), from.origin)
    var tip := from.origin + way * reach
    var along: Vector3 = Vector3.ZERO if _edges.is_empty() else tip - _edges[0][1]
    # 光だけでなく、振り抜く槍そのものにも当たる
    if _swept([[from.origin, tip, BEAM_SIZE], [_actor.point("elbow"), from.origin, LANCE]], player_pos) and not _spent and width > 0.5:
        return _result(player_pos, along)
    return {}


## 脚と爪、下りてくる機体の腹。
func _limbs() -> Array[Array]:
    var parts: Array[Array] = [[_actor.point("hip"), _actor.point("beak"), HULL]]
    for side: String in ["L", "R"]:
        var hock := _actor.point("hock_" + side)
        var foot := _actor.point("foot_" + side)
        parts.append_array([[_actor.point("knee_" + side), hock, LEG], [hock, foot, LEG], [foot, _actor.point("claw_" + side), CLAW]])
    return parts


## 跳躍の着地。踏みつける脚と腹、または足が割った床の破片。どれか1回だけ当たる。
func _stamp(player_pos: Vector3) -> Dictionary:
    if clip_time < _m.hits.x or clip_time > _m.hits.y:
        _edges.clear()
        return {}
    if _swept(_limbs(), player_pos) and not _spent:
        return _result(player_pos)
    if not _spent and clip_time >= float(_m.land) and clip_time < float(_m.land) + 0.06 and player_pos.y < 0.9:
        for side in ["L", "R"]:
            var spot := Geometry3D.get_closest_point_to_segment(player_pos, _floor(_actor.point("foot_" + side)), _floor(_actor.point("claw_" + side)))
            if _floor(player_pos - spot).length() < float(_m.blast) + SERA_RADIUS:
                return _result(player_pos)
    return {}


## 突進。抱えた槍と、その後ろから来る脚と胴。
func _ram(player_pos: Vector3) -> Dictionary:
    if clip == "Dash_Ready" and clip_time < 1.08 or clip.begins_with("Dash_End") and clip_time > 0.34:
        _edges.clear()
        return {}
    var parts := _limbs()
    parts.append([_actor.point("elbow"), _actor.point("tip"), LANCE])
    if _swept(parts, player_pos) and not _spent:
        return _result(player_pos, _forward())
    return {}


# --- being hit ----------------------------------------------------------

## よろけ。起動中、跳躍の空中、突進と飛び退きの間は受け付けない。
func interrupt() -> void:
    if phase == "stopped" or phase == "fall" or steady():
        return
    phase = "hurt"
    id = ""
    passing = false
    _gait = 0.0
    _drop_effects()
    clip = ""
    _show("Hit", 0.0, 0.10)


## 撃破。宙にいる時は、降りながら崩れ落ちる。
func fall() -> void:
    var high := clip == "Dash" or clip == "Back" or clip == "Attack_JumpSlam" and passing
    _run_left = 2.4 if clip == "Dash" else 0.0
    phase = "fall"
    id = ""
    passing = true
    _drop_effects()
    _shots.clear()
    _show("Defeat", 0.0, DROP_LINK if high else LINK)


## 撃破の動作が終わるまでの秒数の目安。
func fall_time() -> float:
    return _actor.clip_length("Defeat")


# --- clock --------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    var before := clip
    var from := clip_time
    lamps = Vector2.ONE
    _step(dt, player_pos, stunned)
    if LAMPS.has(clip):
        lamps.x = _lamp(LAMPS[clip])
    if clip != before:
        return
    for foot: Array in STEPS.get(clip, []):
        if from < float(foot[0]) and clip_time >= float(foot[0]):
            var at := _actor.point(foot[1])
            if float(foot[2]) < 1.0:
                _shots.dust(at, foot[2])
            else:
                _shots.strike(at, foot[2] * 0.7)
    if from < float(VENTS.get(clip, 99.0)) and clip_time >= float(VENTS.get(clip, 99.0)):
        for side in 2:
            _vents[side].global_transform = Transform3D(_root.global_basis, _actor.point(["vent_L", "vent_R"][side]))
            _vents[side].restart()


## 表の [時刻, 強さ, …] から、今の灯りの強さを読む。
func _lamp(rows: Array) -> float:
    for i in range(0, rows.size(), 2):
        if clip_time < float(rows[i]):
            return rows[1] if i == 0 else lerpf(rows[i - 1], rows[i + 1], inverse_lerp(rows[i - 2], rows[i], clip_time))
    return rows[-1]


func _step(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "fall":
        # 突進の途中で倒れた時は、勢いを残して前へ崩れる
        var slide := _run_left * minf(1.0, dt * 5.0)
        _run_left -= slide
        _drive(slide)
        _show("Defeat", minf(clip_time + dt, _actor.clip_length("Defeat")))
        # 決着の後は contact() が呼ばれない。土ぼこりはここで進める
        _shots.advance(dt, player_pos)
        return
    if _player_last.is_finite():
        _player_run = _player_run.lerp((_floor(player_pos - _player_last) / dt).limit_length(4.5), 1.0 - exp(-dt * 9.0))
    _player_last = player_pos
    if stunned and phase != "hurt" and not steady():
        return
    match phase:
        "boot", "hurt":
            _show(clip, clip_time + dt)
            if clip_time >= _actor.clip_length(clip):
                _idle(0.35)
        "idle":
            _wait -= dt
            _walk(dt, player_pos)
            if _wait <= 0.0:
                if _hop and _floor(player_pos - _root.global_position).length() < NEAR:
                    _hop = false
                    phase = "hop"
                    _stretch = 1.0
                    _gait = 0.0
                    _show("Back", 0.0)
                    return
                _seek += dt
                var next := _choose(player_pos)
                if not next.is_empty():
                    _gait = 0.0
                    _begin(next)
        "hop":
            _advance_hop(dt, player_pos)
        "attack":
            _advance_attack(dt, player_pos)
