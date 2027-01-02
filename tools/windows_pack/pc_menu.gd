extends RefCounted
## The room and the gate have manual hit testing in a SubViewport. Route
## pointer events in its local coordinates and only ever to that viewport.
const Edition = preload("res://scripts/sera_edition.gd")
const Tiles = preload("res://scripts/sera_customize_tiles.gd")
const TABS := ["mine", "machines", "weapons", "combos", "paint"]
const SIZE := Vector2(720, 1280)
var scene: Node
var room: Node
var field: SubViewport
var point := SIZE * 0.5
var hover := Rect2()
var pointer := false
var down := false
var row := 0
var page_id := -1
var scroll_time := 0.0
var previous := ""

func bind(root: Node) -> void:
    release()
    scene = root
    room = null
    field = null
    row = 0
    page_id = -1
    hover = Rect2()
    point = SIZE * 0.5
    pointer = false
    previous = ""
    if scene == null:
        return
    field = scene.get_node_or_null("CompletedFrameContainer/CompletedFrame") as SubViewport
    if field != null:
        room = field.get_node_or_null("CommandNexusWorld")
        if room == null:
            room = field.get_node_or_null("BaseExplorationWorld")

func state() -> String:
    if not is_instance_valid(scene):
        return ""
    if scene.name == &"StartupMode":
        return "START"
    if not is_instance_valid(room):
        return ""
    if room.name == &"BaseExplorationWorld":
        return "BASE"
    if not room.get_meta("sera_nexus_boot_complete", false) or room.in_transition:
        return ""
    return "NEXUS" if room.focused_target == "" else str(room.focused_target)

func _sheet() -> Control:
    if not is_instance_valid(room) or room.name != &"CommandNexusWorld":
        return null
    var sheet: Control = room.customize_part_picker
    return sheet if is_instance_valid(sheet) and sheet.opened else null

func editing() -> bool:
    var sheet := _sheet()
    return sheet != null and sheet._field.is_editing()

func _send(event: InputEventMouse) -> void:
    if not is_instance_valid(field) or not field.is_inside_tree():
        return
    event.position = point
    event.global_position = point
    event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
    field.notify_mouse_entered()
    field.push_input(event, true)

func _mouse(pressed: bool) -> void:
    if pressed == down:
        return
    down = pressed
    var event := InputEventMouseButton.new()
    event.pressed = pressed
    event.button_index = MOUSE_BUTTON_LEFT
    _send(event)

func release() -> void:
    if down:
        _mouse(false)

func _move(new_point: Vector2) -> void:
    var old := point
    point = new_point.clamp(Vector2.ONE, SIZE - Vector2.ONE)
    pointer = true
    var event := InputEventMouseMotion.new()
    event.relative = point - old
    event.screen_relative = event.relative
    _send(event)

func _wheel(sign_y: int) -> void:
    for pressed: bool in [true, false]:
        var event := InputEventMouseButton.new()
        event.button_index = MOUSE_BUTTON_WHEEL_DOWN if sign_y > 0 else MOUSE_BUTTON_WHEEL_UP
        event.pressed = pressed
        _send(event)

func _cards() -> Array:
    if not is_instance_valid(room) or not is_instance_valid(room.gate_menu):
        return []
    return room.gate_menu._cards

func _gate_focus(step: int) -> void:
    var cards := _cards()
    if cards.is_empty():
        return
    var id: int = cards[0]["panel"].get_instance_id()
    if id != page_id:
        page_id = id
        row = 0
    row = posmod(row + step, cards.size())
    var panel: Control = cards[row]["panel"]
    hover = panel.get_global_rect()
    point = hover.get_center()
    pointer = false

func _tiles(parent: Node, bounds: Rect2, items: Array[Rect2]) -> void:
    for child in parent.get_children():
        if not child is Control or not child.visible:
            continue
        var box: Rect2 = child.get_global_rect()
        if child is Tiles.Tile and child.action.is_valid() and bounds.has_point(box.get_center()):
            items.append(box)
        var clip := bounds.intersection(box) if child.clip_contents else bounds
        if clip.has_area():
            _tiles(child, clip, items)

func _snap(direction: Vector2) -> bool:
    var sheet := _sheet()
    if sheet == null:
        return false
    var items: Array[Rect2] = []
    _tiles(sheet, Rect2(Vector2.ZERO, SIZE), items)
    var best := INF
    var pick := Rect2()
    for box in items:
        var diff := box.get_center() - point
        var ahead := diff.dot(direction)
        if ahead < 3.0:
            continue
        var cost := ahead + absf(diff.cross(direction)) * 2.8
        if cost < best:
            best = cost
            pick = box
    if not pick.has_area():
        return false
    _move(pick.get_center())
    hover = pick
    return true

func steer(direction: Vector2) -> void:
    if state() == "DEPLOYMENT":
        _gate_focus(int(direction.x + direction.y))
    elif not _snap(direction):
        hover = Rect2()
        _move(point + direction * 50.0)

func tabs(step: int) -> void:
    var sheet := _sheet()
    if sheet == null or down or editing():
        return
    sheet.go(TABS[posmod(TABS.find(sheet.here) + step, TABS.size())])
    hover = Rect2()
    point = SIZE * 0.5
    pointer = true

func enter(focus: String) -> void:
    if state() == "NEXUS" and room._rack_phase == 0:
        room._select_target(focus)

func back() -> void:
    release()
    if state() == "BASE":
        if room.power_view_active or (is_instance_valid(room.facility_system) and room.facility_system.is_menu_open()):
            if room.has_method("_on_android_back"):
                room._on_android_back()
        elif not room.scene_changing and room._boot_complete:
            room._enter_nexus()
    elif is_instance_valid(room):
        room._on_android_back()
    hover = Rect2()
    pointer = false

func start_game(high: bool = false) -> void:
    if state() != "START" or scene.busy or scene.has_node("SeraBootLogo"):
        return
    var start := scene.get_node_or_null("PublicStart") as Button
    if start == null or start.disabled:
        return
    if high and not Edition.demo():
        scene._choose(false, false, true)
    else:
        start.pressed.emit()

func accept() -> void:
    match state():
        "START":
            start_game()
        "NEXUS":
            if not pointer:
                enter("DEPLOYMENT")
            else:
                _mouse(true)
        "DEPLOYMENT":
            if pointer:
                _mouse(true)
            else:
                _gate_focus(0)
                if hover.has_area():
                    room._tap_deployment_boss(point)
                    _gate_focus(0)
        "": pass
        _:
            pointer = true
            _mouse(true)

func tick(dt: float, stick: Vector2, scroll: float, pad_mode: bool) -> void:
    var here := state()
    if here != previous:
        release()
        previous = here
        page_id = -1
        point = SIZE * 0.5
        hover = Rect2()
        pointer = here in ["CUSTOMIZE", "SYSTEM", "BASE", "TRAINING", "DATA ARCHIVE"]
    if here == "DEPLOYMENT" and not pointer:
        _gate_focus(0)
    if not pad_mode or here in ["", "START"]:
        return
    if stick != Vector2.ZERO:
        hover = Rect2()
        _move(point + stick * (310.0 + 830.0 * stick.length()) * minf(dt, 0.05))
    scroll_time = maxf(0.0, scroll_time - dt)
    if absf(scroll) > 0.5 and scroll_time <= 0.0 and not down:
        scroll_time = 0.13
        _wheel(1 if scroll > 0.0 else -1)
