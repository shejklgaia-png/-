extends RefCounted
## カスタマイズ画面の下部操作で使う部品の見た目。
## どれも状態が変わった時だけ描き直すので、一覧を流している間は位置しか動かない。
## タッチは親（sera_customize_sheet.gd）がまとめて受け、押されている部品へ held を渡す。
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const MarkIcon = preload("res://scripts/sera_mark_icon.gd")

const TEXT := Color("#e2eef2")
const SOFT := Color("#a9c2cd")
const ACCENT := Color("#9fd7e6")
const CAUTION := Color("#ffc376")
const LINE := Color("#55798a")
const MUTED_ALPHA := 0.42


## 文字と印の描き方。下の部品がすべて使う。
class Pen:
    ## 1行を枠の上下中央に置く。
    static func put(canvas: CanvasItem, font: Font, text: String, px: int, tint: Color,
            area: Rect2, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
        var baseline := area.position.y + (area.size.y - font.get_height(px)) * 0.5 + font.get_ascent(px)
        canvas.draw_string(font, Vector2(area.position.x, baseline), text, align, area.size.x, px, tint)

    static func text_width(font: Font, text: String, px: int) -> float:
        return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x

    ## 幅に入らない名前を2行に分ける。カタカナの続く名前は、決めた所で切る。
    static func fold(font: Font, text: String, px: int, width: float) -> PackedStringArray:
        if text_width(font, text, px) <= width:
            return PackedStringArray([text])
        var cut := text.find("ブレード") if text.find("ブレード") > 0 else ceili(text.length() * 0.5)
        return PackedStringArray([text.substr(0, cut), text.substr(cut)])

    static func glyph(canvas: CanvasItem, kind: String, center: Vector2, side: float, tint: Color) -> void:
        var unit := side / 24.0
        var pen := maxf(2.0, 2.6 * unit)
        match kind:
            "list": # 部位の行にある一覧の印と同じ4枚のタイル
                for i in range(4):
                    var corner := Vector2(-10.0 if i % 2 == 0 else 1.5, -10.0 if i < 2 else 1.5) * unit
                    canvas.draw_rect(Rect2(center + corner, Vector2.ONE * 8.5 * unit),
                        tint if i == 0 else tint.darkened(0.30))
            "search":
                canvas.draw_arc(center + Vector2(-2, -2) * unit, 7.0 * unit, 0.0, TAU, 28, tint, pen, true)
                canvas.draw_line(center + Vector2(3.2, 3.2) * unit, center + Vector2(9.5, 9.5) * unit, tint, pen * 1.25, true)
            "undo":
                canvas.draw_arc(center + Vector2(1, 1.5) * unit, 7.0 * unit, -PI * 0.86, PI * 0.72, 24, tint, pen, true)
                var tip := center + Vector2(-5.3, -1.6) * unit
                canvas.draw_colored_polygon(PackedVector2Array([
                    tip + Vector2(-4.6, -5.2) * unit, tip + Vector2(3.6, -3.4) * unit,
                    tip + Vector2(-2.6, 2.8) * unit]), tint)
            "close":
                canvas.draw_line(center + Vector2(-7, -7) * unit, center + Vector2(7, 7) * unit, tint, pen, true)
                canvas.draw_line(center + Vector2(7, -7) * unit, center + Vector2(-7, 7) * unit, tint, pen, true)
            "restore": # 塗る前へ戻す（色見本に戻る矢印）
                canvas.draw_rect(Rect2(center + Vector2(-3.5, -9.5) * unit, Vector2(13.0, 13.0) * unit), tint, false, pen)
                canvas.draw_line(center + Vector2(4.0, 8.5) * unit, center + Vector2(-5.0, 8.5) * unit, tint, pen, true)
                canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(-10.5, 8.5) * unit,
                    center + Vector2(-4.0, 3.5) * unit, center + Vector2(-4.0, 13.5) * unit]), tint)
            "default": # すべてを塗る前へ戻す（色見本が全部戻る）
                for i in range(4):
                    var corner := Vector2(-3.5 if i % 2 == 0 else 3.5, -10.5 if i < 2 else -3.5) * unit
                    canvas.draw_rect(Rect2(center + corner, Vector2.ONE * 6.0 * unit), tint, false, pen * 0.8)
                canvas.draw_line(center + Vector2(9.5, 9.0) * unit, center + Vector2(-5.0, 9.0) * unit, tint, pen, true)
                canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(-10.5, 9.0) * unit,
                    center + Vector2(-4.0, 4.0) * unit, center + Vector2(-4.0, 14.0) * unit]), tint)
            "combo": # 続けて振った刃の跡
                for i in range(3):
                    var reach := (6.0 + i * 1.6) * unit
                    var at := center + Vector2(-7.0 + i * 6.5, 1.5 - i * 1.2) * unit
                    canvas.draw_line(at + Vector2(-0.45, 1.0) * reach, at + Vector2(0.45, -1.0) * reach,
                        tint.darkened(0.42 - 0.21 * i), pen * (1.0 + 0.35 * i), true)
            "wheel":
                for i in range(12):
                    canvas.draw_arc(center, 8.0 * unit, TAU * i / 12.0, TAU * (i + 1.15) / 12.0, 4,
                        Color(Color.from_hsv(i / 12.0, 0.75, 1.0), tint.a), 5.0 * unit)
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

    func draw_plate() -> void:
        var kind := "selected" if chosen else ("disabled" if muted else "normal")
        draw_style_box(LaboSkin.terminal_segment_style(kind), Rect2(Vector2.ZERO, size))
        if held:
            draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Color(0.62, 0.90, 1.0, 0.20))


