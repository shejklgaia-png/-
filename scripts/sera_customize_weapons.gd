extends "res://scripts/sera_customize_page.gd"
## 武器と盾。武器は種類の棚に分けて並べ、下のボタンで棚へ飛ぶ。倉庫の装備は最後に並ぶ。
const Info = preload("res://scripts/sera_combo_info.gd")
const COLUMNS := 4
const RAIL := 52.0
const HANDS := 68.0
const TINT := Color("#b3c6d2")

var hand := "weapon_r":
    set(value):
        if hand != value:
            hand = value
            _filled = ""
var _hands: Dictionary = {}
var _filled := "" # 一覧を並べた時の条件
var _seek := false # 今の武器の棚から見せる


func build() -> void:
    reel_on(func(_kind: String) -> Tiles.Tile: return Tiles.PartCard.new(), _bind)
    for id: String in ["weapon_r", "weapon_l"]:
        var tab := Tiles.Command.new()
        tab.title = "右手の武器" if id == "weapon_r" else "左手の盾"
        tab.action = _take.bind(id)
        add_child(tab)
        _hands[id] = tab


func can_search() -> bool:
    return true


func enter() -> void:
    _filled = ""
    _seek = true


func lay() -> void:
    var foot := room.end.y
    var typing := not search.is_empty()
    for tab: Tiles.Tile in _hands.values():
        tab.visible = not typing
    if not typing:
        foot -= HANDS
        # 右手は右、左手は左。左手用の設定でも、手の左右は入れ替えない。
        tile([_hands["weapon_l"], _hands["weapon_r"]], Rect2(room.position.x, foot, room.size.x, 0.0), 2, HANDS)
    var racks := _racks()
    var railed := not typing and racks.size() > 1
    var columns := maxi(5, ceili(racks.size() / 2.0))
    if railed:
        foot -= GAP + RAIL * 2.0 + 4.0
    fit(reel, Rect2(SIDE, HEAD, room.size.x + 9.0, maxf(80.0, foot - GAP - HEAD)))
    var key := "%s|%s|%s|%s" % [reel.size, search, hand, sheet.blocked_reason(hand)]
    if key != _filled:
        _filled = key
        _fill(racks, railed)
    for tab in rail:
        tab.visible = railed
    if railed:
        tile(rail, Rect2(room.position.x, foot, room.size.x, 0.0), columns, RAIL, 4.0)


func _items() -> Array[Dictionary]:
    return Parts.items_for(hand, sheet.gear(), SeraSave.get_visible_owned_prototypes(hand))


## 棚。カタログの RACKS の順。載っていない種類は、その名前の棚を足す。
func _racks() -> Array[Dictionary]:
    if not sheet.blocked_reason(hand).is_empty():
        return []
    var items := _items()
    var mine := items.filter(func(item: Dictionary) -> bool: return item["uid"].is_empty())
    var racks: Array[Dictionary] = []
    var known: Array = []
    if hand == "weapon_r":
        for rack in Parts.PrototypeCatalog.RACKS:
            known.append_array(rack["classes"])
            racks.append({"title": rack["name"], "items": mine.filter(func(item: Dictionary) -> bool:
                return rack["classes"].has(item["kind"]))})
    for item: Dictionary in mine:
        if not known.has(item["kind"]):
            known.append(item["kind"])
            var rack := {"title": "腕の長刃" if item["kind"] == "腕部内蔵" else item["kind"],
                "items": mine.filter(func(other: Dictionary) -> bool: return other["kind"] == item["kind"])}
            if item["kind"] == "腕部内蔵":
                racks.push_front(rack)
            else:
                racks.append(rack)
    racks.append({"title": Parts.kin_name(Parts.STORED), "items": Parts.ranked(items.filter(
        func(item: Dictionary) -> bool: return not item["uid"].is_empty()))})
    return racks.filter(func(rack: Dictionary) -> bool: return not rack["items"].is_empty())


func _fill(racks: Array[Dictionary], railed: bool) -> void:
    reel.clear()
    var reason: String = sheet.blocked_reason(hand)
    if not reason.is_empty():
        reel.scroll_to(0.0)
        var owner_part: String = sheet.blocker(hand)["owner"]
        notice(reason, "%sを選び直す" % Parts.slot_label(owner_part), _choose_again.bind(owner_part))
        return
    var y := 2.0
    if not search.is_empty():
        var found := Parts.find(_items(), search)
        var hits: Array = found["named"] + found["described"]
        if hits.is_empty():
            notice("「%s」に合う%sはありません" % [search, "武器" if hand == "weapon_r" else "盾"],
                "機体の中から探す", sheet.search_in.bind("machines"))
            return
        reel.finish(rows_of_parts(hits, y, COLUMNS))
        return
    var entries: Array[Dictionary] = []
    var worn_at := 0.0
    for rack in racks:
        entries.append({"title": rack["title"], "y": y})
        if rack["items"].any(sheet.is_worn):
            worn_at = y
        y = rows_of_parts(rack["items"], heading(rack["title"], y), COLUMNS) + 10.0
    if railed:
        fill_rail(entries)
    reel.finish(y)
    if _seek:
        _seek = false
        reel.scroll_to(worn_at)


func _bind(card: Tiles.Tile, item: Dictionary) -> void:
    card.action = _wear.bind(item)
    bind_part(card, item, TINT)


func sync() -> void:
    for id: String in _hands:
        _hands[id].chosen = id == hand
    lay()
    for card in reel.shown_cards():
        _bind(card, card.get("item"))
        card.queue_redraw()
    queue_redraw()


func _take(id: String) -> void:
    if hand == id:
        return
    hand = id
    _seek = true
    sheet.refresh()


func _choose_again(part: String) -> void:
    if part == "weapon_r":
        _take(part)
        return
    sheet.pages["machines"].show_part(part)
    sheet.go("machines")


func _wear(item: Dictionary) -> void:
    if sheet.is_worn(item):
        sheet.say("「%s」は装備中です" % item["name"])
        return
    if not item["usable"]:
        sheet.say("今の腕では「%s」を持てません" % item["name"], true)
        return
    sheet.wear({hand: item}, "%sを「%s」にしました" % [Parts.slot_label(hand), item["name"]])


func _draw() -> void:
    draw_floor(reel.position.y + reel.size.y + 2.0)
    var note := "今は使えません"
    if sheet.blocked_reason(hand).is_empty():
        note = sheet.worn_name(hand)
        if hand == "weapon_r":
            var held := str(sheet.gear().get("weapon_r", ""))
            var group: String = Parts.HandRules.weapon_class(held)
            note += "  /  コンボ：" + ("腕の専用" if Parts.HandRules.ARM_COMBOS.has(held) else (
                "ノーマルだけ" if group.is_empty() else Info.name_of(group, Parts.HandRules.combo_choice(group))))
    title("右手の武器" if hand == "weapon_r" else "左手の盾", "", note)
