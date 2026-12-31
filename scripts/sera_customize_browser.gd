extends "res://scripts/sera_customize_page.gd"
## 候補を探す → 保存せずに試す → 明示的に装備。戻った時も同じ並びと位置を保つ。
const Catalog = preload("res://scripts/sera_customize_catalog.gd")
const StatRows = preload("res://scripts/sera_nexus_stat_rows.gd")
const Info = preload("res://scripts/sera_combo_info.gd")
const BROWSE_TOP := 174.0
const CARD_H := 258.0
const CTA := 84.0
const SHORT := {"head": "頭部", "torso": "胴部", "arms": "腕部", "legs": "脚部", "booster": "背部"}
var catalog := Catalog.new()
var _chips: Dictionary = {}
var _kind: Tiles.Command
var _mark: Tiles.Command
var _sort: Tiles.Command
var _bar: Array = []
var _buttons: Dictionary = {}
var _piece_buttons: Dictionary = {}
var _filled: Array = []
var _results: Array[Dictionary] = []
var _menu := ""
var _offset := 0.0
var _current := -1
var _piece := ""
var _details := false
var _zoom := false
var _stage := Rect2()
var _prior: Dictionary = {}
var _after: Dictionary = {}
var _reason := ""
var _redirect := ""
var _warning := ""
var _same := false
var _before_name := ""
var _apply_label := ""
var _comparing := false
var _refresh_pending := false


# Tile ではないのでタップでは選べず、ここからも一覧をスワイプできる。
class MissingBooster extends Control:
    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    func _draw() -> void:
        draw_style_box(Tiles.Tile.surface(Tiles.DESK, Tiles.LINE), Rect2(Vector2.ZERO, size))
        draw_line(Vector2(10, size.y - 10), Vector2(size.x - 10, 10), Tiles.LINE, 3.0, true)


class Product extends Tiles.Tile:
    var art: Texture2D
    var label := ""
    var item: Dictionary
    var marker := Tiles.MarkIcon.new()

    func _init() -> void:
        add_child(marker)
        marker.size = Vector2(36, 36)

    func _draw() -> void:
        var area := Rect2(Vector2.ZERO, size)
        draw_style_box(surface(Tiles.PANEL, Tiles.LINE), area)
        var lines := Pen.fold(LaboSkin.equipment_font(), item["name"], 20, size.x - 10)
        var compact := size.y < CARD_H
        var footer := 29 + 25 * lines.size() if compact else 91
        var frame := Rect2(2, 2, size.x - 4, size.y - footer)
        draw_style_box(surface(Color("#aec4d1")), frame)
        if art != null:
            if not compact and item["slot"] == "set" and art.get_height() > art.get_width():
                var cut := minf(art.get_height(), art.get_width() * frame.size.y / frame.size.x)
                draw_texture_rect_region(art, frame, Rect2(0, 0, art.get_width(), cut))
            else:
                Pen.picture(self, art, frame.grow(-4))
        else:
            Pen.glyph(self, "sword" if Parts.HAND_LABELS.has(item["slot"]) else "rig",
                frame.get_center(), 58, Color(Tiles.DARK, 0.4))
        var code := str(item["id"] if item["uid"].is_empty() else item["uid"])
        if not item["uid"].is_empty():
            code += "  +%d%%" % item["bonus"]
        var w := minf(frame.size.x, Pen.text_width(LaboSkin.control_font(), code, 16) + 18)
        var tag_h := 22 if compact else 27
        var tag := Rect2(2, frame.end.y - tag_h, w, tag_h)
        draw_rect(tag, Color("#0e2135", 0.89))
        Pen.put(self, LaboSkin.control_font(), code, 16, Tiles.TEXT, tag)
        if muted or chosen:
            var badge := Rect2(3, 3, 89, 24 if compact else 33)
            var color := Tiles.PICK if chosen else Tiles.CAUTION
            draw_rect(badge, color)
            Pen.put(self, LaboSkin.control_font(), "装備中" if chosen else "制限あり", 18, Tiles.DARK, badge)
        if chosen:
            draw_rect(area.grow(-2), Tiles.ACCENT, false, 4)
        var y := frame.end.y if compact else frame.end.y + 4 + (2 - lines.size()) * 12
        for line in lines:
            Pen.put(self, LaboSkin.equipment_font(), line, 20, Tiles.TEXT, Rect2(5, y, size.x - 10, 25))
            y += 25
        var px := 18 if Pen.text_width(LaboSkin.ui_font(), label, 18) < size.x - 6 else 16
        Pen.put(self, LaboSkin.ui_font(), label, px, Tiles.SOFT, Rect2(3, size.y - (27 if compact else 33), size.x - 6, 26))
        draw_held()


