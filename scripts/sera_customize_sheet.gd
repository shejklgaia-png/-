extends Control
## カスタマイズ画面で親指が触れる部分。画面の上は機体を見る場所、下は選ぶ場所に分ける。
##
## 閉じている間は、画面の下端に操作帯（戻る・表示切替・検索・パーツ一覧）だけを置く。
## 開くと下から1枚の面が出て、部位・検索・一覧がすべて親指の届く所に並ぶ。
## 武器は種類が多いので、先にカテゴリの大きなボタンを並べ、選んだカテゴリだけを一覧にする。
## 左利き設定では並びを左右入れ替え、よく押すものを必ず親指側に置く。
##
## 呼び出すのはcommand_nexus.gd。hostには型を付けない。
const Parts = preload("res://scripts/sera_customize_parts.gd")
const Tiles = preload("res://scripts/sera_customize_tiles.gd")
const Combos = preload("res://scripts/sera_combo_sheet.gd")
const StatRows = preload("res://scripts/sera_nexus_stat_rows.gd")
const IconAtlas = preload("res://scripts/sera_item_icons.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const EquipmentPaint = preload("res://scripts/sera_equipment_paint.gd")

const SIDE := 14.0
const GAP := 8.0
const BAR := 72.0
const STRIP := 90.0
const CHIP := 58.0
const CHIP_GAP := 6.0
const HEADER := 58.0
const CARD_PITCH := 172.0
const SHEET_RATIO := 0.615
const SHEET_MAX := 1000.0
const TALL_TOP := 98.0
const SLOP := 16.0 # これ以上動いたら、タップではなく移動とみなす
const GUARD_MSEC := 280 # 開閉した直後の二度押しを無視する時間
const GLOW_SECONDS := 1.5
const MOUSE := -10
const NO_FINGER := -99
const OWNED := "#owned"
# 小さいほど有利な性能。重さだけは良し悪しを決めず、増減だけを示す。
const LOWER_IS_BETTER: Array[String] = ["攻撃EN消費", "ガードEN消費", "ガード移行"]

## 画面を離れるので、貸していたカメラと操作帯を引き取った。借りた側はすぐに隠れる。
signal stage_recalled

var host: Node
var opened := false
var lent := false # 塗装のシートへ、カメラと操作帯を貸している
var searching := false
var comboing := false # コンボセットを選ぶ画面を出している
var slot := "head"

var _kind := "" # 開いている武器のカテゴリ。身体の部位では空
var _kinds: Array[Dictionary] = [] # 選べるカテゴリ。1つしか無い時は空にし、すぐ一覧を出す
var _items: Array[Dictionary] = [] # 開いている部位の品目
var _all: Array[Dictionary] = [] # 検索の対象（全部位）
var _found: Dictionary = {}
var _worn: Dictionary = {}
var _baseline: Dictionary = {} # 部位（または検索）を開いた時の装備
var _undo: Array[Dictionary] = []
var _rested_hand := {} # 腕の長刃に替える前に持っていた右手武器
var _aim_part := "head"
var _gathering := false
var _direct_search := false
var _direct_combos := false
var _combos := Combos.new()
var _guard_until := 0
var _message_left := 0.0
var _glow_left := 0.0

var _dock: Control
var _hint: Label
var _find_button: Tiles.Command
var _list_button: Tiles.Command
var _combo_dock: Tiles.Command
var _sheet: Panel
var _header: Tiles.SheetHeader
var _grid: Control
var _canvas: Control
var _rail: ColorRect
var _strip: Control
var _tabs: Dictionary = {}
var _search_box: Tiles.Tile
var _field: LineEdit
var _clear_button: Tiles.Command
var _undo_button: Tiles.Command
var _kind_button: Tiles.Command
var _mode_button: Tiles.Command
var _combo_button: Tiles.Command
var _combo_strip: Control
var _close_button: Tiles.Command
var _changes: Tiles.ChangePanel

var _spots: Array[Dictionary] = [] # 一覧に並ぶ品目と、その枠
var _cards: Array[Tiles.PartCard] = []
var _waiting: Array[Tiles.PartCard] = []
var _extras: Array[Control] = [] # 見出し・検索候補・案内。一覧の内容が変わるまで残す
var _scroll := 0.0
var _content := 0.0
var _notice_shown := false
var _speed := 0.0

var _finger := NO_FINGER
var _zone := ""
var _from := Vector2.ZERO
var _last := Vector2.ZERO
var _moved := false
var _held: Tiles.Tile
var _held_at := 0
var _trail: Array[Vector2i] = [] # (時刻ms, y)

var _offset := 0.0 # シートが下へ退いている量
var _slide: Tween
var _camera: Tween
var _home := Transform3D.IDENTITY
var _keyboard := 0.0 # キーボードが隠している高さ
var _keyboard_wait := 0.0
var _window_height := 0


func install(nexus: Node) -> void:
    host = nexus
    name = "CustomizePartsSheet"
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    hide()
    set_process(false)
    _build_dock()
    host.hud.add_child(self)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_sheet()


# ---------------------------------------------------------------- 部品

func _build_dock() -> void:
    _dock = Control.new()
    _dock.name = "CustomizeDock"
    _dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _dock.hide()
    host.hud.add_child(_dock)
    var plate := ColorRect.new()
    plate.color = Color(0.045, 0.10, 0.135, 0.80)
    plate.position = Vector2(14, 18)
    plate.size = Vector2(440, 78)
    plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _dock.add_child(plate)
    var title := Label.new()
    title.text = "カスタマイズ"
    title.position = Vector2(26, 24)
    title.add_theme_font_override("font", LaboSkin.title_font())
    title.add_theme_font_size_override("font_size", 27)
    title.add_theme_color_override("font_color", Tiles.TEXT)
    _dock.add_child(title)
    _hint = Label.new()
    _hint.position = Vector2(26, 62)
    _hint.add_theme_font_size_override("font_size", 17)
    _hint.add_theme_color_override("font_color", Tiles.SOFT)
    _dock.add_child(_hint)
    _find_button = _command(_dock, "search", "検索", open_search)
    _combo_dock = _command(_dock, "combo", "コンボ", open_combos)
    _list_button = _command(_dock, "list", "パーツ一覧", _open_last)
    _list_button.chosen = true
    # 画面を離れる時、hostは表示切替の帯だけを隠す。操作帯も一緒に隠す。
    host.customize_mode_bar.visibility_changed.connect(func() -> void:
        _dock.visible = host.customize_mode_bar.visible)


func _build_sheet() -> void:
    _changes = Tiles.ChangePanel.new()
    _changes.hide()
    add_child(_changes)
    _sheet = Panel.new()
    _sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var face := StyleBoxFlat.new()
    face.bg_color = Color("#0e1c26")
    face.border_color = Tiles.LINE
    face.border_width_top = 2
    face.corner_radius_top_left = 16
    face.corner_radius_top_right = 16
    _sheet.add_theme_stylebox_override("panel", face)
    add_child(_sheet)
    _header = Tiles.SheetHeader.new()
    _sheet.add_child(_header)
    _grid = _plain(_sheet)
    _grid.clip_contents = true
    _canvas = _plain(_grid)
    _rail = ColorRect.new()
    _rail.color = Color(Tiles.ACCENT, 0.55)
    _rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _sheet.add_child(_rail)
    _strip = _plain(_sheet)
    for part in Parts.SLOTS:
        var tab := Tiles.SlotTab.new()
        tab.title = Parts.slot_label(part)
        tab.action = show_slot.bind(part)
        _strip.add_child(tab)
        _tabs[part] = tab
    _combo_strip = _plain(_sheet)
    _combos.install(self, _combo_strip)
    _search_box = Tiles.Tile.new()
    _search_box.draw.connect(func() -> void:
        _search_box.draw_plate()
        Tiles.Pen.glyph(_search_box, "search", Vector2(38.0, _search_box.size.y * 0.5), 30.0, Tiles.ACCENT))
    _search_box.action = _start_typing
    _sheet.add_child(_search_box)
    _field = LineEdit.new()
    _field.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _field.placeholder_text = "名前・種類で検索（例：斧）"
    _field.max_length = 24
    _field.context_menu_enabled = false
    _field.add_theme_font_override("font", LaboSkin.ui_font())
    _field.add_theme_font_size_override("font_size", 24)
    _field.add_theme_color_override("font_color", Tiles.TEXT)
    _field.add_theme_color_override("font_placeholder_color", Color(Tiles.SOFT, 0.75))
    _field.add_theme_color_override("caret_color", Tiles.ACCENT)
    for state in ["normal", "focus", "read_only"]:
        _field.add_theme_stylebox_override(state, StyleBoxEmpty.new())
    _field.text_changed.connect(_on_query_changed)
    _field.text_submitted.connect(func(_text: String) -> void: _stop_typing())
    _search_box.add_child(_field)
    _clear_button = _command(_sheet, "close", "消す", _clear_query)
    _undo_button = _command(_sheet, "undo", "元に戻す", _undo_last)
    _kind_button = _command(_sheet, "list", "カテゴリ", _show_kinds)
    _combo_button = _command(_sheet, "combo", "コンボ", _show_combos)
    _mode_button = _command(_sheet, "search", "検索", _switch_mode)
    _close_button = _command(_sheet, "close", "閉じる", close)
    _close_button.chosen = true


func _plain(parent: Control) -> Control:
    var node := Control.new()
    node.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(node)
    return node


func _command(parent: Control, icon: String, title: String, action: Callable) -> Tiles.Command:
    var button := Tiles.Command.new()
    button.icon = icon
    button.title = title
    button.action = action
    parent.add_child(button)
    return button


# ---------------------------------------------------------------- 開閉

func open(part: String) -> void:
    if _start(part):
        show_slot(part)


func open_search() -> void:
    if _start(slot):
        _direct_search = true
        _gathering = true
        host._layout_hud()
        _gathering = false
        _show_search()


## コンボセットを選ぶ画面を、直接開く。
func open_combos() -> void:
    if _start("weapon_r"):
        _direct_combos = true
        _gathering = true
        host._layout_hud()
        _gathering = false
        _show_combos()


## 塗装のように、同じ場所へ別のシートを出す時に使う。カメラを上へ寄せ、操作帯をしまう。
## 戻す時は close()。
func lend_stage() -> bool:
    if opened or not _start("torso"):
        return false
    lent = true
    _sheet.hide()
    _aim()
    host._layout_hud()
    return true


## 貸している間、見せる所を変える。武器なら棚、それ以外は機体。
func look_at_part(part: String) -> void:
    _aim_part = part
    _aim()


func _open_last() -> void:
    open(host.customize_part_preview_slot)


func _start(part: String) -> bool:
    if host.focused_target != "CUSTOMIZE" or host.in_transition or (
            not is_instance_valid(host.sera_display_rig)):
        return false
    if is_instance_valid(host.equipment_paint_ui):
        host.equipment_paint_ui.hide()
    _aim_part = part
    _direct_search = false
    _direct_combos = false
    if opened:
        return true
    opened = true
    lent = false
    _sheet.show()
    _guard_until = Time.get_ticks_msec() + GUARD_MSEC
    # 別の指で機体を回している途中でも、その指の続きはシートが受け取る。
    host.customize_touch_id = -1
    host.customize_mouse_drag = false
    # 閉じる時のカメラがまだ戻り切っていなければ、前に控えた位置をそのまま使う。
    if _camera == null or not _camera.is_valid():
        _home = host.cam.transform
    show()
    move_to_front()
    set_process(true)
    _slide_sheet(_sheet_height(), 0.0, 0.18)
    return true


func close() -> void:
    _stop_typing()
    if host.in_transition or host.focused_target != "CUSTOMIZE":
        # 画面を離れる時。カメラはhostが今の位置から動かす。
        for tween: Tween in [_slide, _camera]:
            if tween != null and tween.is_valid():
                tween.kill()
        opened = false
        _undo.clear()
        _put_away()
        if lent:
            lent = false
            stage_recalled.emit()
        return
    if not opened:
        return
    opened = false
    _guard_until = Time.get_ticks_msec() + GUARD_MSEC
    _drop_touch()
    _changes.hide()
    host.customize_right_panel.show()
    host.back_panel.show()
    host._sync_customization_part_glow()
    _place_home_controls()
    _move_camera(_home)
    _slide_sheet(_offset, _sheet_height(), 0.14, _put_away)


func _put_away() -> void:
    hide()
    set_process(false)
    _drop_touch()
    _clear_grid()
    _items.clear()
    _all.clear()
    comboing = false
    _combos.leave()


## 部位の行と武器の行は、棚が今のカメラにどう写るかで位置が決まる。
## 戻り切った時のカメラで並べ、動いている途中の見え方では並べない。
func _place_home_controls() -> void:
    var seen: Transform3D = host.cam.transform
    host.cam.transform = _home
    host._layout_hud()
    host.cam.transform = seen


## Androidの戻る操作。文字入力、検索、武器の一覧、カテゴリの順に1段ずつ戻る。
func step_back() -> bool:
    if not opened or host.customize_part_preview_fullscreen_active:
        return visible and not opened # 閉じている途中の操作は受け流す
    if _field.is_editing():
        _stop_typing()
    elif (searching and not _direct_search) or (comboing and not _direct_combos):
        show_slot(slot)
    elif _can_go_to_kinds():
        _show_kinds()
    else:
        close()
    return true


func _slide_sheet(from: float, to: float, seconds: float, done := Callable()) -> void:
    if _slide != null and _slide.is_valid():
        _slide.kill()
    _slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _slide.tween_method(_set_offset, from, to, seconds)
    _set_offset(from)
    if done.is_valid():
        _slide.finished.connect(done)


func _set_offset(value: float) -> void:
    _offset = maxf(0.0, value)
    _sheet.position.y = _sheet_top() + _offset


# ---------------------------------------------------------------- 内容

func show_slot(part: String) -> void:
    slot = part
    searching = false
    comboing = false
    _combos.leave()
    _message_left = 0.0
    _aim_part = part
    _kind = ""
    _baseline = host._current_system_equipment().duplicate()
    _items = Parts.items_for(part, host._current_system_equipment(),
        SeraSave.get_visible_owned_prototypes(part))
    _kinds = _kinds_in(part)
    _read_worn()
    _gathering = true
    host._inspect_customization_part(part)
    _gathering = false
    _glow_left = GLOW_SECONDS
    _refresh()
    _reveal_worn()
    _aim()


func _show_combos() -> void:
    slot = "weapon_r"
    searching = false
    comboing = true
    _message_left = 0.0
    _kind = ""
    _baseline = host._current_system_equipment().duplicate()
    _read_worn()
    host._clear_customization_part_glow()
    _combos.enter()
    _aim_part = slot
    _refresh()
    _aim()


func _show_search() -> void:
    comboing = false
    searching = true
    _message_left = 0.0
    _baseline = host._current_system_equipment().duplicate()
    _all.clear()
    var gear: Dictionary = host._current_system_equipment()
    for part in Parts.SLOTS:
        _all.append_array(Parts.items_for(part, gear, SeraSave.get_visible_owned_prototypes(part)))
    _read_worn()
    host._clear_customization_part_glow()
    _refresh()
    _aim()


func _switch_mode() -> void:
    if searching or comboing:
        show_slot(slot)
    else:
        _direct_search = false
        _show_search()


func _refresh() -> void:
    _speed = 0.0
    _scroll = 0.0
    _layout()
    _fill_grid()
    _sync_state()


# ---- 武器のカテゴリ

func _kinds_in(part: String) -> Array[Dictionary]:
    var kinds: Array[Dictionary] = []
    if not Parts.HAND_LABELS.has(part):
        return kinds
    kinds = Parts.kinds_of(_items)
    var owned := _items.filter(func(item: Dictionary) -> bool: return not item["uid"].is_empty())
    if not owned.is_empty():
        kinds.append({"title": "倉庫", "count": owned.size(), "value": OWNED, "id": owned[0]["id"]})
    if kinds.size() < 2:
        kinds.clear()
    return kinds


## カテゴリを選ぶ画面を出しているか。
func _choosing() -> bool:
    return not searching and not comboing and _kind.is_empty() and not _kinds.is_empty()


func _can_go_to_kinds() -> bool:
    return not searching and not comboing and not _kind.is_empty() and _blocker(slot).is_empty()


func _show_kinds() -> void:
    _open_kind("")


func _open_kind(value: String) -> void:
    _kind = value
    _message_left = 0.0
    _refresh()
    _reveal_worn()


func _worn_kind() -> String:
    for item in _items:
        if _is_worn(item):
            return item["kind"]
    return ""


func _put_kinds(width: float) -> float:
    var columns := maxi(3, floori((width + GAP) / 236.0))
    var cell := Vector2(floorf((width - GAP * (columns - 1)) / columns), Tiles.KindCard.HEIGHT)
    var worn := _worn_kind()
    for i in range(_kinds.size()):
        var kind := _kinds[i]
        var value: String = kind.get("value", kind["title"])
        var card := Tiles.KindCard.new()
        card.title = kind["title"]
        card.count = kind["count"]
        card.two_handed = kind.get("two_handed", false)
        card.icon = IconAtlas.equipment_icon(kind["id"], "craft")
        card.chosen = value == worn
        # 今の腕では1つも持てないカテゴリ。中は見られるので、薄くするだけにする。
        card.muted = value != OWNED and not _items.any(func(item: Dictionary) -> bool:
            return item["kind"] == value and item["usable"])
        card.action = _open_kind.bind(value)
        card.position = Vector2(i % columns, floori(float(i) / columns)) * (cell + Vector2.ONE * GAP)
        card.position.y += 4.0
        card.size = cell
        _canvas.add_child(card)
        _extras.append(card)
    return 4.0 + ceilf(float(_kinds.size()) / columns) * (cell.y + GAP)


## 装備が変わった後に、選択中の印・使えない部位・性能差だけを合わせ直す。
func _sync_state() -> void:
    var gear: Dictionary = host._current_system_equipment()
    for item in (_all if searching else _items):
        item["usable"] = Parts.HandRules.can_equip(gear, item["slot"], item["set"])
    for part: String in _tabs:
        var tab: Tiles.SlotTab = _tabs[part]
        var blocked := not _blocker(part).is_empty()
        tab.icon = IconAtlas.equipment_icon(_blueprint(part), "warehouse")
        tab.flag = "不可" if blocked else ""
        tab.muted = blocked
        tab.chosen = part == slot
        tab.queue_redraw()
    for card in _cards:
        if card.index >= 0:
            _mark_card(card)
    if _choosing() and not _notice_shown:
        var worn := _worn_kind()
        for i in range(mini(_kinds.size(), _extras.size())):
            _extras[i].chosen = _kinds[i].get("value", _kinds[i]["title"]) == worn
    _undo_button.muted = _undo.is_empty()
    _undo_button.note = "" if _undo.is_empty() else "%s：%s" % [
        _undo.back().get("title", Parts.slot_label(_undo.back()["slot"])), _undo.back()["name"]]
    _mode_button.icon = "list" if searching or comboing else "search"
    _mode_button.title = "武器一覧" if comboing else ("部位別" if searching else "検索")
    if comboing:
        _combos.sync()
    _sync_header()
    _sync_changes()


func _sync_header() -> void:
    _header.title = "パーツ検索" if searching else Parts.slot_label(slot)
    if _can_go_to_kinds():
        _header.title += " ＞ " + ("倉庫" if _kind == OWNED else _kind)
    _header.detail = "" if searching or not _blocker(slot).is_empty() else (
        "カテゴリを選んでください" if _choosing() else "装備中：" + _worn_name(slot))
    _header.tally = ""
    if _spots.size() > 0:
        _header.tally = "%d件" % _spots.size()
    if comboing:
        _header.title = _combos.title()
        _header.detail = _combos.detail()
        _header.tally = ""
    if _message_left <= 0.0:
        _header.message = ""
    _header.queue_redraw()


func _say(text: String, caution := false) -> void:
    _header.message = text
    _header.caution = caution
    _header.queue_redraw()
    _message_left = 3.2


# ---- 検索の候補のボタン

func _lay_kinds(parent: Control, kinds: Array[Dictionary], width: float, top: float,
        picked: Callable) -> float:
    var columns := maxi(4, floori((width + CHIP_GAP) / 116.0))
    var cell := Vector2((width - CHIP_GAP * (columns - 1)) / columns,
        clampf(host.hud.size.y * 0.056, 72.0, 84.0))
    for i in range(kinds.size()):
        var chip := Tiles.KindChip.new()
        chip.title = kinds[i]["title"]
        chip.count = kinds[i]["count"]
        chip.two_handed = kinds[i].get("two_handed", false)
        chip.icon = IconAtlas.equipment_icon(kinds[i]["id"], "warehouse")
        chip.action = picked.bind(chip.title)
        chip.position = Vector2(i % columns, floori(float(i) / columns)) * (cell + Vector2.ONE * CHIP_GAP)
        chip.position.y += top
        chip.size = cell
        parent.add_child(chip)
    return top + ceilf(float(kinds.size()) / columns) * (cell.y + CHIP_GAP) - CHIP_GAP


## 幅に入るだけ並べて折り返す。行の余りは均等に配り、押せる幅を広げる。
func _lay_names(parent: Control, names: Array[Dictionary], width: float, top: float,
        picked: Callable) -> float:
    var row: Array[Tiles.Chip] = []
    var used := 0.0
    var y := top
    for entry in names:
        var chip := Tiles.Chip.new()
        chip.title = entry["title"]
        chip.count = entry["count"]
        chip.action = picked.bind(chip.title)
        chip.size = Vector2(chip.natural_width(), CHIP)
        if not row.is_empty() and used + chip.size.x > width:
            _spread_row(row, used - CHIP_GAP, width, y)
            y += CHIP + CHIP_GAP
            row.clear()
            used = 0.0
        parent.add_child(chip)
        row.append(chip)
        used += chip.size.x + CHIP_GAP
    _spread_row(row, used - CHIP_GAP, width, y)
    return y + CHIP


func _spread_row(row: Array[Tiles.Chip], used: float, width: float, y: float) -> void:
    var share := minf((width - used) / maxi(1, row.size()), 34.0)
    var x := 0.0
    for chip in row:
        chip.size.x += share
        chip.position = Vector2(x, y)
        x += chip.size.x + CHIP_GAP


# ---- 一覧

func _sections() -> Array[Dictionary]:
    var sections: Array[Dictionary] = []
    if searching:
        for part in Parts.SLOTS:
            sections.append({"title": Parts.slot_label(part), "items": _found["named"].filter(
                func(item: Dictionary) -> bool: return item["slot"] == part)})
        sections.append({"title": "説明文に含まれるパーツ", "items": _found["described"]})
        return sections
    var one_hand: Array[Dictionary] = []
    var two_hand: Array[Dictionary] = []
    var refused: Array[Dictionary] = []
    var owned: Array[Dictionary] = [] # 倉庫にあるUID付きの装備
    for item in _items:
        if (_kind == OWNED and item["uid"].is_empty()) or (
                not _kind in ["", OWNED] and item["kind"] != _kind):
            continue
        if not item["uid"].is_empty():
            owned.append(item)
        elif not item["usable"]:
            refused.append(item)
        else:
            (two_hand if item["two_handed"] else one_hand).append(item)
    # お気に入りを先に、不要品を後に。同じ印の中では元の並びを保つ。
    var ranked: Array[Dictionary] = []
    for rank in ["favorite", "", "junk"]:
        ranked.append_array(owned.filter(func(item: Dictionary) -> bool:
            return rank == ("favorite" if item["favorite"] else ("junk" if item["junk"] else ""))))
    sections.append({"title": "" if two_hand.is_empty() else "片手", "items": one_hand})
    sections.append({"title": "両手", "note": "左手武器は使えなくなります", "items": two_hand})
    sections.append({"title": "倉庫の装備", "items": ranked})
    sections.append({"title": "装備できない両手武器", "note": "%sでは持てません" % _worn_name("arms"),
        "items": refused})
    return sections


func _fill_grid() -> void:
    _clear_grid()
    var width := _grid.size.x
    var y := 4.0
    var asked := searching and not Parts.tokens_of(_field.text).is_empty()
    if asked:
        _found = Parts.find(_all, _field.text)
    var notice := {} if comboing else _notice(asked)
    _notice_shown = not notice.is_empty()
    if comboing:
        y = _combos.put(_canvas, width, _extras)
    elif _notice_shown:
        y = _put_notice(notice, width)
    elif searching and not asked:
        y = _put_suggestions(width)
    elif _choosing():
        y = _put_kinds(width)
    else:
        var columns := maxi(3, floori((width + GAP) / CARD_PITCH))
        var card_width := floorf((width - GAP * (columns - 1)) / columns)
        for section in _sections():
            var items: Array = section["items"]
            if items.is_empty():
                continue
            if not str(section["title"]).is_empty():
                y = _put_heading(section["title"], items.size(), section.get("note", ""), width, y)
            for first in range(0, items.size(), columns):
                var row: Array = items.slice(first, first + columns)
                var height := 0.0
                for item: Dictionary in row:
                    if item.get("wrapped", 0.0) != card_width:
                        item["wrapped"] = card_width
                        item["lines"] = _wrap(item["name"], card_width - 14.0)
                        if not item["kind"].is_empty():
                            item["lines"].append(item["kind"])
                    height = maxf(height, Tiles.PartCard.height_for(
                        item["lines"].size(), not item["uid"].is_empty()))
                for i in range(row.size()):
                    _spots.append({"item": row[i], "area": Rect2(
                        i * (card_width + GAP), y, card_width, height)})
                y += height + GAP
            y += 6.0
    _content = y
    _scroll_to(_scroll)


## 何も並べられない理由。黙って空にせず、次に触るべき所を示す。
func _notice(asked: bool) -> Dictionary:
    if asked and _found["named"].is_empty() and _found["described"].is_empty():
        return {"text": "「%s」に合うパーツはありません" % _field.text.strip_edges(),
            "icon": "close", "button": "検索語を消す", "action": _clear_query}
    if searching:
        return {}
    var blocker := _blocker(slot)
    if blocker.is_empty():
        return {}
    return {"text": blocked_reason(slot), "icon": "list",
        "button": "%sを選び直す" % Parts.slot_label(blocker["owner"]),
        "action": show_slot.bind(blocker["owner"])}


func _put_notice(notice: Dictionary, width: float) -> float:
    var text := Label.new()
    text.text = notice["text"]
    text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
    text.add_theme_font_size_override("font_size", 21)
    text.add_theme_color_override("font_color", Tiles.TEXT)
    text.position = Vector2(20.0, 16.0)
    text.size = Vector2(width - 40.0, 70.0)
    _canvas.add_child(text)
    var button := _command(_canvas, notice["icon"], notice["button"], notice["action"])
    button.size = Vector2(minf(width - 80.0, 380.0), BAR)
    button.position = Vector2((width - button.size.x) * 0.5, 106.0)
    _extras.append_array([text, button])
    return 106.0 + BAR + 16.0


## まだ何も打っていない時。よく使う語をボタンで並べ、打たずに探せるようにする。
func _put_suggestions(width: float) -> float:
    var weapons: Array[Dictionary] = _all.filter(func(item: Dictionary) -> bool:
        return Parts.HAND_LABELS.has(item["slot"]))
    var y := _put_heading("武器の種類から探す", -1, "", width, 4.0)
    var first := _canvas.get_child_count()
    y = _lay_kinds(_canvas, Parts.kinds_of(weapons), width, y, _use_suggestion) + 14.0
    _extras.append_array(_canvas.get_children().slice(first))
    y = _put_heading("機体名から探す", -1, "", width, y)
    first = _canvas.get_child_count()
    y = _lay_names(_canvas, Parts.machines_of(_all), width, y, _use_suggestion) + 14.0
    _extras.append_array(_canvas.get_children().slice(first))
    return y


func _put_heading(title: String, count: int, note: String, width: float, y: float) -> float:
    var heading := Tiles.Heading.new()
    heading.title = title
    heading.count = count
    heading.note = note
    heading.position = Vector2(0.0, y)
    heading.size = Vector2(width, Tiles.Heading.HEIGHT)
    _canvas.add_child(heading)
    _extras.append(heading)
    return y + Tiles.Heading.HEIGHT + 6.0


func _clear_grid() -> void:
    _forget_press(_canvas)
    for node in _extras:
        node.queue_free()
        _canvas.remove_child(node)
    _extras.clear()
    _spots.clear()
    _waiting.clear()
    for card in _cards:
        card.index = -1
        card.hide()


## 名前は縮めも省略もせず、枠の幅で折り返す。空白があればそこで切る。
func _wrap(text: String, width: float) -> PackedStringArray:
    var font: Font = LaboSkin.equipment_font()
    var lines := PackedStringArray()
    var line := ""
    for letter in text:
        if Tiles.Pen.text_width(font, line + letter, Tiles.PartCard.NAME_PX) > width and not line.is_empty():
            var gap := line.rfind(" ")
            if gap > 0 and letter != " ":
                lines.append(line.substr(0, gap))
                line = line.substr(gap + 1)
            else:
                lines.append(line.strip_edges())
                line = ""
        line += letter
    lines.append(line.strip_edges())
    return lines


## 見えている行のカードだけを使い回す。流している間に作り直しや読み込みをしない。
func _sync_cards() -> void:
    # 枠に収まる短い一覧は下へ寄せ、親指の近くに置く。
    var spare := maxf(0.0, _grid.size.y - _content) * (0.5 if _notice_shown else 1.0)
    _canvas.position.y = roundf(spare - _scroll)
    var wanted: Dictionary = {}
    for i in range(_spots.size()):
        var area: Rect2 = _spots[i]["area"]
        if area.end.y > _scroll - 60.0 and area.position.y < _scroll + _grid.size.y + 60.0:
            wanted[i] = true
    var idle: Array[Tiles.PartCard] = []
    for card in _cards:
        if wanted.has(card.index):
            wanted.erase(card.index)
        else:
            card.index = -1
            card.hide()
            idle.append(card)
    for i: int in wanted:
        if idle.is_empty():
            var fresh := Tiles.PartCard.new()
            _canvas.add_child(fresh)
            _cards.append(fresh)
            idle.append(fresh)
        _bind(idle.pop_back(), i)
    var room := maxf(1.0, _content)
    _rail.visible = _content > _grid.size.y + 1.0
    _rail.size = Vector2(4.0, maxf(36.0, _grid.size.y * _grid.size.y / room))
    _rail.position = Vector2(size.x - 8.0, _grid.position.y
        + (_grid.size.y - _rail.size.y) * _scroll / maxf(1.0, _content - _grid.size.y))


func _bind(card: Tiles.PartCard, index: int) -> void:
    var item: Dictionary = _spots[index]["item"]
    var area: Rect2 = _spots[index]["area"]
    card.index = index
    card.item = item
    card.lines = item["lines"]
    card.position = area.position
    card.size = area.size
    card.action = _pick.bind(item)
    card.held = false
    # 武器を持てない腕（ベスパの武器腕、格闘腕、ツインブレード腕、道具腕）の印
    card.badge = host._load_no_grip_icon() if item["slot"] == "arms" and (
        item["set"] == Parts.HandRules.VESPA_ARMS or not Parts.HandRules.built_in_weapon({"arms": item["set"]}).is_empty()) else null
    card.show_mark("favorite" if item["favorite"] else ("junk" if item["junk"] else ""))
    # BASEで先に読んだ絵はそのまま使い、まだの絵だけを1フレームに数枚ずつ読む。
    card.icon = null
    if IconAtlas.card_icon_cached(item["id"], true):
        card.icon = IconAtlas.equipment_icon(item["id"], "craft")
    elif not _waiting.has(card):
        _waiting.append(card)
    _mark_card(card)
    card.show()
    card.queue_redraw()


func _mark_card(card: Tiles.PartCard) -> void:
    card.chosen = _is_worn(card.item)
    card.muted = not card.item["usable"] or not _blocker(card.item["slot"]).is_empty()


func _scroll_to(value: float) -> void:
    var limit := maxf(0.0, _content - _grid.size.y)
    _scroll = clampf(value, 0.0, limit)
    if _scroll != value:
        _speed = 0.0
    _sync_cards()


## 装備中のパーツが見えていなければ、一覧の中ほどまで送る。
func _reveal_worn() -> void:
    for spot in _spots:
        if _is_worn(spot["item"]):
            var area: Rect2 = spot["area"]
            if area.end.y > _grid.size.y:
                _scroll_to(area.get_center().y - _grid.size.y * 0.5)
            return


# ---------------------------------------------------------------- 装備

func _read_worn() -> void:
    for part in Parts.SLOTS:
        var uid: String = SeraSave.get_equipped_prototype(part)
        _worn[part] = uid if not uid.is_empty() else _blueprint(part)


func _blueprint(part: String) -> String:
    return host._equipped_part_blueprint(part)


func _is_worn(item: Dictionary) -> bool:
    return _worn.get(item["slot"], "") == (item["uid"] if not item["uid"].is_empty() else item["id"])


func _worn_name(part: String) -> String:
    if part == "weapon_r":
        var held := str(host.sera_display_rig.call("get_equipment_selection", part))
        if Parts.HandRules.LONG_BLADE_ARMS.values().has(held):
            return Parts.HandRules.TWO_HANDED[held]
    return Parts.PrototypeCatalog.equipment_lines(_blueprint(part)).get_slice("\n", 0)


func _blocker(part: String) -> Dictionary:
    return host.sera_display_rig.call("get_equipment_two_handed_blocker", part)


## 今の装備のせいで使えない部位なら、その理由。使えるなら空。
func blocked_reason(part: String) -> String:
    var owner_part := str(_blocker(part).get("owner", ""))
    if owner_part.is_empty():
        return ""
    return "%sの「%s」を装備している間は、%sを使えません" % [
        Parts.slot_label(owner_part), _worn_name(owner_part), Parts.slot_label(part)]


func _pick(item: Dictionary) -> void:
    var part: String = item["slot"]
    if not _blocker(part).is_empty():
        _say(blocked_reason(part), true)
        return
    if _is_worn(item):
        _say("%sは装備中です" % item["name"])
        return
    if not item["usable"]:
        _say("%sでは両手武器を持てません" % _worn_name("arms"), true)
        return
    var before := {"slot": part, "uid": SeraSave.get_equipped_prototype(part), "name": _worn_name(part),
        "set": host.sera_display_rig.call("get_equipment_selection", part)}
    var closed := _closed_slots()
    # サーベルの腕を外す時は、腕の長刃に替える前の武器を先に持たせておく
    var hand := _hand()
    var leaving: bool = part == "arms" and Parts.HandRules.LONG_BLADE_ARMS.values().has(hand["set"])
    if leaving:
        _wear("weapon_r", _rested_hand.get("set", Parts.PrototypeCatalog.default_rig_set("weapon_r")), _rested_hand.get("uid", ""))
    if not _wear(part, item["set"], item["uid"]):
        if leaving:
            _wear("weapon_r", hand["set"], hand["uid"])
        _say("装備できませんでした。元の装備のままです", true)
        return
    if part == "arms":
        if not leaving:
            hand = _hand()
        # サーベルの腕を付けたら、右手武器を「腕の長刃」にする
        var blades := Parts.HandRules.arm_blade_choice(host._current_system_equipment())
        if not blades.is_empty() and _wear("weapon_r", blades, ""):
            if not leaving:
                _rested_hand = hand
            leaving = true
        if leaving:
            before["hand"] = hand
        host.customize_part_preview_slot = "arms"
    _undo.append(before)
    _finish_change(part, "%sを装備しました" % item["name"], closed)


func _undo_last() -> void:
    if _undo.is_empty():
        return
    var last: Dictionary = _undo.back()
    if last.has("group"):
        if not _combos.apply(last["group"], last["set"]):
            _say("元に戻せませんでした", true)
            return
        _undo.pop_back()
        if comboing:
            _combos.show_group(last["group"])
        _say("コンボを「%s」に戻しました" % last["name"])
        _sync_state()
        return
    var closed := _closed_slots()
    # 腕の長刃はサーベルの腕にしか付かないので、腕の長刃へ戻す時は腕の後、ほかの武器へ戻す時は腕の前に替える
    var hand: Dictionary = last.get("hand", {})
    var to_blades: bool = Parts.HandRules.LONG_BLADE_ARMS.values().has(hand.get("set", ""))
    if not hand.is_empty() and not to_blades:
        _wear("weapon_r", hand["set"], hand["uid"])
    if not _wear(last["slot"], last["set"], last["uid"]):
        _say("元に戻せませんでした", true)
        return
    if to_blades:
        _wear("weapon_r", hand["set"], hand["uid"])
        host.customize_part_preview_slot = last["slot"]
    _undo.pop_back()
    if comboing or (not searching and slot != last["slot"]):
        show_slot(last["slot"])
    elif not searching and not _kind in ["", OWNED]:
        _read_worn()
        if _worn_kind() != _kind: # 別のカテゴリの武器へ戻った
            _open_kind(_worn_kind())
    _finish_change(last["slot"], "%sに戻しました" % last["name"], closed)


## いまの右手武器
func _hand() -> Dictionary:
    return {"set": str(host.sera_display_rig.call("get_equipment_selection", "weapon_r")),
        "uid": SeraSave.get_equipped_prototype("weapon_r")}


## 3D・保存・画面を同じ順で変える。保存できなければ見た目も元へ戻す。
func _wear(part: String, set_id: String, uid: String) -> bool:
    var rig: Node3D = host.sera_display_rig
    var previous: String = rig.call("get_equipment_selection", part)
    EquipmentPaint.carry(rig, part)
    host._clear_customization_part_glow()
    # 手に付ける計算の前に、棚へ掛けた武器を手の座標へ戻す。
    host._weapon_rack.release()
    var done: bool = rig.call("set_equipment_selection", part, set_id)
    if done:
        done = SeraSave.equip_prototype(part, uid) if not uid.is_empty() else (
            SeraSave.get_equipped_prototype(part).is_empty() or SeraSave.clear_equipped_prototype(part))
        if not done:
            rig.call("set_equipment_selection", part, previous)
    host.customize_part_preview_slot = part
    host._refresh_equipment_controls()
    host._refresh_customization_exhibit()
    host._update_projected_silhouettes()
    host.outline.queue_redraw()
    return done


func _finish_change(part: String, message: String, closed: Array[String]) -> void:
    _aim_part = part
    if searching:
        slot = part
    _glow_left = 0.0
    _read_worn()
    # 替えたことで使えなくなった部位と、また使えるようになった部位を添える。
    var shut: Array[String] = []
    var freed: Array[String] = []
    for other in Parts.SLOTS:
        if other != part and _blocker(other).is_empty() == closed.has(other):
            (freed if closed.has(other) else shut).append(Parts.slot_label(other))
    var blades: bool = part == "arms" and not Parts.HandRules.arm_blade_choice(host._current_system_equipment()).is_empty()
    if blades:
        freed.erase(Parts.slot_label("weapon_r"))
    if not shut.is_empty():
        message += "。%sは使えません" % "と".join(shut)
    if not freed.is_empty():
        message += "。%sは使えます" % "と".join(freed)
    if blades:
        message += "。右手武器は「%s」です" % _worn_name("weapon_r")
    _say(message, not shut.is_empty())
    if _field.is_editing():
        _stop_typing()
    _sync_state()
    _aim()


func _closed_slots() -> Array[String]:
    return Parts.SLOTS.filter(func(part: String) -> bool: return not _blocker(part).is_empty())


## 部位を開いた時の装備と比べる。左手が使えなくなって消えた項目は、変化ではないので出さない。
func _sync_changes() -> void:
    var old: Dictionary = {}
    for stat in StatRows.amounts(_baseline):
        old[stat["label"]] = stat["amount"]
    var rows: Array[Dictionary] = []
    for stat in StatRows.amounts(host._current_system_equipment()):
        var label: String = stat["label"]
        var change: float = stat["amount"] - old.get(label, stat["amount"])
        if absf(change) < 0.005:
            continue
        var better := (change > 0.0) != LOWER_IS_BETTER.has(label)
        rows.append({"label": label, "up": change > 0.0,
            "tint": Tiles.TEXT if label == "重量" else (Tiles.ACCENT if better else Tiles.CAUTION),
            "now": _figure(stat["amount"], stat["suffix"]), "change": _figure(absf(change), "")})
    _changes.rows = rows
    _place_changes()


static func _figure(amount: float, suffix: String) -> String:
    var number := ("%.2f" % amount).trim_suffix("0").trim_suffix("0").trim_suffix(".")
    return "×" + number if suffix == "×" else number + suffix


# ---------------------------------------------------------------- 検索欄

func _start_typing() -> void:
    _field.grab_focus()
    if not _field.is_editing():
        _field.edit()
    _field.caret_column = _field.text.length()
    _keyboard_wait = 0.0
    _window_height = DisplayServer.window_get_size().y
    if OS.has_feature("mobile"):
        DisplayServer.virtual_keyboard_show(_field.text, _field.get_global_rect())


func _stop_typing() -> void:
    if _field.is_editing():
        _field.unedit()
    if _field.has_focus():
        _field.release_focus()
        if OS.has_feature("mobile"):
            DisplayServer.virtual_keyboard_hide()
    _set_keyboard(0.0)


func _on_query_changed(_text: String) -> void:
    _speed = 0.0
    _scroll = 0.0
    _clear_button.visible = not _field.text.is_empty()
    _fill_grid()
    _sync_header()


func _use_suggestion(value: String) -> void:
    _field.text = value
    _on_query_changed(value)


func _clear_query() -> void:
    _field.clear()
    _on_query_changed("")


## 入力中はキーボードが下半分を隠すので、検索欄をそのすぐ上へ、結果をさらに上へ移す。
func _poll_keyboard(delta: float) -> void:
    if not OS.has_feature("mobile") or not _field.is_editing():
        return
    var window := maxi(1, DisplayServer.window_get_size().y)
    # 端末側が画面そのものを縮めた時は、その分を二重に引かない。
    var covered := DisplayServer.virtual_keyboard_get_height() - maxi(0, _window_height - window)
    var shown := DisplayServer.virtual_keyboard_get_height() > 0
    if shown:
        _set_keyboard(maxf(1.0, covered * size.y / window))
        _keyboard_wait = -1.0
    elif _keyboard_wait < 0.0:
        _stop_typing() # 端末側の操作でキーボードが閉じた
    else:
        _keyboard_wait += delta
        if _keyboard_wait > 0.7: # 高さを返さない端末では、半分弱を隠すものとして扱う
            _set_keyboard(size.y * 0.42)


func _set_keyboard(height: float) -> void:
    if absf(height - _keyboard) < 2.0 and (height > 0.0) == (_keyboard > 0.0):
        return
    _keyboard = height
    if not opened:
        return
    _layout()
    _scroll_to(_scroll)
    _place_changes()


# ---------------------------------------------------------------- 配置

func _inner_width() -> float:
    return host.hud.size.x - SIDE * 2.0


func _sheet_top() -> float:
    return TALL_TOP if _keyboard > 0.0 else _home_top()


## 文字入力をしていない時のシートの上端。ここより上が機体を見る場所。
func _home_top() -> float:
    var height: float = host.hud.size.y
    return height - minf(height * SHEET_RATIO, SHEET_MAX)


func _sheet_height() -> float:
    return host.hud.size.y - _sheet_top()


## 操作帯の上端から画面の下端まで。縦長の端末ほど下端を空け、親指を深く曲げずに届かせる。
func _bar_room() -> float:
    return BAR + maxf(18.0, host.hud.size.y * 0.02)


## 右手用の並び（左から右）。幅0は残り全部。左手用は左右を入れ替える。
func _spread(widths: Array[float], y: float) -> Array[Rect2]:
    var view: float = host.hud.size.x
    var rest := view - SIDE * 2.0 - GAP * (widths.size() - 1)
    for width in widths:
        rest -= width
    var areas: Array[Rect2] = []
    var x := SIDE
    for width in widths:
        var actual := width if width > 0.0 else rest
        areas.append(Rect2(view - x - actual if host.system_left_handed else x, y, actual, BAR))
        x += actual + GAP
    return areas


func _fit(node: Control, area: Rect2) -> void:
    node.position = area.position
    if node.size != area.size:
        node.size = area.size
        node.queue_redraw()


## 閉じている時の操作帯。hostの表示切替と戻るもここへ並べる。
func layout_dock() -> void:
    var bar: Panel = host.customize_mode_bar
    if bar == null or host.hud == null:
        return
    var here: bool = host.focused_target == "CUSTOMIZE"
    bar.visible = here and not opened
    if not here:
        return
    var view: Vector2 = host.hud.size
    var areas := _spread([64.0, 0.0, 84.0, 84.0, 112.0], view.y - _bar_room())
    _fit(host.back_panel, areas[0])
    host.back_arrow.size = areas[0].size
    _fit(bar, areas[1])
    _fit(_find_button, areas[2])
    _fit(_combo_dock, areas[3])
    _fit(_list_button, areas[4])
    var width := (areas[1].size.x - 10.0 - 12.0) / 3.0
    for i in range(host.customize_mode_tabs.size()):
        var tab: Panel = host.customize_mode_tabs[i]
        tab.position = Vector2(5.0 + i * (width + 6.0), 5.0)
        tab.size = Vector2(width, BAR - 10.0)
        host.customize_mode_labels[i].position = Vector2.ZERO
        host.customize_mode_labels[i].size = tab.size
    _hint.text = "部位や武器をタップすると一覧が開きます" if host.customize_display_mode == 0 else (
        "選択中の部位をもう一度タップで一覧")
    # 診断の2つは、指の届かない右上のまま。
    var diag: Panel = host.nexus_diag_button
    var probe: Panel = host.outline_debug_button
    if is_instance_valid(diag) and is_instance_valid(probe):
        var middle := view.y * 0.020 + clampf(view.y * 0.051, 51.0, 68.0) * 0.5
        diag.position = Vector2(view.x * 0.965 - diag.size.x, middle - diag.size.y * 0.5)
        probe.position = Vector2(diag.position.x - GAP - probe.size.x, middle - probe.size.y * 0.5)


## hostが画面を並べ直した後に呼ばれる。装備を替えるたびに通る。
func after_host_layout() -> void:
    if host.focused_target != "CUSTOMIZE":
        return
    if not opened:
        # 武器の行を操作帯に重ねない。
        for part in Parts.HAND_LABELS:
            var row: Control = host.customize_equipment_rows[part]["panel"]
            row.position.y -= maxf(0.0, row.get_global_rect().end.y - (
                host.hud.size.y - _bar_room() - GAP))
        return
    for panel: Control in [host.customize_stats_panel, host.customize_stats_scroll,
            host.customize_part_stats_panel, host.customize_right_panel, host.back_panel]:
        panel.hide()
    if host.customize_display_mode == 1:
        # 単体表示では、選んでいるパーツをシートの上に出し続ける。
        host.focus_panel.position = Vector2(SIDE, 104.0)
        host.focus_panel.size = Vector2.ONE * minf(_home_top() - 118.0, host.hud.size.x * 0.46)
        host._layout_single_part_preview()
    if _gathering or lent:
        return
    var before := _grid.size
    _layout()
    if _grid.size != before:
        _fill_grid()
        _aim()
    _place_changes()


func _layout() -> void:
    size = host.hud.size
    var height := _sheet_height()
    var tall := _keyboard > 0.0
    _sheet.size = Vector2(size.x, height)
    _set_offset(_offset)
    var inner := _inner_width()
    for node: Control in [_header, _undo_button, _mode_button, _close_button]:
        node.visible = not tall
    _kind_button.visible = not tall and _can_go_to_kinds()
    _strip.visible = not searching and not comboing and not tall
    _combo_strip.visible = comboing and not tall
    _combo_button.visible = not tall and slot == "weapon_r" and not searching and not comboing
    _search_box.visible = searching
    _clear_button.visible = searching and not _field.text.is_empty()
    var bar_y := height - _bar_room()
    var strip_y := bar_y - GAP - STRIP
    var search_y := height - _keyboard - GAP - BAR if tall else strip_y + (STRIP - BAR) * 0.5
    _fit(_search_box, Rect2(SIDE, search_y, inner, BAR))
    _field.position = Vector2(66.0, 0.0)
    _field.size = Vector2(inner - 66.0 - 90.0, BAR)
    _fit(_clear_button, Rect2(SIDE + inner - 82.0, search_y + 4.0, 78.0, BAR - 8.0))
    if tall:
        _grid.position = Vector2(SIDE, 12.0)
        _grid.size = Vector2(inner, maxf(120.0, search_y - GAP - 12.0))
        return
    _fit(_header, Rect2(0.0, 0.0, size.x, HEADER))
    var widths: Array[float] = [0.0, 100.0, 140.0]
    var buttons: Array[Control] = [_undo_button, _mode_button, _close_button]
    if _combo_button.visible:
        # カテゴリの隣に入れるので、ほかの幅を少し詰める。
        widths = [0.0, 96.0, 92.0, 116.0]
        buttons.insert(1, _combo_button)
    if _kind_button.visible:
        widths.insert(1, 116.0 if _combo_button.visible else 140.0)
        buttons.insert(1, _kind_button)
    var areas := _spread(widths, bar_y)
    for i in range(buttons.size()):
        _fit(buttons[i], areas[i])
    _strip.position = Vector2(SIDE, strip_y)
    var tab_width := (inner - 4.0 * (_tabs.size() - 1)) / _tabs.size()
    for i in range(Parts.SLOTS.size()):
        _fit(_tabs[Parts.SLOTS[i]], Rect2(i * (tab_width + 4.0), 0.0, tab_width, STRIP))
    _combo_strip.position = _strip.position
    _combos.layout_strip(inner, STRIP)
    _grid.position = Vector2(SIDE, HEADER + 4.0)
    _grid.size = Vector2(inner, maxf(120.0, strip_y - GAP - HEADER - 4.0))


func _place_changes() -> void:
    # 何も替えていない間は出さない。替えても性能が同じ時は、同じだと書いて出す。
    _changes.visible = opened and _keyboard <= 0.0 and _baseline != host._current_system_equipment()
    if not _changes.visible:
        return
    # 武器は棚の上の余白が横に長いので、項目が多ければ2列で使い切る。
    var wide: bool = host.customize_display_mode == 0 and _changes.rows.size() > 2 and (
        Parts.HAND_LABELS.has(_aim_part))
    _changes.columns = 2 if wide else 1
    var left := SIDE if wide else size.x * 0.51
    _changes.position = Vector2(left, 104.0)
    _changes.size = Vector2(size.x - SIDE - left, _changes.natural_height())
    _changes.queue_redraw()


# ---------------------------------------------------------------- カメラ

## シートで隠れない上側へ機体（武器なら棚）が来るよう、カメラを下へ傾ける。
## 位置も画角も変えないので、輪郭線の描画とずれない。
func _aim() -> void:
    if not opened:
        return
    var goal := _home
    if host.customize_display_mode == 0 and _keyboard <= 0.0:
        var view: Vector2 = host.hud.size
        var hand := Parts.HAND_LABELS.has(_aim_part)
        var target: Vector3 = host._weapon_rack.global_position if hand else (
            host.sera_display_rig.global_position + Vector3(0.0, 1.35, 0.0))
        var height := (_home_top() + (170.0 if hand else 30.0)) * 0.5
        var point: Vector3 = _home.affine_inverse() * target
        var lens := tan(deg_to_rad(host.cam.fov) * 0.5)
        var tilt := atan((1.0 - 2.0 * height / view.y) * lens) - atan2(point.y, -point.z)
        goal = Transform3D(_home.basis * Basis(Vector3.RIGHT, -clampf(tilt, 0.0, 0.9)), _home.origin)
    _move_camera(goal)


func _move_camera(goal: Transform3D) -> void:
    if _camera != null and _camera.is_valid():
        _camera.kill()
    var from: Transform3D = host.cam.transform
    if from.is_equal_approx(goal):
        return
    # 傾けると写る範囲が変わる。動く間は設備をすべて出し、止まってから写らないものを外す。
    if host._r6 != null:
        host._r6.restore_focus_devices()
    _camera = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _camera.tween_method(func(progress: float) -> void:
        host.cam.transform = from.interpolate_with(goal, progress), 0.0, 1.0, 0.22)
    _camera.finished.connect(func() -> void:
        host._refresh_focus_device_visibility()
        if not opened:
            host._layout_hud())


# ---------------------------------------------------------------- 毎フレーム

func _process(delta: float) -> void:
    if _held != null and not _held.held and Time.get_ticks_msec() - _held_at > 50:
        _held.held = true
    if _finger == NO_FINGER and _speed != 0.0:
        _speed *= exp(-3.4 * delta)
        if absf(_speed) < 24.0:
            _speed = 0.0
        else:
            _scroll_to(_scroll + _speed * delta)
    for i in range(mini(4, _waiting.size())):
        var card: Tiles.PartCard = _waiting.pop_front()
        if card.index >= 0:
            card.icon = IconAtlas.equipment_icon(card.item["id"], "craft")
            card.queue_redraw()
    if searching:
        Parts.prepare(_all, 8)
    if comboing:
        _combos.tick(delta)
    if _message_left > 0.0:
        _message_left -= delta
        if _message_left <= 0.0:
            _sync_header()
    if _glow_left > 0.0:
        _glow_left -= delta
        if _glow_left <= 0.0 and opened:
            host._clear_customization_part_glow()
    _poll_keyboard(delta)


# ---------------------------------------------------------------- タッチ

## 部位の行と、棚に掛けた武器。行はどこを触っても一覧を開く。
## 単体表示では、まだ選んでいない部位の1回目だけは表示の切替に使う。
func tap_rows(point: Vector2) -> void:
    if not is_instance_valid(host.sera_display_rig):
        return
    for part in Parts.SLOTS:
        var row: Button = host.customize_equipment_rows[part]["panel"]
        if not row.visible or not row.get_global_rect().has_point(point):
            continue
        var expand: Button = host.customize_equipment_rows[part]["expand"]
        var on_mark: bool = point.x > expand.get_global_rect().position.x - 14.0
        if host.customize_display_mode == 1 and part != host.customize_part_preview_slot and (
                not on_mark and _blocker(part).is_empty()):
            host._inspect_customization_part(part)
        else:
            open(part)
        return
    if host.customize_display_mode == 0:
        var mounted: String = host._weapon_rack.slot_at(point)
        if not mounted.is_empty():
            open(mounted)


## 使ったイベントならtrue。開いている間は、画面のどこを触ってもここで受け切る。
func route_input(event: InputEvent) -> bool:
    if host.focused_target != "CUSTOMIZE" or host.in_transition:
        return false
    if event is InputEventScreenTouch:
        if event.pressed:
            return _press(event.index, event.position)
        return _release(event.index, event.position, event.canceled)
    if event is InputEventScreenDrag:
        return _drag(event.index, event.position)
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            return _press(MOUSE, event.position) if event.pressed else (
                _release(MOUSE, event.position, false))
        if visible and event.pressed and event.button_index in [
                MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
            _scroll_to(_scroll + (-90.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 90.0))
        return visible
    if event is InputEventMouseMotion:
        return _drag(MOUSE, event.position)
    return false


func _press(index: int, point: Vector2) -> bool:
    if index == _finger:
        _drop_touch() # 前の指を離した知らせが失われていた
    if _finger != NO_FINGER or (visible and not opened):
        return visible
    if not opened:
        for button: Tiles.Tile in [_find_button, _combo_dock, _list_button]:
            if _dock.visible and button.get_global_rect().has_point(point):
                _hold(index, point, "dock", button)
                return true
        return false
    var stopped := absf(_speed) > 60.0 and _grid.get_global_rect().has_point(point)
    _speed = 0.0
    var top := _sheet.get_global_rect().position.y
    if point.y < top:
        var preview: Control = host.customize_single_part_preview
        if host.customize_display_mode == 1 and preview.get_global_rect().has_point(point):
            _hold(index, point, "preview", null)
            preview.call("feed_touch", index, true, point - preview.get_global_rect().position)
        else:
            _hold(index, point, "stage", null)
    elif _header.visible and point.y < top + HEADER:
        _hold(index, point, "header", null)
    else:
        # 流れている一覧に触れた時は、止めるだけで装備は替えない。
        _hold(index, point, "list", null if stopped else _tile_at(point))
    return true


func _hold(index: int, point: Vector2, zone: String, tile: Tiles.Tile) -> void:
    _finger = index
    _zone = zone
    _from = point
    _last = point
    _moved = false
    _held = tile
    _held_at = Time.get_ticks_msec()
    _trail.assign([Vector2i(_held_at, roundi(point.y))])


func _drag(index: int, point: Vector2) -> bool:
    if index != _finger:
        return visible
    var step := point - _last
    _last = point
    if _zone == "preview":
        var preview: Control = host.customize_single_part_preview
        preview.call("feed_drag", index, point - preview.get_global_rect().position)
        return true
    if not _moved:
        if point.distance_to(_from) < SLOP:
            return true
        _moved = true
        _let_go()
    match _zone:
        "list":
            _scroll_to(_scroll - step.y)
            _trail.append(Vector2i(Time.get_ticks_msec(), roundi(point.y)))
            if _trail.size() > 12:
                _trail.pop_front()
        "stage":
            host._rotate_customization_preview(step)
        "header":
            _set_offset(_offset + step.y)
    return true


func _release(index: int, point: Vector2, canceled: bool) -> bool:
    if index != _finger:
        return visible
    var zone := _zone
    var moved := _moved
    var tile := _held
    _drop_touch()
    if zone == "preview":
        var preview: Control = host.customize_single_part_preview
        preview.call("feed_touch", index, false, point - preview.get_global_rect().position)
        return true
    if zone == "header" and moved:
        if _offset > 90.0:
            close()
        else:
            _slide_sheet(_offset, 0.0, 0.12)
    elif zone == "list" and moved and not canceled:
        _speed = _release_speed()
    elif zone == "stage" and not moved and not canceled:
        var mounted: String = host._weapon_rack.slot_at(point) if host.customize_display_mode == 0 else ""
        if _field.is_editing():
            _stop_typing()
        elif mounted.is_empty():
            close()
        elif searching or comboing or mounted != slot:
            show_slot(mounted)
    elif tile != null and not moved and not canceled and tile.is_visible_in_tree() and (
            tile.get_global_rect().has_point(point)):
        if tile in [_find_button, _combo_dock, _list_button, _close_button] and Time.get_ticks_msec() < _guard_until:
            return true
        tile.action.call()
    return true


func _release_speed() -> float:
    var now := Time.get_ticks_msec()
    while _trail.size() > 1 and now - _trail[0].x > 110:
        _trail.pop_front()
    if _trail.size() < 2 or now - _trail[-1].x > 60:
        return 0.0
    var speed := 1000.0 * (_trail[0].y - _trail[-1].y) / maxf(8.0, _trail[-1].x - _trail[0].x)
    return clampf(speed, -5200.0, 5200.0) if absf(speed) > 140.0 else 0.0


func _let_go() -> void:
    if _held != null:
        _held.held = false
        _held = null


## 押している途中に中身が作り直されたら、離しても何も選ばない。
func _forget_press(parent: Control) -> void:
    if _held != null and parent.is_ancestor_of(_held):
        _let_go()


func _drop_touch() -> void:
    _let_go()
    _finger = NO_FINGER
    _zone = ""


## 通話などで画面を離れると、指を離した知らせが届かないことがある。
func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
        _drop_touch()


func _tile_at(point: Vector2) -> Tiles.Tile:
    var candidates: Array[Node] = [
        _clear_button, _search_box, _undo_button, _kind_button, _combo_button, _mode_button, _close_button]
    candidates.append_array(_strip.get_children())
    candidates.append_array(_combo_strip.get_children())
    if _grid.get_global_rect().has_point(point):
        candidates.append_array(_canvas.get_children())
    for node in candidates:
        if node is Tiles.Tile and node.is_visible_in_tree() and (
                node.get_global_rect().has_point(point)):
            return node
    return null
