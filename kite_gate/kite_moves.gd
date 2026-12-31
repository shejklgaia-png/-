extends RefCounted
## この戦闘の時間割。共通の戦闘の物理コマからだけ進める。1つの技は1つの動作で、機体は動作に書いてある
## 道筋(左・上・前・向き)をなぞる。相手との間合いだけを go の区間で伸び縮みさせる。
## 当てるのは実際の脚・翼・腕・胴だけ。前触れは構えと噴射の光と土煙で、床には何も描かない。
const Wind = preload("res://kite_gate/kite_wind.gd")
const Actor = preload("res://kite_gate/kite_actor.gd")
const Jets = preload("res://kite_gate/kite_jets.gd")
const Fx = preload("res://kite_gate/kite_ground_fx.gd")
const Tuning = preload("res://kite_gate/kite_tuning.gd")
const Scraps = preload("res://kite_gate/kite_scraps.gd")
const Shots = preload("res://quartet_gate/quartet_shots.gd")
const Chase = preload("res://scripts/sera_shield_chase.gd")
const COUNT := 24
## 予備動作を延ばす秒(本人「全体的に少し予備動作を長くして。少しね」)
const DRAW := 0.13
const GRAB := 10
## 錐揉み: 昇(15)で画面の外へ消え、間を置いて、画面の左右どちらかから穿(16)で突っ込む。当たると連(17)になる
const RISE := 15
const PIERCE := 16
const BORE := 17
## 連: この秒の間に、この回数当たる。最後の1回で吹き飛ばす
const BORE_TIME := 0.80       # 止まっている間を除いた、進む秒の合計。止まりを足すと1.5秒
const BORE_STOP := 0.05       # 当たるたびに、機体も自機もその場で止まる秒
const BORE_LAST := 0.12       # 12回目だけ長く止まる
const BORE_HITS := 12
## 消えてから突っ込むまで。欠片が落ちて静まり、カタカタ鳴り、止み、片側から風に押され、来る
const AWAY := {"shade": 0.40, "gust": 0.42, "dash": 0.92}
## 画面の左から来る時の動作。天面がいつも画面の方を向くように、左右を入れ替えてある
const TURNED := "・返"
const FAR := 28.0            # 突っ込んで来る始めの距離(m)。画面の外
## 仮想プレイヤー(tools/battle_bots)が、避け方の表を使う版
const REV := 3
const WHIFF := "天鉤・空振り"
const HOVER := "浮遊待機"
const ENTRY := "登場"
const ENTRY_FROM := 0.9
## この秒で足が床に着く。ここから斬れる
const ENTRY_LAND := 3.04
const DOUBLE := 8            # 返し斬り。点火した後だけの技
## 下半身がちぎれた後の姿。浮く待機は、残っている翼で変わる
const SEVER := "下半身破壊"
const BROKEN := {"l": "片翼折れ", "r": "片翼折れ・右"}
const BARE := "両翼折れ"
const DEAD := "撃破・半身"
const HUNG := {"both": "半身・浮遊", "l": "半身・片翼・右", "r": "半身・片翼", "": "半身・軽"}
## ちぎれて床へ落ちた後、背中と翼の噴射が本気で点いて体を引き上げる、動作の中の秒
const RELIGHT := 2.82
## 攻撃の後のよろけ。この間は向きを変えず、どこから斬られても効く
const REELS := ["よろけ・前", "よろけ・横", "よろけ・横・右", "よろけ・着地"]
## 脚で立つように作った動作を、下半身が無い時に低くする高さの上限(胴の節の高さ、m)。翼2枚、1枚、0枚
const HANG := [1.95, 2.0, 2.1]
const HANG_SOFT := 0.12
const SERA_RADIUS := 0.29
const LINK := 0.26
## 歩きと足踏みは、この速さの時に足が床に止まる
const WALK_SPEED := 2.2
const TURN_RATE := 1.047
const TURN_PACE := 1.6
## 宙の移動。欲しい速さとの差で傾き(TILT で追いつく速さ)、傾いた分だけ押される
const GLIDE := 4.6
## 間合いごとの、いたい距離(m)、目標の割合、そこから出す技。中と遠いは、横へ回りながら待つ
const ZONE_AT := [3.2, 6.6, 11.0]
const ZONE_AIM := [0.34, 0.38, 0.28]
const ZONE_MOVES := [[], [3, 5, 6, 7, 9, 19], [5, 6, 7, 8, 9]]
const RETREAT := 14
const MULE := 11
## 飛び抜けて人へ戻り、背中をさらす技。真後ろ(中心から約30度)に TAIL_TIME 秒いると、後ろ蹴りが出る
const TAILED := [5, 6, 7, 8, 12, 16, 17]
const TAIL_CONE := 0.870
const TAIL_REACH := 3.4
const TAIL_TIME := 0.10
const CLAWS := 12
## 下半身が無い時の技
const TWIN := 18            # 爪の二連。脚が無いので、バク転と突進へは続かない
const SLAP := 19
const MOW := 20
const WHEEL := 23
const SPRING := 24           # 身軽になった後の飛び退き。当たりは無く、離れた所からの技へつなぐ
## 両翼も無くなった後の、技の選ばれやすさ。同じ爪が続いて見えないよう、体の使い方が違う技を散らす
const BARE_ODDS := {10: 0.6, 13: 1.3, 18: 0.7, 19: 0.8, 20: 1.1, 21: 0.8, 22: 1.3, 23: 1.7}
## 近くに張り付かれている間は出ない技。まだ見せていない物が残っていれば、飛び退いて出しに行く
const FAR_ONES := [13, 22, 23]
## 両翼も無くなった後、1回出すごとに、その技が選ばれやすさに掛かる倍率。まだ出していない技が先に回って来る
const SEEN := 0.12
## 左右を入れ替えただけの技。続けて出さない
const KIN := {13: 22, 22: 13, 19: 21, 21: 19}
## 爪の二段の後、バク転の前に床を滑って追う速さ(m/秒)。誘導の強さはこの1つで決まる。
## 歩いて下がる相手には追いつき、ステップなら振り切れる速さにする。歩く速さを変えたら、ここだけ合わせ直す
const CHASE := 17.0
## 当たる何秒前まで、相手を見て向きと行き先を直すか。これより後の回避には付いて来ない
const CHASE_LOCK := 0.15
const CHASE_TURN := 1.6
const STRAFE := 4.2
const TILT := 6.0
const PULL := 2.6
const PUSH := 9.0
## 点火の光は、出る何秒前から細く灯るか
const PILOT := 0.24

