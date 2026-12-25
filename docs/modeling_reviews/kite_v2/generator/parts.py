"""KITE(人型⇔飛行)の部品。数値は原画の採寸(px)。各節の原点=関節位置。左側だけ作り、右は鏡映。"""
from meshkit import *

NODES = {}   # name -> dict(parent, pos(親ローカル), rot(3x3), part)
def node(name, parent, world, part=None, rot=None, wrot=None):
    NODES[name] = dict(parent=parent, world=V(world), rot=(wrot or M.Identity(3)).copy(), part=part)
    return NODES[name]


def shrink(r, a, k=.25):
    c = sum(r, V()) / len(r); return [q + (c - q).normalized() * min(a, (c - q).length * k) for q in r]
def mir(p, fn):                          # 左右に同じ物を作る
    for sg in (1, -1): fn(lambda l, s, z: W(sg * l, s, z), sg)

# ============================================================ 胸の凧型装甲(中央)。前板=目を隠すバイザー
SH = W(0, 105, 520)
def shell():
    p = Part('Shell', SH)
    def side(f, sg):
        # 前板: くちばしの先から前縁に沿って翼へ続く
        p.net([[f(.2, .4, 507.2), f(1.2, 1.4, 507.1), f(2.2, 2.5, 507)], [f(0, 28, 516), f(12, 29, 514), f(26.8, 30, 510.4)], [f(0, 56, 530), f(24, 58, 523), f(53, 59.5, 513.6)], [f(0, 84, 536), f(31, 78, 530), f(64, 72, 515)], [f(0, 92, 536), f(34, 88, 531), f(52, 91, 526)]], th=4.5, dirv=(0, 0, 1))
        # 後ろ板: 通気口の後ろから尾根へ
        p.net([[f(27, 176, 530), f(46, 178, 529), f(74, 183, 528)], [f(28, 191, 525), f(47, 197, 524), f(75.5, 188, 522)]], th=3, dirv=(0, 0, 1))
        # 通気口: 中央が高い屋根形の床に羽板
        fl = [(76, 526), (100, 536), (122, 546.5), (142, 554), (162, 545), (181, 526)]; fz = lambda s: poly(s, fl)
        eo = lambda s: poly(s, [(76, 50), (91, 52), (134, 68), (184, 74)]); p.net([[f(27, s, z) for s, z in fl], [f(eo(s), s + 4, z) for s, z in fl]], 'Frame', th=3, dirv=(0, 0, 1), bevel=0)
        for k in range(9):
            a = 80 + k * 10.6; b = a + 15; h = 6.5
            if b > 181: break
            p.loft([[f(30, a, fz(a) - 2), f(30, a + 1.5, fz(a) + h), f(30, a + 5, fz(a) + h), f(30, a + 6, fz(a) - 2)], [f(eo(b) - 1, b, fz(b) - 2), f(eo(b) - 1, b + 1.5, fz(b) + h), f(eo(b) - 1, b + 5, fz(b) + h), f(eo(b) - 1, b + 6, fz(b) - 2)]], 'FrameMid')
    mir(p, side)
    # バイザーの下面(暗い庇)。目の上半分を隠す
    p.loft([[W(-w, s, z - 3), W(w, s, z - 3), W(w, s, z), W(-w, s, z)] for s, w, z in ((22, 17, 508.5), (46, 38, 510.5), (70, 56, 511))], 'Frame')
    # くちばしの下の竜骨。中央が目の上辺へ下がる
    p.loft([[W(-w, s, z), W(0, s, k), W(w, s, z), W(w, s, z + 1.2), W(0, s, z + 1.8), W(-w, s, z + 1.2)] for s, w, z, k in ((1.8, 1.2, 506.2, 505.9), (15, 11.5, 506.2, 501), (18, 14, 506.8, 503.2), (27, 22, 507.8, 507))], 'ArmorShade')
    ceil = [(66, 50, 510, 3), (100, 58, 523, 4), (128, 62, 531, 4), (182, 62, 516, 4)]
    p.loft([[W(-w, s, z), W(w, s, z), W(w, s, z + t), W(-w, s, z + t)] for s, w, z, t in ceil], 'Frame')
    for sg in (1, -1):
        for s, z in ((104, 519), (134, 527), (160, 520)): p.box(W(sg * 30, s, z), (40, 7, 6), 'FrameMid')
    return p
node('Shell', 'Body', SH, shell())

# 頭上の細い盛り上がり。飛行時は前を持ち上げて平たくなる
HO = W(0, 100, 560)
def hood():
    p = Part('Hood', HO)
    R_ = [[(0, 1, 508.4), (.5, 1.4, 508.3), (1, 1.8, 508.1), (1.4, 2.2, 507.8), (1.8, 2.6, 507.3)],
          [(0, 30, 529), (2.6, 30, 528.6), (6, 30, 526), (9, 30, 520), (11, 30, 513)],
          [(0, 60, 552), (6, 60, 551.4), (11.5, 60, 546), (18, 60, 535), (21, 61, 520)],
          [(0, 84, 571.5), (10, 84, 571), (17.6, 84, 562.5), (28, 85, 547), (27.5, 85, 526)],
          [(0, 112, 575), (11, 112, 575), (18.5, 112, 566), (33, 112, 547), (30, 112, 530)],
          [(0, 150, 575.5), (11, 150, 575.5), (19, 150, 566), (33.5, 150, 547), (31, 150, 532)],
          [(0, 181, 573), (11, 181, 573), (20, 182, 564), (34.5, 184, 546), (32, 184, 522)],
          [(0, 203, 557.5), (11, 203, 557.5), (22, 201, 553), (35, 198, 543), (33, 197, 520)]]
    p.net([half([W(*c) for c in r]) for r in R_], th=4.5, dirv=(0, 0, 1))
    e = lambda k, d: half([W(l * k, s - d, 532 + (z - 532) * k) for l, s, z in ((0, 203, 555), (11, 203, 555), (21, 201, 551), (33, 198, 542), (31, 197, 521))])
    p.loft([e(.95, 12), e(.95, 5), e(.6, 3), e(.55, 7)], 'Frame', mats=['Frame', 'FrameMid', 'Frame'])
    for sg in (1, -1): p.seam([W(sg * l, 0, z) for l, z in ((0, 560.5), (9, 559), (20, 553), (31, 542))], (0, 1, 0))
    return p
node('Hood', 'Shell', HO, hood())

# 通気口を渡る白い板(人型だけ)
VB = W(48, 108, 548)
def ventbar():
    p = Part('VentBar_L', VB)
    p.loft([[W(l, s0, z0), W(l, s1, z0), W(l, s1 - 1, z1), W(l, s0 + 1, z1)] for l, s0, s1, z0, z1 in ((28, 95, 106, 540.5, 551), (46, 101, 112, 543, 554), (62.5, 111, 123, 546.5, 557))], 'Armor')
    return p
node('VentBar_L', 'Shell', VB, ventbar())

