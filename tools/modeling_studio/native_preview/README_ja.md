# モデスタ用 Godotネイティブプレビュー（V1・未実行）
実GLBをGodotへ取り込み、ゲーム正本の `sera_view_edges.gd` と共有IDコンポジタを直接再利用する。独自の稜線線描画は使わない。装備プレビューの光源・背景・正投影・初期角度を参照。原本GLB材質を保持し、照明OFFは一時的なunshaded材質へ切替。ゲームの完成済みUV/方向別ベイク色がない中間モデルでは、ゲーム装備と完全同一の陰影は保証しない。画面の正規化倍率・カメラ設定はプレビュー用。WebビルドとAndroid実機照合は未実施。既存ゲーム・CIには変更なし。

`python3 tools/modeling_studio/native_preview/build.py --glb /path/model.glb --stage /tmp/new-stage --site /tmp/new-site --export`

Godot 4.7互換のエンジンとWebテンプレートが必要。出力のindex.html/JS/WASM/PCK/receiptをまとめてポータルの版別ディレクトリに公開する。実行・HTTPS起動・ゲーム内比較を確認してからゲーム同等と表記。