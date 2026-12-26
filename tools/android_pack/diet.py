#!/usr/bin/env python3
"""Android更新パックのファイルを、中身を変えずに小さくする。使い方は README_ja.md。
  diet.py shrink 元のフォルダー 出力先   小さくなったファイルだけを、同じ並びで書き出す
  diet.py restore ファイル 出力先        縮めたGLBを、元のGLBへ戻す
  diet.py report パック.pck              種類ごとの大きさと、まだ縮められる量を出す
要: pip install zstandard pillow pyoxipng"""
import io, re, struct, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import zstandard
MAGIC = b"SGZ1"
squeeze = lambda b: zstandard.ZstdCompressor(level=22).compress(b)
expand = lambda b, n: zstandard.ZstdDecompressor().decompress(b, max_output_size=n)

def restore(b):
    if b[:4] != MAGIC: return b
    out = expand(b[8:], struct.unpack_from("<I", b, 4)[0]); assert out[:4] == b"glTF"; return out

def glb(b):
    if b[:4] != b"glTF": return b
    c = MAGIC+struct.pack("<I", len(b))+squeeze(b); assert restore(c) == b; return c

def resource_bytes(b):
    """Godotの圧縮リソース(RSCC)の、圧縮前の中身。"""
    mode, block, total = struct.unpack_from("<3I", b, 4); assert mode == 2, "ZSTD以外"
    sizes = struct.unpack_from(f"<{total//block+1}I", b, 16); at = 16+4*len(sizes); out = []
    for i, size in enumerate(sizes):
        want = block if i < len(sizes)-1 else total % block
        if want: out.append(expand(b[at:at+size], want))
        at += size
    out = b"".join(out); assert len(out) == total and b[at:] == b"RSCC"; return out

def resource(b):
    """4KBずつ別々に圧縮されているのを、1つにまとめて圧縮し直す。読み込み側はそのままでよい。"""
    if b[:4] != b"RSCC": return b
    raw = resource_bytes(b); body = squeeze(raw)
    c = b"RSCC"+struct.pack("<4I", 2, len(raw)+1, len(raw), len(body))+body+b"RSCC"; assert resource_bytes(c) == raw; return c

def webp(b):
    from PIL import Image
    a = Image.open(io.BytesIO(b)); a.load(); f = io.BytesIO(); a.save(f, "WEBP", lossless=True, quality=100, method=6, exact=True)
    c = Image.open(io.BytesIO(f.getvalue())); c.load(); assert (c.mode, c.size) == (a.mode, a.size) and c.tobytes() == a.tobytes()
    return f.getvalue()

def texture(b):
    """取り込み済みの画像(無劣化WebP)を、同じ画素のまま詰め直す。ほかの形式は触らない。"""
    if b[:4] != b"GST2" or struct.unpack_from("<I", b, 36)[0] != 2: return b
    at = 52; out = [b[:52]]
    while at < len(b):
        size = struct.unpack_from("<I", b, at)[0]; d = b[at+4:at+4+size]; at += 4+size
        if d[:4] != b"RIFF" or d[12:16] != b"VP8L": return b
        d = min((d, webp(d)), key=len); out.append(struct.pack("<I", len(d))+d)
    return b"".join(out)

def png(b):
    import oxipng
    from PIL import Image
    if b[:8] != b"\x89PNG\r\n\x1a\n": return b
    c = oxipng.optimize_from_memory(b, level=5, bit_depth_reduction=False, color_type_reduction=False, palette_reduction=False, grayscale_reduction=False, strip=oxipng.StripChunks.none())
    x, y = Image.open(io.BytesIO(b)), Image.open(io.BytesIO(c)); assert (x.mode, x.size) == (y.mode, y.size) and x.tobytes() == y.tobytes(); return c

def reads_packed(path):
    """縮めたGLBを読めるのは、同じフォルダーのスクリプトが boss_motion/glb_file.gd を使う時だけ。"""
    return any("glb_file.gd" in g.read_text(encoding="utf-8") for g in path.parent.glob("*.gd"))

def small(path):
    b = path.read_bytes(); end = path.suffix
    if end == ".glb": return glb(b) if reads_packed(path) else b
    if end in (".scn", ".res"): return resource(b)
    if end == ".ctex": return texture(b)
    if end == ".png": return png(b)
    return b

def one(job):
    src, dst = job; b = src.read_bytes(); c = small(src)
    if len(c) < len(b): dst.parent.mkdir(parents=True, exist_ok=True); dst.write_bytes(c)
    return src.suffix, len(b), min(len(b), len(c)), len(c) < len(b)

def shrink(src, dst):
    src, dst = Path(src), Path(dst); jobs = sorted((p for p in src.rglob("*") if p.is_file()), key=lambda p: -p.stat().st_size); total = {}
    with ProcessPoolExecutor() as pool:
        for end, a, b, less in pool.map(one, [(p, dst/p.relative_to(src)) for p in jobs]):
            t = total.setdefault(end, [0, 0, 0, 0]); t[0] += 1; t[1] += less; t[2] += a; t[3] += b
    for end, t in sorted(total.items(), key=lambda x: x[1][3]-x[1][2]): print(f"{end or '-':14}{t[1]:4}/{t[0]:4} {t[2]:12,} -> {t[3]:12,}")
    print("合計", f"{sum(t[2] for t in total.values()):,} -> {sum(t[3] for t in total.values()):,}")

def entries(b):
    base, d = struct.unpack_from("<QQ", b, 24); n = struct.unpack_from("<I", b, d)[0]; d += 4
    for _ in range(n):
        k = struct.unpack_from("<I", b, d)[0]; name = b[d+4:d+4+k].split(b"\0")[0].decode(); d += 4+k; at, size = struct.unpack_from("<QQ", b, d); d += 36
        yield name, b[base+at:base+at+size]

def report(pack):
    kinds = {}; raw = []; loose = []
    for name, b in entries(Path(pack).read_bytes()):
        k = kinds.setdefault(name.rsplit(".", 1)[-1], [0, 0]); k[0] += 1; k[1] += len(b)
        if b[:4] == b"glTF" and re.match(r"[^/]+_gate/", name): raw.append((len(b), name))
        if b[:4] == b"RSCC" and struct.unpack_from("<I", b, 8)[0] == 4096: loose.append((len(b), name))
    for end, (n, size) in sorted(kinds.items(), key=lambda x: -x[1][1]): print(f"{end:14}{n:5} {size:12,}")
    size = Path(pack).stat().st_size; print("合計", f"{size:,}", "GitHubの1ファイルの上限まで", f"{104857600-size:,}")
    print("縮めていないボスのGLB", len(raw), f"{sum(x[0] for x in raw):,}", [x[1] for x in raw][:20]); print("詰め直していないscn・res", len(loose), f"{sum(x[0] for x in loose):,}")

if __name__ == "__main__":
    act = sys.argv[1:]
    if len(act) == 3 and act[0] == "shrink": shrink(*act[1:])
    elif len(act) == 3 and act[0] == "restore": Path(act[2]).write_bytes(restore(Path(act[1]).read_bytes()))
    elif len(act) == 2 and act[0] == "report": report(act[1])
    else: sys.exit(__doc__)
