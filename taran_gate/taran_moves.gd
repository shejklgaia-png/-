extends "res://walker_gate/walker_moves.gd"
## ビットタランのバージョン違いの進行。walker_moves に、砲や首だけの狙い(track)、照射(beam)、噴射炎(jets)を足す。
## 照射が当たるのは、見えている光の筋に触れた時だけ。撃っている間の砲の回りは遅く、横へ走れば外せる。
const Beam = preload("res://taran_gate/taran_beam.gd")
const Jets = preload("res://taran_gate/taran_jets.gd")
## 使わない間、砲や首を動作の向きへ戻す速さ
const HOME_RATE := 1.1
const IDLE_LIFT := 0.5
## 照射と掃射で、撃つ何秒前に狙いを止めるか
const LOCK := 0.28
const LOCK_STREAM := 0.55
## 撃っている間、相手のいる所で筋が動く速さの上限(m/秒)。走る速さより遅い
const SWEEP := 2.4
var _beam: Beam
var _lift: Jets
var _front: Jets
var _tail: Jets
var _beam_next := 0.0
var _beam_hits := 0


func setup(world: Node3D, target: Node3D, actor: Actor, kind: Dictionary) -> void:
    super.setup(world, target, actor, kind)
    for key: String in kind.moves:
        var m: Dictionary = kind.moves[key]
        if m.has("beam"):
            _beam = Beam.new(m.beam.radius, m.beam.tint)
            Shots.under(_beam, actor.model)
            break
    if kind.has("jets"):
        # 前の2基だけを強く吹かす技があるので、前と後ろを分ける
        var lift: Array = kind.jets.lift
        _front = Jets.new(lift.slice(0, 2))
        _lift = Jets.new(lift.slice(2))
        _tail = Jets.new(kind.jets.tail)
        for jet: Jets in [_front, _lift, _tail]:
            Shots.under(jet, actor.model)


func stop() -> void:
    super.stop()
    if _beam != null:
        _beam.stop()


func _begin(key: String) -> void:
    super._begin(key)
    _beam_next = 0.0
    _beam_hits = 0


func interrupt() -> void:
    super.interrupt()
    if phase == "hurt" and _beam != null:
        _beam.stop()


func fall() -> void:
    super.fall()
    if _beam != null:
        _beam.stop()


func _tracking(t: float) -> bool:
    if _m.has("beam"):
        return t < float(_m.beam.span.y)
    return super._tracking(t)


## 照射と掃射は、相手の行き先を読まない。
func _due_at(t: float) -> float:
    return t if _m.has("beam") or _m.has("stream") else super._due_at(t)


# --- 狙い ----------------------------------------------------------------

## 砲や首を、それぞれの砲口の向きが狙いへ合うように回す。
func _aim_guns(_dt: float, t: float) -> void:
    var track: Dictionary = _m.get("track", {})
    if track.is_empty() or t < float(track.span.x) or t > float(track.span.y):
        return
    var firing := t >= float(_m.beam.span.x if _m.has("beam") else _m.stream.span.x if _m.has("stream") else track.span.y)
    var rate: float = track.fire if firing else track.ready
    if not firing and (_m.has("beam") or _m.has("stream")) and t > float(_m.beam.span.x if _m.has("beam") else _m.stream.span.x) - (LOCK if _m.has("beam") else LOCK_STREAM):
        # 撃つ直前に狙いを止める。横へ走り続けていれば、最初の一筋は後ろを通る
        return
    for gun: Array in _guns():
        var joint: String = gun[0]
        # 照射の砲口は、反動で下がる砲身の側にある。回すのは砲の全体
        var turn: String = joint if joint in track.joints else track.joints[0]
        var at := _actor.whole(joint)
        var from := at * (gun[1] as Vector3)
        var way := (at.basis * (gun[2] as Vector3)).normalized()
        var to := _goal + Vector3.UP * CHEST - from
        # 遠い相手ほど筋の先は速く動く。先の速さにも上限を付け、走れば必ず抜けられるようにする
        var pace := minf(rate, SWEEP / maxf(2.0, _floor(to).length())) if firing else rate
        var now: Vector2 = _actor.turns.get(turn, Vector2.ZERO)
        var want := now + Vector2(angle_difference(atan2(way.x, way.z), atan2(to.x, to.z)),
            atan2(-to.y, maxf(2.0, _floor(to).length())) - asin(clampf(-way.y, -1.0, 1.0)))
        want = want.clamp(-(track.most as Vector2), track.most)
        _actor.turns[turn] = Vector2(move_toward(now.x, want.x, pace * _dt), move_toward(now.y, want.y, pace * _dt))


