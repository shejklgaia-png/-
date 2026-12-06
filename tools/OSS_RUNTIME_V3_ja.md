# OSS制作ランタイム V3
V2の32候補を維持し、オフラインwheelhouseからの独立venv構築を追加。既存Python、Blender内蔵Python、ゲーム本体にインストールしない。

```sh
python tools/oss_runtime.py probe
python tools/oss_runtime.py install /private/sera-oss /private/reviewed-wheels /private/reviewed-requirements.lock
/private/sera-oss/bin/python tools/oss_bridge.py catalog
```
Windowsは Scripts/python.exe を使用。ロックは一行につき package==version --hash=sha256:実際の64桁ハッシュ。全推移依存も含め、対象OS/Python ABIのwheelとライセンスを事前審査する。インストーラは未審査のwheelを自動取得しない。wheelhouseを信頼済みかつ書込制限された場所に置く。インストール失敗時は部分環境を採用せず新規パスで再試行。成功時も実処理・品質承認は別。

## 今回実測（2026-12-06、ChatGPTコンテナ、合成データ）
Python 3.13.5、NumPy 2.3.5、Pillow 12.3.0、OpenCV 4.13.0、SciPy 1.17.0、Trimesh 4.11.1、Shapely 2.1.2、PyTorch 2.10.0+cpu。CUDA false。
- Pillow 1024x1024マスク塗装、OpenCV Canny 3068境界画素。
- SciPy Slerp 61フレーム、四元数ノルム最大誤差0.0。
- SciPy least_squares 平面2リンクIK、単位リンクの目標(1,1)残差5.4840971920226826e-15。
- Trimesh 合成立方体12三角形、閉メッシュ true。
- Shapely 非重複の2合成UV三角形、交差面積0。
これらは各ライブラリの基本処理の実行結果であり、SERA実モデル・既存CLIの完全動作・ゲーム品質の検証ではない。
追加インストールはxatlas配布物取得不可、npm meshoptimizer はDNS EAI_AGAIN。既存仮想環境からの入れ子venvはSciPyを引き継がず失敗したため既存環境で処理。実wheelhouse未取得、インストーラ本実行未確認。Blender・xatlas・libigl・IKPy・MediaPipe・GPUモデル・各外部GUI未導入。既存ゲームCIおよび画像生成は実施なし。