class Values extends Control:
    var rows: Array = []

    func _draw() -> void:
        var y := 0.0
        for row: Array in rows:
            var tint: Color = row[3]
            draw_rect(Rect2(0, y, size.x, 1), Tiles.LINE)
            Pen.put(self, LaboSkin.ui_font(), row[0], 20, Tiles.SOFT, Rect2(8, y, size.x * 0.41, 50), HORIZONTAL_ALIGNMENT_LEFT)
            Pen.put(self, LaboSkin.stats_font(), row[1], 21, Tiles.TEXT,
                Rect2(size.x * 0.4, y, size.x * 0.23, 50), HORIZONTAL_ALIGNMENT_RIGHT)
            var x := size.x * 0.69
            draw_polyline(PackedVector2Array([Vector2(x - 5, y + 18), Vector2(x + 3, y + 25),
                Vector2(x - 5, y + 32)]), Tiles.SOFT, 2, true)
            Pen.put(self, LaboSkin.stats_font(), row[2], 22, tint,
                Rect2(size.x * 0.71, y, size.x * 0.28, 50), HORIZONTAL_ALIGNMENT_RIGHT)
            y += 50


func _art_for(node: Control, item: Dictionary) -> void:
    show_icon(node, item["id"])


func _description(item: Dictionary) -> String:
    return str(item["kind"])


func build() -> void:
    reel_on(func(_type: String) -> Tiles.Tile: return Product.new(), _bind)
    var labels := Catalog.WEAPONS if catalog.armed else Catalog.PARTS
    if catalog.armed and Catalog.Edition.demo():
        labels = {"": "すべて", "one": "片手＋盾", "two": "両手"}
    for key: String in labels:
        _chips[key] = command("", labels[key], _set_slot.bind(key))
    _kind = command("", "", _open_menu.bind("kind"))
    _mark = command("", "", _open_menu.bind("mark"))
    _sort = command("", "", _open_menu.bind("order"))
    _bar = [_kind, _mark, _sort]
    _buttons = {
        "prev": command("", "前へ", _move.bind(-1)),
        "next": command("", "次へ", _move.bind(1)),
        "favorite": command("", "", _toggle_star),
        "expand": command("", "", _toggle_zoom),
        "info": command("", "", _toggle_info),
        "compare": command("", "", _toggle_original),
        "list": command("", "一覧に戻る", _back),
        "apply": command("", "", _confirm),
    }
    for key: String in ["set"] + Parts.BODY:
        _piece_buttons[key] = command("", "一式" if key == "set" else SHORT[key], _try_piece.bind(key))


func caption() -> String:
    if not _menu.is_empty():
        return {"kind": "武器種" if catalog.armed else "機体の系統", "mark": "表示する装備", "order": "並び順"}[_menu]
    if _current < 0:
        return "武装" if catalog.armed else "パーツ"
    var mode := "装備中" if _same or _comparing else ("試着中" if _reason.is_empty() else "装備の制限")
    return "%s　　%d / %d" % [mode, _current + 1, _results.size()]


func hint() -> String:
    if not _menu.is_empty():
        return "条件を選ぶと、候補の一覧に戻ります"
    if _current < 0:
        if reel.last_column > 0:
            return "左右にスワイプで別シリーズ  ・  タップで試着"
        return ""
    if _comparing:
        return "現在の装備を表示中です。「試着に戻る」で候補を確認できます"
    if not _reason.is_empty() or _same:
        return "前へ・次へで別の候補を確認できます" if _results.size() > 1 else "一覧に戻ると検索条件を変更できます"
    return "「装備する」で確定　・　一覧や別のタブに戻ると試着を解除"


