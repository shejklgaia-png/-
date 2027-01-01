extends RefCounted
const EquipmentAtlas = preload("res://scripts/sera_equipment_atlas.gd")
## SERA WR03 / K. Call once between SeraRig._build_model and equipment setup.
## The existing seven MeshInstance3Ds, two attachment frames, and all five
## Katana groups remain in place, as do visibility, hit samples and trails.
const SRC := "res://models/modular/WR03_K.glb"
const BIND := {
    "Katana_l": ["Cuff"],
    "Katana_l2": ["Bridge"],
    "Katana_l3": ["Scabbard"],
    "Katana_r_saya": ["Blade", "Hilt"],
    "Katana_r_nukimi": ["Blade", "Hilt"],
}
const U := 0.065
const DRAW_Y := -0.05537610535892316
const SECONDARY := Vector3(0.4260906, 0.26, -0.1389765)

static func _read() -> Node3D:
    if ResourceLoader.exists(SRC, "PackedScene"):
        var scene := ResourceLoader.load(SRC, "PackedScene") as PackedScene
        if scene != null:
            return scene.instantiate() as Node3D
    if FileAccess.file_exists(SRC):
        var doc := GLTFDocument.new()
        var state := GLTFState.new()
        if doc.append_from_file(SRC, state) == OK:
            return doc.generate_scene(state) as Node3D
    return null

static func install(rig: Node3D) -> bool:
    if rig.has_meta("wr03_revision"):
        return true
    var parts := {}
    var source := _read()
    if source == null:
        return false
    for n in source.find_children("*","MeshInstance3D",true,false):
        var piece := n as MeshInstance3D
        if piece.mesh == null or piece.mesh.get_surface_count() != 2:
            source.free()
            return false
        parts[str(piece.name)] = piece.mesh
    source.free()
    var targets: Array = []
    for key in BIND:
        var pivot := rig.find_child(key, true, false) as Node3D
        if pivot == null:
            return false
        var slots: Array = []
        for child in pivot.get_children():
            if child is MeshInstance3D:
                slots.append(child)
        if slots.size() != BIND[key].size():
            return false
        # The old blade is the longer Z mesh. The recipe is independent of child order.
        if slots.size() == 2 and slots[0].get_aabb().size.z < slots[1].get_aabb().size.z:
            slots.reverse()
        for i in slots.size():
            var part: String = BIND[key][i]
            if not parts.has(part):
                return false
            targets.append([slots[i],part,key])
    if targets.size() != 7:
        return false
    var basis := Basis(Vector3.UP, DRAW_Y)
    var drawn := Transform3D(basis, (Vector3(0.2,0.2,-0.6) - basis * Vector3(1.8,0.2,-0.6)) * U)
    for row in targets:
        var instance := row[0] as MeshInstance3D
        var label: String = row[1]
        instance.material_override = null
        instance.mesh = EquipmentAtlas.mesh(parts[label])
        instance.transform = drawn if row[2] == "Katana_r_nukimi" else Transform3D.IDENTITY
        instance.set_meta("sera_preserve_imported_mesh", true)
        instance.set_meta("sera_graphics_outline_category","part")
        instance.set_meta("sera_paint_region_id","WR03." + label)
        instance.set_meta("wr03_part", label)
        instance.set_meta("wr03_mount", row[2])
    _add_carriage(rig, parts.get("Carriage"))
    rig.set_meta("wr03_revision", "WR03-ITO")
    return true

## 鞘の基部の台車。腕(Katana_l2)の先の玉継手に付き、鞘のレールを走る。
## 塗装は鞘と同じ部位に入れる。鞘が動いた時は sera_katana_noto.gd が腕の先へ置き直す。
static func _add_carriage(rig: Node3D, mesh: Mesh, set_id := "K") -> void:
    var pivot := rig.find_child("Katana_l3", true, false) as Node3D
    if mesh == null or pivot == null:
        return
    for beside in pivot.get_children():
        if not (beside is MeshInstance3D and beside.get_meta("wr03_part", "") == "Scabbard") \
                or beside.get_meta("sera_equipment_set", "K") != set_id:
            continue
        var piece := MeshInstance3D.new()
        piece.name = "WR03_Carriage" if set_id == "K" else set_id + "_Carriage"
        piece.mesh = EquipmentAtlas.mesh(mesh)
        for key in beside.get_meta_list():
            piece.set_meta(key, beside.get_meta(key))
        piece.set_meta("wr03_part", "Carriage")
        piece.visible = beside.visible
        piece.cast_shadow = beside.cast_shadow
        pivot.add_child(piece)
        return

## The other katanas (KTA, KTB) hang on the same five groups, next to the
## WR03 pieces and with the same poses. Each mesh carries its own set in
## `sera_equipment_set`; the equipment handler shows one set at a time.
static func install_others(rig: Node3D, models: Dictionary) -> void:
    for set_id: String in models:
        if set_id == "K":
            continue
        var path := str(models[set_id][0])
        var scene := ResourceLoader.load(path, "PackedScene") as PackedScene if ResourceLoader.exists(path, "PackedScene") else null
        if scene == null:
            push_warning("Missing katana: " + set_id)
            continue
        var source := scene.instantiate()
        for key: String in BIND:
            var pivot := rig.find_child(key, true, false) as Node3D
            var stock: Array = pivot.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.has_meta("wr03_part")) if pivot != null else []
            for part: String in BIND[key]:
                var found := source.find_child(part, true, false) as MeshInstance3D
                var beside: Array = stock.filter(func(n: Node) -> bool: return n.get_meta("wr03_part") == part)
                if found == null or beside.is_empty():
                    continue
                var piece := MeshInstance3D.new()
                piece.name = "%s_%s_%s" % [set_id, part, key]
                piece.mesh = found.mesh
                piece.transform = beside[0].transform
                piece.visible = false
                piece.set_meta("sera_equipment_set", set_id)
                piece.set_meta("sera_preserve_imported_mesh", true)
                piece.set_meta("sera_graphics_outline_category", "part")
                piece.set_meta("sera_paint_region_id", str(models[set_id][1]) + part)
                piece.set_meta("wr03_part", part)
                piece.set_meta("wr03_mount", key)
                piece.cast_shadow = beside[0].cast_shadow
                pivot.add_child(piece)
        var carriage := source.find_child("Carriage", true, false) as MeshInstance3D
        if carriage != null:
            _add_carriage(rig, carriage.mesh, set_id)
        source.free()

## Optional secondary hinge utility for pose editors. Pass the originally
## sampled local transform of Katana_l3 each time. The built-in clips use zero.
static func secondary_pose(sampled: Transform3D, angle_rad: float) -> Transform3D:
    var twist := Basis(Vector3.UP, angle_rad)
    return sampled * Transform3D(twist, SECONDARY - twist * SECONDARY)
