extends Control
## タイトル画面。ネクサスに立つ自機を足元から見上げ、タップで起動して灯りが点き、起動画面へ移る。
## アプリを起動した時に1回だけ、起動画面の上に重ねる。作れなかった時は、起動画面をそのまま使う。
const STAGE := "res://scripts/sera_title_nexus.gd"
const LOGO := "res://opening/cinema/viewer_title/SERA_core_weathered.png"
const Parts = preload("res://scripts/sera_startup_parts.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const Blink = preload("res://scripts/sera_start_blink.gd")
const BACK := Color("#070d13")
const LOGO_WAIT := 0.4      # 起動ロゴが出てから、重い組み立てを始めるまで
const REVEAL := 0.9
const WAKE := 2.3           # じんわり点くまで
const HOLD := 0.8           # 点いた姿を見せる間
const LEAVE := 0.45
const MAX_FRAME := 0.05
const GIVE_UP := 8.0        # 組み立てが終わらない時に、起動画面へ進むまで

enum { BUILDING, WAITING, WAKING, LEAVING }
static var _shown := false

var _menu: Control
var _state := BUILDING
var _time := 0.0
var _stage: Node3D
var _curtain: ColorRect
var _shade: TextureRect
var _logo: TextureRect
var _prompt: Label
var _held: Dictionary = {}
var _was_validation := false


static func open_over(menu: Control) -> void:
    if _shown or DisplayServer.get_name() == "headless":
        return
    _shown = true
    var title := new()
    title.name = "SeraTitleScreen"
    title._menu = menu
    title.z_index = 90      # 起動ロゴ（100）の下、起動画面の確認の板（50）の上
    title.mouse_filter = Control.MOUSE_FILTER_STOP
    title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu.add_child(title)


func _ready() -> void:
    var back := _sheet(BACK)
    back.name = "Back"
    _curtain = _sheet(BACK)
    var fade := Gradient.new()
    fade.offsets = PackedFloat32Array([0.0, 0.30, 0.72, 1.0])
    fade.colors = PackedColorArray([Color(BACK, 0.80), Color(BACK, 0.0), Color(BACK, 0.0), Color(BACK, 0.55)])
    var ramp := GradientTexture2D.new()
    ramp.gradient = fade
    ramp.fill_to = Vector2(0.0, 1.0)
    ramp.width = 4
    ramp.height = 256
    _shade = TextureRect.new()
    _shade.texture = ramp
    _shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_shade)
    _logo = TextureRect.new()
    _logo.name = "Logo"
    _logo.texture = load(LOGO) as Texture2D
    _logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    _logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_logo)
    _prompt = Parts.Kit.words(self, "Tap to Start", LaboSkin.tracked_display_font(), 40, Color("#f2f8fa"))
    _prompt.name = "TapToStart"
    _prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _prompt.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.08, 0.85))
    _prompt.add_theme_constant_override("outline_size", 12)
    _prompt.modulate.a = 0.0
    resized.connect(_lay)
    _lay()
    _build()


func _sheet(tint: Color) -> ColorRect:
    var sheet := ColorRect.new()
    sheet.color = tint
    sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
    sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(sheet)
    return sheet


func _lay() -> void:
    var wide := minf(size.x * 0.88, 760.0)
    Parts.Kit.fit(_logo, Rect2((size.x - wide) * 0.5, size.y * 0.055, wide, wide * 0.2475))
    Parts.Kit.fit(_prompt, Rect2(0.0, size.y * 0.55 - 40.0, size.x, 80.0))