func can_search() -> bool:
    return _current < 0 and _menu.is_empty()


func reset_browser(part := "") -> void:
    catalog.reset(part)
    search = ""
    _offset = 0
    reel.column = 0
    _filled.clear()


func enter() -> void:
    catalog.load_items(sheet)
    _filled.clear()


func tick(_delta: float) -> void:
    if can_search():
        catalog.warm_search()


func leave() -> void:
    if can_search():
        _offset = reel.scroll
    _menu = ""
    _current = -1
    _refresh_pending = false
    reel.speed = 0.0
    reel.clear()
    reel.visible = true
    _results.clear()
    _filled.clear()


func sync() -> void:
    lay()
    queue_redraw()


func undone(_last: Dictionary) -> void:
    if can_search():
        _offset = reel.scroll
    _current = -1
    _menu = ""
    enter()
    sheet.layout()


func stage() -> Rect2:
    return _stage


func focus() -> String:
    if _zoom and _piece in Parts.SLOTS and _reason.is_empty() and not _comparing:
        return _piece
    return "full" if _zoom else sheet.HELD


func lay() -> void:
    if _filled == [room, search, _menu, _current, _piece, _details, _zoom, _comparing]:
        return
    if not _filled.is_empty() and can_search():
        if _filled[1] != search:
            reel.column = 0
        _offset = 0 if _filled[1] != search else reel.scroll
    _filled = [room, search, _menu, _current, _piece, _details, _zoom, _comparing]
    reel.speed = 0.0
    reel.clear()
    reel.visible = true
    _stage = Rect2()
    for node: Control in _chips.values() + _bar:
        node.visible = can_search()
    for node: Control in _buttons.values() + _piece_buttons.values():
        node.hide()
    if can_search():
        _list()
    elif not _menu.is_empty():
        _filters()
    else:
        _detail()
    queue_redraw()


func _list() -> void:
    fit(reel, Rect2(SIDE, BROWSE_TOP, room.size.x + 9, maxf(64, room.size.y - BROWSE_TOP)))
    tile(_chips.values(), Rect2(SIDE, 10, room.size.x, 0), _chips.size(), 72, 5)
    for key: String in _chips:
        _chips[key].chosen = key == catalog.slot
    _kind.title = catalog.kind if not catalog.kind.is_empty() else ("武器種" if catalog.armed else "系統")
    _mark.title = Catalog.MARKS[catalog.mark] if catalog.mark else "絞り込み"
    _sort.title = Catalog.SORTS[catalog.order]
    _kind.chosen = not catalog.kind.is_empty()
    _mark.chosen = catalog.mark != 0
    _sort.chosen = catalog.order != 0
    tile(_bar, Rect2(SIDE, 91, room.size.x - 110, 0), 3, 70, 7)
    _results = catalog.results(search)
    if _results.is_empty():
        notice("一致する候補がありません", "すべての条件を解除", _clear_filters)
        if not search.strip_edges().is_empty():
            var other := Tiles.Command.new()
            other.title = "パーツから探す" if catalog.armed else "武装から探す"
            other.action = _search_other
            var y := reel.size.y * 0.3 + 188.0
            reel.fix(other, Rect2((reel.size.x - 400.0) * 0.5, y, 400, 76))
            reel.finish(maxf(reel.size.y, y + 84.0))
        reel.scroll_to(0)
        return
    if not catalog.armed and not Catalog.Edition.demo() and catalog.slot.is_empty():
        _series_grid()
        return
    var columns := maxi(3, floori(room.size.x / 222.0))
    var width := (room.size.x - (columns - 1) * GAP) / columns
    for i in range(_results.size()):
        var row := floori(float(i) / columns)
        reel.add("product", {"i": i}, Rect2((i % columns) * (width + GAP), row * (CARD_H + GAP), width, CARD_H))
    reel.finish(ceilf(float(_results.size()) / columns) * (CARD_H + GAP))
    reel.scroll_to(_offset)