## 時刻はすべて動作の中の秒。前=+Z、KITEの左=+X。
##  range 使う間合い / need 要る翼 "l" "r" "both" / ground 翼を失って床に立つ間だけ / side "back" 相手が背後にいる時だけ / fury 体力が半分を切ってから
##  weight 選ばれやすさ / rest 次までの間 / hold 溜めの止め。ここで少しだけ長く止まる事がある / wind 予備動作の終わり(hold と違う時だけ書く)
##  aim   [開始, 終了, 向き直る速さ(rad/s)]     lead 走り続ける相手の何秒先を狙うか     away 背中を相手へ向ける
##  go    道筋のうち、始めの時刻に相手を見て長さを決める区間 t。ほかの間は動作の道筋のまま進む
##        gap   間合いを d の幅へ直す(引いて助走を取る)
##        reach 時刻 at に、相手が機体の前 site(m)へ来るように進む(z 進む量の幅)
##        pass  相手の先 past まで抜ける
##        x     (reach と pass) 時刻 at に、相手が機体の中心から左へ x(m)の所に来るように、横へも踏み込む。腕を真横へ伸ばす技は、体の横で当てる
##        arc   横の曲がりは動作のまま、時刻 at に相手の所を通る
##        round 動作の曲がった道筋のまま進み、時刻 at に相手が前 site、左 x に来るように、near(横, 前)の幅で足りない分を足す
##              弧で戻って来る技は、from から till まで、その弧が相手を通る向きへ直す
##        over  相手の真上へ回り込む(speed m/s まで)
##  hit   [開始, 終了, 実体の線の組, 半径, 威力]     blow 受けると吹っ飛ぶ
##  shock [時刻, 部位, 届く半径, 威力] 床を打った所から走る衝撃波
##  open  [開始, 終了, 向き("back" 背中だけ / "any"), 斬られた時の倍率] 技の後の大きな隙
##  link  体力が半分を切った後、cut の時刻から続けて出すことがある技     then この技の後に必ず出す技の候補
##  burn  噴射 [開始, 終了, 強さ]
##  beat  [時刻, 起きること, 部位, 強さ]  strike 石片と土煙 / dust 土煙
##  skid  [開始, 終了, 部位の組, 強さ] 床を滑る間や、床すれすれを飛ぶ間の土煙     sweep [開始, 終了, 点] 床をなでる刃の土煙
##  tall  上へ伸びる技でカメラが引く高さ   pass 体がすり抜ける時間   air カメラが振り向かない時間   trail 軌跡を引く時間
const MOVES := {
    1: {"clip": "翼薙ぎ", "trip": [1.30, "よろけ・横"], "range": Vector2(0.0, 5.0), "need": "l", "weight": 1.1, "rest": 0.55, "hold": 0.62, "lead": 0.10,
        "aim": [[0.0, 0.70, 3.2]],
        "go": [{"kind": "round", "t": [0.72, 1.62], "at": 0.975, "site": 1.80, "x": 0.27, "near": Vector2(1.2, 1.7)}],
        "hit": [[0.90, 1.12, [["wing_l", "root_l"]], 0.26, 18]], "open": [1.36, 2.12, "back", 1.6], "link": [2], "cut": 1.84,
        "burn": [[0.72, 1.18, 0.9]], "beat": [[0.40, "dust", "Foot_L", 0.6], [0.76, "dust", "Foot_L", 0.8]], "sweep": [0.86, 1.08, "wing_l"], "skid": [[1.20, 1.54, ["Foot_L", "Foot_R"], 0.5]],
        "pass": [[0.60, 1.90]], "air": [[0.98, 1.36]], "trail": [[0.80, 1.22]]},
    2: {"clip": "翼薙ぎ・右", "trip": [1.30, "よろけ・横・右"], "range": Vector2(0.0, 5.0), "need": "r", "weight": 1.1, "rest": 0.55, "hold": 0.62, "lead": 0.10,
        "aim": [[0.0, 0.70, 3.2]],
        "go": [{"kind": "round", "t": [0.72, 1.62], "at": 0.975, "site": 1.80, "x": -0.27, "near": Vector2(1.2, 1.7)}],
        "hit": [[0.90, 1.12, [["wing_r", "root_r"]], 0.26, 18]], "open": [1.36, 2.12, "back", 1.6], "link": [1], "cut": 1.84,
        "burn": [[0.72, 1.18, 0.9]], "beat": [[0.40, "dust", "Foot_R", 0.6], [0.76, "dust", "Foot_R", 0.8]], "sweep": [0.86, 1.08, "wing_r"], "skid": [[1.20, 1.54, ["Foot_L", "Foot_R"], 0.5]],
        "pass": [[0.60, 1.90]], "air": [[0.98, 1.36]], "trail": [[0.80, 1.22]]},
    3: {"clip": "杭落とし", "legs": true, "lead": 0.35, "tall": 4.4, "range": Vector2(1.6, 9.0), "weight": 0.9, "rest": 0.50, "hold": 0.90,
        "aim": [[0.0, 1.00, 3.0]],
        "go": [{"kind": "reach", "t": [0.42, 1.18], "at": 1.18, "site": 0.12, "z": Vector2(0.0, 8.8)}],
        "hit": [[1.06, 1.19, [["knee_r", "foot_r"]], 0.24, 64]], "shock": [1.18, "foot_r", 1.7, 40], "open": [1.32, 2.30, "any", 1.3],
        "burn": [[0.42, 0.70, 0.9], [1.00, 1.16, 1.0], [1.84, 1.96, 0.5], [2.26, 2.50, 0.8]], "beat": [[0.44, "dust", "Foot_L", 0.8], [2.30, "dust", "Foot_R", 0.7]],
        "pass": [[0.50, 1.40]], "air": [], "trail": [[1.02, 1.18]]},
    4: {"clip": "二段蹴り", "legs": true, "range": Vector2(0.0, 3.8), "weight": 0.9, "rest": 0.55, "hold": 0.48,
        "aim": [[0.0, 0.52, 3.0], [0.80, 1.00, 3.4]],
        "go": [{"kind": "reach", "t": [0.54, 0.78], "at": 0.66, "site": 2.0, "x": 0.95, "z": Vector2(0.0, 2.6)},
            {"kind": "reach", "t": [1.02, 1.34], "at": 1.14, "site": 1.9, "x": -0.95, "z": Vector2(0.0, 2.8)}],
        "hit": [[0.58, 0.74, [["knee_l", "foot_l"]], 0.22, 8], [1.05, 1.26, [["knee_r", "foot_r"]], 0.24, 9]], "link": [1, 2], "cut": 1.56,
        "burn": [[0.54, 0.68, 0.7], [1.02, 1.22, 0.8]], "beat": [[0.30, "dust", "Foot_R", 0.5], [0.98, "dust", "Foot_L", 0.5]],
        "pass": [[0.50, 1.50]], "air": [], "trail": [[0.58, 0.72], [1.05, 1.24]]},
    5: {"clip": "通過斬り", "trip": [1.88, "よろけ・着地"], "lead": 0.42, "range": Vector2(5.0, 18.0), "need": "both", "weight": 1.2, "rest": 0.45, "hold": 0.84,
        "aim": [[0.00, 0.90, 2.4], [3.24, 3.94, 3.0]],
        "go": [{"kind": "gap", "t": [0.13, 0.90], "d": Vector2(8.0, 11.0)},
            {"kind": "pass", "t": [0.92, 2.02], "past": 6.4, "z": Vector2(12.5, 18.5)}],
        "hit": [[1.07, 1.51, [["wing_l", "root_l"], ["wing_r", "root_r"], ["body", "nose"]], 0.24, 34]], "blow": true, "open": [1.94, 3.14, "back", 1.8],
        "burn": [[0.50, 0.90, 0.5], [0.92, 1.47, 1.0], [1.61, 1.85, 0.5], [3.10, 3.44, 0.5]], "beat": [[0.93, "dust", "Pelvis", 0.9], [1.92, "strike", "Foot_L", 0.7]],
        "skid": [[1.05, 1.51, ["Shell", "Nose"], 0.62], [1.94, 2.29, ["Foot_L", "Foot_R"], 0.5]], "pass": [[0.25, 2.27]], "air": [[0.92, 1.61]], "trail": [[1.04, 1.49]]},
    6: {"clip": "弧斬り", "trip": [2.14, "よろけ・着地"], "lead": 0.40, "wind": 0.94, "range": Vector2(4.0, 13.0), "need": "r", "weight": 1.0, "rest": 0.45,
        "aim": [[0.00, 0.97, 2.4], [3.47, 4.06, 3.0]],
        "go": [{"kind": "drift", "t": [0.12, 0.98], "d": Vector2(8.6, 9.6)}, {"kind": "arc", "t": [1.00, 2.40], "at": 1.46, "z": Vector2(9.0, 20.0)}],
        "hit": [[1.20, 1.68, [["wing_r", "root_r"], ["body", "nose"]], 0.26, 36]], "open": [2.20, 3.30, "back", 1.8],
        "burn": [[0.59, 0.99, 0.5], [1.00, 1.62, 1.0], [1.76, 2.02, 0.5], [3.28, 3.60, 0.5]], "beat": [[1.02, "dust", "Pelvis", 0.8], [2.18, "strike", "Foot_L", 0.7]],
        "skid": [[1.24, 1.62, ["Shell"], 0.40], [2.20, 2.46, ["Foot_L", "Foot_R"], 0.5]], "sweep": [1.21, 1.64, "wing_r"], "pass": [[0.25, 2.51]], "air": [[1.04, 1.76]], "trail": [[1.18, 1.68]]},
    7: {"clip": "弧斬り・右", "trip": [2.14, "よろけ・着地"], "lead": 0.40, "wind": 0.94, "range": Vector2(4.0, 13.0), "need": "l", "weight": 1.0, "rest": 0.45,
        "aim": [[0.00, 0.97, 2.4], [3.47, 4.06, 3.0]],
        "go": [{"kind": "drift", "t": [0.12, 0.98], "d": Vector2(8.6, 9.6)}, {"kind": "arc", "t": [1.00, 2.40], "at": 1.46, "z": Vector2(9.0, 20.0)}],
        "hit": [[1.20, 1.68, [["wing_l", "root_l"], ["body", "nose"]], 0.26, 36]], "open": [2.20, 3.30, "back", 1.8],
        "burn": [[0.59, 0.99, 0.5], [1.00, 1.62, 1.0], [1.76, 2.02, 0.5], [3.28, 3.60, 0.5]], "beat": [[1.02, "dust", "Pelvis", 0.8], [2.18, "strike", "Foot_R", 0.7]],
        "skid": [[1.24, 1.62, ["Shell"], 0.40], [2.20, 2.46, ["Foot_L", "Foot_R"], 0.5]], "sweep": [1.21, 1.64, "wing_l"], "pass": [[0.25, 2.51]], "air": [[1.04, 1.76]], "trail": [[1.18, 1.68]]},
    8: {"clip": "返し斬り", "trip": [3.28, "よろけ・着地"], "lead": 0.42, "range": Vector2(5.0, 16.0), "need": "both", "fury": true, "weight": 2.4, "rest": 0.45, "hold": 0.79,
        "aim": [[0.00, 0.82, 2.4], [1.46, 2.14, 3.4], [4.60, 5.28, 3.0]],
        "go": [{"kind": "gap", "t": [0.13, 0.82], "d": Vector2(8.0, 11.0)},
            {"kind": "pass", "t": [0.87, 1.42], "past": 4.5, "z": Vector2(9.5, 16.0)},
            {"kind": "round", "t": [1.84, 3.40], "at": 2.56, "site": 0.0, "x": 0.0, "near": Vector2(2.5, 5.0), "from": 1.42, "till": 2.14}],
        "hit": [[0.98, 1.38, [["wing_l", "root_l"], ["wing_r", "root_r"], ["body", "nose"]], 0.24, 34],
            [2.36, 2.80, [["wing_l", "root_l"], ["wing_r", "root_r"], ["body", "nose"]], 0.26, 34]], "blow": true, "open": [3.34, 4.50, "back", 1.8],
        "burn": [[0.50, 0.85, 0.5], [0.87, 1.46, 1.0], [1.46, 1.96, 0.7], [1.96, 2.74, 1.0], [2.94, 3.18, 0.5], [4.46, 4.80, 0.5]],
        "beat": [[0.88, "dust", "Pelvis", 0.9], [3.32, "strike", "Foot_L", 0.7]],
        "skid": [[1.00, 1.34, ["Shell", "Nose"], 0.62], [2.40, 2.74, ["Shell", "Nose"], 0.62], [3.34, 3.66, ["Foot_L", "Foot_R"], 0.5]],
        "pass": [[0.25, 3.65]], "air": [[0.87, 1.46], [2.26, 2.80]], "trail": [[0.96, 2.80]]},
    9: {"clip": "逆落とし", "trip": [2.52, "よろけ・前"], "lead": 0.18, "wind": 0.70, "range": Vector2(0.0, 14.0), "need": "both", "weight": 0.6, "rest": 0.50,
        "aim": [[0.00, 0.76, 2.4], [1.22, 1.58, 60.0]],
        "go": [{"kind": "over", "t": [0.88, 1.58], "site": 1.72, "speed": 17.0}],
        "hit": [[2.11, 2.23, [["elbow_r", "hand_r"], ["body", "elbow_r"]], 0.30, 38]], "shock": [2.24, "hand_r", 2.0, 16], "blow": true, "open": [2.51, 3.36, "any", 1.4],
        "burn": [[0.43, 0.70, 0.6], [0.72, 1.22, 1.0], [1.72, 2.09, 1.0], [3.36, 3.66, 0.7]], "beat": [[0.73, "dust", "Pelvis", 1.0]],
        "pass": [[0.26, 2.56]], "air": [], "trail": [[1.92, 2.22]]},
    10: {"clip": "天鉤", "trip": [3.14, "よろけ・前"], "tall": 4.4, "range": Vector2(1.2, 5.0), "weight": 0.5, "rest": 0.70, "hold": 0.70,
        "aim": [[0.00, 0.78, 2.6]],
        "go": [{"kind": "reach", "t": [0.82, 1.17], "at": 1.06, "site": 1.80, "x": -1.18, "z": Vector2(0.0, 4.4)}],
        "hit": [], "grab": [1.00, 1.17, 0.20], "throw": 2.70, "damage": 48, "open": [1.42, 2.36, "any", 1.4],
        "burn": [[0.82, 1.02, 0.8], [1.55, 2.14, 1.0], [2.45, 2.68, 1.0]],
        "beat": [[0.58, "dust", "Foot_R", 0.5], [1.54, "dust", "Pelvis", 0.8], [2.70, "strike", "Hand_R", 1.6], [2.72, "dust", "Hand_R", 1.2]],
        "pass": [[0.80, 3.72]], "air": [[1.47, 2.82]], "trail": [[1.65, 2.00]]},
    11: {"clip": "後ろ蹴り", "legs": true, "range": Vector2(0.0, 3.6), "side": "back", "weight": 1.5, "rest": 0.55, "hold": 0.44, "away": true,
        "aim": [[0.0, 0.48, 3.6]],
        "go": [{"kind": "round", "t": [0.44, 0.80], "at": 0.64, "site": -1.90, "x": -1.40, "near": Vector2(0.8, 1.4)}],
        "hit": [[0.63, 0.76, [["knee_r", "foot_r"]], 0.26, 12]], "open": [0.84, 1.62, "any", 1.5],
        "burn": [[0.52, 0.70, 0.9]], "beat": [[0.30, "dust", "Foot_L", 0.5]],
        "pass": [[0.50, 1.10]], "air": [], "trail": [[0.54, 0.70]]},
    12: {"clip": "爪の連打", "legs": true, "wind": 1.04, "range": Vector2(0.0, 4.6), "weight": 1.7, "rest": 0.40, "hold": 2.36, "tall": 4.4,
        "aim": [[0.0, 1.04, 3.2], [1.32, 1.50, 4.0], [2.20, 2.40, 3.4], [2.91, 3.37, 4.4], [5.65, 6.32, 3.0]],
        "go": [{"kind": "reach", "t": [1.06, 1.27], "at": 1.26, "site": 1.45, "x": -1.75, "z": Vector2(0.0, 2.2)},
            {"kind": "reach", "t": [1.43, 1.63], "at": 1.62, "site": 1.45, "x": 1.75, "z": Vector2(0.0, 1.7)},
            {"kind": "chase", "t": [2.40, 2.85], "at": 2.84, "site": 1.90, "x": 1.05},
            {"kind": "pass", "t": [3.37, 4.47], "past": 6.4, "z": Vector2(8.0, 18.0)}],
        "hit": [[1.21, 1.34, [["elbow_r", "hand_r"]], 0.26, 10], [1.57, 1.70, [["elbow_l", "hand_l"]], 0.26, 10], [2.81, 2.95, [["knee_l", "foot_l"]], 0.24, 15],
            [3.47, 3.93, [["body", "nose"], ["wing_l", "root_l"], ["wing_r", "root_r"]], 0.26, 27]], "blow": 3,
        "open": [4.43, 5.55, "back", 1.7],
        "burn": [[2.38, 3.07, 1.0], [3.37, 3.89, 1.0], [4.07, 4.33, 0.5], [5.53, 5.87, 0.5]],
        "beat": [[1.26, "dust", "Foot_L", 0.5], [1.60, "dust", "Foot_R", 0.5], [2.40, "dust", "Foot_L", 0.9], [2.83, "dust", "Foot_R", 0.9], [4.41, "strike", "Foot_L", 0.7]],
        "skid": [[1.66, 1.90, ["Foot_R"], 0.45], [2.42, 2.82, ["Foot_R"], 0.62], [3.73, 3.93, ["Shell", "Nose"], 0.62], [4.43, 4.77, ["Foot_L", "Foot_R"], 0.5]],
        "pass": [[1.10, 4.77]], "air": [[2.89, 4.27]], "trail": [[1.14, 1.33], [1.51, 1.69], [2.77, 3.11], [3.45, 3.93]]},
    13: {"clip": "低い突進", "trip": [1.50, "よろけ・前"], "lead": 0.30, "range": Vector2(2.6, 60.0), "bare": true, "weight": 2.4, "rest": 0.40, "hold": 0.66,
        "aim": [[0.0, 0.72, 3.0], [2.44, 2.86, 3.0]],
        "go": [{"kind": "pass", "t": [0.78, 1.86], "at": 1.10, "past": 4.6, "x": -1.70, "z": Vector2(7.5, 16.0)}],
        "hit": [[0.90, 1.40, [["elbow_r", "hand_r"], ["body", "elbow_r"], ["hood", "body"], ["root_l", "root_r"]], 0.28, 38]], "blow": true, "open": [1.52, 2.44, "back", 1.8],
        "burn": [[0.50, 0.76, 0.4], [0.78, 1.32, 1.0], [2.40, 2.84, 0.6]], "beat": [[0.40, "dust", "Foot_R", 0.6], [0.79, "strike", "Foot_R", 0.7], [2.90, "dust", "Foot_L", 0.6]],
        "skid": [[0.90, 1.34, ["Foot_R"], 0.5], [1.46, 1.84, ["Foot_L", "Foot_R"], 0.6]], "pass": [[0.70, 1.95]], "air": [[0.78, 1.36]], "trail": [[1.18, 1.48]]},
    14: {"clip": "離脱", "range": Vector2(0.0, 4.2), "need": "both", "weight": 0.0, "rest": 0.10, "then": [5, 6, 7, 8, 9],
        "aim": [[0.0, 1.10, 2.4]], "go": [], "hit": [],
        "burn": [[0.18, 0.62, 1.0]], "beat": [[0.20, "dust", "Foot_L", 0.9], [0.22, "dust", "Foot_R", 0.9]],
        "pass": [[0.10, 1.10]], "air": [], "trail": []},
    15: {"clip": "錐揉み・昇", "tall": 4.4, "range": Vector2(0.0, 60.0), "need": "one", "fury": true, "weight": 0.0, "rest": 0.0,
        "aim": [[0.00, 0.73, 2.4]], "go": [], "hit": [],
        "burn": [[0.41, 0.78, 0.4], [0.80, 1.95, 1.0]], "beat": [[0.82, "dust", "Pelvis", 0.9], [0.94, "dust", "Pelvis", 0.7]],
        "pass": [[0.24, 2.05]], "air": [[0.82, 2.05]], "trail": [[0.90, 1.95]]},
    16: {"clip": "錐揉み・穿", "trip": [1.24, "よろけ・着地"], "sided": true, "range": Vector2(0.0, 60.0), "need": "one", "fury": true, "weight": 0.0, "rest": 0.55,
        "aim": [[3.60, 4.30, 3.0]],
        "go": [{"kind": "pass", "t": [0.0, 1.62], "past": 7.5, "z": Vector2(20.0, 60.0)}],
        "hit": [[0.0, 0.84, [["body", "nose"]], 0.50, 60]], "blow": true, "open": [1.50, 3.50, "back", 1.8],
        "burn": [[0.0, 0.86, 1.0], [0.95, 1.20, 0.5], [3.50, 3.86, 0.5]], "beat": [[1.28, "strike", "Foot_L", 0.9]],
        "skid": [[0.30, 0.80, ["Shell"], 0.9], [1.28, 1.60, ["Foot_L", "Foot_R"], 0.6]], "pass": [[0.0, 4.00]], "air": [[0.0, 1.00]], "trail": [[0.0, 0.86]]},
    17: {"clip": "錐揉み・連", "trip": [1.62, "よろけ・着地"], "sided": true, "range": Vector2(0.0, 60.0), "need": "one", "fury": true, "weight": 0.0, "rest": 0.55, "tick": 6, "last": 38, "marks": ["nose", "body"],
        "aim": [[4.05, 4.70, 3.0]], "go": [], "hit": [], "blow": true, "open": [1.90, 3.92, "back", 1.8],
        "burn": [[0.00, 1.06, 1.0], [1.25, 1.54, 0.5], [3.92, 4.28, 0.5]], "beat": [[0.82, "dust", "Shell", 1.0], [1.66, "strike", "Foot_L", 0.9]],
        "skid": [[0.05, 0.80, ["Shell"], 0.8], [1.66, 1.98, ["Foot_L", "Foot_R"], 0.6]], "pass": [[0.00, 4.40]], "air": [[0.00, 1.20]], "trail": [[0.00, 1.10]]},
    18: {"clip": "爪の連打", "name": "爪の二連", "trip": [1.80, "よろけ・横"], "torn": true, "wind": 1.04, "range": Vector2(0.0, 4.6), "weight": 1.5, "rest": 0.40, "hold": 0.98, "tall": 4.4,
        "aim": [[0.0, 1.04, 3.2], [1.32, 1.50, 4.0]],
        "go": [{"kind": "reach", "t": [1.06, 1.27], "at": 1.26, "site": 1.45, "x": -1.75, "z": Vector2(0.0, 2.2)},
            {"kind": "reach", "t": [1.43, 1.63], "at": 1.62, "site": 1.45, "x": 1.75, "z": Vector2(0.0, 1.7)}],
        "hit": [[1.21, 1.34, [["elbow_r", "hand_r"]], 0.26, 12], [1.57, 1.70, [["elbow_l", "hand_l"]], 0.26, 12]],
        "burn": [[1.06, 1.30, 0.7], [1.43, 1.66, 0.7]], "beat": [], "pass": [[1.10, 1.80]], "air": [], "trail": [[1.14, 1.33], [1.51, 1.69]]},
    19: {"clip": "平手落とし", "trip": [1.46, "よろけ・横"], "torn": true, "wind": 0.90, "range": Vector2(0.0, 6.4), "weight": 1.2, "rest": 0.45, "hold": 0.84, "tall": 3.6,
        "aim": [[0.0, 0.92, 3.0]],
        "go": [{"kind": "reach", "t": [0.86, 1.12], "at": 1.10, "site": 1.10, "x": 0.0, "z": Vector2(0.0, 5.2)}],
        "hit": [[1.02, 1.13, [["elbow_r", "hand_r"]], 0.30, 34]], "shock": [1.10, "hand_r", 1.9, 16], "blow": true,
        "burn": [[0.30, 0.70, 0.5], [0.90, 1.10, 1.0]], "beat": [[1.10, "strike", "Hand_R", 1.2]],
        "pass": [[0.80, 1.46]], "air": [], "trail": [[0.98, 1.14]]},
    20: {"clip": "床払い", "trip": [1.70, "よろけ・横"], "bare": true, "torn": true, "wind": 0.90, "range": Vector2(0.0, 4.4), "weight": 1.3, "rest": 0.45, "hold": 0.84,
        "aim": [[0.0, 0.92, 3.2]],
        "go": [{"kind": "reach", "t": [0.86, 1.22], "at": 1.12, "site": 1.35, "z": Vector2(0.0, 3.2)}],
        "hit": [[1.02, 1.42, [["elbow_r", "hand_r"], ["elbow_l", "hand_l"]], 0.26, 30]], "blow": true,
        "burn": [[0.90, 1.45, 0.9]], "beat": [], "skid": [[1.02, 1.40, ["Hand_R", "Hand_L"], 0.45]],
        "pass": [[0.90, 1.70]], "air": [], "trail": [[1.00, 1.50]]},
    21: {"clip": "平手落とし・左", "trip": [1.46, "よろけ・横・右"], "bare": true, "torn": true, "wind": 0.90, "range": Vector2(0.0, 6.4), "weight": 1.2, "rest": 0.45, "hold": 0.84, "tall": 3.6,
        "aim": [[0.0, 0.92, 3.0]],
        "go": [{"kind": "reach", "t": [0.86, 1.12], "at": 1.10, "site": 1.10, "x": 0.0, "z": Vector2(0.0, 5.2)}],
        "hit": [[1.02, 1.13, [["elbow_l", "hand_l"]], 0.30, 34]], "shock": [1.10, "hand_l", 1.9, 16], "blow": true,
        "burn": [[0.30, 0.70, 0.5], [0.90, 1.10, 1.0]], "beat": [[1.10, "strike", "Hand_L", 1.2]],
        "pass": [[0.80, 1.46]], "air": [], "trail": [[0.98, 1.14]]},
    22: {"clip": "低い突進・左", "trip": [1.50, "よろけ・前"], "lead": 0.30, "range": Vector2(2.6, 60.0), "bare": true, "weight": 2.4, "rest": 0.40, "hold": 0.66,
        "aim": [[0.0, 0.72, 3.0], [2.44, 2.86, 3.0]],
        "go": [{"kind": "pass", "t": [0.78, 1.86], "at": 1.10, "past": 4.6, "x": 1.70, "z": Vector2(7.5, 16.0)}],
        "hit": [[0.90, 1.40, [["elbow_l", "hand_l"], ["body", "elbow_l"], ["hood", "body"], ["root_l", "root_r"]], 0.28, 38]], "blow": true, "open": [1.52, 2.44, "back", 1.8],
        "burn": [[0.50, 0.76, 0.4], [0.78, 1.32, 1.0], [2.40, 2.84, 0.6]], "beat": [[0.79, "strike", "Hand_L", 0.5]],
        "pass": [[0.70, 1.95]], "air": [[0.78, 1.36]], "trail": [[1.18, 1.48]]},
    23: {"clip": "転輪爪", "trip": [1.92, "よろけ・横"], "lead": 0.20, "bare": true, "torn": true, "wind": 0.92, "range": Vector2(1.6, 10.0), "weight": 1.7, "rest": 0.45, "hold": 0.84, "tall": 4.4,
        "aim": [[0.0, 0.90, 3.0]],
        "go": [{"kind": "pass", "t": [0.92, 1.95], "at": 1.20, "past": 3.6, "z": Vector2(6.0, 14.0)}],
        "hit": [[1.02, 1.60, [["elbow_r", "hand_r"], ["elbow_l", "hand_l"]], 0.28, 36]], "blow": true,
        "burn": [[0.16, 0.50, 0.7], [0.90, 1.50, 1.0]], "beat": [[1.21, "strike", "Hand_R", 0.7], [1.47, "strike", "Hand_L", 0.7]],
        "pass": [[0.80, 1.95]], "air": [[0.92, 1.60]], "trail": [[1.00, 1.60]]},
    24: {"clip": "飛び退き・軽", "name": "飛び退き", "bare": true, "torn": true, "range": Vector2(0.0, 3.6), "weight": 0.0, "rest": 0.22, "then": [13, 22, 23],
        "aim": [[0.0, 1.10, 2.6]], "go": [], "hit": [],
        "burn": [[0.14, 0.56, 1.0]], "beat": [[0.18, "dust", "Hand_L", 0.8], [0.20, "dust", "Hand_R", 0.8]],
        "pass": [[0.10, 1.00]], "air": [], "trail": []},
}
## 空を切った後の手は床へ刺さる。そこで起きること
const WHIFF_BEAT := [[1.27, "strike", "Hand_R", 1.4], [1.88, "dust", "Hand_R", 0.6], [2.34, "dust", "Hand_R", 0.7]]
## 落ちてきた足が床に着く、動作の中の秒
const LANDS := {"下半身破壊": 0.60, "片翼折れ": 0.48, "片翼折れ・右": 0.48, "両翼折れ": 0.46, "撃破・半身": 2.74}
const GRAVITY := 26.0
## 壊れる、よろける、倒れる動作の中で、床に起きること
const HURT_BEATS := {
    "下半身破壊": [[0.60, "strike", "Stump_W", 1.4], [0.68, "dust", "Hand_L", 0.7], [0.92, "strike", "Stump_W", 0.6], [2.22, "strike", "Stump_W", 0.6], [2.88, "dust", "Stump_W", 1.8], [2.98, "dust", "Stump_W", 1.4]],
    "片翼折れ": [[0.50, "strike", "Hand_R", 1.1], [0.82, "dust", "Hand_R", 0.6], [1.62, "dust", "Hand_R", 1.1]],
    "片翼折れ・右": [[0.50, "strike", "Hand_L", 1.1], [0.82, "dust", "Hand_L", 0.6], [1.62, "dust", "Hand_L", 1.1]],
    "両翼折れ": [[0.46, "strike", "Shell", 1.5], [0.80, "dust", "Shell", 0.8], [1.62, "strike", "Hand_L", 0.4], [1.68, "strike", "Hand_R", 0.4], [2.78, "dust", "Stump_W", 1.4]],
    "よろけ・前": [[0.27, "strike", "Hand_R", 0.6], [0.31, "strike", "Hand_L", 0.5], [0.90, "dust", "Hand_L", 0.6], [1.60, "dust", "Stump_W", 1.0]],
    "よろけ・横": [[0.36, "strike", "Hand_R", 0.9], [0.72, "dust", "Hand_R", 0.5], [1.06, "dust", "Hand_R", 0.8]],
    "よろけ・横・右": [[0.36, "strike", "Hand_L", 0.9], [0.72, "dust", "Hand_L", 0.5], [1.06, "dust", "Hand_L", 0.8]],
    "よろけ・着地": [[0.24, "strike", "Stump_W", 0.9], [0.31, "dust", "Hand_L", 0.6], [0.52, "strike", "Stump_W", 0.5], [1.70, "strike", "Stump_W", 0.5], [2.12, "dust", "Stump_W", 1.2]],
    "撃破・半身": [[2.74, "strike", "Shell", 1.6], [2.78, "dust", "Stump_W", 1.4], [3.02, "dust", "Shell", 0.7]]}
