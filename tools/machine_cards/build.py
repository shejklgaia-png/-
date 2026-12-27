#!/usr/bin/env python3
"""shoot.gd が撮った絵から、機体カード・全身の絵・部位の地図を作る。使い方は README_ja.md。

python3 build.py 撮った絵のフォルダ リポジトリ
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

MARK = {"head": "h", "torso": "t", "arms": "a", "legs": "l", "booster": "b"}
CELL = 20  # 部位の地図の1マス
CARD = (340, 482)  # 機体カード（頭から腿まで）
CARD_AREA = (0, 75, 600, 925)  # shoot.gd の CARD


def read(path):
    return np.asarray(Image.open(path).convert("RGB")).astype(float) / 255


def cut_out(dark, light):
    """黒と白の背景の差から、透け具合を求める。"""
    drop = (light[1, 1] - dark[1, 1]).mean()
    alpha = np.clip(1 - (light - dark).mean(axis=2) / drop, 0, 1)
    alpha[alpha < 0.02] = 0
    color = np.where(alpha[..., None] > 0, dark / np.maximum(alpha, 0.02)[..., None], 0)
    return np.dstack([np.clip(color, 0, 1), alpha])


def picture(shots, name):
    rgba = cut_out(read(shots / f"{name}_dark.png"), read(shots / f"{name}_light.png"))
    return Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA")


def part_map(dark, alpha, alone):
    """部位だけの絵と同じ色の画素を数え、マスごとに一番多い部位を書く。"""
    slots = list(alone)
    off = np.stack([np.where(alone[s].max(axis=2) > 0.01, np.abs(alone[s] - dark).sum(axis=2), 9) for s in slots])
    best = off.argmin(axis=0)
    best[(off.min(axis=0) > 0.15) | (alpha < 0.5)] = -1
    rows = []
    for y in range(0, dark.shape[0], CELL):
        row = ""
        for x in range(0, dark.shape[1], CELL):
            cell = best[y:y + CELL, x:x + CELL]
            votes = [(cell == i).sum() for i in range(len(slots))]
            row += MARK[slots[int(np.argmax(votes))]] if max(votes) > 40 else "."
        rows.append(row)
    return rows


def make(job):
    """1機分の絵を書き、部位の地図を返す。"""
    shots, out, machine = job
    image = picture(shots, machine)
    dark = read(shots / f"{machine}_dark.png")
    alone = {s: read(shots / f"{machine}_{s}.png") for s in MARK if (shots / f"{machine}_{s}.png").exists()}
    image.save(out / "full" / f"{machine}.webp", quality=92, method=6)
    picture(shots, f"{machine}_card").crop(CARD_AREA).resize(CARD, Image.LANCZOS).save(
        out / "card" / f"{machine}.webp", quality=92, method=6)
    return part_map(dark, np.asarray(image)[..., 3] / 255, alone)


def main():
    shots, repo = Path(sys.argv[1]), Path(sys.argv[2])
    out = repo / "assets/machines"
    (out / "card").mkdir(parents=True, exist_ok=True)
    (out / "full").mkdir(exist_ok=True)
    maps = {}
    old = out / "parts.gd"
    if old.exists():  # 一部の機体だけを撮り直した時は、ほかの機体の地図を残す
        for line in old.read_text(encoding="utf-8").splitlines():
            if line.startswith("    \""):
                key, value = line.strip().rstrip(",").split(": ")
                maps[key.strip('"')] = value.strip('"').split("/")
    machines = sorted(p.name[:-len("_card_dark.png")] for p in shots.glob("*_card_dark.png"))
    with ProcessPoolExecutor() as pool:
        maps.update(zip(machines, pool.map(make, [(shots, out, m) for m in machines])))
    lines = ["extends RefCounted", "## 自動で作ったもの（tools/machine_cards）。手で直さない。",
             "## 全身の絵（full）の、どこを押すとどの部位か。/ で行を分け、h=頭部 t=胴部 a=腕部 l=脚部 b=ブースター。",
             f"const CELL := {CELL}", "const MAPS := {"]
    lines += [f'    "{m}": "{"/".join(maps[m])}",' for m in sorted(maps)]
    old.write_text("\n".join(lines + ["}"]) + "\n", encoding="utf-8")
    print(len(maps), "machines")


if __name__ == "__main__":
    main()
