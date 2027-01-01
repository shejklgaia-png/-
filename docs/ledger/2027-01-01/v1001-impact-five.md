## 2027-01-01 v1001 | 全攻撃の連続ヒットストップと火花

- 指示「全ての攻撃をこのヒットストップにして配信までして」。添付の比較版B・設定02を採用。停止16、18、20、28、45 msの合計127 ms、間の移動は3 msずつ4回。最後の停止終了は命中から139 ms。Aのスローは重ねない。
- 通常攻撃、派生、多段、溜め、盾打ち、蹴り、被弾、ガード、カイトの錐揉みへ適用。攻撃ごとのダメージや発音は元の命中処理で1度だけ。空振り、溜めだけの火花、部位破壊と決着の専用演出は別扱い。
- 描画・物理の各刻みで停止と重なる時間だけを引く。命中点の金色の火花は停止中も進める。GPUで時差を付け、接触ごとに1面、最大3件を使い回す。従来の27粒の火花とは負荷が異なり、実測は未実施。
- SERA_knowledge/game_settings/current.md は旧版のため、現行の scripts/main.gd とユーザー指定の B を優先。hit_stop、ヒットストップ、火花のナレッジ検索で該当なし。停止をフレーム単位で丸めない。白いスミアと従来の剣の弧の廃止、体験版の機体・武器と六戦は維持。
- 事前の比較映像と今回の差分を確認。ゲーム内、実機は未確認。
- まとめ配信済み：Android土台708・更新348、[六戦体験版v1001](https://github.com/shejklgaia-png/-/releases/download/sera-demo-v1001/SERA-game-public-demo-1001.zip)。どちらも実装 [fd5fbd85](https://github.com/shejklgaia-png/-/commit/fd5fbd85634f6e749541c39ffa2d5fe7584855e6) を使用。PRなし、mainに反映済み。
- 本編は更新347から差し替え。書き出し [53140337135](https://github.com/shejklgaia-png/-/actions/runs/53140337135)、署名と公開 [53140856475](https://github.com/shejklgaia-png/-/actions/runs/53140856475)、配信先 [117517ac](https://github.com/shejklgaia-png/-/commit/117517ac227ba84ac165f49e4e5e2dce542cd9eb)。公開先から取得し、アプリの公開鍵で署名を確認。sera-348.pck は 9,401,632 バイト。SHA-256 b9921ae60eb8d917681f7e7d4fe5f0622b4bfc830fcf2af08f777fe9e0c587b6 と一致。
- 体験版はビルド・署名 [53140232664](https://github.com/shejklgaia-png/-/actions/runs/53140232664)、公開と両配信先の再取得 [53141107855](https://github.com/shejklgaia-png/-/actions/runs/53141107855)。app.seragame.sera.demo、versionCode 1001。既存の証明書、体験版のフラグ、六戦のシーン、本編と同じ5本の書き出し済み戦闘スクリプトを確認。アプリ内更新なし。
- 体験版APKのSHA-256 cb7d6694e0330f918dc77f0ad23de4c8650663d64bbbc4e55d48cc3dc74579cd。認証なしで再取得した公開ZIPのSHA-256 90a5c211b77efc0ba33f574c63020b9c6f6850d0548b22a88c4b724548858d9e と公開時の値が一致。実機での操作感・表示・負荷は未確認。
