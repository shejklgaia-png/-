"""Reclaimer R02: tracked demolition crusher. Same joints and pivots as R01, new body.
usage: python reclaimer_r02.py reclaimer_r01.bin out.bin"""
import sys, math, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
SRC, OUT = sys.argv[1], sys.argv[2]
J1, acc = load_glb(SRC)

# ---------- joints: copied from R01 -----------------------------------------
nodes = []
def walk(i, parent):
    n = J1['nodes'][i]
    if 'mesh' in n: return
    t = n.get('translation', [0,0,0]); m = Matrix.Translation(V(t))
    if n.get('rotation'):
        q = n['rotation']; m = m @ Quaternion((q[3], q[0], q[1], q[2])).to_matrix().to_4x4()
    nodes.append((n['name'], parent, m))
    for c in n.get('children', []): walk(c, n['name'])
root = J1['scenes'][0]['nodes'][0]; walk(root, None)
nodes.append(('ShoeFrames', 'Reclaimer', Matrix.Identity(4)))   # pads are modelled unrotated
W = {}
for n, p, m in nodes: W[n] = (W[p] @ m) if p else m
def at(j): return W[j].to_translation()

def old(joint, remap, m=None):
    """Keep the R01 contact geometry of a joint, with new paints."""
    ni = next(i for i, n in enumerate(J1['nodes']) if n['name'] == joint)
    for c in J1['nodes'][ni].get('children', []):
        k = J1['nodes'][c]
        if 'mesh' not in k: continue
        pr = J1['meshes'][k['mesh']]['primitives'][0]; mat = J1['materials'][pr['material']]['name']
        if remap.get(mat, mat) is None: continue
        v = acc(pr['attributes']['POSITION'])@np.array(W[joint].to_3x3()).T+np.array(at(joint))
        raw(joint, remap.get(mat, mat), v, acc(pr['indices']))

def circ(r, n, ph=0.): return [(r*math.cos(2*math.pi*(i+ph)/n), r*math.sin(2*math.pi*(i+ph)/n)) for i in range(n)]
def bolts(joint, mat, pts, axis, r=.03, h=.022, n=6):
    a = V(axis)
    for p in pts: cyl(joint, mat, V(p)-a*.01, V(p)+a*h, r, r*.86, n, 0, 0)

# ========== tracks ===========================================================
def track(s):
    B = 'BogieL' if s < 0 else 'BogieR'; c = at(B); L = 'L' if s < 0 else 'R'
    X = lambda x: c.x+s*x                       # + = outboard
    def P(mat, prof, a, b, bevel=.03): prism(B, mat, [(z, y+c.y) for z, y in prof], *sorted((X(a), X(b))), bevel)
    # frame between the wheels, open below so that the road wheels carry the run
    P('graphite', [(-1.50,-.12),(1.50,-.12),(1.62,.10),(1.36,.36),(-1.36,.36),(-1.62,.10)], .08, .46, .04)
    P('basalt', [(-1.30,-.36),(1.30,-.36),(1.42,-.18),(-1.42,-.18)], -.10, .40, .02)
    for z in (-1.32,-.66,0.,.66,1.32):
        cyl(B, 'rubber', (X(.30), c.y-.245, z), (X(.60), c.y-.245, z), .262, n=14, bevel=.03)
        cyl(B, 'steel', (X(.58), c.y-.245, z), (X(.635), c.y-.245, z), .150, .120, 10, 0)
        cyl(B, 'graphite', (X(.60), c.y-.245, z), (X(.665), c.y-.245, z), .062, n=6, smooth=0)
    for z in (-.98,.0,.98): cyl(B, 'rubber', (X(.34), c.y+.44, z), (X(.52), c.y+.44, z), .095, n=8)
    # broad track guard: a folded plate with a dropped nose, on top of the belt
    P('paint', [(-2.28,.80),(-1.98,.93),(2.02,.93),(2.44,.78),(2.62,.52),(2.70,.55),(2.50,.86),(2.06,1.02),(-2.00,1.02),(-2.34,.87)], -.30, .70, .018)
    P('paint', [(-1.62,.12),(-1.40,.03),(-.12,.03),(-.04,.12),(-.04,.93),(-1.86,.93),(-1.90,.60)], .625, .695, .022)
    P('paint', [(.04,.12),(.12,.03),(1.42,.03),(1.64,.12),(1.94,.60),(1.90,.93),(.04,.93)], .625, .695, .022)
    P('basalt', [(-1.74,.44),(-.14,.44),(-.14,.54),(-1.80,.54)], .69, .722, .01)
    P('basalt', [(.14,.44),(1.76,.44),(1.82,.54),(.14,.54)], .69, .722, .01)
    bolts(B, 'steel', [(X(.695), c.y+y, z) for z in (-1.56,-.30,.30,1.56) for y in (.24,.78)], (s,0,0), .036, .026)
    # hazard corner on the leading edge of the guard
    for i in range(3):
        z = -1.52+i*.30
        P('cream', [(z,.62),(z+.13,.62),(z+.21,.86),(z+.08,.86)], .69, .706, 0)
    # carriers to the hull
    for z in (-1.05,1.15): box(B, 'graphite', (X(-.52), c.y+.24, z), (.62,.34,.52), bevel=.05)
    # tool bin on the right, step on the left
    if s > 0:
        box(B, 'graphite', (X(.20), c.y+1.18, .86), (.72,.34,1.22), bevel=.05)
        for z in (.44,.86,1.28): box(B, 'basalt', (X(.575), c.y+1.18, z), (.03,.24,.30), bevel=.01)
    else:
        for i, z in enumerate((1.10,1.10,1.10)): box(B, 'steel', (X(.74), c.y-.12+i*.30, z), (.12,.04,.46), bevel=.01)
        for z in (.86,1.34): box(B, 'graphite', (X(.72), c.y+.20, z), (.06,.78,.05), bevel=.01)
    # sprocket and idler
    for k, z in ((0,2.04),(1,-2.04)):
        D = f'Drive{L}{k}'; d = at(D); Y = lambda x: d.x+s*x
        if k == 0:
            o = []
            for i in range(11):
                for a, r in ((-.24,.415),(-.12,.505),(.12,.505),(.24,.415)):
                    t = 2*math.pi*(i+a)/11; o.append((r*math.cos(t), r*math.sin(t)))
            star(D, 'steel', (Y(-.03), d.y, d.z), 'x', o, .16)
        else:
            cyl(D, 'steel', (Y(-.14), d.y, d.z), (Y(.10), d.y, d.z), .49, n=20, bevel=.03)
        cyl(D, 'graphite', (Y(.04), d.y, d.z), (Y(.17), d.y, d.z), .37, .33, 16, .02)
        cyl(D, 'paint', (Y(.16), d.y, d.z), (Y(.245), d.y, d.z), .235, .165, 12)
        cyl(D, 'basalt', (Y(.24), d.y, d.z), (Y(.275), d.y, d.z), .075, n=6, smooth=0)
        bolts(D, 'steel', [(Y(.165), d.y+.285*math.sin(a), d.z+.285*math.cos(a)) for a in [2*math.pi*i/6 for i in range(6)]], (s,0,0), .030, .022)
    for i in range(38):
        S = f'Shoe{L}_{i:02d}'; o = at(S)
        prism(S, 'rubber', [(o.z-.150,o.y+.045),(o.z-.158,o.y-.03),(o.z-.10,o.y-.066),(o.z+.10,o.y-.066),(o.z+.158,o.y-.03),(o.z+.150,o.y+.045)], o.x-.53, o.x+.53, 0)
        prism(S, 'basalt', [(o.z-.045,o.y-.06),(o.z-.030,o.y-.112),(o.z+.030,o.y-.112),(o.z+.045,o.y-.06)], o.x-.50, o.x+.50, 0)
