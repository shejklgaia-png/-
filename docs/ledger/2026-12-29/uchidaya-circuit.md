## 2026-12-29 | UCHIDAYA の起動ロゴを回路模様入りの原画に変更

- 依頼「このロゴに変更」。白い筆文字の背後に円と細い回路が広がる添付画像を採用。再描画せず、画面全体の背景色 `#131313` を基準に輝度を透過度へ変換した。
- `assets/boot/uchida_logo.png` を1536×1024の透過PNGで差し替え。外周の回路と飛沫は残す。中央配置、表示時間、タップでのスキップ、セーブとゲームの版は変更しない。
- [SERA_knowledge](https://github.com/shejklgaia-png/SERA_knowledge) のREADME・AGENTSを参照。「UCHIDAYA」「起動ロゴ」の検索に該当なし。前回の [起動ロゴ](uchidaya-brush.md) と現行の読み込み先を基準に、薄い回路の線が残るようにした。
- 元画像、従来の素材、差し替え後の素材を背景色に重ねて目視。起動シーンから `BootLogo.open_over` と `sera_boot_logo.gd` の参照先、インポート設定を確認。CI、ゲーム起動テスト、Android実機確認は実施していない。
- 追記「右下と左上の白いヤツ消して」。配信前に左上と右下の三本線とその縁取りだけを透過し、背景に重ねて確認した。中央の筆文字、円と回路の位置・縮尺は変更なし。
- 単独配信済み：APK｜土台705 更新277｜2026-12-29 02:51:59 JST。指示「配信」により [main 19a2dfbe](https://github.com/shejklgaia-png/-/commit/19a2dfbed2d212aeb82ee20da9fa43fc0878b7dd)（SERA v787）の内容を[書き出し](https://github.com/shejklgaia-png/-/actions/runs/52351189736)、[署名して公開](https://github.com/shejklgaia-png/-/actions/runs/52351738697)。[配信コミット](https://github.com/shejklgaia-png/-/commit/7002acdf8368187d2932c81e41752ac6f400167c)。
- 更新276の419ファイルから変わったのは起動ロゴのテクスチャ1点。元の1536×1024の透過PNGと書き出し後のRGBAが全画素一致。作成後に入ったv788のオープニング調整はこの更新の対象外。
- 公開鍵で署名を照合し、署名前に再構築したデータと署名済みのデータが一致。公開先 `base-705/sera-277.pck` は28,299,460バイト、SHA-256 `944b4aba67ed93986034a97735951723338e2d6fb729b34597ef18054083626d`。[配信先からの再取得と照合](https://github.com/shejklgaia-png/-/actions/runs/52351969143)で更新情報と本体の一致を確認。Android実機での受信は未確認。
