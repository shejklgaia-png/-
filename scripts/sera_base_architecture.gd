extends RefCounted
const StaticBake = preload("res://scripts/sera_static_bake.gd")
const BaseClutter = preload("res://scripts/sera_base_clutter.gd")
const BasePolish = preload("res://scripts/sera_base_reference_polish.gd")
const BaseSilhouette = preload("res://scripts/sera_base_silhouette_refinement.gd")
const BaseFinish = preload("res://scripts/sera_base_functional_finish.gd")
const BaseNightFacade = preload("res://scripts/sera_base_night_facade.gd")
const BaseStructuralMass = preload("res://scripts/sera_base_structural_mass.gd")
const BaseRoofIdentity = preload("res://scripts/sera_base_roof_identity.gd")
const BaseFreshDesign = preload("res://scripts/sera_base_fresh_design.gd")
const BaseFacilityMotion = preload("res://scripts/sera_base_facility_motion.gd")
const BaseFacilityVfx = preload("res://scripts/sera_base_facility_vfx.gd")
const ACTIVE_BASE_MODEL: String = "FRESH_20261122"
# The command bunker postdates the FRESH prototype (#1007, #1010–16,
# #1033). Its entrance, hatch slots and animated roof are one assembly.
const NEXUS_EXTERIOR_DESIGN := "NEXUS_COMMAND_BUNKER_20261124"
const NEXUS_SHUTTER_WIDTH: float = 1.96
const NEXUS_SHUTTER_ROW_PITCH: float = 0.504
const NEXUS_SHUTTER_FIRST_Y: float = 0.642
const NEXUS_SHUTTER_STORE_Y: float = 3.34
const NEXUS_SHUTTER_TRAVEL: float = 2.75
const NEXUS_SHUTTER_STACK_DEPTH: float = 0.20
const BasePolygon = preload("res://scripts/sera_base_polygon_meshes.gd")
const WEATHERED_STEEL_PATH: String = "res://assets/base/industrial_steel_grunge.svg"
const WEATHERED_CANVAS_PATH: String = "res://assets/base/aged_canvas_weave.svg"
const WEATHERED_ARMOR_PATH: String = "res://assets/base/industrial_armor_chipped.svg"
const WEATHERED_OXIDE_PATH: String = "res://assets/base/industrial_oxidized_metal.svg"
## Industrial reference rebuild for the eight individually modelled base structures.
## Batched opaque meshes keep a dense kit-bashed silhouette on Android GL.
const COLORS = {
    "dark": "#202934", "void": "#121d27", "armor": "#53616f",
    "armor_light": "#72808c", "slate": "#3b4a59", "edge": "#84909a",
    "trim": "#303e4c", "crate": "#5a6573", "rubber": "#242b31",
    "gold": "#a98448", "caution": "#c4a35f", "cloth": "#68685f",
    "rust": "#785644", "blue": "#357d95", "blue_light": "#81d6ed",
    "lab_cyan": "#b6eeff",
    "amber": "#dd8647", "amber_light": "#ffc18b", "glass": "#276076",
    # Separate emissive materials for the generator cavity and terminal LCD.
    # Their opacity and correct depth test preserve the physical vent masks.
    "generator_emitter": "#a7eaff", "terminal_monitor": "#449fc9",
    "white": "#b3c1c8"
}

# Every facility's main entrance / operating face is on local +Z.
# The camera sees the yard from horizontal azimuth ~37.67 deg. Face the
# camera FIRST so all eight entrances are readable, then apply a restrained
# yaw toward the SCREEN center (not toward the world-space plaza center).
# Screen-left sites use yaw > 37.67; screen-right sites yaw < 37.67.
# NEXUS/LABO remain nearly frontal. All eight yaw values are deliberately
# different. Models, pads, light posts and rotor use the same per-site yaw;
# props keep their own separate deterministic rotation pivots.
const BODY_YAW_DEGREES = {
    "NEXUS": 33.0, "LABO": 44.0, "SMELTER": 60.0,
    "RECYCLER": 16.0, "STORAGE": 63.0, "GENERATOR": 12.0,
    "SCRAP_COLLECTOR": 56.0, "BUILD_TERMINAL": 20.0,
}

static func facility_yaw_radians(key: String) -> float:
    return deg_to_rad(float(BODY_YAW_DEGREES.get(key, 0.0)))

