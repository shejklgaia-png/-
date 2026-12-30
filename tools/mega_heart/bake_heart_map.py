#!/usr/bin/env python3
"""核のひびの地図(mega/heart_map.bin = PNG)と、かけらの種(heartstone.gd の SEEDS)を作る。
座標は「最初に斬られた所」を +Z、上を +Y とした向き。八面体展開なので、絵の真ん中が斬られた所。
 R: 大きなひびまでの距離(0〜0.25m)  G: そこへひびが届く進み具合(0〜1)  B: 細いひびまでの距離(0〜0.10m)  A: 細いひびが届く進み具合
使い方: python3 bake_heart_map.py 出力先.bin [確認の絵.png]"""
import sys, numpy as np
from PIL import Image
N = 512; R = 1.55; rng = np.random.default_rng(12)
def pol(th, ph): th = np.radians(th); return np.array([np.sin(th) * np.cos(ph), np.sin(th) * np.sin(ph), np.cos(th)])
# ---- 種。斬られた所ほど細かく、裏ほど大きい。同じ輪の隣どうしの境目は放射、輪と輪の境目は同心のひびになる
RINGS = [(9, 5, .96, .1), (36, 11, .90, .26), (84, 12, .80, .15), (128, 7, .74, .10), (163, 3, .72, .03)]      # 角度、数、深さ、角度のばらつき。前の方は、斬られた所から伸びる細長いかけらにする
S = []; ring = []; phase = 0.3
for k, (th, n, r, dev) in enumerate(RINGS):
    for i in range(n):
        S.append(pol(th * (1 + dev * ((-1) ** i * .7 + rng.uniform(-.4, .4))), phase + 2 * np.pi * (i + rng.uniform(-.27, .27)) / n) * r * R * rng.uniform(.95, 1.03)); ring.append(k)
    phase += np.pi / n * rng.uniform(.55, 1.0)
NS = len(S)
for th, ph, r in [(20, .4, .60), (24, 2.6, .58), (30, 4.6, .56)]: S.append(pol(th, ph) * r * R); ring.append(9)
S = np.array(S); ring = np.array(ring)
# ---- 絵の1点ごとの向き
y, x = np.mgrid[0:N, 0:N]; u = (x + .5) / N * 2 - 1; v = (y + .5) / N * 2 - 1; z = 1 - abs(u) - abs(v); fx = np.where(z < 0, (1 - abs(v)) * np.where(u >= 0, 1, -1), u); fy = np.where(z < 0, (1 - abs(u)) * np.where(v >= 0, 1, -1), v)
D = np.stack([fx, fy, z], -1); D /= np.linalg.norm(D, axis=-1, keepdims=True); P = D * R; TH = np.degrees(np.arccos(np.clip(D[..., 2], -1, 1)))
# ---- 割れ目は平らな面ではなく、うねって角が立つ。heartstone.gd の warp() と同じ式(片方だけ替えない)
def tri(x): return np.abs((x - np.floor(x)) - .5) * 4 - 1
def warp(q):
    x, y, z = q[..., 0], q[..., 1], q[..., 2]
    return np.stack([.034 * tri(.93 * y + .31 * z + .05) + .015 * tri(2.31 * z - 1.10 * y + .4), .034 * tri(.87 * z + .35 * x + .30) + .015 * tri(2.13 * x - 1.27 * z + .7), .034 * tri(1.01 * x + .27 * y + .65) + .015 * tri(2.47 * y - .93 * x + .2)], -1)
