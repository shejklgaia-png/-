extends Node3D
## 壊れた脚の見た目。装甲の板が外れて飛び、すねの板は端だけでぶら下がる。
## 残った骨組みは焦げ、灯は消え、関節から火花と煙が出る。
## 形は増やさない。脚に付いた板は隠すだけなので、当たりの箱も狙う箱も変わらない。
## 遊びの状態は持たない。壊れているかは毎コマ sync で受け取り、直れば元の姿へ戻す。
const RENDER_ORDER = preload("res://scripts/render_order_policy.gd")
const ViewEdges = preload("res://scripts/sera_view_edges.gd")
const CODES := ["fl", "fr", "rl", "rr"]
## 外れる装甲。骨組み（関節の円盤、すね、くるぶし）は、立って歩くために残す。
const PLATES := ["Greave", "PasternGuard", "Cuisse", "CuisseTrim", "Toe0"]
const SOOT := Color("#1b1a1c")
const SOOT_DEPTH := 0.62
const HANGING := "Greave"   # 飛ばずに、上の端でぶら下がる板
const PLATE_REST := 5.0     # 床に落ちた板が残る秒数
const FALL := 15.0

var _visual: Node3D
var _legs := {}             # 符号 -> {"plates": [], "frame": []}
var _broken := {}
var _burnt := {}            # 元の材質 -> 焦げた写し
var _dead_lamp: StandardMaterial3D
var _sparks := {}
var _smoke := {}
var _next_spark := {}
var _burst: CPUParticles3D
var _flying: Array = []
var _hanging := {}
var _time := 0.0
var _plate_root: Node3D
var _dice := RandomNumberGenerator.new()


func setup(visual: Node3D, smoke_sprite: Mesh) -> void:
    _visual = visual
    visual.call("gather_lamps")   # 灯を消す前の、点いている姿を覚えさせる
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    _plate_root = Node3D.new()
    _plate_root.name = "FallenArmor"
    add_child(_plate_root)
    var ink := ViewEdges.new()
    ink.name = "ViewEdges"
    _plate_root.add_child(ink)
    _dead_lamp = StandardMaterial3D.new()
    _dead_lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _dead_lamp.albedo_color = Color(0.05, 0.05, 0.06)
    for code in CODES:
        var plates: Array[MeshInstance3D] = []
        var frame: Array[MeshInstance3D] = []
        for key in ["hip_", "shin_", "hock_", "foot_"]:
            for part in _own_meshes(visual.call("marker", key + code)):
                if str(part.name).get_slice("__", 1) in PLATES:
                    plates.append(part)
                else:
                    frame.append(part)
        _legs[code] = {"plates": plates, "frame": frame, "was": []}
        _broken[code] = false
        _next_spark[code] = 0.0
        _sparks[code] = _make_sparks(12, 1.7, 4.2)
        _smoke[code] = _make_smoke(smoke_sprite)
    _burst = _make_sparks(46, 3.5, 9.0)


## この関節に付いた物だけ。次の関節から先は含まない。伸びる筒は含む。
func _own_meshes(joint: Node3D) -> Array[MeshInstance3D]:
    var out: Array[MeshInstance3D] = []
    for child in joint.get_children():
        if child is MeshInstance3D:
            out.append(child)
        elif child.name == "Telescope" or str(child.name).begins_with("Telescope"):
            for tube in child.get_children():
                if tube is MeshInstance3D:
                    out.append(tube)
    return out


func _make_sparks(amount: int, slow: float, fast: float) -> CPUParticles3D:
    var p := CPUParticles3D.new()
    p.emitting = false
    p.one_shot = true
    p.amount = amount
    p.lifetime = 0.6
    p.explosiveness = 0.82
    p.lifetime_randomness = 0.5
    p.local_coords = false
    p.direction = Vector3.UP
    p.spread = 78.0
    p.gravity = Vector3(0.0, -13.0, 0.0)
    p.initial_velocity_min = slow
    p.initial_velocity_max = fast
    p.scale_amount_min = 0.6
    p.scale_amount_max = 1.5
    p.particle_flag_align_y = true
    var bit := BoxMesh.new()
    bit.size = Vector3(0.028, 0.19, 0.028)
    var hot := StandardMaterial3D.new()
    hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    hot.albedo_color = Color("#ffb24a")
    bit.material = hot
    p.mesh = bit
    add_child(p)
    return p


