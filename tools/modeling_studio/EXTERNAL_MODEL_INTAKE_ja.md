# 外部3D素材の受入・加工 V1（Tripo等）
 
外部生成のGLBは完成装備ではなく隔離された形状素材とする。ユーザー承認済み原画・元ファイル・編集用OBJ/FBX（存在する場合）を非公開で保全。公開SERAへ素材を無断転送しない。Tripoを利用する場合は正背左右を同一姿勢・縮尺で準備し、Quadを選べる場合は指定する。GLBは三角化されるので元Quadの証明にはしない。
 
## 受入（実装V1）
Python環境に numpy / trimesh / scipy を用意し、リポジトリルートから実行する。Blenderなしで行えるのは読取・分析だけ。
 
```sh
python tools/modeling_studio/external_glb_intake.py input.glb /private/intake/report.json
python tools/modeling_studio/external_glb_intake.py input.glb /private/intake/assigned.json --assignment /private/intake/assignment.json
```
 
assignment.json は source_sha256 と groups（部品名からcomponent ID配列への対応）を含む。source SHAを固定し、全IDを重複なく割り当てる。報告は頂点、三角面、境界、非多様体、ゼロ面積、各頂点接続グループの元面ID・包絡を記録。元面IDは同じtrimesh版・取込条件の配列に限定し、Blenderの面番号と同一と仮定しない。V1は1メッシュノード限定。穴は開口部の場合もあるため一括で埋めない。接続グループは物理部品と等価ではない。
 
## 加工・審査（既存モデスタへ引継ぎ、未自動化）
1. 部位候補の割当と原画・多方向比較。部位をまたぐ接続グループは切断候補、独立機構と外装を区別。全身の向き・単位・左右と既存リグを照合。
2. 正規Blender制作経路で元形状を保持した分割・修復・Quad再構築。GLBの三角面からの無条件ペア化は禁止。原本保全、形状差・法線・境界・面構成をレビュー。パーファク承認ゲートを迂回しない。
3. R02正本 common_connector_v1/standard_pilot_r02_geometry.json を規格ID・版・ハッシュ付きで参照。首・肩・腰の規格寸法を維持、装甲側でfit。未整備規格は正式登録保留。旧関節の二重描画禁止。
4. armor / dark_mechanism / lens / emission の素材分離。元画像の色は推定として記録、flat法線・色変更・テクスタ仕様を守る。
5. 既存AP V4・リグ・可動域・接地・干渉に適合。元リグの生角度を異なる体型へ無条件転用しない。
6. 最新本編と共通のGodotネイティブ描画による確認、BLEND・GLB・品質証拠取得、形状承認。正式装備登録は別工程。未計測・未承認は blocked。
 
V1は受入CLIのみ。自動切断・修復、Quad再構築、R02嵌合、材質分離、リグ、正式プレビュー、登録は未実装/未実行。既存ゲーム、CI、既存モデルは変更しない。


## V2 分割・平面Quad候補
```sh
python tools/modeling_studio/external_mesh_plan.py input.glb assignment.json /private/plan.json
blender --background --factory-startup --python-exit-code 1 --python tools/modeling_studio/external_mesh_build.py -- input.glb /private/plan.json /private/new_output
```
V2は単一メッシュ・UV/頂点色なしの形状候補専用。原本SHAと面の全数対応を記録する。planは外部入力と同様に非公開保全し、信頼できる解析者が生成したものだけ使用する。X符号は解剖学的左右を意味しない。各部位は接続グループ単位の分離であり、融合形状の自動切断は未対応。元の頂点位置は維持する。
隣接三角面の法線差1度以下・平面誤差包絡対角長の1e-5以下・凸四角形・2面共有辺のみを結合候補にする。候補は原画照合で修正する。全Quad化とは区別する。Blender出力は split_exact / quad_candidate のBLEND・GLBと各部位の境界・面数・非多様体・ゼロ面積診断、出力SHA。既存ファイルを上書きしない。自動穴埋め・全体溶接・材質移植・関節嵌合・リグ・ネイティブ描画は未対応。GLBは三角化される。候補は正式登録不可。
制作専用Blender経路で実行する。ローカル解析だけを実モデル加工済みとしない。今回の試行では専用実行と実成果物は未取得。