# ============================================================ 主翼(中央の稜線が最も高い屋根形の断面)
def R(l): return poly(l, [(60, 172), (76, 184), (198, 262), (296, 331)])
def zL(l): return poly(l, [(0, 507), (56, 514), (122, 522.5), (168, 529), (296, 552)])           # 前縁の稜
def zE(l): return poly(l, [(60, 522), (76, 522.5), (130, 527), (165, 531), (245, 543), (296, 552)])  # 後縁の稜
def zT(l): return poly(l, [(56, 556), (69, 562), (130, 558), (167, 555.5), (240, 553.5), (296, 553)])  # 中央の稜線
def bay(p, L, S_, skin=4.):
    """翼の裏に、変形時に円盤を納める格納庫を彫る。天井は上面の裏に沿う"""
    import bmesh; from mathutils.bvhtree import BVHTree
    bm = p.bm; bm.normal_update(); top = BVHTree.FromBMesh(bm); lo = lambda f: f.normal.z < -.5
    a, b = W(L[0], S_[0], 0) - p.o, W(L[1], S_[1], 0) - p.o
    for co, no in ((a, (1, 0, 0)), (b, (1, 0, 0)), (a, (0, 1, 0)), (b, (0, 1, 0))):
        fs = [f for f in bm.faces if lo(f) and f.calc_center_median().x < 130 - p.o.x + 40]; g = list({x for f in fs for x in (*f.verts, *f.edges, f)})
        bmesh.ops.bisect_plane(bm, geom=g, plane_co=co, plane_no=no, dist=.01)
    bm.normal_update(); fs = [f for f in bm.faces if lo(f) and a.x < f.calc_center_median().x < b.x and a.y < f.calc_center_median().y < b.y]
    r = bmesh.ops.extrude_face_region(bm, geom=fs); vs = [v for v in r['geom'] if isinstance(v, bmesh.types.BMVert)]; nf = [f for f in r['geom'] if isinstance(f, bmesh.types.BMFace)]
    bmesh.ops.delete(bm, geom=[f for f in fs if f.is_valid], context='FACES_ONLY')
    for v in vs: h = top.ray_cast(v.co + V((0, 0, 200)), V((0, 0, -1))); v.co.z = h[0].z - skin
    m = MATS.index('Frame')
    for f in nf: f.material_index = m
    for v in vs:
        for f in v.link_faces: f.material_index = m
    bm.normal_update()
def wing():
    p = Part('Wing_L', W(62, 120, 530))
    def ring(la, lb, lm=None, cut=False):
        s0, z0, sr, zr = 1.12 * la, zL(la), R(lb), zE(lb)
        d = poly(la, [(56, 26), (72, 28), (100, 27), (126, 22), (168, 18), (228, 11), (296, 1)]); e = poly(lb, [(76, 11), (132, 17), (165, 10), (296, 1)]); k = poly(la, [(0, 1), (120, .9), (220, .55), (296, .05)])
        lm = lm if lm is not None else lerp(la, lb, .5); t = (lm - la) / (lb - la) if lb > la else .5; sm = lerp(s0, sr, .52)
        if cut: d = 5
        lq = lerp(la, lm, .55)
        return [W(la, s0, z0), W(lq, lerp(s0, sm, .5), lerp(z0, zT(lm), .58)), W(lm, sm, zT(lm)), W(lb, sr, zr), W(lb - 1.5 * k, sr - 3.5 * k, zr - e), W(lerp(la, lb, .5), lerp(s0, sr, .5), min(z0 - d * .55, zr - e) + 2 * k), W(la + 4 * k, s0 + 13 * k, z0 - d)]
    root = [W(64, 72.5, 515), W(52.5, 91, 526), W(69, 134, 560), W(76, 184, 527), W(75, 182, 515), W(66, 130, 500), W(60, 86, 488)]
    root2 = [W(65.2, 73.5, 515.2), W(54, 91.5, 527), W(70.4, 134, 561.5), W(77.4, 184.8, 527), W(76.4, 182.6, 514), W(67.5, 130, 498), W(61.5, 86.5, 487.5)]
    rings, mats = [root2], []
    def add(r, m=None): rings.append(r); mats.append(m)
    add(ring(80, 90, 82)); add(ring(122, 137, 104)); add(ring(158, 196, 164)); add(ring(160, 200, 168)); add(ring(160, 200, 168, True), 'cut'); add(ring(207, 243, 214, True), 'slot'); add(ring(207, 243, 214), 'cut')
    add(ring(228, 256, 230)); add(ring(262, 279, 266)); add([(q - W(296, 331, 552.5)) * .1 + W(296, 331, 552.5) for q in ring(262, 279, 266)])
    for i, m in enumerate(mats):         # 下面はやや暗い装甲色
        lo = {None: ['Armor', 'ArmorShade', 'ArmorShade', 'Armor'], 'cut': ['Frame'] * 4, 'slot': ['Armor', 'Frame', 'Frame', 'Armor']}.get(m)
        if lo: mats[i] = ['Armor'] * 3 + lo
    p.loft(rings, 'Armor', mats=mats, caps=('ArmorShade', 'Armor'))
    bay(p, (73, 115), (127, 178))
    rl = [(116, 146, 500, 14), (134, 178, 501, 14), (158, 222, 507, 13)]; d_ = V((42, 76, 0)).normalized(); e_ = V((d_.y, -d_.x, 0))
    for sg in (1, -1): p.loft([[W(x, y, z) + e_ * (sg * 7 + a) + V((0, 0, b)) for a, b in ((-2, 0), (2, 0), (2, h), (-2, h))] for x, y, z, h in rl], 'FrameMid')      # 腕を後ろへ送るレール
    # 折り畳み軸の受けと、前縁の切り欠きの中の骨組み
    p.loft([[W(100, s, z - 6), W(140, s, z - 6), W(140, s, z), W(100, s, z)] for s, z in ((180, 512), (206, 514))], 'Frame')
    p.loft([[W(118, s, z - 12), W(122, s, z - 12), W(122, s, z), W(118, s, z)] for s, z in ((180, 509), (202, 510))], 'FrameMid')
    for a, b, q in ((161, 176, 0), (177, 190, 3), (191, 206.4, 0)):
        p.loft([[W(l, 1.12 * l + 8 + q, zL(l) - 15 + q), W(l, 1.12 * l + 32, zL(l) - 15), W(l, 1.12 * l + 32, zL(l) - 3), W(l, 1.12 * l + 6 + q, zL(l) - 3)] for l in (a, b)], 'Frame' if q else 'FrameMid')
    # 原画の継ぎ目
    for q in ([W(121.5, 137.5, 560), W(106, 134, 560), W(74, 116, 560)], [W(106, 134, 560), W(131, 160, 560), W(143, 182, 560), W(163, 206, 560), W(181, 228, 560), W(197, 257, 560)], [W(222, 250, 560), W(214, 255, 560), W(210, 266, 560)]): p.seam(q, (0, 0, -1))
    p.seam([W(121.5, 100, 521), W(101, 100, 503)], (0, 1, 0))
    return p
node('Wing_L', 'Shell', W(62, 120, 530), wing())

# 前縁灯: 人型時は翼の中、飛行時に切り欠きへ出る
WL = W(184, 1.12 * 184 + 4, 520)
def winglight():
    p = Part('WingLight_L', WL)
    p.loft([[W(l, 1.12 * l + a, zL(l) - b) for a, b in ((1.6, 11.5), (1.2, 7.2), (8, 7.2), (8, 11.5))] for l in (170, 198)], 'Photon')
    return p
node('WingLight_L', 'Wing_L', WL, winglight())