func _make_smoke(sprite: Mesh) -> CPUParticles3D:
    var p := CPUParticles3D.new()
    p.emitting = false
    p.amount = 14
    p.lifetime = 2.0
    p.lifetime_randomness = 0.3
    p.local_coords = false
    p.direction = Vector3.UP
    p.spread = 16.0
    p.gravity = Vector3(0.0, 0.5, 0.0)
    p.initial_velocity_min = 0.55
    p.initial_velocity_max = 1.1
    p.angle_max = 360.0
    p.scale_amount_min = 1.1
    p.scale_amount_max = 1.9
    var grow := Curve.new()
    grow.add_point(Vector2(0.0, 0.35))
    grow.add_point(Vector2(1.0, 1.0))
    p.scale_amount_curve = grow
    var fade := Gradient.new()
    fade.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
    fade.colors = PackedColorArray([Color(0.06, 0.06, 0.07, 0.0), Color(0.06, 0.06, 0.07, 0.85), Color(0.16, 0.16, 0.17, 0.0)])
    p.color_ramp = fade
    p.mesh = sprite
    add_child(p)
    return p


## parts は bittaran_parts の部位の一覧。alive が偽なら、火花と煙を止める。
func sync(parts: Dictionary, alive: bool) -> void:
    if _visual == null:
        return
    for code in CODES:
        var broken: bool = bool(parts["leg_" + code]["broken"])
        if broken != bool(_broken[code]):
            _broken[code] = broken
            if broken:
                _break(code)
            else:
                _mend(code)
        var smoke: CPUParticles3D = _smoke[code]
        var smoking: bool = broken and alive and smoke.mesh != null
        if smoke.emitting != smoking:
            smoke.emitting = smoking


func _break(code: String) -> void:
    var leg: Dictionary = _legs[code]
    var knee: Vector3 = _visual.call("marker", "shin_" + code).global_position
    for plate: MeshInstance3D in leg["plates"]:
        if str(plate.name).ends_with("__" + HANGING):
            _hang(code, plate)
        else:
            _throw(plate, knee)
        plate.visible = false
    var was: Array = []
    for part: MeshInstance3D in leg["frame"]:
        for surface in part.mesh.get_surface_count():
            was.append([part, surface, part.get_surface_override_material(surface)])
            part.set_surface_override_material(surface, _burn(part.get_active_material(surface)))
    leg["was"] = was
    _visual.get("dark_legs")[code] = true
    _burst.global_position = knee
    _burst.restart()
    _next_spark[code] = 0.9


func _mend(code: String) -> void:
    var leg: Dictionary = _legs[code]
    for plate: MeshInstance3D in leg["plates"]:
        plate.visible = true
    for entry in leg["was"]:
        (entry[0] as MeshInstance3D).set_surface_override_material(entry[1], entry[2])
    leg["was"] = []
    _visual.get("dark_legs").erase(code)
    if _hanging.has(code):
        (_hanging[code]["node"] as Node3D).queue_free()
        _hanging.erase(code)
    for piece in _flying:
        (piece["node"] as Node3D).queue_free()
    _flying.clear()


## 焦げた写し。同じ材質は脚どうしで使い回す。灯は消えた色にする。
## 橙に光らせない。橙に灯った脚は「空を切って開いた脚」の印なので、混ざらないようにする。
func _burn(source: Material) -> Material:
    var plain := source as StandardMaterial3D
    if plain == null or plain.emission_enabled:
        return _dead_lamp
    if not _burnt.has(source):
        var own := plain.duplicate() as StandardMaterial3D
        own.albedo_color = plain.albedo_color.lerp(SOOT, SOOT_DEPTH)
        _burnt[source] = own
    return _burnt[source]


## 板の写し。元の板は当たりの箱に数えられているので、動かさず隠す。
func _copy_plate(plate: MeshInstance3D, singed: float) -> Node3D:
    var pivot := Node3D.new()
    var piece := MeshInstance3D.new()
    piece.mesh = plate.mesh
    for surface in plate.mesh.get_surface_count():
        var own := (plate.get_active_material(surface) as StandardMaterial3D).duplicate() as StandardMaterial3D
        own.albedo_color = own.albedo_color.lerp(SOOT, singed)
        piece.set_surface_override_material(surface, own)
    pivot.add_child(piece)
    _plate_root.add_child(pivot)
    return pivot


## 上の端の1点で留まったまま、下が外へ開いて傾く。
func _hang(code: String, plate: MeshInstance3D) -> void:
    var box: AABB = plate.transform * plate.mesh.get_aabb()
    var pin := Vector3(box.get_center().x, box.end.y, box.get_center().z)
    var out := Vector3(pin.x, 0.0, pin.z).normalized()
    var pivot := _copy_plate(plate, 0.34)
    (pivot.get_child(0) as Node3D).transform = Transform3D(Basis(), -pin) * plate.transform
    _hanging[code] = {"node": pivot, "bone": plate.get_parent_node_3d(), "pin": pin, "out": out,
        "side": out.cross(Vector3.UP).normalized(), "lean": 1.0 if code.ends_with("l") else -1.0}


