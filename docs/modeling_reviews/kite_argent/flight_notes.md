# 飛翔演技の制作ノート

2026年12月21日　カイトの発進。animation_research.md は外部調査と今後の演技候補、こちらは今回の採用内容です。

## 読みやすい予備動作

[Riot Games のキャラクターアニメーション教材](https://www.riotgames.com/en/artedu/character-animation)のポーズと時間配分の考え方を、機体の大きい三角形の向きと、腕の隙間で表しました。桜井政博氏の「予備動作」「フォロースルー」の公開説明と章立ても参照しています。肩が正対した初期姿勢から、翼を閉じ、機首を下げ、腕を引き、腰を約1.12 m下げます。最深点は31F。そこから39Fまでの約0.27秒で脚を伸ばし、機首を跳ね上げます。肘と指は上腕の引きに3フレーム遅れて最深点へ入ります。

## 空中での速度差

[Kevin Koch の緩急の解説](https://www.animationmentor.com/blog/slow-in-and-slow-out-the-12-basic-principles-of-animation/)を踏まえ、支点に加えて機首や翼端もGLBの頂点から追跡しました。44Fで17°上を向き、58F近辺で一度上昇を弱めます。胸と肩の三角形を崩さず、その下に脚、前腕、かかとを収納。翼を2Fずらして開き、約8°行き過ぎてから約3°戻し、水平に収束させます。いったん機首を14°下げてから加速し、91Fで毎秒22 mに達します。

## バンクと進路

- [NASA Glenn / Turns](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/aircraft-motion-turns/) の、機体を傾けて進路を変える仕組みと [FAA Airplane Flying Handbook, ch. 3](https://www.faa.gov/sites/faa.gov/files/regulations_policies/handbooks_manuals/aviation/airplane_handbook/04_afh_ch3.pdf#page=12) の旋回開始と復元を参考にしました。[Guerrilla 制作チームのインタビュー](https://www.gamedeveloper.com/design/making-i-horizon-zero-dawn-i-s-machines-feel-like-living-creatures)も踏まえ、重い機体が瞬時に向きを変えて見えないようにしています。
- 横傾斜の3F後から向きの変化を積算。速度と向きから移動を求め、左右旋回から引き起こすまでを一続きの弧にしました。傾きは115Fで+42°、157Fで−50°、204Fで+17°。同じ大きさ、同じ時間間隔を繰り返さず、最後は軽く反対に戻します。胴が傾いてから翼端がついていく小さな差も入れました。
- 角度や3Fの遅れはカイトを画面上で読みやすくする演技上の選択です。空力を解いた結果ではありません。実際の出力値は checks/measurements/KITE_Flight.md と flight.csv、接地の残差は KITE_Contact.md にあります。飛翔は発進からの単発演技です。任意の進路に追従する戦闘AIは含まれていません。

## 確認環境と映像

カメラのロールは0°に固定しました。画面の傾きを使わず、機体の傾斜だけを観察できます。撮影用の追従カメラ、速度に連動する気流、背部の青白い噴射光は映像側の処理です。自発光するセンサー、排気口、姿勢変化と移動はGLB本体にあります。HTMLは別途、床の移動目盛りを表示します。
