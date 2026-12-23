"""セラ ボス機体の形状。寸法は三面図の画素から (1px = 1cm)。"""
import math
from mathutils import Vector, Quaternion, Matrix
from lib import *
import lib

W, G, D, K, O = 'Armor_White', 'Armor_Grey', 'Metal_Dark', 'Cable_Dark', 'Core_Orange'
LAT, FWD, UP = Vector((1, 0, 0)), Vector((0, -1, 0)), Vector((0, 0, 1))

# ---------------- 関節位置 ----------------
J = dict(
    body=V(0, .30, 5.30), spine1=V(0, .20, 6.35), spine2=V(0, .20, 6.80), chest=V(0, .20, 7.22),
    neck=V(0, .20, 8.02), head=V(0, .24, 8.42), head_end=V(0, .24, 8.95),
    clav=V(.20, .16, 7.86), sh=V(1.03, .16, 7.77), el=V(1.37, .07, 6.91), wr=V(1.93, .02, 5.85),
    leg=V(0, .10, 4.13), leg_end=V(0, -1.79, 0.02),
    sleg=V(1.01, 1.08, 4.48), sleg_end=V(2.09, .27, 3.24),
    wheel=V(1.15, .66, 5.02),
)
SAX = V(.6, .8, 0).normalized()                       # 前脚ハブの回転軸
WAX = V(math.cos(math.radians(24)), 0, -math.sin(math.radians(24)))   # 円盤の軸

# ---------------- ケーブル用ウェイト ----------------
CH = [('body', 6.30), ('spine1', 6.58), ('spine2', 7.00), ('chest', 7.36), ('chest', 8.00), ('neck', 8.22), ('head', 8.46)]
def zw(p):
    z = p.z
    if z <= CH[0][1]: return {'body': 1.}
    for (a, za), (b, zb) in zip(CH, CH[1:]):
        if z <= zb:
            t = (z - za) / (zb - za); t = t * t * (3 - 2 * t)
            return {a: 1.} if a == b else {a: 1 - t, b: t}
    return {'head': 1.}
def shw(p):                                            # 胸→鎖骨
    t = min(max((p.x - .35) / .45, 0), 1); t = t * t * (3 - 2 * t)
    return {'chest': 1 - t, 'clavicle_L': t}

# ---------------- 胴の断面 ----------------
TZ = [6.20, 6.40, 6.60, 6.80, 7.00, 7.22, 7.47, 7.72, 7.92, 8.05, 8.20, 8.45]
TW = [.50, .42, .31, .265, .275, .33, .48, .60, .58, .42, .25, .22]
TF = [.24, .22, .20, .20, .23, .24, .23, .19, .14, .13, .16, .24]
TD = [.52, .46, .39, .36, .37, .42, .48, .47, .42, .33, .26, .24]
def T(th, z, s=1.0):
    """th: 0=前, 90=左, 180=後"""
    w, c, d = interp(z, TZ, TW) * s, interp(z, TZ, TF), interp(z, TZ, TD) * s
    a = math.radians(th); return V(w * math.sin(a), c + d * math.cos(a), z)

def stick(part, o, d):
    """既存パートの表面へ投影した点と法線"""
    from mathutils.bvhtree import BVHTree
    q = next(p for p in lib.PARTS if p['name'] == part)
    h = BVHTree.FromPolygons([Vector(c) for c in q['co']], q['faces']).ray_cast(o, d); return h[0], (h[1] if h[1].dot(d) < 0 else -h[1])

def torso():
    zs = [6.1, 6.4, 6.6, 6.8, 7.0, 7.22, 7.47, 7.72, 7.92, 8.05, 8.2, 8.45]
    loft('core', [[T(i * 22.5, z, .80) for i in range(16)] for z in zs], K, None, wfn=zw, bevel=0)
    # 下層: 長い螺旋の筋
    for i in range(8):
        a = 10 + i * 23
        tube(f'mA{i}', [T(a + d, z, .90) for d, z in ((26, 6.15), (12, 6.45), (0, 6.8), (-8, 7.15), (-6, 7.5))], spindle(.070, .6), K, side='L', wfn=zw, m=9)
    # 上層: 短く太い筋を逆向きに編む
    rows = [(6.14, .40, .074), (6.31, .37, .070), (6.48, .35, .064), (6.65, .35, .062), (6.82, .37, .066), (6.99, .40, .074)]
    for r, (z, h, rad) in enumerate(rows):
        for i in range(6):
            a = 26 + i * 27 + (13 if r % 2 else 0)
            if a > 165 or (6.3 < z < 6.6 and not 46 < a < 134): continue        # 前後中央は橙コアを見せる
            tube(f'mB{r}{i}', [T(a - 25, z, .88), T(a - 10, z + h * .33, 1.03), T(a + 10, z + h * .66, 1.03), T(a + 26, z + h, .88)], spindle(rad, .30), K, side='L', wfn=zw, m=7, flat=.9)
    # 脇から腰へ集まる広背の筋
    for i, (a0, a1) in enumerate([(52, 38), (70, 60), (90, 84), (110, 106), (130, 128), (150, 146)]):
        tube(f'lat{i}', [T(a0, 7.72, 1.04), T(a0 - 1, 7.50, 1.05), T((a0 + a1) / 2, 7.25, 1.03), T(a1, 7.02, .98)], spindle(.088, .35), K, side='L', wfn=zw, m=7, flat=.85)
    # 胸板の下、肋の段
    for i, z in enumerate((7.02, 7.16, 7.30)):
        tube(f'rib{i}', [T(8, z - .06, 1.0), T(26, z, 1.05), T(50, z + .10, 1.02)], spindle(.066, .55), K, side='L', wfn=zw, m=5)
    # 肩へ渡る筋
    for i, (y0, z0, y1, z1) in enumerate([(.46, 7.96, .24, 7.89), (.54, 7.78, .30, 7.80), (.52, 7.56, .30, 7.70), (.36, 7.38, .22, 7.62), (.08, 7.40, .10, 7.60), (-.12, 7.60, .02, 7.68), (-.08, 7.84, .04, 7.86), (.18, 7.99, .16, 7.93)]):
        tube(f'pec{i}', [V(.26, y0, z0), V(.50, (y0 + y1) / 2 + .02, (z0 + z1) / 2), V(.90, y1, z1)], spindle(.080, .62), K, side='L', wfn=shw, m=6)
    # 僧帽筋
    for i, (f, z, f1) in enumerate([(.24, 8.24, .22), (.10, 8.28, .12), (-.02, 8.22, .04)]):
        tube(f'trap{i}', [V(.13, f, z), V(.32, f - .01, 8.03), V(.80, f1, 7.90)], spindle(.066, .6), K, side='L', wfn=lambda p: shw(p) if p.x > .35 else zw(p), m=6)
    # 前後の脊柱
    for i, z in enumerate((6.77, 6.86, 6.95, 7.04)):
        cyl(f'fcol{i}', V(0, .515 + i * .010, z), UP, .092, .042, D, None, wfn=lambda p, z=z: zw(Vector((0, 0, z))), n=12)
    for i, z in enumerate((6.76, 6.85, 6.94, 7.03, 7.12)):
        cyl(f'rcol{i}', V(0, -.10 - i * .012, z), UP, .098 - .004 * (i % 2), .041, D, None, wfn=lambda p, z=z: zw(Vector((0, 0, z))), n=12)
    # 腰の橙コア
    for f in (.590, -.165):
        s = 1 if f > 0 else -1
        cyl(f'ocen{s}', V(0, f - .02 * s, 6.60), UP, .050, .13, G, None, wfn=zw, n=10)
        for x, r in ((.075, .034), (.17, .036), (.32, .040)):
            ff = f - s * (.01 if x < .1 else .06 if x < .2 else .20)
            tube(f'o{s}{x}', [V(x, ff, 6.40), V(x * .96, ff + .025 * s, 6.58), V(x * .92, ff, 6.76)], spindle(r, .35), O, side='L', wfn=zw, m=6)
    for x, f in ((.40, .30), (.40, .02)):
        tube(f'oside{f}', [V(x + .02, f, 6.40), V(x - .035, f, 6.56), V(x - .06, f, 6.70)], spindle(.036, .3), O, side='L', wfn=zw, m=5)

