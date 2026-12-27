extends Control
## カスタマイズ画面の枠。下の列の5つのボタンで、機体・武器・自分の機体・塗装・コンボを行き来する。
##
## 各ページは sera_customize_page.gd を土台にした別ファイル。ここは、開閉、下の列、装着、元に戻す、
## 3Dのカメラ、文字入力、タッチを受け持つ。
## 「元に戻す」は、何かを替えるまで出さない。替えた時の一言は、しばらくしたら消える。
## 自分の機体は、NEXUSに立っている本物の3Dをその場で映す。3Dを見せないページでは3Dを止める。
## よく押すものは下に集め、左利き設定では左右を入れ替える。
##
## 呼び出すのはcommand_nexus.gd。hostには型を付けない。
const Parts = preload("res://scripts/sera_customize_parts.gd")
const Tiles = preload("res://scripts/sera_customize_tiles.gd")
const Page = preload("res://scripts/sera_customize_page.gd")
const Machines = preload("res://scripts/sera_customize_machines.gd")
const Weapons = preload("res://scripts/sera_customize_weapons.gd")
const Mine = preload("res://scripts/sera_customize_mine.gd")
const PaintPage = preload("res://scripts/sera_equipment_paint_ui.gd")
const Combos = preload("res://scripts/sera_combo_sheet.gd")
const Portrait = preload("res://scripts/sera_customize_portrait.gd")
const StatRows = preload("res://scripts/sera_nexus_stat_rows.gd")
const IconAtlas = preload("res://scripts/sera_item_icons.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const EquipmentPaint = preload("res://scripts/sera_equipment_paint.gd")
const Edition = preload("res://scripts/sera_edition.gd")

const SIDE := 14.0
const GAP := 8.0
const BAR := 92.0 # 下の列の高さ
const EXIT := 62.0 # 「戻る」の幅
const BAND := 62.0 # 「元に戻す」の高さ
const UNDO := 156.0
const AWAY := 7.4 # カメラから自分の機体までの距離。どのページも同じにし、大きさは画角で合わせる
const TILT := deg_to_rad(4.0) # 見下ろす角度
const WHOLE_TURN := deg_to_rad(25.0) # 全身を見せる時に、正面から回す上限
const ROYAL_TURN := deg_to_rad(-20.0) # ロイヤルは剣を顔の高さに構えるので、逆へ回して刃を顔からよける
const HELD := "held" # 武器と盾も入れた全身
const SLOP := 16.0 # これ以上動いたら、タップではなく移動とみなす
const GUARD_MSEC := 280 # 開いた直後の二度押しを無視する時間
const HISTORY := 50
const MOUSE := -10
const NO_FINGER := -99
# 小さいほど有利な性能。重さだけは良し悪しを決めず、増減だけを示す。
const LOWER_IS_BETTER: Array[String] = ["攻撃EN消費", "ガードEN消費", "ガード移行"]
const TABS: Array[Array] = [["machines", "machines", "機体"], ["weapons", "sword", "武器"],
    ["mine", "machines", "自分の機体"], ["paint", "roller", "塗装"], ["combos", "combo", "コンボ"]]

var host: Node
var opened := false
var here := "machines" # 開いているページ
var pages: Dictionary = {}

var _tabs: Dictionary = {}
var _exit: Tiles.Tab
var _band: ColorRect
var _note: Tiles.Note
var _undo_button: Tiles.Command
var _find_button: Tiles.Tab
var _search_box: Tiles.Tile
var _field: LineEdit
var _clear_button: Tiles.Command
var _portrait: Portrait

var _worn: Dictionary = {} # 部位 → 倉庫のUID、または型番
var _undo: Array[Dictionary] = []
var _rested_hand := {} # 腕の長刃に替える前に持っていた右手武器
var _began: Dictionary = {} # カスタマイズを開いた時の装備。性能の増減を見る基準
var _message_left := 0.0
var _guard_until := 0

var _finger := NO_FINGER
var _zone := ""
var _from := Vector2.ZERO
var _last := Vector2.ZERO
var _moved := false
var _held: Tiles.Tile
var _held_at := 0
var _trail: Array[Vector2i] = [] # (時刻ms, y)

var _slide: Tween
var _camera: Tween
var _turn: Tween
var _front := 0.0 # 正面を向いている時の向き
var _turned := 0.0 # 正面から向け直した分
var _looking := false # 3Dを見せているページにいる
var _search_open := false
var _keyboard := 0.0 # キーボードが隠している高さ
var _keyboard_wait := 0.0
var _window_height := 0


func install(nexus: Node) -> void:
    host = nexus
    name = "CustomizePartsSheet"
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    hide()
    host.hud.add_child(self)
    set_process(false)
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 部品は、はじめて開く時に作る。
func _build() -> void:
    for entry in [["machines", Machines], ["weapons", Weapons], ["mine", Mine], ["paint", PaintPage], ["combos", Combos]]:
        var page: Page = entry[1].new()
        add_child(page)
        page.install(self)
        pages[entry[0]] = page
    for entry in TABS:
        var tab := Tiles.Tab.new()
        tab.icon = entry[1]
        tab.title = entry[2]
        tab.action = go.bind(entry[0])
        add_child(tab)
        _tabs[entry[0]] = tab
    _exit = Tiles.Tab.new()
    _exit.icon = "back"
    _exit.action = host._navigate_back
    add_child(_exit)
    _band = ColorRect.new()
    _band.color = Tiles.DESK
    _band.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(_band)
    _note = Tiles.Note.new()
    add_child(_note)
    _undo_button = Tiles.Command.new()
    _undo_button.title = "元に戻す"
    _undo_button.action = _undo_last
    add_child(_undo_button)
    _find_button = Tiles.Tab.new()
    _find_button.icon = "search"
    _find_button.action = _toggle_search
    add_child(_find_button)
    _build_search()
    _portrait = Portrait.new()
    add_child(_portrait)
    _portrait.taken.connect(func(art: Texture2D) -> void:
        _tabs["mine"].art = art
        _tabs["mine"].queue_redraw())


func _build_search() -> void:
    _search_box = Tiles.Tile.new()
    _search_box.draw.connect(func() -> void:
        _search_box.draw_plate()
        Tiles.Pen.glyph(_search_box, "search", Vector2(36.0, _search_box.size.y * 0.5), 30.0, Tiles.ACCENT))
    _search_box.action = _start_typing
    add_child(_search_box)
    _field = LineEdit.new()
    _field.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
    _clear_button = Tiles.Command.new()
    _clear_button.title = "やめる"
    _clear_button.action = _toggle_search
    add_child(_clear_button)


# ---------------------------------------------------------------- 開閉

func open(page := "machines") -> bool:
    if opened or host.focused_target != "CUSTOMIZE" or host.in_transition or (
            not is_instance_valid(host.sera_display_rig)):
        return false
    if pages.is_empty():
        _build()
    opened = true
    here = page
    _guard_until = Time.get_ticks_msec() + GUARD_MSEC
    _undo.clear()
    _began = gear()
    _message_left = 0.0
    _search_open = false
    _looking = false
    _turned = 0.0
    _front = host.sera_display_rig.rotation.y
    host.customize_touch_id = -1
    host.customize_mouse_drag = false
    host._clear_customization_part_glow()
    show()
    move_to_front()
    set_process(true)
    host._layout_hud()
    _portrait.ask()
    _enter()
    if _slide != null and _slide.is_valid():
        _slide.kill()
    position.y = size.y
    _slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    _slide.tween_property(self, "position:y", 0.0, 0.18)
    return true


## NEXUSの部屋へ戻る時に、hostが呼ぶ。カメラはhostが今の位置から動かす。
func close() -> void:
    if not opened:
        return
    _stop_typing()
    _drop_touch()
    for tween: Tween in [_slide, _camera, _turn]:
        if tween != null and tween.is_valid():
            tween.kill()
    position.y = 0.0
    pages[here].leave()
    for page: Page in pages.values():
        page.search = ""
        page.forget()
    _field.clear()
    opened = false
    _undo.clear()
    _show_world(true)
    set_process(false)
    hide()
    _show_diag(true)


func _exit_tree() -> void:
    if opened:
        _show_world(true)


## Androidの戻る操作。文字入力、検索、機体の詳細、NEXUSの順に1段ずつ戻る。
func step_back() -> bool:
    if not opened:
        return false
    if _field.is_editing():
        _stop_typing()
        return true
    if _searching():
        _toggle_search()
        return true
    if pages[here].step_back():
        return true
    if Time.get_ticks_msec() < _guard_until:
        return true
    return false # hostがNEXUSの部屋へ戻す


func go(id: String) -> void:
    if id == here:
        pages[here].step_back()
        return
    _stop_typing()
    pages[here].leave()
    here = id
    _message_left = 0.0
    _enter()


func _enter() -> void:
    for id: String in pages:
        pages[id].visible = id == here
        _tabs[id].chosen = id == here
    _read_worn()
    _field.text = pages[here].search
    pages[here].enter()
    refresh()


## ページの中で見せるものが変わった時（一覧と詳細の行き来など）。
func refresh() -> void:
    _face_front()
    layout()
    pages[here].sync()
    look()


# ---------------------------------------------------------------- 配置

## 下端の余白。縦長の端末ほど空け、親指を深く曲げずに届かせる。
func _bottom() -> float:
    return size.y - maxf(14.0, size.y * 0.018)


## 右手用の並び（左から右）。幅0は残りを等分。左手用は左右を入れ替える。
func spread(widths: Array[float], y: float, height: float) -> Array[Rect2]:
    var rest := size.x - SIDE * 2.0 - GAP * (widths.size() - 1)
    var open_count := 0
    for width in widths:
        rest -= width
        open_count += 1 if width == 0.0 else 0
    var areas: Array[Rect2] = []
    var x := SIDE
    for width in widths:
        var actual := width if width > 0.0 else rest / open_count
        areas.append(Rect2(size.x - x - actual if host.system_left_handed else x, y, actual, height))
        x += actual + GAP
    return areas


func layout() -> void:
    size = host.hud.size
    var page: Page = pages[here]
    var typing := _keyboard > 0.0
    var floor_y := _bottom() - BAR
    var areas := spread([EXIT, 0.0, 0.0, 0.0, 0.0, 0.0], floor_y, BAR)
    Page.fit(_exit, areas[0])
    for i in range(TABS.size()):
        Page.fit(_tabs[TABS[i][0]], areas[i + 1])
    if typing:
        floor_y = size.y - _keyboard
    _exit.visible = not typing
    for tab: Tiles.Tab in _tabs.values():
        tab.visible = not typing
    _search_box.visible = _searching()
    _clear_button.visible = _searching()
    if _searching():
        floor_y -= GAP + 74.0
        areas = spread([0.0, 120.0], floor_y, 74.0)
        Page.fit(_search_box, areas[0])
        Page.fit(_clear_button, areas[1])
        _field.position = Vector2(64.0, 0.0)
        _field.size = Vector2(areas[0].size.x - 72.0, 74.0)
    Page.fit(_band, Rect2(0.0, floor_y - GAP * 2.0 - BAND, size.x, BAND + GAP * 2.0))
    _place_band()
    if not page.listing():
        floor_y -= GAP + BAND
    _find_button.visible = page.can_search() and not _searching()
    Page.fit(_find_button, Rect2(size.x - SIDE - 64.0, 8.0, 64.0, 58.0))
    page.position = Vector2.ZERO
    page.size = Vector2(size.x, floor_y - GAP)
    page.room = Rect2(SIDE, 0.0, size.x - SIDE * 2.0, floor_y - GAP)
    page.lay()
    page.queue_redraw()
    queue_redraw()
    _show_diag(here == "mine" and page.more)


## 一言と「元に戻す」。どちらも要らない時は、帯ごと消す。
func _place_band() -> void:
    var saying := _message_left > 0.0
    var undoing := not _undo.is_empty()
    _band.visible = (saying or undoing) and _keyboard <= 0.0
    _note.visible = _band.visible and saying
    _undo_button.visible = _band.visible and undoing
    var widths: Array[float] = [0.0]
    if undoing:
        widths.append(UNDO)
    var areas := spread(widths, _band.position.y + GAP, BAND)
    Page.fit(_note, areas[0].grow_individual(-4.0, 0.0, -4.0, 0.0))
    if undoing:
        Page.fit(_undo_button, areas[1])


func _draw() -> void:
    if pages.is_empty():
        return
    var top: float = pages[here].size.y
    draw_rect(Rect2(0.0, top, size.x, size.y * 2.0), Tiles.DESK)


## hostが画面を並べ直した後に呼ばれる。
func after_host_layout() -> void:
    if not opened or host.focused_target != "CUSTOMIZE":
        return
    for panel: Control in [host.customize_stats_panel, host.customize_stats_scroll, host.customize_part_stats_panel,
            host.customize_right_panel, host.back_panel, host.focus_panel]:
        panel.hide()
    layout()
    look(true)


func layout_dock() -> void:
    if host.customize_mode_bar != null:
        host.customize_mode_bar.hide()


## 開発版の診断の2つのボタン。3Dを大きく見せるページでだけ、右上に出す。
func _show_diag(shown: bool) -> void:
    var diag: Control = host.nexus_diag_button
    var probe: Control = host.outline_debug_button
    if is_instance_valid(diag):
        diag.visible = shown and Edition.dev()
        if opened:
            diag.position = Vector2(size.x - SIDE - diag.size.x, 18.0)
    if is_instance_valid(probe):
        probe.visible = shown and opened and Edition.dev()
        if opened and is_instance_valid(diag):
            probe.position = Vector2(size.x - SIDE - probe.size.x, 24.0 + diag.size.y)


# ---------------------------------------------------------------- 今の状態

func gear() -> Dictionary:
    return host._current_system_equipment()


func _read_worn() -> void:
    for part in Parts.SLOTS:
        var uid: String = SeraSave.get_equipped_prototype(part)
        _worn[part] = uid if not uid.is_empty() else blueprint(part)


func blueprint(part: String) -> String:
    return host._equipped_part_blueprint(part)


func is_worn(item: Dictionary) -> bool:
    return blocker(item["slot"]).is_empty() and (
        _worn.get(item["slot"], "") == (item["uid"] if not item["uid"].is_empty() else item["id"]))


func worn_name(part: String) -> String:
    if part == "weapon_r":
        var held := str(host.sera_display_rig.call("get_equipment_selection", part))
        if Parts.HandRules.LONG_BLADE_ARMS.values().has(held):
            return Parts.HandRules.TWO_HANDED[held]
    return Parts.PrototypeCatalog.equipment_lines(blueprint(part)).get_slice("\n", 0)


func blocker(part: String) -> Dictionary:
    return host.sera_display_rig.call("get_equipment_two_handed_blocker", part)


## 今の装備のせいで使えない部位なら、その理由。使えるなら空。
func blocked_reason(part: String) -> String:
    var owner_part := str(blocker(part).get("owner", ""))
    if owner_part.is_empty():
        return ""
    return "%sの「%s」を装備している間は、%sを使えません" % [
        Parts.slot_label(owner_part), worn_name(owner_part), Parts.slot_label(part)]


## カスタマイズを開いた時から変わった性能。名前 → {"up": 増えたか, "tint": 良し悪しの色}
## 左手が使えなくなって消えた項目は、変化ではないので出さない。
func changes() -> Dictionary:
    var old: Dictionary = {}
    for stat in StatRows.amounts(_began):
        old[stat["label"]] = stat["amount"]
    var found: Dictionary = {}
    for stat in StatRows.amounts(gear()):
        var label: String = stat["label"]
        var change: float = stat["amount"] - old.get(label, stat["amount"])
        if absf(change) < 0.005:
            continue
        var better := (change > 0.0) != LOWER_IS_BETTER.has(label)
        found[label] = {"up": change > 0.0,
            "tint": Tiles.TEXT if label == "重量" else (Tiles.ACCENT if better else Tiles.CAUTION)}
    return found


## しばらくしたら消える一言。
func say(text: String, caution := false) -> void:
    _message_left = 3.2
    _note.say(text, caution)
    _place_band()


## 替えた後に呼ぶ。元に戻せるようにし、替えた事を一言で伝える。
func done(text: String, before: Dictionary, caution := false) -> void:
    _undo.append(before)
    if _undo.size() > HISTORY:
        _undo.pop_front()
    _read_worn()
    pages[here].sync()
    say(text, caution)


# ---------------------------------------------------------------- 装備

## 今の装備一式。部位 → {"set", "uid"}。使えない部位も、控えてある型式のまま持つ。
func outfit() -> Dictionary:
    var all: Dictionary = {}
    for part in Parts.SLOTS:
        all[part] = {"set": str(host.sera_display_rig.call("get_equipment_saved_selection", part)),
            "uid": SeraSave.get_equipped_prototype(part)}
    return all


## 品目をまとめて付ける。1回の「元に戻す」で全部戻る。items は部位→品目。
func wear(items: Dictionary, text: String) -> bool:
    var before := outfit()
    var closed := closed_slots()
    var rested := _rested_hand
    var target := before.duplicate()
    for part: String in items:
        target[part] = {"set": items[part]["set"], "uid": items[part]["uid"]}
    # サーベルの腕を外す時は、腕の長刃に替える前の武器を持たせる。付けた時は、右手武器を「腕の長刃」にする。
    if items.has("arms") and not items.has("weapon_r"):
        var blades: Array = Parts.HandRules.LONG_BLADE_ARMS.values()
        var was: bool = blades.has(before["weapon_r"]["set"])
        var now: String = Parts.HandRules.arm_blade_choice({"arms": items["arms"]["set"]})
        if not now.is_empty():
            if not was:
                _rested_hand = before["weapon_r"]
            target["weapon_r"] = {"set": now, "uid": ""}
        elif was:
            target["weapon_r"] = _rested_hand if not _rested_hand.is_empty() else {
                "set": Parts.PrototypeCatalog.default_rig_set("weapon_r"), "uid": ""}
    if not dress(target):
        _rested_hand = rested
        say("装備できませんでした。元の装備のままです", true)
        return false
    if outfit() == before:
        return false
    # 替えたことで使えなくなった部位と、また使えるようになった部位を添える。
    var shut: Array[String] = []
    var freed: Array[String] = []
    for part in Parts.SLOTS:
        if not items.has(part) and blocker(part).is_empty() == closed.has(part):
            (freed if closed.has(part) else shut).append(Parts.slot_label(part))
    if target["weapon_r"] != before["weapon_r"] and not items.has("weapon_r") and blocker("weapon_r").is_empty():
        freed.erase(Parts.slot_label("weapon_r"))
        text += "。右手武器は「%s」です" % worn_name("weapon_r")
    if not shut.is_empty():
        text += "。%sは使えません" % "と".join(shut)
    if not freed.is_empty():
        text += "。%sは使えます" % "と".join(freed)
    done(text, {"outfit": before, "rested": rested}, not shut.is_empty())
    look()
    return true


## 装備一式を、目標の姿にする。途中で付けられなければ、元の姿へ戻して false を返す。
func dress(target: Dictionary) -> bool:
    var before := outfit()
    var rig: Node3D = host.sera_display_rig
    host._clear_customization_part_glow()
    # 手に付ける計算の前に、棚へ掛けた武器を手の座標へ戻す。
    host._weapon_rack.release()
    var ok := _dress(rig, target)
    if not ok:
        _dress(rig, before)
    _read_worn()
    show_exhibit()
    return ok


## 塗った色を、下の列の小さな姿にも出す。
func repaint() -> void:
    _portrait.ask()


## 立っている機体と武器の構え・見え方を、今の装備に合わせる。
func show_exhibit() -> void:
    host._weapon_rack.release()
    host._refresh_customization_exhibit()
    host._update_projected_silhouettes()
    host.outline.queue_redraw()
    _portrait.ask()


func _dress(rig: Node3D, target: Dictionary) -> bool:
    var blades: Array = Parts.HandRules.LONG_BLADE_ARMS.values()
    # 使えるかどうかを決める部位を先に付ける（頭・胴 → ブースター、腕 → 右手 → 左手）。
    var order: Array[String] = ["head", "torso", "legs", "arms", "booster", "weapon_r", "weapon_l"]
    # 腕の長刃はその腕にしか付かない。外す時は、腕より前に右手を替える。
    if blades.has(str(rig.call("get_equipment_saved_selection", "weapon_r"))) and not blades.has(target["weapon_r"]["set"]):
        order.push_front("weapon_r")
    for part in order:
        var wanted: Dictionary = target[part]
        if _now(rig, part) == wanted:
            continue
        if not blocker(part).is_empty():
            continue # 使えない部位は、控えてある型式のままにする
        EquipmentPaint.carry(rig, part)
        if str(rig.call("get_equipment_saved_selection", part)) != wanted["set"] and (
                not rig.call("set_equipment_selection", part, wanted["set"])):
            return false
        var uid: String = wanted["uid"]
        if not (SeraSave.equip_prototype(part, uid) if not uid.is_empty() else (
                SeraSave.get_equipped_prototype(part).is_empty() or SeraSave.clear_equipped_prototype(part))):
            return false
        host.customize_part_preview_slot = part
    return true


func _now(rig: Node3D, part: String) -> Dictionary:
    return {"set": str(rig.call("get_equipment_saved_selection", part)), "uid": SeraSave.get_equipped_prototype(part)}


func closed_slots() -> Array[String]:
    return Parts.SLOTS.filter(func(part: String) -> bool: return not blocker(part).is_empty())


## 装備・塗装・コンボを、1手ずつ戻す。
func _undo_last() -> void:
    if _undo.is_empty():
        return
    var last: Dictionary = _undo.back()
    var ok := false
    if last.has("outfit"):
        ok = dress(last["outfit"])
        if ok:
            _rested_hand = last["rested"]
    elif last.has("paint"):
        ok = pages["paint"].put_back(last)
    elif last.has("group"):
        ok = pages["combos"].apply(last["group"], last["set"])
    if not ok:
        say("今は元に戻せませんでした", true)
        return
    _undo.pop_back()
    _read_worn()
    pages[here].undone(last)
    pages[here].sync()
    say("元に戻しました")
    look()


# ---------------------------------------------------------------- 3D

## 3Dを見せないページでは描画を止め、発熱と電池の減りを抑える。
func _show_world(shown: bool) -> void:
    var view := get_viewport()
    if view == null or view.disable_3d == not shown:
        return
    view.disable_3d = not shown
    var ink := view.get_node_or_null("SeraIDOutlineLayer/SeraIDOutlineControl")
    if ink != null:
        ink.call("set_source_suspended", not shown)


## 自分の機体を、ページが空けている枠にちょうど収める。
func look(quick := false) -> void:
    if not opened:
        return
    var area: Rect2 = pages[here].frame()
    _show_world(area.has_area())
    if not area.has_area():
        _looking = false
        return
    var part: String = pages[here].focus()
    var whole := not Parts.SLOTS.has(part)
    var turn := _facing(part)
    var seen := sight(part, turn)
    if not seen.has_area():
        return
    # 部位へ寄る時も、まわりが少し見えるだけの広さを残す。
    var high := maxf(seen.size.y * (1.06 if whole else 1.25), 0.55)
    var wide := maxf(seen.size.x * (1.06 if whole else 1.2), 0.55)
    var center: Vector3 = host.sera_display_rig.global_position + Vector3(seen.get_center().x, seen.get_center().y, 0.0)
    # カメラは機体の正面、少し上に置いたまま、向きだけを変えて枠の中央に写す。
    var off := area.get_center() - size * 0.5
    var pixels := minf(area.size.y / high, area.size.x / wide) # 1mを何画素に写すか
    var lens := pixels * AWAY
    for i in range(3): # 画面の端ほど大きく写る分を引く
        lens = pixels * AWAY / sqrt(1.0 + off.length_squared() / (lens * lens))
    var ray := Vector3(off.x, -off.y, -lens).normalized()
    var pitch := asin(clampf(-sin(TILT) / Vector2(ray.y, ray.z).length(), -1.0, 1.0)) - atan2(ray.y, -ray.z)
    var yaw := atan2(ray.x, -(Basis(Vector3.RIGHT, pitch) * ray).z)
    var goal := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch),
        center + Vector3(0.0, sin(TILT), cos(TILT)) * AWAY)
    _face(turn, quick or not _looking)
    _move_camera(goal, rad_to_deg(2.0 * atan(size.y * 0.5 / lens)), quick)


