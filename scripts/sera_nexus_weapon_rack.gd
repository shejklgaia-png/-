extends Node3D
## NEXUS floor stand and camera-side customization fixture. The original equipped pieces keep
## their slot, paint, ID pass and highlight. Only their display transforms
## are borrowed while the whole machine is on display.

const DEPTH := 3.0
const ROW_HEIGHT := 222.0
const WIDTH := 570.0
const RIGHT_CENTER := -85.0
const LEFT_CENTER := 180.0
var _plates: Mesh
var _finishes: Array[StandardMaterial3D]
var _back := Node3D.new()
var _clips: Array[Node3D] = []
var _rest: Dictionary = {}
var _deck := Node3D.new()
var _mounts: Array[Dictionary] = []
var _reference: Vector3
var _tap_zone: Rect2
var _divider := 0.0
var _camera: Camera3D
var _last_camera: Transform3D
var _last_fov := -1.0
var _area: Rect2
var _rest_pose: Transform3D
var _display_factor := 1.0
var _floor_factor := 1.0
var _menu_factor := 1.0
const SLIDE_WIDTH := 0.05


func install(camera: Camera3D, plate: Mesh, finishes: Array[StandardMaterial3D]) -> void:
    name = "CustomizeWeaponRail"
    _camera = camera
    _plates = plate
    _finishes = finishes
    set_meta("sera_id_visibility_group", true)
    hide()
    camera.add_child(self)
    # A recessed back keeps the blade legible against the stage lighting.
    # The pads and telescoping rests all bear on the same low deck.
    add_child(_back)
    add_child(_deck)
    _plate(_back, 2, Vector3(0, 0, -46), Vector3(WIDTH, 128, 12))
    _plate(_back, 0, Vector3(0, 0, -38), Vector3(WIDTH - 8, 120, 8))
    _plate(_back, 1, Vector3(0, 0, -30), Vector3(WIDTH - 23, 112, 4))
    _plate(_deck, 0, Vector3(0, 0, -6), Vector3(WIDTH - 10, 20, 91))
    _plate(_deck, 3, Vector3(0, 0, 30), Vector3(WIDTH - 30, 15, 15))
    _plate(_deck, 7, Vector3(0, 0, 39), Vector3(360, 8, 4))
    _plate(_deck, 5, Vector3(0, 0, 42), Vector3(268, 3, 2))
    for side in [-1, 1]:
        _plate(_deck, 0, Vector3(240 * side, -11, 4), Vector3(61, 9, 68))
        _plate(_deck, 4, Vector3(261 * side, 1, 28), Vector3(35, 25, 36))
        _plate(_deck, 6, Vector3(261 * side, 2, 47), Vector3(13, 4, 3))
        _plate(_deck, 3, Vector3(278 * side, 16, -19), Vector3(12, 50, 58))
    for i in 3:
        var clip := Node3D.new()
        add_child(clip)
        _clips.append(clip)
        _plate(clip, 3, Vector3(0, 0, -16), Vector3(18, 1, 16))
        _plate(clip, 4, Vector3(0, 0, 0), Vector3(25, 11, 1))
        _plate(clip, 2, Vector3(0, 0, 0), Vector3(20, 18, 9))
        _plate(clip, 5, Vector3(0, 0, 0), Vector3(9, 3, 2))


func _plate(parent: Node3D, finish: int, at: Vector3, dimensions: Vector3) -> void:
    var plate := MeshInstance3D.new()
    plate.mesh = _plates
    plate.material_override = _finishes[finish]
    plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    plate.position = at
    plate.scale = dimensions
    parent.add_child(plate)


func release() -> void:
    hide()
    top_level = false
    for part: MeshInstance3D in _rest:
        if is_instance_valid(part):
            part.top_level = false
            part.transform = _rest[part]
    _rest.clear()
    _mounts.clear()
    _tap_zone = Rect2()
    _last_fov = -1.0


