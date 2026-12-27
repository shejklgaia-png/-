#!/usr/bin/env python3
"""装備アイコンの原本（512px）から、カスタマイズ画面のカードに合う192pxの絵を作る。
  python3 icons.py リポジトリ
毎回すべて作り直す（数秒）。原本が同じなら同じ絵になる。無い装備は、ゲームが原本をそのまま使う。"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from PIL import Image

SIDE = 192


def make(job):
    source, target = job
    image = Image.open(source).convert("RGBA")
    # 透明な所の色が縁ににじまないよう、透明度を掛けてから縮める
    image = image.convert("RGBa").resize((SIDE, SIDE), Image.LANCZOS).convert("RGBA")
    image.save(target, quality=92, method=6)


if __name__ == "__main__":
    home = Path(sys.argv[1]) / "assets/ui/sera_equipment_icons"
    out = home / "customize"
    out.mkdir(exist_ok=True)
    jobs = [(p, out / (p.stem + ".webp")) for p in sorted(home.glob("*.png"))]
    with ProcessPoolExecutor() as pool:
        list(pool.map(make, jobs))
    print(len(jobs), "icons")
