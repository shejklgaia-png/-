extends Node3D
## 割れて飛んだ装甲と、割れた所から散る火花、立ちのぼる黒い煙。見た目だけで、当たりにも狙いにも関わらない。
## 外れた部品は、まとめて描く表(kite_look.gd)の置き場所だけを、こちらの節へ付け替える。描く回数は増えない。
## 火花は短い棒を並べ、全部を1回で描く。出ていない間は描かない。
const GRAVITY := 21.0
const Smoke := preload("res://kite_gate/kite_smoke.gd")
const LIE := 6.5            # 床に残る秒。過ぎたら土煙にまぎれて消える
const STICKS := 72
const HOT := [Color("fffbe6"), Color("fff0b4"), Color("dff1ff")]

## 1つの外れた塊。形は、始めに測った端の点だけで床に当てる
class Chunk:
    var node: Node3D
    var corners := PackedVector3Array()
    var speed := Vector3.ZERO
    var spin := Vector3.ZERO
    var bulk := 0.3           # 回りにくさ(質量1あたり)
    var age := 0.0
    var still := 0.0
    var loud := true

var landed: Array = []         # 床に着いた所と強さ。戦闘側が読んで土煙と揺れを出し、消す
var gone: Array[Vector3] = []      # 消える所
var _chunks: Array[Chunk] = []
var _bits: Array[Dictionary] = []
var _many := MultiMesh.new()
var _drawn := MultiMeshInstance3D.new()
var _dice := RandomNumberGenerator.new()
var _due := {}
var _smoke := Smoke.new()
var _tips := {}            # 部品 -> 端の点。戦いの始めに測っておき、壊れた瞬間には形を読まない
static var _ways := PackedVector3Array()


func _init() -> void:
    name = "KiteWreck"
    top_level = true
    _dice.seed = 20261231
    var stick := BoxMesh.new()
    stick.size = Vector3.ONE
    _many.transform_format = MultiMesh.TRANSFORM_3D
    _many.use_colors = true
    _many.mesh = stick
    _many.instance_count = STICKS
    _many.visible_instance_count = 0
    var paint := StandardMaterial3D.new()
    paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    paint.vertex_color_use_as_albedo = true
    paint.vertex_color_is_srgb = true
    _drawn.name = "ViewSparks"
    _drawn.multimesh = _many
    _drawn.material_override = paint
    _drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _drawn.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    _drawn.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 60, 400))
    _drawn.visible = false
    add_child(_drawn)
    add_child(_smoke)


