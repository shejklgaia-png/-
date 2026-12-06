# OSS追加導入 V7（2026-12-07）
共通基盤 Create_Tool の tools/oss_v7、制作専用Actions、SERA tools/texture_studioを利用する。32候補の登録は完了。登録、部分処理実行、全体インストール、実SERA資産への適用、承認を区別する。SERAゲームCI、ゲーム実行依存、承認原本には追加しない。
## 確認済み部分処理（全機能導入ではない）
|候補|実行範囲と根拠|
|---|---|
|Blender / libigl / xatlas / xatlas-python / Pillow / OpenCV / SciPy / IKPy|V4〜V6基本処理。実BST V4 UV診断・crateメッシュ診断、合成検査。|
|meshoptimizer / glTF Transform / glTF Validator|run47678725112、BST 1636→1604三角面、容量116176→120220 bytes。軽量化不合格。|
|MediaPipe|0.10.21 CPU空フレーム推論。人体検出未確認。|
|Meshify|合成トーラス399面中312quad。原本不採用。run47679061150|
|watlas|合成2三角面、WASM実行。run47696811405|
|Motion Matching|固定MIT検索・spring、合成130frame、総当たり一致。run47698955072|
|Mat-Baker|Cycles CPU平面材質1024px 3PNG。AO固定1。run47698955072|
|CurioMesh|合成立方体192tri→16quad。位相未確認、形状誤差あり。run47699023027|
|Instant Meshes|固定C++ビルド、合成192tri→96/384quad。後者のみ形状暫定条件内、軽量化不合格。run47706716246|
|UV Toolkit|実BST1636面29パーツ456島。補正packer、重複0、8px島間、占有46.24%、xatlas比改善なし。run47709259325|
|Open Painter|CPU blend/packのみ、合成1024px単層、524288保護画素不変。run47710009198|
|FreeMoCap|One Euro/速度gateのみ、合成120frame60fps2点、異常1件保持。run47710775264|
|Godot Motion Matching|KDTree検索のみ、合成360frame6次元20query、総当たり一致。GDExtension未導入。run47710775264|
|3DOM mesh-optimizer|CGAL6.1リメッシュ段のみ。球体320→1280tri、誤差0.119%、立方体12→1536tri、1.867%で拒否。全工程未導入。run47713858560|
|Blender MCP|固定上流読み取り関数のみ、Blender4.5.3合成立方体8頂点12辺6面・world AABB一致。初回HTTP403、公式ミラー再試行run47714051258成功。MCP通信・サーバー未導入。|
|Material Painter|0.1.8公式Linux版、CPU Mesa lavapipe/localhost MCP、既定Material Ballの1024px Albedo/ORM/Normal 8bit、Height 16bitの4PNG出力・state照合成功。run47715830484。実SERA塗装未検証。|
|TripoSR|CPU PyTorch2.6.0、公式MIT重み、scikit-image表面抽出。公式robot例64grid、3048頂点6100tri、閉じた正体積、13.51秒（モデル初期化からメッシュ生成、環境準備を除く）。run47715830484。参考候補のみ。|
## CPU方針で保留・代替（別扱い）
- Material Maker: 1.8/1.6 CPU Vulkanでsegfault139。本体未解決。別経路Mat-Baker、マスクPBR、Cycles CPU既存UV実ジオメトリAO・roughness/metallic/ORMを利用。run47715461870の合成1024px 4PNG実行成功。
- PartUV: CUDA必須、公式Apache2.0本体に非商用研究教育限定PartFieldを含む。Windows fork arch80/89/90。実行なし。既存作者パーツxatlas/UV Toolkitは別方式。
## GPU不要方針（V8、2026-12-07）
ユーザーはGPU環境を用意できない。TRELLIS.2、Hunyuan3D2.1、HY-MotionはCPUのみで実用的に動く経路が未確立、保留。MDMはCPU device経路あり、依存データ/重み・ライセンス審査と実推論未完了。モースタ作者モーション・IK/FK・検索/フィルタを使用し、文章生成の同等代替とは扱わない。TripoSR GPUランチャーは通常利用しない。一般外部起動はdevice=cpu必須、制限エンジン拒否、CUDA/HIP/ROCR可視性設定（GPU隔離そのものではない）。GPU契約・登録・GPU依存重み自動ダウンロードなし。詳細 Create_Tool docs/OSS_CPU_ONLY_ja.md。
## 利用
詳細な固定版・CLIは Create_Tool の docs/OSS_*.md とSERA tools/texture_studioの文書。制作ジョブ・入力SHA・結果・失敗理由を照合。候補は既存正本へ上書きしない。各OSSの全機能導入を意味しない。ライセンス、依存、実描画、原本quad、UV、機構、固定リンク、膝ヒンジ、腿長軸ねじり禁止を維持。画像生成禁止。
