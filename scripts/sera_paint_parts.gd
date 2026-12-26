extends RefCounted
## 塗装のシート（sera_equipment_paint_ui.gd）で使う、カラーパレットの色と部品の見た目。
const Tiles = preload("res://scripts/sera_customize_tiles.gd")
const Pen = Tiles.Pen
const LaboSkin = preload("res://scripts/sera_labo_round_skin.gd")

## 1行8色。上から、無彩色・淡い色・はっきりした色・くすんだ色・暗い色・金属の色。
## 2〜5行目は、縦の列が同じ色あい（赤・橙・黄・緑・水色・青・紫・ピンク）。
const PALETTE: Array[Array] = [
    [["白", "f4f6f8"], ["生成り", "e9e0cc"], ["明るい灰", "b9c0c6"], ["灰", "868e95"],
        ["濃い灰", "565d64"], ["青みの灰", "3d4a57"], ["墨", "2a2e33"], ["黒", "101216"]],
    [["淡い赤", "f2a7a0"], ["淡い橙", "f7c49a"], ["淡い黄", "f5e6a0"], ["淡い緑", "b5dfae"],
        ["淡い水色", "a9e3e6"], ["淡い青", "a9c8f2"], ["淡い紫", "cdb8ee"], ["淡いピンク", "f6bdd6"]],
    [["赤", "e0262b"], ["橙", "f2761a"], ["黄", "f6c915"], ["緑", "2fb24a"],
        ["水色", "19bfd0"], ["青", "1f63e0"], ["紫", "8240d8"], ["ピンク", "ee3f8e"]],
    [["くすんだ赤", "a8323a"], ["くすんだ橙", "b8622a"], ["くすんだ黄", "c09a2c"], ["くすんだ緑", "4a7f4b"],
        ["くすんだ水色", "3a8a93"], ["くすんだ青", "3a5c9c"], ["くすんだ紫", "694b9c"], ["くすんだピンク", "a9487a"]],
    [["暗い赤", "5e1a20"], ["暗い橙", "633217"], ["暗い黄", "66501a"], ["暗い緑", "21452b"],
        ["暗い水色", "174a52"], ["暗い青", "1a2c5c"], ["暗い紫", "35235c"], ["暗いピンク", "5c2142"]],
    [["銀", "c9ced3"], ["鋼", "8d969e"], ["黒鉄", "3c4147"], ["チタン", "9a938a"],
        ["金", "e0b03c"], ["真鍮", "b8923f"], ["銅", "c0703f"], ["青銅", "7d6236"]],
]
## x=粗さ、y=金属感。マイナスは素材のまま。
const FINISHES: Array[Dictionary] = [
    {"name": "標準", "value": Vector2(-1.0, -1.0)},
    {"name": "マット", "value": Vector2(0.95, 0.0)},
    {"name": "光沢", "value": Vector2(0.12, 0.15)},
    {"name": "メタル", "value": Vector2(0.3, 0.9)},
]

static var _names: Dictionary = {}


static func names_by_color() -> Dictionary:
    if _names.is_empty():
        for row in PALETTE:
            for entry: Array in row:
                _names[entry[1]] = entry[0]
    return _names


## 文字だけのボタン。
class Word extends Tiles.Tile:
    const PX := 19
    var title := ""

    func natural_width() -> float:
        return Pen.text_width(LaboSkin.control_font(), title, PX) + 14.0

    func _draw() -> void:
        draw_plate()
        Pen.put(self, LaboSkin.control_font(), title, PX,
            Color(Tiles.TEXT, Tiles.MUTED_ALPHA) if muted else (Color.WHITE if chosen else Tiles.TEXT),
            Rect2(Vector2.ZERO, size))


## 区分のボタン。今の色を大きく見せ、部位ごとに色が違えば並べて見せる。塗った区分には印を付ける。
class ZoneTab extends Tiles.Tile:
    var title := ""
    var colors: Array[Color] = []
    var painted := false

    func _draw() -> void:
        draw_plate()
        var plate := Rect2(9.0, 9.0, size.x - 18.0, size.y - 45.0)
        if colors.is_empty():
            draw_rect(plate, Color(Tiles.LINE, 0.5), false, 1.0)
            Pen.put(self, LaboSkin.control_font(), "なし", 16, Color(Tiles.SOFT, 0.6), plate)
        else:
            var width := plate.size.x / colors.size()
            for i in range(colors.size()):
                draw_rect(Rect2(plate.position + Vector2(i * width, 0.0), Vector2(width, plate.size.y)), colors[i])
            draw_rect(plate, Color(1, 1, 1, 0.9) if chosen else Tiles.LINE, false, 3.0 if chosen else 1.0)
        if painted:
            var corner := plate.position + Vector2(plate.size.x, 0.0)
            draw_colored_polygon(PackedVector2Array([corner + Vector2(-22.0, 0.0), corner,
                corner + Vector2(0.0, 22.0)]), Color("#0e1c26"))
            draw_colored_polygon(PackedVector2Array([corner + Vector2(-17.0, 2.0), corner + Vector2(-2.0, 2.0),
                corner + Vector2(-2.0, 17.0)]), Tiles.ACCENT)
        Pen.put(self, LaboSkin.control_font(), title, 17,
            Color.WHITE if chosen else (Color(Tiles.SOFT, 0.6) if muted else Tiles.TEXT),
            Rect2(0.0, size.y - 31.0, size.x, 26.0))


