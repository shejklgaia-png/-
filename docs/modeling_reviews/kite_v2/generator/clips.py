"""動作。姿勢は少数の値で書き、脚は足首の目標位置から2節の逆算で解く(30fps)。"""
import math
from rig import *
ANK0 = HW['Foot_L'][0].copy(); BALL = V((0, -40, -46))     # 足首の基準位置 / 足首から見た拇指球
MISS = {}                                                  # 動作ごとの足先の届かなさ(u)

def neck(turn):
    """横を向く角度ごとの、頭が庇を突き抜けないうなずきの下限(度)"""
    a = abs(turn); return -12 + 13 * min(1, a / 10) + 11 * min(1, max(0, a - 10) / 5)


def sole_points(L, sd):                   # 足首から見た足裏の点(左基準)
    for n in ('Foot', 'ToeC', 'ToeOut', 'ToeIn', 'Heel'):
        if n == 'Foot': yield from SOLE[n]; continue
        p, r = L[f'{n}_{sd}']; p, r = (p, r) if sd == 'L' else (S @ p, S @ r @ S)
        for c in SOLE[n]: yield p + r @ c
SOLE = {n: [v.co.copy() for v in PART[n + '_L'][0].bm.verts] for n in ('Foot', 'ToeC', 'ToeOut', 'ToeIn', 'Heel')}
def pre(L, n, rot):                       # 親の軸で回す
    p, r = L[n]; L[n] = (p, rot @ r)
def pre2(L, b, sd, rot): pre(L, f'{b}_{sd}', rot if sd == 'L' else S @ rot @ S)
def post2(L, b, sd, rot): delta(L, f'{b}_{sd}', rot if sd == 'L' else S @ rot @ S)
FLIP = True                                                # 技では膝の折れる向きを固定する(acts.py)
def leg(L, sd, foot, rot, w, open_=0):
    """足首をfoot(左基準の世界座標)へ。膝は前へ出す"""
    m = I3 if sd == 'L' else S; hp, hr = w['Pelvis']; hp, hr = m @ hp, m @ hr @ m
    h = hp + hr @ HL['Thigh_L'][0]; d = foot - h; D = d.length; miss = max(0, D - (LT + LS - .02)); D = min(D, LT + LS - .02); u = d.normalized()
    ca = (LT * LT + D * D - LS * LS) / (2 * LT * D); a = math.acos(max(-1, min(1, ca)))
    x = (hr @ rz(open_)) @ V((1, 0, 0)); x = (x - u * x.dot(u)).normalized()      # 膝の蝶番の軸
    k = M.Rotation(-a, 3, x) @ u
    if FLIP and k.dot(hr @ V((0, -1, 0))) < u.dot(hr @ V((0, -1, 0))): k = M.Rotation(a, 3, x) @ u
    RT = basis_(k, x); RS = basis_((h + u * D - h - k * LT).normalized(), x)
    out = {'Thigh': (HL['Thigh_L'][0], hr.transposed() @ RT), 'Shin': (HL['Shin_L'][0], RT.transposed() @ RS), 'Foot': (HL['Foot_L'][0], RS.transposed() @ rot)}
    for n, (p, r) in out.items(): L[f'{n}_{sd}'] = (m @ p, m @ r @ m)
    return miss
def basis_(d, x):
    z = -d.normalized(); x = (x - z * x.dot(z)).normalized(); return M((x, z.cross(x), z)).transposed()

