extends "res://walker_gate/walker_moves.gd"
## 重装二脚「ブルワーク」の戦い方。進め方は walker_moves.gd と同じで、7mの大きさに合わせて変える所だけを書く。
##  ・向き直りは遅い。大きくずれた時は、その場で足踏みせず、歩きながら回る
##  ・踏みつけは、足の裏の四角で当たる。白い衝撃波は、その当たる所の端で止まる
##  ・狙いを足す時は、砲が胴や脚に食い込まない範囲だけ(bulwark_kinds.gd の tilt)
const BulwarkActor = preload("res://bulwark_gate/bulwark_actor.gd")
const BulwarkFire = preload("res://bulwark_gate/bulwark_fire.gd")
const Ground = preload("res://scripts/bittaran_ground_fx.gd")
## 足の裏の半分と、足首から見た中心
const SOLE := Vector2(0.98, 1.54)
const SOLE_AT := Vector3(0.0, 0.0, 0.53)
## 歩きながら曲がる速さと、歩いて回り始める角度・やめる角度
const ARC := 0.85
const ARC_FROM := 0.85
const ARC_TO := 0.30
const TILT_RATE := Vector2(0.35, 0.42)

## 床が揺れるほどの一撃があった所
signal shook(point: Vector3)

var _rig: BulwarkActor
var _ground := Ground.new()
var _pressed := false
var _arcing := false


func setup(world: Node3D, target: Node3D, actor: Actor, kind: Dictionary) -> void:
    _root = target
    _actor = actor
    _rig = actor as BulwarkActor
    _kind = kind
    _slash.name = "BulwarkSlash"
    world.add_child(_slash)
    _impact.name = "BulwarkImpact"
    Shots.under(_impact, actor.model)
    _fire = BulwarkFire.new()
    _fire.setup(_impact, kind.arms)
    Shots.under(_fire, actor.model)
    _ground.name = "BulwarkGround"
    _ground.sole = SOLE
    _ground.reach = SOLE + Vector2.ONE * SERA_RADIUS
    world.add_child(_ground)
    _rng.randomize()


func _begin(key: String) -> void:
    super._begin(key)
    _pressed = false
    (_fire as BulwarkFire).salvo = 0


func _idle(pause: float) -> void:
    super._idle(pause)
    _arcing = false


# --- 動く ----------------------------------------------------------------

func _prowl(dt: float, player_pos: Vector3, chase: bool) -> void:
    var far := _range_to(player_pos)
    var gap := _gap_to(player_pos)
    var near := float(_kind.near)
    _shy = maxf(0.0, _shy - dt)
    _arcing = absf(gap) > (ARC_TO if _arcing else ARC_FROM)
    if _arcing and chase:
        # 回り込まれている間は、どの向きへも撃てるミサイルを早めに出す
        _seek += dt * 0.6
    _chasing = _arcing or chase and far > (near if _chasing else near + 0.7) and absf(gap) < (1.0 if _chasing else 0.6)
    var retreat := not _chasing and _shy > 0.0 and far < float(_kind.close) and absf(gap) < 0.6
    _turning = not _chasing and not retreat and absf(gap) > (TURN_TO if _turning else 0.12)
    var run := 1.0 if _chasing else -1.0 if retreat else 0.0
    var turn := signf(gap) if _turning else 0.0
    # 歩きと後退と足踏みは、一度止まってから移る
    if run * _run < 0.0 or _run != 0.0 and turn != 0.0 or _turn != 0.0 and run != 0.0 or turn * _turn < 0.0:
        turn = 0.0
        if _turn != 0.0 or run * _run < 0.0:
            run = 0.0
    if _run == 0.0 and _turn == 0.0:
        _gait = 0.0
    var ease := dt / EASE
    _run = move_toward(_run, run, ease)
    _turn = move_toward(_turn, turn, ease)
    if _run != 0.0:
        var walk := "Walk" if _run > 0.0 else "Back"
        var length := _actor.clip_length(walk) / (maxf(1.2 if _arcing else 1.0, lerpf(1.0, HURRY, smoothstep(8.0, 16.0, far))) if _run > 0.0 else 1.1)
        _gait = fposmod(_gait + dt / length, 1.0)
        for row: Array in _kind.stance[walk]:
            if _gait >= float(row[1]) and _gait <= float(row[2]):
                _swivel(_actor.point(row[0]), clampf(gap, -ARC * dt, ARC * dt) * absf(_run))
        _move(_forward() * _actor.travel(walk, 99.0).z * absf(_run) * dt / length)
    elif _turn != 0.0:
        var side := "TurnL" if _turn > 0.0 else "TurnR"
        var turns := dt * clampf(absf(gap) * 3.4, TURN_PACE.x, TURN_PACE.y) / _actor.clip_length(side)
        _gait = fposmod(_gait + turns, 1.0)
        _root.rotation.y += _actor.travel(side, 99.0).y * absf(_turn) * turns
    _breath = fposmod(_breath + dt / _actor.clip_length("Idle"), 1.0)
    dirty = true


# --- 狙い ----------------------------------------------------------------

func _advance_attack(dt: float, player_pos: Vector3) -> void:
    super._advance_attack(dt, player_pos)
    # 砲撃は、撃ち始めた後も着弾を相手の方へゆっくり寄せる。走る相手には追いつかない速さ
    if phase == "attack" and _m.has("creep") and not _tracking(clip_time):
        _goal = _goal.move_toward(player_pos, float(_m.creep) * dt)


