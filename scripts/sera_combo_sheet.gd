extends "res://scripts/sera_customize_page.gd"
## 武器種ごとのコンボスロット。見ている候補と、実戦で使うセットは別に持つ。
## 装備していない武器種も先に設定できる。武器そのものは持ち替えない。
const Info = preload("res://scripts/sera_combo_info.gd")
const HandRules = Info.HandRules
const CTA := 82.0

var group := "" # 空なら全武器の一覧
var _candidate := ""
var _query := ""
var _return_scroll := 0.0
var _filled: Array = []
var _weapon_names: Dictionary = {}
var _apply_button: Tiles.Command
var _movie: Clip
var _path := ""
var _clock := 0.0
var _paused := false


## 武器種とセット。選択色は閲覧中、2行目の表示は設定済みの値。
class Option extends Tiles.Tile:
    var label := ""
    var caption := ""

    func _draw() -> void:
        draw_plate()
        Pen.put(self, LaboSkin.control_font(), label, 20, ink(), Rect2(0, 6, size.x, 32))
        Pen.put(self, LaboSkin.ui_font(), caption, 18, ink(Tiles.SOFT), Rect2(0, 38, size.x, 29))


## コマ送りで描き直すのは見本だけ。タップで再生を止めて姿勢を確認できる。
class Clip extends Tiles.Tile:
    var art: Texture2D
    var grid := Vector2i.ONE # コマ数、1行のコマ数
    var frame := 0
    var paused := false
    var loading := true

    func _draw() -> void:
        var box := Rect2(Vector2.ZERO, size)
        draw_rect(box, Tiles.DESK)
        var area := Rect2(0, 0, size.x, size.x)
        if art != null:
            var cell := art.get_width() / float(grid.y)
            var xy := Vector2(frame % grid.y, floori(float(frame) / grid.y))
            draw_texture_rect_region(art, area, Rect2(xy * cell, Vector2.ONE * cell))
            draw_rect(Rect2(0, area.end.y - 4, size.x * (frame + 1) / grid.x, 4), Tiles.ACCENT)
        else:
            Pen.glyph(self, "combo", area.get_center(), 68.0, Tiles.LINE)
        var caption := "再生" if paused else "一時停止"
        if art == null:
            caption = "読込中" if loading else "見本なし"
        Pen.put(self, LaboSkin.control_font(), caption, 18, Tiles.ACCENT,
            Rect2(0, area.end.y, size.x, size.y - area.end.y))
        draw_held()


## 長い技名や複数行の操作説明も、キーの右で幅に合わせて折り返す。
class Instructions extends Control:
    const LINE := 31.0
    var rows: Array[Dictionary] = []

    func prepare(moves: Array, width: float) -> float:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        var key_width := 104.0
        for move: Array in moves:
            key_width = maxf(key_width, Pen.text_width(LaboSkin.control_font(), move[0], 19) + 28.0)
        var y := 0.0
        for move: Array in moves:
            var lines := Pen.lines_of(LaboSkin.ui_font(), move[1], 20, width - key_width - 42.0)
            var high := lines.size() * LINE + 20.0
            rows.append({"key": move[0], "lines": lines, "area": Rect2(0, y, key_width, high)})
            y += high + 6.0
        return y

    func _draw() -> void:
        for row in rows:
            var area: Rect2 = row["area"]
            draw_rect(area, Tiles.DESK)
            Pen.put(self, LaboSkin.control_font(), row["key"], 19, Tiles.ACCENT, area)
            var y := area.position.y + 10.0
            for line: String in row["lines"]:
                Pen.put(self, LaboSkin.ui_font(), line, 20, Tiles.TEXT,
                    Rect2(area.end.x + 16, y, size.x - area.end.x - 16, LINE), HORIZONTAL_ALIGNMENT_LEFT)
                y += LINE


func build() -> void:
    reel_on(Callable(), Callable()) # すべて少数の固定行
    _apply_button = command("", "", _confirm)
    for id: String in Parts.PrototypeCatalog.selectable_order(false):
        var data: Dictionary = Parts.PrototypeCatalog.PROTOTYPES[id]
        if data["slot"] != "weapon_r":
            continue
        var kind := HandRules.weapon_class(data["rig_set"])
        if not kind.is_empty():
            _weapon_names[kind] = str(_weapon_names.get(kind, "")) + "|" + id + "|" + str(data["name"])


func can_search() -> bool:
    return true


func worn_group() -> String:
    return HandRules.weapon_class(str(sheet.gear().get("weapon_r", "")))


func enter() -> void:
    _filled.clear()
    _query = search
    _return_scroll = 0.0
    _select(worn_group() if search.is_empty() else "")


func leave() -> void:
    reel.clear()
    _movie = null
    _path = ""
    _art.clear()


