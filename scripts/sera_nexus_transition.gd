extends CanvasLayer
## Both directions keep this overlay on the root while the world is replaced.
const BGM_FADE_OUT_SECONDS := 2.4
var _music: AudioStreamPlayer
var _music_home: Node
var _start_volume: float
var _resume_position: float
var _fade_start_usec: int

func _begin_bgm_fade(player: AudioStreamPlayer) -> void:
    set_process(false)
    if not is_instance_valid(player) or not player.playing or player.stream_paused:
        return
    _music = player
    _start_volume = player.volume_db
    _resume_position = player.get_playback_position()
    _fade_start_usec = Time.get_ticks_usec()
    set_process(true)

func _process(_delta: float) -> void:
    if not is_instance_valid(_music) or not _music.playing:
        set_process(false)
        return
    # The mixer keeps playing through long startup frames. Use elapsed time
    # so a stalled frame cannot extend the tail by its full duration.
    var elapsed := (Time.get_ticks_usec() - _fade_start_usec) / 1000000.0
    var t := minf(elapsed / BGM_FADE_OUT_SECONDS, 1.0)
    # Sine ease in audible amplitude, matching the outgoing track's envelope.
    var gain := db_to_linear(_start_volume) * (0.5 + 0.5 * cos(PI * t))
    _music.volume_db = linear_to_db(maxf(gain, 0.0001))
    if t >= 1.0:
        set_process(false)
        # Only a successful handoff owns the track. Stop decoding it even
        # when the destination still has substantial work left.
        if _music.get_parent() == self:
            _music.stop()

func _move_music(parent: Node) -> void:
    # Keep the same player and stream. Resume at the old cursor only if
    # leaving the viewport actually stopped playback.
    if _music.playing:
        _resume_position = _music.get_playback_position()
    var bus := _music.bus
    _music.reparent(parent, false)
    _music.bus = bus
    if not _music.playing:
        _music.play(_resume_position)
    _music.stream_paused = false

func _carry_bgm() -> void:
    if is_processing() and is_instance_valid(_music) and _music.playing:
        _music_home = _music.get_parent()
        _move_music(self)

func _finish_bgm() -> void:
    # The destination is ready. Only an unfinished tail can hold its BGM.
    while is_processing() and is_instance_valid(_music) and _music.playing:
        await get_tree().process_frame
    _stop_bgm()

func _stop_bgm() -> void:
    set_process(false)
    if is_instance_valid(_music) and _music.playing:
        _music.stop()

func _restore_bgm(reveal: Tween = null, fade_seconds: float = 0.0) -> void:
    set_process(false)
    if not is_instance_valid(_music):
        return
    if is_instance_valid(_music_home) and _music.get_parent() == self:
        _move_music(_music_home)
    elif not _music.playing:
        # Failure before the handoff. Only a track playing on entry was saved.
        _music.play(_resume_position)
    if reveal != null:
        reveal.tween_property(_music, "volume_db", _start_volume, fade_seconds)
    else:
        _music.volume_db = _start_volume