## パレットの1色。
class Swatch extends Tiles.Tile:
    var title := ""
    var color := Color.WHITE
    var metal := false

    func _draw() -> void:
        var area := Rect2(Vector2.ZERO, size)
        draw_rect(area, color)
        if metal: # 金属の色は、光の帯で見分ける
            for i in range(3):
                var x := size.x * (0.30 + 0.07 * i)
                var lean := size.y * 0.5
                draw_colored_polygon(PackedVector2Array([Vector2(x + lean * 0.5, 0.0),
                    Vector2(x + lean * 0.5 + size.x * 0.22 - i * 6.0, 0.0),
                    Vector2(x - lean * 0.5 + size.x * 0.22 - i * 6.0, size.y),
                    Vector2(x - lean * 0.5, size.y)]), Color(1, 1, 1, 0.13))
        draw_rect(area, Color(Tiles.LINE, 0.8), false, 1.0)
        if chosen:
            var ink := Color("#0e1c26") if color.get_luminance() > 0.45 else Color.WHITE
            draw_rect(area.grow(-2.0), Color.WHITE, false, 4.0)
            draw_rect(area.grow(-5.0), Color("#0e1c26"), false, 2.0)
            var center := size * 0.5
            draw_polyline(PackedVector2Array([center + Vector2(-11, 0), center + Vector2(-3, 8),
                center + Vector2(12, -9)]), ink, 4.5, true)
        if held:
            draw_rect(area, Color(1, 1, 1, 0.28))


## 作っている色の見本。
class Sample extends Control:
    var color := Color.WHITE

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    func _draw() -> void:
        var area := Rect2(Vector2.ZERO, size)
        draw_rect(area, color)
        draw_rect(area, Tiles.LINE, false, 1.0)
        Pen.put(self, LaboSkin.stats_font(), "#" + color.to_html(false).to_upper(), 19,
            Color("#0e1c26") if color.get_luminance() > 0.45 else Color.WHITE, area)


## 横のつまみ。value がマイナスの間は「標準」。
class Dial extends Control:
    var title := ""
    var value := -1.0
    var tint := Tiles.ACCENT

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE

    func takes(spot: Vector2) -> bool:
        return Rect2(Vector2.ZERO, size).has_point(spot)

    func pick(spot: Vector2) -> float:
        return clampf((spot.x - 14.0) / maxf(1.0, size.x - 28.0), 0.0, 1.0)

    func _draw() -> void:
        Pen.put(self, LaboSkin.control_font(), title, 18, Tiles.TEXT,
            Rect2(2.0, 2.0, size.x, 26.0), HORIZONTAL_ALIGNMENT_LEFT)
        Pen.put(self, LaboSkin.stats_font(), "標準" if value < 0.0 else "%d%%" % roundi(value * 100.0), 18,
            Tiles.SOFT, Rect2(0.0, 2.0, size.x - 2.0, 26.0), HORIZONTAL_ALIGNMENT_RIGHT)
        var track := Rect2(14.0, size.y - 25.0, size.x - 28.0, 12.0)
        draw_polygon(PackedVector2Array([track.position, track.position + Vector2(track.size.x, 0.0),
            track.end, track.position + Vector2(0.0, track.size.y)]),
            PackedColorArray([Color("#05090c"), tint, tint, Color("#05090c")]))
        draw_rect(track, Tiles.LINE, false, 1.0)
        var center := Vector2(track.position.x + track.size.x * maxf(value, 0.0), track.get_center().y)
        if value < 0.0:
            draw_arc(center, 11.0, 0.0, TAU, 24, Tiles.SOFT, 2.0, true)
            return
        draw_circle(center, 13.0, Color("#0e1c26"))
        draw_circle(center, 11.0, Color.WHITE)


## カラーサークル。向きが色あい、中心からの遠さが鮮やかさ。
class Wheel extends Control:
    const CODE := "shader_type canvas_item;
uniform float value = 1.0;
void fragment() {
    vec2 at = UV * 2.0 - 1.0;
    float far = length(at);
    float hue = fract(atan(at.y, at.x) / TAU + 1.0);
    vec3 pure = clamp(abs(fract(hue + vec3(0.0, 2.0, 1.0) / 3.0) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
    COLOR = vec4(mix(vec3(1.0), pure, min(far, 1.0)) * value, 1.0 - smoothstep(1.0 - fwidth(far) * 1.5, 1.0, far));
}"
    var hue := 0.0
    var saturation := 0.0
    var value := 1.0
    var _disc: ColorRect
    var _knob: Control

    func _init() -> void:
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        var shader := Shader.new()
        shader.code = CODE
        _disc = ColorRect.new()
        _disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _disc.material = ShaderMaterial.new()
        _disc.material.shader = shader
        add_child(_disc)
        _knob = Control.new()
        _knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _knob.draw.connect(func() -> void:
            _knob.draw_circle(Vector2.ZERO, 17.0, Color("#0e1c26"))
            _knob.draw_circle(Vector2.ZERO, 14.5, Color.WHITE)
            _knob.draw_circle(Vector2.ZERO, 11.0, Color.from_hsv(hue, saturation, value)))
        add_child(_knob)

    func _radius() -> float:
        return size.x * 0.5 - 4.0

    func takes(spot: Vector2) -> bool:
        return spot.distance_to(size * 0.5) < size.x * 0.5 + 6.0

    ## 円の外まで指が出ても、縁の色を選び続ける。
    func pick(spot: Vector2) -> Vector2:
        var away := spot - size * 0.5
        return Vector2(minf(fposmod(away.angle() / TAU, 1.0), 0.99999), clampf(away.length() / _radius(), 0.0, 1.0))

    func refresh() -> void:
        _disc.position = Vector2.ONE * 4.0
        _disc.size = size - Vector2.ONE * 8.0
        # 真っ黒にすると色あいを選べないので、円は暗くなり過ぎない所で止める。
        _disc.material.set_shader_parameter("value", maxf(value, 0.55))
        _knob.position = size * 0.5 + Vector2.from_angle(hue * TAU) * saturation * _radius()
        _knob.queue_redraw()
