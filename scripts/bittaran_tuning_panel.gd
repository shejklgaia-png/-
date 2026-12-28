extends Control
## ビットタラン戦の「調整」画面。開いている間は戦闘を止める。
## タッチからマウスへの変換を切ってあるので、_input で指を直接読む。横へ動かすとつまみ、縦へ動かすと一覧。
signal restart_requested
signal closed
const Tuning = preload("res://scripts/bittaran_tuning.gd")
const Look = preload("res://scripts/sera_labo_round_skin.gd")
const BACK := Color(0.043, 0.082, 0.110, 0.97)
const INK := Color("#e6f3fa")
const SUB := Color("#9db8c6")
const CYAN := Color("#7fdcff")
const AMBER := Color("#ffb84d")
const LINE := Color("#223844")
const EDGE := 28.0
const ROW := 122.0
const GROUP := 66.0
const HEAD := 262.0
const DECIDE := 10.0
var last_fight := ""
var _scroll := 0.0
var _speed := 0.0
var _finger := -1 # タッチの番号。マウスは100
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _mode := "" # 押した直後は空。"scroll" か "slide"
var _held: Array = []
var _held_from := 0.0
var _note := ""


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hide()


func open() -> void:
    _note = ""
    _speed = 0.0
    _finger = -1
    _scroll = 0.0
    _mode = ""
    show()
    get_tree().paused = true
    queue_redraw()


func close() -> void:
    if not visible:
        return
    hide()
    get_tree().paused = false
    Tuning.save()
    closed.emit()


func _exit_tree() -> void:
    if visible:
        get_tree().paused = false


# ---- 並び
func _buttons() -> Dictionary:
    var w := size.x - EDGE * 2.0
    var half := (w - 12.0) * 0.5
    return {
        "on": Rect2(EDGE, 92.0, half + 6.0, 64.0), "off": Rect2(EDGE + half + 6.0, 92.0, half + 6.0, 64.0),
        "restart": Rect2(EDGE, 172.0, half, 70.0), "close": Rect2(EDGE + half + 12.0, 172.0, half, 70.0),
        "reset": Rect2(EDGE, _end() + 26.0, half, 70.0), "copy": Rect2(EDGE + half + 12.0, _end() + 26.0, half, 70.0)}


## 一覧の中身。[種類, 上端の位置, 中身]。位置は画面の上から。
func _rows() -> Array:
    var out: Array = []
    var y := HEAD + 8.0 - _scroll
    for group in Tuning.ITEMS:
        out.append(["group", y, group[0]])
        y += GROUP
        for item in group[1]:
            out.append(["item", y, item])
            y += ROW
    return out


func _end() -> float:
    var last: Array = _rows()[-1]
    return float(last[1]) + ROW


func _limit() -> float:
    return maxf(0.0, _end() + _scroll + 170.0 - size.y)


func _track(top: float) -> Rect2:
    return Rect2(EDGE + 14.0, top + 58.0, size.x - EDGE * 2.0 - 28.0, 8.0)


# ---- 指
func _input(event: InputEvent) -> void:
    if not visible:
        return
    get_viewport().set_input_as_handled()
    if event is InputEventScreenTouch:
        if event.pressed and _finger < 0:
            _press(event.index, event.position)
        elif not event.pressed and event.index == _finger:
            _release(event.position)
    elif event is InputEventScreenDrag and event.index == _finger:
        _drag(event.position, event.relative.y)
    elif event is InputEventMouseButton and not OS.has_feature("mobile"):
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed and _finger < 0:
                _press(100, event.position)
            elif not event.pressed and _finger == 100:
                _release(event.position)
        elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
            _move_list(-90.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 90.0)
    elif event is InputEventMouseMotion and _finger == 100:
        _drag(event.position, event.relative.y)


func _press(id: int, where: Vector2) -> void:
    _finger = id
    _from = where
    _at = where
    _mode = ""
    _speed = 0.0
    _held = []
    if where.y > HEAD and Tuning.on:
        for row in _rows():
            if row[0] == "item" and where.y >= row[1] + 26.0 and where.y < row[1] + 92.0:
                _held = row[2]
                _held_from = Tuning.value(_held[0])
    queue_redraw()


func _drag(where: Vector2, down: float) -> void:
    _at = where
    var moved := where - _from
    if _mode == "" and moved.length() > DECIDE:
        _mode = "slide" if not _held.is_empty() and absf(moved.x) > absf(moved.y) else "scroll"
        if _mode == "slide":
            _from.x = where.x
    if _mode == "slide":
        var track := _track(0.0)
        var to: float = _held_from + (where.x - _from.x) / track.size.x * (float(_held[3]) - float(_held[2]))
        Tuning.put(_held[0], clampf(snappedf(to, _held[4]), _held[2], _held[3]))
        queue_redraw()
    elif _mode == "scroll" and _from.y > HEAD:
        _move_list(-down)
        _speed = lerpf(_speed, -down * 60.0, 0.5)


func _release(where: Vector2) -> void:
    _finger = -1
    if _mode == "slide":
        Tuning.save()
        _speed = 0.0
    elif _mode == "":
        _tap(where)
    _mode = ""
    _held = []
    queue_redraw()


