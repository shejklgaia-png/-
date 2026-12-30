extends RefCounted
## 武器の塗装。武器は1つのメッシュに材質がいくつも入っているので、面ごとに区分を決めて塗る。
## 区分の表と区分図は tools/paint_zones/weapons.py が作る（assets/sera_paint_weapon_data.gd）。
## 表に無い武器でも、材質名と色から区分を決めるので、新しい武器もそのまま塗れる。
## 元の材質は共有されているので書き換えず、塗る面だけ複製に差し替える。
const Zones = preload("res://scripts/sera_paint_zones.gd")
const Data = preload("res://assets/sera_paint_weapon_data.gd")
const Finish = preload("res://scripts/sera_paint_finish.gd")
const SLOTS: Array[String] = ["weapon_r", "weapon_l"]
const NOTES: Array[String] = [
    "本体や盾の広い面", "2番目に広い面や鍔", "内側の暗い骨組み", "斧の刃・刃先・金具",
    "金や差し色の部分", "灯りや宝石", "握りやつなぎ目"]
const BASES := &"sera_paint_original_surfaces" # メッシュに持たせる {面番号: 塗る前の差し替え材質}
const MARK := &"sera_paint_surface" # 塗装用の複製の印。遠い側の腕を暗くする処理が複製しても引き継がれる


## 区分ごとの設定 {区分番号: 設定} で塗る。空なら元へ戻す。
static func apply(mesh: MeshInstance3D, slot: String, set_id: String, zoned: Dictionary) -> void:
    if mesh.mesh == null:
        return
    var bases: Dictionary = mesh.get_meta(BASES, {})
    for surface in range(mesh.mesh.get_surface_count()):
        var current := mesh.get_surface_override_material(surface)
        var painted := current != null and current.has_meta(MARK)
        var base: Material = bases.get(surface) if painted else current
        var own := mesh.mesh.surface_get_material(surface)
        var source: Material = base if base != null else own
        var plan := describe(slot, set_id, own.resource_name if own != null else "", source)
        if not plan["zones"].any(func(zone: int) -> bool: return _changes(zoned.get(zone, {}))):
            if painted:
                mesh.set_surface_override_material(surface, base)
                bases.erase(surface)
            continue
        if not painted:
            bases[surface] = base
            current = source.duplicate() as Material
            current.set_meta(MARK, true)
            mesh.set_surface_override_material(surface, current)
        if current is ShaderMaterial:
            _paint_shaded(current, plan, zoned)
        else:
            _paint_native(current, source, zoned[plan["zones"][0]])
    if bases.is_empty():
        mesh.remove_meta(BASES)
    else:
        mesh.set_meta(BASES, bases)


## この面の塗り方。形は Zones.describe と同じ。塗れない面は zones が空。
static func describe(slot: String, set_id: String, material: String, source: Material) -> Dictionary:
    var shaded := source as ShaderMaterial
    var native := source as StandardMaterial3D
    if shaded != null:
        if shaded.shader == null or not shaded.shader.resource_path.begins_with(
                "res://shaders/sera_fullbody_material_shading"):
            return {"kind": "single", "zones": []}
    elif native == null or native.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
        return {"kind": "single", "zones": []}
    var word := material.to_lower()
    var zone := int(Data.SETS.get(set_id, {}).get(word, Data.COMMON.get(word, Zones.NONE)))
    var row: Array = Data.MAPS.get(slot + "/" + set_id, [])
    if zone == Zones.NONE and shaded != null and not row.is_empty():
        return {"kind": "map", "map": row[0], "bright": row.slice(1), "zones": range(8)}
    if zone == Zones.NONE:
        zone = Zones.zone_of("", material, "", native != null and native.emission_enabled, _color(source))
    return {"kind": "single", "bright": float(Data.BRIGHT.get(set_id + "/" + material, 1.0)), "zones": [zone]}


