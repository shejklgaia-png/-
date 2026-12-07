# Modesta SWM V1 — 属性付き構造線造形
CPU向け、半自動の制作補助経路。既存の原本・build.py・共通関節規約・ゲームCIを変更しない。
原画の外周と内線の観測を固定し、属性／多面図対応／明示面を編集して既存Modestaへ渡す。実行・LB-01Rへの適用・美観承認は未確認。

## 依存
Python 3.11+、OpenCV、NumPy、Pillow、Shapely、SciPy。Blenderは既存正規制作環境。
既存surface_authoring.pyを再利用する。以下はリポジトリrootからのコマンド。ファイルを上書きしない。
```sh
python tools/modeling_studio/semantic_wireframe/semantic_wireframe.py intake job/intake.json job/swm.json
python tools/modeling_studio/semantic_wireframe/semantic_wireframe.py candidates job/swm.json job/matches.json
python tools/modeling_studio/semantic_wireframe/semantic_wireframe.py solve job/swm.json job/solved.json
python tools/modeling_studio/semantic_wireframe/semantic_wireframe.py loops job/swm.json job/loops.json
python tools/modeling_studio/semantic_wireframe/semantic_wireframe.py compile job/swm.json job/compiled
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/modeling_studio/build.py -- job/compiled/modeling_spec.json job/model
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/modeling_studio/semantic_wireframe/capture_actual.py -- job/model/model.blend job/actual.json
python tools/modeling_studio/semantic_wireframe/semantic_wireframe.py review job/swm.json job/actual_review --actual job/actual.json --blend job/model/model.blend
```
intake.jsonは原画と独立した二値マスクの相対パス、asset_id/revision/materials、views辞書を持つ。各viewはimage/mask/origin_px/px_per_m/role(protectedまたはdiagnostic)/任意min_iou(既定.99)/任意linesを持つ。linesは既存reference_lines出力と同様のlines配列（pixels,closed,kind）を読み込める。座標はBlender X右/Y後/Z上、frontは+X、backは-X、rightは+Y、leftは-Yの画面横方向、上下は共通Z。実際のカメラ方向と校正を確認すること。原画とマスクは変更不可、正面と側面をprotected、矛盾する背面はdiagnosticと明示して別評価する。原画、マスク、観測ロックのSHAを毎回照合。原画像の補正や線の再抽出は新しいintake版を作る。

## 編集契約
swm.jsonのlinesは安定ID・画面方向・画素列・closed・locked・kind・state・part・reason・attributesを持つ。外周は視点依存のsilhouetteであり物理的な辺と同一視しない。内部候補はunknown/candidateで開始。
kind: silhouette, convex, concave, panel_seam, bevel, step, joint, opening, material, shading, occlusion, unknown。
state: candidate / confirmed / deferred。confirmedには実際の判定根拠が必要。attributesには面取り幅、深さ、可動情報等を追記可能だがV1は自動適用しない。
- points: ID -> {observations:[{line:観測ID,index:画素列内番号,weight:任意}],fixed:{x:値,y:値,z:値},fixed_reason:理由}。観測がない軸は根拠付き固定またはequal_coordinatesで共有。equal_coordinatesは [{axis:0/1/2,points:[ID,...]}]。固定を平均で移動しない。
- edges: ID -> {points:[点ID,...],kind,state,part,reason,observations:[{line:観測ID,start:開始番号,end:終了番号}],inference_reason:任意}。viewごとの対応区間を明示。異なる物理辺を高さだけで確定しない。候補生成は端点高さ/part/kindで絞るだけ。点と線の双方向投影誤差を記録。protectedの許容値超過を拒否。
- planes: [{id,part,origin:[XYZ],normal:[XYZ],edges:[辺ID,...],tolerance_m:任意}]。明示平面内で閉ループ候補をpolygonize。未分割交差/T字/重複は拒否。ループを自動確定しない。
- patches: [{id,part,state:"confirmed",reason,material,evidence:["front","right"],mode:"closed"または"shell",faces:[{id,state:"confirmed",reason,vertices:[点ID,...]}],authored_support_edges:[[点ID,点ID],...]}]。必要な不可視辺を明示。shellはouter全点にinner_xyz:{点ID:[XYZ]}とthickness_reason、min_thickness_mを指定。共有頂点と辺を維持し、裏面と側壁を既存surface_authoringで生成。厚みは各面法線方向の点対下限のみ、全面厚みや自己交差の保証ではない。
- 四角面の閉ループはそのまま。凸平面の三角・多角形を含むパッチは共有辺中点と面中心で全Quad化する。線の座標は保ち、辺IDとの来歴を残す。凹面・穴付きループは明示分割が必要。曲面、汎用自動ベベル、関節生成はV1対象外。面取り・段差・開口は必要な実境界と面を明示して構築する。
- 色・陰影・遮蔽線は自動的に形状にしない。材質は現段階でパッチ単位。部品の所属関節、共通R02、モーション、干渉は既存正規経路で別途審査。
- 線属性・対応・面ループの編集はJSONを正本とし、candidateをconfirmedに変更するのは実際の作者判断。画像観測変更は別版。自動承認禁止。

## 補助エディター
同フォルダのeditor.htmlをローカルで開く。swm.json、任意の原画、solved.jsonをローカル選択し、原画に観測線を重ね、線を選択して属性・部品・根拠を編集する。別のJSONとして保存しCLIで再検査する。構造点・辺・面の対応はJSON編集欄で編集。自動通信なし。3D回転ビューやポータル公開ではない。

## 検査
compileは原画保護マスクと全生成面の同一校正投影を比較し、差分PNG（青=欠落、橙=過剰）とIoUを記録。保護対象が不合格ならmodeling_specを書かない。部分試作なら当該部品のみのマスクを独立作成し、全身マスクとの比較で代用しない。Pillowの離散投影でありゲーム描画の完全一致ではない。
凸・凹は2隣接面の符号付き二面角を検査し、shellの開口線は境界辺であることを要求する。reviewは実BLENDのSHA、頂点、向き付き面接続、投影を照合する。実BLEND原本は読み取り専用。実GLBの描画・メッシュ自己交差・可動域・美観・正式登録は既存品質ゲートで別途確認。証拠ファイルを制作物と一緒に保全し、未審査を合格と扱わない。
関連: 2026-12-02-manual-multiview-contour-wireframe, calibrated-three-view, three-view-contour-loops, folded-shell-design, 2026-12-03-02-modeling-manual-guarded-quad-remesh。Visual Hullは輪郭拘束として使用し、格子体積を最終主面としない。
