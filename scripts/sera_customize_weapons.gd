extends "res://scripts/sera_customize_page.gd"
## 武器と盾。まず種類を選び、次に、その種類の武器だけを並べる（2026-12-26 ユーザー指示）。
## 盾と、倉庫の装備も、種類の1つとして並ぶ。
const COLUMNS := 3
const TINT := Color("#b3c6d2")
## 棚の名前を、種類の名前と変える物
const RACK_NAMES := {"腕部内蔵": "腕の長刃", "シールド": "盾"}

var rack := "" # 開いている種類。空なら種類の一覧
var _filled := "" # 一覧を並べた時の条件


func build() -> void:
    reel_on(func(_kind: String) -> Tiles.Tile: return Tiles.PartCard.new(), _bind)


func can_search() -> bool:
    return true


func listing() -> bool:
    return true


func enter() -> void:
    _filled = ""


func leave() -> void:
    rack = ""


## 右手は種類の一覧から、左手は盾の一覧から。
func show_hand(hand: String) -> void:
    rack = "" if hand == "weapon_r" else RACK_NAMES["シールド"]


func lay() -> void:
    fit(reel, Rect2(SIDE, HEAD, room.size.x + 9.0, maxf(80.0, room.end.y - HEAD)))
    var key := "%s|%s|%s|%s" % [reel.size, search, rack, Parts.HAND_LABELS.keys().map(sheet.blocked_reason)]
    if key != _filled:
        _filled = key
        _fill()


func _items(hand: String) -> Array[Dictionary]:
    return Parts.items_for(hand, sheet.gear(), SeraSave.get_visible_owned_prototypes(hand))


## 種類ごとの棚 {"title", "hand", "items"}。カタログの RACKS の順。載っていない種類は、その名前の棚を足す。
func _racks() -> Array[Dictionary]:
    var racks: Array[Dictionary] = []
    var stored: Array = []
    for hand: String in Parts.HAND_LABELS:
        var items := _items(hand)
        stored.append_array(items.filter(func(item: Dictionary) -> bool: return not item["uid"].is_empty()))
        items = items.filter(func(item: Dictionary) -> bool: return item["uid"].is_empty())
        var known: Array = []
        for entry in Parts.PrototypeCatalog.RACKS if hand == "weapon_r" else []:
            known.append_array(entry["classes"])
            racks.append({"title": entry["name"], "hand": hand, "items": items.filter(
                func(item: Dictionary) -> bool: return entry["classes"].has(item["kind"]))})
        for item: Dictionary in items:
            if not known.has(item["kind"]):
                known.append(item["kind"])
                racks.append({"title": RACK_NAMES.get(item["kind"], item["kind"]), "hand": hand, "items": items.filter(
                    func(other: Dictionary) -> bool: return other["kind"] == item["kind"])})
    racks.append({"title": Parts.kin_name(Parts.STORED), "hand": "", "items": Parts.ranked(stored)})
    return racks.filter(func(entry: Dictionary) -> bool: return not entry["items"].is_empty())


func _fill() -> void:
    reel.clear()
    if not search.is_empty():
        var found := Parts.find(_items("weapon_r") + _items("weapon_l"), search)
        var hits: Array = found["named"] + found["described"]
        if hits.is_empty():
            notice("「%s」に合う武器はありません" % search, "機体の中から探す", sheet.search_in.bind("machines"))
        else:
            reel.finish(rows_of_parts(hits, 2.0, COLUMNS) + FOOT)
        return
    var racks := _racks()
    for entry in racks:
        if entry["title"] == rack:
            var reason: String = sheet.blocked_reason(entry["hand"]) if not entry["hand"].is_empty() else ""
            if reason.is_empty():
                reel.finish(rows_of_parts(entry["items"], 2.0, COLUMNS, entry["hand"].is_empty()) + FOOT)
                return
            var owner_part: String = sheet.blocker(entry["hand"])["owner"]
            notice(reason, "%sを選び直す" % Parts.slot_label(owner_part), _choose_again.bind(owner_part))
            return
    rack = ""
    var tiles: Array = racks.map(func(entry: Dictionary) -> Dictionary:
        return {"name": entry["title"], "uid": "", "id": entry["items"][0]["id"], "rack": entry})
    reel.finish(rows_of_parts(tiles, 2.0, COLUMNS, false) + FOOT)


func _bind(card: Tiles.Tile, item: Dictionary) -> void:
    if not item.has("rack"):
        card.action = _wear.bind(item)
        bind_part(card, item, TINT)
        return
    var entry: Dictionary = item["rack"]
    card.item = item
    card.lines = item["lines"]
    card.tint = TINT
    card.show_mark("")
    card.action = _open.bind(entry["title"])
    var worn: Array = entry["items"].filter(sheet.is_worn)
    card.chosen = not worn.is_empty()
    card.muted = not entry["hand"].is_empty() and not sheet.blocker(entry["hand"]).is_empty()
    show_icon(card, (worn if card.chosen else entry["items"])[0]["id"])


func sync() -> void:
    lay()
    for card in reel.shown_cards():
        _bind(card, card.get("item"))
        card.queue_redraw()
    queue_redraw()


func _open(title_of_rack: String) -> void:
    rack = title_of_rack
    reel.scroll_to(0.0)
    sheet.refresh()


func step_back() -> bool:
    if rack.is_empty():
        return false
    _open("")
    return true


func _choose_again(part: String) -> void:
    if part == "weapon_r":
        _open("")
        return
    sheet.pages["machines"].show_part(part)
    sheet.go("machines")


func _wear(item: Dictionary) -> void:
    var hand: String = item["slot"]
    var reason: String = sheet.blocked_reason(hand)
    if not reason.is_empty():
        sheet.say(reason, true)
    elif sheet.is_worn(item):
        sheet.say("「%s」は装備中です" % item["name"])
    elif not item["usable"]:
        sheet.say("今の腕では「%s」を持てません" % item["name"], true)
    else:
        sheet.wear({hand: item}, "「%s」を装備しました" % item["name"])


func _draw() -> void:
    draw_floor()
    title("武器の種類を選ぶ" if rack.is_empty() and search.is_empty() else (rack if search.is_empty() else "武器"))
