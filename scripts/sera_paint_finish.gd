extends RefCounted
## 塗装の質感。保存の値に finish（下の名前）を1つ足す。roughness と metallic も一緒に書くので、
## この欄を知らない前の版で読んでも、色と近い質感で出る。finish の無い塗装は、これまでの見え方のまま。
## シェーダーは、質感を選んだ材質だけ、元の共通シェーダーに計算を足した物へ替える。
const INCLUDE := "res://shaders/sera_paint_finish.gdshaderinc"
const IDS: Array[String] = ["matte", "gloss", "metal", "steel", "flip"] # 番号は並び+1
const LIGHTS := 6 # アクセント（目、灯り、噴射口）には当てない
const MARK := "_finish.gdshader"
## 共通シェーダーへ足す所。[目印, 目印の代わりに入れる文]
const HOOKS: Array[Array] = [
    ["void fragment() {", "#include \"" + INCLUDE + "\"\n\nvoid fragment() {"],
    ["    bool zoned = false;", "    bool zoned = false;\n    int style = finish_style;"],
    ["        zoned = zone_color[zone]", "        style = zone_style[zone];\n        zoned = zone_color[zone]"],
    # 保存済みの gloss (2) はレイヴンの標準仕上げを使う。後段の追加ハイライトは重ねない。
    ["    if (character_cel && kind != 2 && levels >= 2) {",
        "    if (style == 2 && kind != 2 && !lens_emissive && material_hint != 3) {\n"
        + "        // Use the unpainted KRG finish once, with the selected pigment.\n"
        + "        finish = vec2(-1.0);\n"
        + "        shaded = sera_armor_cel(original, flat_normal, 0.32, 1.0, wear_result.a, baked_palette);\n"
        + "        if (sera_cel_strength > 0.0) {\n"
        + "            int surface_kind = raven_surface == 3 ? 3 : 1;\n"
        + "            shaded = sera_raven_finish(shaded, original, flat_normal, surface_kind, 1.0, wear_result.a);\n"
        + "        }\n"
        + "    } else if (character_cel && kind != 2 && levels >= 2) {"],
    ["    EMISSION = fx_emission;", "    if (style > 0 && style != 2 && kind != 2 && !lens_emissive && material_hint != 3) {\n"
        + "        shaded = sera_paint_finish(style, original, flat_normal, normalize(VIEW),\n"
        + "            (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, mat3(INV_VIEW_MATRIX), wear_result.a);\n    }\n"
        + "    EMISSION = fx_emission;"],
]

static var _made: Dictionary = {} # 元のシェーダーの場所 -> 質感つき
static var _plain: Dictionary = {} # 質感つきの場所 -> 元のシェーダー


## 0 は質感の指定なし。
static func style_of(edit: Dictionary) -> int:
    return IDS.find(str(edit.get("finish", ""))) + 1


## 質感の計算を足した共通シェーダー。目印が変わって足せない時は、元のまま返す（粗さと金属感の見え方になる）。
static func shader_for(source: Shader, styled: bool) -> Shader:
    var path := source.resource_path
    if not styled:
        return _plain.get(path, source)
    if _plain.has(path):
        return source
    if not _made.has(path):
        var code := source.code
        for hook in HOOKS:
            if code.count(hook[0]) != 1:
                push_error("塗装の質感を足せません: %s の「%s」" % [path, str(hook[0]).strip_edges()])
                _made[path] = source
                return source
            code = code.replace(hook[0], hook[1])
        var made := Shader.new()
        made.code = code
        made.resource_path = path.trim_suffix(".gdshader") + MARK
        _made[path] = made
        _plain[made.resource_path] = source
    return _made[path]


## 材質全体が1つの区分の時の番号。
static func whole_style(plan: Dictionary, edit: Dictionary) -> int:
    return style_of(edit) if plan.get("kind", "") == "single" and int(plan["zones"][0]) != LIGHTS else 0


## 区分図の番号ごと。区分図を使わない材質では空。
static func map_styles(plan: Dictionary, zoned: Dictionary) -> PackedInt32Array:
    var out := PackedInt32Array()
    if plan.get("kind", "") == "map" and not zoned.is_empty():
        for zone: int in plan["zones"]:
            out.append(0 if zone == LIGHTS else style_of(zoned.get(zone, {})))
    return out


## 材質へ質感を渡す。whole は材質全体、zones は区分図の番号ごと（空なら区分図なし）。
static func write(shaded: ShaderMaterial, whole: int, zones: PackedInt32Array = PackedInt32Array()) -> void:
    var styled := whole > 0 or Array(zones).any(func(id: int) -> bool: return id > 0)
    shaded.shader = shader_for(shaded.shader, styled)
    if styled:
        shaded.set_shader_parameter("finish_style", whole)
        if not zones.is_empty():
            shaded.set_shader_parameter("zone_style", zones)
