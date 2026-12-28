## SERA opening Foley R01. No audio is loaded until clip() is called.
extends RefCounted

const ROOT := "res://opening/audio/foley_r01/"
const TAKES := {
    "op_strike_01": "op_strike_01.wav", # 鉄骨 初撃
    "op_strike_02": "op_strike_02.wav", # 鉄骨 返し
    "op_strike_03": "op_strike_03.wav", # 鉄骨 三段目
    "op_stop_01": "op_stop_01.wav", # 回収機の停止と爪の解放
    "street_01": "01_street_01.wav", # 雨の降る路面
    "canopy_01": "01_canopy_01.wav", # 薄板の屋根を打つ雨
    "crawler_01": "02_crawler_01.wav", # 大型履帯の地響き
    "tremor_01": "02_tremor_01.wav", # 重機の接地衝撃
    "tremor_02": "02_tremor_02.wav", # 重機の接地衝撃
    "tremor_03": "02_tremor_03.wav", # 重機の接地衝撃
    "tremor_04": "02_tremor_04.wav", # 重機の接地衝撃
    "roll_01": "02_roll_01.wav", # 重機が伝える連続振動
    "roll_02": "02_roll_02.wav", # 重機が伝える連続振動
    "roll_03": "02_roll_03.wav", # 重機が伝える連続振動
    "limp_01": "03_limp_01.wav", # 負傷した片足の擦れ
    "limp_02": "03_limp_02.wav", # 負傷した片足の擦れ
    "limp_03": "03_limp_03.wav", # 負傷した片足の擦れ
    "limp_04": "03_limp_04.wav", # 負傷した片足の擦れ
    "walk_01": "03_walk_01.wav", # 水を踏む歩行
    "walk_02": "03_walk_02.wav", # 水を踏む歩行
    "walk_03": "03_walk_03.wav", # 水を踏む歩行
    "walk_04": "03_walk_04.wav", # 水を踏む歩行
    "run_01": "03_run_01.wav", # 走行時の接地
    "run_02": "03_run_02.wav", # 走行時の接地
    "run_03": "03_run_03.wav", # 走行時の接地
    "run_04": "03_run_04.wav", # 走行時の接地
    "run_05": "03_run_05.wav", # 走行時の接地
    "toe_01": "03_toe_01.wav", # つま先の蹴り返し
    "toe_02": "03_toe_02.wav", # つま先の蹴り返し
    "toe_03": "03_toe_03.wav", # つま先の蹴り返し
    "carry_01": "03_carry_01.wav", # 雨上がりの荷重歩行
    "carry_02": "03_carry_02.wav", # 雨上がりの荷重歩行
    "carry_03": "03_carry_03.wav", # 雨上がりの荷重歩行
    "carry_04": "03_carry_04.wav", # 雨上がりの荷重歩行
    "weld_01": "04_weld_01.wav", # 溶接の断続放電
    "weld_02": "04_weld_02.wav", # 溶接の断続放電
    "weld_03": "04_weld_03.wav", # 溶接の断続放電
    "weld_04": "04_weld_04.wav", # 溶接の断続放電
    "weld_05": "04_weld_05.wav", # 溶接の断続放電
    "weld_06": "04_weld_06.wav", # 溶接の断続放電
    "plate_01": "05_plate_01.wav", # 薄い鋼板の跳ね
    "plate_02": "05_plate_02.wav", # 薄い鋼板の跳ね
    "plate_03": "05_plate_03.wav", # 薄い鋼板の跳ね
    "skid_01": "05_skid_01.wav", # 鉄板の滑り
    "skid_02": "05_skid_02.wav", # 鉄板の滑り
    "pick_01": "05_pick_01.wav", # 指先で小物を掴む
    "pick_02": "05_pick_02.wav", # 指先で小物を掴む
    "box_01": "05_box_01.wav", # 工具箱の着地
    "scrap_01": "05_scrap_01.wav", # 金属くずをかき分ける
    "scrap_02": "05_scrap_02.wav", # 金属くずをかき分ける
    "wire_01": "05_wire_01.wav", # 配線の引きずり
    "plug_01": "05_plug_01.wav", # 端子の嵌合
    "plug_02": "05_plug_02.wav", # 端子の嵌合
    "snip_01": "05_snip_01.wav", # 金属の切断
    "snip_02": "05_snip_02.wav", # 金属の切断
    "chips_01": "05_chips_01.wav", # 切れ端が散る
    "chips_02": "05_chips_02.wav", # 切れ端が散る
    "fit_01": "05_fit_01.wav", # 装甲板のはめ込み
    "fit_02": "05_fit_02.wav", # 装甲板のはめ込み
    "taps_01": "05_taps_01.wav", # 外装を指で叩く
    "taps_02": "05_taps_02.wav", # 外装を指で叩く
    "taps_03": "05_taps_03.wav", # 外装を指で叩く
    "tool_01": "05_tool_01.wav", # 工具を置く
    "tool_02": "05_tool_02.wav", # 工具を置く
    "knee_01": "05_knee_01.wav", # 膝をつく
    "knee_02": "05_knee_02.wav", # 膝をつく
    "brace_01": "05_brace_01.wav", # 体を支える衝撃
    "track_01": "06_track_01.wav", # クレートの小型履帯
    "servo_01": "06_servo_01.wav", # 関節の短い動き
    "servo_02": "06_servo_02.wav", # 関節の短い動き
    "jaw_01": "06_jaw_01.wav", # 重機が大きく開く
    "ramp_01": "06_ramp_01.wav", # 機械の軋み
    "clamp_01": "06_clamp_01.wav", # クランプが閉じる
    "winch_01": "06_winch_01.wav", # 巻き上げ機
    "spin_01": "06_spin_01.wav", # 駆動輪の空転と停止
    "release_01": "06_release_01.wav", # 保持機構が外れる
    "latch_01": "06_latch_01.wav", # 背負い枠のロック
    "lift_01": "06_lift_01.wav", # 荷重を受ける駆動音
    "stress_01": "07_stress_01.wav", # 支柱がたわむ
    "crush_01": "07_crush_01.wav", # 屋根の座屈と破断
    "crush_02": "07_crush_02.wav", # 屋根の座屈と破断
    "fall_01": "07_fall_01.wav", # 崩れた鋼材が落ちる
    "fall_02": "07_fall_02.wav", # 崩れた鋼材が落ちる
    "scatter_01": "07_scatter_01.wav", # 小さながれきが跳ねる
    "scatter_02": "07_scatter_02.wav", # 小さながれきが跳ねる
    "fly_01": "07_fly_01.wav", # 板が空を切る
    "snap_01": "07_snap_01.wav", # 履帯の破断
    "links_01": "07_links_01.wav", # 分離したリンクが地面を打つ
    "land_01": "07_land_01.wav", # クレートの落下着地
    "cough_01": "08_cough_01.wav", # 不発の短い噴き返し
    "cough_02": "08_cough_02.wav", # 不発の短い噴き返し
    "cough_03": "08_cough_03.wav", # 不発の短い噴き返し
    "cough_04": "08_cough_04.wav", # 不発の短い噴き返し
    "light_01": "08_light_01.wav", # 推進器が点火
    "jet_01": "08_jet_01.wav", # 加速中の噴流
    "rush_01": "08_rush_01.wav", # 救出直前の風切り
    "impact_01": "08_impact_01.wav", # 救出時の金属衝突
    "impact_02": "08_impact_02.wav", # 救出時の金属衝突
    "drop_01": "08_drop_01.wav", # 手放した鉄塊の落下
}
const LOOPS := ["street_01", "canopy_01", "crawler_01", "track_01"]

static func clip(sound: String, take: int = 1) -> AudioStreamWAV:
    var key := "%s_%02d" % [sound, take]
    if not TAKES.has(key):
        return null
    var path := ROOT + str(TAKES[key])
    # A source checkout (including an Android Git sync) may not yet have
    # .godot/imported entries. In an exported project ResourceLoader uses
    # the imported asset, where the original WAV is normally not present.
    var source: AudioStreamWAV
    if FileAccess.file_exists(path):
        var bytes := FileAccess.get_file_as_bytes(path)
        # Some original mono PCM24 takes end with an odd-sized RIFF data
        # chunk. Add its alignment byte in memory; never rewrite the WAV.
        if bytes.size()>=12 and bytes.size()%2==1 and bytes.slice(0,4).get_string_from_ascii()=="RIFF":
            bytes.append(0)
            bytes.encode_u32(4,bytes.size()-8)
        if not bytes.is_empty():
            source = AudioStreamWAV.load_from_buffer(bytes)
    elif ResourceLoader.exists(path):
        source = load(path) as AudioStreamWAV
    if source == null or not LOOPS.has(key):
        return source
    var stream := source.duplicate() as AudioStreamWAV
    stream.loop_begin = 0
    stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
    stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
    return stream
