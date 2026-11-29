extends Panel
## Raw touch editor: does not rely on mouse emulation (disabled on Android).
const Paint = preload("res://scripts/sera_equipment_paint.gd")
const SLOT_LABELS = ["頭部", "胴体", "脚部", "腕部", "ブースター", "右武器", "左武器"]
var rig: Node3D
var save: Node
var slot_index: int = 0
var group_index: int = 0
var groups: Array = []
var controls: Dictionary = {}
var hsv: Vector3 = Vector3(0, 0, 1)
var roughness: float = -1.0
var metallic: float = -1.0
var color_hex: String = ""
var drag_id: int = -1
var drag_field: String = ""
var mouse_drag: bool = false

func open(target: Node3D, profile: Node) -> void:
    rig = target
    save = profile
    drag_id = -1
    drag_field = ""
    mouse_drag = false
    if controls.is_empty():
        _build()
    visible = true
    _refresh_groups()

func _build() -> void:
    name = "EquipmentPaint"
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#122b39")
    style.border_color = Color("#55798a")
    style.set_border_width_all(2)
    add_theme_stylebox_override("panel", style)
    for id in ["title", "slot_prev", "slot", "slot_next", "group_prev", "group", "group_next",
            "h", "s", "v", "rough", "metal", "reset", "close"]:
        var label := Label.new()
        label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        label.add_theme_font_size_override("font_size", 19)
        label.clip_text = true
        add_child(label)
        controls[id] = label
    for id in ["slot_prev", "group_prev"]:
        controls[id].text = "‹"
    for id in ["slot_next", "group_next"]:
        controls[id].text = "›"
    controls["title"].text = "PAINT / SAVEで保存"
    controls["reset"].text = "素材リセット"
    controls["close"].text = "閉じる"
    resized.connect(_layout)
    _layout()

func _layout() -> void:
    if controls.is_empty():
        return
    var w: float = size.x
    var h: float = size.y / 9.0
    _place("title", 0, 0, w, h)
    for row in range(2):
        var id: String = "slot" if row == 0 else "group"
        _place(id + "_prev", 0, (row + 1) * h, w * 0.15, h)
        _place(id, w * 0.15, (row + 1) * h, w * 0.70, h)
        _place(id + "_next", w * 0.85, (row + 1) * h, w * 0.15, h)
    var fields: Array = ["h", "s", "v", "rough", "metal"]
    for i in range(fields.size()):
        _place(fields[i], 8, (i + 3) * h, w - 16, h)
    _place("reset", 0, 8 * h, w * 0.60, h)
    _place("close", w * 0.60, 8 * h, w * 0.40, h)
    queue_redraw()

func _place(id: String, x: float, y: float, w: float, h: float) -> void:
    var label: Label = controls[id]
    label.position = Vector2(x, y)
    label.size = Vector2(w, h)

func _refresh_groups() -> void:
    groups = Paint.groups_for(rig, Paint.SLOTS[slot_index])
    group_index = 0
    _load_group()

func _load_group() -> void:
    var edit: Dictionary = {}
    if not groups.is_empty():
        var settings: Dictionary = save.call("get_equipment_paint")
        edit = settings.get(groups[group_index]["key"], {})
    color_hex = str(edit.get("color", ""))
    var c: Color = Color.WHITE if color_hex.is_empty() else Color.html(color_hex)
    hsv = Vector3(c.h, c.s, c.v)
    roughness = float(edit.get("roughness", -1.0))
    metallic = float(edit.get("metallic", -1.0))
    _refresh_labels()

func _refresh_labels() -> void:
    controls["slot"].text = SLOT_LABELS[slot_index]
    controls["group"].text = "対象なし" if groups.is_empty() else "%d/%d %s" % [
        group_index + 1, groups.size(), groups[group_index]["label"]]
    controls["h"].text = "色相 %.0f°" % (hsv.x * 360)
    controls["s"].text = "彩度 %.0f%%" % (hsv.y * 100)
    controls["v"].text = "明度 %.0f%%" % (hsv.z * 100)
    controls["rough"].text = "粗さ 標準" if roughness < 0 else "粗さ %.0f%%" % (roughness * 100)
    controls["metal"].text = "金属感 標準" if metallic < 0 else "金属感 %.0f%%" % (metallic * 100)
    queue_redraw()