# 折り畳み軸の円盤: 後ろ翼の両脇に二枚
DR = W(120, 189, 501)
def drum():
    p = Part('Drum_L', DR)
    F, G = 'Frame', 'FrameMid'
    for sg in (1, -1):
        p.cyl(DR + V((sg * 12, 0, 0)), (sg, 0, 0), 21, 5.5, F, 20, [(-1, .86, G), (-1, .97, F), (-.75, 1, F), (.55, 1, F), (.8, .96, F), (.8, .84, G), (.5, .78, F), (.5, .5, F), (.95, .44, G), (.95, .2, G), (1.15, .14, F)])
    p.cyl(DR, (1, 0, 0), 13, 8, F, 14, [(-1, 1, G), (-.35, 1, G), (-.3, .86, F), (.3, .86, F), (.35, 1, G), (1, 1, G)])
    return p
node('Drum_L', 'Wing_L', DR, drum())

# 後ろ翼: 飛行時は主翼後縁、人型時は背中に垂れる
HF = W(80, 240, 521)
def flap():
    p = Part('Flap_L', HF)
    ks = [(80, 186, 104, 236, 80, 291), (124, 215, 138, 252, 128, 294), (160, 239, 169, 264, 164, 296), (204, 268, 206, 281, 205, 299), (243, 296, 243.5, 302, 244, 310), (285, 325.5, 285.2, 326, 285.4, 327)]
    def ring(k):
        lf, sf, lm, sm, lr, sr = k; q = poly(lf, [(80, 1), (204, .75), (285, .1)]); zt = zE(lf)
        g = poly(lf, [(80, .34), (165, .4), (204, .7), (243, .8)]); l2, s2 = lerp(lf, lm, g), lerp(sf, sm, g)
        return [W(lf, sf, zt), W(l2, s2, zt + 1.6 * q), W(lm, sm, zt + 1.2 * q), W(lr, sr, zt - 4 * q), W(lr, sr - .4, zt - 5.6 * q), W(lm, sm, zt - 10 * q), W(lf, sf, zt - 9 * q)]
    mid = lambda a, b, t: tuple(lerp(x, y, t) for x, y in zip(a, b))
    rings, mats = [ring(ks[0])], []
    def add(r, m=None): rings.append(r); mats.append(m)
    add(ring(ks[1])); add(ring(ks[2])); add(ring(ks[3])); i = len(rings) - 1; add(ring(ks[4])); add(ring(ks[5]))
    f = p.loft(rings, 'Armor', mats=mats, caps=('Frame', 'Armor'))
    p.recess([f[i, 0]], .9, 2, 'Frame', light=1.4)
    p.loft([[W(l, a, 514.5), W(l, b, 513), W(l, b, 516.5), W(l, (a + b) / 2, 520), W(l, a, 519)] for l, a, b in ((83, 201, 276), (93, 214, 262), (107, 236, 241))], 'Frame', mats=['FrameMid', 'Frame'])      # 切り欠きの奥の骨組み
    for q in ([W(103.5, 236.5, 560), W(91, 268, 560), W(113, 292.6, 560)], [W(103.5, 236.5, 560), W(137, 259, 560), W(178, 290, 560), W(206, 298.8, 560)]): p.seam(q, (0, 0, -1))
    return p
node('Flap_L', 'Wing_L', HF, flap())
# ============================================================ 機首コーン(人型時は背骨の尾)
HN = W(0, 103, 556)
def nose():
    p = Part('Nose', HN)
    zt = lambda s: 514 + .293 * (s + 82)
    def ring(s, w, t):
        a, b = zt(s), zt(s) - t; m = lerp(b, a, .42)
        h = [(0, a), (.34 * w, a - min(1.2, .12 * t)), (.8 * w, lerp(m, a, .5)), (w, m), (.62 * w, lerp(b, m, .3)), (.3 * w, b + min(.8, .08 * t)), (0, b)]
        return [W(x, s, z) for x, z in h] + [W(-x, s, z) for x, z in h[-2:0:-1]]
    st = [(107, 30, 15), (96, 32.5, 19), (75, 32, 21), (38, 28, 21), (20, 23.5, 19.5), (-44, 10, 11), (-82, .6, 1.2)]
    rings, mats = [ring(*st[0])], []
    for i, k in enumerate(st[1:], 1):
        rings.append(ring(*k)); mats.append(None)
    p.loft(rings, 'Armor', mats=mats, caps=('Frame', 'Armor'))
    for sg in (1, -1): p.seam([W(sg * l, s, 560) for l, s in ((7.5, -22), (11, 10), (15.5, 42), (21, 84))], (0, 0, -1))
    return p
node('Nose', 'Shell', HN, nose())

# 背骨アーム: 根元は胸装甲の後ろ下、先は腰の付け根。人型では胸と腹の背中の溝に納まり、変形では後ろへ振り上げて腰を機体の後ろへ送る
TB = W(0, 145, 512); TJ = W(0, 100, 418); LB = (TJ - TB).length
def boom():
    p = Part('TailBoom', TB)
    r = lambda y, w, zt, zb: [TB + V(q) for q in ((-w, y, zb), (w, y, zb), (w * 1.1, y, (zt + zb) / 2), (w * .7, y, zt), (-w * .7, y, zt), (-w * 1.1, y, (zt + zb) / 2))]
    p.loft([r(6, 7, 8, -8), r(24, 7.6, 8.6, -9), r(26, 6.2, 6.8, -7), r(48, 7.6, 8.4, -9), r(50, 6.2, 6.6, -7), r(72, 7.4, 8.2, -8.6), r(74, 6, 6.4, -6.8), r(LB - 6, 6.6, 7.4, -7.6)], 'Frame', mats=['FrameMid', 'Frame'] * 3 + ['FrameMid'])
    p.cyl(TB, (1, 0, 0), 9.5, 8.5, 'FrameMid', 12); p.cyl(TB + V((0, LB, 0)), (1, 0, 0), 9.5, 8.5, 'FrameMid', 12)
    return p
node('TailBoom', 'Shell', TB, boom())

# 後ろ下の装甲: 尾根から下前へ折れる面。飛行時は跳ね上げて脚の通り道を空ける
HP = W(50, 197, 521)
def rearpanel():
    p = Part('RearPanel_L', HP)
    p.net([[W(20, 188, 524), W(48, 197, 523), W(75.5, 188, 521.5), W(84, 187, 521)], [W(22, 186, 506), W(47, 192, 508), W(75, 184, 511), W(87, 183, 513)], [W(24, 182, 485), W(46, 184, 495), W(71, 178, 504), W(84, 178, 511)]], th=4, dirv=(0, 1, 0))
    p.seam([W(67, 100, 519), W(48, 100, 500)], (0, -1, 0))
    return p
node('RearPanel_L', 'Shell', HP, rearpanel())

# ============================================================ 襟: 翼の前縁の面がそのまま胸のV字へ流れ込む
CO = W(0, 84, 510)
def collar():
    p = Part('Collar', CO)
    I = [(0, 43.5, 471), (8, 45.5, 476.5), (11.5, 48, 483), (25, 56, 491), (49, 71, 511), (63, 74.5, 514)]
    M_ = [(0, 41, 465.5), (9, 44, 470.5), (15, 48.5, 477.5), (28, 57.5, 486), (49, 73, 503), (62.5, 77.5, 505)]
    L = [(0, 52, 446), (9.5, 57, 456.5), (18, 62, 468), (30, 69.5, 476.5), (44, 78.5, 484), (61, 86.5, 487.5)]
    p.net([half([W(*c) for c in r]) for r in (I, M_, L)], th=5.5, dirv=(0, -1, -.3))
    return p
