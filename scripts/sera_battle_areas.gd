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
##
## 色の決まり(実測と由来は docs/ledger の「color-balance」):
##  床の明るさは L* 28〜34。これより暗いと機体の暗い関節と銃が沈み、明るいと白い装甲が映えない。
##  床の色味は地域ごとに変え、鮮やかさ C* は8まで。どの地域も茶色へ寄せない。隣り合う地域とは色差5以上離す。
##  空の C* は14まで。上へ行くほど暗くし、体力などの白い文字を読めるようにする。sun, ambient, glow は機体と灯りの色なので触らない。
const AREAS: Array[Dictionary] = [
    {"id": "scrap", "name": "廃材平原", "code": "SCRAP PLAIN",
        "sky": Color("#a48e7d"), "top": Color("#54545b"), "cloud": Color("#8a7c74"),
        "ground": Color("#4e403c"), "line": Color("#312825"), "mark": Color("#5e4e46"),
        "tones": [Color("#906d57"), Color("#6f574a"), Color("#50433f"), Color("#7e8285")], "glow": Color("#e8c49a"),
        "sun": Color("#fbe9d6"), "ambient": Color("#c6c0c6"), "haze": Vector2(16.0, 120.0)},
    {"id": "front", "name": "旧防衛線", "code": "OLD FRONT",
        "sky": Color("#aea894"), "top": Color("#4d5455"), "cloud": Color("#9a9686"),
        "ground": Color("#434339"), "line": Color("#292923"), "mark": Color("#504f43"),
        "tones": [Color("#8d8977"), Color("#6e6c5f"), Color("#4f4f47"), Color("#986a4e")], "glow": Color("#e3d49a"),
        "sun": Color("#f6eeda"), "ambient": Color("#c1c4c4"), "haze": Vector2(16.0, 125.0)},
    {"id": "works", "name": "白色工廠", "code": "WHITE WORKS",
        "sky": Color("#6a7c85"), "top": Color("#37444b"), "cloud": Color("#596b73"),
        "ground": Color("#4a5052"), "line": Color("#2c3134"), "mark": Color("#5d6366"),
        "tones": [Color("#7d8b93"), Color("#596870"), Color("#3f4c54"), Color("#a98e5d")], "glow": Color("#d8e6c8"),
        "sun": Color("#e3ecff"), "ambient": Color("#b6c6dc"), "haze": Vector2(18.0, 125.0)},
    {"id": "skyway", "name": "高架空路", "code": "SKYWAY",
        "sky": Color("#84a2b5"), "top": Color("#3a5d78"), "cloud": Color("#acc0ca"),
        "ground": Color("#404952"), "line": Color("#272e34"), "mark": Color("#8e969c"),
        "tones": [Color("#8596a1"), Color("#637683"), Color("#475865"), Color("#aa7b57")], "glow": Color("#e6eef0"),
        "sun": Color("#eef2ff"), "ambient": Color("#bccbe2"), "haze": Vector2(20.0, 130.0)},
    {"id": "cathedral", "name": "大聖堂跡", "code": "CATHEDRAL",
        "sky": Color("#8c717a"), "top": Color("#3f374a"), "cloud": Color("#76616e"),
        "ground": Color("#4b404a"), "line": Color("#2d262d"), "mark": Color("#5a4e57"),
        "tones": [Color("#7a6a74"), Color("#5c505c"), Color("#433a48"), Color("#9f845e")], "glow": Color("#efc48e"),
        "sun": Color("#f6e4e2"), "ambient": Color("#c0bdd0"), "haze": Vector2(16.0, 120.0)},
    {"id": "mist", "name": "霧の森", "code": "MIST WOODS",
        "sky": Color("#9eb1a9"), "top": Color("#465854"), "cloud": Color("#b4c3bc"),
        "ground": Color("#3d4945"), "line": Color("#252e2b"), "mark": Color("#4d5c55"),
        "tones": [Color("#70817a"), Color("#53635d"), Color("#3e4c47"), Color("#867055")], "glow": Color("#e2ece2"),
        "sun": Color("#e8f2ea"), "ambient": Color("#bccbcb"), "haze": Vector2(12.0, 92.0)},
]
const BOSSES: Dictionary = {
    "res://scenes/bittaran_battle.tscn": "scrap",
    "res://rustape_gate/rustape_battle.tscn": "scrap",
    "res://grinder_gate/grinder_battle.tscn": "scrap",
    "res://tusker_gate/tusker_battle.tscn": "scrap",
    "res://smasher_gate/smasher_battle.tscn": "scrap",
    "res://mega/mega_battle.tscn": "scrap",
    "res://renso_gate/renso_battle.tscn": "front",
    "res://quad_gate/quad_battle.tscn": "front",
    "res://quad_gate/quad_type2_battle.tscn": "front",
    "res://walker_gate/barrage_battle.tscn": "front",
    "res://walker_gate/rampart_battle.tscn": "front",
    "res://walker_gate/longbow_battle.tscn": "front",
    "res://bulwark_gate/bulwark_battle.tscn": "front",
    "res://taran_gate/arsenal_battle.tscn": "front",
    "res://orblance_gate/orblance_battle.tscn": "works",
    "res://works_gate/works_bittaran_battle.tscn": "works",
    "res://works_gate/works_million_bittaran_battle.tscn": "works",
    "res://works_gate/works_slim_bittaran_battle.tscn": "works",
    "res://kite_gate/kite_battle.tscn": "skyway",
    "res://kite_gate/kite_fine_battle.tscn": "skyway",
    "res://walker_gate/gale_battle.tscn": "skyway",
    "res://gheli_gate/gheli_battle.tscn": "skyway",
    "res://bikeman_gate/bikeman_battle.tscn": "skyway",
    "res://taran_gate/hover_battle.tscn": "skyway",
    "res://stingray_gate/stingray_battle.tscn": "skyway",
    "res://downburst_gate/downburst_battle.tscn": "skyway",
    "res://quadtwin_gate/quadtwin_battle.tscn": "skyway",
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
## 消したボスが使っていた番号の数。残ったボスの遠景の並びを、消す前と同じに保つ。
const RETIRED_ORDERS: Dictionary = {"works": 4}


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
    var index: int = RETIRED_ORDERS.get(BOSSES.get(scene, ""), 0)
    for other in BOSSES:
        if other == scene:
            return index
        if BOSSES[other] == BOSSES.get(scene, ""):
            index += 1
    return 0
