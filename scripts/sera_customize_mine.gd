extends "res://scripts/sera_customize_page.gd"
## 自分の機体。ふだんは3Dの今の姿だけを大きく映す。部位を押すと、そこを選ぶ場所へ移る。
## 「くわしく」を押した時だけ、装備の名前と性能を出す。
const Info = preload("res://scripts/sera_combo_info.gd")
const StatRows = preload("res://scripts/sera_nexus_stat_rows.gd")
const ORDER: Array[String] = ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l", "combo"]
const SLOT_HEIGHT := 126.0

var more := false # 名前と性能を出している

var _slots: Array[Tiles.Slot] = []
var _stats: Tiles.StatTable
var _button: Tiles.Command
var _told := false


func build() -> void:
    for part in ORDER:
        var slot := Tiles.Slot.new()
        slot.title = "コンボ" if part == "combo" else Parts.slot_label(part)
        slot.action = _open.bind(part)
        add_child(slot)
        _slots.append(slot)
    _stats = Tiles.StatTable.new()
    add_child(_stats)
    _button = command("", "くわしく", _toggle)


func enter() -> void:
    if not _told:
        _told = true
        sheet.say("変えたい所を押してください")


func leave() -> void:
    more = false


func listing() -> bool:
    return not more


func _desk() -> float:
    return room.end.y - SLOT_HEIGHT * 2.0 - 6.0


func stage() -> Rect2:
    return Rect2(0.0, 0.0, size.x, _desk() - GAP - _stats.size.y if more else size.y)


## 「元に戻す」が重なっても、足元まで見える所に収める。
func frame() -> Rect2:
    var area := stage()
    return area if more else area.grow_side(SIDE_BOTTOM, -FOOT)


func focus() -> String:
    return sheet.HELD


func lay() -> void:
    for slot in _slots:
        slot.visible = more
    _stats.visible = more
    tile(_slots, Rect2(room.position.x, _desk(), room.size.x, 0.0), 4, SLOT_HEIGHT)
    _stats.rows = StatRows.from_selection(sheet.gear())
    _stats.changes = sheet.changes()
    var high := _stats.natural_height()
    fit(_stats, Rect2(0.0, _desk() - GAP - high, size.x, high))
    _stats.queue_redraw()
    # 親指の届く、姿の下の角に置く。
    var left: float = SIDE if sheet.host.system_left_handed else size.x - SIDE - 124.0
    _button.title = "とじる" if more else "くわしく"
    fit(_button, Rect2(left, frame().end.y - 64.0, 124.0, 56.0))


func sync() -> void:
    lay()
    for i in range(ORDER.size() if more else 0):
        var part := ORDER[i]
        var slot := _slots[i]
        if part == "combo":
            slot.icon = "combo"
            slot.words = combo_name()
        elif not sheet.blocker(part).is_empty():
            show_art(slot, "")
            slot.icon = "close"
            slot.words = "使えません"
        else:
            show_icon(slot, sheet.blueprint(part))
            slot.icon = ""
            slot.words = sheet.worn_name(part)
        slot.queue_redraw()
    queue_redraw()


func combo_name() -> String:
    var rules := Parts.HandRules
    var held := str(sheet.gear().get("weapon_r", ""))
    if rules.ARM_COMBOS.has(held) or not rules.built_in_weapon(sheet.gear()).is_empty():
        return "腕の専用"
    var group: String = rules.weapon_class(held)
    return "ノーマル" if group.is_empty() else Info.name_of(group, rules.combo_choice(group))


func _open(part: String) -> void:
    if part == "combo":
        sheet.go("combos")
    elif Parts.HAND_LABELS.has(part):
        sheet.pages["weapons"].show_hand(part)
        sheet.go("weapons")
    else:
        sheet.pages["machines"].show_part(part)
        sheet.go("machines")


func tap_stage(point: Vector2) -> void:
    var part: String = sheet.part_at(point)
    if not part.is_empty():
        _open(part)


func _toggle() -> void:
    more = not more
    sheet.refresh()


func step_back() -> bool:
    if not more:
        return false
    _toggle()
    return true


func _draw() -> void:
    draw_floor()
