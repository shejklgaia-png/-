# OSS制作統合 V5
既存制作入口へ tools/oss_production.py の補助処理を接続。正本の制作・採用・描画・公開・ナレッジ審査は不変。自動修復や承認はしない。
| 入口 | 実行 | 出力 |
|---|---|---|
| modeling_studio/build.py | GLB primitive別libigl法線・退化面・頂点数 | oss_model/receipt.json |
| motion_lab/build.py | GLB回転trackのSciPy補間・角速度 | oss_motion/receipt.json |
| texture_studio/ai_pipeline.py bake | OpenCV/Pillow境界診断 | oss_texture/receipt.json, edges.png |
| parts_factory/texture_bridge.py prepare | 原本面のxatlas UV提案 | oss_uv/receipt.json, uv_proposal.json |

既存のパーファク tool_runner 経由でも上記処理を呼ぶ。UV提案をAI_MANUAL_FACEへ自動変換しない。テクスチャ1024px基準、四角面原本、機構軸制約、目視審査は維持。
## 実行環境
事前にレビュー済みV3環境を準備し、Blender起動やPython制作コマンドの前に SERA_OSS_PYTHON を絶対パスで指定する。通常Pythonで必要依存が発見される場合は同じインタプリタを使う。Blender内蔵Pythonを外部Pythonと誤認しない。SERA_OSS_REQUIRED=1 は明示的に候補処理を必須にする制作専用オプション。既定ではunavailable/blockedを記録し従来制作を維持。実行後はreceiptと出力を確認し、公開可否は別審査。
```sh
export SERA_OSS_PYTHON=/private/sera-oss/bin/python
python tools/oss_production.py run model /private/model.glb /private/new-report
python tools/oss_production.py run motion /private/motion.glb /private/new-motion-report
python tools/oss_production.py run texture /private/albedo.png /private/new-texture-report
python tools/oss_production.py run uv /private/face-handoff /private/new-uv-report
```
GPU、Material Maker、meshoptimizerによる実メッシュ改変、IKPyの実リグ自動補正、全32候補の個別ラッパー、既存制作Actionsへの環境自動配備は別段階。GLBの圧縮・sparse・非三角形等は未対応として停止。結果は候補であり完成・品質合格を表さない。関連: 2026-12-06-22-references-manual-oss-runtime。
