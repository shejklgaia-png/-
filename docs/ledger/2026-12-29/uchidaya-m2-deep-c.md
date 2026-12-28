## 2026-12-29 | 起動時の UCHIDAYA に低い男性声の C 案を追加

- 依頼「Cを実装してみて　十分な尺を確保してね」。採用音源は M2 Deep C。48 kHz ステレオの全長1.77秒を Ogg Vorbis に変換した。前回の[起動ロゴ](uchidaya-circuit.md)の画像、背景色、配置は維持。
- 通常時の表示を約2秒から約3.5秒へ延長。0.30秒でロゴが現れ、0.55秒に声を一度だけ再生。2.32秒で音源が終わり、3.15秒から0.35秒で画面を切り替える。再生中は音の後に約0.8秒を確保するように表示を延ばす。出力が止まった場合の待ち時間には上限を設けた。手動スキップではロゴと声を同時に消す。
- [SERA_knowledge の起動とモード](https://github.com/shejklgaia-png/SERA_knowledge/blob/main/game_settings/system.md)と[物語の導入](https://github.com/shejklgaia-png/SERA_knowledge/blob/main/game_settings/opening.md)を参照。起動ロゴの固有記録は検索で該当なし。作者名はアプリ起動時だけとし、オープニング本編やモード選択へ戻った時には再生しない。
- 起動シーンからの呼び出し、スキップ時の入力処理、音源の参照先、書き出し対象と差分を確認。ロゴ原画と実装用音源で作った参考動画を視聴。ゲームのCI・テストとAndroid実機確認は未実施。起動演出のみでゲームの版とセーブは変更なし。
- 依頼「配信」により、2026-12-29 03:40（日本時間）に[土台705向け更新279](https://github.com/shejklgaia-png/-/commit/c2d98fff2ba9a9b609a5396a31d7fbcd22f39ef4)をアプリ内更新で配信済み。SERA v789 のまま。[実装](https://github.com/shejklgaia-png/-/commit/ab78ad02e31eec6fcd5ac9cf5107726ef58154ef)から Godot 4.7.2 で[更新データを書き出し](https://github.com/shejklgaia-png/-/actions/runs/52359684996)、[署名と公開](https://github.com/shejklgaia-png/-/actions/runs/52360347624)が完了。
- 更新278からの変更は起動ロゴの処理、音声、音声の参照情報の3件。公開先から取得した一覧の署名をアプリの公開鍵で検証し、配信ファイル全体が事前に復元したものと一致することを確認した。M2 Deep C の全112パケットを順序も含めて照合。配信データは28,406,136バイト、SHA-256 は `b0bb76cf400072b5db43787b7784aff0abd7dc20e374c29dc17cd33919aadc28`。Android実機での再生は未確認。
