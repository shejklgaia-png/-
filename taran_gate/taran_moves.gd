extends "res://walker_gate/walker_moves.gd"
## ビットタランのバージョン違いの進行。walker_moves に、砲や首だけの狙い(track)、照射(beam)、噴射炎(jets)を足す。
## 照射が当たるのは、見えている光の筋に触れた時だけ。撃っている間の砲の回りは遅く、横へ走れば外せる。
const Beam = preload("res://taran_gate/taran_beam.gd")
const Jets = preload("res://taran_gate/taran_jets.gd")
## 使わない間、砲や首を動作の向きへ戻す速さ
const HOME_RATE := 1.1
const IDLE_LIFT := 0.5
## 照射と掃射で、撃つ何秒前に狙いを止めるか
const LOCK := 0.45
const LOCK_STREAM := 0.55
## 撃っている間、相手のいる所で筋が動く速さの上限(m/秒)。走る速さより遅い
const SWEEP := 2.4
var _beam: Beam
## 噴射筒1基ごとの炎。前-X、前+X、後-X、後+X の順
var _lift: Array[Jets] = []
var _tail: Jets
var _beam_next := 0.0
var _beam_hits := 0
## 胴の向きを変えずに跳ぶ技(glide)の、進む向き(動作に書かれた向きからのずれ)
var _slant := 0.0
## 近い時の動作(clip)へ、遠い時の動作(stretch.clip)を混ぜる割合。爪が相手のいる距離を通る
var _far := 0.0
const FAR_RATE := 3.5


func setup(world: Node3D, target: Node3D, actor: Actor, kind: Dictionary) -> void:
    super.setup(world, target, actor, kind)
    for key: String in kind.moves:
        var m: Dictionary = kind.moves[key]
        if m.has("beam"):
            _beam = Beam.new(m.beam.radius, m.beam.tint)
            Shots.under(_beam, actor.model)
            break
    if kind.has("jets"):
        # 技ごとに違う筒を強く吹かすので、1基ずつ分ける
        for port: Array in kind.jets.lift:
            _lift.append(Jets.new([port]))
        _tail = Jets.new(kind.jets.tail)
        for jet: Jets in _lift + [_tail]:
            Shots.under(jet, actor.model)


func stop() -> void:
    super.stop()
    if _beam != null:
        _beam.stop()


func _begin(key: String) -> void:
    super._begin(key)
    _beam_next = 0.0
    _beam_hits = 0
    _far = 0.0
    # 爪の筋は細いので、尾や脚の帯より濃く長く残す
    var claws := _m.has("stretch")
    _slash.keep = 8 if claws else 4
    _slash.strong = 0.85 if claws else 0.30


## 届く距離の違う2つの動作は、時間割と床に着く足の場所が同じなので、混ぜても足は滑らない。
func pose() -> void:
    if phase != "attack" or not _m.has("stretch") or _far <= 0.0:
        super.pose()
        return
    dirty = false
    _actor.apply_pose([[clip, clip_time, 1.0 - _far], [_m.stretch.clip, clip_time, _far]], link)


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
    if _m.has("aims"):
        return not _window(t).is_empty()
    return super._tracking(t)


## 照射と掃射は、相手の行き先を読まない。
func _due_at(t: float) -> float:
    if _m.has("aims"):
        return float(_window(t).back())
    return t if _m.has("beam") or _m.has("stream") else super._due_at(t)


## 続けて打つ技の、今の1打の狙い [読み始め, 読み終わり, 当たる時刻]。打っている間は空
func _window(t: float) -> Array:
    for one: Array in _m.aims:
        if t >= float(one[0]) and t < float(one[1]):
            return one
    return []


# --- 狙い ----------------------------------------------------------------

## 砲や首を、それぞれの砲口の向きが狙いへ合うように回す。
func _aim_guns(_dt: float, t: float) -> void:
    _lean(_dt, t)
    if _m.has("stretch") and _tracking(t):
        var reach: Vector2 = _m.stretch.reach
        _far = move_toward(_far, clampf(inverse_lerp(reach.x, reach.y, _range_to(_goal)), 0.0, 1.0), FAR_RATE * _dt)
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
        if t < float(track.get("settle", 0.0)):
            # 砲がまだ撃つ側へ回っている途中。回り終えた時の向きと比べる
            way = Vector3(0.0, way.y, sqrt(maxf(0.0, 1.0 - way.y * way.y))).rotated(Vector3.UP, _root.rotation.y + float(_m.get("face", 0.0)) + (_actor.turns.get(turn, Vector2.ZERO) as Vector2).x)
        var to := _goal + Vector3.UP * CHEST - from
        # 遠い相手ほど筋の先は速く動く。先の速さにも上限を付け、走れば必ず抜けられるようにする
        var pace := minf(rate, SWEEP / maxf(2.0, _floor(to).length())) if firing else rate
        var now: Vector2 = _actor.turns.get(turn, Vector2.ZERO)
        var want := now + Vector2(angle_difference(atan2(way.x, way.z), atan2(to.x, to.z)),
            atan2(-to.y, maxf(2.0, _floor(to).length())) - asin(clampf(-way.y, -1.0, 1.0)))
        want = want.clamp(-(track.most as Vector2), track.most)
        _actor.turns[turn] = Vector2(move_toward(now.x, want.x, pace * _dt), move_toward(now.y, want.y, pace * _dt))


