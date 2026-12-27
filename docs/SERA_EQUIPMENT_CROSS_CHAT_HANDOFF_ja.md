# SERA — 新規チャットへ装備設定を引き継ぐ実装契約
<!-- SERA_EQUIPMENT_CHAT_HANDOFF_V1 / 2026-11-21 -->

## ユーザーが新規チャットで渡すもの
1. https://shejklgaia-png.github.io/-/ のアイリス等の装備設定フォームで設定し、EXPORT → **設定全文をコピー**する。
2. 新しいChatGPT会話で「次のSERA装備設定をGitHubのmainへ実装してください」と依頼し、`SERA_EQUIPMENT_INTAKE_V1`を先頭に含む全文を貼る。原本bbmodelやPNGの再アップロードは不要。
3. GitHubが接続されている場合、フォームの`handoff.repository`、`source.repository_path`、`source.sha256`、`equipment.blueprint_id`、`equipment.slot`を使って直接実装する。編集用の`selected[slot]`はモデル制作ID（A/B/C/D/K）であり、ゲーム内のセット装備ではない。

## エージェントが行う検査と変更の順番
- JSON形式`SERA_EQUIPMENT_INTAKE_V1` / `SERA_EQUIPMENT_CHAT_HANDOFF_V1`を解析する。`source.base_commit`はフォーム出力時の参考情報であり、常にGitHub `main`と実際の原本のsha256を照合してから進める。更新によるSHA変更があれば混ぜずに衝突を報告する。
- モデルはGitHub正本の`models/...`と、それに埋め込まれたテクスチャを使い、`models/manifest.json`や最終更新履歴を確認。英数字は制作識別のみ。NEXUSの全身ポーズ`NEXUS_pose`を勝手に変更しない。
- `equipment.blueprint_id` と `equipment.slot`を検証し、`scripts/sera_prototype_catalog.gd`、`sera_part_stats.gd`、LABO製作、必要素材、倉庫（各ハンガー999個上限）、NEXUSの独立した個別パーツ換装、UID・5追加効果・セーブに接続する。既存IDを別IDへ置換しない。
- `stats.absolute`、`stats.a_relative_percent`、`recipe`、`model.size_delta_percent`、`model.keep_aspect`を使い、表示サイズと戦闘値を具体的に検証する。未承認の`special_effects.description`または`unapproved_classifications`はそのまま暫定として記録し、合意なしに戦闘処理へ確定反映しない。入力にない数値・素材を推測追加しない。
- `render_preset_text`に`SERA_ICON_PRESET_V1`があればモデル原本・撮影設定を照合してGodot GL Compatibilityで撮影する。SERAの正式なアイコンは実際のモデル／材質／輪郭線から取得し、AI画像生成で代替しない。静止PNGは透明な原本として保存しても、ゲーム内表示は`scripts/sera_icon_background.gd`で **#111e28単色＋#55798Aブルーグレーの格子**を合成し、同じ背景をLABO/倉庫/NEXUSで表示する。
- フォームの`ICON`は単体、`FULL BODY`は`NEXUS_pose`、`STATS / FX`は小型単体＋特殊効果、`RECIPE`は必要素材、`ANALYSIS`はX横・Y縦、`EXPORT`は新規チャット引継ぎデータ。2本指のパン/ピンチは2接点の重心・間隔で計算し、接点数変更の瞬間に前回基準を破棄する。
- LABOの製作確認は実際のパーツを単体表示し、ドラッグで回転可能。ゲーム内で倉庫アイコンごとに3Dレンダラーを起動しない。確認UIが開く時に1個だけプレビューを用意し、閉じたら描画を停止する。
- `tools/sera_ci_manifest.txt`の静的/実Godotランタイム検証、Web版ビルド（WASM/PCK）、Android/実機での見え方を区別して検査し、PR経由でmainへ統合する。Github Raw HTML URLはブラウザ起動リンクとして使わない。公開リンクはPages URLを確認して案内する。

## 出力フィールドの見方
- `source.repository_path`: 原本の所在。ギャラリー用の生成画像ではない。
- `equipment.rig_set`: **互換性保持の制作用モデルID**（例: head:D）。同文字の別部位を一括装着する意図はない。
- `equipment.rig_selection`: 全身確認用の個別部位参照マップ。ゲーム内の装備品は別々のUIDで管理。
- `special_effects.approval_required`: 会話で仕様合意する必要がある場合にtrue。
- `handoff.background`: 見た目の正本とゲーム/ツール間の共通契約。
- `render_preset_text`: 撮影設定がユーザー確定でない場合は確定アイコンとして上書きしない。

