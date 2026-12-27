extends RefCounted
## Display-only policy, sampled in original 24fps source time.
## 槍とレイピアの3段目で、顔の向きを動きの原本に任せる時間。
const SPIN_ENTRY: float = 1.0 / 24.0
const SPIN_END: float = 11.0 / 24.0
const SPIN_RECOVERED: float = 13.0 / 24.0

## 片手剣は3段とも体ごとは回らないので、顔はずっと標的を見る。poke は槍とレイピア。
static func weight(clip: String, at: float, poke := false) -> float:
    if clip in ["melee1", "Melee2"] or (clip == "Melee3" and not poke):
        return 1.0
    if clip != "Melee3":
        return 0.0
    if at < SPIN_ENTRY:
        return 1.0 - smoothstep(0.0, SPIN_ENTRY, at)
    if at <= SPIN_END:
        return 0.0
    return smoothstep(SPIN_END, SPIN_RECOVERED, at)

static func chase_yaw(current: float, desired: float, delta: float) -> float:
    var dt := clampf(delta, 0.0, 0.10)
    var err := wrapf(desired - current, -PI, PI)
    var max_change := deg_to_rad(680.0) * dt
    return wrapf(current + clampf(err * (1.0 - exp(-24.0 * dt)), -max_change, max_change), -PI, PI)

static func world_look(authored: Vector3, yaw: float, aim: Vector3) -> Basis:
    var flat := Vector2(aim.x, aim.z).length()
    var pitch := clampf(atan2(aim.y, flat), -deg_to_rad(6.0), deg_to_rad(6.0))
    var roll := clampf(authored.z * 0.20, -deg_to_rad(4.0), deg_to_rad(4.0))
    return Basis.from_euler(Vector3(pitch, yaw, roll), EULER_ORDER_YXZ)