class Batch:
    var host: Node3D
    var entries: Dictionary = {}
    var features: Array[String] = []
    var yaw: float = 0.0
    var pivot: Vector3 = Vector3.ZERO
    # Optional per-salvage uniform scale; equipment models stay at 1x.
    var detail_scale: float = 1.0
    # Seven outdoor machines use rectangular, sharp 90-degree mesh edges.
    # The NEXUS command bunker deliberately retains shaped bevels.
    var hard_edges: bool = false
    # Only selected machine features record their existing batched instance slots.
    var motion_names: Array = []
    var motion_indices: Dictionary = {}
    # Architectural solid mask; FX is built later in separate nodes.
    var outline_enabled: bool = false
    var outline_entries: Array[Dictionary] = []
    # Opt in only from known architectural/worksite builders. All other
    # shared Batch users preserve their original construction behavior.
    var bake_render_model: bool = false
    # Set only on the outdoor scene. Source models for close-ups keep
    # their authored detail. Never remove slots from an assembled batch.
    var outdoor: bool = false
    var yard_detail: bool = false
    var rod_sides: int = 8

    func _init(node: Node3D) -> void:
        host = node

    func _put(feature: String, kind: String, tint: String, basis: Basis,
            at: Vector3) -> void:
        var resolved_kind: String = kind
        # Structural bevels and thin rods stay rectilinear, while true
        # machine shapes (gears, hollow chutes, canvas, stacks and hoods)
        # keep their generated triangle topology instead of cube fallbacks.
        if hard_edges and kind in ["bevel", "tube"]:
            resolved_kind = "cube"
        if outdoor:
            var dimensions := basis.get_scale().abs() * detail_scale
            var face := maxf(dimensions.x * dimensions.z,
                maxf(dimensions.y * dimensions.z, dimensions.y * dimensions.x))
            var moving := motion_names.has(feature)
            # Keep complete animation groups and their original slot order.
            # Omit secondary yard fittings before allocating a material,
            # outline index, or motion reference. Sizes are in square metres.
            if not moving:
                if not outline_enabled:
                    if face < (0.074 if host.name == "SalvageMeshes" else 0.155):
                        return
                elif feature in ["FreshFootAnchor", "FreshCollectorConveyorAxleCap",
                        "LabPrintMountBolt", "CollectorCraneBearingFastener",
                        "FreshStoragePalletStop", "FreshSmelterGrateMount"]:
                    return
            # Keep large edge breaks at the entrance; small cases use the
            # same bounds with a flat lid. Preserve bucket keys for motion.
            if resolved_kind in ["cargo_case", "tray", "deck"] or (
                    resolved_kind in ["bevel", "nexus_shallow_bevel"] and dimensions[dimensions.max_axis_index()] < 2.2):
                resolved_kind = "cube"
            if not moving and resolved_kind == "cube" and basis.y.normalized().y > 0.9999:
                if dimensions.y < 0.06 and dimensions.y < minf(dimensions.x,dimensions.z) * 0.45:
                    resolved_kind = "lid"
                else:
                    resolved_kind = "shell"
        var key: String = resolved_kind + "|" + tint
        if not entries.has(key):
            entries[key] = []
        # A whole 3D subassembly rotates about its own pivot, including boxes,
        # angled rods, rings and multilayer crates; batching remains intact.
        var spin := Basis(Vector3.UP, yaw)
        var moved: Vector3 = pivot + spin * ((at - pivot) * detail_scale)
        var pose := Transform3D(
            spin * basis.scaled_local(Vector3.ONE * detail_scale), moved)
        (entries[key] as Array).append(pose)
        if outline_enabled and tint not in [
                "blue_light", "lab_cyan", "amber_light", "amber", "glass",
                "generator_emitter", "terminal_monitor"]:
            outline_entries.append({
                "feature": feature, "tint": tint, "pose": pose,
                "bucket": key, "index": (entries[key] as Array).size() - 1})
        if motion_names.has(feature):
            if not motion_indices.has(feature):
                motion_indices[feature] = []
            (motion_indices[feature] as Array).append({
                "bucket": key, "index": (entries[key] as Array).size() - 1})
        if not features.has(feature):
            features.append(feature)

    func poly(feature: String, kind: String, at: Vector3,
            size: Vector3, tint: String = "armor",
            yaw: float = 0.0) -> void:
        _put(feature, kind, tint,
            Basis(Vector3.UP, yaw).scaled_local(size), at)

    func poly_tilt(feature: String, kind: String, at: Vector3,
            size: Vector3, tint: String,
            angles: Vector3) -> void:
        _put(feature, kind, tint,
            Basis.from_euler(angles).scaled_local(size), at)

    func box(feature: String, at: Vector3, size: Vector3, tint: String = "armor",
            yaw: float = 0.0) -> void:
        _put(feature, "cube", tint, Basis(Vector3.UP, yaw).scaled_local(size), at)

    # True pitched/rolled steel plates, reusing the cube MultiMesh and
    # existing opaque materials: no per-panel nodes or additional draw groups.
    func box_tilt(feature: String, at: Vector3, size: Vector3,
            tint: String = "armor", angles: Vector3 = Vector3.ZERO) -> void:
        _put(feature, "cube", tint,
            Basis.from_euler(angles).scaled_local(size), at)

    func rod(feature: String, start: Vector3, finish: Vector3, diameter: float,
            tint: String = "trim") -> void:
        var direction: Vector3 = finish - start
        if direction.length_squared() < 0.000001:
            return
        var basis := Basis(Quaternion(Vector3.UP, direction.normalized()))
        basis = basis.scaled_local(Vector3(diameter, direction.length(), diameter))
        _put(feature, "tube", tint, basis, (start + finish) * 0.5)

    func ring(feature: String, center: Vector3, radius: float,
            tint: String, axis: String = "y") -> void:
        # Eight straight segments: an angular, physically readable machine rim.
        var segments: int = 4 if hard_edges else 8
        for index in range(segments):
            var a: float = TAU * float(index) / float(segments)
            var b: float = TAU * float(index + 1) / float(segments)
            if axis == "z":
                rod(feature, center + Vector3(cos(a) * radius, sin(a) * radius, 0),
                    center + Vector3(cos(b) * radius, sin(b) * radius, 0), 0.065, tint)
            else:
                rod(feature, center + Vector3(cos(a) * radius, 0, sin(a) * radius),
                    center + Vector3(cos(b) * radius, 0, sin(b) * radius), 0.065, tint)

    func crate(at: Vector3, size: Vector3, index: int = 0) -> void:
        poly("CargoBody", "bevel", at, size, "crate" if index % 3 else "slate")
        box("CargoLid", at + Vector3(0, size.y * 0.51, 0),
            Vector3(size.x * 1.03, 0.07, size.z * 1.03), "armor_light")
        for s in [-1.0, 1.0]:
            box("CargoCornerRail", at + Vector3(s * size.x * 0.44, 0,
                size.z * 0.51), Vector3(0.08, size.y, 0.06), "trim")
            box("CargoHandle", at + Vector3(s * size.x * 0.25, size.y * 0.05,
                size.z * 0.51), Vector3(0.13, 0.07, 0.05), "gold")
        box("CargoTopRib", at + Vector3(0, size.y * 0.54, 0),
            Vector3(0.08, 0.035, size.z), "edge")

    func restore_baked_layout(path: String) -> bool:
        var raw: Variant = StaticBake.load_data(path)
        if not raw is Dictionary:
            return false
        if not (raw.get("entries") is Dictionary and raw.get("features") is Array
                and raw.get("outline") is Array and raw.get("motion") is Dictionary):
            return false
        var baked_entries: Dictionary = raw["entries"]
        if baked_entries.is_empty():
            return false
        # Preserve bucket and instance ordering, including the animated slots.
        for bucket in baked_entries:
            if not baked_entries[bucket] is Array:
                return false
            for pose in baked_entries[bucket]:
                if not pose is Transform3D:
                    return false
        for feature in raw["motion"]:
            if not raw["motion"][feature] is Array:
                return false
            for slot in raw["motion"][feature]:
                if not slot is Dictionary:
                    return false
                var bucket: String = str(slot.get("bucket", ""))
                var index: int = int(slot.get("index", -1))
                if not baked_entries.has(bucket) or index < 0 or index >= baked_entries[bucket].size():
                    return false
        entries = baked_entries
        features.assign(raw["features"])
        outline_entries.assign(raw["outline"])
        motion_indices = raw["motion"]
        return true

    func save_baked_layout(path: String) -> void:
        StaticBake.save_data(path, {"entries": entries, "features": features,
            "outline": outline_entries, "motion": motion_indices})

    func _render_bake_path() -> String:
        if not bake_render_model or not host.is_inside_tree() or host.get_child_count() != 0:
            return ""
        var count: int = 0
        for poses in entries.values():
            count += poses.size()
        # Tiny components are cheaper to construct than to read from disk.
        if count < 48:
            return ""
        var textures := [WEATHERED_STEEL_PATH, WEATHERED_CANVAS_PATH, WEATHERED_ARMOR_PATH, WEATHERED_OXIDE_PATH]
        for texture in textures:
            if not ResourceLoader.exists(texture):
                return ""
        var dependencies: Array = ["res://scripts/sera_base_architecture.gd",
            "res://scripts/sera_base_polygon_meshes.gd"]
        dependencies.append_array(textures)
        var slot := "model" + str(host.get_path()).sha256_text().substr(0,24)
        return StaticBake.cache_path(slot, dependencies,
            [String(host.name), entries, outline_entries, motion_indices, features, motion_names, outdoor, yard_detail, rod_sides])

    func _restore_render_bake(path: String) -> bool:
        var baked := StaticBake.load_scene(path, String(host.name))
        if baked == null:
            return false
        var meshes: Dictionary = {}
        # Check bucket names and instance counts before attaching any draw.
        for key in entries:
            var names: PackedStringArray = String(key).split("|")
            var draw := baked.get_node_or_null("Architectural_" + names[0] + "_" + names[1]) as MultiMeshInstance3D
            if draw == null or draw.multimesh == null or draw.multimesh.instance_count != entries[key].size():
                baked.free()
                return false
            meshes[key] = draw.multimesh
        if meshes.size() != baked.get_child_count():
            baked.free()
            return false
        for child in baked.get_children():
            baked.remove_child(child)
            host.add_child(child)
        baked.free()
        if not outline_entries.is_empty():
            host.set_meta("sera_outline_role", "facility")
        _bind_output_metadata(meshes)
        return true

    func _save_render_bake(path: String) -> void:
        if path.is_empty():
            return
        # Motion state is never stored. Reconstruct the runtime resource
        # references from the newly loaded MultiMeshes and original slot map.
        var had_motion: bool = host.has_meta("motion_entries")
        var live: Variant = host.get_meta("motion_entries") if had_motion else null
        if had_motion:
            host.remove_meta("motion_entries")
        StaticBake.save_scene(path, host)
        if had_motion:
            host.set_meta("motion_entries", live)

    func flush(budget: Variant = null) -> void:
        var render_bake_path := _render_bake_path()
        if _restore_render_bake(render_bake_path):
            return
        # Optional images are only usable once Godot's imported cache exists.
        var steel_texture: Texture2D = null
        var canvas_texture: Texture2D = null
        if ResourceLoader.exists(WEATHERED_STEEL_PATH):
            steel_texture = load(WEATHERED_STEEL_PATH) as Texture2D
        if ResourceLoader.exists(WEATHERED_CANVAS_PATH):
            canvas_texture = load(WEATHERED_CANVAS_PATH) as Texture2D
        var armor_texture: Texture2D = null
        var oxide_texture: Texture2D = null
        if ResourceLoader.exists(WEATHERED_ARMOR_PATH):
            armor_texture = load(WEATHERED_ARMOR_PATH) as Texture2D
        if ResourceLoader.exists(WEATHERED_OXIDE_PATH):
            oxide_texture = load(WEATHERED_OXIDE_PATH) as Texture2D
        var keys: Array = entries.keys()
        keys.sort()
        var polygon_meshes: Dictionary = {}
        var motion_multimeshes: Dictionary = {}
        # RGB12 per-instance roles replace every extra edge/crease batch.
        # Retain the ORIGINAL facility-vs-clutter per-instance classification.
        var selected_by_bucket: Dictionary = {}
        if not outline_entries.is_empty():
            host.set_meta("sera_outline_role", "facility")
        for raw_entry in outline_entries:
            var selected: Dictionary = raw_entry
            var bucket: String = str(selected["bucket"])
            if not selected_by_bucket.has(bucket):
                selected_by_bucket[bucket] = []
            (selected_by_bucket[bucket] as Array).append(selected)
        for key_variant in keys:
            if budget != null:
                await budget.checkpoint("architecture bucket")
            var key: String = str(key_variant)
            var names: PackedStringArray = key.split("|")
            var geometry: String = names[0]
            var tint: String = names[1]
            var poses: Array = entries[key]
            var mesh: Mesh
            if polygon_meshes.has(geometry):
                mesh = polygon_meshes[geometry]
            elif outdoor and geometry in ["shell","lid","face","rear"]:
                mesh = BasePolygon.box_faces(geometry)
            elif outdoor and geometry == "louver":
                mesh = BasePolygon.make("base_louver")
            elif outdoor and geometry == "octagonal_slew":
                mesh = BasePolygon.make("base_pin")
            elif outdoor and geometry == "drum":
                mesh = BasePolygon.make("base_hub")
            elif outdoor and geometry == "gear":
                mesh = BasePolygon.make("base_gear")
            elif outdoor and geometry == "vent_stack":
                mesh = BasePolygon.make("base_stack")
            elif outdoor and geometry == "tube":
                mesh = BasePolygon.yard_rod(5)
            elif yard_detail and geometry == "tube":
                mesh = BasePolygon.yard_rod(rod_sides)
            elif geometry == "tube":
                var cylinder := CylinderMesh.new()
                cylinder.height = 1.0
                cylinder.top_radius = 0.5
                cylinder.bottom_radius = 0.5
                cylinder.radial_segments = rod_sides
                mesh = cylinder
            elif geometry == "cube":
                var cube := BoxMesh.new()
                cube.size = Vector3.ONE
                mesh = cube
            elif yard_detail and geometry == "gear":
                mesh = BasePolygon.make("yard_gear")
            elif yard_detail and geometry == "drum":
                mesh = BasePolygon.make("yard_drum")
            elif yard_detail and geometry == "vent_stack":
                mesh = BasePolygon.make("yard_vent")
            else:
                mesh = BasePolygon.make(geometry)
            if mesh == null:
                push_error("Unknown BASE geometry: " + geometry)
                continue
            polygon_meshes[geometry] = mesh
            var multi := MultiMesh.new()
            multi.transform_format = MultiMesh.TRANSFORM_3D
            multi.mesh = mesh
            # A single batched draw may mix large machine pieces and small
            # clutter; per-instance role flags keep their line widths distinct.
            multi.use_custom_data = true
            multi.instance_count = poses.size()
            var facility_indices: Dictionary = {}
            for record in selected_by_bucket.get(key, []):
                facility_indices[int(record["index"])] = true
            if not motion_indices.is_empty():
                motion_multimeshes[key] = multi
            for i in range(poses.size()):
                if budget != null and (not yard_detail or i % 16 == 0):
                    await budget.checkpoint("architecture instance")
                var pose: Transform3D = poses[i]
                multi.set_instance_transform(i, pose)
                # Only narrow WHITE architectural strips get protected ID
                # role 7. Large white panels keep ordinary black outlines.
                # This per-instance encoding adds no separate draw batch.
                var width: float = pose.basis.x.length()
                var height: float = pose.basis.y.length()
                var depth: float = pose.basis.z.length()
                var skinny: int = (int(width < 0.23) +
                    int(height < 0.23) + int(depth < 0.23))
                var is_white_light_line: bool = (tint == "white" and
                    skinny >= 2 and maxf(width, maxf(height, depth)) >= 0.30)
                multi.set_instance_custom_data(i, Color(
                    0.875 if is_white_light_line else (
                        0.25 if facility_indices.has(i) else 0.375),
                    0.0, 0.0, 1.0))
                # Clutter RGB-ID role=3 is resolved by the common pass.
            # LABO's articulated arm and single payload move between material
            # batches' original rest-pose bounds. Keep the full local work
            # envelope visible, including the shared outline pass.
            if motion_names.has("LabArmLinkA"):
                multi.custom_aabb = AABB(Vector3(-5.0, 0.0, -5.0),
                    Vector3(10.0, 6.2, 10.0)).merge(multi.get_aabb())
            elif motion_names.has("NexusDishReflector"):
                # Only animated buckets need conservative swept bounds.
                for records in motion_indices.values():
                    for slot in records:
                        if str(slot["bucket"]) == key:
                            multi.custom_aabb = multi.get_aabb().grow(1.6)
                            break
            var surface := StandardMaterial3D.new()
            # Texture audit: the industrial steel/armor/oxide SVGs have
            # near-white substrates, not black pixels. The BASE NEXUS front
            # instead multiplies the old near-black "dark"/"void"/"trim"
            # swatches by face/vertex shading, crushing whole wall sections.
            # Restore a readable blue-grey range only on the NEXUS exterior.
            var surface_tint: Color = Color(COLORS[tint])
            if host.name == "NexusArchitecture":
                match tint:
                    "dark":
                        surface_tint = Color("#384a59")
                    "void":
                        surface_tint = Color("#2b3c4a")
                    "trim":
                        surface_tint = Color("#405363")
                    "rubber":
                        surface_tint = Color("#30414e")
            surface.albedo_color = surface_tint
            # Only generated polygons contain valid authored vertex colors.
            # Primitive cube/tube meshes lack that channel (reads as black
            # when vertex_color_use_as_albedo is forced on). BASE NEXUS
            # previously multiplied its tint + texture by additional vertex
            # paint; disable that extra darkening only on this building.
            var has_vertex_colors: bool = (
                geometry not in ["cube", "tube", "shell", "lid", "face", "rear"])
            # All authored BASE buildings must receive their real local lamps.
            # Their procedural vertex tones can otherwise multiply near-black.
            var authored_facility: bool = host.name in [
                "NexusArchitecture", "IndustrialModel"]
            surface.vertex_color_use_as_albedo = (
                has_vertex_colors and not authored_facility)
            surface.metallic = 0.31 if tint != "cloth" else 0.0
            surface.roughness = 0.75 if tint != "glass" else 0.46
            # Damp oxidized mechanics and aged painted plates read as rough,
            # not bright plastic. Machine screens and emissive bars stay crisp.
            if tint in ["rust", "gold"]:
                surface.roughness = 0.87
                surface.metallic = 0.24
            elif tint in ["armor", "armor_light", "slate", "crate"]:
                surface.roughness = 0.82
            if tint == "cloth":
                surface.albedo_texture = canvas_texture
            elif tint not in [
                    "glass", "blue_light", "lab_cyan", "amber_light", "amber",
                    "generator_emitter", "terminal_monitor"]:
                # Preserve the legacy weathered steel fallback during fresh
                # editor / Android imports; all surface variants share batches.
                surface.albedo_texture = steel_texture
                if tint in ["armor", "armor_light", "slate", "crate"] and armor_texture != null:
                    surface.albedo_texture = armor_texture
                elif tint in ["rust", "gold"] and oxide_texture != null:
                    surface.albedo_texture = oxide_texture
                # Group-specific crop offsets avoid identical weathering on
                # neighboring painted pieces without per-instance draw calls.
                var variation: int = [
                    "armor", "armor_light", "slate", "crate",
                    "rust", "gold", "trim", "edge"
                ].find(tint)
                if variation >= 0:
                    surface.uv1_offset = Vector3(
                        float(variation % 4) * 0.18,
                        float(variation / 4) * 0.27, 0.0)
            if tint in ["blue_light", "lab_cyan", "amber_light", "amber",
                    "generator_emitter", "terminal_monitor"]:
                # Emitters are self-luminous, not lights reacting to nearby
                # spotlights. Keep a stable sharp core from the first frame.
                surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
                surface.emission_enabled = true
                surface.emission = Color(COLORS[tint])
                if tint == "lab_cyan":
                    # Distinct LABO-only clean luminous line, readable at
                    # the BASE overhead camera without increasing real lights.
                    surface.emission_energy_multiplier = 4.0
                elif tint == "generator_emitter":
                    surface.emission_energy_multiplier = 6.0
                elif tint == "terminal_monitor":
                    surface.emission_energy_multiplier = 2.85
                else:
                    surface.emission_energy_multiplier = (
                        1.75 if tint == "amber" else 2.30)
            var draw := MultiMeshInstance3D.new()
            draw.name = "Architectural_" + geometry + "_" + tint
            draw.multimesh = multi
            draw.material_override = surface
            draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            draw.set_meta("sera_outline_instanced_roles", true)
            if host.name in ["NexusArchitecture", "IndustrialModel"]:
                # The common character shader uses render_mode unshaded and
                # ignores SpotLight3D. Retain built-in physically lit material
                # for all outdoor equipment to show the actual work lamps.
                draw.set_meta("sera_preserve_authored_material", true)
                if host.name == "NexusArchitecture":
                    draw.set_meta("sera_base_authored_material", surface)
                    draw.set_meta("sera_base_material_tint", tint)
                    draw.set_meta("sera_base_has_vertex_color", has_vertex_colors)
            if host.name == "NexusArchitecture":
                # Per-material bright-face floor without touching SERA,
                # boss, GRID or other BASE facility shading.
                draw.set_meta("sera_scene_min_brightness", 0.82)
            if tint in ["blue_light", "lab_cyan", "amber_light", "amber",
                    "generator_emitter", "terminal_monitor"]:
                # Emissive visual details can occlude opaque contours, but
                # must never receive ink themselves.
                draw.set_meta("sera_outline_occluder_only", true)
                # Use protected ID role 7 (depth-resolved but no ink).
                # Otherwise the black 4px facility outline grows ONTO
                # narrow emitter slots, making their core appear crushed.
                draw.set_meta("sera_outline_emissive_protect", true)
            host.add_child(draw)
            # No second geometric contour pass or draw nodes are produced.
        _bind_output_metadata(motion_multimeshes)
        _save_render_bake(render_bake_path)

    func _bind_output_metadata(motion_multimeshes: Dictionary) -> void:
        host.set_meta("unique_model_features", features.duplicate())
        if not outline_entries.is_empty():
            host.set_meta("outline_solid_entries", outline_entries.duplicate())
        if not motion_indices.is_empty():
            var motion_entries: Dictionary = {}
            for feature_variant in motion_indices.keys():
                var feature: String = str(feature_variant)
                var recorded: Array = []
                for slot_variant in motion_indices[feature]:
                    var slot: Dictionary = slot_variant
                    var mesh: MultiMesh = motion_multimeshes.get(
                        str(slot["bucket"])) as MultiMesh
                    if mesh == null:
                        continue
                    var instance_index: int = int(slot["index"])
                    var animated_record: Dictionary = {
                        "mesh": mesh, "index": instance_index,
                        "bind": mesh.get_instance_transform(instance_index)}
                    # The animated MultiMesh is also the ID pass source.
                    recorded.append(animated_record)
                motion_entries[feature] = recorded
            host.set_meta("motion_entries", motion_entries)

