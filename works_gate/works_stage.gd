extends "res://scripts/sera_battle_stage.gd"
## 白色工廠の舞台。形・光・陰は models/stage.res に計算済み。描くのは
##  床    : 24mで繰り返す並び。カメラに近い12m角は溝や格子まである形、離れると同じ絵の平らな形。世界に固定
##  輪    : 縁石、軌道、つり枠、柱、炉、棚など。22.5度ごとに分け、映らない分は描かれない
##  動く物: 組み立て腕、台車、クレーン、換気扇、火花。1区画1枚、動きは頂点の計算だけ
## 輪と遠景は、戦いの中心から14m離れた分だけ付いてくる(今までの遠景と同じ)。
const BOOK := "res://works_gate/models/stage.res"
const LOOK := preload("res://works_gate/works_stage.gdshader")
const GROUND := preload("res://works_gate/works_stage_floor.gdshader")
const MOVE := preload("res://works_gate/works_stage_moving.gdshader")
const PLATE := 12.0          # 床の1区画
const EDGE := 33.5           # 縁石の下まで床を敷く
const NEAR := 10.5           # この距離より近くにかかる区画は、溝まである形
const MIDDLE := 27.0
const HORIZON := Color("#697276")

var _rim: Node3D
var _shape: Dictionary = {}
var _plan: Array = []
var _tiles: Dictionary = {}  # 区画の番地 -> {段, 部品}
var _spare: Array[MeshInstance3D] = []
var _look: ShaderMaterial
var _floor_look: ShaderMaterial
var _move: ShaderMaterial
var _seen_from := Vector3.INF
var _laid_at := Vector3.INF
var _parts: Array[MeshInstance3D] = []           # 輪の部品と、上から見た輪郭(輪の中心から)
var _outlines: Array[PackedVector2Array] = []


static func make(battle: Node) -> Node3D:
    var stage: Node3D = load("res://works_gate/works_stage.gd").new()
    stage.build(Areas.area("works"), 0)
    return stage


func build(which: Dictionary, _order: int) -> void:
    name = "BattleStage"
    set_meta("sera_no_view_edges", true)
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    area = which
    _sky = HORIZON
    var book: Resource = load(_book())
    for i in book.names.size():
        _shape[book.names[i]] = book.meshes[i]
    _plan = book.meta.plan
    _look = ShaderMaterial.new()
    _look.shader = LOOK
    _look.render_priority = 1
    _floor_look = ShaderMaterial.new()
    _floor_look.shader = GROUND
    _floor_look.render_priority = 1
    _move = ShaderMaterial.new()
    _move.shader = MOVE
    for material: ShaderMaterial in [_look, _floor_look, _move]:
        material.set_shader_parameter("horizon", _vec(HORIZON))
        material.set_shader_parameter("top", _vec(which["top"]))
    _move.set_shader_parameter("pose", Vector2(book.meta.arm[0], book.meta.arm[1]))
    _rim = Node3D.new()
    _rim.name = "WorksRing"
    add_child(_rim)
    _hang("far", 0.0, _look).material_override = _behind()
    for k in 8:
        # 45度の向きの種(奇数)は、形の方がはじめから回してある
        var turn := -45.0 * float(k - k % 2)
        for half in 2:
            _hang("ring_%d%d" % [k % 4, half], turn, _look)
        _hang("move_%d" % (k % 4), turn, _move)
        _hang("carts_%d" % (k % 2), turn, _move)
    for node: MeshInstance3D in _rim.get_children():
        var flat: Array = book.meta.hulls.get(str(node.mesh.resource_name), [])
        if flat.is_empty():
            continue
        var outline := PackedVector2Array()
        for i in range(0, flat.size(), 2):
            outline.append(Vector2(flat[i], flat[i + 1]).rotated(-node.rotation.y))
        _parts.append(node)
        _outlines.append(outline)
    _lay(Vector3(0.0, 3.0, 6.0))


## 形の読み先。面数の違う版(works_million_*.gd)は、ここだけを替える
func _book() -> String:
    return BOOK


func _process(_delta: float) -> void:
    if is_instance_valid(follow):
        settle()


## 輪と床を、今のカメラと自機に合わせる。
func settle() -> void:
    var at := follow.get_global_transform_interpolated().origin
    var camera := get_viewport().get_camera_3d()
    var eye := at + Vector3(0.0, 3.0, 6.0)
    if camera != null:
        eye = camera.global_position
        at = (at + eye) * 0.5
    var gap := Vector3(at.x - _rim.position.x, 0.0, at.z - _rim.position.z)
    var far := gap.length()
    if far > SLACK:
        _rim.position += gap * ((far - SLACK) / far)
    if eye.distance_squared_to(_seen_from) > 1.0 or _rim.position.distance_squared_to(_laid_at) > 0.25:
        _lay(eye)
    if camera != null:
        _hide_unseen(camera)


