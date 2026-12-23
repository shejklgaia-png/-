"""待機『斜に構える』: idle_pose.json を起点にした10秒ループ。角度は骨の生の値(右側も反転しない)。"""
import json, math, os
import numpy as np
from mathutils import Euler, Matrix
from scipy.optimize import least_squares
BASE = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'idle_pose.json')))['joints']
DUR, STEP = 300, 3                                         # フレーム(30fps), サンプル間隔
FN = ('index', 'middle', 'ring', 'pinky')

def cyc(t, n, lag=0.):  return math.sin(2 * math.pi * n * (t / DUR - lag)) - math.sin(-2 * math.pi * n * lag)   # 0フレームで必ず0
def breath(t):          return (1 - math.cos(2 * math.pi * 3 * t / DUR)) / 2                                     # 3呼吸/ループ 0..1
def tr(t, keys, delay=0.):
    """(秒,値) を滑らかにつなぐ。delayで先端ほど遅らせる"""
    s = t / 30 - delay
    if s <= keys[0][0]: return keys[0][1]
    for (a, va), (b, vb) in zip(keys, keys[1:]):
        if s <= b: u = (s - a) / (b - a); return va + (vb - va) * u ** 3 * (u * (6 * u - 15) + 10)
    return keys[-1][1]
def bump(t, c, w):      u = (t / 30 - c) / w; return math.cos(u * math.pi / 2) ** 2 if abs(u) < 1 else 0.

def offsets(t):
    b = breath(t); o = {}
    # そっぽ(3.3-5.3秒) -> 流し目で見下ろす(5.6-7.6秒) -> 鼻で笑う/やれやれ(7.5-8.9秒) -> 沈み込む
    away  = lambda d=0.: tr(t, [(3.2, 0), (4.1, 1), (5.3, 1), (6.1, 0)], d)
    sneer = lambda d=0.: tr(t, [(5.4, 0), (6.4, 1), (8.3, .92), (9.6, 0)], d)
    shrug = lambda d=0.: tr(t, [(7.2, 0), (7.75, 1), (8.35, .9), (9.3, 0)], d)
    laugh = bump(t, 7.62, .16) + .75 * bump(t, 7.98, .16) + .4 * bump(t, 8.30, .15)
    sink  = tr(t, [(8.6, 0), (9.25, 1), (9.95, 0)])
    o['@body'] = (0.05 * cyc(t, 1), .07 * cyc(t, 2) + .03 * laugh - .05 * sink, 0)
    o['body']   = (.9 * cyc(t, 2, .04) - 3.0 * sneer(), 1.6 * cyc(t, 1, .05) + 2.5 * away(.1), 1.5 * cyc(t, 1) - 1.5 * sneer())
    o['spine1'] = (-.6 * b - 1.0 * laugh + 1.2 * sink, -1.0 * cyc(t, 1, .08) + 1.5 * away(.05), -.9 * cyc(t, 1, .03))
    o['spine2'] = (-1.3 * b - 1.6 * sneer(.05) + .8 * sink, 1.5 * away(.03) - 1.0 * sneer(), -.7 * cyc(t, 1, .05))
    o['chest']  = (-2.8 * b - 3.0 * sneer(.08) - 1.8 * laugh, 2.0 * away() - 2.0 * sneer(.05), -1.5 * sneer(.05))
    o['neck']   = (-1.2 * b - 4.0 * away() - 9.5 * sneer(), 11 * away() - 2.0 * sneer(), -2.0 * sneer(.05) + 1.5 * away())
    o['head']   = (.8 * cyc(t, 3, .1) - 3.0 * away(.06) - 11.0 * sneer(.05) + 2.4 * laugh, 1.2 * cyc(t, 1, .1) + 23 * away(.04) - 7.0 * sneer(.06), -4.5 * sneer(.08) + 3.5 * away(.12) - 1.0 * laugh)
    o['clavicle_L'] = (1.6 * b + 1.6 * laugh + 2.5 * shrug(), 0, 0)
    o['clavicle_R'] = (2.4 * b + 2.2 * laugh + 11 * shrug(), 0, 5.0 * shrug())
    # 右腕: だらりと下げ、笑うときだけ手のひらを返す。clr/out は腰の側端をよけるための逃がし
    clr = tr(t, [(.4, 0), (1.5, 1), (8.9, 1), (9.9, 0)]); out = tr(t, [(6.7, 0), (7.45, 1), (8.75, 1), (9.7, 0)])
    o['upperarm_R'] = (1.6 * cyc(t, 2, .10) + 3 * shrug(.10), 6 * shrug(.10), -1.2 * b - 5.0 * clr - 17 * out)
    o['forearm_R']  = (2.2 * cyc(t, 2, .14) - 3 * clr + 27 * shrug(.16), 80 * shrug(.16), 0)
    o['hand_R']     = (3.5 * cyc(t, 2, .20) + 6 - 6 * math.cos(2 * math.pi * t / DUR) + 2 * shrug(.24), 0, 5 * shrug(.26))
    # 主脚と側脚: 退屈そうに揺らす
    o['leg_main']   = (4.5 * cyc(t, 2, .10) + 3.0 * sneer(.15) - 2.2 * laugh, 0, 0)
    o['leg_side_L'] = (3.0 * cyc(t, 2, .16) + 5 * shrug(.1), 0, 0); o['leg_side_R'] = (3.0 * cyc(t, 2, .20) + 7 * shrug(.06), 0, 0)
    o['wheel_L'] = (0, 180 * t / DUR, 0); o['wheel_R'] = (0, -180 * t / DUR, 0)
    # 左指: 小指から人差し指へ流して2回叩く。そっぽを向いたまま、もう1回
    for i, f in enumerate(reversed(FN)):
        lift = sum(a * bump(t, c + i * .085, .15) for c, a in ((1.35, 1), (1.95, 1), (4.55, .85)))
        o[f + '1_L'] = (-19 * lift, 0, 0); o[f + '2_L'] = (-7 * lift, 0, 0); o[f + '3_L'] = (3 * lift, 0, 0)
    # 右指: 力の抜けた揺れと、手のひらを返すときの開き
    for i, f in enumerate(FN):
        w = 2.5 * cyc(t, 2, .22 + i * .02); op = shrug(.14 + i * .035)
        o[f + '1_R'] = (w - (17 - 5 * i) * op, 0, 0); o[f + '2_R'] = (w + (i * 5 - 8) * op, 0, 0); o[f + '3_R'] = (w * .6 - 6 * op, 0, 0)
    o['thumb1_R'] = (-12 * shrug(.12), 0, 0); o['thumb2_R'] = (-5 * shrug(.14), 0, 0)
    return o