## 部位が画面で占める広さ（m）。機体の足元が原点で、右と上が正。部位を書かなければ身体の全部。
## HELD なら、身体のまわりの、はみ出し過ぎない所まで武器と盾も入れる。turn は、正面から回した角度。
func sight(part: String, turn: float) -> Rect2:
    if Parts.SLOTS.has(part):
        return _sight_of([part], turn)
    var body := _sight_of(Parts.BODY, turn)
    if part != HELD or not body.has_area():
        return body
    var held := _sight_of(Parts.HAND_LABELS.keys(), turn)
    if not held.has_area():
        return body
    var left := maxf(body.position.x - held.position.x, 0.0)
    var right := maxf(held.end.x - body.end.x, 0.0)
    var share := minf(1.0, body.size.x * 0.5 / maxf(left + right, 0.001))
    return body.grow_individual(left * share, clampf(body.position.y - held.position.y, 0.0, body.size.y * 0.06),
        right * share, clampf(held.end.y - body.end.y, 0.0, body.size.y * 0.18))


## 前へ踏み出した足ほど大きく低く写るので、カメラからの距離の分を入れて測る。
func _sight_of(parts: Array, turn: float) -> Rect2:
    var rig: Node3D = host.sera_display_rig
    var grown := rig.global_basis.get_scale().x
    var home := Transform3D(Basis(Vector3.UP, _front + turn).scaled(Vector3.ONE * grown), Vector3.ZERO) * rig.global_transform.affine_inverse()
    var corners := PackedVector3Array()
    for slot: String in parts:
        for mesh: MeshInstance3D in rig.call("get_equipment_visible_meshes", slot):
            if mesh.mesh != null and mesh.is_visible_in_tree():
                var piece := home * mesh.global_transform
                for i in range(8):
                    corners.append(piece * mesh.get_aabb().get_endpoint(i))
    if corners.is_empty():
        return Rect2()
    var low := INF
    var top := -INF
    for corner in corners:
        low = minf(low, corner.y)
        top = maxf(top, corner.y)
    var eye := Vector3(0.0, (low + top) * 0.5 + sin(TILT) * AWAY, cos(TILT) * AWAY)
    var seen := Rect2()
    for i in range(corners.size()):
        var at := eye.lerp(corners[i], eye.z / (eye.z - corners[i].z))
        seen = Rect2(at.x, at.y, 0.0, 0.0) if i == 0 else seen.expand(Vector2(at.x, at.y))
    return seen


