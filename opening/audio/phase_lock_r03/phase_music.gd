## PHASE LOCK: the opening from the container on, then the fight.
## Owned by the film's director, which outlives the handoff in both directions.
extends AudioStreamPlayer
const OP_PATH := "res://opening/audio/phase_lock_r04/phase_op.ogg"
const FIGHT_PATH := "res://opening/audio/phase_lock_r03/phase_battle.ogg"
## Where the rescue contact sits in OP R04. The film is lined up on this.
const HIT := 19.840
const INTRO := 6.0
const LEVEL_DB := -6.0 # beside the other battle themes of the game
## A stalled frame holds the film back but not the music. Closer than this is
## not heard; a jump would be.
const SLIP := .15
var op: AudioStreamOggVorbis
var fight: AudioStreamOggVorbis
var fighting := false
var _fade: Tween
var _settle := 0

func _ready() -> void:
    volume_db = LEVEL_DB
    op = _load_ogg(OP_PATH)
    fight = _load_ogg(FIGHT_PATH)
    if op != null:
        op.loop = false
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

func _start_opening(at: float) -> void:
    _cancel_fade()
    fighting = false
    stream = op
    play(at)
    _settle = Time.get_ticks_msec() + 300

## Keep the opening on the film. `at` is seconds into the track.
func follow(at: float) -> void:
    if op == null or fighting or at < 0. or at > op.get_length() - .05:
        return
    if not playing or stream != op:
        _start_opening(at)
    elif Time.get_ticks_msec() >= _settle and absf(get_playback_position() + AudioServer.get_time_since_last_mix() - at) > SLIP:
        _start_opening(at)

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
