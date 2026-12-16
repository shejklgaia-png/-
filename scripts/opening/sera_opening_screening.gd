extends Node3D
## Standalone screening. No slot selection, save marker, loot or BASE entry.
const SEQUENCE_PATH := "res://scripts/opening/sera_opening_sequence.gd"
const DIRECTOR_PATH := "res://opening/cinema/director.gd"
const RELEASE_PATH := "res://opening/cinema/screening_release.gd"
const Startup := "res://scenes/sera_startup_mode.tscn"
const FONT_PATH := "res://assets/fonts/UDEVGothic-Regular.ttf"
enum State { CHOICE, LOADING, FILM, BATTLE, DEFEAT, REUNION, FINISHED, PROBLEM }

var _session: Node3D
var _version := ""
var _state := State.CHOICE
var _returning := false
var _previous_touch_mouse := false
var _generation := 0
var _held: Dictionary = {}
var _overlay: ColorRect
var _description: Label
var _play: Button
var _watch: Button
var _retry: Button
var _skip: Button
var _back: Button

func _ready() -> void:
    # Use raw Android touch for the entire scene, including menu buttons.
    # Emulated mouse events must never replay a button press as an attack.
    _previous_touch_mouse = Input.emulate_mouse_from_touch
    Input.emulate_mouse_from_touch = false
    var canvas := CanvasLayer.new()
    canvas.layer = 100
    add_child(canvas)
    var theme := Theme.new()
    var font := ResourceLoader.load(FONT_PATH, "Font") as Font
    if font != null:
        theme.default_font = font
    theme.default_font_size = 28
    _overlay = ColorRect.new()
    _overlay.theme = theme
    _overlay.color = Color("#10191f")
    canvas.add_child(_overlay)
    _overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var center := CenterContainer.new()
    _overlay.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 20)
    center.add_child(column)
    _description = Label.new()
    _description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _description.custom_minimum_size.x = 545.0
    column.add_child(_description)
    _play = _button(column, "映像＋チュートリアル戦闘", _start.bind(true))
    _watch = _button(column, "映像だけ見る", _start.bind(false))
    _retry = _button(column, "戦闘に再挑戦", _retry_battle)
    _back = _button(canvas, "戻る", _go_back, 126.0)
    _back.theme = theme
    _back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    _back.offset_left = -150.0
    _back.offset_right = -24.0
    _back.offset_top = 24.0
    _back.offset_bottom = 100.0
    _skip = _button(canvas, "戦闘へ", _skip_to_battle, 150.0)
    _skip.theme = theme
    _skip.position = Vector2(24, 24)
    _skip.hide()
    _retry.hide()
    var version_script := ResourceLoader.load(RELEASE_PATH, "Script") as Script
    if version_script != null and version_script.can_instantiate():
        _version = " " + str(version_script.get_script_constant_map().get("LABEL", ""))
    _description.text = "オープニングテスト" + _version + "\n映像のあと、セラを操作して戦います\nセーブや報酬には影響しません"

func _button(parent: Node, caption: String, action: Callable, width := 450.0) -> Button:
    var button := Button.new()
    button.text = caption
    button.focus_mode = Control.FOCUS_NONE
    button.custom_minimum_size = Vector2(width, 76.0)
    button.pressed.connect(action)
    parent.add_child(button)
    return button

# The child combat host can receive _input before this node. Reserve both
# button hit areas and touches already owned by the screening, through release.
func _reserves_input(event: InputEvent) -> bool:
    if _returning or _state != State.BATTLE:
        return true
    if event is InputEventScreenTouch:
        return _held.has(event.index) or (event.pressed and _back.get_global_rect().has_point(event.position))
    if event is InputEventScreenDrag:
        return _held.has(event.index)
    if event is InputEventMouseButton and event.pressed:
        return _back.get_global_rect().has_point(event.position)
    return false

func _input(event: InputEvent) -> void:
    if not is_node_ready() or _returning or not event is InputEventScreenTouch:
        return
    var touch := event as InputEventScreenTouch
    if touch.pressed:
        for button: Button in [_back, _skip, _retry, _play, _watch]:
            if button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(touch.position):
                _held[touch.index] = button
                get_viewport().set_input_as_handled()
                return
    elif _held.has(touch.index):
        var button: Button = _held[touch.index]
        _held.erase(touch.index)
        get_viewport().set_input_as_handled()
        if not touch.canceled and button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(touch.position):
            button.pressed.emit()

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
        _go_back.call_deferred()
    elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _held.clear()

func _exit_tree() -> void:
    Input.emulate_mouse_from_touch = _previous_touch_mouse

