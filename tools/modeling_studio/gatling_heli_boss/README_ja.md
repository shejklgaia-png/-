# ガトリングヘリ型ボス 原本

- 状態: **R04を原本として利用者が承認(2026-12-24)**。その後「ディテールの意向をはっきり」との指摘で、細部だけを直した**R05を新しい原本として利用者が承認(2026-12-24)**。R04・R05とも上書きしない。ゲーム用(19,937三角形)はR05から `game/` で別に作成し、**採用済み(2026-12-24)**。動作は `motion/` で作成し、4種は利用者が確認済み、撃破は未確認。ゲームへはv610で登録(`gheli_gate/`)。
- 完成品と見比べ: `docs/modeling_reviews/gatling_heli/`
- 種別: ボス専用機。独自リグ。全長 約6.1 m(ローターを除く)。
- 規則: 原本は全四角面・flat・上限なし。ゲーム用は別ファイルで20,000三角形以内。
- 設計の正本: `design_sheet_r12.json`(R05。細部19か所の役割・つながり・不合格条件は `detail_intent`)、R04は `design_sheet_r10.json`。審査の記録と、造形での差は `design_receipts.json`。不合格・条件付きの版も残す。
- 承認済みの原本: **R04**(`../gatling_heli_boss_r04.json`)。R02までは肩の2軸が同じ中心で重なっていたため、利用者の指摘で機構を作り直した。R03の肩と車輪の形は利用者が了承し、R04で前腕と機首を仕上げた。R05は形の大枠と関節をR04のまま保つ。旧版は `generate_r04.py`(設計票R10)、`generate_r01.py`、`generate_r03.py`(設計票R08、`kin_r08.py`)、`generate_r02.py`(設計票R06、`kin_r06.py`、`clash_r06.py`)。
- 肩: 胴体の二股の受け+前後方向のピン(`Shoulder`、外開き0〜30度)→ その外側の大型軸受け(`ShoulderPitch`、前後振り-45〜+30度)。2軸は別の場所にあり、重ならない。
- 車輪: 主輪は頬装甲の中、尾輪は尾部の溝へ格納(`Gear` X+75.8度、`TailGear` X-156.2度)。扉は休止=開。閉じる向きは 左の外扉Z-90・内扉Z+90・尾部Z-90、右は逆符号。
- 生成: `python3 generate.py ../gatling_heli_boss_r05.json`
- 検査: `measure.py`(寸法と独立点)、`kin.py`(可動の計算)、`clash.py`(Blenderで14姿勢×ローター24角度と、車輪の開閉25段階の接触)、`coplanar.py`(ちらつきの原因になる面の重なり)
- 前腕: 砲側の円弧装甲(砲の上下軸が中心)へ、肘側の覆いを重ねる。上28度〜下30度で隙間も接触もない。
- 正面は+Z(GLB)。関節: Body / MainRotor / TailRotor / ChinSensor / Gear / GearDoorOut / GearDoorIn / TailGear / TailDoor / Shoulder / ShoulderPitch / Elbow / Gun / Barrel / Muzzle / Strut_A〜C / Hose_00〜14(左右)
- 設定画は非公開のため、このリポジトリには置かない。
