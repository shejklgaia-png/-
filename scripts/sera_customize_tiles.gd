extends RefCounted
## カスタマイズ画面で使う部品の見た目。
## どれも状態が変わった時だけ描き直すので、一覧を流している間は位置しか動かない。
## タッチは枠（sera_customize_sheet.gd）がまとめて受け、押されている部品へ held を渡す。
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const MarkIcon = preload("res://scripts/sera_mark_icon.gd")

const TEXT := Color("#f0f7fc")
const SOFT := Color("#abc0d2")
const ACCENT := Color("#63e4e3")
const CAUTION := Color("#ffc376")
const LINE := Color("#35536b")
const PICK := Color("#63e4e3") # 選んでいるものの面
const DARK := Color("#08212c") # PICK や明るい面に載せる文字
const FLOOR := Color("#09131e") # 一覧の地
const DESK := Color("#0d1c2a") # 親指で押すボタンが並ぶ所の地
const GOLD := Color("#ffbf63")
const PANEL := Color("#142838")
const MUTED_ALPHA := 0.62


## 文字と印の描き方。下の部品がすべて使う。
class Pen:
    ## UDEV Gothic は全角空白に点線の枠を描く。描画と幅の計測で同じ空白を使う。
    static func _display_text(text: String) -> String:
        return text.replace("\u3000", "  ")

    ## 1行を枠の上下中央に置く。
    static func put(canvas: CanvasItem, font: Font, text: String, px: int, tint: Color,
            area: Rect2, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
        var baseline := area.position.y + (area.size.y - font.get_height(px)) * 0.5 + font.get_ascent(px)
        canvas.draw_string(font, Vector2(area.position.x, baseline), _display_text(text), align, area.size.x, px, tint)

    static func text_width(font: Font, text: String, px: int) -> float:
        return font.get_string_size(_display_text(text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x

    ## 名前は縮めも省略もせず、幅で折り返す。空白や、決めた語の前があればそこで切る。
    static func fold(font: Font, text: String, px: int, width: float) -> PackedStringArray:
        if text_width(font, text, px) <= width:
            return PackedStringArray([text])
        for word in ["ブレード", "・", "ナックル", "ソード", "パイルバンカー", "バンカー"]:
            var at := text.rfind(word)
            if at > 0:
                at += 1 if word == "・" else 0
                if text_width(font, text.substr(0, at), px) <= width and text_width(font, text.substr(at), px) <= width:
                    return PackedStringArray([text.substr(0, at), text.substr(at)])
        return lines_of(font, text, px, width)

    static func lines_of(font: Font, text: String, px: int, width: float) -> PackedStringArray:
        var lines := PackedStringArray()
        var line := ""
        for letter in text:
            if letter == "\n":
                lines.append(line)
                line = ""
                continue
            # 句読点は行の頭に置かない。
            if text_width(font, line + letter, px) > width and not line.is_empty() and not letter in "、。":
                var gap := line.rfind(" ")
                if gap > 0 and letter != " ":
                    lines.append(line.substr(0, gap))
                    line = line.substr(gap + 1)
                else:
                    lines.append(line.strip_edges())
                    line = ""
            line += letter
        lines.append(line.strip_edges())
        return lines

    ## 絵を、形を変えずに枠いっぱいへ置く。
    static func picture(canvas: CanvasItem, art: Texture2D, area: Rect2, tint := Color.WHITE) -> void:
        if art == null:
            return
        var room := art.get_size()
        var fit := minf(area.size.x / room.x, area.size.y / room.y)
        canvas.draw_texture_rect(art, Rect2(area.get_center() - room * fit * 0.5, room * fit), false, tint)

    static func glyph(canvas: CanvasItem, kind: String, center: Vector2, side: float, tint: Color) -> void:
        var unit := side / 24.0
        var pen := maxf(2.0, 2.6 * unit)
        match kind:
            "rig":
                var hull := PackedVector2Array()
                for v: Vector2 in [Vector2(-9,-4),Vector2(-6,-9),Vector2(6,-9),Vector2(9,-4),
                        Vector2(7,6),Vector2(0,10),Vector2(-7,6),Vector2(-9,-4)]:
                    hull.append(center + v * unit)
                canvas.draw_polyline(hull, tint, pen, true)
                canvas.draw_line(center - Vector2(5,0) * unit, center + Vector2(5,0) * unit, tint, pen, true)
            "search":
                canvas.draw_arc(center + Vector2(-2, -2) * unit, 7.0 * unit, 0.0, TAU, 28, tint, pen, true)
                canvas.draw_line(center + Vector2(3.2, 3.2) * unit, center + Vector2(9.5, 9.5) * unit, tint, pen * 1.25, true)
            "close":
                canvas.draw_line(center + Vector2(-7, -7) * unit, center + Vector2(7, 7) * unit, tint, pen, true)
                canvas.draw_line(center + Vector2(7, -7) * unit, center + Vector2(-7, 7) * unit, tint, pen, true)
            "combo": # 続けて振った刃の跡
                for i in range(3):
                    var reach := (6.0 + i * 1.6) * unit
                    var at := center + Vector2(-7.0 + i * 6.5, 1.5 - i * 1.2) * unit
                    canvas.draw_line(at + Vector2(-0.45, 1.0) * reach, at + Vector2(0.45, -1.0) * reach,
                        tint.darkened(0.42 - 0.21 * i), pen * (1.0 + 0.35 * i), true)
            "back":
                canvas.draw_polyline(PackedVector2Array([center + Vector2(3.5, -8.0) * unit,
                    center + Vector2(-4.5, 0.0) * unit, center + Vector2(3.5, 8.0) * unit]), tint, pen * 1.15, true)
            "machines": # 縦長のカードが並ぶ
                for i in range(6):
                    canvas.draw_rect(Rect2(center + Vector2(-10.0 + 7.3 * (i % 3), -10.5 if i < 3 else 1.0) * unit,
                        Vector2(5.4, 9.5) * unit), tint, false, pen * 0.8)
            "sword":
                canvas.draw_polyline(PackedVector2Array([center + Vector2(-4.5, 1.5) * unit, center + Vector2(6.0, -10.0) * unit,
                    center + Vector2(10.5, -10.5) * unit, center + Vector2(10.0, -6.0) * unit,
                    center + Vector2(-1.5, 4.5) * unit]), tint, pen * 0.85, true)
                canvas.draw_line(center + Vector2(-8.0, -0.5) * unit, center + Vector2(0.5, 8.0) * unit, tint, pen, true)
                canvas.draw_line(center + Vector2(-4.0, 4.0) * unit, center + Vector2(-10.0, 10.0) * unit, tint, pen * 1.3, true)
            "roller": # 塗る道具
                canvas.draw_rect(Rect2(center + Vector2(-10.0, -10.0) * unit, Vector2(16.0, 7.0) * unit), tint, false, pen * 0.85)
                canvas.draw_polyline(PackedVector2Array([center + Vector2(6.0, -6.5) * unit, center + Vector2(10.0, -6.5) * unit,
                    center + Vector2(10.0, 0.5) * unit, center + Vector2(-1.0, 0.5) * unit, center + Vector2(-1.0, 4.0) * unit]), tint, pen * 0.85)
                canvas.draw_rect(Rect2(center + Vector2(-3.0, 4.0) * unit, Vector2(4.0, 7.0) * unit), tint)
            "up", "down": # 書体に▲▼が無い端末でも出るよう、図形で描く
                var way := -1.0 if kind == "up" else 1.0
                canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(-8.0, -6.5 * way) * unit,
                    center + Vector2(8.0, -6.5 * way) * unit, center + Vector2(0.0, 7.5 * way) * unit]), tint)