def chest():
    # ハート形の胸甲 (X,F,Z)
    N0, a, b, c, d, e = (0, .67, 7.64), (.09, .67, 7.64), (.20, .61, 7.80), (.32, .53, 7.835), (.43, .47, 7.78), (.49, .46, 7.68)
    f, g, h, i, i0 = (.46, .53, 7.56), (.30, .67, 7.38), (.16, .73, 7.23), (.06, .745, 7.17), (0, .745, 7.17)
    r0, r1, r2 = (0, .82, 7.45), (.08, .82, 7.45), (.30, .70, 7.59)
    P = [V(p[0] * 1.07, p[1], p[2] + .005) for p in (N0, a, b, c, d, e, f, g, h, i, i0, r0, r1, r2)]
    F = [(0, 1, 12, 11), (1, 2, 13, 12), (2, 3, 13), (3, 4, 13), (4, 5, 13), (11, 12, 9, 10), (12, 8, 9), (12, 13, 7, 8), (13, 5, 6), (13, 6, 7)]
    n = len(P); M = {k: k if abs(P[k].x) < 1e-6 else n + k for k in range(n)}
    vs = P + [Vector((-p.x, p.y, p.z)) for p in P]; F2 = [tuple(M[k] for k in reversed(q)) for q in F]
    add('chestplate', vs, F + F2, W, 'chest', thick=.085, out=FWD, bevel=.018, seg=2, limit=12)
    for x, z in ((.33, 7.74), (.42, 7.655), (.13, 7.27)):
        p, nn = stick('chestplate', V(x, 2, z), -FWD); cyl(f'cb{x}', p, nn, .013, .006, G, 'chest', 'L', n=8, bev=.003)
    # 襟ホース: 背中→肩越し→胸のV
    tube('collar', [V(.14, -.36, 7.62), V(.14, -.40, 7.86), V(.22, -.32, 8.08), V(.36, -.08, 8.24), V(.40, .12, 8.20), V(.33, .36, 8.02), V(.18, .56, 7.80), V(.07, .69, 7.66)], .048, G, 'chest', 'L', n=10, m=20)
    box('collarV', V(0, .69, 7.665), .10, .05, .055, G, 'chest', bevel=.02)
    # 肩上の薄い装甲
    trap = [V(.42, .30, 8.075), V(.60, .28, 8.045), V(.76, .25, 8.035), V(.42, .10, 8.205), V(.60, .10, 8.145), V(.78, .10, 8.105), V(.42, -.12, 8.155), V(.60, -.10, 8.115), V(.76, -.06, 8.075)]
    add('trapplate', trap, [(0, 1, 4, 3), (1, 2, 5, 4), (3, 4, 7, 6), (4, 5, 8, 7)], W, 'clavicle_L', 'L', thick=.06, out=UP, bevel=.012)
    # 背面の左右ポッド
    def rr(x, sf, sz): return [V(x, -.335 + p.x, 7.77 + p.y) for p in sring(Vector((0, 0, 0)), Vector((1, 0, 0)), Vector((0, 1, 0)), sf, sz, 20, 5)]
    loft('tank', [rr(.185, .20, .125), rr(.205, .25, .17), rr(.245, .295, .212), rr(.275, .305, .222), rr(.86, .305, .222)], D, 'chest', 'L', bevel=.012)
    loft('tankcap', [rr(.875, .300, .217), rr(.955, .300, .217), rr(1.005, .275, .192), rr(1.035, .22, .14)], D, 'chest', 'L', bevel=.012)
    loft('tankband', [rr(.30, .312, .229), rr(.335, .312, .229)], G, 'chest', 'L', bevel=.006)
    cyl('tankneck', V(.15, -.335, 7.77), LAT, .12, .07, D, 'chest', 'L', n=16)
    tube('tankpipeT', [V(.36, -.36, 8.02), V(.40, -.36, 8.035), V(.74, -.36, 8.035), V(.78, -.36, 8.02)], .052, D, 'chest', 'L', n=8, m=6)
    tube('tankpipeF', [V(.52, -.68, 7.98), V(.52, -.62, 8.01), V(.52, -.40, 8.02), V(.52, -.16, 8.00)], .062, D, 'chest', 'L', n=10, m=8)
    cyl('tankpipeC', V(.52, -.64, 7.995), FWD, .072, .035, G, 'chest', 'L', n=12)
    tube('tankpipeB', [V(.34, -.40, 7.52), V(.40, -.42, 7.50), V(.70, -.42, 7.50), V(.76, -.40, 7.52)], .050, D, 'chest', 'L', n=8, m=6)
    # 背中央のブロックと突き出すコネクタ
    box('spineblk', V(0, -.40, 7.77), .098, .24, .155, D, 'chest', bevel=.022)
    box('spineslotfr', V(0, -.645, 7.77), .066, .02, .10, G, 'chest', bevel=.01)
    cyl('nozzle0', V(0, -.70, 7.78), FWD, .088, .06, G, 'chest', n=14)
    cyl('nozzle1', V(0, -.80, 7.78), FWD, .070, .055, D, 'chest', n=14)
    tube('backbar', [V(-.25, -.36, 7.51), V(-.20, -.39, 7.51), V(.20, -.39, 7.51), V(.25, -.36, 7.51)], .058, G, 'chest', n=8, m=8)
    cyl('barbolt', V(.215, -.445, 7.51), FWD, .022, .012, D, 'chest', 'L', n=8, bev=.004)
    box('spineblk2', V(0, -.34, 7.35), .080, .08, .11, D, 'chest', bevel=.016)
    tube('backbar2', [V(-.13, -.33, 7.20), V(-.08, -.36, 7.20), V(.08, -.36, 7.20), V(.13, -.33, 7.20)], .036, G, 'chest', n=8, m=6)
    tube('backrib', [V(.15, -.33, 7.46), V(.18, -.29, 7.30), V(.245, -.17, 7.12), V(.27, -.05, 7.00)], spindle(.058, .7), D, None, 'L', n=8, m=10, wfn=zw)