# Small local point lights are tied to the physical machines, not screen UI.
# Unshadowed lights avoid costly extra passes on mobile GL Compatibility.
static func _light(parent: Node3D, label: String, at: Vector3,
        tint: String, power: float, reach: float) -> void:
    var lamp := OmniLight3D.new()
    lamp.name = label
    var yaw: float = float(parent.get_meta("body_yaw", 0.0))
    lamp.position = Basis(Vector3.UP, yaw) * (at * float(parent.get_meta("visual_model_scale", 1.0)))
    lamp.light_color = Color(tint)
    lamp.light_energy = power
    lamp.omni_range = reach * float(parent.get_meta("visual_model_scale", 1.0))
    lamp.shadow_enabled = false
    parent.add_child(lamp)

static func _facade(g: Batch, half_width: float, height: float,
        depth: float) -> void:
    for side in [-1.0, 1.0]:
        g.box("FacadePillars", Vector3(side * half_width, height * 0.5, depth),
            Vector3(0.19, height, 0.24), "trim")
        for row in range(3):
            g.box("WallArmorBands", Vector3(side * (half_width - 0.17),
                0.72 + float(row) * 1.0, depth), Vector3(0.10, 0.12, 0.24), "edge")

static func _facility_bake_path(key: String) -> String:
    return StaticBake.cache_path("facility" + key.to_lower().replace("_", "-"), [
        "res://scripts/sera_base_architecture.gd", "res://scripts/sera_base_clutter.gd",
        "res://scripts/sera_base_fresh_design.gd", "res://scripts/sera_base_junk_geometry.gd",
        "res://scripts/sera_base_pile_models.gd", "res://scripts/sera_base_reference_polish.gd",
        "res://scripts/sera_base_silhouette_refinement.gd", "res://scripts/sera_base_functional_finish.gd",
        "res://scripts/sera_base_night_facade.gd", "res://scripts/sera_base_structural_mass.gd",
        "res://scripts/sera_base_roof_identity.gd", "res://scripts/sera_base_facility_motion.gd",
        "res://scripts/sera_base_labo_print_arms.gd", "res://scripts/sera_base_collector_crane.gd",
        "res://scripts/sera_base_collector_conveyor.gd"], [key, BaseClutter.props_for(key)], ".bin")