## 関連
`docs/agent/EQUIPMENT.md`
`docs/SERA_EQUIPMENT_MODEL_LAB_INTAKE_ja.md`
`docs/SERA_HTML_ARTIFACT_DELIVERY_POLICY_ja.md`
`tools/equipment_intake/preview_runtime_check.gd`
`tools/equipment_intake/preview_tabs_contract_self_check.py`

## 2026-11-30 装備カタログ同期
Web版の選択肢・表示名・設計図ID・初期性能・出典は本編 `PROTOTYPES` と `PROFILES` から公開ビルド時に生成する。H05/head:E は `assets/grave_h05/mesh.json` と `mesh.bin`、`detail.png` の実ハッシュを出力し、H02の出典を流用しない。正式レシピ・特殊効果は別途承認。WASM/PCKとUIを同時に再公開し、旧Web版との混在を避ける。モデル追加時は設定サイトの公開更新も作業完了条件とする。

## R24-M2 胴体装着位置（2026-12-01）
- R24候補 T03/torso:C の model.preview_fit_percent（100〜200、既定143）、neck_depth_percent（−100〜300、既定120）、shoulder_offset_mm と waist_offset_mm を個別に保持し、EXPORT と icon preset の model_fit に含める。位置値は各軸 −100〜100 mm（1 mm刻み、既定0）。
- shoulder_offset_mm.x は片側の外向き移動量（左右対称）、y は上、z は前（−Z）。waist_offset_mm.x はモデル＋X、y は上、z は前。腰は脚の接続位置を固定して胴体・首・腕の組立位置を移動する。寸法はカメラ倍率・胴体倍率に依存しないリグ座標mm。首の埋まりと既存フラット描画は維持する。
- 本編統合時は同じ接続計算・オフセットを使用し、各姿勢の干渉を確認する。未確認のプレビューを本編反映済みとみなさない。

## BST-S01 R03 背面装着候補
- **2026-12-27 v738 で BST-S01（B03 / booster:C）はゲームから削除。以下は当時の記録。**
- B03/booster:C は正式ゲームカタログ未登録の設定候補。正本 `tools/modeling_studio/type_s_booster_r03.json` と実GLB `tools/equipment_intake/bst_s01_r03.glb` を照合する。初期性能は標準Aを100%とする編集用仮値で、ゲーム本体は変更しない。
- `model.booster_offset_mm` と `booster_size_percent` をEXPORTとアイコン設定で保持する。Chest/BOOSTER_A位置基準、非拡大mm、+X、+Y上、+Z入力は前(-Z)。範囲各軸±500mm（1mm刻み・数値直接入力可）。R03ネイティブ寸法を100%とする均一倍率。プレビュー確認は本編装着の確定を示さない。
- 既存後端の水色開口は排気口、推進FXは左右下面スラスターへ。FX、性能、レシピ、正式カラーリング・アイコン・実装着干渉はユーザー設定後に扱う。

## BST-S01 B03 本編登録（2026-12-01）
- **2026-12-27 v738 で BST-S01（B03 / booster:C）はゲームから削除。以下は当時の記録。**
- B03/booster:C を本編カタログに登録。R03正本とGLBのSHA-256は受付値と一致。Chest/BOOSTER_Aから(0,156,-68)mm、ネイティブ寸法172%均一。設定サイトと共通の実モデル・装着計算を使う。
- 性能は受領した絶対値を採用。recipe空のため既存の試作無料製作を維持。特殊効果・新規分類を追加しない。後端開口は排気口、標準推進FXは下面2箇所へ接続。正式PNG撮影と実描画・干渉・実機確認は未実施。

## 全身アタッチポイント（胴体設定 / 2026-12-01）
- FULL BODYで胴体を編集する場合、実装着リグの既存接続点を初期値として胴体・腰（下半身）・首・左右肩・背面・左右手の8点を提供する。R24/B03の登録済み位置補正は初期状態に含め、上書きしない。3Dラベル、点別選択、各軸±500mm/1mm、選択点/全点リセットを提供する。
- EXPORTの `model.attachment_points` とアイコン設定の `model_fit.attachment_points` は `SERA_TORSO_ATTACHMENTS_V1`、`torso_set`、`reference=native_equipped_mount_after_registered_fit`、`offsets_mm` を保持。値はカメラ倍率・パーツ倍率に依存しないリグ軸の追加オフセット（+Xモデル右、+Y上、+Z前=-Z）。0は実装着基準。胴体オフセットは上半身へ、左右腕は各側武器へ伝播、下半身は独立。両手武器の占有は既存規則に従う。
- 編集時は原本・骨格・ゲームセーブを変更せず、既存姿勢をサンプルした後に表示メッシュへ補正し、次姿勢前に復元する。位置のみのプレビューであり本編の関節・当たり判定・FXの移植は別途必要。ICONでは接続点ラベルと全身組立補正を適用しない。表示座標はサンプル姿勢での値。公開WASMとUIを同時更新し、旧版では機能を実装済みと表示しない。


