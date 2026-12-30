extends MeshInstance3D
## 厚みのある、透ける斬撃。今の斬撃(scripts/sword_trail.gd)の弧の道、時刻、粒はそのまま使い、
## 絵を貼った板の代わりに、外が薄い刃、中央が厚い稜線、内が薄い尾の立体を出す。100万最適化版だけで使う。
## 弧の中心線。元の絵(v35_cutout_frames/white_4.png)のいちばん白い所を、絵の上の位置(0〜1)で33点に取った
const LINE := [Vector2(0.1279, 0.7244), Vector2(0.1422, 0.6937), Vector2(0.1572, 0.6635), Vector2(0.1731, 0.6337), Vector2(0.1899, 0.6044), Vector2(0.2078, 0.5757), Vector2(0.2267, 0.5477), Vector2(0.2468, 0.5205),
    Vector2(0.2682, 0.4944), Vector2(0.2909, 0.4694), Vector2(0.3151, 0.4458), Vector2(0.3408, 0.4239), Vector2(0.3680, 0.4039), Vector2(0.3968, 0.3861), Vector2(0.4270, 0.3711), Vector2(0.4586, 0.3591), Vector2(0.4913, 0.3506), Vector2(0.5247, 0.3461), Vector2(0.5585, 0.3461), Vector2(0.5919, 0.3506), Vector2(0.6245, 0.3597), Vector2(0.6555, 0.3731), Vector2(0.6846, 0.3901), Vector2(0.7118, 0.4101), Vector2(0.7370, 0.4326), Vector2(0.7604, 0.4570), Vector2(0.7820, 0.4830), Vector2(0.8022, 0.5101), Vector2(0.8210, 0.5381), Vector2(0.8387, 0.5670), Vector2(0.8552, 0.5964), Vector2(0.8709, 0.6263), Vector2(0.8857, 0.6567)]
const REACH := [0.10, 0.30, 0.52, 0.78, 1.08]      ## 元の絵が替わる時刻に、弧がどこまで伸びているか
const FADE_FROM := 0.255                          ## 元の絵が薄れ始める時刻
const EDGE := 0.056                               ## 刃の側の幅(m)
const TAIL := 0.082                               ## 尾の側の幅(m)
const HALF := 0.040                               ## 厚みの半分(m)
const ROWS := 40

var _trail: Node3D
var _paint := ShaderMaterial.new()


static func attach(trail: Node3D) -> Node3D:
    var blade: Node3D = load("res://works_gate/works_slim_slash.gd").new()
    blade.name = "GlassSlash"
    blade.call("_fit", trail)
    return blade


func _fit(trail: Node3D) -> void:
    _trail = trail
    _paint.shader = preload("res://works_gate/works_slim_slash.gdshader")
    _paint.render_priority = preload("res://scripts/render_order_policy.gd").SLASH_SURFACE
    mesh = _blade()
    material_override = _paint
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    trail.show_lens = false
    trail.flat_mesh.visible = false
    trail.flat_shapes.clear()      # 隠した板と膨らみの形は、作らせない(陰の計算に、1振りで8回、毎回 0.4〜0.7ms かかる)
    trail.lens_shapes.clear()
    trail.effect_root.add_child(self)


## 出る時と消える時は、元の斬撃(effect_root)の出し入れに従う
func _process(_delta: float) -> void:
    if not is_visible_in_tree():
        return
    var t: float = _trail.last_clip_time
    var times: Array = _trail.HEAD_TIMES
    var head: float = REACH[4]
    for i in 4:
        if t < times[i + 1]:
            head = lerpf(REACH[i], REACH[i + 1], clampf((t - times[i]) / (times[i + 1] - times[i]), 0.0, 1.0))
            break
    var gone := clampf((t - FADE_FROM) / (_trail.END_TIME - FADE_FROM), 0.0, 1.0)
    _paint.set_shader_parameter(&"head", head)
    _paint.set_shader_parameter(&"tail", gone * 0.8)
    _paint.set_shader_parameter(&"thin", 1.0 - gone * gone)
    _paint.set_shader_parameter(&"tint", Color(1.0, 0.36, 0.36) if _trail.use_red_palette else Color.WHITE)


func _at(s: float) -> Vector2:
    var x := clampf(s, 0.0, 1.0) * (LINE.size() - 1)
    var i := mini(int(x), LINE.size() - 2)
    return (LINE[i] as Vector2).lerp(LINE[i + 1], x - i)


## 断面が6角の刃。480三角形。UV = (弧の位置、断面の位置 -1刃先 0稜線 1尾)、CUSTOM0 = その位置の中心線
func _blade() -> ArrayMesh:
    var side: float = _trail.SIDE_LENGTH
    var hot := Color.WHITE
    var mid := Color(0.97, 0.99, 1.0, 0.80)
    var deep := Color(0.80, 0.87, 0.93, 0.72)
    var tones := [hot, mid, deep, deep, mid, hot]
    var across := [Vector2(-1, -0.6), Vector2(-0.6, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, -0.6), Vector2(-0.6, -1)]
    var ring := [Vector2(EDGE, 0), Vector2(EDGE * 0.62, HALF * 0.30), Vector2(0, HALF), Vector2(-TAIL, 0), Vector2(0, -HALF), Vector2(EDGE * 0.62, -HALF * 0.30)]
    var rows := []
    for i in ROWS + 1:
        var s := i / float(ROWS)
        var at := (_at(s) - Vector2(0.5, 0.5)) * side
        var way := (_at(s + 0.02) - _at(s - 0.02)).normalized()
        var out := Vector2(way.y, -way.x)      # 弧の外(ふくらんだ側)
        var full := pow(maxf(sin(PI * pow(s, 0.92)), 0.0), 0.72)
        var row := []
        for q: Vector2 in ring:
            var p := at + out * q.x * full
            row.append(Vector3(p.x, q.y * full, p.y))
        rows.append([row, Vector3(at.x, 0.0, at.y), s])
    var points := PackedVector3Array()
    var normals := PackedVector3Array()
    var uvs := PackedVector2Array()
    var colors := PackedColorArray()
    var cores := PackedFloat32Array()
    for i in ROWS:
        for k in 6:
            var m := (k + 1) % 6
            var corners := [[rows[i], k, across[k].x], [rows[i + 1], k, across[k].x], [rows[i + 1], m, across[k].y], [rows[i], m, across[k].y]]
            var v := corners.map(func(e: Array) -> Vector3: return e[0][0][e[1]])
            var n: Vector3 = (v[2] - v[0]).cross(v[3] - v[1])
            n = n.normalized() if n.length() > 1e-9 else Vector3.UP
            var outward: Vector3 = (v[0] + v[1] + v[2] + v[3]) / 4.0 - (rows[i][1] + rows[i + 1][1]) / 2.0
            var flip := n.dot(outward) < 0.0
            for j: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
                var core: Vector3 = corners[j][0][1]
                points.append(v[j])
                normals.append(-n if flip else n)
                uvs.append(Vector2(corners[j][0][2], corners[j][2]))
                colors.append(tones[k])
                cores.append_array([core.x, core.y, core.z])
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = points
    data[Mesh.ARRAY_NORMAL] = normals
    data[Mesh.ARRAY_TEX_UV] = uvs
    data[Mesh.ARRAY_COLOR] = colors
    data[Mesh.ARRAY_CUSTOM0] = cores
    var shape := ArrayMesh.new()
    shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
    return shape
