## Runtime performance + deterministic editorial transport.
## setup() after entering the tree. Explicit play() arms end-of-film events.
## Read-only seeks never transfer control. The owner keeps the stage and cast alive.
extends Node3D
const Acting=preload("res://opening/cinema/performance.gd")
const EscapeRun=preload("res://opening/cinema/escape_run.gd")

# Visible only on a failed opening setup. Keep device errors local and
# collect the first script failure before a follow-on null error obscures it.
class OpeningSetupLog extends Logger:
    var _lock := Mutex.new()
    var _detail := ""

    func _log_error(_function: String, file: String, line: int, code: String,
            rationale: String, _editor_notify: bool, error_type: int,
            _script_backtraces: Array[ScriptBacktrace]) -> void:
        if error_type != Logger.ERROR_TYPE_SCRIPT or not file.begins_with("res://"):
            return
        _lock.lock()
        if _detail.is_empty():
            var message := rationale if not rationale.is_empty() else code
            _detail = "%s:%d\n%s" % [file.get_file(), line, message.substr(0, 180)]
        _lock.unlock()

    func first_error() -> String:
        _lock.lock()
        var detail := _detail
        _lock.unlock()
        return detail


signal handoff_requested(snapshot: Dictionary)
signal epilogue_finished
signal cut_changed(index: int, shot_id: String)
signal timeline_sampled(seconds: float)

const Beats = preload("res://opening/cinema/story_beats.gd")
const S = preload("res://opening/cinema/score.gd")
const B = preload("res://opening/cinema/blocking.gd")
const GroundShake = preload("res://opening/cinema/ground_shake.gd")
const Journey=preload("res://opening/cinema/homeward.gd")
var journey:=Journey.new()
const Reunion = preload("res://opening/cinema/reunion.gd")
const Cast = preload("res://opening/cinema/cast.gd")
const DisplayProfile = preload("res://scripts/sera_display_profile.gd")
const Art = preload("res://opening/cinema/art.gd")
const HeadCues = preload("res://opening/cinema/head_cues.gd")
const Sound = preload("res://opening/cinema/sound.gd")
const Weather = preload("res://opening/cinema/weather.gd")
var real_light := preload("res://opening/cinema/real_light.gd").new()
const PhaseMusic = preload("res://opening/audio/phase_lock_r03/phase_music.gd")

const DURATION := S.END
const AFTER_DURATION := S.OUT-S.END
const YARD := "res://opening/environment/salvage_yard.tscn"
var actors := {}
var cast := Cast.new()
var art: Node3D
var audio: Node
var music: PhaseMusic
var weather: Weather
var intake:=preload("res://opening/cinema/intake_ui.gd").new()
var camera: Camera3D
var stage: Node3D
var battle_camera := {}
var blade_id := "A"
var playhead := 0.0
var shot_index := -1
var playing := false
var epilogue := false
var field_active := false
var editing := false
var speed := 1.0
var cut_offsets := {}
var configured := false
var setup_error := ""
var _sent := false
var _return_sent := false
var _actual_outro := false
var _reunion:RefCounted
var _preview_last := -1.0
var _return_from := {}
var _muted := false
var _screening_primed := false
# Bounded OpenGL first-visible work only; do not walk every cut or prime
# the battle and sunny epilogue from the opening menu.
const SCREENING_PRIME_VIEWS: Array[String] = ["01B","03D"]
const SECOND_PRIME_BUDGET_USEC := 750000

# Standalone movie-only first-view preview. Runtime defaults are adjustable,
# not changes to the film clock, score, performance or soundtrack.
const VIEW_TITLE_FADE_SECONDS := 1.25
const VIEW_TITLE_ART := "res://opening/cinema/viewer_title/SERA_core_weathered.png"
const VIEW_TITLE_CAMERA_ADVANCE := Vector3(0., 0., -3.45)
const VIEW_TITLE_CAMERA_LOCK_END := 3.05
const VIEW_TITLE_CAMERA_JOIN := 4.70
var _view_title_available := false
var _view_title_waiting := false
var _view_title_started := false
var _view_title_wait_seconds := 0.
var _view_title_rain_offset := 0.
var _view_title_canvas: CanvasLayer
var _view_title_logo: TextureRect
var _view_title_taps := 0
var _view_title_prompt:Label
const TITLE_REVEAL_SECONDS := 1.6
const TITLE_PROMPT_DELAY := .50
const StartBlink := preload("res://scripts/sera_start_blink.gd")

