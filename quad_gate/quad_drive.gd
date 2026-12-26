extends RefCounted
## クアッドの足まわり。球の車輪なので、向きを変えずにどちらへも滑り出せる。
## 重い機体なので、動き出しは遅く、止まるにも距離が要る。
const ARENA_CENTER := Vector2(0.0, -6.0)
const ARENA_RADIUS := 24.0
const NEAR_ENTER := 5.8
const NEAR_EXIT := 6.7
const FAR_ENTER := 12.8
const FAR_EXIT := 10.8
const RUN_ACCEL := 3.4
const STOP_ACCEL := 6.0
const APPROACH_SPEED := 4.2
## 走っている間、大きな車体はこれ以上相手へ寄らない
const KEEP := 4.9
enum RangeBand {NEAR, MIDDLE, FAR}
var band := RangeBand.MIDDLE
var motion := Vector2.ZERO
var flank := 1.0


func space(away: Vector2) -> void:
    var distance := away.length()
    if distance < NEAR_ENTER:
        band = RangeBand.NEAR
    elif distance > FAR_ENTER:
        band = RangeBand.FAR
    elif (band == RangeBand.NEAR and distance >= NEAR_EXIT) or (band == RangeBand.FAR and distance <= FAR_EXIT):
        band = RangeBand.MIDDLE


## 間合いを保ちながら、相手のまわりを大きく回り込む。
func maneuver(at: Vector2, fighter: Vector2, delta: float) -> Vector2:
    var away := at - fighter
    space(away)
    if away.length_squared() < 0.00001:
        away = Vector2.UP
    var out := away.normalized()
    var around := Vector2(-out.y, out.x) * flank
    var want := around * 2.65 + out * clampf((7.8 - away.length()) * 0.77, -2.7, 2.0)
    if band == RangeBand.NEAR:
        want = around * 2.0 + out * 1.65
    elif band == RangeBand.FAR:
        want = -out * APPROACH_SPEED + around * 0.95
    return move(at, fighter, want, RUN_ACCEL, delta)


## その向きへ、広場の端まであと何メートルあるか。
func room(at: Vector2, direction: Vector2) -> float:
    if direction.is_zero_approx():
        return 0.0
    var p := at - ARENA_CENTER
    var q := direction.normalized()
    var along := p.dot(q)
    return maxf(0.0, -along + sqrt(maxf(0.0, along * along + ARENA_RADIUS * ARENA_RADIUS - p.length_squared())))


func settle(at: Vector2, fighter: Vector2, delta: float) -> Vector2:
    return move(at, fighter, Vector2.ZERO, STOP_ACCEL, delta)


func move(at: Vector2, fighter: Vector2, want: Vector2, accel: float, delta: float, keep: float = KEEP) -> Vector2:
    var from_center := at - ARENA_CENTER
    var normal := from_center.normalized()
    if from_center.length() > ARENA_RADIUS - 2.0 and want.dot(normal) > 0.0:
        want -= normal * want.dot(normal)
    motion = motion.move_toward(want, accel * delta)
    var next := step(at, fighter, motion * delta, keep)
    if delta > 0.0:
        motion = (next - at) / delta
    return next


## 広場から出ず、相手へ keep メートルより近づかないように、way だけ進む。
func step(at: Vector2, fighter: Vector2, way: Vector2, keep: float) -> Vector2:
    var gap := fighter - at
    if gap.length_squared() < keep * keep and gap.dot(way) > 0.0:
        var inward := gap.normalized()
        way -= inward * inward.dot(way)
    return ARENA_CENTER + (at + way - ARENA_CENTER).limit_length(ARENA_RADIUS)
