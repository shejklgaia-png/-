extends "res://scripts/sera_customize_page.gd"
## 塗装のページ。上で自分の機体の3Dを見ながら、下で7つの区分と色だけを選ぶ。
## 塗る範囲は、3Dの部位を押すか、3Dの隅のボタンで選ぶ。
## 質感、カラーサークル、元の色へ戻す操作は、ふだん出さずに「そのほか」へまとめる。
## 塗装は部位に付くので、パーツや武器を替えても引き継がれる。「デフォルトに戻す」で、選んだ範囲の塗装をすべて消す。
##
## 塗った結果はその場で機体に出て、NEXUSのSAVEで保存される。
const Paint = preload("res://scripts/sera_equipment_paint.gd")
const Zones = preload("res://scripts/sera_paint_zones.gd")
const Weapons = preload("res://scripts/sera_paint_weapons.gd")
const Bits = preload("res://scripts/sera_paint_parts.gd")

const CORNER := 56.0 # 3Dの隅のボタンの高さ
const ZONE := 78.0
const PALETTE := 312.0 # 色を並べる所の高さ
const CELL_GAP := 6.0
const COLUMNS := 8
const APPLY_EVERY := 0.05 # 指でなぞっている間、機体へ色を移す間隔
const FLASH := 0.45 # 区分を選んだ時、その場所を光らせて見せる時間
const SETTINGS := "user://sera_settings.cfg"
const BODY: Array[String] = ["head", "torso", "arms", "legs", "booster"]
const SLOTS: Array[String] = ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]
const SCOPES: Array[String] = ["", "head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]
const SCOPE_LABELS := {"": "全身", "head": "頭部", "torso": "胴部", "arms": "腕部", "legs": "脚部",
    "booster": "ブースター", "weapon_r": "右手武器", "weapon_l": "左手武器"}

var scope := "" # 空は全身（武器は含めない）
var zone := 1
var pane := "" # 色の代わりに出している物。scope は範囲、more は「そのほか」

var _now: Dictionary = {} # 部位 -> {区分: 今の色}
var _gesture: Dictionary = {} # なぞり始める前の設定
var _dirty: Dictionary = {}
var _apply_wait := 0.0
var _flash_left := 0.0
var _wheel_shown := false
var _hsv := Vector3(0.0, 0.0, 1.0)

var _scope_tabs: Array[Bits.Word] = []
var _zone_tabs: Array[Bits.ZoneTab] = []
var _finish_tabs: Array[Bits.Word] = []
var _swatches: Array[Bits.Swatch] = []
var _made: Array[String] = [] # パレットに無い、サークルで作った色
var _wheel: Bits.Wheel
var _bright: Bits.Dial
var _gloss: Bits.Dial
var _metal: Bits.Dial
var _sample: Bits.Sample
var _restore_button: Tiles.Command
var _default_button: Tiles.Command
var _wheel_button: Bits.Word
var _scope_button: Tiles.Command
var _more_button: Tiles.Command
var _dial: Control


# ---------------------------------------------------------------- 部品

func build() -> void:
    for id in SCOPES:
        _scope_tabs.append(_word(SCOPE_LABELS[id], _pick_scope.bind(id)))
    for i in range(Zones.ZONES.size()):
        var tab := Bits.ZoneTab.new()
        tab.title = Zones.LABELS[i]
        tab.action = _pick_zone.bind(i + 1)
        add_child(tab)
        _zone_tabs.append(tab)
    _restore_button = command("", "元の色", _restore)
    for i in range(Bits.FINISHES.size()):
        _finish_tabs.append(_word(Bits.FINISHES[i]["name"], _pick_finish.bind(i)))
    _wheel_button = _word("カラーサークル", _toggle_wheel)
    _scope_button = command("", "", _show_pane.bind("scope"))
    _more_button = command("", "そのほか", _show_pane.bind("more"))
    _default_button = command("", "", _back_to_default)
    reel_on(Callable(), Callable())
    _wheel = Bits.Wheel.new()
    add_child(_wheel)
    _sample = Bits.Sample.new()
    add_child(_sample)
    _bright = _slider("明るさ")
    _gloss = _slider("つや")
    _metal = _slider("金属感")
    var settings := ConfigFile.new()
    if settings.load(SETTINGS) == OK:
        _wheel_shown = bool(settings.get_value("paint", "color_circle", false))


func _word(text: String, action: Callable) -> Bits.Word:
    var button := Bits.Word.new()
    button.title = text
    button.action = action
    add_child(button)
    return button


func _slider(text: String) -> Bits.Dial:
    var slider := Bits.Dial.new()
    slider.title = text
    add_child(slider)
    return slider


# ---------------------------------------------------------------- 開閉

func enter() -> void:
    _read_colors()
    if _is_bare(scope): # 前に塗っていた武器を、もう持っていない
        scope = ""
    if not _has_zone(zone):
        zone = _first_zone()


func leave() -> void:
    pane = ""
    let_go()
    if _flash_left > 0.0 or not _dirty.is_empty():
        _flash_left = 0.0
        _apply_now(SLOTS)


func stage() -> Rect2:
    return Rect2(0.0, 0.0, size.x, _zone_tabs[0].position.y - GAP)


func focus() -> String:
    return scope


func tap_stage(point: Vector2) -> void:
    var part: String = sheet.part_at(point)
    if not part.is_empty() and part != scope:
        _pick_scope(part)
    elif part.is_empty() and not scope.is_empty():
        _pick_scope("")


## 範囲か「そのほか」を、色の場所に出す。もう一度押すと色へ戻る。
func _show_pane(id: String) -> void:
    pane = "" if pane == id else id
    lay()
    sync()


func step_back() -> bool:
    if pane.is_empty():
        return false
    _show_pane(pane)
    return true


# ---------------------------------------------------------------- 配置

func lay() -> void:
    # 縦に余る端末では、色を大きくしてから、残りを3Dに回す。
    var tall := PALETTE + clampf((room.end.y - 1087.0) * 0.3, 0.0, 96.0)
    var y := room.end.y - tall
    var area := Rect2(room.position.x, y, room.size.x, tall)
    fit(reel, area.grow_individual(0.0, 0.0, 9.0, 0.0))
    reel.visible = pane.is_empty() and not _wheel_shown
    for node: Control in [_wheel, _sample, _bright, _gloss, _metal]:
        node.visible = pane.is_empty() and _wheel_shown
    for node: Control in _scope_tabs:
        node.visible = pane == "scope"
    for node: Control in _finish_tabs + [_wheel_button, _restore_button]:
        node.visible = pane == "more"
    if _wheel_shown:
        var side := minf(tall, 330.0)
        var beside := room.size.x - side - 20.0
        var left: bool = sheet.host.system_left_handed
        fit(_wheel, Rect2(SIDE if left else SIDE + beside + 20.0, y, side, side))
        var x := SIDE + side + 20.0 if left else SIDE
        var step := side / 4.0
        fit(_sample, Rect2(x, y, beside, step - 8.0))
        var sliders: Array[Bits.Dial] = [_bright, _gloss, _metal]
        for i in range(sliders.size()):
            fit(sliders[i], Rect2(x, y + step * (i + 1), beside, step))
    var step_y := minf(96.0, (tall - CELL_GAP * 2.0) / 3.0)
    tile(_scope_tabs, area, 4, step_y)
    tile(_finish_tabs, area, 4, step_y)
    tile([_restore_button, _wheel_button], Rect2(area.position + Vector2(0.0, step_y + CELL_GAP), area.size), 2, step_y)
    fit(_default_button, Rect2(area.position + Vector2(0.0, (step_y + CELL_GAP) * 2.0), Vector2(area.size.x, step_y)))
    y -= GAP + ZONE
    tile(_zone_tabs, Rect2(room.position.x, y, room.size.x, 0.0), _zone_tabs.size(), ZONE, 4.0)
    var corners: Array[Rect2] = sheet.spread([140.0, 0.0, 140.0] as Array[float], y - GAP * 2.0 - CORNER, CORNER)
    fit(_scope_button, corners[0])
    fit(_more_button, corners[2])
    _place_swatches()


## パレットの色を並べ、作った色があれば下に続ける。
func _place_swatches() -> void:
    reel.clear()
    _swatches.clear()
    var rows := Bits.PALETTE.size()
    var cell := Vector2((room.size.x - CELL_GAP * (COLUMNS - 1)) / COLUMNS,
        (reel.size.y + CELL_GAP) / rows - CELL_GAP)
    var y := 0.0
    for row: Array in Bits.PALETTE:
        for i in range(row.size()):
            _swatch(row[i][0], row[i][1], row == Bits.PALETTE.back(), Rect2(Vector2(i * (cell.x + CELL_GAP), y), cell))
        y += cell.y + CELL_GAP
    if not _made.is_empty():
        y = heading("作った色", y + 4.0)
        for i in range(_made.size()):
            _swatch("作った色", _made[i], false, Rect2(Vector2(i % COLUMNS * (cell.x + CELL_GAP),
                y + floori(float(i) / COLUMNS) * (cell.y + CELL_GAP)), cell))
        y += ceilf(float(_made.size()) / COLUMNS) * (cell.y + CELL_GAP)
    reel.finish(y - CELL_GAP)


func _swatch(text: String, hex: String, metal: bool, area: Rect2) -> void:
    var cell := Bits.Swatch.new()
    cell.title = text
    cell.color = Color.html(hex)
    cell.metal = metal
    cell.action = _pick_color.bind(cell)
    reel.fix(cell, area)
    _swatches.append(cell)


# ---------------------------------------------------------------- 今の状態

func _set_of(slot: String) -> String:
    return str(sheet.host.sera_display_rig.equipment_handler.call("current_for", slot))


func _read_colors() -> void:
    var settings: Dictionary = SeraSave.get_equipment_paint()
    for slot in SLOTS:
        # 両手武器を持っている間の左手など、使えない部位は塗る所が無いものとして扱う。
        _now[slot] = {} if not sheet.blocker(slot).is_empty() else (
            Paint.zone_colors(sheet.host.sera_display_rig, slot, _set_of(slot), settings))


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


func sync() -> void:
    _read_colors()
    var settings: Dictionary = SeraSave.get_equipment_paint()
    _collect_made(settings)
    for i in range(SCOPES.size()):
        _scope_tabs[i].chosen = SCOPES[i] == scope
        _scope_tabs[i].muted = _is_bare(SCOPES[i])
    for i in range(_zone_tabs.size()):
        var tab := _zone_tabs[i]
        var colors: Array[Color] = []
        for slot in _slots_with(i + 1):
            if not colors.has(_now[slot][i + 1]):
                colors.append(_now[slot][i + 1])
        tab.colors = colors
        tab.muted = colors.is_empty()
        tab.chosen = i + 1 == zone
        tab.queue_redraw()
    var hex: Variant = _shared(settings, func(_slot: String, edit: Dictionary) -> String:
        return str(edit.get("color", "")))
    var known := false
    for cell in _swatches:
        cell.chosen = hex != null and not known and cell.color.to_html(false) == hex
        known = known or cell.chosen
    var finish: Variant = _shared(settings, func(_slot: String, edit: Dictionary) -> Vector2:
        return Vector2(edit.get("roughness", -1.0), edit.get("metallic", -1.0)))
    for i in range(_finish_tabs.size()):
        _finish_tabs[i].chosen = finish != null and (finish as Vector2).is_equal_approx(Bits.FINISHES[i]["value"])
    _restore_button.muted = _slots_with(zone).all(func(slot: String) -> bool:
        var edit := _edit_of(slot, settings)
        return Paint.is_restored(edit) or (edit.is_empty()
            and not Paint.has_former_paint(slot, _set_of(slot), settings)))
    _default_button.visible = pane == "more"
    _default_button.muted = _painted_keys(settings).is_empty()
    _default_button.title = "%sをデフォルトに戻す" % SCOPE_LABELS[scope]
    _wheel_button.title = "色見本から選ぶ" if _wheel_shown else "カラーサークル"
    _wheel_button.queue_redraw()
    _scope_button.title = SCOPE_LABELS[scope]
    _scope_button.chosen = pane == "scope"
    _more_button.chosen = pane == "more"
    if _dial == null:
        _read_dials(finish)
    queue_redraw()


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
                    not Bits.names_by_color().has(hex)):
                found.append(hex)
    if found != _made and _dial == null: # なぞっている間は並べ替えない
        _made = found
        _place_swatches()


