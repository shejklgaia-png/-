# OSS追加導入 V7（2026-12-07）
共通基盤 Create_Tool の tools/oss_v7 と制作専用Actionsを利用する。SERAゲームCI、ゲーム実行依存、承認原本には追加しない。
## 実測済み
- Blender 4.5.3、libigl 2.6.3、xatlas-python 0.0.11（xatlas本体のPython経由）、Pillow、OpenCV、SciPy、IKPy: V4〜V6の基本処理。実四角面原本、動作・塗装の全面的採用審査は別。
- meshoptimizer 0.25.0、glTF Transform 4.2.1、glTF Validator: V7 run47678725112で既存BST 1636→1604三角面、2768→2736頂点。要求75%/50%は同一候補。容量116176→120220 bytesで軽量化合格ではない。検証エラー/警告0、各階層個数は維持。原本SHA不変、目視未確認。
- MediaPipe 0.10.21: 独立環境でインストール、空フレームCPU推論成功。実人動画・リターゲット未検証。
- Meshify 0.1.0 / a2a1488c18695136fd14b99d5575b245e0dba59a: 合成トーラス399面中312四角面、83三角面、5角面3、6角面1。全quad原本として採用不可。既存Blender制作経路を置換しない。
- Material Maker 1.8: 公式Linux配布物のSHA照合成功、初回Vulkan surface不足で失敗。Mesa lavapipe経路追加。実行結果は制作ジョブを照合する。
## GPU
Create_Tool tools/oss_v7/gpu_readiness.py: nvidia-smi、PyTorch CUDA、VRAMと公式目安を照合。GPU推論未実行。TripoSR 6GB、TRELLIS.2 24GB以上、Hunyuan3D 2.1 shape10/texture21/両方29GB、HY-Motion Lite24/標準26GB、MDMは個別計測。Tencent系は地域制限付き独自ライセンス、重みと成果物利用条件を別審査。GPUランナーを契約・登録しない。
## 残り候補
Instant Meshes、CurioMesh、3DOM mesh-optimizer、watlas、UV Toolkit、PartUV、Open Painter、Mat-Baker、Material Painter、Motion Matching、FreeMoCap、Godot Motion Matching、Blender MCP: 上流リポジトリ確認済み、個別インストール・実行未完了。GPU5候補も未導入。GPL/AGPL・不明ライセンスの配布や再利用は個別審査。Blender MCPの任意コード実行は外部ネットワーク公開しない。
## 利用
Create_Tool production run: https://github.com/shejklgaia-png/Create_Tool/actions/runs/47678725112
追加制作 run: https://github.com/shejklgaia-png/Create_Tool/actions/runs/47679061150
出力候補は数値診断に限定し、実描画、原本quad、UV、機構、関節、配布審査を維持。原本への上書き、ゲーム登録、承認、AI画像生成は行わない。