func _select(id: String, choice := "") -> void:
    if group.is_empty() and not id.is_empty():
        _return_scroll = reel.scroll
    group = id
    _candidate = HandRules.combo_choice(id) if choice.is_empty() else choice
    _filled.clear()
    reel.speed = 0.0
    reel.scroll_to(0.0)
    _clock = 0.0
    _paused = false


func _open(id: String, choice := "") -> void:
    sheet._stop_typing()
    _select(id, choice)
    lay()
    if group.is_empty():
        reel.scroll_to(_return_scroll)


func step_back() -> bool:
    if not group.is_empty() and not search.is_empty():
        _open("")
    elif not search.is_empty():
        return false
    elif _candidate != HandRules.combo_choice(group):
        _open(group)
    elif group != worn_group():
        _open(worn_group())
    else:
        return false
    return true


func sync() -> void:
    lay()
    queue_redraw()


func lay() -> void:
    if search != _query:
        _query = search
        _select(worn_group() if search.is_empty() else "")
        _return_scroll = 0.0
    var equipped := worn_group()
    var key := [room, group, _candidate, search, equipped, sheet.worn_name("weapon_r"), HandRules.combo_slots.duplicate()]
    if key == _filled:
        return
    _filled = key
    _apply_button.visible = not group.is_empty()
    var height := room.size.y
    if _apply_button.visible:
        height -= CTA + GAP
        fit(_apply_button, Rect2(SIDE, room.end.y - CTA, room.size.x, CTA))
    fit(reel, Rect2(SIDE, room.position.y, room.size.x + 9.0, maxf(1.0, height)))
    reel.clear()
    _movie = null
    _path = ""
    var y := 4.0
    if search.is_empty():
        y = _group_buttons(y, equipped)
    elif not group.is_empty():
        var back := Tiles.Command.new()
        back.icon = "back"
        back.title = "検索結果に戻る"
        back.action = _open.bind("")
        reel.fix(back, Rect2(0, y, room.size.x, 76))
        y += 86.0
    if group.is_empty():
        _list(y, equipped)
    else:
        _details(y, equipped)


func _group_buttons(y: float, equipped: String) -> float:
    var current := Tiles.Command.new()
    current.icon = "sword"
    if equipped.is_empty():
        current.title = "今の武器はコンボ固定です"
        current.note = "ほかの武器種を設定できます　／　武装を選ぶ"
        current.action = sheet.go.bind("weapons")
    else:
        current.title = "装備中　%s" % sheet.worn_name("weapon_r")
        current.note = "%s　／　%s" % [Info.GROUPS[equipped]["title"], Info.name_of(equipped, HandRules.combo_choice(equipped))]
        current.action = _open.bind(equipped)
    reel.fix(current, Rect2(0, y, room.size.x, 78))
    y += 90.0
    var ids := [""] + Info.GROUPS.keys()
    var width := (room.size.x - GAP * 3) / 4.0
    for i in range(ids.size()):
        var id: String = ids[i]
        var button := Option.new()
        button.label = "すべて" if id.is_empty() else str(Info.GROUPS[id]["title"])
        button.caption = "全武器種" if id.is_empty() else Info.name_of(id, HandRules.combo_choice(id))
        button.chosen = group == id
        button.action = _open.bind(id)
        reel.fix(button, Rect2((width + GAP) * (i % 4), y + 82 * floori(i / 4.0), width, 74))
    return y + 82.0 * ceilf(ids.size() / 4.0) + 12.0


## 同じフロウでも長剣と両手剣の設定先が違う。武器種とセットを組にして検索する。
func _list(y: float, equipped: String) -> void:
    var tokens := Parts.tokens_of(search)
    var groups := Info.GROUPS.keys()
    if not equipped.is_empty():
        groups.erase(equipped)
        groups.push_front(equipped)
    var results: Array[Tiles.Command] = []
    for id: String in groups:
        var label: String = Info.GROUPS[id]["title"]
        var kind := "大剣" if id == "GREAT" else label
        for choice: String in HandRules.COMBO_SETS[id]:
            var info: Dictionary = Info.SETS[Info.key_of(id, choice)]
            var fields := [label + str(info["name"]), kind, Parts.KIND_WORDS.get(kind, ""),
                _weapon_names.get(id, ""), info["steps"], info["note"]]
            if choice in ["GHEAVY", "KHEAVY"]:
                fields.append("ヘビー|ヘヴィ|ヘビィ")
            var sample := str(info["note"]).get_slice("。", 0).get_slice("\n", 0)
            for move: Array in info["moves"]:
                var action_text := "%s　%s" % move
                var normalized := Parts.normalize(action_text)
                if tokens.any(func(word: String) -> bool: return normalized.contains(word)):
                    sample = action_text
                fields.append(action_text)
            var words := Parts.normalize("|".join(fields))
            if not tokens.all(func(word: String) -> bool: return words.contains(word)):
                continue
            var result := Tiles.Command.new()
            result.icon = "combo"
            result.title = "%s　／　%s　%s" % [label, info["name"], info["steps"]]
            if choice == HandRules.combo_choice(id):
                result.title += "　使用中" if id == equipped else "　設定済"
            result.note = sample if sample.length() <= 30 else sample.left(29) + "…"
            result.action = _open.bind(id, choice)
            results.append(result)
    if results.is_empty():
        notice("一致するコンボがありません", "検索をクリア", sheet.clear_search)
        return
    y = heading("%s　%d件" % ["コンボ一覧" if search.is_empty() else "検索結果", results.size()], y)
    for result in results:
        reel.fix(result, Rect2(0, y, room.size.x, 84))
        y += 92.0
    reel.finish(y)


