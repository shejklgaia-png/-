extends RefCounted
## 戦う地域の分け方。名前、色、光、景色と、どのボスがどの地域にいるかを、ここだけで決める。
## ゲートの画面(sera_gate_menu.gd)と、戦闘の背景(sera_battle_stage.gd)の両方が読む。
##
## 新しいボスは、command_nexus.gd の BOSS_ENTRIES に足した後、下の BOSSES にも1行足す。
## 絵は assets/ui/bosses/場面名.webp(名鑑の透過画像を 360x250 に収めた物)。
## 足し忘れても戦える。ゲートでは「その他」に出て、背景は元の青灰色のままになる。
##
##  sky 地平の色 / top 真上の色 / cloud 雲 / ground 床 / line 床の線 / mark 床の模様
##  tones 遠景の材料の色(明・中・暗・差し色) / glow 灯りの色 / sun, ambient 機体に当たる光の色
##  haze 床が地平の色へ溶け始める距離と、溶けきる距離(m)
const AREAS: Array[Dictionary] = [
    {"id": "scrap", "name": "廃材平原", "code": "SCRAP PLAIN",
        "sky": Color("#a68c78"), "top": Color("#5f5e68"), "cloud": Color("#8b7a72"),
        "ground": Color("#3d3431"), "line": Color("#231c1a"), "mark": Color("#4a3e38"),
        "tones": [Color("#9b6746"), Color("#74503e"), Color("#4f3d38"), Color("#7d8184")], "glow": Color("#e8c49a"),
        "sun": Color("#fbe9d6"), "ambient": Color("#c6c0c6"), "haze": Vector2(16.0, 120.0)},
    {"id": "front", "name": "旧防衛線", "code": "OLD FRONT",
        "sky": Color("#aea68c"), "top": Color("#5d6563"), "cloud": Color("#98937f"),
        "ground": Color("#403f36"), "line": Color("#26261f"), "mark": Color("#4d4b3e"),
        "tones": [Color("#8d886f"), Color("#6b6a59"), Color("#4b4d45"), Color("#a2643c")], "glow": Color("#e3d49a"),
        "sun": Color("#f6eeda"), "ambient": Color("#c1c4c4"), "haze": Vector2(16.0, 125.0)},
    {"id": "works", "name": "白色工廠", "code": "WHITE WORKS",
        "sky": Color("#6d828d"), "top": Color("#36464f"), "cloud": Color("#5a6e79"),
        "ground": Color("#343e47"), "line": Color("#1d252c"), "mark": Color("#46525b"),
        "tones": [Color("#7b8d97"), Color("#566872"), Color("#3a4a54"), Color("#b08d43")], "glow": Color("#d8e6c8"),
        "sun": Color("#e3ecff"), "ambient": Color("#b6c6dc"), "haze": Vector2(18.0, 125.0)},
    {"id": "skyway", "name": "高架空路", "code": "SKYWAY",
        "sky": Color("#83a3b7"), "top": Color("#41698c"), "cloud": Color("#a9c0cc"),
        "ground": Color("#39424c"), "line": Color("#212830"), "mark": Color("#8b979d"),
        "tones": [Color("#8496a2"), Color("#5f7484"), Color("#435766"), Color("#b5763f")], "glow": Color("#e6eef0"),
        "sun": Color("#eef2ff"), "ambient": Color("#bccbe2"), "haze": Vector2(20.0, 130.0)},
    {"id": "cathedral", "name": "大聖堂跡", "code": "CATHEDRAL",
        "sky": Color("#94767f"), "top": Color("#40364d"), "cloud": Color("#7a6170"),
        "ground": Color("#3a333c"), "line": Color("#211c24"), "mark": Color("#4a4049"),
        "tones": [Color("#7f6b75"), Color("#5e4f5d"), Color("#423848"), Color("#a5824e")], "glow": Color("#efc48e"),
        "sun": Color("#f6e4e2"), "ambient": Color("#c0bdd0"), "haze": Vector2(16.0, 120.0)},
    {"id": "mist", "name": "霧の森", "code": "MIST WOODS",
        "sky": Color("#a4b7af"), "top": Color("#58706a"), "cloud": Color("#b4c4bc"),
        "ground": Color("#3b4743"), "line": Color("#232c29"), "mark": Color("#4a5954"),
        "tones": [Color("#6e827a"), Color("#50635c"), Color("#394a45"), Color("#8a6f4a")], "glow": Color("#e2ece2"),
        "sun": Color("#e8f2ea"), "ambient": Color("#bccbcb"), "haze": Vector2(12.0, 92.0)},
]
const BOSSES: Dictionary = {
    "res://scenes/bittaran_battle.tscn": "scrap",
    "res://rustape_gate/rustape_battle.tscn": "scrap",
    "res://grinder_gate/grinder_battle.tscn": "scrap",
    "res://tusker_gate/tusker_battle.tscn": "scrap",
    "res://smasher_gate/smasher_battle.tscn": "scrap",
    "res://mega/mega_battle.tscn": "scrap",
    "res://quad_gate/quad_battle.tscn": "front",
    "res://quad_gate/quad_type2_battle.tscn": "front",
    "res://walker_gate/barrage_battle.tscn": "front",
    "res://walker_gate/rampart_battle.tscn": "front",
    "res://walker_gate/longbow_battle.tscn": "front",
    "res://taran_gate/arsenal_battle.tscn": "front",
    "res://quartet_gate/boss_h_battle.tscn": "works",
    "res://quartet_gate/boss_b_battle.tscn": "works",
    "res://quartet_gate/boss_g_battle.tscn": "works",
    "res://quartet_gate/boss_i_battle.tscn": "works",
    "res://orblance_gate/orblance_battle.tscn": "works",
    "res://kite_gate/kite_battle.tscn": "skyway",
    "res://walker_gate/gale_battle.tscn": "skyway",
    "res://gheli_gate/gheli_battle.tscn": "skyway",
    "res://bikeman_gate/bikeman_battle.tscn": "skyway",
    "res://taran_gate/hover_battle.tscn": "skyway",
    "res://paladin_gate/paladin_battle.tscn": "cathedral",
    "res://danseuse_gate/danseuse_battle.tscn": "cathedral",
    "res://marion_gate/marion_battle.tscn": "cathedral",
    "res://aries_gate/aries_battle.tscn": "cathedral",
    "res://rabbit_gate/halo_rabbit_battle.tscn": "mist",
    "res://rabbit_gate/blade_rabbit_battle.tscn": "mist",
    "res://walker_gate/nox_battle.tscn": "mist",
    "res://basilisk_gate/basilisk_battle.tscn": "mist",
    "res://taran_gate/serpent_battle.tscn": "mist",
}


static func area(id: String) -> Dictionary:
    for entry in AREAS:
        if entry["id"] == id:
            return entry
    return {}


## 戦闘の部品から、どの場面で戦っているかをたどる。地域のない場面(トレーニングなど)は空。
static func scene_of(node: Node) -> String:
    var cursor := node
    while cursor != null:
        if BOSSES.has(cursor.scene_file_path):
            return cursor.scene_file_path
        cursor = cursor.get_parent()
    return ""


## その地域の中で何番目のボスか。遠景の並びを変えるのに使う。
static func order_of(scene: String) -> int:
    var index := 0
    for other in BOSSES:
        if other == scene:
            return index
        if BOSSES[other] == BOSSES.get(scene, ""):
            index += 1
    return 0
