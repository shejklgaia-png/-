extends Panel
## 塗装のシート。画面の上で機体を見ながら、下で「部位 → 7つの区分 → 色」の順に選ぶ。
## 塗装は部位に付くので、パーツや武器を替えても引き継がれる。「デフォルトに戻す」で、選んだ範囲の塗装をすべて消す。
##
## 色はカラーパレットから選ぶ。細かく作りたい時だけ、カラーサークルを出す（最初は隠れている）。
## 開閉・カメラ・操作帯・左利きの並びは、パーツ一覧（sera_customize_sheet.gd）のものを借りる。
## 塗った結果はその場で機体に出て、NEXUSのSAVEで保存される。
## タッチは親が route_input へ渡す（Androidではマウスの代わりをさせていない）。
const Paint = preload("res://scripts/sera_equipment_paint.gd")
const Zones = preload("res://scripts/sera_paint_zones.gd")
const Weapons = preload("res://scripts/sera_paint_weapons.gd")
const Tiles = preload("res://scripts/sera_customize_tiles.gd")
const Parts = preload("res://scripts/sera_paint_parts.gd")

const SIDE := 14.0
const GAP := 8.0
const BAR := 72.0
const BAR_WIDTHS: Array[float] = [0.0, 96.0, 176.0, 148.0, 104.0] # 0は残り全部
const HEADER := 58.0
const SCOPE := 54.0
const TABS := 96.0
const FINISH := 54.0
const CELL_GAP := 6.0
const COLUMNS := 8
const SLOP := 16.0
const GUARD_MSEC := 280
const APPLY_EVERY := 0.05 # 指でなぞっている間、機体へ色を移す間隔
const FLASH := 0.45 # 区分を選んだ時、その場所を光らせて見せる時間
const MOUSE := -10
const NO_FINGER := -99
const SETTINGS := "user://sera_settings.cfg"
const BODY: Array[String] = ["head", "torso", "arms", "legs", "booster"]
const SLOTS: Array[String] = ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]
const SCOPES: Array[String] = ["", "head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]
const SCOPE_LABELS := {"": "全身", "head": "頭部", "torso": "胴部", "arms": "腕部", "legs": "脚部",
    "booster": "ブースター", "weapon_r": "右手武器", "weapon_l": "左手武器"}

var host: Node
var opened := false
var scope := "" # 空は全身（武器は含めない）
var zone := 1

var _sheet: Control # カメラと操作帯を貸してくれるパーツ一覧
var _now: Dictionary = {} # 部位 -> {区分: 今の色}
var _undo: Array[Dictionary] = []
var _gesture: Dictionary = {} # なぞり始める前の設定
var _dirty: Dictionary = {}
var _apply_wait := 0.0
var _flash_left := 0.0
var _message_left := 0.0
var _guard_until := 0
var _wheel_shown := false
var _hsv := Vector3(0.0, 0.0, 1.0)

var _header: Tiles.SheetHeader
var _scope_tabs: Array[Parts.Word] = []
var _zone_tabs: Array[Parts.ZoneTab] = []
var _finish_tabs: Array[Parts.Word] = []
var _view: Control
var _canvas: Control
var _rail: ColorRect
var _swatches: Array[Parts.Swatch] = []
var _made: Array[Parts.Swatch] = [] # パレットに無い、サークルで作った色
var _made_title: Tiles.Heading
var _wheel: Parts.Wheel
var _bright: Parts.Dial
var _gloss: Parts.Dial
var _metal: Parts.Dial
var _sample: Parts.Sample
var _undo_button: Tiles.Command
var _restore_button: Tiles.Command
var _default_button: Tiles.Command
var _wheel_button: Tiles.Command
var _close_button: Tiles.Command

var _finger := NO_FINGER
var _touching := ""
var _from := Vector2.ZERO
var _last := Vector2.ZERO
var _moved := false
var _held: Tiles.Tile
var _held_at := 0
var _dial: Control
var _scroll := 0.0
var _content := 0.0
var _offset := 0.0
var _slide: Tween


func _init() -> void:
    name = "EquipmentPaint"
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    hide()
    set_process(false)
    # 画面を離れる時はhostが直接隠す。借りたカメラと操作帯は、その時にも必ず返す。
    visibility_changed.connect(func() -> void:
        if not visible and opened:
            _give_back())


# ---------------------------------------------------------------- 部品

func _build() -> void:
    var face := StyleBoxFlat.new()
    face.bg_color = Color("#0e1c26")
    face.border_color = Tiles.LINE
    face.border_width_top = 2
    face.corner_radius_top_left = 16
    face.corner_radius_top_right = 16
    add_theme_stylebox_override("panel", face)
    _header = Tiles.SheetHeader.new()
    _header.title = "塗装"
    add_child(_header)
    for id in SCOPES:
        var tab := Parts.Word.new()
        tab.title = SCOPE_LABELS[id]
        tab.action = _pick_scope.bind(id)
        add_child(tab)
        _scope_tabs.append(tab)
    for i in range(Zones.ZONES.size()):
        var tab := Parts.ZoneTab.new()
        tab.title = Zones.LABELS[i]
        tab.action = _pick_zone.bind(i + 1)
        add_child(tab)
        _zone_tabs.append(tab)
    for i in range(Parts.FINISHES.size()):
        var tab := Parts.Word.new()
        tab.title = Parts.FINISHES[i]["name"]
        tab.action = _pick_finish.bind(i)
        add_child(tab)
        _finish_tabs.append(tab)
    _view = _plain(self)
    _view.clip_contents = true
    _canvas = _plain(_view)
    for row: Array in Parts.PALETTE:
        for entry: Array in row:
            _swatches.append(_swatch(entry[0], Color.html(entry[1]), row == Parts.PALETTE.back()))
    _made_title = Tiles.Heading.new()
    _made_title.title = "作った色"
    _canvas.add_child(_made_title)
    _rail = ColorRect.new()
    _rail.color = Color(Tiles.ACCENT, 0.55)
    _rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_rail)
    _wheel = Parts.Wheel.new()
    add_child(_wheel)
    _sample = Parts.Sample.new()
    add_child(_sample)
    _bright = _slider("明るさ")
    _gloss = _slider("つや")
    _metal = _slider("金属感")
    _undo_button = _command("undo", "元に戻す", _undo_last)
    _restore_button = _command("restore", "元の色", _restore)
    _default_button = _command("default", "デフォルトに戻す", _back_to_default)
    _wheel_button = _command("wheel", "カラーサークル", _toggle_wheel)
    _close_button = _command("close", "閉じる", close)
    _close_button.chosen = true
    var settings := ConfigFile.new()
    if settings.load(SETTINGS) == OK:
        _wheel_shown = bool(settings.get_value("paint", "color_circle", false))


