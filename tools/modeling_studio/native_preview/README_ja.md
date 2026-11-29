# モデスタ用 Godotネイティブプレビュー（V1・未実行）
実GLBをGodotへ取り込み、ゲーム正本の `sera_view_edges.gd` と共有IDコンポジタを直接再利用する。独自の稜線線描画は使わない。装備プレビューの光源・背景・正投影・初期角度を参照。原本GLB材質を保持し、照明OFFは一時的なunshaded材質へ切替。ゲームの完成済みUV/方向別ベイク色がない中間モデルでは、ゲーム装備と完全同一の陰影は保証しない。画面の正規化倍率・カメラ設定はプレビュー用。WebビルドとAndroid実機照合は未実施。既存ゲーム・CIには変更なし。

`python3 tools/modeling_studio/native_preview/build.py --glb /path/model.glb --stage /tmp/new-stage --site /tmp/new-site --export`

Godot 4.7互換のエンジンとWebテンプレートが必要。出力のindex.html/JS/WASM/PCK/receiptをまとめてポータルの版別ディレクトリに公開する。実行・HTTPS起動・ゲーム内比較を確認してからゲーム同等と表記。

## V2：実GLBの版固定とWeb公開用搬送
- 元の制作artifactをID・run ID・GLB SHA256で固定し、再造形しない。専用制作Actionは正規Godot Webビルドのみを行う。既存ゲームCIやゲーム本体は変更しない。
- 回転、ピンチ拡大、二指移動、マウス拡大、7視点ボタン、照明・ゲーム枠線の独立切替。縦画面で輪郭が切れないようアスペクト比対応。初期表示は両ON、従来のゲーム描画ソースを再利用する。
- request.json の版ごとに独立出力ブランチを指定し、Web成果物のSHA256付きreceiptを保存する。ポータルには成果物を照合して版別ディレクトリで取り込む。公開実起動・Android同等性は別途確認する。初回R04-N1はR04実GLBの表示版であり、造形の改訂ではない。
