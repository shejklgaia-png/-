extends "res://scripts/sera_customize_page.gd"
## 機体から選ぶ。頭から腿までのカードを仲間ごとに並べ、機体を押すと、もらう部位を選ぶ。
## 全身がそろわない「単品」と、倉庫の装備は最後に並ぶ。
## カードの絵は tools/machine_cards で本編の3Dモデルを撮ったもの。絵の無い機体は部位の絵で代える。
const BodyArt = preload("res://scripts/sera_customize_body.gd")
const Maps = preload("res://assets/machines/parts.gd")
const CARD := "res://assets/machines/card/%s.webp"
const FULL := "res://assets/machines/full/%s.webp"
const CARD_SHAPE := 482.0 / 340.0
const FULL_SIZE := Vector2(600.0, 1000.0) # 全身の絵の画素。部位の地図の目盛りと合わせる
const COLUMNS := 3
const RAIL := 88.0
const TINTS: Array[Color] = [Color("#b3c6d2"), Color("#a9c0e2"), Color("#cfd8dc"), Color("#dfc6d9"),
    Color("#dcc3a0"), Color("#b9ccbd"), Color("#d6d1c2")]
const LETTERS := {"h": "head", "t": "torso", "a": "arms", "l": "legs", "b": "booster"}

var open_id := "" # 部位を選んでいる機体。空なら一覧
var _all: Array[Dictionary] = []
var _base: Dictionary = {} # 機体を開いた時の装備一式
var _gives: Dictionary = {} # 部位（all は全身）→ ボタン
var _body: BodyArt # 左の、機体の姿
var _arrow: Control
var _back: Tiles.Command
var _before: Tiles.Tab
var _after: Tiles.Tab
var _filled := "" # 一覧を並べた時の条件


func build() -> void:
    reel_on(func(kind: String) -> Tiles.Tile:
        return Tiles.MachineCard.new() if kind == "machine" else Tiles.PartCard.new(), _bind)
    _body = BodyArt.new()
    _body.action = _touch
    add_child(_body)
    for part: String in ["all"] + Parts.BODY:
        var button := Tiles.Give.new()
        button.title = "全身" if part == "all" else Parts.slot_label(part)
        button.action = _give.bind(part)
        add_child(button)
        _gives[part] = button
    _back = command("", "機体一覧へ", func() -> void: step_back())
    _before = _arrow_button("back", -1)
    _after = _arrow_button("next", 1)
    _arrow = Control.new()
    _arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _arrow.draw.connect(func() -> void:
        _arrow.draw_circle(Vector2.ZERO, 22.0, Tiles.PICK)
        Pen.glyph(_arrow, "next", Vector2(1.5, 0.0), 26.0, Tiles.DARK))
    add_child(_arrow)


func _arrow_button(icon: String, way: int) -> Tiles.Tab:
    var button := Tiles.Tab.new()
    button.icon = icon
    button.action = _step.bind(way)
    add_child(button)
    return button


func can_search() -> bool:
    return open_id.is_empty()


func enter() -> void:
    _all = Parts.machines(sheet.gear(), _stored())
    _filled = ""
    if _find(open_id).is_empty():
        open_id = ""


func _stored() -> Array:
    var items: Array = []
    for part in Parts.BODY:
        items.append_array(Parts.items_for(part, {}, SeraSave.get_visible_owned_prototypes(part)).filter(
            func(item: Dictionary) -> bool: return not item["uid"].is_empty()))
    return items


func _find(id: String) -> Dictionary:
    for machine in _all:
        if machine["id"] == id:
            return machine
    return {}


static func tint_of(kin: int) -> Color:
    return TINTS[kin] if kin < TINTS.size() else TINTS[0]


# ---- 配置

func lay() -> void:
    var listing := open_id.is_empty()
    reel.visible = listing
    for tab in rail:
        tab.visible = listing and search.is_empty()
    for node: Control in [_body, _arrow, _before, _back, _after] + _gives.values():
        node.visible = not listing
    if listing:
        _lay_list()
    else:
        _lay_machine()


func _lay_list() -> void:
    var foot := room.end.y - (RAIL + GAP if search.is_empty() else 0.0)
    fit(reel, Rect2(SIDE, HEAD, room.size.x + 9.0, maxf(80.0, foot - HEAD)))
    var key := "%s|%s" % [reel.size, search]
    if key != _filled:
        _filled = key
        _fill()
    if not rail.is_empty():
        tile(rail, Rect2(room.position.x, foot + GAP, room.size.x, 0.0), rail.size(), RAIL, 4.0)


