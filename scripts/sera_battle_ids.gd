extends RefCounted
## 輪郭用の番号だけを束ねる。元の可動部品と当たり判定には触れない。
## 更新336の通常時・移動・攻撃中の10場面で、画面・線・部品番号がすべて同じだった戦闘に限る。
const ALLOWED := {
    "res://downburst_gate/downburst_battle.tscn": true,
    "res://quadtwin_gate/quadtwin_battle.tscn": true,
}
const OPEN = preload("res://shaders/sera_scene_visible_id_open.gdshader")
const MAX_PARTS := 32
const CODE := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
uniform vec4 pose[128];
varying flat vec3 tag;
void vertex() {
    int i = int(UV.x + 0.5) * 4;
    vec4 a = pose[i], b = pose[i+1], c = pose[i+2];
    MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(a.xyz, 0.0), vec4(b.xyz, 0.0), vec4(c.xyz, 0.0), pose[i+3]);
    tag = vec3(a.w, b.w, c.w);
}
void fragment() {
    ALBEDO = tag;
}
"""
var _parts := {}
var _rows := PackedVector4Array()
var _batch: MeshInstance3D
var _tried := false


func owns(key: int) -> bool:
    return _parts.has(key)


func clear() -> void:
    for item: Array in _parts.values():
        if is_instance_valid(item[0]):
            (item[0] as MeshInstance3D).layers = 1
    _parts.clear()
    if is_instance_valid(_batch):
        _batch.hide()
        _batch.queue_free()
    _batch = null
    _tried = false


# 姿勢は元の番号用コピーと同じフレームの値。装備の交換・非表示・鏡映時は単独描画へ戻す。
func sync(view: SubViewport, records: Dictionary, drawn: Dictionary) -> void:
    if not _tried:
        _build(view, records, drawn)
        _tried = true
    if _batch == null:
        return
    var i := 0
    for key in _parts:
        var item: Array = _parts[key]
        if not is_instance_valid(item[0]):
            clear()
            _tried = true
            return
        var node := item[0] as MeshInstance3D
        if not is_instance_valid(node) or not drawn.has(key) or not records.has(key) or node.mesh != item[1] \
                or node.material_override != item[2] or node.skin != null or node.global_basis.determinant() <= 0.0:
            clear()
            _tried = true
            return
        var t: Transform3D = records[key][2]
        var id: Vector3 = item[3]
        _rows[i] = Vector4(t.basis.x.x, t.basis.x.y, t.basis.x.z, id.x)
        _rows[i+1] = Vector4(t.basis.y.x, t.basis.y.y, t.basis.y.z, id.y)
        _rows[i+2] = Vector4(t.basis.z.x, t.basis.z.y, t.basis.z.z, id.z)
        _rows[i+3] = Vector4(t.origin.x, t.origin.y, t.origin.z, 1.0)
        i += 4
    (_batch.material_override as ShaderMaterial).set_shader_parameter(&"pose", _rows)


func _build(view: SubViewport, records: Dictionary, drawn: Dictionary) -> void:
    # 自機の固定形状だけ。敵、骨で変形するもの、別の番号方式、特殊な頂点変換は元のまま。
    for key in drawn:
        var r: Array = records.get(key, [])
        if r.is_empty() or not r[4] or not r[5] or not r[6] or r[7]:
            continue
        var node := r[1] as MeshInstance3D
        var mesh := node.mesh as ArrayMesh
        var mat := node.material_override as ShaderMaterial
        if mat == null or mat.shader != OPEN or mesh == null or node.skin != null or node.layers != 1 \
                or mesh.get_surface_count() != 1 or mesh.get_blend_shape_count() != 0 \
                or mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_BONES or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES \
                or node.global_basis.determinant() <= 0.0:
            continue
        _parts[key] = [node, mesh, mat, mat.get_shader_parameter(&"encoded_id")]
        if _parts.size() == MAX_PARTS:
            break
    if _parts.size() < 2:
        _parts.clear()
        return
    var points := PackedVector3Array()
    var joints := PackedVector2Array()
    var order := PackedInt32Array()
    var j := 0
    for item: Array in _parts.values():
        var arrays := (item[1] as ArrayMesh).surface_get_arrays(0)
        var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var first := points.size()
        var tags := PackedVector2Array()
        tags.resize(v.size())
        tags.fill(Vector2(j, 0))
        joints.append_array(tags)
        points.append_array(v)
        if arrays[Mesh.ARRAY_INDEX] == null:
            for n in v.size():
                order.append(first + n)
        else:
            for n: int in arrays[Mesh.ARRAY_INDEX]:
                order.append(first + n)
        j += 1
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = points
    data[Mesh.ARRAY_TEX_UV] = joints
    data[Mesh.ARRAY_INDEX] = order
    var merged := ArrayMesh.new()
    merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
    var paint := ShaderMaterial.new()
    paint.shader = Shader.new()
    paint.shader.code = CODE
    _rows.resize(4 * MAX_PARTS)
    _batch = MeshInstance3D.new()
    _batch.mesh = merged
    _batch.material_override = paint
    _batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _batch.extra_cull_margin = 1000.0
    view.add_child(_batch)
    for item: Array in _parts.values():
        (item[0] as MeshInstance3D).layers = 0
