extends "res://scripts/sera_labo_touch_scroll.gd"
## A single set of native Button rows is shared by every equipment tab.
signal blueprint_pressed(blueprint: String)

const Catalog = preload("res://scripts/sera_prototype_catalog.gd")
const Icons = preload("res://scripts/sera_item_icons.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const LaboStats = preload("res://scripts/sera_labo_stats.gd")
const CardScene = preload("res://ui/labo/LaboEquipmentCard.tscn")
const MIN_SLOTS := 20
const CARD_HEIGHT := 160.0
const GAP := 9.0
const PITCH := CARD_HEIGHT + GAP

var entries: Array[String] = []
var virtual_slots := 0
var pool: Array[Button] = []
var _canvas: Control
var _first_row := -1
var _wide := false
var _active := false
var _summaries: Dictionary = {}

func _ready() -> void:
    name = "PrototypeGridScroll"
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_vertical = Control.SIZE_EXPAND_FILL
    horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    mouse_filter = Control.MOUSE_FILTER_STOP
    clip_contents = true
    _canvas = Control.new()
    _canvas.name = "PrototypeGrid"
    _canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _canvas.mouse_filter = Control.MOUSE_FILTER_PASS
    add_child(_canvas)
    get_v_scroll_bar().value_changed.connect(_refresh)
    resized.connect(_refresh)
    visibility_changed.connect(_on_visibility_changed)

func _on_visibility_changed() -> void:
    if not is_visible_in_tree():
        # Restoring a parked page resets its scroll before selecting the new tab.
        _active = false

func show_slot(slot_id: String) -> void:
    _active = false
    reset_touch_state()
    scroll_vertical = 0
    entries.clear()
    for id: String in Catalog.selectable_order(SeraSave.validation_mode):
        if Catalog.valid(id) and not Catalog.FIELD_ISSUE_D02.has(id) and (
                Catalog.PROTOTYPES[id]["slot"] == slot_id):
            entries.append(id)
    # Keep the original locked positions, and never cap longer weapon lists.
    virtual_slots = maxi(MIN_SLOTS, entries.size())
    _canvas.custom_minimum_size.y = virtual_slots * PITCH - GAP
    _first_row = -1
    _active = true
    _refresh()

func _refresh(_scroll_value: float = 0.0) -> void:
    if not _active or not is_visible_in_tree() or size.y <= 0.0:
        return
    # Include partially clipped rows and a spare row on either side.
    var needed := mini(virtual_slots, ceili(size.y / PITCH) + 3)
    var first := clampi(floori(scroll_vertical / PITCH) - 1, 0, virtual_slots - needed)
    var wide := get_viewport().get_visible_rect().size.x >= 500.0
    var force := _first_row == -1 or _wide != wide or pool.size() != needed
    if first == _first_row and not force:
        return
    var advancing := not force and first > _first_row
    _wide = wide
    _first_row = first
    while pool.size() < needed:
        pool.append(_make_card())
    while pool.size() > needed:
        var spare: Button = pool.pop_back()
        var old_row := spare.get_parent() as HBoxContainer
        _canvas.remove_child(old_row)
        old_row.queue_free()
    for offset: int in range(needed):
        var index: int = first + offset
        # Adjacent windows share the same controls, text and pending artwork.
        var card := pool[index % needed]
        if not force and int(card.get_meta("slot_index", -1)) == index:
            continue
        var row := card.get_parent() as HBoxContainer
        # Keep accessibility order aligned with the screen as rows wrap.
        var target: int = needed - 1 if advancing else offset
        if row.get_index() != target:
            _canvas.move_child(row, target)
        row.position.y = index * PITCH
        _bind_card(card, index)

func _make_card() -> Button:
    var row := HBoxContainer.new()
    row.name = "CardRow_%d" % pool.size()
    _canvas.add_child(row)
    row.anchor_right = 1.0
    row.offset_right = 0.0
    row.offset_bottom = CARD_HEIGHT
    var card := CardScene.instantiate() as Button
    card.text = ""
    card.custom_minimum_size = Vector2(108.0, CARD_HEIGHT)
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    card.mouse_filter = Control.MOUSE_FILTER_STOP
    for state in ["normal", "hover", "pressed", "disabled"]:
        card.add_theme_stylebox_override(state, LaboSkin.card_style(state))
    row.add_child(card)
    card.button_down.connect(_card_down.bind(card))
    card.pressed.connect(_card_pressed.bind(card))
    var art := card.get_node("CardContent/Row/ItemArt") as TextureRect
    art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    var title := card.get_node("CardContent/Row/TextStack/ItemTitle") as Label
    var info := card.get_node("CardContent/Row/TextStack/ItemInfo") as Label
    info.add_theme_constant_override("line_spacing", 3)
    var line := ColorRect.new()
    line.name = "NameUnderline"
    line.color = LaboSkin.NAME_UNDERLINE_COLOR
    line.mouse_filter = Control.MOUSE_FILTER_IGNORE
    title.add_child(line)
    title.resized.connect(_refresh_underline.bind(title, card), CONNECT_DEFERRED)
    var serial := _add_caption(card, "UnitSerial", Control.PRESET_TOP_RIGHT)
    serial.offset_left = -128.0
    serial.offset_right = -10.0
    serial.offset_top = 3.0
    serial.offset_bottom = 19.0
    serial.add_theme_color_override("font_color", Color("#a5c8d3"))
    var edge := ColorRect.new()
    edge.name = "CardSignalRail"
    edge.position = Vector2(3.0, 23.0)
    edge.size = Vector2(4.0, CARD_HEIGHT - 46.0)
    edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(edge)
    var footer := _add_caption(card, "CardSystemState", Control.PRESET_BOTTOM_RIGHT)
    footer.offset_left = -251.0
    footer.offset_right = -15.0
    footer.offset_top = -27.0
    footer.offset_bottom = -8.0
    return card

func _add_caption(card: Button, key: String, preset: Control.LayoutPreset) -> Label:
    var label := Label.new()
    label.name = key
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.add_theme_font_override("font", LaboSkin.tracked_data_font())
    label.add_theme_font_size_override("font_size", 12)
    card.add_child(label)
    label.set_anchors_preset(preset)
    return label

func _refresh_underline(title: Label, card: Button) -> void:
    if not is_instance_valid(card):
        return
    if card.disabled:
        (title.get_node("NameUnderline") as ColorRect).hide()
    else:
        LaboSkin.refresh_name_underline(title)

func _bind_card(card: Button, index: int) -> void:
    var locked := index >= entries.size()
    var id := "" if locked else entries[index]
    var number := "%02d" % (index + 1)
    var title := "—  LOCKED SLOT  —" if locked else str(Catalog.PROTOTYPES[id]["name"])
    if not locked and not _summaries.has(id):
        _summaries[id] = LaboStats.baseline(id).replace("\n", " / ")
    var info: String = "POSITION %s  /  UNAVAILABLE" % number if locked else _summaries[id]
    var restyle := not card.has_meta("slot_index") or card.disabled != locked
    card.set_meta("slot_index", index)
    card.set_meta("blueprint", id)
    card.name = "LockedCraftSlot_" + number if locked else "PrototypeIcon_" + id
    card.disabled = locked
    if locked:
        if card.has_meta("action_id"):
            card.remove_meta("action_id")
    else:
        card.set_meta("action_id", "Choose_" + id)
    card.set_accessibility_name(title + "\n" + info)
    card.tooltip_text = title + " / " + info
    var title_label := card.get_node("CardContent/Row/TextStack/ItemTitle") as Label
    var info_label := card.get_node("CardContent/Row/TextStack/ItemInfo") as Label
    if restyle:
        title_label.add_theme_font_override("font",
            LaboSkin.tracked_display_font() if locked else LaboSkin.equipment_font())
        title_label.add_theme_color_override("font_color",
            Color("#8da9b5") if locked else Color("#eaf4f5"))
        info_label.add_theme_font_override("font",
            LaboSkin.tracked_data_font() if locked else LaboSkin.stats_font())
        info_label.add_theme_font_size_override("font_size", 17 if locked else 20)
        info_label.add_theme_color_override("font_color",
            Color("#587786") if locked else Color("#e0f4f6"))
        var edge := card.get_node("CardSignalRail") as ColorRect
        edge.color = Color("#3b5a66") if locked else Color("#90eeea")
        var footer := card.get_node("CardSystemState") as Label
        footer.text = "ACCESS / LOCKED" if locked else "SCHEMATIC / AVAILABLE"
        footer.add_theme_color_override("font_color", Color("#5a7c89") if locked else Color("#80d9db"))
    title_label.add_theme_font_size_override("font_size",
        (24 if _wide else 22) if locked else (28 if _wide else 24))
    title_label.text = title
    info_label.text = info.trim_prefix("基礎ステータス / ")
    _refresh_underline(title_label, card)
    var serial := card.get_node("UnitSerial") as Label
    serial.text = "SLOT / " + number if locked else "UNIT / " + id
    var art := card.get_node("CardContent/Row/ItemArt") as TextureRect
    art.texture = null
    art.visible = not locked
    if not locked:
        if Icons.card_icon_cached(id, true):
            art.texture = Icons.equipment_icon(id, "craft")
        elif not card.has_meta("icon_pending"):
            # One pending job per physical card, even during a long fling.
            card.set_meta("icon_pending", true)
            SeraRuntimePerf.enqueue_ui_job(card, _load_current_icon.bind(card))

func _load_current_icon(card: Button) -> void:
    card.remove_meta("icon_pending")
    if not _active or not card.is_visible_in_tree() or card.disabled:
        return
    var art := card.get_node("CardContent/Row/ItemArt") as TextureRect
    if art.texture == null:
        # Resolve the current binding at execution, never the recycled row's old ID.
        art.texture = Icons.equipment_icon(str(card.get_meta("blueprint")), "craft")

func _card_down(card: Button) -> void:
    card.set_meta("pressed_id", card.get_meta("blueprint"))

func _card_pressed(card: Button) -> void:
    var id := str(card.get_meta("blueprint"))
    var pressed_id := str(card.get_meta("pressed_id", id))
    if card.has_meta("pressed_id"):
        card.remove_meta("pressed_id")
    if not _active or not touch_scroll_enabled or touch_drag_consumed() or card.disabled:
        return
    if not id.is_empty() and pressed_id == id:
        blueprint_pressed.emit(id)
