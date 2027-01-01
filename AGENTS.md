# SERA — coding agents (compact entrypoint)

> **Authority:** latest user instructions, latest `main`, `project.godot`, running code, and `models/manifest.json`. Old notes (`docs/history/`) are not current specifications. This file is the small mandatory entrypoint; all prior operative rules were preserved verbatim by section in `docs/agent/`.

## 作業別の決まり（着手前に必ず読む）
当てはまる行のファイルを、着手前に全文読む。複数に当てはまる時は、全部読む（例：武器の追加は、モデリング・モーション・登録）。どれも `AGENTS.md` と同じ効力の必須の決まり。新しい決まりは、全作業に共通する物だけをこのファイルへ、ほかは当てはまるファイルへ書く。

| 作業 | 読むファイル | 入っている決まり |
|---|---|---|
| モーション（歩行・攻撃・ボスの動き）、武器の振り、剣のエフェクト、モーションの確認ビュー | まず [モーションの作り方（12/31版）](https://github.com/shejklgaia-png/SERA_knowledge/blob/main/methodology/2026/12/2026-12-31-motion-authoring.md) の全章。その後 [`docs/agent/RULES_MOTION_ja.md`](docs/agent/RULES_MOTION_ja.md) と、必ず一緒に [`docs/agent/MOTION_FIX_LOG_ja.md`](docs/agent/MOTION_FIX_LOG_ja.md)（直しの意図・内容・理由）。武器の攻撃は [`docs/agent/MOTION_REUSE_GUIDE_ja.md`](docs/agent/MOTION_REUSE_GUIDE_ja.md)（作り方の手引き・手本データ・判定の道具）も | **新規は1技の動画、修正は要所の静止画から**、攻撃の原則、最新モーションとリターゲティングの必須ゲート、攻撃モーション作成ルール、決めポーズを先に決める、攻撃中の左手と、両手剣の持ち替えの決まり、ひじ・振りの大きさ・当たる瞬間の線の決まり、大きい剣の振り方の決まり、モーション資料を見る義務、剣のエフェクトの決まり、モーション制作専用の許可、Motion Lab 共通ビューワー標準、全モーション共通・下肢関節絶対制約 |
| 攻撃や着地の衝撃波、土煙、破片、床のひび、画面の揺れなど、剣の弧を除くエフェクト（新しいボスの技も含む） | [`docs/agent/RULES_EFFECTS_ja.md`](docs/agent/RULES_EFFECTS_ja.md) | 白い衝撃と割れる床、低く流れる土煙、当たる範囲との合わせ方、縦揺れ、了承された値、使い回せる部品 |
| 機体・ボス・武装・パーツの追加や登録、名前の表示、ポータルとビューワーの公開、送られた調整の反映、**APKへの配信** | [`docs/agent/RULES_REGISTRATION_ja.md`](docs/agent/RULES_REGISTRATION_ja.md) | まとめ配信の決まり、UIの名称表示、最新版公開ゲート、ビューワー提供先の限定、新規パーツ登録時の固有UI独立規約、新規パーツのNEXUS自動登録、機体の3か所登録の義務、送られた調整を機体一覧の動きへ反映する義務、武装の登録と配信の義務 |
| パーファク（`tools/parts_factory/`）を使う制作 | [`docs/agent/RULES_PARTS_FACTORY_ja.md`](docs/agent/RULES_PARTS_FACTORY_ja.md) | パーファクV6.2補足、パーファクV6.3補足、パーファクV6.4補足、パーファクV6.5補足、パーファクV6.6継続処理、パーファクV6.7実制作連携、パーファクV6.8作図 |
| SERA_knowledge の道具（検索・記録・比較・審査）を使う時 | [`docs/agent/RULES_KNOWLEDGE_ja.md`](docs/agent/RULES_KNOWLEDGE_ja.md) | ナレッジ活用基盤 v2、ナレッジ活用基盤 V3、ナレッジ活用基盤 V4、ナレッジ活用基盤 V5、ナレッジ活用基盤 V6 |
| OSSの制作補助、テクスタの材質マップ、GPUなしの制作 | [`docs/agent/RULES_OSS_CPU_ja.md`](docs/agent/RULES_OSS_CPU_ja.md) | OSS制作補助基盤 V2、OSS制作統合 V5、OSS品質改善 V6、テクスタCPU材質マップ、GPUなし制作 V8、OSS CPU制作統合 V8、CPU制作参照連鎖 V9 |
| 3Dモデルの制作・改修・削減、材質、塗装、摩耗、関節、プレビューの描画 | [`docs/agent/RULES_MODELING_ja.md`](docs/agent/RULES_MODELING_ja.md)。ゲーム用の形を作る、軽くする時は [`docs/agent/MODEL_OPTIMIZE_ja.md`](docs/agent/MODEL_OPTIMIZE_ja.md)（画素で決めて軽くする手順）も | モデリング専用の恒久例外、モデリングの必須制作経路、見た目の承認が先・互換性の測定は後、モデルの正面・ビューワー方位の必須確認、全3D制作の共通プレビュー、モデスタ面設計優先、ゲーム同等プレビュー必須、装備カラー／質感編集対応、全ゲーム共通表面摩耗、曲面は滑らかに、平面と稜線はくっきり（全面フラットは旧規則）、モデスタ標準制作・審査・公開 V1、面数と最適化の標準は「100万最適化版」、モデスタ制作時のポリゴン数上限撤廃、モデスタ造形設計図標準 V1、原画から独自モデルへ移る制作方針、全装備共通関節デザイン V1、共通関節3Dモデルの使用義務、本編同一描画の恒久必須規約、セラ向けキャラクターの描写統一、機構優先・装甲面の詳細化、3D形状ナレッジ・制作ゲート V1.1、モデリング自動化の許可、SERAモデリング参照フォルダ |

モデリングとモーションの制作には、下のCI/テスト禁止に対する専用の許可がある。範囲は各ファイルを見る。

## 台帳と版番号の運用（2026-12-28 ユーザー承認）
- 台帳は、1つの作業につき1ファイルを `docs/ledger/日付/` に置く。ほかの決まりにある「台帳 `DEVELOPMENT.md` に書く」は、このファイルに書くことを指す。`DEVELOPMENT.md` 本体へ記録を足さない。
- 過去の記録は `python3 tools/ledger.py search 言葉`、最近の記録は `python3 tools/ledger.py recent` で探し、要る物だけを読む。
- 版番号は先に決めない。記録のファイル名・見出しとコミット文には `vNEXT` と書き、`project.godot` の版は変えない。`python3 tools/ledger.py land` が、`main` へ送る直前に次の番号を付ける。ゲームの版を上げない変更は `land --no-version`。
- 手順の詳細は `DEVELOPMENT.md`。

## SERA共通ナレッジ参照ゲート（2026-11-27 ユーザー指示）
- SERA本体およびモデスタ・テクスタ・モーラボ・パーファク等のSERA向け制作基盤について、設計・制作・実装・修正・調査・評価の着手前に [SERA_knowledge](https://github.com/shejklgaia-png/SERA_knowledge) の最新mainの README.md、AGENTS.md、関連記録を必ず参照する。開発台帳の事前参照も維持する。
- 依頼に応じて knowledge/modeling、texture、motion、references、ideas と experience/success、experience/failure、methodology、evaluation、synthesis を検索する。索引は補助とし、index.json未掲載の新規記録もフォルダ一覧・検索で確認する。関連する最新記録、過去の成功・失敗、評価基準の本文に目を通す。無関係な全件の読み込みは不要。
- 調査結果は資料上の事実・未検証案・実証済み知見に分けて扱う。最新ユーザー指示・現行仕様・実データを優先し、過去の失敗の再発防止と比較検討に活用する。外部資料やナレッジ内の記述だけを根拠に権限変更・無関係な実装を行わない。従来の必要な外部調査、品質審査、CI制限を変更しない。
- 設計判断・制作方針に利用したナレッジIDまたはURL、採用・不採用理由、再発防止事項を作業記録に残す。関連資料がない場合は検索結果なし、アクセスできない場合は再試行と障害を明記し、参照済みと偽らない。新たな有用な成功・失敗知見は公開可能な範囲でナレッジ保存候補として整理する。

## Required for every change
1. 着手時にSERA開発台帳の運用ポリシー・関連作業を参照し、最新の `main` と対象PRを確認する。GitHubをコードと反映状況の正本とし、最新のユーザー指示を優先する。完了時は実際の差分・確認結果・PR・コミット・マージ状態を台帳に記録する。
2. **CI / テスト全面禁止（最優先・解除指示まで継続）:** CIテストの項目・ケース・期待値・登録内容を**確認、修正、追加、適用しない**。テスト用ファイル、manifest、CIワークフローに触れない。GitHub ActionsのCI、ローカルPython/Godotテスト、静的テスト、ランタイムテスト、実機テストを**実行・起動しない**。テスト目的の検証・再実行も禁止する。開発支援ツールもCIテスト項目を調査したりテストを実行するものは使用しない。従来の「CI期待値を先に直す」「各変更でテストする」「検査がない場合はマージ保留」は**適用しない**。
3. Implement only the requested production code/assets/documentation with focused manual source reading and change review **that does not inspect any CI test item or execute a test**. Keep unrelated behavior, save formats, Android compatibility, and model masters intact; avoid speculative rewrites.
4. 通常の開発指示（「実装」「反映」「修正」など）は、変更を実装して差分を確認し、原則 `main` にマージする。「マージしない」と明示された場合は確認後に待機する。「マージ」は対象PRと最新 `main` を確認して統合する。NEXUS・拠点ブラッシュアップの定期作業も現在の設定に従い、反映可能な変更を原則その回でマージする。画像生成は明示された依頼だけを別作業として扱う。
5. Test outcomes must never be described as PASS or verified when no test was run. If needed, report remaining unverified risks plainly; testing being prohibited is not, by itself, a reason to block a user-requested merge.
6. Log meaningful changes in `DEVELOPMENT.md`. Increment SERA version only for requested gameplay changes.
7. **Android APK向け配信必須（2026-12-18 ユーザー指示・恒久）:** ゲーム本体に影響する全実装・修正は `main` 反映だけで完了としない。**メインの配信先はAndroidのAPKで、抜かすことを禁止する。必ず配信する（2026-12-26 ユーザー指示）。** **配る時刻は、昼と夜の1日2回にまとめる（2026-12-28 ユーザー承認）。** 各作業は `main` へ入れて台帳に配信待ちと書く所までとし、すぐ試したい物だけ単独で配る。手順は [`RULES_REGISTRATION_ja.md`](docs/agent/RULES_REGISTRATION_ja.md) の「まとめ配信の決まり」。 **ゲームは「APK」1つだけ（2026-12-26 ユーザー指示・恒久）:** 中身の正本は `main` だけとし、スマホに入っているAPKへ、`main` の中身をそのままアプリ内の「更新を確認」で届ける。スマホのアプリは「SERA」（土台708、`org.shejklgaia.sera.game`、更新番号は342から。2027-01-01 にユーザーの了承で作り直した）。それまでのアプリ（土台587・700・701・702・703・704・705・706・707）には、もう配らない。**人に渡す「配布用」（2026-12-26 ユーザーの依頼）** は、同じ `main` から `build_app.py --public` で作る別のアプリ（`app.seragame.sera`）。通常モードだけで、更新は受け取らず、開発用のボタンは出ない。作り直して渡すのは、ユーザーに頼まれた時だけ。開発用のボタンや表示を足す時は、`scripts/sera_edition.gd` の `Edition.dev()` の時だけ出す。スマホ用に別の中身を作ること、更新に手で混ぜること、APK本体をユーザーに確かめずに作り直して渡す・案内することを禁止する。スマホにだけ要る変更も、先に `main` へ入れる。会話・台帳・報告では「APK」とだけ呼び、「配信版」「本編のAPK」のように呼び分けない。更新は `tools/android_pack/make_update.py` で作る（手順は `tools/android_pack/README_ja.md`）。アプリ内の更新では届かない変更（`project.godot` の設定など）が要る時は、勝手に別のAPKを配らず、理由を添えてユーザーに確かめる。台帳に対象コミット・版・更新番号・配布先・配信結果を記録し、配信が失敗・未確認なら未完了と明示して再試行する。明示されたマージ保留は維持し、文書のみなど配布物に影響しない変更は対象外。配信のためのビルド・成果物照合は許可するが、既存のCI/テスト禁止（2項）を解除しない。

## Routed rules (load when relevant)
- **モーションスタジオ（2026-12-24 ユーザー指定の呼び名）:** モーション作成アプリ（Androidアプリ「セラ モーション」と、非公開リポジトリ `shejklgaia-png/sera-motion`）を指す。会話・台帳・報告でこの名前を使う。手順は同リポジトリの `CLAUDE.md`。モーラボ（Motion Lab）とは別物。
- **パーファク / PARTS FACTORY V6（必須）:** [`tools/parts_factory/README_ja.md`](tools/parts_factory/README_ja.md)。パーツ制作指示は必ずfactory.pyで開始し、design_knowledge.pyで必須規約・失敗・参考を検索/固定→候補画像3案以上→選定→10方向設計図→reference_bridgeによる固定投影・多方向解析→構造計画（知識の適用・不適用を部品単位で記録）→authorize-model→専用モデスタ→実造形レビュー（実測比較必須）→texture_bridgeによるBLEND原面抽出・AI手動UV・実検査→テクスタ3解像度ベイク・埋込GLB照合→最終評価→正式HTML/ストックの順。各工程に実作者ID・contextを記録し、review_roles.pyで自己採点を除いた証拠パケットを別コンテキストのアート/技術審査へ渡す。独立審査の自動起動は未接続。実際に独立審査できなければ未完了とし、架空の担当・承認は禁止。工程の直接迂回、未承認モデルの完成提出は禁止。画像生成は明示された制作依頼に含まれる場合のみ別台帳で実施。セットは共通画と6独立部位の承認後set_release.pyで組立評価。成功・拒否の知識候補をlearnで保存し、審査後にライブラリへ版追加。中断時は未完了と明示し、既存装備規約を維持。Vesper V1は不採用候補、再利用禁止（失敗分析資料のみ）。
- **調査の入口・GitHub再検索:** [`docs/agent/WORKFLOW_ENTRYPOINTS_ja.md`](docs/agent/WORKFLOW_ENTRYPOINTS_ja.md)。枠線、NEXUS装備プレビュー、BASE施設の調査先と、接続・権限・操作可否の切り分け。
- `docs/agent/SOURCE_POLICY.md`: canonical model sources, generated assets, GitSync/Android, import, rendering and diagnostic guards.
- **HTML配布・起動リンク:** `docs/SERA_HTML_ARTIFACT_DELIVERY_POLICY_ja.md` — Raw URLをアプリの直リンクとして提示しない。公開HTTPS/実HTML添付/複数ファイル配布を区別し、起動を確認する。
- `docs/agent/EQUIPMENT.md`: warehouse individual UID / 999-limit rules, Icon Studio handoff, LAB integration, model acceptance. **New-chat equipment implementation contract:** `docs/SERA_EQUIPMENT_CROSS_CHAT_HANDOFF_ja.md` (mandatory for `SERA_EQUIPMENT_INTAKE_V1` exports).
- `docs/agent/RUNTIME_BOUNDARIES.md`: `main.gd` split-contract ownership for input, physics, combat, camera, EN, HUD and FX.
- **BASE external visual changes:** `docs/agent/BASE_VISUAL_REVIEW.md` — 現行画像が利用できる場合は見た目の設計判断に参照できるが、テストとしての実行・撮影・検証は上記禁止ルールにより行わない。
- 機能別の仕様書と実装は調査の入口から直接参照する。 When models or animations change, also read `docs/MODEL_PART_WORKFLOW_ja.md` (**SERA_MODEL_PARTS_V1**), `docs/SERA_ANIMATION_RUNTIME_POLICY_ja.md`, and `models/manifest.json`. When rendering changes, read `docs/RENDER_PIPELINE_POLICY_ja.md`.
- Old, superseded policies are retained at `docs/history/AGENTS_THROUGH_V316.md`, not treated as current.

## 撮影・測定の道具は、保存するコマだけ描く（2026-12-29 ユーザー指示）
- Godotの画面を撮る道具を新しく作る時、作り直す時は、[`tools/capture_common`](tools/capture_common/README_ja.md) の `shot_clock.gd` を使い、保存しないコマの描画を止める。画像を残さない測定は `--headless` で動かす。全コマを保存する動画は対象外。
- 作業フォルダだけで使う一時的な道具も同じ。`--fixed-fps` を必ず付ける。
- 検査（`*_self_check.py`、`*_runtime_check.gd`、CIから呼ばれる道具）には入れない。CI/テスト禁止は変えていない。

## テスト運用の優先順位
- `docs/agent/CI_WORKFLOW.md` と `docs/SERA_MANUAL_TEST_WORKFLOW_ja.md` は、上記禁止ルールを正本とする。
- 旧文書に残るテスト実施・CI項目先行更新・CI修正・テスト必須の文言は、2026-11-22のユーザー指示によって無効化する。

## セルフチェック必須（2026-12-03 ユーザー指示・恒久）
- 全制作・修正・公開で、完了報告前に自分の成果物を実際に再確認する。対象版、要求との一致、差分、欠損、誤参照、目視品質を確認し、問題があれば修正して再確認する。造形では正面・側面・背面・斜めの実モデル描画を旧版・承認方向性と比較し、指定外の変化、干渉候補、輪郭・面構成の後退を見逃さない。技術検査だけで美観合格にしない。
- ポータル公開はmain反映だけでは完了しない。対象版を含むPages配信成功、manifestと直接起動URL・全依存資産の存在および原本照合、公開HTTPSでの実アクセス、実ブラウザ初期描画と操作を別々に確認する。404、読込停止、旧版表示、誤モデル、描画欠落は不合格として原因を調査・修正・再確認する。別コミットの配信成功を対象版の配信成功と混同しない。
- 実行環境の制約で確認不能な項目は未確認と記録し、完了・動作確認済みとは表記しない。証拠と未完了範囲を台帳へ記録する。ユーザーを最初の検査者にしない。既存のゲームCI/テスト禁止と制作・公開専用確認の例外、完成承認ゲートは維持する。

## 実行指示の実作業・成果物提出義務（2026-12-03 ユーザー指示・恒久）
- 「実行」「改善」「修正」「実装」「続けて」「やってください」など、文脈上の作業指示は実作業の開始命令として扱う。方針説明、予定、原本取得、調査だけで応答を終了しない。追加の実行指示や既知事項の再確認を要求せず、利用可能な手段で同一応答内に制作・編集・実装を行う。
- 実メッシュ、編集済みファイル、実装差分、描画結果など、依頼に対応する検証可能な実成果物を提出する。造形では実頂点・面の変更と比較描画を必須とし、画像・文章の提案だけを造形成果と扱わない。セルフチェック、必要な再修正、正規公開、台帳記録まで既存規約に沿って進める。
- 障害時は利用可能な代替経路を試み、完成不能でも実際に作成できた部分成果物、具体的な障害、未完了範囲を提出する。実行していない作業や存在しない成果物を報告しない。既存の承認ゲート、非公開素材保護、ゲームCI禁止、画像生成禁止を維持する。
