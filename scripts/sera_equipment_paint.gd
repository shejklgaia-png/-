extends RefCounted
const NeonArmor = preload("res://scripts/sera_neon_armor.gd")
const Glass := preload("res://scripts/sera_visor_depth.gd")
const Smoke := preload("res://scripts/sera_visor_glass.gd")
const Zones = preload("res://scripts/sera_paint_zones.gd")
const Weapons = preload("res://scripts/sera_paint_weapons.gd")
const Catalog = preload("res://scripts/sera_prototype_catalog.gd")
const Finish = preload("res://scripts/sera_paint_finish.gd")
## SERA_PAINT_V1: profile-local paint, never mutate shared source materials.
## 塗装は7区分（Zones.ZONES）で選ぶ。保存は「部位/*/@区分」ごとに1件で、その部位にどのパーツを付けても使う。
## 以前の「部位/セット/@区分」と「部位/セット/領域/素材」は、そのパーツだけの下敷きとして残る。
## 設定の clear は「下敷きを出さない」、carried は「替える前のパーツの塗装から自動で写した」の印。
const SLOTS = ["head", "torso", "legs", "arms", "booster", "weapon_r", "weapon_l"]
const CHANNELS = ["all", "armor", "mechanism", "lens"]
const BASE_META = "sera_paint_original_material"

static func sanitize(value: Variant) -> Dictionary:
    var out: Dictionary = {}
    var inherited := false
    if not value is Dictionary:
        return out
    for raw in value:
        if out.size() >= 4096:
            break
        var key: String = str(raw)
        var v: Variant = value[raw]
        if key.length() > 512 or key.is_empty() or not v is Dictionary:
            continue
        var c: String = str(v.get("color", ""))
        if not c.is_empty() and (c.length() != 6 or not Color.html_is_valid(c)):
            continue
        var rough: Variant = v.get("roughness", -1.0)
        var metal: Variant = v.get("metallic", -1.0)
        if not (rough is float or rough is int) or not (metal is float or metal is int):
            continue
        if not is_finite(float(rough)) or not is_finite(float(metal)):
            continue
        out[key] = {"color": c, "roughness": clampf(float(rough), -1.0, 1.0),
            "metallic": clampf(float(metal), -1.0, 1.0)}
        for mark in ["clear", "carried"]:
            if v.get(mark) is bool and v[mark]:
                out[key][mark] = true
        if v.get("finish") is String and Finish.IDS.has(v["finish"]):
            out[key]["finish"] = v["finish"]
        inherited = inherited or Catalog.SUCCESSOR_SETS.has(key.get_slice("/", 1))
    if inherited:
        _hand_over(out)
    return out


## 消した機体のパーツに塗った色を、役目を継いだ機体の同じ部位・同じ区分へ移す。継いだ先に自分の塗装があれば、そちらを残す。
static func _hand_over(settings: Dictionary) -> void:
    for former: String in Catalog.SUCCESSOR_SETS:
        var heir: String = Catalog.SUCCESSOR_SETS[former]
        for slot: String in SLOTS:
            var head := "%s/%s/" % [slot, former]
            var keys := settings.keys().filter(func(key: String) -> bool: return key.begins_with(head))
            var keep := has_own_paint(slot, heir, settings)
            keys.sort_custom(func(a: String, b: String) -> bool: return a.contains("/@") and not b.contains("/@")) # 区分ごとの塗装を先に
            for key: String in keys:
                var edit: Dictionary = settings[key]
                settings.erase(key)
                var zone := Zones.index_of(key.get_slice("/@", 1)) if key.contains("/@") else (
                    Zones.zone_of(former, key.get_slice("/", 2).get_slice("__", 2), "", false, Color.WHITE))
                var next := zone_key(slot, heir, zone) if zone != Zones.NONE else ""
                if not keep and not next.is_empty() and not settings.has(next):
                    settings[next] = edit

static func original(mesh: MeshInstance3D) -> Material:
    if mesh.has_meta(BASE_META):
        return mesh.get_meta(BASE_META) as Material
    return mesh.material_override

