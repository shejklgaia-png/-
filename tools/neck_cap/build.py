#!/usr/bin/env python3
"""頭と胴の全部の組で「あごから襟までに見える首の長さ」を測り、scripts/sera_neck_cap.gd を書く。
使い方: build.py measure.gdの出力フォルダー [--check]   (--check は書かずに、今の表と同じかだけを見る)"""
import glob, json, struct, sys
from pathlib import Path
import numpy as np

LIMIT = 60          # 見える首の上限 mm
PX, HALF, LOW, HIGH = .002, .03, .9, 2.7   # 正面から見た中央6cmの幅で測る
# 目で見て決めた、下げてよい上限 mm。ボイラーは首の代わりに太い筒が付いていて、下げすぎると筒が胸の表面を割る
MOST = {"RIN": {"RBD": 0, "RBC": 40, "MNO": 52, "IVR": 62, "NEON": 62, "LNX": 62, "AST": 62, "FLR": 52, "SWF": 34}, "SND": {"RBC": 36, "MNO": 52, "IVR": 54, "NEON": 54}, "SWF": {"MNO": 36}, "KAM": {"AST": 30, "SPK": 30, "RBC": 60, "NEON": 50, "IVR": 40, "KRG": 40, "SWF": 15, "WHL": 20, "RBH": 10, "RAI": 0, "RNG": 0, "FLR": 34}}
# 首の付け根が胴から浮く組だけ、短くても下げる量 mm。サクラバニーの頭とベテランの胴は、下げないと5.5mm離れる
LEAST = {"RAI": {"GRN": 8}}
OUT = Path(__file__).resolve().parents[2]/"scripts/sera_neck_cap.gd"

def load(path):
    raw = Path(path).read_bytes(); n = struct.unpack("<I", raw[:4])[0]; rows = json.loads(raw[4:4+n])
    tris = np.frombuffer(raw[4+n:], "<f4").reshape(-1, 3, 3).astype(float); at = 0; out = []
    for joint, count in rows: out.append((joint, tris[at:at+count//3])); at += count//3
    return out

def front(tris):
    """正面(-z側)から見た、画素ごとの一番手前の奥行き"""
    nx, ny = round(2*HALF/PX), round((HIGH-LOW)/PX); depth = np.full((ny, nx), 1e9)
    for t in tris[(tris[..., 0].max(1) > -HALF) & (tris[..., 0].min(1) < HALF)]:
        a, b, c = t; x0, x1 = max(0, int((t[:, 0].min()+HALF)/PX)), min(nx-1, int((t[:, 0].max()+HALF)/PX)+1); y0, y1 = max(0, int((t[:, 1].min()-LOW)/PX)), min(ny-1, int((t[:, 1].max()-LOW)/PX)+1)
        area = (b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if x1 < x0 or y1 < y0 or abs(area) < 1e-12: continue
        gx, gy = np.meshgrid((np.arange(x0, x1+1)+.5)*PX-HALF, (np.arange(y0, y1+1)+.5)*PX+LOW)
        u = ((gx-a[0])*(c[1]-a[1])-(c[0]-a[0])*(gy-a[1]))/area; v = ((b[0]-a[0])*(gy-a[1])-(gx-a[0])*(b[1]-a[1]))/area
        z = a[2]+u*(b[2]-a[2])+v*(c[2]-a[2]); part = depth[y0:y1+1, x0:x1+1]; hit = (u >= -1e-6) & (v >= -1e-6) & (u+v <= 1+1e-6) & (z < part); part[hit] = z[hit]
    return depth

def moved(depth, up, back):
    out = np.full_like(depth, 1e9); n = len(depth)
    if up >= 0: out[up:] = depth[:n-up]
    else: out[:up] = depth[-up:]
    return np.where(out < 1e8, out+back, 1e9)

def visible_neck(head, neck, torso):
    """縦の列ごとに、頭の一番下から、その下に最初に見える胴までの長さ。まん中の値を返す(mm)"""
    seen = np.argmin(np.stack([np.full_like(torso, 1e8), head, neck, torso]), 0); gaps = []
    for col in seen.T:
        chin = np.nonzero(col == 1)[0]
        if len(chin): below = np.nonzero(col[:chin[0]] == 3)[0]; gaps.append(chin[0]-(below[-1] if len(below) else 0)-1)
    return round(float(np.median(gaps))*PX*1000) if gaps else 0

def main():
    folder = Path(sys.argv[1]); pairs = {}
    for f in folder.glob("pairs_*.json"): pairs.update(json.loads(f.read_text()))
    shapes = {Path(f).stem: load(f) for f in glob.glob(str(folder/"*.bin"))}; none = np.zeros((0, 3, 3))
    pick = lambda rows, keep: front(np.concatenate([t for j, t in rows if keep(j)] or [none]))
    torso = {k[6:]: pick(v, lambda j: True) for k, v in shapes.items() if k.startswith("torso_")}
    head = {k[5:]: (pick(v, lambda j: j not in ("Neck", "Chest") and "Hair" not in j), pick(v, lambda j: j in ("Neck", "Chest"))) for k, v in shapes.items() if k.startswith("head_")}
    # ネオンの垂れた髪は、あごではないので数えない
    table, before, after = {}, [], []
    for key, at in pairs.items():
        h, t = key.split("/"); base = pairs[h+"/WHT"]; up, back = round((at[1]-base[1])/PX), at[2]-base[2]
        gap = visible_neck(*(moved(d, up, back) for d in head[h]), torso[t])
        if h == t: continue     # 元の機体の姿は変えない
        drop = min(max(0, gap-LIMIT), MOST.get(h, {}).get(t, 999))
        drop = max(drop, LEAST.get(h, {}).get(t, 0))
        if drop: table.setdefault(t, {})[h] = drop
        before.append(gap); after.append(gap-drop)
    count = sum(map(len, table.values())); lines = ["    \"%s\": {%s}," % (t, ", ".join(f'"{h}": {mm}' for h, mm in sorted(table[t].items()))) for t in sorted(table)]
    text = f'''extends RefCounted
## 組み替えた時に首が長く見えすぎないよう、頭と首をまとめて下げる量(mm)。{{胴: {{頭: 量}}}}
## 見える首(正面から見た、あごから襟まで)は {LIMIT//10}cm まで。元の機体の組み合わせは変えない。
## 手で書かず、tools/neck_cap で作り直す。機体を足した時と、頭や胴の形・首の高さを変えた時に行う。
const DROP := {{
{chr(10).join(lines)}
}}

static func drop(head: String, torso: String) -> float:
    return DROP.get(torso, {{}}).get(head, 0) * 0.001
'''
    print(f"{len(before)}組、{LIMIT}mm超 {sum(g > LIMIT for g in before)}組(最長 {max(before)}mm) → 下げる {count}組、残る {LIMIT}mm超 {sum(g > LIMIT for g in after)}組(最長 {max(after)}mm)")
    if "--check" in sys.argv:
        same = OUT.read_text(encoding="utf-8") == text; print("今の表と同じ" if same else "今の表と違う。作り直しが要る"); sys.exit(not same)
    OUT.write_text(text, encoding="utf-8"); print("書いた", OUT)

if __name__ == "__main__": main()
