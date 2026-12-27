extends RefCounted
## BASE-only frame pacing. Use the native engine FPS limiter rather than
## rendering only every other 60 Hz frame. Animation, Tween and world timers
## continue to use their unmodified real-time delta.
const FrameRateSettings = preload("res://scripts/sera_frame_rate_settings.gd")
const FramePacer = preload("res://scripts/sera_frame_pacer.gd")
const INPUT_LOOP_FPS: int = 60

var _started: bool = false
var _grid_zoomed: bool = false
var _previous_max_fps: int = 0
var _previous_physics_fps: int = 60
var _previous_input_accumulation: bool = true
var _settings_path: String = FrameRateSettings.SETTINGS_PATH
var _world_pacer: RefCounted


func start(_viewport: Viewport,
        settings_path: String = FrameRateSettings.SETTINGS_PATH) -> void:
    if _started:
        return
    _settings_path = settings_path
    _previous_max_fps = Engine.max_fps
    _previous_physics_fps = Engine.physics_ticks_per_second
    _previous_input_accumulation = Input.use_accumulated_input
    _started = true
    _grid_zoomed = false
    # Limit actual frames per second instead of skipping visual output while
    # the scene, animations and camera continue advancing at twice that rate.
    Engine.max_fps = _overview_limit()
    _world_pacer = FramePacer.new(FrameRateSettings.get_limit("base_nexus", _settings_path))
    # Preserve the existing 60 Hz physics cadence and immediate _input events;
    # input delivery is still governed by the platform and engine main loop.
    Engine.physics_ticks_per_second = INPUT_LOOP_FPS
    Input.use_accumulated_input = false


func set_grid_zoomed(enabled: bool) -> void:
    if not _started or _grid_zoomed == enabled:
        return
    _grid_zoomed = enabled
    # Only the close-up GRID edit (including its exit tween) runs at 60 FPS.
    Engine.max_fps = (FrameRateSettings.get_limit("grid", _settings_path) if enabled
        else _overview_limit())


# One viewport has one render rate, so the overview renders at the faster of
# the two BASE settings. world_step() keeps traffic at the BASE rate, and
# each facility paces its own motion at the facility rate.
func _overview_limit() -> int:
    return maxi(FrameRateSettings.get_limit("base_nexus", _settings_path),
        FrameRateSettings.get_limit("base_facility", _settings_path))


func world_step(delta: float) -> float:
    return _world_pacer.step(delta) if _world_pacer != null else delta


func stop() -> void:
    if not _started:
        return
    _started = false
    _grid_zoomed = false
    # BASE FPS settings must not leak into NEXUS or combat.
    Input.use_accumulated_input = _previous_input_accumulation
    Engine.physics_ticks_per_second = _previous_physics_fps
    Engine.max_fps = _previous_max_fps