func _title_opacity(fade:float)->void:
    var wait:=_view_title_wait_seconds
    var hint:=TITLE_REVEAL_SECONDS+TITLE_PROMPT_DELAY
    _view_title_logo.modulate.a=smoothstep(0.,TITLE_REVEAL_SECONDS,wait)*fade
    # 出し終わったら、タイトル画面と同じ調子で点滅する
    _view_title_prompt.modulate.a=StartBlink.alpha(wait-hint)*fade

func _show_view_title() -> void:
    var logo_texture: Texture2D
    if FileAccess.file_exists(VIEW_TITLE_ART):
        var logo_image := Image.new()
        if logo_image.load_png_from_buffer(FileAccess.get_file_as_bytes(VIEW_TITLE_ART)) == OK:
            logo_texture = ImageTexture.create_from_image(logo_image)
    elif ResourceLoader.exists(VIEW_TITLE_ART):
        logo_texture = ResourceLoader.load(VIEW_TITLE_ART) as Texture2D
    if logo_texture == null:
        push_error("Opening movie title: approved weathered mark is missing or invalid.")
        _view_title_available = false
        play()
        return
    _view_title_waiting = true
    _view_title_canvas = CanvasLayer.new()
    _view_title_canvas.name = "OpeningMovieTitleLayer"
    # Above the film's outline but below the host's ordinary Back control.
    _view_title_canvas.layer = 90
    add_child(_view_title_canvas)
    _view_title_logo = TextureRect.new()
    _view_title_logo.name = "SeraApprovedWeatheredWordmark"
    _view_title_logo.texture = logo_texture
    _view_title_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _view_title_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _view_title_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    _view_title_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _view_title_canvas.add_child(_view_title_logo)
    _view_title_logo.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    _view_title_logo.offset_left = -245.
    _view_title_logo.offset_right = 245.
    _view_title_logo.offset_top = -62.
    _view_title_logo.offset_bottom = 62.
    _view_title_prompt=Label.new()
    _view_title_prompt.name="OpeningStartPrompt"
    _view_title_prompt.text="- Tap to Start -"
    _view_title_prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    _view_title_prompt.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    _view_title_prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE
    _view_title_prompt.add_theme_font_size_override("font_size",31)
    _view_title_prompt.add_theme_color_override("font_color",Color("f4e6d2"))
    _view_title_prompt.add_theme_color_override("font_shadow_color",Color(.015,.028,.04,.82))
    _view_title_prompt.add_theme_constant_override("shadow_offset_x",1)
    _view_title_prompt.add_theme_constant_override("shadow_offset_y",2)
    _view_title_prompt.add_theme_constant_override("shadow_outline_size",2)
    _view_title_canvas.add_child(_view_title_prompt)
    _view_title_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    _view_title_prompt.offset_left=-245.
    _view_title_prompt.offset_right=245.
    _view_title_prompt.offset_top=86.
    _view_title_prompt.offset_bottom=137.
    _view_title_wait_seconds=0.
    _title_opacity(1.)
    _sample(0.,false,false)
    set_process(true)
    _title_clear_pointer()
    set_process_input(true)
    set_process_unhandled_input(true)

# Keep a complete gesture owned by one pointer. Raw observations cancel an
# owned drag even if a GUI control consumes its subsequent motion/release.
const VIEW_TITLE_POINTER_NONE := -2
const VIEW_TITLE_POINTER_MOUSE := -1
const VIEW_TITLE_TAP_SLOP := 16.
var _view_title_pointer := VIEW_TITLE_POINTER_NONE
var _view_title_press_at := Vector2.ZERO

