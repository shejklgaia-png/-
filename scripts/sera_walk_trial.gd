extends Node
## 開発用: 歩く速さと出足を、戦いながら切り替えて比べる。戦闘画面の左上の「歩き」「出足」を押すと、その場で変わる。
## 始めは必ず「今」。ボタンが画面に無い所(配布用のアプリ、オープニング、訓練や戦闘の外)では、何も変えない。
const Look = preload("res://scripts/sera_labo_round_skin.gd")
const Policy = preload("res://scripts/sera_run_speed_policy.gd")
const NAMES := ["今", "2割増し", "3割増し"]
const SPEEDS := [1.0, 1.2, 1.3]
## 速く歩く間の、歩幅と足の回転の配分。1.0倍までは今と同じ。
const QUICK := [[0.5, 0.75], [0.8, 0.9], [1.0, 1.0], [1.2, 1.08], [1.4, 1.16], [1.6, 1.24]]
const RAMP := 0.30         # 今の出足(秒)
const QUICK_RAMP := 0.15
const QUICK_START := 0.55  # 走り出しの動きの長さ。出足が短い分、足も早く出す(元の長さだと20cm以上滑る)
const NEAR_TILT := 0.3     # 指をこれだけ倒した時の速さは、どの設定でも今と同じ(細かい位置合わせのため)
const LEFT := 14.0
const TOP := 250.0         # 右の「技デバッグ」と同じ高さ。左にほかの欄がある戦いは place() で下げる
const SIZE := Vector2(178, 48)

## 選んだ値。場面を替えても残り、アプリを開き直すと「今」に戻る。
static var pick := 0
static var quick := false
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
    _set_gait(false, false)
    for b in buttons:
        if is_instance_valid(b):
            b.queue_free()


func speed() -> float:
    return SPEEDS[pick]


## 指の倒し具合(0〜1)ごとの倍率。少し倒した時は今と同じ遅さで、倒し切ると選んだ速さになる。
func tilt(amount: float) -> float:
    return 1.0 if pick == 0 else pow(maxf(amount, 0.001), log(SPEEDS[pick]) / -log(NEAR_TILT))


func _set_gait(fast_start: bool, fast_walk: bool) -> void:
    var gait: RefCounted = battle.rig.get("v107") if is_instance_valid(battle) and is_instance_valid(battle.rig) else null
    if gait != null:
        gait.ramp_seconds = QUICK_RAMP if fast_start else RAMP
        gait.start_pace = QUICK_START if fast_start else 1.0
    if current == self:
        Policy.table = QUICK if fast_walk else Policy.RATE_POINTS


func apply() -> void:
    _set_gait(quick, pick > 0)
    buttons[0].text = "  歩き  " + NAMES[pick]
    buttons[1].text = "  出足  %.2f秒" % (QUICK_RAMP if quick else RAMP)
    for i in 2:
        buttons[i].add_theme_color_override("font_color", Color("#ffb84d") if [pick > 0, quick][i] else Color("#dbeef5"))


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
                # 速い歩きは短い出足、今の歩きは今の出足とそろえて始める。出足だけ替えるのは下のボタン
                if was == 0 or pick == 0:
                    quick = pick > 0
            else:
                quick = not quick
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
