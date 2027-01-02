extends Control
## This surface lives on the PC window, independent of the 3D resolution.
## The original actors still own locks, cue timing, resource limits, blink
## clocks and the smoothed fractions for both normal and Works battles.
const LaboFont = preload("res://scripts/sera_labo_round_skin.gd")
const WIDTH := 2276.0
const SPAN := 610.0
const MARGIN := 46.0
const WHITE := Color("#f4faff")
const MUTED := Color("#bfcfdb")
const CYAN := Color("#5aefee")
const AMBER := Color("#ffc055")
const BOSS := Color("#ff975e")
const PART := Color("#a0d8ff")
const DANGER := Color("#ff625a")
const TRACK := Color("#384957")
const PARTS := {
    "BODY":"本体", "HEAD":"頭部", "CORE":"コア", "LOWER":"下半身",
    "FRONT LEFT SHIN":"左前脚・すね", "FRONT RIGHT SHIN":"右前脚・すね",
    "REAR LEFT SHIN":"左後脚・すね", "REAR RIGHT SHIN":"右後脚・すね",
    "FRONT L":"左前脚", "FRONT R":"右前脚", "REAR L":"左後脚", "REAR R":"右後脚",
    "WING L":"左翼", "WING R":"右翼", "TRACK L":"左履帯", "TRACK R":"右履帯",
    "FAN L":"左ファン", "FAN R":"右ファン", "SPADE L":"左の鋤", "SPADE R":"右の鋤",
    "FORELEG L":"左前脚", "FORELEG R":"右前脚", "GATLING L":"左ガトリング", "GATLING R":"右ガトリング"
}
var _names := {}
var _enemy := ""
var _world: Node
var _meter: Control
var _caption: Label
var _parts: Label
var _cue: Label
var _stats: Array = []
var _last: Array = []
var _face: Font
var _scale := 1.0

func _ready() -> void:
    mouse_filter = MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    _face = LaboFont.title_font()
    hide()

func remember_names(entries: Array) -> void:
    # Reuse the gate's Japanese title. No separate PC boss list or preload of
    # a second world; several encounters replace their caption with move names.
    for entry: Dictionary in entries:
        _names[entry.scene] = str(entry.name).get_slice("/", 0).strip_edges()

func _style_hit(label: Label, px: int) -> void:
    if not is_instance_valid(label):
        return
    label.add_theme_font_override("font", _face)
    label.add_theme_font_size_override("font_size", px)
    label.add_theme_color_override("font_outline_color", Color("#07131e"))
    label.add_theme_constant_override("outline_size", 6)

func bind(actor: Node) -> void:
    hide()
    _world = actor
    _meter = null
    _stats = []
    _last = []
    if not is_instance_valid(actor):
        return
    _meter = actor.get("clean_training_hud") as Control
    if not is_instance_valid(_meter):
        return
    # Keep the original node processing, including the denial clock. A hidden
    # CanvasItem skips its mobile draw. Reticle and projectile layers stay live.
    _meter.hide()
    var leave := actor.get("nexus_button") as Control
    if is_instance_valid(leave):
        leave.hide() # also removes its raw click target; exit via pause
    _caption = actor.get("boss_name_label") as Label
    if _caption == null:
        _caption = actor.get("_caption") as Label
    if _caption == null and actor.has_node("BikemanStatus"):
        _caption = actor.get_node("BikemanStatus").get_child(0) as Label
    _enemy = _names.get(get_tree().current_scene.scene_file_path, "")
    _style_hit(actor.damage_label, 38)
    for popup: Dictionary in actor.damage_popup_history:
        _style_hit(popup.label, 38)
    _style_hit(actor.incoming_damage_label, 34)
    _parts = actor.get("_integrity") as Label
    _cue = actor.get("bittaran_attack_cue") as Label
    for label: Label in [_caption, _parts, _cue]:
        if is_instance_valid(label):
            label.self_modulate.a = 0.0

func _label(n: Label) -> String:
    return n.text if is_instance_valid(n) and n.is_visible_in_tree() else ""