func _title_clear_pointer() -> void:
    _view_title_pointer = VIEW_TITLE_POINTER_NONE

func _title_is_tap_region(at: Vector2) -> bool:
    if not get_viewport().get_visible_rect().has_point(at):
        return false
    var host := get_parent()
    var back := host.get("_back") as Control
    return not is_instance_valid(back) or not back.is_visible_in_tree() or not back.get_global_rect().has_point(at)

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
        _title_clear_pointer()

func _input(event: InputEvent) -> void:
    if not _view_title_waiting or _view_title_pointer == VIEW_TITLE_POINTER_NONE:
        return
    if event is InputEventScreenTouch and event.index == _view_title_pointer and event.canceled:
        _title_clear_pointer()
    elif event is InputEventScreenDrag and event.index == _view_title_pointer:
        if event.position.distance_squared_to(_view_title_press_at) > VIEW_TITLE_TAP_SLOP * VIEW_TITLE_TAP_SLOP:
            _title_clear_pointer()
    elif event is InputEventMouseMotion and _view_title_pointer == VIEW_TITLE_POINTER_MOUSE and event.device != InputEvent.DEVICE_ID_EMULATION:
        if event.position.distance_squared_to(_view_title_press_at) > VIEW_TITLE_TAP_SLOP * VIEW_TITLE_TAP_SLOP:
            _title_clear_pointer()
    elif event is InputEventScreenTouch and not event.pressed and event.index == _view_title_pointer:
        if not _title_is_tap_region(event.position):
            _title_clear_pointer()
    elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _view_title_pointer == VIEW_TITLE_POINTER_MOUSE and event.device != InputEvent.DEVICE_ID_EMULATION:
        if not _title_is_tap_region(event.position):
            _title_clear_pointer()

func _unhandled_input(event: InputEvent) -> void:
    if not _view_title_waiting:
        return
    var pointer := VIEW_TITLE_POINTER_NONE
    var pos := Vector2.ZERO
    var pressed := false
    if event is InputEventScreenTouch and not event.canceled and event.index >= 0:
        pointer = event.index
        pos = event.position
        pressed = event.pressed
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
        pointer = VIEW_TITLE_POINTER_MOUSE
        pos = event.position
        pressed = event.pressed
    else:
        return
    if pressed:
        if _view_title_pointer != VIEW_TITLE_POINTER_NONE or not _title_is_tap_region(pos):
            return
        _view_title_pointer = pointer
        _view_title_press_at = pos
        get_viewport().set_input_as_handled()
        return
    if pointer != _view_title_pointer:
        return
    _title_clear_pointer()
    if not _title_is_tap_region(pos) or pos.distance_squared_to(_view_title_press_at) > VIEW_TITLE_TAP_SLOP * VIEW_TITLE_TAP_SLOP:
        return
    get_viewport().set_input_as_handled()
    _view_title_taps += 1
    _view_title_waiting = false
    _view_title_started = true
    _view_title_rain_offset = _view_title_wait_seconds
    set_process_input(false)
    set_process_unhandled_input(false)
    play()

func _title_rain_shader(seconds: float) -> void:
    var material := weather.get("_paint") as ShaderMaterial
    if is_instance_valid(material):
        material.set_shader_parameter("weather_time",seconds)

func _title_camera_and_rain(seconds: float, cut: String, after: bool) -> void:
    if after or cut != "01A":
        return
    var fixed: Dictionary = B.camera(0.,false,battle_camera,cut_offsets)
    var framed: Transform3D = fixed.transform
    framed.origin += VIEW_TITLE_CAMERA_ADVANCE
    # Stage the preloaded rig below frame, including the extra vertical field
    # on a tall handset. It walks in with no visibility change on release.
    var entry:=Beats.ARRIVAL.position_track_interpolate(9,Beats.pace_time(seconds))
    var aspect:=float(battle_camera.get("view_height_factor",1.))
    framed.origin.z-=lerpf(entry.x,entry.y,clampf((aspect-1.)/.3125,0.,1.28))
    var join := smoothstep(Beats.pace_time(VIEW_TITLE_CAMERA_LOCK_END),Beats.pace_time(VIEW_TITLE_CAMERA_JOIN),Beats.pace_time(seconds))
    if join < 1.:
        camera.global_transform = framed.interpolate_with(camera.global_transform,join) if join > 0. else framed
    if _view_title_waiting or not _view_title_started:return
    _title_rain_shader(seconds + _view_title_rain_offset)
    if is_instance_valid(_view_title_logo):
        var blend := smoothstep(0.,VIEW_TITLE_FADE_SECONDS,Beats.pace_time(seconds))
        _title_opacity(1.-blend)
        if blend >= 1.:
            _view_title_canvas.queue_free()
            _view_title_canvas = null
            _view_title_logo = null
            _view_title_prompt = null