# Archive requests omit yard dressing before it is appended to mixed MultiMesh
# buckets. Keep ordinary BASE bake/cache and visual paths unchanged.
static func build_nexus(parent: Node3D, budget: Variant = null,
        include_clutter: bool = true) -> void:
    var node := Node3D.new()
    node.name = "NexusArchitecture"
    parent.add_child(node)
    var g := Batch.new(node)
    g.bake_render_model = include_clutter
    g.outdoor = include_clutter
    g.yard_detail = include_clutter
    g.yaw = facility_yaw_radians("NEXUS")
    g.motion_names = BaseFacilityMotion.MOTION_FEATURES["NEXUS"].duplicate()
    g.motion_names.append_array(["NexusBlastDoor", "NexusBlastShutterSlat"])
    g.outline_enabled = true
    # Broaden the hub silhouette without enlarging the surrounding clutter.
    g.detail_scale = 1.14
    node.set_meta("visual_model_scale", g.detail_scale)
    node.set_meta("body_yaw", g.yaw)
    node.set_meta("base_design", NEXUS_EXTERIOR_DESIGN)
    node.set_meta("nexus_shutter_width", NEXUS_SHUTTER_WIDTH)
    node.set_meta("nexus_shutter_geometry", {
        "first_y": NEXUS_SHUTTER_FIRST_Y, "pitch": NEXUS_SHUTTER_ROW_PITCH,
        "store_y": NEXUS_SHUTTER_STORE_Y, "travel": NEXUS_SHUTTER_TRAVEL,
        "stack_depth": NEXUS_SHUTTER_STACK_DEPTH})
    var bake_path := _facility_bake_path("NEXUS") if include_clutter else ""
    if not include_clutter or not g.restore_baked_layout(bake_path):
        _nexus_command_bunker(g)
        if include_clutter:
            g.detail_scale = 1.0
            g.outline_enabled = false
            BaseClutter.decorate(g, "NEXUS")
        if include_clutter:
            g.save_baked_layout(bake_path)
    if budget != null:
        await g.flush(budget)
    else:
        g.flush()
    _build_nexus_entry_light(node)
    var exterior_motion := BaseFacilityMotion.new()
    exterior_motion.bind_to(node, "NEXUS")
    # A narrow shutter-gap fixture replaces the old exterior floodlight.
    if include_clutter:
        var exterior_vfx := BaseFacilityVfx.new()
        exterior_vfx.setup(node, "NEXUS")


# A physical, softly illuminated surface behind the rolling blast shutter.
static func _build_nexus_entry_light(node: Node3D) -> void:
    var glow := MeshInstance3D.new()
    glow.name = "NexusEntryLight"
    var slab := BoxMesh.new()
    slab.size = Vector3(NEXUS_SHUTTER_WIDTH, 2.44, 0.025)
    glow.mesh = slab
    var material := StandardMaterial3D.new()
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    material.albedo_color = Color("#dce4e8")
    glow.material_override = material
    glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    glow.set_meta("sera_preserve_authored_material", true)
    glow.set_meta("sera_outline_occluder_only", true)
    glow.set_meta("sera_outline_emissive_protect", true)
    var yaw := float(node.get_meta("body_yaw", 0.0))
    var factor := float(node.get_meta("visual_model_scale", 1.0))
    glow.position = Basis(Vector3.UP, yaw) * (Vector3(0, 1.65, 2.54) * factor)
    glow.rotation.y = yaw
    glow.scale = Vector3.ONE * factor
    node.add_child(glow)