func _swing_plate(code: String) -> void:
    var held: Dictionary = _hanging[code]
    var sway: float = sin(_time * 5.1) * 0.05 + sin(_time * 2.3 + 1.0) * 0.04
    var tilt := Basis(held["side"], 0.52 + sway) * Basis(held["out"], float(held["lean"]) * (0.42 + sway * 0.6))
    (held["node"] as Node3D).global_transform = (held["bone"] as Node3D).get_global_transform_interpolated() \
        * Transform3D(tilt, (held["pin"] as Vector3) + (held["out"] as Vector3) * 0.05)


func _throw(plate: MeshInstance3D, knee: Vector3) -> void:
    var box: AABB = plate.mesh.get_aabb()
    var pivot := _copy_plate(plate, 0.12)
    (pivot.get_child(0) as Node3D).position = -box.get_center()
    pivot.global_transform = plate.global_transform * Transform3D(Basis(), box.get_center())
    var out: Vector3 = pivot.global_position - knee
    out.y = 0.0
    var hull: Vector3 = knee - (_visual.call("marker", "body") as Node3D).global_position
    hull.y = 0.0
    out = (out.normalized() + hull.normalized()).normalized()
    var spin := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-1, 1), _dice.randf_range(-1, 1)).normalized()
    # いちばん薄い向きを上にして寝る。
    var thin: int = box.size.min_axis_index()
    var size: Vector3 = pivot.global_basis.get_scale()
    _flying.append({"node": pivot, "size": size, "turn": pivot.global_basis.orthonormalized().get_rotation_quaternion(),
        "speed": out * _dice.randf_range(2.2, 4.6) + Vector3.UP * _dice.randf_range(2.5, 5.2),
        "spin": spin, "rate": _dice.randf_range(5.0, 11.0), "axis": thin,
        "rest": box.size[thin] * size.x * 0.5, "down": false, "age": 0.0})


func _process(delta: float) -> void:
    _time += delta
    for code in CODES:
        if not bool(_broken.get(code, false)):
            continue
        if _hanging.has(code):
            _swing_plate(code)
        var knee: Node3D = _visual.call("marker", "shin_" + code)
        var smoke: CPUParticles3D = _smoke[code]
        smoke.global_position = knee.get_global_transform_interpolated().origin
        _next_spark[code] = float(_next_spark[code]) - delta
        if float(_next_spark[code]) <= 0.0 and smoke.emitting:
            _next_spark[code] = _dice.randf_range(0.7, 2.0)
            var from: Node3D = knee if _dice.randf() < 0.6 else _visual.call("marker", "hock_" + code)
            var sparks: CPUParticles3D = _sparks[code]
            sparks.global_position = from.get_global_transform_interpolated().origin
            sparks.restart()
    for i in range(_flying.size() - 1, -1, -1):
        if _move_plate(_flying[i], delta):
            (_flying[i]["node"] as Node3D).queue_free()
            _flying.remove_at(i)


## 落ちて、いちど弾み、寝て止まる。しばらくして縮んで消えたら true。
func _move_plate(piece: Dictionary, delta: float) -> bool:
    var node: Node3D = piece["node"]
    var turn: Quaternion = piece["turn"]
    piece["age"] = float(piece["age"]) + delta
    var spot: Vector3 = node.global_position
    if not bool(piece["down"]):
        var speed: Vector3 = piece["speed"]
        speed.y -= FALL * delta
        spot += speed * delta
        turn = Quaternion(piece["spin"], float(piece["rate"]) * delta) * turn
        if spot.y <= float(piece["rest"]) and speed.y < 0.0:
            spot.y = float(piece["rest"])
            if speed.y < -4.0:
                speed = Vector3(speed.x * 0.45, -speed.y * 0.28, speed.z * 0.45)
                piece["rate"] = float(piece["rate"]) * 0.5
            else:
                piece["down"] = true
        piece["speed"] = speed
    else:
        var thin := Vector3.ZERO
        thin[int(piece["axis"])] = 1.0
        var up: Vector3 = turn * thin
        var flat := Quaternion(up, Vector3.UP if up.y >= 0.0 else Vector3.DOWN) * turn
        turn = turn.slerp(flat, 1.0 - exp(-14.0 * delta))
        spot.y = lerpf(spot.y, float(piece["rest"]), 1.0 - exp(-14.0 * delta))
    piece["turn"] = turn.normalized()
    var left: float = clampf((PLATE_REST - float(piece["age"])) / 0.4, 0.0, 1.0)
    if left <= 0.0:
        return true
    node.global_transform = Transform3D(Basis(piece["turn"]).scaled(piece["size"] * left), spot)
    return false
