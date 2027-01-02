extends RefCounted
## 配布用のアプリ(通常モードだけ)かどうか。配布用は tools/android_pack/build_app.py --public が作る。
## 開発用のボタンや表示は dev() の時だけ出す。中身は同じ main で、配布用だけの別の中身は作らない。
const PUBLIC := "sera_public"

static func dev() -> bool:
    return not OS.has_feature(PUBLIC)

## --demo は配布用の制限も受ける。通常の配布用とは別のアプリ・セーブ領域。
static func demo() -> bool:
    return OS.has_feature("sera_demo")

const DEMO_MACHINES := ["WHT", "KRG", "FIN"]
const DEMO_BATTLES := [
    "res://works_gate/works_slim_bittaran_battle.tscn",
    "res://kite_gate/kite_fine_battle.tscn",
    "res://quadtwin_gate/quadtwin_battle.tscn",
    "res://downburst_gate/downburst_battle.tscn",
    "res://renso_gate/renso_battle.tscn",
    "res://mega/mega_battle.tscn",
    "res://gheli_gate/gheli_battle.tscn",
]

static func demo_allows(slot: String, rig_set: String) -> bool:
    if slot == "weapon_r":
        return rig_set in ["AMB", "GS"]
    if slot == "weapon_l":
        return rig_set == "AMB"
    return rig_set in DEMO_MACHINES
