extends "res://scripts/target_parts.gd"
## 壊す順番と、狙える所。ロックは必ず、今削れる所だけに乗る。
##  0 下半身がある     : 本体と下半身。翼は狙えない。本体を斬っても、上体を支える下半身に傷みが回る(STRAIN)
##  1 下半身が無い     : 残っている翼だけ。どこを斬っても、狙っている翼に入る。本体の体力は、翼が折れた時にだけ減る
##  2 両翼も無い       : 胸の炉がむき出しの本体だけ
## The rig remains animated after a part has been shed, so an existing combo can continue to aim at its socket.
const LOWER := "lower"
const LEFT := "wing_l"
const RIGHT := "wing_r"
const WINGS := [LEFT, RIGHT]
const ALL := [LOWER, LEFT, RIGHT]
## 本体を斬った時に、下半身へ回る傷みの割合
const STRAIN := 0.5
## 近い方の翼へロックを移すのに要る、距離の差(m)。2枚の間で行き来しない
const SWAP := 0.6
const Tuning = preload("res://kite_gate/kite_tuning.gd")

var _chest: Node3D
var _pelvis: Node3D
var _feet: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _aims := {}
var _boxes: Dictionary = {}
var _impact_meshes: Dictionary = {"": [], LOWER: [], LEFT: [], RIGHT: []}
var room := INF            # 本体の体力を、今あとどれだけ減らしてよいか。戦闘側が書く
var _wing_pick := ""
var look: Node            # まとめて描く見た目(kite_look.gd)。斬られた部位の赤い光を頼む
var _flashing: String = ""
var _time_left := 0.0

func _ready() -> void:
    # Our anchors are the GLB nodes. Never install training-dummy geometry.
    pass

func bind(chest: Node3D, pelvis: Node3D, left: Node3D, right: Node3D,
        feet: Array[Node3D], knees: Array[Node3D], tips: Dictionary) -> void:
    _chest = chest
    _pelvis = pelvis
    _feet = feet
    _knees = knees
    # Aim a third of the way out along the wing: its hinge sits inside the chest.
    _aims = {LEFT: Vector3(tips.Wing_L) * 0.34, RIGHT: Vector3(tips.Wing_R) * 0.34}
    for id in WINGS:
        var wing := left if id == LEFT else right
        parts[id] = {"node": wing, "display": "WING L" if id == LEFT else "WING R",
            "integrity": Tuning.wing_hp, "max_integrity": Tuning.wing_hp, "broken": false}
    parts[LOWER] = {"node": pelvis, "display": "LOWER", "integrity": Tuning.lower_hp, "max_integrity": Tuning.lower_hp, "broken": false}
    sync_volumes()

## 今の段。狙える所と、体力の減り方が決まる
func stage() -> int:
    return 0 if is_intact(LOWER) else 1 if is_intact(LEFT) or is_intact(RIGHT) else 2

func register_mesh(mesh: MeshInstance3D) -> void:
    for id in WINGS:
        var wing: Node3D = parts[id].node
        if mesh == wing or wing.is_ancestor_of(mesh):
            _impact_meshes[id].append(mesh)
            return
    if mesh == _pelvis or _pelvis.is_ancestor_of(mesh):
        _impact_meshes[LOWER].append(mesh)
        return
    if mesh == _chest or _chest.is_ancestor_of(mesh):
        _impact_meshes[""].append(mesh)

