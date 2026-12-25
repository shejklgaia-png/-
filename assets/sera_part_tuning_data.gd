extends RefCounted
## パーツごとの動きの調整値。sera-motion のアプリの書き出しをそのまま入れる。
## 空なら、どの動きも調整前と変わらない。入れ替えたら VERSION を1つ上げる。
const VERSION := 7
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
    {"slot": "arms", "part": "AST", "motion": "*", "weapon": "GS", "torso": "*", "v": {"hold": 100.0}},
    # 両手斧(WR15)も同じ。
    {"slot": "arms", "part": "WHT", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "ARIA", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "R07", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "S04", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "NEON", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "S13", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "S01", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "FIN", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "TIN", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "PAK", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "ORG", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "KRG", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    {"slot": "arms", "part": "AST", "motion": "*", "weapon": "AXH", "torso": "*", "v": {"hold": 100.0}},
    # 斧は頭が広いので、走る時だけ先端を上げて床から離す。
    {"slot": "arms", "part": "WHT", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 12.0}},
    {"slot": "arms", "part": "ARIA", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 12.0}},
    {"slot": "arms", "part": "S04", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 14.0}},
    {"slot": "arms", "part": "NEON", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 12.0}},
    {"slot": "arms", "part": "S13", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 14.0}},
    {"slot": "arms", "part": "S01", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 12.0}},
    {"slot": "arms", "part": "FIN", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 12.0}},
    {"slot": "arms", "part": "TIN", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 24.0}},
    {"slot": "arms", "part": "PAK", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 12.0}},
    {"slot": "arms", "part": "ORG", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 12.0}},
    {"slot": "arms", "part": "KRG", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 20.0}},
    {"slot": "arms", "part": "AST", "motion": "run", "weapon": "AXH", "torso": "*", "v": {"blade_pitch": 24.0}},
    {"slot": "arms", "part": "AST", "motion": "run", "weapon": "GS", "torso": "*", "v": {"blade_pitch": 8.0}},
]