func _place_name() -> String:
    return "%sの%s" % [SCOPE_LABELS[scope], Zones.LABELS[zone - 1]]


func _draw() -> void:
    draw_floor()


# ---------------------------------------------------------------- 選ぶ

func _pick_scope(id: String) -> void:
    if _is_bare(id):
        var reason: String = sheet.blocked_reason(id)
        sheet.say("%sは装備していません" % SCOPE_LABELS[id] if reason.is_empty() else reason, true)
        return
    scope = id
    pane = ""
    if not _has_zone(zone):
        zone = _first_zone()
    lay()
    sheet.look()
    sync()
    _flash()


func _pick_zone(id: int) -> void:
    if not _has_zone(id):
        sheet.say("%sに%sはありません" % [SCOPE_LABELS[scope], Zones.LABELS[id - 1]], true)
        return
    zone = id
    pane = ""
    lay()
    sync()
    _flash()


func _pick_color(cell: Bits.Swatch) -> void:
    var fields := {"color": cell.color.to_html(false)}
    var plain: Vector2 = Bits.FINISHES[0]["value"]
    var shiny: Vector2 = Bits.FINISHES.back()["value"]
    if cell.metal:
        fields.merge({"roughness": shiny.x, "metallic": shiny.y})
    elif _wearing_metal(shiny): # 金属の色から普通の色へ替えたら、金属の質感も外す
        fields.merge({"roughness": plain.x, "metallic": plain.y})
    _change(fields, "%sを「%s」にしました" % [_place_name(), cell.title])