## 胴の向きを変えずに狙う。尾や首や脚を付け根(joint)から回し、当たる向き(face)を相手へ合わせる。pivot は当たる瞬間の付け根の位置。
## 相手を追うのをやめる時刻(aim)を過ぎたら、もう動かさない。
func _lean(dt: float, t: float) -> void:
    for lean: Dictionary in _m.get("lean", []):
        if t < float(lean.span.x) or t > float(lean.get("aim", _m.aim)) + 0.05:
            continue
        var pivot: Vector2 = lean.pivot
        var away := _floor(_goal - _root.global_position) - Vector3(pivot.x, 0.0, pivot.y).rotated(Vector3.UP, _root.rotation.y)
        var most := float(lean.most)
        var want := clampf(angle_difference(_root.rotation.y + float(lean.face), atan2(away.x, away.z)), -most, most)
        var now: Vector2 = _actor.turns.get(lean.joint, Vector2.ZERO)
        _actor.turns[lean.joint] = Vector2(move_toward(now.x, want, float(lean.rate) * dt), now.y)


## 胴の向きを変えずに跳ぶ。踏み切る瞬間に進む向きと距離を決め、足が床を離れている間だけ道筋を回し、伸び縮みさせる。
## strike は、跳び終わりに当たる部品の、機体から見た床の位置。free の技は、どの向きへも跳ぶ。
func _advance_leap(t0: float, t: float) -> void:
    if not _m.has("glide"):
        super._advance_leap(t0, t)
        return
    var hop: Vector2 = _m.air[0]
    if _hop < 0 and t >= hop.x:
        _hop = 0
        var strike: Vector2 = _m.glide.strike
        var to := _floor(_goal - _root.global_position).rotated(Vector3.UP, -_root.rotation.y) - Vector3(strike.x, 0.0, strike.y)
        var path := _path()
        var bend := float(_m.bend)
        _slant = clampf(angle_difference(atan2(path.x, path.z), atan2(to.x, to.z)), -bend, bend) if to.length() > 0.3 else 0.0
        var along := to.dot(_floor(path).normalized().rotated(Vector3.UP, _slant))
        _extra = clampf(along, _m.glide.reach.x, _m.glide.reach.y) - _floor(path).length()
    if _hop < 0 or t0 >= hop.y:
        _follow(t0, t)
        return
    var a := _actor.travel(clip, t0)
    var b := _actor.travel(clip, t)
    var full := _path().normalized()
    var step := _floor(b - a) + full * _extra * (smoothstep(hop.x, hop.y, t) - smoothstep(hop.x, hop.y, t0))
    _move(step.rotated(Vector3.UP, _root.rotation.y - a.y + _slant))
    _root.rotation.y += b.y - a.y


## 動作に書かれた、跳ぶ道筋。その場で跳ぶ動作は前向きとして扱う。
func _path() -> Vector3:
    var path := _floor(_actor.travel(clip, 99.0))
    return path if path.length() > 0.1 else Vector3(0.0, 0.0, 0.01)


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
    if phase == "attack":
        for lean: Dictionary in _m.get("lean", []):
            if clip_time >= float(lean.span.x) and clip_time <= float(lean.span.y):
                held = held + [lean.joint]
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
    if not _lift.is_empty():
        var power := _jet_power()
        for i in _lift.size():
            _lift[i].advance(_actor, power[i], dt)
        _tail.advance(_actor, power.back(), dt)
    if _beam != null and phase != "attack":
        _beam.fade(dt)


## 筒ごとの炎の強さと、最後に尾の炎の強さ。
func _jet_power() -> Array[float]:
    var all := IDLE_LIFT + 0.25 * absf(_run)
    var tail := 0.55 * maxf(0.0, _run)
    var strong: Array = []
    match phase:
        "fall":
            all = _curve(_kind.fall_jets, clip_time)
            tail = 0.0
        "wake":
            all = _curve(_kind.wake_jets, clip_time)
            tail = 0.0
        "attack":
            var rows: Dictionary = _m.get("jets", {})
            all = _curve(rows.lift, clip_time) if rows.has("lift") else IDLE_LIFT
            tail = _curve(rows.tail, clip_time) if rows.has("tail") else 0.0
            strong = rows.get("strong", [])
    var power: Array[float] = []
    for i in _lift.size():
        power.append(_curve(_m.jets.blow, clip_time) if i in strong else all)
    power.append(tail)
    return power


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