func _ready() -> void:
    # The main combat scene switches SceneTree interpolation on. Film transforms
    # are sampled on the render clock, including the shared CRATE and its mask.
    # Leave independent combat bodies free to opt back into physics themselves.
    physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    set_process(false)
    set_process_input(false)

func setup(options: Dictionary = {}) -> bool:
    if configured or not is_inside_tree(): return false
    setup_error = "映画のカメラを準備中"
    camera = options.get("camera") as Camera3D
    if camera == null:
        camera = Camera3D.new()
        camera.name = "OpeningCamera"
    if camera.get_parent() == null: add_child(camera)
    camera.keep_aspect=Camera3D.KEEP_HEIGHT
    camera.near = .08
    camera.far = 200.
    camera.current = true
    setup_error = "背景シーン（salvage_yard.tscn）を読み込めません"
    stage = options.get("stage") as Node3D
    if stage == null and ResourceLoader.exists(YARD):
        var yard := load(YARD) as PackedScene
        if yard != null:
            stage = yard.instantiate() as Node3D
    if stage == null:
        push_error("Opening: supply the production yard before playback.")
        return false
    if stage.get_parent() == null: add_child(stage)
    setup_error = "映画の機体を準備できません"
    var setup_log := OpeningSetupLog.new()
    OS.add_logger(setup_log)
    var cast_ok := cast.setup(self, options) == true
    OS.remove_logger(setup_log)
    if not cast_ok:
        if not cast.setup_error.is_empty():
            setup_error = cast.setup_error
        var detail := setup_log.first_error()
        if not detail.is_empty():
            setup_error += "\n" + detail
        return false
    set_battle_camera(options.get("battle_camera",{}))
    get_viewport().size_changed.connect(_on_view_size)
    blade_id = str(options.get("blade_id","A"))
    if blade_id != "A":
        setup_error = "映画用の初期武器が一致しません"
        push_error("Opening: the selected right-hand starter must match slot A.")
        return false
    actors = {"sera":cast.player,"rig":cast.rig,"crate":cast.partner,"salvage":cast.salvage,"camera":camera,"stage":stage}
    setup_error = "映画の照明・音・最初のカットを準備中"
    art = Art.new()
    art.name = "OpeningArt"
    add_child(art)
    art.setup(cast,options)
    audio = Sound.new()
    audio.name = "OpeningSound"
    add_child(audio)
    _muted = bool(options.get("muted",false))
    audio.setup(_muted)
    if not _muted:
        music = PhaseMusic.new()
        music.name = "OpeningMusic"
        add_child(music)
    weather = Weather.new()
    weather.name = "OpeningWeather"
    add_child(weather)
    weather.setup(art,stage,_muted)
    add_child(intake)
    configured = true
    _view_title_available = bool(options.get("screening_only",false)) and get_parent().scene_file_path == "res://scenes/opening/opening_screening.tscn"
    _sample(0.,false)
    setup_error = ""
    return true

func set_battle_camera(value: Dictionary) -> void:
    battle_camera = value.duplicate()
    var size:=get_viewport().get_visible_rect().size
    battle_camera.view_height_factor=DisplayProfile.height_factor(size)
    if not battle_camera.has("fov"):
        battle_camera.fov=DisplayProfile.vertical_fov(DisplayProfile.COMBAT_REFERENCE_VERTICAL_FOV,size)

