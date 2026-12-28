extends Node3D
## NEXUS floor-mounted weapon stand. The original equipped pieces keep
## their slot, paint, ID pass and highlight. Their display transforms follow
## the same fixed world-space stand through both views.

const ModularArmor = preload("res://scripts/sera_modular_armor.gd")
const ClawArms = preload("res://scripts/sera_claw.gd")
const TwinArms = preload("res://scripts/sera_arms.gd")
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")
const FLOOR_UNIT := 0.0055
const CUSTOMIZE_X_OFFSET := 0.85
const ROW_HEIGHT := 222.0
const WIDTH := 570.0
const DECK_Y := -80.0
const FEET_BELOW_DECK := 15.5
const RIGHT_CENTER := -85.0
const LEFT_CENTER := 180.0
const BACK_ORIGINAL_Y := -2.0
const BACK_HIGH_SCALE := 1.22
const BACK_LOW_SCALE := 0.92
const BACK_LOW_Y := BACK_ORIGINAL_Y - 64.0 * (BACK_HIGH_SCALE - BACK_LOW_SCALE)
# Fixed short blade bay; keep a full-height backing behind the shield.
const BACK_SHIELD_BAY_START := 84.0
var _plates: Mesh
var _finishes: Array[StandardMaterial3D]
var _back := Node3D.new()
var _clips: Array[Node3D] = []
var _rest: Dictionary = {}
var _deck := Node3D.new()
var _mounts: Array[Dictionary] = []
var _camera: Camera3D
var _rest_pose: Transform3D
var _display_factor := 1.0


func install(camera: Camera3D, plate: Mesh, finishes: Array[StandardMaterial3D]) -> void:
    name = "CustomizeWeaponRail"
    _camera = camera
    _plates = plate
    _finishes = finishes
    set_meta("sera_id_visibility_group", true)
    hide()
    # The camera is only a read-only projection reference for the HUD.
    camera.get_parent().add_child(self)
    top_level = true
    # A recessed back keeps the blade legible against the stage lighting.
    # The pads and telescoping rests all bear on the same low deck.
    add_child(_back)
    add_child(_deck)
    _deck.position.y = DECK_Y
    _back_plate(2, WIDTH, 128.0, -46.0, 12.0)
    _back_plate(0, WIDTH - 8.0, 120.0, -38.0, 8.0)
    _back_plate(1, WIDTH - 23.0, 112.0, -30.0, 4.0)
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


func _back_plate(finish: int, width: float, height: float, z: float, depth: float) -> void:
    # Two stationary plate profiles, sharing the same lower attachment line.
    # The armoured shield bay stays full-height; the blade bay clears Sera's feet.
    var edge := width * 0.5
    var split := BACK_SHIELD_BAY_START
    _plate(_back, finish, Vector3((split - edge) * 0.5, BACK_LOW_Y, z),
        Vector3(split + edge, height * BACK_LOW_SCALE, depth))
    _plate(_back, finish, Vector3((split + edge) * 0.5, BACK_ORIGINAL_Y, z),
        Vector3(edge - split, height * BACK_HIGH_SCALE, depth))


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
    _mounts.clear()


func display(rig: Node3D) -> void:
    var right: Array = rig.call("get_equipment_visible_meshes", "weapon_r")
    var left: Array = rig.call("get_equipment_visible_meshes", "weapon_l")
    if right.is_empty() and left.is_empty():
        return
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
        if model in ModularArmor.MECH_SHIELDS:
            frame = first
            axes = Basis.IDENTITY
    elif HandRules.swings_greatsword(model):
        frame = first
        axes = Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
    elif HandRules.is_katana(model):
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
    var pair := {}
    if model in HandRules.CLAWS:
        pair = ClawArms.pair_layout(pieces)
    elif HandRules.ARMS.has(model):
        pair = TwinArms.arrange(pieces, model, true)
    for part: MeshInstance3D in pieces:
        _rest[part] = part.transform
        var local: Transform3D = pair[part] if pair.has(part) else to_display * part.global_transform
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
    var katana: bool = HandRules.is_katana(item.model)
    var grip := bottom * 0.25 if item.model in ["A", "B"] or HandRules.swings_greatsword(item.model) else bottom
    if katana:
        grip = -3.0
        bottom = grip
    elif HandRules.swings_greatsword(item.model):
        bottom *= 0.92
        if item.model in HandRules.HAMMERS:
            grip = bottom * 0.12 # 柄は頭の太さの真ん中を通る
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