## 待機は体をひねって構えるので、部位ごとに、その部位が向いている方を正面から見せる。
## 全身は、顔と胸の間を正面へ向ける。背中のブースターは後ろから見せる。
func _facing(part: String) -> float:
    var chest := _heading("Chest")
    if part == "booster":
        return chest + deg_to_rad(155.0)
    if part == "head":
        return _heading("Head")
    if part == "legs":
        return _heading("Waist")
    if Parts.BODY.has(part):
        return chest
    if Parts.HandRules.combo_for(str(host.sera_display_rig.call("get_equipment_selection", "weapon_r"))) == "ROYAL":
        return ROYAL_TURN
    return clampf((_heading("Head") + chest) * 0.5, -WHOLE_TURN, WHOLE_TURN)


## 骨が、機体の正面からどれだけ横を向いているか。呼吸で動く分は、5度きざみにして除く。
func _heading(bone: String) -> float:
    var rig: Node3D = host.sera_display_rig
    var node := rig.find_child(bone, true, false) as Node3D
    if node == null:
        return 0.0
    var way := rig.global_basis.inverse() * node.global_basis * Vector3.FORWARD
    return snappedf(atan2(way.x, -way.z), deg_to_rad(5.0))


## 指で回した分を戻す。場面が変わるごとに、正面から見せる。
func _face_front() -> void:
    if _turn != null and _turn.is_valid():
        _turn.kill()
    host.sera_display_rig.rotation.y = _front + _turned