mirror(track)

# ========== hull and mouth ====================================================
R = 'Reclaimer'
prism(R, 'graphite', [(-.50,.42),(2.30,.42),(2.58,.72),(2.58,1.38),(-.50,1.38)], -1.52, 1.52, .06)
cyl(R, 'steel', (0,1.34,.92), (0,1.60,.92), 1.42, 1.36, 24, .03)
cyl(R, 'basalt', (0,1.30,.92), (0,1.40,.92), 1.50, n=24)
def cheek(s):
    flare = lambda x, y, z: (x+s*.14*max(0., (-z-1.4)/2.8), y, z)
    # baleen jaw: tall rounded cheek, cut away at the eye line
    prof = [(-4.16,.09),(-4.20,.36),(-4.02,.80),(-3.70,1.34),(-3.36,1.92),(-3.08,2.40),(-2.86,2.72),(-2.52,2.94),(-1.94,2.98),(-1.36,2.74),(-1.16,2.20),(-1.16,.40),(-1.50,.14),(-3.70,.07)]
    prism(R, 'paint', prof, *sorted((s*1.66, s*1.80)), .035, warp=flare)
    # outer rib, set in from the edge
    rib = [(-3.86,.34),(-3.72,.80),(-3.40,1.34),(-3.06,1.92),(-2.80,2.38),(-2.44,2.62),(-1.96,2.66),(-1.56,2.46),(-1.44,2.10),(-1.44,.56),(-1.70,.34)]
    inn = [(-3.48,.56),(-3.42,.82),(-3.14,1.30),(-2.82,1.86),(-2.60,2.18),(-2.36,2.36),(-1.98,2.40),(-1.74,2.26),(-1.68,2.04),(-1.68,.72),(-1.82,.56)]
    for i in range(len(rib)):
        k = (i+1)%len(rib)
        prism(R, 'paint2', [rib[i], rib[k], inn[k], inn[i]], *sorted((s*1.78, s*1.845)), 0, warp=flare)
    # replaceable wear strip along the biting edge
    e = [(-4.20,.10),(-4.24,.38),(-4.06,.84),(-3.74,1.38),(-3.40,1.96),(-3.12,2.44)]
    f = [(-3.98,.12),(-4.04,.38),(-3.88,.78),(-3.58,1.30),(-3.24,1.88),(-2.98,2.32)]
    for i in range(5): prism(R, 'steel', [e[i], e[i+1], f[i+1], f[i]], *sorted((s*1.625, s*1.835)), .010, warp=flare)
    bolts(R, 'basalt', [flare(s*1.835, (e[i][1]+f[i+1][1])/2, (e[i][0]+f[i+1][0])/2+.02) for i in range(5)], (s,0,0), .036, .02)
    for i, z in enumerate((-3.02,-2.54,-2.06)):
        prism(R, 'cream', [(z,.66),(z+.17,.66),(z+.34,.94),(z+.17,.94)], *sorted((s*1.79, s*1.862)), 0, warp=flare)
    # throat side liner and ribs
    prism(R, 'ink', [(-3.70,.40),(-3.06,1.50),(-2.60,2.45),(-1.20,2.45),(-1.20,.50),(-1.80,.42)], *sorted((s*1.56, s*1.66)), 0)
    for z in (-3.00,-2.55,-2.10,-1.72): box(R, 'basalt', (s*1.535, 1.0+(z+3)*.35+.10, z), (.06,1.10+(z+3)*.5,.09), bevel=.01)
    # hydraulic ram under the shoulder
    cyl(R, 'graphite', (s*1.95,1.06,-1.05), (s*1.92,1.86,-1.44), .115, n=10)
    cyl(R, 'silver', (s*1.92,1.80,-1.42), (s*1.88,2.36,-1.72), .062, n=8)
