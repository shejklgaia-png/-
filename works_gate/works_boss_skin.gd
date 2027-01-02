extends RefCounted
## 白色工廠のビットタランの見た目。元の部品は描かずに残し、同じ関節に置き場所の印を付け、作り直した形を部位ごとに1枚で描く(works_ink.gd)。
## 呼ばれ方は scripts/bittaran_skin.gd と同じ(傷、斬られた光、焦げ、冷め)。灯りと橙の脚は works_boss_visual.gd から届く。
const SHADER := preload("res://works_gate/works_machine_join.gdshader")
const OPTIC := preload("res://works_gate/works_machine_optic.gdshader")      ## 硝子の奥まで描く版。目と砲身だけ
const Ink := preload("res://works_gate/works_ink.gd")
const COLD_DEPTH := preload("res://scripts/bittaran_skin.gd").COLD_DEPTH
const CODES := {"leg_fl": "fl", "leg_fr": "fr", "leg_rl": "rl", "leg_rr": "rr"}
const STEEL := Color(0.063, 0.078, 0.102)
const NAME := Ink.NAME
const STILL := [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)]      # 部品1つだけの表。外れた板用
const BOOK := "res://works_gate/models/bittaran.res"

var _paints := {}      # 部位 -> ShaderMaterial。硝子の奥まで描く部品は 部位/eye と 部位/barrel
var _stage := {}
var _hit := {}
var _near := Vector3.ZERO
var _cold := 0.0
var _power := 1.0
var foundry_lighting := true
var _open := ""
var _dark := {}        # 灯の消えた脚
var _loose: Array[WeakRef] = []
var triangles := 0


func setup(visual: Node3D) -> void:
    visual.set("look", self)
    var body: Node3D = visual.call("marker", "body")
    var limbs := {}
    for id in CODES:
        limbs[id] = visual.call("marker", "hip_" + str(CODES[id]))
    limbs["head"] = visual.call("marker", "head")
    for id in ["", "gun", "head"] + CODES.keys():
        _stage[id] = 1
        _hit[id] = 0.0
        _paint(id)
    _paint("head/eye").set_shader_parameter("optic", 1.0)      # 前玉の奥。絞りは works_optics.gd が動かす
    _paint("gun/barrel").set_shader_parameter("optic", 2.0)    # 砲口の奥
    var book: Resource = load(_book())
    var parts := {}
    for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
        if not str(part.name).contains("__"):      # 砲が後から足した充電の灯りと光線。元のまま描く
            continue
        parts[str(part.name)] = part
        part.layers = 0
        part.set_meta(&"sera_welded", true)
    var all := []
    all.resize(book.meshes.size())
    for i in book.meshes.size():
        var host := parts.get(book.joints[i]) as MeshInstance3D
        if host == null:
            push_error("works: no part named " + book.joints[i])
            continue
        var id := "" if host.get_parent() == body else "gun"
        for limb in limbs:
            if (limbs[limb] as Node3D).is_ancestor_of(host):
                id = limb
        var mark := Ink.mark(book, i)
        mark.transform = host.transform.affine_inverse()      # 形は関節の座標で作ってある
        var group := Ink.group_of(book, i)
        if group == "":
            mark.material_override = _paint("head/eye" if id == "head" else "gun/barrel")
            triangles += mark.mesh.surface_get_array_index_len(0) / 3
        elif (id if id != "" else "body") != group:
            push_error("works: %s is part of %s, not %s" % [book.joints[i], id, group])
        elif book.meshes[i] != null:      # 脚が壊れると外れて飛ぶ板
            mark.set_meta(&"works_plate", {"mesh": book.meshes[i], "paint": _paint(id), "parts": book.parts[i]})
        host.add_child(mark)
        all[i] = mark
    var paints := []
    for g in book.groups.size():
        paints.append(_paint("" if book.group_names[g] == "body" else str(book.group_names[g])))
        triangles += book.groups[g].surface_get_array_index_len(0) / 3
    Ink.join(visual, book, all, paints)      # 胴の下には置かない。当たりの箱を測る処理(bittaran_parts.gd)が、胴の形として数えてしまう


## 形の読み先。面数の違う版(works_million_*.gd)は、ここだけを替える
func _book() -> String:
    return BOOK


## 塗り。絵を足した版(works_slim_*.gd)は、ここを替える。optic = 硝子の奥まで描く版
func _paint_of(optic: bool) -> Shader:
    return OPTIC if optic else SHADER