static func is_cel(mat: Material) -> bool:
    var shader_mat: ShaderMaterial = mat as ShaderMaterial
    return shader_mat != null and shader_mat.shader != null and (
        shader_mat.shader.resource_path.begins_with("res://shaders/sera_fullbody_material_shading"))

static func channels(mesh: MeshInstance3D, mat: Material) -> Array:
    if bool(mesh.get_meta("sera_grave_r13", false)) and mat is ShaderMaterial:
        return [0]
    if is_cel(mat):
        var shader_mat: ShaderMaterial = mat as ShaderMaterial
        if mesh.has_meta("sera_paint_material_id"):
            return [0]
        if bool(shader_mat.get_shader_parameter("force_armor")):
            return [1]
        var kinds: Array = [1]
        if bool(shader_mat.get_shader_parameter("iris_palette")):
            kinds.append_array([2, 3])
        elif int(shader_mat.get_shader_parameter("material_hint")) == 2:
            kinds.append(2)
        elif int(shader_mat.get_shader_parameter("material_hint")) == 3:
            kinds.append(3)
        return kinds
    if Glass.is_glass(mat) or Smoke.is_glass(mat):
        return [0]
    # Transparent/animated effects are never inferred from color. Explicitly
    # authored, non-FX native materials can opt in, including emissive lenses.
    if mat is StandardMaterial3D and mesh.has_meta("sera_paint_material_id"):
        return [0]
    return []

static func key_for(rig: Node3D, slot: String, set_id: String,
        mesh: MeshInstance3D, channel: int) -> String:
    var region: String = str(mesh.get_meta("sera_paint_region_id", str(rig.get_path_to(mesh))))
    var material_id: String = str(mesh.get_meta("sera_paint_material_id", CHANNELS[channel]))
    return "%s/%s/%s/%s" % [slot, set_id, region, material_id]

static func zone_key(slot: String, set_id: String, zone: int) -> String:
    return "%s/%s/@%s" % [slot, set_id, Zones.ZONES[zone - 1]]


## 下敷きの古い塗装を出さない設定か。
static func hides_underlay(edit: Dictionary) -> bool:
    return edit.has("clear") or is_restored(edit)


## 部位の塗装。どのパーツを付けても使う。
static func slot_key(slot: String, zone: int) -> String:
    return zone_key(slot, "*", zone)


## 区分ごとの塗装 {区分番号: 設定}。
static func zone_edits(slot: String, set_id: String, settings: Dictionary) -> Dictionary:
    var out: Dictionary = {}
    var aged := has_own_paint(slot, set_id, settings)
    for zone in range(1, Zones.ZONES.size() + 1):
        var edit: Dictionary = settings.get(zone_key(slot, set_id, zone), {})
        var wide: Dictionary = settings.get(slot_key(slot, zone), {})
        if not wide.is_empty() and not (aged and wide.has("carried")):
            edit = wide if edit.is_empty() or hides_underlay(wide) else _over(edit, wide)
        if not edit.is_empty():
            out[zone] = edit
    return out


## 以前の版で、このパーツだけに塗った色が残っているか。
static func has_own_paint(slot: String, set_id: String, settings: Dictionary) -> bool:
    var head := "%s/%s/" % [slot, set_id]
    return settings.keys().any(func(key: String) -> bool: return key.begins_with(head))


## この部位の区分に、部位の塗装の下敷きになる古い塗装があるか。
static func has_underlay(slot: String, zone: int, settings: Dictionary) -> bool:
    var tail := "/@" + Zones.ZONES[zone - 1]
    return settings.keys().any(func(key: String) -> bool:
        return key.begins_with(slot + "/") and not key.begins_with(slot + "/*/") and (
            key.ends_with(tail) or not key.contains("/@")))