## 既存装備一括変更 SERA_EQUIPMENT_BATCH_UPDATE_V1（2026-12-01）
- 正規Godot設定サイトの「既存・一括修正」は公開ビルド時の本編カタログに登録済みの装備のみを対象とする。検索・複数選択・共通数値の絶対値指定、個別編集→EXPORT→一括変更に追加、変更対象の除外、全件コピー・共有・JSON保存を提供。新規登録のV1出力は維持する。
- 受領時は format/version と handoff.repository/branch を検証し、updates の各 operation=update_existing の blueprint_id/slot/rig_set を最新mainのPROTOTYPESに照合する。重複ID、欠落、候補、原本SHA不一致、競合は報告し、曖昧な変更は適用しない。sourceの補助SHAも該当する正本と照合する。
- changes のキーは明示された項目のみ。equipment.name、stats.absolute.<key>、model.<key>、model.attachment_points.offsets_mm.<point>、recipe、special_effects、render_preset_text。未知のキーは拒否し、未記載項目・ID・UID・モデル原本・セーブ・分類を変更しない。数値・配列は現行プロファイルと before を照合し、after の型・単位・範囲を確認。防御率は0〜1、A=0の項目は絶対値を使用。特殊効果・分類は承認必須。
- before_kind=editor_initial_value は表示初期値であって本編の保存値とは限らない。before_kind=verify_main は未取得の既存値（before=null）であり、空の値を意味しない。これらは現行実装・受付記録を確認し、意図や衝突が判定できない場合は保留。レシピは明示置換時だけ、アイコンは撮影指定時だけ変更する。変更後のサイズ/接続計算・依存値を本編の既存規約に従い整合させる。
- 変更対象すべてを照合後、可能な変更を同一PRで実装し、競合・未承認・未確認は個別報告する。既存LABO・倉庫・NEXUS・セーブ経路を維持し、公開カタログと同期する。ゲームCI・テスト禁止を優先し、未実施の動作確認を成功扱いしない。


## 全パーツ共通アタッチポイント V2（2026-12-02、旧接続調整UIを置換）
- 編集対象の slot/variant/blueprint ごとに独立した `model.attachment_points`（SERA_PART_ATTACHMENTS_V2、version=2）を保持。胴体は8点、腕は左右肩、頭は首、脚は腰、ブースターは背面、武器は対応手。各軸±500mm、1mm刻み。0は現在の登録済み装着位置。旧首埋まり・肩腰・BST背面の専用調整UIは廃止し、既存登録値は変更不能の基準として維持する。サイズ調整は独立して維持。
- プレビューでは選択中の全パーツの補正を合算し、SERA_ASSEMBLY_ATTACHMENTS_V2でGodotへ渡す。胴体側・各パーツ側は加算し、胴体移動は上半身、腕移動はその手の武器へ伝播。両手武器の占有規則維持。単体アイコンには組立補正を適用しない。旧版WASMを最新UIと組み合わせない。
- EXPORT・アイコンの model_fit は編集対象の所有点だけを引き継ぐ。BATCHの model.attachment_points.offsets_mm.<point> は owner_slot/owner_variant/format を照合し、パーツごとの補正として扱う。他パーツの補正・旧登録基準を上書きしない。既存V1の胴体設定は胴体所有の補正として読み替え可能。本編への実装時は座標変換・可動・衝突・FXの接続を別途反映し、プレビューのみで本編反映済みとしない。

