# OSS・CPU制作の決まり

ルートの `AGENTS.md` から、文面を変えずに移した現行の決まり。効力は `AGENTS.md` と同じ。「上の」「下記」で指す決まりがこのファイルに無い時は、`AGENTS.md` か `docs/agent/RULES_*.md` にある。

## OSS制作補助基盤 V2（2026-12-06）
- 制作前に `tools/oss_bridge.py catalog` および [OSS制作環境 V2](../../tools/OSS_PRODUCTION_V2_ja.md) を参照。対象の候補を選び、実行環境・ライセンス・版を確認する。未導入を実行済みとしない。
- `tools/texture_studio/xatlas_proposal.py` はパーファクの原本面handoff用の補助UV提案。既存手動面UV審査・原本保持・本編同一描画・関節制約を維持し、自動承認しない。既存ゲームCI・画像生成ルールは維持。


## OSS制作統合 V5（2026-12-06）
- [OSS制作統合V5](../../tools/OSS_PRODUCTION_V5_ja.md) の制作入口を利用する。レビュー済み独立Python環境を `SERA_OSS_PYTHON` で指定し、OSS sidecarの状態・入力SHA・実処理を確認する。環境が無い場合も既存制作を壊さず未実行を明示する。
- 数値診断・UV候補は実モデル目視・既存承認・四角面・関節制約の代替ではない。ゲームCI・画像生成禁止を維持する。


## OSS品質改善 V6（2026-12-06）
- [OSS品質改善V6](../../tools/OSS_QUALITY_V6_ja.md) に従い、制作診断後の quality_review.json とUV比較・採否・失敗理由を確認。数値候補と既存承認済み原本を区別し、実描画と手動審査を省略しない。


## テクスタCPU材質マップ（2026-12-07）
- Material Makerの実行不可時に追加PBRデータマップが必要なら [材質マップ制作](../../tools/texture_studio/MATERIAL_MAPS_ja.md) の明示入力方式を使用可能。アルベド原本、作者のマスク、既存承認を保持。Material Makerのノード評価や実AOベイクと混同しない。


## GPUなし制作 V8（2026-12-07 ユーザー指示）
- GPU環境を前提にしない。Create_Toolの docs/OSS_CPU_ONLY_ja.md、[CPU PBRベイク](../../tools/texture_studio/CPU_PBR_BAKE_ja.md) を優先。外部GPU契約・ユーザーPC接続・GPU依存モデル自動取得なし。一般OSS起動設定は明示CPU deviceが必須。制限付きOSSは専用CPU経路または既存制作へ迂回し、同等機能と偽らない。
- TripoSR CPUは三角面参考候補のみ。既存四角面正本、手動UV、機械関節、実Godot描画、目視審査、ゲームCI禁止を維持する。GPU用起動コードを通常制作に使わない。

## OSS CPU制作統合 V8
- [CPU制作統合V8](../../tools/OSS_CPU_PIPELINE_V8_ja.md) を利用し、既存制作入口の `cpu_pipeline.json` と候補SHA・未実行/拒否理由を確認する。候補生成・数値選択を正式承認と混同しない。必要な作者プランとレビュー済みCPU環境を明示し、GPU・自動原本編集・ゲームCI・画像生成なし。

## CPU制作参照連鎖 V9
- [CPU参照連鎖V9](../../tools/OSS_CPU_CHAIN_V9_ja.md) の明示入力を用いてTripoSR/Open Painter/FreeMoCap/Cycles/V4 UVの独立候補を既存制作へ接続する。chain_receipt.jsonと各原本SHAを照合。三角参照BLENDとヒンジ参考角を正式原本・承認済みアニメと混同しない。GPU、画像生成、ゲームCI、原本自動上書きなし。