func _paint(key: String) -> ShaderMaterial:
    if not _paints.has(key):
        var own := ShaderMaterial.new()
        own.shader = _paint_of(key.contains("/"))
        if not foundry_lighting:
            own.set_shader_parameter(&"foundry_lighting", false)
        own.set_shader_parameter("world_key", 1.0)
        own.set_shader_parameter("grain", 0.0055)
        own.set_shader_parameter("led_gap", 0.030)
        own.set_shader_parameter("near_reach", 1.9)
        own.set_meta(&"soot", 0.0)
        _paints[key] = own
    return _paints[key]


## 斬撃や砲の光が、近くの装甲を照らす。tone が 0 の間は書かない
func set_near(spot: Vector3, tone: Vector3) -> void:
    if tone == Vector3.ZERO and _near == Vector3.ZERO:
        return
    _near = tone
    for own: ShaderMaterial in _paints.values():
        own.set_shader_parameter("near_at", spot)
        own.set_shader_parameter("near_tone", tone)


func _of(id: String) -> Array:
    var out := []
    for key: String in _paints:
        if key.get_slice("/", 0) == id:
            out.append(_paints[key])
    return out


func set_wear(id: String, stage: int) -> void:
    if id == "":
        set_wear("gun", stage)
    if not _stage.has(id) or int(_stage[id]) == stage:
        return
    _stage[id] = stage
    for own: ShaderMaterial in _of(id):
        own.set_shader_parameter("wear", float(stage - 1))


func set_hit(id: String, power: float) -> void:
    if not _hit.has(id) or is_equal_approx(float(_hit[id]), power):
        return
    _hit[id] = power
    for own: ShaderMaterial in _of(id):
        own.set_shader_parameter("hit_tint", Color(1.0, 0.34, 0.45, 0.62 * power))


func set_cold(power: float) -> void:
    if is_equal_approx(_cold, power):
        return
    _cold = power
    for own: ShaderMaterial in _paints.values():
        _soot(own)
    for held in _loose:
        var own := held.get_ref() as ShaderMaterial
        if own != null:
            _soot(own)


## 焦げと冷めは、どちらも暗い鋼の色へ寄せる。焦げている所は、その分を引く。
func _soot(own: ShaderMaterial) -> void:
    var depth: float = own.get_meta(&"soot", 0.0)
    var cold: float = _cold * maxf(COLD_DEPTH - depth, 0.0) / (1.0 - depth)
    cold = 1.0 - pow(1.0 - cold, 2.1)      # 元の塗りは表示の色のまま混ぜていた。光の色で混ぜるこちらで、同じ暗さにする
    var tone: Color = (own.get_meta(&"soot_color", STEEL) as Color).lerp(STEEL, cold)
    own.set_shader_parameter("burnt", Color(tone, 1.0 - (1.0 - depth) * (1.0 - cold)))


## 壊れた脚の骨組みを焦がす。装甲の板はこの時もう隠れていて、外れて飛ぶ写し(loose_copy)は焦がさない。
func set_burnt(id: String, _frame: Array, soot: Color, depth: float) -> void:
    var own := _paint(id)
    own.set_meta(&"soot", depth)
    own.set_meta(&"soot_color", soot)
    own.set_shader_parameter("wear", float(int(_stage.get(id, 1)) - 1) if depth <= 0.0 else 0.0)
    _dark[id] = depth > 0.0
    _soot(own)
    _light()


## 外れた板に着せる写し。
func loose_copy(source: ShaderMaterial, soot: Color, depth: float) -> ShaderMaterial:
    var own := source.duplicate() as ShaderMaterial
    own.set_shader_parameter("joint_rows", PackedVector4Array(STILL))
    own.set_shader_parameter("hit_tint", Color(1.0, 0.34, 0.45, 0.0))
    own.set_shader_parameter("lamp_power", 0.0)
    own.set_shader_parameter("glow_over", Color(0, 0, 0, 0))
    own.set_meta(&"soot", depth)
    own.set_meta(&"soot_color", soot)
    _soot(own)
    _loose = _loose.filter(func(held: WeakRef) -> bool: return held.get_ref() != null)
    _loose.append(weakref(own))
    return own


func set_power(power: float) -> void:
    if is_equal_approx(_power, power):
        return
    _power = power
    _light()


func _light() -> void:
    for key: String in _paints:
        (_paints[key] as ShaderMaterial).set_shader_parameter("lamp_power", 0.0 if bool(_dark.get(key.get_slice("/", 0), false)) else _power)


## 空を切って開いた脚の橙。強さと色は bittaran_r5_visual.set_open_leg と同じ。
func set_open(code: String, power: float) -> void:
    if code != _open:
        if _open != "":
            _glow("leg_" + _open, 0.0)
        _open = code
    if code != "":
        _glow("leg_" + code, power)


func _glow(id: String, power: float) -> void:
    for own: ShaderMaterial in _of(id):
        own.set_shader_parameter("open_glow", power * 0.52)