func _on_view_size()->void:
    if not configured or not is_inside_tree() or field_active:return
    var factor:=DisplayProfile.height_factor(get_viewport().get_visible_rect().size)
    var old:=float(battle_camera.get("view_height_factor",1.))
    if is_equal_approx(factor,old):return
    battle_camera.view_height_factor=factor
    battle_camera.fov=DisplayProfile.reframe_vertical_fov(float(battle_camera.fov),old,factor)
    if editing and not playing:_sample(playhead,epilogue)

## The caller keeps the existing opaque loading cover on the real viewport.
## On Compatibility, resource creation alone does not warm a visible program.
func prime_screening(current: Callable) -> void:
    if not configured or playing or field_active or epilogue or editing or playhead!=0.:
        return
    if _screening_primed or DisplayServer.get_name()=="headless":
        return
    if RenderingServer.get_current_rendering_method()!="gl_compatibility" or not current.is_valid():
        return
    _screening_primed=true
    # First submit the initial visible view under the cover.
    await RenderingServer.frame_post_draw
    if not is_inside_tree() or not current.call():
        return
    var started:=Time.get_ticks_usec()
    for id:String in SCREENING_PRIME_VIEWS:
        for row:Array in S.SHOTS:
            if row[2]!=id:continue
            _sample(float(row[0]),false,false)
            await RenderingServer.frame_post_draw
            if not is_inside_tree() or not current.call():
                return
            break
        # Weak drivers already paid one synchronous link. Do not stack
        # another unpredictable compile on that loading delay.
        if Time.get_ticks_usec()-started>=SECOND_PRIME_BUDGET_USEC:
            break
    _sample(0.,false,false)

func play() -> void:
    if not configured or field_active or _sent: return
    if _view_title_available and not _view_title_started and not _view_title_waiting and playhead == 0. and not editing:
        _show_view_title()
        return
    if _view_title_waiting:
        return
    epilogue = false
    editing = false
    _preview_last = -1.
    playing = true
    set_process(true)
    _sample(clampf(playhead,0.,S.END),false)
    audio.resume_at(playhead)
    weather.resume()

func pause(keep_rain := false) -> void:
    playing = false
    set_process(false)
    if is_instance_valid(audio): audio.stop_all()
    if is_instance_valid(music): music.halt()
    if not keep_rain and is_instance_valid(weather): weather.silence()

func seek_to(seconds: float) -> void:
    if not configured or field_active or _sent: return
    pause()
    editing = true
    epilogue = seconds > S.END
    _actual_outro = false
    _sample(clampf(seconds,0.,S.OUT),epilogue)

func seek_cut(index: int, fraction := 0.) -> void:
    var i := clampi(index,0,S.SHOTS.size()-1)
    var next_time := float(S.SHOTS[i+1][0]) if i+1 < S.SHOTS.size() else S.OUT
    if S.SHOTS[i][2] == "04CL":
        next_time = S.TRACK_PRESS_OUT
    seek_to(lerpf(S.SHOTS[i][0],next_time,clampf(fraction,0.,1.)))
    if i == S.SHOTS.size()-2 and fraction <= 0. and not field_active and not _sent:
        epilogue = true
        _sample(S.END,true)

## The screening player shares the same timed script and victory pose as
## the continuous movie, but never crosses into the next cut or the battle.
func prepare_screening_cut(index: int, end_index := -1) -> bool:
    if not configured or field_active or _sent or index < 0 or index >= S.SHOTS.size():
        return false
    var start := float(S.SHOTS[index][0])
    var after := start >= S.END
    var end := index + 1 if end_index < 0 else end_index
    if end <= index or end > S.SHOTS.size():
        return false
    var boundary := float(S.SHOTS[end][0]) if end < S.SHOTS.size() else S.OUT
    if end < S.SHOTS.size() and S.SHOTS[end][2] == "04CW":
        boundary = S.TRACK_PRESS_OUT
    if not after and boundary > S.END:
        return false  # A screening range never crosses the battle.
    if not after and _actual_outro:
        return false  # The host rebuilds the set when returning to the rain.
    if after and not _actual_outro:
        play_after_battle({}, false)
    pause()
    editing = true
    epilogue = after
    _preview_last = boundary - 0.000001 if end < S.SHOTS.size() else S.OUT
    _sample(start, after)
    return shot_index == index and _preview_last > start