def neck_head():
    # 首のケーブル
    for i, (x0, f0, x1, f1, r) in enumerate([(.12, .40, .13, .50, .050), (.20, .34, .17, .38, .056), (.27, .20, .22, .26, .058), (.24, .02, .20, .12, .058), (.13, -.10, .12, .02, .056)]):
        tube(f'nk{i}', [V(x0, f0, 7.95), V(x0 * 1.18, f0 + .02, 8.12), V(x1 * 1.12, f1 + .01, 8.28), V(x1, f1, 8.47)], spindle(r, .8), K, None, 'L', wfn=zw, m=9)
    for i in range(6):
        z = 7.98 + i * .075; cyl(f'nkcol{i}', V(0, -.10 + i * .022, z), UP, .066, .031, D, None, n=10, wfn=lambda p, z=z: zw(Vector((0, 0, z))))
    tube('throatO', [V(.060, .47, 7.90), V(.062, .46, 8.06), V(.070, .53, 8.22), V(.075, .64, 8.38)], spindle(.030, .6), O, None, 'L', wfn=zw, m=9)
    tube('throatC', [V(0, .55, 7.76), V(0, .49, 7.95), V(0, .50, 8.14), V(0, .60, 8.36)], .036, G, None, wfn=zw, m=9)
    tube('napeO', [V(.055, -.13, 7.92), V(.058, -.14, 8.02), V(.055, -.12, 8.14)], spindle(.030, .5), O, None, 'L', wfn=zw, m=6)
    tube('sideO', [V(.205, .16, 8.24), V(.235, .17, 8.36), V(.215, .19, 8.47)], spindle(.030, .4), O, None, 'L', wfn=zw, m=6)
    tube('hoseA', [V(.175, -.38, 8.80), V(.18, -.27, 8.56), V(.25, -.02, 8.36), V(.33, .20, 8.20), V(.34, .34, 8.06)], .042, D, None, 'L', wfn=zw, m=14)
    tube('hoseB', [V(.150, -.20, 8.78), V(.16, -.14, 8.50), V(.20, -.10, 8.25), V(.18, -.16, 8.05)], .038, D, None, 'L', wfn=zw, m=10)
    # 頭の下地
    loft('skull', [sring(V(0, f, z), LAT, UP, a, b, 12, 2.6) for f, z, a, b in ((-.12, 8.62, .14, .10), (.02, 8.58, .22, .16), (.30, 8.54, .24, .17), (.58, 8.47, .19, .14), (.78, 8.38, .10, .10))], D, 'head', bevel=0)
    cyl('ear', V(.245, .23, 8.43), LAT, .062, .03, D, 'head', 'L', n=14)
    # 兜 断面: 上中央, 上縁, 肩, 最大幅, 下縁, 下中央
    S = [(.08, 8.85, (.115, 8.85), (.24, 8.77), (.345, 8.63), (.305, 8.535), 8.60),
         (.42, 8.825, (.125, 8.82), (.26, 8.73), (.350, 8.60), (.275, 8.465), 8.52),
         (.66, 8.745, (.115, 8.74), (.225, 8.66), (.285, 8.55), (.20, 8.385), 8.42),
         (.86, 8.655, (.095, 8.65), (.150, 8.60), (.190, 8.53), (.105, 8.255), 8.255),
         (1.10, 8.53, (.030, 8.53), (.045, 8.522), (.050, 8.505), (.040, 8.465), 8.46)]
    rings = [sym([V(0, f, t), V(b[0], f, b[1]), V(c[0], f, c[1]), V(d[0], f, d[1]), V(e[0], f, e[1]), V(0, f, g)]) for f, t, b, c, d, e, g in S]
    # 側板の後端を斜めに
    for p in rings[0]:
        if abs(p.x) > .3: p.y += (.10 if p.z < 8.6 else .04) * 0 - .05
    loft('helmet', rings[1:], W, 'head', bevel=.010, limit=14)
    # 後半は中央を空けた左右の側板
    r0, r1 = rings[0], rings[1]
    side = [r0[2], r0[3], r0[4], r1[4], r1[3], r1[2]]
    add('helmside', side, [(0, 1, 4, 5), (1, 2, 3, 4)], W, 'head', 'L', thick=.05, out=LAT, bevel=.010)
    # 額のクレスト
    cp = [(0, -.02, 8.935), (.105, -.02, 8.93), (.135, .10, 8.865), (0, .22, 8.935), (.120, .22, 8.93), (.180, .24, 8.885), (0, .46, 8.872), (.125, .46, 8.867), (.205, .46, 8.800), (0, .70, 8.780), (.10, .69, 8.776), (.155, .66, 8.735), (0, .93, 8.672), (.03, .92, 8.668), (.06, .86, 8.665)]
    vs = [V(*p) for p in cp]; F = []
    for i in range(4):
        for j in range(2): F.append((i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3))
    n = len(vs); M = {k: k if abs(vs[k].x) < 1e-6 else n + k for k in range(n)}
    add('crest', vs + [Vector((-p.x, p.y, p.z)) for p in vs], F + [tuple(M[k] for k in reversed(q)) for q in F], W, 'head', thick=.075, out=UP, bevel=.010, limit=12)
    # 後方へ伸びる暗色のブレード
    ol = [(-.56, 8.93), (-.44, 8.945), (.20, 8.80), (.13, 8.60), (-.20, 8.70), (-.55, 8.755), (-.585, 8.80)]
    prism('fin', ol, V(.180, 0, 0), FWD, UP, LAT, lambda a, b: .070 if a > -.4 else .045, D, 'head', 'L', bevel=.022)
    prism('finrib', [(-.40, 8.885), (.10, 8.775), (.09, 8.735), (-.40, 8.845)], V(.252, 0, 0), FWD, UP, LAT, .010, G, 'head', 'L', bevel=.006)
    for f in (-.42, -.375): cyl(f'finh{f}', V(.236, f, 8.82), LAT, .020, .016, K, 'head', 'L', n=10, bev=.004)
    prism('nape', [(-.30, 8.86), (.10, 8.82), (.06, 8.62), (-.24, 8.70)], V(0, 0, 0), FWD, UP, LAT, .10, D, 'head', bevel=.02)
    # 側面のスリット
    prism('vent', [(-.045, -.012), (-.03, -.024), (.05, -.024), (.065, -.012), (.05, .006), (-.03, .006)], V(.334, .26, 8.655), (V(0, 1, -.08)).normalized(), UP, LAT, .018, K, 'head', 'L', bevel=.004)