static func _nexus_command_bunker(g: Batch) -> void:
    # All dimensions are in the established pre-scale local space. +Z is
    # the public entrance. The existing 1.14 scale and yaw remain unchanged.
    # Split the shell so the central gate is genuinely recessed, rather than
    # a decorative door glued onto the face of a solid building.
    g.poly("NexusArmoredRearCore", "bevel", Vector3(0, 2.20, -0.87),
        Vector3(5.68, 3.60, 3.30), "armor")
    g.poly("NexusFoundationSkirt", "bevel", Vector3(0, 0.51, -0.02),
        Vector3(5.80, 0.25, 5.00), "trim")
    for side in [-1.0, 1.0]:
        g.poly("NexusFrontStructuralWing", "bevel",
            Vector3(side * 2.04, 2.17, 1.65),
            Vector3(1.64, 3.55, 2.00), "armor")
        g.poly_tilt("NexusLoadBearingButtress", "bevel",
            Vector3(side * 2.70, 2.22, 2.37),
            Vector3(0.47, 3.55, 0.62), "slate",
            Vector3(0, 0, side * 0.08))
        g.poly("NexusButtressFoot", "bevel", Vector3(side * 2.66, 0.65, 2.39),
            Vector3(0.76, 0.46, 0.86), "trim")
        g.poly("NexusButtressShoulder", "nexus_shallow_bevel",
            Vector3(side * 2.60, 3.88, 2.24),
            Vector3(0.75, 0.42, 0.78), "armor_light")
        # Broad, mechanically plausible removable armor plates, not rivet noise.
        for row in range(2):
            var y: float = 1.30 + float(row) * 1.56
            g.poly("NexusFrontalArmorCassette", "bevel",
                Vector3(side * 1.96, y, 2.68),
                Vector3(0.99, 1.39, 0.28), "armor_light" if row == 1 else "armor")
            g.box("NexusArmorCassetteRetainer",
                Vector3(side * 1.96, y - 0.57, 2.84),
                Vector3(0.78, 0.12, 0.07), "trim")
        # Actual service/thermal grille and warning window on the outer flank.
        g.poly("NexusCoolingBayHousing", "bevel",
            Vector3(side * 2.92, 2.42, 0.15),
            Vector3(0.25, 1.45, 1.92), "trim")
        g.poly_tilt("NexusCoolingBayLouvers", "louver",
            Vector3(side * 3.06, 2.42, 0.15),
            Vector3(1.65, 1.18, 0.15), "slate",
            Vector3(0, side * PI * 0.5, 0))
        g.poly("NexusServiceAccessPanel", "bevel",
            Vector3(side * 2.93, 1.42, -1.54),
            Vector3(0.24, 1.62, 1.02), "armor_light")
        g.box("NexusServiceHandle",
            Vector3(side * 3.08, 1.46, -1.23),
            Vector3(0.09, 0.29, 0.15), "dark")
        g.box("NexusStatusWindowRecess",
            Vector3(side * 2.30, 2.52, 2.86),
            Vector3(0.38, 0.25, 0.10), "dark")
        g.box("NexusStatusWindow",
            Vector3(side * 2.30, 2.52, 2.925),
            Vector3(0.28, 0.12, 0.035), "amber_light")
    # Buffered maintenance stock, away from the public entrance.
    # Open-sided guide sleeve; the moving drawer never intersects a solid box.
    for side in [-1.0,1.0]:
        g.box("NexusSupplyGuide", Vector3(3.22, 0.80, -1.53+side*0.44),
            Vector3(0.56,0.17,0.10), "trim")
    g.box("NexusSupplySleeveRoof", Vector3(3.12,1.25,-1.53),
        Vector3(0.38,0.10,0.96), "dark")
    g.poly("NexusSupplyDrawer", "tray", Vector3(3.25, 0.77, -1.53),
        Vector3(0.61, 0.19, 0.76), "armor_light")
    g.poly("NexusSupplyCase", "cargo_case", Vector3(3.25, 1.02, -1.53),
        Vector3(0.42, 0.30, 0.58), "crate")
    # A hollow upper cassette stores five rigid sections behind the lintel.
    # The cassette's lower edge (2.98) clears the visible portal. Its roof
    # (3.68) is above every stored section (max 3.596), below the bunker roof.
    g.poly("NexusGateLoadBearingLintel", "nexus_shallow_bevel", Vector3(0, 3.58, 0.95),
        Vector3(2.74, 0.80, 1.55), "armor")
    g.box("NexusShutterCassetteFront", Vector3(0, 3.33, 3.08),
        Vector3(2.22, 0.70, 0.10), "slate")
    g.box("NexusShutterCassetteRoof", Vector3(0, 3.64, 2.43),
        Vector3(2.22, 0.08, 1.40), "armor")
    g.box("NexusShutterCassetteRear", Vector3(0, 3.33, 1.75),
        Vector3(2.22, 0.70, 0.08), "dark")
    for side in [-1.0, 1.0]:
        g.box("NexusShutterCassetteSide", Vector3(side * 1.07, 3.33, 2.43),
            Vector3(0.08, 0.70, 1.40), "trim")
    g.poly("NexusAirlockBackplate", "bevel", Vector3(0, 1.72, 2.39),
        Vector3(2.45, 2.72, 0.24), "dark")
    # Each backing and facing share the same row, move without any scaling,
    # and travel rearward only after fully entering the covered upper pocket.
    for row in range(5):
        var y: float = NEXUS_SHUTTER_FIRST_Y + float(row) * NEXUS_SHUTTER_ROW_PITCH
        g.box("NexusBlastDoor", Vector3(0, y, 2.64),
            Vector3(NEXUS_SHUTTER_WIDTH, 0.508, 0.10), "slate")
        g.poly("NexusBlastShutterSlat", "bevel", Vector3(0, y, 2.72),
            Vector3(NEXUS_SHUTTER_WIDTH - 0.10, 0.46, 0.06), "armor" if row % 2 == 0 else "slate")
    # Single U-frame with clean planar chamfers. No overlapping diagonal
    # blocks, exposed intersections, or discontinuous header/column seams.
    g.poly("NexusIntegratedAirlockPortal", "nexus_portal",
        Vector3(0, 1.86, 2.94), Vector3(2.94, 3.02, 0.44), "slate")
    for side in [-1.0, 1.0]:
        g.box("NexusGuideLightRecess", Vector3(side * 1.30, 1.64, 3.19),
            Vector3(0.16, 1.73, 0.08), "void")
        g.box("NexusBlueGuideLight", Vector3(side * 1.30, 1.64, 3.24),
            Vector3(0.085, 1.58, 0.035), "blue_light")
    g.box("NexusEntryDirectionStripe", Vector3(0, 3.13, 3.1775),
        Vector3(1.69, 0.085, 0.035), "blue_light")
    # Preserve the distinctive V insignia above the projector mount.
    g.poly("NexusInsigniaPlate", "bevel", Vector3(0, 3.87, 2.68),
        Vector3(1.10, 0.60, 0.13), "trim")
    g.rod("NexusVInsignia", Vector3(-0.43, 4.08, 2.77),
        Vector3(0, 3.65, 2.77), 0.105, "white")
    g.rod("NexusVInsignia", Vector3(0.43, 4.08, 2.77),
        Vector3(0, 3.65, 2.77), 0.105, "white")
    g.box("NexusVInsigniaCenter", Vector3(0, 3.99, 2.78),
        Vector3(0.13, 0.26, 0.06), "edge")
    # Flat, low, overhanging armored roof. Three readable roof zones:
    # armored central deck, two accessible HVAC housings, and a rear mast.
    g.poly("NexusRoofSlab", "nexus_shallow_bevel", Vector3(0, 4.25, -0.12),
        Vector3(6.08, 0.42, 5.17), "slate")
    g.poly("NexusRoofCentralArmor", "nexus_shallow_bevel", Vector3(0, 4.52, -0.05),
        Vector3(2.55, 0.26, 4.48), "armor")
    g.poly("NexusRoofFrontFascia", "nexus_shallow_bevel", Vector3(0, 4.48, 2.35),
        Vector3(5.76, 0.30, 0.36), "armor_light")
    for side in [-1.0, 1.0]:
        g.poly("NexusRoofCoolingModule", "nexus_shallow_bevel",
            Vector3(side * 1.99, 4.62, 0.48),
            Vector3(1.35, 0.53, 2.13), "armor")
        # Two real exposed rotors per housing; recessed behind a raised rim.
        for row in range(2):
            var center := Vector3(side * 1.99, 4.96, 0.04 + float(row) * 0.88)
            g.poly("NexusFanRecess", "drum", center - Vector3(0, 0.035, 0),
                Vector3(0.76, 0.10, 0.76), "dark")
            g.poly("NexusFanRim", "vent_stack", center,
                Vector3(0.83, 0.13, 0.83), "trim")
            g.poly("NexusFanHub", "drum", center + Vector3(0, 0.075, 0),
                Vector3(0.19, 0.12, 0.19), "armor_light")
            for blade in range(4):
                var angle: float = TAU * float(blade) / 4.0
                var radial := Vector3(cos(angle), 0, sin(angle))
                g.box_tilt("NexusFanBlade", center + radial * 0.145 + Vector3(0, 0.056, 0),
                    Vector3(0.19, 0.045, 0.09), "edge", Vector3(0.22, -angle, 0.0))
        g.rod("NexusRoofCoolantPipe", Vector3(side * 2.73, 4.55, -1.84),
            Vector3(side * 2.73, 4.55, 1.68), 0.16, "gold")
        g.rod("NexusRoofPipeElbow", Vector3(side * 2.73, 4.55, 1.68),
            Vector3(side * 2.43, 4.55, 1.68), 0.16, "gold")
    # Existing VFX beacon is at (2.42, 6.18, -1.78); support the housing.
    g.poly("NexusAntennaPedestal", "nexus_shallow_bevel", Vector3(2.42, 4.58, -1.78),
        Vector3(0.66, 0.38, 0.66), "armor_light")
    g.rod("NexusCommunicationMast", Vector3(2.42, 4.76, -1.78),
        Vector3(2.42, 5.67, -1.78), 0.16, "trim")
    g.rod("NexusCommunicationMast", Vector3(2.42, 5.67, -1.78),
        Vector3(2.42, 6.10, -1.78), 0.075, "edge")
    g.rod("NexusMastCrossbar", Vector3(2.09, 5.48, -1.78),
        Vector3(2.75, 5.48, -1.78), 0.09, "edge")
    g.rod("NexusMastAntenna", Vector3(2.09, 5.48, -1.78),
        Vector3(2.09, 5.81, -1.78), 0.06, "edge")
    g.rod("NexusMastAntenna", Vector3(2.75, 5.48, -1.78),
        Vector3(2.75, 5.81, -1.78), 0.06, "edge")
    # Roof service infrastructure: smaller connected equipment, placed in
    # the central and rear gaps between the existing large HVAC housings.
    _nexus_roof_services(g)
    # Enlarge the canvas-covered service bay on the left of the airlock.
    # All frame members follow the same pitch; leave the door approach open.
    # Separate bays meet along the fixed centre rafter. Their borders
    # remain stationary while the fabric lifts at different wind phases.
    for side in [-1.0, 1.0]:
        g.poly_tilt("NexusServiceAwning", "nexus_canvas",
            Vector3(-2.76 + side * 0.50, 2.88, 3.24),
            Vector3(1.00, 0.72, 1.68), "cloth", Vector3(0.12, 0, 0))
        g.poly("NexusAwningValance", "nexus_awning_skirt",
            Vector3(-2.76 + side * 0.44, 2.60, 3.95),
            Vector3(0.88, 0.38, 0.13), "cloth")
    for side in [-1.0, 1.0]:
        var x: float = -2.76 + side * 0.88
        g.poly("NexusAwningFoot", "nexus_shallow_bevel",
            Vector3(x, 0.45, 3.95), Vector3(0.27, 0.16, 0.27), "slate")
        g.rod("NexusAwningFrame", Vector3(x, 0.50, 3.95),
            Vector3(x, 2.79, 3.95), 0.13, "trim")
        g.rod("NexusAwningRafter", Vector3(x, 2.79, 3.95),
            Vector3(x, 2.97, 2.52), 0.11, "edge")
        g.rod("NexusAwningKneeBrace", Vector3(x, 2.30, 3.95),
            Vector3(x, 2.84, 3.51), 0.085, "trim")
    g.rod("NexusAwningFrontRail", Vector3(-3.64, 2.79, 3.95),
        Vector3(-1.88, 2.79, 3.95), 0.12, "edge")
    g.rod("NexusAwningRearRail", Vector3(-3.64, 2.97, 2.52),
        Vector3(-1.88, 2.97, 2.52), 0.12, "trim")
    g.rod("NexusAwningCenterRafter", Vector3(-2.76, 2.79, 3.95),
        Vector3(-2.76, 2.97, 2.52), 0.085, "trim")
    g.poly("NexusServiceEquipmentCase", "cargo_case", Vector3(-2.68, 0.77, 3.12),
        Vector3(0.78, 0.65, 0.55), "crate")


