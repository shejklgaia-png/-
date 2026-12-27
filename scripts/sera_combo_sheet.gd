extends "res://scripts/sera_customize_page.gd"
## コンボセットを選ぶページ。装備中の武器で選べるコンボセットだけを、動く見本つきで並べる。
## 入力ごとの技は、選んでいる物にだけ書く。ほかの種類の武器の分は「ほかの武器」から選ぶ。
## 選んだ値は SeraSave に入り、戦闘の動きは sera_arms.gd が切り替える。
const Info = preload("res://scripts/sera_combo_info.gd")
const HandRules = Info.HandRules
const COLUMNS := 3
const TINT := Color("#b3c6d2")

var group := "" # 空なら、武器の種類の一覧
var _filled := "" # 並べた時の条件
var _cards: Array[Tiles.ComboCard] = []
var _films: Dictionary = {} # 読み込み中と読み込み済みの見本
var _clock := 0.0


func build() -> void:
    reel_on(func(_kind: String) -> Tiles.Tile: return Tiles.PartCard.new(), _bind)


## 装備中の武器の種類。コンボセットを選べない武器なら空。
func worn_group() -> String:
    return HandRules.weapon_class(str(sheet.gear().get("weapon_r", "")))


func listing() -> bool:
    return true


func enter() -> void:
    _filled = ""
    group = worn_group()
    if group.is_empty():
        sheet.say("今の武器は、コンボを選べません")


func leave() -> void:
    reel.clear()
    _cards.clear()
    _films.clear()


func _show_group(id: String) -> void:
    group = id
    reel.scroll_to(0.0)
    sheet.refresh()


func step_back() -> bool:
    var worn := worn_group()
    if group == worn:
        return false
    _show_group(worn if group.is_empty() else "")
    return true


func lay() -> void:
    fit(reel, Rect2(SIDE, HEAD, room.size.x + 9.0, room.end.y - HEAD))
    var key := "%s|%s|%s" % [reel.size, group, HandRules.combo_choice(group) if not group.is_empty() else ""]
    if key != _filled:
        _filled = key
        _put()


func _put() -> void:
    reel.clear()
    _cards.clear()
    if group.is_empty():
        var tiles: Array = Info.GROUPS.keys().map(func(id: String) -> Dictionary:
            return {"name": Info.GROUPS[id]["title"], "uid": "", "id": Info.GROUPS[id]["icon"], "group": id})
        reel.finish(rows_of_parts(tiles, 2.0, COLUMNS, false) + FOOT)
        return
    var y := 2.0
    for choice: String in HandRules.COMBO_SETS[group]:
        var info: Dictionary = Info.SETS[Info.key_of(group, choice)]
        var card := Tiles.ComboCard.new()
        card.title = info["name"]
        card.steps = info["steps"]
        card.chosen = choice == HandRules.combo_choice(group)
        var width := room.size.x - Tiles.ComboCard.LEFT - 14.0
        card.note = Pen.lines_of(LaboSkin.ui_font(), info["note"], Tiles.ComboCard.NOTE_PX, width)
        card.moves = _rows(info["moves"], width) if card.chosen else []
        card.action = _choose.bind(choice)
        card.set_meta("combo", choice)
        var tall := Tiles.ComboCard.height_for(card.note.size(), card.moves.size())
        reel.fix(card, Rect2(0.0, y, room.size.x, tall))
        _cards.append(card)
        y += tall + 10.0
    var others := Tiles.Command.new()
    others.title = "ほかの武器のコンボ"
    others.action = _show_group.bind("")
    reel.fix(others, Rect2(0.0, y + 6.0, room.size.x, 68.0))
    reel.finish(y + 74.0 + FOOT)
    _ask_films()


func _bind(card: Tiles.Tile, item: Dictionary) -> void:
    card.item = item
    card.lines = item["lines"]
    card.tint = TINT
    card.chosen = item["group"] == worn_group()
    card.action = _show_group.bind(item["group"])
    show_icon(card, sheet.blueprint("weapon_r") if card.chosen else item["id"])


func sync() -> void:
    lay()
    queue_redraw()


func _choose(chosen: String) -> void:
    var before := HandRules.combo_choice(group)
    var said := "「%s」" % Info.name_of(group, chosen)
    if chosen == before:
        sheet.say(said + "を使っています")
    elif apply(group, chosen):
        sheet.done("%sにしました" % said, {"group": group, "set": before})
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
    if last.has("group"):
        group = last["group"]


func _draw() -> void:
    draw_floor()
    title("武器の種類を選ぶ" if group.is_empty() else "%sのコンボ" % Info.GROUPS[group]["title"])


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
