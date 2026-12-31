extends "res://scripts/sera_clean_training_hud.gd"
## 体力とENの帯。値、色、明滅は sera_clean_training_hud.gd のまま、少ない命令で描く。
## 変わらない線と下地は1枚にまとめ(works_hud_sheet.gd)、伸び縮みする帯は4点の面にする。4点の面は、Godotが1回にまとめて描く。
const Sheet := preload("res://works_gate/works_hud_sheet.gd")
const BAR_LEFT := 113.0
const BAR_TALL := 7.0

var _still := Sheet.new(self, 0, true)
var _texts: Array[Array] = []      # 同じ字体をまとめて描くために、後へ回す


func _draw() -> void:
    if size.x <= 0.0:
        return
    var zoom := Transform2D.IDENTITY.scaled(Vector2.ONE * (size.x / DESIGN_WIDTH))
    _still.place(zoom)
    if _still.changed(true):
        _draw_still()
    draw_set_transform_matrix(zoom)
    _row("H P", PLAYER_HP_BASELINE, hp, hp_max, shown_hp)
    _row("E N", PLAYER_EN_BASELINE, en, en_max, shown_en)
    if sh >= 0.0:
        _shield()
    _target("BOSS", boss_hp, boss_max, shown_boss, BOSS_ROW_TOP, 12.0, 670.0, BOSS_TINT)
    _target("LOCK / " + part_name, part_hp, part_max, shown_part, PART_ROW_TOP, 7.0, 360.0, PART_TINT)
    _texts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
    for t in _texts:
        _draw_text(t[1], t[2], t[3], t[4], t[5])
    _texts.clear()
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_still() -> void:
    for baseline: float in [PLAYER_HP_BASELINE, PLAYER_EN_BASELINE]:
        _still.stroke(PackedVector2Array([Vector2(25.0, baseline - 10.0), Vector2(45.0, baseline + 10.0),
            Vector2(PLAYER_RULE_RIGHT - 8.0, baseline + 10.0), Vector2(PLAYER_RULE_RIGHT, baseline + 2.0)]), RULE_TINT, 1.2)
        _still.fill(_slanted_quad(BAR_LEFT, baseline - 2.0, PLAYER_BAR_RIGHT, BAR_TALL), TRACK_TINT)
    _still.fill(_slanted_quad(25.0, BOSS_ROW_TOP + 8.0, 695.0, 12.0), TRACK_TINT)
    _still.fill(_slanted_quad(25.0, PART_ROW_TOP + 8.0, 385.0, 7.0), TRACK_TINT)
    _still.done()


func _write(value: String, at: Vector2, points: int, tint := TEXT_TINT, from_right := false) -> void:
    _texts.append(["%s%d" % [_font_for_text(value).get_instance_id(), points], value, at, points, tint, from_right])


func _slab(points: PackedVector2Array, tint: Color) -> void:
    draw_primitive(points, PackedColorArray([tint]), PackedVector2Array())


## 決まりは _draw_instrument_row と同じ
func _row(title: String, baseline: float, actual: float, maximum: float, shown: float) -> void:
    var is_en := title == "E N"
    var top := baseline - 2.0
    var ratio := clampf(actual / maxf(1.0, maximum), 0.0, 1.0)
    var denied := is_en and denied_clock >= 0.0
    var amount := "%d / %d" % [ceili(actual), roundi(maximum)]
    _write(title, Vector2(56.0, baseline), 17)
    _write("/", Vector2(100.0, baseline), 18)
    if denied and fmod(denied_clock, DENIED_PERIOD) < DENIED_LIT:
        _slab(_slanted_quad(BAR_LEFT - 4.0, top - 4.0, PLAYER_BAR_RIGHT + 4.0, BAR_TALL + 8.0), Color(DENIED_TINT, 0.35))
        _slab(_slanted_quad(BAR_LEFT, top, PLAYER_BAR_RIGHT, BAR_TALL), DENIED_TINT)
        _write(amount, Vector2(PLAYER_VALUE_RIGHT, baseline), 15, TEXT_TINT, true)
        return
    var tint := EN_TINT if is_en else HP_TINT
    var slow := 0.5 + 0.5 * sin(TAU * 1.25 * tick)
    var strength := 1.0
    var digits := TEXT_TINT
    if is_en and ratio <= 0.0:
        tint = EMPTY_TINT
        strength = 0.0 if denied else 0.20 + 0.80 * (0.5 + 0.5 * sin(TAU * 7.0 * tick))
        if not denied:
            digits = Color(EMPTY_TINT, strength)
            draw_line(Vector2(BAR_LEFT, top + 9.0), Vector2(BAR_LEFT + 38.0, top + 9.0), digits, 1.6, true)
    elif is_en and en_locked:
        tint = Color("#6e6960")
    elif is_en and ratio <= 0.25:
        strength = 0.33 + 0.67 * slow
    elif not is_en and ratio > 0.0 and ratio <= 0.25:
        strength = 0.40 + 0.60 * slow
    var right := lerpf(BAR_LEFT, PLAYER_BAR_RIGHT, clampf(shown, 0.0, 1.0))
    if right > BAR_LEFT + 1.0:
        _slab(_slanted_quad(BAR_LEFT, top - 2.0, right, BAR_TALL + 4.0), Color(tint, 0.16 * strength))
        _slab(_slanted_quad(BAR_LEFT, top, right, BAR_TALL), Color(tint, strength))
    _write(amount, Vector2(PLAYER_VALUE_RIGHT, baseline), 15, digits, true)


## 盾の残り。ENの帯のすぐ下の細い帯。割れて構えられない間は灰色で、また構えられる所に印が立つ
func _shield() -> void:
    var top := 87.0
    var tall := 6.0
    _slab(_slanted_quad(BAR_LEFT, top, PLAYER_BAR_RIGHT, tall), TRACK_TINT)
    var strength := 1.0
    if not sh_dead and sh < SH_DANGER:
        strength = 0.35 + 0.65 * (0.5 + 0.5 * sin(TAU * 3.2 * tick))
    var right := lerpf(BAR_LEFT, PLAYER_BAR_RIGHT, clampf(shown_sh, 0.0, 1.0))
    if right > BAR_LEFT + 1.0:
        _slab(_slanted_quad(BAR_LEFT, top, right, tall), Color("#7b8088") if sh_dead else Color(SH_TINT, strength))
    if sh_dead:
        var x := lerpf(BAR_LEFT, PLAYER_BAR_RIGHT, sh_back)
        _slab(_slanted_quad(x - 3.0, top - 3.0, x + 3.0, tall + 6.0), SH_TINT)
    _write("S H", Vector2(56.0, 95.0), 14, Color("#7b8088") if sh_dead else TEXT_TINT)


## 決まりは _draw_target_row と同じ
func _target(title: String, actual: float, maximum: float, shown: float, top: float, tall: float, wide: float, tint: Color) -> void:
    _write(title, Vector2(25.0, top), 13)
    _write("%d / %d" % [ceili(actual), roundi(maximum)], Vector2(694.0, top), 13, TEXT_TINT, true)
    if shown > 0.0001:
        _slab(_slanted_quad(25.0, top + 8.0, lerpf(25.0, 25.0 + wide, clampf(shown, 0.0, 1.0)), tall), tint)