## 新規パーツ登録時の固有UI独立規約（2026-12-02 ユーザー指示・恒久）
- 新規パーツのポータル登録・ビューワー制作・正規装備設定では、他パーツ固有のUIをそのまま複製・使い回さない。対象の原本、部位、構造、可動機構、調整目的を確認し、そのパーツに必要な項目・操作・表示だけを個別に設計する。
- 共通デザイン規約、カメラ・回転・拡縮、汎用入力部品、陰影/枠線切替、共通モーションビューワー基盤、正規装備設定の共通契約は再利用可。ただし固有の可動軸・範囲・初期値・ラベル・設定値・プリセット・モデル参照・イベント処理を別パーツから継承しない。共通機能と対象固有の定義・状態を分離する。
- パーツID・原本版に対応する設定定義と保存キーを分離し、別パーツへの切替・新規登録・一括編集で他パーツ固有の状態やEXPORT項目が混入しない設計とする。アタッチポイントは全パーツ共通の接続調整方式を維持し、対象に存在する接続点だけを原本基準の初期値で表示する。別の接続調整項目を復活させない。
- 公開前に対象モデルとUI項目の対応、ラベル・可動軸・範囲・初期値・保存先・出力対象、不要項目の除去、既存パーツの非上書きをソース・差分で確認し、台帳へ記録する。対象固有の定義が未確定なら別パーツUIで代用せず未完了とする。
- 既存パーツのUI・設定・公開履歴は別指示なく一括変更しない。従来の公開・原本照合・共通モーション標準・CI/テスト禁止・画像生成禁止の規約は維持する。

## パーツ相対アタッチポイント V3（2026-12-02、V2の座標契約を置換）
- V2は接続点とパーツの移動が同方向・同量であり、点のパーツ相対位置が変わらなかった。V3では標準状態を「接続点編集（モデル固定）」とし、表示メッシュを補正移動せず、所有点のみパーツのローカル基準座標で動かす。0mmは登録済み装着基準。座標軸は所有リグフレームの+X右、+Y上、+Z前(-Z)、フィット後の寸法mm。モーション時は所有フレームに追従する。従来の固定接続補正値は基準として残す。
- EXPORTは SERA_PART_ATTACHMENTS_V3 / version=3 / reference=native_mount_relative_to_owner_frame_after_registered_fit / semantics=local_connector_not_mesh_translation。owner_slot/owner_variant/blueprint_id、offsets_mmを保存し、BATCHにも同形式を明示する。V1/V2はリグ座標の組立移動量であり、V3と符号・基準が異なるので自動変換・混用禁止。
- 組立確認は SERA_ASSEMBLY_ATTACHMENTS_V3、owner_offsets_mm（所有スロット別）、preview_mode=assembled。胴体の根本点は固定リグ基準に合わせて胴体を逆方向へ移動。子パーツは親移動量＋親ソケット変位−子プラグ変位で接続。胴体所有の武器接続点は旧契約を維持し手フレームを経由する。全身組立確認は表示メッシュだけで、既存リグ/FX/当たり判定/セーブを変更しない。正式ゲーム統合時は個々の原本と装着基準を照合し、V3を同じ符号・所有フレームで実装する。
- 接続点編集モードでモデルを移動させないこと、装着確認モードと別であることを恒久仕様とする。公開HTMLにAP V3とビルドSHAを表示し、UI/iframe URLに版を付け、Godot応答attachment_points_version=3 / attachment_live_version=2を要求する。旧公開版を最新と誤認しない。

## AP V3.3 接続点の確定（2026-12-02）
- 接続点は装備スロット・バリアント・点ごとに編集値と確定値を独立保持する。編集中のモデルは既に確定した全接続点に従って装着され、選択中の未確定マーカーだけが移動する。「接続点を確定」は選択点の編集値を確定し、親ソケット−子プラグの差分で組立を即時更新する。確定済みの他の点は維持する。取消は確定値に戻し、0へ戻す操作も確定するまで装着を変更しない。
- SERA_ASSEMBLY_ATTACHMENTS_V3のpreview_mode=confirmed、owner_offsets_mmは全装備の確定値、draft_offset_mmは選択点の未確定値、confirmed_revisionは反映照合用。応答で同一世代・所有者・確定revisionを照合する。Godot attachment_live_version=3を要求する。旧point/assembledモードは互換用のみ。公開版AP V3.3。
- SERA_PART_ATTACHMENTS_V3の出力形式は維持し、offsets_mmに確定値のみを格納する。一括変更に既に追加された装備は確定点の差分を更新する。確定は当該ブラウザセッション内の設定であり、ゲーム本編やGitHub原本の直接変更ではない。再読込を越える永続化は別途必要。

