extends RefCounted
## One tap per blow. The booster moves the actor, never the animation root.
const Bank = preload("res://scripts/sera_vespa_keys.gd")
const CLIPS = ["VespaStraightL", "VespaStraightR", "VespaHookL", "VespaUppercutR"]
const RUSH := "VespaRush"
const PULL_END_FRAME := 6
const GLIDE_END_FRAME := 12.0
const HIT = [18, 22, 22, 26]
const LINK = [30, 32, 35]
const END = [44, 61, 62, 73]
const DAMAGE = [10, 14, 12, 20]
const BREAK_POWER = [11, 16, 14, 24]
const STAGGER = [8, 12, 10, 20]
const STOP := 1.02
const RELEASE := 2.10
const STRIDE := 158

# Cache the baked buffer, not a Dictionary for every key of every joint.
static func install(bank: Dictionary, bones: Dictionary) -> bool:
    if bank.has(RUSH):
        return true
    var offsets := {}
    for uid in bones:
        var index := Bank.JOINTS.find(String((bones[uid] as Node3D).name))
        if index >= 0:
            offsets[uid] = 6 + index * 8
    for stage in range(CLIPS.size()):
        var data := Marshalls.base64_to_raw(Bank.DATA[stage])
        if data.size() != STRIDE * (END[stage] + 1):
            return false
        bank[CLIPS[stage]] = {"length": END[stage] / 60.0, "looped": false,
            "tracks": {}, "punch_data": data, "offsets": offsets}
    bank[RUSH] = bank[CLIPS[0]].duplicate()
    bank[RUSH]["length"] = float(PULL_END_FRAME) / 60.0
    return true

static func rotation(data: PackedByteArray, at: int) -> Quaternion:
    return Quaternion(data.decode_s16(at), data.decode_s16(at + 2),
        data.decode_s16(at + 4), data.decode_s16(at + 6)).normalized()

static func waist(data: PackedByteArray, at: int) -> Vector3:
    return Vector3(data.decode_s16(at), data.decode_s16(at + 2),
        data.decode_s16(at + 4)) * 0.001
