extends "res://scripts/sera_customize_page.gd"
## 機体から選ぶ。頭から腿までのカードだけを並べ、機体を押すと、自分の機体のどこへ付けるかを選ぶ。
## 全身がそろわない「単品」と、倉庫の装備は最後に並ぶ。
## カードの絵は tools/machine_cards で本編の3Dモデルを撮ったもの。絵の無い機体は部位の絵で代える。
const CARD := "res://assets/machines/card/%s.webp"
const CARD_SHAPE := 482.0 / 340.0
const COLUMNS := 3
const TINT := Color("#b3c6d2")
const ASK := 48.0 # 部位のボタンの上の、機体の名前

var open_id := "" # 部位を選んでいる機体。空なら一覧
var _all: Array[Dictionary] = []
var _base: Dictionary = {} # 機体を開いた時の装備一式
var _gives: Dictionary = {} # 部位（all は全身）→ ボタン
var _filled := "" # 一覧を並べた時の条件


func build() -> void:
    reel_on(func(kind: String) -> Tiles.Tile:
        return Tiles.MachineCard.new() if kind == "machine" else Tiles.PartCard.new(), _bind)
    for part: String in ["all"] + Parts.BODY:
        var button := Tiles.Give.new()
        button.title = "全身" if part == "all" else Parts.slot_label(part)
        button.action = _give.bind(part)
        add_child(button)
        _gives[part] = button


func can_search() -> bool:
    return open_id.is_empty()


func listing() -> bool:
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


# ---- 配置

func lay() -> void:
    reel.visible = listing()
    for button: Tiles.Give in _gives.values():
        button.visible = not listing() and _offered(button)
    if listing():
        fit(reel, Rect2(SIDE, HEAD, room.size.x + 9.0, maxf(80.0, room.end.y - HEAD)))
        var key := "%s|%s" % [reel.size, search]
        if key != _filled:
            _filled = key
            _fill()
        return
    var shown := _gives.values().filter(func(button: Tiles.Give) -> bool: return button.visible)
    var rows := ceili(shown.size() / 3.0)
    var tall := 118.0 + clampf((room.end.y - 1087.0) * 0.15, 0.0, 44.0) # 縦に余る分は、ボタンにも回す
    tile(shown, Rect2(room.position.x, room.end.y - rows * (tall + 6.0) + 6.0, room.size.x, 0.0), mini(3, shown.size()), tall)


## 機体だけを続けて並べる。種類の違う「単品」と「倉庫」の前にだけ見出しを置く。
func _fill() -> void:
    reel.clear()
    var shown := _all if search.is_empty() else _matches()
    if shown.is_empty():
        notice("「%s」に合う機体はありません" % search, "武器の中から探す", sheet.search_in.bind("weapons"))
        return
    var gap := 8.0
    var width := (room.size.x - gap * (COLUMNS - 1)) / COLUMNS
    var tall := roundf(width * CARD_SHAPE)
    var y := 2.0
    var whole := shown.filter(func(machine: Dictionary) -> bool: return machine["whole"])
    for i in range(whole.size()):
        reel.add("machine", whole[i], Rect2((i % COLUMNS) * (width + gap),
            y + floori(float(i) / COLUMNS) * (tall + gap), width, tall))
    y += ceilf(float(whole.size()) / COLUMNS) * (tall + gap)
    for kin: int in [Parts.LOOSE, Parts.STORED]:
        var items: Array = []
        for machine in shown:
            if machine["kin"] == kin:
                var item: Dictionary = machine["items"].values()[0]
                item["machine"] = machine["id"]
                items.append(item)
        if not items.is_empty():
            y = rows_of_parts(items, heading(Parts.kin_name(kin), y + 10.0), COLUMNS)
    reel.finish(y + FOOT)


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


