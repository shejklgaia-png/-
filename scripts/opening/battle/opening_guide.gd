extends Control
## A read-only gesture illustration. The existing one-thumb controller receives
## all gameplay input, even inside this panel.

const Profile = preload("res://scripts/opening/battle/opening_profile.gd")
const ICE := Color("98efff")
const CAUTION := Color("ffc16a")
const TEXT := {
    "approach": "上へドラッグして近づく",
    "pursuit": "タップで追撃ブースト",
    "strike": "タップで斬る",
    "combo": "斬りながら続けてタップ",
    "dodge": "予備動作で横にフリック",
    "guard": "長押しで衝撃を受ける",
    "lock": "左右ボタンで部位を選ぶ",
    "protect": "回収機を止める"
}

var _lesson := ""
var _hint := ""
var _gesture := ""
var _pulse := 0.0
var _warning := -1.0
var _auto := true
var left_handed := false
var _label: Label


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _label = Label.new()
    _label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _label.add_theme_font_size_override("font_size", 20)
    _label.add_theme_color_override("font_color", Color("edf7f9"))
    add_child(_label)


func present(lesson: String, automatic: bool, warning: float, distance: float,
        exhausted: bool, guarding: bool) -> void:
    if lesson != _lesson:
        _lesson = lesson
        _pulse = 0.0
    _warning = warning
    _auto = automatic
    _hint = TEXT.get(lesson, "")
    _gesture = lesson
    if lesson == "lock" and automatic:
        _hint = "照準が合った部位に一撃"
    if lesson == "pursuit":
        if exhausted:
            _hint = "EN の回復を待つ"
            _gesture = "watch"
        elif distance <= 2.1:
            _hint = "下へドラッグして離れる"
            _gesture = "retreat"
        elif distance > 6.0:
            _hint = TEXT.approach
            _gesture = "approach"
    if lesson in ["strike", "combo", "lock", "protect"] and distance > 6.1:
        _hint = TEXT.approach
        _gesture = "approach"
    if lesson == "guard" and guarding:
        _hint = "そのまま構える"
    if lesson == "dodge" and warning < 0.0:
        _hint = "回収口の動きを見る"
        _gesture = "watch"
    # A player backing away behind CRATE may be outside the machine's
    # pickup reach. Do not ask for a stationary hold or flick in empty space.
    if lesson in ["dodge", "guard"] and warning < 0.0 and distance > 4.6:
        _hint = TEXT.approach
        _gesture = "approach"
    if lesson == "protect" and warning >= 0.0:
        _hint = "回避  /  ガード"
    if _label.text != _hint:
        _label.text = _hint
    queue_redraw()


func _process(delta: float) -> void:
    if is_visible_in_tree():
        _pulse += delta
        queue_redraw()


func _draw() -> void:
    if _lesson.is_empty():
        return
    var hot := _warning >= 0.0
    var accent := CAUTION if hot else ICE
    # Keep the warning lamp and the moving pickup mouth unobscured.
    # The guide sits below the MANUAL cluster on the non-thumb side.
    var width := minf(358.0, size.x * 0.5 - 10.0)
    var at := Vector2(size.x - width - 8.0 if left_handed else 8.0,
        size.y * 0.76 + (80.0 if not _auto else 10.0))
    var h := 66.0
    draw_rect(Rect2(at, Vector2(width, h)), Color(0.024, 0.062, 0.094, 0.87))
    draw_rect(Rect2(at, Vector2(3.0, h)), accent)
    var n := Profile.LESSONS.size()
    var step := (width - 5.0 * (n - 1)) / n
    for i: int in n:
        var line := accent if i <= Profile.LESSONS.find(_lesson) else Color("425362")
        draw_rect(Rect2(at + Vector2(i * (step + 5.0), h - 3.0), Vector2(step, 3.0)), line)
    _label.position = at + Vector2(66, 0)
    _label.size = Vector2(width - 78.0, h - 3.0)
    var center := at + Vector2(37, h * 0.5 - 1.0)
    var t := fmod(_pulse, 1.45) / 1.45
    match _gesture:
        "approach", "retreat", "dodge":
            var dir := Vector2.RIGHT if _gesture == "dodge" else (Vector2.DOWN if _gesture == "retreat" else Vector2.UP)
            var tick := dir.rotated(PI * 0.5)
            draw_line(center - dir * 16, center + dir * 16, accent, 2, true)
            for s: float in [-1.0, 1.0]:
                draw_line(center + dir * 16, center + dir * 8 + tick * 7 * s, accent, 3, true)
            var rate := minf(t * (4.8 if _gesture == "dodge" else 1.7), 1.0)
            draw_circle(center + dir * lerpf(-16, 16, rate), 6, accent)
        "guard":
            draw_arc(center, 17, -PI * 0.5, -PI * 0.5 + TAU * minf(1.0, t * 1.4),
                32, accent, 3, true)
            draw_circle(center, 7, accent)
        "lock", "protect", "watch":
            draw_arc(center, 12, 0, TAU, 32, accent, 2, true)
            for i: int in 4:
                var arm := Vector2.RIGHT.rotated(i * TAU * 0.25)
                draw_line(center + arm * 8, center + arm * 20, accent, 2, true)
        _:
            var beat := fmod(t * (3.0 if _lesson == "combo" else 1.0), 1.0)
            draw_circle(center, 7, accent)
            draw_arc(center, 9.0 + beat * 11.0, 0, TAU, 32,
                Color(accent, 1.0 - beat), 2.0, true)
    if hot:
        draw_rect(Rect2(at - Vector2(0, 6), Vector2(width * clampf(_warning, 0, 1), 4)), CAUTION)