def frame(p0, p1, ref=FWD):
    d = (p1 - p0); L = d.length; d = d / L
    s = d.cross(ref).normalized(); s = s if s.x > 0 else -s
    f = (ref - d * ref.dot(d)).normalized(); return d, s, f, L

def limb(name, p0, p1, st, mat, bone, n=14, off=(0, 0), p=2.2, tilt=0, **k):
    """st: (t, 横半径, 前後半径). tilt: 上端を外側へ持ち上げる量"""
    d, s, f, L = frame(p0, p1); rings = []
    for i, (t, a, b) in enumerate(st):
        r = sring(p0 + d * (t * L) + s * off[0] + f * off[1], s, f, a, b, n, p); w = tilt * max(0, 1 - i / 2.5)
        c = p0 + d * (t * L)
        rings.append([q - d * (w * (q - c).dot(s) / max(a, .01)) for q in r])
    return loft(name, rings, mat, bone, 'L', **k)

def arm():
    S, E, R = J['sh'], J['el'], J['wr']
    # 肩リング(鎖骨側)と球
    ax = V(1, .10, -.10).normalized()
    lathe('shring', S - ax * .10, ax, [(.0, -.10), (.17, -.10), (.24, -.085), (.285, -.04), (.293, .02), (.280, .075), (.250, .095), (.225, .080), (.21, .02), (0, .02)], D, 'clavicle_L', 'L', n=28)
    lathe('shstub', V(.78, .16, 7.76), LAT, [(0, -.12), (.17, -.12), (.18, -.08), (.18, .02), (.20, .04), (.20, .10), (0, .10)], K, 'clavicle_L', 'L', n=18)
    ball('shball', S, .165, D, 'upperarm_L', 'L', n=18, m=10)
    # 肩アーマー(下へ尖る殻)
    d, s, f, L = frame(S, E); o = V(.055, 0, -.025); rings = []
    for z, a, b, dx in ((.262, .03, .03, 0), (.245, .10, .10, 0), (.19, .170, .165, 0), (.10, .212, .205, .005), (0, .222, .218, .015), (-.09, .205, .200, .030), (-.17, .160, .150, .055), (-.24, .100, .085, .082), (-.29, .045, .035, .098)):
        rings.append(sring(S + o + V(dx, 0, z * .92), LAT, FWD, a * .93, b * .97, 18, 2.15))
    loft('pauldron', rings, W, 'upperarm_L', 'L', bevel=0)
    for f0, z in ((.10, .10), (-.12, .09)):
        q = (V(.75, f0 * 3.2, z * 2.6)).normalized(); cyl(f'pb{f0}', S + o + q * .206, q, .016, .010, G, 'upperarm_L', 'L', n=8, bev=.004)
    # 上腕
    limb('uarm_in', S, E, [(.12, .13, .13), (.35, .135, .135), (.65, .115, .12), (.86, .085, .10), (.95, .06, .07)], K, 'upperarm_L', off=(-.055, 0), bevel=0)
    limb('uarm', S, E, [(.16, .09, .125), (.28, .118, .158), (.45, .122, .165), (.62, .110, .150), (.78, .098, .128), (.87, .080, .110), (.885, .060, .09)], W, 'upperarm_L', off=(.012, 0), n=16, bevel=.008, limit=40)
    # 肘
    ball('elbow', E, .108, D, 'forearm_L', 'L', n=16, m=8)
    d2, s2, f2, _ = frame(E, R); hx = d.cross(f).normalized()
    cyl('elbowpin', E, f2, .060, .125, G, 'forearm_L', 'L', n=14)
    # 前腕
    limb('farm_in', E, R, [(.05, .075, .09), (.14, .095, .110), (.45, .090, .105), (.8, .060, .075), (.955, .055, .065)], D, 'forearm_L', off=(-.012, 0), bevel=0)
    limb('farm', E, R, [(.055, .070, .095), (.085, .108, .125), (.17, .138, .150), (.30, .145, .156), (.48, .126, .140), (.68, .096, .115), (.84, .078, .098), (.92, .076, .096), (.935, .058, .078)], W, 'forearm_L', off=(.032, 0), n=16, tilt=.07, bevel=.008, limit=40)
    P = [E + d2 * (t * 1.2) + s2 * (.032 - a) + f2 * b for t, a, b in ((.30, .128, .06), (.42, .134, .085), (.62, .108, .070), (.80, .083, .03), (.62, .108, -.035), (.40, .134, -.04))]
    add('farmpanel', P, [tuple(range(6))], G, 'forearm_L', 'L', thick=.03, out=-s2, bevel=.007)
    # 手首
    ball('wrist', R, .072, D, 'hand_L', 'L', n=14, m=8)

