extends Node
## 開発用: 歩く速さと出足を、戦いながら切り替えて比べる。戦闘画面の左上の「歩き」「出足」を押すと、その場で変わる。
## 始めは必ず標準(2割増し)。ボタンが画面に無い所(配布用のアプリ、オープニング)では、標準のまま何も変えない。
const Look = preload("res://scripts/sera_labo_round_skin.gd")
const Policy = preload("res://scripts/sera_run_speed_policy.gd")
const NAMES := ["2割増し", "3割増し", "前の速さ"]
const SPEEDS := [1.0, 1.3 / 1.2, 1.0 / 1.2]    # 標準(sera_part_stats.gd の run_speed)に掛ける
const BEFORE := 2
## 前の速さの、歩幅と足の回転の配分。
const OLD_TABLE := [[0.5, 0.75], [0.8, 0.9], [1.0, 1.0], [1.2, 1.05], [1.4, 1.1], [1.6, 1.15]]
const RAMP := [0.15, 0.30]        # 出足(秒)。標準と、前の値
const START_PACE := [0.55, 1.0]   # 走り出しの動きの長さ
const LEFT := 14.0
const TOP := 250.0         # 右の「技デバッグ」と同じ高さ。左にほかの欄がある戦いは place() で下げる
const SIZE := Vector2(178, 48)

## 選んだ値。場面を替えても残り、アプリを開き直すと標準に戻る。
static var pick := 0
static var slow_start := false
static var current: Node = null    # いま画面に出ている欄。場面の入れ替わりで、前の場面が後から消えても、新しい方を消さない
var battle: Node
var buttons: Array[Button] = []
var fingers := {}


func setup(main: Node, layer: CanvasLayer) -> void:
    name = "SeraWalkTrial"
    current = self
    battle = main
    for i in 2:
        var b := Button.new()
        b.name = ["WalkSpeedTrial", "WalkStartTrial"][i]
        b.theme = Look.common_theme()
        b.mouse_filter = Control.MOUSE_FILTER_IGNORE
        b.focus_mode = Control.FOCUS_NONE
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.add_theme_font_override("font", Look.control_font())
        b.add_theme_font_size_override("font_size", 20)
        b.add_theme_stylebox_override("normal", Look.terminal_segment_style("normal"))
        layer.add_child(b)
        b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
        buttons.append(b)
    place(TOP)
    layer.add_child(self)
    apply()


func _exit_tree() -> void:
    _set_gait(0, false)
    for b in buttons:
        if is_instance_valid(b):
            b.queue_free()


func speed() -> float:
    return SPEEDS[pick]


func _set_gait(start: int, old_walk: bool) -> void:
    var gait: RefCounted = battle.rig.get("v107") if is_instance_valid(battle) and is_instance_valid(battle.rig) else null
    if gait != null:
        gait.ramp_seconds = RAMP[start]
        gait.start_pace = START_PACE[start]
    if current == self:
        Policy.table = OLD_TABLE if old_walk else Policy.RATE_POINTS


func apply() -> void:
    _set_gait(int(slow_start), pick == BEFORE)
    buttons[0].text = "  歩き  " + NAMES[pick]
    buttons[1].text = "  出足  %.2f秒" % RAMP[int(slow_start)]
    for i in 2:
        buttons[i].add_theme_color_override("font_color", Color("#ffb84d") if [pick > 0, slow_start][i] else Color("#dbeef5"))


func place(top: float) -> void:
    for i in 2:
        buttons[i].position = Vector2(LEFT, top + i * (SIZE.y + 6.0))
        buttons[i].size = SIZE


func show_buttons(on: bool) -> void:
    for b in buttons:
        b.visible = on


func _press(at: Vector2) -> bool:
    for i in 2:
        if buttons[i].is_visible_in_tree() and buttons[i].get_global_rect().has_point(at):
            if i == 0:
                var was := pick
                pick = (pick + 1) % NAMES.size()
                # 前の速さは前の出足とそろえて始める。出足だけ替えるのは下のボタン
                if was == BEFORE or pick == BEFORE:
                    slow_start = pick == BEFORE
            else:
                slow_start = not slow_start
            apply()
            return true
    return false


## ボタンを押した指は、離すまで操作に使わない
func _input(e: InputEvent) -> void:
    var finger := -2
    if e is InputEventScreenTouch or e is InputEventScreenDrag:
        finger = e.index
    elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not OS.has_feature("mobile"):
        finger = -1
    if finger == -2:
        return
    var down: bool = not e is InputEventScreenDrag and e.pressed
    if down and battle.is_processing_input() and _press(e.position):
        fingers[finger] = true
        get_viewport().set_input_as_handled()
    elif fingers.has(finger):
        if not e is InputEventScreenDrag and not e.pressed:
            fingers.erase(finger)
        get_viewport().set_input_as_handled()
