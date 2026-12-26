extends Node
## v105: Decode Ogg directly from the project files so Android GitSync imports
## are not a prerequisite for starting the stage music.

# The provided 130 BPM track has its ending crossfaded into bar 9.
# AudioStreamOggVorbis loops inside one decoder, avoiding a two-player gap.
const SECTOR_PATH: String = "res://BGM/dennou_sector_seamless.ogg"
const SECTOR_LOOP_OFFSET_SECONDS: float = 18.46153846
const INTRO_PATH: String = "res://BGM/sera_training_v08_intro.ogg"
const LOOP_PATH: String = "res://BGM/sera_training_v08_loop.ogg"
const MUSIC_VOLUME_DB: float = -9.0

var intro_player: AudioStreamPlayer
var loop_player: AudioStreamPlayer

func _ready() -> void:
    # Start after the scene is fully attached to the tree/audio system.
    call_deferred("_start_bgm")

func _start_bgm() -> void:
    # Prefer the user-supplied new song.
    var sector_stream := _load_stage_ogg(SECTOR_PATH)
    if sector_stream != null:
        sector_stream.loop = true
        sector_stream.loop_offset = SECTOR_LOOP_OFFSET_SECONDS
        intro_player = AudioStreamPlayer.new()
        intro_player.name = "StageBGMSector"
        intro_player.stream = sector_stream
        intro_player.volume_db = MUSIC_VOLUME_DB
        add_child(intro_player)
        intro_player.play()
        print("SERA BGM: Dennou Sector playing; loop offset " + str(SECTOR_LOOP_OFFSET_SECONDS))
        return
    var intro_stream := _load_stage_ogg(INTRO_PATH)
    var loop_stream := _load_stage_ogg(LOOP_PATH)
    if intro_stream == null or loop_stream == null:
        push_error("SERA BGM: both the raw and imported training tracks are unavailable.")
        return

    intro_stream.loop = false
    loop_stream.loop = true
    loop_stream.loop_offset = 0.0

    intro_player = AudioStreamPlayer.new()
    intro_player.name = "StageBGMIntro"
    intro_player.stream = intro_stream
    intro_player.volume_db = MUSIC_VOLUME_DB
    add_child(intro_player)

    loop_player = AudioStreamPlayer.new()
    loop_player.name = "StageBGMLoop"
    loop_player.stream = loop_stream
    loop_player.volume_db = MUSIC_VOLUME_DB
    add_child(loop_player)

    intro_player.finished.connect(_on_intro_finished)
    intro_player.play()
    print("SERA BGM: intro playing (" + str(intro_stream.get_length()) + " s)")

func _on_intro_finished() -> void:
    if is_instance_valid(loop_player) and loop_player.stream != null:
        loop_player.play()
        print("SERA BGM: loop playing")

## 生のOggがあればそれを、APKのように取り込み済みの音だけがある時はそちらを使う。
func _load_stage_ogg(path: String) -> AudioStreamOggVorbis:
    if FileAccess.file_exists(path):
        var raw := AudioStreamOggVorbis.load_from_file(path)
        if raw != null:
            return raw
    if not ResourceLoader.exists(path, "AudioStreamOggVorbis"):
        return null
    var imported := ResourceLoader.load(path, "AudioStreamOggVorbis") as AudioStreamOggVorbis
    return imported.duplicate() as AudioStreamOggVorbis if imported != null else null