SPINE = (('Thorax', .15), ('Waist_A', .3), ('Waist_B', .3), ('Pelvis', .25))
def pose(P, name=''):
    """P: bx by bz(胴の移動) lean yaw roll(胸) plean pyaw proll(腰) nod turn(頭)
       各腕 af(前) ao(外) at(ひねり) el(肘) wr(手首) fist / wing(翼上げ) sweep / flap flapo(後ろ翼) nose skirt / 各足 fx fy fz fp fyaw"""
    g = lambda k, d=0.: P.get(k, d); L = {n: (p.copy(), r.copy()) for n, (p, r) in HL.items()}
    L['Body'] = (BODY + V((g('bx'), g('by'), g('bz'))), rz(g('yaw')) @ rx(g('lean')) @ ry(g('roll')))
    for n, f in SPINE: pre(L, n, ry((g('proll') - g('roll')) * f) @ rx((g('plean') - g('lean')) * f) @ rz((g('pyaw') - g('yaw')) * f))
    pre(L, 'Head', rz(g('turn')) @ rx(max(g('nod'), neck(g('turn'))))); pre(L, 'Nose', rx(-g('nose')))
    for sd in 'LR':
        q = lambda k, d=0.: P.get(k + sd, P.get(k, d))
        pre2(L, 'UpperArm', sd, ry(-q('ao')) @ rx(-q('af'))); post2(L, 'UpperArm', sd, rz(q('at'))); post2(L, 'Forearm', sd, rx(-q('el'))); post2(L, 'Hand', sd, rx(-q('wr')) @ ry(q('wo')))
        for i in '1234':
            post2(L, f'Finger{i}A', sd, ry(q('fist') * 62)); post2(L, f'Finger{i}B', sd, ry(q('fist') * 55))
        post2(L, 'ThumbA', sd, ry(q('fist') * 22)); post2(L, 'ThumbB', sd, ry(q('fist') * 40))
        pre2(L, 'Wing', sd, rz(q('sweep')) @ ry(-q('wing')) @ rx(q('wtw'))); pre2(L, 'Flap', sd, ry(-q('flapo')) @ rx(q('flap'))); pre2(L, 'Skirt', sd, ry(-q('skirt')) @ rx(q('skf')))
    w = world(L); ms = 0
    for sd in 'LR':
        q = lambda k, d=0.: P.get(k + sd, P.get(k, d)); a = rad(q('fp')); R_ = rx(q('fp'))
        # つま先立ちは拇指球を支点に回す
        tb = q('toe') + max(0, q('fp')) * .55      # 踵が上がるほど爪を起こす
        for n, r in (('ToeC', rx(-tb)), ('ToeOut', ry(-q('toe') * .5)), ('ToeIn', ry(q('toe') * .5)), ('Heel', rx(q('toe') * .4))): post2(L, n, sd, r)
        sole = min((R_ @ c).z for c in sole_points(L, sd))
        t = ANK0 + V((q('fx'), q('fy') + (BALL - R_ @ BALL).y, 0)); t.z = q('fz') - sole
        ms = max(ms, leg(L, sd, t, rz(q('fyaw')) @ R_, w, q('knee')))
    MISS[name] = max(MISS.get(name, 0), ms); return L

def keys(tr, t, loop=0):
    """{値名: [(時刻, 値)...]} を滑らかにつなぐ(行き過ぎない3次)"""
    out = {}
    for k, K in tr.items():
        if not isinstance(K, list): out[k] = K; continue
        K = sorted(K)
        if t <= K[0][0]: out[k] = K[0][1]; continue
        if t >= K[-1][0]: out[k] = K[-1][1]; continue
        i = next(i for i in range(len(K) - 1) if K[i][0] <= t <= K[i + 1][0])
        def slope(j):
            if j <= 0 or j >= len(K) - 1: return 0.
            a = (K[j][1] - K[j - 1][1]) / (K[j][0] - K[j - 1][0]); b = (K[j + 1][1] - K[j][1]) / (K[j + 1][0] - K[j][0])
            return 0. if a * b <= 0 else 2 * a * b / (a + b)
        (a, va), (b, vb) = K[i], K[i + 1]; h = b - a; s = (t - a) / h
        out[k] = va * (2 * s ** 3 - 3 * s * s + 1) + vb * (3 * s * s - 2 * s ** 3) + h * (slope(i) * (s ** 3 - 2 * s * s + s) + slope(i + 1) * (s ** 3 - s * s))
    return out
sn = lambda x: math.sin(2 * math.pi * x)
STAND = dict(bz=-7, by=0, el=10, ao=3, af=2, fist=.1)

def idle(n=73):
    out = []
    for i in range(n):
        t = i / (n - 1); P = dict(STAND); b = .5 - .5 * math.cos(2 * math.pi * t)
        P.update(bz=-6 - 5 * b, lean=1.5 + 1.5 * b, plean=0, nod=-1.5 * b, af=2 + 2.5 * sn(t - .12), ao=3 + 1.8 * sn(t - .1), el=10 + 5 * sn(t - .16), fist=.1 + .12 * b, wing=1.6 * sn(t - .08), flap=2.6 * sn(t - .2), flapo=1.2 * sn(t - .25), nose=1.6 * sn(t - .22), skirt=.8 * b)
        out.append(pose(P, 'Idle'))
    return out
def foot_cycle(p, S_=66, lift=44, duty=.6):
    p %= 1.
    if p < duty:
        k = p / duty; y = -S_ + 2 * S_ * k; h = max(0, (k - .62) / .38); return y, 0, 26 * h * h, 0
    k = (p - duty) / (1 - duty); e = k * k * (3 - 2 * k)
    return S_ - 2 * S_ * e, lift * math.sin(math.pi * min(1, k * 1.04)) if k < .96 else 0, 26 * (1 - min(1, k * 1.7)) ** 1.5 - 7 * math.sin(math.pi * k) * k, 14 * math.sin(math.pi * k)
