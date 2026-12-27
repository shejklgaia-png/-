extends RefCounted
## カスタマイズ画面で使う部品の見た目。
## どれも状態が変わった時だけ描き直すので、一覧を流している間は位置しか動かない。
## タッチは枠（sera_customize_sheet.gd）がまとめて受け、押されている部品へ held を渡す。
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const MarkIcon = preload("res://scripts/sera_mark_icon.gd")

const TEXT := Color("#e2eef2")
const SOFT := Color("#a9c2cd")
const ACCENT := Color("#9fd7e6")
const CAUTION := Color("#ffc376")
const LINE := Color("#55798a")
const PICK := Color("#8ff0ee") # 選んでいるものの面
const DARK := Color("#0d2430") # PICK や明るい面に載せる文字
const FLOOR := Color("#0a1620") # 一覧の地
const DESK := Color("#0e1c26") # 親指で押すボタンが並ぶ所の地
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

    ## 名前は縮めも省略もせず、幅で折り返す。空白や、決めた語の前があればそこで切る。
    static func fold(font: Font, text: String, px: int, width: float) -> PackedStringArray:
        if text_width(font, text, px) <= width:
            return PackedStringArray([text])
        for word in ["ブレード", "・", "ナックル", "ソード"]:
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

    ## 角の小さな札（装備中・両手・部位名など）。使った幅を返す。
    static func tag(canvas: CanvasItem, text: String, at: Vector2, face := PICK, tint := DARK, px := 16) -> float:
        var font: Font = LaboSkin.equipment_font()
        var area := Rect2(at, Vector2(text_width(font, text, px) + 12.0, px + 9.0))
        canvas.draw_rect(area, face)
        put(canvas, font, text, px, tint, area)
        return area.size.x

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
            "back":
                canvas.draw_polyline(PackedVector2Array([center + Vector2(3.5, -8.0) * unit,
                    center + Vector2(-4.5, 0.0) * unit, center + Vector2(3.5, 8.0) * unit]), tint, pen * 1.15, true)
            "next":
                canvas.draw_polyline(PackedVector2Array([center + Vector2(-3.5, -8.0) * unit,
                    center + Vector2(4.5, 0.0) * unit, center + Vector2(-3.5, 8.0) * unit]), tint, pen * 1.15, true)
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
            "stats": # 性能
                for i in range(3):
                    canvas.draw_rect(Rect2(center + Vector2(-9.0 + 7.0 * i, [1.0, -8.0, -3.0][i]) * unit,
                        Vector2(4.5, [8.0, 17.0, 12.0][i]) * unit), tint)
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
        if chosen:
            draw_style_box(_picked(), Rect2(Vector2.ZERO, size))
        else:
            draw_style_box(LaboSkin.terminal_segment_style("disabled" if muted else "normal"),
                Rect2(Vector2.ZERO, size))
        draw_held()

    func draw_held() -> void:
        if held:
            draw_rect(Rect2(Vector2.ZERO, size).grow(-2.0), Color(0.62, 0.90, 1.0, 0.24))

    ## 面に載せる文字の色
    func ink(base := TEXT) -> Color:
        return DARK if chosen else (Color(base, MUTED_ALPHA) if muted else base)

    static var _face: StyleBoxFlat

    static func _picked() -> StyleBoxFlat:
        if _face == null:
            _face = StyleBoxFlat.new()
            _face.bg_color = PICK
            _face.set_corner_radius_all(3)
        return _face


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
        var tint := ink()
        var mark := ink(ACCENT)
        var font: Font = LaboSkin.control_font()
        if icon.is_empty():
            Pen.put(self, font, title, 21, tint, Rect2(Vector2.ZERO, size))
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


## 下の列のボタン（機体・武器・自分の機体・塗装・コンボ）。絵か印の下に名前を置く。
class Tab extends Tile:
    var icon := ""
    var title := ""
    var art: Texture2D

    func _draw() -> void:
        draw_plate()
        if title.is_empty():
            Pen.glyph(self, icon, size * 0.5, 34.0, ink(ACCENT))
            return
        var words := Rect2(0.0, size.y - 32.0, size.x, 26.0)
        if art != null:
            Pen.picture(self, art, Rect2(4.0, 4.0, size.x - 8.0, size.y - 36.0))
        else:
            Pen.glyph(self, icon, Vector2(size.x * 0.5, (size.y - 28.0) * 0.5), 34.0, ink())
        Pen.put(self, LaboSkin.control_font(), title, 18, ink(), words)