mirror(cheek)
# floor plate: long curved ramp with wear rails, lip and seven bolted teeth
prism(R, 'basalt', [(-4.02,.06),(-3.96,.17),(-3.30,.26),(-2.60,.44),(-2.05,.66),(-1.76,.86),(-1.62,.80),(-1.62,.30),(-2.6,.10)], -1.66, 1.66, .012)
for x in (-1.26,-.76,-.25,.25,.76,1.26):
    for a, b in (((-3.70,.225),(-2.95,.355)),((-2.93,.36),(-2.28,.575)),((-2.26,.585),(-1.78,.86))):
        beam(R, 'steel', (x,a[1],a[0]), (x,b[1],b[0]), (.085,.05), (.085,.05), cut=0, bevel=.0)
prism(R, 'steel', [(-4.08,.045),(-4.06,.15),(-3.74,.215),(-3.70,.07)], -1.80, 1.80, .012)
for i in range(7):
    x = -1.56+i*.52
    prism(R, 'paint2', [(-3.60,.24),(-3.98,.20),(-4.03,.085),(-3.60,.09)], x-.115, x+.115, .016)
    prism(R, 'silver' if i in (1,4) else 'steel', [(-3.93,.225),(-4.225,.115),(-4.225,.055),(-3.95,.050)], x-.085, x+.085, .014)
# rear wall around the crushing pair
box(R, 'graphite', (0,.66,-.70), (3.10,.62,.16), bevel=.03)
box(R, 'graphite', (0,2.52,-1.06), (3.20,.34,.46), bevel=.04)
mirror(lambda s: box(R, 'graphite', (s*1.60,1.48,-1.10), (.24,2.10,.62), bevel=.04))
box(R, 'ink', (0,1.48,-.62), (3.1,2.2,.10), bevel=0)
for y in (1.02,1.48,1.94): box(R, 'graphite', (0,y,-.70), (2.9,.07,.08), bevel=.01)
# rear power pack and counterweight on the undercarriage
prism(R, 'paint2', [(2.42,.46),(2.72,.52),(2.79,.80),(2.79,1.34),(2.62,1.52),(2.42,1.52)], -1.42, 1.42, .04)
for i in range(5):
    x = -1.12+i*.50
    prism(R, 'cream' if i%2 == 0 else 'black', [(x,.70),(x+.25,.70),(x+.43,1.20),(x+.18,1.20)], 2.785, 2.80, 0, axis='z')
box(R, 'steel', (0,.42,2.70), (.46,.24,.20), bevel=.03); cyl(R, 'graphite', (-.14,.30,2.86), (.14,.30,2.86), .055, n=8)

# ========== crushing rolls ====================================================
for k in (0,1):
    N = f'Roller{k}'; c = at(N)
    cyl(N, 'rubber', (-1.49,c.y,c.z), (1.49,c.y,c.z), .205, n=10)
    mirror(lambda s: cyl(N, 'graphite', (s*1.30,c.y,c.z), (s*1.46,c.y,c.z), .36, n=14, bevel=.02))
    for i in range(6):
        x = -1.07+i*.43+(.0 if k == 0 else .215)-.108
        o = []; h = 5; ph = i*.23
        for q in range(h):
            b = q/h+ph/6.28
            for a, r in ((.0,.300),(.055,.440),(.105,.425),(.150,.330)):
                t = 2*math.pi*(b+a)*(1 if k == 0 else -1); o.append((r*math.cos(t), r*math.sin(t)))
        if k: o = o[::-1]
        star(N, 'steel', (x,c.y,c.z), 'x', o, .150, .0)
        cyl(N, 'basalt', (x+.10,c.y,c.z), (x+.19,c.y,c.z), .275, n=10)

# ========== press jaw =========================================================
N = 'Platen'; c = at(N)                               # (0, 2.68, -1.45)
prism(N, 'paint', [(-2.77,2.74),(-2.77,3.00),(-2.62,3.14),(-2.02,3.14),(-1.86,2.98),(-1.86,2.70),(-2.05,2.60),(-2.62,2.60)], -1.44, 1.44, .035)
for i in range(9):
    x = -1.36+i*.31
    prism(N, 'cream' if i%2 == 0 else 'black', [(x,2.765),(x+.17,2.765),(x+.29,2.985),(x+.12,2.985)], -2.785, -2.768, 0, axis='z')
