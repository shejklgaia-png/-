## PHASE LOCK: one piece from the first frame to the fight, the fight, the reunion.
## Owned by the film's director, which outlives the handoff in both directions.
extends AudioStreamPlayer
const OP_PATH := "res://opening/audio/phase_lock_r05/opening.ogg"
const REUNION_PATH := "res://opening/audio/phase_lock_r05/reunion.ogg"
const FIGHT_PATH := "res://opening/audio/phase_lock_r03/phase_battle.ogg"
## Film seconds where the first bar of PHASE LOCK proper falls, in the container.
const LOCK := 121.906
const INTRO := 6.0
const LEVEL_DB := -6.0 # beside the other battle themes of the game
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

func _cancel_fade() -> void:
    if _fade != null and _fade.is_valid():
        _fade.kill()
    _fade = null
    volume_db = LEVEL_DB

func _start(track: AudioStreamOggVorbis, at: float) -> void:
    _cancel_fade()
    fighting = false
    stream = track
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
    stream = fight
    play()

func end_battle(seconds := .42) -> void:
    if not fighting:
        return
    fighting = false
    _cancel_fade()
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
