## Opening only. Absolute time for the film and editor. During combat the
## same world-space rain batch watches the outcome; it never steers the fight.
extends Node

const Beats = preload("res://opening/cinema/story_beats.gd")
const Score = preload("res://opening/cinema/score.gd")
const Order = preload("res://scripts/render_order_policy.gd")
const Rain = preload("res://opening/cinema/rain.gdshader")
const SurfaceAge = preload("res://opening/environment/film_weathering.gd")
const BED := "res://opening/cinema/audio/rain.res"
const BREAK_SECONDS := 4.05
const STOP_SECONDS := .78

var clearance := 0.
var rain := 1.
var clock := 0.
var bed: AudioStreamPlayer
var _drops: MultiMeshInstance3D
var _paint: ShaderMaterial
var _apron: ShaderMaterial
var _surface_age := SurfaceAge.new()
var _art: Node
var _battle: Node
var _shelter: Node3D
var _sky_state := -1.
var _progress := 0.
var _turning := false
var _failed := false
var _sounding := false
var _level := -25.

func setup(art: Node, stage: Node3D, muted: bool) -> void:
    process_priority = 3
    set_process(false)
    _art = art
    _surface_age.setup(art,stage)
    _shelter = art.get("refuge") as Node3D
    if _art._owned_env:
        # Only the film's own soft sky changes. No oversized radiance
        # texture or dynamic reflection capture is needed on the apron.
        _art.env.sky.radiance_size = Sky.RADIANCE_SIZE_32
    var floor_piece := stage.get_node_or_null("Extractors/Apron") as MeshInstance3D
    if floor_piece != null:
        _apron = floor_piece.material_override as ShaderMaterial
    _paint = ShaderMaterial.new()
    _paint.shader = Rain
    _paint.render_priority = Order.FACILITY_VFX_FOREGROUND
    var field := MultiMesh.new()
    field.transform_format = MultiMesh.TRANSFORM_3D
    field.mesh = QuadMesh.new()
    field.instance_count = 1536 + 224
    # Vertex placement is analytical, on the GPU. No particle simulation,
    # CPU transform uploads per frame or extra viewport. The second group
    # uses the same draw and places tiny rings on the worn apron.
    field.custom_aabb = AABB(Vector3(-54.,-.06,-54.),Vector3(108.,11.,108.))
    _drops = MultiMeshInstance3D.new()
    _drops.name = "ColdRain"
    _drops.multimesh = field
    _drops.material_override = _paint
    _drops.set_meta("FX_NO_OUTLINE",true)
    _drops.set_meta("sera_skip_common_id_outline",true)
    _drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(_drops)
    if not muted:
        bed = AudioStreamPlayer.new()
        bed.name = "RainOnSteel"
        bed.stream = load(BED)
        add_child(bed)

func resume() -> void:
    _sounding = true
    _mix_audio()

func silence() -> void:
    _sounding = false
    if is_instance_valid(bed): bed.stop()

func _mix_audio() -> void:
    if not is_instance_valid(bed): return
    if not _sounding or rain < .002:
        if bed.playing: bed.stop()
        return
    bed.volume_db = _level + linear_to_db(rain)
    if not bed.playing and bed.stream:
        bed.play(fposmod(clock,bed.stream.get_length()))

func sample(t: float, after: bool) -> void:
    # At exactly 89.00 the last movie pose and the first coda pose share
    # the timestamp but not the weather. Never infer this from t alone.
    set_process(false)
    _battle = null
    clock = t
    clearance = 1. if after else 0.
    _look(t,true)

func bind_battle(encounter: Node) -> void:
    if not is_instance_valid(encounter) or not encounter.has_method("opening_weather_phase"): return
    _battle = encounter
    _battle.connect(&"battle_failed",_defeat)
    _battle.connect(&"tutorial_checkpoint",_checkpoint)
    _battle.connect(&"battle_cancelled",_cancel)
    _start_storm()
    set_process(true)

func _start_storm() -> void:
    _failed = false
    _turning = false
    _progress = 0.
    clearance = 0.
    clock = Score.END
    _look(Score.END,false)
    resume()

func _defeat(_marker: Dictionary) -> void:
    _failed = true

func _checkpoint(_marker: Dictionary) -> void:
    if _failed: _start_storm()

func _cancel() -> void:
    set_process(false)
    silence()

func _process(delta: float) -> void:
    if not is_instance_valid(_battle):
        _cancel()
        return
    clock += delta
    if _failed or clearance >= 1.:
        if rain > 0.: _paint.set_shader_parameter("weather_time",clock)
        return
    var phase: StringName = _battle.call(&"opening_weather_phase")
    if phase == &"turn" or phase == &"stopping": _turning = true
    if not _turning:
        _paint.set_shader_parameter("weather_time",clock)
        return
    # Once the core falters, do not reset the sky on a held shot, missed
    # strike or HP fluctuation. An early victory uses the existing coast.
    var seconds := STOP_SECONDS if phase == &"stopping" else BREAK_SECONDS
    _progress = minf(1.,_progress + delta/seconds)
    clearance = smoothstep(0.,1.,_progress)
    _look(Score.END,false)

