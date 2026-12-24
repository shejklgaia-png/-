extends RefCounted
## A03's authored shaft/link angles for three NORMAL attacks only.
## Original physical joints, socket, 80/64 elbow split and weapon AP are untouched.
const Tracks = preload("res://assets/sera_normal_f1_keys.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")
const STRIDE := 7
const JOINTS := 6
var previous: PackedFloat32Array
var last_pose: PackedFloat32Array
var take := ""
var releasing := false
var decode_cache: Dictionary = {}

func draw(eligible: bool, clip: String, torso: String, weapon: String, at: float,
        crossfade: float, legacy: PackedFloat32Array) -> PackedFloat32Array:
    weapon = ModularArmor.sword_motion_set(weapon)
    var key := ("r24_" if torso == "C" else "") + weapon.to_lower()
    if torso == "NEON" and Tracks.PROFILES.has("neon_" + weapon.to_lower()):
        key = "neon_" + weapon.to_lower()
    var rows := PackedFloat32Array()
    if eligible and weapon in ["A", "AMB"]:
        var profile: Dictionary = Tracks.PROFILES.get(key, {})
        if profile.has(clip):
            var cache_id := key + ":" + clip
            if not decode_cache.has(cache_id):
                decode_cache[cache_id] = Marshalls.base64_to_raw(str(profile[clip])).to_float32_array()
            rows = decode_cache[cache_id]
    var next_take := key + clip if not rows.is_empty() else ""
    if next_take != take:
        previous = last_pose if last_pose.size() == JOINTS else legacy
        releasing = next_take.is_empty()
        take = next_take
    if next_take.is_empty() and not releasing:
        last_pose = legacy
        return legacy
    var target := legacy if rows.is_empty() else _sample(rows, at)
    if crossfade >= 1.0 or previous.size() != JOINTS:
        releasing = false
        last_pose = target
        return target
    # Reuse the existing transition window. Keep the actual mechanical hinge
    # angles (not a re-decomposition of the stock upper arm during blending).
    var blend := PackedFloat32Array()
    blend.resize(JOINTS)
    for j in JOINTS:
        blend[j] = lerpf(previous[j], target[j], crossfade)
    last_pose = blend
    return blend

func reset() -> void:
    previous = PackedFloat32Array()
    last_pose = PackedFloat32Array()
    take = ""
    releasing = false

func _sample(rows: PackedFloat32Array, at: float) -> PackedFloat32Array:
    var lo := 0
    var hi := int(rows.size() / STRIDE) - 1
    while (hi - lo) > 1:
        var mid := (hi + lo) >> 1
        if at < rows[mid*STRIDE]:
            hi = mid
        else:
            lo = mid
    var a := lo*STRIDE
    var b := hi*STRIDE
    var blend := clampf((at-rows[a]) / maxf(rows[b]-rows[a], 0.00001), 0.0, 1.0)
    var out := PackedFloat32Array()
    out.resize(JOINTS)
    for j in JOINTS:
        out[j] = lerpf(rows[a+1+j], rows[b+1+j], blend)
    return out