## 盾で受け続ける相手には、振り終わりから崩しへつなぐ。先頭から順に、間合いに合う方を出す
const BREAKERS := [10, 3, 19]
## つかんだ瞬間と叩きつけた瞬間だけ、機体が止まる秒
const BITE := 0.05
## 振った物が当たった時に、触れた姿勢で止まる秒数
const TOUCH := 0.05
const SLAM := 0.09

var id := 0
var phase := "stopped"
var passing := false
var trailing := false
var airborne := false
var dirty := true
var clip := HOVER
var clip_time := 0.0
var link := 1.0
var lift := 0.0
## 加減速で傾く角度(前, 右)
var tilt := Vector2.ZERO
## 発光部の明るさ
var lamp := 1.0
## 自動で技を選ぶか。技デバッグで1技ずつ見る時に切る
var automatic := true
## つかんでいる間、相手を持つ右手の位置(世界)
var holding := false
var wind: Wind

var _root: Node3D
var _actor: Actor
var _jets: Jets
var _wing_jets: Jets          # 背中の炎。点火した後だけ
var _ground: Fx
var _quake: Fx
var _m: Dictionary = {}
## 登場の間、的の場所から見た機体のずれ
var shift := Vector3.ZERO
## 強い着地があった所。戦闘側が読んで画面を縦に揺らし、消す
var jolts: Array[Array] = []
## 下半身が付いているか。戦闘側が書く
var legs := true
## 下半身が無くなってから、背中と翼の噴射が燃え続けている
var furious := false
## 脚で立つ動作を、下半身の無い体の高さまで下げる量。姿勢の混ぜと同じ割合で動く
var drop := 0.0
var _drop_from := 0.0
var _chain := 0
var _forced: Array = []
## 次に戦う間合い。0 近い / 1 中 / 2 遠い。近い技が続いたら自分から離れ、離れたら回り込んでから斬り込む
var _zone := 0
var _spell := [0.0, 0.0, 0.0]
var _near_run := 0
var _orbit := 1.0
var _shown := {}           # 両翼も無くなってから、どの技を何回出したか
var _backed := 9            # 前に飛び退いてから、いくつ技を出したか
var _held := 0.0
var _tail := 0.0
var _hold_done := false
var _wave := -1.0
var _wave_at := Vector3.ZERO
var _behind := false
var _wait := 0.0
var _stage_t := 0.0
var _queued := 0
var _over := false
var _link_time := LINK
## 動作の「前」が向いている世界の向き
var _base := 0.0
var _leg := -1
var _reach := Vector3.ZERO
var _aslant := Vector3.ZERO
var _spent := {}
var _missed := false
var _caught := false
var _stall := 0.0
var _jolt := 0.0
var _takeoff := 0.0
var _skid := 0.0
var _reaction: Array[Dictionary] = []
var _step := -1
var _step_t := 0.0
var _fold := INF
var _sink := 0.0
var _drift := Vector3.ZERO
## 技の中で進んでいる速さ。止められた時に、その勢いで少し流れる
var _pace := Vector3.ZERO
var _push := Vector3.ZERO
var _recent: Array[int] = []
var _blocked := 0.0       # 最近、盾で受けられた数。毎秒0.12ずつ忘れる
var _parried := false     # 今の技を受けられたか
var _still := 0.0
var _player_last := Vector3.INF
var _player_run := Vector3.ZERO
var _player_walk := Vector3.ZERO
var _chase := Vector3.ZERO
var _wing := {"l": true, "r": true}
var _was := {"l": true, "r": true, "legs": true}
var _rng := RandomNumberGenerator.new()
## 錐揉み。次に使えるまでの秒、消えてからの秒、来る側(画面の右が +1)、機体が的の場所から離れて飛ぶ間の、本当の場所
var _next_rise := 0.0
var _away_t := 0.0
var _next_rise_count := 0       # 錐揉みを出した回数
var _side := 1.0
var _afar := false
var _ghost := Vector3.ZERO
var _anchor := Vector3.ZERO
## 戦闘側が毎コマ書く、画面の右の向き(床の上)
var screen_right := Vector3.RIGHT
var scraps: Scraps
## 盾が割れた相手への追撃。向き直ってから始める
const HUNT_FACING := 0.9
var chase := Chase.new()

