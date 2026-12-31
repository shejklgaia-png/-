extends RefCounted
## Lighter copies of the high models for the two passes nobody looks at: the
## outline's numbers, with distance meshes that keep the edge within a pixel, and
## the shadow, one coarse mesh. Only index lists are on disk; the points come from
## the model itself. Baked by tools/opening_models/lighter/thin.gd.
const FILE := "res://opening/cinema/clips/ThinMeshes.res"
static var _rows: Dictionary = {}
var _marked: Array[Mesh] = []
var _shades: Dictionary = {} # caster -> its coarse stand-in


static func sign_of(mesh: Mesh) -> String:
    var out := ""
    for i in mesh.get_surface_count():
        out += "%d/%d " % [(mesh as ArrayMesh).surface_get_array_len(i), (mesh as ArrayMesh).surface_get_array_index_len(i)]
    var box := mesh.get_aabb()
    return out + "%.3f %.3f %.3f" % [box.size.x, box.size.y, box.size.z]


## Only the points the lighter lists still use.
static func points(mesh: ArrayMesh, i: int, pick: PackedInt32Array) -> Array:
    var from := mesh.surface_get_arrays(i)
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    var count: int = from[Mesh.ARRAY_VERTEX].size()
    for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
        if from[k] == null: continue
        var each: int = from[k].size() / count
        var kept = from[k].duplicate()
        kept.resize(pick.size() * each)
        for q in pick.size():
            for z in each: kept[q * each + z] = from[k][pick[q] * each + z]
        data[k] = kept
    return data


func dress(roots: Array) -> void:
    if not ResourceLoader.exists(FILE): return
    if _rows.is_empty(): _rows = load(FILE).get_meta("rows")
    for root: Node in roots:
        for piece: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
            var mesh := piece.mesh as ArrayMesh
            if mesh == null or piece.layers == 0 or mesh.has_meta(&"sera_id_mesh") or mesh.get_blend_shape_count() > 0: continue
            # The falling roof is hundreds of loose shards on their own bones: leave it whole.
            if piece.skin != null and piece.name != &"CRATE_Shell": continue
            var row: Array = _rows.get(sign_of(mesh), [])
            if row.is_empty(): continue
            var ids := ArrayMesh.new()
            var shade := ArrayMesh.new()
            for i in row.size():
                var data := points(mesh, i, row[i][2])
                var wide := mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
                data[Mesh.ARRAY_INDEX] = row[i][0]
                ids.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], row[i][1], wide)
                var coarse: PackedInt32Array = row[i][0]
                for error: float in row[i][1]:
                    if error < .021 and row[i][1][error].size() < coarse.size(): coarse = row[i][1][error]
                data[Mesh.ARRAY_INDEX] = coarse
                shade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, wide)
            mesh.set_meta(&"sera_id_mesh", ids)
            mesh.set_meta(&"opening_shade_mesh", shade)
            _marked.append(mesh)


## The coarse stand-in for one caster, made the first time it is asked for.
func shade_of(piece: MeshInstance3D) -> MeshInstance3D:
    if _shades.has(piece): return _shades[piece]
    if piece.mesh == null or not piece.mesh.has_meta(&"opening_shade_mesh"): return null
    var cast := MeshInstance3D.new()
    cast.name = "ViewShade"
    cast.mesh = piece.mesh.get_meta(&"opening_shade_mesh")
    cast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
    cast.set_meta("sera_skip_common_id_outline", true)
    cast.set_meta("FX_NO_OUTLINE", true)
    piece.add_child(cast)
    if piece.skin != null:
        cast.skin = piece.skin
        var bones := piece.get_node_or_null(piece.skeleton)
        if bones: cast.skeleton = cast.get_path_to(bones)
    _shades[piece] = cast
    return cast


func undress() -> void:
    for mesh in _marked:
        for key: StringName in [&"sera_id_mesh", &"opening_shade_mesh"]:
            if mesh.has_meta(key): mesh.remove_meta(key)
    _marked.clear()
    for piece in _shades:
        if is_instance_valid(_shades[piece]): _shades[piece].queue_free()
    _shades.clear()