func sync_volumes() -> void:
    # From the shins (or the folded knees, in flight) up to the chest.
    # No tall column from the ground into the sky during passes.
    var legs := is_intact(LOWER)
    var top := maxf(_chest.global_position.y, _pelvis.global_position.y) + 0.34
    var bottom := _pelvis.global_position.y - 0.34
    if legs:
        for foot in _feet:
            bottom = minf(bottom, foot.global_position.y)
        for knee in _knees:
            bottom = minf(bottom, knee.global_position.y - 0.12)
    else:
        bottom -= 0.25        # ちぎれた断面の下まで
    var center := _pelvis.global_position.lerp(_chest.global_position, 0.53 if legs else 0.75)
    center.y = (top + bottom) * 0.5
    var half := Vector3(0.86, (top - bottom) * 0.5, 0.91)
    var body := AABB(center - half, half * 2.0)
    # Nothing shrinks when KITE folds: the full-size legs lie behind the chest,
    # so the footprint has to reach both ends of the body.
    for end in [_chest.global_position, _pelvis.global_position]:
        end.y = center.y
        body = body.merge(AABB(end - Vector3(0.7, 0.0, 0.7), Vector3(1.4, 0.0, 1.4)))
    _boxes[""] = body
    # 下半身の箱は、本体と同じ足元で、腰より下だけ。刃の届く所は本体と変わらない
    var low := body
    low.size.y = maxf(0.6, minf(body.size.y, _pelvis.global_position.y + 0.30 - body.position.y))
    _boxes[LOWER] = low
    for id in WINGS:
        # Include the lower attachment on the shoulder, not the distal foil.
        # Keep sampling this same socket even while it is the broken combo ID.
        var anchor := get_part_center(id)
        _boxes[id] = AABB(anchor - Vector3(0.66, 1.44, 0.74), Vector3(1.32, 1.77, 1.48))
        if not legs:
            # 翼しか狙えない間は、低く垂れた翼にも、胴に張り付いた所からでも刃が届く
            _boxes[id] = (_boxes[id] as AABB).merge(AABB(Vector3(center.x, anchor.y, center.z) - Vector3(0.5, 1.2, 0.5), Vector3(1.0, 1.4, 1.0)))

func get_part_center(id: String) -> Vector3:
    if id == LOWER:
        # 腰と膝の間。飛んで畳んでいる間も脚に付いて行く
        return _pelvis.global_position.lerp((_knees[0].global_position + _knees[1].global_position) * 0.5, 0.55)
    if id == "" and not is_intact(LOWER):
        return _chest.global_transform * Vector3(0.0, -0.20, 0.10)
    if has_part(id):
        var wing: Node3D = parts[id].node
        return wing.global_transform * (_aims[id] as Vector3)
    return (_boxes[""] as AABB).get_center()

func get_part_aabb(id: String) -> AABB:
    return _boxes.get(id, _boxes[""])

func get_part_aim_world(id: String) -> Vector3:
    return get_part_center(id)

func get_part_local_aim(id: String) -> Vector3:
    return get_part_center(id) - global_position

func is_targetable(id: String) -> bool:
    return is_intact(id) and (id == LOWER) == is_intact(LOWER)

## 今狙える所。画面の左右で切り替える時の候補でもある
func targets() -> Array[String]:
    var ids: Array[String] = []
    match stage():
        0: ids = ["", LOWER]
        1:
            for id: String in WINGS:
                if is_intact(id):
                    ids.append(id)
        2: ids = [""]
    return ids

## 今の段で、id が狙えない時に代わりに狙う所
func allowed(id: String, from: Vector3) -> String:
    var ids := targets()
    if id in ids:
        return id
    return LOWER if stage() == 0 else near_wing(from) if stage() == 1 else ""

## 近い方の翼。いま狙っている方が少し遠くても、そのまま狙い続ける。傷を付けた後は、折れるまで移さない(2枚が同時に折れて、片翼の戦いが飛ばないように)
func near_wing(from: Vector3) -> String:
    if _wing_pick != "" and is_intact(_wing_pick) and share(_wing_pick) < 1.0:
        return _wing_pick
    var best := ""
    var least := INF
    for id: String in WINGS:
        if not is_intact(id):
            continue
        var at := get_part_center(id)
        var far := Vector2(at.x - from.x, at.z - from.z).length() - (SWAP if id == _wing_pick else 0.0)
        if far < least:
            least = far
            best = id
    _wing_pick = best
    return best