FING = {}
def hand():
    R = J['wr']; dn = V(.04, .02, -1).normalized(); fw = (FWD - dn * FWD.dot(dn)).normalized(); ot = V(1, 0, .04).normalized()
    ot = (ot - dn * ot.dot(dn) - fw * ot.dot(fw)).normalized()
    pt = lambda y, a, o=0.: R + dn * (y * 1.04) + fw * (a * 1.12) + ot * (o * 1.25 + .012)
    J['hand_end'] = pt(.35, 0)
    loft('palm', [sring(pt(y, a0, -.018), fw, ot, a * 1.04, b * .80, 12, 3.0) for y, a0, a, b in ((.055, .0, .060, .042), (.09, .0, .084, .052), (.20, .005, .118, .058), (.32, .0, .132, .054), (.345, .0, .120, .042))], K, 'hand_L', 'L', bevel=0)
    # 手甲
    bp = [pt(.06, -.085, .015), pt(.06, .085, .015), pt(.20, .140, .018), pt(.325, .152, .014), pt(.335, -.152, .014), pt(.20, -.130, .018), pt(.07, 0, .062), pt(.20, 0, .080), pt(.335, 0, .070)]
    add('handback', bp, [(0, 5, 7, 6), (5, 4, 8, 7), (6, 7, 2, 1), (7, 8, 3, 2)], W, 'hand_L', 'L', thick=.045, out=ot, bevel=.010)
    med = -ot
    def finger(nm, base, dir0, lens, wid, curls, mat=W):
        p = base; dr = dir0.normalized(); chain = []
        for i, (l, c) in enumerate(zip(lens, curls)):
            hinge = dr.cross(med).normalized() if nm != 'thumb' else dr.cross((med * .55 - fw * .6)).normalized()
            dr = Quaternion(hinge, math.radians(c)) @ dr
            side = hinge; nrm = dr.cross(side).normalized(); e = p + dr * l; bn = f'{nm}{i + 1}_L'; w = wid * (1 - .10 * i)
            cyl(f'{nm}j{i}', p, side, w * .43, w * .47, D, bn, 'L', n=10, bev=.006)
            last = i == len(lens) - 1
            st = [(.08, .82, .80), (.20, 1.0, 1.0), (.80, .93, .93), (.95, .78, .76)] if not last else [(.10, .80, .78), (.24, .98, .98), (.70, .80, .78), (.93, .46, .44), (1.0, .2, .2)]
            loft(f'{nm}s{i}', [sring(p + dr * (l * t), side, nrm, w * .5 * a, w * .5 * b, 8, 2.8, math.pi / 8) for t, a, b in st], mat, bn, 'L', bevel=0)
            chain.append((bn, p.copy(), e.copy(), hinge.copy())); p = e
        FING[nm] = chain
    for nm, a, ln, sp in (('index', .102, 1.0, .10), ('middle', .034, 1.06, .02), ('ring', -.036, 1.0, -.05), ('pinky', -.104, .84, -.13)):
        finger(nm, pt(.365 - (.02 if nm in ('pinky',) else 0), a), dn + fw * sp, [.150 * ln, .115 * ln, .095 * ln], .072 if nm != 'pinky' else .064, (6, 16, 20))
    finger('thumb', pt(.13, .115, -.025), dn * .8 + fw * .55 - ot * .30, [.135, .115, .095], .076, (0, -10, 14))

# ---------------- 腰殻の曲面 S(u,v): u 0=前艦首脇 1=側端 2=後艦首脇 / v 0=腰 1=縁 2=底 ----------------
SV = [0, .33, .66, 1.0, 1.25, 1.5, 1.75, 2.0]
SU = [0, .5, 1.0, 1.5, 2.0]
SP = [[(.16, .70, 6.40), (.30, .54, 6.40), (.37, .22, 6.39), (.30, -.06, 6.40), (.16, -.20, 6.40)],
      [(.26, 1.34, 6.10), (.68, .98, 6.09), (.80, .38, 6.08), (.60, -.20, 6.08), (.26, -.50, 6.08)],
      [(.35, 1.76, 5.91), (1.00, 1.26, 5.90), (1.24, .50, 5.88), (.85, -.28, 5.88), (.35, -.68, 5.89)],
      [(.39, 2.04, 5.68), (1.13, 1.40, 5.69), (1.72, .60, 5.68), (1.08, -.24, 5.66), (.41, -.74, 5.66)],
      [(.49, 1.76, 5.32), (1.05, 1.25, 5.32), (1.40, .64, 5.32), (.95, -.08, 5.32), (.54, -.50, 5.32)],
      [(.57, 1.50, 5.00), (.95, 1.18, 5.00), (1.13, .68, 5.00), (.80, .10, 5.00), (.48, -.24, 5.00)],
      [(.42, 1.55, 4.55), (.72, 1.25, 4.55), (.84, .74, 4.55), (.58, .28, 4.55), (.32, .06, 4.55)],
      [(.20, 1.35, 4.22), (.36, 1.15, 4.20), (.42, .80, 4.18), (.34, .48, 4.18), (.20, .28, 4.20)]]
SG = np.array(SP)
def S0(u, v):
    p = [np.interp(u, SU, [np.interp(v, SV, SG[:, j, c]) for j in range(5)]) for c in range(3)]
    return Vector(p)
def Sn(u, v):
    e = .06; a = S0(min(u + e, 2), v) - S0(max(u - e, 0), v); b = S0(u, min(v + e, 2)) - S0(u, max(v - e, 0))
    n = a.cross(b); n = n.normalized() if n.length > 1e-9 else Vector((1, 0, 0)); c = S0(u, v) - Vector((0, .6, 5.3))
    return n if n.dot(c) > 0 else -n
def SF(u, v, h=0): p = S0(u, v) + Sn(u, v) * h; return V(max(p.x, .03), p.y, p.z)

def shell(name, us, va, vb, h, mat, rows=3, thick=.05, edge=0, bevel=.012, **k):
    """曲面に沿う装甲板。各uごとに v範囲 [va,vb]、高さh (数値か列)"""
    n = len(us); vs = []; fs = []
    for i, u in enumerate(us):
        hh = h[i] if isinstance(h, (list, tuple)) else h
        for r in range(rows):
            t = r / (rows - 1); bump = 1 if 0 < r < rows - 1 else 1 - edge
            vs.append(SF(u, lerp(va[i], vb[i], t), hh * bump))
    for i in range(n - 1):
        for r in range(rows - 1): a = i * rows + r; fs.append((a, a + 1, a + rows + 1, a + rows))
    cen = V(0, .6, 5.3)
    return add(name, vs, fs, mat, 'body', 'L', thick=thick, out=lambda c: (c - cen), bevel=bevel, limit=k.pop('limit', 20), **k)

