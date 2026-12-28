## R354 Foley for the R352 picture edit. One-shots join the existing pool on the story clock.
## Intervals follow the final screen clock and never borrow a one-shot voice.
extends RefCounted

const Beats = preload("res://opening/cinema/story_beats.gd")
const Foley = preload("res://opening/audio/foley.gd")
const Score = preload("res://opening/cinema/score.gd")

# Projected time, sample, rate, dB, take. No battle or title wait in this clock.
const CONTACTS := [
    # 01–03. The plate slips from under the hand.
    [5.860, "toe", 0.86, -23.0, 1], # つま先が立つ
    [6.420, "knee", 0.94, -17.5, 1], # 右膝の着地
    [6.520, "taps", 0.80, -25.0, 3], # 手のひらが屑板に着く
    [8.395, "plate", 1.21, -23.0, 3], # 一度目の跳ね
    [8.665, "plate", 1.11, -21.0, 1], # 二度目の跳ね
    [8.790, "skid", 1.52, -21.0, 1], # ふたを滑る
    [9.100, "brace", 1.21, -24.0, 1], # 掌がふたに当たる
    [9.331, "plate", 1.04, -13.5, 2], # 角が地面に当たる
    [9.470, "plate", 0.98, -19.5, 3], # 反対側が跳ねる
    [9.495, "skid", 1.60, -25.0, 2], # 路面で滑り止まる
    [15.300, "knee", 0.88, -15.0, 2], # 鉄板の陰で膝をつく
    [21.380, "servo", 0.81, -26.0, 2], # 片膝から腰を起こす
    [25.450, "servo", 1.09, -23.0, 1], # 爪を伸ばす
    [26.655, "servo", 0.88, -25.0, 2], # 爪を引く
    # 03DR–04BR. The plug seats, the lead slips in, then the two offcuts drop.
    [31.498, "release", 1.11, -16.0, 1], # 工具箱の掛け金が外れる
    [31.801, "box", 0.97, -11.5, 1], # 工具箱の着地
    [34.026, "scrap", 1.08, -21.0, 1], # 箱の中を探る
    [35.116, "scrap", 1.19, -22.0, 2], # 屑をかき分ける
    [35.671, "pick", 0.97, -16.0, 1], # 溶接機をつかむ
    [35.860, "skid", 1.16, -22.0, 1], # 引き出す
    [37.896, "wire", 1.09, -23.0, 1], # 給電線を引く
    [38.491, "plug", 0.98, -13.0, 1], # プラグを合わせる
    [38.811, "pick", 1.05, -18.0, 2], # ひねって止める
    [40.371, "tool", 0.94, -14.5, 1], # 溶接機を台に置く
    [42.276, "pick", 1.16, -20.0, 2], # 上の端子をつかむ
    [42.616, "pick", 1.09, -19.0, 1], # 下の端子をつかむ
    [43.916, "plug", 1.07, -12.5, 2], # 端子を接続する
    [44.818, "wire", 0.78, -20.5, 1], # 配線を引き込む
    [45.876, "taps", 0.86, -18.0, 2], # 端子を押し込む
    [47.515, "pick", 0.96, -16.0, 1], # 板をつかむ
    [47.645, "skid", 1.27, -23.5, 2], # 板を箱から抜く
    [49.167, "snip", 1.02, -11.5, 1], # 一辺目の剪断
    [49.310, "chips", 1.19, -19.0, 1], # 一つ目の切れ端
    [50.259, "snip", 0.95, -11.5, 2], # 二辺目の剪断
    [50.401, "chips", 1.07, -19.5, 2], # 二つ目の切れ端
    [53.049, "taps", 0.90, -20.0, 3], # 脛に縁を合わせる
    [53.529, "fit", 1.04, -12.0, 1], # 補修板がはまる
    [54.630, "pick", 1.04, -17.0, 2], # 口金をつかむ
    [58.390, "tool", 1.01, -15.0, 2], # 工具を戻す
    # 04BX–05A. Leave room for the two taps.
    [60.219, "pick", 1.18, -20.0, 1], # 端材を拾う
    [61.635, "chips", 1.07, -18.0, 1], # 端材を箱に落とす
    [64.839, "taps", 1.21, -15.0, 1], # 右耳に触れる
    [65.239, "taps", 1.16, -16.5, 2], # もう一度軽く触れる
    [68.493, "pick", 0.98, -16.0, 2], # 残りの板を取る
    [70.019, "fit", 0.92, -12.0, 2], # 背板をはめる
    [70.999, "pick", 0.82, -16.0, 1], # 台座の溶接機をつかむ
    [75.599, "taps", 0.92, -17.0, 3], # 冷えた口金を当てる
    [76.289, "fit", 1.12, -13.0, 1], # 留め具が奥まで入る
    [80.189, "tool", 0.91, -14.0, 2], # 溶接機を戻す
    [83.148, "clamp", 1.28, -18.0, 1], # 取っ手をつかむ
    [83.593, "servo", 0.73, -22.0, 2], # 箱を持ち上げる
    [84.468, "latch", 1.10, -12.5, 1], # 背のフックに掛ける
    # Shelter, chase and snag. The roof has its own original impact sequence.
    [91.565, "servo", 0.85, -27.0, 1], # 修理した足首を曲げる
    [118.893, "box", 0.83, -15.0, 1], # 外れた工具箱の着地
    [119.071, "tool", 0.89, -18.0, 1], # 工具が跳ねる
    [119.315, "links", 1.03, -14.0, 1], # 千切れたリンクが落ちる
    [119.660, "spin", 0.81, -16.0, 1], # 残る駆動輪の空転
    # 10–12. Let the thrust die before the suspended shot.
    [126.795, "winch", 1.05, -18.0, 1], # 既に吊られた荷の巻き上げ
    [127.810, "servo", 1.03, -19.5, 1], # 宙で伸ばした爪
    [130.331, "brace", 1.11, -20.0, 1], # 引き戸の縁に掌を当てる
    [133.432, "pick", 0.77, -13.0, 2], # 鉄骨を握る
    [133.488, "skid", 0.92, -17.5, 2], # 拾い上げる鉄が擦れる
    [137.095, "jet", 0.86, -18.5, 1], # 点火後の噴流
    [138.517, "jet", 0.93, -16.0, 1], # 蹴り出し直前の加速
    [141.842, "release", 0.87, -13.0, 1], # 爪が開き荷が離れる
    [142.570, "brace", 0.85, -18.0, 1], # クレートの二度目の接地
    [144.620, "knee", 0.95, -19.0, 1], # 鉄骨着地直前の片膝
    [145.140, "weld", 1.81, -17.5, 2], # 短絡の火花
    [145.416, "weld", 1.97, -22.0, 4], # 弱まる火花
    [146.885, "servo", 0.79, -26.5, 2], # 最後に腕が下がる
    [148.620, "pick", 0.70, -14.5, 1], # 鉄骨を握り直す
    # 13. The silent machine is rolled onto the deck by hand.
    [167.088, "taps", 0.79, -24.5, 1], # 額に手を置く
    [171.262, "pick", 0.79, -17.5, 2], # 底板をつかむ
    [171.783, "stress", 1.31, -25.0, 1], # 底板がたわむ
    [172.352, "scrap", 0.89, -19.0, 1], # 底板を引き抜く
    [176.062, "plate", 0.73, -13.0, 2], # 底板が地面に当たる
    [176.162, "skid", 1.27, -24.5, 2], # 履帯に寄せて止まる
    [178.422, "pick", 0.82, -16.5, 1], # 背板を握る
    [178.728, "ramp", 1.12, -26.0, 1], # 背板の軋み
    [179.202, "scrap", 0.82, -20.5, 2], # 背板が抜ける
    [180.482, "plate", 1.13, -22.5, 1], # 上の破片が傾く
    [180.592, "skid", 0.68, -20.0, 1], # 背板を引く
    [181.437, "skid", 0.84, -18.5, 2], # 引きずって止める
    [181.492, "chips", 0.76, -21.0, 2], # 落ちた端材
    [182.473, "stress", 1.03, -25.5, 1], # 板を立てる
    [183.972, "fit", 0.83, -12.5, 2], # 二枚がつながる
    [185.312, "taps", 0.84, -22.0, 3], # 肩に手を置く
    [186.247, "plate", 0.77, -20.0, 2], # 履帯が底板へ降りる
    [186.512, "brace", 0.88, -14.0, 1], # 背板に当たる
    [187.772, "wire", 0.92, -21.5, 1], # 一度目の引き締め
    [189.012, "wire", 1.11, -21.0, 1], # 二度目の引き締め
    [190.914, "ramp", 1.17, -27.5, 1], # 締めた枠を一度引く
    [192.770, "latch", 0.95, -12.0, 1], # 背負い枠を接続する
    [193.783, "lift", 1.18, -22.5, 1], # 荷重を受けて持ち上げる
]

