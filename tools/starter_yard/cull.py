"""Step 2 of the starter-yard bake: which triangles can ever be seen.

The yard camera is orthographic at a fixed 26.86 degrees and the buildings
turn about the vertical only, so a full ring of views covers every placement.
A second ring at the sun's 55 degrees keeps whatever throws a shadow.
The wreck field never turns: "FIELD" names need the overview direction and
the sun only. A sample or two of a sliver is not worth its triangle.
Usage: cull.py <folder> <building>...
"""
import sys
import numpy as np
from numba import njit

VIEWS = [(26.86, k * 7.5) for k in range(48)] + [(55.0, k * 15.0) for k in range(24)]
FIXED = [(26.86, -37.67), (55.0, -33.0)]
STEP = 0.0045  # metres per sample


@njit(cache=False)
def scan(p, w, h, depth, owner):
    for t in range(p.shape[0]):
        ax, ay, az = p[t, 0]; bx, by, bz = p[t, 1]; cx, cy, cz = p[t, 2]
        area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
        if abs(area) < 1e-9:
            continue
        x0 = max(0, int(np.ceil(min(ax, bx, cx)))); x1 = min(w - 1, int(np.floor(max(ax, bx, cx))))
        y0 = max(0, int(np.ceil(min(ay, by, cy)))); y1 = min(h - 1, int(np.floor(max(ay, by, cy))))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                u = ((bx - x) * (cy - y) - (by - y) * (cx - x)) / area
                v = ((cx - x) * (ay - y) - (cy - y) * (ax - x)) / area
                q = 1.0 - u - v
                if u < 0 or v < 0 or q < 0:
                    continue
                z = u * az + v * bz + q * cz
                if z > depth[y, x]:
                    depth[y, x] = z
                    owner[y, x] = t


folder = sys.argv[1]
for name in sys.argv[2:]:
    tri = np.fromfile(f"{folder}/{name}.tri", dtype=np.float32).reshape(-1, 3, 3).astype(np.float64)
    keep = np.zeros(len(tri), dtype=bool)
    mid = (tri.reshape(-1, 3).min(0) + tri.reshape(-1, 3).max(0)) * 0.5
    step = 0.012 if name.startswith("FIELD") else STEP
    size = int(np.linalg.norm(tri.reshape(-1, 3) - mid, axis=1).max() * 2.0 / step) + 4
    for el, az in (FIXED if name.startswith("FIELD") else VIEWS):
        e, a = np.radians(el), np.radians(az)
        d = np.array([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)])
        r = np.array([np.cos(a), 0.0, -np.sin(a)])
        up = np.cross(d, r)
        q = tri - mid
        p = np.stack([q @ r / step + size / 2, q @ up / step + size / 2, q @ d], axis=-1)
        depth = np.full((size, size), -1e9)
        owner = np.full((size, size), -1, dtype=np.int64)
        scan(p, size, size, depth, owner)
        seen = np.bincount(owner[owner >= 0], minlength=len(tri))
        keep |= seen > 2
    keep.astype(np.uint8).tofile(f"{folder}/{name}.keep")
    print("CULL", name, len(tri), "->", int(keep.sum()), flush=True)
