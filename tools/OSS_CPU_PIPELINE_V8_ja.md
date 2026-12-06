# OSS CPU制作統合 V8
GPUなし。既存 tools/oss_production.py の4入口（モデスタGLB、モースタGLB、テクスタalbedo、パーファクV4 UV handoff）から oss_cpu_pipeline.integrate を実行する。既存V5/V6診断・正本・承認・描画は不変。cpu_pipeline.json と receipt のSHAで成果物を特定する。
## 設定
通常は追加設定なしで既存診断、xatlas候補、SciPy回転候補を作る。LOD/UV Toolkit/材質は追加のレビュー済み環境がある時のみ。SERA_OSS_PYTHON は絶対パスの隔離環境。SERA_OSS_CPU_CONFIG は絶対パスのJSON:
```json
{"format":"SERA_OSS_CPU_CONFIG_V8","device":"cpu","uv_packer":"/reviewed/uv_toolkit/core/packer.py","lod_script":"/reviewed/node-runtime/lod_candidate.mjs","material_plans":{"EXACT_ALBEDO_SHA256":"/private/authored-material-plan.json"}}
```
uv_packer は既存固定版git blob照合。lod_script はCreate_Tool固定blob、Node22と既存V7のレビュー済み依存（gltf-transform 4.2.1、meshoptimizer 0.25.0、validator固定版）、trimesh/rtreeが必要。依存の事前審査・完全な環境隔離は制作担当者が実施。自動導入/ネット接続なし。未指定・不適合はunavailable/blocked。GPU可視性環境変数は隔離境界ではない。
## 数値候補と再処理
- model: static非morph三角GLBのみ、75%/50%目標。入力/出力SHA、既存validator、面数と容量両方の減少、退化面・法線、node/primitive/material属性対応を保護。両方向頂点/面重心サンプル距離（各primitive最大2048サンプル、元bbox対角線比1%暫定）で追加検査。元のGLBを置換しない。1%は厳密なHausdorff/位相/UV/見た目の保証ではない。数値不合格なら元を維持。比較最大10万tri。
- uv: V6 xatlas最大4候補、固定UV Toolkit補正版最大6候補。既存面/corner、重複なし、伸び、密度比、絶対密度P05、占有率、実測島間距離、島数を保護し、明確な利得がある時だけ後者へ切替。cpu_uv_selected.json は別候補、uv_proposal.jsonは従来のまま。手動AI_MANUAL_FACE、mip/境界/実描画承認は別。xatlas全滅時は既存停止を維持し、無効候補をrepackしない。
- motion: 元LINEAR回転trackのSciPy SLERPを60/120fps等間隔で再サンプル、元キー、元区間中点、候補キー/中点で元補間と比較。暫定0.25度以下の最小fpsを選択。符号連続性を保つ。合計10万サンプル上限。非LINEAR/単一キーのみは診断、全候補不合格なら元維持。JSON参考回転のみで、平滑化・接地・固定リンク・膝ヒンジ・腿twist・遷移を勝手に変更しない。
- texture: albedo SHAに紐付いた明示作者material_maps.pyプランのみ、既存1024pxアルベドを画素保持しAO/roughness/metallic/ORM候補。OpenCV境界診断を併用するが境界数を得点にしない。未指定なら診断のみ。Open Painterレイヤー、実ジオメトリCycles PBR、TripoSR、FreeMoCap等の既存独立CLIはこの版で自動起動しない。
## 出力と制限
cpu_pipeline.json は全実行/拒否/未実行理由、候補パスとSHA、quality_approved=false、automatic_source_edit=false。既存receipt.status=candidate_readyは診断処理成功であり、追加候補statusを別に読む。既存SERA_OSS_REQUIREDは診断の必須設定でありLOD等未指定を強制しない。元ハッシュ不一致は隔離。毎回新規出力、再実行時は新規制作ディレクトリ。最大420秒のworker実行枠。自動採用、モデル原本自動修復、ビューア承認、ゲームCI、画像生成は禁止。制作実行結果を台帳とナレッジに記録。