node('Collar', 'Shell', CO, collar())

# ============================================================ 頭: ひし形の目。上半分はバイザー(前板)に隠れ、正面では逆三角形に見える
HD = W(0, 62, 500)
def head():
    p = Part('Head', HD)
    r = lambda pts: [W(*q) for q in pts] + [W(-a, b, c) for a, b, c in pts[::-1] if a > .01]
    p.loft([r([(0, 27, 510), (16, 46, 510), (30, 66, 510), (0.02, 70, 510)]), r([(0, 18.5, 503), (18.5, 43.5, 504), (31, 66, 502), (0.02, 70, 502)]), r([(0, 31, 489), (15, 48, 493), (27, 67, 490), (0.02, 71, 490)]), r([(0, 39, 479.5), (8, 48, 485), (16, 67, 481), (0.02, 71, 481)])], 'Frame')
    p.loft([r([(0, 43, 483), (12, 52, 490), (21, 68, 490), (0.02, 74, 490)]), r([(0, 46, 471), (8, 53, 477), (15, 68, 474), (0.02, 74, 474)])], 'FrameMid')      # 顎の奥の段
    # 一つのひし形。横の対角線から下は顎へ向かって後退し、上は庇の中へ隠れる。暗い縁 → 青い縁 → 白い発光面
    n = V((0, -.77, -.64))
    for wd, h, y, m in ((20, 16.6, 0, 'FrameMid'), (17.6, 14.2, 1, 'Halo'), (15.8, 12.4, 1.8, 'Photon')):
        c = 504.6 + .64 * y; o = [W(0, 21, c + h * .5), W(wd, 16.5 + wd * 1.32, c), W(0, 16.5 + h * .85, c - h), W(-wd, 16.5 + wd * 1.32, c), W(0, 16.5, c)]; q = [k + n * y for k in o]
        for a, b, d in ((0, 1, 4), (4, 1, 2), (0, 4, 3), (4, 2, 3)): p.loft([[k - n * 2.4 for k in (q[a], q[b], q[d])], [q[a], q[b], q[d]]], m)
    p.cyl(W(0, 74, 500), (0, 0, 1), 11, 12, 'Frame', 10)
    return p
node('Head', 'Shell', HD, head())

# ============================================================ 胸の芯・腹・腰
def tring(z, w, s0, s1, v, g=None):
    d = s1 - s0
    if g is not None:                    # 背中の中央に、幅±10・奥行きgまでの溝
        h = [(0, s0, z - v), (.52 * w, s0 + .1 * d, z - .5 * v), (w, s0 + .36 * d, z), (w, s0 + .7 * d, z), (max(.6 * w, 10.6), s1, z - .2 * v), (10, s1 + .4, z - .2 * v), (10, g, z - .3 * v)]
        return [W(*q) for q in h] + [W(-a, b, c) for a, b, c in h[:0:-1]]
    h = [(0, s0, z - v), (.52 * w, s0 + .1 * d, z - .5 * v), (w, s0 + .36 * d, z), (w, s0 + .7 * d, z), (.6 * w, s1, z - .2 * v), (0, s1 + 2, z - .3 * v)]
    return [W(*q) for q in h] + [W(-a, b, c) for a, b, c in h[-2:0:-1]]
def groove(z): return 88 + (z - 398) * .47                  # 背骨アームの前縁に沿う溝の底
def tier(p, z0, z1, w0, w1, s0, s1, v, m='Frame'):
    p.loft([tring(z0, w0 - 3, s0 + 3, s1 - 3, v, groove(z0)), tring(z0 - 2, w0, s0, s1, v, groove(z0 - 2)), tring(z1 + 4, w1 + 1.5, s0 - 1.5, s1, v, groove(z1 + 4)), tring(z1, w1 - 2, s0 + 2, s1 - 2, v, groove(z1))], m, ngon=True)
TX = W(0, 100, 470)
def thorax():
    p = Part('Thorax', TX)
    p.loft([tring(510, 44, 76, 158, 2, groove(510) - 6), tring(502, 58, 72, 160, 4, groove(502) - 4), tring(488, 57, 68, 152, 9, groove(488)), tring(478, 50, 64, 146, 12, groove(478))], 'Frame', ngon=True)
    tier(p, 480, 466, 47, 40, 62, 140, 14, 'FrameMid'); tier(p, 468, 453, 37, 29, 64, 134, 15)
    for sg in (1, -1):                   # 脇へ流れる肋の装甲
        f = lambda l, s, z: W(sg * l, s, z)
        for a, b, z0, z1, o in ((58.5, 51, 497, 480, 0), (52, 42.5, 484, 468, 2), (43.5, 33, 471, 455, 4)):
            p.net([[f(a - 13, 71 - o, z0 - 7), f(a - .5, 90 - o, z0 - 1), f(a, 124 - o, z0)], [f(b - 14, 66 - o, z1 - 5), f(b + 1, 86 - o, z1), f(b + 1.5, 122 - o, z1 + 2)]], 'FrameMid', th=2.6, dirv=(sg, -.3, -.2), bevel=.6)
    return p
node('Thorax', 'Shell', TX, thorax())
W1 = W(0, 100, 450); W2 = W(0, 100, 424); PV = W(0, 102, 404)
def waist1():
    p = Part('Waist_A', W1); tier(p, 456, 438, 23, 18.5, 66, 126, 14, 'FrameMid'); tier(p, 441, 424, 19, 17, 67, 125, 14)
    for sg in (1, -1): p.cyl(W(sg * 17.5, 106, 438), (sg * -.12, 0, 1), 5, 14, 'FrameMid', 8)
    return p
def waist2():
    p = Part('Waist_B', W2); tier(p, 427, 412, 17, 18, 67, 126, 14, 'FrameMid'); tier(p, 415, 398, 18, 23, 66, 130, 13); return p
node('Waist_A', 'Thorax', W1, waist1()); node('Waist_B', 'Waist_A', W2, waist2())


def pelvis():
    p = Part('Pelvis', PV)
    p.loft([tring(410, 26, 68, 134, 8), tring(398, 34, 66, 138, 4), tring(380, 28, 68, 136, 2), tring(364, 15, 74, 130, 0), tring(352, 7, 82, 122, 0)], 'Frame')
    p.cyl(W(0, 102, 391), (1, 0, 0), 13, 34, 'FrameMid', 12)
    for a in (1, -1):                     # 前後の股間装甲: 上がV字に切れた盾形
        s = lambda k: k if a > 0 else 204 - k
        P = [half([W(0, s(52), 391), W(6, s(54), 397), W(11.5, s(60), 404)]), half([W(0, s(48), 382), W(10, s(52), 386), W(18.5, s(61), 389)]), half([W(0, s(49), 360), W(6, s(53), 360), W(10.5, s(58), 361)]), half([W(0, s(58), 329), W(1.2, s(58.4), 329.6), W(2.4, s(59.4), 330.6)])]
        p.net(P, th=5, dirv=(0, -a, 0))
    for sg in (1, -1):                    # 腰前後の斜め板
        f = lambda l, s, z: W(sg * l, s, z)
        p.net([[f(34, 76, 436), f(26, 66, 423), f(17.5, 61, 410)], [f(37, 76, 421), f(30, 66, 411), f(19, 60, 399)], [f(38, 78, 405), f(32, 69, 397), f(21.5, 63, 387)]], th=5, dirv=(sg * .3, -1, 0))
        p.net([[f(34, 134, 436), f(27, 140, 424), f(19, 143, 411)], [f(37, 135, 421), f(30, 142, 409), f(17, 146, 392)], [f(38, 134, 405), f(29, 139, 391), f(15, 143, 374)]], th=5, dirv=(sg * .3, 1, 0))
        p.cyl(f(34, 104, 424), (1, 0, 0), 6, 7, 'FrameMid', 10)
    return p