## 操作帯のボタン。幅があれば印の横へ2行、狭ければ印の下へ1行で名前を置く。
class Command extends Tile:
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
        draw_plate()
        var tint := Color(TEXT, MUTED_ALPHA) if muted else TEXT
        var mark := Color(ACCENT, MUTED_ALPHA) if muted else ACCENT
        var font: Font = LaboSkin.control_font()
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


## 武器の種類のボタン。どれも同じ大きさで絵を付け、いつも同じ所に並べて指で覚えられるようにする。
class KindChip extends Tile:
    var title := ""
    var count := 0
    var icon: Texture2D
    var two_handed := false

    func _draw() -> void:
        draw_plate()
        var words := Pen.fold(LaboSkin.control_font(), title, 18, size.x - 8.0)
        var side := size.y - 34.0 - 19.0 * (words.size() - 1)
        var art := Rect2(size.x * 0.5 - side + 1.0, 5.0, side, side)
        if icon != null:
            draw_texture_rect(icon, art, false)
        else:
            Pen.glyph(self, "list", art.get_center(), side * 0.8, ACCENT)
        var beside := Rect2(art.end.x + 7.0, art.position.y, size.x - art.end.x - 7.0, side)
        if two_handed and words.size() > 1:
            # 名前が2行の時は絵が低いので、件数と「両手」を1行に並べる。
            Pen.put(self, LaboSkin.control_font(), "両手", 15, CAUTION,
                Rect2(beside.position + Vector2(14.0, 0.0), beside.size), HORIZONTAL_ALIGNMENT_LEFT)
        elif two_handed:
            beside.size.y *= 0.5
            Pen.put(self, LaboSkin.control_font(), "両手", 15, CAUTION,
                Rect2(beside.position + Vector2(0.0, beside.size.y), beside.size), HORIZONTAL_ALIGNMENT_LEFT)
        Pen.put(self, LaboSkin.stats_font(), str(count), 18, ACCENT if chosen else SOFT,
            beside, HORIZONTAL_ALIGNMENT_LEFT)
        for i in range(words.size()):
            Pen.put(self, LaboSkin.control_font(), words[i], 18, Color.WHITE if chosen else TEXT,
                Rect2(0.0, size.y - 27.0 - 19.0 * (words.size() - 1 - i), size.x, 23.0))


