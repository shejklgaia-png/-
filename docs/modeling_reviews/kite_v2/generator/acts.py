"""KITEの技。旧モデルの動作は使わず、役割(どう読ませ、どう避けさせるか)から新しく作った動き。
姿勢は時刻ごとに書き、書かなかった値は前の姿勢を引き継ぐ。角度は度、位置はu(1u=3.6m/578)。前=-Y、左=+X。
 体全体: spin(左回り+) flip(前転+) bank / bx by bz(高さ)   胸: lean yaw roll   腰: plean pyaw proll
 脚: ik(1=足を床の目標へ 0=関節で) hf(前へ上げる) ho(外へ) ht(外へひねる) kn(膝) an(爪先を伸ばす)
 足の踏み替え: fspin(足場ごと左回り+)
 変形: k(0人型 1飛行)  飛行時の翼 fw ff ft"""
import bpy, math
from rig import *
import clips
from clips import pre, pre2, post2, keys, STAND, sn
clips.FLIP = False
COM = V((0, -4, -118))                    # 胸の節から見た重心
def rest():
    P = dict(STAND); t = 0
    P.update(bz=-6, lean=1.5, plean=0, af=2 + 2.5 * sn(-.12), ao=3 + 1.8 * sn(-.1), el=10 + 5 * sn(-.16), fist=.1, wing=1.6 * sn(-.08), flap=2.6 * sn(-.2), flapo=1.2 * sn(-.25), nose=1.6 * sn(-.22), skirt=0)
    return P
LR = ('af', 'ao', 'at', 'el', 'wr', 'wo', 'fist', 'wing', 'sweep', 'wtw', 'flap', 'flapo', 'skirt', 'skf', 'fx', 'fy', 'fz', 'fp', 'fyaw', 'fspin', 'toe', 'knee', 'ik', 'hf', 'ho', 'ht', 'kn', 'an', 'fw', 'ff')
def expand(P):
    o = {}
    for k, v in P.items():
        if k in LR: o[k + 'L'] = o[k + 'R'] = v
    for k, v in P.items():
        if k not in LR: o[k] = v
    return o
BASE = {**{k + s: 0. for k in LR for s in 'LR'}, **dict.fromkeys(('spin', 'flip', 'bank', 'bx', 'by', 'bz', 'lean', 'yaw', 'roll', 'plean', 'pyaw', 'proll', 'nod', 'turn', 'nose', 'k', 'ft', 'ph'), 0.), 'ikL': 1., 'ikR': 1.}
REST = {**BASE, **expand(rest())}
LAG = {'wing': .035, 'sweep': .035, 'flap': .075, 'flapo': .075, 'nose': .055, 'skirt': .05, 'skf': .05, 'fist': .03, 'wr': .035, 'el': .015, 'an': .02, 'ff': .06, 'ft': .06, 'fw': .03}
def ease3(x): x = max(0., min(1., x)); return x * x * (3 - 2 * x)
def lerpm(a, b, t):
    (a, x), (b, y) = split(a), split(b); return a.to_quaternion().slerp(b.to_quaternion(), t).to_matrix() * (x * (y / x) ** t)