func _aim_guns(dt: float, t: float) -> void:
    var goal := Vector2.ZERO
    if _m.has("tilt") and t < float(_m.tilt.until):
        goal = _rig.tilt
        if t > 0.2:
            var most: Vector2 = _m.tilt.most
            var guns: Array = _m.stream.guns if _m.has("stream") else _m.shots[0].from
            var off := Vector2.ZERO
            for gun: Array in guns:
                var at := _actor.whole(gun[0])
                var from := at * (gun[1] as Vector3)
                var way := (at.basis * (gun[2] as Vector3)).normalized()
                var to := _goal + Vector3.UP * CHEST - from
                off += Vector2(angle_difference(atan2(way.x, way.z), atan2(to.x, to.z)), atan2(-to.y, maxf(2.0, _floor(to).length())) - asin(clampf(-way.y, -1.0, 1.0)))
            goal = (_rig.tilt + off / guns.size()).clamp(Vector2(-most.x, 0.0), most)
            _rig.share = _m.tilt.share
    _lean(goal, dt)


func _lean(goal: Vector2, dt: float) -> void:
    _rig.tilt = Vector2(move_toward(_rig.tilt.x, goal.x, TILT_RATE.x * dt), move_toward(_rig.tilt.y, goal.y, TILT_RATE.y * dt))


# --- 踏みつけ ---------------------------------------------------------------

## 上げた足が相手の上へ落ちるように、着いている足を軸に向きを直す。[軸の足, 始め, 終わり, 回してよい角度, 落ちる所(軸の足から見た x, z)]
func _pivot(i: int, row: Array, dt: float) -> void:
    var most := float(row[3])
    var hub := _actor.point(row[0])
    var spot: Vector2 = row[4]
    var away := _floor(_goal - hub)
    var gap := angle_difference(_root.rotation.y + atan2(spot.x, spot.y), atan2(away.x, away.z))
    var want := clampf(gap, -most - _swung[i], most - _swung[i])
    var limit := most / (float(row[2]) - float(row[1])) * dt * 1.6
    var step := clampf(want * (1.0 - exp(-dt * 14.0)), -limit, limit)
    _swivel(hub, step)
    _swung[i] += step


## 足の裏の中心と向き(床の上)。
func _sole(foot: String) -> Transform3D:
    var at := _actor.whole(foot)
    var turn := Basis(Vector3.UP, atan2(at.basis.z.x, at.basis.z.z))
    return Transform3D(turn, _floor(at.origin) + turn * SOLE_AT)


func contact(player_pos: Vector3, dt: float, evading: bool) -> Array[Dictionary]:
    var found := super.contact(player_pos, dt, evading)
    if phase == "attack" and not _pressed and _m.has("press") and _during(_m.press, "span", clip_time):
        var sole := _sole(_m.press.foot)
        var p := sole.affine_inverse() * _floor(player_pos)
        if (Vector2(p.x, p.z).abs() - SOLE).max(Vector2.ZERO).length() <= SERA_RADIUS:
            _pressed = true
            var push := _floor(player_pos - sole.origin)
            found.append({"damage": _m.press.damage, "direction": push.normalized() if push.length() > 0.1 else _forward()})
    return found


# --- 時計 ------------------------------------------------------------------

func advance(dt: float, player_pos: Vector3, stunned: bool) -> void:
    if phase == "stopped" or dt <= 0.0:
        return
    var gait := _gait_clip()
    var before := gait if not gait.is_empty() else clip
    var from := _gait * _actor.clip_length(gait) if not gait.is_empty() else clip_time
    super.advance(dt, player_pos, stunned)
    if phase != "attack" and _rig.tilt != Vector2.ZERO:
        _lean(Vector2.ZERO, dt)
        dirty = true
    var until := clip_time if clip == before and clip_time >= from else INF
    if not gait.is_empty():
        until = _gait * _actor.clip_length(gait)
        if until < from:
            from = -0.001
    for mark: Array in _kind.treads.get(before, []):
        if from < float(mark[0]) and until >= float(mark[0]) and float(mark[0]) <= _actor.clip_length(before):
            _tread(mark)


## 足や体が床に着いた。[秒, 部品, 種類]。白い衝撃波は、当たりのある踏みつけ(stomp)だけに出す。
func _tread(mark: Array) -> void:
    var fire := _fire as BulwarkFire
    match mark[2]:
        "stomp":
            var sole := _sole(mark[1])
            _ground.emit_stomp(sole)
            fire.thud(true)
            shook.emit(sole.origin)
        "fall":
            # 倒れた機体の範囲。土煙の形は床の軸に揃うので、向きに合わせて囲み直す
            var turn := _root.rotation.y
            var half: Vector2 = mark[4]
            var wide := Vector2(absf(cos(turn)) * half.x + absf(sin(turn)) * half.y, absf(sin(turn)) * half.x + absf(cos(turn)) * half.y)
            var spot := _floor(_root.global_position) + (mark[3] as Vector3).rotated(Vector3.UP, turn)
            _ground.emit_body_fall(spot, wide, 1.0)
            fire.thud(true)
            shook.emit(spot)
        _:
            var sole := _sole(mark[1])
            _ground.emit_footstep(sole.origin, Vector2(SOLE.x, SOLE.x * 1.25), 1.15)
            fire.thud(false)