func setup(world: Node3D, target: Node3D, actor: Actor, floor_origin: Vector3) -> void:
    _root = target
    _actor = actor
    # 炎も石片も機体の下に置く。枠線より後に描かれ、機体の線が上に出ない
    _jets = Jets.new([_actor.joints.Foot_L, _actor.joints.Foot_R] as Array[Node3D])
    Shots.under(_jets, _actor.model)
    # 背中の排気口から、上と後ろへなびく。正面からも、後半に入った事が見える
    _wing_jets = Jets.new([_actor.joints.VentBar_L, _actor.joints.VentBar_R] as Array[Node3D], Vector3(0.0, 0.04, -0.05), true, 0.15, 1.7)
    Shots.under(_wing_jets, _actor.model)
    _ground = Fx.new(1.7 + SERA_RADIUS, 0.45)
    _quake = Fx.new(2.7 + SERA_RADIUS, 0.70)
    world.add_child(_ground)
    world.add_child(_quake)
    wind = Wind.new()
    wind.name = "KiteIronScraps"
    world.add_child(wind)
    wind.prepare_arena(floor_origin)
    scraps = Scraps.new()
    world.add_child(scraps)
    scraps.lay(floor_origin)
    _rng.randomize()

## 高い所から飛んで来て、空中で騎士になり、床に降り立ってから構える
func begin() -> void:
    if phase == "stopped":
        phase = "entry"
        passing = true
        _show(ENTRY, ENTRY_FROM, 0.001)
        link = 1.0
        _place_entry(ENTRY_FROM)

## 登場が見えている間の、床に立って待つ姿を隠すための置き場所。始まる前に戦闘側から呼ぶ
func lie_in_wait() -> void:
    _show(ENTRY, ENTRY_FROM, 0.001)
    link = 1.0
    _place_entry(ENTRY_FROM)

func _place_entry(t: float) -> void:
    var at := _actor.clip_point(ENTRY, t, "ride")
    shift = Vector3(at.x, 0.0, at.z)
    lift = at.y
    dirty = true

func _enter(dt: float) -> void:
    var t0 := clip_time
    _show(ENTRY, minf(clip_time + dt, _actor.clip_length(ENTRY)))
    _place_entry(clip_time)
    passing = clip_time < ENTRY_LAND
    if t0 < ENTRY_LAND and clip_time >= ENTRY_LAND:
        _beat("strike", "Foot_L", 1.0)
        _beat("dust", "Foot_R", 0.8)
    if clip_time >= _actor.clip_length(ENTRY):
        shift = Vector3.ZERO
        _idle(0.5)

## 登場の途中で、まだ斬れない高さにいるか
func arriving() -> bool:
    return phase == "stopped" and clip == ENTRY or phase == "entry" and clip_time < ENTRY_LAND

func title() -> String:
    return ("追撃 " if chase.live else "") + ("錐揉み十二連" if id >= RISE and id <= BORE or phase == "away" else name_of(id))

static func name_of(n: int) -> String:
    return "錐揉み十二連" if n == RISE else MOVES[n].get("name", MOVES[n].clip) if MOVES.has(n) else ""

func stop() -> void:
    if _jets != null:
        _jets.quiet()
        _wing_jets.quiet()
        _ground.reset()
        _quake.reset()
        scraps.quiet()
    phase = "stopped"
    id = 0
    passing = false
    trailing = false
    airborne = false
    holding = false
    _queued = 0
    _reaction.clear()

## SERAが倒れた後。今の動作を最後まで出し終え、あとは静かに見下ろす
func stand_down() -> void:
    _over = true
    _queued = 0
    if phase == "stage":
        _idle(0.0)

## 技デバッグ: 今の動きが終わりしだい、この技を1回だけ出す
func select_attack(n: int) -> void:
    if MOVES.has(n) and phase != "stopped":
        automatic = false
        _queued = n
        if phase == "idle" or phase == "stage":
            _wait = 0.0
            phase = "idle"

func set_automatic(on: bool) -> void:
    automatic = on
    _queued = 0
    if phase == "stage" and not on:
        _idle(0.0)

static func _floor(p: Vector3) -> Vector3:
    return Vector3(p.x, 0.0, p.z)

func _forward() -> Vector3:
    return Vector3.BACK.rotated(Vector3.UP, _root.rotation.y)

func _show(next: String, time: float, blend: float = LINK) -> void:
    if next != clip:
        _actor.capture_link()
        link = 0.0
        _link_time = blend
        _drop_from = drop
        clip = next
    clip_time = time
    dirty = true

## 両翼が落ちて軽くなった後、待つ間だけ高く浮く(m)。自機の頭の上に、むき出しの炉と腕が見える
static var light_rise := 0.75
## 翼に吊られている間も、待つ間は少し高く浮く(m)
static var hung_rise := 0.40

## 動作のこの時刻に、機体を何m下げるか。下半身がある間と、下半身の無い体で作った動作は0
func _drop_at(name: String, t: float) -> float:
    if name == HUNG[""]:
        return light_rise
    if name in HUNG.values():
        return hung_rise
    if legs or name.contains("半身") or name in REELS or name in BROKEN.values() or name in [BARE, SEVER, "平手落とし", "平手落とし・左", "床払い", "転輪爪", "飛び退き・軽"]:
        return 0.0
    var over := (_actor.clip_value(name, t, "high") - float(HANG[int(_wing.l) + int(_wing.r)])) / HANG_SOFT
    return -HANG_SOFT * (over if over > 12.0 else log(1.0 + exp(over)))

func _ease_link(dt: float) -> void:
    if link < 1.0:
        link = minf(1.0, link + dt / _link_time)
    drop = lerpf(_drop_from, _drop_at(clip, clip_time), link)

## 高く浮いていられるか。下半身も翼も無くなると、床すれすれに浮く
func _flying() -> bool:
    return legs or _wing.l or _wing.r

## 待つ間の動作
func _rest() -> String:
    if legs:
        return HOVER
    return HUNG["both" if _wing.l and _wing.r else "l" if _wing.l else "r" if _wing.r else ""]

## 向き直る速さの倍率。翼だけで吊られている間は重くて遅い。両翼が落ちると軽くなって戻る
func _nimble() -> float:
    return Tuning.heavy_turn if not legs and _flying() else 1.0

func _idle(pause: float, blend: float = LINK) -> void:
    chase.live = false
    phase = "idle"
    id = 0
    passing = false
    trailing = false
    airborne = false
    holding = false
    _fold = INF
    _pace = Vector3.ZERO
    lift = 0.0
    _wait = pause
    _reaction.clear()
    _show(_rest(), 0.0, blend)

# --- choosing -----------------------------------------------------------

## 今までにいた時間の割合を見て、足りない間合いを選びやすくする。近い技は3つまで
func _plan() -> void:
    var whole: float = maxf(1.0, _spell[0] + _spell[1] + _spell[2])
    var odds := [0.0, 0.0, 0.0]
    for i in 3:
        odds[i] = pow(ZONE_AIM[i] / (_spell[i] / whole + 0.08), 1.6)
    if not _flying():
        odds[2] = 0.0
        odds[1] *= 0.6
    if _near_run >= 2 and _flying():
        odds[0] = 0.0
    var roll: float = _rng.randf() * (odds[0] + odds[1] + odds[2])
    _zone = 0 if roll < odds[0] else 1 if roll < odds[0] + odds[1] else 2
    _orbit = 1.0 if _rng.randf() < 0.5 else -1.0
    _backed += 1

func _allowed(n: int) -> bool:
    var m: Dictionary = MOVES[n]
    if m.has("legs") and not legs or m.has("torn") and legs or m.has("bare") and _flying() or m.has("fury") and not furious:
        return false
    match String(m.get("need", "")):
        "one": return _wing.l or _wing.r
        "both": return _wing.l and _wing.r
        "l": return _wing.l
        "r": return _wing.r
    return true