## AP V4 — 独立接続ノード（2026-12-02）
- V3.3実機H05の視点違い3枚でマーカー/モデルの整合性が疑わしい。Neck原点、Head基底、GraveHeadE、境界中心サイズ補正を混用していた。V4はプラグ・受側ソケットを別々のNode3Dとして装備メッシュのローカル座標に保持し、同一のフィット変換を適用。H05はGraveHeadE、Head Cは専用プロキシを使用、その他の固有点未定義部位は既存リグ装着点を暫定基準として明示。メッシュ近傍の代表ノードに固定し、原本を変更しない。
- 確定時は実際の親ソケットと子プラグの座標差を階層順で解き、モーションサンプルごとに再適用。適用後に両方の独立ノードから距離を計測し、error_mm、socket_mm、plug_mm、source_kindを報告。0.5mm超を成功と表示しない。球体とXYZ軸の実点を可視化、文字ラベルは補助。初期は静止NEXUS姿勢。回転/拡縮の親変換は共通。
- SERA_PART_ATTACHMENTS_V4 / version=4 / reference=fitted_model_connector_frame_v4 / semantics=independent_parent_socket_and_child_plug。V3とは原点が異なるため自動変換禁止。SERA_ASSEMBLY_ATTACHMENTS_V4は既存確定/未確定分離を継承し、rendererのattachment_points_version=4、attachment_live_version=4を照合する。保存済み本編データへの適用は別途、実モデル固有点の確定と骨格・判定・FXへの統合が必要。
- この版は位置合わせを行うプレビューであり、回転オフセットの編集や正式な本編骨格リターゲットは対象外。暫定ソケットの幾何学的適切性や実機描画は別途確認する。


## A03 / F1 MECHANICAL R31 両腕の新規登録候補
- 正本 `tools/modeling_studio/f1_mechanical_r31_bilateral.json`。A03 / arms:C は本編未登録候補で、共通装備設定の新規登録候補から専用受付を表示する。既存装備一覧・一括変更・実ゲームGodotリグの選択には混入させない。
- `?part=A03` は候補専用受付ルート。両腕の二重関節80°+64°、原本SHA256、肩AP V4確定値、性能・素材・特殊効果のV1 EXPORTを使用。候補ビューはWebGLのみ。正式なGodot全身装着・接続点照合・アイコン撮影・本編実装は未完了。共通サイトの公開ビルド後に入口が有効になる。


## A03 正規Godot受付直接統合
- A03/arms:C を本編カタログから独立した正規設定候補として公開データに追加し、暫定WebGL iframeルートを廃止。正本両腕JSONをGodotで直接メッシュ化し、実UpperArm骨へ接続、既存Forearm姿勢からヒンジ面の屈曲角を抽出して80:64へ分配。共通サイズ、AP V4、性能、素材、EXPORTを使用する。性能初期値は標準腕Aの編集用仮値。実機・武器手位置・他軸リターゲットは未検証。正式ゲーム登録はEXPORT後。
- 今後は新規パーツを既存正規設定に直接統合し、不要な専用暫定サイトや細分化PRを増やさない。公開サイトで実際に利用できることを確認して完了とする。CI禁止を維持し、配信確認不能は未確認と明示する。


## 外部候補データ配信 V1（2026-12-02）
- 共通Godot装備設定は起動時 `https://shejklgaia-png.github.io/Create_Tool/equipment-data/catalog.json` をno-storeで取得し、既存カタログを上書きしない新規候補のみ追加する。既存装備の一括変更には混ぜない。外部取得失敗時は既存装備を使用し、候補を取得できないことを表示する。
- `SERA_EQUIPMENT_EXTERNAL_CATALOG_V1` entries は設計図ID、slot、rig_set、name、正本path/commit、sha256、`asset=models/<sha256>.json`、`candidate=true`、`schema=SERA_MESH_CANDIDATE_V1`、初期profile、任意recipe、fitを持つ。モデル選択時だけ取得し、ブラウザとGodotの双方で原本SHA256を照合。原本のバイト列を変更しない。キャッシュはハッシュ単位、一覧はページ再読込時更新。
- fitはrootの原本node、実ゲームbone、attachment_key、正規直交basis列、position、ignore_nodes、hinges（root、driver_bone、driver_vector、max_deg、chainのnode/axis/ratio、比率総和1）から構成する。Godotは固体色の剛体メッシュ（3/4角面）を作り、共通AP V4と既存モーションへ接続。A03両腕を初期候補とする。任意スクリプトやシーンは読み込まない。最大100候補一覧、16ロード/セッション、1モデル最大1000部品/60000面/5MB原本（メッセージ上限6MB）。
- 初回は新しいGodot基盤の公開が必要。その後、対応形式の追加・形状、材質、可動比、性能、レシピ更新はCreate_Toolの公開データだけを変更する。新しい骨格、特殊シェーダー、テクスチャ、スキン、複雑なIK等は基盤更新が必要。武器の追従、非ヒンジ軸、実機描画・当たり判定は未検証。正式ゲーム実装・正式装備カタログは従来の手順で別途更新する。
- 公開時はSERA main正本を確定し、Create_Toolの `docs/equipment-data/models/<sha256>.json` に同じバイト列、`docs/equipment-data/catalog.json` に該当エントリを同じPRで追加/置換する。旧ハッシュファイルは公開済み受付との整合性のため保持。公開配信の確認はソースマージと区別。SERA CI禁止を維持する。


