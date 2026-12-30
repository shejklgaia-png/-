extends SceneTree
## カスタマイズ画面の機体カードと「この機体から」の絵を、NEXUSの機体をそのまま撮って作る。
## 照明・陰影・枠線・立ち姿はNEXUSのもの。背景は黒と白で2回撮り、build.py が抜く。使い方は README_ja.md。
const Parts = preload("res://scripts/sera_customize_parts.gd")
const BODY: Array[String] = ["head", "torso", "arms", "legs", "booster"]
const SIZE := Vector2i(600, 1000)
const FOV := 24.0
const CARD := Rect2(0, 75, 600, 850) # カード用に写す範囲
const CARD_SHARE := 0.66 # 全身のうち、カードに入れる割合
const ROOM := Vector2(560.0, 930.0) # 全身がこの大きさに入る

var nexus: Node
var view: SubViewport
var env: Environment
var look := ""


func _initialize() -> void:
    _run.call_deferred()


func _frames(count: int) -> void:
    for i in count:
        await process_frame


func _snap(back: Color) -> Image:
    env.background_color = back
    RenderingServer.render_loop_enabled = true # 枠線は数コマ遅れて追いつく
    await _frames(4)
    await RenderingServer.frame_post_draw
    RenderingServer.render_loop_enabled = false
    return view.get_texture().get_image()


func _save(back: Color, path: String) -> void:
    (await _snap(back)).save_png(path)


## 写っている機体の範囲
func _bounds() -> Rect2:
    var image := await _snap(Color.MAGENTA)
    var back := image.get_pixel(1, 1)
    var low := Vector2(SIZE)
    var high := Vector2.ZERO
    for y in range(0, SIZE.y, 3):
        for x in range(0, SIZE.x, 3):
            if not image.get_pixel(x, y).is_equal_approx(back):
                low = low.min(Vector2(x, y))
                high = high.max(Vector2(x, y))
    return Rect2(low, high - low)


func _run() -> void:
    var args := OS.get_cmdline_user_args() # 出力フォルダ 担当 担当の数 [型式,型式]
    var out := args[0]
    look = "_HI" if args.size() > 4 and args[4] == "high" else "" # ハイモデル版だけ形の違う機体は「型式_HI」で撮る
    preload("res://scripts/sera_prototype_catalog.gd").high_models_only = look != ""
    var scene: Node = load("res://scenes/command_nexus.tscn").instantiate()
    root.add_child(scene)
    current_scene = scene
    view = scene.get_node("CompletedFrameContainer/CompletedFrame")
    nexus = view.get_node("CommandNexusWorld")
    while nexus.outline == null or nexus.cam == null or not is_instance_valid(nexus.sera_display_rig):
        await process_frame
    await _frames(10)
    nexus.hud.hide()
    nexus.outline.hide()
    nexus._weapon_rack.release()
    nexus.set_process(false)
    for room in nexus.nexus_room_visuals:
        room.hide()
    for child in nexus.sera_display_stand.get_children():
        if child is Node3D and child != nexus.sera_display_rig:
            child.hide()
    for node in nexus.find_children("*", "WorldEnvironment", true, false):
        env = node.environment
    env.background_mode = Environment.BG_COLOR
    var rig: Node3D = nexus.sera_display_rig
    rig.rotation.y = PI + deg_to_rad(-20.0)
    var cam: Camera3D = nexus.cam
    var list: Array = Parts.machines().filter(func(entry: Dictionary) -> bool: return entry["whole"])
    if args.size() > 3:
        list = list.filter(func(entry: Dictionary) -> bool: return entry["id"] in args[3].split(","))
    for i in range(list.size()):
        if i % int(args[2]) == int(args[1]):
            await _shoot(rig, cam, list[i], out)
    quit()


