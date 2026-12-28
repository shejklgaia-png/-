extends RefCounted
## NEXUSの展示リグだけを一時的に着せ替える。装備・倉庫のUID・塗装は保存しない。
const Parts = preload("res://scripts/sera_customize_parts.gd")
const Paint = preload("res://scripts/sera_equipment_paint.gd")

var _before: Dictionary = {}
var active: bool:
    get:
        return not _before.is_empty()


## 試着と確定で共用。入力の装備や、長刃腕に替える前の武器は書き換えない。
static func target_for(before: Dictionary, items: Dictionary, rested_hand: Dictionary) -> Dictionary:
    var target := before.duplicate(true)
    var rested := rested_hand.duplicate()
    for slot: String in items:
        target[slot] = {"set": items[slot]["set"], "uid": items[slot]["uid"]}

    if items.has("arms") and not items.has("weapon_r"):
        var was := Parts.HandRules.LONG_BLADE_ARMS.values().has(before["weapon_r"]["set"])
        var blade := Parts.HandRules.arm_blade_choice({"arms": target["arms"]["set"]})
        if not blade.is_empty():
            if not was:
                rested = before["weapon_r"].duplicate()
            target["weapon_r"] = {"set": blade, "uid": ""}
        elif was:
            target["weapon_r"] = rested.duplicate() if not rested.is_empty() else {
                "set": Parts.PrototypeCatalog.default_rig_set("weapon_r"), "uid": ""}

    # 一式の交換では、変更後の頭・胴に付かないブースターは以前の控えを残す。
    if items.has("booster") and Parts.HandRules.booster_mount_blocked({
            "head": target["head"]["set"], "torso": target["torso"]["set"]}):
        target["booster"] = before["booster"].duplicate()
    return {"target": target, "rested": rested}


## 長刃を外す時だけ腕より先に右手を持ち替える。通常は頭・胴 → 背、腕 → 右手 → 左手。
static func slot_order(right: String, target: Dictionary) -> Array[String]:
    var order := Parts.SLOTS.duplicate()
    var blades := Parts.HandRules.LONG_BLADE_ARMS.values()
    if blades.has(right) and not blades.has(target["weapon_r"]["set"]):
        order.erase("weapon_r")
        order.push_front("weapon_r")
    return order


func preview(sheet: Control, items: Dictionary) -> bool:
    if items.is_empty() or (active and not restore(sheet)):
        return false
    var rig: Node3D = sheet.host.sera_display_rig
    if not is_instance_valid(rig) or rig.get("equipment_handler") == null:
        return false
    # 形状だけを退避する。控えの武器や背部を、使用中の代替型式で上書きしない。
    for slot in Parts.SLOTS:
        _before[slot] = {"set": str(rig.call("get_equipment_saved_selection", slot)), "uid": ""}
    var plan := target_for(_before, items, sheet._rested_hand)
    if not _switch(sheet, plan["target"], false):
        restore(sheet)
        return false
    return true


func restore(sheet: Control) -> bool:
    if not active:
        return true
    if not _switch(sheet, _before, true):
        return false # 復元できるまで元の姿を保持し、別の試着で上書きしない。
    _before.clear()
    return true


func _switch(sheet: Control, target: Dictionary, restoring: bool) -> bool:
    var host: Node = sheet.host
    var rig: Node3D = host.sera_display_rig
    if not is_instance_valid(rig):
        return false
    var handler: RefCounted = rig.get("equipment_handler")
    if handler == null:
        return false
    host._clear_customization_part_glow()
    host._weapon_rack.release()
    var worn := Paint.worn_sets(rig)
    var ok := true
    for slot in slot_order(str(handler.call("saved_for", "weapon_r")), target):
        var wanted: String = target[slot]["set"]
        if str(handler.call("saved_for", slot)) == wanted:
            continue
        # 復元の時は、使用不可になった手・背中の控えも元の型式へ戻す。
        if not restoring and not (handler.call("two_handed_blocker", slot) as Dictionary).is_empty():
            return false
        # 第3引数が false なら作業中の装備データにも書き込まない。
        if not handler.call("select_part", slot, wanted, false) or str(handler.call("saved_for", slot)) != wanted:
            if not restoring:
                return false
            ok = false
    var now := Paint.worn_sets(rig)
    for slot in Parts.SLOTS:
        if worn[slot] != now[slot]:
            Paint.apply_to_rig(rig, slot)
    host._refresh_customization_exhibit()
    host._update_projected_silhouettes()
    host.outline.queue_redraw()
    return ok