## 武器のカテゴリを選ぶ大きなボタン。絵・名前・件数。今の武器があるカテゴリには印を付ける。
class KindCard extends Tile:
    const HEIGHT := 112.0
    const ART := 88.0
    var title := ""
    var count := 0
    var icon: Texture2D
    var two_handed := false

    func _draw() -> void:
        draw_style_box(LaboSkin.card_style("selected" if chosen else ("disabled" if muted else "normal")),
            Rect2(Vector2.ZERO, size))
        var fade := MUTED_ALPHA if muted else 1.0
        var art := Rect2(8.0, (size.y - ART) * 0.5, ART, ART)
        if icon != null:
            draw_texture_rect(icon, art, false, Color(1, 1, 1, fade))
        else:
            Pen.glyph(self, "list", art.get_center(), ART * 0.6, Color(ACCENT, fade))
        var beside := Rect2(art.end.x + 10.0, 0.0, size.x - art.end.x - 16.0, 0.0)
        var words := Pen.fold(LaboSkin.control_font(), title, 20, beside.size.x)
        for i in range(words.size()):
            # 1行に入らない名前は折り返し、上へ1行ふやす。
            Pen.put(self, LaboSkin.control_font(), words[i], 20, Color(Color.WHITE if chosen else TEXT, fade),
                Rect2(beside.position.x, 26.0 - 23.0 * (words.size() - 1 - i) + 4.0 * (words.size() - 1), beside.size.x, 30.0),
                HORIZONTAL_ALIGNMENT_LEFT)
        var tally := "%d件" % count
        Pen.put(self, LaboSkin.stats_font(), tally, 18, Color(ACCENT if chosen else SOFT, fade),
            Rect2(beside.position.x, 58.0, beside.size.x, 26.0), HORIZONTAL_ALIGNMENT_LEFT)
        if two_handed:
            var hand := Rect2(beside.position.x + Pen.text_width(LaboSkin.stats_font(), tally, 18) + 10.0,
                60.0, 42.0, 22.0)
            draw_rect(hand, Color("#2a2320"))
            draw_rect(hand, Color(CAUTION, 0.8), false, 1.0)
            Pen.put(self, LaboSkin.equipment_font(), "両手", 15, CAUTION, hand)
        if chosen:
            var worn := Rect2(6.0, 6.0, 62.0, 24.0)
            draw_rect(worn, Color("#a4f1ee"))
            Pen.put(self, LaboSkin.equipment_font(), "装備中", 16, Color("#0d2430"), worn)
        if held:
            draw_rect(Rect2(Vector2.ZERO, size).grow(-3.0), Color(0.62, 0.90, 1.0, 0.18))


## 機体名のボタン。件数は小さく添える。
class Chip extends Tile:
    const TITLE_PX := 20
    const COUNT_PX := 16
    var title := ""
    var count := 0

    func natural_width() -> float:
        return maxf(66.0, Pen.text_width(LaboSkin.control_font(), title, TITLE_PX) + 7.0
            + Pen.text_width(LaboSkin.stats_font(), str(count), COUNT_PX) + 24.0)

    func _draw() -> void:
        draw_plate()
        var name_width := Pen.text_width(LaboSkin.control_font(), title, TITLE_PX)
        var count_width := Pen.text_width(LaboSkin.stats_font(), str(count), COUNT_PX)
        var x := (size.x - name_width - 7.0 - count_width) * 0.5
        Pen.put(self, LaboSkin.control_font(), title, TITLE_PX, Color.WHITE if chosen else TEXT,
            Rect2(x, 0.0, name_width + 4.0, size.y), HORIZONTAL_ALIGNMENT_LEFT)
        Pen.put(self, LaboSkin.stats_font(), str(count), COUNT_PX, ACCENT if chosen else SOFT,
            Rect2(x + name_width + 7.0, 1.0, count_width + 4.0, size.y), HORIZONTAL_ALIGNMENT_LEFT)