## パーツを替える直前に呼ぶ。以前の版でパーツごとに塗った色を部位の塗装へ写し、次のパーツへ引き継ぐ。
## 自分の塗装が残っているパーツには、写した色は出さない（zone_edits）。
static func carry(rig: Node3D, slot: String) -> void:
    var save: Node = rig.get_node_or_null("/root/SeraSave")
    if save == null:
        return
    var settings: Dictionary = save.call("get_equipment_paint")
    var set_id := str(rig.get("equipment_handler").call("current_for", slot))
    if not has_own_paint(slot, set_id, settings):
        return
    var former := _former_edits(rig, slot, set_id, settings)
    for zone in range(1, Zones.ZONES.size() + 1):
        var key := slot_key(slot, zone)
        var wide: Dictionary = settings.get(key, {})
        var edit: Dictionary = settings.get(zone_key(slot, set_id, zone), {})
        if is_restored(edit):
            edit = {}
        else:
            edit = _over(former.get(zone, {}), edit)
        if not wide.is_empty() and not wide.has("carried"):
            if hides_underlay(wide) or not str(wide.get("color", "")).is_empty():
                continue
            edit = _over(edit, wide) # 質感だけを選んだ区分。見えている色も一緒に引き継ぐ
        elif not edit.is_empty():
            edit["carried"] = true
        if edit != wide:
            save.call("set_equipment_paint", key, edit)


## 色も質感も持たない区分の設定は「元の色に戻した」印。以前の塗装が下にあっても出さない。
static func is_restored(edit: Dictionary) -> bool:
    return not edit.is_empty() and str(edit.get("color", "")).is_empty() and (
        float(edit.get("roughness", -1.0)) < 0.0 and float(edit.get("metallic", -1.0)) < 0.0)


## 区分に分ける前の塗装が、この部位に残っているか。
static func has_former_paint(slot: String, set_id: String, settings: Dictionary) -> bool:
    var head := "%s/%s/" % [slot, set_id]
    return settings.keys().any(func(key: String) -> bool:
        return key.begins_with(head) and not key.begins_with(head + "@"))


## 区分に分ける前の塗装を、区分ごとに読み替えたもの {区分番号: 設定}。
static func _former_edits(rig: Node3D, slot: String, set_id: String, settings: Dictionary) -> Dictionary:
    var out: Dictionary = {}
    if not has_former_paint(slot, set_id, settings):
        return out
    for mesh: MeshInstance3D in rig.get("equipment_handler").get("available").get(set_id, {}).get(slot, []):
        if not is_instance_valid(mesh):
            continue
        if bool(mesh.get_meta("sera_r24_torso", false)):
            var labels: Array = mesh.get_meta("sera_r24_material_ids", [])
            for surface in range(labels.size()):
                var painted: Dictionary = settings.get(_r24_surface_key(mesh, surface), {})
                if not str(painted.get("color", "")).is_empty():
                    out[Zones.surface_zone(set_id, str(labels[surface]), Color.WHITE)] = painted
            continue
        for channel in channels(mesh, original(mesh)):
            var painted: Dictionary = settings.get(key_for(rig, slot, set_id, mesh, int(channel)), {})
            if str(painted.get("color", "")).is_empty():
                continue
            for zone: int in Zones.describe(slot, set_id, mesh, original(mesh))["zones"]:
                if not out.has(zone):
                    out[zone] = painted
    return out


## その部位にある区分と元の色 {区分番号: 色}。
static func native_colors(rig: Node3D, slot: String, set_id: String) -> Dictionary:
    return Weapons.native_colors(rig, slot, set_id) if Weapons.SLOTS.has(slot) else (
        Zones.native_colors(rig, slot, set_id))


## 画面の色見本に使う、区分ごとの今の色。その部位に無い区分は入れない。
static func zone_colors(rig: Node3D, slot: String, set_id: String, settings: Dictionary) -> Dictionary:
    var native := native_colors(rig, slot, set_id)
    var out := native.duplicate()
    var former := _former_edits(rig, slot, set_id, settings)
    for zone: int in former:
        if out.has(zone):
            out[zone] = Color.html(former[zone]["color"])
    var edits := zone_edits(slot, set_id, settings)
    for zone: int in edits:
        if not out.has(zone):
            continue
        if not str(edits[zone].get("color", "")).is_empty():
            out[zone] = Color.html(edits[zone]["color"])
        elif hides_underlay(edits[zone]):
            out[zone] = native[zone]
    return out