func play_screening_cut() -> void:
    if editing and _preview_last > playhead:
        preview(_preview_last)

func preview(until: float = S.OUT) -> void:
    if not configured or field_active or _sent: return
    editing = true
    _preview_last = clampf(until,playhead,S.OUT)
    playing = true
    set_process(true)
    audio.resume_at(playhead)
    weather.resume()

func skip() -> void:
    if not configured or editing or field_active: return
    if epilogue: _finish_return()
    else: _handoff()

func _process(delta: float) -> void:
    if _view_title_waiting:
        _view_title_wait_seconds += clampf(delta,0.,.12)
        _title_opacity(1.)
        _title_rain_shader(_view_title_wait_seconds)
        return
    if not configured or not playing: return
    var limit := _preview_last if editing else (S.OUT if epilogue else S.END)
    var old := playhead
    var elapsed := Beats.screen_time(playhead)+clampf(delta,0.,.12)*speed
    var t := minf(limit,Beats.screen_source(elapsed))
    if editing and t > S.END: epilogue = true
    _sample(t,epilogue)
    audio.advance(old,t)
    if is_instance_valid(music): music.follow(Beats.screen_time(t)-(Beats.screen_time(S.END) if epilogue else 0.),epilogue)
    if t < limit: return
    if editing: pause()
    elif epilogue: _finish_return()
    else: _handoff()

func _sample(seconds: float, after: bool, announce := true) -> void:
    var shot := B.camera(seconds,after,battle_camera,cut_offsets)
    playhead = seconds
    var cut:String=S.SHOTS[int(shot.shot)][2]
    var performance:=Journey.actor_time(seconds) if after else seconds
    var state:RefCounted=_reunion if _actual_outro and after and seconds>Journey.GUARD_TRANSFER and seconds<Journey.RUN_CUT else null
    cast.sample(performance,after,_actual_outro,state,seconds)
    # 07C: they have run out past the lens. It stays on the roof going into the
    # rolls; the next shot has them where the road has taken them meanwhile.
    var past:=cut=="07C" and seconds>=B.ROOF_CUT
    if not after:cast.player.visible=not past
    if past:cast.partner.visible=false
    camera.global_transform=shot.transform
    camera.fov=shot.fov
    if cut not in ["10CX","10D"]:camera.global_position.z+=cast.run_camera_delta
    if after:journey.pose(seconds,cast,camera,cut,_reunion if _actual_outro else null)
    art.sample(seconds,after)
    journey.present(seconds if after else 0.,cast,art)
    weather.sample(seconds,after)
    _title_camera_and_rain(seconds,cut,after)
    if cut=="01C":
        var center:Vector3=Takes.Find.lens(Beats.pace_time(seconds))
        camera.global_position=center+Vector3(1.14,.13,-1.63)
        # Keep the returning right elbow and the eyes together in portrait.
        camera.look_at(center+Vector3(.118,-.136,.084),Vector3.UP)
    var staged:=Takes.owns(seconds,after)
    if not staged:HeadCues.apply(cut,seconds,cast)
    if state==null and not staged:
        OpeningActs.play(cast,Beats.home_take_time(seconds),false)
    if seconds<=17.4 and not staged:
        Beats.arrival_pose(cast,Beats.pace_time(seconds))
    if state==null and not staged and seconds>=47.0 and seconds<=94.267:
        # Match the screening's planted marks before applying the palm and gaze.
        if seconds>=70.94 and seconds<71.374:
            var seat_time:=Beats.performance_time(seconds)
            (cast.bones.Waist as Node3D).global_position=HATCH_MARKS.position_track_interpolate(0,seat_time)
            (cast.bones.Waist as Node3D).global_basis=Basis(HATCH_MARKS.rotation_track_interpolate(1,seat_time))
            for mark_index in range(HATCH_JOINTS.size()):
                var seated_joint:Node3D=cast.bones[HATCH_JOINTS[mark_index]]
                seated_joint.quaternion=HATCH_MARKS.rotation_track_interpolate(mark_index+2,seat_time)
        ChoiceTake.play(cast,seconds)
    if cut=="13Home":
        # One slow pull over the whole shot, in played seconds: soft at the cut,
        # then even, still moving when the black closes. The visible field grows
        # by the same ratio on narrow and wide phones.
        var since:=Beats.screen_time(seconds)-Beats.screen_time(95.953)
        var pull:=pow(1.72,_slow_pull(since/(Beats.screen_time(S.OUT)-Beats.screen_time(95.953))))
        camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(camera.fov)*.5)*pull))
    if state==null:Acting.play(cast,Beats.clip_time(seconds),staged or Takes.has_him(seconds))
    if state==null and not after:EscapeRun.pose(cast,seconds)
    # Every pose above is a total joint angle. Fold it over the same two knee
    # and elbow axes as the playable Sera, once, with nothing writing after it.
    cast.split_joints().film_reach=1. if after else 1.-S.edge(seconds,S.END-.9,S.END)
    # The door: her shoulder stays square to the chest while the arm pushes past it
    # (asked for). It begins and ends on cuts.
    cast.split_joints().film_shoulder=0. if seconds>=S.RESCUE_DECIDE and seconds<S.RESCUE_DOOR_END else 1.
    cast.split_joints().present_film()
    cast.seat_high_claws()
    cast.seat_high_cover(0. if after else smoothstep(.6,0.,Beats.screen_time(S.END)-Beats.screen_time(seconds)))
    art.reseat_shin(seconds)
    cast.scrap_eater.follow()
    GroundShake.apply(camera,seconds)
    if not field_active:
        real_light.enter(art,[self,stage])
        real_light.sample(after,cut,stage,seconds)
    _screening_ellipsis(seconds)
    intake.project(seconds,camera,cast,art)
    if shot_index != shot.shot:
        shot_index = shot.shot
        if announce:cut_changed.emit(shot_index,S.SHOTS[shot_index][2])
    if announce:timeline_sampled.emit(playhead)

