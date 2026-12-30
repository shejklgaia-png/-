## 2026-12-30 | 起動ロゴから「ウチダヤ」の声を削除

- 依頼「ウチダヤ、のボイスをロゴシーンから削除」
- ロゴ専用の音声ファイルと、読み込み、再生、音量調整、再生終了を待つ処理を削除。ロゴは従来どおり約3.5秒表示し、最後の0.35秒で消える。
- 起動画面とロゴのコード差分を確認。画像、タップなどによるスキップ、ほかの音、NEXUSの先読みと更新確認は変更なし。起動演出のみの変更でゲームの版番号は維持。実機での確認は未実施。
- 参照した資料は SERA_knowledge の `2026-12-16-08-references-manual`（D-06、J-10、I-02）。音声待ちをなくしてスキップを維持し、他の音量には触れない。表示時間は既存の設定を使用。
- まとめ配信済み：APK 更新307（土台705、v824）。ユーザーの「配信」で単独配信。2026-12-30 09:55 日本時間。対象のmain [9b0439f1](https://github.com/shejklgaia-png/-/commit/9b0439f106792ce4dd42483dcd0cf9d467ec7838)、公開 [5af13dea](https://github.com/shejklgaia-png/-/commit/5af13deacc5f6c1dc4c02261e54bcfdb2ff86d78)。

### 更新307の配信結果

- [書き出し](https://github.com/shejklgaia-png/-/actions/runs/52649374482) では、更新306から起動ロゴのスクリプト1件を差し替え、音声とその読み込み情報の2件を除外した。ロゴ画像を含む残り921件は同一。差分から組み直した全922件のパックは、Godot 4.7.2の書き出しから作ったものと全バイト一致。
- [署名と公開](https://github.com/shejklgaia-png/-/actions/runs/52650006213) の対象は [ceceedc5](https://github.com/shejklgaia-png/-/commit/ceceedc560eb5afc078bdc9c1f0cba5ebce7fe71)。[配信先での照合](https://github.com/shejklgaia-png/-/actions/runs/52650111190) では、アプリと同じURLから `base-705/latest.manifest` と `sera-307.pck` を取得し、公開鍵で署名を確認した。76,161,864バイト、SHA-256 `e184b78b6ab6b4a126e334330846c6889d9ce17fbb418057a635ce6b9cbec479` ともに一致。Android実機への適用と起動時の再生は未確認。