static func _nexus_roof_services(g: Batch) -> void:
    # Rectangular air ducts connect the side HVAC cabinets to a central
    # distribution plenum. Collars and flanges indicate assembly joints.
    g.poly("NexusAirDistributionPlenum", "nexus_shallow_bevel",
        Vector3(0, 4.87, 0.32), Vector3(0.62, 0.46, 1.48), "slate")
    for side in [-1.0, 1.0]:
        var z: float = 0.72 if side < 0.0 else -0.24
        g.box("NexusRoofSupplyDuct", Vector3(side * 0.83, 4.83, z),
            Vector3(1.12, 0.28, 0.39), "armor_light")
        for x in [0.39, 1.27]:
            g.box("NexusDuctJointFlange", Vector3(side * x, 4.83, z),
                Vector3(0.09, 0.37, 0.49), "trim")
        g.box("NexusDuctRoofSaddle", Vector3(side * 0.79, 4.68, z),
            Vector3(0.20, 0.12, 0.47), "trim")
    # A steerable dish on the plenum: the pedestal is stationary; all
    # moving reflector/feed parts share the actual elevation hinge.
    g.poly("NexusDishPedestal", "drum", Vector3(0, 5.19, 0.32),
        Vector3(0.45, 0.22, 0.45), "trim")
    g.poly("NexusDishAzimuthBearing", "octagonal_slew", Vector3(0, 5.37, 0.32),
        Vector3(0.40, 0.24, 0.40), "slate")
    for side in [-1.0, 1.0]:
        g.box("NexusDishYoke", Vector3(side * 0.23, 5.65, 0.32),
            Vector3(0.12, 0.52, 0.23), "trim")
    g.rod("NexusDishHinge", Vector3(-0.28, 5.90, 0.32),
        Vector3(0.28, 5.90, 0.32), 0.15, "edge")
    g.poly("NexusDishReflector", "nexus_dish", Vector3(0, 5.90, 0.32),
        Vector3(1.36, 1.36, 0.64), "armor_light")
    for i in range(3):
        var a: float = TAU * float(i) / 3.0
        g.rod("NexusDishFeedArm", Vector3(cos(a) * 0.59, 5.90 + sin(a) * 0.59, 0.56),
            Vector3(0, 5.90, 0.85), 0.065, "trim")
    g.rod("NexusDishFeed", Vector3(0, 5.90, 0.78),
        Vector3(0, 5.90, 0.98), 0.18, "dark")
    # Motorized plenum outlet louvers, each hinged on its own long axis.
    g.box("NexusPlenumOutlet", Vector3(0, 4.86, 1.08),
        Vector3(0.56, 0.36, 0.08), "dark")
    for row in range(3):
        g.box("NexusPlenumLouver", Vector3(0, 4.75 + float(row) * 0.11, 1.14),
            Vector3(0.49, 0.055, 0.13), "edge")
    # Rear exhaust equipment: two hollow open-ended flues on a sealed base.
    g.poly("NexusRearExhaustBase", "nexus_shallow_bevel",
        Vector3(-0.70, 4.78, -1.57), Vector3(0.85, 0.26, 0.77), "slate")
    for i in range(2):
        var x: float = -0.93 + float(i) * 0.46
        g.poly("NexusRoofExhaustFlue", "vent_stack",
            Vector3(x, 5.18, -1.57), Vector3(0.35, 0.56, 0.35), "armor_light")
        g.poly("NexusExhaustFlange", "drum",
            Vector3(x, 4.94, -1.57), Vector3(0.43, 0.10, 0.43), "trim")
    # Forward inspection hatch, with actual cover, rim and pull handles.
    g.box("NexusRoofHatchFrame", Vector3(0.18, 4.69, 1.67),
        Vector3(0.85, 0.12, 0.70), "trim")
    g.poly("NexusRoofInspectionHatch", "nexus_shallow_bevel",
        Vector3(0.18, 4.78, 1.67), Vector3(0.73, 0.12, 0.58), "armor_light")
    for side in [-1.0, 1.0]:
        var x: float = 0.18 + side * 0.24
        g.rod("NexusHatchGrip", Vector3(x, 4.84, 1.54),
            Vector3(x, 4.84, 1.78), 0.075, "dark")
    # Secondary communications rack on the rear-left roof, clear of the
    # original right mast and its separately animated amber beacon.
    g.poly("NexusRoofSignalCabinet", "nexus_shallow_bevel",
        Vector3(0.62, 4.87, -1.58), Vector3(0.70, 0.44, 0.68), "armor")
    g.poly_tilt("NexusSignalCabinetVent", "louver",
        Vector3(0.62, 4.87, -1.23), Vector3(0.45, 0.28, 0.12), "trim",
        Vector3.ZERO)
    for i in range(3):
        g.box("NexusSignalIndicator", Vector3(0.42 + float(i) * 0.20, 5.105, -1.34),
            Vector3(0.105, 0.04, 0.11), "blue_light")
    g.rod("NexusSecondaryAntennaMast", Vector3(0.62, 5.09, -1.58),
        Vector3(0.62, 5.87, -1.58), 0.12, "edge")
    g.rod("NexusAntennaYagiBoom", Vector3(0.62, 5.68, -1.99),
        Vector3(0.62, 5.68, -1.15), 0.085, "trim")
    for i in range(3):
        var z: float = -1.88 + float(i) * 0.29
        var span: float = 0.45 - float(i) * 0.07
        g.rod("NexusAntennaYagiElement", Vector3(0.62 - span, 5.68, z),
            Vector3(0.62 + span, 5.68, z), 0.065, "edge")
    g.poly("NexusWhipAntennaBase", "drum",
        Vector3(-2.05, 4.58, -1.82), Vector3(0.33, 0.26, 0.33), "trim")
    g.rod("NexusWhipAntenna", Vector3(-2.05, 4.71, -1.82),
        Vector3(-2.19, 5.73, -1.82), 0.075, "edge")
    # Conduit routes signal cabinet wiring into a roof penetration.
    g.rod("NexusRoofSignalConduit", Vector3(0.91, 4.74, -1.58),
        Vector3(1.12, 4.74, -1.58), 0.10, "gold")
    g.rod("NexusRoofSignalConduit", Vector3(1.12, 4.74, -1.58),
        Vector3(1.12, 4.74, -0.91), 0.10, "gold")
    g.poly("NexusConduitJunction", "nexus_shallow_bevel",
        Vector3(1.12, 4.73, -0.91), Vector3(0.24, 0.18, 0.28), "trim")


static func _labo(g: Batch) -> void:
    # Smaller, busy semi-open workshop: tarpaulin canopy, worktables and consoles.
    # A genuinely open-front workshop, rather than a sealed rectangular hall.
    g.poly("LabOpenWorkshopRearWall", "bevel", Vector3(0, 1.57, -1.69),
        Vector3(3.65, 2.82, 0.37), "slate")
    g.box("LabOpenWorkshopBackPanel", Vector3(0, 1.40, -1.43),
        Vector3(2.97, 2.27, 0.12), "void")
    for side in [-1.0, 1.0]:
        g.poly("LabOpenWorkshopSideWall", "bevel", Vector3(side * 1.74, 1.56, -0.84),
            Vector3(0.17, 2.73, 1.87), "armor")
        for rib in range(3):
            g.box("LabOpenWorkshopFrameRib", Vector3(side * 1.70,
                0.56 + float(rib) * 0.95, -0.11),
                Vector3(0.22, 0.10, 1.66), "edge")
    g.box("LabWorkFloor", Vector3(0, 0.28, 0.97),
        Vector3(3.55, 0.17, 2.85), "slate")
    g.box("LabCanopyFrame", Vector3(0, 3.18, -1.69),
        Vector3(3.84, 0.14, 0.17), "edge")
    for i in range(6):
        var x: float = -1.74 + float(i) * 0.68
        g.poly("LabDrapedCanopy", "canvas", Vector3(x, 3.38 + 0.02 * cos(i * 1.2), -1.07),
            Vector3(0.11, 0.10, 1.22), "cloth")
    for side in [-1.0, 1.0]:
        g.rod("CanopyAwningPosts", Vector3(side * 1.82, 0.20, 2.16),
            Vector3(side * 1.82, 3.20, 2.16), 0.10, "dark")
        g.box("LabShelf", Vector3(side * 1.32, 1.12, -1.12),
            Vector3(0.52, 1.65, 0.45), "trim")
        for row in range(3):
            g.box("LabShelfEquipment", Vector3(side * 1.30,
                0.50 + row * 0.53, -0.83),
                Vector3(0.32, 0.29, 0.10), "amber" if row == 1 else "armor")
    # Secondary tool bench belongs at the side, NOT in front of the printer.
    g.box("LabWorkbench", Vector3(1.23, 0.86, 1.34),
        Vector3(0.75, 0.17, 0.75), "armor_light")
    g.box("LabWorkbenchFrame", Vector3(1.23, 0.46, 1.34),
        Vector3(0.68, 0.62, 0.62), "trim")
    g.box("LabConsoleScreen", Vector3(1.22, 1.75, 1.57),
        Vector3(0.70, 0.51, 0.08), "glass")
    g.box("LabConsoleDisplay", Vector3(1.22, 1.76, 1.63),
        Vector3(0.57, 0.38, 0.05), "blue")
    for row in range(3):
        g.box("LabConsoleTelemetry", Vector3(1.14, 1.64 + row * 0.10, 1.66),
            Vector3(0.26 + row * 0.09, 0.024, 0.015), "blue_light")
    for i in range(6):
        g.box("LabWallTool", Vector3(-1.25 + (i % 3) * 0.44,
            1.15 + (i / 3) * 0.55, 1.66),
            Vector3(0.10, 0.38, 0.09), "edge")
    g.box("LabAmberLamp", Vector3(0, 2.49, -0.73),
        Vector3(1.18, 0.10, 0.08), "amber_light")
    # Tables, tool trays and overhead gantry make the semi-open interior read.
    # Retire the overlapping front crossbar: only the dedicated printer
    # bridge is allowed near the visible machine face.
    g.box("LabOpenWorkshopGantry", Vector3(0, 2.58, -1.06),
        Vector3(3.30, 0.13, 0.16), "edge")
    g.box("LabTaskLighting", Vector3(-0.65, 2.49, -0.96),
        Vector3(0.96, 0.13, 0.08), "amber_light")
    g.box("LabToolTray", Vector3(-0.55, 0.91, 0.87),
        Vector3(0.84, 0.12, 0.52), "rust")
    # Tools remain physically real but away from the main print bed.
    for item in range(4):
        g.box("LabLooseTools", Vector3(-1.12 + float(item % 2) * 0.24,
            1.02, -0.69 + float(item / 2) * 0.28),
            Vector3(0.07, 0.09, 0.23), "edge" if item % 2 else "gold")
    for tier in range(3):
        g.box("LabOpenWorkshopServerRack", Vector3(-1.13,
            0.67 + float(tier) * 0.52, -1.32),
            Vector3(0.66, 0.39, 0.13), "armor_light")
        g.box("LabOpenWorkshopServerLight", Vector3(-1.32,
            0.65 + float(tier) * 0.52, -1.24),
            Vector3(0.21, 0.08, 0.05), "blue_light")
    g.crate(Vector3(-1.50, 0.43, 2.14), Vector3(0.56, 0.62, 0.48))
    g.crate(Vector3(1.56, 0.33, -1.30), Vector3(0.52, 0.46, 0.48), 1)