class Tile extends Control:
    ## 指を離した時に呼ぶ。
    var action := Callable()
    var held := false:
        set(value):
            if held != value:
                held = value
                queue_redraw()
    var chosen := false:
        set(value):
            if chosen != value:
                chosen = value
                queue_redraw()
    var muted := false:
        set(value):
            if muted != value:
                muted = value
                queue_redraw()

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    static var _plates: Dictionary = {}

    static func surface(tint: Color, edge: Color = Color.TRANSPARENT) -> StyleBoxFlat:
        var key := [tint, edge]
        if not _plates.has(key):
            var face := StyleBoxFlat.new()
            face.bg_color = tint
            face.set_corner_radius_all(10)
            face.border_color = edge
            face.set_border_width_all(1 if edge.a > 0.0 else 0)
            _plates[key] = face
        return _plates[key]

    func draw_plate() -> void:
        var plate := surface(PICK) if chosen else surface(DESK if muted else PANEL, LINE)
        draw_style_box(plate, Rect2(Vector2.ZERO, size))
        draw_held()

    func draw_held() -> void:
        if held:
            draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Color(0.62, 0.90, 1.0, 0.24))

    ## 面に載せる文字の色
    func ink(base := TEXT) -> Color:
        return DARK if chosen else (Color(base, MUTED_ALPHA) if muted else base)


