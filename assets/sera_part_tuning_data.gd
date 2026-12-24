extends RefCounted
## パーツごとの動きの調整値。sera-motion のアプリの書き出しをそのまま入れる。
## 空なら、どの動きも調整前と変わらない。入れ替えたら VERSION を1つ上げる。
const VERSION := 5
const ENTRIES := [
    # 大剣は、胴と腕の幅が変わっても両手を柄に合わせる。
    {"slot": "arms", "part": "WHT", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "ARIA", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "R07", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "S04", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "NEON", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "S13", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "S01", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "FIN", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "TIN", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "PAK", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "ORG", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "KRG", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
]