node('Pelvis', 'Waist_B', PV, pelvis())

SK = W(48, 104, 420)
def skirt():
    p = Part('Skirt_L', SK)
    T, B = W(45, 106, 437), W(108, 168, 326)
    P = [[T + V((-.6, -1.6, 0)), T + V((.3, 0, .4)), T + V((.4, 1.6, -.6))], [W(56, 84, 398), W(82, 112, 397), W(78, 152, 411)], [W(70, 100, 366), W(95, 140, 364), W(94, 167, 368)], [B + V((-.9, -1, 0)), B, B + V((.3, .6, .8))]]
    p.net(P, th=4.5, dirv=(1, -.35, .35), inner='ArmorShade')
    p.box(W(50, 116, 414), (14, 14, 12), 'FrameMid'); p.loft([[W(x, 116 + a, 414 + b) for a, b in ((-4, -4), (4, -4), (4, 4), (-4, 4))] for x in (20, 48)], 'Frame')
    return p
node('Skirt_L', 'Pelvis', SK, skirt())

# ============================================================ 肢: 原画の正面・側面から採った世界座標で書き、節の局所へ直す
HIP, ANK = W(40, 100, 395), W(114, 127, 48)
LEG = (ANK - HIP); LEGR = basis(LEG); LT, LS = 131.0, LEG.length - 131.0
KNEE = HIP + LEG.normalized() * LT
class Limb(Part):                         # (x, y, t) で書けるようにする
    def __init__(s, name): super().__init__(name, (0, 0, 0))
def T(x, y, t): return V((x, y, -t))
def loc(O, Rm):
    i = Rm.transposed(); return lambda q: i @ (W(*q) - O) if q else None
def crown(p, F, rows, skip=(), recess=(), th=4, mat='Armor', bevel=.9):
    P = [[F(q) for q in r] for r in rows]; zs = [q.z for r in P for q in r if q]
    return p.net(P, mat, th, True, skip, ref=(0, 0, sum(zs) / len(zs)), recess=recess, bevel=bevel)
def octa(x, y0, y1, t): return [T(*q) for q in ((x * .5, y0, t), (x, lerp(y0, y1, .3), t), (x, lerp(y0, y1, .7), t), (x * .5, y1, t), (-x * .5, y1, t), (-x, lerp(y0, y1, .7), t), (-x, lerp(y0, y1, .3), t), (-x * .5, y0, t))]
def oc2(x, t, h): return [T(x - 1.8, -h, t), T(x + 1.8, -h, t), T(x + 1.8, h, t), T(x - 1.8, h, t)]

def thigh():
    p = Limb('Thigh_L'); F = loc(HIP, LEGR); N = None
    # 列: 前稜 前外 外 後外 後 後内 内 内前 溝の内縁 溝の外縁
    rows = [[(49, 80, 396), (57, 85, 393), (66, 104, 386), (64, 126, 388), (46, 138, 392), N, N, N, N, (38, 82, 397)],
            [(58, 66, 365), (70, 74, 364), (78, 104, 366), (74, 134, 362), (50, 143, 360), N, N, N, N, (36.5, 70, 377)],
            [(63, 57, 342), (76, 67, 342), (83.5, 104, 343), (78, 137, 338), (54, 146, 334), (26, 133, 336), (15.5, 104, 337), (19, 84, 338), (29, 67, 340), (37, 61, 341)],
            [(67, 56, 321), (77.5, 67, 318), (82.5, 104, 320), (76, 132, 312), (61, 142, 314), (38, 132, 315), (19, 102, 322), (27, 78, 322), (46, 60.5, 326), (55.5, 57.5, 326)],
            [(72.5, 63, 298), (79.5, 74, 300), (81, 102, 296), (73, 126, 292), N, (46, 124, 296), (34, 102, 302), (38, 84, 300), (55, 66, 294), (63.5, 62, 297)],
            [(77.4, 72, 283), (78.6, 76, 281.5), (77, 98, 284), (71, 114, 284), N, (53, 112, 283), (45, 98, 281), (45, 86, 278.5), (51, 74, 286), N]]
    skip = [(i, j) for i in (0, 1) for j in (4, 5, 6, 7, 8)] + [(3, 4), (4, 3), (4, 4), (4, 8), (4, 9)]
    crown(p, F, rows, skip, recess=[([(2, 8), (3, 8)], .9, 4.2, 'Frame')])
    a, b = F((48.5, 61, 321)), F((58, 63.6, 302)); u = (F((52.5, 61, 321)) - a).normalized() * 1.7; n = F((48, 50, 321)) - a; n = (n - u.normalized() * n.dot(u.normalized())).normalized()
    w_ = (b - a).normalized()
    for k, o, h, m in ((1.75, .9, 0, 'Halo'), (1, 0, .35, 'Photon')): p.loft([[a - w_ * o - u * k - n * 3, a - w_ * o + u * k - n * 3, a - w_ * o + u * k + n * h, a - w_ * o - u * k + n * h], [b + w_ * o - u * k - n * 3, b + w_ * o + u * k - n * 3, b + w_ * o + u * k + n * h, b + w_ * o - u * k + n * h]], m)     # 腿の発光スリット
    p.loft([octa(12, -14, 14, -6), octa(22, -27, 24, 22), octa(24, -31, 30, 56), octa(18, -27, 25, 88), octa(11, -14, 14, 120)], 'Frame')
    p.loft([octa(15, -21, 18, 6), octa(21, -24, 25, 24), octa(23.5, -27, 27, 40)], 'FrameMid'); p.loft([octa(25, -30, 27, 44), octa(24.5, -31, 29, 56)], 'FrameMid')
    p.cyl(T(0, 0, 0), (1, 0, 0), 14, 16, 'FrameMid', 12)
    p.cyl(T(0, 0, LT), (1, 0, 0), 16.5, 8, 'FrameMid', 18, [(-1, .8, 'FrameMid'), (-.8, 1, 'FrameMid'), (-.3, 1, 'FrameMid'), (-.25, .94, 'Frame'), (.25, .94, 'Frame'), (.3, 1, 'FrameMid'), (.8, 1, 'FrameMid'), (1, .8, 'FrameMid')])
    for sg in (1, -1): p.loft([oc2(sg * 6, t, y) for t, y in ((96, 9), (131, 12))], 'Frame')
    p.seam([F((l, 100, z)) for l, z in ((41, 371), (51, 367), (58, 362), (71, 371))], LEGR.transposed() @ V((0, 1, 0)))      # 原画の継ぎ目
    return p
