extends Node3D
## A film screening, not a story slot or a combat encounter.
const Director = preload("res://opening/cinema/director.gd")
const Release = preload("res://opening/cinema/screening_release.gd")
const Startup := "res://scenes/sera_startup_mode.tscn"
const FontFace = preload("res://assets/fonts/UDEVGothic-Regular.ttf")

var _director: Node3D
var _returning := false
var _shown_result := false
var _previous_touch_mouse := false
var _start_generation := 0
var _overlay: ColorRect
var _description: Label
var _replay: Button

func _ready() -> void:
    _previous_touch_mouse = Input.emulate_mouse_from_touch
    Input.emulate_mouse_from_touch = true
    var canvas := CanvasLayer.new()
    canvas.layer = 100
    add_child(canvas)
    _overlay = ColorRect.new()
    _overlay.color = Color("#10191f")
    canvas.add_child(_overlay)
    _overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center := CenterContainer.new()
    _overlay.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var column := VBoxContainer.new()
    var theme := Theme.new()
    theme.default_font = FontFace
    theme.default_font_size = 28
    column.theme = theme
    column.add_theme_constant_override("separation", 14)
    center.add_child(column)
    _description = Label.new()
    _description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(_description)
    _replay = Button.new()
    _replay.text = "もう一度見る"
    _replay.custom_minimum_size = Vector2(260.0, 76.0)
    _replay.pressed.connect(_start)
    column.add_child(_replay)
    var back := Button.new()
    back.theme = theme
    back.text = "戻る"
    back.custom_minimum_size = Vector2(122.0, 72.0)
    canvas.add_child(back)
    back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    back.offset_left = -150.0
    back.offset_right = -24.0
    back.offset_top = 24.0
    back.offset_bottom = 96.0
    back.pressed.connect(_back)
    _start.call_deferred()

func _exit_tree() -> void:
    Input.emulate_mouse_from_touch = _previous_touch_mouse

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
        _back.call_deferred()

func _start() -> void:
    if _returning:
        return
    _start_generation += 1
    var this_run := _start_generation
    _shown_result = false
    _description.text = "オープニングテスト " + Release.LABEL + "\n準備中…"
    _replay.hide()
    _overlay.show()
    if is_instance_valid(_director):
        _director.call("pause")
        remove_child(_director)
        _director.queue_free()
    await get_tree().process_frame
    if _returning or this_run != _start_generation or not is_inside_tree():
        return
    _director = Director.new()
    add_child(_director)
    if _director.call("setup", {"muted": false, "screening_only": true}) != true:
        _description.text = "オープニングを開けませんでした。"
        _replay.text = "再試行"
        _replay.show()
        return
    _director.connect("handoff_requested", _handoff, CONNECT_ONE_SHOT)
    _director.connect("epilogue_finished", _finished, CONNECT_ONE_SHOT)
    _overlay.hide()
    _director.call("play")

func _handoff(_snapshot: Dictionary) -> void:
    # Screen the film including the epilogue, without spawning the battle.
    _resume_after_battle.call_deferred(_start_generation)

func _resume_after_battle(generation: int) -> void:
    if not _returning and generation == _start_generation and is_instance_valid(_director):
        _director.call("play_after_battle", {})

func _finished() -> void:
    if _shown_result or _returning:
        return
    _shown_result = true
    var this_run := _start_generation
    await get_tree().create_timer(0.65).timeout
    if _returning or this_run != _start_generation:
        return
    _description.text = "上映終了 " + Release.LABEL + "\n試写ではチュートリアル戦闘を省略しています"
    _replay.text = "もう一度見る"
    _replay.show()
    _overlay.show()

func _back() -> void:
    if _returning:
        return
    _returning = true
    if is_instance_valid(_director):
        _director.call("pause")
    if get_tree().change_scene_to_file(Startup) != OK:
        _returning = false
        _description.text = "起動画面を開けませんでした。"
        _replay.text = "最初から再生"
        _replay.show()
        _overlay.show()