## 下敷きの塗装へ、区分で選んだ項目だけを重ねる。
static func _over(under: Dictionary, edit: Dictionary) -> Dictionary:
    if is_restored(edit):
        return {}
    var out: Dictionary = {"clear": true} if edit.has("clear") else under.duplicate()
    if not str(edit.get("color", "")).is_empty():
        out["color"] = edit["color"]
    for id in ["roughness", "metallic"]:
        if float(edit.get(id, -1.0)) >= 0.0:
            out[id] = edit[id]
            out.erase("finish") # 質感は、最後に選んだ方だけを使う
    if edit.has("finish"):
        out["finish"] = edit["finish"]
    return out


## 今、部位ごとに実際に付いているセット。
static func worn_sets(rig: Node3D) -> Dictionary:
    var out: Dictionary = {}
    for slot: String in SLOTS:
        out[slot] = str(rig.get("equipment_handler").call("current_for", slot))
    return out


## overlay は保存せずに重ねて見せる塗装（区分の場所を示す時に使う）。
static func apply_to_rig(rig: Node3D, only_slot: String = "", overlay: Dictionary = {}) -> void:
    if not is_instance_valid(rig) or bool(rig.get_meta("sera_screening_only", false)):
        return
    var equipment: Variant = rig.get("equipment_handler")
    var save: Node = rig.get_node_or_null("/root/SeraSave")
    if equipment == null or save == null:
        return
    var settings: Dictionary = save.call("get_equipment_paint")
    settings.merge(overlay, true)
    var available: Dictionary = equipment.get("available")
    var seen: Dictionary = {}
    for raw_set in available:
        var set_id: String = str(raw_set)
        var parts: Dictionary = available[raw_set]
        for slot in SLOTS:
            if (not only_slot.is_empty() and slot != only_slot) or (
                    set_id != str(equipment.call("current_for", slot))):
                continue
            for candidate in parts.get(slot, []):
                var mesh: MeshInstance3D = candidate as MeshInstance3D
                if not is_instance_valid(mesh) or seen.has(mesh.get_instance_id()):
                    continue
                seen[mesh.get_instance_id()] = true
                _apply_mesh(rig, slot, set_id, mesh, settings)
                if set_id == NeonArmor.SET:
                    NeonArmor.refresh_coat(mesh)
    equipment.call("sync_shoulder_relay")