def body():
    # 暗色の内殻(左右合わせて閉じる)
    vv = [0, .33, .66, .96, 1.0, 1.25, 1.5, 1.75, 2.0]; uu = [0, .25, .5, .75, 1, 1.25, 1.5, 1.75, 2]; rings = []
    for v in vv:
        h = -.07 if v < 1.2 else -.02; half = [SF(u, v, h) for u in uu]
        rings.append([V(0, U(half[0]).y, half[0].z)] + half + [V(0, U(half[-1]).y, half[-1].z)] + [Vector((-p.x, p.y, p.z)) for p in reversed(half)])
    bot = [Vector((p.x * .45, (p.y + .75) * .5 - .75, 3.93)) for p in rings[-1]]
    loft('inner', rings + [bot], K, 'body', bevel=0)
    # ---- 上面の重なる装甲 前/後 ----
    for tag, q in (('f', lambda u: u), ('r', lambda u: 2 - u)):
        shell(f'A{tag}', [q(u) for u in (.03, .30, .58, .80)], [.02, .04, .10, .16], [.26, .42, .52, .38], [.085, .110, .110, .090], W, thick=.10, edge=.12)
        shell(f'B{tag}', [q(u) for u in (.02, .28, .55, .80, .985)], [.12, .16, .22, .20, .10], [.50, .66, .82, .95, 1.03], [.045, .070, .070, .055, .045], W, thick=.065, edge=.15)
        shell(f'C{tag}', [q(u) for u in (.02, .28, .55, .78, .93)], [.42, .56, .72, .86, .96], [1.0, 1.0, 1.0, 1.0, 1.0], [.010, .022, .022, .015, .0], W, thick=.05, edge=.3)
        # 縁の下の面取り
        shell(f'E{tag}', [q(u) for u in (.02, .28, .55, .80, .93)], [1.02] * 5, [1.36, 1.24, 1.14, 1.08, 1.04] if tag == 'f' else [1.30, 1.17, 1.11, 1.07, 1.04], [.02, .040, .035, .02, .0], W, thick=.05, edge=.3)
        shell(f'H{tag}', [q(u) for u in (.10, .45, .78)], [1.38, 1.26, 1.16] if tag == 'f' else [1.33, 1.21, 1.14], [1.62, 1.46, 1.28], [.015, .02, .015], G, rows=2, thick=.05)
    # 腰の中央を覆う花弁
    shell('petal', [.72, .88, 1.0, 1.12, 1.28], [.14, .04, .0, .04, .14], [.40, .56, .66, .56, .40], [.12, .150, .155, .150, .12], W, thick=.10, edge=.12)
    # 側端の稜と、円盤へ降りる灰色の縁
    shell('rimL', [.84, 1.0, 1.16], [1.07, 1.03, 1.07], [1.10, 1.20, 1.10], [.02, .03, .02], G, rows=2, thick=.05)
    # 下部の帯装甲
    shell('strakeR', [1.96, 1.72, 1.48, 1.25], [1.42, 1.60, 1.70, 1.76], [1.62, 1.78, 1.88, 1.93], [.05, .075, .08, .06], W, rows=3, thick=.055, edge=.35)
    shell('strakeF', [.16, .32, .54, .80, 1.18], [1.80, 1.80, 1.80, 1.78, 1.76], [1.98, 1.97, 1.96, 1.95, 1.94], [.05, .07, .08, .08, .06], W, rows=3, thick=.055, edge=.35)
    loft('keel', [sring(V(0, f0, z), LAT, FWD, a, b, 14, 2.6) for z, f0, a, b in ((4.16, .74, .33, .56), (4.00, .74, .25, .46), (3.90, .74, .13, .30))], D, 'body', bevel=.012)

    # ---- 前後の艦首装甲 ----
    def prow(tag, P):
        vs = [V(*p) for p in P]; n = len(vs); M = {k: n + k for k in range(n)}
        vs += [Vector((-p.x, p.y, p.z)) for p in vs]
        # 0-3: 上面 / 4-9: 外周 / 10-13: 窓 / 14-15: 下面
        sidef = [(4, 5, 1, 0), (5, 6, 2, 1), (6, 7, 3, 2), (7, 11, 10, 3) if False else (7, 11, 3), (7, 8, 12, 11), (8, 9, 13, 12)]
        cen = [0, 1, 2, 3]; fs = list(sidef) + [tuple(M[k] for k in reversed(f)) for f in sidef]
        fs += [(a, b, M[b], M[a]) for a, b in zip(cen, cen[1:])]
        fs += [(13, 9, M[9], M[13])]
        o = (lambda c: V(U(c).x, (U(c).y - .5), U(c).z - 5.3)) if tag == 'f' else (lambda c: V(U(c).x, (U(c).y - .5), U(c).z - 5.3))
        add(f'prow{tag}', vs, fs, W, 'body', thick=.09, out=o, bevel=.014, limit=8)
        ff = 1 if tag == 'f' else -1
        # 窓: 上は中間灰、下は暗灰。少し沈めて溝を作る
        g = .955; c3, c11, c12, c13 = P[3], P[11], P[12], P[13]
        def ins(p, ref=(0, 0, 0)): return V(p[0] * g, p[1] - .035 * ff, p[2])
        a, b, c, d = ins(c3), ins(c11), ins(c12), ins(c13); m = lambda p: Vector((-p.x, p.y, p.z))
        a.z -= .012; d.z += .012
        add(f'winU{tag}', [a, b, m(b), m(a)], [(0, 1, 2, 3)], G, 'body', thick=.06, out=FWD * ff, bevel=.008)
        # 下窓はスリット口を開ける
        zt, zb = (5.17, 4.82) if tag == 'f' else (5.35, 5.02)
        def on(x, z):                                   # 下窓面上の点
            if z >= P[12][2]: t = (z - P[12][2]) / (P[11][2] - P[12][2]); return V(x, lerp(P[12][1], P[11][1], t) - .035 * ff, z)
            t = (z - P[13][2]) / (P[12][2] - P[13][2]); return V(x, lerp(P[13][1], P[12][1], t) - .035 * ff, z)
        xt, xb = (.085, .185) if tag == 'f' else (.185, .185)
        h = [on(xt, zt), on(xb, zb)]
        if tag == 'f': pts = [b, c, d, h[0], h[1]]; fl = [(0, 1, 4, 3), (1, 2, 4)]
        else: pts = [b, c, d, h[0], h[1]]; fl = [(0, 1, 3), (1, 4, 3), (1, 2, 4)]
        N = len(pts); allp = pts + [m(p) for p in pts]; fl2 = fl + [tuple(k + N for k in reversed(q)) for q in fl]
        fl2 += [(0, 3, 3 + N, N), (2, 2 + N, 4 + N, 4)]
        add(f'winL{tag}', allp, fl2, D, 'body', thick=.07, out=FWD * ff, bevel=.007, limit=50)
        dp = .16 * ff; back = lambda p: p - V(0, dp, 0)
        i1, i2 = h; cav = [i1, i2, m(i2), m(i1)]; cb = [back(p) for p in cav]
        add(f'slit{tag}', cav + cb, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], K, 'body', bevel=0)
        q0, q1 = (.42, .95) if tag == 'f' else (.30, .85)
        lip = [i1.lerp(i2, q0), i1.lerp(i2, q1)]; lip = [lip[0] - V(0, dp * .55, 0), lip[1] - V(0, dp * .15, 0)]
        for p in lip: p.x *= .90
        add(f'slitlip{tag}', [lip[0], lip[1], m(lip[1]), m(lip[0])], [(0, 1, 2, 3)], G, 'body', thick=.03, out=FWD * ff, bevel=.006)
    F = [(.14, .72, 6.38), (.155, 1.20, 6.26), (.17, 1.56, 6.11), (.19, 2.24, 5.93),
         (.20, .70, 6.32), (.30, 1.28, 6.06), (.38, 1.66, 5.90), (.46, 2.02, 5.70), (.615, 1.52, 5.13), (.21, 1.76, 4.45),
         (0, 0, 0), (.285, 2.65, 5.63), (.385, 1.94, 5.10), (.21, 1.93, 4.74)]
    R = [(.14, -.25, 6.38), (.155, -.50, 6.24), (.17, -.70, 6.11), (.19, -.92, 5.97),
         (.20, -.23, 6.32), (.30, -.44, 6.06), (.38, -.60, 5.90), (.46, -.78, 5.70), (.600, -.36, 5.15), (.21, -.06, 4.47),
         (0, 0, 0), (.285, -1.15, 5.60), (.385, -.58, 5.10), (.21, -.27, 4.76)]
    prow('f', F); prow('r', R)
    # 艦首の裏を埋める芯
    prism('fillF', [(1.2, 5.25), (1.62, 5.25), (1.66, 4.95), (1.70, 4.62), (1.60, 4.46), (1.2, 4.40)], V(0, 0, 0), FWD, UP, LAT, .20, K, 'body', bevel=.02)
    prism('fillR', [(.4, 5.25), (-.30, 5.25), (-.20, 4.95), (-.03, 4.64), (.12, 4.47), (.4, 4.40)], V(0, 0, 0), FWD, UP, LAT, .20, K, 'body', bevel=.02)
    for tag, f0, f1, s in (('f', 1.74, 1.42, 1), ('r', -.04, .16, -1)):
        c = [V(.20, f0, 4.435), V(.12, f1, 4.27)]; c2 = [V(.30, f0 - .25 * s, 4.50), V(.17, f1 - .2 * s, 4.32)]
        vs = [c[0], c[1], c2[1], c2[0]]; vs += [Vector((-p.x, p.y, p.z)) for p in vs]
        add(f'chin{tag}', vs, [(0, 1, 5, 4), (0, 3, 2, 1), (4, 5, 6, 7)], G, 'body', thick=.06, out=lambda q, s=s: V(U(q).x, s, -.8), bevel=.010)
    # 腰前後のキャップ
    for tag, f0, s in (('f', .66, 1), ('r', -.22, -1)):
        vs = [V(x, f0 + s * df, z) for x, df, z in ((.10, -.06, 6.52), (-.10, -.06, 6.52), (-.185, .08, 6.38), (.185, .08, 6.38), (.10, -.16, 6.52), (-.10, -.16, 6.52), (-.185, -.14, 6.36), (.185, -.14, 6.36))]
        add(f'cap{tag}', vs, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], G, 'body', bevel=.014)