box(N, 'graphite', (0,2.585,-2.32), (2.78,.10,.66), bevel=.02)
for i in range(6):                                    # downward fangs, staggered lengths
    x = -1.20+i*.48; d = .30 if i in (0,5) else (.24 if i%2 else .19)
    prism(N, 'steel', [(-2.70,2.60),(-2.42,2.60),(-2.50,2.56-d*.62),(-2.60,2.56-d),(-2.66,2.56-d*.86)], x-.105, x+.105, .014)
for i in range(7): prism(N, 'graphite', [(-2.40,2.60),(-2.0,2.60),(-2.06,2.46),(-2.32,2.46)], -1.26+i*.42-.07, -1.26+i*.42+.07, .012)
mirror(lambda s: cyl(N, 'silver', (s*1.265,3.08,-2.02), (s*1.265,4.12,-2.02), .062, n=8))
mirror(lambda s: box(N, 'graphite', (s*1.265,3.15,-2.02), (.24,.10,.24), bevel=.02))

# ========== upper body ========================================================
H = 'House'
prism(H, 'graphite', [(-1.10,1.62),(2.70,1.62),(3.02,1.86),(3.02,2.42),(-1.32,2.42),(-1.32,1.86)], -1.86, 1.86, .06)
mirror(lambda s: prism(H, 'basalt', [(-.90,1.74),(2.50,1.74),(2.50,2.02),(-.90,2.02)], *sorted((s*1.84, s*1.98)), .03))
# neck block behind the mask, with the rams of the press jaw on either side
prism(H, 'paint', [(-1.34,2.40),(-1.34,3.20),(-1.12,3.62),(-1.12,4.36),(-.92,4.46),(.10,4.46),(.38,4.18),(.38,2.40)], -1.02, 1.02, .06)
mirror(lambda s: cyl(H, 'graphite', (s*1.265,3.36,-2.02), (s*1.265,4.24,-2.02), .125, n=12, bevel=.02))
mirror(lambda s: cyl(H, 'steel', (s*1.265,3.33,-2.02), (s*1.265,3.40,-2.02), .145, n=12))
mirror(lambda s: prism(H, 'graphite', [(-2.16,3.92),(-2.16,4.14),(-1.90,4.30),(-1.00,4.30),(-1.00,3.90),(-1.86,3.90)], *sorted((s*1.13, s*1.40)), .025))
# brow: one heavy folded roof pulled down over the mask
prism(H, 'paint', [(-2.70,4.03),(-2.74,4.13),(-2.40,4.40),(-1.10,4.66),(.30,4.62),(.30,4.44),(-1.10,4.46),(-2.30,4.23)], -1.22, 1.22, .025, warp=lambda x,y,z: (x, y, z+.16*max(0., abs(x)-.30)))
prism(H, 'paint2', [(-2.66,4.13),(-2.38,4.405),(-1.10,4.665),(.24,4.625),(.24,4.70),(-1.10,4.745),(-2.36,4.485),(-2.68,4.21)], -.27, .27, .015)
mirror(lambda s: prism(H, 'paint2', [(-2.30,3.98),(-2.52,4.10),(-2.30,4.27),(-1.10,4.50),(-1.10,4.30),(-1.90,4.26)], *sorted((s*1.16, s*1.24)), .012))
for s in (-1,1):                                      # flood lamps set into the lip
    for x in (.50,.86):
        z = -2.74+.16*(x-.30); m = rot(-.62,0,0)
        box(H, 'black', (s*x,4.205,z+.105), (.30,.150,.16), r=(-.62,-.16*s,0), bevel=.02)
        box(H, 'amber', (s*x,4.250,z+.045), (.235,.082,.02), r=(-.62,-.16*s,0), bevel=0)
# louvres in the neck
for s in (-1,1):
    for i in range(4): box(H, 'black', (s*1.02,2.74+i*.17,-.36), (.05,.075,.62), r=(0,0,s*.35), bevel=.0)
# shoulder housings
def shoulder(s):
    prism(H, 'paint', [(-2.02,2.42),(-2.06,3.06),(-1.84,3.32),(-1.16,3.32),(-.78,3.02),(-.70,2.42)], *sorted((s*1.50, s*2.14)), .06)
    cyl(H, 'graphite', (s*2.12,2.832,-1.52), (s*2.20,2.832,-1.52), .36, n=16, bevel=.02)
    bolts(H, 'steel', [(s*2.20,2.832+.29*math.sin(a),-1.52+.29*math.cos(a)) for a in [2*math.pi*(i+.5)/8 for i in range(8)]], (s,0,0), .028, .02)
    box(H, 'graphite', (s*1.78,2.62,-1.9), (.40,.30,.30), bevel=.03)
    cyl(H, 'black', (s*1.80,3.14,-2.02), (s*1.80,3.14,-2.12), .095, .11, 10); cyl(H, 'amber', (s*1.80,3.14,-2.115), (s*1.80,3.14,-2.135), .086, n=10, smooth=0)
