# SERA / KITE　Argent

2026年12月21日　短肢版の採用原画から設計した変形機。機体と発進演技の確認用。

## 最初に見るもの

- 最上位の KITE_Argent.html をブラウザで開くと、変形と発進を個別に再生できます。左右の翼を外す、逆再生する、原画と並べる、関節ごとに止める操作は view/README_Viewer.md にまとめました。
- export/KITE_Argent.blend は編集用です。Blender 4.3.2、単位 m、Z 上、−Y 前、30 fps。機体の剛体部品を親子関係で接続し、各回転軸を原点に置きました。NLA で Launch が有効です。単独変形は全オブジェクトの Launch をミュートして Transform を有効にし、0〜84 F で再生します。
- export/KITE_Argent.glb は上が +Y、前が +Z です。Transform は2.8秒の可逆変形です。Launch は8秒のルート移動付き発進・旋回演技で、終端の位置と速度は開始時と異なります。ループ再生すると始点へ戻ります。本編で移動を制御する場合、Launch の位置と向きの二重適用に注意してください。
- checks/measurements/KITE_Comparison.png が原画とGLBの対照図です。checks/stills は人型・飛行形態の正投影、左右翼を単独・両方外した状態、発進中の連続姿勢です。原画のPNGは concept.png に保存しました。

## 原画とナレッジの使い方

既存のカイトの形状、リグ、アニメーションを取り込まずに、空のシーンから新規作成しました。胸先と肩の両端を同じ高さに固定し、分離できる外翼をその下へ設けました。短い腕脚、頭部の小さな発光線、胸先から肩へ伸びる平面、絞り込む足首を優先しました。原画で見えない背面、ヒンジ、かかとの折り方、噴射口、実寸と軌道は今回の設計です。

開発台帳の制作手順 v1.1（1b72d6e3-7723-4b0f-9070-811ee1ebf6e8）、外観の判断（504de1e4-7cd7-422a-a0c9-1e351fe8dc56）、Blender MCP（2b67b543-14e5-4777-92c7-8fd2f2ade113）、モデスタ（bacae2d3-7f8a-4a23-94e3-7e1c51c69265）、数値資料第1集と第2集（af45bbd7-23de-4dc6-a1e9-8f28c15a59a4、5baf6342-0508-4f62-a105-5216ca9e2f80）を参照しました。

