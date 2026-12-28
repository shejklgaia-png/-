extends Control
## 機体の全身図の画面。モードを選んだ後、組み上がったNEXUSの上に重ねる。
## 選んだセーブの自機を足元から見上げ、タップで灯りが点き、そのままカメラがNEXUSのいつもの位置へ動く。
## 呼び出しは sera_combat_return_transition.gd（起動画面からNEXUSへ入る時だけ）。
signal finished
const Stage = preload("res://scripts/sera_title_nexus.gd")
const LOGO := "res://assets/title/sera_logo.png"
const Parts = preload("res://scripts/sera_startup_parts.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const Blink = preload("res://scripts/sera_start_blink.gd")
const BACK := Color("#070d13")
const REVEAL := 0.9
const WAKE := 2.3           # じんわり点くまで
const HOLD := 0.5           # 点いた姿を見せる間
const TRAVEL := 2.0         # NEXUSのカメラの位置へ動く
const ARRIVE := 0.35        # NEXUSの操作の表示が現れる
const MAX_FRAME := 0.05

enum { WAITING, WAKING, TRAVELLING, ARRIVING }

var _state := WAITING
var _time := 0.0
var _world: Node3D
var _stage: Node
var _shade: TextureRect
var _logo: TextureRect
var _prompt: Label
var _held: Dictionary = {}


## 重ねられない時（機体が組み上がらなかった時など）は false。NEXUSはふだんの姿のまま残る。
func open(world: Node3D) -> bool:
    _stage = Stage.new()
    _stage.name = "TitleStage"
    add_child(_stage)
    if not _stage.bind(world):
        push_warning("SERA title: NEXUS exhibit unavailable")
        return false
    _world = world
    return true


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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


func _lay() -> void:
    var tall := minf(size.x * 0.86 * 0.251, size.y * 0.165)     # 機体の頭に重ならない高さまで
    Parts.Kit.fit(_logo, Rect2(0.0, size.y * 0.06, size.x, tall))
    Parts.Kit.fit(_prompt, Rect2(0.0, size.y * 0.55 - 40.0, size.x, 80.0))


func _process(delta: float) -> void:
    if _world == null:
        return
    _time += minf(delta, MAX_FRAME)
    match _state:
        WAITING:
            _prompt.modulate.a = Blink.alpha(_time - REVEAL)
        WAKING:
            _prompt.modulate.a = maxf(0.0, _prompt.modulate.a - delta * 4.0)
            _stage.set_power(clampf(_time / WAKE, 0.0, 1.0))
            if _time >= WAKE + HOLD:
                _travel()
        TRAVELLING:
            _prompt.modulate.a = maxf(0.0, _prompt.modulate.a - delta * 4.0)
            var gone := smoothstep(0.0, 0.30, _time / TRAVEL)
            _logo.modulate.a = 1.0 - gone
            _shade.modulate.a = 1.0 - gone
            _stage.travel(minf(1.0, _time / TRAVEL))
            if _time >= TRAVEL:
                _stage.finish()
                _hud().modulate.a = 0.0
                _next(ARRIVING)
        ARRIVING:
            _hud().modulate.a = smoothstep(0.0, ARRIVE, _time)
            # 指が離れるまで残し、離した瞬間にNEXUSの操作が反応しないようにする
            if _time >= ARRIVE and _held.is_empty():
                _world = null
                finished.emit()


func _hud() -> Control:
    return _world.get("hud") as Control


func _next(state: int) -> void:
    _state = state
    _time = 0.0


func _travel() -> void:
    _stage.start_travel()
    _next(TRAVELLING)


func _tap() -> void:
    if _state == WAITING and _time > 0.35:
        _next(WAKING)
        _world.call("start_entry_bgm")
    elif _state == WAKING and _time > 0.35:
        _travel()    # もう一度押すと、点き終わるのを待たずに進む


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