func _details(y: float, equipped: String) -> void:
    var label: String = Info.GROUPS[group]["title"]
    var saved := HandRules.combo_choice(group)
    var choices: Array = HandRules.COMBO_SETS[group]
    var width := (room.size.x + GAP) / choices.size() - GAP
    y = heading("%sのコンボ　%s" % [label, "装備中" if group == equipped else "この武器種を装備すると有効"], y)
    for i in range(choices.size()):
        var choice: String = choices[i]
        var data: Dictionary = Info.SETS[Info.key_of(group, choice)]
        var button := Option.new()
        button.label = data["name"]
        button.caption = str(data["steps"]) + ("　設定済" if choice == saved else "")
        button.chosen = _candidate == choice
        button.action = _open.bind(group, choice)
        reel.fix(button, Rect2((width + GAP) * i, y, width, 78))
    y += 92.0

    var key := Info.key_of(group, _candidate)
    var info: Dictionary = Info.SETS[key]
    var side := clampf(reel.size.y * 0.29, 220.0, 324.0)
    var note := Tiles.Note.new()
    note.say(info["note"])
    var note_w := room.size.x - side - 22.0
    var lines := Pen.lines_of(LaboSkin.ui_font(), info["note"], Tiles.Note.PX, note_w - 20.0)
    var high := maxf(side + 42.0, lines.size() * 30.0)
    _movie = Clip.new()
    _movie.action = _toggle_play
    _movie.paused = _paused
    reel.fix(_movie, Rect2(0, y, side, side + 42.0))
    if Info.FRAMES.has(key):
        _path = Info.PREVIEW % key
        _movie.grid = Vector2i(Info.FRAMES[key][0], Info.FRAMES[key][1])
        _movie.frame = int(_clock * Info.PREVIEW_FPS) % _movie.grid.x
        show_art(_movie, _path)
    reel.fix(note, Rect2(side + 22.0, y, note_w, high))
    y += high + 14.0
    if not info["moves"].is_empty():
        var moves := Instructions.new()
        var move_height := moves.prepare(info["moves"], room.size.x)
        reel.fix(moves, Rect2(0, y, room.size.x, move_height))
        y += move_height
    reel.finish(y + GAP)

    _apply_button.primary = saved != _candidate
    _apply_button.title = "%sに「%s」を設定" % [label, info["name"]] if saved != _candidate else (
        "%s　／　%s　設定済み" % [label, info["name"]])


func _toggle_play() -> void:
    if _movie != null and _movie.art != null:
        _paused = not _paused
        _movie.paused = _paused
        _movie.queue_redraw()


func tick(delta: float) -> void:
    # 読み終わった頃に別の候補へ移っていても、表示していない見本は抱えない。
    if _art.size() > (1 if _art.has(_path) else 0):
        for path: String in _art.keys():
            if path != _path:
                _art.erase(path)
    if _movie == null:
        return
    if _movie.art == null:
        if _movie.loading and not _loading.has(_path):
            _movie.loading = false
            _movie.queue_redraw()
        return
    if _paused or not reel.get_global_rect().intersects(_movie.get_global_rect()):
        return
    _clock += delta
    var frame := int(_clock * Info.PREVIEW_FPS) % _movie.grid.x
    if _movie.frame != frame:
        _movie.frame = frame
        _movie.queue_redraw()


func _confirm() -> void:
    var before := HandRules.combo_choice(group)
    if _candidate == before:
        sheet.say("このコンボを設定しています")
    elif apply(group, _candidate):
        sheet.done("%sに「%s」を設定しました" % [Info.GROUPS[group]["title"], Info.name_of(group, _candidate)],
            {"group": group, "set": before})
    else:
        sheet.say("今は変更できません。もう一度試してください", true)


func apply(id: String, chosen: String) -> bool:
    if not SeraSave.set_combo_slot(id, chosen):
        return false
    if id == worn_group():
        sheet.show_exhibit()
    return true


func undone(last: Dictionary) -> void:
    if last.has("group"):
        _select(last["group"], last["set"])
    elif last.has("outfit") and search.is_empty():
        _select(worn_group())


func _draw() -> void:
    draw_floor()
