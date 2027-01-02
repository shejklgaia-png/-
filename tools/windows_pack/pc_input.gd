extends CanvasLayer
## Private to the PC export. Physical mouse events continue through the original UI.
const Combat = preload("res://scripts/pc_combat.gd")
const Menu = preload("res://scripts/pc_menu.gd")
const Desk = preload("res://scripts/pc_desk.gd")
const BattleHud = preload("res://scripts/pc_battle_hud.gd")
const HUD_PREFS := "user://pc_hud.cfg"
const DEAD := 0.19
const KEYS := {KEY_ENTER: JOY_BUTTON_A, KEY_KP_ENTER: JOY_BUTTON_A,
    KEY_SPACE: JOY_BUTTON_A, KEY_ESCAPE: JOY_BUTTON_B, KEY_K: JOY_BUTTON_X,
    KEY_Q: JOY_BUTTON_Y, KEY_LEFT: JOY_BUTTON_DPAD_LEFT, KEY_RIGHT: JOY_BUTTON_DPAD_RIGHT,
    KEY_UP: JOY_BUTTON_DPAD_UP, KEY_DOWN: JOY_BUTTON_DPAD_DOWN, KEY_BRACKETLEFT: JOY_BUTTON_LEFT_SHOULDER,
    KEY_BRACKETRIGHT: JOY_BUTTON_RIGHT_SHOULDER, KEY_F1: JOY_BUTTON_BACK, KEY_P: JOY_BUTTON_START}
const DIR := {JOY_BUTTON_DPAD_LEFT: Vector2.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT,
    JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN}
var pad := -1
var device_name := ""
var playstation := false
var using_pad := false
var focused := true
var guide_mode := 0 # automatic, always, off
var large_hud := false
var guide_time := 0.0
var gauges := BattleHud.new()
var paused_here := false
var pause_row := 0
var combat := Combat.new()
var menu := Menu.new()
var desk := Desk.new()
var in_battle := false
var _flick_ready := true
var _select_latch := 0
var _suspended := false
var _scene_id := 0

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_physics_priority = -90
    layer = 150
    var prefs := ConfigFile.new()
    if FileAccess.file_exists(HUD_PREFS) and prefs.load(HUD_PREFS) == OK:
        guide_mode = clampi(int(prefs.get_value("battle", "guide", 0)), 0, 2)
        large_hud = bool(prefs.get_value("battle", "large", false))
    add_child(gauges)
    add_child(desk)
    desk.bind(self)
    Input.joy_connection_changed.connect(_connection)
    get_tree().scene_changed.connect(_scene)
    var devices := Input.get_connected_joypads()
    if not devices.is_empty():
        _device(devices[0])
        _mode(true)
    get_window().min_size = Vector2i(800, 450)
    var area := DisplayServer.screen_get_usable_rect(get_window().current_screen)
    if area.size.x < 1300 or area.size.y < 780:
        get_window().size = Vector2i(1024, 576)
        get_window().position = area.position + (area.size - get_window().size) / 2

func _scene() -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    _scene_id = scene.get_instance_id()
    if paused_here:
        _pause(false)
    menu.bind(scene)
    if is_instance_valid(menu.room) and menu.room.name == &"CommandNexusWorld":
        gauges.remember_names(menu.room.BOSS_ENTRIES)
    var battle := scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame")
    var actor: Node
    if battle != null:
        for node in battle.get_children():
            if node.has_method("_start_omni_step") and node.has_method("_start_attack"):
                actor = node
                break
    combat.bind(actor)
    in_battle = is_instance_valid(actor)
    gauges.bind(actor)
    guide_time = 5.0
    _flick_ready = false
    _select_latch = 0
    desk.refresh()

func _transition() -> bool:
    var root := get_tree().root
    return root.has_node("NexusEntryTransition") or root.has_node("NexusExitTransition") \
        or root.has_node("NexusMissionTransition") or not is_instance_valid(get_tree().current_scene)

func _mode(gamepad: bool) -> void:
    if gamepad == using_pad:
        return
    using_pad = gamepad
    guide_time = 5.0
    if not gamepad:
        menu.release()
    Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if using_pad else Input.MOUSE_MODE_VISIBLE
    desk.refresh()

func _device(id: int) -> void:
    if id == pad:
        return
    combat.reset()
    menu.release()
    pad = id
    device_name = Input.get_joy_name(id) if pad >= 0 else ""
    if pad >= 0 and device_name.is_empty():
        device_name = "GAMEPAD"
    var label := device_name.to_lower()
    playstation = label.contains("playstation") or label.contains("dualsense") or label.contains("dualshock") or label.begins_with("ps4") or label.begins_with("ps5")
    _flick_ready = false
    _select_latch = 0
    desk.refresh()