node('Thigh_L', 'Pelvis', HIP, thigh(), wrot=LEGR)

def shin():
    p = Limb('Shin_L'); F = loc(KNEE, LEGR); N = None; g = lambda r: [[F(q) if q else None for q in x] for x in r]; axis = lambda z: F((KNEE.x + (267 - z) * .213, 112, z))
    # 前板: 内後 内 溝 溝 内前 | 前稜 | 外前 溝 溝 外 外後 (上は膝の切っ先、下は足首のV字)
    A = [[(40, 139, 272), (47, 122, 264), (53, 108, 255), (60, 98, 247), (70, 82, 234), (80, 77, 224), (85, 91, 237), (86, 104, 253), (86.5, 114, 260), (87, 124, 266), (86.5, 139, 274)],
         [(38.5, 141, 253), (40, 132, 229), (45, 112, 228), (52, 98, 226), (66, 84, 222), (82, 75.5, 214), (98, 92, 228), (103.5, 106, 229), (105, 119, 229), (105.5, 133, 229), (102, 141, 253)],
         [N, (49, 113, 207), (54, 106, 206), (60, 99, 204), (68, 90, 203), (84, 80, 203), (100, 98, 204), (104, 104, 203.5), (105.5, 110, 203), (106.5, 116, 203), N],
         [N, (67.5, 116, 170), (70, 110, 175), (73.5, 104, 178), (78, 97, 180), (90, 88, 178), (101, 102, 180), (103.5, 107, 177), (104.5, 111.5, 173), (105, 116, 168), N],
         [N, (80, 116, 141), (82, 110, 145), (84, 105, 147), (87, 100, 148), (95, 94, 148), (102.5, 104, 148), (104.5, 108, 146), (105.5, 112.5, 143), (105.5, 117, 138), N],
         [N, (81, 119, 127), (87.5, 103, 124), (91.5, 99, 113), (96, 96, 115), (103, 91, 117), (113, 96, 112), (117, 102, 107), (115.5, 106, 117), (114, 120, 128), N],
         [N, (79, 126, 104), (84.5, 107, 96), (88, 100, 86), (97, 91, 92), (108.5, 84, 93), (122.5, 94, 88), (127.5, 108, 81), (127.5, 115, 90), (123, 131, 107), N],
         [N, (79, 130, 84), (84, 112, 74), (90, 98, 66), (99, 84, 76), (110.5, 79, 86), (123, 86, 75), (129.5, 100, 64), (129.5, 118, 72), (126, 134, 84), N],
         [N, (81, 130, 73), (88, 114, 60), (97, 98, 45), (104, 83, 62), (112, 76.5, 78.5), (121, 82, 62), (130, 99, 44), (129.5, 118, 59), (127, 134, 73), N]]
    p.net(g(A), th=3.6, ref=F((80, 118, 160)), recess=[([(5, 2)], .4, 2.8, 'Frame'), ([(5, 7)], .4, 2.8, 'Frame')])
    # 踝の小翼
    p.net(g([[(125, 131, 106), (125.5, 137, 100), (124, 156, 105)], [(127, 132, 92), (128, 138, 90), (125, 151.5, 92)], [(127.5, 132, 77), (127.5, 138, 77), (125, 147, 80)]]), th=3.6, dirv=(1, 0, 0))
    p.net(g([[(80, 122, 105), (76, 130, 102), (68.5, 142, 103)], [(80, 124, 92), (76.5, 131, 91), (71.5, 140, 91)], [(82, 124, 74), (79, 130, 75), (76, 136, 79)]]), th=3.6, dirv=(-1, .3, 0))
    # 中の骨組み
    p.loft([octa(10, -12, 12, 14), octa(20, -20, -4, 34), octa(19, -20, -4, 84), octa(10, -13, 18, 118), octa(8.5, -13, 17, 146), octa(10, -15, 15, 184), octa(8.5, -12, 9, 208)], 'Frame')
    p.loft([[T(x, y + d, t) for x, d in ((-6, -5), (6, -5), (6, 3), (-6, 3))] for t, y in ((112, 20), (140, 20), (172, 16))], 'FrameMid')
    p.loft([[T(x, y, t) for x, y in ((-24, -14), (22, -14), (22, -2), (-24, -2))] for t in (40, 56)], 'FrameMid')
    p.cyl(T(0, 13, 181), (1, 0, 0), 9, 11, 'ArmorShade', 10)
    for sg in (1, -1):
        p.cyl(T(sg * 13.5, 0, 0), (1, 0, 0), 14.5, 4, 'Frame', 18, [(-1, .9, 'Frame'), (-.7, 1, 'Frame'), (.7, 1, 'Frame'), (1, .9, 'Frame'), (1, .5, 'FrameMid')]); p.loft([oc2(sg * 13.5, t, h) for t, h in ((0, 10), (34, 13))], 'FrameMid')
        p.loft([oc2(sg * 8, t, h) for t, h in ((180, 10), (LS, 8))], 'Frame')
    p.loft([octa(6, -8, 7, 196), octa(6, -5, 6, LS)], 'Frame')
    p.cyl(T(0, 0, LS), (1, 0, 0), 9, 12.5, 'FrameMid', 12)
    p.seam([F((l, 100, z)) for l, z in ((87, 90), (99, 67))], LEGR.transposed() @ V((0, 1, 0)))      # 原画の継ぎ目
    for q in (((88, 57), (107, 80), (118, 61)), ((92, 236), (103, 192), (105, 160))): p.seam([F((100, a, z)) for a, z in q], LEGR.transposed() @ V((-1, 0, 0)))
    return p
node('Shin_L', 'Thigh_L', KNEE, shin(), wrot=LEGR)
# ふくらはぎの覆い: 前板との間が細長い開口になる。変形時は脛の溝を足首側へ滑り、畳んだ腿に場所を空ける
CF = KNEE + LEGR @ T(0, 30, 55)
def calf():
    p = Limb('Calf_L'); F = loc(CF, LEGR); N = None; g = lambda r: [[F(q) if q else None for q in x] for x in r]
    B = [[(38, 141.5, 252.5), (47, 147, 249), (54, 156, 228), (76, 156, 228), (95, 147, 249), (102.5, 141.5, 252.5)],
         [(37.5, 134, 215), (40, 149, 214), (55, 154.5, 214), (75, 154.5, 214), (99, 149, 214), (106, 134, 215)],
         [(47, 132, 196), (51, 145, 188), (58, 149, 184), (72, 149, 184), (95, 145.5, 186), (105.5, 132, 196)],
         [(68.5, 117.5, 167), (77, 121, 152), N, N, (103, 122, 152), (105, 117.5, 166)]]
    p.net(g(B), th=3.4, ref=F((72, 118, 215)))
    q = lambda x, y, t: T(x, y - 30, t - 55)
    for sg in (1, -1): p.loft([[q(sg * 12, 0, t), q(sg * 17, 0, t), q(sg * 17, y, t), q(sg * 12, y, t)] for t, y in ((20, 26), (62, 28), (100, 18))], 'Frame')      # 溝の両脇のレール
    p.loft([[q(x, y, t) for x, y in ((-12, 14), (12, 14), (12, 20), (-12, 20))] for t in (30, 88)], 'FrameMid')
    return p