RAD = .992 / np.sqrt((D[..., 0] / 1.5) ** 2 + (D[..., 1] / 1.72) ** 2 + (D[..., 2] / 1.5) ** 2)      # 結晶の表面までの距離
P0 = D * RAD[..., None]; Wq = warp(P0); Wq = Wq - D * (Wq * D).sum(-1, keepdims=True); W2 = warp(P0 - Wq); W2 = W2 - D * (W2 * D).sum(-1, keepdims=True); P = P0 - W2      # 曲がる前の場所へ戻してから、どのかけらかを決める
def far(th): return 0.010 + 0.0050 * th * (1 + 0.0012 * th)      # 放射のひびが、角度 th へ届く進み具合: 45度=.25 90度=.51 150度=.90
d2 = ((P[..., None, :] - S) ** 2).sum(-1); o = np.argsort(d2, -1); i1 = o[..., 0]; s1 = S[i1]; best = np.full((N, N), 9.0); arr = np.ones((N, N))
rate = rng.uniform(.88, 1.22, (len(S), len(S))); rate = (rate + rate.T) / 2; late = rng.uniform(.06, .16, (len(S), len(S))); late = (late + late.T) / 2; back = rng.random((len(S), len(S)))
for k in range(1, 6):
    j = o[..., k]; e = S[j] - s1; l = np.linalg.norm(e, axis=-1); d = ((.5 * (s1 + S[j]) - P) * e).sum(-1) / l
    # 面に沿った距離へ直す(境目の面が斜めに出る所で、太く見えないように)
    en = e / l[..., None]; d = d / np.sqrt(np.clip(1 - ((en * D).sum(-1)) ** 2, .15, 1))
    lo, hi = np.minimum(i1, j), np.maximum(i1, j); radial = ring[i1] == ring[j]
    ph = np.arctan2(D[..., 1], D[..., 0]); side = np.where(back[lo, hi] > .5, 1, -1) * np.sin(ph * 5 + back[lo, hi] * 6)
    a = np.where(radial, far(TH) * rate[lo, hi], far(TH) * 1.05 + late[lo, hi] + .05 * side)
    m = d < best; best = np.where(m, d, best); arr = np.where(m, a, arr)
# ひびは必ず、斬られた所からつながって伸びる。ひびの上だけを通る道のりで、届く順番を決める(同心のひびは遅い)
import heapq
from scipy.spatial import cKDTree
on = np.argwhere(best < .010); Q = P0[on[:, 0], on[:, 1]]; slow = np.where(arr[on[:, 0], on[:, 1]] > far(TH[on[:, 0], on[:, 1]]) * 1.05 + .055, 2.6, 1.0) * rng.uniform(.8, 1.25, (len(S),))[i1[on[:, 0], on[:, 1]]]
near = cKDTree(Q).query_ball_point(Q, .030); D0 = np.full(len(Q), np.inf); h = []
for i in np.argsort(-Q[:, 2])[:6]: D0[i] = 0; heapq.heappush(h, (0., i))
while h:
    c, i = heapq.heappop(h)
    if c > D0[i]: continue
    for j in near[i]:
        e = c + np.linalg.norm(Q[i] - Q[j]) * (slow[i] + slow[j]) / 2
        if e < D0[j]: D0[j] = e; heapq.heappush(h, (e, j))
print("LOST", int(np.isinf(D0).sum()), len(Q), "max", D0[np.isfinite(D0)].max()); D0[np.isinf(D0)] = 99.
arr = far(np.degrees(D0[cKDTree(Q).query(P0.reshape(-1, 3))[1]].reshape(N, N) / R) * .74)
arr = np.clip(arr, .004, .93)
# ---- 細いひび: 斬られた所の砕けた星と、大きなひびから斜めに枝分かれする筋
seg = []
def walk(p, t, step, n, a, da, turn, depth=0):
    for i in range(n):
        t = t + np.cross(p, t) * rng.normal(0, turn); t -= p * (t @ p); t /= np.linalg.norm(t); q = p + t * step / R; q /= np.linalg.norm(q); seg.append((p, q, a, a + da)); p = q; a += da
        if depth < 1 and rng.random() < .16: walk(p, t + np.cross(p, t) * rng.choice([-1, 1]) * rng.uniform(.5, .9), step * .8, max(2, int((n - i) * .5)), a + .02, da * 1.3, turn, depth + 1)
