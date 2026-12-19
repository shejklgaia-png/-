## Runtime performance + deterministic editorial transport.
## setup() after entering the tree. Explicit play() arms end-of-film events.
## Read-only seeks never transfer control. The owner keeps the stage and cast alive.
extends Node3D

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
const WALK_TO_REACH_GAZE:Animation=preload("res://opening/cinema/clips/D02_WalkToReachGaze.tres")
const DOOR_RELEASE_HEAD:Animation=preload("res://opening/cinema/clips/D02_DoorReleaseHead.tres")
const B = preload("res://opening/cinema/blocking.gd")
const Journey=preload("res://opening/cinema/homeward.gd")
var journey:=Journey.new()
const Reunion = preload("res://opening/cinema/reunion.gd")
const Cast = preload("res://opening/cinema/cast.gd")
const DisplayProfile = preload("res://scripts/sera_display_profile.gd")
const Art = preload("res://opening/cinema/art.gd")
const Sound = preload("res://opening/cinema/sound.gd")
const Weather = preload("res://opening/cinema/weather.gd")

const DURATION := S.END
const AFTER_DURATION := S.OUT-S.END
const YARD := "res://opening/environment/salvage_yard.tscn"
var actors := {}
var cast := Cast.new()
var art: Node3D
var audio: Node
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

func _ready() -> void:
    # The main combat scene switches SceneTree interpolation on. Film transforms
    # are sampled on the render clock, including the shared CRATE and its mask.
    # Leave independent combat bodies free to opt back into physics themselves.
    physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
    set_process(false)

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
    weather = Weather.new()
    weather.name = "OpeningWeather"
    add_child(weather)
    weather.setup(art,stage,_muted)
    add_child(intake)
    configured = true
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
    if not configured or not playing: return
    var limit := _preview_last if editing else (S.OUT if epilogue else S.END)
    var old := playhead
    var elapsed := Beats.pace_time(playhead)+clampf(delta,0.,.12)*speed
    var t := minf(limit,Beats.pace_source(elapsed))
    if editing and t > S.END: epilogue = true
    _sample(t,epilogue)
    audio.advance(old,t)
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
    camera.global_transform=shot.transform
    camera.fov=shot.fov
    if after:journey.pose(seconds,cast,camera,cut,_reunion if _actual_outro else null)
    art.sample(seconds,after)
    journey.present(seconds if after else 0.,cast,art)
    weather.sample(seconds,after)
    if cut=="01C":
        var visor:Node3D=cast.bones.Head
        var center:=visor.global_position+Vector3(0.,-.014,-.046)
        camera.global_position=center+Vector3(1.14,.13,-1.63)
        # Keep the returning right elbow and the eyes together in portrait.
        camera.look_at(center+Vector3(.118,-.136,.084),Vector3.UP)
    if cut=="10C" and seconds>=71.478333346 and seconds<=71.578333354:
        (cast.bones.Head as Node3D).global_basis=Basis(DOOR_RELEASE_HEAD.rotation_track_interpolate(0,seconds))
    # 02C: preserve the authored walk and turn, settle the last look.
    if cut=="02C" and seconds>=16.199902 and seconds<=16.453334:
        (cast.bones.Head as Node3D).global_basis=Basis(WALK_TO_REACH_GAZE.rotation_track_interpolate(0,seconds))
    intake.project(seconds,camera,cast,art)
    if shot_index != shot.shot:
        shot_index = shot.shot
        if announce:cut_changed.emit(shot_index,S.SHOTS[shot_index][2])
    if announce:timeline_sampled.emit(playhead)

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
    intake.visible=false
    # Skip can move an off-camera model between physics ticks. Flush the last
    # sampled transform so the colour and silhouette passes agree immediately.
    cast.partner.force_update_transform()
    cast.partner.reset_physics_interpolation()
    if not bool(cast.player.get_meta("opening_combat_owner",false)):
        cast.player.visible=false
    art.release_for_battle()
    weather.sample(S.END,false)

func bind_opening_weather(encounter: Node) -> void:
    if configured and field_active: weather.bind_battle(encounter)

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
    cast.prime_departure(_reunion.machine,_reunion.actor.origin)
    _actual_outro = true
    editing = false
    field_active = false
    epilogue = true
    camera.current = true
    cast.player.visible = true
    cast.rig.set_process(false)
    cast.rig.set_physics_process(false)
    cast.prepare_reunion()
    art.grade.enter(cast,camera,stage,art.pieces)
    _sample(S.END,true)
    cast.remember_reunion_feet()
    if autoplay:
        audio.resume_at(S.END)
        playing = true
        set_process(true)

func _finish_return() -> void:
    if _return_sent or editing: return
    pause()
    _sample(S.OUT,true)
    _return_sent = true
    epilogue_finished.emit()