func _plain(parent: Control) -> Control:
    var node := Control.new()
    node.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(node)
    return node


func _command(icon: String, title: String, action: Callable) -> Tiles.Command:
    var button := Tiles.Command.new()
    button.icon = icon
    button.title = title
    button.action = action
    add_child(button)
    return button


func _slider(title: String) -> Parts.Dial:
    var slider := Parts.Dial.new()
    slider.title = title
    add_child(slider)
    return slider


func _swatch(title: String, color: Color, metal: bool) -> Parts.Swatch:
    var cell := Parts.Swatch.new()
    cell.title = title
    cell.color = color
    cell.metal = metal
    cell.action = _pick_color.bind(cell)
    _canvas.add_child(cell)
    return cell


# ---------------------------------------------------------------- 開閉

func open(nexus: Node) -> void:
    host = nexus
    _sheet = host.customize_part_picker
    if opened or _sheet == null or not _sheet.lend_stage():
        return
    if _header == null:
        _build()
        _sheet.stage_recalled.connect(hide)
    opened = true
    _guard_until = Time.get_ticks_msec() + GUARD_MSEC
    _undo.clear()
    _message_left = 0.0
    _scroll = 0.0
    show()
    move_to_front()
    set_process(true)
    _read_colors()
    if _is_bare(scope): # 前に塗っていた武器を、もう持っていない
        scope = ""
    if not _has_zone(zone):
        zone = _first_zone()
    _look()
    _layout()
    _refresh()
    _slide_to(size.y, 0.0, 0.18)


func close() -> void:
    if not opened:
        return
    _guard_until = Time.get_ticks_msec() + GUARD_MSEC
    _give_back()
    _slide_to(_offset, size.y, 0.14, hide)


