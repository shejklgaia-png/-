extends AudioStreamPlayer
## BREACH ENGINE — 部位破壊が確定するたびに、次の小節の頭で展開する。
## 再生位置の管理は音声側に任せる。ゲームのヒットストップや技の速さには従わない。
const Mix = preload("res://scripts/sera_audio_mix.gd")
const FOLDER := "res://renso_gate/music/"
const BACKUP := "res://assets/neural_flow_loop.ogg"
const NAMES := ["armor", "foreleg", "spade", "crossfire", "overdrive", "breach"]
const BPM := 174.0
const BAR_BEATS := 4
const BARS := 24
enum Cue { ARMOR, FORELEG, SPADE, CROSSFIRE, OVERDRIVE, BREACH }

var _score: AudioStreamInteractive
var _ending: AudioStreamOggVorbis
var _broken := 0
var _done := false


func prepare() -> void:
	name = "RensoMusic"
	bus = Mix.MUSIC
	volume_db = -8.0
	_ending = _read(FOLDER + "fall.ogg", false)
	_score = _make_score()
	if _score != null:
		stream = _score
	else:
		# 部分更新で欠けたクリップを再生しない。
		stream = _read(BACKUP, true)


func _read(path: String, repeat: bool) -> AudioStreamOggVorbis:
	var track: AudioStreamOggVorbis
	if FileAccess.file_exists(path):
		track = AudioStreamOggVorbis.load_from_file(path)
	if track == null and ResourceLoader.exists(path, "AudioStreamOggVorbis"):
		var source := ResourceLoader.load(path, "AudioStreamOggVorbis") as AudioStreamOggVorbis
		if source != null:
			track = source.duplicate() as AudioStreamOggVorbis
	if track != null:
		track.loop = repeat
		track.loop_offset = 0.0
	return track


func _make_score() -> AudioStreamInteractive:
	var score := AudioStreamInteractive.new()
	score.clip_count = NAMES.size()
	for i in NAMES.size():
		var section := _read(FOLDER + NAMES[i] + ".ogg", true)
		if section == null:
			return null
		section.bpm = BPM
		section.bar_beats = BAR_BEATS
		section.beat_count = BAR_BEATS * BARS
		score.set_clip_name(i, StringName(NAMES[i]))
		score.set_clip_stream(i, section)
	score.initial_clip = Cue.ARMOR
	# 1/16拍（約22ms）のみ重ねる。待ち時間は最長1小節（約1.38秒）。
	score.add_transition(AudioStreamInteractive.CLIP_ANY, AudioStreamInteractive.CLIP_ANY,
		AudioStreamInteractive.TRANSITION_FROM_TIME_NEXT_BAR, AudioStreamInteractive.TRANSITION_TO_TIME_START,
		AudioStreamInteractive.FADE_CROSS, 0.0625)
	return score


func parts_changed(count: int, front_first: bool) -> void:
	if _done or _score == null or count <= _broken or not playing:
		return
	var playback := get_stream_playback() as AudioStreamPlaybackInteractive
	if playback == null:
		return
	var cue := Cue.FORELEG if front_first else Cue.SPADE
	match count:
		2: cue = Cue.CROSSFIRE
		3: cue = Cue.OVERDRIVE
		4: cue = Cue.BREACH
	_broken = count
	# 同じ小節内で追加破壊された場合、予約を最後の段階に差し替える。
	playback.switch_to_clip(cue)


func finish(defeated: bool) -> void:
	if _done:
		return
	_done = true
	# 破壊と撃破が重なっても、予約を含めて現在のループはここで終了する。
	stop()
	if defeated and _ending != null:
		stream = _ending
		play()
