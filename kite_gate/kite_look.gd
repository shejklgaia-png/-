extends "res://works_gate/works_ink.gd"
## カイトの見た目を、関節68個の部品ごとではなく、1枚の形で描く。関節の部品は描かずに残し(動き、当たり、狙いはそちら)、
## 毎コマの置き場所を表にして、装甲の1枚、灯りの1枚、輪郭線の番号の1枚へ渡す(works_ink.gd)。絵は部品ごとに描いた時と同じ。
const Book := preload("res://works_gate/works_mesh_book.gd")
const ARMOR := preload("res://kite_gate/kite_armor_join.gdshader")
const FINE := preload("res://kite_gate/kite_armor_fine.gdshader")
const HI := "res://kite_gate/kite_hi.res"
const LAMP := preload("res://kite_gate/kite_lamp_join.gdshader")
const LAMP_FINE := preload("res://kite_gate/kite_lamp_fine.gdshader")      # ハイ版の灯り。バイザーの奥で目が光る
const FLASH := preload("res://kite_gate/kite_flash_join.gdshader")
const RenderOrder := preload("res://scripts/render_order_policy.gd")
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
static var _books := {}
static var fine := false      # 撮影と測定の道具だけが使う。true = どの場面でもハイ版の形で描く

var _lamp_paint: ShaderMaterial
var _flash := ShaderMaterial.new()
var _lit := {}          # 光らせる部品の番号
var _flashing := false
var _pale := false


## body = 関節の部品が付いた機体。key = 形の版。2戦目からは、作った形を使い回す
static func dress(under: Node3D, body: Node3D, key: String) -> Node:
    var parts: Array = []
    for node in body.find_children("*", "MeshInstance3D", true, false):
        parts.append(node)
    var lamps := parts.filter(func(p: MeshInstance3D) -> bool: return _surfaces(p, true).size() > 0)
    if not _books.has(key):
        _books[key] = _bind(parts, lamps)
        if key == "hi":      # 装甲と輪郭線の形だけを替える。灯りはロー版と同じ形
            var detail: Resource = load(HI)
            _books[key].groups[0] = detail.groups[0]
            _books[key].ink = detail.ink
    var look: Node = load("res://kite_gate/kite_look.gd").new()
    look._wear(under, _books[key], parts + lamps, FINE if key == "hi" else ARMOR)
    for part: MeshInstance3D in parts:
        part.layers = 0
        part.set_meta(&"sera_welded", true)
    return look


static func _surfaces(part: MeshInstance3D, lamp: bool) -> Array:
    return range(part.mesh.get_surface_count()).filter(func(i: int) -> bool: return (part.mesh.surface_get_material(i) as StandardMaterial3D).emission_enabled == lamp)


static func _bind(parts: Array, lamps: Array) -> Resource:
    var book := Book.new()
    book.groups = [_whole(parts, false, false), _whole(lamps, true, false)] as Array[ArrayMesh]
    book.ink = _whole(parts, false, true)
    book.group_names = ["armor", "lamp"]
    book.group_sizes = [parts.size(), lamps.size()]
    for part: MeshInstance3D in parts + lamps:
        book.boxes.append(part.mesh.get_aabb())
    return book


## 装甲だけ、灯りだけ、または輪郭線用に全部の面を1枚へ。色、粗さ、金属の度合い、部品の番号は頂点に持たせる
static func _whole(parts: Array, lamp: bool, ink: bool) -> ArrayMesh:
    var points := PackedVector3Array()
    var normals := PackedVector3Array()
    var order := PackedInt32Array()
    var tint := PackedFloat32Array()
    var glow := PackedFloat32Array()
    var number := PackedVector2Array()
    for i in parts.size():
        var mesh: Mesh = parts[i].mesh
        var own_id := i      # 割れて飛ぶ方は、無傷の間、残る方と同じ番号。間に輪郭線を引かない
        if ink and String(parts[i].name).ends_with("_chip"):
            own_id = parts.find(parts[i].get_parent())
        for surface: int in (range(mesh.get_surface_count()) if ink else _surfaces(parts[i], lamp)):
            var arrays := mesh.surface_get_arrays(surface)
            var skin := mesh.surface_get_material(surface) as StandardMaterial3D
            var own: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
            var first := points.size()
            points.append_array(own)
            normals.append_array(arrays[Mesh.ARRAY_NORMAL])
            var color := skin.albedo_color      # この描画方式は、色を表示の色のまま塗りへ渡す
            var light := skin.emission
            for v in own.size():
                tint.append_array([color.r, color.g, color.b, float(i)])
                glow.append_array([light.r, light.g, light.b, skin.roughness])
                number.append(Vector2(own_id, i))
            for at: int in (arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(own.size()))):
                order.append(first + at)
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = points
    data[Mesh.ARRAY_INDEX] = order
    var out := ArrayMesh.new()
    if ink:
        data[Mesh.ARRAY_TEX_UV] = number
        out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
        return out
    data[Mesh.ARRAY_NORMAL] = normals
    data[Mesh.ARRAY_CUSTOM0] = tint
    if lamp:
        data[Mesh.ARRAY_CUSTOM1] = glow
    out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, FORMAT if lamp else Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
    return out