# In, out, sample, rate, dB, fade in, fade out. Independent layers may overlap.
const INTERVALS := [
    [25.103, 25.780, "track", 0.82, -22.0, 0.09, 0.15], # 廃材に近づいて止まる
    [27.025, 28.070, "track", 0.77, -23.0, 0.13, 0.26], # 一歩引く
    [65.580, 67.340, "track", 0.80, -23.0, 0.25, 0.36], # 向き直る
    [73.935, 75.269, "track", 0.90, -23.0, 0.22, 0.15], # 履帯を見せる向きに旋回
    [82.288, 83.048, "track", 0.75, -24.0, 0.16, 0.15], # 工具箱へ後退
    [87.000, 90.608, "track", 0.93, -20.5, 0.38, 1.95], # 二人で歩き去る
    [90.608, 112.970, "canopy", 1.00, -23.0, 0.42, 1.16], # 薄い屋根を打つ雨
    [96.785, 103.870, "crawler", 0.88, -26.0, 2.76, 1.07], # 重機が屋根の向こうから接近
    [99.505, 100.490, "track", 0.89, -21.0, 0.16, 0.18], # 履帯で旋回
    [108.250, 111.960, "track", 0.87, -20.0, 0.19, 0.22], # 屋根の下で後退
    [111.575, 121.805, "crawler", 1.01, -23.5, 1.45, 1.30], # 重機が追いすがる
    [112.065, 118.572, "track", 1.23, -16.5, 0.55, 0.07], # 走り出しから右履帯の破断まで
    [158.082, 162.880, "crawler", 0.80, -29.0, 0.73, 2.75], # 重機の後退
    [185.557, 186.512, "track", 0.63, -23.5, 0.30, 0.11], # 台に押し上げられる履帯
]