def keys(arm):
    B = arm.data.bones; chain = ['spine1', 'spine2', 'chest', 'clavicle_L', 'upperarm_L', 'forearm_L', 'hand_L']
    loc = {n: (B[n].parent.matrix_local.inverted() @ B[n].matrix_local) for n in chain}
    lim = {p.name: list(p['limit_deg']) for p in arm.pose.bones if 'limit_deg' in p}
    def fk(p):
        M = Matrix.Identity(4)
        for n in chain: M = M @ loc[n] @ Euler([math.radians(a) for a in p[n]], 'XYZ').to_matrix().to_4x4()
        return M
    T = fk(BASE); Rt = np.array(T.to_3x3()); Pt = np.array(T.translation); IK = [('upperarm_L', 0), ('upperarm_L', 1), ('upperarm_L', 2), ('forearm_L', 0), ('forearm_L', 1), ('hand_L', 0), ('hand_L', 2)]
    x0 = np.array([BASE[n][a] for n, a in IK], float); lo = np.array([lim[n][a * 2] - 1e-3 for n, a in IK]); hi = np.array([lim[n][a * 2 + 1] + 1e-3 for n, a in IK])
    x = x0.copy(); out = []; worst = [0, 0]; over = {}
    for t in range(0, DUR + 1, STEP):
        o = offsets(t if t < DUR else 0) if t < DUR else {**offsets(0), 'wheel_L': (0, 180, 0), 'wheel_R': (0, -180, 0)}
        p = {n: [b + d for b, d in zip(v, o.get(n, (0, 0, 0)))] for n, v in BASE.items()}
        for n, v in p.items():                               # 可動域に収める
            if n.startswith('wheel') or n not in lim: continue
            for a in range(3):
                c = min(max(v[a], lim[n][a * 2]), lim[n][a * 2 + 1])
                if n == 'body' : c = v[a]
                if abs(c - v[a]) > .05: over[n] = max(over.get(n, 0), abs(c - v[a]))
                v[a] = c
        # 左手を装甲の上に固定
        def res(q):
            for (n, a), val in zip(IK, q): p[n][a] = float(val)
            M = fk(p); R = np.array(M.to_3x3()); E = R @ Rt.T
            return np.concatenate([(np.array(M.translation) - Pt) * 60, np.array([E[2, 1] - E[1, 2], E[0, 2] - E[2, 0], E[1, 0] - E[0, 1]]) * 5, (q - x0) * .004])
        if 0 < t < DUR: x = least_squares(res, x, bounds=(lo, hi), xtol=1e-7, ftol=1e-7, diff_step=1e-4).x; r = res(x)
        else: r = res(x0); x = x0.copy()
        worst = [max(worst[0], float(np.linalg.norm(r[:3]) / 60)), max(worst[1], math.degrees(float(np.linalg.norm(r[3:6])) / 10))]
        k = {n: tuple(v) for n, v in p.items()}; k['@body'] = o['@body']; k['_raw'] = True; out.append((1 + t, k))
    print(f'idle: 左手のずれ 最大 {worst[0] * 100:.2f}cm / {worst[1]:.1f}度, 可動域での切り詰め {({k: round(v, 1) for k, v in over.items()})}')
    return out

def stance(turn=0, wheel=0):
    """攻撃などの始点・終点に使う待機姿勢"""
    k = {n: tuple(v) for n, v in BASE.items()}; b = k['body']; k['body'] = (b[0], b[1] + turn, b[2])
    k['wheel_L'] = (0, BASE['wheel_L'][1] + wheel, 0); k['wheel_R'] = (0, BASE['wheel_R'][1] - wheel, 0)
    k['@body'] = (0, 0, 0); k['_raw'] = True; return k
