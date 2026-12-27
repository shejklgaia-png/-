extends RefCounted
## 起動画面の部品。色・書体・枠は sera_labo_round_skin.gd（ゲーム共通のUI規定）から取る。
## 押す物の高さは、どれも 100 以上（720×1280 の画面で約52dp）にする。
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const TEXT := Color("#e2eef2")
const SOFT := Color("#a9c2cd")
const ACCENT := Color("#9fd7e6")
const LINE := Color("#55798a")
const FLOOR := Color("#0a1620")


## 文字を置く・場所を決める
class Kit:
    static func words(parent: Control, text: String, font: Font, px: int, tint: Color) -> Label:
        var label := Label.new()
        label.text = text
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        label.add_theme_font_override("font", font)
        label.add_theme_font_size_override("font_size", px)
        label.add_theme_color_override("font_color", tint)
        parent.add_child(label)
        return label


    static func fit(node: Control, area: Rect2) -> void:
        node.position = area.position
        node.size = area.size


## 大きなボタン。kind は normal・main・danger。
class Tile extends Button:
    var title: Label
    var note: Label

    func _init(caption: String, px: int, small := "", kind := "normal") -> void:
        var rest: StyleBox = LaboSkin.card_style("selected" if kind == "main" else "normal")
        var held: StyleBox = LaboSkin.card_style("hover" if kind == "main" else "pressed")
        if kind == "danger":
            rest = LaboSkin.terminal_segment_style("destructive")
        for state in ["normal", "hover"]:
            add_theme_stylebox_override(state, rest)
        for state in ["pressed", "hover_pressed"]:
            add_theme_stylebox_override(state, held)
        var ring := StyleBoxFlat.new()
        ring.draw_center = false
        ring.border_color = ACCENT
        ring.set_border_width_all(2)
        add_theme_stylebox_override("focus", ring)
        title = Kit.words(self, caption, LaboSkin.control_font(), px, TEXT)
        title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        if not small.is_empty():
            note = Kit.words(self, small, LaboSkin.ui_font(), 20, SOFT)
            note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        resized.connect(_lay)
        ready.connect(_lay)

    func _lay() -> void:
        if note == null:
            Kit.fit(title, Rect2(Vector2.ZERO, size))
            return
        var high := title.get_minimum_size().y
        var low := note.get_minimum_size().y
        var y := (size.y - high - low - 4.0) * 0.5
        Kit.fit(title, Rect2(0.0, y, size.x, high))
        Kit.fit(note, Rect2(0.0, y + high + 4.0, size.x, low))


## 青灰の格子。どの画面サイズでも1回だけ描く。
class Backdrop extends Control:
    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    func _draw() -> void:
        draw_rect(Rect2(Vector2.ZERO, size), Color("#1b303e"))
        var x := fmod(size.x * 0.5, 60.0)
        while x < size.x:
            draw_line(Vector2(x, 0.0), Vector2(x, size.y), Color("#24404f"), 1.0)
            x += 60.0
        var y := 40.0
        while y < size.y:
            draw_line(Vector2(0.0, y), Vector2(size.x, y), Color("#24404f"), 1.0)
            y += 60.0


## 確認の板。画面の下側に、大きな2つのボタンで出す。
class Prompt extends ColorRect:
    signal answered(yes: bool)
    const GUARD_MS := 300   # 直前のタップの続きで、答えてしまわないための間
    var _panel := Panel.new()
    var _text: Label
    var _no: Tile
    var _yes: Tile
    var _born := Time.get_ticks_msec()

    func _init(message: String, yes: String, no: String, danger: bool) -> void:
        color = Color(0.02, 0.05, 0.08, 0.78)
        z_index = 50
        mouse_filter = Control.MOUSE_FILTER_STOP
        set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _panel.add_theme_stylebox_override("panel", LaboSkin.panel_style())
        add_child(_panel)
        _text = Kit.words(_panel, message, LaboSkin.ui_font(), 27, TEXT)
        _text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        _text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
        _no = Tile.new(no, 28)
        _yes = Tile.new(yes, 28, "", "danger" if danger else "main")
        for button: Tile in [_no, _yes]:
            _panel.add_child(button)
            button.pressed.connect(answer.bind(button == _yes))
        resized.connect(_lay)

    func answer(yes: bool) -> void:
        if is_queued_for_deletion() or Time.get_ticks_msec() - _born < GUARD_MS:
            return
        queue_free()
        answered.emit(yes)

    func _lay() -> void:
        var wide := minf(size.x - 40.0, 660.0)
        Kit.fit(_panel, Rect2((size.x - wide) * 0.5, size.y - 400.0, wide, 364.0))
        Kit.fit(_text, Rect2(28.0, 20.0, wide - 56.0, 184.0))
        var half := (wide - 40.0 - 14.0) * 0.5
        Kit.fit(_no, Rect2(20.0, 220.0, half, 124.0))
        Kit.fit(_yes, Rect2(34.0 + half, 220.0, half, 124.0))
