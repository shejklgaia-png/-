extends CanvasLayer
const LOAD_TIMEOUT_MS: int = 60000
const RECOVERY_SCENE := "res://scenes/sera_startup_mode.tscn"
## Startup menu/Combat/Training -> NEXUS. Root-owned black cover survives the old
## CompletedBattleFrame and the new CompletedFrame SubViewport.
const FADE_OUT_SECONDS: float = 0.55
const FADE_IN_SECONDS: float = 0.8
const NexusR6Interior = preload("res://scripts/nexus_r6_interior.gd")
## 機体の全身図の画面。起動画面から入る時だけ使うので、その時に読む。
const TITLE_SCREEN := "res://scripts/sera_title_screen.gd"
const NEXUS_WORLD_PATH: NodePath = ^"CompletedFrameContainer/CompletedFrame/CommandNexusWorld"

var _cover: ColorRect
var _source: Node
## 起動画面から入る時は true。暗い幕が開くと機体の全身図で、タップするとNEXUSのカメラへ動く。
var opening := false

func run(source: Node, scene_path: String) -> void:
    _source = source
    process_mode = Node.PROCESS_MODE_ALWAYS
    layer = 200
    _cover = ColorRect.new()
    _cover.color = Color.BLACK
    _cover.modulate.a = 0.0
    _cover.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(_cover)
    _cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var fade := create_tween()
    fade.set_ignore_time_scale(true)
    fade.tween_property(_cover, "modulate:a", 1.0, FADE_OUT_SECONDS
        ).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    await fade.finished
    _cover.modulate.a = 1.0
    var tree := get_tree()
    # Present an entirely black frame before any destination loading.
    await tree.process_frame
    if RenderingServer.render_loop_enabled:
        await RenderingServer.frame_post_draw
    else:
        await tree.process_frame
    var request: Error = OK
    var previous_status := ResourceLoader.load_threaded_get_status(scene_path)
    if previous_status not in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
        request = ResourceLoader.load_threaded_request(scene_path, "PackedScene")
    if request != OK:
        await _recover("Combat return load request failed: %d" % request)
        return
    var deadline_ms := Time.get_ticks_msec() + LOAD_TIMEOUT_MS
    if opening and NexusR6Interior.begin_prefetch():
        await NexusR6Interior.finish_prefetch(tree, deadline_ms)
    var status := ResourceLoader.load_threaded_get_status(scene_path)
    while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
        if Time.get_ticks_msec() >= deadline_ms:
            await _recover("NEXUS scene resource load timed out")
            return
        await tree.process_frame
        status = ResourceLoader.load_threaded_get_status(scene_path)
    if status != ResourceLoader.THREAD_LOAD_LOADED:
        await _recover("Combat return load failed: %d" % status)
        return
    var packed := ResourceLoader.load_threaded_get(scene_path) as PackedScene
    if packed == null:
        await _recover("Combat return scene invalid")
        return
    var error := tree.change_scene_to_packed(packed)
    if error != OK:
        await _recover("Combat return scene change failed: %d" % error)
        return
    await tree.scene_changed
    var world := tree.current_scene.get_node_or_null(NEXUS_WORLD_PATH)
    # scene_changed alone does not mean the budgeted NEXUS world is ready.
    deadline_ms = Time.get_ticks_msec() + LOAD_TIMEOUT_MS
    while is_instance_valid(world) and not bool(world.get_meta("sera_nexus_boot_complete", false)):
        if world.get_script() == null or Time.get_ticks_msec() >= deadline_ms:
            break
        await tree.process_frame
    if not is_instance_valid(world) or not bool(world.get_meta("sera_nexus_boot_complete", false)):
        await _recover_after_scene_change()
        return
    await tree.process_frame
    await tree.process_frame
    if RenderingServer.render_loop_enabled:
        await RenderingServer.frame_post_draw
    var title := _open_title(world) if opening and is_instance_valid(world) else null
    if title != null:
        # 低いカメラと消灯の絵ができてから、幕を開ける
        await tree.process_frame
        await tree.process_frame
        _reveal()
        await title.finished
    else:
        if is_instance_valid(world) and world.has_method("start_entry_bgm"):
            world.call("start_entry_bgm")
        await _reveal()
    queue_free()

func _open_title(world: Node3D) -> Control:
    var script := load(TITLE_SCREEN) as Script if ResourceLoader.exists(TITLE_SCREEN) else null
    if script == null or not script.can_instantiate():
        return null
    var title := script.new() as Control
    title.name = "SeraTitleScreen"
    add_child(title)
    move_child(title, 0)     # 黒い幕の下
    if title.open(world):
        return title
    title.queue_free()
    return null

func _input(_event: InputEvent) -> void:
    get_viewport().set_input_as_handled()

func _reveal() -> void:
    var fade := create_tween()
    fade.set_ignore_time_scale(true)
    fade.tween_property(_cover, "modulate:a", 0.0, FADE_IN_SECONDS
        ).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    await fade.finished

# The previous scene is already gone; return to a working menu instead of
# leaving a permanent loading overlay above a partially constructed world.
func _recover_after_scene_change() -> void:
    push_error("NEXUS: world did not finish startup")
    var tree := get_tree()
    SeraSave.requested_nexus_target = ""
    if tree.change_scene_to_file(RECOVERY_SCENE) == OK:
        await tree.scene_changed
        var message := tree.current_scene.get("status") as Label
        if message != null:
            message.text = "NEXUSの読み込みに失敗しました。再入場してください。"
    queue_free()


func _recover(message: String) -> void:
    push_error(message)
    await _reveal()
    if is_instance_valid(_source):
        _source.set("_returning_to_nexus", false)
    queue_free()