func _give_back() -> void:
    opened = false
    _drop_touch()
    _flash_left = 0.0
    _apply_now(SLOTS)
    set_process(false)
    _sheet.close()


## Androidの戻る操作。閉じている途中の操作は受け流す。
func step_back() -> bool:
    if not visible:
        return false
    close()
    return true


func after_host_layout() -> void:
    if opened and visible:
        _layout()


func _slide_to(from: float, to: float, seconds: float, done := Callable()) -> void:
    if _slide != null and _slide.is_valid():
        _slide.kill()
    _slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _slide.tween_method(_set_offset, from, to, seconds)
    _set_offset(from)
    if done.is_valid():
        _slide.finished.connect(done)


func _set_offset(value: float) -> void:
    _offset = maxf(0.0, value)
    position = Vector2(0.0, host.hud.size.y - size.y + _offset)


# ---------------------------------------------------------------- 配置

func _layout() -> void:
    size = Vector2(host.hud.size.x, _sheet._sheet_height())
    _set_offset(_offset)
    var inner := size.x - SIDE * 2.0
    _sheet._fit(_header, Rect2(0.0, 0.0, size.x, HEADER))
    _row(_scope_tabs, Rect2(SIDE, HEADER + 4.0, inner, SCOPE), CELL_GAP, _scope_widths(inner))
    var bar_y: float = size.y - _sheet._bar_room()
    var areas: Array[Rect2] = _sheet._spread(BAR_WIDTHS, bar_y)
    var buttons: Array[Control] = [
        _undo_button, _restore_button, _default_button, _wheel_button, _close_button]
    for i in range(buttons.size()):
        _sheet._fit(buttons[i], areas[i])
    var floor_y := bar_y - GAP - TABS
    _row(_zone_tabs, Rect2(SIDE, floor_y, inner, TABS), 4.0)
    for tab in _finish_tabs:
        tab.visible = not _wheel_shown # サークルを出している間は、つまみで決める
    if not _wheel_shown:
        floor_y -= GAP + FINISH
        _row(_finish_tabs, Rect2(SIDE, floor_y, inner, FINISH))
    var top := HEADER + 4.0 + SCOPE + GAP
    for node: Control in [_wheel, _sample, _bright, _gloss, _metal]:
        node.visible = _wheel_shown
    if _wheel_shown:
        var side := clampf((floor_y - top) * 0.46, 236.0, 320.0)
        var beside := inner - side - 18.0
        var left: bool = host.system_left_handed
        _sheet._fit(_wheel, Rect2(SIDE if left else SIDE + beside + 18.0, top, side, side))
        var x := SIDE + side + 18.0 if left else SIDE
        var step := side / 4.0
        _sheet._fit(_sample, Rect2(x, top, beside, step - 6.0))
        var sliders: Array[Parts.Dial] = [_bright, _gloss, _metal]
        for i in range(sliders.size()):
            _sheet._fit(sliders[i], Rect2(x, top + step * (i + 1), beside, step))
        top += side + GAP + 2.0
    _view.position = Vector2(SIDE, top)
    _view.size = Vector2(inner, maxf(60.0, floor_y - GAP - top))
    _place_swatches()


## 横1列に並べる。widths が無ければ同じ幅にする。
func _row(tabs: Array, area: Rect2, gap := CELL_GAP, widths: Array[float] = []) -> void:
    var x := area.position.x
    for i in range(tabs.size()):
        var width := widths[i] if not widths.is_empty() else (area.size.x - gap * (tabs.size() - 1)) / tabs.size()
        _sheet._fit(tabs[i], Rect2(x, area.position.y, width, area.size.y))
        x += width + gap


## 部位のボタンの幅。文字の長さに合わせ、短い名前も押しやすい幅を保つ。
func _scope_widths(room: float) -> Array[float]:
    var widths: Array[float] = []
    var spare := room - CELL_GAP * (_scope_tabs.size() - 1)
    for tab in _scope_tabs:
        widths.append(maxf(tab.natural_width(), 72.0))
        spare -= widths.back()
    for i in range(widths.size()):
        widths[i] += spare / widths.size()
    return widths


