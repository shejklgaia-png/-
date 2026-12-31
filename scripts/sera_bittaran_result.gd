extends Control
## One modal result, using only the already prepared settlement.
signal action_requested
const Materials = preload("res://scripts/sera_base_materials.gd")
const Economy = preload("res://scripts/sera_validation_economy.gd")
const BG = Color("#10191f")
const PANEL = Color("#18252e")
const EDGE = Color("#35505e")
const TEXT = Color("#e6eff3")
const MUTED = Color("#9bb5c1")
const ACCENT = Color("#8edbe8")
var action: Button
var status: Label
var content_box: VBoxContainer
var _pointer: int = -2
var _mouse_down: bool = false
var _boss_title: String

func _init(boss_title: String) -> void:
    _boss_title = boss_title

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    var bg := ColorRect.new()
    bg.color = BG
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for edge in ["left","right","top","bottom"]:
        margin.add_theme_constant_override("margin_"+edge,28)
    add_child(margin)
    var outer := VBoxContainer.new()
    outer.add_theme_constant_override("separation",12)
    margin.add_child(outer)
    _label(outer,"SERA   /   MISSION RESULT",20,MUTED)
    _label(outer,"討伐成功",48,ACCENT)
    _label(outer,_boss_title,25,TEXT)
    status = _label(outer,"報酬を保存しています",22,MUTED)
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    outer.add_child(scroll)
    content_box = VBoxContainer.new()
    content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content_box.add_theme_constant_override("separation",12)
    scroll.add_child(content_box)
    action = Button.new()
    action.text = "報酬を保存"
    action.custom_minimum_size.y = 78
    action.add_theme_font_size_override("font_size",26)
    action.add_theme_color_override("font_color",BG)
    action.add_theme_color_override("font_hover_color",BG)
    action.add_theme_color_override("font_pressed_color",BG)
    for key in ["normal","hover","pressed","focus"]:
        var style := StyleBoxFlat.new()
        style.bg_color = ACCENT
        style.set_corner_radius_all(5)
        action.add_theme_stylebox_override(key,style)
    action.pressed.connect(func(): action_requested.emit())
    outer.add_child(action)
    _label(outer,"検証モード V8  /  通常データには影響しません",18,MUTED)

func _label(parent: Control, value: String, font_size: int, color: Color) -> Label:
    var item := Label.new()
    item.text = value
    item.add_theme_font_size_override("font_size",font_size)
    item.add_theme_color_override("font_color",color)
    parent.add_child(item)
    return item

func _section(title: String) -> VBoxContainer:
    var panel := PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = PANEL
    style.border_color = EDGE
    style.set_border_width_all(1)
    style.set_corner_radius_all(5)
    for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
        style.set_content_margin(side,12)
    panel.add_theme_stylebox_override("panel",style)
    content_box.add_child(panel)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation",5)
    panel.add_child(box)
    _label(box,title,20,ACCENT)
    return box

func _row(parent: VBoxContainer, name_text: String, value: String) -> void:
    var row := HBoxContainer.new()
    parent.add_child(row)
    var name_label := _label(row,name_text,22,TEXT)
    name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var amount := _label(row,value,22,ACCENT)
    amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func present(receipt: Dictionary, saved: bool) -> void:
    for child in content_box.get_children():
        content_box.remove_child(child)
        child.queue_free()
    status.text = "保存済み   /   報酬を受領しました" if saved else "保存できませんでした。再試行してください。"
    status.add_theme_color_override("font_color",ACCENT if saved else Color("#ffb58e"))
    action.text = "NEXUS に帰還" if saved else "報酬の保存を再試行"
    if receipt.is_empty():
        _label(content_box,"報酬を準備できませんでした。",24,TEXT)
        return
    var state: Dictionary = receipt["state"]
    var last: Dictionary = state["last_reward"]
    var special := _section("固有素材  /  BOSS MATERIAL")
    for id in Economy.SPECIAL_NAMES:
        _row(special,Economy.SPECIAL_NAMES[id],"× %d" % int(last["special"].get(id,0)))
    var parts: Array = last.get("broken",[])
    _row(special,"頭部破壊 / 脚部破壊","%d / %d" % [int(parts.has("head")),int(last["special"]["bittaran_actuator"])])
    var direct := _section("戦闘報酬  /  MATERIAL")
    var direct_values: Array = last["direct"]
    for i in range(4):
        _row(direct,Materials.display_name(Economy.FAMILIES[i]+"_low"),"× %d" % int(direct_values[i]))
    var recovery_id: String = str(last.get("recovery_family","scrap")) + "_low"
    var notes: String = "BASE回収：%s +%d" % [Materials.display_name(recovery_id),int(last.get("base_bonus",0))]
    if bool(last.get("first",false)):
        notes += "   /   初回討伐追加を含む"
    _label(direct,notes,18,MUTED)
    var grid := _section("GRID  /  生産・資源")
    for id in last["grid"]:
        var amount: int = int(last["grid"][id])
        if amount > 0:
            _row(grid,Materials.display_name(id),"× %d" % amount)
    _row(grid,"原料獲得 / 加工 / 残量","%d / %d / %d" % [int(last.get("raw_received",0)),int(last.get("raw_processed",0)),int(last.get("raw_remaining",0))])
    var energy := _section("ENERGY  /  帰還精算")
    _row(energy,"外部エネルギー","+ %.2f EP" % float(last.get("external_ep",0)))
    _row(energy,"加工・配線消費","− %.2f EP" % (float(last.get("processing_ep",0))+float(last.get("maintenance_ep",0))))
    _row(energy,"帰還純増","+ %.2f EP" % float(last["ep_gain"]))
    _row(energy,"蓄電残量 / 容量","%.2f / %d" % [float(last.get("ep_balance",0)),int(last.get("capacity",0))])
    if float(last.get("overflow",0)) > 0:
        _label(energy,"容量超過 %.2f EP：製作後に精算" % float(last["overflow"]),18,MUTED)

# Raw touch is not converted to mouse by project.godot. Reserve only the
# action button's gesture; the ScrollContainer still receives scroll input.
func handle_action_pointer(event: InputEvent) -> bool:
    if action == null:
        return false
    var rect: Rect2 = action.get_global_rect()
    if event is InputEventScreenTouch:
        if event.pressed and rect.has_point(event.position):
            _pointer = event.index
            return true
        if not event.pressed and event.index == _pointer:
            _pointer = -2
            if rect.has_point(event.position):
                action_requested.emit()
            return true
    elif event is InputEventScreenDrag and event.index == _pointer:
        return true
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed and rect.has_point(event.position):
            _mouse_down = true
            return true
        if not event.pressed and _mouse_down:
            _mouse_down = false
            if rect.has_point(event.position):
                action_requested.emit()
            return true
    return false
