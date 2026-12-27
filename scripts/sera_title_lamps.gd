extends RefCounted
## タイトル画面の自機の灯り。目と体のライトを全部見つけて、消灯から点灯まで明るさを変える。
## 機体名や部品名の一覧は持たない。発光する材質、灯りの名前の材質、塗装の区分図の「アクセント」から決めるので、
## 装備や塗装を替えても、新しい機体を足しても、そのまま動く。元の材質は変えず、写しに差し替える。
const Zones = preload("res://scripts/sera_paint_zones.gd")
const LAMP_NAME := "glow|optic|visor|lens|glass|emit|light|eye|amber|lit$"
const SLOTS := ["head", "torso", "legs", "arms", "booster", "weapon_r", "weapon_l"]
const OFF := 0.13        # 消えている時に残る、灯りの面の明るさ
const HALO_MAX := 26     # にじみの数の上限
const MERGE := 0.24      # この近さの灯りは、1つのにじみにまとめる（m）
const TAIL := """
    float title_lamp = title_whole;
    if (title_use_map && title_whole < 0.5) {
        int title_zone = int(texture(title_map, UV * texture_uv_scale + texture_uv_offset).r * 255.0 + 0.5);
        float title_top = max(pixel_color.r, max(pixel_color.g, pixel_color.b));
        title_lamp = title_zone == 6 && title_top > 0.08 ? 1.0 : 0.0;
    }
    TITLE_KIND
    vec3 title_color = ALBEDO;
    float title_dark = 1.0 - smoothstep(0.10, 0.40, max(title_color.r, max(title_color.g, title_color.b)));
    float title_rest = mix(TITLE_OFF, 0.60, title_dark);
    float title_gain = mix(title_body, mix(title_rest, 1.0, title_level), title_lamp);
    ALBEDO = title_color * title_gain;
    EMISSION = EMISSION * title_gain + title_color * title_lamp * title_level * 0.45;
}
"""

static var _shaders: Dictionary = {}

var _shader_mats: Array = []   # [材質, 高さ]
var _native_mats: Array = []   # [材質, 高さ, 元の色, 元の光の強さ, 灯りか]
var _halos: Array = []         # [にじみ, 高さ, 色, 強さ]
var _name_rule := RegEx.create_from_string(LAMP_NAME)
var _spots: Array = []         # [場所, 面積, 色]
var _eye_y := 0.0
var _foot_y := 0.0
var lamp_count := 0


func bind(rig: Node3D, host: Node3D) -> void:
    var handler: Object = rig.get("equipment_handler")
    if handler == null:
        return
    var owners := {}
    var available: Dictionary = handler.get("available")
    for slot: String in SLOTS:
        var set_id: String = str(handler.call("current_for", slot))
        for mesh in available.get(set_id, {}).get(slot, []):
            if is_instance_valid(mesh):
                owners[mesh] = [slot, set_id]
    var head: Node3D = rig.get_node_or_null("Waist/Torso/Chest/Neck/Head")
    _eye_y = head.global_position.y if head != null else rig.global_position.y + 2.0
    _foot_y = rig.global_position.y
    for mesh: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
        if mesh.mesh == null or not mesh.is_visible_in_tree() or bool(mesh.get_meta("sera_generated_live_edge", false)):
            continue
        _bind_mesh(mesh, owners.get(mesh, ["", ""]))
    _make_halos(host)
    set_power(0.0)


func _bind_mesh(mesh: MeshInstance3D, owner: Array) -> void:
    var tall := (mesh.global_transform * mesh.get_aabb().get_center()).y
    if mesh.material_override != null:
        var copy := _lamp_copy(mesh, mesh.material_override, owner, tall, -1)
        if copy != null:
            mesh.material_override = copy
        return
    for i in mesh.mesh.get_surface_count():
        var source := mesh.get_active_material(i)
        if source == null:
            continue
        var copy := _lamp_copy(mesh, source, owner, tall, i)
        if copy != null:
            mesh.set_surface_override_material(i, copy)