func sync(large: bool) -> void:
    if not is_instance_valid(_meter) or not is_instance_valid(_world):
        hide()
        return
    if _world.get("_finished") or _world.get("_validation_result") != null:
        # Some battles reuse the ordinary caption for their result instead
        # of opening a separate result surface. Hand it back unconditionally.
        for label: Label in [_caption, _parts, _cue]:
            if is_instance_valid(label):
                label.self_modulate.a = 1.0
        hide()
        return
    visible = not _world.get("_mission_entry_pending") and not _world.get("_returning_to_nexus")
    if not visible:
        return
    var state := [_label(_caption), _label(_parts), _label(_cue), large, _meter.sh_back]
    if _stats == _meter._drawn and _last == state:
        return
    _stats = _meter._drawn
    _last = state
    _scale = 1.22 if large else 1.0
    if is_instance_valid(_world.incoming_damage_label):
        _world.incoming_damage_label.position = Vector2(MARGIN + 16,
            44 + (196.0 if _meter.sh >= 0.0 else 150.0) * _scale)
    queue_redraw()

func _width(s: String, px: int) -> float:
    return _face.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

# Text is aligned on its baseline. Clip only after shrinking and adding an
# ellipsis so long equipment/part names never cross into the live numbers.
func _ink(x: float, y: float, s: String, px: int, tone: Color, room: float = -1) -> void:
    if room > 0.0 and _width(s, px) > room:
        px = maxi(24, floori(px * room / _width(s, px)))
        if _width(s, px) > room:
            while s.length() > 1 and _width(s + "…", px) > room:
                s = s.left(-1)
            s += "…"
    draw_string(_face, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, room, px, tone)

func _amount(y: float, actual: float, cap: float, main: bool, tone: Color) -> float:
    var big := 38 if main else 31
    var small := 28 if main else 26
    var number := str(ceili(actual))
    var maximum := "/ " + str(roundi(cap))
    var split := SPAN - 20.0 - _width(maximum, small)
    var start := split - 13.0 - _width(number, big)
    _ink(split, y, maximum, small, MUTED)
    _ink(start, y, number, big, tone)
    return start - 16.0

func _back(tall: float, tint: Color, enemy: bool) -> void:
    var edge := SPAN if enemy else 0.0
    var dir := -1.0 if enemy else 1.0
    var near := edge + dir * (SPAN - 20.0)
    var far := edge + dir * SPAN
    draw_colored_polygon(PackedVector2Array([Vector2(edge,0),Vector2(far,0),
        Vector2(far,tall - 20),Vector2(near,tall),Vector2(edge,tall)]), Color(0.015,0.047,0.079,0.83))
    draw_rect(Rect2(minf(edge, edge + dir * 5),0,5,51), tint)
    draw_rect(Rect2(minf(edge,far),0,SPAN,2), Color(tint,0.34))

func _strip(x: float, y: float, w: float, h: float, tint: Color) -> void:
    if w < 0.6:
        return
    var slope := minf(0.42 * h, w * 0.35)
    draw_primitive(PackedVector2Array([Vector2(x+slope,y), Vector2(x+w,y),
        Vector2(x+w-slope,y+h), Vector2(x,y+h)]), PackedColorArray([tint]), PackedVector2Array())

func _bar(y: float, h: float, amount: float, tint: Color, marker: float = -1.0) -> void:
    const W := SPAN - 42.0
    var fill := W * clampf(amount, 0.0, 1.0)
    _strip(21, y, W, h, TRACK)
    _strip(21, y, fill, h, tint)
    if h >= 15.0:
        for i in range(1, 10):
            var x := 21 + W * i * 0.1
            var cut := h if i == 5 else h * 0.42
            draw_line(Vector2(x, y+h), Vector2(x+cut*0.42, y+h-cut), Color(0.01,0.04,0.08,0.65), 2.5)
    if marker >= 0.0:
        draw_rect(Rect2(19 + W * clampf(marker, 0, 1), y - 4, 4, h + 8), WHITE)

func _self_plate() -> void:
    var m = _meter
    _back(196.0 if m.sh >= 0.0 else 150.0, CYAN, false)
    var pulse := 0.5 + 0.5 * sin(TAU * 1.25 * m.tick)
    var low: bool = m.hp <= 0.25 * m.hp_max
    var health := DANGER.lerp(Color("#ffb895"), pulse * 0.6) if low else CYAN
    _ink(22, 43, "HP", 36, health)
    _amount(43, m.hp, m.hp_max, true, health if low else WHITE)
    _bar(55, 17, m.shown_hp, health)
    var flash: bool = m.denied_clock >= 0 and fmod(m.denied_clock, m.DENIED_PERIOD) < m.DENIED_LIT
    var energy := AMBER
    var note := ""
    if m.en_locked:
        energy = Color("#9eaab6")
        note = "回復待ち"
    elif m.en <= 0.25 * m.en_max:
        energy = AMBER.lerp(DANGER, pulse)
    if m.denied_clock >= 0:
        note = "EN不足"
    if flash or m.en <= 0:
        energy = DANGER
    _ink(22, 112, "EN", 31, energy)
    _ink(86, 112, note, 27, WHITE)
    _amount(112, m.en, m.en_max, false, WHITE)
    _bar(123, 11, 1.0 if flash else m.shown_en, energy,
        _world.EN_RECOVERY_UNLOCK_RATIO if m.en_locked else -1.0)
    if m.sh >= 0.0:
        var shield := Color("#94a4b7") if m.sh_dead else Color("#d9e8ff")
        if not m.sh_dead and m.sh < m.SH_DANGER:
            shield = shield.lerp(DANGER, pulse)
        _ink(22, 167, "盾　回復待ち" if m.sh_dead else "盾", 28, shield)
        var value := "%d%%" % ceili(m.sh * 100.0)
        _ink(SPAN-21-_width(value,28), 167, value, 28, WHITE)
        _bar(177, 8, m.shown_sh, shield, m.sh_back if m.sh_dead else -1.0)