var _voices := {}
var _windows := {}
var _texture: AudioStreamPlayer
var _yard: AudioStreamOggVorbis
var _haul: AudioStreamOggVorbis
var _boundary := 0.0
var _settle_until := 0

# Only the close machinery and its reflections are printed into these stems.
# They stop at the handoff, independent of the score's victory fade.
func _stem(file: String) -> AudioStreamOggVorbis:
    var path := Foley.ROOT + file
    if FileAccess.file_exists(path):
        var source := AudioStreamOggVorbis.load_from_file(path)
        if source != null:
            return source
    if ResourceLoader.exists(path):
        return ResourceLoader.load(path) as AudioStreamOggVorbis
    return null

func _sync_stem(now: float) -> void:
    var after := now >= _boundary
    var at := now - _boundary if after else now
    var clip := _haul if after else _yard
    if clip == null or at < 0.0 or at >= clip.get_length() - 0.025:
        if _texture.playing:
            _texture.stop()
        return
    if _texture.stream != clip:
        _texture.stream = clip
    elif _texture.playing:
        var position := _texture.get_playback_position() + AudioServer.get_time_since_last_mix()
        if Time.get_ticks_msec() < _settle_until or absf(position - at) < 0.12:
            return
    _texture.play(at)
    _settle_until = Time.get_ticks_msec() + 250

func setup(host: Node, cues: Array) -> void:
    _boundary = Beats.screen_time(Score.END)
    _yard = _stem("op_yard.ogg")
    _haul = _stem("op_haul.ogg")
    _texture = AudioStreamPlayer.new()
    _texture.name = "OpeningMechanisms"
    host.add_child(_texture)
    for row: Array in CONTACTS:
        cues.append([Beats.screen_source(float(row[0])), row[1], row[2], row[3], row[4]])
    for row: Array in INTERVALS:
        var id := str(row[2])
        if not _voices.has(id):
            var player := AudioStreamPlayer.new()
            player.name = "Opening_" + id
            host.add_child(player)
            _voices[id] = player
            _windows[id] = []
        _windows[id].append(row)

func follow(t: float) -> void:
    var now := Beats.screen_time(t)
    _sync_stem(now)
    for id: String in _voices:
        _play_window(_voices[id], id, _windows[id], now)

func _play_window(player: AudioStreamPlayer, id: String, windows: Array, now: float) -> void:
    for row: Array in windows:
        var begin := float(row[0])
        var finish := float(row[1])
        if now < begin or now >= finish:
            continue
        if player.stream == null:
            # Only touch each PCM bed when first needed. A missing file stays silent.
            if player.has_meta("opening_missing_clip"):
                return
            player.stream = Foley.clip(id)
            if player.stream == null or player.stream.get_length() <= 0.0:
                player.stream = null
                player.set_meta("opening_missing_clip", true)
                return
        var fade := smoothstep(0.0, float(row[5]), now - begin)
        fade *= smoothstep(0.0, float(row[6]), finish - now)
        player.volume_db = float(row[4]) - (3.0 if id == "crawler" else 2.0) + linear_to_db(maxf(fade, 0.0001))
        if not player.playing:
            player.pitch_scale = float(row[3])
            player.play(fposmod((now - begin) * player.pitch_scale, player.stream.get_length()))
        return
    if player.playing:
        player.stop()

func stop_all() -> void:
    if is_instance_valid(_texture):
        _texture.stop()
    for player: AudioStreamPlayer in _voices.values():
        player.stop()