## 操作帯のボタン。幅があれば印の横へ2行、狭ければ印の下へ1行で名前を置く。
class Command extends Tile:
    var primary := false:
        set(value):
            primary = value
            queue_redraw()
    var icon := ""
    var title := "":
        set(value):
            title = value
            queue_redraw()
    var note := "":
        set(value):
            note = value
            queue_redraw()

    func _draw() -> void:
        if primary:
            draw_style_box(surface(GOLD), Rect2(Vector2.ZERO, size))
            Pen.put(self, LaboSkin.title_font(), title, 25, DARK, Rect2(Vector2.ZERO, size))
            draw_held()
            return
        draw_plate()
        var tint := ink()
        var mark := ink(ACCENT)
        var font: Font = LaboSkin.control_font()
        if icon.is_empty():
            Pen.put(self, font, title, 21, tint, Rect2(Vector2.ZERO, size))
            return
        if title.is_empty():
            Pen.glyph(self, icon, size * 0.5, 30.0, mark)
            return
        if size.x < 190.0:
            Pen.glyph(self, icon, Vector2(size.x * 0.5, size.y * 0.33), 27.0, mark)
            Pen.put(self, font, title, 19, tint, Rect2(2.0, size.y * 0.55, size.x - 4.0, size.y * 0.38))
            return
        Pen.glyph(self, icon, Vector2(34.0, size.y * 0.5), 30.0, mark)
        var words := Rect2(62.0, 0.0, size.x - 74.0, size.y)
        if not note.is_empty():
            words = Rect2(62.0, 8.0, size.x - 74.0, 30.0)
            Pen.put(self, font, note, 17, Color(SOFT, tint.a),
                Rect2(62.0, 38.0, size.x - 74.0, 26.0), HORIZONTAL_ALIGNMENT_LEFT)
        Pen.put(self, font, title, 20, tint, words, HORIZONTAL_ALIGNMENT_LEFT)


## ナビゲーション。選択中は線と色の両方で示す。
class Tab extends Tile:
    var icon := ""
    var title := ""
    var art: Texture2D

    func _draw() -> void:
        if title.is_empty():
            draw_plate()
            Pen.glyph(self, icon, size * 0.5, 32.0, TEXT)
            return
        var color := ACCENT if chosen else SOFT
        if chosen:
            draw_style_box(surface(Color("#143846")), Rect2(Vector2.ZERO, size))
            draw_rect(Rect2(12, 0, size.x - 24, 4), ACCENT)
        if art != null:
            Pen.picture(self, art, Rect2(4, 3, size.x - 8, size.y - 38))
        else:
            Pen.glyph(self, icon, Vector2(size.x * 0.5, 33), 35, color)
        Pen.put(self, LaboSkin.control_font(), title, 21, color, Rect2(0, size.y - 38, size.x, 32))
        draw_held()


