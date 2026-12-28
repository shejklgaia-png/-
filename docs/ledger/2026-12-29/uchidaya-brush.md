## 2026-12-29 | 起動時の UCHIDAYA を白い筆文字に変更

- 依頼は元画像の背景をきれいに透過し、元の背景色を全面に使って起動ロゴを表示すること。
- 元の1536×1024の配置を保ち、白の濃淡を透過度に変換した。筆のかすれ、円、飛沫、左上と右下の三本線を残し、再描画で生じる輪郭の変形と黒い縁を避けた。
- `assets/boot/uchida_logo.png` を差し替え、`scripts/sera_boot_logo.gd` の全画面の背景を生成りから原画の最頻色 `#131313` に変更。中央配置、縦横比、約2秒のフェードとタップスキップは従来通り。版とセーブに変更なし。
- [SERA_knowledge](https://github.com/shejklgaia-png/SERA_knowledge) のREADMEとAGENTSを参照。UCHIDAYA・起動ロゴの固有記録は検索で該当なし。前回の復元 d699113e と現行の描画設定を基準にした。
- 透過素材を市松模様と指定色に重ねて目視し、起動時の呼び出し、テクスチャの参照先と差分を確認。SERAのCI、ゲーム起動テスト、Android実機確認は行っていない。
- 2026-12-29 にユーザーから両作の即時配信指示を受けた。配信依頼時の main `0d20608347f41958c7836f53269b6a8c2bc5e985`（v786）で作成。更新274の肩当てとEN演出を維持。後から追加された v787 のオープニング音声は指定どおり別のまとめ配信に残す。
- [作成記録](https://github.com/shejklgaia-png/-/actions/runs/52344351577)、[署名・公開記録](https://github.com/shejklgaia-png/-/actions/runs/52345050964)。更新274の393ファイルのうち、変更はロゴのテクスチャと起動スクリプトだけ。書き出された画像のRGBA全画素と元の透過PNGの一致、起動スクリプトの全面色を確認。
- 単独配信済み：APK｜土台705 更新275｜[配信コミット](https://github.com/shejklgaia-png/-/commit/7c71d7cdd436bb4ff9e09668deb76291793c2eb9)。アプリの取得先 `sera-android-updates/base-705/` から latest.manifest と sera-275.pck を再取得し、公開鍵による署名検証と全バイト照合を完了。27,069,012バイト、SHA-256 `f19a1f807ac6fcdee088fa369d5df560e184af83cd255c949bad3f35e60f5947`。実機未確認。