## V3 局所修復と追加Quad候補
`external_mesh_repair.py` は検証済みV2 planとGLBを受け取り、Blenderで相対面向きを整える。共有2面辺の制約が矛盾する島は変更せず報告。最小反転数を選び、開放面の外向きは保証しない。追加結合は5度以下・包絡対角の1e-4以下の平面誤差・凸四角形に限定し、境界辺・非多様体辺と面由来の全数を保護する。非多様体・開口は座標IDを報告して局所再設計へ引き継ぐ。一括穴埋めや全体リメッシュは行わない。結果は別版のrepair_candidate.blend/glbとrepair_report.json。全Quad完成、修復完了、登録承認ではない。関連知見2026-11-27-12-modeling、2026-11-28-23-modeling、2026-12-02-07-modeling。

## V4 非多様体の局所シート分離候補・開放境界診断
検証済みV3 reportを原本・planのSHAと面由来で照合し、3面以上が共有する辺の反対向き面対を法線類似度で評価する。内積0.85以上かつ次点との差0.12以上（単一候補は差不要）の辺端点のみ、連結する面ファン別に頂点IDを分離する。元頂点位置・全ポリゴン・部位は維持し、非多様体辺が減らないか向きの不整合が増える部位は分離前に戻す。境界の閉ループ/分岐網・包絡・相対寸法を記録し、意図の推定で穴埋めしない。閉じた向き整合島は符号付き体積による向き補正候補とする（自己交差・入れ子・内面の正しさを保証しない）。分離で発生する同位置シームは修復済みの水密面と扱わない。出力 sheet_candidate.blend/glb と sheet_report.json は未承認。関連知見 2026-12-02-07-modeling。全面Quad再構築・R02適合は別工程。

## V5 低ポリQuad再構築候補
`external_mesh_retopo.py` はV4の原本・plan・元面対応を照合し、閉じた向き整合島（24面以上、三角面残存、正体積）のみにBlender 4.5 QuadriFlowを適用する。目標Quad数は元三角面換算の40%、全Quad・閉島数・Euler標数・正体積・3%以内の体積変化・三角面換算削減を要求。頂点/辺中点/面中心の双方向最近接誤差は島対角0.5%かつ全身対角0.1%以下、35度以上の稜線サンプルの双方向誤差も同値以内とする。これらは暫定制作閾値であり本編品質承認ではない。失敗・未適格島は元形状保持。開放部・非多様体を修復したとは扱わない。再構築島は元面集合と出力面範囲を対応させるが一対一の面対応はない。部品内の点接触だけの島は別頂点IDとなる。自動全Quad化を保証せず、形状/稜線誤差のサンプリングは厳密Hausdorff距離・自己交差・独立審査の代替ではない。出力retopo_candidate.blend/glb、retopo_report.json。登録blocked。参考: https://docs.blender.org/api/4.5/bpy.ops.object.html 、https://docs.blender.org/manual/ja/4.5/modeling/meshes/retopology.html 、https://docs.blender.org/api/4.4/mathutils.bvhtree.html 。

## V6 R02静止嵌合の確認候補
V5で採択島0の場合のみV4の実面由来を再照合し、Standard.bbmodelの身体20メッシュの全高（31 BB単位×0.065m=2.015m）を暫定全高にする。R02正本Git blob 35808b0ca8ce9bbb61e1a65856854f5de754b52c および標準骨格blob 183f134326a972bd3b510b21846aba46e5984623 を固定。首・左右符号の肩・腰の暫定接合平面を候補部品の包絡と接続部の中心から求め、R02の寸法を変えずに4組8メッシュ（480Quad）を配置する。解剖学的左右、接合面、装備倍率は未確定。表面BVH重複を部品ごとに計測するが、包含・貫通深度・隙間・可動域の証明ではない。旧関節は削除せず、重複表示は診断専用overlayに限り、コネクタ単体GLBも分離出力する。実際の置換、支持形状、可動適合、内部関節規格、全Quad化、ゲーム登録は別。R02以外の規格を創作しない。候補は未承認・非公開。