## 外部候補取得の障害復旧 V2
- Pagesカタログ取得に失敗した場合はGitHub正本、端末キャッシュ、内蔵の最小復旧一覧の順で使用する。指定ID未取得を黙って別パーツに置き換えない。内蔵一覧は復旧用であり、通常の追加は外部カタログのみ。モデル本体はPagesと正本のコミット固定URLの双方でSHA256確認して使用する。
- `intake-release.json` とヘッダーのUIコミット・取得元・エラー表示で公開版を判別する。旧Godot基盤は明示エラー。公開到達と描画を確認するまでは障害解消と扱わない。CI禁止は維持。


## A03 内蔵登録への復旧（2026-12-02）
外部候補V1/V2は現時点で正規受付の実行経路から停止し、資料・外部データは保全する。A03のみをビルド時の候補一覧と同梱原本JSONに追加し、従来のGodot受付で直接選択する。外部一覧通信・LOAD_CANDIDATEは不要。左右対称R31原本、二重関節144度、AP V4、共通性能・素材・EXPORTを維持し、正式本編の装備カタログは変更しない。公開版診断 intake-release.json の candidate_mode=bundled_a03 で区別する。新規基盤の再導入はA03の公開動作確認後に判断する。CI禁止を維持。実機・公開配信未確認は完了と扱わない。


## 公開停止の原因修正（2026-12-02）
公開専用run 46843560141で `Duplicate authoring variant: head/E` を確認。経済検証用のビットタラン仮装備HBT01/LBT01/WRBT01は、それぞれH05/L04/WR02の `proxy_blueprint` であり、正規設定サイトで別モデルとして扱わない。対象のslot・rig_set・source_model一致と非連鎖を確認し、仮装備だけを一覧生成から除外する。実際の独立モデルの重複は従来どおりエラー。本編カタログと検証専用装備は変更しない。A03の内蔵登録方式は維持。公開処理の実結果を確認するまで復旧済みとは扱わない。


## A03肩座標とプレビュー拡大
- Z-up前方-YのF1原本とY-up前方-Zの正規リグは、正規回転で変換すると左右ラベルが入れ替わるため、左右原本を対応する反対側ゲーム骨へ割り当てる。原本の鏡像や面順序は変更せず、負スケールを用いない。肩固定ソケットは上腕ローカル回転を相殺し、肩可動ピボットで元の上腕方向を復元する。既存APのroot名はゲーム側R/Lを維持。肘80+64度を保持。実機描画、接続面の干渉、武器との接続は未検証。
- 縦画面の全身プレビュー行76%、単体最大95dvh、PC上限1200px。画面の物理幅と操作欄を残す範囲で正方形を大きくする。添付画像の窓面積約3倍を目標にし、カメラ倍率・装備倍率は変更しない。


## Tポーズと左右接続点対称化（2026-12-02）
- 全身モーションに `T_POSE` を追加。正規SeraRigのbind_positions/rotations/scalesを復元した静止姿勢。再生・進行位置・ループを無効にし、通常NEXUSの腕クリアランス補正を適用しない。装備換装と確定APは維持。
- 腕部編集中は腕側プラグ、胴体編集中は胴体側肩ソケットの左右独立オフセットを対象に、選択点のXを反転、Y/Zを同値コピーする。編集中に対称化すると左右仮値を連動し、左右一括確定/取消が可能。確定時のみ装着・EXPORT・既存一括変更へ反映。既存AP V4形式と確定値の保存仕様は変更しない。両方の仮点はGodot上で表示する。基準フレーム自体に非対称があるモデルでは鏡像の絶対位置までは保証しないため、Tポーズと接続誤差で確認する。ゲーム本編の姿勢は変更しない。


