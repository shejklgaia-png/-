extends Node
## Low-cost scene-local wall-clock frame interval telemetry, not GPU timing.
## 3D scaling never changes the canvas or pointer coordinate space.
const Settings = preload("res://scripts/sera_graphics_settings.gd")
const SAMPLE_COUNT := 300
var samples := PackedFloat32Array()
var count: int = 0
var index: int = 0
var last_usec: int = 0
var last_scene: int = 0
var last_limit: int = 0
var elapsed: float = 0.0
var adaptive_enabled: bool = false
var slow_windows: int = 0
var fast_windows: int = 0
var active_viewport: SubViewport
var resolution_percent: int = Settings.DEFAULT_RESOLUTION_PERCENT
var viewport_baseline: float = 1.0
var _logical_3d_size := Vector2i.ZERO
var _physical_3d_size := Vector2i.ZERO
var _logical_canvas_transform := Transform2D.IDENTITY
var _surface_dirty: bool = true
var _managed_frame: bool = false
var scale_index: int = 0
const SCALES: Array[float] = [1.0, 0.9, 0.8]
const UI_JOB_BUDGET_USEC: int = 1800
const UI_JOBS_PER_FRAME: int = 3
var ui_jobs: Array[Dictionary] = []

func _ready() -> void:
    add_child(preload("res://scripts/sera_audio_mix.gd").new())
    samples.resize(SAMPLE_COUNT)
    resolution_percent = Settings.get_resolution_percent()
    _apply_resolution()
    get_tree().scene_changed.connect(_bind_scene_viewport)
    get_tree().root.size_changed.connect(_flag_surface_resize)
    adaptive_enabled = Settings.get_enabled("adaptive_3d_resolution")
    Settings.apply_cel_strength(Settings.get_cel_strength())
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = 9000
    set_dev_stats(Settings.get_enabled("dev_stats"))


## 開発用の数字(fps、計算と描く時間、描く回数、三角形)。切の時は節を置かない
func set_dev_stats(enabled: bool) -> void:
    var shown := get_node_or_null("SeraDevStats")
    if enabled and shown == null:
        add_child(load("res://scripts/sera_dev_stats.gd").new())
    elif not enabled and shown != null:
        shown.queue_free()


func set_adaptive_enabled(enabled: bool) -> void:
    adaptive_enabled = enabled
    slow_windows = 0
    fast_windows = 0
    if not enabled:
        scale_index = 0
        _apply_resolution()


func set_resolution_percent(percent: int) -> bool:
    if not Settings.set_resolution_percent(percent):
        return false
    resolution_percent = percent
    scale_index = 0
    slow_windows = 0
    fast_windows = 0
    _apply_resolution()
    return true


func _bind_scene_viewport() -> void:
    var scene := get_tree().current_scene
    var next: SubViewport
    if is_instance_valid(scene):
        next = scene.get_node_or_null("CompletedFrameContainer/CompletedFrame") as SubViewport
        if next == null:
            next = scene.get_node_or_null("CompletedFrameContainer/CompletedBattleFrame") as SubViewport
    if next != null and is_instance_valid(active_viewport) and next == active_viewport:
        return
    if is_instance_valid(active_viewport):
        _restore_logical_surface(active_viewport)
        active_viewport.scaling_3d_scale = viewport_baseline
    active_viewport = next
    _managed_frame = false
    _surface_dirty = true
    _logical_3d_size = Vector2i.ZERO
    _physical_3d_size = Vector2i.ZERO
    if is_instance_valid(active_viewport):
        active_viewport.size_changed.connect(_flag_surface_resize)
    viewport_baseline = active_viewport.scaling_3d_scale if is_instance_valid(active_viewport) else 1.0
    scale_index = 0
    slow_windows = 0
    fast_windows = 0
    _apply_resolution()


func _flag_surface_resize() -> void:
    _surface_dirty = true


func _restore_logical_surface(vp: SubViewport) -> void:
    if vp.size_changed.is_connected(_flag_surface_resize):
        vp.size_changed.disconnect(_flag_surface_resize)
    if not _managed_frame:
        return
    var rid := vp.get_viewport_rid()
    RenderingServer.viewport_set_size(rid, vp.size.x, vp.size.y)
    RenderingServer.viewport_set_global_canvas_transform(rid, vp.global_canvas_transform)