func display(rig: Node3D) -> void:
    var right: Array = rig.call("get_equipment_visible_meshes", "weapon_r")
    var left: Array = rig.call("get_equipment_visible_meshes", "weapon_l")
    if right.is_empty() and left.is_empty():
        return
    _reference = rig.global_position
    _deck.position.y = -60.0 if left.is_empty() else -80.0
    _back.position.y = 2.0 if left.is_empty() else -2.0
    _back.scale.y = 1.0 if left.is_empty() else 1.22
    var pair := not right.is_empty() and not left.is_empty()
    for clip in _clips:
        clip.hide()
    if not right.is_empty():
        _mount(right, rig.call("get_equipment_selection", "weapon_r"),
            false, RIGHT_CENTER if pair else 0.0)
    if not left.is_empty():
        _mount(left, rig.call("get_equipment_selection", "weapon_l"),
            true, LEFT_CENTER if pair else 0.0)
    show()


func _mount(pieces: Array, model: String, shield: bool, center: float) -> void:
    # Work in the shared carrier frame for multipart equipment. For the
    # katana this includes both the nested sheathed blade and forearm link.
    var first: MeshInstance3D = pieces[0]
    var frame := first.get_parent_node_3d()
    var axes := Basis(Vector3.UP, Vector3.FORWARD, Vector3.LEFT)
    if shield:
        axes = Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
        if model == "AMB":
            frame = first
            axes = Basis.IDENTITY
    elif model == "GS":
        frame = first
        axes = Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
    elif model == "K":
        for part: MeshInstance3D in pieces:
            if part.get_parent().name == &"Katana_l3":
                frame = part.get_parent_node_3d()
                break
        axes = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
    # Unrotate the carrier but keep the rig and equipment scales, including
    # the multiplier applied to the one-handed blade at its socket.
    var frame_pose := frame.global_transform.orthonormalized()
    var to_display := Transform3D(axes, Vector3.ZERO) * frame_pose.affine_inverse()
    var bounds: AABB
    var offsets := {}
    for part: MeshInstance3D in pieces:
        _rest[part] = part.transform
        var local := to_display * part.global_transform
        offsets[part] = local
        var box := local * part.get_aabb()
        bounds = box if part == first else bounds.merge(box)
    for part: MeshInstance3D in pieces:
        part.top_level = true
    _mounts.append({"offsets": offsets, "bounds": bounds, "center": center,
        "shield": shield, "model": model})


func _place(item: Dictionary, factor: float) -> void:
    var bounds: AABB = item.bounds
    var center: float = item.center
    var offset := Vector3(center, 0, 0) - bounds.get_center() * factor
    var pose := global_transform * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * factor), offset)
    for part: MeshInstance3D in item.offsets:
        part.global_transform = pose * item.offsets[part]
    var size := bounds.size * factor
    var bottom := -0.5 * size.y
    if item.shield:
        _support(_clips[2], center, maxf(_deck.position.y + 4.0, bottom), size.z)
        return
    # The katana link hangs below the case. The greatsword's crossguard
    # extends below both the grip and the blade.
    var katana: bool = item.model == "K"
    var grip := bottom * 0.25 if item.model in ["GS", "A", "B"] else bottom
    if katana:
        grip = -3.0
        bottom = grip
    elif item.model == "GS":
        bottom *= 0.92
    _support(_clips[0], center - size.x * (0.19 if katana else 0.32), grip, size.z)
    _support(_clips[1], center + size.x * 0.27, bottom, size.z)


func _support(clip: Node3D, x: float, bottom: float, depth: float) -> void:
    var front := depth * 0.5 + 3.0
    var rear := -maxf(front, 24.0)
    var deck_y := _deck.position.y
    var upright := clip.get_child(0) as Node3D
    upright.position = Vector3(0, (bottom + deck_y) * 0.5, rear)
    upright.scale.y = bottom - deck_y
    var shelf := clip.get_child(1) as Node3D
    shelf.position = Vector3(0, bottom, (front + rear) * 0.5)
    shelf.scale.z = front - rear + 6
    (clip.get_child(2) as Node3D).position = Vector3(0, bottom + 4, front)
    (clip.get_child(3) as Node3D).position = Vector3(0, bottom + 6, front + 5)
    clip.position.x = x
    clip.show()


func mounted_pieces() -> Array[MeshInstance3D]:
    var pieces: Array[MeshInstance3D] = []
    pieces.assign(_rest.keys())
    return pieces


func is_mounted(piece: MeshInstance3D) -> bool:
    return _rest.has(piece)