func _target_icon(x: float, y: float) -> void:
    var centre := Vector2(x,y)
    for i in 4:
        var angle := (i + 0.5) * PI / 2.0
        draw_arc(centre, 13, angle - 0.55, angle + 0.55, 8, PART, 3.5, true)
    draw_circle(centre, 3.5, WHITE, true, -1, true)

func _detail(s: String) -> String:
    # Reuse the boss's own status, including the × for a broken component.
    var words := s.split(" ", false)
    if words.size() <= 2: # Single LOWER / CORE is already the selected part.
        return "" if s.begins_with("LOWER") or s == "CORE" else s
    var names := {"TRACK":"履帯", "WING":"翼", "FORELEG":"前脚", "SPADE":"鋤", "FAN":"ファン", "L":"左", "R":"右"}
    for i in words.size():
        words[i] = names.get(words[i],words[i])
    return " ".join(words)

func _enemy_plate() -> void:
    var m = _meter
    var title: String = _last[0].strip_edges()
    var cue: String = _last[2]
    var suffix := title.get_slice("/", 1).strip_edges()
    if not _enemy.is_empty():
        if cue.is_empty() and not is_instance_valid(_cue):
            if not suffix.is_empty() and suffix != _enemy:
                cue = suffix
            elif _world.has_node("QuadMissionStatus") and title != _enemy:
                cue = title
        title = _enemy + ("  HARD" if title.ends_with("HARD") else "")
    elif not suffix.is_empty():
        title = suffix
    if title.is_empty():
        title = "ターゲット"
    var part: String = PARTS.get(m.part_name, m.part_name)
    var separate: bool = m.part_name != "BODY" or m.part_max != m.boss_max or m.part_hp != m.boss_hp
    var detail := _detail(_last[1])
    var bottom := 150.0 if separate else 91.0
    _back(bottom + (42.0 if not detail.is_empty() else 0.0), BOSS, true)
    var end := _amount(43, m.boss_hp, m.boss_max, true, WHITE)
    _ink(21, 43, title, 34, WHITE, end - 21)
    _bar(55, 17, m.shown_boss, BOSS)
    if separate:
        _target_icon(36,102)
        end = _amount(112, m.part_hp, m.part_max, false, WHITE)
        _ink(65, 112, part, 30, PART, end - 65)
        _bar(123, 11, m.shown_part, PART)
    if not detail.is_empty():
        _ink(21, bottom + 23, detail, 26, MUTED, SPAN-42)
        bottom += 42
    if not cue.is_empty():
        # Only the actual attack cue is displayed; no predicted damage window.
        # The public font subset has no clockwise-arrow glyph. Keep the phase
        # in Japanese instead of showing a missing character before the text.
        cue = cue.replace("↻ ", "").replace("◆ ", "")
        var warning := DANGER if cue.contains("！") else AMBER
        var w := minf(SPAN, _width(cue, 31) + 52)
        draw_rect(Rect2(SPAN - w, bottom + 10, w, 57), Color(0.04,0.055,0.075,0.90))
        draw_rect(Rect2(SPAN - 6, bottom + 10, 6, 57), warning)
        _ink(SPAN - w + 20, bottom + 49, cue, 31, warning, w - 41)

func _draw() -> void:
    if not is_instance_valid(_meter) or _last.is_empty():
        return
    draw_set_transform(Vector2(MARGIN, 35), 0, Vector2.ONE * _scale)
    _self_plate()
    draw_set_transform(Vector2(WIDTH-MARGIN-SPAN*_scale, 35), 0, Vector2.ONE * _scale)
    _enemy_plate()
    draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
