extends RefCounted
## ビットタランの装甲の塗り。斬られた部位を一瞬光らせ、体力が減った部位に傷を増やし、倒れたら少し暗く冷ます。
## 今のモデルは面ごとに材質を持つので、部位ごとに自分の写しを持たせて塗り替える。
## 描く時は、同じ関節の動かない部品を1枚にまとめる(sera_part_weld.gd)。灯のある部品と、脚の伸びで動く物は、元のまま1つずつ描く。
## 灯（光る材質）には触らない。目の合図と、空を切った脚の橙の灯りは、別の所が受け持つ。
const SHADER := preload("res://shaders/bittaran_lit_wear.gdshader")
const WELD_SHADER := preload("res://shaders/bittaran_lit_wear_weld.gdshader")
const Weld := preload("res://scripts/sera_part_weld.gd")
const PLATES := preload("res://scripts/bittaran_leg_wreck.gd").PLATES
const COLD_DEPTH := 0.22    # 冷めきった時に、鋼の色へ寄せる割合。多少暗い程度（2026-12-28 ユーザー指示。前は0.88）
const CODES := {"leg_fl": "fl", "leg_fr": "fr", "leg_rl": "rl", "leg_rr": "rr"}

var _skins := {}    # 部位 -> [ShaderMaterial] 描いている物だけ
var _stage := {}
var _hit := {}
var _scale := 1.0
var _cold := 0.0
var _loose: Array[WeakRef] = []    # 外れた板に着せた写し
var _shared := {}    # 部位 -> まとめて描く部品の材質


## 部位の決め方は、狙いと同じ。背中の砲と支柱(gun)は、傷は胴体と一緒に増えるが、胴体を斬っても光らない。
func setup(visual: Node3D) -> void:
    _skins.clear()
    var body: Node3D = visual.call("marker", "body")
    var head: Node3D = visual.call("marker", "head")
    _scale = body.global_basis.get_scale().y
    var limbs := {}
    var groups := {}
    _shared.clear()
    for id in CODES:
        limbs[id] = visual.call("marker", "hip_" + str(CODES[id]))
    for id in ["", "gun", "head"] + CODES.keys():
        _skins[id] = []
        _stage[id] = 1
        _hit[id] = 0.0
    for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
        var id := "" if part.get_parent() == body else "gun"
        if head.is_ancestor_of(part):
            id = "head"
        for leg in limbs:
            if (limbs[leg] as Node3D).is_ancestor_of(part):
                id = leg
        _dress(part, id)
        if _weldable(part):
            var plate: bool = str(part.name).get_slice("__", 1) in PLATES
            var key := "%s/%s/%s" % [id, plate, part.name if part.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_INHERIT else str(part.get_parent().get_instance_id())]
            if not groups.has(key):
                groups[key] = {"id": id, "plate": plate, "parts": [] as Array[MeshInstance3D]}
            groups[key]["parts"].append(part)
    for key in groups:
        _weld(groups[key])


func _weldable(part: MeshInstance3D) -> bool:
    if part.mesh == null or not part.is_visible_in_tree() or part.material_override != null or part.get_child_count() > 0:
        return false
    for surface in part.mesh.get_surface_count():
        if part.mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES or not part.get_active_material(surface) is ShaderMaterial:
            return false
    return true


## 部位ごとに1つの材質を分け合う。外れる装甲だけは、骨組みと一緒に焦げないように別にする。
func _weld(group: Dictionary) -> void:
    var id: String = group["id"]
    var shared := id + ("/plate" if group["plate"] else "")
    if not _shared.has(shared):
        var whole := ShaderMaterial.new()
        whole.shader = WELD_SHADER
        whole.set_shader_parameter("metres", _scale)
        _shared[shared] = whole
        _skins[id].append(whole)
    var paints := []
    var seeds := PackedFloat32Array()
    for part: MeshInstance3D in group["parts"]:
        var paint := []
        for surface in part.mesh.get_surface_count():
            var own := part.get_active_material(surface) as ShaderMaterial
            paint.append([own.get_meta(&"paint"), own.get_shader_parameter("roughness")])
            own.set_meta(&"limb", id)
            _skins[id].erase(own)
        paints.append(paint)
        seeds.append(_seed(part))
    Weld.weld(group["parts"], paints, seeds, _shared[shared])


static func _seed(part: Node) -> float:
    return float(posmod(str(part.name).hash(), 997)) * 0.137


