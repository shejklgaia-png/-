extends "res://scripts/sera_customize_page.gd"
## 最初に装備を一覧する。3Dの部位も、下の8枠も、同じ候補リストを開く。
const Info = preload("res://scripts/sera_combo_info.gd")
const StatRows = preload("res://scripts/sera_nexus_stat_rows.gd")
const ORDER := ["head", "torso", "arms", "legs", "booster", "combo", "weapon_r", "weapon_l"]
var more := false
var _large := false
var _slots: Array[Loadout] = []
var _stats: Tiles.StatTable
var _details: Tiles.Command
var _expand: Tiles.Command
var _front: Tiles.Command
var _stage := Rect2()
var _summary: Array[Dictionary] = []


class Loadout extends Tiles.Tile:
    var title := ""
    var words := ""
    var art: Texture2D
    var glyph := ""

    func _draw() -> void:
        draw_plate()
        var side := minf(88, size.y - 16)
        var box := Rect2(7, (size.y - side) * 0.5, side, side)
        if art != null:
            draw_style_box(surface(Color("#b6c9d6")), box)
            Pen.picture(self, art, box.grow(-2))
        else:
            Pen.glyph(self, glyph, box.get_center(), 40, ink(Tiles.ACCENT))
        var x := box.end.x + 13
        var width := size.x - x - 18
        var font: Font = LaboSkin.equipment_font()
        var lines := Pen.fold(font, words, 21, width)
        var y := (size.y - 28 - 25 * lines.size()) * 0.5
        Pen.put(self, LaboSkin.control_font(), title, 18, Tiles.ACCENT, Rect2(x, y, width, 26), HORIZONTAL_ALIGNMENT_LEFT)
        for line in lines:
            y += 25
            Pen.put(self, font, line, 21, Tiles.CAUTION if muted else Tiles.TEXT,
                Rect2(x, y, width, 26), HORIZONTAL_ALIGNMENT_LEFT)
        draw_polyline(PackedVector2Array([Vector2(size.x - 17, size.y * 0.5 - 7),
            Vector2(size.x - 10, size.y * 0.5), Vector2(size.x - 17, size.y * 0.5 + 7)]), Tiles.SOFT, 2.0, true)


func build() -> void:
    for part: String in ORDER:
        var slot := Loadout.new()
        slot.title = "コンボ" if part == "combo" else Parts.slot_label(part)
        slot.action = _open.bind(part)
        add_child(slot)
        _slots.append(slot)
    _stats = Tiles.StatTable.new()
    add_child(_stats)
    _details = command("", "全性能", _toggle)
    _expand = command("", "拡大", _zoom)
    _front = command("", "正面", _reset_view)


func caption() -> String:
    return "機体プレビュー" if _large else "カスタマイズ"


func hint() -> String:
    if _large:
        return "左右にドラッグで回転　・　部位をタップして変更"
    if more:
        return "矢印はカスタマイズを開いた時点との比較です"
    return ""


func leave() -> void:
    more = false
    _large = false


func stage() -> Rect2:
    return _stage


func focus() -> String:
    return "full" if _large else sheet.HELD


func lay() -> void:
    var height := clampf(room.size.y * 0.106, 106.0, 130.0)
    var y := room.end.y - height * 4 - 3 * GAP
    tile(_slots, Rect2(SIDE, y, room.size.x, 0), 2, height, GAP)
    for slot in _slots:
        slot.visible = not _large and not more
    _stats.visible = more and not _large
    var gear: Dictionary = sheet.gear()
    _stats.rows = StatRows.from_selection(gear, SeraSave.equipped_affixes(gear))
    _stats.changes = sheet.changes()
    _summary = _stats.rows.filter(func(row: Dictionary) -> bool:
        return row["label"] in ["耐久力", "防御", "ダメージ"])
    var high := _stats.natural_height()
    fit(_stats, Rect2(0, room.end.y - high, size.x, high))
    _stats.queue_redraw()
    var border := room.end.y - high if more else y - GAP
    _stage = Rect2(0, 0, size.x, room.end.y if _large else border - 83)
    var corners: Array[Rect2] = sheet.spread([112.0, 0.0, 112.0] as Array[float], _stage.end.y - 84, 72)
    fit(_front, corners[0])
    fit(_expand, corners[2])
    _expand.title = "縮小" if _large else "拡大"
    _details.visible = not _large
    _details.chosen = more
    _details.title = "装備一覧" if more else "全性能"
    fit(_details, Rect2(size.x - SIDE - 142, border - 76, 142, 68))


func sync() -> void:
    lay()
    for i in range(ORDER.size()):
        var part: String = ORDER[i]
        var slot := _slots[i]
        slot.muted = part != "combo" and not sheet.blocker(part).is_empty()
        if part == "combo":
            slot.glyph = "combo"
            slot.words = combo_name()
        elif slot.muted:
            show_art(slot, "")
            slot.glyph = "close"
            slot.words = "%sで制限中" % Parts.slot_label(sheet.blocker(part)["owner"])
        else:
            show_icon(slot, sheet.blueprint(part))
            slot.glyph = "sword" if Parts.HAND_LABELS.has(part) else "rig"
            slot.words = sheet.worn_name(part)
            if slot.words.is_empty():
                slot.words = "未装備"
        slot.queue_redraw()
    queue_redraw()


func combo_name() -> String:
    var rules := Parts.HandRules
    var held := str(sheet.gear().get("weapon_r", ""))
    if rules.ARM_COMBOS.has(held) or not rules.built_in_weapon(sheet.gear()).is_empty():
        return "腕の専用技"
    var group: String = rules.weapon_class(held)
    return "固定" if group.is_empty() else Info.name_of(group, rules.combo_choice(group))


func _open(part: String) -> void:
    if part == "combo":
        sheet.pages["combos"].search = ""
        sheet.go("combos")
        return
    var id := "weapons" if Parts.HAND_LABELS.has(part) else "machines"
    sheet.pages[id].reset_browser(part)
    sheet.go(id)


func tap_stage(point: Vector2) -> void:
    var part: String = sheet.part_at(point)
    if not part.is_empty():
        _open(part)


func _toggle() -> void:
    more = not more
    sheet.refresh()


func _zoom() -> void:
    _large = not _large
    sheet.layout()
    sheet.look()


func _reset_view() -> void:
    sheet._face_front()
    sheet.look()


func step_back() -> bool:
    if _large:
        _zoom()
    elif more:
        _toggle()
    else:
        return false
    return true


func _draw() -> void:
    draw_floor()
    if _large:
        return
    var width := (room.size.x - 152.0) / maxf(_summary.size(), 1)
    for i in range(_summary.size()):
        var row := _summary[i]
        var box := Rect2(SIDE + width * i, _stage.end.y + 8, width, 28)
        Pen.put(self, LaboSkin.ui_font(), row["label"], 18, Tiles.SOFT, box)
        box.position.y += 31
        Pen.put(self, LaboSkin.title_font(), row["value"], 25, Tiles.TEXT, box)
        if i > 0:
            draw_rect(Rect2(box.position.x, _stage.end.y + 16, 1.5, 48), Tiles.LINE)