func _connection(id: int, connected: bool) -> void:
    if connected and pad < 0:
        _device(id)
        _mode(true)
    elif not connected and id == pad:
        if in_battle and using_pad and combat.live():
            _pause(true)
        _device(-1)
        _mode(false)
        for other in Input.get_connected_joypads():
            if other != id:
                _device(other)
                _mode(true)
                break

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
        focused = false
        if in_battle and combat.live():
            _pause(true)
        _release()
    elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
        focused = true

func _release() -> void:
    menu.release()
    combat.reset()
    _flick_ready = false
    _select_latch = 0
    _suspended = true

func _held(id: int) -> bool:
    return pad >= 0 and Input.is_joy_button_pressed(pad, id)

func _axis(id: int) -> float:
    return Input.get_joy_axis(pad, id) if pad >= 0 else 0.0

func _stick(right: bool = false) -> Vector2:
    var raw := Vector2(_axis(JOY_AXIS_RIGHT_X), _axis(JOY_AXIS_RIGHT_Y)) if right else \
        Vector2(_axis(JOY_AXIS_LEFT_X), _axis(JOY_AXIS_LEFT_Y))
    var t := clampf((raw.length() - DEAD) / (1.0 - DEAD), 0.0, 1.0)
    return raw.normalized() * t

func _key(id: Key) -> float:
    return 1.0 if Input.is_physical_key_pressed(id) else 0.0

func _walk() -> Vector2:
    var keys := Vector2(_key(KEY_D) - _key(KEY_A), _key(KEY_S) - _key(KEY_W))
    return keys.normalized() if keys != Vector2.ZERO else _stick()

func _block() -> bool:
    return _held(JOY_BUTTON_LEFT_SHOULDER) or _axis(JOY_AXIS_TRIGGER_LEFT) > 0.45 \
        or _key(KEY_SHIFT) > 0.0 or _key(KEY_G) > 0.0

func _physics_process(_dt: float) -> void:
    if not focused or paused_here or not in_battle or _transition():
        return
    var right := _stick(true)
    if _suspended:
        if _walk().length() > 0.2 or _block() or right.length() > 0.2:
            return
        _suspended = false
    if right.length() < 0.29:
        _flick_ready = true
    elif right.length() > 0.72 and _flick_ready:
        _flick_ready = false
        combat.action("branch", right)
    combat.tick(_walk(), _block(), _held(JOY_BUTTON_Y) or _key(KEY_Q) > 0.0)

func _process(dt: float) -> void:
    if not focused:
        return
    var scene := get_tree().current_scene
    if scene != null and scene.get_instance_id() != _scene_id and scene.is_node_ready():
        _scene()
    if _transition():
        gauges.hide()
        desk.visible = not in_battle
        return
    desk.show()
    if in_battle:
        gauges.sync(large_hud)
        if guide_time > 0.0 and combat.live():
            guide_time = maxf(0.0, guide_time - dt)
    var left := _stick()
    if not in_battle and not paused_here:
        var gate := menu.state() == "DEPLOYMENT"
        if gate:
            _select(left.y)
        menu.tick(dt, Vector2.ZERO if gate else left, _stick(true).y, using_pad)
    elif paused_here:
        _select(left.y)
    desk.sync()

func _select(value: float) -> void:
    if absf(value) < 0.3:
        _select_latch = 0
    elif absf(value) > 0.58 and _select_latch != int(signf(value)):
        _select_latch = 1 if value > 0.0 else -1
        if paused_here:
            pause_row = posmod(pause_row + _select_latch, 4)
        else:
            menu.steer(Vector2(0.0, _select_latch))

func _pause(enabled: bool) -> void:
    if paused_here == enabled or (enabled and get_tree().paused):
        return
    _release()
    paused_here = enabled
    pause_row = 0
    get_tree().paused = enabled
    desk.refresh()

func _cycle(step: int) -> void:
    if pause_row == 1:
        guide_mode = posmod(guide_mode + step, 3)
        guide_time = 5.0
    elif pause_row == 2:
        large_hud = not large_hud
    else:
        return
    var prefs := ConfigFile.new()
    prefs.set_value("battle", "guide", guide_mode)
    prefs.set_value("battle", "large", large_hud)
    prefs.save(HUD_PREFS)
    desk.refresh()