func _sync_render_surface() -> void:
    if not is_instance_valid(active_viewport):
        return
    var logical := active_viewport.size
    if logical.x <= 0 or logical.y <= 0:
        return
    var window := get_tree().root
    # canvas_items exposes design coordinates in get_visible_rect(), but its
    # final transform maps to physical game pixels (including tall-phone fit).
    # Avoid Window.get_texture().get_size(): it can count stretch again.
    var factor := window.get_final_transform().get_scale().abs()
    if factor.x <= 0.0 or factor.y <= 0.0:
        return
    var visible := window.get_visible_rect().size
    var physical := Vector2i((Vector2(logical) * factor).round())
    # Full-window SERA scenes occupy the drawable surface; a one-pixel
    # logical aspect rounding discrepancy must not reduce MAX on tall screens.
    if Vector2(logical).is_equal_approx(visible) and window.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND:
        physical = DisplayServer.window_get_size(window.get_window_id())
    if physical.x < 1 or physical.y < 1:
        return
    var canvas := active_viewport.global_canvas_transform
    if not _surface_dirty and logical == _logical_3d_size and physical == _physical_3d_size \
            and canvas == _logical_canvas_transform:
        return
    _surface_dirty = false
    _logical_3d_size = logical
    _physical_3d_size = physical
    _logical_canvas_transform = canvas
    _managed_frame = true
    # Set renderer pixels without changing the SubViewport logical size, UI
    # API, Camera3D projections, or its container's input conversion.
    var rid := active_viewport.get_viewport_rid()
    RenderingServer.viewport_set_size(rid, physical.x, physical.y)
    var ratio := Vector2(physical) / Vector2(logical)
    RenderingServer.viewport_set_global_canvas_transform(rid,
        Transform2D(0.0, ratio, 0.0, Vector2.ZERO) * canvas)


func get_physical_3d_size() -> Vector2i:
    return _physical_3d_size


func _apply_resolution() -> void:
    var selected := float(resolution_percent) / 100.0
    var window := get_tree().root
    # The root Window already has a native-sized canvas_items render target.
    window.scaling_3d_scale = selected
    if is_instance_valid(active_viewport):
        _sync_render_surface()
        # Adaptive never raises the user's cap and cannot fall below 25% MAX.
        active_viewport.scaling_3d_scale = maxf(0.25, selected * SCALES[scale_index])

func _reset_window() -> void:
    count = 0
    index = 0
    elapsed = 0.0

func enqueue_ui_job(owner: Node, task: Callable) -> void:
    if is_instance_valid(owner) and task.is_valid():
        ui_jobs.append({"owner":weakref(owner),"task":task})

func _run_ui_jobs() -> void:
    if ui_jobs.is_empty():
        return
    var started: int = Time.get_ticks_usec()
    var executed: int = 0
    while not ui_jobs.is_empty() and executed < UI_JOBS_PER_FRAME:
        var job: Dictionary = ui_jobs.pop_front()
        var owner: Node = (job["owner"] as WeakRef).get_ref() as Node
        var task: Callable = job["task"]
        if is_instance_valid(owner) and owner.is_inside_tree() and not owner.is_queued_for_deletion() and task.is_valid():
            task.call()
            executed += 1
        if Time.get_ticks_usec()-started >= UI_JOB_BUDGET_USEC:
            break

func _process(_delta: float) -> void:
    var now: int = Time.get_ticks_usec()
    var scene := get_tree().current_scene
    var scene_id: int = scene.get_instance_id() if is_instance_valid(scene) else 0
    var limit: int = Engine.max_fps
    _run_ui_jobs()
    if scene_id != last_scene:
        _bind_scene_viewport()
    _sync_render_surface()
    if last_usec == 0 or scene_id != last_scene or limit != last_limit or limit == 10 or scene_id == 0:
        _reset_window()
        last_scene = scene_id
        last_limit = limit
        last_usec = now
        return
    var ms: float = float(now-last_usec)/1000.0
    last_usec = now
    if ms > 500.0:
        # Exclude app suspension, retain ordinary slow frames.
        _reset_window()
        return
    samples[index] = ms
    index = (index+1)%SAMPLE_COUNT
    count = mini(count+1,SAMPLE_COUNT)
    elapsed += ms/1000.0
    if elapsed < 5.0 or count < 30:
        return
    var ordered := samples.slice(0,count)
    ordered.sort()
    var p95: float = ordered[clampi(ceili(count*0.95)-1,0,count-1)]
    var p99: float = ordered[clampi(ceili(count*0.99)-1,0,count-1)]
    var worst: float = ordered[count-1]
    print("SERA_FRAME ", scene.name, " cap=", limit, " p95_ms=", snappedf(p95,0.1), " p99_ms=", snappedf(p99,0.1), " max_ms=", snappedf(worst,0.1))
    # Hysteresis, conservative steps, no input/physics/outline viewport changes.
    if adaptive_enabled and is_instance_valid(active_viewport) and (
            active_viewport.name == &"CompletedFrame") and limit >= 30:
        var target: float = 1000.0/float(limit)
        slow_windows = slow_windows+1 if p95 > target*1.35 else 0
        fast_windows = fast_windows+1 if p95 < target*1.12 else 0
        var next: int = scale_index
        if slow_windows >= 2:
            next = mini(scale_index+1,SCALES.size()-1)
        elif fast_windows >= 4:
            next = maxi(scale_index-1,0)
        if next != scale_index:
            scale_index = next
            _apply_resolution()
            slow_windows = 0
            fast_windows = 0
    _reset_window()