## 枠に入る限り大きく並べる。入り切らない画面では、上下に流して選ぶ。
func _place_swatches() -> void:
    var rows := ceili(float(_swatches.size()) / COLUMNS)
    var extra := 0.0 if _made.is_empty() else Tiles.Heading.HEIGHT + 6.0
    var lines := rows + ceili(float(_made.size()) / COLUMNS)
    var cell := Vector2((_view.size.x - CELL_GAP * (COLUMNS - 1)) / COLUMNS,
        clampf((_view.size.y - extra + CELL_GAP) / lines - CELL_GAP, 46.0, 92.0))
    var y := 0.0
    for group: Array in [_swatches, _made]:
        if group == _made:
            _made_title.visible = not _made.is_empty()
            _sheet._fit(_made_title, Rect2(0.0, y, _view.size.x, Tiles.Heading.HEIGHT))
            y += extra
        for i in range(group.size()):
            _sheet._fit(group[i], Rect2(Vector2(i % COLUMNS, floori(float(i) / COLUMNS))
                * (cell + Vector2.ONE * CELL_GAP) + Vector2(0.0, y), cell))
        y += ceilf(float(group.size()) / COLUMNS) * (cell.y + CELL_GAP)
    _content = y - CELL_GAP
    _scroll_to(_scroll)


func _scroll_to(value: float) -> void:
    _scroll = clampf(value, 0.0, maxf(0.0, _content - _view.size.y))
    _canvas.position.y = roundf(-_scroll)
    _rail.visible = _content > _view.size.y + 1.0
    _rail.size = Vector2(4.0, _view.size.y * _view.size.y / maxf(1.0, _content))
    _rail.position = Vector2(size.x - 8.0, _view.position.y + (_view.size.y - _rail.size.y)
        * _scroll / maxf(1.0, _content - _view.size.y))


# ---------------------------------------------------------------- 今の状態

func _set_of(slot: String) -> String:
    return str(host.sera_display_rig.equipment_handler.call("current_for", slot))


func _read_colors() -> void:
    var settings: Dictionary = SeraSave.get_equipment_paint()
    for slot in SLOTS:
        # 両手武器を持っている間の左手など、使えない部位は塗る所が無いものとして扱う。
        _now[slot] = {} if not _sheet.blocked_reason(slot).is_empty() else (
            Paint.zone_colors(host.sera_display_rig, slot, _set_of(slot), settings))


func _slots_in(where: String) -> Array[String]:
    var one: Array[String] = [where]
    return BODY if where.is_empty() else one


## 塗る所が無い範囲か。武器を持っていない手など。
func _is_bare(where: String) -> bool:
    return _slots_in(where).all(func(slot: String) -> bool: return _now[slot].is_empty())


## 選んでいる範囲のうち、その区分がある部位。
func _slots_with(id: int) -> Array[String]:
    return _slots_in(scope).filter(func(slot: String) -> bool: return _now[slot].has(id))


func _has_zone(id: int) -> bool:
    return not _slots_with(id).is_empty()


func _first_zone() -> int:
    for id in range(1, Zones.ZONES.size() + 1):
        if _has_zone(id):
            return id
    return 1


## 今見えている、選んだ区分の設定。塗っていなければ空。
func _edit_of(slot: String, settings: Dictionary) -> Dictionary:
    return Paint.zone_edits(slot, _set_of(slot), settings).get(zone, {})


## 範囲の全部位で同じ値ならその値、違えば null。
func _shared(settings: Dictionary, read: Callable) -> Variant:
    var found: Variant = null
    for slot in _slots_with(zone):
        var value: Variant = read.call(slot, _edit_of(slot, settings))
        if found != null and found != value:
            return null
        found = value
    return found