static func _collector(g: Batch) -> void:
    # A real pick-and-drop scrap recovery claw over a low sorting hopper.
    g.poly("CollectorBase", "bevel", Vector3(0, 0.35, 0), Vector3(2.17, 0.55, 2.0), "trim")
    g.poly("CollectorFunnel", "hopper", Vector3(0.35, 0.67, 0.22),
        Vector3(1.34, 0.70, 1.24), "slate")
    for side in [-1.0, 1.0]:
        g.box("HopperRim", Vector3(side * 0.67 + 0.35, 1.08, 0.22),
            Vector3(0.11, 0.16, 1.34), "edge")
    for i in range(8):
        var x: float = 0.02 + float(i % 4) * 0.25
        var z: float = -0.18 + float(i / 4) * 0.43
        g.box("RecoveredMetalScrap", Vector3(x, 1.06 + float(i % 3) * 0.08, z),
            Vector3(0.30, 0.12, 0.21), "armor_light" if i % 2 else "dark",
            0.22 * i)
    g.box("CollectorMotor", Vector3(-0.84, 0.78, -0.30),
        Vector3(0.46, 0.88, 0.60), "armor")
    # Old duplicate bright booms compete with the raised arm in the
    # dedicated identity pass. Retain mechanics as dark support cylinders.
    g.rod("HydraulicCrane", Vector3(-0.76, 1.05, -0.30),
        Vector3(-0.62, 2.25, -0.35), 0.17, "slate")
    g.rod("HydraulicCrane", Vector3(-0.62, 2.25, -0.35),
        Vector3(0.46, 2.12, 0.02), 0.16, "slate")
    g.rod("HydraulicPiston", Vector3(-0.62, 1.35, -0.34),
        Vector3(0.07, 2.04, -0.15), 0.10, "edge")
    g.rod("GrabberChain", Vector3(0.46, 2.12, 0.02),
        Vector3(0.46, 1.52, 0.02), 0.08, "dark")
    for side in [-1.0, 1.0]:
        g.rod("ClawFinger", Vector3(0.46, 1.50, 0.02),
            Vector3(0.46 + side * 0.23, 1.14, 0.05), 0.12, "edge")
        g.rod("ClawTooth", Vector3(0.46 + side * 0.23, 1.14, 0.05),
            Vector3(0.46 + side * 0.11, 0.96, 0.11), 0.08, "armor_light")
    g.box("CollectorWarningLight", Vector3(-0.84, 1.43, 0.20),
        Vector3(0.40, 0.10, 0.06), "blue_light")

static func _smelter(g: Batch) -> void:
    # Glowing heat chamber, copper chimney and exposed pressure pipes.
    g.poly("FurnaceOctagonalBody", "bevel", Vector3(0, 0.93, 0),
        Vector3(1.73, 1.50, 1.70), "armor")
    g.box("FurnaceMouth", Vector3(0, 0.94, 0.90),
        Vector3(1.17, 0.98, 0.09), "amber")
    g.box("FurnaceGlow", Vector3(0, 0.91, 0.96),
        Vector3(0.87, 0.72, 0.05), "amber_light")
    for i in range(5):
        g.box("FurnaceGrille", Vector3(-0.46 + i * 0.23, 0.98, 1.02),
            Vector3(0.065, 0.92, 0.07), "dark")
    for side in [-1.0, 1.0]:
        g.box("FurnaceOuterRib", Vector3(side * 0.89, 1.05, 0),
            Vector3(0.20, 1.98, 1.84), "trim")
        g.rod("HeatPipe", Vector3(side * 0.80, 1.73, -0.35),
            Vector3(side * 1.01, 2.35, -0.35), 0.17, "rust")
        g.rod("HeatPipe", Vector3(side * 1.01, 2.35, -0.35),
            Vector3(side * 1.01, 2.35, 0.58), 0.15, "gold")
    g.poly("FurnaceArmorLid", "bevel", Vector3(0, 1.86, -0.09),
        Vector3(2.18, 0.25, 1.98), "edge")
    g.rod("ExhaustStack", Vector3(-0.66, 1.88, -0.55),
        Vector3(-0.66, 2.82, -0.55), 0.53, "slate")
    g.ring("ExhaustStackRim", Vector3(-0.66, 2.81, -0.55), 0.31, "edge")
    g.box("FurnaceControl", Vector3(0.87, 0.88, 0.54),
        Vector3(0.30, 0.59, 0.34), "trim")
    g.box("FurnaceControlLight", Vector3(1.04, 1.09, 0.62),
        Vector3(0.04, 0.17, 0.13), "blue_light")
    for i in range(5):
        g.box("HazardStripe", Vector3(-0.74 + i * 0.35, 0.26, 1.06),
            Vector3(0.12, 0.08, 0.15), "caution")

static func _recycler(g: Batch) -> void:
    # Open crushing mouth with exposed grooved cylindrical cutters and discharge bin.
    g.poly("CrusherDeck", "bevel", Vector3(0, 0.35, 0),
        Vector3(2.23, 0.44, 2.01), "armor")
    for side in [-1.0, 1.0]:
        g.poly("CrusherSideGuard", "bevel", Vector3(side * 0.96, 1.22, 0),
            Vector3(0.22, 1.32, 1.86), "trim")
        g.box("CrusherMotor", Vector3(side * 0.99, 0.93, -0.58),
            Vector3(0.34, 0.54, 0.51), "slate")
    g.box("CrusherThroat", Vector3(0, 1.0, 0.0),
        Vector3(1.66, 0.33, 1.39), "void")
    for row in range(5):
        var z: float = -0.48 + float(row) * 0.24
        g.poly_tilt("CrusherCutterDrum", "gear",
            Vector3(0, 1.11, z), Vector3(0.24, 1.50, 0.24),
            "edge", Vector3(0, 0, PI * 0.5))
        for k in range(6):
            g.box("CrusherCutterTeeth", Vector3(-0.58 + float(k) * 0.23,
                1.24, z), Vector3(0.12, 0.10, 0.06), "dark")
    g.box("CrusherOutputTray", Vector3(0, 0.54, 1.04),
        Vector3(1.66, 0.11, 0.76), "armor_light")
    for i in range(5):
        g.box("CrusherCautionStripes", Vector3(-0.75 + 0.35 * i,
            0.67, 1.28), Vector3(0.15, 0.04, 0.25), "caution")
    g.box("CrusherStatusLight", Vector3(1.02, 1.71, 0.57),
        Vector3(0.17, 0.10, 0.25), "amber_light")

