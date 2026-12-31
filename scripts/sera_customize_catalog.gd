extends RefCounted
## パーツ、武装、一式を共通の候補に変換する。装備変更時にのみ作り直す。
const Parts = preload("res://scripts/sera_customize_parts.gd")
const Edition = preload("res://scripts/sera_edition.gd")
const BOOK := "user://sera_customize_pins.cfg"
const MARKS := ["すべて", "お気に入り", "倉庫", "装備中", "装備可能"]
const SORTS := ["標準順", "名前順", "追加性能順"]
const PARTS := {"": "全部", "set": "一式", "head": "頭部", "torso": "胴部", "arms": "腕部", "legs": "脚部", "booster": "背部"}
const WEAPONS := {"": "すべて", "weapon_r": "右手", "one": "片手", "two": "両手", "weapon_l": "左手・盾"}
var armed := false
var slot := ""
var kind := ""
var mark := 0
var order := 0
var kinds: Array[String] = []
var pool: Array[Dictionary] = []
var singles: Array[Dictionary] = []
var _book := ConfigFile.new()
var _section := ""
var _cursor := 0


func reset(part := "") -> void:
    slot = "" if armed and Edition.demo() else part
    kind = ""
    order = 0
    mark = 0


func load_items(sheet: Control) -> void:
    _section = ("validation_" if SeraSave.validation_mode else "profile_") + str(SeraSave.active_slot)
    _book.clear()
    _book.load(BOOK)
    _cursor = 0
    pool.clear()
    singles.clear()
    kinds.clear()
    var gear: Dictionary = sheet.gear()
    var owned: Array = [] if Edition.demo() else SeraSave.get_visible_owned_prototypes()
    var blocked: Array[String] = sheet.closed_slots()
    var slots: Array = Parts.HAND_LABELS.keys() if armed else Parts.BODY
    # 体験版では右手の選択だけで盾も連動する。塗装では左右の部位を残す。
    if armed and Edition.demo():
        slots = ["weapon_r"]
    for part: String in slots:
        var items := Parts.items_for(part, gear, owned)
        for item in items:
            if Edition.demo() and item["id"] == "WR04":
                item["name"] = "メカニカルシリーズ"
            item["usable"] = item["usable"] and not blocked.has(part)
            item["worn"] = sheet.is_worn(item)
            if not kinds.has(_class_of(item)):
                kinds.append(_class_of(item))
            singles.append(item)
    if not armed:
        for machine in Parts.machines(gear):
            if not machine["whole"]:
                continue
            var all: Dictionary = machine["items"]
            var entry := {"id": machine["id"], "slot": "set", "name": machine["name"],
                "kind": Parts.kin_name(machine["kin"]), "uid": "", "items": all,
                "worn": all.values().all(sheet.is_worn), "usable": true, "junk": false, "bonus": 0}
            _register(entry)
    for item in singles:
        _register(item)
    if not kinds.has(kind):
        kind = ""


## 入力前に少しずつ検索用の読みを準備。大きい倉庫でもフレームごとの処理時間に上限を設ける。
func warm_search() -> void:
    if _cursor >= singles.size():
        return
    var until := Time.get_ticks_usec() + 1500
    while _cursor < singles.size() and Time.get_ticks_usec() < until:
        var end := mini(_cursor + 4, singles.size())
        Parts.prepare(singles.slice(_cursor, end), 4)
        _cursor = end


func _class_of(item: Dictionary) -> String:
    return item["kind"] if armed else Parts.kin_name(Parts.kin_of(item["set"]))


func _register(item: Dictionary) -> void:
    item["index"] = pool.size()
    item["family"] = str(item["kind"]) if item["slot"] == "set" else _class_of(item)
    item["key"] = "%s_%s" % [item["slot"], item["id"]]
    if item["uid"].is_empty():
        item["favorite"] = _book.get_value(_section, item["key"], false)
    pool.append(item)


## 個体の印は倉庫と共通。一式・標準品だけ端末のプロファイル別設定に記録する。
func toggle(item: Dictionary) -> bool:
    var on := not bool(item["favorite"])
    if item["uid"].is_empty():
        _book.set_value(_section, item["key"], on)
        if _book.save(BOOK) != OK:
            _book.set_value(_section, item["key"], not on)
            return false
    elif not SeraSave.set_prototype_mark(item["uid"], "favorite", on):
        return false
    item["favorite"] = on
    item.erase("search")
    if on:
        item["junk"] = false
    return true


func _in_slot(item: Dictionary) -> bool:
    match slot:
        "": return true
        "one": return item["slot"] == "weapon_r" and not item["two_handed"]
        "two": return item["slot"] == "weapon_r" and item["two_handed"]
    return slot == item["slot"]


func _accept(item: Dictionary) -> bool:
    if not _in_slot(item) or (not kind.is_empty() and item["family"] != kind):
        return false
    match mark:
        1: return item["favorite"]
        2: return not item["uid"].is_empty()
        3: return item["worn"]
        4: return item["usable"]
    return true


func _rank(a: Dictionary, b: Dictionary) -> bool:
    if order == 1 and a["name"] != b["name"]:
        return str(a["name"]).naturalnocasecmp_to(b["name"]) < 0
    if order == 2 and a["bonus"] != b["bonus"]:
        return a["bonus"] > b["bonus"]
    if a["favorite"] != b["favorite"]:
        return a["favorite"]
    if a["junk"] != b["junk"]:
        return b["junk"]
    return a["index"] < b["index"]


func results(query: String) -> Array[Dictionary]:
    var named: Array[Dictionary] = []
    var notes: Array[Dictionary] = []
    if Parts.tokens_of(query).is_empty():
        named = pool.filter(_accept)
    else:
        var tokens := Parts.tokens_of(query)
        # 型番の入力は読みの下準備を待たず、個体番号まで直接照合する。
        if tokens.size() == 1 and tokens[0].length() >= 3 and tokens[0][0] >= "a" and tokens[0][0] <= "z" and (
                tokens[0].right(1).is_valid_int()) and slot != "set":
            var exact := singles.filter(func(item: Dictionary) -> bool:
                return Parts.normalize(str(item["uid"] if item["uid"] else item["id"])).begins_with(tokens[0]) and _accept(item))
            if not exact.is_empty():
                exact.sort_custom(_rank)
                return exact
        var found := Parts.find(singles, query)
        _cursor = singles.size()
        for key: String in ["named", "described"]:
            var dest: Array[Dictionary] = named if key == "named" else notes
            var matched: Dictionary = {}
            for hit: Dictionary in found[key]:
                if hit["uid"].is_empty() and not armed:
                    matched[hit["set"]] = true
                if _accept(hit):
                    dest.append(hit)
            # 部位を指定した検索では単品を優先。一式タブでは構成品からも探せる。
            if not armed and slot in ["", "set"]:
                for entry in pool:
                    if entry["slot"] != "set":
                        break
                    if not matched.has(entry["id"]) or not _accept(entry) or named.has(entry):
                        continue
                    if slot == "set" or tokens.all(func(word: String) -> bool:
                            return Parts.normalize(entry["name"] + entry["family"]).contains(word)):
                        dest.append(entry)
    named.sort_custom(_rank)
    notes.sort_custom(_rank)
    named.append_array(notes)
    return named
