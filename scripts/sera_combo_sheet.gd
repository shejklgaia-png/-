extends "res://scripts/sera_customize_page.gd"
## 武器種ごとのコンボスロット。見ている候補と、実戦で使うセットは別に持つ。
## 現在の武器で使えるセットだけを表示する。ほかの武器種の設定は保持する。
const Info = preload("res://scripts/sera_combo_info.gd")
const HandRules = Info.HandRules
const CTA := 82.0

var group := "" # 空なら切替不可
var _candidate := ""
var _query := ""
var _filled: Array = []
var _apply_button: Tiles.Command
var _movie: Clip
var _path := ""
var _clock := 0.0
var _paused := false


## 選択色は見本を表示中のセット。使用中のセットは2行目に示す。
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
    reel_on(Callable(), Callable())
    _apply_button = command("", "", _confirm)
    _apply_button.primary = true


func worn_group() -> String:
    # 装備できず控えに回った武器ではなく、戦闘に使う実効値を参照する。
    return HandRules.weapon_class(str(sheet.gear().get("weapon_r", "")))


func can_search() -> bool:
    return HandRules.COMBO_SETS.get(group, []).size() > 1


func caption() -> String:
    return "コンボ"


func hint() -> String:
    if group.is_empty():
        return "コンボは装備によって決まります"
    if not can_search():
        return "コンボは1種類です。見本をタップして再生・一時停止"
    return ""


func enter() -> void:
    group = worn_group()
    _query = search
    _select(HandRules.combo_choice(group))


func leave() -> void:
    search = ""
    reel.clear()
    _movie = null
    _path = ""
    _art.clear()


func _select(choice: String) -> void:
    _candidate = choice
    _filled.clear()
    reel.speed = 0.0
    reel.scroll_to(0.0)
    _clock = 0.0
    _paused = false


func _open(choice: String) -> void:
    if group != worn_group() or choice not in HandRules.COMBO_SETS.get(group, []):
        return
    sheet._stop_typing()
    _select(choice)
    lay()


func step_back() -> bool:
    if not search.is_empty():
        sheet.clear_search()
        return true
    var saved := HandRules.combo_choice(group)
    if _candidate == saved:
        return false
    _open(saved)
    return true


func sync() -> void:
    lay()
    queue_redraw()


## 検索対象も現在の武器のセットだけ。見本と設定ボタンは絞り込んだ結果に合わせる。
func _choices() -> Array:
    var available: Array = HandRules.COMBO_SETS.get(group, [])
    var tokens := Parts.tokens_of(search)
    if available.is_empty() or tokens.is_empty():
        return available
    var label: String = Info.GROUPS[group]["title"]
    var kind := "大剣" if group == "GREAT" else label
    var matches: Array[String] = []
    for choice: String in available:
        var info: Dictionary = Info.SETS[Info.key_of(group, choice)]
        var fields := [label + str(info["name"]), kind, Parts.KIND_WORDS.get(kind, ""),
            sheet.worn_name("weapon_r"), sheet.blueprint("weapon_r"), info["steps"], info["note"]]
        if choice in ["GHEAVY", "KHEAVY"]:
            fields.append("ヘビー|ヘヴィ|ヘビィ")
        for move: Array in info["moves"]:
            fields.append("%s %s" % move)
        var words := Parts.normalize("|".join(fields))
        if tokens.all(func(word: String) -> bool: return words.contains(word)):
            matches.append(choice)
    return matches


func lay() -> void:
    var saved := HandRules.combo_choice(group)
    if _query != search:
        _query = search
        _select(saved)
    if _filled == [room, group, _candidate, search, saved]:
        return
    var choices := _choices()
    if _candidate not in choices:
        _select("" if choices.is_empty() else str(choices[0]))
    _filled = [room, group, _candidate, search, saved]
    _apply_button.visible = not _candidate.is_empty() and _candidate != saved
    var height := room.size.y
    if _apply_button.visible:
        height -= CTA + GAP
        fit(_apply_button, Rect2(SIDE, room.end.y - CTA, room.size.x, CTA))
    fit(reel, Rect2(SIDE, room.position.y, room.size.x + 9.0, maxf(1.0, height)))
    reel.clear()
    _movie = null
    _path = ""
    if group.is_empty():
        var locked: bool = not sheet.blocker("weapon_r").is_empty()
        var part := "arms" if locked else "weapon_r"
        var name_now: String = sheet.worn_name(part)
        if not name_now.is_empty():
            heading("装備中  " + name_now, 4.0)
        notice("この腕部ではコンボを変更できません" if locked else "この武装のコンボは固定です",
            "腕部を選ぶ" if locked else "武装を選ぶ", _change_gear.bind(part))
    elif choices.is_empty():
        notice("今の武器で検索条件に合うコンボはありません", "検索をクリア", sheet.clear_search)
    else:
        _details(choices, saved)


func _change_gear(part: String) -> void:
    var page := "machines" if part == "arms" else "weapons"
    sheet.pages[page].reset_browser(part)
    sheet.go(page)


func _details(choices: Array, saved: String) -> void:
    var label: String = Info.GROUPS[group]["title"]
    var current := Tiles.Command.new()
    current.icon = "sword"
    current.title = "装備中  %s" % sheet.worn_name("weapon_r")
    current.note = "使用中  %s  ／  武装を変更" % Info.name_of(group, saved)
    current.action = _change_gear.bind("weapon_r")
    reel.fix(current, Rect2(0, 4, room.size.x, 78))
    var y := 94.0
    if can_search():
        y = heading("%sのコンボ  %d件" % [label, choices.size()], y)
        var width := (room.size.x + GAP) / choices.size() - GAP
        for i in range(choices.size()):
            var choice: String = choices[i]
            var data: Dictionary = Info.SETS[Info.key_of(group, choice)]
            var button := Option.new()
            button.label = data["name"]
            button.caption = str(data["steps"]) + ("  使用中" if choice == saved else "")
            button.chosen = _candidate == choice
            button.action = _open.bind(choice)
            reel.fix(button, Rect2((width + GAP) * i, y, width, 78))
        y += 92.0
    else:
        y = heading("%s  ／  %s" % [label, Info.name_of(group, saved)], y)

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

    _apply_button.title = "%sに「%s」を設定" % [label, info["name"]]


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
    if group != worn_group() or _candidate not in _choices():
        return
    sheet._stop_typing()
    var before := HandRules.combo_choice(group)
    if _candidate == before:
        return
    if apply(group, _candidate):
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
    if last.has("group") or last.has("outfit"):
        # 武器の変更を戻すと検索欄の有無も変わる。画面上部を含めて更新する。
        enter()
        sheet.clear_search()


func _draw() -> void:
    draw_floor()
