extends MultiMeshInstance3D
## 自機とボスの、体の形をした足元の影。今の楕円2枚(1,536三角形、2回の描く命令)の代わり。
## 描く部品の箱を関節ごとに1つずつ取り、角を落とした塊を当てはめる。毎コマ送るのは、並びを1本にまとめた1回だけ。
const PAINT := preload("res://works_gate/works_shadow.gdshader")
const NAME := "ViewWorks"
const SMALL := 0.16            ## これより小さい部品は影に数えない(持ち主の一番長い辺に対する割合)

var _parts: Array[Node3D] = []
var _boxes: Array[Transform3D] = []
var _line := PackedFloat32Array()
var _groups: Array[Node3D] = []


func _init() -> void:
    name = "WorksShadow"
    top_level = true
    process_priority = 95      # 機体の姿勢が決まった後
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    set_meta(&"sera_no_view_edges", true)
    material_override = ShaderMaterial.new()
    (material_override as ShaderMaterial).shader = PAINT
    material_override.render_priority = -20


## 影を落とす物を足す。形が付いた後に呼ぶ
func add_caster(root: Node3D) -> void:
    if root == null or _groups.has(root):
        return
    _groups.append(root)
    var bounds := {}
    var longest := 0.0
    for part: Node3D in root.find_children(NAME + "*", "Node3D", true, false):
        var box: AABB = part.get_meta(&"works_box")
        bounds[part] = box
        longest = maxf(longest, box.get_longest_axis_size())
    # ハイの自機には工廠用の印がない。出撃時に装備中のメッシュだけを拾い、
    # 大剣や長柄の長さで頭や手足の影が省かれないよう、機体の部品を基準にする。
    if bounds.is_empty() and root.has_method("get_equipment_visible_meshes"):
        for slot: String in preload("res://scripts/sera_equipment.gd").SLOTS:
            for piece: MeshInstance3D in root.call("get_equipment_visible_meshes", slot):
                if piece.mesh == null or piece.layers == 0:
                    continue
                var box := piece.mesh.get_aabb()
                bounds[piece] = box
                if slot in ["head", "torso", "arms", "legs"]:
                    longest = maxf(longest, box.get_longest_axis_size())
    for part: Node3D in bounds:
        var box: AABB = bounds[part]
        if box.get_longest_axis_size() < longest * SMALL:
            continue
        _parts.append(part)
        _boxes.append(Transform3D(Basis.from_scale(box.size * 0.5), box.get_center()))
    if bounds.is_empty():
        return
    var many := MultiMesh.new()
    many.transform_format = MultiMesh.TRANSFORM_3D
    many.mesh = _solid()
    many.instance_count = _parts.size()
    multimesh = many
    _line.resize(_parts.size() * 12)
    custom_aabb = AABB(Vector3(-200, -1, -200), Vector3(400, 3, 400))


func _solid() -> ArrayMesh:
    return _block()


## 縦横高さが -1〜1 の、角を落とした塊(44三角形)
static func _block() -> ArrayMesh:
    const IN := 0.62
    var spots := PackedVector3Array()
    for axis in 3:
        for side: float in [-1.0, 1.0]:
            for q: Vector2 in [Vector2(-IN, -IN), Vector2(IN, -IN), Vector2(IN, IN), Vector2(-IN, IN)]:
                var p := Vector3.ZERO
                p[axis] = side
                p[(axis + 1) % 3] = q.x
                p[(axis + 2) % 3] = q.y
                spots.append(p)
    var kit := SurfaceTool.new()
    kit.begin(Mesh.PRIMITIVE_TRIANGLES)
    # 凸の形なので、3点の組のうち、残り全部が片側にある物が面になる
    var n := spots.size()
    var seen := {}
    for a in n:
        for b in range(a + 1, n):
            for c in range(b + 1, n):
                var normal := (spots[b] - spots[a]).cross(spots[c] - spots[a])
                if normal.length_squared() < 0.000001:
                    continue
                normal = normal.normalized()
                var level := normal.dot(spots[a])
                if level < 0.0:
                    normal = -normal
                    level = -level
                var key := Vector3i((normal * 1000.0).round())      # 文字にすると -0 と 0 が別の面になる
                if seen.has(key):
                    continue
                var ring: Array[int] = []
                var good := true
                for k in n:
                    var d := normal.dot(spots[k]) - level
                    if d > 0.0001:
                        good = false
                        break
                    if d > -0.0001:
                        ring.append(k)
                if not good:
                    continue
                seen[key] = true
                var middle := Vector3.ZERO
                for k in ring:
                    middle += spots[k] / ring.size()
                var u := (spots[ring[0]] - middle).normalized()
                var v := normal.cross(u)
                ring.sort_custom(func(i: int, j: int) -> bool:
                    var p := spots[i] - middle
                    var q := spots[j] - middle
                    return atan2(p.dot(v), p.dot(u)) > atan2(q.dot(v), q.dot(u)))
                for i in range(1, ring.size() - 1):
                    for k: int in [ring[0], ring[i], ring[i + 1]]:
                        kit.add_vertex(spots[k])
    kit.index()
    return kit.commit()


func _process(_delta: float) -> void:
    if _parts.is_empty():
        return
    var at := 0
    for i in _parts.size():
        var part := _parts[i]
        if is_instance_valid(part) and part.is_visible_in_tree():
            var t := part.get_global_transform_interpolated() * _boxes[i]
            _line[at] = t.basis.x.x
            _line[at + 1] = t.basis.y.x
            _line[at + 2] = t.basis.z.x
            _line[at + 3] = t.origin.x
            _line[at + 4] = t.basis.x.y
            _line[at + 5] = t.basis.y.y
            _line[at + 6] = t.basis.z.y
            _line[at + 7] = t.origin.y
            _line[at + 8] = t.basis.x.z
            _line[at + 9] = t.basis.y.z
            _line[at + 10] = t.basis.z.z
            _line[at + 11] = t.origin.z
        else:
            for k in 12:
                _line[at + k] = 0.0
        at += 12
    multimesh.buffer = _line
