extends RefCounted
## 塗装の7区分。機体のメッシュが、どの区分にあたるかを決める。
## 機体ごとの表と区分図は tools/paint_zones/ が作る（assets/sera_paint_zone_data.gd、assets/paint_zones/）。
## 表に無い機体でも、材質名と色から区分を決めるので、新しい機体もそのまま塗れる。
const Data = preload("res://assets/sera_paint_zone_data.gd")
const Glass := preload("res://scripts/sera_visor_depth.gd")
const Smoke := preload("res://scripts/sera_visor_glass.gd")
const ZONES: Array[String] = ["armor", "armor_sub", "frame", "frame_sub", "key", "accent", "joint"]
const LABELS: Array[String] = ["装甲", "副装甲", "フレーム", "副フレーム", "キーカラー", "アクセント", "ジョイント"]
const NOTES: Array[String] = [
    "外側の大きな面", "装甲の色ちがいの面や補助の板", "内側の骨組み", "骨組みの明るい部品や金属",
    "機体の差し色とライン", "目や灯り、小さな飾り", "ひじ・ひざ・首などの関節"]
const FOLDER := "res://assets/paint_zones/"
const NONE := 0

static var _patterns: Dictionary = {}
static var _maps: Dictionary = {}


static func index_of(zone: String) -> int:
    return ZONES.find(zone) + 1


## このメッシュの塗り方。
## {"kind": "map"（区分図で塗り分け）/"cells"（升目の絵）/"single"（全体で1区分）, "zones": 番号の表}
static func describe(slot: String, set_id: String, mesh: MeshInstance3D, base: Material) -> Dictionary:
    if mesh.has_meta("sera_high_model"): # ハイモデル版だけ形の違う機体は、表の行も別
        set_id += "_HI"
    var cells: Array = Data.CELLS.get(set_id + "/" + slot, [])
    if not cells.is_empty() and bool(mesh.get_meta("sera_textured_emission_housing", false)):
        return {"kind": "cells", "zones": cells}
    if Smoke.is_glass(base):
        return {"kind": "single", "bright": 1.0, "zones": [index_of("accent")]}
    if Glass.is_glass(base):
        return {"kind": "single", "bright": 1.0, "zones": [index_of(Glass.zone(base))]}
    var joint := is_joint(str(mesh.get_parent().name) if mesh.get_parent() != null else "")
    var material := material_name(mesh)
    var native := base as StandardMaterial3D
    var glow := native != null and native.emission_enabled
    if not glow and not Data.MATERIALS.get(set_id, {}).has(material):
        var maps: Dictionary = Data.MAPS.get(set_id, {})
        var row: Array = maps.get(slot, maps.get("", []))
        if not row.is_empty() and base is ShaderMaterial:
            return {"kind": "map", "map": row[0], "bright": row.slice(1),
                "zones": range(8).map(func(zone: int) -> int: return _on_joint(zone, joint))}
    var tint := Color.WHITE
    if base is ShaderMaterial:
        for id in ["source_tint", "tint"]:
            var value: Variant = (base as ShaderMaterial).get_shader_parameter(id)
            if value is Color:
                tint = value
    elif native != null:
        tint = native.albedo_color
    return {"kind": "single", "bright": float(Data.BRIGHT.get(set_id + "/" + material, 1.0)), "zones": [_on_joint(zone_of(set_id, material,
        str(mesh.get_meta("sera_paint_region_id", "")), glow, tint), joint)]}


## 面ごとに材質が分かれた胴体（F1のR24）用。
static func surface_zone(set_id: String, label: String, tint: Color) -> int:
    var material := label.rstrip("0123456789").trim_suffix("_") if label.get_slice_count("_") > 1 else label
    return zone_of(set_id, material, "", false, tint)


static func zone_of(set_id: String, material: String, region: String, glow: bool, tint: Color) -> int:
    var known: Dictionary = Data.MATERIALS.get(set_id, {})
    if known.has(material):
        return int(known[material])
    for row: Array in Data.PARTS.get(set_id, []):
        if str(row[0]).is_empty() or _matches(row[0], region):
            return int(row[1])
    if glow:
        return index_of("accent")
    var guessed := by_name(material)
    return guessed if guessed != NONE else by_tint(tint)


## 表に無い機体の材質名から。長い名前（副〜）を先に見る。
static func by_name(material: String) -> int:
    var word := material.to_lower().replace("_", "").replace(" ", "")
    if word.is_empty():
        return NONE
    for row: Array in [["armorsub|armordark|subarmor|secondary", 2], ["framesub|subframe|steel|metal", 4],
            ["joint|connector|bearing|core|rubber", 7], ["glow|optic|visor|lens|glass|emit|light|eye", 6],
            ["accent|keycolor|gold|bronze|stripe|line", 5], ["armor|plate|porcelain|ceramic|shell", 1],
            ["frame|graphite|carbon|dark|black", 3]]:
        if _matches(row[0], word):
            return int(row[1])
    return NONE