## 機体の向きを、前の見せ方との差だけ変える。指で回した分は残す。
func _face(turned: float, quick: bool) -> void:
    var step := turned - _turned
    _turned = turned
    if is_zero_approx(step):
        return
    var rig: Node3D = host.sera_display_rig
    if _turn != null and _turn.is_valid():
        _turn.custom_step(1.0) # 途中の向き直りは終わらせてから続ける
    if quick:
        rig.rotate_y(step)
        return
    var done := [0.0]
    _turn = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _turn.tween_method(func(at: float) -> void:
        rig.rotate_y(step * at - done[0])
        done[0] = step * at, 0.0, 1.0, 0.30)


func _move_camera(goal: Transform3D, fov: float, quick: bool) -> void:
    if _camera != null and _camera.is_valid():
        _camera.kill()
    var from: Transform3D = host.cam.transform
    var from_fov: float = host.cam.fov
    if from.is_equal_approx(goal) and is_equal_approx(from_fov, fov):
        _looking = true
        return
    # 写る範囲が変わる。動く間は設備をすべて出し、止まってから写らないものを外す。
    if host._r6 != null:
        host._r6.restore_focus_devices()
    if quick or not _looking: # 3Dを見せ始める時は、動かさずに最初から枠に収めておく
        _looking = true
        host.cam.transform = goal
        host.cam.fov = fov
        host._refresh_focus_device_visibility()
        return
    _camera = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    _camera.tween_method(func(progress: float) -> void:
        host.cam.transform = from.interpolate_with(goal, progress)
        host.cam.fov = lerpf(from_fov, fov, progress), 0.0, 1.0, 0.22)
    _camera.finished.connect(host._refresh_focus_device_visibility)