func _wearing_metal(shiny: Vector2) -> bool:
    var settings: Dictionary = SeraSave.get_equipment_paint()
    var metals: Array = Bits.PALETTE.back().map(func(entry: Array) -> String: return entry[1])
    return _slots_with(zone).any(func(slot: String) -> bool:
        var edit := _edit_of(slot, settings)
        return metals.has(edit.get("color", "")) and shiny.is_equal_approx(
            Vector2(edit.get("roughness", -1.0), edit.get("metallic", -1.0))))


func _pick_finish(index: int) -> void:
    var pair: Vector2 = Bits.FINISHES[index]["value"]
    _change({"roughness": pair.x, "metallic": pair.y},
        "%sの質感を「%s」にしました" % [_place_name(), Bits.FINISHES[index]["name"]])


func _restore() -> void:
    if _restore_button.muted:
        sheet.say("%sは元の色です" % _place_name())
    else:
        _change({"color": "", "roughness": -1.0, "metallic": -1.0}, "%sを元の色に戻しました" % _place_name())


## 選んだ範囲の塗装をすべて消す。以前の版でパーツごとに塗った分も一緒に消し、1回で元に戻せる。
func _back_to_default() -> void:
    if _default_button.muted:
        sheet.say("%sはデフォルトの色です" % SCOPE_LABELS[scope])
        return
    var settings: Dictionary = SeraSave.get_equipment_paint()
    var before: Dictionary = {}
    var cleared: Dictionary = {}
    for key: String in _painted_keys(settings):
        before[key] = settings[key]
        cleared[key] = {}
    if not SeraSave.set_equipment_paints(cleared):
        sheet.say("今は戻せません。保存が終わってからもう一度", true)
        return
    _show_change(_slots_in(scope), "%sをデフォルトの色に戻しました" % SCOPE_LABELS[scope], before)