func _lamp_copy(mesh: MeshInstance3D, source: Material, owner: Array, tall: float, surface: int) -> Material:
    var label := Zones.material_name(mesh) if surface <= 0 else ""
    var own := mesh.mesh.surface_get_material(maxi(surface, 0))
    if own != null and not own.resource_name.is_empty():
        label = own.resource_name
    var named := _name_rule.search(label.to_lower()) != null
    if source is StandardMaterial3D:
        var native := source.duplicate() as StandardMaterial3D
        var lit: bool = native.emission_enabled and (native.emission_texture != null or native.emission.v > 0.02)
        # 灯りの面と、白い外装が1枚の絵に入っている物は、光る升目だけを消す
        var housing := lit and bool(mesh.get_meta("sera_textured_emission_housing", false))
        var lamp := (lit or named) and not housing
        _native_mats.append([native, tall, native.albedo_color, native.emission_energy_multiplier, lamp])
        if lit:
            _collect(mesh, surface, native.emission if native.emission_texture == null else Color("#9fe6ff"), null, null, native.emission_texture)
        return native
    var shaded := source as ShaderMaterial
    if shaded == null or shaded.shader == null:
        return null
    var shader := _variant(shaded.shader)
    if shader == null:
        return null
    var copy := shaded.duplicate() as ShaderMaterial
    for info in shaded.shader.get_shader_uniform_list():
        var value: Variant = shaded.get_shader_parameter(info["name"])
        if value != null:
            copy.set_shader_parameter(info["name"], value)
    copy.shader = shader
    var grave: Variant = shaded.get_shader_parameter("lens_emission")
    var whole: bool = named or (grave is float and grave > 0.0)
    copy.set_shader_parameter("title_whole", 1.0 if whole else 0.0)
    if whole:
        var tint: Variant = shaded.get_shader_parameter("source_tint")
        _collect(mesh, surface, tint if tint is Color else Color("#9fe6ff"),
            shaded.get_shader_parameter("source_texture") as Texture2D, null, null)
    elif not str(owner[0]).is_empty():
        var plan := Zones.describe(owner[0], owner[1], mesh, shaded)
        if plan["kind"] == "map":
            var map := Zones.map_texture(plan["map"])
            copy.set_shader_parameter("title_map", map)
            copy.set_shader_parameter("title_use_map", true)
            _collect(mesh, surface, Color.WHITE, shaded.get_shader_parameter("source_texture") as Texture2D, map, null)
    _shader_mats.append([copy, tall])
    return copy


## 元の描き方の最後に、灯りの明るさを掛ける1段だけを足す。
static func _variant(source: Shader) -> Shader:
    var key := source.get_instance_id()
    if _shaders.has(key):
        return _shaders[key]
    var code := source.code
    var end := code.rfind("}")
    if not code.contains("void fragment()") or end < 0 or not code.contains("ALBEDO"):
        return null
    var tail := TAIL.replace("TITLE_OFF", str(OFF))
    if not code.contains("vec3 pixel_color") or not code.contains("texture_uv_offset"):
        # 区分図を持たない書き方の材質は、面の全体が灯りかどうかだけを見る
        tail = tail.substr(0, tail.find("    if (title_use_map")) + tail.substr(tail.find("    TITLE_KIND"))
    tail = tail.replace("TITLE_KIND", "if (kind == 2) { title_lamp = 1.0; }" if code.contains("int kind =") else "")
    var head := code.find("void fragment()")
    var knobs := """
uniform float title_whole = 0.0;
uniform float title_level = 1.0;
uniform float title_body = 1.0;
uniform bool title_use_map = false;
uniform sampler2D title_map : hint_default_black, filter_nearest, repeat_disable;

"""
    var made := Shader.new()
    made.code = code.substr(0, head) + knobs + code.substr(head, end - head) + tail
    _shaders[key] = made
    return made


## 灯りの面の場所と色を集める。区分図や発光の絵がある時は、灯りの升目に乗った面だけを数える。
func _collect(mesh: MeshInstance3D, surface: int, tint: Color, paint: Texture2D, map: Texture2D, glow: Texture2D) -> void:
    var paint_image := _readable(paint)
    var map_image := _readable(map)
    var glow_image := _readable(glow)
    var pose := mesh.global_transform
    for s in ([surface] if surface >= 0 else range(mesh.mesh.get_surface_count())):
        var arrays := mesh.mesh.surface_get_arrays(s)
        var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var uvs := PackedVector2Array()
        if arrays[Mesh.ARRAY_TEX_UV] != null:
            uvs = arrays[Mesh.ARRAY_TEX_UV]
        var order := PackedInt32Array()
        if arrays[Mesh.ARRAY_INDEX] != null:
            order = arrays[Mesh.ARRAY_INDEX]
        var total := order.size() if not order.is_empty() else points.size()
        for i in range(0, total - 2, 3):
            var a := order[i] if not order.is_empty() else i
            var b := order[i + 1] if not order.is_empty() else i + 1
            var c := order[i + 2] if not order.is_empty() else i + 2
            var color := tint
            if not uvs.is_empty():
                var uv := (uvs[a] + uvs[b] + uvs[c]) / 3.0
                if map_image != null and roundi(_pick(map_image, uv).r * 255.0) != 6:
                    continue
                if glow_image != null:
                    color = _pick(glow_image, uv)
                    if color.v < 0.12:
                        continue
                elif paint_image != null:
                    color = tint * _pick(paint_image, uv)
                    if map_image != null and color.v < 0.35:
                        continue
            var pa := pose * points[a]
            var pb := pose * points[b]
            var pc := pose * points[c]
            var area := (pb - pa).cross(pc - pa).length() * 0.5
            if area > 0.0:
                _spots.append([(pa + pb + pc) / 3.0, area, color])