## 0 to 1 at an even speed, with the first quarter spent getting there.
static func _slow_pull(u:float)->float:
    const RAMP:=.25
    u=clampf(u,0.,1.)
    var x:=minf(u/RAMP,1.)
    return (RAMP*(x*x*x-.5*x*x*x*x)+maxf(0.,u-RAMP))/(1.-RAMP*.5)

const HATCH_MARKS:Animation=preload("res://opening/cinema/clips/D02_HatchMarks.res")
const HATCH_JOINTS:=["Torso","Chest","Neck","Head","Shoulder_L","UpperArm_L","Forearm_L","Hand_L","Shoulder_R","UpperArm_R","Forearm_R","Hand_R","Thigh_L","LowerLeg_L","Foot_L","Thigh_R","LowerLeg_R","Foot_R"]
const ChoiceTake = preload("res://opening/cinema/choice_take.gd")
const OpeningActs = preload("res://opening/cinema/opening_acts.gd")
const Takes = preload("res://opening/cinema/staged_takes.gd")
var _ellipsis:ColorRect

# Only standalone playback skips the interactive encounter. Respect the
# original combat handoff, authoring previews, and the Android back button.
func _screening_ellipsis(t:float)->void:
    if not _view_title_available or editing or t<88.3 or t>89.5:
        if is_instance_valid(_ellipsis):_ellipsis.hide()
        return
    var elapsed:=Beats.pace_time(t)-Beats.pace_time(S.END)
    if absf(elapsed)>.285:
        if is_instance_valid(_ellipsis):_ellipsis.hide()
        return
    if not is_instance_valid(_ellipsis):
        var curtain:=CanvasLayer.new()
        curtain.layer=3
        add_child(curtain)
        _ellipsis=ColorRect.new()
        _ellipsis.mouse_filter=Control.MOUSE_FILTER_IGNORE
        curtain.add_child(_ellipsis)
        _ellipsis.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _ellipsis.show()
    _ellipsis.color=Color(0.,0.,0.,1.-smoothstep(.046,.28,absf(elapsed)))