static func _generator(g: Batch) -> void:
    # Horizontal blue turbine and a separate dark power conditioning cabinet.
    g.poly("GeneratorSkid", "bevel", Vector3(0, 0.31, 0),
        Vector3(2.2, 0.44, 1.99), "trim")
    for side in [-1.0, 1.0]:
        g.box("EnergyBearing", Vector3(side * 0.58, 0.91, 0.0),
            Vector3(0.25, 1.24, 1.26), "armor")
        g.ring("EnergyEndRim", Vector3(side * 0.62, 1.08, 0.0),
            0.43, "edge", "z")
    g.poly_tilt("GeneratorRadialRotor", "drum",
        Vector3(0.0, 1.11, 0.0), Vector3(0.75, 0.91, 1.06),
        "blue", Vector3(0, 0, PI * 0.5))
    for index in range(7):
        g.box("EnergyCoil", Vector3(-0.38 + float(index) * 0.13,
            1.10, 0.63), Vector3(0.065, 0.54, 0.06), "blue_light")
    g.poly("GeneratorPowerCabinet", "bevel", Vector3(0.87, 1.36, -0.32),
        Vector3(0.59, 1.98, 1.06), "crate")
    g.box("GeneratorPanel", Vector3(0.86, 1.56, 0.25),
        Vector3(0.41, 0.58, 0.08), "dark")
    for row in range(4):
        g.box("GeneratorPanelMeters", Vector3(0.84, 1.37 + row * 0.13,
            0.32), Vector3(0.24, 0.045, 0.03), "blue_light")
    for side in [-1.0, 1.0]:
        g.rod("PowerConduit", Vector3(side * 0.7, 0.60, -0.45),
            Vector3(side * 0.94, 0.34, -0.84), 0.12, "rubber")
    g.box("GeneratorAmberIndicator", Vector3(-0.90, 1.87, 0.34),
        Vector3(0.22, 0.14, 0.08), "amber_light")

static func _storage(g: Batch) -> void:
    g.poly("CargoStoragePallet", "bevel", Vector3(0, 0.24, 0),
        Vector3(2.3, 0.29, 2.07), "trim")
    # Tiered cargo now steps toward the visible loading face instead of
    # hiding both rows under one rear awning in the orthographic game view.
    for i in range(6):
        var x: float = -0.72 + float(i % 3) * 0.70
        var y: float = 0.68 + float(i / 3) * 0.68
        var z: float = 0.30 if i >= 3 else -0.50
        g.crate(Vector3(x, y, z), Vector3(0.59, 0.58, 0.90), i)
    # Positive upper-cargo silhouette in the open portion of the shed.
    g.poly("StorageExposedUpperCargo", "bevel",
        Vector3(-0.69, 1.77, 0.30), Vector3(0.63, 0.20, 0.75), "rust")
    # One low cargo restraint per side, not the former three horizontal
    # rails that hid the goods at the 27-degree gameplay angle.
    for side in [-1.0, 1.0]:
        g.box("CargoStoragePalletRail", Vector3(side * 1.12,
            0.56, -0.12), Vector3(0.095, 0.15, 1.65), "edge")
        g.rod("CargoStorageCornerPost", Vector3(side * 1.10, 0.18, -0.90),
            Vector3(side * 1.10, 1.86, -0.90), 0.10, "gold")
    # Only the back row needs weatherproof canvas. The open front shows
    # high-grade cargo from the fixed angled overhead camera.
    g.poly("CargoStorageTarp", "canvas", Vector3(0.0, 1.76, -0.78),
        Vector3(2.15, 0.22, 0.68), "cloth")
    for i in range(4):
        g.box("CargoStorageTieStrap", Vector3(-0.73 + i * 0.48,
            1.82, -0.78), Vector3(0.04, 0.04, 0.65), "rust")

static func _construction(g: Batch) -> void:
    # Operator-height terminal with an angled holographic blueprint stand.
    g.poly("BlueprintTerminalFoot", "bevel", Vector3(0, 0.30, 0.11),
        Vector3(1.97, 0.43, 1.85), "trim")
    g.poly("BlueprintTerminalBody", "bevel", Vector3(0, 0.90, -0.23),
        Vector3(1.68, 0.80, 0.86), "armor")
    g.poly("BlueprintScreenHousing", "bevel", Vector3(0, 1.68, -0.31),
        Vector3(1.73, 1.07, 0.34), "edge")
    g.box("BlueprintScreenDark", Vector3(0, 1.70, -0.09),
        Vector3(1.48, 0.85, 0.08), "void")
    g.box("BlueprintScreen", Vector3(0, 1.71, -0.045),
        Vector3(1.31, 0.70, 0.042), "glass")
    for row in range(5):
        g.box("BlueprintGridHorizontal", Vector3(0, 1.47 + row * 0.11,
            -0.009), Vector3(1.15, 0.012, 0.011), "blue")
    for col in range(6):
        g.box("BlueprintGridVertical", Vector3(-0.51 + col * 0.20,
            1.71, -0.006), Vector3(0.012, 0.57, 0.011), "blue")
    g.box("BlueprintWireframe", Vector3(0.02, 1.78, 0.018),
        Vector3(0.44, 0.28, 0.014), "blue_light")
    g.box("BlueprintKeypad", Vector3(0, 1.02, 0.51),
        Vector3(1.45, 0.18, 0.65), "slate")
    for row in range(3):
        for col in range(6):
            g.box("BlueprintKeys", Vector3(-0.53 + col * 0.20,
                1.13, 0.32 + 0.17 * row), Vector3(0.12, 0.02, 0.08),
                "edge" if col % 2 else "blue")
    g.rod("BlueprintAntenna", Vector3(0.79, 1.58, -0.54),
        Vector3(0.79, 2.45, -0.54), 0.065, "edge")
    g.box("BlueprintAntennaTip", Vector3(0.79, 2.48, -0.54),
        Vector3(0.15, 0.18, 0.15), "amber_light")

static func build_facility(parent: Node3D, key: String, budget: Variant = null,
        include_clutter: bool = true) -> void:
    var node := Node3D.new()
    node.name = "IndustrialModel"
    parent.add_child(node)
    var g := Batch.new(node)
    g.bake_render_model = include_clutter
    g.outdoor = include_clutter
    # Resolve the outdoor profile independently of the archive mesh.
    g.yard_detail = include_clutter and key != "GENERATOR"
    g.hard_edges = true
    g.motion_names = BaseFacilityMotion.animated_features_for(key)
    g.outline_enabled = true
    g.yaw = facility_yaw_radians(key)
    # Seven work buildings grow into the unused portrait space; NEXUS retains
    # its own 1.14x size. Keep all pad, tap anchor and clutter placements.
    g.detail_scale = 1.45 if key == "LABO" else 1.55
    node.set_meta("visual_model_scale", g.detail_scale)
    node.set_meta("body_yaw", g.yaw)
    if ACTIVE_BASE_MODEL == "FRESH_20261122":
        node.set_meta("base_design", ACTIVE_BASE_MODEL)
    var bake_path := _facility_bake_path(key) if include_clutter else ""
    if not include_clutter or not g.restore_baked_layout(bake_path):
        if ACTIVE_BASE_MODEL == "FRESH_20261122":
            BaseFreshDesign.add_details(g, key)
        else:
            # Original geometry remains available and never draws in fresh mode.
            _build_original_facility_geometry(g, key)
        if include_clutter:
            g.detail_scale = 1.0
            g.outline_enabled = false
            BaseClutter.decorate(g, key)
        if include_clutter:
            g.save_baked_layout(bake_path)
    if budget != null:
        await g.flush(budget)
    else:
        g.flush()
    var device_motion := BaseFacilityMotion.new()
    device_motion.bind_to(node, key)
    _add_facility_lights(node, key)
    if include_clutter:
        var device_vfx := BaseFacilityVfx.new()
        device_vfx.setup(node, key)


static func _build_original_facility_geometry(g: Batch, key: String) -> void:
    match key:
        "LABO":
            _labo(g)
        "SCRAP_COLLECTOR":
            _collector(g)
        "SMELTER":
            _smelter(g)
        "RECYCLER":
            _recycler(g)
        "GENERATOR":
            _generator(g)
        "STORAGE":
            _storage(g)
        "BUILD_TERMINAL":
            _construction(g)
        _:
            push_warning("Unknown base device: " + key)
            return
    # Original-only structural overlays; fresh design builds none of these.
    # Shared bolted skid and utility conduits, with unique anatomy above.
    for side in [-1.0, 1.0]:
        g.box("BaseMountingRail", Vector3(side * 0.72, 0.24, 0.0),
            Vector3(0.10, 0.15, 1.65), "dark")
        for end in [-1.0, 1.0]:
            g.box("BaseMountingBolt", Vector3(side * 0.72, 0.34, end * 0.71),
                Vector3(0.11, 0.055, 0.11), "edge")
    BasePolish.add_details(g, key)
    BaseSilhouette.add_details(g, key)
    BaseFinish.add_details(g, key)
    BaseNightFacade.add_details(g, key)
    BaseStructuralMass.add_details(g, key)
    BaseRoofIdentity.add_details(g, key)


static func _add_facility_lights(node: Node3D, key: String) -> void:
    match key:
        "SMELTER":
            # Furnace fire is an area heat source, not a searchlight.
            _light(node, "FurnaceHeatLight", Vector3(0, 1.10, 1.14),
                "#ff904d", 2.05, 3.40)
        # LABO, BUILD_TERMINAL and the other sites now use one real aimed
        # SpotLight per visible projector in BaseFacilityVFX. Remove their
        # former broad unmodelled OmniLights to avoid double lighting.