func get_visible_part_ids(_origin: Vector3, _core_box: AABB) -> Array[String]:
    var ids: Array[String] = []
    for id in targets():
        if id != "":
            ids.append(id)
    return ids

func select_camera_front_part(_view_camera: Camera3D, current: String) -> String:
    return current if is_intact(current) else ""

func _camera_lock_body_volume_distance(a: Vector3, b: Vector3) -> float:
    return _camera_lock_part_volume_distance(a, b, "")

func _camera_lock_part_volume_distance(a: Vector3, b: Vector3, id: String) -> float:
    if not id.is_empty() and not is_intact(id):
        return INF
    # Both horizontal rays must enter the same footprint. Height remains
    # relevant to actual weapon contact; SERA's walking input is planar.
    var box := get_part_aabb(id)
    var center := box.get_center()
    var size := box.size * CAMERA_LOCK_VOLUME_SCALE
    a.y = center.y
    b.y = center.y
    var hit: Variant = AABB(center - size * 0.5, size).intersects_segment(a, b)
    if hit == null:
        return INF
    return a.distance_squared_to(hit as Vector3)

func select_actor_parallel_lines_part(actor_origin: Vector3, _body_center: Vector3) -> String:
    # 自動のロック。下半身 → 近い方の翼 → 本体
    return LOWER if stage() == 0 else near_wing(actor_origin) if stage() == 1 else ""

func get_part_defense(id: String) -> float:
    return 0.10 if is_intact(id) else 0.15

func apply_part_hit(id: String, raw_attack: float, raw_break: float) -> Dictionary:
    var at := stage()
    var result := {"part": id, "body_damage": maxi(1, roundi(raw_attack * (1.0 - get_part_defense(id)))),
        "part_damage": 0.0, "broken": false, "kind": "", "broken_legs": 0}
    if at == 1:
        result.body_damage = 0          # 翼が残っている間、本体の体力は斬っても減らない
    result.body_damage = mini(result.body_damage, maxi(0, floori(minf(room, 1.0e6))))
    var struck := id
    if at == 0 and id == "":
        struck = LOWER
        raw_break *= STRAIN
    if not is_targetable(struck):
        return result
    if struck != LOWER:
        _wing_pick = struck
    var p: Dictionary = parts[struck]
    var before := float(p.integrity)
    p.integrity = maxf(0.0, before - maxf(0.0, raw_break))
    result.part_damage = before - float(p.integrity)
    if p.integrity <= 0.0:
        p.broken = true
        result.broken = true
        result.part = struck
        result.kind = "lower" if struck == LOWER else "wing"
    return result

## 残りの割合。1 が無傷
func share(id: String) -> float:
    return get_part_integrity(id) / maxf(1.0, get_part_max_integrity(id))

func status_line() -> String:
    match stage():
        0: return "LOWER   %d" % ceili(get_part_integrity(LOWER))
        1:
            var left := str(ceili(get_part_integrity(LEFT))) if is_intact(LEFT) else "×"
            var right := str(ceili(get_part_integrity(RIGHT))) if is_intact(RIGHT) else "×"
            return "WING     L  %s     R  %s" % [left, right]
    return "CORE"

func _clear_flash() -> void:
    if _time_left <= 0.0:
        return
    look.flash([])
    _time_left = 0.0

func trigger_part_hit_fx(id: String, duration: float) -> void:
    _clear_flash()
    _flashing = id if is_intact(id) else ""
    _time_left = duration * 0.60
    look.flash(_impact_meshes[_flashing])

func advance_part_hit_fx(delta: float) -> void:
    if delta >= _time_left:
        _clear_flash()
    else:
        _time_left -= delta

func reset_parts() -> void:
    _clear_flash()
    _wing_pick = ""
    for id in ALL:
        parts[id].integrity = Tuning.lower_hp if id == LOWER else Tuning.wing_hp
        parts[id].broken = false
        (parts[id].node as Node3D).show()