## 決めた間合いの技。近くにいて離れたい時は、まず飛び退く
func _in_zone(distance: float) -> int:
    if not _flying() and distance < 3.6 and _backed >= 4 and _allowed(SPRING) and _rng.randf() < (0.3 if FAR_ONES.all(func(n: int) -> bool: return _shown.has(n)) else 0.8):
        _backed = 0
        return SPRING                # 離れて全身を見せてから、突進か転輪爪で戻る
    if _zone == 0 or not _flying():
        return _choose(distance)
    if distance < 4.6 and legs and not _recent.slice(-4).has(CLAWS) and _rng.randf() < 0.35:
        return CLAWS                 # 爪の連打は、最後の突進で自分から離れる。近くから間合いを開ける時の、もう1つの出方
    if distance < 4.2 and _allowed(RETREAT) and _backed >= 3:
        _backed = 0
        return RETREAT
    var next := _choose(distance, ZONE_MOVES[_zone])
    return next if next != 0 else _choose(distance)

## 間合いに合う技から、最近出していないものを選ぶ。遠すぎれば0(詰める)。
func _choose(distance: float, only: Array = []) -> int:
    var total := 0.0
    var pool: Array[int] = []
    var odds: Array[float] = []
    for n: int in (only if not only.is_empty() else MOVES.keys()):
        var band: Vector2 = MOVES[n].range
        if not _allowed(n) or distance < band.x and only.is_empty() or distance > band.y:
            continue
        if MOVES[n].get("side", "") == "back" and (not _behind or not only.is_empty()):
            continue
        var w := float(MOVES[n].weight) if _flying() else float(BARE_ODDS.get(n, 0.0))
        var ago := _recent.rfind(n)
        if KIN.has(n) and only.is_empty() and _recent.slice(-2).has(KIN[n]):
            w *= 0.25
        if not _flying():
            w *= pow(SEEN, int(_shown.get(n, 0)))
        if ago >= 0:
            # 直前の技は出さない。2〜5回前の技も出にくくする
            var back := _recent.size() - ago
            w *= [0.0, 0.0, 0.2, 0.45, 0.7, 0.85][mini(back, 5)]
        if n == GRAB:
            # 固まって待つ相手と、盾で受け続ける相手への答え
            w *= (4.0 if _still > 0.9 else 0.8) * (1.0 + 0.8 * _blocked)
        if w > 0.0:
            total += w
            pool.append(n)
            odds.append(w)
    if pool.is_empty():
        # 届く技が直前の1つしか無い時は、もう一度出す。離れられたまま手が止まらないように
        if only.is_empty() and not _recent.is_empty() and _allowed(_recent.back()) and not MOVES[_recent.back()].has("side"):
            var band: Vector2 = MOVES[_recent.back()].range
            if distance >= band.x and distance <= band.y:
                return _recent.back()
        return 0
    var roll := _rng.randf() * total
    for i in pool.size():
        roll -= odds[i]
        if roll <= 0.0:
            return pool[i]
    return pool.back()

func _begin(n: int) -> void:
    id = n
    _m = MOVES[n]
    _recent.append(n)
    if not _flying():
        _shown[n] = int(_shown.get(n, 0)) + 1
    if _recent.size() > 5:
        _recent.pop_front()
    _hold_done = false
    _held = 0.0
    _wave = -1.0
    _forced = []
    _parried = false
    phase = "attack"
    lift = 0.0
    _afar = false
    _base = _root.rotation.y
    _leg = -1
    _skid = 0.0
    _stall = 0.0
    _spent.clear()
    _missed = false
    _caught = false
    holding = false
    _show(_m.clip + (TURNED if _m.has("sided") and _side < 0.0 else ""), 0.0)

## 戦闘側から: 盾が割れた。stun 秒、相手は動けない
func crack(stun: float) -> void:
    _blocked = 0.0
    if not _over and automatic:
        chase.crack(stun, Tuning.mercy)

## 追撃に使う技。今の体で出せて、相手まで届く物
func _hunt(distance: float, player_pos: Vector3) -> int:
    var side := "l" if _floor(player_pos - _root.global_position).dot(Vector3.UP.cross(_forward())) >= 0.0 else "r"
    if not _wing[side]:
        side = "r" if side == "l" else "l"
    if not _flying():
        return SLAP if distance < 6.2 else 13
    if distance < 4.6:
        return 1 if side == "l" else 2
    if legs and distance < 9.0:
        return 3
    if not legs and distance < 6.2:
        return SLAP
    return 5 if _wing.l and _wing.r else 7 if side == "l" else 6

## 割れた盾の相手へ詰め、動けるようになった少し後に当たるように、技を始める
func _pursuit(dt: float, player_pos: Vector3) -> bool:
    if not chase.on or _over:
        return false
    var distance := _floor(player_pos - _root.global_position).length()
    var next := _hunt(distance, player_pos)
    var lead := (float(MOVES[next].hit[0][0]) + DRAW) / pace()
    if chase.missed(lead):
        chase.drop()
        return false
    if phase == "attack":
        # 当たりが済んで、体も元の形に戻っていれば、残りの構え直しを切り上げる
        var last := float(_m.grab[1]) if _m.has("grab") else 0.0
        for h: Array in _m.hit:
            last = maxf(last, float(h[1]))
        if not legs or holding or id >= RISE or clip_time < last + 0.30 or lift > 0.1 or _fold < _actor.clip_length("Transform_Back") - 0.03:
            return false
        _pace = Vector3.ZERO
        _idle(0.0)
    elif phase != "idle" and phase != "stage":
        return false
    if not chase.ready(lead) or absf(_gap_to(player_pos, _root.rotation.y)) > HUNT_FACING:
        _stand(dt, player_pos, 3.4)
        _ease_link(dt)
        return true
    _forced = []
    _queued = 0
    _pace = Vector3.ZERO
    _begin(next)
    chase.go()
    _chain = 2                 # 追撃は1回だけ。続けて出す技へはつながない
    _hold_done = true
    return true

## 今の威力の倍率
func might() -> float:
    return Tuning.power * (1.0 if _flying() else Tuning.bare_power)

func pace() -> float:
    return Tuning.tempo * (Tuning.fury_tempo if furious else 1.0)

func _pause(seconds: float) -> float:
    return seconds * Tuning.rest * (Tuning.fury_rest if furious else 1.0) * _rng.randf_range(0.8, 1.35)

# --- waiting and closing in ---------------------------------------------

func _gap_to(player_pos: Vector3, yaw: float) -> float:
    var away := _floor(player_pos - _root.global_position)
    return 0.0 if away.length_squared() < 0.30 else angle_difference(yaw, atan2(away.x, away.z))

## Ease into the look, so a moving SERA never causes a discrete snap.
static func _ease_turn(gap: float, rate: float, dt: float) -> float:
    return clampf(gap * (1.0 - exp(-dt * 7.0)), -dt * rate, dt * rate)

## 傾いてから進む。欲しい速さとの差だけ機体を倒し、倒した分だけ押される。止まる時は逆へ起きる。
func _glide(dt: float, want: Vector3) -> void:
    var need := ((want - _drift) * PULL).limit_length(PUSH)
    _push = _push.lerp(need, 1.0 - exp(-dt * TILT))
    _drift += _push * dt
    _root.position.x += _drift.x * dt
    _root.position.z += _drift.z * dt

## 技の始まりには、詰めてきた勢いだけが少し残る
func _settle(dt: float) -> void:
    _push = Vector3.ZERO
    _drift *= exp(-dt * 7.0)
    _root.position.x += _drift.x * dt
    _root.position.z += _drift.z * dt

func _lean(dt: float) -> void:
    var push := _push.rotated(Vector3.UP, -_root.rotation.y)
    var drift := _drift.rotated(Vector3.UP, -_root.rotation.y)
    var goal := Vector2.ZERO
    if phase == "idle" or phase == "stage":
        goal = Vector2(push.z * 0.030 + drift.z * 0.022, -push.x * 0.032 - drift.x * 0.018)
    _jolt = move_toward(_jolt * exp(-dt * 9.0), 0.0, dt * 0.02)
    tilt = tilt.lerp(goal, 1.0 - exp(-dt * (7.0 if phase == "stage" or phase == "idle" else 12.0)))
    if not tilt.is_zero_approx() or _jolt > 0.0:
        dirty = true

## 傾きと、打たれた瞬間ののけぞり
func sway() -> Vector2:
    return tilt - Vector2(_jolt, 0.0)

func _wait_on(name: String, dt: float, pace: float = 1.0) -> void:
    _show(name, fposmod((clip_time if clip == name else 0.0) + dt * pace, _actor.clip_length(name)))

## 立つ・浮く・詰める。near は詰める間合い(負ならその場)
func _stand(dt: float, player_pos: Vector3, near: float) -> void:
    var away := _floor(player_pos - _root.global_position)
    var gap := _gap_to(player_pos, _root.rotation.y)
    var far := away.length() - near if near >= 0.0 else 0.0
    _root.rotation.y += _ease_turn(gap, (2.2 if _zone == 0 else 3.4) * _nimble(), dt)
    var quick := GLIDE * (1.0 if legs else 0.8 if _flying() else 1.1)
    if near >= 0.0 and _zone > 0:
        far = away.length() - float(ZONE_AT[_zone])
        _glide(dt, away.normalized() * clampf(far * 2.0, -quick, quick) + away.normalized().cross(Vector3.UP) * _orbit * STRAFE * (quick / GLIDE))
    else:
        _glide(dt, away.normalized() * clampf(far * 2.0, 0.0, quick))
    _wait_on(_rest(), dt)

## 足りない距離は詰める。技デバッグで遠くから選んだ時も同じ。
func _stage(dt: float, player_pos: Vector3) -> void:
    _stage_t += dt
    var near := 3.4 if _queued == 0 else minf(3.4, float(MOVES[_queued].range.y))
    _stand(dt, player_pos, near)
    var distance := _floor(player_pos - _root.global_position).length()
    var next := _queued if _queued != 0 else _choose(distance)
    if next != 0 and (_queued == 0 and _stage_t > 0.5 or distance <= float(MOVES[next].range.y) or _stage_t > 6.0):
        _queued = 0
        _begin(next)

# --- travel -------------------------------------------------------------

## 曲がって斬る技は、曲がりの分だけ相手の横を向いてから出る。その角度
func _slant(aimed: Vector3) -> float:
    if _m.go.is_empty():
        return 0.0
    var g: Dictionary = _m.go[-1]
    if g.kind != "arc" and not g.has("from") or clip_time < float(g.get("from", 0.0)) or clip_time > float(g.get("till", g.t[0])):
        return 0.0
    var side := _actor.clip_point(clip, g.at, "ride").x - _actor.clip_point(clip, clip_time, "ride").x
    var lean := asin(clampf(side / maxf(1.0, _floor(aimed - _root.global_position).length()), -0.8, 0.8))
    if _actor.clip_point(clip, g.at, "ride").z < _actor.clip_point(clip, clip_time, "ride").z:
        lean = PI - lean         # 後ろへ戻って来る弧
    return lean - _actor.clip_value(clip, clip_time, "turn")

## 区間の始めから今までに進んだ割合
func _share(g: Dictionary, at: Vector3) -> float:
    var from := _actor.clip_point(clip, g.t[0], "ride")
    var way := _floor(_actor.clip_point(clip, g.t[1], "ride") - from)
    return _floor(at - from).dot(way) / maxf(0.0001, way.length_squared())

## 横の曲がりを除いた、前へ進んだ割合
func _along(g: Dictionary, at: Vector3) -> float:
    var from := _actor.clip_point(clip, g.t[0], "ride").z
    return (at.z - from) / (_actor.clip_point(clip, g.t[1], "ride").z - from)

## 横への踏み込み。動作の横の動き1mあたりの、実際に進む向きと量
func _sidle(g: Dictionary, away: Vector3) -> Vector3:
    if not g.has("x"):
        return Vector3.ZERO
    var left := Vector3.RIGHT.rotated(Vector3.UP, _base + _actor.clip_value(clip, g.t[0], "turn"))
    var own := _actor.clip_point(clip, g.at, "ride").x - _actor.clip_point(clip, g.t[0], "ride").x
    return left * clampf(away.dot(left) - float(g.x), -1.8, 1.8) / own if absf(own) > 0.05 else Vector3.ZERO