## その武器にある区分と元の色 {区分番号: 色}。
static func native_colors(rig: Node3D, slot: String, set_id: String) -> Dictionary:
    var out: Dictionary = {}
    var known: Dictionary = Data.NATIVE.get(slot + "/" + set_id, {})
    if not known.is_empty():
        for zone: int in known:
            out[zone] = Color.html(known[zone])
        return out
    for mesh: MeshInstance3D in rig.get("equipment_handler").get("available").get(set_id, {}).get(slot, []):
        if not is_instance_valid(mesh) or mesh.mesh == null:
            continue
        var bases: Dictionary = mesh.get_meta(BASES, {})
        for surface in range(mesh.mesh.get_surface_count()):
            var own := mesh.mesh.surface_get_material(surface)
            var source: Material = bases[surface] if bases.has(surface) else (
                mesh.get_surface_override_material(surface))
            if source == null:
                source = own
            var plan := describe(slot, set_id, own.resource_name if own != null else "", source)
            if not plan["zones"].is_empty() and not out.has(plan["zones"][0]):
                out[plan["zones"][0]] = Color(_color(source), 1.0)
    return out


static func _changes(edit: Dictionary) -> bool:
    return not str(edit.get("color", "")).is_empty() or (
        float(edit.get("roughness", -1.0)) >= 0.0 or float(edit.get("metallic", -1.0)) >= 0.0)


static func _color(source: Material) -> Color:
    if source is ShaderMaterial:
        var tint: Variant = (source as ShaderMaterial).get_shader_parameter("source_tint")
        return tint if tint is Color else Color.WHITE
    if source is StandardMaterial3D:
        return source.emission if source.emission_enabled else source.albedo_color
    return Color.WHITE


static func _paint_shaded(shaded: ShaderMaterial, plan: Dictionary, zoned: Dictionary) -> void:
    if plan["kind"] == "map":
        Zones.write_map(shaded, plan, zoned)
        Finish.write(shaded, 0, Finish.map_styles(plan, zoned))
        return
    var edit: Dictionary = zoned[plan["zones"][0]]
    var c := str(edit.get("color", ""))
    shaded.set_shader_parameter("paint_all", Color(0, 0, 0, 0) if c.is_empty() else Color.html(c))
    shaded.set_shader_parameter("finish_all", Vector2(
        float(edit.get("roughness", -1.0)), float(edit.get("metallic", -1.0))))
    shaded.set_shader_parameter("paint_bright", 0.0 if c.is_empty() else plan["bright"])
    Finish.write(shaded, Finish.whole_style(plan, edit))


## 灯りと宝石。選んだ色で光らせる。暗く沈んだ宝石は、元の光り方の弱さを保つ。
static func _paint_native(native: StandardMaterial3D, source: StandardMaterial3D, edit: Dictionary) -> void:
    var c := str(edit.get("color", ""))
    var rough := float(edit.get("roughness", -1.0))
    var metal := float(edit.get("metallic", -1.0))
    native.roughness = source.roughness if rough < 0.0 else rough
    native.metallic = source.metallic if metal < 0.0 else metal
    native.albedo_texture = source.albedo_texture if c.is_empty() else null
    native.emission_texture = source.emission_texture if c.is_empty() else null
    # 遠い側の腕を暗くする処理（sera_far_side.gd）が覚えている元の色も、塗った色に合わせる。
    var color := source.albedo_color if c.is_empty() else Color(Color.html(c), source.albedo_color.a)
    if native.has_meta(&"sera_far_albedo"):
        native.set_meta(&"sera_far_albedo", color)
    native.albedo_color = color
    if source.emission_enabled:
        var light := source.emission
        if not c.is_empty():
            var body := maxf(source.albedo_color.r, maxf(source.albedo_color.g, source.albedo_color.b))
            var power := maxf(light.r, maxf(light.g, light.b)) / maxf(body, 0.001)
            light = Color.BLACK.lerp(Color.html(c), clampf(power, 0.0, 1.0))
        native.emission = light