## 部位の切替。今の装備の絵と部位名。
class SlotTab extends Tile:
    var title := ""
    var icon: Texture2D
    var flag := ""

    func _draw() -> void:
        draw_plate()
        var side := minf(58.0, size.y - 32.0)
        var art := Rect2((size.x - side) * 0.5, 5.0, side, side)
        if icon != null:
            draw_texture_rect(icon, art, false, Color(1, 1, 1, 0.30 if muted else 1.0))
        if not flag.is_empty():
            var plate := Rect2(art.get_center() - Vector2(24, 12), Vector2(48, 24))
            draw_rect(plate, Color("#2a2320"))
            draw_rect(plate, CAUTION, false, 1.0)
            Pen.put(self, LaboSkin.control_font(), flag, 15, CAUTION, plate)
        Pen.put(self, LaboSkin.control_font(), title, 17, Color.WHITE if chosen else (SOFT if muted else TEXT),
            Rect2(0.0, size.y - 27.0, size.x, 24.0))


## 1つのパーツ。絵・名前・種類・UID。装備中は色だけでなく文字でも示す。
class PartCard extends Tile:
    const NAME_PX := 18
    const ART := 96.0
    const ART_TOP := 12.0
    const TEXT_TOP := ART_TOP + ART + 6.0
    var index := -1
    var item: Dictionary = {}
    var lines := PackedStringArray()
    var icon: Texture2D
    var badge: Texture2D
    var _mark: Control

    static func line_height() -> float:
        return ceilf(LaboSkin.equipment_font().get_height(NAME_PX)) + 2.0

    static func height_for(line_count: int, crafted: bool) -> float:
        return TEXT_TOP + line_height() * line_count + (20.0 if crafted else 0.0) + 14.0

    func show_mark(kind: String) -> void:
        if _mark == null:
            if kind.is_empty():
                return
            _mark = MarkIcon.new()
            add_child(_mark)
            _mark.size = Vector2(26, 26)
        _mark.visible = not kind.is_empty()
        if _mark.visible:
            _mark.set("kind", kind)
            _mark.position = Vector2(size.x - 34.0, ART_TOP + 34.0)

    func _draw() -> void:
        var kind := "selected" if chosen else ("disabled" if muted else "normal")
        draw_style_box(LaboSkin.card_style(kind), Rect2(Vector2.ZERO, size))
        var fade := MUTED_ALPHA if muted else 1.0
        var art := Rect2((size.x - ART) * 0.5, ART_TOP, ART, ART)
        if icon != null:
            draw_texture_rect(icon, art, false, Color(1, 1, 1, fade))
        else:
            draw_rect(art, Color("#1c3a47"))
        if badge != null:
            draw_texture_rect(badge, Rect2(art.end - Vector2(32, 32), Vector2(34, 34)), false)
        var font: Font = LaboSkin.equipment_font()
        var step := line_height()
        var y := TEXT_TOP
        for i in range(lines.size()):
            var tint := TEXT if i < lines.size() - 1 else SOFT.lightened(0.18)
            Pen.put(self, font, lines[i], NAME_PX, Color(tint, fade), Rect2(4.0, y, size.x - 8.0, step))
            y += step
        if not lines.is_empty():
            var last := minf(Pen.text_width(font, lines[lines.size() - 1], NAME_PX), size.x - 16.0)
            draw_rect(Rect2((size.x - last) * 0.5, y, last, 2.0), Color(LaboSkin.NAME_UNDERLINE_COLOR, fade))
        if not str(item.get("uid", "")).is_empty():
            Pen.put(self, LaboSkin.tracked_data_font(), item["uid"], 13, Color(SOFT, fade),
                Rect2(0.0, y + 3.0, size.x, 18.0))
        if bool(item.get("two_handed", false)):
            var hand := Rect2(size.x - 48.0, 6.0, 42.0, 22.0)
            draw_rect(hand, Color("#2a2320"))
            draw_rect(hand, Color(CAUTION, 0.8), false, 1.0)
            Pen.put(self, font, "両手", 15, CAUTION, hand)
        if chosen:
            var worn := Rect2(6.0, 6.0, 62.0, 24.0)
            draw_rect(worn, Color("#a4f1ee"))
            Pen.put(self, font, "装備中", 16, Color("#0d2430"), worn)
        if held:
            draw_rect(Rect2(Vector2.ZERO, size).grow(-3.0), Color(0.62, 0.90, 1.0, 0.18))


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