# 一式の id と各部位の set は同じ型式。倉庫の同型品も列から外さない。
func _series_grid() -> void:
    var groups: Dictionary = {}
    # 検索や絞り込みで隠れただけの背部には斜線を付けない。
    var has_booster: Dictionary = {}
    for part in catalog.singles:
        if part["slot"] == "booster":
            has_booster[part["set"]] = true
    for i in range(_results.size()):
        var item := _results[i]
        var slot: String = item["slot"]
        var series: String = item["id"] if slot == "set" else item["set"]
        if not groups.has(series):
            groups[series] = {}
        if not groups[series].has(slot):
            groups[series][slot] = []
        groups[series][slot].append(i)
    var ids := groups.keys()
    if catalog.order == 0:
        var first: Array = []
        for id: String in ["WHT", "FIN", "KRG"]:
            if groups.has(id):
                ids.erase(id)
                first.append(id)
        ids = first + ids
    var rows: Array = ["set"] + Parts.BODY
    # 縦画面に6段。キーボード表示時などは操作できる高さを保ち、縦に送る。
    var card_h := clampf(floorf((reel.size.y + GAP) / rows.size()) - GAP, 128.0, CARD_H)
    var stride := card_h + GAP
    var pitch := (room.size.x + GAP) / 3.0
    var heights: Array[float] = []
    for col in range(ids.size()):
        var cells: Dictionary = groups[ids[col]]
        var extra := rows.size()
        for row in range(rows.size()):
            var matches: Array = cells.get(rows[row], [])
            if rows[row] == "booster" and not has_booster.has(ids[col]):
                reel.fix(MissingBooster.new(), Rect2(col * pitch, row * stride, pitch - GAP, card_h))
            for n in range(matches.size()):
                var y := row if n == 0 else extra
                reel.add("product", {"i": matches[n]}, Rect2(col * pitch, y * stride, pitch - GAP, card_h))
                if n > 0:
                    extra += 1
        heights.append(extra * stride - GAP)
    reel.column_heights = heights
    reel.pitch = pitch
    reel.scroll = _offset
    reel.set_column(reel.column)


func _bind(card: Product, data: Dictionary) -> void:
    var i: int = data["i"]
    var item := _results[i]
    card.action = _pick.bind(i)
    card.item = item
    card.label = _description(item)
    card.chosen = item["worn"]
    card.muted = not item["usable"]
    card.marker.visible = item["favorite"] or item["junk"]
    card.marker.kind = "favorite" if item["favorite"] else "junk"
    card.marker.position = Vector2(card.size.x - 41, 5)
    _art_for(card, item)


func _set_slot(part: String) -> void:
    sheet._stop_typing()
    catalog.slot = part
    if catalog.armed:
        catalog.kind = ""
    if part == "set" and catalog.mark == 2:
        catalog.mark = 0
    _offset = 0
    reel.column = 0
    _refresh()


func _open_menu(menu: String) -> void:
    sheet._stop_typing()
    _offset = reel.scroll
    _menu = menu
    _refresh()


func _filters() -> void:
    fit(reel, Rect2(SIDE, 12, room.size.x + 9, room.size.y - 110))
    var options: Array = ["すべて"] + catalog.kinds
    var picked := options.find(catalog.kind) if not catalog.kind.is_empty() else 0
    if _menu == "mark":
        options = Catalog.MARKS
        picked = catalog.mark
    elif _menu == "order":
        options = Catalog.SORTS
        picked = catalog.order
    var cols := 2 if _menu == "kind" else 1
    var width := (room.size.x + GAP) / cols - GAP
    for i in range(options.size()):
        var button := Tiles.Command.new()
        button.title = options[i]
        button.chosen = i == picked
        button.action = _filter.bind(i)
        reel.fix(button, Rect2((i % cols) * (width + GAP), floori(float(i) / cols) * 88, width, 80))
    reel.finish(ceilf(float(options.size()) / cols) * 88)
    _put("list", Rect2(SIDE, room.size.y - CTA, room.size.x, CTA))


func _filter(i: int) -> void:
    match _menu:
        "mark":
            catalog.mark = i
            if i == 2 and catalog.slot == "set":
                catalog.slot = ""
        "order":
            catalog.order = i
        "kind":
            catalog.kind = "" if i == 0 else catalog.kinds[i - 1]
            if catalog.armed:
                catalog.slot = ""
    _menu = ""
    _offset = 0
    reel.column = 0
    _refresh()


