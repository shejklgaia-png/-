# Modesta SFM V1 — 属性付き面構造造形
SWM V1の上位、CPU制作補助。画像生成AIなし。既存原本・ゲーム・CI変更なし。実行・依存導入・実モデル改善は未確認。
依存: Python 3.11+, numpy, scipy, Pillow, shapely, opencv-python-headless。任意: cadquery (OCP/OCCT), gmsh (配布条件を確認), libigl。ShapeOp/PolyFit/CGAL/QuadWildは直接連携未実装。
## 操作
既存SWM intakeと観測保護を先に完了。SFMのsourceはSWMと同じフォルダに置く。すべて新規出力。
```sh
python tools/modeling_studio/semantic_face/sfm.py extract job/swm.json job/region_candidates
python tools/modeling_studio/semantic_face/sfm.py match job/sfm.json job/matches.json
python tools/modeling_studio/semantic_face/sfm.py solve job/sfm.json job/solution.json
python tools/modeling_studio/semantic_face/sfm.py compile job/sfm.json job/compiled
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/modeling_studio/build.py -- job/compiled/modeling_spec.json job/model
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/modeling_studio/semantic_wireframe/capture_actual.py -- job/model/model.blend job/actual.json
python tools/modeling_studio/semantic_face/sfm.py review job/sfm.json job/review --actual job/actual.json --blend job/model/model.blend
# Optional candidates only, not automatic replacement
python tools/modeling_studio/semantic_face/sfm.py cad job/sfm.json job/candidate.step
python tools/modeling_studio/semantic_face/sfm.py gmsh job/sfm.json job/quad_candidate.json --face F01 --divisions 4
python tools/modeling_studio/semantic_face/sfm.py libigl job/compiled/modeling_spec.json job/planar_candidate.json
```
原画領域候補はWatershed。物理面の自動分類ではない。原画と候補を比較し、分割・統合・ポリゴン編集を手動で実施する。確認された領域だけをregions.jsonに登録。全体輪郭と領域は独立した観測とする。
## データ契約
sfm.json: format=SERA_SFM_V1, swm={path,sha256}, regions={path,sha256}, faces辞書。
各faces[ID]: state=confirmed, reason, part, role=primary/bevel/return/end/recess/frame/joint/detail/hidden, surface=plane, material, origin=observed/inferred/mixed, patch_faces=["SWMパッチID/面ID",...], normal=[単位XYZ], offset_m=平面距離またはnull(未知オフセット), plane_reason, regions=[観測領域ID,...], min_iou=任意（.9）。観測済み面は領域必須。隣接は共有辺から導出。全外面を論理面に所属させる。
regions.json: format=SERA_SFM_REGIONS_V1, swm_sha256=実SWM SHA, regions辞書。各領域はview, polygon=[[u,v],...], holes=[任意の穴ポリゴン], state=confirmed, kind=physical/ignore, reason。領域と同一の物理面を前後左右で手動対応。候補は高さ重なりで絞り込み、奥行きや意味を自動確定しない。SHAは実ファイルを計算し、編集後は新規SFM版として参照を更新する。
線形拘束はSWMのfixed/equal_coordinates/observationsを引き継ぐ。protectedのlocked観測またはhard指定は正確に固定。任意normalとoffsetを用い全論理面の共有点を同時に解く。offset=nullは未知数。linear_constraints配列: symmetry {axis:0/1/2,points:[a,b],center_m,reason}; collinear {origin,direction:単位XYZ,points,reason}; plane_distance {faces:[a,b],distance_m,reason} (同方向平行平面の距離a-b)。clearances配列は {points:[a,b],direction:単位XYZ,min_m,reason}。intersection_pairsは [[faceA,faceB],...]。交線計算・硬拘束矛盾・ランク不足の拒否。protectedの点投影誤差を超える場合はSciPy SLSQPで厳密等式の零空間内の実行可能解を探索する。自由法線の反復最適化や一般不等式探索は未実装。clearanceは解の検査であり自動修復ではない。
## 手動エディター
face_editor.htmlをローカルブラウザで開き、SWM・SFM・regions JSONとビュー原画を読み込む。原画をクリックして領域の頂点をトレース、面IDに関連付け、属性/法線/offsetを編集する。領域の修正・結合/穴などはJSON欄からも変更可。新規regionsとSFM JSONを同じフォルダに保存し、SHAを再計算する。CLIで再検証するまでは未確認。画像やJSONはネット送信しない。

