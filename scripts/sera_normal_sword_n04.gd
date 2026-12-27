extends RefCounted
## Authored NORMAL-only poses from the accepted source; do not change clip timing.
## The base set owns only rotation lanes. Fitted right-arm overlays are independent.
const Data = preload("res://assets/sera_normal_n04_keys.gd")
const ModularArmor = preload("res://scripts/sera_modular_armor.gd")
const CLIPS := ["melee1", "Melee2", "Melee3", "ComboRecovery1", "ComboRecovery3"]
## 位置のキーはメートル。リグ側が UNIT を掛けるので、ここで割っておく。
const UNIT := 0.065
var _profiles: Dictionary = {}

func install(raw_clips: Dictionary, bones: Dictionary) -> void:
    var uid_for := {}
    for uid in bones:
        var bone: Node3D = bones[uid]
        uid_for[str(bone.name)] = uid
    var stock: Dictionary = {}
    for clip: String in CLIPS:
        if raw_clips.has(clip):
            stock[clip] = _make_clip(raw_clips[clip], Data.BASE.get(clip, {}), uid_for)
    _profiles["stock"] = stock
    for profile: String in Data.OVERLAYS:
        var clips := stock.duplicate()
        for clip: String in Data.OVERLAYS[profile]:
            if stock.has(clip):
                clips[clip] = _make_clip(stock[clip], Data.OVERLAYS[profile][clip], uid_for)
        _profiles[profile] = clips

func _make_clip(clip: Dictionary, overlay: Dictionary, uid_for: Dictionary) -> Dictionary:
    var result := clip.duplicate()
    var tracks: Dictionary = (clip["tracks"] as Dictionary).duplicate()
    for lane: String in overlay:
        var joint := lane.get_slice(":", 0)
        if not uid_for.has(joint):
            continue
        var uid: String = uid_for[joint]
        var channels: Dictionary = (tracks.get(uid, {}) as Dictionary).duplicate()
        var keys := Marshalls.base64_to_raw(str(overlay[lane])).to_float32_array()
        var kind := lane.get_slice(":", 1) if ":" in lane else ""
        if not kind.is_empty():
            var values: Array = []
            for i in range(0, keys.size(), 4):
                var value := Vector3(keys[i+1], keys[i+2], keys[i+3])
                values.append({"time": keys[i], "value": value / UNIT if kind == "position" else value})
            channels[kind] = values
            tracks[uid] = channels
            continue
        var rotation: Array = []
        for i in range(0, keys.size(), 5):
            var q := Quaternion(keys[i+1], keys[i+2], keys[i+3], keys[i+4]).normalized()
            rotation.append({"time": keys[i], "quaternion": q})
        channels.rotation = rotation
        tracks[uid] = channels
    result["tracks"] = tracks
    return result

func resolve(clip: String, selected: String, torso: String, arms: String, head: String) -> Dictionary:
    selected = ModularArmor.sword_motion_set(selected)
    if selected not in ["A", "AMB"] or clip not in CLIPS or _profiles.is_empty():
        return {}
    var body := ""
    var weapon := selected.to_lower()
    if torso == "C":
        body = "r24_"
        if arms == "C":
            body = "r24_f1_"
        elif arms == "S04" and _profiles.has("r24_" + arms.to_lower() + "_" + weapon):
            body = "r24_" + arms.to_lower() + "_"
    elif arms != "C":
        if arms == "S04" or torso == "S04":
            body = "s04_"
        elif head in ["ARIA", "D", "E", "VSP"] and clip == "Melee3":
            return (_profiles.get("large_heads", _profiles["stock"]) as Dictionary).get(clip, {})
    var key := body + weapon
    return (_profiles.get(key, _profiles["stock"]) as Dictionary).get(clip, {})
