## PHASE LOCK: one piece from the first frame to the fight, the fight, the reunion.
## Owned by the film's director, which outlives the handoff in both directions.
extends AudioStreamPlayer
const OP_PATH := "res://opening/audio/phase_lock_r06/opening.ogg"
const REUNION_PATH := "res://opening/audio/phase_lock_r06/reunion.ogg"
const FIGHT_PATH := "res://opening/audio/phase_lock_r03/phase_battle.ogg"
## Film seconds where the first bar of PHASE LOCK proper falls, in the container.
const LOCK := 121.906
const INTRO := 6.0
const LEVEL_DB := -7.5
# Trim relative to the original -6 dB playback level. Use projected seconds:
# the rescue impact and short circuit have space, even after a cut or seek.
const CURVE := [
    Vector2(0.0, 0.8), Vector2(25.0, 0.8), Vector2(40.0, 0.4),
    Vector2(60.0, 0.4), Vector2(64.0, 0.0), Vector2(70.0, 0.5),
    Vector2(108.0, 0.4), Vector2(115.0, -0.8), Vector2(121.9, -0.5),
    Vector2(129.0, -0.3), Vector2(133.85, -0.6), Vector2(134.57, -2.2),
    Vector2(136.6, -3.2), Vector2(136.91, -1.9),
    Vector2(139.93, -1.0), Vector2(141.1, -1.4), Vector2(141.67, -5.4),
    Vector2(141.92, -5.0), Vector2(142.55, -0.9), Vector2(144.65, -2.2),
    Vector2(145.2, -4.0), Vector2(147.5, -3.5), Vector2(149.6, 0.0),
    Vector2(157.302, -0.3)
]
## A stalled frame holds the film back but not the music. Closer than this is
## not heard; a jump would be.
const SLIP := .15
## The scored scenes before it and after the fight breathe; a correction would
## be heard long before the drift.
const SLIP_LOOSE := .4
var op: AudioStreamOggVorbis
var fight: AudioStreamOggVorbis
var reunion: AudioStreamOggVorbis
var fighting := false
var _shutting_down := false
var _fade: Tween
var _settle := 0

func _ready() -> void:
    volume_db = LEVEL_DB
    op = _load_ogg(OP_PATH)
    fight = _load_ogg(FIGHT_PATH)
    reunion = _load_ogg(REUNION_PATH)
    for once in [op, reunion]:
        if once != null:
            once.loop = false
    if fight != null:
        fight.loop = true
        fight.loop_offset = INTRO

## The raw file where there is one, the imported sound in the APK. Without
## either the film simply plays on without music.
func _load_ogg(path: String) -> AudioStreamOggVorbis:
    if FileAccess.file_exists(path):
        var raw := AudioStreamOggVorbis.load_from_file(path)
        if raw != null:
            return raw
    if not ResourceLoader.exists(path, "AudioStreamOggVorbis"):
        push_warning("Opening music is missing: " + path)
        return null
    var imported := ResourceLoader.load(path, "AudioStreamOggVorbis") as AudioStreamOggVorbis
    return imported.duplicate() as AudioStreamOggVorbis if imported != null else null

func _film_level(at: float, after: bool) -> float:
    if after:
        return -4.8
    var left: Vector2 = CURVE[0]
    for i in range(1, CURVE.size()):
        var right: Vector2 = CURVE[i]
        if at <= right.x:
            return -6.0 + lerpf(left.y, right.y, inverse_lerp(left.x, right.x, at))
        left = right
    return -6.0 + left.y

func _cancel_fade() -> void:
    if _fade != null and _fade.is_valid():
        _fade.kill()
    _fade = null

func _start(track: AudioStreamOggVorbis, at: float) -> void:
    _cancel_fade()
    fighting = false
    stream = track
    volume_db = _film_level(at, track == reunion)
    play(at)
    _settle = Time.get_ticks_msec() + 300

## Keep the score on the film. `at` is film seconds since the start of the opening,
## or since the end of the fight.
func follow(at: float, after := false) -> void:
    var track := reunion if after else op
    if track == null or fighting or at < 0. or at > track.get_length() - .05:
        return
    if _fade != null and _fade.is_running():
        return # let the fight ring out first
    volume_db = _film_level(at, after)
    var slip := SLIP if not after and at >= LOCK else SLIP_LOOSE
    if not playing or stream != track:
        _start(track, at)
    elif Time.get_ticks_msec() >= _settle and absf(get_playback_position() + AudioServer.get_time_since_last_mix() - at) > slip:
        _start(track, at)

## On gameplay activation, also after an opening skip and on a retry.
func enter_battle() -> void:
    if fight == null or (fighting and playing):
        return
    _cancel_fade()
    fighting = true
    _shutting_down = false
    volume_db = LEVEL_DB - 2.8
    stream = fight
    play()
    _fade = create_tween()
    _fade.tween_property(self, "volume_db", LEVEL_DB, 0.82)

func _duck(depth: float, hold: float, release_time: float) -> void:
    _cancel_fade()
    _fade = create_tween()
    _fade.tween_property(self, "volume_db", minf(volume_db, LEVEL_DB - depth), 0.025)
    _fade.tween_interval(hold)
    _fade.tween_property(self, "volume_db", LEVEL_DB, release_time)

func strike_accent(stage_index: int) -> void:
    if fighting and playing and not _shutting_down:
        _duck(1.1 if stage_index == 2 else 1.85, 0.09, 0.18)

# The encounter signals the actual closing stroke and motor shutdown.
# Player time is unbounded. Never schedule these from a recorded playthrough.
func machine_accent(id: String, _point: Vector3) -> void:
    if not fighting or not playing or _shutting_down:
        return
    if id == "shutdown":
        # The machine settles for 0.82 s before the film takes over. Let
        # the tail expire inside that motion so the reunion starts at zero.
        _shutting_down = true
        _cancel_fade()
        _fade = create_tween()
        _fade.tween_property(self, "volume_db", -12.0, 0.075)
        _fade.tween_property(self, "volume_db", -15.7, 0.31)
        _fade.tween_property(self, "volume_db", -60.0, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    elif id in ["close", "impact", "jam"]:
        _duck(1.9, 0.11, 0.22)

func end_battle(seconds := .42) -> void:
    if not fighting:
        return
    fighting = false
    _cancel_fade()
    if _shutting_down:
        _shutting_down = false
        stop()
        return
    if not playing:
        return
    _fade = create_tween()
    _fade.tween_property(self, "volume_db", -55., seconds).set_trans(Tween.TRANS_QUAD)
    _fade.tween_callback(stop)

## The film stops: cut the opening, let the fight ring out.
func halt() -> void:
    if fighting:
        end_battle()
    elif _fade == null or not _fade.is_valid():
        stop()