def walk(n=37):
    out = []
    for i in range(n):
        t = i / (n - 1); P = dict(STAND); yl, zl, pl, tl = foot_cycle(t); yr, zr, pr, tr_ = foot_cycle(t + .5); c = math.cos(2 * math.pi * t)
        P.update(fyL=yl, fzL=zl, fpL=pl, toeL=tl, fyR=yr, fzR=zr, fpR=pr, toeR=tr_, bz=-32 + 6 * math.cos(4 * math.pi * (t - .32)), bx=8 * sn(t - .05), lean=9, plean=2, yaw=5 * c, pyaw=-6 * c, proll=2 * sn(t - .05), turn=-3 * c,
                 afL=4 - 25 * c, afR=4 + 25 * c, elL=20 - 9 * c, elR=20 + 9 * c, ao=4, fist=.3, wing=1.8 * math.cos(4 * math.pi * (t - .22)), flap=5 + 4 * sn(2 * t - .1), nose=3 * sn(2 * t - .15), skfL=5 * c, skfR=-5 * c, skirt=3)
        out.append(pose(P, 'Walk'))
    return out
def play(name, tr, n):
    base = {k: v for k, v in STAND.items() if k not in tr and k + 'L' not in tr}
    return [pose({**base, **keys(tr, i / (n - 1))}, name) for i in range(n)]
def claw():                              # 左爪: 引いて、大きく踏み込み、上から斜めに振り抜く
    T_ = [0, .27, .39, .48, .64, 1]; k = lambda *v: list(zip(T_, v))
    return play('Claw', dict(yaw=k(0, -36, 14, 42, 38, 0), pyaw=k(0, -18, 8, 20, 17, 0), lean=k(1, -7, 16, 27, 23, 1), plean=k(0, -2, 6, 10, 8, 0), roll=k(0, -8, 3, 9, 7, 0), turn=k(0, 28, -10, -30, -28, 0), nod=k(0, 4, -8, -12, -10, 0), bz=k(-7, -30, -48, -70, -64, -7), by=k(0, 26, -42, -78, -72, 0),
        afL=k(2, 30, 104, 62, 34, 2), aoL=k(3, 88, 30, -24, -34, 3), elL=k(10, 82, 16, 10, 24, 10), wrL=k(0, -34, 0, 22, 14, 0), fistL=k(.1, -.3, -.3, 0, .3, .1),
        afR=k(2, 40, -20, -46, -38, 2), aoR=k(3, 10, 22, 34, 28, 3), elR=k(10, 58, 40, 30, 30, 10), fistR=k(.1, .8, .8, .8, .6, .1), wing=k(0, 12, -4, -11, -7, 0), flap=k(0, -12, 18, 32, 22, 0), nose=k(0, -8, 12, 22, 15, 0),
        fyL=[(0, 0), (.14, 0), (.27, 10), (.42, -112), (.68, -112), (.9, 0), (1, 0)], fzL=[(0, 0), (.16, 0), (.27, 26), (.36, 34), (.43, 0), (.7, 0), (.8, 26), (.92, 0), (1, 0)], toeL=[(0, 0), (.18, 0), (.32, 20), (.43, 0), (1, 0)],
        fpR=k(0, 0, 18, 40, 36, 0), fyR=k(0, 0, 0, 0, 0, 0), skirt=k(0, 4, 8, 10, 8, 0)), 43)
def hit():
    T_ = [0, .14, .36, .66, 1]; k = lambda *v: list(zip(T_, v))
    return play('Hit', dict(lean=k(1, -17, -11, 3, 1), plean=k(0, -4, -3, 1, 0), nod=k(0, 16, 6, -3, 0), yaw=k(0, 10, 7, 1, 0), roll=k(0, 6, 3, 0, 0), bz=k(-7, -16, -24, -14, -7), by=k(0, 18, 24, 8, 0), af=k(2, 34, 22, 4, 2), ao=k(3, 24, 17, 5, 3), el=k(10, 42, 34, 14, 10), fist=k(.1, -.2, .3, .2, .1),
        wing=k(0, 10, 4, -2, 0), flap=k(0, -14, -4, 5, 0), flapo=k(0, 9, 5, 0, 0), nose=k(0, -10, 0, 4, 0)), 21)
