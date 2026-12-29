extends "res://taran_gate/taran_moves.gd"
## スティングレイの戦い方。技の進め方、照射、噴射炎は親と同じ。ここで変えるのは次の所だけ。
##  ・飛んでいる機体の間合い取り。行きたい向きへ先に傾き、遅れて進み、行き過ぎてから止まる
##  ・床を打つ四角の当たり(尾落とし、急降下)と、白い縁の衝撃波。縁は、実際に当たる所の端で止まる
##  ・翼の下の筒から撃つとげ。今いる所と、走って行く先を、交互に狙う
const StingrayActor = preload("res://stingray_gate/stingray_actor.gd")
const StingrayFire = preload("res://stingray_gate/stingray_fire.gd")
const Ground = preload("res://scripts/bittaran_ground_fx.gd")
## 間合いを取る速さ(前後、横)と、速さの変わり方
const PACE := Vector2(5.2, 2.7)
const PULL := 1.9
const PUSH := 6.5
const TILT := 4.0
const TURN_MOST := 1.5
const TURN_EASE := 4.5
## 体力が半分を切った後の、技の後の休みの長さ
const HURRY_REST := 0.55
## 床を打つ音の前に、尾が風を切る音を出す時刻
const SWINGS := {"Tail_Thrust": [0.95, 2.02], "Tail_Slam": [1.20], "Tail_Spin": [0.98, 1.30]}

## 床が揺れるほどの一撃があった所
signal shook(point: Vector3)

## 体力が半分を切ったか。戦闘側が入れる
var hurried := false
var _grounds := {}
var _pressed := false
var _drift := Vector3.ZERO
var _push := Vector3.ZERO
var _spin := 0.0
var _side := 1.0
var _swap := 2.0
## 混ざり具合(前後と横)
var _bank := Vector2.ZERO


func setup(world: Node3D, target: Node3D, actor: Actor, kind: Dictionary) -> void:
    super.setup(world, target, actor, kind)
    _slash.name = "StingraySlash"
    _impact.name = "StingrayImpact"
    _fire = StingrayFire.new()
    _fire.setup(_impact, [])
    Shots.under(_fire, actor.model)
    for key: String in kind.moves:
        var m: Dictionary = kind.moves[key]
        if not m.has("press"):
            continue
        var ground := Ground.new()
        ground.name = "StingrayGround_" + String(m.press.ground)
        ground.sole = m.press.half
        ground.reach = (m.press.half as Vector2) + Vector2.ONE * SERA_RADIUS
        world.add_child(ground)
        _grounds[m.press.ground] = ground
    # 幕が開いた時から、登場の1コマ目の空にいる。待機の姿勢を見せると、始まった時に空へ跳んで見える
    _show("Intro_Boot", 0.0)
    link = 1.0


func _begin(key: String) -> void:
    super._begin(key)
    _pressed = false
    _slash.keep = 6
    _slash.strong = 0.42
    _drift = Vector3.ZERO
    _push = Vector3.ZERO
    _spin = 0.0


func _idle(pause: float) -> void:
    var from := phase
    super._idle(pause * (HURRY_REST if hurried and from == "attack" else 1.0))
    _bank = Vector2.ZERO
    if _rng.randf() < 0.45:
        _side = -_side


# --- 飛ぶ ----------------------------------------------------------------

func pose() -> void:
    if phase != "idle":
        super.pose()
        return
    dirty = false
    var ahead := absf(_bank.x)
    var aside := absf(_bank.y)
    var mix: Array = [["Idle", _breath * _actor.clip_length("Idle"), maxf(0.0, 1.0 - ahead - aside)]]
    var walk := "Walk" if _bank.x >= 0.0 else "Back"
    mix.append([walk, _gait * _actor.clip_length(walk), ahead])
    var turn := "TurnL" if _bank.y >= 0.0 else "TurnR"
    mix.append([turn, _gait * _actor.clip_length(turn), aside])
    _actor.apply_pose(mix, link)