## 区間の始めに、相手を見て進む量を決める。以後は追わない。
func _commit(g: Dictionary, here: Vector3, aimed: Vector3) -> void:
    _aslant = Vector3.ZERO
    var ahead := Vector3.BACK.rotated(Vector3.UP, _base + _actor.clip_value(clip, g.t[0], "turn"))
    var away := _floor(aimed) - _floor(here)
    match g.kind:
        "drift":
            _reach = ahead * (away.length() - clampf(away.length(), g.d.x, g.d.y))
        "gap":
            _reach = ahead * (away.length() - clampf(away.length(), g.d.x, g.d.y))
        "reach":
            var share := 1.0 / float(g.part) if g.has("part") else _share(g, _actor.clip_point(clip, g.at, "ride"))
            _reach = ahead * clampf((away.dot(ahead) - float(g.site)) / share, g.z.x, g.z.y)
            _aslant = _sidle(g, away)
        "pass":
            _reach = ahead * clampf(away.dot(ahead) + float(g.past), g.z.x, g.z.y)
            _aslant = _sidle(g, away)
        "round":
            # 動作の道筋のまま回り、時刻 at に相手が機体の前 site、左 x に来るよう、足りない分だけ足す
            var way := _actor.clip_point(clip, g.at, "ride") - _actor.clip_point(clip, g.t[0], "ride")
            var gap := away.rotated(Vector3.UP, -_base) - Vector3(way.x + float(g.x), 0.0, way.z + float(g.site))
            _reach = Vector3(clampf(gap.x, -g.near.x, g.near.x), 0.0, clampf(gap.z, -g.near.y, g.near.y)).rotated(Vector3.UP, _base)
        "arc":
            ahead = Vector3.BACK.rotated(Vector3.UP, _base)   # 機首は曲がる側を向いていても、道筋は動作の前へ伸ばす
            _reach = ahead * clampf(away.dot(ahead) / _along(g, _actor.clip_point(clip, g.at, "ride")), g.z.x, g.z.y)

## 床を滑って追う。止まる所(相手の手前 site、横 x)へ、残りの秒でちょうど着く速さを、CHASE を上限に毎コマ決め直す。
## 先を読むのは、離れる向きの歩きだけ。まっすぐ下がると追いつかれ、横へ歩いて回り込めば外れる
func _pursue(g: Dictionary, p: Vector3, s: float, e: float, aimed: Vector3) -> Vector3:
    var left := float(g.at) - s
    if left > CHASE_LOCK:
        var out := (_floor(aimed) - p).normalized()
        var goal := _floor(aimed) + out * maxf(0.0, _player_walk.dot(out)) * left
        _base += _ease_turn(_gap_to(goal, _base + _actor.clip_value(clip, s, "turn")), CHASE_TURN, e - s)
        var ahead := Vector3.BACK.rotated(Vector3.UP, _base + _actor.clip_value(clip, s, "turn"))
        var side := Vector3.UP.cross(ahead)
        var away := goal - p
        var want := ahead * maxf(0.0, away.dot(ahead) - float(g.site)) + side * clampf(away.dot(side) - float(g.x), -1.2, 1.2)
        _chase = (want / left).limit_length(CHASE)
    elif left <= 0.0:
        _chase = Vector3.ZERO
    return p + _chase * (e - s)

## 動作の道筋を t0 から t1 まで進む。go の区間だけは、始めに決めた長さへ伸び縮みさせる。
func _travel(t0: float, t1: float, aimed: Vector3) -> void:
    var p := _floor(_root.position) if not _afar else _ghost
    var s := t0
    while s < t1 - 0.00001:
        var e := t1
        var leg := -1
        for i in _m.go.size():
            var span: Array = _m.go[i].t
            if s < float(span[0]) - 0.00001:
                e = minf(e, float(span[0]))
            elif s < float(span[1]) - 0.00001:
                leg = i
                e = minf(e, float(span[1]))
        var a := _actor.clip_point(clip, s, "ride")
        var b := _actor.clip_point(clip, e, "ride")
        if leg < 0:
            p += _floor(b - a).rotated(Vector3.UP, _base)
        else:
            var g: Dictionary = _m.go[leg]
            if leg != _leg:
                _leg = leg
                _commit(g, p, aimed)
            if g.kind == "arc":
                p += Vector3(b.x - a.x, 0.0, 0.0).rotated(Vector3.UP, _base) + _reach * (_along(g, b) - _along(g, a))
            elif g.kind == "drift":
                # 動作どおりに滑りながら、近すぎれば間合いを足す
                p += _floor(b - a).rotated(Vector3.UP, _base) + _reach * (smoothstep(float(g.t[0]), float(g.t[1]), e) - smoothstep(float(g.t[0]), float(g.t[1]), s))
            elif g.kind == "round":
                p += _floor(b - a).rotated(Vector3.UP, _base) + _reach * (smoothstep(float(g.t[0]), float(g.at), e) - smoothstep(float(g.t[0]), float(g.at), s))
            elif g.kind == "chase":
                p = _pursue(g, p, s, e, aimed)
            elif g.kind == "over":
                # 見えない高さで、相手の上へ回り込む。影だけが床に見える
                var goal := _floor(aimed) - Vector3.BACK.rotated(Vector3.UP, _base) * float(g.site)
                p = p.move_toward(goal, float(g.speed) * (e - s))
            else:
                p += _reach * (_share(g, b) - _share(g, a)) + _aslant * (b.x - a.x)
        s = e
    if _afar:
        # 的の場所(カメラが見る所)は、飛んで来る機体を追わず、通り過ぎた後に追いつく
        _ghost = p
        var from := 0.62 if id == PIERCE else 0.0
        var share := smoothstep(from, from + (0.78 if id == PIERCE else 0.40), t1)
        p = _anchor.lerp(_ghost, share)
        shift = (_ghost - p).rotated(Vector3.UP, -(_base + _actor.clip_value(clip, t1, "turn")))
        if share >= 1.0:
            _afar = false
            shift = Vector3.ZERO
    _root.position.x = p.x
    _root.position.z = p.z

# --- contact ------------------------------------------------------------

func _place(key: String, t: float, at: Vector3, yaw: float, up: float) -> Vector3:
    return at + _actor.clip_point(clip, t, key).rotated(Vector3.UP, yaw) + Vector3.UP * (up + _drop_at(clip, t))

func _touches(a: Vector3, b: Vector3, foot: Vector3, radius: float) -> bool:
    # SERA's 2 m standing envelope against one edge of the blade.
    var low := foot + Vector3.UP * 0.29
    var high := foot + Vector3.UP * 1.71
    if a.distance_squared_to(b) < 0.0000001:
        return Geometry3D.get_closest_point_to_segment(a, low, high).distance_squared_to(a) <= radius * radius
    var ends := Geometry3D.get_closest_points_between_segments(a, b, low, high)
    return ends[0].distance_squared_to(ends[1]) <= radius * radius

func _lost(key: String) -> bool:
    return key == "wing_l" and not _wing.l or key == "wing_r" and not _wing.r

## 吹き飛ばす当たりか。数なら、その番目の当たりだけ
func _blows(hit: int) -> bool:
    var blow: Variant = _m.get("blow", false)
    return blow == hit if blow is int else blow

func _result(power: float, player_pos: Vector3, from: Vector3, hit := 0) -> Dictionary:
    var push := _floor(player_pos - from).normalized()
    if push.is_zero_approx():
        push = _forward()
    return {"id": id, "damage": power * might() * (Tuning.chase_power if chase.live and id != 3 else 1.0), "direction": push, "blow": _blows(hit)}

func _contact(t0: float, t1: float, at0: Vector3, yaw0: float, lift0: float, player_pos: Vector3) -> Dictionary:
    var at1 := _here()
    if _wave >= 0.0:
        # 衝撃波は0.13秒で縁まで走り、そこで止まる。見えている白い縁と同じ速さ
        _wave += t1 - t0
        var far: float = float(_m.shock[2]) * clampf(_wave / 0.13, 0.0, 1.0) + SERA_RADIUS
        if player_pos.y < 0.5 and not _spent.has("wave") and _floor(player_pos - _wave_at).length() <= far:
            _spent["wave"] = true
            return _result(_m.shock[3], player_pos, _wave_at)
        if _wave > 0.17:
            _wave = -1.0
    for i in _m.hit.size():
        var h: Array = _m.hit[i]
        if _spent.has(i) or t1 < float(h[0]) or t0 > float(h[1]):
            continue
        # 1コマの間も細かく刻み、速い振りがすり抜けないようにする
        for s in 4:
            var u := (s + 1) / 4.0
            var t := lerpf(t0, t1, u)
            if t < float(h[0]) or t > float(h[1]):
                continue
            var at := at0.lerp(at1, u)
            var yaw := lerp_angle(yaw0, _root.rotation.y, u)
            var up := lerpf(lift0, lift, u)
            for edge: Array in h[2]:
                if _lost(edge[0]) or _lost(edge[1]):
                    continue
                if _touches(_place(edge[0], t, at, yaw, up), _place(edge[1], t, at, yaw, up), player_pos, float(h[3]) + SERA_RADIUS):
                    _spent[i] = true
                    _spent["wave"] = true
                    _touch(t)
                    return _result(h[4], player_pos, at0, i)
    return {}

## 右手が今つかめる位置にあるか。つかむかどうかは戦闘側が決める。
func can_grab(player_pos: Vector3) -> bool:
    if phase != "attack" or not _m.has("grab") or _caught or _missed:
        return false
    if clip_time < float(_m.grab[0]) or clip_time > float(_m.grab[1]):
        return false
    var hand := grip()
    return _touches(hand, hand, player_pos, float(_m.grab[2]) + SERA_RADIUS)

func grip() -> Vector3:
    return _place("palm_r", clip_time, _here(), _root.rotation.y, lift)

## 当たった形で一瞬止める。1コマ進み過ぎた姿勢ではなく、触れた瞬間の姿勢へ戻す(伸び切った腕が見える)
func _touch(t: float) -> void:
    if id == BORE:
        return
    _show(clip, t)
    _stall = TOUCH

## つかんだ手応え。機体が一瞬止まる
func bite() -> void:
    holding = true
    _caught = true
    _stall = BITE

## つかみの叩きつけの瞬間を過ぎたか
func thrown() -> bool:
    return phase == "attack" and _m.has("throw") and clip_time >= float(_m.throw)

func throw_damage() -> int:
    return int(_m.damage)

## 上へ伸びる技では、頂点の構えまで画面に収める
func headroom() -> float:
    return float(_m.get("tall", 2.75)) if phase == "attack" and clip != WHIFF else 2.75

# --- light and dust -----------------------------------------------------

func _spot(key: String) -> Vector3:
    return (_actor.joints[key] as Node3D).global_position if _actor.joints.has(key) else _root.global_position

func _beat(kind: String, key: String, size: float) -> void:
    var at := _spot(key)
    if kind == "strike":
        _ground.thud(at, size)
        jolts.append([at, 0.45 * size])
    else:
        _ground.dust(at, size, -_forward())

## 壊れた所の煙
func smoke(at: Vector3, size: float) -> void:
    _ground.smoke(at, size)

func _beats(list: Array, t0: float, t1: float) -> void:
    for b: Array in list:
        if float(b[0]) > t0 and float(b[0]) <= t1:
            _beat(b[1], b[2], b[3])
            if b[1] == "strike" and holding:
                _stall = SLAM

func _burning() -> float:
    if not legs:
        return _hanging()
    if phase == "attack":
        var power := 0.12
        for w: Array in ([] if clip == WHIFF else _m.burn):
            if clip_time >= float(w[0]) and clip_time < float(w[1]):
                return w[2]
            if clip_time >= float(w[0]) - PILOT and clip_time < float(w[0]):
                power = 0.30
        return power
    if phase == "entry":
        return 0.9 if clip_time > 1.6 and clip_time < ENTRY_LAND else (0.5 if clip_time < 1.6 or clip_time > 4.85 else 0.0)
    if phase == "fall" or phase == "stopped":
        return 0.0
    return 0.16 + minf(0.4, _push.length() * 0.05)