## 3Dの上で指した所の部位。何も無ければ空。
func part_at(point: Vector2) -> String:
    var from: Vector3 = host.cam.project_ray_origin(point)
    var way: Vector3 = host.cam.project_ray_normal(point)
    var nearest := INF
    var found := ""
    for part in Parts.SLOTS:
        for mesh: MeshInstance3D in host.sera_display_rig.call("get_equipment_visible_meshes", part):
            if mesh.mesh == null or not mesh.is_visible_in_tree():
                continue
            var into := mesh.global_transform.affine_inverse()
            var start := into * from
            var ray := (into.basis * way).normalized()
            if mesh.get_aabb().grow(0.01).intersects_ray(start, ray) == null:
                continue
            var solid := mesh.mesh.generate_triangle_mesh()
            var hit: Dictionary = solid.intersect_ray(start, ray) if solid != null else {}
            if hit.is_empty():
                continue
            var away := from.distance_to(mesh.global_transform * (hit["position"] as Vector3))
            if away < nearest:
                nearest = away
                found = part
    # 腕に作り付けの武器は、腕の一部として扱う。
    if found == "weapon_r" and not blocker(found).is_empty():
        return "arms"
    return found


# ---------------------------------------------------------------- 検索

func _searching() -> bool:
    return _search_open and pages[here].can_search()


