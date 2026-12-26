#!/usr/bin/env python3
"""更新パックに残っている、本編からはもう無くなったファイルを探す。
  leftovers.py sera-番号.pck
出てきた物は候補。スマホ版だけにある物(クアッドなど)も出るので、読むコードが無いことを確かめてから外す(README_ja.md)。"""
import re, struct, subprocess, sys
from collections import Counter
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]


def read(data):
    """パックの中の {パス: 中身}。"""
    base, at = struct.unpack_from("<QQ", data, 24)
    n, at, out = struct.unpack_from("<I", data, at)[0], at + 4, {}
    for _ in range(n):
        k = struct.unpack_from("<I", data, at)[0]; path = data[at+4:at+4+k].rstrip(b"\0").decode(); at += 4 + k
        start, size = struct.unpack_from("<QQ", data, at); at += 36
        out[path] = data[base+start:base+start+size]
    return out


pack = read(Path(sys.argv[1]).read_bytes())
main = set(subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, stdin=subprocess.DEVNULL, capture_output=True, check=True).stdout.decode().split("\0"))
owner = {}   # 取り込み済みのファイル → 元のファイル
for path, body in pack.items():
    if path.endswith((".import", ".remap")):
        source = path.rsplit(".", 1)[0]; owner[path] = source
        for made in re.findall(r'(?m)^path(?:\.\w+)?="res://([^"]+)"', body.decode()): owner[made] = source
size = Counter()
for path, body in pack.items():
    source = owner.get(path, path)
    # GLBから取り出された絵は本編に置かれないので、元のGLBがあれば残り物ではない
    parts = source.rsplit(".", 1)[0].split("_")
    if source in main or source.endswith((".png", ".jpg")) and any("_".join(parts[:i]) + ".glb" in main for i in range(1, len(parts))): continue
    if source.endswith(".gdc") and source[:-1] in main: continue
    size[source] += len(body)
for path, n in size.most_common(): print(f"{n:>10,} {path}")
print(f"{sum(size.values()):>10,} 合計（パック全体 {sum(map(len, pack.values())):,}）")