## AP操作座標の追加変更
- 全APの操作軸と3D軸ガイドをワールド（rig座標、カメラ変換除外、X右/Y上/Z前）に統一。入力は各基準からのワールド移動量、実際のワールド点を別途表示。Godotが実接続フレームの原点・基底を報告し、UIはワールド値をAP V4のローカル保存値へ逆変換する。基底未取得時に推測で書き込まない。ローカル±500mm制限維持。左右対称化はワールド絶対位置をX=0で鏡像化し、各側の異なるフレームに逆変換。基準姿勢中の対称化を推奨。確定後の装着移動やアニメーションによる点移動は既存AP仕様に従う。


## AP V4 本編共通化：T03左右肩（2026-12-02）
- `scripts/sera_attachment_fit.gd` を登録済みAPの正本・mm→Godot座標変換・親ソケット−子プラグの共通計算とする。公開カタログは正本から `registered_attachment_mm` を生成し、初期値・BATCH beforeも登録値を使う。0への編集は明示変更。UID・装備選択・セーブは変更しない。
- T03/torso:C は従来の105%サイズ・首・腰・左右対称基準を保持し、各肩の実フィット済みソケット位置を原点、肩関節と上腕bind基底を軸とする安定したフレーム（`r24_shoulder_socket_v1`）。上腕の動作やカメラを座標軸の再定義に使わない。左右の登録値はL=(58,-97,10)、R=(-34,-126,-7)mm。実肩階層を移動して武器・手の子ノードを追従させ、アニメーション再サンプル前に復元する。設定サイトは同じコントローラへ確定値を渡し、追加の表示補正は残差のみ。未確定値はマーカーだけ。
- 旧V4は選択姿勢と最寄りメッシュに依存した基底で、受領EXPORTに元基底がないため旧画面の完全再現は証明できない。今回の数値を新しい安定フレームへそのまま適用し、旧画面との見え方は再確認対象。新規EXPORTは frame_revision を保持する。T03以外の骨格マウントの登録・回転・当たり判定・実機は未検証。旧V3の自動変換は行わない。ゲームCI/テスト禁止。


## AP V4 native mount adapter (2026-12-02)
- `scripts/sera_attachment_runtime.gd` is the shared position-only mount adapter for gameplay and confirmed V4 preview. Native frames use fitted rig mounts rather than nearest mesh witnesses; frame_revision is native_mount_v1 (T03 retains its registered R24 shoulder frame). Old mesh-frame values cannot be assumed equivalent; retain before/source checks and request confirmation for old exports with unknown frames.
- Seven slots / eight points: torso moves its branch, legs move thigh branches and waist-only armour without moving the waist root, head moves Neck, arms move Shoulder, booster moves its root with FX, ordinary weapons move the hand's weapon subtree. Torso-owned hand offsets retain existing contract. Restore local positions before animation and capture uncorrected transitions. Zero offsets preserve authored placement. No new registered numeric values; T03 values remain unchanged.
- Katana direct weapon offsets and candidate-only models need individual binding review; absent native bindings are not a successful match. Native mounts are not model-authored connector geometry. Non-default size normalization, actual hitboxes, foot grounding and motion contact accuracy require device review; collision volumes are not redesigned. No game CI or tests run.


## AP編集中の最前面表示
選択中のAP球・XYZガイド・名称、および左右対称化の編集中両点を深度遮蔽なしの前面描画とする。非編集点と相手側の参照ソケットは通常深度表示を維持。選択解除時に描画属性を戻す。実接続点・ワールド座標・確定値を移動させない。実機表示は別途確認。

## Katana dual mount (2026-12-02)
- `weapon_r/K` keeps the single existing AP key and uses `katana_dual_mount_v1`. The same registered local-mm parent/plug offsets are evaluated independently in each authored mount frame: right Hand_R / Katana_r_nukimi, left Forearm_L / Katana_l (including Katana_r_saya). These are local component values, not identical world-space shifts. Left hand weapon remains reserved; torso weapon_r socket values apply to both Katana mounts. No new numeric settings, IDs or animation tracks.
- Apply both roots regardless of visibility. Right blade segment already uses katana_drawn_bone.to_global, so direct attachment translation reaches the existing blade contact calculation. Preview reports the currently visible state's frame and offers Melee_katana / Melee_katana2. The 3/24-second visibility boundary and original weapon occupancy stay unchanged. Unrecognized hierarchy is not adjusted or reported as fitted.
- A03 remains candidate-only; F1 roots are children of UpperArm and inherit common shoulder movement, but its independent size and production registration are not changed here. Exact contact/visual results, foot grounding and Pages deployment require separate verification. No game tests or CI run.