def solve(P, name=''):
    H = dict(P); k = P['k']; W = rz(P['spin']) @ rx(P['flip']) @ ry(P['bank']); hw = ease3(k / .34)
    L = clips.pose({**H, 'open': 0}, '_')              # 脚はいったん床の逆算(体の回転なし)
    ground = {n: L[n] for n in L if n[:-2] in ('Thigh', 'Shin', 'Foot')}
    # 体全体の回転は重心まわり(飛行形態では胸の節まわり)
    p, r = L['Body']; c = COM * (1 - ease3(k)); inner = r; r = W @ inner
    L['Body'] = (p + inner @ c * 0 + (c - W @ c), r)
    if P['ikL'] > 0 or P['ikR'] > 0:                  # 体の回転を含めて足首を解き直す
        w = world({**L, **{n: ground[n] for n in ground}}); g = lambda q, sd: P[q + sd]
        for sd in 'LR':
            if g('ik', sd) <= 0: continue
            R_ = rx(g('fp', sd)); sole = min((R_ @ c_).z for c_ in clips.sole_points(L, sd))
            t = clips.ANK0 + V((g('fx', sd), g('fy', sd) + (clips.BALL - R_ @ clips.BALL).y, 0)); t.z = g('fz', sd) - sole; tw = rz(g('fspin', sd) * (1 if sd == 'L' else -1)); t = tw @ t
            clips.MISS[name] = max(clips.MISS.get(name, 0), clips.leg(L, sd, t, tw @ rz(g('fyaw', sd)) @ R_, w, g('knee', sd)) * g('ik', sd))
    for sd in 'LR':
        i = P['ik' + sd]
        if i >= 1: continue
        F = {}
        for b, q in (('Thigh', rz(P['ht' + sd]) @ ry(-P['ho' + sd]) @ rx(-P['hf' + sd])), ('Shin', None), ('Foot', None)):
            n = f'{b}_{sd}'; hp, hr = HL[n]
            if b == 'Shin': q = rx(P['kn' + sd]); F[n] = (hp, hr @ q); continue
            if b == 'Foot': q = rx(P['an' + sd]); F[n] = (hp, hr @ q); continue
            F[n] = (hp, (q if sd == 'L' else S @ q @ S) @ hr)
        for n, (p, r) in F.items():
            a = L[n]; L[n] = (a[0].lerp(p, 1 - i), lerpm(a[1], r, 1 - i))
    if k < .02 and (P['ikL'] < 1 or P['ikR'] < 1):       # 浮き沈みの途中で足が床を抜けないよう、足首を持ち上げて解き直す
        for _ in range(2):
            w = world(L)
            for sd in 'LR':
                if P['ik' + sd] >= 1: continue
                a, ar = w['Foot_' + sd]; a, ar = (a, ar) if sd == 'L' else (S @ a, S @ ar @ S); z = min((a + ar @ c_).z for c_ in clips.sole_points(L, sd))
                if z < 0: clips.leg(L, sd, a + V((0, 0, -z)), ar, w)
    if k > 0:
        M_ = morph_pose(k)
        for n in ORDER:
            if n == 'Body': continue
            (a, b), (c_, d) = L[n], M_[n]; L[n] = (a.lerp(c_, hw), lerpm(b, d, hw))
        p, r = L['Body']; L['Body'] = (p, r @ rx(FLIGHT_PITCH * ease3(k)))
        for sd in 'LR': pre2(L, 'Wing', sd, ry(-P['fw' + sd] * hw)); pre2(L, 'Flap', sd, rx(-P['ff' + sd] * hw))
        delta(L, 'TailBoom', rx(P['ft'] * hw))
    if P['ikL'] <= 0 and P['ikR'] <= 0 or k > 0:                # 変形の途中も含め、床より下は体ごと持ち上げる
        w = world(L); z = min((w[n][0] + w[n][1] @ (S @ c_ if n[-1] == 'R' else c_)).z for n in LOW for c_ in PT[n])
        if z < 0: p, r = L['Body']; L['Body'] = (p + V((0, 0, -z)), r)
    return L
LOW = [n for n in ORDER if n.split('_')[0] in ('Foot', 'ToeC', 'ToeOut', 'ToeIn', 'Heel', 'Shin', 'Wing', 'Flap', 'Hand', 'Finger1B', 'Finger2B', 'Finger3B', 'Finger4B', 'ThumbB', 'Nose')]
PT = {n: [v.co.copy() for v in PART[n][0].bm.verts] for n in LOW}
def table(poses):
    cur = dict(REST); tr = {}
    for t, d in poses:
        if d is REST: cur = {**REST, **{q: 360. * round(cur[q] / 360) for q in ('spin', 'flip', 'bank')}}
        else:
            d = expand(d); assert not set(d) - set(BASE), set(d) - set(BASE); cur = {**cur, **d}
        for q, v in cur.items(): tr.setdefault(q, []).append((t, v))
    return {q: (v if any(abs(x[1] - v[0][1]) > 1e-9 for x in v) else v[0][1]) for q, v in tr.items()}
def act(name, poses, fps=30):
    """姿勢の並びを滑らかにつなぐ。翼や指などは少し遅れて付いてくる"""
    tr = table(poses); T = poses[-1][0]; n = round(T * fps); out = []
    for i in range(n + 1):
        t = i / fps if i < n else T; P = {}
        for q, v in tr.items():
            if not isinstance(v, list): P[q] = v; continue
            b = q[:-1] if q[:-1] in LR else q; lag = LAG.get(b, 0) * ease3(t / .15) * ease3((T - t) / .25); P[q] = keys({q: v}, t - lag)[q]
        out.append(solve(P, name))
    # 1回転して終わる技は、最後の姿勢が待機と一致する
    return out
