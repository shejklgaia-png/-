extends "res://scripts/sera_customize_page.gd"
## 自分の機体。3Dの今の姿と、8つの枠（7部位とコンボ）。枠を押すと、そこを選ぶ場所へ移る。
## 「性能」を押すと、今の装備の性能を姿の下に出す。
const Info = preload("res://scripts/sera_combo_info.gd")
const StatRows = preload("res://scripts/sera_nexus_stat_rows.gd")
const ORDER: Array[String] = ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l", "combo"]
const SLOT_HEIGHT := 126.0
const SETTINGS := "user://sera_settings.cfg"

var _slots: Array[Tiles.Slot] = []
var _stats: Tiles.StatTable
var _button: Tiles.Command


func build() -> void:
    for part in ORDER:
        var slot := Tiles.Slot.new()
        slot.title = "コンボ" if part == "combo" else Parts.slot_label(part)
        slot.action = _open.bind(part)
        add_child(slot)
        _slots.append(slot)
    _stats = Tiles.StatTable.new()
    add_child(_stats)
    _button = command("stats", "性能", _toggle)
    var settings := ConfigFile.new()
    _stats.visible = settings.load(SETTINGS) == OK and bool(settings.get_value("customize", "stats", false))


func _desk() -> float:
    return room.end.y - SLOT_HEIGHT * 2.0 - 6.0


func stage() -> Rect2:
    var foot := _desk() - GAP
    if _stats.visible:
        foot -= _stats.size.y
    return Rect2(0.0, 0.0, size.x, foot)


func focus() -> String:
    return sheet.HELD


func lay() -> void:
    tile(_slots, Rect2(room.position.x, _desk(), room.size.x, 0.0), 4, SLOT_HEIGHT)
    _fit_stats()


func _fit_stats() -> void:
    _stats.rows = StatRows.from_selection(sheet.gear())
    var high := _stats.natural_height()
    fit(_stats, Rect2(0.0, _desk() - GAP - high, size.x, high))
    _stats.queue_redraw()
    # 親指の届く、姿の下の角に置く。
    var left: float = SIDE if sheet.host.system_left_handed else size.x - SIDE - 104.0
    fit(_button, Rect2(left, stage().end.y - 86.0, 104.0, 76.0))
    queue_redraw()


func sync() -> void:
    for i in range(ORDER.size()):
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
    _fit_stats()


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
        sheet.pages["weapons"].hand = part
        sheet.go("weapons")
    else:
        sheet.pages["machines"].show_part(part)
        sheet.go("machines")


func tap_stage(point: Vector2) -> void:
    var part: String = sheet.part_at(point)
    if not part.is_empty():
        _open(part)


func _toggle() -> void:
    _stats.visible = not _stats.visible
    _fit_stats()
    sheet.look()
    var settings := ConfigFile.new()
    settings.load(SETTINGS)
    settings.set_value("customize", "stats", _stats.visible)
    if settings.save(SETTINGS) != OK:
        push_warning("Unable to save the customize stats preference")


func _draw() -> void:
    draw_floor(stage().end.y)
    title("自分の機体", "", "押した部位を選び直せます", true)