node('Calf_L', 'Shin_L', CF, calf(), wrot=LEGR)

# ============================================================ 足: 前爪1・斜め後ろへ開く側爪2・踵1。脚の開きに合わせて少し外を向く
FY = M.Rotation(math.radians(9), 3, 'Z')
def foot():
    p = Part('Foot_L', ANK)
    a = ANK; w = lambda x, y, z: a + FY @ V((x, y, z))
    p.cyl(a, (1, 0, 0), 12, 14, 'Frame', 16, [(-1, .5, 'FrameMid'), (-1, .85, 'FrameMid'), (-.85, 1, 'Frame'), (.85, 1, 'Frame'), (1, .85, 'Frame'), (1, .5, 'FrameMid')])
    q = lambda x, y0, y1, z: [w(-x, y0, z), w(x, y0, z), w(x, y1, z), w(-x, y1, z)]
    # 足の芯。足裏が噴射口を兼ね、くぼみの奥に二本の光がある
    p.loft([q(8, -10, 12, 2), q(13, -24, 14, -26), q(14.5, -31, 12, -44), q(14.5, -31, 12, -45), q(12.4, -28.8, 9.8, -45), q(11, -27, 8, -36)], 'Frame', mats=['Frame', 'FrameMid', 'FrameMid', 'FrameMid', 'Frame'])
    for sg in (1, -1): p.loft([[w(sg * x, y, z) for x, y in ((1.7, -23), (7.4, -23), (7.4, 4), (1.7, 4))] for z in (-35, -38.5)], 'Photon')
    return p
node('Foot_L', 'Shin_L', ANK, foot(), wrot=M.Identity(3))
def toe_c():
    o = ANK + V((0, -12, -14)); p = Part('ToeC_L', o); f = lambda x, y, z: ANK + FY @ V((x, y, z))
    P = [[(-14, -8, -20), (-8, -14, -8), (-3, -20, -4), (7, -14, -10), (13, -7, -24)], [(-19, -34, -28), (-10, -36, -14), (-1, -38, -9), (9, -35, -16), (16, -30, -30)], [(-14, -62, -42), (-7, -62, -30), (0, -62, -23), (7, -61, -30), (12, -58, -42)], [(-2.4, -94.5, -46.2), (-1.4, -95.8, -45), (0, -97, -44), (1.4, -95.8, -45), (2.4, -94.5, -46.2)]]
    p.net([[f(*q) for q in r] for r in P], th=5, dirv=(0, -.4, 1))
    p.loft([[f(sg * x, y, z) for sg, z in ((-1, -46.5), (1, -46.5), (1, -32), (-1, -32))] for x, y in ((11, -8), (12, -34), (6, -62))], 'Frame')
    return p
def toe_s(name, sg):
    o = ANK + V((sg * 10, 4, -8)); p = Part(name, o); f = lambda x, y, z: ANK + FY @ V((sg * x, y, z)); k = 1 if sg > 0 else 1.25
    P = [[(9, -9, 3), (15, 1, 7), (9, 12, 5)], [(17 * k, -9, -18), (27 * k, 6, -15), (20 * k, 23, -17)], [(26 * k, 0, -46), (38 * k, 19, -46.3), (31 * k, 38, -46)]]
    p.net([[f(*q) for q in r] for r in P], th=5, dirv=(sg, .3, .3))
    p.loft([[f(x, y, z) for x, y in q] for z, q in ((-6, ((5, -7), (12, -4), (12, 7), (5, 9))), (-24, ((8, -8), (18 * k, -2), (18 * k, 14), (8, 14))), (-46, ((10, -8), (27 * k, 5), (26 * k, 30), (10, 16))))], 'Frame')
    return p
def heel():
    o = ANK + V((0, 6, -4)); p = Part('Heel_L', o); f = lambda x, y, z: ANK + FY @ V((x, y, z))
    c = lambda q: [f(-x, y, z) for x, y, z in q] + [f(x, y, z) for x, y, z in q[::-1]]
    P = [c([(10, 5, -2), (7, 13, 2), (4, 18, -6)]), c([(12, 16, -20), (9.5, 32, -19), (5, 36, -20)]), c([(13, 24, -46), (11.5, 46, -46), (6, 49, -46.3)])]
    p.net(P, th=5, dirv=(0, 1, .3))
    p.loft([[f(-8, y0, z), f(8, y0, z), f(8, y1, z), f(-8, y1, z)] for z, y0, y1 in ((-6, 2, 12), (-24, 8, 28), (-46, 10, 42))], 'Frame')
    return p
for nm, pr in (('ToeC_L', toe_c()), ('ToeOut_L', toe_s('ToeOut_L', 1)), ('ToeIn_L', toe_s('ToeIn_L', -1)), ('Heel_L', heel())):
    node(nm, 'Foot_L', pr.o, pr)

# ============================================================ 腕: 切っ先のある刃を重ねた形
SHD, ELB, WRI = W(119, 128, 494), W(130, 128, 432), W(163, 97, 335)
UAR = basis(ELB - SHD); FAR = basis(WRI - ELB); LU, LF = (ELB - SHD).length, (WRI - ELB).length
def shoulder():
    p = Part('Shoulder_L', SHD)
    p.cyl(SHD + V((0, 0, -2)), (1, 0, 0), 8, 16, 'Frame', 14)
    for sg in (1, -1): p.cyl(SHD + V((sg * 12, 0, -2)), (sg, 0, 0), 9.5, 4, 'Frame', 16, [(-1, .9, 'Frame'), (-.6, 1, 'Frame'), (.6, 1, 'Frame'), (1, .86, 'Frame'), (1, .5, 'FrameMid')])
    p.loft([[W(119 + a, 128 + b, z) for a, b in ((-9, 14), (9, 14), (9, 30), (-9, 30))] for z in (500, 486)], 'Frame')
    p.loft([[W(119 + a, 128 + b, z) for a, b in ((-4.4, 17), (4.4, 17), (4.4, 28), (-4.4, 28))] for z in (521, 498)], 'FrameMid')      # レールに乗る滑り台
    return p
node('Shoulder_L', 'Shell', SHD, shoulder())
def upperarm():
    p = Limb('UpperArm_L'); F = loc(SHD, UAR); N = None
    rows = [[(126, 110, 501), (133, 115, 502), (138, 124, 495), (137, 143, 505), (120, 150, 500), (101, 146, 499), (94, 126, 498), (105, 111, 499)],
            [(129, 102, 481), (138.6, 110, 483), (140, 131, 483), (138, 144, 484), (122, 149, 480), (102, 144, 479), (97, 126, 478), (112, 103, 480)],
            [(129.5, 106, 471), (138.5, 112, 466), (140, 130, 465), (137, 141, 463), (124, 145, 468), (106, 139, 464), (102, 124, 464), (116, 105, 468.5)],
            [N, (137.6, 121, 454), (137, 131, 446), (135, 137, 455), N, (112, 135, 450), (114.5, 126, 443.5), (114, 113, 457)]]
    crown(p, F, rows, [(0, 2), (2, 0), (2, 7), (2, 3), (2, 4)])
    p.loft([[T(*q) for q in ((7, -9, t), (10, 0, t), (7, 9, t), (-7, 9, t), (-10, 0, t), (-7, -9, t))] for t in (0, 40, LU - 6)], 'Frame')
    p.loft([[T(*q) for q in ((5, -11, t), (5, -7, t), (-5, -7, t), (-5, -11, t))] for t in (18, LU - 10)], 'FrameMid')
    p.cyl(T(0, 0, LU), (1, 0, 0), 12, 7, 'FrameMid', 16)
    return p