func _search_other() -> void:
    var id := "machines" if catalog.armed else "weapons"
    sheet.pages[id].reset_browser()
    sheet.pages[id].search = search
    sheet.go(id)


func _clear_filters() -> void:
    reset_browser()
    sheet.clear_search()


func _refresh() -> void:
    _filled.clear()
    sheet._message_left = 0.0
    sheet.refresh()


func _put(key: String, area: Rect2) -> void:
    _buttons[key].show()
    fit(_buttons[key], area)


# ---- 試着と適用

func _pick(index: int) -> void:
    sheet._stop_typing()
    _offset = reel.scroll
    _zoom = false
    _details = false
    _choose(index)


func _move(direction: int) -> void:
    _choose(posmod(_current + direction, _results.size()))


func _choose(index: int) -> void:
    if not sheet.restore_preview():
        return
    _current = index
    _try_piece(_results[index]["slot"])


func _wanted() -> Dictionary:
    var item := _results[_current]
    if _piece == "set":
        return item["items"]
    return {_piece: item["items"][_piece] if item["slot"] == "set" else item}


func _try_piece(part: String) -> void:
    if not sheet.restore_preview():
        return
    _piece = part
    _comparing = false
    _reason = ""
    _redirect = ""
    _warning = ""
    _prior = sheet.gear()
    _after = _prior
    var wanted := _wanted()
    var blocked: Array[String] = sheet.closed_slots()
    _same = wanted.values().all(sheet.is_worn)
    _before_name = "装備中の構成" if part == "set" else sheet.worn_name(part)
    _apply_label = "一式を装備する" if part == "set" else "装備する"
    if part != "set" and blocked.has(part):
        _reason = sheet.blocked_reason(part)
        _redirect = sheet.blocker(part).get("owner", "")
        if _redirect == "weapon_r" and part == "weapon_l":
            _redirect = "one"
    elif part != "set" and not Parts.HandRules.can_equip(_prior, part, wanted[part]["set"]):
        _reason = "現在の腕ではこの武装を使えません。腕部を変更してください。"
        _redirect = "arms"
    elif not _same:
        if sheet.fitting.preview(sheet, wanted):
            _after = sheet.gear()
            var changes: Array[String] = []
            for slot: String in sheet.closed_slots():
                if not blocked.has(slot):
                    changes.append(Parts.slot_label(slot))
            if not changes.is_empty():
                _warning = "%sが使えなくなります" % "・".join(changes)
            if _prior["weapon_r"] != _after["weapon_r"] and not wanted.has("weapon_r"):
                _warning += "　右手武器も切り替わります"
        else:
            _reason = "この候補を表示できませんでした。別の候補を選んでください。"
    if _same:
        _apply_label = "装備中"
    elif not _redirect.is_empty():
        _apply_label = "片手武器を選ぶ" if _redirect == "one" else Parts.slot_label(_redirect) + "を選び直す"
    elif not _reason.is_empty():
        _apply_label = "装備できません"
    _refresh()


func _confirm() -> void:
    if _comparing:
        _toggle_original()
        return
    if not _redirect.is_empty():
        var page := "weapons" if _redirect == "one" or Parts.HAND_LABELS.has(_redirect) else "machines"
        var part := _redirect
        if not sheet.restore_preview():
            return
        if page != sheet.here:
            sheet.pages[page].reset_browser(part)
            sheet.go(page)
        else:
            _current = -1
            reset_browser(part)
            sheet.clear_search()
            sheet.refresh()
        return
    if _same or not _reason.is_empty():
        sheet.say("現在の装備です" if _same else _reason, not _same)
        return
    var wanted := _wanted()
    var item := _results[_current]
    var name_of_part := "一式" if _piece == "set" else Parts.slot_label(_piece)
    if not sheet.restore_preview():
        return
    var label := "%sに「%s」を装備しました" % [name_of_part, item["name"]] if _piece != "set" else "「%s」一式を装備しました" % item["name"]
    _current = -1
    _filled.clear()
    var changed: bool = sheet.wear(wanted, label)
    enter()
    sheet.refresh()
    if not changed:
        sheet.say("装備を変更できませんでした", true)