## 名前でも決まらない時は元の色から。鮮やかなら差し色、明るいほど装甲とみなす。
static func by_tint(tint: Color) -> int:
    var high := maxf(tint.r, maxf(tint.g, tint.b))
    if high - minf(tint.r, minf(tint.g, tint.b)) > 0.35 * high and high > 0.25:
        return index_of("key")
    return index_of("armor") if high > 0.55 else (index_of("frame_sub") if high > 0.2 else index_of("frame"))


## 関節の骨に付いたフレームはジョイントとして塗る。ひざ当てなどの装甲は含めない。
static func is_joint(bone: String) -> bool:
    return _matches("Elbow|Knee|Neck|Wrist|Ankle", bone) and not bone.contains("Armor")


static func material_name(mesh: MeshInstance3D) -> String:
    if mesh.mesh != null and mesh.mesh.get_surface_count() > 0:
        var own := mesh.mesh.surface_get_material(0)
        if own != null and not own.resource_name.is_empty():
            return own.resource_name
    return str(mesh.get_meta("sera_paint_material_id", ""))


## 区分図。使っている材質がある間だけメモリに残る（ここで持ち続けない）。
static func map_texture(name: String) -> Texture2D:
    var held: WeakRef = _maps.get(name)
    var texture: Texture2D = held.get_ref() if held != null else null
    if texture == null:
        var image := Image.new()
        image.load_webp_from_buffer(load(FOLDER + name + ".res").get_meta("webp"))
        image.convert(Image.FORMAT_R8)
        texture = ImageTexture.create_from_image(image)
        _maps[name] = weakref(texture)
    return texture


## 区分図で塗り分ける材質へ、区分ごとの色と質感を渡す。
static func write_map(shaded: ShaderMaterial, plan: Dictionary, zoned: Dictionary) -> void:
    var used: bool = not zoned.is_empty() and plan["kind"] == "map"
    shaded.set_shader_parameter("zone_use_map", used)
    if not used:
        return
    var colors := PackedColorArray()
    var finishes := PackedVector3Array()
    for texel_zone in range(8):
        var edit: Dictionary = zoned.get(plan["zones"][texel_zone], {})
        var c := str(edit.get("color", ""))
        var finish := Vector2(float(edit.get("roughness", -1.0)), float(edit.get("metallic", -1.0)))
        # 元の色に戻した区分は、以前の塗装が下にあっても出さない。
        var native := not edit.is_empty() and c.is_empty() and (
            edit.has("clear") or (finish.x < 0.0 and finish.y < 0.0))
        colors.append(Color(0, 0, 0, 0) if c.is_empty() else Color.html(c))
        finishes.append(Vector3(finish.x, finish.y, -1.0 if native else float(plan["bright"][texel_zone])))
    shaded.set_shader_parameter("zone_map", map_texture(plan["map"]))
    shaded.set_shader_parameter("zone_color", colors)
    shaded.set_shader_parameter("zone_finish", finishes)


## その部位にある区分と元の色 {区分番号: 色}。
static func native_colors(rig: Node3D, slot: String, set_id: String) -> Dictionary:
    var out: Dictionary = {}
    var look := set_id + "_HI" if load("res://scripts/sera_modular_armor.gd").is_high(set_id, rig) else set_id
    var known: Dictionary = Data.NATIVE.get(look, {}).get(slot, {})
    if not known.is_empty():
        for zone: int in known:
            out[zone] = Color.html(known[zone])
        return out
    # 表に無い機体。材質の色をそのまま見本にする。
    for mesh: MeshInstance3D in rig.get("equipment_handler").get("available").get(set_id, {}).get(slot, []):
        if not is_instance_valid(mesh) or mesh.mesh == null:
            continue
        var base: Material = mesh.get_meta("sera_paint_original_material") if (
            mesh.has_meta("sera_paint_original_material")) else mesh.material_override
        if base == null or not mesh.has_meta("sera_paint_material_id"):
            continue
        var plan := describe(slot, set_id, mesh, base)
        if plan["kind"] != "single" or out.has(plan["zones"][0]):
            continue
        var color := Color(0.6, 0.6, 0.62)
        if base is StandardMaterial3D:
            color = base.emission if base.emission_enabled else base.albedo_color
        elif base is ShaderMaterial and base.get_shader_parameter("source_tint") is Color:
            color = base.get_shader_parameter("source_tint")
        out[plan["zones"][0]] = Color(color, 1.0)
    return out


static func _on_joint(zone: int, joint: bool) -> int:
    return index_of("joint") if joint and zone in [3, 4] else zone


static func _matches(pattern: String, text: String) -> bool:
    if not _patterns.has(pattern):
        _patterns[pattern] = RegEx.create_from_string(pattern)
    return (_patterns[pattern] as RegEx).search(text) != null