def hubprof(r, h):
    p = [(0, h - .030), (r * .50, h - .030), (r * .54, h - .055), (r * .62, h - .055), (r * .66, h - .004), (r * .72, h), (r * .88, h - .012), (r * .97, h - .055), (r, h - .10)]
    return p

def discs():
    c, a = J['wheel'], WAX; r = .505
    # 固定側ハウジング
    lathe('wheelhouse', c - a * .16, a, [(0, -.30), (r * .86, -.30), (r * .98, -.10), (r * 1.03, .02), (r * 1.03, .10), (r * .99, .13), (r * .93, .13), (r * .90, .06), (0, .06)], D, 'body', 'L', n=40, bevel=0)
    # 回転側
    lathe('wheel', c, a, [(0, -.10), (r * .89, -.10), (r * .89, .02), (r * .86, .055), (r * .79, .055), (r * .765, .025), (r * .72, .025), (r * .70, .045), (0, .045)], D, 'wheel_L', 'L', n=40, bevel=0)
    lathe('wheelring', c + a * .036, a, [(r * .70, -.02), (r * .70, .020), (r * .675, .026), (r * .655, .020), (r * .655, -.02)], G, 'wheel_L', 'L', n=40, bevel=0)
    _, x, y = basis(a)
    for k, ang in enumerate((118, 298)):
        t = math.radians(ang); u = x * math.cos(t) + y * math.sin(t); w = a.cross(u)
        prism(f'wmark{k}', [(.18, -.018), (.325, -.040), (.325, .040), (.18, .018)], c + a * .052, u, w, a, .016, K, 'wheel_L', 'L', bevel=.006)
    # 前下の補助ハブ
    c2 = V(.57, 1.47, 4.62); a2 = V(.97, .16, -.18).normalized()
    lathe('aux', c2, a2, [(0, -.22), (.165, -.16)] + list(reversed(hubprof(.195, .10))), D, 'body', 'L', n=28)
    for k in range(3):
        _, x, y = basis(a2); t = math.radians(90 + 120 * k); cyl(f'auxb{k}', c2 + a2 * .072 + (x * math.cos(t) + y * math.sin(t)) * .078, a2, .012, .008, K, 'body', 'L', n=8, bev=.003)
    # 後方の側面円筒(手の後ろに見える機構)
    c3 = V(.80, .13, 5.28); a3 = V(.18, 1, 0).normalized()
    lathe('rearcyl', c3, a3, [(0, -.30), (.10, -.30), (.165, -.25), (.205, -.16), (.205, -.06), (.190, -.05), (.190, -.02), (.215, -.01), (.215, .16), (0, .16)], D, 'body', 'L', n=22)