func _build() -> void:
    await get_tree().create_timer(LOGO_WAIT).timeout
    if _state != BUILDING:
        return
    var script := load(STAGE) as Script if ResourceLoader.exists(STAGE) else null
    if script == null or not script.can_instantiate():
        push_warning("SERA title: stage unavailable")
        _leave()
        return
    _was_validation = SeraSave.validation_mode
    _choose_archive()
    var holder := SubViewportContainer.new()
    holder.name = "Stage"
    holder.stretch = true
    holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
    holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var frame := SubViewport.new()
    frame.own_world_3d = true
    frame.handle_input_locally = false
    frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    holder.add_child(frame)
    add_child(holder)
    move_child(holder, 1)
    await get_tree().process_frame
    _stage = Node3D.new()
    _stage.name = "TitleNexus"
    _stage.set_script(script)
    _stage.built.connect(_on_built, CONNECT_ONE_SHOT)
    frame.add_child(_stage)


## 最後にセーブした方（通常・検証）の自機を出す。どちらも読むだけ。
func _choose_archive() -> void:
    var normal := _saved_at(SeraSave.ARCHIVE_DIR)
    var validation := _saved_at(SeraSave.VALIDATION_ARCHIVE_DIR)
    if validation > normal:
        SeraSave.select_startup_mode(true)


static func _saved_at(folder: String) -> int:
    var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder + "/index.json")) if (
        FileAccess.file_exists(folder + "/index.json")) else null
    if not index is Dictionary:
        return 0
    var path := "%s/slot_%02d.json" % [folder, int(index.get("active_slot", 0))]
    return FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0


func _on_built(ok: bool) -> void:
    # 自機は組み上がったので、セーブの選択を元へ戻す。起動画面のボタンは、押した時に選び直す
    if SeraSave.validation_mode != _was_validation:
        SeraSave.select_startup_mode(_was_validation)
    if not ok:
        push_warning("SERA title: NEXUS could not be built")
        _leave()
        return
    _state = WAITING
    _time = 0.0


func _process(delta: float) -> void:
    var step := minf(delta, MAX_FRAME)
    # 起動ロゴが出ている間は、時計を進めない
    if _state == WAITING and _menu.has_node("SeraBootLogo"):
        return
    _time += step
    match _state:
        BUILDING:
            if _time >= GIVE_UP:
                push_warning("SERA title: NEXUS did not finish")
                _leave()
        WAITING:
            _curtain.modulate.a = 1.0 - smoothstep(0.0, REVEAL, _time)
            _prompt.modulate.a = Blink.alpha(_time - REVEAL)
        WAKING:
            _curtain.modulate.a = maxf(0.0, _curtain.modulate.a - step * 3.0)
            _prompt.modulate.a = maxf(0.0, _prompt.modulate.a - step * 4.0)
            _stage.set_power(clampf(_time / WAKE, 0.0, 1.0))
            if _time >= WAKE + HOLD:
                _leave()
        LEAVING:
            modulate.a = maxf(0.0, 1.0 - _time / LEAVE)
            # 指が離れるまで残し、離した瞬間に下のボタンが反応しないようにする
            if modulate.a <= 0.0 and _held.is_empty():
                queue_free()


func _leave() -> void:
    if _state != LEAVING:
        _state = LEAVING
        _time = 0.0


func _tap() -> void:
    if _state == WAITING and _time > 0.0:
        _state = WAKING
        _time = 0.0
    elif _state == WAKING and _time > 0.35:
        _leave()    # もう一度押すと、待たずに進む


func _input(event: InputEvent) -> void:
    var key := ""
    var pressed := false
    if event is InputEventScreenTouch:
        key = "touch%d" % event.index
        pressed = event.pressed
    elif event is InputEventMouseButton:
        # 指からGodotが作るマウスは、同じタップの2回目として数えない
        if event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
            key = "mouse"
            pressed = event.pressed
    elif event is InputEventKey or event is InputEventJoypadButton:
        if event.pressed and not event.is_echo():
            _tap()
    get_viewport().set_input_as_handled()
    if key.is_empty():
        return
    if pressed:
        _held[key] = true
        _tap()
    else:
        _held.erase(key)


func _notification(what: int) -> void:
    # アプリが裏へ回った時は、指を離した知らせが来ないことがある
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _held.clear()