## 外れる事がある部品の、端の点を測る
func learn(tops: Array) -> void:
    if _ways.is_empty():
        for x in 3:
            for y in 3:
                for z in 3:
                    if x != 1 or y != 1 or z != 1:
                        _ways.append(Vector3(x - 1, y - 1, z - 1).normalized())
    for top: Node in tops:
        for part in [top] + top.find_children("*", "MeshInstance3D", true, false):
            if part is MeshInstance3D and not _tips.has(part):
                var points := PackedVector3Array()
                for s in part.mesh.get_surface_count():
                    points.append_array(part.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
                _tips[part] = _ends(points)


static func _ends(points: PackedVector3Array) -> PackedVector3Array:
    var out := PackedVector3Array()
    for way in _ways:
        var best := points[0]
        for p in points:
            if p.dot(way) > best.dot(way):
                best = p
        if not out.has(best):
            out.append(best)
    return out


## top と、その下の見えている部品を、機体から外して落とす。speed は飛び出す速さ、spin は回る向きと速さ
func shed(look: Node, top: Node3D, speed: Vector3, spin: Vector3, skip: Array = []) -> void:
    var parts: Array = []
    for node in ([top] if top is MeshInstance3D else []) + top.find_children("*", "MeshInstance3D", true, false):
        if (node as Node3D).is_visible_in_tree() and not node in skip:
            parts.append(node)
    if parts.is_empty():
        return
    var box := AABB()
    var first := true
    for part: MeshInstance3D in parts:
        var here: AABB = part.global_transform * part.mesh.get_aabb()
        box = here if first else box.merge(here)
        first = false
    var chunk := Chunk.new()
    chunk.node = Node3D.new()
    chunk.node.name = "Shed_" + String(top.name)
    chunk.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
    add_child(chunk.node)
    chunk.node.global_position = box.get_center()
    chunk.node.reset_physics_interpolation()
    look.cast_off(parts, chunk.node)
    var every := PackedVector3Array()
    for part: MeshInstance3D in parts:
        for p: Vector3 in _tips[part]:
            every.append(part.global_transform * p - box.get_center())
    chunk.corners = _ends(every)
    chunk.bulk = maxf(0.05, box.size.length_squared() * 0.055)
    chunk.speed = speed
    chunk.spin = spin
    _chunks.append(chunk)


func spray(at: Vector3, way: Vector3, count: int, power: float) -> void:
    for i in count:
        if _bits.size() >= STICKS:
            _bits.pop_front()
        var out := (way + Vector3(_dice.randfn(0, 0.55), _dice.randfn(0.1, 0.45), _dice.randfn(0, 0.55))).normalized()
        _bits.append({"at": at, "to": out * power * _dice.randf_range(0.45, 1.25), "age": 0.0, "life": _dice.randf_range(0.22, 0.62), "wide": _dice.randf_range(0.020, 0.036), "ink": HOT[_dice.randi() % 3]})


## 断面から、間を置いてばらばらに散る。key ごとに別の間。every は平均の秒
func leak(key: String, at: Vector3, way: Vector3, every: float, dt: float, much := 1.0) -> bool:
    _due[key] = float(_due.get(key, every * 0.5)) - dt
    if _due[key] > 0.0:
        return false
    _due[key] = every * _dice.randf_range(0.35, 1.7)
    spray(at, way, roundi(_dice.randi_range(3, 8) * much), 3.4 * sqrt(much))
    return true


## 割れた所から、戦いが終わるまで黒い煙を出し続ける。機体の後ろ側から出すので、予備動作は隠れない
func smoulder(joint: Node3D, at: Vector3, bulk: float) -> void:
    _smoke.open(joint, at, bulk)


## 機体が画面の外にいる間は、煙も止める
func breathe(dt: float, on: bool) -> void:
    _smoke.advance(dt, on)


func turn() -> bool:
    return _dice.randi() % 2 == 0


func advance(dt: float, floor_y: float) -> void:
    for i in range(_chunks.size() - 1, -1, -1):
        var c := _chunks[i]
        c.age += dt
        if c.age > LIE:
            gone.append(c.node.global_position)
            c.node.hide()      # 消さずに隠す。表がまだこの節を見ている
            _chunks.remove_at(i)
            continue
        if c.still < 0.35:
            _tumble(c, dt, floor_y)
    for i in range(_bits.size() - 1, -1, -1):
        var b: Dictionary = _bits[i]
        b.age += dt
        if b.age >= b.life:
            _bits.remove_at(i)
            continue
        b.to.y -= 15.0 * dt
        b.at += b.to * dt
        if b.at.y < floor_y + 0.02 and b.to.y < 0.0:
            b.at.y = floor_y + 0.02
            b.to = Vector3(b.to.x * 0.6, -b.to.y * 0.35, b.to.z * 0.6)
    _draw()


## 角で床に当たり、当たった所を支点に倒れて転がる
func _tumble(c: Chunk, dt: float, floor_y: float) -> void:
    for half in 2:
        var h := dt * 0.5
        c.speed.y -= GRAVITY * h
        c.node.global_position += c.speed * h
        var turn := c.spin.length()
        if turn > 0.0001:
            c.node.global_basis = (Basis(c.spin / turn, turn * h) * c.node.global_basis).orthonormalized()
        var deep := 0.0
        for corner in c.corners:
            var arm := c.node.global_basis * corner
            var sunk := floor_y - (c.node.global_position.y + arm.y)
            if sunk <= 0.0:
                continue
            deep = maxf(deep, sunk)
            var v := c.speed + c.spin.cross(arm)
            if v.y >= 0.0:
                continue
            if c.loud and v.y < -2.2:
                c.loud = false
                landed.append([c.node.global_position + Vector3(arm.x, arm.y, arm.z), clampf(-v.y / 9.0, 0.3, 1.0)])
            var up := Vector3.UP
            var push := -(1.12 if v.y < -1.5 else 1.0) * v.y / (1.0 + arm.cross(up).length_squared() / c.bulk)
            _knock(c, arm, up * push)
            var slide := Vector3(v.x, 0.0, v.z)
            var grip := minf(slide.length() / (1.0 + arm.length_squared() / c.bulk), push * 0.55)
            if slide.length() > 0.001:
                _knock(c, arm, -slide.normalized() * grip)
        c.node.global_position.y += deep * 0.6
    c.spin *= exp(-dt * 0.9)
    c.speed *= exp(-dt * 0.25)
    c.still = c.still + dt if c.speed.length() < 0.55 and c.spin.length() < 0.6 else 0.0


func _knock(c: Chunk, arm: Vector3, push: Vector3) -> void:
    c.speed += push
    c.spin += arm.cross(push) / c.bulk


func _draw() -> void:
    _drawn.visible = not _bits.is_empty()
    _many.visible_instance_count = _bits.size()
    for i in _bits.size():
        var b: Dictionary = _bits[i]
        var way: Vector3 = b.to
        var long := clampf(way.length() * 0.055, 0.06, 0.42)
        var fade: float = 1.0 - smoothstep(0.55, 1.0, b.age / b.life)
        var z := way.normalized() if way.length_squared() > 0.0001 else Vector3.UP
        var x := z.cross(Vector3.RIGHT if absf(z.y) > 0.9 else Vector3.UP).normalized()
        _many.set_instance_transform(i, Transform3D(Basis(x * b.wide * fade, z.cross(x) * b.wide * fade, z * long), b.at))
        _many.set_instance_color(i, b.ink)


func clear() -> void:
    for c in _chunks:
        c.node.hide()
    _chunks.clear()
    _bits.clear()
    _draw()