mirror(shoulder)
# --- machine's right: engine cowl, fan, stacks
prism(H, 'paint', [(-.62,2.40),(-.62,3.30),(-.38,3.74),(.10,3.96),(1.90,3.96),(2.46,3.70),(2.62,3.20),(2.62,2.40)], 1.10, 2.06, .085, seg=2, smooth=0)
prism(H, 'cream', [(-.46,2.56),(-.46,2.80),(2.50,2.80),(2.50,2.56)], 2.05, 2.075, .006)
cyl(H, 'graphite', (2.04,3.26,1.66), (2.14,3.26,1.66), .53, .50, 20, .02)
cyl(H, 'ink', (2.10,3.26,1.66), (2.145,3.26,1.66), .43, n=20)
for i in range(7):
    a = 2*math.pi*i/7; m = Matrix.Translation(V((2.135,3.26,1.66))) @ Matrix.Rotation(a, 4, 'X') @ Matrix.Translation(V((0,.24,0))) @ Matrix.Rotation(.5, 4, 'Y')
    inplate(H, 'basalt', [(-.012,-.17),(.012,-.17),(.012,.17),(-.012,.17)], m, .17, 0)
cyl(H, 'steel', (2.12,3.26,1.66), (2.19,3.26,1.66), .085, n=8)
for i in range(3): box(H, 'graphite', (2.155,3.26+(-.22+.22*i),1.66), (.022,.03,.92-.16*abs(i-1)), bevel=0)
for i in range(5): box(H, 'black', (2.055,3.44-.13*i,.40), (.05,.07,.86), r=(0,0,.4), bevel=0)
for z in (.36,.84):
    tube(H, 'brushed', [(1.52,3.86,z),(1.52,4.20,z),(1.52,5.02,z),(1.56,5.20,z+.07),(1.62,5.30,z+.20)], .115, 10)
    cyl(H, 'graphite', (1.52,4.18,z), (1.52,4.86,z), .160, n=8, smooth=0)
    for y in (4.30,4.52,4.74): cyl(H, 'ink', (1.52,y,z), (1.52,y+.05,z), .166, n=8, smooth=0)
# --- machine's left: open hopper with crushed bales
prism(H, 'basalt', [(-.52,2.40),(-.70,3.86),(2.74,3.86),(2.58,2.40)], -2.04, -1.10, .02)
prism(H, 'ink', [(-.56,3.80),(-.56,3.875),(2.60,3.875),(2.60,3.80)], -1.94, -1.20, 0)
for z0, z1 in ((-.74,-.54),(2.62,2.82)): prism(H, 'paint', [(z0,3.74),(z0,3.94),(z1,3.94),(z1,3.74)], -2.12, -1.04, .02)
for x0, x1 in ((-2.14,-1.96),(-1.18,-1.02)): prism(H, 'paint', [(-.74,3.74),(-.74,3.94),(2.82,3.94),(2.82,3.74)], x0, x1, .02)
for i in range(6):
    z = -.36+i*.55; prism(H, 'paint2', [(z-.06,2.44),(z-.06,3.76),(z+.06,3.76),(z+.06,2.44)], -2.11, -2.03, .012)
import random
rnd = random.Random(7)
for i in range(7):
    z = -.28+i*.44; m = ['ochre','steel','cream','graphite','brushed','ochre','steel'][i]
    box(H, m, (-1.56+rnd.uniform(-.10,.10),3.96+rnd.uniform(-.05,.07),z), (.58,.42,.42), r=(rnd.uniform(-.25,.25),rnd.uniform(-.5,.5),rnd.uniform(-.25,.25)), bevel=.03)
for i in range(5):
    z = -.10+i*.55; tube(H, ['steel','ochre'][i%2], [(-1.76+.1*i%.3,3.86,z),(-1.62,4.16,z+.05),(-1.40+.05*i,4.34+.04*(i%3),z-.16)], .028, 5)
tube(H, 'graphite', [(-1.62,3.80,.41),(-1.62,5.27,.41)], .045, 6); box(H, 'graphite', (-1.62,5.245,.41), (.20,.05,.20), bevel=.01)
# --- centre: boom base, winch, oil tanks
mirror(lambda s: prism(H, 'graphite', [(.42,2.40),(.56,3.90),(.80,4.10),(1.10,4.10),(1.34,3.86),(1.62,2.40)], *sorted((s*.94, s*1.06)), .02))
cyl(H, 'basalt', (-.72,2.86,2.16), (.72,2.86,2.16), .30, n=14, bevel=.02)
for x in (-.76,.76): cyl(H, 'paint', (x-.05,2.86,2.16), (x+.05,2.86,2.16), .40, n=14)
box(H, 'graphite', (0,2.60,1.4), (1.84,.42,2.3), bevel=.04)
# rear face: radiator, lamps
box(H, 'black', (0,2.10,3.00), (1.70,.60,.10), bevel=0)
for i in range(6): box(H, 'graphite', (0,1.90+.085*i,3.05), (1.62,.045,.05), r=(.5,0,0), bevel=0)
mirror(lambda s: box(H, 'black', (s*1.28,2.12,3.03), (.30,.58,.07), bevel=.02))
mirror(lambda s: [box(H, 'amber', (s*1.28,2.12+d,3.075), (.20,.15,.03), bevel=0) for d in (-.15,.10)])
prism(H, 'paint', [(2.60,2.40),(3.06,2.36),(3.20,2.52),(3.20,2.86),(3.02,3.02),(2.60,3.02)], -1.0, 2.0, .05)
# stencil on the cowl: 07
def seg(x, pts): 
    for (z, y, w, h) in pts: prism(H, 'cream', [(z-w/2,y-h/2),(z+w/2,y-h/2),(z+w/2,y+h/2),(z-w/2,y+h/2)], x, x+.012, 0)