## 選んだ範囲の塗装の保存キー。
func _painted_keys(settings: Dictionary) -> Array:
    var slots := _slots_in(scope)
    return settings.keys().filter(func(key: String) -> bool: return slots.has(key.get_slice("/", 0)))


func _toggle_wheel() -> void:
    _wheel_shown = not _wheel_shown
    pane = ""
    lay()
    sync()
    var settings := ConfigFile.new()
    settings.load(SETTINGS)
    settings.set_value("paint", "color_circle", _wheel_shown)
    if settings.save(SETTINGS) != OK:
        push_warning("Unable to save the paint color circle preference")


# ---------------------------------------------------------------- 塗る

func _change(fields: Dictionary, text: String) -> void:
    _begin_change()
    if _write(fields):
        _end_change(text)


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
        sheet.say("今は塗れません。保存が終わってからもう一度", true)
        return false
    for slot in _slots_in(scope):
        _dirty[slot] = true
    return true


func _end_change(text: String) -> void:
    var settings: Dictionary = SeraSave.get_equipment_paint()
    var changed := _gesture.keys().any(func(key: String) -> bool: return _gesture[key] != settings.get(key, {}))
    if changed:
        _show_change(_dirty.keys(), text, _gesture)
    _gesture = {}


## 変えた塗装を機体に出し、最後の変更として残す。
func _show_change(slots: Array, text: String, before: Dictionary) -> void:
    _flash_left = 0.0
    _apply_now(slots)
    sheet.done(text, {"paint": before, "scope": scope, "zone": zone})
    sheet.repaint()


