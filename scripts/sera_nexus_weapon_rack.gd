extends Node3D
## Camera-side NEXUS display fixture. The original equipped pieces keep
## their slot, paint, ID pass and highlight. Only their display transforms
## are borrowed while the whole machine is visible in CUSTOMIZE.

const DEPTH := 3.0
const WIDTH := 310.0
const DECK_Y := -48.0
var _plates: Mesh
var _finishes: Array[StandardMaterial3D]
var _back := Node3D.new()
var _clips: Array[Node3D] = []
var _rest: Dictionary = {}
var _on_rail: Dictionary = {}
var _camera: Camera3D
var _last_camera: Transform3D
var _last_fov := -1.0
var _column: Rect2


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
    _back.position.y = DECK_Y
    _plate(_back, 2, Vector3(0, 49, -40), Vector3(300, 102, 12))
    _plate(_back, 0, Vector3(0, 49, -33), Vector3(296, 96, 8))
    _plate(_back, 1, Vector3(0, 48, -28), Vector3(283, 87, 4))
    _plate(self, 0, Vector3(0, DECK_Y, -7), Vector3(291, 20, 71))
    _plate(self, 3, Vector3(0, DECK_Y, 27), Vector3(269, 14, 10))
    _plate(self, 7, Vector3(0, DECK_Y, 32), Vector3(202, 8, 3))
    _plate(self, 5, Vector3(0, DECK_Y, 34), Vector3(147, 3, 2))
    for side in [-1, 1]:
        _plate(self, 0, Vector3(111 * side, DECK_Y - 11, 4), Vector3(55, 9, 58))
        _plate(self, 4, Vector3(128 * side, DECK_Y + 1, 22), Vector3(32, 24, 26))
        _plate(self, 6, Vector3(128 * side, DECK_Y + 2, 36), Vector3(13, 4, 3))
        _plate(self, 3, Vector3(144 * side, -30, -15), Vector3(10, 46, 45))
    for i in 3:
        var clip := Node3D.new()
        add_child(clip)
        _clips.append(clip)
        _plate(clip, 3, Vector3(0, 0, -16), Vector3(14, 1, 15))
        _plate(clip, 4, Vector3(0, 0, 0), Vector3(22, 9, 1))
        _plate(clip, 2, Vector3(0, 0, 0), Vector3(18, 15, 8))
        _plate(clip, 5, Vector3(0, 0, 0), Vector3(8, 3, 2))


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
    for part: MeshInstance3D in _rest:
        if is_instance_valid(part):
            part.top_level = false
            part.transform = _rest[part]
    _rest.clear()
    _on_rail.clear()
    _last_fov = -1.0


func display(rig: Node3D) -> void:
    var right: Array = rig.call("get_equipment_visible_meshes", "weapon_r")
    var left: Array = rig.call("get_equipment_visible_meshes", "weapon_l")
    if right.is_empty() and left.is_empty():
        return
    # Keep the lower edge fixed and extend the back only for a shield.
    _back.scale.y = 0.78 if left.is_empty() else 1.0
    var pair := not right.is_empty() and not left.is_empty()
    for clip in _clips:
        clip.hide()
    if not right.is_empty():
        _mount(right, rig.call("get_equipment_selection", "weapon_r"),
            false, -45.0 if pair else 0.0, 185.0 if pair else 272.0)
    if not left.is_empty():
        _mount(left, rig.call("get_equipment_selection", "weapon_l"),
            true, 102.0 if pair else 0.0, 78.0 if pair else 110.0)
    show()


func _mount(pieces: Array, model: String, shield: bool, center: float, width: float) -> void:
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
    var to_display := Transform3D(axes, Vector3.ZERO) * frame.global_transform.affine_inverse()
    var bounds: AABB
    for part: MeshInstance3D in pieces:
        _rest[part] = part.transform
        var local := to_display * part.global_transform
        _on_rail[part] = local
        var box := local * part.get_aabb()
        bounds = box if part == first else bounds.merge(box)
    var factor := minf(width / maxf(bounds.size.x, 0.001), 80.0 / maxf(bounds.size.y, 0.001))
    var offset := Vector3(center, -1, 0) - bounds.get_center() * factor
    var fit := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * factor), offset)
    for part: MeshInstance3D in pieces:
        _on_rail[part] = fit * _on_rail[part]
        part.top_level = true
    var size := bounds.size * factor
    var base := -size.y * 0.5 - 3.0
    if shield:
        _support(_clips[2], center, base, size.z)
    else:
        # The K bracket hangs below its case, and WR05 has a raised hilt.
        # Seat each clip on the piece above it, clear of the central detail.
        if model == "K":
            base = -2.0
        var grip_y := -6.0 if model == "GS" else (-8.0 if model in ["A", "B"] else base)
        _support(_clips[0], center - size.x * (0.19 if model == "K" else 0.32), grip_y, size.z)
        _support(_clips[1], center + size.x * 0.27, base, size.z)


func _support(clip: Node3D, x: float, bottom: float, depth: float) -> void:
    var front := depth * 0.5 + 5.0
    var rear := -maxf(front, 16.0)
    var upright := clip.get_child(0) as Node3D
    upright.position = Vector3(0, (bottom + DECK_Y) * 0.5, rear)
    upright.scale.y = bottom - DECK_Y
    var shelf := clip.get_child(1) as Node3D
    shelf.position = Vector3(0, bottom, (front + rear) * 0.5)
    shelf.scale.z = front - rear + 6
    (clip.get_child(2) as Node3D).position = Vector3(0, bottom + 4, front)
    (clip.get_child(3) as Node3D).position = Vector3(0, bottom + 6, front + 5)
    clip.position.x = x
    clip.show()


func align_to_column(column: Rect2) -> void:
    if not visible or (column == _column and _last_fov == _camera.fov
            and _last_camera == _camera.global_transform):
        return
    _last_camera = _camera.global_transform
    _last_fov = _camera.fov
    _column = column
    # Pixel to camera plane projection, also during ANGLE edits. The rail
    # does not orbit with the rig and never participates in drag hit testing.
    var scale_px := minf(column.size.x / WIDTH, column.size.y / 755.0)
    # Follow the bottom of the equipment list on compact displays. On
    # tall phones keep the stand near SERA, above the lower controls.
    var center := column.get_center()
    var point := Vector2(center.x, minf(column.end.y - 78.0 * scale_px,
        center.y + 314.0 * scale_px))
    var origin := _camera.project_position(point, DEPTH)
    var unit := origin.distance_to(_camera.project_position(point + Vector2.RIGHT * 100, DEPTH))
    var orientation := _camera.global_basis.scaled(Vector3.ONE * (unit * scale_px / 100.0))
    var pose := Transform3D(orientation, origin)
    global_transform = pose
    for part: MeshInstance3D in _on_rail:
        part.global_transform = pose * _on_rail[part]
