extends ColorRect
## 起動ロゴ。アプリを起動した時に1回だけ、起動画面の上に約3.5秒重ねる。
## 画面のどこかをタップするか、キーを押すと飛ばせる。飛ばすタップは、下のボタンへ届かない。
const LOGO := "res://assets/boot/uchida_logo.png"
const VOICE := "res://assets/boot/uchidaya_female_a_slow2.ogg"
const FADE_IN := 0.3
const VOICE_AT := 0.557
const AFTER_VOICE := 0.8
const DISPLAY_TIME := 3.5
const VOICE_TIMEOUT := 5.0  # 音声の出力が止まっても起動画面を塞ぎ続けない
const FADE_OUT := 0.35
const QUICK_OUT := 0.12
const WIDTH := 0.8          # 画面の幅に対するロゴの幅
const MAX_FRAME := 0.05     # 起動直後の重い1コマで、表示時間を使い切らない

static var _shown := false

var _logo: TextureRect
var _voice: AudioStreamPlayer
var _time := 0.0
var _fade_at := DISPLAY_TIME - FADE_OUT
var _leaving := false
var _fade := FADE_OUT
var _alpha := 1.0
var _held: Dictionary = {}

## 起動画面へ戻ってきた時は出さない。絵が無い時も、起動画面をそのまま使う。
static func open_over(menu: Control) -> void:
    if _shown or DisplayServer.get_name() == "headless":
        return
    _shown = true
    var picture := load(LOGO) as Texture2D if ResourceLoader.exists(LOGO) else null
    if picture == null:
        return
    var cover := new()
    cover.name = "SeraBootLogo"
    cover._build(picture)
    menu.add_child(cover)

func _build(picture: Texture2D) -> void:
    color = Color("#fcf8f1")
    z_index = 100
    mouse_filter = Control.MOUSE_FILTER_STOP
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _logo = TextureRect.new()
    _logo.texture = picture
    _logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    _logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _logo.anchor_left = (1.0 - WIDTH) * 0.5
    _logo.anchor_right = (1.0 + WIDTH) * 0.5
    _logo.anchor_top = (1.0 - WIDTH) * 0.5
    _logo.anchor_bottom = (1.0 + WIDTH) * 0.5
    _logo.modulate.a = 0.0
    add_child(_logo)
    # NEXUSの先読みが始まる前に、短い音声を用意する。音声が無くてもロゴは進める。
    var clip := load(VOICE) as AudioStreamOggVorbis if ResourceLoader.exists(VOICE) else null
    if clip != null:
        clip.loop = false
        _voice = AudioStreamPlayer.new()
        _voice.stream = clip
        add_child(_voice)

func _process(delta: float) -> void:
    var step := minf(delta, MAX_FRAME)
    if not _leaving:
        var previous := _time
        _time += step
        _logo.modulate.a = smoothstep(0.0, FADE_IN, _time)
        if _voice != null:
            if previous < VOICE_AT and _time >= VOICE_AT:
                _voice.play()
            # 再生開始が遅れても、最後の「や」の余韻を残してから画面を切り替える。
            if _voice.playing:
                _fade_at = clampf(_time + AFTER_VOICE, _fade_at, VOICE_AT + VOICE_TIMEOUT)
        if _time >= _fade_at:
            _leaving = true
        return
    _alpha = maxf(0.0, _alpha - step / _fade)
    modulate.a = _alpha
    if _voice != null and _voice.playing:
        # 手動スキップやタイムアウトでは、音声も画面と同じ速さで消す。
        if _alpha > 0.0:
            _voice.volume_db = linear_to_db(_alpha)
        else:
            _voice.stop()
    # 指が離れるまで残し、離した瞬間に下のボタンが反応しないようにする。
    if _alpha <= 0.0 and _held.is_empty():
        queue_free()

func _input(event: InputEvent) -> void:
    var key := ""
    var pressed := false
    if event is InputEventScreenTouch:
        key = "touch%d" % event.index
        pressed = event.pressed
    elif event is InputEventMouseButton:
        key = "mouse%d" % event.button_index
        pressed = event.pressed
    elif event is InputEventKey or event is InputEventJoypadButton:
        if event.pressed and not event.is_echo():
            _skip()
        get_viewport().set_input_as_handled()
        return
    elif event is InputEventMouseMotion or event is InputEventScreenDrag:
        get_viewport().set_input_as_handled()
        return
    else:
        return
    if pressed:
        _held[key] = true
        _skip()
    else:
        _held.erase(key)
    get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
    # アプリが裏へ回った時は、指を離した知らせが来ないことがある。
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _held.clear()

func _skip() -> void:
    _leaving = true
    _fade = QUICK_OUT