## 下半身の無い体を吊っている、背中の噴射。落ちている間は消え、もがく時に咳き込み、引き上げる時に吹く
func _hanging() -> float:
    var t := clip_time
    match clip:
        SEVER: return 0.0 if t < 1.70 else (0.7 if t < 1.95 else 0.0) if t < RELIGHT else 1.0
        "片翼折れ", "片翼折れ・右": return 0.0 if t < 1.18 else 0.6 if t < 1.40 else 0.0 if t < 1.54 else 1.0 if t < 2.2 else 0.5
        BARE: return 0.0 if t < 2.62 else 1.0 if t < 3.0 else 0.4
        DEAD: return 0.0 if t > 2.42 else 1.0 if t < 0.95 or t > 1.30 and t < 1.55 or t > 2.05 and t < 2.20 else 0.12
        "よろけ・前": return 0.12 if t < 1.18 else 0.6 if t < 1.40 else 0.12 if t < 1.52 else 1.0 if t < 1.95 else 0.5
        "よろけ・横", "よろけ・横・右": return 0.12 if t < 1.02 else 1.0 if t < 1.40 else 0.5
        "よろけ・着地": return 0.12 if t < 1.38 else 0.8 if t < 1.58 else 0.0 if t < 2.04 else 1.0 if t < 2.4 else 0.5
        "のけぞり・半身": return 0.2 if t < 0.30 else 0.8
    if phase == "attack":
        for w: Array in ([] if clip == WHIFF else _m.burn):
            if t >= float(w[0]) and t < float(w[1]):
                return maxf(0.6, w[2])
        return 0.45
    if phase == "stopped":
        return 0.0
    # 沈むたびに吹いて持ち直す。両翼が無ければ、弱い火で足りる
    var beat := fposmod(t, _actor.clip_length(clip))
    if not _flying():
        return 0.30
    if clip == HUNG.both:
        return 0.95 if beat > 1.12 and beat < 1.60 or beat > 2.78 and beat < 3.10 else 0.55
    return 1.0 if beat > 1.0 and beat < 1.45 else 0.55

## 背中の炎。飛び抜ける間は誰でも見え、下半身を失った後は、体を吊るために燃え続ける
func _plume(power: float) -> float:
    if not legs:
        return power
    return power if phase == "attack" and power >= 0.95 and passing else 0.0

## 逆落としが、落ちる場所を決める時刻(MOVES の over の終わりと同じ)
const SETTLED := 1.58

## 逆落としで空にいる間の、床の影。x = 広さ(倍)、y = 濃さ(0〜1)
func shade() -> Vector2:
    if hidden():
        return Vector2(0.62, 1.0) if phase == "away" and _cross() >= 0.0 else Vector2(0.02, 0.0)
    if phase != "attack" or id != 9 or clip_time < 0.9 or clip_time > 2.34:
        return Vector2(1.0, 0.0)
    # 追っている間は広く薄い。落ちる場所が決まった瞬間に、縮みながら一気に濃くなる
    var up := smoothstep(0.9, 1.2, clip_time)
    var near := smoothstep(SETTLED - 0.06, SETTLED + 0.12, clip_time)
    return Vector2(1.0 + 0.95 * up * (1.0 - near), near if clip_time < 2.24 else 1.0 - smoothstep(2.24, 2.34, clip_time))

## 撃破の火花を出す、動作の中の秒と部品
const LAST_SPARKS := [[0.04, "Core"], [0.40, "Stump_L"], [0.75, "Core"], [1.16, "Stump_W"], [1.60, "Stump_R"], [1.94, "Core"], [2.34, "Shell"], [2.76, "Shell"], [3.02, "Head"]]

func _ambience(dt: float) -> void:
    _takeoff = maxf(0.0, _takeoff - dt)
    var power := maxf(_burning(), 0.6 if _takeoff > 0.0 else 0.0)
    _jets.advance(power if legs else 0.0, dt)
    _wing_jets.advance(_plume(power), dt)
    var glow := (1.6 if furious else 1.0) + 0.9 * clampf(power - 0.12, 0.0, 1.0)
    if chase.on:
        glow = 2.6             # 追撃を狙っている。全身の灯が強く点いたままになる
    elif exposed():
        # 隙の合図。背中の噴射口が、冷えるまで明るく脈打つ
        glow = 2.4 + 0.7 * sin(clip_time * 16.0)
    if clip == SEVER:
        glow = 0.25 + 0.5 * float(fposmod(clip_time * 7.0, 1.0) < 0.3) if clip_time < RELIGHT else 1.6 + 2.2 * (1.0 - smoothstep(RELIGHT + 0.05, RELIGHT + 0.6, clip_time))      # 灯が切れかけ、点き直した瞬間に全身が強く光る
    elif clip == BARE:
        glow = 0.4 if clip_time < 1.30 else 2.6 + 0.9 * sin(clip_time * 13.0)      # むき出しになった炉が脈打つ
    elif clip == DEAD:
        glow = 3.4 * (1.0 - smoothstep(2.3, 3.1, clip_time)) if phase == "fall" else 0.0
        if phase == "fall" and clip_time > 0.95 and fposmod(clip_time, 0.17) < 0.06:
            glow *= 0.3
    lamp = lerpf(lamp, glow, 1.0 - exp(-dt * 24.0))

# --- being hit ----------------------------------------------------------

func _react(quick: float, last: Dictionary, next: String) -> void:
    chase.live = false
    if _afar:
        _root.position.x = _ghost.x
        _root.position.z = _ghost.z
        _afar = false
    _reaction.clear()
    _sink = 0.0
    var whole := _actor.clip_length("Transform_Back")
    if _fold < whole - 0.03:
        # Unfold from however far the transformation had come; a falling machine is done when it lands.
        var time := maxf(0.25, quick * (1.0 - _fold / whole))
        if next == "fall" or last.clip in LANDS:
            time = minf(time, maxf(0.20, _airtime()))
        _reaction.append({"clip": "Transform_Back", "from": _fold, "to": whole, "time": time})
    _reaction.append(last)
    phase = next
    id = 0
    trailing = false
    airborne = false
    holding = false
    _wave = -1.0
    shift = Vector3.ZERO
    passing = next == "fall" or _reaction.size() > 1
    _stall = 0.0
    _drift += _pace.limit_length(8.0)
    _pace = Vector3.ZERO
    _step = 0
    _step_t = 0.0
    _skid = 0.0
    # 変形の途中でも、打たれた瞬間に機体がのけぞる
    _jolt = 0.20
    _again(_reaction[0].clip, _reaction[0].from)

## Re-link even when the same clip is already on screen.
func _again(next: String, time: float) -> void:
    _actor.capture_link()
    link = 0.0
    _link_time = 0.12 if next.begins_with("Hit") or next.begins_with("のけぞり") or next == DEAD or next in LANDS else LINK
    _drop_from = drop
    clip = next
    clip_time = time
    dirty = true

## left, right: 今も付いている翼。下半身(legs)と翼は、失った瞬間に、それぞれの崩れ方をする
func interrupt(left: bool = true, right: bool = true) -> void:
    if phase == "stopped" or phase == "fall":
        return
    _wing.l = left
    _wing.r = right
    var gone := "l" if _was.l and not left else ("r" if _was.r and not right else "")
    _was.l = left
    _was.r = right
    var next: String = "Hit" if legs else "のけぞり・半身"
    if _was.legs and not legs:
        next = SEVER
        _next_rise = Tuning.rise_first + 3.0
        if _wing.l and _wing.r:
            _forced = [DOUBLE]       # 点き直した最初の一撃は、この姿だけの技で始める
        furious = true
    elif gone != "":
        next = BROKEN[gone] if left or right else BARE
    _was.legs = legs
    chase.drop()
    var first := _forced
    var length := _actor.clip_length(next)
    _react(0.85 if not next in LANDS else 0.3, {"clip": next, "from": 0.0, "to": length, "time": length}, "hurt")
    _forced = first

## 攻撃の後に、支えを失ってよろける
func _reel(name: String) -> void:
    var length := _actor.clip_length(name)
    var push := _pace
    _react(0.2, {"clip": name, "from": 0.0, "to": length, "time": length / (1.0 if _flying() else Tuning.reel_light)}, "reel")
    _drift = push.limit_length(7.0)
    _jolt = 0.0
    _chain = 0

func reeling() -> bool:
    return phase == "reel"

## The final performance. Advanced by the host after its physics has stopped.
func fall() -> void:
    var length := _actor.clip_length(DEAD)
    _react(0.3, {"clip": DEAD, "from": 0.0, "to": length, "time": length}, "fall")

## 今の速さと高さから、床に着くまでの秒
func _airtime() -> float:
    return (sqrt(_sink * _sink + 2.0 * GRAVITY * lift) - _sink) / GRAVITY

func _advance_reaction(dt: float) -> void:
    var b := _reaction[_step]
    if phase != "fall" and not b.clip in LANDS:
        lift = move_toward(lift * exp(-dt * 6.0), 0.0, dt * 0.2)
    elif lift > 0.0:
        # 推力を失った機体は、重さのまま落ちる
        _sink += GRAVITY * dt
        lift = maxf(0.0, lift - _sink * dt)
    var span := float(b.to) - float(b.from)
    var at := float(b.from) + span * (_step_t + dt) / float(b.time)
    if lift > 0.0 and LANDS.has(b.clip):
        at = minf(at, maxf(b.from, float(LANDS[b.clip]) - _airtime()))
    _step_t = (at - float(b.from)) / span * float(b.time)
    var u := clampf(_step_t / float(b.time), 0.0, 1.0)
    var before := clip_time
    _show(b.clip, lerpf(b.from, b.to, u))
    _ease_link(dt)
    _settle(dt)
    _fold = clip_time if b.clip == "Transform_Back" else INF
    passing = phase == "fall" or b.clip == "Transform_Back"
    if HURT_BEATS.has(b.clip):
        _beats(HURT_BEATS[b.clip], before, clip_time)
    if b.clip == "よろけ・着地" and clip_time > 0.24 and clip_time < 0.92 and clip_time >= _skid:
        _skid = clip_time + 0.06
        _beat("dust", "Stump_W", 0.6)
    if u < 1.0:
        return
    if _step + 1 < _reaction.size():
        _step += 1
        _step_t = 0.0
    elif phase == "fall":
        phase = "stopped"
    elif phase == "reel":
        _near_run = 0
        _idle(_pause(0.35))
        _plan()
    else:
        _idle(0.25)

# --- clock --------------------------------------------------------------

func _within(spans: Array, t: float) -> bool:
    for s: Array in spans:
        if t >= float(s[0]) and t <= float(s[1]):
            return true
    return false

func advance(dt: float, player_pos: Vector3, left: bool, right: bool, stunned: bool) -> Dictionary:
    if phase == "stopped" or dt <= 0.0:
        return {}
    var hit := {}
    _wing.l = left
    _wing.r = right
    if _player_last.is_finite():
        var run := _floor(player_pos - _player_last) / dt
        _still = _still + dt if run.length() < 0.6 else 0.0
        _player_run = _player_run.lerp(run.limit_length(4.5), 1.0 - exp(-dt * 9.0))
        _player_walk = _player_walk.lerp(run, 1.0 - exp(-dt * 14.0)) if run.length() < 9.0 else Vector3.ZERO    # ステップの勢いは先読みしない
    _player_last = player_pos
    _blocked = maxf(0.0, _blocked - dt * 0.12)
    _next_rise = maxf(0.0, _next_rise - dt)
    scraps.advance(dt, _floor(player_pos))
    wind.tremble(dt)
    var off := _floor(player_pos - _root.global_position)
    if phase != "entry" and phase != "fall":
        _spell[0 if off.length() < 4.5 else 1 if off.length() < 9.0 else 2] += dt
    _behind = off.length() < 3.6 and off.normalized().dot(_forward()) < -0.25
    chase.tick(dt)
    if chase.on and not stunned and _pursuit(dt, player_pos):
        _lean(dt)
        _ambience(dt)
        return hit
    match phase:
        "idle":
            # よろけている間も息はしているが、向きは変えず、技も選ばない
            _stand(dt, player_pos if not stunned else _root.global_position, -1.0 if _zone == 0 or stunned or not automatic else 0.0)
            _ease_link(dt)
            _wait -= dt if not stunned else 0.0
            if _wait <= 0.0 and not _over and (automatic or _queued != 0):
                phase = "stage"
                _stage_t = 0.0
                var distance := _floor(player_pos - _root.global_position).length()
                var next := _queued if _queued != 0 else _in_zone(distance) if automatic and _forced.is_empty() else _choose(distance, _forced)
                if _queued == 0 and automatic and _forced.is_empty() and furious and _next_rise <= 0.0 and _allowed(RISE):
                    next = RISE
                _forced = []
                if next != 0 and distance <= float(MOVES[next].range.y):
                    _queued = 0
                    _begin(next)
        "stage":
            _stage(dt, player_pos)
            _ease_link(dt)
        "entry":
            _enter(dt)
        "away":
            _hide(dt, player_pos)
        "attack":
            hit = _advance_attack(dt, player_pos)
        _:
            _advance_reaction(dt)
    _lean(dt)
    _ambience(dt)
    return hit