func _fill() -> void:
    reel.clear()
    var shown := _all if search.is_empty() else _matches()
    if shown.is_empty():
        notice("「%s」に合う機体はありません" % search, "武器の中から探す", sheet.search_in.bind("weapons"))
        return
    var gap := 8.0
    var width := (room.size.x - gap * (COLUMNS - 1)) / COLUMNS
    var y := 2.0
    var entries: Array[Dictionary] = []
    for start in _kins(shown):
        var group := shown.filter(func(machine: Dictionary) -> bool: return machine["kin"] == start)
        var first: Dictionary = group[0]["items"]
        entries.append({"title": Parts.kin_name(start), "y": y,
            "art": first.get("head", first.values()[0])["id"]})
        y = heading(Parts.kin_name(start), y)
        if group[0]["whole"]:
            var tall := roundf(width * CARD_SHAPE)
            for i in range(group.size()):
                reel.add("machine", group[i], Rect2((i % COLUMNS) * (width + gap),
                    y + floori(float(i) / COLUMNS) * (tall + gap), width, tall))
            y += ceilf(float(group.size()) / COLUMNS) * (tall + gap)
        else:
            var items: Array = []
            for machine in group:
                var item: Dictionary = machine["items"].values()[0]
                item["machine"] = machine["id"]
                items.append(item)
            y = rows_of_parts(items, y, COLUMNS + 1)
        y += 10.0
    if search.is_empty():
        fill_rail(entries)
    reel.finish(y)


func _kins(shown: Array[Dictionary]) -> Array[int]:
    var found: Array[int] = []
    for machine in shown:
        if not found.has(machine["kin"]):
            found.append(machine["kin"])
    return found


## 名前か、仲間の名前が合う機体。
func _matches() -> Array[Dictionary]:
    var items: Array[Dictionary] = []
    for machine in _all:
        for item: Dictionary in machine["items"].values():
            items.append(item)
    var found := Parts.find(items, search)
    var hits: Array = found["named"] + found["described"]
    var words := Parts.tokens_of(search)
    return _all.filter(func(machine: Dictionary) -> bool:
        var kin := Parts.normalize(Parts.kin_name(machine["kin"]))
        return machine["items"].values().any(func(item: Dictionary) -> bool: return hits.has(item)) or (
            not words.is_empty() and words.all(func(word: String) -> bool: return kin.contains(word))))


func _lay_machine() -> void:
    var spare := maxf(0.0, room.end.y - 1040.0) # 縦に余る分は、ボタンにも回す
    var y := room.end.y - 66.0
    var areas: Array[Rect2] = sheet.spread([104.0, 0.0, 104.0] as Array[float], y, 66.0)
    if sheet.host.system_left_handed: # 前後の向きは入れ替えない
        areas.reverse()
    fit(_before, areas[0])
    fit(_back, areas[1])
    fit(_after, areas[2])
    var tall := 122.0 + minf(40.0, spare * 0.12)
    y -= GAP + tall
    for button: Tiles.Give in _gives.values():
        button.visible = _offered(button)
    var shown := _gives.values().filter(func(button: Tiles.Give) -> bool: return button.visible)
    tile(shown, Rect2(room.position.x, y, room.size.x, 0.0), 6 if shown.size() > 1 else 1, tall)
    var half := (size.x - 12.0) * 0.5
    fit(_body, Rect2(0.0, HEAD, half, y - GAP - HEAD))
    _arrow.position = Vector2(size.x * 0.5, HEAD + (y - GAP - HEAD) * 0.5)


## 全身と5部位を並べる。単品は、その部位だけ。
func _offered(button: Tiles.Give) -> bool:
    var machine := _find(open_id)
    return not machine.is_empty() and (machine["items"].size() > 1 or machine["items"].has(_gives.find_key(button)))


func stage() -> Rect2:
    if open_id.is_empty():
        return Rect2()
    return Rect2(size.x - _body.size.x, _body.position.y, _body.size.x, _body.size.y)


func band_height() -> float:
    return 62.0 if open_id.is_empty() else 92.0


# ---- 今の状態

func sync() -> void:
    if open_id.is_empty():
        for card in reel.shown_cards():
            _bind(card, card.get("item"))
            card.queue_redraw()
    else:
        _sync_machine()
    queue_redraw()


func _bind(card: Tiles.Tile, item: Dictionary) -> void:
    if card is Tiles.PartCard:
        card.action = open.bind(item["machine"])
        bind_part(card, item, TINTS[0])
        return
    card.item = item
    card.tint = tint_of(item["kin"])
    card.action = open.bind(item["id"])
    var got := _got(item)
    card.got.assign(["全身"] if got.size() == item["items"].size() else got.map(Parts.slot_label))
    card.shot = ResourceLoader.exists(CARD % item["id"])
    if card.shot:
        show_art(card, CARD % item["id"])
    else:
        show_icon(card, item["items"]["torso"]["id"])


## その機体のうち、今付けている部位。
func _got(machine: Dictionary) -> Array[String]:
    return Parts.BODY.filter(func(part: String) -> bool:
        return machine["items"].has(part) and sheet.is_worn(machine["items"][part]))


