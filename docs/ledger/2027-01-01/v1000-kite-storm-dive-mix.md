## 2027-01-01 v1000 | カイト戦「Storm Dive」の高い弦の音量を調整

- 指示「バイオリン？がうるさい　修正」。v998で採用した曲の元WAVから第5稿を作成。約13秒から現れる弦のような高い旋律が、ブレイクビーツよりも目立っていた。
- 繰り返す旋律の音程とタイミングに合わせ、左右同じ割合で持続音を下げた。約527 Hzと793 Hzの主音に加え、2.3〜3.4 kHzの強い倍音も抑えた。共通ミキサーの設定は維持。
- カイトとカイト ハイの共通Oggだけを差し替えた。48 kHzステレオ、176 BPM、120秒。冒頭8小節は初回のみで、523,636サンプルから反復。ゲーム側の音量は従来の−8 dB。ほかのボスの音源、効果音、動作、装備制限に変更なし。
- SERA_knowledge の game_settings/current.md と 2026-12-30-18-references-manual-bittaran-se81、v998の記録を参照。他の音を一緒に下げないよう、採用済みのWAVを使用した。
- 旧版と新版のOggを復号して比較。旋律が鳴る区間の510〜545 Hzは約10 dB、773〜812 Hzは約12 dB低下。全曲の25〜300 Hzの変化は0.1 dB未満。音源の試聴、曲末からのつながり、全5,760,000サンプルと反復タグを確認。ゲーム内再生と実機音量は未確認。

### 配信結果

- まとめ配信済み。土台708のAPKへ更新347（v1000）を配信。対象 [69b6e328](https://github.com/shejklgaia-png/-/commit/69b6e328c465920f479b25dced8fcd162c7eaa91)、[署名・公開 53139890726](https://github.com/shejklgaia-png/-/actions/runs/53139890726)、公開コミット [690bcbc6](https://github.com/shejklgaia-png/-/commit/690bcbc6e81cf264e136abf0c8ad68aebacc919e)。カイト戦の錐揉みカメラ修正と「Storm Dive」第5稿を収録。
- 指示「本編と体験版で配信」。SERA_knowledge の game_settings/current.md、2026-12-30-18-references-manual-bittaran-se81、v998配信記録を参照。通常の受信先から更新情報と sera-347.pck を再取得して署名と全バイト一致を確認。9,299,776バイト、SHA-256 5f8c81f98d292b0fdf650c7730213d95d40f7273bb4d389766df31292f02067b。第5稿の全音声パケットと反復位置523,636サンプルを照合。ゲームの実行・実機での再生は未確認。
- [六戦体験版 v1000](https://github.com/shejklgaia-png/-/releases/download/sera-demo-v1000/SERA-game-public-demo-1000.zip) も同じ 69b6e328 から公開。[ビルドと署名 53139517044](https://github.com/shejklgaia-png/-/actions/runs/53139517044)、[公開 53140644877](https://github.com/shejklgaia-png/-/actions/runs/53140644877)。app.seragame.sera.demo、署名v2・v3、従来の証明書、六戦の構成と装備制限を確認。
- 認証なしで再取得したZIPのSHA-256 は 758446c5bce59f700ea5999d07f64da7d5e7dfec081a067ec4c8418cf1ffac69。中のAPKは 6a7311c0fb1bd259015b67622ff392e7a86a18fb0cc7c54366374907ab5bde4c。更新347と3曲の音声データ・各戦闘スクリプトが一致。カイトは修正版の全10,823音声パケット、ループ開始10.909083333秒を照合。実機での再生は未確認。