func _refresh() -> void:
    var settings: Dictionary = SeraSave.get_equipment_paint()
    for i in range(SCOPES.size()):
        _scope_tabs[i].chosen = SCOPES[i] == scope
        _scope_tabs[i].muted = _is_bare(SCOPES[i])
    var edits: Dictionary = {}
    for slot in _slots_in(scope):
        edits[slot] = Paint.zone_edits(slot, _set_of(slot), settings)
    for i in range(_zone_tabs.size()):
        var tab := _zone_tabs[i]
        var colors: Array[Color] = []
        var painted := false
        for slot in _slots_with(i + 1):
            if not colors.has(_now[slot][i + 1]):
                colors.append(_now[slot][i + 1])
            var edit: Dictionary = edits[slot].get(i + 1, {})
            painted = painted or not (edit.is_empty() or Paint.is_restored(edit))
        tab.colors = colors
        tab.painted = painted
        tab.muted = colors.is_empty()
        tab.chosen = i + 1 == zone
        tab.queue_redraw()
    _collect_made(settings)
    var hex: Variant = _shared(settings, func(_slot: String, edit: Dictionary) -> String:
        return str(edit.get("color", "")))
    var known := false
    for cell: Parts.Swatch in _swatches + _made:
        cell.chosen = hex != null and not known and cell.color.to_html(false) == hex
        known = known or cell.chosen
    var finish: Variant = _shared(settings, func(_slot: String, edit: Dictionary) -> Vector2:
        return Vector2(edit.get("roughness", -1.0), edit.get("metallic", -1.0)))
    for i in range(_finish_tabs.size()):
        _finish_tabs[i].chosen = finish != null and (finish as Vector2).is_equal_approx(Parts.FINISHES[i]["value"])
    _undo_button.muted = _undo.is_empty()
    _undo_button.note = "" if _undo.is_empty() else _undo.back()["label"]
    _restore_button.muted = _slots_with(zone).all(func(slot: String) -> bool:
        var edit := _edit_of(slot, settings)
        return Paint.is_restored(edit) or (edit.is_empty()
            and not Paint.has_former_paint(slot, _set_of(slot), settings)))
    _default_button.muted = _painted_keys(settings).is_empty()
    _wheel_button.chosen = _wheel_shown
    _wheel_button.queue_redraw()
    if _finger == NO_FINGER or _dial == null:
        _read_dials(finish)
    _sync_header()


## サークルとつまみを、今の色と質感に合わせる。
func _read_dials(finish: Variant) -> void:
    var slots := _slots_with(zone)
    var color: Color = _now[slots[0]][zone] if not slots.is_empty() else Color.WHITE
    # 白や黒では色相が決まらない。前に選んでいた色相を残し、つまみが飛ばないようにする。
    _hsv = Vector3(color.h if color.s > 0.02 and color.v > 0.02 else _hsv.x,
        color.s if color.v > 0.02 else _hsv.y, color.v)
    var pair: Vector2 = finish if finish != null else Vector2(-1.0, -1.0)
    _gloss.value = 1.0 - pair.x if pair.x >= 0.0 else -1.0
    _metal.value = pair.y
    _show_dials()


func _show_dials() -> void:
    var color := Color.from_hsv(_hsv.x, _hsv.y, _hsv.z)
    _wheel.hue = _hsv.x
    _wheel.saturation = _hsv.y
    _wheel.value = _hsv.z
    _wheel.refresh()
    _bright.value = _hsv.z
    _bright.tint = Color.from_hsv(_hsv.x, _hsv.y, 1.0)
    _sample.color = color
    for node: Control in [_sample, _bright, _gloss, _metal]:
        node.queue_redraw()


## 今の機体で使っている色のうち、パレットに無いもの。サークルで作った色を、ほかの区分にも使える。
func _collect_made(settings: Dictionary) -> void:
    var found: Array[String] = []
    for slot in SLOTS:
        var edits := Paint.zone_edits(slot, _set_of(slot), settings)
        for id: int in edits:
            var hex := str(edits[id].get("color", ""))
            if not hex.is_empty() and not found.has(hex) and found.size() < COLUMNS * 2 and (
                    not Parts.names_by_color().has(hex)):
                found.append(hex)
    if found == _made.map(func(cell: Parts.Swatch) -> String: return cell.color.to_html(false)):
        return
    if _dial != null: # なぞっている間は並べ替えない
        return
    for cell in _made:
        if _held == cell:
            _let_go()
        _canvas.remove_child(cell)
        cell.queue_free()
    _made.clear()
    for hex in found:
        _made.append(_swatch("作った色", Color.html(hex), false))
    _place_swatches()


func _place_name() -> String:
    return "%sの%s" % [SCOPE_LABELS[scope], Zones.LABELS[zone - 1]]