# hand rails, only where someone would climb
def rail(pts, posts):
    tube(H, 'steel', pts, .024, 5)
    for p, h in posts: tube(H, 'steel', [p,(p[0],p[1]+h,p[2])], .020, 5)
rail([(1.16,4.34,1.14),(1.16,4.34,1.98),(1.98,4.34,1.98),(1.98,4.34,1.14)], [((1.16,3.92,1.16),.42),((1.16,3.92,1.96),.42),((1.97,3.92,1.96),.42),((1.97,3.92,1.16),.42)])
# hoses into the neck
for i, (x, z) in enumerate(((.62,.42),(.40,.44),(-.52,.43))):
    tube(H, 'rubber', [(x,3.0+.1*i,z-.10),(x,3.05+.1*i,z+.20),(x*.9,2.70,z+.32)], .045, 6)

N = 'AmberLamp'; c = at(N)
cyl(N, 'ochre', (c.x,c.y+.155,c.z), (c.x,c.y+.20,c.z), .125, n=10)
cyl(N, 'amber', (c.x,c.y+.20,c.z), (c.x,c.y+.44,c.z), .098, .080, 10)
box(N, 'hot', (c.x,c.y+.31,c.z-.095), (.09,.20,.03), bevel=0)
cyl(N, 'ochre', (c.x,c.y+.44,c.z), (c.x,c.y+.485,c.z), .095, .06, 10)

# ========== mask ==============================================================
N = 'Optic'; c = at(N); Z = lambda z: c.z+z; Y = lambda y: c.y+y
side = [(-1.20,-.02),(-1.12,-.22),(-.30,-.26),(.10,-.10),(.10,.34),(-.30,.52),(-.72,.52),(-1.04,.30)]
prism(N, 'paint', [(Z(a),Y(b)) for a, b in side], -.92, .92, .045)
def jowl(s):                                          # swept-back cheek plates
    prism(N, 'paint2', [(Z(a),Y(b)) for a, b in [(-1.10,-.24),(-.98,.28),(-.60,.46),(-.16,.42),(-.02,.02),(-.40,-.20)]], *sorted((s*.92, s*1.04)), .025)
    box(N, 'black', (s*1.045,Y(.12),Z(-.50)), (.02,.10,.42), bevel=0)
mirror(jowl)
prism(N, 'paint2', [(Z(-1.10),Y(.24)),(Z(-1.26),Y(.02)),(Z(-1.27),Y(.06)),(Z(-1.08),Y(.33)),(Z(-.74),Y(.56)),(Z(-.24),Y(.56)),(Z(-.24),Y(.52)),(Z(-.72),Y(.52))], -.20, .20, .012)   # keel over the brow
box(N, 'black', (0,Y(-.086),Z(-1.165)), (1.80,.150,.09), bevel=.01)
box(N, 'amber', (0,Y(-.086),Z(-1.212)), (1.66,.058,.018), bevel=0)
box(N, 'hot', (0,Y(-.086),Z(-1.222)), (.92,.020,.014), bevel=0)
# one large lens with two small finders: the machine looks with its right side
tilt = V((0,.62,-.78)).normalized()
o = V((.50,Y(.155),Z(-1.085)))
cyl(N, 'black', o-tilt*.05, o+tilt*.075, .185, .165, 14); cyl(N, 'steel', o+tilt*.06, o+tilt*.085, .135, .125, 14)
cyl(N, 'amber', o+tilt*.08, o+tilt*.092, .100, n=12, smooth=0)
box(N, 'black', V((-.50,Y(.150),Z(-1.090))), (.52,.17,.10), r=(-.67,0,0), bevel=.015)
for x in (-.66,-.50,-.34): box(N, 'graphite', V((x,Y(.150),Z(-1.090)))+tilt*.052, (.11,.10,.02), r=(-.67,0,0), bevel=0)
box(N, 'graphite', (0,Y(.02),Z(.12)), (1.24,.40,.16), bevel=.03)
bolts(N, 'steel', [(x,Y(.02),Z(-1.195)) for x in (-.84,-.60,.60,.84)], (0,0,-1), .028, .02)

