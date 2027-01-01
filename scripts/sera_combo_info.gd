extends RefCounted
## コンボセット選択画面に出す、武器種とコンボセットの名前・説明・見本の動き。
## 動きそのものは assets/arms/poses.gd（ノーマルは、各武器のもともとの連撃）。
const HandRules = preload("res://scripts/sera_hand_equipment_rules.gd")

## 並べる順。title=見出し、tab=切替ボタンの行、icon=武器種の絵に使う装備
const GROUPS := {
    "TWIN": {"title": "ツインブレード", "tab": ["ツイン", "ブレード"], "icon": "WR45"},
    "FIST": {"title": "ナックル", "tab": ["ナックル"], "icon": "WR50"},
    "POLE": {"title": "ポール", "tab": ["ポール"], "icon": "WR55"},
    "PILE": {"title": "パイルバンカー", "tab": ["パイル", "バンカー"], "icon": "WR75"},
    "GREAT": {"title": "両手剣", "tab": ["両手剣"], "icon": "WR05"},
    "LONG": {"title": "長剣", "tab": ["長剣"], "icon": "WR61"},
    "KATANA": {"title": "刀", "tab": ["刀"], "icon": "WR03"},
    "CLAW": {"title": "クロー", "tab": ["クロー"], "icon": "WR18"},
}
## name=名前、steps=段数、note=説明、moves=[入力, 技]の並び
const SETS := {
    "RUSH": {"name": "ラッシュ", "steps": "2段", "note": "少ない入力で長く斬り続ける。2段目は高速の連打。",
        "moves": [["前・左・右", "2段のあと、高速で移動しながら斬る"]]},
    "QUICK": {"name": "クイック", "steps": "5段", "note": "手数の多い5段。5段目は、連打から重い一撃へつなぐ。",
        "moves": [["前・左・右", "段数を保ったまま、移動しながら斬る"], ["後", "離れながら斬る。すぐ前で再接近"]]},
    "STRIKE": {"name": "ストライク", "steps": "終わりなし", "note": "入力ごとに技を選ぶ。どの打撃のあとにも次を出せる。",
        "moves": [["タップ", "ジャブ"], ["前", "ストレート"], ["左・右", "フック"], ["後", "アッパー"]]},
    "SENBU": {"name": "旋武", "steps": "3段", "note": "回転薙ぎ、8の字の3連撃、跳んで叩きつけ。\n連打が速いほど、動きも速くなる。", "moves": []},
    "THRUST": {"name": "スラスト", "steps": "4段", "note": "遠い間合いから、振りと突きを重ねる。\n4段目は、右肩ごとの大突き。", "moves": []},
    "BREACH": {"name": "ブリーチ", "steps": "1段", "note": "腕を引いて溜め、伸びきる瞬間に杭を撃ち込む重い一撃。\nトリプルバンカーは、続けて3発撃つ。", "moves": []},
    "ROYAL": {"name": "ロイヤル", "steps": "3段", "note": "体ごと回りながら斬る剣術。3段目は、縦に斬り落とす。",
        "moves": [["左・右", "敵のまわりを回り込みながら、2回斬る"]]},
    "GHEAVY": {"name": "ヘヴィ", "steps": "3段", "note": "浮いて溜めてから斬る、重い3段。長く溜めるほど重い。\n3段目は、真上を通して後ろへ構え、縦に斬り落とす。",
        "moves": [["タップ", "溜める。もう一度タップで斬る"], ["溜め中にドラッグ", "敵を向いたまま、ゆっくり飛んで動く"]]},
    "FLOW": {"name": "フロウ", "steps": "3段", "note": "構え・誘導中のフリックで初段を選ぶ。敵が遠くても剣を振り、空振りからも次の技につなげる。\nタップだけなら、袈裟斬り、十字の2連、溜め斬り。",
        "moves": [["後", "剣を右肩から浮かせて引き、重く斬り下ろす。引いたままで2段階まで溜まる"], ["前", "低く長く詰めて、斬り上げる"], ["左・右", "その場で斜めに斬り下ろし、1回転して斬り上げる"]]},
    "IAI": {"name": "イアイ", "steps": "2段", "note": "刀を納めて待つ。居合斬りから、大袈裟斬りへつなぐ。",
        "moves": [["前", "柄で突く"], ["左・右", "構えたまま回避"], ["後", "鞘で打って下がる"]]},
    "KHEAVY": {"name": "ヘビィ", "steps": "3段", "note": "抜いた刀を高く構え、体ごと振り抜く。\n3段目は、跳んで真上から斬る。",
        "moves": [["前", "長く溜めて振り下ろす。溜めの間はひるみにくい"]]},
    "RIPPER": {"name": "リッパー", "steps": "3段", "note": "低く構え、左右の爪で裂く。3段目は両手で叩きつける。",
        "moves": [["前後左右", "斬りながら、向きごとに違う動きで離れる"]]},
    "NORMAL_GREAT": {"name": "ノーマル", "steps": "3段", "note": "腰から回して、斜めに斬り下ろし、横に薙ぎ、振りかぶって叩き斬る。", "moves": []},
    "NORMAL_LONG": {"name": "ノーマル", "steps": "3段", "note": "両手剣と同じ連撃。斜め、横、縦と、腰から大きく斬る。", "moves": []},
    "NORMAL_KATANA": {"name": "ノーマル", "steps": "2段", "note": "もともとの連撃。抜いて斬り、踏み込んで斬り下ろす。", "moves": []},
    "NORMAL_CLAW": {"name": "ノーマル", "steps": "3段", "note": "もともとの連撃。右、左、両手と裂く。", "moves": []},
}
## 見本の動き。1枚の絵に、左上から順にコマを並べてある。[コマ数, 1行のコマ数]
const PREVIEW := "res://assets/arms/previews/%s.webp"
const PREVIEW_FPS := 12.0
const FRAMES := {
    "RUSH": [69, 9], "QUICK": [79, 10], "STRIKE": [70, 9], "SENBU": [89, 10], "THRUST": [74, 9], "ROYAL": [77, 9], "GHEAVY": [75, 9], "FLOW": [63, 9], "BREACH": [16, 4],
    "IAI": [37, 7], "KHEAVY": [58, 9], "RIPPER": [74, 9], "NORMAL_GREAT": [30, 6], "NORMAL_LONG": [30, 6], "NORMAL_KATANA": [16, 5], "NORMAL_CLAW": [24, 5]}

static func key_of(group: String, chosen: String) -> String:
    return "NORMAL_" + group if chosen == HandRules.NORMAL else chosen

static func name_of(group: String, chosen: String) -> String:
    return str(SETS[key_of(group, chosen)]["name"])