func current_snapshot() -> Dictionary:
    return {"sera":cast.player.global_transform,"crate":cast.partner.global_transform,
        "salvage":cast.salvage.global_transform,"camera":camera.global_transform,
        "camera_fov":camera.fov,"blade_id":blade_id}

func _handoff() -> void:
    if _sent or editing: return
    pause(true)
    _sample(S.END,false)
    _sent = true
    handoff_requested.emit(current_snapshot())
    # No restoration or delayed transform writes after the signal.

func release_for_battle() -> void:
    if not configured: return
    pause(true)
    field_active = true
    if is_instance_valid(music): music.enter_battle()
    intake.visible=false
    # Skip can move an off-camera model between physics ticks. Flush the last
    # sampled transform so the colour and silhouette passes agree immediately.
    cast.partner.force_update_transform()
    cast.partner.reset_physics_interpolation()
    if not bool(cast.player.get_meta("opening_combat_owner",false)):
        cast.player.visible=false
    # From here the playable rig folds its own joints after every pose.
    cast.split_joints().hold=false
    real_light.leave()
    art.release_for_battle()
    # In the high-model game the fight keeps the film's machine and light.
    if not real_light.wanted(): cast.scrap_eater.release()
    weather.sample(S.END,false)

func bind_opening_weather(encounter: Node) -> void:
    if configured and field_active:
        weather.bind_battle(encounter)
        real_light.fight(art,[cast.player,cast.partner,cast.salvage,stage,art],encounter,weather,stage)
        if is_instance_valid(music) and is_instance_valid(encounter) and encounter.has_signal(&"machine_cue"):
            if not encounter.is_connected(&"machine_cue", music.machine_accent):
                encounter.connect(&"machine_cue", music.machine_accent)
        if is_instance_valid(music) and is_instance_valid(encounter) and encounter.has_signal(&"girder_struck"):
            if not encounter.is_connected(&"girder_struck", music.strike_accent):
                encounter.connect(&"girder_struck", music.strike_accent)

func play_after_battle(snapshot: Dictionary = {}, autoplay := true) -> void:
    if not configured or _return_sent: return
    pause()
    if snapshot.is_empty():
        # Loading a reunion checkpoint has no living combat object. Restore
        # the actual pose at the boundary, including the silent machinery.
        _sample(S.END,false)
        cast.set_shutdown(true)
    _return_from = snapshot.duplicate()
    if not _return_from.has("sera"): _return_from.sera = cast.player.global_transform
    if not _return_from.has("camera"): _return_from.camera = camera.global_transform
    if not _return_from.has("camera_fov"): _return_from.camera_fov = camera.fov
    _reunion=Reunion.new()
    _reunion.configure()
    # The cut introduces both film marks together. The stopped machine's
    # existing defeated parts/pose still own the departure.
    cast.prime_departure(_reunion.machine,Takes.Down.MARK)
    _actual_outro = true
    editing = false
    field_active = false
    epilogue = true
    camera.current = true
    cast.player.visible = true
    cast.rig.set_process(false)
    cast.rig.set_physics_process(false)
    real_light.leave()
    cast.prepare_reunion()
    cast.scrap_eater.resume()
    art.grade.enter(cast,camera,stage,art.pieces)
    _sample(S.END,true)
    cast.remember_reunion_feet()
    if autoplay:
        audio.resume_at(S.END)
        if is_instance_valid(music): music.follow(0.0, true)
        playing = true
        set_process(true)

func _exit_tree() -> void:
    # Some of the borrowed paints belong to the whole game.
    real_light.leave()

func _finish_return() -> void:
    if _return_sent or editing: return
    pause()
    _sample(S.OUT,true)
    _return_sent = true
    epilogue_finished.emit()