func _toggle_search() -> void:
    _search_open = not _search_open
    _field.placeholder_text = "名前・種類で探す（例：%s）" % ("斧" if here == "weapons" else "うさぎ")
    if _search_open:
        refresh()
        _start_typing()
        return
    _stop_typing()
    _field.clear()
    _on_query_changed("")
    refresh()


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
    if _field == null:
        return
    if _field.is_editing():
        _field.unedit()
    if _field.has_focus():
        _field.release_focus()
        if OS.has_feature("mobile"):
            DisplayServer.virtual_keyboard_hide()
    _set_keyboard(0.0)


func _on_query_changed(text: String) -> void:
    pages[here].search = text
    pages[here].lay()
    pages[here].sync()


## 検索語を持ったまま、もう一方の一覧へ移る。
func search_in(id: String) -> void:
    var text := _field.text
    go(id)
    _field.text = text
    _on_query_changed(text)


## 入力中はキーボードが下半分を隠すので、検索欄をそのすぐ上へ移す。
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
    if opened:
        layout()


# ---------------------------------------------------------------- 毎フレーム

func _process(delta: float) -> void:
    if _held != null and not _held.held and Time.get_ticks_msec() - _held_at > 50:
        _held.held = true
    var page: Page = pages[here]
    if _finger == NO_FINGER and page.reel != null:
        page.reel.tick(delta)
    page.tick(delta)
    page.feed()
    if _looking: # 3Dを見せている間だけ、構えた機体を動かす
        host.advance_customization_exhibit(delta)
    if _message_left > 0.0:
        _message_left -= delta
        if _message_left <= 0.0:
            _place_band()
    _poll_keyboard(delta)


