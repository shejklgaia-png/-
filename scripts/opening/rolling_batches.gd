extends RefCounted
## Opening crusher-only optional draw packing. Retain all transient pivots, animation and
## original damage sources. The shared ID renderer assigns a distinct ID per
## instance while sharing the same transform buffer as the colour pass.
const KEY := &"_opening_rolling_batches"
const SLOT := &"sera_wear_state"
const OLD := "uniform vec4 sera_wear_state = vec4(1.0, 1.0, 0.0, 0.0022);"
const NEW := "uniform vec4 rolling_wear[40];\nvarying flat vec4 sera_wear_state;"
const VERTEX := "void vertex() {"
const VERTEX_BATCH := "void vertex() {\n    sera_wear_state = rolling_wear[INSTANCE_ID];"
var _batches: Array[Dictionary] = []
var _shaders: Dictionary = {}
var _actor: Node3D
var source_count := 0
var batch_count := 0
var _wear_changed := true
var _serial := 0


func install(actor: Node3D, pads: Array[Node3D], belt: Array[Node3D]) -> bool:
    if not is_instance_valid(actor) or actor.has_meta(KEY):
        return false
    if pads.size() != 76 or belt.size() not in [0, 17]:
        return false
    var candidates := {}
    for pivot: Node3D in pads + belt:
        if not String(pivot.get_parent().name) in ["BogieL", "BogieR", "Conveyor"]:
            continue
        for child in pivot.get_children():
            var piece := child as MeshInstance3D
            if not _eligible(piece):
                continue
            var key := _key(piece)
            if not candidates.has(key):
                candidates[key] = []
            candidates[key].append(piece)
    for pieces: Array in candidates.values():
        if pieces.size() > 1 and pieces.size() <= 40:
            _group(pieces)
    if _batches.is_empty():
        return false
    _actor = actor
    actor.set_meta(KEY, self)
    sync()
    return true


func _eligible(piece: MeshInstance3D) -> bool:
    if piece == null or not piece.visible or not piece.mesh is ArrayMesh:
        return false
    var mesh := piece.mesh as ArrayMesh
    if mesh.get_surface_count() != 1 or mesh.get_blend_shape_count() != 0:
        return false
    if piece.skin != null or piece.material_overlay != null:
        return false
    if not bool(piece.get_meta(&"opening_material_wear", false)):
        return false
    var src := piece.material_override as ShaderMaterial
    if src == null or src.shader == null or src.next_pass != null:
        return false
    return src.get_shader_parameter(SLOT) is Vector4 and src.shader.code.contains(OLD) and src.shader.code.contains(VERTEX)


func _parameters(src: ShaderMaterial) -> Dictionary:
    var values := {}
    for prop: Dictionary in src.get_property_list():
        var key := String(prop.name)
        if key.begins_with("shader_parameter/"):
            var param := key.trim_prefix("shader_parameter/")
            var value: Variant = src.get_shader_parameter(param)
            if value != null and param != String(SLOT):
                values[param] = value
    return values


func _key(piece: MeshInstance3D) -> String:
    var mat := piece.material_override as ShaderMaterial
    var mesh := piece.mesh as ArrayMesh
    var values := [piece.get_parent().get_parent().get_instance_id(), mat.shader.get_instance_id(),
        piece.layers, piece.cast_shadow, piece.gi_mode, piece.extra_cull_margin,
        mesh.surface_get_format(0), mesh.surface_get_primitive_type(0), mesh.get_aabb(),
        mesh.surface_get_arrays(0)]
    var params := _parameters(mat)
    for key in params:
        var v: Variant = params[key]
        values.append([key, v.get_instance_id() if v is Object else v])
    # Full vertex/index attributes and uniform identity. No epsilon, material
    # name heuristics or hash collisions. Temporary keys die after this bind.
    return var_to_bytes(values).hex_encode()


func _group(pieces: Array) -> void:
    var source: MeshInstance3D = pieces[0]
    var original := source.material_override as ShaderMaterial
    if not _shaders.has(original.shader):
        var replacement := Shader.new()
        replacement.code = original.shader.code.replace(OLD, NEW).replace(VERTEX, VERTEX_BATCH)
        _shaders[original.shader] = replacement
    var mat := original.duplicate() as ShaderMaterial
    mat.shader = _shaders[original.shader]
    var params := _parameters(original)
    for key in params:
        mat.set_shader_parameter(key, params[key])
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = source.mesh
    batch.instance_count = pieces.size()
    var visual := MultiMeshInstance3D.new()
    visual.name = "RollingElements_%02d" % _batches.size()
    visual.multimesh = batch
    visual.material_override = mat
    visual.layers = source.layers
    visual.set_meta(&"opening_rolling_colour", true)
    visual.cast_shadow = source.cast_shadow
    visual.gi_mode = source.gi_mode
    visual.extra_cull_margin = source.extra_cull_margin
    source.get_parent().get_parent().add_child(visual)
    for p: MeshInstance3D in pieces:
        p.layers = 0
        p.set_meta(&"sera_skip_common_id_outline", true)
        p.set_meta(&"rolling_surface", self)
    var state := PackedVector4Array()
    state.resize(40)
    _batches.append({"node": visual, "sources": pieces, "wear": state, "layers": visual.layers})
    source_count += pieces.size()
    batch_count += 1


func invalidate_wear() -> void:
    _wear_changed = true


func sync(moved: bool = true) -> void:
    if not moved and not _wear_changed:
        return
    _serial += 1
    for group: Dictionary in _batches:
        var visual: MultiMeshInstance3D = group.node
        var items: Array = group.sources
        var wear: PackedVector4Array = group.wear
        var dirty := false
        if moved:
            var buffer := visual.multimesh
            for i in items.size():
                var p: MeshInstance3D = items[i]
                buffer.set_instance_transform(i, (p.get_parent() as Node3D).transform * p.transform)
            visual.get_parent().set_meta(&"sera_outline_pose_stamp", _serial)
        if _wear_changed:
            for i in items.size():
                var p: MeshInstance3D = items[i]
                var value: Vector4 = p.material_override.get_shader_parameter(SLOT)
                if wear[i] != value:
                    wear[i] = value
                    dirty = true
        if dirty:
            group.wear = wear
            visual.material_override.set_shader_parameter(&"rolling_wear", wear)
    _wear_changed = false


func restore() -> void:
    for group: Dictionary in _batches:
        for p: MeshInstance3D in group.sources:
            if is_instance_valid(p):
                p.layers = group.layers
                p.remove_meta(&"rolling_surface")
                p.remove_meta(&"sera_skip_common_id_outline")
        var visual: MultiMeshInstance3D = group.node
        if is_instance_valid(visual):
            visual.hide()
            visual.queue_free()
    _wear_changed = true
    _batches.clear()
    _shaders.clear()
    if is_instance_valid(_actor):
        _actor.remove_meta(KEY)
    _actor = null
    batch_count = 0
    source_count = 0
