# GRAVE R13 — 本編頭部装備受入（履歴・実装記録）
ユーザー承認 2026-11-30、台帳 6b300157-392f-40fe-8745-224eeaec39b0。承認済み形状 V64A-L3-Q08、T5-R13 の見た目を維持する。新しい意匠・色・性能・特殊効果は創作しない。

## 保存した実データ
approved_preview.json は Create_Tool の承認時コミット d5a1251f242fdac494e952a33c00619001b4d9cf の10ファイルの内容と Git blob SHA を含む。再取得可能なプレビュー原本。形状59部品・描画2990三角。既存Q08作者面のメタデータは1135四角面と720三角面を含む。現行の四角面限定規約を満たす編集原本ではなく、三角面をそのまま新しい制作原本として採用しない。
`python tools/texture_studio/grave_q08/r13_intake/restore_approved_preview.py /path/to/new/output`
復元時に各blob、圧縮/展開テクスチャ、UVのハッシュを照合する。実行は未実施。R4までのマップとR13の表面処理を保全したが、R13の全効果を正式UVへベイクした成果物ではない。

## 本編への接続予定（未実装）
- 空きID H05、head:E を候補とする。現行カタログ H01〜H04 を保持。性能は独立値未承認。既存標準頭部Aの値を暫定参照する場合も独自性能と称さない。レシピは未確定。
- モデスタの正式編集原本を整備し、輪郭・面法線・首接続をR13承認版と照合。既存Waist/Torso/Chest/Neck/Head配下へ接続、既存ボーン・アニメーションは変更しない。
- テクスタ正規UVにR13の陰影極性、顎下暗色帯、締結部、0〜5摩耗を反映。中性色ディテール、部位/素材ID、粗さ・金属度・発光、摩耗・色変更を分離。既存共通摩耗V1は1〜5のため0の扱いをGRAVEで明示して整合させる。
- 承認済み形状・材質で正式GLBまたは現行読込器に適合するモデルを作成。原本同梱Icon Studioを先行提供。既存共通撮影プリセットから正式アイコンを取得。
- 原本・Android埋め込み・SeraRig装備ローダ・カタログ・LABO製作・倉庫UID/5追加性能・NEXUS・セーブまで同一PRで接続。カタログだけのダミー登録禁止。
- 関連規約: docs/MODEL_PART_WORKFLOW_ja.md、docs/SERA_EQUIPMENT_MODEL_LAB_INTAKE_ja.md、docs/SERA_ICON_STUDIO_HANDOFF_POLICY_ja.md、docs/EQUIPMENT_PAINT_CONTRACT_ja.md、docs/SERA_SURFACE_WEAR_CONTRACT_ja.md。CI・画像生成禁止。

## 今回の制約
GitHub connectorはソースを取得・保存可能。コンテナでGitHub DNS解決不可、Blender/Godot実行ファイルなし。正式制作・Icon Studio・本編反映を確認済みとしない。ゲーム実行ファイル、装備カタログ、既存原本を変更していない。ナレッジ2026-11-30-16-texture-manual-fixed-step-reliefとR13承認台帳を引き継ぐ。

## 2026-11-30 制作経路の復旧
- 専用モデスタ制作PR #1540（https://github.com/shejklgaia-png/-/pull/1540）を開始。入力commit ca3215530aa3d8a7b61585ba2c06b22fe0327df3。
- 承認R13の59部品・2990描画三角を同じ平面内で各3四角へ細分割し、共有辺の中点を共有する編集原本候補（8970四角面）。元頂点と部品変換を保持し、輪郭を意図的に変更しない。法線再構築・実レンダーは制作成果物で確認する必要がある。
- 高密度編集原本はAndroidに直接採用しない。承認済み軽量2990三角描画参照、既存UV、R13表面処理はapproved_preview.jsonで保持。編集原本とランタイム派生メッシュを別管理する。
- 制作run 46383507167 の起動を確認（queued）。BLEND/GLB・実画像・正式UVは未取得。PR1539は引き続きdraft、ゲーム側登録は未実施。専用制作PRをmainへマージしない。

## 2026-11-30 実制作結果とR13 UV転写
- 初回run 46383507167 / artifact 15360460031を取得、8方向の実Blenderレンダーを目視。右頬内部CheekCarrier_Rの極小退化面1件を発見。
- vertex 22を0.05mm移動し再制作（851a3eeca507c789fbc5aebb49eb06c5d5d994ba、run 46384211897 / artifact 15359992580）。実BLEND/GLB・全8方向画像・報告を回収し、全review.json記載ファイルのSHA256一致。59部品、設計8970四角、描画17940三角、非多様体辺0、ゼロ面積面0。Godot 4.7.2の隔離GLB import 59メッシュ・17940三角。修正後contact sheet目視、承認形状の印象を維持。内部干渉と実機は別途。高密度原本を本編に採用しない。
- bake_approved_r13.cjsは承認R13の実表面計算を固定UVへ転写する専用テクスタ拡張候補。元の軽量2990三角UVを用い、線・陰影、材質、ボルト、0〜5の摩耗を分離、512/1024/2048で出力する。元の非量子化テクスチャそのものの復元ではない。制作PR1540の限定review_bundle経路から起動（26d5e58e19a2e428bd016f21d04852058e98c2eb、run 46385029431）。結果・実描画・細面UV・摩耗材質応答・ゲーム用GLBの適用は未確認。PR1539 draft維持。