static func _apply_mesh(rig: Node3D, slot: String, set_id: String,
        mesh: MeshInstance3D, settings: Dictionary) -> void:
    if Weapons.SLOTS.has(slot):
        Weapons.apply(mesh, slot, set_id, zone_edits(slot, set_id, settings))
        return
    if bool(mesh.get_meta("sera_r24_torso", false)):
        _apply_r24_surfaces(mesh, settings)
        return
    var base: Material = original(mesh)
    var allowed: Array = channels(mesh, base)
    if allowed.is_empty():
        return
    var zoned: Dictionary = zone_edits(slot, set_id, settings)
    var plan: Dictionary = {}
    if not zoned.is_empty():
        plan = Zones.describe(slot, set_id, mesh, base)
        for zone in zoned.keys():
            if not plan["zones"].has(zone):
                zoned.erase(zone)
    var edits: Dictionary = {}
    for channel in allowed:
        var key: String = key_for(rig, slot, set_id, mesh, int(channel))
        if settings.has(key):
            edits[channel] = settings[key]
    if edits.is_empty() and zoned.is_empty():
        if mesh.has_meta(BASE_META):
            mesh.material_override = base
            mesh.remove_meta(BASE_META)
        return
    if not mesh.has_meta(BASE_META):
        mesh.set_meta(BASE_META, base)
        mesh.material_override = base.duplicate() as Material
    var local: Material = mesh.material_override
    var whole: Dictionary = {}  # メッシュ全体が1つの区分の時の設定
    if not zoned.is_empty() and plan["kind"] == "single":
        whole = zoned[plan["zones"][0]]
        if hides_underlay(whole):
            edits.clear()
    if bool(mesh.get_meta("sera_grave_r13", false)) and local is ShaderMaterial:
        var grave: ShaderMaterial = local as ShaderMaterial
        var edit: Dictionary = _over(edits.get(0, {}), whole)
        var color_text: String = str(edit.get("color", ""))
        grave.set_shader_parameter("paint_all", Color(0, 0, 0, 0) if color_text.is_empty() else Color.html(color_text))
        grave.set_shader_parameter("finish_all", Vector2(float(edit.get("roughness", -1.0)), float(edit.get("metallic", -1.0))))
    elif (Glass.is_glass(base) or Smoke.is_glass(base)) and local is ShaderMaterial:
        var glass_text: String = str(_over(edits.get(0, {}), whole).get("color", ""))
        (local as ShaderMaterial).set_shader_parameter("paint_all", Color(0, 0, 0, 0) if glass_text.is_empty() else Color.html(glass_text))
    elif is_cel(base) and local is ShaderMaterial:
        var shaded: ShaderMaterial = local as ShaderMaterial
        for channel in range(CHANNELS.size()):
            var edit: Dictionary = edits.get(channel, {})
            if channel == 0:
                edit = _over(edit, whole)
            var c: String = str(edit.get("color", ""))
            var tint: Color = Color(0, 0, 0, 0) if c.is_empty() else Color.html(c)
            shaded.set_shader_parameter("paint_" + CHANNELS[channel], tint)
            shaded.set_shader_parameter("finish_" + CHANNELS[channel], Vector2(
                float(edit.get("roughness", -1.0)), float(edit.get("metallic", -1.0))))
        var mask: Variant = mesh.get_meta("sera_paint_mask", false)
        shaded.set_shader_parameter("paint_use_mask", mask is Texture2D and whole.is_empty())
        if mask is Texture2D:
            shaded.set_shader_parameter("paint_mask", mask)
        shaded.set_shader_parameter("paint_bright",
            0.0 if str(whole.get("color", "")).is_empty() else float(plan["bright"]))
        Zones.write_map(shaded, plan, zoned)
        Finish.write(shaded, Finish.whole_style(plan, whole), Finish.map_styles(plan, zoned))
    elif local is StandardMaterial3D and base is StandardMaterial3D:
        var native: StandardMaterial3D = local as StandardMaterial3D
        var source: StandardMaterial3D = base as StandardMaterial3D
        var edit: Dictionary = edits.get(0, {})
        if bool(mesh.get_meta("sera_textured_emission_housing", false)):
            _apply_enamel_atlas(native, source, edit, plan.get("zones", []), zoned)
            return
        edit = _over(edit, whole)
        var flat: bool = not str(whole.get("color", "")).is_empty()
        # 区分で色を選んだ灯りは、元の絵の色を掛けずに選んだ色で光らせる。
        native.albedo_texture = null if flat else source.albedo_texture
        native.emission_texture = null if flat else source.emission_texture
        var c: String = str(edit.get("color", ""))
        var tint: Color = source.albedo_color if c.is_empty() else Color.html(c)
        tint.a = source.albedo_color.a
        native.albedo_color = tint
        native.roughness = source.roughness if float(edit.get("roughness", -1.0)) < 0.0 else float(edit["roughness"])
        native.metallic = source.metallic if float(edit.get("metallic", -1.0)) < 0.0 else float(edit["metallic"])
        if source.emission_enabled:
            native.emission = source.emission if c.is_empty() else Color.html(c)