func _start(with_battle: bool) -> void:
    if _returning or _state not in [State.CHOICE, State.FINISHED, State.PROBLEM]:
        return
    _generation += 1
    var this_run := _generation
    _state = State.LOADING
    _held.clear()
    _play.hide()
    _watch.hide()
    _retry.hide()
    _skip.hide()
    _description.text = "オープニングテスト" + _version + "\n準備中…"
    _overlay.show()
    _discard_session()
    # Keep the loading screen up while resources import and the cast is
    # created. The initial choice menu never preloads cinema or battle.
    await get_tree().process_frame
    if _returning or this_run != _generation or not is_inside_tree():
        return
    await get_tree().process_frame
    if _returning or this_run != _generation or not is_inside_tree():
        return
    var script_path: String = SEQUENCE_PATH if with_battle else DIRECTOR_PATH
    var loader := ResourceLoader.load(script_path, "Script") as Script
    if loader == null or not loader.can_instantiate():
        _problem("戦闘つき試写を読み込めませんでした。\n「映像だけ見る」をお試しください。" if with_battle
            else "映像データを読み込めませんでした。")
        return
    _session = loader.new() as Node3D
    if not is_instance_valid(_session):
        _problem("オープニングの準備に失敗しました。")
        return
    add_child(_session)
    var started := false
    if with_battle:
        _session.connect(&"battle_started", _battle_started)
        _session.connect(&"battle_failed", _defeat)
        _session.connect(&"opening_interrupted", _go_back, CONNECT_DEFERRED)
        _session.connect(&"reunion_started", _reunion)
        _session.connect(&"opening_completed", _finished)
        _session.connect(&"opening_problem", _problem)
        started = _session.call(&"begin", true, _reserves_input, false) == true
    else:
        # Playback must still work when the battle or transition script fails.
        _session.connect(&"handoff_requested", _movie_handoff, CONNECT_ONE_SHOT)
        _session.connect(&"epilogue_finished", _finished, CONNECT_ONE_SHOT)
        started = _session.call(&"setup", {"muted": false, "screening_only": true}) == true
        if not started:
            var detail := str(_session.get("setup_error"))
            if detail.is_empty():
                detail = "映画の初期化に失敗しました"
            _problem("映像の準備に失敗しました\n" + detail)
    if _returning or _state == State.PROBLEM:
        return
    if not started:
        _problem("オープニングを開けませんでした。")
        return
    # Both choices start the same film after its first visible program
    # is submitted under this loading cover. No sound or clock is started.
    var director:Node = _session.get("film") if with_battle else _session
    await director.call(&"prime_screening", _loading_current.bind(this_run))
    if not _loading_current(this_run) or not is_instance_valid(director):
        return
    director.call(&"play")
    _state = State.FILM
    _overlay.hide()
    _skip.visible = with_battle

func _loading_current(generation: int) -> bool:
    return is_inside_tree() and not _returning and generation==_generation and _state==State.LOADING

func _movie_handoff(_frame: Dictionary) -> void:
    _resume_movie.call_deferred(_generation)

func _resume_movie(generation: int) -> void:
    if _returning or generation != _generation or _state != State.FILM or not is_instance_valid(_session):
        return
    _reunion()
    _session.call(&"play_after_battle", {})

func _discard_session() -> void:
    if not is_instance_valid(_session):
        return
    if _session.has_method(&"close"):
        _session.call(&"close")
    elif _session.has_method(&"pause"):
        _session.call(&"pause")
    _session.queue_free()
    _session = null

func _skip_to_battle() -> void:
    if not _returning and _state == State.FILM and _skip.visible and is_instance_valid(_session):
        _skip.hide()
        _session.call_deferred(&"skip_movie")

func _battle_started() -> void:
    _state = State.BATTLE
    _skip.hide()
    _retry.hide()
    _overlay.hide()

func _defeat() -> void:
    if _returning or _state != State.BATTLE:
        return
    _state = State.DEFEAT
    _description.text = "戦闘不能\n同じ課題から再挑戦できます"
    _retry.show()
    _overlay.show()

func _retry_battle() -> void:
    if not _returning and _state == State.DEFEAT:
        if not is_instance_valid(_session) or _session.call(&"retry_battle") != true:
            _problem("戦闘を再開できませんでした")

func _reunion() -> void:
    _state = State.REUNION
    _skip.hide()
    _overlay.hide()

func _finished() -> void:
    if _returning or _state != State.REUNION:
        return
    _state = State.FINISHED
    var this_run := _generation
    await get_tree().create_timer(0.65).timeout
    if not _returning and this_run == _generation and _state == State.FINISHED:
        _show_choices("上映終了" + _version)

func _problem(reason: String) -> void:
    if _returning:
        return
    _state = State.PROBLEM
    _discard_session()
    var engine_label := str(Engine.get_version_info().get("string", ""))
    _show_choices(reason + "\nGodot " + engine_label)

func _show_choices(message: String) -> void:
    _description.text = message
    _play.show()
    _watch.show()
    _retry.hide()
    _skip.hide()
    _overlay.show()

func _go_back() -> void:
    if _returning:
        return
    _returning = true
    _generation += 1
    _discard_session()
    if get_tree().change_scene_to_file(Startup) != OK:
        _returning = false
        _problem("起動画面を開けませんでした")