## 棚へ飛ぶボタン。絵があれば上に置く。
class Shelf extends Tile:
    var title := "":
        set(value):
            title = value
            queue_redraw()
    var art: Texture2D
    var worn := false # 今の装備がこの棚にある

    func _draw() -> void:
        draw_plate()
        var lines := Pen.fold(LaboSkin.control_font(), title, 18, size.x - 6.0)
        var words := 20.0 * lines.size()
        var y := (size.y - words) * 0.5
        if art != null:
            y = size.y - words - 5.0
            Pen.picture(self, art, Rect2(4.0, 3.0, size.x - 8.0, y - 4.0), Color(1, 1, 1, MUTED_ALPHA if muted else 1.0))
        for i in range(lines.size()):
            Pen.put(self, LaboSkin.control_font(), lines[i], 18, ink(), Rect2(0.0, y + 20.0 * i, size.x, 20.0))
        if worn:
            draw_rect(Rect2(5.0, 5.0, 11.0, 11.0), DARK if chosen else PICK)


## 機体1つ。頭から腿までの姿と名前。使っている部位の名前を上に載せる。
class MachineCard extends Tile:
    var item: Dictionary = {}
    var art: Texture2D
    var tint := Color("#b3c6d2")
    var got: Array[String] = []
    var shot := true # 専用に撮った絵。まだ無い機体は、部位の絵で代える

    func _draw() -> void:
        var area := Rect2(Vector2.ZERO, size)
        draw_rect(area, tint)
        if art != null and shot:
            draw_texture_rect(art, area, false)
        elif art != null:
            Pen.picture(self, art, area.grow_individual(-8.0, -30.0, -8.0, -40.0))
        else:
            Pen.glyph(self, "machines", size * 0.42, 54.0, Color(DARK, 0.25))
        var lines := Pen.fold(LaboSkin.title_font(), item["name"], 21, size.x - 12.0)
        var top := size.y - 26.0 * lines.size() - 8.0
        var clear := Color(DARK, 0.0)
        var deep := Color("#102a36", 0.92)
        draw_polygon(PackedVector2Array([Vector2(0.0, top - 26.0), Vector2(size.x, top - 26.0),
            Vector2(size.x, top + 4.0), Vector2(0.0, top + 4.0)]), PackedColorArray([clear, clear, deep, deep]))
        draw_rect(Rect2(0.0, top + 4.0, size.x, size.y - top - 4.0), deep)
        for i in range(lines.size()):
            Pen.put(self, LaboSkin.title_font(), lines[i], 21, Color.WHITE, Rect2(0.0, top + 26.0 * i, size.x, 28.0))
        if not got.is_empty():
            draw_rect(area.grow(-2.5), PICK, false, 5.0)
            var at := Vector2(7.0, 7.0)
            for title in got:
                var width := Pen.text_width(LaboSkin.equipment_font(), title, 16) + 12.0
                if at.x + width > size.x - 6.0 and at.x > 7.0:
                    at = Vector2(7.0, at.y + 28.0)
                at.x += Pen.tag(self, title, at) + 3.0
        draw_held()


