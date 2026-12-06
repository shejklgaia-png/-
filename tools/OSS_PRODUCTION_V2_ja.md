# OSS制作環境 V2 — 任意の制作専用経路
Create_Tool PR173 の32候補カタログと6処理CLIをSERA側 tools/oss_bridge.py に同期（元blob 8a1e20245907f0a240bafef343f472886f317763）。今後同期時は正本Create_Toolの版・差分を確認する。既存ゲーム実行依存には追加しない。

## 環境構築
Python 3.12の独立venvを推奨。パッケージ候補は numpy, Pillow, scipy, opencv-python-headless, libigl, xatlas==0.0.11, ikpy, shapely。互換版の固定、ライセンス、wheelハッシュ、依存の審査後、承認済みロックファイルを用いてインストールする。MediaPipeと生成AIは別環境。Blender内蔵Pythonと混在させない。
```sh
python3.12 -m venv /path/to/sera-oss
/path/to/sera-oss/bin/python -m pip install --require-hashes --only-binary=:all: -r /path/to/reviewed-requirements.lock
/path/to/sera-oss/bin/python tools/oss_bridge.py catalog
```
オフラインでは --no-index --find-links /path/to/reviewed-wheelhouse を追加。実行可能環境の確保は別途必要。ロックは実環境に合わせて作成し、未検証のハッシュや版を作らない。外部CLI・GPUモデルはCreate_Toolのレビュー済みlauncher契約を使用。各専用ラッパーは未実装のものを完了扱いしない。

## テクスタ・パーファクのUV提案
既存承認済みgeometryから texture_bridge.py prepare で抽出したhandoffを入力する。
```sh
python tools/texture_studio/xatlas_proposal.py /path/to/handoff /path/to/proposal.json --padding 8
```
原本部位ごとにxatlasへ投入し、全体を一つの1024以下のアトラスへ配置。元三角形・頂点対応、原本面のループ一貫性、入力SHAを確認。元四角面が分断される候補は拒否する。xatlas提案は手動UVの代替承認ではない。AIが全原本面のUV・チャート・方向・余白・密度・歪みを見て必要な修正を行い、理由を記入した独立の SERA_PF_MANUAL_UV_V4 / AI_MANUAL_FACE レイアウトを作成して既存 validate → export → paint → 目視承認へ進む。単なる形式名の置換は禁止。旧原本、承認済み成果物は変更しない。

## 各制作ツール
モデスタ: Blender正本の制作と四角面保持を継続し、出力用三角形のみで normals 等を補助診断に使用。
テクスタ: xatlas候補と既存のUV・パーツ別塗装経路を併用。paint/edges は別画像の加工・診断。承認済みUVや発光を無断変更しない。
モーラボ: resample/ik は候補生成専用。実リグへ転写して膝ヒンジ・腿の追加ツイスト・固定リンク長・全方向接地・遷移を確認。既存FK/IK経路を置換しない。
パーファク: 承認済みgeometryに結びついたUV提案を作り、現行の段階承認を維持する。
全工程で本編同一描画、ポータル、画像生成・ゲームCI禁止の現行規則を維持する。

## 状態
V2はコード接続。ChatGPTコンテナにPillow/OpenCV/SciPyは存在。xatlas/libigl/IKPy/MediaPipe/Blender/GPUは未検出。xatlasのpip取得は利用可能な配布物なしで失敗し、直接GitHubアクセスもDNS解決不可。実モデルでの稼働、全32候補のインストール・個別連携・UIは未完了。制作基盤の変更のみで実モデルやビューワーを生成していない。
参照: https://github.com/mworchel/xatlas-python 、https://pypi.org/project/xatlas/ 、https://libigl.github.io/libigl-python-bindings/install/ 、Create_Tool docs/OSS_PRODUCTION_BRIDGE_ja.md。