node('UpperArm_L', 'Shoulder_L', SHD, upperarm(), wrot=UAR)
def forearm():
    p = Limb('Forearm_L'); F = loc(ELB, FAR); N = None; g = lambda r: [[F(q) if q else None for q in x] for x in r]
    # 外の大きな刃: 上は切っ先、側面に細い開口、手首で広がり外へ長く尖る
    a, b = (172, 143, 402), (180, 119, 346)
    A = [[(147, 137, 438), (147.3, 140.5, 444), (148.5, 144, 449), (150, 147.2, 444), (150.6, 149, 438)],
         [(148.5, 119, 411), (159, 115, 407), a, a, (169, 152.5, 411)],
         [(147, 104, 372), (161, 101, 372), (174, 121, 367), (173.5, 141, 390), (170, 153.5, 389)],
         [(148, 97, 350), (163, 93.5, 352), b, b, (176, 132, 343)],
         [(147.5, 89, 337), (160, 86.5, 341), (184, 109, 330), (186.5, 118, 332), (182, 127.5, 322)],
         [N, (172, 94, 334), (183, 104, 312), (187, 112, 313), (185, 118, 308)],
         [N, (183.8, 109.5, 303), (185.2, 111, 300.6), (187, 113, 300.2), (186, 115, 302.4)]]
    p.net(g(A), th=3, dirv=F((175, 90, 390)) - F((150, 125, 390)), skip=[(1, 2), (2, 2)], inner='ArmorShade')
    B = [[(112.6, 105.5, 433.5), (113.6, 104, 435), (115.5, 108, 432)], [(119.5, 99, 398), (128, 88, 399), (139, 102, 410)], [(133, 94, 377), (141, 84.5, 383), (149.5, 98, 389)], [(148, 99, 361.5), (150.8, 96.8, 358), (153, 101, 363.5)]]      # 内の細い刃
    p.net(g(B), th=3.2, dirv=F((120, 80, 390)) - F((135, 125, 390)))
    C_ = [[(110, 117, 432), (110.6, 119, 433.5), (112, 122, 431)], [(116, 109, 398), (119, 128, 399), (130, 140, 406)], [(134, 104, 373), (138, 118, 372), (143, 128, 379)], [(148, 106, 358), (149, 112, 357), (150.5, 116, 361)]]      # 内後ろの当て板
    p.net(g(C_), th=3, dirv=F((115, 150, 385)) - F((140, 125, 385)), mat='ArmorShade')
    h = lambda t, x, y0, y1: [T(*q) for q in ((x, y0, t), (x * 1.3, (y0 + y1) / 2, t), (x, y1, t), (-x, y1, t), (-x * 1.3, (y0 + y1) / 2, t), (-x, y0, t))]
    p.loft([h(6, 6.5, -8, 11), h(30, 8, -6, 13), h(60, 6.5, -3, 11), h(100, 5.5, -7, 7)], 'Frame')
    p.loft([[T(x, y + d, t) for x, d in ((-3.5, -3), (3.5, -3), (3.5, 3), (-3.5, 3))] for t, y in ((14, -8), (36, -7))], 'FrameMid')
    p.loft([[T(x, y + d, t) for x, d in ((-4, -3), (4, -3), (4, 2), (-4, 2))] for t, y in ((20, 13), (50, 13), (86, 8))], 'FrameMid')
    for sg in (1, -1): p.cyl(T(sg * 11, 0, 0), (1, 0, 0), 13, 3.6, 'Frame', 16, [(-1, .9, 'Frame'), (-.6, 1, 'Frame'), (.6, 1, 'Frame'), (1, .9, 'Frame'), (1, .45, 'FrameMid')])
    p.cyl(T(0, 0, LF - 2), (0, 0, 1), 8, 6, 'FrameMid', 10)
    p.seam([F((l, 120, z)) for l, z in ((149.5, 425), (157, 414), (166, 409))], FAR.transposed() @ V((0, 1, 0)))
    return p
node('Forearm_L', 'UpperArm_L', ELB, forearm(), wrot=FAR)

def hand():
    p = Limb('Hand_L')
    q = lambda t, x0, x1, y: [T(x0, -y, t), T(x1, -y * .8, t), T(x1, y * .8, t), T(x0, y, t)]
    p.loft([q(0, -6, 6, 9), q(9, -8, 8, 17), q(34, -6, 9, 20)], 'Frame')
    p.net([[T(9, -8, 2), T(12, 0, 0), T(9, 9, 2)], [T(10, -19, 15), T(15, -2, 13), T(10, 18, 18)], [T(9, -20, 34), T(14, -2, 38), T(9, 20, 36)], [T(9, -15, 45), T(13, -1, 49), T(9, 17, 45)]], th=3.5, dirv=(1, 0, 0))
    p.cyl(T(0, 0, 0), (0, 1, 0), 7.5, 10, 'FrameMid', 10)
    return p
HR = basis(V((.07, .02, -1)))
node('Hand_L', 'Forearm_L', WRI, hand(), wrot=HR)
def seg(name, L, w0, w1, claw_=False):
    p = Limb(name); b = 4 if claw_ else 0
    r = lambda t, w, dx=0: [T(dx - w, -w * .85, t), T(dx + w * .8, -w * .85, t), T(dx + w * 1.15, 0, t), T(dx + w * .8, w * .85, t), T(dx - w, w * .85, t)]
    p.loft([r(-2, w0 * .8), r(3, w0), r(L * .55, lerp(w0, w1, .4), -b * .2), r(L, w1, -b)], 'FrameMid' if claw_ else 'Frame')
    return p
for k, (y, t, l, a, b) in enumerate(((-15, 32, 22, 2, 40), (-5, 36, 25, 0, 34), (5.5, 36, 24, 8, 48), (15, 32, 20, 16, 60)), 1):
    base = WRI + HR @ T(2, y, t)
    ra = HR @ M.Rotation(math.radians(a), 3, 'Y'); node(f'Finger{k}A_L', 'Hand_L', base, seg(f'Finger{k}A_L', l, 5.2, 4.6), wrot=ra)
    rb = HR @ M.Rotation(math.radians(b), 3, 'Y'); node(f'Finger{k}B_L', f'Finger{k}A_L', base + ra @ T(0, 0, l), seg(f'Finger{k}B_L', l * 1.25, 4.8, .5, True), wrot=rb)
tb = WRI + HR @ T(-5, -13, 6)
ra = basis(HR @ V((-.72, -.35, -1))); node('ThumbA_L', 'Hand_L', tb, seg('ThumbA_L', 20, 5.6, 4.8), wrot=ra)
rb = basis(HR @ V((-.16, -.12, -1))); node('ThumbB_L', 'ThumbA_L', tb + ra @ T(0, 0, 20), seg('ThumbB_L', 28, 4.8, .5, True), wrot=rb)