## シートの上端。部位名・今の装備・件数。操作の結果もここへ出し、指で隠れないようにする。
class SheetHeader extends Control:
    var title := ""
    var detail := ""
    var tally := ""
    var message := ""
    var caution := false

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    func _draw() -> void:
        draw_rect(Rect2(size.x * 0.5 - 34.0, 8.0, 68.0, 5.0), LINE)
        var font: Font = LaboSkin.title_font()
        var row := Rect2(18.0, 16.0, size.x - 36.0, size.y - 20.0)
        Pen.put(self, font, title, 24, TEXT, row, HORIZONTAL_ALIGNMENT_LEFT)
        var x := row.position.x + Pen.text_width(font, title, 24) + 18.0
        var right := Pen.text_width(LaboSkin.stats_font(), tally, 19)
        Pen.put(self, LaboSkin.stats_font(), tally, 19, SOFT, row, HORIZONTAL_ALIGNMENT_RIGHT)
        var rest := Rect2(x, row.position.y, row.end.x - right - 14.0 - x, row.size.y)
        if message.is_empty():
            Pen.put(self, LaboSkin.ui_font(), detail, 18, SOFT, rest, HORIZONTAL_ALIGNMENT_LEFT)
        else:
            Pen.put(self, font, message, 18, CAUTION if caution else Color("#a4f1ee"), rest,
                HORIZONTAL_ALIGNMENT_LEFT)
        draw_rect(Rect2(14.0, size.y - 2.0, size.x - 28.0, 1.0), LINE)


## 部位を開いた時の装備と比べ、変わった性能だけを出す。増減は形でも示す。
class ChangePanel extends Control:
    const ROW := 34.0
    const TOP := 40.0
    var rows: Array[Dictionary] = []
    var columns := 1

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    func natural_height() -> float:
        return TOP + maxf(1.0, ceilf(float(rows.size()) / columns)) * ROW + 8.0

    func _draw() -> void:
        draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.10, 0.135, 0.90))
        draw_rect(Rect2(Vector2.ZERO, size), LINE, false, 1.0)
        Pen.put(self, LaboSkin.title_font(), "変更前との差", 17, SOFT,
            Rect2(12.0, 5.0, size.x - 24.0, 28.0), HORIZONTAL_ALIGNMENT_LEFT)
        draw_rect(Rect2(10.0, TOP - 6.0, size.x - 20.0, 1.0), Color(LINE, 0.7))
        if rows.is_empty():
            Pen.put(self, LaboSkin.ui_font(), "性能の差はありません", 18, TEXT,
                Rect2(12.0, TOP, size.x - 24.0, ROW), HORIZONTAL_ALIGNMENT_LEFT)
        var width := (size.x - 24.0 - 20.0 * (columns - 1)) / columns
        for i in range(rows.size()):
            var at := Vector2(12.0 + (i % columns) * (width + 20.0), TOP + floori(float(i) / columns) * ROW)
            var row: Dictionary = rows[i]
            Pen.put(self, LaboSkin.stats_font(), row["label"], 18, TEXT,
                Rect2(at, Vector2(width, ROW)), HORIZONTAL_ALIGNMENT_LEFT)
            var tint: Color = row["tint"]
            var used := Pen.text_width(LaboSkin.stats_font(), row["change"], 20)
            Pen.put(self, LaboSkin.stats_font(), row["change"], 20, tint,
                Rect2(at, Vector2(width, ROW)), HORIZONTAL_ALIGNMENT_RIGHT)
            Pen.glyph(self, "up" if row["up"] else "down",
                at + Vector2(width - used - 12.0, ROW * 0.5), 15.0, tint)
            used += 32.0
            Pen.put(self, LaboSkin.stats_font(), row["now"], 17, SOFT,
                Rect2(at, Vector2(width - used, ROW)), HORIZONTAL_ALIGNMENT_RIGHT)