def down():                              # 膝をつき、翼ごと前へ崩れる
    T_ = [0, .12, .4, .52, .72, .8, 1]; k = lambda *v: list(zip(T_, v))
    return play('Down', dict(lean=k(1, -12, 12, 16, 34, 32, 33), plean=k(0, -3, 6, 8, 12, 11, 11), nod=k(0, 10, 4, 8, 16, 18, 18), yaw=k(0, 7, 4, 2, -5, -5, -5), roll=k(0, 4, 2, 3, 6, 6, 6), bz=k(-7, -16, -168, -176, -196, -193, -194), by=k(0, 12, 20, 18, -4, -2, -3),
        fyL=k(0, 0, 0, 0, 0, 0, 0), fpL=k(0, 0, 0, 0, 0, 0, 0), fyR=k(0, 0, 118, 124, 128, 128, 128), fpR=k(0, 6, 58, 62, 64, 64, 64), fzR=k(0, 6, 2, 0, 0, 0, 0), kneeL=k(0, 0, 14, 16, 18, 18, 18), knee=0.,
        af=k(2, 26, 18, 12, 40, 36, 37), ao=k(3, 18, 16, 10, 7, 8, 8), el=k(10, 34, 40, 20, 8, 14, 12), fist=k(.1, -.1, .2, .15, .05, .1, .1), wing=k(0, 9, 8, -2, -15, -11, -12), sweep=k(0, 0, 0, 0, 3, 3, 3), flap=k(0, -8, 26, 6, 34, 28, 30), nose=k(0, -8, 18, 2, 30, 24, 26), skirt=k(0, 2, 12, 12, 13, 13, 13)), 61)

def transform(n=61): return [morph_pose(i / (n - 1)) for i in range(n)]
def fly(P):                              # 飛行姿勢への上乗せ
    g = lambda k, d=0.: P.get(k, d); L = morph_pose(1.); p, r = L['Body']
    L['Body'] = (p + V((g('x'), g('y'), g('z'))), rz(g('yaw')) @ rx(g('pitch')) @ ry(g('roll')) @ r)
    for sd in 'LR': pre2(L, 'Wing', sd, ry(-g('wing' + sd, g('wing')))); pre2(L, 'Flap', sd, rx(-g('flap' + sd, g('flap'))))
    delta(L, 'TailBoom', rx(g('tail'))); return L
def flight_idle(n=61): return [fly(dict(z=7 * sn(t), roll=1.8 * sn(t - .1), pitch=.8 * sn(t + .25), wing=1.3 * sn(t - .2), flapL=2.4 * sn(t - .3), flapR=2.4 * sn(t - .22), tail=1.5 * sn(t - .3))) for t in (i / (n - 1) for i in range(n))]
def flight_bank(n=73):
    k = lambda *v: list(zip((0, .26, .42, .7, .84, 1), v))
    tr = dict(roll=k(0, 46, 44, -46, -44, 0), yaw=k(0, 7, 8, -7, -8, 0), pitch=k(0, -5, -6, -5, -6, 0), x=k(0, 44, 50, -44, -50, 0), wing=k(0, 3, 2, 3, 2, 0), flapL=k(0, 10, 3, -10, -3, 0), flapR=k(0, -10, -3, 10, 3, 0), tail=k(0, 5, 4, 5, 4, 0))
    return [fly(keys(tr, i / (n - 1))) for i in range(n)]
def flight_charge(n=49):                 # 機首を上げて溜め、錐もみで突進
    tr = dict(y=[(0, 0), (.3, 46), (.55, -120), (.72, -112), (1, 0)], pitch=[(0, 0), (.28, -13), (.5, 7), (.72, 3), (1, 0)], roll=[(0, 0), (.26, -16), (.72, 360), (1, 360)], z=[(0, 0), (.28, 16), (.5, -14), (1, 0)], wing=[(0, 0), (.28, 5), (.5, -5), (.75, -2), (1, 0)], flap=[(0, 0), (.28, -9), (.5, 6), (.8, 2), (1, 0)], tail=[(0, 0), (.3, -4), (.55, 4), (1, 0)])
    return [fly(keys(tr, i / (n - 1))) for i in range(n)]
def all_clips():
    tr = transform()
    yield 'Idle', idle(), True
    yield 'Walk', walk(), True
    yield 'Claw', claw(), False
    yield 'Hit', hit(), False
    yield 'Down', down(), False
    yield 'Transform', tr, False
    yield 'Transform_Back', tr[::-1], False
    yield 'Flight_Idle', flight_idle(), True
    yield 'Flight_Bank', flight_bank(), False
    yield 'Flight_Charge', flight_charge(), False