func _look(t: float, film: bool) -> void:
    var c := clearance
    rain = 1.-smoothstep(.055,.80,c)
    _drops.visible = rain > .001
    var roof := is_instance_valid(_shelter) and _shelter.is_visible_in_tree()
    # A recut can retime the set independently of the falling rain.
    var set_time := float(_art.get_meta(&"cinema_clock",t)) if film else t
    if _drops.visible:
        _paint.set_shader_parameter("weather_time",clock)
        _paint.set_shader_parameter("rain",rain)
        _paint.set_shader_parameter("yard_roof",1. if film and set_time>=35. and set_time<51.05 else 0.)
        _paint.set_shader_parameter("refuge",1. if roof else 0.)
        if roof:
            var p := _shelter.global_position
            _paint.set_shader_parameter("dry_box",Vector4(p.x-1.50,p.z,p.x+1.50,p.z+4.15))
            _paint.set_shader_parameter("roof_y",p.y+2.74)
    # Leave a damp sheen on low patches for the coda, not a dry jump-cut.
    if _apron: _apron.set_shader_parameter("yard_wetness",lerpf(1.,.36,c))
    var intimacy := Score.hold(t,25.,35.7,41.34,48.64) if film else 0.
    var alarm := Score.hold(t,43.2,45.63,62.6,65.1) if film else 0.
    var hush := Score.hold(set_time,63.1,63.65,66.42,67.21) if film else 0.
    var inside := Score.hold(set_time,65.,65.55,70.7,71.1) if roof else 0.
    _level = -23. - 3.*intimacy - 11.*hush - 5.*inside
    if film and t < Score.END:
        # Only the rain recording moves back. Droplets and combat weather keep their timing.
        var shown := Beats.screen_time(t)
        _level -= 1.5 * Score.hold(shown, 29.5, 32.0, 52.0, 56.0)
        _level -= 3.8 * Score.hold(shown, 62.0, 64.4, 65.6, 67.7)
        _level -= 2.1 * Score.hold(shown, 133.6, 134.5, 136.65, 137.35)
        _level -= 4.2 * Score.hold(shown, 144.35, 145.03, 147.1, 148.2)
    _mix_audio()
    var grade := float(_art.grade._mix) if film else 0.
    # One orthogonal shadow map only on the film side of the cut. No
    # project-wide toggle or new light, and no change to gameplay weather.
    var sunny := film and c>=.9999
    _surface_age.state(c,grade,sunny)
    var sky_changed := absf(_sky_state-c) > .00001 or (c != _sky_state and c in [0.,1.])
    if _art._owned_key:
        var sun := _art.key as DirectionalLight3D
        if sky_changed: sun.light_color = Color("afc8dd").lerp(Color("ffe1b0"),c)
        if sun.shadow_enabled!=sunny:
            if sunny:
                sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
                sun.directional_shadow_max_distance=18.0
                sun.shadow_opacity=.88
                sun.shadow_bias=.055
                sun.shadow_normal_bias=.85
            sun.shadow_enabled=sunny
        sun.light_energy = lerpf(.87+.19*grade-.54*intimacy-.15*alarm,1.68+.13*grade,c)
        if sunny:sun.light_energy=2.07
    if _art._owned_env:
        var env := _art.env as Environment
        env.fog_light_color = Color("687f91").lerp(Color("495f75"),intimacy).lerp(Color("fff0cc"),c)
        env.fog_density = lerpf(.0195,.0056,c)
        env.ambient_light_color = Color("a3bcd4").lerp(Color("7796b7"),intimacy).lerp(Color("dbe7ef"),c)
        env.ambient_light_energy = lerpf(.50-.106*intimacy,.68-.19*grade,c)
        env.adjustment_enabled = true
        # Compensate for the close-up grade on white enamel in sunlight.
        env.adjustment_brightness = lerpf(.91,1.-.032*grade,c)
        env.adjustment_contrast = lerpf(.99+.034*grade,1.+.018*grade,c)
        env.adjustment_saturation = lerpf(.87,1.045,c)
        if sunny:
            env.ambient_light_color=Color("ccdeee")
            env.ambient_light_energy=.365
            env.adjustment_contrast=1.082
            env.adjustment_brightness=.962
            env.fog_density=.0043
        if sky_changed:
            var sky := env.sky.sky_material as ProceduralSkyMaterial
            # The painted skies of the high-model film are not mixed here.
            if sky:
                sky.sky_top_color = Color("17293e").lerp(Color("4387c2"),c)
                sky.sky_horizon_color = Color("6d8697").lerp(Color("ffe5be"),c)
                sky.ground_horizon_color = Color("566e80").lerp(Color("edca9a"),c)
                sky.ground_bottom_color = Color("343f4c").lerp(Color("65727d"),c)
                sky.sun_angle_max = lerpf(.1,4.6,c)
            env.fog_sky_affect = lerpf(.62,.21,c)
    if sky_changed: _sky_state = c

func _exit_tree() -> void:
    silence()
    if is_instance_valid(_apron):
        _apron.set_shader_parameter("yard_wetness",0.)
