#!/usr/bin/env python3
"""アプリ本体(APK)に入れる物を小さくする。build_app.py が、書き出す前の写しにだけ使う。main のファイルは変えない。
  slim.py fonts ソースの写し    取り込みの前。フォントから、ゲームで使わない記号の絵文字(私用領域)を外す
  slim.py assets ソースの写し   取り込みの後。大きな絵は品質98のWebP、ほかは中身の変わらない詰め直し(diet.py)
要: pip install zstandard pillow fonttools"""
import hashlib, io, re, struct, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import diet
QUALITY = 98                # 2026-12-27、比較画像を見たユーザーの許可
LARGE = 400_000             # これより大きい、縮小版つきの色の絵だけを圧縮する
KEEP = re.compile(r"mask|logo|_ORM", re.I)   # 数値として読む絵と、ロゴは無劣化のまま
FONTS = ("MoralerspaceNeon-Regular", "MoralerspaceNeon-Bold")


def fonts(src):
    from fontTools import subset
    from fontTools.ttLib import TTFont
    for name in FONTS:
        path = src / f"assets/fonts/{name}.ttf"; before = path.stat().st_size
        font = TTFont(path, recalcBBoxes=False, recalcTimestamp=False); options = subset.Options()
        options.layout_features = ["*"]; options.name_IDs = ["*"]; options.name_languages = ["*"]; options.notdef_outline = True; options.recalc_bounds = False
        want = [c for c in font.getBestCmap() if not (0xE000 <= c <= 0xF8FF or c >= 0xF0000)]
        cut = subset.Subsetter(options); cut.populate(unicodes=want); cut.subset(font); font.save(path)
        assert set(want) <= set(TTFont(path).getBestCmap()), name
        print(f"{name}: {before:,} -> {path.stat().st_size:,}")


def lossy(b, name):
    """縮小版つきの無劣化の絵を、縮小版ごとに品質98のWebPへ。対象でなければ None"""
    from PIL import Image
    if len(b) < LARGE or KEEP.search(name) or b[:4] != b"GST2" or struct.unpack_from("<I", b, 36)[0] != 2 or not struct.unpack_from("<I", b, 44)[0]: return None
    at = 52; out = [b[:52]]
    while at < len(b):
        size = struct.unpack_from("<I", b, at)[0]; d = b[at+4:at+4+size]; at += 4+size
        if d[12:16] != b"VP8L": return None
        a = Image.open(io.BytesIO(d)); a.load()
        if a.mode != "RGB": return None
        f = io.BytesIO(); a.save(f, "WEBP", quality=QUALITY, method=6); c = Image.open(io.BytesIO(f.getvalue())); assert (c.mode, c.size) == (a.mode, a.size)
        d = min(d, f.getvalue(), key=len); out.append(struct.pack("<I", len(d))+d)
    return b"".join(out)


def one(path):
    b = path.read_bytes(); c = lossy(b, path.name) if path.suffix == ".ctex" else None; kind = path.suffix + ("(圧縮)" if c else "")
    c = c or diet.small(path)
    if len(c) < len(b): path.write_bytes(c)
    return path, kind, len(b), min(len(b), len(c))


def assets(src):
    jobs = [p for p in (src / ".godot/imported").iterdir() if p.suffix in (".ctex", ".scn", ".res")]
    jobs += [p for p in src.rglob("*") if p.suffix in (".glb", ".scn", ".res") and ".godot" not in p.parts and p.is_file()
        and (p.suffix != ".glb" or 'importer="keep"' in Path(f"{p}.import").read_text() if Path(f"{p}.import").exists() else p.suffix != ".glb")]
    jobs.sort(key=lambda p: -p.stat().st_size); total = {}; changed = set()
    with ProcessPoolExecutor() as pool:
        for path, kind, a, b in pool.map(one, jobs):
            t = total.setdefault(kind, [0, 0, 0]); t[0] += 1; t[1] += a; t[2] += b
            if a != b: changed.add(path)
    # 取り込み結果の控え(md5)も直す。直さないと、書き出す時にGodotが元の絵から取り込み直す
    for note in (src / ".godot/imported").glob("*.md5"):
        made = [p for p in (note.with_suffix(end) for end in (".ctex", ".scn", ".res")) if p in changed]
        if made:
            assert len(made) == 1, note
            text, n = re.subn(r'(?m)^dest_md5="[0-9a-f]+"$', f'dest_md5="{hashlib.md5(made[0].read_bytes()).hexdigest()}"', note.read_text()); assert n == 1, note
            note.write_text(text)
    for kind, (n, a, b) in sorted(total.items()): print(f"{kind:14}{n:5} {a:12,} -> {b:12,}")
    assert total[".ctex(圧縮)"][0] >= 20, "圧縮する絵が少なすぎる"


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("fonts", "assets"): sys.exit(__doc__)
    {"fonts": fonts, "assets": assets}[sys.argv[1]](Path(sys.argv[2]).resolve())
