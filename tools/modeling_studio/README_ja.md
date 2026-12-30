# SERA Modeling Studio（モデスタ） V1

ChatGPTが設計データを編集して機械形状を制作するオフラインCLI。Godotのゲーム実行時には使わない。既存のBlockbench正本、アニメーション、CI設定は変更しない。Blender 4.5 LTSのインストール済み環境を想定する。

## モデリングの必須制作経路（2026-11-25 ユーザー指示）
- SERAの新規3Dモデル制作・造形改修・設定画準拠モデル制作は、GitHub Actions上のモデスタ（`tools/modeling_studio/`、`.github/workflows/modeling_studio_render.yml`）とBlenderを標準かつ必須の制作経路とする。開始時に最新の制作手順と対象設計を確認する。
- ローカルPython等は設定画の解析・マスク作成・数値計算・設計データ作成・成果物の検査などの補助に使用できるが、Blender未導入を理由にローカル直接メッシュ生成へ独断で置き換えない。
- 専用Actionsを実行し、BLEND/GLB・実レンダリング画像・検査報告を取得して評価し、必要な修正を反復する。設計コードのマージのみでモデル制作完了としない。成果物の未取得・未評価・未確認事項を明示する。
- 接続障害・配布元障害・実行不可の場合は、再検索・再試行・復旧を優先し、原因と対処・再発予防を台帳に記録する。代替制作経路の使用はユーザーの明示許可を得る。
- 既存ゲームの無関係なCI・テスト禁止およびAI画像生成禁止は維持する。ゲーム内統合時は既存階層、アニメーション、描画方式との互換性を確認し、モデル制作完了とゲーム内反映完了を区別する。


## 恒久制作規則：第一段階はパーツ単位のシルエット造形（2026-11-30）

- ナレッジ・台帳・制作記録の事前参照後、**最初の造形工程をパーツ単位のシルエット造形とする**。人体・機械・装甲を含む新規造形と形状再設計に適用する。
- 設定画を部品単位に分解し、各部品の利用可能な正面・側面・背面等の輪郭を手動トレースまたは抽出する。対応点・スケール・厚み・主要構造線を明示し、観測できない箇所は推定と区別する。参照図不足時も部品別の設計輪郭を先に定義する。
- 輪郭を拘束として頂点・面を生成し、独立した部品の投影輪郭を参照と重ねて確認する。幅・高さ・奥行きの数値や汎用プリミティブだけを設定したものをシルエット造形済みと呼ばない。断面積層も、輪郭との対応が明示される場合に限り利用できる。
- 第一段階の確認後に完成図を参照して部品配置・接続し、実レンダーを多方向から目視確認、AIによる頂点・面・配置の手動修正、再確認を行う。細部・材質は外形確定後。数値スコアは目視承認の代替にしない。
- 部品別輪郭・対応点・投影比較の証拠と未確認項目を制作記録に残す。第一段階が未完了なら、組み立て済みモデルでも工程完了としない。既存の制作経路・公開ポータル・CI制限を維持する。

## 制作

リポジトリルートから実行。出力先は既存ファイルの破壊を防ぐため、新規ディレクトリを指定する（Godotプロジェクト外を推奨）。

```sh
blender --background --factory-startup --python-exit-code 1 --python tools/modeling_studio/build.py -- tools/modeling_studio/example.json /tmp/sera-model-v1
```

2026-11-25のユーザー指示により、モデリングに必要な制作・実行・専用Actions・検査・反復改善を許可する。無関係なゲームCI・テストは禁止のまま。V1の実際の生成・レンダリング結果はまだ未確認。

## 入力

- format: SERA_MODELING_STUDIO_V1
- materials: 名前→rgb（線形RGB 0〜1）、metallic、roughness
- parts: 名前が一意なノードの配列。親は子より先に定義する。
- shape: pivot / box / prism / loft / cylinder / tube / mesh
- box: size、prism: profile（XY座標の輪郭）、depth、loft: rings（対応点順のXYZ断面列）、cylinder: radius/depth/sides、tube: path/radius/sides、mesh: vertices/faces（0始まり）
- 各部品: material、location、rotation_deg、parent、bevel、bevel_segments、weighted_normals、uv、cuts
- cuts: 部品ローカル座標の切削形状。operation は DIFFERENCE（既定）/ UNION / INTERSECT。
- 単位はm、Z上、正面-Y。GLBはY上へ変換。既存Godotモデルに接続する前に軸・原点・名前を確認する。
- loftの断面は同じ頂点数で対応順をそろえ、自己交差させない。tubeは急な折返し・過大半径を避ける。
- UVは部品単位のSmart Projectによる初期値。テクスタへの受け渡し・全体アトラス・ピクセル精度は未実装。

## 出力

model.blend（編集元）、model.glb（ゲーム向け形状・階層、アニメーションなし）、mesh_report.json（頂点、三角形、非多様体辺、ゼロ面積、符号付き体積の情報）、8方向の透過PNG、complete.json（すべての生成工程終了時に出力）。途中で失敗した出力ディレクトリは成功扱いしない。レポートは制作情報であり、テスト結果や貫通検査の代わりではない。

## ChatGPTの制作手順

1. 設定画と既存モデルの原点・可動部を参照し、主要比率を決定する。
2. JSONで主要形状を設計する。細部より輪郭・空洞・主要面を優先。
3. 制作環境でCLIを実行し、8方向画像を取得する。正投影・同一スケールで比較。設定画の視点が異なる場合は別途合わせる。
4. 比率・断面・部位位置を修正し、新しい出力先で再生成する。
5. 形状が確定してから面取り・細部・材質を追加。出力レポートを参照し、必要なら形状やセグメント数を調整する。
6. GLBは既存ゲームの原本やモデルを自動置換しない。ゲームへの統合は別作業。

## 未実装

ChatGPT側での画像回収の実証、設定画の自動輪郭抽出・IoU比較、CAD連携、テクスタ等との自動連携、LOD・ノーマルマップベイク、アニメーション移植、既存モデル更新。V1はこれらに先立つ制作基盤。

## 技術資料

- Blender 4.5 LTS CLI: https://docs.blender.org/manual/en/4.5/advanced/command_line/arguments.html
- glTF API: https://docs.blender.org/api/current/bpy.ops.export_scene.html

## GitHub Actions制作経路 V2

