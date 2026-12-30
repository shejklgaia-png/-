extends Node
## 白色工廠のセラホワイトの見た目。元の部品は描かずに残し(動き、残像、武器の判定の計算はそちら)、同じ関節に置き場所の印を付け、作り直した形を頭・胴・左・右の4枚で描く(works_ink.gd)。
## 保存した装備や、ほかの場面のセラには触れない。
const BOOK := "res://works_gate/models/sera_white.res"
const SHADER := preload("res://works_gate/works_machine_join.gdshader")
const OPTIC := preload("res://works_gate/works_machine_optic.gdshader")      # 硝子の奥まで描く版。頭だけ
const Ink := preload("res://works_gate/works_ink.gd")
const SurfaceWear := preload("res://scripts/sera_surface_wear.gd")
const FLAME := preload("res://works_gate/works_flame.gdshader")
const SPARKS := 26             # 火の筋の数(片側)
const FarSide := preload("res://scripts/sera_far_side.gd")
const SIDES := {"left": ["Shoulder_L", "Thigh_L"], "right": ["Shoulder_R", "Thigh_R"]}      # まとまりと、その根元の関節
const NOZZLES := {"WHT_Nozzle_L": Vector3(-0.095091, 0.01633, 0.293169), "WHT_Nozzle_R": Vector3(0.095091, 0.01633, 0.293169)}   # 胸の座標。新しい噴射口の縁。元の位置と同じ
const SKIRT_FROM := deg_to_rad(16.0)      # 腿がここまで上がったら、腰板が付いて動く
const SKIRT_SHARE := 0.80
const SKIRT_LIMIT := deg_to_rad(72.0)
const KO_TINT := Color(0.085, 0.090, 0.108, 0.80)

var rig: Node3D
var battle: Node
var triangles := 0
var _paints := {}      # まとまりの名前 -> ShaderMaterial。1枚ずつ描く頭は "head"
var _far: Node         # 奥の手足を暗くする処理(sera_far_side.gd)
var _shaded := {"left": 0.0, "right": 0.0}
var _skirts: Array[Dictionary] = []
var _jets: Array[Dictionary] = []
var _outer := {}
var _lit := false
var _wear := 0
var _ko := false


static func dress(for_rig: Node3D, for_battle: Node) -> Node:
    return _wear_new(load("res://works_gate/works_player_look.gd").new(), for_rig, for_battle)


static func _wear_new(look: Node, for_rig: Node3D, for_battle: Node) -> Node:
    look.name = "WorksLook"
    look.rig = for_rig
    look.battle = for_battle
    for_rig.add_child(look)
    look._put_on()
    return look


## 形の読み先。面数の違う版(works_million_*.gd)は、ここだけを替える
func _book() -> String:
    return BOOK


## 塗り。絵を足した版(works_slim_*.gd)は、ここを替える。optic = 硝子の奥まで描く版
func _paint_of(optic: bool) -> Shader:
    return OPTIC if optic else SHADER


func _ready() -> void:
    process_priority = 101      # 関節の姿勢と、奥の手足の濃さ(100)が決まった後