static func _readable(texture: Texture2D) -> Image:
    if texture == null:
        return null
    var image := texture.get_image()
    if image == null or image.is_empty():
        return null
    if image.is_compressed() and image.decompress() != OK:
        return null
    return image


static func _pick(image: Image, uv: Vector2) -> Color:
    return image.get_pixel(clampi(int(uv.x * image.get_width()), 0, image.get_width() - 1),
        clampi(int(uv.y * image.get_height()), 0, image.get_height() - 1))


func _make_halos(host: Node3D) -> void:
    var groups: Array = []     # [場所の和, 面積, 色の和]
    for spot: Array in _spots:
        var joined := false
        for group: Array in groups:
            if (group[0] / group[1] as Vector3).distance_to(spot[0]) < MERGE:
                group[0] += spot[0] * spot[1]
                group[1] += spot[1]
                group[2] += spot[2] * spot[1]
                joined = true
                break
        if not joined:
            groups.append([spot[0] * spot[1], spot[1], spot[2] * spot[1]])
    lamp_count = groups.size()
    groups.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
    var fade := Gradient.new()
    fade.offsets = PackedFloat32Array([0.0, 0.16, 0.45, 1.0])
    fade.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.36), Color(1, 1, 1, 0.10), Color(1, 1, 1, 0)])
    var disc := GradientTexture2D.new()
    disc.gradient = fade
    disc.fill = GradientTexture2D.FILL_RADIAL
    disc.fill_from = Vector2(0.5, 0.5)
    disc.fill_to = Vector2(1.0, 0.5)
    disc.width = 128
    disc.height = 128
    var quad := QuadMesh.new()
    quad.size = Vector2.ONE
    for group: Array in groups.slice(0, HALO_MAX):
        var color: Color = group[2] / group[1]
        color = Color.from_hsv(color.h, clampf(color.s, 0.0, 0.85), 1.0)
        var look := StandardMaterial3D.new()
        look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
        look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
        look.billboard_keep_scale = true
        look.albedo_texture = disc
        var halo := MeshInstance3D.new()
        halo.name = "TitleLampHalo"
        halo.mesh = quad
        halo.material_override = look
        halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        halo.set_meta("sera_no_view_edges", true)
        halo.set_meta("FX_NO_OUTLINE", true)
        host.add_child(halo)
        var at: Vector3 = group[0] / group[1]
        halo.global_position = at
        halo.scale = Vector3.ONE * clampf(sqrt(group[1]) * 4.0, 0.16, 0.95)
        _halos.append([halo, at.y, color, at])


## にじみを、機体の表面からカメラの側へ少し浮かせる。体の裏の灯りは、体に隠れたまま。
func face(eye: Vector3) -> void:
    for row: Array in _halos:
        var at: Vector3 = row[3]
        row[0].global_position = at + (eye - at).normalized() * 0.07


## power 0＝全部消灯、1＝全部点灯。目が先に点き、頭から足へ順に広がる。
func set_power(power: float) -> void:
    var body := lerpf(0.50, 0.86, smoothstep(0.15, 1.0, power))
    for row: Array in _shader_mats:
        row[0].set_shader_parameter("title_level", _level(power, row[1]))
        row[0].set_shader_parameter("title_body", body)
    for row: Array in _native_mats:
        var level := _level(power, row[1])
        var native: StandardMaterial3D = row[0]
        # もともと暗いガラスは、消しても真っ黒な穴にしない
        var rest := lerpf(0.60, OFF, smoothstep(0.10, 0.40, (row[2] as Color).v))
        var gain := lerpf(rest, 1.0, level) if row[4] else body
        native.albedo_color = Color(row[2].r * gain, row[2].g * gain, row[2].b * gain, row[2].a)
        native.emission_energy_multiplier = row[3] * level
    for row: Array in _halos:
        var level := _level(power, row[1])
        row[0].visible = level > 0.01
        row[0].material_override.albedo_color = Color(row[2], level * 0.55)


func _level(power: float, tall: float) -> float:
    var drop := clampf((_eye_y - tall) / maxf(0.1, _eye_y - _foot_y), 0.0, 1.0)
    return smoothstep(drop * 0.55, drop * 0.55 + 0.45, power)
