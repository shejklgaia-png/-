extends RefCounted
## 重機戦だけの可視面。共通の番号を使い、塗りと同じ面・同じ距離で描く。
const Kit = preload("res://mega/mega_kit.gd")
static var masked: Shader
static var opaque: Shader
var ink: ShaderMaterial
var full_ink: ShaderMaterial
var last_shader: Shader
var last_paint: ShaderMaterial
var last_lod: float

static func accepts(part: GeometryInstance3D) -> bool:
    return Kit.mine(part.material_override)

func _init(source: GeometryInstance3D, copy: GeometryInstance3D, occluder: bool) -> void:
    # mega_me と mega_face の登録後に読む。網目の要らない面では discard 自体を外す。
    if masked == null:
        masked = load("res://mega/line_id.gdshader")
        opaque = Shader.new()
        opaque.code = "#define FULL\n" + masked.code
    var ids := copy.material_override as ShaderMaterial
    var multi := source is MultiMeshInstance3D and not occluder
    if (source.material_override as ShaderMaterial).shader.get_meta(&"mega_full", false):
        full_ink = _material(opaque, ids, multi)
        copy.material_override = full_ink
    else:
        ink = _material(masked, ids, multi)
        copy.material_override = ink
    # 共通ID画面のLOD基準は1。重機の画面は3で、室内とガーディアンには個別の補正もある。
    _match_lod(source, copy)
    copy.custom_aabb = source.custom_aabb

func _match_lod(source: GeometryInstance3D, copy: GeometryInstance3D) -> void:
    last_lod = source.lod_bias
    copy.lod_bias = last_lod / maxf(source.get_viewport().mesh_lod_threshold, 0.001)

static func _material(shader: Shader, ids: ShaderMaterial, multi: bool) -> ShaderMaterial:
    var mat := ShaderMaterial.new()
    mat.shader = shader
    mat.set_shader_parameter("multi", multi)
    if multi:
        for key in ["mesh_id_base", "use_instance_ids", "role_code", "player_tag"]:
            mat.set_shader_parameter(key, ids.get_shader_parameter(key))
    else:
        mat.set_shader_parameter("encoded_id", ids.get_shader_parameter("encoded_id"))
    return mat

func sync(source: GeometryInstance3D, copy: GeometryInstance3D) -> bool:
    # near / unseen は描画層だけ、glue は元の板の描画距離だけを切る。
    if (source.layers & 1) == 0 or (source.visibility_range_end > 0.0 and source.visibility_range_end <= 0.01):
        return false
    if source.lod_bias != last_lod: _match_lod(source, copy)
    var paint := source.material_override as ShaderMaterial
    if paint == null or paint.shader == null:
        return false
    if paint != last_paint or paint.shader != last_shader:
        if not Kit.mine(paint):
            return false
        last_paint = paint
        last_shader = paint.shader
        if last_shader.get_meta(&"mega_full", false):
            if full_ink == null:
                full_ink = _material(opaque, ink, ink.get_shader_parameter("multi"))
            copy.material_override = full_ink
        else:
            if ink == null:
                ink = _material(masked, full_ink, full_ink.get_shader_parameter("multi"))
            var solid: Variant = paint.get_shader_parameter("solid")
            ink.set_shader_parameter("solid", solid if solid != null else 0.0)
            copy.material_override = ink
        # 奥の床・壁は、色の描画と同じく手前の部品を描いた後に回す。
        copy.material_override.render_priority = paint.render_priority
    return true
