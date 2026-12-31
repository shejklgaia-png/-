#!/usr/bin/env python3
"""ダウンバースト戦を出撃ゲートに出す。配信の了承が出た時に、本編で1回だけ動かす。2回動かしても変わらない。
  python3 tools/downburst/open_gate.py [本編のフォルダ]
地域の一覧は並び順で遠景が決まるので、その地域のいちばん後ろに足す(ほかのボスの遠景を変えない)。
する事: 出撃ゲートの一覧、地域(高架空路)、難しさの選択へ1行ずつ足す / ボスの絵を置く / downburst_gate/.gdignore を消す。
その後に Godot で一度読み込み(--import)、できた .import と .uid もコミットに入れる。"""
import shutil, sys
from pathlib import Path
ROOT = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).resolve().parents[2])
SCENE = "res://downburst_gate/downburst_battle.tscn"
ROWS = [
    ("scripts/command_nexus.gd", '    {"name": "カイト  /  KITE", "scene": "res://kite_gate/kite_battle.tscn"},\n', '    {"name": "ダウンバースト  /  DOWNBURST", "scene": "%s"},\n' % SCENE),
    ("scripts/sera_battle_areas.gd", '    "res://paladin_gate/paladin_battle.tscn": "cathedral",\n', '    "%s": "skyway",\n' % SCENE),
    ("scripts/sera_gate_menu.gd", '    "res://kite_gate/kite_battle.tscn": preload("res://kite_gate/kite_tuning.gd"),\n', '    "%s": preload("res://downburst_gate/downburst_tuning.gd"),\n' % SCENE),
]
for path, before, row in ROWS:
    p = ROOT / path; s = p.read_text(encoding="utf-8")
    if SCENE in s:
        print("もう入っている", path); continue
    if s.count(before) != 1:
        sys.exit("中止: %s の目印の行が %d 個ある" % (path, s.count(before)))
    p.write_text(s.replace(before, row + before), encoding="utf-8"); print("足した", path)
portrait = ROOT / "downburst_gate/portrait.webp"
if portrait.exists():
    shutil.move(portrait, ROOT / "assets/ui/bosses/downburst.webp")
(ROOT / "downburst_gate/.gdignore").unlink(missing_ok=True)
print("絵を置き、.gdignore を消した。次は Godot の --import")
