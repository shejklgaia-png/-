# SERA オープニング音源

Foley R01 と PHASE LOCK は、どちらもオープニングで再生します。

## PHASE LOCK

- [オープニング R06](phase_lock_r06/opening.ogg) は映像の最初から戦闘開始までの157.302秒。曲の秒数は、そのまま映像の上映秒数です。121.906秒から後は、前の版の OP R04（救出の接触は141.746秒）と同じです。
- [再会 R06](phase_lock_r06/reunion.ogg) は戦闘の後から暗転までの43.28秒。
- [戦闘](phase_lock_r03/phase_battle.ogg) は160 BPM。導入6秒の後、60秒を繰り返します。
- [OP R03](phase_lock_r03/phase_op.ogg) は編集前の原曲（34.067秒）。ゲームでは使いません。

[phase_music.gd](phase_lock_r03/phase_music.gd) を映画の director.gd が1つ持ちます。オープニングと再会は映像の時計に合わせ、大きくずれた時だけ位置を直します（PHASE LOCK の部分は0.15秒、ほかは0.4秒）。操作可能になった時（スキップも同じ）に戦闘曲へ替わり、敗北・勝利・中断で消え、再挑戦で頭から鳴ります。勝利の後は、戦闘曲が消えてから再会の曲が入ります。

R354 では救出の不発4回と鉄骨の衝突、消灯前の短絡で曲を下げ、再会は −4.8 dB にしています。戦闘曲は −10.3 dB で入り、0.82秒で基準の −7.5 dB に戻します。鉄骨が当たってダメージが入ると1、2段目は 1.85 dB、3段目は 1.1 dB、爪の閉鎖や叩きつけ、部位破損では 1.9 dB だけ一時的に下げます。最後の一撃では回収機の停止を優先し、停止動作の0.82秒内で減衰させます。勝利後の映像と同時に再会曲を頭から始めます。再生位置は戦闘の所要時間に依存しません。

121.906秒より前と再会は、**旋律・和音の進行・楽器・衝撃音を使わないアンビエント**です（2026-12-27 ユーザー指示「ドラマチックすぎる」「メロディアスじゃなくて」）。PHASE LOCK の静かな所を長く引き伸ばした響きと、低い音、空気の音だけで、[make_phase_lock_r06.py](source/make_phase_lock_r06.py) で作りました。場面の切れ目の秒数は台本に直接書いてあるので、カットの長さを変えたら、曲も作り直します。

## Foley R01

[foley.gd](foley.gd) から音名と1始まりのテイク番号で取得できます。未登録なら null を返します。ループ音は再生終了時に stop() を呼びます。

```gdscript
const Foley = preload("res://opening/audio/foley.gd")

func play_step(player: AudioStreamPlayer) -> void:
    var step := Foley.clip("run", 2)
    if step != null:
        player.stream = step
        player.play()
```

### R354 の音量とつなぎ

- [weather.gd](../cinema/weather.gd) で修理、耳への2度の接触、不発、短絡に合わせ、雨を順に 1.5、3.8、2.1、4.2 dB 下げます。履帯の溶接を 2.8 dB 下げ、消灯する前の短絡を順に 3、2 dB 上げました。雨の映像は従来どおりです。
- 足音は上映順に選んでから再生します。カットの途中から再開しても同じ音になります。地響きの途中再生はカットで削った時間を除き、帰路の音源は再会で開始します。
- ガードの打音はこの戦闘だけ 2.5 dB 下げます。敗北しても最後の接触音の余韻は最大0.54秒残し、再挑戦や中断時には止めます。

### R353 の配置と追加素材

- [sound.gd](../cinema/sound.gd) と [staged_takes.gd](../cinema/staged_takes.gd) が元の溶接・足音・屋根の崩壊・推進器の不発4回と点火を担当します。歩き出しは左足を擦り、背負った後は荷重歩行を使います。隣のカットに重なる足音を減らしました。
- [foley_detail.gd](../cinema/foley_detail.gd) に単発94か所と、屋根の雨・大型履帯・小型履帯の14区間を追加しました。表の時刻は戦闘とタイトル待ちを含まない上映秒です。単発音は登録時に `Beats.screen_source` で台本の秒へ戻します。連続音は `Beats.screen_time` から再生位置と音量を決めます。
- [前半の機械音](foley_r01/op_yard.ogg) と [帰路の機械音](foley_r01/op_haul.ogg) は、動画用に編集した重機の走行、工具の擦れ、点火、鉄骨の低い響きなどをまとめた補助音源です。戦闘中は止め、後半は再会を起点にします。カットの長さを変える時は、この2本と上の時刻表も合わせ直します。路面の雨と空が晴れる時の減衰は引き続き `weather.gd` が担当します。
- [回収機の音](../../scripts/opening/battle/reclaimer_sound.gd) は攻撃の予告、爪の閉鎖、着地、部位破損、停止に合わせて再生します。鉄骨の打音はダメージが入った段だけです。最後の打音を 3 dB 下げ、停止音と重なる余裕を取ります。再挑戦と戦闘終了時には残った音を止めます。共通の戦闘音源と他モードの音量は変えていません。

