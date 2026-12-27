extends "res://scripts/sera_customize_page.gd"
## コンボセットを選ぶページ。下のボタンで武器種を切り替え、選べるコンボセットを動く見本つきで並べる。
## 選んだ値は SeraSave に入り、戦闘の動きは sera_arms.gd が切り替える。
const Info = preload("res://scripts/sera_combo_info.gd")
const HandRules = Info.HandRules
const RAIL := 96.0

var group := ""
var _tabs: Dictionary = {}
var _cards: Array[Tiles.ComboCard] = []
var _films: Dictionary = {} # 読み込み中と読み込み済みの見本
var _clock := 0.0


func build() -> void:
    reel_on(Callable(), Callable())
    for id: String in Info.GROUPS:
        var tab := Tiles.GroupTab.new()
        tab.lines = Info.GROUPS[id]["tab"]
        tab.action = _show_group.bind(id)
        add_child(tab)
        _tabs[id] = tab


## 装備中の武器の種類。コンボセットを選べない武器なら空。
func worn_group() -> String:
    return HandRules.weapon_class(str(sheet.gear().get("weapon_r", "")))


func enter() -> void:
    var worn := worn_group()
    group = worn if not worn.is_empty() else (group if Info.GROUPS.has(group) else Info.GROUPS.keys()[0])


func leave() -> void:
    reel.clear()
    _cards.clear()
    _films.clear()


func _show_group(id: String) -> void:
    group = id
    sheet.refresh()


func lay() -> void:
    tile(_tabs.values(), Rect2(room.position.x, room.end.y - RAIL, room.size.x, 0.0), _tabs.size(), RAIL, 4.0)
    fit(reel, Rect2(SIDE, HEAD, room.size.x + 9.0, room.end.y - RAIL - GAP - HEAD))
    _put()


func _put() -> void:
    reel.clear()
    _cards.clear()
    var y := 4.0
    for chosen: String in HandRules.COMBO_SETS[group]:
        var info: Dictionary = Info.SETS[Info.key_of(group, chosen)]
        var card := Tiles.ComboCard.new()
        card.title = info["name"]
        card.steps = info["steps"]
        var width := room.size.x - Tiles.ComboCard.LEFT - 14.0
        card.note = Pen.lines_of(LaboSkin.ui_font(), info["note"], Tiles.ComboCard.NOTE_PX, width)
        card.moves = _rows(info["moves"], width)
        card.action = _choose.bind(chosen)
        card.set_meta("combo", chosen)
        var tall := Tiles.ComboCard.height_for(card.note.size(), card.moves.size())
        reel.fix(card, Rect2(0.0, y, room.size.x, tall))
        _cards.append(card)
        y += tall + 10.0
    reel.finish(y)
    _ask_films()


func sync() -> void:
    var worn := worn_group()
    for id: String in _tabs:
        var tab: Tiles.GroupTab = _tabs[id]
        show_icon(tab, sheet.blueprint("weapon_r") if id == worn else str(Info.GROUPS[id]["icon"]))
        tab.worn = id == worn
        tab.chosen = id == group
        tab.queue_redraw()
    for card in _cards:
        card.chosen = str(card.get_meta("combo")) == HandRules.combo_choice(group)
    queue_redraw()


func _choose(chosen: String) -> void:
    var before := HandRules.combo_choice(group)
    var said := "「%s」" % Info.name_of(group, chosen)
    if chosen == before:
        sheet.say(said + "は使用中です")
    elif apply(group, chosen):
        sheet.done("%sのコンボを%sにしました" % [Info.GROUPS[group]["title"], said], {"group": group, "set": before})
    else:
        sheet.say("替えられませんでした。元のままです", true)


## 値を入れ、立っている機体と武器の見え方を合わせる。
func apply(id: String, chosen: String) -> bool:
    if not SeraSave.set_combo_slot(id, chosen):
        return false
    if id == worn_group():
        sheet.show_exhibit()
    return true


func undone(last: Dictionary) -> void:
    if last.has("group") and last["group"] != group:
        _show_group(last["group"])


func _note() -> String:
    var worn := worn_group()
    var title_now: String = Info.GROUPS[group]["title"]
    if worn == group:
        return "装備中の「%s」で使います" % sheet.worn_name("weapon_r")
    if not worn.is_empty():
        return "%sを装備した時に使います" % title_now
    if not HandRules.built_in_weapon(sheet.gear()).is_empty() or HandRules.ARM_COMBOS.has(str(sheet.gear().get("weapon_r", ""))):
        return "今の腕は専用の連撃で戦います。ほかの武器の分は選べます"
    return "今の武器はノーマルだけです。ほかの武器の分は選べます"


func _draw() -> void:
    draw_floor(reel.position.y + reel.size.y + 2.0)
    title("コンボ", Info.GROUPS[group]["title"], _note())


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
