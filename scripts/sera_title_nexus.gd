extends "res://scripts/command_nexus.gd"
## タイトル画面のネクサス。部屋・照明・自機・展示の姿勢は、本物のネクサスの組み立てをそのまま使う。
## 操作の板、台座の選択、音、セーブへの書き込みは持たない。カメラだけを、機体の足元の前に低く置く。
const Lamps = preload("res://scripts/sera_title_lamps.gd")
signal built(ok: bool)
const AIM := Vector3(0.34, 0.0, 1.0)   # 機体から見たカメラの向き（少し右の前）
const LENS := 46.0                     # 720×1280 の時の縦の画角
const EYE_ABOVE_PAD := 0.16            # 台の面から、カメラまでの高さ
const TOP_LINE := 0.245                # 機体の頭を置く、画面の上からの割合（ロゴのすぐ下）
const FOOT_LINE := 0.955               # 足元
const SIDE_LINE := 1.06                # 横のはみ出しの許し。広い翼や砲は、少し切れてよい
const DARK := 0.42                     # 起動前の部屋の明るさ

var lamps := Lamps.new()
var power := 0.0
var _room_light := 1.0
var _base_eye := Vector3.ZERO
var _look := Vector3.ZERO
var _sway := 0.0


func _ready() -> void:
    process_priority = 9000
    set_meta("sera_graphics_outline_category", "base")
    set_meta("sera_nexus_room_budget", true)
    set_meta("sera_outline_role", "facility")
    var tree := get_tree()
    _load_nexus_ambience()
    _room_light = _ambience_value
    _environment()
    _r6 = NexusR6Interior.new()
    if not _r6.mount(self, target_parts, _ambience_materials):
        built.emit.call_deferred(false)
        return
    await tree.process_frame
    if not is_inside_tree():
        return
    _deployment_gate_lightspill()
    nexus_room_motion = NexusRoomMotion.new()
    add_child(nexus_room_motion)
    nexus_room_motion.bind_interior(_r6.root,
        NexusDeploymentWallDock.add_launch_status(_r6.anchor("DEPLOYMENT")))
    _nexus_practical_lights()
    await tree.process_frame
    if not is_inside_tree():
        return
    _sera_display()
    if not is_instance_valid(sera_display_rig) or not bool(sera_display_rig.get("equipment_display_ready")):
        built.emit(false)
        return
    _nexus_apply_practical_shading(sera_display_rig, true, true)
    _camera()
    # 武器はネクサスと同じく手から外す。棚はカメラの前をふさぐので出さない
    _weapon_rack.hide()
    for piece in _weapon_rack.mounted_pieces():
        piece.hide()
    # 検査の輪は、機体の前を通るので止める
    var scanner := _r6.root.get_node_or_null("Scanner") as Node3D
    if scanner != null:
        scanner.hide()
    lamps.bind(sera_display_rig, self)
    var ink := SeraViewEdges.new()
    ink.name = "ViewEdges"
    ink.set_outline_profile(4)
    ink.set_nexus_scenery_filter(_scenery_filter_value)
    _nexus_id_outline = ink
    add_child(ink)
    set_power(0.0)
    _frame_low()
    built.emit(true)


## 機体の大きさに合わせて、足元の低い所から見上げる位置を決める。
func _frame_low() -> void:
    if cam == null:
        return
    var points := PackedVector3Array()
    for part: PackedVector3Array in target_parts.get("CUSTOMIZE", []):
        for i in range(0, part.size(), maxi(1, part.size() / 60)):
            points.append(part[i])
    var view := get_viewport().get_visible_rect().size
    if points.is_empty() or view.x <= 0.0:
        return
    var pad := SERA_STAGE_ORIGIN + Vector3.UP * STAGE_PAD_TOP
    cam.fov = DisplayProfile.vertical_fov(LENS, view)
    cam.near = 0.05
    var way := AIM.normalized()
    var near := 2.0
    var far := 14.0
    for step in 18:
        var gap := (near + far) * 0.5
        if _fits(points, pad + way * gap + Vector3.UP * EYE_ABOVE_PAD, pad, view):
            far = gap
        else:
            near = gap
    _aim_at(points, pad + way * far + Vector3.UP * EYE_ABOVE_PAD, pad)
    _base_eye = cam.position
    lamps.face(_base_eye)


## 上下の中央がそろう向きへカメラを向ける。
func _aim_at(points: PackedVector3Array, eye: Vector3, pad: Vector3) -> Vector2:
    var flat := Vector3(pad.x - eye.x, 0.0, pad.z - eye.z).normalized()
    var top := -PI * 0.5
    var low := PI * 0.5
    for p in points:
        var away := p - eye
        var pitch := atan2(away.y, maxf(0.05, away.dot(flat)))
        top = maxf(top, pitch)
        low = minf(low, pitch)
    var half := tan(deg_to_rad(cam.fov * 0.5))
    var aim_low := -PI * 0.25
    var aim_high := PI * 0.45
    for step in 24:
        var aim := (aim_low + aim_high) * 0.5
        # 頭と足の画面上の中央を、上下の線の中央へ
        var middle := (tan(top - aim) + tan(low - aim)) * 0.5 / half
        if middle > 1.0 - (TOP_LINE + FOOT_LINE):
            aim_low = aim
        else:
            aim_high = aim
    cam.position = eye
    _look = eye + flat * cos(aim_low) + Vector3.UP * sin(aim_low)
    cam.look_at(_look, Vector3.UP)
    return Vector2(tan(top - aim_low), tan(low - aim_low)) / half


func _fits(points: PackedVector3Array, eye: Vector3, pad: Vector3, view: Vector2) -> bool:
    var span := _aim_at(points, eye, pad)
    if (span.x - span.y) * 0.5 > FOOT_LINE - TOP_LINE:
        return false
    var half := tan(deg_to_rad(cam.fov * 0.5)) * view.x / view.y
    var inside := cam.global_transform.affine_inverse()
    for p in points:
        var q := inside * p
        if q.z > -0.3 or absf(q.x / q.z) > half * SIDE_LINE:
            return false
    return true


## 部屋は暗い所から、灯りと一緒にいつもの明るさの少し手前まで戻す。
func set_power(value: float) -> void:
    power = value
    lamps.set_power(value)
    _ambience_value = _room_light * lerpf(DARK, 0.80, smoothstep(0.1, 1.0, value))
    _apply_nexus_ambience()


func _process(delta: float) -> void:
    if _base_eye == Vector3.ZERO:
        return
    # 手持ちではなく、据え置きの台がゆっくり動く程度
    _sway += delta
    cam.position = _base_eye + cam.basis.x * sin(_sway * 0.35) * 0.05
    cam.look_at(_look + cam.basis.x * sin(_sway * 0.35) * 0.012, Vector3.UP)


func _on_display_size_changed() -> void:
    _frame_low()


## ネクサス本体の操作・保存は、タイトルでは動かさない
func _input(_event: InputEvent) -> void:
    pass


func _exit_tree() -> void:
    pass