# ---------------------------------------------------------------- タッチ

## 使ったイベントならtrue。開いている間は、画面のどこを触ってもここで受け切る。
func route_input(event: InputEvent) -> bool:
    if not opened or host.focused_target != "CUSTOMIZE" or host.in_transition:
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
        var reel: Tiles.Reel = pages[here].reel
        if event.pressed and reel != null and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
            reel.scroll_to(reel.scroll + (-90.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 90.0))
        return true
    if event is InputEventMouseMotion:
        return _drag(MOUSE, event.position)
    return false


func _press(index: int, point: Vector2) -> bool:
    if index == _finger:
        _drop_touch() # 前の指を離した知らせが失われていた
    if _finger != NO_FINGER or Time.get_ticks_msec() < _guard_until:
        return true
    var page: Page = pages[here]
    var reel: Tiles.Reel = page.reel if page.reel != null and page.reel.is_visible_in_tree() else null
    var stopped := false
    if reel != null:
        stopped = absf(reel.speed) > 60.0 and reel.get_global_rect().has_point(point)
        reel.speed = 0.0
    var zone := "list"
    var tile := Page.pick(get_children(), point)
    if tile == null and _band.visible and _band.get_global_rect().has_point(point):
        zone = "band" # 下に隠れているカードを押させない
    elif tile == null and page.grab(point):
        zone = "dial"
    elif tile == null:
        tile = null if stopped else page.tile_at(point) # 流れている一覧に触れた時は、止めるだけにする
        if tile == null and page.stage().has_point(point):
            zone = "stage"
    _finger = index
    _zone = zone
    _from = point
    _last = point
    _moved = false
    _held = tile
    _held_at = Time.get_ticks_msec()
    _trail.assign([Vector2i(_held_at, roundi(point.y))])
    return true