func _toggle_original() -> void:
    if _comparing:
        _try_piece(_piece)
    elif sheet.restore_preview():
        _comparing = true
        _refresh()


func _toggle_zoom() -> void:
    _zoom = not _zoom
    sheet.layout()
    sheet.look()


func _toggle_info() -> void:
    _details = not _details
    sheet.layout()
    sheet.look()


func _toggle_star() -> void:
    var entry := _results[_current]
    if catalog.toggle(entry):
        _refresh_pending = true
        _update_star()
        sheet.say("お気に入りに追加しました" if entry["favorite"] else "お気に入りから外しました")
    else:
        sheet.say("お気に入りを保存できませんでした", true)


func _update_star() -> void:
    var entry := _results[_current]
    _buttons["favorite"].title = "登録済み" if entry["favorite"] else "お気に入り"
    _buttons["favorite"].chosen = entry["favorite"]


func step_back() -> bool:
    if can_search():
        return false
    if _current >= 0 and _zoom:
        _toggle_zoom()
    elif _current >= 0 and _details:
        _toggle_info()
    else:
        _back()
    return true


func _back() -> void:
    if not sheet.restore_preview():
        return
    _menu = ""
    _current = -1
    if _refresh_pending:
        enter()
        _refresh_pending = false
    _refresh()


# ---- 比較

func _detail() -> void:
    var item := _results[_current]
    var is_set: bool = item["slot"] == "set"
    var high := room.size.y - CTA - GAP
    var controls := 84.0 + (78.0 if is_set else 0.0)
    var reserve := 260.0 if not _details else minf(530, room.size.y * 0.46)
    var view_h := maxf(214.0, high - controls - reserve)
    if _zoom:
        view_h = high
    _stage = Rect2(0, 0, size.x, view_h)
    var side := 112.0
    if _results.size() > 1:
        _put("prev", Rect2(SIDE, view_h * 0.5 - 40, side, 80))
        _put("next", Rect2(size.x - SIDE - side, view_h * 0.5 - 40, side, 80))
    _put("expand", Rect2(size.x - SIDE - 142, view_h - 84, 142, 72))
    _buttons["expand"].title = "縮小" if _zoom else ("拡大" if _piece == "set" or not _reason.is_empty() else "部位拡大")
    if not _same and _reason.is_empty():
        _put("compare", Rect2(SIDE, view_h - 84, 166, 72))
        _buttons["compare"].title = "試着に戻る" if _comparing else "装備中を見る"
    var buttons: Array[Rect2] = sheet.spread([202.0, 0.0] as Array[float], room.size.y - CTA, CTA)
    _put("list", buttons[0])
    _put("apply", buttons[1])
    _buttons["apply"].primary = not _same and (_reason.is_empty() or not _redirect.is_empty())
    _buttons["apply"].title = "試着に戻る" if _comparing else _apply_label
    _buttons["apply"].muted = _same or (not _reason.is_empty() and _redirect.is_empty())
    reel.visible = not _zoom
    if _zoom:
        return
    var y := view_h + GAP
    if is_set:
        var pieces: Array = []
        for slot: String in _piece_buttons:
            if slot == "set" or item["items"].has(slot):
                var chip: Tiles.Command = _piece_buttons[slot]
                chip.show()
                chip.chosen = slot == _piece
                pieces.append(chip)
        tile(pieces, Rect2(SIDE, y, room.size.x, 0), pieces.size(), 70)
        y += 78
    _put("favorite", Rect2(size.x - SIDE - 150, y, 150, 68))
    _update_star()
    _put("info", Rect2(size.x - SIDE - 304, y, 146, 68))
    _buttons["info"].title = "要点" if _details else "性能比較"
    _buttons["info"].chosen = _details
    y += 76
    fit(reel, Rect2(SIDE, y, room.size.x + 9, high - y))
    _comparison(item)
    reel.scroll_to(0.0)


func _note_at(words: String, y: float, warn := false) -> float:
    if words.is_empty():
        return y
    var info := Tiles.Note.new()
    info.say(words, warn)
    var h := maxf(36, 29.0 * Pen.lines_of(LaboSkin.ui_font(), words, 20, room.size.x - 22).size())
    reel.fix(info, Rect2(8, y, room.size.x - 16, h))
    return y + h + 3