## 輪は扇形なので、四角い箱での判定だと映らない分まで描かれる。画面の左右の面の外にある部品を自分で外す。
func _hide_unseen(camera: Camera3D) -> void:
    var planes := camera.get_frustum()
    var sides: Array[Vector3] = []
    for side: int in [2, 4]:
        var plane: Plane = planes[side]
        # 高さ(0〜19m)でずれる分と、1mの余裕を見込む
        var slack := minf(0.0, plane.normal.y * 19.0) - 1.0
        sides.append(Vector3(plane.normal.x, plane.normal.z, plane.d - plane.normal.x * _rim.position.x - plane.normal.z * _rim.position.z - slack))
    for i in _parts.size():
        var seen := true
        for side in sides:
            var out := true
            for point in _outlines[i]:
                if point.x * side.x + point.y * side.y < side.z:
                    out = false
                    break
            if out:
                seen = false
                break
        if _parts[i].visible != seen:
            _parts[i].visible = seen


## 縁石の内側へ床を敷き、カメラからの近さで形の細かさを選ぶ。
func _lay(eye: Vector3) -> void:
    _seen_from = eye
    _laid_at = _rim.position
    var middle := _rim.position
    var keep := {}
    var span := int(ceilf(EDGE / PLATE)) + 1
    var cx := roundi(middle.x / PLATE)
    var cz := roundi(middle.z / PLATE)
    for z in range(cz - span, cz + span + 1):
        for x in range(cx - span, cx + span + 1):
            var spot := Vector2(x * PLATE, z * PLATE)
            var side := Vector2(maxf(absf(spot.x - middle.x) - PLATE * 0.5, 0.0), maxf(absf(spot.y - middle.z) - PLATE * 0.5, 0.0))
            if side.length() > EDGE:
                continue
            var off := Vector2(maxf(absf(spot.x - eye.x) - PLATE * 0.5, 0.0), maxf(absf(spot.y - eye.z) - PLATE * 0.5, 0.0)).length()
            var place := Vector2i(x, z)
            var was: int = _tiles[place].level if _tiles.has(place) else -1
            # 切り替えの境目で行ったり来たりしないよう、今の段を少しだけひいきする
            var level := 0 if off < NEAR + (1.5 if was == 0 else 0.0) else (1 if off < MIDDLE + (2.0 if was == 1 else 0.0) else 2)
            keep[place] = true
            if was == level:
                continue
            _clear(place)
            _tiles[place] = {level = level, nodes = _tile(x, z, level)}
    for place: Vector2i in _tiles.keys():
        if not keep.has(place):
            _clear(place)
            _tiles.erase(place)


func _tile(x: int, z: int, level: int) -> Array[MeshInstance3D]:
    var out: Array[MeshInstance3D] = []
    var home := Vector3(x * PLATE, 0.0, z * PLATE)
    var tx := posmod(x, 2)
    var tz := posmod(z, 2)
    if level > 0:
        out.append(_piece("%s_%d%d" % ["mid" if level == 1 else "far", tx, tz], Transform3D(Basis.IDENTITY, home)))
        return out
    for j in 2:
        for i in 2:
            var cell: Array = _plan[tz * 2 + j][tx * 2 + i]
            out.append(_piece("near_" + str(cell[0]), Transform3D(Basis(Vector3.UP, PI * 0.5 * float(cell[1])), home + Vector3(6.0 * i - 3.0, 0.0, 6.0 * j - 3.0))))
    return out


func _piece(shape: String, where: Transform3D) -> MeshInstance3D:
    var node: MeshInstance3D
    if _spare.is_empty():
        node = _node("WorksFloor")
        node.material_override = _floor_look
        add_child(node)
    else:
        node = _spare.pop_back()
        node.visible = true
    node.mesh = _shape[shape]
    node.transform = where
    return node


func _clear(place: Vector2i) -> void:
    if _tiles.has(place):
        for node: MeshInstance3D in _tiles[place].nodes:
            node.visible = false
            _spare.append(node)
        _tiles[place].nodes = [] as Array[MeshInstance3D]


func _hang(shape: String, turn: float, material: Material) -> MeshInstance3D:
    var node := _node("WorksFloor_" + shape)
    node.mesh = _shape[shape]
    node.material_override = material
    node.rotation_degrees.y = turn
    _rim.add_child(node)
    return node


func _node(label: String) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = label
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    return node


## 遠景と空は、手前の物のあとに描く。
func _behind() -> ShaderMaterial:
    var out: ShaderMaterial = _look.duplicate()
    out.render_priority = 2
    return out


func _vec(tone: Color) -> Vector3:
    return Vector3(tone.r, tone.g, tone.b)