func _sync_header() -> void:
    var notes := Weapons.NOTES if Weapons.SLOTS.has(scope) else Zones.NOTES
    _header.detail = "%s：%s" % [_place_name(), notes[zone - 1]]
    _header.tally = "" if _undo.is_empty() else "SAVEで保存"
    if _message_left <= 0.0:
        _header.message = ""
    _header.queue_redraw()


func _say(text: String, caution := false) -> void:
    _header.message = text
    _header.caution = caution
    _header.queue_redraw()
    _message_left = 2.6


# ---------------------------------------------------------------- 選ぶ

func _pick_scope(id: String) -> void:
    if _is_bare(id):
        var reason: String = _sheet.blocked_reason(id)
        _say("%sは装備していません" % SCOPE_LABELS[id] if reason.is_empty() else reason, true)
        return
    scope = id
    _message_left = 0.0
    if not _has_zone(zone):
        zone = _first_zone()
    _look()
    _refresh()
    _flash()


func _pick_zone(id: int) -> void:
    if not _has_zone(id):
        _say("%sに%sはありません" % [SCOPE_LABELS[scope], Zones.LABELS[id - 1]], true)
        return
    zone = id
    _message_left = 0.0
    _refresh()
    _flash()


func _pick_color(cell: Parts.Swatch) -> void:
    var fields := {"color": cell.color.to_html(false)}
    var plain: Vector2 = Parts.FINISHES[0]["value"]
    var shiny: Vector2 = Parts.FINISHES.back()["value"]
    if cell.metal:
        fields.merge({"roughness": shiny.x, "metallic": shiny.y})
    elif _wearing_metal(shiny): # 金属の色から普通の色へ替えたら、金属の質感も外す
        fields.merge({"roughness": plain.x, "metallic": plain.y})
    if _change(fields):
        _say("%sを「%s」にしました" % [_place_name(), cell.title])


func _wearing_metal(shiny: Vector2) -> bool:
    var settings: Dictionary = SeraSave.get_equipment_paint()
    var metals: Array = Parts.PALETTE.back().map(func(entry: Array) -> String: return entry[1])
    return _slots_with(zone).any(func(slot: String) -> bool:
        var edit := _edit_of(slot, settings)
        return metals.has(edit.get("color", "")) and shiny.is_equal_approx(
            Vector2(edit.get("roughness", -1.0), edit.get("metallic", -1.0))))


func _pick_finish(index: int) -> void:
    var pair: Vector2 = Parts.FINISHES[index]["value"]
    if _change({"roughness": pair.x, "metallic": pair.y}):
        _say("%sの質感を「%s」にしました" % [_place_name(), Parts.FINISHES[index]["name"]])


func _restore() -> void:
    if _restore_button.muted:
        _say("%sは元の色です" % _place_name())
    elif _change({"color": "", "roughness": -1.0, "metallic": -1.0}):
        _say("%sを元の色に戻しました" % _place_name())


## 選んだ範囲の塗装をすべて消す。以前の版でパーツごとに塗った分も一緒に消し、1回で元に戻せる。
func _back_to_default() -> void:
    var place: String = SCOPE_LABELS[scope]
    var settings: Dictionary = SeraSave.get_equipment_paint()
    var before: Dictionary = {}
    var cleared: Dictionary = {}
    for key: String in _painted_keys(settings):
        before[key] = settings[key]
        cleared[key] = {}
    if before.is_empty():
        _say("%sはデフォルトの色です" % place)
        return
    if not SeraSave.set_equipment_paints(cleared):
        _say("今は戻せません。保存が終わってからもう一度", true)
        return
    _undo.append({"label": place + "の塗装", "before": before, "scope": scope, "zone": zone})
    _show_change(_slots_in(scope))
    _say("%sをデフォルトの色に戻しました" % place)


## 選んだ範囲の塗装の保存キー。
func _painted_keys(settings: Dictionary) -> Array:
    var slots := _slots_in(scope)
    return settings.keys().filter(func(key: String) -> bool: return slots.has(key.get_slice("/", 0)))


func _toggle_wheel() -> void:
    _wheel_shown = not _wheel_shown
    _scroll = 0.0
    _layout()
    _refresh()
    var settings := ConfigFile.new()
    settings.load(SETTINGS)
    settings.set_value("paint", "color_circle", _wheel_shown)
    if settings.save(SETTINGS) != OK:
        push_warning("Unable to save the paint color circle preference")