func _dress(part: MeshInstance3D, id: String) -> void:
    if part.mesh == null or part.material_override != null:
        return
    var box: AABB = part.mesh.get_aabb()
    var seed: float = _seed(part)
    for surface in part.mesh.get_surface_count():
        var plain := part.get_active_material(surface) as StandardMaterial3D
        if plain == null or plain.emission_enabled or plain.albedo_texture != null \
                or plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
                or plain.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
            continue
        var own := ShaderMaterial.new()
        own.resource_name = plain.resource_name
        own.shader = SHADER
        own.set_meta(&"paint", plain.albedo_color)
        own.set_shader_parameter("albedo", plain.albedo_color)
        own.set_shader_parameter("roughness", plain.roughness)
        own.set_shader_parameter("seed", seed)
        own.set_shader_parameter("metres", _scale)
        own.set_shader_parameter("box_low", box.position)
        own.set_shader_parameter("box_high", box.end)
        part.set_surface_override_material(surface, own)
        _skins[id].append(own)


## 1 = 無傷、5 = 残り2割以下。
func set_wear(id: String, stage: int) -> void:
    if id == "":
        set_wear("gun", stage)
    if not _skins.has(id) or int(_stage[id]) == stage:
        return
    _stage[id] = stage
    for own: ShaderMaterial in _skins[id]:
        _scar(own, stage)


static func _scar(own: ShaderMaterial, stage: int) -> void:
    own.set_shader_parameter("wear", float(stage - 1))


## power は斬られた瞬間が1、0.145秒で0。
func set_hit(id: String, power: float) -> void:
    if not _skins.has(id) or is_equal_approx(float(_hit[id]), power):
        return
    _hit[id] = power
    for own: ShaderMaterial in _skins[id]:
        own.set_shader_parameter("hit", power)


## 倒れた後、装甲が少し暗く冷めていく。0 = 動いている時の色、1 = 冷めきった色。
func set_cold(power: float) -> void:
    if is_equal_approx(_cold, power):
        return
    _cold = power
    for id in _skins:
        for own: ShaderMaterial in _skins[id]:
            _chill(own)
    for held in _loose:
        var own := held.get_ref() as ShaderMaterial
        if own != null:
            _chill(own)


## もう焦げている所は、その分を引く。壊れた脚は、倒れた後もそれ以上は暗くならない。
func _chill(own: ShaderMaterial) -> void:
    var soot: float = own.get_meta(&"soot", 0.0)
    own.set_shader_parameter("cold", _cold * maxf(COLD_DEPTH - soot, 0.0) / (1.0 - soot))


## 壊れた脚の骨組みを焦げた色にする。傷は重ねない（焦げた姿をそのまま見せる）。depth 0 で元へ戻す。
func set_burnt(id: String, frame: Array, soot: Color, depth: float) -> void:
    var whole := _shared.get(id) as ShaderMaterial
    if whole != null:
        whole.set_shader_parameter("soot", Vector3(soot.r, soot.g, soot.b))
        whole.set_shader_parameter("burnt", depth)
        whole.set_meta(&"soot", depth)
        _chill(whole)
        _scar(whole, int(_stage[id]) if depth <= 0.0 else 1)
    for part: MeshInstance3D in frame:
        if part.has_meta(&"sera_welded"):
            continue
        for surface in part.mesh.get_surface_count():
            var own := part.get_active_material(surface) as ShaderMaterial
            if own == null:
                continue
            var paint: Color = own.get_meta(&"paint")
            own.set_shader_parameter("albedo", paint.lerp(soot, depth))
            own.set_meta(&"soot", depth)
            _chill(own)
            _scar(own, int(_stage[id]) if depth <= 0.0 else 1)


## 外れた板に着せる写し。傷は残し、斬られた瞬間の光は消しておく。
func singed_copy(source: Material, soot: Color, depth: float) -> Material:
    var own: Material = source.duplicate()
    if own is ShaderMaterial:
        (own as ShaderMaterial).set_shader_parameter("albedo", (source.get_meta(&"paint") as Color).lerp(soot, depth))
        (own as ShaderMaterial).set_shader_parameter("hit", 0.0)
        if source.has_meta(&"limb"):     # まとめて描いている部品の材質は、傷と冷めを書き込まずに置いてある
            _scar(own, int(_stage[source.get_meta(&"limb")]))
            _chill(own)
        own.set_meta(&"soot", depth)
        _loose = _loose.filter(func(held: WeakRef) -> bool: return held.get_ref() != null)
        _loose.append(weakref(own))
    elif own is StandardMaterial3D:
        (own as StandardMaterial3D).albedo_color = (own as StandardMaterial3D).albedo_color.lerp(soot, depth)
    return own
