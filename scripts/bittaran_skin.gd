extends RefCounted
## ビットタランの装甲の塗り。斬られた部位を一瞬光らせ、体力が減った部位に傷を増やし、倒れたら少し暗く冷ます。
## 今のモデルは面ごとに材質を持つので、部位ごとに自分の写しを持たせて塗り替える。
## 灯（光る材質）には触らない。目の合図と、空を切った脚の橙の灯りは、別の所が受け持つ。
const SHADER := preload("res://shaders/bittaran_lit_wear.gdshader")
const COLD_DEPTH := 0.22    # 冷めきった時に、鋼の色へ寄せる割合。多少暗い程度（2026-12-28 ユーザー指示。前は0.88）
const CODES := {"leg_fl": "fl", "leg_fr": "fr", "leg_rl": "rl", "leg_rr": "rr"}

var _skins := {}    # 部位 -> [ShaderMaterial]
var _stage := {}
var _hit := {}
var _scale := 1.0
var _cold := 0.0
var _loose: Array[WeakRef] = []    # 外れた板に着せた写し


## 部位の決め方は、狙いと同じ。背中の砲と支柱(gun)は、傷は胴体と一緒に増えるが、胴体を斬っても光らない。
func setup(visual: Node3D) -> void:
    _skins.clear()
    var body: Node3D = visual.call("marker", "body")
    var head: Node3D = visual.call("marker", "head")
    _scale = body.global_basis.get_scale().y
    var limbs := {}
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


func _dress(part: MeshInstance3D, id: String) -> void:
    if part.mesh == null or part.material_override != null:
        return
    var box: AABB = part.mesh.get_aabb()
    var seed: float = float(posmod(str(part.name).hash(), 997)) * 0.137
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
    for part: MeshInstance3D in frame:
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
        own.set_meta(&"soot", depth)
        _loose = _loose.filter(func(held: WeakRef) -> bool: return held.get_ref() != null)
        _loose.append(weakref(own))
    elif own is StandardMaterial3D:
        (own as StandardMaterial3D).albedo_color = (own as StandardMaterial3D).albedo_color.lerp(soot, depth)
    return own