func park_on_floor(at: Vector3, fraction: float = 0.0) -> void:
    if _mounts.is_empty():
        return
    # Preserve the floor contact and authored orientation in both views.
    # at denotes the bottom of the feet, not the stand centre.
    var feet := -DECK_Y + FEET_BELOW_DECK
    _rest_pose = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * FLOOR_UNIT),
        at + Vector3.UP * feet * FLOOR_UNIT)
    _fit_mounts(1.0 / FLOOR_UNIT)
    slide_horizontal(fraction)


func _display_bounds() -> AABB:
    var bottom := DECK_Y - FEET_BELOW_DECK
    var top := BACK_ORIGINAL_Y + 64.0 * BACK_HIGH_SCALE
    var bounds := AABB(Vector3(-WIDTH * 0.5, bottom, -52.0),
        Vector3(WIDTH, top - bottom, 101.0))
    for item in _mounts:
        var weapon_bounds: AABB = item.bounds
        var center: float = item.center
        var size := weapon_bounds.size * _display_factor
        bounds = bounds.merge(AABB(Vector3(center, 0, 0) - size * 0.5, size))
    return bounds


func projected_rect() -> Rect2:
    # Read-only projection for the touch/UI layout; never feed it back into
    # the stand's world transform.
    if not visible or _mounts.is_empty():
        return Rect2()
    var bounds := _display_bounds()
    var rect := Rect2()
    for i in range(8):
        var point := global_transform * bounds.get_endpoint(i)
        if _camera.is_position_behind(point):
            return Rect2()
        var pixel := _camera.unproject_position(point)
        if i == 0:
            rect = Rect2(pixel, Vector2.ZERO)
        else:
            rect = rect.expand(pixel)
    return rect


func slot_at(pixel: Vector2) -> String:
    if not projected_rect().has_point(pixel):
        return ""
    if _mounts.size() == 1:
        return "weapon_l" if _mounts[0].shield else "weapon_r"
    var divider := _camera.unproject_position(global_transform * Vector3(100, 0, 0)).x
    return "weapon_l" if pixel.x >= divider else "weapon_r"


func _fit_mounts(factor: float) -> void:
    for item in _mounts:
        var span: Vector3 = item.bounds.size
        var width := 520.0 if _mounts.size() == 1 else (152.0 if item.shield else 355.0)
        var height := 166.0 if item.shield else 110.0
        factor = minf(factor, minf(width / maxf(span.x, 0.001), height / maxf(span.y, 0.001)))
    _display_factor = factor


func slide_horizontal(fraction: float) -> void:
    if not visible or _mounts.is_empty():
        return
    # Absolute interpolation against one immutable world-space rest pose.
    # No camera basis, viewport, FOV, depth, rotation or scale enters motion.
    var pose := _rest_pose
    pose.origin.x += CUSTOMIZE_X_OFFSET * clampf(fraction, 0.0, 1.0)
    global_transform = pose
    for item in _mounts:
        _place(item, _display_factor)


## 床の下へ沈める。0で、床に立ついつもの位置。
func sink(depth: float) -> void:
    if not visible or _mounts.is_empty():
        return
    var pose := _rest_pose
    pose.origin.y -= depth
    global_transform = pose
    for item in _mounts:
        _place(item, _display_factor)