## 1手前の塗装に戻す。
func put_back(last: Dictionary) -> bool:
    if not SeraSave.set_equipment_paints(last["paint"]):
        return false
    _flash_left = 0.0
    _apply_now(SLOTS)
    sheet.repaint()
    return true


func undone(last: Dictionary) -> void:
    if last.has("paint"):
        _read_colors()
        if not _is_bare(last["scope"]):
            scope = last["scope"]
            zone = last["zone"]


func _apply_now(slots: Array) -> void:
    for slot: String in slots:
        Paint.apply_to_rig(sheet.host.sera_display_rig, slot)
    _dirty.clear()
    _apply_wait = APPLY_EVERY


## 選んだ区分がどこかを、機体の上で一度光らせて示す。
func _flash() -> void:
    var overlay: Dictionary = {}
    for slot in _slots_with(zone):
        var color: Color = _now[slot][zone]
        var near := color.s > 0.35 and absf(color.h - 0.5) < 0.1
        overlay[Paint.slot_key(slot, zone)] = {
            "color": "ff7a1a" if near else "35e6ff", "roughness": -1.0, "metallic": 0.0}
    for slot in SLOTS:
        Paint.apply_to_rig(sheet.host.sera_display_rig, slot, overlay)
    _flash_left = FLASH


func tick(delta: float) -> void:
    if _flash_left > 0.0:
        _flash_left -= delta
        if _flash_left <= 0.0:
            _apply_now(SLOTS)
    _apply_wait -= delta
    if not _dirty.is_empty() and _apply_wait <= 0.0:
        _apply_now(_dirty.keys())


# ---------------------------------------------------------------- つまみ

func grab(point: Vector2) -> bool:
    for dial: Control in [_wheel, _bright, _gloss, _metal]:
        if dial.visible and dial.takes(point - dial.global_position):
            _dial = dial
            _begin_change()
            pull(point)
            return true
    return false


func pull(point: Vector2) -> void:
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


func let_go() -> void:
    if _dial != null:
        _dial = null
        _end_change("%sの色を作りました" % _place_name())