## T03/A03 肩ソケットの可動連結
- T03の実肩ソケット（Shoulder_Girdle子）の姿勢を各モーションサンプルで取得し、A03固定リングをその実回転に追従。A03の肩軸を一括回転させず、原本のXピッチ・Yスイング・Z軸回転へ分解する。肘は従来80+64度。A03側APは内側リング端面（原本±137mm）を用い、T03の既存登録肩位置・V4値は維持する。共通AP処理はT03可動→A03肩機構→実プラグ計測→接続補正の順。候補専用adapterは設定プレビューのみ、本編登録は変更しない。Tポーズ、静止、移動、攻撃等に同じ順序を適用。可動限界・装甲干渉・武器握り位置・実機は未検証。従来A03腕側の編集値は新しい実プラグ基準で再確認する。


## 編集パーツ非依存のサイズ保持
- 全身プレビューは全装備のslot/variantごとのサイズと縦横比を同時送信する（assembly_sizes）。編集中の値と非編集中の保存済みドラフト/初期値を同じ関数で解決。選択だけでは寸法を変えない。
- 一般モデルは標準Aとの寸法合わせを基準bind姿勢で全選択部位に適用し、メッシュのローカル変換として保持。T03/A03/BST-S01は専用フィットの倍率を使用。全身のカメラ枠も同じ装備・サイズ・姿勢種別なら編集対象変更で再計算しない。単体アイコンの撮影倍率は従来の個別処理。既存モデル正本・ゲーム保存値は変更しない。基準Aへの統一に伴い旧非編集時の見え方から変化し得る。非均一拡縮の接続・干渉と実機確認は別途必要。


## プレビュー窓と平行移動（2026-12-02）
- スマホ縦全身のプレビュー行を76%から65%へ、窓幅は88vwを上限とし、低い画面は58%にする。単体窓85dvh。モデル倍率・カメラ初期倍率は変更しない。
- プレビューの平行移動は±0.7の固定制限を撤廃し、2本指ドラッグおよび数値入力・プリセットの有限値を制限なしに受け付ける。画面外への移動も許容し、カメラ初期化で戻す。ピンチ拡縮・回転の既存制限は維持。実機動作は別途確認。


## A03 F1 MECHANICAL R31 本編登録（2026-12-02）
- A03/arms:C、原本 tools/modeling_studio/f1_mechanical_r31_bilateral.json SHA-256 312830c8ab7c49bc60aa11dccf7317b7996e087d172d57dbac486643fc069309（263要素、全造形面四角）。120%均一、AP V4 左(38,0,0) / 右(-38,0,0)mm、既存の親ソケット−子プラグ演算を利用。肩ソケット連動と肘80+64度を共有アダプタで維持。原本、既存ID・UID・保存形式は変更しない。
- 性能は標準Aと同じ受領絶対値。guard_reactionは未承認のため独自分類なし、既存標準フォールバック。recipe=[]、新規素材・特殊効果を追加しない。経済検証モードの専用レシピは未設定。撮影プリセットを保全したが正式PNGの撮影は未実施。武器握り位置、手首・指連動、実描画・干渉・実機、Pages公開は未確認。ゲームCI・テストは実行しない。

## 2026-12-02 装備受付の即時自動保存
- 正規装備設定サイトの入力変更を同一オリジン・ブラウザの localStorage（SERA_EQUIPMENT_INTAKE_AUTOSAVE_V1）へ即時保存。パーツ単位の基本情報、性能、分類、サイズ、素材、特殊効果、確定APと未確定AP、左右対称化、アイコン撮影カメラ、既存一括変更を復元する。現在の装備構成・編集対象・タブ・共通カメラも保持。URLの明示パーツ指定を優先する。
- 原本パス・ハッシュ・APフレーム・登録基準・性能基準が変わった旧版設定は自動適用せず保留。保存失敗・別タブの競合を表示し、既存保存の無断上書きを防ぐ。接続点の未確定値は装着・EXPORTへ反映しない。自動保存はサイトの編集データであり、GitHub原本・ゲーム本編・正式登録を自動変更しない。端末間同期は対象外。CI・テスト禁止、実機・公開配信は別途確認。