func _guns() -> Array:
    if _m.has("beam"):
        return [_m.beam.gun]
    if _m.has("stream"):
        return _m.stream.guns
    return _m.shots[0].from


## 狙いを終えた砲を、動作の向きへ戻す。
func _relax(dt: float) -> void:
    var held: Array = []
    if phase == "attack" and _m.has("track") and clip_time <= float(_m.track.span.y):
        held = _m.track.joints
    for joint: String in _actor.turns.keys():
        if joint in held:
            continue
        var left := (_actor.turns[joint] as Vector2).move_toward(Vector2.ZERO, HOME_RATE * dt)
        dirty = true
        if left == Vector2.ZERO:
            _actor.turns.erase(joint)
        else:
            _actor.turns[joint] = left


# --- 照射と噴射炎 ----------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    super.advance(dt, player_pos, stunned)
    if phase == "stopped" or dt <= 0.0:
        return
    _relax(dt)
    if _lift != null:
        var power := _jet_power()
        _front.advance(_actor, power[0], dt)
        _lift.advance(_actor, power[1], dt)
        _tail.advance(_actor, power[2], dt)
    if _beam != null and phase != "attack":
        _beam.fade(dt)


## [前の2基, 後ろの2基, 尾] の炎の強さ。
func _jet_power() -> Array[float]:
    match phase:
        "fall":
            var left := _curve(_kind.fall_jets, clip_time)
            return [left, left, 0.0]
        "wake":
            var up := _curve(_kind.wake_jets, clip_time)
            return [up, up, 0.0]
        "attack":
            var rows: Dictionary = _m.get("jets", {})
            var lift := _curve(rows.lift, clip_time) if rows.has("lift") else IDLE_LIFT
            return [_curve(rows.front, clip_time) if rows.has("front") else lift, lift,
                _curve(rows.tail, clip_time) if rows.has("tail") else 0.0]
    var run := absf(_run)
    return [IDLE_LIFT + 0.25 * run, IDLE_LIFT + 0.25 * run, 0.55 * maxf(0.0, _run)]


func contact(player_pos: Vector3, dt: float, evading: bool) -> Array[Dictionary]:
    var found := super.contact(player_pos, dt, evading)
    if _beam == null or phase != "attack" or not _m.has("beam"):
        return found
    var b: Dictionary = _m.beam
    var at := _actor.whole(b.gun[0])
    var from := at * (b.gun[1] as Vector3)
    var way := (at.basis * (b.gun[2] as Vector3)).normalized()
    if clip_time >= float(b.span.x) and clip_time <= float(b.span.y):
        var reach: float = _beam.fire(from, way, dt)
        if clip_time >= _beam_next and _beam_hits < int(b.most) and not evading \
                and _touches(from, from + way * reach, player_pos, SERA_RADIUS + float(b.radius)):
            _beam_next = clip_time + float(b.tick)
            _beam_hits += 1
            found.append({"damage": b.damage, "direction": _floor(way).normalized()})
        if _beam.scorch(dt):
            _impact.dust(from + way * reach, 0.45, _floor(way) * 0.4)
    elif clip_time >= float(b.charge) and clip_time < float(b.span.x):
        _beam.gather(from, way, (clip_time - float(b.charge)) / (float(b.span.x) - float(b.charge)), dt)
    else:
        _beam.fade(dt)
    return found