func _drag(index: int, point: Vector2) -> bool:
    if index != _finger:
        return true
    var step := point - _last
    _last = point
    if _zone == "dial":
        pages[here].pull(point)
        return true
    if not _moved:
        if point.distance_to(_from) < SLOP:
            return true
        _moved = true
        _let_go()
    if _zone == "stage":
        host._rotate_customization_preview(step)
    elif pages[here].reel != null and pages[here].reel.get_global_rect().has_point(_from):
        pages[here].reel.scroll_to(pages[here].reel.scroll - step.y)
        _trail.append(Vector2i(Time.get_ticks_msec(), roundi(point.y)))
        if _trail.size() > 12:
            _trail.pop_front()
    return true


func _release(index: int, point: Vector2, canceled: bool) -> bool:
    if index != _finger:
        return true
    var zone := _zone
    var moved := _moved
    var tile := _held
    _drop_touch()
    if canceled or zone == "dial":
        return true
    if moved:
        var reel: Tiles.Reel = pages[here].reel
        if zone == "list" and reel != null and reel.get_global_rect().has_point(_from):
            reel.speed = _release_speed()
        return true
    if _field.is_editing() and tile != _search_box and tile != _clear_button and tile == null:
        _stop_typing()
    if zone == "stage":
        pages[here].tap_stage(point)
    elif tile != null and tile.is_visible_in_tree() and tile.get_global_rect().has_point(point) and tile.action.is_valid():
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


func _drop_touch() -> void:
    _let_go()
    if _zone == "dial":
        pages[here].let_go()
    _finger = NO_FINGER
    _zone = ""


## 通話などで画面を離れると、指を離した知らせが届かないことがある。
func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
        _drop_touch()