## しばらく出る一言。文の切れ目で折り返す。
class Note extends Control:
    const PX := 20
    var text := ""
    var caution := false
    var subtle := false
    var header := false

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    func say(words: String, warn := false) -> void:
        text = words
        caution = warn
        queue_redraw()

    func _draw() -> void:
        if text.is_empty():
            return
        var font: Font = LaboSkin.ui_font()
        if header:
            Pen.put(self, LaboSkin.title_font(), text, 28, TEXT, Rect2(Vector2.ZERO, size), HORIZONTAL_ALIGNMENT_LEFT)
            return
        var lines := _sentences(font)
        var step := minf(27.0, size.y / lines.size())
        var y := (size.y - step * lines.size()) * 0.5
        for line in lines:
            Pen.put(self, font, line, PX if step > 23.0 else 17, CAUTION if caution else (SOFT if subtle else TEXT),
                Rect2(0.0, y, size.x, step), HORIZONTAL_ALIGNMENT_LEFT)
            y += step

    ## 1文が長すぎる時だけ、文の途中で折り返す。
    func _sentences(font: Font) -> PackedStringArray:
        var lines := PackedStringArray()
        var line := ""
        for sentence in text.replace("。", "。\n").split("\n", false):
            if not line.is_empty() and Pen.text_width(font, line + sentence, PX) > size.x:
                lines.append_array(Pen.lines_of(font, line, PX, maxf(size.x - PX, 1)))
                line = ""
            line += sentence
        lines.append_array(Pen.lines_of(font, line, PX, maxf(size.x - PX, 1)))
        return lines


## 性能の表。身体の性能と武器の性能を線で分ける。カスタマイズを開いてから変わった値は、色と▲▼で示す。
class StatTable extends Control:
    const ROW := 33.0
    const COLUMNS := 3
    var rows: Array[Dictionary] = []
    var changes: Dictionary = {} # 名前 → 変わり方 {"up", "tint"}

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    func _groups() -> Array:
        return ["body", "weapon"].map(func(kind: String) -> Array:
            return rows.filter(func(row: Dictionary) -> bool: return row["group"] == kind)).filter(
                func(group: Array) -> bool: return not group.is_empty())

    func natural_height() -> float:
        var height := 12.0
        for group: Array in _groups():
            height += ceilf(float(group.size()) / COLUMNS) * ROW + 6.0
        return height

    func _draw() -> void:
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.10, 0.135, 0.92))
        var width := (size.x - 24.0 - 18.0 * (COLUMNS - 1)) / COLUMNS
        var y := 7.0
        for group: Array in _groups():
            if y > 10.0:
                draw_rect(Rect2(10.0, y - 1.0, size.x - 20.0, 1.0), LINE)
                y += 4.0
            for i in range(group.size()):
                var area := Rect2(12.0 + (i % COLUMNS) * (width + 18.0), y + floori(float(i) / COLUMNS) * ROW, width, ROW)
                var number: String = group[i]["value"]
                var room := width - Pen.text_width(LaboSkin.stats_font(), number, 19) - 6.0
                var label: String = group[i]["label"]
                var lines := Pen.fold(LaboSkin.stats_font(), label, 17, room)
                for j in range(lines.size()):
                    var step := ROW / lines.size()
                    Pen.put(self, LaboSkin.stats_font(), lines[j], 17 if lines.size() == 1 else 15, SOFT,
                        Rect2(area.position + Vector2(0.0, step * j), Vector2(room, step)), HORIZONTAL_ALIGNMENT_LEFT)
                var change: Dictionary = changes.get(label, {})
                Pen.put(self, LaboSkin.stats_font(), number, 19, change.get("tint", TEXT), area, HORIZONTAL_ALIGNMENT_RIGHT)
                if not change.is_empty():
                    Pen.glyph(self, "up" if change["up"] else "down",
                        Vector2(area.end.x - Pen.text_width(LaboSkin.stats_font(), number, 19) - 11.0, area.get_center().y), 11.0, change["tint"])
            y += ceilf(float(group.size()) / COLUMNS) * ROW + 2.0