## その機体にある部位だけを出す。全身は、2つ以上の部位がある時だけ。
func _offered(button: Tiles.Give) -> bool:
    var items: Dictionary = _find(open_id).get("items", {})
    var part: String = _gives.find_key(button)
    return items.size() > 1 if part == "all" else items.has(part)


func stage() -> Rect2:
    if listing():
        return Rect2()
    var top := room.end.y
    for button: Tiles.Give in _gives.values():
        if button.visible:
            top = minf(top, button.position.y)
    return Rect2(0.0, 0.0, size.x, top - ASK)


# ---- 今の状態

func sync() -> void:
    if listing():
        for card in reel.shown_cards():
            _bind(card, card.get("item"))
            card.queue_redraw()
    else:
        _sync_machine()
    queue_redraw()


func _bind(card: Tiles.Tile, item: Dictionary) -> void:
    if card is Tiles.PartCard:
        card.action = open.bind(item["machine"])
        bind_part(card, item, TINT)
        return
    card.item = item
    card.tint = TINT
    card.action = open.bind(item["id"])
    card.chosen = not _got(item).is_empty()
    _show_whole(card, item)
    card.shot = ResourceLoader.exists(CARD % item["id"])


## 機体の姿。撮った絵がまだ無ければ、胴部の絵。
func _show_whole(node: Control, machine: Dictionary) -> void:
    if ResourceLoader.exists(CARD % machine["id"]):
        show_art(node, CARD % machine["id"])
    else:
        show_icon(node, machine["items"].get("torso", machine["items"].values()[0])["id"])


## その機体のうち、今付けている部位。
func _got(machine: Dictionary) -> Array[String]:
    return Parts.BODY.filter(func(part: String) -> bool:
        return machine["items"].has(part) and sheet.is_worn(machine["items"][part]))


func _sync_machine() -> void:
    var machine := _find(open_id)
    var items: Dictionary = machine["items"]
    var got := _got(machine)
    for part: String in _gives:
        var button: Tiles.Give = _gives[part]
        if part == "all":
            button.chosen = got.size() == items.size()
            _show_whole(button, machine)
        elif items.has(part):
            button.chosen = got.has(part)
            button.muted = part == "booster" and not sheet.blocker(part).is_empty()
            show_icon(button, items[part]["id"])
        button.queue_redraw()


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


func step_back() -> bool:
    if listing():
        return false
    var id := open_id
    open_id = ""
    sheet.refresh()
    # 見ていた機体が見える所まで動かす。
    for spot in reel.spots:
        if spot["item"].get("machine", spot["item"]["id"]) == id:
            var area: Rect2 = spot["area"]
            if area.position.y < reel.scroll or area.end.y > reel.scroll + reel.size.y - FOOT:
                reel.scroll_to(area.position.y - 48.0)
    return true


## 部位をもらう。もう付いていれば、この機体を開く前の部位に戻す。
func _give(part: String) -> void:
    var machine := _find(open_id)
    var items: Dictionary = machine["items"]
    var label := "全身" if part == "all" else Parts.slot_label(part)
    var parts: Array = items.keys() if part == "all" else [part]
    var got := _got(machine)
    if parts.all(func(slot: String) -> bool: return got.has(slot)):
        var back: Dictionary = {}
        for slot: String in parts:
            back[slot] = _base[slot]
        if not sheet.wear(back, "%sを元に戻しました" % label):
            sheet.say("この%sは、付いています" % label)
        return
    if part == "booster" and not sheet.blocker(part).is_empty():
        sheet.say(sheet.blocked_reason(part), true)
        return
    var wanted: Dictionary = {}
    for slot: String in parts:
        wanted[slot] = items[slot]
    sheet.wear(wanted, "%sの%sを付けました" % [machine["name"], label])


func _draw() -> void:
    draw_floor()
    if listing():
        title("機体を選ぶ")
        return
    var machine := _find(open_id)
    title(machine["name"], str(machine["items"].values()[0]["extra"]) if machine["items"].size() == 1 else "", stage().end.y + 3.0)
