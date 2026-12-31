extends Node3D
## Standalone screening. No slot selection, save marker, loot or BASE entry.
const SEQUENCE_PATH := "res://scripts/opening/sera_opening_sequence.gd"
const DIRECTOR_PATH := "res://opening/cinema/director.gd"
const RELEASE_PATH := "res://opening/cinema/screening_release.gd"
const Startup := "res://scenes/sera_startup_mode.tscn"
const FONT_PATH := "res://assets/fonts/UDEVGothic-Regular.ttf"
const Score := preload("res://opening/cinema/score.gd")
const Catalog := preload("res://scripts/sera_prototype_catalog.gd")
const CUTS_PER_PAGE := 8
const SECTIONS := [
    ["01A", "荒野を歩くセラ"],
    ["03Reach", "出会いとふたりの修理"],
    ["05A", "重機の襲来と逃走"],
    ["10A", "クレートの救出"],
    ["13A", "戦闘後の再会と旅立ち"],
]
enum State { CHOICE, LOADING, FILM, BATTLE, DEFEAT, REUNION, FINISHED, PROBLEM, CUTS, CUT_PREVIEW }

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
var _cuts: Button
var _scenes: Button
var _looks: Button
var _models_before := false
var _replay: Button
var _choices: VBoxContainer
var _cut_menu: VBoxContainer
var _cut_heading: Label
var _cut_buttons: Array[Button] = []
var _prev_page: Button
var _next_page: Button
var _cut_page := 0
var _scene_menu := false
var _scene_starts: Array[int] = []
var _active_end := -1
var _active_cut := -1
var _cut_phase := false
var _cut_session := false

func _ready() -> void:
    # Use raw Android touch for the entire scene, including menu buttons.
    # Emulated mouse events must never replay a button press as an attack.
    _previous_touch_mouse = Input.emulate_mouse_from_touch
    _models_before = Catalog.high_models_only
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
    _choices = column
    _description = Label.new()
    _description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _description.custom_minimum_size.x = 545.0
    column.add_child(_description)
    _play = _button(column, "映像＋チュートリアル戦闘", _start.bind(true))
    _watch = _button(column, "映像だけ見る", _start.bind(false))
    _scenes = _button(column, "場面を選ぶ", _choose_menu.bind(true))
    _cuts = _button(column, "カットを選ぶ", _choose_menu.bind(false))
    _looks = _button(column, "", _switch_models)
    _name_models()
    for section: Array in SECTIONS:
        var found := -1
        for i in range(Score.SHOTS.size()):
            if Score.SHOTS[i][2] == section[0]:
                found = i
                break
        if found < 0 or (not _scene_starts.is_empty() and found <= _scene_starts.back()):
            _scene_starts.clear()
            _scenes.disabled = true
            break
        _scene_starts.append(found)
    _build_cut_menu(center)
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
    _replay = _button(canvas, "もう一度", _replay_cut, 166.0)
    _replay.theme = theme
    _replay.position = Vector2(24, 24)
    _replay.hide()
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

## 映像と冒頭の戦いに出る機体の形。直前に選んだモードから始まり、ここで切り替えられる。
## 上映中の機体は作り直さないので、選べるのは一覧の画面だけ。出る時に元へ戻す。
func _switch_models() -> void:
    if _returning or _state not in [State.CHOICE, State.FINISHED, State.PROBLEM]:
        return
    _discard_session()
    Catalog.high_models_only = not Catalog.high_models_only
    _name_models()

func _name_models() -> void:
    _looks.text = "モデル：ハイモデル版" if Catalog.high_models_only else "モデル：通常"

func _build_cut_menu(center: CenterContainer) -> void:
    _cut_menu = VBoxContainer.new()
    _cut_menu.custom_minimum_size.x = 632.0
    _cut_menu.add_theme_constant_override("separation", 10)
    center.add_child(_cut_menu)
    _cut_heading = Label.new()
    _cut_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _cut_menu.add_child(_cut_heading)
    for i in range(CUTS_PER_PAGE):
        var button := _button(_cut_menu, "", _select_slot.bind(i), 632.0)
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.add_theme_font_size_override("font_size", 26)
        button.clip_text = true
        button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        _cut_buttons.append(button)
    var pager := HBoxContainer.new()
    pager.alignment = BoxContainer.ALIGNMENT_CENTER
    pager.add_theme_constant_override("separation", 22)
    _cut_menu.add_child(pager)
    _prev_page = _button(pager, "前のページ", _page_by.bind(-1), 218.0)
    _next_page = _button(pager, "次のページ", _page_by.bind(1), 218.0)
    _cut_menu.hide()

func _page_count() -> int:
    return ceili(float(Score.SHOTS.size()) / CUTS_PER_PAGE)

func _choose_menu(scene_menu: bool) -> void:
    _scene_menu = scene_menu
    _show_cut_menu()

func _show_cut_menu() -> void:
    if _returning:
        return
    if is_instance_valid(_session) and _cut_session:
        _session.call(&"pause")
    _state = State.CUTS
    _choices.hide()
    _replay.hide()
    _skip.hide()
    _back.text = "戻る"
    _cut_menu.show()
    _overlay.show()
    _page_by(0)