## 武器・盾・単品・倉庫の装備1つ。絵、名前、種類、UID。
class PartCard extends Tile:
    const NAME_PX := 19
    const ART_TOP := 10.0
    var item: Dictionary = {}
    var lines := PackedStringArray()
    var art: Texture2D
    var tint := Color("#b3c6d2")
    var _mark: Control

    static func height_for(width: float, line_count: int, crafted: bool) -> float:
        return width * 0.70 + ART_TOP + 25.0 * line_count + (19.0 if crafted else 0.0) + 10.0

    func show_mark(kind: String) -> void:
        if _mark == null:
            if kind.is_empty():
                return
            _mark = MarkIcon.new()
            add_child(_mark)
            _mark.size = Vector2(28, 28)
        _mark.visible = not kind.is_empty()
        if _mark.visible:
            _mark.set("kind", kind)
            _mark.position = Vector2(size.x - 36.0, 36.0)

    func _draw() -> void:
        var fade := MUTED_ALPHA if muted else 1.0
        var area := Rect2(Vector2.ZERO, size)
        draw_rect(area, FLOOR)
        draw_rect(area, Color(tint.lightened(0.45) if chosen else tint, fade))
        var room := Rect2(6.0, ART_TOP, size.x - 12.0, size.x * 0.70)
        if art != null:
            Pen.picture(self, art, room, Color(1, 1, 1, fade))
        else:
            Pen.glyph(self, "sword", room.get_center(), 48.0, Color(DARK, 0.2))
        var y := room.end.y + 1.0
        for i in range(lines.size()):
            var last := i == lines.size() - 1 and lines.size() > 1
            Pen.put(self, LaboSkin.equipment_font(), lines[i], 16 if last else NAME_PX,
                Color(DARK, 0.72 if last else 1.0), Rect2(3.0, y, size.x - 6.0, 25.0))
            y += 25.0
        if not str(item.get("uid", "")).is_empty():
            Pen.put(self, LaboSkin.tracked_data_font(), item["uid"], 14, Color(DARK, 0.7), Rect2(0.0, y - 2.0, size.x, 18.0))
        if bool(item.get("two_handed", false)):
            Pen.tag(self, "両手", Vector2(size.x - 50.0, 6.0), Color("#2a2320"), CAUTION)
        if chosen:
            draw_rect(area.grow(-2.5), PICK, false, 5.0)
            Pen.tag(self, "装備中", Vector2(6.0, 6.0))
        draw_held()


## もらう部位のボタン。絵の下に部位名。
class Give extends Tile:
    var title := ""
    var art: Texture2D

    func _draw() -> void:
        draw_plate()
        var words := Rect2(0.0, size.y - 36.0, size.x, 30.0)
        if art != null:
            Pen.picture(self, art, Rect2(8.0, 6.0, size.x - 16.0, size.y - 44.0))
        else:
            Pen.put(self, LaboSkin.control_font(), "なし", 19, ink(SOFT), Rect2(0.0, 0.0, size.x, size.y - 34.0))
        Pen.put(self, LaboSkin.control_font(), title, 18, ink(), words)


## 自分の機体の1か所。絵、部位、今の装備。名前は折り返し、縮めない。
class Slot extends Tile:
    var title := ""
    var words := ""
    var icon := ""
    var art: Texture2D

    func _draw() -> void:
        draw_plate()
        var font: Font = LaboSkin.equipment_font()
        var lines := Pen.fold(font, words, 18, size.x - 8.0)
        var y := size.y - 22.0 * lines.size() - 7.0
        var room := Rect2(6.0, 5.0, size.x - 12.0, y - 28.0)
        if art != null:
            Pen.picture(self, art, room)
        elif not icon.is_empty():
            Pen.glyph(self, icon, room.get_center(), minf(44.0, room.size.y), ink(ACCENT))
        Pen.put(self, LaboSkin.control_font(), title, 16, ink(SOFT), Rect2(0.0, y - 22.0, size.x, 21.0))
        for i in range(lines.size()):
            Pen.put(self, font, lines[i], 18, ink(), Rect2(0.0, y + 22.0 * i, size.x, 22.0))


## 最後の変更の文と、性能の差。増減は、色だけでなく形でも示す。
class Note extends Control:
    const PX := 19
    var text := ""
    var caution := false
    var rows: Array[Dictionary] = []

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    func say(words: String, warn: bool, changes: Array[Dictionary]) -> void:
        text = words
        caution = warn
        rows = changes
        queue_redraw()

    func _draw() -> void:
        var font: Font = LaboSkin.ui_font()
        var lines := _sentences(font)
        var stats := _flow()
        while lines.size() + stats.size() > maxi(1, floori(size.y / 24.0)) and stats.size() > 1:
            stats.pop_back()
        var step := minf(27.0, size.y / maxf(1.0, lines.size() + stats.size()))
        var y := (size.y - step * (lines.size() + stats.size())) * 0.5
        for line in lines:
            Pen.put(self, font, line, PX, CAUTION if caution else TEXT, Rect2(0.0, y, size.x, step), HORIZONTAL_ALIGNMENT_LEFT)
            y += step
        for line: Array in stats:
            for entry: Array in line: # [行, x, 名前の幅]
                var row: Dictionary = entry[0]
                Pen.put(self, LaboSkin.stats_font(), row["label"], 17, SOFT, Rect2(entry[1], y, 200.0, step), HORIZONTAL_ALIGNMENT_LEFT)
                Pen.glyph(self, "up" if row["up"] else "down", Vector2(entry[1] + entry[2] + 11.0, y + step * 0.5), 13.0, row["tint"])
                Pen.put(self, LaboSkin.stats_font(), row["change"], 18, row["tint"],
                    Rect2(entry[1] + entry[2] + 22.0, y, 120.0, step), HORIZONTAL_ALIGNMENT_LEFT)
            y += step

    ## 文の切れ目で折り返す。1文が長すぎる時だけ、途中で折り返す。
    func _sentences(font: Font) -> PackedStringArray:
        var lines := PackedStringArray()
        var line := ""
        for sentence in text.replace("。", "。\n").split("\n", false):
            if not line.is_empty() and Pen.text_width(font, line + sentence, PX) > size.x:
                lines.append_array(Pen.lines_of(font, line, PX, size.x))
                line = ""
            line += sentence
        lines.append_array(Pen.lines_of(font, line, PX, size.x))
        return lines

    ## 入るだけ1行に並べ、残りは次の行へ送る。
    func _flow() -> Array:
        var lines: Array = []
        var x := INF
        for row in rows:
            var name_width := Pen.text_width(LaboSkin.stats_font(), row["label"], 17)
            var need := name_width + 22.0 + Pen.text_width(LaboSkin.stats_font(), row["change"], 18)
            if x + need > size.x:
                lines.append([])
                x = 0.0
            lines.back().append([row, x, name_width])
            x += need + 16.0
        return lines


