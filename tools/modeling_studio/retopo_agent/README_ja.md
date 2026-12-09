# Modesta Retopo Agent V1 (CPU / candidate only)
既存SFM/SWM・BMesh経路を維持し、外部リメッシュ候補と面単位の編集を分離する。ゲーム原本・UV・階層の自動更新禁止。画像生成禁止。既存のGmsh/libiglは ../semantic_face/oss_adapters.py を利用。
## 1. Blender局所編集
既存の制作専用Blenderを使用する。対象BLENDは静止形状の明示参照。原本の一部を指定して検査する。
    blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python tools/modeling_studio/retopo_agent/agent.py -- SOURCE.blend OBJECT NEW_INSPECTION_DIR
report.json の全face/edge ID、座標、法線、面積、隣接・境界を実レンダリングと照合する。IDは当該BLENDのSHAとobjectに束縛される。
編集計画例（SHAとface IDは実際の値に置換）:
    {"source_sha256":"実SHA256","object":"OBJECT","pairs":[[1,2],[5,6]]}
    blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python tools/modeling_studio/retopo_agent/agent.py -- SOURCE.blend OBJECT NEW_CANDIDATE_DIR --pairs PLAN.json
隣接三角形の明示ペアのみを結合する。UV不連続・材質境界・シーム・シャープ・角度超過・非凸を拒否。閾値の既定3度は暫定、勝手に上げない。全Quad未達の中間候補も隔離保存するが status=rejected と記録。別の面を無理に結合したり全体を細分化しない。
候補オブジェクトが同一BLEND内にある場合は --candidate-object NAME で独立比較。候補を同じ座標系に整合させること。BVH双方向の頂点/辺中点/面中心サンプル距離、四角面数、境界・非多様体・縮退・辺の面方向を記録。既定誤差は原本AABB対角の0.1%。近似値であり厳密Hausdorff・自己交差・穴の完全検出・輪郭IoU・リグ/UV互換性・視覚承認ではない。
## 2. QuadWild Bi-MDF
上流 https://github.com/cgg-bern/quadwild-bimdf (GPL-3.0)。上流を別ディレクトリで取得し、レビューした完全なコミットSHAに固定し、submoduleも固定する。公式READMEのCMake手順でGurobiなしのビルドを準備する。バイナリをこのリポジトリに同梱しない。
    git clone --recursive https://github.com/cgg-bern/quadwild-bimdf
    cd quadwild-bimdf
    git checkout REVIEWED_FULL_SHA
    git submodule update --init --recursive
    cmake . -B build -DSATSUMA_ENABLE_BLOSSOM5=0 -DQUADRETOPOLOGY_WITH_GUROBI=OFF
    cmake --build build
    cd ..
    python tools/modeling_studio/retopo_agent/quadwild.py INPUT.obj CHECKOUT REVIEWED_FULL_SHA NEW_OUTPUT
単一部品の三角OBJを複製し、上流READMEの2段CLIを実行。入力SHA、実行バイナリSHA、出力OBJ一覧、ログを保存。生成物には中間メッシュが含まれるため、最終候補は作者が識別しBlenderで比較する。自動採用しない。明示特徴線ファイルの作成・入力やパッチの局所再結合はV1未実装。
## 3. CurioMesh
https://github.com/CurioCrafter/CurioMesh のGitHub add-onとagent skills（GPLv3）を別環境に版固定して導入する候補。公式 skills/curiomesh-retopo、curiomesh-fix-bad-faces、curiomesh-agent を参照し、対象部品単位、Hard Surface、原本保存、改善が止まれば停止。公式ツールで出力した候補を同じBLENDの別オブジェクトに取り込み、上記比較を実行する。V1は候補比較の共通入口のみ、CurioMeshのインストール・CLI/MCPの直接呼出しは未実施。
## 4. 次工程と限界
pyquadwild/QRemeshifyはQuadWildの別UI/バインディングなので重複を避け保留。NetworkX最適マッチング、Gmshの任意パッチ連結、面IDレンダリング、6方向の実シルエット比較は今後の拡張。既存SFMの投影機能も利用する。候補は既存Modestaの制作/形状審査/公開ゲートを通す。全Quadであっても自動採用禁止。原本の重要稜線・接続点・装甲分離・材質・UV・フラット陰影を人/AIが実描画で確認する。
実装時点: ソース追加のみ。外部依存準備・Blender動作・実モデルの形状比較・ポータル公開は未確認。GPUを必要としない設計だが処理時間は未測定。

## NetworkXによる結合候補 V2
新版agent.pyで取得した未編集のreport.json（UV連続性を含む）を対象に `python matching.py report.json plan.json` を実行する。NetworkX 3系が必要。凸性・平面性・角度・対辺比・材質・UV境界を考慮し、連結成分ごとの最大数・最大重みの非重複ペアを提案する。planは未承認。目視で不要なペアを削除してからagent.pyに渡す。全Quadへの到達、形状や実行時間は未検証。

## V3 局所パッチ直接編集・七方向比較
未塗装・未ウェイトの静止形状に対して、inspectionのsource_sha256とobjectを指定し、remove_faces（元面ID）、move_vertices（内部頂点IDと座標）、new_vertices（new:で始まるキーと座標）、quads（4頂点の巡回順）をJSONで明示する。--patch PLAN.json を使用。境界頂点の移動、外部接続、材質境界、保護内部稜線、境界の向き変更、非凸・非平面面を拒否。自己交差・新規穴・UV/属性再構築は完全には検査しない。
report.jsonには実BMesh三角化座標・面ID・世界行列を追加。python review.py report.json NEW_REVIEW_DIR --size 768 で七方向同一投影、可視面ID配列、十分広い面の数字ラベル、原本と候補の輪郭IoU・欠損/過剰画像を生成する。CPU診断表示でありゲーム等価ではない。NumPy/Pillowが必要。
QuadWild設定ファイルが内部相対パスで別設定を読むためcwdを上流checkoutへ修正。絶対入力・出力を使用、最終候補OBJがない場合は失敗とする。再実行結果は別記録。