## 最近、盾で続けて受けられた度合い(0〜4)
func worn() -> float:
    return _blocked

## 盾が割れたら、続けて受けた数も忘れる
func forget() -> void:
    _blocked = 0.0

## 盾で受けられた
func blocked() -> void:
    _parried = true
    _blocked = minf(4.0, _blocked + 1.0)

## 予備動作の間だけ、動作をゆっくり進める。振りの速さは変えない。全部の技が DRAW 秒ずつ長く溜める
func _draw_pace() -> float:
    var till := float(_m.get("wind", _m.get("hold", 0.0)))
    if till <= 0.0 or clip_time >= till or clip == WHIFF:
        return 1.0
    var edge := smoothstep(0.0, 0.12, clip_time) * (1.0 - smoothstep(till - 0.12, till, clip_time))
    return 1.0 / (1.0 + DRAW / maxf(0.2, till - 0.12) * edge)

func _advance_attack(dt: float, player_pos: Vector3) -> Dictionary:
    if _stall > 0.0:
        _stall -= dt
        return {}
    if id != BORE or clip_time >= BORE_TIME:
        dt *= pace()                 # 連で当たり続ける間だけは、どの難しさでも同じ秒で進む
    if _m.has("hold") and not _hold_done and clip_time >= float(_m.hold):
        # 溜めの終わりが、毎回同じにならないようにする
        _hold_done = true
        _held = Tuning.feint * _rng.randf() if _rng.randf() < 0.6 else 0.0
    if _held > 0.0:
        _held -= dt
        _ease_link(dt)
        return {}
    dt *= _draw_pace()
    var t0 := clip_time
    var at0 := _here()
    var yaw0 := _root.rotation.y
    var lift0 := lift
    var length := _actor.clip_length(clip)
    var t := minf(t0 + dt, length)
    _show(clip, t)
    _ease_link(dt)
    _settle(dt)
    _fold = _actor.clip_value(clip, t, "fold")
    var turn := _actor.clip_value(clip, t, "turn")
    var aimed := player_pos + _player_run * float(_m.get("lead", 0.0))
    for a: Array in _m.aim:
        if t >= float(a[0]) and t <= float(a[1]):
            var gap := _gap_to(aimed, _base + turn + (PI if _m.has("away") else 0.0) + _slant(aimed))
            _base += gap if float(a[2]) > 30.0 else _ease_turn(gap, float(a[2]) * _nimble(), dt)
    if _m.has("shock") and _wave < 0.0 and not _spent.has("shock") and t >= float(_m.shock[0]) and clip != WHIFF:
        _spent["shock"] = true
        _wave = 0.0
        _wave_at = _floor(_place(_m.shock[1], t, at0, yaw0, 0.0)) if _m.shock[1] != "hands" else _floor((_place("hand_l", t, at0, yaw0, 0.0) + _place("hand_r", t, at0, yaw0, 0.0)) * 0.5)
        (_ground if float(_m.shock[2]) < 2.2 else _quake).strike(_wave_at)
        jolts.append([_wave_at, 1.0])
    _travel(t0, t, aimed)
    _pace = (_here() - at0) / dt if not _afar else Vector3.ZERO
    _root.rotation.y = wrapf(_base + turn, -PI, PI)
    lift = _actor.clip_point(clip, t, "ride").y
    passing = _within(_m.pass, t)
    airborne = _within(_m.air, t)
    trailing = _within(_m.trail, t)
    var hit := _contact(t0, t, at0, yaw0, lift0, player_pos)
    _beats(WHIFF_BEAT if clip == WHIFF else _m.beat, t0, t)
    if _m.has("sweep"):
        if t >= float(_m.sweep[0]) and t <= float(_m.sweep[1]) and not _lost(_m.sweep[2]):
            _ground.sweep(_place(_m.sweep[2], t, _floor(_root.global_position), _root.rotation.y, lift))
        elif t > float(_m.sweep[1]) and t0 <= float(_m.sweep[1]):
            _ground.end_sweep()
    for w: Array in _m.get("skid", []):
        if t >= float(w[0]) and t <= float(w[1]) and t >= _skid:
            _skid = t + 0.06
            for key: String in w[2]:
                _beat("dust", key, w[3])
    if _m.has("grab") and not _caught and not _missed and t > float(_m.grab[1]):
        # 手が空を切った。前へ流れて大きな隙をさらす
        _missed = true
        _show(WHIFF, t, 0.03)      # ここまでは同じ動きなので、つなぎの混ぜは要らない
    if not legs and _m.has("trip"):
        # 脚で踏ん張れない。どの格闘の後も、振った勢いのまま崩れる
        var at_: float = _m.trip[0] if clip != WHIFF else 2.00
        if t >= at_ and not (_m.has("grab") and holding):
            _reel(_m.trip[1])
            return hit
    if _tailed(dt, player_pos):
        _begin(MULE)
        return hit
    if legs and _parried and not chase.on and _m.has("link") and not _over and automatic and _chain < 2 and t0 < float(_m.cut) and t >= float(_m.cut) and _rng.randf() < minf(0.85, 0.25 + 0.2 * _blocked):
        # 受けられた。盾のまま待っていると、つかむか杭を落とす。見て避ければ大きな隙になる
        var reach := _floor(player_pos - _root.global_position).length()
        for n: int in BREAKERS:
            if _allowed(n) and reach <= float(MOVES[n].range.y):
                _chain += 1
                _pace = Vector3.ZERO
                _begin(n)
                return hit
    if legs and furious and not chase.on and _m.has("link") and not _over and automatic and _chain < 2 and t0 < float(_m.cut) and t >= float(_m.cut) and _rng.randf() < Tuning.chain:
        # 点火した後は、振り終わりから次の技へつなぐ。3つ目で必ず切れる
        var gap_now := _floor(player_pos - _root.global_position).length()
        var next := _choose(gap_now, _m.link)
        if next != 0:
            _chain += 1
            _pace = Vector3.ZERO
            _begin(next)
            return hit
    if t >= length and id == RISE:
        phase = "away"
        _away_t = 0.0
        _next_rise_count += 1
        _side = 1.0 if _rng.randf() < 0.5 else -1.0
        trailing = false
        passing = true
        return hit
    if t >= length:
        _chain = 0
        var then: Array = _m.get("then", [])
        _near_run = _near_run + 1 if id in [1, 2, 4, 10, 11, 12] else 0
        _idle(_pause(float(_m.rest)) if then.is_empty() else float(_m.rest))
        if id == RETREAT:
            # 飛び退いた先で一回り見せてから、決めた間合いの技へ
            _wait = _rng.randf_range(0.35, 0.8)
        else:
            _plan()
            if _zone > 0 and _flying():
                _wait += _rng.randf_range(0.2, 0.6)
        _forced = then if id != RETREAT else []
    return hit

## 飛行から人へ戻った後の隙で、真後ろに張り付かれているか。斜め後ろは見えていない
func _tailed(dt: float, player_pos: Vector3) -> bool:
    if not legs or not id in TAILED or _over or clip == WHIFF or not exposed():
        _tail = 0.0
        return false
    var off := _floor(player_pos - _root.global_position)
    var bare := off.length() < TAIL_REACH and off.normalized().dot(-_forward()) > TAIL_CONE
    _tail = _tail + dt if bare else 0.0
    return _tail >= TAIL_TIME

## 機体が床の上でいる所。錐揉みの間だけ、的の場所と違う
func _here() -> Vector3:
    return _ghost if _afar else _floor(_root.global_position)

## 的の場所から見た、機体の本当の場所
func offset() -> Vector3:
    return _ghost - _floor(_root.global_position) if _afar else Vector3.ZERO

## 来る直前に、来る側の床を影が横切る。0〜1、影が無い時は負
func _cross() -> float:
    var u := (_away_t - float(AWAY.shade)) / 0.30
    return u if u >= 0.0 and u <= 1.0 else -1.0

## 影だけの場所(的の場所からのずれ)
func shade_offset(player_pos: Vector3) -> Vector3:
    var u := _cross() if phase == "away" else -1.0
    if u < 0.0:
        return offset()
    var side := screen_right * _side
    var deep := side.cross(Vector3.UP) * _side        # 奥から手前へ
    return _floor(player_pos) + side * lerpf(3.4, 5.2, u) + deep * lerpf(-9.0, 7.0, u) - _floor(_root.global_position)

func hidden() -> bool:
    return phase == "away" or phase == "attack" and id == RISE and clip_time > 1.75

## 螺旋を描いて昇っている間(見えている所だけ)
func spiralling() -> bool:
    return phase == "attack" and id == RISE and clip_time > 0.70 and clip_time < 1.60

## 画面の外にいる間。床の鉄の欠片だけが、来る事と、来る側を知らせる
func _hide(dt: float, player_pos: Vector3) -> void:
    var t0 := _away_t
    _away_t += dt
    var from := screen_right * _side
    var past := func(key: String) -> bool: return t0 < float(AWAY[key]) and _away_t >= float(AWAY[key])
    if past.call("gust"):
        scraps.gust(-from, float(AWAY.dash) - float(AWAY.gust) + 0.5)
    if _away_t >= float(AWAY.gust) + 0.1:
        # 来る側から、床の埃が先に押し寄せる
        var u := inverse_lerp(float(AWAY.gust) + 0.1, float(AWAY.dash), _away_t)
        if fposmod(_away_t, 0.05) < dt:
            _ground.dust(_floor(player_pos) + from * lerpf(6.5, 1.8, u), 0.7, -from)
    if _away_t < float(AWAY.dash) or _over:
        return
    var aim := _floor(player_pos + _player_run * 0.12)
    _anchor = _floor(_root.position)
    _root.rotation.y = atan2(-from.x, -from.z)
    _begin(PIERCE)
    link = 1.0
    _afar = true
    _ghost = aim + from * FAR
    shift = (_ghost - _anchor).rotated(Vector3.UP, -_root.rotation.y)
    _next_rise = Tuning.rise_again

## 穿が当たった。鼻先で押しながら、同じ場所に当たり続ける
func bore() -> void:
    var at := _here()
    var yaw := _base
    _begin(BORE)
    link = 1.0
    _base = yaw
    _anchor = _floor(_root.global_position)
    _ghost = at
    _afar = true
    holding = true

func boring() -> bool:
    return phase == "attack" and id == BORE and holding

## 今までに当たった回数(1〜12)
## 錐揉みの当たりの止まり
func halt(seconds: float) -> void:
    _stall = seconds

func stopped() -> bool:
    return _stall > 0.0

func bore_count() -> int:
    return clampi(floori(clip_time / (BORE_TIME / (BORE_HITS - 1))) + 1, 1, BORE_HITS) if id == BORE else 0

func nose() -> Vector3:
    return _place("nose", clip_time, _here(), _root.rotation.y, lift)

## 自機が床に叩きつけられた所の土煙
func slam(at: Vector3) -> void:
    _ground.emit_footstep(at, Vector2(0.72, 0.95), 0.95)
    jolts.append([at, 0.55])

## 今、大きな隙をさらしているか
func exposed() -> bool:
    return phase == "reel" or not _afar and phase == "attack" and _m.has("open") and (clip != WHIFF and clip != "天鉤" or _missed) and clip_time >= float(_m.open[0]) and clip_time <= float(_m.open[1])

## 今の姿勢で、この位置から斬られた時の損傷の倍率
func open_rate(from: Vector3) -> float:
    if not exposed():
        return 1.0
    if phase == "reel":
        return Tuning.reel_rate
    var off := _floor(from - _root.global_position).normalized()
    if _m.open[2] == "back" and off.dot(_forward()) > 0.1:
        return 1.0
    return float(_m.open[3])

## 当たる攻撃がこの後に残っているか。避けの入力を先に通す合図
func menacing() -> bool:
    if phase != "attack" or clip == WHIFF:
        return false
    if _m.has("grab") and not _caught and not _missed or _wave >= 0.0:
        return true
    for i in _m.hit.size():
        if not _spent.has(i) and clip_time < float(_m.hit[i][1]):
            return true
    return false


## 飛んで来ている間と、その少し前(秒)。カメラは、この間は寄せるのをやめて広く見せる
func rushing(ahead: float) -> bool:
    return phase == "away" or phase == "attack" and (id == RISE or _within(_m.air, clip_time) or _within(_m.air, clip_time + ahead))