## 性能の表。3列。身体の性能と武器の性能を線で分ける。
class StatTable extends Control:
    const ROW := 33.0
    const COLUMNS := 3
    var rows: Array[Dictionary] = []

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
                Pen.put(self, LaboSkin.stats_font(), number, 19, TEXT, area, HORIZONTAL_ALIGNMENT_RIGHT)
            y += ceilf(float(group.size()) / COLUMNS) * ROW + 2.0


## 上下に流す一覧。見えている所のカードだけを使い回し、流している間に作り直さない。
class Reel extends Control:
    var make := Callable() # 種類 → 新しいカード
    var bind := Callable() # (カード, 品目) を結び付ける
    var release := Callable() # 見えなくなったカード
    var canvas: Control
    var spots: Array[Dictionary] = [] # {"kind", "item", "area"}
    var content := 0.0
    var scroll := 0.0
    var speed := 0.0
    var _cards: Dictionary = {} # 種類 → カードの配列
    var _fixed: Array[Control] = []
    var _rail: ColorRect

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
        spots.clear()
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
        spots.append({"kind": kind, "item": item, "area": area})

    func finish(height: float) -> void:
        content = height
        scroll_to(scroll)

    func scroll_to(value: float) -> void:
        var limit := maxf(0.0, content - size.y)
        scroll = clampf(value, 0.0, limit)
        if scroll != value:
            speed = 0.0
        canvas.position.y = roundf(-scroll)
        var wanted: Dictionary = {}
        for i in range(spots.size()):
            var area: Rect2 = spots[i]["area"]
            if area.end.y > scroll - 80.0 and area.position.y < scroll + size.y + 80.0:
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
        _rail.visible = content > size.y + 1.0
        _rail.size = Vector2(4.0, maxf(40.0, size.y * size.y / maxf(1.0, content)))
        _rail.position = Vector2(size.x - 5.0, (size.y - _rail.size.y) * scroll / maxf(1.0, limit))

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


## コンボセットの画面で、武器種を選ぶボタン。
class GroupTab extends Tile:
    var lines: Array = []
    var art: Texture2D
    var worn := false # いま装備している武器の種類

    func _draw() -> void:
        draw_plate()
        var side := size.y - 46.0
        if art != null:
            draw_texture_rect(art, Rect2((size.x - side) * 0.5, 4.0, side, side), false)
        var top := size.y - 41.0 + (38.0 - 18.0 * lines.size()) * 0.5
        for i in range(lines.size()):
            Pen.put(self, LaboSkin.control_font(), lines[i], 17, ink(), Rect2(0.0, top + 18.0 * i, size.x, 18.0))
        if worn:
            draw_rect(Rect2(5.0, 5.0, 11.0, 11.0), DARK if chosen else PICK)


## コンボセット1つ。見本の動き、名前、段数、説明、入力ごとの技。
class ComboCard extends Tile:
    const ART := 180.0
    const LEFT := ART + 24.0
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
            draw_rect(mark, PICK)
            Pen.put(self, LaboSkin.equipment_font(), "使用中", 18, DARK, mark)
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