func _pause_action(btn: int) -> void:
    if btn in [JOY_BUTTON_START, JOY_BUTTON_B, JOY_BUTTON_BACK]:
        _pause(false)
    elif btn in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
        pause_row = posmod(pause_row + (1 if btn == JOY_BUTTON_DPAD_DOWN else -1), 4)
    elif btn in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
        _cycle(1 if btn == JOY_BUTTON_DPAD_RIGHT else -1)
    elif btn == JOY_BUTTON_A:
        if pause_row in [1, 2]:
            _cycle(1)
            return
        var leave := pause_row == 3
        _pause(false)
        if leave and is_instance_valid(combat.world):
            combat.world._request_return_to_nexus()

func _fullscreen() -> void:
    var window := get_window()
    window.mode = Window.MODE_WINDOWED if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN] else Window.MODE_FULLSCREEN

func _input(event: InputEvent) -> void:
    if not focused or _transition():
        return
    if event is InputEventMouse:
        if event.device == InputEvent.DEVICE_ID_EMULATION:
            return
        if event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 1.5):
            _mode(false)
        if paused_here:
            if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
                var index: int = desk.pause_hit(event.position)
                if index >= 0:
                    pause_row = index
                    _pause_action(JOY_BUTTON_A)
            get_viewport().set_input_as_handled()
        elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            if in_battle:
                if desk.pause_hint.has_point(event.position) and combat.live():
                    _pause(true)
                    get_viewport().set_input_as_handled()
                else:
                    combat.reset()
            elif desk.shortcut(event.position):
                get_viewport().set_input_as_handled()
        return
    if event is InputEventJoypadMotion:
        if pad < 0 and absf(event.axis_value) > 0.58:
            _device(event.device)
        if event.device == pad and ((event.axis <= JOY_AXIS_RIGHT_Y and absf(event.axis_value) > 0.29) \
                or (event.axis == JOY_AXIS_TRIGGER_LEFT and event.axis_value > 0.45)):
            _mode(true)
        get_viewport().set_input_as_handled()
        return
    var btn := -1
    var keyboard := event is InputEventKey
    if keyboard:
        if menu.editing() and event.keycode != KEY_ESCAPE:
            return
        if event.pressed and not event.echo:
            _mode(false)
            if event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed):
                _fullscreen()
                get_viewport().set_input_as_handled()
                return
        if event.keycode in [KEY_G, KEY_J, KEY_C] and in_battle:
            get_viewport().set_input_as_handled()
            return
        btn = KEYS.get(event.keycode, -1)
        if btn < 0:
            return
        if event.echo:
            get_viewport().set_input_as_handled()
            return
        if in_battle and event.keycode == KEY_ESCAPE:
            btn = JOY_BUTTON_START
        elif in_battle and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not paused_here:
            btn = JOY_BUTTON_X
    elif event is InputEventJoypadButton:
        if not event.pressed and event.device != pad:
            return
        if event.pressed:
            _device(event.device)
            _mode(true)
        btn = event.button_index
    else:
        return
    get_viewport().set_input_as_handled()
    if not event.pressed:
        if btn == JOY_BUTTON_A:
            menu.release()
        return
    if paused_here:
        _pause_action(btn)
    elif in_battle:
        _battle_button(btn)
    else:
        _menu_button(btn)

func _battle_button(btn: int) -> void:
    match btn:
        JOY_BUTTON_START, JOY_BUTTON_BACK:
            if combat.live():
                _pause(true)
        JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER:
            combat.action("attack", _walk())
        JOY_BUTTON_A, JOY_BUTTON_B:
            combat.action("step", _walk())
        JOY_BUTTON_Y:
            combat.action("branch", _walk(), true)
        JOY_BUTTON_DPAD_LEFT:
            combat.action("left", _walk())
        JOY_BUTTON_DPAD_RIGHT:
            combat.action("right", _walk())

func _menu_button(btn: int) -> void:
    if btn in DIR:
        menu.steer(DIR[btn])
        return
    match btn:
        JOY_BUTTON_A: menu.accept()
        JOY_BUTTON_B: menu.back()
        JOY_BUTTON_X:
            if menu.state() == "START":
                menu.start_game(true)
            else:
                menu.enter("CUSTOMIZE")
        JOY_BUTTON_Y: menu.enter("SYSTEM")
        JOY_BUTTON_LEFT_SHOULDER: menu.tabs(-1)
        JOY_BUTTON_RIGHT_SHOULDER: menu.tabs(1)
        JOY_BUTTON_START:
            if menu.state() == "START":
                menu.accept()
            elif menu.state() == "NEXUS":
                menu.enter("DEPLOYMENT")
            elif menu.state() == "BASE":
                menu.back()
        JOY_BUTTON_BACK: _fullscreen()