# ========== arms ==============================================================
def arm(s):
    L = 'L' if s < 0 else 'R'; w, e, r = at('Wing'+L), at('Elbow'+L), at('Wrist'+L)
    N = 'Wing'+L
    cyl(N, 'graphite', (w.x-s*.22,w.y,w.z), (w.x+s*.30,w.y,w.z), .33, n=16, bevel=.03)
    cyl(N, 'steel', (w.x+s*.29,w.y,w.z), (w.x+s*.345,w.y,w.z), .20, .17, 12)
    out = V((s,0,0)); up = (e-w).cross(out).normalized()*s; up = up if up.y > 0 else -up
    d = (e-w).normalized()
    beam(N, 'paint', w-d*.12, e+d*.02, (.42,.56), (.34,.40), up, .22, .025)
    beam(N, 'graphite', w+d*.18+V((s*.225,0,0)), e-d*.22+V((s*.18,0,0)), (.05,.26), (.05,.18), up, .2, .01)
    beam(N, 'cream', w+d*.52+V((s*.258,0,0)), w+d*.64+V((s*.250,0,0)), (.014,.20), (.014,.18), up, 0, 0)
    a, b = w+up*.40+d*.02, w+d*1.02+up*.36
    cyl(N, 'graphite', a, a+(b-a)*.60, .085, n=10); cyl(N, 'silver', a+(b-a)*.58, b, .046, n=8)
    cyl(N, 'graphite', a-out*.14, a+out*.14, .075, n=8); cyl(N, 'graphite', b-out*.12, b+out*.12, .065, n=8)
    box(N, 'graphite', w+up*.31+d*.05, (.18,.22,.24), bevel=.03)
    # elbow
    N = 'Elbow'+L
    cyl(N, 'graphite', e-out*.25, e+out*.25, .245, n=14, bevel=.025)
    cyl(N, 'paint2', e+out*.24, e+out*.285, .165, .14, 10); cyl(N, 'steel', e+out*.28, e+out*.31, .06, n=6, smooth=0)
    d2 = (r-e).normalized(); up2 = d2.cross(out).normalized()*s; up2 = up2 if up2.z < 0 else -up2
    beam(N, 'paint', e+d2*.05, r-d2*.10, (.36,.44), (.26,.30), up2, .22, .022)
    beam(N, 'graphite', e+d2*.26+V((s*.188,0,0)), r-d2*.30+V((s*.142,0,0)), (.04,.20), (.04,.14), up2, .2, .01)
    a, b = e+d2*.20-up2*.30, r-d2*.06-up2*.21
    cyl(N, 'graphite', a, a+(b-a)*.58, .072, n=10); cyl(N, 'silver', a+(b-a)*.56, b, .040, n=8)
    for p in (a, b): box(N, 'graphite', p+up2*.07, (.13,.16,.16), bevel=.02)
    tube(N, 'rubber', [e+up2*.20+d2*.10-out*.10, e+up2*.34+d2*.45-out*.12, r+up2*.24-d2*.36-out*.10, r+up2*.10-d2*.06-out*.08], .032, 6)
    # wrist
    N = 'Wrist'+L
    cyl(N, 'graphite', r-out*.21, r+out*.21, .165, n=12, bevel=.02); cyl(N, 'steel', r+out*.20, r+out*.245, .09, n=8)
mirror(arm)
# left: scraper. A dished blade with five hooked tines
N = 'Rake'; c = at(N)
box(N, 'graphite', (c.x,c.y-.02,c.z+.02), (.42,.30,.34), bevel=.04)
blade = [(-.02,.12),(-.20,.10),(-.29,-.10),(-.32,-.36),(-.27,-.62),(-.21,-.64),(-.24,-.36),(-.20,-.12),(-.12,.02),(.0,.04)]
prism(N, 'paint', [(c.z+a,c.y+b) for a, b in blade], c.x-.76, c.x+.76, .016)
for x in (-.62,-.21,.21,.62): prism(N, 'graphite', [(c.z+a,c.y+b) for a, b in [(.10,.06),(-.13,.06),(-.21,-.14),(-.245,-.36),(-.225,-.52),(-.12,-.30),(.02,-.10)]], c.x+x-.035, c.x+x+.035, .01)
for i in range(5):
    x = c.x-.62+i*.31
    prism(N, 'cream' if i%2 == 0 else 'black', [(x-.07,c.y-.52),(x+.06,c.y-.52),(x+.12,c.y-.30),(x-.01,c.y-.30)], c.z-.335, c.z-.318, 0, axis='z')
    prism(N, 'steel', [(c.z+a,c.y+b) for a, b in [(-.31,-.52),(-.22,-.52),(-.19,-.76),(-.10,-.97),(-.17,-.95),(-.30,-.76)]], x-.055, x+.055, .012)
# right: four curved talons on a slewing head
N = 'WristR'; c = at(N)
cyl(N, 'graphite', (c.x,c.y-.06,c.z), (c.x,c.y-.20,c.z), .24, .33, 14); cyl(N, 'paint', (c.x,c.y-.19,c.z), (c.x,c.y-.285,c.z), .365, n=16, bevel=.02)
for i in range(4):
    N = f'Finger{i}'; f = at(N); a = i*math.pi/2; u = V((math.cos(a),0,-math.sin(a)))
    m = Matrix((u, V((0,1,0)), u.cross(V((0,1,0))))).transposed().to_4x4(); m.translation = f
    inplate(N, 'paint', [(-.09,.07),(.14,.06),(.40,-.16),(.54,-.46),(.40,-.44),(.24,-.24),(.04,-.10),(-.09,-.08)], m, .25, .02)
    inplate(N, 'graphite', [(.38,-.34),(.55,-.40),(.55,-.66),(.47,-.84),(.37,-.74),(.40,-.54)], m, .19, .018)
    inplate(N, 'steel', [(.38,-.68),(.52,-.74),(.40,-.92),(.20,-1.02),(.29,-.86)], m, .13, .014)
    w3 = m.to_3x3()@V((0,0,1)); cyl(N, 'graphite', f-w3*.15, f+w3*.15, .075, n=8)