## 面・Quad・検査
同一論理面のすべての頂点を一つの平面方程式で拘束し、SWMの明示面/肉厚付き閉殻/共有辺分割を利用。面IDは生成Quadに継承し、BLENDのFACE属性sfm_face_idとオブジェクトのID表に保存、実データを照合する。四角面の法線と平面残差を検査。面ごとの材質は明示Quad・向き保持の場合のみModestaに渡し、実BLENDで材質名と面接続を照合する。曲面・自動ベベル・非凸面自動分割・厚みの自動生成は未実装。厚みはSWMの明示内面を利用。
CPU z-bufferで可視面ID、法線、深度、ID境界、差分PNG、面/外周IoU、境界距離を出力。保護ビューが閾値未達ならmodeling_spec出力なし。投影は画素中心近似、ゲーム描画と同一ではない。実BLENDの頂点・面向き・SHAを照合した後に同じ方法で検査。美観・干渉・自己交差・正式採用は既存制作審査で別確認。面IDの欠落を手動修正して新規版を作る。自動承認なし。
任意CADは閉じたQuad面をOCCT/CadQuery STEPに変換（m→mm）。非平面や無効固体は失敗。CADの穴/フィレット自動生成はまだ実装しない。任意Gmshは4辺の平面1枚をtransfiniteでQuad分割した候補のみ。隣接辺の節点共有と全体閉殻への統合は次工程。libiglは公開Python API planarize_quad_mesh を使い、既存Quadの平面化候補と最大変位・平面残差を独立出力する。無拘束なので自動適用しない。GPL系は外部制作用途の配布条件を確認。モバイルの実行時依存なし。
ナレッジ: 2026-12-07-manual-semantic-face-constraints-oss。現時点はコード追加、実制作と品質実証は未完了。

## 正式Modesta Actions接続（SFM専用）
ローカルの直接通信が利用できない場合も、接続済みGitHub経由で制作できる。原本と許可済み観測ファイルを `tools/modeling_studio/semantic_face/jobs/<id>/` に配置し、同一リポジトリの `modeling/sfm-production-<id>` ブランチからPR、または既存Modeling Studio workflow_dispatchのsfm_job入力を使用する。<id>は小文字英数字・ハイフン・アンダースコア（先頭小文字、2〜64文字）。SFMコンパイル→正規build.py→実BLENDから面ID等を抽出→SFM review→既存Godot import→ZIP回収。実行失敗時は差分・途中出力を別artifactとして取得する。元画像等を公開可能と確認するまではリポジトリへ追加しない。ローカルネットワーク設定や認証は変更しない。接続確認用id `connection-probe-20261207` は数学的な直方体の観測図を作図するだけで、LB-01Rや美観の検証ではない。SFMの非線形最適化・複雑な装甲・任意OSS候補・実機は別審査。

### LB01R R06診断制作
同一repoの `modeling/sfm-production-lb01r-shin-r06-20261207` に限り、手動トレース座標から独立した観測図を作成し、主要面・実厚みの候補を正規Blenderで描画する。SFM `--candidate` は失敗した保護投影値を改変せず candidate_spec.json のみを出力する。正式採用・合格・ポータル公開ではない。原画そのものはリポジトリへ転送しない。面領域の全対応が未確定なら個別面IoUを計測済みと扱わない。
