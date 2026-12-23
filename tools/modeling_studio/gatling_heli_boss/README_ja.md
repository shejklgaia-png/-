# ガトリングヘリ型ボス 原本(形状候補)

- 状態: **形状候補・未承認**。ゲーム登録、main統合、面数削減はしていない。
- 種別: ボス専用機。独自リグ。全長 約6.1 m(ローターを除く)。
- 規則: 全四角面・flat・上限なしの編集原本。利用者の承認後に、別ファイルで20,000三角形以内へ削減する。
- 設計の正本: `design_sheet_r06.json`。審査の記録は `design_receipts.json`。不合格・条件付きの版も残す。
- 現在の候補: **R02**(`../gatling_heli_boss_r02.json`)。R01は、側面の肩の同心円が切れるため見送った版として残す(`generate_r01.py`)。
- 生成: `python3 generate.py ../gatling_heli_boss_r02.json`
- 検査: `measure.py`(寸法と独立点)、`kin.py`(可動の計算)、`clash.py`(Blenderで代表7姿勢×ローター24角度の接触)
- 正面は+Z(GLB)。関節: Body / MainRotor / TailRotor / ChinSensor / Gear / Shoulder / Elbow / Gun / Barrel / Muzzle / Strut_A〜C / Hose_00〜14(左右)
- 設定画は非公開のため、このリポジトリには置かない。