func _tap(where: Vector2) -> void:
    var buttons := _buttons()
    for key in buttons:
        if (buttons[key] as Rect2).has_point(where) and (where.y <= HEAD or key in ["reset", "copy"]):
            _pressed(key)
            return
    # つまみの線を軽く押したら、その方向へ1刻みだけ動く。
    if not _held.is_empty():
        var track := _track(0.0)
        var ratio := inverse_lerp(float(_held[2]), float(_held[3]), Tuning.value(_held[0]))
        var side := signf(where.x - (track.position.x + track.size.x * ratio))
        Tuning.put(_held[0], clampf(snappedf(Tuning.value(_held[0]) + side * _held[4], _held[4]), _held[2], _held[3]))
        Tuning.save()


func _pressed(key: String) -> void:
    match key:
        "on", "off":
            Tuning.on = key == "on"
            Tuning.save()
        "restart":
            close()
            restart_requested.emit()
        "close":
            close()
        "reset":
            Tuning.reset()
            Tuning.save()
            _note = "初期値に戻しました。"
        "copy":
            DisplayServer.clipboard_set(Tuning.as_text() + ("\n" + last_fight if last_fight != "" else ""))
            _note = "コピーしました。"


func _move_list(by: float) -> void:
    _scroll = clampf(_scroll + by, 0.0, _limit())
    queue_redraw()


func _process(delta: float) -> void:
    if visible and _finger < 0 and absf(_speed) > 12.0:
        _speed *= exp(-4.0 * delta)
        _move_list(_speed * delta)


# ---- 絵
func _text(font: Font, at: Vector2, words: String, px: int, color: Color, width: float = -1.0,
        align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
    draw_string(font, at, words, align, width, px, color)


func _button(rect: Rect2, words: String, picked: bool, main: bool = false) -> void:
    draw_style_box(Look.terminal_segment_style("selected" if picked else "normal"), rect)
    var font: Font = Look.control_font()
    _text(font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + 9.0), words, 25,
        CYAN if picked or main else INK, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw() -> void:
    var font: Font = Look.control_font()
    var small: Font = Look.ui_font()
    var wide := size.x - EDGE * 2.0
    draw_rect(Rect2(Vector2.ZERO, size), BACK)
    var live: float = 1.0 if Tuning.on else 0.35
    for row in _rows():
        var y: float = row[1]
        if y > size.y or y + ROW < HEAD:
            continue
        if row[0] == "group":
            _text(font, Vector2(EDGE, y + 46.0), row[2], 27, Color(CYAN, live))
            continue
        var item: Array = row[2]
        var now := Tuning.value(item[0])
        var changed := not is_equal_approx(now, Tuning.default_of(item[0]))
        _text(font, Vector2(EDGE, y + 32.0), item[1], 25, Color(INK, live))
        _text(font, Vector2(EDGE, y + 32.0), Tuning.shown(item), 25, Color(AMBER if changed else CYAN, live), wide, HORIZONTAL_ALIGNMENT_RIGHT)
        var track := _track(y)
        var part := inverse_lerp(float(item[2]), float(item[3]), now)
        draw_rect(track, Color(LINE, live))
        draw_rect(Rect2(track.position, Vector2(track.size.x * part, track.size.y)), Color(CYAN, live * 0.8))
        # 初期値の位置
        var home := track.position.x + track.size.x * inverse_lerp(float(item[2]), float(item[3]), Tuning.default_of(item[0]))
        draw_rect(Rect2(home - 1.5, track.position.y - 7.0, 3.0, 22.0), Color(SUB, live * 0.7))
        draw_circle(Vector2(track.position.x + track.size.x * part, track.get_center().y), 17.0 if _held == item else 14.0,
            Color(AMBER if changed else CYAN, 1.0) if Tuning.on else Color("#46606d"))
        _text(small, Vector2(EDGE, y + 104.0), item[6], 20, Color(SUB, live), wide)
        draw_rect(Rect2(EDGE, y + ROW - 2.0, wide, 1.0), LINE)
    var buttons := _buttons()
    _button(buttons["reset"], "初期値に戻す", false)
    _button(buttons["copy"], "値をコピー", false)
    if _note != "":
        _text(small, Vector2(EDGE, _end() + 132.0), _note, 22, SUB, wide)
    # 上の帯は、一覧の上に重ねて描く
    draw_rect(Rect2(0.0, 0.0, size.x, HEAD), Color(BACK, 1.0))
    draw_rect(Rect2(0.0, HEAD - 1.0, size.x, 1.0), Color("#3a6272"))
    _text(font, Vector2(EDGE, 48.0), "ビットタラン戦の調整（%s）" % Tuning.level_name(), 30, INK)
    _text(small, Vector2(EDGE, 78.0), last_fight if last_fight != "" else "変えた値は、次の戦いから全部そろって効きます。", 20, SUB, wide)
    _button(buttons["on"], "調整した値", Tuning.on)
    _button(buttons["off"], "元の値", not Tuning.on)
    _button(buttons["restart"], "この値で最初から", false, true)
    _button(buttons["close"], "続きに戻る", false)