# B09's authored PBR atlas has eight uniform cells (4 x 2). Older saves tint the
# two enamel cells in row zero; zones repaint whole cells, including the lit ones.
# Rebuild only the edited profile material (no shared asset mutation).
static func _apply_enamel_atlas(native: StandardMaterial3D, source: StandardMaterial3D,
        edit: Dictionary, cells: Array = [], zoned: Dictionary = {}) -> void:
    var colors: Dictionary = {}
    var lights: Dictionary = {}
    var finishes: Dictionary = {}
    for i in range(8):
        var own: Dictionary = zoned.get(cells[i], {}) if i < cells.size() else {}
        var old: Dictionary = edit if i < 2 and not hides_underlay(own) else {}
        var c := str(own.get("color", ""))
        if not c.is_empty():
            colors[i] = Color.html(c)
            lights[i] = Color.html(c)
        elif not str(old.get("color", "")).is_empty():
            colors[i] = [Color.html(str(old["color"]))]
        var finish: Dictionary = _over(old, own)
        var pair := Vector2(float(finish.get("roughness", -1.0)), float(finish.get("metallic", -1.0)))
        if pair.x >= 0.0 or pair.y >= 0.0:
            finishes[i] = pair
    native.albedo_texture = _fill_cells(source.albedo_texture, colors,
        func(old: Color, value: Variant) -> Color:
            if value is Color:
                return Color(value, old.a)
            var tint: Color = value[0]
            return Color(old.r * tint.r, old.g * tint.g, old.b * tint.b, old.a))
    # Unlit cells stay black: only a cell that already glows takes the new light colour.
    native.emission_texture = _fill_cells(source.emission_texture, lights,
        func(old: Color, value: Color) -> Color:
            var power := maxf(old.r, maxf(old.g, old.b))
            return Color(value.r * power, value.g * power, value.b * power, old.a))
    # The original glTF MR image uses G=roughness, B=metallic.
    # Preserve the original shader channel selectors and scalar multipliers.
    var surface := _fill_cells(source.roughness_texture, finishes,
        func(old: Color, value: Vector2) -> Color:
            if value.x >= 0.0:
                old.g = clampf(value.x / maxf(source.roughness, 0.001), 0.0, 1.0)
            if value.y >= 0.0:
                old.b = clampf(value.y / maxf(source.metallic, 0.001), 0.0, 1.0)
            return old)
    native.roughness_texture = surface
    native.metallic_texture = source.metallic_texture if finishes.is_empty() else surface


## 4×2の升目の絵のうち、values にある升だけを塗り直した複製。変更が無ければ元の絵。
static func _fill_cells(texture: Texture2D, values: Dictionary, paint: Callable) -> Texture2D:
    if texture == null or values.is_empty():
        return texture
    var image := texture.get_image()
    if image == null:
        return texture
    if image.is_compressed():
        image.decompress()
    var cell := Vector2i(image.get_width() / 4, image.get_height() / 2)
    for i: int in values:
        var origin := Vector2i(i % 4, i / 4) * cell
        image.fill_rect(Rect2i(origin, cell), paint.call(image.get_pixelv(origin + cell / 2), values[i]))
    image.generate_mipmaps()
    return ImageTexture.create_from_image(image)


# R24 uses per-surface flat armor shaders rather than the palette shader.
# Preserve the original shared shader material; duplicate only painted surfaces.
static func _r24_surface_key(mesh: MeshInstance3D, surface: int) -> String:
    var labels: Array = mesh.get_meta("sera_r24_material_ids", [])
    return "torso/C/%s/%s" % [str(mesh.get_meta("sera_paint_region_id", mesh.name)), str(labels[surface])]

static func _apply_r24_surfaces(mesh: MeshInstance3D, settings: Dictionary) -> void:
    var bases: Array = mesh.get_meta("sera_r24_base_surfaces", [])
    var labels: Array = mesh.get_meta("sera_r24_material_ids", [])
    var zoned: Dictionary = zone_edits("torso", "C", settings)
    for surface in range(mini(bases.size(), labels.size())):
        var base := bases[surface] as ShaderMaterial
        if base == null:
            continue
        var edit: Dictionary = settings.get(_r24_surface_key(mesh, surface), {})
        if not zoned.is_empty():
            edit = _over(edit, zoned.get(Zones.surface_zone(
                "C", str(labels[surface]), base.get_shader_parameter("tint")), {}))
        if edit.is_empty():
            mesh.set_surface_override_material(surface, base)
            continue
        var local := base.duplicate() as ShaderMaterial
        var c: String = str(edit.get("color", ""))
        var tint: Color = base.get_shader_parameter("tint")
        if not c.is_empty():
            var alpha: float = tint.a
            tint = Color.html(c)
            tint.a = alpha
        local.set_shader_parameter("tint", tint)
        var rough: float = float(edit.get("roughness", -1.0))
        var metal: float = float(edit.get("metallic", -1.0))
        local.set_shader_parameter("rough", base.get_shader_parameter("rough") if rough < 0.0 else rough)
        local.set_shader_parameter("metal", base.get_shader_parameter("metal") if metal < 0.0 else metal)
        mesh.set_surface_override_material(surface, local)