func _comparison(item: Dictionary) -> void:
    var y := 0.0
    var code := str(item["id"] if item["uid"].is_empty() else item["uid"])
    if item["slot"] == "set" and _piece != "set":
        code = item["items"][_piece]["id"]
    var category := _description(item) if item["slot"] != "set" or _piece == "set" else Parts.slot_label(_piece)
    y = heading("%s　／　%s" % [category, code], y)
    if not _reason.is_empty():
        y = _note_at(_reason, y, true)
        y = _note_at("プレビューは現在の装備です", y)
    else:
        y = _note_at(_warning, y, true)
        if not _same:
            var label := _before_name if _piece != "set" else "現在の機体"
            y = _note_at("%s　→　%s" % [label, item["name"]], y)
        if _piece == "weapon_r":
            var group := Parts.HandRules.weapon_class(item["set"])
            if not group.is_empty() and group == Parts.HandRules.weapon_class(str(_prior.get("weapon_r", ""))):
                y = _note_at("コンボ　%s" % Info.name_of(group, Parts.HandRules.combo_choice(group)), y)
        var values := Values.new()
        values.rows = _rows()
        if values.rows.is_empty():
            y = _note_at("表示性能は同じです" if not _same else "現在装備しています", y)
            values.free()
        else:
            var h := 50.0 * values.rows.size()
            reel.fix(values, Rect2(0, y, room.size.x, h))
            y += h
    if not item["uid"].is_empty():
        var effects: Array[String] = []
        for effect: Dictionary in item.get("effects", []):
            effects.append("%s +%d%%" % [Parts.Affixes.EFFECT_NAMES[effect["id"]], effect["value"]])
        if not effects.is_empty():
            y = heading("倉庫の追加性能　／　戦闘値には未反映", y + GAP)
            y = _note_at("　".join(effects), y)
    if _piece != "set":
        var spec: Dictionary = Parts.PrototypeCatalog.spec(_wanted()[_piece]["id"])
        y = _note_at(str(spec.get("description", "")), y + GAP)
    reel.finish(y + GAP)


func _rows() -> Array:
    var prior: Dictionary = {}
    var rows: Array = []
    for stat in StatRows.amounts(_prior):
        prior[stat["label"]] = stat
    for stat in StatRows.amounts(_after):
        var label: String = stat["label"]
        var before: Dictionary = prior.get(label, {})
        prior.erase(label)
        var diff: float = stat["amount"] - before.get("amount", 0.0)
        if not _details and absf(diff) < 0.005 and not before.is_empty():
            continue
        var color := Tiles.TEXT
        if absf(diff) >= 0.005 and label != "重量":
            color = Tiles.ACCENT if (diff > 0) != sheet.LOWER_IS_BETTER.has(label) else Tiles.CAUTION
        var row := [label, _number(before), _number(stat), color]
        if (_piece == "weapon_r" and label == "ダメージ") or (_piece == "weapon_l" and label == "バッシュダメージ"):
            rows.push_front(row)
        else:
            rows.append(row)
    for label: String in prior:
        rows.append([label, _number(prior[label]), "—", Tiles.CAUTION])
    return rows


func _number(stat: Dictionary) -> String:
    if stat.is_empty():
        return "—"
    var value := String.num(float(stat["amount"]), 2)
    return "×" + value if stat["suffix"] == "×" else value + str(stat["suffix"])


func _draw() -> void:
    draw_floor()
    if can_search():
        Pen.put(self, LaboSkin.control_font(), "%d件" % _results.size(), 22, Tiles.ACCENT,
            Rect2(size.x - SIDE - 110, 91, 110, 70))
    elif _current >= 0 and not _zoom:
        var item := _results[_current]
        var width := room.size.x - 318
        var lines := Pen.fold(LaboSkin.title_font(), item["name"], 23, width)
        var y: float = _buttons["info"].position.y + 34 - lines.size() * 15
        for line in lines:
            Pen.put(self, LaboSkin.title_font(), line, 23, Tiles.TEXT,
                Rect2(SIDE + 3, y, width, 30), HORIZONTAL_ALIGNMENT_LEFT)
            y += 30