- `.github/workflows/modeling_studio_render.yml` はモデル制作専用。手動実行または同一リポジトリの feat/modeling-studio-* / modeling/* ブランチの関連PRだけで実行。既存CIは変更しない。
- Blender 4.5.3を公式配布元から取得し、配布チェックサム照合後、CPUで8方向描画。初回PRではexample.json、別設計は手動入力で指定する。
- Artifactsの sera-modeling-review にBLEND、GLB、8画像、contact_sheet.jpg、review.json、元設計を保存。失敗時はpartialの可能性がある。画像合格を自動判定しない。
- ChatGPTはPRのhead SHAから該当制作runのみを探し、run IDでartifact一覧を取得し、ZIPをダウンロードする。実ファイルが取得できたときのみ画像確認済みとする。コネクタのZIP取得後の展開・画像認識は実行結果で確かめる。

## V3 設定画比較

独立した正投影の設定画を透過PNG（mode: alpha）または白前景・黒背景の分離済みマスク（mode: white）にし、同じディレクトリにJSONマニフェストを置く。写真・透視図・角度不明画像はこの方式で評価しない。自動背景分離は未対応。

```json
{"format":"SERA_REFERENCE_REVIEW_V1","views":{"front":{"mask":"front_mask.png","mode":"alpha","projection":"orthographic","alignment":"bbox","landmarks":{"indicator_center":[384,380]}}}}
```

数値は形式説明用であり実設定画の測定値ではない。design側の landmarks は名前ごとに node と local XYZを記述する。固定比較では同じ画角・位置・画像寸法の画像を使う。bbox比較は平行移動・等方拡縮を除いて比較するため絶対寸法の評価ではない。赤＝不足、青＝過剰、白＝一致。誤差は参照bbox対角長で正規化。特徴点の可視性は設定画側で判断して登録する。

Actions手動起動時に reference_manifest を指定するか、成果物を展開して `python tools/modeling_studio/reference_review.py <render_dir> <manifest.json> <new_output_dir>` を実行する。Pillowが必要。projections.json に全方向の投影座標が含まれる。自動合否判定なし。実設定画を入手するまでは再現性未評価。

## V4 背景分離・撮影条件調整

- 既存のalpha/whiteに加え、mode: uniform_background と background_tolerance（既定20）を使用可能。画像四辺がほぼ均一の場合のみ境界連結した近似色領域を除去する。内部の同色ディテールは保持する。複雑な背景、接地影、輪郭に触れる同色部位には手動マスクを使用する。抽出結果のPNGを出力し、目視確認必須とする。
- 設計JSONの review_cameras に8方向の既存名をキーとして、direction（対象からカメラへのXYZ方向）、target（注視点XYZ）、ortho_scale（正投影幅）、roll_degrees を個別指定できる。省略時は従来値。projections.jsonに撮影位置・回転・注視点を保存する。カメラはまだ自動推定しない。
- 公式配布のHTTP 403対策として公式ミラーを予備経路とし、各経路でSHA256を照合する。Blender導入前に比較演算の独立チェックを行う。既存ゲームCIは変更しない。

## V5 カメラ推定・部品干渉候補

- design JSONの camera_fits に既存ビュー名をキーとして {"projection":"orthographic","resolution":768,"landmarks":{"点名":[x,y], ...}} を指定する。既存 landmarks の対応する3D座標を使う。最低4点かつ非共面、同じ正方形画像寸法が必要。手動カメラ指定と同じビューには併用不可。SVDで正投影の向き・倍率・画面内移動を推定し camera_fit.json に残差を保存。奥行き位置は正投影から決まらない。透視図、誤対応、平面点、隠れた点には注意。自動特徴点認識や合否判定ではない。
- interference.json は静止姿勢で世界座標AABBとBlender BVHによる表面交差候補、AABB包含候補を記録する。接触と貫通を厳密に区別しない。自己交差、可動範囲、貫通体積は未評価。intentional_overlaps に {"parts":["部品A","部品B"],"reason":"理由"} を指定すると意図的な接合として区別し、候補自体は削除しない。
- 専用Actionsで既知カメラの投影再現・平面点の拒否・交差/包含/離隔ケースを独立確認する。
- API: https://docs.blender.org/api/current/mathutils.bvhtree.html

## V6 可動範囲・軽量化・Godot検査

- motion_sweeps: [{"node":"hinge","axis":[0,0,1],"degrees":[-45,45],"samples":7}] のように明示したpivotのローカル軸で離散姿勢を検査する。元の姿勢に復帰する。複数関節の同時運動・連続衝突・正確な貫通体積は未対応。
- lod: {"shaft":{"ratio":0.6,"max_bounds_error":0.03}} のように選択した部品だけDecimate Collapseを適用した別GLBを生成。三角形削減、境界箱の変化、非多様体・ゼロ面積・UV層数を確認し不適合部品を元に戻す。元BLEND/GLBは保持。輪郭・UV・陰影の品質は別途目視確認が必要。自動LOD切替は行わない。
- 専用ActionsでGodot 4.7.2の独立プロジェクトを使い、GLTFDocumentで元GLBと軽量版GLBの読み込み・シーン生成・メッシュ/三角形/階層情報を記録する。ゲーム本体の描画やAndroid性能を保証するものではない。
- 成果物: motion_review.json、lod_report.json、model_lod.glb（LOD指定時）、godot_import.json。

## V7 現行CRATEの比較基準

専用Actionsのcrate_baselineを有効化、またはmodeling/crate-baseline-*のPRを作成すると、現行のscripts/sera_crate_model.gdを独立Godotにコピーしcreate_model()を実行、材質・階層を含むGLBへ書き出す。Blenderへ読み込み、元三角形数と一致することを確認し、編集用BLENDと8方向画像、一覧画像、メッシュ情報、ソースコミット/ブロブをcrate_baselineフォルダに保存する。Blenderレビュー用にZ軸180度回転するが、元のGodot出力GLBは変更しない。既存ゲームのモデル・モーション・シェーダーは変更しない。ゲームの枠線や実機描画、設定画一致はこの基準画像では保証しない。材質バッチのメッシュは独立した機械部品とは限らず、法線分割を含む非多様体数の評価には注意する。

## CRATE 比率候補 V1

modeling/crate-baseline-proportion-*のPRでは現行モデルの基準BLENDから独立した候補を作り、頭/胴/履帯/腕（手を含む）の各グループを三面図に合わせて幅・高さ・奥行きと位置を調整する。既存ノード名・親子関係・三角形数を保持するが、グループ変形により関節位置と倍率が変わるため既存アニメーションへの接続は未保証。比較用BLEND/GLB/8方向画像/一覧/変換情報をcrate_candidateに出力する。設定画はユーザーのライブラリにある2026-11-25 JSTの三面図を使用。簡易投影による候補IoU推定は実レンダリングの評価値ではない。ゲーム本体には反映しない。

## CRATE 局所造形候補 V2

最新三面図に合わせ、V1比率に加えてバイザー・アンテナ・胸部・背面カートリッジ・履帯・爪・腕装甲の局所形状を調整する。元GDScriptは変更せず、厳密な23個の文字列アンカーで検査用コピーを生成し、別GLB/BLEND/8方向画像に出力。V1も同時に生成する。V2のGLBはゲームの前方-Zへ戻す。以前の簡易IoU推定は引き継がない。
5関節の各4姿勢をBlender BVHで検査し、ニュートラルにない部位間交差候補を記録。Godot 4.7.2で実候補GLBを読込、ピボット階層・回転と復元・三角形数の一致を検査する。非等方スケールとWristPivotの名前変化は記録し、ゲームのモーション互換性や接触/貫通の合否は別途判断する。現行モデル・ゲームCIは変更しない。
参考: https://docs.blender.org/manual/en/5.1/modeling/modifiers/generate/bevel.html / https://docs.godotengine.org/en/stable/tutorials/3d/using_transforms.html / https://docs.godotengine.org/en/latest/classes/class_gltfdocument.html

## 候補間の実レンダリング比較

現行CRATEと比率候補・局所造形候補を同じ制作runで出力した場合、review_bundle.pyは各8方向の透過レンダリングをアルファ128で二値化し、bbox等方正規化後のIoU・不足/過剰画素・縦横比と重ね合わせ画像を candidate_comparison/ に生成する。赤は現行のみ、青は候補のみ、白は共通。comparison.json に方向別数値、平均、最も差が大きい方向を記録。候補は同名のカメラ方向を前提とする。これは現行からの変化量であり、設定画への一致度や改善の合否ではない。絶対寸法・位置・材質・可動互換は別途確認する。成果物ハッシュは1MiBずつ読み込んで計算する。比較画像もreview.jsonのハッシュ対象とする。
参考: https://pillow.readthedocs.io/en/stable/reference/ImageChops.html / https://docs.blender.org/manual/en/4.5/render/cameras.html

## 多方向輪郭・構造線先行モデリング V1
shape: wireframe を部品に指定。wireframe_example.json が動作確認用の合成四面図座標例（クレート実設定画ではない）。既存shapeと混用可。
- wireframe.views: front/back/right/left の origin_px（部品ローカル原点の画像座標）、px_per_m、任意の正の weight。画像Yは下向き、水平軸は正面+X・背面-X・右+Y・左-Y。単位m。部品ローカルの正投影で校正し、回転・透視のある資料は事前に補正する。
- wireframe.points: 対応する頂点IDごとに観測できるビュー名と[x,y]ピクセル座標を記述。幅と奥行きを拘束する最低2方向が必要。背面や左面のない三面図でも可。隠れた点は推測値と実観測を混同しない。
- 加重最小二乗でXYZを復元し各観測への再投影誤差が max_error_px（既定3）を超えれば拒否。対応点の自動認識はしない。
- strips: [{rings:[[頂点ID...],[頂点ID...]],cap_start:true,cap_end:true}]。同一対応順の閉ループを接続。faces に明示面を追加可能。lines に外周・装甲境界などの連続頂点IDを指定し、実エッジとして存在することを確認。閉じた2面共有エッジ、重複面・潰れ辺を検査し、Blenderで辺のみのメッシュから面を生成、法線再計算、面取り・UV・既存レンダリングへ接続。
- wireframe_guides.obj は仕上げ前のワールド座標線のみ、wireframe_guides.json は部品ローカルXYZ、各方向の観測・再投影・誤差、辺・面を記録。両方を成果物ハッシュに追加。OBJの線はGLB本体に混入しない。
- 自動輪郭抽出・対応点同定・凹部推定・自己交差の完全検出・画像GUIは未実装。実設定画への再現性は別途測定する。輪郭だけでは凹部が決定できないため内部構造線を明示する。
参考: https://docs.blender.org/manual/en/4.5/modeling/meshes/editing/edge/bridge_edge_loops.html / https://homepages.inf.ed.ac.uk/rbf/CVonline/LOCAL_COPIES/MANESSIS/liter/node7.html

## 輪郭線先行 V2：平面拘束・矛盾管理・投影確認
- planes: [{"axis":"z","points":["a","b","c"]}] で指定頂点が共有する軸座標を加重最小二乗で同時に解く。複数グループの推移的共有に対応。任意方向の平面ではない。fixed: {"a":{"y":0.12}} で隠れ点などの明示設計値を拘束する。観測不足を無断で補完しない。
- ビューごとに weight と max_error_px を設定。低信頼ビューの重みを下げられるが観測残差は別々に記録・上限検査。固定値・共有平面の矛盾を拒否し、xyzごとの由来を記録する。
- 各面のNewell法による代表平面からの最大ずれをm単位で記録し、max_face_warp_m を指定した場合は超過面を拒否する。任意の曲面や自己交差の完全検出ではない。
- silhouettes: {"front":{"outline":[[u,v],...],"min_iou":0.97}} に外周ポリゴンを独立に入力。仕上げ前の投影面の和集合を共通座標でラスタ比較し、輪郭IoU・不足/過剰画素・目標達成状態を記録。目標未達は診断であり自動修正・合格ではない。
- wireframe_projection/ に各部品・方向の線重ね合わせ画像とreport.jsonを出力。シアンは復元線、橙は観測点同士の接続、マゼンタは点残差、白/赤/青は投影輪郭の一致/不足/過剰。隠れ線消去・透視補正・実レンダリング評価とは別。すべて成果物ハッシュに追加。
- wireframe_example.json は意図的に3pxの設定画矛盾と隠れ頂点を持つ合成資料。クレート設定画・ゲーム本体には未適用。
参考: https://docs.scipy.org/doc/scipy/reference/generated/scipy.optimize.lsq_linear.html / https://docs.blender.org/manual/en/4.5/modeling/meshes/structure.html

## 汎用ハードサーフェス制作パイプライン V1（2026-11-25）
正式方針: 部品分解→外周/内部構造線の意味付け→部品別レシピ→正投影・斜め投影→段階評価→局所修正。クレート限定にしない。
- hard_surface.level (1..5) で比率・基本装甲・凹凸/関節・細部・材質/発光の段階を指定。各partのlevelで登場段階、refinementsの段階別辞書で既存部品の形状/面取り/切り抜き/材質等を更新。名前・親・関節階層は固定。省略したランドマークを用いるカメラfitは拒否。motion_sweepsは段階別の入力が必要。
- role と method で部品構造と造形方法を明示。outline=wireframe、section=loft、solid=box、extrusion=prism、joint=cylinder、revolution=revolve（非ゼロ半径の閉断面）、variable_section=sweep（pathとsectionsの楕円半径ペア）、repeat=repeat_path（xy/yzの閉じた折線を等弧長間隔でブロック配置）、explicit=mesh、fixed_tube=tube、pivot=pivot。既存shapeと共存。履帯の角部干渉は別途確認。
- lines のkind: silhouette/panel_boundary/chamfer/recess/circular/curve/scratch/pattern/shadow/unknown。処理先の記録（形状、分割、面取り、切削、回転体、掃引、テクスチャ、無視、要確認）。自動意味認識・線からの直接造形・傷のテクスチャベイクではない。
- reference_lines.py image.png mask.png output_directory は OpenCV の輪郭抽出・近似、Canny/Houghで候補線を出す独立CLI。別途 opencv-python-headless が必要。マスクは独立作成の前景二値画像、内部線はunknownとする。斜め図の透視補正・遮蔽・意味分類・多方向対応は人またはChatGPTが明示する。
- dimension_fit はboxのx/y/z・cylinderのdiameter/depthだけに適用できる局所パラメータ調整。target_mとbounds_mを指定し、許容範囲内で最も近い値を採用、前後誤差を記録。実レンダリング最適化ではない。
- part_targets: 部品名→ビュー→{resolution,bounds_px,min_iou}。実Blender仕上げ済みメッシュの各頂点を実レンダリングカメラで投影、矩形IoU・各辺誤差・修正優先順位を出す。遮蔽前の全頂点範囲で、シルエットや線・材質一致率とは区別。45度方向にはfront_3qを使い、review_cameras / camera_fitsで視点を固定・推定する。独立した参照目標と同じ姿勢・投影が必要。
- hard_surface_plan.json / compiled_design.json / hard_surface_review.json を成果物に追加。hard_surface_example.jsonは合成の機械部品組立例、クレートではない。外周25・内部線25・配置20・斜め20・材質10の総合評価は独立した各評価が揃うまで算出しない。品質/可動/負荷の採否は別途。
- 未実装: 自動部品分割・線の意味認識・多方向対応付け・輪郭/構造線/材質の自動反復最適化・実機負荷計測。既存LOD・メッシュ/関節検査と連携し、未計測項目を合格扱いしない。
参考: https://studio.blender.org/tools/pipeline-overview/asset-creation/modeling / https://docs.opencv.org/4.x/df/d0d/tutorial_find_contours.html / https://docs.scipy.org/doc/scipy/reference/generated/scipy.optimize.least_squares.html

## 設定画解析 V1：部品領域と構造線候補
- OpenCV 4.12.0.88 のオフラインCLI: python structure_analysis.py image.png mask.png output_directory --clusters 8 --min-area 40
- 画像は1方向にクロップした資料、maskは独立前景マスク(128以上を前景)。bilateralFilterとLabの色クラスタリング、連結成分で領域候補を抽出。小領域は無断統合せず未割当に記録。labels.png は16bitの領域IDマップ、regions.png は目視用。実部品の確定ではない。
- 隣接領域グラフを4近傍から作り、接触画素数・平均Lab色差を記録。マスク外周/穴、円形候補、Canny/Hough線分の両側に異なる領域がある割合と境界強度で装甲境界候補を抽出。その他はunknown。信頼度は根拠指標であり正解確率ではない。影や塗装境界も候補になり得る。凹凸・関節・影・傷の意味は自動確定しない。
- structure.json / labels.png / regions.png / structures.png / internal_edges.png を出力。全候補geometry_approved=false、実部品IDや意味は未確定。
- structure_handoff.py structure.json selection.json design.json output.json は {view:"front",lines:[{id:"segment_0",part:"Armor",kind:"panel_boundary",approved:true,reason:"..." }]} の明示レビューを検査し、hard_surface.linesに転記可能な配列を別ファイルへ出力。元設計やメッシュを自動変更しない。既存の手入力設計も継続可。
- modeling/structure-analysis-* の専用制作では合成機械モデルの実Blender正面・右・背面・斜め画像とα由来マスクから解析し、成果物ハッシュに追加。実設定画の部品分割精度や分類精度は独立正解ラベルで別途確認が必要。ゲーム本体・CIは変更しない。
参考: https://docs.opencv.org/4.x/d2/dbd/tutorial_distance_transform.html / https://scikit-image.org/docs/stable/auto_examples/segmentation/plot_rag_merge.html

## 設定画解析 V2：過剰分割抑制・円楕円弧・正解ラベル評価
- structure_analysis_v2.py image.png mask.png v1_directory output_directory でV1の候補を保持したまま比較可能。4近傍接触が6px以上、境界Lab差9以下、統合グループ全体の色度範囲12以下、明度範囲48以下の候補のみ弱い境界から統合。円形領域候補は保護。数値は初期経験則であり一般的な部品判定閾値ではない。未割当画素は埋めない。
- Cannyエッジ輪郭をfitEllipseで近似し、正規化半径誤差、軸比、実エッジ2px以内の支持率で候補を絞る。支持率48%以上で候補、85%以上かつ軸比85%以上で円、85%以上で楕円、それ以外は円弧候補。支持のない線は出力せず、支持された連続線分だけ保持。中心・径・角度は推定値。遮蔽や影・傷由来の誤認識は残り得る。
- structure_metrics.py output_directory は既知の3部品ラベルと照明勾配を持つ合成評価図でV1/V2を比較。任意の独立16bitラベルマップは structure_metrics.py evaluation.json --truth truth.png --prediction labels.png で評価。ペア適合率（誤統合）、ペア再現率（過分割・未割当）、F1、部品別best IoU、背景誤検出を出力。best IoUは1対1対応ではない。実設定画の正解ラベルは別途必要。
- 専用制作経路で正面/右/背面/斜めの実Blender画像についてV1/V2を同一入力で比較し、合成正解ラベル評価も成果物に含める。全候補は未承認のまま。V2も明示レビューhandoffに対応。ゲームモデルは変更しない。
参考: https://docs.opencv.org/4.x/d3/dc0/group__imgproc__shape.html / https://scikit-image.org/docs/stable/auto_examples/segmentation/plot_metrics.html

## 設定画解析 V3：実モデル部品IDと保護付き閾値探索
- part_id_review.py は保存済みmodel.blendの実メッシュからBVHを構築し、projections.jsonの正投影カメラの各画素中心光線で最前面オブジェクトIDを求める。正面・右・背面・斜めの独立正解マスクとID対応表を出力。アンチエイリアスや透過は再現せず、メッシュ単位を正解とする。
- structure_calibration.py は実レンダリングのαマスクとIDマスクのIoUが0.97以上であることを確認。正面・右のみでV2既定値を含む17候補を探索し、適合率・部品IoU・F1の悪化許容範囲を制限して選択。背面と斜めは選択後に評価。結果は同一モデル内の別視点であり別モデルへの汎化評価ではない。
- 選択値・全候補の比較・V1/V2/候補の実モデル評価・ID画像・領域画像・曲線候補を出力。V1円候補を保持するが機械的意味は未承認。ホールドアウト悪化時はV2既定値維持と記録。既定値は自動変更しない。反復構造の認識は未実装。
- modeling/structure-analysis-v3-* の専用制作経路で実行し、既存成果物ハッシュに含める。Android実機負荷・クレート設定画への適用は別途。
参考: https://docs.blender.org/api/current/mathutils.bvhtree.html / https://scikit-image.org/docs/stable/auto_examples/segmentation/plot_metrics.html

## V4：反復構造候補・デザイン意図優先
- 設定画は正解CADではない。明示仕様・機能、識別特徴、意図、立体の見栄え・機構整合を優先し、寸法や図面間の一致は参考とする。見えない箇所は作者判断で補完し、その根拠を記録する。厳密図面の再提出を前提にしない。
- repeat_recognition.py はV3の候補領域から色・サイズ・面積・中心点間隔の近い3個以上の連続直線列を抽出。離れた領域も同じ機構の候補にできる。元のマップは保持し、別の仮グループマップを作る。空白を埋めず、重複グループは除外する。曲線・不規則な繰返し・透視・遮蔽・意味認識は未解決。
- repeat_review.py は実メッシュIDに対する各部品best IoUの悪化（1ポイント超）とペア適合率/F1悪化を検査。全方向の保護条件と少なくとも一方向の部品平均IoU改善を満たした場合のみレビュー候補とする。真値は候補生成に使用しない。V3既定値や形状は自動変更しない。
- box/cylinderの既存dimension_fitに任意のobservationsを指定可能。target_mを造形意図としてreason、intent_weight、tolerance_mを記述し、各参考値はsource/value_m/weight(0..1)/任意tolerance_mで指定。明示bounds_mは厳守。Huber損失で外れた参考値の影響を制限し、意図の二次損失と合算した凸目的を二分法で解く。各観測の残差と外れ値フラグ、意図の根拠、目的値を記録。従来設定は動作不変。
- modeling/structure-analysis-v4-* の専用制作でV3の実モデル評価に反復候補の比較と合成矛盾寸法のコンパイル評価を追加する。審美的完成度や意図の自動推定を数値で保証する機能ではない。独立モデル、実設定画、曲線反復、多方向対応は次段階。
参考: https://docs.opencv.org/3.4.6/d9/d61/tutorial_py_morphological_ops.html / https://docs.scipy.org/doc/scipy/reference/generated/scipy.special.huber.html

## V5：多方向部品対応・曲線反復候補
- multiview_parts.py: 校正済み正投影の2カメラの視線に直交する共有軸へ領域画素を投影し、位置区間、色度、明度、見かけ面積を柔らかい手掛かりとして候補を比較する。相互最良・次点との余裕・コスト上限を満たす場合のみ強い候補。平行/対向視点はこの方法の直接比較対象外。同じ視点内の重複や複数方向で支持されない連鎖を拒否する。欠落視点を残す。中心点の光線最小二乗は概算位置仮説であり真の対応頂点ではない。実設定画のカメラ校正や視点間の姿勢差は別途推定が必要。
- curved_repeats.py: 色、面積、サイズが近い領域について近似等間隔で緩やかに曲がる4個以上の列を候補化。折返し・ジグザグを抑制し、端点間隔と接線方向、累積回転から閉ループ候補を区別する。128領域・32要素の上限。真の履帯曲線や機構の確定はしない。
- multiview_review.py: V4の保護条件を満たしたマップ（満たさなければV3候補）を固定入力にし、曲線グループ別の部品IoUと保護判定を出す。対応候補は曲線処理前の固定入力から生成し、後で独立部品IDに対する優勢IDの一致を評価（純度70%以上、曖昧は別集計）。一致率は未対応領域を除くため再現率ではない。合成12個の円列fixtureも報告。すべて候補であり形状自動変更なし。
- modeling/structure-analysis-v5-* 専用制作に追加。正確でない設定画は設計意図の参考資料として柔らかく扱い、無理に対応させず作者判断で補完する。CRATE資料適用、意味推定・レシピ自動選択・実モデル造形は後続。
参考: https://docs.opencv.org/4.x/da/de9/tutorial_py_epipolar_geometry.html / https://docs.scipy.org/doc/scipy/reference/generated/scipy.optimize.linear_sum_assignment.html

## V6：機構設計グラフと意図に基づく補完
- mechanism.nodes は部品名・role・親子・親ローカル位置・形状パラメータ・reason・provenance・evidenceを記述。referenceは資料由来の特徴であり寸法の正解ではない。inferredは作者の補完、explicitは明示仕様。画像由来の候補領域は直接自動確定しない。
- roleと利用可能な形状パラメータから既存のwireframe/loft/box/cylinder/revolve/sweep/repeat/pivotレシピを決定する。methodによる明示上書きも互換性を検査。親の欠落や循環は拒否。従来parts方式とは排他で既存設計は変更しない。
- mirror_xは指定部品を親ローカルXで反転し、親も指定されていれば反対側の親に接続。共有親は中心・軸整列が必要。box/cylinder/revolve/YZ repeat/pivot/sweepのみ対応、切削・段階refinementの反転は拒否。形状や役割の自動認識ではなく作者が対称関係を判断する。
- pivotのjointはrevolute、axis_local、range_deg。対称部品の軸は軸性ベクトルとして反転。joint_review_samplesを指定すると既存の離散姿勢干渉レビューを生成する。実行時関節制約・連続衝突検出ではない。
- mechanism_graph.jsonに選択レシピ候補、推定/参照の由来、親子・軸、反転元、造形理由を出力して成果物ハッシュへ追加。
- mechanism_crate_study.json は2026-11-25のユーザー提供CRATE回転図面から作者が共通特徴を読み取った独立した機構造形例。広い頭部、青色ライン、側面円形ユニット、二本アンテナ、三本爪、左右履帯、背面収納を参照し、内部フレーム・関節位置/範囲・寸法を推定。設定画の画像認識結果からの自動変換ではない。既存ゲーム内CRATEや確定デザインを置換しない。
- modeling/structure-analysis-v6-* 専用制作でこの例をレンダリング、GLB/Godot読込、干渉候補、V1/V2画像解析を出力する。見栄え、可動、描画負荷の採否は実成果物レビュー後。複数領域の機構単位への自動統合・未知機構の意味推定・参考図の自動対応は残課題。
参考: https://studio.blender.org/tools/pipeline-overview/asset-creation/modeling / https://docs.blender.org/manual/en/4.5/modeling/modifiers/generate/mirror.html

## V7：外形先行ブロックアウト
- crate_blockout_v7.json は参考図の正面・右側面を共通の接地線と高さで手動トレースし、主要断面と側面輪郭を直接立体化した独立試作。細部や可動機構の詳細化より外形を優先する。
- blockout_review.py は正面・右側面の実レンダーを固定カメラ・共通スケールで参考輪郭と比較し、IoU、外接矩形、欠落/過剰領域の画像を記録する。参考線は作者の概略トレースであり、精密CADや独立した正解ではない。数値のみで造形を承認しない。45度は実画像の目視確認を必要とする。
- 既存ゲーム内クレートは変更しない。現段階では主要形状の確認が目的であり、詳細な履帯片・関節可動・テクスチャは後工程。形状不合格の場合は詳細化しない。

## V8：外形を維持した機械造形
- crate_blockout_v8.json はV7を保持した独立候補。アンテナ支持軸・頭部の実切削バイザー・多断面腕・三本爪の先端・連続ベルトと閉経路反復の履帯片・転輪ハブ・収納部を改良。既存の造形レシピを使用。
- V7と同じ正面/右カメラ・概略トレースを維持。IoU差分と暫定下限（正面0.87、右0.92）を報告する。下限は作者判断であり合格保証ではない。形状と斜め方向の目視・接続・干渉は独立評価。可動とゲーム置換は保留。
- 参考: https://studio.blender.org/tools/pipeline-overview/asset-creation/modeling

## CRATE V9：機構分解・可動階層
- V8を保持した独立候補。肩固定台と軸、上腕内部リンクと外装、肘固定フォーク・軸受・軸・カバー、前腕側回転ハブとフレーム・外装、手首固定軸受と回転軸・ハンド基部、三本の独立爪とパッドを分離。中立姿勢の親ローカル座標を使用。首旋回/傾斜・アンテナヒンジも追加。履帯と背面収納はV8維持。
- joint_checks はnode/axis/range_deg/probe_deg/fixed/movingを指定。実Blenderの各代表メッシュの親子所属、固定側行列不変、回転側の期待行列との差、軸中心の移動を確認しjoint_hierarchy_review.jsonに記録。失敗時は制作を停止する。既存motion_sweepsによる離散干渉候補とは別。関節範囲は設定画から確定できないため作者推定で、ゲーム内制約を自動設定しない。
- V8の固定カメラ・参考輪郭で外形比較。前面発光の位置と切削深さも変更した。見栄え・物理干渉・実機負荷は成果物確認後に判定。ゲーム内CRATEは未置換。
参考: https://docs.blender.org/manual/en/4.0/scene_layout/object/editing/parent.html / https://docs.blender.org/manual/ja/4.5/modeling/modifiers/generate/booleans.html

## CRATE V10：関節とバイザーの是正
- V9実GLB正面光線でHeadの前面がLightBarより手前に残ることを確認。切削を廃止し、頭部外周と開口、傾斜縁、凹部壁、奥面を連続した閉メッシュで構築。発光ラインと黒背景を開口内に配置。
- visibility_checks は実組立メッシュに光線を当てて最前面が指定部品か確認する。正面・斜めの各3点を記録し、失敗も成果物に残す。有限点の幾何検査であり色・発光・全角度の合格ではない。
- 肩/肘の軸受と固定フォークを小型化し、外装の端を短縮、内部リンクと手首ハブを調整。16関節の階層と範囲は維持。外観・干渉は実成果物で別確認、ゲーム本体未置換。

## 10回反復制作（CRATE V10 起点）
- Modeling Studio - authoring render の workflow_dispatch で iteration_mode=true を選択、または modeling/crate-blockout-loop-* のPRから開始。ゲームCIとは独立。基準V10を通常の制作経路で生成してから10候補を順に制作する。
- 各回は現在の数値上の最良候補を起点に、肩/肘/手首/爪/首/発光部等の10種類の事前定義された形状仮説から未試行のものを選ぶ。実干渉候補の関節別件数で試行順を調整。失敗や悪化時は前候補を維持し次へ進む。関節範囲を縮めず、干渉を許可リストに追加しない。
- 各候補で実Blenderメッシュ、8方向レンダー、実GLB、16関節の階層検査、離散姿勢干渉候補、輪郭、露出、HTMLを生成。輪郭・三角形数・トポロジー・可視性・階層・干渉候補の悪化を保護。干渉候補は物理衝突の確定ではない。全候補を保存し、数値上の選択結果をbest_viewer.html/best_model.glbに複製。外観の採否は別途実画像を人間/ChatGPTが確認する。候補ごとのGodot読込は未実装（基準のみ既存経路）。
- 失敗回も設計・ログ・失敗理由を残す。10回は試行数であり10成功を保証しない。各Blender試行は最大480秒、ジョブ上限120分。全成果物は14日間のActions artifactに保存。既存ゲームモデルを置換しない。
- offline_viewer.pyは実GLBと8枚の実画像を埋め込む。WebGL2非対応時は実画像切替。表示用簡易照明。関節操作は検証用で干渉未承認。

## 10回反復制作 V2：部品単位の造形変更
- iteration_mode=true / structural_mode=true、または modeling/crate-blockout-loop-v2-* で選択。前回採用された4変更をV10から再現して基準を作成する。structural_mode=falseで旧方式。
- 実穴付き軸受/回転ハブ、固定フォークの掃引、リンク軸に沿う可変断面装甲、曲がった三本爪、手首/肩の環状部品、別の前腕断面、接触パッド等10レシピを試す。形状変更は作者が定めた仮説、未知の形状の自動理解ではない。
- 関節ごとにその子孫と非子孫の間に発生する表面干渉候補を数え、同じ剛体階層内で一緒に動く部品同士の候補を別扱いにする。中立姿勢にない候補の増加、関節別悪化、輪郭・可視性・階層・トポロジー・ポリゴン上限を検査。元の全干渉候補数も保存し、許可リスト追加や可動範囲縮小はしない。これは実衝突の確定や意図接合の認定ではない。
- 実45度画像の前回/基準との画素変化率、全試行の比較シート comparison_45.jpg を保存。画素変化は外観変化の有無を示すだけで審美品質ではない。数値で不採用になったモデルも保存し、実画像による作者の選択に残す。
- 三角形上限は基準+18%、輪郭下限は正面0.87/右0.92、基準から最大1.8ポイント低下まで。これは本試行の暫定値であり正式採用条件ではない。既存ゲームモデルを変更しない。

## 10回反復制作 V3：部位別の形状比較と面構成
- iteration_mode=true / structural_mode=true / reference_design_mode=true、または modeling/crate-blockout-loop-v3-* で選択。前回の採用4+6変更を再現して基準を作る。V2以前の方式も選択可能。
- 頭部・胸部（背面収納を含む）・腕・履帯を実メッシュIDから分類。既存の概略手動トレースを同じ4グループに分け、正面と右面の固定カメラで可視部IoUを比較。複数グループが重なる参考画素は評価から除外し、赤/青/白の差分を出力。参考トレースは実設定画の近似であり、正確なCAD・真の部品領域ではない。対象形状の意味は作者が指定し、機械学習による自動認識ではない。
- 部位別評価の低いグループから未試行レシピを優先。三本爪の断面、爪先、肘フォーク、頭頂面、頭部側面、胸部主装甲・上装甲、二列履帯片、側面ハブ、背面収納を試す。装甲は既存四角面に連続したリム・凹部・床面を構築し、別体のインサートを配置。凹部と部品の接続は実画像・メッシュで別評価する。
- V2の関節跨ぎ候補・可視性・階層・全体輪郭・ポリゴン保護に加え、部位別IoUの悪化を基準比3.5ポイント/直前比2ポイント以内に制限。これらは試行用の作者判断。数値優位候補に加え、ガード合格で平均部位IoUの低下0.1ポイント以内の装甲/履帯等の作者提案を探索候補として引き継ぐ。これは審美的承認ではない。既存ゲームCRATEは未置換。
- 調査資料: Blender Studio Modeling https://studio.blender.org/tools/pipeline-overview/asset-creation/modeling ; Blender Inset Faces https://docs.blender.org/manual/en/5.0/modeling/meshes/editing/face/inset_faces.html ; Bevel Modifier https://docs.blender.org/manual/en/4.0/modeling/modifiers/generate/bevel.html ; gripper mechanism https://www.mdpi.com/2218-6581/11/6/155 ; https://www.mdpi.com/2076-3417/9/24/5266 。研究の機構をそのまま再現せず、関節と外装の分離、輪郭・面構成の段階化を採用する。

## 恒久制作原則：部品単位の実物資料調査
新規・改修モデルは造形前に設定画の意図と部品構成を分解し、各部品の役割に応じたメーカー公式写真、製品図、公開断面・分解図、技術資料を調査する。参考URL、確認できた特徴、採用する構造・形状・材質、原画との矛盾と作者の補完を記録し、メッシュ設計へ対応付ける。資料不足は推定として明示し、設定画のキャラクター性とゲーム性能を優先する。産業機械および軍用機械の汎用機構、非武装車体、整備性を参考にし、実製品の寸法や機構の完全再現を前提としない。資料調査は作者が行い、コードが自動でWeb調査する機能ではない。
## 10回反復制作 V4：外部部品資料に基づく造形
- iteration_mode=true / structural_mode=true / reference_design_mode=true / industrial_design_mode=true、または modeling/crate-blockout-loop-v4-* を選択。V3の採用7変更を再現した基準を使う。
- industrial_design_variants.py の SOURCES に外部資料URL、確認特徴、採用範囲を記録。各候補の design.json に research_sources と research_adaptations を保存し、変更レシピと根拠を追跡可能にする。
- Harmonic Driveの同軸アクチュエーターを肩・肘・手首、ABB公開特許の機構分離を腕、Robotiqの独立指と接触部を爪、Catの転輪・履帯を中空ベルトと支持ローラー、Milrem THeMIS Cargoのモジュール性を収納支持部、Rittalのカバー構造を整備用外装、Baslerの保護筐体をバイザー内周の形状に反映。寸法と形状は作者のフィクション設計で、機械としての実用性は保証しない。
- 10仮説の全候補を保存し、従来の部位別輪郭、関節跨ぎ干渉候補、可視性、階層、トポロジー、ポリゴン上限を維持。外観承認とは分離し、16関節・可動範囲を変えず、既存ゲームモデルを置換しない。

## 恒久制作原則：概形確定後は機構と立体美を優先
- ブロックアウト段階のみ参考輪郭を主要拘束として使う。概形確定後は全体・局所IoUを計測するが、採否条件や順位指標にしない。設定画との差は多方向の実画像で意図と見栄えを確認する。
- V4産業造形モードは外形確定後の工程と定義し、輪郭ガードを除去、機構・可動・トポロジー・発光部露出・三角形数の保護を残す。IoU低下のみで候補を排除しない。V1〜V3は過去比較用の旧方式。
- 腕全体の再設計を最初に試行し、肘の横方向の偏りを減らして手首との連続性を改善する。固定側の軸受・フォーク・軸と回転側を同時に移動し、コアと外装を新しい関節位置から再構築。可動範囲は維持する。配置は架空設計上の仮説であり正解寸法ではない。
- 参考: Blender Studio Modeling https://studio.blender.org/tools/pipeline-overview/asset-creation/modeling 。機械設計資料は前回登録のメーカー資料を継承。数値採用は外観承認ではない。

## 10回反復制作 V5：干渉ペア駆動の独立腕探索
- iteration_mode=true / structural_mode=true / reference_design_mode=true / industrial_design_mode=true / arm_search_mode=true、または modeling/crate-blockout-loop-v4-arm-search-* を選択する。前回V4の採用5変更を再現したモデルを基準とし、全候補の16関節を同じ可動範囲・各5離散姿勢で検査する。従来の各3姿勢の延べ件数とは直接比較しない。
- 腕の再設計を独立探索枝として保持する。肩・肘・手首・爪の可動時に頭部、胴体、履帯と交差した実メッシュの部品ペア・姿勢・発生頻度を記録する。接触の許可リストを追加しない。全生データを保存する。
- 10試行の初回で腕を再設計し、その後は障害物グループ別の干渉候補に基づいて肩の外側/前後/高さ、肘の前後/横位置、手首までの長さの有界パラメーター探索を行う。重複試行を避け、必要なら刻みを縮める。各候補は同じ再設計シードから構築し、累積座標誤差を避ける。関節軸、固定部品、内部リンク、外装を連動させる。寸法範囲はクレート用の作者判断。
- 独立探索枝の最良候補と、前回基準に対する技術ガードも合格した全体最良候補を分けて保存する。枝の改善は外部干渉候補の総数、中立時候補、新規候補、全関節候補の順で評価する。輪郭は参考値のみ。全体最良候補が更新されない場合も腕探索枝を破棄しない。
- arm_pair_review.json、全10候補の実レンダー・HTML、arm_branch_viewer.html、best_viewer.html、全比較画像を保存。接触候補は離散姿勢の表面交差の指標であり、連続衝突検査・物理的成立・審美的完成の保証ではない。実機未確認。ゲーム本体のモデルは変更しない。
- 調査：MoveIt Planning Scene https://moveit.picknik.ai/main/doc/examples/planning_scene/planning_scene_tutorial.html 。実ロボットの衝突リンクペア検査を参考にした探索方式で、MoveIt自体は導入しない。

## 10回反復制作 V6：肩支持・中空履帯
- iteration_mode=true / shoulder_track_mode=true、または modeling/crate-blockout-loop-v6-* を選択。V5の10_forwardを再現した基準を保持する。
- 肩軸は胴体寄り（中心から200〜225mmを基本探索範囲）へ戻し、胴体に接続する多断面支持台、固定環状筐体、取付フランジと回転側出力フランジを分離。肘・手首の位置、内部リンクと外装の寸法を連動させる。肩位置の過度な外方移動を避ける。
- 履帯の外周・内周・履帯片配置を共通の接線付きカプセル経路から構築。中空ベルト、前後輪、下部転輪3個、支持フレーム、簡略張力調整部、側面整備カバーを別部品とする。内周から前後輪半径と転輪位置を算出する。これは静的外観設計であり、実際の履帯駆動・張力・荷重設計を保証しない。
- 6種類の組合せと、最良再設計候補を起点とした4種類の異なる寸法再試行。80離散姿勢、露出、階層、トポロジー、三角形上限を検査。輪郭は参考値のみ。接触の免除、可動範囲の縮小を行わない。再設計候補と基準を含む技術ガード合格候補を別保存し、外観は別途実画像で確認する。
- 調査資料：Harmonic Drive FHA Mini https://www.harmonicdrive.net/products/miniature-products/miniature-actuators/fha-mini 、Cat足回り https://www.cat.com/en_US/products/new/parts/undercarriage/undercarriage-compact-track-multi-terrain-loaders.html 、張力調整部 https://parts.cat.com/en/catcorp/product/560-6422 。資料の寸法を転用せず、架空機械の形状と部品構成に反映。
- 全10候補の実GLB・HTML・多方向レンダー・arm_pair_review.json・寸法設定を保存。ゲームモデルは未置換。

## 10回反復制作 V7：V6独立案の修復・詳細化
- iteration_mode=true / assembly_repair_mode=true、または modeling/crate-blockout-loop-v7-* で実行。V6 10_assembly10の寸法・構造を再現し、中空履帯と胴体寄りの肩を維持する。V5へ戻さない。
- V6の実データでは首旋回・傾斜時にHeadと左右の肩固定フランジに新規接触候補。腕では下爪と履帯に集中。首支持台と軸の高さ、フランジ径、肘支持フォークと段付きカバー、前腕装甲、下爪、面取り履帯片、内側ガイドと溝付き車輪、車体支持ブリッジとスキッドプレートを順に試す。
- neck_pair_review.jsonに首の関節別・姿勢別表面干渉ペアを記録。首と腕の候補悪化を保護し、全関節の候補とメッシュ品質も評価。輪郭一致は参考のみ。可動範囲縮小、干渉免除なし。数値改善とガード付き詳細化探索を区別し、全体最良と探索候補を別保存。
- 履帯片は既存の等間隔経路から面取り断面を直接生成する。内側ガイドと溝付き車輪は造形仮説であり、実際の張力・駆動・荷重評価ではない。姿勢は16関節×5サンプル、連続衝突や複合関節姿勢は未保証。既存ゲームモデルは未置換。
- 外部資料：Harmonic Drive FHA Mini https://www.harmonicdrive.net/products/miniature-products/miniature-actuators/fha-mini 、igus関節部品 https://www.igus.com/robot-components 、Cat履帯パターン https://www.cat.com/en_US/support/maintenance/undercarriage/rubber-track/selection-guide.html 、Cat鋼芯入り履帯 https://www.cat.com/en_US/blog/rubber-tracks-for-cat-equipment.html 。形状と寸法は作者が補完し、各候補に根拠URLを記録する。

## 10回反復制作 V8：造形予算再配分
- iteration_mode=true / budget_repair_mode=true、または modeling/crate-blockout-loop-v8-* で実行。V7 09_inner_guidesの採用8変更を再現した基準を使い、中空履帯・肩位置・関節可動範囲を維持する。再生成したV7の三角形数（前回42924）を上限とする。
- 10試行：履帯片の中間断面削減、内側ガイドの微小面取り省略、溝付き転輪の20→16分割、車体支持ブリッジ/底面保護、胸部装甲の段差と広い面、肩下部補強、固定首外装のテーパー、収納上端の傾斜、手首と前腕の連動調整、下爪の輪郭/パッド調整。
- 履帯片は閉じた面構成と外周の面取り輪郭を保つ直接再構築。全候補の実メッシュ三角形数、干渉、可視性、階層、トポロジーを検査し、基準からの削減量を記録する。80離散姿勢、輪郭は参考値、干渉免除なし。技術評価上の選択と造形探索候補を別保存し、視覚承認は実レンダリングで行う。軽量化による実機速度改善は未保証。
- 参考資料：Blender Decimate https://docs.blender.org/manual/en/5.0/modeling/modifiers/generate/decimate.html 、Cat足回り支持構造公開特許 https://patents.google.com/patent/US20090321152A1/en 、産業用ロボットの筐体/補強構造 https://patents.google.com/patent/US10933540B2/ja 。実製品の寸法や機構を再現せず、造形の構造とポリゴン配分に反映。ゲーム本体は未置換。

## 恒久制作原則：接続状態と表面情報
- モデスタは実際の厚み・外形・可動・支持・開口・大きな装甲形状を作り、パネルライン、浅い溝、小さな固定具、マーキング、表面陰影は原則テクスタの面別描画/ベイクで表現する。必要な物理部品の例外は設計意図を記録する。
- attachment_checks に部品名 part、意図した支持部品 support、許容隙間 max_gap_m、必要に応じ each_island と expected_islands を記録する。Blender評価メッシュのBVH表面重なりまたは両方向頂点から表面への近接を測定し attachment_review.json を生成。近接サンプルは厳密な最短距離ではなく中立姿勢の診断であり、荷重・接着・動作の証明ではない。干渉検査とは別で、免除は行わない。
- texture_handoff に元の表面装飾形状と描画先を記録し texture_handoff.json として出力する。これは未塗装の引き継ぎで、UV/テクスチャ生成自体ではない。
## CRATE V9 接続修正
- modeling/crate-blockout-attachment-* でV8 10_claw_clearanceを再現し、履帯側面カバー支持ボス、転輪軸、端部軸受支持、リムの接続位置を修正。履帯片・内側ガイドを各島単位でチェックする。
- 頭部側面・胸部の浅いパネル凹部を元の主形状に戻し、細線・固定具をテクスチャ引き継ぎに移す。中空履帯、バイザー開口、主要カバー、関節を維持。単発の問題修正制作として実モデル・HTMLと監査結果を保存し、監査不合格時にも成果物を残す。
- 資料: Cat track roller frame https://parts.cat.com/en/catcorp/product/654-4447 ; Blender baking https://docs.blender.org/manual/en/4.5/render/cycles/baking.html 。ゲーム本体、テクスタ実装、既存ゲームCIは変更しない。

## CRATE V10：全体接続グラフ
- V9の指定62組は合格したが、実GLBのスキッドプレート/車体間に約2.5mmのサンプル隙間を確認。底面板を5mm上へ移動、車体支持ブリッジと発光部の接続先も明示検査する。
- attachment_graph の roots と max_gap_m で全評価メッシュの島単位の接続経路を検査する。AABB下限で候補を絞り、BVH表面重なり/双方向頂点近接を辺として車体根から到達性を調べる。近接とゼロ隙間を分け、孤立群と最も近い接続候補を attachment_graph.json に記録。基準は暫定1mm。実際の荷重支持や連続可動、完全包含、意図的な隙間を保証しない。
- 既存指定接続検査も維持。テクスチャ引き継ぎ14部品は未塗装のまま。パネルラインを再メッシュ化しない。専用制作の成果物は合否にかかわらず保存し、実画像を確認する。参考: https://docs.blender.org/api/current/mathutils.bvhtree.html 、https://parts.cat.com/en/catcorp/by-industry-building-construction 。

## 標準制作工程：AI監修付き段階分業（従来の自動反復より優先）
全新規・改修モデルに適用する。AIは設計、監修、再設計を担当し、モデスタ/Blenderは造形実行、コードは技術検査を担当する。
1. 概形設計：設定画の意図・部品構成・必要な実物資料・全体の比率をAIが決める。
2. シルエット造形：モデスタで主要形状だけを生成。実画像を正面/側面/背面/45度/上下からAIが監修し、概形承認後に詳細工程へ進む。既存の概形が利用可能なら再制作不要。
3. 詳細設計と造形：AIが部品別の役割、軸、接続、断面、量感、参照資料を指定し、モデスタで生成。外形一致率は参考のみ。パネルライン等はテクスタへ。
4. 技術検査と監修：コードはメッシュ品質、干渉、接続、可動範囲、予算を検査。AIは実レンダーを読み、設計意図、立体感、機構の自然さ、接続を独立評価。数値が改善しただけで外観承認としない。
5. 詳細再モデリング：AIが問題部品・観察方向・原因仮説・具体変更・維持条件を指示し、モデスタで対象部品を再生成。良好な部品は維持。局所調整で不足なら構造を再設計する。
6. 比較と再監修：同じカメラ条件で前後を比較し、実画像と技術検査から継続/差し戻し/承認をAIが判断。次の再造形前にこの工程を行う。自動10回反復はAIが定めた局所課題の候補探索に限定し、10回のAI監修と同一視しない。
7. 仕上げ：形状確定後テクスタへ引き渡し、実機検証と最終承認を別管理。
監修記録には成果物ID/コミット、実際に見た画像名、部品ごとの観察、修正指示、維持条件、技術検査結果、未確認事項を含める。監修記録の雛形は staged_review_template.json。未確認なら pending とし、見ていない画像を確認済みにしない。これは会話内AIによる役割分担と手順であり、Actions内の独立AI監修やバックグラウンドAI連携を実装したものではない。
参考: https://studio.blender.org/tools/artist-guide/asset-creation/modeling ; https://renderman.pixar.com/pixars-usd-pipeline 。ゲーム本体の変更なし。


## 原画準拠の面設計方式（VEXER V1失敗対策・2026-11-26）
- 新規の非単純形状は、まず原画の主シルエット・稜線・面方向・奥行き・前後のつながりを2方向以上から対応付け、共通座標の頂点/面ネットワークを設計する。図面はCAD真値ではない。見えない箇所・矛盾は補完根拠を記録する。箱/円柱は実機構に適する場合のみ、薄板の一律押し出しで外装全体を代替しない。
- 概形は無彩色で主要面を先行。原画と同じ固定カメラで正面、側面、背面、斜め、上下の実レンダーを比較する。頭/車体など主構造の厚み、比率、稜線、面のつながり、空間の抜けを監修し、不合格なら頂点と面を再構築。概形を受理する前に副装甲/装飾を大量に追加しない。
- 副形状は支持面に対応した共通座標で設計。厚み、装甲の回り込み、開口、凹部、支持経路を明示。次に細部・テクスタ、ゲーム描画の確認。技術検査と造形審査は別。数値/ポリゴン数/成功runだけで承認しない。
- 新方式の入力は `surface_authoring`（format: SERA_SURFACE_AUTHORING_V1、stage: primary/secondary/refinement、reference: 原画識別子、views: 方向名配列、vertices: ID→XYZ m、patches: 配列）。patchは name/material/reason/evidence（2方向以上）/mode（closed又はshell）/faces（頂点IDの三角・四角面）と任意parent。shellは全外面頂点ID→内面頂点IDのinnerを明示し、内面と境界壁を生成する。閉じた外面はclosed。頂点座標の共有は幾何学的な対応であり、別パーツ間の自動溶接はしない。既存partsと併用できる。全パッチは同じ親座標系を用いるか、親別に座標IDを分ける。
- secondary/refinementは前段の実画像をAIが確認した記録 prior_review:{decision:"accepted_for_next_stage",artifact,reviewer,observation} を必要とする。これは入力契約であり、実物確認の自動証明・独立審査ではない。surface_authoring_report.jsonは面の閉鎖・連結・向き・非退化を確認したコンパイル報告で、自己交差・厚みの均一性・原画への一致・接続・外観合格は保証しない。必要に応じて明示三角分割を行う。
- 制作AIと監修AIの判断を分離して記録（同一AIなら同一と明記）。実画像、原画、同一条件の前後差、問題部位、再設計指示、未確認事項を保存。ユーザー不採用モデルは失敗資料として隔離し、完成品や基準モデルに流用しない。VEXER V1は不採用。新方式の初稿では基礎頭蓋から再構築する。
- 制作専用PR・成果物と本体登録を区別する。ゲームに入れることは別承認。パーファクの正式工程・承認ゲートを迂回しない。実画像がない場合は未完了とし、正式納品しない。
- 参考: Blender Studio https://studio.blender.org/tools/artist-guide/asset-creation/modeling ; Blender Solidify https://docs.blender.org/manual/en/5.0/modeling/modifiers/generate/solidify.html ; ゲームアーティストの実例 https://80.lv/articles/010md-hard-surface-modeling-game-art-tips-from-emil-skriver 。均一厚みが保証されないため今回は内外面座標の明示方式を採用。既存ゲーム/CIは変更しない。

## モデスタ・テクスタ連携制作の現行運用（2026-11-26）
CRATE V17.2までの制作経験を統合した標準手順・品質基準・微小UV描画衝突の許容条件・納品仕様は [連携制作運用](../../docs/SERA_MODELING_TEXTURE_OPERATION_20261126_ja.md) を参照する。既存の段階分業、正式工程・承認ゲートとHTML配布規約を補完する。

## 造形品質先行 V3：形状と陰影を分離する（2026-11-26）

VEXER V1〜V10の反復で、メッシュ健全性・輪郭寸法・交差数だけでは美観が上がらないことを確認した。原画を参考にしつつ、3Dの量感、シルエット、面の連続性、機構を優先する。設定画への一致を特に指示された場合はその意図を優先する。

### 制作順序
1. AIが主要形状・面の方向・機能・維持する特徴を定義する。複雑な新規頭部では、同じ配色の細部違いではなく、頭部の比率・眼窩・顎・外殻が異なる最低3つの粗い3D候補を独立設計する。既存の良い造形の局所修正は単案でもよい。
2. 同じカメラ・スケールで正面・斜め・側面・後面の実レンダーと無彩色（clay_review=true）を比較。小さなゲーム内相当表示でも輪郭が読めるか判断する。色・ポリゴン数・原画一致だけで選定しない。未確認候補は採用しない。
3. 主要形状が採用されるまで副形状・細部・テクスタへ進まない。AIが形状監修と技術監修を役割別に記録し、選んだ理由と不採用理由を残す。同じAIなら独立審査とは呼ばない。
4. 主面・折れ・支持面・開口を確定し、平らな面はフラット面法線に統一する（丸い所だけは、2026-12-30から、なめらかな陰影。[`RULES_MODELING_ja.md`](../../docs/agent/RULES_MODELING_ja.md) の「丸い所はなめらかに、平らな装甲と稜線はくっきり」）。曲面の放射三角陰影は法線をまず診断し、形状の欠陥なら造形を直す。平面の不一致をスムーズ化で隠さない。
5. 実GLB・無彩色と配色レンダーを再確認してから、予算に合わせて軽量化・UV・テクスタへ進む。完成候補とゲーム採用は分離する。

### surface_authoring の追加入力（任意、既存方式は変更なし）
- 各patchの finish: {"mode":"flat","bevel_m":0,"bevel_segments":1,"bevel_angle_deg":30}
  - flat: 全面フラット。angle: 面の隣接角度でスムーズ/シャープを区別。weighted: angleに面積・角度加重法線を追加。ベベルは実ジオメトリ、角度制限と幅は部品に応じて明示。従来patchは既存のフラット挙動を保持。
  - 2026-12-01以降は全パーツflat必須。angle/weightedは旧設計の読み取り互換のみで、新規出力の法線には適用しない。曲面・面取りは実形状で造形し、実画像で確認する。
- planar_regions: [{"name":"main_plate","vertices":["a","b","c","d"],"tolerance_m":0.0001}]。外面の4点以上を明示。最長基線と最も離れた点から参照平面を作り、最大距離・peak-to-peakをsurface_authoring_report.jsonに記録。最小二乗最適平面ではなく、曲面には指定しない。診断値で合否を自動決定しない。
- トップレベル clay_review: true。通常8方向に加えてclay/に同じ形状・カメラ・照明の無彩色8方向を出力。BLEND/GLBの材質を変更しない。実行時間は増える。画像生成AIではない。
- これらは造形の審美評価を自動化するものではない。新旧候補の実レンダー比較・AI監修・承認を別途必要とする。

参考: https://studio.blender.org/tools/artist-guide/asset-creation/modeling / https://80.lv/articles/hard-surface-character-workflow-for-games / https://docs.blender.org/manual/en/latest/modeling/meshes/editing/mesh/normals.html / https://docs.blender.org/manual/en/4.5/modeling/modifiers/generate/bevel.html

## 装備塗装対応の必須納品ゲート（2026-11-30）
新規・改修プレイヤー装備は [共通塗装契約](../../docs/EQUIPMENT_PAINT_CONTRACT_ja.md) に従い、部位・設定素材の永続ID、独立色変更領域、無彩色ディテールと独立した質感情報を納品する。固定色のみのモデルは完成・採用不可。既存資産は順次移行。既存ゲームのCIやテストは変更・実行しない。

## クアッド造形基盤 V1（2026-12-01）
新方式の設計は quad_authoring（format: SERA_QUAD_AUTHORING_V1、asset_id、stage）を指定する。旧設計は自動移行しない。全quad規則は維持するが、新ゲートの強制は明示指定した制作のみ。
- shape: quad_loft、rings: 対応順のXYZ断面。端面は平面・厳密凸・偶数頂点に限定しクアッドで閉じる。凹形状は既存surface_authoringの明示quad面を使う。
- vertex_edits: [{"select":"edge","indices":[8,9],"delta":[0,-0.003,0]}]。vertex/edge/faceのインデックス選択で共有頂点を移動。トポロジー変更は明示meshのfacesを編集する。GUIではない。
- 工程: silhouette → volume → planes → frame → armor → detail。出力先は毎回新規。quad_geometry.jsonはBlender上の最終原本の非quad、smooth、非多様体、退化面、孤立頂点、体積、寸法を検査し不合格時はGLB出力前に停止。自己交差・可動干渉・美観は別途確認する。
- quad_evidence.jsonはBLEND、GLB、mesh_report、projections、quad_geometry、8方向PNGのSHA256を保持。visual_reviewはpending。後続工程は設計相対のprior_reviewを指定。審査JSONは decision=accepted_for_next_stage、reviewer、observation、correction_history（文字列）、evidence（審査JSON相対のquad_evidence.json）、evidence_sha256。前工程・同一asset_id・実ファイルハッシュを照合する。審査者の実在・独立性は証明しない。
- 既存の実レンダー、reference_review、部品輪郭比較、干渉検査を併用。目視で欠け・過剰・面構成・構造的理由を確認して差し戻す。独立AI起動は未接続。
- 最初の課題は quad_armor_study.json（合成設計、未実レンダー・未承認）。既存CLIで新規出力先へ制作する。合格後に曲面装甲、関節、複数装甲、各部位、全身へ進む。全身制作を先行しない。ゲームCI・画像生成禁止、ポータル規則を維持。

## モデスタ V2/V3：永続ID編集と実メッシュ診断（2026-12-02 JST）
quad_authoring付きの単独シルエット設計で edit_session.format=SERA_MESH_EDIT_V2 を指定し、partsに対象部品とoperationsを列挙。既存のquad_loft/meshからIDを割り当て、閉じた全quadと一貫した辺方向を各操作後に検査する。既存モデルは無断移行しない。
- move: select=vertex/edge/face, ids=[識別子...], delta=[X,Y,Z]（m）
- planarize: 同じ選択、originとnormalで指定する平面への投影
- mirror_pairs: axis=0/1/2、offset、pairs=[[元頂点ID,先頂点ID],...]。自動対応探索ではない。
- inset: face=F番号、scale=0〜1未満の中心相似縮小（等距離インセットではない）
- extrude: face、scale（既定1）、delta。単一四角面のみ。中心面IDは維持し側面に新ID。
- loop_cut: edge=V番号:V番号（文字列順）、fraction=.5のみ。閉じた対向辺ストリップを一括分割する。
- edit_checkpoint.json と edit_resume_design.json は編集済み状態と操作前後SHAを保持。再開時はoperationsへ追記する。古い出力先は上書き不可。新規編集後も既存V1ゲートを通す。面の反転・自己交差・美観は別途目視と検査が必要。任意ベベル、開いた面からの厚み、一般リトポロジー、既存BLENDへの直接適用、UV保持は未実装。V2は単独silhouette段階のみ、後工程への再開は未対応。
- mesh_edit_review.py: Blenderの実頂点をKDTreeで一対一照合、面は頂点集合で照合。曖昧なら停止。BLEND内INT属性 modesta_vertex_id / modesta_face_id、辺IDは両端IDから決定。edit_actual_mesh.json は実面積、平面ずれ、辺長比、隣接面角度を保持。edit_views/には既存8方向の投影JSONと頂点・辺・面別のSVG（内部レビュー用）を出力。隠れ面判定は未実装、SVGは最多500ラベル、全件JSONは別。ゲーム同等プレビューではない。
- edit_candidates.py plan BASE CONFIG OUT: BASEはedit_resume_design.json、CONFIGは全8方向の固定review_cameras（direction/target/ortho_scale）、review_resolution、variants（labelとparts→操作配列）。recessed_panel/raised_panel/planar_main_face/support_loopの操作テンプレートは recipe と parameters（操作ごとの明示値）で展開。厚み・押し出し方向は作者が指定。異なる候補をBlenderで別出力先に生成する（自動実行しない）。
- edit_candidates.py compare OUT_JSON DIR1 DIR2 ...: 実成果物のハッシュ、asset/stage、撮影条件・部品集合一致を検査し、面数・平面ずれ・辺長比・面積・鋭角辺数を比較。自動採用しない。同一条件でも目的と形状の目視比較は必須。
- quad_edit_exercise.json はR01を保持した新規操作確認用設計で、完成装甲でもR02採用案でもない。コード段階、実制作・目視・公開は未確認。ゲームCI禁止、画像生成禁止、ポータル規則を維持。

## V3.1 共有頂点制約・平面性回帰ゲート
edit_session.parts.<part>.constraints.format = SERA_CONSTRAINED_EDIT_V1 で明示的に有効化。既存制作は従来どおり。
- movable_vertices は移動許可頂点。その他は固定。fixed_vertices と fixed_edges（両端を固定）の重複指定は移動許可と矛盾すると拒否。座標編集のみ（move / planarize / mirror_pairs）、面接続とID不変。操作配列が空でも平面性修復を実行できる。
- 共有頂点に対する隣接面の補正を同一反復で平均し、すべての影響面を評価。修復対象は既定で全影響面。repair_faces 指定で限定可能。修復対象の tolerance_m 既定0.0001m。その他は許容値または元残差＋regression_slack_m（既定0.0000001m）以内。微小許容内の増加は拒否しない。
- max_solver_adjustment_m、max_total_displacement_m、max_edge_ratio_growth、min_edge_m、max_normal_change_deg、iterations、relaxation を指定可能。固定頂点違反、反復後残差、極端な辺長変化、局所凹/折れ、面向き、変位予算を検査。不成立時は取引全体をロールバックし、edit_constraints.json に理由とハッシュを保存して制作停止。原本と以前の成果物は上書きしない。設定不正は即時停止。
- 局所平均投影ヒューリスティック（Shape-Upの完全実装ではない）。収束や解の存在は保証しない。自己交差、全体的な美観、厚み、稜線角度の完全保存は別途検査。固定辺は両端の位置を固定する方式。
- Blender実メッシュのID照合後、同じNewell平面残差を再計測し edit_constraints_actual.json に保存。float座標再計測の余裕を明示。両制約記録はquad_evidenceでハッシュ照合。8方向の *_planarity.svg は0.1mm超を黄、0.5mm超を赤で強調（X線診断、遮蔽未判定）。従来の画像とID資料も保存。
- quad_edit_constrained_e03.json はE02の実チェックポイント指紋を指定し、V8–V23のみを修復対象として上下端を保持する候補。目標0.1mm、最大変位6mm。コード・設計のみ、実Blenderによる収束、実レンダー、ポータル公開は未確認。造形合否は別。

## V4.0–V4.3 設計主導・薄板外殻・造形文法（2026-12-02 JST）
design_shell.format=SERA_DESIGN_SHELL_V4、quad_authoring.stage=silhouette、空のpartsを指定する単独研究用の生成器。既存の部品・装備・承認済み造形には自動適用しない。
- purpose、envelope_m（XYZ各[min,max]）、min_clearance_mを必須または既定で指定。Zを板厚方向、Yを長手方向とする。
- 明示設計 sheets: 各name/material/rails（順序付き名称）、ridge（基準稜線名）、band_angles_deg（横断面角度、帯ごとに一定）、sections（昇順y、昇順x配列、ridge_z）、thickness_m、min_normal_thickness_m、open_cells（省略するセルの行・列番号）。断面ごとに稜線高さと幅を指定し、隣接断面を同じ横断面勾配で結ぶため、帯のquadは数学的に平面となる。厚さはZ方向の一定オフセットで、斜面垂直方向の厚さとは区別。両面・境界・開口縁を全quadで閉じる。面接続、凹折れ、境界のピンチ、最低板厚を検査。
- grammar + parameters: wedge / faceted / split / vented / layered / ribbed の6構成。幅・長さ・稜線高さ・厚さ・間隔を指定。splitは別部品の分割、ventedは貫通穴、layeredはZ方向に分離した浮き装甲の形状研究。リブは断面の立ち上がりで構築。支持具・取付機構や汎用ベベル、任意法線方向の厚さ、自由曲面・CAD拘束ソルバーは未実装。
- 全構成の原本をquad/flatに統一。意図した外形範囲・独立外殻の保守的AABB離隔を検査し、Blender生成後に実メッシュの平面残差・Z板厚・局所面直交厚・範囲・離隔を再計測。重なるAABBの複雑な配置は不合格となる。物理構造・関節干渉・一般自己交差・ゲーム適合性の保証ではない。
- design_shell_source.json、design_shell_report.json、design_shell_actual.jsonを保存し、quad_evidenceに含める。V2/V3の頂点面IDと画像診断も自動で出力。パラメータで再生成する場合は新出力先・同じ構造のみIDの順序が安定。文法変更や開口変更ではID互換性を保証しない。edit_resume_designは明示メッシュへの展開済み状態で、後からV2/V3で編集可能だが、その編集にV4板厚契約は自動継承しない。
- design_shell_forearm_study.json は幅130mm・長さ220mm・Z板厚4mmの前腕背側装甲の単体研究。対象の実腕と取付機構は未照合。完成装備ではない。
- shell_exploration.py plan BASE OUT は6つの独立した設計を同じ条件で生成し、構造署名とハッシュを登録。各設計は既存build.pyで別出力先へ制作する。自動Blender起動はしない。compare OUT DIR1 DIR2 ... は実成果物ハッシュ・撮影条件・目的・寸法条件を照合して比較。review PACKET DECISIONS OUT は全候補の実証拠に紐づく観察・採否候補・評価項目を記録。配点は暫定案、未評価はnull、全項目が揃わない限り総合点なし。自動採用なし。全身調和・ゲーム視認性は実証拠がなければ未評価。独立AIは未接続。
- 今回はコード実装と設計サンプルのみ。実制作・目視、実測、公開、正式採用は別途必要。ゲームCI・画像生成禁止。


## 形状階層・二重審査ゲート V1（2026-12-02）
- 新規の段階別Quad造形では `quad_authoring.shape_hierarchy: "SERA_SHAPE_HIERARCHY_V1"` を明示して開始する。既存設計・承認済み成果物は自動移行しない。開始済みV1チェーンは旧契約のまま維持可能。新規階層チェーンの後工程は同ポリシー必須、旧証拠を階層証拠として扱わない。
- 既存工程順 silhouette/volume=L1、planes=L2、frame=L3、armor=L2/L3、detail=L4。外装は骨格の後に設計する従来順を維持。技術ゲートを通過しても造形承認はpending。通常8方向と無彩色8方向、技術レポートをquad_evidenceにハッシュで追加。BLEND/GLBの材質は変更しない。
- build.pyは `shape_hierarchy_review.json` を未審査の状態で生成する。審査者が実レンダーとレポートを確認して、別々のtechnical_reviewと全実メッシュ部品のcriteriaに観察内容・合否を記入。各部品に異なる2方向以上（斜め1方向・clay1枚以上）の実画像名を記録する。見えない部品は承認せず、単独制作・撮影を優先。却下時は修正指示と維持条件を記録し、planes等の必要な前工程から新規出力先に再制作。実戦サイズ相当の判読性はdetailの目視項目で、実機描画確認とは異なる。
- `python3 tools/modeling_studio/shape_hierarchy_review.py OUTPUT/shape_hierarchy_review.json` は記入済み審査と原本・証拠ハッシュを照合し、未審査・不合格・欠落のblockersと部品別のreworkを返す。合格を自動生成しない。後工程はこの審査JSONを既存prior_reviewに指定する。detailの承認も同コマンドで確認し、別の正式納品ゲートは維持。complete.jsonは制作出力完了のみで、造形承認を意味しない。
- ナレッジ `2026-12-02-02-modeling` に基づく。技術審査と美観審査を分離するだけで、自動造形・美観判定・独立審査の実在証明は行わない。実行時のゲーム負荷は追加しない。V4の稜線・薄板外殻生成とは別責務。ソース段階で、実制作による検証は未実施。


## 造形差し戻し→具体編集 V1（2026-12-02）
- `shape_repair.py packet REVIEW OUT_JSON` は形状階層の rejected 審査と封印済みquad_evidence/実Blender ID/編集チェックポイントを照合し、部品・項目別の観察/修正指示/保持条件と対象頂点座標・面/辺ID・計測値を提示。レビューには実画像（斜め・clayを含む2方向以上）が必要。自由文から座標や対象IDを推測しない。
- packetを複製して修正対象findingsを選び、operationsと固定頂点/辺、最大変位mを明示する。通常メッシュ: move_vertices(ids,delta_m)、move_ridge(ids=辺ID,delta_m)、flatten_face(ids=面ID,origin_m,normal)、scale_section(ids=頂点ID,axis,center_m,scale)。各operationにrecipeを指定。修正対象のみ動かし、その他を固定、既存制約トランザクションで平面性・辺比・面向き・変位を事前評価し不成立時は候補生成停止。
- V4薄板は直接編集へ流さず、元のsheets（grammarは明示展開）から ridge_height(section,value_m)、rail_position(section,rail,value_m)、fold_angle(band=[隣接rail名2個],angle_deg) で再生成。固定頂点IDと最大変位m必須。板厚・開口・外形範囲・離隔・面接続を維持し、既存V4実メッシュ検査も再制作時に使用する。変更対象の形状によっては不成立となる。
- `shape_repair.py plan REVIEW EDITED_PACKET OUT_DIR` は新規出力先にcandidate.jsonとrepair_manifest.jsonを保存。旧原本・レビューは変更しない。実際の制作は従来のbuild.py経由で別出力先へ。修正対象/未対応指摘/ハッシュ/事前評価を残し、実レンダー後に同じカメラ条件で再審査する。自動承認・自動採用なし。
- 初期シルエット段階の単独ID付きチェックポイントのみ対応。後段、パーファク、IDなし、固定カメラなしは拒否し、個別再設計を必要とする。操作選択と寸法は監修者の判断。既存ナレッジ2026-12-02-02-modeling、2026-12-02-manual-shared-quad-planarityに基づく。実制作・実行検証未実施。


## 画像領域→実メッシュID V1（2026-12-02）
- 形状階層を有効化しedit_session付きの新規制作で、通常8方向の実撮影カメラを共有するedit_views/<view>_visible.jsonを出力。既存X線投影は別資料として維持。全可視メッシュをBVHへ入れ、非編集部品も遮蔽物にする。編集対象の評価メッシュと原本の頂点・面対応が変われば停止。元モデル・材質・ゲーム処理は変更しない。
- 512以下の格子中心光線の最前面IDを行RLEで記録。頂点と辺5点は投影深度と隣接面へのヒットを照合し、遮蔽されていない標本だけ候補にする。画素単位の完全一致、透過・AA・同位置面・連続辺の可視性は未保証。薄い形状や輪郭では候補を取りこぼす場合がある。全ファイルは既存quad_evidenceのハッシュ対象。
- `python3 tools/modeling_studio/visible_edit_map.py OUTPUT front_3q 120 80 240 200 --part ArmorStudy --delta-px 5 -3 --out selection.json` は元画像の左上原点矩形から可視面・辺・頂点ID、実成果物ハッシュと画面平面内移動量のローカルXYZ候補を取得（数値は例）。座標は元PNGのピクセル、深さ方向は不定。shape_repairのpacketにも対応マップの参照を追加。監修者が複数方向を確認し、対象ID・寸法・固定条件を指定する。自動修正・自動承認なし。
- 旧成果物にマップは自動生成しない。実Blender制作・画像比較・動作検証は未実施。CI・AI画像生成なし。ナレッジ2026-12-02-manual-modesta-id-edit、2026-12-02-02-modelingを補強。

## V4.2 立体外装（初期研究）
`design_shell.format=SERA_ARMOR_BODY_V42` を指定し、`design_shell_forearm_r3_body.json` を参照。各Y断面で左右端、屋根高さ、側壁下端、左右45°肩面、屋根/側面軸方向肉厚を指定する。対応する平行辺を四角面で接続し、内外面・端面を閉じる。seams は断面一致と1–8mmの離隔、supports は上下の平坦接触面とフレームまでの支持経路を要求。例外は明示接触のみで他のAABB重複は拒否。実Blenderの全Quad・ID・平面残差・寸法・原本証拠を既存ゲートで確認する。旧V4/V4.1は変更しない。代理フレーム専用の初期造形研究であり実腕適合、法線方向肉厚、一般衝突、強度、可動、美観、正規装備採用は別途検証。従来の6候補比較CLIはV4.2非対応。

## V4.3 原本ID局所造形（R4試作）
実制作済み成果物のquad_evidence、GLB、checkpoint、resume designを照合してから、`local_feature_edit.py BASE_DIR RECIPE_JSON NEW_DESIGN_JSON` で新規設計を準備する。各辺別のインセット距離と法線方向突出量のリングを指定し、外周の頂点IDと中央面IDを保存しながら四角面だけを追加。linked_movesで関連部品の明示頂点IDを同一変位で移動。旧頂点/面ID、非移動点、平面残差、凸性、外形上限を検査し、既存build.pyで実モデル・証拠を生成する。R4はR3から9面の局所造形と上部装甲/支持部の5mm連動移動。凸平面四角面の外向き突出のみ、任意特徴線・凹部・一般衝突・実腕適合・美観は未保証。旧版保存。ゲームCI/画像生成なし。

## 制作・審査・公開の標準運用 V1
[PRODUCTION_POLICY_ja.md](PRODUCTION_POLICY_ja.md) を必須とする。新規形状階層V1制作は build.py が production_review.json のpendingテンプレートを生成。既存成果物は `python3 tools/modeling_studio/production_gate.py init OUTPUT` で別途開始可能。最終確認は `python3 tools/modeling_studio/production_gate.py audit OUTPUT --publication-root PORTAL_DOCS --require-ready`。技術、美観、公開、実機、ナレッジの結果を独立記録。試作公開と最終承認は別。後処理で再封印した場合は最終sealに結び付けた新レビューを作る。既存階層ゲート・ユーザー採用承認を置き換えない。V4.4〜V8はロードマップであって実装済みとは扱わない。

## V4.4 連続特徴線・複数面一体造形（R5試作）
`continuous_feature_edit.py BASE_DIR RECIPE_JSON NEW_DESIGN_JSON` は封印済み実原本のチェックポイントとGLBを照合し、明示した閉じた四角面帯の対応辺を2か所で分割する。辺ごとに切断比を指定し、分割点を隣接面で共有する。中間帯の連続領域を一括で外向き移動し、外周だけを四角側壁で閉じる。旧頂点座標と全旧面IDを保持し、平面性、凸性、閉じた一貫した巻き順、外形・面数予算を検査。面の一部を個別に押し出すV4.3とは異なり内部の共有辺に不要な壁を作らない。
- R5レシピはR4の肘側12面を分割し、左右肩面と主面の3面の帯を連続突出。新規出力の形状階層はsilhouetteから再審査、通常・clay同一カメラ比較、旧R4保持。上限252Quad。実制作後にIDと幾何検査を行う。
- 対象は単純閉鎖四角面帯、内部頂点を持たない単一境界の領域、全選択面に対して外向きの共通移動のみ。任意切断線、凹部・開口、内側に頂点を持つ一般領域、自己交差・動的干渉保証、美観判断は未対応。既存の制作・承認・公開ゲートを維持する。

## V4.5 対向面開口・肉厚保護凹部（R6試作）
`aperture_edit.py BASE_DIR RECIPE_JSON NEW_DESIGN_JSON` は実原本を照合し、対向する平面凸QuadのXY投影内に同一矩形を配置。+Z側の開口と裏面を4枚のQuad壁で接続する貫通孔、または奥行きを限定した盲凹部を形成する。元頂点の位置・旧面ID（選択面IDは周囲の一面へ再割当）・全Quad・flat・巻き順・凸平面・外形・ポリゴン予算を維持。投影境界マージン、軸方向残存肉厚、切削範囲AABBの他面との重複、正体積、切削体積、Euler標数を検査。R6はR5の手首側12×12mm貫通孔と40×7mm・深さ1.5mm凹部、最大270Quad。原本は保存し、同じ撮影条件で再審査。
制約：同一座標系の明示メッシュ、XY矩形、近水平な対向面限定。任意角度・任意輪郭・外縁切欠き・法線方向肉厚・一般Boolean・構造強度・全体干渉・美観は別検証。\n`preview_payload.py OUTPUT` は実モデルの封印を照合し、8部品のGLB座標と三角形順序だけを非圧縮Base64・SHA256・FNVで出力。公開許可されたモデルの形状確認用搬送に限定。非公開ナレッジは含めない。専用の8部品契約で、汎用GLBローダー・Godot等価描画ではない。

## V4.6 機構先行・外装包絡設計（R7独立試作）
`mechanism_first.py CONFIG DESIGN` は機構の役割、軸、断面、支持接触、理由を明示した設計から中空軸受・非均一断面駆動体・レールを全Quad化。接続グラフ、包絡範囲、非許可AABB体積重複、正体積、平面性・凸性を検査。機構の区間包絡からクリアランス・軸方向肉厚を加味した外装断面案を算出し、各区間で機構の包絡を収め、静的関節禁止領域を侵さないことを確認。外装案はレポートに保持し、実GLBに含めない。verify_frameは封印と実Blender IDを照合。機構の形状階層審査・実接触・装着支持構造を承認するまで外装制作を保留。R7は独立した代理機構で既存腕・R6を変更しない。関節軸・寸法・範囲は仮定、実腕適合、連続可動、支持強度、配線連通、任意曲面の自動外装化は未対応。ゲームCI・画像生成なし。

## V5 三面図からの原本Quad復元・実レンダー比較
`orthographic_v5.py prepare REFERENCE_JSON TEMPLATE_JSON OUTPUT_JSON` は正面・右・上の校正座標、明示対応点とQuad面、共有座標・固定座標、観測重みから形状を復元。全座標の根拠・再投影誤差・特徴線の実辺対応・平面性・凸性・閉鎖性・正体積を記録。任意の未観測軸を推測しない。既存wireframe_guidesは維持。\n`benchmark R7_DIR REFERENCE_JSON` は封印済みR7の実Blender投影点から制御入力を作る（隠れ頂点の対応・面構成・共有座標群が既知。XYZそのものを入力せず、1μmグリッドを使う）。`review REFERENCE_JSON R7_DIR OUTPUT_DIR RECEIPT_JSON` は実GLB/原本ID照合、同カメラ実画像のalpha輪郭IoU・欠落/過剰画素・頂点再投影誤差・特徴辺の角度誤差を測定し、未入力の斜め背面も比較。閾値は制御実験専用（IoU≥.98、最大点誤差≤.1px、最大辺角度差≤.25°）。実設定画・透視図・自動部品認識・不可視面推定・美観合格を保証しない。新規階層審査と旧版保持を維持。

## V5.1〜V5.3 設定画特徴・構造判断・造形ルーター
- `concept_features.py IMAGE ROIS_JSON OUTPUT_JSON`：ローカルの原画をSHA256確認し、明示ROIからOpenCVのCanny/Houghによる線分・円候補を取得。円の周縁エッジ支持率、線の位置・長さ・角度を記録。画像は搬送しない。ROI/部品の意味ラベルは人間またはAIの明示注釈であり、画素からの自動意味認識ではない。
- `shape_router.py CONFIG OUTPUT_DESIGN`：観測と推定、複数方向の根拠、円/直線の候補と手動特徴線の空間的照合、矛盾を検査。関節→回転体/明示的な穴の環状体、装甲→共有辺をもつ主面ネットワーク＋明示内面、筐体→断面loftへ振り分け、既存全Quad造形器を実際に呼ぶ。未確定部品は保留し、loftにフォールバックしない。閉鎖性・巻き順・平面性・正体積・原本ID・ポリゴン予算を確認する。主面法線は設計面の計測であり、画像陰影からの法線推定ではない。切削・連続突出・機構包絡は次工程候補として記録し、必要な原本・段階承認なしに実行しない。
- `shape_router_sl02_study.json` は実設定画から抽出した一部の数値候補と手動注釈による3方式の部品別検証（膝、腿装甲、足底）＋股関節の保留。既存S-L02/S01は変更しない。完全自動セグメンテーション・不可視面復元・美観の自動判定・実機同等描画は未対応。今後のロードマップはV5.4複数の不可視仮説、V6部品・面単位画像比較とID修正、V7候補統合、V8経験還元。全Quad・flat・段階審査を維持。

## V5.3R2 複合構造ルーター
`compound_shape_router.py compile CONFIG OUTPUT` は可視特徴・推定事項・必要役割・部品別方法・接続関係の明示契約を、段付き回転体、閉じた径方向断面リング、主面ネットワークshell、支持loftにコンパイルする。軸・面・原本Quad・正体積・外形・面数制約、同軸静的隙間と対向面の包含、接続グラフを検査。未知・欠落・未接続を拒否。単一手法の旧routerは原始形状技術検証に保持する。
`baseline CONFIG SEALED_ORIGINAL_DIR OUTPUT` は旧実原本の対象部品を照合して抽出し、固定カメラを設定。 `compare CONFIG BASELINE_DIR CANDIDATE_DIR RECEIPT` は実Blender出力を照合し局所トレースとのIoU・不足過剰を比較する。候補の実ID、基準、観測・推定、技術検査と美観判定を分離。S-L02膝のR2は9構造の独立試作。設定画の自動意味認識、関節可動・実荷重・接触以外の全体干渉、不可視形状確定、実腕適合は未対応。既存原本は変更しない。

## 制作時の面数上限撤廃（2026-12-02）
**【2026-12-30 ユーザー指示で数を置き換え】これから作る物の面数と最適化は、「100万最適化版」を標準にする。正本は [`RULES_MODELING_ja.md`](../../docs/agent/RULES_MODELING_ja.md) の「面数と最適化の標準は「100万最適化版」」、作り方は [`MODEL_OPTIMIZE_ja.md`](../../docs/agent/MODEL_OPTIMIZE_ja.md)。** 次の2つの段落の三角形の数（5,000〜7,000、20,000以内）と、超えた物を完成・登録としない条件は、履歴として残す。原本を合格させてから軽くする順番は、今も有効。円の10角形も同じ日に置き換え：これから作る物と作り直す物は、角の数を画素で決め、丸い所だけなめらかな陰影、平らな装甲と稜線はくっきり残す（同じ文書の「丸い所はなめらかに、平らな装甲と稜線はくっきり」。共通関節R02とM1は10角形のまま）。

**例外（2026-12-24 ユーザー指示・恒久）：今後のプレイヤー機体は、①ポリゴン数の上限なしで編集原本を作って合格させ、②その後で、別ファイルのゲーム用モデルを5,000〜7,000三角形へ削減する。この順番を守る。円（円柱・円盤・輪・噴射口など）は、外形の基準を10角形としてデザインし直す。** 円の10角形は面数の制限や完成後の間引きではなく、設計と編集原本の段階の規則で、同じ軸に重なる縁・溝・面取りも角をそろえる。面数は機体一式で数え、武器と盾は含めない。原本は削減後も残し、同じ角度と描画で比べる。採用済みの機体、ボス、車両、武器単体は対象外。

**ボスの上限（2026-12-24 ユーザー指示・恒久・必須）：ボスキャラクターは、①ポリゴン数の上限なしで編集原本を作って合格させ、②その後で、別ファイルのゲーム用モデルを20,000三角形以内へ削減する。この順番を守る。** 面数を理由に原本の形を省かない。GLBの三角形数を機体一式で数え、武器、発光部、変形や収納で隠れる部品も含める。超えたものは完成・納品・ゲーム登録としない。原本は削減後も残し、同じ角度とゲーム内描画で見比べる。納品時に三角形数を報告する。

今後の通常造形は部品別・全体の固定ポリゴン上限なし。過去の面数予算は履歴・比較条件としてのみ保持する。面数を計測・報告し、全Quad・flat（丸い所は2026-12-30の「丸い所はなめらかに、平らな装甲と稜線はくっきり」）・形状品質・原本保護は維持する。ゲーム採用時の性能評価は別工程。

## 造形設計図標準 V1（S-L02 Rev.E方式）
設定画準拠の新規造形では詳細モデリング前に [制作・審査・公開の標準運用](PRODUCTION_POLICY_ja.md) の造形設計図標準 V1 を適用する。原画三面比較と10方向図を同じ編集可能な3D座標から生成し、必要箇所だけを直接修正する。画像生成AI・独立した見せかけの2D図は不可。設計図承認は完成モデル承認と別。

## V5.4 承認設計図ロック（明示Quad経路）
`python tools/modeling_studio/blueprint_lock.py prepare geometry.json approval.json template.json design.json` を使い、出力と承認JSONを同じ証拠フォルダに置く。テンプレートは SERA_MODELING_STUDIO_V1 の name/materials/review_cameras 等を持ち、partsは空、edit_sessionなし。geometry.json は format=SERA_BLUEPRINT_GEOMETRY_V1, asset_id, revision, units=m, axes=Blender_X_right_Y_back_Z_up, observations, inferences, parts（部品名→material,state。stateは mesh_edit_session.initialize と同形式の頂点V/面F ID・next_vertex/next_face）、任意 connections（a,b=[部品名,頂点ID], tolerance_m）、thickness（a,b,minimum_m）。座標はメートルの共通世界座標。Rev.Eの元JSONは明示的にこの形式へ変換する。開いた面は閉じたQuadへ設計し直し、その版を承認する。
approval.json: decision=accepted, reviewer, reference（実承認の根拠）, asset_id, revision, geometry_sha256（mesh_edit_session.fingerprintによる正規化JSON SHA256）, edits（部品名→vertices: [V...], faces: [F...], topology: bool）、new_parts（許可済み追加名リスト）、envelope_tolerance_m（0〜0.005）、evidence（source/traces/comparison/multiview/geometry→path,sha256。pathは承認JSONからの相対パス、sha256はファイル実バイト）。承認は外部記録であり署名認証ではない。承認済み実データがない場合はこの経路で完成扱い不可。設計修正は既存edit_session操作へ接続。追加部品も明示meshとID状態を用意。無指定部位は固定。作図原本と承認記録は保存する。
通常のbuild.pyは blueprint_lock を検出した場合だけ、入力証拠照合→編集後形状拘束→実Blender ID/世界座標照合を実施し、失敗時は停止する。出力は blueprint_inputs/ と blueprint_lock_source/design/actual.json を封印。edit_resume_design.json は同じ出力フォルダで再開できる。既存ジョブに自動適用しない。原画のIoU、全面肉厚、連続可動干渉、美観は別審査。許容値は設計承認ごとに指定し、自動緩和しない。実行・実制作は未検証。

## V5.4.1 承認済み関節階層
geometry.json に任意 hierarchy={format:SERA_BLUEPRINT_HIERARCHY_V1,pivots:{ID:{center_m:[x,y,z],parent:IDまたはnull}},part_parents:{全メッシュ名:PivotID},motion_sweeps:[{node,axis,degrees,samples}]} を含められる。単一root・閉路なし・全メッシュ割当・共通世界座標を要求し、階層もgeometryハッシュで固定する。既存V2編集メッシュのローカル座標を変えず、Blenderのparent inverseで静止形状を保つ。実pivot中心・親・全メッシュ世界座標を照合し、証拠をseal。指定範囲の離散motion reviewを利用。無指定の軸・角度・割当は推測しない。追加部品には新規承認版が必要。静止保持は可動干渉合格ではない。実制作未確認。

## V5.4.2 非公開候補の単一ZIP搬入
正式承認経路を変更せず、未承認の固定geometry候補をprivate candidateとして実造形できる専用経路を追加。approval_pending.jsonはpending、編集・追加・外接範囲緩和なし。専用環境変数、候補フラグ、後続stage/最終審査ブロックで正式経路と分離する。SHA256をファイル名とするZIPを非公開SERA_knowledgeのproduction_inputs/candidatesへ追加すると専用制作が起動する構成。手動アップロードは1回、gh不要。自動搬送のChatGPT側制約は残る。実行は未確認。


## 外部3D素材（Tripo等）の受入 V1
[外部素材受入・加工手順](EXTERNAL_MODEL_INTAKE_ja.md) を参照。`external_glb_intake.py` で原本ハッシュと頂点接続グループ・面割当を記録する。外部素材は未承認候補であり、既存のQuad・R02・制作・審査・登録ゲートを維持する。


## Sculta / Forma（補助造形エンジン）
固定版導入と使用法: [Sculta導入](sculta/README_ja.md)。候補造形・レンダリング・形状検査用。Modesta/Blenderの正式四角面・原本比較工程を置換しない。
