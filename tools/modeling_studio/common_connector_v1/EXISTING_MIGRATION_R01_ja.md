# 既存装備共通関節移行 R01（未承認候補）
対象：現行ゲームの全装備。R02正本を直接参照し、接合面の局所編集のみを行う。既存原本は変更しない。
## 今回制作する実形状
- A標準：首1、肩2、腰1。B既存：肩2、腰1。合計7組、R02の14メッシュ、既存接合面14箇所の端面のみ移動。座標・元UUID・変更頂点を receipt に保存。A/Bの体幹・四肢・頭の既存頂点を使ったニュートラル静止比較。武器・ブースターは今回の表示に含まない。既存B頭の三角面は原本保護、新規関節は全Quad。既存UV・材質は静止形状確認用の代替色。アニメーションは未移植。
- 肩の接合面は上腕pivotから130mm離れており、静止で成立しても回転時の嵌合を保証できない。原本を単に縮めて完成扱いにしない。関節フレームの所有と動作時の接続を確認してから採用。
## 対象一覧（コード・正本ファイル確認に基づく、実行時選択肢の総数は未取得）
| slot | variant/source | 今回の扱い |
|---|---|---|
| head | A Standard | 首静止候補 |
| head | B Equipment sphere | 曲面底の支持・接合未設計 |
| head | C Head_C | 著者pivot/斜め首の適合未設計 |
| head | D カメラアイ | 独立Head取付の接合未設計 |
| head | E GRAVE | 正規化・135%後の接合面未計測 |
| torso | A/B Standard/Equipment | 腰・肩静止候補、首側はAの首で確認 |
| torso | C T03 R24 | Neck_Collar、Waist_Link、Shoulder_Socket_L/R と独立肩制御の移行待ち |
| arms | A/B Standard/Equipment | 肩静止候補、肘・手首規格待ち |
| arms | C A03 F1 | Shoulder_socket/lip と固定スイング機構、手首・肘規格待ち |
| legs | A/B Standard/Equipment | 腰静止候補、内部関節規格待ち |
| legs | C BirdLeg | Bird_Waist_Armor_01/02 と逆関節、腰適合・内部規格待ち |
| legs | D LowerBody_D | LegD_Waist_Upper/Lower とSLIDE、腰適合・内部規格待ち |
| booster | A/B/C（B03含む） | 背面共通規格未整備、各実接続面を計測する |
| weapon_l/r | A/BおよびK Katana | 手・前腕の規格未整備、二手占有・抜刀/納刀個別フレームを維持 |
既存全パーツの採用・置換は未完了。R02の首肩腰以外の規格は未確定。ゲーム/保存値/装備設定を変更しない。既存AP V4は位置補正機構であり、回転方向・接合面所有の実証に代用しない。