func _put_on() -> void:
    var book: Resource = load(_book())
    var skin := ShaderMaterial.new()
    skin.shader = _paint_of(false)
    skin.set_shader_parameter("world_key", 0.0)
    skin.set_shader_parameter("led_gap", 0.0125)
    skin.set_shader_parameter("near_reach", 0.80)
    skin.set_shader_parameter("grain", 0.0042)
    skin.set_shader_parameter("shade_depth", 0.50)      # 白を濁らせない
    var visor := skin.duplicate() as ShaderMaterial
    visor.shader = _paint_of(true)
    visor.set_shader_parameter("optic", 3.0)      # バイザーの奥の受像器
    var hosts := {}
    for part: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
        var title := str(part.name)
        var booster := title.begins_with("WHT_booster")      # 隠れていて、噴く時だけ出る
        if not (part.visible or booster) or not (title.begins_with("WHT_") or title in ["SERA_Sword_1000T", "SERA_Shield_1000T"]):
            continue
        part.layers = 0
        part.set_meta(&"sera_welded", true)
        var joint := str(part.get_parent().name).trim_prefix("SPLIT_WHT_")
        if not hosts.has(joint) and not booster and not part.has_meta("sera_no_view_edges"):      # 灯りの部品に付けると、輪郭線の番号が付かない
            hosts[joint] = part
    var all := []
    all.resize(book.meshes.size())
    for i in book.meshes.size():
        var host := hosts.get(book.joints[i]) as MeshInstance3D
        if host == null:
            push_error("works: no part on " + book.joints[i])
            continue
        var mark := Ink.mark(book, i)
        var held: bool = book.joints[i] in ["Sword", "Shield"]
        mark.transform = Transform3D.IDENTITY if held else host.transform.affine_inverse()      # 形は関節の座標で作ってある
        var group := Ink.group_of(book, i)
        if group == "":
            mark.material_override = visor
            triangles += mark.mesh.surface_get_array_index_len(0) / 3
        elif group != _side_of(host):
            push_error("works: %s is not on the %s side" % [book.joints[i], group])
        host.add_child(mark)
        all[i] = mark
        var info: Dictionary = book.infos[i]
        if info.has("hinge"):
            var at: Array = info.hinge
            _skirts.append({"mark": mark, "rest": mark.transform, "pivot": Vector3(at[0], at[1], at[2]), "way": float(info.way),
                "thigh": rig.find_child("Thigh_" + str(info.side), true, false), "waist": host.get_parent(), "angle": 0.0})
    _paints["head"] = visor
    var paints := []
    for g in book.groups.size():
        paints.append(skin if g == 0 else skin.duplicate())
        _paints[book.group_names[g]] = paints[g]
        triangles += book.groups[g].surface_get_array_index_len(0) / 3
    Ink.join(rig, book, all, paints)
    var chest := rig.find_child("Chest", true, false) as Node3D
    var fires := []
    for title in NOZZLES:
        var nozzle := rig.find_child(title, true, false) as Node3D
        if nozzle != null and chest != null:
            _new_flames(nozzle)
            # 噴射口の部品は動かさない(炎の向きの計算が、この位置を使う)。炎を描く所だけを、新しい噴射口へずらす
            var holder := nozzle.get_parent() as Node3D
            fires.append(_fire(nozzle))
            _jets.append({"since": 9.0, "fx": _fire(nozzle), "nozzle": nozzle, "pivot": nozzle.get_node("FXPivot"), "shift": holder.transform.affine_inverse() * (NOZZLES[title] as Vector3) - nozzle.position})
    if not fires.is_empty():
        preload("res://works_gate/works_wake.gd").run(fires)


func _side_of(host: Node) -> String:
    for side: String in SIDES:
        for root: String in SIDES[side]:
            if (rig.find_child(root, true, false) as Node).is_ancestor_of(host):
                return side
    return "trunk"


## 奥になった腕と脚(持っている武器も)を暗くする。濃さは sera_far_side.gd が決めた物をそのまま使う
func _shade_far_side() -> void:
    if _far == null:
        for node in rig.get_children():
            if node.get_script() == FarSide:
                _far = node
        if _far == null:
            return
    for side: String in SIDES:
        var amount: float = _far.get("_applied").get(SIDES[side][0], 0.0)
        if amount != _shaded[side]:
            _shaded[side] = amount
            _paints[side].set_shader_parameter("far_amount", amount * FarSide.DARK)
            _paints[side].set_shader_parameter("far_haze", amount * FarSide.HAZE)


## 噴射の光で、背中と脚を照らす。消えている間は何も書かない
func _light_up() -> void:
    var power := 0.0
    var spot := Vector3.ZERO
    for jet in _jets:
        if jet.fx.visible:
            var s: float = jet.fx.current_strength * (1.0 + 0.8 * maxf(0.0, 1.0 - jet.since / 0.16))
            power += s
            spot += jet.fx.global_transform * Vector3(0.0, 0.0, 0.28) * s
    if power > 0.0:
        _write("near_at", spot / power)
        _lit = true
    elif not _lit:
        return
    else:
        _lit = false
    _write("near_tone", Vector3(0.10, 0.42, 0.72) * minf(power, 3.4) * 0.5)


func _fire(nozzle: Node3D) -> Node3D:
    for node: Node in nozzle.find_children("*", "Node3D", true, false):
        if node.get("burst_elapsed") != null:
            return node
    return null


## 噴射の炎。向き、長さ、強さ、一気に広がる時間は back_thruster_fx.gd のまま。形を細かくし、塗りを替える。
## 外側の筒の形に、噴射口の奥の円盤、点火の輪、火の筋を足してあり、描く回数は増えない。
func _new_flames(nozzle: Node3D) -> void:
    for tube: MeshInstance3D in nozzle.find_children("DecagonalExhaust*", "MeshInstance3D", true, false):
        var inner := str(tube.name).ends_with("Core")
        var paint := tube.material_override as ShaderMaterial
        tube.mesh = _tube(0.030 if inner else 0.058, float(paint.get_shader_parameter("tube_length")), 16 if inner else 24, 30 if inner else 18, not inner)
        tube.extra_cull_margin = 2.0
        tube.sorting_offset = 0.5 if inner else 0.0      # 芯を後に描く。白い節が青い炎に埋もれない
        paint.shader = FLAME
        paint.set_shader_parameter("core", 1.0 if inner else 0.0)
        paint.set_shader_parameter("since", 9.0)
        if not inner:
            _outer[nozzle] = paint