下のリンクは `res://opening/audio/` からの相対位置です。

| 音名 | 内容 | 再生 | テイク別WAV |
|---|---|---|---|
| op_strike | 鉄骨の初撃・返し・三段目 | 単発 | [1](foley_r01/op_strike_01.wav) ・ [2](foley_r01/op_strike_02.wav) ・ [3](foley_r01/op_strike_03.wav) |
| op_stop | 回収機の停止 | 単発 | [1](foley_r01/op_stop_01.wav) |
| street | 雨の降る路面 | ループ | [1](foley_r01/01_street_01.wav) |
| canopy | 薄板の屋根を打つ雨 | ループ | [1](foley_r01/01_canopy_01.wav) |
| crawler | 大型履帯の地響き | ループ | [1](foley_r01/02_crawler_01.wav) |
| tremor | 重機の接地衝撃 | 単発 | [1](foley_r01/02_tremor_01.wav) ・ [2](foley_r01/02_tremor_02.wav) ・ [3](foley_r01/02_tremor_03.wav) ・ [4](foley_r01/02_tremor_04.wav) |
| roll | 重機が伝える連続振動 | 単発 | [1](foley_r01/02_roll_01.wav) ・ [2](foley_r01/02_roll_02.wav) ・ [3](foley_r01/02_roll_03.wav) |
| limp | 負傷した片足の擦れ | 単発 | [1](foley_r01/03_limp_01.wav) ・ [2](foley_r01/03_limp_02.wav) ・ [3](foley_r01/03_limp_03.wav) ・ [4](foley_r01/03_limp_04.wav) |
| walk | 水を踏む歩行 | 単発 | [1](foley_r01/03_walk_01.wav) ・ [2](foley_r01/03_walk_02.wav) ・ [3](foley_r01/03_walk_03.wav) ・ [4](foley_r01/03_walk_04.wav) |
| run | 走行時の接地 | 単発 | [1](foley_r01/03_run_01.wav) ・ [2](foley_r01/03_run_02.wav) ・ [3](foley_r01/03_run_03.wav) ・ [4](foley_r01/03_run_04.wav) ・ [5](foley_r01/03_run_05.wav) |
| toe | つま先の蹴り返し | 単発 | [1](foley_r01/03_toe_01.wav) ・ [2](foley_r01/03_toe_02.wav) ・ [3](foley_r01/03_toe_03.wav) |
| carry | 雨上がりの荷重歩行 | 単発 | [1](foley_r01/03_carry_01.wav) ・ [2](foley_r01/03_carry_02.wav) ・ [3](foley_r01/03_carry_03.wav) ・ [4](foley_r01/03_carry_04.wav) |
| weld | 溶接の断続放電 | 単発 | [1](foley_r01/04_weld_01.wav) ・ [2](foley_r01/04_weld_02.wav) ・ [3](foley_r01/04_weld_03.wav) ・ [4](foley_r01/04_weld_04.wav) ・ [5](foley_r01/04_weld_05.wav) ・ [6](foley_r01/04_weld_06.wav) |
| plate | 薄い鋼板の跳ね | 単発 | [1](foley_r01/05_plate_01.wav) ・ [2](foley_r01/05_plate_02.wav) ・ [3](foley_r01/05_plate_03.wav) |
| skid | 鉄板の滑り | 単発 | [1](foley_r01/05_skid_01.wav) ・ [2](foley_r01/05_skid_02.wav) |
| pick | 指先で小物を掴む | 単発 | [1](foley_r01/05_pick_01.wav) ・ [2](foley_r01/05_pick_02.wav) |
| box | 工具箱の着地 | 単発 | [1](foley_r01/05_box_01.wav) |
| scrap | 金属くずをかき分ける | 単発 | [1](foley_r01/05_scrap_01.wav) ・ [2](foley_r01/05_scrap_02.wav) |
| wire | 配線の引きずり | 単発 | [1](foley_r01/05_wire_01.wav) |
| plug | 端子の嵌合 | 単発 | [1](foley_r01/05_plug_01.wav) ・ [2](foley_r01/05_plug_02.wav) |
| snip | 金属の切断 | 単発 | [1](foley_r01/05_snip_01.wav) ・ [2](foley_r01/05_snip_02.wav) |
| chips | 切れ端が散る | 単発 | [1](foley_r01/05_chips_01.wav) ・ [2](foley_r01/05_chips_02.wav) |
| fit | 装甲板のはめ込み | 単発 | [1](foley_r01/05_fit_01.wav) ・ [2](foley_r01/05_fit_02.wav) |
| taps | 外装を指で叩く | 単発 | [1](foley_r01/05_taps_01.wav) ・ [2](foley_r01/05_taps_02.wav) ・ [3](foley_r01/05_taps_03.wav) |
| tool | 工具を置く | 単発 | [1](foley_r01/05_tool_01.wav) ・ [2](foley_r01/05_tool_02.wav) |
| knee | 膝をつく | 単発 | [1](foley_r01/05_knee_01.wav) ・ [2](foley_r01/05_knee_02.wav) |
| brace | 体を支える衝撃 | 単発 | [1](foley_r01/05_brace_01.wav) |
| track | クレートの小型履帯 | ループ | [1](foley_r01/06_track_01.wav) |
| servo | 関節の短い動き | 単発 | [1](foley_r01/06_servo_01.wav) ・ [2](foley_r01/06_servo_02.wav) |
| jaw | 重機が大きく開く | 単発 | [1](foley_r01/06_jaw_01.wav) |
| ramp | 機械の軋み | 単発 | [1](foley_r01/06_ramp_01.wav) |
| clamp | クランプが閉じる | 単発 | [1](foley_r01/06_clamp_01.wav) |
| winch | 巻き上げ機 | 単発 | [1](foley_r01/06_winch_01.wav) |
| spin | 駆動輪の空転と停止 | 単発 | [1](foley_r01/06_spin_01.wav) |
| release | 保持機構が外れる | 単発 | [1](foley_r01/06_release_01.wav) |
| latch | 背負い枠のロック | 単発 | [1](foley_r01/06_latch_01.wav) |
| lift | 荷重を受ける駆動音 | 単発 | [1](foley_r01/06_lift_01.wav) |
| stress | 支柱がたわむ | 単発 | [1](foley_r01/07_stress_01.wav) |
| crush | 屋根の座屈と破断 | 単発 | [1](foley_r01/07_crush_01.wav) ・ [2](foley_r01/07_crush_02.wav) |
| fall | 崩れた鋼材が落ちる | 単発 | [1](foley_r01/07_fall_01.wav) ・ [2](foley_r01/07_fall_02.wav) |
| scatter | 小さながれきが跳ねる | 単発 | [1](foley_r01/07_scatter_01.wav) ・ [2](foley_r01/07_scatter_02.wav) |
| fly | 板が空を切る | 単発 | [1](foley_r01/07_fly_01.wav) |
| snap | 履帯の破断 | 単発 | [1](foley_r01/07_snap_01.wav) |
| links | 分離したリンクが地面を打つ | 単発 | [1](foley_r01/07_links_01.wav) |
| land | クレートの落下着地 | 単発 | [1](foley_r01/07_land_01.wav) |
| cough | 不発の短い噴き返し | 単発 | [1](foley_r01/08_cough_01.wav) ・ [2](foley_r01/08_cough_02.wav) ・ [3](foley_r01/08_cough_03.wav) ・ [4](foley_r01/08_cough_04.wav) |
| light | 推進器が点火 | 単発 | [1](foley_r01/08_light_01.wav) |
| jet | 加速中の噴流 | 単発 | [1](foley_r01/08_jet_01.wav) |
| rush | 救出直前の風切り | 単発 | [1](foley_r01/08_rush_01.wav) |
| impact | 救出時の金属衝突 | 単発 | [1](foley_r01/08_impact_01.wav) ・ [2](foley_r01/08_impact_02.wav) |
| drop | 手放した鉄塊の落下 | 単発 | [1](foley_r01/08_drop_01.wav) |