## コンボセットの画面で、武器種を選ぶボタン。
class GroupTab extends Tile:
    var lines: Array = []
    var icon: Texture2D
    var worn := false # いま装備している武器の種類

    func _draw() -> void:
        draw_plate()
        var side := size.y - 46.0
        if icon != null:
            draw_texture_rect(icon, Rect2((size.x - side) * 0.5, 4.0, side, side), false)
        var top := size.y - 41.0 + (38.0 - 18.0 * lines.size()) * 0.5
        for i in range(lines.size()):
            Pen.put(self, LaboSkin.control_font(), lines[i], 17, Color.WHITE if chosen else TEXT,
                Rect2(0.0, top + 18.0 * i, size.x, 18.0))
        if worn:
            draw_rect(Rect2(6.0, 5.0, 12.0, 12.0), Color("#a4f1ee"))


## コンボセット1つ。見本の動き、名前、段数、説明、入力ごとの技。
class ComboCard extends Tile:
    const ART := 136.0
    const LEFT := ART + 26.0
    const NOTE_PX := 18
    const MOVE_PX := 17
    var title := ""
    var steps := ""
    var note := PackedStringArray()
    var moves: Array = [] # 1行ごとに [[入力, 技], …]
    var film: Texture2D
    var grid := Vector2i.ONE # [コマ数, 1行のコマ数]
    var frame := 0:
        set(value):
            if frame != value:
                frame = value
                queue_redraw()

    static func height_for(note_lines: int, move_lines: int) -> float:
        return maxf(ART + 16.0, 52.0 + 24.0 * note_lines + 25.0 * move_lines + 12.0)

    func _draw() -> void:
        draw_style_box(LaboSkin.card_style("selected" if chosen else "normal"), Rect2(Vector2.ZERO, size))
        var art := Rect2(8.0, (size.y - ART) * 0.5, ART, ART)
        if film != null:
            var cell := film.get_width() / float(grid.y)
            draw_texture_rect_region(film, art, Rect2(Vector2(frame % grid.y, floori(float(frame) / grid.y)) * cell, Vector2.ONE * cell))
        else:
            draw_rect(art, Color("#1c3a47"))
            Pen.glyph(self, "combo", art.get_center(), 60.0, Color(ACCENT, 0.5))
        draw_rect(art, LINE, false, 1.0)
        var font: Font = LaboSkin.title_font()
        Pen.put(self, font, title, 26, Color.WHITE if chosen else TEXT, Rect2(LEFT, 12.0, size.x - LEFT, 34.0), HORIZONTAL_ALIGNMENT_LEFT)
        var x := LEFT + Pen.text_width(font, title, 26) + 16.0
        Pen.put(self, LaboSkin.stats_font(), steps, 19, ACCENT, Rect2(x, 14.0, 140.0, 32.0), HORIZONTAL_ALIGNMENT_LEFT)
        if chosen:
            var mark := Rect2(size.x - 78.0, 14.0, 66.0, 28.0)
            draw_rect(mark, Color("#a4f1ee"))
            Pen.put(self, LaboSkin.equipment_font(), "使用中", 18, Color("#0d2430"), mark)
        var y := 50.0
        for line in note:
            Pen.put(self, LaboSkin.ui_font(), line, NOTE_PX, TEXT, Rect2(LEFT, y, size.x - LEFT, 24.0), HORIZONTAL_ALIGNMENT_LEFT)
            y += 24.0
        y += 2.0
        for row: Array in moves:
            x = LEFT
            for move: Array in row:
                var key_width := Pen.text_width(LaboSkin.control_font(), move[0], MOVE_PX - 1) + 14.0
                draw_rect(Rect2(x, y + 1.0, key_width, 22.0), Color("#1c3a47"))
                Pen.put(self, LaboSkin.control_font(), move[0], MOVE_PX - 1, ACCENT, Rect2(x, y + 1.0, key_width, 22.0))
                x += key_width + 7.0
                var said := Pen.text_width(LaboSkin.ui_font(), move[1], MOVE_PX)
                Pen.put(self, LaboSkin.ui_font(), move[1], MOVE_PX, SOFT, Rect2(x, y, said + 4.0, 24.0), HORIZONTAL_ALIGNMENT_LEFT)
                x += said + 18.0
            y += 25.0
        if held:
            draw_rect(Rect2(Vector2.ZERO, size).grow(-3.0), Color(0.62, 0.90, 1.0, 0.18))
