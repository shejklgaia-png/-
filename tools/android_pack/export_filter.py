#!/usr/bin/env python3
"""本編から作るAPKへ、制作用のファイルを入れない。使い方は README_ja.md。
  export_filter.py           いまの exclude_filter が、ゲームに要るファイルを外していないか確かめる
  export_filter.py --write   exclude_filter を作り直して export_presets.cfg へ書く
ゲームのコードと場面が名前を挙げている tools/ のファイルは、自動で残す。"""
import re, subprocess, sys
from collections import Counter
from fnmatch import fnmatchcase
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
CFG = ROOT / "export_presets.cfg"
WORK = ("tools/", "docs/", "tests/")
# 制作の原本や旧版と、まだ使っていない候補の曲。ゲームのコードはどこからも読まない(本編のリポジトリには残す)。曲を使う時は、ここから外す。
RETIRED = """
assets/nexus/r6/atlas.jpg assets/nexus/r6/bulkhead.jpg assets/nexus/r6/interior.scn
renso_gate/RENSO.glb quadtwin_gate/QUADTWIN.glb models/bosses/bittaran_r5.glb models/bosses/bittaran_r5_runtime.scn models/bosses/bittaran_r5_telescope.scn models/bosses/bittaran_r6.glb assets/crate/crate_v17_2* assets/crate/yard_shell.res opening/cinema/assets/crate_r2_* assets/opening/reclaimer_r01.bin
models/modular/krg_r01* models/modular/krg_r02* models/modular/neon_r13* models/modular/neon_r15* models/modular/neon_r16* models/modular/neon_r17* models/modular/vespa_r10* models/modular/r07_fit.glb models/modular/r07_fit_variants* models/modular/heavy_white_r23* models/modular/r07_fit_split.glb
models/modular/ast_r01* models/modular/ast_r02* models/modular/rai_r04* models/modular/tar_r04* models/modular/fuj_r04* models/modular/fin_r13* models/modular/ivr_r01* models/modular/lps_r01* models/modular/dom_r01* models/modular/aria_r8* models/modular/s01_fit26.glb models/modular/s13_heavy_r04* models/modular/s13_heavy_r05* models/modular/sui_r01* models/modular/tin_r01* models/modular/hwk_r01* models/modular/rin_r01* models/modular/val_r01* models/modular/obs_r01* models/modular/snd_r01* models/modular/swf_r01* models/modular/s13_r4*
BGM/Neural?Flow.mp3 BGM/steel_riot/*.ogg BGM/break_circuit/*.ogg BGM/sera_twin_lights_loop.ogg
assets/fonts/NotoSansJP-VF.woff2 assets/fonts/MPLUS2-VF.woff2 assets/fonts/MPLUS1Code-VF.woff2
assets/fonts/IBMPlexSansJP-Medium.woff2 assets/fonts/IBMPlexSansJP-Bold.woff2
assets/fonts/IBMPlexMono-Medium.woff2 assets/fonts/Rajdhani-Bold.woff2
assets/slash_C_*.png assets/slash_C_preview.jpg assets/slash_arc_*.png
assets/sera_slash_sheet_*.png assets/sword_fx_*.png assets/v30_clean_arc_contact.png
assets/base/smelter_flame_flipbook.png
assets/sera_v107_motion_data.gd assets/sera_v111_motion_data.gd
assets/sera_melee1_short.wav assets/sera_melee2_long.wav assets/*_source.mp3
scripts/sera_normal_f1_motion.gd assets/sera_normal_f1_keys.gd
assets/grave_h05/*.png assets/grave_h05/mesh.bin scripts/sera_grave_head.gd shaders/sera_grave_r13.gdshader
""".split()
# ゲームから消した装備(2026-12-27: F1の腕 A03、R24の胴 T03、BST-S01 のブースター B03。頭の アイリス H02・グレイブ H05 は上の RETIRED)の原本。装備台帳の行に名前が残るが、どこからも読まない。
GONE = re.compile(r"tools/(equipment_intake/(f1_|r24_|bst_s01_)|modeling_studio/(f1_mechanical_|torso_r24|type_s_booster_))")
# 別の機体に役目を譲って消した機体(2026-12-28: セラワン S01 → ラピス)。モデルの名前は、前のセーブを読むための装備台帳の行にだけ残る。
LEDGER_ONLY = {"models/modular/s01_fit26.glb"}
CODE = (".gd", ".tscn", ".tres", ".godot", ".gdshader", ".gdshaderinc")
TEXT = CODE + (".json",)
SKIP = (".import", ".uid", ".md", ".py", ".txt", ".html", ".yml", ".sh", ".java", ".blend", ".bbmodel", ".gradle", ".xml", ".gdignore")  # もともとAPKに入らない

files = subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, check=True).stdout.decode().split("\0")[:-1]
count = Counter(p.rsplit("/", 1)[-1] for p in files)
read = lambda p: (ROOT / p).read_text(encoding="utf-8", errors="replace")


def code(p):
    """注釈だけの行を除いた中身。"""
    return re.sub(r"(?m)^[ \t]*#.*$", "", read(p)) if p.endswith(".gd") else read(p)


def needed():
    """ゲーム側が名前を挙げている作業用ファイルと、そこからさらに読まれる物。"""
    work = {p: p.rsplit("/", 1)[-1] for p in files if p.startswith(WORK) and not p.endswith(SKIP) and not GONE.match(p)}
    todo = [p for p in files if p.endswith(CODE) and not p.startswith(WORK)]
    keep = set()
    while todo:
        text = code(todo.pop())
        names = set(re.findall(r"(?<![\w.\-])[\w\-]{1,99}(?:\.[\w\-]{1,99}){1,4}", text))
        for p, name in work.items():
            if p not in keep and name in names and (count[name] == 1 or p in text):
                keep.add(p)
                if p.endswith(TEXT): todo.append(p)
    return keep


def match(path, pattern):
    return fnmatchcase(path.lower(), pattern.lower())


def patterns(keep):
    """残す物に当たらない、いちばん短い前方一致を集める。"""
    out, low = [], [k.lower() for k in keep]
    for p in sorted(p for p in files if p.startswith(WORK) and p not in keep and not p.endswith(SKIP)):
        if any(match(p, o) for o in out): continue
        for n in range(p.index("/") + 1, len(p) + 1):
            if not any(k.startswith(p[:n].lower()) for k in low): break
        else: continue
        out.append(p[:n] + ("*" if n < len(p) else ""))
    return out


def main():
    keep, text = needed(), CFG.read_text(encoding="utf-8")
    if "--write" in sys.argv:
        text = re.sub(r'(?m)^exclude_filter=".*"$', lambda _: 'exclude_filter="%s"' % ",".join(patterns(keep) + RETIRED), text, count=1)
        CFG.write_text(text, encoding="utf-8")
    rules = re.search(r'(?m)^exclude_filter="(.*)"$', text)[1].split(",")
    out = [p for p in files if any(match(p, r) for r in rules)]
    bad = sorted(set(out) & keep)
    old = {p: n for p in out for n in [p.rsplit("/", 1)[-1]] if not p.startswith(WORK) and not p.endswith(SKIP)}
    for q in files:   # 旧版のつもりで外した物を、コードが読み始めていないか
        if q.endswith(CODE) and not q.startswith(WORK) and q not in old:
            t = code(q); bad += [f"{p} ← {q}" for p, n in old.items() if (p in t or count[n] == 1 and n in t) and not (p in LEDGER_ONLY and q == "scripts/sera_prototype_catalog.gd")]
    print(f"外す規則 {len(rules)}、外れるファイル {len(out)}、残す作業用ファイル {len(keep)}")
    for p in sorted(keep): print("  残す", p)
    if bad: sys.exit("ゲームに要るファイルが外れています: " + ", ".join(bad))
    # 変換して入れると、GLBに書いた移動量(extras.travel)が消え、ボスの位置が壊れる
    raw = [p for p in files if re.search(r"_gate/[^/]+\.glb$", p) and not (p + ".import" in files and 'importer="keep"' in read(p + ".import"))]
    if raw: sys.exit('ボスのGLBが元のまま入りません。同じ場所の .import を importer="keep" にして、gitに加えてください: ' + ", ".join(raw))


if __name__ == "__main__":
    main()