func _draw() -> void:
    if controls.is_empty():
        return
    for id in ["h", "s", "v", "rough", "metal"]:
        var label: Label = controls[id]
        var rect := Rect2(label.position + Vector2(2, 3), label.size - Vector2(4, 6))
        draw_rect(rect, Color("#284454"))
        var val: float = 0.0
        match id:
            "h": val = hsv.x
            "s": val = hsv.y
            "v": val = hsv.z
            "rough": val = maxf(roughness, 0.0)
            "metal": val = maxf(metallic, 0.0)
        if id == "h":
            for i in range(24):
                var seg := Rect2(rect.position + Vector2(rect.size.x * i / 24.0, rect.size.y - 8),
                    Vector2(rect.size.x / 24.0 + 1, 8))
                draw_rect(seg, Color.from_hsv(float(i) / 24.0, 0.8, 0.9))
            draw_line(rect.position + Vector2(rect.size.x * val, 0),
                rect.position + Vector2(rect.size.x * val, rect.size.y), Color.WHITE, 3)
        else:
            draw_rect(Rect2(rect.position + Vector2(0, rect.size.y - 8),
                Vector2(rect.size.x * val, 8)), Color("#7ec6d7"))
    var swatch: Label = controls["title"]
    draw_rect(Rect2(Vector2(7, 7), Vector2(22, maxf(8, swatch.size.y - 14))),
        Color.from_hsv(hsv.x, hsv.y, hsv.z))

func _apply(field: String, x: float) -> void:
    if groups.is_empty():
        return
    var label: Label = controls[field]
    var value: float = clampf((x - label.position.x) / maxf(label.size.x, 1), 0.0, 1.0)
    match field:
        "h": hsv.x = minf(value, 0.99999)
        "s": hsv.y = value
        "v": hsv.z = value
        "rough": roughness = value
        "metal": metallic = value
    if field in ["h", "s", "v"]:
        color_hex = Color.from_hsv(hsv.x, hsv.y, hsv.z).to_html(false)
    if bool(save.call("set_equipment_paint", groups[group_index]["key"],
            {"color": color_hex, "roughness": roughness, "metallic": metallic})):
        Paint.apply_to_rig(rig, Paint.SLOTS[slot_index])
    _refresh_labels()

func _press(point: Vector2) -> void:
    drag_field = ""
    for id in controls:
        var label: Label = controls[id]
        if not Rect2(label.position, label.size).has_point(point):
            continue
        match id:
            "slot_prev", "slot_next":
                slot_index = posmod(slot_index + (-1 if id == "slot_prev" else 1), Paint.SLOTS.size())
                _refresh_groups()
            "group_prev", "group_next":
                if not groups.is_empty():
                    group_index = posmod(group_index + (-1 if id == "group_prev" else 1), groups.size())
                    _load_group()
            "h", "s", "v", "rough", "metal":
                drag_field = id
                _apply(id, point.x)
            "reset":
                if not groups.is_empty() and bool(save.call("set_equipment_paint", groups[group_index]["key"], {})):
                    Paint.apply_to_rig(rig, Paint.SLOTS[slot_index])
                    _load_group()
            "close":
                hide()
        return

func route_input(event: InputEvent) -> bool:
    if not visible:
        return false
    var rect: Rect2 = get_global_rect()
    if event is InputEventScreenTouch:
        if event.pressed and drag_id == -1 and rect.has_point(event.position):
            drag_id = event.index
            _press(event.position - rect.position)
            return true
        if event.index == drag_id:
            if not event.pressed:
                drag_id = -1
                drag_field = ""
            return true
    elif event is InputEventScreenDrag and event.index == drag_id:
        if not drag_field.is_empty():
            _apply(drag_field, event.position.x - rect.position.x)
        return true
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed and rect.has_point(event.position):
            mouse_drag = true
            _press(event.position - rect.position)
            return true
        if mouse_drag:
            mouse_drag = false
            drag_field = ""
            return true
    elif event is InputEventMouseMotion and mouse_drag:
        if not drag_field.is_empty():
            _apply(drag_field, event.position.x - rect.position.x)
        return true
    return false
