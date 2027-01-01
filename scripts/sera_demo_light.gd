extends RefCounted
## 体験版の屋外戦。1戦の床と装甲だけが同じ光を参照する。白色工廠は専用のF案。
const Edition = preload("res://scripts/sera_edition.gd")
const GROUND := "res://shaders/sera_demo_ground.gdshader"
const SKY := "res://shaders/sera_demo_sky.gdshader"

## weather = 雲の流速、光の散り方、地表の光沢、雲の影の濃さ。
## 地域表の路面・白線・設備を残し、空と間接光を変える。
const PROFILES := {
    "res://kite_gate/kite_fine_battle.tscn": {
        "sky": Color("#afc4cb"), "top": Color("#304c69"), "cloud": Color("#d6dee0"),
        "sun": Color("#fff1d9"), "ambient": Color("#b7d4ed"), "weather": Vector4(0.004, 0.58, 0.68, 0.46)},
    "res://quadtwin_gate/quadtwin_battle.tscn": {
        "sky": Color("#bcaea1"), "top": Color("#414c60"), "cloud": Color("#918e95"),
        "sun": Color("#ffdab1"), "ambient": Color("#afbfdc"), "weather": Vector4(0.002, 0.76, 0.37, 0.88)},
    "res://downburst_gate/downburst_battle.tscn": {
        "sky": Color("#91aaaf"), "top": Color("#2c404e"), "cloud": Color("#627a83"),
        "sun": Color("#d0f2ff"), "ambient": Color("#9eb8c8"), "weather": Vector4(0.021, 0.39, 1.0, 0.97)},
    "res://renso_gate/renso_battle.tscn": {
        "sky": Color("#afa58c"), "top": Color("#43474c"), "cloud": Color("#777366"),
        "sun": Color("#ffe2ac"), "ambient": Color("#b1bdc5"), "weather": Vector4(0.005, 1.0, 0.14, 0.76)},
    "res://mega/mega_battle.tscn": {
        "sky": Color("#a89b90"), "top": Color("#384556"), "cloud": Color("#8b827d"),
        "sun": Color("#ffdfbd"), "ambient": Color("#b4c6dc"), "weather": Vector4(0.003, 0.87, 0.21, 0.61)},
}

var direction := Vector3.UP
var _sun: Vector3
var _fill: Vector3
var _ground: ShaderMaterial
var _armor: ShaderMaterial
var _first := Vector4.ZERO
var _second := Vector4.ZERO
var _last_a := Vector4.ZERO
var _last_b := Vector4.ZERO


## 本編では追加の計算をコンパイルしない。各機体の装甲シェーダーを読み込む時に一度だけ選ぶ。
static func surface(base: Shader) -> Shader:
    if not Edition.demo():
        return base
    var lit_shader := Shader.new()
    lit_shader.code = "#define SERA_DEMO_LIGHT\n" + base.code
    return lit_shader


func dress(ground: ShaderMaterial, scenery: ShaderMaterial, area: Dictionary) -> void:
    _ground = ground
    # 床の霞と同じ表示色で渡す。色は地域表に書き戻さない。
    var sun: Color = area.sun
    var fill: Color = area.ambient
    _sun = Vector3(sun.r, sun.g, sun.b)
    _fill = Vector3(fill.r, fill.g, fill.b)
    var grain := load("res://works_gate/works_grit.res") as Texture2D
    for material: ShaderMaterial in [ground, scenery]:
        _daylight(material)
        material.set_shader_parameter(&"weather", area.weather)
        material.set_shader_parameter(&"grain", grain)


func _daylight(material: ShaderMaterial) -> void:
    material.set_shader_parameter(&"day_axis", direction)
    material.set_shader_parameter(&"day_tint", _sun)
    material.set_shader_parameter(&"sky_fill", _fill)


func bind_armor(material: ShaderMaterial) -> void:
    _armor = material
    _daylight(material)


## 発光中の口のうち強い2か所だけ。wの正は砲火、負は噴射。制退器の火を重ねて数えない。
func source(at: Vector3, power: float) -> void:
    var strength := absf(power)
    if strength < 0.02 or strength <= absf(_second.w):
        return
    var point := Vector4(at.x, at.y, at.z, power)
    if _first.w != 0.0 and at.distance_squared_to(Vector3(_first.x, _first.y, _first.z)) < 0.16:
        if strength > absf(_first.w):
            _first = point
    elif strength > absf(_first.w):
        _second = _first
        _first = point
    else:
        _second = point


## 砲火の寿命と同じ時刻を使う。スロー演出中も砲火の絵と反射が離れない。
func muzzle(at: Vector3, width: float, elapsed: float) -> void:
    var left := 1.0 - elapsed
    source(at, minf(1.35, width * 2.4) * left * left)


func commit() -> void:
    if _first != _last_a:
        _ground.set_shader_parameter(&"source_a", _first)
        _armor.set_shader_parameter(&"source_a", _first)
        _last_a = _first
    if _second != _last_b:
        _ground.set_shader_parameter(&"source_b", _second)
        _armor.set_shader_parameter(&"source_b", _second)
        _last_b = _second
    _first = Vector4.ZERO
    _second = Vector4.ZERO