## 尾落としの間は、動作の中で後ろを向いている。よろけと撃破は正面から始まるので、先に向きを機体へ渡す(渡さないと、つなぐ間に半回転する)。
func _keep_turn() -> float:
    var by := (_actor as StingrayActor).facing()
    if absf(by) < 0.5:
        return 0.0
    _root.rotation.y += by
    (_actor as StingrayActor).give_turn(by)
    return by


func interrupt() -> void:
    if phase == "attack" and not steady():
        _keep_turn()
    super.interrupt()


func fall() -> void:
    var by := _keep_turn() if phase == "attack" else 0.0
    super.fall()
    # 滑る向きは、機体の向きを変える前のまま
    _slide *= signf(cos(by))


## 間合いを keep に保ち、相手のまわりを横へ流れる。向きも、少し遅れて付いて行く。
func _prowl(dt: float, player_pos: Vector3, chase: bool) -> void:
    var away := _floor(player_pos - _root.global_position)
    var far := away.length()
    var keep: Vector2 = _kind.keep
    if chase and _seek > 1.4:
        keep = Vector2(_kind.close, float(_kind.close) + 1.2)
    var want := Vector3.ZERO
    if far > 0.05:
        var ahead := away / far
        if far > keep.y:
            want += ahead * minf(PACE.x * lerpf(1.0, 1.7, smoothstep(12.0, 22.0, far)), (far - keep.y) * 1.8 + 0.6)
        elif far < keep.x:
            want -= ahead * minf(PACE.x, (keep.x - far) * 2.0 + 0.4)
        want += ahead.cross(Vector3.UP) * _side * PACE.y
    _swap -= dt
    if _swap <= 0.0:
        _swap = _rng.randf_range(1.6, 3.4)
        if _rng.randf() < 0.4:
            _side = -_side
    var need := ((want - _drift) * PULL).limit_length(PUSH)
    _push = _push.lerp(need, 1.0 - exp(-dt * TILT))
    _drift += _push * dt
    _move(_drift * dt)
    var gap := 0.0 if far < UNDER else _gap_to(player_pos)
    _spin = lerpf(_spin, clampf(gap * 2.6, -TURN_MOST, TURN_MOST), 1.0 - exp(-dt * TURN_EASE))
    _root.rotation.y += _spin * dt
    # 体は、押す向きへ先に倒れる。止まる時は逆へ起きる
    var push := _push.rotated(Vector3.UP, -_root.rotation.y)
    var drift := _drift.rotated(Vector3.UP, -_root.rotation.y)
    var goal := Vector2(push.z * 0.13 + drift.z * 0.10, push.x * 0.12 + drift.x * 0.11 + _spin * 0.25)
    goal = goal.clamp(Vector2(-0.85, -0.85), Vector2(0.95, 0.85))
    if absf(goal.x) + absf(goal.y) > 1.0:
        goal /= absf(goal.x) + absf(goal.y)
    _bank = _bank.lerp(goal, 1.0 - exp(-dt * 5.0))
    _gait = fposmod(_gait + dt / _actor.clip_length("Walk"), 1.0)
    _breath = fposmod(_breath + dt / _actor.clip_length("Idle"), 1.0)
    dirty = true


func _jet_power() -> Array[float]:
    var power := super._jet_power()
    if phase == "idle":
        for i in power.size() - 1:
            power[i] = IDLE_LIFT + 0.35 * maxf(0.0, -_bank.x)
        power[-1] = 0.9 * maxf(0.0, _bank.x)
    return power


# --- 技 ------------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    var before := clip_time
    super._advance_attack(dt, player_pos)
    if phase != "attack":
        return
    if _m.has("home") and _during(_m.home, "span", clip_time):
        _hover_over(dt)
    if _m.has("creep") and _during(_m.beam, "span", clip_time):
        _root.rotation.y += clampf(_gap_to(player_pos), -float(_m.creep) * dt, float(_m.creep) * dt)
    for at: float in SWINGS.get(clip, []):
        if before < at and clip_time >= at:
            (_fire as StingrayFire).say("swing")