## 上下に流す一覧。見えている所のカードだけを使い回し、流している間に作り直さない。
class Reel extends Control:
    var make := Callable() # 種類 → 新しいカード
    var bind := Callable() # (カード, 品目) を結び付ける
    var release := Callable() # 見えなくなったカード
    var canvas: Control
    var spots: Array[Dictionary] = [] # {"kind", "item", "area"}
    var content := 0.0
    var column := 0
    var column_heights: Array[float] = []
    var last_column := 0
    var pitch := 0.0
    var scroll := 0.0
    var speed := 0.0
    var _cards: Dictionary = {} # 種類 → カードの配列
    var _fixed: Array[Control] = []
    var _rail: ColorRect
    # 各辺の両側で一番近いカード端。前回と同じ不等式が成り立つ間は割り当ても同じ。
    var _left := Vector2(-INF, INF)
    var _right := Vector2(-INF, INF)
    var _top := Vector2(-INF, INF)
    var _bottom := Vector2(-INF, INF)
    var _valid := false
    var _horizontal := false

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        clip_contents = true
        canvas = Control.new()
        canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(canvas)
        _rail = ColorRect.new()
        _rail.color = Color(ACCENT, 0.6)
        _rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(_rail)

    func clear() -> void:
        for node in _fixed:
            canvas.remove_child(node)
            node.queue_free()
        _fixed.clear()
        _valid = false
        spots.clear()
        column_heights.clear()
        last_column = 0
        pitch = 0.0
        canvas.position.x = 0.0
        for kind: String in _cards:
            for card: Tile in _cards[kind]:
                card.set_meta("spot", -1)
                card.hide()

    ## 使い回さない部品（見出しや案内）
    func fix(node: Control, area: Rect2) -> void:
        node.position = area.position
        node.size = area.size
        canvas.add_child(node)
        _fixed.append(node)

    func add(kind: String, item: Dictionary, area: Rect2) -> void:
        _valid = false
        spots.append({"kind": kind, "item": item, "area": area})

    func set_column(index: int) -> void:
        last_column = maxi(0, column_heights.size() - 3)
        column = clampi(index, 0, last_column)
        canvas.position.x = -roundf(column * pitch)
        # 表示中の列だけで下端を決め、ほかの列の倉庫品の数で空白を作らない。
        finish(column_heights.slice(column, column + 3).max())

    func slide(distance: float) -> void:
        canvas.position.x = clampf(canvas.position.x + distance, -last_column * pitch, 0.0)
        scroll_to(scroll)

    func settle(distance: float) -> void:
        var steps := roundi(-distance / pitch)
        if steps == 0 and absf(distance) > pitch * 0.2:
            steps = -signi(roundi(distance))
        set_column(column + steps)

    func finish(height: float) -> void:
        content = height
        scroll_to(scroll)

    func scroll_to(value: float) -> void:
        var limit := maxf(0.0, content - size.y)
        scroll = clampf(value, 0.0, limit)
        if scroll != value:
            speed = 0.0
        canvas.position.y = roundf(-scroll)
        _refresh_cards()
        _rail.visible = content > size.y + 1.0
        _rail.size = Vector2(4.0, maxf(40.0, size.y * size.y / maxf(1.0, content)))
        _rail.position = Vector2(size.x - 5.0, (size.y - _rail.size.y) * scroll / maxf(1.0, limit))

    func _refresh_cards() -> void:
        var dx := canvas.position.x
        var width := size.x - 9.0
        var top := scroll - 80.0
        var bottom := scroll + size.y + 80.0
        var horizontal := last_column > 0
        if (_valid and _horizontal == horizontal
                and _left.x + dx <= 0.0 and _left.y + dx > 0.0
                and _right.x + dx < width and _right.y + dx >= width
                and _top.x <= top and _top.y > top
                and _bottom.x < bottom and _bottom.y >= bottom):
            return
        _valid = true
        _horizontal = horizontal
        _left = Vector2(-INF, INF)
        _right = Vector2(-INF, INF)
        _top = Vector2(-INF, INF)
        _bottom = Vector2(-INF, INF)
        var wanted: Dictionary = {}
        for i in range(spots.size()):
            var area: Rect2 = spots[i]["area"]
            if horizontal:
                if area.end.x + dx <= 0.0:
                    _left.x = maxf(_left.x, area.end.x)
                    continue
                if area.position.x + dx >= width:
                    _right.y = minf(_right.y, area.position.x)
                    continue
                _left.y = minf(_left.y, area.end.x)
                _right.x = maxf(_right.x, area.position.x)
            if area.end.y <= top:
                _top.x = maxf(_top.x, area.end.y)
                continue
            if area.position.y >= bottom:
                _bottom.y = minf(_bottom.y, area.position.y)
                continue
            _top.y = minf(_top.y, area.end.y)
            _bottom.x = maxf(_bottom.x, area.position.y)
            wanted[i] = true
        var idle: Dictionary = {}
        for kind: String in _cards:
            idle[kind] = []
            for card: Tile in _cards[kind]:
                var at: int = card.get_meta("spot")
                if wanted.has(at) and spots[at]["kind"] == kind:
                    wanted.erase(at)
                else:
                    if card.visible:
                        card.set_meta("spot", -1)
                        card.hide()
                    idle[kind].append(card)
        for i: int in wanted:
            var kind: String = spots[i]["kind"]
            var card: Tile
            if idle.get(kind, []).is_empty():
                card = make.call(kind)
                canvas.add_child(card)
                if not _cards.has(kind):
                    _cards[kind] = []
                _cards[kind].append(card)
            else:
                card = idle[kind].pop_back()
            var area: Rect2 = spots[i]["area"]
            card.set_meta("spot", i)
            card.position = area.position
            card.size = area.size
            card.held = false
            bind.call(card, spots[i]["item"])
            card.show()
            card.queue_redraw()

    func shown_cards() -> Array[Tile]:
        var shown: Array[Tile] = []
        for kind: String in _cards:
            for card: Tile in _cards[kind]:
                if card.visible:
                    shown.append(card)
        return shown

    func tick(delta: float) -> void:
        if speed == 0.0:
            return
        speed *= exp(-3.4 * delta)
        if absf(speed) < 24.0:
            speed = 0.0
        else:
            scroll_to(scroll + speed * delta)


## 一覧の中の見出し。件数と、選ぶ前に知っておくべき一言を添える。
class Heading extends Control:
    const HEIGHT := 34.0
    var title := ""
    var count := -1
    var note := ""

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    func _draw() -> void:
        var font: Font = LaboSkin.title_font()
        var head := title if count < 0 else "%s  %d" % [title, count]
        Pen.put(self, font, head, 19, ACCENT, Rect2(2.0, 0.0, size.x, size.y - 4.0), HORIZONTAL_ALIGNMENT_LEFT)
        if not note.is_empty():
            var x := Pen.text_width(font, head, 19) + 18.0
            Pen.put(self, LaboSkin.ui_font(), note, 17, CAUTION,
                Rect2(x, 0.0, size.x - x, size.y - 4.0), HORIZONTAL_ALIGNMENT_LEFT)
        draw_rect(Rect2(0.0, size.y - 3.0, size.x, 1.0), LINE)