# ---------------------------------------------------------------- 塗る

func _change(fields: Dictionary) -> bool:
    _begin_change()
    var done := _write(fields)
    _end_change()
    return done


func _begin_change() -> void:
    var settings: Dictionary = SeraSave.get_equipment_paint()
    _gesture = {}
    for slot in _slots_in(scope):
        var key := Paint.slot_key(slot, zone)
        _gesture[key] = settings.get(key, {})


## 範囲の全部位へ書く。今のパーツにこの区分が無い部位にも書き、区分のあるパーツへ替えた時に出す。
func _write(fields: Dictionary) -> bool:
    var settings: Dictionary = SeraSave.get_equipment_paint()
    var edits: Dictionary = {}
    for slot in _slots_in(scope):
        var shown := _edit_of(slot, settings)
        var edit: Dictionary = {"color": "", "roughness": -1.0, "metallic": -1.0}
        edit.merge(shown, true)
        edit.erase("carried")
        if Paint.is_restored(shown):
            edit["clear"] = true # 戻した色のまま、質感だけを変えられるようにする
        edit.merge(fields, true)
        # 何も選んでいない設定は消す。以前の塗装が下にある時だけ「元に戻した」印として残す。
        var bare := Paint.is_restored(edit) and not Paint.has_underlay(slot, zone, settings)
        edits[Paint.slot_key(slot, zone)] = {} if bare else edit
    if not SeraSave.set_equipment_paints(edits):
        _say("今は塗れません。保存が終わってからもう一度", true)
        return false
    for slot in _slots_in(scope):
        _dirty[slot] = true
    return true


func _end_change() -> void:
    var settings: Dictionary = SeraSave.get_equipment_paint()
    for key: String in _gesture:
        if _gesture[key] != settings.get(key, {}):
            _undo.append({"label": _place_name(), "before": _gesture, "scope": scope, "zone": zone})
            break
    _gesture = {}
    _show_change(_dirty.keys())


## 変えた塗装を機体と画面の両方に出す。
func _show_change(slots: Array) -> void:
    _flash_left = 0.0
    _apply_now(slots)
    _read_colors()
    _refresh()


func _undo_last() -> void:
    if _undo.is_empty():
        return
    var last: Dictionary = _undo.back()
    if not SeraSave.set_equipment_paints(last["before"]):
        _say("今は戻せません。保存が終わってからもう一度", true)
        return
    _undo.pop_back()
    scope = last["scope"]
    zone = last["zone"]
    _look()
    _show_change(_slots_in(scope))
    _say("%sを1つ前に戻しました" % last["label"])


func _apply_now(slots: Array) -> void:
    for slot: String in slots:
        Paint.apply_to_rig(host.sera_display_rig, slot)
    _dirty.clear()
    _apply_wait = APPLY_EVERY


## 武器を塗る時は、武器の棚がシートの上に見えるようにする。
func _look() -> void:
    _sheet.look_at_part(scope if Weapons.SLOTS.has(scope) else "torso")


## 選んだ区分がどこかを、機体の上で一度光らせて示す。
func _flash() -> void:
    var overlay: Dictionary = {}
    for slot in _slots_with(zone):
        var color: Color = _now[slot][zone]
        var near := color.s > 0.35 and absf(color.h - 0.5) < 0.1
        overlay[Paint.slot_key(slot, zone)] = {
            "color": "ff7a1a" if near else "35e6ff", "roughness": -1.0, "metallic": 0.0}
    for slot in SLOTS:
        Paint.apply_to_rig(host.sera_display_rig, slot, overlay)
    _flash_left = FLASH


# ---------------------------------------------------------------- 毎フレーム

func _process(delta: float) -> void:
    if _held != null and not _held.held and Time.get_ticks_msec() - _held_at > 50:
        _held.held = true
    if _message_left > 0.0:
        _message_left -= delta
        if _message_left <= 0.0:
            _sync_header()
    if _flash_left > 0.0:
        _flash_left -= delta
        if _flash_left <= 0.0:
            _apply_now(SLOTS)
    _apply_wait -= delta
    if not _dirty.is_empty() and _apply_wait <= 0.0:
        _apply_now(_dirty.keys())


# ---------------------------------------------------------------- タッチ