func _page_by(offset: int) -> void:
    _prev_page.visible = not _scene_menu
    _next_page.visible = not _scene_menu
    if _scene_menu:
        _cut_heading.text = "場面を選ぶ"
        for i in range(_cut_buttons.size()):
            var button := _cut_buttons[i]
            button.visible = i < _scene_starts.size()
            button.disabled = not button.visible
            if button.visible:
                button.text = "%02d  %s" % [i + 1, SECTIONS[i][1]]
        return
    _cut_page = clampi(_cut_page + offset, 0, _page_count() - 1)
    _cut_heading.text = "カットを選ぶ   %d / %d" % [_cut_page + 1, _page_count()]
    _prev_page.disabled = _cut_page == 0
    _next_page.disabled = _cut_page + 1 == _page_count()
    for i in range(_cut_buttons.size()):
        var index := _cut_page * CUTS_PER_PAGE + i
        var button := _cut_buttons[i]
        button.visible = true
        button.disabled = index >= Score.SHOTS.size()
        if button.disabled:
            button.text = ""
        else:
            var row: Array = Score.SHOTS[index]
            var part := "戦闘後 · " if float(row[0]) >= Score.END else ""
            button.text = "%02d  %s%s  %s" % [index + 1, part, row[2], row[3]]

func _select_slot(slot: int) -> void:
    if _state != State.CUTS:
        return
    if not _scene_menu:
        _open_cut(_cut_page * CUTS_PER_PAGE + slot)
    elif slot >= 0 and slot < _scene_starts.size():
        var end := _scene_starts[slot + 1] if slot + 1 < _scene_starts.size() else Score.SHOTS.size()
        _open_cut(_scene_starts[slot], end)

func _replay_cut() -> void:
    if _state == State.CUT_PREVIEW:
        _open_cut(_active_cut, _active_end)

func _open_cut(index: int, end_index := -1) -> void:
    if _returning or index < 0 or index >= Score.SHOTS.size():
        return
    _active_cut = index
    _active_end = end_index
    _generation += 1
    var this_run := _generation
    _state = State.LOADING
    _held.clear()
    _back.text = "一覧へ"
    _replay.hide()
    _cut_menu.hide()
    _choices.show()
    _play.hide()
    _watch.hide()
    _cuts.hide()
    _looks.hide()
    _scenes.hide()
    _retry.hide()
    _description.text = "カットを準備中…"
    _overlay.show()
    await get_tree().process_frame
    if not _loading_current(this_run):
        return
    await get_tree().process_frame
    if not _loading_current(this_run):
        return
    var after := float(Score.SHOTS[index][0]) >= Score.END
    if not is_instance_valid(_session) or not _cut_session or (_cut_phase and not after):
        var had_previous := is_instance_valid(_session)
        _discard_session()
        if had_previous:
            # queue_free is deferred: let the old viewport, cast and render
            # targets actually retire before instantiating a second film set.
            await get_tree().process_frame
            if not _loading_current(this_run):
                return
            await get_tree().process_frame
            if not _loading_current(this_run):
                return
        var loader := ResourceLoader.load("res://opening/viewer_1315/director.gd", "Script") as Script
        if loader == null or not loader.can_instantiate():
            _problem("カットの映像を読み込めませんでした。")
            return
        _session = loader.new() as Node3D
        add_child(_session)
        if _session.call(&"setup", {"muted": false, "screening_only": true}) != true:
            _problem("カットの準備に失敗しました。\n" + str(_session.get("setup_error")))
            return
    _cut_session = true
    _cut_phase = after
    if _session.call(&"prepare_screening_cut", index, end_index) != true:
        _problem("選んだカットを開けませんでした。")
        return
    if DisplayServer.get_name() != "headless":
        await RenderingServer.frame_post_draw
    if not _loading_current(this_run) or not is_instance_valid(_session):
        return
    _state = State.CUT_PREVIEW
    _overlay.hide()
    _replay.show()
    _session.call(&"play_screening_cut")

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
        var buttons: Array[Button] = [_back, _skip, _retry, _play, _watch, _cuts, _scenes, _looks, _prev_page, _next_page, _replay]
        if _state == State.CUTS:
            buttons.append_array(_cut_buttons)
        for button: Button in buttons:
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
        # 戦闘中は、端のフリックで意図せず入る。やめる時は、画面の「戻る」
        if _state != State.BATTLE:
            _go_back.call_deferred()
    elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _held.clear()

func _exit_tree() -> void:
    Input.emulate_mouse_from_touch = _previous_touch_mouse
    Catalog.high_models_only = _models_before

func _start(with_battle: bool) -> void:
    if _returning or _state not in [State.CHOICE, State.FINISHED, State.PROBLEM]:
        return
    _generation += 1
    var this_run := _generation
    _state = State.LOADING
    _held.clear()
    _active_cut = -1
    _cut_menu.hide()
    _replay.hide()
    _choices.show()
    _play.hide()
    _watch.hide()
    _cuts.hide()
    _looks.hide()
    _scenes.hide()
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
    if not with_battle and get_tree().current_scene == self and scene_file_path == "res://scenes/opening/opening_screening.tscn":
        script_path = "res://opening/viewer_1315/director.gd"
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
    _cut_session = false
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
    _active_cut = -1
    _back.text = "戻る"
    _cut_menu.hide()
    _replay.hide()
    _choices.show()
    _description.text = message
    _play.show()
    _watch.show()
    _cuts.show()
    _looks.show()
    _scenes.show()
    _retry.hide()
    _skip.hide()
    _overlay.show()

func _go_back() -> void:
    if _returning:
        return
    if _state == State.CUT_PREVIEW or (_state == State.LOADING and _active_cut >= 0):
        _generation += 1
        _held.clear()
        _show_cut_menu()
        return
    if _state == State.CUTS:
        _discard_session()
        _state = State.CHOICE
        _show_choices("オープニングテスト" + _version + "\n再生方法を選んでください")
        return
    _returning = true
    _generation += 1
    _discard_session()
    if get_tree().change_scene_to_file(Startup) != OK:
        _returning = false
        _problem("起動画面を開けませんでした")