func _sync_machine() -> void:
    var machine := _find(open_id)
    var items: Dictionary = machine["items"]
    var picture := FULL % open_id
    _body.item = machine
    _body.tint = tint_of(machine["kin"])
    if ResourceLoader.exists(picture):
        show_art(_body, picture)
    else:
        show_icon(_body, items.values()[0]["id"], true)
    _body.queue_redraw()
    var got := _got(machine)
    for part: String in _gives:
        var button: Tiles.Give = _gives[part]
        if part == "all":
            button.chosen = got.size() == items.size()
            if ResourceLoader.exists(picture):
                show_art(button, picture)
            elif items.has("torso"):
                show_icon(button, items["torso"]["id"])
        else:
            button.chosen = got.has(part)
            button.muted = not items.has(part) or (part == "booster" and not sheet.blocker(part).is_empty())
            if items.has(part):
                show_icon(button, items[part]["id"])
            else:
                show_art(button, "")
        button.queue_redraw()


func _note() -> String:
    var gear: Dictionary = sheet.gear()
    if not Parts.HandRules.built_in_weapon(gear).is_empty():
        return "今の腕は、武器も盾も持てません"
    if not Parts.HandRules.shield_available(gear):
        return "今の腕は、盾を持てません"
    var shut: String = sheet.blocked_reason("booster")
    return "押すと付き、もう一度押すと元に戻ります" if shut.is_empty() else shut


# ---- 操作

func open(id: String) -> void:
    open_id = id
    _base = sheet.outfit()
    sheet.refresh()


## 今付けている部位の機体を開く。
func show_part(part: String) -> void:
    if _all.is_empty():
        enter()
    open_id = ""
    for machine in _all:
        if machine["items"].has(part) and sheet.is_worn(machine["items"][part]):
            open_id = machine["id"]
            _base = sheet.outfit()
            return


func _step(way: int) -> void:
    open(_all[posmod(_all.find(_find(open_id)) + way, _all.size())]["id"])


func step_back() -> bool:
    if open_id.is_empty():
        return false
    var id := open_id
    open_id = ""
    sheet.refresh()
    # 見ていた機体が見える所まで動かす。
    for spot in reel.spots:
        if spot["item"].get("machine", spot["item"]["id"]) == id:
            var area: Rect2 = spot["area"]
            if area.position.y < reel.scroll or area.end.y > reel.scroll + reel.size.y:
                reel.scroll_to(area.position.y - 48.0)
    return true


## 部位をもらう。もう付いていれば、この機体を開く前の部位に戻す。
func _give(part: String) -> void:
    var machine := _find(open_id)
    var items: Dictionary = machine["items"]
    var label := "全身" if part == "all" else Parts.slot_label(part)
    if part != "all" and not items.has(part):
        sheet.say("%sに%sはありません" % [machine["name"], label], true)
        return
    var parts: Array = items.keys() if part == "all" else [part]
    var got := _got(machine)
    if parts.all(func(slot: String) -> bool: return got.has(slot)):
        var back: Dictionary = {}
        for slot: String in parts:
            back[slot] = _base[slot]
        if not sheet.wear(back, "%sを元に戻しました" % label):
            sheet.say("この%sは、最初から付いています" % label)
        return
    if part == "booster" and not sheet.blocker(part).is_empty():
        sheet.say(sheet.blocked_reason(part), true)
        return
    var wanted: Dictionary = {}
    for slot: String in parts:
        wanted[slot] = items[slot]
    sheet.wear(wanted, "%sの%sを付けました" % [machine["name"], label])


## 絵の部位を直接押した時。指は太いので、部位の外なら近くの部位を選ぶ。
func _touch() -> void:
    var machine := _find(open_id)
    if machine["items"].size() == 1:
        _give(machine["items"].keys()[0])
        return
    var map: PackedStringArray = str(Maps.MAPS.get(open_id, "")).split("/")
    var area: Rect2 = _body.picture_area()
    var at: Vector2 = (sheet.touched() - _body.global_position - area.position) / area.size * FULL_SIZE / Maps.CELL
    var nearest := 3.2
    var found := ""
    for y in range(maxi(0, int(at.y) - 3), mini(map.size(), int(at.y) + 4)):
        for x in range(maxi(0, int(at.x) - 3), mini(map[y].length(), int(at.x) + 4)):
            var away := at.distance_to(Vector2(x + 0.5, y + 0.5))
            if away < nearest and LETTERS.has(map[y][x]) and machine["items"].has(LETTERS[map[y][x]]):
                nearest = away
                found = LETTERS[map[y][x]]
    if not found.is_empty():
        _give(found)


func _draw() -> void:
    draw_floor(reel.position.y + reel.size.y + 2.0 if open_id.is_empty() else _body.position.y + _body.size.y + 1.0)
    if open_id.is_empty():
        title("どの機体から選ぶ？", "", "押した機体から、部位をもらいます")
        return
    var machine := _find(open_id)
    var item: Dictionary = machine["items"].values()[0]
    title(machine["name"], Parts.kin_name(machine["kin"]) + ("" if item["uid"].is_empty() else "  " + item["uid"]), _note())
    var hole := stage()
    Pen.tag(self, "自分の機体へ", Vector2(hole.end.x - 8.0 - Pen.text_width(LaboSkin.equipment_font(), "自分の機体へ", 18) - 12.0,
        hole.position.y + 8.0), Color(Tiles.DESK, 0.85), Tiles.TEXT, 18)