func route_input(event: InputEvent) -> bool:
    if not visible or host.in_transition:
        return false
    if event is InputEventScreenTouch:
        return _press(event.index, event.position) if event.pressed else (
            _release(event.index, event.position, event.canceled))
    if event is InputEventScreenDrag:
        return _drag(event.index, event.position)
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            return _press(MOUSE, event.position) if event.pressed else (
                _release(MOUSE, event.position, false))
        if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
            _scroll_to(_scroll + (-70.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 70.0))
        return true
    if event is InputEventMouseMotion:
        return _drag(MOUSE, event.position)
    return false


func _press(index: int, point: Vector2) -> bool:
    if index == _finger:
        _drop_touch() # 前の指を離した知らせが失われていた
    if _finger != NO_FINGER or not opened:
        return true
    _finger = index
    _from = point
    _last = point
    _moved = false
    var top := get_global_rect().position.y
    if point.y < top:
        _touching = "stage"
        return true
    if point.y < top + HEADER:
        _touching = "header"
        return true
    for dial: Control in [_wheel, _bright, _gloss, _metal]:
        if dial.visible and dial.takes(point - dial.global_position):
            _touching = "dial"
            _dial = dial
            _begin_change()
            _turn(point)
            return true
    _touching = "palette" if _view.get_global_rect().has_point(point) else "tiles"
    _held = _tile_at(point)
    _held_at = Time.get_ticks_msec()
    return true


func _drag(index: int, point: Vector2) -> bool:
    if index != _finger:
        return true
    var step := point - _last
    _last = point
    if _touching == "dial":
        _turn(point)
        return true
    if not _moved:
        if point.distance_to(_from) < SLOP:
            return true
        _moved = true
        _let_go()
    match _touching:
        "stage":
            host._rotate_customization_preview(step)
        "header":
            _set_offset(_offset + step.y)
        "palette":
            _scroll_to(_scroll - step.y)
    return true


func _release(index: int, point: Vector2, canceled: bool) -> bool:
    if index != _finger:
        return true
    var touching := _touching
    var moved := _moved
    var tile := _held
    _drop_touch()
    if touching == "header" and moved:
        if _offset > 90.0:
            close()
        else:
            _slide_to(_offset, 0.0, 0.12)
    elif touching == "stage" and not moved and not canceled:
        if Time.get_ticks_msec() >= _guard_until:
            close()
    elif tile != null and not moved and not canceled and tile.is_visible_in_tree() and (
            tile.get_global_rect().has_point(point)):
        if tile != _close_button or Time.get_ticks_msec() >= _guard_until:
            tile.action.call()
    return true


## サークルとつまみ。指の位置をそのまま値にし、離すまでを1回の変更として数える。
func _turn(point: Vector2) -> void:
    var spot := point - _dial.global_position
    var fields: Dictionary = {}
    if _dial == _wheel:
        var picked := _wheel.pick(spot)
        # 黒のままでは、どの色を選んでも黒く見える。
        _hsv = Vector3(picked.x, picked.y, _hsv.z if _hsv.z > 0.12 else 0.85)
    elif _dial == _bright:
        _hsv.z = _bright.pick(spot)
    elif _dial == _gloss:
        _gloss.value = _gloss.pick(spot)
        fields["roughness"] = 1.0 - _gloss.value
    else:
        _metal.value = _metal.pick(spot)
        fields["metallic"] = _metal.value
    if fields.is_empty():
        fields["color"] = Color.from_hsv(_hsv.x, _hsv.y, _hsv.z).to_html(false)
    _flash_left = 0.0
    _write(fields)
    _show_dials()


func _let_go() -> void:
    if _held != null:
        _held.held = false
        _held = null


func _drop_touch() -> void:
    _let_go()
    _finger = NO_FINGER
    _touching = ""
    if _dial != null:
        _dial = null
        _end_change()


## 通話などで画面を離れると、指を離した知らせが届かないことがある。
func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
        _drop_touch()


func _tile_at(point: Vector2) -> Tiles.Tile:
    var candidates: Array[Node] = get_children()
    if _view.get_global_rect().has_point(point):
        candidates = _canvas.get_children()
    for node in candidates:
        if node is Tiles.Tile and node.is_visible_in_tree() and node.get_global_rect().has_point(point):
            return node
    return null