## R13 転写失敗・修正記録
- run 46385029431 はモデル生成・隔離Godot読込まで成功したが、転写の Prepare review bundle で degenerate UV 253 により停止。実ログ job 141733100272。
- 承認原本のUV2990三角を解析し、面積ゼロの唯一のUVは triangle 253 / CheekCarrier_R local triangle 25 / vertices 21,22,12 と特定。前工程で0.05mmの微修正を行った箇所と一致。原UVの3頂点は共線。
- 43×43のアトラスで未占有候補を検索。cell (12,3) の中央を使用、他の2989面と修正島中心±0.0095のAABB交差なしを確認。修正UVは専用出力runtime_uv.f32へ保存し、承認版原UVは塗装のサンプル取得用に保持。元のアーカイブは不変。
- 軽量ランタイム用 runtime_geometry.json は2990描画三角、部品ID、材質、頂点/法線/UVを保持。右頬内部のvertex22のみ承認済み制作修正と一致させ、修正面の法線を再計算。転写レポートに元と派生UVのSHA、修正箇所を記録する。
- 本編用コード commit 229442b5c4697e1ef93ba55a4342c820789144bb、専用制作 head 7820d6b13ea71f7e1fb43f1b088422e4f4ccd65f、再制作 run 46387438861。結果未取得。実ゲーム用GLB/材質・アイコン・装備登録未完了。
- 再発防止: 原本メッシュの微修正時は関連するUV面積と対応表を確認し、退化UVを見逃さない。元UVと派生UVを明確に区別し、不要な全展開は避ける。ローカルraw GitHub再取得はDNS解決不能、専用制作経路を使用。

## 修正後の実転写成果物・軽量GLB
- run 46387438861 success、artifact 15360764065 (7,856,631 bytes) を取得。ZIP 58件 CRC正常、3解像度×10枚全30マップとruntime geometry/UVの報告SHA256一致。
- UV面積ゼロ0、実形状最小三角面積 6.2499975e-7 m²。解像度512/1024/2048の中心サンプルなし三角面数は178/9/5、重複候補19/43/181。2048を品質基準とし、残る微細5面の扱いと実見え方は未承認。重複候補は共有辺も含む。
- runtime_geometry.json SHA256 e9ebc38b00e93936d0b0f70f1564aa57a2548462ad062e535320be83ca15c00e、runtime_uv.f32 SHA256 a0c32c272a291821433837d0a3c5e6959d3b3cedfac096bd4d0f95d4867d4a84。
- build_runtime_glb.pyを実取得した転写データに対してローカル実行し、GRAVE_H05_R13.glb (1,036,312 bytes、SHA256 c5093be5d65a94a12993eb53f678f6801b37d14da1be0a7314031f86af910273)、59メッシュ・2990三角、winding調整0を生成。これは新規造形ではなく実成果物の形式変換。復元コマンド: python build_runtime_glb.py <artifact展開先>/r13_texture_transfer GRAVE_H05_R13.glb
- 確認用GLBは整備済み0の標準色を埋め込む。独立色変更・経年摩耗・HP損傷のシェーダー統合には別マップを用いる。GLB本体はローカル出力でGitHubの本編アセットにはまだ転送していない。Godot実読込は編集原本のみ確認済み、軽量版は未確認。正式アイコン、装備接続、mainマージ未完。ゲームCI・画像生成なし。

## 2026-11-30 本編接続・Godot実撮影
- 実転写データから頂点・法線・UVを32-byte float配列化。assets/grave_h05 の10ファイルをSHA照合して945fa3174da916e17fb303fa6ac24b22f08127fbへ登録。確認用GLBの焼付色ではなく、中性色ディテールと独立マップを使用。59部品・2990三角。
- d140491565e8a0f026e3fdb0831d712cb2dee90a: H05/HEAD Eを既存Headへ接続。標準頭部と同じ高さ0.39m、ボーン不変。塗装保存・粗さ/金属度・ボルト保護・経年0〜5/HP損傷独立。性能はA相当、製作は既存暫定無料経路（独自レシピ未指定）。Androidバイナリ/JSON export対象。
- 専用撮影PR1543 run 46405548905 job 141802812870: Godot 4.7.2 GL Compatibilityで59 mesh、NEXUS_pose、既存共通プリセットの512/82/96px全3PNG実撮影成功。来歴付与が旧bbmodel限定パス検証で停止したためpartial artifact 15372150456を回収。512px実画像目視、全3PNGの透過・寸法・CRCを確認、元IDATを変えず来歴を補完。H05限定のパス/ID/ハッシュ検証を追加。撮影終了時の既存outline teardown警告も記録（ゲーム内影響未確認）。再撮影不要。
- 2048px転写の中心サンプルなし5微細面、UV重複候補181、Android実機の性能/戦闘/換装・経年変化のUIは未検証。正式レシピ/固有性能/新規経年UIは未指定。ゲームCI・テスト・画像生成は実施しない。