参照時点は [SERA_knowledge の main](https://github.com/shejklgaia-png/SERA_knowledge/tree/50f90c96f02d07d416262e24421a6d1d5177d07a/knowledge/modeling/2026/12)。README、AGENTS と関連する最新の個別記録を照合し、原画に近いものを選びました。以下の記録のIDはすべて 2026-12-21-16-modeling-manual- で始まります。未検証の記録も含むため、部品の境界を確認した上で今回のGLBを別に測りました。外部の形状データや動作データは複製していません。

|記録と資料|目視・実測で着目した点|採用した判断|
|---|---|---|
|aether-02　Ramon Linares [AETHER / 02](https://github.com/RamonLinares/atlas-09/blob/1b8fb9d54160215c071c5a29a49b1c36dc01f0df/AETHER-02.md)　作者表示 CC0 1.0|作者資料とGLBの既存計測。胸と腰の奥行比1.28、足とすね1.27|胸と腰をはっきり分け、今回の比を1.51と1.31に設計。胸の比から長い機首を分離|
|ronin-04　同作者 [RONIN / 04](https://github.com/RamonLinares/atlas-09/blob/1b8fb9d54160215c071c5a29a49b1c36dc01f0df/RONIN-04.md)　作者表示 CC0 1.0|腰装甲の切れ目と甲冑の重量感|左右の腰板を独立。太い胴と重い肩は不採用|
|owner-six-mesh　提供資料内の Ac_sera など。出所・再配布条件は未確認|Ac_sera の高さ96%で幅0.116、90%で0.529という断面差|視線を小さなV字へ集め、頭を低くして肩と胸を大きく見せる|
|mint-mecha-silhouette　[Mint / Anime Mecha Robot](https://mint.gg/free-3d-models/anime-mecha-robot)　掲載者表示 CC0 1.0|肩の張りと脚の面の切り替えを記録で比較|分厚い肩にせず、幅と厚みを別々に決定|
|SERA ゲーム用メカ造形資料 第2集　Zero-K チーム [commrecon5](https://github.com/ZeroK-RTS/Zero-K/blob/master/Objects3d/commrecon5.s3o)・[commsupport5](https://github.com/ZeroK-RTS/Zero-K/blob/master/Objects3d/commsupport5.s3o)　[出典](https://github.com/ZeroK-RTS/Zero-K/blob/master/Objects3d/origin.txt)に未確定事項あり|同じ48三角形の左すねでも、高さ100に対する幅が58.5と48.6。大腿と前腕も比較|最大幅を膝側に置き、爪先へ細くする。輪郭を変えるのは面数と同じくらい断面位置が重要|

## 今回の修正と検査

- この制作内の初稿では、前から見ると外翼が細い線に近く、飛行時の足先が上に突き出し、前腕がすねに重なりました。翼を根元でひねって先端の板厚を減らし、手首を外側へ逃がし、腕を前方へ折り返しました。かかとを独立させて93°畳みます。初稿からの寸法差は KITE_Changes.md、各部の実測値・頂点・辺・断面・面取りは KITE_Measurements.md と同じフォルダ内のCSVで追えます。
- 人型の高さは8.786 m、幅10.382 m。飛行時の幅14.228 m、高さ3.118 m。23部位を33メッシュに分け、18,544三角形。描画頂点は法線、材質境界で分かれるため33,112です。これらは制作上の尺度です。
- 斜め上と下を含む45°刻みの投影と天底、頭と脚の拡大、翼の有無を確認しました。正投影で原画の12点に合わせた距離の二乗平均平方根は初稿23.2 px、最終23.4 px。原画への総合誤差は縮んでいません。左肩の先端が原画より低く、足は見る角度により細く見えます。原画の肩の高低差を立体に固定すると、機首と両肩を水平に保つ条件に反するため、ここは水平を優先しました。
- checks/modesta.json はモデスタによる2動作24姿勢の干渉候補です。関節の重なり、内部の格納、外接箱での包含を含みます。腰板・大腿・すねの内側に重なりが残っています。次回はこの三つを独立表示し、膝付近の格納余地を再検討します。連続的な衝突判定や機械的な無干渉は保証していません。
- Godot 4.8 のヘッドレスで正逆再生と片翼非表示を確認しました。checks/godot/Godot_QA.md を参照してください。ブラウザはChromiumで縦画面393×850のWebGLとCPU描画を確認しました。Android実機、戦闘AI、当たり判定、配信、APKの実効負荷は未確認です。

## 再生成

Linux、Python 3.12 と mcp 1.29.0、PATH上の Blender 4.3.2 を使います。別のBlenderを選ぶ場合は BLENDER_BIN を指定します。作業用コピーで次のコマンドを実行してください。Blender MCP はローカルの stdio と専用の子プロセスを使います。モデスタの検査は bridge/geometry_review.py が担当します。原画や外部モデルの読み込みは形状生成に必要ありません。

~~~sh
bash build.sh
python view/pack.py export/KITE_Argent.glb concept.png KITE_Argent.html --fps 30
godot --headless --path checks/godot --script res://test.gd -- "$PWD/export/KITE_Argent.glb"
python qa/measure_kite.py export/KITE_Argent.glb --out checks/measurements
python qa/fit_reference.py export/KITE_Argent.glb --out checks/measurements
python qa/compare_shapes.py --after checks/measurements/shape.json
python qa/check_contact.py export/KITE_Argent.glb --out checks/measurements
python qa/flight_check.py
python film/stills.py hero inspect
python qa/compare_art.py export/KITE_Argent.glb concept.png --out checks/measurements
sh film/shoot.sh Launch
~~~

計測・静止画には NumPy、SciPy、Pillow、Noto Sans CJK JP、DejaVu Sans、原画の対照図には Playwright と Chromium も使います。撮影用の追加条件は film/README.txt にあります。動画での撮影効果はGLB本体と別です。ゲームへの組込み前に、既存の姿勢・攻撃クリップ・移動量に合わせて調整してください。