func _wear(under: Node3D, book: Resource, parts: Array, armor: Shader) -> void:
    name = "ViewInk"
    mesh = book.ink
    layers = 0
    _parts = parts
    _boxes = book.boxes
    _rows.resize(288)
    _paint.shader = PAINT
    set_meta(&"sera_id_parts", int(book.group_sizes[0]))
    set_meta(&"sera_id_paint", _paint)
    set_meta(&"sera_id_live_box", true)
    under.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON      # 表は、はっきり ON の親を基準に作る。無いと、体だけが輪郭線より1コマ遅れて描かれる
    under.add_child(self)
    _flash.shader = FLASH
    _flash.render_priority = RenderOrder.PHYSICAL_TINTED_ARMOR
    var end := 0
    for g in book.groups.size():
        end += int(book.group_sizes[g])
        var paint := ShaderMaterial.new()
        paint.shader = LAMP if book.group_names[g] == "lamp" else armor
        if book.group_names[g] == "lamp":
            _lamp_paint = paint
            if armor == FINE:
                paint.shader = LAMP_FINE
                for i in int(book.group_sizes[g]):
                    if String(parts[end - int(book.group_sizes[g]) + i].name) == "Head":
                        paint.set_shader_parameter("visor", i)
        var whole := MeshInstance3D.new()
        whole.name = "ViewJoined_" + str(book.group_names[g])
        whole.mesh = book.groups[g]
        whole.material_override = paint
        whole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        whole.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
        whole.set_meta(&"sera_welded", true)
        under.add_child(whole)
        _groups.append(whole)
        _ends.append(end)


## 斬られた赤みの塗り。戦いの始めに一度描いておくために渡す
func flash_paint() -> ShaderMaterial:
    return _flash


## 外れた部品の置き場所を、機体の関節から holder の下の印へ付け替える。描く形も回数も同じまま、表の行だけが変わる
func cast_off(nodes: Array, holder: Node3D) -> void:
    var marks := {}
    for i in _parts.size():
        var part: Node3D = _parts[i]
        if not part in nodes:
            continue
        if not marks.has(part):
            var mark := Node3D.new()
            holder.add_child(mark)
            mark.global_transform = part.global_transform
            marks[part] = mark
        _parts[i] = marks[part]
    _own.clear()


func lamp(level: float) -> void:
    _lamp_paint.set_shader_parameter("power", level)


## 斬られた部位だけを、短い間赤く重ねる。hit = その部位の部品。空なら消す
func counter(hit: Array) -> void:
    var mask := PackedFloat32Array()
    mask.resize(96)
    for i in _ends[0]:
        mask[i] = 1.0 if _parts[i] in hit else 0.0
    armor_material().set_shader_parameter("counter_mask", mask)


func flash(hit: Array) -> void:
    _flashing = not hit.is_empty()
    for g in _groups.size():
        _groups[g].material_overlay = _flash.duplicate() if _flashing else null
        if _flashing:
            var from := _ends[g - 1] if g > 0 else 0
            var on := PackedFloat32Array()
            on.resize(96)
            for i in range(from, _ends[g]):
                on[i - from] = 1.0 if _parts[i] in hit else 0.0
            (_groups[g].material_overlay as ShaderMaterial).set_shader_parameter("shown", on)
            (_groups[g].material_overlay as ShaderMaterial).set_shader_parameter("fine", (_groups[g].material_override as ShaderMaterial).shader == FINE)


## 部位が外れた瞬間の、全身の白い光。1 が一番強く、0 で消す
func whiten(level: float) -> void:
    if level <= 0.0:
        if _pale and not _flashing:
            for whole in _groups:
                whole.material_overlay = null
        _pale = false
        return
    if not _pale or _groups[0].material_overlay == null:
        var every: Array = []
        for part in _parts:
            every.append(part)
        flash(every)
        _flashing = false
    _pale = true
    for whole in _groups:
        (whole.material_overlay as ShaderMaterial).set_shader_parameter("tint", Color(1.0, 1.0, 1.0, 0.85 * level))


func _process(delta: float) -> void:
    super._process(delta)
    if _flashing or _pale and _groups[0].material_overlay != null:
        for whole in _groups:
            (whole.material_overlay as ShaderMaterial).set_shader_parameter("joint_rows", (whole.material_override as ShaderMaterial).get_shader_parameter("joint_rows"))


func armor_material() -> ShaderMaterial:
    return _groups[0].material_override as ShaderMaterial