## V6.1 固定加工計画の独立検証
同一原本でも浮動小数点演算等によりQuadペアの選択が一致しない場合がある（低レベル原因は未確定）。入力ZIPのハッシュと封印済みplanを維持し、再計算した頂点・三角面・部位割当・原本統計と照合する。external_fixed_plan.py は固定planの全面一意対応、元面の向き、共有辺の2面性・逆向き、四角面の境界・法線角1度・平面性・凸性・面数を独立検証し、固定planをバイト一致でproduction_plan.jsonへ複製する。再計算planは別証拠に保持し、ペア差のある部位をreceiptへ記録する。原本/割当/固定plan不整合時は制作停止。V2〜V6は同一production_planを参照し、再計算候補に差し替えない。承認ゲートは維持。既存ゲームCIには触れない。

## V7 材質分離候補
V6の実BLENDハッシュ照合後に33メッシュ名・材質構成を検査。外装17をarmor候補、旧接続3をdark_mechanism候補、R02正本8は既存frame/steelを維持して機構役割を記録、残り5を未分類。元GLBは単一材質のためレンズ・発光面の根拠なし。空の役割は報告し創作しない。色と材質役割を分離、頂点・面・変換のハッシュを加工前後照合。既存関節の二重表示は診断用のまま。最終塗装・面単位分類・UV・本編登録・全Quad・嵌合承認は保留。参照知見2026-11-30-05-texture-manual-recolor / paint-runtime、H02材質キー。出力material_candidate.blend/glbとmaterial_report.json。

## V8 剛体ピボット階層候補
V7 BLEND・材質report・V6嵌合reportのSHAと33メッシュ指紋を照合。既存ゲームのNode3D型FKを参考に、骨盤→胴体→頭、左右符号の肩→上腕→肘→手首、股→膝→足首の17空ノードを作り、各メッシュを1つのピボットの子に固定。座標はV6 R02暫定接合面、既存関節候補のAABB中心、前腕/手・脛/足のAABB重複中心から得る。解剖学的左右と実ヒンジ軸は未承認。旧両側肩接続は胴、股/腰旧接続は骨盤に固定し、R02受け側/棒側を親/子に分けるが正式嵌合ではない。全ローカル頂点・面を保持しrest行列・全頂点の復元誤差を検査。各非rootピボットの5度X回転は剛体親子追従と非子孫不動だけを検査してrestに戻す診断で、膝ヒンジ・腿ねじり・可動域・既存モーション適合の承認ではない。出力rigid_candidate.blend/glb、rigid_report.json。ゲーム本体、AP、既存モーション、正式登録は変更なし。参照: 2026-12-01-08-modeling-manual-rigid-joints / 2026-11-30-manual-rigid-articulation-retarget。

## V9 頭部・胴体の構造化Quad再構築試作
V5の自動QuadriFlow採択0を踏まえ、V8は保全し別候補を制作。V4の原本面由来を照合し、頭部・胴体の最大面連結島だけを対象にする。元の面ペア化ではなく共有格子を持つ6面の構造化パッチ（8/12分割）を原本外表面へレイ投影。左右差が部品対角0.5%以内、中心X偏差0.1%以内かつ欠測なしの場合だけ左右対称化。欠測レイは面を省略して記録。四角面数、角度、辺長比、平面性、境界、非多様体、面方向、双方向表面サンプル誤差を測定する。暫定数値ゲートは最大表面差2%以下・10度未満角0・面の相対ワープ12%以下等。ゲート通過も正式採択ではない。外皮近似は凹部や開口を失う恐れがあり、頭部耳/タブ・バイザーの特徴線、機構、内部面、装甲分割を確定しない。原本対応のreference_shells.glbと独立候補structured_q8/q12.blend/glb、structured_report.jsonを出力。手作業の特徴線設計を完了したとは扱わない。正式交換なし。知見2026-12-02-07-modeling / 2026-12-03-02-modeling-manual-guarded-quad-remesh参照。