for i in range(15): ph = 2 * np.pi * (i + rng.uniform(-.3, .3)) / 15; walk(pol(1.2, ph), pol(90, ph), .055, int(rng.integers(4, 11)), .005, .011, .16)
flat = np.argwhere((best < .008) & (TH > 8) & (TH < 165)); rng.shuffle(flat); used = []
for yy, xx in flat:
    p = D[yy, xx]
    if any(p @ q > np.cos(.20 / R) for q in used): continue
    used.append(p); g = S[i1[yy, xx]] / np.linalg.norm(S[i1[yy, xx]]) - p; g -= p * (g @ p); g /= np.linalg.norm(g) + 1e-9; w = p * p[2] - np.array([0, 0, 1.]); w -= p * (w @ p); w /= np.linalg.norm(w) + 1e-9      # g=かけらの内側 w=斬られた所から離れる向き
    walk(p, g * rng.uniform(.5, .9) + w * rng.uniform(.4, 1.0), .05, int(rng.integers(4, 11)), arr[yy, xx] + rng.uniform(.05, .16), .012, .17)
hd = np.full((N, N), 9.0); ha = np.ones((N, N))
for p, q, a, b in seg:
    m = D @ ((p + q) / np.linalg.norm(p + q)) > np.cos(.16 / R); X = D[m] * R; A = p * R; B = q * R; t = np.clip(((X - A) @ (B - A)) / ((B - A) @ (B - A)), 0, 1); d = np.linalg.norm(X - A - t[:, None] * (B - A), axis=-1); w = d < hd[m]; h = hd[m]; h[w] = d[w]; hd[m] = h; h = ha[m]; h[w] = (a + (b - a) * t)[w]; ha[m] = h
# ---- 大きなかけらの中に、あとから走る細かい網目。斬られた所と大きなひびのそばほど細かく、辺の一部だけが割れる
kt = cKDTree(Q); C2 = []; g2 = np.random.default_rng(77)
for q in g2.normal(size=(9000, 3)):
    q = q / np.linalg.norm(q); p = q / np.sqrt((q[0] / 1.5) ** 2 + (q[1] / 1.72) ** 2 + (q[2] / 1.5) ** 2) * .992; th = np.degrees(np.arccos(q[2])); gap = .085 + .0011 * th + .55 * min(.3, kt.query(p)[0])
    if not C2 or min(np.linalg.norm(np.array(C2) - p, axis=1)) > gap: C2.append(p)
C2 = np.array(C2); K2 = 5; dd, ii = cKDTree(C2).query((P0 - .45 * warp(P0 * 2.3 + 1.7)).reshape(-1, 3), k=K2); dd = dd.reshape(N, N, K2); ii = ii.reshape(N, N, K2); on2 = g2.random((len(C2), len(C2))); on2 = np.maximum(on2, on2.T); la2 = g2.uniform(.10, .42, (len(C2), len(C2))); la2 = (la2 + la2.T) / 2
for k in range(1, K2):
    l = np.linalg.norm(C2[ii[..., k]] - C2[ii[..., 0]], axis=-1) + 1e-9; d = (dd[..., k] ** 2 - dd[..., 0] ** 2) / (2 * l); i, j = ii[..., 0], ii[..., k]; use = on2[i, j] > .52; a = arr + la2[i, j]; m = use & (d < hd); hd = np.where(m, d, hd); ha = np.where(m, a, ha)
print('NET', len(C2))
im = np.stack([best / .25, arr, hd / .10, np.clip(ha, 0, 1)], -1); Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(sys.argv[1], format="PNG", optimize=True)
np.savez_compressed('/tmp/heart_fields.npz', D=D, P0=P0, best=best, arr=arr, hd=hd, ha=ha, i1=i1, RAD=RAD, TH=TH)
print("SEEDS", NS, len(S), ",".join("%.3f" % q for q in S.ravel())); print("RING", ring.tolist())
if len(sys.argv) > 2:
    rows = []
    for c in (.06, .25, .5, .75, 1.0):
        w = .020 * np.clip((c - arr) / .3, 0, 1) ** .6; w2 = .007 * np.clip((c - ha) / .15, 0, 1); im = np.full((N, N), 60.); im[(best < w) & (c > arr)] = 255; im[(hd < w2) & (c > ha)] = 200; rows.append(im)
    Image.fromarray(np.hstack(rows).astype(np.uint8)).save(sys.argv[2])