func _tube(wide: float, length: float, sides: int, rings: int, extras: bool) -> ArrayMesh:
    var spots := PackedVector3Array()
    var outward := PackedVector3Array()
    var around := PackedVector2Array()
    var sort := PackedVector2Array()
    var order := PackedInt32Array()
    for r in rings + 1:
        var t := pow(float(r) / rings, 1.35 if extras else 1.0)      # 外側は、根元ほど細かく
        for i in sides + 1:
            var a := TAU * i / sides
            spots.append(Vector3(cos(a) * wide, sin(a) * wide, length * t))
            outward.append(Vector3(cos(a), sin(a), 0.0))
            around.append(Vector2(float(i) / sides, t))
            sort.append(Vector2.ZERO)
            if r < rings and i < sides:
                var k := r * (sides + 1) + i
                order.append_array([k, k + 1, k + sides + 1, k + 1, k + sides + 2, k + sides + 1])
    if extras:
        var add := func(what: float, seed_: float) -> void:
            var k := spots.size()
            for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
                spots.append(Vector3(corner.x, corner.y, 0.0))
                outward.append(Vector3.BACK)
                around.append(corner * 0.5 + Vector2(0.5, 0.5))
                sort.append(Vector2(what, seed_))
            order.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
            if what > 1.5:      # 輪と筋は、裏からも見える
                order.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
        add.call(1.0, 0.0)
        for i in 2:
            add.call(2.0, float(i))
        for i in SPARKS:
            add.call(3.0, (i + 0.5) / SPARKS)
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = spots
    data[Mesh.ARRAY_NORMAL] = outward
    data[Mesh.ARRAY_TEX_UV] = around
    data[Mesh.ARRAY_TEX_UV2] = sort
    data[Mesh.ARRAY_INDEX] = order
    var shape := ArrayMesh.new()
    shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
    return shape


func _process(delta: float) -> void:
    _swing_skirts()
    _shade_far_side()
    _light_up()
    for jet in _jets:
        # 点火の輪の時計。元の処理が広がる時計を0へ戻した時に始める
        var fired: float = jet.fx.burst_elapsed
        var since: float = fired if fired < jet.get("last", 9.0) else jet.since + delta
        jet.last = fired
        if jet.since < 1.0 or since < 1.0:
            _outer[jet.nozzle].set_shader_parameter("since", since)
        jet.since = since
        (jet.pivot as Node3D).position = (jet.nozzle as Node3D).basis.inverse() * (jet.shift as Vector3)
    var full := float(battle.part_stats.get("max_hp", 800.0))
    var stage := SurfaceWear.stage_from_hp(battle.player_hp, full) - 1
    if stage != _wear:
        _wear = stage
        _write("wear", float(stage))
    if rig.training_ko_active != _ko:
        _ko = rig.training_ko_active
        _write("burnt", KO_TINT if _ko else Color(KO_TINT, 0.0))
        _write("lamp_power", 0.12 if _ko else 1.0)


func _write(key: String, value: Variant) -> void:
    for own: ShaderMaterial in _paints.values():
        own.set_shader_parameter(key, value)


## 腿が上がった分だけ、腰板を上端の軸で跳ねる。見た目だけ。
func _swing_skirts() -> void:
    for skirt in _skirts:
        var thigh := skirt.thigh as Node3D
        var waist := skirt.waist as Node3D
        var down := waist.global_basis.inverse() * -thigh.global_basis.y
        var lift := atan2(-down.z, -down.y) * float(skirt.way)
        var angle := clampf((lift - SKIRT_FROM) * SKIRT_SHARE, 0.0, SKIRT_LIMIT) * float(skirt.way)
        if absf(angle - float(skirt.angle)) < 0.002:
            continue
        skirt.angle = angle
        var turn := Basis(Vector3.RIGHT, -angle)
        var pivot: Vector3 = skirt.pivot
        (skirt.mark as Node3D).transform = (skirt.rest as Transform3D) * Transform3D(turn, pivot - turn * pivot)