func park_on_floor(at: Vector3) -> void:
    if _mounts.is_empty():
        return
    # In the room the stand stays on the floor as the camera visits consoles.
    top_level = true
    var unit := 0.0055
    var feet := -_deck.position.y + 15.5
    global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * unit),
        at + Vector3.UP * feet * unit)
    _rest_pose = global_transform
    _fit_mounts(1.0 / unit)
    _floor_factor = _display_factor
    _tap_zone = Rect2()


func slot_at(pixel: Vector2) -> String:
    if not visible or not _tap_zone.has_point(pixel):
        return ""
    if _mounts.size() == 1:
        return "weapon_l" if _mounts[0].shield else "weapon_r"
    return "weapon_l" if pixel.x >= _divider else "weapon_r"


func align_to_area(area: Rect2) -> void:
    if not visible or not area.has_area() or (area == _area and _last_fov == _camera.fov
            and _last_camera == _camera.global_transform):
        return
    _last_camera = _camera.global_transform
    _last_fov = _camera.fov
    _area = area
    var scale_px := area.size.y / ROW_HEIGHT
    # The front of the deep base projects slightly below its centre plane.
    var point := area.get_center() + Vector2.UP * 10.0 * scale_px
    var origin := _camera.project_position(point, DEPTH)
    var across := _camera.project_position(point + Vector2.RIGHT * 100, DEPTH)
    var unit := origin.distance_to(across) * scale_px / 100.0
    global_transform = Transform3D(_camera.global_basis.scaled(Vector3.ONE * unit), origin)
    # A camera-facing rack in the foreground needs the same angular scale as
    # the rig on the rear stage. A close ANGLE zoom may hit the bay limits.
    var distance := -_camera.to_local(_reference).z
    _fit_mounts(DEPTH / (maxf(distance, _camera.near) * unit))
    _rest_pose = global_transform
    _menu_factor = _display_factor
    _tap_zone = Rect2(point - Vector2(WIDTH * 0.5, 96) * scale_px, Vector2(WIDTH, 208) * scale_px)
    _divider = point.x + 100.0 * scale_px


func _fit_mounts(factor: float) -> void:
    for item in _mounts:
        var span: Vector3 = item.bounds.size
        var width := 520.0 if _mounts.size() == 1 else (152.0 if item.shield else 355.0)
        var height := 166.0 if item.shield else 110.0
        factor = minf(factor, minf(width / maxf(span.x, 0.001), height / maxf(span.y, 0.001)))
    _display_factor = factor
    for item in _mounts:
        _place(item, factor)


func slide_horizontal(fraction: float) -> void:
    if not visible or _mounts.is_empty():
        return
    # Only translate along camera right. Never interpolate the two 3D poses.
    var pose := _rest_pose
    var depth := maxf(-_camera.to_local(pose.origin).z, _camera.near)
    var width := _camera.get_viewport().get_visible_rect().size.x
    var span := _camera.project_position(Vector2(width, 0), depth).distance_to(
        _camera.project_position(Vector2.ZERO, depth))
    pose.origin -= _camera.global_basis.x * span * SLIDE_WIDTH * clampf(fraction, 0.0, 1.0)
    global_transform = pose
    for item in _mounts:
        _place(item, _display_factor)


func hold_in_frame(overview: Transform3D, area: Rect2, t: float, returning: bool) -> void:
    if not visible or not top_level or _mounts.is_empty() or not area.has_area():
        return
    # Both displays are centred. Hold the same horizontal inset while the
    # view changes, instead of leaving the floor rack behind the moving camera.
    var floor_local := overview.affine_inverse() * _rest_pose
    var px := area.size.y / ROW_HEIGHT
    var point := area.get_center() + Vector2.UP * 10.0 * px
    var origin := _camera.project_position(point, DEPTH)
    var across := _camera.project_position(point + Vector2.RIGHT * area.size.x, DEPTH)
    var span := origin.distance_to(across)
    var unit := span * px / area.size.x
    var menu_local := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * unit), _camera.to_local(origin))
    var pose := floor_local.interpolate_with(menu_local, t)
    pose.origin.x = -span * SLIDE_WIDTH * absf(pose.origin.z) / DEPTH
    global_transform = _camera.global_transform * pose
    var distance := maxf(-_camera.to_local(_reference).z, _camera.near)
    var goal := _menu_factor if returning else DEPTH / (distance * unit)
    _fit_mounts(lerpf(_floor_factor, goal, t))