# ========== crane ==============================================================
N = 'CraneBoom'; p = at(N); q = at('CraneTip'); d = (q-p).normalized(); side = V((1,0,0)); up = d.cross(side); up = up if up.y > 0 else -up
Ltot = (q-p).length
cyl(N, 'graphite', (-.88,p.y,p.z), (.88,p.y,p.z), .20, n=14, bevel=.02); mirror(lambda s: cyl(N, 'steel', (s*.86,p.y,p.z), (s*.91,p.y,p.z), .12, n=10))
def ch(t, sx, sy): return p+d*(Ltot*t)+side*(sx*(.60*(1-t)+.27*t))+up*(sy*(.33*(1-t)+.17*t)+.10*(1-t))
beam(N, 'paint', p-d*.10+up*.06, p+d*.72+up*.09, (1.50,.62), (1.18,.66), up, .16, .03)
for sx in (-1,1):
    for sy in (-1,1): beam(N, 'paint', ch(.12,sx,sy), ch(.965,sx,sy), (.115,.115), (.095,.095), up, 0, 0)
S = 6; ts = [.165+(.955-.165)*i/S for i in range(S+1)]
for i in range(S):
    a, b = ts[i], ts[i+1]; k = i%2
    for sx in (-1,1): beam(N, 'paint2', ch(a,sx,-1 if k else 1), ch(b,sx,1 if k else -1), (.055,.075), (.055,.075), side, 0, 0)
    for sy in (-1,1): beam(N, 'paint2', ch(a,-1 if k else 1,sy), ch(b,1 if k else -1,sy), (.055,.055), (.055,.055), up, 0, 0)
    for sy in (-1,1): beam(N, 'paint2', ch(b,-1,sy), ch(b,1,sy), (.055,.055), (.055,.055), up, 0, 0)
mirror(lambda s: inplate(N, 'graphite', [(-.30,-.24),(.16,-.17),(.20,.0),(.16,.17),(-.30,.24)], Matrix((d, up, d.cross(up))).transposed().to_4x4() if False else (lambda m: m)(Matrix.Translation(q-d*.04+side*s*.40)@Matrix((d, up, d.cross(up))).transposed().to_4x4()), .05, .01))
beam(N, 'cream', ch(.40,-1,1)+up*.062, ch(.52,-1,1)+up*.058, (.118,.012), (.116,.012), up, 0, 0); beam(N, 'cream', ch(.40,1,1)+up*.062, ch(.52,1,1)+up*.058, (.118,.012), (.116,.012), up, 0, 0)
mirror(lambda s: [cyl(N, 'graphite', p+d*.52-up*.36+side*s*.30, p+d*1.50-up*.30+side*s*.27, .070, n=8), cyl(N, 'silver', p+d*1.48-up*.302+side*s*.271, p+d*2.20-up*.20+side*s*.26, .040, n=8)])
N = 'CranePulley'
cyl(N, 'graphite', (q.x-.50,q.y,q.z), (q.x+.50,q.y,q.z), .070, n=10)
for x in (-.16,.16):
    cyl(N, 'steel', (x-.045,q.y,q.z), (x+.045,q.y,q.z), .150, n=14)
    for k in (-1,1): cyl(N, 'basalt', (x+k*.045,q.y,q.z), (x+k*.068,q.y,q.z), .195, n=14)
for a in range(4):
    t = a*math.pi/2+.4; box(N, 'ink', (0.0,q.y+.10*math.sin(t),q.z+.10*math.cos(t)), (.47,.05,.05), bevel=0)
keep = {'yellow': 'paint', 'ochre': 'paint2', 'basalt': 'basalt', 'brushed': 'steel', 'silver': 'silver'}
for N in ('CraneTip','CraneLine','CraneBlock','CraneGrab','GrabJaw0','GrabJaw1'): old(N, keep)

# ========== paints =============================================================
def lin(h):
    c = [int(h[i:i+2], 16)/255 for i in (0,2,4)]
    return [x/12.92 if x <= .04045 else ((x+.055)/1.055)**2.4 for x in c]+[1]
def mat(n, h, metal=.2, rough=.65): return {'doubleSided': True, 'name': n, 'pbrMetallicRoughness': {'baseColorFactor': lin(h), 'metallicFactor': metal, 'roughnessFactor': rough}}
mats = [mat('paint', 'b4472a', .12, .62), mat('paint2', '7d2d20', .14, .66), mat('graphite', '45464c', .24, .66), mat('basalt', '5b5a5c', .28, .60),
        mat('black', '26262a', .18, .76), mat('ink', '15161a', .09, .94), mat('rubber', '2f3034', .14, .88), mat('steel', '8f8d8c', .35, .55),
        mat('silver', 'c6bfb2', .36, .45), mat('brushed', 'a39c90', .36, .5), mat('cream', 'd6cdb8', .10, .74), mat('ochre', 'a9742c', .14, .66)]
for m in J1['materials']:
    if m['name'] in ('amber','hot'): mats.append(m)
total, per, size = write(OUT, nodes, mats)
print('triangles', total, 'bytes', size)
agg = defaultdict(int)
for k, v in per.items(): agg['Shoes' if k.startswith('Shoe') else k] += v
print(dict(agg))