func _shoot(rig: Node3D, cam: Camera3D, machine: Dictionary, out: String) -> void:
    var id: String = machine["id"]
    for slot in ["torso", "arms", "legs", "head"]:
        rig.call("set_equipment_selection", slot, machine["sets"][slot])
    var boosted: bool = machine["sets"].has("booster")
    if boosted:
        rig.call("set_equipment_selection", "booster", id)
    rig.call("set_equipment_selection", "weapon_r", "AMB")
    nexus._apply_baked_nexus_pose()
    await _frames(3)
    var hidden: Array[MeshInstance3D] = []
    var hands: Array[String] = ["weapon_l"]
    if Parts.HandRules.built_in_weapon({"arms": id}).is_empty():
        hands.append("weapon_r")
    if not boosted:
        hands.append("booster")
    for slot in hands:
        for mesh: MeshInstance3D in rig.call("get_equipment_visible_meshes", slot):
            mesh.hide()
            hidden.append(mesh)
    var box := AABB()
    var trunk := AABB()
    var shown: Dictionary = {}
    for slot in BODY + ["weapon_r"]:
        shown[slot] = rig.call("get_equipment_visible_meshes", slot).filter(func(mesh: MeshInstance3D) -> bool:
            return mesh.visible)
        for mesh: MeshInstance3D in shown[slot]:
            var area := mesh.global_transform * mesh.get_aabb()
            box = area if box.size == Vector3.ZERO else box.merge(area)
            if slot == "torso":
                trunk = area if trunk.size == Vector3.ZERO else trunk.merge(area)
    # いったん全体を写し、写った大きさを測ってから、全身がちょうど入る所へ寄る
    var lens := tan(deg_to_rad(FOV * 0.5))
    var aim := box.get_center()
    var away := maxf(box.size.y, box.size.x * SIZE.y / SIZE.x) * 0.6 / lens
    var from := Vector3(0.0, 0.06, 1.0).normalized()
    cam.fov = FOV
    for i in 2:
        cam.look_at_from_position(aim + from * away, aim)
        var seen := await _bounds()
        var unit := 2.0 * away * lens / SIZE.y
        var off := seen.get_center() - Vector2(SIZE) * 0.5
        aim += cam.global_basis.x * off.x * unit - cam.global_basis.y * off.y * unit
        away *= maxf(seen.size.x / ROOM.x, seen.size.y / ROOM.y)
    cam.look_at_from_position(aim + from * away, aim)
    await _save(Color.BLACK, "%s/%s_dark.png" % [out, id + look])
    await _save(Color.WHITE, "%s/%s_light.png" % [out, id + look])
    # 部位だけの絵。build.py が全身の絵と比べて、どこを押すとどの部位かの地図を作る
    for slot in BODY:
        if (shown[slot] as Array).is_empty():
            continue
        for other in shown:
            for mesh: MeshInstance3D in shown[other]:
                mesh.visible = other == slot or (slot == "arms" and other == "weapon_r")
        await _save(Color.BLACK, "%s/%s_%s.png" % [out, id + look, slot])
    for other in shown:
        for mesh: MeshInstance3D in shown[other]:
            mesh.show()
    # カード：同じ所から、頭の上〜腿だけに寄る。横は胴の中央に合わせる
    var whole := await _bounds()
    var part := whole.size.y * CARD_SHARE
    var ratio := view.get_visible_rect().size.x / SIZE.x # 画素から、カメラの関数が使う画面座標へ
    var spot := Vector2(cam.unproject_position(trunk.get_center()).x, (whole.position.y - 12.0 + part * 0.5) * ratio)
    cam.look_at(cam.project_position(spot, away))
    cam.fov = rad_to_deg(2.0 * atan(lens * part / CARD.size.y))
    await _save(Color.BLACK, "%s/%s_card_dark.png" % [out, id + look])
    await _save(Color.WHITE, "%s/%s_card_light.png" % [out, id + look])
    for mesh in hidden:
        if is_instance_valid(mesh):
            mesh.show()
    print("shot ", id)
