extends SubViewport
## 下の列の「自分の機体」に出す小さな姿。同じNEXUSの世界を、機体だけ写るカメラで1枚だけ撮る。
## 装備や塗装が変わった時にだけ撮り直す。
signal taken(art: Texture2D)

const LAYER := 1 << 18 # 機体だけを写すための層。撮る間だけ付ける
const FOV := 24.0

var _cam: Camera3D
var _asked := false
var _busy := false


func _init() -> void:
    size = Vector2i(168, 150)
    transparent_bg = true
    render_target_update_mode = SubViewport.UPDATE_DISABLED
    msaa_3d = Viewport.MSAA_4X
    _cam = Camera3D.new()
    _cam.fov = FOV
    _cam.cull_mask = LAYER
    add_child(_cam)


## 次の合間に撮り直す。続けて何度呼んでも1回だけ。
func ask() -> void:
    _asked = true
    if not _busy:
        _take.call_deferred()


func _take() -> void:
    if _busy or not _asked or not is_inside_tree():
        return
    _busy = true
    while _asked:
        _asked = false
        await _shoot()
    _busy = false


func _shoot() -> void:
    var sheet: Node = get_parent()
    var rig: Node3D = sheet.host.sera_display_rig
    if not is_instance_valid(rig):
        return
    world_3d = sheet.get_viewport().find_world_3d()
    var room: WorldEnvironment = null
    var meshes: Array[MeshInstance3D] = []
    for part in ["head", "torso", "arms", "legs", "booster", "weapon_r", "weapon_l"]:
        for mesh: MeshInstance3D in rig.call("get_equipment_visible_meshes", part):
            meshes.append(mesh)
    var box: AABB = sheet.body_box()
    if meshes.is_empty() or not box.has_surface():
        return
    if _cam.environment == null: # 部屋の背景と霧は入れない。明るさは部屋に合わせる
        room = sheet.host.find_children("*", "WorldEnvironment", true, false).pop_back()
        _cam.environment = room.environment.duplicate() if room != null else Environment.new()
        _cam.environment.background_mode = Environment.BG_CLEAR_COLOR
        _cam.environment.fog_enabled = false
    var grown := rig.global_basis.get_scale()
    var high := maxf(box.size.y * grown.y, box.size.x * grown.x * size.y / size.x) * 1.04
    var center := rig.global_position + Vector3.UP * box.get_center().y * grown.y
    _cam.look_at_from_position(center + Vector3(0.0, 0.06, 1.0).normalized() * high * 0.5 / tan(deg_to_rad(FOV * 0.5)), center)
    for mesh in meshes:
        mesh.layers |= LAYER
    _cam.current = true
    render_target_update_mode = SubViewport.UPDATE_ONCE
    await RenderingServer.frame_post_draw
    for mesh in meshes:
        if is_instance_valid(mesh):
            mesh.layers &= ~LAYER
    var image := get_texture().get_image()
    if image != null and not image.is_empty():
        taken.emit(ImageTexture.create_from_image(image))
