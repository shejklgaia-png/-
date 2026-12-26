extends RefCounted
## コンボセット選択画面。sera_customize_sheet.gd の一覧の面を借りて、武器種の切替と、選べるコンボセットを並べる。
## 選んだ値は SeraSave に入り、戦闘の動きは sera_arms.gd が切り替える。
const Info = preload("res://scripts/sera_combo_info.gd")
const Tiles = preload("res://scripts/sera_customize_tiles.gd")
const IconAtlas = preload("res://scripts/sera_item_icons.gd")
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")
const HandRules = Info.HandRules

var sheet: Control
var group := ""
var strip: Control
var _tabs: Dictionary = {}
var _cards: Array[Tiles.ComboCard] = []
var _films: Dictionary = {} # 読み込み中と読み込み済みの見本
var _clock := 0.0


func install(owner: Control, holder: Control) -> void:
    sheet = owner
    strip = holder
    for id: String in Info.GROUPS:
        var tab := Tiles.GroupTab.new()
        tab.lines = Info.GROUPS[id]["tab"]
        tab.action = show_group.bind(id)
        strip.add_child(tab)
        _tabs[id] = tab


## 装備中の武器の種類。コンボセットを選べない武器なら空。
func worn_group() -> String:
    return HandRules.weapon_class(str(sheet.host._current_system_equipment().get("weapon_r", "")))


func enter() -> void:
    var worn := worn_group()
    group = worn if not worn.is_empty() else (group if Info.GROUPS.has(group) else Info.GROUPS.keys()[0])


func leave() -> void:
    _cards.clear()
    _films.clear()


func show_group(id: String) -> void:
    group = id
    sheet._message_left = 0.0
    sheet._refresh()


func layout_strip(width: float, height: float) -> void:
    var gap := 4.0
    var each := (width - gap * (_tabs.size() - 1)) / _tabs.size()
    var x := 0.0
    for id: String in _tabs:
        sheet._fit(_tabs[id], Rect2(x, 0.0, each, height))
        x += each + gap


func title() -> String:
    return "コンボセット ＞ " + str(Info.GROUPS[group]["title"])


func detail() -> String:
    var worn := worn_group()
    if worn == group:
        return "装備中：" + str(sheet._worn_name("weapon_r"))
    if worn.is_empty():
        return "いまの武器はノーマルだけです"
    return "この武器種を装備した時に使います"


## カードを並べ、使った高さを返す。
func put(canvas: Control, width: float, extras: Array[Control]) -> float:
    _cards.clear()
    var y := 4.0
    var font: Font = LaboSkin.ui_font()
    for chosen: String in HandRules.COMBO_SETS[group]:
        var info: Dictionary = Info.SETS[Info.key_of(group, chosen)]
        var card := Tiles.ComboCard.new()
        card.title = info["name"]
        card.steps = info["steps"]
        var room := width - Tiles.ComboCard.LEFT - 14.0
        card.note = _wrap(font, info["note"], Tiles.ComboCard.NOTE_PX, room)
        card.moves = _rows(info["moves"], room)
        card.action = _choose.bind(chosen)
        card.position = Vector2(0.0, y)
        card.size = Vector2(width, Tiles.ComboCard.height_for(card.note.size(), card.moves.size()))
        card.set_meta("combo", chosen)
        canvas.add_child(card)
        extras.append(card)
        _cards.append(card)
        y += card.size.y + 8.0
    _ask_films()
    return y


func sync() -> void:
    var worn := worn_group()
    for id: String in _tabs:
        var tab: Tiles.GroupTab = _tabs[id]
        tab.icon = IconAtlas.equipment_icon(sheet._blueprint("weapon_r") if id == worn else str(Info.GROUPS[id]["icon"]), "warehouse")
        tab.worn = id == worn
        tab.chosen = id == group
        tab.queue_redraw()
    for card in _cards:
        card.chosen = str(card.get_meta("combo")) == HandRules.combo_choice(group)


func _choose(chosen: String) -> void:
    var before := HandRules.combo_choice(group)
    var said := "「%s」" % Info.name_of(group, chosen)
    if chosen == before:
        sheet._say(said + "は使用中です")
        return
    if not apply(group, chosen):
        sheet._say("替えられませんでした。元のままです", true)
        return
    sheet._undo.append({"slot": "weapon_r", "group": group, "set": before,
        "title": Info.GROUPS[group]["title"], "name": Info.name_of(group, before)})
    sheet._say("%sを%sにしました" % [Info.GROUPS[group]["title"], said])
    sheet._sync_state()


## 値を入れ、飾ってある機体と武器の見え方を合わせる。
func apply(id: String, chosen: String) -> bool:
    var host: Node = sheet.host
    if not SeraSave.set_combo_slot(id, chosen):
        return false
    if id == worn_group():
        host._weapon_rack.release()
        host._refresh_customization_exhibit()
        host._update_projected_silhouettes()
        host.outline.queue_redraw()
    return true


# ---- 見本の動き

func _ask_films() -> void:
    var wanted: Dictionary = {}
    for card in _cards:
        var key := Info.key_of(group, str(card.get_meta("combo")))
        if not Info.FRAMES.has(key):
            continue
        var path: String = Info.PREVIEW % key
        wanted[path] = true
        card.set_meta("film", path)
        card.grid = Vector2i(Info.FRAMES[key][0], Info.FRAMES[key][1])
        if not _films.has(path) and ResourceLoader.load_threaded_request(path) == OK:
            _films[path] = null
    # 見えていない武器種の絵は持ち続けない。
    for path: String in _films.keys():
        if not wanted.has(path) and _films[path] != null:
            _films.erase(path)


func tick(delta: float) -> void:
    _clock += delta
    for card in _cards:
        if not card.has_meta("film"):
            continue
        var path: String = card.get_meta("film")
        if card.film == null:
            if _films.get(path) == null and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
                _films[path] = ResourceLoader.load_threaded_get(path)
            card.film = _films.get(path)
            card.queue_redraw()
        card.frame = int(_clock * Info.PREVIEW_FPS) % card.grid.x


# ---- 文字の折り返し

static func _wrap(font: Font, text: String, px: int, width: float) -> PackedStringArray:
    var lines := PackedStringArray()
    var line := ""
    for letter in text:
        if letter == "\n":
            lines.append(line)
            line = ""
            continue
        # 句読点は行の頭に置かない。
        if Tiles.Pen.text_width(font, line + letter, px) > width and not letter in "、。":
            lines.append(line)
            line = ""
        line += letter
    lines.append(line)
    return lines


## 入力と技の組を、入るだけ1行に並べる。
static func _rows(moves: Array, width: float) -> Array:
    var rows: Array = []
    var used := INF
    for move: Array in moves:
        var need := Tiles.Pen.text_width(LaboSkin.control_font(), move[0], Tiles.ComboCard.MOVE_PX - 1) + 21.0 \
            + Tiles.Pen.text_width(LaboSkin.ui_font(), move[1], Tiles.ComboCard.MOVE_PX) + 18.0
        if used + need > width + 18.0:
            rows.append([])
            used = 0.0
        rows[-1].append(move)
        used += need
    return rows