## 空にいる間に、狙いの真上へ寄る。近づくほどゆっくりになる。
func _hover_over(dt: float) -> void:
    var way := _floor(_goal - _root.global_position)
    var most := float(_m.home.speed) * smoothstep(float(_m.home.span.x), float(_m.home.span.x) + 0.22, clip_time)
    _move(way.limit_length(minf(most * dt, way.length() * (1.0 - exp(-dt * 7.5)))))


func _shoot(dt: float, player_pos: Vector3, _evading: bool, found: Array[Dictionary]) -> void:
    if phase == "attack":
        var shots: Array = _m.get("shots", [])
        while _fired < shots.size() and clip_time >= float(shots[_fired].t):
            var s: Dictionary = shots[_fired]
            _fired += 1
            var shot := {"damage": s.damage, "speed": s.speed, "blast": 0.0, "volley": _volleys.get_or_add(s.volley, {})}
            for gun: Array in s.from:
                var at := _actor.whole(gun[0])
                var from := at * (gun[1] as Vector3)
                var goal := player_pos + Vector3.UP * CHEST
                goal += _player_run * (from.distance_to(goal) / float(s.speed)) * float(s.lead)
                (_fire as StingrayFire).spike(from, (goal - from).normalized(), shot)
    found.append_array(_fire.advance(dt, player_pos, _player_run))


## 床を打つ四角の、中心と向き。
func _pad(press: Dictionary) -> Transform3D:
    var turn := Basis(Vector3.UP, _root.rotation.y)
    return Transform3D(turn, _floor(_root.global_position) + turn * (press.at as Vector3))


## 当たるかどうかは、見えている部品や光に触れたかだけで決める。ステップの間だけ当たらない、という扱いはしない。
func contact(player_pos: Vector3, dt: float, _evading: bool) -> Array[Dictionary]:
    var found := super.contact(player_pos, dt, false)
    if phase == "attack" and not _pressed and _m.has("press") and _during(_m.press, "span", clip_time):
        var pad := _pad(_m.press)
        var p := pad.affine_inverse() * _floor(player_pos)
        if (Vector2(p.x, p.z).abs() - (_m.press.half as Vector2)).max(Vector2.ZERO).length() <= SERA_RADIUS:
            _pressed = true
            # ボスから見て外側へ飛ばす。体の真下では、近い方の脇へ
            var out := _floor(player_pos - _root.global_position)
            if out.length() < 0.35:
                out = pad.basis * Vector3(signf(p.x) if absf(p.x) > 0.01 else 1.0, 0.0, 0.0)
            found.append({"damage": _m.press.damage, "direction": out.normalized()})
    if phase == "attack" and _m.get("blow", false):
        for hit in found:
            hit["blow"] = true
            if _m.has("aside"):
                # 走り抜ける体の下に残さない。進む線から、近い方の斜め外へ
                var across := _root.global_basis.x * (signf((player_pos - _root.global_position).dot(_root.global_basis.x)) + 0.01)
                hit["direction"] = _floor(_forward() + across).normalized()
    return found


# --- 時計 ------------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    var from := clip_time
    var before := clip
    super.advance(dt, player_pos, stunned)
    if phase == "idle" or clip != before:
        return
    for mark: Array in _kind.marks.get(clip, []):
        if from < float(mark[0]) and clip_time >= float(mark[0]):
            _strike(mark[1])


## 尾や体が床に着いた。白い縁は、当たりのある一撃(tail / belly)だけに出す。
func _strike(what: String) -> void:
    var spot := _floor(_root.global_position)
    match what:
        "tail", "belly":
            var pad := _pad(_m.press)
            _grounds[what].emit_stomp(pad)
            spot = pad.origin
        "crash", "settle":
            # 墜ちた機体の範囲。土煙の形は床の軸に揃うので、向きに合わせて囲み直す
            var turn := _root.rotation.y + deg_to_rad(37.0)
            var half := Vector2(2.3, 2.4)
            var wide := Vector2(absf(cos(turn)) * half.x + absf(sin(turn)) * half.y, absf(sin(turn)) * half.x + absf(cos(turn)) * half.y)
            _grounds["belly"].emit_body_fall(spot, wide, 1.0 if what == "crash" else 0.35)
    if what != "settle":
        (_fire as StingrayFire).say("thud")
        shook.emit(spot)
