extends Control
const Economy = preload("res://scripts/sera_validation_economy.gd")
const Materials = preload("res://scripts/sera_base_materials.gd")
var body: VBoxContainer
var status: Label
var quota_inputs: Array[SpinBox] = []
var support_inputs: Dictionary = {}
var message: String = ""

func _ready() -> void:
    var background := ColorRect.new()
    background.color = Color("#10191f")
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(background)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for edge in ["left","right","top","bottom"]:
        margin.add_theme_constant_override("margin_"+edge,18)
    add_child(margin)
    var outer := VBoxContainer.new()
    outer.add_theme_constant_override("separation",12)
    margin.add_child(outer)
    var title := Label.new()
    title.text = "GRID / 検証モード V8"
    title.add_theme_font_size_override("font_size",32)
    outer.add_child(title)
    var back := Button.new()
    back.text = "BASEに戻る"
    back.custom_minimum_size.y = 64
    back.pressed.connect(_back)
    outer.add_child(back)
    status = Label.new()
    status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status.add_theme_font_size_override("font_size",22)
    outer.add_child(status)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    outer.add_child(scroll)
    body = VBoxContainer.new()
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation",12)
    scroll.add_child(body)
    _refresh()

func _back() -> void:
    get_tree().change_scene_to_file("res://scenes/base_exploration.tscn")

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        _back.call_deferred()

func _line(value: String) -> void:
    var label := Label.new()
    label.text = value
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    label.add_theme_font_size_override("font_size",22)
    body.add_child(label)

func _button(value: String, action: Callable, disabled: bool = false) -> void:
    var b := Button.new()
    b.text = value
    b.custom_minimum_size.y = 64
    b.add_theme_font_size_override("font_size",22)
    b.disabled = disabled
    b.pressed.connect(action)
    body.add_child(b)

func _cost(recipe: Dictionary) -> String:
    if recipe.is_empty():
        return "上限"
    var lines: PackedStringArray = []
    var stock: Dictionary = SeraSave.get_material_inventory()
    for id in recipe["materials"]:
        lines.append("%s %d/%d" % [Materials.display_name(id),int(stock.get(id,0)),int(recipe["materials"][id])])
    lines.append("EP %.2f/%d" % [float(SeraSave.get_validation_state().get("ep",0.0)),int(recipe["ep"])])
    return " / ".join(lines)

func _refresh() -> void:
    for child in body.get_children():
        body.remove_child(child)
        child.queue_free()
    quota_inputs.clear()
    support_inputs.clear()
    var state: Dictionary = SeraSave.get_validation_state()
    var side: int = int(state.get("side",10))
    var active: int = int(state.get("profile",10))
    status.text = "%d勝   %.2f / %d EP   原料 %d" % [int(state.get("wins",0)),float(state.get("ep",0.0)),Economy.storage_capacity(state),int(state.get("raw",0))]
    if not message.is_empty():
        status.text += "\n" + message
    _line("固定構成による経済検証。自由配置・経路の再計算は未対応。ビットタラン原料12単位までを配分します。")
    _line("解放 %d×%d / 稼働構成 %d×%d" % [side,side,active,active])
    if side < 18:
        var expansion: Dictionary = Economy.expansion_recipe(side+2)
        _line("盤面拡張 %d×%d\n%s" % [side+2,side+2,_cost(expansion)])
        _button("拡張を購入",_expand)
    for s in [10,12,14,16,18]:
        if s > side:
            continue
        var quote: Dictionary = Economy.layout_missing_cost(s,state.get("owned",{}))
        _line("%d×%d 構成 / 不足設備の建造費\n%s" % [s,s,_cost(quote)])
        _button("稼働中" if s == active else "不足設備を建造して適用",_activate.bind(s),s == active)
    var profile: Dictionary = Economy.active_profile(state)
    _line("生産設定（合計12以内）")
    var quotas: Array = state.get("allocation",profile["allocation"])
    for i in range(profile["nodes"].size()):
        var code: String = str(profile["nodes"][i])
        var row := HBoxContainer.new()
        body.add_child(row)
        var label := Label.new()
        label.text = code + "  原料投入"
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        label.add_theme_font_size_override("font_size",22)
        row.add_child(label)
        var input := SpinBox.new()
        input.min_value = 0
        input.max_value = Economy.PROCESS_CAP[int(code.right(1))-1]
        input.step = 1
        input.value = int(quotas[i]) if i < quotas.size() else 0
        input.custom_minimum_size = Vector2(150,58)
        row.add_child(input)
        quota_inputs.append(input)
    _button("原料配分を保存",_save_quotas)
    _line("戦闘支援 / 最大3種類（出撃時にEP消費）")
    for code in profile["support"]:
        var check := CheckBox.new()
        check.text = "%s  %d EP" % [code,Economy.SUPPORT_EP[code]]
        check.button_pressed = state.get("support",[]).has(code)
        check.custom_minimum_size.y = 54
        body.add_child(check)
        support_inputs[code] = check
    if not support_inputs.is_empty():
        _button("戦闘支援を保存",_save_support)
    _line(SeraSave.validation_special_text())
    var last: Dictionary = state.get("last_reward",{})
    if not last.is_empty():
        _line("前回報酬：直接 %s / GRID %s\n帰還純増 %.2f EP" % [str(last.get("direct",[])),str(last.get("grid",{})),float(last.get("ep_gain",0.0))])
    if bool(state.get("pending",false)):
        _line("帰還精算中：製作・建造の支払い後、蓄電上限を確定できます。")
        _button("精算を終了（容量超過分を破棄）",_finish)

func _expand() -> void:
    message = "拡張しました" if SeraSave.validation_expand() else "必要素材・EPが不足しています"
    _refresh()

func _activate(side: int) -> void:
    message = "構成を適用しました" if SeraSave.validation_activate_profile(side) else "必要素材・EPが不足しています"
    _refresh()

func _save_quotas() -> void:
    var values: Array = []
    for spin in quota_inputs:
        values.append(int(spin.value))
    message = "原料配分を保存しました" if SeraSave.validation_set_allocation(values) else "合計12以内にしてください"
    _refresh()

func _save_support() -> void:
    var values: Array = []
    for code in support_inputs:
        if support_inputs[code].button_pressed:
            values.append(code)
    message = "戦闘支援を保存しました" if SeraSave.validation_set_support(values) else "最大3種類です"
    _refresh()

func _finish() -> void:
    message = "精算を終了しました" if SeraSave.validation_finish_settlement() else "保存できませんでした"
    _refresh()