def side_leg():
    H, E = J['sleg'], J['sleg_end']; a = SAX; d = (E - H).normalized(); L = (E - H).length; w = a.cross(d).normalized()
    if w.z < 0: w = -w                                  # w: 刃の上(外)側
    cyl('slegstub', H - V(.17, .16, -.03), (H - V(.4, .5, 4.6)).normalized(), .13, .18, D, 'body', 'L', n=16)
    prof = hubprof(.250, .150); prof = [(r, -h) for r, h in prof] + list(reversed(prof))
    lathe('sleghub', H, a, prof, D, 'leg_side_L', 'L', n=30)
    for s in (1, -1):
        for k in range(3):
            _, x, y = basis(a); t = math.radians(90 + 120 * k); cyl(f'slb{s}{k}', H + a * s * .122 + (x * math.cos(t) + y * math.sin(t)) * .092, a, .013, .008, K, 'leg_side_L', 'L', n=8, bev=.003)
    # 刃: 断面は稜線つきの菱形
    def ring(t, up, dn, th):
        c = H + d * (t * L); return [c + w * up, c + w * (up * .35) + a * th, c - w * dn + a * th * .45, c - w * dn - a * th * .45, c + w * (up * .35) - a * th]
    def slant(r, k):                                     # 切り口を斜めに
        return [p + d * (k * (p - H).dot(w)) for p in r]
    loft('sleg_w', [ring(.09, .11, .11, .075), ring(.16, .165, .135, .090), slant(ring(.62, .110, .095, .066), .9)], W, 'leg_side_L', 'L', bevel=.010, limit=20)
    loft('sleg_t', [slant(ring(.632, .109, .094, .064), .9), slant(ring(.80, .078, .066, .048), .4), ring(.95, .036, .032, .026), ring(.99, .018, .016, .014)], D, 'leg_side_L', 'L', bevel=.008, limit=20)
    prism('slegfin', [(-.06, 0), (-.045, .026), (.05, .026), (.065, 0)], H + d * (.40 * L) + w * .132, d, w, a, .024, G, 'leg_side_L', 'L', bevel=.006)

def main_leg():
    H = J['leg']; px = lambda x, y: ((x - 727) / 100, (937 - y) / 100)
    # 取付ブラケット
    prism('mount', [px(712, 470), (px(742, 470)), px(760, 495), px(756, 530), px(730, 535), px(708, 505)], V(0, 0, 0), FWD, UP, LAT, .17, D, 'body', bevel=.02)
    for s in (1,):
        prism('clevis', [px(706, 482), px(735, 474), px(764, 510), px(764, 535), px(742, 552), px(716, 540), px(706, 515)], V(.162, 0, 0), FWD, UP, LAT, .046, D, 'body', 'L', bevel=.018)
    pr = [(0, .075), (.13, .075), (.14, .050), (.165, .050), (.175, .10), (.195, .105), (.232, .095), (.258, .055), (.262, 0), (.258, -.06), (0, -.06)]
    lathe('leghub', H + V(.205, 0, 0), LAT, list(reversed(pr)), D, 'leg_main', 'L', n=32)
    for k in range(3):
        t = math.radians(60 + 120 * k); cyl(f'lhb{k}', H + V(.285, math.cos(t) * .105, math.sin(t) * .105), LAT, .014, .010, K, 'leg_main', 'L', n=8, bev=.003)
    cyl('legaxle', H, LAT, .13, .21, G, 'leg_main', n=20)
    # 刃の厚み: 上.115 → 先端.03
    def th(a, b): return interp(b, [0, .2, 1.17, 3.8, 4.2], [.028, .058, .082, .098, .100])
    k = dict(bone='leg_main')
    def P(name, pts, mat, d=0, **kw): prism(name, [px(*p) for p in pts], V(0, 0, 0), FWD, UP, LAT, lambda a, b: th(a, b) + d, mat, 'leg_main', **kw)
    P('legcore', [(676, 548), (704, 524), (738, 540), (746, 575), (684, 690), (603, 843), (560, 930), (545, 932), (540, 902), (577, 803), (640, 650)], K, -.022, bevel=.006)
    P('leg_w1', [(672, 543), (699, 519), (712, 521), (716, 536), (657, 641), (690, 693), (604.5, 843), (574, 799), (596, 747), (624, 677), (643, 706), (656, 682), (638, 649)], W, 0, bevel=.012)
    P('leg_g1', [(718, 539), (741, 548), (751, 562), (750, 575), (691, 689), (660, 641)], G, -.006, bevel=.012)
    P('leg_g2', [(637, 652), (653.5, 682), (643, 702), (625, 674)], G, -.006, bevel=.010)
    P('leg_t', [(573, 802.5), (603, 846), (562, 931), (556, 936), (542, 937), (534, 903), (548, 866)], D, 0, bevel=.012)
    # 前縁の刃
    P('leg_edge', [(746, 580), (754, 568), (756, 580), (610, 847), (602, 843)], W, -.010, bevel=.012)
    P('leg_edgeT', [(601, 846), (609, 850), (566, 932), (558, 935)], D, -.006, bevel=.010)
    tube('leghook', [V(.094, -.66, 3.03), V(.104, -.70, 3.04), V(.104, -.715, 3.00), V(.096, -.69, 2.975)], .014, D, 'leg_main', 'L', n=6, m=8)
    cyl('leghookb', V(.098, -.70, 3.005), LAT, .018, .012, K, 'leg_main', 'L', n=8, bev=.003)

def build_all():
    lib.PARTS.clear()
    torso(); chest(); neck_head(); arm(); hand(); body(); discs(); side_leg(); main_leg()
    return lib.PARTS
